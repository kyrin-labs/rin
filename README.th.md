# Rin Agent

coding agent แบบ CLI ที่เขียนด้วยภาษา [Blood](https://blood-lang.org) — ใช้ตรง ๆ คล้าย `pi`:
binary เดียว, 5 tools (`bash`, `read`, `write`, `edit`, `memory`), **ไม่มี permission gate** และรองรับ
provider เดียว: **OpenCode Go** · มี session บนดิสก์, memory ของโปรเจกต์ และ compaction เมื่อบทสนทนายาว

> สถานะ: prototype (MVP) — Chat Completions ผ่าน `curl`, ยังไม่ streaming

## Provider (คัดจาก AtlasR)

| อะไร | ค่า |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` |
| models list | `https://opencode.ai/inference/go/v1/models` |
| auth | `Authorization: Bearer $OPENCODE_GO_API_KEY` |
| headers | `x-opencode-session: <session-id>`, `x-opencode-client: rin` |
| model เริ่มต้น | `deepseek-v4.1-flash` (เปลี่ยนด้วย `--model` หรือ `RIN_MODEL`) |

คีย์อ่านจาก `OPENCODE_GO_API_KEY` (หรือ `RIN_API_KEY`) ถ้าไม่ตั้งจะ fallback ไป `~/.atlasr/opencode_go.key`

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
rin                                    # interactive session
rin "list the files in this repo"      # one-shot (บันทึก session ไว้)
rin -p "create hello.py that prints hi, run it with python3"
rin -c                                 # เล่น session ล่าสุดต่อ
rin --session s-...                    # เล่น session ที่ระบุ
rin sessions                           # ดู session ทั้งหมด
rin --model kimi-k3.1-pro
rin --cwd ~/some/repo
rin models
rin --help
```

### Interactive

```
rin> fix the failing test in tests/api.test.ts
rin> /compact
rin> /model deepseek-v4.1-flash
rin> /note this repo uses tabs
rin> /exit
```

คำสั่ง: `/help`, `/exit`, `/quit`, `/model <id>`, `/compact`, `/sessions`, `/new`, `/memory`, `/note <text>`

### Sessions

- ทุก run เขียนข้อความเป็น JSONL ที่ `~/.rin/sessions/<id>.jsonl`; id ล่าสุดเก็บที่ `~/.rin/last_session`
- `rin -c` เล่นต่อ session ล่าสุด; `rin --session <id>` เล่น session ที่ระบุ
- session id ถูกส่งเป็น header `x-opencode-session`
- `/new` ล้างประวัติในหน่วยความจำ เริ่ม context ใหม่ใน session เดิม

### Memory

- `./RIN.md` (โปรเจกต์) และ `~/.rin/RIN.md` (global) ถูกโหลดเข้า system prompt อัตโนมัติ
- โมเดลเรียก tool `memory` เพื่อเพิ่ม note ลง `./RIN.md` ได้
- `/note <text>` เพิ่ม bullet ลง `./RIN.md`; `/memory` แสดง memory ที่โหลดอยู่

### Compaction

- ก่อนเรียกโมเดลทุกครั้ง Rin ประเมินขนาดประวัติ (`chars / 4`) ถ้าเกิน `--compact-at`
  (ค่าเริ่มต้น `100000` tokens, env `RIN_COMPACT_AT`) จะสรุปข้อความเก่าเป็น
  `[Earlier conversation summary]` หนึ่งข้อความ และเก็บข้อความล่าสุดไว้ตามเดิม
- turn ปัจจุบัน (ตั้งแต่ user message ล่าสุด) ไม่ถูกยุบ เพื่อให้ tool call/result ยังจับคู่กันอยู่
- `/compact` สั่งเองได้ และ session file จะถูกเขียนใหม่เป็นประวัติที่ยุบแล้ว
- ทดสอบเร็ว ๆ ด้วย `--compact-at 50`

### Tools

- `bash`, `read`, `write`, `edit`, `memory` — ไม่มีคำถามขออนุญาต รันใน `--cwd` โดยตรง

## Layout

```
package.blood   Blood manifest (entry: rin.main)
main.blood      ทั้ง agent: CLI, REPL, sessions, memory, compaction, provider, tools, tests
```

## Tests

```bash
blood test --engine vm     # 12 unit tests (ไม่ต้องมี Clang)
```

## ข้อจำกัด (MVP)

- ยังไม่ streaming
- provider เดียว (OpenCode Go)
- ยังไม่มี tokenizer — compaction ใช้การประเมิน `chars / 4`
- ยังไม่มี git/worktree/tombstone
- `edit` แทนทุกที่และไม่ใช่ fuzzy match
- HTTP เรียกผ่าน `curl` เพื่อเลี่ยง TLS ที่ยังไม่ออดิตของ Blood

## License

MIT
