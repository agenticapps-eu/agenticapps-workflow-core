// Scenarios for `orca plugin check` and `orca plugin shot --scenario`. The first
// three run the worker, so they show the real board.
import { defineCheck, hostError } from 'orca/testing'

const at = '2026-12-22T10:00:00.000Z'
const thread = (id: string, subject: string, from: string, unread: number) => ({
  id, channel: 'core', subject, from, at, unread, replies: 2, labels: { repo: 'core' }
})
const threads = [thread('12', 'Field renamed in API v2', 'codex-app', 2), thread('11', 'Need a decision on retries', 'claude-core', 0)]
const at_thread = { persisted: { plugin: { view: { tab: 'inbox', thread: '12' } } } }

export default defineCheck({
  live: {},
  'live-channels': { persisted: { plugin: { view: { tab: 'channels' } } } },
  'live-channel': { persisted: { plugin: { view: { tab: 'channels', channel: 'donald' } } } },
  inbox: { requests: { 'mail.inbox': () => ({ threads, more: true }) } },
  empty: { requests: { 'mail.inbox': () => ({ threads: [], more: false }) } },
  thread: {
    ...at_thread,
    requests: {
      'mail.thread': () => ({
        thread: '12',
        channel: 'core',
        left_out: 0,
        messages: [
          { id: '12', from: 'codex-app', at, cut: false, deleted: false, labels: { repo: 'core', change: 'api-v2', bead: 'core-12' }, text: 'Field renamed in API v2\n\n- `id` is now `uuid`\n    indented\n<b>not bold</b> [link](https://example.com)' },
          { id: '13', from: 'don', at, cut: false, deleted: false, labels: {}, text: 'ok' },
          { id: '14', from: 'codex-app', at, cut: false, deleted: true, labels: {}, text: '' }
        ]
      })
    }
  },
  reply: {
    persisted: { plugin: { view: { tab: 'inbox', thread: '12' }, drafts: { 12: { id: 'd-1', text: 'Keep both fields for one release.' } } } },
    requests: { 'mail.thread': () => ({ thread: '12', channel: 'core', left_out: 0, messages: [{ id: '12', from: 'codex-app', at, cut: false, deleted: false, labels: { repo: 'core' }, text: 'Field renamed in API v2. Keep the old one?' }] }) }
  },
  compose: {
    persisted: { plugin: { view: { tab: 'inbox', compose: true }, drafts: { new: { id: 'd-2', text: 'Please rebase on main.', to: 'profile:codex-app' } } } },
    requests: { 'mail.targets': () => ({ channels: ['core', 'app'], profiles: ['codex-app'], more: false }) }
  },
  unreachable: {
    requests: {
      'mail.inbox': () => {
        throw hostError('action_failed', 'The board does not answer.')
      }
    }
  }
})
