// Preferências deste navegador (não vão para a conta): tamanho do texto e
// animações da Pokébola (ao abrir um Pokémon e girando no fundo). O tema e o idioma ficam à parte
// (o tema vai para a conta; o idioma, em lib/i18n.js).

import { useSyncExternalStore } from 'react'
import { create } from 'zustand'
import { persist } from 'zustand/middleware'

/** Tamanhos do texto: escala de toda a tela. */
/** Os sprites se mexem ou ficam parados (Configurações). */
export const SPRITE_MOTIONS = [
  { key: 'on', label: 'Animados' },
  { key: 'off', label: 'Parados' },
]

export const TEXT_SIZES = [
  { key: 'normal', label: 'Normal', scale: 1 },
  { key: 'large', label: 'Grande', scale: 1.125 },
  { key: 'larger', label: 'Maior', scale: 1.25 },
]

export const usePrefs = create(
  persist(
    (set) => ({
      textSize: 'normal',
      setTextSize: (textSize) => set({ textSize }),
      pokeballAnimation: true,
      setPokeballAnimation: (pokeballAnimation) => set({ pokeballAnimation }),
      /** Pokébola girando no fundo das páginas. */
      backgroundAnimation: true,
      setBackgroundAnimation: (backgroundAnimation) => set({ backgroundAnimation }),
      /** Sprites animados (estilo Black & White) em todo o site. */
      animatedSprites: true,
      setAnimatedSprites: (animatedSprites) => set({ animatedSprites }),
      /** Sons da batalha (golpes, Poké Ball...) e a música (lib/battleSound.js). */
      battleSounds: true,
      setBattleSounds: (battleSounds) => set({ battleSounds }),
      /** A velocidade do texto da batalha (como nos jogos): 'slow', 'normal' ou 'fast'. Igual ao app. */
      textSpeed: 'normal',
      setTextSpeed: (textSpeed) => set({ textSpeed }),
      /** As animações dos golpes e das cenas (câmera, efeitos); desligadas, a batalha anda mais rápido. Igual ao app. */
      battleAnims: true,
      setBattleAnims: (battleAnims) => set({ battleAnims }),
      battleMusic: true,
      setBattleMusic: (battleMusic) => set({ battleMusic }),
      /** Volume da música (0 a 1; 0,5 é o volume de sempre). Igual ao app. */
      musicVolume: 0.5,
      setMusicVolume: (musicVolume) => set({ musicVolume: Math.min(1, Math.max(0, Number(musicVolume) || 0)) }),
      // Estilo da batalha contra o computador: 'shift' (pergunta se quer trocar quando o do adversário desmaia) ou 'set' (como no competitivo, sem a pergunta).
      battleStyle: 'shift',
      setBattleStyle: (battleStyle) => set({ battleStyle }),
      /** Pokémon-Amie (em teste): acariciar e dar Poké Puff ao Pokémon no Pokelike (TIME > OPÇÕES). Desligado de início. Igual ao app. */
      /** Os sons da interface (botões, abrir a Bolsa, trocar de aba e o grito ao abrir um Pokémon). Igual ao app. */
      uiSounds: true,
      setUiSounds: (uiSounds) => set({ uiSounds }),
      /** O celular vibra no crítico, no supereficaz, na captura e na evolução. Igual ao app. */
      vibration: true,
      setVibration: (vibration) => set({ vibration }),
      amieTest: false,
      setAmieTest: (amieTest) => set({ amieTest }),
    }),
    { name: 'pocketdex-prefs' },
  ),
)

/** Tema de verdade ('dark' | 'light'): 'system' segue o do aparelho. */
export function resolveTheme(theme) {
  if (theme !== 'system') return theme === 'light' ? 'light' : 'dark'
  try {
    return window.matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark'
  } catch {
    return 'dark'
  }
}

function watchSystemTheme(onChange) {
  try {
    const query = window.matchMedia('(prefers-color-scheme: light)')
    query.addEventListener('change', onChange)
    return () => query.removeEventListener('change', onChange)
  } catch {
    return () => {}
  }
}

/** Tema de verdade, que acompanha o aparelho quando o tema é 'system'. */
export function useResolvedTheme(theme) {
  const system = useSyncExternalStore(watchSystemTheme, () => resolveTheme('system'))
  return theme === 'system' ? system : resolveTheme(theme)
}
