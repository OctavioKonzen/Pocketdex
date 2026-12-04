// Painel de detalhes de um Pokémon: vitrine (Pokémon saindo da Pokébola,
// nome, tipos, formas e shiny) e as abas About, Base Stats, Evolution, Moves e Jogos.

import { AnimatePresence, m } from 'framer-motion'
import { useEffect, useMemo, useState } from 'react'
import { getMoves, getSpecies, getTypes, spriteUrl } from '../lib/data'
import {
  STAT_LABELS,
  capitalize,
  heightToFeet,
  prettyName,
  typeBackground,
  typeColor,
  typeRelations,
  weightToLbs,
} from '../lib/pokemon'
import { useStore } from '../lib/store'
import { AbilityModal, CategoryIcon, MoveModal } from './EntryModals'
import PokeballReveal from './PokeballReveal'
import { pick, t } from '../lib/i18n'
import { evoStages } from '../lib/evolutionTimeline'
import { Icon, IconButton, Loader, SpinningPokeball, TypeBadge } from './ui'
import Sprite from './Sprite'
import { GamesTab } from './WhereToFind'
import { cryUrl } from '../lib/data'
import { uiCry, uiTab } from '../lib/uiFeedback'

export const TABS = ['About', 'Base Stats', 'Evolution', 'Moves', 'Jogos']

/** Pokébola abrindo só quando `reveal` (senão, o Pokémon aparece direto). */
function MaybeReveal({ reveal, id, children }) {
  if (!reveal) return children
  return (
    <PokeballReveal key={id} ballSize={96}>
      {children}
    </PokeballReveal>
  )
}

export default function DetailsPanel({
  speciesId,
  initialFormId,
  reveal = true,
  height = 620,
  tab: initialTab = 0,
  onTabChange,
  onClose,
  onNavigate,
  hasPrevious,
  hasNext,
  onPrevious,
  onNext,
  compact = false,
}) {
  const [species, setSpecies] = useState(null)
  const [formIndex, setFormIndex] = useState(0)
  const [shiny, setShiny] = useState(false)
  const [tab, setTab] = useState(initialTab)
  const [moveOpen, setMoveOpen] = useState(null)
  const [abilityOpen, setAbilityOpen] = useState(null)
  const isFavorite = useStore((s) => s.favorites.includes(speciesId))
  const toggleFavorite = useStore((s) => s.toggleFavorite)

  // O Pokémon anterior continua na tela até o próximo carregar (sem piscar).
  useEffect(() => {
    let alive = true
    getSpecies(speciesId).then((data) => {
      if (!alive) return
      setSpecies(data)
      const index = data.forms.findIndex((f) => f.id === initialFormId)
      setFormIndex(index < 0 ? 0 : index)
      setShiny(false)
    })
    return () => {
      alive = false
    }
  }, [speciesId, initialFormId])

  // O grito do Pokémon ao abrir (e ao passar para outro), um instante depois de ele aparecer. Sai junto com os sons
  // da interface (Configurações). Igual ao app.
  useEffect(() => {
    const id = setTimeout(() => uiCry(speciesId), 450)
    return () => clearTimeout(id)
  }, [speciesId])

  const changeTab = (index) => {
    if (index !== tab) uiTab()
    setTab(index)
    onTabChange?.(index)
  }

  if (!species) {
    return (
      <div className="grid place-items-center rounded-3xl bg-card" style={{ height }}>
        <Loader />
      </div>
    )
  }

  const form = species.forms[formIndex] ?? species.forms[0]
  const color = typeColor(form.types[0])
  const background = typeBackground(form.types)
  const spriteIndex = shiny ? 1 : 0
  const sprite = form.sprites[spriteIndex] ?? form.sprites[0]
  const box = form.sprites[spriteIndex] ? form.boxes?.[spriteIndex] : null
  const selectPokemon = (p) => {
    setMoveOpen(null)
    setAbilityOpen(null)
    onNavigate?.(p.species)
  }

  return (
    <m.div
      className={`relative grid overflow-hidden rounded-3xl shadow-2xl ${compact ? 'grid-cols-1' : 'grid-cols-[5fr_7fr]'}`}
      animate={{ boxShadow: `0 12px 30px ${color}66` }}
      transition={{ duration: 0.35 }}
      style={{ height: compact ? 'auto' : height }}
    >
      {/* Fundo com a cor do tipo (gradiente se tiver dois tipos), trocando suavemente. */}
      <AnimatePresence initial={false}>
        <m.div
          key={background}
          className="absolute inset-0"
          style={{ background }}
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.4 }}
        />
      </AnimatePresence>
      {/* Vitrine */}
      <div className="relative overflow-hidden" style={{ minHeight: compact ? 420 : undefined }}>
        <div className="absolute inset-0 top-16 grid place-items-center">
          <SpinningPokeball size={Math.min(height * 0.6, 420)} opacity={0.18} slow />
        </div>
        {/* O Pokémon ocupa sempre o mesmo espaço, qualquer que seja o tamanho do sprite. */}
        {/* Clique duplo no Pokémon: favorita (como na lista da Pokédex). Igual ao app. */}
        <div className="absolute inset-x-14 top-[110px] bottom-[52px]" style={{ containerType: 'size' }} onDoubleClick={() => toggleFavorite(species.id)} data-testid="details-sprite">
          <MaybeReveal reveal={reveal} id={species.id}>
            <AnimatePresence mode="wait">
              <m.div
                key={sprite}
                style={{ width: 'min(100cqw, 100cqh)' }}
                initial={{ opacity: 0, scale: 0.85 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.85 }}
                whileHover={{ scale: 1.06 }}
                transition={{ duration: 0.25 }}
              >
                <Sprite path={sprite} box={box} alt={species.name} fill={0.72} prefetch={form.sprites[1 - spriteIndex] ?? form.sprites[shiny ? 2 : 3]} />
              </m.div>
            </AnimatePresence>
          </MaybeReveal>
        </div>

        {hasPrevious && (
          <IconButton label="Anterior" onClick={onPrevious} className="absolute top-1/2 left-3 -translate-y-1/2 z-10">
            <Icon name="left" size={28} />
          </IconButton>
        )}
        {hasNext && (
          <IconButton label="Próximo" onClick={onNext} className="absolute top-1/2 right-3 -translate-y-1/2 z-10">
            <Icon name="right" size={28} />
          </IconButton>
        )}

        <div className="relative flex h-full flex-col p-6 pt-5">
          <div className="flex items-start gap-2">
            <div className="min-w-0 flex-1">
              <div className="text-sm font-bold text-white/80">#{String(species.id).padStart(3, '0')}</div>
              <h2 className="font-display truncate text-3xl font-bold text-white">{capitalize(species.name)}</h2>
              {pick(species.genus, species.genera) && <div className="text-sm text-white/85">{`Pokémon ${pick(species.genus, species.genera)}`}</div>}
            </div>
            <IconButton label={isFavorite ? 'Remover dos favoritos' : 'Favoritar'} onClick={() => toggleFavorite(species.id)} active={isFavorite}>
              <Icon name={isFavorite ? 'star' : 'starOutline'} />
            </IconButton>
            <CryButton id={species.id} />
            <IconButton label={shiny ? 'Ver normal' : 'Ver shiny'} onClick={() => setShiny(!shiny)} active={shiny}>
              <Icon name="sparkle" />
            </IconButton>
            {onClose && (
              <IconButton label="Fechar" onClick={onClose}>
                <Icon name="close" />
              </IconButton>
            )}
          </div>
          <div className="mt-3 flex gap-2">
            {form.types.map((t) => (
              <TypeBadge key={t} type={t} outlined />
            ))}
          </div>
          <div className="flex-1" />
          {species.forms.length > 1 && (
            <div className="relative flex gap-1.5 overflow-x-auto pb-1">
              {species.forms.map((f, i) => (
                <m.button
                  key={f.id}
                  type="button"
                  onClick={() => setFormIndex(i)}
                  whileHover={{ scale: 1.08 }}
                  className="shrink-0 cursor-pointer rounded-full px-3 py-1.5 text-xs font-bold transition-colors"
                  style={i === formIndex ? { background: '#fff', color: typeColor(f.types[0]) } : { background: 'rgba(255,255,255,.2)', color: '#fff' }}
                >
                  {f.formName}
                </m.button>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Abas */}
      <div className="relative m-1.5 flex min-h-0 flex-col rounded-[20px] border border-line bg-card p-5">
        <div className="no-scrollbar flex justify-between gap-4 overflow-x-auto px-1">
          {TABS.map((title, i) => (
            <button key={title} type="button" onClick={() => changeTab(i)} className="shrink-0 cursor-pointer text-center">
              <span className={`whitespace-nowrap text-[15px] ${tab === i ? 'font-bold text-text' : 'text-muted hover:text-text'}`}>{title}</span>
              <m.div className="mx-auto mt-1 h-[3px] rounded" animate={{ width: tab === i ? 24 : 0 }} style={{ background: color }} />
            </button>
          ))}
        </div>
        <div className="mt-4 min-h-0 flex-1 overflow-y-auto pr-1" style={{ maxHeight: compact ? 480 : undefined }}>
          <AnimatePresence mode="wait">
            <m.div key={tab} initial={{ opacity: 0, x: 20 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -20 }} transition={{ duration: 0.18 }}>
              {tab === 0 && <AboutTab species={species} form={form} onAbility={setAbilityOpen} />}
              {tab === 1 && <StatsTab form={form} speciesId={species.id} />}
              {tab === 2 && <EvolutionTab species={species} onSelect={(id) => onNavigate?.(id)} />}
              {tab === 3 && <MovesTab form={form} onMove={setMoveOpen} />}
              {tab === 4 && <GamesTab form={form} />}
            </m.div>
          </AnimatePresence>
        </div>
      </div>

      <MoveModal name={moveOpen} onClose={() => setMoveOpen(null)} onSelectPokemon={selectPokemon} />
      <AbilityModal name={abilityOpen} onClose={() => setAbilityOpen(null)} onSelectPokemon={selectPokemon} />
    </m.div>
  )
}

function Row({ label, children }) {
  return (
    <div className="flex gap-4 py-1 text-sm">
      <span className="w-28 shrink-0 text-muted">{label}</span>
      <span className="font-semibold">{children}</span>
    </div>
  )
}

function AboutTab({ species, form, onAbility }) {
  const [typeData, setTypeData] = useState(null)
  useEffect(() => {
    getTypes().then(setTypeData)
  }, [])
  const relations = typeData && typeRelations(form.types, typeData)
  const female = species.genderRate < 0 ? null : (species.genderRate / 8) * 100

  return (
    <div className="space-y-5">
      <p className="leading-relaxed">{pick(species.flavor, species.flavors)}</p>
      <div className="flex justify-around rounded-2xl border border-line bg-surface py-3 text-sm">
        <span>
          <span className="text-muted">Height: </span>
          <b>{heightToFeet(form.height)}</b>
        </span>
        <span>
          <span className="text-muted">Weight: </span>
          <b>{weightToLbs(form.weight)}</b>
        </span>
      </div>

      <section>
        <h3 className="font-display mb-2 text-lg font-semibold">Abilities</h3>
        <div className="flex flex-wrap gap-2">
          {form.abilities.map(([name, hidden]) => (
            <button
              key={name}
              type="button"
              onClick={() => onAbility(name)}
              className="cursor-pointer rounded-full bg-surface px-3 py-1.5 text-sm font-semibold transition hover:scale-105 hover:bg-white/10"
            >
              {prettyName(name)}
              {hidden && <span className="ml-1 text-xs text-muted">(oculta)</span>}
            </button>
          ))}
        </div>
      </section>

      <section>
        <h3 className="font-display mb-1 text-lg font-semibold">Breeding</h3>
        <Row label="Gender">
          {female === null ? (
            'Genderless'
          ) : (
            <>
              <span className="text-sky-400">♂ {100 - female}%</span> <span className="ml-3 text-pink-400">♀ {female}%</span>
            </>
          )}
        </Row>
        <Row label="Egg Groups">{species.eggGroups.map(prettyName).join(', ')}</Row>
        <Row label="Egg Cycle">
          {species.hatchCounter * 255 + 255} steps ({species.hatchCounter} cycles)
        </Row>
      </section>

      <section>
        <h3 className="font-display mb-1 text-lg font-semibold">Training</h3>
        <Row label="Capture rate">{species.captureRate}</Row>
        <Row label="Base happiness">{species.baseHappiness ?? '—'}</Row>
        <Row label="Growth rate">{prettyName(species.growthRate ?? '—')}</Row>
      </section>

      {relations && (
        <section className="space-y-2">
          <h3 className="font-display text-lg font-semibold">Type defenses</h3>
          <Relation label="Weak to" entries={Object.entries(relations.weaknesses)} />
          <Relation label="Resistant to" entries={Object.entries(relations.resistances)} />
          <Relation label="Immune to" entries={relations.immunities.map((t) => [t, 0])} />
        </section>
      )}
    </div>
  )
}

/** Toca o grito do Pokémon (arquivo do banco local); fica ao lado do shiny. */
function CryButton({ id }) {
  const [playing, setPlaying] = useState(false)
  const play = () => {
    const audio = new Audio(cryUrl(id))
    audio.volume = 0.6
    setPlaying(true)
    audio.onended = audio.onerror = () => setPlaying(false)
    audio.play().catch(() => setPlaying(false))
  }
  return (
    <IconButton label="Ouvir o grito" onClick={play} active={playing}>
      <Icon name="volume" className={playing ? 'animate-pulse' : ''} />
    </IconButton>
  )
}

function Relation({ label, entries }) {
  if (entries.length === 0) return null
  return (
    <div className="flex flex-wrap items-center gap-1.5 text-sm">
      <span className="w-28 shrink-0 text-muted">{label}</span>
      {entries.map(([type, mult]) => (
        <span key={type} className="flex items-center gap-1">
          <TypeBadge type={type} small />
          <span className="text-xs text-muted">×{mult}</span>
        </span>
      ))}
    </div>
  )
}

/** Cor da barra pelo valor (vermelho = baixo, verde/azul = alto). Igual no app. */
const statColor = (v) => (v < 50 ? '#F34444' : v < 80 ? '#FF7F0F' : v < 100 ? '#FFC928' : v < 120 ? '#A0E515' : v < 150 ? '#23CD5E' : '#00C2B8')

/** Status no nível 100: mínimo (IV 0, sem EV, Nature contra) e máximo (IV 31, 252 EVs, Nature a favor). */
function statRange(index, base, shedinja = false) {
  if (index === 0) return shedinja ? [1, 1] : [2 * base + 110, 2 * base + 204]
  return [Math.floor((2 * base + 5) * 0.9), Math.floor((2 * base + 99) * 1.1)]
}

function StatBar({ value, color, delay, tall }) {
  return (
    <div className={`${tall ? 'h-2.5' : 'h-2'} flex-1 overflow-hidden rounded-full bg-text/10`}>
      <m.div
        className="h-full rounded-full"
        style={{ background: `linear-gradient(90deg, ${color}cc, ${color})` }}
        initial={{ width: 0 }}
        animate={{ width: `${Math.min(100, value * 100)}%` }}
        transition={{ duration: 0.6, delay: delay * 0.06, ease: 'easeOut' }}
      />
    </div>
  )
}

function StatsTab({ form, speciesId }) {
  const total = form.stats.reduce((sum, [base]) => sum + base, 0)
  const evs = form.stats.map(([, effort], i) => effort > 0 && `+${effort} ${STAT_LABELS[i]}`).filter(Boolean)
  return (
    <div className="space-y-2.5">
      <div className="flex justify-end text-[11px] font-bold text-muted">Mín – Máx</div>
      {form.stats.map(([base], i) => {
        const [min, max] = statRange(i, base, speciesId === 292)
        return (
          <div key={STAT_LABELS[i]} className="flex items-center gap-3 text-sm">
            <span className="w-20 shrink-0 font-semibold text-muted">{STAT_LABELS[i]}</span>
            <b className="w-9 shrink-0 text-base font-black">{base}</b>
            <StatBar value={base / 200} color={statColor(base)} delay={i} />
            <span className="w-20 shrink-0 text-right text-xs text-muted">{`${min} – ${max}`}</span>
          </div>
        )
      })}
      <div className="mt-1 flex items-center gap-3 rounded-2xl border border-line bg-surface px-4 py-3">
        <span className="font-bold text-muted">Total</span>
        <b className="text-2xl font-black">{total}</b>
        <StatBar value={total / 720} color={statColor(total / 6)} delay={6} tall />
      </div>
      {evs.length > 0 && (
        <div className="flex flex-wrap items-center gap-1.5 pt-1 text-xs">
          <span className="text-muted">Dá de EV:</span>
          {evs.map((e) => (
            <span key={e} className="rounded-full bg-sky-500/15 px-2.5 py-1 font-bold text-sky-400">
              {e}
            </span>
          ))}
        </div>
      )}
      <p className="pt-1 text-[11px] text-muted">Mín e máx no nível 100: de IV 0 sem EV e Nature contra até IV 31, 252 EVs e Nature a favor.</p>
    </div>
  )
}

/**
 * A linha do tempo da evolução: as etapas uma embaixo da outra, com a
 * condição de cada evolução (nível, item, troca...) e o Pokémon aberto em
 * destaque; tudo entra em sequência, de cima para baixo.
 */
function EvolutionTab({ species, onSelect }) {
  const stages = useMemo(() => evoStages(species.evolution), [species.evolution])
  if (species.evolution.length === 0) return <p className="py-10 text-center text-muted">Este Pokémon não evolui.</p>
  return (
    <div className="py-2" data-testid="evolution-timeline">
      {stages.map((stage, i) => (
        <div key={i}>
          {i > 0 && <div className="evo-line mx-auto h-6 w-0.5 rounded bg-line" style={{ animationDelay: `${i * 260 - 120}ms` }} />}
          <p className="evo-in mb-1 text-center text-[10px] font-bold tracking-widest text-muted uppercase" style={{ animationDelay: `${i * 260}ms` }}>
            {t('Etapa {0}').replace('{0}', i + 1)}
          </p>
          <div className="flex flex-wrap justify-center gap-3">
            {stage.map(({ p, cond }, j) => {
              const current = p.id === species.id
              return (
                <div key={p.id} className="evo-in flex w-28 flex-col items-center gap-1" style={{ animationDelay: `${i * 260 + j * 70}ms` }}>
                  {cond && (
                    <span className="flex items-center gap-1 rounded-full bg-surface px-2 py-0.5 text-[11px] font-semibold" data-testid="evo-condition">
                      {cond.item ? <img src={spriteUrl(`items/${cond.item}.png`)} alt="" className="h-5 w-5 [image-rendering:pixelated]" onError={(e) => { e.currentTarget.style.display = 'none' }} /> : <span>{cond.icon}</span>}
                      <span data-no-translate={Boolean(cond.item)}>{cond.item ? cond.text : t(cond.text).replace('{0}', cond.level)}</span>
                    </span>
                  )}
                  <button
                    type="button"
                    onClick={() => onSelect(p.id)}
                    className={`flex w-full cursor-pointer flex-col items-center rounded-2xl border p-2 transition hover:-translate-y-0.5 ${current ? 'evo-current border-transparent bg-[#ef3b36]/10 ring-2 ring-[#ef3b36]' : 'border-line bg-surface hover:border-text/20'}`}
                  >
                    <Sprite path={p.sprite} box={p.box} className="w-20" />
                    <span className="text-xs font-bold" data-no-translate>{capitalize(p.name)}</span>
                  </button>
                </div>
              )
            })}
          </div>
        </div>
      ))}
    </div>
  )
}

const METHODS = [
  ['level-up', 'Nível'],
  ['machine', 'TM'],
  ['tutor', 'Tutor'],
  ['egg', 'Ovo'],
]

function MovesTab({ form, onMove }) {
  const [moves, setMoves] = useState(null)
  const [method, setMethod] = useState('level-up')
  useEffect(() => {
    getMoves().then(setMoves)
  }, [])

  const list = useMemo(() => {
    const isGmax = form.name.includes('gmax')
    const seen = new Map()
    for (const [name, m, level] of form.moves) {
      if (isGmax ? !name.includes('gmax') : m !== method || (m === 'level-up' && level === 0)) continue
      seen.set(name, Math.max(level, seen.get(name) ?? 0))
    }
    return [...seen.entries()].sort((a, b) => a[1] - b[1] || a[0].localeCompare(b[0]))
  }, [form, method])

  if (!moves) return <Loader size={50} />
  return (
    <div>
      {!form.name.includes('gmax') && (
        <div className="mb-3 flex gap-2">
          {METHODS.map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => setMethod(key)}
              className={`cursor-pointer rounded-full px-3 py-1 text-xs font-bold transition ${method === key ? 'bg-text text-bg' : 'bg-surface text-muted hover:text-text'}`}
            >
              {label}
            </button>
          ))}
        </div>
      )}
      {list.length === 0 && <p className="py-10 text-center text-muted">Nenhum golpe para mostrar.</p>}
      <div className="space-y-2">
        {list.map(([name, level]) => {
          const move = moves[name]
          if (!move) return null
          return (
            <m.button
              key={name}
              type="button"
              onClick={() => onMove(name)}
              whileHover={{ scale: 1.015 }}
              className="flex w-full cursor-pointer items-center gap-3 rounded-2xl border border-line bg-surface px-4 py-3 text-left"
            >
              <div className="min-w-0 flex-1">
                <div className="font-bold">{prettyName(name)}</div>
                <div className="mt-1 flex items-center gap-2">
                  <TypeBadge type={move.type} small />
                  <CategoryIcon category={move.category} />
                </div>
              </div>
              {method === 'level-up' && level > 0 && <span className="text-sm text-muted">Lvl {level}</span>}
              <Icon name="right" className="text-muted" />
            </m.button>
          )
        })}
      </div>
    </div>
  )
}
