import {
  atom, Badge, Button, Callout, Card, CodeView, EmptyState, Heading, IconButton, List, ListItem, on, plugin, read, RelativeTime, Row, Select, set,
  Spinner, Stack, Switch, Tab, Tabs, Text, Textarea, type PanelContext
} from 'orca'
import type { Channels, Conversation, Labels, Target, Targets, Threads } from './protocol'

const REFRESH_MS = 30_000
/** Orca takes 16 KiB per text; 4,000 UTF-16 units are at most 12,000 bytes. */
const PIECE = 4000
/** Orca takes 5,000 nodes: a line is two, and 50 messages with all labels need up to 800. */
const MAX_LINES = 2000
/** Hard spaces are two bytes, and Orca takes 512 KiB per drawing. */
const MAX_INDENT = 20_000
/** The board takes 10,000 characters, and naming a profile needs some. */
const MAX_TEXT = 9500

type View = { tab: 'inbox' | 'channels'; channel?: string; thread?: string; compose?: boolean }
/** `to` is a value of the target list. */
type Draft = { id: string; text: string; to?: string }
type Data =
  | { kind: 'threads'; value: Threads }
  | { kind: 'channels'; value: Channels & { current: string | null } }
  | { kind: 'thread'; value: Conversation }
  | { kind: 'targets'; value: Targets }

const view = atom<View>('view', { tab: 'inbox' }, { persist: 'plugin' })
const showRead = atom('showRead', false, { persist: 'plugin' })
/** By thread id, or NEW. Orca closes a hidden panel, so they are stored. */
const drafts = atom<Record<string, Draft>>('drafts', {}, { persist: 'plugin' })
const NEW = 'new'
/** Why the last send of a draft failed. */
const failures = atom<Record<string, string>>({})
/** One write at a time. */
const writing = atom(false)
const marked = atom(false)
const data = atom<Data | null>(null)
const problem = atom<string | null>(null)

/** Counts visits to a view; an answer to an earlier visit is dropped. */
let visit = 0
let loadingVisit = -1
let loadedAt = 0

async function fetchView(): Promise<Data> {
  const { tab, channel, thread, compose } = read(view)
  if (compose) return { kind: 'targets', value: await plugin.request('mail.targets') }
  if (thread) return { kind: 'thread', value: await plugin.request('mail.thread', { id: thread }) }
  if (tab === 'inbox') return { kind: 'threads', value: await plugin.request('mail.inbox', { all: read(showRead) }) }
  if (channel) return { kind: 'threads', value: await plugin.request('mail.channel', { name: channel }) }
  return { kind: 'channels', value: await plugin.request('mail.channels') }
}

const words = (error: unknown) => ((error as { message?: string }).message || 'Unknown error').slice(0, 300)

async function load(): Promise<void> {
  if (loadingVisit === visit) return
  const mine = visit
  loadingVisit = mine
  loadedAt = Date.now()
  try {
    const answer = await fetchView()
    if (mine !== visit) return
    set(data, answer)
    set(problem, null)
  } catch (error) {
    if (mine !== visit) return
    set(problem, words(error))
  } finally {
    if (loadingVisit === mine) loadingVisit = -1
  }
}

function visitView(): Promise<void> {
  visit++
  set(data, null)
  set(problem, null)
  set(marked, false)
  return load()
}

/** Loads anew, past a request that is still running, and keeps what is shown. */
function reload(): Promise<void> {
  visit++
  return load()
}

function go(next: View): Promise<void> {
  set(view, next)
  return visitView()
}

function without<T>(all: Record<string, T>, id: string): Record<string, T> {
  const { [id]: _, ...rest } = all
  return rest
}

const newId = () => `${Date.now().toString(36)}-${Math.floor(Math.random() * 2 ** 52).toString(36)}`

function keep(at: string, change: Partial<Draft>): void {
  const draft = { ...(read(drafts)[at] ?? { id: newId(), text: '' }), ...change }
  set(drafts, draft.text || draft.to ? { ...read(drafts), [at]: draft } : without(read(drafts), at))
}

/** cyrb53 */
function hash(text: string): string {
  let a = 0xdeadbeef
  let b = 0x41c6ce57
  for (let i = 0; i < text.length; i++) {
    a = Math.imul(a ^ text.charCodeAt(i), 2654435761)
    b = Math.imul(b ^ text.charCodeAt(i), 1597334677)
  }
  a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909)
  b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909)
  return (4294967296 * (2097151 & b) + (a >>> 0)).toString(36)
}

/** The board posts a key once. Orca stores a draft 400 ms late, so the key is not
 *  made on Send but follows from the draft: it is the same after a crash. */
const keyOf = ({ id, text, to = '' }: Draft) => `${id}-${hash(`${to}\n${text}`)}`

function compose(here: View): Promise<void> {
  if (!read(drafts)[NEW]?.text) {
    set(drafts, without(read(drafts), NEW))
    if (here.channel) keep(NEW, { to: `channel:${here.channel}` })
  }
  return go({ ...here, compose: true })
}

function target(to: string): Target {
  const name = to.slice(to.indexOf(':') + 1)
  return to.startsWith('profile:') ? { profile: name } : { channel: name }
}

/** The answer belongs to the draft: Donald may have moved on meanwhile. */
async function send(id: string): Promise<void> {
  const draft = read(drafts)[id]
  if (!draft?.text.trim() || read(writing)) return
  const { text, to } = draft
  const key = keyOf(draft)
  const mine = visit
  let posted: { id: string; channel: string } | null = null
  set(failures, without(read(failures), id))
  set(writing, true)
  try {
    if (id === NEW) posted = await plugin.request('mail.post', { to: target(to!), text, key })
    else await plugin.request('mail.reply', { id, text, key })
    const now = read(drafts)[id]
    if (now?.text === text && now.to === to) set(drafts, without(read(drafts), id))
    else if (now) keep(id, { id: newId() })
  } catch (error) {
    set(failures, { ...read(failures), [id]: words(error) })
    return
  } finally {
    set(writing, false)
  }
  if (posted && mine === visit) return go({ tab: 'channels', channel: posted.channel, thread: posted.id })
  if (read(view).thread === id) return reload()
}

async function mark(id: string): Promise<void> {
  if (read(writing)) return
  const mine = visit
  set(writing, true)
  try {
    await plugin.request('mail.mark', { id })
  } catch (error) {
    if (mine === visit) set(problem, words(error))
    return
  } finally {
    set(writing, false)
  }
  if (mine !== visit) return
  set(marked, true)
  return reload()
}

export function setup(ctx: PanelContext): void {
  visit++
  let wasVisible = read(ctx.visible)
  let workspace: string | null | undefined
  const timer = setInterval(() => {
    const visible = read(ctx.visible)
    if (visible && (!wasVisible || Date.now() - loadedAt >= REFRESH_MS)) void load()
    wasVisible = visible
  }, 1000)
  ctx.subscriptions.push({ dispose: () => clearInterval(timer) })
  ctx.subscriptions.push(
    on('workspace.changed', ({ context }) => {
      const id = context?.workspaceId ?? null
      const moved = workspace !== undefined && workspace !== id
      workspace = id
      const { tab, channel, thread } = read(view)
      if (moved && tab === 'channels' && !channel && !thread && read(ctx.visible)) {
        visit++
        void load()
      }
    })
  )
  if (wasVisible) void load()
}

/** Never cuts inside a character. */
function pieces(text: string): string[] {
  const out: string[] = []
  let rest = text
  while (rest.length > PIECE) {
    const end = /[\uD800-\uDBFF]/.test(rest[PIECE - 1]!) ? PIECE - 1 : PIECE
    out.push(rest.slice(0, end))
    rest = rest.slice(end)
  }
  return [...out, rest]
}

const indent = (text: string) =>
  text.replace(/^[ \t]+/gm, (space) => '\u00a0'.repeat(space.replaceAll('\t', '    ').length))
const indentation = (text: string) => (indent(text).match(/^\u00a0+/gm) ?? []).reduce((sum, { length }) => sum + length, 0)

/** Text joins lines and drops indentation, so each line is one, with hard spaces in front. */
function Body({ text, boxed }: { text: string; boxed: boolean }) {
  if (boxed) return <Stack gap="none">{pieces(text).map((piece, i) => <CodeView key={String(i)} code={piece} wrap />)}</Stack>
  const lines = indent(text).split('\n').flatMap(pieces)
  return (
    <Stack gap="none">
      {lines.map((line, i) => (
        <Text key={String(i)}>{line || '\u00a0'}</Text>
      ))}
    </Stack>
  )
}

function Time({ at }: { at: string | null }) {
  const ms = at ? Date.parse(at) : NaN
  return Number.isNaN(ms) ? null : <RelativeTime at={ms} muted />
}

function LabelBadges({ labels }: { labels: Labels }) {
  const shown = (['repo', 'change', 'bead'] as const).filter((key) => labels[key])
  return shown.length === 0 ? null : (
    <Row gap="xs" wrap>
      {shown.map((key) => (
        <Badge key={key}>{`${key}=${labels[key]}`}</Badge>
      ))}
    </Row>
  )
}

function ThreadList({ value, here }: { value: Threads; here: View }) {
  if (value.threads.length === 0) {
    const unread = here.tab === 'inbox' && !read(showRead)
    return <EmptyState icon="check" title={unread ? 'No unread mail' : 'No threads'} />
  }
  return (
    <Stack gap="sm">
      <List label="Threads">
        {value.threads.map((thread) => (
          <ListItem
            key={thread.id}
            title={thread.subject || '(no subject)'}
            description={[thread.from, here.channel ? null : thread.channel].filter(Boolean).join(' in ')}
            onPress={() => go({ ...here, thread: thread.id })}
          >
            <Row gap="xs" wrap>
              {thread.unread ? <Badge tone="accent">{`${thread.unread} unread`}</Badge> : null}
              {thread.replies ? <Badge>{`${thread.replies} ${thread.replies === 1 ? 'reply' : 'replies'}`}</Badge> : null}
              <Time at={thread.at} />
            </Row>
          </ListItem>
        ))}
      </List>
      {value.more ? <Text muted size="xs">There are more threads on the board.</Text> : null}
    </Stack>
  )
}

function ChannelList({ value }: { value: Channels & { current: string | null } }) {
  if (value.channels.length === 0) return <EmptyState title="No channels" />
  const first = value.channels.filter(({ name }) => name === value.current)
  const others = value.channels.filter(({ name }) => name !== value.current)
  return (
    <Stack gap="sm">
      <List label="Channels">
        {[...first, ...others].map(({ name, threads }) => (
          <ListItem
            key={name}
            title={name}
            description={threads === null ? undefined : `${threads} ${threads === 1 ? 'thread' : 'threads'}`}
            onPress={() => go({ tab: 'channels', channel: name })}
          >
            {name === value.current ? <Badge tone="accent">this workspace</Badge> : null}
          </ListItem>
        ))}
      </List>
      {value.more ? <Text muted size="xs">There are more channels on the board.</Text> : null}
    </Stack>
  )
}

function Composer({ id, label, targets }: { id: string; label: string; targets?: string[] }) {
  const draft = read(drafts)[id]
  const text = draft?.text ?? ''
  const failure = read(failures)[id]
  const ready = text.trim() !== '' && !read(writing) && (!targets || targets.includes(draft?.to ?? ''))
  return (
    <Stack gap="xs">
      <Textarea
        label={label}
        rows={4}
        maxLength={MAX_TEXT}
        value={text}
        onChange={(next) => keep(id, { text: next })}
        onSubmit={() => (ready ? send(id) : undefined)}
      />
      {failure ? (
        <Callout tone="warning" icon="warning" title={failure}>
          <Text size="xs">Your text is kept. Sending it again unchanged does not send it twice.</Text>
        </Callout>
      ) : null}
      <Row justify="end">
        <Button size="sm" disabled={!ready} onPress={() => send(id)}>Send</Button>
      </Row>
    </Stack>
  )
}

function NewMessage({ value }: { value: Targets }) {
  const options = [
    ...value.channels.map((name) => ({ value: `channel:${name}`, label: `Channel ${name}` })),
    ...value.profiles.map((name) => ({ value: `profile:${name}`, label: `Agent ${name}` }))
  ]
  const draft = read(drafts)[NEW]
  return (
    <Stack gap="sm">
      <Select
        label="To"
        placeholder="Channel or agent"
        options={options}
        value={draft?.to ?? ''}
        onChange={(to) => keep(NEW, { to })}
      />
      {value.more ? <Text muted size="xs">There are more on the board.</Text> : null}
      <Text muted size="xs">A message to an agent goes to the channel donald and names the agent.</Text>
      <Composer id={NEW} label="Message" targets={options.map(({ value }) => value)} />
    </Stack>
  )
}

function ThreadView({ value, here }: { value: Conversation; here: View }) {
  const [first, ...replies] = value.messages
  const newest = value.messages.at(-1)
  const total = (count: (text: string) => number) => value.messages.reduce((sum, { text }) => sum + count(text), 0)
  const boxed = total((text) => text.split('\n').length) > MAX_LINES || total(indentation) > MAX_INDENT
  const card = (message: Conversation['messages'][number]) => (
    <Card key={message.id} title={message.from}>
      <Stack gap="xs">
        <Row gap="xs" wrap>
          <Time at={message.at} />
          <LabelBadges labels={message.labels} />
        </Row>
        {message.deleted ? <Text muted>(deleted)</Text> : <Body text={message.text} boxed={boxed} />}
        {message.cut ? <Text tone="warning" size="xs">This message was cut; the rest is on the board.</Text> : null}
      </Stack>
    </Card>
  )
  return (
    <Stack gap="sm">
      {first ? card(first) : null}
      {value.left_out > 0 ? <Text muted size="xs">{`${value.left_out} older messages are not shown.`}</Text> : null}
      {replies.map(card)}
      {here.tab === 'inbox' && newest ? (
        <Row gap="xs">
          <Button variant="outline" size="sm" icon="check" disabled={read(writing)} onPress={() => mark(newest.id)}>
            Mark as read
          </Button>
          {read(marked) ? <Text muted size="xs">Marked as read.</Text> : null}
        </Row>
      ) : null}
      <Composer id={value.thread} label="Reply" />
    </Stack>
  )
}

function Content({ here }: { here: View }) {
  const shown = read(data)
  if (!shown) return read(problem) ? null : <Spinner label="Loading" />
  if (shown.kind === 'threads') return <ThreadList value={shown.value} here={here} />
  if (shown.kind === 'channels') return <ChannelList value={shown.value} />
  if (shown.kind === 'targets') return <NewMessage value={shown.value} />
  return <ThreadView value={shown.value} here={here} />
}

export default function Panel() {
  const here = read(view)
  const inside = here.thread !== undefined || here.channel !== undefined || here.compose === true
  const message = read(problem)
  const title = here.compose ? 'New message' : here.thread ? `Thread #${here.thread}` : here.channel
  return (
    <Stack gap="md">
      <Row justify="between">
        {inside ? (
          <Row gap="xs">
            <Button
              variant="ghost"
              size="sm"
              onPress={() => go((here.thread || here.compose) && here.channel ? { tab: here.tab, channel: here.channel } : { tab: here.tab })}
            >
              Back
            </Button>
            <Heading level={2}>{title}</Heading>
          </Row>
        ) : (
          <Tabs label="Mail" value={here.tab} onChange={(tab) => go({ tab: tab === 'channels' ? 'channels' : 'inbox' })}>
            <Tab value="inbox" label="Inbox" />
            <Tab value="channels" label="Channels" />
          </Tabs>
        )}
        <IconButton icon="refresh" label="Refresh" onPress={load} />
      </Row>
      {here.thread || here.compose ? null : (
        <Row justify="between">
          {here.tab === 'inbox' ? (
            <Switch label="Show read threads" checked={read(showRead)} onChange={(on) => (set(showRead, on), visitView())} />
          ) : null}
          <Button variant="outline" size="sm" icon="edit" onPress={() => compose(here)}>New message</Button>
        </Row>
      )}
      {message ? (
        <Callout tone="warning" icon="warning" title={message}>
          {read(data) ? <Text size="xs">Showing what was loaded before.</Text> : null}
        </Callout>
      ) : null}
      <Content here={here} />
    </Stack>
  )
}
