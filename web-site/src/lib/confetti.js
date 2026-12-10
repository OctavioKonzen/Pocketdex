// O confete em pixel no fim da corrida (com o troféu): quadradinhos coloridos caindo e girando. Igual ao app (paintConfetti).
import { groundHash } from './weatherGround.js'

export const CONFETTI_MS = 4500
const COLORS = ['#ef4444', '#facc15', '#22c55e', '#3b82f6', '#ec4899', '#f8fafc']

/** Onde cada pedaço está no tempo ms (0 a CONFETTI_MS), num canvas w×h: [x, y, largura, altura, cor, opacidade]. */
export function confettiPieces(ms, w, h) {
  const s = w / 480
  const t = ms / 1000
  const fade = ms > CONFETTI_MS - 1000 ? Math.max(0, (CONFETTI_MS - ms) / 1000) : 1
  const out = []
  for (let i = 0; i < 48; i++) {
    const speed = 0.22 + 0.3 * groundHash(i, 2)
    const y = -12 * s + t * speed * h - groundHash(i, 3) * h * 0.5
    if (y < -12 * s || y > h) continue
    const x = groundHash(i, 1) * w + Math.sin(t * 2.6 + i) * 10 * s
    const size = Math.max(3, Math.round(5 * s))
    // Girando: fica fino e largo de novo.
    const flip = Math.abs(Math.cos(t * 5 + i * 0.7))
    out.push([Math.round(x), Math.round(y), Math.max(1, Math.round(size * flip)), size, COLORS[i % COLORS.length], fade])
  }
  return out
}

export function paintConfetti(g, ms, w, h) {
  for (const [x, y, pw, ph, color, a] of confettiPieces(ms, w, h)) {
    g.globalAlpha = a
    g.fillStyle = color
    g.fillRect(x, y, pw, ph)
  }
  g.globalAlpha = 1
}
