# Rin Agent

coding agent แบบ CLI ที่เขียนด้วยภาษา [Blood](https://blood-lang.org) — binary เดียว, TUI เต็มจอ
(แบบ Claude Code / pi) ที่ **stream token ได้**, 5 tools (`bash`, `read`, `write`, `edit`, `memory`),
**ไม่มี permission gate**, provider เดียว: **OpenCode Go** · session เก็บลงดิสก์, memory ของโปรเจกต์โหลดอัตโนมัติ
บทสนทนายาวถูก compact ด้วย tokenizer ที่คาลิเบรตจาก usage จริง และ auto-detect skills (`SKILL.md`) ใน repo

## ติดตั้ง (Linux & macOS)

```bash
curl -fsSL https://raw.githubusercontent.com/kyrin-labs/rin/main/install.sh | sh
```

สคริปต์จะ:
- ติดตั้ง Blood `0.0.22` ลง `~/.blood` ให้ถ้ายังไม่มี (กำหนดเองได้ด้วย `BLOOD_HOME`, `BLOOD_VERSION`)
- ตรวจว่ามี `clang` (macOS: `xcode-select --install`; Linux: `apt install clang` / `dnf install clang` / `pacman -S clang`)
- ดาวน์โหลดซอร์ส, รัน `blood pkg fetch`, build `rin` และลง binary เดี่ยวที่ `~/.local/bin/rin` (ซอร์สเก็บที่ `~/.local/share/rin`)
- บอกบรรทัด `PATH` ถ้า `~/.local/bin` ยังไม่อยู่ใน PATH

ตัวแปรปรับแต่ง: `RIN_VERSION` (branch หรือ tag, default `main`), `RIN_PREFIX`, `RIN_BIN_DIR`,
`RIN_DATA_DIR`, `BLOOD_HOME`, `BLOOD_CC`

## Provider (คัดจาก AtlasR)

| อะไร | ค่า |
|---|---|
| base URL | `https://opencode.ai/inference/go` |
| chat completions | `https://opencode.ai/inference/go/v1/chat/completions` (SSE stream) |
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
rin --plain                            # REPL บรรทัดเดียว (pipe ได้, stream ออก stdout)
rin "list the files in this repo"      # one-shot (stream ออก stdout + บันทึก session)
rin -c                                 # เล่น session ล่าสุดต่อ (TUI)
rin --session s-...                    # เล่น session ที่ระบุ
rin sessions                           # ดู session ทั้งหมด
rin skills                             # ดู skills ที่เจอ
rin auth login                         # บันทึก OpenCode Go API key ลง ~/.rin/auth.json
rin auth status                        # ดูว่ามี key แล้วหรือยัง (แสดงแบบปิดบางส่วน)
rin auth logout                        # ลบ key ที่เก็บไว้
rin update                             # เช็ค GitHub แล้ว build/ติดตั้งเวอร์ชันล่าสุดทับให้
rin --model kimi-k3.1-pro
rin --cwd ~/some/repo
rin --compact-at 8000                  # ลดเกณฑ์ compaction (token)
rin models
rin --help
```

### TUI

หน้าจอเต็ม: header (version · model · session), transcript เลื่อนด้วย PgUp/PgDn, input box ล่างสุด,
status + ปุ่มลัดบรรทัดท้าย · คำตอบ **stream สด** ระหว่างโมเดลเขียน (worker task อ่าน SSE แล้วปลุก UI
ผ่าน WakeChannel) · Enter ส่ง · คำสั่ง `/help`, `/login`, `/logout`, `/exit`, `/quit`, `/model <id>`, `/compact`, `/sessions`,
`/new`, `/clear`, `/memory`, `/note <text>`, `/skills` · พิมพ์ `/` เพื่อเปิด picker · เมาส์ wheel เลื่อนดูข้อความได้ (PgUp/PgDn ก็ได้) · Ctrl+C ออก · ระหว่าง turn ทำงานจะขึ้น `busy` ไม่ให้ส่งซ้อน

### API key & /login (แบบ pi)

ลำดับการหา key: `OPENCODE_GO_API_KEY`, `OPENCODE_API_KEY` (แบบ pi), `RIN_API_KEY`,
`~/.rin/auth.json`, แล้ว `~/.atlasr/opencode_go.key` (ของเดิม)

ใน TUI พิมพ์ `/login` จะขึ้นช่องกรอกแบบซ่อน (`API key  ••••`) วาง key แล้ว Enter — บันทึกลง
`~/.rin/auth.json` (โหมด 600 รูปแบบ `{"opencode-go":{"type":"api_key","key":"..."}}`) และ
`/logout` ลบออก; key ที่ขึ้นต้นด้วย `!` จะถูกรันเป็น shell command เหมือน pi ถ้ายังไม่มี key
TUI ยังเปิดได้แต่จะขึ้น hint และไม่ยอมส่ง prompt จนกว่าจะ `/login`

CLI: `rin auth login` (อ่านหนึ่งบรรทัดจาก stdin), `rin auth status`, `rin auth logout`

### Slash command picker

พิมพ์ `/` จะขึ้นรายการคำสั่งเหนือช่องพิมพ์: พิมพ์ต่อเพื่อกรอง, Up/Down เลือก, Tab เติมคำสั่ง,
Enter รันคำสั่งที่เลือก (`/model`, `/note` จะเติมช่องว่างให้พิมพ์ argument ต่อ), Esc ปิดรายการ

### Sessions & memory

- ข้อความเป็น JSONL ที่ `~/.rin/sessions/<id>.jsonl`; id ล่าสุดที่ `~/.rin/last_session`
- `rin -c` / `rin --session <id>` เล่นต่อ; TUI แสดง `resumed session … (N messages)`
- `./RIN.md` และ `~/.rin/RIN.md` โหลดเข้า system prompt; tool `memory` หรือ `/note` เพิ่ม note; `/memory` ดู

### Skills (Agent Skills / SKILL.md)

- auto-detect skills เพื่อให้ทำตาม workflow ของ repo:
  - project: `.agents/skills/`, `.rin/skills/`, `.claude/skills/`, `.pi/skills/` ใน cwd และ folder แม่ (รองรับ monorepo; ข้าม folder ซ่อนกับ `node_modules`)
  - user: เฉพาะ `~/.rin/skills/`
- skill = folder ที่มี `SKILL.md` (frontmatter `name`, `description`, จะใส่ `disable-model-invocation: true` ด้วยก็ได้) พร้อม `scripts/`, `references/`, `assets/`; หรือไฟล์ `.md` เดี่ยวที่มี description วางที่ root ของ skills folder · ต้องมี description
- project ทับ user; ชื่อซ้ำกันใช้ตัวที่เจอก่อน
- progressive disclosure: system prompt ใส่แค่ `<name>/<description>/<location>`; โมเดลจะอ่าน `SKILL.md` ด้วย tool `read` เมื่อตรงงาน แล้วใช้ไฟล์ใน skill ตาม directory นั้น
- `rin skills` และ `/skills` ใน TUI / plain REPL ดูรายการที่เจอ

### Streaming

- ส่ง `stream: true` + `stream_options: {"include_usage": true}`; provider ส่ง SSE `data:` chunks
- `rin.stream.Accum` ประกอบ content delta + fragment ของ `tool_calls` เป็น assistant message สมบูรณ์
  และอ่าน `usage.prompt_tokens` / `completion_tokens`
- CLI echo token ออก stdout ทันที; TUI รับ `Msg.Delta` แล้วอัปเดต transcript/redraw
- compaction summary ใช้ request แบบไม่ stream

### Tokenizer & compaction

- `rin.tokenizer.Tokenizer` นับ token ของ `msgs + tools`: heuristic แบบ BPE บน JSON (word piece,
  punctuation, digit run, ความกว้าง UTF-8 ของไทย/CJK, emoji 3 token) + framing 4 token ต่อ message
- หลังทุก reply ที่ stream จะ **calibrate** ด้วย `usage.prompt_tokens` จริง (`Tokenizer.calibrate`)
  แล้ว request ถัดไปใช้ ratio นั้น
- ก่อนเรียกโมเดลทุกครั้ง ถ้าค่าที่คาลิเบรตแล้วเกิน `--compact-at` (default `100000`, env `RIN_COMPACT_AT`)
  จะสรุปข้อความเก่า (ก่อน `role:"user"` ล่าสุด) เป็น `[Earlier conversation summary]` โดยเก็บ turn ปัจจุบันไว้ทั้งก้อน
  `/compact` สั่งเองได้ และ session file ถูกเขียนใหม่

### Update

`rin update` เช็คเวอร์ชันล่าสุดจาก GitHub (`util/util.blood`) ถ้ามีใหม่กว่าจะรัน installer ผ่าน curl
build และแทน binary เดิมให้; ถ้าเท่ากันจะขึ้น `rin is already up to date (vX)`

## Layout (ตาม `blood guide style`)

package เดียว `rin`; แต่ละ component เป็น folder ที่ไฟล์ใช้ `namespace rin.<folder>` และมี
`*_tests.blood` คู่กัน (ไม่ถูก build):

```
package.blood, package.lock      manifest + deps ที่ pin แล้ว
main.blood                       namespace rin — entry, flags, dispatch
cli/repl.blood                   rin.cli — usage, REPL, helper env/key/cwd
tui/app.blood                    rin.tui — App state, draw/update/on_event, worker task
agent/agent.blood                rin.agent — Agent: loop, system prompt, compaction
provider/provider.blood          rin.provider — Provider: curl SSE stream, models, post
auth/auth.blood                  rin.auth — เก็บ key ใน auth.json, mask, key แบบ !command
updater/updater.blood            rin.updater — เช็คเวอร์ชัน + รัน curl installer อัปเดตทับ
stream/accum.blood               rin.stream — Accum: SSE deltas + tool_call + usage
skills/skills.blood              rin.skills — ค้นหา Agent Skills, parse frontmatter, prompt section
tokenizer/tokenizer.blood        rin.tokenizer — Tokenizer: heuristic + calibration
tools/tools.blood                rin.tools — Tools: specs + run ของ 5 tools
session/session.blood            rin.session — Session: JSONL save/load/list/mark-last
memory/memory.blood              rin.memory — Memory: RIN.md load/append
util/util.blood                  rin.util — helper JSON/path/text, wrapping, constants
*/`*_tests.blood`                unit tests (util, memory, tools, stream, tokenizer, skills, agent, tui)
```

## Tests

```bash
blood test                # 27 tests (ต้องมี Clang สำหรับ TUI TestApp test)
blood test --engine vm    # เฉพาะ pure tests (ไม่มี TUI/host)
```

## ข้อจำกัด (MVP)

- tokenizer เป็น heuristic ที่คาลิเบรตแล้ว ไม่ใช่ vocabulary จริงของโมเดล (ไม่มี vocab offline)
- provider เดียว (OpenCode Go)
- ยังไม่มี git/worktree/tombstone
- `edit` แทนทุกที่และไม่ใช่ fuzzy
- HTTP ผ่าน `curl` (เลี่ยง TLS ที่ยังไม่ออดิตของ Blood)

## License

MIT
