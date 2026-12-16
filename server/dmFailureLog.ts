import { appendFile, mkdir, stat, rename } from 'node:fs/promises'
import path from 'node:path'

const LOG_DIR = process.env.IW_LOG_DIR || path.resolve(process.cwd(), 'logs')
const LOG_FILE = path.join(LOG_DIR, 'dm_failures.log')

/**
 * Appends one line per failed DM call (provider, model, status, no keys or player text) to
 * logs/dm_failures.log, so outages and retired models are easy to spot. Never throws.
 */
export function logDMFailure(entry: { provider: string; model?: string; status?: number; attempt?: number; note?: string }): void {
  const line = JSON.stringify({ ts: new Date().toISOString(), ...entry }) + '\n'
  void (async () => {
    try {
      await mkdir(LOG_DIR, { recursive: true })
      const s = await stat(LOG_FILE).catch(() => null)
      if (s && s.size > 512 * 1024) await rename(LOG_FILE, LOG_FILE + '.1')
      await appendFile(LOG_FILE, line)
    } catch {
      // Logging must never break a turn.
    }
  })()
}
