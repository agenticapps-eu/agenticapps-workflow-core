// What `flow-mail-ui --json` prints, and the requests between panel and worker.
export type Labels = { repo?: string; change?: string; bead?: string }
export type Thread = {
  id: string
  channel: string | null
  subject: string
  from: string
  at: string | null
  unread: number | null
  replies: number | null
  labels: Labels
}
export type Message = {
  id: string
  from: string
  at: string | null
  text: string
  cut: boolean
  deleted: boolean
  labels: Labels
}
export type Threads = { threads: Thread[]; more: boolean }
export type Channels = { channels: { name: string; threads: number | null }[]; more: boolean }
export type Conversation = { thread: string; channel: string | null; messages: Message[]; left_out: number }
export type Targets = { channels: string[]; profiles: string[]; more: boolean }
export type Target = { channel: string } | { profile: string }

declare module 'orca' {
  interface PluginRequests {
    'mail.inbox': { input: { all: boolean }; output: Threads }
    /** `current`: the active workspace's project, when a channel has its name. */
    'mail.channels': { output: Channels & { current: string | null } }
    'mail.channel': { input: { name: string }; output: Threads }
    'mail.thread': { input: { id: string }; output: Conversation }
    /** Whom a new message can go to. */
    'mail.targets': { output: Targets }
    /** The same `key` posts once, however often it is sent. */
    'mail.reply': { input: { id: string; text: string; key: string }; output: { id: string } }
    'mail.post': { input: { to: Target; text: string; key: string }; output: { id: string; channel: string } }
    /** Reads the inbox thread up to this message. */
    'mail.mark': { input: { id: string }; output: { id: string } }
  }
}
