// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from 'vitest'
import { EXDB, EXALIAS } from '../lib/exercises-data.js'
import { registerExerciseAliases } from '../lib/exercise-aliases.js'
import { adaptPortugueseText, catalogueCoverage, equipmentLabel, INSTRUCTIONS_PENDING,
  instructionsFor, localiseCatalogue, muscleLabel, nameFor } from './gymapp-locale.js'
import { getLang, dateLocale } from '../lib/i18n-core.ts'

afterEach(() => registerExerciseAliases({}, {}))

describe('catálogo GymApp em português de Portugal', () => {
  it('cobre todos os nomes do catálogo sem acrescentar o nome inglês', () => {
    expect(catalogueCoverage(EXDB)).toEqual({ locale: 'pt-PT', total: 5632, names: 5632,
      instructions: 1324, descriptionsOnly: 0, awaitingInstructions: 4308 })
    expect(nameFor(EXDB.find(ex => ex.id === '0025'))).toBe('Supino com barra')
    expect(nameFor(EXDB.find(ex => ex.id === '0294'))).toBe('Curl de bíceps com halteres')
    expect(EXDB.every(ex => nameFor(ex) !== 'Exercício em revisão')).toBe(true)
    expect(nameFor('0025')).toBe('Supino com barra')
    for (const [alias, canonical] of Object.entries(EXALIAS)) {
      expect(nameFor(alias)).toBe(nameFor(canonical))
      expect(instructionsFor(alias)).toEqual(instructionsFor(canonical))
    }
  })

  it('adapta apenas o texto português existente e sinaliza passos ainda não traduzidos', () => {
    expect(instructionsFor(EXDB.find(ex => ex.id === '0025'))[0]).toContain('num banco')
    expect(instructionsFor(EXDB.find(ex => ex.id === '0294'))[0]).toContain('de pé')
    expect(instructionsFor(EXDB.find(ex => ex.id === '5965'))).toEqual([INSTRUCTIONS_PENDING])
    expect(instructionsFor({ id: '5965', st: ['Stand straight and jump.'] })).toEqual([INSTRUCTIONS_PENDING])
  })

  it('mantém inalterados nomes, notas e passos escritos pelo utilizador', () => {
    const custom = { id: 'gymapp-legacy:meu-exercicio', custom: true, n: 'DB press pessoal', st: ['A minha indicação.'] }
    expect(nameFor(custom)).toBe('DB press pessoal')
    expect(instructionsFor(custom)).toEqual(['A minha indicação.'])
    const ex = EXDB.find(item => item.id === '0025')
    registerExerciseAliases({ '0025': ['Peito banco A'] }, { '0025': 'Peito banco A' })
    expect(nameFor(ex)).toBe('Peito banco A')
  })

  it('localiza músculos e equipamentos sem deixar chaves inglesas desconhecidas na interface', () => {
    for (const ex of EXDB) {
      for (const key of [ex.mg, ex.bp, ex.tg, ...(ex.sm || [])].filter(Boolean)) {
        expect(muscleLabel(key)).not.toBe('Outro grupo muscular')
      }
      expect(equipmentLabel(ex.eq)).not.toBe('Outro equipamento')
    }
    expect(muscleLabel('hamstrings')).toBe('Isquiotibiais')
    expect(equipmentLabel('stationary bike')).toBe('Bicicleta estática')
    expect(muscleLabel('unknown muscle')).toBe('Outro grupo muscular')
    expect(equipmentLabel('unknown equipment')).toBe('Outro equipamento')
  })

  it('preserva números e a sequência técnica ao adaptar o vocabulário regional', () => {
    expect(adaptPortugueseText('Fique em pé com uma pegada firme e o quadril alinhado durante 12 repetições.'))
      .toBe('Fique de pé com uma pega firme e a anca alinhada durante 12 repetições.')
    expect(adaptPortugueseText('Contraia as panturrilhas num colchonete.'))
      .toBe('Contraia os gémeos num tapete.')
  })

  it('ativa Portugal nos componentes originais e mantém leitores por ID sem inglês nem exceções', async () => {
    expect(await localiseCatalogue()).toEqual(catalogueCoverage(EXDB))
    expect(getLang()).toBe('pt')
    expect(dateLocale()).toBe('pt-PT')
    expect(document.documentElement.lang).toBe('pt-PT')
    expect(nameFor('0025')).toBe('Supino com barra')
    expect(nameFor({ id: '0025', n: 'barbell bench press' })).toBe('Supino com barra')
    for (const [alias, canonical] of Object.entries(EXALIAS)) expect(nameFor(alias)).toBe(nameFor(canonical))
  })
})
