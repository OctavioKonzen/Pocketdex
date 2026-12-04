// Battle Factory, um roguelike: na primeira vez você escolhe um inicial
// grátis (de qualquer geração); os outros se compram com moedas. Ele começa no
// nível 5 e vai subindo andares (sem fim), seguindo a história de uma região
// (tool/factory_stories.py) pelo mapa: de cidade em cidade (cada chefe fica
// numa cidade), cada andar é um ponto da rota, escolhido entre 2 ou 3 caminhos
// (routeOptions): Pokémon selvagem do bioma da rota (captura na batalha,
// jogando a bola antes de ele desmaiar; cada bola tem a sua chance), treinador,
// treinador forte (mais Pokémon, sempre deixa um item), Poké Mart, Centro
// Pokémon (raro: cura o time) ou um evento;
// a cada 10 andares vem um chefe da história (os líderes de ginásio com o rival
// e os vilões no meio, a Elite dos Quatro e o Campeão de um jogo sorteado; os times
// deles crescem conforme a corrida sobe); nos andares 5, 15, 25... pode vir um
// chefe sem treinador (uma Mega, um Gigantamax ou um lendário: lendários só
// aparecem assim). Acabou a história, começa a de outra região.
// O time NÃO é curado entre os andares: o HP e quem desmaiou continuam (Bolsa,
// loja, Centro Pokémon e, com 5% de chance, a Enfermeira Joy). Cada Pokémon
// derrotado dá XP e EVs (só para quem está de pé) e dinheiro para a loja, que
// aparece ao chegar na cidade (logo antes do chefe) e nos Poké Marts: além
// dos itens, TMs, Move Tutor, Move Reminder, pedras de evolução, Dynamax Band
// e Tera Orb. Chefes deixam Cristais Z e as Megas deixam a Mega Pedra.
// Depois de cada chefe, uma carta de bônus. Sem limite de nível, IVs, EVs ou
// itens: um item é o segurado (efeito de verdade) e os outros dão uma versão
// bem mais fraca do bônus (porcentagem no atributo certo).
// Shiny: 1 em 4096 (nos selvagens e ao comprar um Pokémon), +10% nos
// atributos; capturar um inicial shiny libera o shiny dele, que também se
// compra com moedas, bem caro.
// Perdeu: a corrida acaba e a pontuação vira moedas, que compram Pokémon para
// começar as próximas corridas (os mais fortes custam mais).
//
// A dificuldade (andar f; simulação em tool/factory_balance.mjs):
//   nível dos adversários  2 + 0,8·(f−1) (+0 a 1), sem teto
//   EVs dos adversários    3·f por atributo; IVs 31 a partir do andar 62 e
//                          +1 a cada 10 andares depois do 100 (sem limite)
//   depois do andar 30     +3% em todos os atributos a cada 10 andares (as
//                          cartas dão ~1,5%: lá em cima a corrida sempre acaba)
//   XP                     quem está abaixo do nível do adversário ganha bem
//                          mais e quem está acima bem menos (expFor), então o
//                          time acompanha os andares sem disparar
//   dinheiro e preços      os dois crescem com o andar (priceScale); mais
//                          dinheiro nos 10 primeiros andares (earlyMoney)
// Dados: assets/database/factory.json (tool/build_factory_data.py). Igual ao
// app (lib/services/factory_run.dart).

export const STATS = ['hp', 'atk', 'def', 'spa', 'spd', 'spe']
export const NATURE_LIST = ['Hardy', 'Lonely', 'Brave', 'Adamant', 'Naughty', 'Bold', 'Docile', 'Relaxed', 'Impish', 'Lax', 'Timid', 'Hasty', 'Serious',
  'Jolly', 'Naive', 'Modest', 'Mild', 'Quiet', 'Bashful', 'Rash', 'Calm', 'Gentle', 'Sassy', 'Careful', 'Quirky']
export const MAX_TEAM = 6
export const START_LEVEL = 5
export const START_BALLS = 5
/** As Poké Balls (a chance de cada uma está no motor de batalha: BALLS em tool/battle-engine/engine.mjs). */
export const BALL_IDS = ['poke-ball', 'great-ball', 'ultra-ball', 'quick-ball', 'net-ball', 'dusk-ball', 'timer-ball', 'beast-ball', 'master-ball']
/** A Bolsa do começo da corrida (os itens gastos na batalha não voltam). */
export const START_BAG = { 'poke-ball': START_BALLS, potion: 4, 'super-potion': 1, 'hyper-potion': 0, 'max-potion': 0, revive: 1 }
/** Quanto cada item da Bolsa cura (parte do HP máximo; igual na batalha: healPct do motor). */
export const HEAL_SHARE = { potion: 0.25, 'super-potion': 0.5, 'hyper-potion': 0.75, 'max-potion': 1 }
export const JOY_CHANCE = 0.05
/** Venceu a Elite dos Quatro e o Campeão sem nenhum desmaio: o prêmio. */
export const LEAGUE_FLAWLESS = 'master-ball'
/** Shiny: 1 em 4096 (como nos jogos); o seu shiny tem +25% em todos os atributos (o adversário, +10%). Igual ao app. */
export const SHINY_CHANCE = 1 / 4096
export const SHINY_BOOST = 0.25
/** O adversário shiny: +10%. */
export const FOE_SHINY_BOOST = 0.1
/**
 * Pokémon Alfa (como em Legends: Arceus): de vez em quando, a partir do andar ALPHA_FLOOR, um selvagem sozinho vem
 * maior, com olhos vermelhos, ALPHA_LEVELS níveis acima e ALPHA_BOOST a mais em tudo. Capturado, fica Alfa (maior,
 * com o bônus e IVs altos). Igual ao app.
 */
export const ALPHA_FLOOR = 10
export const ALPHA_CHANCE = 0.05
export const ALPHA_LEVELS = 5
export const ALPHA_BOOST = 0.1
export const ALPHA_IVS = 20
/**
 * Batalha de Rotação (como no Black & White): em Unova, a partir do andar ROTATION_FLOOR, alguns treinadores (com 3 ou
 * mais Pokémon) lutam em Rotação: 3 na roda, girar não gasta o turno. Igual ao app.
 */
export const ROTATION_FLOOR = 8
/**
 * Os reides (como em Sword/Shield e Scarlet/Violet): em Galar, uma toca de Reide Dynamax (o chefe Gigantamax); em
 * Paldea, um cristal de Reide Tera (o chefe Terastalizado). Um caminho a mais na rota (uma vez por rota), com 3
 * aliados que atacam junto e um escudo de energia no chefe. Vencendo, ele é seu (sem jogar bola) e o Reide Tera dá Tera
 * Shards do tipo dele (TERA_SHARD_COST trocam o Tera Type de um Pokémon). Igual ao app.
 */
export const RAID_REGIONS = { Galar: 'max', Armor: 'max', Crown: 'max', Paldea: 'tera', Kitakami: 'tera', Blueberry: 'tera' }
export const RAID_FLOOR = 6
export const RAID_CHANCE = 0.35
export const RAID_HP = 1.5
export const RAID_ALLIES = 3
export const TERA_SHARD_COST = 3
/** Os 3 aliados do reide (os amigos de cada jogo). */
export const RAID_ALLY_NAMES = { max: ['Hop', 'Leon', 'Sonia'], tera: ['Nemona', 'Arven', 'Penny'] }
/** As estrelas do reide (1 a 5): mais fundo na corrida, mais forte. */
export const raidStars = (run) => Math.max(1, Math.min(5, 1 + Math.floor(run.floor / 12)))
export const ROTATION_CHANCE = 0.25
export const ROTATION_REGIONS = ['Unova']
export const BOSS_EVERY = 10
/** Nos andares 5, 15, 25...: chance de um chefe sem treinador (Mega, Gigantamax ou lendário). */
export const WILD_BOSS_CHANCE = 0.4
/** O chefe sem treinador sorteado (sem um tipo pedido): a chance de cada um; o lendário é o mais raro. */
export const WILD_BOSS_ODDS = { mega: 0.5, gmax: 0.35, legend: 0.15 }

const zero = () => Object.fromEntries(STATS.map((s) => [s, 0]))
const addStats = (a, b) => Object.fromEntries(STATS.map((s) => [s, (a?.[s] ?? 0) + (b?.[s] ?? 0)]))
const round3 = (n) => Math.round(n * 1000) / 1000
// Potências com multiplicação e raiz (dão o mesmo resultado no app, em Dart).
const pow15 = (x) => x * Math.sqrt(x)
const pow8 = (x) => { const x2 = x * x, x4 = x2 * x2; return x4 * x4 }

/** XP total para chegar ao nível (crescimento médio, n³). */
export const expAt = (level) => level ** 3

/** Sorteio com estado salvo na corrida (mulberry32): a mesma corrida dá os mesmos andares no site e no app. */
export function nextRandom(state) {
  const t = (state + 0x6d2b79f5) >>> 0
  let r = Math.imul(t ^ (t >>> 15), t | 1)
  r ^= r + Math.imul(r ^ (r >>> 7), r | 61)
  return [((r ^ (r >>> 14)) >>> 0) / 4294967296, t]
}
/** Um sorteador que avança run.seed. */
function dice(run) {
  return () => {
    const [value, seed] = nextRandom(run.seed)
    run.seed = seed
    return value
  }
}
const pickOne = (list, rand) => list[Math.floor(rand() * list.length)]
/** Um da lista, com a chance de cada um proporcional ao peso. */
function pickWeighted(list, weights, rand) {
  let roll = rand() * weights.reduce((a, b) => a + b, 0)
  for (let i = 0; i < list.length; i++) {
    roll -= weights[i]
    if (roll < 0) return list[i]
  }
  return list[list.length - 1]
}

// ------------------------------------------------------------ dificuldade

/** Nível base dos adversários no andar (sem teto): o Campeão do primeiro jogo (andar ~185) fica perto do nível 100. */
export const FOE_LEVEL_SLOPE = 0.53
export const foeLevelAt = (floor) => 2 + Math.floor((floor - 1) * FOE_LEVEL_SLOPE)
/** EVs (por atributo) dos adversários no andar: até 252, como nos jogos (o que passa disso vem do jogo da corrida, GAME_TIER). */
export const foeEvsAt = (floor) => Math.min(252, 3 * floor)
/** IVs dos adversários no andar: até 31 (o que passa disso vem do jogo da corrida, GAME_TIER). */
export const foeIvsAt = (floor) => Math.min(31, Math.floor(floor / 2))
/**
 * A dificuldade sobe a cada jogo da corrida: o primeiro (com o pós-jogo) é só
 * o nível do andar; ao começar o jogo seguinte, os adversários ganham, por
 * jogo já vencido, IVs e EVs acima do limite e uma porcentagem em todos os
 * atributos. Sem teto: as cartas de atributo também crescem (cardPower). Igual ao app.
 */
export const GAME_TIER = { iv: 4, ev: 64, boost: 0.08 }
/** Quantos jogos a corrida já terminou (o degrau da dificuldade). */
export const tierOf = (run) => run?.games ?? 0
/** O bônus de todos os atributos dos adversários no degrau. */
export const foeBoostAt = (tier) => Math.round(tier * GAME_TIER.boost * 1000) / 1000
/**
 * O rival evolui junto (como nos jogos): a cada vez que você o vence, o time
 * dele volta RIVAL_GROWTH nível mais forte (até RIVAL_GROWTH_MAX). Igual ao app.
 */
export const RIVAL_GROWTH = 1
export const RIVAL_GROWTH_MAX = 6
/**
 * O rival lembra de você: os selvagens que você venceu sem capturar (os últimos MISSED_MAX) ele pegou e treinou. O
 * primeiro do time dele vira um deles (do mesmo nível), quando ele tem mais de um. Igual ao app.
 */
export const MISSED_MAX = 6
export function rivalPayback(encounter, run, data) {
  const missed = (run?.missed ?? []).filter((id) => data.species[id])
  if (!missed.length || encounter?.boss?.kind !== 'rival' || encounter.boss.guest || (encounter.foes?.length ?? 0) < 2) return encounter
  const id = missed[(run.rivalWins ?? 0) % missed.length]
  const [first, ...rest] = encounter.foes
  return { ...encounter, payback: id, foes: [{ ...first, id: devolve(data, id, first.level), item: null }, ...rest] }
}
export function rivalGrowth(encounter, run) {
  const wins = Math.min(RIVAL_GROWTH_MAX, (run?.rivalWins ?? 0) * RIVAL_GROWTH)
  if (!wins || encounter?.boss?.kind !== 'rival' || encounter.boss.guest) return encounter
  return { ...encounter, foes: encounter.foes.map((f) => ({ ...f, level: f.level + wins })) }
}
/**
 * Os desvios (cavernas, mar, bases, os lugares da cidade e os raros) também
 * sobem a dificuldade: cada um vencido deixa todos os adversários dali em
 * diante DETOUR_LEVEL níveis acima, além do que o andar já sobe (no desvio, o
 * time ganha XP, itens e capturas a mais; sem isso, quem pega todos fica
 * muito à frente). Igual ao app.
 */
export const DETOUR_LEVEL = 2
export const detourLift = (run) => DETOUR_LEVEL * (run?.dungeons ?? 0)
export function detourFoes(encounter, run) {
  const lift = detourLift(run)
  if (!lift || !encounter?.foes) return encounter
  return { ...encounter, foes: encounter.foes.map((f) => ({ ...f, level: f.level + lift })) }
}
/** Os adversários do encontro com o degrau do jogo da corrida. */
export function tierFoes(encounter, run) {
  const tier = tierOf(run)
  if (!tier || !encounter?.foes) return encounter
  const boost = foeBoostAt(tier)
  return { ...encounter, foes: encounter.foes.map((f) => ({ ...f, iv: (f.iv ?? 0) + tier * GAME_TIER.iv, ev: (f.ev ?? 0) + tier * GAME_TIER.ev, boost: Math.round(((f.boost ?? 0) + boost) * 1000) / 1000 })) }
}
/** Depois do andar WIN_HEAL_FLOOR (os treinadores já vêm com o time quase todo), cada vitória cura WIN_HEAL% do HP de quem está de pé. */
export const WIN_HEAL_FLOOR = 60
export const WIN_HEAL = 25
/**
 * Preço da loja no andar: cresce junto com o dinheiro que os adversários dão
 * (o nível sobe e os treinadores ganham 1 Pokémon a cada 12 andares, até 6):
 * cada visita à loja compra mais ou menos a mesma coisa do começo ao fim.
 */
export const priceScale = (floor) => (1 + (floor - 1) / 20) * (1 + 0.4 * Math.min(5, Math.floor(floor / 12)))
/** Nos 10 primeiros andares, mais dinheiro (até o dobro no 1º) para preparar o time para o primeiro chefe. */
export const earlyMoney = (floor) => 1 + Math.max(0, 11 - floor) / 10

// ------------------------------------------------------------ itens e cartas

/** Itens de segurar: o principal tem o efeito de verdade; cada um a mais dá esta porcentagem (bem mais fraca). */
export const HELD_BOOST = {
  'choice-band': { atk: 0.05 }, 'choice-specs': { spa: 0.05 }, 'choice-scarf': { spe: 0.05 },
  'life-orb': { atk: 0.03, spa: 0.03 }, 'expert-belt': { atk: 0.02, spa: 0.02 }, 'muscle-band': { atk: 0.02 }, 'wise-glasses': { spa: 0.02 },
  leftovers: { hp: 0.04 }, 'sitrus-berry': { hp: 0.03 }, 'assault-vest': { spd: 0.05 }, 'rocky-helmet': { def: 0.04 },
  eviolite: { def: 0.04, spd: 0.04 }, 'focus-sash': { hp: 0.02, def: 0.01, spd: 0.01 }, 'quick-claw': { spe: 0.03 },
  'shell-bell': { hp: 0.02 }, 'black-sludge': { hp: 0.03 }, 'weakness-policy': { atk: 0.02, spa: 0.02 }, 'lum-berry': { hp: 0.02 },
  'scope-lens': { atk: 0.02, spa: 0.02 }, 'bright-powder': { spe: 0.02 }, 'air-balloon': { spe: 0.02 }, 'heavy-duty-boots': { def: 0.01, spd: 0.01 },
  'kings-rock': { atk: 0.02 },
  // Lucky Egg: sem atributo; quem segura ganha mais XP (LUCKY_EGG).
  'lucky-egg': {},
}
/** Os itens que os chefes e o treinador forte seguram (efeito de verdade na batalha). */
export const FOE_ITEMS = ['leftovers', 'sitrus-berry', 'life-orb', 'choice-band', 'choice-specs', 'choice-scarf', 'focus-sash', 'assault-vest', 'rocky-helmet', 'expert-belt', 'lum-berry', 'weakness-policy', 'scope-lens', 'air-balloon']
/** Lucky Egg: XP a mais para quem segura (como extra, menos). */
export const LUCKY_EGG = { held: 1.5, extra: 1.2 }
const eggOf = (m) => (m.item === 'lucky-egg' ? LUCKY_EGG.held : (m.extras ?? []).includes('lucky-egg') ? LUCKY_EGG.extra : 1)
/** Vitaminas: EVs sem limite. Bottle Cap: IVs sem limite (em todos). */
export const VITAMINS = { 'hp-up': 'hp', protein: 'atk', iron: 'def', calcium: 'spa', zinc: 'spd', carbos: 'spe' }
export const VITAMIN_EVS = 24
export const BOTTLE_CAP_IVS = 3
/** Mints (como no Sword/Shield): trocam a Nature (o efeito nos atributos). '<nature>-mint' → Nature. Igual ao app. */
export const MINTS = Object.fromEntries(['Lonely', 'Adamant', 'Naughty', 'Brave', 'Bold', 'Impish', 'Lax', 'Relaxed', 'Modest', 'Mild', 'Rash', 'Quiet', 'Calm', 'Gentle', 'Careful', 'Sassy', 'Timid', 'Hasty', 'Jolly', 'Naive', 'Serious'].map((n) => [`${n.toLowerCase()}-mint`, n]))
export const MINT_PRICE = 300
/** Chance de uma Mint na loja (uma só, sorteada). */
export const MINT_CHANCE = 0.4
/**
 * Ability Capsule: troca para a outra habilidade normal (se a espécie tiver duas). Ability Patch: liga ou desliga a
 * habilidade oculta. Igual ao app.
 */
export const ABILITY_CAPSULE = 'ability-capsule'
export const ABILITY_PATCH = 'ability-patch'
/** Preço no 1º andar (priceScale aumenta com o andar). */
export const SHOP = {
  'poke-ball': 50, 'great-ball': 120, 'ultra-ball': 250, 'quick-ball': 200, 'net-ball': 150, 'dusk-ball': 150, 'timer-ball': 150,
  // Rara na loja (3%): sempre captura.
  'master-ball': 5000,
  potion: 40, 'super-potion': 90, 'hyper-potion': 160, 'max-potion': 300, revive: 180,
  'rare-candy': 120,
  ...Object.fromEntries(Object.keys(VITAMINS).map((k) => [k, 90])),
  'bottle-cap': 200,
  [ABILITY_CAPSULE]: 600, [ABILITY_PATCH]: 1500,
  ...Object.fromEntries(Object.keys(HELD_BOOST).map((k) => [k, 250])),
  // Serviços e chaves das mecânicas.
  'move-tutor': 300, 'move-reminder': 150, 'dynamax-band': 2500, 'tera-orb': 2500,
  'escape-rope': 450,
  // Os itens X (vão para a Bolsa; usados na batalha em quem está em campo).
  'x-attack': 150, 'x-defense': 150, 'x-sp-atk': 150, 'x-sp-def': 150, 'x-speed': 150, 'x-accuracy': 120, 'dire-hit': 120, 'guard-spec': 120,
  // Exp. Share: o time todo ganha XP (quem não lutou, a metade).
  'exp-share': 800,
  // Mapa (Town Map): mostra o mapa da rota e deixa escolher o caminho nas bifurcações (sem ele, vai às cegas).
  'town-map': 200,
  // Repelente: os caminhos de selvagens somem por REPEL_FLOORS andares (sempre à venda).
  repel: 60,
}
/** Preço base de um TM ("tm:<golpe>") e de uma pedra de evolução ("evo:<item>"). */
export const TM_PRICE = 220
export const EVO_PRICE = 400
/** Fichas de serviço (gastas ao ensinar um golpe). */
export const TOKENS = ['move-tutor', 'move-reminder']
/** Itens que vão para a Bolsa (não precisam de um Pokémon). */
/** Escape Rope: se perder uma batalha, o time foge com pouco HP (ESCAPE_HP) em vez de a corrida acabar. */
export const ESCAPE_HP = 0.1
/** Os itens X da Bolsa (igual ao app). */
export const X_BAG = ['x-attack', 'x-defense', 'x-sp-atk', 'x-sp-def', 'x-speed', 'x-accuracy', 'dire-hit', 'guard-spec']
export const BAG_ITEMS = [...BALL_IDS, ...Object.keys(START_BAG).filter((k) => !BALL_IDS.includes(k)), 'escape-rope', ...X_BAG]

/** Cartas de bônus (depois de cada chefe, escolhe 1 de 3). */
export const CARDS = {
  atk: { label: '+6% de Ataque e Ataque Especial para o time todo', team: { atk: 0.06, spa: 0.06 } },
  def: { label: '+6% de Defesa e Defesa Especial para o time todo', team: { def: 0.06, spd: 0.06 } },
  hp: { label: '+8% de HP para o time todo', team: { hp: 0.08 } },
  spe: { label: '+6% de Velocidade para o time todo', team: { spe: 0.06 } },
  level: { label: '+3 níveis para o time todo', levels: 3 },
  money: { label: '+50% de dinheiro por Pokémon derrotado', mult: ['money', 0.5] },
  exp: { label: '+50% de XP por Pokémon derrotado', mult: ['exp', 0.5] },
  sale: { label: 'Loja 20% mais barata', mult: ['shop', -0.2] },
  balls: { label: '+5 Poké Balls', balls: 5 },
  heal: { label: 'Cura o time todo e +1 Max Potion', heal: true },
}

/**
 * Relíquias (itens raros de chefe): às vezes uma delas aparece no lugar de uma
 * carta. Mudam a regra da corrida: um bônus forte com um preço. Igual ao app.
 */
export const RELICS = {
  'relic-ember': { icon: '🔥', label: 'Brasa Antiga: +15% de Ataque e Ataque Especial, mas −10% de Defesa e Defesa Especial', team: { atk: 0.15, spa: 0.15, def: -0.1, spd: -0.1 } },
  'relic-shell': { icon: '🐚', label: 'Casco Antigo: +15% de Defesa e Defesa Especial, mas −10% de Velocidade', team: { def: 0.15, spd: 0.15, spe: -0.1 } },
  'relic-wing': { icon: '🪶', label: 'Pena Antiga: +15% de Velocidade, mas −8% de HP', team: { spe: 0.15, hp: -0.08 } },
  'relic-coin': { icon: '🪙', label: 'Moeda Antiga: o dobro de dinheiro, mas a loja fica 25% mais cara', mults: [['money', 1], ['shop', 0.25]] },
  'relic-scroll': { icon: '📜', label: 'Pergaminho Antigo: +60% de XP, mas −30% de dinheiro', mults: [['exp', 0.6], ['money', -0.3]] },
  'relic-spring': { icon: '⛲', label: 'Fonte Antiga: cura 15% do HP depois de cada vitória, mas −8% de Ataque e Ataque Especial', winHeal: 15, team: { atk: -0.08, spa: -0.08 } },
  'relic-net': { icon: '🕸️', label: 'Rede Antiga: +40% na captura, mas −20% de dinheiro', catchBonus: 40, mults: [['money', -0.2]] },
}
/** Chance de uma relíquia aparecer entre as cartas depois de um chefe. */
export const RELIC_CHANCE = 0.35
/** O texto de uma carta ou relíquia. */
export const cardLabel = (id) => (CARDS[id] ?? RELICS[id])?.label ?? id
/**
 * Força das cartas de atributo no andar: crescem com a profundidade (+1% do valor
 * por andar depois do 30). Os adversários sobem para sempre, e as cartas também:
 * quem escolhe bem acompanha sem fim; quem escolhe mal fica para trás. Igual ao app.
 */
export const cardPower = (floor) => Math.round((1 + Math.max(0, (floor ?? 1) - 30) / 100) * 1000) / 1000
/** O texto (já traduzido) da carta com os números de atributo do andar. */
export const cardText = (text, id, floor) => (CARDS[id]?.team ? text.replace(/\+(\d+)(\s?)%/, (_, n, sp) => `+${Math.round(Number(n) * cardPower(floor))}${sp}%`) : text)

// ------------------------------------------------------------ meta (entre corridas)

export const emptyFactory = () => ({ best: 0, coins: 0, owned: [], shinies: [], upgrades: {}, run: null })
/** Na primeira vez escolhe um inicial grátis; depois só os que tem (os outros se compram). */
export const freePick = (factory) => !(factory.owned?.length)
export function factoryOf(league) {
  const out = { ...emptyFactory(), ...(league?.factory ?? {}) }
  // Corridas antigas: as Poké Balls ficavam fora da Bolsa (run.balls).
  if (out.run && out.run.balls != null) {
    const { balls, ...run } = out.run
    out.run = { ...run, bag: { ...run.bag, 'poke-ball': (run.bag?.['poke-ball'] ?? 0) + balls } }
  }
  return out
}

/** Preço de um Pokémon (em moedas) pela força: total de atributos. */
export const pokemonPrice = (bst) => Math.max(20, Math.round(pow15(Math.max(0, bst - 250)) / 10 / 5) * 5)

/** Com quem dá para começar: na primeira vez, qualquer inicial (grátis); depois, os que você tem. */
/**
 * Lendários e míticos (raridade 1 e 2): não são iniciais nem estão à venda. A
 * exceção: o que você capturou shiny numa corrida (factory.legends) vira
 * inicial (já shiny).
 */
export const isLegendary = (data, id) => [1, 2].includes(data.species[id]?.[2])
const earnedLegend = (factory, id) => (factory.legends ?? []).includes(id)
export const startersOf = (factory, data) => (freePick(factory) ? [...data.starters] : factory.owned.filter((id) => !isLegendary(data, id) || earnedLegend(factory, id)))

/** Escolhe o inicial grátis (só na primeira vez). */
export function claimStarter(factory, data, id) {
  if (!freePick(factory) || !data.starters.includes(id)) return factory
  return { ...factory, owned: [id] }
}

/** A primeira forma da linha evolutiva (Charizard → Charmander, Pikachu → Pichu). */
export function baseForm(data, id) {
  let out = id
  for (let guard = 0; guard < 4; guard++) {
    const pre = preEvolutions(data).get(out)
    if (!pre) break
    out = pre[0]
  }
  return out
}

/** Só a primeira forma está à venda: a evolução vem jogando. */
export const forSale = (data, id) => Boolean(data.species[id]) && baseForm(data, id) === id && !isLegendary(data, id)

/**
 * Contas antigas (que compraram uma forma evoluída): ficam com a primeira
 * forma dela, sem repetir (o shiny também). Quem comprou um lendário ou
 * mítico (não são iniciais) recebe as moedas de volta. Devolve a mesma
 * Factory se não mudou nada.
 */
export function normalizeOwned(factory, data) {
  // Os nós da trilha que saíram da árvore (eram 8 por melhoria, agora 2): as moedas voltam (o preço de quando foram comprados).
  const gone = Object.keys(factory.upgrades ?? {}).filter((k) => !UPGRADES[k])
  const back = gone.reduce((n, k) => n + (factory.upgrades[k] > 0 && UPGRADES[minorOf(k)] ? legacyMinorPrice(UPGRADES[minorOf(k)].base, Number(k.split('~')[1])) : 0), 0)
  if (gone.length) factory = { ...factory, upgrades: Object.fromEntries(Object.entries(factory.upgrades).filter(([k]) => UPGRADES[k])), coins: (factory.coins ?? 0) + back, refunded: back }
  // Quem já jogava antes dos itens da árvore: começa com 1 de cada a cada 10 andares do recorde.
  if (!(factory.pieces && typeof factory.pieces === 'object') && (factory.best ?? 0) >= 10) factory = { ...factory, pieces: Object.fromEntries(PIECE_ITEMS.map((item) => [item, Math.floor(factory.best / 10)])) }
  // A dupla de treinadores salva com mais de 6 (os dois times inteiros): a batalha não começava. Fica com 3 de cada.
  const pairFoes = factory.run?.encounter?.pair ? factory.run.encounter.foes ?? [] : []
  if (pairFoes.length > 2 * PAIR_TEAM) factory = { ...factory, run: { ...factory.run, encounter: { ...factory.run.encounter, foes: [...pairFoes.slice(0, PAIR_TEAM), ...pairFoes.slice(-PAIR_TEAM)] } } }
  // Os lendários e míticos comprados saem (não são iniciais): as moedas voltam inteiras. Fica o capturado shiny (legends).
  const fix = (list) => [...new Set((list ?? []).map((id) => baseForm(data, id)))].filter((id) => !isLegendary(data, id) || earnedLegend(factory, id))
  const owned = fix(factory.owned)
  const shinies = fix(factory.shinies)
  const same = (a, b) => a.length === (b ?? []).length && a.every((x, i) => x === b[i])
  if (same(owned, factory.owned) && same(shinies, factory.shinies)) return factory
  // Devolve as moedas: a diferença para a primeira forma (ou tudo, se a primeira forma já era dele).
  const price = (id) => pokemonPrice(data.species[id]?.[1] ?? 0)
  let refund = 0
  const kept = []
  for (const id of factory.owned ?? []) {
    const base = baseForm(data, id)
    if (isLegendary(data, base) && !earnedLegend(factory, base)) { refund += price(id); continue }
    if (id === base) { kept.push(id); continue }
    refund += kept.includes(base) || (factory.owned ?? []).includes(base) ? price(id) : price(id) - price(base)
    kept.push(base)
  }
  return { ...factory, owned, shinies, coins: (factory.coins ?? 0) + Math.max(0, refund), refunded: Math.max(0, refund) + back }
}

/** Compra um Pokémon com as moedas (null se não dá). O shiny não se compra: só capturando na corrida (unlockShiny). */
export function buyPokemon(factory, data, id) {
  const info = data.species[id]
  if (!info || !forSale(data, id) || factory.owned.includes(id) || freePick(factory)) return null
  const price = pokemonPrice(info[1])
  if (factory.coins < price) return null
  return { ...factory, coins: factory.coins - price, owned: [...factory.owned, id] }
}

/**
 * Capturou um shiny na corrida: ele vira inicial, shiny (a primeira forma da
 * linha; dá para começar com ele normal ou shiny). O único jeito de ter um
 * shiny. Lendário ou mítico também (fica em factory.legends). Igual ao app.
 */
export function unlockShiny(factory, data, mon) {
  if (!mon?.shiny) return factory
  const base = baseForm(data, mon.id)
  const shinies = factory.shinies ?? [], owned = factory.owned ?? []
  const legend = isLegendary(data, base)
  if (shinies.includes(base) && owned.includes(base) && (!legend || earnedLegend(factory, base))) return factory
  return {
    ...factory,
    owned: owned.includes(base) ? owned : [...owned, base],
    shinies: shinies.includes(base) ? shinies : [...shinies, base],
    ...(legend && !earnedLegend(factory, base) ? { legends: [...(factory.legends ?? []), base] } : {}),
  }
}

/**
 * Melhorias permanentes (compradas com moedas antes da corrida, valem em todas
 * as próximas). Cada nível custa mais (upgradePrice): dá para ficar mais forte
 * aos poucos, sem deixar o começo fácil.
 */
export const UPGRADES = {
  level: { label: 'Treino: o inicial começa {0} nível acima', per: 1, max: 5, base: 150 },
  ivs: { label: 'Genética: IVs mínimos do inicial +{0}', per: 3, max: 5, base: 120 },
  balls: { label: 'Começa com +{0} Poké Ball', per: 1, max: 5, base: 60 },
  potions: { label: 'Começa com +{0} Potion', per: 1, max: 5, base: 60 },
  revive: { label: 'Começa com +{0} Revive', per: 1, max: 3, base: 200 },
  money: { label: 'Começa com +{0} de dinheiro', per: 100, max: 5, base: 100 },
  shop: { label: 'Loja {0}% mais barata', per: 4, max: 5, base: 250 },
  exp: { label: '+{0}% de XP', per: 5, max: 5, base: 250 },
  // As que mudam o jeito de jogar.
  expShare: { label: 'Começa com o Exp. Share', per: 1, max: 1, base: 1200 },
  reroll: { label: '{0}× por corrida: sortear o caminho de novo', per: 1, max: 2, base: 700 },
  cards: { label: 'Uma carta a mais para escolher depois de cada chefe', per: 1, max: 1, base: 2000 },
  shiny: { label: 'Shiny {0}× mais comum', per: 2, max: 5, base: 900, offset: 1 },
  greatBalls: { label: 'Começa com +{0} Great Ball', per: 1, max: 3, base: 250 },
  rope: { label: 'Começa com +{0} Escape Rope', per: 1, max: 2, base: 500 },
  coins: { label: '+{0}% de moedas no fim da corrida', per: 10, max: 5, base: 400 },
  map: { label: 'Começa com o Mapa da Cidade', per: 1, max: 1, base: 900 },
  dmax: { label: 'Começa com a Dynamax Band', per: 1, max: 1, base: 2500 },
  tera: { label: 'Começa com a Tera Orb', per: 1, max: 1, base: 3000 },
  // A árvore grande: itens na Bolsa, itens guardados, bônus no time, XP e dinheiro, fichas (UPGRADE_FX diz o efeito).
  superPotions: { label: 'Começa com +{0} Super Potion', per: 1, max: 3, base: 150 },
  hyperPotions: { label: 'Começa com +{0} Hyper Potion', per: 1, max: 3, base: 300 },
  maxPotions: { label: 'Começa com +{0} Max Potion', per: 1, max: 2, base: 600 },
  sitrus: { label: 'Começa com uma Sitrus Berry guardada', per: 1, max: 1, base: 800 },
  lum: { label: 'Começa com uma Lum Berry guardada', per: 1, max: 1, base: 900 },
  leftovers: { label: 'Começa com Leftovers guardado', per: 1, max: 1, base: 1200 },
  sash: { label: 'Começa com uma Focus Sash guardada', per: 1, max: 1, base: 1500 },
  ultraBalls: { label: 'Começa com +{0} Ultra Ball', per: 1, max: 3, base: 400 },
  masterBall: { label: 'Começa com +{0} Master Ball', per: 1, max: 1, base: 6000 },
  // Captura mais fácil (toda Poké Ball): a taxa de captura sobe.
  quickBalls: { label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 300 },
  netBalls: { label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250 },
  timerBalls: { label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250 },
  duskBalls: { label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250 },
  expPlus: { label: 'Mais +{0}% de XP', per: 3, max: 5, base: 500 },
  luckyEgg: { label: 'Começa com o Lucky Egg guardado', per: 1, max: 1, base: 1500 },
  hpBoost: { label: 'Vigor: +{0}% de HP no time', per: 1, max: 10, base: 200 },
  speBoost: { label: 'Agilidade: +{0}% de Velocidade no time', per: 1, max: 10, base: 250 },
  tutor: { label: 'Começa com +{0} ficha de Move Tutor', per: 1, max: 3, base: 400 },
  reminder: { label: 'Começa com +{0} ficha de Move Reminder', per: 1, max: 3, base: 250 },
  atk: { label: 'Força: +{0}% de Ataque no time', per: 1, max: 10, base: 200 },
  spa: { label: 'Foco: +{0}% de Ataque Especial no time', per: 1, max: 10, base: 200 },
  def: { label: 'Couraça: +{0}% de Defesa no time', per: 1, max: 10, base: 200 },
  spd: { label: 'Escudo: +{0}% de Defesa Especial no time', per: 1, max: 10, base: 200 },
  allStats: { label: 'Mestre: +{0}% em todos os atributos do time', per: 1, max: 5, base: 1500 },
  band: { label: 'Começa com uma Choice Band guardada', per: 1, max: 1, base: 1200 },
  scarf: { label: 'Começa com uma Choice Scarf guardada', per: 1, max: 1, base: 1500 },
  specs: { label: 'Começa com Choice Specs guardado', per: 1, max: 1, base: 1200 },
  lifeOrb: { label: 'Começa com uma Life Orb guardada', per: 1, max: 1, base: 1500 },
  vest: { label: 'Começa com um Assault Vest guardado', per: 1, max: 1, base: 1300 },
  helmet: { label: 'Começa com um Rocky Helmet guardado', per: 1, max: 1, base: 1000 },
  quickClaw: { label: 'Começa com uma Quick Claw guardada', per: 1, max: 1, base: 900 },
  balloon: { label: 'Começa com um Air Balloon guardado', per: 1, max: 1, base: 900 },
  brightPowder: { label: 'Começa com um Bright Powder guardado', per: 1, max: 1, base: 1000 },
  boots: { label: 'Começa com Heavy-Duty Boots guardadas', per: 1, max: 1, base: 900 },
  kingsRock: { label: 'Começa com uma King\'s Rock guardada', per: 1, max: 1, base: 1000 },
  loot: { label: 'Treinadores pagam +{0}% de dinheiro', per: 5, max: 5, base: 300 },
  expertBelt: { label: 'Começa com uma Expert Belt guardada', per: 1, max: 1, base: 1200 },
  bonusCoins: { label: 'Mais +{0}% de moedas no fim da corrida', per: 10, max: 5, base: 900 },
  policy: { label: 'Começa com uma Weakness Policy guardada', per: 1, max: 1, base: 1500 },
  muscleBand: { label: 'Começa com uma Muscle Band guardada', per: 1, max: 1, base: 1000 },
  wiseGlasses: { label: 'Começa com Wise Glasses guardado', per: 1, max: 1, base: 1000 },
  shellBell: { label: 'Começa com um Shell Bell guardado', per: 1, max: 1, base: 1100 },
  scopeLens: { label: 'Começa com uma Scope Lens guardada', per: 1, max: 1, base: 1600 },
  eviolite: { label: 'Começa com um Eviolite guardado', per: 1, max: 1, base: 1600 },
  victoryHeal: { label: 'Depois de cada vitória, o time recupera {0}% do HP', per: 4, max: 3, base: 900 },
}
/**
 * O efeito das melhorias da árvore grande, aplicado no começo da corrida:
 * ['bag', item] (+nível na Bolsa), ['stash', item] (guardado para segurar),
 * ['token', ficha], ['boost', atributo] (+nível% no time), ['boostAll'],
 * ['mult', 'exp' | 'money'] (+valor%) e ['coins'] (+valor% de moedas no fim).
 */
export const UPGRADE_FX = {
  superPotions: ['bag', 'super-potion'],
  hyperPotions: ['bag', 'hyper-potion'],
  maxPotions: ['bag', 'max-potion'],
  sitrus: ['stash', 'sitrus-berry'],
  lum: ['stash', 'lum-berry'],
  leftovers: ['stash', 'leftovers'],
  sash: ['stash', 'focus-sash'],
  ultraBalls: ['bag', 'ultra-ball'],
  masterBall: ['bag', 'master-ball'],
  quickBalls: ['catch', 'rate'],
  netBalls: ['catch', 'rate'],
  timerBalls: ['catch', 'rate'],
  duskBalls: ['catch', 'rate'],
  expPlus: ['mult', 'exp'],
  luckyEgg: ['stash', 'lucky-egg'],
  hpBoost: ['boost', 'hp'],
  speBoost: ['boost', 'spe'],
  tutor: ['token', 'move-tutor'],
  reminder: ['token', 'move-reminder'],
  atk: ['boost', 'atk'],
  spa: ['boost', 'spa'],
  def: ['boost', 'def'],
  spd: ['boost', 'spd'],
  allStats: ['boostAll', 'all'],
  band: ['stash', 'choice-band'],
  scarf: ['stash', 'choice-scarf'],
  specs: ['stash', 'choice-specs'],
  lifeOrb: ['stash', 'life-orb'],
  vest: ['stash', 'assault-vest'],
  helmet: ['stash', 'rocky-helmet'],
  quickClaw: ['stash', 'quick-claw'],
  balloon: ['stash', 'air-balloon'],
  brightPowder: ['stash', 'bright-powder'],
  boots: ['stash', 'heavy-duty-boots'],
  kingsRock: ['stash', 'kings-rock'],
  loot: ['mult', 'money'],
  expertBelt: ['stash', 'expert-belt'],
  bonusCoins: ['coins', 'all'],
  policy: ['stash', 'weakness-policy'],
  muscleBand: ['stash', 'muscle-band'],
  wiseGlasses: ['stash', 'wise-glasses'],
  shellBell: ['stash', 'shell-bell'],
  scopeLens: ['stash', 'scope-lens'],
  eviolite: ['stash', 'eviolite'],
  victoryHeal: ['heal', 'hp'],
}
/**
 * A árvore de melhorias: cada ramo começa numa raiz e o resto pede a anterior
 * num nível (needs), um andar recorde (best) e quantos Pokémon você já tem
 * para começar (owned). Cada nível a mais pede 3 andares a mais de recorde.
 */
export const UPGRADE_TREE = {
  ivs: { needs: ['level', 2], best: 8 },
  revive: { needs: ['potions', 2], best: 6 },
  shop: { needs: ['money', 2], best: 6 },
  exp: { needs: ['ivs', 2], best: 12 },
  expShare: { needs: ['exp', 3], best: 20, owned: 3 },
  reroll: { needs: ['map', 1], best: 15 },
  cards: { needs: ['reroll', 1], best: 25, owned: 8 },
  shiny: { needs: ['greatBalls', 2], best: 15, owned: 5 },
  greatBalls: { needs: ['balls', 2], best: 10 },
  rope: { needs: ['revive', 1], best: 12 },
  coins: { needs: ['shop', 2], best: 12 },
  map: { best: 10 },
  dmax: { best: 20, owned: 4 },
  tera: { needs: ['dmax', 1], best: 30, owned: 6 },
  superPotions: { needs: ['potions', 2], best: 6 },
  hyperPotions: { needs: ['superPotions', 2], best: 14 },
  maxPotions: { needs: ['hyperPotions', 2], best: 24 },
  sitrus: { needs: ['superPotions', 1], best: 10 },
  lum: { needs: ['sitrus', 1], best: 16 },
  leftovers: { needs: ['revive', 2], best: 15 },
  sash: { needs: ['rope', 1], best: 22 },
  ultraBalls: { needs: ['greatBalls', 2], best: 18 },
  masterBall: { needs: ['ultraBalls', 3], best: 40, owned: 10 },
  quickBalls: { needs: ['balls', 3], best: 12 },
  netBalls: { needs: ['quickBalls', 1], best: 14 },
  timerBalls: { needs: ['netBalls', 1], best: 18 },
  duskBalls: { needs: ['quickBalls', 1], best: 14 },
  expPlus: { needs: ['exp', 5], best: 25 },
  luckyEgg: { needs: ['expShare', 1], best: 30 },
  hpBoost: { needs: ['ivs', 2], best: 10 },
  speBoost: { needs: ['hpBoost', 3], best: 15 },
  tutor: { needs: ['level', 2], best: 10 },
  reminder: { needs: ['tutor', 1], best: 12 },
  atk: { best: 5 },
  spa: { needs: ['atk', 2], best: 8 },
  def: { needs: ['atk', 2], best: 8 },
  spd: { needs: ['def', 2], best: 12 },
  allStats: { needs: ['spd', 5], best: 30, owned: 6 },
  band: { needs: ['atk', 5], best: 20 },
  scarf: { needs: ['band', 1], best: 30 },
  specs: { needs: ['spa', 5], best: 20 },
  lifeOrb: { needs: ['spa', 3], best: 25 },
  vest: { needs: ['spd', 3], best: 25 },
  helmet: { needs: ['def', 3], best: 18 },
  quickClaw: { needs: ['map', 1], best: 12 },
  balloon: { needs: ['quickClaw', 1], best: 18 },
  brightPowder: { needs: ['balloon', 1], best: 24 },
  boots: { needs: ['map', 1], best: 14 },
  kingsRock: { needs: ['boots', 1], best: 20 },
  loot: { needs: ['money', 2], best: 8 },
  expertBelt: { needs: ['loot', 3], best: 20 },
  bonusCoins: { needs: ['coins', 5], best: 35 },
  policy: { needs: ['dmax', 1], best: 25 },
  muscleBand: { needs: ['dmax', 1], best: 22 },
  wiseGlasses: { needs: ['muscleBand', 1], best: 24 },
  shellBell: { needs: ['wiseGlasses', 1], best: 28 },
  scopeLens: { needs: ['tera', 1], best: 32 },
  eviolite: { needs: ['tera', 1], best: 34 },
  victoryHeal: { needs: ['revive', 1], best: 10 },
}
/** Os ramos da árvore, na ordem (da raiz para a ponta). */
const BASE_BRANCHES = [
  ['🧪', 'Sobrevivência', ['potions', 'revive', 'rope', 'sash', 'leftovers', 'victoryHeal', 'superPotions', 'hyperPotions', 'maxPotions', 'sitrus', 'lum']],
  ['🎯', 'Captura', ['balls', 'greatBalls', 'shiny', 'ultraBalls', 'masterBall', 'quickBalls', 'netBalls', 'timerBalls', 'duskBalls']],
  ['🎓', 'Treino', ['level', 'ivs', 'exp', 'expShare', 'luckyEgg', 'expPlus', 'hpBoost', 'speBoost', 'tutor', 'reminder']],
  ['⚔️', 'Combate', ['atk', 'spa', 'specs', 'lifeOrb', 'def', 'spd', 'allStats', 'vest', 'helmet', 'band', 'scarf']],
  ['🧭', 'Exploração', ['map', 'reroll', 'cards', 'quickClaw', 'balloon', 'brightPowder', 'boots', 'kingsRock']],
  ['💰', 'Comércio', ['money', 'shop', 'coins', 'bonusCoins', 'loot', 'expertBelt']],
  ['⚡', 'Poder', ['dmax', 'tera', 'scopeLens', 'eviolite', 'policy', 'muscleBand', 'wiseGlasses', 'shellBell']],
]
/**
 * Os nós da trilha de cada melhoria (como nas árvores de habilidade dos jogos):
 * de cada melhoria saem MINOR_LENGTH nós do tema do ramo ("atk~1"...), cada um
 * com um nível só e um efeito que se sente na corrida: atributos, itens na
 * Bolsa, XP e dinheiro, nível e IVs do inicial, dinheiro no começo, desconto
 * na loja, cura depois de cada vitória, fichas de golpe, Sitrus Berry e
 * sortear o caminho. O texto, o nome e o símbolo são os da melhoria grande do
 * mesmo efeito (MINOR_BASE). Eram 8 nós por melhoria; agora é 1, mais
 * forte: cada ramo dá o mesmo total de cada efeito (LEGACY_LENGTH), com bem
 * menos para comprar. Igual ao app.
 */
export const MINOR_LENGTH = 1
/**
 * A árvore fica forte mais para o fim, em curva: a força de um nó pela profundidade (o recorde que ele pede) sobe
 * pouco no começo e cada vez mais depois (8% no começo, 31% no recorde 20, 60% no 30 e 100% no 40). O preço também
 * sobe em curva com a profundidade (1,1× no começo, 9× no recorde 40). Igual ao app.
 */
export const depthPower = (best) => Math.min(1, 0.08 + 0.92 * (best / 40) ** 2)
export const depthPrice = (best) => 1 + (best / 10) ** 1.5
/** O segundo nó da trilha é o nó-chave (só no desenho). */
export const KEYSTONE_EVERY = 2
/**
 * A trilha antiga (8 nós, o 4º e o 8º valendo o dobro): o total de cada efeito
 * no ramo continua o mesmo, e quem tinha nós que saíram recebe as moedas de
 * volta pelo preço de então.
 */
const LEGACY_LENGTH = 8
const LEGACY_KEYSTONE = 4
export const legacyMinorPrice = (parentBase, k) => Math.round((parentBase * 0.4 + 120 * k) / 10) * 10 * (k % LEGACY_KEYSTONE === 0 ? 2 : 1)
/** O máximo de níveis a mais no inicial pelos nós da trilha. */
export const MAX_START_LEVEL = 15
export const MINOR_FX = {
  Sobrevivência: [['heal', 'hp'], ['boost', 'hp'], ['bag', 'potion'], ['boost', 'def'], ['bag', 'revive'], ['boost', 'spd'], ['bag', 'super-potion'], ['stash', 'sitrus-berry']],
  Captura: [['bag', 'poke-ball'], ['catch', 'rate'], ['bag', 'great-ball'], ['catch', 'rate'], ['bag', 'ultra-ball'], ['catch', 'rate'], ['shiny', 'rate']],
  Treino: [['level', 'start'], ['mult', 'exp'], ['ivs', 'start'], ['boost', 'spe'], ['token', 'move-tutor'], ['token', 'move-reminder']],
  Combate: [['boost', 'atk'], ['boost', 'spa'], ['boost', 'spe'], ['boostAll', 'all'], ['boost', 'def'], ['boost', 'spd']],
  Exploração: [['mult', 'money'], ['heal', 'hp'], ['mult', 'exp'], ['boost', 'spe'], ['reroll', 'route']],
  Comércio: [['money', 'start'], ['mult', 'money'], ['discount', 'shop'], ['coins', 'all']],
  Poder: [['boostAll', 'all'], ['boost', 'atk'], ['boost', 'spa'], ['stash', 'life-orb']],
}
/** Quanto cada nó dá (o nó-chave, o dobro). */
export const MINOR_PER = {
  boost: 2, boostAll: 1, mult: 5, coins: 5, level: 1, ivs: 2, money: 150, discount: 2, heal: 2, token: 1, stash: 1, reroll: 1, catch: 5, shiny: 1,
  'bag:poke-ball': 3, 'bag:great-ball': 2, 'bag:ultra-ball': 1,
  'bag:potion': 2, 'bag:super-potion': 1, 'bag:revive': 1, 'bag:escape-rope': 1,
}
/** A melhoria grande que dá o texto, o nome e o símbolo de cada efeito pequeno. */
export const MINOR_BASE = {
  'boost:hp': 'hpBoost', 'boost:atk': 'atk', 'boost:def': 'def', 'boost:spa': 'spa', 'boost:spd': 'spd', 'boost:spe': 'speBoost',
  'boostAll:all': 'allStats', 'mult:exp': 'expPlus', 'mult:money': 'loot', 'coins:all': 'bonusCoins',
  'bag:potion': 'potions', 'bag:revive': 'revive', 'bag:poke-ball': 'balls', 'bag:great-ball': 'greatBalls', 'bag:ultra-ball': 'ultraBalls',
  'bag:quick-ball': 'quickBalls', 'bag:escape-rope': 'rope', 'bag:super-potion': 'superPotions', 'catch:rate': 'quickBalls',
  'token:move-tutor': 'tutor', 'token:move-reminder': 'reminder', 'stash:sitrus-berry': 'sitrus', 'stash:life-orb': 'lifeOrb', 'reroll:route': 'reroll',
  'level:start': 'level', 'ivs:start': 'ivs', 'money:start': 'money', 'discount:shop': 'shop', 'heal:hp': 'victoryHeal',
  'shiny:rate': 'shiny',
}
/** O texto próprio de um efeito pequeno (quando o da melhoria grande não serve). */
export const MINOR_LABEL = { 'shiny:rate': '+{0}× de chance de shiny' }
/** O máximo de shiny mais comum (20×: 1 em ~205). */
export const MAX_SHINY_RATE = 20
/** O Shiny Charm (como nos jogos): completou a Pokédex da conta (todos capturados) e fica com ele para sempre: 3× de
 * chance de shiny nas corridas. Igual ao app. */
export const SHINY_CHARM = 3
/** Completou a Pokédex agora: o Charm entra na conta (charmNew: o aviso da primeira vez). Senão, a mesma conta. */
export function withShinyCharm(factory, data) {
  if (!factory || factory.charm || !data) return factory
  const book = dexBook(factory, data)
  return book.all.length && book.all.every((id) => book.caught.has(id)) ? { ...factory, charm: true, charmNew: true } : factory
}
/** Efeitos que entraram na trilha depois dos 8 nós (não tiram nada dos antigos): quanto cada nó dá. */
export const NEW_MINOR_FX = { 'shiny:rate': 2 }
/** A melhoria grande de um nó pequeno ("atk~3" → "atk"), ou ele mesmo. */
export const minorOf = (id) => id.split('~')[0]
export const isMinor = (id) => id.includes('~')
/** O nó-chave: o último da trilha (o dobro do efeito). */
export const isKeystone = (id) => isMinor(id) && Number(id.split('~')[1]) % KEYSTONE_EVERY === 0
export const UPGRADE_BRANCHES = BASE_BRANCHES.map(([icon, branch, ids]) => {
  const fx = MINOR_FX[branch]
  const key = ([kind, arg]) => `${kind}:${arg}`
  // Quanto cada efeito dava no ramo inteiro (8 nós por melhoria, sem os efeitos novos) e em quantos nós ele fica agora.
  const old = fx.filter((f) => NEW_MINOR_FX[key(f)] == null)
  const legacy = {}, now = {}
  ids.forEach((_, i) => {
    for (let k = 1; k <= LEGACY_LENGTH; k++) {
      const f = key(old[(i + k - 1) % old.length])
      legacy[f] = (legacy[f] ?? 0) + (k % LEGACY_KEYSTONE === 0 ? 2 : 1)
    }
    for (let k = 1; k <= MINOR_LENGTH; k++) {
      const f = key(fx[(i + k - 1) % fx.length])
      now[f] = (now[f] ?? 0) + 1
    }
  })
  const list = []
  ids.forEach((parent, i) => {
    list.push(parent)
    for (let k = 1; k <= MINOR_LENGTH; k++) {
      const id = `${parent}~${k}`
      const [kind, arg] = fx[(i + k - 1) % fx.length]
      const per = MINOR_PER[`${kind}:${arg}`] ?? MINOR_PER[kind]
      const f = `${kind}:${arg}`
      const best = (UPGRADE_TREE[parent]?.best ?? 0) + 2 * k
      // Forte no fim, não no começo: o nó vale de 15% (os primeiros) a 100% (os do fundo da árvore) e custa mais quanto
      // mais fundo ele está (depthPrice).
      const base = Math.round(((UPGRADES[parent].base * 0.4 + 120 * k) * depthPrice(best)) / 10) * 10
      UPGRADES[id] = { label: MINOR_LABEL[`${kind}:${arg}`] ?? UPGRADES[MINOR_BASE[`${kind}:${arg}`]].label, per: NEW_MINOR_FX[f] ?? Math.max(per, Math.round(((per * legacy[f]) / now[f]) * depthPower(best))), max: 1, base }
      UPGRADE_FX[id] = [kind, arg]
      UPGRADE_TREE[id] = { needs: [k === 1 ? parent : `${parent}~${k - 1}`, 1], best }
      list.push(id)
    }
  })
  return [icon, branch, list]
})
/** A soma das melhorias de um efeito (nível do inicial, desconto, cura...). */
export const fxTotal = (factory, kind) => Object.entries(UPGRADE_FX).reduce((n, [k, [fx]]) => n + (fx === kind ? upgradeValue(factory, k) : 0), 0)
/** O máximo de cura depois de cada vitória e de desconto na loja. */
export const MAX_WIN_HEAL = 50
/** O máximo de captura mais fácil (% a mais na taxa). */
export const MAX_CATCH = 150
export const MAX_DISCOUNT = 50
export const UPGRADE_LEVEL_BEST = 3
/** O que falta para comprar o próximo nível: [{kind: 'up', id, level} | {kind: 'best', floor} | {kind: 'owned', count}] (vazio: pode). */
/**
 * Os itens que caem de chefes específicos e destravam partes da árvore (o nó
 * da trilha e os níveis altos das melhorias grandes): Key Stone (chefe com
 * Mega) para Combate e Poder; Sparkling Stone (Z-Move) para Treino e
 * Sobrevivência; Comet Shard (Dynamax, Gigantamax ou Tera) para Exploração e
 * Comércio; Relic Crown (lendário ou mítico) para Captura. Igual ao app.
 */
export const PIECE_ITEMS = ['key-stone', 'sparkling-stone', 'comet-shard', 'relic-crown']
export const PIECE_OF_BRANCH = {
  Combate: 'key-stone', Poder: 'key-stone', Treino: 'sparkling-stone', Sobrevivência: 'sparkling-stone',
  Exploração: 'comet-shard', Comércio: 'comet-shard', Captura: 'relic-crown',
}
/** O item que a melhoria (ou o nó da trilha dela) pede: o do ramo dela. */
export function pieceOf(id) {
  const branch = BASE_BRANCHES.find(([, , ids]) => ids.includes(minorOf(id)))
  return branch ? PIECE_OF_BRANCH[branch[1]] : PIECE_ITEMS[0]
}
/**
 * Quantos o próximo nível pede: o nó da trilha, 1; a melhoria grande, do 3º
 * nível em diante, 1 a mais por nível (3º: 1, 4º: 2...). Igual ao app.
 */
export const upgradePieces = (factory, id) => (isMinor(id) ? 1 : Math.max(0, upgradeLevel(factory, id) + 1 - 2))
/** Quantos de cada item a conta (ou a corrida) tem. */
export const piecesOf = (owner) => Object.fromEntries(PIECE_ITEMS.map((item) => [item, (owner?.pieces && typeof owner.pieces === 'object' ? owner.pieces[item] : 0) ?? 0]))
const addPieces = (a, b) => Object.fromEntries(PIECE_ITEMS.map((item) => [item, (a[item] ?? 0) + (b[item] ?? 0)]))
/** A troca dos itens da árvore: 3 de um por 1 de outro (null se não tem 3). Igual ao app. */
export const PIECE_TRADE = 3
export function tradePieces(factory, from, to) {
  const have = piecesOf(factory)
  if (from === to || !PIECE_ITEMS.includes(from) || !PIECE_ITEMS.includes(to) || have[from] < PIECE_TRADE) return null
  return { ...factory, pieces: { ...have, [from]: have[from] - PIECE_TRADE, [to]: have[to] + 1 } }
}
/**
 * O que um andar vencido deixa: cada adversário com Mega, Z-Move,
 * Dynamax/Gigantamax/Tera, ou lendário/mítico, um item do tipo dele. Igual ao app.
 */
export function piecesFor(data, run) {
  const out = {}
  for (const f of run.encounter?.foes ?? []) {
    const rarity = speciesOf(data, f.id)?.[2] ?? 0
    const item = f.gimmick === 'mega' ? 'key-stone' : f.gimmick === 'z' ? 'sparkling-stone' : f.gimmick === 'dmax' || f.gimmick === 'tera' ? 'comet-shard'
      : f.title === 'legend' || rarity === 1 || rarity === 2 ? 'relic-crown' : null
    if (item) out[item] = (out[item] ?? 0) + 1
  }
  return out
}
export function upgradeNeeds(factory, id) {
  const node = UPGRADE_TREE[id] ?? {}
  const out = []
  if (node.needs && upgradeLevel(factory, node.needs[0]) < node.needs[1]) out.push({ kind: 'up', id: node.needs[0], level: node.needs[1] })
  const best = (node.best ?? 0) + UPGRADE_LEVEL_BEST * upgradeLevel(factory, id)
  if ((factory.best ?? 0) < best) out.push({ kind: 'best', floor: best })
  if (node.owned && (factory.owned?.length ?? 0) < node.owned) out.push({ kind: 'owned', count: node.owned })
  const pieces = upgradePieces(factory, id)
  if (pieces > piecesOf(factory)[pieceOf(id)]) out.push({ kind: 'pieces', item: pieceOf(id), count: pieces })
  return out
}
export const upgradeLevel = (factory, id) => factory.upgrades?.[id] ?? 0
/** O bônus da melhoria no nível dela (nível × por nível). */
export const upgradeValue = (factory, id) => upgradeLevel(factory, id) * UPGRADES[id].per
/** Preço do próximo nível (null no máximo). */
export function upgradePrice(factory, id) {
  const level = upgradeLevel(factory, id)
  const up = UPGRADES[id]
  // As melhorias grandes: mais caras quanto mais fundo na árvore (os nós da trilha já têm a profundidade no preço).
  return !up || level >= up.max ? null : Math.round((up.base * (level + 1) ** 1.6 * (isMinor(id) ? 1 : 1 + (UPGRADE_TREE[id]?.best ?? 0) / 20)) / 5) * 5
}
/** Compra o próximo nível da melhoria (null se não dá). */
export function buyUpgrade(factory, id) {
  const price = upgradePrice(factory, id)
  if (price == null || factory.coins < price || upgradeNeeds(factory, id).length) return null
  const pieces = upgradePieces(factory, id)
  return { ...factory, coins: factory.coins - price, ...(pieces ? { pieces: { ...piecesOf(factory), [pieceOf(id)]: piecesOf(factory)[pieceOf(id)] - pieces } } : {}), upgrades: { ...factory.upgrades, [id]: upgradeLevel(factory, id) + 1 } }
}

/** Moedas que a corrida rende: 8 por andar vencido, 2 por Pokémon derrotado e 40 por chefe. */
export const runCoins = (run) => (run.floor - 1) * 8 + run.defeated * 2 + (run.bosses ?? 0) * 40
/** O treinador forte do fim da rota: sem mecânica (Mega, Z, Tera, Dynamax) e só 1 nível acima antes deste andar. Igual ao app. */
export const DBOSS_GIMMICK_FLOOR = 30
/** Quantos Pokémon ele traz: 2 até o andar 20, 3 até o 40, 4 até o 60 e depois o time todo. Igual ao app. */
export const dbossTeam = (floor) => (floor < 20 ? 2 : floor < 40 ? 3 : floor < 60 ? 4 : 6)

// ------------------------------------------------------------ Pokémon da corrida

/** Espécie (para XP, EVs e evolução) de um id, que pode ser uma forma regional. */
const speciesOf = (data, id) => data.species[id] ?? data.formSpecies?.[id] ?? data.species[data.forms?.[id]] ?? null

export function newMon(id, level, rand, minIv = 0, shiny = false) {
  return {
    id, level, exp: expAt(level), ...(shiny ? { shiny: true } : {}),
    ivs: Object.fromEntries(STATS.map((s) => [s, minIv + Math.floor(rand() * (32 - minIv))])),
    evs: zero(),
    nature: pickOne(NATURE_LIST, rand),
    item: null, extras: [], hp: 1,
  }
}

/** Sobe para o nível (com as evoluções que ele alcançar). Devolve [mon, evoluiu para]. */
/**
 * Habilidades fora da batalha (como nos jogos), de quem as tem no time:
 * Pickup acha itens depois das batalhas; Intimidate (em quem vai na frente)
 * às vezes espanta os selvagens; Synchronize (em quem vai na frente) passa a
 * Nature para o capturado. Igual ao app.
 */
export const PICKUP = [52, 53, 190, 424, 216, 231, 263, 264, 417, 446, 506, 659, 660, 674, 702, 819, 820]
export const INTIMIDATE = [23, 24, 58, 59, 128, 130, 209, 210, 234, 237, 262, 284, 303, 373, 397, 398, 403, 404, 405, 507, 508, 551, 552, 553, 559, 560, 667, 668, 727]
export const SYNCHRONIZE = [63, 64, 65, 151, 177, 178, 196, 197, 280, 281, 282]
export const PICKUP_CHANCE = 0.12
/** A chance de o Pokémon que segue você achar um item depois da vitória. */
export const FOLLOW_FIND = 0.05
/** Um número de 0 a 1 que só depende da semente, do andar e de `k` (igual ao app). */
export const followRoll = (run, k) => (Math.imul(((run.seed ?? 0) ^ (run.floor * 48271)) | 0, k | 0) >>> 0) / 4294967296
export const PICKUP_ITEMS = ['potion', 'poke-ball', 'super-potion', 'great-ball', 'revive', 'hyper-potion', 'ultra-ball']
export const INTIMIDATE_CHANCE = 0.5
/** Quem vai na frente (o primeiro de pé na batalha). */
const leadOf = (run) => run.team[battleOrder(run)[0]]

/**
 * Amizade: quem está no time ganha um ponto a cada andar vencido; com
 * FRIEND_EVOLVE, os que evoluem por amizade evoluem (Eevee: Espeon de dia,
 * Umbreon à noite, pelo relógio). Igual ao app.
 */
export const FRIEND_EVOLVE = 10
export const FRIEND_EVOS = {
  133: [196, 197], 42: 169, 113: 242, 172: 25, 173: 35, 174: 39, 175: 176, 298: 183, 406: 315, 427: 428, 433: 358, 440: 113,
  446: 143, 447: 448, 527: 528, 541: 542, 772: 773, 872: 873,
  // Meowth de Alola: Persian de Alola pela amizade.
  10107: 10108,
}
const friendTargets = (id) => [FRIEND_EVOS[id]].flat()
/**
 * As que dependem da hora (como nos jogos): Riolu e Budew só de dia; Chingling e Snom só à noite.
 * Na hora errada, a amizade fica guardada e ele evolui quando a hora chegar. Igual ao app.
 */
export const FRIEND_TIME = { 447: 'day', 406: 'day', 433: 'night', 872: 'night' }
/** O máximo de amizade (os corações: FRIEND_HEARTS, um a cada FRIEND_EVOLVE / FRIEND_HEARTS pontos). */
export const FRIEND_MAX = 20
export const FRIEND_HEARTS = 5
/** Os corações de amizade (0 a FRIEND_HEARTS): cheios quando ele já pode evoluir pela amizade. */
export const heartsOf = (mon) => Math.min(FRIEND_HEARTS, Math.floor(((mon?.friendship ?? 0) * FRIEND_HEARTS) / FRIEND_EVOLVE))
/** As evoluções por nível que dependem da hora: Tyrantrum só de dia, Aurorus só à noite (como nos jogos). */
export const TIME_EVOS = { 697: 'day', 699: 'night' }
/** Se a hora deixa (night: null quando não se sabe a hora; aí deixa sempre). */
export const timeFits = (when, night) => !when || night == null || (when === 'night') === Boolean(night)

/** Eevee com um golpe de Fada vira Sylveon pela amizade (como nos jogos). Igual ao app. */
export const FAIRY_MOVES = ['baby-doll-eyes', 'charm', 'disarming-voice', 'draining-kiss', 'fairy-wind', 'dazzling-gleam', 'moonblast', 'play-rough', 'alluring-voice', 'sweet-kiss']

/**
 * Evoluções especiais (como nos jogos), não só pelo nível: Inkay vira Malamar com a tela de cabeça para baixo
 * (flip: no celular, virando ele; no computador, o botão); Pancham vira Pangoro com um Pokémon Sombrio no time
 * (dark); o Farfetch'd de Galar vira Sirfetch'd acertando CRIT_EVOLVE golpes críticos numa batalha (crits). Igual ao app.
 */
export const SPECIAL_EVOS = { 687: 'flip', 675: 'dark', 865: 'crits', 1000: 'coins' }
/**
 * As moedas de Gimmighoul (como em Scarlet/Violet): depois de cada vitória, às vezes você acha COIN_MIN a COIN_MAX
 * moedas (com um Gimmighoul no time, o dobro de chance). Com GIMMI_COINS na corrida, o Gimmighoul vira Gholdengo
 * (e gasta as moedas). Igual ao app.
 */
export const GIMMI_COINS = 99
export const COIN_CHANCE = 0.3
export const COIN_MIN = 1
export const COIN_MAX = 5
export const CRIT_EVOLVE = 3
/** A evolução especial que ele faz agora (crits: os críticos dele nesta batalha), ou null. */
export function specialEvolution(data, run, mon, crits = 0, region = null) {
  const evo = evolutionsOf(data, mon, region).find(([to]) => SPECIAL_EVOS[to])
  if (!evo) return null
  const [to, at] = evo
  const how = SPECIAL_EVOS[to]
  const ok = how === 'crits' ? crits >= CRIT_EVOLVE
    : how === 'coins' ? (run.gimmiCoins ?? 0) >= GIMMI_COINS
    : mon.level >= (at ?? 1) && (how === 'flip' ? true : run.team.some((o) => o !== mon && (speciesOf(data, o.id)?.[4] ?? []).includes('dark')))
  return ok ? evolvedForm(data, mon, to, region) : null
}
/** Quem do time espera a tela virar (Inkay no nível). */
export const flipWaiting = (data, run) => (run?.team ?? []).some((m) => evolutionsOf(data, m, regionOf(data, run)).some(([to, at]) => SPECIAL_EVOS[to] === 'flip' && m.level >= (at ?? 1)))
/** Virou a tela (ou tocou no botão): o Inkay evolui na próxima vitória. */
export const flipScreen = (run) => (run.flip ? run : { ...run, flip: true })

/**
 * Formas por item (como nos jogos): o Rotom com o Rotom Catalog (os aparelhos), o Shaymin com a Gracidea (a Sky
 * Forme, só de dia) e o Deoxys com o Meteorite. Quem tem um deles no time já vem com o item e troca a forma em
 * TIME > OPÇÕES. Igual ao app.
 */
export const FORM_ITEM_NAMES = { 'rotom-catalog': 'Rotom Catalog', gracidea: 'Gracidea', meteorite: 'Meteorite' }
export const FORM_LABELS = { 479: 'Rotom', 10008: 'Heat', 10009: 'Wash', 10010: 'Frost', 10011: 'Fan', 10012: 'Mow', 492: 'Land', 10006: 'Sky', 386: 'Normal', 10001: 'Attack', 10002: 'Defense', 10003: 'Speed' }
/** A espécie de uma forma (Rotom Heat → Rotom). */
const formBase = (data, id) => data.formSpecies?.[id]?.[8] ?? id
/** As formas em que ele pode ficar com o item ([a normal, ...as do item]); vazio se não muda. À noite, nada de Sky Forme. */
export function itemFormsOf(data, mon, night = null) {
  const base = formBase(data, mon.id)
  const f = data.itemForms?.[base]
  if (!f) return []
  return [base, ...f[1].filter((id) => !(base === 492 && night))]
}
/** O item que muda a forma dele (ou null). */
export const formItemOf = (data, mon) => data.itemForms?.[formBase(data, mon.id)]?.[0] ?? null
/** Troca a forma do Pokémon index (null se não dá). */
export function setForm(run, data, index, id, night = null) {
  const mon = run.team[index]
  if (!mon || mon.id === id || !itemFormsOf(data, mon, night).includes(id)) return null
  return { ...run, team: run.team.map((m, i) => (i === index ? { ...m, id } : m)) }
}

/**
 * O Rockruff evolui no Lycanroc da hora (como nos jogos): de dia o do Meio-Dia (745), à noite o da Meia-Noite
 * (10126) e no crepúsculo o do Crepúsculo (10152). Só quem acabou de virar o do Meio-Dia muda. Igual ao app.
 */
export const TIME_EVOLVE = { 745: { night: 10126, dusk: 10152 } }
export const timeEvolve = (id, night, dusk) => (TIME_EVOLVE[id] ? (night ? TIME_EVOLVE[id].night : dusk ? TIME_EVOLVE[id].dusk : id) : id)

/** Shedinja: quando o Nincada vira Ninjask com vaga no time, ele aparece junto (como nos jogos). Igual ao app. */
export function withShedinja(run, before, after, rand) {
  const out = [...after]
  before.forEach((m, i) => {
    if (m.id === 290 && after[i]?.id === 291 && out.length < teamRoom(run)) out.push(newMon(292, after[i].level, rand, 0, Boolean(m.shiny)))
  })
  return out
}

/** Eventos raros na rota (a partir do andar RARE_FLOOR): chuva de meteoros (Clefairy, com mais chance de shiny) e um Pokémon mítico. */
export const RARE_FLOOR = 8
export const RARE_CHANCE = 0.02
export const MYTHICS = [151, 251, 385, 386, 490, 491, 492, 494, 647, 648, 719, 720, 721, 801, 802, 807, 893]

/** region: a região da perna da corrida (as evoluções de lá: Pikachu → Raichu de Alola, Stantler → Wyrdeer em Hisui). */
export function levelTo(mon, level, data, rand, region = null, night = null) {
  let out = { ...mon, level: Math.max(1, level) }
  out.exp = Math.max(out.exp, expAt(out.level))
  let evolved = null
  for (let guard = 0; guard < 3; guard++) {
    // Evoluções por item (pedras) só com o item: canEvolveWith/buyItem.
    // As por amizade (FRIEND_EVOS) não são por nível (a Eevee, só por pedra ou amizade).
    const friends = FRIEND_EVOS[out.id] ? (out.id === 133 ? null : friendTargets(out.id)) : []
    const options = evolutionsOf(data, out, region).filter(([to, at, item]) => !item && !SPECIAL_EVOS[to] && out.level >= at && friends && !friends.includes(to) && timeFits(TIME_EVOS[to], night))
    if (!options.length) break
    // Tyrogue: como nos jogos, pelo Ataque e pela Defesa (Hitmonlee, Hitmonchan ou Hitmontop).
    const to = out.id === 236 ? tyrogue(out) : pickOne(options, rand)[0]
    out = { ...out, id: evolvedForm(data, out, to, region) }
    evolved = out.id
  }
  return [out, evolved]
}

/**
 * As evoluções de quem está no time: as da espécie (ou da forma regional), as
 * que só existem na região e só as do gênero dele (Combee, Burmy, Salandit,
 * Kirlia e Snorunt com a Dawn Stone). Igual ao app.
 */
export function evolutionsOf(data, mon, region = null) {
  const gender = genderOf(data, mon)
  const rule = data.regional?.gender ?? {}
  return [...(data.evolutions[mon.id] ?? []), ...(data.regional?.regionEvos?.[region]?.[mon.id] ?? [])].filter((e) => rule[e[0]] == null || rule[e[0]] === gender)
}

/** A forma em que ele evolui: a feminina (Meowstic, Oinkologne, Basculegion) e a da região (Raichu de Alola...). */
export function evolvedForm(data, mon, to, region = null) {
  const female = data.regional?.femaleForm?.[to]
  if (female != null && genderOf(data, mon) === 'F') return female
  return data.regional?.evolveIn?.[region]?.[to] ?? to
}

/**
 * O gênero ('M', 'F' ou null sem gênero), pela chance da espécie e fixo para
 * cada Pokémon (pelos IVs e pela Nature, como nos primeiros jogos). Igual ao app.
 */
export function genderOf(data, mon) {
  const rate = speciesOf(data, mon.id)?.[7] ?? -1
  if (rate < 0) return null
  const primes = [7, 3, 5, 11, 13, 17]
  const h = STATS.reduce((n, s, i) => n + (mon.ivs?.[s] ?? 0) * primes[i], NATURE_LIST.indexOf(mon.nature) + 1)
  return h % 8 < rate ? 'F' : 'M'
}

/** Tyrogue: Ataque maior → Hitmonlee; Defesa maior → Hitmonchan; iguais → Hitmontop (o Tyrogue tem 35 nos dois). */
function tyrogue(mon) {
  const n = NATURE_LIST.indexOf(mon.nature)
  const stat = (s, k) => {
    const mod = n < 0 || Math.floor(n / 5) === n % 5 ? 1 : Math.floor(n / 5) === k ? 1.1 : n % 5 === k ? 0.9 : 1
    return Math.floor((Math.floor(((70 + (mon.ivs?.[s] ?? 0) + Math.floor((mon.evs?.[s] ?? 0) / 4)) * mon.level) / 100) + 5) * mod)
  }
  const atk = stat('atk', 0), def = stat('def', 1)
  return atk > def ? 106 : atk < def ? 107 : 237
}

/** A região da perna da corrida (Kanto, Alola, Galar, Hisui...). */
export const regionOf = (data, run) => data.bosses?.[run?.boss?.region]?.region ?? null

/**
 * Os selvagens (e os Pokémon dos treinadores do caminho) na forma da região:
 * Meowth de Galar, Vulpix de Alola... Os chefes ficam com os times dos jogos. Igual ao app.
 */
export function regionalEncounter(data, run, encounter) {
  if (['boss', 'rival', 'rematch'].includes(encounter.kind)) return encounter
  // Modo formas regionais: a da região de agora e, sem ela, a primeira que existir (Alola, Galar, Hisui, Paldea).
  const all = data.regional?.forms ?? {}
  const forms = run.regionalAll ? { ...all.Paldea, ...all.Hisui, ...all.Galar, ...all.Alola, ...all[regionOf(data, run)] } : all[regionOf(data, run)]
  if (!forms) return encounter
  return { ...encounter, foes: (encounter.foes ?? []).map((f) => ({ ...f, id: forms[f.id] ?? f.id })) }
}

/**
 * XP de derrotar um adversário. No mesmo nível, um adversário comum (XP base
 * 100) dá ~1 nível. Quem está abaixo dele ganha mais (até 30×: quem acabou de
 * ser capturado alcança o time rápido) e quem está acima, menos
 * ((2F+10)/(F+L+10))^8: 5 níveis acima de um nível 7, ainda ~1/3. Só quem
 * lutou contra ele ganha (ou o time todo, metade, com o Exp. Share).
 */
export function expFor(baseExp, foeLevel, level, factor = 1) {
  const scale = Math.min(30, pow8((2 * foeLevel + 10) / (foeLevel + level + 10)))
  const species = Math.min(1.6, Math.max(0.6, Math.sqrt(baseExp / 100)))
  return Math.floor(6 * foeLevel * foeLevel * species * scale * factor) + 1
}

/** Exp. Share: quem não lutou ganha essa parte do XP (e os EVs). */
export const EXP_SHARE = 0.5
/** Sem o Exp. Share, quem ficou no banco ainda ganha um pouco: com o limite de nível, o time não fica para trás de quem luta. */
export const EXP_BENCH = 0.25
/** A parte do XP de quem não lutou. */
export const benchShare = (run) => (run?.expShare ? EXP_SHARE : EXP_BENCH)
/** O Pokémon que veio de uma troca ganha mais XP (como nos jogos). */
export const TRADE_EXP = 1.5

/** O XP de um derrotado para cada um do time (posição na corrida): fought = quem lutou contra ele; sem fought, todos de pé. */
export function expShares(run, data, foe, fought, factor = 1) {
  const base = speciesOf(data, foe.id)?.[0] ?? 60
  return run.team.map((m, i) => {
    if (!(m.hp > 0)) return 0
    const share = !fought || fought.includes(i) ? 1 : benchShare(run)
    return Math.floor(expFor(base, foe.level, m.level, factor * run.mult.exp) * share * eggOf(m) * (m.traded ? TRADE_EXP : 1))
  })
}

/** O fator de XP do tipo de andar (treinadores e chefes dão mais). */
export const expFactor = (kind) => (kind === 'ace' || kind === 'rematch' || kind === 'rival' || kind === 'dboss' ? 1.75 : kind === 'boss' || kind === 'wildboss' || kind === 'trainer' ? 1.5 : 1)

/** A barra de XP: quanto do nível atual já foi (0 a 1), com o XP a mais (extra). */
export function expProgress(mon, extra = 0) {
  const from = expAt(mon.level), to = expAt(mon.level + 1)
  return Math.max(0, Math.min(1, ((mon.exp ?? from) + extra - from) / (to - from)))
}

/** Ganha XP: sobe os níveis que der. */
function gainExp(mon, exp, data, rand, region = null, night = null) {
  const total = mon.exp + exp
  let level = mon.level
  while (total >= expAt(level + 1)) level++
  const [out, evolved] = level > mon.level ? levelTo({ ...mon, exp: total }, level, data, rand, region, night) : [{ ...mon, exp: total }, null]
  return { mon: out, from: mon.level, evolved }
}

// ------------------------------------------------------------ andares

/** O chefe da vez: o jogo sorteado no começo, na ordem da história (líderes com rival e vilões no meio, Elite dos Quatro, Campeão). */
export function bossOf(data, run) {
  const game = data.bosses[run.boss.region]
  return withRivalStarter(data, run, { region: game.region, game: game.game, ...game.leaders[run.boss.step] })
}

/**
 * O time do chefe: o da batalha do jogo (os do rival e dos vilões crescem a
 * cada vez) e, conforme os andares sobem, completado com os outros Pokémon
 * que o personagem usa no jogo (pool), até 6: ninguém fica com 1 só (a não
 * ser nos primeiros andares).
 */
export function bossTeam(boss, floor) {
  const team = [...boss.team]
  const want = Math.min(MAX_TEAM, Math.max(team.length, 2 + Math.floor(floor / 25)))
  const pool = boss.pool?.length ? boss.pool : boss.team
  const extra = pool.filter((id) => !team.includes(id))
  for (let i = 0; team.length < want && pool.length; i++) team.push(i < extra.length ? extra[i] : pool[(i - extra.length) % pool.length])
  // Antes do andar 10 (o rival e os vilões já aparecem na rota), times pequenos, como no começo dos jogos: fica o mais forte.
  const cap = floor < 10 ? 1 + Math.floor(floor / 4) : MAX_TEAM
  return team.length > cap ? team.slice(team.length - cap) : team
}

/** Força (total de atributos) das espécies do andar: mais fortes conforme sobe (depois do andar 60, qualquer uma). */
export const speciesBudget = (floor) => 290 + floor * 7
/** Quantos níveis depois do nível em que existe uma forma ainda entra mesmo com a força abaixo da faixa do andar. */
export const FRESH_LEVELS = 15

/** Nível de quem evolui por item (pedra), sem nível no jogo: a partir dele já aparece evoluído. */
export const ITEM_EVOLUTION_LEVEL = 20
const preCache = new WeakMap()
/** De quem cada espécie evolui: espécie → [pré-evolução, nível (0: por item)]. A primeira que aparecer. */
function preEvolutions(data) {
  let out = preCache.get(data)
  if (!out) {
    out = new Map()
    for (const [from, list] of Object.entries(data.evolutions)) for (const [to, level] of list) if (!out.has(to)) out.set(to, [Number(from), level])
    preCache.set(data, out)
  }
  return out
}
/** O nível mínimo em que a espécie (ou forma) aparece: o nível de cada evolução até ela (por item: ITEM_EVOLUTION_LEVEL). */
export function minLevelOf(data, id) {
  const pre = preEvolutions(data).get(id) ?? preEvolutions(data).get(data.forms?.[id])
  if (!pre) return 1
  return Math.max(pre[1] || ITEM_EVOLUTION_LEVEL, minLevelOf(data, pre[0]))
}
/** Abaixo do nível em que evolui, volta para a forma anterior (um Sceptile nível 2 é um Treecko), como nos jogos. */
export function devolve(data, id, level) {
  let out = id
  for (let guard = 0; guard < 4 && minLevelOf(data, out) > level; guard++) {
    const pre = preEvolutions(data).get(out) ?? preEvolutions(data).get(data.forms?.[out])
    if (!pre) break
    out = pre[0]
  }
  return out
}

/** Nível de um chefe: quem é mais forte que as espécies do andar vem com nível menor. */
const bossLevel = (data, floor, id, lvl) => Math.max(2, Math.round(lvl * pow15(Math.min(1, speciesBudget(floor) / (speciesOf(data, id)?.[1] ?? 400)))))

// ------------------------------------------------------------ mapa

/**
 * Os lugares das rotas (cada um é também o cenário da batalha) e os tipos que
 * mais aparecem neles: numa rota de floresta aparece bem mais Inseto e Grama
 * (ROUTE_TYPE_WEIGHT), mas os outros ainda aparecem.
 */
export const BIOMES = {
  grass: ['normal', 'grass', 'bug', 'flying'],
  forest: ['bug', 'grass', 'poison', 'fairy'],
  water: ['water', 'flying'],
  beach: ['water', 'ground', 'flying', 'rock'],
  underwater: ['water'],
  swamp: ['poison', 'water', 'grass', 'bug'],
  sewer: ['poison', 'dark', 'electric', 'normal'],
  cave: ['rock', 'ground', 'dark', 'poison'],
  icecave: ['ice', 'rock', 'water'],
  mountain: ['rock', 'fighting', 'ground', 'steel', 'dragon'],
  desert: ['ground', 'rock', 'fire', 'bug'],
  volcano: ['fire', 'rock', 'ground'],
  city: ['electric', 'steel', 'psychic', 'normal'],
  snow: ['ice', 'water'],
  tower: ['ghost', 'psychic', 'dark'],
  sky: ['flying', 'dragon', 'fairy'],
  ruins: ['rock', 'psychic', 'ground', 'ghost'],
  flowers: ['fairy', 'grass', 'bug', 'normal'],
  plant: ['electric', 'steel'],
  crystal: ['rock', 'steel', 'fairy', 'psychic'],
  dunes: ['ground', 'dark', 'ghost', 'bug'],
  bamboo: ['grass', 'fighting', 'bug', 'dark'],
  temple: ['psychic', 'fighting', 'dragon', 'ghost'],
  lavacave: ['fire', 'rock', 'ground'],
  poisoncave: ['poison', 'dark', 'bug'],
  seacave: ['water', 'rock'],
  waterfall: ['water', 'dragon', 'rock'],
}
/** Os lugares que podem ser de uma rota (a gruta da cachoeira só se entra pelo mar, com Waterfall). */
export const BIOME_IDS = Object.keys(BIOMES).filter((b) => b !== 'waterfall')
/** Quanto a mais aparecem os tipos do lugar (selvagens; nos treinadores, ROUTE_TYPE_TRAINER). */
export const ROUTE_TYPE_WEIGHT = 8
export const ROUTE_TYPE_TRAINER = 3
/** Os lugares possíveis da rota até o ginásio de cada tipo (um deles por rota). */
const TYPE_BIOMES = {
  normal: ['grass', 'city', 'flowers'], fire: ['volcano', 'desert'], water: ['water', 'beach'], grass: ['forest', 'grass', 'swamp', 'bamboo', 'flowers'],
  electric: ['city', 'sewer', 'plant'], ice: ['snow', 'icecave'], fighting: ['mountain', 'cave', 'bamboo', 'temple'], poison: ['swamp', 'sewer', 'forest'],
  ground: ['desert', 'mountain', 'cave', 'dunes'], flying: ['sky', 'grass', 'beach'], psychic: ['tower', 'city', 'temple', 'ruins'], bug: ['forest', 'grass', 'flowers'],
  rock: ['cave', 'mountain', 'desert', 'ruins', 'crystal'], ghost: ['tower', 'ruins', 'dunes'], dragon: ['sky', 'mountain', 'temple'], dark: ['cave', 'tower', 'sewer', 'dunes'],
  steel: ['mountain', 'city', 'cave', 'plant', 'crystal'], fairy: ['sky', 'forest', 'flowers'],
}
/**
 * As equipes vilãs (pelo nome de quem aparece nos jogos). Enquanto o próximo
 * chefe é um vilão, a rota é a base da equipe dele: só capangas, com os
 * Pokémon da equipe (TEAM_POKEMON); os executivos e o chefe aparecem ao longo
 * da história. Igual ao app.
 */
export const VILLAIN_TEAMS = {
  Giovanni: 'rocket', Executiva: 'rocket', Executivo: 'rocket', Proton: 'rocket', Ariana: 'rocket', Archer: 'rocket', Petrel: 'rocket',
  Archie: 'aqua', Shelly: 'aqua', Matt: 'aqua', Maxie: 'magma', Tabitha: 'magma', Courtney: 'magma',
  Mars: 'galactic', Cyrus: 'galactic', Jupiter: 'galactic', Saturn: 'galactic', Kamado: 'galactic', N: 'plasma', Zinzolin: 'plasma', Colress: 'plasma', Ghetsis: 'plasma',
  Lysandre: 'flare', Bryony: 'flare', Mable: 'flare', Plumeria: 'skull', Guzma: 'skull', Faba: 'aether', Lusamine: 'aether', Soliera: 'aether', Dulse: 'aether',
  Giacomo: 'star', Ortega: 'star', Mela: 'star', Atticus: 'star', Eri: 'star', Penny: 'star', Aliana: 'flare', Celosia: 'flare', Xerosic: 'flare',
  Rose: 'macro', Oleana: 'macro', 'Equipe Yell': 'yell',
}
export const villainTeam = (name) => VILLAIN_TEAMS[name] ?? 'rocket'
/**
 * O plano da equipe vilã (como nos jogos, ela age em várias cidades antes da base): nas PLOT_CHAPTERS cidades de
 * ginásio antes da base, um capanga da equipe aparece nas bifurcações da cidade. Cada um derrotado atrapalha o
 * plano: dá PLOT_REWARD e o chefe da base vem PLOT_LEVELS nível abaixo por capítulo. Igual ao app.
 */
export const PLOT_CHAPTERS = 3
export const PLOT_LEVELS = 1
export const PLOT_REWARD = 'ultra-ball'
export function villainPlot(data, run) {
  const leaders = data?.bosses?.[run.boss?.region]?.leaders
  if (!leaders) return null
  const v = leaders.findIndex((l, k) => k >= run.boss.step && l.kind === 'villain')
  if (v < 0) return null
  const steps = []
  for (let k = v - 1; k >= 0 && steps.length < PLOT_CHAPTERS; k--) if (leaders[k].kind === 'gym') steps.unshift(k)
  const foiled = run.plot?.region === run.boss.region ? run.plot.foiled ?? [] : []
  const chapters = steps.map((k) => ({ step: k, city: leaders[k].city ?? null, foiled: foiled.includes(k), past: k < run.boss.step }))
  const now = chapters.find((c) => c.step === run.boss.step && !c.foiled)
  return { team: villainTeam(leaders[v].name), boss: leaders[v].name, base: leaders[v].city ?? null, chapters, foiled: foiled.length, chapter: now ? chapters.indexOf(now) + 1 : null }
}
/** Os Pokémon dos capangas de cada equipe (os evoluídos só a partir do nível em que evoluem). */
export const TEAM_POKEMON = {
  rocket: [19, 20, 23, 24, 41, 42, 109, 110, 88, 89, 52, 53, 96, 97, 198, 228, 229],
  aqua: [318, 319, 261, 262, 72, 73, 41, 42, 320, 340],
  magma: [322, 323, 261, 262, 218, 219, 41, 42, 324, 74, 75],
  galactic: [431, 432, 434, 435, 41, 42, 169, 198, 436, 437],
  plasma: [509, 510, 504, 505, 551, 552, 559, 560, 519, 520, 524],
  flare: [667, 668, 659, 660, 686, 687, 228, 229, 674],
  skull: [757, 758, 451, 452, 41, 42, 88, 89, 742, 743],
  aether: [79, 80, 96, 97, 436, 437, 137, 233, 122],
  star: [198, 430, 41, 42, 559, 560, 434, 435, 109, 110, 966],
  // Equipe Yell (Galar): os de Sombrio que torcem pela Marnie (as formas de Galar de Zigzagoon e Linoone).
  yell: [10174, 10175, 827, 828, 509, 510, 559, 560, 261, 262],
  // Macro Cosmos (Rose Tower): os de Aço da empresa.
  macro: [599, 600, 624, 625, 598, 878, 879, 436, 437],
}
/** O tipo do líder de ginásio (o que mais aparece no time dele): o ginásio dele tem o cenário desse tipo. */
export function leaderType(data, boss) {
  const count = {}
  for (const id of boss.team ?? []) for (const t of speciesOf(data, id)?.[4] ?? []) count[t] = (count[t] ?? 0) + 1
  return Object.keys(count).sort((a, b) => count[b] - count[a])[0] ?? 'normal'
}
/**
 * O cenário da luta com o chefe: o líder no ginásio do tipo dele, a Elite dos Quatro
 * na Liga, o Campeão na sala dele (uma por região) e o vilão na base da equipe.
 * boss: o chefe do encontro ({id, kind, region, name}); fallback: o lugar da rota.
 */
export function bossScene(data, boss, fallback = 'grass') {
  if (!boss) return fallback
  if (boss.kind === 'gym') {
    const full = data.bosses.flatMap((g) => g.leaders).find((l) => l.id === boss.id)
    return `gym-${full ? leaderType(data, full) : 'normal'}`
  }
  if (boss.kind === 'champion') {
    const region = String(boss.region ?? '').toLowerCase()
    return CHAMPION_ARENAS[region] ?? `champion-${region}`
  }
  // A sala de cada membro da Elite dos Quatro, no tipo dele (como nos jogos). Igual ao app.
  if (boss.kind === 'elite') {
    const full = data.bosses.flatMap((g) => g.leaders).find((l) => l.id === boss.id)
    return full ? `elite-${ELITE_TYPES[full.name] ?? leaderType(data, full)}` : 'league'
  }
  if (boss.kind === 'villain') return `base-${villainTeam(boss.name)}`
  return fallback
}

/** O tipo da Elite dos Quatro quando o time empata ou engana (a Lorelei é de Gelo, a Agatha de Fantasma, o Lance de Dragão). */
export const ELITE_TYPES = { Lorelei: 'ice', Agatha: 'ghost', Lance: 'dragon' }
/** O lugar da última batalha das regiões sem arena de campeão (os outros jogos e as expansões): o lugar da luta no jogo. */
export const CHAMPION_ARENAS = { hisui: 'spearpillar', orre: 'tower', fiore: 'temple', almia: 'mansion', oblivia: 'ruins', kitakami: 'crystal', blueberry: 'league', sevii: 'tower', armor: 'dojo', crown: 'snow', orange: 'league' }

/** Na Dusk Ball (3×): os lugares escuros. */
export const DARK_BIOMES = ['cave', 'tower', 'icecave', 'sewer', 'underwater', 'lavacave', 'poisoncave', 'seacave']

/** Os chefes de cidade (líder no ginásio dele; Elite dos Quatro e Campeão na Liga). Rival e vilões aparecem na rota. */
const CITY_KINDS = ['gym', 'elite', 'champion']
/** Andares da rota (o 10º é o chefe dela); depois, os andares da cidade (o último é o líder). */
export const ROUTE_LENGTH = 10
export const CITY_LENGTH = 10
/** O andar do líder: o último da cidade (posição desde o começo da rota). */
export const CITY_BOSS = ROUTE_LENGTH + CITY_LENGTH - 1
/** Onde a rota se divide (posição na rota, a partir de 0): só ali dá para escolher o caminho. */
export const FORKS = [1, 4, 7]
/** Chance do rival (ou de um vilão) aparecer em cada andar da rota (a partir do 3º: dá tempo de treinar um pouco). */
export const AMBUSH_CHANCE = 0.3
/** O rival aparece bastante: de surpresa na rota (fora os da história), no máximo uma vez por rota, a partir do andar RIVAL_FLOOR. */
export const RIVAL_CHANCE = 0.2
export const RIVAL_FLOOR = 12
/** Jessie e James (Equipe Rocket): sem lugar fixo na história, aparecem de surpresa na rota (uma vez por rota, por sorteio). */
export const ROCKET_CHANCE = 0.05
/** Jessie e James da região (null em Paldea, onde eles não aparecem). Igual ao app. */
export function rocketBoss(data, run) {
  const game = data.bosses[run.boss.region]
  return game.rocket ? { region: game.region, game: game.game, ...game.rocket } : null
}

/** O próximo chefe de cidade (pula rival e vilões): o destino da rota. */
export function targetOf(data, run) {
  const leaders = data.bosses[run.boss.region].leaders
  let step = run.boss.step
  while (step < leaders.length - 1 && !CITY_KINDS.includes(leaders[step].kind)) step++
  return { step, ...leaders[step] }
}

/** Já está na Liga: depois da primeira da Elite dos Quatro, as lutas vêm uma atrás da outra (sem rota). */
const inLeague = (data, run) => {
  const leaders = data.bosses[run.boss.region].leaders
  const prev = leaders[run.boss.step - 1]
  return run.boss.step > 0 && ['elite', 'champion'].includes(leaders[run.boss.step].kind) && prev?.kind === 'elite'
}

/**
 * Onde está: 0 é o primeiro andar da rota depois da última cidade (run.leg);
 * de ROUTE_LENGTH em diante, a cidade (CITY_BOSS é o líder). Os andares feitos
 * num lugar (run.detour) não contam: depois dele, você volta para o andar em que entrou.
 */
export const routePos = (run) => run.floor - (run.leg ?? run.floor - ((run.floor - 1) % (ROUTE_LENGTH + CITY_LENGTH))) - (run.detour ?? 0)

/** Chegou no líder (o último andar da cidade) ou na Liga: o chefe dela é o próximo andar (dentro de um lugar, não). */
export function atCity(data, run) {
  return !run.dungeon && CITY_KINDS.includes(bossOf(data, run).kind) && (inLeague(data, run) || routePos(run) >= CITY_BOSS)
}

/**
 * O bioma da rota até a próxima cidade: o do tipo do ginásio (o tipo que mais
 * aparece no time do líder); para a Liga, um fixo da região.
 */
export function routeBiome(data, run) {
  // Dentro de um lugar (esgoto, casa assombrada, base da equipe vilã...): o cenário dele.
  if (run.dungeon) return run.dungeon.scene
  // A rota do jogo (o mapa da região, tool/factory_routes.py).
  const info = routeInfo(data, run)
  if (info) return info.biome === 'water' && routePos(run) < SHORE ? 'beach' : info.biome
  const boss = targetOf(data, run)
  if (boss.kind === 'gym') {
    const count = {}
    for (const id of boss.team) for (const t of speciesOf(data, id)?.[4] ?? []) count[t] = (count[t] ?? 0) + 1
    const top = Object.keys(count).sort((a, b) => count[b] - count[a])[0]
    // Um dos lugares do tipo, o mesmo na rota inteira (pela semente e o começo da rota), que se ligue ao da rota anterior.
    const all = TYPE_BIOMES[top]
    const linked = all?.filter((b) => biomesLinked(run.prevBiome, b))
    const list = linked?.length ? linked : all
    if (list) return list[((Math.imul(run.leg ?? 1, 2654435761 | 0) ^ run.seed) >>> 0) % list.length]
  }
  return BIOME_IDS[(run.boss.region * 7 + boss.step * 3) % BIOME_IDS.length]
}

/** O id de um lugar pelo nome ("Mt. Moon" → "mt-moon"). */
const placeId = (name) => name.toLowerCase().replace(/[^a-z0-9]+/g, '-')
const placeOf = (row) => (row ? { id: placeId(row[0]), name: row[0], scene: row[1] } : null)
/**
 * O cenário próprio dos lugares da cidade que usam o da cidade (loja, cassino,
 * escola, palco, metrô, navio, ponte, parque): só a imagem muda; os selvagens e
 * as regras continuam os da cidade. Igual ao app.
 */
export const PLACE_SCENES = {
  'nugget-bridge': 'bridge', 's-s-anne': 'ship', 'rocket-game-corner': 'casino', 'celadon-department-store': 'store',
  'goldenrod-department-store': 'store', 'mauville-game-corner': 'casino', 'lavaridge-herb-shop': 'store', 'hearthome-contest-hall': 'stage',
  'veilstone-department-store': 'store', 'veilstone-game-corner': 'casino', 'battle-subway': 'subway', 'nimbasa-amusement-park': 'park',
  'driftveil-market': 'store', 'pok-star-studios': 'stage', 'trainers-school': 'school', 'hau-oli-shopping-district': 'store',
  'silph-co-': 'silph', 'radio-tower': 'radio', 'seafoam-islands': 'seafoam', 'lake-of-rage': 'lake',
  'canalave-library': 'library', 'malie-library': 'library', 'pok-mon-mansion': 'mansion', 'space-center': 'space', 'devon-corporation': 'lab', 'cinnabar-lab': 'lab', 'weather-institute': 'lab', 'pok--ball-factory': 'lab', 'hokulani-observatory': 'observatory', 'cold-storage': 'coldstorage', 'fighting-dojo': 'dojo', 'dragon-s-den': 'dragonsden', 'spear-pillar': 'spearpillar', 'cave-of-origin': 'origin', 'burned-tower': 'burnedtower', 'glitter-lighthouse': 'lighthouse', 'vista-lighthouse': 'lighthouse', 'sky-pillar': 'skypillar', 'whirl-islands': 'whirl', 'seafloor-cavern': 'seacave', 'lake-acuity': 'acuity', 'valor-lakefront': 'lakeside', 'lost-hotel': 'hotel', 'wild-area': 'wildarea',
  'pewter-museum': 'museum', 'oreburgh-mining-museum': 'museum', 'nacrene-museum': 'museum',
}
/** O cenário que aparece (o próprio do lugar, se ele tiver). */
export const shownScene = (run, scene, data = null) => (run?.dungeon && PLACE_SCENES[run.dungeon.place]) || (scene === 'city' && !run?.dungeon && data ? townScene(data, run) : null) || scene
/**
 * O cenário da cidade ou vila de agora, pela descrição dela nos jogos (tool/factory_routes.py, TOWNS): vila pequena,
 * porto, metrópole, neve, montanha, ilha, histórica, floresta, flores, deserto, industrial, na água, vulcão ou a Liga.
 * null: a cidade genérica. Igual ao app.
 */
export const townScene = (data, run) => { const kind = run ? featuresOf(data, run).town : null; return kind ? `town-${kind}` : null }
/** Uma cidade (o cenário genérico ou o de um tipo de cidade). */
export const isCity = (scene) => scene === 'city' || String(scene).startsWith('town-')
/** O clima e o efeito do lugar de cada tipo de cidade: como a cidade genérica, fora a de neve e a do deserto. */
const sceneBase = (scene) => (scene === 'town-snow' ? 'snow' : scene === 'town-desert' ? 'desert' : String(scene).startsWith('town-') ? 'city' : scene)

/**
 * A rota até a próxima cidade, como nos jogos (tool/factory_routes.py): o
 * lugar dela, o nome, o lugar no caminho (side) e os da cidade (towns: esgoto,
 * museu, a praia dela...). null se a cidade não estiver no mapa. Igual ao app.
 */
export function routeInfo(data, run) {
  const { region, game } = data.bosses[run.boss.region]
  const city = targetOf(data, run).city ?? ''
  const row = data.routes?.cities?.[`${game}:${city}`] ?? data.routes?.cities?.[`${region}:${city}`] ?? data.routes?.cities?.[city]
  const side = placeOf(row?.[2])
  return row ? { biome: row[0], name: row[1], side: side && { ...side, scene: caveScene(side.scene, row[0]) }, towns: (row[3] ?? []).map(placeOf) } : null
}

/**
 * O que existe na rota e na cidade de agora, como nos jogos (tool/factory_routes.py, FEATURES): até onde a água vai
 * (water), a cachoeira (fall), o Safari (safari), a Creche (daycare), a troca do morador (trade) e os fósseis do museu
 * (museum). O que não está no mapa de lá não aparece. Igual ao app.
 */
export function featuresOf(data, run) {
  const game = data?.bosses?.[run?.boss?.region]
  if (!game) return {}
  const city = targetOf(data, run).city ?? ''
  const all = data.routes?.features
  // O do jogo (o que muda de um jogo para outro na mesma cidade), o da região e o geral.
  return all?.[`${game.game}:${city}`] ?? all?.[`${game.region}:${city}`] ?? all?.[city] ?? {}
}
/** Até onde a água vai nesta rota: 0 só a praia, 1 o mar (dá para surfar), 2 o fundo do mar (Dive), 3 a caverna aquática. */
export const WATER_REACH = { sea: 1, deep: 2, cave: 3 }
export const waterReach = (data, run) => WATER_REACH[featuresOf(data, run).water] ?? 0
/** Tem cachoeira no mar daqui (a gruta atrás dela, com Waterfall). */
export const hasWaterfall = (data, run) => Boolean(featuresOf(data, run).fall)
/** Tem Creche na cidade (ou na rota dela); com um Pokémon lá, dá para buscar em qualquer cidade. */
export const daycareOpen = (data, run) => Boolean(featuresOf(data, run).daycare) || Boolean(run.daycare)
/** Só dá para deixar um Pokémon onde há Creche. */
export const daycareHere = (data, run) => Boolean(featuresOf(data, run).daycare)

/**
 * Os itens-chave (como nos jogos): o Silph Scope (vencendo o Rocket Hideout) deixa ver os fantasmas da Pokémon Tower;
 * a Poké Flute (do Mr. Fuji, no alto da torre) acorda o Snorlax; a Squirt Bottle (depois do ginásio de Goldenrod)
 * molha o Sudowoodo. Ficam com você a corrida toda. Igual ao app.
 */
export const KEY_ITEMS = { 'silph-scope': 'Silph Scope', 'poke-flute': 'Poké Flute', 'squirt-bottle': 'Squirt Bottle', 'old-rod': 'Old Rod', 'good-rod': 'Good Rod', 'super-rod': 'Super Rod', bicycle: 'Bicycle', 'ss-ticket': 'S.S. Ticket', 'poke-radar': 'Poké Radar' }
export const hasKey = (run, item) => (run.keyItems ?? []).includes(item)
function addKey(out, item) {
  if (!item || hasKey(out, item)) return null
  out.keyItems = [...(out.keyItems ?? []), item]
  return item
}
/** O lendário que é o chefe deste lugar (as aves de Kanto, o Gyarados vermelho): { id, shiny } ou null. */
export function placeLegendOf(data, run, place) {
  const l = featuresOf(data, run).legends?.[place]
  return l == null ? null : typeof l === 'number' ? { id: l } : l
}
/**
 * O que dorme no meio da rota (o Snorlax na rota até Fuchsia, o Sudowoodo na rota até Ecruteak): com o item dá para
 * acordá-lo e lutar (e capturar); sem ele, só dá para dar a volta. Uma vez por rota. Igual ao app.
 */
export function blockerOf(data, run) {
  const b = featuresOf(data, run).blocker
  return b && data.species[b.id] && run.blockLeg !== legOf(run) ? b : null
}

/**
 * Os presentes da cidade (como nos jogos): o Eevee de Celadon, o Lapras da Silph Co., o Hitmonlee ou o Hitmonchan do
 * Fighting Dojo, os ovos de Togepi e de Riolu... Uns logo ao chegar, outros só depois de vencer o lugar (after).
 * Cada um uma vez por cidade. Igual ao app.
 */
export function townGifts(data, run) {
  if (!run.town || run.encounter || run.pending) return []
  const got = run.town.gifts ?? []
  return (featuresOf(data, run).gifts ?? []).map((g, k) => ({ ...g, k })).filter((g) => !got.includes(g.k) && (!g.after || (run.places ?? []).includes(g.after)))
    .filter((g) => [g.id, ...(g.choose ?? []), ...(g.odd ?? [])].some((id) => id != null && data.species[id] && (!run.mono || (speciesOf(data, id)?.[4] ?? []).some((t) => run.mono.includes(t)))))
}
/**
 * O ovo misterioso (como o ovo que um morador dá nos jogos): em algumas cidades (MYSTERY_EGG_CHANCE), alguém te
 * dá um ovo sem dizer de quem é. Ele aparece como ❔ até chocar. Não gasta o sorteio da corrida. Igual ao app.
 */
export const MYSTERY_EGG_CHANCE = 0.3
export const MYSTERY_EGGS = [172, 173, 174, 175, 236, 238, 239, 240, 298, 360, 406, 433, 438, 439, 440, 446, 447, 458, 147, 246, 371, 374, 443, 610, 633, 704, 782, 885, 133, 280]
/** O sorteio da cidade (o mesmo em todos os andares dela). */
const townRoll = (run, k) => followRoll({ seed: run.seed, floor: legOf(run) * 7 + 3 }, k)
/** O ovo que o morador desta cidade dá (o id; null se aqui não tem, se já pegou ou se não tem vaga). */
export function mysteryEgg(data, run) {
  if (!run.town || run.town.egg || run.encounter || run.pending || inLeague(data, run) || run.team.length >= teamRoom(run)) return null
  if (townRoll(run, 2891336453) >= MYSTERY_EGG_CHANCE) return null
  const pool = MYSTERY_EGGS.filter((id) => data.species[id] && (!run.mono || (speciesOf(data, id)?.[4] ?? []).some((t) => run.mono.includes(t))))
  return pool.length ? pool[Math.floor(townRoll(run, 1181783497) * pool.length)] : null
}
/**
 * Fósseis (como nos jogos): vencendo numa caverna, montanha, deserto ou ruína, às vezes (FOSSIL_CHANCE) você acha um
 * fóssil da região. O laboratório da próxima cidade revive (nível do andar). Igual ao app.
 */
export const FOSSIL_CHANCE = 0.12
export const FOSSIL_SCENES = ['cave', 'mountain', 'desert', 'dunes', 'crystal', 'ruins', 'seacave', 'lavacave', 'beach']
export const FOSSILS = { 'helix-fossil': 138, 'dome-fossil': 140, 'old-amber': 142, 'root-fossil': 345, 'claw-fossil': 347, 'skull-fossil': 408, 'armor-fossil': 410, 'cover-fossil': 564, 'plume-fossil': 566, 'jaw-fossil': 696, 'sail-fossil': 698 }
export const FOSSIL_REGIONS = { Kanto: ['helix-fossil', 'dome-fossil', 'old-amber'], Johto: ['old-amber'], Hoenn: ['root-fossil', 'claw-fossil'], Sinnoh: ['skull-fossil', 'armor-fossil'], Unova: ['cover-fossil', 'plume-fossil'], Kalos: ['jaw-fossil', 'sail-fossil'] }
/** Os fósseis da região da corrida (fora das regiões com fósseis próprios, todos). No monotipo, só os do tipo. */
export function fossilsOf(data, run) {
  const all = (FOSSIL_REGIONS[regionOf(data, run)] ?? Object.keys(FOSSILS)).filter((f) => data.species[FOSSILS[f]])
  const fit = run.mono ? all.filter((f) => (speciesOf(data, FOSSILS[f])?.[4] ?? []).some((t) => run.mono.includes(t))) : all
  return fit.length ? fit : []
}
/** O fóssil que o laboratório desta cidade pode reviver agora (o primeiro guardado). null se não tem. */
export function fossilReady(data, run) {
  if (!run.town || run.encounter || run.pending || inLeague(data, run) || !run.fossils?.length) return null
  return run.fossils[0]
}
/** Revive o primeiro fóssil: vai para o time (sem vaga, para o PC). null se não dá. */
export function reviveFossil(run, data) {
  const f = fossilReady(data, run)
  const id = FOSSILS[f]
  if (id == null) return null
  const out = { ...run, team: [...run.team], fossils: run.fossils.slice(1) }
  const rand = dice(out)
  const mon = newMon(id, Math.max(START_LEVEL, foeLevelAt(run.floor)), rand, 15, rand() < SHINY_CHANCE * (run.shinyRate ?? 1))
  if (out.team.length < teamRoom(out)) out.team.push(mon)
  else {
    const pc = pcPut(run, mon)
    if (!pc) return null
    out.pc = pc
  }
  addDex(out, id)
  out.revived = (run.revived ?? 0) + 1
  return out
}
/**
 * Os itens dos selvagens (como nos jogos): às vezes (WILD_ITEM_CHANCE) o selvagem vem segurando um item da espécie dele
 * (o Pikachu com a Light Ball, o Chansey com o Lucky Punch...). Os de batalha ele usa na luta e vêm junto na captura; os
 * remédios vão para a Bolsa; os valiosos (Nugget, Pearl, Star Piece...) viram dinheiro (WILD_VALUABLES). O sorteio vem
 * da semente e do andar (não gasta o da corrida). Igual ao app.
 */
export const WILD_ITEM_CHANCE = 0.2
export const WILD_BAG = ['potion', 'revive', 'max-revive']
export const WILD_VALUABLES = { nugget: 1000, 'big-nugget': 4000, pearl: 300, 'big-pearl': 1200, stardust: 400, 'star-piece': 1500, 'tiny-mushroom': 100, 'big-mushroom': 600, 'balm-mushroom': 2000, 'rare-bone': 1000, 'comet-shard': 3000 }
export function wildItems(encounter, run, data) {
  if (!encounter?.foes || encounter.kind !== 'wild' || encounter.raid) return encounter
  const foes = encounter.foes.map((f, k) => {
    const list = data.held?.[data.forms?.[f.id] ?? f.id] ?? data.held?.[f.id] ?? []
    if (!list.length || f.item || followRoll(run, 1103515245 + k * 7919) >= WILD_ITEM_CHANCE) return f
    const item = list[Math.floor(followRoll(run, 2654435761 + k * 104729) * list.length)]
    return WILD_BAG.includes(item) || WILD_VALUABLES[item] ? { ...f, loot: item } : { ...f, item, held: true }
  })
  return { ...encounter, foes }
}
/**
 * As formas de cada um (o sprite): o Unown com a letra dele (28: '' é o A, e ! e ?) e o Vivillon com o padrão das asas
 * da região da corrida (como nos jogos, pelo lugar). Ficam no Pokémon (variant) e vão junto na captura. Igual ao app.
 */
export const UNOWN_LETTERS = ['', ...'bcdefghijklmnopqrstuvwxyz'.split(''), 'exclamation', 'question']
export const VIVILLON_PATTERNS = { Kanto: 'garden', Johto: 'elegant', Hoenn: 'jungle', Sinnoh: 'polar', Unova: 'modern', Kalos: '', Alola: 'sun', Galar: 'continental', Paldea: 'savanna', Hisui: 'tundra', Armor: 'archipelago', Crown: 'icy-snow', Kitakami: 'river', Blueberry: 'ocean' }
export const vivillonOf = (data, run) => VIVILLON_PATTERNS[regionOf(data, run)] ?? ''
/** A letra do Unown (o nome dela). */
export const unownLetter = (variant) => (variant === 'exclamation' ? '!' : variant === 'question' ? '?' : (variant || 'a').toUpperCase())
export function wildForms(encounter, run, data) {
  if (!encounter?.foes?.some((f) => f.id === 201 || f.id === 666)) return encounter
  const foes = encounter.foes.map((f, k) => (f.id === 201 ? { ...f, variant: UNOWN_LETTERS[Math.floor(followRoll(run, 2246822519 + k * 131) * UNOWN_LETTERS.length)] } : f.id === 666 ? { ...f, variant: vivillonOf(data, run) } : f))
  return { ...encounter, foes }
}
/** Quem virou Vivillon (evoluindo) ganha o padrão da região de agora. */
export const withVivillon = (team, data, run) => team.map((m) => (m.id === 666 && !('variant' in m) ? { ...m, variant: vivillonOf(data, run) } : m))
/** O que veio com o selvagem capturado: [o item, 'held' (segura), 'bag' (Bolsa) ou 'money' (vendido), o dinheiro]. */
export function wildLoot(foe) {
  if (foe?.held && foe.item) return [foe.item, 'held', 0]
  if (!foe?.loot) return null
  return WILD_VALUABLES[foe.loot] ? [foe.loot, 'money', WILD_VALUABLES[foe.loot]] : [foe.loot, 'bag', 0]
}
/** O nome do item segurado no motor ("Choice Band") como no jogo ('choice-band'). */
export const itemSlug = (name) => String(name ?? '').toLowerCase().replace(/['’.]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')
/**
 * Black City / White Forest (Black & White): em Unova, uma vez por corrida, um lugar especial pelo jogo da corrida
 * (semente par: Black City, uma batalha de treinador forte que paga BLACK_MONEY vezes o dinheiro; semente ímpar: White
 * Forest, um selvagem raro de outra região com mais chance de shiny). Igual ao app.
 */
export const BW_FLOOR = 12
export const BW_CHANCE = 0.18
export const BW_LEVELS = 3
export const BLACK_MONEY = 3
export const WHITE_SHINY = 4
export const blackWhiteOf = (run) => ((run.seed ?? 0) % 2 === 0 ? 'black' : 'white')
/**
 * A Battle Frontier (Emerald, Platinum, HeartGold/SoulSilver): em Hoenn, Sinnoh e Johto, às vezes um treinador da rota
 * vira um desafio de um prédio: Arcade (a roleta muda a batalha), Palace (seus Pokémon agem sozinhos), Pyramid (no
 * escuro, e sempre acha um item) ou Pike (3 portas: cura, item ou uma batalha mais forte). Igual ao app.
 */
export const FRONTIER_REGIONS = ['Hoenn', 'Sinnoh', 'Johto']
export const FRONTIER_FLOOR = 18
export const FRONTIER_CHANCE = 0.16
export const FRONTIER = ['arcade', 'palace', 'pyramid', 'pike']
export const ARCADE = ['weak', 'strong', 'heal', 'jackpot', 'sun', 'rain', 'sand', 'snow']
export const PYRAMID_ITEMS = ['max-potion', 'revive', 'ultra-ball', 'rare-candy', 'leftovers', 'life-orb', 'focus-sash', 'bottle-cap']
export const PIKE_LEVELS = 3
/** O que tem atrás de cada porta do Pike (o sorteio vem da semente e do andar: a mesma corrida, as mesmas portas). */
const PIKE_ORDERS = [['heal', 'item', 'battle'], ['heal', 'battle', 'item'], ['item', 'heal', 'battle'], ['item', 'battle', 'heal'], ['battle', 'heal', 'item'], ['battle', 'item', 'heal']]
/** As três portas: uma cura, um item e uma luta, em ordem sorteada. */
export const pikeDoors = (run) => PIKE_ORDERS[Math.floor(followRoll(run, 2246822519) * PIKE_ORDERS.length)]
/** Abre a porta i do Pike: cura o time, ganha um item ou enfrenta o treinador (mais forte). null se não dá. */
export function pikeDoor(run, data, i) {
  const pike = run.pending?.pike
  if (!pike || !(i >= 0 && i < 3)) return null
  const door = pikeDoors(run)[i]
  const out = { ...run, pending: null }
  if (door === 'battle') {
    out.encounter = { ...pike.enc, frontier: 'pike', foes: pike.enc.foes.map((f) => ({ ...f, level: f.level + PIKE_LEVELS })) }
    return out
  }
  if (door === 'heal') out.team = run.team.map((m) => ({ ...m, hp: 1, status: undefined }))
  const item = door === 'item' ? PYRAMID_ITEMS[Math.floor(followRoll(run, 3266489917 + i) * PYRAMID_ITEMS.length)] : null
  if (item) giveItem(out, item)
  out.pending = { event: { kind: 'pike', door, ...(item ? { item } : {}) } }
  return out
}
/**
 * Funfest Missions (Black 2 / White 2): na cidade, uma missão rápida com prazo: capturar FUNFEST_NEED.catch do tipo,
 * derrotar FUNFEST_NEED.defeat do tipo ou vencer FUNFEST_NEED.trainers treinadores em FUNFEST_FLOORS andares. Cumprida,
 * dinheiro e um item; passando do prazo, acaba. Uma por cidade. Igual ao app.
 */
export const FUNFEST_FLOORS = 6
export const FUNFEST_NEED = { catch: 2, defeat: 4, trainers: 3 }
export const FUNFEST_MONEY = 700
export const FUNFEST_TYPES = ['normal', 'fire', 'water', 'grass', 'electric', 'bug', 'flying', 'poison', 'ground', 'rock', 'psychic', 'fighting']
export function funfestOffer(data, run) {
  if (!run.town || run.town.funfest || run.funfest || run.encounter || run.pending || inLeague(data, run)) return null
  const kinds = Object.keys(FUNFEST_NEED)
  const kind = kinds[Math.floor(townRoll(run, 1597334677) * kinds.length)]
  const type = kind === 'trainers' ? '' : FUNFEST_TYPES[Math.floor(townRoll(run, 2654435761) * FUNFEST_TYPES.length)]
  return { kind, type, need: FUNFEST_NEED[kind], floors: FUNFEST_FLOORS }
}
export function acceptFunfest(run, data) {
  const offer = funfestOffer(data, run)
  if (!offer) return null
  return { ...run, town: { ...run.town, funfest: true }, funfest: { kind: offer.kind, type: offer.type, need: offer.need, done: 0, until: run.floor + offer.floors } }
}
/**
 * Pokémon Sombrios (Colosseum / XD): em Orre, os treinadores às vezes usam um Pokémon Sombrio (a aura roxa). Vencendo,
 * você o rouba com a Snag Machine (ele vem para o time). Sombrio, ele não ganha XP: guarda; depois de SHADOW_PURIFY
 * vitórias lutando, ele é purificado e recebe todo o XP guardado. Igual ao app.
 */
export const SHADOW_REGIONS = ['Orre']
export const SHADOW_CHANCE = 0.45
export const SHADOW_PURIFY = 5
/**
 * Pokémon Dominante (Totem, Sun/Moon): em Alola, o desafio de cada Capitão (os Kahunas não) é contra o Totem: o último
 * Pokémon dele, TOTEM_LEVELS níveis acima, maior, com a aura (TOTEM_BOOST a mais em tudo), e ele chama um aliado (o
 * penúltimo do time luta junto, em dupla quando dá). Igual ao app.
 */
export const TOTEM_REGIONS = ['Alola']
export const KAHUNAS = ['Hala', 'Olivia', 'Nanu', 'Hapu']
export const TOTEM_LEVELS = 2
export const TOTEM_BOOST = 0.2
/**
 * Ultra Beasts (Ultra Sun / Ultra Moon): em Alola, às vezes um Ultra Wormhole se abre no lugar do selvagem e sai uma
 * Ultra Beast (ULTRA_LEVELS níveis acima). Quem não tem, ganha BEAST_BALLS Beast Balls (5× nas Ultra Beasts, quase nada
 * nos outros). Igual ao app.
 */
export const ULTRA_BEASTS = [793, 794, 795, 796, 797, 798, 799, 803, 804, 805, 806]
export const ULTRA_REGIONS = ['Alola']
export const ULTRA_FLOOR = 15
export const ULTRA_CHANCE = 0.07
export const ULTRA_LEVELS = 4
export const BEAST_BALLS = 3
/** Aceita o ovo misterioso. */
export function takeMysteryEgg(run, data) {
  const id = mysteryEgg(data, run)
  if (id == null) return run
  return { ...run, town: { ...run.town, egg: true }, eggs: [...(run.eggs ?? []), { id, left: EGG_BATTLES, mystery: true }], gifted: (run.gifted ?? 0) + 1 }
}
/** Recebe o presente k (pick: qual, quando dá para escolher). Ovo vai junto como ovo; sem vaga, vai para o PC. null se não dá. */
/** A chance de o ovo misterioso de Crystal (Odd Egg) chocar shiny (como no jogo, ~14%). */
export const ODD_EGG_SHINY = 0.14
export function takeGift(run, data, k, pick = null) {
  const g = townGifts(data, run).find((x) => x.k === k)
  if (!g) return null
  const id = g.choose ? (g.choose.includes(pick) ? pick : null) : g.id
  if (id == null) return null
  const out = { ...run, team: [...run.team], town: { ...run.town, gifts: [...(run.town.gifts ?? []), k] } }
  const rand = dice(out)
  // O ovo misterioso de Crystal (Odd Egg): um bebê sorteado, às vezes shiny.
  if (g.odd) {
    if (out.team.length >= teamRoom(out)) return null
    const pool = g.odd.filter((x) => data.species[x] && (!run.mono || (speciesOf(data, x)?.[4] ?? []).some((t) => run.mono.includes(t))))
    const baby = pool[Math.floor(rand() * pool.length)]
    out.eggs = [...(out.eggs ?? []), { id: baby, left: EGG_BATTLES, mystery: true, ...(rand() < ODD_EGG_SHINY ? { shiny: true } : {}) }]
    out.gifted = (run.gifted ?? 0) + 1
    return out
  }
  if (g.egg) {
    if (out.team.length >= teamRoom(out)) return null
    out.eggs = [...(out.eggs ?? []), { id, left: EGG_BATTLES }]
    out.gifted = (run.gifted ?? 0) + 1
    return out
  }
  const mon = newMon(id, Math.max(START_LEVEL, foeLevelAt(run.floor)), rand, 15, rand() < SHINY_CHANCE * (run.shinyRate ?? 1))
  if (out.team.length < teamRoom(out)) out.team.push(mon)
  else {
    const pc = pcPut(run, mon)
    if (!pc) return null
    out.pc = pc
  }
  addDex(out, id)
  out.gifted = (run.gifted ?? 0) + 1
  return out
}

/**
 * O Game Corner (Celadon, Goldenrod, Mauville, Veilstone): compra fichas, joga no caça-níqueis e troca as fichas por
 * prêmios de lá (em Celadon, o Porygon; em Goldenrod, o Dratini; em Mauville e Veilstone, TMs). As fichas ficam com
 * você a corrida toda. Igual ao app.
 */
export const CORNER_PACK = 50
export const CORNER_PACK_PRICE = 1000
export const CORNER_SPIN = 3
export const CORNER_REELS = ['7', 'BAR', '🍒', '⚡', '🔵']
/** As chances do caça-níqueis: [resultado, chance, fichas que paga]. Na média, perde um pouco (como nos jogos). */
export const CORNER_PAYS = [['7', 0.005, 100], ['BAR', 0.02, 30], ['🍒', 0.15, 6]]
export const cornerOf = (data, run) => (run.town ? featuresOf(data, run).corner ?? null : null)
export function buyCoins(run, data) {
  if (!cornerOf(data, run) || run.money < CORNER_PACK_PRICE || run.encounter || run.pending) return null
  return { ...run, money: run.money - CORNER_PACK_PRICE, gcCoins: (run.gcCoins ?? 0) + CORNER_PACK }
}
export function spinSlots(run, data) {
  if (!cornerOf(data, run) || (run.gcCoins ?? 0) < CORNER_SPIN || run.encounter || run.pending) return null
  const out = { ...run }
  const rand = dice(out)
  const r = rand()
  let acc = 0
  const hit = CORNER_PAYS.find(([, chance]) => (acc += chance) > r)
  const reels = hit ? [hit[0], hit[0], hit[0]] : (() => { const x = [0, 1, 2].map(() => pickOne(CORNER_REELS, rand)); if (x[0] === x[1] && x[1] === x[2]) x[2] = CORNER_REELS[(CORNER_REELS.indexOf(x[2]) + 1) % CORNER_REELS.length]; return x })()
  out.gcCoins = (run.gcCoins ?? 0) - CORNER_SPIN + (hit ? hit[2] : 0)
  out.slots = { reels, won: hit ? hit[2] : 0 }
  return out
}
/** Troca fichas pelo prêmio (um Pokémon entra no time ou vai para o PC; um TM fica na caixa de TMs). */
export function cornerPrize(run, data, prize) {
  const corner = cornerOf(data, run)
  const row = corner?.prizes.find(([p]) => p === prize)
  if (!row || (run.gcCoins ?? 0) < row[1] || run.encounter || run.pending) return null
  const out = { ...run, team: [...run.team], gcCoins: run.gcCoins - row[1] }
  if (typeof prize === 'string') return { ...out, tms: { ...out.tms, [prize.slice(3)]: (out.tms?.[prize.slice(3)] ?? 0) + 1 } }
  const rand = dice(out)
  const mon = newMon(prize, Math.max(START_LEVEL, foeLevelAt(run.floor) - 2), rand, 0, rand() < SHINY_CHANCE * (run.shinyRate ?? 1))
  if (out.team.length < teamRoom(out)) out.team.push(mon)
  else {
    const pc = pcPut(run, mon)
    if (!pc) return null
    out.pc = pc
  }
  addDex(out, prize)
  return out
}

/** A Department Store (Celadon, Goldenrod, Veilstone): o estoque fixo de lá (pedras, vitaminas, TMs), com os preços de sempre. */
export const storeOf = (data, run) => (run.town ? featuresOf(data, run).store ?? null : null)
export function enterStore(run, data) {
  const store = storeOf(data, run)
  if (!store || run.encounter || run.pending) return run
  return { ...run, pending: { shop: [...store.stock], store: store.name } }
}

/**
 * O Move Reminder e o Move Deleter das cidades (como nos jogos). O Reminder dá uma ficha de Move Reminder por cidade
 * (em Hoenn e Sinnoh ele cobra uma Heart Scale: HEART_SCALE de dinheiro); o Deleter faz esquecer um golpe, até uma MO.
 * Em Galar e em Paldea, todo Centro Pokémon faz os dois. Igual ao app.
 */
export const HEART_SCALE = 300
export function tutorsOf(data, run) {
  if (!run.town) return []
  const region = data.bosses?.[run.boss?.region]?.region
  if ((data.routes?.tutors ?? []).includes(region)) return ['deleter', 'reminder']
  return featuresOf(data, run).tutors ?? []
}
export const reminderCost = (data, run) => (tutorsOf(data, run).includes('heart-scale') ? Math.round(HEART_SCALE * priceScale(run.floor)) : 0)
export function townReminder(run, data) {
  if (!tutorsOf(data, run).includes('reminder') || run.town?.reminded || run.encounter || run.pending) return null
  // Com uma Heart Scale achada no caminho, ele aceita ela no lugar do dinheiro.
  const scale = reminderCost(data, run) > 0 && (run.scales ?? 0) > 0
  const cost = scale ? 0 : reminderCost(data, run)
  if (run.money < cost) return null
  return { ...run, money: run.money - cost, ...(scale ? { scales: run.scales - 1 } : {}), town: { ...run.town, reminded: true }, tokens: { ...run.tokens, 'move-reminder': (run.tokens?.['move-reminder'] ?? 0) + 1 } }
}
/** A Heart Scale dos selvagens: o Luvdisc sempre deixa uma; nas rotas de água, às vezes (SCALE_CHANCE). */
export const SCALE_CHANCE = 0.08
export const SCALE_BIOMES = ['water', 'beach', 'underwater', 'seacave', 'lake']
export const SCALE_MON = 370
/** O Move Deleter: o Pokémon index esquece o golpe slot (fica com pelo menos um). */
export function forgetMove(run, data, index, slot) {
  const mon = run.team[index]
  if (!tutorsOf(data, run).includes('deleter') || !mon || run.encounter || run.pending) return null
  const moves = mon.moves ?? []
  if (moves.length < 2 || slot < 0 || slot >= moves.length) return null
  const team = [...run.team]
  team[index] = { ...mon, moves: moves.filter((_, i) => i !== slot) }
  return { ...run, team }
}

// ------------------------------------------------------------ rodada 14: pesca, árvores, frutas, bicicleta, balsa, hordas e os desafios dos ginásios

/** A balsa dos portos (com o S.S. Ticket): os treinadores a bordo, no cenário do navio, e um prêmio no fim. Igual ao app. */
export const FERRY = { id: 'ferry', name: 'S.S. Ferry', scene: 'ship', prize: 'max-revive' }
/** A balsa sai dos portos e das ilhas. */
export const FERRY_TOWNS = ['port', 'island']

/** As hordas (como em X/Y): a partir do andar HORDE_FLOOR, às vezes vêm HORDE_SIZE iguais, HORDE_LEVELS níveis abaixo. */
export const HORDE_FLOOR = 8
export const HORDE_CHANCE = 0.07
export const HORDE_SIZE = 5
export const HORDE_LEVELS = 5

/** As varas, da pior para a melhor: a Old Rod só traz os comuns, a Good Rod os do meio e a Super Rod os raros. */
export const RODS = ['old-rod', 'good-rod', 'super-rod']
export const rodOf = (run) => RODS.reduce((best, rod, k) => (hasKey(run, rod) ? k : best), -1)
/** Onde dá para pescar: rotas de água, praia e pântano, os lagos e as rotas que têm mar por perto. */
export const FISH_BIOMES = ['water', 'beach', 'swamp', 'lake', 'lakeside', 'seacave', 'waterfall']
function fishPool(data, common, tier) {
  const water = common.filter((p) => (data.species[p.id]?.[4] ?? []).includes('water'))
  const pool = tier <= 0 ? water.filter((p) => p.rate >= 150) : tier === 1 ? water.filter((p) => p.rate >= 60 && p.rate < 225) : water.filter((p) => p.rate <= 90)
  return pool.length ? pool : water
}
const routeAction = (run) => Boolean(run.route && !run.route.town && run.route.options.length >= 1 && !run.encounter && !run.pending)
/**
 * O acampamento (como o curry de Sword/Shield e o sanduíche de Scarlet/Violet): uma vez por rota, cozinha com uma
 * fruta guardada. O curry (Sitrus Berry) cura CURRY_HEAL do HP de quem está de pé, dá um ponto de amizade e
 * CURRY_BOOST a mais em tudo por CAMP_FLOORS andares; o sanduíche (Lum Berry) dá SANDWICH_SHINY× de chance de
 * shiny e SANDWICH_CATCH% a mais na captura pelos mesmos andares. Igual ao app.
 */
export const MEALS = { curry: 'sitrus-berry', sandwich: 'lum-berry' }
export const CAMP_FLOORS = 3
export const CURRY_HEAL = 0.5
export const CURRY_BOOST = 0.05
export const SANDWICH_SHINY = 2
export const SANDWICH_CATCH = 10
/** A refeição kind ainda vale (nos CAMP_FLOORS andares depois de comer). */
export const mealOn = (run, kind) => run?.meal?.kind === kind && run.floor < run.meal.until
/** Quantos andares a refeição ainda vale (0: acabou). */
export const mealLeft = (run) => (run?.meal && run.floor < run.meal.until ? run.meal.until - run.floor : 0)
/** Acampar e cozinhar kind (curry ou sanduíche). null se não dá (já acampou nesta rota, sem a fruta, fora da rota). */
export function campMeal(run, kind) {
  const berry = MEALS[kind]
  const at = (run.stash ?? []).indexOf(berry)
  if (!berry || at < 0 || !routeAction(run) || run.route.town || run.campLeg === (run.leg ?? 1)) return null
  const out = { ...run, stash: run.stash.filter((_, k) => k !== at), campLeg: run.leg ?? 1, meal: { kind, until: run.floor + CAMP_FLOORS } }
  if (kind === 'curry') {
    out.team = run.team.map((m) => ((m.hp ?? 1) > 0 ? { ...m, hp: Math.min(1, round3((m.hp ?? 1) + CURRY_HEAL)), friendship: Math.min(FRIEND_MAX, (m.friendship ?? 0) + 1) } : m))
  }
  return out
}

/** Pescar (uma vez por rota): abre um caminho com um Pokémon de Água; quem vem depende da vara. null se não dá. */
export function fishPath(run, data) {
  const tier = rodOf(run)
  const here = FISH_BIOMES.includes(run.route?.biome) || (!run.dungeon && Boolean(featuresOf(data, run).water))
  if (tier < 0 || !routeAction(run) || !here || run.fishLeg === (run.leg ?? 1)) return null
  return { ...run, fishLeg: run.leg ?? 1, route: { ...run.route, options: [...run.route.options, { kind: 'wild', biome: 'water', fish: tier }] } }
}

/** As árvores (Headbutt e mel, como em Johto e Sinnoh): onde há árvores e quem só cai delas. */
export const TREE_BIOMES = ['forest', 'grass', 'bamboo', 'flowers', 'swamp']
export const TREE_MONS = {
  headbutt: [214, 204, 190, 163, 102, 10, 13, 165, 167, 21, 265, 412],
  honey: [446, 214, 415, 412, 190, 420, 216, 265, 415, 420],
}
export const HONEY_FLOORS = 3
export const HONEY_SHINY = 2
const treeHere = (run) => routeAction(run) && TREE_BIOMES.includes(run.route.biome)
/** Headbutt: sacode a árvore (uma vez por rota) e cai um Pokémon que vive nela. null se não dá. */
export function headbuttPath(run) {
  if (!treeHere(run) || run.headbuttLeg === (run.leg ?? 1)) return null
  return { ...run, headbuttLeg: run.leg ?? 1, route: { ...run.route, options: [...run.route.options, { kind: 'wild', biome: run.route.biome, tree: 'headbutt' }] } }
}
/** Mel: passa mel na árvore (uma vez por rota); HONEY_FLOORS andares depois, um Pokémon raro está lambendo o mel. */
export function slatherHoney(run) {
  if (!treeHere(run) || run.honey || run.honeyLeg === (run.leg ?? 1)) return null
  return { ...run, honeyLeg: run.leg ?? 1, honey: { floor: run.floor } }
}
export const honeyReady = (run) => Boolean(run.honey && run.floor - run.honey.floor >= HONEY_FLOORS)
export function honeyPath(run) {
  if (!honeyReady(run) || !routeAction(run)) return null
  return { ...run, honey: null, route: { ...run.route, options: [...run.route.options, { kind: 'wild', biome: run.route.biome, tree: 'honey' }] } }
}

/** O vaso de frutas (os Berry Pots): planta uma fruta e colhe várias alguns andares depois; com chuva, cresce mais rápido e dá mais. */
export const BERRIES = ['sitrus-berry', 'lum-berry']
export const BERRY_FLOORS = 5
export const BERRY_RAIN_FLOORS = 3
export const BERRY_YIELD = 2
export function plantBerry(run, data) {
  if (!routeAction(run) || run.berry) return null
  const out = { ...run }
  const rand = dice(out)
  const rain = weatherOf(run, shownScene(run, run.route.biome, data), null, data) === 'rain'
  out.berry = { floor: run.floor, item: pickOne(BERRIES, rand), need: rain ? BERRY_RAIN_FLOORS : BERRY_FLOORS, count: BERRY_YIELD + (rain ? 1 : 0) }
  return out
}
export const berryReady = (run) => Boolean(run.berry && run.floor - run.berry.floor >= run.berry.need)
export function harvestBerry(run) {
  if (!berryReady(run) || run.encounter || run.pending) return null
  const out = { ...run, berry: null, harvested: (run.harvested ?? 0) + run.berry.count }
  for (let k = 0; k < run.berry.count; k++) giveItem(out, run.berry.item)
  return out
}

/** A Bicycle: uma vez por rota (duas na Cycling Road), passa um andar sem batalha. Não vale no último andar da rota. */
export const bikeUses = (data, run) => (featuresOf(data, run).cycling ? 2 : 1)
export function bikePath(run, data) {
  if (!hasKey(run, 'bicycle') || !routeAction(run) || run.dungeon || routePos(run) >= ROUTE_LENGTH - 1) return null
  const used = run.bike?.leg === (run.leg ?? 1) ? run.bike.n : 0
  if (used >= bikeUses(data, run) || run.route.options.some((o) => o.kind === 'bike')) return null
  return { ...run, bike: { leg: run.leg ?? 1, n: used + 1 }, route: { ...run.route, options: [...run.route.options, { kind: 'bike' }] } }
}

/**
 * O Poké Radar (vem com a RADAR_BADGES ª insígnia): nas rotas de mato, abre um caminho com o mato balançando. Vencendo
 * ou capturando, a corrente sobe e o próximo do radar é da mesma espécie, com mais chance de shiny (radarShiny) e IVs
 * mais altos (radarIvs). Escolher outro caminho quebra a corrente. Não vale no último andar da rota. Igual ao app.
 */
export const RADAR_BADGES = 3
export const RADAR_MAX = 40
export const RADAR_BIOMES = ['grass', 'forest', 'flowers', 'bamboo', 'swamp', 'wildarea']
export const radarShiny = (chain) => 1 + Math.floor(Math.min(RADAR_MAX, chain?.n ?? 0) / 5)
export const radarIvs = (n = 0) => (n >= 30 ? 31 : n >= 20 ? 25 : n >= 10 ? 20 : 0)
export function radarPath(run) {
  if (!hasKey(run, 'poke-radar') || !routeAction(run) || run.dungeon || !RADAR_BIOMES.includes(run.route.biome) || routePos(run) >= ROUTE_LENGTH - 1) return null
  if (run.route.options.some((o) => o.radar)) return null
  return { ...run, route: { ...run.route, options: [...run.route.options, { kind: 'wild', radar: true, biome: run.route.biome }] } }
}
/**
 * O Hidden Grotto: nas rotas de mato, às vezes um buraco escondido na segunda bifurcação (uma vez por rota). Dentro, um
 * Pokémon com a habilidade oculta (e IVs de pelo menos GROTTO_IVS) ou um item raro. Igual ao app.
 */
export const GROTTO_BIOMES = ['grass', 'forest', 'flowers', 'bamboo', 'swamp']
export const GROTTO_CHANCE = 0.35
export const GROTTO_MON = 0.6
export const GROTTO_IVS = 20
export const GROTTO_ITEMS = ['bottle-cap', 'rare-candy', 'ultra-ball', 'max-potion', 'leftovers', 'focus-sash', 'heart-scale']

/** As fotos da corrida: um álbum com os momentos guardados (o lugar, o Pokémon e o andar). Até PHOTO_MAX. */
export const PHOTO_MAX = 24
export function takePhoto(run, photo) {
  const list = run.photos ?? []
  if (!photo || list.length >= PHOTO_MAX || list.some((p) => p.floor === run.floor && p.kind === photo.kind && p.id === photo.id)) return null
  return { ...run, photos: [...list, { floor: run.floor, scene: run.scene ?? 'grass', ...photo }] }
}
/** A foto que dá para tirar agora: o capturado (ou o ovo que nasceu) e a vitória sobre um chefe. null se não há o que fotografar. */
export function photoNow(run) {
  const p = run.pending
  if (p?.capture) return { kind: p.capture.fossil ? 'fossil' : 'capture', id: p.capture.id, ...(p.capture.shiny ? { shiny: true } : {}) }
  if (p?.beat && p.exp != null) return { kind: p.beat.kind, id: run.team[0]?.id, name: p.beat.name, ...(run.team[0]?.shiny ? { shiny: true } : {}) }
  return null
}

/**
 * Os desafios dos ginásios: antes do líder, um quebra-cabeça só daquele ginásio, inspirado no dos jogos (as lixeiras do
 * Lt. Surge, os teleportes da Sabrina, os ladrilhos giratórios do Giovanni, o gelo do Pryce, a ponte invisível do Morty,
 * as barreiras do Wattson, os Wooloo do Milo, a azeitona da Katy...); sem um nos jogos, um no tema do líder.
 * Obrigatório: o líder só aparece depois de vencer (perdendo, tenta de novo com outro sorteio). Vencendo, um prêmio.
 * Igual ao app.
 */
export const GYM_PUZZLES = {
  normal: 'silhouette', fire: 'quiz', water: 'tiles', grass: 'maze', electric: 'switches', ice: 'slide', fighting: 'memory', poison: 'maze', ground: 'slide',
  flying: 'slide', psychic: 'memory', bug: 'switches', rock: 'tiles', ghost: 'maze', dragon: 'memory', dark: 'silhouette', steel: 'slide', fairy: 'quiz',
}
/** Os labirintos de paredes que não se veem (no desafio pelo tipo, sem um do líder). */
export const PUZZLE_HIDDEN = ['poison', 'ghost']
/** O desafio de cada líder: [mecânica, ajustes, título, o desenho das casas]. Igual ao app. */
export const GYM_CHALLENGES = {
  Brock: ['boulder', { cols: 5, rows: 4, min: 5, max: 10 }, 'As pedras do Ginásio de Pewter', {}],
  Misty: ['arrows', { cols: 6, rows: 5, arrows: 0.3 }, 'As correntezas da piscina da Misty', { floor: '🟦' }],
  'Lt. Surge': ['switches', { cols: 5, rows: 3, left: 5 }, 'As lixeiras do Lt. Surge', {}],
  Erika: ['maze', { cols: 7, rows: 5, density: 0.7 }, 'As árvores do jardim da Erika', { wall: '🌳' }],
  Koga: ['maze', { cols: 7, rows: 5, hidden: true, bumps: 3 }, 'As paredes invisíveis do Koga', {}],
  Sabrina: ['teleport', { rooms: 9, min: 3, max: 6 }, 'Os teleportes da Sabrina', {}],
  Blaine: ['quiz', { topics: ['strong', 'typeOf', 'hasType'] }, 'O quiz do Blaine', {}],
  Giovanni: ['arrows', { cols: 7, rows: 5, arrows: 0.4, min: 6, max: 11 }, 'Os ladrilhos giratórios do Giovanni', {}],
  Falkner: ['slide', { cols: 6, rows: 5, rocks: 9 }, 'As correntes de vento do Falkner', { floor: '☁️' }],
  Bugsy: ['gates', { cols: 6, rows: 5 }, 'Os trilhos de teia do Bugsy', { switch: '🕷️' }],
  Whitney: ['maze', { cols: 6, rows: 5, density: 0.55, slack: 1 }, 'O labirinto de flores da Whitney', { wall: '🌷' }],
  Morty: ['maze', { cols: 6, rows: 6, hidden: true, bumps: 2 }, 'A ponte invisível do Morty', { wall: '🕳️' }],
  Chuck: ['boulder', { cols: 6, rows: 5, min: 8, max: 14 }, 'As pedras da cachoeira do Chuck', {}],
  Jasmine: ['lights', { cols: 4, rows: 4, taps: 4 }, 'As luzes do farol da Jasmine', {}],
  Pryce: ['slide', { cols: 6, rows: 6, rocks: 10, min: 5, max: 8 }, 'O gelo do Pryce', { floor: '🧊' }],
  Clair: ['arrows', { cols: 6, rows: 6, arrows: 0.35, walls: 0.15 }, 'Os ladrilhos-dragão sobre a lava da Clair', { wall: '🌋' }],
  Janine: ['pairs', { pairs: 6, misses: 5 }, 'Os disfarces da Janine', {}],
  Blue: ['quiz', { n: 6, need: 5, topics: ['strong', 'beats', 'typeOf', 'evo'] }, 'A prova final do Blue', {}],
  Roxanne: ['quiz', { topics: ['typeOf', 'hasType', 'dexNo'] }, 'A Escola de Treinadores da Roxanne', {}],
  Brawly: ['maze', { cols: 7, rows: 5, dark: true, slack: 4 }, 'O ginásio escuro do Brawly', {}],
  Wattson: ['gates', { cols: 7, rows: 5 }, 'As barreiras elétricas do Wattson', { switch: '⚡' }],
  Flannery: ['tiles', { cols: 6, rows: 3, holes: 1, extra: 3 }, 'O chão que desaba da Flannery', { done: '🔥', floor: '🟫' }],
  Norman: ['quiz', { topics: ['beats'] }, 'As salas do Norman', {}],
  Winona: ['gates', { cols: 7, rows: 5, switches: 3 }, 'Os portões giratórios da Winona', { switch: '🪶' }],
  'Tate & Liza': ['teleport', { rooms: 7, min: 3, max: 5 }, 'As plataformas de Tate & Liza', {}],
  Wallace: ['tiles', { cols: 5, rows: 4, holes: 2, extra: 2 }, 'O piso de gelo de Sootopolis', { done: '💧', floor: '🧊' }],
  Juan: ['tiles', { cols: 4, rows: 5, holes: 2, extra: 1 }, 'O piso de gelo do Juan', { done: '💧', floor: '🧊' }],
  Roark: ['tiles', { cols: 6, rows: 3, holes: 1, extra: 2 }, 'As lajes da mina do Roark', { done: '🪨', floor: '⬜' }],
  Gardenia: ['memory', { len: 6, syms: 6 }, 'O relógio de flores da Gardenia', {}],
  Fantina: ['quiz', { topics: ['math'] }, 'A matemática da Fantina', {}],
  Maylene: ['memory', { len: 8, syms: 4 }, 'Os sacos de pancada da Maylene', {}],
  Wake: ['gates', { cols: 6, rows: 5, switches: 2 }, 'O nível da água do Wake', { switch: '🌊' }],
  Byron: ['teleport', { rooms: 6, min: 3, max: 5 }, 'Os elevadores do Byron', {}],
  Candice: ['slide', { cols: 5, rows: 6, rocks: 9 }, 'As bolas de neve da Candice', { floor: '❄️', rock: '⛄' }],
  Volkner: ['lights', { cols: 5, rows: 4, taps: 5 }, 'As engrenagens de luz do Volkner', {}],
  Cilan: ['quiz', { topics: ['beats', 'strong'] }, 'O cardápio do Cilan', {}],
  Lenora: ['switches', { cols: 6, rows: 4, left: 6 }, 'Os livros da biblioteca da Lenora', { closed: '📚', hit: '📕' }],
  Burgh: ['maze', { cols: 7, rows: 5, density: 0.65 }, 'As paredes de mel do Burgh', { wall: '🍯' }],
  Elesa: ['gates', { cols: 7, rows: 5, switches: 3 }, 'A montanha-russa da Elesa', { switch: '🎢' }],
  Clay: ['boulder', { cols: 6, rows: 5, min: 6, max: 12 }, 'Os vagões da mina do Clay', { boulder: '🛒' }],
  Skyla: ['arrows', { cols: 6, rows: 6, arrows: 0.3 }, 'Os canhões da Skyla', {}],
  Brycen: ['slide', { cols: 6, rows: 5, rocks: 8, min: 5, max: 8 }, 'O set de filmagem gelado do Brycen', { floor: '🧊' }],
  Drayden: ['memory', { len: 7, syms: 6 }, 'As estátuas de dragão do Drayden', {}],
  Cheren: ['quiz', { topics: ['strong', 'typeOf'] }, 'A aula do Cheren', {}],
  Roxie: ['pairs', { pairs: 6, misses: 6 }, 'O show da Roxie', {}],
  Marlon: ['arrows', { cols: 7, rows: 5, arrows: 0.35 }, 'As ondas do Marlon', { floor: '🟦' }],
  Viola: ['silhouette', { n: 5, need: 4 }, 'As fotos da Viola', {}],
  Grant: ['tiles', { cols: 5, rows: 4, holes: 3, extra: 1 }, 'A parede de escalada do Grant', { done: '🧗', floor: '🟫' }],
  Korrina: ['arrows', { cols: 6, rows: 5, arrows: 0.4 }, 'A pista de patins da Korrina', {}],
  Ramos: ['maze', { cols: 7, rows: 5, density: 0.7, slack: 1 }, 'Os cipós do Ramos', { wall: '🌿' }],
  Clemont: ['quiz', { topics: ['strong', 'typeOf', 'hasType', 'dexNo'] }, 'O quiz do robô do Clemont', {}],
  Valerie: ['teleport', { rooms: 8, min: 3, max: 6 }, 'Os espelhos da Valerie', {}],
  Olympia: ['lights', { cols: 4, rows: 4, taps: 5 }, 'As constelações da Olympia', { on: '⭐' }],
  Wulfric: ['gates', { cols: 6, rows: 6, switches: 2 }, 'As engrenagens de gelo do Wulfric', { switch: '⚙️' }],
  Ilima: ['switches', { cols: 5, rows: 4, left: 6 }, 'As tocas da Verdant Cavern', { closed: '🕳️', hit: '🐾' }],
  Hala: ['quiz', { topics: ['beats', 'strong'], n: 5, need: 4 }, 'O ritual do Kahuna Hala', {}],
  Lana: ['switches', { cols: 6, rows: 3, left: 5 }, 'Os respingos do Brooklet Hill', { closed: '💦', hit: '🐟' }],
  Kiawe: ['memory', { len: 6, syms: 6 }, 'A dança do fogo do Kiawe', {}],
  Mallow: ['pairs', { pairs: 6, misses: 6 }, 'Os ingredientes da Mallow', {}],
  Olivia: ['tiles', { cols: 5, rows: 4, holes: 2, extra: 2 }, 'As ruínas da Olivia', { done: '💎', floor: '⬜' }],
  Molayne: ['lights', { cols: 4, rows: 4, taps: 4 }, 'Os geradores do observatório', {}],
  Sophocles: ['lights', { cols: 5, rows: 4, taps: 4 }, 'Os geradores do Sophocles', {}],
  Nanu: ['maze', { cols: 7, rows: 5, dark: true, slack: 3 }, 'O supermercado escuro do Nanu', {}],
  Mina: ['silhouette', { n: 5, need: 4 }, 'As pinturas da Mina', {}],
  Hapu: ['boulder', { cols: 6, rows: 5, min: 7, max: 13 }, 'As pedras do cânion da Hapu', {}],
  Milo: ['boulder', { cols: 6, rows: 5, min: 6, max: 12 }, 'Os Wooloo do Milo', { boulder: '🐑', target: '🚪' }],
  Nessa: ['gates', { cols: 7, rows: 5, switches: 2 }, 'As comportas da Nessa', { switch: '🚰' }],
  Kabu: ['quiz', { topics: ['beats'], n: 6, need: 5 }, 'O desafio de fogo do Kabu', {}],
  Bea: ['arrows', { cols: 6, rows: 6, arrows: 0.4 }, 'As esteiras da Bea', {}],
  Opal: ['quiz', { topics: ['typeOf', 'hasType', 'strong', 'evo'] }, 'O quiz da Opal', {}],
  Gordie: ['maze', { cols: 7, rows: 5, hidden: true, bumps: 3 }, 'Os buracos do Gordie', { wall: '🕳️' }],
  Piers: ['pairs', { pairs: 6, misses: 5 }, 'O show do Piers', {}],
  Raihan: ['memory', { len: 7, syms: 4 }, 'O clima do Raihan', {}],
  Katy: ['boulder', { cols: 6, rows: 5, min: 6, max: 12 }, 'A azeitona da Katy', { boulder: '🫒', target: '🥅' }],
  Brassius: ['switches', { cols: 6, rows: 4, left: 6 }, 'Os Sunflora escondidos do Brassius', { closed: '🌿', hit: '🌻' }],
  Iono: ['silhouette', { n: 5, need: 4 }, 'Quem apareceu na live da Iono?', {}],
  Kofu: ['memory', { len: 6, syms: 6 }, 'As compras do Kofu', {}],
  Larry: ['quiz', { topics: ['math', 'dexNo'] }, 'O pedido do Larry', {}],
  Ryme: ['memory', { len: 8, syms: 4 }, 'O ritmo da Ryme', {}],
  Tulip: ['silhouette', { n: 6, need: 5 }, 'A sessão de fotos da Tulip', {}],
  Grusha: ['slide', { cols: 5, rows: 6, rocks: 8 }, 'A pista de snowboard do Grusha', { floor: '❄️' }],
  Lian: ['boulder', { cols: 5, rows: 5, min: 6, max: 11 }, 'As pedras de Obsidian', {}],
  Arezu: ['pairs', { pairs: 6, misses: 6 }, 'As flores de Crimson', {}],
  Melli: ['maze', { cols: 6, rows: 5, dark: true, slack: 3 }, 'O vulcão escuro de Cobalt', {}],
  Ingo: ['gates', { cols: 6, rows: 5, switches: 2 }, 'Os trilhos do Ingo', { switch: '🚂' }],
  Gaeric: ['slide', { cols: 6, rows: 6, rocks: 11 }, 'O gelo de Alabaster', { floor: '🧊' }],
  'Miror B.': ['memory', { len: 8, syms: 6 }, 'A dança do Miror B.', {}],
  Dakim: ['boulder', { cols: 6, rows: 4, min: 5, max: 10 }, 'As rochas do Dakim', {}],
  Venus: ['silhouette', { n: 5, need: 4 }, 'O show da Venus', {}],
  Ein: ['lights', { cols: 5, rows: 4, taps: 5 }, 'O laboratório do Ein', {}],
  Nascour: ['quiz', { topics: ['strong', 'beats', 'math'] }, 'O teste do Nascour', {}],
  'Billy Jo': ['arrows', { cols: 6, rows: 5, arrows: 0.35 }, 'As correntezas de Fall City', {}],
  Lavana: ['maze', { cols: 7, rows: 5, density: 0.6, slack: 2 }, 'O vulcão de Summerland', { wall: '🌋' }],
  Clyde: ['slide', { cols: 5, rows: 5, rocks: 7 }, 'O gelo de Wintown', { floor: '🧊' }],
  Garret: ['teleport', { rooms: 7, min: 3, max: 6 }, 'As trilhas de Sekra', {}],
  Heath: ['switches', { cols: 5, rows: 4, left: 5 }, 'Os esconderijos de Pueltown', {}],
  Wendy: ['quiz', { topics: ['typeOf', 'dexNo'] }, 'O teste da Wendy', {}],
  Sven: ['tiles', { cols: 5, rows: 4, holes: 2, extra: 2 }, 'As placas de Boyleland', {}],
  Kincaid: ['gates', { cols: 7, rows: 5, switches: 3 }, 'Os portões do Altru Building', {}],
  'Purple Eyes': ['teleport', { rooms: 8, min: 3, max: 6 }, 'Os portais de Renbow', {}],
  'Blue Eyes': ['memory', { len: 7, syms: 6 }, 'Os símbolos de Mitonga', {}],
  'Red Eyes': ['lights', { cols: 5, rows: 4, taps: 5 }, 'As tochas de Faldera', { on: '🔥' }],
  Munkidori: ['pairs', { pairs: 6, misses: 5 }, 'As maçãs de Apple Hills', {}],
  Okidogi: ['boulder', { cols: 6, rows: 5, min: 7, max: 12 }, 'As pedras do Oni Mountain', {}],
  Fezandipiti: ['maze', { cols: 7, rows: 5, dark: true, slack: 3 }, 'A noite em Kitakami Hall', {}],
  Crispin: ['arrows', { cols: 6, rows: 5, arrows: 0.35 }, 'O desafio do Crispin', {}],
  Lacey: ['quiz', { topics: ['strong', 'typeOf', 'hasType', 'evo'], n: 6, need: 5 }, 'O quiz da Lacey', {}],
  Amarys: ['tiles', { cols: 6, rows: 3, holes: 1, extra: 2 }, 'O cânion da Amarys', {}],
  Drayton: ['memory', { len: 8, syms: 6 }, 'O desafio do Drayton', {}],
  Paxton: ['switches', { cols: 6, rows: 3, left: 5 }, 'Os esconderijos de Three Island', {}],
  Gideon: ['quiz', { topics: ['dexNo', 'evo'] }, 'O teste do Gideon', {}],
  Avery: ['teleport', { rooms: 7, min: 3, max: 5 }, 'O poder psíquico do Avery', {}],
  Klara: ['maze', { cols: 7, rows: 5, hidden: true, bumps: 3 }, 'O pântano da Klara', {}],
  Kubfu: ['boulder', { cols: 6, rows: 5, min: 6, max: 12 }, 'O dojo do Kubfu', {}],
  Regieleki: ['lights', { cols: 4, rows: 4, taps: 5 }, 'As ruínas de Split-Decision', {}],
  Calyrex: ['silhouette', { n: 6, need: 5 }, 'O altar do Calyrex', {}],
  Cissy: ['switches', { cols: 5, rows: 4, left: 5 }, 'Os alvos da Cissy', { closed: '🎯', hit: '💥' }],
  Danny: ['slide', { cols: 6, rows: 5, rocks: 8 }, 'A descida de gelo do Danny', { floor: '🧊' }],
  Rudy: ['memory', { len: 7, syms: 4 }, 'A dança do Rudy', {}],
  Luana: ['quiz', { topics: ['strong', 'beats'] }, 'A dupla da Luana', {}],
}
/** Os ajustes de cada mecânica (o que o líder não muda). */
const PUZZLE_DEFAULTS = {
  quiz: { n: 5, need: 4, topics: ['strong', 'typeOf', 'hasType'] },
  silhouette: { n: 5, need: 4 },
  switches: { cols: 6, rows: 4, left: 7 },
  slide: { cols: 5, rows: 5, rocks: 8, min: 4, max: 7 },
  maze: { cols: 7, rows: 5, density: 0.6, hidden: false, dark: false, slack: 2, bumps: 3 },
  tiles: { cols: 5, rows: 4, holes: 2, extra: 2 },
  memory: { len: 7, syms: 4 },
  teleport: { rooms: 8, min: 3, max: 6, slack: 3 },
  boulder: { cols: 6, rows: 5, walls: 0.18, min: 6, max: 14, slack: 4 },
  arrows: { cols: 6, rows: 5, arrows: 0.3, walls: 0.12, min: 4, max: 9, slack: 2 },
  gates: { cols: 6, rows: 5, walls: 0.12, red: 0.14, blue: 0.14, switches: 2, min: 6, max: 14, slack: 4 },
  lights: { cols: 4, rows: 4, taps: 4, slack: 3 },
  pairs: { pairs: 6, cols: 4, misses: 6 },
}
export const GYM_EDGE_LEVELS = 2
export const PUZZLE_MONEY = 150
/** Quem ganha de quem (atacante → os tipos em que ele é super efetivo): para o quiz. */
export const SUPER_EFFECTIVE = {
  normal: [], fire: ['grass', 'ice', 'bug', 'steel'], water: ['fire', 'ground', 'rock'], grass: ['water', 'ground', 'rock'], electric: ['water', 'flying'],
  ice: ['grass', 'ground', 'flying', 'dragon'], fighting: ['normal', 'ice', 'rock', 'dark', 'steel'], poison: ['grass', 'fairy'], ground: ['fire', 'electric', 'poison', 'rock', 'steel'],
  flying: ['grass', 'fighting', 'bug'], psychic: ['fighting', 'poison'], bug: ['grass', 'psychic', 'dark'], rock: ['fire', 'ice', 'flying', 'bug'], ghost: ['psychic', 'ghost'],
  dragon: ['dragon'], dark: ['psychic', 'ghost'], steel: ['ice', 'rock', 'fairy'], fairy: ['fighting', 'dragon', 'dark'],
}
const TYPES_18 = Object.keys(SUPER_EFFECTIVE)
const randInt = (rand, n) => Math.floor(rand() * n)
const range = (n) => Array.from({ length: n }, (_, i) => i)
/** Embaralha (Fisher–Yates) com o sorteio da corrida. */
function shuffled(list, rand) {
  const out = [...list]
  for (let i = out.length - 1; i > 0; i--) { const j = randInt(rand, i + 1); const t = out[i]; out[i] = out[j]; out[j] = t }
  return out
}
const neighbors = (i, cols, rows) => {
  const x = i % cols, y = Math.floor(i / cols)
  return [y > 0 ? i - cols : -1, x < cols - 1 ? i + 1 : -1, y < rows - 1 ? i + cols : -1, x > 0 ? i - 1 : -1].filter((n) => n >= 0)
}
const DIRS = [[0, -1], [1, 0], [0, 1], [-1, 0]]
/** A casa ao lado na direção d (0 cima, 1 direita, 2 baixo, 3 esquerda), ou -1 fora do tabuleiro. */
function stepDir(i, d, cols, rows) {
  const x = (i % cols) + DIRS[d][0], y = Math.floor(i / cols) + DIRS[d][1]
  return x < 0 || y < 0 || x >= cols || y >= rows ? -1 : y * cols + x
}
/** De que lado fica a casa vizinha (ou -1 se não é vizinha). */
const dirTo = (from, to, cols, rows) => (to < 0 ? -1 : [0, 1, 2, 3].find((d) => stepDir(from, d, cols, rows) === to) ?? -1)
/** Deslizar no gelo: de pos na direção (dx, dy) até bater numa pedra ou na borda; passando pela saída, para nela. */
function slideTo(p, pos, dx, dy) {
  let x = pos % p.cols, y = Math.floor(pos / p.cols)
  for (;;) {
    const nx = x + dx, ny = y + dy
    if (nx < 0 || ny < 0 || nx >= p.cols || ny >= p.rows || p.rocks.includes(ny * p.cols + nx)) break
    x = nx; y = ny
    if (y * p.cols + x === p.goal) break
  }
  return y * p.cols + x
}
/** O menor número de jogadas (busca em largura); -1 se não dá. step(estado) devolve os alcançáveis numa jogada. */
function shortest(start, done, step) {
  const dist = new Map([[start, 0]])
  const queue = [start]
  for (let k = 0; k < queue.length; k++) {
    const at = queue[k]
    if (done(at)) return dist.get(at)
    for (const to of step(at)) if (!dist.has(to)) { dist.set(to, dist.get(at) + 1); queue.push(to) }
  }
  return -1
}
/** Nas setas: anda pela seta até parar (numa casa sem seta, numa parede, na borda, no líder ou voltando ao caminho). */
function ride(p, at) {
  let pos = at
  const seen = [pos]
  while (p.arrows[pos] >= 0 && pos !== p.goal) {
    const to = stepDir(pos, p.arrows[pos], p.cols, p.rows)
    if (to < 0 || p.walls.includes(to) || seen.includes(to)) break
    pos = to
    seen.push(pos)
  }
  return pos
}
/** Nas barreiras: dá para pisar (parede não; a vermelha sobe com a chave em 0, a azul com a chave em 1). */
const gateOpen = (p, i, flag) => !p.walls.includes(i) && !(flag === 0 && p.red.includes(i)) && !(flag === 1 && p.blue.includes(i))
/** Acender: a casa e as vizinhas trocam. */
function flip(on, i, cols, rows) {
  const out = [...on]
  for (const k of [i, ...neighbors(i, cols, rows)]) out[k] = !out[k]
  return out
}
const speciesIds = (data) => Object.keys(data.species).map(Number).filter((id) => id > 0 && id <= 1025).sort((a, b) => a - b)
const typesOf = (data, id) => data.species[id]?.[4] ?? []
function quizQuestion(data, rand, ids, topics) {
  const kind = pickOne(topics, rand)
  if (kind === 'strong') {
    const target = pickOne(TYPES_18.filter((t) => TYPES_18.some((a) => SUPER_EFFECTIVE[a].includes(t))), rand)
    const right = pickOne(TYPES_18.filter((a) => SUPER_EFFECTIVE[a].includes(target)), rand)
    const wrong = shuffled(TYPES_18.filter((a) => !SUPER_EFFECTIVE[a].includes(target)), rand).slice(0, 3)
    const options = shuffled([right, ...wrong], rand)
    return { q: kind, type: target, options, answer: options.indexOf(right) }
  }
  if (kind === 'typeOf') {
    const id = pickOne(ids, rand)
    const types = typesOf(data, id)
    const right = types[0]
    const options = shuffled([right, ...shuffled(TYPES_18.filter((t) => !types.includes(t)), rand).slice(0, 3)], rand)
    return { q: kind, mon: id, options, answer: options.indexOf(right) }
  }
  if (kind === 'beats') {
    // Qual tipo vence este Pokémon (super efetivo contra um dos tipos dele)?
    const id = pickOne(ids, rand)
    const types = typesOf(data, id)
    const good = TYPES_18.filter((a) => types.some((t) => SUPER_EFFECTIVE[a].includes(t)))
    const right = pickOne(good, rand)
    const options = shuffled([right, ...shuffled(TYPES_18.filter((a) => !good.includes(a)), rand).slice(0, 3)], rand)
    return { q: kind, mon: id, options, answer: options.indexOf(right) }
  }
  if (kind === 'math') {
    // A conta da Fantina (Platinum): o resultado entre 4 números.
    const op = pickOne(['+', '-', '×'], rand)
    const a = op === '×' ? 2 + randInt(rand, 8) : 10 + randInt(rand, 40)
    const b = op === '×' ? 2 + randInt(rand, 8) : 2 + randInt(rand, op === '-' ? a - 2 : 40)
    const right = op === '+' ? a + b : op === '-' ? a - b : a * b
    const wrong = shuffled([right - 3, right - 2, right - 1, right + 1, right + 2, right + 3].filter((n) => n >= 0), rand).slice(0, 3)
    const options = shuffled([right, ...wrong], rand)
    return { q: kind, a, b, op, nums: true, options, answer: options.indexOf(right) }
  }
  if (kind === 'dexNo') {
    const id = pickOne(ids, rand)
    const near = ids.filter((x) => x !== id && Math.abs(x - id) <= 40)
    const options = shuffled([id, ...shuffled(near, rand).slice(0, 3)], rand)
    return { q: kind, mon: id, nums: true, options, answer: options.indexOf(id) }
  }
  // evo: em quem ele evolui?
  const from = ids.filter((id) => (data.evolutions[id] ?? []).some((e) => ids.includes(e[0])))
  const id = pickOne(from, rand)
  const into = (data.evolutions[id] ?? []).map((e) => e[0]).filter((x) => ids.includes(x))
  const right = pickOne(into, rand)
  const options = shuffled([right, ...shuffled(ids.filter((x) => x !== id && !into.includes(x)), rand).slice(0, 3)], rand)
  return { q: 'evo', mon: id, options, answer: options.indexOf(right) }
}
/** Venceu o desafio do ginásio desta cidade (o líder já pode ser enfrentado). */
export const gymCleared = (run) => run.gymEdge?.leg === legOf(run) && run.gymEdge?.won === true
/** O líder do ginásio ainda trancado: o desafio dele é obrigatório (vence e o líder aparece). Igual ao app. */
export const gymLocked = (data, run, node) => node?.kind === 'boss' && gymPuzzleOf(data, run) != null
/** O desafio do ginásio de agora ({ type, kind, gym }) ou null: só na cidade de um ginásio, até vencer (obrigatório). */
export function gymPuzzleOf(data, run) {
  if (!run.town || run.dungeon || run.encounter || run.pending || gymCleared(run)) return null
  const boss = bossOf(data, run)
  if (boss?.kind !== 'gym') return null
  const type = leaderType(data, boss)
  const own = GYM_CHALLENGES[boss.name]
  if (own) return { type, kind: own[0], gym: boss.name }
  return GYM_PUZZLES[type] ? { type, kind: GYM_PUZZLES[type], gym: null } : null
}
/** O título do desafio (o do líder ou, sem um, o do tipo). */
export const puzzleTitle = (gym) => GYM_CHALLENGES[gym]?.[2] ?? null
/** Monta o desafio (sempre com solução) e abre a tela dele. */
export function startPuzzle(run, data) {
  const info = gymPuzzleOf(data, run)
  return info ? puzzleOfType(data, run, info.type, info.gym) : null
}
/** O desafio de um líder (gym) ou, sem ele, o do tipo do ginásio (o do líder de agora é o startPuzzle). */
export function puzzleOfType(data, run, type, gym = null) {
  const own = gym ? GYM_CHALLENGES[gym] : null
  const kind = own ? own[0] : GYM_PUZZLES[type]
  if (!kind) return null
  const o = { ...PUZZLE_DEFAULTS[kind], ...(own ? own[1] : kind === 'maze' && PUZZLE_HIDDEN.includes(type) ? { hidden: true } : {}) }
  const out = { ...run, puzzleLeg: legOf(run) }
  const rand = dice(out)
  const p = { kind, type, ...(own ? { gym } : {}), done: false, won: false }
  const cols = o.cols ?? 0, rows = o.rows ?? 0, size = cols * rows
  const start = (rows - 1) * cols + Math.floor(cols / 2), top = Math.floor(cols / 2)
  if (kind === 'quiz') {
    const ids = speciesIds(data)
    Object.assign(p, { qs: range(o.n).map(() => quizQuestion(data, rand, ids, o.topics)), at: 0, right: 0, need: o.need })
  } else if (kind === 'silhouette') {
    const ids = speciesIds(data)
    Object.assign(p, { qs: range(o.n).map(() => { const options = shuffled(ids, rand).slice(0, 4); const right = pickOne(options, rand); return { mon: right, options, answer: options.indexOf(right) } }), at: 0, right: 0, need: o.need })
  } else if (kind === 'switches') {
    const a = randInt(rand, size)
    Object.assign(p, { cols, rows, a, b: pickOne(neighbors(a, cols, rows), rand), open: {}, found: 0, left: o.left })
  } else if (kind === 'slide') {
    Object.assign(p, { cols, rows, pos: start, goal: top, rocks: [], left: 3 })
    // Um caminho de min a max deslizadas, e só uma jogada de sobra.
    for (let k = 0; k < 200; k++) {
      const goal = randInt(rand, cols)
      const rocks = shuffled(range(size).filter((i) => i !== start && i !== goal), rand).slice(0, o.rocks)
      const trial = { ...p, goal, rocks }
      const n = shortest(start, (at) => at === goal, (at) => DIRS.map(([dx, dy]) => slideTo(trial, at, dx, dy)).filter((to) => to !== at))
      if (n >= o.min && n <= o.max) { Object.assign(p, { goal, rocks, left: n + 1 }); break }
    }
  } else if (kind === 'maze') {
    // Um caminho garantido da entrada até o líder; o resto vira parede (as que não se veem, no do Koga e no do Morty;
    // no escuro, só se vê em volta de onde você já passou).
    const goal = top
    const seen = new Set([start])
    const walk = (at) => {
      if (at === goal) return [at]
      for (const to of shuffled(neighbors(at, cols, rows), rand)) {
        if (seen.has(to)) continue
        seen.add(to)
        const rest = walk(to)
        if (rest) return [at, ...rest]
      }
      return null
    }
    const path = walk(start)
    const walls = range(size).filter((i) => !path.includes(i) && rand() < o.density)
    const n = shortest(start, (at) => at === goal, (at) => neighbors(at, cols, rows).filter((to) => !walls.includes(to)))
    Object.assign(p, { cols, rows, pos: start, goal, walls, seen: [], hidden: Boolean(o.hidden), ...(o.dark ? { dark: true, trail: [start] } : {}), left: o.hidden ? o.bumps : n + o.slack })
  } else if (kind === 'tiles') {
    // Com buracos (onde não dá para pisar): um caminho que passa por todas as lajes existe sempre (procurado antes de
    // mostrar); você tem de achar um.
    const from = (rows - 1) * cols
    for (let tries = 0; tries < 200 && p.cols == null; tries++) {
      const holes = shuffled(range(size).filter((i) => i !== from), rand).slice(0, o.holes + randInt(rand, o.extra))
      const free = size - holes.length
      const seen = new Set([from])
      // Busca em profundidade por um caminho que passa por todas as lajes (poucas: é rápido).
      const tour = (at) => {
        if (seen.size === free) return true
        for (const to of neighbors(at, cols, rows)) {
          if (holes.includes(to) || seen.has(to)) continue
          seen.add(to)
          if (tour(to)) return true
          seen.delete(to)
        }
        return false
      }
      if (tour(from)) Object.assign(p, { cols, rows, pos: from, visited: [from], holes })
    }
    if (p.cols == null) Object.assign(p, { cols, rows, pos: from, visited: [from], holes: [] })
  } else if (kind === 'memory') {
    Object.assign(p, { seq: range(o.len).map(() => randInt(rand, o.syms)), syms: o.syms, shown: true, at: 0 })
  } else if (kind === 'teleport') {
    // Salas com 4 plataformas, cada uma leva para outra sala; o líder está na última. Já usada, mostra o destino.
    const rooms = o.rooms
    let warps = null, n = -1
    for (let tries = 0; tries < 300; tries++) {
      const trial = range(rooms * 4).map((k) => { const d = randInt(rand, rooms - 1); return d >= Math.floor(k / 4) ? d + 1 : d })
      n = shortest(0, (r) => r === rooms - 1, (r) => [0, 1, 2, 3].map((k) => trial[r * 4 + k]))
      if (n >= o.min && n <= o.max) { warps = trial; break }
    }
    if (!warps) { warps = range(rooms * 4).map((k) => (k % 4 === 0 ? Math.min(rooms - 1, Math.floor(k / 4) + 1) : 0)); n = rooms - 1 }
    Object.assign(p, { cols: 2, rows: 2, rooms, room: 0, goal: rooms - 1, warps, known: range(rooms * 4).map(() => -1), left: n + o.slack })
  } else if (kind === 'boulder') {
    // Empurrar a pedra (Strength) até o alvo: você anda até ela e continua na mesma direção.
    const solve = (walls, me, box, goal) => shortest(me * size + box, (s) => s % size === goal, (s) => {
      const at = Math.floor(s / size), b = s % size
      const out2 = []
      for (let d = 0; d < 4; d++) {
        const to = stepDir(at, d, cols, rows)
        if (to < 0 || walls.includes(to)) continue
        if (to !== b) { out2.push(to * size + b); continue }
        const nb = stepDir(b, d, cols, rows)
        if (nb >= 0 && !walls.includes(nb)) out2.push(to * size + nb)
      }
      return out2
    })
    for (let tries = 0; tries < 400 && p.cols == null; tries++) {
      const walls = range(size).filter(() => rand() < o.walls)
      const free = range(size).filter((i) => !walls.includes(i))
      if (free.length < 6) continue
      const [me, box, goal] = shuffled(free, rand).slice(0, 3)
      const n = solve(walls, me, box, goal)
      if (n >= o.min && n <= o.max) Object.assign(p, { cols, rows, walls, pos: me, box, goal, left: n + o.slack })
    }
    if (p.cols == null) Object.assign(p, { cols, rows, walls: [], pos: 2 * cols + 1, box: cols + 1, goal: 1, left: 1 + o.slack })
  } else if (kind === 'arrows') {
    // As setas (os ladrilhos giratórios do Giovanni, os canhões da Skyla): pisou, vai na direção dela até parar.
    const goal = top
    for (let tries = 0; tries < 400 && p.cols == null; tries++) {
      const walls = [], arrows = []
      for (let i = 0; i < size; i++) {
        const r = rand()
        if (i === start || i === goal) arrows.push(-1)
        else if (r < o.walls) { walls.push(i); arrows.push(-1) } else if (r < o.walls + o.arrows) arrows.push(randInt(rand, 4))
        else arrows.push(-1)
      }
      const trial = { cols, rows, goal, walls, arrows }
      const n = shortest(start, (at) => at === goal, (at) => neighbors(at, cols, rows).filter((to) => !walls.includes(to)).map((to) => ride(trial, to)))
      if (n >= o.min && n <= o.max) Object.assign(p, { ...trial, pos: start, left: n + o.slack })
    }
    if (p.cols == null) Object.assign(p, { cols, rows, goal, walls: [], arrows: range(size).map(() => -1), pos: start, left: rows + o.slack })
  } else if (kind === 'gates') {
    // As barreiras (Wattson, Nessa): cada interruptor sobe as vermelhas e desce as azuis, ou o contrário.
    const goal = top
    for (let tries = 0; tries < 500 && p.cols == null; tries++) {
      const walls = [], red = [], blue = []
      for (let i = 0; i < size; i++) {
        const r = rand()
        if (i === start || i === goal) continue
        if (r < o.walls) walls.push(i)
        else if (r < o.walls + o.red) red.push(i)
        else if (r < o.walls + o.red + o.blue) blue.push(i)
      }
      const floor = range(size).filter((i) => i !== start && i !== goal && !walls.includes(i) && !red.includes(i) && !blue.includes(i))
      const switches = shuffled(floor, rand).slice(0, o.switches)
      const trial = { walls, red, blue, switches }
      const moves = (toggle) => (s) => {
        const at = s >> 1, flag = s & 1
        return neighbors(at, cols, rows).filter((to) => gateOpen(trial, to, flag)).map((to) => to * 2 + (toggle && switches.includes(to) ? 1 - flag : flag))
      }
      const n = shortest(start * 2, (s) => s >> 1 === goal, moves(true))
      if (n < o.min || n > o.max || shortest(start * 2, (s) => s >> 1 === goal, moves(false)) !== -1) continue
      Object.assign(p, { cols, rows, goal, ...trial, pos: start, flag: 0, left: n + o.slack })
    }
    if (p.cols == null) Object.assign(p, { cols, rows, goal, walls: [], red: [], blue: [], switches: [], pos: start, flag: 0, left: rows + o.slack })
  } else if (kind === 'lights') {
    // Acender todas (as constelações da Olympia): tocar troca a casa e as vizinhas.
    const sol = shuffled(range(size), rand).slice(0, o.taps)
    let on = range(size).map(() => true)
    for (const i of sol) on = flip(on, i, cols, rows)
    Object.assign(p, { cols, rows, on, sol, left: o.taps + o.slack })
  } else {
    // pairs: os pares de cartas (virando duas de cada vez).
    const ids = shuffled(speciesIds(data), rand).slice(0, o.pairs)
    Object.assign(p, { cols: o.cols, rows: (o.pairs * 2) / o.cols, cards: shuffled([...ids, ...ids], rand), found: [], open: [], left: o.misses })
  }
  out.pending = { puzzle: p }
  return out
}
/** Uma jogada no desafio: i é a casa (ou a resposta) tocada; -1 é "memorizei" (no de memória). */
export function puzzleAct(run, data, i) {
  const p0 = run.pending?.puzzle
  if (!p0 || p0.done) return run
  const p = { ...p0 }
  const end = (won) => { p.done = true; p.won = won }
  // Gastou uma jogada: no fim delas, perdeu.
  const spend = () => { p.left -= 1; if (p.left <= 0) end(false) }
  if (p.kind === 'quiz' || p.kind === 'silhouette') {
    const q = p.qs[p.at]
    if (!q || i < 0 || i >= q.options.length) return run
    p.picked = i
    if (i === q.answer) p.right += 1
    p.at += 1
    if (p.at >= p.qs.length) end(p.right >= (p.need ?? 4))
  } else if (p.kind === 'switches') {
    if (i < 0 || i >= p.cols * p.rows || p.open[i] != null) return run
    const targets = [p.a, p.b].filter((t) => p.open[t] == null)
    if (targets.includes(i)) {
      p.open = { ...p.open, [i]: 'hit' }
      p.found += 1
      if (p.found >= 2) end(true)
    } else {
      const dist = Math.min(...targets.map((t) => Math.abs((t % p.cols) - (i % p.cols)) + Math.abs(Math.floor(t / p.cols) - Math.floor(i / p.cols))))
      p.open = { ...p.open, [i]: dist }
      spend()
    }
  } else if (p.kind === 'slide') {
    if (i < 0 || i >= p.cols * p.rows || i === p.pos) return run
    const dx = (i % p.cols) - (p.pos % p.cols), dy = Math.floor(i / p.cols) - Math.floor(p.pos / p.cols)
    const to = Math.abs(dx) >= Math.abs(dy) ? slideTo(p, p.pos, Math.sign(dx), 0) : slideTo(p, p.pos, 0, Math.sign(dy))
    if (to === p.pos) return run
    p.pos = to
    if (p.pos === p.goal) end(true)
    else spend()
  } else if (p.kind === 'maze') {
    if (!neighbors(p.pos, p.cols, p.rows).includes(i)) return run
    if (p.walls.includes(i)) {
      if (!p.hidden || p.seen.includes(i)) return run
      p.seen = [...p.seen, i]
      spend()
    } else {
      p.pos = i
      if (p.dark && !p.trail.includes(i)) p.trail = [...p.trail, i]
      if (p.pos === p.goal) end(true)
      else if (!p.hidden) spend()
    }
  } else if (p.kind === 'tiles') {
    const holes = p.holes ?? []
    if (!neighbors(p.pos, p.cols, p.rows).includes(i) || holes.includes(i)) return run
    if (p.visited.includes(i)) end(false)
    else {
      p.pos = i
      p.visited = [...p.visited, i]
      if (p.visited.length >= p.cols * p.rows - holes.length) end(true)
      else if (neighbors(i, p.cols, p.rows).every((n) => p.visited.includes(n) || holes.includes(n))) end(false)
    }
  } else if (p.kind === 'memory') {
    if (p.shown) { if (i !== -1) return run; p.shown = false }
    else if (i < 0 || i >= (p.syms ?? 4)) return run
    else if (p.seq[p.at] === i) { p.at += 1; if (p.at >= p.seq.length) end(true) }
    else end(false)
  } else if (p.kind === 'teleport') {
    if (i < 0 || i > 3) return run
    const k = p.room * 4 + i
    p.known = p.known.map((x, j) => (j === k ? p.warps[k] : x))
    p.room = p.warps[k]
    if (p.room === p.goal) end(true)
    else spend()
  } else if (p.kind === 'boulder') {
    const d = dirTo(p.pos, i, p.cols, p.rows)
    if (d < 0 || p.walls.includes(i)) return run
    if (i === p.box) {
      const nb = stepDir(p.box, d, p.cols, p.rows)
      if (nb < 0 || p.walls.includes(nb)) return run
      p.box = nb
    }
    p.pos = i
    if (p.box === p.goal) end(true)
    else spend()
  } else if (p.kind === 'arrows') {
    if (!neighbors(p.pos, p.cols, p.rows).includes(i) || p.walls.includes(i)) return run
    p.pos = ride(p, i)
    if (p.pos === p.goal) end(true)
    else spend()
  } else if (p.kind === 'gates') {
    if (!neighbors(p.pos, p.cols, p.rows).includes(i) || !gateOpen(p, i, p.flag)) return run
    p.pos = i
    if (p.switches.includes(i)) p.flag = 1 - p.flag
    if (p.pos === p.goal) end(true)
    else spend()
  } else if (p.kind === 'lights') {
    if (i < 0 || i >= p.cols * p.rows) return run
    p.on = flip(p.on, i, p.cols, p.rows)
    if (p.on.every(Boolean)) end(true)
    else spend()
  } else if (p.kind === 'pairs') {
    if (i < 0 || i >= p.cards.length || p.found.includes(i) || p.open.includes(i)) return run
    // As duas erradas ficam à mostra até a próxima carta.
    const open = [...(p.open.length >= 2 ? [] : p.open), i]
    p.open = open
    if (open.length === 2) {
      if (p.cards[open[0]] === p.cards[open[1]]) {
        p.found = [...p.found, ...open]
        p.open = []
        if (p.found.length >= p.cards.length) end(true)
      } else spend()
    }
  }
  return { ...run, pending: { ...run.pending, puzzle: p } }
}
/** Sai do desafio (ou desiste dele): guarda se venceu (o líder aparece) e dá o prêmio. */
export function finishPuzzle(run) {
  const p = run.pending?.puzzle
  if (!p) return run
  const won = Boolean(p.done && p.won)
  const money = won ? Math.round(PUZZLE_MONEY * priceScale(run.floor)) : 0
  return { ...run, pending: null, money: run.money + money, gymEdge: { leg: legOf(run), won }, puzzles: (run.puzzles ?? 0) + (won ? 1 : 0) }
}
/**
 * O desafio como a tela mostra: as casas (c: o que tem nela), quantas colunas e o que perguntar. As casas:
 * 'me' você, 'goal' o líder, 'rock' pedra, 'wall' parede (vista), 'floor' chão, 'done' ladrilho pisado, 'closed' lixeira
 * fechada, 'num' vazia (n: a distância até o interruptor), 'hit' interruptor, 'type' (type), 'mon' (mon), 'ans' (n: um
 * número para responder), 'sym' (n), 'dark' (no escuro), 'pad' (n: a sala de destino, ou null), 'boulder', 'target',
 * 'arrow' (n: a direção), 'red' e 'blue' (up: levantada), 'switch', 'on' e 'off' (as luzes), 'back' (carta virada),
 * 'card' (mon, à mostra) e 'pair' (mon, par achado).
 */
export function puzzleView(run) {
  const p = run.pending?.puzzle
  if (!p) return null
  const base = { kind: p.kind, type: p.type, gym: p.gym ?? null, done: p.done, won: p.won }
  const cells = (f) => range(p.cols * p.rows).map(f)
  if (p.kind === 'quiz' || p.kind === 'silhouette') {
    const q = p.qs[Math.min(p.at, p.qs.length - 1)]
    const opts = q.options.map((o) => (q.nums ? { c: 'ans', n: o } : typeof o === 'number' ? { c: 'mon', mon: o } : { c: 'type', type: o }))
    const prompt = p.kind === 'silhouette' ? { q: 'who', mon: q.mon } : { q: q.q, ...(q.type ? { type: q.type } : {}), ...(q.mon ? { mon: q.mon } : {}), ...(q.op ? { a: q.a, b: q.b, op: q.op } : {}) }
    return { ...base, cols: 2, cells: opts, prompt, at: p.at, total: p.qs.length, right: p.right, need: p.need ?? 4 }
  }
  if (p.kind === 'switches') {
    return { ...base, cols: p.cols, left: p.left, found: p.found, cells: cells((i) => (p.open[i] == null ? (p.done && [p.a, p.b].includes(i) ? { c: 'hit' } : { c: 'closed' }) : p.open[i] === 'hit' ? { c: 'hit' } : { c: 'num', n: p.open[i] })) }
  }
  if (p.kind === 'slide') return { ...base, cols: p.cols, left: p.left, cells: cells((i) => ({ c: i === p.pos ? 'me' : i === p.goal ? 'goal' : p.rocks.includes(i) ? 'rock' : 'floor' })) }
  if (p.kind === 'maze') {
    const shown = (i) => p.walls.includes(i) && (!p.hidden || p.seen.includes(i) || p.done)
    const lit = (i) => !p.dark || p.done || i === p.goal || p.trail.some((t) => t === i || neighbors(t, p.cols, p.rows).includes(i))
    return { ...base, cols: p.cols, left: p.left, hidden: p.hidden, dark: Boolean(p.dark), cells: cells((i) => ({ c: i === p.pos ? 'me' : i === p.goal ? 'goal' : !lit(i) ? 'dark' : shown(i) ? 'wall' : 'floor' })) }
  }
  if (p.kind === 'tiles') {
    const holes = p.holes ?? []
    return { ...base, cols: p.cols, left: p.cols * p.rows - holes.length - p.visited.length, cells: cells((i) => ({ c: i === p.pos ? 'me' : holes.includes(i) ? 'wall' : p.visited.includes(i) ? 'done' : 'floor' })) }
  }
  if (p.kind === 'memory') {
    const syms = p.syms ?? 4
    return { ...base, cols: syms === 6 ? 3 : 4, seq: p.shown || p.done ? p.seq : null, at: p.at, total: p.seq.length, cells: range(syms).map((n) => ({ c: 'sym', n })) }
  }
  if (p.kind === 'teleport') {
    return { ...base, cols: 2, left: p.left, room: p.room + 1, rooms: p.rooms, cells: [0, 1, 2, 3].map((k) => ({ c: 'pad', n: p.known[p.room * 4 + k] >= 0 ? p.known[p.room * 4 + k] + 1 : null })) }
  }
  if (p.kind === 'boulder') {
    return { ...base, cols: p.cols, left: p.left, cells: cells((i) => ({ c: i === p.pos ? 'me' : i === p.box ? 'boulder' : i === p.goal ? 'target' : p.walls.includes(i) ? 'wall' : 'floor' })) }
  }
  if (p.kind === 'arrows') {
    return { ...base, cols: p.cols, left: p.left, cells: cells((i) => (i === p.pos ? { c: 'me' } : i === p.goal ? { c: 'goal' } : p.walls.includes(i) ? { c: 'wall' } : p.arrows[i] >= 0 ? { c: 'arrow', n: p.arrows[i] } : { c: 'floor' })) }
  }
  if (p.kind === 'gates') {
    return { ...base, cols: p.cols, left: p.left, cells: cells((i) => (i === p.pos ? { c: 'me' } : i === p.goal ? { c: 'goal' } : p.walls.includes(i) ? { c: 'wall' } : p.red.includes(i) ? { c: 'red', up: p.flag === 0 } : p.blue.includes(i) ? { c: 'blue', up: p.flag === 1 } : p.switches.includes(i) ? { c: 'switch' } : { c: 'floor' })) }
  }
  if (p.kind === 'lights') return { ...base, cols: p.cols, left: p.left, cells: cells((i) => ({ c: p.on[i] ? 'on' : 'off' })) }
  return { ...base, cols: p.cols, left: p.left, cells: p.cards.map((mon, i) => (p.found.includes(i) ? { c: 'pair', mon } : p.open.includes(i) || p.done ? { c: 'card', mon } : { c: 'back' })) }
}

/**
 * A água, em ordem (não dá para pular): da praia (a rota ou a da cidade) para
 * o mar, dele para o fundo do mar e dali para a caverna aquática. Cada um é um
 * lugar de 10 andares com um chefe; vencendo, dá para seguir para o próximo ou voltar.
 */
export const WATER_CHAIN = [['beach', 'Praia', 'beach'], ['sea', 'Mar', 'water'], ['deep', 'Fundo do mar', 'underwater'], ['seacave', 'Caverna aquática', 'seacave']]
/** Numa rota de mar, os primeiros andares são a praia (a água começa por ela); depois, o mar. */
export const SHORE = FORKS[1] + 1
/** Os lugares sem treinadores: só selvagens, e o chefe é um selvagem forte de lá (dá para capturar). */
export const WILD_ONLY = ['water', 'underwater', 'seacave', 'icecave', 'lavacave', 'poisoncave', 'crystal', 'waterfall']
/** A gruta atrás da cachoeira: sobe a queda d'água do Mar com Waterfall (10 andares de selvagens e um chefe forte de lá). */
export const WATERFALL_PLACE = { id: 'waterfall', name: 'Gruta da cachoeira', scene: 'waterfall' }
/** A caverna combina com o lugar em volta: no gelo, de gelo; no pântano, venenosa; no vulcão, de lava; no mar, aquática. */
export const CAVE_OF = { snow: 'icecave', icecave: 'icecave', swamp: 'poisoncave', volcano: 'lavacave', beach: 'seacave', water: 'seacave', underwater: 'seacave' }
const caveScene = (scene, around) => (scene === 'cave' ? CAVE_OF[around] ?? 'cave' : scene)
/** O lugar da água depois deste cenário (null se não tem: a caverna aquática é o fim). */
export function waterNext(scene, reach = WATER_CHAIN.length - 1) {
  const k = WATER_CHAIN.findIndex(([, , s]) => s === scene)
  return k >= 0 && k < Math.min(WATER_CHAIN.length - 1, reach) ? { id: WATER_CHAIN[k + 1][0], name: WATER_CHAIN[k + 1][1], scene: WATER_CHAIN[k + 1][2] } : null
}

/** O nome e o cenário de um lugar (os genéricos, os da água ou os do mapa da região). */
export function placeInfo(data, run, id) {
  if (DUNGEONS[id]) return DUNGEONS[id]
  if (RARE_PLACES[id]) return RARE_PLACES[id]
  if (id === WATERFALL_PLACE.id) return WATERFALL_PLACE
  if (id === FERRY.id) return FERRY
  const water = WATER_CHAIN.find(([w]) => w === id)
  if (water) return { name: water[1], scene: water[2] }
  const info = routeInfo(data, run)
  return [info?.side, ...(info?.towns ?? [])].find((p) => p?.id === id) ?? { name: id, scene: 'cave' }
}

/** Sai do lugar (venceu o chefe ou usou a Escape Rope): volta para o andar em que entrou (na rota ou na cidade). */
function leavePlace(run, out) {
  const start = run.dungeon.entry ?? run.dungeon.start
  out.back = routePos({ ...run, floor: start })
  out.detour = (run.detour ?? 0) + out.floor - start
  out.dungeon = null
}

/**
 * As regiões de lugares que se ligam (a rota seguinte começa num lugar que faz
 * sentido depois da anterior: da caverna não se vai direto para o mar). Grama e
 * cidade se ligam a tudo. Igual ao app.
 */
export const BIOME_ZONES = [
  ['grass', 'flowers', 'forest', 'bamboo', 'swamp', 'city', 'plant', 'ruins', 'temple', 'sky', 'poisoncave'],
  ['beach', 'water', 'underwater', 'swamp', 'grass', 'city', 'seacave'],
  ['mountain', 'cave', 'icecave', 'crystal', 'volcano', 'snow', 'sky', 'temple', 'ruins', 'lavacave'],
  ['desert', 'dunes', 'volcano', 'ruins', 'beach', 'lavacave'],
  ['city', 'sewer', 'tower', 'plant'],
]
export const biomesLinked = (a, b) => !a || a === b || a === 'grass' || a === 'city' || b === 'grass' || b === 'city' || BIOME_ZONES.some((z) => z.includes(a) && z.includes(b))

/**
 * Os lugares com batalha perto das cidades (10 andares e um chefe no fim; depois
 * volta para a cidade). A base da equipe vilã também é um lugar desses (o
 * vilão é o chefe dela). Igual ao app.
 */
export const DUNGEON_LENGTH = 10
/**
 * As cavernas escuras (Mt. Moon, Rock Tunnel, as de gelo, lava, veneno e do mar): cada andar (B1F, B2F...) tem
 * bifurcações. Sem Flash, você não vê o que tem em cada caminho (e o Mapa não ajuda no escuro) e acha menos caminhos;
 * com Flash, enxerga tudo e acha um caminho a mais. Igual ao app.
 */
export const DARK_CAVES = ['cave', 'icecave', 'lavacave', 'poisoncave', 'seacave']
export const darkCave = (run) => Boolean(run?.dungeon && DARK_CAVES.includes(run.dungeon.scene))
/** Os caminhos de um andar da caverna: o de sempre, outro diferente e, com Flash, mais um. */
function caveFork(run, main, wildOnly, biome) {
  const wild = { kind: 'wild', biome }
  const other = main.kind === 'wild' ? (wildOnly || followRoll(run, 1597334677) < 0.35 ? { kind: 'event' } : { kind: 'trainer' }) : wild
  const options = [main, other]
  if (hasHm(run, 'flash')) {
    const extra = [{ kind: 'event' }, ...(wildOnly ? [] : [{ kind: 'trainer' }]), wild].find((o) => !options.some((x) => x.kind === o.kind))
    if (extra) options.push(extra)
  }
  return { floor: run.floor, biome, options }
}
export const DUNGEONS = {
  sewer: { scene: 'sewer', name: 'Esgoto' },
  haunted: { scene: 'tower', name: 'Casa assombrada' },
  cave: { scene: 'cave', name: 'Caverna' },
  plant: { scene: 'plant', name: 'Usina abandonada' },
  ruins: { scene: 'ruins', name: 'Ruínas' },
  mine: { scene: 'crystal', name: 'Mina de cristal' },
  temple: { scene: 'temple', name: 'Templo' },
  icecave: { scene: 'icecave', name: 'Caverna de gelo' },
  volcano: { scene: 'volcano', name: 'Vulcão' },
}
export const DUNGEON_IDS = Object.keys(DUNGEONS)
/**
 * Os lugares raros (como nos jogos): às vezes aparecem numa bifurcação da rota
 * (RARE_PLACE_CHANCE). 10 andares só de selvagens e, no fim, o lendário do
 * lugar (dá para capturar); vencer deixa uma Master Ball. Igual ao app.
 */
export const RARE_PLACE_CHANCE = 0.05
export const RARE_PLACE_REWARD = 'master-ball'
export const RARE_PLACES = {
  'faraway-island': { scene: 'forest', name: 'Faraway Island', legends: [151], mythic: true },
  'navel-rock': { scene: 'mountain', name: 'Navel Rock', legends: [249, 250] },
  'bell-tower': { scene: 'tower', name: 'Bell Tower', legends: [250] },
  'distortion-world': { scene: 'ruins', name: 'Distortion World', legends: [487] },
  'cerulean-cave': { scene: 'crystal', name: 'Cerulean Cave', legends: [150] },
  'liberty-garden': { scene: 'tower', name: 'Liberty Garden', legends: [494], mythic: true },
  'sea-spirit-s-den': { scene: 'seacave', name: "Sea Spirit's Den", legends: [144, 145, 146] },
  'ruins-of-conflict': { scene: 'ruins', name: 'Ruins of Conflict', legends: [785] },
  'crown-shrine': { scene: 'snow', name: 'Crown Shrine', legends: [898] },
  'grasswither-shrine': { scene: 'ruins', name: 'Grasswither Shrine', legends: [1001] },
  'relic-forest': { scene: 'forest', name: 'Relic Forest', legends: [251], mythic: true },
  'hia-valley': { scene: 'mountain', name: 'Hia Valley', legends: [380, 381] },
  'shiver-camp': { scene: 'snow', name: 'Shiver Camp', legends: [491], mythic: true },
  'sophian-island': { scene: 'temple', name: 'Sophian Island', legends: [250] },
  'oni-mountain-summit': { scene: 'mountain', name: 'Oni Mountain Summit', legends: [1017] },
  'area-zero-underdepths': { scene: 'crystal', name: 'Area Zero Underdepths', legends: [1024] },
  'birth-island': { scene: 'ruins', name: 'Birth Island', legends: [386], mythic: true },
  'tower-of-waters': { scene: 'tower', name: 'Tower of Waters', legends: [892] },
  'shamouti-shrine': { scene: 'temple', name: 'Shamouti Shrine', legends: [249, 144, 145, 146] },
  'snowpoint-temple': { scene: 'temple', name: 'Snowpoint Temple', legends: [486] },
}
/** Os lugares raros da região de agora (cada um só aparece na região dele nos jogos). */
export const rarePlacesOf = (data, run) => (data.routes?.rare?.[data.bosses?.[run.boss?.region]?.region] ?? []).filter((id) => RARE_PLACES[id])
export const RARE_PLACE_IDS = Object.keys(RARE_PLACES)
/** O lendário que espera no fim do lugar raro (sempre o mesmo na corrida). */
export const rareLegend = (run, place) => { const l = RARE_PLACES[place]?.legends ?? []; return l.length ? l[((run.seed >>> 0) + run.floor) % l.length] : null }
/**
 * Os lendários que fogem (como nos jogos): um por região, os de lá (os cães lendários em Kanto e Johto, os Latis em
 * Hoenn, Mesprit e Cresselia em Sinnoh, Tornadus e Thundurus em Unova, as aves em Kalos). A partir de ROAM_FLOOR ele
 * anda pela região: a cada andar muda de lugar (uma das ROAM_SPAN cidades à frente, e o mapa mostra onde foi visto).
 * Quando está na rota em que você está, aparece na primeira bifurcação; no primeiro turno (ROAM_TURNS), foge (dormindo
 * ou congelado, não). O HP que você tirou fica (run.roamer.hp) até a próxima vez; derrubado ou capturado, não volta
 * mais nesta região. Igual ao app.
 */
export const ROAMERS = [243, 244, 245, 380, 381, 488]
export const REGION_ROAMERS = { Kanto: [243, 244, 245], Johto: [243, 244, 245], Hoenn: [380, 381], Sinnoh: [481, 488], Hisui: [641, 642, 645, 905], Unova: [641, 642], Kalos: [144, 145, 146] }
export const ROAM_FLOOR = 15
export const ROAM_SPAN = 5
export const ROAM_TURNS = 1
const regionName = (data, run) => data?.bosses?.[run.boss?.region]?.region ?? null
/** O lendário que anda pela região de agora (o mesmo até você derrubar ou capturar). */
export function roamerId(run, data = null) {
  const region = regionName(data, run)
  if (run.roamer?.id != null && (run.roamer.region ?? null) === region) return run.roamer.id
  const list = (REGION_ROAMERS[region] ?? ROAMERS).filter((id) => !data || data.species[id])
  const pool = list.length ? list : ROAMERS
  return pool[(run.seed >>> 0) % pool.length]
}
/** Onde ele foi visto neste andar (a posição da cidade na história da região); null se ainda não anda ou já foi pego. */
export function roamerAt(data, run) {
  const leaders = data?.bosses?.[run.boss?.region]?.leaders
  if (!leaders || run.floor < ROAM_FLOOR || roamerGone(data, run)) return null
  return Math.min(leaders.length - 1, run.boss.step + Math.floor(followRoll(run, 2246822519) * ROAM_SPAN))
}
/** Já derrubado ou capturado (nesta região). */
export const roamerGone = (data, run) => Boolean(run.roamer?.done) && (run.roamer.region ?? null) === regionName(data, run)
/** A cidade onde ele foi visto (o nome dela), para o mapa. */
export function roamerSeen(data, run) {
  const at = roamerAt(data, run)
  if (at == null) return null
  const leaders = data.bosses[run.boss.region].leaders
  return { id: roamerId(run, data), at, here: at === run.boss.step, city: leaders[at].city ?? null }
}
/** O caminho do lendário que foge neste andar (null se ele não está nesta rota). Não gasta o sorteio da corrida. */
export function roamerNode(run, data = null) {
  if (roamerAt(data, run) !== run.boss.step) return null
  const hp = (run.roamer?.region ?? null) === regionName(data, run) ? run.roamer?.hp : null
  return { kind: 'wildboss', legend: roamerId(run, data), roam: true, ...(hp != null && hp < 1 ? { roamHp: hp } : {}) }
}
/** A Dowsing Machine: a chance de apitar numa bifurcação e o que pode estar escondido. Igual ao app. */
export const DOWSE_CHANCE = 0.2
export const DOWSE_ITEMS = ['ultra-ball', 'hyper-potion', 'max-potion', 'revive', 'escape-rope', 'move-tutor', 'heart-scale']
function dowse(run, options) {
  const battles = options.map((o, k) => (isBattleNode(o) && o.kind !== 'boss' ? k : -1)).filter((k) => k >= 0)
  if (options.length < 2 || !battles.length || followRoll(run, 3266489917) >= DOWSE_CHANCE) return
  const k = battles[Math.floor(followRoll(run, 668265263) * battles.length)]
  options[k] = { ...options[k], hidden: DOWSE_ITEMS[Math.floor(followRoll(run, 374761393) * DOWSE_ITEMS.length)] }
}

/**
 * O surto do dia (como nos jogos): uma espécie aparece muito (OUTBREAK_SHARE dos selvagens) nos lugares onde ela vive,
 * com OUTBREAK_SHINY vezes mais chance de shiny. Muda à meia-noite (o dia de quem joga). Igual ao app.
 */
export const OUTBREAK_SHARE = 0.4
export const OUTBREAK_SHINY = 4
export function outbreakOf(data, day) {
  if (day == null) return null
  const list = Object.keys(data.species).map(Number).sort((a, b) => a - b)
    .filter((id) => { const s = data.species[id]; return s[2] === 0 && (s[6]?.length ?? 0) > 0 && devolve(data, id, 1) === id })
  return list.length ? list[(Math.imul(day | 0, 2654435761) >>> 0) % list.length] : null
}

/** O andar do lugar (0 a DUNGEON_LENGTH − 1; o último é o do chefe). */
export const dungeonPos = (run) => (run.dungeon ? run.floor - run.dungeon.start : -1)

/** Nos andares da cidade (fora da Liga): o Poké Mart, o Centro Pokémon, a Creche e os lugares dela; o líder no último. */
export function townHub(data, run) {
  return !run.dungeon && !inLeague(data, run) && routePos(run) >= ROUTE_LENGTH
}

/** Os pontos do mapa (o peso de cada um nas bifurcações). O Centro Pokémon é raro. */
/**
 * Os eventos do andar: todo andar da rota e da cidade sorteia FLOOR_EVENTS caminhos diferentes, cada um com a sua
 * raridade (comum, raro, épico e lendário) e o seu peso (quanto maior, mais aparece). Na cidade, o Poké Mart, o Centro
 * Pokémon e a Creche (onde tem) também são eventos: aparecem bastante, mas não sempre. Na rota, o comerciante
 * ambulante e quem cura (o Centro da rota) são raros. Igual ao app.
 */
export const FLOOR_EVENTS = 3
/**
 * Os eventos em cadeia: um leva ao outro (a cada passo, uma escolha) até acabar; alguns passos são batalhas (vencendo,
 * a cadeia continua). Cada um tem a sua raridade. O andar conta uma vez só. Igual ao app.
 * lost: o Pokémon fugido de um treinador (achou, ele agradece e às vezes quer uma batalha amistosa).
 * tracks: pegadas misteriosas (um selvagem raro, ou uma toca com um Pokémon de habilidade oculta ou um ninho com ovo).
 * treasure: o mapa do tesouro (cavar: o tesouro, um guardião forte ou mais uma pista com um tesouro maior).
 * tourney: o torneio relâmpago da cidade (até TOURNEY_ROUNDS lutas seguidas, sem curar; para quando quiser).
 */
export const CHAINS = {
  lost: { rarity: 'rare', icon: '🐾' },
  tracks: { rarity: 'epic', icon: '👣' },
  treasure: { rarity: 'legendary', icon: '🗺️' },
  tourney: { rarity: 'epic', icon: '🏆' },
  gyarados: { rarity: 'epic', icon: '🔴' },
  kimono: { rarity: 'epic', icon: '👘' },
  weather: { rarity: 'epic', icon: '🌦️' },
  lysandre: { rarity: 'epic', icon: '🔥' },
  silph: { rarity: 'epic', icon: '🚀' },
  galactic: { rarity: 'epic', icon: '🌌' },
  plasma: { rarity: 'epic', icon: '⚪' },
  wormhole: { rarity: 'epic', icon: '🌀' },
  darkest: { rarity: 'epic', icon: '🌑' },
  areazero: { rarity: 'epic', icon: '🕳️' },
  preserve: { rarity: 'epic', icon: '✈️' },
}
/**
 * As cadeias da história de cada jogo (uma vez por corrida, só naquela cidade e naqueles jogos): algumas lutas
 * seguidas (rounds; foes: quem cada treinador usa, wild: selvagens) e, no fim, o lendário (legend; shiny: sempre
 * shiny), um Pokémon de presente (gift) ou um tesouro grande (item: 'big'). Igual ao app.
 * gyarados: o rádio estranho de Mahogany e o Gyarados vermelho do Lake of Rage; kimono: as Kimono Girls de Ecruteak
 * (cinco lutas com as Eeveelutions e o sino do Lugia ou do Ho-Oh); weather: a Equipe Aqua/Magma no Weather Institute
 * (o Castform de presente); lysandre: o laboratório do Lysandre em Lumiose (três lutas e um tesouro); silph: a Team Rocket
 * na Silph Co.; galactic: a Team Galactic e o trio dos lagos; plasma: o Castelo do N (Reshiram ou Zekrom); wormhole: o
 * Ultra Wormhole (uma Ultra Beast); darkest: o Darkest Day (o Eternatus); areazero: os Paradox da Area Zero e o Koraidon
 * ou o Miraidon; preserve: o avião da Skyla até a Nature Preserve (o Haxorus, sempre shiny).
 */
export const STORY_CHAINS = {
  gyarados: { games: ['Gold/Silver', 'Crystal', 'HeartGold/SoulSilver'], city: 'Mahogany Town', rounds: 1, wild: [129], legend: [130], shiny: true },
  kimono: { games: ['HeartGold/SoulSilver'], city: 'Ecruteak City', rounds: 5, foes: [134, 135, 136, 196, 197], legend: [249, 250] },
  weather: { games: ['Ruby/Sapphire', 'Emerald', 'Omega Ruby/Alpha Sapphire'], city: 'Fortree City', rounds: 2, gift: 351 },
  lysandre: { games: ['X/Y'], city: 'Lumiose City', rounds: 3, item: 'big' },
  silph: { games: ['Red/Blue', 'Yellow', 'FireRed/LeafGreen'], city: 'Saffron City', rounds: 3, item: 'big' },
  galactic: { games: ['Diamond/Pearl', 'Platinum', 'Brilliant Diamond/Shining Pearl'], city: 'Veilstone City', rounds: 3, legend: [480, 481, 482] },
  plasma: { games: ['Black/White'], city: 'Opelucid City', rounds: 3, legend: [643, 644] },
  wormhole: { games: ['Sun/Moon', 'Ultra Sun/Ultra Moon'], city: 'Hokulani Observatory', rounds: 2, legend: [793, 794, 795, 796, 797, 798, 799] },
  darkest: { games: ['Sword/Shield'], city: 'Hammerlocke', rounds: 2, legend: [890] },
  areazero: { games: ['Scarlet/Violet'], city: 'Glaseado', rounds: 3, wild: [984, 990, 986, 992, 985, 991], legend: [1007, 1008] },
  preserve: { games: ['Black 2/White 2'], city: 'Mistralton City', rounds: 1, wild: [610], legend: [612], shiny: true },
}
/**
 * O que tem nesta cidade e o que você já usou ([o que, usado]): o Poké Mart e o Centro (uso único), o presente, a troca
 * do morador, a loja de departamentos, o Game Corner, a casa do tutor e a história do jogo. Para o mapa. Igual ao app.
 */
export function cityChecklist(data, run) {
  if (!run.boss) return []
  const f = featuresOf(data, run)
  const used = usedHere(run, true)
  const out = [['mart', used.includes('mart')], ['center', used.includes('center')]]
  if (f.gifts?.length) out.push(['gift', (run.town?.gifts ?? []).length >= f.gifts.length])
  if (f.trade) out.push(['trade', Boolean(run.town?.trade?.done)])
  if (storeOf(data, run)) out.push(['store', false])
  if (cornerOf(data, run)) out.push(['corner', false])
  if (tutorsOf(data, run).length) out.push(['tutor', false])
  const boss = bossOf(data, run)
  for (const [id, c] of Object.entries(STORY_CHAINS)) if (c.games.includes(boss.game) && c.city === boss.city) out.push([`story:${id}`, (run.stories ?? []).includes(id)])
  return out
}
/** As cadeias da história que dão para aparecer aqui (na cidade certa do jogo certo, ainda não feitas na corrida). */
export function storiesHere(data, run) {
  if (!run.boss) return []
  const boss = bossOf(data, run)
  return Object.entries(STORY_CHAINS).filter(([id, c]) => c.games.includes(boss.game) && boss.city === c.city && !(run.stories ?? []).includes(id)).map(([id]) => id)
}
export const TOURNEY_ROUNDS = 3
export const TREASURE_SMALL = ['rare-candy', 'bottle-cap', 'max-potion', 'revive', 'ultra-ball']
export const TREASURE_BIG = ['master-ball', 'ability-patch', 'life-orb', 'leftovers', 'focus-sash']
const CHAIN_OPTIONS = {
  ask: { lost: ['help', 'leave'], tracks: ['follow', 'leave'], treasure: ['follow', 'leave'], tourney: ['enter', 'leave'], gyarados: ['follow', 'leave'], kimono: ['enter', 'leave'], weather: ['enter', 'leave'], lysandre: ['enter', 'leave'], silph: ['enter', 'leave'], galactic: ['enter', 'leave'], plasma: ['enter', 'leave'], wormhole: ['enter', 'leave'], darkest: ['enter', 'leave'], areazero: ['enter', 'leave'], preserve: ['enter', 'leave'] },
  den: ['enter', 'leave'], dig: ['dig', 'leave'], deeper: ['dig', 'leave'], thanks: ['spar', 'leave'], round: ['continue', 'stop'], gauntlet: ['continue', 'stop'], finale: ['enter', 'leave'],
}
/** O passo da cadeia (o que aparece e as escolhas). */
export function chainStep(run, id, step, extra = {}) {
  const options = step === 'ask' ? CHAIN_OPTIONS.ask[id] : CHAIN_OPTIONS[step]
  return { id, step, options, ...extra }
}
/** A batalha de um passo da cadeia (o selvagem, o forte, o guardião ou o treinador). */
function chainBattle(out, data, rand, kind, extra = {}) {
  const biome = out.route?.biome ?? out.scene ?? 'grass'
  const node = kind === 'trainer' ? { kind: 'trainer', biome } : { kind: kind === 'boss' ? 'wildboss' : 'wild', biome, ...(kind === 'rare' ? { rare: true } : {}), shiny: out.shinyRate ?? 1 }
  let enc = regionalEncounter(data, out, encounterFor(data, out.floor + (extra.levels ?? 0), rand, null, kind === 'boss', node))
  if (kind === 'ha') enc = { ...enc, horde: false, foes: [{ ...enc.foes[0], ha: true, minIv: Math.max(enc.foes[0].minIv ?? 0, GROTTO_IVS) }] }
  if (extra.levels && kind === 'trainer') enc = { ...enc, foes: enc.foes.map((f) => ({ ...f, level: f.level + extra.levels })) }
  out.encounter = { ...enc, chain: true, scene: shownScene(out, out.scene ?? biome, data) }
}
/** Acaba a cadeia: o prêmio (o andar conta, se ainda não contou). */
function chainEnd(out, info) {
  if (!out.saga?.paid) out.floor += 1
  out.saga = null
  if (info.item) giveItem(out, info.item)
  if (info.money) out.money += info.money
  out.pending = { event: { kind: 'chain', ...info } }
  return out
}
/** Escolhe a opção k do passo da cadeia. null se não dá. */
export const resolveChain = (run, data, k) => countShiny(run, chainChoice(run, data, k))
function chainChoice(run, data, k) {
  const step = run.pending?.chain
  const option = step?.options?.[k]
  if (!option || !run.saga) return null
  const out = { ...run, pending: null, saga: { ...run.saga } }
  const rand = dice(out)
  const id = step.id
  if (option === 'leave' || option === 'stop') return chainEnd(out, { id, end: option === 'stop' ? 'stopped' : 'left' })
  if (id === 'lost' && step.step === 'ask') { chainBattle(out, data, rand, 'wild'); out.saga.next = 'thanks'; return out }
  if (id === 'lost' && step.step === 'thanks') { chainBattle(out, data, rand, 'trainer', { levels: 2 }); out.saga.next = 'spar'; return out }
  if (id === 'tracks' && step.step === 'ask') {
    if (followRoll(out, 1013904223) < 0.5) { out.pending = { chain: chainStep(out, id, 'den') }; return out }
    chainBattle(out, data, rand, 'rare'); out.saga.next = 'done'; return out
  }
  if (id === 'tracks' && step.step === 'den') {
    if (followRoll(out, 2654435769) < 0.5) { chainBattle(out, data, rand, 'ha'); out.saga.next = 'done'; return out }
    // O ninho: um ovo (com vaga no time) ou, sem vaga, um Rare Candy.
    const pool = MYSTERY_EGGS.filter((x) => data.species[x])
    if (run.team.length < teamRoom(run) && pool.length) {
      const egg = pickOne(pool, rand)
      out.eggs = [...(run.eggs ?? []), { id: egg, left: EGG_BATTLES, mystery: true }]
      return chainEnd(out, { id, end: 'nest', egg })
    }
    return chainEnd(out, { id, end: 'nest', item: 'rare-candy' })
  }
  if (id === 'treasure' && step.step === 'ask') { out.pending = { chain: chainStep(out, id, 'dig') }; return out }
  if (id === 'treasure' && step.step === 'dig') {
    const r = followRoll(out, 3624372251)
    if (r < 0.4) return chainEnd(out, { id, end: 'treasure', item: pickOne(TREASURE_SMALL, rand) })
    if (r < 0.75) { chainBattle(out, data, rand, 'boss', { levels: 3 }); out.saga.next = 'chest'; return out }
    out.pending = { chain: chainStep(out, id, 'deeper') }
    return out
  }
  if (id === 'treasure' && step.step === 'deeper') return chainEnd(out, { id, end: 'bigTreasure', item: pickOne(TREASURE_BIG, rand) })
  // A história: as lutas seguidas e, no fim, o lendário.
  const story = STORY_CHAINS[id]
  if (story && step.step === 'finale') {
    const legend = story.legend[Math.floor(followRoll(out, 2246822519) * story.legend.length)]
    const biome = out.route?.biome ?? out.scene ?? 'grass'
    const enc = encounterFor(data, out.floor + 3, rand, null, true, { kind: 'wildboss', legend, biome, ...(story.shiny ? { forceShiny: true } : {}), shiny: out.shinyRate ?? 1 })
    out.encounter = { ...enc, chain: true, scene: shownScene(out, out.scene ?? biome, data) }
    out.saga.next = 'finale'
    return out
  }
  if (story) {
    const round = (run.saga.round ?? 0) + 1
    chainBattle(out, data, rand, story.wild ? 'wild' : 'trainer', { levels: 2 * (round - 1) })
    // Quem cada um usa (as Eeveelutions das Kimono Girls, os Magikarp do Lake of Rage).
    const pool = story.wild ?? story.foes
    if (pool) out.encounter = { ...out.encounter, horde: false, foes: [{ ...out.encounter.foes[0], id: pool[(round - 1) % pool.length] }] }
    out.saga.round = round
    out.saga.next = 'story'
    return out
  }
  if (id === 'tourney') {
    const round = (run.saga.round ?? 0) + 1
    chainBattle(out, data, rand, 'trainer', { levels: 2 * (round - 1) })
    out.saga.round = round
    out.saga.next = 'round'
    return out
  }
  return null
}
/** Depois da vitória num passo da cadeia: o próximo passo ou o fim (com o prêmio). */
function chainAfterWin(out, data, rand, fled) {
  const chain = out.saga
  out.saga = null
  if (fled || !chain) return null
  const id = chain.id
  const paid = { ...chain, paid: true }
  const end = (info) => {
    if (info.item) giveItem(out, info.item)
    if (info.money) out.money += info.money
    return { end: { id, ...info } }
  }
  if (chain.next === 'thanks') {
    const item = pickOne(ACE_REWARDS, rand)
    giveItem(out, item)
    // Às vezes, o treinador quer uma batalha amistosa para agradecer.
    if (followRoll(out, 1597334677) < 0.4) { out.saga = paid; return { step: chainStep(out, id, 'thanks', { item }) } }
    return { end: { id, end: 'found', item } }
  }
  if (chain.next === 'spar') return end({ end: 'spar', money: Math.round(150 * priceScale(out.floor)) })
  if (chain.next === 'chest') return end({ end: 'bigTreasure', item: pickOne(TREASURE_BIG, rand) })
  const story = STORY_CHAINS[id]
  if (chain.next === 'finale') return end({ end: id })
  if (chain.next === 'story' && story) {
    const round = chain.round ?? 1
    const money = Math.round(120 * round * priceScale(out.floor))
    out.money += money
    if (round < story.rounds) { out.saga = paid; return { step: chainStep(out, id, 'gauntlet', { round, money }) } }
    if (story.legend) { out.saga = paid; return { step: chainStep(out, id, 'finale') } }
    if (story.gift) {
      const mon = newMon(story.gift, Math.max(START_LEVEL, foeLevelAt(out.floor)), rand, 15, rand() < SHINY_CHANCE * (out.shinyRate ?? 1))
      if (out.team.length < teamRoom(out)) out.team = [...out.team, mon]
      else { const pc = pcPut(out, mon); if (pc) out.pc = pc }
      addDex(out, story.gift)
      return { end: { id, end: id, gift: story.gift } }
    }
    return end({ end: id, item: pickOne(TREASURE_BIG, rand) })
  }
  if (chain.next === 'round') {
    const round = chain.round ?? 1
    const money = Math.round(120 * round * priceScale(out.floor))
    if (round >= TOURNEY_ROUNDS) return end({ end: 'champion', money, item: pickOne(TREASURE_BIG, rand) })
    out.money += money
    out.saga = paid
    return { step: chainStep(out, id, 'round', { round, money }) }
  }
  return { end: { id, end: 'tracked' } }
}
/** A chance de, no fim de uma vitória, alguém curar o time todo. */
export const LUCKY_HEAL = 0.01
export const RARITIES = ['common', 'rare', 'epic', 'legendary']
/** A chance de cada caminho do andar ser de cada raridade (o Comum é o resto: 64%). */
export const RARITY_ODDS = { rare: 0.25, epic: 0.1, legendary: 0.01 }
/**
 * Os eventos de cada lugar: [tipo, peso dentro da raridade, raridade]. Primeiro o caminho sorteia a raridade
 * (RARITY_ODDS); depois, dentro dela, o evento pelo peso (os pesos de uma raridade são divididos entre os que dão
 * para aparecer ali). Igual ao app.
 */
export const ROUTE_EVENTS = [
  // COMUM (64%)
  ['wild', 40, 'common'], ['trainer', 35, 'common'], ['event', 20, 'common'],
  ['act:fish', 10, 'common'], ['act:headbutt', 10, 'common'],
  // RARO (25%)
  ['ace', 30, 'rare'], ['trade', 15, 'rare'], ['merchant', 15, 'rare'], ['chain:lost', 15, 'rare'],
  ['center', 10, 'rare'], ['mart', 10, 'rare'], ['act:honey', 10, 'rare'], ['act:berry', 10, 'rare'], ['act:radar', 10, 'rare'],
  ['act:camp', 10, 'rare'], ['act:bike', 10, 'rare'], ['act:cut', 10, 'rare'], ['act:smash', 10, 'rare'], ['act:strength', 10, 'rare'],
  // ÉPICO (10%)
  ['chain:tracks', 30, 'epic'], ['daycare', 25, 'epic'], ['chain:treasure', 20, 'epic'],
  // LENDÁRIO (1%): Mega e Gigantamax 50, o lendário 25, o mítico 10
  ['boss:mega', 50, 'legendary'], ['boss:gmax', 50, 'legendary'], ['boss:legend', 25, 'legendary'], ['boss:mythic', 10, 'legendary'],
]
export const CITY_EVENTS = [
  // COMUM (64%)
  ['mart', 30, 'common'], ['center', 30, 'common'], ['trainer', 25, 'common'], ['wild', 10, 'common'], ['event', 10, 'common'],
  // RARO (25%) — os lugares só onde existem
  ['ace', 25, 'rare'], ['daycare', 20, 'rare'], ['trade', 15, 'rare'], ['merchant', 15, 'rare'],
  ['visit:trade', 15, 'rare'], ['visit:store', 15, 'rare'], ['visit:corner', 15, 'rare'], ['visit:tutor', 15, 'rare'], ['visit:funfest', 15, 'rare'],
  // ÉPICO (10%)
  ['chain:tourney', 40, 'epic'], ['visit:contest', 30, 'epic'], ['visit:egg', 30, 'epic'],
]
/** A raridade de cada caminho (os especiais: o lendário e a missão são lendários; o reide e o Grotto, épicos). */
export function rarityOf(node) {
  if (node?.rarity) return node.rarity
  if (node?.chain) return CHAINS[node.chain]?.rarity ?? 'epic'
  if (node?.legend != null || node?.quest || node?.mythic) return 'legendary'
  if (node?.pick) return 'legendary'
  if (node?.raid || node?.kind === 'grotto' || node?.kind === 'safari' || node?.kind === 'rematch' || node?.roam || node?.kind === 'wildboss') return 'epic'
  if (node?.kind === 'clue' || node?.call || node?.kind === 'dungeon' || node?.plot) return 'rare'
  return ROUTE_EVENTS.find(([k]) => k === node?.kind)?.[2] ?? 'common'
}
/**
 * O Poké Mart e o Centro da cidade, e o vendedor, o comerciante e a cura da rota: aparecem quantas vezes sair no
 * sorteio, mas só dá para usar uma vez em cada cidade (ou rota); usado, não aparece mais nela. Igual ao app.
 */
export const ONCE_EVENTS = ['mart', 'center', 'merchant']
const usedKey = (run, city) => `${legOf(run)}:${city ? 'city' : 'route'}`
/** Os eventos de uma vez só já usados aqui (nesta cidade ou nesta rota). */
export const usedHere = (run, city) => (run.used?.key === usedKey(run, city) ? run.used.kinds : [])
/**
 * As ações da rota como eventos (o que antes ficava no botão AÇÕES): pescar, sacudir a árvore, o mel, o vaso de
 * frutas, o Poké Radar, o acampamento, a bicicleta, Cut, Rock Smash, Strength e virar a tela (o Inkay). Só entram no
 * sorteio quando dá para fazer ali. Igual ao app.
 */
export const ROUTE_ACTS = ['fish', 'headbutt', 'flip', 'honey', 'berry', 'radar', 'camp', 'bike', 'cut', 'smash', 'strength']
/** A rota de teste (com caminhos) para ver se a ação dá para fazer neste andar. */
const actProbe = (run, biome) => ({ ...run, encounter: null, pending: null, route: { floor: run.floor, biome, options: [{ kind: 'trainer' }, { kind: 'trainer' }] } })
/** A ação dá para fazer aqui (neste andar da rota)? */
export function actHere(run, data, act, biome) {
  const p = actProbe(run, biome)
  if (act === 'fish') return Boolean(fishPath(p, data))
  if (act === 'headbutt') return Boolean(headbuttPath(p))
  if (act === 'flip') return !run.flip && flipWaiting(data, run)
  if (act === 'honey') return Boolean(slatherHoney(p) || honeyPath(p))
  if (act === 'berry') return Boolean(plantBerry(p, data) || (berryReady(run) && harvestBerry(p)))
  if (act === 'radar') return Boolean(radarPath(p))
  if (act === 'camp') return Boolean(campMeal(p, 'curry') || campMeal(p, 'sandwich'))
  if (act === 'bike') return Boolean(bikePath(p, data))
  if (act === 'cut') return Boolean(cutPath(p))
  if (act === 'smash') return Boolean(smashPath(p))
  if (act === 'strength') return Boolean(strengthPath(p))
  return false
}
/**
 * Os lugares da cidade como eventos (antes no botão AÇÕES): a troca do morador, a Department Store, o Game Corner, a
 * casa do tutor (Move Deleter e Reminder), a Funfest, o concurso e o ovo misterioso. Os presentes da cidade e o
 * laboratório (com um fóssil) não entram no sorteio: aparecem sempre, como um caminho a mais. Igual ao app.
 */
export const CITY_VISITS = ['trade', 'store', 'corner', 'tutor', 'funfest', 'contest', 'egg', 'gift', 'fossil']
export function visitHere(run, data, place) {
  const p = { ...run, encounter: null, pending: null }
  if (place === 'trade') return Boolean(run.town?.trade && !run.town.trade.done)
  if (place === 'store') return Boolean(storeOf(data, p))
  if (place === 'corner') return Boolean(cornerOf(data, p))
  if (place === 'tutor') return tutorsOf(data, p).length > 0
  if (place === 'funfest') return Boolean(funfestOffer(data, p))
  if (place === 'contest') return contestOpen(p)
  if (place === 'egg') return mysteryEgg(data, p) != null
  if (place === 'gift') return townGifts(data, p).length > 0
  if (place === 'fossil') return fossilReady(data, p) != null
  return false
}
/** Os presentes da cidade e o laboratório (com fóssil): sempre um caminho a mais na cidade, até serem usados. */
function cityExtras(run, data) {
  return ['gift', 'fossil'].filter((place) => visitHere(run, data, place)).map((place) => ({ kind: 'visit', place, rarity: 'epic' }))
}
/** O lugar da cidade em que você está (o evento do andar): o que dá para fazer nele. */
export const visitOf = (run) => run.visiting ?? null
/** Sai do lugar da cidade: o andar conta e vem o próximo. */
export function leaveVisit(run, data) {
  if (!run.visiting || run.encounter || run.pending) return null
  return nextFloor({ ...run, floor: run.floor + 1, visiting: null }, data)
}
/** O básico do andar: nos 2 primeiros andares, só eles; e completam os 3 caminhos quando falta evento. Igual ao app. */
export const BASIC_EVENTS = ['wild', 'trainer', 'event']
/** O peso da história do jogo entre os épicos da cidade (o torneio é 40). */
export const STORY_WEIGHT = 60
/** Sorteia os eventos do andar (sem repetir o tipo): sempre 3. Nos 2 primeiros andares, selvagem, treinador e evento. */
function floorEvents(run, data, rand, city, biome) {
  const early = run.floor <= 2
  // Intimidate em quem vai na frente: os selvagens fogem mais (aparecem menos).
  const scared = INTIMIDATE.includes(leadOf(run)?.id)
  const pool = (city ? CITY_EVENTS : ROUTE_EVENTS)
    .filter(([kind]) => (!early || BASIC_EVENTS.includes(kind)) && (kind !== 'daycare' || !city || daycareHere(data, run)) && !usedHere(run, city).includes(kind) && (kind !== 'chain:tourney' || !(run.tourneys ?? []).includes(run.boss?.region)))
    .filter(([kind]) => (!kind.startsWith('act:') || actHere(run, data, kind.slice(4), biome)) && (!kind.startsWith('visit:') || visitHere(run, data, kind.slice(6))))
    .map(([kind, w, rarity]) => [kind, kind === 'wild' && scared ? w / 2 : w, rarity])
  // A história do jogo (só na cidade dela): épica.
  if (city && !early) for (const id of storiesHere(data, run)) pool.push([`chain:${id}`, STORY_WEIGHT, 'epic'])
  const options = []
  const keyOf = (o) => (o.chain ? `chain:${o.chain}` : o.pick ? `boss:${o.pick}` : o.act ? `act:${o.act}` : o.place ? `visit:${o.place}` : o.kind)
  while (options.length < FLOOR_EVENTS) {
    const left = pool.filter(([kind]) => !options.some((o) => keyOf(o) === kind))
    if (!left.length) break
    // Primeiro a raridade do caminho (Lendário 1%, Épico 10%, Raro 25%, Comum o resto); sem nenhum dela aqui, a de baixo.
    const tierRoll = rand()
    const want = tierRoll < RARITY_ODDS.legendary ? 3 : tierRoll < RARITY_ODDS.legendary + RARITY_ODDS.epic ? 2 : tierRoll < RARITY_ODDS.legendary + RARITY_ODDS.epic + RARITY_ODDS.rare ? 1 : 0
    let tier = []
    for (let k = want; k >= 0 && !tier.length; k--) tier = left.filter(([, , r]) => r === RARITIES[k])
    if (!tier.length) tier = left
    // Dentro da raridade, o peso de cada um.
    let roll = rand() * tier.reduce((sum, [, w]) => sum + w, 0)
    const [kind, , rarity] = tier.find(([, w]) => (roll -= w) < 0) ?? tier[tier.length - 1]
    options.push(kind === 'wild' ? { kind, biome, rarity } : kind.startsWith('chain:') ? { kind: 'chain', chain: kind.slice(6), rarity } : kind.startsWith('boss:') ? { kind: 'wildboss', pick: kind.slice(5), rarity } : kind.startsWith('act:') ? { kind: 'act', act: kind.slice(4), rarity } : kind.startsWith('visit:') ? { kind: 'visit', place: kind.slice(6), rarity } : { kind, rarity })
  }
  // Sempre 3 caminhos: faltando (usou os de uso único...), completa com selvagem, treinador e evento.
  for (const kind of BASIC_EVENTS) {
    if (options.length >= FLOOR_EVENTS) break
    if (!options.some((o) => o.kind === kind)) options.push({ kind, ...(kind === 'wild' ? { biome } : {}), rarity: 'common' })
  }
  // A carta misteriosa: às vezes um dos caminhos vem virado (só dá para saber o que é escolhendo).
  if (!early && options.length >= FLOOR_EVENTS && followRoll(run, 2971215073) < MYSTERY_CARD) {
    const k = Math.floor(followRoll(run, 1103515245) * options.length)
    options[k] = { ...options[k], mystery: true }
  }
  return options
}
/** A chance de um andar ter a carta misteriosa (um caminho virado). Igual ao app. */
export const MYSTERY_CARD = 0.12
const BATTLE_NODES = ['wild', 'trainer', 'ace', 'boss', 'wildboss', 'rematch', 'rival', 'dboss']
export const isBattleNode = (node) => BATTLE_NODES.includes(node?.kind)

/**
 * O que tem no andar. A rota tem ROUTE_LENGTH andares (o último é o chefe
 * dela); depois vem a cidade, com CITY_LENGTH andares (o último é o líder; na
 * Liga, a Elite dos Quatro e o Campeão um atrás do outro). O rival da história pode
 * aparecer em qualquer andar antes do líder. Fora isso, o caminho segue (um
 * ponto só) e só nas bifurcações (FORKS, na rota e na cidade) dá para escolher
 * entre 2 ou 3 caminhos, sempre com uma batalha, ou entrar num lugar: na rota,
 * o lugar no caminho (Mt. Moon...) e o mar depois da praia; na cidade, os
 * lugares dela (esgoto, museu, a praia...). Num lugar não há desvio: 10
 * andares e o chefe; depois, de volta ao andar em que entrou (sem bifurcação).
 */
export function routeOptions(run, data, rand) {
  const boss = bossOf(data, run)
  const inside = Boolean(run.dungeon)
  const city = !inside && townHub(data, run)
  const biome = city ? 'city' : routeBiome(data, run)
  const pos = inside ? dungeonPos(run) : routePos(run)
  const only = (node) => ({ floor: run.floor, biome, ...(city ? { town: true } : {}), options: [node] })
  // Venceu o chefe de um lugar da água: segue para o próximo (o mar depois da praia...) ou volta.
  if (inside && run.dungeon.cleared) {
    const next = waterNext(run.dungeon.scene, waterReach(data, run))
    // No Mar, onde há cachoeira, também dá para subir por ela (com Waterfall) até a gruta atrás dela.
    const fall = run.dungeon.scene === 'water' && hasWaterfall(data, run) && !(run.places ?? []).includes(WATERFALL_PLACE.id) ? [{ kind: 'dungeon', place: WATERFALL_PLACE.id, scene: WATERFALL_PLACE.scene, deeper: true }] : []
    return { floor: run.floor, biome, options: [...(next ? [{ kind: 'dungeon', place: next.id, scene: next.scene, deeper: true }] : []), ...fall, { kind: 'leave' }] }
  }
  // Lugares sem treinadores (mar, fundo do mar, cavernas de gelo, lava, veneno, cristal): só selvagens, e o chefe é um selvagem forte (dá para capturar).
  const wildOnly = inside && (WILD_ONLY.includes(biome) || Boolean(RARE_PLACES[run.dungeon.place]))
  // Num lugar (esgoto, base vilã...): no último andar, o chefe (na base, o vilão).
  // No lugar raro: o lendário do lugar.
  // O lendário do lugar (as aves de Kanto, o Gyarados vermelho do Lake of Rage): o chefe é ele, e dá para capturar.
  const legendHere = inside ? placeLegendOf(data, run, run.dungeon.place) : null
  if (inside && pos >= DUNGEON_LENGTH - 1 && legendHere) return only({ kind: 'wildboss', legend: legendHere.id, placeLegend: true, ...(legendHere.shiny ? { forceShiny: true } : {}) })
  if (inside && pos >= DUNGEON_LENGTH - 1 && RARE_PLACES[run.dungeon.place]) return only({ kind: 'wildboss', legend: rareLegend(run, run.dungeon.place), rare: true, ...(RARE_PLACES[run.dungeon.place].mythic ? { mythic: true } : {}) })
  if (inside && pos >= DUNGEON_LENGTH - 1) return only(wildOnly ? { kind: 'wildboss', area: true } : { kind: run.dungeon.place === 'base' ? 'boss' : 'dboss' })
  // O último andar da cidade: o líder (com a equipe vilã na cidade, primeiro a base dela).
  if (city && pos >= CITY_BOSS) return only(boss.kind === 'villain' ? { kind: 'dungeon', place: 'base', scene: `base-${villainTeam(boss.name)}` } : { kind: 'boss' })
  if (atCity(data, run)) return only({ kind: 'boss' })
  // O último andar da rota: o chefe dela.
  if (!inside && !city && pos === ROUTE_LENGTH - 1) {
    // Na Victory Road de Kanto, o chefe da rota é o Moltres.
    const legend = featuresOf(data, run).routeLegend
    return only(legend != null && data.species[legend] ? { kind: 'wildboss', legend, routeLegend: true } : { kind: 'dboss' })
  }
  // O Snorlax (ou o Sudowoodo) dorme no caminho: com o item, acorda e luta; sem ele, só dando a volta.
  const blocker = !inside && !city && pos === FORKS[0] ? blockerOf(data, run) : null
  if (blocker) {
    return { floor: run.floor, biome, options: [
      { kind: 'wildboss', legend: blocker.id, blocker: blocker.item },
      { kind: 'trainer', around: true },
    ] }
  }
  if (!inside && boss.kind === 'rival') {
    // O rival da história: quantos ainda faltam e quantos andares livres sobram até o líder (sem os chefes).
    const leaders = data.bosses[run.boss.region].leaders
    let pending = 0
    while (run.boss.step + pending < leaders.length && leaders[run.boss.step + pending].kind === 'rival') pending++
    const free = CITY_BOSS - pos - (pos < ROUTE_LENGTH - 1 ? 1 : 0)
    if (free <= pending || (pos >= 2 && rand() < AMBUSH_CHANCE)) return only({ kind: 'boss' })
  }
  // Os selvagens são do lugar (o cenário da batalha é ele). Na base de uma equipe vilã, só capangas.
  const base = biome.startsWith('base-')
  const wild = () => (base ? { kind: 'trainer' } : { kind: 'wild', biome })
  // Só a rota e a cidade se dividem (num lugar, não; nem no andar em que você voltou de um lugar).
  if (inside || !FORKS.includes(pos % ROUTE_LENGTH) || run.back === pos) {
    // O rival te seguiu: aparece de surpresa (uma vez por rota, só no caminho para um ginásio).
    if (!inside && !city && run.floor >= RIVAL_FLOOR && pos >= 2 && !base && boss.kind === 'gym' && run.rivalLeg !== legOf(run) && rivalBoss(data, run) && rand() < RIVAL_CHANCE) {
      return only({ kind: 'rival' })
    }
    // Jessie e James te seguiram: aparecem de surpresa (uma vez por rota, por sorteio).
    if (!inside && !city && run.floor >= RIVAL_FLOOR && pos >= 2 && !base && run.rocketLeg !== legOf(run) && rocketBoss(data, run) && rand() < ROCKET_CHANCE) {
      return only({ kind: 'rival', rocket: true })
    }
    // Evento raro: chuva de meteoros (à noite, Clefairy) ou um Pokémon mítico.
    if (!inside && !city && !base && run.floor >= RARE_FLOOR && rand() < RARE_CHANCE) {
      // (O Pokémon mítico agora é um evento lendário do sorteio.)
      return only({ kind: 'wild', biome, meteor: true })
    }
    if (inside) {
      const r = rand()
      // Intimidate em quem vai na frente: às vezes os selvagens fogem (vem um treinador no lugar).
      // Na caverna escura, o andar se divide (sem Flash, às cegas).
      const one = darkCave(run) ? (node) => caveFork(run, node, wildOnly, biome) : only
      if (r < 0.55 && !base && !wildOnly && INTIMIDATE.includes(leadOf(run)?.id) && rand() < INTIMIDATE_CHANCE) return one({ kind: 'trainer' })
      if (wildOnly) return one(r < 0.9 ? wild() : { kind: 'event' })
      return one(r < 0.55 ? wild() : r < 0.9 || run.floor <= 2 ? { kind: 'trainer' } : { kind: 'event' })
    }
    // Na rota e na cidade, todo andar tem os seus eventos (sem os lugares, que ficam nas bifurcações).
    const events = [...floorEvents(run, data, rand, city, biome), ...(city ? cityExtras(run, data) : [])]
    // A Dowsing Machine apita em qualquer andar.
    dowse(run, events)
    return { floor: run.floor, biome, ...(city ? { town: true } : {}), options: events }
  }
  const options = [...floorEvents(run, data, rand, city, biome), ...(city ? cityExtras(run, data) : [])]
  if (!city) {
    // Na rota para a Liga, o lendário da região espera num dos caminhos.
    if (pos === FORKS[1] && targetOf(data, run).kind === 'elite') {
      const legend = regionLegend(data, run)
      if (legend != null) options[options.length - 1] = { kind: 'wildboss', legend }
    }
    if (pos === FORKS[1] && !options.some((o) => o.legend) && rand() < WILD_BOSS_CHANCE) options[options.length - 1] = { kind: 'wildboss' }
    // A missão do lendário: a pista na primeira ou na última bifurcação (não em toda) e, com as pistas todas, o covil na segunda.
    const quest = !inside && run.floor >= QUEST_FLOOR ? legendQuest(data, run) : null
    if (quest?.id != null && quest.clues < QUEST_CLUES && (pos === FORKS[0] || pos === FORKS[2]) && followRoll(run, 2654435761) < QUEST_CHANCE) options[options.length - 1] = { kind: 'clue', target: quest.id }
    if (quest?.id != null && quest.clues >= QUEST_CLUES && pos === FORKS[1]) options[options.some((o) => o.legend) ? 0 : options.length - 1] = { kind: 'wildboss', legend: quest.id, quest: true, biome: quest.scene }
    // Depois de virar Campeão: o Campeão vencido quer revanche (num dos caminhos da primeira bifurcação).
    if (run.rematch && pos === FORKS[0]) options[options.length - 1] = { kind: 'rematch' }
    // A ligação do Pokégear: a revanche ou o Pokémon raro, na primeira bifurcação.
    const call = !inside && pos === FORKS[0] ? callOf(data, run) : null
    if (call) options.push(call.kind === 'rematch' ? { kind: 'ace', call: 'rematch', caller: call.name } : { kind: 'wild', call: 'rare', caller: call.name })
    // O reide (Galar e Paldea): um caminho a mais na rota, na última bifurcação (uma vez por rota).
    const raid = RAID_REGIONS[regionOf(data, run)]
    if (raid && !inside && pos === FORKS[2] && run.floor >= RAID_FLOOR && run.raidLeg !== legOf(run) && followRoll(run, 2246822519) < RAID_CHANCE) options.push({ kind: 'wildboss', raid, stars: raidStars(run) })
    // O Hidden Grotto: um caminho a mais nas rotas de mato (uma vez por rota).
    if (!inside && pos === FORKS[1] && run.floor >= QUEST_FLOOR && GROTTO_BIOMES.includes(biome) && run.grottoLeg !== legOf(run) && followRoll(run, 1103515245) < GROTTO_CHANCE) options.push({ kind: 'grotto' })
  }
  // Os lugares (enquanto não forem vencidos nesta rota): na cidade, os dela (e a base vilã, se a equipe estiver lá);
  // na rota, o mar (numa rota de praia) e o lugar no caminho (Mt. Moon, Rock Tunnel...).
  const info = routeInfo(data, run)
  const done = run.places ?? []
  const needs = featuresOf(data, run).needs ?? {}
  const add = (place) => { if (place && !done.includes(place.id)) options.push({ kind: 'dungeon', place: place.id, scene: place.scene, ...(needs[place.id] ? { needs: needs[place.id] } : {}) }) }
  if (city) {
    for (const place of info?.towns ?? []) add(place)
    // No porto: a balsa (com o S.S. Ticket), com os treinadores a bordo e um prêmio no fim.
    if (FERRY_TOWNS.includes(featuresOf(data, run).town) && !done.includes(FERRY.id)) options.push({ kind: 'dungeon', place: FERRY.id, scene: FERRY.scene, needs: 'ss-ticket' })
    if (boss.kind === 'villain') options.push({ kind: 'dungeon', place: 'base', scene: `base-${villainTeam(boss.name)}` })
    // O plano da equipe vilã: o capanga dela age nesta cidade.
    const plot = villainPlot(data, run)
    if (plot?.chapter) options.push({ kind: 'trainer', grunt: plot.team, plot: plot.chapter })
  } else {
    // Numa rota de praia, o mar é opcional; numa rota de mar, o fundo do mar.
    const sea = info?.biome === 'water'
    if (pos === FORKS[sea ? 2 : 1]) add(waterNext(biome, waterReach(data, run)))
    if (pos === FORKS[2]) add(info?.side)
    // Às vezes, um lugar raro (como nos jogos).
    if (pos === FORKS[2] && rand() < RARE_PLACE_CHANCE) {
      // Só os da região (Bell Tower em Johto, Cerulean Cave em Kanto...).
      const ids = rarePlacesOf(data, run)
      const roll = rand()
      if (ids.length) { const id = ids[Math.floor(roll * ids.length)]; add({ id, scene: RARE_PLACES[id].scene }) }
    }
    // O Safari: só nas rotas que têm um nos jogos (Safari Zone, Great Marsh), uma vez por rota (no Nuzlocke não tem: um capturado por área).
    const safari = featuresOf(data, run).safari
    if (pos === FORKS[1] && safari && !run.nuzlocke && run.safariLeg !== legOf(run) && safariPool(run, data).length) options.push({ kind: 'safari', name: safari })
    // O lendário que foge (Raikou, Entei, Suicune...): às vezes aparece na primeira bifurcação da rota.
    const roam = roamerNode(run, data)
    if (pos === FORKS[0] && roam) options.push(roam)
  }
  // A Dowsing Machine: às vezes apita, e um dos caminhos com batalha tem um item escondido.
  dowse(run, options)
  return { floor: run.floor, biome, ...(city ? { town: true } : {}), options }
}

/** A cidade da rota (o destino) e a de onde ela começa (null no começo de uma região). Na Liga, as duas são a Liga. */
export function routeCities(data, run) {
  const leaders = data.bosses[run.boss.region].leaders
  const to = targetOf(data, run).city ?? ''
  if (inLeague(data, run)) return { from: to, to }
  let k = run.boss.step - 1
  while (k >= 0 && !CITY_KINDS.includes(leaders[k].kind)) k--
  // No começo da região: a cidade inicial do jogo (Pallet Town, New Bark Town...).
  const game = data.bosses[run.boss.region]
  const start = data.routes?.start?.[game.game] ?? data.routes?.start?.[game.region] ?? null
  return { from: k >= 0 ? leaders[k].city ?? null : start, to }
}

/** O que o treinador forte deixa (sempre): bolas e remédios vão para a Bolsa, os itens de segurar ficam guardados. */
export const ACE_REWARDS = ['great-ball', 'ultra-ball', 'hyper-potion', 'max-potion', 'revive', 'move-tutor', 'escape-rope', ...Object.keys(HELD_BOOST)]
/** Os eventos do mapa. */
export const EVENTS = ['items', 'money', 'berries', 'tutor']
/** Chance de o evento ser uma escolha (CHOICE_EVENTS). */
export const CHOICE_CHANCE = 0.4

/**
 * Escolhe o caminho: batalha (o encontro do andar) ou, sem batalha, o Poké
 * Mart (loja maior), o Centro Pokémon (cura todo mundo, até quem desmaiou) e
 * os eventos (itens, dinheiro, frutas que curam um pouco, ficha de Move Tutor).
 * Os sem batalha também contam como um andar (sem XP nem dinheiro).
 */
/**
 * O contador de shiny da corrida: os que apareceram nas batalhas com selvagens (shinySeen) e os que você pegou
 * (shinyCaught, os ovos que chocaram shiny também). Vai para o resumo, o histórico e o cartão do treinador. Igual ao app.
 */
function countShiny(before, out) {
  const enc = out?.encounter
  if (!enc || enc === before.encounter || !['wild', 'wildboss'].includes(enc.kind)) return out
  const n = (enc.foes ?? []).filter((f) => f.shiny).length
  return n ? { ...out, shinySeen: (before.shinySeen ?? 0) + n } : out
}
export const chooseNode = (run, data, index, clock = null) => countShiny(run, pickNode(run, data, index, clock))
function pickNode(run, data, index, clock = null) {
  let node = run.route?.options?.[index]
  if (!node || run.encounter || run.pending || nodeBlocked(run, node) || gymLocked(data, run, node)) return run
  const out = { ...run, route: null }
  // O Poké Radar: outro caminho quebra a corrente.
  if (run.chain && !node.radar) out.chain = null
  // Entra num lugar (Mt. Moon, esgoto, base vilã, a praia...): 10 andares e o chefe dele; depois volta para o andar em que entrou.
  // Da praia para o mar (e assim por diante), a volta continua sendo para onde você entrou na água.
  if (node.kind === 'dungeon') {
    out.leg = run.leg ?? legOf(run)
    out.dungeon = { place: node.place, scene: node.scene, start: run.floor, ...(run.dungeon ? { entry: run.dungeon.entry ?? run.dungeon.start } : {}) }
    out.route = routeOptions(out, data, dice(out))
    return out
  }
  // Sai da água (depois de vencer o chefe do lugar): de volta para onde entrou.
  if (node.kind === 'leave') {
    if (run.dungeon) leavePlace(run, out)
    out.route = routeOptions(out, data, dice(out))
    return out
  }
  // O reide: uma vez por rota.
  if (node.raid) out.raidLeg = legOf(run)
  // O Hidden Grotto: um Pokémon com a habilidade oculta ou um item raro (sem batalha).
  if (node.kind === 'grotto') {
    out.grottoLeg = legOf(run)
    if (followRoll(run, 2891336453) >= GROTTO_MON) {
      const item = GROTTO_ITEMS[Math.floor(followRoll(run, 1500450271) * GROTTO_ITEMS.length)]
      out.floor += 1
      out.scene = shownScene(run, run.route.biome ?? 'grass', data)
      giveItem(out, item)
      out.pending = { event: { kind: 'grotto', item } }
      return out
    }
    node = { kind: 'wild', grotto: true }
  }
  const rand = dice(out)
  // O item escondido (Dowsing Machine): fica com você quando vencer a batalha desse caminho.
  if (node.hidden) out.dowsed = node.hidden
  if (isBattleNode(node)) {
    // O cenário da batalha: a cidade do ginásio, a Liga (torre) ou o lugar da rota (os selvagens e os treinadores são de lá).
    const city = node.kind === 'boss' && atCity(data, run)
    const scene = node.biome ?? (city ? (bossOf(data, run).kind === 'gym' ? 'city' : 'tower') : run.route.biome ?? 'grass')
    out.scene = scene
    // O surto do dia: só nos lugares onde a espécie vive.
    const burst = clock ? outbreakOf(data, clock.day) : null
    const when = clock ? { night: clock.night, season: clock.season, ...(burst != null && data.species[burst]?.[6]?.includes(scene) ? { outbreak: burst } : {}) } : {}
    // O clima da rota (o mesmo em todos os andares dela) atrai Pokémon diferentes.
    const sky = weatherOf(run, shownScene(run, scene, data), null, data)
    const mist = fieldOf(run, shownScene(run, scene, data), data)
    const roll = () => ({ ...encounterFor(data, out.floor, rand, node.kind === 'boss' ? bossOf(data, out) : null, node.kind === 'wildboss', { ...node, biome: scene, shiny: (run.shinyRate ?? 1) * (mealOn(out, 'sandwich') ? SANDWICH_SHINY : 1) * (node.radar ? radarShiny(run.chain) : 1) * (node.call === 'rare' ? CALL_SHINY : 1), ...when, ...(sky ? { weather: sky } : {}), ...(FIELD_TYPES[mist] ? { field: mist } : {}), ...huntNode(run), ...(SEASON_EVENTS[run.event] ? { event: run.event } : {}) }), scene })
    out.encounter = roll()
    // Nuzlocke (cláusula de repetidos): o primeiro selvagem da área não é de uma linha evolutiva que você já teve.
    if (nuzRule(run, 'dupes') && out.encounter.kind === 'wild' && !areaUsed(run)) {
      const had = new Set(dexOf(run).map((id) => baseForm(data, id)))
      for (let k = 0; k < 8 && out.encounter.foes.every((f) => had.has(baseForm(data, f.id))); k++) out.encounter = roll()
    }
    // O Poké Radar (a espécie da corrente) e o Hidden Grotto (a habilidade oculta): um só, sem horda.
    if (node.radar || node.grotto || node.call === 'rare') {
      const f = out.encounter.foes[0]
      const id = node.radar && run.chain?.id != null && data.species[run.chain.id] ? run.chain.id : f.id
      const minIv = node.grotto ? GROTTO_IVS : node.radar ? radarIvs(run.chain?.n) : CALL_IVS
      out.encounter = { ...out.encounter, horde: false, foes: [{ ...f, id, ...(minIv ? { minIv } : {}), ...(node.grotto ? { ha: true } : {}) }], ...(node.radar ? { radar: true } : node.grotto ? { grotto: true } : { call: 'rare' }) }
    }
    // O Alfa: um selvagem sozinho, maior e mais forte (o sorteio vem da semente e do andar, sem gastar a sequência).
    const one = out.encounter.kind === 'wild' && !out.encounter.horde && out.encounter.foes.length === 1
    if (one && !node.radar && !node.grotto && !node.call && out.floor >= ALPHA_FLOOR && followRoll(out, 2654435761) < ALPHA_CHANCE) {
      const f = out.encounter.foes[0]
      out.encounter = { ...out.encounter, alpha: true, foes: [{ ...f, alpha: true, level: f.level + ALPHA_LEVELS, boost: round3((f.boost ?? 0) + ALPHA_BOOST), minIv: Math.max(f.minIv ?? 0, ALPHA_IVS) }] }
    }
    // A Rotação: um treinador de Unova (o sorteio vem da semente e do andar).
    const enc = out.encounter
    if (enc.kind === 'trainer' && (enc.foes?.length ?? 0) >= 3 && ROTATION_REGIONS.includes(regionOf(data, out)) && out.floor >= ROTATION_FLOOR && followRoll(out, 1103515245) < ROTATION_CHANCE) {
      out.encounter = { ...enc, rotation: true }
    }
    const region = regionOf(data, out)
    // Black City / White Forest (Unova, uma vez por corrida).
    if (region === 'Unova' && !run.blackWhite && !out.encounter.boss && !out.encounter.rotation && out.floor >= BW_FLOOR && followRoll(out, 3266489917) < BW_CHANCE) {
      const e = out.encounter
      if (blackWhiteOf(run) === 'black' && e.kind === 'trainer') {
        out.encounter = { ...e, blackCity: true, foes: e.foes.map((f) => ({ ...f, level: f.level + BW_LEVELS, iv: Math.max(f.iv ?? 0, 25) })) }
        out.blackWhite = 'black'
        out.scene = 'town-metro'
      } else if (blackWhiteOf(run) === 'white' && e.kind === 'wild' && !e.horde) {
        const f = encounterFor(data, out.floor + BW_LEVELS, rand, null, false, { kind: 'wild', rare: true, shiny: WHITE_SHINY }).foes[0]
        out.encounter = { ...e, whiteForest: true, foes: [f] }
        out.blackWhite = 'white'
        out.scene = 'forest'
      }
    }
    // A Battle Frontier (Hoenn, Sinnoh e Johto): um treinador da rota vira o desafio de um dos prédios.
    const fe = out.encounter
    if (FRONTIER_REGIONS.includes(region) && fe.kind === 'trainer' && !fe.rotation && out.floor >= FRONTIER_FLOOR && followRoll(out, 1597334677) < FRONTIER_CHANCE) {
      const facility = FRONTIER[Math.floor(followRoll(out, 2246822519) * FRONTIER.length)]
      if (facility === 'pike') {
        out.encounter = null
        out.pending = { pike: { enc: fe } }
      } else if (facility === 'arcade') {
        const arcade = ARCADE[Math.floor(followRoll(out, 3332679573) * ARCADE.length)]
        const shift = arcade === 'weak' ? -3 : arcade === 'strong' ? 3 : 0
        out.encounter = { ...fe, frontier: 'arcade', arcade, foes: fe.foes.map((f) => ({ ...f, level: Math.max(2, f.level + shift) })), ...(WEATHER_TYPES[arcade] ? { weather: arcade } : {}) }
        if (arcade === 'heal') out.team = out.team.map((m) => ({ ...m, hp: (m.hp ?? 1) > 0 ? 1 : m.hp }))
      } else {
        out.encounter = { ...fe, frontier: facility }
        if (facility === 'pyramid') out.scene = 'cave'
      }
    }
    // O Pokémon Dominante (Alola): o desafio do Capitão.
    const te = out.encounter
    if (te && TOTEM_REGIONS.includes(region) && te.boss?.kind === 'gym' && !KAHUNAS.includes(te.boss.name) && te.foes.length) {
      const ace = te.foes[te.foes.length - 1]
      const ally = te.foes.length >= 2 ? te.foes[te.foes.length - 2] : null
      const totem = { ...ace, totem: true, level: ace.level + TOTEM_LEVELS, boost: round3((ace.boost ?? 0) + TOTEM_BOOST) }
      out.encounter = { ...te, totem: true, foes: ally ? [totem, ally] : [totem], ...(ally ? { pair: true } : {}) }
    }
    // A Ultra Beast (Alola): o Ultra Wormhole no lugar do selvagem.
    const ue = out.encounter
    if (ue && ULTRA_REGIONS.includes(region) && ue.kind === 'wild' && !ue.horde && ue.foes.length === 1 && !ue.alpha && !ue.radar && !ue.grotto && !ue.call && out.floor >= ULTRA_FLOOR && followRoll(out, 2891336453) < ULTRA_CHANCE) {
      const f = ue.foes[0]
      const id = ULTRA_BEASTS[Math.floor(followRoll(out, 1664525) * ULTRA_BEASTS.length)]
      const gift = (out.bag?.['beast-ball'] ?? 0) < BEAST_BALLS
      if (gift) out.bag = { ...out.bag, 'beast-ball': BEAST_BALLS }
      out.encounter = { ...ue, ultra: true, ...(gift ? { beastBalls: BEAST_BALLS } : {}), foes: [{ id, level: f.level + ULTRA_LEVELS, iv: Math.max(f.iv ?? 0, 20), ev: f.ev ?? 0, ultra: true }] }
      out.scene = 'space'
    }
    // Pokémon Sombrios (Orre): um dos Pokémon do treinador.
    const se = out.encounter
    if (se && SHADOW_REGIONS.includes(region) && (se.kind === 'trainer' || se.boss?.kind === 'villain') && out.floor >= 3 && followRoll(out, 4093082899) < SHADOW_CHANCE) {
      const k = se.foes.length - 1
      out.encounter = { ...se, foes: se.foes.map((f, i) => (i === k ? { ...f, shadow: true } : f)) }
    }
    if (!out.encounter) return out
    countHunt(data, out)
    // O capanga do plano da equipe vilã (vencendo, o plano atrasa).
    if (node.plot) out.encounter = { ...out.encounter, plot: node.plot }
    // Cada capítulo do plano atrapalhado: o chefe da equipe vem PLOT_LEVELS nível abaixo.
    const foiled = run.plot?.region === run.boss.region ? run.plot.foiled?.length ?? 0 : 0
    if (node.kind === 'boss' && foiled && out.encounter.boss?.kind === 'villain') {
      out.encounter = { ...out.encounter, foiled, foes: out.encounter.foes.map((f) => ({ ...f, level: Math.max(1, f.level - foiled * PLOT_LEVELS) })) }
    }
    // O lendário do lugar e o que dormia no caminho: vencendo (ou capturando), o lugar ou a rota seguem.
    if (node.placeLegend) out.encounter = { ...out.encounter, placeLegend: true }
    if (node.quest) out.encounter = { ...out.encounter, quest: true }
    if (node.blocker) out.encounter = { ...out.encounter, blocker: true }
    if (node.around) out.blockLeg = legOf(run)
    // A revanche: o Campeão vencido, com o time do andar de agora (e mais forte).
    if (node.kind === 'rematch') {
      const champ = rematchBoss(data, run)
      out.encounter = { ...encounterFor(data, out.floor + REMATCH_FLOORS, rand, champ), kind: 'rematch', scene }
    }
    // O chefe do lugar: um treinador forte do lugar, alguns andares à frente (sempre deixa um item).
    if (node.kind === 'dboss') {
      // No começo ele não é um muro (as primeiras corridas paravam todas no andar 9): só 1 nível acima e poucos Pokémon.
      const early = out.floor < DBOSS_GIMMICK_FLOOR
      out.encounter = { ...encounterFor(data, out.floor + (early ? 1 : 3), rand, null, false, { kind: 'ace', biome: scene, shiny: run.shinyRate ?? 1, ...(early ? { gentle: true } : {}) }), kind: 'dboss', scene }
      const foes = out.encounter.foes.slice(-dbossTeam(out.floor))
      // O mais forte dele usa uma mecânica (Mega, Gigantamax, Tera...), mas só a partir de DBOSS_GIMMICK_FLOOR.
      if (!early) foes[foes.length - 1] = bossGimmick(data, foes[foes.length - 1], rand)
      out.encounter = { ...out.encounter, foes }
    }
    // O rival de surpresa: o time dele no andar de agora (não conta como o da história).
    if (node.kind === 'rival') {
      out.encounter = { ...encounterFor(data, out.floor, rand, node.rocket ? rocketBoss(data, run) : rivalBoss(data, run)), kind: 'rival', scene }
      if (node.rocket) out.rocketLeg = legOf(run)
      else out.rivalLeg = legOf(run)
    }
    // Dupla de treinadores: dois treinadores juntos (os dois times na mesma batalha).
    if (node.kind === 'trainer' && !scene.startsWith('base-') && rand() < DOUBLE_CHANCE) {
      const second = encounterFor(data, out.floor, rand, null, false, { ...node, biome: scene, shiny: run.shinyRate ?? 1, ...when, ...(SEASON_EVENTS[run.event] ? { event: run.event } : {}) })
      // Até 3 de cada (a batalha tem no máximo 6 de cada lado).
      out.encounter = { ...out.encounter, foes: [...out.encounter.foes.slice(0, PAIR_TEAM), ...second.foes.slice(0, PAIR_TEAM)], pair: true }
    }
    // Os selvagens e os treinadores do caminho na forma da região (e com o degrau do jogo da corrida).
    out.encounter = wildForms(wildItems(rivalPayback(rivalGrowth(detourFoes(tierFoes(regionalEncounter(data, run, out.encounter), run), run), run), run, data), out, data), out, data)
    // O cenário próprio do lugar (loja, cassino, escola...), se ele tiver.
    out.scene = shownScene(run, out.scene, data)
    out.encounter = { ...out.encounter, scene: shownScene(run, out.encounter.scene, data) }
    return out
  }
  // As ações da rota que abrem um caminho (pescar, a árvore, o mel pronto, o Radar, a bicicleta, Cut, Rock Smash,
  // Strength): o caminho aberto é o deste andar (escolhido na hora).
  if (node.kind === 'act') {
    const here = { ...run, route: { ...run.route, options: run.route.options.filter((o) => o !== node) } }
    const opened = node.act === 'fish' ? fishPath(here, data) : node.act === 'headbutt' ? headbuttPath(here) : node.act === 'honey' ? honeyPath(here)
      : node.act === 'radar' ? radarPath(here) : node.act === 'bike' ? bikePath(here, data) : node.act === 'cut' ? cutPath(here)
        : node.act === 'smash' ? smashPath(here) : node.act === 'strength' ? strengthPath(here) : null
    if (opened) return chooseNode(opened, data, opened.route.options.length - 1, clock)
  }
  // Um lugar da cidade (a troca, a loja de departamentos, o cassino, o tutor, os presentes...): você entra nele neste
  // andar e faz o que tem lá; o andar conta quando sai (leaveVisit).
  if (node.kind === 'visit') return { ...run, visiting: node.place }
  // O evento em cadeia: começa no mesmo andar (o andar só conta quando ele acaba).
  if (node.kind === 'chain' && CHAINS[node.chain]) {
    out.saga = { id: node.chain }
    // O torneio relâmpago: uma vez por região (o prêmio pode ser uma Master Ball).
    if (node.chain === 'tourney') out.tourneys = [...(run.tourneys ?? []), run.boss?.region]
    // A história do jogo: uma vez por corrida.
    if (STORY_CHAINS[node.chain]) out.stories = [...(run.stories ?? []), node.chain]
    out.pending = { chain: chainStep(out, node.chain, 'ask') }
    return out
  }
  out.floor += 1
  // O cenário de onde você está (Poké Mart e Centro na cidade).
  // Na rota não tem Poké Mart nem Centro: o vendedor ambulante e quem cura ficam no próprio lugar.
  out.scene = shownScene(run, run.route.biome ?? 'grass', data)
  // Na cidade, o Poké Mart é a loja dela (o estoque da cidade) e o Centro tem o PC.
  const inCity = Boolean(run.route?.town)
  // Usou a loja, o comerciante ou a cura: não aparece mais nesta cidade (ou rota).
  if (ONCE_EVENTS.includes(node.kind)) out.used = { key: usedKey(run, inCity), kinds: [...usedHere(run, inCity), node.kind] }
  if (node.kind === 'mart') out.pending = { mart: true, ...(inCity ? { town: true } : {}), shop: inCity && run.town?.shop ? run.town.shop : pickShop(rand, data, run.floor, 10, Boolean(run.townMap)) }
  else if (node.kind === 'merchant') {
    // O comerciante ambulante: poucas coisas, mas sempre um item raro (o da mochila dele).
    const shop = pickShop(rand, data, run.floor, 5, Boolean(run.townMap))
    const rare = MERCHANT_ITEMS.filter((id) => id !== 'master-ball' && !shop.includes(id))
    out.pending = { mart: true, merchant: true, shop: [...shop, pickOne(rare, rand)] }
  } else if (node.kind === 'daycare') {
    // A Creche: dá para deixar um Pokémon (ou buscar o que está lá) neste andar.
    out.pending = { event: { kind: 'daycare' } }
  } else if (node.kind === 'act') {
    // As ações sem batalha: passar o mel, o vaso de frutas, o acampamento e virar a tela (o Inkay).
    const here = { ...run, route: { ...run.route } }
    let done = null
    if (node.act === 'honey') done = slatherHoney(here)
    else if (node.act === 'berry') done = berryReady(run) ? harvestBerry(here) : plantBerry(here, data)
    else if (node.act === 'camp') done = campMeal(here, campMeal(here, 'curry') ? 'curry' : 'sandwich')
    else if (node.act === 'flip') done = flipScreen(here)
    if (done) for (const k of ['honey', 'honeyLeg', 'berry', 'harvested', 'stash', 'bag', 'tokens', 'campLeg', 'meal', 'team', 'flip']) if (done[k] !== here[k]) out[k] = done[k]
    out.pending = { event: { kind: 'act', act: node.act, ...(node.act === 'berry' ? { harvest: berryReady(run) } : {}), ...(node.act === 'camp' && done ? { meal: done.meal.kind } : {}) } }

  } else if (node.kind === 'safari') {
    out.money = run.money - SAFARI_FEE
    out.safaris = (run.safaris ?? 0) + 1
    out.safariLeg = legOf(run)
    out.pending = { safari: safariNext({ balls: SAFARI_BALLS, left: SAFARI_ENCOUNTERS, caught: 0, mon: null, mood: null }, out, data, rand) }
  } else if (node.kind === 'trade') {
    // Troca: alguém da rota oferece um Pokémon (você escolhe quem dar; ele vem TRADE_LEVELS acima).
    const offer = regionalEncounter(data, run, encounterFor(data, out.floor, rand, null, false, { kind: 'wild', biome: run.route?.biome, shiny: run.shinyRate ?? 1 })).foes[0]
    out.pending = { trade: { id: offer.id, ...(offer.shiny ? { shiny: true } : {}) } }
  } else if (node.kind === 'center') {
    out.team = out.team.map((m) => ({ ...m, hp: 1 }))
    out.pending = { center: true, ...(inCity ? { town: true } : {}) }
    if (inCity) out.scene = 'center'
  } else if (node.kind === 'bike') {
    // De bicicleta: passa o andar sem batalha (e sem prêmio).
    out.pending = { event: { kind: 'bike' } }
  } else if (node.kind === 'clue') {
    // A pista do lendário: mais uma (com todas, o covil aparece na próxima rota).
    const quest = legendQuest(data, run)
    const clues = Math.min(QUEST_CLUES, (quest?.clues ?? 0) + 1)
    out.quest = { region: quest?.region ?? null, id: node.target, clues }
    out.pending = { event: { kind: 'clue', legend: node.target, clues, lair: quest?.lair ?? '???' } }
  } else if (rand() < CHOICE_CHANCE) {
    // Uma escolha na rota: ajudar alguém, seguir um Pokémon ferido ou entrar numa caverna secreta.
    // A caverna secreta só onde há cavernas (rota de caverna, montanha, vulcão...).
    const kind = pickOne(SECRET_BIOMES.includes(run.route?.biome) ? CHOICE_EVENTS : CHOICE_EVENTS.filter((k) => k !== 'secret'), rand)
    const scale = priceScale(out.floor - 1)
    const choice = { kind }
    if (kind === 'help') choice.cost = Math.round(80 * scale)
    // A aposta: dobra ou perde o valor.
    else if (kind === 'bet') choice.cost = Math.round(100 * scale)
    // O mercador misterioso: um item raro, caro.
    else if (kind === 'merchant') Object.assign(choice, { cost: Math.round(250 * scale), item: pickOne(MERCHANT_ITEMS, rand) })
    // O Pokémon ferido: curado com uma poção, ele se junta ao time.
    else if (kind === 'injured') {
      const mon = regionalEncounter(data, run, encounterFor(data, out.floor, rand, null, false, { kind: 'wild', biome: run.route?.biome, shiny: run.shinyRate ?? 1 })).foes[0]
      choice.mon = { id: mon.id, level: mon.level, ...(mon.shiny ? { shiny: true } : {}) }
    }
    out.pending = { choice }
  } else {
    const kind = pickOne(EVENTS, rand)
    const event = { kind }
    if (kind === 'items') {
      // Bolas ou remédios, melhores conforme o andar.
      event.item = rand() < 0.5 ? tierPick(BALL_TIERS, run.floor, 25, rand) : tierPick(HEAL_TIERS.slice(0, 3), run.floor, 20, rand)
      event.count = 2
      out.bag = { ...out.bag, [event.item]: (out.bag[event.item] ?? 0) + event.count }
    } else if (kind === 'money') {
      event.money = Math.round(60 * priceScale(out.floor - 1) * (0.5 + rand()))
      out.money += event.money
    } else if (kind === 'berries') {
      out.team = out.team.map((m) => ((m.hp ?? 1) > 0 ? { ...m, hp: Math.min(1, round3((m.hp ?? 1) + 0.3)) } : m))
    } else out.tokens = { ...out.tokens, 'move-tutor': (out.tokens?.['move-tutor'] ?? 0) + 1 }
    out.pending = { event }
  }
  return out
}

/** Os tipos para o Terastal dos chefes dos lugares. */
export const TERA_TYPES = ['normal', 'fire', 'water', 'grass', 'electric', 'ice', 'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy']
/** O chefe do reide como prêmio: sem o HP a mais nem a mecânica (ele vem com os IVs fortes). */
const raidPrize = (f) => { const { raidHp, gimmick, title, boost, item, ...rest } = f; return { ...rest, ...(f.tera ? { tera: f.tera } : {}) } }
/** Quantas Tera Shards o Reide Tera dá (as estrelas + 1). */
export const raidShards = (run) => (run.encounter?.raid === 'tera' && run.encounter.foes?.[0]?.tera ? (run.encounter.stars ?? 1) + 1 : 0)
/**
 * Exp. Candy (como no Sword/Shield): os doces de XP que os reides dão (pelas estrelas). No time (TIME > OPÇÕES), cada um
 * dá o XP dele direto (sobe de nível e evolui como o Rare Candy). Igual ao app.
 */
export const EXP_CANDIES = { 'exp-candy-xs': 100, 'exp-candy-s': 800, 'exp-candy-m': 3000, 'exp-candy-l': 10000, 'exp-candy-xl': 30000 }
export const RAID_CANDIES = { 1: ['exp-candy-xs', 3], 2: ['exp-candy-s', 2], 3: ['exp-candy-m', 2], 4: ['exp-candy-l', 1], 5: ['exp-candy-xl', 1] }
export const raidCandy = (stars) => RAID_CANDIES[Math.min(5, Math.max(1, stars ?? 1))]
/** Usa um Exp. Candy no Pokémon index (null se não dá: sem doce ou no limite de nível do Nuzlocke). */
export function eatCandy(run, data, index, candy) {
  const mon = run.team[index]
  if (!mon || !EXP_CANDIES[candy] || !(run.candies?.[candy] > 0)) return null
  const cap = levelCapOf(data, run)
  const now = mon.exp ?? expAt(mon.level)
  const exp = cap ? Math.min(EXP_CANDIES[candy], expAt(cap) - now) : EXP_CANDIES[candy]
  if (!(exp > 0)) return null
  const out = { ...run, candies: { ...run.candies, [candy]: run.candies[candy] - 1 } }
  const { mon: grown } = gainExp({ ...mon, exp: now }, exp, data, dice(out), regionOf(data, out))
  out.team = run.team.map((m, i) => (i === index ? grown : m))
  out.team = withShedinja(out, run.team, out.team, dice(out))
  return out
}
/** Troca o Tera Type do Pokémon index gastando TERA_SHARD_COST Tera Shards do tipo (null se não dá). Igual ao app. */
export function setTera(run, index, type) {
  const mon = run.team[index]
  if (!mon || !TERA_TYPES.includes(type) || mon.tera === type || (run.teraShards?.[type] ?? 0) < TERA_SHARD_COST) return null
  return { ...run, teraShards: { ...run.teraShards, [type]: run.teraShards[type] - TERA_SHARD_COST }, team: run.team.map((m, i) => (i === index ? { ...m, tera: type } : m)) }
}

/** Os chefes dos lugares (fim da rota, cavernas, mar...): Mega (se ele tiver), senão Gigantamax (se tiver), senão Tera de um tipo ao acaso. */
export function bossGimmick(data, f, rand) {
  const megas = data.megas?.[f.id] ?? []
  if (megas.length) return { ...f, item: pickOne(megas, rand)[0], gimmick: 'mega' }
  if ((data.gmax ?? []).includes(f.id)) return { ...f, gimmick: 'dmax' }
  // Sem Mega nem Gigantamax: Z-Move (com o Cristal Z do tipo dele) ou Tera, meio a meio.
  const crystal = data.zcrystals?.[speciesOf(data, f.id)?.[4]?.[0]]
  if (crystal && rand() < 0.5) return { ...f, item: crystal, gimmick: 'z' }
  return { ...f, gimmick: 'tera', tera: pickOne(TERA_TYPES, rand) }
}

/**
 * O que aparece no andar: chefe da história (a cada 10), chefe sem treinador
 * (wild: Mega, Gigantamax ou lendário), selvagem ou treinador. node: o
 * caminho escolhido no mapa (selvagem do bioma, treinador ou treinador forte);
 * sem ele, selvagem ou treinador ao acaso.
 */
/**
 * Os eventos de época (como os dos jogos): pela data, sozinhos. Halloween traz mais Fantasma e Sombrio; o Natal, Gelo;
 * as férias de verão, Água; os Namorados, Fada; o aniversário dos Pokémon (27 de fevereiro), o dobro de shiny. A tela
 * guarda o de hoje na corrida (run.event) e o sorteio usa esse (os dias não mudam o resultado dos testes). Igual ao app.
 */
export const SEASON_EVENTS = {
  halloween: { icon: '🎃', label: 'Halloween', help: 'Mais Pokémon Fantasma e Sombrio', types: ['ghost', 'dark'], from: [10, 20], to: [11, 3] },
  natal: { icon: '🎄', label: 'Natal', help: 'Mais Pokémon de Gelo', types: ['ice'], from: [12, 15], to: [1, 6] },
  verao: { icon: '🏖️', label: 'Férias de verão', help: 'Mais Pokémon de Água', types: ['water'], from: [1, 7], to: [2, 9] },
  namorados: { icon: '💗', label: 'Dia dos Namorados', help: 'Mais Pokémon Fada', types: ['fairy'], from: [2, 10], to: [2, 16] },
  aniversario: { icon: '🎂', label: 'Aniversário dos Pokémon', help: 'O dobro de chance de shiny', types: [], shiny: 2, from: [2, 24], to: [3, 2] },
}
/** O evento de hoje ([mês, dia]) ou null. */
export function eventOn(month, day) {
  const at = month * 100 + day
  for (const [id, e] of Object.entries(SEASON_EVENTS)) {
    const a = e.from[0] * 100 + e.from[1], b = e.to[0] * 100 + e.to[1]
    if (a <= b ? at >= a && at <= b : at >= a || at <= b) return id
  }
  return null
}
/**
 * Os eventos comemorativos (como as distribuições oficiais): fora da corrida, enquanto o evento está no ar, dá para
 * resgatar um Pokémon shiny, que vira inicial shiny (uma vez por evento a cada ano). As datas são as do país do
 * aparelho (o Dia das Crianças, o Dia dos Namorados, a Páscoa ortodoxa...); a Páscoa e o Ano Novo Lunar mudam todo
 * ano. dates: { país: [[mês, dia], [mês, dia]] } troca a data só naquele país. Igual ao app.
 */
export const GIFT_EVENTS = {
  'ano-novo': { icon: '🎆', label: 'Ano Novo', mon: 133, from: [12, 31], to: [1, 7] },
  'ano-lunar': { icon: '🧧', label: 'Ano Novo Lunar', mon: 147, lunar: true },
  namorados: { icon: '💘', label: 'Dia dos Namorados', mon: 370, from: [2, 10], to: [2, 16], dates: { BR: [[6, 9], [6, 15]] } },
  'dia-pokemon': { icon: '🎂', label: 'Dia do Pokémon', mon: 151, from: [2, 24], to: [3, 2] },
  pascoa: { icon: '🐣', label: 'Páscoa', mon: 175, easter: true },
  terra: { icon: '🌍', label: 'Dia da Terra', mon: 251, from: [4, 18], to: [4, 25] },
  criancas: { icon: '🎏', label: 'Dia das Crianças', mon: 129, from: [5, 29], to: [6, 4],
    dates: { JP: [[5, 2], [5, 8]], KR: [[5, 2], [5, 8]], BR: [[10, 9], [10, 15]], MX: [[4, 27], [5, 3]], TR: [[4, 20], [4, 26]], IN: [[11, 11], [11, 17]] } },
  filme: { icon: '🎬', label: 'Filme de verão', mon: 385, from: [7, 10], to: [7, 24] },
  pikachu: { icon: '⚡', label: 'Pikachu Outbreak', mon: 172, from: [8, 8], to: [8, 14] },
  mundial: { icon: '🏆', label: 'Campeonato Mundial', mon: 443, from: [8, 20], to: [8, 31] },
  halloween: { icon: '🎃', label: 'Halloween', mon: 92, from: [10, 25], to: [11, 2] },
  lancamento: { icon: '🆕', label: 'Lançamento dos jogos novos', mon: 374, from: [11, 15], to: [11, 25] },
  natal: { icon: '🎄', label: 'Natal', mon: 225, from: [12, 15], to: [12, 30] },
}
/** O Ano Novo Lunar de cada ano ([mês, dia]). */
export const LUNAR_NEW_YEAR = {
  2024: [2, 10], 2025: [1, 29], 2026: [2, 17], 2027: [2, 6], 2028: [1, 26], 2029: [2, 13], 2030: [2, 3], 2031: [1, 23], 2032: [2, 11],
  2033: [1, 31], 2034: [2, 19], 2035: [2, 8], 2036: [1, 28], 2037: [2, 15], 2038: [2, 4], 2039: [1, 24], 2040: [2, 12],
}
/** Onde a Páscoa é a ortodoxa (o calendário juliano). */
export const ORTHODOX = ['GR', 'RU', 'UA', 'RO', 'BG', 'RS', 'CY', 'GE', 'MK', 'BY', 'MD', 'ME']
const DAY_MS = 86400000
/** A Páscoa do ano (dia em UTC): a ocidental ou, nos países ortodoxos, a ortodoxa. */
export function easterOf(year, country = null) {
  if (ORTHODOX.includes(country)) {
    const a = year % 4, b = year % 7, c = year % 19, d = (19 * c + 15) % 30, e = (2 * a + 4 * b - d + 34) % 7
    const month = Math.floor((d + e + 114) / 31), day = ((d + e + 114) % 31) + 1
    // Juliano → gregoriano (13 dias, de 1900 a 2099).
    return Date.UTC(year, month - 1, day) + 13 * DAY_MS
  }
  const a = year % 19, b = Math.floor(year / 100), c = year % 100, d = Math.floor(b / 4), e = b % 4, f = Math.floor((b + 8) / 25), g = Math.floor((b - f + 1) / 3)
  const h = (19 * a + b - d - g + 15) % 30, i = Math.floor(c / 4), k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = Math.floor((a + 11 * h + 22 * l) / 451)
  const month = Math.floor((h + l - 7 * m + 114) / 31), day = ((h + l - 7 * m + 114) % 31) + 1
  return Date.UTC(year, month - 1, day)
}
/** O começo e o fim (dias em UTC) do evento que começa no ano year, no país country. */
export function giftWindow(id, year, country = null) {
  const e = GIFT_EVENTS[id]
  if (!e) return null
  if (e.easter) { const day = easterOf(year, country); return [day - 6 * DAY_MS, day + 1 * DAY_MS] }
  if (e.lunar) { const [m, d] = LUNAR_NEW_YEAR[year] ?? [2, 1]; const day = Date.UTC(year, m - 1, d); return [day - 3 * DAY_MS, day + 7 * DAY_MS] }
  const [from, to] = e.dates?.[country] ?? [e.from, e.to]
  const start = Date.UTC(year, from[0] - 1, from[1])
  const end = Date.UTC(to[0] * 100 + to[1] < from[0] * 100 + from[1] ? year + 1 : year, to[0] - 1, to[1])
  return [start, end]
}
/** Os eventos comemorativos no ar no dia (ano, mês, dia) no país: [{ id, key, mon }] (key: o evento e o ano dele). */
export function giftEventsOn(year, month, day, country = null) {
  const today = Date.UTC(year, month - 1, day)
  const out = []
  for (const id of Object.keys(GIFT_EVENTS)) {
    for (const y of [year - 1, year]) {
      const w = giftWindow(id, y, country)
      if (w && today >= w[0] && today <= w[1]) { out.push({ id, key: `${id}:${y}`, mon: GIFT_EVENTS[id].mon }); break }
    }
  }
  return out
}
/** Resgata o presente do evento (key de giftEventsOn): vira inicial shiny. null se já pegou, se ainda não tem inicial ou se não dá. */
export function redeemGift(factory, data, key) {
  const id = key.split(':')[0], e = GIFT_EVENTS[id]
  if (!e || !data.species[e.mon] || freePick(factory) || (factory.giftsTaken ?? []).includes(key)) return null
  return { ...unlockShiny(factory, data, { id: e.mon, shiny: true }), giftsTaken: [...(factory.giftsTaken ?? []), key] }
}

export function encounterFor(data, floor, rand, boss = null, wild = false, node = null) {
  const level = Math.max(2, foeLevelAt(floor) + Math.floor(rand() * 2))
  const iv = foeIvsAt(floor), ev = foeEvsAt(floor)
  // Evoluídos só a partir do nível em que evoluem (abaixo dele, a forma anterior).
  const foe = (id, lvl, extra = {}) => ({ id: devolve(data, id, Math.max(2, lvl)), level: Math.max(2, lvl), iv, ev, ...extra })
  // O chefe de um lugar sem treinadores (mar, cavernas de gelo, lava...): o Pokémon forte de lá, raro e acima do nível (dá para capturar).
  if (wild && node?.area) {
    const f = encounterFor(data, floor + 3, rand, null, false, { kind: 'wild', biome: node.biome, rare: true, shiny: node.shiny }).foes[0]
    return { kind: 'wildboss', area: true, foes: [bossGimmick(data, { ...f, iv: Math.max(31, f.iv), ev: Math.round(f.ev * 1.25) }, rand)] }
  }
  if (wild) {
    // Chefe sem treinador: dá para capturar; a Mega deixa a Mega Pedra.
    const r = rand()
    const strong = { iv: Math.max(31, iv), ev: Math.round(ev * 1.25) }
    let id, extra
    // Mega e Gigantamax só dos que já chegaram ao nível em que evoluem; senão, um lendário.
    const fits = (sid) => minLevelOf(data, sid) <= bossLevel(data, floor, sid, level + 3)
    const megas = Object.keys(data.megas).map(Number).sort((a, b) => a - b).filter(fits)
    const gmax = data.gmax.filter(fits)
    if (node?.legend != null) {
      // O lendário da região (na rota para a Liga) ou o mítico (evento raro).
      id = node.legend
      // O lendário que foge: com o HP que ficou da última vez.
      extra = { title: 'legend', ...(node.mythic ? { mythic: true } : {}), ...(node.roam ? { roam: true, ...(node.roamHp != null ? { hpRatio: node.roamHp } : {}) } : {}) }
    } else if (node?.raid === 'max' && gmax.length) {
      // O Reide Dynamax: um Gigantamax (o mais forte do andar).
      id = pickOne(gmax, rand)
      extra = { gimmick: 'dmax', title: 'gmax' }
    } else if (node?.raid === 'tera') {
      // O Reide Tera: um Pokémon forte (não lendário) Terastalizado num tipo ao acaso.
      const strongMons = Object.entries(data.species).filter(([k, info]) => info[2] === 0 && info[1] >= 480 && fits(Number(k))).map(([k]) => Number(k))
      id = pickOne(strongMons.length ? strongMons : Object.keys(data.species).map(Number).filter((k) => data.species[k][2] === 0), rand)
      extra = { gimmick: 'tera', tera: pickOne(TERA_TYPES, rand), title: 'tera' }
    } else {
      // O chefe sem treinador: Mega (WILD_BOSS_ODDS.mega), Gigantamax (gmax) ou, mais raro, um lendário (o resto). Sem
      // Mega nem Gigantamax no nível (os primeiros andares), um Pokémon forte (nunca um lendário fora da vez).
      const want = node?.pick ?? (r < WILD_BOSS_ODDS.mega ? 'mega' : r < WILD_BOSS_ODDS.mega + WILD_BOSS_ODDS.gmax ? 'gmax' : 'legend')
      const mythics = want === 'mythic' ? MYTHICS.filter((x) => data.species[x]) : []
      const pick = want === 'mega' && megas.length ? 'mega' : want === 'gmax' && gmax.length ? 'gmax' : want === 'legend' ? 'legend' : want === 'mythic' && mythics.length ? 'mythic' : megas.length ? 'mega' : gmax.length ? 'gmax' : 'strong'
      if (pick === 'mega') {
        id = pickOne(megas, rand)
        const [stone] = pickOne(data.megas[id], rand)
        extra = { item: stone, gimmick: 'mega', title: 'mega' }
      } else if (pick === 'gmax') {
        id = pickOne(gmax, rand)
        extra = { gimmick: 'dmax', title: 'gmax' }
      } else if (pick === 'mythic') {
        id = pickOne(mythics, rand)
        extra = { title: 'legend', mythic: true }
      } else if (pick === 'legend') {
        const legends = Object.entries(data.species).filter(([, info]) => info[2] === 1 || info[2] === 2).map(([k]) => Number(k))
        id = pickOne(legends, rand)
        extra = { title: 'legend' }
      } else {
        const strongMons = Object.entries(data.species).filter(([k, info]) => info[2] === 0 && info[1] >= 480 && fits(Number(k))).map(([k]) => Number(k))
        id = pickOne(strongMons.length ? strongMons : Object.keys(data.species).map(Number).filter((k) => data.species[k][2] === 0), rand)
        extra = { title: 'strong' }
      }
    }
    // O lendário do lugar e o que dorme no caminho vêm na forma deles (o Gyarados vermelho é Gyarados, o Snorlax é Snorlax).
    const lvl = Math.max(bossLevel(data, floor, id, level + 3), node?.legend != null ? minLevelOf(data, id) : 0) + (node?.raid ? 2 * (node.stars ?? 1) : 0)
    // O reide: o chefe com muito mais HP (raidHp) e as estrelas.
    const raid = node?.raid ? { raid: node.raid, stars: node.stars ?? 1 } : {}
    return { kind: 'wildboss', ...raid, foes: [foe(id, lvl, { ...strong, ...extra, ...(node?.raid ? { raidHp: RAID_HP } : {}), ...(rand() < SHINY_CHANCE * (node?.shiny ?? 1) || node?.forceShiny ? { shiny: true } : {}) })] }
  }
  if (boss) {
    // Os times dos chefes são de Pokémon evoluídos: quem é mais forte que as espécies do andar vem com nível menor.
    // Antes do andar 10, sem o bônus de nível (o rival aparece cedo, como no começo dos jogos).
    // Antes do andar 10, o rival vem só com um Pokémon, sem IVs e EVs a mais (como no começo dos jogos).
    const early = floor < 10
    const bonus = early ? 0 : { gym: 2, rival: 2, villain: 3, elite: 6, champion: 9 }[boss.kind] ?? 2
    const full = bossTeam(boss, floor)
    // No começo, o rival só com o inicial dele (o oficial do jogo; sem inicial no time, o mais forte).
    const starterOf = () => { const lines = data.starters.flatMap((id) => starterLine(data, id)); return full.find((id) => lines.includes(id)) }
    const team = early && boss.kind === 'rival' ? [starterOf() ?? full[full.length - 1]] : full
    const levelOf = (id, i) => bossLevel(data, floor, id, level + bonus + (i === team.length - 1 && !early ? 1 : 0))
    const foes = team.map((id, i) => foe(id, levelOf(id, i), early ? {} : { iv: Math.max(31, iv), ev: Math.round(ev * 1.25) }))
    // A partir do andar 10, cada Pokémon do chefe segura um item de verdade (Leftovers, Life Orb, Choice...).
    if (floor >= 10) for (const f of foes) f.item = pickOne(FOE_ITEMS, rand)
    // guest: não é o rival do jogo (Red, Cynthia...); pair: dois treinadores juntos (Jessie e James), em dupla.
    return { kind: 'boss', foes, ...(boss.pair ? { pair: true } : {}), boss: { id: boss.id, name: boss.name, trainer: boss.trainer, kind: boss.kind, region: boss.region, game: boss.game, ...(boss.guest ? { guest: true } : {}) } }
  }
  // Lendários só aparecem como chefes (wild).
  const kind = node?.kind ?? (rand() < 0.35 ? 'trainer' : 'wild')
  // Nos primeiros andares, nada de Fantasma (imune aos golpes Normal que os iniciais têm no começo).
  const entries = Object.entries(data.species)
    .filter(([id, info]) => (floor >= 8 || !info[4]?.includes('ghost')) && minLevelOf(data, Number(id)) <= level)
    .map(([id, [, bst, rarity, , , rate]]) => ({ id: Number(id), bst, rarity, rate: rate ?? 45 }))
  const budget = speciesBudget(floor)
  // As formas que acabaram de poder aparecer (até FRESH_LEVELS acima do nível em que existem): entram mesmo com a
  // força abaixo da faixa do andar. Sem isso, formas do meio fracas que só existem tarde (Pikachu, Marowak, Lampent...)
  // nunca apareciam: quando a força cabia, o nível ainda era baixo; quando o nível chegava, a faixa já tinha passado.
  const fresh = new Set(entries.filter((p) => { const min = minLevelOf(data, p.id); return min > 1 && level - min <= FRESH_LEVELS }).map((p) => p.id))
  // A chance de cada espécie segue a raridade dela (a taxa de captura dos jogos: Pidgey 255 aparece muito, Dratini 45 pouco, Beldum 3 quase nunca);
  // os treinadores escolhem com menos diferença (raiz da taxa).
  // Os tipos do lugar aparecem bem mais (ROUTE_TYPE_WEIGHT; nos treinadores, ROUTE_TYPE_TRAINER).
  // À noite, mais Fantasma e Sombrio; em cada estação, os tipos dela (node.night, node.season: o relógio de quem joga).
  // O clima da rota também: com chuva, mais Água, Elétrico e Inseto; com sol, Fogo, Planta e Terra; areia, Pedra, Terra e Aço; neve, Gelo.
  const drawn = [...(WEATHER_TYPES[node?.weather] ?? []), ...(FIELD_TYPES[node?.field] ?? []), ...(SEASON_EVENTS[node?.event]?.types ?? [])]
  const types = BIOMES[node?.biome] && [...BIOMES[node.biome], ...(node.night ? NIGHT_TYPES : []), ...(SEASON_TYPES[node.season] ?? []), ...drawn]
  const pulled = (p) => drawn.length > 0 && (data.species[p.id]?.[4] ?? []).some((t) => drawn.includes(t))
  const local = (p) => Boolean(types && (data.species[p.id]?.[4] ?? []).some((t) => types.includes(t)))
  const pick = (pool, trainer = false) => {
    const fit = pool.filter((p) => p.bst <= budget && (p.bst >= Math.min(budget, 600) - 160 || fresh.has(p.id)))
    const list = fit.length ? fit : [...pool].sort((a, b) => Math.abs(a.bst - budget) - Math.abs(b.bst - budget)).slice(0, 20)
    return pickWeighted(list, list.map((p) => (trainer ? Math.sqrt(p.rate) * (local(p) ? ROUTE_TYPE_TRAINER : 1) : p.rate * (local(p) ? ROUTE_TYPE_WEIGHT : 1) * (pulled(p) ? WEATHER_WEIGHT : 1))), rand).id
  }
  const common = entries.filter((p) => p.rarity === 0 || p.rarity === 3)
  if (kind === 'trainer' || kind === 'ace') {
    // O treinador forte: um Pokémon a mais, 2 níveis acima, mais EVs; sempre deixa um item.
    const ace = kind === 'ace'
    // gentle: o treinador forte do fim da rota no começo (dboss antes de DBOSS_GIMMICK_FLOOR): sem os níveis e os IVs/EVs a mais.
    const strong = ace && !node?.gentle
    const count = Math.min(MAX_TEAM, 1 + Math.floor(floor / 12) + (rand() < 0.3 ? 1 : 0) + (ace ? 1 : 0))
    const extra = strong ? { iv: Math.max(iv, 20), ev: Math.round(ev * 1.15) } : {}
    // Na base de uma equipe vilã: capangas com os Pokémon da equipe.
    const grunt = node?.grunt ?? (node?.biome?.startsWith('base-') ? node.biome.slice(5) : null)
    const choose = grunt && TEAM_POKEMON[grunt] ? () => pickOne(TEAM_POKEMON[grunt], rand) : () => pick(common, true)
    const foes = Array.from({ length: count }, () => foe(choose(), level + (strong ? 2 : 0) - Math.floor(rand() * 3), extra))
    // O mais forte do treinador forte segura um item de verdade (a partir do andar 15).
    if (ace && floor >= 15) foes[foes.length - 1].item = pickOne(FOE_ITEMS, rand)
    return { kind, foes, trainerSeed: Math.floor(rand() * 1e9), ...(ace ? { reward: pickOne(ACE_REWARDS, rand) } : {}), ...(grunt ? { grunt } : {}) }
  }
  // Selvagem: só os que vivem no lugar (o habitat de cada espécie: dos locais de encontro dos jogos; no fundo do mar,
  // só quem vive debaixo d'água); sem habitat nos dados, pelos tipos do lugar; sem nenhum, qualquer um.
  const habitat = node?.biome ? common.filter((p) => data.species[p.id]?.[6]?.includes(node.biome)) : []
  // De dia, os da noite não aparecem (e o contrário); se só sobrariam eles, ficam.
  const hidden = node?.night == null ? [] : node.night ? DAY_ONLY : NIGHT_ONLY
  const awake = habitat.filter((p) => !hidden.includes(p.id))
  const lives = awake.length ? awake : habitat
  // Com clima, quem é dos tipos dele vem para a rota mesmo sem viver nela (a neve traz os de Gelo, a chuva os de Água...).
  const guests = drawn.length && lives.length ? common.filter((p) => !lives.includes(p) && (data.species[p.id]?.[4] ?? []).some((t) => drawn.includes(t))) : []
  const native = lives.length ? [...lives, ...guests] : types ? common.filter(local) : []
  // Seguindo o Pokémon ferido: um raro do lugar (taxa de captura baixa).
  const rare = node?.rare ? (native.length ? native : common).filter((p) => p.rate <= 75) : []
  // Chuva de meteoros: um Clefairy (da linha dele, pelo nível), com mais chance de ser shiny.
  // O surto do dia: a espécie dele aparece muito (e mais shiny).
  const burst = node?.outbreak != null && !node.meteor && !node.rare && rand() < OUTBREAK_SHARE
  // Pescando: só os de Água, e a vara decide quem vem (Old Rod os comuns, Good Rod os do meio, Super Rod os raros).
  const fish = node?.fish != null ? fishPool(data, common, node.fish) : []
  // Na árvore (Headbutt ou mel): os Pokémon que só caem dela.
  const tree = node?.tree ? TREE_MONS[node.tree].filter((t) => data.species[t]) : []
  const id = burst ? devolve(data, node.outbreak, level) : node?.meteor ? devolve(data, 36, level) : tree.length ? pickOne(tree, rand) : fish.length ? pick(fish) : pick(rare.length ? rare : native.length ? native : common)
  // A horda: cinco iguais, mais fracos, de uma vez (mais XP e cinco chances de shiny).
  const special = burst || node?.meteor || node?.rare || node?.fish != null || node?.tree || node?.hidden
  if (!special && floor >= HORDE_FLOOR && rand() < HORDE_CHANCE) {
    const rate = SHINY_CHANCE * (node?.shiny ?? 1) * huntBoost(data, node, id)
    const foes = Array.from({ length: HORDE_SIZE }, () => foe(id, Math.max(2, level - HORDE_LEVELS), rand() < rate ? { shiny: true } : {}))
    return { kind, foes, horde: true, ...(node?.biome ? { biome: node.biome } : {}) }
  }
  const shinyRate = SHINY_CHANCE * (node?.shiny ?? 1) * (SEASON_EVENTS[node?.event]?.shiny ?? 1) * (node?.meteor ? 8 : 1) * (burst ? OUTBREAK_SHINY : 1) * (node?.tree === 'honey' ? HONEY_SHINY : 1) * huntBoost(data, node, id)
  return { kind, foes: [foe(id, level, rand() < shinyRate ? { shiny: true } : {})], ...(node?.biome ? { biome: node.biome } : {}), ...(node?.meteor ? { meteor: true } : {}) }
}

// ------------------------------------------------------------ caça shiny
/**
 * A caça shiny: a cada HUNT_STEP encontros com o Pokémon escolhido (a linha
 * dele), a chance de ele vir shiny sobe (até HUNT_MAX vezes). Achou o shiny: a
 * contagem volta a zero. Igual ao app.
 */
export const HUNT_STEP = 10
export const HUNT_MAX = 8
/** Quantas vezes mais comum fica o shiny com `count` encontros. */
export const huntMultOf = (count) => Math.min(HUNT_MAX, 1 + Math.floor(count / HUNT_STEP))
/** A forma básica (a primeira da linha): é o que a caça conta. */
export const huntBase = (data, id) => devolve(data, id, 1)
const huntBoost = (data, node, id) => (node?.hunt != null && huntBase(data, id) === node.hunt ? node.huntMult ?? 1 : 1)
/** A caça da corrida: {hunt, huntMult} para o encontro. */
export const huntNode = (run) => (run.hunt == null ? {} : { hunt: run.hunt, huntMult: huntMultOf((run.huntCount ?? 0) + (run.huntSeen ?? 0)) })
/** Escolhe o Pokémon da caça (a forma básica; null para parar). Trocar zera a contagem. */
export function setHunt(factory, data, id) {
  if (id == null) return { ...factory, hunt: null }
  const base = huntBase(data, id)
  const old = factory.hunt
  if (old && old.id === base) return factory
  return { ...factory, hunt: { id: base, count: 0, found: old?.found ?? 0 } }
}
function countHunt(data, out) {
  const enc = out.encounter
  if (out.hunt == null || !enc || !String(enc.kind).startsWith('wild')) return
  for (const f of enc.foes ?? []) {
    if (huntBase(data, f.id) !== out.hunt) continue
    out.huntSeen = (out.huntSeen ?? 0) + 1
    if (f.shiny) out.huntFound = true
  }
}
/** A caça no fim da corrida: soma os encontros (ou zera, se achou o shiny). */
export function huntAfter(factory, run) {
  const hunt = factory.hunt
  if (!hunt || hunt.id !== (run.hunt ?? -1)) return hunt ?? null
  if (run.huntFound) return { ...hunt, count: 0, found: (hunt.found ?? 0) + 1 }
  return { ...hunt, count: (hunt.count ?? 0) + (run.huntSeen ?? 0) }
}

/** Começa uma corrida com o inicial escolhido (um dos grátis ou comprado). */
/**
 * Os modos da corrida (além do Nuzlocke): monotipo (só captura quem tem um tipo
 * do inicial), sem itens (começa com a Bolsa vazia) e formas regionais (os
 * selvagens na forma regional de qualquer região). Igual ao app.
 */
export const RUN_MODES = ['mono', 'noItems', 'regionalAll']

/**
 * As regras do Nuzlocke que dá para escolher (sempre valem: quem desmaia vai
 * embora e só um capturado por área). [id, ícone, texto]. Igual ao app.
 */
export const NUZLOCKE_RULES = [
  ['noBattleItems', '🎒', 'Sem itens na batalha: poções e afins só fora dela (as Poké Balls valem)'],
  ['dupes', '🧬', 'Cláusula de repetidos: o primeiro da área nunca é de uma linha evolutiva que você já teve'],
  ['shinyClause', '✨', 'Cláusula do shiny: um shiny pode ser capturado mesmo depois do primeiro da área'],
  ['setMode', '🔁', 'Modo Set: sem trocar de graça quando o adversário cai'],
  ['firstOnly', '1️⃣', 'Só o primeiro encontro: se o primeiro selvagem da área desmaiar, a área acabou'],
  ['levelCap', '📏', 'Limite de nível: ninguém passa do nível do mais forte do próximo líder'],
  ['leaderCount', '👥', 'Contra o líder (e a Liga): no máximo a mesma quantidade de Pokémon que ele tem'],
  ['noLegendary', '🚫', 'Sem lendários: lendários e míticos não podem ser capturados'],
  ['noHeldItems', '💍', 'Sem itens de segurar: o time luta sem itens'],
]
/** As que já vêm ligadas. */
export const NUZLOCKE_DEFAULT = ['noBattleItems', 'dupes', 'shinyClause', 'firstOnly']
/** A regra está ligada nesta corrida (corridas antigas do Nuzlocke: nenhuma). */
export const nuzRule = (run, rule) => Boolean(run?.nuzlocke) && (run.nuzRules ?? []).includes(rule)
/**
 * Nuzlocke com limite de nível: o nível do mais forte do próximo chefe da
 * cidade (líder, Elite dos Quatro ou Campeão); null sem a regra. Igual ao app.
 */
/**
 * O limite de nível do time: o nível do próximo chefe (com os desvios
 * vencidos) mais LEVEL_GAP; no Nuzlocke com a regra do limite, só 1 acima. O
 * XP para nele (na batalha e no fim do andar), e as cartas de nível e o Rare
 * Candy também: o time não dispara na frente dos adversários. Igual ao app.
 */
export const LEVEL_GAP = 5
export function levelCapOf(data, run) {
  if (!data?.bosses?.[run?.boss?.region]) return null
  const boss = targetOf(data, run)
  const floor = Math.max(run.floor, legOf(run) + CITY_BOSS)
  return foeLevelAt(floor) + (floor < 10 ? 0 : { gym: 2, elite: 6, champion: 9 }[boss.kind] ?? 2) + detourLift(run) + (nuzRule(run, 'levelCap') ? 1 : LEVEL_GAP)
}

export function startRun(factory, data, id, seed, shiny = false, options = {}) {
  // Na corrida da semana, o inicial é o da semana (o mesmo para todos).
  if (!options.weekly && (!startersOf(factory, data).includes(id) || (shiny && !(factory.shinies ?? []).includes(id)))) return null
  // As melhorias compradas com moedas.
  const up = (k) => upgradeValue(factory, k)
  const bag = { ...START_BAG, 'poke-ball': START_BAG['poke-ball'] + up('balls'), potion: START_BAG.potion + up('potions'), revive: START_BAG.revive + up('revive') }
  if (up('greatBalls')) bag['great-ball'] = up('greatBalls')
  if (up('rope')) bag['escape-rope'] = up('rope')
  const run = {
    seed: seed >>> 0, floor: 1, money: up('money') + fxTotal(factory, 'money'), defeated: 0, bosses: 0, bag,
    team: [], teamBoost: zero(), mult: { money: 1, exp: round3(1 + up('exp') / 100), shop: round3(1 - Math.min(MAX_DISCOUNT, up('shop') + fxTotal(factory, 'discount')) / 100) }, cards: [], boss: { region: 0, step: 0 }, played: [],
    ...(up('cards') ? { cardCount: 3 + up('cards') } : {}), ...(up('reroll') + fxTotal(factory, 'reroll') ? { rerolls: up('reroll') + fxTotal(factory, 'reroll') } : {}), ...(up('shiny') + fxTotal(factory, 'shiny') || factory.charm ? { shinyRate: Math.min(MAX_SHINY_RATE, 1 + up('shiny') + fxTotal(factory, 'shiny')) * (factory.charm ? SHINY_CHARM : 1) } : {}),
    ...(factory.hunt ? { hunt: factory.hunt.id, huntCount: factory.hunt.count ?? 0 } : {}),
    ...(factory.legends?.length ? { legends: [...factory.legends] } : {}),
    tms: {}, tokens: { 'move-tutor': 0, 'move-reminder': 0 }, stash: [], dmax: up('dmax') > 0, tera: up('tera') > 0, expShare: up('expShare') > 0, leg: 1, route: null, encounter: null, pending: null,
    ...(up('map') ? { townMap: true } : {}),
    // Cura depois de cada vitória (% do HP de quem está de pé).
    ...(fxTotal(factory, 'heal') ? { winHeal: Math.min(MAX_WIN_HEAL, fxTotal(factory, 'heal')) } : {}),
    // Captura mais fácil (% a mais na taxa de captura, com qualquer Poké Ball).
    ...(fxTotal(factory, 'catch') ? { catchBonus: Math.min(MAX_CATCH, fxTotal(factory, 'catch')) } : {}),
    // O inicial (o rival escolhe o que tem vantagem sobre ele).
    starter: id,
    // Nuzlocke: quem desmaia vai embora e só um capturado por área (rota, cidade e cada lugar).
    ...(options.nuzlocke ? { nuzlocke: true, nuzRules: NUZLOCKE_RULES.map(([r]) => r).filter((r) => (options.nuzRules ?? NUZLOCKE_DEFAULT).includes(r)) } : {}),
    // A corrida da semana (a semana e a regra dela).
    ...(options.weekly ? { weekly: options.weekly, rule: options.rule ?? 'normal' } : {}),
  }
  // A árvore grande: itens, bônus, XP, dinheiro e fichas (na ordem das melhorias).
  for (const [k, [kind, arg]] of Object.entries(UPGRADE_FX)) {
    const v = up(k)
    if (!v) continue
    if (kind === 'bag') run.bag = { ...run.bag, [arg]: (run.bag[arg] ?? 0) + v }
    // Um por nível (os nós da trilha dão vários).
    else if (kind === 'stash') run.stash = [...run.stash, ...Array(v).fill(arg)]
    else if (kind === 'token') run.tokens = { ...run.tokens, [arg]: (run.tokens[arg] ?? 0) + v }
    else if (kind === 'boost') run.teamBoost = { ...run.teamBoost, [arg]: round3(run.teamBoost[arg] + v / 100) }
    else if (kind === 'boostAll') run.teamBoost = Object.fromEntries(STATS.map((st) => [st, round3(run.teamBoost[st] + v / 100)]))
    else if (kind === 'mult') run.mult = { ...run.mult, [arg]: round3(run.mult[arg] + v / 100) }
  }
  // Regra da semana "sem itens": começa com a Bolsa vazia.
  const modes = options.modes ?? []
  if (options.rule === 'noItems' || modes.includes('noItems')) run.bag = Object.fromEntries(Object.keys(run.bag).map((k) => [k, 0]))
  if (modes.includes('noItems')) run.noItems = true
  if (modes.includes('mono')) run.mono = [...(speciesOf(data, id)?.[4] ?? [])]
  if (modes.includes('regionalAll')) run.regionalAll = true
  const rand = dice(run)
  // O inicial vem com IVs bons (15 a 31; com a Genética, mais).
  run.team = [newMon(id, START_LEVEL + up('level') + Math.min(MAX_START_LEVEL, fxTotal(factory, 'level')), rand, Math.min(31, 15 + up('ivs') + fxTotal(factory, 'ivs')), shiny)]
  // A corrida começa num jogo (não numa expansão: ela vem depois do jogo dela).
  const firsts = data.bosses.map((_, i) => i).filter((i) => !data.bosses[i].after)
  run.boss = { region: firsts[Math.floor(rand() * firsts.length)], step: 0 }
  run.played = [data.bosses[run.boss.region].region]
  run.route = routeOptions(run, data, rand)
  run.mission = newMission(run, data, rand)
  return run
}

/** O próximo chefe: depois do Campeão, a história de outra região (uma que ainda não saiu na corrida). Devolve [boss, played]. */
function nextBoss(run, data, rand) {
  const step = run.boss.step + 1
  if (step < data.bosses[run.boss.region].leaders.length) return [{ ...run.boss, step }, run.played ?? []]
  let played = run.played ?? []
  // A expansão (DLC) vem logo depois do jogo dela; sem o jogo dela jogado, ela não sai.
  const now = data.bosses[run.boss.region]
  const dlc = data.bosses.map((_, i) => i).filter((i) => [now.region, now.game].includes(data.bosses[i].after) && !played.includes(data.bosses[i].region))
  if (dlc.length) return [{ region: dlc[0], step: 0 }, [...played, data.bosses[dlc[0]].region]]
  let options = data.bosses.map((_, i) => i).filter((i) => !played.includes(data.bosses[i].region) && !data.bosses[i].after)
  if (!options.length) {
    played = []
    options = data.bosses.map((_, i) => i).filter((i) => data.bosses[i].region !== data.bosses[run.boss.region].region && !data.bosses[i].after)
  }
  if (!options.length) options = [run.boss.region]
  const region = pickOne(options, rand)
  return [{ region, step: 0 }, [...played, data.bosses[region].region]]
}

/** As línguas das cenas, na ordem de cada fala em tool/factory_scenes.py. */
export const SCENE_LANGS = ['pt', 'en', 'fr', 'es']
/**
 * As cenas da história (tool/factory_scenes.py): kind 'city' (ao chegar na cidade, key = a cidade) ou 'before'/'after'
 * (antes e depois da luta, key = "Nome@Cidade"). Devolve [[quem fala ('' = narrador), texto na língua]]. Igual ao app.
 */
export function sceneLines(data, region, kind, key, lang = 'pt') {
  // As do jogo ("Kanto|Red/Blue") e, se ele não tiver a fala, as da região. Sem a língua: o inglês (e o português).
  const pick = (s) => (kind === 'city' ? s?.cities?.[key] : s?.bosses?.[key]?.[kind])
  const list = pick(data?.scenes?.[region]) ?? pick(data?.scenes?.[String(region).split('|')[0]])
  const i = Math.max(0, SCENE_LANGS.indexOf(lang))
  return (list ?? []).map((l) => [l[0], l[1 + i] ?? l[2] ?? l[1]])
}
/** A chave das cenas e da história de um chefe (ou de um jogo da lista de chefes): "Região|Jogo". Igual ao app. */
export const sceneRegion = (b) => (b?.game ? `${b.region}|${b.game}` : b?.region ?? '')
/** A cidade do chefe de agora na corrida (a chave das cenas dele). */
export const bossCity = (data, run) => data?.bosses?.[run?.boss?.region]?.leaders?.[run.boss.step]?.city ?? null

/** O texto da história (tool/factory_stories.py) para a região e o momento ({0}: o nome do chefe). */
export function storyLine(data, region, key, name = '') {
  return (data.stories?.[region]?.[key] ?? data.stories?.[String(region).split('|')[0]]?.[key] ?? '').replace('{0}', name)
}

/**
 * Venceu o andar. after = como o time terminou a batalha: {hp: [parte do HP de
 * cada um do time, na ordem da corrida], bag, captured: capturou o selvagem}.
 * Quem está de pé ganha XP e EVs (capturar conta como derrotar); depois vêm o
 * capturado (entra no time), a carta (chefe), a loja (ao chegar na cidade) e,
 * às vezes, a Enfermeira Joy (pending).
 */
/** O Pokérus (como nos jogos): 1 em POKERUS_RATE andares alguém pega; passa para os vizinhos no time (1 em 3) e some em
 * POKERUS_FLOORS andares. Quem teve ganha o dobro de EVs para sempre. Uma conta fixa (não mexe nos sorteios). Igual ao app. */
export const POKERUS_RATE = 200
export const POKERUS_FLOORS = 4
function fnv32(text) {
  let h = 2166136261
  for (const ch of String(text)) h = Math.imul(h ^ ch.charCodeAt(0), 16777619) >>> 0
  return h >>> 0
}
function pokerusStep(out, run) {
  const h = (tag) => fnv32(`${run.seed}:${run.floor}:${tag}`)
  const team = out.team
  const active = team.map((m) => (m.pokerus?.left ?? 0) > 0)
  const got = []
  const next = team.map((m) => ({ ...m }))
  const infect = (i) => { next[i] = { ...next[i], pokerus: { left: POKERUS_FLOORS } }; got.push(next[i].id) }
  team.forEach((m, i) => {
    if (m.pokerus || !team.some((x, k) => active[k] && Math.abs(k - i) === 1)) return
    if (h(`spread${i}`) % 3 === 0) infect(i)
  })
  if (team.length && !team.some((m) => m.pokerus) && h('new') % POKERUS_RATE === 0) infect(h('who') % team.length)
  out.team = next.map((m, i) => (active[i] ? { ...m, pokerus: { left: m.pokerus.left - 1 } } : m))
  return got
}
export function winFloor(run, data, after = {}) {
  // A Escape Rope não entra na batalha: fica a da Bolsa.
  // Depois de cada vitória, a cura da árvore (só em quem está de pé).
  // Lá no fundo (WIN_HEAL_FLOOR), mais WIN_HEAL%: os treinadores vêm com o time todo e o desgaste não pode decidir a corrida.
  const heal = (run.winHeal ?? 0) + (run.floor >= WIN_HEAL_FLOOR ? WIN_HEAL : 0)
  const healed = (hp) => (hp > 0 && heal ? Math.min(1, round3(hp + heal / 100)) : hp)
  // Nuzlocke sem itens na batalha: da batalha só voltam as Poké Balls (o resto ficou guardado na Bolsa).
  const bagAfter = after.bag && nuzRule(run, 'noBattleItems') ? { ...run.bag, ...Object.fromEntries(BALL_IDS.map((id) => [id, after.bag[id] ?? run.bag[id] ?? 0])) } : after.bag ?? run.bag
  const out = { ...run, team: run.team.map((m, i) => ({ ...m, hp: healed(after.hp?.[i] ?? m.hp ?? 1) })), bag: { ...bagAfter, 'escape-rope': run.bag['escape-rope'] ?? 0 } }
  const rand = dice(out)
  // O lendário que foge: se fugiu, não conta como derrotado (o HP dele fica para a próxima).
  const fled = Boolean(after.fled)
  const roamer = run.encounter.foes[0]?.roam ? run.encounter.foes[0].id : null
  const { kind } = run.encounter
  const foes = fled ? [] : run.encounter.foes
  const factor = expFactor(kind)
  const moneyFactor = (kind === 'boss' || kind === 'wildboss' || kind === 'rematch' || kind === 'rival' || kind === 'dboss' ? 3 : kind === 'ace' ? 2.5 : kind === 'trainer' ? 2 : 1)
    * (run.encounter.blackCity ? BLACK_MONEY : 1) * (run.encounter.arcade === 'jackpot' ? 3 : run.encounter.arcade === 'strong' ? 2 : 1)
  let money = 0
  // XP e EVs de cada derrotado: para quem lutou contra ele (after.fought[j]: posições na corrida) e, com o Exp. Share, para o resto do time.
  const gains = out.team.map(() => 0)
  const evs = out.team.map(() => zero())
  foes.forEach((f, j) => {
    money += Math.floor((f.level * 6 + 10) * moneyFactor * out.mult.money * earlyMoney(run.floor))
    const yields = speciesOf(data, f.id)?.[3] ?? [0, 0, 0, 0, 0, 0]
    expShares(out, data, f, after.fought?.[j], factor).forEach((e, i) => {
      if (!e) return
      gains[i] += e
      // Com Pokérus, o dobro de EVs (como nos jogos).
      STATS.forEach((s, k) => { evs[i][s] += yields[k] * 3 * (out.team[i]?.pokerus ? 2 : 1) })
    })
  })
  // O XP que cada um já ganhou na luta (a batalha dá na hora, ao derrubar cada adversário): vale esse.
  if (after.gained) after.gained.forEach((g, i) => { if (i < gains.length) gains[i] = g })
  // Nuzlocke com limite de nível: o XP para no nível do limite.
  const cap = levelCapOf(data, run)
  if (cap) out.team.forEach((m, i) => { gains[i] = Math.max(0, Math.min(gains[i], expAt(cap) - (m.exp ?? expAt(m.level)))) })
  const levels = []
  const exp = Math.max(0, ...gains)
  const before = out.team
  const purified = []
  out.team = out.team.map((m, index) => {
    if (!gains[index]) return m
    if (m.shadow > 0 && !fled) {
      const left = m.shadow - 1
      const stored = (m.shadowExp ?? 0) + gains[index]
      if (left > 0) return { ...m, shadow: left, shadowExp: stored }
      // Purificado: volta a ganhar XP e recebe todo o que guardou.
      purified.push(index)
      const { shadow, shadowExp, ...clean } = m
      gains[index] = stored
      m = clean
    }
    const r = gainExp({ ...m, evs: addStats(m.evs, evs[index]) }, gains[index], data, rand, regionOf(data, run), after.night ?? null)
    if (r.mon.level > r.from || r.evolved) levels.push({ index, from: r.from, to: r.mon.level, evolved: r.evolved })
    // O XP da corrida inteira (para o MVP do resumo no fim). Igual ao app.
    return { ...r.mon, xpRun: (m.xpRun ?? 0) + gains[index] }
  })
  // O Nincada que virou Ninjask deixa o Shedinja (com vaga no time).
  const grown = withShedinja(out, before, out.team, rand)
  const shed = grown.length > out.team.length
  out.team = grown
  // Amizade: quem está de pé ganha um ponto (quem vai na frente, o que segue você, ganha dois); quem desmaiou perde um.
  // Com FRIEND_EVOLVE, os que evoluem por amizade evoluem (Riolu e Budew só de dia; Chingling e Snom só à noite).
  const first = battleOrder(run)[0]
  out.team = out.team.map((m, index) => {
    if (!((m.hp ?? 1) > 0)) return m.friendship ? { ...m, friendship: m.friendship - 1 } : m
    const friendship = Math.min(FRIEND_MAX, (m.friendship ?? 0) + (index === first ? 2 : 1))
    const to = FRIEND_EVOS[m.id]
    if (to == null || friendship < FRIEND_EVOLVE || !timeFits(FRIEND_TIME[m.id], after.night)) return { ...m, friendship }
    const fairy = m.id === 133 && (m.moves ?? []).some((x) => FAIRY_MOVES.includes(x))
    const id = fairy ? 700 : Array.isArray(to) ? to[after.night ? 1 : 0] : to
    out.friendEvos = (out.friendEvos ?? 0) + 1
    levels.push({ index, from: m.level, to: m.level, evolved: id, friend: true })
    return { ...m, id, friendship }
  })
  // As moedas de Gimmighoul (o sorteio vem da semente e do andar).
  const coinRate = COIN_CHANCE * (out.team.some((m) => m.id === 999) ? 2 : 1)
  const coins = !fled && followRoll(run, 4093082899) < coinRate ? COIN_MIN + Math.floor(followRoll(run, 3332679573) * (COIN_MAX - COIN_MIN + 1)) : 0
  if (coins) out.gimmiCoins = (run.gimmiCoins ?? 0) + coins
  // O fóssil achado (na caverna, na montanha, no deserto...): o laboratório da próxima cidade revive.
  const fossilFound = !fled && FOSSIL_SCENES.includes(sceneBase(run.scene ?? '')) && followRoll(run, 2246822519) < FOSSIL_CHANCE ? fossilsOf(data, run)[Math.floor(followRoll(run, 3266489917) * fossilsOf(data, run).length)] : null
  if (fossilFound) out.fossils = [...(run.fossils ?? []), fossilFound]
  // O Lycanroc na forma da hora: de dia o do Meio-Dia, à noite o da Meia-Noite, no crepúsculo o do Crepúsculo.
  out.team = out.team.map((m, index) => {
    const id = timeEvolve(m.id, after.night, after.dusk)
    if (id === m.id || !levels.some((l) => l.index === index && l.evolved === m.id)) return m
    levels.forEach((l, k) => { if (l.index === index && l.evolved === m.id) levels[k] = { ...l, evolved: id } })
    return { ...m, id }
  })
  // Evoluções especiais (Inkay com a tela virada, Pancham com um Sombrio no time, Farfetch'd de Galar com 3 críticos).
  let flipped = false
  out.team = out.team.map((m, index) => {
    if (!((m.hp ?? 1) > 0)) return m
    const id = specialEvolution(data, out, m, after.crits?.[index] ?? 0, regionOf(data, run))
    if (id == null) return m
    if (evolutionsOf(data, m, regionOf(data, run)).some(([to]) => SPECIAL_EVOS[to] === 'flip')) flipped = true
    // O Gholdengo gasta as moedas.
    if (SPECIAL_EVOS[id] === 'coins') out.gimmiCoins = (out.gimmiCoins ?? 0) - GIMMI_COINS
    const at = levels.findIndex((l) => l.index === index && !l.friend)
    if (at >= 0) levels[at] = { ...levels[at], evolved: id }
    else levels.push({ index, from: m.level, to: m.level, evolved: id })
    return { ...m, id }
  })
  if (flipped) delete out.flip
  // O Reide Tera: as Tera Shards do tipo do chefe.
  // Os Exp. Candy do reide (pelas estrelas).
  const candy = run.encounter.raid && !fled ? raidCandy(run.encounter.stars) : null
  if (candy) out.candies = { ...(run.candies ?? {}), [candy[0]]: (run.candies?.[candy[0]] ?? 0) + candy[1] }
  if (raidShards(run) && !fled) out.teraShards = { ...(run.teraShards ?? {}), [run.encounter.foes[0].tera]: (run.teraShards?.[run.encounter.foes[0].tera] ?? 0) + raidShards(run) }
  // O Pokérus: raro; passa para os vizinhos no time e some em POKERUS_FLOORS andares (o dobro de EVs fica). Igual ao app.
  const pokerus = pokerusStep(out, run)
  // Pickup: quem tem acha um item de vez em quando (melhor conforme o andar).
  const picked = []
  for (const m of out.team) {
    if ((m.hp ?? 1) > 0 && PICKUP.includes(m.id) && rand() < PICKUP_CHANCE) {
      const item = PICKUP_ITEMS[Math.min(PICKUP_ITEMS.length - 1, Math.floor(rand() * Math.min(PICKUP_ITEMS.length, 2 + run.floor / 10)))]
      out.bag = { ...out.bag, [item]: (out.bag[item] ?? 0) + 1 }
      picked.push({ id: m.id, item })
    }
  }
  // O Pokémon que segue você (quem vai na frente) às vezes acha um item também; o dobro se ele já gosta muito de
  // você (a amizade que faz evoluir). Igual ao app.
  const order = battleOrder(run)
  const lead = order.length ? out.team[order[0]] : null
  // O sorteio vem da semente e do andar (sem gastar a sequência da corrida).
  if (lead && (lead.hp ?? 1) > 0 && followRoll(run, 2654435769) < FOLLOW_FIND * ((lead.friendship ?? 0) >= FRIEND_EVOLVE ? 2 : 1)) {
    const item = PICKUP_ITEMS[Math.min(PICKUP_ITEMS.length - 1, Math.floor(followRoll(run, 1597334677) * Math.min(PICKUP_ITEMS.length, 2 + run.floor / 10)))]
    out.bag = { ...out.bag, [item]: (out.bag[item] ?? 0) + 1 }
    picked.push({ id: lead.id, item, follow: true })
  }
  // Nuzlocke: quem desmaiou vai embora (para sempre).
  const fallenMons = run.nuzlocke ? out.team.filter((m) => !((m.hp ?? 1) > 0)) : []
  const lost = fallenMons.map((m) => m.id)
  // Nuzlocke: o encontro desta área já foi (capturado agora; a área é a da batalha, antes de subir de andar).
  // Cláusula do shiny: o shiny não gasta o encontro da área.
  // Só o primeiro encontro: o primeiro selvagem da área gasta a área mesmo sem ser capturado.
  if (run.nuzlocke && (after.captured || (nuzRule(run, 'firstOnly') && kind === 'wild')) && (kind === 'wild' || kind === 'wildboss') && !(nuzRule(run, 'shinyClause') && foes.some((f) => f.shiny))) { out.caughtArea = nuzlockeArea(run); out.caughtAreas = [...new Set([...(run.caughtAreas ?? []), nuzlockeArea(run)])] }
  if (lost.length && lost.length < out.team.length) out.team = out.team.filter((m) => (m.hp ?? 1) > 0)
  if (lost.length) out.fallen = (run.fallen ?? 0) + lost.length
  // O memorial do Nuzlocke: quem caiu, o nível e o andar (como os jogadores anotam).
  if (lost.length) out.memorial = [...(run.memorial ?? []), ...fallenMons.map((m) => ({ id: m.id, level: m.level, floor: run.floor, ...(m.nick ? { nick: m.nick } : {}), ...(m.shiny ? { shiny: true } : {}) }))]
  if (run.encounter.meteor) out.meteors = (run.meteors ?? 0) + 1
  out.money += money
  out.defeated += foes.length
  // No evento em cadeia, o andar conta uma vez só (na primeira vitória dele).
  if (!run.saga?.paid) out.floor += 1
  let drop = null, story = null, scale = false
  if ((kind === 'boss' || kind === 'wildboss') && !fled) out.bosses = (out.bosses ?? 0) + 1
  const region = regionName(data, run)
  if (roamer != null) out.roamer = fled ? { id: roamer, region, hp: round3(Math.max(0.01, after.foeHp ?? 1)) } : { id: roamer, region, done: after.captured ? 'caught' : 'fainted' }
  // A missão do lendário: capturado (no covil ou em qualquer lugar), cumprida; no covil sem capturar, falta mais uma pista.
  const legendFoe = kind === 'wildboss' && !fled ? foes[after.capturedIndex ?? 0] ?? foes[0] : null
  const questDone = after.captured && legendFoe && questCaught(data, run, out, legendFoe.id) ? legendFoe.id : null
  if (questDone != null) {
    out.money += QUEST_PRIZE
    out.quest = null
    note(out, run, 'l', questDone)
  } else if (run.encounter.quest) out.quest = { region, id: run.encounter.foes[0]?.id ?? null, clues: QUEST_CLUES - 1 }
  // Quem desmaiou nesta batalha vai para o diário.
  run.team.forEach((m, i) => { if ((m.hp ?? 1) > 0 && !((after.hp?.[i] ?? m.hp ?? 1) > 0)) note(out, run, 'f', m.id) })
  // A Heart Scale dos selvagens: o Luvdisc sempre; nas rotas de água, às vezes.
  if (kind === 'wild' && !fled && (foes.some((f) => f.id === SCALE_MON) || (SCALE_BIOMES.includes(run.route?.biome ?? run.scene) && followRoll(run, 2147483629) < SCALE_CHANCE))) {
    out.scales = (run.scales ?? 0) + 1
    scale = true
  }
  // O Poké Radar: vencendo ou capturando, a corrente sobe (outra espécie começa outra).
  if (run.encounter.radar && !fled && foes[0]) out.chain = { id: foes[0].id, n: Math.min(RADAR_MAX, (run.chain?.id === foes[0].id ? run.chain.n : 0) + 1) }
  // O item escondido do caminho (Dowsing Machine).
  const dowsed = run.dowsed ?? null
  if (dowsed) giveItem(out, dowsed)
  out.dowsed = null
  // Os itens dos chefes especiais (vão para a conta no fim da corrida, com as moedas).
  const pieces = piecesFor(data, run)
  const dropped = Object.keys(pieces).length > 0
  if (dropped) out.pieces = addPieces(piecesOf(run), pieces)
  let champion = false, hm = null, key = null, placeReward = null, badge = null
  if (run.encounter.blocker) out.blockLeg = legOf(run)
  // Venceu a revanche: o Campeão some (até o próximo).
  if (kind === 'rival') out.rivalRaces = (run.rivalRaces ?? 0) + 1
  // Venceu o chefe do lugar (ou o vilão na base): volta para a cidade.
  const rarePlace = Boolean(run.dungeon && RARE_PLACES[run.dungeon.place] && kind === 'wildboss')
  if (run.dungeon && (kind === 'dboss' || kind === 'boss' || run.encounter.area || run.encounter.placeLegend || rarePlace)) {
    out.dungeons = (run.dungeons ?? 0) + 1
    if (run.dungeon.place !== 'base') out.places = [...(run.places ?? []), run.dungeon.place]
    // O que o lugar deixa (como nos jogos): o item-chave (o Silph Scope, a Poké Flute) e o prêmio da história (a Master Ball da Silph Co.).
    const f = featuresOf(data, run)
    key = addKey(out, f.keys?.[run.dungeon.place])
    const prize = f.rewards?.[run.dungeon.place] ?? (run.dungeon.place === FERRY.id ? FERRY.prize : null)
    if (prize) { giveItem(out, prize); placeReward = prize }
    // Num lugar da água, dá para seguir para o próximo (o mar depois da praia...); nos outros, volta.
    const onward = waterNext(run.dungeon.scene, waterReach(data, run)) || (run.dungeon.scene === 'water' && hasWaterfall(data, run) && !(out.places ?? []).includes(WATERFALL_PLACE.id))
    if (run.dungeon.place !== 'base' && WATER_CHAIN.some(([, , sc]) => sc === run.dungeon.scene) && onward) out.dungeon = { ...run.dungeon, cleared: true }
    else leavePlace(run, out)
  }
  if (kind === 'rematch') {
    out.rematch = null
    out.rematches = (run.rematches ?? 0) + 1
  }
  // Na Liga: quantos desmaiaram (vencer a Elite e o Campeão sem nenhum desmaio dá o prêmio LEAGUE_FLAWLESS).
  let flawless = false
  if (kind === 'boss' && ['elite', 'champion'].includes(run.encounter.boss?.kind)) {
    const faints = (run.leagueFaints ?? 0) + run.team.filter((m, i) => !((after.hp?.[i] ?? m.hp ?? 1) > 0)).length
    out.leagueFaints = faints
    if (run.encounter.boss?.kind === 'champion') {
      delete out.leagueFaints
      if (!faints) {
        flawless = true
        giveItem(out, LEAGUE_FLAWLESS)
        out.flawless = (run.flawless ?? 0) + 1
      }
    }
  }
  if (kind === 'boss') {
    const beaten = run.encounter.boss
    // As conquistas (progress): insígnias, ginásio só com o inicial, Campeões.
    if (beaten.kind === 'gym') {
      out.badges = (run.badges ?? 0) + 1
      if (run.team.length === 1) out.soloGym = true
      // As MOs vêm com as insígnias (Cut, Flash, Surf, Rock Smash, Dive, Strength e Waterfall).
      hm = HM_BADGES[out.badges] ?? null
      if (hm && !(run.hms ?? []).includes(hm)) out.hms = [...(run.hms ?? []), hm]
      else hm = null
      // O item-chave que o ginásio dá (a Squirt Bottle depois da Whitney, em Goldenrod).
      key = addKey(out, featuresOf(data, run).keys?.gym) ?? key
      // O Poké Radar vem com a RADAR_BADGES ª insígnia.
      if (out.badges === RADAR_BADGES) key = addKey(out, 'poke-radar') ?? key
      // A insígnia (a cena dela) e o TM do líder, como nos jogos.
      const type = leaderType(data, beaten)
      const tm = gymTmOf(data, type, out.badges)
      if (tm) out.tms = { ...(out.tms ?? run.tms ?? {}), [tm]: ((out.tms ?? run.tms ?? {})[tm] ?? 0) + 1 }
      // Em Alola, o Kahuna (e o capitão) dá o Z-Crystal do tipo dele: segurando, o Pokémon usa o Z-Move.
      const crystal = regionName(data, run) === 'Alola' ? data.zcrystals?.[type] ?? null : null
      if (crystal) giveItem(out, crystal)
      badge = { name: beaten.name, type, ...(tm ? { tm } : {}), ...(crystal ? { z: crystal } : {}) }
      note(out, run, 'b', beaten.name)
    }
    if (beaten.kind === 'champion') {
      out.champions = (run.champions ?? 0) + 1
      champion = true
      note(out, run, 'w', beaten.name)
      // O Campeão vencido vai querer revanche na região seguinte.
      out.rematch = { region: run.boss.region }
    }
    // O rival: as falas mudam conforme ele perde.
    if (beaten.kind === 'rival') out.rivalWins = (run.rivalWins ?? 0) + 1
    // Acabou de lutar com o rival da história: ele não aparece de surpresa de novo nesta rota.
    if (beaten.kind === 'rival' && run.encounter.kind === 'boss' && !beaten.guest) out.rivalLeg = legOf(run)
    // Venceu o chefe da cidade (ou da Liga): começa a rota seguinte (num lugar que se liga ao da rota que acabou).
    if (CITY_KINDS.includes(beaten.kind)) {
      out.prevBiome = routeBiome(data, { ...run, dungeon: null })
      out.leg = out.floor
      delete out.detour
      delete out.back
      delete out.places
      out.town = null
    }
    const [boss, played] = nextBoss(out, data, rand)
    // Acabou a história da região: o fim dela e o começo da próxima.
    if (boss.step === 0) out.games = (run.games ?? 0) + 1
    if (boss.step === 0) story = `${storyLine(data, sceneRegion(beaten), 'end')}\n\n${storyLine(data, sceneRegion(data.bosses[boss.region]), 'intro')}`
    out.boss = boss
    out.played = played
    // Em Alola (onde existem os Z-Moves), o chefe deixa o Cristal Z do tipo do Pokémon mais forte dele.
    const ace = foes[foes.length - 1]
    const crystal = run.encounter.boss.region === 'Alola' ? data.zcrystals?.[speciesOf(data, ace.id)?.[4]?.[0]] : null
    if (crystal && !hasItem(out, crystal)) drop = crystal
  }
  // A Mega deixa a Mega Pedra (derrotando ou capturando).
  if (kind === 'wildboss' && foes[0]?.item && !hasItem(out, foes[0].item)) drop = foes[0].item
  if (drop) out.stash = [...(out.stash ?? []), drop]
  // O treinador forte deixa um item: bolas e remédios na Bolsa, ficha de Move Tutor, os de segurar guardados.
  // O lugar raro deixa uma Master Ball.
  const reward = rarePlace ? RARE_PLACE_REWARD : kind === 'ace' || kind === 'dboss' ? run.encounter.reward ?? null : null
  if (reward && BAG_ITEMS.includes(reward)) out.bag[reward] = (out.bag[reward] ?? 0) + 1
  else if (reward && TOKENS.includes(reward)) out.tokens = { ...out.tokens, [reward]: (out.tokens?.[reward] ?? 0) + 1 }
  else if (reward) out.stash = [...(out.stash ?? []), reward]
  // O plano da equipe vilã: o capanga derrotado atrasa o plano.
  let plot = null
  if (run.encounter.plot && !fled) {
    const prev = run.plot?.region === run.boss.region ? run.plot.foiled ?? [] : []
    out.plot = { region: run.boss.region, foiled: [...prev, run.boss.step] }
    giveItem(out, PLOT_REWARD)
    plot = { chapter: run.encounter.plot, team: run.encounter.grunt ?? null, item: PLOT_REWARD }
  }
  // A missão da rota: os derrotados (e o capturado) do tipo contam; completa, dá dinheiro e um item.
  let mission = null
  if (run.mission && run.mission.done < run.mission.need) {
    const m = run.mission
    const fits = (f) => (speciesOf(data, f.id)?.[4] ?? []).includes(m.type)
    const add = m.kind === 'grunts' ? (run.encounter.grunt ? 1 : 0) : m.kind === 'defeat' ? foes.filter(fits).length : after.captured && fits(foes[0]) ? 1 : 0
    if (add) {
      out.mission = { ...m, done: Math.min(m.need, m.done + add) }
      if (out.mission.done >= m.need) {
        const item = pickOne(ACE_REWARDS, rand)
        const cash = Math.round(MISSION_MONEY * priceScale(run.floor))
        giveItem(out, item)
        out.money += cash
        mission = { ...out.mission, item, money: cash }
      }
    }
  }
  // Na Liga não tem Centro: as lutas vêm uma atrás da outra, só com a Bolsa (a Enfermeira Joy não aparece).
  const league = inLeague(data, out)
  const joy = rand() < JOY_CHANCE && !league
  if (joy) out.team = out.team.map((m) => ({ ...m, hp: 1 }))
  // O que veio com o selvagem capturado: o remédio vai para a Bolsa, o valioso vira dinheiro (o segurado vem com ele).
  const loot = wildLoot(after.captured && kind === 'wild' ? foes[after.capturedIndex ?? 0] : null)
  if (loot?.[1] === 'bag') { const k = loot[0] === 'max-revive' ? 'revive' : loot[0]; out.bag = { ...out.bag, [k]: (out.bag?.[k] ?? 0) + 1 } }
  if (loot?.[1] === 'money') out.money += loot[2]
  // Thief / Covet: o item que ele roubou na luta fica com ele (se não segurava nada).
  if (after.stolen) out.team = out.team.map((m, i) => (after.stolen[i] && !m.item ? { ...m, item: after.stolen[i] } : m))
  out.team = withVivillon(out.team, data, out)
  // Funfest Mission: conta o que vale, paga se cumpriu, acaba se passou do prazo.
  let funfest = null
  if (run.funfest && !fled) {
    const ff = run.funfest
    const fits = (f) => !ff.type || (speciesOf(data, f.id)?.[4] ?? []).includes(ff.type)
    const add = ff.kind === 'catch' ? (after.captured && fits(foes[after.capturedIndex ?? 0] ?? foes[0] ?? {}) ? 1 : 0)
      : ff.kind === 'defeat' ? foes.filter(fits).length : kind === 'trainer' ? 1 : 0
    const done = Math.min(ff.need, ff.done + add)
    if (done >= ff.need) {
      const item = pickOne(ACE_REWARDS, rand)
      const cash = Math.round(FUNFEST_MONEY * priceScale(run.floor))
      giveItem(out, item)
      out.money += cash
      out.funfest = null
      funfest = { ...ff, done, won: true, item, money: cash }
    } else if (run.floor >= ff.until) {
      out.funfest = null
      funfest = { ...ff, done, lost: true }
    } else out.funfest = { ...ff, done }
  }
  // A sorte: 1% das vitórias, alguém que passava cura o time todo (até quem desmaiou). Igual ao app.
  const lucky = !fled && followRoll(run, 2971215073) < LUCKY_HEAL
  if (lucky) out.team = out.team.map((m) => ({ ...m, hp: 1 }))
  // A Pyramid da Battle Frontier: sempre acha um item.
  const pyramid = run.encounter.frontier === 'pyramid' && !fled ? PYRAMID_ITEMS[Math.floor(followRoll(run, 2654435761) * PYRAMID_ITEMS.length)] : null
  if (pyramid) giveItem(out, pyramid)
  // O Pokémon Sombrio do treinador (Orre): roubado com a Snag Machine.
  const shadowFoe = !fled && (kind === 'trainer' || kind === 'boss') ? foes.find((f) => f.shadow) : null
  const snag = shadowFoe ? { id: shadowFoe.id, level: shadowFoe.level, shadow: SHADOW_PURIFY, ...(shadowFoe.shiny ? { shiny: true } : {}) } : null
  // O evento em cadeia: vencendo, ele continua (o próximo passo) ou acaba (o prêmio).
  const chainNext = run.saga ? chainAfterWin(out, data, rand, fled) : null
  const born = hatch(out, after.captured && (kind === 'wild' || kind === 'wildboss'))
  // Venceu o selvagem sem capturar: o rival pode pegar e treinar ele.
  if (kind === 'wild' && !after.captured && !fled && !run.encounter.chain && foes[0]) out.missed = [...(run.missed ?? []).filter((x) => x !== foes[0].id), foes[0].id].slice(-MISSED_MAX)
  // O museu revive um fóssil para quem vence o chefe dele (os de lá: Omanyte, Kabuto e Aerodactyl em Pewter...).
  const fossils = run.dungeon && kind === 'dboss' && !born ? (featuresOf(data, run).museum?.[run.dungeon.place] ?? []).filter((id) => data.species[id] && (!run.mono || (speciesOf(data, id)?.[4] ?? []).some((t) => run.mono.includes(t)))) : []
  const fossil = fossils.length ? { id: pickOne(fossils, rand), level: foeLevelAt(run.floor), fossil: true } : null
  out.pending = {
    exp, gains, money, levels, joy, drop, story, reward, ...(champion ? { champion: true } : {}),
    ...(picked.length ? { picked } : {}), ...(lost.length ? { lost } : {}), ...(shed ? { shed: true } : {}), ...(dropped ? { pieces } : {}),
    // O capturado ou o ovo que chocou (a mesma tela).
    // No reide, vencendo, o chefe é seu (sem jogar bola).
    capture: run.encounter.raid && foes[0] ? raidPrize(foes[0]) : after.captured && (kind === 'wild' || kind === 'wildboss') ? foes[after.capturedIndex ?? 0] ?? foes[0] : born ?? fossil ?? snag,
    ...(coins ? { coins } : {}),
    ...(fossilFound ? { fossil: fossilFound } : {}),
    ...(loot ? { loot } : {}),
    ...(after.stolen?.some(Boolean) ? { stolen: after.stolen } : {}),
    ...(run.encounter.raid ? { raid: { kind: run.encounter.raid, stars: run.encounter.stars ?? 1, ...(candy ? { candy } : {}), ...(raidShards(run) ? { shards: raidShards(run), type: foes[0]?.tera } : {}) } } : {}),
    // A Poké Ball em que ele foi capturado (o sprite dela na tela da captura).
    ...(after.captured && after.ball ? { ball: after.ball } : {}),
    cards: kind === 'boss' ? pickCards(rand, run.cardCount ?? 3, run.relics ?? []) : null,
    // A loja da cidade: chegando nela, logo antes do chefe (no resto da rota, os Poké Marts do mapa).
    shop: kind !== 'boss' || !CITY_KINDS.includes(run.encounter.boss.kind) ? (atCity(data, out) && !inLeague(data, out) && !townHub(data, out) ? pickShop(rand, data, run.floor, 8, Boolean(run.townMap)) : null) : null,
    // O chefe que acabou de perder (as falas depois da luta) e a missão completa.
    ...(kind === 'boss' || kind === 'rival' ? { beat: { kind: run.encounter.boss.kind, name: run.encounter.boss.name, region: run.encounter.boss.region, ...(run.encounter.boss.game ? { game: run.encounter.boss.game } : {}), ...(kind === 'boss' && bossCity(data, run) ? { city: bossCity(data, run) } : {}) } } : {}),
    ...(mission ? { mission } : {}),
    ...(run.encounter.payback != null ? { payback: run.encounter.payback } : {}),
    ...(funfest ? { funfest } : {}),
    ...(pyramid ? { pyramid } : {}),
    ...(purified.length ? { purified } : {}),
    ...(snag && !born && !fossil ? { snag: true } : {}),
    ...(run.encounter.blackCity ? { blackCity: true } : run.encounter.whiteForest ? { whiteForest: true } : {}),
    ...(run.encounter.totem ? { totem: true } : {}),
    ...(lucky ? { lucky: true } : {}),
    ...(chainNext?.step ? { chain: chainNext.step } : {}),
    ...(chainNext?.end ? { chainEnd: chainNext.end } : {}),
    ...(hm ? { hm } : {}),
    ...(badge ? { badge } : {}),
    ...(pokerus.length ? { pokerus } : {}),
    ...(scale ? { scale: true } : {}),
    ...(questDone != null ? { quest: { id: questDone, prize: QUEST_PRIZE } } : run.encounter.quest ? { quest: { id: run.encounter.foes[0]?.id ?? null, lost: true } } : {}),
    ...(key ? { key } : {}),
    ...(placeReward ? { placeReward } : {}),
    ...(fled ? { fled: roamer } : {}),
    ...(flawless ? { flawless: LEAGUE_FLAWLESS } : {}),
    ...(plot ? { plot } : {}),
    ...(dowsed ? { dowsed } : {}),
  }
  out.encounter = null
  return out
}

function pickCards(rand, count = 3, relics = []) {
  const ids = Object.keys(CARDS)
  const out = []
  while (out.length < count) {
    const id = pickOne(ids, rand)
    if (!out.includes(id)) out.push(id)
  }
  // Às vezes uma relíquia (que você ainda não tem) entra no lugar da última carta.
  const free = Object.keys(RELICS).filter((id) => !relics.includes(id))
  if (free.length && rand() < RELIC_CHANCE) out[out.length - 1] = pickOne(free, rand)
  return out
}

/** Alguém do time (ou guardado) já tem esse item. */
const hasItem = (run, id) => (run.stash ?? []).includes(id) || run.team.some((m) => m.item === id || (m.extras ?? []).includes(id))

/** As bolas e os remédios em escada (do pior ao melhor) e as bolas especiais. */
export const BALL_TIERS = ['poke-ball', 'great-ball', 'ultra-ball']
export const HEAL_TIERS = ['potion', 'super-potion', 'hyper-potion', 'max-potion']
export const SPECIAL_BALLS = ['quick-ball', 'net-ball', 'dusk-ball', 'timer-ball']

/**
 * Um item da escada: conforme o andar, os melhores ficam mais prováveis (um
 * degrau a cada `step` andares; o de baixo nunca some de vez). Bolas: Great
 * Ball em destaque no andar 25 e Ultra Ball no 50; remédios: um degrau a cada 20.
 */
export function tierPick(list, floor, step, rand) {
  const p = Math.min(list.length - 1, floor / step)
  const weights = list.map((_, i) => Math.max(0.08, 1 - Math.abs(i - p)))
  let roll = rand() * weights.reduce((a, b) => a + b, 0)
  for (let i = 0; i < list.length; i++) {
    roll -= weights[i]
    if (roll < 0) return list[i]
  }
  return list[list.length - 1]
}

function pickShop(rand, data, floor, size = 8, hasMap = false) {
  const out = []
  const add = (id) => { if (!out.includes(id)) out.push(id) }
  // Dois tipos de bola (melhores conforme o andar), às vezes uma especial; a Master Ball é rara (um pouco menos lá em cima).
  for (let k = 0; k < 4 && out.length < 2; k++) add(tierPick(BALL_TIERS, floor, 25, rand))
  if (floor >= 5 && rand() < 0.6) add(pickOne(SPECIAL_BALLS, rand))
  if (rand() < Math.min(0.08, 0.01 + floor / 1500)) add('master-ball')
  // Dois remédios (melhores conforme o andar) e, às vezes, Revive.
  const before = out.length
  for (let k = 0; k < 4 && out.length < before + 2; k++) add(tierPick(HEAL_TIERS, floor, 20, rand))
  if (rand() < 0.5) add('revive')
  // O Mapa aparece fácil (até ser comprado).
  if (!hasMap && rand() < TOWN_MAP_CHANCE) add('town-map')
  const ids = Object.keys(SHOP).filter((id) => !BALL_IDS.includes(id) && !HEAL_TIERS.includes(id) && id !== 'revive' && id !== 'town-map' && id !== 'repel')
  // TM e pedra de evolução, às vezes.
  if (data.tms?.length && rand() < 0.6) out.push(`tm:${pickOne(data.tms, rand)}`)
  if (data.stones?.length && rand() < 0.45) out.push(`evo:${pickOne(data.stones, rand)}`)
  if (rand() < MINT_CHANCE) out.push(pickOne(Object.keys(MINTS), rand))
  while (out.length < size) {
    const id = pickOne(ids, rand)
    if (!out.includes(id)) out.push(id)
  }
  // O Repelente sempre à venda (como nos jogos), no fim da lista.
  out.push('repel')
  return out
}

/** O Pokémon capturado na batalha entra no time (replace: posição a trocar com o time cheio). */
/** Quem entra no time ao capturar (o mesmo sorteio da captura): a tela mostra o gênero e a Nature antes de decidir. Igual ao app. */
export function capturedMon(run, into = null) {
  const foe = run.pending?.capture
  if (!foe) return null
  // into: a corrida em que o sorteio avança (na captura de verdade).
  const rand = dice(into ?? { ...run })
  let mon = newMon(foe.id, foe.level, rand, foe.egg ? EGG_IVS : foe.minIv ?? 0, Boolean(foe.shiny))
  // O do Hidden Grotto: com a habilidade oculta.
  if (foe.ha) mon = { ...mon, ha: true }
  // O Pokémon Sombrio roubado continua Sombrio (purifica lutando).
  if (foe.shadow > 0) mon = { ...mon, shadow: foe.shadow }
  // A letra do Unown e o padrão do Vivillon vêm junto.
  if (foe.variant != null) mon = { ...mon, variant: foe.variant }
  // O item que o selvagem segurava vem junto (como nos jogos).
  if (foe.held && foe.item && !mon.item) mon = { ...mon, item: foe.item }
  // O Alfa capturado continua Alfa (maior e mais forte).
  if (foe.alpha) mon = { ...mon, alpha: true }
  // O do Reide Tera continua com o Tera Type dele.
  if (foe.tera) mon = { ...mon, tera: foe.tera }
  // A Poké Ball em que ele foi capturado (ele sai dela nas batalhas).
  if (run.pending?.ball) mon = { ...mon, ball: run.pending.ball }
  // Do ovo da Creche: os 3 melhores IVs do pai passam para o filhote (fica o maior). Igual ao app.
  if (foe.parent?.ivs) mon = { ...mon, ivs: inheritIvs(mon.ivs, foe.parent.ivs) }
  // Synchronize em quem vai na frente: metade das vezes, o capturado vem com a Nature dele.
  const lead = leadOf(run)
  if (!foe.egg && lead && SYNCHRONIZE.includes(lead.id) && rand() < 0.5) mon = { ...mon, nature: lead.nature }
  return mon
}

export function capture(run, replace = null) {
  const foe = run.pending?.capture
  if (!foe) return run
  const out = { ...run, team: [...run.team], pending: { ...run.pending, capture: null } }
  const mon = capturedMon(run, out)
  if (foe.mythic) out.mythics = (run.mythics ?? 0) + 1
  if (out.team.length < teamRoom(out)) out.team.push(mon)
  else if (replace === 'pc') {
    // Time cheio: o capturado vai para o PC (dá para trocar no Centro Pokémon da cidade).
    const pc = pcPut(run, mon)
    if (!pc) return run
    out.pc = pc
  } else if (replace != null && replace >= 0 && replace < out.team.length) {
    // Quem sai do time vai para o PC.
    const pc = pcPut(run, { ...out.team[replace], hp: 1 })
    if (!pc) return run
    out.pc = pc
    out.team[replace] = mon
  } else return run
  addDex(out, foe.id)
  note(out, run, foe.egg ? 'h' : 'c', foe.id, foe.shiny)
  if (foe.shiny) out.shinyCaught = (run.shinyCaught ?? 0) + 1
  return out
}

/**
 * O PC (como nos jogos): os capturados que não cabem no time ficam guardados
 * nele, em PC_BOXES caixas de 6×6 (com nome); no Centro Pokémon da cidade dá
 * para mexer: arrastar um Pokémon para outra vaga (do time ou do PC) troca os
 * dois. Quem está no PC fica curado. run.pc: as vagas (null = vazia).
 * Igual ao app.
 */
export const PC_BOX = 36
export const PC_BOXES = 8
export const PC_SIZE = PC_BOX * PC_BOXES
/** As vagas do PC (null = vazia), PC_SIZE no total. */
export const pcSlots = (run) => Array.from({ length: PC_SIZE }, (_, k) => run.pc?.[k] ?? null)
/** Os guardados (sem as vagas vazias). */
export const pcOf = (run) => (run.pc ?? []).filter(Boolean)
/** O nome da caixa (o que você escolheu ou "Box 1"...). */
export const boxName = (run, box) => run.pcNames?.[box] || `Box ${box + 1}`
/** Sem as vagas vazias do fim (para guardar menos). */
const trimPc = (pc) => { const out = [...pc]; while (out.length && !out[out.length - 1]) out.pop(); return out }
/** O PC com o Pokémon na primeira vaga vazia (null: cheio). */
export function pcPut(run, mon) {
  const pc = pcSlots(run)
  const k = pc.indexOf(null)
  if (k < 0) return null
  pc[k] = mon
  return trimPc(pc)
}
/** Está no Centro Pokémon da cidade (onde fica o PC). */
export const atPc = (run) => Boolean(run.pending?.center && run.pending?.town)
/** Na Creche (o evento do andar): dá para deixar ou buscar o Pokémon. Igual ao app. */
export const atDaycare = (run) => run.pending?.event?.kind === 'daycare'
/**
 * Arrasta um Pokémon (from) para outra vaga (to): { where: 'team' | 'pc', index }.
 * Vaga com alguém: os dois trocam de lugar; vaga vazia: ele vai para lá (na vaga
 * vazia do time, entra no fim do time). O time nunca fica vazio. Igual ao app.
 */
export function pcMove(run, from, to) {
  if (!atPc(run) || !from || !to || (from.where === to.where && from.index === to.index)) return null
  const team = [...run.team]
  const pc = pcSlots(run)
  const get = (l) => (l.where === 'team' ? team[l.index] : pc[l.index]) ?? null
  const set = (l, m) => { if (l.where === 'team') team[l.index] = m; else pc[l.index] = m }
  const a = get(from)
  if (!a || (to.where === 'pc' && !(to.index >= 0 && to.index < PC_SIZE)) || (to.where === 'team' && !(to.index >= 0))) return null
  const b = get(to)
  if (to.where === 'team' && !b) {
    // Na vaga vazia do time: entra no fim (se couber).
    if (from.where === 'team' || team.length >= teamRoom(run)) return null
    set(from, null)
    team.push(a)
  } else {
    set(to, a)
    set(from, b)
  }
  const nextTeam = team.filter(Boolean).map((m) => ({ ...m, hp: from.where === 'pc' || to.where === 'pc' ? 1 : m.hp }))
  if (!nextTeam.length) return null
  return { ...run, team: nextTeam, pc: trimPc(pc.map((m) => (m ? { ...m, hp: 1 } : null))) }
}
/**
 * Organiza a caixa (as vagas cheias primeiro): pelo número da Pokédex
 * ('dex'), pelo nível (do maior para o menor) ou pelo tipo (o primeiro tipo,
 * depois o número). Igual ao app.
 */
export const PC_SORTS = ['dex', 'level', 'type']
export function sortBox(run, box, by, data) {
  if (!(box >= 0 && box < PC_BOXES) || !PC_SORTS.includes(by)) return run
  const pc = pcSlots(run)
  const start = box * PC_BOX
  const mons = pc.slice(start, start + PC_BOX).filter(Boolean)
  const type = (m) => speciesOf(data, m.id)?.[4]?.[0] ?? 'zzz'
  mons.sort((a, b) => (by === 'level' ? b.level - a.level || a.id - b.id : by === 'type' ? type(a).localeCompare(type(b)) || a.id - b.id : a.id - b.id || b.level - a.level))
  for (let k = 0; k < PC_BOX; k++) pc[start + k] = mons[k] ?? null
  return { ...run, pc: trimPc(pc) }
}
/** Os fundos das caixas do PC (como nos jogos). Igual ao app. */
export const PC_WALLS = ['classic', 'forest', 'cave', 'sea', 'desert', 'snow', 'volcano', 'night']
/** O fundo da caixa. */
export const boxWall = (run, box) => (PC_WALLS.includes(run.pcWalls?.[box]) ? run.pcWalls[box] : PC_WALLS[box % PC_WALLS.length])
/** Troca o fundo da caixa pelo seguinte. */
export function nextWall(run, box) {
  if (!(box >= 0 && box < PC_BOXES)) return run
  const walls = Array.from({ length: PC_BOXES }, (_, k) => boxWall(run, k))
  walls[box] = PC_WALLS[(PC_WALLS.indexOf(walls[box]) + 1) % PC_WALLS.length]
  return { ...run, pcWalls: walls }
}
/** O apelido (até 12 letras; vazio tira) de quem está no time ou no PC: { where: 'team' | 'pc', index }. */
export function setNick(run, at, nick) {
  const clean = String(nick ?? '').trim().slice(0, 12)
  const put = (m) => { const { nick: _old, ...rest } = m; return clean ? { ...rest, nick: clean } : rest }
  if (at?.where === 'team' && run.team[at.index]) return { ...run, team: run.team.map((m, k) => (k === at.index ? put(m) : m)) }
  if (at?.where === 'pc' && run.pc?.[at.index]) return { ...run, pc: run.pc.map((m, k) => (k === at.index && m ? put(m) : m)) }
  return run
}
/** O jogo da corrida (1º, 2º...): cada um é um degrau de dificuldade (GAME_TIER). */
export const gameOf = (run) => tierOf(run) + 1
/** O próximo chefe é a primeira da Elite dos Quatro: depois dele, as lutas da Liga vêm uma atrás da outra. */
export function leagueAhead(data, run) {
  const leaders = data?.bosses?.[run.boss?.region]?.leaders
  if (!leaders) return false
  return leaders[run.boss.step]?.kind === 'elite' && leaders[run.boss.step - 1]?.kind !== 'elite'
}

/** Dá nome à caixa (até 16 letras; vazio volta ao "Box N"). */
export function renameBox(run, box, name) {
  if (!(box >= 0 && box < PC_BOXES)) return run
  const names = Array.from({ length: PC_BOXES }, (_, k) => run.pcNames?.[k] ?? '')
  names[box] = String(name ?? '').trim().slice(0, 16)
  return { ...run, pcNames: names }
}

/**
 * A Pokédex da corrida: quem você já teve (o inicial, os capturados, os
 * trocados e os chocados). A cada marca, um prêmio.
 */
export const DEX_REWARDS = [
  { at: 5, item: 'great-ball', count: 3, money: 200 },
  { at: 10, item: 'ultra-ball', count: 3, money: 400 },
  { at: 15, item: 'max-potion', count: 2, money: 700 },
  { at: 20, item: 'revive', count: 3, money: 1000 },
  { at: 30, item: 'master-ball', count: 1, money: 2000 },
]
export const dexOf = (run) => run.dex ?? (run.starter != null ? [run.starter] : [])
/** O prêmio que entrar com id daria (null se ele já está na Pokédex ou não chega numa marca). */
export function dexRewardFor(run, id) {
  const dex = dexOf(run)
  if (dex.includes(id)) return null
  return DEX_REWARDS.find((r) => r.at === dex.length + 1) ?? null
}
function addDex(out, id) {
  const reward = dexRewardFor(out, id)
  if (dexOf(out).includes(id)) return
  out.dex = [...dexOf(out), id]
  if (!reward) return
  out.bag = { ...out.bag, [reward.item]: (out.bag[reward.item] ?? 0) + reward.count }
  out.money += reward.money
}

/**
 * As MOs (HMs), uma por insígnia até a 7ª. Cut abre um caminho escondido; Flash ilumina cavernas; Surf deixa ir para o
 * mar; Rock Smash quebra uma rocha (um selvagem raro de pedra); Dive leva ao fundo do mar; Strength empurra uma pedra
 * (um treinador forte, que sempre deixa um item); Waterfall sobe a cachoeira do Mar até a gruta atrás dela.
 */
/** O TM que o líder dá junto com a insígnia (como nos jogos): um golpe do tipo do ginásio (o seguinte a cada insígnia). Igual ao app. */
export const GYM_TMS = {
  normal: ['facade', 'body-slam', 'hyper-voice'], fire: ['flamethrower', 'fire-blast', 'overheat'], water: ['water-pulse', 'surf', 'scald'], grass: ['giga-drain', 'energy-ball'],
  electric: ['shock-wave', 'thunderbolt', 'volt-switch'], ice: ['icy-wind', 'ice-beam', 'avalanche'], fighting: ['brick-break', 'aura-sphere'], poison: ['sludge-bomb', 'venoshock'],
  ground: ['dig', 'earthquake', 'bulldoze'], flying: ['aerial-ace', 'air-slash', 'acrobatics'], psychic: ['psychic', 'psyshock'], bug: ['u-turn', 'struggle-bug', 'x-scissor'],
  rock: ['rock-tomb', 'stone-edge', 'rock-slide'], ghost: ['shadow-ball', 'hex', 'shadow-claw'], dragon: ['dragon-claw', 'dragon-pulse', 'dragon-tail'], dark: ['dark-pulse', 'payback', 'snarl'],
  steel: ['iron-tail', 'flash-cannon', 'steel-wing'], fairy: ['dazzling-gleam', 'draining-kiss'],
}
/**
 * O desenho oficial da insígnia de cada líder (sprites/badges, do PokeAPI): Kanto, Johto, Hoenn, Sinnoh, Unova, Kalos,
 * Galar, Liga Laranja e Paldea. Sem desenho (Alola, Hisui, os spin-offs), fica o losango na cor do tipo. Igual ao app.
 */
export const BADGE_ART = { Brock: 1, Misty: 2, 'Lt. Surge': 3, Erika: 4, Koga: 5, Janine: 5, Sabrina: 6, Blaine: 7, Giovanni: 8, Blue: 8, Falkner: 9, Bugsy: 10, Whitney: 11, Morty: 12, Chuck: 13, Jasmine: 14, Pryce: 15, Clair: 16, Roxanne: 17, Brawly: 18, Wattson: 19, Flannery: 20, Norman: 21, Winona: 22, 'Tate & Liza': 23, Wallace: 24, Juan: 24, Roark: 25, Gardenia: 26, Maylene: 27, Wake: 28, Fantina: 29, Byron: 30, Candice: 31, Volkner: 32, Cilan: 33, Lenora: 34, Cheren: 34, Roxie: 35, Burgh: 36, Elesa: 37, Clay: 38, Skyla: 39, Brycen: 40, Drayden: 41, Marlon: 42, Viola: 43, Grant: 44, Korrina: 45, Ramos: 46, Clemont: 47, Valerie: 48, Olympia: 49, Wulfric: 50, Milo: 51, Nessa: 52, Kabu: 53, Bea: 54, Allister: 55, Opal: 56, Gordie: 57, Melony: 58, Piers: 59, Raihan: 60, Cissy: 66, Danny: 67, Rudy: 68, Luana: 69, Katy: 70, Brassius: 71, Iono: 72, Kofu: 73, Larry: 74, Ryme: 75, Tulip: 76, Grusha: 77 }
export const badgeArt = (name) => BADGE_ART[name] ?? null

/** O TM do líder vencido (o n-ésimo da lista do tipo, pelas insígnias), ou null. */
export function gymTmOf(data, type, badges) {
  const list = (GYM_TMS[type] ?? []).filter((m) => (data.tms ?? []).includes(m))
  return list.length ? list[(Math.max(1, badges) - 1) % list.length] : null
}
/** Parou a evolução (como apertar B nos jogos): ele volta a ser o de antes; tenta de novo no próximo nível. Igual ao app. */
export function cancelEvolution(run, index, from) {
  const mon = run.team[index]
  const p = run.pending
  if (!mon || !p?.levels?.some((l) => l.index === index && l.evolved)) return run
  return { ...run, team: run.team.map((m, i) => (i === index ? { ...m, id: from } : m)), pending: { ...p, levels: p.levels.map((l) => (l.index === index && l.evolved ? { ...l, evolved: null, stopped: true } : l)) } }
}
export const HM_BADGES = { 1: 'cut', 2: 'flash', 3: 'surf', 4: 'rock-smash', 5: 'dive', 6: 'strength', 7: 'waterfall' }
/** Tem a MO: ganhou com a insígnia ou um Pokémon do time sabe o golpe (não precisa passar do ginásio). */
export const hasHm = (run, hm) => (run.hms ?? []).includes(hm) || (run.team ?? []).some((m) => (m?.moves ?? []).includes(hm))
/** A MO que falta para ir por este caminho (null se nada falta): o mar pede Surf; o fundo do mar, Dive. */
export function hmNeeded(run, node) {
  const deep = (node?.biome === 'underwater' && run.route?.biome !== 'underwater') || (node?.kind === 'dungeon' && node.scene === 'underwater')
  const place = node?.kind === 'dungeon' ? node.scene : null
  const need = deep ? 'dive' : place === 'water' ? 'surf' : place === 'waterfall' ? 'waterfall' : null
  return need && !hasHm(run, need) ? need : null
}
export const nodeBlocked = (run, node) => hmNeeded(run, node) != null || (node?.kind === 'safari' && (run.money ?? 0) < SAFARI_FEE) || (node?.needs != null && !hasKey(run, node.needs)) || (node?.blocker != null && !hasKey(run, node.blocker))
/** Cut: uma vez por rota, corta a árvore e abre um caminho escondido (um selvagem raro do lugar). null se não dá. */
export function cutPath(run) {
  const route = run.route
  if (!hasHm(run, 'cut') || !route || route.options.length < 2 || run.encounter || run.pending || run.cutLeg === (run.leg ?? 1)) return null
  return { ...run, cutLeg: run.leg ?? 1, route: { ...route, options: [...route.options, { kind: 'wild', biome: route.biome, rare: true, cut: true }] } }
}
/** Onde há rochas para quebrar (Rock Smash) e pedras para empurrar (Strength). */
export const SMASH_BIOMES = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'desert', 'dunes', 'ruins', 'volcano', 'waterfall']
export const STRENGTH_BIOMES = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'ruins', 'temple', 'waterfall']
const hmPathOk = (run, hm, biomes, leg) => {
  const route = run.route
  return hasHm(run, hm) && route && biomes.includes(route.biome) && route.options.length >= 2 && !route.town && !run.encounter && !run.pending && run[leg] !== (run.leg ?? 1)
}
/** Rock Smash: uma vez por rota, nos lugares de pedra, quebra a rocha e aparece um selvagem raro de lá. null se não dá. */
export function smashPath(run) {
  if (!hmPathOk(run, 'rock-smash', SMASH_BIOMES, 'smashLeg')) return null
  return { ...run, smashLeg: run.leg ?? 1, route: { ...run.route, options: [...run.route.options, { kind: 'wild', biome: run.route.biome, rare: true, smash: true }] } }
}
/** Strength: uma vez por rota, nas cavernas e montanhas, empurra a pedra e abre o caminho de um treinador forte (sempre deixa um item). */
export function strengthPath(run) {
  if (!hmPathOk(run, 'strength', STRENGTH_BIOMES, 'strengthLeg')) return null
  return { ...run, strengthLeg: run.leg ?? 1, route: { ...run.route, options: [...run.route.options, { kind: 'ace', strength: true }] } }
}

/** Dupla de treinadores: chance de um treinador vir acompanhado. */
export const DOUBLE_CHANCE = 0.2
/** Na dupla de treinadores, quantos de cada um (os dois juntos: no máximo 6, o limite da batalha). Igual ao app. */
export const PAIR_TEAM = 3
/** A partir deste andar, a dupla de treinadores é batalha dupla de verdade (2 contra 2), se você tem 2 de pé. */
export const DOUBLE_FLOOR = 15
export const isDoubleBattle = (run) => Boolean(run.encounter?.pair) && run.floor >= DOUBLE_FLOOR && run.team.filter((m) => (m.hp ?? 1) > 0).length >= 2
/** A revanche: o Campeão vencido vem com o time de alguns andares à frente. */
export const REMATCH_FLOORS = 5
/** Na cidade: entra no Poké Mart (o estoque dela; CONTINUAR volta para a cidade). */
export function townShop(run) {
  if (!run.town || run.encounter || run.pending) return run
  return { ...run, pending: { shop: run.town.shop } }
}
/** Na cidade: o Centro Pokémon cura o time todo, até quem desmaiou (de graça). */
export function townCenter(run) {
  if (!run.town || run.encounter || run.pending) return run
  return { ...run, scene: 'center', team: run.team.map((m) => ({ ...m, hp: 1 })), pending: { center: true, town: true } }
}

/** O começo da rota de agora (o andar depois da última cidade). */
export const legOf = (run) => run.floor - routePos(run) - (run.detour ?? 0)
/** A área do Nuzlocke (um capturado em cada): a rota, a cidade dela ou o lugar (caverna, floresta...) em que você está. Igual ao app. */
/**
 * Nuzlocke: a área já deu o encontro dela (vale para sempre na corrida: voltar
 * para a floresta ou para a caverna não dá outra captura). Igual ao app.
 */
export const areaUsed = (run) => (run.caughtAreas ?? []).includes(nuzlockeArea(run)) || run.caughtArea === nuzlockeArea(run)
export const nuzlockeArea = (run) => `${legOf(run)}:${run.dungeon?.place ?? (routePos(run) >= ROUTE_LENGTH ? 'city' : 'route')}`

/** O rival da região que aparece de surpresa: o último que você já enfrentou na história (ou o primeiro). null se a região não tem rival. */
export function rivalBoss(data, run) {
  const game = data.bosses[run.boss.region]
  const rivals = game.leaders.map((l, k) => [l, k]).filter(([l]) => l.kind === 'rival' && !l.guest)
  if (!rivals.length) return null
  const met = rivals.filter(([, k]) => k < run.boss.step)
  return withRivalStarter(data, run, { region: game.region, game: game.game, ...(met.length ? met[met.length - 1] : rivals[0])[0] })
}

export function rematchBoss(data, run) {
  const game = data.bosses[run.rematch?.region ?? run.boss.region]
  const champ = game.leaders.find((l) => l.kind === 'champion') ?? game.leaders[game.leaders.length - 1]
  return { region: game.region, game: game.game, ...champ }
}

/**
 * A Creche (na cidade): deixa um Pokémon, ele ganha um nível por andar; buscando
 * depois de DAYCARE_EGG andares, vem junto um ovo (a forma básica dele, com IVs bons), que vai no time (🥚, ocupando
 * uma vaga, sem lutar) e choca depois de EGG_BATTLES vitórias. Igual ao app.
 */
/** O que o ovo da Creche leva de quem ficou lá: os IVs e os golpes (para o filhote herdar). Igual ao app. */
export const parentOf = (mon) => ({ id: mon.id, ivs: Object.fromEntries(STATS.map((s) => [s, mon.ivs?.[s] ?? 0])), moves: [...(mon.moves ?? [])] })
/** Os 3 melhores IVs do pai (empate: na ordem dos atributos) passam para o filhote, ficando o maior. */
export function inheritIvs(ivs, parent) {
  const best = [...STATS].sort((a, b) => (parent[b] ?? 0) - (parent[a] ?? 0) || STATS.indexOf(a) - STATS.indexOf(b)).slice(0, 3)
  return Object.fromEntries(STATS.map((s) => [s, best.includes(s) ? Math.max(ivs?.[s] ?? 0, parent[s] ?? 0) : ivs?.[s] ?? 0]))
}
/** Os golpes do filhote (como nos jogos): os do pai que ele aprende (de ovo ou por nível) primeiro e, no resto, os do
 * nível dele. learnset: os golpes da espécie ([golpe, método, nível]); own: os do nível. Até 4. Igual ao app. */
export function eggMoves(parentMoves, learnset, own) {
  const can = new Set(learnset.filter((m) => m[1] === 'egg' || m[1] === 'level-up').map((m) => m[0]))
  const out = []
  for (const m of [...(parentMoves ?? []).filter((x) => can.has(x)), ...own]) if (!out.includes(m) && out.length < 4) out.push(m)
  return out
}
export const DAYCARE_EGG = 4
export const EGG_BATTLES = 10
/** Vagas para Pokémon no time: cada ovo ocupa uma. */
export const teamRoom = (run) => MAX_TEAM - (run.eggs?.length ?? 0)
export const EGG_IVS = 20
export const EGG_LEVEL = 5
export function leaveDaycare(run, index, data = null) {
  if (data && !daycareHere(data, run) && !atDaycare(run)) return null
  if (run.daycare || run.team.length < 2 || !run.team[index]) return null
  const team = run.team.filter((_, i) => i !== index)
  return { ...run, team, daycare: { mon: run.team[index], floor: run.floor } }
}
export function takeDaycare(run, data) {
  const care = run.daycare
  // O Pokémon volta para o time e, com o ovo pronto, ele também precisa de uma vaga.
  const egg = care && Math.max(0, run.floor - care.floor) >= DAYCARE_EGG
  if (!care || run.team.length + (egg ? 1 : 0) >= teamRoom(run)) return null
  const out = { ...run, daycare: null }
  const rand = dice(out)
  const steps = Math.max(0, run.floor - care.floor)
  const [grown] = levelTo(care.mon, care.mon.level + steps, data, rand, regionOf(data, run))
  out.team = [...run.team, grown]
  // O ovo leva o que o filhote herda (como nos jogos): os IVs e os golpes de quem ficou na Creche.
  if (steps >= DAYCARE_EGG) out.eggs = [...(run.eggs ?? []), { id: baseForm(data, care.mon.id), left: EGG_BATTLES, parent: parentOf(care.mon) }]
  return out
}

/** Mais uma vitória para os ovos; o primeiro pronto choca (se a captura da luta não ocupou a vez, ele espera a próxima). */
function hatch(out, captured) {
  if (!out.eggs?.length) return null
  const eggs = out.eggs.map((e) => ({ ...e, left: Math.max(0, e.left - 1) }))
  const ready = captured ? -1 : eggs.findIndex((e) => e.left <= 0)
  const egg = ready >= 0 ? eggs.splice(ready, 1)[0] : null
  const born = egg ? { id: egg.id, level: EGG_LEVEL, egg: true, ...(egg.mystery ? { mystery: true } : {}), ...(egg.shiny ? { shiny: true } : {}), ...(egg.parent ? { parent: egg.parent } : {}) } : null
  out.eggs = eggs
  return born
}

/** Solta o capturado (o time está cheio e você não quer trocar ninguém). */
export const skipCapture = (run) => (run.pending ? { ...run, pending: { ...run.pending, capture: null } } : run)

/** A troca: quem está na posição index vai e vem o oferecido, TRADE_LEVELS níveis acima (evolui se der), com o item dele. */
export const TRADE_LEVELS = 3
/** Quem evolui ao ser trocado (como nos jogos): chega já evoluído, seja qual for o nível. */
export const TRADE_EVOS = { 64: 65, 67: 68, 75: 76, 93: 94, 525: 526, 533: 534, 708: 709, 710: 711 }
/**
 * Quem vem de uma troca chega com o apelido e o nome do treinador de antes (o OT), como nos jogos. Os das
 * trocas famosas têm o apelido de lá; os outros, um da lista. Não gasta o sorteio da corrida. Igual ao app.
 */
export const TRADE_NICKS = { 122: 'Marcel', 124: 'Zynx', 83: "Ch'Ding", 108: 'Marc', 101: 'Doris', 114: 'Tangeny', 86: 'Sailor', 30: 'Rickey', 33: 'Spot', 63: 'Abby', 66: 'Muscle', 296: 'Makit', 415: 'Cherry' }
export const TRADE_NAMES = ['Buddy', 'Lucky', 'Sunny', 'Pip', 'Coco', 'Biscuit', 'Nugget', 'Mochi', 'Pepper', 'Ziggy', 'Bubbles', 'Rocky']
export const TRADE_OTS = ['Turner', 'Doris', 'Clifton', 'Norma', 'Mallory', 'Kimi', 'Sid', 'Tyler', 'Emy', 'Haden', 'Garret', 'Wendy']
export function tradeTag(run, id) {
  const k = { seed: run.seed, floor: run.floor * 31 + (run.trades ?? 0) }
  const nick = TRADE_NICKS[id] ?? TRADE_NAMES[Math.floor(followRoll(k, 2246822519) * TRADE_NAMES.length)]
  return { nick, ot: TRADE_OTS[Math.floor(followRoll(k, 3266489917) * TRADE_OTS.length)] }
}
/** O oferecido entra no lugar de quem foi: TRADE_LEVELS acima (sem passar do limite de nível), evoluído pela troca, com mais XP dali em diante. */
function tradeIn(run, out, index, offer, data, exact = false) {
  const mon = run.team[index]
  const rand = dice(out)
  const cap = levelCapOf(data, run)
  const level = Math.max(mon.level, Math.min(mon.level + TRADE_LEVELS, cap ?? Infinity))
  // Na rota vem a forma do nível dele; o morador da cidade dá exatamente o que ofereceu.
  const fresh = newMon(exact ? offer.id : devolve(data, offer.id, mon.level), mon.level, rand, 10, Boolean(offer.shiny))
  let [grown] = levelTo(fresh, level, data, rand, regionOf(data, run))
  if (TRADE_EVOS[grown.id] && data.species[TRADE_EVOS[grown.id]]) grown = { ...grown, id: TRADE_EVOS[grown.id] }
  out.team[index] = { ...grown, traded: true, ...tradeTag(run, grown.id), item: mon.item ?? null, extras: mon.extras ?? [] }
  addDex(out, grown.id)
}
export function tradeMon(run, index, data) {
  const offer = run.pending?.trade
  const mon = run.team[index]
  if (!offer || !mon) return run
  const out = { ...run, team: [...run.team], pending: { ...run.pending, trade: null }, trades: (run.trades ?? 0) + 1 }
  tradeIn(run, out, index, offer, data)
  return out
}

/**
 * A troca da cidade (as trocas com moradores dos jogos): só nas cidades que
 * têm uma, com os Pokémon de lá (em Pewter, um Abra por um Mr. Mime). Uma por
 * cidade; serve qualquer estágio da linha pedida. Igual ao app.
 */
/** A família (a primeira forma da linha): a troca aceita o pedido em qualquer estágio. */
export const familyOf = (data, id) => devolve(data, id, 0)
/** A troca da cidade de agora, como nos jogos (FEATURES.trade: quem o morador quer e quem ele dá); null se lá não tem. */
function townTradeOffer(run, data, rand) {
  const trade = featuresOf(data, run).trade
  if (!trade || !data.species[trade[0]] || !data.species[trade[1]]) return null
  if (run.mono && !(speciesOf(data, trade[1])?.[4] ?? []).some((t) => run.mono.includes(t))) return null
  return { want: trade[0], give: trade[1], ...(rand() < SHINY_CHANCE * (run.shinyRate ?? 1) ? { shiny: true } : {}) }
}
/** Quem do time serve para a troca da cidade (posições). */
export function townTradeable(run, data) {
  const offer = run.town?.trade
  if (!offer || offer.done || run.encounter || run.pending) return []
  return run.team.map((m, i) => i).filter((i) => !run.team[i].egg && familyOf(data, run.team[i].id) === familyOf(data, offer.want))
}
/** Faz a troca da cidade com quem está na posição index. */
export function townTrade(run, index, data) {
  if (!townTradeable(run, data).includes(index)) return run
  const offer = run.town.trade
  const out = { ...run, team: [...run.team], town: { ...run.town, trade: { ...offer, done: true } }, trades: (run.trades ?? 0) + 1 }
  tradeIn(run, out, index, { id: offer.give, shiny: offer.shiny }, data, true)
  out.town.trade.got = out.team[index].id
  return out
}

/**
 * O Safari (como nos jogos): um caminho sem batalha nas rotas que têm um
 * (FEATURES.safari: Safari Zone, Great Marsh). Você paga a entrada e recebe SAFARI_BALLS Safari Balls; aparecem até
 * SAFARI_ENCOUNTERS Pokémon raros, um de cada vez. Em cada um: jogar a bola, a
 * isca (ele foge menos, mas fica mais difícil de pegar) ou a pedra (mais fácil
 * de pegar, mas foge mais). Igual ao app.
 */
export const SAFARI_FEE = 500
export const SAFARI_BALLS = 10
export const SAFARI_ENCOUNTERS = 5
export const SAFARI_FLEE = 0.15
export const SAFARI_MONS = [113, 115, 123, 127, 128, 147, 111, 102, 114, 214, 203, 241, 234, 193, 453, 455, 451, 108, 84, 46, 29, 32, 25, 440]
/** Quem pode aparecer no Safari desta corrida (no Monotipo, só os do tipo). */
export const safariPool = (run, data) => SAFARI_MONS.filter((id) => data.species[id] && (!run.mono || (speciesOf(data, id)?.[4] ?? []).some((t) => run.mono.includes(t))))
/** As chances de agora: de a Safari Ball pegar e de ele fugir depois da sua jogada. */
export function safariRates(data, safari) {
  if (!safari?.mon) return { catch: 0, flee: 0 }
  const base = Math.min(0.9, 0.2 + ((speciesOf(data, safari.mon.id)?.[5] ?? 45) / 255) * 0.6)
  const mood = safari.mood
  return { catch: Math.min(0.95, base * (mood === 'angry' ? 1.6 : mood === 'eating' ? 0.6 : 1)), flee: Math.min(0.9, SAFARI_FLEE * (mood === 'angry' ? 2 : mood === 'eating' ? 0.35 : 1)) }
}
/** O próximo Pokémon do Safari (mon: null quando acabaram as bolas ou os encontros). */
function safariNext(safari, run, data, rand) {
  const pool = safariPool(run, data)
  if (!(safari.balls > 0) || !(safari.left > 0) || !pool.length) return { ...safari, mon: null, mood: null }
  const id = pool[Math.floor(rand() * pool.length)]
  const shiny = rand() < SHINY_CHANCE * (run.shinyRate ?? 1)
  return { ...safari, left: safari.left - 1, mood: null, mon: { id, level: foeLevelAt(run.floor), ...(shiny ? { shiny: true } : {}) } }
}
/** Uma jogada no Safari: 'ball', 'bait', 'rock' ou 'run' (deixa este e procura outro). */
export function safariAct(run, data, action) {
  const safari = run.pending?.safari
  if (!safari?.mon || run.pending.capture) return run
  const out = { ...run }
  const rand = dice(out)
  let next = { ...safari, last: null, lastId: safari.mon.id }
  if (action === 'ball') {
    if (!(safari.balls > 0)) return run
    next.balls = safari.balls - 1
    if (rand() < safariRates(data, safari).catch) {
      const capture = { id: safari.mon.id, level: safari.mon.level, ...(safari.mon.shiny ? { shiny: true } : {}) }
      out.pending = { ...run.pending, capture, ball: 'safari-ball', safari: safariNext({ ...next, caught: (safari.caught ?? 0) + 1, last: 'caught' }, out, data, rand) }
      return out
    }
    next.last = 'broke'
  } else if (action === 'bait') next = { ...next, mood: 'eating', last: 'bait' }
  else if (action === 'rock') next = { ...next, mood: 'angry', last: 'rock' }
  else if (action === 'run') {
    out.pending = { ...run.pending, safari: safariNext({ ...next, last: 'left' }, out, data, rand) }
    return out
  } else return run
  // Depois da sua jogada, ele pode fugir (sem bolas, o Safari acaba).
  if (!(next.balls > 0)) next = { ...next, mon: null, mood: null }
  else if (rand() < safariRates(data, next).flee) next = safariNext({ ...next, last: 'fled' }, out, data, rand)
  out.pending = { ...run.pending, safari: next }
  return out
}
/** Sai do Safari (as bolas que sobraram ficam lá). */
export const leaveSafari = (run) => (run.pending?.safari ? { ...run, pending: { ...run.pending, safari: null } } : run)
/** Sorteia os caminhos do andar de novo (melhoria "reroll": algumas vezes por corrida). null se não dá. */
export function rerollRoute(run, data) {
  if (!((run.rerolls ?? 0) > 0) || !run.route || run.encounter || run.pending) return null
  const out = { ...run, rerolls: run.rerolls - 1 }
  out.route = routeOptions(out, data, dice(out))
  return out
}

/** Recusa a troca. */
/**
 * O clima de cada lugar (chances): sol e areia no deserto, chuva no mar e no
 * pântano, neve na neve, sol no vulcão; às vezes sol ou chuva na grama, na
 * floresta e na cidade. Lugares fechados (todas as cavernas e grutas, esgoto,
 * torre, ginásio, Liga) sem clima: lá dentro não chove. Igual ao app.
 */
export const SCENE_WEATHER = {
  desert: [['sand', 0.6], ['sun', 0.25]], volcano: [['sun', 0.6]], snow: [['snow', 0.65]],
  beach: [['sun', 0.35], ['rain', 0.25]], water: [['rain', 0.55], ['sun', 0.1]], swamp: [['rain', 0.5]],
  grass: [['sun', 0.15], ['rain', 0.15]], forest: [['rain', 0.2], ['sun', 0.1]], mountain: [['sun', 0.1]],
  sky: [['sun', 0.2], ['rain', 0.2]], city: [['rain', 0.12], ['sun', 0.12]],
  ruins: [['sun', 0.15]], flowers: [['sun', 0.25], ['rain', 0.1]], dunes: [['sand', 0.55]], bamboo: [['rain', 0.2], ['sun', 0.1]],
  lake: [['rain', 0.7]], lakeside: [['sun', 0.2], ['rain', 0.2]], acuity: [['snow', 0.65]], wildarea: [['sun', 0.2], ['rain', 0.2]], skypillar: [['sun', 0.2]],
}
/** A música do mapa (andando na rota e na cidade): um tema original por região, mais calmo. Igual ao app. */
export const MAP_REGIONS = ['kanto', 'johto', 'hoenn', 'sinnoh', 'unova', 'kalos', 'alola', 'galar', 'paldea', 'hisui', 'orre', 'fiore', 'almia', 'oblivia', 'kitakami', 'blueberry', 'sevii', 'armor', 'crown', 'orange']
export function mapMusic(data, run) {
  const region = regionOf(data, run)?.toLowerCase()
  return region == null ? null : `map_${MAP_REGIONS.includes(region) ? region : 'kanto'}`
}
/** A música das batalhas da corrida (selvagens e treinadores; os chefes têm a deles): o tema da região, o mesmo do mapa. Igual ao app. */
export const battleMusic = (data, run) => mapMusic(data, run) ?? 'map_kanto'
/**
 * Quem cura fora da cidade (a Enfermeira Joy só fica no Centro Pokémon da
 * cidade): um por andar, sempre o mesmo para a mesma corrida e andar. Igual ao app.
 */
export const HEALERS = [['sd-pokemonbreederf', 'Pokémon Breeder'], ['sd-doctor', 'Doctor'], ['sd-pokemonrangerf', 'Pokémon Ranger'], ['sd-aromalady', 'Aroma Lady']]
export const healerOf = (run) => HEALERS[((run.seed ?? 0) + run.floor) % HEALERS.length]
/** Os lugares da cidade (onde ficam o Poké Mart e a Enfermeira Joy). */
export const inTown = (scene) => isCity(scene) || scene === 'center' || scene === 'tower' || String(scene).startsWith('gym-') || String(scene).startsWith('champion-')

/** As estações (como no Black & White: mudam a cada mês) e a noite (pelo relógio de verdade). */
export const SEASONS = ['spring', 'summer', 'autumn', 'winter']
/** Os tipos que aparecem mais em cada estação e à noite. */
export const SEASON_TYPES = { spring: ['grass', 'fairy'], summer: ['fire', 'water'], autumn: ['bug', 'ground'], winter: ['ice'] }
export const NIGHT_TYPES = ['ghost', 'dark']
/**
 * Quem só aparece de noite ou só de dia (como nos jogos de Johto em diante): Hoothoot, Gastly, Murkrow,
 * Misdreavus, Spinarak, Oddish... à noite; Pidgey, Ledyba, Sentret, Sunkern, Caterpie... de dia. Só vale com a
 * hora de quem joga (node.night). Igual ao app.
 */
export const NIGHT_ONLY = [163, 164, 92, 93, 198, 200, 167, 168, 43, 44, 269, 290, 425, 426, 570, 571, 714, 734, 735, 821]
export const DAY_ONLY = [16, 165, 166, 161, 162, 191, 10, 13, 187, 263, 396, 504, 505, 506, 731, 819, 761]
/** Neve só onde é lugar de neve e areia só onde é deserto (fora os lugares do mapa que têm isso nos jogos: CLIMATE). Igual ao app. */
export const SNOW_SCENES = ['snow', 'acuity']
export const SAND_SCENES = ['desert', 'dunes']
/** A hora e a estação de agora: noite das 19h às 6h; a estação pelo mês (jan primavera, fev verão, mar outono, abr inverno...). */
/**
 * A Pokédex de habitat (como a de Diamond/Pearl e a de Legends: Arceus): onde a espécie vive (os lugares da rota),
 * se só sai de dia ou à noite e se é o surto de hoje (day: o dia de clockOf). Igual ao app.
 */
export function habitatOf(data, id, day = null) {
  return { places: data.species[id]?.[6] ?? [], time: DAY_ONLY.includes(id) ? 'day' : NIGHT_ONLY.includes(id) ? 'night' : null, outbreak: day != null && outbreakOf(data, day) === id }
}

export function clockOf(date = new Date()) {
  const hour = date.getHours()
  // day: o dia de quem joga (muda à meia-noite; o surto do dia).
  // dusk: o crepúsculo (17h e 18h), antes da noite (o Lycanroc do Crepúsculo).
  return { night: hour >= 19 || hour < 6, dusk: hour >= 17 && hour < 19, season: SEASONS[date.getMonth() % 4], day: Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000) }
}

/** Os lugares a céu aberto: só neles o clima do lugar (chuva, sol forte, areia, neve) acontece sozinho. Igual ao app. */
export const OPEN_SCENES = ['grass', 'forest', 'water', 'beach', 'swamp', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'dunes', 'bamboo', 'lake', 'lakeside', 'acuity', 'wildarea', 'skypillar', 'spearpillar', 'bridge', 'park']
/**
 * O clima é sorteado uma vez, no primeiro andar da rota (ou ao entrar num lugar), e fica o mesmo até o fim dela: não
 * muda de andar para andar. A chave do sorteio: o andar em que a rota começou; num lugar, o andar em que você entrou.
 */
export const climateKey = (run) => (run.dungeon ? (run.dungeon.start ?? run.floor) + 7919 : legOf(run))
/** O clima da rota atrai Pokémon diferentes: os tipos que aparecem mais (e passam a aparecer ali) com cada clima. Igual ao app. */
/** Quanto o clima puxa os selvagens dos tipos dele (por cima do peso dos tipos do lugar). */
export const WEATHER_WEIGHT = 3
export const WEATHER_TYPES = { rain: ['water', 'electric', 'bug'], sun: ['fire', 'grass', 'ground'], sand: ['rock', 'ground', 'steel'], snow: ['ice'] }
/** Os efeitos de lugar que vêm do céu: como o clima, só a céu aberto. */
export const SKY_FIELDS = ['storm', 'aurora', 'wind', 'fog']
/** Os efeitos de lugar que atraem Pokémon: na neblina aparecem mais Fantasma. */
export const FIELD_TYPES = { fog: ['ghost'] }
/**
 * O clima único desta rota ou deste lugar, como nos jogos (tool/factory_routes.py, CLIMATE): a chuva sem parar no
 * Lake of Rage, as cinzas da Route 113, o Diamond Dust de Snowpoint, as Moon Stones caindo no Mt. Moon... { w, f } ou
 * null (aí vale o clima normal do tipo de lugar). Nas arenas (ginásio, Liga) e na cidade não vale. Igual ao app.
 */
export function climateOf(data, run, scene = '') {
  const climate = data ? featuresOf(data, run).climate : null
  if (!climate || String(scene).startsWith('gym-') || String(scene).startsWith('champion-') || scene === 'league') return null
  if (run.dungeon) return climate[run.dungeon.place] ?? null
  return routePos(run) < ROUTE_LENGTH ? climate.route ?? null : null
}
/** O clima com que as batalhas da rota (ou do lugar) começam ('' sem clima): o mesmo em todos os andares dela. */
// season: não muda mais o clima (a neve do inverno caía em qualquer lugar aberto, mesmo onde não neva).
export function weatherOf(run, scene, season = null, data = null) {
  // Em lugar fechado não chove, não neva nem faz sol forte: lá dentro o clima só muda por golpe ou habilidade de Pokémon.
  scene = sceneBase(scene)
  if (!OPEN_SCENES.includes(scene)) return ''
  const table = climateOf(data, run, scene)?.w ?? SCENE_WEATHER[scene]
  if (!table) return ''
  const at = (k) => (Math.imul(((run.seed ?? 0) ^ (climateKey(run) * 40503)) | 0, k) >>> 0) / 4294967296
  let roll = at(2246822519)
  let first = ''
  for (const [weather, chance] of table) {
    if (roll < chance) { first = weather; break }
    roll -= chance
  }
  // O tempo vira no meio da rota: outro clima de lá (ou o céu abre).
  if (!weatherShifts(run)) return first
  const others = [...table.map(([w]) => w), ''].filter((w, i, all) => w !== first && all.indexOf(w) === i)
  return others[Math.floor(at(668265263) * others.length)] ?? first
}
/** O tempo vira da metade da rota em diante (WEATHER_SHIFT das rotas; não nos lugares nem na cidade). Igual ao app. */
export const WEATHER_SHIFT = 0.35
export const WEATHER_SHIFT_AT = 5
export function weatherShifts(run) {
  if (run.dungeon || routePos(run) < WEATHER_SHIFT_AT || routePos(run) >= ROUTE_LENGTH) return false
  return (Math.imul(((run.seed ?? 0) ^ (climateKey(run) * 40503)) | 0, 3266489917) >>> 0) / 4294967296 < WEATHER_SHIFT
}

/**
 * O efeito de cada lugar (chances): terrenos de verdade (grama na floresta, eletricidade na cidade, névoa, psíquico) e
 * os efeitos do lugar que ferem quem não é do tipo (chuva de diamantes na caverna, cinzas no vulcão, névoa tóxica no
 * pântano, frio na caverna de gelo, desmoronamento na montanha) ou curam quem é (aura sombria na torre, correnteza no
 * fundo do mar); no céu, ventos fortes (Delta Stream). Os ginásios têm o terreno do tipo. Igual ao app.
 */
export const SCENE_FIELD = {
  cave: [['diamonds', 0.3]], mountain: [['rockfall', 0.25]], volcano: [['ashes', 0.4]], swamp: [['miasma', 0.35]], sewer: [['miasma', 0.25]],
  icecave: [['chill', 0.35], ['aurora', 0.1]], snow: [['chill', 0.2], ['aurora', 0.2]], tower: [['haunt', 0.35], ['psychic', 0.15]], underwater: [['current', 0.4]], water: [['current', 0.15]],
  grass: [['grassy', 0.2]], forest: [['grassy', 0.3], ['fog', 0.1]], city: [['electric', 0.25]], beach: [['fog', 0.1]], sky: [['wind', 0.3], ['storm', 0.15]],
  desert: [['quicksand', 0.2]], ruins: [['psychic', 0.2], ['haunt', 0.15]], flowers: [['spores', 0.3], ['misty', 0.15]], plant: [['storm', 0.35], ['electric', 0.25]],
  crystal: [['diamonds', 0.4]], lavacave: [['ashes', 0.4]], poisoncave: [['miasma', 0.4]], seacave: [['current', 0.3]], waterfall: [['current', 0.3]], dunes: [['quicksand', 0.35], ['haunt', 0.1]], bamboo: [['spores', 0.2], ['grassy', 0.2]], temple: [['psychic', 0.3]],
  seafoam: [['chill', 0.4], ['current', 0.3]], silph: [['electric', 0.3], ['psychic', 0.2]], radio: [['electric', 0.5]],
  library: [['psychic', 0.2]], mansion: [['ashes', 0.3], ['haunt', 0.2]], lab: [['electric', 0.3]], observatory: [['psychic', 0.25]], coldstorage: [['chill', 0.5]],
  dragonsden: [['current', 0.35]], spearpillar: [['psychic', 0.35]], origin: [['current', 0.3]], burnedtower: [['ashes', 0.4], ['haunt', 0.15]], lighthouse: [['electric', 0.3]],
  skypillar: [['wind', 0.5]], whirl: [['current', 0.5]], acuity: [['chill', 0.2], ['aurora', 0.3]], hotel: [['haunt', 0.4]], wildarea: [['grassy', 0.2]],
  'gym-grass': [['grassy', 0.6]], 'gym-electric': [['electric', 0.6]], 'gym-psychic': [['psychic', 0.6]], 'gym-fairy': [['misty', 0.6]], 'gym-ghost': [['haunt', 0.6]],
  'gym-rock': [['rockfall', 0.4]], 'gym-fire': [['ashes', 0.4]], 'gym-poison': [['miasma', 0.4]], 'gym-ice': [['chill', 0.4]], 'gym-water': [['current', 0.4]],
}

/** O efeito com que a batalha do andar começa ('' sem efeito): pelo lugar, sempre o mesmo para a mesma corrida e andar. */
export function fieldOf(run, scene, data = null) {
  scene = sceneBase(scene)
  // Os efeitos do céu (tempestade, aurora, ventos fortes) também só acontecem a céu aberto.
  const all = climateOf(data, run, scene)?.f ?? SCENE_FIELD[scene]
  const table = all && !OPEN_SCENES.includes(scene) ? all.filter(([effect]) => !SKY_FIELDS.includes(effect)) : all
  if (!table) return ''
  let roll = (Math.imul(((run.seed ?? 0) ^ (climateKey(run) * 69069)) | 0, 2654435761 | 0) >>> 0) / 4294967296
  for (const [effect, chance] of table) {
    if (roll < chance) return effect
    roll -= chance
  }
  return ''
}

/**
 * Os lendários de cada região: as pistas aparecem ao longo da história e, na
 * rota para a Liga, um deles espera (dá para capturar). Igual ao app.
 */
export const REGION_LEGENDS = {
  Kanto: [150, 144, 145, 146], Johto: [249, 250, 243, 244, 245], Hoenn: [382, 383, 384, 380, 381], Sinnoh: [483, 484, 487, 480, 481, 482], Hisui: [483, 484, 487, 905],
  Unova: [643, 644, 646, 638, 639, 640], Kalos: [716, 717, 718], Alola: [791, 792, 800, 785], Galar: [888, 889, 890], Paldea: [1007, 1008, 1001, 1002],
  Orre: [243, 244, 245, 249], Fiore: [243, 244, 245], Almia: [485, 486, 384], Oblivia: [249, 250, 243, 244, 245], Kitakami: [1017, 1014, 1015, 1016], Blueberry: [1024, 1009, 1010], Sevii: [146, 386, 201], Armor: [891, 10164], Crown: [898, 894, 895, 10169, 10170, 10171], Orange: [144, 145, 146, 249],
}
/**
 * As missões dos lendários (a linha de história de cada região): o próximo lendário da lista que você ainda não
 * capturou. Siga QUEST_CLUES pistas (um caminho 🔍 numa bifurcação da rota) e o covil dele aparece na
 * rota seguinte; capturando, a missão se cumpre na conta para sempre e vem o próximo. Derrotado ou fugindo, falta
 * mais uma pista. Igual ao app.
 */
export const QUEST_CLUES = 3
export const QUEST_FLOOR = 3
export const QUEST_CHANCE = 0.5
export const QUEST_PRIZE = 500
/** O covil de cada lendário: [o lugar dos jogos, o cenário da batalha]. */
export const LEGEND_LAIRS = {
  150: ['Cerulean Cave', 'cave'], 144: ['Seafoam Islands', 'icecave'], 145: ['Power Plant', 'plant'], 146: ['Mt. Ember', 'volcano'],
  249: ['Whirl Islands', 'seacave'], 250: ['Bell Tower', 'tower'], 243: ['Burned Tower', 'tower'], 244: ['Burned Tower', 'tower'], 245: ['Burned Tower', 'tower'],
  382: ['Seafloor Cavern', 'seacave'], 383: ['Cave of Origin', 'lavacave'], 384: ['Sky Pillar', 'skypillar'], 380: ['Southern Island', 'beach'], 381: ['Southern Island', 'beach'],
  483: ['Spear Pillar', 'spearpillar'], 484: ['Spear Pillar', 'spearpillar'], 487: ['Turnback Cave', 'ruins'], 480: ['Lake Acuity', 'acuity'], 481: ['Lake Verity', 'lake'], 482: ['Lake Valor', 'lake'],
  905: ['Scarlet Bog', 'swamp'], 643: ['Dragonspiral Tower', 'tower'], 644: ['Dragonspiral Tower', 'tower'], 646: ['Giant Chasm', 'icecave'],
  638: ['Mistralton Cave', 'cave'], 639: ['Victory Road', 'mountain'], 640: ['Pinwheel Forest', 'forest'], 641: ['Route 7', 'sky'], 642: ['Route 7', 'sky'],
  716: ['Team Flare Secret HQ', 'crystal'], 717: ['Team Flare Secret HQ', 'crystal'], 718: ['Terminus Cave', 'cave'],
  791: ['Altar of the Sunne', 'ruins'], 792: ['Altar of the Moone', 'ruins'], 800: ['Mount Lanakila', 'snow'], 785: ['Ruins of Conflict', 'ruins'],
  888: ['Slumbering Weald', 'forest'], 889: ['Slumbering Weald', 'forest'], 890: ['Energy Plant', 'plant'],
  1007: ['Area Zero', 'crystal'], 1008: ['Area Zero', 'crystal'], 1001: ['Grasswither Shrine', 'temple'], 1002: ['Icerend Shrine', 'temple'],
  1017: ['Oni Mountain', 'mountain'], 1014: ['Loyalty Plaza', 'flowers'], 1015: ['Loyalty Plaza', 'flowers'], 1016: ['Loyalty Plaza', 'flowers'],
  1024: ['Area Zero Underdepths', 'crystal'], 1009: ['Area Zero', 'crystal'], 1010: ['Area Zero', 'crystal'],
  386: ['Birth Island', 'beach'], 201: ['Tanoby Ruins', 'ruins'], 485: ['Stark Mountain', 'volcano'], 486: ['Snowpoint Temple', 'temple'],
  891: ['Tower of Two Fists', 'temple'], 10164: ['Tower of Two Fists', 'temple'], 898: ['Crown Shrine', 'temple'], 894: ['Split-Decision Ruins', 'ruins'], 895: ['Split-Decision Ruins', 'ruins'],
  10169: ['Crown Tundra', 'snow'], 10170: ['Crown Tundra', 'snow'], 10171: ['Crown Tundra', 'snow'],
}
/** A lista de lendários da região de agora (só os que existem nos dados). */
export function questList(data, run) {
  const region = regionName(data, run)
  return (REGION_LEGENDS[region] ?? []).filter((id) => data.species[id])
}
/** A missão de agora: { region, id, clues, lair, scene, list, done } (id null: todos capturados). null fora de uma região com lendários. */
export function legendQuest(data, run) {
  const region = regionName(data, run)
  const list = questList(data, run)
  if (!list.length) return null
  const done = run.legends ?? []
  const id = list.find((x) => !done.includes(x)) ?? null
  const clues = id != null && run.quest?.region === region && run.quest.id === id ? run.quest.clues : 0
  const [lair, scene] = LEGEND_LAIRS[id] ?? ['???', 'ruins']
  return { region, id, clues, lair, scene, list, done: list.filter((x) => done.includes(x)) }
}
/** Ainda conta para a missão (o lendário da lista que você capturou, de qualquer jeito: covil, fujão, lugar). */
function questCaught(data, run, out, id) {
  if (!questList(data, run).includes(id) || (run.legends ?? []).includes(id)) return false
  out.legends = [...(run.legends ?? []), id]
  return true
}
/** Os lendários cumpridos na corrida entram na conta (para sempre). */
export function withLegends(factory) {
  const legends = factory?.run?.legends ?? []
  const have = factory?.legends ?? []
  return legends.some((id) => !have.includes(id)) ? { ...factory, legends: [...have, ...legends.filter((id) => !have.includes(id))] } : factory
}

/**
 * O Pokégear (depois da 1ª insígnia): às vezes, ao entrar numa rota (CALL_CHANCE), um treinador que você venceu liga.
 * 'rematch': ele quer revanche (um treinador forte na primeira bifurcação); 'rare': ele viu um Pokémon raro ali (um
 * selvagem com CALL_SHINY vezes mais chance de shiny e IVs de pelo menos CALL_IVS). Igual ao app.
 */
export const CALL_CHANCE = 0.3
export const CALL_SHINY = 3
export const CALL_IVS = 15
export const CALLERS = ['Joey', 'Wade', 'Liz', 'Anthony', 'Todd', 'Gina', 'Ralph', 'Dana', 'Chad', 'Erin', 'Tully', 'Wilton']
export function callOf(data, run) {
  if ((run.badges ?? 0) < 1 || run.dungeon || !run.defeated) return null
  const at = { seed: run.seed, floor: legOf(run) * 13 + 5 }
  if (followRoll(at, 2246822507) >= CALL_CHANCE) return null
  return { kind: followRoll(at, 3266489909) < 0.5 ? 'rematch' : 'rare', name: CALLERS[Math.floor(followRoll(at, 668265261) * CALLERS.length)] }
}

/**
 * O Pokémon que segue você (o primeiro do time) comenta o lugar ao chegar numa rota: cansado (pouco HP), animado à
 * noite (Fantasma e Sombrio), feliz no lugar do tipo dele, molhado ou com calor no lugar errado, ou contente com você
 * (amizade alta). Igual ao app.
 */
const WET_BIOMES = ['water', 'beach', 'underwater', 'seacave', 'lake', 'snow', 'icecave', 'waterfall', 'swamp']
const HOT_BIOMES = ['volcano', 'desert', 'lavacave', 'dunes']
export function followerMood(data, run, night = false) {
  const order = battleOrder(run)
  const lead = order.length ? run.team[order[0]] : null
  if (!lead) return null
  const types = speciesOf(data, lead.id)?.[4] ?? []
  const biome = run.route?.biome ?? 'grass'
  // Ele sente quando um dos caminhos tem uma cadeia (a história do jogo!) ou algo lendário.
  const special = (run.route?.options ?? []).find((o) => o.chain || o.legend != null || o.quest || rarityOf(o) === 'legendary')
  const mood = (lead.hp ?? 1) < 0.3 ? 'tired'
    : special ? (STORY_CHAINS[special.chain] ? 'story' : 'sense')
    : night && types.some((x) => x === 'ghost' || x === 'dark') ? 'night'
    : types.some((x) => (BIOMES[biome] ?? []).includes(x)) ? 'happy'
    : types.includes('fire') && WET_BIOMES.includes(biome) ? 'wet'
    : types.includes('ice') && HOT_BIOMES.includes(biome) ? 'hot'
    : (lead.friendship ?? 0) >= FRIEND_EVOLVE ? 'love'
    : 'calm'
  return { id: lead.id, mood }
}

/**
 * O diário da corrida: o que aconteceu, andar por andar ([tipo, andar, quem]): 'c' capturou (shiny: 4º campo), 'h' ovo
 * chocou, 'f' desmaiou, 'b' insígnia, 'w' virou Campeão, 'l' missão lendária. Os últimos DIARY_MAX. Vai para o
 * histórico no fim da corrida. Igual ao app.
 */
export const DIARY_MAX = 120
function note(out, run, kind, who, shiny = false) {
  out.diary = [...(out.diary ?? run.diary ?? []), [kind, run.floor, who, ...(shiny ? [1] : [])]].slice(-DIARY_MAX)
}

/** O lendário da região da corrida (sempre o mesmo para a mesma corrida e região). */
export function regionLegend(data, run) {
  const list = REGION_LEGENDS[data.bosses[run.boss.region].region] ?? []
  return list.length ? list[((run.seed >>> 0) + run.boss.region) % list.length] : null
}

/** A linha evolutiva de um inicial: [ele, a 1ª evolução, a 2ª]. */
/**
 * O inicial do rival contra o seu (como nos jogos): sempre um dos três iniciais da geração dele, no mesmo estágio, o
 * que leva mais vantagem de tipo sobre o seu (golpes super efetivos a favor menos os contra). Empatado com o oficial,
 * fica o oficial. Igual ao app.
 */
export function rivalStarter(data, run, id) {
  const mine = speciesOf(data, run?.starter)?.[4] ?? []
  if (!mine.length) return id
  const k = data.starters.findIndex((s) => starterLine(data, s).includes(id))
  if (k < 0) return id
  const stage = starterLine(data, data.starters[k]).indexOf(id)
  const hits = (atk, def) => atk.reduce((n, a) => n + def.filter((d) => SUPER_EFFECTIVE[a]?.includes(d)).length, 0)
  const score = (s) => { const t = speciesOf(data, s)?.[4] ?? []; return hits(t, mine) - hits(mine, t) }
  const trio = data.starters.slice(k - (k % 3), k - (k % 3) + 3)
  const best = Math.max(...trio.map(score))
  const pick = score(data.starters[k]) === best ? data.starters[k] : trio.find((s) => score(s) === best)
  return starterLine(data, pick)[stage] ?? id
}
/** O rival do jogo (não o convidado) com o inicial que vence o seu, no time e no resto do que ele usa. */
export function withRivalStarter(data, run, boss) {
  if (boss.kind !== 'rival' || boss.guest) return boss
  const swap = (ids) => ids.map((id) => rivalStarter(data, run, id))
  return { ...boss, team: swap(boss.team), ...(boss.pool ? { pool: swap(boss.pool) } : {}) }
}
export function starterLine(data, id) {
  const line = [id]
  for (let k = 0; k < 2; k++) {
    const next = data.evolutions[line[line.length - 1]]?.[0]?.[0]
    if (next == null) break
    line.push(next)
  }
  return line
}

/**
 * Missão da rota: derrotar 3 de um tipo do lugar ou capturar 1 (na base de uma
 * equipe vilã, derrotar 3 capangas). Completa, dá dinheiro e um item.
 */
export const MISSION_MONEY = 150
export function newMission(run, data, rand) {
  const biome = routeBiome(data, run)
  if (biome.startsWith('base-')) return { leg: run.leg ?? 1, kind: 'grunts', type: '', need: 3, done: 0 }
  const types = BIOMES[biome] ?? ['normal']
  const type = pickOne(types, rand)
  return rand() < 0.6 ? { leg: run.leg ?? 1, kind: 'defeat', type, need: 3, done: 0 } : { leg: run.leg ?? 1, kind: 'catch', type, need: 1, done: 0 }
}

/**
 * Escolhas na rota (eventos com escolha): ajudar alguém (paga e ganha um item),
 * seguir um Pokémon ferido (selvagem raro) ou entrar numa caverna secreta
 * (com Flash, sempre acha algo). accept: aceitou. Igual ao app.
 */
export const CHOICE_EVENTS = ['help', 'follow', 'secret', 'merchant', 'bet', 'injured']
export const SECRET_BIOMES = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'volcano', 'waterfall']
/** O que o mercador misterioso vende. */
export const MERCHANT_ITEMS = ['master-ball', 'max-potion', 'revive', 'life-orb', 'leftovers', 'choice-band', 'choice-specs', 'focus-sash']
export function resolveChoice(run, data, accept) {
  const choice = run.pending?.choice
  if (!choice) return run
  const out = { ...run, pending: null }
  const rand = dice(out)
  if (!accept) {
    out.pending = { event: { kind: 'declined' } }
    return out
  }
  if (choice.kind === 'merchant' || choice.kind === 'bet') {
    if (out.money < choice.cost) {
      out.pending = { event: { kind: 'declined' } }
      return out
    }
    if (choice.kind === 'merchant') {
      out.money -= choice.cost
      giveItem(out, choice.item)
      out.pending = { event: { kind: 'bought', item: choice.item } }
    } else if (rand() < 0.5) {
      out.money += choice.cost
      out.pending = { event: { kind: 'betWon', money: choice.cost } }
    } else {
      out.money -= choice.cost
      out.pending = { event: { kind: 'betLost', money: choice.cost } }
    }
    return out
  }
  if (choice.kind === 'injured') {
    // Usa o remédio mais fraco que tiver; sem nenhum, não dá para curar.
    const heal = HEAL_TIERS.find((k) => (out.bag?.[k] ?? 0) > 0)
    if (!heal) {
      out.pending = { event: { kind: 'noPotion' } }
      return out
    }
    out.bag = { ...out.bag, [heal]: out.bag[heal] - 1 }
    out.pending = { event: { kind: 'injuredJoined', item: heal }, capture: choice.mon }
    return out
  }
  if (choice.kind === 'help') {
    if (out.money < choice.cost) {
      out.pending = { event: { kind: 'declined' } }
      return out
    }
    out.money -= choice.cost
    const item = pickOne(ACE_REWARDS, rand)
    giveItem(out, item)
    out.pending = { event: { kind: 'helped', item } }
  } else if (choice.kind === 'follow') {
    // O Pokémon ferido leva a um selvagem raro do lugar (a batalha é neste andar).
    out.floor -= 1
    const scene = out.scene ?? 'grass'
    out.encounter = detourFoes(tierFoes(regionalEncounter(data, run, { ...encounterFor(data, out.floor, rand, null, false, { kind: 'wild', biome: scene, rare: true, shiny: run.shinyRate ?? 1 }), scene }), run), run)
  } else {
    const found = hasHm(run, 'flash') || rand() < 0.5
    if (found) {
      const item = pickOne(ACE_REWARDS, rand)
      const money = Math.round(80 * priceScale(out.floor - 1))
      giveItem(out, item)
      out.money += money
      out.pending = { event: { kind: 'secretFound', item, money } }
    } else out.pending = { event: { kind: 'secretEmpty' } }
  }
  return out
}
/** Um item ganho: bolas e remédios na Bolsa, ficha de Move Tutor, os de segurar guardados. */
function giveItem(out, item) {
  // A Heart Scale: paga o Move Reminder no lugar do dinheiro.
  if (item === 'heart-scale') out.scales = (out.scales ?? 0) + 1
  else if (BAG_ITEMS.includes(item)) out.bag = { ...out.bag, [item]: (out.bag[item] ?? 0) + 1 }
  else if (TOKENS.includes(item)) out.tokens = { ...out.tokens, [item]: (out.tokens?.[item] ?? 0) + 1 }
  else out.stash = [...(out.stash ?? []), item]
}

/** Chance de o Mapa estar na loja (até ser comprado). */
export const TOWN_MAP_CHANCE = 0.75

/**
 * Sem o Mapa, na bifurcação você não vê os caminhos: segue por um deles às
 * cegas (sempre o mesmo para a mesma corrida e andar). Igual ao app.
 */
export function blindPick(run) {
  const n = run.route?.options?.length ?? 1
  const first = (Math.imul(((run.seed ?? 0) ^ (run.floor * 2654435761)) | 0, 1597334677) >>> 0) % n
  // Sem Surf, não mergulha: o próximo caminho.
  for (let k = 0; k < n; k++) if (!nodeBlocked(run, run.route?.options?.[(first + k) % n])) return (first + k) % n
  return first
}

export const skipTrade = (run) => (run.pending ? { ...run, pending: { ...run.pending, trade: null } } : run)

/** Quem abre a batalha: passa o Pokémon da posição para a frente do time (para treinar os mais fracos). Igual ao app. */
/**
 * Pokémon-Amie (em teste, ligado nas Configurações): acariciar é só carinho (o grito e os corações); o Poké Puff dá
 * AMIE_PUFF de amizade, um por andar. null se não dá (já deu neste andar, numa batalha, desmaiado). Igual ao app.
 */
export const AMIE_PUFF = 1
export function feedPuff(run, index) {
  const m = run.team[index]
  if (!m || run.amieFloor === run.floor || run.encounter || !((m.hp ?? 1) > 0)) return null
  return { ...run, amieFloor: run.floor, team: run.team.map((x, i) => (i === index ? { ...x, friendship: Math.min(FRIEND_MAX, (x.friendship ?? 0) + AMIE_PUFF) } : x)) }
}

export function setLead(run, index) {
  if (!(index > 0) || !run.team[index]) return run
  const team = [...run.team]
  const [mon] = team.splice(index, 1)
  return { ...run, team: [mon, ...team] }
}

/** Troca dois do time de lugar (arrastando um em cima do outro na tela do time). Igual ao app. */
export function swapTeam(run, a, b) {
  if (a === b || !run.team[a] || !run.team[b]) return run
  const team = [...run.team]
  ;[team[a], team[b]] = [team[b], team[a]]
  return { ...run, team }
}

/**
 * Perdeu a batalha com uma Escape Rope na Bolsa: gasta ela e o time foge com
 * pouco HP (ESCAPE_HP), no mesmo andar, com o mapa de novo (dentro de um lugar, de volta na cidade). after = {hp, bag}
 * da batalha (factoryAfter). null sem a corda (a corrida acaba).
 */
export function escapeRope(run, data, after = {}) {
  if (!((run.bag?.['escape-rope'] ?? 0) > 0)) return null
  const bag = { ...run.bag, ...(after.bag ?? {}), 'escape-rope': run.bag['escape-rope'] - 1 }
  const out = { ...run, bag, team: run.team.map((m, i) => ({ ...m, hp: Math.max(after.hp?.[i] ?? 0, ESCAPE_HP) })), encounter: null, pending: null, ropes: (run.ropes ?? 0) + 1 }
  // Dentro de um lugar (esgoto, base vilã...), a corda leva de volta para onde você entrou (a rota ou a cidade).
  if (run.dungeon) leavePlace(run, out)
  out.route = routeOptions(out, data, dice(out))
  return out
}

/**
 * Conquistas da Battle Factory: cada uma dá moedas uma vez só (fica na conta).
 * Olham o estado da corrida (progress).
 */
export const ACHIEVEMENTS = {
  badge: { label: 'Primeira insígnia', coins: 50, done: (r) => (r.badges ?? 0) >= 1 },
  badges8: { label: '8 insígnias numa corrida', coins: 300, done: (r) => (r.badges ?? 0) >= 8 },
  solo: { label: 'Vencer um ginásio só com o inicial', coins: 250, done: (r) => Boolean(r.soloGym) },
  champion: { label: 'Vencer um Campeão (Hall da Fama)', coins: 600, done: (r) => (r.champions ?? 0) >= 1 },
  champion2: { label: 'Vencer o Campeão de duas regiões', coins: 1500, done: (r) => (r.champions ?? 0) >= 2 },
  floor25: { label: 'Chegar ao andar 25', coins: 100, done: (r) => r.floor > 25 },
  floor50: { label: 'Chegar ao andar 50', coins: 300, done: (r) => r.floor > 50 },
  floor100: { label: 'Chegar ao andar 100', coins: 1000, done: (r) => r.floor > 100 },
  full: { label: 'Time completo (6 Pokémon)', coins: 80, done: (r) => r.team.length >= MAX_TEAM },
  shiny: { label: 'Um shiny no time', coins: 200, done: (r) => r.team.some((m) => m.shiny) },
  level50: { label: 'Um Pokémon no nível 50', coins: 150, done: (r) => r.team.some((m) => m.level >= 50) },
  level100: { label: 'Um Pokémon no nível 100', coins: 400, done: (r) => r.team.some((m) => m.level >= 100) },
  trade: { label: 'Fazer uma troca', coins: 40, done: (r) => (r.trades ?? 0) >= 1 },
  rope: { label: 'Escapar com a Escape Rope', coins: 40, done: (r) => (r.ropes ?? 0) >= 1 },
  dungeon: { label: 'Vencer o chefe de um lugar (esgoto, casa assombrada...)', coins: 120, done: (r) => (r.dungeons ?? 0) >= 1 },
  dungeon5: { label: 'Vencer 5 lugares numa corrida', coins: 400, done: (r) => (r.dungeons ?? 0) >= 5 },
  rival3: { label: 'Vencer o rival de surpresa 3 vezes', coins: 150, done: (r) => (r.rivalRaces ?? 0) >= 3 },
  dex30: { label: '30 na Pokédex da corrida', coins: 300, done: (r) => dexOf(r).length >= 30 },
  friend: { label: 'Evoluir um Pokémon pela amizade', coins: 150, done: (r) => (r.friendEvos ?? 0) >= 1 },
  mythic: { label: 'Capturar um Pokémon mítico', coins: 500, done: (r) => (r.mythics ?? 0) >= 1 },
  meteor: { label: 'Ver uma chuva de meteoros', coins: 100, done: (r) => (r.meteors ?? 0) >= 1 },
  nuzlocke: { label: 'Ganhar uma insígnia no Nuzlocke', coins: 300, done: (r) => Boolean(r.nuzlocke) && (r.badges ?? 0) >= 1 },
  shedinja: { label: 'Ganhar um Shedinja (o Nincada virando Ninjask com vaga no time)', coins: 200, done: (r) => r.team.some((m) => m.id === 292) },
  // Estas contam todas as corridas (os capturados da conta).
  hitmons: { label: 'Ter os três: Hitmonlee, Hitmonchan e Hitmontop', coins: 400, done: (r) => [106, 107, 237].every((id) => metaCaught(r).has(id)) },
  regional5: { label: 'Capturar 5 formas regionais', coins: 300, done: (r) => [...metaCaught(r)].filter(isRegionalForm).length >= 5 },
}

/**
 * As conquistas novas da corrida (com as moedas delas) e o Hall da Fama (o
 * time que venceu o Campeão, um registro por vitória). Devolve [factory, ids novos].
 */
export function progress(factory, run) {
  if (!run) return [factory, []]
  const have = factory.achievements ?? []
  // As conquistas de todas as corridas veem os capturados da conta.
  const ctx = { ...run, _caught: factory.caught ?? [] }
  const earned = Object.keys(ACHIEVEMENTS).filter((id) => !have.includes(id) && ACHIEVEMENTS[id].done(ctx))
  let out = factory
  if (earned.length) out = { ...out, achievements: [...have, ...earned], coins: out.coins + earned.reduce((sum, id) => sum + ACHIEVEMENTS[id].coins, 0) }
  if (run.pending?.champion) {
    const key = `${run.seed}-${run.floor}`
    if (!(out.hall ?? []).some((h) => h.key === key)) {
      const entry = { key, floor: run.floor - 1, champions: run.champions ?? 1, team: run.team.map((m) => ({ id: m.id, level: m.level, ...(m.shiny ? { shiny: true } : {}) })) }
      out = { ...out, hall: [entry, ...(out.hall ?? [])].slice(0, 20) }
    }
  }
  return [out, earned]
}

/** Fica com a relíquia: a regra dela vale até o fim da corrida. */
function takeRelic(run, id) {
  const relic = RELICS[id]
  const out = { ...run, relics: [...(run.relics ?? []), id], pending: { ...run.pending, cards: null } }
  if (relic.team) out.teamBoost = Object.fromEntries(STATS.map((s) => [s, round3((out.teamBoost?.[s] ?? 0) + (relic.team[s] ?? 0))]))
  for (const [k, v] of relic.mults ?? []) out.mult = { ...out.mult, [k]: Math.max(0.4, round3(out.mult[k] + v)) }
  if (relic.winHeal) out.winHeal = Math.min(MAX_WIN_HEAL, (out.winHeal ?? 0) + relic.winHeal)
  if (relic.catchBonus) out.catchBonus = Math.min(MAX_CATCH, (out.catchBonus ?? 0) + relic.catchBonus)
  return out
}

/** Escolhe a carta de bônus. */
export function takeCard(run, id, data) {
  if (RELICS[id] && run.pending?.cards?.includes(id)) return takeRelic(run, id)
  const card = CARDS[id]
  if (!card || !run.pending?.cards?.includes(id)) return run
  const out = { ...run, cards: [...run.cards, id], pending: { ...run.pending, cards: null } }
  if (card.team) out.teamBoost = Object.fromEntries(STATS.map((s) => [s, round3((out.teamBoost?.[s] ?? 0) + (card.team[s] ?? 0) * cardPower(run.floor))]))
  if (card.mult) out.mult = { ...out.mult, [card.mult[0]]: Math.max(0.4, round3(out.mult[card.mult[0]] + card.mult[1])) }
  if (card.balls) out.bag = { ...out.bag, 'poke-ball': (out.bag['poke-ball'] ?? 0) + card.balls }
  if (card.heal) {
    // Na Liga não tem cura: a carta só dá a Max Potion (para a Bolsa).
    if (!(data && inLeague(data, run))) out.team = out.team.map((m) => ({ ...m, hp: 1 }))
    out.bag = { ...out.bag, 'max-potion': (out.bag['max-potion'] ?? 0) + 1 }
  }
  if (card.levels) {
    const rand = dice(out)
    const cap = levelCapOf(data, out)
    out.team = withShedinja(out, out.team, out.team.map((m) => levelTo(m, cap ? Math.max(m.level, Math.min(cap, m.level + card.levels)) : m.level + card.levels, data, rand, regionOf(data, out))[0]), rand)
  }
  return out
}

/** Preço do item no andar (com o desconto das cartas). O Rare Candy também sobe com o nível do time (cada nível pede mais XP). */
export function shopPrice(run, id) {
  // O Rare Candy sobe com o nível do time (e não com o tamanho dos times dos treinadores).
  const candy = id === 'rare-candy'
  const top = candy ? Math.max(START_LEVEL, ...run.team.map((m) => m.level)) : START_LEVEL
  const base = id.startsWith('tm:') ? TM_PRICE : id.startsWith('evo:') ? EVO_PRICE : MINTS[id] ? MINT_PRICE : SHOP[id] ?? 0
  const scale = candy ? 1 + (run.floor - 1) / 20 : priceScale(run.floor)
  return Math.max(1, Math.round(base * scale * (top / START_LEVEL) * run.mult.shop))
}

/** Evoluções que o Pokémon faz com o item (pedra): [para, ...]. */
/** Já na forma em que ele vira (a da região, a feminina). Igual ao app. */
export function canEvolveWith(data, mon, item, region = null) {
  return evolutionsOf(data, mon, region).filter((e) => e[2] === item).map((e) => evolvedForm(data, mon, e[0], region))
}

/** Se o item já foi comprado/é inútil agora (Dynamax Band e Tera Orb são uma vez só). */
export function shopOwned(run, id) {
  return (id === 'dynamax-band' && run.dmax) || (id === 'tera-orb' && run.tera) || (id === 'exp-share' && Boolean(run.expShare)) || (id === 'town-map' && Boolean(run.townMap))
}

/** Compra um item da loja (index: o Pokémon que recebe; itens da Bolsa e Poké Ball não precisam). null se não dá. */
export function buyItem(run, id, index, data) {
  const price = shopPrice(run, id)
  if (!run.pending?.shop?.includes(id) || run.money < price) return null
  const out = { ...run, money: run.money - price, team: [...run.team] }
  if (shopOwned(run, id)) return null
  if (BAG_ITEMS.includes(id)) return { ...out, bag: { ...out.bag, [id]: (out.bag[id] ?? 0) + 1 } }
  if (id === 'dynamax-band') return { ...out, dmax: true }
  if (id === 'tera-orb') return { ...out, tera: true }
  if (id === 'exp-share') return { ...out, expShare: true }
  if (id === 'town-map') return { ...out, townMap: true }
  if (id === 'repel') return { ...out, repels: (out.repels ?? 0) + 1 }
  if (TOKENS.includes(id)) return { ...out, tokens: { ...out.tokens, [id]: (out.tokens?.[id] ?? 0) + 1 } }
  if (id.startsWith('tm:')) {
    const move = id.slice(3)
    return { ...out, tms: { ...out.tms, [move]: (out.tms?.[move] ?? 0) + 1 } }
  }
  const mon = run.team[index]
  if (!mon) return null
  if (id.startsWith('evo:')) {
    // Pedra de evolução: evolui na hora (se ele evolui com ela).
    const [to] = canEvolveWith(data, mon, id.slice(4), regionOf(data, run))
    if (!to) return null
    out.team[index] = { ...mon, id: to }
    return out
  }
  if (id === 'rare-candy') {
    // Nuzlocke com limite de nível: o Rare Candy não passa do limite.
    const cap = levelCapOf(data, run)
    if (cap && mon.level >= cap) return null
    const rand = dice(out)
    out.team[index] = levelTo(mon, mon.level + 1, data, rand, regionOf(data, out))[0]
    out.team = withShedinja(out, run.team, out.team, rand)
  } else if (VITAMINS[id]) {
    out.team[index] = { ...mon, evs: addStats(mon.evs, { [VITAMINS[id]]: VITAMIN_EVS }) }
  } else if (id === 'bottle-cap') {
    out.team[index] = { ...mon, ivs: addStats(mon.ivs, Object.fromEntries(STATS.map((s) => [s, BOTTLE_CAP_IVS]))) }
  } else if (MINTS[id]) {
    if (mon.nature === MINTS[id]) return null
    out.team[index] = { ...mon, nature: MINTS[id] }
  } else if (id === ABILITY_CAPSULE) {
    // Com a oculta, a Capsule não serve (como nos jogos).
    if (mon.ha) return null
    const { ab, ...rest } = mon
    out.team[index] = ab ? rest : { ...rest, ab: 1 }
  } else if (id === ABILITY_PATCH) {
    const { ha, ...rest } = mon
    out.team[index] = ha ? rest : { ...rest, ha: true }
  } else if (HELD_BOOST[id]) {
    // Sem item: vira o segurado; já com um: entra nos extras (sem limite de itens).
    out.team[index] = mon.item ? { ...mon, extras: [...mon.extras, id] } : { ...mon, item: id }
  } else return null
  return out
}

/** Troca o item principal pelo extra da posição (o principal volta para os extras). */
export function setMainItem(run, index, extra) {
  const mon = run.team[index]
  const id = mon?.extras?.[extra]
  if (!id) return run
  const extras = [...mon.extras]
  if (mon.item) extras[extra] = mon.item
  else extras.splice(extra, 1)
  const team = [...run.team]
  team[index] = { ...mon, item: id, extras }
  return { ...run, team }
}

/** Tira o item (extra: a posição de um extra; sem ela, o principal) e guarda: dá para equipar em outro. Igual ao app. */
export function unequipItem(run, index, extra = null) {
  const mon = run.team[index]
  const id = extra == null ? mon?.item : mon?.extras?.[extra]
  if (!id) return run
  const team = [...run.team]
  team[index] = extra == null ? { ...mon, item: null } : { ...mon, extras: mon.extras.filter((_, k) => k !== extra) }
  return { ...run, team, stash: [...(run.stash ?? []), id] }
}

/** Usa um item da Bolsa fora da batalha (poção em quem está ferido, Revive em quem desmaiou). null se não dá. */
export function applyBagItem(run, id, index) {
  const mon = run.team[index]
  if (!mon || !(run.bag[id] > 0)) return null
  const hp = mon.hp ?? 1
  let next
  if (id === 'revive') {
    if (hp > 0) return null
    next = 0.5
  } else if (HEAL_SHARE[id]) {
    if (!(hp > 0) || hp >= 1) return null
    next = Math.min(1, round3(hp + HEAL_SHARE[id]))
  } else return null
  const team = [...run.team]
  team[index] = { ...mon, hp: next }
  return { ...run, team, bag: { ...run.bag, [id]: run.bag[id] - 1 } }
}

/**
 * Ensina um golpe (TM, Move Tutor ou Move Reminder): gasta o TM ou a ficha e
 * troca o golpe da posição slot (ou acrescenta, se ele sabe menos de 4).
 * current: os golpes que ele usa agora (os do nível, se nunca mudou). A tela
 * confere se ele pode aprender (lista de golpes da espécie). null se não dá.
 */
export function teachMove(run, index, move, current, slot, source) {
  const mon = run.team[index]
  if (!mon || !move || current.includes(move)) return null
  const out = { ...run, team: [...run.team] }
  if (source === 'tm') {
    if (!(run.tms?.[move] > 0)) return null
    out.tms = { ...run.tms, [move]: run.tms[move] - 1 }
  } else if (TOKENS.includes(source)) {
    if (!(run.tokens?.[source] > 0)) return null
    out.tokens = { ...run.tokens, [source]: run.tokens[source] - 1 }
  } else return null
  const moves = [...current]
  if (moves.length < 4) moves.push(move)
  else if (slot >= 0 && slot < moves.length) moves[slot] = move
  else return null
  out.team[index] = { ...mon, moves }
  return out
}

/** Dá um item guardado (Mega Pedra, Cristal Z) para um Pokémon: vira o principal (o antigo vai para os extras). */
export function equipFromStash(run, stashIndex, index) {
  const id = run.stash?.[stashIndex]
  const mon = run.team[index]
  if (!id || !mon) return run
  const stash = run.stash.filter((_, i) => i !== stashIndex)
  const team = [...run.team]
  team[index] = { ...mon, item: id, extras: mon.item ? [...(mon.extras ?? []), mon.item] : [...(mon.extras ?? [])] }
  return { ...run, team, stash }
}

/** As mecânicas que ele pode usar: Mega (com a Mega Pedra dele), Z (com Cristal Z), Dynamax (Band) e Tera (Orb). */
export function gimmicksOf(data, run, mon) {
  const out = []
  const species = data.forms?.[mon.id] ?? mon.id
  if (mon.item && (data.megas?.[species] ?? []).some(([stone]) => stone === mon.item)) out.push('mega')
  if (mon.item && Object.values(data.zcrystals ?? {}).includes(mon.item)) out.push('z')
  if (run.dmax) out.push('dmax')
  if (run.tera) out.push('tera')
  return out
}

/** A mecânica dele na batalha: a escolhida (se ainda pode) ou a primeira que tiver. */
export function gimmickOf(data, run, mon) {
  const options = gimmicksOf(data, run, mon)
  return options.includes(mon.gimmick) ? mon.gimmick : mon.gimmick === 'none' ? '' : options[0] ?? ''
}

/** Escolhe a mecânica ('none' = nenhuma). */
export function setGimmick(run, index, gimmick) {
  const team = [...run.team]
  team[index] = { ...team[index], gimmick }
  return { ...run, team }
}

/** O time inteiro desmaiado (não dá para seguir). */
export const teamDown = (run) => run.team.every((m) => !((m.hp ?? 1) > 0))

/** Sai da loja (ou não tinha): os caminhos do próximo andar no mapa. */
/**
 * Os Concursos Pokémon (como nos jogos): uma vez por cidade, um Pokémon do time numa categoria (Estilo, Beleza, Fofura,
 * Esperteza ou Força) apresenta 3 golpes; o golpe do tipo da categoria vale mais, repetir vale menos e às vezes a plateia
 * vibra. Contra 3 rivais: o 1º lugar ganha a fita da categoria (fica no Pokémon) e o prêmio. Igual ao app.
 */
export const CONTEST_CATS = { cool: ['😎', 'Estilo'], beauty: ['🌸', 'Beleza'], cute: ['🎀', 'Fofura'], smart: ['🧠', 'Esperteza'], tough: ['💪', 'Força'] }
export const CONTEST_OF_TYPE = {
  fire: 'cool', electric: 'cool', dragon: 'cool', flying: 'cool', water: 'beauty', ice: 'beauty', psychic: 'beauty', normal: 'cute', fairy: 'cute', grass: 'cute',
  ghost: 'smart', dark: 'smart', poison: 'smart', bug: 'smart', rock: 'tough', ground: 'tough', fighting: 'tough', steel: 'tough',
}
export const CONTEST_ROUNDS = 3
export const CONTEST_PRIZE = 300
/** Dá para entrar no concurso agora (na cidade, uma vez por visita). */
export const contestOpen = (run) => Boolean(run.town) && !run.encounter && !run.pending && !run.town.contest && run.team.length > 0
export function startContest(run, index, cat) {
  if (!contestOpen(run) || !run.team[index] || !CONTEST_CATS[cat]) return null
  const out = { ...run, town: { ...run.town, contest: true } }
  const rand = dice(out)
  const rivals = [0, 1, 2].map(() => ({ name: pickOne(TRADE_NAMES, rand), rounds: [0, 1, 2].map(() => 2 + randInt(rand, 5)) }))
  out.pending = { contest: { cat, index, round: 0, hearts: [], used: [], rivals, done: false } }
  return out
}
/** Uma rodada: o golpe (e o tipo dele) que ele apresenta. */
export function contestAct(run, move, type) {
  const c0 = run.pending?.contest
  if (!c0 || c0.done || !move) return run
  const out = { ...run }
  const rand = dice(out)
  const match = CONTEST_OF_TYPE[type] === c0.cat
  const repeat = c0.used.includes(move)
  const cheer = rand() < 0.3
  const hearts = Math.max(0, 2 + (match ? 3 : 0) - (repeat ? 2 : 0) + (cheer ? 1 : 0))
  const c = { ...c0, round: c0.round + 1, hearts: [...c0.hearts, hearts], used: [...c0.used, move], last: { move, hearts, match, repeat, cheer } }
  if (c.round >= CONTEST_ROUNDS) {
    const total = c.hearts.reduce((a, b) => a + b, 0)
    c.place = 1 + c.rivals.filter((r) => r.rounds.reduce((a, b) => a + b, 0) > total).length
    c.done = true
    const prize = c.place === 1 ? CONTEST_PRIZE : c.place === 2 ? CONTEST_PRIZE / 2 : 0
    c.prize = Math.round(prize * priceScale(run.floor))
    out.money = run.money + c.prize
    if (c.place === 1) out.team = run.team.map((m, i) => (i === c.index ? { ...m, ribbons: [...new Set([...(m.ribbons ?? []), c.cat])] } : m))
  }
  out.pending = { ...run.pending, contest: c }
  return out
}
/** Sai do concurso (acabou). */
export const finishContest = (run) => (run.pending?.contest?.done ? { ...run, pending: null } : run)

/** Quantos andares o Repelente dura. */
export const REPEL_FLOORS = 5
/** O Repelente está valendo (os caminhos de selvagens somem). */
export const repelOn = (run) => Boolean(run.repel) && run.floor - run.repel.floor < REPEL_FLOORS
/** Andares que o Repelente ainda dura (0: acabou). */
export const repelLeft = (run) => (repelOn(run) ? REPEL_FLOORS - (run.floor - run.repel.floor) : 0)
/** Os caminhos sem os de selvagens, com o Repelente (se sobrar algum). Igual ao app. */
function repelled(run, route) {
  if (!repelOn(run) || !route?.options) return route
  const options = route.options.filter((o) => o.kind !== 'wild')
  return options.length ? { ...route, options } : route
}
/** Usa um Repelente (da bolsa): vale já nos caminhos de agora e por REPEL_FLOORS andares. null se não dá. */
export function applyRepel(run) {
  if (!(run.repels > 0) || repelOn(run) || run.encounter || run.pending) return null
  const out = { ...run, repels: run.repels - 1, repel: { floor: run.floor } }
  return { ...out, route: repelled(out, run.route) }
}
export function nextFloor(run, data) {
  const out = { ...run, pending: null, encounter: null, saga: null, visiting: null }
  const rand = dice(out)
  // Chegou na cidade: o estoque do Poké Mart dela e o lugar com batalha perto dela.
  if (townHub(data, out) && out.town?.leg !== legOf(out)) {
    out.town = { leg: legOf(out), shop: pickShop(rand, data, out.floor, 8, Boolean(run.townMap)) }
    const trade = townTradeOffer(out, data, rand)
    if (trade) out.town.trade = trade
    // O que a cidade te dá ao chegar (como nos jogos): a vara do Fishing Guru, a Bicycle, o S.S. Ticket.
    const got = (featuresOf(data, out).arrive ?? []).map((k) => addKey(out, k)).filter(Boolean)
    if (got.length) out.town.got = got
  }
  out.route = repelled(out, routeOptions(out, data, rand))
  // Começo de uma rota nova: a missão dela.
  if (routePos(out) === 0 && !atCity(data, out) && run.mission?.leg !== (out.leg ?? 1)) out.mission = newMission(out, data, rand)
  return out
}

/**
 * A corrida da semana (o torneio entre amigos): a mesma semente, o mesmo
 * inicial e uma regra para todo mundo na semana ({week}: a segunda-feira,
 * "AAAA-MM-DD"); o ranking é o andar alcançado. Igual ao app.
 */
export const WEEKLY_RULES = ['normal', 'nuzlocke', 'noItems']
export function weeklyOf(data, week) {
  let h = 2166136261
  for (const ch of String(week)) h = Math.imul(h ^ ch.charCodeAt(0), 16777619) >>> 0
  return { week, seed: h >>> 0, starter: data.starters[h % data.starters.length], rule: WEEKLY_RULES[(h >>> 8) % WEEKLY_RULES.length] }
}
export function startWeekly(factory, data, week) {
  const w = weeklyOf(data, week)
  return startRun(factory, data, w.starter, w.seed, false, { weekly: week, rule: w.rule, nuzlocke: w.rule === 'nuzlocke' })
}

/**
 * A loja de cosméticos (com as moedas da Factory): a Poké Ball que você joga
 * nas batalhas e a moldura da caixa de texto. Igual ao app.
 */
export const COSMETIC_BALLS = {
  'premier-ball': 300, 'luxury-ball': 600, 'heal-ball': 300, 'friend-ball': 400, 'love-ball': 500, 'moon-ball': 500,
  'fast-ball': 400, 'dusk-ball': 400, 'dream-ball': 1000, 'beast-ball': 1200, 'cherish-ball': 1500,
}
export const COSMETIC_FRAMES = { gold: 500, crystal: 600, night: 400, sakura: 600 }
const cosmeticPrice = (kind, id) => (kind === 'ball' ? COSMETIC_BALLS : COSMETIC_FRAMES)[id]
export const hasCosmetic = (factory, kind, id) => (factory.cosmetics?.[kind] ?? []).includes(id)
/** Compra (com moedas) e já usa; null sem moedas ou se não existe. */
export function buyCosmetic(factory, kind, id) {
  const price = cosmeticPrice(kind, id)
  if (price == null || hasCosmetic(factory, kind, id) || factory.coins < price) return null
  const cosmetics = { ...(factory.cosmetics ?? {}), [kind]: [...(factory.cosmetics?.[kind] ?? []), id] }
  return { ...factory, coins: factory.coins - price, cosmetics, [kind === 'ball' ? 'ball' : 'frame']: id }
}
/** Usa um que já tem (null volta para o padrão). */
export function equipCosmetic(factory, kind, id) {
  if (id != null && !hasCosmetic(factory, kind, id)) return factory
  return { ...factory, [kind === 'ball' ? 'ball' : 'frame']: id }
}

/** Perdeu: a corrida acaba; a pontuação vira moedas e o recorde fica salvo. */
export function endRun(factory, run) {
  // A melhoria de moedas soma uma porcentagem ao que a corrida rendeu.
  // Moedas a mais: a melhoria Moedas e todas as de efeito 'coins' (Tesouro e os nós pequenos).
  const bonus = Object.entries(UPGRADE_FX).reduce((n, [k, [kind]]) => n + (kind === 'coins' ? upgradeValue(factory, k) : 0), upgradeValue(factory, 'coins'))
  const coins = Math.round(runCoins(run) * (1 + bonus / 100))
  return {
    ...factory, coins: factory.coins + coins, ...(run.pieces && typeof run.pieces === 'object' ? { pieces: addPieces(piecesOf(factory), piecesOf(run)) } : {}), best: Math.max(factory.best, run.floor - 1), run: null,
    last: { floor: run.floor - 1, coins, ...(run.games ? { games: run.games } : {}), ...(run.pieces && typeof run.pieces === 'object' ? { pieces: piecesOf(run) } : {}), ...(run.weekly ? { weekly: run.weekly } : {}), summary: runSummary(run) },
    gallery: addToGallery(factory.gallery, run),
    history: addToHistory(factory.history, run, coins),
    ...(factory.hunt ? { hunt: huntAfter(factory, run) } : {}),
    // O PC da conta: só o time da corrida (o PC do Centro Pokémon é da corrida e acaba com ela).
    box: addToBox(factory.box, run.team ?? []),
    // O recorde de jogos zerados numa corrida.
    ...((run.games ?? 0) > (factory.bestGames ?? 0) ? { bestGames: run.games } : {}),
  }
}

/** Quantos Pokémon cabem no PC (os mais antigos saem). */
export const BOX_SIZE = 300

/** O Pokémon como fica guardado no PC: espécie, nível, Nature, IVs, EVs (o gênero sai deles), golpes, item e shiny. Igual ao app. */
export function boxEntry(mon, date = new Date().toISOString().slice(0, 10)) {
  return {
    id: mon.id, level: mon.level ?? 1, nature: mon.nature ?? 'Hardy',
    ivs: Object.fromEntries(STATS.map((s) => [s, mon.ivs?.[s] ?? 0])),
    evs: Object.fromEntries(STATS.map((s) => [s, mon.evs?.[s] ?? 0])),
    moves: (mon.moves ?? []).map(String),
    ...(mon.item ? { item: mon.item } : {}),
    ...(mon.shiny ? { shiny: true } : {}),
    date,
  }
}

/** Põe os Pokémon no PC (os novos primeiro). Igual ao app. */
export function addToBox(box, mons, date) {
  return [...mons.filter((m) => m.id > 0 && !m.egg).map((m) => boxEntry(m, date)), ...(box ?? [])].slice(0, BOX_SIZE)
}

/** Solta o Pokémon da posição `index` do PC. */
export function releaseFromBox(factory, index) {
  const box = [...(factory.box ?? [])]
  if (index < 0 || index >= box.length) return factory
  box.splice(index, 1)
  return { ...factory, box }
}

/** O Pokémon do PC como membro de um time (o formato de teamSets.js). Sem golpes guardados, `moves`. Igual ao app. */
export function boxToSet(entry, moves) {
  const list = entry.moves?.length ? entry.moves : moves
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v))
  return {
    level: clamp(entry.level ?? 50, 1, 100), shiny: entry.shiny === true, nature: entry.nature ?? 'Hardy', item: entry.item ?? '', ability: '',
    moves: [0, 1, 2, 3].map((i) => list[i] ?? ''),
    evs: Object.fromEntries(STATS.map((s) => [s, clamp(entry.evs?.[s] ?? 0, 0, 252)])),
    ivs: Object.fromEntries(STATS.map((s) => [s, clamp(entry.ivs?.[s] ?? 31, 0, 31)])),
  }
}

/**
 * O resumo da corrida que acabou (igual ao app): capturas, treinadores
 * vencidos, chefes, insígnias, quem caiu no Nuzlocke, o time e o MVP (quem
 * mais ganhou XP; sem XP contado, o de nível mais alto) — [id, nível, shiny].
 */
/**
 * A Pokédex da conta (como nos jogos): todos os Pokémon pelo número (1 a 1025, sem as formas), os capturados (na conta,
 * nesta corrida e no time) e os vistos (os capturados contam como vistos). Igual ao app.
 */
export function dexBook(factory, data) {
  const all = Object.keys(data.species).map(Number).filter((id) => id >= 1 && id <= 1025).sort((a, b) => a - b)
  const run = factory.run
  const caught = new Set([...(factory.caught ?? []).map(Number), ...(run ? dexOf(run) : []), ...(run ? run.team.map((m) => m.id) : [])])
  const seen = new Set([...(factory.seen ?? []).map(Number), ...caught])
  return { all, caught, seen }
}

export function runSummary(run) {
  const card = (m) => [m.id, m.level ?? 1, m.shiny ? 1 : 0]
  let mvp = null
  for (const m of run.team ?? []) {
    if (!mvp || (m.xpRun ?? 0) > (mvp.xpRun ?? 0) || ((m.xpRun ?? 0) === (mvp.xpRun ?? 0) && (m.level ?? 1) > (mvp.level ?? 1))) mvp = m
  }
  return {
    captures: Math.max(0, dexOf(run).length - 1),
    defeated: run.defeated ?? 0,
    bosses: run.bosses ?? 0,
    badges: run.badges ?? 0,
    ...(run.nuzlocke ? { fallen: run.fallen ?? 0 } : {}),
    ...(run.shinySeen || run.shinyCaught ? { shinySeen: run.shinySeen ?? 0, shinyCaught: run.shinyCaught ?? 0 } : {}),
    team: (run.team ?? []).map(card),
    ...(mvp ? { mvp: card(mvp) } : {}),
  }
}

/**
 * A Pokédex do Pokelike: os Pokémon vistos (os adversários de cada batalha) e
 * os capturados (os do time e da Pokédex da corrida) ficam na conta, para a
 * Pokédex marcar "visto" e "capturado". Devolve a mesma Factory se não mudou
 * nada. Igual ao app.
 */
export function withSeen(factory, data = null) {
  const run = factory?.run
  if (!run) return factory
  const seen = new Set(factory.seen ?? [])
  const caught = new Set(factory.caught ?? [])
  const before = [seen.size, caught.size]
  // A forma regional marca também a espécie dela (o Meowth de Galar conta como Meowth).
  const species = (id) => data?.formSpecies?.[id]?.[8] || null
  for (const f of run.encounter?.foes ?? []) {
    seen.add(f.id)
    if (species(f.id)) seen.add(species(f.id))
  }
  // Capturados na corrida (e quem evoluiu no time).
  for (const id of dexOf(run)) caught.add(id)
  for (const m of run.team ?? []) caught.add(m.id)
  for (const id of [...caught]) if (species(id)) caught.add(species(id))
  // As letras do Unown que você já teve (a coleção das Ruínas de Alph: UNOWN_LETTERS).
  const unown = new Set(factory.unown ?? [])
  for (const m of [...(run.team ?? []), ...(run.pc ?? [])]) if (m?.id === 201) unown.add(m.variant ?? '')
  if (seen.size === before[0] && caught.size === before[1] && unown.size === (factory.unown ?? []).length) return factory
  const sorted = (set) => [...set].sort((a, b) => a - b)
  return { ...factory, seen: sorted(seen), caught: sorted(caught), ...(unown.size ? { unown: UNOWN_LETTERS.filter((l) => unown.has(l)) } : {}) }
}

/** Uma forma regional (Alola, Galar, Hisui, Paldea) pelo id. */
export const isRegionalForm = (id) => id >= 10091 && id <= 10254
const metaCaught = (r) => new Set([...(r._caught ?? []), ...dexOf(r), ...(r.team ?? []).map((m) => m.id)])

/** Quantas corridas o histórico guarda. */
export const HISTORY_SIZE = 10
/** As últimas corridas (a mais nova primeiro): o dia, o andar, as moedas, os itens da árvore, o modo e o resumo. Igual ao app. */
export function addToHistory(history = [], run, coins, date = new Date().toISOString().slice(0, 10)) {
  const entry = {
    date, floor: run.floor - 1, coins,
    ...(run.pieces && typeof run.pieces === 'object' ? { pieces: piecesOf(run) } : {}),
    modes: [...(run.nuzlocke ? ['nuzlocke'] : []), ...RUN_MODES.filter((m) => run[m] != null && run[m] !== false)],
    summary: runSummary(run),
    ...(run.diary?.length ? { diary: run.diary } : {}),
  }
  return [entry, ...history].slice(0, HISTORY_SIZE)
}

/** Quantas corridas a galeria guarda (as melhores). */
export const GALLERY_SIZE = 5

/**
 * A galeria das melhores corridas (igual ao app): o andar, o time ([id, nível,
 * shiny]) e o dia, as de andar mais alto primeiro.
 */
export function addToGallery(gallery = [], run, date = new Date().toISOString().slice(0, 10)) {
  const floor = run.floor - 1
  if (floor < 1) return gallery
  const entry = { floor, team: (run.team ?? []).map((m) => [m.id, m.level ?? 1, m.shiny ? 1 : 0]), date, ...(run.nuzlocke ? { nuzlocke: true } : {}), ...(run.weekly ? { weekly: true } : {}), ...(run.games ? { games: run.games } : {}) }
  return [...gallery, entry].sort((a, b) => b.floor - a.floor).slice(0, GALLERY_SIZE)
}

// ------------------------------------------------------------ para a batalha

/**
 * Nível mínimo para um golpe pelo poder: os evoluídos aprendem muita coisa
 * forte "no nível 1" (Explosion, Heavy Slam...), o que num nível baixo seria
 * covardia; assim um golpe de 90 de poder só vem a partir do nível 30.
 */
export const movePowerLevel = (power) => Math.max(0, Math.floor((power - 40) * 0.6))
/** Golpes que dobram de força a cada turno contam como mais fortes. */
const ESCALATING = { rollout: 80, 'ice-ball': 80 }

/**
 * Os golpes novos subindo de from para to (os por nível que ficam liberados no caminho, com a regra do poder), na ordem
 * em que ele aprende. Igual ao app (movesLearnedBetween).
 */
export function movesLearnedBetween(formMoves, from, to, moves) {
  const knows = (m, level) => m[1] === 'level-up' && m[2] <= level && moves[m[0]] && level >= movePowerLevel(ESCALATING[m[0]] ?? moves[m[0]].power ?? 0)
  const levelUp = [...formMoves].sort((a, b) => a[2] - b[2])
  const before = new Set(levelUp.filter((m) => knows(m, from)).map((m) => m[0]))
  const out = []
  for (const m of levelUp) if (knows(m, to) && !before.has(m[0]) && !out.includes(m[0])) out.push(m[0])
  return out
}

/**
 * Os golpes que ele aprende ao evoluir (como nos jogos novos): os de nível 1 da forma nova que a de antes não aprendia
 * por nível (Charizard: Wing Attack; Charmeleon não aprende). Igual ao app (evolutionMoves).
 */
export function evolutionMoves(newForm, oldForm, moves) {
  const before = new Set(oldForm.filter((m) => m[1] === 'level-up').map((m) => m[0]))
  const out = []
  for (const m of newForm) if (m[1] === 'level-up' && m[2] <= 1 && moves[m[0]] && !before.has(m[0]) && !out.includes(m[0])) out.push(m[0])
  return out
}
/** Aprende move subindo de nível: com vaga entra no fim; com 4, no lugar do golpe slot. current: os golpes de agora. */
export function learnMove(run, index, move, current, slot = -1) {
  const mon = run.team[index]
  if (!mon || current.includes(move)) return run
  const moves = [...current]
  if (moves.length < 4) moves.push(move)
  else if (slot >= 0 && slot < moves.length) moves[slot] = move
  else return run
  return { ...run, team: run.team.map((m, i) => (i === index ? { ...m, moves } : m)) }
}

/** Golpes que ele sabe no nível (os aprendidos por nível até ali), os melhores 4. */
export function movesAt(formMoves, level, types, moves) {
  const learned = []
  for (const [slug, how] of [...formMoves].filter((m) => m[1] === 'level-up' && m[2] <= level).sort((a, b) => a[2] - b[2])) {
    if (!learned.includes(slug) && moves[slug] && how && level >= movePowerLevel(ESCALATING[slug] ?? moves[slug].power ?? 0)) learned.push(slug)
  }
  const power = (s) => (moves[s].category !== 'status' && moves[s].power > 0 ? moves[s].power * (types.includes(moves[s].type) ? 1.5 : 1) * ((moves[s].accuracy ?? 100) / 100) : 0)
  const damaging = learned.filter((s) => power(s) > 0).sort((a, b) => power(b) - power(a))
  const chosen = []
  for (const s of damaging) if (chosen.length < 3 && !chosen.some((c) => moves[c].type === moves[s].type)) chosen.push(s)
  for (const s of damaging) if (chosen.length < 3 && !chosen.includes(s)) chosen.push(s)
  for (const s of [...learned].reverse()) if (chosen.length < 4 && !chosen.includes(s)) chosen.push(s)
  return chosen.length ? chosen : ['tackle']
}

/** A Bolsa de cada lado: a sua é a da corrida; só os chefes da história usam itens (mais nos andares altos). */
/**
 * A personalidade de cada chefe (líder, Elite, Campeão, vilão, rival), sempre a mesma para o mesmo nome: o agressivo
 * só ataca e nunca troca; o estrategista prepara a luta (status, clima, bônus); o que troca muito busca a vantagem.
 * Igual ao app.
 */
export const BOSS_STYLES = ['aggressive', 'tactical', 'switcher']
export function bossStyleOf(name) {
  let h = 2166136261
  for (const ch of String(name)) h = Math.imul(h ^ ch.charCodeAt(0), 16777619) >>> 0
  return BOSS_STYLES[h % BOSS_STYLES.length]
}
export function bossStyle(run) {
  const kind = run.encounter?.kind
  if (kind !== 'boss' && kind !== 'rival' && kind !== 'rematch') return ''
  return bossStyleOf(run.encounter.boss?.name ?? run.encounter.rival?.name ?? kind)
}
export function bagsFor(run) {
  const floor = run.floor
  const kind = run.encounter?.kind
  const none = { ...Object.fromEntries(BALL_IDS.map((id) => [id, 0])), potion: 0, 'super-potion': 0, 'hyper-potion': 0, 'max-potion': 0, revive: 0 }
  const foe = kind === 'boss'
    // Os itens X do chefe (como nos jogos): um de cada, a partir do andar 10.
    ? { ...none, 'hyper-potion': 1 + Math.floor(floor / 40), 'max-potion': floor >= 60 ? 1 : 0, revive: floor >= 100 ? 1 : 0, 'x-attack': floor >= 10 ? 1 : 0, 'x-sp-atk': floor >= 10 ? 1 : 0 }
    : none
  const mine = { ...none, ...run.bag }
  // Nuzlocke sem itens na batalha: só as Poké Balls entram (as poções ficam para fora dela).
  return [nuzRule(run, 'noBattleItems') ? Object.fromEntries(Object.entries(mine).map(([id, n]) => [id, BALL_IDS.includes(id) ? n : 0])) : mine, foe]
}

/**
 * A captura na batalha (input.capture do motor): só com selvagens. rates: a
 * taxa de captura de cada adversário; dusk: rota escura (Dusk Ball 3×).
 */
export function captureFor(run, data) {
  const { kind, foes, biome } = run.encounter ?? {}
  if (kind !== 'wild' && kind !== 'wildboss') return null
  // No reide não se joga bola: vencendo, ele é seu.
  if (run.encounter.raid) return null
  // Nuzlocke: um capturado por área.
  // Nuzlocke: um capturado por área (a rota, a cidade e cada lugar contam separados).
  if (run.nuzlocke && areaUsed(run) && !(nuzRule(run, 'shinyClause') && foes.some((f) => f.shiny))) return null
  // Nuzlocke sem lendários: lendários e míticos não podem ser capturados.
  if (nuzRule(run, 'noLegendary') && foes.some((f) => [1, 2].includes(speciesOf(data, f.id)?.[2]))) return null
  // Monotipo: só quem tem um tipo do inicial.
  if (run.mono && !foes.some((f) => (speciesOf(data, f.id)?.[4] ?? []).some((t) => run.mono.includes(t)))) return null
  return { rates: foes.map((f) => speciesOf(data, f.id)?.[5] ?? 45), dusk: DARK_BIOMES.includes(biome), ...(run.encounter?.ultra ? { beast: true } : {}), dex: dexOf(run).length, ...(run.catchBonus || mealOn(run, 'sandwich') ? { bonus: (run.catchBonus ?? 0) + (mealOn(run, 'sandwich') ? SANDWICH_CATCH : 0) } : {}) }
}

/**
 * A ordem na batalha: quem está de pé primeiro (o primeiro entra em campo). Posições no time da corrida.
 * Nuzlocke (leaderCount): contra o líder, a Elite dos Quatro e o Campeão, só tantos quantos ele tem.
 */
export function battleOrder(run) {
  const order = [...run.team.keys()].sort((a, b) => Number((run.team[b].hp ?? 1) > 0) - Number((run.team[a].hp ?? 1) > 0))
  const boss = run.encounter?.kind === 'boss' && CITY_KINDS.includes(run.encounter.boss?.kind)
  return boss && nuzRule(run, 'leaderCount') ? order.slice(0, Math.max(1, run.encounter.foes.length)) : order
}

/**
 * Sem limite de IVs e EVs: o motor aceita até 31 e 252; o que passa disso vira
 * pontos no atributo pela conta dos jogos (IV + EV/4) × nível / 100.
 */
export function overflowPoints(ivs, evs, level) {
  return Object.fromEntries(STATS.map((s) => [s, Math.floor(((Math.max(0, (ivs?.[s] ?? 0) - 31) + Math.max(0, (evs?.[s] ?? 0) - 252) / 4) * level) / 100)]))
}
const capStats = (stats, max) => Object.fromEntries(STATS.map((s) => [s, Math.min(max, Math.max(0, Math.floor(stats?.[s] ?? 0)))]))

const shinyBoost = () => Object.fromEntries(STATS.map((s) => [s, SHINY_BOOST]))

/** A porcentagem a mais nos atributos: os itens extras, as cartas do time e o shiny. */
export function boostOf(run, mon) {
  let out = { ...zero(), ...(run.teamBoost ?? {}) }
  if (mon.shiny) out = addStats(out, shinyBoost())
  if (mon.alpha) out = addStats(out, Object.fromEntries(STATS.map((s) => [s, ALPHA_BOOST])))
  if (mealOn(run, 'curry')) out = addStats(out, Object.fromEntries(STATS.map((s) => [s, CURRY_BOOST])))
  // Nuzlocke sem itens de segurar: os extras também não contam.
  if (!nuzRule(run, 'noHeldItems')) for (const id of mon.extras ?? []) out = addStats(out, HELD_BOOST[id])
  return Object.fromEntries(STATS.map((s) => [s, round3(out[s])]))
}

/** O Pokémon da corrida como membro de time (battleSetup.battleMons). moveList: os do nível (se ele não aprendeu outros). */
export function memberOf(run, mon, moveList, data = null) {
  const gimmick = data ? gimmickOf(data, run, mon) : ''
  return {
    id: mon.id,
    set: {
      level: mon.level, levelCap: 'none', nature: mon.nature, ivs: capStats(mon.ivs, 31), evs: capStats(mon.evs, 252), item: nuzRule(run, 'noHeldItems') ? '' : mon.item ?? '',
      moves: mon.moves?.length ? mon.moves : moveList, lockMoves: true, shiny: Boolean(mon.shiny), ...(gimmick ? { gimmick } : {}), ...(mon.ha ? { ability: 'hidden' } : mon.ab ? { ability: 'second' } : {}), ...(mon.ball ? { ball: mon.ball } : {}), ...(mon.alpha ? { alpha: true } : {}), ...(mon.tera ? { tera: mon.tera } : {}), ...(mon.variant ? { variant: mon.variant } : {}), ...(mon.shadow > 0 ? { shadow: true } : {}),
      bonus: overflowPoints(mon.ivs, mon.evs, mon.level), boost: boostOf(run, mon), hpRatio: mon.hp ?? 1,
    },
  }
}

/** Um adversário do andar como membro de time. */
export function foeMember(foe, moveList) {
  const ivs = Object.fromEntries(STATS.map((s) => [s, foe.iv])), evs = Object.fromEntries(STATS.map((s) => [s, foe.ev ?? 0]))
  return {
    id: foe.id,
    set: {
      level: foe.level, levelCap: 'none', ivs: capStats(ivs, 31), evs: capStats(evs, 252), moves: moveList, lockMoves: true, bonus: overflowPoints(ivs, evs, foe.level),
      ...(foe.boost || foe.shiny || foe.raidHp ? { boost: Object.fromEntries(STATS.map((s) => [s, round3((foe.boost ?? 0) + (foe.shiny ? FOE_SHINY_BOOST : 0) + (s === 'hp' ? foe.raidHp ?? 0 : 0))])) } : {}),
      ...(foe.shiny ? { shiny: true } : {}),
      ...(foe.ha ? { ability: 'hidden' } : {}),
      ...(foe.alpha ? { alpha: true } : {}),
      ...(foe.variant ? { variant: foe.variant } : {}),
      ...(foe.shadow ? { shadow: true } : {}),
      ...(foe.totem ? { totem: true } : {}),
      ...(foe.ultra ? { ultra: true } : {}),
      ...(foe.item ? { item: foe.item } : {}),
      ...(foe.gimmick ? { gimmick: foe.gimmick } : {}),
      ...(foe.tera ? { tera: foe.tera } : {}),
      ...(foe.hpRatio != null ? { hpRatio: foe.hpRatio } : {}),
    },
  }
}
