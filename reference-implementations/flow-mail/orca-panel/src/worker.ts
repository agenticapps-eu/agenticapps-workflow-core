import { execFile } from 'node:child_process'
import { homedir } from 'node:os'
import { join } from 'node:path'
import type { OrcaWorkerApi } from 'orca/worker'
import type { Channels, Conversation, Threads } from './protocol'

function failure(code: 'unreachable' | 'failed', message: string): Error {
  return Object.assign(new Error(message.trim().slice(0, 300)), { code })
}

/** `flow-mail-ui --json <args>`: exit 3 means the board does not answer. */
function run(args: string[]): Promise<unknown> {
  const script = join(process.env.FLOW_BIN || join(homedir(), '.agenticapps/bin'), 'flow-mail-ui')
  return new Promise((resolve, reject) => {
    execFile(script, ['--json', ...args], { timeout: 12_000, killSignal: 'SIGKILL', maxBuffer: 4 << 20 }, (error, stdout, stderr) => {
      if (error?.code === 'ENOENT') return reject(failure('failed', `flow-mail-ui is not installed at ${script}`))
      if (error?.killed) return reject(failure('failed', 'flow-mail-ui did not finish within 12 s'))
      if (error) return reject(failure(Number(error.code) === 3 ? 'unreachable' : 'failed', stderr || error.message))
      try {
        resolve(JSON.parse(stdout))
      } catch {
        reject(failure('failed', 'flow-mail-ui printed something unexpected'))
      }
    })
  })
}

const running = new Map<string, Promise<unknown>>()

function ask<T>(...args: string[]): Promise<T> {
  const key = JSON.stringify(args)
  let answer = running.get(key)
  if (!answer) {
    answer = run(args).finally(() => running.delete(key))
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
  orca.panels.handle('mail.channels', async () => {
    const [answer, project] = await Promise.all([ask<Channels>('channels'), activeProject(orca)])
    return { ...answer, current: answer.channels.some(({ name }) => name === project) ? project : null }
  })
}
