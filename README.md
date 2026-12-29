# Rin Agent

A coding agent CLI written in [Blood](https://blood-lang.org) — one binary, a full-screen TUI
(like Claude Code / pi) with **token streaming**, five tools (`bash`, `read`, `write`, `edit`,
`memory`), **no permission gates**, and a single provider: **OpenCode Go**. Sessions persist to
disk, project memory is loaded automatically, repo skills (Agent Skills `SKILL.md`) are
auto-detected, and long conversations are compacted using a calibrated tokenizer.

## Install (Linux & macOS)

```bash
curl -fsSL https://raw.githubusercontent.com/kyrin-labs/rin/main/install.sh | sh
```

The installer:
- installs the Blood `0.0.22` toolchain into `~/.blood` when it is missing (override with
  `BLOOD_HOME`, `BLOOD_VERSION`),
- checks for `clang` (Xcode Command Line Tools on macOS: `xcode-select --install`; on Linux:
  `apt install clang` / `dnf install clang` / `pacman -S clang`),
- downloads the source, runs `blood pkg fetch`, builds `rin`, and installs the single binary to
  `~/.local/bin/rin` (source kept in `~/.local/share/rin`),
- prints the `PATH` line if `~/.local/bin` is not on `PATH`.

Env overrides: `RIN_VERSION` (branch or tag, default `main`), `RIN_PREFIX`, `RIN_BIN_DIR`,
`RIN_DATA_DIR`, `BLOOD_HOME`, `BLOOD_CC`.

## Provider (copied from AtlasR)

| what | value |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` (SSE stream) |
| models list | `https://opencode.ai/inference/go/v1/models` |
| auth | `Authorization: Bearer $OPENCODE_GO_API_KEY` |
| headers | `x-opencode-session: <session-id>`, `x-opencode-client: rin` |
| default model | `deepseek-v4.1-flash` (override with `--model` or `RIN_MODEL`) |

The key is read from `OPENCODE_GO_API_KEY` (or `RIN_API_KEY`); if neither is set, Rin falls back to
`~/.atlasr/opencode_go.key`.

## Build

Needs Blood `0.0.22` and Clang 16+ (`$BLOOD_CC`), Linux x86-64-v3.

```bash
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

blood build -o rin
./rin --version
```

## Use

```bash
export OPENCODE_GO_API_KEY=...        # or rely on ~/.atlasr/opencode_go.key

rin                                    # full-screen TUI (default)
rin --plain                            # line-mode REPL (pipe-friendly, streams to stdout)
rin "list the files in this repo"      # one-shot; streams to stdout and saves the session
rin -c                                 # resume the most recent session (TUI)
rin --session s-...                    # resume a specific session
rin sessions                           # list saved sessions
rin skills                             # list detected skills
rin auth login                         # save an OpenCode Go API key to ~/.rin/auth.json
rin auth status                        # show whether a key is configured (masked)
rin auth logout                        # remove the stored API key
rin update                             # check GitHub and rebuild/install the latest version
rin --model kimi-k3.1-pro
rin --cwd ~/some/repo
rin --compact-at 8000                  # lower the compaction threshold (tokens)
rin models
rin --help
```

### TUI

Full-screen terminal UI: header (version · model · session), transcript scroll (PgUp/PgDn),
input box at the bottom, status + hints on the last line. Responses **stream live** while the
model writes; a background worker task reads the SSE stream and wakes the UI. Enter sends.
Commands: `/help`, `/login`, `/logout`, `/exit`, `/quit`, `/model <id>`, `/compact`,
`/sessions`, `/new`, `/memory`, `/note <text>`, `/skills`, `/clear`. Type `/` for the picker. Ctrl+C quits. The mouse wheel
scrolls the transcript too (PgUp/PgDn also work). Typing is blocked with a `busy` status while a turn is running.

### API key & /login (pi-style)

Rin looks for a key in this order: `OPENCODE_GO_API_KEY`, `OPENCODE_API_KEY` (pi-style),
`RIN_API_KEY`, `~/.rin/auth.json`, then the legacy `~/.atlasr/opencode_go.key`.

Inside the TUI type `/login`: a masked prompt appears (`API key  ••••`), paste the key and press
Enter. It is saved to `~/.rin/auth.json` (mode 600, shape
`{"opencode-go":{"type":"api_key","key":"..."}}`); `/logout` removes it. A stored key starting with
`!` is executed as a shell command when needed, like pi. Without a key the TUI still opens and
shows a hint, and prompts are refused with a message until you `/login`.

CLI: `rin auth login` (reads one line from stdin), `rin auth status`, `rin auth logout`.

### Slash command picker

Typing `/` opens a command picker above the input. Keep typing to filter, Up/Down to select, Tab
to complete, Enter to run the selected command (`/model` and `/note` complete with a trailing space
so you can type the argument), Esc closes the picker.

### Sessions & memory

- Messages are JSONL at `~/.rin/sessions/<id>.jsonl`; newest id in `~/.rin/last_session`.
- `rin -c` / `rin --session <id>` resume; the TUI shows `resumed session … (N messages)`.
- `./RIN.md` and `~/.rin/RIN.md` are loaded into the system prompt; `memory` tool or `/note`
  append notes; `/memory` prints them.

### Skills (Agent Skills / SKILL.md)

- Auto-detects skills so the repo's own workflows are followed:
  - project: `.agents/skills/`, `.rin/skills/`, `.claude/skills/`, `.pi/skills/` in the working
    directory and parent folders (monorepo friendly; skip hidden folders and `node_modules`)
  - user: only `~/.rin/skills/`
- A skill is a folder with `SKILL.md` (YAML frontmatter `name`, `description`; optional
  `disable-model-invocation: true`) plus optional `scripts/`, `references/`, `assets/`; a loose
  `.md` with a description at the root of a skills folder also works. Description is required.
- Project skills override user skills; the first skill with a given name wins.
- Progressive disclosure: the system prompt only advertises `<name>/<description>/<location>`; the
  model reads `SKILL.md` with the `read` tool when a task matches, and resolves bundled files
  relative to the skill directory.
- `rin skills` and the `/skills` command in the TUI / plain REPL list what was detected.

### Streaming

- Requests use `stream: true` with `stream_options: {"include_usage": true}`; the provider sends
  SSE `data:` chunks.
- `rin.stream.Accum` reassembles content deltas and streamed `tool_calls` fragments into the final
  assistant message, and reads `usage.prompt_tokens` / `completion_tokens` when present.
- CLI modes echo tokens to stdout as they arrive; the TUI appends them to the transcript through
  `Msg.Delta` and redraws.
- Compaction summaries use a non-streaming request (no need to stream them).

### Tokenizer & compaction

- `rin.tokenizer.Tokenizer` counts tokens for `msgs + tools`: a BPE-style heuristic over the raw
  JSON (word pieces, punctuation, digit runs, UTF-8 widths for Thai/CJK, 3 tokens per emoji) plus
  4 framing tokens per message.
- After every streamed reply it **calibrates** the ratio with the real `usage.prompt_tokens`
  (`Tokenizer.calibrate(actual, estimated_raw)`); the next request is estimated with that ratio.
- Before each model call, if the calibrated estimate exceeds `--compact-at` (default `100000`,
  env `RIN_COMPACT_AT`), older messages (before the latest `role:"user"`) are summarized by the
  model into one `[Earlier conversation summary]` message; the current turn is kept verbatim so
  tool-call/tool-result pairs stay valid. `/compact` runs it manually; the session file is
  rewritten.

### Update

`rin update` fetches the latest version from GitHub (`util/util.blood`); if it is newer than the
running binary it runs the curl installer in place to rebuild and replace the binary, otherwise it
prints `rin is already up to date (vX)`.

## Layout (follows `blood guide style`)

One package `rin`; each component is a folder whose files share `namespace rin.<folder>`, with
sibling `*_tests.blood` files (excluded from builds) holding the tests:

```
package.blood, package.lock      manifest + pinned deps
main.blood                       namespace rin — entry, flags, mode dispatch
cli/repl.blood                   rin.cli — usage text, plain REPL, env/key/cwd helpers
tui/app.blood                    rin.tui — App state, draw/update/on_event, SSE worker task
agent/agent.blood                rin.agent — Agent: loop, system prompt, compaction
provider/provider.blood          rin.provider — Provider: curl SSE stream, models, non-stream post
auth/auth.blood                  rin.auth — auth.json key storage, masking, !command keys
updater/updater.blood            rin.updater — version check and in-place curl installer update
stream/accum.blood               rin.stream — SSE Accum: deltas + tool_call fragments + usage
skills/skills.blood              rin.skills — Agent Skills discovery, frontmatter parsing, prompt section
tokenizer/tokenizer.blood        rin.tokenizer — Tokenizer: heuristic count + calibration
tools/tools.blood                rin.tools — Tools: specs + run for the five tools
session/session.blood            rin.session — Session: JSONL save/load/list/mark-last
memory/memory.blood              rin.memory — Memory: RIN.md load/append
util/util.blood                  rin.util — JSON/path/text helpers, wrapping, constants
*/`*_tests.blood`                unit tests (util, memory, tools, stream, tokenizer, skills, agent, tui)
```

## Tests

```bash
blood test          # 27 tests (needs Clang for the TUI TestApp test)
blood test --engine vm   # pure tests only (no TUI/host)
```

## Known limits (MVP)

- the tokenizer is a calibrated heuristic, not the model's exact vocabulary (no offline vocab)
- one provider (OpenCode Go); key lookup falls back to AtlasR's key file
- no git/worktree/tombstone features yet
- `edit` replaces all occurrences and is not fuzzy
- HTTP goes through the `curl` binary (avoids Blood's unaudited TLS stack)

## License

MIT
