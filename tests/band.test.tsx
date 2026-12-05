import { expect, mock, test } from 'claude-code/testing'

const BAND = { plugin: 'crew', component: 'AbovePrompt', surface: 'terminal',
  props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 4, bodyColumns: 120, scroll: { offset: 0, bodyRows: 4 }, view: {} },
} as const

test('band counts open tasks and toasts a worker that finished', async ($, on) => {
  const clock = mock.clock(on)
  let backlog = [{ id: '1', slug: 'fix-add', status: 'in-flight', model: 'haiku' }]
  const toasts: string[] = []
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('session.cwd', () => ({ value: '/p' }))
  on('fs.read', () => ({ value: JSON.stringify(backlog) }))
  on('fs.list', () => ({ value: [] }))
  on('ui.toast', (_, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })

  await $.session.start({ cwd: '/p', surface: 'terminal', isInteractive: true })
  await clock.advance(5000)
  let ui = await $.ui.mount(BAND)
  expect((await ui.find({ type: 'Text' }))?.text).toBe('⛭ crew · 1 working (haiku) · crew-board')
  await ui.unmount()

  backlog = [{ id: '1', slug: 'fix-add', status: 'review', model: 'haiku' }]
  await clock.advance(5000)
  expect(toasts).toEqual(['crew: fix-add done, ready to land'])
  ui = await $.ui.mount(BAND)
  expect((await ui.find({ type: 'Text' }))?.text).toBe('⛭ crew · 1 to land · crew-board')
  await ui.unmount()
})

test('no crew state draws nothing', async ($, on) => {
  const clock = mock.clock(on)
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('session.cwd', () => ({ value: '/p' }))
  on('fs.read', () => {
    throw new Error('ENOENT')
  })
  await $.session.start({ cwd: '/p', surface: 'terminal', isInteractive: true })
  await clock.advance(5000)
  const ui = await $.ui.mount(BAND)
  expect(await ui.find({ type: 'Text' })).toBeUndefined()
  await ui.unmount()
})
