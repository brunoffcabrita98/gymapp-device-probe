import { Capacitor, registerPlugin } from '@capacitor/core'

const bridge = registerPlugin('GymAppBridge')
const PROFILE_KEY = 'gymapp.web-profile.v1'
const uuid = value => typeof value === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value)
const finite = value => typeof value === 'number' && Number.isFinite(value)
const optionalMetric = value => finite(value) && value >= 0 ? value : null
const emptyProfile = () => ({ schemaVersion: 1, profile: { heightCM: 0, goalWeightKG: 0, calorieGoal: 0 }, measurements: [], foods: [] })

export function validateProfile(value) {
  if (!value || typeof value !== 'object' || !value.profile || !Array.isArray(value.measurements) || !Array.isArray(value.foods)) throw new Error('Os dados do perfil não são válidos.')
  const { heightCM, goalWeightKG, calorieGoal } = value.profile
  if (![heightCM, goalWeightKG, calorieGoal].every(finite) ||
      (heightCM !== 0 && (heightCM < 50 || heightCM > 260)) ||
      (goalWeightKG !== 0 && (goalWeightKG < 20 || goalWeightKG > 500)) ||
      !Number.isInteger(calorieGoal) || calorieGoal < 0 || calorieGoal > 20000) throw new Error('Revê os objetivos do perfil.')
  const identity = (record, ids) => {
    if (!record || !uuid(record.id) || ids.has(record.id) || !finite(record.date)) throw new Error('Existe um registo inválido ou repetido.')
    ids.add(record.id)
  }
  const measurementIds = new Set(), foodIds = new Set()
  const measurements = value.measurements.map(record => {
    identity(record, measurementIds)
    if (!finite(record.weight) || record.weight < 20 || record.weight > 500 ||
        (record.waist != null && (!finite(record.waist) || record.waist < 20 || record.waist > 400))) throw new Error('Revê o peso e a cintura da medição.')
    return { id: record.id, date: record.date, weight: record.weight, ...(record.waist != null ? { waist: record.waist } : {}) }
  })
  const foods = value.foods.map(record => {
    identity(record, foodIds)
    if (typeof record.name !== 'string' || !record.name.trim() || record.name.length > 200 ||
        !Number.isInteger(record.calories) || record.calories < 0 || record.calories > 20000) throw new Error('Revê o nome e as calorias do alimento.')
    return { id: record.id, date: record.date, name: record.name, calories: record.calories }
  })
  return { schemaVersion: 1, profile: { heightCM, goalWeightKG, calorieGoal }, measurements, foods }
}

export async function readProfile() {
  if (Capacitor.isNativePlatform()) return validateProfile(await bridge.readProfile())
  const saved = localStorage.getItem(PROFILE_KEY)
  if (saved == null) return emptyProfile()
  try { return validateProfile(JSON.parse(saved)) }
  catch { throw new Error('Não foi possível ler o perfil local. Os dados existentes foram preservados.') }
}

export async function saveProfile(value) {
  const checked = validateProfile(value)
  if (Capacitor.isNativePlatform()) return validateProfile(await bridge.saveProfile(checked))
  localStorage.setItem(PROFILE_KEY, JSON.stringify(checked))
  return checked
}

export function normaliseWatchState(raw, now = Date.now()) {
  const available = raw?.available === true
  const current = raw?.current
  let reading = null
  if (current && uuid(current.sessionID) && ['starting', 'running', 'paused', 'ended', 'failed'].includes(current.state)) {
    const measuredAt = finite(current.measuredAt) ? current.measuredAt : null
    const sampleAgeSeconds = measuredAt == null ? null : Math.max(0, (now - measuredAt) / 1000)
    const bpm = finite(current.bpm) && current.bpm > 0 && current.bpm <= 300 && measuredAt != null && measuredAt <= now + 30000 ? current.bpm : null
    reading = {
      sessionID: current.sessionID,
      workoutID: typeof current.workoutID === 'string' ? current.workoutID : null,
      state: current.state,
      bpm,
      averageBpm: finite(current.averageBpm) && current.averageBpm > 0 && current.averageBpm <= 300 ? current.averageBpm : null,
      maxBpm: finite(current.maxBpm) && current.maxBpm > 0 && current.maxBpm <= 300 ? current.maxBpm : null,
      activeEnergyKcal: optionalMetric(current.activeEnergyKcal),
      measuredAt, sampleAgeSeconds,
      stale: bpm == null || sampleAgeSeconds > 60,
      startedAt: finite(current.startedAt) ? current.startedAt : null,
      elapsedSeconds: optionalMetric(current.elapsedSeconds),
      completedSets: Number.isInteger(current.completedSets) && current.completedSets >= 0 ? current.completedSets : 0,
    }
  }
  return { available, activated: available ? raw.activated === true : null,
    paired: available ? raw.paired === true : null, installed: available ? raw.installed === true : null,
    reachable: available ? raw.reachable === true : null, current: reading,
    notice: typeof raw?.notice === 'string' ? raw.notice : 'Sem informação do relógio.' }
}

export async function readWatchState() {
  if (!Capacitor.isNativePlatform()) return normaliseWatchState({ available: false, notice: 'Os dados do Apple Watch estão disponíveis na aplicação iPhone, com o relógio associado.' })
  try { return normaliseWatchState(await bridge.readWatchState()) }
  catch { return normaliseWatchState({ available: false, notice: 'A integração do relógio está indisponível nesta compilação.' }) }
}

export async function sendWatchCommand(command) {
  if (!command || !['start', 'pause', 'resume', 'finish', 'discard', 'associate'].includes(command.action) ||
      typeof command.workoutID !== 'string' || !command.workoutID || command.workoutID.length > 120 || !uuid(command.sessionID)) throw new Error('O comando não identifica uma sessão de treino válida.')
  if (!Capacitor.isNativePlatform()) return { queued: false, message: 'O controlo do Apple Watch exige a aplicação iPhone.', sessionID: command.sessionID }
  return bridge.sendWatchCommand({ action: command.action, workoutID: command.workoutID, sessionID: command.sessionID })
}
