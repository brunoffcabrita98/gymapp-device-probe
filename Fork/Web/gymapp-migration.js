// GymApp's original file is read, never removed or rewritten by this migration.
// A custom id deliberately has no catalogue media: a similar name is not an exact mapping.
const PREFIX = 'gymapp-legacy:'
// Explicit ids verified against upstream 1160bc's exercise names and equipment.
export const VERIFIED_EXERCISE_IDS = Object.freeze({
  'bench-press': '0025', 'incline-dumbbell': '0314', 'cable-fly': '0227', 'push-up': '0662',
  'seated-row': '0861', 'pull-up': '0652', squat: '0043', 'leg-extension': '0585',
  'romanian-deadlift': '0085', 'hip-thrust': '1060', lunge: '0336', 'shoulder-press': '0405',
  'lateral-raise': '0334', 'biceps-curl': '0294', 'triceps-pushdown': '0201', crunch: '0274'
})
const exerciseID = id => VERIFIED_EXERCISE_IDS[id] || PREFIX + id
const EPOCH = Date.UTC(2001, 0, 1)
const array = value => Array.isArray(value) ? value : []
const number = value => typeof value === 'number' && Number.isFinite(value)
const milliseconds = value => {
  if (!number(value)) throw new Error('Invalid GymApp date')
  const result = EPOCH + value * 1000
  if (!Number.isFinite(new Date(result).getTime())) throw new Error('Invalid GymApp date')
  return result
}
const day = value => {
  const d = new Date(value)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

export function convertLegacyState(legacy, exercises = [], now = Date.now()) {
  if (!legacy || legacy.schemaVersion !== 1) throw new Error('Unsupported GymApp schema')
  const sessions = [...array(legacy.sessions), ...(legacy.activeWorkout ? [legacy.activeWorkout] : [])]
  const used = new Set(array(legacy.plans).flatMap(p => array(p.exerciseIDs)))
  for (const session of sessions) for (const entry of array(session.exercises)) used.add(entry.exerciseID)
  for (const id of Object.keys(legacy.exerciseNotes || {})) used.add(id)
  if ([...used].some(id => typeof id !== 'string' || !id)) throw new Error('Invalid exercise id')
  const catalogue = new Map(array(exercises).map(ex => [ex.id, ex]))
  const customEx = [...used].filter(id => !VERIFIED_EXERCISE_IDS[id]).sort().map(id => {
    const source = catalogue.get(id)
    return { id: PREFIX + id, n: source?.name || id, custom: true, bp: null,
      eq: source?.equipment || '', tg: '', st: array(source?.instructions),
      desc: legacy.exerciseNotes?.[id] || '', gymappLegacyID: id }
  })
  const convertSession = (source, active = false) => {
    const realStart = milliseconds(source.startedAt)
    const pausedMs = source.pausedSeconds * 1000
    if (!number(pausedMs) || pausedMs < 0) throw new Error('Invalid pause duration')
    const entries = array(source.exercises).map(entry => ({
      id: exerciseID(entry.exerciseID), note: entry.note || '', gymappLegacyEntryID: entry.id, gymappLegacyExerciseID: entry.exerciseID,
      sets: array(entry.sets).map(set => {
        if (!number(set.weight) || set.weight < 0 || !Number.isInteger(set.reps) || set.reps < 0) throw new Error('Invalid set')
        return { w: set.weight, r: set.reps, done: set.completed === true, gymappLegacyID: set.id }
      })
    }))
    const result = { id: `gymapp-session:${source.id}`, d: day(realStart), name: source.name,
      start: realStart + pausedMs, pausedMs, entries, note: source.note || '',
      routineIds: [], gymappLegacyID: source.id, gymappLegacyStartedAt: realStart }
    if (active) {
      if (source.pausedAt != null) result.pausedAt = milliseconds(source.pausedAt)
    } else {
      result.end = milliseconds(source.endedAt)
      if (result.end < result.start) throw new Error('Invalid session duration')
      result.vol = entries.flatMap(e => e.sets).filter(s => s.done).reduce((sum, s) => sum + s.w * s.r, 0)
      result.prs = []
    }
    return result
  }
  return {
    unit: 'kg', customEx,
    exNotes: Object.fromEntries(Object.entries(legacy.exerciseNotes || {}).map(([id, note]) => [exerciseID(id), note])),
    routines: array(legacy.plans).map(plan => ({ id: `gymapp-plan:${plan.id}`, name: plan.name,
      note: plan.note || '', ex: array(plan.exerciseIDs).map(id => ({ id: exerciseID(id), gymappLegacyID: id })), gymappLegacyID: plan.id })),
    workouts: array(legacy.sessions).map(session => convertSession(session)),
    active: legacy.activeWorkout ? convertSession(legacy.activeWorkout, true) : null,
    _ts: now,
    gymappLegacyMigration: { version: 1, importedAt: now, originalPreserved: true,
      source: 'ApplicationSupport/GymApp/gym-data-v1.json',
      originalExerciseNotes: { ...(legacy.exerciseNotes || {}) },
      profileAndNutrition: 'Available in the native GymApp profile; no automatic bidirectional sync.' }
  }
}

// Called only on a fresh local mobile store, before that store's first persist().
// A file that exists but cannot be decoded is not a fresh installation: never overwrite it.
export async function legacyStateForFreshInstall() {
  const { Capacitor, registerPlugin } = await import('@capacitor/core')
  if (!Capacitor.isNativePlatform() || !Capacitor.isPluginAvailable('GymAppBridge')) return null
  const { Filesystem, Directory } = await import('@capacitor/filesystem')
  for (const path of ['opengym-state.json', 'opengym-state.next.json']) {
    try { await Filesystem.stat({ path, directory: Directory.Data }); return null }
    catch (error) {
      // Only a positively identified absent file permits migration. Permission and I/O errors stop it.
      const code = String(error?.code || '')
      const message = String(error?.message || '')
      if (!/0008|ENOENT|not.?found|does not exist|no such file/i.test(`${code} ${message}`)) throw error
    }
  }
  const result = await registerPlugin('GymAppBridge').readLegacy()
  return result.exists ? convertLegacyState(result.state, result.exercises) : null
}
