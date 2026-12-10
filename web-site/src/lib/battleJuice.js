// src/lib/battleJuice.js
//
// Os detalhes da batalha como nos jogos: o treinador adversário reagindo, o balão de emoção em pixel e o último
// Pokémon do chefe (a música acelera e a borda fica vermelha). Igual ao app (lib/widgets/battle_juice.dart).

/** Quanto tempo o treinador fica no canto reagindo (ms). */
export const REACT_MS = 1300

/** A música no último Pokémon do chefe: um pouco mais rápida, como no Black & White 2. */
export const LAST_STAND_SPEED = 1.12

/**
 * O treinador adversário reage a um evento da batalha: 'angry' quando perde um Pokémon (e ainda tem outro), 'happy'
 * quando o golpe dele é supereficaz no seu. Sem treinador (selvagem) ou com ele já falando, nada.
 */
export function trainerMood(event, lastEffect, { coach, talking = false, foeLeft = 0 } = {}) {
  if (!coach || talking || !event) return null
  if (event.t === 'faint' && event.side === 1 && foeLeft > 0) return 'angry'
  if (event.t === 'hp' && event.side === 0 && lastEffect === 'super') return 'happy'
  return null
}

/** O último Pokémon do chefe: só em batalha de chefe (com tela VS de líder, Elite, Campeão, rival ou vilão) e com mais de um Pokémon. */
export const isLastStand = ({ boss, teamSize, othersAlive }) => Boolean(boss) && teamSize > 1 && othersAlive === 0

/** Os balões de emoção em pixel (8 × 8): a veia de bravo e a nota de contente. */
export const EMOTES = {
  angry: { color: '#dc2626', rows: ['.#....#.', '##....##', '..#..#..', '........', '........', '..#..#..', '##....##', '.#....#.'] },
  happy: { color: '#2563eb', rows: ['...####.', '...#..##', '...#...#', '...#....', '...#....', '.###....', '####....', '.##.....'] },
}

/** Os quadradinhos acesos do balão (x, y). */
export const emotePixels = (mood) => (EMOTES[mood]?.rows ?? []).flatMap((row, y) => [...row].map((c, x) => (c === '#' ? [x, y] : null)).filter(Boolean))

const RAINBOW = ['#ef4444', '#f59e0b', '#facc15', '#22c55e', '#3b82f6', '#a855f7']
const CELL = 4

/**
 * Os pixels da Mega e da Tera por cima do Pokémon (numa caixa 100 × 100), no instante t (0 a 1, em 1350 ms):
 * Mega: pontinhos de luz do arco-íris se juntando em degraus e o casulo de luz branca (ele muda dentro dele, em 0,52).
 * Tera: cristais (losangos de pixel) na cor do tipo se fechando e, depois da troca, o brilho de cristal passando.
 * Cada um: [x, y, tamanho, cor ('w' branco, 'k' a cor do tipo ou o hex), opacidade]. Igual ao app.
 */
export function morphPixels(kind, t) {
  const out = []
  const cx = 50
  const cy = 58
  const close = Math.floor(Math.min(t / 0.5, 1) * 6) / 6
  if (kind === 'mega') {
    if (t < 0.52) {
      for (let k = 0; k < 12; k++) {
        const a = (k * Math.PI) / 6
        const r = 46 * (1 - close) + 8
        out.push([Math.round(cx + r * Math.cos(a) - 2), Math.round(cy + r * Math.sin(a) - 2), CELL, RAINBOW[k % 6], 1])
      }
    }
    if (t >= 0.2 && t < 0.56) {
      const alpha = Math.floor(t * 20) % 2 ? 0.9 : 0.6
      for (let y = cy - 30; y < cy + 30; y += CELL)
        for (let x = cx - 22; x < cx + 22; x += CELL) {
          const dx = (x + CELL / 2 - cx) / 22
          const dy = (y + CELL / 2 - cy) / 30
          if (dx * dx + dy * dy <= 1) out.push([x, y, CELL, 'w', alpha])
        }
    }
  } else if (kind === 'tera') {
    if (t < 0.52) {
      for (let k = 0; k < 6; k++) {
        const a = (k * Math.PI) / 3 - Math.PI / 2
        const r = 40 - 14 * close
        const sx = Math.round(cx + r * Math.cos(a))
        const sy = Math.round(cy + r * Math.sin(a))
        // Um losango de pixel (raio 2 células), a ponta de cima branca (o reflexo do cristal).
        for (let j = -2; j <= 2; j++)
          for (let i = -2 + Math.abs(j); i <= 2 - Math.abs(j); i++) out.push([sx + i * 2, sy + j * 2, 2, j === -2 ? 'w' : 'k', 1])
      }
    } else if (t < 0.95) {
      // O brilho de cristal: uma faixa diagonal branca atravessando o corpo, em degraus.
      const band = -20 + Math.floor(((t - 0.52) / 0.43) * 12) * 12
      for (let y = cy - 30; y < cy + 30; y += CELL)
        for (let x = cx - 22; x < cx + 22; x += CELL) {
          const dx = (x + CELL / 2 - cx) / 22
          const dy = (y + CELL / 2 - cy) / 30
          const d = x - cx + (y - cy) + 50
          if (dx * dx + dy * dy <= 1 && d >= band - 10 && d < band) out.push([x, y, CELL, 'w', 0.75])
        }
    }
  }
  return out
}
