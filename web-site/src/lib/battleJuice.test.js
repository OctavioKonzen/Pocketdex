import { describe, expect, it } from 'vitest'
import { emotePixels, isLastStand, LAST_STAND_SPEED, morphPixels, trainerMood } from './battleJuice.js'

describe('treinador reagindo', () => {
  it('bravo quando perde um Pokémon e ainda tem outro; contente no supereficaz dele', () => {
    expect(trainerMood({ t: 'faint', side: 1 }, null, { coach: {}, foeLeft: 2 })).toBe('angry')
    expect(trainerMood({ t: 'faint', side: 1 }, null, { coach: {}, foeLeft: 0 })).toBe(null) // o último: a fala do fim
    expect(trainerMood({ t: 'faint', side: 0 }, null, { coach: {}, foeLeft: 2 })).toBe(null)
    expect(trainerMood({ t: 'hp', side: 0 }, 'super', { coach: {} })).toBe('happy')
    expect(trainerMood({ t: 'hp', side: 1 }, 'super', { coach: {} })).toBe(null)
    expect(trainerMood({ t: 'hp', side: 0 }, 'super', { coach: null })).toBe(null) // selvagem
    expect(trainerMood({ t: 'hp', side: 0 }, 'super', { coach: {}, talking: true })).toBe(null)
  })

  it('os balões em pixel 8 × 8 (iguais ao app)', () => {
    expect(emotePixels('angry')).toHaveLength(16)
    expect(emotePixels('happy')).toHaveLength(20)
    expect(emotePixels('angry')[0]).toEqual([1, 0])
  })
})

describe('último Pokémon do chefe', () => {
  it('só chefe, com mais de um Pokémon e sem outro de pé', () => {
    expect(isLastStand({ boss: { name: 'Elesa' }, teamSize: 3, othersAlive: 0 })).toBe(true)
    expect(isLastStand({ boss: null, teamSize: 3, othersAlive: 0 })).toBe(false)
    expect(isLastStand({ boss: { name: 'Elesa' }, teamSize: 1, othersAlive: 0 })).toBe(false)
    expect(isLastStand({ boss: { name: 'Elesa' }, teamSize: 3, othersAlive: 1 })).toBe(false)
    expect(LAST_STAND_SPEED).toBe(1.12)
  })
})

describe('Mega e Tera em pixel', () => {
  it('Mega: a luz se juntando em degraus e o casulo antes da troca', () => {
    expect(morphPixels('mega', 0)).toHaveLength(12)
    expect(morphPixels('mega', 0)[0]).toEqual([102, 56, 4, '#ef4444', 1])
    expect(morphPixels('mega', 0.3)).toHaveLength(145)
    expect(morphPixels('mega', 0.3)[0][0]).toBe(79)
    expect(morphPixels('mega', 0.6)).toHaveLength(0)
  })

  it('Tera: seis cristais e depois o brilho passando', () => {
    expect(morphPixels('tera', 0.1)).toHaveLength(78)
    expect(morphPixels('tera', 0.1)[0]).toEqual([50, 16, 2, 'w', 1])
    expect(morphPixels('tera', 0.7)).toHaveLength(26)
    expect(morphPixels('tera', 0.97)).toHaveLength(0)
    expect(morphPixels('dmax', 0.3)).toHaveLength(0)
  })
})
