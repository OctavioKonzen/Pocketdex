import { enterLandscape, leaveLandscape } from '../lib/phoneLandscape.js'
import {simulatorDispose} from '../lib/battleSimulator'
// Batalha por turnos (como nos jogos de GBA), igual ao app
// (turn_battle_screen.dart): seu time contra o time de um amigo (ou um time
// aleatório), com o computador jogando pelo outro lado. O motor fica em
// lib/turnBattle.js e os Pokémon são montados em lib/battleSetup.js.

import { createContext, forwardRef, useContext, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import PokeIcon from '../components/PokeIcon'
import { Button, Empty, Icon, Modal, PageHeader, TypeBadge } from '../components/ui'
import { addRaidHit, getDefense, saveDuel, saveWeekly, teamsOf, useAuth, watchRanking } from '../lib/auth'
import { raidAfterFight, raidDamage, raidMember } from '../lib/raid'
import { battleHitter, battleMons, leaderTeam, randomTeam } from '../lib/battleSetup'
import { friendsOnly, useFriends } from '../lib/friends'
import { getFxAnchors, getGymLeaders, getMoveAnims, getMoveFx, getMoves, getTypes, shinyPath, spriteUrl } from '../lib/data'
import { FX_SCALE, STATUS_TEXT_SCENE, ballBits, fxForMove, fxKey, fxScene, fxStage } from '../lib/battleFx'
import { HAND_MOVES } from '../lib/battleFxMoves'
import { canPlayFx, measureStage, runFx } from '../lib/fxRun'
import { addHallOfFame, badgesNeeded, badgesOf, leagueOpen, leagueOrder, musicOf, regionGyms, regionOf, streakResult, winBadge } from '../lib/gymChallenge'
import { language, localText, t } from '../lib/i18n'
import { fast, toggleBattleSpeed, useBattleAnimationSpeed, useBattleSpeed } from '../lib/battleSpeed'
import { useRunTakeover } from '../lib/runGuard'
import { winDailyBattle } from '../lib/dailyBattle'
import { seededRandom, weekKey } from '../lib/league'
import { scoreToTurns, turnsToScore, weeklyBest, weeklyRandom, weeklyWin } from '../lib/weeklyBattle'
import { ruleOfWeek, ruleWin, ruleWins } from '../lib/ruleBattle'
import { ALL_TYPES, damageTaken, prettyName, typeColor } from '../lib/pokemon'
import { usePokemonIndex } from '../lib/pokemonIndex'
import { useStore } from '../lib/store'
import { usePrefs } from '../lib/prefs'
import { teamMembers } from '../lib/teamBattle'
import { fxPlan, moveAnim, SELF_KINDS } from '../lib/moveAnim'
import { GROUND_WEATHER, paintWeatherGround } from '../lib/weatherGround'
import { active, critChance, damageRange, fieldConditions, monDetails, lockedMove, canGimmick, canUseItem, effectLabel, forfeit, HEAL_SHARE, ITEMS, lineOf, MAX_MOVES, maxPower, moveEffect, newBattle, playTurn, replace, replayActions, shiftSwitch, fieldLines, startBattle, STAT_NAMES, switchMatchup, usableMoves, weaknesses, Z_MOVES, zPower } from '../lib/turnBattle'
import Sprite, { pixelRatio } from '../components/Sprite'
import BwBag from '../components/BwBag'
import BwParty from '../components/BwParty'
import BwSummary, { summaryOf } from '../components/BwSummary'
import { BattleBackground, battleScale, battleScene, farPerson, foeBottom, GYM_AMBIENCE, MapAmbience, nearPerson, PlatformBase, sceneOfBoss, shadowAlpha } from '../components/BattleScene'
import { TrainerBack, TrainerSprite } from '../components/Trainer'
import { genericTrainer, isPairTrainer, pairTrainer, randomTrainer, trainerPersona, useMyTrainer, useTrainers } from '../lib/trainers'
import { battleRecord } from '../lib/battleLog'
import { battleAnalysis } from '../lib/battleAnalysis'
import { isPlaying, lowHpAlarm, musicSpeed, playCry, playSound, soundOf, startMusic, stopMusic, syncedStart } from '../lib/battleSound'
import { emotePixels, EMOTES, isLastStand, LAST_STAND_SPEED, morphPixels, REACT_MS, trainerMood } from '../lib/battleJuice.js'
import { buzz } from '../lib/uiFeedback'
import {simulatorRecommend, simulatorTargets, simulatorTurn} from '../lib/battleSimulator'
import {newPartyBattle, playPartyTurn, describeEvents} from '../lib/partyBattle'
import { FactoryHub, FactoryScreen, factoryDataNow, saveFactory } from '../components/FactoryPanels'
import { expBarOf, factoryAfter, factoryBattle, factoryFoe } from '../lib/factoryBattle'
import { battleMusic, bossCity, endRun, escapeRope, factoryOf, sceneLines, sceneRegion, winFloor } from '../lib/factoryRun'
import { getFactoryData } from '../lib/data'

const CARD = 'rounded-2xl bg-card p-5 shadow'
const SELECT = 'w-full rounded-xl bg-surface px-3 py-2.5 outline-none focus:ring-2 focus:ring-sky-400'
const RANDOM = '__random__'
// Adversário 'gym:<id>': um líder, Elite dos Quatro ou campeão (gym_leaders.json).
const GYM = 'gym:'
// Torre (sequência de vitórias com o seu time, lib/gymChallenge.js) e Battle Factory
// (subir andares com um inicial, lib/factoryRun.js).
const TOWER = '__tower__'
const FACTORY = '__factory__'
// Desafio semanal: o mesmo time para todos (lib/weeklyBattle.js).
const WEEKLY = '__weekly__'
// Desafio com regra: uma regra nova toda semana (lib/ruleBattle.js).
const RULE = '__rule__'
// O time de defesa do amigo na lista dos times dele (duelo assíncrono).
const DEFENSE = '__defense__'
/** Na sequência, a partir da 4ª batalha o computador usa sets competitivos. */
const streakDifficulty = (wins, difficulty) => (wins >= 3 ? 'hard' : difficulty)
const KIND_LABEL = { gym: 'Líder de Ginásio', elite: 'Elite dos Quatro', champion: 'Campeão', kahuna: 'Kahuna' }
const STEP_MS = 1100
/** Quanto o texto fica na tela (a velocidade do texto das Configurações). Igual ao app. */
const TEXT_FACTOR = { slow: 1.6, normal: 1, fast: 0.55 }
/** O símbolo de cada status (na dupla e na tripla, subindo em cima dele). Igual ao app. */
const STATUS_EMOJI = { brn: '🔥', psn: '💜', par: '⚡', slp: '💤', frz: '❄️', cnf: '💫' }
/** O status em cima do Pokémon (dupla e tripla): o símbolo sobe em leque e some. */
function StatusBurst({ emoji }) {
  return (
    <div className="pointer-events-none absolute inset-0 z-20" data-testid="status-burst">
      {[0, 1, 2, 3, 4].map((k) => <span key={k} className="status-rise absolute text-2xl" style={{ left: `${15 + k * 17}%`, top: '50%', animationDelay: `${k * 60}ms` }}>{emoji}</span>)}
    </div>
  )
}

const STAT_LABELS = new Set(Object.values(STAT_NAMES))
/** No selvagem, como no Black & White: "Fulano selvagem desmaiou!" (não "inimigo"). Igual ao app. */
const WILD_LINES = { fainted: '{0} selvagem desmaiou!' }
const format = (event, wild = false) => {
  const [base, args] = lineOf(event)
  const line = wild && event.args?.[0]?.side === 1 && WILD_LINES[event.key] ? WILD_LINES[event.key] : base
  // Nomes dos atributos (Ataque, Defesa...) também são traduzidos.
  return args.reduce((text, arg, i) => text.replace(`{${i}}`, STAT_LABELS.has(arg) ? t(arg) : arg), t(line))
}

function TeamLine({ team }) {
  return (
    <div className="flex items-center gap-1">
      {teamMembers(team).map((m, i) => (
        <PokeIcon key={i} id={m.id} shiny={Boolean(m.set?.shiny)} className="h-9 w-9" />
      ))}
    </div>
  )
}

/** Escolher o seu time e o do adversário. */
/** O líder escolhido: o treinador e o time (todos no nível 50, já evoluídos). */
function LeaderCard({ leader }) {
  const trainers = useTrainers()
  const trainer = trainers?.find((x) => x.id === leader.trainer)
  return (
    <div className="flex items-center gap-3 rounded-2xl bg-bg p-3" data-testid="leader-card">
      {trainer && <TrainerSprite trainer={trainer} box={84} />}
      <div className="min-w-0">
        <p className="font-black" data-no-translate>{leader.name}</p>
        <p className="text-xs text-muted">{t(KIND_LABEL[leader.kind])}{leader.type ? ` · ` : ''}{leader.type && <TypeBadge type={leader.type} small />}</p>
        <div className="mt-1 flex flex-wrap gap-1">
          {leader.team.map((id, i) => (
            <PokeIcon key={i} id={id} className="h-10 w-10" />
          ))}
        </div>
        <p className="text-[11px] text-muted">Time original, já evoluído, todos no nível 50.</p>
      </div>
    </div>
  )
}

/** Torre de Batalha: como funciona e o seu recorde. */
function StreakCard({ kind }) {
  const best = useStore((s) => s.league?.[kind]?.best ?? 0)
  return (
    <div className="rounded-2xl bg-bg p-3 text-sm" data-testid="streak-card">
      <p className="font-black">{`🗼 ${t('Torre de Batalha')}`}</p>
      <p className="text-muted">
        {t('Seu time contra adversários aleatórios em sequência; a partir da 4ª vitória eles usam sets competitivos. Perdeu, a sequência acaba.')}
      </p>
      <p className="mt-1 font-bold">{t('Recorde: {0} vitórias seguidas').replace('{0}', best)}</p>
    </div>
  )
}

/** Desafio semanal: o time da semana e o ranking de quem venceu em menos turnos. */
function WeeklyBattleCard({ team }) {
  const week = weekKey()
  const best = useStore((s) => weeklyBest(s.league, week))
  const user = useAuth((a) => a.user)
  const [list, setList] = useState([])
  useEffect(() => {
    if (!user) return undefined
    let stop = null, live = true
    watchRanking(10, 'battle', week, (rows) => live && setList(rows), () => {}).then((s) => (live ? (stop = s) : s?.()))
    return () => { live = false; stop?.() }
  }, [user, week])
  return (
    <div className="space-y-2 rounded-2xl bg-bg p-3 text-sm" data-testid="weekly-battle">
      <p className="font-black">🏆 {t('Desafio semanal')}</p>
      <p className="text-muted">{t('Todo mundo enfrenta o mesmo time nesta semana, com sets competitivos. Vença com um dos seus times no menor número de turnos.')}</p>
      <div className="flex flex-wrap gap-1" data-testid="weekly-foes">
        {team ? team.map((m, i) => <PokeIcon key={i} id={m.id} className="h-12 w-12" />) : <span className="text-muted">...</span>}
      </div>
      {best != null && <p className="font-bold">{t('Seu recorde: {0} turnos').replace('{0}', best)}</p>}
      {user ? (
        <ol className="space-y-0.5 text-xs" data-testid="weekly-ranking">
          {list.map((row, k) => (
            <li key={row.uid} className={`flex justify-between rounded px-2 py-0.5 ${row.uid === user.uid ? 'bg-amber-500/15 font-bold' : 'bg-card'}`}>
              <span data-no-translate>{k + 1}. {row.name}</span>
              <span>{t('{0} turnos').replace('{0}', scoreToTurns(row.score))}</span>
            </li>
          ))}
          {!list.length && <li className="text-muted">{t('Ninguém venceu ainda nesta semana.')}</li>}
        </ol>
      ) : (
        <p className="text-xs text-muted">{t('Entre na conta para aparecer no ranking.')}</p>
      )}
    </div>
  )
}

/** O texto da regra (com o tipo ou a geração). */
const ruleText = (rule) => t(rule.label).replace('{0}', rule.arg ? (rule.key.startsWith('type:') ? rule.arg[0].toUpperCase() + rule.arg.slice(1) : rule.arg) : '')

/** Desafio com regra: a regra da semana e as suas vitórias nela. */
function RuleCard({ rule, misfit }) {
  const wins = useStore((s) => ruleWins(s.league))
  return (
    <div className="space-y-1 rounded-2xl bg-bg p-3 text-sm" data-testid="rule-battle">
      <p className="font-black">📜 {t('Regra da semana')}</p>
      <p className="flex items-center gap-2 text-base font-bold" data-testid="rule-text">
        {rule.key.startsWith('type:') && <TypeBadge type={rule.arg} small />}
        {ruleText(rule)}
      </p>
      <p className="text-muted">{t('O seu time e o do adversário seguem a regra. Use um time seu que siga a regra ou um sorteado dentro dela. Toda segunda-feira a regra muda.')}</p>
      {misfit && <p className="font-bold text-amber-500">⚠️ {t('Esse time não segue a regra: {0}.').replace('{0}', misfit)}</p>}
      <p className="font-bold">{t('Vitórias nesta semana: {0}').replace('{0}', wins)}</p>
    </div>
  )
}

/** A região do líder: as insígnias e a Liga (liberada com as insígnias). */
function RegionProgress({ region, busy, ready, onLeague }) {
  const league = useStore((s) => s.league)
  const have = badgesOf(league, region)
  const open = leagueOpen(league, region)
  const order = leagueOrder(region)
  const halls = (league?.hall ?? []).filter((h) => h.region === region.region).length
  return (
    <div className="space-y-2 rounded-2xl bg-bg p-3" data-testid="region-progress">
      <p className="text-sm font-bold">
        {t('Insígnias de {0}').replace('{0}', region.region)}: {have.length}/{badgesNeeded(region)}
        {halls > 0 && <span className="ml-2 text-amber-500">🏆 ×{halls}</span>}
      </p>
      <div className="flex flex-wrap gap-1.5">
        {regionGyms(region).map((l) => (
          <span
            key={l.id}
            title={l.name}
            data-badge={have.includes(l.id) ? 'on' : 'off'}
            className="grid h-7 w-7 place-items-center rounded-full text-[10px] font-black text-white"
            style={{ background: have.includes(l.id) ? typeColor(l.type) : '#64748b55', boxShadow: have.includes(l.id) ? '0 0 0 2px #fbbf24' : 'none' }}
          >
            {have.includes(l.id) ? '★' : ''}
          </span>
        ))}
      </div>
      <Button color="linear-gradient(90deg,#F59E0B,#DC2626)" disabled={!open || busy || !ready || !order.length} onClick={() => onLeague(order[0], region)}>
        🏆 {t('Desafiar a Liga de {0}').replace('{0}', region.region)}
      </Button>
      <p className="text-xs text-muted">
        {open
          ? t('Elite dos Quatro e Campeão em sequência ({0} batalhas). Perdeu, recomeça.').replace('{0}', order.length)
          : t('Vença os líderes de ginásio para ganhar as insígnias e liberar a Liga.')}
      </p>
    </div>
  )
}

function Setup({ onStart, onFactory, onFactoryRun, duel = null }) {
  const teams = useStore((s) => s.teams)
  const list = useFriends((s) => s.list)
  const friends = useMemo(() => friendsOnly(list), [list])
  const myTeams = teams.filter((x) => teamMembers(x).length)
  const [mine, setMine] = useState(RANDOM)
  const [friend, setFriend] = useState(RANDOM)
  // A página troca o texto de cima: na Battle Factory não há nível máximo.
  useEffect(() => onFactory?.(friend === FACTORY), [friend, onFactory])
  const [friendTeams, setFriendTeams] = useState([])
  const [theirs, setTheirs] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [count, setCount] = useState(1)
  const [difficulty, setDifficulty] = useState('normal')
  const [npcPartner, setNpcPartner] = useState(false)
  // Prévia dos times (como no Showdown): os dois times e você escolhe quem começa.
  const [preview, setPreview] = useState(null) // {a, b, random, foeName, foeTrainer}
  const [regions, setRegions] = useState([])
  useEffect(() => {
    getGymLeaders().then(setRegions).catch(() => setRegions([]))
  }, [])
  const streak = friend === TOWER ? 'tower' : null
  const weekly = friend === WEEKLY
  const ruled = friend === RULE
  const rule = useMemo(() => ruleOfWeek(), [])
  const byIdIndex = usePokemonIndex()
  // O time da semana (o mesmo sorteio para todos).
  const [weeklyTeam, setWeeklyTeam] = useState(null)
  useEffect(() => {
    if (!weekly || weeklyTeam) return
    randomTeam(weeklyRandom(), 'hard').then(setWeeklyTeam).catch(() => {})
  }, [weekly, weeklyTeam])
  const leader = friend.startsWith(GYM) ? regions.flatMap((r) => r.leaders).find((l) => l.id === friend.slice(GYM.length)) : null

  const pickFriend = (uid) => {
    setFriend(uid)
    setTheirs('')
    setFriendTeams(null)
    if (uid === RANDOM || uid === TOWER || uid === FACTORY || uid === WEEKLY || uid === RULE || uid.startsWith(GYM)) setFriendTeams([])
    if (uid === RULE) setCount(1)
    if (uid === WEEKLY) {
      setCount(1)
      if (mine === RANDOM && myTeams[0]) setMine(myTeams[0].id)
    }
    // O time de defesa do amigo (duelo assíncrono) vem primeiro.
    else
      Promise.all([teamsOf(uid), getDefense(uid).catch(() => null)])
        .then(([x, defense]) => {
          const teams = x.filter((y) => teamMembers(y).length)
          setFriendTeams(defense && teamMembers(defense).length ? [{ ...defense, id: DEFENSE, name: `🛡️ ${t('Defesa')}: ${defense.teamName}`, defense: true }, ...teams] : teams)
          if (defense && teamMembers(defense).length) setTheirs(DEFENSE)
        })
        .catch(() => setFriendTeams([]))
  }
  // Vindo do perfil de um amigo (⚔️ Atacar): já escolhe ele, com o time de defesa dele.
  const dueled = useRef(false)
  useEffect(() => {
    if (!duel || dueled.current || !friends.some((f) => f.uid === duel)) return
    dueled.current = true
    pickFriend(duel)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [duel, friends])
  const myTeam = myTeams.find((x) => x.id === mine)
  const theirTeam = friendTeams?.find((x) => x.id === theirs)
  // Desafio com regra: os do seu time que não seguem a regra.
  const misfit = ruled && myTeam && byIdIndex
    ? teamMembers(myTeam).map((m) => byIdIndex.get(m.id)).filter((p) => p && !rule.fits(p)).map((p) => prettyName(p.name)).join(', ')
    : ''
  const ready = weekly
    ? Boolean(myTeam)
    : ruled
    ? mine === RANDOM || (Boolean(myTeam) && !misfit)
    : (mine === RANDOM || myTeam && teamMembers(myTeam).length >= (npcPartner ? 1 : count)) && (friend === RANDOM || streak || leader || theirTeam && teamMembers(theirTeam).length >= count)
  // pick: o líder (ou null); challenge: {kind: 'gym' | 'league', ...} para a jornada (lib/gymChallenge.js).
  const start = async (pick = leader, challenge = pick ? { kind: 'gym', leader: pick.id, difficulty } : streak ? { kind: streak, wins: 0, difficulty } : weekly ? { kind: 'weekly', week: weekKey() } : ruled ? { kind: 'rule', week: weekKey(), rule: rule.key, difficulty } : theirTeam?.defense ? { kind: 'duel', owner: friend } : null) => {
    setBusy(true)
    setError('')
    try {
    const seed = Math.floor(Math.random() * 2 ** 31)
    // Desafio semanal: o mesmo sorteio para todos (o time e a batalha).
    const random = weekly ? weeklyRandom(challenge.week) : seededRandom(seed)
    const foeName = pick ? pick.name : friend === RANDOM ? '' : friends.find((f) => f.uid === friend)?.name ?? ''
    const foeTrainer = pick?.trainer ?? null
    // Torre: o seu time contra um aleatório.
    const ma = mine === RANDOM ? await randomTeam(random, difficulty, ruled ? rule.fits : null) : teamMembers(myTeam)
    const mb = pick ? await leaderTeam(pick, random, difficulty) : weekly ? await randomTeam(random, 'hard') : ruled ? await randomTeam(random, difficulty, rule.fits) : friend === RANDOM || streak ? await randomTeam(random, difficulty) : teamMembers(theirTeam)
    if (streak) useStore.getState().updateLeague((l) => ({ ...l, [streak]: { ...l[streak], streak: 0 } }))
    const [a, b] = await Promise.all([battleMons(ma), battleMons(mb)])
    if (a.length && b.length) {
      if (count === 1 || challenge?.kind === 'league' || streak || weekly || ruled) setPreview({ a, b, ma: ma.slice(0, a.length), mb: mb.slice(0, b.length), random, foeName, foeTrainer, challenge })
      else {
        const rosters = {me:a,npc3:b}
        const own = Array.from({length:count},(_,i) => i && npcPartner ? `npc${i}` : 'me')
        for (const uid of own.filter(x => x !== 'me')) rosters[uid] = await battleMons(await randomTeam(random, difficulty))
        onStart(newPartyBattle(rosters,[...own,...Array(count).fill('npc3')],count,random),foeName,foeTrainer)
      }
    }
    } catch(e) {setError(e.message || 'Não foi possível iniciar a batalha. Tente novamente.')}
    finally {setBusy(false)}
  }

  if (preview) {
    const lead = (i) => {
      const first = (list) => [list[i], ...list.filter((_, j) => j !== i)]
      setPreview(null)
      // A batalha com a sua própria semente: o replay refaz tudo igual (lib/battleLog.js).
      const seed = Math.floor(preview.random() * 2 ** 31)
      const battle = newBattle(first(preview.a), preview.b, seededRandom(seed), { ai: difficulty === 'easy' && !weekly ? 'easy' : 'normal', seed })
      battle.members = { mine: first(preview.ma), theirs: preview.mb }
      onStart(battle, preview.foeName, preview.foeTrainer, preview.challenge)
    }
    return (
      <section className={`${CARD} space-y-4`} data-testid="team-preview">
        <h2 className="text-lg font-black">Prévia dos times</h2>
        <div>
          <p className="mb-2 text-sm font-semibold text-muted">{preview.foeName ? t('Time de {0}').replace('{0}', preview.foeName) : t('Time do adversário')}</p>
          <div className="flex flex-wrap gap-2">
            {preview.b.map((m, i) => (
              <span key={i} className="flex flex-col items-center rounded-xl bg-bg p-1.5" title={m.name}>
                <PokeIcon id={m.id} shiny={m.shiny} className="h-12 w-12" />
                <span className="text-[11px] font-bold" data-no-translate>{m.name}</span>
              </span>
            ))}
          </div>
        </div>
        <div>
          <p className="mb-2 text-sm font-semibold text-muted">Escolha quem começa</p>
          <div className="grid grid-cols-3 gap-2 sm:grid-cols-6">
            {preview.a.map((m, i) => (
              <button
                key={i}
                type="button"
                onClick={() => lead(i)}
                data-testid={`lead-${i}`}
                className="flex cursor-pointer flex-col items-center rounded-xl bg-bg p-2 ring-2 ring-transparent transition hover:ring-red-500"
              >
                <PokeIcon id={m.id} shiny={m.shiny} className="h-14 w-14" />
                <span className="text-xs font-bold" data-no-translate>{m.name}</span>
                <span className="mt-1 flex flex-wrap justify-center gap-0.5">{m.types.map((type) => <TypeBadge key={type} type={type} small />)}</span>
              </button>
            ))}
          </div>
        </div>
        <Button color="#64748b" onClick={() => setPreview(null)}>Voltar</Button>
      </section>
    )
  }

  const foeKind = friend === RANDOM ? 'random' : friend === TOWER ? 'tower' : friend === FACTORY ? 'factory' : weekly ? 'weekly' : ruled ? 'rule' : friend.startsWith(GYM) ? 'gym' : 'friend'
  const foeOptions = [
    { key: 'random', label: 'Time aleatório', hint: 'Um time sorteado', pokemon: 201, value: RANDOM, color: '#64748b' },
    { key: 'tower', label: 'Torre de Batalha', hint: 'Vitórias seguidas', pokemon: 376, value: TOWER, color: '#38bdf8' },
    { key: 'factory', label: 'Pokelike', hint: 'Suba andares com um inicial', pokemon: 133, value: FACTORY, color: '#f59e0b' },
    { key: 'gym', label: 'Líderes e campeões', hint: 'Insígnias e a Liga', pokemon: 95, value: regions[0]?.leaders[0] ? GYM + regions[0].leaders[0].id : null, color: '#ef4444' },
    { key: 'weekly', label: 'Desafio semanal', hint: 'O mesmo time para todos', pokemon: 445, value: WEEKLY, color: '#eab308' },
  ]

  return (
    <section className="space-y-5">
      {error && <p role="alert" className="text-red-400">{error}</p>}
      <div className={CARD}>
        <h2 className="font-display mb-3 text-lg font-semibold">Contra quem?</h2>
        <div className="grid grid-cols-2 gap-3 sm:grid-cols-4 xl:grid-cols-7">
          {foeOptions.map((o) => {
            const on = foeKind === o.key
            return (
              <button
                key={o.key}
                type="button"
                data-testid={`foe-${o.key}`}
                aria-pressed={on}
                disabled={!o.value}
                onClick={() => !on && pickFriend(o.value)}
                className={`group relative flex cursor-pointer flex-col items-center gap-1 rounded-2xl border bg-surface px-2 pt-2 pb-3 text-center transition disabled:cursor-not-allowed disabled:opacity-40 ${on ? '' : 'border-line hover:border-text/20'}`}
                style={on ? { borderColor: o.color, boxShadow: `0 0 0 1px ${o.color}`, background: `${o.color}14` } : undefined}
              >
                <PokeIcon id={o.pokemon} fill={0.95} align="bottom" className="h-20 w-20 transition-transform group-hover:scale-105" />
                <span className="text-sm font-bold">{t(o.label)}</span>
                <span className="text-xs leading-tight text-muted">{t(o.hint)}</span>
              </button>
            )
          })}
        </div>
        {foeKind === 'gym' && (
          <label className="mt-4 block space-y-1.5">
            <span className="text-sm font-semibold text-muted">Adversário</span>
            <select aria-label="Adversário" value={friend} onChange={(e) => pickFriend(e.target.value)} className={SELECT} data-no-translate>
              {regions.map((r) => (
                <optgroup key={r.region} label={r.region}>
                  {r.leaders.map((l) => (
                    <option key={l.id} value={GYM + l.id}>
                      {`${l.name} · ${t(KIND_LABEL[l.kind])}${l.type ? ` (${l.type})` : ''}`}
                    </option>
                  ))}
                </optgroup>
              ))}
            </select>
          </label>
        )}
        {foeKind === 'friend' && (
          <label className="mt-4 block space-y-1.5">
            <span className="text-sm font-semibold text-muted">Adversário</span>
            <select aria-label="Adversário" value={friend} onChange={(e) => pickFriend(e.target.value)} className={SELECT} data-no-translate>
              {friends.map((f) => (
                <option key={f.uid} value={f.uid}>
                  {f.name}
                </option>
              ))}
            </select>
          </label>
        )}
        {friend === FACTORY && <div className="mt-4"><FactoryHub onContinue={onFactoryRun} busy={busy} /></div>}
        {leader && <div className="mt-4"><LeaderCard leader={leader} /></div>}
        {streak && <div className="mt-4"><StreakCard kind={streak} /></div>}
        {weekly && <div className="mt-4"><WeeklyBattleCard team={weeklyTeam} /></div>}
        {ruled && <div className="mt-4"><RuleCard rule={rule} misfit={misfit} /></div>}
        {leader && regionOf(regions, leader.id) && (
          <div className="mt-4">
            <RegionProgress region={regionOf(regions, leader.id)} busy={busy} ready={mine === RANDOM || Boolean(myTeam)} onLeague={(first, region) => start(first, { kind: 'league', region: region.region, step: 0, difficulty })} />
          </div>
        )}
        {foeKind === 'friend' &&
          (friendTeams === null ? (
            <p className="mt-4 text-sm text-muted">...</p>
          ) : !friendTeams.length ? (
            <p className="mt-4 text-sm text-muted">Esse amigo ainda não montou nenhum time.</p>
          ) : (
            <label className="mt-4 block space-y-1.5">
              <span className="text-sm font-semibold text-muted">Time do amigo</span>
              <select aria-label="Time do amigo" value={theirs} onChange={(e) => setTheirs(e.target.value)} className={SELECT}>
                <option value="">Escolha…</option>
                {friendTeams.map((x) => (
                  <option key={x.id} value={x.id}>
                    {x.name}
                  </option>
                ))}
              </select>
              {theirTeam && <TeamLine team={theirTeam} />}
            </label>
          ))}
      </div>

      {friend !== FACTORY && (
        <div className={`${CARD} grid gap-5 md:grid-cols-2`}>
          <div className="space-y-2">
            <h2 className="font-display text-lg font-semibold">Formato</h2>
            <div role="radiogroup" aria-label="Formato" className="grid grid-cols-3 gap-2">
              {(weekly || ruled ? [[1, 'Individual']] : [[1, 'Individual'], [2, 'Dupla'], [3, 'Tripla']]).map(([n, label]) => (
                <button
                  key={n}
                  type="button"
                  role="radio"
                  aria-checked={count === n}
                  onClick={() => setCount(n)}
                  className={`flex cursor-pointer flex-col items-center gap-1 rounded-xl border py-2.5 text-sm font-bold transition ${count === n ? 'border-[#ef3b36] bg-[#ef3b36]/10 text-text' : 'border-line bg-surface text-muted hover:text-text'}`}
                >
                  <span className="flex gap-0.5">{Array.from({ length: n }, (_, i) => <Icon key={i} name="pokeball" size={14} />)}</span>
                  {t(label)}
                </button>
              ))}
            </div>
            {count > 1 && (
              <label className="flex items-center gap-2 pt-1 text-sm text-muted">
                <input type="checkbox" checked={npcPartner} onChange={(e) => setNpcPartner(e.target.checked)} />
                Jogar com parceiros NPC (desmarcado: você controla todos)
              </label>
            )}
          </div>
          <label className="block space-y-2">
            <h2 className="font-display text-lg font-semibold">Seu time</h2>
            <select aria-label="Seu time" value={mine} onChange={(e) => setMine(e.target.value)} className={SELECT}>
              {weekly ? <option value={RANDOM} disabled>{t('Escolha…')}</option> : ruled ? <option value={RANDOM}>🎲 {t('Time sorteado dentro da regra')}</option> : <option value={RANDOM}>🎲 Time aleatório</option>}
              {myTeams.map((x) => (
                <option key={x.id} value={x.id}>
                  {x.name}
                </option>
              ))}
            </select>
            {myTeam && <TeamLine team={myTeam} />}
            {weekly && !myTeam && <p className="text-xs text-muted">{t('Escolha um dos seus times (o aleatório não vale no desafio).')}</p>}
          </label>
          {(friend === RANDOM || streak || leader || ruled || npcPartner) && (
            <div className="space-y-2 md:col-span-2">
              <h2 className="font-display text-lg font-semibold">Dificuldade dos NPCs</h2>
              <div role="radiogroup" aria-label="Dificuldade dos NPCs" className="grid gap-2 sm:grid-cols-3">
                {[['easy', 'Fácil', 'Ataca ao acaso, sem trocas nem itens', '#22c55e'], ['normal', 'Normal', 'IVs e EVs aleatórios', '#38bdf8'], ['hard', 'Difícil', 'Sets competitivos', '#ef4444']].map(([key, label, hint, color]) => (
                  <button
                    key={key}
                    type="button"
                    role="radio"
                    aria-checked={difficulty === key}
                    onClick={() => setDifficulty(key)}
                    className={`cursor-pointer rounded-xl border px-3 py-2.5 text-left transition ${difficulty === key ? '' : 'border-line bg-surface hover:border-text/20'}`}
                    style={difficulty === key ? { borderColor: color, background: `${color}14` } : undefined}
                  >
                    <span className="flex items-center gap-2 text-sm font-bold"><span className="h-2 w-2 rounded-full" style={{ background: color }} />{t(label)}</span>
                    <span className="mt-0.5 block text-xs text-muted">{t(hint)}</span>
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      )}
      {friend !== FACTORY && (
        <div className="space-y-2">
          <Button color="linear-gradient(90deg,#DC2626,#9333EA)" className="w-full py-3.5 text-lg" disabled={busy || !ready} onClick={() => start()}>
            {busy ? 'Preparando...' : '⚔️ Começar batalha'}
          </Button>
          <p className="text-center text-xs text-muted">
            O computador joga pelo adversário. Golpes com PP, precisão, prioridade, crítico, status, mudanças de atributo e clima.
          </p>
        </div>
      )}
    </section>
  )
}

function HpBar({ hp, max, bw = false }) {
  const pct = Math.max(0, Math.min(100, (hp / max) * 100))
  const color = pct > 50 ? '#22c55e' : pct > 20 ? '#eab308' : '#ef4444'
  if (bw) {
    // Como no Black & White: "HP" num selo e a barra fina em cima do fundo escuro.
    return (
      <div className="flex items-center" data-testid="hp-bar">
        <span className="rounded-l-sm bg-[#f8b830] px-1 text-[9px] leading-[11px] font-black text-[#5a3a00]">HP</span>
        <div className="h-[7px] flex-1 overflow-hidden rounded-r-sm border border-[#202020] bg-[#384838]">
          <div className="h-full transition-[width] duration-700 ease-out" style={{ width: `${pct}%`, background: `linear-gradient(${color} 60%, rgba(0,0,0,.25) 60%)`, backgroundColor: color }} />
        </div>
      </div>
    )
  }
  return (
    <div className="flex items-center gap-1.5">
      <span className="text-[10px] font-black text-amber-600">HP</span>
      <div className="h-2 flex-1 overflow-hidden rounded-sm border border-slate-700 bg-slate-700">
        <div className="h-full rounded-full transition-[width] duration-700 ease-out" style={{ width: `${pct}%`, background: color }} />
      </div>
    </div>
  )
}

/** A barra de XP (azul, embaixo da vida, só no seu), como nos jogos. */
function ExpBar({ value }) {
  return (
    <div className="mt-0.5 flex items-center" data-testid="exp-bar">
      <span className="pr-1 text-[8px] leading-[9px] font-black text-[#7ec8ff]">EXP</span>
      <div className="h-[4px] flex-1 overflow-hidden rounded-sm bg-[#202830]">
        <div className="h-full bg-[#38a8f8] transition-[width] duration-1000 ease-out" style={{ width: `${Math.round(value * 100)}%` }} />
      </div>
    </div>
  )
}

/** Selo do status, como no Showdown. */
/** Selo dos estágios de atributo (Swords Dance: Atq +2, +4... até +6). */
const BOOST_SHORT = { atk: 'Atq', def: 'Def', spa: 'AtE', spd: 'DfE', spe: 'Vel', accuracy: 'Pre', evasion: 'Eva' }
/** Quanto o texto do turno muda o estágio (statUp2 = +2...). */
const BOOST_TEXT = { statUp: 1, statUp2: 2, statUp3: 3, statDown: -1, statDown2: -2, statDown3: -3 }
const boostsOf = (mon) => ({ ...(mon.boosts ?? {}) })

function BoostTags({ boosts }) {
  const list = Object.entries(boosts ?? {}).filter(([k, v]) => v && BOOST_SHORT[k])
  if (!list.length) return null
  return (
    <div className="mt-0.5 flex flex-wrap justify-end gap-0.5" data-testid="boost-tags">
      {list.map(([k, v]) => (
        <span key={k} className={`rounded px-1 text-[10px] font-black text-white ${v > 0 ? 'bg-emerald-600' : 'bg-rose-600'}`}>
          {`${t(BOOST_SHORT[k])} ${v > 0 ? '+' : '−'}${Math.abs(v)}`}
        </span>
      ))}
    </div>
  )
}

const STATUS_BADGE = { brn: '#EE8130', par: '#C9A400', psn: '#A33EA1', tox: '#7B2E7A', slp: '#78716C', frz: '#4FB3D9' }

/** Armadilhas, telas e efeitos do campo (como no Showdown), em cima do texto. */
function FieldBar({ battle, bare = false }) {
  const [mine, theirs, all] = fieldConditions(battle)
  const openLog = useContext(LogButtonContext)
  const speed = useBattleSpeed((s) => s.speed)
  const chips = (list, color) => list.map((x) => <span key={x} className="rounded-full px-2 py-0.5 text-[11px] font-bold text-white" style={{ background: color }}>{x}</span>)
  return (
    // Sempre a mesma altura (uma linha que rola de lado): aparecer um efeito não empurra a tela de baixo.
    <div className={bare ? 'flex h-full min-w-0 flex-1 items-center gap-1 overflow-x-auto whitespace-nowrap' : 'flex h-7 items-center gap-1 overflow-x-auto whitespace-nowrap border-x-4 hud-edge hud-bar px-2'} data-testid="field-bar" data-no-translate>
      {theirs.length > 0 && <span className="text-[11px] font-bold text-slate-300">{t('Adversário')}:</span>}
      {chips(theirs, '#b45309')}
      {mine.length > 0 && <span className="text-[11px] font-bold text-slate-300">{t('Você')}:</span>}
      {chips(mine, '#0369a1')}
      {chips(all, '#7c3aed')}
      {/* A velocidade da batalha (1×, 2× ou 4×), guardada neste navegador. Igual ao app. */}
      <button type="button" onClick={toggleBattleSpeed} aria-label={t('Velocidade da batalha')} title={t('Velocidade da batalha')} data-testid="battle-speed"
        className={`sticky ${openLog ? 'right-11 lg:right-0' : 'right-0'} ml-auto grid h-5 shrink-0 cursor-pointer place-items-center rounded-full px-3 text-[11px] font-black text-white ${speed > 1 ? 'bg-amber-500' : 'bg-slate-900'}`}>⏩ {speed}×</button>
      {openLog && (
        <button type="button" onClick={openLog} aria-label={t('Registro da batalha')} title={t('Registro da batalha')} data-testid="battle-log-button"
          className="sticky right-0 grid h-5 w-10 shrink-0 cursor-pointer place-items-center rounded-full bg-slate-900 text-xs lg:hidden">📜</button>
      )}
    </div>
  )
}

/** Tocar no Pokémon: o seu mostra tudo; o do adversário, só o que já apareceu na batalha. */
function MonDetails({ battle, side, mon }) {
  const d = monDetails(battle, side)
  if (!d) return <p className="text-sm text-muted">{mon.name}</p>
  const unknown = <span className="text-muted">?</span>
  const STAT = { hp: 'HP', atk: 'Atk', def: 'Def', spa: 'SpA', spd: 'SpD', spe: 'Spe' }
  return (
    <div className="space-y-2 text-sm" data-testid="mon-details">
      <div className="flex flex-wrap gap-1">{d.types.map((x) => <TypeBadge key={x} type={x.toLowerCase()} small />)}</div>
      <p><b>{t('Habilidade')}:</b> <span data-no-translate>{d.ability ?? unknown}</span></p>
      <p><b>{t('Item')}:</b> <span data-no-translate>{d.item || (side === 0 ? '—' : unknown)}</span></p>
      <div>
        <b>{side === 0 ? t('Golpes') : t('Golpes vistos')}:</b>
        <ul className="mt-1 list-disc pl-5" data-no-translate>
          {d.moves.length ? d.moves.map((m) => <li key={m}>{m}</li>) : <li className="text-muted">?</li>}
        </ul>
      </div>
      {d.stats && (
        <p className="tabular-nums" data-no-translate>
          {Object.entries(STAT).filter(([k]) => d.stats[k] != null).map(([k, label]) => `${label} ${d.stats[k]}`).join(' · ')}
        </p>
      )}
      {side === 1 && <p className="text-xs text-muted">{t('Do adversário aparece só o que ele já mostrou na batalha.')}</p>}
    </div>
  )
}


/**
 * A caixa de HP do port de Black & White: escura com o canto cortado, o nome, "Lv.50", o "HP" em verde-amarelo e a
 * barra fina (verde, amarela, vermelha); a sua com os números e o XP embaixo.
 */
function PortHp({ mon, hp, mine, status, dmax, hpTestId, exp = null }) {
  const pct = Math.max(0, Math.min(100, (hp / mon.maxHp) * 100))
  const color = pct > 50 ? 'hp-green' : pct > 20 ? 'hp-yellow' : 'hp-red'
  // A caixa viva: treme quando ele perde vida; com 20% ou menos, a borda pisca em vermelho. Igual ao app.
  const prev = useRef(hp)
  const [hit, setHit] = useState(0)
  useEffect(() => {
    if (hp < prev.current && canPlayFx()) setHit((n) => n + 1)
    prev.current = hp
  }, [hp])
  const low = hp > 0 && pct <= 20
  // A barra de EXP brilha quando enche e o nível pisca quando sobe (como no Black & White). Igual ao app.
  const prevExp = useRef(exp)
  const prevLv = useRef(mon.level)
  const [gain, setGain] = useState(0)
  const [lvUp, setLvUp] = useState(0)
  useEffect(() => {
    if (exp != null && prevExp.current != null && exp > prevExp.current && canPlayFx()) setGain((n) => n + 1)
    prevExp.current = exp
  }, [exp])
  useEffect(() => {
    if (mon.level > prevLv.current && canPlayFx()) setLvUp((n) => n + 1)
    prevLv.current = mon.level
  }, [mon.level])
  // Como no Black & White: o ♂/♀ do lado do nome, "Lv" pequeno, o HP numa plaquinha; na sua, os números e o EXP.
  const gender = mon.gender === 'M' ? ['♂', 'port-male'] : mon.gender === 'F' ? ['♀', 'port-female'] : null
  return (
    <div key={hit} className={`port-hp ${mine ? 'port-hp-mine' : 'port-hp-foe'}${hit ? ' hp-hit' : ''}${low ? ' hp-low' : ''}`} data-testid={mine ? 'port-hp-me' : 'port-hp-foe'}>
      <div className="port-hp-row">
        {mon.alpha && <span className="port-alpha" title={t('Alfa')} data-testid="hp-alpha">α</span>}
        <span className="port-name truncate">{mon.name}</span>
        {gender && <span className={`port-gender ${gender[1]}`} data-testid="hp-gender">{gender[0]}</span>}
        {mon.terastal && <span className="port-tag" style={{ background: typeColor(mon.teraType) }} data-testid="tera-badge">{`TERA ${mon.teraType}`.toUpperCase()}</span>}
        {dmax && <span className="port-tag bg-rose-600">DMAX</span>}
        {status && <span className="port-tag" style={{ background: STATUS_BADGE[status] }} data-testid="status-badge">{status.toUpperCase()}</span>}
        <span key={`lv-${lvUp}`} className={`port-lv${lvUp ? ' lv-up' : ''}`} data-testid={lvUp ? 'lv-up' : undefined}><small>Lv</small>{mon.level}</span>
      </div>
      <div className="port-hp-bar" data-testid="hp-bar">
        <b>HP</b>
        <i><u className={color} style={{ width: `${pct}%` }} /></i>
      </div>
      {(mine || hpTestId) && <div className="port-hp-num" data-testid={hpTestId}>{`${hp}/ ${mon.maxHp}`}</div>}
      {mine && <div className="port-exp"><b>EXP</b><i><u style={{ width: `${Math.round((exp ?? 0) * 100)}%` }} />{gain > 0 && <em key={gain} className="exp-shine" data-testid="exp-shine" />}</i></div>}
    </div>
  )
}

function InfoBox({ mon, hp, mine, status, dmax, boosts, hpTestId, exp = null, bw = false }) {
  if (bw) {
    // Caixa do Black & White: escura, encostada na borda (a do adversário em cima à esquerda, a sua à direita), com o XP embaixo da vida.
    return (
      <div className={`bw-box w-full px-2 pt-0.5 pb-1 text-white ${mine ? 'rounded-l-xl pl-3' : 'rounded-r-xl pr-3'}`}>
        <div className="bw-text flex items-baseline gap-1 text-[12px] font-bold sm:text-sm">
          <span className="truncate">{mon.name}</span>
          {mon.terastal && (
            <span className="shrink-0 rounded px-1 text-[9px] font-black uppercase" style={{ background: typeColor(mon.teraType) }} data-testid="tera-badge">
              {`Tera ${mon.teraType}`}
            </span>
          )}
          {dmax && <span className="shrink-0 rounded bg-rose-600 px-1 text-[9px] font-black">DMAX</span>}
          {status && (
            <span className="shrink-0 rounded px-1 text-[9px] font-black" style={{ background: STATUS_BADGE[status] }} data-testid="status-badge">
              {status.toUpperCase()}
            </span>
          )}
          <span className="ml-auto shrink-0 text-[11px] sm:text-xs">{`Lv${mon.level}`}</span>
        </div>
        <HpBar hp={hp} max={mon.maxHp} bw />
        <BoostTags boosts={boosts} />
        {(mine || hpTestId) && <div data-testid={hpTestId} className="bw-text text-right text-[11px] leading-tight font-bold tabular-nums sm:text-xs">{`${hp}/${mon.maxHp}`}</div>}
        {exp != null && <ExpBar value={exp} />}
      </div>
    )
  }
  return (
    <div className="w-full rounded-sm border-2 border-slate-800 bg-[#fffde0] px-2 py-1 font-mono text-slate-900 shadow-[2px_2px_0_#52634a]">
      <div className="flex items-baseline justify-between gap-1 text-xs font-black">
        <span className="truncate">{mon.name}</span>
        {mon.terastal && (
          <span className="shrink-0 rounded px-1 text-[10px] font-black text-white uppercase" style={{ background: typeColor(mon.teraType) }} data-testid="tera-badge">
            {`Tera ${mon.teraType}`}
          </span>
        )}
        {dmax && <span className="shrink-0 rounded bg-rose-600 px-1 text-[10px] font-black text-white">DMAX</span>}
        {status && (
          <span className="shrink-0 rounded px-1 text-[10px] font-black text-white" style={{ background: STATUS_BADGE[status] }} data-testid="status-badge">
            {status.toUpperCase()}
          </span>
        )}
        <span className="shrink-0 text-xs">{`Nv.${mon.level}`}</span>
      </div>
      <HpBar hp={hp} max={mon.maxHp} />
      <BoostTags boosts={boosts} />
      {(mine || hpTestId) && <div data-testid={hpTestId} className="text-right text-[11px] font-black tabular-nums">{`${hp}/${mon.maxHp}`}</div>}
    </div>
  )
}

// O Pokémon no campo: o GIF do nosso banco (de frente ou de costas), todos do
// mesmo tamanho, como na Pokédex. Igual ao app.
// Mega: a forma nova; Dinamax: gigante e avermelhado (Gigantamax: a forma dele).
/** Tipo Tera de quem terastalizou ('' se não terastalizou). */
const teraOf = (mon) => (mon?.terastal ? mon.side?.teraType || mon.teraType || 'normal' : '')

/** A coroa de cristal do Terastal (na cor do Tera Type), presa à cabeça pelo Sprite. */
function TeraCrown({ color }) {
  return (
    <svg viewBox="0 0 24 16" className="block w-full drop-shadow-[0_0_2px_rgba(255,255,255,0.9)]" aria-hidden="true">
      <g stroke="rgba(0,0,0,0.55)" strokeWidth="0.8" strokeLinejoin="round">
        <polygon points="1,15 4,5 8,12" fill={color} />
        <polygon points="16,12 20,5 23,15" fill={color} />
        <polygon points="6,15 12,0 18,15" fill={color} />
        <polygon points="1,15 23,15 21,11 3,11" fill={color} />
      </g>
      <polygon points="12,1.5 12,14 8.5,14" fill="#fff" opacity="0.55" />
      <polygon points="4,6 4.4,12 2.6,13" fill="#fff" opacity="0.5" />
      <polygon points="20,6 19.6,12 17.6,11.6" fill="#fff" opacity="0.35" />
      <rect x="3" y="12" width="18" height="1" fill="#fff" opacity="0.4" />
    </svg>
  )
}

/**
 * O Pokémon como no port de Black & White: o GIF animado inteiro, no tamanho de pixel do sprite (a caixa já vem do
 * tamanho certo, fxStage). Shiny, de costas, Dinamax (maior, contorno vermelho), Tera (brilho na cor do tipo) e
 * desmaiado (desce e some). Sem o GIF, o sprite de sempre.
 */
/** O Cherrim no sol forte abre as pétalas (Flower Gift, a forma Sunshine; só o sprite muda). Igual ao app. */
export const spriteVariant = (id, weather) => (id === 421 && weather === 'sun' ? 'sunshine' : '')
/** O Pokémon reage ao clima (como a prévia aprovada): na chuva, mais frio e com gotas escorrendo; na neve/granizo, o
 * contorno branco e flocos presos; no sol forte, mais claro e com um brilho quente; na areia, amarelado. Igual ao app. */
const WEATHER_LOOK = {
  rain: 'saturate(0.85) brightness(0.92) hue-rotate(-8deg)',
  snow: 'drop-shadow(0 -1px 0 #fff) drop-shadow(1px 0 0 #fff) drop-shadow(-1px 0 0 #fff) brightness(1.03)',
  hail: 'drop-shadow(0 -1px 0 #fff) drop-shadow(1px 0 0 #fff) drop-shadow(-1px 0 0 #fff) brightness(1.03)',
  sun: 'brightness(1.08) saturate(1.1) drop-shadow(0 0 6px rgba(255, 210, 90, 0.9)) drop-shadow(0 0 14px rgba(255, 170, 40, 0.5))',
  sand: 'sepia(0.25) brightness(0.97)',
}
const PortSprite = forwardRef(function PortSprite({ mon, id, back, dmax, tera = '', fainted, variant = '', shade = 0, feet = 1, weather = '' }, ref) {
  const [failed, setFailed] = useState(false)
  const kind = back ? (mon.shiny ? 'back-shiny' : 'back') : mon.shiny ? 'shiny' : 'front'
  // O Alfa: maior e com o brilho vermelho (como em Legends: Arceus). Igual ao app.
  const glow = dmax ? 'drop-shadow(0 0 6px #e11d48) drop-shadow(0 0 2px #e11d48)' : tera ? `drop-shadow(0 0 6px ${typeColor(tera)}) drop-shadow(0 0 2px #fff)` : mon.alpha ? ALPHA_STYLE.filter : mon.totem ? TOTEM_STYLE.filter : mon.shadow ? SHADOW_STYLE.filter : undefined
  return (
    <div className={`h-full w-full origin-bottom transition-all duration-500 ${fainted ? 'translate-y-[30%] opacity-0' : ''}`} style={dmax ? { transform: 'scale(1.3)', transition: 'transform 1.2s cubic-bezier(.3,1.5,.5,1)' } : mon.alpha ? { transform: ALPHA_STYLE.transform } : mon.totem ? { transform: TOTEM_STYLE.transform } : undefined} data-alpha={mon.alpha ? '' : undefined} data-totem={mon.totem ? '' : undefined}>
      <div ref={ref} className="relative isolate h-full w-full" style={{ filter: [glow, WEATHER_LOOK[weather]].filter(Boolean).join(' ') || undefined }} data-tera={tera || undefined} data-weather-look={WEATHER_LOOK[weather] ? weather : undefined}>
        {failed ? (
          <Sprite path={mon.shiny ? shinyPath(`pokemon/${id}${variant ? `-${variant}` : ''}.png`) : `pokemon/${id}${variant ? `-${variant}` : ''}.png`} fill={0.95} align="bottom" back={back} battle alt={mon.name} />
        ) : (
          <>
            {/* A sombra (como no Black & White 2): o próprio desenho, escuro e deitado no chão a partir dos pés; mexe junto
                com a animação e com o golpe (no salto, fica no chão: fxRun). Igual ao app. */}
            {shade > 0 && (
              <img key={`s${variant}`} src={spriteUrl(`animated/${kind}/${id}${variant ? `-${variant}` : ''}.gif`)} alt="" aria-hidden="true" draggable={false} data-fx-shadow=""
                className="pixelated pointer-events-none absolute inset-0 h-full w-full" style={{ filter: 'brightness(0)', opacity: shade, transform: 'scaleY(-0.22)', transformOrigin: `50% ${feet * 100}%`, zIndex: -1 }} />
            )}
            <img key={variant} src={spriteUrl(`animated/${kind}/${id}${variant ? `-${variant}` : ''}.gif`)} alt={mon.name} draggable={false} onError={() => setFailed(true)} className="pixelated pointer-events-none relative h-full w-full" data-testid="port-sprite" />
            {/* As gotas escorrendo (chuva) ou os flocos presos (neve), só em cima do corpo (a máscara é o próprio desenho). */}
            {(weather === 'rain' || weather === 'snow' || weather === 'hail') && (
              <div aria-hidden="true" className={`pointer-events-none absolute inset-0 ${weather === 'rain' ? 'mon-rain' : 'mon-snow'}`}
                style={{ WebkitMask: `url(${spriteUrl(`animated/${kind}/${id}${variant ? `-${variant}` : ''}.gif`)}) center / 100% 100%`, mask: `url(${spriteUrl(`animated/${kind}/${id}${variant ? `-${variant}` : ''}.gif`)}) center / 100% 100%` }} />
            )}
          </>
        )}
      </div>
    </div>
  )
})

/** O Alfa: maior e com o brilho vermelho em volta (os olhos vermelhos de Legends: Arceus). Igual ao app. */
const ALPHA_STYLE = { transform: 'scale(1.25)', filter: 'drop-shadow(0 0 3px #dc2626) drop-shadow(0 0 7px rgba(220, 38, 38, 0.6))' }
/** O Pokémon Sombrio (Orre): a aura roxa escura em volta dele. Igual ao app. */
const SHADOW_STYLE = { filter: 'drop-shadow(0 0 4px #6b21a8) drop-shadow(0 0 9px rgba(76, 29, 149, 0.85))' }
/** O Pokémon Dominante (Totem, Alola): maior e com a aura dourada. Igual ao app. */
const TOTEM_STYLE = { transform: 'scale(1.3)', filter: 'drop-shadow(0 0 4px #f59e0b) drop-shadow(0 0 10px rgba(251, 191, 36, 0.75))' }
/** O texto do selvagem que aparece (o Alfa, a Ultra Beast pelo Ultra Wormhole). Igual ao app. */
const wildIntro = (mon) => t(mon.alpha ? 'Um {0} Alfa apareceu!' : mon.ultra ? 'Um Ultra Wormhole se abriu! {0} apareceu!' : 'Um {0} selvagem apareceu!').replace('{0}', mon.name)
const BattleSprite = forwardRef(function BattleSprite({ mon, id, back, fainted, dmax, tera = '', byId, variant = '' }, ref) {
  const p = byId?.get(id) ?? byId?.get(mon.id)
  const teraColor = tera ? typeColor(tera) : null
  // A Mega (ou outra forma) com o mesmo tamanho de pixel da forma de antes: uma mais larga não encolhe.
  const base = byId?.get(mon.orig?.id ?? mon.id)
  const scale = battleScale(p?.height) * (!dmax && base && p && base.id !== p.id ? pixelRatio(base.sprite, p.sprite, back) : 1)
  return (
    <div className={`aspect-square w-full transition-all duration-500 ${fainted ? 'translate-y-10 opacity-0' : ''}`} style={{ transform: `scale(${scale})`, transformOrigin: '50% 100%' }} data-scale={scale}>
      <div
        className="h-full w-full origin-bottom transition-transform duration-700"
        // Dinamax: gigante; o do adversário (lá no alto do campo) cresce menos e desce um pouco, para não passar do topo.
        style={dmax ? { transform: back ? 'scale(1.35)' : 'translateY(6%) scale(1.15)', transition: 'transform 1.2s cubic-bezier(.3,1.5,.5,1)', filter: 'drop-shadow(0 0 6px #e11d48) drop-shadow(0 0 2px #e11d48)' } : mon.alpha ? ALPHA_STYLE : mon.totem ? TOTEM_STYLE : mon.shadow ? SHADOW_STYLE : undefined}
        data-alpha={mon.alpha ? '' : undefined}
        data-totem={mon.totem ? '' : undefined}
        data-shadow={mon.shadow ? '' : undefined}
      >
        {/* Terastal: brilho de cristal na cor do tipo em volta do Pokémon e a coroa na cabeça (as duas seguem a animação). */}
        <div ref={ref} className={`relative h-full w-full ${teraColor ? 'tera-glow' : ''}`} style={teraColor ? { '--tera': teraColor } : undefined} data-tera={tera || undefined}>
          {p && <Sprite key={`${p.id}-${mon.shiny}-${variant}`} path={(mon.shiny ? shinyPath(p.sprite) : p.sprite).replace(/\.png$/, variant ? `-${variant}.png` : '.png')} box={p.box} fill={0.95} align="bottom" back={back} battle alt={mon.name} crown={teraColor ? <TeraCrown color={teraColor} /> : null} crystal={teraColor} />}
        </div>
      </div>
    </div>
  )
})

/** O clima caindo por cima do campo (chuva, areia, granizo, neve) ou o brilho do sol. */
/** Onde fica cada efeito do lugar no cenário. */
const PLACE_ZONE = { miasma: 'ground', haunt: 'ground', current: 'ground', quicksand: 'ground', aurora: 'sky', storm: 'sky' }
const FIELD_CHIP = {
  rain: ['🌧️', 'Chuva'], sun: ['☀️', 'Sol forte'], sand: ['🏜️', 'Tempestade de areia'], hail: ['🧊', 'Granizo'], snow: ['❄️', 'Neve'], wind: ['🌪️', 'Ventos fortes'],
  grassy: ['🌿', 'Campo de grama'], electric: ['⚡', 'Campo elétrico'], misty: ['🌫️', 'Campo de névoa'], psychic: ['🔮', 'Campo psíquico'],
}
/** O clima e o terreno no alto do campo, com os turnos que faltam (sem número: sem fim). Igual ao app. */
function FieldChip({ weather, terrain, weatherTurns, terrainTurns }) {
  const items = [[weather, weatherTurns], [terrain, terrainTurns]].filter(([k]) => FIELD_CHIP[k])
  if (!items.length) return null
  return (
    <div className="pointer-events-none absolute top-1 left-1/2 z-[5] flex -translate-x-1/2 gap-1" data-testid="field-chip">
      {items.map(([k, turns]) => (
        <span key={k} className="rounded-full bg-black/55 px-2 py-0.5 text-[11px] font-black whitespace-nowrap text-white" title={t(FIELD_CHIP[k][1])}>
          {FIELD_CHIP[k][0]} {t(FIELD_CHIP[k][1])}{turns > 0 ? ` · ${turns}` : ''}
        </span>
      ))}
    </div>
  )
}

/** O clima no chão: respingos na chuva, poeira baixa na areia, granizo quicando (lib/weatherGround.js). Igual ao app. */
function WeatherGround({ weather }) {
  const ref = useRef(null)
  const on = GROUND_WEATHER.includes(weather) && canPlayFx()
  useEffect(() => {
    const canvas = ref.current
    if (!on || !canvas) return undefined
    const g = canvas.getContext('2d')
    if (!g) return undefined
    let id = 0
    const t0 = performance.now()
    const frame = (now) => {
      const w = canvas.clientWidth, h = canvas.clientHeight
      if (canvas.width !== w || canvas.height !== h) {
        canvas.width = w
        canvas.height = h
      }
      g.clearRect(0, 0, w, h)
      paintWeatherGround(g, weather, (now - t0) / 1000, w, h)
      id = requestAnimationFrame(frame)
    }
    id = requestAnimationFrame(frame)
    return () => cancelAnimationFrame(id)
  }, [on, weather])
  if (!on) return null
  return <canvas ref={ref} aria-hidden="true" className="pointer-events-none absolute inset-0 h-full w-full" data-testid="weather-ground" data-weather={weather} />
}

function WeatherFx({ weather, terrain = '', place = '' }) {
  return (
    <>
    <WeatherGround weather={weather} />
    {/* Terreno: o chão muda de cor e brilha. Efeito do lugar: diamantes, pedras e cinzas caindo, névoa, frio, aura, correnteza. */}
    {terrain && <div className={`terrain-layer terrain-${terrain}`} aria-hidden="true" data-testid="terrain-fx" />}
    {/* No cenário: no chão (névoa, correnteza, areia), no céu (aurora, tempestade) ou caindo por trás dos Pokémon. */}
    {place && <div className={`place-layer place-${place} place-${PLACE_ZONE[place] ?? 'all'} pointer-events-none absolute`} aria-hidden="true" data-testid="place-fx" />}
    <div className="pointer-events-none absolute inset-0 transition-opacity duration-700" style={{ opacity: weather ? 1 : 0 }} aria-hidden="true">
      {weather === 'rain' && (
        <>
          <div className="weather-layer weather-rain-far absolute inset-0" />
          <div className="weather-layer weather-rain absolute inset-0" />
        </>
      )}
      {weather === 'sun' && <div className="weather-sun absolute inset-0" />}
      {weather === 'sand' && <div className="weather-layer weather-sand absolute inset-0" />}
      {weather === 'hail' && <div className="weather-layer weather-hail absolute inset-0" />}
      {weather === 'snow' && <div className="weather-layer weather-snow absolute inset-0" />}
      {weather === 'wind' && <div className="weather-layer weather-wind absolute inset-0" />}
    </div>
    </>
  )
}

/** Onde fica o meio de cada Pokémon no campo (em %), se não der para medir na tela (centerOf). */
const CENTER = [
  { x: 24, y: 60 },
  { x: 76, y: 26 },
]
/** Golpes corpo a corpo: quem ataca vai até o alvo. */
const CONTACT = new Set(['tackle', 'punch', 'kick', 'bite', 'slash'])

/** As peças da animação do golpe por cima do campo (moveAnim.js). */
function MoveFx({ plan, color }) {
  const line = plan.parts.filter((x) => x.shape === 'line')
  return (
    <div className="pointer-events-none absolute inset-0 overflow-hidden">
      {plan.parts.map((x, i) =>
        x.shape === 'emoji' ? (
          <span
            key={i}
            className="fx-emoji"
            style={{
              '--x0': `${x.x0}%`,
              '--y0': `${x.y0}%`,
              '--x1': `${x.x1}%`,
              '--y1': `${x.y1}%`,
              '--s0': x.s0,
              '--s1': x.s1,
              '--o0': x.o0,
              '--o1': x.o1,
              '--rot': `${x.rot}deg`,
              '--dur': `${x.dur}ms`,
              '--delay': `${x.delay}ms`,
              fontSize: `${x.size * 0.5}cqw`,
            }}
          >
            {x.char}
          </span>
        ) : x.shape === 'orbit' ? (
          <span
            key={i}
            className="fx-orbit"
            style={{
              '--x': `${x.x}%`,
              '--y': `${x.y}%`,
              '--r': `${x.r}%`,
              '--a0': `${x.a0}deg`,
              '--a1': `${x.a1}deg`,
              '--dur': `${x.dur}ms`,
              '--delay': `${x.delay}ms`,
              fontSize: `${x.size * 0.5}cqw`,
            }}
          >
            {x.char}
          </span>
        ) : x.shape === 'ring' ? (
          <div key={i} className="fx-ring" style={{ left: `${x.x}%`, top: `${x.y}%`, borderColor: color, '--dur': `${x.dur}ms`, '--delay': `${x.delay}ms` }} />
        ) : x.shape === 'wave' ? (
          <div
            key={i}
            className="fx-wave"
            style={{
              background: `linear-gradient(${color}dd, ${color}55)`,
              '--from': x.dir > 0 ? '-60%' : '105%',
              '--to': x.dir > 0 ? '105%' : '-60%',
              '--dur': `${x.dur}ms`,
              '--delay': `${x.delay}ms`,
            }}
          />
        ) : null,
      )}
      {line.length > 0 && (
        <svg viewBox="0 0 100 100" preserveAspectRatio="none" className="absolute inset-0 h-full w-full">
          {line.map((x, i) => (
            <g key={i} style={{ '--dur': `${x.dur}ms`, '--delay': `${x.delay}ms` }}>
              {[
                [color, x.width * 1.6],
                ['#fff', x.width * 0.6],
              ].map(([stroke, width]) => (
                <line
                  key={stroke}
                  x1={x.x0}
                  y1={x.y0}
                  x2={x.x1}
                  y2={x.y1}
                  pathLength={1}
                  stroke={stroke}
                  strokeWidth={width}
                  strokeLinecap="round"
                  vectorEffect="non-scaling-stroke"
                  className="fx-line"
                />
              ))}
            </g>
          ))}
        </svg>
      )}
    </div>
  )
}

/** Reinicia uma animação de CSS num elemento. */
function pulse(el, cls, ms) {
  if (!el) return
  el.classList.remove(cls)
  void el.offsetWidth
  el.classList.add(cls)
  setTimeout(() => el.classList.remove(cls), ms)
}
/** A câmera viva (enquanto você escolhe): quanto aproxima e o tempo de uma ida e volta. */
const IDLE_CAM_ZOOM = 0.03
const IDLE_CAM_MS = 7000
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, fast(ms)))

/** Altura e largura do campo na tela (para o tamanho dos treinadores). */
const fieldWidth = (field) => field.current?.clientWidth || 480

// Um treinador sorteado por batalha (o mesmo enquanto ela durar).
const drawn = new WeakMap()
function randomOnce(list, mine, battle) {
  if (!list?.length) return null
  if (!drawn.has(battle)) drawn.set(battle, randomTrainer(list, mine))
  return drawn.get(battle)
}

/** A Poké Ball: lançada até a plataforma ('throw') ou abrindo nela ('open'). */
/** A Poké Ball na batalha: o sprite dela (do jogo, em pixel art), de cada tipo (Great Ball, Ultra Ball...). */
function PokeBall({ side, phase, kind = 'poke-ball' }) {
  return (
    <div className={`pokeball-${phase}-${side} pointer-events-none absolute bottom-[8%] left-1/2 w-[18%]`} data-testid={`pokeball-${side}`} aria-hidden="true">
      <img src={spriteUrl(`items/${kind}.png`)} alt="" className="pixelated block w-full" draggable={false} />
      {/* Capturou: as estrelinhas saem da bola quando ela trava (como nos jogos). Igual ao app. */}
      {phase === 'caught' && [-1, 0, 1].map((d) => <span key={d} className="catch-star" style={{ '--dx': d }} data-testid="catch-star" />)}
    </div>
  )
}

/** A batalha em si. */
export function Battle(props) {
  return props.battle.mode && props.battle.mode !== 'singles' ? <MultiBattle {...props} /> : <SingleBattle {...props} />
}
/** As cores da tela VS de cada chefe (líder, Elite dos Quatro, Campeão, rival, vilão). */
const VS_KIND = {
  gym: ['Líder de ginásio', '#f97316'], elite: ['Elite dos Quatro', '#7c3aed'], champion: ['Campeão', '#eab308'], rival: ['Rival', '#2563eb'], villain: ['Vilão', '#dc2626'],
  // Toda batalha tem a tela VS: treinador comum, Pokémon selvagem e online.
  trainer: ['Treinador', '#0d9488'], wild: ['Pokémon selvagem', '#16a34a'], online: ['Online', '#0284c7'],
}
/** Quanto a tela VS fica: uma volta da animação do treinador (como no app); sem animação, [fallback]. */
const vsTime = (coach, fallback) => (coach?.frames > 1 ? coach.frames * 90 + 900 : fallback)
/** Quanto leva cada metade da passagem da Poké Ball (fechar e abrir), em ms. Igual ao app. */
const BALL_ZOOM_MS = 450
/**
 * A passagem do mapa do Pokélike para a batalha: a Poké Ball vem girando do meio, cresce até cobrir a tela ('close') e
 * depois abre ao meio, a metade de cima subindo e a de baixo descendo ('open'). Igual ao app (_BallZoom).
 */
function BallZoom({ phase }) {
  return (
    <div className="pointer-events-none fixed inset-0 z-[80] overflow-hidden" aria-hidden="true" data-testid="ball-zoom" data-phase={phase}>
      {phase === 'close' ? (
        <div className="ball-zoom-in absolute left-1/2 top-1/2"><span className="ball-zoom-ball" /></div>
      ) : (
        <>
          <div className="ball-half ball-half-top absolute inset-x-0 top-0 h-1/2" />
          <div className="ball-half ball-half-bottom absolute inset-x-0 bottom-0 h-1/2" />
        </>
      )}
    </div>
  )
}
/** O nome do jogador cadastrado (a conta), senão "Você". */
const useMyName = () => useAuth((s) => s.user?.name) || t('Você')
/**
 * A tela VS (como no Black & White 2): as faixas diagonais entram dos lados com as linhas de velocidade correndo, os
 * treinadores deslizam e param, e o VS pisca. Cada tipo tem a sua: o Rival (azul contra o seu vermelho) com um raio entre
 * as faixas e o VS tremendo; o Líder com listras diagonais e um anel girando atrás dele; a Elite dos Quatro com o fundo
 * piscando roxo; o Campeão com o brilho dourado, as estrelinhas e o clarão; o Vilão com o fundo vermelho escuro, linhas
 * de TV e as faixas e o VS falhando (glitch). Toque para pular. Igual ao app.
 */
function VsSplash({ me, coach, vs, myName, foeMon = null, onSkip }) {
  const kind = VS_KIND[vs.kind] ? vs.kind : 'trainer'
  const [label, color] = VS_KIND[kind]
  return (
    <button type="button" className={`vs-splash vs-kind-${kind} absolute inset-0 z-50 cursor-pointer overflow-hidden bg-slate-950`} onClick={onSkip} data-testid="vs-splash" data-kind={kind} aria-label={t('Pular')}>
      <div className="vs-band vs-band-foe absolute inset-x-0 top-[10%] h-[36%]" style={{ background: color }}>
        {kind === 'champion' && [[12, 30], [30, 70], [55, 20], [72, 62], [88, 35]].map(([x, y], k) => <span key={k} className="vs-star absolute" style={{ left: `${x}%`, top: `${y}%`, animationDelay: `${0.5 + k * 0.18}s` }}>✦</span>)}
      </div>
      {kind === 'gym' && <span className="vs-ring absolute" aria-hidden="true" />}
      <div className="vs-band vs-band-me absolute inset-x-0 bottom-[10%] h-[36%]" style={{ background: kind === 'rival' ? '#b91c1c' : '#1e293b' }} />
      {kind === 'rival' && (
        <svg className="vs-crack absolute inset-x-0 top-[46%] h-[8%] w-full" viewBox="0 0 100 10" preserveAspectRatio="none" aria-hidden="true">
          <polyline points="0,5 12,2 22,8 34,3 46,7 54,2 66,8 78,3 88,7 100,4" fill="none" stroke="#fff" strokeWidth="4" vectorEffect="non-scaling-stroke" />
        </svg>
      )}
      <div className="vs-foe absolute right-[10%] top-[10%] flex h-[36%] items-center gap-3">
        <span className="text-right font-black leading-tight text-white drop-shadow">
          <span className="block text-sm uppercase sm:text-lg">{t(label)}</span>
          <span className="block text-3xl sm:text-5xl" data-no-translate>{vs.name}</span>
        </span>
        {coach ? <TrainerSprite trainer={coach} box={120} /> : Array.isArray(foeMon) ? (
          // A horda (tripla): os Pokémon dela, um do lado do outro.
          <span className="flex items-center">{foeMon.map((m, k) => <PokeIcon key={k} id={m.id} shiny={Boolean(m.shiny)} className="-mx-2 h-20 w-20" />)}</span>
        ) : foeMon && <PokeIcon id={foeMon.id} shiny={Boolean(foeMon.shiny)} className="h-28 w-28" />}
      </div>
      <div className="vs-me absolute bottom-[10%] left-[10%] flex h-[36%] items-center gap-3">
        {me && <TrainerSprite trainer={me} box={120} flip />}
        <span className="font-black leading-tight text-white drop-shadow">
          <span className="block text-sm uppercase sm:text-lg">{t('Treinador')}</span>
          <span className="block text-3xl sm:text-5xl" data-no-translate data-testid="vs-my-name">{myName}</span>
        </span>
      </div>
      <span className="vs-text absolute inset-0 grid place-items-center text-6xl font-black italic text-white sm:text-8xl">VS</span>
    </button>
  )
}

/** O balão de emoção em pixel em cima do treinador (a veia de bravo, a nota de contente). Igual ao app. */
function Emote({ mood, above }) {
  return (
    <span className="trainer-emote absolute" style={{ bottom: above }} data-testid="trainer-emote" aria-hidden="true">
      <svg viewBox="-2 -2 12 12" shapeRendering="crispEdges">
        <path d="M-1 -2h10v1h1v10h-1v1h-10v-1h-1v-10h1z" fill="#fff" stroke="#1f2937" strokeWidth="0.6" />
        {emotePixels(mood).map(([x, y]) => <rect key={`${x}-${y}`} x={x} y={y} width="1" height="1" fill={EMOTES[mood].color} />)}
      </svg>
    </span>
  )
}

function SingleBattle({ battle, foeName, foeTrainer = null, hit, onExit, onAgain, onRematch = null, onFinish, online = null, music = null, endNote = '', next = null, wild = false, vs = null, keepMine = false, taunt = [], fromBall = false }) {
  const byId = usePokemonIndex()
  // Os treinadores: o seu (de costas, lançando a Poké Ball) e o do adversário.
  const myTrainer = useMyTrainer()
  const trainers = useTrainers()
  const [foeCoach] = useState(() => foeTrainer)
  // Pokémon selvagem (Battle Factory): sem treinador do outro lado.
  // "generic:<semente>:<lugar>": um treinador comum (de rota) que faz sentido no lugar, nunca um líder ou um personagem importante.
  const rawCoach = wild ? null : (typeof foeCoach === 'string' ? (foeCoach.startsWith('generic:') ? genericTrainer(trainers, Number(foeCoach.split(':')[1]), foeCoach.split(':')[2] || null) : trainers?.find((x) => x.id === foeCoach)) : foeCoach) ?? randomOnce(trainers, myTrainer?.id, battle)
  // O treinador comum com nome e fala (como nos jogos: "Youngster Joel"; a fala antes e quando perde). Igual ao app.
  const persona = rawCoach && typeof foeCoach === 'string' && foeCoach.startsWith('generic:') ? trainerPersona(rawCoach, Number(foeCoach.split(':')[1])) : null
  const coach = persona ? { ...rawCoach, name: persona.name } : rawCoach
  // A abertura (treinadores e Poké Balls) só no começo de uma batalha nova.
  // keepMine (Battle Factory): o seu Pokémon já está em campo (veio da tela da corrida): sem o treinador e a Poké Ball do seu lado.
  const [intro, setIntro] = useState(() => (!online && battle.turn <= 1 ? { foe: 'in', me: keepMine ? 'gone' : 'in', back: 0 } : null))
  // A tela VS antes da luta contra um chefe (só no começo).
  // A tela VS no começo da batalha contra treinador, chefe e online, com o nome de quem joga. Contra Pokémon selvagem
  // não tem (ele aparece direto, como nos jogos). Igual ao app.
  const [vsOn, setVsOn] = useState(() => battle.turn <= 1 && !wild)
  const vsDone = useRef(null)
  const myName = useMyName()
  const vsInfo = vs?.name ? vs : wild
    ? { kind: 'wild', name: active(battle, 1).name }
    : { kind: online ? 'online' : 'trainer', name: foeName || coach?.name || t('Treinador') }
  // No celular a batalha é deitada e em tela cheia (o navegador só deixa depois de um toque: tenta de novo no primeiro).
  useEffect(() => {
    let locked = false
    const retry = () => { if (!locked) enterLandscape().then((ok) => { locked = ok }); leaveLandscape() }
    enterLandscape().then((ok) => { locked = ok })
    window.addEventListener('pointerdown', retry)
    return () => {
      window.removeEventListener('pointerdown', retry)
      leaveLandscape()
    }
  }, [])
  // Online (sem a abertura): a tela VS some sozinha (ou com um toque).
  useEffect(() => {
    if (!vsOn || !online) return
    vsDone.current = () => setVsOn(false)
    const id = setTimeout(() => setVsOn(false), 2000)
    return () => clearTimeout(id)
  }, [vsOn, online])
  // Cada Pokémon: '' na tela, 'hidden' dentro da Poké Ball, 'release' saindo, 'recall' voltando.
  const [poke, setPoke] = useState(() => (!online && battle.turn <= 1 ? [keepMine ? '' : 'hidden', 'hidden'] : ['', '']))
  const [ball, setBall] = useState([null, null]) // 'throw' | 'open' | Battle Factory: 'catch' | 'still' | 'shake' | 'caught'
  // Qual Poké Ball cada lado jogou (o sprite dela).
  // A sua Poké Ball: a escolhida na loja de cosméticos da Battle Factory (senão, a Poké Ball).
  const [ballKind, setBallKind] = useState(() => [factoryOf(useStore.getState().league).ball || 'poke-ball', 'poke-ball'])
  // Detalhes do Pokémon tocado (0: o seu, 1: o adversário).
  const [inspect, setInspect] = useState(null)
  const setSide = (setter, side, value) => setter((list) => list.map((x, i) => (i === side ? value : x)))
  const [, redraw] = useState(0)
  // O que está na tela (anda atrás do motor enquanto os eventos passam).
  const [shown, setShown] = useState(() => ({
    active: [battle.sides[0].active, battle.sides[1].active],
    hp: battle.sides.map((s) => s.team.map((m) => m.hp)),
    status: battle.sides.map((s) => s.team.map((m) => m.status ?? '')),
    fainted: battle.sides.map((s) => s.team[s.active].hp <= 0),
    // Forma na tela (Mega / Gigantamax) e se está dinamaxizado.
    form: battle.sides.map((s) => s.team[s.active].id),
    dmax: battle.sides.map((s) => s.team[s.active].dmax > 0),
    weather: battle.weather,
    terrain: battle.terrain ?? '',
    place: battle.place ?? '',
    boosts: battle.sides.map((s) => boostsOf(s.team[s.active])),
    tera: battle.sides.map((s) => teraOf(s.team[s.active])),
  }))
  // No selvagem, a caixa fica vazia até ele aparecer (como no Black & White, o texto vem junto com ele).
  const [text, setText] = useState(() => (wild ? (!online && battle.turn <= 1 ? '' : wildIntro(active(battle, 1))) : foeName ? t('{0} quer batalhar!').replace('{0}', foeName) : t('Um treinador quer batalhar!')))
  // O registro da batalha ao lado dela (no PC): os turnos, cada texto inteiro e o HP que cada um perdeu ou recuperou.
  const [log, setLog] = useState(() => [{ kind: 'text', text }])
  // Contra o computador: depois de derrubar o Pokémon dele, pergunta se quer trocar (estilo "Troca";
  // nas Configurações dá para escolher o "Fixo", sem a pergunta).
  const battleStyle = usePrefs((s) => s.battleStyle)
  useState(() => {
    if (!online) battle.shift = battleStyle !== 'set' && !battle.noShift
  })
  const addLog = (entry) => setLog((l) => [...l, entry])
  // Para o resumo do fim: dano causado e recebido e nocautes de cada Pokémon ({lado:índice} → números).
  const stats = useRef({})
  const lastAttacker = useRef(null)
  // Os nocautes em ordem (para a análise do fim: lib/battleAnalysis.js).
  const kos = useRef([])
  const statOf = (side, index) => (stats.current[`${side}:${index}`] ??= { side, index, dealt: 0, taken: 0, kos: 0 })
  // Mostra na caixa de texto e anota no registro.
  const say = (line, side) => {
    setText(line)
    addLog({ kind: 'text', side, text: line })
  }
  const turnNo = useRef(1)
  const [busy, setBusy] = useState(false)
  const [ability, setAbility] = useState(null) // a faixa da habilidade em ação ({side, name, ability})
  const [menu, setMenu] = useState(() => battle.needSwitch ? 'party' : 'main') // main | fight | party | bag | rotate
  // Batalha de Rotação: quem vai girar para a frente (os golpes dele aparecem e ele ataca no mesmo turno).
  const [rotatePick, setRotatePick] = useState(null)
  // Segurando um golpe: a janela dele (MoveInfo).
  const [moveInfo, setMoveInfo] = useState(null)
  const actionBusy = useRef(false)
  const [item, setItem] = useState(null) // item da Bolsa escolhido (falta escolher em quem)
  // Na tela do time: o tocado (com as opções TROCAR / DADOS) e os dados abertos.
  const [partyPick, setPartyPick] = useState(null)
  const [summary, setSummary] = useState(null)
  const [bagPick, setBagPick] = useState(null) // o item tocado na Bolsa (mostra a ajuda)
  const [gimmickPick, setGimmickPick] = useState(null)
  const skip = useRef(null)
  // As animações na velocidade escolhida (⏩ na faixa).
  useBattleAnimationSpeed()
  // A caixa de texto (para dividir as falas que não cabem).
  const dialogRef = useRef(null)
  const sprites = [useRef(null), useRef(null)]
  const [effect, setEffect] = useState(null) // {plan, color} da animação do golpe
  const [flash, setFlash] = useState(0)
  // A transformação em andamento (Mega, Dynamax, Tera): a aura em volta do Pokémon.
  const [morph, setMorph] = useState(null)
  // O brilho de quem é shiny ao entrar.
  const [shine, setShine] = useState(null)
  // As partículas da Poké Ball ao abrir (corações da Love Ball, faíscas da Ultra Ball...) e a silhueta do selvagem.
  const [burst, setBurst] = useState(null)
  // O Battle Palace: quando é a sua vez, o seu Pokémon escolhe o golpe sozinho. Igual ao app.
  useEffect(() => {
    if (!battle.palace || busy || battle.winner != null || battle.needSwitch || battle.shiftPending || intro) return undefined
    const id = setTimeout(() => {
      if (actionBusy.current) return
      const pick = simulatorRecommend(battle, 0)?.[0]
      const move = pick?.kind === 'move' ? pick.index : 0
      act(() => playTurn(battle, { move }, hit))
    }, fast(900))
    return () => clearTimeout(id)
  })
  // O HP dos adversários que a barra de XP já contou: ela só enche depois do "ganhou X de XP" (como no Black & White).
  const [expFoe, setExpFoe] = useState(() => battle.sides[1].team.map((m) => m.hp))
  // A câmera viva: aproxima e afasta devagar enquanto você escolhe; para (suave) quando a ação começa. Igual ao app.
  const idleCam = useRef(null)
  const idleOn = useRef(false)
  idleOn.current = !busy && battle.winner == null && !intro
  // O golpe vai começar: a câmera viva para na hora (os efeitos são desenhados fora dela e sairiam do lugar). Igual ao app.
  const idleReset = useRef(false)
  const stopIdle = () => {
    idleReset.current = true
    if (idleCam.current) idleCam.current.style.transform = ''
  }
  useEffect(() => {
    if (!canPlayFx()) return undefined
    let amp = 0
    let raf = 0
    const t0 = performance.now()
    const tick = (now) => {
      if (idleReset.current) {
        amp = 0
        idleReset.current = false
      }
      amp += ((idleOn.current ? 1 : 0) - amp) * (idleOn.current ? 0.03 : 0.15)
      const s = (1 - Math.cos(((now - t0) / IDLE_CAM_MS) * 2 * Math.PI)) / 2
      const el = idleCam.current
      if (el) el.style.transform = amp < 0.002 ? '' : `translate(${(-1.2 * amp * s).toFixed(3)}%, ${(0.8 * amp * s).toFixed(3)}%) scale(${(1 + IDLE_CAM_ZOOM * amp * s).toFixed(4)})`
      raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(raf)
  }, [])
  const [reveal, setReveal] = useState(false)
  // O brilho no chão quando o Pokémon sai da Poké Ball (o lado e a vez). Igual ao app.
  const [glow, setGlow] = useState(null)
  // O impacto do golpe (na cor do tipo) e a cor do último golpe que acertou.
  const [impact, setImpact] = useState(null)
  // O corte do golpe crítico e os números de dano (onde o último golpe acertou). Igual ao app.
  const [pops, setPops] = useState([])
  const [critStamp, setCritStamp] = useState(null)
  const lastAt = useRef(null)
  const lastHit = useRef(null)
  // O chefe já falou ao mandar o último Pokémon (só uma vez).
  const lastWords = useRef(false)
  const effectKey = useRef(0)
  const field = useRef(null)
  // A animação de cada golpe (estilo, símbolo e variação).
  const anims = useRef(null)
  // A animação nova de cada golpe (câmera, efeitos desenhados): a receita dele e a boca/frente de cada sprite.
  const moveFx = useRef(null)
  const fxAnchors = useRef(null)
  const [anchorsTable, setAnchorsTable] = useState(null)
  const [focusMove, setFocusMove] = useState(0)
  // O treinador ao lado do Pokémon dele quando fala no meio da batalha: 'in' entrando/falando, 'out' saindo.
  const [talker, setTalker] = useState(null)
  // O treinador adversário reagindo no canto (bravo quando perde um Pokémon, contente no supereficaz). Igual ao app.
  const [react, setReact] = useState(null)
  // O último Pokémon do chefe: a música acelera e a borda do campo fica vermelha (como no Black & White 2). Igual ao app.
  const [lastStand, setLastStand] = useState(false)
  const world = useRef(null)
  const fxCanvas = useRef(null)
  const live = useRef(true)
  const queued = useRef(Promise.resolve())
  // Replay (BattleHistoryPage.jsx): a primeira rodada (o começo da batalha) também passa na tela.
  const seenRound = useRef(online?.replay ? 0 : online?.round)
  useEffect(() => { live.current = true; return () => { live.current = false; skip.current?.() } }, [])
  // A música da batalha (para quando sai da tela).
  useEffect(() => {
    if (battle.winner == null) startMusic(music ?? musicOf(null, battle.sides[1].team[battle.sides[1].active].id, battle.seed ?? 0))
    return () => { musicSpeed(1); stopMusic(); lowHpAlarm(false) }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [battle])
  useEffect(() => {
    getMoveAnims()
      .then((table) => (anims.current = table))
      .catch(() => {})
    getMoveFx()
      .then((table) => (moveFx.current = table))
      .catch(() => {})
    getFxAnchors()
      .then((table) => {
        fxAnchors.current = table
        setAnchorsTable(table)
      })
      .catch(() => {})
  }, [])

  const shownRef = useRef(shown)
  // O meio do corpo de quem está em campo (em % do campo), medido na tela: os golpes saem dele e
  // acertam o outro, seja ele pequeno ou grande (escala pela altura, Dinamax, plataforma do lugar).
  const centerOf = (side) => {
    const box = sprites[side].current?.getBoundingClientRect(), all = field.current?.getBoundingClientRect()
    if (!box?.width || !all?.width) return CENTER[side]
    return { x: ((box.left + box.width / 2 - all.left) / all.width) * 100, y: ((box.top + box.height * (side === 0 ? 0.6 : 0.55) - all.top) / all.height) * 100 }
  }
  shownRef.current = shown
  const coachRef = useRef(coach)
  const showReact = (mood) => {
    if (!mood || !canPlayFx()) return
    const r = { mood, n: Date.now() + Math.random() }
    setReact(r)
    setTimeout(() => live.current && setReact((c) => (c?.n === r.n ? { ...c, out: true } : c)), REACT_MS - 380)
    setTimeout(() => live.current && setReact((c) => (c?.n === r.n ? null : c)), REACT_MS)
  }
  coachRef.current = coach
  const finished = useRef(false)

  /** A Poké Ball abre na plataforma e o Pokémon sai dela. */
  /**
   * As cenas como no Black & White (mesma câmera e efeitos dos golpes): 'sendout' (a Poké Ball voa e abre),
   * 'recall' (o raio vermelho) e 'faint' (desmaio). Devolve false quando não dá (sem os dados): usa a de antes.
   */
  // A bola de quem entra: a da captura dele (Battle Factory) ou a escolhida nos cosméticos. Igual ao app.
  const ballOf = (side) => (side === 0 ? battle.sides[0].team[shownRef.current.active[0]]?.ball || ballKind[0] : 'poke-ball')
  const playScene = async (kind, side) => {
    if (!canPlayFx() || !fxAnchors.current || !world.current || !fxCanvas.current || !field.current) return false
    stopIdle()
    const ids = [0, 1].map((i) => String(shownRef.current.form[i] ?? battle.sides[i].team[shownRef.current.active[i]]?.id))
    const stage = fxStage(fxAnchors.current, ids[0], ids[1])
    if (!stage?.near?.box || !stage?.far?.box || !sprites[side].current) return false
    const plan = fxScene({ kind, side, stage, seed: (turnNo.current * 7 + side) % 997, ball: ballOf(side) })
    if (kind === 'sendout') playSound('open')
    if (kind === 'recall') playSound('recall')
    // O som do status (queimou, envenenou, paralisado, dormindo, congelado, confuso). Igual ao app.
    if (STATUS_EMOJI[kind]) playSound(`status_${kind}`)
    const done = runFx({ field: field.current, world: world.current, canvas: fxCanvas.current, spriteEls: [sprites[0].current, sprites[1].current], plan, rate: fast(1000) / 1000, live: () => live.current, endHidden: kind === 'recall' || kind === 'faint' ? side : null })
    // Sai da Poké Ball: o sprite já existe (escondido pela cena até a bola abrir).
    if (kind === 'sendout') requestAnimationFrame(() => {
      setSide(setPoke, side, '')
      setGlow({ side, n: Date.now() })
    })
    await done
    if (kind === 'sendout') {
      setBurst({ side, ball: ballOf(side), n: Date.now() })
      await sparkleIfShiny(side)
    }
    return true
  }
  const release = async (side) => {
    playSound('open')
    setSide(setBall, side, 'open')
    await wait(260)
    setSide(setBall, side, null)
    setSide(setPoke, side, 'release')
    setBurst({ side, ball: ballOf(side), n: Date.now() })
    await wait(420)
    setSide(setPoke, side, '')
    await sparkleIfShiny(side)
  }
  /** Shiny entrando: estrelinhas em volta dele e o som de brilho, como nos jogos. */
  const sparkleIfShiny = async (side) => {
    const mon = battle.sides[side].team[shownRef.current.active[side]]
    // O grito de quem entra (como nos jogos).
    if (mon) playCry(mon.id)
    if (!mon?.shiny) return
    playSound('shiny', 0.7)
    setShine({ side, n: Date.now() })
    await wait(900)
    setShine(null)
  }

  /** A abertura: os treinadores aparecem, lançam a Poké Ball e os Pokémon saem. */
  const runIntro = async () => {
    if (vsOn) {
      // Espera a tela VS (ou o toque para pular).
      await Promise.race([wait(vsTime(coach, vs?.name ? 2200 : 1600)), new Promise((resolve) => (vsDone.current = resolve))])
      setVsOn(false)
    }
    await wait(700)
    if (!foeName && coachRef.current) {
      const line = t('{0} quer batalhar!').replace('{0}', coachRef.current.name) + (persona ? ` “${t(persona.intro)}”` : '')
      setText(line)
      setLog([{ kind: 'text', side: 1, text: line }])
    }
    await wait(1100)
    if (!live.current) return
    const foeMon = battle.sides[1].team[battle.sides[1].active]
    const mine = battle.sides[0].team[battle.sides[0].active]
    setIntro((i) => ({ ...i, foe: 'out' }))
    if (wild) {
      // Selvagem: ele já está ali, sem Poké Ball. Como no Black & White: primeiro a silhueta escura, depois a cor (com o grito).
      setReveal(true)
      setSide(setPoke, 1, '')
      await wait(650)
      say(wildIntro(foeMon), 1)
      await sparkleIfShiny(1)
      await wait(900)
      setReveal(false)
    } else {
      say(t('{0} enviou {1}!').replace('{0}', foeName || coachRef.current?.name || t('O adversário')).replace('{1}', foeMon.name), 1)
      playSound('throw')
      // O treinador saiu: a Poké Ball voa, abre e o Pokémon sai (a cena nova); sem ela, a de antes.
      await wait(380)
      if (!(await playScene('sendout', 1))) {
        setSide(setBall, 1, 'throw')
        await wait(520)
        await release(1)
      }
    }
    if (!live.current) return
    if (keepMine) {
      setIntro(null)
      return
    }
    say(t('Vai, {0}!').replace('{0}', mine.name), 0)
    for (let f = 1; f < 5; f++) {
      setIntro((i) => ({ ...i, back: f }))
      await wait(90)
    }
    setIntro((i) => ({ ...i, me: 'out' }))
    playSound('throw')
    if (!(await playScene('sendout', 0))) {
      setSide(setBallKind, 0, ballOf(0))
      setSide(setBall, 0, 'throw')
      await wait(520)
      await release(0)
    }
    setIntro(null)
  }

  // before: o id de cada lado antes do turno (o motor já mudou a Mega; a tela muda no evento).
  const play = async (events, before = null) => {
    actionBusy.current = true
    setBusy(true)
    try {
    if (before) setShown((s) => ({ ...s, form: s.form.map((f, i) => (s.dmax[i] ? f : before[i])) }))
    if (events.some((e) => e.t === 'attack')) addLog({ kind: 'turn', text: t('Turno {0}').replace('{0}', turnNo.current++) })
    // HP antes e depois, com o máximo de quem foi atingido ou curado.
    const logHp = (side, index, hp) => {
      const mon = battle.sides[side].team[index]
      const before = shownRef.current.hp[side][index]
      const diff = hp - before
      if (!mon || !diff) return
      const pct = Math.round((Math.abs(diff) / mon.maxHp) * 100)
      if (diff < 0) {
        statOf(side, index).taken += -diff
        const by = lastAttacker.current
        if (by && by.side !== side) statOf(by.side, by.index).dealt += -diff
      }
      addLog({ kind: 'hp', side, text: `${mon.name}: ${diff < 0 ? '−' : '+'}${Math.abs(diff)} HP (${pct}%) → ${Math.max(0, hp)}/${mon.maxHp}` })
    }
    let lastEffect = null
    // A animação do golpe que ainda está terminando (a próxima e o fim do turno esperam por ela).
    let fxRunning = Promise.resolve()
    for (const e of events) {
      if (!live.current) return
      // Som de cada evento (golpe, super efetivo, desmaio, atributos, cura).
      if (e.t === 'text' && (e.key === 'super' || e.key === 'weak')) lastEffect = e.key
      const sound = soundOf(e, lastEffect)
      if (sound) playSound(sound)
      // Supereficaz: a tela para um instante (hit-stop), dá um soco de zoom e o celular vibra. Igual ao app.
      if (e.t === 'hp' && lastEffect === 'super' && canPlayFx()) {
        await new Promise((r) => setTimeout(r, 110))
        field.current?.animate?.([{ transform: 'scale(1)' }, { transform: 'scale(1.06)' }, { transform: 'scale(1)' }], { duration: 280, easing: 'ease-out' })
        buzz()
      }
      if (e.t === 'hp') showReact(trainerMood(e, lastEffect, { coach: coachRef.current, talking: talker != null }))
      if (e.t === 'hp') lastEffect = null
      if (e.t === 'attack') lastAttacker.current = { side: e.side, index: shownRef.current.active[e.side] }
      if (e.t === 'faint' && lastAttacker.current && lastAttacker.current.side !== e.side) statOf(lastAttacker.current.side, lastAttacker.current.index).kos++
      if (e.t === 'faint') kos.current.push({ turn: Math.max(1, turnNo.current - 1), side: e.side, by: lastAttacker.current && lastAttacker.current.side !== e.side ? { ...lastAttacker.current } : null })
      if (e.t === 'attack') {
        // Cada golpe com a sua animação (move_anims.json + moveAnim.js), nas cores do tipo:
        // os de status também (Swords Dance sobe, Toxic no alvo, Rain Dance no campo...).
        const entry = anims.current?.[e.slug]
        const rules = active(battle, e.side).moves.find((m) => m.slug === e.slug)?.rules
        const self = rules?.t === 'self' || rules?.h
        const [kind, icon, variant] =
          entry ?? (e.category === 'status' ? [self ? 'boost' : 'status', null, 0] : [moveAnim(e.slug, e.type, e.category), null, 0])
        // A animação nova (como no Black & White): câmera, fases, efeitos desenhados saindo da boca ou da frente.
        // O nome do simulador (inferno-overdrive, g-max-wildfire...) vira o da animação.
        const fxSlug = fxKey(e.slug, e.category, (k) => Boolean(moveFx.current?.[k]))
        const recipe = moveFx.current?.[fxSlug]
        if ((recipe || HAND_MOVES[fxSlug]) && moveFx.current && canPlayFx()) stopIdle()
        const stage = (recipe || HAND_MOVES[fxSlug]) && moveFx.current && canPlayFx() && world.current && fxCanvas.current && field.current
          ? measureStage(field.current, [sprites[0].current, sprites[1].current], [0, 1].map((i) => String(shownRef.current.form[i] ?? battle.sides[i].team[shownRef.current.active[i]]?.id)), fxAnchors.current)
          : null
        if (stage) {
          if (e.category !== 'status') lastHit.current = typeColor(e.type)
          const plan2 = fxForMove({ slug: fxSlug, type: e.type, category: e.category, self, entry, recipe, from: e.side, seed: turnNo.current, stage, boosts: active(battle, e.side).boosts })
          // Um golpe por vez: o anterior termina antes.
          await fxRunning
          if (!live.current) return
          fxRunning = runFx({ field: field.current, world: world.current, canvas: fxCanvas.current, spriteEls: [sprites[0].current, sprites[1].current], plan: plan2, rate: fast(1000) / 1000, live: () => live.current })
          // O dano (a vida caindo) começa no impacto (quando o alvo reage), não depois da animação inteira; a volta e o
          // piscar terminam por cima. Igual ao app.
          const hits = (plan2.sprites ?? []).filter((x) => x.who === 'T' && ['tint', 'move', 'flash'].includes(x.k)).map((x) => x.t0)
          const hitAt = hits.length ? Math.min(...hits) : null
          if (hitAt == null || hitAt >= plan2.dur - 50) await fxRunning
          else await wait(hitAt + 120)
          if (!live.current) return
          continue
        }
        const plan = fxPlan(kind, e.type, e.side, centerOf(e.side), centerOf(1 - e.side), icon, variant)
        if (!SELF_KINDS.has(kind)) pulse(sprites[e.side].current, CONTACT.has(kind) ? `battle-dash-${e.side}` : `battle-lunge-${e.side}`, 450)
        setEffect({ plan, color: typeColor(e.type), key: ++effectKey.current })
        if (e.category !== 'status') lastHit.current = typeColor(e.type)
        if (plan.shake) pulse(field.current, 'battle-shake', 650)
        if (plan.flash) setTimeout(() => live.current && setFlash((n) => n + 1), 250)
        await wait(plan.duration + 80)
        if (!live.current) return
        setEffect(null)
      } else if (e.t === 'status') {
        setShown((s) => ({ ...s, status: s.status.map((side, i) => (i === e.side ? side.map((x, j) => (j === s.active[i] ? e.status : x)) : side)) }))
      } else if (e.t === 'heal') {
        logHp(e.side, e.index, e.hp)
        setShown((s) => ({
          ...s,
          hp: s.hp.map((side, i) => (i === e.side ? side.map((hp, j) => (j === e.index ? e.hp : hp)) : side)),
          fainted: s.fainted.map((f, i) => (i === e.side && e.index === s.active[i] ? false : f)),
        }))
        await wait(500)
      } else if (e.t === 'miss') {
        // Errou: quem ataca dá o passo à toa, o alvo pula de lado e sobe um "Errou!" pequeno. Igual ao app.
        pulse(sprites[e.side].current, `battle-lunge-${e.side}`, 450)
        pulse(sprites[1 - e.side].current, `battle-dodge-${1 - e.side}`, 520)
        if (canPlayFx()) {
          const pop = { ...centerOf(1 - e.side), miss: true, n: Date.now() + Math.random() }
          setPops((list) => [...list.slice(-3), pop])
          setTimeout(() => live.current && setPops((list) => list.filter((x) => x.n !== pop.n)), 1000)
        }
        await wait(420)
      } else if (e.t === 'text') {
        // Estágio do atributo na caixa de HP, junto com o texto (o fim do turno confere com o motor).
        const by = BOOST_TEXT[e.key]
        const who = e.args?.[0]?.side
        if (by && (who === 0 || who === 1))
          setShown((s) => ({
            ...s,
            boosts: s.boosts.map((b, i) => (i === who ? { ...b, [e.args[1]]: Math.max(-6, Math.min(6, (b[e.args[1]] ?? 0) + by)) } : b)),
          }))
        if (e.key === 'statsReset') setShown((s) => ({ ...s, boosts: [{}, {}] }))
        // O status na vez dele, como nos jogos (chamas da queimadura, bolhas do veneno, Zzz, faíscas...). Igual ao app.
        if (STATUS_TEXT_SCENE[e.key] && (who === 0 || who === 1)) await playScene(STATUS_TEXT_SCENE[e.key], who)
        if (!live.current) return
        // Golpe crítico: o clarão e a tela tremendo (igual ao app).
        if (e.key === 'crit') {
          setFlash((n) => n + 1)
          // O carimbo "CRÍTICO!" estoura em cima de quem levou o golpe (o HP vem antes do texto) e some subindo. Igual ao app.
          if (canPlayFx()) {
            const stamp = { ...(lastAt.current ?? { x: 76, y: 44 }), n: Date.now() }
            setCritStamp(stamp)
            setTimeout(() => live.current && setCritStamp((c) => (c?.n === stamp.n ? null : c)), 950)
          }
          pulse(field.current, 'battle-shake', 650)
          buzz()
        }
        // Item segurado em ação (Leftovers, Sitrus Berry, Focus Sash...): a mesma faixa das habilidades, com o texto junto.
        if (ITEM_KEYS.has(e.key) && (who === 0 || who === 1) && e.args[1]) {
          const shownItem = { side: who, name: e.args[0].name, ability: `🎒 ${e.args[1]}`, k: Date.now() }
          setAbility(shownItem)
          setTimeout(() => setAbility((a) => (a?.k === shownItem.k ? null : a)), 2200)
        }
        // Habilidade em ação: a faixa do lado do Pokémon, como nos jogos.
        if (e.key === 'abilityShow' && (who === 0 || who === 1)) {
          const shownAbility = { side: who, name: e.args[0].name, ability: e.args[1], k: Date.now() }
          setAbility(shownAbility)
          addLog({ kind: 'text', side: who, text: `${t('Habilidade')} · ${e.args[0].name}: ${e.args[1]}` })
          setTimeout(() => setAbility((a) => (a?.k === shownAbility.k ? null : a)), 2200)
          // Como no Black & White: só a faixa (sem repetir "Habilidade de Fulano!" na caixa de texto).
          await wait(900)
          continue
        }
        const line = format(e, wild)
        if (!line) continue
        // "Fulano ganhou X de XP!": a barra enche com o som subindo, depois do texto aparecer (como no Black & White).
        if (e.key === 'gainExp' && who === 0) {
          const counted = [...shownRef.current.hp[1]]
          setTimeout(() => {
            if (!live.current) return
            setExpFoe(counted)
            playSound('exp', 0.45)
          }, fast(300))
        }
        addLog({ kind: 'text', side: who, text: line })
        // Não cabe na caixa: em partes, uma depois da outra (como nos jogos; a caixa não aumenta).
        for (const page of dialogPages(line, dialogRef.current)) {
          if (!live.current) return
          setText(page)
          await new Promise((resolve) => {
            const id = setTimeout(resolve, fast(STEP_MS * (TEXT_FACTOR[usePrefs.getState().textSpeed] ?? 1)))
            skip.current = () => (clearTimeout(id), resolve())
          })
          skip.current = null
        }
      } else if (e.t === 'hp') {
        logHp(e.side, shownRef.current.active[e.side], e.hp)
        // O número do dano (ou da cura, em verde) subindo do Pokémon.
        const was = shownRef.current.hp[e.side][shownRef.current.active[e.side]]
        lastAt.current = centerOf(e.side)
        if (was !== e.hp && canPlayFx()) {
          const pop = { ...lastAt.current, v: e.hp - was, n: Date.now() + Math.random() }
          setPops((list) => [...list.slice(-3), pop])
          setTimeout(() => live.current && setPops((list) => list.filter((x) => x.n !== pop.n)), 1000)
        }
        pulse(sprites[e.side].current, 'battle-hurt', 520)
        // O impacto do golpe na cor do tipo, bem onde ele acerta (só quando perde HP depois de um ataque).
        if (lastHit.current && e.hp < shownRef.current.hp[e.side][shownRef.current.active[e.side]]) {
          const at = centerOf(e.side)
          setImpact({ ...at, color: lastHit.current, n: Date.now() })
          lastHit.current = null
        }
        setShown((s) => ({ ...s, hp: s.hp.map((side, i) => (i === e.side ? side.map((hp, j) => (j === s.active[i] ? e.hp : hp)) : side)) }))
        // Espera piscar e a barra de HP descer.
        await wait(550)
      } else if (e.t === 'faint') {
        // Desmaio como no jogo: a câmera chega perto, ele escurece e afunda (a cena nova).
        await playScene('faint', e.side)
        if (!live.current) return
        setShown((s) => ({ ...s, fainted: s.fainted.map((f, i) => (i === e.side ? true : f)) }))
        const foeLeft = shownRef.current.hp[1].filter((h, k) => k !== shownRef.current.active[1] && h > 0).length
        showReact(trainerMood(e, null, { coach: coachRef.current, foeLeft }))
      } else if (e.t === 'switch') {
        // Personagem importante (chefe com tela VS): fala no meio da batalha, como nos jogos, quando manda o último Pokémon.
        // Na história do Pokelike, a fala daquele momento da trama (taunt); fora dela, uma das falas comuns.
        if (e.side === 1 && !lastWords.current
          && isLastStand({ boss: vs?.name, teamSize: battle.sides[1].team.length, othersAlive: battle.sides[1].team.filter((_, k) => k !== e.index && shownRef.current.hp[1][k] > 0).length })) {
          lastWords.current = true
          setReact(null)
          setLastStand(true)
          musicSpeed(LAST_STAND_SPEED)
          // O treinador aparece ao lado do Pokémon dele enquanto fala (como nos jogos) e depois sai.
          if (coachRef.current) {
            setTalker('in')
            await wait(380)
          }
          for (const words of taunt.length ? taunt : [`${vs.name}: ${t(LAST_LINES[(vs.name.length + battle.sides[1].team.length) % LAST_LINES.length])}`]) {
            setText(words)
            addLog({ kind: 'text', side: 1, text: words })
            await new Promise((resolve) => {
              const id = setTimeout(resolve, fast(1800))
              skip.current = () => (clearTimeout(id), resolve())
            })
            skip.current = null
            if (!live.current) return
          }
          if (coachRef.current) {
            setTalker('out')
            await wait(480)
            setTalker(null)
          }
        }
        // Volta para a Poké Ball (se não desmaiou) e o outro sai dela.
        const gone = shownRef.current.fainted[e.side]
        if (!gone && shownRef.current.active[e.side] !== e.index && !(await playScene('recall', e.side))) {
          playSound('recall')
          setSide(setPoke, e.side, 'recall')
          await wait(380)
        }
        setSide(setPoke, e.side, 'hidden')
        setShown((s) => ({
          ...s,
          active: s.active.map((a, i) => (i === e.side ? e.index : a)),
          fainted: s.fainted.map((f, i) => (i === e.side ? false : f)),
          form: s.form.map((f, i) => (i === e.side ? null : f)),
          dmax: s.dmax.map((d, i) => (i === e.side ? false : d)),
          boosts: s.boosts.map((b, i) => (i === e.side ? {} : b)),
          tera: s.tera.map((x, i) => (i === e.side ? '' : x)),
        }))
        // Espera a tela trocar de Pokémon e ele sai da Poké Ball (a cena nova; sem ela, a de antes).
        await new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve)))
        if (!(await playScene('sendout', e.side))) await release(e.side)
      } else if (e.t === 'mega') {
        // A fanfarra da Mega e, dali até o fim da batalha, o tema épico. Igual ao app.
        playSound('mega', 0.8, syncedStart(useBattleSpeed.getState().speed))
        if (!isPlaying('mega_theme')) startMusic('mega_theme')
        // Como nos jogos: a aura envolve o Pokémon, ele muda no meio dela e ela some.
        setMorph({ side: e.side, kind: 'mega', n: Date.now() })
        await wait(700)
        setFlash((n) => n + 1)
        setShown((s) => ({ ...s, form: s.form.map((f, i) => (i === e.side ? e.id : f)) }))
        await wait(650)
        setMorph(null)
      } else if (e.t === 'form') {
        // Forma que muda na batalha (Aegislash, Mimikyu, Darmanitan, Palafin...).
        setShown((s) => ({ ...s, form: s.form.map((f, i) => (i === e.side && !s.dmax[i] ? e.id : f)) }))
        await wait(400)
      } else if (e.t === 'dmax') {
        if (e.on) {
          // A orquestra gigante: a fanfarra e, dali até o fim da batalha, o tema dela. Igual ao app.
          playSound('dmax', 0.85, syncedStart(useBattleSpeed.getState().speed))
          if (!isPlaying('dmax_theme')) startMusic('dmax_theme')
          setMorph({ side: e.side, kind: 'dmax', n: Date.now() })
          await wait(700)
        }
        setShown((s) => ({ ...s, form: s.form.map((f, i) => (i === e.side ? e.id : f)), dmax: s.dmax.map((d, i) => (i === e.side ? e.on : d)) }))
        await wait(e.on ? 650 : 700)
        if (e.on) setMorph(null)
      } else if (e.t === 'tera') {
        setMorph({ side: e.side, kind: 'tera', n: Date.now(), type: e.type || 'normal' })
        await wait(700)
        setFlash((n) => n + 1)
        setShown((s) => ({ ...s, tera: s.tera.map((x, i) => (i === e.side ? e.type || 'normal' : x)) }))
        await wait(650)
        setMorph(null)
      } else if (e.t === 'ball') {
        // Battle Factory: a bola no selvagem; ele entra nela, ela balança (até 3 vezes) e pega ou abre.
        playSound('throw')
        setSide(setBallKind, 1, e.ball || 'poke-ball')
        setSide(setBall, 1, 'catch')
        await wait(520)
        playSound('recall')
        setSide(setPoke, 1, 'recall')
        await wait(380)
        setSide(setPoke, 1, 'hidden')
        setSide(setBall, 1, 'still')
        // Captura crítica: a bola brilha dourada e balança uma vez só.
        if (e.crit) {
          playSound('shiny')
          setSide(setBall, 1, 'crit')
          await wait(700)
        }
        for (let k = 0; k < e.shakes; k++) {
          await wait(250)
          // O 3º balanço é o mais tenso: mais forte e mais lento (como nos jogos). Igual ao app.
          const tense = !e.crit && k === 2
          setSide(setBall, 1, e.crit ? 'critshake' : tense ? 'shake3' : 'shake')
          await wait(tense ? 680 : 520)
          setSide(setBall, 1, e.crit ? 'crit' : 'still')
        }
        await wait(300)
        if (e.caught) {
          setSide(setBall, 1, 'caught')
          buzz('medium')
        } else await release(1)
      } else if (e.t === 'weather') {
        // O cenário muda com o clima (céu, chão, chuva caindo...).
        setShown((s) => ({ ...s, weather: e.weather }))
        await wait(600)
      } else if (e.t === 'terrain') {
        // Terreno (do lugar ou de um golpe): o chão do campo muda.
        setShown((s) => ({ ...s, terrain: e.terrain }))
        await wait(500)
      } else if (e.t === 'place') {
        // O efeito do lugar (Battle Factory): diamantes caindo, névoa tóxica...
        setShown((s) => ({ ...s, place: e.place }))
        await wait(500)
      }
    }
    // A última animação termina antes do menu voltar.
    await fxRunning
    // Fim do turno: o clima e o terreno com os turnos que faltam, no registro.
    if (events.some((e) => e.t === 'attack'))
      for (const [name, turns] of fieldLines(battle))
        addLog({ kind: 'field', text: `${t(name)}: ${turns > 0 ? (turns === 1 ? t('último turno') : t('{0} turnos restantes').replace('{0}', turns)) : t('sem fim')}` })
    } finally {
      actionBusy.current = false
      if (live.current) {
        setShown({active:battle.sides.map(s=>s.active),hp:battle.sides.map(s=>s.team.map(m=>m.hp)),status:battle.sides.map(s=>s.team.map(m=>m.status)),fainted:battle.sides.map(s=>s.team[s.active].hp<=0),form:battle.sides.map(s=>{const mon=s.team[s.active];return mon.dmax>0?mon.gmax??mon.id:mon.id}),dmax:battle.sides.map(s=>s.team[s.active].dmax>0),weather:battle.weather,terrain:battle.terrain??'',place:battle.place??'',boosts:battle.sides.map(s=>boostsOf(s.team[s.active])),tera:battle.sides.map(s=>teraOf(s.team[s.active]))})
        setEffect(null)
        skip.current = null
        setBusy(false)
        setMenu(battle.needSwitch ? 'party' : 'main')
        if (battle.winner != null && !finished.current) {
          finished.current = true
          // Fim: a música para; vencendo, a fanfarra.
          stopMusic()
          if (battle.winner === (online?.side ?? 0)) playSound('victory', 0.7)
          if (!online) onFinish?.(coachRef.current?.id ?? null)
        }
        redraw((n) => n + 1)
      }
    }
  }

  // Começo: as habilidades de clima de quem entrou (Drizzle, Drought...).
  const opening = useRef(null)
  useEffect(() => {
    if (online) return
    const withIntro = intro != null
    // Com a abertura, quem entrou já saiu da Poké Ball nela: sem repetir o "enviou".
    const events = (opening.current ??= startBattle(battle)).filter((e) => !withIntro || (e.t !== 'switch' && e.key !== 'go' && e.key !== 'foeSent'))
    if (!events.length && !withIntro) return
    actionBusy.current = true
    setBusy(true)
    const id = setTimeout(async () => {
      try {
        if (withIntro) await runIntro()
        if (!live.current) return
        if (events.length) await play(events)
        else {
          actionBusy.current = false
          setBusy(false)
        }
      } catch {
        if (live.current) setText(t('Não foi possível exibir esta ação.'))
      }
    }, withIntro ? 0 : STEP_MS)
    return () => clearTimeout(id)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [battle])

  useEffect(() => {
    if (!online || online.round === seenRound.current) return
    seenRound.current = online.round
    const events = online.events, before = online.before
    setBusy(true)
    const played = online.onPlayed
    queued.current = queued.current.then(() => live.current ? play(events, before) : undefined).then(() => { if (live.current) played?.() }).catch(() => { if(live.current) setText(t('Não foi possível exibir esta ação.')) })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [online?.round])

  // Seu Pokémon desmaiou: a lista abre sozinha.
  useEffect(() => {
    if (!busy && battle.needSwitch) setText(t('Escolha o próximo Pokémon.'))
  }, [busy, battle.needSwitch])

  const me = battle.sides[0].team[shown.active[0]]
  const foe = battle.sides[1].team[shown.active[1]]
  // O alarme de vida baixa (como nos jogos): toca enquanto o seu está no vermelho, até a batalha acabar.
  const myHp = shown.hp[0][shown.active[0]]
  lowHpAlarm(battle.winner == null && me?.maxHp > 0 && myHp > 0 && myHp / me.maxHp <= 0.2)
  const scene = battleScene(battle.scene, battle.seed ?? battle.turn)
  const current = active(battle, 0)
  // Na Rotação, quem vai girar para a frente mostra os golpes dele.
  const mover = rotatePick != null && battle.sides[0].team[rotatePick] ? battle.sides[0].team[rotatePick] : current
  const usable = usableMoves(current)
  const waiting = !busy && !online?.locked && battle.winner == null
  // Golpe em sequência (Outrage, recarga, 2º turno de Solar Beam...): sem escolha, sai sozinho.
  const locked = waiting && !online && !battle.needSwitch ? lockedMove(battle) : null

  // Efetividade (como nos jogos): nos golpes, nas fraquezas do inimigo e na troca.
  const [typeData, setTypeData] = useState(null)
  useEffect(() => {
    getTypes()
      .then(setTypeData)
      .catch(() => {})
  }, [])
  const typeEff = (type, types) => (typeData ? damageTaken(types, typeData)[type] : 1)
  const rival = active(battle, 1)
  const foeWeak = typeData ? weaknesses(rival.types, ALL_TYPES, typeEff) : []
  const bagPockets = [
    { id: 'medicine', label: 'Remédios', img: 'potion', ball: false },
    { id: 'balls', label: 'Poké Balls', img: 'poke-ball', ball: true },
    // Os itens X (como nos jogos, o bolso "Itens de batalha").
    { id: 'battle', label: 'Itens de batalha', img: 'x-attack', x: true },
  ].map((pocket) => ({
    ...pocket,
    items: ITEMS.filter((it) => (pocket.x ? Boolean(it.x) : !it.x && Boolean(it.ball) === pocket.ball) && (battle.bags[0][it.slug] ?? 0) > 0).map((it) => ({
      id: it.slug,
      name: it.name,
      count: battle.bags[0][it.slug] ?? 0,
      icon: spriteUrl(`items/${it.slug}.png`),
      help: itemHelp(it, battle.healPct),
      disabled: !battle.sides[0].team.some((_, i) => canUseItem(battle, 0, it.slug, i)),
      use: it.ball ? t('JOGAR') : t('USAR'),
      // A bola vai direto no selvagem; o item X, em quem está em campo; os remédios perguntam em quem.
      onUse: () => (setBagPick(null), it.ball ? throwBall(it.slug) : it.x ? applyX(it.slug) : (setItem(it.slug), setPartyPick(null), setSummary(null), setMenu('party'))),
    })),
  }))
  const bagPicked = bagPockets.flatMap((p) => p.items).find((it) => it.id === bagPick)

  const options = [
    ['mega', 'Mega Evolução'],
    ['tera', 'Tera'],
    ['dmax', current.gmax ? 'Gigantamax' : 'Dynamax'],
    ['z', 'Movimento Z'],
  ].filter(([kind]) => kind === current.gimmick).filter(([kind]) => kind === 'z'
    ? current.moves.some((_, i) => canGimmick(battle, 0, kind, i))
    : canGimmick(battle, 0, kind))
  const selected = gimmickPick?.id === current.id && options.some(([kind]) => kind === gimmickPick.kind)
    ? gimmickPick.kind : 'none'
  const act = async (resolve, before = null) => {
    if (actionBusy.current || online?.locked || battle.winner != null) return
    actionBusy.current = true
    setBusy(true)
    try { await play(resolve(), before) }
    catch { if(live.current) setText(t('Não foi possível executar esta ação. Escolha novamente.')) }
    finally { actionBusy.current=false; if(live.current) setBusy(false) }
  }
  useEffect(() => {
    if (!locked) return undefined
    setText(t('{0} continua com {1}!').replace('{0}', current.name).replace('{1}', locked.name))
    const id = setTimeout(() => {
      const before = [active(battle, 0).id, active(battle, 1).id]
      act(() => playTurn(battle, { move: Math.max(0, locked.index), gimmick: 'none' }, hit), before)
    }, 900)
    return () => clearTimeout(id)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [locked?.slug, battle.turn, waiting])
  const fight = (i) => {
    if (actionBusy.current || busy || battle.needSwitch || online?.locked) return
    const before = [active(battle, 0).id, active(battle, 1).id]
    const gimmick = rotatePick != null ? 'none' : selected
    const rotate = rotatePick
    setGimmickPick(null)
    setRotatePick(null)
    if (online) return online.onAction({ kind: 'move', index: i, gimmick })
    act(() => playTurn(battle, { move: i, gimmick, ...(rotate != null ? { rotate } : {}) }, hit), before)
  }
  // Os outros da roda que podem girar para a frente (de pé).
  const rotateOptions = battle.rotation && battle.rotationTrio ? battle.rotationTrio[0].filter((i) => i !== battle.sides[0].active && battle.sides[0].team[i]?.hp > 0) : []
  const maxed = current.dmax > 0 || selected === 'dmax'
  const choose = (i) => {
    if (actionBusy.current || busy || online?.locked) return
    setGimmickPick(null)
    setPartyPick(null)
    setSummary(null)
    if (online) return online.onAction({ kind: 'switch', index: i })
    if (item) {
      setItem(null)
      return act(() => playTurn(battle, { item, target: i }, hit))
    }
    return act(() => battle.needSwitch ? replace(battle, i) : battle.shiftPending ? shiftSwitch(battle, i) : playTurn(battle, { switch: i }, hit))
  }
  /** O item X vai direto em quem está em campo (como nos jogos). */
  const applyX = (slug) => {
    if (actionBusy.current || busy || online?.locked) return
    setGimmickPick(null)
    return act(() => playTurn(battle, { item: slug, target: battle.sides[0].active }, hit))
  }
  const throwBall = (slug) => {
    if (actionBusy.current || busy || online) return
    setMenu('main')
    return act(() => playTurn(battle, { item: slug, target: battle.sides[1].active }, hit))
  }
  const run = () => {
    if (window.confirm(t('Fugir da batalha? Conta como derrota.'))) {
      if (online) online.onClose()
      else play(forfeit(battle))
    }
  }

  // Onde cada Pokémon fica (como no port): o mundo de 960 × 540 do campo 16:9.
  const portStage = anchorsTable ? fxStage(anchorsTable, String(shown.form[0] ?? me.id), String(shown.form[1] ?? foe.id)) : null
  // O menu e os golpes ficam dentro do campo, embaixo à direita (como no port de Black & White: tudo numa tela só).
  const controlsGrid = (
waiting && online?.waitForSwitch
          ? null
          : waiting && menu === 'bag' && bagPicked
            // Tocou num item: USAR (ou JOGAR) e CANCELAR nos botões fixos.
            ? <MenuGrid>
                <MenuButton testId="bag-use" disabled={bagPicked.disabled} onClick={() => bagPicked.onUse(bagPicked)}>{bagPicked.use ?? t('USAR')}</MenuButton>
                <MenuButton testId="bag-cancel" onClick={() => setBagPick(null)}>CANCELAR</MenuButton>
              </MenuGrid>
          : waiting && battle.shiftPending && menu === 'main'
            ? <MenuGrid>
                <MenuButton testId="shift-yes" onClick={() => (setItem(null), setPartyPick(null), setSummary(null), setMenu('party'))}>SIM</MenuButton>
                <MenuButton testId="shift-no" onClick={() => act(() => shiftSwitch(battle, null))}>NÃO</MenuButton>
              </MenuGrid>
          : waiting && !locked && !online?.waitForSwitch && menu === 'main' && !battle.needSwitch
            ? <MenuGrid>
                <MenuButton onClick={() => (usable.length ? setMenu('fight') : fight(-1))}>LUTAR</MenuButton>
                <MenuButton disabled={Boolean(online)} onClick={() => setMenu('bag')}>BOLSA</MenuButton>
                <MenuButton onClick={() => (setItem(null), setPartyPick(null), setSummary(null), setMenu('party'))}>POKÉMON</MenuButton>
                {battle.rotation
                  ? <MenuButton testId="battle-rotate" disabled={!rotateOptions.length} onClick={() => setMenu('rotate')}>🔄 GIRAR</MenuButton>
                  : <MenuButton onClick={run}>FUGIR</MenuButton>}
              </MenuGrid>
            : waiting && !locked && menu === 'rotate'
              ? <MenuGrid>
                  {rotateOptions.map((i) => {
                    const m = battle.sides[0].team[i]
                    return <MenuButton key={i} testId={`rotate-${i}`} onClick={() => { setRotatePick(i); setMenu('fight') }}>🔄 {m.name}</MenuButton>
                  })}
                </MenuGrid>
            : waiting && !locked && menu === 'fight'
              ? <div className="relative grid h-full grid-cols-2 grid-rows-2 gap-1.5" data-testid="moves">
            {mover.moves.map((m, i) => {
              const eff = moveEffect(hit, mover, rival, m)
              const z = selected === 'z' && canGimmick(battle, 0, 'z', i)
              const max = maxed && m.category !== 'status'
              return (
                <MoveButton
                  key={m.slug}
                  onFocusMove={() => setFocusMove(i)}
                  testId={`battle-single-move-${i}`}
                  disabled={m.pp <= 0 || m.disabled}
                  onClick={() => fight(i)}
                  onHold={() => setMoveInfo({ move: m, foe: rival.name, damage: damageRange(hit, mover, rival, m, shown.weather), crit: critChance(mover, m), eff })}
                  color={typeColor(m.type)}
                  kind={t(m.type.charAt(0).toUpperCase() + m.type.slice(1)).toUpperCase()}
                  label={z ? Z_MOVES[m.type] : max ? MAX_MOVES[m.type] : m.name}
                  note={(z || max) ? `${m.name} · ${t('Poder')} ${z ? zPower(m.power) : maxPower(m.power, m.type)}` : null}
                >
                    <span className="opacity-90">{`PP ${m.pp}/${m.maxPp}`}</span>
                    {/* A chance de crítico (dano 1,5×). */}
                    {!z && !max && critChance(mover, m) != null && <span className="tabular-nums opacity-90" title={t('Chance de crítico')} data-testid="crit-chance">💥{critChance(mover, m)}%</span>}
                    {(() => {
                      const range = !z && !max ? damageRange(hit, mover, rival, m, shown.weather) : null
                      return range && <span className="tabular-nums opacity-95" data-testid="damage-range">{range[0] === range[1] ? `${range[0]}%` : `${range[0]}–${range[1]}%`}</span>
                    })()}
                    <EffectTag eff={eff} />
                </MoveButton>
              )
            })}
            {/* A mecânica (Mega, Z, Dynamax, Tera): o botão redondo no meio dos 4 golpes; ligado, ativa no ataque. */}
            {(rotatePick != null ? [] : options).map(([kind, label]) => (
              <button
                key={kind}
                type="button"
                onClick={() => setGimmickPick(selected === kind ? null : { id: current.id, kind })}
                aria-pressed={selected === kind}
                aria-label={`${t(label)}${kind === 'tera' ? ` ${current.teraType}` : ''}`}
                className={`gimmick-button gimmick-${kind} absolute left-1/2 top-1/2 z-10 flex h-14 w-14 -translate-x-1/2 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border-[3px] text-xs font-black ${selected === kind ? 'on text-white' : ''}`}
                data-testid={kind}
              >
                {{ mega: 'MEGA', dmax: 'MAX', tera: 'TERA', z: 'Z' }[kind]}{selected === kind ? ' ✓' : ''}
              </button>
            ))}
                </div>
              : null
  )
  const controlsFooter = (
waiting && !locked && (menu === 'fight' || menu === 'rotate') ? <MenuButton onClick={() => { setRotatePick(null); setMenu('main') }} className="h-full w-full text-sm">Voltar</MenuButton>
          : waiting && menu === 'bag'
            ? <MenuButton testId="bag-close" onClick={() => { setBagPick(null); setMenu('main') }} className="h-full w-full text-sm">Voltar</MenuButton>
          : null
  )
  return (
    <BattleWithLog log={log} summary={!busy && battle.winner != null ? <BattleSummary battle={battle} stats={stats.current} turns={turnNo.current - 1} kos={kos.current} /> : null}>
    <MoveInfo info={moveInfo} onClose={() => setMoveInfo(null)} />
    {/* Vindo da Poké Ball, ela já revela a batalha: sem outro efeito por cima. */}
    {/* No celular: deitado e em tela cheia (.battle-full); em pé, o aviso para girar. Igual ao app. */}
    <div className="rotate-hint fixed inset-0 z-[45] flex-col items-center justify-center gap-3 bg-[#05070d] text-center text-white" data-testid="rotate-hint">
      <span className="rotate-phone text-5xl" aria-hidden="true">📱</span>
      <span className="font-display text-lg font-semibold">{t('Gire o celular para batalhar')}</span>
    </div>
    <div className={`${fromBall ? '' : 'screen-fade '}battle-full max-w-3xl select-none max-lg:mx-auto`} data-testid="battle-full">
      {/* Campo */}
      <div
        ref={field}
        // Tocar em qualquer lugar do campo passa o texto (como tocar na caixa); sem texto passando, o toque segue normal.
        onClickCapture={(e) => { if (skip.current) { e.stopPropagation(); skip.current() } }}
        className={`battle-field port-field relative aspect-video overflow-clip rounded-2xl border-4 hud-edge${lastStand && battle.winner == null ? ' last-stand' : ''}`}
        style={{ background: '#9fdcff' }}
        data-layout="bw"
      >
        {/* Como no Black & White: o adversário lá atrás à direita (menor), o seu de costas na frente à esquerda (grande, cortado pela caixa do texto). */}
        {/* O mundo da batalha (fundo, clima, bases, Pokémon, treinadores): a câmera dos golpes move tudo junto. */}
        {/* A câmera viva do Black & White 2: enquanto você escolhe, ela aproxima e afasta devagar (idleCam). */}
        <div ref={idleCam} className="absolute inset-0" style={{ transformOrigin: '50% 60%' }} data-testid="idle-cam">
        <div ref={world} className="absolute inset-0 origin-top-left" data-testid="battle-world">
        <BattleBackground weather={shown.weather} scene={scene} layout="bw" bleed />
        {/* No ginásio (e na sala da Elite) do tipo: brasas, faíscas, bolhas... Igual ao app. */}
        {/^(gym|elite)-/.test(scene ?? '') && GYM_AMBIENCE[scene.replace(/^(gym|elite)-/, '')] && canPlayFx() && <MapAmbience scene={scene} />}
        {/* Clima, terreno e efeito do lugar fazem parte do cenário: atrás dos Pokémon e das caixas. */}
        <WeatherFx weather={shown.weather} terrain={shown.terrain} place={shown.place} />
        {/* Como no port de Black & White: o adversário no meio-direita, no tamanho do sprite dele; o seu de costas à esquerda,
            grande e cortado embaixo (fxStage, pelo fx_anchors.json). Sem os dados, as caixas de antes. */}
        {[1, 0].map((side) => {
          const mon = side === 1 ? foe : me
          const id = shown.form[side] ?? mon.id
          const spot = portStage?.[side === 1 ? 'far' : 'near']
          const extras = (
            <>
              {glow?.side === side && spot?.box && (
                <div key={glow.n} className="ground-glow pointer-events-none absolute" data-testid="ground-glow"
                  style={{ left: `${((spot.x - spot.box.left - spot.box.w * 0.45) / spot.box.w) * 100}%`, top: `${(((spot.ground ?? spot.y) - spot.box.top - spot.box.w * 0.12) / spot.box.h) * 100}%`, width: '90%', height: `${((spot.box.w * 0.24) / spot.box.h) * 100}%` }} />
              )}
              {morph?.side === side && <Morph key={morph.n} kind={morph.kind} type={morph.type} />}
              {shine?.side === side && <Sparkles key={shine.n} />}
              {burst?.side === side && <BallBurst key={burst.n} ball={burst.ball} />}
              {ball[side] && <PokeBall side={side} phase={ball[side]} kind={ballKind[side]} />}
            </>
          )
          if (!spot?.box) {
            return (
              <div key={side} className={side === 1 ? 'absolute right-[11%] w-[26%]' : 'absolute bottom-[22%] left-[1%] w-[58%]'} style={side === 1 ? { bottom: `${foeBottom(scene) * 100}%` } : undefined}>
                <PlatformBase scene={scene} side={side === 1 ? 'foe' : 'mine'} scale={battleScale(byId?.get(id)?.height)} />
                <div className={`poke-${poke[side] || 'shown'}${side === 1 && reveal ? ' wild-reveal' : ''}`}>
                  <BattleSprite ref={sprites[side]} mon={mon} id={id} dmax={shown.dmax[side]} tera={shown.tera[side]} back={side === 0} fainted={shown.fainted[side]} byId={byId} variant={spriteVariant(id, shown.weather) || (id === mon.id ? mon.variant ?? "" : "")} />
                </div>
                {extras}
              </div>
            )
          }
          const pct = (v, total) => `${(v / total) * 100}%`
          const W0 = portStage.w
          const H0 = portStage.h
          return (
            <div key={side}>
              <div className="absolute" style={{ left: pct(spot.box.left, W0), top: pct(spot.box.top, H0), width: pct(spot.box.w, W0), height: pct(spot.box.h, H0) }} data-testid={`port-${side === 1 ? 'foe' : 'me'}`}>
                <div className={`poke-${poke[side] || 'shown'} h-full w-full${side === 1 && reveal ? ' wild-reveal' : ''}`}>
                  <PortSprite ref={sprites[side]} mon={mon} id={id} back={side === 0} dmax={shown.dmax[side]} tera={shown.tera[side]} fainted={shown.fainted[side]} variant={spriteVariant(id, shown.weather) || (id === mon.id ? mon.variant ?? "" : "")}
                    shade={shadowAlpha(scene, shown.weather)} weather={shown.weather} feet={Math.min(1, Math.max(0, ((spot.ground ?? spot.y) - spot.box.top) / spot.box.h))} />
                </div>
                {extras}
              </div>
            </div>
          )
        })}
        {/* O treinador entra depois da tela de VS (desliza pela direita), fica no lugar do Pokémon dele e sai para mandá-lo. */}
        {intro && coach && !vsOn && (
          <div className={`trainer-foe absolute flex justify-center ${intro.foe === 'out' ? 'trainer-leave-1' : 'trainer-enter-1'}`} style={{ left: '49%', width: '25%', bottom: `${(1 - FX_SCALE.farFeet.y / 540) * 100}%` }} data-testid="foe-trainer">
            <TrainerSprite trainer={coach} height={farPerson(fieldWidth(field)) * 1.25} />
          </div>
        )}
        {react && coach && !talker && !intro && (
          <div className={`absolute z-[12] flex justify-center ${react.out ? 'trainer-leave-1' : 'trainer-enter-1'}`} style={{ right: '1%', width: '22%', bottom: `${(1 - FX_SCALE.farFeet.y / 540) * 100 - 2}%` }} data-testid="foe-react" data-mood={react.mood}>
            <div className={`trainer-${react.mood}`}><TrainerSprite trainer={coach} height={farPerson(fieldWidth(field)) * 1.25} /></div>
            {/* Em cima da cabeça: os pés ficam embaixo da caixa e um adulto tem essa altura. */}
            <Emote mood={react.mood} above={farPerson(fieldWidth(field)) * 1.25 * 0.92} />
          </div>
        )}
        {talker && coach && (
          <div className={`absolute z-[12] flex justify-center ${talker === 'out' ? 'trainer-leave-1' : 'trainer-enter-1'}`} style={{ right: '1%', width: '22%', bottom: `${(1 - FX_SCALE.farFeet.y / 540) * 100 - 2}%` }} data-testid="foe-talker">
            <TrainerSprite trainer={coach} height={farPerson(fieldWidth(field)) * 1.25} />
          </div>
        )}
        {intro && intro.me !== 'gone' && myTrainer && (
          <div className={`absolute bottom-0 left-[2%] ${intro.me === 'out' ? 'trainer-leave-0' : ''}`} data-testid="my-trainer">
            {/* Na frente de tudo (mais perto que o seu Pokémon): a mesma escala de uma pessoa, um pouco maior pela perspectiva. */}
            <TrainerBack trainer={myTrainer} frame={intro.back} box={nearPerson(fieldWidth(field)) * 0.94} />
          </div>
        )}
        </div>
        </div>
        {/* Os efeitos dos golpes, desenhados por cima do mundo (fxRun.js). */}
        <canvas ref={fxCanvas} className="pointer-events-none absolute inset-0 z-[15] h-full w-full" aria-hidden="true" />
        {/* O clima e o terreno com os turnos que faltam (como no registro), no alto do campo. */}
        <FieldChip weather={shown.weather} terrain={shown.terrain} weatherTurns={battle.weatherTurns ?? 0} terrainTurns={battle.terrainTurns ?? 0} />
        {vsOn && <VsSplash me={myTrainer} coach={coach} vs={vsInfo} myName={myName} foeMon={wild ? active(battle, 1) : null} onSkip={() => vsDone.current?.()} />}
        {/* Desmaiou: a caixa dele sai deslizando (como no Black & White). */}
        <div className={`absolute z-20 top-[1.9%] left-[1.25%] w-[31.5%] transition-[opacity,translate] duration-300 ${intro && poke[1] === 'hidden' ? 'opacity-0' : ''} ${shown.fainted[1] ? '-translate-x-[110%] opacity-0' : ''}`} data-fx-hud>
          <button type="button" className="block w-full cursor-pointer text-left" onClick={() => setInspect(1)} aria-label={t('Ver detalhes do adversário')} data-testid="inspect-foe">
            {/* Quantos o treinador tem: a Poké Ball acesa está de pé; apagada, desmaiou (como nos jogos). */}
            <PortHp mon={foe} hp={shown.hp[1][shown.active[1]]} status={shown.status[1][shown.active[1]]} dmax={shown.dmax[1]} hpTestId={online ? "online-hp-" + (1 - online.side) : undefined} />
          </button>
        </div>
        {/* A habilidade em ação: a faixa sai do lado do Pokémon (o adversário à direita, o seu à esquerda), como nos jogos. */}
        {ability && (
          <div key={ability.k} className={`ability-banner absolute z-20 ${ability.side === 1 ? 'ability-banner-1 right-0 top-[30%] rounded-l-lg' : 'ability-banner-0 left-0 bottom-[34%] rounded-r-lg'} bw-box px-3 py-1 text-white`} data-testid="ability-banner">
            <p className="bw-text text-[10px] font-bold leading-tight opacity-90 sm:text-xs" data-no-translate>{ability.name}</p>
            <p className="bw-text text-sm font-black leading-tight sm:text-base" data-no-translate>{ability.ability}</p>
          </div>
        )}
        {effect && <MoveFx key={effect.key} plan={effect.plan} color={effect.color} />}
        {impact && <span key={impact.n} className="move-impact pointer-events-none absolute z-20" style={{ left: `${impact.x}%`, top: `${impact.y}%`, '--c': impact.color }} data-testid="move-impact" />}
        {flash > 0 && <div key={`flash-${flash}`} className="battle-flash pointer-events-none absolute inset-0 bg-white" />}
        {critStamp && <span key={critStamp.n} className="crit-stamp pointer-events-none absolute z-30" style={{ left: `${Math.min(82, Math.max(18, critStamp.x))}%`, top: `${Math.max(12, critStamp.y - 20)}%` }} data-testid="crit-stamp">{t('CRÍTICO!')}</span>}
        {pops.map((p) => p.miss
          ? <span key={p.n} className="dmg-pop miss-pop pointer-events-none absolute z-20" style={{ left: `${p.x}%`, top: `${p.y}%` }} data-testid="miss-pop">{t('Golpe errou!')}</span>
          : <span key={p.n} className={`dmg-pop pointer-events-none absolute z-20 ${p.v > 0 ? 'dmg-pop-heal' : ''}`} style={{ left: `${p.x}%`, top: `${p.y}%` }} data-testid="dmg-pop" data-no-translate>{p.v > 0 ? `+${p.v}` : p.v}</span>)}
        <div className={`absolute z-20 right-[1.25%] bottom-[24%] w-[31.5%] transition-[opacity,translate] duration-300 ${intro && poke[0] === 'hidden' ? 'opacity-0' : ''} ${shown.fainted[0] ? 'translate-x-[110%] opacity-0' : ''}`} data-fx-hud>
          <button type="button" className="block w-full cursor-pointer text-left" onClick={() => setInspect(0)} aria-label={t('Ver detalhes do seu Pokémon')} data-testid="inspect-me">
            <PortHp mon={me} hp={shown.hp[0][shown.active[0]]} status={shown.status[0][shown.active[0]]} dmax={shown.dmax[0]} mine hpTestId={online ? "online-hp-" + online.side : undefined}
              exp={expBarOf(battle, shown.active[0], expFoe)} />
          </button>
        </div>
        {/* A mensagem dentro da tela, embaixo, como nos jogos (tocar passa o texto). */}
        <BattleDialog boxRef={dialogRef} narrow onSkip={() => skip.current?.()}
          text={!busy && online?.message ? t(online.message)
            // A Bolsa: a descrição do item tocado (ou a pergunta) na caixa.
            : waiting && menu === 'bag' ? (bagPicked ? `${bagPicked.name}: ${bagPicked.help}` : t('Escolha um item.'))
            // O time aberto: a pergunta dele na caixa (como no jogo).
            : waiting && menu === 'party' && summary == null ? (battle.needSwitch ? t('Escolha o próximo Pokémon') : item ? t('Usar em qual Pokémon?') : t('Escolha um Pokémon.'))
            // Derrubou o do adversário: a pergunta do "Shift", com quem ele vai mandar (como nos jogos).
            : waiting && battle.shiftPending && menu === 'main' ? (battle.sides[1].team[battle.shiftNext]
              ? t('O adversário vai mandar {0}. Quer trocar de Pokémon?').replace('{0}', `${battle.sides[1].team[battle.shiftNext].name} (${(battle.sides[1].team[battle.shiftNext].types ?? []).map((ty) => t(ty.charAt(0).toUpperCase() + ty.slice(1))).join('/')})`)
              : t('O adversário vai mandar outro Pokémon. Quer trocar de Pokémon?'))
            // Hora de escolher (como no jogo e na dupla): "O que Charizard vai fazer?".
            : waiting && !locked && menu === 'rotate' ? t('Quem gira para a frente?')
            : waiting && !locked && (menu === 'main' || menu === 'fight') && !battle.needSwitch ? `${t('O que')} ${mover.name} ${t('vai fazer?')}`
            // No fim, o recado do resultado também vem na caixa (em partes, se precisar).
            : !busy && battle.winner != null && (endNote || (persona && battle.winner === 0)) ? `${text}${persona && battle.winner === 0 ? ` 💬 ${persona.name}: “${t(persona.beat)}”` : ''}${endNote ? ` ${endNote}` : ''}` : text} />
        {controlsGrid && <div className="port-controls absolute right-[1.25%] bottom-[8.5%] z-30 h-[14.5%] w-[36%]" data-testid="battle-bottom-grid">{controlsGrid}</div>}
        {/* A barra de dicas embaixo (como no port): o que o toque faz e o Voltar. */}
        <div className="port-hint absolute inset-x-0 bottom-0 z-30 flex h-[6.7%] items-center gap-3 px-2 text-[1.6cqw] font-bold" data-testid="battle-bottom-footer">
          <span className="port-key">✋</span>
          {waiting && !locked && menu === 'fight' && current.moves[Math.min(focusMove, current.moves.length - 1)] ? (() => {
            // Na barra de dicas (como no port): a categoria, o poder e a precisão do golpe apontado.
            const m = current.moves[Math.min(focusMove, current.moves.length - 1)]
            return <span className="port-info flex shrink-0 items-center gap-[1.2cqw] text-white" data-testid="move-info-line">
              <span className="rounded-sm px-[0.6cqw]" style={{ background: m.category === 'physical' ? '#c2410c' : m.category === 'special' ? '#1d4ed8' : '#6b7280' }}>{CATEGORY[m.category]?.[0]}</span>
              <span>{`PWR ${m.power || '—'}`}</span>
              <span>{`ACC ${m.accuracy === true || !m.accuracy ? '—' : m.accuracy}`}</span>
              <span className="text-slate-400">{t('Segure: detalhes')}</span>
            </span>
          })() : <span className="shrink-0">{waiting ? t('Toque: escolher') : t('Toque: próximo')}</span>}
          {/* Os efeitos no campo, a velocidade e o registro também ficam aqui (nada embaixo da tela). */}
          <FieldBar battle={battle} bare />
          {controlsFooter && <div className="h-[85%] shrink-0">{controlsFooter}</div>}
        </div>
        {/* A Bolsa e o time abrem por cima do campo (a mesma tela, como no jogo; dá para jogar com o celular de lado). */}
        {waiting && menu === 'bag' && (
          // A Bolsa do Black & White, em bolsos: em cima da caixa de texto (a descrição do item aparece nela); USAR e
          // Voltar nos botões fixos de baixo.
          <div className="panel-in absolute inset-x-0 top-0 bottom-[23.5%] z-30"><BwBag testid="bag" external selected={bagPick} onSelect={setBagPick} pockets={bagPockets} /></div>
        )}
        {waiting && menu === 'party' && summary != null && (
          // Os dados do Pokémon (como no jogo).
          <div className="field-overlay overflow-y-auto">
            <BwSummary data={summaryOf(battle, 0, summary)} onBack={() => setSummary(null)}
              onSwitch={!item && (battle.sides[0].switchOptions ? battle.sides[0].switchOptions.includes(summary) : battle.sides[0].team[summary].hp > 0 && summary !== battle.sides[0].active)
                ? () => { const i = summary; setSummary(null); setPartyPick(null); choose(i) } : null} />
          </div>
        )}
        {waiting && menu === 'party' && summary == null && (
          // A tela do time do Black & White: os 6 cabem exatamente na tela, em cima da caixa de texto (a pergunta aparece
          // nela); tocou num Pokémon, as opções ficam nos botões fixos de baixo (como no jogo).
          // A tela do time na tela inteira (como fora da batalha): a fala e os botões ficam embaixo dela.
          <div className="panel-in absolute inset-0 z-40" data-testid="party-screen">
            <BwParty testid="party" active={battle.sides[0].active} selected={item ? null : partyPick}
              team={battle.sides[0].team.map((m, k) => {
                const match = !item && m.hp > 0 ? switchMatchup(hit, m, rival, typeEff) : null
                return {
                  id: m.id, shiny: m.shiny, name: m.name, level: m.level, status: m.status, hp: m.maxHp > 0 ? m.hp / m.maxHp : 0,
                  sub: m.hp <= 0 ? t('Desmaiado') : <span className="inline-flex items-center gap-[0.8cqw]"><span className="tabular-nums">{m.hp}/{m.maxHp}{heldTag(battle, 0, k)}</span>
                    {match && <span className="flex gap-[0.5cqw]" data-testid="matchup">{match.attack != null && <EffectTag eff={match.attack} prefix={t('Ataca')} />}<DefenseTag mult={match.defense} /></span>}</span>,
                }
              })}
              disabled={(i) => (item ? !canUseItem(battle, 0, item, i) : false)}
              dim={(i) => !item && (battle.sides[0].switchOptions ? !battle.sides[0].switchOptions.includes(i) : battle.sides[0].team[i].hp <= 0 || i === battle.sides[0].active)}
              onPick={(i) => (item ? choose(i) : setPartyPick(i))}
              // Quem está em campo à esquerda; arrastar outro para cima dele troca. Igual ao app.
              leads={[battle.sides[0].active]}
              onMove={item ? undefined : (from, to) => {
                const ok = battle.sides[0].switchOptions ? battle.sides[0].switchOptions.includes(from) : battle.sides[0].team[from].hp > 0 && from !== battle.sides[0].active
                if (to === battle.sides[0].active && ok) { setPartyPick(null); choose(from) }
              }}
              footer={<>
                <p className="party-box flex flex-1 items-center truncate px-[2cqw] text-[2cqw]" data-testid="party-prompt">{battle.needSwitch ? t('Escolha o próximo Pokémon') : item ? t('Usar em qual Pokémon?') : t('Escolha um Pokémon.')}</p>
                {!item && partyPick != null ? <>
                  <MenuButton testId="party-pick" className="party-box !flex-none h-full w-[17%] !text-[1.8cqw]" disabled={battle.sides[0].switchOptions ? !battle.sides[0].switchOptions.includes(partyPick) : battle.sides[0].team[partyPick].hp <= 0 || partyPick === battle.sides[0].active}
                    onClick={() => { const i = partyPick; setPartyPick(null); choose(i) }}>TROCAR</MenuButton>
                  <MenuButton testId="party-info" className="party-box !flex-none h-full w-[17%] !text-[1.8cqw]" onClick={() => setSummary(partyPick)}>DADOS</MenuButton>
                  <MenuButton testId="party-close" className="party-box !flex-none h-full w-[17%] !text-[1.8cqw]" onClick={() => setPartyPick(null)}>CANCELAR</MenuButton>
                </> : !battle.needSwitch && <MenuButton testId="party-back" className="party-box !flex-none h-full w-[17%] !text-[1.8cqw]" onClick={() => { setPartyPick(null); if (item) { setItem(null); setMenu('bag') } else setMenu('main') }}>Voltar</MenuButton>}
              </>} />
          </div>
        )}
      </div>

      <Modal open={inspect != null} onClose={() => setInspect(null)} title={inspect === 1 ? foe.name : me.name}>
        {inspect != null && <MonDetails battle={battle} side={inspect} mon={inspect === 1 ? foe : me} />}
      </Modal>
      {/* Texto e menus: a tela de baixo (como no DS), sempre do mesmo tamanho e cada coisa no seu lugar. */}
      <BottomScreen
        info={waiting && !locked && (menu === 'main' || menu === 'fight' || menu === 'party' && !item) ? <>{menu === 'fight' && <ChoiceLock mon={me} />}<Weak mon={rival} list={foeWeak} /></> : null}
        grid={null}
        footer={null}
        inField
        // As outras escolhas: embaixo dos botões fixos.
        extra={waiting && online?.waitForSwitch ? <Button onClick={() => online.onAction({ kind: 'wait', index: 0 })}>Aguardar troca do amigo</Button>
          : !busy && battle.winner != null && !(keepMine && battle.winner === 0) ? (
          <div className="flex w-full flex-col gap-2">
            {next && <Button color="linear-gradient(90deg,#F59E0B,#DC2626)" onClick={next.onClick}>
              {next.label}
            </Button>}
            {!online && onAgain && <Button color="linear-gradient(90deg,#DC2626,#9333EA)" onClick={onAgain}>
              Batalhar de novo
            </Button>}
            {!online && onRematch && battle.winner !== 0 && <Button color="linear-gradient(90deg,#0EA5E9,#6366F1)" onClick={onRematch} data-testid="rematch">
              🔁 {t('Revanche (o mesmo sorteio)')}
            </Button>}
            <Button color="#546E7A" onClick={onExit}>
              {online ? 'Sair' : 'Trocar os times'}
            </Button>
          </div>
        ) : null}
      />

    </div>
    </BattleWithLog>
  )
}

/**
 * O resumo no fim da batalha: quantos turnos, o MVP (quem mais causou dano,
 * com os nocautes) e o dano causado e recebido de cada Pokémon dos dois lados.
 */
function BattleSummary({ battle, stats, turns, kos = [] }) {
  const rows = Object.values(stats)
  const analysis = battleAnalysis(kos, battle.sides.map((s) => s.team.length), battle.sides.map((s) => s.team.map((m) => m.name)), battle.winner)
  const mvp = rows.filter((r) => r.side === 0).sort((a, b) => b.dealt - a.dealt || b.kos - a.kos)[0]
  const monOf = (r) => battle.sides[r.side].team[r.index]
  return (
    <div className="space-y-3" data-testid="battle-summary">
      <div className="flex items-baseline justify-between">
        <h3 className="font-display text-lg font-semibold">{t(battle.winner === 0 ? 'Vitória!' : battle.winner === -1 ? 'Empate' : 'Derrota')}</h3>
        <span className="text-xs text-muted">{t('{0} turnos').replace('{0}', turns)}</span>
      </div>
      {mvp && mvp.dealt > 0 && (
        <div className="flex items-center gap-3 rounded-xl bg-[#FFCB05]/10 p-2 ring-1 ring-[#FFCB05]/40">
          <PokeIcon id={monOf(mvp).id} shiny={Boolean(monOf(mvp).shiny)} className="h-12 w-12" />
          <div className="min-w-0 text-sm">
            <p className="text-[11px] font-bold tracking-widest text-[#FFCB05] uppercase">MVP</p>
            <p className="truncate font-semibold" data-no-translate>{monOf(mvp).name}</p>
            <p className="text-xs text-muted">{t('{0} de dano · {1} nocautes').replace('{0}', mvp.dealt).replace('{1}', mvp.kos)}</p>
          </div>
        </div>
      )}
      {analysis.length > 0 && (
        <ul className="space-y-1 rounded-xl bg-bg p-2 text-xs" data-testid="battle-analysis">
          {analysis.map((a, i) => <li key={i} className="flex gap-1.5"><span>{a.icon}</span><span>{a.text}</span></li>)}
        </ul>
      )}
      {[0, 1].map((side) => (
        <div key={side}>
          <p className="mb-1 text-xs font-bold" style={{ color: side ? '#f87171' : '#38bdf8' }}>{t(side ? 'Adversário' : 'Seu time')}</p>
          <table className="w-full text-xs">
            <tbody>
              {battle.sides[side].team.map((mon, index) => {
                const r = stats[`${side}:${index}`] ?? { dealt: 0, taken: 0, kos: 0 }
                return (
                  <tr key={index} className={mon.hp <= 0 ? 'text-muted line-through decoration-1' : ''}>
                    <td className="py-0.5 pr-2"><span className="flex items-center gap-1.5"><PokeIcon id={mon.id} shiny={Boolean(mon.shiny)} className="h-6 w-6" /><span className="truncate" data-no-translate>{mon.name}</span></span></td>
                    <td className="text-right font-mono" title={t('Dano causado')}>⚔️ {r.dealt}</td>
                    <td className="text-right font-mono" title={t('Dano recebido')}>🛡️ {r.taken}</td>
                    <td className="text-right font-mono" title={t('Nocautes')}>💥 {r.kos}</td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      ))}
    </div>
  )
}

/**
 * A batalha à esquerda e, no PC, o registro dela à direita (tudo o que já
 * aconteceu, o mais novo embaixo): os turnos, cada texto e o HP perdido ou
 * recuperado, com um ponto azul para o seu lado e vermelho para o adversário.
 * No celular só a batalha.
 */
function BattleWithLog({ log, summary = null, children }) {
  const [open, setOpen] = useState(false)
  return (
    <LogButtonContext.Provider value={() => setOpen(true)}>
      <div className="lg:grid lg:grid-cols-[minmax(0,48rem)_minmax(16rem,1fr)] lg:items-start lg:gap-5">
        <div>
          {children}
          {summary && <div className="mx-auto mt-4 max-w-3xl lg:hidden">{summary}</div>}
        </div>
        <aside className="sticky top-20 hidden max-h-[calc(100vh-7rem)] flex-col rounded-2xl border border-line bg-card lg:flex" data-testid="battle-log">
          {summary && <div className="border-b border-line p-3">{summary}</div>}
          <h2 className="font-display border-b border-line px-4 py-3 text-lg font-semibold">{t('Registro da batalha')}</h2>
          <LogList log={log} />
        </aside>
      </div>
      {/* No celular: o botão 📜 da faixa do campo abre o registro por cima (igual ao app). */}
      <Modal open={open} onClose={() => setOpen(false)} title={t('Registro da batalha')}>
        <div className="flex max-h-[65vh] flex-col" data-testid="battle-log-sheet"><LogList log={log} /></div>
      </Modal>
    </LogButtonContext.Provider>
  )
}

/** As linhas do registro (o mais novo embaixo), rolando até a última. */
function LogList({ log }) {
  const end = useRef(null)
  useEffect(() => {
    const box = end.current?.parentElement
    if (box) box.scrollTop = box.scrollHeight
  }, [log])
  return (
    <div className="flex-1 space-y-1.5 overflow-y-auto px-4 py-3 text-sm" aria-live="polite">
      {log.map((entry, i) => {
        const { kind = 'text', side, text } = typeof entry === 'string' ? { text: entry } : entry
        if (kind === 'turn')
          return (
            <p key={i} className="flex items-center gap-2 pt-2 text-[11px] font-bold tracking-widest text-muted uppercase">
              <span className="h-px flex-1 bg-line" />{text}<span className="h-px flex-1 bg-line" />
            </p>
          )
        const color = side === 0 ? '#38bdf8' : side === 1 ? '#f87171' : kind === 'field' ? '#a3e635' : null
        return (
          <p key={i} className={`flex gap-2 ${kind === 'hp' ? 'font-mono text-xs' : ''} ${i === log.length - 1 ? 'font-semibold text-text' : kind === 'hp' ? 'text-text/80' : 'text-muted'}`}>
            <span className="mt-1.5 h-2 w-2 shrink-0 rounded-full" style={{ background: color ?? 'transparent' }} />
            <span>{text}</span>
          </p>
        )
      })}
      <span ref={end} />
    </div>
  )
}

/** Abre o registro (o botão 📜 da faixa do campo, no celular). */
const LogButtonContext = createContext(null)

/** O brilho do shiny: estrelinhas abrindo em volta do Pokémon e sumindo (igual ao app). */
function Sparkles() {
  return (
    <div className="pointer-events-none absolute inset-0" data-testid="shiny-sparkles">
      {Array.from({ length: 8 }, (_, k) => (
        <span key={k} className="shiny-star absolute left-1/2 top-[60%] text-lg text-amber-200" style={{ '--a': `${k * 45}deg` }}>✦</span>
      ))}
    </div>
  )
}

/** O que o chefe diz ao mandar o último Pokémon (igual ao app). */
const LAST_LINES = [
  'Ainda não acabou! Este é o meu último Pokémon!',
  'Você é bom... mas agora eu vou com tudo!',
  'Meu parceiro mais forte vai decidir esta batalha!',
]

/** A aura da transformação em volta do Pokémon: Mega (arco-íris), Dynamax (vermelha) e Tera (cristais na cor do tipo). Igual ao app. */
function Morph({ kind, type }) {
  return (
    <div className={`morph morph-${kind} pointer-events-none absolute inset-0`} style={kind === 'tera' ? { '--tera': typeColor(type) } : undefined} data-testid="morph">
      <span className="morph-ring" /><span className="morph-ring r2" /><span className="morph-ring r3" />
      {/* Na Mega, o símbolo (a Key Stone) aparece no meio do arco-íris, como nos jogos. */}
      {kind === 'mega' && <img src={spriteUrl('items/key-stone.png')} alt="" className="morph-symbol pixelated" draggable={false} />}
      {(kind === 'mega' || kind === 'tera') && <MorphPixels kind={kind} color={kind === 'tera' ? typeColor(type) : '#fff'} />}
    </div>
  )
}

/** Mega: o casulo de luz em pixel; Tera: os cristais se fechando e o brilho de cristal (lib/battleJuice.js). Igual ao app. */
function MorphPixels({ kind, color }) {
  const [t, setT] = useState(0)
  useEffect(() => {
    if (!canPlayFx()) return
    let id = 0
    const start = performance.now()
    const tick = (now) => {
      const v = Math.min(1, (now - start) / 1350)
      setT(v)
      if (v < 1) id = requestAnimationFrame(tick)
    }
    id = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(id)
  }, [])
  return (
    <svg className="absolute inset-0 h-full w-full" viewBox="0 0 100 100" preserveAspectRatio="none" shapeRendering="crispEdges" data-testid="morph-pixels" data-kind={kind}>
      {morphPixels(kind, t).map(([x, y, size, c, a], k) => <rect key={k} x={x} y={y} width={size} height={size} fill={c === 'w' ? '#fff' : c === 'k' ? color : c} opacity={a} />)}
    </svg>
  )
}

/** As partículas da Poké Ball que abriu: o símbolo e a cor de cada bola (BALL_BITS). Igual ao app. */
function BallBurst({ ball }) {
  const [bit, color] = ballBits(ball)
  return (
    <div className="pointer-events-none absolute inset-0" data-testid="ball-burst" data-ball={ball}>
      {Array.from({ length: 10 }, (_, k) => (
        <span key={k} className="ball-bit absolute left-1/2 top-[60%] text-base" style={{ '--a': `${k * 36}deg`, '--c': color, animationDelay: `${(k % 2) * 60}ms` }}>{bit}</span>
      ))}
    </div>
  )
}

// Cores da efetividade: verde = bom para quem ataca, vermelho = ruim.
const EFFECT_COLOR = { 'Super efetivo': '#15803d', Efetivo: '#475569', 'Pouco efetivo': '#b45309', 'Não afeta': '#1f2937' }

/** "Super efetivo ×2", "Pouco efetivo ×½", "Não afeta"... (nada para golpe de status). */
function EffectTag({ eff, prefix }) {
  const label = effectLabel(eff)
  if (!label) return null
  const mult = eff === 0 || eff === 1 ? '' : ` ×${fraction(eff)}`
  return (
    <span className="rounded px-1 py-px text-[10px] font-black whitespace-nowrap text-white" style={{ background: EFFECT_COLOR[label] }} data-testid="effect">
      {`${prefix ? `${prefix}: ` : ''}${t(label)}${mult}`}
    </span>
  )
}

/** Quanto ele sofre com os tipos do inimigo. */
function DefenseTag({ mult }) {
  const [label, color] = mult === 0 ? ['Imune', '#15803d'] : mult < 1 ? ['Resiste', '#15803d'] : mult > 1 ? ['Fraco', '#b91c1c'] : ['Neutro', '#475569']
  return (
    <span className="rounded px-1 py-px text-[10px] font-black whitespace-nowrap text-white" style={{ background: color }}>
      {`${t('Recebe')}: ${t(label)}${mult === 0 || mult === 1 ? '' : ` ×${fraction(mult)}`}`}
    </span>
  )
}

const fraction = (x) => ({ 0.25: '¼', 0.5: '½' })[x] ?? String(x)

/** Preso a um golpe pelo item de escolha (Choice Band/Scarf/Specs): só ele até trocar de Pokémon. */
function ChoiceLock({ mon }) {
  const item = mon?.side?.item ?? ''
  const move = /^Choice /.test(item) && mon.moves.some((m) => m.disabled) ? mon.moves.find((m) => !m.disabled) : null
  if (!move) return null
  return (
    <div className="col-span-2 text-[11px] font-bold text-slate-700" data-testid="choice-lock">
      {t('🔒 {0}: {1} só pode usar {2} até trocar de Pokémon').replace('{0}', item).replace('{1}', mon.name).replace('{2}', move.name)}
    </div>
  )
}

/** Fraquezas do inimigo (tipos que causam ×2 ou ×4). */
function Weak({ mon, list, className = '' }) {
  if (!mon || !list.length) return null
  return (
    <div className={`col-span-2 flex items-center gap-1 whitespace-nowrap text-[11px] font-bold text-slate-700 ${className}`} data-testid="weak">
      <span>{t('{0} é fraco contra:').replace('{0}', mon.name)}</span>
      {list.map((w) => (
        <span key={w.type} className="rounded px-1 py-px font-black text-white uppercase" style={{ background: typeColor(w.type) }}>
          {`${w.type} ×${w.mult}`}
        </span>
      ))}
    </div>
  )
}

export function MultiBattle({battle, hit = null, onExit, onAgain, onFinish, online = null, foeName = '', foeTrainer = null, startMenu = 'main'}) {
  // Segurando um golpe: a janela dele (MoveInfo).
  const [moveInfo, setMoveInfo] = useState(null)
  const byId = usePokemonIndex()
  const uid = online?.uid || 'me'
  const side = battle.controllers.findIndex(team => team.includes(uid))
  const count = battle.controllers[0].length
  const state = battle.simulator.state
  const own = state.sides[side]
  const owned = own.slots.filter(slot => battle.controllers[side][slot.slot] === uid)
  const [choices,setChoices] = useState({})
  // Como no Showdown: um Pokémon por vez; golpe com alvo abre a escolha do alvo.
  const [aim,setAim] = useState(null)
  // Como na batalha normal: o menu (LUTAR / POKÉMON), os golpes e a troca.
  const [menu,setMenu] = useState(startMenu)
  const [gimmickOn,setGimmickOn] = useState(false)
  const [error,setError] = useState('')
  const [history,setHistory] = useState([])
  const [,redraw] = useState(0)
  // O turno na tela, uma ação de cada vez: a frase, a vida e quem está em cada posição como a tela mostra agora.
  const [shown,setShown] = useState(null)
  const skip = useRef(null)
  // As animações na velocidade escolhida (⏩ na faixa).
  useBattleAnimationSpeed()
  // A caixa de texto (para dividir as falas que não cabem), o tocado na tela do time e os dados abertos.
  const dialogRef = useRef(null)
  const [partyPick,setPartyPick] = useState(null)
  const [summary,setSummary] = useState(null)
  // A Bolsa (como na batalha normal): o item tocado e o escolhido para usar (aí o time pergunta em quem).
  const [bagPick,setBagPick] = useState(null)
  const [item,setItem] = useState(null)
  const timers = useRef(new Set())
  useEffect(()=>()=>{for(const id of timers.current) clearTimeout(id)},[])
  const wait = ms => new Promise(resolve=>{const id=setTimeout(()=>{timers.current.delete(id);resolve()},fast(ms));timers.current.add(id);skip.current=()=>{clearTimeout(id);timers.current.delete(id);resolve()}})
  const snapshot = () => ({
    hp: battle.sides.map(s=>s.team.map(m=>m.hp)),
    status: battle.sides.map(s=>s.team.map(m=>m.status)),
    slots: battle.simulator.state.sides.map(s=>s.slots.map(slot=>slot.index)),
    text: '',
  })
  const play = async (events, before) => {
    let view = before ? {...before, hp: before.hp.map(r=>[...r]), status: before.status.map(r=>[...r]), slots: before.slots.map(r=>[...r])} : {...snapshot(), text: ''}
    const show = change => {view = {...view, ...change(view)}; setShown(view)}
    show(()=>({}))
    const at = e => e.at ?? (e.side >= 0 && e.pos >= 0 ? view.slots[e.side]?.[e.pos] ?? -1 : -1)
    for (const e of events) {
      const index = at(e)
      if (e.t === 'text') {
        // O status na vez dele (como na batalha normal): o símbolo subindo em cima dele e o som. Igual ao app.
        const burst = STATUS_TEXT_SCENE[e.key]
        const who = e.side >= 0 ? e.side : e.args?.[0]?.side ?? -1
        const target = index >= 0 || who < 0 ? index : (view.slots[who] ?? []).find((i) => i >= 0 && battle.sides[who].team[i]?.name === e.args?.[0]?.name) ?? -1
        if (burst && target >= 0 && usePrefs.getState().battleAnims !== false) {
          playSound(`status_${burst}`)
          show(()=>({burst: {side: who, index: target, kind: burst, k: Date.now()}}))
        }
        // Não cabe na caixa: em partes, uma depois da outra (como nos jogos; a caixa não aumenta).
        for (const page of dialogPages(format(e), dialogRef.current)) {
          show(()=>({text: page}))
          await wait((e.key === 'turnOrder' ? 1600 : 1000) * (TEXT_FACTOR[usePrefs.getState().textSpeed] ?? 1))
        }
      } else if ((e.t === 'hp' || e.t === 'heal') && (index >= 0 || e.index >= 0)) {
        const i = index >= 0 ? index : e.index
        show(v=>({hp: v.hp.map((r,s)=>s===e.side ? r.map((hp,k)=>k===i ? e.hp : hp) : r)}))
        await wait(600)
      } else if (e.t === 'faint' && index >= 0) {
        show(v=>({hp: v.hp.map((r,s)=>s===e.side ? r.map((hp,k)=>k===index ? 0 : hp) : r)}))
        await wait(500)
      } else if (e.t === 'status' && index >= 0) {
        show(v=>({status: v.status.map((r,s)=>s===e.side ? r.map((st,k)=>k===index ? e.status : st) : r)}))
      } else if (e.t === 'switch' && e.pos >= 0) {
        show(v=>({slots: v.slots.map((r,s)=>s===e.side ? r.map((x,k)=>k===e.pos ? e.index : x) : r)}))
        await wait(500)
      } else await wait(e.t === 'attack' ? 450 : 300)
    }
    setShown(null)
  }
  const playing = shown != null
  const playedOnline = useRef(null)
  useEffect(()=>{
    if (!online?.events?.length || playedOnline.current === online.events) return
    playedOnline.current = online.events
    play(online.events)
  // eslint-disable-next-line react-hooks/exhaustive-deps
  },[online?.events])
  // A tela VS no começo (duplas/trios e online também), com o nome de quem joga.
  const [vsOn,setVsOn] = useState(() => state.turn <= 1)
  const myTrainer = useMyTrainer()
  const trainers = useTrainers()
  // Em dupla, dois treinadores juntos (o sprite com os dois: gêmeas, casal, irmãos...). Em tripla não há sprite com três:
  // como uma horda, aparecem os Pokémon. Online, cada um é um jogador (sem sprite). Igual ao app.
  const pairSeed = typeof foeTrainer === 'string' && foeTrainer.startsWith('pair:') ? Number(foeTrainer.slice(5)) : battle.seed ?? 0
  const coach = online || count !== 2 ? null : trainers?.find((x) => x.id === foeTrainer && isPairTrainer(x)) ?? pairTrainer(trainers, pairSeed)
  const horde = !online && count === 3 ? state.sides[1 - side].slots.map((slot) => battle.sides[1 - side].team[slot.index]).filter(Boolean) : null
  const myName = useMyName()
  useEffect(()=>{if(!vsOn)return;const id=setTimeout(()=>setVsOn(false),vsTime(coach,1600));return()=>clearTimeout(id)},[vsOn, coach])
  const choicePhase = JSON.stringify([state.turn, online?.round, own.wait, owned.map(slot => [slot.slot, slot.index, slot.forceSwitch, slot.pass])])
  useEffect(()=>{setChoices({});setAim(null);setGimmickOn(false);setError('');setMenu(startMenu);setItem(null);setBagPick(null)},[choicePhase, startMenu])
  const forced = own.slots.some(slot=>slot.forceSwitch)
  // Desmaiou e não sobrou ninguém para entrar (o outro já chamou o último do banco): a posição fica vazia. Igual ao app.
  const noBench = slot => slot.forceSwitch && !choices[slot.slot] && !(slot.switchOptions ?? []).some(i => !Object.values(choices).some(c => c.kind === 'switch' && c.index === i))
  const automatic = slot => own.wait ? {kind:'wait',index:0} : slot.pass || forced && !slot.forceSwitch || noBench(slot) ? {kind:'pass',index:0} : slot.locked && !forced ? {kind:'move',index:0,gimmick:'none'} : null
  const locked = Boolean(online?.locked) || state.winner != null || playing
  const pending = owned.filter(slot => !automatic(slot))
  const current = pending.find(slot => !choices[slot.slot])
  const send = (picks = choices) => {
    const submitted = owned.map(slot=>({seat:side*count+slot.slot,...(automatic(slot) || picks[slot.slot])}))
    const switches = submitted.filter(a=>a.kind === 'switch').map(a=>a.index)
    if (new Set(switches).size !== switches.length) {setError('Escolha Pokémon diferentes para as substituições.');setChoices({});return}
    const action = {kind:'team',choices:submitted}
    if (online) {setChoices(picks);online.onAction(action);return}
    const before = snapshot()
    try {
      const events = playPartyTurn(battle,[action],{order: true})
      for(let attempt=0;attempt<12 && battle.winner == null;attempt++) {
        const s=battle.simulator.state.sides[side]
        const requiresChoice=s.slots.some(slot=>battle.controllers[side][slot.slot] === uid && !s.wait && !slot.pass && (!s.slots.some(x=>x.forceSwitch) || slot.forceSwitch))
        if(requiresChoice) break
        const waiting={kind:'team',choices:s.slots.filter(slot=>battle.controllers[side][slot.slot] === uid).map(slot=>({seat:side*count+slot.slot,kind:s.wait?'wait':'pass',index:0}))}
        events.push(...playPartyTurn(battle,[waiting]))
      }
      setHistory(describeEvents(events));setChoices({});setError('');setMenu(startMenu);redraw(x=>x+1)
      play(events, before)
    } catch(e) {setError(e.message);setChoices({})}
  }
  // Golpe em sequência (Outrage, recarga...) em todos os seus: joga sozinho.
  const autoSent = useRef('')
  const allLocked = !own.wait && !forced && owned.length > 0 && owned.every(slot => automatic(slot)) && owned.some(slot => slot.locked)
  useEffect(()=>{
    if (!allLocked || state.winner != null || autoSent.current === choicePhase) return
    const timer = setTimeout(()=>{autoSent.current = choicePhase;send({})}, 900)
    return () => clearTimeout(timer)
  // eslint-disable-next-line react-hooks/exhaustive-deps
  },[allLocked, choicePhase])
  // Fecha a escolha deste Pokémon; depois do último, manda o turno (como no Showdown).
  const commit = (slot, choice) => {
    const next = {...choices,[slot.slot]:choice}
    setAim(null);setGimmickOn(false);setMenu(startMenu);setPartyPick(null);setSummary(null);setItem(null);setBagPick(null)
    if (pending.every(p => next[p.slot])) send(next)
    else setChoices(next)
  }
  const chooseMove = (slot, index) => {
    const mechanic = battle.sides[side].team[slot.index].gimmick
    // Z-Move só nos golpes que têm Z (o motor diz quais).
    const gimmick = gimmickOn && (mechanic !== 'z' || slot.request?.canZMove?.[index]) ? mechanic : ''
    const result = simulatorTargets(battle,side,slot.slot,index,gimmick)
    if (!result.automatic && result.targets.length > 1) {setAim({slot:slot.slot,choice:{kind:'move',index,gimmick}});return}
    commit(slot,{kind:'move',index,gimmick,target:result.targets[0]?.loc || 0})
  }
  const back = () => {
    if (aim) {setAim(null);return}
    // Do time escolhendo em quem usar o item: volta para a Bolsa.
    if (menu !== 'main') {setMenu(menu === 'party' && item ? 'bag' : 'main');setItem(null);setBagPick(null);setGimmickOn(false);setPartyPick(null);setSummary(null);return}
    const last = [...pending].reverse().find(slot => choices[slot.slot])
    if (last) setChoices(old => {const next={...old};delete next[last.slot];return next})
    setGimmickOn(false)
  }
  const describe = slot => {
    const c = choices[slot.slot], mon = battle.sides[side].team[slot.index]
    if (!c) return ''
    if (c.kind === 'move') {
      const target = simulatorTargets(battle,side,slot.slot,c.index,c.gimmick).targets.find(x=>x.loc===c.target)
      return `${mon.name}: ${slot.request?.moves?.[c.index]?.move ?? ''}${c.gimmick ? ` (${c.gimmick === 'dmax' ? 'Dynamax' : c.gimmick === 'z' ? 'Z-Move' : c.gimmick === 'tera' ? 'Terastal' : 'Mega'})` : ''}${target ? ` → ${target.name}` : ''}`
    }
    if (c.kind === 'switch') return `${mon.name} ⇄ ${battle.sides[side].team[c.index].name}`
    if (c.kind === 'item') return `${mon.name}: ${ITEMS.find(it=>it.slug===c.item)?.name ?? c.item} → ${battle.sides[side].team[c.index].name}`
    return `${mon.name}: ${t(c.kind === 'shift' ? 'trocar de posição' : 'passar')}`
  }
  const trainer = controller => controller === uid ? 'Você' : online?.names?.[controller] || 'NPC'
  // Acabou (Battle Factory: o andar): avisa uma vez.
  const finished = useRef(false)
  useEffect(()=>{if(state.winner != null && !playing && !online && !finished.current){finished.current=true;onFinish?.(null)}},[state.winner, playing, online, onFinish])
  const fieldSlots = teamSide => (shown?.slots[teamSide] ?? state.sides[teamSide].slots.map(slot=>slot.index)).map((index,slot)=>({slot,index})).filter(slot=>slot.index>=0)
  const hpOf = (teamSide,index) => shown?.hp[teamSide]?.[index] ?? battle.sides[teamSide].team[index].hp
  // Como no port: as caixas do adversário em cima à esquerda, as suas embaixo à direita (empilhadas).
  const info = teamSide => <div data-fx-hud className={`port-multi absolute z-20 w-[26%] space-y-[0.5%] ${teamSide===side?'bottom-[24%] right-[1.25%]':'top-[1.9%] left-[1.25%]'}`}>
    {fieldSlots(teamSide).map(slot=>{
      const mon=battle.sides[teamSide].team[slot.index]
      return <div key={slot.slot} aria-label={`${trainer(battle.controllers[teamSide][slot.slot])} · posição ${slot.slot+1}`}>
        <PortHp mon={mon} hp={hpOf(teamSide,slot.index)} mine={teamSide===side} status={shown?.status[teamSide]?.[slot.index] ?? mon.status} dmax={mon.dmax>0} hpTestId={`multi-hp-${teamSide}-${slot.slot}`}/>
      </div>
    })}
  </div>
  // O cenário do lugar (o mesmo do mapa, como na batalha de um contra um), com a plataforma embaixo de cada um.
  const scene = battleScene(battle.scene, battle.seed ?? 0)
  const sprites = teamSide => <div className={`absolute z-10 grid items-end ${teamSide===side?`left-0 ${count===3?'bottom-[18%] w-[50%]':'bottom-[18%] w-[44%]'}`:`right-[34.5%] ${count===3?'bottom-[42%] w-[44%]':'bottom-[42%] w-[36%]'}`}`} style={{gridTemplateColumns:`repeat(${count},minmax(0,1fr))`}} data-testid={`multi-sprites-${teamSide}`}>
    {fieldSlots(teamSide).map(slot=>{const mon=battle.sides[teamSide].team[slot.index],id=mon.dmax && mon.gmax || mon.id;return <div key={slot.slot} className="relative">
      <PlatformBase scene={scene} side={teamSide===side?'mine':'foe'} scale={battleScale(byId?.get(id)?.height)}/>
      <BattleSprite mon={mon} id={id} back={teamSide===side} fainted={hpOf(teamSide,slot.index)<=0} dmax={mon.dmax>0} tera={teraOf(mon)} byId={byId}/>
      {shown?.burst?.side===teamSide && shown.burst.index===slot.index && <StatusBurst key={shown.burst.k} emoji={STATUS_EMOJI[shown.burst.kind]}/>}
    </div>})}
  </div>
  // As fraquezas e a eficácia (como na batalha normal).
  const [typeData, setTypeData] = useState(null)
  useEffect(() => { getTypes().then(setTypeData).catch(() => {}) }, [])
  const typeEff = (type, types) => (typeData ? damageTaken(types, typeData)[type] : 1)
  const typesOf = mon => mon.terastal && mon.teraType ? [mon.teraType] : mon.types
  const foesOnField = state.sides[1-side].slots.filter(slot=>slot.index>=0).map(slot=>battle.sides[1-side].team[slot.index]).filter(mon=>mon.hp>0)
  // Quantos ainda tem do item (tirando o que outro Pokémon seu já vai usar neste turno). Na dupla não tem captura.
  const left = slug => (battle.bags?.[side]?.[slug] ?? 0) - Object.values(choices).filter(c=>c.kind==='item' && c.item===slug).length
  const canItem = (slug, i) => left(slug) > 0 && canUseItem(battle, side, slug, i) && !(slug === 'revive' && Object.values(choices).some(c=>c.kind==='item' && c.item==='revive' && c.index===i))
  const bagPockets = [{id: 'medicine', label: 'Remédios', img: 'potion', items: ITEMS.filter(it=>!it.ball && !it.x && left(it.slug) > 0).map(it=>({
    id: it.slug, name: it.name, count: left(it.slug), icon: spriteUrl(`items/${it.slug}.png`), help: itemHelp(it, battle.healPct),
    disabled: !battle.sides[side].team.some((_, i) => canItem(it.slug, i)), use: t('USAR'),
    onUse: () => {setItem(it.slug);setBagPick(null);setPartyPick(null);setSummary(null);setMenu('party')},
  }))}]
  const bagPicked = bagPockets[0].items.find(it=>it.id===bagPick)
  // Fugir (como na batalha normal): conta como derrota.
  const run = () => {
    if (!window.confirm(t('Fugir da batalha? Conta como derrota.'))) return
    if (online) online.onClose()
    // O motor encerra a partida (a tela usa o estado dele) e a fala de quem fugiu.
    else {const events = [{t: 'text', key: 'ran', args: []}, ...(simulatorTurn(battle, [{kind: 'forfeit'}]) ?? [])];redraw(x=>x+1);play(events)}
  }
  const switchOptions = slot => {const taken=new Set(Object.values(choices).filter(c=>c.kind==='switch').map(c=>c.index));return slot.switchOptions.filter(index=>!taken.has(index))}
  // Online travado (aguardando o amigo, partida encerrada...): a mensagem da partida na caixa de texto, sem menu.
  const choosing = state.winner == null && pending.length > 0 && !playing && Boolean(current) && !online?.locked
  const view = current?.forceSwitch ? 'party' : menu
  const canBack = !locked && (Boolean(aim) || view === 'fight' || view === 'bag' || view === 'party' && !current?.forceSwitch || pending.some(slot=>choices[slot.slot]) && (view === 'main' || Boolean(current?.forceSwitch)))
  // A Bolsa abre no mesmo lugar (a descrição do item vai para a caixa de texto).
  const bag = choosing && !aim && view === 'bag' && <div className="panel-in absolute inset-x-0 top-0 bottom-[23.5%] z-30"><BwBag testid="bag" external selected={bagPick} onSelect={setBagPick} pockets={bagPockets} /></div>
  const status = online?.message || (state.winner != null ? state.winner === -1 ? 'Empate!' : state.winner === side ? 'Você venceu!' : 'A equipe adversária venceu!' : `${t('Turno')} ${state.turn}`)
  // A pergunta na caixa de texto enquanto escolhe ("O que Pikachu vai fazer?").
  const prompt = (()=>{
    if (!current) return ''
    const mon = battle.sides[side].team[current.index], step = pending.length > 1 ? ` (${pending.indexOf(current)+1}/${pending.length})` : ''
    if (aim) return `${t('Em quem')} ${mon.name} ${t('vai usar')} ${current.request?.moves?.[aim.choice.index]?.move ?? ''}?${step}`
    if (current.forceSwitch) return `${t('Quem entra no lugar de')} ${mon.name}?${step}`
    if (menu === 'bag') return bagPicked ? `${bagPicked.name}: ${bagPicked.help}` : `${t('Escolha um item.')}${step}`
    if (menu === 'party') return `${t(item ? 'Usar em qual Pokémon?' : 'Escolha um Pokémon.')}${step}`
    return `${t('O que')} ${mon.name} ${t('vai fazer?')}${step}`
  })()
  // A tela do time do Black & White na tela inteira (a mesma da batalha normal): a pergunta e as opções embaixo dela.
  const party = choosing && !aim && view === 'party' && (()=>{
    const slot=current, options=switchOptions(slot)
    if (summary != null) return <div className="field-overlay"><BwSummary data={summaryOf(battle, side, summary)} onBack={() => setSummary(null)} /></div>
    const btn = 'party-box !flex-none h-full w-[17%] !text-[1.8cqw]'
    return (
      <div className="panel-in absolute inset-0 z-40" data-testid={`battle-switch-${slot.slot}-screen`}>
        <BwParty testid={`battle-switch-${slot.slot}`} active={slot.index} selected={partyPick}
          team={battle.sides[side].team.map((m, i) => ({ id: m.id, shiny: m.shiny, name: m.name, level: m.level, status: m.status, hp: m.maxHp > 0 ? m.hp / m.maxHp : 0,
            sub: m.hp <= 0 ? t('Desmaiado') : `${m.hp}/${m.maxHp}${heldTag(battle, side, i)}` }))}
          dim={(i) => (item ? !canItem(item, i) : !options.includes(i))} onPick={(i) => setPartyPick(i)}
          // Quem está em campo (2 na dupla, 3 na tripla) à esquerda; arrastar um de fora para cima do desta vez troca.
          leads={state.sides[side].slots.map((s) => s.index).filter((i) => i >= 0)}
          onMove={item || locked ? undefined : (from, to) => { if (to === slot.index && options.includes(from)) { setPartyPick(null); commit(slot, { kind: 'switch', index: from }) } }}
          footer={<>
            <p className="party-box flex flex-1 items-center truncate px-[2cqw] text-[2cqw]" data-testid="party-prompt">{prompt}</p>
            {partyPick != null ? <>
              {item && !slot.forceSwitch
                ? <MenuButton className={btn} testId={`battle-switch-${slot.slot}-pick`} disabled={locked || !canItem(item, partyPick)} onClick={()=>commit(slot,{kind:'item',item,index:partyPick})}>USAR</MenuButton>
                : <MenuButton className={btn} testId={`battle-switch-${slot.slot}-pick`} disabled={locked || !options.includes(partyPick)} onClick={()=>commit(slot,{kind:'switch',index:partyPick})}>TROCAR</MenuButton>}
              <MenuButton className={btn} testId={`battle-switch-${slot.slot}-info`} onClick={()=>setSummary(partyPick)}>DADOS</MenuButton>
              <MenuButton className={btn} testId={`battle-switch-${slot.slot}-close`} onClick={()=>setPartyPick(null)}>CANCELAR</MenuButton>
            </> : canBack && <MenuButton className={btn} onClick={back} testId="battle-back">Voltar</MenuButton>}
          </>} />
      </div>
    )
  })()
  // O menu, os golpes e os alvos (dentro do campo, como no port) e as escolhas do fim (embaixo).
  const multiActions = (()=>{
      const slots = choosing ? (()=>{
        const slot=current, mon=battle.sides[side].team[slot.index], req=slot.request
        const mechanic=mon.gimmick
        const reserved=Object.values(choices).some(c=>c.gimmick===mechanic)
        const available=mechanic==='mega'?req?.canMegaEvo:mechanic==='tera'?req?.canTerastallize:mechanic==='dmax'?req?.canDynamax:mechanic==='z'?req?.canZMove?.some(Boolean):false
        const footer = canBack ? <MenuButton onClick={back} className="h-full w-full text-sm" testId="battle-back">Voltar</MenuButton> : null
        if (aim) {
          const targets=simulatorTargets(battle,side,slot.slot,aim.choice.index,aim.choice.gimmick).targets
          const move=mon.moves[aim.choice.index]
          const row=ally=>targets.filter(target=>!!target.ally===ally).sort((a,b)=>a.slot-b.slot)
          // Os alvos com o mesmo botão dos golpes: os adversários em vermelho, o aliado em azul.
          return {footer, grid: <div className="grid h-full auto-rows-[calc(50%-0.1875rem)] grid-cols-2 gap-1.5 overflow-y-auto" data-testid="multi-targets">
            {[false,true].flatMap(ally=>row(ally)).map(target=>{
              const who=battle.sides[target.side]?.team[target.index]
              return <MoveButton key={target.loc} testId={`battle-target-${target.loc}`} disabled={locked} onClick={()=>commit(slot,{...aim.choice,target:target.loc})}
                color={target.ally?'#0369a1':'#b91c1c'} label={target.name}>
                <span className="opacity-90">{`${t(target.ally?'Aliado':'Adversário')} · ${target.slot+1}`}</span>
                {/* O dano estimado neste alvo (em % da vida dele), como na batalha normal. */}
                {(()=>{const range = hit && move && who ? damageRange(hit, mon, who, move, battle.weather) : null
                  return range && <span className="tabular-nums font-black" data-testid={`damage-range-target-${target.loc}`}>{range[0] === range[1] ? `${range[0]}%` : `${range[0]}–${range[1]}%`}</span>})()}
                {move && move.power > 0 && move.category !== 'status' && who && <EffectTag eff={typeEff(move.type, typesOf(who))}/>}
              </MoveButton>
            })}
          </div>}
        }
        if (view === 'fight') return {footer,
          // As fraquezas de cada adversário em campo, na linha de cima.
          info: <div className="space-y-0.5">{foesOnField.map(foe=><Weak key={foe.name+foe.id} mon={foe} list={typeData ? weaknesses(typesOf(foe), ALL_TYPES, typeEff) : []}/>)}</div>,
          grid: <div className="relative grid h-full grid-cols-2 grid-rows-2 gap-1.5" data-testid="multi-moves" aria-label={`Golpes de ${mon.name} ${slot.slot+1}`}>
            {(req?.moves || []).map((m,index)=>{
              const move=mon.moves[index]
              return <MoveButton key={`move${index}`} testId={`battle-move-${slot.slot}-${index}`} disabled={locked || m.disabled || m.pp===0}
                onClick={()=>chooseMove(slot,index)} color={typeColor(move?.type || 'normal')} label={m.move}
                onHold={move ? ()=>setMoveInfo({move, foe: foesOnField.length===1 ? foesOnField[0].name : null, damage: foesOnField.length===1 && hit ? damageRange(hit, mon, foesOnField[0], move, battle.weather) : null, crit: critChance(mon, move), eff: foesOnField.length===1 ? typeEff(move.type, typesOf(foesOnField[0])) : null}) : undefined}>
                <span className="opacity-90">{`PP ${m.pp ?? '—'}/${move?.maxPp ?? m.pp ?? '—'}`}</span>
                {move && critChance(mon, move) != null && <span className="tabular-nums opacity-90" title={t('Chance de crítico')}>💥{critChance(mon, move)}%</span>}
                {/* Como pega em cada adversário e o dano estimado em cada um (em % da vida dele), como na batalha normal. */}
                {move && move.power > 0 && move.category !== 'status' && <span className="flex gap-0.5">{foesOnField.map((foe,k)=>{
                  const range = hit ? damageRange(hit, mon, foe, move, battle.weather) : null
                  return <span key={foe.name+foe.id} className="flex items-center gap-0.5" data-testid={`damage-range-${slot.slot}-${index}-${k}`}>
                    {range && <span className="tabular-nums font-black">{range[0] === range[1] ? `${range[0]}%` : `${range[0]}–${range[1]}%`}</span>}
                    <EffectTag eff={typeEff(move.type, typesOf(foe))}/>
                  </span>})}</span>}
              </MoveButton>
            })}
            {/* A mecânica (Mega, Z, Dynamax, Tera): o botão redondo no meio dos golpes, como na batalha normal. */}
            {available && !reserved && <button type="button" onClick={()=>setGimmickOn(v=>!v)} aria-pressed={gimmickOn} disabled={locked}
              className={`gimmick-button gimmick-${mechanic} absolute left-1/2 top-1/2 z-10 flex h-14 w-14 -translate-x-1/2 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full border-[3px] text-xs font-black ${gimmickOn ? 'on text-white' : ''}`}
              data-testid={mechanic}>{{ mega: 'MEGA', dmax: 'MAX', tera: 'TERA', z: 'Z' }[mechanic]}{gimmickOn ? ' ✓' : ''}</button>}
          </div>}
        if (view === 'bag') return {footer,
          // Tocou num item: USAR e CANCELAR nos botões fixos (como na batalha normal).
          grid: bagPicked ? <MenuGrid>
            <MenuButton testId="bag-use" disabled={locked || bagPicked.disabled} onClick={bagPicked.onUse}>{bagPicked.use}</MenuButton>
            <MenuButton testId="bag-cancel" onClick={()=>setBagPick(null)}>CANCELAR</MenuButton>
          </MenuGrid> : null}
        if (view === 'party') {
          const options = switchOptions(slot)
          // A tela do time (na tela inteira) tem a pergunta e as opções; nos dados, o Voltar fica embaixo.
          return {footer: summary != null ? footer : null,
            info: foesOnField[0] && typeData ? <Weak mon={foesOnField[0]} list={weaknesses(typesOf(foesOnField[0]), ALL_TYPES, typeEff)}/> : null,
            grid: null,
            // O que a tela do time não tem: embaixo dos botões fixos.
            extra: (slot.canShift || slot.forceSwitch && !options.length) ? <>
              {slot.canShift && <Button disabled={locked} onClick={()=>commit(slot,{kind:'shift',index:0})}>{t('Trocar posição com o centro')}</Button>}
              {slot.forceSwitch && !options.length && <Button disabled={locked} onClick={()=>commit(slot,{kind:'pass',index:0})}>{t('Sem reservas: passar')}</Button>}
            </> : null}
        }
        return {footer,
          // Quem já escolheu (e o quê), na linha de cima.
          info: pending.some(slot=>choices[slot.slot]) ? <ul className="space-y-0.5 text-xs text-slate-300" data-testid="multi-chosen">{pending.filter(slot=>choices[slot.slot]).map(slot=><li key={slot.slot}>✓ {describe(slot)}</li>)}</ul> : null,
          grid: <MenuGrid testId="multi-menu">
            <MenuButton onClick={()=>setMenu('fight')} disabled={locked} testId="battle-fight">LUTAR</MenuButton>
            <MenuButton onClick={()=>{setItem(null);setBagPick(null);setMenu('bag')}} disabled={locked || Boolean(online)} testId="battle-bag">BOLSA</MenuButton>
            <MenuButton onClick={()=>{setItem(null);setMenu('party')}} disabled={locked} testId="battle-party">POKÉMON</MenuButton>
            <MenuButton onClick={run} disabled={locked} testId="battle-run">FUGIR</MenuButton>
          </MenuGrid>}
      })() : {}
      const more = state.winner==null && pending.length===0 && !playing && !online?.locked
      const end = !online && state.winner!=null && !playing && !onFinish
      return {slots, bottom: <BottomScreen testId="multi-actions" inField data-turn={state.turn} data-round={online?.round ?? state.turn} data-playing={playing ? 1 : 0}
        // As outras escolhas: embaixo dos botões fixos (no fim, como na batalha normal; a Factory abre a tela do andar sozinha).
        extra={(slots.extra || more || end) ? <>
          {slots.extra}
          {more && <Button disabled={locked} onClick={()=>send()}>Continuar</Button>}
          {end && <><Button color="linear-gradient(90deg,#DC2626,#9333EA)" onClick={onAgain}>Batalhar de novo</Button><Button color="#546E7A" onClick={onExit}>Sair</Button></>}
        </> : null}/>}
  })()
  const lines = online?.events ? describeEvents(online.events) : history
  return <BattleWithLog log={lines}><section className="max-w-3xl space-y-2 max-lg:mx-auto">
    <MoveInfo info={moveInfo} onClose={() => setMoveInfo(null)} />
    {/* Sempre do mesmo tamanho da batalha normal (4:3), em dupla e em tripla. */}
    <div onClickCapture={(e) => { if (skip.current) { e.stopPropagation(); skip.current() } }} className="battle-field port-field relative aspect-video overflow-clip rounded-2xl border-4 hud-edge" data-testid="multi-battle-field" data-layout="bw" style={{background:'#9fdcff'}}>
      <BattleBackground weather={battle.weather} scene={scene} layout="bw" bleed/>{sprites(1-side)}{sprites(side)}{info(1-side)}{info(side)}<WeatherFx weather={battle.weather}/>
      {/* A mensagem dentro da tela, embaixo, como na batalha normal (tocar passa o texto). */}
      {/* Todo texto na caixa (o erro também); se não couber, em partes. */}
      <BattleDialog boxRef={dialogRef} narrow onSkip={()=>skip.current?.()} text={shown ? shown.text : (error || online?.error) ? (error || online.error) : choosing ? prompt : status}/>
      {/* O menu e os golpes acima das suas caixas (como no port); a barra de dicas embaixo. */}
      {multiActions.slots.grid && <div className="port-controls absolute right-[1.25%] bottom-[8.5%] z-30 h-[14.5%] w-[36%]" data-testid="battle-bottom-grid">{multiActions.slots.grid}</div>}
      <div className="port-hint absolute inset-x-0 bottom-0 z-30 flex h-[6.7%] items-center gap-3 px-2 text-[1.6cqw] font-bold" data-testid="battle-bottom-footer">
        <span className="port-key">✋</span>
        <span className="shrink-0">{choosing ? t('Toque: escolher') : t('Toque: próximo')}</span>
        {multiActions.slots.info && <div className="min-w-0 flex-1 overflow-x-auto whitespace-nowrap">{multiActions.slots.info}</div>}
        {multiActions.slots.footer && <div className="ml-auto h-[85%] shrink-0">{multiActions.slots.footer}</div>}
      </div>
      {party}{bag}
      {vsOn && <VsSplash me={myTrainer} coach={coach} vs={{kind: online ? 'online' : 'trainer', name: foeName || coach?.name || (horde ? t('Horda') : t('Adversários'))}} myName={myName} foeMon={horde} onSkip={()=>setVsOn(false)}/>}
    </div>
    {multiActions.bottom}
    {/* No celular o registro fica embaixo; no PC, ao lado (BattleWithLog). */}
    <div className="max-h-44 overflow-auto rounded-xl bg-card p-3 text-sm lg:hidden" aria-live="polite">{lines.map((line,index)=><p key={index}>{line}</p>)}</div>
  </section></BattleWithLog>
}

/**
 * A tela de baixo da batalha (como a do DS), a mesma na normal e na dupla/tripla: sempre do mesmo tamanho e cada coisa
 * no seu lugar — em cima a linha de informação (fraquezas, quem já escolheu), no meio a grade 2×2 (o menu ou os golpes,
 * no mesmo lugar) e embaixo o Voltar. Nada empurra nada. No fim da batalha, os botões do resultado.
 */
function BottomScreen({ info, grid, footer, extra, testId = 'battle-bottom', inField = false, ...rest }) {
  // O menu e os golpes dentro do campo (a batalha de um contra um): aqui fica só a linha de informações.
  if (inField)
    // Tudo numa tela só (como no port): embaixo do campo, só as escolhas do fim (Continuar, Batalhar de novo...).
    // O estado do turno (data-turn, data-round, data-playing) continua num marcador escondido.
    return <>
      <div hidden data-testid={testId} {...rest} />
      {extra && <div className="mt-2 flex w-full flex-col gap-2" data-testid="battle-extra">{extra}</div>}
    </>
  return (
    <>
      <div className="flex h-[15.5rem] flex-col gap-1.5 rounded-b-2xl border-4 hud-edge hud-base p-2 text-white" data-testid={testId} {...rest}>
        <div className="h-10 shrink-0 overflow-x-auto overflow-y-hidden" data-testid="battle-bottom-info">{info}</div>
        {/* Sem nada para escolher agora: o menu fica no lugar dele, apagado (os botões não somem nem mudam de lugar). */}
        <div className="h-[8.5rem] shrink-0" data-testid="battle-bottom-grid">{grid ?? <IdleMenu />}</div>
        <div className="h-10 shrink-0" data-testid="battle-bottom-footer">{footer}</div>
      </div>
      {/* Outras escolhas (Continuar, Batalhar de novo, Sair...): embaixo dos botões fixos, sem mexer neles. */}
      {extra && <div className="mt-2 flex w-full flex-col gap-2" data-testid="battle-extra">{extra}</div>}
    </>
  )
}

/** O menu apagado (enquanto o turno acontece ou é a vez do outro). */
function IdleMenu() {
  return <div aria-hidden="true" className="h-full"><MenuGrid>{['LUTAR', 'BOLSA', 'POKÉMON', 'FUGIR'].map(label => <MenuButton key={label} disabled>{label}</MenuButton>)}</MenuGrid></div>
}

/** As falas de item segurado em ação: mostram a faixa do item (como a das habilidades). Igual ao app. */
const ITEM_KEYS = new Set(['ateItem', 'itemUsedUp', 'itemActive', 'healedBy', 'itemShow'])

/** Divide a fala em partes que cabem na caixa de texto (como nos jogos: a caixa não aumenta; o resto vem depois). */
function dialogPages(text, box) {
  if (!box || !text || typeof document === 'undefined') return [text]
  const style = getComputedStyle(box)
  const width = box.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
  const height = box.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom)
  if (!(width > 0 && height > 0)) return [text]
  const probe = document.createElement('div')
  Object.assign(probe.style, { position: 'absolute', visibility: 'hidden', left: '-9999px', top: '0', width: `${width}px`, font: style.font, lineHeight: style.lineHeight, letterSpacing: style.letterSpacing, whiteSpace: 'normal', overflowWrap: 'break-word' })
  document.body.appendChild(probe)
  const fits = part => { probe.textContent = part; return probe.scrollHeight <= height + 1 }
  const pages = []
  if (fits(text)) pages.push(text)
  else {
    let page = ''
    for (const word of text.split(' ')) {
      const next = page ? `${page} ${word}` : word
      if (!page || fits(next)) page = next
      else { pages.push(page); page = word }
    }
    if (page) pages.push(page)
  }
  probe.remove()
  return pages
}

/** A caixa de texto da batalha (a mesma na normal e na dupla): sempre do mesmo tamanho; toda fala aparece nela e, se não couber, em partes (tocar passa para a próxima parte; na última, passa a fala). */
function BattleDialog({ text, onSkip, boxRef, narrow = false }) {
  const own = useRef(null)
  const ref = boxRef ?? own
  const [pages, setPages] = useState([text])
  const [page, setPage] = useState(0)
  useLayoutEffect(() => { setPages(dialogPages(text, ref.current)); setPage(0) }, [text, ref])
  const shown = pages[Math.min(page, pages.length - 1)] ?? text
  const more = page < pages.length - 1
  return (
    <button ref={ref} type="button" onClick={() => (more ? setPage(page + 1) : onSkip?.())}
      className={`bw-message absolute left-[1.25%] ${narrow ? 'right-[37.3%]' : 'right-[1.25%]'} bottom-[8.5%] z-30 h-[14.5%] cursor-pointer overflow-hidden px-[2.2%] py-[0.8%] text-left text-[2.3cqw] leading-snug font-bold`}
      data-testid="battle-text">
      {shown}
      {more && <span className="text-more absolute right-2 bottom-1 text-xs" data-testid="battle-text-more">▼</span>}
    </button>
  )
}

/** O item que ele segura (para a tela do time na troca): ' · 🎒 item', ou vazio. Igual ao app. */
function heldTag(battle, side, i) {
  const item = summaryOf(battle, side, i).item
  return item ? ` · 🎒 ${item}` : ''
}

/** O menu (LUTAR, BOLSA / POKÉMON, FUGIR) em 2×2, no mesmo lugar dos golpes. */
function MenuGrid({ children, testId }) {
  return <div className="dlg-box grid h-full grid-cols-2 grid-rows-2 gap-1.5 rounded-xl border-4 p-1.5 [&>button]:h-full" data-testid={testId}>{children}</div>
}

/** O que o item da Bolsa faz (na caixa de texto, ao tocar nele). Igual ao app. */
/** O que cada item X faz (a ajuda na Bolsa). Igual ao app. */
const X_HELP = { atk: 'Ataque', def: 'Defesa', spa: 'Ataque Especial', spd: 'Defesa Especial', spe: 'Velocidade', accuracy: 'Precisão' }
function itemHelp(it, healPct) {
  if (it.ball) return t('Jogar no Pokémon selvagem')
  if (it.x === 'crit') return t('Aumenta a chance de golpe crítico de quem está em campo')
  if (it.x === 'mist') return t('Protege os atributos do time contra quedas por 5 turnos')
  if (it.x) return t('+2 de {0} para quem está em campo').replace('{0}', t(X_HELP[it.x]))
  if (it.revive) return t('Revive com metade do HP')
  if (it.heal >= 9999) return t('Recupera todo o HP')
  return healPct ? t('Recupera {0}% do HP').replace('{0}', Math.round(HEAL_SHARE[it.slug] * 100)) : t('Recupera {0} de HP').replace('{0}', it.heal)
}

/** O botão de golpe (e de alvo): o mesmo na batalha normal e na dupla/tripla. */
/** Segurar (ou o botão direito): chama onHold e não conta como clique. */
function useHold(onHold) {
  const timer = useRef(null)
  const held = useRef(false)
  if (!onHold) return {}
  const stop = () => clearTimeout(timer.current)
  return {
    onPointerDown: () => {
      held.current = false
      timer.current = setTimeout(() => { held.current = true; onHold() }, 450)
    },
    onPointerUp: stop,
    onPointerLeave: stop,
    onPointerCancel: stop,
    onContextMenu: (e) => { e.preventDefault(); stop(); held.current = true; onHold() },
    onClickCapture: (e) => { if (held.current) { e.preventDefault(); e.stopPropagation(); held.current = false } },
  }
}

function MoveButton({ label, note, color, kind = '', disabled = false, onClick, onHold, onFocusMove, testId, children }) {
  const hold = useHold(onHold)
  return (
    // Desligado (sem PP), ainda dá para segurar e ver o golpe: o botão fica "aria-disabled" em vez de disabled.
    <button type="button" aria-disabled={disabled} onClick={disabled ? undefined : onClick} data-testid={testId} {...hold} onPointerEnter={onFocusMove} onFocus={onFocusMove}
      // Como no port de Black & White: escuro, com a cor do tipo na borda esquerda e o nome do tipo embaixo.
      className="port-move h-full min-h-0 cursor-pointer touch-manipulation overflow-hidden px-2 py-1 text-left text-white select-none aria-disabled:cursor-default aria-disabled:opacity-40"
      style={{ '--type': color, WebkitTouchCallout: 'none' }} data-no-translate>
      <div className="truncate text-sm font-black sm:text-base">{label}</div>
      {kind && <div className="truncate text-[9px] font-black tracking-widest sm:text-[10px]" style={{ color }}>{kind}</div>}
      {note && <div className="truncate text-[10px] font-bold opacity-90">{note}</div>}
      <div className="flex items-center justify-between gap-1 text-[11px] font-semibold">{children}</div>
    </button>
  )
}

const CATEGORY = { physical: ['💥', 'Físico'], special: ['🌀', 'Especial'], status: ['✨', 'Status'] }

/**
 * Segurando um golpe na batalha: a janela dele (como a descrição dos jogos), com o tipo, a categoria, o poder, a
 * precisão, o PP, a prioridade, o que ele faz e, contra o adversário, o dano estimado, a chance de crítico e a
 * efetividade. info: {move, foe, damage: [min, max], crit, eff}. Igual ao app.
 */
function MoveInfo({ info, onClose }) {
  const [text, setText] = useState(null)
  const move = info?.move
  useEffect(() => {
    if (!move) return undefined
    let live = true
    setText(null)
    // A descrição; sem ela (golpes novos), o texto do jogo.
    getMoves().then((all) => {
      const m = all[move.slug]
      const text = m ? localText('moves', m.name, m.effect) : ''
      if (live) setText(text === 'Sem descrição.' && m?.flavor ? m.flavor : text)
    }).catch(() => live && setText(''))
    return () => { live = false }
  }, [move])
  if (!move) return null
  const color = typeColor(move.type)
  const [icon, cat] = CATEGORY[move.category] ?? ['', move.category]
  const stat = (label, value, testId) => (
    <div className="rounded-xl bg-white/10 py-2 text-center" data-testid={testId}>
      <div className="text-lg font-black">{value}</div>
      <div className="text-[11px] font-bold opacity-75">{t(label)}</div>
    </div>
  )
  const { damage, crit, eff, foe } = info
  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/50 p-3 sm:items-center" onClick={onClose} data-testid="move-info-backdrop">
      <div className="panel-in w-full max-w-md rounded-3xl border-2 border-white/25 p-4 text-white shadow-2xl" onClick={(e) => e.stopPropagation()}
        style={{ background: `linear-gradient(135deg, ${color}, color-mix(in srgb, ${color} 45%, black))` }} data-testid="move-info" data-no-translate>
        <div className="flex items-start gap-2">
          <div className="min-w-0 flex-1">
            <h3 className="bw-text text-2xl leading-tight font-black">{move.name}</h3>
            <div className="mt-1 flex items-center gap-1.5">
              <TypeBadge type={move.type} />
              <span className="rounded-full bg-black/25 px-2 py-0.5 text-xs font-black">{icon} {t(cat)}</span>
            </div>
          </div>
          <button type="button" onClick={onClose} aria-label={t('Fechar')} data-testid="move-info-close" className="grid h-8 w-8 shrink-0 cursor-pointer place-items-center rounded-full bg-black/25 font-black">✕</button>
        </div>
        <div className={`mt-3 grid gap-1.5 ${move.priority ? 'grid-cols-4' : 'grid-cols-3'}`}>
          {stat('Poder', move.power > 0 ? move.power : '—', 'move-info-power')}
          {stat('Precisão', move.accuracy == null ? '—' : `${move.accuracy}%`, 'move-info-accuracy')}
          {stat('PP', `${move.pp}/${move.maxPp}`)}
          {move.priority ? stat('Prioridade', move.priority > 0 ? `+${move.priority}` : move.priority) : null}
        </div>
        {foe && move.category !== 'status' && (damage || eff != null) && (
          <div className="mt-2.5 flex items-center gap-2 rounded-xl bg-black/25 px-3 py-2 text-sm font-bold" data-testid="move-info-damage">
            <span className="min-w-0 flex-1">
              {t('Contra {0}').replace('{0}', foe)}
              {damage && `: ${damage[0] === damage[1] ? `${damage[0]}%` : `${damage[0]}–${damage[1]}%`} ${t('da vida')}`}
            </span>
            {crit != null && <span className="text-xs opacity-80">💥{crit}%</span>}
            <EffectTag eff={eff} />
          </div>
        )}
        <p className="mt-2.5 text-sm leading-snug" data-testid="move-info-text">{text == null ? '…' : text || t('Sem descrição.')}</p>
      </div>
    </div>
  )
}

function MenuButton({ children, onClick, className = '', disabled = false, testId }) {
  return (
    <button type="button" onClick={onClick} disabled={disabled} data-testid={testId} data-k={typeof children === 'string' ? children : undefined} className={`disabled:cursor-default disabled:opacity-40 dlg-btn cursor-pointer rounded-lg px-2 py-2 text-left font-black whitespace-nowrap ${className}`}>
      {`▸ ${t(children)}`}
    </button>
  )
}

export default function TurnBattlePage() {
  const user = useAuth((s) => (s.status === 'signedIn' ? s.user : null))
  const [game, setGame] = useState(null) // {battle, foeName, foeTrainer, challenge, endNote, next, key}
  const [factoryMode, setFactoryMode] = useState(false)
  const [factoryBusy, setFactoryBusy] = useState(false)
  // A passagem do mapa para a batalha: a Poké Ball cresce girando até cobrir a tela e abre ao meio. Igual ao app.
  const [ball, setBall] = useState(null)
  const [factoryError, setFactoryError] = useState('')
  const [hit, setHit] = useState(null)
  const [regions, setRegions] = useState([])
  useEffect(() => {
    getGymLeaders().then(setRegions).catch(() => setRegions([]))
  }, [])
  useEffect(() => {
    const battle = game?.battle
    return () => { if (battle) simulatorDispose(battle) }
  }, [game?.battle])
  // A corrida foi continuada em outro aparelho: a batalha daqui (velha) fecha sem gravar,
  // e a tela da corrida mostra onde ela está agora. Igual ao app.
  useEffect(() => useRunTakeover.subscribe(() => {
    setGame((g) => (g?.factory || g?.challenge?.kind === 'factory' ? { factory: true, key: (g.key ?? 0) + 1, takenOver: true } : g))
  }), [])

  useEffect(() => {
    battleHitter().then((h) => setHit(() => h))
  }, [])

  // Vindo do Draft: começa direto com os times escolhidos.
  const { state } = useLocation()
  const fromDraft = state?.mine?.length && state?.theirs?.length ? state : null
  useEffect(() => {
    if (!fromDraft) return
    let alive = true
    const seed = Math.floor(Math.random() * 2 ** 31)
    const ma = fromDraft.mine.map((id, i) => ({ id, set: fromDraft.mineSets?.[i] ?? null }))
    // A Raid da semana: o chefe gigante (nível 75, Dynamax ou Tera, mais forte).
    const mb = fromDraft.raid ? [raidMember()] : fromDraft.theirs.map((id) => ({ id, set: null }))
    Promise.all([battleMons(ma), battleMons(mb)]).then(([a, b]) => {
      if (!alive || !a.length || !b.length) return
      const battle = newBattle(a, b, seededRandom(seed), { seed })
      battle.members = a.length === ma.length && b.length === mb.length ? { mine: ma, theirs: mb } : null
      setGame({ battle, foeName: fromDraft.foeName, key: 1, ...(fromDraft.daily ? { challenge: { kind: 'daily' } } : fromDraft.raid ? { challenge: { kind: 'raid' } } : {}) })
    })
    return () => {
      alive = false
    }
  }, [fromDraft])

  if (!user) return <Empty>Entre na sua conta para batalhar com os amigos.</Empty>

  // "Batalhar de novo": monta tudo outra vez com os mesmos times (HP e PP cheios).
  // Revanche: a mesma semente, então tudo sai igual enquanto você jogar igual.
  const again = (same = false) => {
    const fresh = (team) => team.map((m) => ({ ...m, hp: m.maxHp, faintShown: false, moves: m.moves.map((mv) => ({ ...mv, pp: mv.maxPp })) }))
    const b = game.battle
    const seed = same && b.seed != null ? b.seed : Math.floor(Math.random() * 2 ** 31)
    const battle = newBattle(fresh(b.sides[0].team), fresh(b.sides[1].team), seededRandom(seed), {mode:b.mode,controllers:b.controllers,ai:b.ai,seed})
    battle.members = b.members
    setGame({ ...game, battle, endNote: '', next: null, key: game.key + 1 })
  }

  const leaders = regions.flatMap((r) => r.leaders)
  const challenge = game?.challenge ?? null
  const foeLeader = challenge ? leaders.find((l) => l.id === (challenge.kind === 'league' ? leagueOrder(regions.find((r) => r.region === challenge.region))[challenge.step]?.id : challenge.leader)) : null

  // Liga: o próximo da Elite dos Quatro (ou o Campeão) com o mesmo time seu.
  const nextLeague = async () => {
    const region = regions.find((r) => r.region === challenge.region)
    const step = challenge.step + 1
    const foe = leagueOrder(region)[step]
    const seed = Math.floor(Math.random() * 2 ** 31)
    const random = seededRandom(seed)
    const ma = game.battle.members.mine
    const mb = await leaderTeam(foe, random, challenge.difficulty)
    const [a, b] = await Promise.all([battleMons(ma), battleMons(mb)])
    const battle = newBattle(a, b, seededRandom(seed), { ai: challenge.difficulty === 'easy' ? 'easy' : 'normal', seed })
    battle.members = { mine: ma, theirs: mb.slice(0, b.length) }
    setGame({ battle, foeName: foe.name, foeTrainer: foe.trainer, challenge: { ...challenge, step }, key: game.key + 1 })
  }

  // Torre: o próximo adversário aleatório.
  const nextStreak = async () => {
    const wins = challenge.wins + 1
    const seed = Math.floor(Math.random() * 2 ** 31)
    const random = seededRandom(seed)
    const ma = game.battle.members.mine
    const mb = await randomTeam(random, streakDifficulty(wins, challenge.difficulty))
    const [a, b] = await Promise.all([battleMons(ma), battleMons(mb)])
    const battle = newBattle(a, b, seededRandom(seed), { ai: challenge.difficulty === 'easy' && wins < 3 ? 'easy' : 'normal', seed })
    battle.members = a.length === ma.length && b.length === mb.length ? { mine: ma, theirs: mb } : null
    setGame({ battle, foeName: '', foeTrainer: null, challenge: { ...challenge, wins }, key: game.key + 1 })
  }

  // Battle Factory: a corrida em tela cheia (resultado, loja, mapa) e a batalha do caminho escolhido.
  const openFactory = () => setGame((g) => ({ factory: true, key: (g?.key ?? 0) + 1 }))
  const factoryFloor = async (run) => {
    setFactoryBusy(true)
    setFactoryError('')
    const zoom = canPlayFx()
    if (zoom) setBall('close')
    try {
      // A Poké Ball fecha a tela enquanto a batalha é montada.
      let [battle] = await Promise.all([factoryBattle(run), zoom ? new Promise((r) => setTimeout(r, BALL_ZOOM_MS)) : null])
      // Saiu no meio da batalha do andar: refaz as jogadas guardadas (mesma semente) e continua de onde parou. Igual ao app.
      const saved = run.battle?.floor === run.floor ? run.battle.actions ?? [] : []
      if (saved.length && hit) {
        let resumed = false
        try {
          startBattle(battle)
          replayActions(battle, saved, hit)
          resumed = battle.winner == null
        } catch { /* os dados mudaram: começa de novo */ }
        if (!resumed) {
          simulatorDispose(battle)
          battle = await factoryBattle(run)
        }
      }
      // Cada jogada fica guardada na corrida (saindo no meio, a batalha volta daqui).
      battle.onLogged = () => {
        const f = factoryOf(useStore.getState().league)
        if (!f.run || f.run.floor !== run.floor) return
        saveFactory({ ...f, run: { ...f.run, battle: { floor: f.run.floor, actions: [...battle.actions] } } })
      }
      setGame((g) => ({ battle, ...factoryFoe(run), key: (g?.key ?? 0) + 1, fromBall: zoom }))
      if (zoom) {
        setBall('open')
        setTimeout(() => setBall(null), BALL_ZOOM_MS)
      }
    } catch (e) {
      setBall(null)
      setFactoryError(e.message || 'Não foi possível iniciar a batalha. Tente novamente.')
    } finally {
      setFactoryBusy(false)
    }
  }

  // Fim de uma batalha da jornada: insígnia, próxima da Liga ou Hall da Fama; Torre: a sequência; Factory: o andar.
  const finishChallenge = async () => {
    // O desafio do Pokémon do dia: vencer dá as moedas do Pokelike (1 vez por dia).
    if (challenge?.kind === 'daily') {
      if (game.battle.winner === 0) saveFactory(winDailyBattle(factoryOf(useStore.getState().league)))
      return
    }
    // A Raid da semana: o dano no chefe soma na barra do grupo (vencendo ou não).
    if (challenge?.kind === 'raid') {
      const damage = raidDamage(game.battle)
      saveFactory(raidAfterFight(factoryOf(useStore.getState().league), damage))
      if (user && damage > 0) addRaidHit(user, damage, weekKey()).catch(() => {})
      return
    }
    if (challenge?.kind === 'factory') {
      const factory = factoryOf(useStore.getState().league)
      // A batalha acabou: as jogadas guardadas (para continuar de onde parou) saem da corrida.
      const run = factory.run && Object.fromEntries(Object.entries(factory.run).filter(([k]) => k !== 'battle'))
      if (!run?.encounter) return
      const won = game.battle.winner === 0
      let endNote
      if (won) {
        const data = await getFactoryData()
        const next = winFloor(run, data, factoryAfter(game.battle, run))
        saveFactory({ ...factory, run: next })
        // Uma tela de vitória só: a do resultado do andar (XP, níveis, dinheiro), logo depois.
        endNote = ''
      } else {
        // Com uma Escape Rope na Bolsa, o time foge (pouco HP) e a corrida continua.
        const data = await getFactoryData()
        const escaped = escapeRope(run, data, factoryAfter(game.battle, run))
        if (escaped) {
          saveFactory({ ...factory, run: escaped })
          endNote = `🪢 ${t('Escape Rope! O time fugiu com pouco HP e a corrida continua.')}`
        } else {
          const after = endRun(factory, run)
          saveFactory(after)
          endNote = t('A corrida acabou no andar {0}: +{1} moedas. Recorde: andar {2}.').replace('{0}', run.floor).replace('{1}', after.last.coins).replace('{2}', after.best)
        }
      }
      // A batalha vira a tela da corrida sozinha (resultado, Enfermeira Joy, captura, carta, loja e mapa), no mesmo lugar.
      setGame((g) => (g ? { ...g, endNote, next: { label: `${t('Continuar')} →`, onClick: openFactory } } : g))
      const key = game.key
      setTimeout(() => setGame((g) => (g && !g.factory && g.key === key ? { factory: true, key: key + 1 } : g)), won ? 700 : 1800)
      return
    }
    if (challenge?.kind === 'duel') {
      // Duelo assíncrono: o resultado vai para o dono da defesa (ele recebe o aviso).
      const won = game.battle.winner === 0
      const user = useAuth.getState().user
      const turns = Math.max(1, game.battle.turn - 1)
      if (user?.uid && user.name) saveDuel(challenge.owner, { uid: user.uid, name: user.name, avatar: useStore.getState().avatar }, won, turns).catch(() => {})
      const endNote = `🛡️ ${t(won ? 'Você venceu a defesa de {0}! O resultado foi enviado.' : 'A defesa de {0} venceu. O resultado foi enviado.').replace('{0}', game.foeName || t('seu amigo'))}`
      setGame((g) => (g ? { ...g, endNote } : g))
      return
    }
    if (challenge?.kind === 'rule') {
      const won = game.battle.winner === 0
      if (won) useStore.getState().updateLeague((l) => ruleWin(l, challenge.week))
      const endNote = won ? `📜 ${t('Vitória na regra da semana! Vitórias nesta semana: {0}').replace('{0}', ruleWins(useStore.getState().league, challenge.week))}` : ''
      setGame((g) => (g ? { ...g, endNote } : g))
      return
    }
    if (challenge?.kind === 'weekly') {
      const won = game.battle.winner === 0
      let endNote = t('Não foi dessa vez. Tente de novo: o time da semana é sempre o mesmo.')
      if (won) {
        const turns = Math.max(1, game.battle.turn - 1)
        const { updateLeague, avatar } = useStore.getState()
        updateLeague((l) => weeklyWin(l, turns, challenge.week))
        const user = useAuth.getState().user
        if (user?.uid && user.name) saveWeekly(user.uid, user.name, challenge.week, turnsToScore(turns), avatar, 'battle').catch(() => {})
        endNote = `🏆 ${t('Você venceu o desafio da semana em {0} turnos! Recorde: {1}.').replace('{0}', turns).replace('{1}', weeklyBest(useStore.getState().league, challenge.week))}`
      }
      setGame((g) => (g ? { ...g, endNote } : g))
      return
    }
    if (challenge?.kind === 'tower') {
      const won = game.battle.winner === 0
      const { updateLeague } = useStore.getState()
      updateLeague((l) => streakResult(l, challenge.kind, won))
      const best = useStore.getState().league[challenge.kind].best
      const endNote = won
        ? `🔥 ${t('{0} vitórias seguidas!').replace('{0}', challenge.wins + 1)}`
        : t('A sequência terminou com {0} vitórias. Recorde: {1}.').replace('{0}', challenge.wins).replace('{1}', best)
      const next = won && game.battle.members ? { label: `⚔️ ${t('Próximo adversário')}`, onClick: () => nextStreak() } : null
      setGame((g) => (g ? { ...g, endNote, next } : g))
      return
    }
    if (!challenge || !foeLeader) return
    const won = game.battle.winner === 0
    const { league, updateLeague, trainer } = useStore.getState()
    const region = regionOf(regions, foeLeader.id)
    let endNote = '', next = null
    if (challenge.kind === 'gym') {
      if (won) {
        const had = badgesOf(league, region).includes(foeLeader.id)
        const after = winBadge(league, regions, foeLeader)
        updateLeague(() => after)
        if (!had && badgesOf(after, region).length > badgesOf(league, region).length) {
          endNote = `🏅 ${t('Você ganhou a insígnia de {0}!').replace('{0}', foeLeader.name)}`
          if (!leagueOpen(league, region) && leagueOpen(after, region)) endNote += ` ${t('A Liga de {0} foi liberada!').replace('{0}', region.region)}`
        }
      }
    } else if (challenge.kind === 'league') {
      const order = leagueOrder(region)
      if (!won) endNote = t('A Liga acabou. Tente de novo!')
      else if (challenge.step < order.length - 1) {
        const foe = order[challenge.step + 1]
        endNote = t('Próximo desafiante: {0}').replace('{0}', foe.name)
        if (game.battle.members) next = { label: `⚔️ ${t('Enfrentar {0}').replace('{0}', foe.name)}`, onClick: nextLeague }
      } else {
        updateLeague((l) => addHallOfFame(l, region, game.battle.members?.mine.map((m) => m.id) ?? [], trainer))
        endNote = `🏆 ${t('Você venceu a Liga de {0} e entrou no Hall da Fama!').replace('{0}', region.region)}`
      }
    }
    setGame((g) => (g ? { ...g, endNote, next } : g))
  }

  return (
    <div className="space-y-6">
      {ball && <BallZoom phase={ball} />}
      <PageHeader
        eyebrow="Arena"
        title="Batalha"
        subtitle={
          factoryMode || game?.factory || challenge?.kind === 'factory'
            ? 'Pokelike: sem nível máximo. Batalha por turnos como nos jogos, com o computador jogando pelo outro lado.'
            : 'Nível máximo 50. Batalha por turnos como nos jogos: seu time contra o de um amigo (ou um aleatório), com o computador jogando pelo outro lado.'
        }
      />
      <Link to="/batalha" className="inline-flex items-center gap-1 text-sm text-muted hover:text-text">
        <Icon name="back" size={16} /> Centro de Batalha
      </Link>
      {game?.factory ? (
        <>
          {factoryError && <p className="text-sm font-bold text-red-500">{t(factoryError)}</p>}
          {game.takenOver && <p className="rounded-xl bg-amber-500/15 px-3 py-2 text-sm font-bold text-amber-700 dark:text-amber-300" data-testid="run-takeover">{t('Corrida continuada em outro aparelho. Ela segue de onde parou lá.')}</p>}
          {/* No PC, a mesma coluna da batalha (o lugar do registro fica vazio): as duas caixas com a mesma largura. */}
          <div key={`factory-${game.key}`} className="screen-fade max-lg:mx-auto max-lg:max-w-3xl lg:grid lg:grid-cols-[minmax(0,48rem)_minmax(16rem,1fr)] lg:gap-5" data-testid="factory-wrap">
            <div><FactoryScreen key={game.key} onBattle={factoryFloor} onExit={() => setGame(null)} busy={factoryBusy} /></div>
          </div>
        </>
      ) : !game || !hit ? (
        <Setup duel={state?.duel ?? null} onFactory={setFactoryMode} onFactoryRun={openFactory} onStart={(battle, foeName, foeTrainer = null, challenge = null) => setGame({ battle, foeName, foeTrainer, challenge, key: 1 })} />
      ) : (
        <Battle
          key={game.key}
          // O lugar: o ginásio do líder, a Liga (Elite dos Quatro e Campeão) ou o da Battle Factory.
          battle={Object.assign(game.battle, { scene: game.battle.scene ?? sceneOfBoss(challenge?.kind) ?? undefined })}
          foeName={game.foeName}
          foeTrainer={game.foeTrainer}
          hit={hit}
          fromBall={Boolean(game.fromBall)}
          onExit={() => setGame(null)}
          onAgain={['league', 'tower', 'factory', 'weekly'].includes(challenge?.kind) ? null : () => again()}
          onRematch={['league', 'tower', 'factory'].includes(challenge?.kind) || game.battle.seed == null ? null : () => again(true)}
          // Na Battle Factory, sem chefe: a música do lugar.
          keepMine={challenge?.kind === 'factory'}
          // Na história do Pokelike: a fala do chefe quando ele manda o último Pokémon.
          taunt={challenge?.kind === 'factory' && challenge.boss && factoryDataNow() ? sceneLines(factoryDataNow(), sceneRegion(challenge.boss), 'last', `${challenge.boss.name}@${bossCity(factoryDataNow(), factoryOf(useStore.getState().league).run)}`, language).map(([who, text]) => (who ? `${t(who)}: ${text}` : text)) : []}
          vs={foeLeader ?? (VS_KIND[challenge?.boss?.kind] ? challenge.boss : null)}
          // Sem chefe: o tema de batalha da região, como num ginásio dela (na Battle Factory, a da corrida).
          music={!foeLeader && !challenge?.boss && challenge?.kind === 'factory' && factoryDataNow() ? battleMusic(factoryDataNow(), factoryOf(useStore.getState().league).run) : musicOf(foeLeader ?? challenge?.boss, game.battle.sides[1].team[game.battle.sides[1].active].id, game.battle.seed ?? 0)}
          wild={Boolean(challenge?.wild)}
          endNote={game.endNote}
          next={game.next}
          onFinish={(foeTrainer) => {
            // Histórico e replay (lib/battleLog.js): só batalhas individuais que dá para refazer.
            // A Factory fica fora do histórico: o replay não refaz as bolsas da corrida.
            if (game.battle.members && game.battle.seed != null && challenge?.kind !== 'factory') useStore.getState().addBattle(battleRecord(game.battle, { foeName: game.foeName, foeTrainer }))
            finishChallenge()
          }}
        />
      )}
    </div>
  )
}
