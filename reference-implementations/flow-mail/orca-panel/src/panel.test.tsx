import { afterEach, assert, beforeEach, hostError, mockHost, mount, test, type TestPanel } from 'orca/testing'
import * as panelModule from './panel'
import type { Message, Thread } from './protocol'

const AT = '2026-12-22T10:00:00.000Z'
const thread = (id: string, more: Partial<Thread> = {}): Thread => ({
  id, channel: 'core', subject: `subject ${id}`, from: 'codex-app', at: AT, unread: 1, replies: null, labels: {}, ...more
})
const message = (id: string, more: Partial<Message> = {}): Message => ({
  id, from: 'codex-app', at: AT, text: `text ${id}`, cut: false, deleted: false, labels: {}, ...more
})
const conversation = (id: string, messages = [message(id)], left_out = 0) => ({ thread: id, channel: 'core', messages, left_out })

// The panel's timer and clock, run by hand.
let now = 0
let ticks = new Set<() => void>()
const real = { setInterval, clearInterval, now: Date.now }
let panel: TestPanel | undefined
beforeEach(() => {
  now = Date.parse(AT)
  ticks = new Set()
  Date.now = () => now
  globalThis.setInterval = ((run: () => void) => (ticks.add(run), run)) as never
  globalThis.clearInterval = ((run: () => void) => void ticks.delete(run)) as never
})
afterEach(async () => {
  await panel?.unmount()
  panel = undefined
  Object.assign(globalThis, { setInterval: real.setInterval, clearInterval: real.clearInterval })
  Date.now = real.now
})
async function pass(seconds: number): Promise<void> {
  for (let i = 0; i < seconds; i++) {
    now += 1000
    for (const run of ticks) run()
  }
  await panel!.settled()
}
type Requests = NonNullable<NonNullable<Parameters<typeof mockHost>[0]>['requests']>
async function open(requests: Requests, visible = true): Promise<{ panel: TestPanel; calls: string[] }> {
  const calls: string[] = []
  const defaults: Requests = {
    'mail.inbox': ({ all }) => ({ threads: all ? [thread('7'), thread('3', { unread: 0 })] : [thread('7')], more: false }),
    'mail.channels': () => ({ channels: [{ name: 'core', threads: 1 }, { name: 'app', threads: 6 }], more: false, current: 'app' }),
    'mail.channel': ({ name }) => ({ threads: [thread('9', { channel: name, unread: null })], more: true }),
    'mail.thread': ({ id }) => conversation(id)
  }
  const all = { ...defaults, ...requests } as Record<string, (input: never) => unknown>
  const logged = Object.fromEntries(
    Object.entries(all).map(([name, run]) => [name, (input: never) => (calls.push(name), run(input))])
  )
  panel = await mount(panelModule, { host: mockHost({ capabilities: ['workspace:read'], requests: logged as Requests }), visible })
  return { panel, calls }
}
/** Redraws, also while a request is open; settled() alone would wait for it. */
const redraw = () => Promise.race([panel!.settled(), new Promise((done) => setTimeout(done, 50))])
const shows = (text: string | RegExp) => panel!.find({ text }) !== null
const clean = () => {
  assert.deepEqual(panel!.errors, [])
  assert.deepEqual(panel!.warnings, [])
  assert.deepEqual(panel!.refusals, [])
}
function later<T>() {
  let resolve!: (value: T) => void
  let reject!: (error: Error) => void
  const promise = new Promise<T>((yes, no) => ((resolve = yes), (reject = no)))
  return { promise, resolve, reject }
}

test('inbox, a thread with its labels, and back', async () => {
  await open({
    'mail.thread': ({ id }) =>
      conversation(id, [
        message('7', { labels: { repo: 'core', change: 'x', bead: 'c-1' } }),
        message('8', { deleted: true, text: '' })
      ])
  })
  assert.ok(shows(/subject 7/))
  await panel!.press({ role: 'button', text: /subject 7/ })
  for (const text of [/text 7/, 'repo=core', 'change=x', 'bead=c-1', /deleted/]) assert.ok(shows(text), String(text))
  await panel!.press({ role: 'button', text: 'Back' })
  assert.ok(shows(/subject 7/))
  assert.ok(!shows(/text 7/))
  clean()
})

test('all threads on a switch', async () => {
  await open({})
  assert.ok(!shows(/subject 3/))
  await panel!.toggle({ label: 'Show read threads' })
  assert.ok(shows(/subject 3/))
  clean()
})

test('channels: the workspace first, then its threads, and back to that list', async () => {
  await open({})
  await panel!.select({ type: 'Tabs' }, 'channels')
  const names = panel!.findAll({ type: 'ListItem' }).map((item) => item.text)
  assert.match(names[0]!, /app/)
  assert.match(names[0]!, /this workspace/)
  assert.match(names[1]!, /core/)
  await panel!.press({ role: 'button', text: /app/ })
  assert.ok(shows(/subject 9/))
  assert.ok(shows(/more threads/i))
  await panel!.press({ role: 'button', text: /subject 9/ })
  assert.ok(shows(/text 9/))
  await panel!.press({ role: 'button', text: 'Back' })
  assert.ok(shows(/subject 9/))
  await panel!.press({ role: 'button', text: 'Back' })
  assert.ok(shows(/this workspace/))
  clean()
})

test('an unreachable board keeps the list and says so', async () => {
  let down = false
  await open({
    'mail.inbox': () => {
      if (down) throw hostError('action_failed', 'The board does not answer.')
      return { threads: [thread('7')], more: false }
    }
  })
  down = true
  await panel!.press({ label: 'Refresh' })
  assert.ok(shows(/board does not answer/i))
  assert.ok(shows(/subject 7/))
  down = false
  await panel!.press({ label: 'Refresh' })
  assert.ok(!shows(/board does not answer/i))
})

test('an older script shows its own message, not an empty inbox', async () => {
  await open({
    'mail.inbox': () => {
      throw hostError('action_failed', 'flow-mail-ui: unknown argument --json')
    }
  })
  assert.ok(shows(/unknown argument --json/))
  assert.ok(!shows(/no unread/i))
})

test('refreshes every 30 s while visible, never while hidden', async () => {
  const { calls } = await open({})
  assert.equal(calls.length, 1)
  await pass(29)
  assert.equal(calls.length, 1)
  await pass(1)
  assert.equal(calls.length, 2)
  await panel!.setVisible(false)
  await pass(60)
  assert.equal(calls.length, 2)
  await panel!.setVisible(true)
  await pass(1)
  assert.equal(calls.length, 3)
  await panel!.unmount()
  assert.equal(ticks.size, 0)
  panel = undefined
})

test('opened hidden, it loads when it is shown', async () => {
  const { calls } = await open({}, false)
  await pass(60)
  assert.deepEqual(calls, [])
  await panel!.setVisible(true)
  await pass(1)
  assert.deepEqual(calls, ['mail.inbox'])
})

test('another workspace reorders the channels, also while they load', async () => {
  const waiting: ReturnType<typeof later<{ channels: { name: string; threads: number }[]; more: boolean; current: string }>>[] = []
  await open({ 'mail.channels': () => (waiting.push(later()), waiting.at(-1)!.promise) })
  const soon = () => new Promise((done) => setTimeout(done, 30))
  const focus = (workspaceId: string) =>
    void panel!.emit('workspace.changed', { context: { workspaceId, branch: 'b', displayName: 'd', terminals: [] } }).catch(() => {})
  void panel!.select({ type: 'Tabs' }, 'channels').catch(() => {})
  await soon()
  focus('w1')
  await soon()
  assert.equal(waiting.length, 1)
  focus('w2')
  await soon()
  assert.equal(waiting.length, 2)
  const channels = [{ name: 'core', threads: 1 }, { name: 'app', threads: 6 }]
  waiting[1]!.resolve({ channels, more: false, current: 'app' })
  await soon()
  waiting[0]!.resolve({ channels, more: false, current: 'core' })
  await panel!.settled()
  assert.match(panel!.findAll({ type: 'ListItem' })[0]!.text, /app/)
})

test('one request at a time, and late answers are dropped', async () => {
  const waiting: { id: string; answer: ReturnType<typeof later<ReturnType<typeof conversation>>> }[] = []
  await open({
    'mail.thread': ({ id }) => {
      const answer = later<ReturnType<typeof conversation>>()
      waiting.push({ id, answer })
      return answer.promise
    },
    'mail.inbox': () => ({ threads: [thread('7'), thread('8')], more: false })
  })
  // Acts wait for the answer, so they are started and not awaited.
  const step = async (act: Promise<unknown>) => {
    void act.catch(() => {})
    await new Promise((done) => setTimeout(done, 30))
  }
  await step(panel!.press({ role: 'button', text: /subject 7/ }))
  for (const run of ticks) for (let i = 0; i < 40; i++) (now += 1000), run()
  await new Promise((done) => setTimeout(done, 30))
  assert.equal(waiting.length, 1, 'no second request for the same visit')
  await step(panel!.press({ role: 'button', text: 'Back' }))
  await step(panel!.press({ role: 'button', text: /subject 7/ }))
  assert.equal(waiting.length, 2)
  waiting[0]!.answer.resolve(conversation('7', [message('7', { text: 'abandoned' })]))
  await redraw()
  assert.ok(!shows(/abandoned/))
  await step(panel!.press({ role: 'button', text: 'Back' }))
  await step(panel!.press({ role: 'button', text: /subject 8/ }))
  waiting[2]!.answer.resolve(conversation('8'))
  await redraw()
  assert.ok(shows(/text 8/))
  waiting[1]!.answer.reject(new Error('abandoned'))
  await panel!.settled()
  assert.ok(shows(/text 8/))
  assert.ok(!shows(/abandoned/))
})

test('markup stays text', async () => {
  const text = '<img src=x> [click](https://example.com)\n**bold**'
  await open({ 'mail.thread': ({ id }) => conversation(id, [message(id, { text })]) })
  await panel!.press({ role: 'button', text: /subject 7/ })
  assert.ok(shows(/<img src=x> \[click\]\(https:\/\/example\.com\)/))
  assert.ok(shows(/\*\*bold\*\*/))
  for (const type of ['Markdown', 'Link', 'Image'] as const) assert.equal(panel!.find({ type }), null)
})

test('line breaks and indentation are kept', async () => {
  await open({ 'mail.thread': ({ id }) => conversation(id, [message(id, { text: 'first\n\n    indented' })]) })
  await panel!.press({ role: 'button', text: /subject 7/ })
  for (const text of ['first', '\u00a0', '\u00a0\u00a0\u00a0\u00a0indented']) assert.ok(panel!.find({ type: 'Text', text }), text)
  clean()
})

test('a thread of many lines is drawn, up to 2,000 line by line', async () => {
  const labels = { repo: 'r', change: 'c', bead: 'b' }
  for (const extra of ['', '\nx']) {
    const messages = Array.from({ length: 50 }, (_, i) =>
      message(String(i + 1), { labels, cut: true, text: Array(40).fill('x').join('\n') + (i === 49 ? extra : '') })
    )
    await open({ 'mail.thread': ({ id }) => conversation(id, messages, 1) })
    await panel!.press({ role: 'button', text: /subject 7/ })
    assert.equal(panel!.findAll({ type: 'Text', text: 'x' }).length, extra ? 0 : 2000)
    assert.equal(panel!.findAll({ type: 'CodeView' }).length, extra ? 50 : 0)
    clean()
    await panel!.press({ role: 'button', text: 'Back' })
    await panel!.unmount()
  }
  panel = undefined
})

test('text that grows when drawn still fits', async () => {
  const heavy = {
    'one line of tabs': [message('1', { text: '\t'.repeat(4000) })],
    'tabs only': Array.from({ length: 17 }, (_, i) => message(String(i + 1), { text: '\t'.repeat(11764) })),
    'indented lines': Array.from({ length: 50 }, (_, i) => message(String(i + 1), { text: Array(40).fill(' '.repeat(99)).join('\n') })),
    'quotes': Array.from({ length: 50 }, (_, i) => message(String(i + 1), { text: Array(40).fill('"'.repeat(99)).join('\n') }))
  }
  for (const [name, messages] of Object.entries(heavy)) {
    await open({ 'mail.thread': ({ id }) => conversation(id, messages) })
    await panel!.press({ role: 'button', text: /subject 7/ })
    assert.equal(panel!.findAll({ type: 'Card' }).length, messages.length, name)
    for (const { text } of panel!.findAll({ type: 'Text' })) assert.ok(text.length <= 4000, name)
    clean()
    await panel!.press({ role: 'button', text: 'Back' })
    await panel!.unmount()
  }
  panel = undefined
})

test('the largest thread fits and says what is missing', async () => {
  const big = '\u{1F600}'.repeat(12000)
  const labels = { repo: 'r'.repeat(63), change: 'c'.repeat(63), bead: 'b'.repeat(63) }
  const from = 'f'.repeat(64)
  const messages = [
    ...Array.from({ length: 4 }, (_, i) => message(String(i + 1), { text: big, cut: true, labels, from })),
    ...Array.from({ length: 46 }, (_, i) => message(String(i + 10), { text: '\n'.repeat(170), labels, from }))
  ]
  await open({
    'mail.inbox': () => ({ threads: [thread('1', { subject: '\u{1F600}'.repeat(200), from, labels, channel: 'c'.repeat(100) })], more: true }),
    'mail.thread': ({ id }) => conversation(id, messages, 31)
  })
  clean()
  await panel!.press({ type: 'ListItem' })
  assert.ok(shows(/31 older messages/))
  assert.ok(shows(/cut/))
  const drawn = JSON.stringify(panel!.tree()).replaceAll(/\\u[dD][89a-fA-F]../g, 'SPLIT')
  assert.ok(!drawn.includes('SPLIT'), 'no split character')
  assert.equal(drawn.split('\u{1F600}').length - 1, 48000)
  clean()
})
