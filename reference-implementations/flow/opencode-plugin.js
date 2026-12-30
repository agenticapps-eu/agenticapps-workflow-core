/*
# flow-version: 1.0.0

agenticapps-flow.js - runs the flow session hooks in OpenCode (ADR-0040).

bind-flow.sh installs it in ~/.config/opencode/plugins. The logic is in the
flow-session-* scripts; this file only calls them and hands on what they print.
OpenCode runs every export as a plugin, so there is only one.
*/
import { execFile, execFileSync, spawn } from "node:child_process"
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { homedir, tmpdir } from "node:os"
import { basename, join } from "node:path"

const BIN = process.env.FLOW_BIN || join(homedir(), ".agenticapps", "bin")
const HOST = ["--host", "opencode"]

// The stdout of a command, or nothing when it is missing, fails or takes too long.
const run = (file, args, { input = "", env = {}, timeout }) =>
  new Promise((resolve) => {
    const child = execFile(file, args, { env: { ...process.env, ...env }, timeout, killSignal: "SIGKILL" }, (err, out) => resolve(err ? "" : out))
    child.stdin?.on("error", () => {})
    child.stdin?.end(input)
  })

// An agent above this process: this is its reviewer or helper, and the pane's
// lock, whose id was inherited, is that agent's.
function nested() {
  let pid = process.ppid
  for (let n = 0; pid > 1 && n < 40; n++) {
    let line
    try { line = execFileSync("ps", ["-o", "ppid=,comm=", "-p", String(pid)], { encoding: "utf8" }) } catch { return false }
    const [, ppid, comm] = /^\s*(\d+)\s+(.*)/.exec(line) ?? []
    if (!ppid) return false
    if (["claude", "codex", "opencode"].includes(basename(comm.trim()))) return true
    pid = Number(ppid)
  }
  return false
}

// The variables that flow-session-start exported to this file.
async function exported(file) {
  const names = [...readFileSync(file, "utf8").matchAll(/^export (\w+)=/gm)].map((m) => m[1])
  if (!names.length) return {}
  const out = await run("/bin/bash", ["-c", '. "$1"; shift; for n; do printf "%s\\0" "${!n}"; done', "flow", file, ...names], { timeout: 3000 })
  const values = out.split("\0")
  return Object.fromEntries(names.map((name, i) => [name, values[i] ?? ""]))
}

// Kept by the process, because a reload of the configuration makes a new plugin:
// directory -> the sessions that started there and the last of them.
const started = (globalThis[Symbol.for("agenticapps-flow")] ??= new Map())

export const AgenticappsFlow = async ({ client, directory }) => {
  if (nested()) return {}
  const processStart = Date.now() - process.uptime() * 1000
  if (!started.has(directory)) started.set(directory, { seen: new Set(), last: "" })
  const own = started.get(directory)
  const context = new Map() // session id -> what flow-session-start printed
  let main = "" // the session whose start ran last
  let env = {}
  let queue = Promise.resolve()

  async function start(session) {
    const source = !own.seen.has(session.id) && session.time.created >= processStart ? "startup" : "resume"
    const dir = mkdtempSync(join(tmpdir(), "flow-oc."))
    try {
      const file = join(dir, "env")
      writeFileSync(file, "")
      const input = JSON.stringify({ cwd: directory, session_id: session.id, source })
      main = own.last = session.id
      own.seen.add(main)
      context.set(main, await run(join(BIN, "flow-session-start"), HOST, { input, env: { CLAUDE_ENV_FILE: file }, timeout: 30000 }))
      env = { ...(await exported(file)), FLOW_OPENCODE_SESSION: main }
    } finally {
      rmSync(dir, { recursive: true, force: true })
    }
  }

  async function message(sessionID, output) {
    let timer
    const late = new Promise((resolve) => { timer = setTimeout(resolve, 3000) })
    const session = (await Promise.race([client.session.get({ path: { id: sessionID } }), late]).finally(() => clearTimeout(timer)))?.data
    if (!session || session.parentID) return
    if (sessionID !== main) await start(session)
    const input = JSON.stringify({ cwd: directory, session_id: sessionID })
    const text = await run(join(BIN, "flow-session-prompt"), HOST, { input, timeout: 3000 })
    const last = output.parts.at(-1)
    if (text && last) output.parts.push({ id: `${last.id}f`, sessionID, messageID: last.messageID, type: "text", text, synthetic: true })
  }

  return {
    "chat.message": ({ sessionID }, output) => (queue = queue.then(() => message(sessionID, output)).catch(() => {})),
    "experimental.chat.system.transform": async ({ sessionID }, output) => {
      const text = context.get(sessionID)
      if (text) output.system.push(text)
    },
    "shell.env": async (_, output) => { Object.assign(output.env, env) },
    // Also called when OpenCode reloads its configuration: the end counts only
    // once the process is gone.
    dispose: async () => {
      if (!own.last) return
      const wait = 'n=0; while kill -0 "$1" 2>/dev/null; do n=$((n + 1)); [ "$n" -le 50 ] || exit 0; sleep 0.2; done; printf %s "$3" | "$2" --host opencode'
      const input = JSON.stringify({ cwd: directory, session_id: own.last, reason: "other" })
      spawn("/bin/sh", ["-c", wait, "flow", String(process.pid), join(BIN, "flow-session-end"), input], { cwd: "/", detached: true, stdio: "ignore" }).unref()
    },
  }
}
