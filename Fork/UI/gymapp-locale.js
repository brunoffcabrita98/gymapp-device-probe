// AGPL-3.0-or-later. Text comes from the pinned openGym catalogue, not from its media.
// Staged in frontend/src/lib by Fork/scripts/build-fork.mjs.
import PORTUGUESE_NAMES from '../exercise-names/pt.js'
import BRAZILIAN_STEPS from '../instr/pt-BR.js'
import BRAZILIAN_DESCRIPTIONS from '../exercise-desc/pt-BR.js'
import { getLang, exerciseNameFor } from '../lib/i18n-core.ts'
import { shownNameOf } from '../lib/exercise-aliases.js'
import { EXALIAS } from '../lib/exercises-data.js'

export const INSTRUCTIONS_PENDING = 'Consulta a demonstração. As instruções escritas deste exercício ainda estão em revisão.'

const MUSCLES = {
  abdominals: 'Abdominais', adductors: 'Adutores', 'ankle stabilizers': 'Estabilizadores dos tornozelos',
  ankles: 'Tornozelos', back: 'Costas', biceps: 'Bíceps', brachialis: 'Braquial', calves: 'Gémeos',
  cardio: 'Cardio', chest: 'Peito', core: 'Zona central', feet: 'Pés', forearms: 'Antebraços',
  'front delts': 'Deltoides anteriores', 'full body': 'Corpo inteiro', glutes: 'Glúteos',
  'grip muscles': 'Músculos da preensão', groin: 'Virilhas', hamstrings: 'Isquiotibiais', hands: 'Mãos',
  'hip flexors': 'Flexores da anca', 'inner thighs': 'Parte interna das coxas',
  'latissimus dorsi': 'Grande dorsal', lats: 'Grande dorsal', 'lower abs': 'Abdominais inferiores',
  'lower arms': 'Antebraços', 'lower back': 'Zona lombar', 'lower legs': 'Pernas', neck: 'Pescoço',
  obliques: 'Oblíquos', quadriceps: 'Quadríceps', 'rear delts': 'Deltoides posteriores',
  rhomboids: 'Romboides', 'rotator cuff': 'Coifa dos rotadores', shins: 'Parte anterior das pernas',
  shoulders: 'Ombros', 'side delts': 'Deltoides laterais', soleus: 'Sóleo',
  sternocleidomastoid: 'Esternocleidomastóideo', trapezius: 'Trapézio', traps: 'Trapézio', triceps: 'Tríceps',
  'upper arms': 'Braços', 'upper back': 'Parte superior das costas', 'upper chest': 'Parte superior do peito',
  'upper legs': 'Coxas', waist: 'Cintura', 'wrist extensors': 'Extensores dos pulsos',
  'wrist flexors': 'Flexores dos pulsos', wrists: 'Pulsos',
  // The catalogue's muscle-map overlays also use these anatomical spellings.
  'anterior deltoid': 'Deltoides anteriores', 'lateral deltoid': 'Deltoides laterais',
  'posterior deltoid': 'Deltoides posteriores', 'rear deltoids': 'Deltoides posteriores',
  'front deltoids': 'Deltoides anteriores', 'side deltoids': 'Deltoides laterais',
  'hip abductors': 'Abdutores da anca', abductors: 'Abdutores', 'erector spinae': 'Eretores da coluna',
  abs: 'Abdominais', 'cardiovascular system': 'Sistema cardiovascular', forearm: 'Antebraços',
  'front-delts': 'Deltoides anteriores', gluteal: 'Glúteos', hamstring: 'Isquiotibiais',
  'hip-flexors': 'Flexores da anca', 'levator scapulae': 'Elevador da omoplata', 'lower-back': 'Zona lombar',
  pectorals: 'Peitorais', quads: 'Quadríceps', 'rear-delts': 'Deltoides posteriores',
  serratus: 'Serrátil', 'serratus anterior': 'Serrátil anterior', 'side-delts': 'Deltoides laterais',
  spine: 'Coluna vertebral', 'upper-back': 'Parte superior das costas',
}

const EQUIPMENT = {
  assisted: 'Máquina assistida', band: 'Banda elástica', barbell: 'Barra', 'body weight': 'Peso do corpo',
  'bosu ball': 'Bosu', cable: 'Polia', dumbbell: 'Halteres', 'elliptical machine': 'Elíptica',
  'ez barbell': 'Barra EZ', hammer: 'Martelo', kettlebell: 'Kettlebell', landmine: 'Landmine',
  'leverage machine': 'Máquina', macebell: 'Maça de treino', 'massage ball': 'Bola de massagem',
  'medicine ball': 'Bola medicinal', 'olympic barbell': 'Barra olímpica', 'resistance band': 'Banda elástica',
  roller: 'Rolo', rope: 'Corda', sandbag: 'Saco de areia', 'skierg machine': 'Ergómetro de esqui',
  'sled machine': 'Máquina de trenó', 'smith machine': 'Máquina Smith', 'stability ball': 'Bola de pilates',
  'stationary bike': 'Bicicleta estática', 'stepmill machine': 'Máquina de escadas',
  'suspension trainer': 'Suspensão', tire: 'Pneu', 'trap bar': 'Barra hexagonal',
  'upper body ergometer': 'Ergómetro de braços', 'weight plate': 'Disco', weighted: 'Carga adicional',
  'wheel roller': 'Roda abdominal',
}

const keyOf = value => String(value ?? '').trim().toLocaleLowerCase('pt-PT')
export const muscleLabel = key => MUSCLES[keyOf(key)] || 'Outro grupo muscular'
export const equipmentLabel = key => EQUIPMENT[keyOf(key)] || 'Outro equipamento'
const sentenceCase = value => value ? value[0].toLocaleUpperCase('pt-PT') + value.slice(1) : ''
const isCustom = ex => !!ex && (ex.custom === true || !/^\d{4,5}$/.test(String(ex.id ?? '')))
const ownSteps = ex => Array.isArray(ex?.st) ? ex.st.filter(s => typeof s === 'string' && s.trim()) : []
const asExercise = ex => typeof ex === 'string' ? { id: ex } : ex
const catalogueID = id => {
  const seen = new Set()
  while (EXALIAS[id] && !seen.has(id)) { seen.add(id); id = EXALIAS[id] }
  return id
}

// Conservative regional vocabulary, applied only to the existing Portuguese catalogue text.
// No English instructions are machine-translated and no exercise technique is generated here.
const TERMS = [
  ['das panturrilhas', 'dos gémeos'], ['da panturrilha', 'dos gémeos'],
  ['nas panturrilhas', 'nos gémeos'], ['na panturrilha', 'nos gémeos'],
  ['as panturrilhas', 'os gémeos'], ['a panturrilha', 'os gémeos'],
  ['panturrilhas', 'gémeos'], ['panturrilha', 'gémeos'],
  ['dos quadris', 'das ancas'], ['do quadril', 'da anca'], ['nos quadris', 'nas ancas'],
  ['no quadril', 'na anca'], ['aos quadris', 'às ancas'], ['ao quadril', 'à anca'],
  ['os quadris', 'as ancas'], ['o quadril', 'a anca'], ['quadris', 'ancas'], ['quadril', 'anca'],
  ['pegadas', 'pegas'], ['pegada', 'pega'], ['colchonetes', 'tapetes'], ['colchonete', 'tapete'],
  ['halter', 'haltere'], ['abdômen', 'abdómen'], ['glúteo máximo', 'grande glúteo'],
  ['ao redor', 'à volta'], ['em pé', 'de pé'], ['em uma', 'numa'], ['em um', 'num'],
  ['na largura dos ombros', 'à largura dos ombros'], ['na largura da anca', 'à largura da anca'],
  ['de você', 'de si'], ['para você', 'para si'], ['você deve', 'deve'],
]
const escape = value => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
const replaceTerm = (text, from, to) => text.replace(
  new RegExp('(^|[^\\p{L}\\p{N}_])(' + escape(from).replaceAll(' ', '\\s+') + ')(?=$|[^\\p{L}\\p{N}_])', 'giu'),
  (_, prefix, found) => prefix + (found[0] === found[0].toLocaleUpperCase('pt-PT') ? sentenceCase(to) : to)
)

export function adaptPortugueseText(text) {
  let value = String(text ?? '')
  for (const [from, to] of TERMS) value = replaceTerm(value, from, to)
  // Agreement changes solely where the regional substitution changed the noun's gender.
  for (const [masculine, feminine] of [['alinhado', 'alinhada'], ['apoiado', 'apoiada'], ['elevado', 'elevada'],
    ['estendido', 'estendida'], ['flexionado', 'flexionada'], ['neutro', 'neutra'], ['baixo', 'baixa']]) {
    value = replaceTerm(value, 'anca ' + masculine, 'anca ' + feminine)
    value = replaceTerm(value, 'ancas ' + masculine + 's', 'ancas ' + feminine + 's')
  }
  return value
}

export function nameFor(ex) {
  ex = asExercise(ex)
  if (!ex) return 'Exercício não identificado'
  const alias = shownNameOf(ex)
  if (alias) return alias // A chosen personal name is never translated or re-cased.
  if (isCustom(ex)) return String(ex.n || ex.name || 'Exercício personalizado')
  const id = catalogueID(ex.id)
  const translated = PORTUGUESE_NAMES[id]
  if (!translated) return 'Exercício em revisão'
  const upstream = getLang() === 'pt' && typeof ex.n === 'string' ? exerciseNameFor({ ...ex, id }) : translated
  // Loading the original lazy pack must never briefly expose its canonical English fallback.
  return sentenceCase(upstream.toLocaleLowerCase('pt-PT') === translated.toLocaleLowerCase('pt-PT') ? upstream : translated)
}

export function instructionsFor(ex) {
  ex = asExercise(ex)
  if (isCustom(ex)) return ownSteps(ex).length ? [...ownSteps(ex)] : [INSTRUCTIONS_PENDING]
  const id = catalogueID(ex?.id)
  const steps = BRAZILIAN_STEPS[id]
  if (Array.isArray(steps) && steps.length) return steps.map(adaptPortugueseText)
  const description = BRAZILIAN_DESCRIPTIONS[id]
  return typeof description === 'string' && description.trim() ? [adaptPortugueseText(description)] : [INSTRUCTIONS_PENDING]
}

export function catalogueCoverage(exercises = Object.keys(PORTUGUESE_NAMES).map(id => ({ id }))) {
  let names = 0, instructions = 0, descriptionsOnly = 0
  for (const ex of exercises) {
    if (PORTUGUESE_NAMES[ex.id]) names++
    if (BRAZILIAN_STEPS[ex.id]?.length) instructions++
    else if (BRAZILIAN_DESCRIPTIONS[ex.id]?.trim()) descriptionsOnly++
  }
  return { locale: 'pt-PT', total: exercises.length, names, instructions, descriptionsOnly,
    awaitingInstructions: exercises.length - instructions - descriptionsOnly }
}

let localisation
export async function localiseCatalogue() {
  if (!localisation) localisation = import('../lib/i18n.js').then(async ({ setLang }) => {
    // The upstream media/accessibility components use the same locale and no English suffix.
    await setLang('pt', false, false)
    if (typeof document !== 'undefined') document.documentElement.lang = 'pt-PT'
    return catalogueCoverage()
  }).catch(error => { localisation = undefined; throw error })
  return localisation
}
