export type CrewWorker = {
  slug: string
  todo: string
  now: string
}

export type CrewSummary = {
  counts: Record<string, number>
  models: string[]
  events: number
  workers?: CrewWorker[]
}

declare module 'claude-code' {
  interface PluginState {
    crew: { summary: CrewSummary | null }
  }
}
