import test from 'node:test'
import assert from 'node:assert/strict'
import { convertLegacyState } from '../Web/gymapp-migration.js'

const source = () => ({ schemaVersion: 1,
  plans: [{ id: 'plan-one', name: 'Superior', note: 'Plano pessoal', exerciseIDs: ['bench-press'] }],
  sessions: [{ id: 'session-one', name: 'Superior', startedAt: 800000000, endedAt: 800001800,
    pausedSeconds: 120, note: 'Sessão', exercises: [{ id: 'entry-one', exerciseID: 'bench-press', note: 'Banco 2',
      sets: [{ id: 'set-one', weight: 60, reps: 8, completed: true }, { id: 'set-two', weight: 50, reps: 10, completed: false }] }] }],
  activeWorkout: null, exerciseNotes: { 'bench-press': 'Pés apoiados' },
  foods: [{ name: 'Almoço', calories: 650 }], profile: { calorieGoal: 2200 }
})

test('preserves the source and converts dates, plans, notes and completed-set volume without assigning media', () => {
  const legacy = source()
  const bytes = JSON.stringify(legacy)
  const converted = convertLegacyState(legacy, [{ id: 'bench-press', name: 'Supino com barra', equipment: 'Barra', instructions: ['Controla a carga.'] }], 123)
  assert.equal(JSON.stringify(legacy), bytes)
  assert.equal(converted.routines[0].ex[0].id, '0025')
  assert.equal(converted.routines[0].ex[0].gymappLegacyID, 'bench-press')
  assert.equal(converted.routines[0].note, 'Plano pessoal')
  assert.equal(converted.customEx.length, 0)
  assert.equal(converted.gymappLegacyMigration.originalExerciseNotes['bench-press'], 'Pés apoiados')
  assert.equal(converted.exNotes['0025'], 'Pés apoiados')
  assert.equal(converted.workouts[0].vol, 480)
  assert.equal(converted.workouts[0].entries[0].note, 'Banco 2')
  assert.equal(converted.workouts[0].end - converted.workouts[0].start, 1680000)
  assert.equal(converted.workouts[0].gymappLegacyStartedAt, Date.UTC(2001, 0, 1) + 800000000000)
  assert.equal(converted.gymappLegacyMigration.originalPreserved, true)
})

test('ambiguous legacy exercises stay custom with original notes and no borrowed media', () => {
  const legacy = source()
  legacy.plans[0].exerciseIDs.push('leg-press')
  legacy.exerciseNotes['leg-press'] = 'Banco 3'
  const converted = convertLegacyState(legacy, [{ id: 'leg-press', name: 'Prensa de pernas', equipment: 'Máquina', instructions: ['Ajusta o banco.'] }])
  assert.equal(converted.routines[0].ex[1].id, 'gymapp-legacy:leg-press')
  assert.equal(converted.customEx[0].n, 'Prensa de pernas')
  assert.equal(converted.customEx[0].desc, 'Banco 3')
  assert.equal(converted.customEx[0].gif, undefined)
  assert.equal(converted.customEx[0].mediaFrom, undefined)
})

test('an active paused workout preserves its elapsed time and original identifiers', () => {
  const legacy = source()
  legacy.activeWorkout = { ...legacy.sessions[0], id: 'active-one', endedAt: undefined, pausedAt: 800000600 }
  const converted = convertLegacyState(legacy, [], 123)
  assert.equal(converted.active.pausedAt - converted.active.start, 480000)
  assert.equal(converted.active.entries[0].sets[0].gymappLegacyID, 'set-one')
  assert.equal(converted.active.end, undefined)
})

test('rejects unknown schemas and invalid numeric values rather than creating partial history', () => {
  assert.throws(() => convertLegacyState({ ...source(), schemaVersion: 2 }))
  const invalid = source()
  invalid.sessions[0].exercises[0].sets[0].weight = NaN
  assert.throws(() => convertLegacyState(invalid))
})
