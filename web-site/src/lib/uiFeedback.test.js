import { afterEach, describe, expect, it, vi } from 'vitest'
import { buzz, BUZZ_MS } from './uiFeedback'
import { usePrefs } from './prefs'
import { ambienceKinds, townWalkers } from '../components/BattleScene'

describe('vibração e sons da interface', () => {
  afterEach(() => {
    usePrefs.setState({ vibration: true })
    vi.restoreAllMocks()
  })

  it('vibra com a força pedida e não vibra com a opção desligada', () => {
    const vibrate = vi.fn()
    Object.defineProperty(navigator, 'vibrate', { value: vibrate, configurable: true })
    buzz('medium')
    expect(vibrate).toHaveBeenLastCalledWith(BUZZ_MS.medium)
    buzz()
    expect(vibrate).toHaveBeenLastCalledWith(BUZZ_MS.light)
    usePrefs.setState({ vibration: false })
    buzz('heavy')
    expect(vibrate).toHaveBeenCalledTimes(2)
  })
})

describe('cenário vivo do mapa (igual ao app)', () => {
  it('nuvens de dia nos lugares abertos, vagalumes à noite no mato, nada nos fechados', () => {
    expect(ambienceKinds('grass', 12)).toEqual(['clouds'])
    expect(ambienceKinds('grass', 22)).toEqual(['fireflies'])
    expect(ambienceKinds('forest', 12)).toEqual(['clouds', 'leaves'])
    expect(ambienceKinds('beach', 12)).toEqual(['clouds', 'waves'])
    expect(ambienceKinds('town-industrial', 12)).toEqual(['clouds', 'smoke'])
    expect(ambienceKinds('snow', 2)).toEqual(['snow'])
    // A estação nos lugares abertos (igual ao app).
    expect(ambienceKinds('grass', 12, 'spring')).toEqual(['spring', 'clouds'])
    expect(ambienceKinds('forest', 12, 'autumn')).toEqual(['autumn', 'clouds', 'leaves'])
    expect(ambienceKinds('grass', 22, 'winter')).toEqual(['winter', 'fireflies'])
    expect(ambienceKinds('grass', 12, 'summer')).toEqual(['clouds'])
    expect(ambienceKinds('cave', 12, 'winter')).toEqual([])
    // Os NPCs parados: só nas cidades, quatro diferentes, olhando para os dois lados (igual ao app).
    expect(townWalkers('grass')).toEqual([])
    const walk = townWalkers('town-village')
    expect(walk.map((w) => w.id)).toEqual(['lady', 'beauty', 'hiker', 'youngster'])
    expect(new Set(walk.map((w) => w.id)).size).toBe(4)
    expect(walk.some((w) => w.left) && walk.some((w) => !w.left)).toBe(true)
    expect(townWalkers('town-water')).toEqual([])
    expect(townWalkers('town-volcano').map((w) => w.x)).toEqual([0.18, 0.82])
    expect(ambienceKinds('cave', 12)).toEqual([])
    expect(ambienceKinds('gym', 22)).toEqual([])
  })
})
