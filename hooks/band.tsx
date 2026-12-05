import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { CrewSummary } from '../types'

// One line above the prompt while crew has open tasks, plus a toast when a worker finishes or needs you.
// Reads <project>/.crew/state every 5s; zero tokens, nothing drawn in projects without crew state.
const summary = atom({ plugin: 'crew', key: 'summary' } as const, null)

const OPEN = ['in-flight', 'blocked', 'failed', 'review']
const TOAST: Record<string, string> = {
  review: 'done, ready to land',
  blocked: 'needs an answer',
  failed: 'failed, escalate or take over',
}

export const register: Register = on => {
  let last: Record<string, string> = {}

  on('session.start', async ($, e, next) => {
    const dir = `${await $.session.cwd()}/.crew/state`
    $.clock.every(5000, async () => {
      let tasks: { id: string; slug: string; status: string; model?: string }[]
      try {
        tasks = JSON.parse(await $.fs.read(`${dir}/backlog.json`))
      } catch {
        return
      }
      const open = tasks.filter(t => OPEN.includes(t.status))
      const counts: Record<string, number> = {}
      for (const t of open) counts[t.status] = (counts[t.status] ?? 0) + 1
      const models = [...new Set(open.filter(t => t.status === 'in-flight').map(t => t.model ?? '?'))]
      let events = 0
      try {
        events = (await $.fs.list(`${dir}/wake-queue`)).length
      } catch {}
      for (const t of tasks) {
        const was = last[t.id]
        if (was !== undefined && was !== t.status && TOAST[t.status]) $.ui.toast(`crew: ${t.slug} ${TOAST[t.status]}`)
        last[t.id] = t.status
      }
      await update($, summary, () => (open.length ? { counts, models, events } : null))
    })
    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const s: CrewSummary | null = await read($, summary)
    if (s === null || e.props.hasSurvey) return next(e)
    const { Text } = $.ui.resolve(e)
    const run = s.counts['in-flight'] ?? 0
    const you = (s.counts.blocked ?? 0) + (s.counts.failed ?? 0)
    const parts = [
      run ? `${run} working (${s.models.join(', ')})` : '',
      you ? `${you} need you` : '',
      s.counts.review ? `${s.counts.review} to land` : '',
      s.events ? `${s.events} event${s.events > 1 ? 's' : ''}` : '',
    ].filter(Boolean)
    return <Text dimColor>⛭ crew · {parts.join(' · ') || 'idle'} · crew-board</Text>
  })
}
