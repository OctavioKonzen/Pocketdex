// O cenário da batalha: o campo clássico (faixas e duas bases) nas cores do
// lugar, com o que tem nele desenhado atrás: prédios na cidade, árvores na
// floresta, estalactites na caverna, ondas no mar, montanhas, vulcão, neve,
// torre, nuvens. O clima (chuva, sol...) muda as cores do céu e do chão.
// Igual ao app (lib/widgets/battle_scene.dart).

import { spriteUrl } from '../lib/data'
import { useEffect, useRef } from 'react'

/** As cores de cada lugar: [céu, chão, base escura, base clara]. 'grass' é o campo de sempre. */
export const SCENE_COLORS = {
  grass: ['#b9e6bd', '#edf9c8', '#7eba62', '#a9d57b'],
  forest: ['#9fd39a', '#d3ebb4', '#4f8a3c', '#6fae4f'],
  water: ['#9fdcff', '#5fb4e8', '#2f74b5', '#5aa0dc'],
  cave: ['#5b5147', '#a89c8a', '#6b5f52', '#8a7d6d'],
  mountain: ['#c9d3dc', '#e7e2d4', '#8f8a80', '#aba497'],
  volcano: ['#f3b38a', '#f7d9b5', '#b4532a', '#d0743e'],
  city: ['#c7d2fe', '#e2e8f0', '#94a3b8', '#b6c2d1'],
  snow: ['#dbeafe', '#f8fafc', '#a5c3dd', '#cfe0ef'],
  tower: ['#a78bfa', '#ddd6fe', '#7c6ba8', '#9d8cc9'],
  sky: ['#bae6fd', '#f0f9ff', '#cbd5e1', '#e2e8f0'],
  center: ['#fbcfe8', '#fdf2f8', '#f472b6', '#f9a8d4'],
  over: ['#94a3b8', '#cbd5e1', '#64748b', '#94a3b8'],
}
const WEATHER_COLORS = { rain: ['#a1bac4', '#d6e3d6'], sun: ['#ffe4a1', '#e8f6b6'], sand: ['#d1bd96', '#eee2ad'], hail: ['#bacbd8', '#eef5e3'], snow: ['#bacbd8', '#eef5e3'] }

/** O que tem no lugar, atrás das bases (coordenadas do campo: 160 × 100). */
function Scenery({ scene }) {
  if (scene === 'city') {
    const blocks = [[0, 14, 22], [16, 10, 30], [28, 16, 18], [46, 12, 26], [60, 18, 34], [80, 10, 22], [92, 16, 28], [110, 12, 20], [124, 18, 32], [144, 16, 24]]
    return (
      <g>
        {blocks.map(([x, w, h]) => (
          <g key={x}>
            <rect x={x} y={40 - h} width={w} height={h} fill="#94a3b8" opacity="0.75" />
            {Array.from({ length: Math.floor(h / 6) }, (_, r) => Array.from({ length: Math.floor(w / 5) }, (_, c) => (
              <rect key={`${r}-${c}`} x={x + 1.5 + c * 5} y={40 - h + 2 + r * 6} width="2" height="2.5" fill="#fef9c3" opacity="0.8" />
            )))}
          </g>
        ))}
        <rect y="40" width="160" height="3" fill="#64748b" opacity="0.6" />
      </g>
    )
  }
  if (scene === 'forest') {
    const trees = [4, 16, 27, 40, 52, 66, 79, 92, 104, 117, 129, 142, 154]
    return (
      <g>
        {trees.map((x, i) => (
          <g key={x}>
            <polygon points={`${x - 7},${42 - (i % 3) * 3} ${x},${18 - (i % 3) * 4} ${x + 7},${42 - (i % 3) * 3}`} fill={i % 2 ? '#2f6b2a' : '#3f7d32'} />
            <rect x={x - 1} y={41 - (i % 3) * 3} width="2" height="4" fill="#5b3a1e" />
          </g>
        ))}
      </g>
    )
  }
  if (scene === 'cave') {
    return (
      <g>
        <rect width="160" height="12" fill="#3f372f" />
        {Array.from({ length: 16 }, (_, i) => (
          <polygon key={i} points={`${i * 10},12 ${i * 10 + 5},${18 + (i % 3) * 5} ${i * 10 + 10},12`} fill="#3f372f" />
        ))}
        {[[20, 60, 6], [70, 64, 4], [140, 58, 7]].map(([x, y, r]) => <ellipse key={x} cx={x} cy={y} rx={r * 1.6} ry={r} fill="#6b5f52" opacity="0.7" />)}
      </g>
    )
  }
  if (scene === 'water') {
    return (
      <g>
        <rect y="38" width="160" height="62" fill="#3b8fd4" opacity="0.55" />
        {Array.from({ length: 9 }, (_, r) => Array.from({ length: 8 }, (_, c) => (
          <path key={`${r}-${c}`} d={`M${c * 20 + (r % 2) * 10} ${42 + r * 6.5} q3 -2 6 0 t6 0`} stroke="#fff" strokeWidth="0.6" fill="none" opacity="0.6" />
        )))}
      </g>
    )
  }
  if (scene === 'mountain' || scene === 'volcano') {
    const volcano = scene === 'volcano'
    return (
      <g>
        <polygon points="-10,42 30,8 70,42" fill={volcano ? '#7c2d12' : '#8f8a80'} opacity="0.8" />
        <polygon points="50,42 100,2 150,42" fill={volcano ? '#9a3412' : '#a8a29e'} opacity="0.85" />
        <polygon points="120,42 150,16 180,42" fill={volcano ? '#7c2d12' : '#8f8a80'} opacity="0.8" />
        {volcano ? (
          <>
            <polygon points="92,8 100,2 108,8" fill="#f97316" />
            {[[100, -4, 6], [106, -10, 5], [96, -14, 4]].map(([x, y, r]) => <circle key={y} cx={x} cy={y + 4} r={r} fill="#57534e" opacity="0.5" />)}
          </>
        ) : (
          <>
            <polygon points="22,15 30,8 38,15" fill="#fff" />
            <polygon points="90,10 100,2 110,10" fill="#fff" />
          </>
        )}
      </g>
    )
  }
  if (scene === 'snow') {
    return (
      <g>
        <ellipse cx="30" cy="42" rx="45" ry="12" fill="#fff" opacity="0.9" />
        <ellipse cx="120" cy="40" rx="55" ry="14" fill="#fff" opacity="0.9" />
        {Array.from({ length: 30 }, (_, i) => <circle key={i} cx={(i * 37) % 160} cy={(i * 23) % 40} r="0.8" fill="#fff" />)}
      </g>
    )
  }
  if (scene === 'tower') {
    return (
      <g>
        {[10, 40, 120, 150].map((x) => (
          <g key={x}>
            <rect x={x - 4} y="6" width="8" height="38" fill="#5b4b8a" opacity="0.8" />
            <rect x={x - 6} y="4" width="12" height="3" fill="#4c3d7a" />
          </g>
        ))}
        {[[60, 40], [80, 42], [100, 40]].map(([x, y]) => <rect key={x} x={x - 3} y={y - 7} width="6" height="8" rx="3" fill="#6d5ba3" opacity="0.7" />)}
      </g>
    )
  }
  if (scene === 'sky') {
    return (
      <g>
        {[[20, 14, 12], [70, 8, 16], [130, 18, 13], [100, 30, 9]].map(([x, y, r]) => (
          <g key={x} fill="#fff" opacity="0.9">
            <ellipse cx={x} cy={y} rx={r} ry={r * 0.45} />
            <ellipse cx={x + r * 0.6} cy={y - 2} rx={r * 0.6} ry={r * 0.4} />
          </g>
        ))}
      </g>
    )
  }
  if (scene === 'center') {
    return (
      <g>
        <rect x="64" y="8" width="32" height="30" rx="3" fill="#fff" opacity="0.8" />
        <rect x="77" y="13" width="6" height="18" fill="#ef4444" />
        <rect x="71" y="19" width="18" height="6" fill="#ef4444" />
      </g>
    )
  }
  return null
}

/** O campo da batalha no lugar (scene) e no clima (weather). */
/**
 * As bases dos dois lados: [cx, cy, rx, ry] no campo (160 × 100). 'bw': como
 * no Black & White (a do adversário lá atrás à direita, a sua grande na frente
 * à esquerda, cortada pela caixa do texto); 'classic': o campo de antes.
 */
export const PLATFORMS = {
  classic: { foe: [120, 45, 32, 8], mine: [38, 91, 42, 12] },
  // Iguais às das imagens dos cenários (sprites/battle/<lugar>.webp).
  bw: { foe: [122, 40, 38, 6.5], mine: [74, 80, 84, 20] },
}

/**
 * Os lugares que têm imagem (sprites/battle/<lugar>.webp, feitas por
 * tool/battle_backgrounds.py, sem as bases: PlatformBase põe uma embaixo de cada
 * Pokémon) e a versão de cada clima (sprites/battle-weather/<lugar>-sun/rain/sand/snow.webp):
 * Sunny Day, Rain Dance... mudam o cenário. Igual ao app.
 */
/** Os ginásios (um por tipo: o do líder), as salas dos Campeões (uma por região) e as bases das equipes vilãs. Igual ao app. */
export const GYM_TYPES = ['normal', 'fire', 'water', 'grass', 'electric', 'ice', 'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy']
export const CHAMPION_REGIONS = ['kanto', 'johto', 'hoenn', 'sinnoh', 'unova', 'kalos', 'alola', 'galar', 'paldea']
export const VILLAIN_BASES = ['rocket', 'aqua', 'magma', 'galactic', 'plasma', 'flare', 'skull', 'aether', 'star']
const INDOOR = [...GYM_TYPES.map((t) => `gym-${t}`), ...GYM_TYPES.map((t) => `elite-${t}`), ...CHAMPION_REGIONS.map((r) => `champion-${r}`), ...VILLAIN_BASES.map((b) => `base-${b}`)]
export const SCENE_IMAGES = ['grass', 'forest', 'water', 'beach', 'underwater', 'swamp', 'sewer', 'cave', 'icecave', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'tower', 'gym', 'league', 'center', 'ruins', 'flowers', 'plant', 'crystal', 'dunes', 'bamboo', 'temple', 'lavacave', 'poisoncave', 'seacave', 'waterfall', 'store', 'casino', 'school', 'stage', 'subway', 'ship', 'bridge', 'park', 'museum', 'silph', 'radio', 'seafoam', 'lake', 'library', 'mansion', 'space', 'lab', 'observatory', 'coldstorage', 'dojo', 'dragonsden', 'spearpillar', 'origin', 'burnedtower', 'lighthouse', 'skypillar', 'whirl', 'lakeside', 'acuity', 'hotel', 'wildarea', 'town-village', 'town-port', 'town-metro', 'town-snow', 'town-mountain', 'town-island', 'town-old', 'town-forest', 'town-flower', 'town-desert', 'town-industrial', 'town-water', 'town-volcano', 'town-league', ...INDOOR]
const usable = (scene) => (SCENE_IMAGES.includes(scene) || SCENE_COLORS[scene] ? scene : 'grass')
/** Os lugares abertos que escurecem à noite (as dunas e o Spear Pillar já são desenhados de noite). Igual ao app. */
const NIGHT_SCENES = ['bridge', 'park', 'ship', 'grass', 'forest', 'water', 'beach', 'swamp', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'bamboo', 'lake', 'lakeside', 'acuity', 'wildarea', 'skypillar', 'town-village', 'town-port', 'town-metro', 'town-snow', 'town-mountain', 'town-island', 'town-old', 'town-forest', 'town-flower', 'town-desert', 'town-industrial', 'town-water', 'town-volcano', 'town-league']
/** Os lugares fechados com janela (ou teto aberto) para fora: lá dentro, a luz muda de leve com a hora. Igual ao app. */
const WINDOW_SCENES = ['school', 'silph', 'lighthouse', 'library', 'burnedtower']
/**
 * A sombra do Pokémon na batalha (como no Black & White 2: o desenho dele, escuro e deitado no chão): quanto ela escurece
 * pelo lugar, pelo clima e pela hora. Debaixo d'água, nenhuma; no sol forte, mais forte; à noite, mais fraca. Igual ao app.
 */
export function shadowAlpha(scene, weather = '', phase = dayPhase()) {
  if (scene === 'underwater') return 0
  if (weather === 'sun') return 0.5
  const open = NIGHT_SCENES.includes(scene)
  if (open && phase === 'night') return 0.18
  if (open && (phase === 'dawn' || phase === 'dusk')) return 0.28
  return 0.36
}
/** Noite pelo relógio de verdade: das 19h às 6h (igual a clockOf em lib/factoryRun.js). */
export const isNight = (date = new Date()) => date.getHours() >= 19 || date.getHours() < 6
/** A hora do dia no cenário (pelo relógio de quem joga): amanhecer (6h–8h), entardecer (17h–19h), noite ou dia. Igual ao app. */
export const dayPhase = (date = new Date()) => (isNight(date) ? 'night' : date.getHours() < 8 ? 'dawn' : date.getHours() >= 17 ? 'dusk' : 'day')
/**
 * Quão forte está a luz da hora (0 a 1), mudando aos poucos pelos minutos: o entardecer começa fraco e vai alaranjando
 * até a noite; a noite chega e vai embora mais clara; o amanhecer some aos poucos até o dia. Igual ao app (skyStrength).
 */
export function skyStrength(date = new Date()) {
  const m = date.getHours() * 60 + date.getMinutes()
  const ramp = (from, to, a, b) => a + ((m - from) / (to - from)) * (b - a)
  if (m >= 17 * 60 && m < 19 * 60) return ramp(17 * 60, 19 * 60, 0.35, 1)
  if (m >= 19 * 60 && m < 20 * 60) return ramp(19 * 60, 20 * 60, 0.6, 1)
  if (m >= 5 * 60 && m < 6 * 60) return ramp(5 * 60, 6 * 60, 1, 0.6)
  if (m >= 6 * 60 && m < 8 * 60) return ramp(6 * 60, 8 * 60, 1, 0.35)
  return 1
}
/** O clima na imagem (o granizo usa a de neve). */
const WEATHER_IMAGE = { sun: 'sun', rain: 'rain', sand: 'sand', hail: 'snow', snow: 'snow' }
/** Batalha comum (sem lugar): um destes, sorteado pela semente. */
const OUTDOOR = ['grass', 'forest', 'water', 'beach', 'swamp', 'cave', 'icecave', 'lavacave', 'poisoncave', 'seacave', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'dunes', 'bamboo']
/** O cenário da batalha: o do lugar (a rota da Battle Factory, o ginásio, a Liga) ou, numa batalha comum, um sorteado. Igual ao app. */
export function battleScene(scene, seed) {
  return usable(scene || OUTDOOR[Math.abs(Number(seed) || 0) % OUTDOOR.length])
}

/** Líder de ginásio no ginásio; Elite dos Quatro e Campeão na Liga. */
export const sceneOfBoss = (kind) => (kind === 'gym' ? 'gym' : kind === 'elite' || kind === 'champion' || kind === 'league' ? 'league' : null)

/**
 * O tamanho na batalha pela altura do Pokémon (decímetros), como nos jogos:
 * um Joltik bem pequeno, um Pikachu pequeno, um Charizard quase do tamanho do
 * espaço e os gigantes (Wailord, Gigantamax) ocupando tudo. Igual ao app.
 */
export const battleScale = (height) => Math.min(1, Math.max(0.3, Math.sqrt((height ?? 10) / 20)))

/**
 * A altura de uma pessoa (~16 dm) na mesma escala dos Pokémon, num campo de
 * largura w: lá atrás (a caixa do Pokémon de lá tem w*0,26) e na frente (a do
 * seu, w*0,58). Igual ao app.
 */
export const farPerson = (w) => w * 0.26 * 0.95 * battleScale(16)
export const nearPerson = (w) => w * 0.58 * 0.95 * battleScale(16)

/**
 * Onde ficam os pés do adversário em cada lugar (fração da altura do campo):
 * um pouco para dentro do chão de cada cenário (tool/battle_backgrounds.py,
 * foe_feet), para a base dele ficar no chão e não voando. Igual ao app.
 */
export const GROUND_FEET = { grass: 0.487, forest: 0.527, water: 0.487, beach: 0.508, underwater: 0.527, swamp: 0.487, sewer: 0.54, cave: 0.519, icecave: 0.519, mountain: 0.492, desert: 0.495, volcano: 0.5, snow: 0.487, city: 0.506, sky: 0.45, tower: 0.527, gym: 0.527, league: 0.527, center: 0.527, ruins: 0.497, flowers: 0.487, plant: 0.532, crystal: 0.522, dunes: 0.497, bamboo: 0.527, temple: 0.54, lavacave: 0.519, poisoncave: 0.519, seacave: 0.519, waterfall: 0.527, store: 0.527, casino: 0.527, school: 0.527, stage: 0.527, subway: 0.527, ship: 0.535, bridge: 0.527, park: 0.527, museum: 0.527, silph: 0.527, radio: 0.527, seafoam: 0.508, lake: 0.492, library: 0.527, mansion: 0.527, space: 0.527, lab: 0.527, observatory: 0.527, coldstorage: 0.527, dojo: 0.527, dragonsden: 0.506, spearpillar: 0.514, origin: 0.519, burnedtower: 0.527, lighthouse: 0.527, skypillar: 0.522, whirl: 0.506, lakeside: 0.492, acuity: 0.492, hotel: 0.527, wildarea: 0.487, 'town-village': 0.522, 'town-port': 0.554, 'town-metro': 0.508, 'town-snow': 0.522, 'town-mountain': 0.522, 'town-island': 0.522, 'town-old': 0.527, 'town-forest': 0.522, 'town-flower': 0.514, 'town-desert': 0.522, 'town-industrial': 0.527, 'town-water': 0.514, 'town-volcano': 0.522, 'town-league': 0.527 }
/** A distância do pé do adversário até a borda de baixo do campo (fração), para o "bottom" da caixa dele. */
export const foeBottom = (scene) => 1 - (GROUND_FEET[scene] ?? (INDOOR.includes(scene) ? 0.527 : 0.45))

/** Largura da base (fração da caixa do Pokémon) pelo tamanho dele: centralizada nele e do tamanho dele. Igual ao app. */
export const baseWidth = (scale) => 0.55 + 0.85 * scale

/**
 * A base embaixo do Pokémon (sprites/battle/<lugar>-base-<foe|mine>.webp, com a
 * cor do chão do lugar): o meio dela nos pés dele e a largura pelo tamanho
 * dele. Fica dentro da caixa (quadrada) do Pokémon, antes dele.
 */
export function PlatformBase({ scene, side, scale = 1 }) {
  if (!SCENE_IMAGES.includes(scene)) return null
  return (
    <img
      src={spriteUrl(`battle/${scene}-base-${side}.webp`)}
      alt=""
      aria-hidden="true"
      className="pixelated pointer-events-none absolute left-1/2 max-w-none"
      style={{ width: `${baseWidth(scale) * 100}%`, bottom: '2.5%', transform: 'translate(-50%, 50%)' }}
      data-testid={`base-${side}`}
    />
  )
}

export function BattleBackground({ weather = '', scene = 'grass', layout = 'classic', bleed = false }) {
  const { foe, mine } = PLATFORMS[layout] ?? PLATFORMS.classic
  if (layout === 'bw' && SCENE_IMAGES.includes(scene)) {
    // A do clima por cima da normal, aparecendo devagar quando o golpe muda o clima.
    const sky = WEATHER_IMAGE[weather]
    const tile = (
      <>
        <img src={spriteUrl(`battle/${scene}.webp`)} alt="" className="pixelated absolute inset-0 h-full w-full object-fill" />
        {Object.values(WEATHER_IMAGE).filter((w, i, all) => all.indexOf(w) === i).map((w) => (
          <img key={w} src={spriteUrl(`battle-weather/${scene}-${w}.webp`)} alt="" loading="lazy" className="pixelated absolute inset-0 h-full w-full object-fill transition-opacity duration-700" style={{ opacity: sky === w ? 1 : 0 }} />
        ))}
        {/* À noite (pelo relógio de quem joga), os lugares abertos ficam escuros e azulados. */}
        {NIGHT_SCENES.includes(scene) && isNight() && <div className="night-tint absolute inset-0" style={{ opacity: skyStrength() }} data-testid="night-tint" />}
        {/* E as estrelas no céu; no amanhecer e no entardecer, a luz rosada ou alaranjada. */}
        {NIGHT_SCENES.includes(scene) && isNight() && <div className="night-stars absolute inset-x-0 top-0 h-[45%]" data-testid="night-stars" />}
        {NIGHT_SCENES.includes(scene) && isNight() && <div className="night-moon" data-testid="night-moon" />}
        {NIGHT_SCENES.includes(scene) && ['dawn', 'dusk'].includes(dayPhase()) && <div className={`${dayPhase()}-tint absolute inset-0`} style={{ opacity: skyStrength() }} data-testid={`${dayPhase()}-tint`} />}
        {/* Lá dentro, com janela para fora: a luz muda de leve (sem estrelas nem lua). */}
        {WINDOW_SCENES.includes(scene) && dayPhase() !== 'day' && <div className={`window-${dayPhase()} absolute inset-0`} data-testid={`${dayPhase()}-tint`} />}
      </>
    )
    return (
      <div className="pointer-events-none absolute inset-0" aria-hidden="true" data-scene={scene} data-weather={sky ?? ''}>
        {bleed
          ? // O cenário continua além da borda (cópias espelhadas em volta): a câmera do golpe tremendo, girando ou se
            // afastando mostra mais cenário em vez da borda. Igual ao app (SceneBleed).
            [-1, 0, 1].flatMap((j) => [-1, 0, 1].map((i) => (
              <div key={`${i}${j}`} className="absolute h-full w-full" style={{ left: `${i * 100}%`, top: `${j * 100}%`, transform: i || j ? `scale(${i ? -1 : 1},${j ? -1 : 1})` : undefined }}>
                {tile}
              </div>
            )))
          : tile}
      </div>
    )
  }
  const [skyTop, ground, dark, light] = SCENE_COLORS[scene] ?? SCENE_COLORS.grass
  const [top, bottom] = WEATHER_COLORS[weather] ?? [skyTop, ground]
  const id = `scene-${scene}-${weather || 'clear'}`
  return (
    <svg className="pointer-events-none absolute inset-0 h-full w-full" viewBox="0 0 160 100" preserveAspectRatio="none" aria-hidden="true" data-scene={scene}>
      <defs>
        <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
          <stop stopColor={top} />
          <stop offset="1" stopColor={bottom} />
        </linearGradient>
      </defs>
      <rect width="160" height="100" fill={`url(#${id})`} />
      <Scenery scene={scene} />
      {Array.from({ length: 50 }, (_, i) => <rect key={i} y={i * 2} width="160" height="0.4" fill="#fff" opacity="0.2" />)}
      {[foe, mine].map(([cx, cy, rx, ry]) => (
        <g key={cx}>
          <ellipse cx={cx} cy={cy} rx={rx} ry={ry} fill={dark} />
          <ellipse cx={cx} cy={cy - ry * 0.15} rx={rx * 0.91} ry={ry * 0.75} fill={light} />
        </g>
      ))}
    </svg>
  )
}

/** O que se mexe em cada cenário do mapa (nada nos lugares fechados). Igual ao app (MapAmbience.kindsOf). */
/** Os lugares a céu aberto que mudam com a estação (flores, folhas laranja, neve). Igual ao app. */
export const SEASON_SCENES = ['grass', 'forest', 'flowers', 'bamboo', 'park', 'lakeside', 'lake', 'mountain', 'swamp', 'city', 'ruins', 'wildarea', 'bridge', 'town-village', 'town-forest', 'town-flower', 'town-city', 'town-water', 'town-port']
export function ambienceKinds(scene, hour = new Date().getHours(), season = null) {
  const night = hour >= 19 || hour < 6
  const has = (list) => list.includes(scene)
  return [
    // A estação (como no Black & White): flores na primavera, folhas laranja no outono, neve no inverno.
    ...(season && season !== 'summer' && has(SEASON_SCENES) ? [season] : []),
    ...(NIGHT_SCENES.includes(scene) && !night && scene !== 'underwater' ? ['clouds'] : []),
    ...(has(['forest', 'flowers', 'bamboo', 'town-forest', 'town-flower', 'park']) ? ['leaves'] : []),
    ...(has(['water', 'beach', 'lake', 'lakeside', 'town-port', 'town-island', 'town-water']) ? ['waves'] : []),
    ...(has(['town-industrial', 'volcano', 'town-volcano']) ? ['smoke'] : []),
    ...(has(['snow', 'town-snow', 'acuity']) ? ['snow'] : []),
    ...(night && has(['grass', 'forest', 'flowers', 'swamp', 'lakeside', 'town-village', 'town-forest', 'park']) ? ['fireflies'] : []),
    // O ginásio (e a sala da Elite) do tipo: brasas no de fogo, faíscas no elétrico, bolhas no de água... Igual ao app.
    ...(GYM_AMBIENCE[String(scene ?? '').replace(/^(gym|elite)-/, '')] && /^(gym|elite)-/.test(scene ?? '') ? [GYM_AMBIENCE[String(scene).replace(/^(gym|elite)-/, '')]] : []),
  ]
}
/** O que se mexe no ginásio de cada tipo. Igual ao app (MapAmbience.gymKinds). */
export const GYM_AMBIENCE = { fire: 'embers', electric: 'sparks', water: 'bubbles', ice: 'snow', grass: 'leaves', ghost: 'wisps' }

// Um número de 0 a 1 que sempre dá o mesmo para i. Igual ao app.
const rnd = (i) => {
  const x = Math.sin(i * 127.1 + 311.7) * 43758.5453
  return x - Math.floor(x)
}

/** Desenha o cenário vivo no tempo t (0 a 1, uma volta a cada 24 s). Igual ao app (_AmbiencePainter). */
export function paintAmbience(g, kinds, t, w, h) {
  const circle = (x, y, r, c) => {
    g.fillStyle = c
    g.beginPath()
    g.arc(x, y, r, 0, Math.PI * 2)
    g.fill()
  }
  const oval = (x, y, ow, oh, c) => {
    g.fillStyle = c
    g.beginPath()
    g.ellipse(x, y, ow / 2, oh / 2, 0, 0, Math.PI * 2)
    g.fill()
  }
  for (const kind of kinds) {
    if (kind === 'clouds') {
      for (let i = 0; i < 3; i++) {
        const x = ((t * (0.6 + i * 0.25) + rnd(i)) % 1.3 - 0.15) * w
        const y = h * (0.05 + 0.08 * i)
        oval(x, y, w * 0.22, h * 0.05, 'rgba(255,255,255,0.25)')
        oval(x + w * 0.05, y - h * 0.02, w * 0.12, h * 0.05, 'rgba(255,255,255,0.25)')
      }
    } else if (kind === 'leaves') {
      for (let i = 0; i < 9; i++) {
        const k = (t * 3 + rnd(i)) % 1
        const x = ((rnd(i + 20) + k * 0.3 + Math.sin((k + i) * 6) * 0.03) % 1) * w
        const y = k * h * 1.1 - h * 0.05
        g.save()
        g.translate(x, y)
        g.rotate(k * 12 + i)
        oval(0, 0, w * 0.012, w * 0.006, i % 2 === 0 ? 'rgba(124,179,66,0.8)' : 'rgba(224,160,48,0.8)')
        g.restore()
      }
    } else if (kind === 'waves') {
      g.lineWidth = h * 0.004
      for (let i = 0; i < 10; i++) {
        const k = (t * 4 + rnd(i)) % 1
        g.strokeStyle = `rgba(255,255,255,${0.55 * Math.sin(k * Math.PI)})`
        const x = rnd(i + 40) * w
        const y = h * (0.42 + 0.25 * rnd(i + 60))
        g.beginPath()
        g.moveTo(x, y)
        g.lineTo(x + w * 0.04, y)
        g.stroke()
      }
    } else if (kind === 'smoke') {
      for (let i = 0; i < 6; i++) {
        const k = (t * 2 + rnd(i)) % 1
        circle((0.15 + 0.7 * rnd(i + 80)) * w + Math.sin(k * 4 + i) * w * 0.02, h * (0.45 - 0.4 * k), w * (0.012 + 0.03 * k), `rgba(120,120,130,${0.35 * (1 - k)})`)
      }
    } else if (kind === 'snow') {
      for (let i = 0; i < 24; i++) {
        const k = (t * 2 + rnd(i)) % 1
        circle(((rnd(i + 100) + Math.sin(k * 6 + i) * 0.02 + 1) % 1) * w, k * h, w * 0.0035, 'rgba(255,255,255,0.8)')
      }
    } else if (kind === 'spring') {
      // Florzinhas no chão balançando e pétalas rosa caindo.
      for (let i = 0; i < 14; i++) {
        const x = rnd(i + 300) * w
        const y = h * (0.72 + 0.26 * rnd(i + 320))
        const sway = Math.sin(t * 30 + i) * w * 0.002
        const c = ['#f9a8d4', '#fde047', '#ffffff', '#c4b5fd'][i % 4]
        for (let p = 0; p < 4; p++) circle(x + sway + Math.cos(p * Math.PI / 2) * w * 0.004, y + Math.sin(p * Math.PI / 2) * w * 0.004, w * 0.0035, c)
        circle(x + sway, y, w * 0.0025, '#f59e0b')
      }
      for (let i = 0; i < 12; i++) {
        const k = (t * 2.5 + rnd(i + 340)) % 1
        g.save()
        g.translate(((rnd(i + 360) + k * 0.25 + Math.sin((k + i) * 7) * 0.03) % 1) * w, k * h * 1.1 - h * 0.05)
        g.rotate(k * 10 + i)
        oval(0, 0, w * 0.009, w * 0.005, 'rgba(249,168,212,0.85)')
        g.restore()
      }
    } else if (kind === 'autumn') {
      // Tudo um pouco alaranjado e folhas laranja e vermelhas caindo.
      g.fillStyle = 'rgba(234,120,40,0.13)'
      g.fillRect(0, 0, w, h)
      for (let i = 0; i < 14; i++) {
        const k = (t * 2.2 + rnd(i + 400)) % 1
        g.save()
        g.translate(((rnd(i + 420) + k * 0.35 + Math.sin((k + i) * 6) * 0.04) % 1) * w, k * h * 1.1 - h * 0.05)
        g.rotate(k * 12 + i)
        oval(0, 0, w * 0.014, w * 0.007, ['rgba(234,88,12,0.9)', 'rgba(220,38,38,0.85)', 'rgba(245,158,11,0.9)'][i % 3])
        g.restore()
      }
    } else if (kind === 'winter') {
      // Tudo mais frio (azulado), geada no chão e neve fina caindo.
      g.fillStyle = 'rgba(200,225,255,0.16)'
      g.fillRect(0, 0, w, h)
      const frost = g.createLinearGradient(0, h * 0.7, 0, h)
      frost.addColorStop(0, 'rgba(255,255,255,0)')
      frost.addColorStop(1, 'rgba(255,255,255,0.35)')
      g.fillStyle = frost
      g.fillRect(0, h * 0.7, w, h * 0.3)
      for (let i = 0; i < 30; i++) {
        const k = (t * 1.6 + rnd(i + 500)) % 1
        circle(((rnd(i + 520) + Math.sin(k * 6 + i) * 0.02 + 1) % 1) * w, k * h, w * (0.0025 + 0.002 * rnd(i + 540)), 'rgba(255,255,255,0.85)')
      }
    } else if (kind === 'embers') {
      // Brasas subindo do chão, cada vez mais vermelhas e apagando.
      for (let i = 0; i < 14; i++) {
        const k = (t * 3 + rnd(i + 600)) % 1
        const x = (rnd(i + 620) + Math.sin(k * 5 + i) * 0.02) * w
        const y = h * (0.95 - 0.8 * k)
        circle(x, y, w * 0.01 * (1 - k * 0.5), `rgba(255,120,40,${(0.22 * (1 - k)).toFixed(3)})`)
        circle(x, y, w * 0.004 * (1 - k * 0.5), `rgba(255,${Math.round(200 - 140 * k)},60,${(0.9 * (1 - k)).toFixed(3)})`)
      }
    } else if (kind === 'sparks') {
      // Faíscas piscando e, de vez em quando, um raio com o clarão.
      g.lineWidth = Math.max(1, w * 0.003)
      for (let i = 0; i < 8; i++) {
        const a = Math.sin(t * 90 + i * 1.7)
        if (a < 0.6) continue
        const x = rnd(i + 700) * w, y = h * (0.3 + 0.5 * rnd(i + 720)), d = w * 0.012
        g.strokeStyle = `rgba(253,224,71,${((a - 0.6) / 0.4).toFixed(3)})`
        g.beginPath()
        g.moveTo(x - d, y - d)
        g.lineTo(x, y - d * 0.2)
        g.lineTo(x - d * 0.3, y + d * 0.2)
        g.lineTo(x + d, y + d)
        g.stroke()
      }
      if ((t * 6) % 1 < 0.04) {
        g.fillStyle = 'rgba(255,255,210,0.14)'
        g.fillRect(0, 0, w, h)
        const bx = rnd(Math.floor(t * 6) + 740) * w
        g.strokeStyle = 'rgba(255,255,220,0.9)'
        g.lineWidth = Math.max(2, w * 0.005)
        g.beginPath()
        g.moveTo(bx, 0)
        for (let s = 1; s <= 5; s++) g.lineTo(bx + (s % 2 ? 1 : -1) * w * 0.025, h * 0.12 * s)
        g.stroke()
      }
    } else if (kind === 'bubbles') {
      // Bolhas subindo e balançando.
      g.lineWidth = Math.max(1, w * 0.0015)
      for (let i = 0; i < 14; i++) {
        const k = (t * 2.5 + rnd(i + 800)) % 1
        g.strokeStyle = `rgba(255,255,255,${(0.6 * (1 - k * 0.5)).toFixed(3)})`
        g.beginPath()
        g.arc((rnd(i + 820) + Math.sin(k * 8 + i) * 0.015) * w, h * (1 - k), w * (0.004 + 0.004 * rnd(i + 840)), 0, Math.PI * 2)
        g.stroke()
      }
    } else if (kind === 'wisps') {
      // Chamas-fantasma roxas flutuando e sumindo.
      for (let i = 0; i < 6; i++) {
        const k = (t * 1.5 + rnd(i + 900)) % 1
        const a = Math.sin(k * Math.PI)
        const x = (rnd(i + 920) + Math.sin(k * 3 + i) * 0.05) * w, y = h * (0.8 - 0.5 * k)
        circle(x, y, w * 0.012, `rgba(167,139,250,${(0.35 * a).toFixed(3)})`)
        circle(x, y, w * 0.005, `rgba(237,233,254,${(0.8 * a).toFixed(3)})`)
      }
    } else if (kind === 'fireflies') {
      for (let i = 0; i < 10; i++) {
        const a = 0.5 + 0.5 * Math.sin(t * 40 + i * 2)
        const x = (rnd(i + 200) + Math.sin(t * 6 + i) * 0.04) * w
        const y = h * (0.45 + 0.4 * rnd(i + 220) + Math.cos(t * 5 + i) * 0.03)
        circle(x, y, w * 0.008, `rgba(255,240,120,${0.25 * a})`)
        circle(x, y, w * 0.003, `rgba(255,250,180,${0.9 * a})`)
      }
    }
  }
}

/** O cenário vivo do mapa num <canvas> por cima do fundo (nuvens, folhas, ondas, fumaça, neve, vagalumes). Igual ao app. */
export function MapAmbience({ scene, season = null }) {
  const ref = useRef(null)
  const kinds = ambienceKinds(scene, new Date().getHours(), season)
  const key = kinds.join('-')
  useEffect(() => {
    const c = ref.current
    const g = c?.getContext?.('2d')
    if (!g || typeof requestAnimationFrame !== 'function') return undefined
    let id = 0
    const list = key.split('-')
    const frame = (now) => {
      const dpr = window.devicePixelRatio || 1
      const w = c.clientWidth
      const h = c.clientHeight
      if (c.width !== Math.round(w * dpr)) c.width = Math.round(w * dpr)
      if (c.height !== Math.round(h * dpr)) c.height = Math.round(h * dpr)
      g.setTransform(dpr, 0, 0, dpr, 0, 0)
      g.clearRect(0, 0, w, h)
      paintAmbience(g, list, (now / 24000) % 1, w, h)
      id = requestAnimationFrame(frame)
    }
    id = requestAnimationFrame(frame)
    return () => cancelAnimationFrame(id)
  }, [key])
  if (!kinds.length) return null
  return <canvas ref={ref} aria-hidden="true" className="pointer-events-none absolute inset-0 h-full w-full" data-testid="map-ambience" data-kinds={key} />
}

/** Quem está pelas cidades (treinadores comuns). Igual ao app (TownWalkers). */
const WALKERS = ['lass', 'gentleman', 'youngster', 'hiker', 'beauty', 'lady']
// Onde cada um fica em cada cidade (x de 0 a 1 e o pé, fração da altura, lá no fundo): no chão firme,
// fora da água, da lagoa, da rua e dos trilhos. Quem está à esquerda olha para o meio. Igual ao app (spotsOf).
const WALK_SPOTS_OF = {
  'town-village': [[0.18, 0.48], [0.44, 0.47], [0.62, 0.49], [0.86, 0.48]],
  'town-port': [[0.28, 0.5], [0.52, 0.49], [0.74, 0.5]],
  'town-metro': [[0.12, 0.47], [0.27, 0.46], [0.72, 0.46], [0.88, 0.47]],
  'town-snow': [[0.2, 0.47], [0.44, 0.46], [0.58, 0.47], [0.79, 0.47]],
  'town-mountain': [[0.14, 0.47], [0.36, 0.47], [0.62, 0.47], [0.86, 0.48]],
  'town-island': [[0.2, 0.48], [0.4, 0.47], [0.6, 0.47], [0.82, 0.48]],
  'town-old': [[0.3, 0.47], [0.44, 0.46], [0.7, 0.47]],
  'town-forest': [[0.25, 0.48], [0.5, 0.46], [0.75, 0.48]],
  'town-flower': [[0.2, 0.46], [0.42, 0.46], [0.58, 0.46], [0.8, 0.46]],
  'town-desert': [[0.14, 0.47], [0.3, 0.48], [0.7, 0.48], [0.86, 0.47]],
  'town-industrial': [[0.12, 0.47], [0.3, 0.46], [0.68, 0.46], [0.88, 0.47]],
  'town-water': [],
  'town-volcano': [[0.18, 0.48], [0.82, 0.48]],
  'town-league': [[0.25, 0.5], [0.36, 0.47], [0.64, 0.47], [0.75, 0.5]],
}
const WALK_SPOTS = [[0.2, 0.47], [0.4, 0.47], [0.6, 0.47], [0.8, 0.47]]
/** O tamanho de cada um (fração da altura): pequenos, longe. */
export const WALKER_SIZE = 0.09
/** Os NPCs parados na cidade, lá no fundo (só nas cidades): quem é, onde fica e para onde olha. Igual ao app. */
export function townWalkers(scene) {
  if (!String(scene ?? '').startsWith('town-')) return []
  const seed = [...scene].reduce((a, c) => a + c.charCodeAt(0), 0)
  return (WALK_SPOTS_OF[scene] ?? WALK_SPOTS).map(([x, foot], i) => ({ id: WALKERS[(seed + i * 5) % WALKERS.length], x, foot, left: x < 0.5 }))
}
/** Os NPCs parados pela cidade, lá no fundo, como nos jogos. Igual ao app (TownWalkers). */
export function TownWalkers({ scene }) {
  const list = townWalkers(scene)
  if (!list.length) return null
  return (
    <div aria-hidden="true" className="pointer-events-none absolute inset-0 overflow-hidden" data-testid="town-walkers">
      {list.map((w, i) => (
        <span key={i} className="town-walker" style={{ left: `${(w.x - WALKER_SIZE / 2) * 100}%`, top: `${(w.foot - WALKER_SIZE) * 100}%`, height: `${WALKER_SIZE * 100}%` }}>
          <span className="town-walker-sprite pixelated" style={{ backgroundImage: `url(${spriteUrl(`trainers/${w.id}.png`)})`, scale: w.left ? '-1 1' : undefined }} />
        </span>
      ))}
    </div>
  )
}

/** A passagem de um andar para o outro: uma faixa escura atravessa a tela. Igual ao app (FloorWipe). */
export const FloorWipe = () => <div aria-hidden="true" className="floor-wipe pointer-events-none absolute inset-0 z-40" data-testid="floor-wipe" />
