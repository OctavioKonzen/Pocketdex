import { describe, expect, it } from 'vitest'
import { CONFETTI_MS, confettiPieces } from './confetti'

describe('confettiPieces', () => {
  it('cai dentro da tela e some no fim (igual ao app)', () => {
    const mid = confettiPieces(1500, 480, 270)
    expect(mid.length).toBeGreaterThan(5)
    for (const [, y, , , , a] of mid) {
      expect(y).toBeLessThanOrEqual(270)
      expect(a).toBe(1)
    }
    expect(confettiPieces(CONFETTI_MS, 480, 270).every((p) => p[5] === 0)).toBe(true)
  })
  it('é sempre o mesmo para o mesmo tempo (igual ao app)', () => {
    expect(confettiPieces(2000, 480, 270)[0]).toEqual(confettiPieces(2000, 480, 270)[0])
    expect(confettiPieces(1500, 480, 270).length).toBe(46)
    expect(confettiPieces(1500, 480, 270)[0]).toEqual([81, 44, 2, 5, '#ef4444', 1])
  })
})
