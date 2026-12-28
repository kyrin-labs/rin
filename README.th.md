# Rin Agent

coding agent แบบ CLI ที่เขียนด้วยภาษา [Blood](https://blood-lang.org) — binary เดียว, มี TUI เต็มจอ
(แบบ Claude Code / pi), 5 tools (`bash`, `read`, `write`, `edit`, `memory`), **ไม่มี permission gate**
รองรับ provider เดียว: **OpenCode Go** · session เก็บลงดิสก์, memory ของโปรเจกต์โหลดอัตโนมัติ, บทสนทนายาวถูก compact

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
rin                                    # TUI เต็มจอ (ค่าเริ่มต้น)
rin --plain                            # REPL บรรทัดเดียว (ใช้กับ pipe ได้)
rin "list the files in this repo"      # one-shot (บันทึก session)
rin -c                                 # เล่น session ล่าสุดต่อ (TUI)
rin --session s-...                    # เล่น session ที่ระบุ
rin sessions                           # ดู session ทั้งหมด
rin --model kimi-k3.1-pro
rin --cwd ~/some/repo
rin models
rin --help
```

### TUI

หน้าจอเต็ม (alternate screen): header แสดง version, model, session id; transcript เลื่อนด้วย PgUp/PgDn;
input box อยู่ล่างสุด; บรรทัดท้ายเป็น status + ปุ่มลัด · พิมพ์แล้ว Enter · คำสั่ง: `/help`, `/exit`,
`/quit`, `/model <id>`, `/compact`, `/sessions`, `/new`, `/memory`, `/note <text>` · Ctrl+C ออก

### Sessions

- ทุก run เขียนข้อความเป็น JSONL ที่ `~/.rin/sessions/<id>.jsonl`; id ล่าสุดเก็บที่ `~/.rin/last_session`
- `rin -c` เล่นต่อ session ล่าสุด; `rin --session <id>` เล่น session ที่ระบุ; TUI แสดง `resumed session ... (N messages)`
- session id ถูกส่งเป็น header `x-opencode-session`

### Memory

- `./RIN.md` (โปรเจกต์) และ `~/.rin/RIN.md` (global) โหลดเข้า system prompt อัตโนมัติ
- โมเดลเรียก tool `memory` เพื่อเพิ่ม note ลง `./RIN.md`; `/note <text>` เพิ่ม bullet; `/memory` ดูที่โหลดอยู่

### Compaction

- ก่อนเรียกโมเดลทุกครั้งประเมินขนาด (`chars / 4`) ถ้าเกิน `--compact-at` (default `100000`, env `RIN_COMPACT_AT`)
  จะสรุปข้อความเก่าเป็น `[Earlier conversation summary]` โดยเก็บ turn ปัจจุบันไว้ทั้งก้อน (tool call/result จับคู่กัน)
  `/compact` สั่งเองได้ และ session file ถูกเขียนใหม่

## Components (สไตล์ OOP)

Blood ไม่มี class — แต่ละ component เป็น `struct` + methods ในไฟล์/namespace ของตัวเอง:

| ไฟล์ | namespace | component |
|---|---|---|
| `main.blood` | `rin` | CLI entry, flags, `--plain` REPL, one-shot |
| `tui_app.blood` | `rin.tui_app` | `App` — draw / update / on_event, slash commands, TUI runtime |
| `agent.blood` | `rin.agent` | `Agent` — conversation, model loop, compaction, system prompt |
| `provider.blood` | `rin.provider` | `Provider` — OpenCode Go chat/models ผ่าน curl |
| `tools.blood` | `rin.tools` | `Tools` — specs + run ของ bash/read/write/edit/memory |
| `session.blood` | `rin.session` | `Session` — JSONL save/load/list/mark-last |
| `memory.blood` | `rin.memory` | `Memory` — RIN.md load/append |
| `util.blood` | `rin.util` | JSON helpers, path/text helpers, wrapping, version constants |

## Tests

```bash
blood test                # 13 tests (util/memory/tools/tui) ต้องมี Clang สำหรับ TUI test
blood test --engine vm    # เฉพาะ pure tests
```

## ข้อจำกัด (MVP)

- ยังไม่ streaming — TUI จะค้างระหว่าง turn กำลังทำงาน
- provider เดียว (OpenCode Go)
- ยังไม่มี tokenizer — compaction ใช้ `chars / 4`
- ยังไม่มี git/worktree/tombstone
- `edit` แทนทุกที่และไม่ใช่ fuzzy
- HTTP ผ่าน `curl` (เลี่ยง TLS ที่ยังไม่ออดิตของ Blood)

## License

MIT
