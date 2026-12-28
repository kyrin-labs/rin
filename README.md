# Rin Agent

A coding agent CLI written in [Blood](https://blood-lang.org) — one binary, a full-screen TUI
(like Claude Code / pi), five tools (`bash`, `read`, `write`, `edit`, `memory`), **no permission
gates**, and a single provider for now: **OpenCode Go**. Sessions persist to disk, project memory is
loaded automatically, and long conversations are compacted into a summary.

> Status: prototype (MVP). Chat Completions over `curl`, non-streaming.

## Provider (copied from AtlasR)

| what | value |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` |
| models list | `https://opencode.ai/inference/go/v1/models` |
| auth | `Authorization: Bearer $OPENCODE_GO_API_KEY` |
| headers | `x-opencode-session: <session-id>`, `x-opencode-client: rin` |
| default model | `deepseek-v4.1-flash` (override with `--model` or `RIN_MODEL`) |

The key is read from `OPENCODE_GO_API_KEY` (or `RIN_API_KEY`); if neither is set, Rin falls back to
`~/.atlasr/opencode_go.key`. `rin models` prints the raw `/models` JSON.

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
rin --plain                            # line-mode REPL (pipe-friendly)
rin "list the files in this repo"      # one-shot; session is saved
rin -c                                 # resume the most recent session (TUI)
rin --session s-...                    # resume a specific session
rin sessions                           # list saved sessions
rin --model kimi-k3.1-pro
rin --cwd ~/some/repo
rin models
rin --help
```

### TUI

Full-screen terminal UI (alternate screen): header shows version, model and session id; the
transcript scrolls with PgUp/PgDn; the input box sits at the bottom; status + key hints on the last
line. Type a request and press Enter. Commands: `/help`, `/exit`, `/quit`, `/model <id>`,
`/compact`, `/sessions`, `/new`, `/memory`, `/note <text>`. Ctrl+C quits.

### Sessions

- Every run writes messages as JSONL to `~/.rin/sessions/<id>.jsonl`; the newest id is kept in
  `~/.rin/last_session`.
- `rin -c` resumes the last session; `rin --session <id>` resumes a specific one; the TUI shows
  `resumed session … (N messages)`.
- The session id doubles as the `x-opencode-session` header for the provider.

### Memory

- `./RIN.md` (project) and `~/.rin/RIN.md` (global) are loaded into the system prompt automatically.
- The model can call the `memory` tool to append a durable note to `./RIN.md`; `/note <text>`
  appends a bullet; `/memory` shows what is loaded.

### Compaction

- Before each model call Rin estimates history size (`chars / 4`). Above `--compact-at`
  (default `100000`, env `RIN_COMPACT_AT`) older messages are summarized by the model into one
  `[Earlier conversation summary]` message; the current turn is kept verbatim so tool-call/tool-result
  pairs stay valid. `/compact` runs it manually; the session file is rewritten.

## Components (OOP layout)

Blood has no classes, so each component is a `struct` with methods in its own file/namespace:

| file | namespace | component |
|---|---|---|
| `main.blood` | `rin` | CLI entry, flags, `--plain` REPL, one-shot |
| `tui_app.blood` | `rin.tui_app` | `App` — draw / update / on_event, slash commands, TUI runtime |
| `agent.blood` | `rin.agent` | `Agent` — conversation, model loop, compaction, system prompt |
| `provider.blood` | `rin.provider` | `Provider` — OpenCode Go chat/models over curl |
| `tools.blood` | `rin.tools` | `Tools` — specs + run for bash/read/write/edit/memory |
| `session.blood` | `rin.session` | `Session` — JSONL save/load/list/mark-last |
| `memory.blood` | `rin.memory` | `Memory` — RIN.md load/append |
| `util.blood` | `rin.util` | JSON helpers, path/text helpers, wrapping, version constants |

## Tests

```bash
blood test      # 13 tests (util/memory/tools/tui), needs Clang for the TUI test
blood test --engine vm   # pure tests only
```

## Known limits (MVP)

- non-streaming output; the TUI blocks while a turn is running
- one provider (OpenCode Go); key lookup falls back to AtlasR's key file
- no tokenizer: compaction uses a `chars / 4` estimate
- no git/worktree/tombstone features yet
- `edit` replaces all occurrences and is not fuzzy
- HTTP goes through the `curl` binary (avoids Blood's unaudited TLS stack)

## License

MIT
