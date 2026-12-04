import { describe, expect, it } from 'vitest'
import { FX_STAGE, STATUS_SCENES, STATUS_TEXT_SCENE, fxScene, fxSprite } from './battleFx'

describe('cenas de status (igual ao app)', () => {
  it('cada status tem a cena dele, no lado certo, sem esconder o Pokémon', () => {
    for (const kind of Object.keys(STATUS_SCENES)) {
      for (const side of [0, 1]) {
        const plan = fxScene({ kind, side, stage: FX_STAGE, seed: 3 })
        expect(plan.from).toBe(side)
        expect(plan.dur).toBeGreaterThan(800)
        expect(plan.layers.length).toBeGreaterThan(0)
        expect(plan.sprites.some((x) => x.k === 'hide')).toBe(false)
      }
    }
    expect(Object.values(STATUS_TEXT_SCENE).every((k) => STATUS_SCENES[k])).toBe(true)
  })
})

describe('desmaio teatral', () => {
  it('afunda no chão aos poucos, com poeira, e some no fim', () => {
    for (const side of [0, 1]) {
      const plan = fxScene({ kind: 'faint', side, stage: FX_STAGE, seed: 2 })
      const at = (ms) => fxSprite(plan, 'A', ms)
      expect(at(100).sink).toBe(0)
      expect(at(760).sink).toBeGreaterThan(0.2)
      expect(at(760).sink).toBeLessThan(0.8)
      expect(at(1140).sink).toBeGreaterThan(0.95)
      expect(at(1300).hidden).toBe(true)
      expect(plan.layers.filter((l) => l.style === 'smoke').length).toBe(2)
    }
  })
})
