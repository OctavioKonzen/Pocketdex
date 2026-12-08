// O clima no chão da batalha (por baixo dos Pokémon): os respingos da chuva nas poças, a poeira baixa da
// tempestade de areia e o granizo quicando. A mesma conta do app (_paintWeatherGround em turn_battle_screen.dart).

/** Um número de 0 a 1 que parece sorteado, sempre o mesmo para (i, n). Igual ao app (_groundHash). */
export const groundHash = (i, n) => {
  const v = Math.sin(i * 12.9898 + n * 78.233) * 43758.5453
  return v - Math.floor(v)
}

/** Os climas que mexem no chão. */
export const GROUND_WEATHER = ['rain', 'sand', 'hail']

/** Desenha o chão do clima no tempo t (segundos) num canvas w×h. */
export function paintWeatherGround(g, weather, t, w, h) {
  const s = w / 480
  if (weather === 'rain') {
    // Respingos: anéis que abrem e somem nas poças (cada um num lugar novo a cada volta).
    g.lineWidth = Math.max(1, 1.5 * s)
    for (let i = 0; i < 12; i++) {
      const cycle = 1.1 + (i % 3) * 0.2
      const k = t / cycle + i * 0.37
      const n = Math.floor(k)
      const p = k - n
      const x = groundHash(i, n) * w
      const y = (0.6 + 0.36 * groundHash(i + 50, n)) * h
      const rx = (4 + p * 18) * s
      g.strokeStyle = `rgba(255,255,255,${((1 - p) * 0.55).toFixed(3)})`
      g.beginPath()
      g.ellipse(x, y, rx, rx * 0.3, 0, 0, Math.PI * 2)
      g.stroke()
    }
  } else if (weather === 'sand') {
    // A poeira baixa correndo pelo chão.
    for (let i = 0; i < 7; i++) {
      const x = (((i * 0.31 - t * 0.22) % 1) + 1) % 1 * w * 1.4 - w * 0.2
      const y = (0.66 + (i % 3) * 0.1) * h
      g.fillStyle = `rgba(214,180,120,${(0.16 + (i % 2) * 0.06).toFixed(2)})`
      g.beginPath()
      g.ellipse(x, y, 70 * s, 9 * s, 0, 0, Math.PI * 2)
      g.fill()
    }
  } else if (weather === 'hail') {
    // O granizo batendo no chão e quicando duas vezes, cada vez mais baixo.
    const size = Math.max(3, 4.5 * s)
    for (let i = 0; i < 9; i++) {
      const cycle = 0.9
      const k = t / cycle + i * 0.29
      const n = Math.floor(k)
      const p = k - n
      const x0 = groundHash(i + 7, n) * w
      const gy = (0.6 + 0.35 * groundHash(i + 90, n)) * h
      const bounce = p < 0.5 ? Math.sin((p / 0.5) * Math.PI) * 14 * s : Math.sin(((p - 0.5) / 0.5) * Math.PI) * 6 * s
      const x = x0 + p * 10 * s
      g.fillStyle = `rgba(240,249,255,${(1 - p * 0.8).toFixed(3)})`
      g.fillRect(Math.round(x), Math.round(gy - bounce - size), size, size)
      // O risquinho onde ele bateu.
      if (p < 0.15) {
        g.fillStyle = `rgba(255,255,255,${(0.6 * (1 - p / 0.15)).toFixed(3)})`
        g.fillRect(Math.round(x0 - 3 * s), Math.round(gy), Math.round(6 * s + size), Math.max(1, Math.round(s)))
      }
    }
  }
}
