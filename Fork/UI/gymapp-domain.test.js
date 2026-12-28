// @vitest-environment happy-dom
import { describe, expect, it } from 'vitest'
import { createSession, sessionExercise, completeSession, decimal, draftValues, parseRow, protectedSession, weekStats, watchFor, buildBackup } from './gymapp-domain.js'
import { pauseWorkout } from './workout-pause.js'

const routine = { id: 'upper', name: 'Superior A', note: 'Banco e remada', prog: 'off', ex: [{ id: '0025', sets: 2, reps: 8, weight: 60, mode: 'reps' }] }
const state = () => ({ unit: 'kg', workouts: [], routines: [structuredClone(routine)], exWeights: {}, customEx: [] })
const watchId = '11111111-1111-4111-8111-111111111111'

describe('GymApp e o motor original de treino', () => {
  it('constrói as séries de um plano pelo motor sem modificar o plano', () => {
    const S = state(), previous = JSON.stringify(S)
    const active = createSession(S, routine, 1000000, watchId)
    expect(active.name).toBe('Superior A')
    expect(active.routineIds).toEqual(['upper'])
    expect(active.entries[0].rid).toBe('upper')
    expect(active.entries[0].sets.filter(s => !s.warmup && s.phase !== 'warmup')).toHaveLength(2)
    expect(active.entries[0].sets[0]).toMatchObject({ w: 60, r: 8, done: false })
    expect(JSON.stringify(S)).toBe(previous)
    expect(active.gymappWatchSessionId).toBe(watchId)
  })

  it('adiciona um exercício por buildSessionEntry com os valores originais adequados ao modo', () => {
    const entry = sessionExercise(state(), '0025')
    expect(entry.id).toBe('0025')
    expect(entry.sets).toHaveLength(3)
    expect(entry.target).toBeTruthy()
    expect(entry.sets.every(row => row.done === false)).toBe(true)
  })

  it('guarda só trabalho concluído e a primeira sessão não ganha recordes', () => {
    const S = state()
    S.active = createSession(S, routine, 1000000, watchId)
    S.active.entries[0].sets[0] = { w: 60, r: 8, done: true, at: 1010000 }
    const before = JSON.stringify(S.active)
    const result = completeSession(S, 1060000)
    expect(result.id).toBe(S.active.id)
    expect(result.vol).toBe(480)
    expect(result.prs).toEqual([])
    expect(result.gymappE1Prs).toEqual([])
    expect(result.entries[0].sets[1].done).toBe(false)
    expect(JSON.stringify(S.active)).toBe(before)
  })

  it('termina ainda em pausa sem acrescentar o tempo parado', () => {
    const S = state()
    S.active = createSession(S, routine, 1000000, watchId)
    S.active.entries[0].sets[0] = { w: 60, r: 8, done: true, at: 1010000 }
    pauseWorkout(S.active, 1020000)
    expect(completeSession(S, 1090000).end).toBe(1020000)
  })

  it('bloqueia a gravação de uma modalidade avançada em vez de a converter', () => {
    const S = state()
    S.active = { id: 'advanced', start: 1000000, entries: [{ id: '0025', target: {}, sets: [{ w: 60, r: 8, done: true, sides: { L: { w: 20, r: 4, done: true }, R: { w: 22, r: 4, done: true } } }] }] }
    const previous = JSON.stringify(S)
    expect(protectedSession(S.active)).toBe(true)
    expect(() => completeSession(S)).toThrow(/séries avançadas/)
    expect(JSON.stringify(S)).toBe(previous)
  })

  it('não permite concluir um treino vazio', () => {
    const S = state(); S.active = createSession(S, null)
    expect(() => completeSession(S)).toThrow(/pelo menos uma série/)
  })
})

describe('Campos de edição e formatos de série', () => {
  it('mantém o vazio como edição inválida, aceita zero de carga e vírgula decimal', () => {
    expect(decimal('')).toBeNull()
    expect(decimal('2')).toBe(2)
    expect(decimal('12,5')).toBe(12.5)
    expect(decimal('0')).toBe(0)
    expect(decimal('-2')).toBeNull()
    expect(decimal('Infinity')).toBeNull()
    expect(decimal('12,5', { integer: true })).toBeNull()
    const entry = { target: { mode: 'reps' } }, row = { w: 20, r: 10, done: false }
    expect(parseRow(entry, row, { w: '', r: '10' })).toBeNull()
    expect(parseRow(entry, row, { w: '12,5', r: '12' })).toEqual({ w: 12.5, r: 12 })
    expect(parseRow(entry, row, { w: '0', r: '' })).toBeNull()
    expect(row).toEqual({ w: 20, r: 10, done: false })
  })

  it('preserva campos de tempo, cardio e distância sem os converter em repetições', () => {
    const time = { target: { mode: 'time' } }, cardio = { target: { mode: 'cardio' } }, distance = { target: { mode: 'distance' } }
    expect(parseRow(time, { sec: 45, w: 0 }, { sec: '30', w: '0' })).toEqual({ sec: 30, w: 0 })
    expect(draftValues(cardio, { min: 20, speed: 5, km: 2 })).toEqual({ min: '20', speed: '5', km: '2' })
    expect(parseRow(distance, { w: 20, m: 30 }, { w: '25', m: '40' })).toEqual({ w: 25, m: 40 })
  })
})

describe('Associação e estatísticas', () => {
  it('exporta treino e perfil completos num JSON independente do estado em memória', () => {
    const training = state()
    training.active = createSession(training, routine, 1000000, watchId)
    training.active.gymappBiometrics = { workoutID: training.active.id, sessionID: watchId, bpm: 100 }
    const profile = { profile: { heightCM: 175, goalWeightKG: 75, calorieGoal: 2200 }, measurements: [{ id: 'm1', date: 1000000, weight: 72.5, waist: 81.5 }], foods: [{ id: 'f1', date: 1000000, name: 'Almoço', calories: 650 }] }
    const before = JSON.stringify({ training, profile })
    const backup = buildBackup(training, profile, Date.UTC(2026, 11, 26, 12))
    expect(backup.schemaVersion).toBe(1)
    expect(backup.exportedAt).toBe('2026-12-26T12:00:00.000Z')
    expect(JSON.parse(JSON.stringify(backup))).toEqual(backup)
    expect(backup.training).toEqual(training)
    expect(backup.profile).toEqual(profile)
    expect(JSON.stringify({ training, profile })).toBe(before)
    backup.training.routines[0].name = 'Outra cópia'
    backup.profile.foods[0].calories = 1
    expect(training.routines[0].name).toBe('Superior A')
    expect(profile.foods[0].calories).toBe(650)
  })

  it('não exporta uma cópia incompleta quando uma das fontes falhou', () => {
    expect(() => buildBackup(state(), null)).toThrow(/perfil/)
    expect(() => buildBackup(null, { profile: {}, measurements: [], foods: [] })).toThrow(/treino/)
  })

  it('só associa leituras com o mesmo treino e UUID de sessão', () => {
    const workout = { id: 'phone', gymappWatchSessionId: watchId }
    const current = { sessionID: watchId, workoutID: 'phone', state: 'running', bpm: 100, measuredAt: 123000 }
    expect(watchFor(workout, { current })).toEqual(current)
    expect(watchFor(workout, { current: { ...current, workoutID: 'other' } })).toBeNull()
    expect(watchFor(workout, { current: { ...current, sessionID: 'another' } })).toBeNull()
    expect(watchFor(workout, { current: null })).toBeNull()
  })

  it('não transporta biometria de outro treino para o histórico', () => {
    const S = state(); S.active = createSession(S, routine, 1000000, watchId)
    S.active.entries[0].sets[0] = { w: 60, r: 8, done: true }
    S.active.gymappBiometrics = { workoutID: 'other', sessionID: watchId, bpm: 100 }
    expect(completeSession(S, 1020000).gymappBiometrics).toBeUndefined()
    S.active.gymappBiometrics.workoutID = S.active.id
    expect(completeSession(S, 1020000).gymappBiometrics.bpm).toBe(100)
  })

  it('conta só os treinos da semana corrente, sem semanas anteriores ou futuras', () => {
    const S = state()
    const workout = d => ({ id: d, d, entries: [{ id: '0025', sets: [{ w: 60, r: 8, done: true }] }] })
    S.workouts = [workout('2026-12-20'), workout('2026-12-21'), workout('2026-12-27'), workout('2026-12-28')]
    expect(weekStats(S, new Date(2026, 11, 23))).toMatchObject({ count: 2, volume: 960, sets: 2 })
  })
})
