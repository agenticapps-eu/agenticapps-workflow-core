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

declare module 'orca' {
  interface PluginRequests {
    'mail.inbox': { input: { all: boolean }; output: Threads }
    /** `current`: the active workspace's project, when a channel has its name. */
    'mail.channels': { output: Channels & { current: string | null } }
    'mail.channel': { input: { name: string }; output: Threads }
    'mail.thread': { input: { id: string }; output: Conversation }
  }
}
