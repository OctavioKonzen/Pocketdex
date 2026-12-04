// Os fogos de artifício depois de vencer o Campeão (antes dos créditos), em pixels como no Black & White 2. Igual ao
// app (_FireworksPainter): cada foguete sobe, estoura num círculo de faíscas quadradas que caem e somem.

/** Quanto duram os fogos (ms). */
export const FIREWORKS_MS = 3600
const COLORS = ['#facc15', '#f472b6', '#60a5fa', '#4ade80', '#f87171', '#c084fc', '#ffffff']
const RISE = 450
const FADE = 1100
const SPARKS = 26

// Um número de 0 a 1 que sempre dá o mesmo para i.
const rnd = (i) => {
  const x = Math.sin(i * 91.7 + 47.3) * 43758.5453
  return x - Math.floor(x)
}

/** Os foguetes: quando sobem (ms), onde estouram (0 a 1) e a cor. */
export const ROCKETS = Array.from({ length: 9 }, (_, i) => ({ t0: i * 230, x: 0.12 + 0.76 * rnd(i), y: 0.15 + 0.3 * rnd(i + 30), color: COLORS[i % COLORS.length] }))

/** Desenha os fogos no instante [ms] numa área [w]x[h]. */
export function paintFireworks(g, ms, w, h) {
  const px = Math.max(2, Math.round(w / 240))
  const dot = (x, y, c, a) => {
    g.globalAlpha = a
    g.fillStyle = c
    g.fillRect(Math.round(x / px) * px, Math.round(y / px) * px, px, px)
  }
  ROCKETS.forEach((r, i) => {
    const k = ms - r.t0
    if (k < 0) return
    const bx = r.x * w
    const by = r.y * h
    if (k < RISE) {
      // Sobe do chão deixando um rastro.
      const u = k / RISE
      for (let s = 0; s < 4; s++) dot(bx, h - (h - by) * Math.max(0, u - s * 0.04), '#fde68a', 1 - s * 0.25)
      return
    }
    const u = (k - RISE) / FADE
    if (u > 1) return
    if (u < 0.12) {
      // O clarão do estouro.
      g.globalAlpha = 0.5 * (1 - u / 0.12)
      g.fillStyle = '#ffffff'
      g.beginPath()
      g.arc(bx, by, w * 0.05, 0, Math.PI * 2)
      g.fill()
    }
    const radius = w * 0.13 * (1 - Math.pow(1 - u, 3))
    for (let s = 0; s < SPARKS; s++) {
      const a = (s / SPARKS) * Math.PI * 2 + rnd(i * 50 + s) * 0.2
      const x = bx + Math.cos(a) * radius
      const y = by + Math.sin(a) * radius + h * 0.08 * u * u
      // Pisca no fim, como faísca apagando.
      const alpha = u < 0.7 ? 1 : (1 - u) / 0.3 * (Math.floor(k / 60) % 2 ? 1 : 0.4)
      dot(x, y, s % 3 === 0 ? '#ffffff' : r.color, alpha)
      dot(x - Math.cos(a) * px * 2, y - Math.sin(a) * px * 2, r.color, alpha * 0.5)
    }
  })
  g.globalAlpha = 1
}
