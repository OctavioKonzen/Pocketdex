import { describe, expect, it, vi } from 'vitest'
import { enterLandscape, isPhone, landscapeOpen, leaveLandscape } from './phoneLandscape.js'

const fakeWin = (coarse, w, h) => {
  const lock = vi.fn(() => Promise.resolve())
  const unlock = vi.fn()
  const doc = { fullscreenElement: null, documentElement: { requestFullscreen: vi.fn(() => { doc.fullscreenElement = {}; return Promise.resolve() }) }, exitFullscreen: vi.fn(() => { doc.fullscreenElement = null; return Promise.resolve() }) }
  return { matchMedia: () => ({ matches: coarse }), screen: { width: w, height: h, orientation: { lock, unlock } }, document: doc, lock, unlock }
}

describe('phoneLandscape', () => {
  it('só celular (toque e tela pequena) deita', () => {
    expect(isPhone(fakeWin(true, 390, 844))).toBe(true)
    expect(isPhone(fakeWin(true, 820, 1180))).toBe(false) // tablet
    expect(isPhone(fakeWin(false, 390, 844))).toBe(false) // computador
  })

  it('entra em tela cheia, trava deitado e volta ao sair', async () => {
    vi.useFakeTimers()
    const w = fakeWin(true, 390, 844)
    expect(await enterLandscape(w)).toBe(true)
    expect(w.document.documentElement.requestFullscreen).toHaveBeenCalled()
    expect(w.lock).toHaveBeenCalledWith('landscape')
    expect(landscapeOpen()).toBe(1)
    leaveLandscape(w)
    vi.advanceTimersByTime(400)
    expect(w.unlock).toHaveBeenCalled()
    expect(w.document.exitFullscreen).toHaveBeenCalled()
    vi.useRealTimers()
  })

  it('uma batalha que abre logo depois da outra não sai da tela cheia', async () => {
    vi.useFakeTimers()
    const w = fakeWin(true, 390, 844)
    await enterLandscape(w)
    leaveLandscape(w)
    await enterLandscape(w)
    vi.advanceTimersByTime(400)
    expect(w.unlock).not.toHaveBeenCalled()
    leaveLandscape(w)
    vi.advanceTimersByTime(400)
    expect(w.unlock).toHaveBeenCalled()
    vi.useRealTimers()
  })

  it('sem tela cheia (iPhone): não trava, e a batalha mostra o aviso de girar', async () => {
    const w = fakeWin(true, 390, 844)
    w.document.documentElement.requestFullscreen = undefined
    expect(await enterLandscape(w)).toBe(false)
    leaveLandscape(w)
  })
})
