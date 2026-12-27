import { describe, expect, it } from 'vitest'
import { sessionPrs, isWeightPr } from './finish-workout.ts'
import { is1RMRecord } from './onerm.ts'
import { recordBaseline, entryRecords, savedEntryRecords } from './set-records.js'
import { rebuildPrHistory } from './workout-date.ts'

const id = '0025'
const entry = (w, r, done = true) => ({ id, sets: [{ w, r, done }] })
const workout = (key, start, e) => ({ id: key, d: '2026-01-01', start, end: start + 600000, entries: [e], prs: [] })
const state = workouts => ({ workouts, bodyweight: [], exWeights: {} })

describe('GymApp prior-session record rule in the primary OpenGym frontend', () => {
  it('does not celebrate first load, estimate or live set trophies', () => {
    const S = state([])
    const first = entry(60, 8)
    expect(isWeightPr(S, id, 60)).toBe(false)
    expect(is1RMRecord(S, id, first)).toBeNull()
    expect(sessionPrs(S, [first])).toEqual({ prs: [], e1prs: [] })
    expect(entryRecords(first, recordBaseline(S, id))).toEqual([[]])
  })
  it('celebrates a later improvement and stays quiet on ties', () => {
    const first = workout('first', 1000000, entry(60, 8))
    const S = state([first])
    expect(sessionPrs(S, [entry(65, 10)]).prs).toEqual([id])
    expect(is1RMRecord(S, id, entry(65, 10))).not.toBeNull()
    const second = workout('second', 2000000, entry(65, 10))
    expect(sessionPrs(state([first, second]), [entry(65, 10)])).toEqual({ prs: [], e1prs: [] })
  })
  it('does not use planned unfinished sets as a previous result', () => {
    const S = state([workout('planned', 1000000, entry(200, 8, false))])
    expect(sessionPrs(S, [entry(60, 8)])).toEqual({ prs: [], e1prs: [] })
  })
  it('keeps first saved session trophy-free and does not award it on a date rebuild', () => {
    const first = workout('first', 1000000, entry(60, 8))
    const second = workout('second', 2000000, entry(65, 10))
    expect(savedEntryRecords(state([first, second]), first, first.entries[0])).toEqual([[]])
    const rebuilt = rebuildPrHistory([first, second], [id], first)
    expect(rebuilt[0].prs).toEqual([])
  })
})
