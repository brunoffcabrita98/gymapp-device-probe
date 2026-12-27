// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from 'vitest'

const h = vi.hoisted(() => {
  vi.stubEnv('VITE_MOBILE', '1')
  return { files: new Map(), legacy: null, reads: 0 }
})
vi.mock('@capacitor/filesystem', () => ({
  Directory: { Data: 'DATA', Documents: 'DOCUMENTS', Cache: 'CACHE' }, Encoding: { UTF8: 'utf8' },
  Filesystem: {
    readFile: async ({ path, directory }) => {
      const key = directory + '/' + path
      if (!h.files.has(key)) throw new Error('File does not exist')
      return { data: h.files.get(key) }
    },
    stat: async ({ path, directory }) => {
      if (!h.files.has(directory + '/' + path)) throw new Error('File does not exist')
      return { size: h.files.get(directory + '/' + path).length }
    },
    writeFile: async ({ path, directory, data }) => { h.files.set(directory + '/' + path, data); return { uri: 'file://' + path } },
    rename: async ({ from, to, directory }) => { h.files.set(directory + '/' + to, h.files.get(directory + '/' + from)); h.files.delete(directory + '/' + from) }
  }
}))
vi.mock('@capacitor/core', () => ({
  Capacitor: { getPlatform: () => 'ios', isNativePlatform: () => true, isPluginAvailable: name => name === 'GymAppBridge' },
  registerPlugin: name => name === 'GymAppBridge'
    ? { readLegacy: async () => { h.reads++; return h.legacy } }
    : { setEnabled: async () => {} }
}))
vi.mock('@capacitor/local-notifications', () => ({ LocalNotifications: {
  cancel: async () => {}, checkPermissions: async () => ({ display: 'granted' }), requestPermissions: async () => ({ display: 'granted' }), schedule: async () => {}
} }))
vi.mock('@capacitor/app', () => ({ App: { addListener: () => ({ remove() {} }) } }))
vi.mock('../store/useUI.js', () => ({ useUI: { getState: () => ({ toast: () => {} }) } }))

afterEach(() => { window.dispatchEvent(new Event('pagehide')); localStorage.clear(); h.files.clear() })

it('boots the actual mobile store from GymApp and durably retains routines, custom exercises, sets, notes and timing', async () => {
  localStorage.clear(); h.files.clear(); h.reads = 0
  const legacy = { schemaVersion: 1,
    plans: [{ id: 'plan-one', name: 'Superior', note: 'Plano pessoal', exerciseIDs: ['bench-press', 'leg-press'] }],
    sessions: [{ id: 'session-one', name: 'Superior', startedAt: 800000000, endedAt: 800001800,
      pausedSeconds: 120, note: 'Sessão', exercises: [
        { id: 'bench-entry', exerciseID: 'bench-press', note: 'Banco 2', sets: [
          { id: 'set-one', weight: 60, reps: 8, completed: true }, { id: 'set-two', weight: 50, reps: 10, completed: true }] },
        { id: 'leg-entry', exerciseID: 'leg-press', note: 'Prensa 3', sets: [{ id: 'set-three', weight: 100, reps: 10, completed: false }] }
      ] }], activeWorkout: null, exerciseNotes: { 'bench-press': 'Pés apoiados' }
  }
  const original = JSON.stringify(legacy)
  h.legacy = { exists: true, raw: original, state: legacy, exercises: [{ id: 'leg-press', name: 'Prensa de pernas', equipment: 'Máquina', instructions: ['Ajusta o banco.'] }] }
  vi.resetModules()
  const { useStore } = await import('../store/useStore.js')
  await useStore.getState().boot()
  await useStore.getState().saveNow()
  expect(useStore.getState().ready).toBe(true)
  expect(h.reads).toBe(1)
  const S = useStore.getState().S
  expect(S.routines).toHaveLength(1)
  expect(S.routines[0].ex.map(e => e.id)).toEqual(['0025', 'gymapp-legacy:leg-press'])
  expect(S.customEx).toEqual([expect.objectContaining({ id: 'gymapp-legacy:leg-press', n: 'Prensa de pernas', custom: true, bp: null, eq: 'Máquina' })])
  expect(S.exNotes['0025']).toBe('Pés apoiados')
  expect(S.workouts).toHaveLength(1)
  expect(S.workouts[0].entries.flatMap(e => e.sets)).toHaveLength(3)
  expect(S.workouts[0].entries[0].note).toBe('Banco 2')
  expect(S.workouts[0].entries[1].id).toBe('gymapp-legacy:leg-press')
  expect(S.workouts[0].vol).toBe(980)
  expect(S.workouts[0].end - S.workouts[0].start).toBe(1680000)
  expect(S.gymappLegacyMigration.originalPreserved).toBe(true)
  const saved = JSON.parse(h.files.get('DATA/opengym-state.json'))
  expect(saved.routines).toEqual(S.routines)
  expect(saved.workouts).toEqual(S.workouts)
  expect(saved.customEx).toEqual(S.customEx)
  expect(saved.exNotes).toEqual(S.exNotes)
  expect(JSON.stringify(legacy)).toBe(original)
  // The next boot restores the OpenGym mirror and never re-imports the legacy document.
  localStorage.clear()
  vi.resetModules()
  const { useStore: reopened } = await import('../store/useStore.js')
  await reopened.getState().boot()
  expect(h.reads).toBe(1)
  expect(reopened.getState().S.workouts).toEqual(saved.workouts)
  expect(reopened.getState().S.customEx).toEqual(saved.customEx)
}, 30000)
