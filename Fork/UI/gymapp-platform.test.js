// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from 'vitest'
const native = vi.hoisted(() => ({ active: false, readProfile: vi.fn(), saveProfile: vi.fn(), readWatchState: vi.fn(), sendWatchCommand: vi.fn() }))
vi.mock('@capacitor/core', () => ({ Capacitor: { isNativePlatform: () => native.active }, registerPlugin: () => native }))
import { normaliseWatchState, readProfile, saveProfile, readWatchState, sendWatchCommand } from './gymapp-platform.js'
const sid = 'f7f00000-0000-4000-8000-000000000001'
const profile = () => ({ profile: { heightCM: 180, goalWeightKG: 82, calorieGoal: 2500 }, measurements: [{ id: sid, date: 1735689600000, weight: 68, waist: 80 }], foods: [] })
beforeEach(() => { native.active = false; vi.clearAllMocks(); localStorage.clear() })
describe('perfil unificado', () => {
  it('guarda e reabre medições e objetivos no navegador', async () => {
    await saveProfile(profile())
    expect(await readProfile()).toMatchObject(profile())
  })
  it('recusa importação inválida sem substituir os dados atuais', async () => {
    await saveProfile(profile())
    const food = { id: sid, date: Date.now(), name: 'Almoço', calories: 500 }
    await expect(saveProfile({ ...profile(), foods: [food, { ...food }] })).rejects.toThrow('repetido')
    expect(await readProfile()).toMatchObject(profile())
  })
  it('um erro nativo não cria um segundo perfil silencioso no navegador', async () => {
    native.active = true; native.readProfile.mockRejectedValue(new Error('Leitura indisponível'))
    await expect(readProfile()).rejects.toThrow('Leitura indisponível')
    expect(localStorage.length).toBe(0)
  })
  it('preserva um ficheiro local ilegível', async () => {
    localStorage.setItem('gymapp.web-profile.v1', '{incompleto')
    await expect(readProfile()).rejects.toThrow('preservados')
    expect(localStorage.getItem('gymapp.web-profile.v1')).toBe('{incompleto')
  })
})
describe('biometria real', () => {
  it('não fabrica leituras nem estados de emparelhamento sem ponte nativa', async () => {
    const state = await readWatchState()
    expect(state.current).toBeNull(); expect(state.available).toBe(false); expect(state.paired).toBeNull()
  })
  it('mantém a hora de uma amostra antiga e identifica-a como desatualizada', () => {
    const state = normaliseWatchState({ available: true, current: { sessionID: sid, workoutID: 'treino-1', state: 'running', bpm: 105, measuredAt: 100000 } }, 180000)
    expect(state.current).toMatchObject({ bpm: 105, stale: true, sampleAgeSeconds: 80, workoutID: 'treino-1' })
  })
  it('não apresenta energia ou pulso inválidos como medições', () => {
    const state = normaliseWatchState({ available: true, current: { sessionID: sid, state: 'running', bpm: 110, measuredAt: 300000, activeEnergyKcal: -5 } }, 100000)
    expect(state.current.bpm).toBeNull(); expect(state.current.activeEnergyKcal).toBeNull()
  })
  it('recusa comandos sem identificação de sessão', async () => {
    await expect(sendWatchCommand({ action: 'start', workoutID: 'treino-1' })).rejects.toThrow('sessão')
    expect(native.sendWatchCommand).not.toHaveBeenCalled()
  })
})
