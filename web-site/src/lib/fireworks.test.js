import { describe, expect, it } from 'vitest'
import { FIREWORKS_MS, ROCKETS, paintFireworks } from './fireworks'

describe('fogos de artifício do Campeão (igual ao app)', () => {
  it('os foguetes estouram dentro da tela e acabam antes do fim dos fogos', () => {
    for (const r of ROCKETS) {
      expect(r.x).toBeGreaterThan(0.1)
      expect(r.x).toBeLessThan(0.9)
      expect(r.y).toBeLessThan(0.5)
      expect(r.t0 + 450 + 1100).toBeLessThanOrEqual(FIREWORKS_MS)
    }
  })
  it('desenha faíscas quadradas (pixels) depois do estouro e nada no fim', () => {
    const calls = []
    const g = { fillRect: (...a) => calls.push(a), beginPath() {}, arc() {}, fill() {}, set fillStyle(v) {}, set globalAlpha(v) {} }
    paintFireworks(g, 700, 960, 540)
    expect(calls.length).toBeGreaterThan(20)
    calls.length = 0
    paintFireworks(g, FIREWORKS_MS + 10, 960, 540)
    expect(calls.length).toBe(0)
  })
})
