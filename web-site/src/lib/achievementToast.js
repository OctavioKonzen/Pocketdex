// src/lib/achievementToast.js
//
// O pop-up "🏆 Nova conquista!" que desce do alto quando algo é liberado (as conquistas do jogo e as do Pokelike).
// Igual ao app (lib/widgets/achievement_toast.dart).

import { achievementsOf } from './achievements.js'
import { ACHIEVEMENTS as FACTORY_ACHIEVEMENTS, factoryOf } from './factoryRun.js'

/** Quanto tempo o aviso fica (desce, fica e sobe), em ms. */
export const TOAST_MS = 3200

/** Logo depois de abrir (ou entrar na conta), as conquistas que chegam da conta não são novas: espera assentar. */
export const SETTLE_MS = 4000

/** Os ids liberados agora: as do jogo e as do Pokelike ('factory-<id>'). */
export function unlockedIds({ stats, rankedRecord = 0, favorites = [], teams = [], league }) {
  const base = achievementsOf({ stats, rankedRecord, favorites, teams }).filter((a) => a.unlocked).map((a) => a.id)
  const factory = (factoryOf(league ?? {}).achievements ?? []).map((id) => `factory-${id}`)
  return [...base, ...factory]
}

/** As novas desde a última vez. Muitas de uma vez (mais de 3) são a conta carregando, não conquistas novas. */
export function freshUnlocks(prev, next) {
  if (!prev) return []
  const seen = new Set(prev)
  const fresh = next.filter((id) => !seen.has(id))
  return fresh.length > 3 ? [] : fresh
}

/** O nome e o ícone de uma conquista ('factory-<id>' é do Pokelike). */
export function achievementInfo(id) {
  if (id.startsWith('factory-')) {
    const a = FACTORY_ACHIEVEMENTS[id.slice(8)]
    return a ? { icon: '🎲', title: a.label, coins: a.coins } : null
  }
  const a = achievementsOf({ stats: {} }).find((x) => x.id === id)
  return a ? { icon: a.icon, title: a.title } : null
}

/** Quanto o aviso está para baixo (0 escondido em cima, 1 no lugar) em ms: desce em 4 degraus (80 ms cada), fica e sobe. */
export function toastDrop(ms) {
  if (ms < 0 || ms >= TOAST_MS) return 0
  if (ms < 320) return (Math.floor(ms / 80) + 1) / 4
  if (ms < TOAST_MS - 320) return 1
  return 1 - (Math.floor((ms - (TOAST_MS - 320)) / 80) + 1) / 4
}
