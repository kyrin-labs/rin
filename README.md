# Rin Agent

A coding agent CLI written in [Blood](https://blood-lang.org) — usable plainly like `pi`:
one binary, five tools (`bash`, `read`, `write`, `edit`, `memory`), **no permission gates**, and a
single provider for now: **OpenCode Go**. It keeps sessions on disk, loads project memory, and
compacts long conversations into a summary.

> Status: prototype (MVP). Chat Completions over `curl`, non-streaming. Not affiliated with
> opencode / pi.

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

rin                                    # interactive session
rin "list the files in this repo"      # one-shot; the session is saved
rin -p "create hello.py that prints hi, run it with python3"
rin -c                                 # continue the most recent session
rin --session s-...                    # resume a specific session
rin sessions                           # list saved sessions
rin --model kimi-k3.1-pro              # pick another model
rin --cwd ~/some/repo                  # work in another directory
rin models
rin --help
```

### Interactive mode

```
rin> fix the failing test in tests/api.test.ts
rin> /compact
rin> /model deepseek-v4.1-flash
rin> /note this repo uses tabs
rin> /exit
```

Commands: `/help`, `/exit`, `/quit`, `/model <id>`, `/compact`, `/sessions`, `/new`, `/memory`,
`/note <text>`. Anything else is sent to the model.

### Sessions

- Every run writes messages as JSONL to `~/.rin/sessions/<id>.jsonl`; the newest id is kept in
  `~/.rin/last_session`.
- `rin -c` / `rin --continue` resumes the last session; `rin --session <id>` resumes a specific one.
- The session id doubles as the `x-opencode-session` header for the provider.
- Interactive `/new` clears the in-memory history and starts a fresh context in the same session.

### Memory

- `./RIN.md` (project) and `~/.rin/RIN.md` (global) are loaded into the system prompt automatically.
- The model can call the `memory` tool to append a durable note to `./RIN.md`.
- `/note <text>` appends a bullet to `./RIN.md`; `/memory` shows what is currently loaded.

### Compaction

- Before each model call Rin estimates history size (`chars / 4`). When it exceeds
  `--compact-at` (default `100000` tokens, env `RIN_COMPACT_AT`), older messages are summarized by
  the model into one `[Earlier conversation summary]` message and kept messages stay verbatim.
- Current turn (from the latest user message) is never compacted, so tool-call/tool-result pairs
  stay valid.
- `/compact` runs it manually; the session file is rewritten to the compacted history.
- `--compact-at 50` is handy to see it trigger in a test.

### Tools

- `bash` — `sh -c <command>` in the working directory
- `read` — read a text file (optional 1-based `offset`, `limit`)
- `write` — create or overwrite a file (creates parent directories)
- `edit` — replace all occurrences of `old` with `new` in a file
- `memory` — append a note to `./RIN.md`

There are **no approval prompts**. Tools run directly in the target directory; use `--cwd` to point
Rin at the repo you mean.

## Layout

```
package.blood   Blood manifest (entry: rin.main)
main.blood      entire agent: CLI, REPL, sessions, memory, compaction, provider, tools, tests
```

## Tests

```bash
blood test --engine vm     # 12 pure unit tests (no Clang needed)
```

## Known limits (MVP)

- non-streaming output
- one provider (OpenCode Go); key lookup falls back to AtlasR's key file
- no tokenizer: compaction uses a `chars / 4` estimate instead of real token counts
- no git/worktree/tombstone features yet
- `edit` replaces all occurrences and does not use a fuzzy matcher
- HTTP goes through the `curl` binary so the MVP does not depend on the unaudited TLS stack of Blood

## License

MIT
