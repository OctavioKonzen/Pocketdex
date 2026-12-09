import { describe, expect, it } from 'vitest'
import { footSteps, placeSign } from './mapFx'

describe('placeSign', () => {
  it('mostra a placa só ao chegar', () => {
    expect(placeSign({ pos: 0, route: 'Route 1' })).toBe('Route 1')
    expect(placeSign({ pos: 3, route: 'Route 1' })).toBeNull()
    expect(placeSign({ town: true, pos: 10, to: 'Pewter City' })).toBe('Pewter City')
    expect(placeSign({ town: true, pos: 12, to: 'Pewter City' })).toBeNull()
    expect(placeSign({ inside: 'Mt. Moon', pos: 4, dungeonPos: 0 })).toBe('Mt. Moon')
    expect(placeSign({ inside: 'Mt. Moon', pos: 0, dungeonPos: 2, route: 'Route 3' })).toBeNull()
  })
})

describe('footSteps', () => {
  it('acende as andadas e pisca a de agora', () => {
    expect(footSteps(4, 2)).toEqual(['done', 'done', 'now', 'todo'])
    expect(footSteps(3, 9)).toEqual(['done', 'done', 'now'])
    expect(footSteps(3, -1)).toEqual(['now', 'todo', 'todo'])
  })
})
