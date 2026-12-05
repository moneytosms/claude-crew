export type CrewSummary = {
  counts: Record<string, number>
  models: string[]
  events: number
}

declare module 'claude-code' {
  interface PluginState {
    crew: { summary: CrewSummary | null }
  }
}
