# Rin Agent (MVP)

coding agent ขนาดเล็กที่เขียนด้วยภาษา [Blood](https://blood-lang.org) — ใช้แบบตรง ๆ คล้าย `pi`:
binary เดียว, 4 tools (`bash`, `read`, `write`, `edit`), **ไม่มี permission gate** และรองรับ provider เดียว:
**OpenCode Go**

> สถานะ: prototype (MVP) — one-shot ผ่าน OpenAI-compatible Chat Completions, ยังไม่ streaming

## Provider (คัดจาก AtlasR)

| อะไร | ค่า |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` |
| models list | `https://opencode.ai/inference/go/v1/models` |
| auth | `Authorization: Bearer $OPENCODE_GO_API_KEY` |
| headers | `x-opencode-session: rin-<pid>`, `x-opencode-client: rin` |
| model เริ่มต้น | `deepseek-v4.1-flash` (เปลี่ยนด้วย `--model` หรือ `RIN_MODEL`) |

คีย์อ่านจาก `OPENCODE_GO_API_KEY` (หรือ `RIN_API_KEY`); ถ้าไม่ตั้ง จะ fallback ไปที่
`~/.atlasr/opencode_go.key` (คีย์เดียวกับ AtlasR) · `rin models` พิมพ์ JSON ของ `/models`

## Build

ต้องมี Blood `0.0.22` และ Clang 16+ (`$BLOOD_CC`), Linux x86-64-v3

```bash
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

blood build -o rin
./rin --version
```

## ใช้งาน

```bash
export OPENCODE_GO_API_KEY=...        # หรือใช้ ~/.atlasr/opencode_go.key
rin "list the files in this repo and tell me what it does"
rin -p "create hello.py that prints hi, run it with python3"
rin --model kimi-k3.1-pro "fix the failing test"
rin --cwd ~/gh-project-ywei/sitebox "summarize the dashboard directory"
rin models
rin --help
```

## Tools

- `bash` — รัน `sh -c <command>` ใน working directory
- `read` — อ่านไฟล์ (`offset`, `limit` แบบ 1-based ได้)
- `write` — สร้าง/เขียนทับไฟล์ (สร้าง parent dir ให้)
- `edit` — แทน `old` ด้วย `new` ทุกที่ในไฟล์

ไม่มีคำถามขออนุญาต — tool รันใน directory ที่ตั้งด้วย `--cwd` โดยตรง

## Tests

```bash
blood test --engine vm
```

## ข้อจำกัด (MVP)

- one-shot อย่างเดียว; ยังไม่มี session, memory, compaction
- ยังไม่ streaming
- provider เดียว (OpenCode Go)
- ยังไม่มี git/worktree/tombstone
- `edit` แทนทุกที่และไม่ใช่ fuzzy match
- HTTP เรียกผ่าน `curl` เพื่อเลี่ยง TLS ที่ยังไม่ออดิตของ Blood

## License

MIT
