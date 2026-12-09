import { describe, expect, it } from 'vitest'
import { GROUND_WEATHER, groundHash, paintWeatherGround } from './weatherGround'

// O clima no chão da batalha: a mesma conta do app (paintWeatherGround em turn_battle_screen.dart).
const fakeCanvas = () => {
  const calls = []
  const g = new Proxy({}, { get: (o, k) => (k in o ? o[k] : (...a) => calls.push([k, ...a])), set: (o, k, v) => ((o[k] = v), true) })
  return { g, calls }
}

describe('weatherGround', () => {
  it('sorteio sempre igual (como no app)', () => {
    expect(groundHash(3, 5)).toBeCloseTo(groundHash(3, 5), 12)
    for (const [i, n] of [[0, 0], [3, 5], [12, 7]]) {
      expect(groundHash(i, n)).toBeGreaterThanOrEqual(0)
      expect(groundHash(i, n)).toBeLessThan(1)
    }
  })
  it('chuva, areia e granizo desenham no chão; o resto não', () => {
    expect(GROUND_WEATHER).toEqual(['rain', 'sand', 'hail'])
    for (const [weather, kind, n] of [['rain', 'ellipse', 12], ['sand', 'ellipse', 7], ['hail', 'fillRect', 9]]) {
      const { g, calls } = fakeCanvas()
      paintWeatherGround(g, weather, 1.3, 480, 360)
      expect(calls.filter((c) => c[0] === kind).length).toBeGreaterThanOrEqual(n)
      // Tudo na metade de baixo (o chão).
      for (const c of calls.filter((c) => c[0] === kind)) expect(c[2]).toBeGreaterThan(360 * 0.5)
    }
    const { g, calls } = fakeCanvas()
    paintWeatherGround(g, 'sun', 1.3, 480, 360)
    expect(calls).toEqual([])
  })
})
