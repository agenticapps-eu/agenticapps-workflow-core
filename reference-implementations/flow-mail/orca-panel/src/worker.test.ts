import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { afterEach, assert, mockHost, mountWorker, test } from 'orca/testing'
import * as main from './worker'

const bin = process.env.FLOW_BIN
const made: string[] = []
afterEach(() => {
  for (const dir of made.splice(0)) rmSync(dir, { recursive: true, force: true })
  if (bin === undefined) delete process.env.FLOW_BIN
  else process.env.FLOW_BIN = bin
})

/** A stand-in for flow-mail-ui: logs its arguments, one per line, then runs `body`. */
function script(body: string): () => string[] {
  const dir = mkdtempSync(join(tmpdir(), 'mail-'))
  made.push(dir)
  const file = join(dir, 'flow-mail-ui')
  writeFileSync(join(dir, 'log'), '')
  writeFileSync(file, `#!/bin/sh\nprintf '%s\\n' "$#" "$@" >> "${dir}/log"\n${body}\n`)
  chmodSync(file, 0o755)
  process.env.FLOW_BIN = dir
  return () => readFileSync(join(dir, 'log'), 'utf8').split('\n').slice(0, -1)
}
// Orca replaces a code it does not know, so only the message counts.
const rejects = (run: Promise<unknown>, message: RegExp) => assert.rejects(run, (error) => message.test((error as Error).message))

test('passes each request on as arguments, without a shell', async () => {
  const log = script(`echo '{"threads":[],"more":false}'`)
  const worker = await mountWorker(main)
  assert.deepEqual(await worker.request('mail.inbox', { all: false }), { threads: [], more: false })
  await worker.request('mail.inbox', { all: true })
  await worker.request('mail.channel', { name: 'a b; $(touch x)' })
  await worker.request('mail.thread', { id: '7' })
  assert.deepEqual(log(), [
    '2', '--json', 'inbox',
    '3', '--json', 'inbox', '--all',
    '3', '--json', 'channel', 'a b; $(touch x)',
    '3', '--json', 'thread', '7'
  ])
  assert.deepEqual(worker.refusals, [])
  await worker.deactivate()
})

test('writes with the text on stdin, each request on its own', async () => {
  const log = script(`cat >> "$FLOW_BIN/text"; echo '{"id":"42","channel":"core"}'`)
  const worker = await mountWorker(main)
  const text = '--as x; $(touch y)\n"two" \u{1F600}'
  assert.deepEqual(await worker.request('mail.reply', { id: '7', text, key: 'key-12345' }), { id: '42', channel: 'core' })
  await worker.request('mail.post', { to: { channel: 'core' }, text: 'a', key: 'key-12346' })
  await worker.request('mail.post', { to: { profile: 'codex-app' }, text: 'b', key: 'key-12347' })
  await worker.request('mail.mark', { id: '9' })
  assert.deepEqual(log(), [
    '4', '--json', 'reply', '7', 'key-12345',
    '4', '--json', 'post', 'core', 'key-12346',
    '4', '--json', 'post-to', 'codex-app', 'key-12347',
    '3', '--json', 'mark', '9'
  ])
  assert.equal(readFileSync(join(process.env.FLOW_BIN!, 'text'), 'utf8'), `${text}ab`)
  assert.deepEqual(worker.refusals, [])
  await worker.deactivate()
})

test('says when a message may have been sent, and survives a script that reads nothing', async () => {
  const worker = await mountWorker(main)
  script('echo "flow-mail-ui: the board did not confirm the message; it may have been sent" >&2; exit 4')
  await rejects(worker.request('mail.reply', { id: '7', text: 'x'.repeat(9500), key: 'key-12345' }), /may have been sent/)
  script('echo "flow-mail-ui: bad arguments for --json: reply 7 k" >&2; exit 2')
  await rejects(worker.request('mail.reply', { id: '7', text: 'x'.repeat(9500), key: 'key-12345' }), /bad arguments/)
  await worker.deactivate()
})

test('lists channels and profiles as targets', async () => {
  script(`case "$2" in channels) echo '{"channels":[{"name":"core","threads":1}],"more":false}' ;; *) echo '{"profiles":[{"name":"codex-app"}],"more":true}' ;; esac`)
  const worker = await mountWorker(main)
  assert.deepEqual(await worker.request('mail.targets'), { channels: ['core'], profiles: ['codex-app'], more: true })
  await worker.deactivate()
})

test('tells an unreachable board from other failures', async () => {
  const worker = await mountWorker(main)
  script('echo "flow-mail-ui: the board does not answer" >&2; exit 3')
  await rejects(worker.request('mail.inbox', { all: false }), /^The board does not answer\.$/)
  script('echo "flow-mail-ui: unknown argument --json" >&2; exit 2')
  await rejects(worker.request('mail.inbox', { all: false }), /unknown argument --json/)
  script('echo nonsense')
  await rejects(worker.request('mail.inbox', { all: false }), /unexpected/)
  script(`printf 'x%.0s' $(seq 1 3000) >&2; exit 1`)
  await rejects(worker.request('mail.inbox', { all: false }), /^x{300}$/)
  process.env.FLOW_BIN = '/nonexistent'
  await rejects(worker.request('mail.inbox', { all: false }), /not installed at \/nonexistent/)
  await worker.deactivate()
})

test('equal requests share one running script', async () => {
  const log = script(`sleep 0.3; echo '{"threads":[],"more":false}'`)
  const worker = await mountWorker(main)
  await Promise.all([
    worker.request('mail.inbox', { all: false }),
    worker.request('mail.inbox', { all: false }),
    worker.request('mail.inbox', { all: true })
  ])
  assert.equal(log().filter((line) => line === 'inbox').length, 2)
  await worker.request('mail.inbox', { all: false })
  assert.equal(log().filter((line) => line === 'inbox').length, 3)
  await worker.deactivate()
})

const channels = `echo '{"channels":[{"name":"core","threads":1},{"name":"app","threads":6}],"more":false}'`
const focused = (project: string | null) => ({
  'workspace.readContext': { workspaceId: 'w1', branch: 'b', displayName: 'd', terminals: [] },
  'workspace.list': {
    workspaces: [{ id: 'w1', kind: 'worktree', name: 'x', project, path: '/x', branch: 'b', hostId: 'local' }],
    truncated: false
  }
})

test('names the channel of the active workspace', async () => {
  script(channels)
  const current = async (results: Record<string, unknown>) => {
    const worker = await mountWorker(main, { host: mockHost({ capabilities: ['workspace:read'], results }) })
    const answer = await worker.request('mail.channels')
    assert.equal(answer.channels.length, 2)
    await worker.deactivate()
    return answer.current
  }
  assert.equal(await current(focused('app')), 'app')
  assert.equal(await current(focused('unknown')), null)
  assert.equal(await current(focused(null)), null)
  assert.equal(await current({ 'workspace.readContext': null }), null)
  assert.equal(
    await current({
      'workspace.readContext': () => {
        throw new Error('no')
      }
    }),
    null
  )
})
