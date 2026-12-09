import { describe, expect, it } from 'vitest'
import { achievementInfo, freshUnlocks, TOAST_MS, toastDrop, unlockedIds } from './achievementToast.js'

describe('pop-up de conquista', () => {
  it('só as novas; a primeira olhada e a conta carregando (muitas de uma vez) não contam', () => {
    expect(freshUnlocks(null, ['first'])).toEqual([])
    expect(freshUnlocks(['first'], ['first', 'streak'])).toEqual(['streak'])
    expect(freshUnlocks([], ['a', 'b', 'c', 'd'])).toEqual([])
  })

  it('as do jogo e as do Pokelike', () => {
    const ids = unlockedIds({ stats: { correct: 1 }, favorites: [], teams: [], league: {} })
    expect(ids).toContain('first')
    expect(achievementInfo('first')).toEqual({ icon: '🎯', title: 'Primeiro acerto' })
    expect(achievementInfo('nada')).toBe(null)
  })

  it('desce em 4 degraus, fica e sobe', () => {
    expect([0, 80, 160, 240].map(toastDrop)).toEqual([0.25, 0.5, 0.75, 1])
    expect(toastDrop(1500)).toBe(1)
    expect(toastDrop(TOAST_MS - 320)).toBe(0.75)
    expect(toastDrop(TOAST_MS - 1)).toBe(0)
    expect(toastDrop(TOAST_MS)).toBe(0)
  })
})
