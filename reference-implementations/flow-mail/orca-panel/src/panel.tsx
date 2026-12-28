import {
  atom, Badge, Button, Callout, Card, CodeView, EmptyState, Heading, IconButton, List, ListItem, on, plugin, read, RelativeTime, Row, set,
  Spinner, Stack, Switch, Tab, Tabs, Text, type PanelContext
} from 'orca'
import type { Channels, Conversation, Labels, Threads } from './protocol'

const REFRESH_MS = 30_000
/** Orca takes 16 KiB per text; 4,000 UTF-16 units are at most 12,000 bytes. */
const PIECE = 4000
/** Orca takes 5,000 nodes: a line is two, and 50 messages with all labels need up to 800. */
const MAX_LINES = 2000
/** Hard spaces are two bytes, and Orca takes 512 KiB per drawing. */
const MAX_INDENT = 20_000

type View = { tab: 'inbox' | 'channels'; channel?: string; thread?: string }
type Data =
  | { kind: 'threads'; value: Threads }
  | { kind: 'channels'; value: Channels & { current: string | null } }
  | { kind: 'thread'; value: Conversation }

const view = atom<View>('view', { tab: 'inbox' }, { persist: 'plugin' })
const showRead = atom('showRead', false, { persist: 'plugin' })
const data = atom<Data | null>(null)
const problem = atom<string | null>(null)

/** Counts visits to a view; an answer to an earlier visit is dropped. */
let visit = 0
let loadingVisit = -1
let loadedAt = 0

async function fetchView(): Promise<Data> {
  const { tab, channel, thread } = read(view)
  if (thread) return { kind: 'thread', value: await plugin.request('mail.thread', { id: thread }) }
  if (tab === 'inbox') return { kind: 'threads', value: await plugin.request('mail.inbox', { all: read(showRead) }) }
  if (channel) return { kind: 'threads', value: await plugin.request('mail.channel', { name: channel }) }
  return { kind: 'channels', value: await plugin.request('mail.channels') }
}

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
    set(problem, ((error as { message?: string }).message || 'Unknown error').slice(0, 300))
  } finally {
    if (loadingVisit === mine) loadingVisit = -1
  }
}

function visitView(): Promise<void> {
  visit++
  set(data, null)
  set(problem, null)
  return load()
}

function go(next: View): Promise<void> {
  set(view, next)
  return visitView()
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

function ThreadView({ value }: { value: Conversation }) {
  const [first, ...replies] = value.messages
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
    </Stack>
  )
}

function Content({ here }: { here: View }) {
  const shown = read(data)
  if (!shown) return read(problem) ? null : <Spinner label="Loading" />
  if (shown.kind === 'threads') return <ThreadList value={shown.value} here={here} />
  if (shown.kind === 'channels') return <ChannelList value={shown.value} />
  return <ThreadView value={shown.value} />
}

export default function Panel() {
  const here = read(view)
  const inside = here.thread !== undefined || here.channel !== undefined
  const message = read(problem)
  const title = here.thread ? `Thread #${here.thread}` : here.channel
  return (
    <Stack gap="md">
      <Row justify="between">
        {inside ? (
          <Row gap="xs">
            <Button
              variant="ghost"
              size="sm"
              onPress={() => go(here.thread && here.channel ? { tab: here.tab, channel: here.channel } : { tab: here.tab })}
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
      {!inside && here.tab === 'inbox' ? (
        <Switch label="Show read threads" checked={read(showRead)} onChange={(on) => (set(showRead, on), visitView())} />
      ) : null}
      {message ? (
        <Callout tone="warning" icon="warning" title={message}>
          {read(data) ? <Text size="xs">Showing what was loaded before.</Text> : null}
        </Callout>
      ) : null}
      <Content here={here} />
    </Stack>
  )
}
