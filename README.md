# Rin Agent (MVP)

A minimal coding agent written in [Blood](https://blood-lang.org), built to be used plainly like `pi`:
one binary, four tools (`bash`, `read`, `write`, `edit`), **no permission gates** — and a single
provider for now: **OpenCode Go**.

> Status: early prototype (MVP). One-shot runs over the OpenAI-compatible Chat Completions API,
> non-streaming. Not affiliated with opencode / pi.

## Provider (copied from AtlasR)

Only OpenCode Go is wired in:

| what | value |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` |
| models list | `https://opencode.ai/inference/go/v1/models` |
| auth | `Authorization: Bearer $OPENCODE_GO_API_KEY` |
| headers | `x-opencode-session: rin-<pid>`, `x-opencode-client: rin` |
| default model | `deepseek-v4.1-flash` (override with `--model` or `RIN_MODEL`) |

The key is read from `OPENCODE_GO_API_KEY` (or `RIN_API_KEY`); if neither is set, Rin falls back to
`~/.atlasr/opencode_go.key` (the same key file AtlasR uses). `rin models` prints the raw `/models`
JSON so you can pick another id.

## Build

Needs Blood `0.0.22` and Clang 16+ (`$BLOOD_CC`), Linux x86-64-v3.

```bash
# install Blood (once)
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

# build
blood build -o rin
./rin --version
```

## Use

```bash
export OPENCODE_GO_API_KEY=...        # or rely on ~/.atlasr/opencode_go.key

rin "list the files in this repo and tell me what it does"
rin -p "create hello.py that prints hi, run it with python3"
rin --model kimi-k3.1-pro "fix the failing test"
rin --cwd ~/gh-project-ywei/sitebox "summarize the dashboard directory"
rin models
rin --help
```

Every run is one task: Rin builds a chat with a system prompt and tool schemas, calls the model,
executes any tool calls in the working directory, and loops until the model stops calling tools
(or `--max-steps`, default 30).

Tools:

- `bash` — `sh -c <command>` in the working directory
- `read` — read a text file (optional 1-based `offset`, `limit`)
- `write` — create or overwrite a file (creates parent directories)
- `edit` — replace all occurrences of `old` with `new` in a file

There are **no approval prompts**. Tools run directly in the target directory; use `--cwd` to point
Rin at the repo you mean.

## Layout

```
package.blood   Blood manifest (entry: rin.main)
main.blood      entire agent: CLI, provider call (curl), JSON parsing, tools, tests
```

## Tests

```bash
blood test --engine vm     # pure unit tests (no Clang needed)
```

## Known limits (MVP)

- one-shot only; no interactive session, no conversation persistence, no compaction
- no streaming output
- one provider (OpenCode Go); key lookup falls back to AtlasR's key file
- no git/worktree/tombstone features yet
- `edit` replaces all occurrences and does not use a fuzzy matcher
- HTTP goes through the `curl` binary so the MVP does not depend on the unaudited TLS stack of Blood

## License

MIT
