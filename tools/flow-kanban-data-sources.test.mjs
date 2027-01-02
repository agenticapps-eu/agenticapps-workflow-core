// flow-kanban-data as a program: a scratch HOME, and stubs for bd, orca and gh that
// answer from files, log their calls, and hang or fail on demand. All data is invented.
import assert from 'node:assert/strict'
import { execFile, execFileSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { after, test } from 'node:test'
import { fileURLToPath } from 'node:url'

const SCRIPT = fileURLToPath(new URL('../reference-implementations/flow/flow-kanban-data', import.meta.url))
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'kanban-'))
after(() => fs.rmSync(TMP, { recursive: true, force: true }))
const day = (n) => new Date(Date.now() - n * 864e5).toISOString()

const STUB = `#!${process.execPath}
const fs = require('node:fs'), path = require('node:path')
const me = path.basename(process.argv[1]), args = process.argv.slice(2), home = process.env.HOME
fs.appendFileSync(home + '/calls', JSON.stringify([me, ...args, process.env.BEADS_DIR || '']) + '\\n')
const mode = (() => { try { return fs.readFileSync(home + '/mode', 'utf8') } catch { return '' } })()
const key = me === 'bd' ? 'bd-' + path.basename(process.env.BEADS_DIR) : me
if (mode.includes('hang-' + key + ';')) {
  const child = require('node:child_process').spawn('sleep', ['30'], { stdio: 'inherit' })
  fs.writeFileSync(home + '/child', String(child.pid)); setInterval(() => {}, 1000); return
}
if (mode.includes('fail-' + key + ';')) { console.error('broken'); process.exit(1) }
const read = (name) => JSON.parse(fs.readFileSync(home + '/fake/' + name + '.json', 'utf8'))
const envelope = (result) => console.log(JSON.stringify({ ok: true, result }))
if (me === 'bd') console.log(JSON.stringify(read(key)))
else if (me === 'gh') {
  const q = args.join(' ')
  const all = read('prs').filter((p) => q.includes('is:merged') === (p.state === 'MERGED'))
  const from = Number((q.match(/after=(\\d+)/) || [])[1] || 0), nodes = all.slice(from, from + 2)
  console.log(JSON.stringify({ data: { search: { nodes, pageInfo: { hasNextPage: from + 2 < all.length, endCursor: String(from + 2) } } } }))
} else {
  const remote = args.includes('--environment') ? '-box' : ''
  const what = args.slice(0, 2).join(' ')
  if (what === 'agent list') envelope(read('agents' + remote))
  else if (what === 'agent read') {
    if (mode.includes('fail-read;')) process.exit(1)
    envelope({ entries: [{ kind: 'message', role: 'user', text: 'Go?' }, { kind: 'message', role: 'assistant', text: read('answers')[args[2]] }, { kind: 'tool', name: 'x' }] })
  } else if (what === 'bot list') envelope(read('bots' + remote))
  else if (what === 'bot item') envelope({ items: read('items' + remote).filter((i) => ['done', 'canceled'].includes(i.status) === args.includes('--status')) })
}
`

let n = 0
function home() {
  const H = path.join(TMP, `h${++n}`), put = (name, text) => { const f = path.join(H, name); fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, typeof text === 'string' ? text : JSON.stringify(text)) }
  for (const s of ['bd', 'orca', 'gh']) { put(`.local/bin/${s}`, STUB); fs.chmodSync(path.join(H, '.local/bin', s), 0o755) }
  fs.symlinkSync(process.execPath, path.join(H, '.local/bin/node'))
  for (const [repo, group] of [['shop', 'acme'], ['site', 'personal']]) {
    put(`.beads-stores/${repo}/embeddeddolt/x/.dolt/noms/manifest`, 'one')
    put(`Sourcecode/${group}/${repo}/.git/HEAD`, 'ref: refs/heads/main\n')
    put(`Sourcecode/${group}/${repo}/.git/config`, `[core]\n[remote "origin"]\n\turl = ${repo === 'shop' ? 'git@github.com:acme/shop.git' : 'https://github.com/acme/site'}\n`)
  }
  put('.beads-stores/bin/x', ''); put('.beads-stores/shop.gate.lock', '')
  // A worktree of shop on the branch cart.
  put('worktrees/shop/cart/.git', `gitdir: ${H}/Sourcecode/acme/shop/.git/worktrees/cart\n`)
  put('Sourcecode/acme/shop/.git/worktrees/cart/HEAD', 'ref: refs/heads/cart\n')
  put('worktrees/shop/cart/openspec/changes/cart/REVIEWS.md', 'x')
  put('worktrees/shop/cart/openspec/changes/cart/tasks.md', '- [x] 1.1 a\n- [ ] 1.2 b\n')
  put('.local/state/flow/shop/cart.json', { block: 'orca:gone', epic: 's-1', branch: 'cart', worktree: `${H}/worktrees/shop/cart` })
  put('fake/bd-shop.json', [
    { id: 's-1', title: 'cart', status: 'in_progress', issue_type: 'epic', labels: ['change:cart'], created_at: day(3), updated_at: day(1) },
    { id: 's-2', title: 'evil', status: 'open', issue_type: 'epic', labels: ['change:../../../secret'], dependencies: [{ type: 'blocks', issue_id: 's-2', depends_on_id: 's-1' }], created_at: day(3), updated_at: day(1) }])
  put('fake/bd-site.json', [{ id: 't-1', title: 'loose', status: 'open', issue_type: 'task', created_at: day(3), updated_at: day(1) }])
  const pr = (number, branch, more = {}) => ({ number, title: `PR ${number}`, url: `https://github.com/acme/shop/pull/${number}`, state: 'OPEN', headRefName: branch, isCrossRepository: false, isDraft: false, updatedAt: day(1), mergedAt: null, reviewDecision: null, mergeStateStatus: 'CLEAN', autoMergeRequest: null, reviewRequests: { totalCount: 0 }, repository: { nameWithOwner: 'acme/shop' }, commits: { nodes: [{ commit: { statusCheckRollup: { state: 'PENDING' } } }] }, ...more })
  put('fake/prs.json', [pr(7, 'cart'), pr(8, 'other'), pr(9, 'third', { title: '$(touch hacked) `touch hacked`' }), pr(5, 'old', { state: 'MERGED', mergedAt: day(1) })])
  const agent = (id, more = {}) => ({ orcaSessionId: id, kind: 'chat', state: 'done', title: id, updatedAt: Date.now(), worktreeId: 'folder:f1', workspace: 'Helper acme', lastAssistantMessage: 'cut', ...more })
  put('fake/agents.json', { agents: [agent('a1', { worktreeId: `r1::${H}/worktrees/shop/cart`, repo: 'shop' }), agent('a2')], truncated: false, hostScope: { omittedHostSelectors: [{ hostId: 'runtime:1', selector: '--environment box' }] } })
  put('fake/agents-box.json', { agents: [agent('b1', { title: 'remote' })], truncated: false, hostScope: {} })
  put('fake/answers.json', { 'orca_session_id:a1': 'All done.', 'orca_session_id:a2': 'Blue or green?\n\n- a list', 'orca_session_id:b1': 'Fine.' })
  put('fake/bots.json', { bots: [{ id: 'bot1', name: 'Helper acme' }, { id: 'bot2', name: 'Far', server: { name: 'box' } }] })
  put('fake/bots-box.json', { bots: [{ id: 'bot2', name: 'Far' }] })
  const item = (uid, more = {}) => ({ uid, number: 1, title: uid, status: 'in_progress', owner: { name: 'Helper acme' }, chat: { id: 'c1', kind: 'automation' }, links: [], question: null, wait: null, updatedAt: Date.now(), closedAt: null, ...more })
  put('fake/items.json', [item('i1', { status: 'needs_you', title: 'Pick one' }), item('i2', { status: 'done', closedAt: Date.now() }), item('i3', { links: [{ kind: 'pr', ref: 'acme/shop#8' }, { kind: 'dispatch', title: null }] })])
  put('fake/items-box.json', [])
  const run = (env = {}, script = SCRIPT) => new Promise((done) => {
    const start = Date.now()
    execFile(script, [], { timeout: 20000, killSignal: 'SIGKILL', env: { HOME: H, PATH: `${H}/.local/bin:/usr/bin:/bin`, FLOW_KANBAN_DEADLINE_MS: '5000', ...env }, cwd: TMP }, (error, stdout, stderr) => {
      let out = null
      try { out = JSON.parse(stdout) } catch { /* reported by the test */ }
      done({ code: error?.code ?? 0, out, stderr, took: Date.now() - start })
    })
  })
  const calls = () => { try { return fs.readFileSync(path.join(H, 'calls'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) } catch { return [] } }
  return { H, put, run, calls, forget: () => fs.rmSync(path.join(H, 'calls'), { force: true }), cache: path.join(H, '.cache/flow-kanban') }
}
const source = (out, name) => out.sources.find((s) => s.name === name)
const card = (out, unit) => out.cards.find((c) => c.units.includes(unit))

test('a bare PATH is enough', async () => {
  const h = home(), { code, out, stderr } = await h.run({ PATH: '/usr/bin:/bin' })
  assert.equal(code, 0, stderr)
  assert.equal(source(out, 'beads:shop').ok, true)
})
test('all sources answer: one JSON object with every unit', async () => {
  const h = home(), { code, out, stderr } = await h.run()
  assert.equal(code, 0, stderr)
  assert.deepEqual(out.sources.filter((s) => !s.ok), [])
  assert.deepEqual(out.sources.map((s) => s.name).sort(), ['beads:shop', 'beads:site', 'flow', 'github', 'openspec', 'orca:answers', 'orca:box', 'orca:items', 'orca:sessions'])
  const c = card(out, 'bead:shop:s-1')
  assert.deepEqual(c.units, ['bead:shop:s-1', 'pr:acme/shop#7', 'session:local:a1'])
  assert.deepEqual([c.column, c.waitingFor, c.group, c.openspec, c.progress], ['waiting', ['ci'], 'acme', { state: 'building' }, { done: 1, total: 2 }])
  assert.equal(card(out, 'session:local:a2').state, 'Vermutlich: Blue or green?')
  assert.equal(card(out, 'session:local:a2').group, 'acme')
  assert.equal(card(out, 'session:box:b1').links[0].host, 'box')
  assert.equal(card(out, 'item:i1').column, 'needs-me')
  assert.ok(card(out, 'item:i3').units.includes('pr:acme/shop#8'))
  assert.ok(card(out, 'pr:acme/shop#9') && card(out, 'pr:acme/shop#5'), 'every page is read')
  assert.deepEqual(out.loose.map((l) => [l.repo, l.group, l.count]), [['site', 'persönlich', 1]])
})
test('it only reads: no lock goes, no flow-next, bd is read-only, nothing foreign is run or opened', async () => {
  const h = home(), lock = path.join(h.H, '.local/state/flow/shop/cart.json'), before = fs.readFileSync(lock, 'utf8')
  h.put('secret/tasks.md', '- [x] a\n')
  const { out } = await h.run()
  assert.equal(fs.readFileSync(lock, 'utf8'), before)
  for (const c of h.calls()) {
    if (c[0] === 'bd') assert.ok(c[1] === 'list' && c.includes('--readonly'), c.join(' '))
    if (c[0] === 'orca') assert.match(c.slice(1, 4).join(' '), /^(agent (list|read)|bot (list|item list))/)
    if (c[0] === 'gh') assert.ok(c.join(' ').includes('query') && !c.join(' ').includes('mutation'))
  }
  assert.equal(execFileSync('find', [TMP, '-name', 'hacked'], { encoding: 'utf8' }), '')
  assert.match(card(out, 'pr:acme/shop#9').title, /^\$\(touch hacked\)/)
  assert.equal(card(out, 'bead:shop:s-2').openspec, null)
})
test('an unchanged store and answer are not asked again; a changed one is', async () => {
  const h = home(); await h.run(); h.forget()
  const { out } = await h.run()
  assert.equal(h.calls().filter((c) => c[0] === 'bd' || c[2] === 'read').length, 0)
  assert.equal(card(out, 'session:local:a2').column, 'needs-me')
  h.put('.beads-stores/shop/embeddeddolt/x/.dolt/noms/manifest', 'two'); h.forget(); await h.run()
  assert.deepEqual(h.calls().filter((c) => c[0] === 'bd').map((c) => path.basename(c.at(-1))), ['shop'])
})
test('another version of the script does not use the cache', async () => {
  const h = home(); await h.run(); h.forget()
  const file = path.join(h.cache, 'cache.json'), cache = JSON.parse(fs.readFileSync(file, 'utf8'))
  fs.writeFileSync(file, JSON.stringify({ ...cache, version: 'other' })); await h.run()
  assert.ok(h.calls().some((c) => c[0] === 'bd'))
  const other = path.join(h.H, 'flow-kanban-data'); fs.writeFileSync(other, `${fs.readFileSync(SCRIPT, 'utf8')}\n// changed\n`, { mode: 0o755 }); h.forget()
  await h.run({}, other)
  assert.ok(h.calls().some((c) => c[0] === 'bd'))
})
test('the cache is private, holds no answer, and is not followed through a link', async () => {
  const h = home(); await h.run()
  const file = path.join(h.cache, 'cache.json')
  assert.equal(fs.statSync(h.cache).mode & 0o777, 0o700)
  assert.equal(fs.statSync(file).mode & 0o777, 0o600)
  assert.ok(!fs.readFileSync(file, 'utf8').includes('a list'))
  const target = path.join(h.H, 'target'); fs.writeFileSync(target, 'mine'); fs.rmSync(file); fs.symlinkSync(target, file)
  assert.equal((await h.run()).code, 0)
  assert.equal(fs.readFileSync(target, 'utf8'), 'mine')
  fs.rmSync(h.cache, { recursive: true }); fs.mkdirSync(path.join(h.H, 'dir')); fs.symlinkSync(path.join(h.H, 'dir'), h.cache)
  assert.equal((await h.run()).code, 0)
  assert.deepEqual(fs.readdirSync(path.join(h.H, 'dir')), [])
  fs.rmSync(h.cache); fs.mkdirSync(h.cache); fs.writeFileSync(file, '{"version":"nonsense')
  assert.equal((await h.run()).code, 0)
})
test('a source that hangs is ended with its children, the rest is there', async () => {
  const h = home(); h.put('mode', 'hang-gh;')
  const { code, out, took } = await h.run({ FLOW_KANBAN_DEADLINE_MS: '1500' })
  assert.equal(code, 0)
  assert.ok(took < 5000, `${took} ms`)
  assert.equal(source(out, 'github').ok, false)
  assert.match(source(out, 'github').error, /1.5 s/)
  assert.equal(source(out, 'github').asOf, null)
  assert.ok(card(out, 'bead:shop:s-1') && card(out, 'item:i1'))
  await new Promise((r) => setTimeout(r, 200))
  assert.throws(() => process.kill(Number(fs.readFileSync(path.join(h.H, 'child'), 'utf8')), 0))
})
test('a failed source uses its last answer and says from when; the cards name it', async () => {
  const h = home(); await h.run()
  h.put('mode', 'fail-gh;fail-bd-site;'); h.put('.beads-stores/site/embeddeddolt/x/.dolt/noms/manifest', 'two')
  const { out } = await h.run()
  assert.equal(source(out, 'github').ok, false)
  assert.ok(source(out, 'github').asOf)
  assert.deepEqual(card(out, 'bead:shop:s-1').stale, ['github'])
  assert.equal(source(out, 'beads:site').ok, false)
  assert.equal(source(out, 'beads:shop').ok, true)
  // Not when it is older than a day.
  const file = path.join(h.cache, 'cache.json'), cache = JSON.parse(fs.readFileSync(file, 'utf8'))
  for (const s of Object.values(cache.sources)) s.at -= 25 * 36e5
  fs.writeFileSync(file, JSON.stringify(cache))
  const late = (await h.run()).out
  assert.equal(source(late, 'github').asOf, null)
  assert.equal(card(late, 'pr:acme/shop#7'), undefined)
})
test('one broken store leaves the others', async () => {
  const h = home(); h.put('mode', 'fail-bd-shop;')
  const { out } = await h.run()
  assert.deepEqual([source(out, 'beads:shop').ok, source(out, 'beads:site').ok], [false, true])
  assert.equal(out.loose.length, 1)
})
test('without the full answer nothing is guessed', async () => {
  const h = home(); h.put('mode', 'fail-read;')
  const { out } = await h.run()
  assert.equal(source(out, 'orca:answers').ok, false)
  assert.equal(card(out, 'session:local:a2').column, 'done')
})
test('nothing answers: still JSON, exit 0', async () => {
  const h = home(); h.put('mode', 'fail-gh;fail-orca;fail-bd-shop;fail-bd-site;')
  const { code, out } = await h.run()
  assert.deepEqual([code, out.cards.length], [0, 0])
})
test('an answer of GitHub with errors is a failure', async () => {
  const h = home(); h.put('.local/bin/gh', '#!/bin/sh\necho \'{"data":{"search":{"nodes":[null],"pageInfo":{"hasNextPage":false}}},"errors":[{"message":"no access"}]}\'\n')
  assert.match(source((await h.run()).out, 'github').error, /no access/)
})
test('repos.yaml: kanban: no leaves a store out of cards and cache; group is used', async () => {
  const h = home(), agents = JSON.parse(fs.readFileSync(path.join(h.H, 'fake/agents.json'), 'utf8'))
  agents.agents.push({ ...agents.agents[0], orcaSessionId: 'a3', repo: 'Another name', worktreeId: `r1::${h.H}/Sourcecode/acme/shop` })
  h.put('fake/agents.json', agents); h.put('fake/answers.json', { 'orca_session_id:a1': 'x', 'orca_session_id:a2': 'x', 'orca_session_id:a3': 'x', 'orca_session_id:b1': 'x' }); await h.run()
  h.put('.config/flow/repos.yaml', '# x\nshop:\n  kanban: no   # a test\nsite:\n  group: "other"\n')
  h.forget(); const { out } = await h.run()
  assert.deepEqual(out.skipped, ['shop'])
  assert.deepEqual(out.cards.filter((c) => c.repo === 'shop'), [])
  assert.equal(out.loose[0].group, 'other')
  const kept = () => {
    const { sources, answers } = JSON.parse(fs.readFileSync(path.join(h.cache, 'cache.json'), 'utf8'))
    return [...Object.keys(sources), ...sources['orca:sessions'].data.agents.map((a) => a.repo), ...sources.github.data.map((p) => p.repo), ...Object.keys(answers)].filter((x) => /shop|a1|a3/.test(x))
  }
  assert.deepEqual(kept(), [], 'neither beads, PRs, sessions nor answers')
  assert.ok(!h.calls().some((c) => c.includes('orca_session_id:a1')), 'its answer is not read')
  // Nor when the sources fail and the older cache is used.
  h.put('.config/flow/repos.yaml', ''); await h.run()
  h.put('.config/flow/repos.yaml', 'shop:\n  kanban: no\n'); h.put('mode', 'fail-gh;fail-orca;'); await h.run()
  assert.deepEqual(kept(), [])
})
test('malformed records cost at most their own source', async () => {
  const h = home()
  h.put('fake/bd-shop.json', [{ id: 's-1', title: 7, status: 'open', issue_type: 'epic', labels: [null, 'change:cart'], dependencies: [null], updated_at: 'never' }, null])
  const { code, out } = await h.run()
  assert.equal(code, 0)
  assert.ok(card(out, 'bead:shop:s-1') && card(out, 'item:i1'))
})
test('an answer of another shape is a failure, not an empty source', async () => {
  const h = home(); h.put('fake/bd-shop.json', { issues: [] }); h.put('fake/bots.json', {}); h.put('fake/agents.json', { agents: null })
  const { out } = await h.run()
  assert.deepEqual(['beads:shop', 'orca:items', 'orca:sessions', 'beads:site'].map((s) => source(out, s).ok), [false, false, false, true])
})
test('a pipe or a huge file in a repository does not hold the run', async () => {
  const h = home(), dir = path.join(h.H, 'worktrees/shop/cart/openspec/changes/cart')
  fs.rmSync(path.join(dir, 'tasks.md')); execFileSync('mkfifo', [path.join(dir, 'tasks.md')])
  const { code, out, took } = await h.run()
  assert.ok(code === 0 && took < 5000, `${code}, ${took} ms`)
  assert.equal(card(out, 'bead:shop:s-1').progress, null)
  fs.rmSync(path.join(dir, 'tasks.md')); fs.writeFileSync(path.join(dir, 'tasks.md'), '- [x] a\n'); fs.truncateSync(path.join(dir, 'tasks.md'), 64 << 20)
  assert.equal(card((await h.run()).out, 'bead:shop:s-1').progress, null)
})
