import { buildSessionEntries, buildSessionEntry } from './session-start.js'
import { pickedExerciseConfig, sessionVolume, workoutVolume } from './history.ts'
import { buildCompletedWorkout, sessionPrs, deviceZone } from './finish-workout.ts'
import { modeForSet, isSideSet, hasCompletedWork } from './workout-model.ts'
import { elapsedMs } from './workout-pause.js'

export const clone = value => JSON.parse(JSON.stringify(value))
export function buildBackup(training, profile, now = Date.now()) {
  if (!training || !Array.isArray(training.routines) || !Array.isArray(training.workouts)) throw new Error('Os dados de treino ainda não estão disponíveis para exportação.')
  if (!profile?.profile || !Array.isArray(profile.measurements) || !Array.isArray(profile.foods)) throw new Error('Os dados do perfil ainda não estão disponíveis para exportação.')
  return { schemaVersion: 1, exportedAt: new Date(now).toISOString(), training: clone(training), profile: clone(profile) }
}
export const id = () => globalThis.crypto?.randomUUID?.() || 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, c => { const r = Math.floor(Math.random() * 16); return (c === 'x' ? r : (r & 3) | 8).toString(16) })
export const day = (date = new Date()) => `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
export const number = value => Number(value || 0).toLocaleString('pt-PT', { maximumFractionDigits: 2 })
export const duration = milliseconds => { const n = Math.max(0, Math.floor(milliseconds / 1000)); return `${String(Math.floor(n / 3600)).padStart(2, '0')}:${String(Math.floor(n / 60) % 60).padStart(2, '0')}:${String(n % 60).padStart(2, '0')}` }
export const dateOf = w => new Date(w.start || `${w.d}T12:00:00`).toLocaleDateString('pt-PT', { day: 'numeric', month: 'long', year: 'numeric' })
export const unitOf = S => S.unit === 'lb' ? 'lb' : 'kg'
export const completedCount = w => (w?.entries || []).reduce((n, e) => n + (e.sets || []).filter(hasCompletedWork).length, 0)
export function decimal(text, { integer = false, min = 0, max = 2000 } = {}) {
  const raw = String(text ?? '').trim()
  if (!(integer ? /^\d+$/ : /^\d+(?:[.,]\d+)?$/).test(raw)) return null
  const value = Number(raw.replace(',', '.'))
  return Number.isFinite(value) && value >= min && value <= max ? value : null
}
export function rowMode(entry, row) { return modeForSet(row, entry?.target) }
export function protectedRow(row) { return isSideSet(row) || !!row?.drops?.length || !!row?.clusters?.length || ['restpause', 'dropset'].includes(row?.type) || (row?.sec != null && (row?.km != null || row?.speed != null) && row?.min == null) }
export function protectedSession(active) { return !!active?.editingWorkoutId || (active?.entries || []).some(e => (e.sets || []).some(protectedRow)) }
export function fieldsFor(entry, row) {
  const mode = rowMode(entry, row)
  if (mode === 'time') return [{ key: 'w', label: 'Carga', min: 0, max: 2000 }, { key: 'sec', label: 'Segundos', min: 1, max: 86400 }]
  if (mode === 'cardio') return [{ key: 'min', label: 'Minutos', min: 0.1, max: 1440 }, { key: 'km', label: 'Quilómetros', min: 0, max: 1000 }, { key: 'speed', label: 'Velocidade · km/h', min: 0, max: 100 }]
  if (mode === 'distance') return [{ key: 'w', label: 'Carga', min: 0, max: 2000 }, { key: 'm', label: 'Metros', min: 1, max: 100000 }]
  return [{ key: 'w', label: 'Carga', min: 0, max: 2000 }, { key: 'r', label: 'Repetições', integer: true, min: 1, max: 1000 }]
}
export function draftValues(entry, row) { return Object.fromEntries(fieldsFor(entry, row).map(f => [f.key, String(row[f.key] ?? 0).replace('.', ',')])) }
export function parseRow(entry, row, draft) {
  const patch = {}
  for (const field of fieldsFor(entry, row)) { const value = decimal(draft[field.key], field); if (value == null) return null; patch[field.key] = value }
  return patch
}
export function createSession(S, routine, now = Date.now(), sessionId = id()) {
  return { id: id(), d: day(new Date(now)), start: now, tz: deviceZone(), name: routine?.name || 'Treino livre', routineIds: routine ? [routine.id] : [], routineId: routine?.id || null, entries: routine ? buildSessionEntries(S, routine).map(e => ({ ...e, rid: routine.id })) : [], note: routine?.note || '', gymappWatchSessionId: sessionId }
}
export function sessionExercise(S, exerciseId) {
  const config = pickedExerciseConfig(exerciseId, undefined, S)
  return { id: exerciseId, ...buildSessionEntry(S, exerciseId, config, null, null) }
}
export function completeSession(S, now = Date.now()) {
  const active = S.active
  if (!active || completedCount(active) === 0) throw new Error('Conclui pelo menos uma série antes de guardar o treino.')
  if (protectedSession(active)) throw new Error('Este treino contém séries avançadas. Os dados ficam preservados; a edição desta modalidade ainda não está disponível nesta interface.')
  const { prs, e1prs } = sessionPrs(S, active.entries, { formula: S.oneRMFormula })
  const result = buildCompletedWorkout(active, { end: now, prs, tz: deviceZone() })
  const biometrics = watchFor(active, { current: active.gymappBiometrics })
  return { ...result, vol: workoutVolume(result), gymappE1Prs: e1prs, ...(active.gymappWatchSessionId ? { gymappWatchSessionId: active.gymappWatchSessionId } : {}), ...(biometrics ? { gymappBiometrics: clone(biometrics) } : {}) }
}
export function weekStats(S, now = new Date()) {
  const start = new Date(now.getFullYear(), now.getMonth(), now.getDate()); start.setDate(start.getDate() - ((start.getDay() + 6) % 7))
  const end = new Date(start); end.setDate(end.getDate() + 7)
  const workouts = (S.workouts || []).filter(w => { const at = new Date(w.start || `${w.d}T12:00:00`); return at >= start && at < end })
  return { workouts, count: workouts.length, volume: workouts.reduce((n, w) => n + sessionVolume(w, S), 0), sets: workouts.reduce((n, w) => n + completedCount(w), 0) }
}
export function previousSets(S, exerciseId) {
  return (S.workouts || []).slice().sort((a, b) => (b.start || 0) - (a.start || 0)).flatMap(w => (w.entries || []).filter(e => e.id === exerciseId).map(e => ({ workout: w, entry: e })))
}
export function maxRecords(S, exerciseId) {
  const rows = previousSets(S, exerciseId).flatMap(x => x.entry.sets || []).filter(s => s.done && !s.warmup && s.phase !== 'warmup' && !protectedRow(s))
  const reps = rows.filter(s => s.r > 0)
  return { weight: Math.max(0, ...reps.map(s => Number(s.w) || 0)), reps: Math.max(0, ...reps.map(s => Number(s.r) || 0)), oneRM: Math.max(0, ...reps.filter(s => s.w > 0 && s.r <= 12).map(s => s.r === 1 ? s.w : s.w * (1 + s.r / 30))), volume: Math.max(0, ...reps.map(s => (Number(s.w) || 0) * s.r)) }
}
export function watchFor(workout, state) {
  const current = state?.current
  if (!workout?.id || !workout.gymappWatchSessionId || current?.workoutID !== workout.id || current?.sessionID !== workout.gymappWatchSessionId) return null
  return Object.fromEntries(['sessionID', 'workoutID', 'state', 'bpm', 'averageBpm', 'maxBpm', 'activeEnergyKcal', 'measuredAt', 'startedAt', 'elapsedSeconds', 'completedSets'].filter(key => current[key] != null).map(key => [key, current[key]]))
}
export function workoutDuration(w) { return w.end ? Math.max(0, w.end - (w.start || w.end)) : elapsedMs(w) }
