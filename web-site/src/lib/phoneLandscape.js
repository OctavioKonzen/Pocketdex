// src/lib/phoneLandscape.js
//
// No celular a batalha é sempre deitada e em tela cheia (como no app: PhoneOrientation.landscape + modo imersivo).
// O navegador só deixa travar a orientação em tela cheia e depois de um toque; onde não dá (iPhone), a batalha
// mostra o aviso para girar o celular (.rotate-hint) e, deitado, ocupa a tela inteira do mesmo jeito (.battle-full).

/** Um celular (toque e a menor medida da tela abaixo de 600), não tablet nem computador. */
export function isPhone(win = typeof window === 'undefined' ? null : window) {
  if (!win?.matchMedia || !win.screen) return false
  return win.matchMedia('(pointer: coarse)').matches && Math.min(win.screen.width, win.screen.height) < 600
}

let open = 0
let leaving = null

/** Tela cheia e deitado (cada enter tem o seu leave). */
export function enterLandscape(win = typeof window === 'undefined' ? null : window) {
  open++
  if (leaving) {
    clearTimeout(leaving)
    leaving = null
  }
  if (!isPhone(win)) return Promise.resolve(false)
  const doc = win.document
  const go = doc.fullscreenElement ? Promise.resolve() : doc.documentElement.requestFullscreen?.({ navigationUI: 'hide' }) ?? Promise.reject(new Error('no fullscreen'))
  return go
    .then(() => win.screen.orientation?.lock?.('landscape'))
    .then(() => true)
    .catch(() => false)
}

/** Saiu da batalha: volta ao normal (um pouco depois, para a próxima batalha que abre logo em seguida não piscar). */
export function leaveLandscape(win = typeof window === 'undefined' ? null : window) {
  if (open > 0) open--
  if (open > 0 || !isPhone(win)) return
  leaving = setTimeout(() => {
    leaving = null
    if (open > 0) return
    try { win.screen.orientation?.unlock?.() } catch { /* sem trava */ }
    if (win.document.fullscreenElement) win.document.exitFullscreen?.().catch(() => {})
  }, 300)
}

/** Quantas batalhas abertas pediram (para os testes). */
export const landscapeOpen = () => open
