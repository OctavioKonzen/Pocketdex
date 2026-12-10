// O pop-up "🏆 Nova conquista!" descendo do alto quando algo é liberado. Igual ao app (AchievementToast).

import { useEffect, useRef, useState } from 'react'
import { achievementInfo, freshUnlocks, SETTLE_MS, TOAST_MS, unlockedIds } from '../lib/achievementToast'
import { t } from '../lib/i18n'
import { useStore } from '../lib/store'

export default function AchievementToast() {
  const stats = useStore((s) => s.stats)
  const rankedRecord = useStore((s) => s.rankedRecord)
  const favorites = useStore((s) => s.favorites)
  const teams = useStore((s) => s.teams)
  const league = useStore((s) => s.league)
  const ids = unlockedIds({ stats, rankedRecord, favorites, teams, league })
  const key = ids.join(',')
  const prev = useRef(null)
  const [since] = useState(() => Date.now())
  const [queue, setQueue] = useState([])
  useEffect(() => {
    const list = key ? key.split(',') : []
    const fresh = Date.now() - since < SETTLE_MS ? [] : freshUnlocks(prev.current, list)
    prev.current = list
    if (fresh.length) setQueue((q) => [...q, ...fresh.map((id) => ({ id, n: `${id}-${Date.now()}` }))])
  }, [key, since])
  const now = queue[0]
  useEffect(() => {
    if (!now) return
    const id = setTimeout(() => setQueue((q) => q.slice(1)), TOAST_MS)
    return () => clearTimeout(id)
  }, [now])
  const info = now && achievementInfo(now.id)
  if (!info) return null
  return (
    <div key={now.n} className="achv-toast pointer-events-none fixed top-3 left-1/2 z-[95]" role="status" data-testid="achievement-toast">
      <span className="achv-toast-icon" aria-hidden="true">🏆</span>
      <span className="flex min-w-0 flex-col">
        <b>{t('Nova conquista!')}</b>
        <span className="truncate">{`${info.icon} ${t(info.title)}${info.coins ? ` · 🪙${info.coins}` : ''}`}</span>
      </span>
    </div>
  )
}
