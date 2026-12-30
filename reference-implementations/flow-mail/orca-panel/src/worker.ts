import { execFile } from 'node:child_process'
import { homedir } from 'node:os'
import { join } from 'node:path'
import type { OrcaWorkerApi } from 'orca/worker'
import type { Channels, Conversation, Threads } from './protocol'

/** Orca passes the message on to the panel, but not a code of ours. */
function failure(message: string): Error {
  return new Error(message.trim().slice(0, 300))
}

/** `flow-mail-ui --json <args>`, `text` on its stdin: exit 3 means the board does not answer. */
function run<T>(args: string[], text?: string): Promise<T> {
  const script = join(process.env.FLOW_BIN || join(homedir(), '.agenticapps/bin'), 'flow-mail-ui')
  return new Promise((resolve, reject) => {
    const child = execFile(script, ['--json', ...args], { timeout: 12_000, killSignal: 'SIGKILL', maxBuffer: 4 << 20 }, (error, stdout, stderr) => {
      if (error?.code === 'ENOENT') return reject(failure(`flow-mail-ui is not installed at ${script}`))
      if (error?.killed) return reject(failure('flow-mail-ui did not finish within 12 s'))
      if (error) return reject(failure(Number(error.code) === 3 ? 'The board does not answer.' : stderr || error.message))
      try {
        resolve(JSON.parse(stdout))
      } catch {
        reject(failure('flow-mail-ui printed something unexpected'))
      }
    })
    // A script that ends without reading breaks the pipe; its exit code says why.
    child.stdin?.on('error', () => {})
    child.stdin?.end(text)
  })
}

const running = new Map<string, Promise<unknown>>()

function ask<T>(...args: string[]): Promise<T> {
  const key = JSON.stringify(args)
  let answer = running.get(key)
  if (!answer) {
    answer = run<unknown>(args).finally(() => running.delete(key))
    running.set(key, answer)
  }
  return answer as Promise<T>
}

async function activeProject(orca: OrcaWorkerApi): Promise<string | null> {
  try {
    const context = await orca.host.call('workspace.readContext')
    if (!context?.workspaceId) return null
    const { workspaces } = await orca.host.call('workspace.list')
    return workspaces.find((workspace) => workspace.id === context.workspaceId)?.project ?? null
  } catch {
    return null
  }
}

export default function activate(orca: OrcaWorkerApi): void {
  orca.panels.handle('mail.inbox', ({ all }) => ask<Threads>('inbox', ...(all ? ['--all'] : [])))
  orca.panels.handle('mail.channel', ({ name }) => ask<Threads>('channel', name))
  orca.panels.handle('mail.thread', ({ id }) => ask<Conversation>('thread', id))
  orca.panels.handle('mail.targets', async () => {
    const [channels, profiles] = await Promise.all([
      ask<Channels>('channels'),
      ask<{ profiles: { name: string }[]; more: boolean }>('profiles')
    ])
    return {
      channels: channels.channels.map(({ name }) => name),
      profiles: profiles.profiles.map(({ name }) => name),
      more: channels.more || profiles.more
    }
  })
  orca.panels.handle('mail.reply', ({ id, text, key }) => run<{ id: string }>(['reply', id, key], text))
  orca.panels.handle('mail.post', ({ to, text, key }) =>
    run<{ id: string; channel: string }>('channel' in to ? ['post', to.channel, key] : ['post-to', to.profile, key], text)
  )
  orca.panels.handle('mail.mark', ({ id }) => run<{ id: string }>(['mark', id]))
  orca.panels.handle('mail.channels', async () => {
    const [answer, project] = await Promise.all([ask<Channels>('channels'), activeProject(orca)])
    return { ...answer, current: answer.channels.some(({ name }) => name === project) ? project : null }
  })
}
