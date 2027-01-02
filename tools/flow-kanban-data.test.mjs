// The join and the columns of flow-kanban-data, on invented data. No CLI runs here;
// tools/flow-kanban-data-sources.test.mjs runs the script against stubs.
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'
import { test } from 'node:test'

const { asks, build, changeOf, clean } = createRequire(import.meta.url)('../reference-implementations/flow/flow-kanban-data')

const NOW = Date.parse('2030-01-10T12:00:00Z')
const ago = (days) => new Date(NOW - days * 864e5).toISOString()
const bead = (id, more = {}) => ({ id, title: `${id} title`, status: 'open', type: 'task', labels: [], parent: null, deps: [], created: ago(5), updated: ago(1), closed: null, priority: 2, ...more })
const epic = (id, change, more = {}) => bead(id, { type: 'epic', labels: change ? [`change:${change}`] : [], ...more })
const pr = (number, branch, more = {}) => ({ repo: 'shop', slug: 'acme/shop', number, title: `PR ${number}`, url: `https://github.com/acme/shop/pull/${number}`, branch, fork: false, draft: false, state: 'OPEN', checks: 'SUCCESS', review: null, requested: 0, merge: 'CLEAN', auto: false, updated: ago(1), merged: null, ...more })
const agent = (id, more = {}) => ({ id, host: 'local', state: 'done', title: `chat ${id}`, at: NOW - 36e5, repo: null, branch: null, place: '', ...more })
const item = (uid, more = {}) => ({ uid, host: 'local', number: 1, bot: 'Helper', title: `item ${uid}`, status: 'in_progress', chat: null, home: false, question: null, wait: null, prs: [], changes: [], updated: ago(1), closed: null, ...more })
const lock = (change, epicId, more = {}) => ({ repo: 'shop', change, epic: epicId, branch: change, block: '', ...more })
function run(more = {}) {
  return build({ repos: [{ name: 'shop', group: 'acme', slug: 'acme/shop' }, { name: 'site', group: 'acme', slug: 'acme/site' }],
    skipped: [], agents: [], answers: {}, items: [], beads: {}, locks: [], openspec: {}, prs: [], failed: [], ...more }, NOW)
}
const only = (out) => (assert.equal(out.cards.length, 1, JSON.stringify(out.cards.map((c) => c.units))), out.cards[0])
const card = (out, unit) => {
  const found = out.cards.filter((c) => c.units.includes(unit))
  assert.equal(found.length, 1, `${unit} is on ${found.length} cards`)
  return found[0]
}
const kinds = (c) => c.links.map((l) => l.kind).sort()

test('a change with a lock, a session and a PR is one card with all links', () => {
  const c = only(run({ beads: { shop: [epic('s-1', 'cart', { status: 'in_progress' })] }, prs: [pr(7, 'cart')],
    agents: [agent('a1')], locks: [lock('cart', 's-1', { block: 'orca:a1' })] }))
  assert.equal(c.id, 'bead:shop:s-1')
  assert.deepEqual(c.units, ['bead:shop:s-1', 'pr:acme/shop#7', 'session:local:a1'])
  assert.deepEqual(kinds(c), ['bead', 'chat', 'pr'])
  assert.equal(c.group, 'acme')
})
test('a session joins by the branch of its worktree, and a PR without an epic takes its session', () => {
  const out = run({ beads: { shop: [epic('s-1', 'cart')] }, prs: [pr(8, 'loose-end')],
    agents: [agent('a1', { repo: 'shop', branch: 'feature/cart' }), agent('a2', { repo: 'shop', branch: 'loose-end' }), agent('a3', { repo: 'shop', branch: 'main' })] })
  assert.equal(card(out, 'session:local:a1').kind, 'epic')
  assert.equal(card(out, 'session:local:a2').kind, 'pr')
  assert.equal(card(out, 'session:local:a3').kind, 'session')
})
test('joins stay in one repository, and forks and paired hosts join nothing', () => {
  const out = run({ beads: { shop: [epic('s-1', 'cart')], site: [epic('t-1', 'cart')] },
    prs: [pr(7, 'cart', { repo: 'site', slug: 'acme/site' }), pr(9, 'cart', { fork: true })], agents: [agent('a1', { host: 'box', repo: 'shop', branch: 'cart' })] })
  assert.equal(card(out, 'pr:acme/site#7').id, 'bead:site:t-1')
  assert.equal(card(out, 'pr:acme/shop#9').kind, 'pr')
  assert.equal(card(out, 'session:box:a1').kind, 'session')
  assert.equal(card(out, 'session:box:a1').links[0].host, 'box')
})
test('two epics of one change: the lock decides, else the open one', () => {
  const beads = { shop: [epic('s-1', 'cart', { status: 'closed', closed: ago(1) }), epic('s-2', 'cart')] }
  assert.equal(card(run({ beads, prs: [pr(7, 'cart')] }), 'pr:acme/shop#7').id, 'bead:shop:s-2')
  assert.equal(card(run({ beads, prs: [pr(7, 'cart')], locks: [lock('cart', 's-1')] }), 'pr:acme/shop#7').id, 'bead:shop:s-1')
})
test('an item for one change is its card; an item for several is its own', () => {
  const beads = { shop: [epic('s-1', 'cart'), epic('s-2', 'pay')] }
  const prs = [pr(7, 'cart'), pr(8, 'pay')]
  const one = run({ beads, prs, items: [item('i1', { prs: ['acme/shop#7'], changes: ['cart'] })] })
  assert.equal(card(one, 'item:i1').id, 'bead:shop:s-1')
  const many = run({ beads, prs, items: [item('i1', { prs: ['acme/shop#7', 'acme/shop#8'] })] })
  assert.equal(many.cards.length, 3)
  assert.equal(card(many, 'item:i1').links.filter((l) => l.kind === 'pr').length, 2)
  // An old PR that is no longer read still makes the item bigger than one change.
  const old = run({ beads, prs, items: [item('i1', { prs: ['acme/shop#7', 'acme/shop#1'] })] })
  assert.equal(card(old, 'item:i1').kind, 'item')
})
test('an item takes its chat; of several the newest open one; a home chat never joins a closed item', () => {
  const items = [item('i1', { chat: 'a1', home: true, updated: ago(3) }), item('i2', { chat: 'a1', home: true }), item('i3', { chat: 'a1', home: true, status: 'done', closed: ago(0), updated: ago(0) })]
  assert.equal(card(run({ items, agents: [agent('a1')] }), 'session:local:a1').id, 'item:i2')
  assert.equal(card(run({ items: [items[2]], agents: [agent('a1')] }), 'session:local:a1').kind, 'session')
  assert.equal(card(run({ items: [{ ...items[2], home: false }], agents: [agent('a1')] }), 'session:local:a1').id, 'item:i3')
})
test('tasks are progress, discovered beads are parked, a plan counts its changes', () => {
  const out = run({ beads: { shop: [epic('s-1', null, { labels: ['plan'] }), epic('s-2', 'cart', { parent: 's-1', status: 'in_progress' }), epic('s-3', 'pay', { parent: 's-1', status: 'closed', closed: ago(30) }),
    bead('s-2.1', { parent: 's-2', status: 'closed' }), bead('s-2.2', { parent: 's-2' }), bead('s-2.3', { parent: 's-2', labels: ['discovered'] })] } })
  assert.equal(out.cards.length, 2)
  assert.deepEqual(card(out, 'bead:shop:s-2').progress, { done: 1, total: 2 })
  assert.equal(card(out, 'bead:shop:s-2').parked, 1)
  assert.equal(card(out, 'bead:shop:s-1').kind, 'plan')
  assert.deepEqual(card(out, 'bead:shop:s-1').progress, { done: 1, total: 2 })
  assert.equal(card(out, 'bead:shop:s-1').column, 'in-progress')
  assert.deepEqual(out.loose, [])
})
test('loose beads are counted per repo, also what a closed epic left; a loose decision is a card', () => {
  const out = run({ beads: { shop: [epic('s-1', 'cart', { status: 'closed', closed: ago(30) }), bead('s-1.1', { parent: 's-1' }), bead('s-9'), bead('s-8', { labels: ['needs-decision'] }), bead('s-7', { status: 'closed' })] } })
  assert.deepEqual(out.loose.map((l) => [l.repo, l.count, l.beads.map((b) => b.id).sort()]), [['shop', 2, ['s-1.1', 's-9']]])
  assert.equal(only(out).kind, 'bead')
  assert.equal(only(out).column, 'needs-me')
})
test('columns of a PR', () => {
  const at = (more) => { const c = only(run({ prs: [pr(7, 'x', more)] })); return [c.column, ...(c.waitingFor ?? [])] }
  assert.deepEqual(at({ checks: 'PENDING' }), ['waiting', 'ci'])
  assert.deepEqual(at({ checks: 'FAILURE' }), ['waiting', 'ci'])
  assert.deepEqual(at({ merge: 'DIRTY' }), ['waiting', 'conflict'])
  assert.deepEqual(at({ review: 'REVIEW_REQUIRED' }), ['waiting', 'review'])
  assert.deepEqual(at({ review: 'CHANGES_REQUESTED' }), ['waiting', 'review'])
  assert.deepEqual(at({}), ['waiting', 'merge'])
  assert.deepEqual(at({ draft: true }), ['in-progress'])
  assert.deepEqual(at({ state: 'MERGED', merged: ago(2) }), ['done'])
})
test('a working session beats the PR', () => {
  assert.equal(only(run({ prs: [pr(7, 'x')], agents: [agent('a1', { repo: 'shop', branch: 'x', state: 'working' })] })).column, 'in-progress')
})
test('a dependency makes an epic wait, also one of its plan; closed and missing ones do not', () => {
  const plan = (deps, more = []) => card(run({ beads: { shop: [epic('s-1', null, { deps }), epic('s-2', 'cart', { parent: 's-1' }), ...more] } }), 'bead:shop:s-2')
  const c = plan([['blocks', 's-5']], [epic('s-5', 'base')])
  assert.deepEqual([c.column, c.waitingFor], ['waiting', ['dependency']])
  assert.match(c.state, /s-5 title/)
  assert.equal(plan([['blocks', 's-5']], [epic('s-5', 'base', { status: 'closed', closed: ago(1) })]).column, 'planned')
  assert.equal(plan([['blocks', 'gone'], ['related', 's-6']], [bead('s-6')]).column, 'planned')
  assert.equal(only(run({ beads: { shop: [epic('s-1', 'a', { parent: 's-1', deps: [['blocks', 's-1']] })] } })).column, 'waiting')
})
test('merged with only parked beads is done for a week, then waits to be closed', () => {
  const beads = { shop: [epic('s-1', 'cart', { status: 'in_progress' }), bead('s-1.1', { parent: 's-1', status: 'closed' }), bead('s-1.2', { parent: 's-1', labels: ['discovered'] })] }
  assert.equal(only(run({ beads, prs: [pr(7, 'cart', { state: 'MERGED', merged: ago(2) })] })).column, 'done')
  const late = card(run({ beads, prs: [pr(7, 'cart', { state: 'MERGED', merged: ago(8) })] }), 'bead:shop:s-1')
  assert.deepEqual([late.column, late.waitingFor], ['waiting', ['close']])
})
test('items: each status has its column, what closed long ago is gone', () => {
  const at = (status, more) => run({ items: [item('i1', { status, ...more })] }).cards.map((c) => c.column)[0]
  assert.equal(at('needs_you', { question: 'Blue or green?' }), 'needs-me')
  assert.equal(at('waiting', { wait: 'the vendor' }), 'waiting')
  assert.equal(at('planned'), 'planned')
  assert.equal(at('in_progress'), 'in-progress')
  assert.equal(at('done', { closed: ago(2) }), 'done')
  assert.equal(at('done', { closed: ago(9) }), undefined)
  assert.equal(at('something_new'), 'in-progress')
})
test('needs-me: a blocked agent and an open decision are certain', () => {
  const c = only(run({ beads: { shop: [epic('s-1', 'cart'), bead('s-1.1', { parent: 's-1', title: 'Which colour?', labels: ['needs-decision'] })] }, agents: [agent('a1', { state: 'blocked', repo: 'shop', branch: 'cart' })] }))
  assert.deepEqual([c.column, c.presumed, c.dismissKey, c.otherwise], ['needs-me', false, null, null])
  assert.deepEqual(c.reasons.map((r) => r.kind).sort(), ['agent', 'decision'])
})
test('a guessed question is presumed, has a key of the answer and says where the card belongs without it', () => {
  const at = (hash, more) => only(run({ beads: { shop: [epic('s-1', 'cart', { status: 'in_progress' })] }, agents: [agent('a1', { repo: 'shop', branch: 'cart', ...more })], answers: { 'local:a1': { asked: 'Blue or green?', hash } } }))
  const c = at('h1')
  assert.deepEqual([c.column, c.presumed, c.otherwise.column], ['needs-me', true, 'in-progress'])
  assert.equal(at('h1', { at: NOW }).dismissKey, c.dismissKey)
  assert.notEqual(at('h2').dismissKey, c.dismissKey)
  assert.equal(at('h1', { state: 'working' }).column, 'in-progress')
})
test('ended sessions: done for a week, then counted; a question keeps them', () => {
  const old = agent('a1', { at: NOW - 9 * 864e5 })
  assert.equal(only(run({ agents: [agent('a1')] })).column, 'done')
  const gone = run({ agents: [old] })
  assert.deepEqual([gone.cards.length, gone.omitted.sessions], [0, 1])
  const kept = only(run({ agents: [old], answers: { 'local:a1': { asked: 'So?', hash: 'h' } } }))
  assert.deepEqual([kept.column, kept.otherwise.column], ['needs-me', null])
})
test('a card names its stale sources, and a skipped repository has no card at all', () => {
  const beads = { shop: [epic('s-1', 'cart')] }
  assert.deepEqual(only(run({ beads, prs: [pr(7, 'cart')], failed: ['github', 'orca:items'] })).stale, ['github'])
  const out = run({ skipped: ['old'], agents: [agent('a1', { repo: 'old' })], prs: [pr(1, 'x', { repo: 'old' })] })
  assert.deepEqual([out.cards.length, out.skipped], [0, ['old']])
})
test('a ticket is linked by the repository\'s pattern, else by the epic\'s reference', () => {
  const at = (label, ref = null, url = 'https://tickets.example/browse/{id}') => only(build({ repos: [{ name: 'shop', group: null, slug: null, ticketLabel: 'jira', ticketUrl: url }], skipped: [], agents: [], answers: {}, items: [],
    beads: { shop: [epic('s-1', 'cart', { labels: ['change:cart', label], ref })] }, locks: [], openspec: {}, prs: [], failed: [] }, NOW)).links.filter((l) => l.kind === 'ticket').map((l) => [l.label, l.url])
  assert.deepEqual(at('jira:T-1'), [['T-1', 'https://tickets.example/browse/T-1']])
  assert.deepEqual(at('jira:T-1', 'https://tickets.example/x/T-1', ''), [['T-1', 'https://tickets.example/x/T-1']])
  assert.deepEqual(at('jira:T-1', 'javascript:alert(1)', ''), [['T-1', null]])
  assert.deepEqual(at('jira:../x?y'), [])
  assert.deepEqual(at('other:T-1'), [])
})
test('foreign text stays plain and loses control and direction characters', () => {
  assert.equal(clean('$(id) <b>x</b>\u202e\u0007\n y'), '$(id) <b>x</b> y')
  assert.equal(clean('x'.repeat(900)).length, 300)
  assert.equal(only(run({ prs: [pr(7, 'x', { title: 'a\u202eb', url: 'javascript:alert(1)' })] })).links.length, 0)
})
test('the change of a branch: prefix and ticket go', () => {
  assert.equal(changeOf('feature/T-12-cart', 'T-[0-9]+'), 'cart')
  assert.equal(changeOf('cart', ''), 'cart')
  assert.equal(changeOf('main', ''), null)
})
test('asks: finds the question before a list, and requests, in both languages', () => {
  for (const text of [
    'Done.\n\n**A, B or C?**\n\nThe files are in `run/`:\n- `one.md`\n- `two.md`',
    'Fertig.\n\n1. Bitte gib dem Repo Leserechte.\n\n**Danach offen:**\n- der Test',
    'Schau dir das Panel an und sag mir, ob es so passt. Wenn ja, fange ich an.',
    'Für diesen Auftrag fehlt nur noch dein Test.',
    'The PR is open. It waits for your decision.',
    'Let me know which one you prefer.',
    'Ich brauche nichts von dir. Oder doch: Blau oder Grün?'
  ]) assert.ok(asks(text), text)
})
test('asks: silent when nothing is asked, or the answer takes it back', () => {
  for (const text of [
    'PR 5 is merged and the checks are green.',
    'Soll der Test bleiben? Das habe ich mit Ja entschieden. Von dir brauche ich jetzt nichts.',
    'Should it stay? I kept it. Nothing is needed from you.',
    'See https://example.com/?a=b for the log.',
    '```\nwhat?\n```\nAll done.',
    `Blue or green? ${'I chose blue and went on with it. '.repeat(60)}`,
    'Die Bitte steht im letzten Absatz.',
    '', null
  ]) assert.equal(asks(text), null, String(text))
})
test('the unit that names the card gives its id', () => {
  const c = only(run({ prs: [pr(7, 'x')], items: [item('i1', { prs: ['acme/shop#7'] })] }))
  assert.deepEqual([c.id, c.kind, c.title], ['item:i1', 'item', 'item i1'])
})
test('a bead of a closed epic is loose, also when its plan is open', () => {
  const out = run({ beads: { shop: [epic('s-1', null, { labels: ['plan'] }), epic('s-2', 'cart', { parent: 's-1', status: 'closed', closed: ago(1) }), bead('s-2.1', { parent: 's-2' })] } })
  assert.equal(out.loose[0]?.beads[0].id, 's-2.1')
})
test('a task below a task is open work of the epic', () => {
  const beads = { shop: [epic('s-1', 'cart', { status: 'in_progress' }), bead('s-1.1', { parent: 's-1', status: 'closed' }), bead('s-1.1.1', { parent: 's-1.1' })] }
  const c = only(run({ beads, prs: [pr(7, 'cart', { state: 'MERGED', merged: ago(1) })] }))
  assert.deepEqual([c.column, c.progress], ['in-progress', { done: 1, total: 2 }])
})
test('asks: a number sign stays, a heading mark goes', () => {
  assert.equal(asks('## May I install #12 and **#13**?'), 'May I install #12 and #13?')
})
test('a plan says how many of its changes are finished', () => {
  const out = run({ beads: { shop: [epic('s-1', null, { labels: ['plan'] }), epic('s-2', 'cart', { parent: 's-1', status: 'in_progress' }), epic('s-3', 'pay', { parent: 's-1', status: 'closed', closed: ago(1) })] } })
  assert.equal(card(out, 'bead:shop:s-1').state, '1 von 2 Changes fertig')
})
test('an item on a paired host joins nothing here, but has its own chat', () => {
  const out = run({ beads: { shop: [epic('s-1', 'cart')] }, items: [item('i1', { host: 'box', changes: ['cart'], chat: 'b1' })], agents: [agent('b1', { host: 'box' })] })
  assert.equal(card(out, 'item:i1').kind, 'item')
  assert.equal(card(out, 'session:box:b1').id, 'item:i1')
})
test('the same session id on two hosts keeps two answers', () => {
  const out = run({ agents: [agent('a1'), agent('a1', { host: 'box' })], answers: { 'box:a1': { asked: 'So?', hash: 'h' } } })
  assert.deepEqual([card(out, 'session:local:a1').column, card(out, 'session:box:a1').column], ['done', 'needs-me'])
})
