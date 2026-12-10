// Os sons da interface (curtinhos, como os menus dos jogos de bolso: tool/build_battle_sounds.py) e a vibração do
// celular nos momentos fortes (crítico, supereficaz, captura, evolução). Os dois podem ser desligados nas
// Configurações. Igual ao app (lib/services/ui_feedback.dart).

import { usePrefs } from './prefs'

const BASE = import.meta.env.BASE_URL
const cache = new Map()

/** ui_click (tocar num botão), ui_open (abrir a Bolsa, um menu) ou ui_tab (trocar de aba). */
export function uiSound(name) {
  if (usePrefs.getState().uiSounds === false || typeof Audio === 'undefined' || /jsdom/i.test(navigator.userAgent ?? '')) return
  try {
    const base = cache.get(name) ?? new Audio(`${BASE}sounds/${name}.mp3`)
    cache.set(name, base)
    const audio = base.cloneNode()
    audio.volume = 0.5
    audio.play().catch(() => {})
  } catch {
    // Sem som: o site continua.
  }
}
export const uiClick = () => uiSound('ui_click')
export const uiOpen = () => uiSound('ui_open')
export const uiTab = () => uiSound('ui_tab')

/** O grito ao abrir um Pokémon (Pokédex): só as espécies (até 1025). */
export function uiCry(id) {
  if (usePrefs.getState().uiSounds === false || typeof Audio === 'undefined' || /jsdom/i.test(navigator.userAgent ?? '') || !(id >= 1 && id <= 1025)) return
  try {
    const audio = new Audio(`${BASE}cries/${id}.mp3`)
    audio.volume = 0.5
    audio.play().catch(() => {})
  } catch {
    // Sem som.
  }
}

/** Quanto vibra (ms): 'light' (crítico, supereficaz), 'medium' (captura), 'heavy' (evolução). Igual ao app. */
export const BUZZ_MS = { light: 30, medium: 60, heavy: [80, 60, 120] }
export function buzz(strength = 'light') {
  if (usePrefs.getState().vibration === false) return
  try {
    navigator.vibrate?.(BUZZ_MS[strength] ?? BUZZ_MS.light)
  } catch {
    // Sem vibração (computador).
  }
}
