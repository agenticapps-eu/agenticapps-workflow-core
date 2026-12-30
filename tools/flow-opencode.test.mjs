// flow-opencode.test.mjs - reference-implementations/flow/opencode-plugin.js.
//
// Loads the plugin as OpenCode does and calls its hooks. The flow scripts are
// stand-ins that record their payload; nothing here touches the real HOME.
//
// Usage: node --test tools/flow-opencode.test.mjs
import { test } from "node:test"
import assert from "node:assert/strict"
import { spawn } from "node:child_process"
import { chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..")
const TMP = mkdtempSync(join(tmpdir(), "flow-oc-test."))
process.on("exit", () => rmSync(TMP, { recursive: true, force: true }))
const PLUGIN = join(TMP, "plugin.mjs")
copyFileSync(join(ROOT, "reference-implementations/flow/opencode-plugin.js"), PLUGIN)

mkdirSync(join(TMP, "stubs")); mkdirSync(join(TMP, "tmp"))
copyFileSync(join(ROOT, "tools/flow-stubs/ps"), join(TMP, "stubs/ps")); chmodSync(join(TMP, "stubs/ps"), 0o755)
process.env.PATH = `${join(TMP, "stubs")}:${process.env.PATH}`
process.env.TMPDIR = join(TMP, "tmp")
process.env.FAKE_PS = join(TMP, "ps")
for (const k of ["BEADS_DIR", "DATABASE_URL", "CLAUDE_ENV_FILE"]) delete process.env[k]
const above = (comm) => writeFileSync(process.env.FAKE_PS, `9000 9001 bash\n9001 9002 ${comm}\n9002 1 launchd\n`)

const START = `cat >> "$LOG"; echo " start $*" >> "$LOG"
printf 'export BEADS_DIR=%q\\n' "/s/a b's" >> "$CLAUDE_ENV_FILE"
printf 'export DATABASE_URL=%q\\n' 'postgres://u@h:1/d' >> "$CLAUDE_ENV_FILE"
echo "## epic e1"`
const PROMPT = `cat >> "$LOG"; echo " prompt $*" >> "$LOG"; cat "$LOG.mail" 2>/dev/null`
const END = `cat >> "$LOG"; echo " end $*" >> "$LOG"`
let n = 0
function hooks({ start = START, prompt = PROMPT, end = END } = {}) {
  const dir = join(TMP, `bin${++n}`); mkdirSync(dir)
  for (const [k, v] of Object.entries({ start, prompt, end })) {
    if (v === null) continue
    writeFileSync(join(dir, `flow-session-${k}`), `#!/bin/bash\nLOG='${dir}/log'\n${v}\n`, { mode: 0o755 })
  }
  process.env.FLOW_BIN = dir
  return { log: () => (existsSync(`${dir}/log`) ? readFileSync(`${dir}/log`, "utf8") : ""), mail: (t) => writeFileSync(`${dir}/log.mail`, t) }
}
const sessions = {
  A: { id: "A", time: { created: Date.now() + 1000 } },
  B: { id: "B", time: { created: Date.now() + 2000 } },
  FRESH: { id: "FRESH", time: { created: Date.now() + 1000 } },
  OLD: { id: "OLD", time: { created: 1000 } },
  KID: { id: "KID", parentID: "A", time: { created: Date.now() + 1000 } },
}
const client = { session: { get: async ({ path }) => ({ data: sessions[path.id] }) } }
let loads = 0
async function load() {
  const mod = await import(`${PLUGIN}?${++loads}`)
  assert.equal(Object.keys(mod).length, 1, "OpenCode runs every export as a plugin")
  return Object.values(mod)[0]({ client, directory: "/w/one", worktree: "/w/one" })
}
const say = async (p, id) => {
  const o = { message: { id: "msg_1" }, parts: [{ id: "prt_1", sessionID: id, messageID: "msg_1", type: "text", text: "hi" }] }
  await p["chat.message"]?.({ sessionID: id }, o)
  return o.parts
}
const system = async (p, id) => { const o = { system: ["base"] }; await p["experimental.chat.system.transform"]?.({ sessionID: id }, o); return o.system }
const env = async (p, id) => { const o = { env: {} }; await p["shell.env"]?.({ cwd: "/w/one", sessionID: id }, o); return o.env }
const until = async (f) => { for (let i = 0; i < 60 && !f(); i++) await new Promise((r) => setTimeout(r, 50)); return f() }
const count = (s, w) => s.split(w).length - 1

test("the first message starts the session, once, and its text is in every model call", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  await say(p, "A"); await say(p, "A")
  assert.match(h.log(), /^\{"cwd":"\/w\/one","session_id":"A","source":"startup"\} start --host opencode$/m)
  assert.equal(count(h.log(), " start "), 1)
  assert.deepEqual(await system(p, "A"), ["base", "## epic e1\n"])
  assert.deepEqual(await system(p, "A"), ["base", "## epic e1\n"])
})

test("the exported variables and the session id reach the shell, quotes intact", async () => {
  above("zsh"); hooks(); const p = await load()
  assert.deepEqual(await env(p, "A"), {})
  await say(p, "A")
  const want = { BEADS_DIR: "/s/a b's", DATABASE_URL: "postgres://u@h:1/d", FLOW_OPENCODE_SESSION: "A" }
  assert.deepEqual(await env(p, "A"), want)
  assert.deepEqual(await env(p, "KID"), want)
  assert.deepEqual(readdirSync(process.env.TMPDIR), [])
})

test("a session from before this process is resumed", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  await say(p, "OLD")
  assert.match(h.log(), /"session_id":"OLD","source":"resume"/)
})

test("a second session in the process starts too; going back resumes the first", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  await say(p, "A"); await say(p, "B"); await say(p, "A")
  assert.match(h.log(), /"session_id":"B","source":"startup"/)
  assert.match(h.log(), /"session_id":"A","source":"resume"/)
  assert.equal((await env(p, "A")).FLOW_OPENCODE_SESSION, "A")
})

test("new mail becomes a part of the message", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  assert.equal((await say(p, "A")).length, 1)
  h.mail("flow-mail: 1 new unread thread\n")
  const parts = await say(p, "A")
  assert.equal(parts.length, 2)
  assert.deepEqual({ ...parts[1], id: "" }, { id: "", sessionID: "A", messageID: "msg_1", type: "text", text: "flow-mail: 1 new unread thread\n", synthetic: true })
  assert.ok(parts[1].id.startsWith("prt_") && parts[1].id > parts[0].id)
})

test("a subagent and an unknown session run no hook", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  await say(p, "KID"); await say(p, "nobody")
  assert.equal(h.log(), "")
  assert.deepEqual(await system(p, "KID"), ["base"])
})

for (const agent of ["claude", "/opt/x/codex", "opencode"])
  test(`below ${agent} the plugin does nothing`, async () => {
    above(agent); const h = hooks(); const p = await load()
    await say(p, "A"); await p.dispose?.()
    assert.deepEqual(await env(p, "A"), {})
    assert.equal(h.log(), "")
  })

test("hooks that are missing, fail or print nothing stop no message", async () => {
  above("zsh")
  for (const s of [{ start: null, prompt: null }, { start: "exit 1", prompt: "echo x; exit 1" }, { start: "exit 0", prompt: "exit 0" }]) {
    hooks(s); const p = await load()
    assert.equal((await say(p, "A")).length, 1)
    assert.deepEqual(await system(p, "A"), ["base"])
  }
})

test("a prompt hook that hangs costs three seconds", async () => {
  above("zsh"); hooks({ prompt: "sleep 20" }); const p = await load()
  const t = Date.now(); await say(p, "A")
  assert.ok(Date.now() - t < 5000)
})

const child = (code) => spawn(process.execPath, ["--input-type=module", "-e", `
  const [P] = Object.values(await import(${JSON.stringify(PLUGIN)}))
  const p = await P({ client: { session: { get: ({ path }) => path.id === "HANG" ? new Promise(() => {}) : Promise.resolve({ data: { id: "A", time: { created: 1 } } }) } }, directory: "/w/one" })
  ${code}`], { stdio: "inherit" })

test("the end runs after the process is gone, with the last session", async () => {
  above("zsh"); const h = hooks()
  const c = child(`const o = { message: {}, parts: [] }; await p["chat.message"]({ sessionID: "A" }, o); await p.dispose()`)
  await new Promise((r) => c.on("exit", r))
  assert.ok(await until(() => / end --host opencode/.test(h.log())), h.log())
  assert.match(h.log(), /"session_id":"A","reason":"other"\} end/)
})

test("unloaded while the process goes on: no end", async () => {
  above("zsh"); const h = hooks(); const p = await load()
  await say(p, "A"); await p.dispose()
  await new Promise((r) => setTimeout(r, 1500))
  assert.doesNotMatch(h.log(), / end /)
})

test("reloaded, then quit without another message: the end still runs", async () => {
  above("zsh"); const h = hooks()
  const c = child(`const o = { message: {}, parts: [] }; await p["chat.message"]({ sessionID: "A" }, o)
    const [R] = Object.values(await import(${JSON.stringify(PLUGIN + "?reloaded")}))
    await (await R({ client: {}, directory: "/w/one" })).dispose()`)
  await new Promise((r) => c.on("exit", r))
  assert.ok(await until(() => / end --host opencode/.test(h.log())), h.log())
})

test("the next message after a reload resumes the session", async () => {
  above("zsh"); const h = hooks()
  await say(await load(), "FRESH")
  const p = await load(); await say(p, "FRESH")
  assert.match(h.log(), /"FRESH","source":"startup"[^]*"FRESH","source":"resume"/)
  assert.equal((await env(p, "FRESH")).BEADS_DIR, "/s/a b's")
})

test("a session lookup that hangs costs three seconds and no later message", async () => {
  above("zsh"); const h = hooks()
  const c = child(`const say = (id) => p["chat.message"]({ sessionID: id }, { message: {}, parts: [] })
    await say("HANG"); await say("A")`)
  const code = await Promise.race([new Promise((r) => c.on("exit", r)), new Promise((r) => setTimeout(r, 8000, "hung"))])
  c.kill("SIGKILL")
  assert.equal(code, 0)
  assert.equal(count(h.log(), " start "), 1)
})

test("no session, no end", async () => {
  above("zsh"); const h = hooks()
  await new Promise((r) => child("await p.dispose()").on("exit", r))
  await new Promise((r) => setTimeout(r, 600))
  assert.equal(h.log(), "")
})
