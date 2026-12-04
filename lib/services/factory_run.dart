// lib/services/factory_run.dart
//
// Battle Factory, um roguelike com a história de cada região: na primeira vez
// um inicial grátis (de qualquer geração), os outros se compram com moedas.
// Andares sem fim pelo mapa (de cidade em cidade): em cada andar, 2 ou 3
// caminhos (selvagem do bioma da rota, com captura na batalha e uma chance
// para cada bola; treinador; treinador forte com item; Poké Mart; Centro
// Pokémon; evento); a cada
// 10 andares um chefe da história (líderes, rival e vilões, Elite dos Quatro e
// Campeão de um jogo sorteado; depois, outra região); nos andares 5, 15, 25...
// às vezes um chefe sem treinador (Mega, Gigantamax ou lendário). Sem cura
// entre andares (Bolsa, loja, Enfermeira Joy); loja com TMs, Move Tutor, Move
// Reminder, pedras de evolução, Dynamax Band e Tera Orb; chefes deixam Cristais
// Z e as Megas a Mega Pedra. Sem limite de nível, IVs, EVs ou itens. Shiny é 1
// em 4096 (+10% nos atributos).
// A corrida fica na conta (league.factory) no mesmo formato e com o mesmo
// sorteio do site (web-site/src/lib/factoryRun.js, onde está a conta da
// dificuldade): começa no app e continua no site.

import 'dart:convert';
import 'dart:math' as math;

import 'ota_update.dart';

typedef Json = Map<String, dynamic>;

class FactoryData {
  /// id → [xp base, total de atributos, raridade (0 comum, 1 lendário, 2 mítico, 3 bebê), [EVs que dá], [tipos], taxa de captura].
  final Map<int, List> species;

  /// id → [[evolui para, nível, item?], ...] (com item: só usando o item, como as pedras).
  final Map<int, List<List>> evolutions;
  final List<int> starters;

  /// Chefes por jogo, na ordem da história: [{region, game, leaders: [{id, name, trainer, kind, city, team, pool}]}].
  final List<Json> bosses;

  /// Formas regionais dos chefes: id da forma → espécie.
  final Map<int, int> forms;

  /// Mega: espécie → [[Mega Pedra, id da Mega]]; espécies com Gigantamax; Cristal Z por tipo; TMs; itens de evolução.
  final Map<int, List<List>> megas;
  final List<int> gmax;
  final Map<String, String> zcrystals;
  final List<String> tms, stones;

  /// A história de cada região (tool/factory_stories.py).
  final Map<String, Map<String, String>> stories;

  /// O mapa de cada região (tool/factory_routes.py): {cities: {cidade: [lugar, rota, lugar no caminho, lugar da cidade]}, start: {região: cidade}}.
  final Json routes;

  /// As formas regionais (Alola, Galar, Hisui, Paldea) e as femininas: id → os mesmos dados de [species], com os tipos e
  /// atributos da forma.
  final Map<int, List> formSpecies;

  /// Formas e evoluções por região e por gênero (tool/build_factory_data.py, REGIONAL): {forms, evolveIn, regionEvos,
  /// gender, femaleForm}.
  final Json regional;

  /// As cenas da história de cada região (tool/factory_scenes.py): {cities: {cidade: falas}, bosses: {"Nome@Cidade":
  /// {before, last, after}}}; cada fala é [quem fala, pt, en, fr, es].
  final Json scenes;

  /// As formas que um item muda (Rotom Catalog, Gracidea, Meteorite): espécie → [item, [formas]].
  final Map<int, List> itemForms;

  /// Os itens que os selvagens seguram (como nos jogos): espécie → [itens].
  final Map<int, List<String>> held;
  const FactoryData(this.species, this.evolutions, this.starters,
      [this.bosses = const [], this.forms = const {}, this.megas = const {}, this.gmax = const [], this.zcrystals = const {},
      this.tms = const [], this.stones = const [], this.stories = const {}, this.routes = const {}, this.formSpecies = const {},
      this.regional = const {}, this.scenes = const {}, this.itemForms = const {}, this.held = const {}]);

  static Future<FactoryData>? _loading;

  /// Os dados já carregados (as telas abrem sem esperar de novo).
  static FactoryData? loaded;
  /// Os dados do Pokelike: os baixados pela rede (OtaUpdate) ou os do APK.
  static Future<FactoryData> load() => _loading ??= OtaUpdate.load('factory.json', (t) => loaded = parse(jsonDecode(t) as Json));

  static FactoryData parse(Json j) {
    final species = {for (final e in (j['species'] as Map).entries) int.parse('${e.key}'): e.value as List};
    return FactoryData(
      // Em ordem de id, como o site (Object.entries).
      Map.fromEntries(species.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
      {
        for (final e in (j['evolutions'] as Map).entries)
          int.parse('${e.key}'): [
            for (final x in e.value as List) [for (final v in x as List) v is num ? v.toInt() : v]
          ]
      },
      [for (final v in j['starters'] as List) (v as num).toInt()],
      [for (final b in (j['bosses'] as List?) ?? const []) Map<String, dynamic>.from(b as Map)],
      {for (final e in ((j['forms'] as Map?) ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()},
      {
        for (final e in ((j['megas'] as Map?) ?? const {}).entries)
          int.parse('${e.key}'): [
            for (final x in e.value as List) [for (final v in x as List) v is num ? v.toInt() : v]
          ]
      },
      [for (final v in (j['gmax'] as List?) ?? const []) (v as num).toInt()],
      {for (final e in ((j['zcrystals'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      [for (final v in (j['tms'] as List?) ?? const []) '$v'],
      [for (final v in (j['stones'] as List?) ?? const []) '$v'],
      {
        for (final e in ((j['stories'] as Map?) ?? const {}).entries)
          '${e.key}': {for (final x in (e.value as Map).entries) '${x.key}': '${x.value}'}
      },
      Map<String, dynamic>.from((j['routes'] as Map?) ?? const {}),
      {for (final e in ((j['formSpecies'] as Map?) ?? const {}).entries) int.parse('${e.key}'): e.value as List},
      Map<String, dynamic>.from((j['regional'] as Map?) ?? const {}),
      Map<String, dynamic>.from((j['scenes'] as Map?) ?? const {}),
      {for (final e in ((j['itemForms'] as Map?) ?? const {}).entries) int.parse('${e.key}'): e.value as List},
      {for (final e in ((j['held'] as Map?) ?? const {}).entries) int.parse('${e.key}'): [for (final x in e.value as List) '$x']},
    );
  }

  /// Espécie (para XP, EVs e evolução) de um id, que pode ser uma forma regional.
  List? speciesOf(int id) => species[id] ?? formSpecies[id] ?? species[forms[id]];

  /// Um mapa id → id da tabela regional (regional[key][região]), ou vazio.
  Map<int, int> regionalMap(String key, String? region) => {
        for (final e in (((regional[key] as Map?)?[region] as Map?) ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()
      };
  int bstOf(int id) => ((speciesOf(id)?[1] as num?) ?? 400).toInt();
}

class FactoryRun {
  FactoryRun._();

  static const stats = ['hp', 'atk', 'def', 'spa', 'spd', 'spe'];
  static const natures = ['Hardy', 'Lonely', 'Brave', 'Adamant', 'Naughty', 'Bold', 'Docile', 'Relaxed', 'Impish', 'Lax', 'Timid', 'Hasty', 'Serious',
    'Jolly', 'Naive', 'Modest', 'Mild', 'Quiet', 'Bashful', 'Rash', 'Calm', 'Gentle', 'Sassy', 'Careful', 'Quirky'];
  static const maxTeam = 6, startLevel = 5, startBalls = 5, bossEvery = 10;

  /// As Poké Balls (a chance de cada uma está no motor de batalha: BALLS em tool/battle-engine/engine.mjs).
  static const ballIds = ['poke-ball', 'great-ball', 'ultra-ball', 'quick-ball', 'net-ball', 'dusk-ball', 'timer-ball', 'beast-ball', 'master-ball'];

  /// A Bolsa do começo da corrida (os itens gastos na batalha não voltam).
  static const startBag = {'poke-ball': startBalls, 'potion': 4, 'super-potion': 1, 'hyper-potion': 0, 'max-potion': 0, 'revive': 1};
  /// Os itens X da Bolsa (igual ao site).
  static const xBag = ['x-attack', 'x-defense', 'x-sp-atk', 'x-sp-def', 'x-speed', 'x-accuracy', 'dire-hit', 'guard-spec'];
  static const bagItems = [...ballIds, 'potion', 'super-potion', 'hyper-potion', 'max-potion', 'revive', 'escape-rope', ...xBag];

  /// Escape Rope: se perder uma batalha, o time foge com pouco HP em vez de a corrida acabar.
  static const escapeHp = 0.1;

  /// Quanto cada item da Bolsa cura (parte do HP máximo; igual na batalha: healPct do motor).
  static const healShare = {'potion': 0.25, 'super-potion': 0.5, 'hyper-potion': 0.75, 'max-potion': 1.0};
  static const joyChance = 0.05, shinyChance = 1 / 4096;

  /// Venceu a Elite dos Quatro e o Campeão sem nenhum desmaio: o prêmio.
  static const leagueFlawless = 'master-ball';

  /// O seu shiny: +25% em todos os atributos (o adversário shiny, +10%). Igual ao site.
  static const shinyBoost = 0.25, foeShinyBoost = 0.1;

  /// Pokémon Alfa (como em Legends: Arceus): de vez em quando, a partir do andar alphaFloor, um selvagem sozinho vem
  /// maior, com olhos vermelhos, alphaLevels níveis acima e alphaBoost a mais em tudo. Capturado, fica Alfa (maior,
  /// com o bônus e IVs altos). Igual ao site.
  static const alphaFloor = 10, alphaLevels = 5, alphaIvs = 20;
  static const alphaChance = 0.05, alphaBoost = 0.1;

  /// Batalha de Rotação (como no Black & White): em Unova, a partir do andar rotationFloor, alguns treinadores (com 3
  /// ou mais Pokémon) lutam em Rotação: 3 na roda, girar não gasta o turno. Igual ao site.
  static const rotationFloor = 8, rotationChance = 0.25;

  /// Os reides (como em Sword/Shield e Scarlet/Violet): em Galar, uma toca de Reide Dynamax (o chefe Gigantamax); em
  /// Paldea, um cristal de Reide Tera (o chefe Terastalizado). Um caminho a mais na rota (uma vez por rota), com 3
  /// aliados que atacam junto e um escudo de energia no chefe. Vencendo, ele é seu (sem jogar bola) e o Reide Tera dá
  /// Tera Shards do tipo dele (teraShardCost trocam o Tera Type de um Pokémon). Igual ao site.
  static const raidRegions = {'Galar': 'max', 'Armor': 'max', 'Crown': 'max', 'Paldea': 'tera', 'Kitakami': 'tera', 'Blueberry': 'tera'};
  static const raidFloor = 6, teraShardCost = 3;
  static const raidChance = 0.35, raidHp = 1.5;

  /// Os 3 aliados do reide (os amigos de cada jogo).
  static const raidAllyNames = {'max': ['Hop', 'Leon', 'Sonia'], 'tera': ['Nemona', 'Arven', 'Penny']};

  /// As estrelas do reide (1 a 5): mais fundo na corrida, mais forte.
  static int raidStars(Json run) => math.max(1, math.min(5, 1 + _int(run['floor']) ~/ 12));

  /// Quantas Tera Shards o Reide Tera dá (as estrelas + 1).
  static int raidShards(Json run) {
    final enc = run['encounter'] as Map?;
    final foes = (enc?['foes'] as List?) ?? const [];
    return enc?['raid'] == 'tera' && foes.isNotEmpty && (foes.first as Map)['tera'] != null ? _int(enc!['stars'] ?? 1) + 1 : 0;
  }

  /// O chefe do reide como prêmio: sem o HP a mais nem a mecânica (ele vem com os IVs fortes).
  static Json _raidPrize(Map f) => {for (final e in f.entries) if (!const {'raidHp', 'gimmick', 'title', 'boost', 'item'}.contains(e.key)) '${e.key}': e.value};

  /// Exp. Candy (como no Sword/Shield): os doces de XP que os reides dão (pelas estrelas). No time (TIME > OPÇÕES), cada
  /// um dá o XP dele direto (sobe de nível e evolui como o Rare Candy). Igual ao site.
  static const expCandies = {'exp-candy-xs': 100, 'exp-candy-s': 800, 'exp-candy-m': 3000, 'exp-candy-l': 10000, 'exp-candy-xl': 30000};
  static const raidCandies = {1: ('exp-candy-xs', 3), 2: ('exp-candy-s', 2), 3: ('exp-candy-m', 2), 4: ('exp-candy-l', 1), 5: ('exp-candy-xl', 1)};
  static (String, int) raidCandy(Object? stars) => raidCandies[_int(stars ?? 1).clamp(1, 5)]!;

  /// Usa um Exp. Candy no Pokémon index (null se não dá: sem doce ou no limite de nível do Nuzlocke).
  static Json? eatCandy(Json run, FactoryData data, int index, String candy) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length || !expCandies.containsKey(candy) || _int((run['candies'] as Map?)?[candy] ?? 0) <= 0) return null;
    final mon = team[index];
    final cap = levelCapOf(data, run);
    final now = _int(mon['exp'] ?? expAt(_int(mon['level'])));
    final exp = cap != null ? math.min(expCandies[candy]!, expAt(cap) - now) : expCandies[candy]!;
    if (exp <= 0) return null;
    final out = _copy(run);
    out['candies'] = {...Map<String, dynamic>.from(run['candies'] as Map), candy: _int((run['candies'] as Map)[candy]) - 1};
    final (grown, _, _) = _gainExp({...mon, 'exp': now}, exp, data, _dice(out), regionOf(data, out));
    final after = [for (var i = 0; i < team.length; i++) i == index ? grown : team[i]];
    out['team'] = withShedinja(out, team, after, _dice(out));
    return out;
  }

  /// Troca o Tera Type do Pokémon index gastando teraShardCost Tera Shards do tipo (null se não dá). Igual ao site.
  static Json? setTera(Json run, int index, String type) {
    final team = teamOf(run);
    final shards = Map<String, dynamic>.from((run['teraShards'] as Map?) ?? const {});
    if (index < 0 || index >= team.length || !teraTypes.contains(type) || team[index]['tera'] == type || _int(shards[type] ?? 0) < teraShardCost) return null;
    shards[type] = _int(shards[type]) - teraShardCost;
    return {...run, 'teraShards': shards, 'team': [for (var i = 0; i < team.length; i++) i == index ? {...team[i], 'tera': type} : team[i]]};
  }
  static const rotationRegions = ['Unova'];

  /// Nos andares 5, 15, 25...: chance de um chefe sem treinador (Mega, Gigantamax ou lendário).
  static const wildBossChance = 0.4;

  /// O chefe sem treinador sorteado (sem um tipo pedido): a chance de cada um; o lendário é o mais raro.
  static const wildBossOdds = {'mega': 0.5, 'gmax': 0.35, 'legend': 0.15};

  static Json _zero() => {for (final s in stats) s: 0};
  static Json _add(Map? a, Map? b) => {for (final s in stats) s: ((a?[s] as num?) ?? 0).toInt() + ((b?[s] as num?) ?? 0).toInt()};
  static Json _copy(Json j) => jsonDecode(jsonEncode(j)) as Json;
  static double _round3(num n) => (n * 1000).round() / 1000;
  // Potências com multiplicação e raiz: o mesmo resultado do site.
  static double _pow15(double x) => x * math.sqrt(x);
  static double _pow8(double x) {
    final x2 = x * x, x4 = x2 * x2;
    return x4 * x4;
  }

  static int _int(Object? v) => (v as num).toInt();

  /// XP total para chegar ao nível (crescimento médio, n³).
  static int expAt(int level) => level * level * level;

  // ------------------------------------------------------------ sorteio

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;

  /// mulberry32, igual ao site: devolve (valor 0..1, próximo estado).
  static (double, int) nextRandom(int state) {
    final t = (state + 0x6d2b79f5) & 0xFFFFFFFF;
    var r = _imul(t ^ (t >> 15), t | 1);
    r = (r ^ ((r + _imul(r ^ (r >> 7), r | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return (((r ^ (r >> 14)) & 0xFFFFFFFF) / 4294967296, t);
  }

  /// Um sorteador que avança run['seed'].
  static double Function() _dice(Json run) => () {
        final (value, seed) = nextRandom(_int(run['seed']));
        run['seed'] = seed;
        return value;
      };
  static T _pick<T>(List<T> list, double Function() rand) => list[(rand() * list.length).floor()];

  // ------------------------------------------------------------ dificuldade

  /// Nível base dos adversários no andar (sem teto): o Campeão do primeiro jogo (andar ~185) fica perto do nível 100. Igual ao site.
  static const foeLevelSlope = 0.53;
  static int foeLevelAt(int floor) => 2 + ((floor - 1) * foeLevelSlope).floor();
  /// EVs (por atributo) dos adversários no andar: até 252 (o que passa disso vem do jogo da corrida, gameTier).
  static int foeEvsAt(int floor) => math.min(252, 3 * floor);
  /// IVs dos adversários no andar: até 31 (o que passa disso vem do jogo da corrida, gameTier).
  static int foeIvsAt(int floor) => math.min(31, floor ~/ 2);

  /// A dificuldade sobe a cada jogo da corrida: o primeiro (com o pós-jogo) é só o nível do andar;
  /// ao começar o jogo seguinte, os adversários ganham, por jogo já vencido, IVs e EVs acima do limite
  /// e uma porcentagem em todos os atributos. Sem teto: as cartas de atributo também crescem (cardPower). Igual ao site.
  static const gameTier = (iv: 4, ev: 64, boost: 0.08);

  /// Quantos jogos a corrida já terminou (o degrau da dificuldade).
  static int tierOf(Json? run) => ((run?['games'] as num?) ?? 0).toInt();

  /// O bônus de todos os atributos dos adversários no degrau.
  static double foeBoostAt(int tier) => (tier * gameTier.boost * 1000).round() / 1000;

  /// O rival evolui junto (como nos jogos): a cada vez que você o vence, o time dele volta [rivalGrowthStep] nível mais
  /// forte (até [rivalGrowthMax]). Igual ao site.
  static const rivalGrowthStep = 1, rivalGrowthMax = 6;

  /// O rival lembra de você: os selvagens que você venceu sem capturar (os últimos [missedMax]) ele pegou e treinou. O
  /// primeiro do time dele vira um deles (do mesmo nível), quando ele tem mais de um. Igual ao site.
  static const missedMax = 6;
  static Json rivalPayback(Json encounter, Json? run, FactoryData data) {
    final missed = [for (final id in (run?['missed'] as List?) ?? const []) if (data.species[_int(id)] != null) _int(id)];
    final boss = encounter['boss'] as Map?;
    final foes = (encounter['foes'] as List?) ?? const [];
    if (missed.isEmpty || boss?['kind'] != 'rival' || boss?['guest'] == true || foes.length < 2) return encounter;
    final id = missed[_int(run?['rivalWins'] ?? 0) % missed.length];
    final first = Map<String, dynamic>.from(foes.first as Map);
    return {...encounter, 'payback': id, 'foes': [{...first, 'id': devolve(data, id, _int(first['level'])), 'item': null}, ...foes.skip(1)]};
  }
  static Json rivalGrowth(Json encounter, Json? run) {
    final wins = math.min(rivalGrowthMax, _int(run?['rivalWins'] ?? 0) * rivalGrowthStep);
    final boss = encounter['boss'] as Map?;
    if (wins == 0 || boss?['kind'] != 'rival' || boss?['guest'] == true) return encounter;
    return {
      ...encounter,
      'foes': [for (final f in encounter['foes'] as List) {...(f as Map).cast<String, dynamic>(), 'level': _int(f['level']) + wins}],
    };
  }

  /// Os adversários do encontro com o degrau do jogo da corrida.
  /// Os desvios (cavernas, mar, bases, os lugares da cidade e os raros) também sobem a dificuldade: cada um vencido
  /// deixa todos os adversários dali em diante detourLevel níveis acima, além do que o andar já sobe (no desvio, o time
  /// ganha XP, itens e capturas a mais; sem isso, quem pega todos fica muito à frente). Igual ao site.
  static const detourLevel = 2;
  static int detourLift(Json? run) => detourLevel * _int(run?['dungeons'] ?? 0);
  static Json detourFoes(Json encounter, Json? run) {
    final lift = detourLift(run);
    if (lift == 0 || encounter['foes'] == null) return encounter;
    return {
      ...encounter,
      'foes': [for (final f in encounter['foes'] as List) {...(f as Map).cast<String, dynamic>(), 'level': _int(f['level']) + lift}],
    };
  }

  static Json tierFoes(Json encounter, Json? run) {
    final tier = tierOf(run);
    if (tier == 0 || encounter['foes'] == null) return encounter;
    final boost = foeBoostAt(tier);
    return {
      ...encounter,
      'foes': [
        for (final f in encounter['foes'] as List)
          {
            ...(f as Map).cast<String, dynamic>(),
            'iv': ((f['iv'] as num?) ?? 0).toInt() + tier * gameTier.iv,
            'ev': ((f['ev'] as num?) ?? 0).toInt() + tier * gameTier.ev,
            'boost': ((((f['boost'] as num?) ?? 0) + boost) * 1000).round() / 1000,
          },
      ],
    };
  }

  /// Depois do andar winHealFloor (os treinadores já vêm com o time quase todo), cada vitória cura winHealPct% do HP de quem está de pé.
  static const winHealFloor = 60;
  static const winHealPct = 25;
  /// Preço da loja no andar: cresce junto com o dinheiro (nível e tamanho dos times dos treinadores). Igual ao site.
  static double priceScale(int floor) => (1 + (floor - 1) / 20) * (1 + 0.4 * math.min(5, floor ~/ 12));

  /// Nos 10 primeiros andares, mais dinheiro (até o dobro no 1º).
  static double earlyMoney(int floor) => 1 + math.max(0, 11 - floor) / 10;
  static int speciesBudget(int floor) => 290 + floor * 7;

  /// Quantos níveis depois do nível em que existe uma forma ainda entra mesmo com a força abaixo da faixa do andar. Igual ao site.
  static const freshLevels = 15;

  // ------------------------------------------------------------ itens e cartas

  /// Itens de segurar: o principal tem o efeito de verdade; cada um a mais dá esta porcentagem.
  static const heldBoost = <String, Map<String, double>>{
    'choice-band': {'atk': 0.05}, 'choice-specs': {'spa': 0.05}, 'choice-scarf': {'spe': 0.05},
    'life-orb': {'atk': 0.03, 'spa': 0.03}, 'expert-belt': {'atk': 0.02, 'spa': 0.02}, 'muscle-band': {'atk': 0.02}, 'wise-glasses': {'spa': 0.02},
    'leftovers': {'hp': 0.04}, 'sitrus-berry': {'hp': 0.03}, 'assault-vest': {'spd': 0.05}, 'rocky-helmet': {'def': 0.04},
    'eviolite': {'def': 0.04, 'spd': 0.04}, 'focus-sash': {'hp': 0.02, 'def': 0.01, 'spd': 0.01}, 'quick-claw': {'spe': 0.03},
    'shell-bell': {'hp': 0.02}, 'black-sludge': {'hp': 0.03}, 'weakness-policy': {'atk': 0.02, 'spa': 0.02}, 'lum-berry': {'hp': 0.02},
    'scope-lens': {'atk': 0.02, 'spa': 0.02}, 'bright-powder': {'spe': 0.02}, 'air-balloon': {'spe': 0.02}, 'heavy-duty-boots': {'def': 0.01, 'spd': 0.01},
    'kings-rock': {'atk': 0.02},
    // Lucky Egg: sem atributo; quem segura ganha mais XP (luckyEgg).
    'lucky-egg': {},
  };
  static const vitamins = {'hp-up': 'hp', 'protein': 'atk', 'iron': 'def', 'calcium': 'spa', 'zinc': 'spd', 'carbos': 'spe'};
  static const vitaminEvs = 24, bottleCapIvs = 3;

  /// Mints (como no Sword/Shield): trocam a Nature (o efeito nos atributos). '<nature>-mint' → Nature. Igual ao site.
  static final mints = <String, String>{
    for (final n in ['Lonely', 'Adamant', 'Naughty', 'Brave', 'Bold', 'Impish', 'Lax', 'Relaxed', 'Modest', 'Mild', 'Rash', 'Quiet', 'Calm', 'Gentle', 'Careful', 'Sassy', 'Timid', 'Hasty', 'Jolly', 'Naive', 'Serious']) '${n.toLowerCase()}-mint': n,
  };
  static const mintPrice = 300;

  /// Chance de uma Mint na loja (uma só, sorteada).
  static const mintChance = 0.4;

  /// Ability Capsule: troca para a outra habilidade normal (se a espécie tiver duas). Ability Patch: liga ou desliga a
  /// habilidade oculta. Igual ao site.
  static const abilityCapsule = 'ability-capsule', abilityPatch = 'ability-patch';

  /// Preço no 1º andar (priceScale aumenta com o andar). A ordem é a do site.
  static final shop = <String, int>{
    'poke-ball': 50, 'great-ball': 120, 'ultra-ball': 250, 'quick-ball': 200, 'net-ball': 150, 'dusk-ball': 150, 'timer-ball': 150,
    // Rara na loja (3%): sempre captura.
    'master-ball': 5000,
    'potion': 40, 'super-potion': 90, 'hyper-potion': 160, 'max-potion': 300, 'revive': 180,
    'rare-candy': 120,
    for (final k in vitamins.keys) k: 90,
    'bottle-cap': 200,
    abilityCapsule: 600, abilityPatch: 1500,
    for (final k in heldBoost.keys) k: 250,
    // Serviços e chaves das mecânicas.
    'move-tutor': 300, 'move-reminder': 150, 'dynamax-band': 2500, 'tera-orb': 2500,
    'escape-rope': 450,
    // Os itens X (vão para a Bolsa; usados na batalha em quem está em campo).
    'x-attack': 150, 'x-defense': 150, 'x-sp-atk': 150, 'x-sp-def': 150, 'x-speed': 150, 'x-accuracy': 120, 'dire-hit': 120, 'guard-spec': 120,
    // Exp. Share: o time todo ganha XP (quem não lutou, a metade).
    'exp-share': 800,
    // Mapa (Town Map): mostra o mapa da rota e deixa escolher o caminho nas bifurcações (sem ele, vai às cegas).
    'town-map': 200,
    // Repelente: os caminhos de selvagens somem por repelFloors andares (sempre à venda).
    'repel': 60,
  };

  /// Preço base de um TM ("tm:<golpe>") e de uma pedra de evolução ("evo:<item>").
  static const tmPrice = 220, evoPrice = 400;

  /// Fichas de serviço (gastas ao ensinar um golpe).
  static const tokens = ['move-tutor', 'move-reminder'];

  /// Cartas de bônus (depois de cada chefe, escolhe 1 de 3). Igual ao site.
  static const cards = <String, ({String label, Map<String, double>? team, int levels, String? mult, double by, int balls, bool heal})>{
    'atk': (label: '+6% de Ataque e Ataque Especial para o time todo', team: {'atk': 0.06, 'spa': 0.06}, levels: 0, mult: null, by: 0, balls: 0, heal: false),
    'def': (label: '+6% de Defesa e Defesa Especial para o time todo', team: {'def': 0.06, 'spd': 0.06}, levels: 0, mult: null, by: 0, balls: 0, heal: false),
    'hp': (label: '+8% de HP para o time todo', team: {'hp': 0.08}, levels: 0, mult: null, by: 0, balls: 0, heal: false),
    'spe': (label: '+6% de Velocidade para o time todo', team: {'spe': 0.06}, levels: 0, mult: null, by: 0, balls: 0, heal: false),
    'level': (label: '+3 níveis para o time todo', team: null, levels: 3, mult: null, by: 0, balls: 0, heal: false),
    'money': (label: '+50% de dinheiro por Pokémon derrotado', team: null, levels: 0, mult: 'money', by: 0.5, balls: 0, heal: false),
    'exp': (label: '+50% de XP por Pokémon derrotado', team: null, levels: 0, mult: 'exp', by: 0.5, balls: 0, heal: false),
    'sale': (label: 'Loja 20% mais barata', team: null, levels: 0, mult: 'shop', by: -0.2, balls: 0, heal: false),
    'balls': (label: '+5 Poké Balls', team: null, levels: 0, mult: null, by: 0, balls: 5, heal: false),
    'heal': (label: 'Cura o time todo e +1 Max Potion', team: null, levels: 0, mult: null, by: 0, balls: 0, heal: true),
  };

  /// Relíquias (itens raros de chefe): às vezes uma delas aparece no lugar de
  /// uma carta. Mudam a regra da corrida: um bônus forte com um preço. Igual ao site.
  static const relics = <String, ({String icon, String label, Map<String, double>? team, List<(String, double)> mults, int winHeal, int catchBonus})>{
    'relic-ember': (icon: '🔥', label: 'Brasa Antiga: +15% de Ataque e Ataque Especial, mas −10% de Defesa e Defesa Especial', team: {'atk': 0.15, 'spa': 0.15, 'def': -0.1, 'spd': -0.1}, mults: [], winHeal: 0, catchBonus: 0),
    'relic-shell': (icon: '🐚', label: 'Casco Antigo: +15% de Defesa e Defesa Especial, mas −10% de Velocidade', team: {'def': 0.15, 'spd': 0.15, 'spe': -0.1}, mults: [], winHeal: 0, catchBonus: 0),
    'relic-wing': (icon: '🪶', label: 'Pena Antiga: +15% de Velocidade, mas −8% de HP', team: {'spe': 0.15, 'hp': -0.08}, mults: [], winHeal: 0, catchBonus: 0),
    'relic-coin': (icon: '🪙', label: 'Moeda Antiga: o dobro de dinheiro, mas a loja fica 25% mais cara', team: null, mults: [('money', 1), ('shop', 0.25)], winHeal: 0, catchBonus: 0),
    'relic-scroll': (icon: '📜', label: 'Pergaminho Antigo: +60% de XP, mas −30% de dinheiro', team: null, mults: [('exp', 0.6), ('money', -0.3)], winHeal: 0, catchBonus: 0),
    'relic-spring': (icon: '⛲', label: 'Fonte Antiga: cura 15% do HP depois de cada vitória, mas −8% de Ataque e Ataque Especial', team: {'atk': -0.08, 'spa': -0.08}, mults: [], winHeal: 15, catchBonus: 0),
    'relic-net': (icon: '🕸️', label: 'Rede Antiga: +40% na captura, mas −20% de dinheiro', team: null, mults: [('money', -0.2)], winHeal: 0, catchBonus: 40),
  };

  /// Chance de uma relíquia aparecer entre as cartas depois de um chefe.
  static const relicChance = 0.35;

  /// O texto de uma carta ou relíquia.
  static String cardLabel(String id) => cards[id]?.label ?? relics[id]?.label ?? id;

  /// Força das cartas de atributo no andar: crescem com a profundidade (+1% do valor
  /// por andar depois do 30). Os adversários sobem para sempre, e as cartas também:
  /// quem escolhe bem acompanha sem fim. Igual ao site.
  static double cardPower(int? floor) => _round3(1 + math.max(0, (floor ?? 1) - 30) / 100);

  /// O texto (já traduzido) da carta com os números de atributo do andar.
  static String cardText(String text, String id, int? floor) => cards[id]?.team == null
      ? text
      : text.replaceFirstMapped(RegExp(r'\+(\d+)(\s?)%'), (m) => '+${(int.parse(m[1]!) * cardPower(floor)).round()}${m[2]}%');

  // ------------------------------------------------------------ meta

  static Json empty() => {'best': 0, 'coins': 0, 'owned': <int>[], 'shinies': <int>[], 'upgrades': <String, int>{}, 'run': null};
  static Json of(Map? league) {
    final out = {...empty(), ...?(league?['factory'] is Map ? _copy(Map<String, dynamic>.from(league!['factory'] as Map)) : null)};
    // Corridas antigas: as Poké Balls ficavam fora da Bolsa (run.balls).
    final run = out['run'];
    if (run is Map && run['balls'] != null) {
      final r = Map<String, dynamic>.from(run)..remove('balls');
      final bag = Map<String, dynamic>.from((r['bag'] as Map?) ?? const {});
      bag['poke-ball'] = ((bag['poke-ball'] as num?) ?? 0).toInt() + _int(run['balls']);
      out['run'] = r..['bag'] = bag;
    }
    return out;
  }

  static int pokemonPrice(int bst) => math.max(20, ((_pow15(math.max(0, bst - 250).toDouble()) / 10 / 5).round() * 5));

  static List<int> ownedOf(Json factory) => [for (final x in (factory['owned'] as List?) ?? const []) _int(x)];

  /// Na primeira vez escolhe um inicial grátis; depois só os que tem (os outros se compram).
  static bool freePick(Json factory) => ownedOf(factory).isEmpty;
  /// Lendários e míticos (raridade 1 e 2): não são iniciais nem estão à venda. A exceção: o que você capturou shiny
  /// numa corrida (factory.legends) vira inicial (já shiny). Igual ao site.
  static bool isLegendary(FactoryData data, int id) => const [1, 2].contains(data.species[id]?[2]);
  static bool _earnedLegend(Json factory, int id) => ((factory['legends'] as List?) ?? const []).contains(id);
  static List<int> startersOf(Json factory, FactoryData data) => freePick(factory)
      ? [...data.starters]
      : [for (final id in ownedOf(factory)) if (!isLegendary(data, id) || _earnedLegend(factory, id)) id];
  static List<int> shiniesOf(Json factory) => [for (final x in (factory['shinies'] as List?) ?? const []) _int(x)];

  /// Escolhe o inicial grátis (só na primeira vez).
  static Json claimStarter(Json factory, FactoryData data, int id) {
    if (!freePick(factory) || !data.starters.contains(id)) return factory;
    return {...factory, 'owned': [id]};
  }

  /// A primeira forma da linha evolutiva (Charizard → Charmander, Pikachu → Pichu). Igual ao site.
  static int baseForm(FactoryData data, int id) {
    var out = id;
    for (var guard = 0; guard < 4; guard++) {
      final pre = _preEvolutions(data)[out];
      if (pre == null) break;
      out = pre[0];
    }
    return out;
  }

  /// Só a primeira forma está à venda: a evolução vem jogando.
  static bool forSale(FactoryData data, int id) => data.species[id] != null && baseForm(data, id) == id && !isLegendary(data, id);

  /// Contas antigas (que compraram uma forma evoluída): ficam com a primeira forma dela, sem repetir (o shiny também).
  /// Quem comprou um lendário ou mítico (não são iniciais) recebe as moedas de volta. Devolve a mesma Factory se não
  /// mudou nada. Igual ao site.
  static Json normalizeOwned(Json factory, FactoryData data) {
    // Os nós da trilha que saíram da árvore (eram 8 por melhoria, agora 2): as moedas voltam (o preço de quando foram comprados).
    final ups = Map<String, dynamic>.from((factory['upgrades'] as Map?) ?? const {});
    final gone = [for (final k in ups.keys) if (!upgrades.containsKey(k)) k];
    var back = 0;
    for (final k in gone) {
      final parent = upgrades[minorOf(k)];
      if (((ups[k] as num?) ?? 0) > 0 && parent != null) back += legacyMinorPrice(parent.base, int.tryParse(k.split('~').last) ?? 0);
    }
    if (gone.isNotEmpty) {
      factory = {...factory, 'upgrades': {for (final e in ups.entries) if (upgrades.containsKey(e.key)) e.key: e.value}, 'coins': _int(factory['coins'] ?? 0) + back, 'refunded': back};
    }
    // Quem já jogava antes dos itens da árvore: começa com 1 de cada a cada 10 andares do recorde.
    if (factory['pieces'] is! Map && _int(factory['best'] ?? 0) >= 10) {
      factory = {...factory, 'pieces': {for (final item in pieceItems) item: _int(factory['best']) ~/ 10}};
    }
    // A dupla de treinadores salva com mais de 6 (os dois times inteiros): a batalha não começava. Fica com 3 de cada.
    final encounter = (factory['run'] as Map?)?['encounter'] as Map?;
    final pairFoes = encounter?['pair'] == true ? encounter!['foes'] as List : const [];
    if (pairFoes.length > 2 * pairTeam) {
      final run = Map<String, dynamic>.from(factory['run'] as Map);
      run['encounter'] = {...encounter!, 'foes': [...pairFoes.take(pairTeam), ...pairFoes.skip(pairFoes.length - pairTeam)]};
      factory = {...factory, 'run': run};
    }
    List<int> fix(List<int> list) {
      final out = <int>[];
      for (final id in list) {
        final b = baseForm(data, id);
        // Os lendários e míticos comprados saem (não são iniciais): as moedas voltam inteiras. Fica o capturado shiny.
        if (!out.contains(b) && (!isLegendary(data, b) || _earnedLegend(factory, b))) out.add(b);
      }
      return out;
    }

    final owned = fix(ownedOf(factory)), shinies = fix(shiniesOf(factory));
    bool same(List<int> a, List<int> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
    if (same(owned, ownedOf(factory)) && same(shinies, shiniesOf(factory))) return factory;
    // Devolve as moedas: a diferença para a primeira forma (ou tudo, se a primeira forma já era dele).
    int price(int id) => pokemonPrice(_int(data.species[id]?[1] ?? 0));
    var refund = 0;
    final kept = <int>[];
    final before = ownedOf(factory);
    for (final id in before) {
      final base = baseForm(data, id);
      if (isLegendary(data, base) && !_earnedLegend(factory, base)) {
        refund += price(id);
        continue;
      }
      if (id == base) {
        kept.add(id);
        continue;
      }
      refund += kept.contains(base) || before.contains(base) ? price(id) : price(id) - price(base);
      kept.add(base);
    }
    final r = math.max(0, refund);
    return {...factory, 'owned': owned, 'shinies': shinies, 'coins': _int(factory['coins'] ?? 0) + r, 'refunded': r + back};
  }

  /// Melhorias permanentes (compradas com moedas antes da corrida): nome, quanto por nível, máximo e preço base. Igual ao site.
  /// offset: o que se soma ao valor mostrado (shiny: 1 + nível = quantas vezes mais comum).
  static const _baseUpgrades = <String, ({String label, int per, int max, int base, int offset})>{
    'level': (label: 'Treino: o inicial começa {0} nível acima', per: 1, max: 5, base: 150, offset: 0),
    'ivs': (label: 'Genética: IVs mínimos do inicial +{0}', per: 3, max: 5, base: 120, offset: 0),
    'balls': (label: 'Começa com +{0} Poké Ball', per: 1, max: 5, base: 60, offset: 0),
    'potions': (label: 'Começa com +{0} Potion', per: 1, max: 5, base: 60, offset: 0),
    'revive': (label: 'Começa com +{0} Revive', per: 1, max: 3, base: 200, offset: 0),
    'money': (label: 'Começa com +{0} de dinheiro', per: 100, max: 5, base: 100, offset: 0),
    'shop': (label: 'Loja {0}% mais barata', per: 4, max: 5, base: 250, offset: 0),
    'exp': (label: '+{0}% de XP', per: 5, max: 5, base: 250, offset: 0),
    // As que mudam o jeito de jogar.
    'expShare': (label: 'Começa com o Exp. Share', per: 1, max: 1, base: 1200, offset: 0),
    'reroll': (label: '{0}× por corrida: sortear o caminho de novo', per: 1, max: 2, base: 700, offset: 0),
    'cards': (label: 'Uma carta a mais para escolher depois de cada chefe', per: 1, max: 1, base: 2000, offset: 0),
    'shiny': (label: 'Shiny {0}× mais comum', per: 2, max: 5, base: 900, offset: 1),
    'greatBalls': (label: 'Começa com +{0} Great Ball', per: 1, max: 3, base: 250, offset: 0),
    'rope': (label: 'Começa com +{0} Escape Rope', per: 1, max: 2, base: 500, offset: 0),
    'coins': (label: '+{0}% de moedas no fim da corrida', per: 10, max: 5, base: 400, offset: 0),
    'map': (label: 'Começa com o Mapa da Cidade', per: 1, max: 1, base: 900, offset: 0),
    'dmax': (label: 'Começa com a Dynamax Band', per: 1, max: 1, base: 2500, offset: 0),
    'tera': (label: 'Começa com a Tera Orb', per: 1, max: 1, base: 3000, offset: 0),
    // A árvore grande: itens na Bolsa, itens guardados, bônus no time, XP e dinheiro, fichas (upgradeFx diz o efeito).
    'superPotions': (label: 'Começa com +{0} Super Potion', per: 1, max: 3, base: 150, offset: 0),
    'hyperPotions': (label: 'Começa com +{0} Hyper Potion', per: 1, max: 3, base: 300, offset: 0),
    'maxPotions': (label: 'Começa com +{0} Max Potion', per: 1, max: 2, base: 600, offset: 0),
    'sitrus': (label: 'Começa com uma Sitrus Berry guardada', per: 1, max: 1, base: 800, offset: 0),
    'lum': (label: 'Começa com uma Lum Berry guardada', per: 1, max: 1, base: 900, offset: 0),
    'leftovers': (label: 'Começa com Leftovers guardado', per: 1, max: 1, base: 1200, offset: 0),
    'sash': (label: 'Começa com uma Focus Sash guardada', per: 1, max: 1, base: 1500, offset: 0),
    'ultraBalls': (label: 'Começa com +{0} Ultra Ball', per: 1, max: 3, base: 400, offset: 0),
    'masterBall': (label: 'Começa com +{0} Master Ball', per: 1, max: 1, base: 6000, offset: 0),
    // Captura mais fácil (toda Poké Ball): a taxa de captura sobe.
    'quickBalls': (label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 300, offset: 0),
    'netBalls': (label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250, offset: 0),
    'timerBalls': (label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250, offset: 0),
    'duskBalls': (label: 'Captura {0}% mais fácil', per: 8, max: 3, base: 250, offset: 0),
    'expPlus': (label: 'Mais +{0}% de XP', per: 3, max: 5, base: 500, offset: 0),
    'luckyEgg': (label: 'Começa com o Lucky Egg guardado', per: 1, max: 1, base: 1500, offset: 0),
    'hpBoost': (label: 'Vigor: +{0}% de HP no time', per: 1, max: 10, base: 200, offset: 0),
    'speBoost': (label: 'Agilidade: +{0}% de Velocidade no time', per: 1, max: 10, base: 250, offset: 0),
    'tutor': (label: 'Começa com +{0} ficha de Move Tutor', per: 1, max: 3, base: 400, offset: 0),
    'reminder': (label: 'Começa com +{0} ficha de Move Reminder', per: 1, max: 3, base: 250, offset: 0),
    'atk': (label: 'Força: +{0}% de Ataque no time', per: 1, max: 10, base: 200, offset: 0),
    'spa': (label: 'Foco: +{0}% de Ataque Especial no time', per: 1, max: 10, base: 200, offset: 0),
    'def': (label: 'Couraça: +{0}% de Defesa no time', per: 1, max: 10, base: 200, offset: 0),
    'spd': (label: 'Escudo: +{0}% de Defesa Especial no time', per: 1, max: 10, base: 200, offset: 0),
    'allStats': (label: 'Mestre: +{0}% em todos os atributos do time', per: 1, max: 5, base: 1500, offset: 0),
    'band': (label: 'Começa com uma Choice Band guardada', per: 1, max: 1, base: 1200, offset: 0),
    'scarf': (label: 'Começa com uma Choice Scarf guardada', per: 1, max: 1, base: 1500, offset: 0),
    'specs': (label: 'Começa com Choice Specs guardado', per: 1, max: 1, base: 1200, offset: 0),
    'lifeOrb': (label: 'Começa com uma Life Orb guardada', per: 1, max: 1, base: 1500, offset: 0),
    'vest': (label: 'Começa com um Assault Vest guardado', per: 1, max: 1, base: 1300, offset: 0),
    'helmet': (label: 'Começa com um Rocky Helmet guardado', per: 1, max: 1, base: 1000, offset: 0),
    'quickClaw': (label: 'Começa com uma Quick Claw guardada', per: 1, max: 1, base: 900, offset: 0),
    'balloon': (label: 'Começa com um Air Balloon guardado', per: 1, max: 1, base: 900, offset: 0),
    'brightPowder': (label: 'Começa com um Bright Powder guardado', per: 1, max: 1, base: 1000, offset: 0),
    'boots': (label: 'Começa com Heavy-Duty Boots guardadas', per: 1, max: 1, base: 900, offset: 0),
    'kingsRock': (label: 'Começa com uma King\'s Rock guardada', per: 1, max: 1, base: 1000, offset: 0),
    'loot': (label: 'Treinadores pagam +{0}% de dinheiro', per: 5, max: 5, base: 300, offset: 0),
    'expertBelt': (label: 'Começa com uma Expert Belt guardada', per: 1, max: 1, base: 1200, offset: 0),
    'bonusCoins': (label: 'Mais +{0}% de moedas no fim da corrida', per: 10, max: 5, base: 900, offset: 0),
    'policy': (label: 'Começa com uma Weakness Policy guardada', per: 1, max: 1, base: 1500, offset: 0),
    'muscleBand': (label: 'Começa com uma Muscle Band guardada', per: 1, max: 1, base: 1000, offset: 0),
    'wiseGlasses': (label: 'Começa com Wise Glasses guardado', per: 1, max: 1, base: 1000, offset: 0),
    'shellBell': (label: 'Começa com um Shell Bell guardado', per: 1, max: 1, base: 1100, offset: 0),
    'scopeLens': (label: 'Começa com uma Scope Lens guardada', per: 1, max: 1, base: 1600, offset: 0),
    'eviolite': (label: 'Começa com um Eviolite guardado', per: 1, max: 1, base: 1600, offset: 0),
    'victoryHeal': (label: 'Depois de cada vitória, o time recupera {0}% do HP', per: 4, max: 3, base: 900, offset: 0),
  };

  /// O efeito das melhorias da árvore grande, aplicado no começo da corrida: ('bag', item), ('stash', item), ('token',
  /// ficha), ('boost', atributo), ('boostAll', _), ('mult', 'exp' | 'money') e ('coins', _). Igual ao site.
  static const _baseFx = <String, (String, String)>{
    'superPotions': ('bag', 'super-potion'),
    'hyperPotions': ('bag', 'hyper-potion'),
    'maxPotions': ('bag', 'max-potion'),
    'sitrus': ('stash', 'sitrus-berry'),
    'lum': ('stash', 'lum-berry'),
    'leftovers': ('stash', 'leftovers'),
    'sash': ('stash', 'focus-sash'),
    'ultraBalls': ('bag', 'ultra-ball'),
    'masterBall': ('bag', 'master-ball'),
    'quickBalls': ('catch', 'rate'),
    'netBalls': ('catch', 'rate'),
    'timerBalls': ('catch', 'rate'),
    'duskBalls': ('catch', 'rate'),
    'expPlus': ('mult', 'exp'),
    'luckyEgg': ('stash', 'lucky-egg'),
    'hpBoost': ('boost', 'hp'),
    'speBoost': ('boost', 'spe'),
    'tutor': ('token', 'move-tutor'),
    'reminder': ('token', 'move-reminder'),
    'atk': ('boost', 'atk'),
    'spa': ('boost', 'spa'),
    'def': ('boost', 'def'),
    'spd': ('boost', 'spd'),
    'allStats': ('boostAll', 'all'),
    'band': ('stash', 'choice-band'),
    'scarf': ('stash', 'choice-scarf'),
    'specs': ('stash', 'choice-specs'),
    'lifeOrb': ('stash', 'life-orb'),
    'vest': ('stash', 'assault-vest'),
    'helmet': ('stash', 'rocky-helmet'),
    'quickClaw': ('stash', 'quick-claw'),
    'balloon': ('stash', 'air-balloon'),
    'brightPowder': ('stash', 'bright-powder'),
    'boots': ('stash', 'heavy-duty-boots'),
    'kingsRock': ('stash', 'kings-rock'),
    'loot': ('mult', 'money'),
    'expertBelt': ('stash', 'expert-belt'),
    'bonusCoins': ('coins', 'all'),
    'policy': ('stash', 'weakness-policy'),
    'muscleBand': ('stash', 'muscle-band'),
    'wiseGlasses': ('stash', 'wise-glasses'),
    'shellBell': ('stash', 'shell-bell'),
    'scopeLens': ('stash', 'scope-lens'),
    'eviolite': ('stash', 'eviolite'),
    'victoryHeal': ('heal', 'hp'),
  };

  /// A árvore de melhorias: cada ramo começa numa raiz e o resto pede a anterior num nível (needs), um andar recorde
  /// (best) e quantos Pokémon você já tem para começar (owned). Cada nível a mais pede 3 andares a mais de recorde. Igual ao site.
  static const _baseTree = <String, ({(String, int)? needs, int best, int owned})>{
    'ivs': (needs: ('level', 2), best: 8, owned: 0),
    'revive': (needs: ('potions', 2), best: 6, owned: 0),
    'shop': (needs: ('money', 2), best: 6, owned: 0),
    'exp': (needs: ('ivs', 2), best: 12, owned: 0),
    'expShare': (needs: ('exp', 3), best: 20, owned: 3),
    'reroll': (needs: ('map', 1), best: 15, owned: 0),
    'cards': (needs: ('reroll', 1), best: 25, owned: 8),
    'shiny': (needs: ('greatBalls', 2), best: 15, owned: 5),
    'greatBalls': (needs: ('balls', 2), best: 10, owned: 0),
    'rope': (needs: ('revive', 1), best: 12, owned: 0),
    'coins': (needs: ('shop', 2), best: 12, owned: 0),
    'map': (needs: null, best: 10, owned: 0),
    'dmax': (needs: null, best: 20, owned: 4),
    'tera': (needs: ('dmax', 1), best: 30, owned: 6),
    'superPotions': (needs: ('potions', 2), best: 6, owned: 0),
    'hyperPotions': (needs: ('superPotions', 2), best: 14, owned: 0),
    'maxPotions': (needs: ('hyperPotions', 2), best: 24, owned: 0),
    'sitrus': (needs: ('superPotions', 1), best: 10, owned: 0),
    'lum': (needs: ('sitrus', 1), best: 16, owned: 0),
    'leftovers': (needs: ('revive', 2), best: 15, owned: 0),
    'sash': (needs: ('rope', 1), best: 22, owned: 0),
    'ultraBalls': (needs: ('greatBalls', 2), best: 18, owned: 0),
    'masterBall': (needs: ('ultraBalls', 3), best: 40, owned: 10),
    'quickBalls': (needs: ('balls', 3), best: 12, owned: 0),
    'netBalls': (needs: ('quickBalls', 1), best: 14, owned: 0),
    'timerBalls': (needs: ('netBalls', 1), best: 18, owned: 0),
    'duskBalls': (needs: ('quickBalls', 1), best: 14, owned: 0),
    'expPlus': (needs: ('exp', 5), best: 25, owned: 0),
    'luckyEgg': (needs: ('expShare', 1), best: 30, owned: 0),
    'hpBoost': (needs: ('ivs', 2), best: 10, owned: 0),
    'speBoost': (needs: ('hpBoost', 3), best: 15, owned: 0),
    'tutor': (needs: ('level', 2), best: 10, owned: 0),
    'reminder': (needs: ('tutor', 1), best: 12, owned: 0),
    'atk': (needs: null, best: 5, owned: 0),
    'spa': (needs: ('atk', 2), best: 8, owned: 0),
    'def': (needs: ('atk', 2), best: 8, owned: 0),
    'spd': (needs: ('def', 2), best: 12, owned: 0),
    'allStats': (needs: ('spd', 5), best: 30, owned: 6),
    'band': (needs: ('atk', 5), best: 20, owned: 0),
    'scarf': (needs: ('band', 1), best: 30, owned: 0),
    'specs': (needs: ('spa', 5), best: 20, owned: 0),
    'lifeOrb': (needs: ('spa', 3), best: 25, owned: 0),
    'vest': (needs: ('spd', 3), best: 25, owned: 0),
    'helmet': (needs: ('def', 3), best: 18, owned: 0),
    'quickClaw': (needs: ('map', 1), best: 12, owned: 0),
    'balloon': (needs: ('quickClaw', 1), best: 18, owned: 0),
    'brightPowder': (needs: ('balloon', 1), best: 24, owned: 0),
    'boots': (needs: ('map', 1), best: 14, owned: 0),
    'kingsRock': (needs: ('boots', 1), best: 20, owned: 0),
    'loot': (needs: ('money', 2), best: 8, owned: 0),
    'expertBelt': (needs: ('loot', 3), best: 20, owned: 0),
    'bonusCoins': (needs: ('coins', 5), best: 35, owned: 0),
    'policy': (needs: ('dmax', 1), best: 25, owned: 0),
    'muscleBand': (needs: ('dmax', 1), best: 22, owned: 0),
    'wiseGlasses': (needs: ('muscleBand', 1), best: 24, owned: 0),
    'shellBell': (needs: ('wiseGlasses', 1), best: 28, owned: 0),
    'scopeLens': (needs: ('tera', 1), best: 32, owned: 0),
    'eviolite': (needs: ('tera', 1), best: 34, owned: 0),
    'victoryHeal': (needs: ('revive', 1), best: 10, owned: 0),
  };

  /// Os ramos da árvore, na ordem (da raiz para a ponta).
  static const _baseBranches = [
    ('🧪', 'Sobrevivência', ['potions', 'revive', 'rope', 'sash', 'leftovers', 'victoryHeal', 'superPotions', 'hyperPotions', 'maxPotions', 'sitrus', 'lum']),
    ('🎯', 'Captura', ['balls', 'greatBalls', 'shiny', 'ultraBalls', 'masterBall', 'quickBalls', 'netBalls', 'timerBalls', 'duskBalls']),
    ('🎓', 'Treino', ['level', 'ivs', 'exp', 'expShare', 'luckyEgg', 'expPlus', 'hpBoost', 'speBoost', 'tutor', 'reminder']),
    ('⚔️', 'Combate', ['atk', 'spa', 'specs', 'lifeOrb', 'def', 'spd', 'allStats', 'vest', 'helmet', 'band', 'scarf']),
    ('🧭', 'Exploração', ['map', 'reroll', 'cards', 'quickClaw', 'balloon', 'brightPowder', 'boots', 'kingsRock']),
    ('💰', 'Comércio', ['money', 'shop', 'coins', 'bonusCoins', 'loot', 'expertBelt']),
    ('⚡', 'Poder', ['dmax', 'tera', 'scopeLens', 'eviolite', 'policy', 'muscleBand', 'wiseGlasses', 'shellBell']),
  ];

  /// Os nós da trilha de cada melhoria (como nas árvores de habilidade dos jogos): de cada melhoria saem [minorLength] nós
  /// do tema do ramo ("atk~1"...), cada um com um nível só e um efeito que se sente na corrida: atributos, itens na Bolsa,
  /// XP e dinheiro, nível e IVs do inicial, dinheiro no começo, desconto na loja, cura depois de cada vitória, fichas de
  /// golpe, Sitrus Berry e sortear o caminho. O texto, o nome e o símbolo são os da melhoria grande do mesmo efeito
  /// ([minorBase]). Eram 8 nós por melhoria; agora é 1, mais forte: cada ramo dá o mesmo total de cada efeito
  /// (veja [_legacyLength]), com bem menos para comprar. Igual ao site.
  static const minorLength = 1;

  /// O segundo nó da trilha é o nó-chave (só no desenho).
  static const keystoneEvery = 2;

  /// A trilha antiga (8 nós, o 4º e o 8º valendo o dobro): o total de cada efeito no ramo continua o mesmo, e quem tinha
  /// nós que saíram recebe as moedas de volta pelo preço de então.
  static const _legacyLength = 8, _legacyKeystone = 4;

  /// A árvore fica forte mais para o fim, em curva: a força de um nó pela profundidade (o recorde que ele pede) sobe
  /// pouco no começo e cada vez mais depois (8% no começo, 31% no recorde 20, 60% no 30 e 100% no 40). O preço também
  /// sobe em curva com a profundidade (1,1× no começo, 9× no recorde 40). Igual ao site.
  static double depthPower(int best) => math.min(1.0, 0.08 + 0.92 * math.pow(best / 40, 2)).toDouble();
  static double depthPrice(int best) => 1 + math.pow(best / 10, 1.5).toDouble();
  static int legacyMinorPrice(int parentBase, int k) => ((parentBase * 0.4 + 120 * k) / 10).round() * 10 * (k % _legacyKeystone == 0 ? 2 : 1);

  /// O máximo de níveis a mais no inicial pelos nós da trilha.
  static const maxStartLevel = 15;
  static const minorFx = <String, List<(String, String)>>{
    'Sobrevivência': [('heal', 'hp'), ('boost', 'hp'), ('bag', 'potion'), ('boost', 'def'), ('bag', 'revive'), ('boost', 'spd'), ('bag', 'super-potion'), ('stash', 'sitrus-berry')],
    'Captura': [('bag', 'poke-ball'), ('catch', 'rate'), ('bag', 'great-ball'), ('catch', 'rate'), ('bag', 'ultra-ball'), ('catch', 'rate'), ('shiny', 'rate')],
    'Treino': [('level', 'start'), ('mult', 'exp'), ('ivs', 'start'), ('boost', 'spe'), ('token', 'move-tutor'), ('token', 'move-reminder')],
    'Combate': [('boost', 'atk'), ('boost', 'spa'), ('boost', 'spe'), ('boostAll', 'all'), ('boost', 'def'), ('boost', 'spd')],
    'Exploração': [('mult', 'money'), ('heal', 'hp'), ('mult', 'exp'), ('boost', 'spe'), ('reroll', 'route')],
    'Comércio': [('money', 'start'), ('mult', 'money'), ('discount', 'shop'), ('coins', 'all')],
    'Poder': [('boostAll', 'all'), ('boost', 'atk'), ('boost', 'spa'), ('stash', 'life-orb')],
  };

  /// Quanto cada nó dá (o nó-chave, o dobro).
  static const minorPer = {
    'boost': 2, 'boostAll': 1, 'mult': 5, 'coins': 5, 'level': 1, 'ivs': 2, 'money': 150, 'discount': 2, 'heal': 2, 'token': 1, 'stash': 1, 'reroll': 1, 'catch': 5, 'shiny': 1,
    'bag:poke-ball': 3, 'bag:great-ball': 2, 'bag:ultra-ball': 1,
    'bag:potion': 2, 'bag:super-potion': 1, 'bag:revive': 1, 'bag:escape-rope': 1,
  };

  /// A melhoria grande que dá o texto, o nome e o símbolo de cada efeito pequeno.
  static const minorBase = {
    'boost:hp': 'hpBoost', 'boost:atk': 'atk', 'boost:def': 'def', 'boost:spa': 'spa', 'boost:spd': 'spd', 'boost:spe': 'speBoost',
    'boostAll:all': 'allStats', 'mult:exp': 'expPlus', 'mult:money': 'loot', 'coins:all': 'bonusCoins',
    'bag:potion': 'potions', 'bag:revive': 'revive', 'bag:poke-ball': 'balls', 'bag:great-ball': 'greatBalls', 'bag:ultra-ball': 'ultraBalls',
    'bag:quick-ball': 'quickBalls', 'bag:escape-rope': 'rope', 'bag:super-potion': 'superPotions', 'catch:rate': 'quickBalls',
    'token:move-tutor': 'tutor', 'token:move-reminder': 'reminder', 'stash:sitrus-berry': 'sitrus', 'stash:life-orb': 'lifeOrb', 'reroll:route': 'reroll',
    'level:start': 'level', 'ivs:start': 'ivs', 'money:start': 'money', 'discount:shop': 'shop', 'heal:hp': 'victoryHeal',
    'shiny:rate': 'shiny',
  };

  /// O texto próprio de um efeito pequeno (quando o da melhoria grande não serve).
  static const minorLabel = {'shiny:rate': '+{0}× de chance de shiny'};

  /// O máximo de shiny mais comum (20×: 1 em ~205).
  static const maxShinyRate = 20;

  /// Efeitos que entraram na trilha depois dos 8 nós (não tiram nada dos antigos): quanto cada nó dá.
  static const newMinorFx = {'shiny:rate': 2};

  /// A melhoria grande de um nó pequeno ("atk~3" → "atk"), ou ele mesmo.
  static String minorOf(String id) => id.split('~').first;
  static bool isMinor(String id) => id.contains('~');

  /// O nó-chave: o último da trilha (o dobro do efeito).
  static bool isKeystone(String id) => isMinor(id) && (int.tryParse(id.split('~').last) ?? 1) % keystoneEvery == 0;

  /// A soma das melhorias de um efeito (nível do inicial, desconto, cura...).
  static int fxTotal(Json factory, String kind) {
    var n = 0;
    for (final e in upgradeFx.entries) {
      if (e.value.$1 == kind) n += upgradeValue(factory, e.key);
    }
    return n;
  }

  /// O máximo de cura depois de cada vitória e de desconto na loja.
  static const maxWinHeal = 50, maxDiscount = 50;

  /// O máximo de captura mais fácil (% a mais na taxa).
  static const maxCatch = 150;

  static final _tree = _buildTree();
  static final upgrades = _tree.upgrades;
  static final upgradeFx = _tree.fx;
  static final upgradeTree = _tree.tree;
  static final upgradeBranches = _tree.branches;

  static ({
    Map<String, ({String label, int per, int max, int base, int offset})> upgrades,
    Map<String, (String, String)> fx,
    Map<String, ({(String, int)? needs, int best, int owned})> tree,
    List<(String, String, List<String>)> branches,
  }) _buildTree() {
    final ups = {..._baseUpgrades}, fx = {..._baseFx}, tree = {..._baseTree};
    final branches = <(String, String, List<String>)>[];
    for (final (icon, branch, ids) in _baseBranches) {
      final kinds = minorFx[branch]!;
      String key((String, String) fx) => '${fx.$1}:${fx.$2}';
      // Quanto cada efeito dava no ramo inteiro (8 nós por melhoria, sem os efeitos novos) e em quantos nós ele fica agora.
      final old = [for (final fx in kinds) if (!newMinorFx.containsKey(key(fx))) fx];
      final legacy = <String, int>{}, now = <String, int>{};
      for (var i = 0; i < ids.length; i++) {
        for (var k = 1; k <= _legacyLength; k++) {
          final f = key(old[(i + k - 1) % old.length]);
          legacy[f] = (legacy[f] ?? 0) + (k % _legacyKeystone == 0 ? 2 : 1);
        }
        for (var k = 1; k <= minorLength; k++) {
          final f = key(kinds[(i + k - 1) % kinds.length]);
          now[f] = (now[f] ?? 0) + 1;
        }
      }
      final list = <String>[];
      for (var i = 0; i < ids.length; i++) {
        final parent = ids[i];
        list.add(parent);
        for (var k = 1; k <= minorLength; k++) {
          final id = '$parent~$k';
          final (kind, arg) = kinds[(i + k - 1) % kinds.length];
          final per = minorPer['$kind:$arg'] ?? minorPer[kind]!;
          final fxKey = '$kind:$arg';
          final best = (_baseTree[parent]?.best ?? 0) + 2 * k;
          ups[id] = (
            label: minorLabel['$kind:$arg'] ?? _baseUpgrades[minorBase['$kind:$arg']]!.label,
            // Forte no fim, não no começo: de 15% (os primeiros) a 100% (os do fundo da árvore), e mais caro quanto mais fundo.
            per: newMinorFx[fxKey] ?? math.max(per, (per * legacy[fxKey]! / now[fxKey]! * depthPower(best)).round()),
            max: 1,
            base: ((_baseUpgrades[parent]!.base * 0.4 + 120 * k) * depthPrice(best) / 10).round() * 10,
            offset: 0,
          );
          fx[id] = (kind, arg);
          tree[id] = (needs: (k == 1 ? parent : '$parent~${k - 1}', 1), best: best, owned: 0);
          list.add(id);
        }
      }
      branches.add((icon, branch, list));
    }
    return (upgrades: ups, fx: fx, tree: tree, branches: branches);
  }

  static const upgradeLevelBest = 3;

  /// O que falta para comprar o próximo nível: [{kind: up, id, level} | {kind: best, floor} | {kind: owned, count}] (vazio: pode).
  /// Os itens que caem de chefes específicos e destravam partes da árvore (o nó da trilha e os níveis altos das
  /// melhorias grandes): Key Stone (chefe com Mega) para Combate e Poder; Sparkling Stone (Z-Move) para Treino e
  /// Sobrevivência; Comet Shard (Dynamax, Gigantamax ou Tera) para Exploração e Comércio; Relic Crown (lendário ou
  /// mítico) para Captura. Igual ao site.
  static const pieceItems = ['key-stone', 'sparkling-stone', 'comet-shard', 'relic-crown'];
  static const pieceOfBranch = {
    'Combate': 'key-stone', 'Poder': 'key-stone', 'Treino': 'sparkling-stone', 'Sobrevivência': 'sparkling-stone',
    'Exploração': 'comet-shard', 'Comércio': 'comet-shard', 'Captura': 'relic-crown',
  };

  /// O item que a melhoria (ou o nó da trilha dela) pede: o do ramo dela.
  static String pieceOf(String id) {
    final parent = minorOf(id);
    for (final (_, branch, ids) in _baseBranches) {
      if (ids.contains(parent)) return pieceOfBranch[branch]!;
    }
    return pieceItems.first;
  }

  /// Quantos o próximo nível pede: o nó da trilha, 1; a melhoria grande, do 3º nível em diante, 1 a mais por nível
  /// (3º: 1, 4º: 2...). Igual ao site.
  static int upgradePieces(Json factory, String id) {
    if (isMinor(id)) return 1;
    return math.max(0, upgradeLevel(factory, id) + 1 - 2);
  }

  /// Quantos de cada item a conta (ou a corrida) tem.
  static Map<String, int> piecesOf(Map? owner) {
    final p = owner?['pieces'];
    return {for (final item in pieceItems) item: p is Map ? _int(p[item] ?? 0) : 0};
  }

  static Map<String, int> _addPieces(Map<String, int> a, Map<String, int> b) => {for (final item in pieceItems) item: (a[item] ?? 0) + (b[item] ?? 0)};

  /// A troca dos itens da árvore: 3 de um por 1 de outro (null se não tem 3). Igual ao site.
  static const pieceTrade = 3;
  static Json? tradePieces(Json factory, String from, String to) {
    final have = piecesOf(factory);
    if (from == to || !pieceItems.contains(from) || !pieceItems.contains(to) || have[from]! < pieceTrade) return null;
    return {...factory, 'pieces': {...have, from: have[from]! - pieceTrade, to: have[to]! + 1}};
  }

  /// O que um andar vencido deixa: cada adversário com Mega, Z-Move, Dynamax/Gigantamax/Tera, ou lendário/mítico, um
  /// item do tipo dele. Igual ao site.
  static Map<String, int> piecesFor(FactoryData data, Map run) {
    final out = <String, int>{};
    for (final f in (((run['encounter'] as Map?)?['foes'] as List?) ?? const []).cast<Map>()) {
      final gimmick = '${f['gimmick'] ?? ''}';
      final rarity = _int(data.speciesOf(_int(f['id']))?.elementAtOrNull(2) ?? 0);
      final item = gimmick == 'mega'
          ? 'key-stone'
          : gimmick == 'z'
              ? 'sparkling-stone'
              : gimmick == 'dmax' || gimmick == 'tera'
                  ? 'comet-shard'
                  : f['title'] == 'legend' || rarity == 1 || rarity == 2
                      ? 'relic-crown'
                      : null;
      if (item != null) out[item] = (out[item] ?? 0) + 1;
    }
    return out;
  }

  static List<Json> upgradeNeeds(Json factory, String id) {
    final node = upgradeTree[id];
    final out = <Json>[];
    final needs = node?.needs;
    if (needs != null && upgradeLevel(factory, needs.$1) < needs.$2) out.add({'kind': 'up', 'id': needs.$1, 'level': needs.$2});
    final best = (node?.best ?? 0) + upgradeLevelBest * upgradeLevel(factory, id);
    if (_int(factory['best'] ?? 0) < best) out.add({'kind': 'best', 'floor': best});
    final owned = node?.owned ?? 0;
    if (owned > 0 && ((factory['owned'] as List?)?.length ?? 0) < owned) out.add({'kind': 'owned', 'count': owned});
    final pieces = upgradePieces(factory, id);
    if (pieces > piecesOf(factory)[pieceOf(id)]!) out.add({'kind': 'pieces', 'item': pieceOf(id), 'count': pieces});
    return out;
  }
  static int upgradeLevel(Json factory, String id) => (((factory['upgrades'] as Map?)?[id] as num?) ?? 0).toInt();
  static int upgradeValue(Json factory, String id) => upgradeLevel(factory, id) * upgrades[id]!.per;

  /// Preço do próximo nível (null no máximo).
  static int? upgradePrice(Json factory, String id) {
    final up = upgrades[id];
    final level = upgradeLevel(factory, id);
    if (up == null || level >= up.max) return null;
    // As melhorias grandes: mais caras quanto mais fundo na árvore (os nós da trilha já têm a profundidade no preço).
    return (up.base * math.pow(level + 1, 1.6) * (isMinor(id) ? 1 : 1 + (upgradeTree[id]?.best ?? 0) / 20) / 5).round() * 5;
  }

  /// Compra o próximo nível da melhoria (null se não dá).
  static Json? buyUpgrade(Json factory, String id) {
    final price = upgradePrice(factory, id);
    if (price == null || _int(factory['coins']) < price || upgradeNeeds(factory, id).isNotEmpty) return null;
    return {
      ...factory, 'coins': _int(factory['coins']) - price,
      if (upgradePieces(factory, id) > 0) 'pieces': {...piecesOf(factory), pieceOf(id): piecesOf(factory)[pieceOf(id)]! - upgradePieces(factory, id)},
      'upgrades': {...Map<String, dynamic>.from((factory['upgrades'] as Map?) ?? const {}), id: upgradeLevel(factory, id) + 1},
    };
  }

  /// Compra um Pokémon com as moedas (null se não dá). O shiny não se compra: só capturando na corrida (unlockShiny).
  /// Igual ao site.
  static Json? buyPokemon(Json factory, FactoryData data, int id) {
    final info = data.species[id];
    final owned = ownedOf(factory);
    if (info == null || !forSale(data, id) || owned.contains(id) || freePick(factory)) return null;
    final price = pokemonPrice(_int(info[1]));
    if ((factory['coins'] as num) < price) return null;
    return {...factory, 'coins': _int(factory['coins']) - price, 'owned': [...owned, id]};
  }

  /// Capturou um shiny na corrida: ele vira inicial, shiny (a primeira forma da linha; dá para começar com ele normal
  /// ou shiny). O único jeito de ter um shiny. Lendário ou mítico também (fica em factory.legends). Igual ao site.
  static Json unlockShiny(Json factory, FactoryData data, Map? mon) {
    if (mon == null || mon['shiny'] != true) return factory;
    final base = baseForm(data, _int(mon['id']));
    final shinies = shiniesOf(factory), owned = ownedOf(factory);
    final legend = isLegendary(data, base);
    if (shinies.contains(base) && owned.contains(base) && (!legend || _earnedLegend(factory, base))) return factory;
    return {
      ...factory,
      'owned': owned.contains(base) ? owned : [...owned, base],
      'shinies': shinies.contains(base) ? shinies : [...shinies, base],
      if (legend && !_earnedLegend(factory, base)) 'legends': [...((factory['legends'] as List?) ?? const []), base],
    };
  }

  /// Moedas que a corrida rende: 8 por andar vencido, 2 por Pokémon derrotado e 40 por chefe. Igual ao site.
  static int runCoins(Json run) => (_int(run['floor']) - 1) * 8 + _int(run['defeated']) * 2 + ((run['bosses'] as num?) ?? 0).toInt() * 40;

  /// O treinador forte do fim da rota: sem mecânica (Mega, Z, Tera, Dynamax) e só 1 nível acima antes deste andar. Igual ao site.
  static const dbossGimmickFloor = 30;

  /// Quantos Pokémon ele traz: 2 até o andar 20, 3 até o 40, 4 até o 60 e depois o time todo. Igual ao site.
  static int dbossTeam(int floor) => floor < 20 ? 2 : floor < 40 ? 3 : floor < 60 ? 4 : 6;

  // ------------------------------------------------------------ Pokémon da corrida

  static Json newMon(int id, int level, double Function() rand, [int minIv = 0, bool shiny = false]) => {
        'id': id, 'level': level, 'exp': expAt(level), if (shiny) 'shiny': true,
        'ivs': {for (final s in stats) s: minIv + (rand() * (32 - minIv)).floor()},
        'evs': _zero(),
        'nature': _pick(natures, rand),
        'item': null, 'extras': <String>[], 'hp': 1,
      };

  /// Habilidades fora da batalha (como nos jogos), de quem as tem no time: Pickup acha itens depois das batalhas;
  /// Intimidate (em quem vai na frente) às vezes espanta os selvagens; Synchronize (em quem vai na frente) passa a Nature
  /// para o capturado. Igual ao site.
  static const pickup = [52, 53, 190, 424, 216, 231, 263, 264, 417, 446, 506, 659, 660, 674, 702, 819, 820];
  static const intimidate = [23, 24, 58, 59, 128, 130, 209, 210, 234, 237, 262, 284, 303, 373, 397, 398, 403, 404, 405, 507, 508, 551, 552, 553, 559, 560, 667, 668, 727];
  static const synchronize = [63, 64, 65, 151, 177, 178, 196, 197, 280, 281, 282];
  static const pickupChance = 0.12, intimidateChance = 0.5;

  /// A chance de o Pokémon que segue você achar um item depois da vitória.
  static const followFind = 0.05;

  /// Um número de 0 a 1 que só depende da semente, do andar e de [k] (igual ao site).
  static double followRoll(Json run, int k) {
    final mixed = (_int(run['seed'] ?? 0) ^ ((_int(run['floor']) * 48271) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return ((mixed * k) & 0xFFFFFFFF) / 4294967296;
  }
  static const pickupItems = ['potion', 'poke-ball', 'super-potion', 'great-ball', 'revive', 'hyper-potion', 'ultra-ball'];

  /// Quem vai na frente (o primeiro de pé na batalha).
  static Json? _leadOf(Json run) {
    final order = battleOrder(run);
    return order.isEmpty ? null : teamOf(run)[order.first];
  }

  /// Amizade: quem está no time ganha um ponto a cada andar vencido; com friendEvolve, os que evoluem por amizade
  /// evoluem (Eevee: Espeon de dia, Umbreon à noite, pelo relógio). Igual ao site.
  static const friendEvolve = 10;
  static const friendEvos = <int, Object>{
    133: [196, 197], 42: 169, 113: 242, 172: 25, 173: 35, 174: 39, 175: 176, 298: 183, 406: 315, 427: 428, 433: 358, 440: 113,
    446: 143, 447: 448, 527: 528, 541: 542, 772: 773, 872: 873,
    // Meowth de Alola: Persian de Alola pela amizade.
    10107: 10108,
  };
  /// Eevee com um golpe de Fada vira Sylveon pela amizade (como nos jogos). Igual ao site.
  static const fairyMoves = ['baby-doll-eyes', 'charm', 'disarming-voice', 'draining-kiss', 'fairy-wind', 'dazzling-gleam', 'moonblast', 'play-rough', 'alluring-voice', 'sweet-kiss'];

  /// Evoluções especiais (como nos jogos), não só pelo nível: Inkay vira Malamar com a tela de cabeça para baixo
  /// (flip: o botão); Pancham vira Pangoro com um Pokémon Sombrio no time (dark); o Farfetch'd de Galar vira
  /// O desenho oficial da insígnia de cada líder (sprites/badges, do PokeAPI): Kanto, Johto, Hoenn, Sinnoh, Unova,
  /// Kalos, Galar, Liga Laranja e Paldea. Sem desenho (Alola, Hisui, os spin-offs), fica o losango na cor do tipo.
  /// Igual ao site.
  static const badgeArtOf = <String, int>{'Brock': 1, 'Misty': 2, 'Lt. Surge': 3, 'Erika': 4, 'Koga': 5, 'Janine': 5, 'Sabrina': 6, 'Blaine': 7, 'Giovanni': 8, 'Blue': 8, 'Falkner': 9, 'Bugsy': 10, 'Whitney': 11, 'Morty': 12, 'Chuck': 13, 'Jasmine': 14, 'Pryce': 15, 'Clair': 16, 'Roxanne': 17, 'Brawly': 18, 'Wattson': 19, 'Flannery': 20, 'Norman': 21, 'Winona': 22, 'Tate & Liza': 23, 'Wallace': 24, 'Juan': 24, 'Roark': 25, 'Gardenia': 26, 'Maylene': 27, 'Wake': 28, 'Fantina': 29, 'Byron': 30, 'Candice': 31, 'Volkner': 32, 'Cilan': 33, 'Lenora': 34, 'Cheren': 34, 'Roxie': 35, 'Burgh': 36, 'Elesa': 37, 'Clay': 38, 'Skyla': 39, 'Brycen': 40, 'Drayden': 41, 'Marlon': 42, 'Viola': 43, 'Grant': 44, 'Korrina': 45, 'Ramos': 46, 'Clemont': 47, 'Valerie': 48, 'Olympia': 49, 'Wulfric': 50, 'Milo': 51, 'Nessa': 52, 'Kabu': 53, 'Bea': 54, 'Allister': 55, 'Opal': 56, 'Gordie': 57, 'Melony': 58, 'Piers': 59, 'Raihan': 60, 'Cissy': 66, 'Danny': 67, 'Rudy': 68, 'Luana': 69, 'Katy': 70, 'Brassius': 71, 'Iono': 72, 'Kofu': 73, 'Larry': 74, 'Ryme': 75, 'Tulip': 76, 'Grusha': 77};
  static int? badgeArt(String? name) => badgeArtOf[name];

  /// Sirfetch'd acertando critEvolve golpes críticos numa batalha (crits). Igual ao site.
  static const specialEvos = {687: 'flip', 675: 'dark', 865: 'crits', 1000: 'coins'};

  /// As moedas de Gimmighoul (como em Scarlet/Violet): depois de cada vitória, às vezes você acha coinMin a coinMax
  /// moedas (com um Gimmighoul no time, o dobro de chance). Com gimmiCoins na corrida, o Gimmighoul vira Gholdengo
  /// (e gasta as moedas). Igual ao site.
  static const gimmiCoins = 99, coinMin = 1, coinMax = 5;
  static const coinChance = 0.3;
  static const critEvolve = 3;

  /// A evolução especial que ele faz agora (crits: os críticos dele nesta batalha), ou null.
  static int? specialEvolution(FactoryData data, Json run, Map mon, [int crits = 0, String? region]) {
    final evo = evolutionsOf(data, mon, region).where((e) => specialEvos.containsKey(e[0])).firstOrNull;
    if (evo == null) return null;
    final to = evo[0] as int;
    final at = evo.length > 1 && evo[1] != null ? _int(evo[1]) : 1;
    final how = specialEvos[to];
    final ok = how == 'crits'
        ? crits >= critEvolve
        : how == 'coins'
        ? _int(run['gimmiCoins'] ?? 0) >= gimmiCoins
        : _int(mon['level']) >= at &&
            // (O Inkay: evolui no nível; a tela avisa para virar o aparelho, como no jogo.)
            (how == 'flip' ||
                teamOf(run).any((o) => !identical(o, mon) && (((data.speciesOf(_int(o['id']))?.elementAtOrNull(4) as List?) ?? const []).contains('dark'))));
    return ok ? evolvedForm(data, mon, to, region) : null;
  }

  /// Quem do time espera a tela virar (Inkay no nível).
  static bool flipWaiting(FactoryData data, Json? run) => run != null &&
      teamOf(run).any((m) => evolutionsOf(data, m, regionOf(data, run)).any((e) => specialEvos[e[0]] == 'flip' && _int(m['level']) >= (e[1] == null ? 1 : _int(e[1]))));

  /// Pokémon-Amie (em teste, ligado nas Configurações): acariciar é só carinho (o grito e os corações); o Poké Puff dá
  /// amiePuff de amizade, um por andar. null se não dá (já deu neste andar, numa batalha, desmaiado). Igual ao site.
  static const amiePuff = 1;
  static Json? feedPuff(Json run, int index) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length || run['amieFloor'] == run['floor'] || run['encounter'] != null || hpOf(team[index]) <= 0) return null;
    return {
      ...run,
      'amieFloor': run['floor'],
      'team': [for (var i = 0; i < team.length; i++) i == index ? {...team[i], 'friendship': math.min(friendMax, _int(team[i]['friendship'] ?? 0) + amiePuff)} : team[i]],
    };
  }

  /// Virou a tela (o botão): o Inkay evolui na próxima vitória.
  static Json flipScreen(Json run) => run['flip'] == true ? run : {...run, 'flip': true};

  /// Formas por item (como nos jogos): o Rotom com o Rotom Catalog (os aparelhos), o Shaymin com a Gracidea (a Sky
  /// Forme, só de dia) e o Deoxys com o Meteorite. Quem tem um deles no time já vem com o item e troca a forma em
  /// TIME > OPÇÕES. Igual ao site.
  static const formItemNames = {'rotom-catalog': 'Rotom Catalog', 'gracidea': 'Gracidea', 'meteorite': 'Meteorite'};
  static const formLabels = {479: 'Rotom', 10008: 'Heat', 10009: 'Wash', 10010: 'Frost', 10011: 'Fan', 10012: 'Mow', 492: 'Land', 10006: 'Sky', 386: 'Normal', 10001: 'Attack', 10002: 'Defense', 10003: 'Speed'};
  static int _formBase(FactoryData data, int id) => data.formSpecies[id] != null && data.formSpecies[id]!.length > 8 ? _int(data.formSpecies[id]![8]) : id;
  static int idOf(Map mon) => _int(mon['id']);

  /// As formas em que ele pode ficar com o item ([a normal, ...as do item]); vazio se não muda. À noite, nada de Sky Forme.
  static List<int> itemFormsOf(FactoryData data, Map mon, [bool? night]) {
    final base = _formBase(data, _int(mon['id']));
    final f = data.itemForms[base];
    if (f == null) return const [];
    return [base, for (final id in f[1] as List) if (!(base == 492 && night == true)) _int(id)];
  }

  /// O item que muda a forma dele (ou null).
  static String? formItemOf(FactoryData data, Map mon) => data.itemForms[_formBase(data, _int(mon['id']))]?.first as String?;

  /// Troca a forma do Pokémon index (null se não dá).
  static Json? setForm(Json run, FactoryData data, int index, int id, [bool? night]) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length) return null;
    final mon = team[index];
    if (_int(mon['id']) == id || !itemFormsOf(data, mon, night).contains(id)) return null;
    return {...run, 'team': [for (var i = 0; i < team.length; i++) i == index ? {...team[i], 'id': id} : team[i]]};
  }

  /// O Rockruff evolui no Lycanroc da hora (como nos jogos): de dia o do Meio-Dia (745), à noite o da Meia-Noite
  /// (10126) e no crepúsculo o do Crepúsculo (10152). Só quem acabou de virar o do Meio-Dia muda. Igual ao site.
  static const timeEvolveForms = {745: (night: 10126, dusk: 10152)};
  static int timeEvolve(int id, bool? night, bool? dusk) {
    final f = timeEvolveForms[id];
    return f == null ? id : night == true ? f.night : dusk == true ? f.dusk : id;
  }

  /// Shedinja: quando o Nincada vira Ninjask com vaga no time, ele aparece junto (como nos jogos). Igual ao site.
  static List<Json> withShedinja(Json run, List<Json> before, List<Json> after, double Function() rand) {
    final out = [...after];
    for (var i = 0; i < before.length && i < after.length; i++) {
      if (_int(before[i]['id']) == 290 && _int(after[i]['id']) == 291 && out.length < teamRoom(run)) {
        out.add(newMon(292, _int(after[i]['level']), rand, 0, before[i]['shiny'] == true));
      }
    }
    return out;
  }

  static List<int> _friendTargets(int id) => switch (friendEvos[id]) { final List l => l.cast<int>(), final int v => [v], _ => const [] };

  /// As que dependem da hora (como nos jogos): Riolu e Budew só de dia; Chingling e Snom só à noite. Na hora errada,
  /// a amizade fica guardada e ele evolui quando a hora chegar. Igual ao site.
  static const friendTime = {447: 'day', 406: 'day', 433: 'night', 872: 'night'};

  /// O máximo de amizade e os corações (um a cada friendEvolve / friendHearts pontos).
  static const friendMax = 20, friendHearts = 5;

  /// Os corações de amizade (0 a friendHearts): cheios quando ele já pode evoluir pela amizade.
  static int heartsOf(Map? mon) => math.min(friendHearts, (_int(mon?['friendship'] ?? 0) * friendHearts) ~/ friendEvolve);

  /// As evoluções por nível que dependem da hora: Tyrantrum só de dia, Aurorus só à noite (como nos jogos).
  static const timeEvos = {697: 'day', 699: 'night'};

  /// Se a hora deixa (night: null quando não se sabe a hora; aí deixa sempre).
  static bool timeFits(String? when, bool? night) => when == null || night == null || (when == 'night') == night;

  /// Eventos raros na rota (a partir do andar rareFloor): chuva de meteoros (Clefairy, com mais chance de shiny) e um
  /// Pokémon mítico. Igual ao site.
  static const rareFloor = 8, rareChance = 0.02;
  static const mythics = [151, 251, 385, 386, 490, 491, 492, 494, 647, 648, 719, 720, 721, 801, 802, 807, 893];

  /// Sobe para o nível (com as evoluções que ele alcançar): (mon, evoluiu para).
  /// [region]: a região da perna da corrida (as evoluções de lá: Pikachu → Raichu de Alola, Stantler → Wyrdeer em Hisui).
  static (Json, int?) levelTo(Json mon, int level, FactoryData data, double Function() rand, [String? region, bool? night]) {
    var out = {...mon, 'level': math.max(1, level)};
    out['exp'] = math.max(((out['exp'] as num?) ?? 0).toInt(), expAt(out['level'] as int));
    int? evolved;
    for (var guard = 0; guard < 3; guard++) {
      // Evoluções por item (pedras) só com o item: canEvolveWith/buyItem.
      // As por amizade (friendEvos) não são por nível (a Eevee, só por pedra ou amizade).
      final id = _int(out['id']);
      final friends = friendEvos.containsKey(id) ? (id == 133 ? null : _friendTargets(id)) : const <int>[];
      final options = [
        for (final e in evolutionsOf(data, out, region))
          if (e.length < 3 && !specialEvos.containsKey(e[0]) && (out['level'] as int) >= (e[1] as int) && friends != null && !friends.contains(e[0]) && timeFits(timeEvos[e[0]], night)) e
      ];
      if (options.isEmpty) break;
      // Tyrogue: como nos jogos, pelo Ataque e pela Defesa (Hitmonlee, Hitmonchan ou Hitmontop).
      final to = id == 236 ? _tyrogue(out) : _pick(options, rand)[0] as int;
      out = {...out, 'id': evolvedForm(data, out, to, region)};
      evolved = out['id'] as int;
    }
    return (out, evolved);
  }

  /// As evoluções de quem está no time: as da espécie (ou da forma regional), as que só existem na região e só as do
  /// gênero dele (Combee, Burmy, Salandit, Kirlia e Snorunt com a Dawn Stone). Igual ao site.
  static List<List> evolutionsOf(FactoryData data, Map mon, [String? region]) {
    final id = _int(mon['id']);
    final gender = genderOf(data, mon);
    final rule = (data.regional['gender'] as Map?) ?? const {};
    return [
      ...data.evolutions[id] ?? const <List>[],
      for (final e in ((((data.regional['regionEvos'] as Map?)?[region] as Map?)?['$id'] as List?) ?? const [])) [for (final v in e as List) v is num ? v.toInt() : v],
    ].where((e) => rule['${e[0]}'] == null || rule['${e[0]}'] == gender).toList();
  }

  /// A forma em que ele evolui: a feminina (Meowstic, Oinkologne, Basculegion) e a da região (Raichu de Alola...).
  static int evolvedForm(FactoryData data, Map mon, int to, [String? region]) {
    final female = ((data.regional['femaleForm'] as Map?) ?? const {})['$to'];
    if (female != null && genderOf(data, mon) == 'F') return _int(female);
    return data.regionalMap('evolveIn', region)[to] ?? to;
  }

  /// O gênero ('M', 'F' ou null sem gênero), pela chance da espécie e fixo para cada Pokémon (pelos IVs e pela Nature,
  /// como nos primeiros jogos). Igual ao site.
  static String? genderOf(FactoryData data, Map mon) {
    final rate = _int(data.speciesOf(_int(mon['id']))?.elementAtOrNull(7) ?? -1);
    if (rate < 0) return null;
    final ivs = (mon['ivs'] as Map?) ?? const {};
    var h = natures.indexOf('${mon['nature']}') + 1;
    const primes = [7, 3, 5, 11, 13, 17];
    for (var i = 0; i < stats.length; i++) {
      h += _int(ivs[stats[i]] ?? 0) * primes[i];
    }
    return h % 8 < rate ? 'F' : 'M';
  }

  /// Tyrogue: Ataque maior → Hitmonlee; Defesa maior → Hitmonchan; iguais → Hitmontop (o Tyrogue tem 35 nos dois).
  static int _tyrogue(Map mon) {
    final level = _int(mon['level']);
    final ivs = (mon['ivs'] as Map?) ?? const {}, evs = (mon['evs'] as Map?) ?? const {};
    final n = natures.indexOf('${mon['nature']}');
    double stat(String s, int k) {
      final mod = n < 0 || n ~/ 5 == n % 5 ? 1.0 : n ~/ 5 == k ? 1.1 : n % 5 == k ? 0.9 : 1.0;
      return (((70 + _int(ivs[s] ?? 0) + _int(evs[s] ?? 0) ~/ 4) * level / 100).floor() + 5) * mod;
    }

    final atk = stat('atk', 0).floor(), def = stat('def', 1).floor();
    return atk > def ? 106 : atk < def ? 107 : 237;
  }

  /// A região da perna da corrida (Kanto, Alola, Galar, Hisui...).
  static String? regionOf(FactoryData data, Map? run) {
    final i = (run?['boss'] as Map?)?['region'];
    return i == null || _int(i) >= data.bosses.length ? null : '${data.bosses[_int(i)]['region']}';
  }

  /// Os selvagens (e os Pokémon dos treinadores do caminho) na forma da região: Meowth de Galar, Vulpix de Alola...
  /// Os chefes ficam com os times dos jogos. Igual ao site.
  static Json regionalEncounter(FactoryData data, Json run, Json encounter) {
    if (const ['boss', 'rival', 'rematch'].contains(encounter['kind'])) return encounter;
    // Modo formas regionais: a da região de agora e, sem ela, a primeira que existir (Alola, Galar, Hisui, Paldea).
    final forms = run['regionalAll'] == true
        ? {
            for (final r in ['Paldea', 'Hisui', 'Galar', 'Alola']) ...data.regionalMap('forms', r),
            ...data.regionalMap('forms', regionOf(data, run)),
          }
        : data.regionalMap('forms', regionOf(data, run));
    if (forms.isEmpty) return encounter;
    return {
      ...encounter,
      'foes': [for (final f in (encounter['foes'] as List?) ?? const []) {...f as Map, 'id': forms[_int(f['id'])] ?? _int(f['id'])}],
    };
  }

  /// XP de derrotar um adversário (a conta está no site). Igual ao site.
  static int expFor(int baseExp, int foeLevel, int level, [double factor = 1]) {
    final scale = math.min(30.0, _pow8((2 * foeLevel + 10) / (foeLevel + level + 10)));
    final species = math.min(1.6, math.max(0.6, math.sqrt(baseExp / 100)));
    return (6 * foeLevel * foeLevel * species * scale * factor).floor() + 1;
  }

  /// Exp. Share: quem não lutou ganha essa parte do XP (e os EVs).
  static const expShare = 0.5;

  /// Sem o Exp. Share, quem ficou no banco ainda ganha um pouco: com o limite de nível, o time não fica para trás de
  /// quem luta. Igual ao site.
  static const expBench = 0.25;

  /// A parte do XP de quem não lutou. Igual ao site.
  static double benchShare(Json? run) => run?['expShare'] == true ? expShare : expBench;

  /// O Pokémon que veio de uma troca ganha mais XP (como nos jogos). Igual ao site.
  static const tradeExp = 1.5;

  /// Lucky Egg: XP a mais para quem segura (como extra, menos). Igual ao site.
  static const luckyEgg = (held: 1.5, extra: 1.2);

  /// Os itens que os chefes e o treinador forte seguram (efeito de verdade na batalha). Igual ao site.
  static const foeItems = [
    'leftovers', 'sitrus-berry', 'life-orb', 'choice-band', 'choice-specs', 'choice-scarf', 'focus-sash', 'assault-vest', 'rocky-helmet',
    'expert-belt', 'lum-berry', 'weakness-policy', 'scope-lens', 'air-balloon',
  ];

  /// Quantas vezes mais comum o shiny está (melhoria "shiny"), vindo do caminho escolhido.
  static double _shinyRate(Map? node) => ((node?['shiny'] as num?) ?? 1).toDouble();

  // ------------------------------------------------------------ caça shiny
  /// A caça shiny: a cada [huntStep] encontros com o Pokémon escolhido (a linha dele), a chance de ele vir shiny sobe
  /// (até [huntMax] vezes). Achou o shiny: a contagem volta a zero. Igual ao site.
  static const huntStep = 10, huntMax = 8;

  /// Quantas vezes mais comum fica o shiny com [count] encontros.
  static int huntMultOf(int count) => math.min(huntMax, 1 + count ~/ huntStep);

  /// A forma básica (a primeira da linha): é o que a caça conta.
  static int huntBase(FactoryData data, int id) => devolve(data, id, 1);

  static double _huntBoost(FactoryData data, Map? node, int id) =>
      node?['hunt'] != null && huntBase(data, id) == _int(node!['hunt']) ? _int(node['huntMult'] ?? 1).toDouble() : 1;

  /// A caça da corrida: {id, mult} para o encontro (o que já contava a conta mais os encontros desta corrida).
  static Json huntNode(Json run) =>
      run['hunt'] == null ? const {} : {'hunt': run['hunt'], 'huntMult': huntMultOf(_int(run['huntCount'] ?? 0) + _int(run['huntSeen'] ?? 0))};

  /// Escolhe o Pokémon da caça (a forma básica; null para parar). Trocar zera a contagem.
  static Json setHunt(Json factory, FactoryData data, int? id) {
    if (id == null) return {...factory, 'hunt': null};
    final base = huntBase(data, id);
    final old = factory['hunt'] as Map?;
    if (old != null && _int(old['id']) == base) return factory;
    return {...factory, 'hunt': {'id': base, 'count': 0, 'found': _int(old?['found'] ?? 0)}};
  }

  /// Conta o encontro da corrida com o escolhido (e marca se ele veio shiny).
  static void _countHunt(FactoryData data, Json out) {
    final target = out['hunt'];
    final enc = out['encounter'] as Map?;
    if (target == null || enc == null || !'${enc['kind']}'.startsWith('wild')) return;
    for (final f in (enc['foes'] as List?) ?? const []) {
      if (huntBase(data, _int((f as Map)['id'])) != _int(target)) continue;
      out['huntSeen'] = _int(out['huntSeen'] ?? 0) + 1;
      if (f['shiny'] == true) out['huntFound'] = true;
    }
  }

  /// A caça no fim da corrida: soma os encontros (ou zera, se achou o shiny).
  static Json? huntAfter(Json factory, Json run) {
    final hunt = factory['hunt'] as Map?;
    if (hunt == null || _int(hunt['id']) != _int(run['hunt'] ?? -1)) return hunt == null ? null : Map<String, dynamic>.from(hunt);
    if (run['huntFound'] == true) return {...hunt, 'count': 0, 'found': _int(hunt['found'] ?? 0) + 1};
    return {...hunt, 'count': _int(hunt['count'] ?? 0) + _int(run['huntSeen'] ?? 0)};
  }
  static double _eggOf(Map m) => m['item'] == 'lucky-egg' ? luckyEgg.held : ((m['extras'] as List?) ?? const []).contains('lucky-egg') ? luckyEgg.extra : 1.0;

  /// O XP de um derrotado para cada um do time (posição na corrida): fought = quem lutou contra ele; sem fought, todos de pé.
  static List<int> expShares(Json run, FactoryData data, Map foe, List<int>? fought, [double factor = 1]) {
    final base = _int(data.speciesOf(_int(foe['id']))?[0] ?? 60);
    final team = teamOf(run);
    return [
      for (var i = 0; i < team.length; i++)
        () {
          if (!(hpOf(team[i]) > 0)) return 0;
          final share = fought == null || fought.contains(i) ? 1.0 : benchShare(run);
          return (expFor(base, _int(foe['level']), _int(team[i]['level']), factor * _mult(run, 'exp')) * share * _eggOf(team[i]) * (team[i]['traded'] == true ? tradeExp : 1)).floor();
        }(),
    ];
  }

  /// O fator de XP do tipo de andar (treinadores e chefes dão mais).
  static double expFactor(String? kind) => kind == 'ace' || kind == 'rematch' || kind == 'rival' || kind == 'dboss' ? 1.75 : kind == 'boss' || kind == 'wildboss' || kind == 'trainer' ? 1.5 : 1.0;

  /// A barra de XP: quanto do nível atual já foi (0 a 1), com o XP a mais (extra).
  static double expProgress(Map mon, [int extra = 0]) {
    final level = _int(mon['level']);
    final from = expAt(level), to = expAt(level + 1);
    return ((((mon['exp'] as num?) ?? from) + extra - from) / (to - from)).clamp(0.0, 1.0).toDouble();
  }

  static (Json, int, int?) _gainExp(Json mon, int exp, FactoryData data, double Function() rand, [String? region, bool? night]) {
    final total = _int(mon['exp']) + exp;
    final from = _int(mon['level']);
    var level = from;
    while (total >= expAt(level + 1)) {
      level++;
    }
    if (level > from) {
      final (out, evolved) = levelTo({...mon, 'exp': total}, level, data, rand, region, night);
      return (out, from, evolved);
    }
    return ({...mon, 'exp': total}, from, null);
  }

  // ------------------------------------------------------------ andares

  /// O chefe da vez: o jogo sorteado no começo, na ordem da história (líderes com rival e vilões no meio, Elite dos Quatro, Campeão).
  static Json bossOf(FactoryData data, Json run) {
    final game = data.bosses[_int(run['boss']['region'])];
    return withRivalStarter(data, run, {'region': game['region'], 'game': game['game'], ...Map<String, dynamic>.from((game['leaders'] as List)[_int(run['boss']['step'])] as Map)});
  }

  /// O time do chefe: o da batalha do jogo e, conforme os andares sobem, completado com os outros que ele usa (até 6). Igual ao site.
  static List<int> bossTeam(Map boss, int floor) {
    final team = [for (final id in boss['team'] as List) _int(id)];
    final want = math.min(maxTeam, math.max(team.length, 2 + floor ~/ 25));
    final given = [for (final id in (boss['pool'] as List?) ?? const []) _int(id)];
    final pool = given.isNotEmpty ? given : [...team];
    final extra = [for (final id in pool) if (!team.contains(id)) id];
    for (var i = 0; team.length < want && pool.isNotEmpty; i++) {
      team.add(i < extra.length ? extra[i] : pool[(i - extra.length) % pool.length]);
    }
    // Antes do andar 10, times pequenos, como no começo dos jogos: fica o mais forte.
    final cap = floor < 10 ? 1 + floor ~/ 4 : maxTeam;
    return team.length > cap ? team.sublist(team.length - cap) : team;
  }

  /// Nível de quem evolui por item (pedra), sem nível no jogo: a partir dele já aparece evoluído.
  static const itemEvolutionLevel = 20;
  static final _preCache = Expando<Map<int, List<int>>>();

  /// De quem cada espécie evolui: espécie → [pré-evolução, nível (0: por item)]. A primeira que aparecer. Igual ao site.
  static Map<int, List<int>> _preEvolutions(FactoryData data) => _preCache[data] ??= () {
        final out = <int, List<int>>{};
        // Em ordem de id, como o site (Object.entries).
        for (final from in data.evolutions.keys.toList()..sort()) {
          for (final x in data.evolutions[from]!) {
            out.putIfAbsent(_int(x[0]), () => [from, _int(x[1])]);
          }
        }
        return out;
      }();

  /// O nível mínimo em que a espécie (ou forma) aparece: o nível de cada evolução até ela.
  static int minLevelOf(FactoryData data, int id) {
    final pre = _preEvolutions(data)[id] ?? _preEvolutions(data)[data.forms[id]];
    if (pre == null) return 1;
    return math.max(pre[1] == 0 ? itemEvolutionLevel : pre[1], minLevelOf(data, pre[0]));
  }

  /// Abaixo do nível em que evolui, volta para a forma anterior (um Sceptile nível 2 é um Treecko). Igual ao site.
  static int devolve(FactoryData data, int id, int level) {
    var out = id;
    for (var guard = 0; guard < 4 && minLevelOf(data, out) > level; guard++) {
      final pre = _preEvolutions(data)[out] ?? _preEvolutions(data)[data.forms[out]];
      if (pre == null) break;
      out = pre[0];
    }
    return out;
  }

  /// Nível de um chefe: quem é mais forte que as espécies do andar vem com nível menor.
  static int _bossLevel(FactoryData data, int floor, int id, int lvl) => math.max(2, (lvl * _pow15(math.min(1, speciesBudget(floor) / data.bstOf(id)))).round());

  // ------------------------------------------------------------ mapa

  /// Os lugares das rotas (cada um é também o cenário da batalha) e os tipos que mais aparecem neles. Igual ao site.
  static const biomes = <String, List<String>>{
    'grass': ['normal', 'grass', 'bug', 'flying'],
    'forest': ['bug', 'grass', 'poison', 'fairy'],
    'water': ['water', 'flying'],
    'beach': ['water', 'ground', 'flying', 'rock'],
    'underwater': ['water'],
    'swamp': ['poison', 'water', 'grass', 'bug'],
    'sewer': ['poison', 'dark', 'electric', 'normal'],
    'cave': ['rock', 'ground', 'dark', 'poison'],
    'icecave': ['ice', 'rock', 'water'],
    'mountain': ['rock', 'fighting', 'ground', 'steel', 'dragon'],
    'desert': ['ground', 'rock', 'fire', 'bug'],
    'volcano': ['fire', 'rock', 'ground'],
    'city': ['electric', 'steel', 'psychic', 'normal'],
    'snow': ['ice', 'water'],
    'tower': ['ghost', 'psychic', 'dark'],
    'sky': ['flying', 'dragon', 'fairy'],
    'ruins': ['rock', 'psychic', 'ground', 'ghost'],
    'flowers': ['fairy', 'grass', 'bug', 'normal'],
    'plant': ['electric', 'steel'],
    'crystal': ['rock', 'steel', 'fairy', 'psychic'],
    'dunes': ['ground', 'dark', 'ghost', 'bug'],
    'bamboo': ['grass', 'fighting', 'bug', 'dark'],
    'temple': ['psychic', 'fighting', 'dragon', 'ghost'],
    'lavacave': ['fire', 'rock', 'ground'],
    'poisoncave': ['poison', 'dark', 'bug'],
    'seacave': ['water', 'rock'],
    'waterfall': ['water', 'dragon', 'rock'],
  };

  /// Os lugares que podem ser de uma rota (a gruta da cachoeira só se entra pelo mar, com Waterfall).
  static final biomeIds = biomes.keys.where((b) => b != 'waterfall').toList();

  /// Quanto a mais aparecem os tipos do lugar (selvagens; treinadores).
  static const routeTypeWeight = 8, routeTypeTrainer = 3;

  /// Os lugares possíveis da rota até o ginásio de cada tipo (um deles por rota).
  static const _typeBiomes = {
    'normal': ['grass', 'city', 'flowers'], 'fire': ['volcano', 'desert'], 'water': ['water', 'beach'], 'grass': ['forest', 'grass', 'swamp', 'bamboo', 'flowers'],
    'electric': ['city', 'sewer', 'plant'], 'ice': ['snow', 'icecave'], 'fighting': ['mountain', 'cave', 'bamboo', 'temple'], 'poison': ['swamp', 'sewer', 'forest'],
    'ground': ['desert', 'mountain', 'cave', 'dunes'], 'flying': ['sky', 'grass', 'beach'], 'psychic': ['tower', 'city', 'temple', 'ruins'], 'bug': ['forest', 'grass', 'flowers'],
    'rock': ['cave', 'mountain', 'desert', 'ruins', 'crystal'], 'ghost': ['tower', 'ruins', 'dunes'], 'dragon': ['sky', 'mountain', 'temple'], 'dark': ['cave', 'tower', 'sewer', 'dunes'],
    'steel': ['mountain', 'city', 'cave', 'plant', 'crystal'], 'fairy': ['sky', 'forest', 'flowers'],
  };

  /// Na Dusk Ball (3×): os lugares escuros.
  static const darkBiomes = ['cave', 'tower', 'icecave', 'sewer', 'underwater', 'lavacave', 'poisoncave', 'seacave'];

  /// Os chefes de cidade (líder no ginásio dele; Elite dos Quatro e Campeão na Liga). Rival e vilões aparecem na rota.
  static const _cityKinds = ['gym', 'elite', 'champion'];

  /// Andares da rota (o 10º é o chefe dela) e da cidade (o último é o líder); onde a rota (e a cidade) se divide (só
  /// ali dá para escolher); chance do rival em cada andar.
  static const routeLength = 10, cityLength = 10, cityBoss = routeLength + cityLength - 1, forks = [1, 4, 7], ambushChance = 0.3;
  /// O rival aparece bastante: de surpresa na rota (fora os da história), no máximo uma vez por rota, a partir do andar rivalFloor.
  static const rivalChance = 0.2, rivalFloor = 12;
  /// Jessie e James (Equipe Rocket): sem lugar fixo na história, aparecem de surpresa na rota (uma vez por rota, por sorteio).
  static const rocketChance = 0.05;

  /// Jessie e James da região (null em Paldea, onde eles não aparecem). Igual ao site.
  static Json? rocketBoss(FactoryData data, Json run) {
    final game = data.bosses[_int(run['boss']['region'])];
    final rocket = game['rocket'] as Map?;
    return rocket == null ? null : {'region': game['region'], 'game': game['game'], ...Map<String, dynamic>.from(rocket)};
  }

  static List _leaders(FactoryData data, Json run) => data.bosses[_int(run['boss']['region'])]['leaders'] as List;

  /// O próximo chefe de cidade (pula rival e vilões): o destino da rota. Igual ao site.
  static Json targetOf(FactoryData data, Json run) {
    final leaders = _leaders(data, run);
    var step = _int(run['boss']['step']);
    while (step < leaders.length - 1 && !_cityKinds.contains(leaders[step]['kind'])) {
      step++;
    }
    return {'step': step, ...Map<String, dynamic>.from(leaders[step] as Map)};
  }

  /// Já está na Liga: depois da primeira da Elite dos Quatro, as lutas vêm uma atrás da outra.
  static bool _inLeague(FactoryData data, Json run) {
    final leaders = _leaders(data, run);
    final step = _int(run['boss']['step']);
    return step > 0 && ['elite', 'champion'].contains(leaders[step]['kind']) && leaders[step - 1]['kind'] == 'elite';
  }

  /// Onde está: 0 é o primeiro andar da rota depois da última cidade (run.leg); de routeLength em diante, a cidade
  /// (cityBoss é o líder). Os andares feitos num lugar (run.detour) não contam: depois dele, você volta para o andar em
  /// que entrou.
  static int routePos(Json run) {
    final floor = _int(run['floor']);
    return floor - ((run['leg'] as num?)?.toInt() ?? floor - (floor - 1) % (routeLength + cityLength)) - _n(run, 'detour');
  }

  /// Chegou no líder (o último andar da cidade) ou na Liga: o chefe dela é o próximo andar (dentro de um lugar, não).
  static bool atCity(FactoryData data, Json run) =>
      run['dungeon'] == null && _cityKinds.contains(bossOf(data, run)['kind']) && (_inLeague(data, run) || routePos(run) >= cityBoss);

  /// As regiões de lugares que se ligam (a rota seguinte começa num lugar que faz sentido depois da anterior: da caverna
  /// não se vai direto para o mar). Grama e cidade se ligam a tudo. Igual ao site.
  static const biomeZones = [
    ['grass', 'flowers', 'forest', 'bamboo', 'swamp', 'city', 'plant', 'ruins', 'temple', 'sky', 'poisoncave'],
    ['beach', 'water', 'underwater', 'swamp', 'grass', 'city', 'seacave'],
    ['mountain', 'cave', 'icecave', 'crystal', 'volcano', 'snow', 'sky', 'temple', 'ruins', 'lavacave'],
    ['desert', 'dunes', 'volcano', 'ruins', 'beach', 'lavacave'],
    ['city', 'sewer', 'tower', 'plant'],
  ];
  /// O id de um lugar pelo nome ("Mt. Moon" → "mt-moon").
  static String _placeId(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  /// O cenário próprio dos lugares da cidade que usam o da cidade (loja, cassino, escola, palco, metrô, navio, ponte,
  /// parque): só a imagem muda; os selvagens e as regras continuam os da cidade. Igual ao site.
  static const placeScenes = {
    'nugget-bridge': 'bridge', 's-s-anne': 'ship', 'rocket-game-corner': 'casino', 'celadon-department-store': 'store',
    'goldenrod-department-store': 'store', 'mauville-game-corner': 'casino', 'lavaridge-herb-shop': 'store', 'hearthome-contest-hall': 'stage',
    'veilstone-department-store': 'store', 'veilstone-game-corner': 'casino', 'battle-subway': 'subway', 'nimbasa-amusement-park': 'park',
    'driftveil-market': 'store', 'pok-star-studios': 'stage', 'trainers-school': 'school', 'hau-oli-shopping-district': 'store',
    'silph-co-': 'silph', 'radio-tower': 'radio', 'seafoam-islands': 'seafoam', 'lake-of-rage': 'lake',
    'canalave-library': 'library', 'malie-library': 'library', 'pok-mon-mansion': 'mansion', 'space-center': 'space', 'devon-corporation': 'lab', 'cinnabar-lab': 'lab', 'weather-institute': 'lab', 'pok--ball-factory': 'lab', 'hokulani-observatory': 'observatory', 'cold-storage': 'coldstorage', 'fighting-dojo': 'dojo', 'dragon-s-den': 'dragonsden', 'spear-pillar': 'spearpillar', 'cave-of-origin': 'origin', 'burned-tower': 'burnedtower', 'glitter-lighthouse': 'lighthouse', 'vista-lighthouse': 'lighthouse', 'sky-pillar': 'skypillar', 'whirl-islands': 'whirl', 'seafloor-cavern': 'seacave', 'lake-acuity': 'acuity', 'valor-lakefront': 'lakeside', 'lost-hotel': 'hotel', 'wild-area': 'wildarea',
    'pewter-museum': 'museum', 'oreburgh-mining-museum': 'museum', 'nacrene-museum': 'museum',
  };

  /// O cenário que aparece (o próprio do lugar, se ele tiver).
  static String shownScene(Json? run, String scene, [FactoryData? data]) =>
      (run?['dungeon'] is Map ? placeScenes[run!['dungeon']['place']] : null) ?? (scene == 'city' && run != null && run['dungeon'] is! Map && data != null ? townScene(data, run) : null) ?? scene;

  /// O cenário da cidade ou vila de agora, pela descrição dela nos jogos (tool/factory_routes.py, TOWNS): vila pequena,
  /// porto, metrópole, neve, montanha, ilha, histórica, floresta, flores, deserto, industrial, na água, vulcão ou a Liga.
  /// null: a cidade genérica. Igual ao site.
  static String? townScene(FactoryData data, Json run) {
    final kind = featuresOf(data, run)['town'];
    return kind == null ? null : 'town-$kind';
  }

  /// Uma cidade (o cenário genérico ou o de um tipo de cidade).
  static bool isCity(String scene) => scene == 'city' || scene.startsWith('town-');

  /// O clima e o efeito do lugar de cada tipo de cidade: como a cidade genérica, fora a de neve e a do deserto.
  static String _sceneBase(String scene) => scene == 'town-snow' ? 'snow' : scene == 'town-desert' ? 'desert' : scene.startsWith('town-') ? 'city' : scene;

  static ({String id, String name, String scene})? _placeOf(Object? row) =>
      row is List ? (id: _placeId('${row[0]}'), name: '${row[0]}', scene: '${row[1]}') : null;

  /// A rota até a próxima cidade, como nos jogos (tool/factory_routes.py): o lugar dela, o nome, o lugar no caminho
  /// (side) e os da cidade (towns: esgoto, museu, a praia dela...). null se a cidade não estiver no mapa. Igual ao site.
  static ({String biome, String name, ({String id, String name, String scene})? side, List<({String id, String name, String scene})> towns})?
      routeInfo(FactoryData data, Json run) {
    final region = data.bosses[_int(run['boss']['region'])]['region'];
    final game = data.bosses[_int(run['boss']['region'])]['game'];
    final city = '${targetOf(data, run)['city'] ?? ''}';
    final cities = (data.routes['cities'] as Map?) ?? const {};
    // A do jogo (Kanto nos jogos de Johto...), a da região e a geral. Igual ao site.
    final row = (cities['$game:$city'] ?? cities['$region:$city'] ?? cities[city]) as List?;
    if (row == null) return null;
    return (
      biome: '${row[0]}',
      name: '${row[1]}',
      side: switch (_placeOf(row[2])) { final p? => (id: p.id, name: p.name, scene: _caveScene(p.scene, '${row[0]}')), _ => null },
      towns: [for (final t in (row.length > 3 ? row[3] as List? : null) ?? const []) _placeOf(t)!],
    );
  }

  /// A água, em ordem (não dá para pular): da praia (a rota ou a da cidade) para o mar, dele para o fundo do mar e
  /// dali para a caverna aquática. Cada um é um lugar de 10 andares com um chefe; vencendo, dá para seguir ou voltar.
  static const waterChain = [('beach', 'Praia', 'beach'), ('sea', 'Mar', 'water'), ('deep', 'Fundo do mar', 'underwater'), ('seacave', 'Caverna aquática', 'seacave')];

  /// Numa rota de mar, os primeiros andares são a praia (a água começa por ela); depois, o mar.
  static const shore = 5;

  /// Os lugares sem treinadores: só selvagens, e o chefe é um selvagem forte de lá (dá para capturar).
  static const wildOnly = ['water', 'underwater', 'seacave', 'icecave', 'lavacave', 'poisoncave', 'crystal', 'waterfall'];

  /// A gruta atrás da cachoeira: sobe a queda d'água do Mar com Waterfall (10 andares de selvagens e um chefe forte de lá).
  static const waterfallPlace = (id: 'waterfall', name: 'Gruta da cachoeira', scene: 'waterfall');

  /// A caverna combina com o lugar em volta: no gelo, de gelo; no pântano, venenosa; no vulcão, de lava; no mar, aquática.
  static const caveOf = {
    'snow': 'icecave', 'icecave': 'icecave', 'swamp': 'poisoncave', 'volcano': 'lavacave', 'beach': 'seacave', 'water': 'seacave', 'underwater': 'seacave',
  };
  static String _caveScene(String scene, String around) => scene == 'cave' ? caveOf[around] ?? 'cave' : scene;

  /// O que existe na rota e na cidade de agora, como nos jogos (tool/factory_routes.py, FEATURES): até onde a água vai
  /// (water), a cachoeira (fall), o Safari (safari), a Creche (daycare), a troca do morador (trade) e os fósseis do
  /// museu (museum). O que não está no mapa de lá não aparece. Igual ao site.
  static Map featuresOf(FactoryData data, Json? run) {
    final region = (run?['boss'] as Map?)?['region'];
    if (region is! int || region < 0 || region >= data.bosses.length) return const {};
    final city = '${targetOf(data, run!)['city'] ?? ''}';
    final all = (data.routes['features'] as Map?) ?? const {};
    // O do jogo (o que muda de um jogo para outro na mesma cidade), o da região e o geral. Igual ao site.
    return (all['${data.bosses[region]['game']}:$city'] ?? all['${data.bosses[region]['region']}:$city'] ?? all[city]) as Map? ?? const {};
  }

  /// Até onde a água vai nesta rota: 0 só a praia, 1 o mar (dá para surfar), 2 o fundo do mar (Dive), 3 a caverna aquática.
  static const waterReaches = {'sea': 1, 'deep': 2, 'cave': 3};
  static int waterReach(FactoryData data, Json run) => waterReaches[featuresOf(data, run)['water']] ?? 0;

  /// Tem cachoeira no mar daqui (a gruta atrás dela, com Waterfall).
  static bool hasWaterfall(FactoryData data, Json run) => featuresOf(data, run)['fall'] == true;

  /// Tem Creche na cidade (ou na rota dela); com um Pokémon lá, dá para buscar em qualquer cidade.
  static bool daycareOpen(FactoryData data, Json run) => featuresOf(data, run)['daycare'] == true || run['daycare'] != null;

  /// Só dá para deixar um Pokémon onde há Creche.
  static bool daycareHere(FactoryData data, Json run) => featuresOf(data, run)['daycare'] == true;

  /// Os itens-chave (como nos jogos): o Silph Scope (vencendo o Rocket Hideout) deixa ver os fantasmas da Pokémon Tower;
  /// a Poké Flute (do Mr. Fuji, no alto da torre) acorda o Snorlax; a Squirt Bottle (depois do ginásio de Goldenrod)
  /// molha o Sudowoodo. Ficam com você a corrida toda. Igual ao site.
  static const keyItems = {
    'silph-scope': 'Silph Scope', 'poke-flute': 'Poké Flute', 'squirt-bottle': 'Squirt Bottle', 'old-rod': 'Old Rod', 'good-rod': 'Good Rod', 'super-rod': 'Super Rod',
    'bicycle': 'Bicycle', 'ss-ticket': 'S.S. Ticket', 'poke-radar': 'Poké Radar',
  };
  static bool hasKey(Json run, Object? item) => ((run['keyItems'] as List?) ?? const []).contains(item);
  static String? _addKey(Json out, Object? item) {
    if (item == null || hasKey(out, item)) return null;
    out['keyItems'] = [...((out['keyItems'] as List?) ?? const []), item];
    return '$item';
  }

  /// O lendário que é o chefe deste lugar (as aves de Kanto, o Gyarados vermelho): {id, shiny} ou null.
  static Map? placeLegendOf(FactoryData data, Json run, Object? place) {
    final l = (featuresOf(data, run)['legends'] as Map?)?[place];
    return l == null ? null : l is num ? {'id': l.toInt()} : l as Map;
  }

  /// O que dorme no meio da rota (o Snorlax na rota até Fuchsia, o Sudowoodo na rota até Ecruteak): com o item dá para
  /// acordá-lo e lutar (e capturar); sem ele, só dá para dar a volta. Uma vez por rota. Igual ao site.
  static Map? blockerOf(FactoryData data, Json run) {
    final b = featuresOf(data, run)['blocker'] as Map?;
    return b != null && data.species[_int(b['id'])] != null && run['blockLeg'] != legOf(run) ? b : null;
  }

  /// Os presentes da cidade (como nos jogos): o Eevee de Celadon, o Lapras da Silph Co., o Hitmonlee ou o Hitmonchan do
  /// Fighting Dojo, os ovos de Togepi e de Riolu... Uns logo ao chegar, outros só depois de vencer o lugar (after).
  /// Cada um uma vez por cidade. Igual ao site.
  static List<Json> townGifts(FactoryData data, Json run) {
    if (run['town'] == null || run['encounter'] != null || run['pending'] != null) return const [];
    final got = ((run['town'] as Map)['gifts'] as List?) ?? const [];
    final all = (featuresOf(data, run)['gifts'] as List?) ?? const [];
    final places = (run['places'] as List?) ?? const [];
    return [
      for (var k = 0; k < all.length; k++)
        if (!got.contains(k) &&
            ((all[k] as Map)['after'] == null || places.contains((all[k] as Map)['after'])) &&
            [(all[k] as Map)['id'], ...(((all[k] as Map)['choose'] as List?) ?? const []), ...(((all[k] as Map)['odd'] as List?) ?? const [])].any((id) => id != null && data.species[_int(id)] != null && _monoOk(run, data, _int(id))))
          {...Map<String, dynamic>.from(all[k] as Map), 'k': k},
    ];
  }

  /// O ovo misterioso (como o ovo que um morador dá nos jogos): em algumas cidades (mysteryEggChance), alguém te dá
  /// um ovo sem dizer de quem é. Ele aparece como ❔ até chocar. Não gasta o sorteio da corrida. Igual ao site.
  static const mysteryEggChance = 0.3;
  static const mysteryEggs = [172, 173, 174, 175, 236, 238, 239, 240, 298, 360, 406, 433, 438, 439, 440, 446, 447, 458, 147, 246, 371, 374, 443, 610, 633, 704, 782, 885, 133, 280];

  /// O sorteio da cidade (o mesmo em todos os andares dela).
  static double _townRoll(Json run, int k) => followRoll({'seed': run['seed'], 'floor': legOf(run) * 7 + 3}, k);

  /// O ovo que o morador desta cidade dá (o id; null se aqui não tem, se já pegou ou se não tem vaga).
  static int? mysteryEgg(FactoryData data, Json run) {
    final town = run['town'] as Map?;
    if (town == null || town['egg'] == true || run['encounter'] != null || run['pending'] != null || _inLeague(data, run) || (run['team'] as List).length >= teamRoom(run)) return null;
    if (_townRoll(run, 2891336453) >= mysteryEggChance) return null;
    final pool = [for (final id in mysteryEggs) if (data.species[id] != null && _monoOk(run, data, id)) id];
    return pool.isEmpty ? null : pool[(_townRoll(run, 1181783497) * pool.length).floor()];
  }

  /// Fósseis (como nos jogos): vencendo numa caverna, montanha, deserto ou ruína, às vezes (fossilChance) você acha um
  /// fóssil da região. O laboratório da próxima cidade revive (nível do andar). Igual ao site.
  static const fossilChance = 0.12;
  static const fossilScenes = ['cave', 'mountain', 'desert', 'dunes', 'crystal', 'ruins', 'seacave', 'lavacave', 'beach'];
  static const fossils = {'helix-fossil': 138, 'dome-fossil': 140, 'old-amber': 142, 'root-fossil': 345, 'claw-fossil': 347, 'skull-fossil': 408, 'armor-fossil': 410, 'cover-fossil': 564, 'plume-fossil': 566, 'jaw-fossil': 696, 'sail-fossil': 698};
  static const fossilRegions = {
    'Kanto': ['helix-fossil', 'dome-fossil', 'old-amber'], 'Johto': ['old-amber'], 'Hoenn': ['root-fossil', 'claw-fossil'], 'Sinnoh': ['skull-fossil', 'armor-fossil'],
    'Unova': ['cover-fossil', 'plume-fossil'], 'Kalos': ['jaw-fossil', 'sail-fossil'],
  };

  /// Os fósseis da região da corrida (fora das regiões com fósseis próprios, todos). No monotipo, só os do tipo.
  static List<String> fossilsOf(FactoryData data, Json run) =>
      [for (final f in fossilRegions[regionOf(data, run)] ?? fossils.keys.toList()) if (data.species[fossils[f]] != null && _monoOk(run, data, fossils[f]!)) f];

  /// O fóssil que o laboratório desta cidade pode reviver agora (o primeiro guardado). null se não tem.
  static String? fossilReady(FactoryData data, Json run) {
    final list = run['fossils'] as List?;
    if (run['town'] == null || run['encounter'] != null || run['pending'] != null || _inLeague(data, run) || list == null || list.isEmpty) return null;
    return '${list.first}';
  }

  /// Revive o primeiro fóssil: vai para o time (sem vaga, para o PC). null se não dá.
  static Json? reviveFossil(Json run, FactoryData data) {
    final id = fossils[fossilReady(data, run)];
    if (id == null) return null;
    final out = _copy(run);
    out['fossils'] = (run['fossils'] as List).sublist(1);
    final rand = _dice(out);
    final level = math.max(startLevel, foeLevelAt(_int(run['floor'])));
    final mon = newMon(id, level, rand, 15, rand() < shinyChance * ((run['shinyRate'] as num?) ?? 1));
    if ((out['team'] as List).length < teamRoom(out)) {
      (out['team'] as List).add(mon);
    } else {
      final pc = pcPut(run, mon);
      if (pc == null) return null;
      out['pc'] = pc;
    }
    _addDex(out, id);
    out['revived'] = _n(run, 'revived') + 1;
    return out;
  }

  /// Os itens dos selvagens (como nos jogos): às vezes (wildItemChance) o selvagem vem segurando um item da espécie dele.
  /// Os de batalha ele usa na luta e vêm junto na captura; os remédios vão para a Bolsa; os valiosos viram dinheiro
  /// (wildValuables). O sorteio vem da semente e do andar (não gasta o da corrida). Igual ao site.
  static const wildItemChance = 0.2;
  static const wildBag = ['potion', 'revive', 'max-revive'];
  static const wildValuables = {
    'nugget': 1000, 'big-nugget': 4000, 'pearl': 300, 'big-pearl': 1200, 'stardust': 400, 'star-piece': 1500, 'tiny-mushroom': 100,
    'big-mushroom': 600, 'balm-mushroom': 2000, 'rare-bone': 1000, 'comet-shard': 3000,
  };
  static Json wildItems(Json encounter, Json run, FactoryData data) {
    if (encounter['foes'] is! List || encounter['kind'] != 'wild' || encounter['raid'] != null) return encounter;
    final foes = encounter['foes'] as List;
    return {
      ...encounter,
      'foes': [
        for (var k = 0; k < foes.length; k++)
          () {
            final f = Map<String, dynamic>.from(foes[k] as Map);
            final id = _int(f['id']);
            final list = data.held[data.forms[id] ?? id] ?? data.held[id] ?? const <String>[];
            if (list.isEmpty || f['item'] != null || followRoll(run, 1103515245 + k * 7919) >= wildItemChance) return f;
            final item = list[(followRoll(run, 2654435761 + k * 104729) * list.length).floor()];
            return wildBag.contains(item) || wildValuables.containsKey(item) ? {...f, 'loot': item} : {...f, 'item': item, 'held': true};
          }(),
      ],
    };
  }

  /// As formas de cada um (o sprite): o Unown com a letra dele (28: '' é o A, e ! e ?) e o Vivillon com o padrão das asas
  /// da região da corrida (como nos jogos, pelo lugar). Ficam no Pokémon (variant) e vão junto na captura. Igual ao site.
  static final unownLetters = ['', ...'bcdefghijklmnopqrstuvwxyz'.split(''), 'exclamation', 'question'];
  static const vivillonPatterns = {
    'Kanto': 'garden', 'Johto': 'elegant', 'Hoenn': 'jungle', 'Sinnoh': 'polar', 'Unova': 'modern', 'Kalos': '', 'Alola': 'sun', 'Galar': 'continental',
    'Paldea': 'savanna', 'Hisui': 'tundra', 'Armor': 'archipelago', 'Crown': 'icy-snow', 'Kitakami': 'river', 'Blueberry': 'ocean',
  };
  static String vivillonOf(FactoryData data, Json run) => vivillonPatterns[regionOf(data, run)] ?? '';

  /// A letra do Unown (o nome dela).
  static String unownLetter(Object? variant) => variant == 'exclamation' ? '!' : variant == 'question' ? '?' : ('${variant ?? ''}'.isEmpty ? 'a' : '$variant').toUpperCase();
  static Json wildForms(Json encounter, Json run, FactoryData data) {
    final foes = encounter['foes'];
    if (foes is! List || !foes.any((f) => _int((f as Map)['id']) == 201 || _int(f['id']) == 666)) return encounter;
    return {
      ...encounter,
      'foes': [
        for (var k = 0; k < foes.length; k++)
          _int((foes[k] as Map)['id']) == 201
              ? {...Map<String, dynamic>.from(foes[k] as Map), 'variant': unownLetters[(followRoll(run, 2246822519 + k * 131) * unownLetters.length).floor()]}
              : _int((foes[k] as Map)['id']) == 666
                  ? {...Map<String, dynamic>.from(foes[k] as Map), 'variant': vivillonOf(data, run)}
                  : foes[k],
      ],
    };
  }

  /// Quem virou Vivillon (evoluindo) ganha o padrão da região de agora.
  static List<Json> withVivillon(List<Json> team, FactoryData data, Json run) =>
      [for (final m in team) _int(m['id']) == 666 && !m.containsKey('variant') ? {...m, 'variant': vivillonOf(data, run)} : m];

  /// O que veio com o selvagem capturado: (o item, 'held' (segura), 'bag' (Bolsa) ou 'money' (vendido), o dinheiro).
  static (String, String, int)? wildLoot(Map? foe) {
    if (foe?['held'] == true && foe?['item'] != null) return ('${foe!['item']}', 'held', 0);
    final loot = foe?['loot'];
    if (loot == null) return null;
    return wildValuables.containsKey(loot) ? ('$loot', 'money', wildValuables[loot]!) : ('$loot', 'bag', 0);
  }

  /// O nome do item segurado no motor ("Choice Band") como no jogo ('choice-band'). Igual ao site.
  static String itemSlug(Object? name) => '${name ?? ''}'.toLowerCase().replaceAll(RegExp("['’.]"), '').replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

  /// Aceita o ovo misterioso.
  /// Black City / White Forest (Black & White): em Unova, uma vez por corrida, um lugar especial pelo jogo da corrida
  /// (semente par: Black City, uma batalha de treinador forte que paga [blackMoney] vezes o dinheiro; semente ímpar: White
  /// Forest, um selvagem raro de outra região com mais chance de shiny). Igual ao site.
  static const bwFloor = 12, bwChance = 0.18, bwLevels = 3, blackMoney = 3, whiteShiny = 4;
  static String blackWhiteOf(Json run) => _int(run['seed'] ?? 0) % 2 == 0 ? 'black' : 'white';

  /// A Battle Frontier (Emerald, Platinum, HeartGold/SoulSilver): em Hoenn, Sinnoh e Johto, às vezes um treinador da rota
  /// vira um desafio de um prédio: Arcade (a roleta muda a batalha), Palace (seus Pokémon agem sozinhos), Pyramid (no
  /// escuro, e sempre acha um item) ou Pike (3 portas: cura, item ou uma batalha mais forte). Igual ao site.
  static const frontierRegions = ['Hoenn', 'Sinnoh', 'Johto'];
  static const frontierFloor = 18, frontierChance = 0.16, pikeLevels = 3;
  static const frontier = ['arcade', 'palace', 'pyramid', 'pike'];
  static const arcade = ['weak', 'strong', 'heal', 'jackpot', 'sun', 'rain', 'sand', 'snow'];
  static const pyramidItems = ['max-potion', 'revive', 'ultra-ball', 'rare-candy', 'leftovers', 'life-orb', 'focus-sash', 'bottle-cap'];
  static const _pikeOrders = [
    ['heal', 'item', 'battle'], ['heal', 'battle', 'item'], ['item', 'heal', 'battle'],
    ['item', 'battle', 'heal'], ['battle', 'heal', 'item'], ['battle', 'item', 'heal'],
  ];

  /// As três portas do Pike: uma cura, um item e uma luta, em ordem sorteada (a mesma corrida, as mesmas portas).
  static List<String> pikeDoors(Json run) => _pikeOrders[(followRoll(run, 2246822519) * _pikeOrders.length).floor()];

  /// Abre a porta [i] do Pike: cura o time, ganha um item ou enfrenta o treinador (mais forte). null se não dá.
  static Json? pikeDoor(Json run, FactoryData data, int i) {
    final pike = pendingOf(run)?['pike'] as Map?;
    if (pike == null || i < 0 || i >= 3) return null;
    final door = pikeDoors(run)[i];
    final out = {..._copy(run), 'pending': null};
    final enc = Map<String, dynamic>.from(pike['enc'] as Map);
    if (door == 'battle') {
      out['encounter'] = {...enc, 'frontier': 'pike', 'foes': [for (final f in enc['foes'] as List) {...Map<String, dynamic>.from(f as Map), 'level': _int(f['level']) + pikeLevels}]};
      return out;
    }
    if (door == 'heal') out['team'] = [for (final m in teamOf(run)) {...m, 'hp': 1}..remove('status')];
    final item = door == 'item' ? pyramidItems[(followRoll(run, 3266489917 + i) * pyramidItems.length).floor()] : null;
    if (item != null) _giveItem(out, item);
    out['pending'] = {'event': {'kind': 'pike', 'door': door, if (item != null) 'item': item}};
    return out;
  }

  /// Funfest Missions (Black 2 / White 2): na cidade, uma missão rápida com prazo: capturar funfestNeed['catch'] do tipo,
  /// derrotar funfestNeed['defeat'] do tipo ou vencer funfestNeed['trainers'] treinadores em [funfestFloors] andares.
  /// Cumprida, dinheiro e um item; passando do prazo, acaba. Uma por cidade. Igual ao site.
  static const funfestFloors = 6, funfestMoney = 700;
  static const funfestNeed = {'catch': 2, 'defeat': 4, 'trainers': 3};
  static const funfestTypes = ['normal', 'fire', 'water', 'grass', 'electric', 'bug', 'flying', 'poison', 'ground', 'rock', 'psychic', 'fighting'];
  static Json? funfestOffer(FactoryData data, Json run) {
    final town = run['town'] as Map?;
    if (town == null || town['funfest'] == true || run['funfest'] != null || run['encounter'] != null || run['pending'] != null || _inLeague(data, run)) return null;
    final kinds = funfestNeed.keys.toList();
    final kind = kinds[(_townRoll(run, 1597334677) * kinds.length).floor()];
    final type = kind == 'trainers' ? '' : funfestTypes[(_townRoll(run, 2654435761) * funfestTypes.length).floor()];
    return {'kind': kind, 'type': type, 'need': funfestNeed[kind], 'floors': funfestFloors};
  }

  static Json? acceptFunfest(Json run, FactoryData data) {
    final offer = funfestOffer(data, run);
    if (offer == null) return null;
    return {
      ..._copy(run),
      'town': {...Map<String, dynamic>.from(run['town'] as Map), 'funfest': true},
      'funfest': {'kind': offer['kind'], 'type': offer['type'], 'need': offer['need'], 'done': 0, 'until': _int(run['floor']) + funfestFloors},
    };
  }

  /// Pokémon Sombrios (Colosseum / XD): em Orre, os treinadores às vezes usam um Pokémon Sombrio (a aura roxa). Vencendo,
  /// você o rouba com a Snag Machine (ele vem para o time). Sombrio, ele não ganha XP: guarda; depois de [shadowPurify]
  /// vitórias lutando, ele é purificado e recebe todo o XP guardado. Igual ao site.
  static const shadowRegions = ['Orre'];
  static const shadowChance = 0.45;
  static const shadowPurify = 5;

  /// Pokémon Dominante (Totem, Sun/Moon): em Alola, o desafio de cada Capitão (os Kahunas não) é contra o Totem: o último
  /// Pokémon dele, [totemLevels] níveis acima, maior, com a aura ([totemBoost] a mais em tudo), e ele chama um aliado (o
  /// penúltimo do time luta junto, em dupla quando dá). Igual ao site.
  static const totemRegions = ['Alola'];
  static const kahunas = ['Hala', 'Olivia', 'Nanu', 'Hapu'];
  static const totemLevels = 2;
  static const totemBoost = 0.2;

  /// Ultra Beasts (Ultra Sun / Ultra Moon): em Alola, às vezes um Ultra Wormhole se abre no lugar do selvagem e sai uma
  /// Ultra Beast ([ultraLevels] níveis acima). Quem não tem, ganha [beastBalls] Beast Balls (5× nas Ultra Beasts, quase
  /// nada nos outros). Igual ao site.
  static const ultraBeasts = [793, 794, 795, 796, 797, 798, 799, 803, 804, 805, 806];
  static const ultraRegions = ['Alola'];
  static const ultraFloor = 15, ultraLevels = 4, beastBalls = 3;
  static const ultraChance = 0.07;

  static Json takeMysteryEgg(Json run, FactoryData data) {
    final id = mysteryEgg(data, run);
    if (id == null) return run;
    return {
      ...run,
      'town': {...Map<String, dynamic>.from(run['town'] as Map), 'egg': true},
      'eggs': [...((run['eggs'] as List?) ?? const []), {'id': id, 'left': eggBattles, 'mystery': true}],
      'gifted': _n(run, 'gifted') + 1,
    };
  }

  /// Recebe o presente k (pick: qual, quando dá para escolher). Ovo vai junto como ovo; sem vaga, vai para o PC. null se não dá.
  /// A chance de o ovo misterioso de Crystal (Odd Egg) chocar shiny (como no jogo, ~14%). Igual ao site.
  static const oddEggShiny = 0.14;
  static Json? takeGift(Json run, FactoryData data, int k, [int? pick]) {
    final g = townGifts(data, run).where((x) => x['k'] == k).firstOrNull;
    if (g == null) return null;
    final choose = g['choose'] as List?;
    final int? id = choose != null ? (choose.contains(pick) ? pick : null) : (g['id'] as num?)?.toInt();
    if (id == null) return null;
    final out = _copy(run);
    (out['town'] as Map)['gifts'] = [...(((run['town'] as Map)['gifts'] as List?) ?? const []), k];
    final rand = _dice(out);
    // O ovo misterioso de Crystal (Odd Egg): um bebê sorteado, às vezes shiny.
    if (g['odd'] is List) {
      if ((out['team'] as List).length >= teamRoom(out)) return null;
      final pool = [for (final x in g['odd'] as List) if (data.species[_int(x)] != null && _monoOk(run, data, _int(x))) _int(x)];
      final baby = pool[(rand() * pool.length).floor()];
      out['eggs'] = [...((out['eggs'] as List?) ?? const []), {'id': baby, 'left': eggBattles, 'mystery': true, if (rand() < oddEggShiny) 'shiny': true}];
      out['gifted'] = _n(run, 'gifted') + 1;
      return out;
    }
    if (g['egg'] == true) {
      if ((out['team'] as List).length >= teamRoom(out)) return null;
      out['eggs'] = [...((out['eggs'] as List?) ?? const []), {'id': id, 'left': eggBattles}];
      out['gifted'] = _n(run, 'gifted') + 1;
      return out;
    }
    final level = math.max(startLevel, foeLevelAt(_int(run['floor'])));
    final shiny = rand() < shinyChance * ((run['shinyRate'] as num?) ?? 1);
    final mon = newMon(id, level, rand, 15, shiny);
    if ((out['team'] as List).length < teamRoom(out)) {
      (out['team'] as List).add(mon);
    } else {
      final pc = pcPut(run, mon);
      if (pc == null) return null;
      out['pc'] = pc;
    }
    _addDex(out, id);
    out['gifted'] = _n(run, 'gifted') + 1;
    return out;
  }

  /// O Game Corner (Celadon, Goldenrod, Mauville, Veilstone): compra fichas, joga no caça-níqueis e troca as fichas por
  /// prêmios de lá (em Celadon, o Porygon; em Goldenrod, o Dratini; em Mauville e Veilstone, TMs). As fichas ficam com
  /// você a corrida toda. Igual ao site.
  static const cornerPack = 50, cornerPackPrice = 1000, cornerSpin = 3;
  static const cornerReels = ['7', 'BAR', '🍒', '⚡', '🔵'];

  /// As chances do caça-níqueis: (resultado, chance, fichas que paga). Na média, perde um pouco (como nos jogos).
  static const cornerPays = [('7', 0.005, 100), ('BAR', 0.02, 30), ('🍒', 0.15, 6)];
  static Map? cornerOf(FactoryData data, Json run) => run['town'] != null ? featuresOf(data, run)['corner'] as Map? : null;
  static Json? buyCoins(Json run, FactoryData data) {
    if (cornerOf(data, run) == null || _n(run, 'money') < cornerPackPrice || run['encounter'] != null || run['pending'] != null) return null;
    return {...run, 'money': _n(run, 'money') - cornerPackPrice, 'gcCoins': _n(run, 'gcCoins') + cornerPack};
  }

  static Json? spinSlots(Json run, FactoryData data) {
    if (cornerOf(data, run) == null || _n(run, 'gcCoins') < cornerSpin || run['encounter'] != null || run['pending'] != null) return null;
    final out = _copy(run);
    final rand = _dice(out);
    final r = rand();
    var acc = 0.0;
    (String, double, int)? hit;
    for (final pay in cornerPays) {
      acc += pay.$2;
      if (acc > r) {
        hit = pay;
        break;
      }
    }
    List<String> reels;
    if (hit != null) {
      reels = [hit.$1, hit.$1, hit.$1];
    } else {
      reels = [for (var i = 0; i < 3; i++) _pick(cornerReels, rand)];
      if (reels[0] == reels[1] && reels[1] == reels[2]) reels[2] = cornerReels[(cornerReels.indexOf(reels[2]) + 1) % cornerReels.length];
    }
    out['gcCoins'] = _n(run, 'gcCoins') - cornerSpin + (hit?.$3 ?? 0);
    out['slots'] = {'reels': reels, 'won': hit?.$3 ?? 0};
    return out;
  }

  /// Troca fichas pelo prêmio (um Pokémon entra no time ou vai para o PC; um TM fica na caixa de TMs).
  static Json? cornerPrize(Json run, FactoryData data, Object prize) {
    final corner = cornerOf(data, run);
    final row = ((corner?['prizes'] as List?) ?? const []).where((p) => (p as List)[0] == prize).firstOrNull as List?;
    if (row == null || _n(run, 'gcCoins') < _int(row[1]) || run['encounter'] != null || run['pending'] != null) return null;
    final out = _copy(run);
    out['gcCoins'] = _n(run, 'gcCoins') - _int(row[1]);
    if (prize is String) {
      final tms = Map<String, dynamic>.from((out['tms'] as Map?) ?? const {});
      final move = prize.substring(3);
      tms[move] = ((tms[move] as num?) ?? 0).toInt() + 1;
      return out..['tms'] = tms;
    }
    final id = _int(prize);
    final rand = _dice(out);
    final shiny = rand() < shinyChance * ((run['shinyRate'] as num?) ?? 1);
    final mon = newMon(id, math.max(startLevel, foeLevelAt(_int(run['floor'])) - 2), rand, 0, shiny);
    if ((out['team'] as List).length < teamRoom(out)) {
      (out['team'] as List).add(mon);
    } else {
      final pc = pcPut(run, mon);
      if (pc == null) return null;
      out['pc'] = pc;
    }
    _addDex(out, id);
    return out;
  }

  /// A Department Store (Celadon, Goldenrod, Veilstone): o estoque fixo de lá (pedras, vitaminas, TMs), com os preços de sempre.
  static Map? storeOf(FactoryData data, Json run) => run['town'] != null ? featuresOf(data, run)['store'] as Map? : null;
  static Json enterStore(Json run, FactoryData data) {
    final store = storeOf(data, run);
    if (store == null || run['encounter'] != null || run['pending'] != null) return run;
    return {...run, 'pending': {'shop': [...(store['stock'] as List)], 'store': store['name']}};
  }

  /// O Move Reminder e o Move Deleter das cidades (como nos jogos). O Reminder dá uma ficha de Move Reminder por cidade
  /// (em Hoenn e Sinnoh ele cobra uma Heart Scale: heartScale de dinheiro); o Deleter faz esquecer um golpe, até uma MO.
  /// Em Galar e em Paldea, todo Centro Pokémon faz os dois. Igual ao site.
  static const heartScale = 300;
  static List<String> tutorsOf(FactoryData data, Json run) {
    if (run['town'] == null) return const [];
    final r = (run['boss'] as Map?)?['region'];
    final region = r is int && r >= 0 && r < data.bosses.length ? data.bosses[r]['region'] : null;
    if (((data.routes['tutors'] as List?) ?? const []).contains(region)) return const ['deleter', 'reminder'];
    return [for (final t in (featuresOf(data, run)['tutors'] as List?) ?? const []) '$t'];
  }

  static int reminderCost(FactoryData data, Json run) => tutorsOf(data, run).contains('heart-scale') ? (heartScale * priceScale(_int(run['floor']))).round() : 0;
  static Json? townReminder(Json run, FactoryData data) {
    if (!tutorsOf(data, run).contains('reminder') || (run['town'] as Map?)?['reminded'] == true || run['encounter'] != null || run['pending'] != null) return null;
    // Com uma Heart Scale achada no caminho, ele aceita ela no lugar do dinheiro.
    final scale = reminderCost(data, run) > 0 && _int(run['scales'] ?? 0) > 0;
    final cost = scale ? 0 : reminderCost(data, run);
    if (_n(run, 'money') < cost) return null;
    final tokens = Map<String, dynamic>.from((run['tokens'] as Map?) ?? const {});
    tokens['move-reminder'] = ((tokens['move-reminder'] as num?) ?? 0).toInt() + 1;
    return {
      ...run, 'money': _n(run, 'money') - cost, if (scale) 'scales': _int(run['scales']) - 1,
      'town': {...Map<String, dynamic>.from(run['town'] as Map), 'reminded': true}, 'tokens': tokens,
    };
  }

  /// A Heart Scale dos selvagens: o Luvdisc sempre deixa uma; nas rotas de água, às vezes (scaleChance).
  static const scaleChance = 0.08;
  static const scaleBiomes = ['water', 'beach', 'underwater', 'seacave', 'lake'];
  static const scaleMon = 370;

  /// O Move Deleter: o Pokémon index esquece o golpe slot (fica com pelo menos um).
  static Json? forgetMove(Json run, FactoryData data, int index, int slot) {
    final team = teamOf(run);
    if (!tutorsOf(data, run).contains('deleter') || index < 0 || index >= team.length || run['encounter'] != null || run['pending'] != null) return null;
    final moves = (team[index]['moves'] as List?) ?? const [];
    if (moves.length < 2 || slot < 0 || slot >= moves.length) return null;
    team[index] = {...team[index], 'moves': [for (var i = 0; i < moves.length; i++) if (i != slot) moves[i]]};
    return {...run, 'team': team};
  }

  /// Os lugares raros da região de agora (cada um só aparece na região dele nos jogos).
  static List<String> rarePlacesOf(FactoryData data, Json run) {
    final region = (run['boss'] as Map?)?['region'];
    if (region is! int || region < 0 || region >= data.bosses.length) return const [];
    return [for (final id in ((data.routes['rare'] as Map?)?[data.bosses[region]['region']] as List?) ?? const []) if (rarePlaces.containsKey(id)) '$id'];
  }

  /// O lugar da água depois deste cenário (null se não tem: a caverna aquática é o fim; reach: até onde a rota vai).
  static ({String id, String name, String scene})? waterNext(Object? scene, [int reach = 3]) {
    final k = waterChain.indexWhere((w) => w.$3 == scene);
    return k >= 0 && k < math.min(waterChain.length - 1, reach) ? (id: waterChain[k + 1].$1, name: waterChain[k + 1].$2, scene: waterChain[k + 1].$3) : null;
  }

  /// O nome e o cenário de um lugar (os genéricos, os da água ou os do mapa da região).
  static ({String name, String scene}) placeInfo(FactoryData data, Json run, String id) {
    final generic = dungeons[id];
    if (generic != null) return (name: generic.name, scene: generic.scene);
    final rare = rarePlaces[id];
    if (rare != null) return (name: rare.name, scene: rare.scene);
    if (id == waterfallPlace.id) return (name: waterfallPlace.name, scene: waterfallPlace.scene);
    if (id == ferry.id) return (name: ferry.name, scene: ferry.scene);
    for (final w in waterChain) {
      if (w.$1 == id) return (name: w.$2, scene: w.$3);
    }
    final info = routeInfo(data, run);
    for (final p in [info?.side, ...?info?.towns]) {
      if (p != null && p.id == id) return (name: p.name, scene: p.scene);
    }
    return (name: id, scene: 'cave');
  }

  /// Sai do lugar (venceu o chefe ou usou a Escape Rope): volta para o andar em que entrou (na rota ou na cidade).
  static void _leavePlace(Json run, Json out) {
    final start = _int(run['dungeon']['entry'] ?? run['dungeon']['start']);
    out['back'] = routePos({...run, 'floor': start});
    out['detour'] = _n(run, 'detour') + _int(out['floor']) - start;
    out['dungeon'] = null;
  }

  static bool biomesLinked(Object? a, String b) =>
      a == null || a == b || a == 'grass' || a == 'city' || b == 'grass' || b == 'city' || biomeZones.any((z) => z.contains(a) && z.contains(b));

  /// Os lugares com batalha perto das cidades (10 andares e um chefe no fim; depois volta para a cidade). A base da
  /// equipe vilã também é um lugar desses (o vilão é o chefe dela). Igual ao site.
  static const dungeonLength = 10;

  /// As cavernas escuras (Mt. Moon, Rock Tunnel, as de gelo, lava, veneno e do mar): cada andar (B1F, B2F...) tem
  /// bifurcações. Sem Flash, você não vê o que tem em cada caminho (e o Mapa não ajuda no escuro) e acha menos caminhos;
  /// com Flash, enxerga tudo e acha um caminho a mais. Igual ao site.
  static const darkCaves = ['cave', 'icecave', 'lavacave', 'poisoncave', 'seacave'];
  static bool darkCave(Json? run) => run?['dungeon'] is Map && darkCaves.contains(run!['dungeon']['scene']);

  /// Os caminhos de um andar da caverna: o de sempre, outro diferente e, com Flash, mais um.
  static Json _caveFork(Json run, Json main, bool wildOnly, String biome) {
    final wild = {'kind': 'wild', 'biome': biome};
    final other = main['kind'] == 'wild' ? (wildOnly || followRoll(run, 1597334677) < 0.35 ? {'kind': 'event'} : {'kind': 'trainer'}) : wild;
    final options = <Json>[main, other];
    if (hasHm(run, 'flash')) {
      final extra = [{'kind': 'event'}, if (!wildOnly) {'kind': 'trainer'}, wild].where((o) => !options.any((x) => x['kind'] == o['kind'])).firstOrNull;
      if (extra != null) options.add(extra);
    }
    return {'floor': _int(run['floor']), 'biome': biome, 'options': options};
  }
  static const dungeons = <String, ({String scene, String name})>{
    'sewer': (scene: 'sewer', name: 'Esgoto'),
    'haunted': (scene: 'tower', name: 'Casa assombrada'),
    'cave': (scene: 'cave', name: 'Caverna'),
    'plant': (scene: 'plant', name: 'Usina abandonada'),
    'ruins': (scene: 'ruins', name: 'Ruínas'),
    'mine': (scene: 'crystal', name: 'Mina de cristal'),
    'temple': (scene: 'temple', name: 'Templo'),
    'icecave': (scene: 'icecave', name: 'Caverna de gelo'),
    'volcano': (scene: 'volcano', name: 'Vulcão'),
  };
  static final dungeonIds = dungeons.keys.toList();

  /// Os lugares raros (como nos jogos): às vezes aparecem numa bifurcação da rota ([rarePlaceChance]). 10 andares só de
  /// selvagens e, no fim, o lendário do lugar (dá para capturar); vencer deixa uma Master Ball. Igual ao site.
  static const rarePlaceChance = 0.05;
  static const rarePlaceReward = 'master-ball';
  static const rarePlaces = <String, ({String scene, String name, List<int> legends, bool mythic})>{
    'faraway-island': (scene: 'forest', name: 'Faraway Island', legends: [151], mythic: true),
    'navel-rock': (scene: 'mountain', name: 'Navel Rock', legends: [249, 250], mythic: false),
    'bell-tower': (scene: 'tower', name: 'Bell Tower', legends: [250], mythic: false),
    'distortion-world': (scene: 'ruins', name: 'Distortion World', legends: [487], mythic: false),
    'cerulean-cave': (scene: 'crystal', name: 'Cerulean Cave', legends: [150], mythic: false),
    'liberty-garden': (scene: 'tower', name: 'Liberty Garden', legends: [494], mythic: true),
    'sea-spirit-s-den': (scene: 'seacave', name: "Sea Spirit's Den", legends: [144, 145, 146], mythic: false),
    'ruins-of-conflict': (scene: 'ruins', name: 'Ruins of Conflict', legends: [785], mythic: false),
    'crown-shrine': (scene: 'snow', name: 'Crown Shrine', legends: [898], mythic: false),
    'grasswither-shrine': (scene: 'ruins', name: 'Grasswither Shrine', legends: [1001], mythic: false),
    'relic-forest': (scene: 'forest', name: 'Relic Forest', legends: [251], mythic: true),
    'hia-valley': (scene: 'mountain', name: 'Hia Valley', legends: [380, 381], mythic: false),
    'shiver-camp': (scene: 'snow', name: 'Shiver Camp', legends: [491], mythic: true),
    'sophian-island': (scene: 'temple', name: 'Sophian Island', legends: [250], mythic: false),
    'oni-mountain-summit': (scene: 'mountain', name: 'Oni Mountain Summit', legends: [1017], mythic: false),
    'area-zero-underdepths': (scene: 'crystal', name: 'Area Zero Underdepths', legends: [1024], mythic: false),
    'birth-island': (scene: 'ruins', name: 'Birth Island', legends: [386], mythic: true),
    'tower-of-waters': (scene: 'tower', name: 'Tower of Waters', legends: [892], mythic: false),
    'shamouti-shrine': (scene: 'temple', name: 'Shamouti Shrine', legends: [249, 144, 145, 146], mythic: false),
    'snowpoint-temple': (scene: 'temple', name: 'Snowpoint Temple', legends: [486], mythic: false),
  };
  static final rarePlaceIds = rarePlaces.keys.toList();

  /// O lendário que espera no fim do lugar raro (sempre o mesmo na corrida).
  static int? rareLegend(Json run, String place) {
    final l = rarePlaces[place]?.legends ?? const <int>[];
    return l.isEmpty ? null : l[((_int(run['seed']) & 0xFFFFFFFF) + _int(run['floor'])) % l.length];
  }

  /// O andar do lugar (0 a dungeonLength − 1; o último é o do chefe).
  static int dungeonPos(Json run) => run['dungeon'] == null ? -1 : _int(run['floor']) - _int(run['dungeon']['start']);

  /// Nos andares da cidade (fora da Liga): o Poké Mart, o Centro Pokémon, a Creche e os lugares dela; o líder no último.
  static bool townHub(FactoryData data, Json run) => run['dungeon'] == null && !_inLeague(data, run) && routePos(run) >= routeLength;

  /// Na cidade: entra no Poké Mart (o estoque dela; CONTINUAR volta para a cidade). Igual ao site.
  static Json townShop(Json run) {
    if (run['town'] == null || run['encounter'] != null || run['pending'] != null) return run;
    return {...run, 'pending': {'shop': run['town']['shop']}};
  }

  /// Na cidade: o Centro Pokémon cura o time todo, até quem desmaiou (de graça). Igual ao site.
  static Json townCenter(Json run) {
    if (run['town'] == null || run['encounter'] != null || run['pending'] != null) return run;
    return {...run, 'scene': 'center', 'team': [for (final m in teamOf(run)) {...m, 'hp': 1}], 'pending': {'center': true, 'town': true}};
  }

  /// O bioma da rota até a próxima cidade: o do tipo do ginásio; para a Liga, um fixo da região. Igual ao site.
  /// As equipes vilãs (pelo nome de quem aparece nos jogos). Enquanto o próximo chefe é um vilão, a rota é a base da
  /// equipe dele: só capangas, com os Pokémon da equipe (teamPokemon). Igual ao site.
  static const villainTeams = <String, String>{
    'Giovanni': 'rocket', 'Executiva': 'rocket', 'Executivo': 'rocket', 'Proton': 'rocket', 'Ariana': 'rocket', 'Archer': 'rocket', 'Petrel': 'rocket',
    'Archie': 'aqua', 'Shelly': 'aqua', 'Matt': 'aqua', 'Maxie': 'magma', 'Tabitha': 'magma', 'Courtney': 'magma',
    'Mars': 'galactic', 'Cyrus': 'galactic', 'Jupiter': 'galactic', 'Saturn': 'galactic', 'Kamado': 'galactic', 'N': 'plasma', 'Zinzolin': 'plasma', 'Colress': 'plasma', 'Ghetsis': 'plasma',
    'Lysandre': 'flare', 'Bryony': 'flare', 'Mable': 'flare', 'Plumeria': 'skull', 'Guzma': 'skull', 'Faba': 'aether', 'Lusamine': 'aether', 'Soliera': 'aether', 'Dulse': 'aether',
    'Giacomo': 'star', 'Ortega': 'star', 'Mela': 'star', 'Atticus': 'star', 'Eri': 'star', 'Penny': 'star', 'Aliana': 'flare', 'Celosia': 'flare', 'Xerosic': 'flare',
    'Rose': 'macro', 'Oleana': 'macro', 'Equipe Yell': 'yell',
  };
  static String villainTeam(Object? name) => villainTeams['$name'] ?? 'rocket';

  /// O plano da equipe vilã (como nos jogos, ela age em várias cidades antes da base): nas plotChapters cidades de
  /// ginásio antes da base, um capanga da equipe aparece nas bifurcações da cidade. Cada um derrotado atrapalha o
  /// plano: dá plotReward e o chefe da base vem plotLevels nível abaixo por capítulo. Igual ao site.
  static const plotChapters = 3, plotLevels = 1;
  static const plotReward = 'ultra-ball';
  static Json? villainPlot(FactoryData data, Json run) {
    if (run['boss'] == null) return null;
    final leaders = _leaders(data, run);
    final step = _int(run['boss']['step']);
    var v = -1;
    for (var k = step; k < leaders.length; k++) {
      if ((leaders[k] as Map)['kind'] == 'villain') {
        v = k;
        break;
      }
    }
    if (v < 0) return null;
    final steps = <int>[];
    for (var k = v - 1; k >= 0 && steps.length < plotChapters; k--) {
      if ((leaders[k] as Map)['kind'] == 'gym') steps.insert(0, k);
    }
    final plot = run['plot'] as Map?;
    final foiled = plot?['region'] == run['boss']['region'] ? [for (final x in (plot!['foiled'] as List?) ?? const []) _int(x)] : const <int>[];
    final chapters = [
      for (final k in steps) {'step': k, 'city': (leaders[k] as Map)['city'], 'foiled': foiled.contains(k), 'past': k < step},
    ];
    final now = chapters.indexWhere((c) => c['step'] == step && c['foiled'] != true);
    return {
      'team': villainTeam((leaders[v] as Map)['name']),
      'boss': (leaders[v] as Map)['name'],
      'base': (leaders[v] as Map)['city'],
      'chapters': chapters,
      'foiled': foiled.length,
      'chapter': now >= 0 ? now + 1 : null,
    };
  }

  /// Os Pokémon dos capangas de cada equipe (os evoluídos só a partir do nível em que evoluem).
  static const teamPokemon = <String, List<int>>{
    'rocket': [19, 20, 23, 24, 41, 42, 109, 110, 88, 89, 52, 53, 96, 97, 198, 228, 229],
    'aqua': [318, 319, 261, 262, 72, 73, 41, 42, 320, 340],
    'magma': [322, 323, 261, 262, 218, 219, 41, 42, 324, 74, 75],
    'galactic': [431, 432, 434, 435, 41, 42, 169, 198, 436, 437],
    'plasma': [509, 510, 504, 505, 551, 552, 559, 560, 519, 520, 524],
    'flare': [667, 668, 659, 660, 686, 687, 228, 229, 674],
    'skull': [757, 758, 451, 452, 41, 42, 88, 89, 742, 743],
    'aether': [79, 80, 96, 97, 436, 437, 137, 233, 122],
    'star': [198, 430, 41, 42, 559, 560, 434, 435, 109, 110, 966],
    // Equipe Yell (Galar): os de Sombrio que torcem pela Marnie (as formas de Galar de Zigzagoon e Linoone).
    'yell': [10174, 10175, 827, 828, 509, 510, 559, 560, 261, 262],
    // Macro Cosmos (Rose Tower): os de Aço da empresa.
    'macro': [599, 600, 624, 625, 598, 878, 879, 436, 437],
  };

  /// O tipo do líder de ginásio (o que mais aparece no time dele): o ginásio dele tem o cenário desse tipo.
  static String leaderType(FactoryData data, Map boss) {
    final count = <String, int>{};
    for (final id in (boss['team'] as List?) ?? const []) {
      for (final t in (data.speciesOf(_int(id))?.elementAtOrNull(4) as List?) ?? const []) {
        count['$t'] = (count['$t'] ?? 0) + 1;
      }
    }
    final keys = count.keys.toList();
    final order = [for (var i = 0; i < keys.length; i++) i]..sort((a, b) {
        final d = count[keys[b]]!.compareTo(count[keys[a]]!);
        return d != 0 ? d : a.compareTo(b);
      });
    return order.isEmpty ? 'normal' : keys[order.first];
  }

  /// O cenário da luta com o chefe: o líder no ginásio do tipo dele, a Elite dos Quatro na Liga, o Campeão na sala dele (uma
  /// por região) e o vilão na base da equipe. Igual ao site.
  /// O tipo da Elite dos Quatro quando o time empata ou engana (a Lorelei é de Gelo, a Agatha de Fantasma, o Lance de Dragão).
  static const eliteTypes = {'Lorelei': 'ice', 'Agatha': 'ghost', 'Lance': 'dragon'};

  static String bossScene(FactoryData data, Map? boss, [String fallback = 'grass']) {
    if (boss == null) return fallback;
    switch (boss['kind']) {
      case 'gym':
        final full = data.bosses.expand((g) => g['leaders'] as List).cast<Map>().where((l) => l['id'] == boss['id']).firstOrNull;
        return 'gym-${full != null ? leaderType(data, full) : 'normal'}';
      case 'champion':
        final region = '${boss['region'] ?? ''}'.toLowerCase();
        return championArenas[region] ?? 'champion-$region';
      // A sala de cada membro da Elite dos Quatro, no tipo dele (como nos jogos). Igual ao site.
      case 'elite':
        final full = data.bosses.expand((g) => g['leaders'] as List).cast<Map>().where((l) => l['id'] == boss['id']).firstOrNull;
        return full != null ? 'elite-${eliteTypes[full['name']] ?? leaderType(data, full)}' : 'league';
      case 'villain':
        return 'base-${villainTeam(boss['name'])}';
    }
    return fallback;
  }

  static String routeBiome(FactoryData data, Json run) {
    // Dentro de um lugar (esgoto, casa assombrada, base da equipe vilã...): o cenário dele.
    if (run['dungeon'] != null) return '${run['dungeon']['scene']}';
    // A rota do jogo (o mapa da região, tool/factory_routes.py).
    final info = routeInfo(data, run);
    if (info != null) return info.biome == 'water' && routePos(run) < shore ? 'beach' : info.biome;
    final boss = targetOf(data, run);
    if (boss['kind'] == 'gym') {
      final count = <String, int>{};
      for (final id in boss['team'] as List) {
        for (final t in (data.speciesOf(_int(id))?.elementAtOrNull(4) as List?) ?? const []) {
          count['$t'] = (count['$t'] ?? 0) + 1;
        }
      }
      final keys = count.keys.toList();
      // Ordenação estável (como a do site).
      final order = [for (var i = 0; i < keys.length; i++) i]..sort((a, b) {
          final d = count[keys[b]]!.compareTo(count[keys[a]]!);
          return d != 0 ? d : a.compareTo(b);
        });
      // Um dos lugares do tipo, o mesmo na rota inteira (pela semente e o começo da rota), que se ligue ao da rota anterior.
      final all = order.isEmpty ? null : _typeBiomes[keys[order.first]];
      final linked = all?.where((b) => biomesLinked(run['prevBiome'], b)).toList();
      final list = linked != null && linked.isNotEmpty ? linked : all;
      if (list != null) return list[(_imul((run['leg'] as num?)?.toInt() ?? 1, 2654435761) ^ _int(run['seed'])) % list.length];
    }
    return biomeIds[(_int(run['boss']['region']) * 7 + _int(boss['step']) * 3) % biomeIds.length];
  }

  /// Os pontos do mapa (o peso de cada um nas bifurcações). O Centro Pokémon é raro.
  /// Os eventos do andar: todo andar da rota e da cidade sorteia [floorEventCount] caminhos diferentes, cada um com a sua
  /// raridade (comum, raro, épico e lendário) e o seu peso (quanto maior, mais aparece). Na cidade, o Poké Mart, o Centro
  /// Pokémon e a Creche (onde tem) também são eventos: aparecem bastante, mas não sempre. Na rota, o comerciante
  /// ambulante e quem cura (o Centro da rota) são raros. Igual ao site.
  static const floorEventCount = 3;

  /// A chance de, no fim de uma vitória, alguém curar o time todo.
  static const luckyHeal = 0.01;
  static const rarities = ['common', 'rare', 'epic', 'legendary'];
  /// A chance de cada caminho do andar ser de cada raridade (o Comum é o resto: 64%).
  static const rarityOdds = {'rare': 0.25, 'epic': 0.1, 'legendary': 0.01};

  /// Os eventos de cada lugar: (tipo, peso dentro da raridade, raridade). Primeiro o caminho sorteia a raridade
  /// ([rarityOdds]); depois, dentro dela, o evento pelo peso (os pesos de uma raridade são divididos entre os que dão
  /// para aparecer ali). Igual ao site.
  static const routeEvents = <(String, double, String)>[
    // COMUM (64%)
    ('wild', 40, 'common'), ('trainer', 35, 'common'), ('event', 20, 'common'),
    ('act:fish', 10, 'common'), ('act:headbutt', 10, 'common'),
    // RARO (25%)
    ('ace', 30, 'rare'), ('trade', 15, 'rare'), ('merchant', 15, 'rare'), ('chain:lost', 15, 'rare'),
    ('center', 10, 'rare'), ('mart', 10, 'rare'), ('act:honey', 10, 'rare'), ('act:berry', 10, 'rare'), ('act:radar', 10, 'rare'),
    ('act:camp', 10, 'rare'), ('act:bike', 10, 'rare'), ('act:cut', 10, 'rare'), ('act:smash', 10, 'rare'), ('act:strength', 10, 'rare'),
    // ÉPICO (10%)
    ('chain:tracks', 30, 'epic'), ('daycare', 25, 'epic'), ('chain:treasure', 20, 'epic'),
    // LENDÁRIO (1%): Mega e Gigantamax 50, o lendário 25, o mítico 10
    ('boss:mega', 50, 'legendary'), ('boss:gmax', 50, 'legendary'), ('boss:legend', 25, 'legendary'), ('boss:mythic', 10, 'legendary'),
  ];
  static const cityEvents = <(String, double, String)>[
    // COMUM (64%)
    ('mart', 30, 'common'), ('center', 30, 'common'), ('trainer', 25, 'common'), ('wild', 10, 'common'), ('event', 10, 'common'),
    // RARO (25%) — os lugares só onde existem
    ('ace', 25, 'rare'), ('daycare', 20, 'rare'), ('trade', 15, 'rare'), ('merchant', 15, 'rare'),
    ('visit:trade', 15, 'rare'), ('visit:store', 15, 'rare'), ('visit:corner', 15, 'rare'), ('visit:tutor', 15, 'rare'), ('visit:funfest', 15, 'rare'),
    // ÉPICO (10%)
    ('chain:tourney', 40, 'epic'), ('visit:contest', 30, 'epic'), ('visit:egg', 30, 'epic'),
  ];

  /// A raridade de cada caminho (os especiais: o lendário e a missão são lendários; o reide e o Grotto, épicos).
  static String rarityOf(Map? node) {
    if (node?['rarity'] != null) return '${node!['rarity']}';
    if (node?['chain'] != null) return chains[node!['chain']]?.rarity ?? 'epic';
    if (node?['legend'] != null || node?['quest'] == true || node?['mythic'] == true) return 'legendary';
    final kind = node?['kind'];
    if (node?['pick'] != null) return 'legendary';
    if (node?['raid'] != null || kind == 'grotto' || kind == 'safari' || kind == 'rematch' || node?['roam'] != null || kind == 'wildboss') return 'epic';
    if (kind == 'clue' || node?['call'] != null || kind == 'dungeon' || node?['plot'] != null) return 'rare';
    return routeEvents.where((e) => e.$1 == kind).firstOrNull?.$3 ?? 'common';
  }

  /// O Poké Mart e o Centro da cidade, e o vendedor, o comerciante e a cura da rota: aparecem quantas vezes sair no
  /// sorteio, mas só dá para usar uma vez em cada cidade (ou rota); usado, não aparece mais nela. Igual ao site.
  static const onceEvents = ['mart', 'center', 'merchant'];
  static String _usedKey(Json run, bool city) => '${legOf(run)}:${city ? 'city' : 'route'}';

  /// Os eventos de uma vez só já usados aqui (nesta cidade ou nesta rota).
  static List usedHere(Json run, bool city) => (run['used'] as Map?)?['key'] == _usedKey(run, city) ? (run['used']['kinds'] as List) : const [];

  /// Sorteia os eventos do andar (sem repetir o tipo): sempre 3. Nos 2 primeiros andares, selvagem, treinador e evento.
  /// As ações da rota como eventos (o que antes ficava no botão AÇÕES): pescar, sacudir a árvore, o mel, o vaso de
  /// frutas, o Poké Radar, o acampamento, a bicicleta, Cut, Rock Smash, Strength e virar a tela (o Inkay). Só entram no
  /// sorteio quando dá para fazer ali. Igual ao site.
  static const routeActs = ['fish', 'headbutt', 'flip', 'honey', 'berry', 'radar', 'camp', 'bike', 'cut', 'smash', 'strength'];

  /// A ação dá para fazer aqui (neste andar da rota)?
  static bool actHere(Json run, FactoryData data, String act, String biome) {
    Json p() => {
          ..._copy(run), 'encounter': null, 'pending': null,
          'route': {'floor': run['floor'], 'biome': biome, 'options': [{'kind': 'trainer'}, {'kind': 'trainer'}]},
        };
    switch (act) {
      case 'fish':
        return fishPath(p(), data) != null;
      case 'headbutt':
        return headbuttPath(p()) != null;
      case 'flip':
        return run['flip'] != true && flipWaiting(data, run);
      case 'honey':
        return slatherHoney(p()) != null || honeyPath(p()) != null;
      case 'berry':
        return plantBerry(p(), data) != null || (berryReady(run) && harvestBerry(p()) != null);
      case 'radar':
        return radarPath(p()) != null;
      case 'camp':
        return campMeal(p(), 'curry') != null || campMeal(p(), 'sandwich') != null;
      case 'bike':
        return bikePath(p(), data) != null;
      case 'cut':
        return cutPath(p()) != null;
      case 'smash':
        return smashPath(p()) != null;
      case 'strength':
        return strengthPath(p()) != null;
    }
    return false;
  }

  /// Os lugares da cidade como eventos (antes no botão AÇÕES): a troca do morador, a Department Store, o Game Corner, a
  /// casa do tutor (Move Deleter e Reminder), a Funfest, o concurso e o ovo misterioso. Os presentes da cidade e o
  /// laboratório (com um fóssil) não entram no sorteio: aparecem sempre, como um caminho a mais. Igual ao site.
  static const cityVisits = ['trade', 'store', 'corner', 'tutor', 'funfest', 'contest', 'egg', 'gift', 'fossil'];
  static bool visitHere(Json run, FactoryData data, String place) {
    final p = {..._copy(run), 'encounter': null, 'pending': null};
    final trade = (run['town'] as Map?)?['trade'] as Map?;
    switch (place) {
      case 'trade':
        return trade != null && trade['done'] != true;
      case 'store':
        return storeOf(data, p) != null;
      case 'corner':
        return cornerOf(data, p) != null;
      case 'tutor':
        return tutorsOf(data, p).isNotEmpty;
      case 'funfest':
        return funfestOffer(data, p) != null;
      case 'contest':
        return contestOpen(p);
      case 'egg':
        return mysteryEgg(data, p) != null;
      case 'gift':
        return townGifts(data, p).isNotEmpty;
      case 'fossil':
        return fossilReady(data, p) != null;
    }
    return false;
  }

  /// Os presentes da cidade e o laboratório (com fóssil): sempre um caminho a mais na cidade, até serem usados.
  static List<Json> _cityExtras(Json run, FactoryData data) =>
      [for (final place in ['gift', 'fossil']) if (visitHere(run, data, place)) {'kind': 'visit', 'place': place, 'rarity': 'epic'}];

  /// O lugar da cidade em que você está (o evento do andar): o que dá para fazer nele.
  static String? visitOf(Json run) => run['visiting'] as String?;

  /// Sai do lugar da cidade: o andar conta e vem o próximo.
  static Json? leaveVisit(Json run, FactoryData data) {
    if (run['visiting'] == null || run['encounter'] != null || run['pending'] != null) return null;
    return nextFloor({..._copy(run), 'floor': _int(run['floor']) + 1, 'visiting': null}, data);
  }

  /// O básico do andar: nos 2 primeiros andares, só eles; e completam os 3 caminhos quando falta evento. Igual ao site.
  static const basicEvents = ['wild', 'trainer', 'event'];
  static List<Json> _floorEvents(Json run, FactoryData data, double Function() rand, bool city, String biome) {
    final early = _int(run['floor']) <= 2;
    // Intimidate em quem vai na frente: os selvagens fogem mais (aparecem menos).
    final scared = intimidate.contains(_leadOf(run)?['id']);
    final pool = [
      for (final e in city ? cityEvents : routeEvents)
        if ((!early || basicEvents.contains(e.$1)) && (e.$1 != 'daycare' || !city || daycareHere(data, run)) && !usedHere(run, city).contains(e.$1) && (e.$1 != 'chain:tourney' || !((run['tourneys'] as List?) ?? const []).contains(run['boss']?['region'])) &&
            (!e.$1.startsWith('act:') || actHere(run, data, e.$1.substring(4), biome)) &&
            (!e.$1.startsWith('visit:') || visitHere(run, data, e.$1.substring(6))))
          (e.$1, e.$1 == 'wild' && scared ? e.$2 / 2 : e.$2, e.$3),
      // A história do jogo (só na cidade dela): épica.
      if (city && !early)
        for (final id in storiesHere(data, run)) ('chain:$id', storyWeight, 'epic'),
    ];
    final options = <Json>[];
    String keyOf(Json o) => o['chain'] != null
        ? 'chain:${o['chain']}'
        : o['pick'] != null
            ? 'boss:${o['pick']}'
            : o['act'] != null
                ? 'act:${o['act']}'
                : o['place'] != null
                    ? 'visit:${o['place']}'
                    : '${o['kind']}';
    while (options.length < floorEventCount) {
      final left = [for (final e in pool) if (!options.any((o) => keyOf(o) == e.$1)) e];
      if (left.isEmpty) break;
      // Primeiro a raridade do caminho (Lendário 1%, Épico 10%, Raro 25%, Comum o resto); sem nenhum dela aqui, a de baixo.
      final tierRoll = rand();
      final want = tierRoll < rarityOdds['legendary']!
          ? 3
          : tierRoll < rarityOdds['legendary']! + rarityOdds['epic']!
              ? 2
              : tierRoll < rarityOdds['legendary']! + rarityOdds['epic']! + rarityOdds['rare']!
                  ? 1
                  : 0;
      var tier = <(String, double, String)>[];
      for (var k = want; k >= 0 && tier.isEmpty; k--) {
        tier = [for (final e in left) if (e.$3 == rarities[k]) e];
      }
      if (tier.isEmpty) tier = left;
      // Dentro da raridade, o peso de cada um.
      var roll = rand() * tier.fold<double>(0.0, (sum, e) => sum + e.$2);
      var pick = tier.last;
      for (final e in tier) {
        roll -= e.$2;
        if (roll < 0) {
          pick = e;
          break;
        }
      }
      final kind = pick.$1;
      options.add(kind == 'wild'
          ? {'kind': kind, 'biome': biome, 'rarity': pick.$3}
          : kind.startsWith('chain:')
              ? {'kind': 'chain', 'chain': kind.substring(6), 'rarity': pick.$3}
              : kind.startsWith('boss:')
                  ? {'kind': 'wildboss', 'pick': kind.substring(5), 'rarity': pick.$3}
                  : kind.startsWith('act:')
                      ? {'kind': 'act', 'act': kind.substring(4), 'rarity': pick.$3}
                      : kind.startsWith('visit:')
                          ? {'kind': 'visit', 'place': kind.substring(6), 'rarity': pick.$3}
                          : {'kind': kind, 'rarity': pick.$3});
    }
    // Sempre 3 caminhos: faltando (usou os de uso único...), completa com selvagem, treinador e evento.
    for (final kind in basicEvents) {
      if (options.length >= floorEventCount) break;
      if (!options.any((o) => o['kind'] == kind)) options.add({'kind': kind, if (kind == 'wild') 'biome': biome, 'rarity': 'common'});
    }
    // A carta misteriosa: às vezes um dos caminhos vem virado (só dá para saber o que é escolhendo).
    if (!early && options.length >= floorEventCount && followRoll(run, 2971215073) < mysteryCard) {
      final k = (followRoll(run, 1103515245) * options.length).floor();
      options[k] = {...options[k], 'mystery': true};
    }
    return options;
  }

  /// A chance de um andar ter a carta misteriosa (um caminho virado). Igual ao site.
  static const mysteryCard = 0.12;

  /// Os eventos em cadeia: um leva ao outro (a cada passo, uma escolha) até acabar; alguns passos são batalhas (vencendo,
  /// a cadeia continua). Cada um tem a sua raridade. O andar conta uma vez só. Igual ao site.
  /// lost: o Pokémon fugido de um treinador; tracks: pegadas misteriosas; treasure: o mapa do tesouro; tourney: o torneio
  /// relâmpago da cidade (até [tourneyRounds] lutas seguidas, sem curar).
  static const chains = <String, ({String rarity, String icon})>{
    'lost': (rarity: 'rare', icon: '🐾'),
    'tracks': (rarity: 'epic', icon: '👣'),
    'treasure': (rarity: 'legendary', icon: '🗺️'),
    'tourney': (rarity: 'epic', icon: '🏆'),
    'gyarados': (rarity: 'epic', icon: '🔴'),
    'kimono': (rarity: 'epic', icon: '👘'),
    'weather': (rarity: 'epic', icon: '🌦️'),
    'lysandre': (rarity: 'epic', icon: '🔥'),
    'silph': (rarity: 'epic', icon: '🚀'),
    'galactic': (rarity: 'epic', icon: '🌌'),
    'plasma': (rarity: 'epic', icon: '⚪'),
    'wormhole': (rarity: 'epic', icon: '🌀'),
    'darkest': (rarity: 'epic', icon: '🌑'),
    'areazero': (rarity: 'epic', icon: '🕳️'),
    'preserve': (rarity: 'epic', icon: '✈️'),
  };

  /// As cadeias da história de cada jogo (uma vez por corrida, só naquela cidade e naqueles jogos): algumas lutas
  /// seguidas (rounds; foes: quem cada treinador usa, wild: selvagens) e, no fim, o lendário (legend; shiny: sempre
  /// shiny), um Pokémon de presente (gift) ou um tesouro grande (big). Igual ao site.
  static const storyChains = <String, ({List<String> games, String city, int rounds, List<int>? wild, List<int>? foes, List<int>? legend, bool shiny, int? gift, bool big})>{
    'gyarados': (games: ['Gold/Silver', 'Crystal', 'HeartGold/SoulSilver'], city: 'Mahogany Town', rounds: 1, wild: [129], foes: null, legend: [130], shiny: true, gift: null, big: false),
    'kimono': (games: ['HeartGold/SoulSilver'], city: 'Ecruteak City', rounds: 5, wild: null, foes: [134, 135, 136, 196, 197], legend: [249, 250], shiny: false, gift: null, big: false),
    'weather': (games: ['Ruby/Sapphire', 'Emerald', 'Omega Ruby/Alpha Sapphire'], city: 'Fortree City', rounds: 2, wild: null, foes: null, legend: null, shiny: false, gift: 351, big: false),
    'lysandre': (games: ['X/Y'], city: 'Lumiose City', rounds: 3, wild: null, foes: null, legend: null, shiny: false, gift: null, big: true),
    'silph': (games: ['Red/Blue', 'Yellow', 'FireRed/LeafGreen'], city: 'Saffron City', rounds: 3, wild: null, foes: null, legend: null, shiny: false, gift: null, big: true),
    'galactic': (games: ['Diamond/Pearl', 'Platinum', 'Brilliant Diamond/Shining Pearl'], city: 'Veilstone City', rounds: 3, wild: null, foes: null, legend: [480, 481, 482], shiny: false, gift: null, big: false),
    'plasma': (games: ['Black/White'], city: 'Opelucid City', rounds: 3, wild: null, foes: null, legend: [643, 644], shiny: false, gift: null, big: false),
    'wormhole': (games: ['Sun/Moon', 'Ultra Sun/Ultra Moon'], city: 'Hokulani Observatory', rounds: 2, wild: null, foes: null, legend: [793, 794, 795, 796, 797, 798, 799], shiny: false, gift: null, big: false),
    'darkest': (games: ['Sword/Shield'], city: 'Hammerlocke', rounds: 2, wild: null, foes: null, legend: [890], shiny: false, gift: null, big: false),
    'areazero': (games: ['Scarlet/Violet'], city: 'Glaseado', rounds: 3, wild: [984, 990, 986, 992, 985, 991], foes: null, legend: [1007, 1008], shiny: false, gift: null, big: false),
    'preserve': (games: ['Black 2/White 2'], city: 'Mistralton City', rounds: 1, wild: [610], foes: null, legend: [612], shiny: true, gift: null, big: false),
  };

  /// O peso da história do jogo entre os épicos da cidade (o torneio é 40).
  static const storyWeight = 60.0;

  /// O que tem nesta cidade e o que você já usou ([o que, usado]): o Poké Mart e o Centro (uso único), o presente, a troca
  /// do morador, a loja de departamentos, o Game Corner, a casa do tutor e a história do jogo. Para o mapa. Igual ao site.
  static List<(String, bool)> cityChecklist(FactoryData data, Json run) {
    if (run['boss'] == null) return const [];
    final f = featuresOf(data, run);
    final used = usedHere(run, true);
    final town = run['town'] as Map?;
    final out = <(String, bool)>[('mart', used.contains('mart')), ('center', used.contains('center'))];
    final gifts = (f['gifts'] as List?) ?? const [];
    if (gifts.isNotEmpty) out.add(('gift', ((town?['gifts'] as List?) ?? const []).length >= gifts.length));
    if (f['trade'] != null) out.add(('trade', (town?['trade'] as Map?)?['done'] == true));
    if (storeOf(data, run) != null) out.add(('store', false));
    if (cornerOf(data, run) != null) out.add(('corner', false));
    if (tutorsOf(data, run).isNotEmpty) out.add(('tutor', false));
    final boss = bossOf(data, run);
    final done = (run['stories'] as List?) ?? const [];
    for (final e in storyChains.entries) {
      if (e.value.games.contains(boss['game']) && e.value.city == boss['city']) out.add(('story:${e.key}', done.contains(e.key)));
    }
    return out;
  }

  /// As cadeias da história que dão para aparecer aqui (na cidade certa do jogo certo, ainda não feitas na corrida).
  static List<String> storiesHere(FactoryData data, Json run) {
    if (run['boss'] == null) return const [];
    final boss = bossOf(data, run);
    final done = (run['stories'] as List?) ?? const [];
    return [for (final e in storyChains.entries) if (e.value.games.contains(boss['game']) && boss['city'] == e.value.city && !done.contains(e.key)) e.key];
  }
  static const tourneyRounds = 3;
  static const treasureSmall = ['rare-candy', 'bottle-cap', 'max-potion', 'revive', 'ultra-ball'];
  static const treasureBig = ['master-ball', 'ability-patch', 'life-orb', 'leftovers', 'focus-sash'];
  static const _chainAsk = {
    'lost': ['help', 'leave'], 'tracks': ['follow', 'leave'], 'treasure': ['follow', 'leave'], 'tourney': ['enter', 'leave'],
    'gyarados': ['follow', 'leave'], 'kimono': ['enter', 'leave'], 'weather': ['enter', 'leave'], 'lysandre': ['enter', 'leave'],
    'silph': ['enter', 'leave'], 'galactic': ['enter', 'leave'], 'plasma': ['enter', 'leave'], 'wormhole': ['enter', 'leave'],
    'darkest': ['enter', 'leave'], 'areazero': ['enter', 'leave'], 'preserve': ['enter', 'leave'],
  };
  static const _chainOptions = {
    'den': ['enter', 'leave'], 'dig': ['dig', 'leave'], 'deeper': ['dig', 'leave'], 'thanks': ['spar', 'leave'], 'round': ['continue', 'stop'],
    'gauntlet': ['continue', 'stop'], 'finale': ['enter', 'leave'],
  };

  /// O passo da cadeia (o que aparece e as escolhas).
  static Json chainStep(Json run, String id, String step, [Json extra = const {}]) =>
      {'id': id, 'step': step, 'options': step == 'ask' ? _chainAsk[id] : _chainOptions[step], ...extra};

  /// A batalha de um passo da cadeia (o selvagem, o forte, o guardião ou o treinador).
  static void _chainBattle(Json out, FactoryData data, double Function() rand, String kind, [int levels = 0]) {
    final biome = '${out['route']?['biome'] ?? out['scene'] ?? 'grass'}';
    final node = kind == 'trainer'
        ? <String, dynamic>{'kind': 'trainer', 'biome': biome}
        : <String, dynamic>{'kind': kind == 'boss' ? 'wildboss' : 'wild', 'biome': biome, if (kind == 'rare') 'rare': true, 'shiny': (out['shinyRate'] as num?) ?? 1};
    var enc = regionalEncounter(data, out, encounterFor(data, _int(out['floor']) + levels, rand, null, kind == 'boss', node));
    if (kind == 'ha') {
      final f = Map<String, dynamic>.from((enc['foes'] as List).first as Map);
      enc = {...enc, 'horde': false, 'foes': [{...f, 'ha': true, 'minIv': math.max(_int(f['minIv'] ?? 0), grottoIvs)}]};
    }
    if (levels != 0 && kind == 'trainer') {
      enc = {...enc, 'foes': [for (final f in enc['foes'] as List) {...Map<String, dynamic>.from(f as Map), 'level': _int(f['level']) + levels}]};
    }
    out['encounter'] = {...enc, 'chain': true, 'scene': shownScene(out, '${out['scene'] ?? biome}', data)};
  }

  /// Acaba a cadeia: o prêmio (o andar conta, se ainda não contou).
  static Json _chainEnd(Json out, Json info) {
    if ((out['saga'] as Map?)?['paid'] != true) out['floor'] = _int(out['floor']) + 1;
    out['saga'] = null;
    if (info['item'] != null) _giveItem(out, '${info['item']}');
    if (info['money'] != null) out['money'] = _int(out['money']) + _int(info['money']);
    out['pending'] = {'event': {'kind': 'chain', ...info}};
    return out;
  }

  /// Escolhe a opção k do passo da cadeia. null se não dá.
  static Json? resolveChain(Json run, FactoryData data, int k) => _countShiny(run, _chainChoice(run, data, k));
  static Json? _chainChoice(Json run, FactoryData data, int k) {
    final step = pendingOf(run)?['chain'] as Map?;
    final options = (step?['options'] as List?) ?? const [];
    if (step == null || k < 0 || k >= options.length || run['saga'] == null) return null;
    final option = options[k];
    final out = {..._copy(run), 'pending': null, 'saga': Map<String, dynamic>.from(run['saga'] as Map)};
    final rand = _dice(out);
    final id = '${step['id']}';
    final at = step['step'];
    final chain = out['saga'] as Map;
    if (option == 'leave' || option == 'stop') return _chainEnd(out, {'id': id, 'end': option == 'stop' ? 'stopped' : 'left'});
    if (id == 'lost' && at == 'ask') {
      _chainBattle(out, data, rand, 'wild');
      chain['next'] = 'thanks';
      return out;
    }
    if (id == 'lost' && at == 'thanks') {
      _chainBattle(out, data, rand, 'trainer', 2);
      chain['next'] = 'spar';
      return out;
    }
    if (id == 'tracks' && at == 'ask') {
      if (followRoll(out, 1013904223) < 0.5) {
        out['pending'] = {'chain': chainStep(out, id, 'den')};
        return out;
      }
      _chainBattle(out, data, rand, 'rare');
      chain['next'] = 'done';
      return out;
    }
    if (id == 'tracks' && at == 'den') {
      if (followRoll(out, 2654435769) < 0.5) {
        _chainBattle(out, data, rand, 'ha');
        chain['next'] = 'done';
        return out;
      }
      // O ninho: um ovo (com vaga no time) ou, sem vaga, um Rare Candy.
      final pool = [for (final x in mysteryEggs) if (data.species.containsKey(x)) x];
      if (teamOf(run).length < teamRoom(run) && pool.isNotEmpty) {
        final egg = _pick(pool, rand);
        out['eggs'] = [...((run['eggs'] as List?) ?? const []), {'id': egg, 'left': eggBattles, 'mystery': true}];
        return _chainEnd(out, {'id': id, 'end': 'nest', 'egg': egg});
      }
      return _chainEnd(out, {'id': id, 'end': 'nest', 'item': 'rare-candy'});
    }
    if (id == 'treasure' && at == 'ask') {
      out['pending'] = {'chain': chainStep(out, id, 'dig')};
      return out;
    }
    if (id == 'treasure' && at == 'dig') {
      final r = followRoll(out, 3624372251);
      if (r < 0.4) return _chainEnd(out, {'id': id, 'end': 'treasure', 'item': _pick(treasureSmall, rand)});
      if (r < 0.75) {
        _chainBattle(out, data, rand, 'boss', 3);
        chain['next'] = 'chest';
        return out;
      }
      out['pending'] = {'chain': chainStep(out, id, 'deeper')};
      return out;
    }
    if (id == 'treasure' && at == 'deeper') return _chainEnd(out, {'id': id, 'end': 'bigTreasure', 'item': _pick(treasureBig, rand)});
    // A história: as lutas seguidas e, no fim, o lendário.
    final story = storyChains[id];
    if (story != null && at == 'finale') {
      final legends = story.legend!;
      final legend = legends[(followRoll(out, 2246822519) * legends.length).floor()];
      final biome = '${out['route']?['biome'] ?? out['scene'] ?? 'grass'}';
      final enc = encounterFor(data, _int(out['floor']) + 3, rand, null, true, {'kind': 'wildboss', 'legend': legend, 'biome': biome, if (story.shiny) 'forceShiny': true, 'shiny': (out['shinyRate'] as num?) ?? 1});
      out['encounter'] = {...enc, 'chain': true, 'scene': shownScene(out, '${out['scene'] ?? biome}', data)};
      chain['next'] = 'finale';
      return out;
    }
    if (story != null) {
      final round = _int((run['saga'] as Map)['round'] ?? 0) + 1;
      _chainBattle(out, data, rand, story.wild != null ? 'wild' : 'trainer', 2 * (round - 1));
      // Quem cada um usa (as Eeveelutions das Kimono Girls, os Magikarp do Lake of Rage).
      final pool = story.wild ?? story.foes;
      if (pool != null) {
        final enc = out['encounter'] as Map;
        out['encounter'] = {...enc, 'horde': false, 'foes': [{...Map<String, dynamic>.from((enc['foes'] as List).first as Map), 'id': pool[(round - 1) % pool.length]}]};
      }
      chain['round'] = round;
      chain['next'] = 'story';
      return out;
    }
    if (id == 'tourney') {
      final round = _int((run['saga'] as Map)['round'] ?? 0) + 1;
      _chainBattle(out, data, rand, 'trainer', 2 * (round - 1));
      chain['round'] = round;
      chain['next'] = 'round';
      return out;
    }
    return null;
  }

  /// Depois da vitória num passo da cadeia: o próximo passo ou o fim (com o prêmio).
  static ({Json? step, Json? end})? _chainAfterWin(Json out, FactoryData data, double Function() rand, bool fled) {
    final chain = out['saga'] as Map?;
    out['saga'] = null;
    if (fled || chain == null) return null;
    final id = '${chain['id']}';
    final paid = {...Map<String, dynamic>.from(chain), 'paid': true};
    ({Json? step, Json? end}) end(Json info) {
      if (info['item'] != null) _giveItem(out, '${info['item']}');
      if (info['money'] != null) out['money'] = _int(out['money']) + _int(info['money']);
      return (step: null, end: {'id': id, ...info});
    }

    if (chain['next'] == 'thanks') {
      final item = _pick(aceRewards, rand);
      _giveItem(out, item);
      // Às vezes, o treinador quer uma batalha amistosa para agradecer.
      if (followRoll(out, 1597334677) < 0.4) {
        out['saga'] = paid;
        return (step: chainStep(out, id, 'thanks', {'item': item}), end: null);
      }
      return (step: null, end: {'id': id, 'end': 'found', 'item': item});
    }
    if (chain['next'] == 'spar') return end({'end': 'spar', 'money': (150 * priceScale(_int(out['floor']))).round()});
    if (chain['next'] == 'chest') return end({'end': 'bigTreasure', 'item': _pick(treasureBig, rand)});
    final story = storyChains[id];
    if (chain['next'] == 'finale') return end({'end': id});
    if (chain['next'] == 'story' && story != null) {
      final round = _int(chain['round'] ?? 1);
      final money = (120 * round * priceScale(_int(out['floor']))).round();
      out['money'] = _int(out['money']) + money;
      if (round < story.rounds) {
        out['saga'] = paid;
        return (step: chainStep(out, id, 'gauntlet', {'round': round, 'money': money}), end: null);
      }
      if (story.legend != null) {
        out['saga'] = paid;
        return (step: chainStep(out, id, 'finale'), end: null);
      }
      if (story.gift != null) {
        final gift = story.gift!;
        final shiny = rand() < shinyChance * ((out['shinyRate'] as num?) ?? 1);
        final mon = newMon(gift, math.max(startLevel, foeLevelAt(_int(out['floor']))), rand, 15, shiny);
        if (teamOf(out).length < teamRoom(out)) {
          out['team'] = [...(out['team'] as List), mon];
        } else {
          final pc = pcPut(out, mon);
          if (pc != null) out['pc'] = pc;
        }
        _addDex(out, gift);
        return (step: null, end: {'id': id, 'end': id, 'gift': gift});
      }
      return end({'end': id, 'item': _pick(treasureBig, rand)});
    }
    if (chain['next'] == 'round') {
      final round = _int(chain['round'] ?? 1);
      final money = (120 * round * priceScale(_int(out['floor']))).round();
      if (round >= tourneyRounds) return end({'end': 'champion', 'money': money, 'item': _pick(treasureBig, rand)});
      out['money'] = _int(out['money']) + money;
      out['saga'] = paid;
      return (step: chainStep(out, id, 'round', {'round': round, 'money': money}), end: null);
    }
    return (step: null, end: {'id': id, 'end': 'tracked'});
  }
  static const _battleNodes = ['wild', 'trainer', 'ace', 'boss', 'wildboss', 'rematch', 'rival', 'dboss'];
  static bool isBattleNode(Map? node) => _battleNodes.contains(node?['kind']);

  /// Os lendários que fogem (como nos jogos): um por região, os de lá (os cães lendários em Kanto e Johto, os Latis em
  /// Hoenn, Mesprit e Cresselia em Sinnoh, Tornadus e Thundurus em Unova, as aves em Kalos). A partir de roamFloor ele
  /// anda pela região: a cada andar muda de lugar (uma das roamSpan cidades à frente, e o mapa mostra onde foi visto).
  /// Quando está na rota em que você está, aparece na primeira bifurcação; no primeiro turno (roamTurns), foge (dormindo
  /// ou congelado, não). O HP que você tirou fica (run.roamer.hp) até a próxima vez; derrubado ou capturado, não volta
  /// mais nesta região. Igual ao site.
  static const roamers = [243, 244, 245, 380, 381, 488];
  static const regionRoamers = {
    'Kanto': [243, 244, 245], 'Johto': [243, 244, 245], 'Hoenn': [380, 381], 'Sinnoh': [481, 488], 'Hisui': [641, 642, 645, 905], 'Unova': [641, 642], 'Kalos': [144, 145, 146],
  };
  static const roamFloor = 15;
  static const roamSpan = 5;
  static const roamTurns = 1;
  static String? _regionName(FactoryData? data, Json run) {
    final k = (run['boss'] as Map?)?['region'];
    if (data == null || k == null) return null;
    final i = _int(k);
    return i >= 0 && i < data.bosses.length ? data.bosses[i]['region'] as String? : null;
  }

  /// O lendário que anda pela região de agora (o mesmo até você derrubar ou capturar).
  static int roamerId(Json run, [FactoryData? data]) {
    final region = _regionName(data, run);
    final roamer = run['roamer'] as Map?;
    if (roamer?['id'] != null && roamer?['region'] == region) return _int(roamer!['id']);
    final list = [for (final id in regionRoamers[region] ?? roamers) if (data == null || data.species[id] != null) id];
    final pool = list.isNotEmpty ? list : roamers;
    return pool[((run['seed'] as num).toInt() & 0xFFFFFFFF) % pool.length];
  }

  /// Já derrubado ou capturado (nesta região).
  static bool roamerGone(FactoryData? data, Json run) {
    final roamer = run['roamer'] as Map?;
    return roamer?['done'] != null && roamer?['region'] == _regionName(data, run);
  }

  /// Onde ele foi visto neste andar (a posição da cidade na história da região); null se ainda não anda ou já foi pego.
  static int? roamerAt(FactoryData? data, Json run) {
    if (data == null || run['boss'] == null || _int(run['floor']) < roamFloor || roamerGone(data, run)) return null;
    final leaders = _leaders(data, run);
    return math.min(leaders.length - 1, _int(run['boss']['step']) + (followRoll(run, 2246822519) * roamSpan).floor());
  }

  /// A cidade onde ele foi visto (o nome dela), para o mapa.
  static Json? roamerSeen(FactoryData data, Json run) {
    final at = roamerAt(data, run);
    if (at == null) return null;
    return {'id': roamerId(run, data), 'at': at, 'here': at == _int(run['boss']['step']), 'city': (_leaders(data, run)[at] as Map)['city']};
  }

  /// O caminho do lendário que foge neste andar (null se ele não está nesta rota). Não gasta o sorteio da corrida.
  static Json? roamerNode(Json run, [FactoryData? data]) {
    final at = roamerAt(data, run);
    if (at == null || at != _int(run['boss']['step'])) return null;
    final roamer = run['roamer'] as Map?;
    final hp = roamer?['region'] == _regionName(data, run) ? (roamer?['hp'] as num?)?.toDouble() : null;
    return {'kind': 'wildboss', 'legend': roamerId(run, data), 'roam': true, if (hp != null && hp < 1) 'roamHp': hp};
  }

  /// A Dowsing Machine: a chance de apitar numa bifurcação e o que pode estar escondido. Igual ao site.
  static const dowseChance = 0.2;
  static const dowseItems = ['ultra-ball', 'hyper-potion', 'max-potion', 'revive', 'escape-rope', 'move-tutor', 'heart-scale'];
  static void _dowse(Json run, List options) {
    final battles = [for (var k = 0; k < options.length; k++) if (isBattleNode(options[k] as Map?) && options[k]['kind'] != 'boss') k];
    if (options.length < 2 || battles.isEmpty || followRoll(run, 3266489917) >= dowseChance) return;
    final k = battles[(followRoll(run, 668265263) * battles.length).floor()];
    options[k] = {...Map<String, dynamic>.from(options[k] as Map), 'hidden': dowseItems[(followRoll(run, 374761393) * dowseItems.length).floor()]};
  }

  /// O surto do dia (como nos jogos): uma espécie aparece muito (outbreakShare dos selvagens) nos lugares onde ela
  /// vive, com outbreakShiny vezes mais chance de shiny. Muda à meia-noite (o dia de quem joga). Igual ao site.
  static const outbreakShare = 0.4;
  static const outbreakShiny = 4;
  static int? outbreakOf(FactoryData data, int? day) {
    if (day == null) return null;
    final list = (data.species.keys.toList()..sort()).where((id) {
      final sp = data.species[id]!;
      return sp[2] == 0 && ((sp.elementAtOrNull(6) as List?)?.isNotEmpty ?? false) && devolve(data, id, 1) == id;
    }).toList();
    if (list.isEmpty) return null;
    final h = ((day * 2654435761) & 0xFFFFFFFF);
    return list[h % list.length];
  }

  /// O que tem no andar. A rota tem routeLength andares (o último é o chefe dela); depois vem a cidade, com cityLength
  /// andares (o último é o líder; na Liga, a Elite dos Quatro e o Campeão um atrás do outro). O rival da história pode
  /// aparecer em qualquer andar antes do líder. Fora isso, o caminho segue (um ponto só) e só nas bifurcações (na rota
  /// e na cidade) dá para escolher entre 2 ou 3 caminhos ou entrar num lugar. Num lugar não há desvio. Igual ao site.
  static Json routeOptions(Json run, FactoryData data, double Function() rand) {
    final floor = _int(run['floor']);
    final boss = bossOf(data, run);
    final inside = run['dungeon'] != null;
    final city = !inside && townHub(data, run);
    final biome = city ? 'city' : routeBiome(data, run);
    final pos = inside ? dungeonPos(run) : routePos(run);
    Json only(Json node) => {'floor': floor, 'biome': biome, if (city) 'town': true, 'options': [node]};
    // Venceu o chefe de um lugar da água: segue para o próximo (o mar depois da praia...) ou volta.
    if (inside && run['dungeon']['cleared'] == true) {
      final next = waterNext(run['dungeon']['scene'], waterReach(data, run));
      return {
        'floor': floor,
        'biome': biome,
        'options': [
          if (next != null) {'kind': 'dungeon', 'place': next.id, 'scene': next.scene, 'deeper': true},
          // No Mar, onde há cachoeira, também dá para subir por ela (com Waterfall) até a gruta atrás dela.
          if (run['dungeon']['scene'] == 'water' && hasWaterfall(data, run) && !(run['places'] as List? ?? const []).contains(waterfallPlace.id))
            {'kind': 'dungeon', 'place': waterfallPlace.id, 'scene': waterfallPlace.scene, 'deeper': true},
          {'kind': 'leave'},
        ],
      };
    }
    // Lugares sem treinadores (mar, fundo do mar, cavernas de gelo, lava, veneno, cristal): só selvagens, e o chefe é um
    // selvagem forte (dá para capturar).
    final rareHere = inside ? rarePlaces[run['dungeon']['place']] : null;
    final onlyWild = inside && (wildOnly.contains(biome) || rareHere != null);
    // O lendário do lugar (as aves de Kanto, o Gyarados vermelho do Lake of Rage): o chefe é ele, e dá para capturar.
    final legendHere = inside ? placeLegendOf(data, run, run['dungeon']['place']) : null;
    if (inside && pos >= dungeonLength - 1 && legendHere != null) {
      return only({'kind': 'wildboss', 'legend': legendHere['id'], 'placeLegend': true, if (legendHere['shiny'] == true) 'forceShiny': true});
    }
    // No lugar raro: o lendário do lugar.
    if (inside && pos >= dungeonLength - 1 && rareHere != null) {
      return only({'kind': 'wildboss', 'legend': rareLegend(run, '${run['dungeon']['place']}'), 'rare': true, if (rareHere.mythic) 'mythic': true});
    }
    // Num lugar (esgoto, base vilã...): no último andar, o chefe (na base, o vilão).
    if (inside && pos >= dungeonLength - 1) {
      return only(onlyWild ? {'kind': 'wildboss', 'area': true} : {'kind': run['dungeon']['place'] == 'base' ? 'boss' : 'dboss'});
    }
    // O último andar da cidade: o líder (com a equipe vilã na cidade, primeiro a base dela).
    if (city && pos >= cityBoss) {
      return only(boss['kind'] == 'villain' ? {'kind': 'dungeon', 'place': 'base', 'scene': 'base-${villainTeam(boss['name'])}'} : {'kind': 'boss'});
    }
    if (atCity(data, run)) return only({'kind': 'boss'});
    // O último andar da rota: o chefe dela.
    if (!inside && !city && pos == routeLength - 1) {
      // Na Victory Road de Kanto, o chefe da rota é o Moltres.
      final legend = featuresOf(data, run)['routeLegend'];
      return only(legend != null && data.species[_int(legend)] != null ? {'kind': 'wildboss', 'legend': legend, 'routeLegend': true} : {'kind': 'dboss'});
    }
    // O Snorlax (ou o Sudowoodo) dorme no caminho: com o item, acorda e luta; sem ele, só dando a volta.
    final blocker = !inside && !city && pos == forks[0] ? blockerOf(data, run) : null;
    if (blocker != null) {
      return {
        'floor': run['floor'],
        'biome': biome,
        'options': [
          {'kind': 'wildboss', 'legend': blocker['id'], 'blocker': blocker['item']},
          {'kind': 'trainer', 'around': true},
        ],
      };
    }
    if (!inside && boss['kind'] == 'rival') {
      // O rival da história: quantos ainda faltam e quantos andares livres sobram até o líder (sem os chefes).
      final leaders = _leaders(data, run);
      final step = _int(run['boss']['step']);
      var pending = 0;
      while (step + pending < leaders.length && leaders[step + pending]['kind'] == 'rival') {
        pending++;
      }
      final free = cityBoss - pos - (pos < routeLength - 1 ? 1 : 0);
      if (free <= pending || (pos >= 2 && rand() < ambushChance)) return only({'kind': 'boss'});
    }
    // Os selvagens são do lugar (o cenário da batalha é ele). Na base de uma equipe vilã, só capangas.
    final base = biome.startsWith('base-');
    Json wild() => base ? {'kind': 'trainer'} : {'kind': 'wild', 'biome': biome};
    // Só a rota e a cidade se dividem (num lugar, não; nem no andar em que você voltou de um lugar).
    if (inside || !forks.contains(pos % routeLength) || run['back'] == pos) {
      // O rival te seguiu: aparece de surpresa (uma vez por rota, só no caminho para um ginásio).
      if (!inside && !city && floor >= rivalFloor && pos >= 2 && !base && boss['kind'] == 'gym' && run['rivalLeg'] != legOf(run) && rivalBoss(data, run) != null && rand() < rivalChance) {
        return only({'kind': 'rival'});
      }
      // Jessie e James te seguiram: aparecem de surpresa (uma vez por rota, por sorteio).
      if (!inside && !city && floor >= rivalFloor && pos >= 2 && !base && run['rocketLeg'] != legOf(run) && rocketBoss(data, run) != null && rand() < rocketChance) {
        return only({'kind': 'rival', 'rocket': true});
      }
      // Evento raro: chuva de meteoros (Clefairy) ou um Pokémon mítico.
      if (!inside && !city && !base && floor >= rareFloor && rand() < rareChance) {
        // (O Pokémon mítico agora é um evento lendário do sorteio.)
        return only({'kind': 'wild', 'biome': biome, 'meteor': true});
      }
      if (inside) {
        final r = rand();
        // Intimidate em quem vai na frente: às vezes os selvagens fogem (vem um treinador no lugar).
        // Na caverna escura, o andar se divide (sem Flash, às cegas).
        Json one(Json node) => darkCave(run) ? _caveFork(run, node, onlyWild, biome) : only(node);
        if (r < 0.55 && !base && !onlyWild && intimidate.contains(_leadOf(run)?['id']) && rand() < intimidateChance) return one({'kind': 'trainer'});
        if (onlyWild) return one(r < 0.9 ? wild() : {'kind': 'event'});
        return one(r < 0.55 ? wild() : r < 0.9 || floor <= 2 ? {'kind': 'trainer'} : {'kind': 'event'});
      
      }
      // Na rota e na cidade, todo andar tem os seus eventos (sem os lugares, que ficam nas bifurcações).
      final events = [..._floorEvents(run, data, rand, city, biome), if (city) ..._cityExtras(run, data)];
      // A Dowsing Machine apita em qualquer andar.
      _dowse(run, events);
      return {'floor': floor, 'biome': biome, if (city) 'town': true, 'options': events};
    }
    final options = [..._floorEvents(run, data, rand, city, biome), if (city) ..._cityExtras(run, data)];
    if (!city) {
      // Na rota para a Liga, o lendário da região espera num dos caminhos.
      if (pos == forks[1] && targetOf(data, run)['kind'] == 'elite') {
        final legend = regionLegend(data, run);
        if (legend != null) options[options.length - 1] = {'kind': 'wildboss', 'legend': legend};
      }
      if (pos == forks[1] && !options.any((o) => o['legend'] != null) && rand() < wildBossChance) options[options.length - 1] = {'kind': 'wildboss'};
      // A missão do lendário: a pista na primeira ou na última bifurcação (não em toda) e, com as pistas todas, o covil na segunda.
      final quest = !inside && _int(run['floor']) >= questFloor ? legendQuest(data, run) : null;
      if (quest?['id'] != null && _int(quest!['clues']) < questClues && (pos == forks[0] || pos == forks[2]) && followRoll(run, 2654435761) < questChance) options[options.length - 1] = {'kind': 'clue', 'target': quest['id']};
      if (quest?['id'] != null && _int(quest!['clues']) >= questClues && pos == forks[1]) {
        options[options.any((o) => o['legend'] != null) ? 0 : options.length - 1] = {'kind': 'wildboss', 'legend': quest['id'], 'quest': true, 'biome': quest['scene']};
      }
      // Depois de virar Campeão: o Campeão vencido quer revanche (num dos caminhos da primeira bifurcação).
      if (run['rematch'] != null && pos == forks[0]) options[options.length - 1] = {'kind': 'rematch'};
      // A ligação do Pokégear: a revanche ou o Pokémon raro, na primeira bifurcação.
      final call = !inside && pos == forks[0] ? callOf(data, run) : null;
      if (call != null) {
        options.add(call['kind'] == 'rematch' ? {'kind': 'ace', 'call': 'rematch', 'caller': call['name']} : {'kind': 'wild', 'call': 'rare', 'caller': call['name']});
      }
      // O reide (Galar e Paldea): um caminho a mais na rota, na última bifurcação (uma vez por rota).
      final raid = raidRegions[regionOf(data, run)];
      if (raid != null && !inside && pos == forks[2] && _int(run['floor']) >= raidFloor && run['raidLeg'] != legOf(run) && followRoll(run, 2246822519) < raidChance) {
        options.add({'kind': 'wildboss', 'raid': raid, 'stars': raidStars(run)});
      }
      // O Hidden Grotto: um caminho a mais nas rotas de mato (uma vez por rota).
      if (!inside && pos == forks[1] && floor >= questFloor && grottoBiomes.contains(biome) && run['grottoLeg'] != legOf(run) && followRoll(run, 1103515245) < grottoChance) {
        options.add({'kind': 'grotto'});
      }
    }
    // Os lugares (enquanto não forem vencidos nesta rota): na cidade, os dela (e a base vilã, se a equipe estiver lá);
    // na rota, o mar (numa rota de praia) e o lugar no caminho (Mt. Moon, Rock Tunnel...).
    final info = routeInfo(data, run);
    final done = (run['places'] as List?) ?? const [];
    final needs = (featuresOf(data, run)['needs'] as Map?) ?? const {};
    void add(({String id, String name, String scene})? place) {
      if (place != null && !done.contains(place.id)) {
        options.add({'kind': 'dungeon', 'place': place.id, 'scene': place.scene, if (needs[place.id] != null) 'needs': needs[place.id]});
      }
    }

    if (city) {
      for (final place in info?.towns ?? const <({String id, String name, String scene})>[]) {
        add(place);
      }
      // No porto: a balsa (com o S.S. Ticket), com os treinadores a bordo e um prêmio no fim.
      if (ferryTowns.contains(featuresOf(data, run)['town']) && !done.contains(ferry.id)) {
        options.add({'kind': 'dungeon', 'place': ferry.id, 'scene': ferry.scene, 'needs': 'ss-ticket'});
      }
      if (boss['kind'] == 'villain') options.add({'kind': 'dungeon', 'place': 'base', 'scene': 'base-${villainTeam(boss['name'])}'});
      // O plano da equipe vilã: o capanga dela age nesta cidade.
      final plot = villainPlot(data, run);
      if (plot?['chapter'] != null) options.add({'kind': 'trainer', 'grunt': plot!['team'], 'plot': plot['chapter']});
    } else {
      // Numa rota de praia, o mar é opcional; numa rota de mar, o fundo do mar.
      final sea = info?.biome == 'water';
      if (pos == forks[sea ? 2 : 1]) add(waterNext(biome, waterReach(data, run)));
      if (pos == forks[2]) add(info?.side);
      // Às vezes, um lugar raro (como nos jogos).
      if (pos == forks[2] && rand() < rarePlaceChance) {
        // Só os da região (Bell Tower em Johto, Cerulean Cave em Kanto...).
        final ids = rarePlacesOf(data, run);
        final roll = rand();
        if (ids.isNotEmpty) {
          final id = ids[(roll * ids.length).floor()];
          add((id: id, name: rarePlaces[id]!.name, scene: rarePlaces[id]!.scene));
        }
      }
      // O Safari: só nas rotas que têm um nos jogos (Safari Zone, Great Marsh), uma vez por rota (no Nuzlocke não tem:
      // um capturado por área).
      final safari = featuresOf(data, run)['safari'];
      if (pos == forks[1] && safari != null && run['nuzlocke'] != true && run['safariLeg'] != legOf(run) && safariPool(run, data).isNotEmpty) {
        options.add({'kind': 'safari', 'name': safari});
      }
      // O lendário que foge (Raikou, Entei, Suicune...): às vezes aparece na primeira bifurcação da rota.
      final roam = roamerNode(run, data);
      if (pos == forks[0] && roam != null) options.add(roam);
    }
    // A Dowsing Machine: às vezes apita, e um dos caminhos com batalha tem um item escondido.
    _dowse(run, options);
    return {'floor': floor, 'biome': biome, if (city) 'town': true, 'options': options};
  }

  /// A cidade da rota (o destino) e a de onde ela começa (null no começo de uma região). Na Liga, as duas são a Liga.
  static ({String? from, String to}) routeCities(FactoryData data, Json run) {
    final leaders = _leaders(data, run);
    final to = '${targetOf(data, run)['city'] ?? ''}';
    if (_inLeague(data, run)) return (from: to, to: to);
    var k = _int(run['boss']['step']) - 1;
    while (k >= 0 && !_cityKinds.contains(leaders[k]['kind'])) {
      k--;
    }
    // No começo da região: a cidade inicial do jogo (Pallet Town, New Bark Town...).
    final game = data.bosses[_int(run['boss']['region'])];
    final start = (data.routes['start'] as Map?) ?? const {};
    return (from: k >= 0 ? leaders[k]['city'] as String? : (start[game['game']] ?? start[game['region']]) as String?, to: to);
  }

  /// O que o treinador forte deixa (sempre): bolas e remédios na Bolsa, os de segurar guardados.
  static final aceRewards = ['great-ball', 'ultra-ball', 'hyper-potion', 'max-potion', 'revive', 'move-tutor', 'escape-rope', ...heldBoost.keys];

  /// Os eventos do mapa.
  static const events = ['items', 'money', 'berries', 'tutor'];

  /// Chance de o evento ser uma escolha (choiceEvents).
  static const choiceChance = 0.4;

  /// Escolhas na rota: ajudar alguém (paga e ganha um item), seguir um Pokémon ferido (selvagem raro) ou entrar numa
  /// caverna secreta (com Flash, sempre acha algo). Igual ao site.
  static const choiceEvents = ['help', 'follow', 'secret', 'merchant', 'bet', 'injured'];
  static const secretBiomes = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'volcano', 'waterfall'];

  /// O que o mercador misterioso vende. Igual ao site.
  static const merchantItems = ['master-ball', 'max-potion', 'revive', 'life-orb', 'leftovers', 'choice-band', 'choice-specs', 'focus-sash'];

  /// Os lendários de cada região: as pistas aparecem ao longo da história e, na rota para a Liga, um deles espera.
  static const regionLegends = <String, List<int>>{
    'Kanto': [150, 144, 145, 146], 'Johto': [249, 250, 243, 244, 245], 'Hoenn': [382, 383, 384, 380, 381], 'Sinnoh': [483, 484, 487, 480, 481, 482], 'Hisui': [483, 484, 487, 905],
    'Unova': [643, 644, 646, 638, 639, 640], 'Kalos': [716, 717, 718], 'Alola': [791, 792, 800, 785], 'Galar': [888, 889, 890], 'Paldea': [1007, 1008, 1001, 1002],
    'Orre': [243, 244, 245, 249], 'Fiore': [243, 244, 245], 'Almia': [485, 486, 384], 'Oblivia': [249, 250, 243, 244, 245], 'Kitakami': [1017, 1014, 1015, 1016], 'Blueberry': [1024, 1009, 1010], 'Sevii': [146, 386, 201], 'Armor': [891, 10164], 'Crown': [898, 894, 895, 10169, 10170, 10171], 'Orange': [144, 145, 146, 249],
  };

  /// As missões dos lendários (a linha de história de cada região): o próximo lendário da lista que você ainda não
  /// capturou. Siga questClues pistas (um caminho 🔍 numa bifurcação da rota) e o covil dele aparece na rota
  /// seguinte; capturando, a missão se cumpre na conta para sempre e vem o próximo. Derrotado ou fugindo, falta mais uma
  /// pista. Igual ao site.
  static const questClues = 3;
  static const questFloor = 3;
  static const questChance = 0.5;
  static const questPrize = 500;

  /// O covil de cada lendário: (o lugar dos jogos, o cenário da batalha).
  static const legendLairs = <int, (String, String)>{
    150: ('Cerulean Cave', 'cave'), 144: ('Seafoam Islands', 'icecave'), 145: ('Power Plant', 'plant'), 146: ('Mt. Ember', 'volcano'),
    249: ('Whirl Islands', 'seacave'), 250: ('Bell Tower', 'tower'), 243: ('Burned Tower', 'tower'), 244: ('Burned Tower', 'tower'), 245: ('Burned Tower', 'tower'),
    382: ('Seafloor Cavern', 'seacave'), 383: ('Cave of Origin', 'lavacave'), 384: ('Sky Pillar', 'skypillar'), 380: ('Southern Island', 'beach'), 381: ('Southern Island', 'beach'),
    483: ('Spear Pillar', 'spearpillar'), 484: ('Spear Pillar', 'spearpillar'), 487: ('Turnback Cave', 'ruins'), 480: ('Lake Acuity', 'acuity'), 481: ('Lake Verity', 'lake'), 482: ('Lake Valor', 'lake'),
    905: ('Scarlet Bog', 'swamp'), 643: ('Dragonspiral Tower', 'tower'), 644: ('Dragonspiral Tower', 'tower'), 646: ('Giant Chasm', 'icecave'),
    638: ('Mistralton Cave', 'cave'), 639: ('Victory Road', 'mountain'), 640: ('Pinwheel Forest', 'forest'), 641: ('Route 7', 'sky'), 642: ('Route 7', 'sky'),
    716: ('Team Flare Secret HQ', 'crystal'), 717: ('Team Flare Secret HQ', 'crystal'), 718: ('Terminus Cave', 'cave'),
    791: ('Altar of the Sunne', 'ruins'), 792: ('Altar of the Moone', 'ruins'), 800: ('Mount Lanakila', 'snow'), 785: ('Ruins of Conflict', 'ruins'),
    888: ('Slumbering Weald', 'forest'), 889: ('Slumbering Weald', 'forest'), 890: ('Energy Plant', 'plant'),
    1007: ('Area Zero', 'crystal'), 1008: ('Area Zero', 'crystal'), 1001: ('Grasswither Shrine', 'temple'), 1002: ('Icerend Shrine', 'temple'),
    1017: ('Oni Mountain', 'mountain'), 1014: ('Loyalty Plaza', 'flowers'), 1015: ('Loyalty Plaza', 'flowers'), 1016: ('Loyalty Plaza', 'flowers'),
    1024: ('Area Zero Underdepths', 'crystal'), 1009: ('Area Zero', 'crystal'), 1010: ('Area Zero', 'crystal'),
    386: ('Birth Island', 'beach'), 201: ('Tanoby Ruins', 'ruins'), 485: ('Stark Mountain', 'volcano'), 486: ('Snowpoint Temple', 'temple'),
    891: ('Tower of Two Fists', 'temple'), 10164: ('Tower of Two Fists', 'temple'), 898: ('Crown Shrine', 'temple'), 894: ('Split-Decision Ruins', 'ruins'), 895: ('Split-Decision Ruins', 'ruins'),
    10169: ('Crown Tundra', 'snow'), 10170: ('Crown Tundra', 'snow'), 10171: ('Crown Tundra', 'snow'),
  };

  /// A lista de lendários da região de agora (só os que existem nos dados).
  static List<int> questList(FactoryData data, Json run) => [for (final id in regionLegends[_regionName(data, run)] ?? const <int>[]) if (data.species[id] != null) id];

  /// A missão de agora: {region, id, clues, lair, scene, list, done} (id null: todos capturados). null fora de uma região com lendários.
  static Json? legendQuest(FactoryData data, Json run) {
    final region = _regionName(data, run);
    final list = questList(data, run);
    if (list.isEmpty) return null;
    final done = [for (final x in (run['legends'] as List?) ?? const []) _int(x)];
    final id = list.cast<int?>().firstWhere((x) => !done.contains(x), orElse: () => null);
    final quest = run['quest'] as Map?;
    final clues = id != null && quest?['region'] == region && quest?['id'] == id ? _int(quest?['clues']) : 0;
    final lair = legendLairs[id] ?? ('???', 'ruins');
    return {'region': region, 'id': id, 'clues': clues, 'lair': lair.$1, 'scene': lair.$2, 'list': list, 'done': [for (final x in list) if (done.contains(x)) x]};
  }

  /// Ainda conta para a missão (o lendário da lista que você capturou, de qualquer jeito: covil, fujão, lugar).
  static bool _questCaught(FactoryData data, Json run, Json out, int id) {
    final have = [for (final x in (run['legends'] as List?) ?? const []) _int(x)];
    if (!questList(data, run).contains(id) || have.contains(id)) return false;
    out['legends'] = [...have, id];
    return true;
  }

  /// Os lendários cumpridos na corrida entram na conta (para sempre).
  static Json withLegends(Json factory) {
    final legends = [for (final x in (factory['run']?['legends'] as List?) ?? const []) _int(x)];
    final have = [for (final x in (factory['legends'] as List?) ?? const []) _int(x)];
    return legends.any((id) => !have.contains(id)) ? {...factory, 'legends': [...have, for (final id in legends) if (!have.contains(id)) id]} : factory;
  }

  /// O Pokégear (depois da 1ª insígnia): às vezes, ao entrar numa rota (callChance), um treinador que você venceu liga.
  /// 'rematch': ele quer revanche (um treinador forte na primeira bifurcação); 'rare': ele viu um Pokémon raro ali (um
  /// selvagem com callShiny vezes mais chance de shiny e IVs de pelo menos callIvs). Igual ao site.
  static const callChance = 0.3;
  static const callShiny = 3;
  static const callIvs = 15;
  static const callers = ['Joey', 'Wade', 'Liz', 'Anthony', 'Todd', 'Gina', 'Ralph', 'Dana', 'Chad', 'Erin', 'Tully', 'Wilton'];
  static Json? callOf(FactoryData data, Json run) {
    if (_int(run['badges'] ?? 0) < 1 || run['dungeon'] != null || _int(run['defeated'] ?? 0) == 0) return null;
    final at = {'seed': run['seed'], 'floor': legOf(run) * 13 + 5};
    if (followRoll(at, 2246822507) >= callChance) return null;
    return {'kind': followRoll(at, 3266489909) < 0.5 ? 'rematch' : 'rare', 'name': callers[(followRoll(at, 668265261) * callers.length).floor()]};
  }

  /// O Pokémon que segue você (o primeiro do time) comenta o lugar ao chegar numa rota: cansado (pouco HP), animado à
  /// noite (Fantasma e Sombrio), feliz no lugar do tipo dele, molhado ou com calor no lugar errado, ou contente com você
  /// (amizade alta). Igual ao site.
  static const _wetBiomes = ['water', 'beach', 'underwater', 'seacave', 'lake', 'snow', 'icecave', 'waterfall', 'swamp'];
  static const _hotBiomes = ['volcano', 'desert', 'lavacave', 'dunes'];
  static Json? followerMood(FactoryData data, Json run, [bool night = false]) {
    final order = battleOrder(run);
    final team = teamOf(run);
    final lead = order.isEmpty ? null : team[order.first];
    if (lead == null) return null;
    final types = [for (final t in (data.speciesOf(_int(lead['id']))?.elementAtOrNull(4) as List?) ?? const []) '$t'];
    final biome = '${run['route']?['biome'] ?? 'grass'}';
    // Ele sente quando um dos caminhos tem uma cadeia (a história do jogo!) ou algo lendário.
    final special = [for (final o in ((run['route'] as Map?)?['options'] as List?) ?? const []) if (o is Map && (o['chain'] != null || o['legend'] != null || o['quest'] == true || rarityOf(o) == 'legendary')) o].firstOrNull;
    final mood = hpOf(lead) < 0.3
        ? 'tired'
        : special != null
            ? (storyChains.containsKey(special['chain']) ? 'story' : 'sense')
            : night && types.any((x) => x == 'ghost' || x == 'dark')
            ? 'night'
            : types.any((x) => (biomes[biome] ?? const []).contains(x))
                ? 'happy'
                : types.contains('fire') && _wetBiomes.contains(biome)
                    ? 'wet'
                    : types.contains('ice') && _hotBiomes.contains(biome)
                        ? 'hot'
                        : _int(lead['friendship'] ?? 0) >= friendEvolve
                            ? 'love'
                            : 'calm';
    return {'id': lead['id'], 'mood': mood};
  }

  /// O diário da corrida: o que aconteceu, andar por andar ([tipo, andar, quem]): 'c' capturou (shiny: 4º campo), 'h'
  /// ovo chocou, 'f' desmaiou, 'b' insígnia, 'w' virou Campeão, 'l' missão lendária. Os últimos diaryMax. Vai para o
  /// histórico no fim da corrida. Igual ao site.
  static const diaryMax = 120;
  static void _note(Json out, Json run, String kind, Object? who, [bool shiny = false]) {
    final all = [...((out['diary'] ?? run['diary']) as List? ?? const []), [kind, run['floor'], who, if (shiny) 1]];
    out['diary'] = all.length > diaryMax ? all.sublist(all.length - diaryMax) : all;
  }

  /// O lendário da região da corrida (sempre o mesmo para a mesma corrida e região).
  static int? regionLegend(FactoryData data, Json run) {
    final list = regionLegends['${data.bosses[_int(run['boss']['region'])]['region']}'] ?? const <int>[];
    return list.isEmpty ? null : list[((_int(run['seed']) & 0xFFFFFFFF) + _int(run['boss']['region'])) % list.length];
  }

  /// O inicial do rival contra o seu (como nos jogos): sempre um dos três iniciais da geração dele, no mesmo estágio, o
  /// que leva mais vantagem de tipo sobre o seu (golpes super efetivos a favor menos os contra). Empatado com o oficial,
  /// fica o oficial. Igual ao site.
  static int rivalStarter(FactoryData data, Map? run, int id) {
    List<String> typesOf(Object? x) => x == null ? const [] : [for (final t in (data.speciesOf(_int(x))?.elementAtOrNull(4) as List?) ?? const []) '$t'];
    final mine = typesOf(run?['starter']);
    if (mine.isEmpty) return id;
    final k = data.starters.indexWhere((s) => starterLine(data, s).contains(id));
    if (k < 0) return id;
    final stage = starterLine(data, data.starters[k]).indexOf(id);
    int hits(List<String> atk, List<String> def) => atk.fold(0, (n, a) => n + def.where((d) => superEffective[a]?.contains(d) ?? false).length);
    int score(int s) { final t = typesOf(s); return hits(t, mine) - hits(mine, t); }
    final trio = data.starters.sublist(k - k % 3, k - k % 3 + 3);
    final best = trio.map(score).reduce(math.max);
    final pick = score(data.starters[k]) == best ? data.starters[k] : trio.firstWhere((s) => score(s) == best);
    return starterLine(data, pick).elementAtOrNull(stage) ?? id;
  }

  /// O rival do jogo (não o convidado) com o inicial que vence o seu, no time e no resto do que ele usa. Igual ao site.
  static Json withRivalStarter(FactoryData data, Map? run, Json boss) {
    if (boss['kind'] != 'rival' || boss['guest'] == true) return boss;
    List<int> swap(List ids) => [for (final id in ids) rivalStarter(data, run, _int(id))];
    return {...boss, 'team': swap(boss['team'] as List), if (boss['pool'] != null) 'pool': swap(boss['pool'] as List)};
  }

  /// A linha evolutiva de um inicial: [ele, a 1ª evolução, a 2ª].
  static List<int> starterLine(FactoryData data, int id) {
    final line = [id];
    for (var k = 0; k < 2; k++) {
      final next = data.evolutions[line.last]?.firstOrNull?.first;
      if (next == null) break;
      line.add(_int(next));
    }
    return line;
  }


  /// Missão da rota: derrotar 3 de um tipo do lugar ou capturar 1 (na base de uma equipe vilã, derrotar 3 capangas).
  static const missionMoney = 150;
  static Json newMission(Json run, FactoryData data, double Function() rand) {
    final biome = routeBiome(data, run);
    final leg = _int(run['leg'] ?? 1);
    if (biome.startsWith('base-')) return {'leg': leg, 'kind': 'grunts', 'type': '', 'need': 3, 'done': 0};
    final type = _pick(biomes[biome] ?? const ['normal'], rand);
    return rand() < 0.6 ? {'leg': leg, 'kind': 'defeat', 'type': type, 'need': 3, 'done': 0} : {'leg': leg, 'kind': 'catch', 'type': type, 'need': 1, 'done': 0};
  }

  /// Um item ganho: bolas e remédios na Bolsa, ficha de Move Tutor, os de segurar guardados.
  static void _giveItem(Json out, String item) {
    // A Heart Scale: paga o Move Reminder no lugar do dinheiro.
    if (item == 'heart-scale') {
      out['scales'] = _int(out['scales'] ?? 0) + 1;
    } else if (bagItems.contains(item)) {
      final bag = Map<String, dynamic>.from(out['bag'] as Map);
      bag[item] = ((bag[item] as num?) ?? 0).toInt() + 1;
      out['bag'] = bag;
    } else if (tokens.contains(item)) {
      final t = Map<String, dynamic>.from((out['tokens'] as Map?) ?? const {});
      t[item] = ((t[item] as num?) ?? 0).toInt() + 1;
      out['tokens'] = t;
    } else {
      out['stash'] = [...((out['stash'] as List?) ?? const []), item];
    }
  }

  /// Resolve a escolha da rota (accept: aceitou). Igual ao site.
  static Json resolveChoice(Json run, FactoryData data, bool accept) {
    final choice = pendingOf(run)?['choice'] as Map?;
    if (choice == null) return run;
    final out = _copy(run)..['pending'] = null;
    final rand = _dice(out);
    if (!accept) return out..['pending'] = {'event': {'kind': 'declined'}};
    if (choice['kind'] == 'merchant' || choice['kind'] == 'bet') {
      final cost = _int(choice['cost']);
      if (_int(out['money']) < cost) return out..['pending'] = {'event': {'kind': 'declined'}};
      if (choice['kind'] == 'merchant') {
        out['money'] = _int(out['money']) - cost;
        _giveItem(out, '${choice['item']}');
        out['pending'] = {'event': {'kind': 'bought', 'item': choice['item']}};
      } else if (rand() < 0.5) {
        out['money'] = _int(out['money']) + cost;
        out['pending'] = {'event': {'kind': 'betWon', 'money': cost}};
      } else {
        out['money'] = _int(out['money']) - cost;
        out['pending'] = {'event': {'kind': 'betLost', 'money': cost}};
      }
      return out;
    }
    if (choice['kind'] == 'injured') {
      // Usa o remédio mais fraco que tiver; sem nenhum, não dá para curar.
      final bag = Map<String, dynamic>.from(out['bag'] as Map);
      final heal = healTiers.where((k) => ((bag[k] as num?) ?? 0) > 0).firstOrNull;
      if (heal == null) return out..['pending'] = {'event': {'kind': 'noPotion'}};
      bag[heal] = ((bag[heal] as num?) ?? 0).toInt() - 1;
      out['bag'] = bag;
      out['pending'] = {
        'event': {'kind': 'injuredJoined', 'item': heal},
        'capture': Map<String, dynamic>.from(choice['mon'] as Map),
      };
      return out;
    }
    if (choice['kind'] == 'help') {
      final cost = _int(choice['cost']);
      if (_int(out['money']) < cost) return out..['pending'] = {'event': {'kind': 'declined'}};
      out['money'] = _int(out['money']) - cost;
      final item = _pick(aceRewards, rand);
      _giveItem(out, item);
      out['pending'] = {'event': {'kind': 'helped', 'item': item}};
    } else if (choice['kind'] == 'follow') {
      // O Pokémon ferido leva a um selvagem raro do lugar (a batalha é neste andar).
      out['floor'] = _int(out['floor']) - 1;
      final scene = '${out['scene'] ?? 'grass'}';
      out['encounter'] = detourFoes(
          tierFoes(
              regionalEncounter(data, run, {
                ...encounterFor(data, _int(out['floor']), rand, null, false, {'kind': 'wild', 'biome': scene, 'rare': true, 'shiny': run['shinyRate'] ?? 1}),
                'scene': scene,
              }),
              run),
          run);
    } else {
      final found = hasHm(run, 'flash') || rand() < 0.5;
      if (found) {
        final item = _pick(aceRewards, rand);
        final money = (80 * priceScale(_int(out['floor']) - 1)).round();
        _giveItem(out, item);
        out['money'] = _int(out['money']) + money;
        out['pending'] = {'event': {'kind': 'secretFound', 'item': item, 'money': money}};
      } else {
        out['pending'] = {'event': {'kind': 'secretEmpty'}};
      }
    }
    return out;
  }

  /// Escolhe o caminho: batalha (o encontro do andar) ou, sem batalha, Poké Mart, Centro Pokémon e eventos. Igual ao site.
  /// O contador de shiny da corrida: os que apareceram nas batalhas com selvagens (shinySeen) e os que você pegou
  /// (shinyCaught, os ovos que chocaram shiny também). Vai para o resumo, o histórico e o cartão do treinador. Igual ao site.
  static Json? _countShiny(Json before, Json? out) {
    final enc = out?['encounter'] as Map?;
    if (out == null || enc == null || identical(enc, before['encounter']) || !const ['wild', 'wildboss'].contains(enc['kind'])) return out;
    final n = [for (final f in (enc['foes'] as List?) ?? const []) if ((f as Map)['shiny'] == true) f].length;
    return n == 0 ? out : {...out, 'shinySeen': _int(before['shinySeen'] ?? 0) + n};
  }

  static Json chooseNode(Json run, FactoryData data, int index, [({bool night, bool dusk, String season, int? day})? clock]) =>
      _countShiny(run, _pickNode(run, data, index, clock))!;
  static Json _pickNode(Json run, FactoryData data, int index, [({bool night, bool dusk, String season, int? day})? clock]) {
    final options = (run['route']?['options'] as List?) ?? const [];
    if (index < 0 || index >= options.length || run['encounter'] != null || run['pending'] != null) return run;
    var node = Map<String, dynamic>.from(options[index] as Map);
    if (nodeBlocked(run, node) || gymLocked(data, run, node)) return run;
    final out = _copy(run)..['route'] = null;
    // O Poké Radar: outro caminho quebra a corrente.
    if (run['chain'] != null && node['radar'] != true) out['chain'] = null;
    // Entra no lugar perto da cidade (esgoto, casa assombrada, base vilã...): 10 andares e o chefe dele; depois volta para a cidade.
    if (node['kind'] == 'dungeon') {
      out['leg'] = run['leg'] ?? legOf(run);
      out['dungeon'] = {
        'place': node['place'],
        'scene': node['scene'],
        'start': run['floor'],
        if (run['dungeon'] != null) 'entry': run['dungeon']['entry'] ?? run['dungeon']['start'],
      };
      out['route'] = routeOptions(out, data, _dice(out));
      return out;
    }
    // Sai da água (depois de vencer o chefe do lugar): de volta para onde entrou.
    if (node['kind'] == 'leave') {
      if (run['dungeon'] != null) _leavePlace(run, out);
      out['route'] = routeOptions(out, data, _dice(out));
      return out;
    }
    // O Hidden Grotto: um Pokémon com a habilidade oculta ou um item raro (sem batalha).
    // O reide: uma vez por rota.
    if (node['raid'] != null) out['raidLeg'] = legOf(run);
    if (node['kind'] == 'grotto') {
      out['grottoLeg'] = legOf(run);
      if (followRoll(run, 2891336453) >= grottoMon) {
        final item = grottoItems[(followRoll(run, 1500450271) * grottoItems.length).floor()];
        out['floor'] = _int(out['floor']) + 1;
        out['scene'] = shownScene(run, '${run['route']?['biome'] ?? 'grass'}', data);
        _giveItem(out, item);
        out['pending'] = {
          'event': {'kind': 'grotto', 'item': item}
        };
        return out;
      }
      node = {'kind': 'wild', 'grotto': true};
    }
    final rand = _dice(out);
    final floor = _int(out['floor']);
    final routeBiomeNow = '${run['route']?['biome'] ?? 'grass'}';
    // O item escondido (Dowsing Machine): fica com você quando vencer a batalha desse caminho.
    if (node['hidden'] != null) out['dowsed'] = node['hidden'];
    if (isBattleNode(node)) {
      // O cenário da batalha: o bioma do selvagem, a cidade do ginásio, a Liga (torre) ou a rota.
      final city = node['kind'] == 'boss' && atCity(data, run);
      final scene = (node['biome'] as String?) ?? (city ? (bossOf(data, run)['kind'] == 'gym' ? 'city' : 'tower') : routeBiomeNow);
      out['scene'] = scene;
      // O surto do dia: só nos lugares onde a espécie vive.
      final burst = clock == null ? null : outbreakOf(data, clock.day);
      final burstHere = burst != null && ((data.species[burst]?.elementAtOrNull(6) as List?) ?? const []).contains(scene);
      final when = clock == null ? const <String, dynamic>{} : {'night': clock.night, 'season': clock.season, if (burstHere) 'outbreak': burst};
      // O clima da rota (o mesmo em todos os andares dela) atrai Pokémon diferentes.
      final sky = weatherOf(run, shownScene(run, scene, data), null, data);
      final mist = fieldOf(run, shownScene(run, scene, data), data);
      Json roll() => {
            ...encounterFor(data, floor, rand, node['kind'] == 'boss' ? bossOf(data, out) : null, node['kind'] == 'wildboss',
                {...node, 'biome': scene, 'shiny': ((run['shinyRate'] as num?) ?? 1) * (mealOn(out, 'sandwich') ? sandwichShiny : 1) * (node['radar'] == true ? radarShiny(run['chain'] as Map?) : 1) * (node['call'] == 'rare' ? callShiny : 1), ...when, if (sky.isNotEmpty) 'weather': sky, if (fieldTypes.containsKey(mist)) 'field': mist, ...huntNode(run), if (seasonEvents.containsKey(run['event'])) 'event': run['event']}),
            'scene': scene,
          };
      out['encounter'] = roll();
      // Nuzlocke (cláusula de repetidos): o primeiro selvagem da área não é de uma linha evolutiva que você já teve.
      if (nuzRule(run, 'dupes') && out['encounter']['kind'] == 'wild' && !areaUsed(run)) {
        final had = {for (final id in dexOf(run)) baseForm(data, id)};
        bool dupe() => (out['encounter']['foes'] as List).every((f) => had.contains(baseForm(data, _int(f['id']))));
        for (var k = 0; k < 8 && dupe(); k++) {
          out['encounter'] = roll();
        }
      }
      // O Poké Radar (a espécie da corrente) e o Hidden Grotto (a habilidade oculta): um só, sem horda.
      if (node['radar'] == true || node['grotto'] == true || node['call'] == 'rare') {
        final f = Map<String, dynamic>.from((out['encounter']['foes'] as List).first as Map);
        final chain = run['chain'] as Map?;
        final id = node['radar'] == true && chain?['id'] != null && data.species[_int(chain!['id'])] != null ? chain['id'] : f['id'];
        final minIv = node['grotto'] == true ? grottoIvs : node['radar'] == true ? radarIvs(_int(chain?['n'] ?? 0)) : callIvs;
        out['encounter'] = {
          ...Map<String, dynamic>.from(out['encounter'] as Map),
          'horde': false,
          'foes': [
            {...f, 'id': id, if (minIv > 0) 'minIv': minIv, if (node['grotto'] == true) 'ha': true}
          ],
          if (node['radar'] == true) 'radar': true else if (node['grotto'] == true) 'grotto': true else 'call': 'rare',
        };
      }
      // O Alfa: um selvagem sozinho, maior e mais forte (o sorteio vem da semente e do andar, sem gastar a sequência).
      final enc = out['encounter'] as Map;
      final one = enc['kind'] == 'wild' && enc['horde'] != true && (enc['foes'] as List).length == 1;
      if (one && node['radar'] != true && node['grotto'] != true && node['call'] == null && _int(out['floor']) >= alphaFloor && followRoll(out, 2654435761) < alphaChance) {
        final f = Map<String, dynamic>.from((enc['foes'] as List).first as Map);
        out['encounter'] = {
          ...Map<String, dynamic>.from(enc),
          'alpha': true,
          'foes': [
            {...f, 'alpha': true, 'level': _int(f['level']) + alphaLevels, 'boost': _round3(((f['boost'] as num?) ?? 0).toDouble() + alphaBoost), 'minIv': math.max(_int(f['minIv'] ?? 0), alphaIvs)}
          ],
        };
      }
      // A Rotação: um treinador de Unova (o sorteio vem da semente e do andar).
      final rotEnc = out['encounter'] as Map;
      if (rotEnc['kind'] == 'trainer' &&
          ((rotEnc['foes'] as List?)?.length ?? 0) >= 3 &&
          rotationRegions.contains(regionOf(data, out)) &&
          _int(out['floor']) >= rotationFloor &&
          followRoll(out, 1103515245) < rotationChance) {
        out['encounter'] = {...Map<String, dynamic>.from(rotEnc), 'rotation': true};
      }
      final region = regionOf(data, out);
      // Black City / White Forest (Unova, uma vez por corrida).
      final bwEnc = Map<String, dynamic>.from(out['encounter'] as Map);
      if (region == 'Unova' && run['blackWhite'] == null && bwEnc['boss'] == null && bwEnc['rotation'] != true && _int(out['floor']) >= bwFloor && followRoll(out, 3266489917) < bwChance) {
        if (blackWhiteOf(run) == 'black' && bwEnc['kind'] == 'trainer') {
          out['encounter'] = {
            ...bwEnc,
            'blackCity': true,
            'foes': [for (final f in bwEnc['foes'] as List) {...Map<String, dynamic>.from(f as Map), 'level': _int(f['level']) + bwLevels, 'iv': math.max(_int(f['iv'] ?? 0), 25)}],
          };
          out['blackWhite'] = 'black';
          out['scene'] = 'town-metro';
        } else if (blackWhiteOf(run) == 'white' && bwEnc['kind'] == 'wild' && bwEnc['horde'] != true) {
          final f = (encounterFor(data, _int(out['floor']) + bwLevels, rand, null, false, {'kind': 'wild', 'rare': true, 'shiny': whiteShiny})['foes'] as List).first;
          out['encounter'] = {...bwEnc, 'whiteForest': true, 'foes': [f]};
          out['blackWhite'] = 'white';
          out['scene'] = 'forest';
        }
      }
      // A Battle Frontier (Hoenn, Sinnoh e Johto): um treinador da rota vira o desafio de um dos prédios.
      final fe = Map<String, dynamic>.from(out['encounter'] as Map);
      if (frontierRegions.contains(region) && fe['kind'] == 'trainer' && fe['rotation'] != true && _int(out['floor']) >= frontierFloor && followRoll(out, 1597334677) < frontierChance) {
        final facility = frontier[(followRoll(out, 2246822519) * frontier.length).floor()];
        if (facility == 'pike') {
          out['encounter'] = null;
          out['pending'] = {'pike': {'enc': fe}};
        } else if (facility == 'arcade') {
          final roll = arcade[(followRoll(out, 3332679573) * arcade.length).floor()];
          final shift = roll == 'weak' ? -3 : roll == 'strong' ? 3 : 0;
          out['encounter'] = {
            ...fe,
            'frontier': 'arcade',
            'arcade': roll,
            'foes': [for (final f in fe['foes'] as List) {...Map<String, dynamic>.from(f as Map), 'level': math.max(2, _int(f['level']) + shift)}],
            if (weatherTypes[roll] != null) 'weather': roll,
          };
          if (roll == 'heal') out['team'] = [for (final m in teamOf(out)) ((m['hp'] as num?) ?? 1) > 0 ? {...m, 'hp': 1} : m];
        } else {
          out['encounter'] = {...fe, 'frontier': facility};
          if (facility == 'pyramid') out['scene'] = 'cave';
        }
      }
      // O Pokémon Dominante (Alola): o desafio do Capitão.
      final te = out['encounter'] as Map?;
      final teBoss = te?['boss'] as Map?;
      if (te != null && totemRegions.contains(region) && teBoss?['kind'] == 'gym' && !kahunas.contains(teBoss?['name']) && (te['foes'] as List).isNotEmpty) {
        final list = te['foes'] as List;
        final ace = Map<String, dynamic>.from(list.last as Map);
        final ally = list.length >= 2 ? list[list.length - 2] : null;
        final totem = {...ace, 'totem': true, 'level': _int(ace['level']) + totemLevels, 'boost': _round3(((ace['boost'] as num?) ?? 0).toDouble() + totemBoost)};
        out['encounter'] = {...Map<String, dynamic>.from(te), 'totem': true, 'foes': [totem, if (ally != null) ally], if (ally != null) 'pair': true};
      }
      // A Ultra Beast (Alola): o Ultra Wormhole no lugar do selvagem.
      final ue = out['encounter'] as Map?;
      if (ue != null &&
          ultraRegions.contains(region) &&
          ue['kind'] == 'wild' &&
          ue['horde'] != true &&
          (ue['foes'] as List).length == 1 &&
          ue['alpha'] != true &&
          ue['radar'] != true &&
          ue['grotto'] != true &&
          ue['call'] == null &&
          _int(out['floor']) >= ultraFloor &&
          followRoll(out, 2891336453) < ultraChance) {
        final f = (ue['foes'] as List).first as Map;
        final id = ultraBeasts[(followRoll(out, 1664525) * ultraBeasts.length).floor()];
        final gift = _int((out['bag'] as Map?)?['beast-ball'] ?? 0) < beastBalls;
        if (gift) out['bag'] = {...Map<String, dynamic>.from((out['bag'] as Map?) ?? const {}), 'beast-ball': beastBalls};
        out['encounter'] = {
          ...Map<String, dynamic>.from(ue),
          'ultra': true,
          if (gift) 'beastBalls': beastBalls,
          'foes': [
            {'id': id, 'level': _int(f['level']) + ultraLevels, 'iv': math.max(_int(f['iv'] ?? 0), 20), 'ev': _int(f['ev'] ?? 0), 'ultra': true}
          ],
        };
        out['scene'] = 'space';
      }
      // Pokémon Sombrios (Orre): um dos Pokémon do treinador.
      final se = out['encounter'] as Map?;
      if (se != null && shadowRegions.contains(region) && (se['kind'] == 'trainer' || (se['boss'] as Map?)?['kind'] == 'villain') && _int(out['floor']) >= 3 && followRoll(out, 4093082899) < shadowChance) {
        final list = se['foes'] as List;
        final k = list.length - 1;
        out['encounter'] = {...Map<String, dynamic>.from(se), 'foes': [for (var i = 0; i < list.length; i++) i == k ? {...Map<String, dynamic>.from(list[i] as Map), 'shadow': true} : list[i]]};
      }
      if (out['encounter'] == null) return out;
      _countHunt(data, out);
      // O capanga do plano da equipe vilã (vencendo, o plano atrasa).
      if (node['plot'] != null) out['encounter'] = {...Map<String, dynamic>.from(out['encounter'] as Map), 'plot': node['plot']};
      // Cada capítulo do plano atrapalhado: o chefe da equipe vem plotLevels nível abaixo.
      final plotRun = run['plot'] as Map?;
      final foiled = plotRun?['region'] == run['boss']['region'] ? ((plotRun!['foiled'] as List?)?.length ?? 0) : 0;
      if (node['kind'] == 'boss' && foiled > 0 && (out['encounter']['boss'] as Map?)?['kind'] == 'villain') {
        out['encounter'] = {
          ...Map<String, dynamic>.from(out['encounter'] as Map),
          'foiled': foiled,
          'foes': [for (final f in out['encounter']['foes'] as List) {...Map<String, dynamic>.from(f as Map), 'level': math.max(1, _int(f['level']) - foiled * plotLevels)}],
        };
      }
      // O lendário do lugar e o que dormia no caminho: vencendo (ou capturando), o lugar ou a rota seguem.
      if (node['placeLegend'] == true) out['encounter'] = {...Map<String, dynamic>.from(out['encounter'] as Map), 'placeLegend': true};
      if (node['quest'] == true) out['encounter'] = {...Map<String, dynamic>.from(out['encounter'] as Map), 'quest': true};
      if (node['blocker'] != null) out['encounter'] = {...Map<String, dynamic>.from(out['encounter'] as Map), 'blocker': true};
      if (node['around'] == true) out['blockLeg'] = legOf(run);
      // A revanche: o Campeão vencido, com o time do andar de agora (e mais forte).
      if (node['kind'] == 'rematch') {
        out['encounter'] = {...encounterFor(data, floor + rematchFloors, rand, rematchBoss(data, run)), 'kind': 'rematch', 'scene': scene};
      }
      // O chefe do lugar: um treinador forte do lugar, alguns andares à frente (sempre deixa um item).
      if (node['kind'] == 'dboss') {
        // No começo ele não é um muro (as primeiras corridas paravam todas no andar 9): só 1 nível acima e poucos Pokémon.
        final early = _int(out['floor']) < dbossGimmickFloor;
        out['encounter'] = {
          ...encounterFor(data, floor + (early ? 1 : 3), rand, null, false, {'kind': 'ace', 'biome': scene, 'shiny': run['shinyRate'] ?? 1, if (early) 'gentle': true}),
          'kind': 'dboss',
          'scene': scene,
        };
        final all = [...(out['encounter']['foes'] as List)];
        final foes = all.sublist(math.max(0, all.length - dbossTeam(_int(out['floor']))));
        // O mais forte dele usa uma mecânica (Mega, Gigantamax, Tera...), mas só a partir de dbossGimmickFloor.
        if (!early) foes[foes.length - 1] = bossGimmick(data, Map<String, dynamic>.from(foes.last as Map), rand);
        out['encounter'] = {...out['encounter'] as Map, 'foes': foes};
      }
      // O rival de surpresa: o time dele no andar de agora (não conta como o da história).
      if (node['kind'] == 'rival') {
        final rocket = node['rocket'] == true;
        out['encounter'] = {...encounterFor(data, floor, rand, rocket ? rocketBoss(data, run) : rivalBoss(data, run)), 'kind': 'rival', 'scene': scene};
        out[rocket ? 'rocketLeg' : 'rivalLeg'] = legOf(run);
      }
      // Dupla de treinadores: dois treinadores juntos (os dois times na mesma batalha).
      if (node['kind'] == 'trainer' && !scene.startsWith('base-') && rand() < doubleChance) {
        final second = encounterFor(data, floor, rand, null, false, {...node, 'biome': scene, 'shiny': run['shinyRate'] ?? 1, ...when, if (seasonEvents.containsKey(run['event'])) 'event': run['event']});
        out['encounter'] = {
          ...out['encounter'] as Map<String, dynamic>,
          // Até 3 de cada (a batalha tem no máximo 6 de cada lado).
          'foes': [...(out['encounter']['foes'] as List).take(pairTeam), ...(second['foes'] as List).take(pairTeam)],
          'pair': true,
        };
      }
      // Os selvagens e os treinadores do caminho na forma da região (e com o degrau do jogo da corrida).
      out['encounter'] = wildForms(wildItems(rivalPayback(rivalGrowth(detourFoes(tierFoes(regionalEncounter(data, run, Map<String, dynamic>.from(out['encounter'] as Map)), run), run), run), run, data), out, data), out, data);
      // O cenário próprio do lugar (loja, cassino, escola...), se ele tiver. Igual ao site.
      out['scene'] = shownScene(run, '${out['scene']}', data);
      out['encounter'] = {...out['encounter'] as Map<String, dynamic>, 'scene': shownScene(run, '${out['encounter']['scene'] ?? out['scene']}', data)};
      return out;
    }
    // As ações da rota que abrem um caminho (pescar, a árvore, o mel pronto, o Radar, a bicicleta, Cut, Rock Smash,
    // Strength): o caminho aberto é o deste andar (escolhido na hora).
    if (node['kind'] == 'act') {
      final here = {..._copy(run), 'route': {...Map<String, dynamic>.from(run['route'] as Map), 'options': [for (final o in options) if (!identical(o, options[index])) o]}};
      final act = node['act'];
      final opened = act == 'fish'
          ? fishPath(here, data)
          : act == 'headbutt'
              ? headbuttPath(here)
              : act == 'honey'
                  ? honeyPath(here)
                  : act == 'radar'
                      ? radarPath(here)
                      : act == 'bike'
                          ? bikePath(here, data)
                          : act == 'cut'
                              ? cutPath(here)
                              : act == 'smash'
                                  ? smashPath(here)
                                  : act == 'strength'
                                      ? strengthPath(here)
                                      : null;
      if (opened != null) return chooseNode(opened, data, ((opened['route'] as Map)['options'] as List).length - 1, clock);
    }
    // Um lugar da cidade (a troca, a loja de departamentos, o cassino, o tutor, os presentes...): você entra nele neste
    // andar e faz o que tem lá; o andar conta quando sai (leaveVisit).
    if (node['kind'] == 'visit') return {...run, 'visiting': node['place']};
    // O evento em cadeia: começa no mesmo andar (o andar só conta quando ele acaba).
    if (node['kind'] == 'chain' && chains.containsKey(node['chain'])) {
      out['saga'] = {'id': node['chain']};
      // O torneio relâmpago: uma vez por região (o prêmio pode ser uma Master Ball).
      if (node['chain'] == 'tourney') out['tourneys'] = [...((run['tourneys'] as List?) ?? const []), run['boss']?['region']];
      // A história do jogo: uma vez por corrida.
      if (storyChains.containsKey(node['chain'])) out['stories'] = [...((run['stories'] as List?) ?? const []), node['chain']];
      out['pending'] = {'chain': chainStep(out, '${node['chain']}', 'ask')};
      return out;
    }
    out['floor'] = floor + 1;
    // O cenário de onde você está (Poké Mart e Centro na cidade).
    // Na rota não tem Poké Mart nem Centro: o vendedor ambulante e quem cura ficam no próprio lugar.
    out['scene'] = shownScene(run, routeBiomeNow, data);
    // Na cidade, o Poké Mart é a loja dela (o estoque da cidade) e o Centro tem o PC.
    final inCity = run['route']?['town'] == true;
    // Usou a loja, o comerciante ou a cura: não aparece mais nesta cidade (ou rota).
    if (onceEvents.contains(node['kind'])) out['used'] = {'key': _usedKey(run, inCity), 'kinds': [...usedHere(run, inCity), node['kind']]};
    final cityShop = (run['town'] as Map?)?['shop'];
    if (node['kind'] == 'mart') {
      out['pending'] = {'mart': true, if (inCity) 'town': true, 'shop': inCity && cityShop != null ? cityShop : _pickShop(rand, data, floor, 10, run['townMap'] == true)};
    } else if (node['kind'] == 'merchant') {
      // O comerciante ambulante: poucas coisas, mas sempre um item raro (o da mochila dele).
      final shop = _pickShop(rand, data, floor, 5, run['townMap'] == true);
      final rare = [for (final id in merchantItems) if (id != 'master-ball' && !shop.contains(id)) id];
      out['pending'] = {'mart': true, 'merchant': true, 'shop': [...shop, _pick(rare, rand)]};
    } else if (node['kind'] == 'daycare') {
      // A Creche: dá para deixar um Pokémon (ou buscar o que está lá) neste andar.
      out['pending'] = {
        'event': {'kind': 'daycare'}
      };
    } else if (node['kind'] == 'act') {
      // As ações sem batalha: passar o mel, o vaso de frutas, o acampamento e virar a tela (o Inkay).
      final here = {..._copy(run), 'route': Map<String, dynamic>.from(run['route'] as Map)};
      final act = node['act'];
      final ready = berryReady(run);
      Json? done;
      if (act == 'honey') {
        done = slatherHoney(here);
      } else if (act == 'berry') {
        done = ready ? harvestBerry(here) : plantBerry(here, data);
      } else if (act == 'camp') {
        done = campMeal(here, campMeal(here, 'curry') != null ? 'curry' : 'sandwich');
      } else if (act == 'flip') {
        done = flipScreen(here);
      }
      if (done != null) {
        for (final k in ['honey', 'honeyLeg', 'berry', 'harvested', 'stash', 'bag', 'tokens', 'campLeg', 'meal', 'team', 'flip']) {
          if (jsonEncode(done[k]) != jsonEncode(here[k])) out[k] = done[k];
        }
      }
      out['pending'] = {
        'event': {'kind': 'act', 'act': act, if (act == 'berry') 'harvest': ready, if (act == 'camp' && done != null) 'meal': (done['meal'] as Map)['kind']}
      };
    } else if (node['kind'] == 'safari') {
      out['money'] = ((run['money'] as num?) ?? 0).toInt() - safariFee;
      out['safaris'] = ((run['safaris'] as num?) ?? 0).toInt() + 1;
      out['safariLeg'] = legOf(run);
      out['pending'] = {'safari': _safariNext({'balls': safariBalls, 'left': safariEncounters, 'caught': 0, 'mon': null, 'mood': null}, out, data, rand)};
    } else if (node['kind'] == 'trade') {
      // Troca: alguém da rota oferece um Pokémon (você escolhe quem dar; ele vem tradeLevels acima).
      final offer = (regionalEncounter(data, run, encounterFor(data, floor + 1, rand, null, false, {'kind': 'wild', 'biome': run['route']?['biome'], 'shiny': run['shinyRate'] ?? 1}))['foes'] as List).first as Map;
      out['pending'] = {'trade': {'id': offer['id'], if (offer['shiny'] == true) 'shiny': true}};
    } else if (node['kind'] == 'center') {
      out['team'] = [for (final m in teamOf(out)) {...m, 'hp': 1}];
      out['pending'] = {'center': true, if (inCity) 'town': true};
      if (inCity) out['scene'] = 'center';
    } else if (node['kind'] == 'bike') {
      // De bicicleta: passa o andar sem batalha (e sem prêmio).
      out['pending'] = {
        'event': {'kind': 'bike'}
      };
    } else if (node['kind'] == 'clue') {
      // A pista do lendário: mais uma (com todas, o covil aparece na próxima rota).
      final quest = legendQuest(data, run);
      final clues = math.min(questClues, _int(quest?['clues'] ?? 0) + 1);
      out['quest'] = {'region': quest?['region'], 'id': node['target'], 'clues': clues};
      out['pending'] = {
        'event': {'kind': 'clue', 'legend': node['target'], 'clues': clues, 'lair': quest?['lair'] ?? '???'}
      };
    } else if (rand() < choiceChance) {
      // Uma escolha na rota: ajudar alguém, seguir um Pokémon ferido ou entrar numa caverna secreta.
      // A caverna secreta só onde há cavernas (rota de caverna, montanha, vulcão...).
      final kind = _pick(secretBiomes.contains(run['route']?['biome']) ? choiceEvents : [for (final k in choiceEvents) if (k != 'secret') k], rand);
      final scale = priceScale(floor);
      final choice = <String, dynamic>{'kind': kind};
      if (kind == 'help') {
        choice['cost'] = (80 * scale).round();
      } else if (kind == 'bet') {
        // A aposta: dobra ou perde o valor.
        choice['cost'] = (100 * scale).round();
      } else if (kind == 'merchant') {
        // O mercador misterioso: um item raro, caro.
        choice['cost'] = (250 * scale).round();
        choice['item'] = _pick(merchantItems, rand);
      } else if (kind == 'injured') {
        // O Pokémon ferido: curado com uma poção, ele se junta ao time.
        final mon = (regionalEncounter(data, run, encounterFor(data, floor + 1, rand, null, false, {'kind': 'wild', 'biome': run['route']?['biome'], 'shiny': run['shinyRate'] ?? 1}))['foes'] as List).first as Map;
        choice['mon'] = {'id': mon['id'], 'level': mon['level'], if (mon['shiny'] == true) 'shiny': true};
      }
      out['pending'] = {'choice': choice};
    } else {
      final kind = _pick(events, rand);
      final event = <String, dynamic>{'kind': kind};
      if (kind == 'items') {
        // Bolas ou remédios, melhores conforme o andar.
        final item = rand() < 0.5 ? tierPick(ballTiers, floor, 25, rand) : tierPick(healTiers.sublist(0, 3), floor, 20, rand);
        event['item'] = item;
        event['count'] = 2;
        final bag = Map<String, dynamic>.from(out['bag'] as Map);
        bag[item] = ((bag[item] as num?) ?? 0).toInt() + (event['count'] as int);
        out['bag'] = bag;
      } else if (kind == 'money') {
        event['money'] = (60 * priceScale(floor) * (0.5 + rand())).round();
        out['money'] = _int(out['money']) + (event['money'] as int);
      } else if (kind == 'berries') {
        out['team'] = [for (final m in teamOf(out)) hpOf(m) > 0 ? {...m, 'hp': math.min(1, _round3(hpOf(m) + 0.3))} : m];
      } else {
        final t = Map<String, dynamic>.from((out['tokens'] as Map?) ?? const {});
        t['move-tutor'] = ((t['move-tutor'] as num?) ?? 0).toInt() + 1;
        out['tokens'] = t;
      }
      out['pending'] = {'event': event};
    }
    return out;
  }

  /// A captura na batalha (input.capture do motor): só com selvagens. Igual ao site.
  static Json? captureFor(Json run, FactoryData data) {
    final encounter = run['encounter'] as Map?;
    final kind = encounter?['kind'];
    if (kind != 'wild' && kind != 'wildboss') return null;
    // No reide não se joga bola: vencendo, ele é seu.
    if (encounter?['raid'] != null) return null;
    // Nuzlocke: um capturado por área (a rota, a cidade e cada lugar contam separados).
    if (run['nuzlocke'] == true && areaUsed(run) && !(nuzRule(run, 'shinyClause') && ((encounter?['foes'] as List?) ?? const []).any((f) => f['shiny'] == true))) {
      return null;
    }
    // Nuzlocke sem lendários: lendários e míticos não podem ser capturados.
    if (nuzRule(run, 'noLegendary') && foesOf(run).any((f) => const [1, 2].contains(data.speciesOf(_int(f['id']))?.elementAtOrNull(2)))) return null;
    // Monotipo: só quem tem um tipo do inicial.
    final mono = run['mono'] as List?;
    if (mono != null && !foesOf(run).any((f) => (((data.speciesOf(_int(f['id']))?.elementAtOrNull(4) as List?) ?? const []).any(mono.contains)))) return null;
    return {
      'rates': [for (final f in foesOf(run)) ((data.speciesOf(_int(f['id']))?.elementAtOrNull(5) as num?) ?? 45).toInt()],
      'dusk': darkBiomes.contains(encounter?['biome']),
      if (run['encounter']?['ultra'] == true) 'beast': true,
      'dex': dexOf(run).length,
      if (run['catchBonus'] != null || mealOn(run, 'sandwich')) 'bonus': ((run['catchBonus'] as num?) ?? 0) + (mealOn(run, 'sandwich') ? sandwichCatch : 0),
    };
  }

  /// O que aparece no andar: chefe da história, chefe sem treinador (wild: Mega, Gigantamax ou lendário), selvagem ou treinador.
  /// node: o caminho escolhido no mapa (selvagem do bioma, treinador ou treinador forte). Igual ao site.
  /// Os eventos de época (como os dos jogos): pela data, sozinhos. Halloween traz mais Fantasma e Sombrio; o Natal, Gelo;
  /// as férias de verão, Água; os Namorados, Fada; o aniversário dos Pokémon (27 de fevereiro), o dobro de shiny. A tela
  /// guarda o de hoje na corrida (run['event']) e o sorteio usa esse (os dias não mudam o resultado dos testes). Igual ao site.
  static const seasonEvents = <String, ({String icon, String label, String help, List<String> types, int shiny, (int, int) from, (int, int) to})>{
    'halloween': (icon: '🎃', label: 'Halloween', help: 'Mais Pokémon Fantasma e Sombrio', types: ['ghost', 'dark'], shiny: 1, from: (10, 20), to: (11, 3)),
    'natal': (icon: '🎄', label: 'Natal', help: 'Mais Pokémon de Gelo', types: ['ice'], shiny: 1, from: (12, 15), to: (1, 6)),
    'verao': (icon: '🏖️', label: 'Férias de verão', help: 'Mais Pokémon de Água', types: ['water'], shiny: 1, from: (1, 7), to: (2, 9)),
    'namorados': (icon: '💗', label: 'Dia dos Namorados', help: 'Mais Pokémon Fada', types: ['fairy'], shiny: 1, from: (2, 10), to: (2, 16)),
    'aniversario': (icon: '🎂', label: 'Aniversário dos Pokémon', help: 'O dobro de chance de shiny', types: [], shiny: 2, from: (2, 24), to: (3, 2)),
  };

  /// O evento de hoje (mês, dia) ou null.
  static String? eventOn(int month, int day) {
    final at = month * 100 + day;
    for (final e in seasonEvents.entries) {
      final a = e.value.from.$1 * 100 + e.value.from.$2, b = e.value.to.$1 * 100 + e.value.to.$2;
      if (a <= b ? at >= a && at <= b : at >= a || at <= b) return e.key;
    }
    return null;
  }

  /// Os eventos comemorativos (como as distribuições oficiais): fora da corrida, enquanto o evento está no ar, dá para
  /// resgatar um Pokémon shiny, que vira inicial shiny (uma vez por evento a cada ano). As datas são as do país do
  /// aparelho; a Páscoa e o Ano Novo Lunar mudam todo ano. dates: {país: ((mês, dia), (mês, dia))}. Igual ao site.
  static const giftEvents = <String, ({String icon, String label, int mon, (int, int)? from, (int, int)? to, bool easter, bool lunar, Map<String, ((int, int), (int, int))> dates})>{
    'ano-novo': (icon: '🎆', label: 'Ano Novo', mon: 133, from: (12, 31), to: (1, 7), easter: false, lunar: false, dates: {}),
    'ano-lunar': (icon: '🧧', label: 'Ano Novo Lunar', mon: 147, from: null, to: null, easter: false, lunar: true, dates: {}),
    'namorados': (icon: '💘', label: 'Dia dos Namorados', mon: 370, from: (2, 10), to: (2, 16), easter: false, lunar: false, dates: {'BR': ((6, 9), (6, 15))}),
    'dia-pokemon': (icon: '🎂', label: 'Dia do Pokémon', mon: 151, from: (2, 24), to: (3, 2), easter: false, lunar: false, dates: {}),
    'pascoa': (icon: '🐣', label: 'Páscoa', mon: 175, from: null, to: null, easter: true, lunar: false, dates: {}),
    'terra': (icon: '🌍', label: 'Dia da Terra', mon: 251, from: (4, 18), to: (4, 25), easter: false, lunar: false, dates: {}),
    'criancas': (icon: '🎏', label: 'Dia das Crianças', mon: 129, from: (5, 29), to: (6, 4), easter: false, lunar: false, dates: {
      'JP': ((5, 2), (5, 8)), 'KR': ((5, 2), (5, 8)), 'BR': ((10, 9), (10, 15)), 'MX': ((4, 27), (5, 3)), 'TR': ((4, 20), (4, 26)), 'IN': ((11, 11), (11, 17)),
    }),
    'filme': (icon: '🎬', label: 'Filme de verão', mon: 385, from: (7, 10), to: (7, 24), easter: false, lunar: false, dates: {}),
    'pikachu': (icon: '⚡', label: 'Pikachu Outbreak', mon: 172, from: (8, 8), to: (8, 14), easter: false, lunar: false, dates: {}),
    'mundial': (icon: '🏆', label: 'Campeonato Mundial', mon: 443, from: (8, 20), to: (8, 31), easter: false, lunar: false, dates: {}),
    'halloween': (icon: '🎃', label: 'Halloween', mon: 92, from: (10, 25), to: (11, 2), easter: false, lunar: false, dates: {}),
    'lancamento': (icon: '🆕', label: 'Lançamento dos jogos novos', mon: 374, from: (11, 15), to: (11, 25), easter: false, lunar: false, dates: {}),
    'natal': (icon: '🎄', label: 'Natal', mon: 225, from: (12, 15), to: (12, 30), easter: false, lunar: false, dates: {}),
  };
  /// O Ano Novo Lunar de cada ano (mês, dia).
  static const lunarNewYear = <int, (int, int)>{
    2024: (2, 10), 2025: (1, 29), 2026: (2, 17), 2027: (2, 6), 2028: (1, 26), 2029: (2, 13), 2030: (2, 3), 2031: (1, 23), 2032: (2, 11),
    2033: (1, 31), 2034: (2, 19), 2035: (2, 8), 2036: (1, 28), 2037: (2, 15), 2038: (2, 4), 2039: (1, 24), 2040: (2, 12),
  };
  /// Onde a Páscoa é a ortodoxa (o calendário juliano).
  static const orthodox = ['GR', 'RU', 'UA', 'RO', 'BG', 'RS', 'CY', 'GE', 'MK', 'BY', 'MD', 'ME'];

  /// A Páscoa do ano: a ocidental ou, nos países ortodoxos, a ortodoxa.
  static DateTime easterOf(int year, [String? country]) {
    if (orthodox.contains(country)) {
      final a = year % 4, b = year % 7, c = year % 19, d = (19 * c + 15) % 30, e = (2 * a + 4 * b - d + 34) % 7;
      // Juliano → gregoriano (13 dias, de 1900 a 2099).
      return DateTime.utc(year, (d + e + 114) ~/ 31, (d + e + 114) % 31 + 1).add(const Duration(days: 13));
    }
    final a = year % 19, b = year ~/ 100, c = year % 100, d = b ~/ 4, e = b % 4, f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30, i = c ~/ 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) ~/ 451;
    return DateTime.utc(year, (h + l - 7 * m + 114) ~/ 31, (h + l - 7 * m + 114) % 31 + 1);
  }

  /// O começo e o fim do evento que começa no ano year, no país country.
  static (DateTime, DateTime)? giftWindow(String id, int year, [String? country]) {
    final e = giftEvents[id];
    if (e == null) return null;
    if (e.easter) {
      final day = easterOf(year, country);
      return (day.subtract(const Duration(days: 6)), day.add(const Duration(days: 1)));
    }
    if (e.lunar) {
      final (m, d) = lunarNewYear[year] ?? (2, 1);
      final day = DateTime.utc(year, m, d);
      return (day.subtract(const Duration(days: 3)), day.add(const Duration(days: 7)));
    }
    final (from, to) = e.dates[country] ?? (e.from!, e.to!);
    final wraps = to.$1 * 100 + to.$2 < from.$1 * 100 + from.$2;
    return (DateTime.utc(year, from.$1, from.$2), DateTime.utc(wraps ? year + 1 : year, to.$1, to.$2));
  }

  /// Os eventos comemorativos no ar no dia (ano, mês, dia) no país: [{id, key, mon}] (key: o evento e o ano dele).
  static List<Json> giftEventsOn(int year, int month, int day, [String? country]) {
    final today = DateTime.utc(year, month, day);
    return [
      for (final id in giftEvents.keys)
        for (final y in [year - 1, year].where((y) {
          final w = giftWindow(id, y, country);
          return w != null && !today.isBefore(w.$1) && !today.isAfter(w.$2);
        }).take(1))
          {'id': id, 'key': '$id:$y', 'mon': giftEvents[id]!.mon},
    ];
  }

  /// Resgata o presente do evento (key de giftEventsOn): vira inicial shiny. null se já pegou, se ainda não tem inicial ou se não dá.
  static Json? redeemGift(Json factory, FactoryData data, String key) {
    final e = giftEvents[key.split(':').first];
    if (e == null || data.species[e.mon] == null || freePick(factory) || ((factory['giftsTaken'] as List?) ?? const []).contains(key)) return null;
    return {...unlockShiny(factory, data, {'id': e.mon, 'shiny': true}), 'giftsTaken': [...((factory['giftsTaken'] as List?) ?? const []), key]};
  }

  static Json encounterFor(FactoryData data, int floor, double Function() rand, [Json? boss, bool wild = false, Json? node]) {
    final level = math.max(2, foeLevelAt(floor) + (rand() * 2).floor());
    final iv = foeIvsAt(floor), ev = foeEvsAt(floor);
    // Evoluídos só a partir do nível em que evoluem (abaixo dele, a forma anterior).
    Json foe(int id, int lvl, [Json extra = const {}]) =>
        {'id': devolve(data, id, math.max(2, lvl)), 'level': math.max(2, lvl), 'iv': iv, 'ev': ev, ...extra};
    // O chefe de um lugar sem treinadores (mar, cavernas de gelo, lava...): o Pokémon forte de lá, raro e acima do nível
    // (dá para capturar).
    if (wild && node?['area'] == true) {
      final f = Map<String, dynamic>.from(
          (encounterFor(data, floor + 3, rand, null, false, {'kind': 'wild', 'biome': node!['biome'], 'rare': true, 'shiny': node['shiny']})['foes'] as List).first as Map);
      return {
        'kind': 'wildboss',
        'area': true,
        'foes': [
          bossGimmick(data, {...f, 'iv': math.max(31, _int(f['iv'])), 'ev': (_int(f['ev']) * 1.25).round()}, rand)
        ],
      };
    }
    if (wild) {
      // Chefe sem treinador: dá para capturar; a Mega deixa a Mega Pedra.
      final r = rand();
      final strong = {'iv': math.max(31, iv), 'ev': (ev * 1.25).round()};
      int id;
      Json extra;
      // Mega e Gigantamax só dos que já chegaram ao nível em que evoluem; senão, um lendário.
      bool fits(int sid) => minLevelOf(data, sid) <= _bossLevel(data, floor, sid, level + 3);
      final megas = (data.megas.keys.toList()..sort()).where(fits).toList();
      final gmax = data.gmax.where(fits).toList();
      if (node?['legend'] != null) {
        // O lendário da região (na rota para a Liga) ou o mítico (evento raro).
        id = _int(node!['legend']);
        // O lendário que foge: com o HP que ficou da última vez.
        extra = {
          'title': 'legend',
          if (node['mythic'] == true) 'mythic': true,
          if (node['roam'] == true) 'roam': true,
          if (node['roam'] == true && node['roamHp'] != null) 'hpRatio': node['roamHp'],
        };
      } else if (node?['raid'] == 'max' && gmax.isNotEmpty) {
        // O Reide Dynamax: um Gigantamax (o mais forte do andar).
        id = _pick(gmax, rand);
        extra = {'gimmick': 'dmax', 'title': 'gmax'};
      } else if (node?['raid'] == 'tera') {
        // O Reide Tera: um Pokémon forte (não lendário) Terastalizado num tipo ao acaso.
        final strongMons = [for (final e in data.species.entries) if (_int(e.value[2]) == 0 && _int(e.value[1]) >= 480 && fits(e.key)) e.key];
        id = _pick(strongMons.isNotEmpty ? strongMons : [for (final e in data.species.entries) if (_int(e.value[2]) == 0) e.key], rand);
        extra = {'gimmick': 'tera', 'tera': _pick(teraTypes, rand), 'title': 'tera'};
      } else {
        // O chefe sem treinador: Mega (wildBossOdds mega), Gigantamax (gmax) ou, mais raro, um lendário (o resto). Sem
        // Mega nem Gigantamax no nível (os primeiros andares), um Pokémon forte (nunca um lendário fora da vez).
        final want = node?['pick'] ?? (r < wildBossOdds['mega']! ? 'mega' : r < wildBossOdds['mega']! + wildBossOdds['gmax']! ? 'gmax' : 'legend');
        final mythicIds = want == 'mythic' ? [for (final x in mythics) if (data.species.containsKey(x)) x] : const <int>[];
        final pick = want == 'mega' && megas.isNotEmpty
            ? 'mega'
            : want == 'gmax' && gmax.isNotEmpty
                ? 'gmax'
                : want == 'legend'
                    ? 'legend'
                    : want == 'mythic' && mythicIds.isNotEmpty
                        ? 'mythic'
                    : megas.isNotEmpty
                        ? 'mega'
                        : gmax.isNotEmpty
                            ? 'gmax'
                            : 'strong';
        if (pick == 'mega') {
          id = _pick(megas, rand);
          final stone = _pick(data.megas[id]!, rand)[0] as String;
          extra = {'item': stone, 'gimmick': 'mega', 'title': 'mega'};
        } else if (pick == 'gmax') {
          id = _pick(gmax, rand);
          extra = {'gimmick': 'dmax', 'title': 'gmax'};
        } else if (pick == 'mythic') {
          id = _pick(mythicIds, rand);
          extra = {'title': 'legend', 'mythic': true};
        } else if (pick == 'legend') {
          final legends = [for (final e in data.species.entries) if (_int(e.value[2]) == 1 || _int(e.value[2]) == 2) e.key];
          id = _pick(legends, rand);
          extra = {'title': 'legend'};
        } else {
          final strongMons = [for (final e in data.species.entries) if (_int(e.value[2]) == 0 && _int(e.value[1]) >= 480 && fits(e.key)) e.key];
          id = _pick(strongMons.isNotEmpty ? strongMons : [for (final e in data.species.entries) if (_int(e.value[2]) == 0) e.key], rand);
          extra = {'title': 'strong'};
        }
      }
      // O lendário do lugar e o que dorme no caminho vêm na forma deles (o Gyarados vermelho é Gyarados, o Snorlax é Snorlax).
      final lvl = math.max(_bossLevel(data, floor, id, level + 3), node?['legend'] != null ? minLevelOf(data, id) : 0) + (node?['raid'] != null ? 2 * _int(node!['stars'] ?? 1) : 0);
      // O reide: o chefe com muito mais HP (raidHp) e as estrelas.
      return {
        'kind': 'wildboss',
        if (node?['raid'] != null) 'raid': node!['raid'],
        if (node?['raid'] != null) 'stars': node!['stars'] ?? 1,
        'foes': [foe(id, lvl, {...strong, ...extra, if (node?['raid'] != null) 'raidHp': raidHp, if (rand() < shinyChance * _shinyRate(node) || node?['forceShiny'] == true) 'shiny': true})],
      };
    }
    if (boss != null) {
      // Os times dos chefes são de Pokémon evoluídos: quem é mais forte que as espécies do andar vem com nível menor.
      // Antes do andar 10, sem o bônus de nível (o rival aparece cedo, como no começo dos jogos).
      // Antes do andar 10, o rival vem só com um Pokémon, sem IVs e EVs a mais (como no começo dos jogos).
      final early = floor < 10;
      final bonus = early ? 0 : const {'gym': 2, 'rival': 2, 'villain': 3, 'elite': 6, 'champion': 9}[boss['kind']] ?? 2;
      final full = bossTeam(boss, floor);
      // No começo, o rival só com o inicial dele (o oficial do jogo; sem inicial no time, o mais forte). Igual ao site.
      final lines = {for (final id in data.starters) ...starterLine(data, id)};
      final team = early && boss['kind'] == 'rival' ? [full.firstWhere(lines.contains, orElse: () => full.last)] : full;
      int levelOf(int id, int i) => _bossLevel(data, floor, id, level + bonus + (i == team.length - 1 && !early ? 1 : 0));

      final foes = [
        for (var i = 0; i < team.length; i++) foe(team[i], levelOf(team[i], i), early ? const <String, dynamic>{} : {'iv': math.max(31, iv), 'ev': (ev * 1.25).round()})
      ];
      // A partir do andar 10, cada Pokémon do chefe segura um item de verdade (Leftovers, Life Orb, Choice...).
      if (floor >= 10) {
        for (final f in foes) {
          f['item'] = _pick(foeItems, rand);
        }
      }
      // guest: não é o rival do jogo (Red, Cynthia...); pair: dois treinadores juntos (Jessie e James), em dupla.
      return {
        'kind': 'boss', 'foes': foes,
        if (boss['pair'] == true) 'pair': true,
        'boss': {'id': boss['id'], 'name': boss['name'], 'trainer': boss['trainer'], 'kind': boss['kind'], 'region': boss['region'], 'game': boss['game'],
          if (boss['guest'] == true) 'guest': true},
      };
    }
    // Lendários só aparecem como chefes (wild).
    final kind = (node?['kind'] as String?) ?? (rand() < 0.35 ? 'trainer' : 'wild');
    // Nos primeiros andares, nada de Fantasma (imune aos golpes Normal que os iniciais têm no começo).
    final entries = [
      for (final e in data.species.entries)
        if ((floor >= 8 || !(e.value.length > 4 && (e.value[4] as List).contains('ghost'))) && minLevelOf(data, e.key) <= level)
          (id: e.key, bst: _int(e.value[1]), rarity: _int(e.value[2]), rate: _int(e.value.elementAtOrNull(5) ?? 45))
    ];
    final budget = speciesBudget(floor);
    // As formas que acabaram de poder aparecer (até freshLevels acima do nível em que existem): entram mesmo com a
    // força abaixo da faixa do andar. Sem isso, formas do meio fracas que só existem tarde (Pikachu, Marowak, Lampent...)
    // nunca apareciam: quando a força cabia, o nível ainda era baixo; quando o nível chegava, a faixa já tinha passado.
    final fresh = {
      for (final p in entries)
        if (minLevelOf(data, p.id) > 1 && level - minLevelOf(data, p.id) <= freshLevels) p.id,
    };
    // A chance de cada espécie segue a raridade dela (a taxa de captura); os treinadores com menos diferença (raiz).
    // Os tipos do lugar aparecem bem mais (routeTypeWeight; nos treinadores, routeTypeTrainer).
    // À noite, mais Fantasma e Sombrio; em cada estação, os tipos dela (node.night, node.season: o relógio de quem joga).
    // O clima da rota também: com chuva, mais Água, Elétrico e Inseto; com sol, Fogo, Planta e Terra; areia, Pedra, Terra e Aço; neve, Gelo.
    final drawn = [...?weatherTypes[node?['weather']], ...?fieldTypes[node?['field']], ...?seasonEvents[node?['event']]?.types];
    final types = biomes[node?['biome']] == null
        ? null
        : [...biomes[node!['biome']]!, if (node['night'] == true) ...nightTypes, ...?seasonTypes[node['season']], ...drawn];
    bool pulled(int id) => drawn.isNotEmpty && ((data.species[id]?.elementAtOrNull(4) as List?) ?? const []).any(drawn.contains);
    bool local(int id) => types != null && ((data.species[id]?.elementAtOrNull(4) as List?) ?? const []).any(types.contains);
    int pick(List<({int id, int bst, int rarity, int rate})> pool, [bool trainer = false]) {
      final fit = [for (final p in pool) if (p.bst <= budget && (p.bst >= math.min(budget, 600) - 160 || fresh.contains(p.id))) p];
      final near = [...pool]..sort((a, b) {
          final d = (a.bst - budget).abs().compareTo((b.bst - budget).abs());
          return d != 0 ? d : a.id.compareTo(b.id);
        });
      final list = fit.isNotEmpty ? fit : near.take(20).toList();
      return _pickWeighted(list, [
        for (final p in list) trainer ? math.sqrt(p.rate) * (local(p.id) ? routeTypeTrainer : 1) : p.rate.toDouble() * (local(p.id) ? routeTypeWeight : 1) * (pulled(p.id) ? weatherWeight : 1)
      ], rand).id;
    }

    final common = [for (final p in entries) if (p.rarity == 0 || p.rarity == 3) p];
    if (kind == 'trainer' || kind == 'ace') {
      // O treinador forte: um Pokémon a mais, 2 níveis acima, mais EVs; sempre deixa um item.
      final ace = kind == 'ace';
      // gentle: o treinador forte do fim da rota no começo (dboss antes de dbossGimmickFloor): sem os níveis e os IVs/EVs a mais.
      final strong = ace && node?['gentle'] != true;
      final count = math.min(maxTeam, 1 + floor ~/ 12 + (rand() < 0.3 ? 1 : 0) + (ace ? 1 : 0));
      final Json extra = strong ? {'iv': math.max(iv, 20), 'ev': (ev * 1.15).round()} : const {};
      // Na base de uma equipe vilã: capangas com os Pokémon da equipe.
      final nodeBiome = '${node?['biome'] ?? ''}';
      final grunt = node?['grunt'] as String? ?? (nodeBiome.startsWith('base-') ? nodeBiome.substring(5) : null);
      final gruntPool = grunt == null ? null : teamPokemon[grunt];
      final foes = <Json>[];
      for (var i = 0; i < count; i++) {
        final id = gruntPool != null ? _pick(gruntPool, rand) : pick(common, true);
        foes.add(foe(id, level + (strong ? 2 : 0) - (rand() * 3).floor(), extra));
      }
      // O mais forte do treinador forte segura um item de verdade (a partir do andar 15).
      if (ace && floor >= 15) foes.last['item'] = _pick(foeItems, rand);
      return {'kind': kind, 'foes': foes, 'trainerSeed': (rand() * 1e9).floor(), if (ace) 'reward': _pick(aceRewards, rand), if (grunt != null) 'grunt': grunt};
    }
    // Selvagem: só os que vivem no lugar (o habitat de cada espécie: dos locais de encontro dos jogos; no fundo do mar,
    // só quem vive debaixo d'água); sem habitat nos dados, pelos tipos do lugar; sem nenhum, qualquer um.
    final place = node?['biome'];
    final habitat = place == null ? const <({int id, int bst, int rarity, int rate})>[] : [for (final p in common) if (((data.species[p.id]?.elementAtOrNull(6) as List?) ?? const []).contains(place)) p];
    // De dia, os da noite não aparecem (e o contrário); se só sobrariam eles, ficam.
    final asleep = node?['night'] == null ? const <int>[] : node!['night'] == true ? dayOnly : nightOnly;
    final awake = [for (final p in habitat) if (!asleep.contains(p.id)) p];
    final lives = awake.isNotEmpty ? awake : habitat;
    // Com clima, quem é dos tipos dele vem para a rota mesmo sem viver nela (a neve traz os de Gelo, a chuva os de Água...).
    final guests = drawn.isNotEmpty && lives.isNotEmpty
        ? [for (final p in common) if (!lives.contains(p) && ((data.species[p.id]?.elementAtOrNull(4) as List?) ?? const []).any(drawn.contains)) p]
        : const <({int id, int bst, int rarity, int rate})>[];
    final native = lives.isNotEmpty ? [...lives, ...guests] : types == null ? const <({int id, int bst, int rarity, int rate})>[] : [for (final p in common) if (local(p.id)) p];
    // Seguindo o Pokémon ferido: um raro do lugar (taxa de captura baixa).
    final rare = node?['rare'] == true ? [for (final p in (native.isNotEmpty ? native : common)) if (p.rate <= 75) p] : const <({int id, int bst, int rarity, int rate})>[];
    // Chuva de meteoros: um Clefairy (da linha dele, pelo nível), com mais chance de ser shiny.
    final meteor = node?['meteor'] == true;
    // O surto do dia: a espécie dele aparece muito (e mais shiny).
    final burst = node?['outbreak'] != null && !meteor && node?['rare'] != true && rand() < outbreakShare;
    // Pescando: só os de Água, e a vara decide quem vem (Old Rod os comuns, Good Rod os do meio, Super Rod os raros).
    final fish = node?['fish'] != null ? _fishPool(data, common, _int(node!['fish'])) : const <({int id, int bst, int rarity, int rate})>[];
    // Na árvore (Headbutt ou mel): os Pokémon que só caem dela.
    final tree = node?['tree'] != null ? [for (final t in treeMons[node!['tree']] ?? const <int>[]) if (data.species[t] != null) t] : const <int>[];
    final id = burst
        ? devolve(data, _int(node!['outbreak']), level)
        : meteor
            ? devolve(data, 36, level)
            : tree.isNotEmpty
                ? _pick(tree, rand)
                : fish.isNotEmpty
                    ? pick(fish)
                    : pick(rare.isNotEmpty ? rare : native.isNotEmpty ? native : common);
    // A horda: cinco iguais, mais fracos, de uma vez (mais XP e cinco chances de shiny).
    final hidden = node?['hidden'] != null && node?['hidden'] != false;
    final special = burst || meteor || node?['rare'] == true || node?['fish'] != null || node?['tree'] != null || hidden;
    if (!special && floor >= hordeFloor && rand() < hordeChance) {
      final rate = shinyChance * _shinyRate(node) * _huntBoost(data, node, id);
      return {
        'kind': kind,
        'foes': [for (var k = 0; k < hordeSize; k++) foe(id, math.max(2, level - hordeLevels), rand() < rate ? {'shiny': true} : const {})],
        'horde': true,
        if (node?['biome'] != null) 'biome': node!['biome'],
      };
    }
    return {
      'kind': kind,
      'foes': [
        foe(id, level,
            rand() < shinyChance * _shinyRate(node) * (seasonEvents[node?['event']]?.shiny ?? 1) * (meteor ? 8 : 1) * (burst ? outbreakShiny : 1) * (node?['tree'] == 'honey' ? honeyShiny : 1) * _huntBoost(data, node, id) ? {'shiny': true} : const {})
      ],
      if (node?['biome'] != null) 'biome': node!['biome'],
      if (meteor) 'meteor': true,
    };
  }

  /// Os modos da corrida (além do Nuzlocke): monotipo (só captura quem tem um tipo do inicial), sem itens (começa com a
  /// Bolsa vazia) e formas regionais (os selvagens na forma regional de qualquer região). Igual ao site.
  static const runModes = ['mono', 'noItems', 'regionalAll'];

  /// As regras do Nuzlocke que dá para escolher (sempre valem: quem desmaia vai embora e só um capturado por área).
  /// (id, ícone, texto). Igual ao site.
  static const nuzlockeRules = [
    ('noBattleItems', '🎒', 'Sem itens na batalha: poções e afins só fora dela (as Poké Balls valem)'),
    ('dupes', '🧬', 'Cláusula de repetidos: o primeiro da área nunca é de uma linha evolutiva que você já teve'),
    ('shinyClause', '✨', 'Cláusula do shiny: um shiny pode ser capturado mesmo depois do primeiro da área'),
    ('setMode', '🔁', 'Modo Set: sem trocar de graça quando o adversário cai'),
    ('firstOnly', '1️⃣', 'Só o primeiro encontro: se o primeiro selvagem da área desmaiar, a área acabou'),
    ('levelCap', '📏', 'Limite de nível: ninguém passa do nível do mais forte do próximo líder'),
    ('leaderCount', '👥', 'Contra o líder (e a Liga): no máximo a mesma quantidade de Pokémon que ele tem'),
    ('noLegendary', '🚫', 'Sem lendários: lendários e míticos não podem ser capturados'),
    ('noHeldItems', '💍', 'Sem itens de segurar: o time luta sem itens'),
  ];

  /// As que já vêm ligadas.
  static const nuzlockeDefault = {'noBattleItems', 'dupes', 'shinyClause', 'firstOnly'};

  /// A regra está ligada nesta corrida (corridas antigas do Nuzlocke: nenhuma).
  static bool nuzRule(Json? run, String rule) => run?['nuzlocke'] == true && ((run?['nuzRules'] as List?) ?? const []).contains(rule);

  /// O limite de nível do time: o nível do próximo chefe (com os desvios vencidos) mais levelGap; no Nuzlocke com a
  /// regra do limite, só 1 acima. O XP para nele (na batalha e no fim do andar), e as cartas de nível e o Rare Candy
  /// também: o time não dispara na frente dos adversários. Igual ao site.
  static const levelGap = 5;
  static int? levelCapOf(FactoryData data, Json run) {
    final region = (run['boss'] as Map?)?['region'];
    if (region is! int || region < 0 || region >= data.bosses.length) return null;
    final boss = targetOf(data, run);
    final floor = math.max(_int(run['floor']), legOf(run) + cityBoss);
    return foeLevelAt(floor) +
        (floor < 10 ? 0 : const {'gym': 2, 'elite': 6, 'champion': 9}[boss['kind']] ?? 2) +
        detourLift(run) +
        (nuzRule(run, 'levelCap') ? 1 : levelGap);
  }

  static Json? startRun(Json factory, FactoryData data, int id, int seed,
      {bool shiny = false, bool nuzlocke = false, Set<String>? nuzRules, String? weekly, String? rule, Set<String> modes = const {}}) {
    // Na corrida da semana, o inicial é o da semana (o mesmo para todos).
    if (weekly == null && (!startersOf(factory, data).contains(id) || (shiny && !shiniesOf(factory).contains(id)))) return null;
    // As melhorias compradas com moedas.
    int up(String k) => upgradeValue(factory, k);
    final run = <String, dynamic>{
      'seed': seed & 0xFFFFFFFF, 'floor': 1, 'money': up('money') + fxTotal(factory, 'money'), 'defeated': 0, 'bosses': 0,
      'bag': {
        ...startBag, 'poke-ball': startBag['poke-ball']! + up('balls'), 'potion': startBag['potion']! + up('potions'), 'revive': startBag['revive']! + up('revive'),
        if (up('greatBalls') > 0) 'great-ball': up('greatBalls'),
        if (up('rope') > 0) 'escape-rope': up('rope'),
      },
      'team': <Json>[], 'teamBoost': _zero(), 'mult': {'money': 1, 'exp': _round3(1 + up('exp') / 100), 'shop': _round3(1 - math.min(maxDiscount, up('shop') + fxTotal(factory, 'discount')) / 100)},
      'cards': <String>[], 'boss': {'region': 0, 'step': 0}, 'played': <String>[],
      if (up('cards') > 0) 'cardCount': 3 + up('cards'),
      if (up('reroll') + fxTotal(factory, 'reroll') > 0) 'rerolls': up('reroll') + fxTotal(factory, 'reroll'),
      // A melhoria grande e os nós da trilha (até maxShinyRate).
      if (up('shiny') + fxTotal(factory, 'shiny') > 0 || factory['charm'] == true)
        'shinyRate': math.min(maxShinyRate, 1 + up('shiny') + fxTotal(factory, 'shiny')) * (factory['charm'] == true ? shinyCharm : 1),
      if (factory['hunt'] is Map) 'hunt': _int((factory['hunt'] as Map)['id']),
      if (factory['hunt'] is Map) 'huntCount': _int((factory['hunt'] as Map)['count'] ?? 0),
      if (((factory['legends'] as List?) ?? const []).isNotEmpty) 'legends': [...(factory['legends'] as List)],
      'tms': <String, dynamic>{}, 'tokens': {'move-tutor': 0, 'move-reminder': 0}, 'stash': <String>[], 'dmax': up('dmax') > 0, 'tera': up('tera') > 0, 'expShare': up('expShare') > 0,
      'leg': 1, 'route': null, 'encounter': null, 'pending': null,
      if (up('map') > 0) 'townMap': true,
      // Cura depois de cada vitória (% do HP de quem está de pé).
      if (fxTotal(factory, 'heal') > 0) 'winHeal': math.min(maxWinHeal, fxTotal(factory, 'heal')),
      // Captura mais fácil (% a mais na taxa de captura, com qualquer Poké Ball).
      if (fxTotal(factory, 'catch') > 0) 'catchBonus': math.min(maxCatch, fxTotal(factory, 'catch')),
      // O inicial (o rival escolhe o que tem vantagem sobre ele).
      'starter': id,
      // Nuzlocke: quem desmaia vai embora e só um capturado por área (rota, cidade e cada lugar).
      if (nuzlocke) ...{'nuzlocke': true, 'nuzRules': [for (final r in nuzlockeRules) if ((nuzRules ?? nuzlockeDefault).contains(r.$1)) r.$1]},
      // A corrida da semana (a semana e a regra dela).
      if (weekly != null) ...{'weekly': weekly, 'rule': rule ?? 'normal'},
    };
    // Regra da semana "sem itens": começa com a Bolsa vazia.
    // A árvore grande: itens, bônus, XP, dinheiro e fichas (na ordem das melhorias). Igual ao site.
    for (final e in upgradeFx.entries) {
      final v = up(e.key);
      if (v == 0) continue;
      final (kind, arg) = e.value;
      switch (kind) {
        case 'bag':
          run['bag'] = {...Map<String, dynamic>.from(run['bag'] as Map), arg: (((run['bag'] as Map)[arg] as num?) ?? 0).toInt() + v};
        case 'stash':
          // Um por nível (os nós da trilha dão vários).
          run['stash'] = [...run['stash'] as List, for (var i = 0; i < v; i++) arg];
        case 'token':
          run['tokens'] = {...Map<String, dynamic>.from(run['tokens'] as Map), arg: (((run['tokens'] as Map)[arg] as num?) ?? 0).toInt() + v};
        case 'boost':
          run['teamBoost'] = {...Map<String, dynamic>.from(run['teamBoost'] as Map), arg: _round3(((run['teamBoost'] as Map)[arg] as num) + v / 100)};
        case 'boostAll':
          run['teamBoost'] = {for (final st in stats) st: _round3(((run['teamBoost'] as Map)[st] as num) + v / 100)};
        case 'mult':
          run['mult'] = {...Map<String, dynamic>.from(run['mult'] as Map), arg: _round3(((run['mult'] as Map)[arg] as num) + v / 100)};
      }
    }
    if (rule == 'noItems' || modes.contains('noItems')) run['bag'] = {for (final k in (run['bag'] as Map).keys) k: 0};
    if (modes.contains('noItems')) run['noItems'] = true;
    if (modes.contains('mono')) run['mono'] = [for (final t in (data.speciesOf(id)?.elementAtOrNull(4) as List?) ?? const []) '$t'];
    if (modes.contains('regionalAll')) run['regionalAll'] = true;
    final rand = _dice(run);
    // O inicial vem com IVs bons (15 a 31; com a Genética, mais).
    run['team'] = [newMon(id, startLevel + up('level') + math.min(maxStartLevel, fxTotal(factory, 'level')), rand, math.min(31, 15 + up('ivs') + fxTotal(factory, 'ivs')), shiny)];
    // A corrida começa num jogo (não numa expansão: ela vem depois do jogo dela).
    final firsts = [for (var i = 0; i < data.bosses.length; i++) if (data.bosses[i]['after'] == null) i];
    run['boss'] = {'region': firsts[(rand() * firsts.length).floor()], 'step': 0};
    run['played'] = [data.bosses[_int(run['boss']['region'])]['region']];
    run['route'] = routeOptions(run, data, rand);
    run['mission'] = newMission(run, data, rand);
    return run;
  }

  static List<Json> teamOf(Json run) => [for (final m in run['team'] as List) Map<String, dynamic>.from(m as Map)];
  static List<Json> foesOf(Json run) => [for (final f in (run['encounter']?['foes'] as List?) ?? const []) Map<String, dynamic>.from(f as Map)];
  static double _mult(Json run, String k) => ((run['mult'] as Map)[k] as num).toDouble();
  static double hpOf(Map mon) => ((mon['hp'] as num?) ?? 1).toDouble();
  static Map<String, int> bagOf(Json run) => {for (final id in bagItems) id: (((run['bag'] as Map?)?[id] as num?) ?? 0).toInt()};
  static Json? routeOf(Json run) => run['route'] == null ? null : Map<String, dynamic>.from(run['route'] as Map);

  /// O próximo chefe: depois do Campeão, a história de outra região (uma que ainda não saiu). Igual ao site.
  static (Json, List<String>) _nextBoss(Json run, FactoryData data, double Function() rand) {
    final region = _int(run['boss']['region']);
    final step = _int(run['boss']['step']) + 1;
    var played = [for (final x in (run['played'] as List?) ?? const []) '$x'];
    if (step < (data.bosses[region]['leaders'] as List).length) return ({'region': region, 'step': step}, played);
    // A expansão (DLC) vem logo depois do jogo dela; sem o jogo dela jogado, ela não sai.
    final dlc = [for (var i = 0; i < data.bosses.length; i++) if ([data.bosses[region]['region'], data.bosses[region]['game']].contains(data.bosses[i]['after']) && !played.contains(data.bosses[i]['region'])) i];
    if (dlc.isNotEmpty) return ({'region': dlc.first, 'step': 0}, [...played, '${data.bosses[dlc.first]['region']}']);
    var options = [for (var i = 0; i < data.bosses.length; i++) if (!played.contains(data.bosses[i]['region']) && data.bosses[i]['after'] == null) i];
    if (options.isEmpty) {
      played = [];
      options = [for (var i = 0; i < data.bosses.length; i++) if (data.bosses[i]['region'] != data.bosses[region]['region'] && data.bosses[i]['after'] == null) i];
    }
    if (options.isEmpty) options = [region];
    final next = _pick(options, rand);
    return ({'region': next, 'step': 0}, [...played, '${data.bosses[next]['region']}']);
  }

  /// O texto da história para a região e o momento ({0}: o nome do chefe).
  /// As línguas das cenas, na ordem de cada fala em tool/factory_scenes.py.
  static const sceneLangs = ['pt', 'en', 'fr', 'es'];

  /// As cenas da história (tool/factory_scenes.py): kind 'city' (ao chegar na cidade, key = a cidade) ou
  /// 'before'/'last'/'after' (antes, no meio e depois da luta, key = "Nome@Cidade"). [[quem fala, texto]]. Igual ao site.
  static List<(String, String)> sceneLines(FactoryData data, String region, String kind, String key, [String lang = 'pt']) {
    // As do jogo ("Kanto|Red/Blue") e, se ele não tiver a fala, as da região. Sem a língua: o inglês (e o português).
    List? pick(Map? s) => kind == 'city' ? ((s?['cities'] as Map?)?[key] as List?) : (((s?['bosses'] as Map?)?[key] as Map?)?[kind] as List?);
    final list = pick(data.scenes[region] as Map?) ?? pick(data.scenes[region.split('|').first] as Map?);
    final i = math.max(0, sceneLangs.indexOf(lang));
    return [
      for (final l in list ?? const [])
        ('${(l as List)[0]}', '${l.length > 1 + i ? l[1 + i] : l.length > 2 ? l[2] : l[1]}')
    ];
  }

  /// A chave das cenas e da história de um chefe (ou de um jogo da lista de chefes): "Região|Jogo". Igual ao site.
  static String sceneRegion(Map? b) => b?['game'] != null ? '${b!['region']}|${b['game']}' : '${b?['region'] ?? ''}';

  /// A cidade do chefe de agora na corrida (a chave das cenas dele).
  static String? bossCity(FactoryData data, Json? run) {
    final r = run?['boss'] as Map?;
    if (r == null) return null;
    final g = data.bosses.elementAtOrNull(_int(r['region']));
    final l = (g?['leaders'] as List?)?.elementAtOrNull(_int(r['step'])) as Map?;
    return l?['city'] as String?;
  }

  static String storyLine(FactoryData data, String region, String key, [String name = '']) =>
      (data.stories[region]?[key] ?? data.stories[region.split('|').first]?[key] ?? '').replaceFirst('{0}', name);

  /// Venceu o andar. hp: a parte do HP de cada um do time (na ordem da
  /// corrida) no fim da batalha; bag: a Bolsa que sobrou; captured: capturou o
  /// selvagem na batalha (entra no time). Igual ao site.
  static Json winFloor(Json run, FactoryData data,
      {List<double>? hp,
      Map<String, int>? bag,
      bool captured = false,
      int? capturedIndex,
      List<List<int>>? fought,
      List<int>? gained,
      List<int>? crits,
      String? ball,
      bool? night,
      bool? dusk,
      bool fled = false,
      double? foeHp,
      List<String?>? stolen}) {
    final out = _copy(run);
    final team0 = teamOf(out);
    // Depois de cada vitória, a cura da árvore (só em quem está de pé).
    // Lá no fundo (winHealFloor), mais winHealPct%: os treinadores vêm com o time todo e o desgaste não pode decidir a corrida.
    final winHeal = ((run['winHeal'] as num?) ?? 0).toInt() + (_int(run['floor']) >= winHealFloor ? winHealPct : 0);
    double healed(double h) => h > 0 && winHeal > 0 ? math.min(1.0, _round3(h + winHeal / 100)) : h;
    out['team'] = [for (var i = 0; i < team0.length; i++) {...team0[i], 'hp': healed(hp != null && i < hp.length ? hp[i] : hpOf(team0[i]))}];
    // A Escape Rope não entra na batalha: fica a da Bolsa.
    // Nuzlocke sem itens na batalha: da batalha só voltam as Poké Balls (o resto ficou guardado na Bolsa).
    final runBag = Map<String, dynamic>.from(run['bag'] as Map);
    final bagAfter = bag != null && nuzRule(run, 'noBattleItems') ? {...runBag, for (final id in ballIds) id: bag[id] ?? runBag[id] ?? 0} : (bag ?? runBag);
    out['bag'] = {...bagAfter, 'escape-rope': (runBag['escape-rope'] as num?)?.toInt() ?? 0};
    final rand = _dice(out);
    final kind = run['encounter']['kind'] as String;
    // O lendário que foge: se fugiu, não conta como derrotado (o HP dele fica para a próxima).
    final allFoes = foesOf(run);
    final roamer = allFoes.isNotEmpty && allFoes.first['roam'] == true ? _int(allFoes.first['id']) : null;
    final foes = fled ? <Json>[] : allFoes;
    final factor = expFactor(kind);
    final arcadeRoll = run['encounter']['arcade'];
    final moneyFactor = (kind == 'boss' || kind == 'wildboss' || kind == 'rematch' || kind == 'rival' || kind == 'dboss' ? 3 : kind == 'ace' ? 2.5 : kind == 'trainer' ? 2 : 1) *
        (run['encounter']['blackCity'] == true ? blackMoney : 1) *
        (arcadeRoll == 'jackpot' ? 3 : arcadeRoll == 'strong' ? 2 : 1);
    var money = 0;
    // XP e EVs de cada derrotado: para quem lutou contra ele (fought[j]: posições na corrida) e, com o Exp. Share, para o resto do time.
    final team = teamOf(out);
    final gains = List.filled(team.length, 0);
    final evs = [for (final _ in team) _zero()];
    for (var j = 0; j < foes.length; j++) {
      final f = foes[j];
      money += ((_int(f['level']) * 6 + 10) * moneyFactor * _mult(out, 'money') * earlyMoney(_int(run['floor']))).floor();
      final yields = (data.speciesOf(_int(f['id'])))?.elementAtOrNull(3) as List? ?? const [0, 0, 0, 0, 0, 0];
      final shares = expShares(out, data, f, fought != null && j < fought.length ? fought[j] : null, factor);
      for (var i = 0; i < team.length; i++) {
        if (shares[i] == 0) continue;
        gains[i] += shares[i];
        for (var k = 0; k < stats.length; k++) {
          // Com Pokérus, o dobro de EVs (como nos jogos).
          evs[i][stats[k]] = (evs[i][stats[k]] as int) + _int(yields[k]) * 3 * (team[i]['pokerus'] != null ? 2 : 1);
        }
      }
    }
    // O XP que cada um já ganhou na luta (a batalha dá na hora, ao derrubar cada adversário): vale esse. Igual ao site.
    if (gained != null) {
      for (var i = 0; i < gained.length && i < gains.length; i++) {
        gains[i] = gained[i];
      }
    }
    // Nuzlocke com limite de nível: o XP para no nível do limite.
    final cap = levelCapOf(data, run);
    if (cap != null) {
      final now = teamOf(out);
      for (var i = 0; i < gains.length && i < now.length; i++) {
        final exp0 = ((now[i]['exp'] as num?) ?? expAt(_int(now[i]['level']))).toInt();
        gains[i] = math.max(0, math.min(gains[i], expAt(cap) - exp0));
      }
    }
    final levels = <Json>[];
    final exp = gains.fold(0, math.max);
    final before = [...team];
    final purified = <int>[];
    for (var i = 0; i < team.length; i++) {
      var m = team[i];
      if (gains[i] == 0) continue;
      if (_int(m['shadow'] ?? 0) > 0 && !fled) {
        final left = _int(m['shadow']) - 1;
        final stored = _int(m['shadowExp'] ?? 0) + gains[i];
        if (left > 0) {
          team[i] = {...m, 'shadow': left, 'shadowExp': stored};
          continue;
        }
        // Purificado: volta a ganhar XP e recebe todo o que guardou.
        purified.add(i);
        gains[i] = stored;
        m = {...m}..remove('shadow')..remove('shadowExp');
      }
      final (mon, from, evolved) = _gainExp({...m, 'evs': _add(m['evs'] as Map?, evs[i])}, gains[i], data, rand, regionOf(data, run), night);
      if (_int(mon['level']) > from || evolved != null) levels.add({'index': i, 'from': from, 'to': mon['level'], 'evolved': evolved});
      // O XP da corrida inteira (para o MVP do resumo no fim). Igual ao site.
      team[i] = {...mon, 'xpRun': _int(m['xpRun'] ?? 0) + gains[i]};
    }
    // O Nincada que virou Ninjask deixa o Shedinja (com vaga no time).
    final grown = withShedinja(out, before, team, rand);
    final shed = grown.length > team.length;
    team.addAll(grown.skip(team.length));
    // Amizade: quem está de pé ganha um ponto (quem vai na frente, o que segue você, ganha dois); quem desmaiou perde um.
    // Com friendEvolve, os que evoluem por amizade evoluem (Riolu e Budew só de dia; Chingling e Snom só à noite).
    final first = battleOrder(run).firstOrNull;
    for (var i = 0; i < team.length; i++) {
      final m = team[i];
      if (hpOf(m) <= 0) {
        if (_int(m['friendship'] ?? 0) != 0) team[i] = {...m, 'friendship': _int(m['friendship']) - 1};
        continue;
      }
      final friendship = math.min(friendMax, _int(m['friendship'] ?? 0) + (i == first ? 2 : 1));
      final to = friendEvos[_int(m['id'])];
      if (to == null || friendship < friendEvolve || !timeFits(friendTime[_int(m['id'])], night)) {
        team[i] = {...m, 'friendship': friendship};
        continue;
      }
      final fairy = _int(m['id']) == 133 && [for (final x in (m['moves'] as List?) ?? const []) '$x'].any(fairyMoves.contains);
      final id = fairy ? 700 : to is List ? to[night == true ? 1 : 0] as int : to as int;
      out['friendEvos'] = ((out['friendEvos'] as num?) ?? 0).toInt() + 1;
      levels.add({'index': i, 'from': m['level'], 'to': m['level'], 'evolved': id, 'friend': true});
      team[i] = {...m, 'id': id, 'friendship': friendship};
    }
    // As moedas de Gimmighoul (o sorteio vem da semente e do andar).
    final coinRate = coinChance * (team.any((m) => _int(m['id']) == 999) ? 2 : 1);
    final coins = !fled && followRoll(run, 4093082899) < coinRate ? coinMin + (followRoll(run, 3332679573) * (coinMax - coinMin + 1)).floor() : 0;
    if (coins > 0) out['gimmiCoins'] = _int(run['gimmiCoins'] ?? 0) + coins;
    // O fóssil achado (na caverna, na montanha, no deserto...): o laboratório da próxima cidade revive.
    final fossilList = fossilsOf(data, run);
    final String? fossilFound = !fled && fossilScenes.contains(_sceneBase('${run['scene'] ?? ''}')) && followRoll(run, 2246822519) < fossilChance && fossilList.isNotEmpty ? fossilList[(followRoll(run, 3266489917) * fossilList.length).floor()] : null;
    if (fossilFound != null) out['fossils'] = [...((run['fossils'] as List?) ?? const []), fossilFound];
    // O Lycanroc na forma da hora: de dia o do Meio-Dia, à noite o da Meia-Noite, no crepúsculo o do Crepúsculo.
    for (var i = 0; i < team.length; i++) {
      final from = _int(team[i]['id']);
      final id = timeEvolve(from, night, dusk);
      if (id == from || !levels.any((l) => l['index'] == i && l['evolved'] == from)) continue;
      for (var k = 0; k < levels.length; k++) {
        if (levels[k]['index'] == i && levels[k]['evolved'] == from) levels[k] = {...levels[k], 'evolved': id};
      }
      team[i] = {...team[i], 'id': id};
    }
    // Evoluções especiais (Inkay com a tela virada, Pancham com um Sombrio no time, Farfetch'd de Galar com 3 críticos).
    var flipped = false;
    final now = {...out, 'team': [...team]};
    for (var i = 0; i < team.length; i++) {
      final m = (now['team'] as List)[i] as Json;
      if (hpOf(m) <= 0) continue;
      final id = specialEvolution(data, now, m, crits != null && i < crits.length ? crits[i] : 0, regionOf(data, run));
      if (id == null) continue;
      if (evolutionsOf(data, m, regionOf(data, run)).any((e) => specialEvos[e[0]] == 'flip')) flipped = true;
      // O Gholdengo gasta as moedas.
      if (specialEvos[id] == 'coins') now['gimmiCoins'] = out['gimmiCoins'] = _int(out['gimmiCoins'] ?? 0) - gimmiCoins;
      final at = levels.indexWhere((l) => l['index'] == i && l['friend'] != true);
      if (at >= 0) {
        levels[at] = {...levels[at], 'evolved': id};
      } else {
        levels.add({'index': i, 'from': m['level'], 'to': m['level'], 'evolved': id});
      }
      team[i] = {...team[i], 'id': id};
    }
    if (flipped) out.remove('flip');
    // Os Exp. Candy do reide (pelas estrelas).
    final candy = run['encounter']?['raid'] != null && !fled ? raidCandy(run['encounter']['stars']) : null;
    if (candy != null) out['candies'] = {...Map<String, dynamic>.from((run['candies'] as Map?) ?? const {}), candy.$1: _int((run['candies'] as Map?)?[candy.$1] ?? 0) + candy.$2};
    // O Reide Tera: as Tera Shards do tipo do chefe.
    if (raidShards(run) > 0 && !fled) {
      final type = '${((run['encounter']['foes'] as List).first as Map)['tera']}';
      final shards = Map<String, dynamic>.from((run['teraShards'] as Map?) ?? const {});
      shards[type] = _int(shards[type] ?? 0) + raidShards(run);
      out['teraShards'] = shards;
    }
    // O Pokérus: raro; passa para os vizinhos no time e some em pokerusFloors andares (o dobro de EVs fica). Igual ao site.
    final pokerus = _pokerusStep(team, run);
    // Pickup: quem tem acha um item de vez em quando (melhor conforme o andar).
    final picked = <Json>[];
    for (final m in team) {
      if (hpOf(m) > 0 && pickup.contains(_int(m['id'])) && rand() < pickupChance) {
        final item = pickupItems[math.min(pickupItems.length - 1, (rand() * math.min(pickupItems.length.toDouble(), 2 + _int(run['floor']) / 10)).floor())];
        final bagNow = Map<String, dynamic>.from(out['bag'] as Map);
        out['bag'] = {...bagNow, item: ((bagNow[item] as num?) ?? 0).toInt() + 1};
        picked.add({'id': m['id'], 'item': item});
      }
    }
    // O Pokémon que segue você (quem vai na frente) às vezes acha um item também; o dobro se ele já gosta muito de
    // você (a amizade que faz evoluir). Igual ao site.
    final order = battleOrder(run);
    if (order.isNotEmpty && order.first < team.length) {
      final lead = team[order.first];
      final chance = followFind * (_int(lead['friendship'] ?? 0) >= friendEvolve ? 2 : 1);
      // O sorteio vem da semente e do andar (sem gastar a sequência da corrida).
      if (hpOf(lead) > 0 && followRoll(run, 2654435769) < chance) {
        final item = pickupItems[math.min(pickupItems.length - 1, (followRoll(run, 1597334677) * math.min(pickupItems.length.toDouble(), 2 + _int(run['floor']) / 10)).floor())];
        final bagNow = Map<String, dynamic>.from(out['bag'] as Map);
        out['bag'] = {...bagNow, item: ((bagNow[item] as num?) ?? 0).toInt() + 1};
        picked.add({'id': lead['id'], 'item': item, 'follow': true});
      }
    }
    // Nuzlocke: quem desmaiou vai embora (para sempre).
    final fallenMons = run['nuzlocke'] == true ? [for (final m in team) if (hpOf(m) <= 0) m] : const <Json>[];
    final lost = [for (final m in fallenMons) m['id']];
    // Nuzlocke: o encontro desta área já foi (capturado agora; a área é a da batalha, antes de subir de andar).
    // Cláusula do shiny: o shiny não gasta o encontro da área.
    // Só o primeiro encontro: o primeiro selvagem da área gasta a área mesmo sem ser capturado.
    if (run['nuzlocke'] == true &&
        (captured || (nuzRule(run, 'firstOnly') && kind == 'wild')) &&
        (kind == 'wild' || kind == 'wildboss') &&
        !(nuzRule(run, 'shinyClause') && foes.any((f) => f['shiny'] == true))) {
      out['caughtArea'] = nuzlockeArea(run);
      out['caughtAreas'] = {...((run['caughtAreas'] as List?) ?? const []), nuzlockeArea(run)}.toList();
    }
    if (lost.isNotEmpty && lost.length < team.length) team.removeWhere((m) => hpOf(m) <= 0);
    if (lost.isNotEmpty) out['fallen'] = _int(run['fallen'] ?? 0) + lost.length;
    // O memorial do Nuzlocke: quem caiu, o nível e o andar (como os jogadores anotam). Igual ao site.
    if (lost.isNotEmpty) {
      out['memorial'] = [
        ...((run['memorial'] as List?) ?? const []),
        for (final m in fallenMons)
          {'id': m['id'], 'level': m['level'], 'floor': _int(run['floor']), if (m['nick'] != null) 'nick': m['nick'], if (m['shiny'] == true) 'shiny': true},
      ];
    }
    if (run['encounter']['meteor'] == true) out['meteors'] = ((run['meteors'] as num?) ?? 0).toInt() + 1;
    out['team'] = team;
    out['money'] = _int(out['money']) + money;
    out['defeated'] = _int(out['defeated']) + foes.length;
    // No evento em cadeia, o andar conta uma vez só (na primeira vitória dele).
    if ((run['saga'] as Map?)?['paid'] != true) out['floor'] = _int(out['floor']) + 1;
    String? drop, story;
    if ((kind == 'boss' || kind == 'wildboss') && !fled) out['bosses'] = ((out['bosses'] as num?) ?? 0).toInt() + 1;
    if (roamer != null) {
      final region = _regionName(data, run);
      out['roamer'] = fled ? {'id': roamer, 'region': region, 'hp': _round3(math.max(0.01, foeHp ?? 1))} : {'id': roamer, 'region': region, 'done': captured ? 'caught' : 'fainted'};
    }
    // A missão do lendário: capturado (no covil ou em qualquer lugar), cumprida; no covil sem capturar, falta mais uma pista.
    final legendFoe = kind == 'wildboss' && !fled && foes.isNotEmpty ? (capturedIndex != null && capturedIndex >= 0 && capturedIndex < foes.length ? foes[capturedIndex] : foes.first) : null;
    final questDone = captured && legendFoe != null && _questCaught(data, run, out, _int(legendFoe['id'])) ? _int(legendFoe['id']) : null;
    final questFight = run['encounter']['quest'] == true;
    if (questDone != null) {
      out['money'] = _int(out['money']) + questPrize;
      out['quest'] = null;
      _note(out, run, 'l', questDone);
    } else if (questFight) {
      out['quest'] = {'region': _regionName(data, run), 'id': allFoes.isNotEmpty ? allFoes.first['id'] : null, 'clues': questClues - 1};
    }
    // O Poké Radar: vencendo ou capturando, a corrente sobe (outra espécie começa outra).
    // Quem desmaiou nesta batalha vai para o diário.
    for (var i = 0; i < team0.length; i++) {
      if (hpOf(team0[i]) > 0 && !((hp != null && i < hp.length ? hp[i] : hpOf(team0[i])) > 0)) _note(out, run, 'f', team0[i]['id']);
    }
    // A Heart Scale dos selvagens: o Luvdisc sempre; nas rotas de água, às vezes.
    var scale = false;
    if (kind == 'wild' &&
        !fled &&
        (foes.any((f) => _int(f['id']) == scaleMon) || (scaleBiomes.contains(run['route']?['biome'] ?? run['scene']) && followRoll(run, 2147483629) < scaleChance))) {
      out['scales'] = _int(run['scales'] ?? 0) + 1;
      scale = true;
    }
    if (run['encounter']['radar'] == true && !fled && foes.isNotEmpty) {
      final chain = run['chain'] as Map?;
      final id = foes.first['id'];
      out['chain'] = {'id': id, 'n': math.min(radarMax, (chain?['id'] == id ? _int(chain!['n']) : 0) + 1)};
    }
    // O item escondido do caminho (Dowsing Machine).
    final dowsed = run['dowsed'] as String?;
    if (dowsed != null) _giveItem(out, dowsed);
    out['dowsed'] = null;
    // Os itens dos chefes especiais (vão para a conta no fim da corrida, com as moedas).
    final pieces = piecesFor(data, run);
    if (pieces.isNotEmpty) out['pieces'] = _addPieces(piecesOf(run), pieces);
    var champion = false;
    String? hm, key, placeReward;
    Json? badge;
    if (run['encounter']['blocker'] == true) out['blockLeg'] = legOf(run);
    // Venceu a revanche: o Campeão some (até o próximo).
    if (kind == 'rival') out['rivalRaces'] = ((run['rivalRaces'] as num?) ?? 0).toInt() + 1;
    // Venceu o chefe do lugar (ou o vilão na base): volta para a cidade.
    final rarePlace = run['dungeon'] != null && rarePlaces.containsKey(run['dungeon']['place']) && kind == 'wildboss';
    if (run['dungeon'] != null && (kind == 'dboss' || kind == 'boss' || run['encounter']['area'] == true || run['encounter']['placeLegend'] == true || rarePlace)) {
      out['dungeons'] = ((run['dungeons'] as num?) ?? 0).toInt() + 1;
      final place = run['dungeon']['place'];
      if (place != 'base') out['places'] = [...(run['places'] as List? ?? const []), place];
      // O que o lugar deixa (como nos jogos): o item-chave (o Silph Scope, a Poké Flute) e o prêmio da história (a Master Ball da Silph Co.).
      final f = featuresOf(data, run);
      key = _addKey(out, (f['keys'] as Map?)?[place]);
      final prize = (f['rewards'] as Map?)?[place] ?? (place == ferry.id ? ferry.prize : null);
      if (prize != null) {
        _giveItem(out, '$prize');
        placeReward = '$prize';
      }
      // Num lugar da água, dá para seguir para o próximo (o mar depois da praia...); nos outros, volta.
      final onward = waterNext(run['dungeon']['scene'], waterReach(data, run)) != null ||
          (run['dungeon']['scene'] == 'water' && hasWaterfall(data, run) && !(out['places'] as List? ?? const []).contains(waterfallPlace.id));
      if (place != 'base' && onward) {
        out['dungeon'] = {...Map<String, dynamic>.from(run['dungeon'] as Map), 'cleared': true};
      } else {
        _leavePlace(run, out);
      }
    }
    if (kind == 'rematch') {
      out['rematch'] = null;
      out['rematches'] = ((run['rematches'] as num?) ?? 0).toInt() + 1;
    }
    // Na Liga: quantos desmaiaram (vencer a Elite e o Campeão sem nenhum desmaio dá o prêmio leagueFlawless).
    var flawless = false;
    final fightKind = (run['encounter']['boss'] as Map?)?['kind'];
    if (kind == 'boss' && (fightKind == 'elite' || fightKind == 'champion')) {
      var faints = _n(run, 'leagueFaints');
      for (var i = 0; i < team0.length; i++) {
        if (!((hp != null && i < hp.length ? hp[i] : hpOf(team0[i])) > 0)) faints++;
      }
      out['leagueFaints'] = faints;
      if (fightKind == 'champion') {
        out.remove('leagueFaints');
        if (faints == 0) {
          flawless = true;
          _giveItem(out, leagueFlawless);
          out['flawless'] = _n(run, 'flawless') + 1;
        }
      }
    }
    if (kind == 'boss') {
      final beaten = run['encounter']['boss'] as Map;
      // As conquistas (progress): insígnias, ginásio só com o inicial, Campeões.
      if (beaten['kind'] == 'gym') {
        out['badges'] = ((run['badges'] as num?) ?? 0).toInt() + 1;
        if ((run['team'] as List).length == 1) out['soloGym'] = true;
        // As MOs vêm com as insígnias (Cut, Flash, Surf, Rock Smash, Dive, Strength e Waterfall).
        hm = hmBadges[out['badges']];
        if (hm != null && !(run['hms'] as List? ?? const []).contains(hm)) {
          out['hms'] = [...(run['hms'] as List? ?? const []), hm];
        } else {
          hm = null;
        }
        // O item-chave que o ginásio dá (a Squirt Bottle depois da Whitney, em Goldenrod).
        key = _addKey(out, (featuresOf(data, run)['keys'] as Map?)?['gym']) ?? key;
        // O Poké Radar vem com a radarBadges ª insígnia.
        if (out['badges'] == radarBadges) key = _addKey(out, 'poke-radar') ?? key;
        // A insígnia (a cena dela) e o TM do líder, como nos jogos.
        final type = leaderType(data, beaten);
        final tm = gymTmOf(data, type, _int(out['badges']));
        if (tm != null) {
          final tms = Map<String, dynamic>.from((out['tms'] ?? run['tms'] ?? const {}) as Map);
          tms[tm] = _int(tms[tm] ?? 0) + 1;
          out['tms'] = tms;
        }
        // Em Alola, o Kahuna (e o capitão) dá o Z-Crystal do tipo dele: segurando, o Pokémon usa o Z-Move.
        final crystal = _regionName(data, run) == 'Alola' ? data.zcrystals[type] : null;
        if (crystal != null) _giveItem(out, crystal);
        badge = {'name': beaten['name'], 'type': type, if (tm != null) 'tm': tm, if (crystal != null) 'z': crystal};
        _note(out, run, 'b', beaten['name']);
      }
      if (beaten['kind'] == 'champion') {
        out['champions'] = ((run['champions'] as num?) ?? 0).toInt() + 1;
        champion = true;
        _note(out, run, 'w', beaten['name']);
        // O Campeão vencido vai querer revanche na região seguinte.
        out['rematch'] = {'region': run['boss']['region']};
      }
      // O rival: as falas mudam conforme ele perde.
      if (beaten['kind'] == 'rival') out['rivalWins'] = ((run['rivalWins'] as num?) ?? 0).toInt() + 1;
      // Acabou de lutar com o rival da história: ele não aparece de surpresa de novo nesta rota.
      if (beaten['kind'] == 'rival' && run['encounter']['kind'] == 'boss' && beaten['guest'] != true) out['rivalLeg'] = legOf(run);
      // Venceu o chefe da cidade (ou da Liga): começa a rota seguinte (num lugar que se liga ao da rota que acabou).
      if (_cityKinds.contains(beaten['kind'])) {
        out['prevBiome'] = routeBiome(data, {...run, 'dungeon': null});
        out['leg'] = out['floor'];
        out.remove('detour');
        out.remove('back');
        out.remove('places');
        out['town'] = null;
      }
      final (boss, played) = _nextBoss(out, data, rand);
      // Acabou a história da região: o fim dela e o começo da próxima.
      if (boss['step'] == 0) {
        out['games'] = tierOf(run) + 1;
        story = '${storyLine(data, sceneRegion(beaten), 'end')}\n\n${storyLine(data, sceneRegion(data.bosses[_int(boss['region'])]), 'intro')}';
      }
      out['boss'] = boss;
      out['played'] = played;
      // Em Alola (onde existem os Z-Moves), o chefe deixa o Cristal Z do tipo do Pokémon mais forte dele.
      final ace = foes.last;
      final types = data.speciesOf(_int(ace['id']))?.elementAtOrNull(4) as List?;
      final crystal = types == null || types.isEmpty || run['encounter']['boss']['region'] != 'Alola' ? null : data.zcrystals['${types.first}'];
      if (crystal != null && !_hasItem(out, crystal)) drop = crystal;
    }
    // A Mega deixa a Mega Pedra (derrotando ou capturando).
    if (kind == 'wildboss' && foes.isNotEmpty && foes.first['item'] != null && !_hasItem(out, '${foes.first['item']}')) drop = '${foes.first['item']}';
    if (drop != null) out['stash'] = [...((out['stash'] as List?) ?? const []), drop];
    // O treinador forte deixa um item: bolas e remédios na Bolsa, ficha de Move Tutor, os de segurar guardados.
    // O lugar raro deixa uma Master Ball.
    final reward = rarePlace ? rarePlaceReward : kind == 'ace' || kind == 'dboss' ? run['encounter']['reward'] as String? : null;
    if (reward != null && bagItems.contains(reward)) {
      (out['bag'] as Map)[reward] = (((out['bag'] as Map)[reward] as num?) ?? 0).toInt() + 1;
    } else if (reward != null && tokens.contains(reward)) {
      final t = Map<String, dynamic>.from((out['tokens'] as Map?) ?? const {});
      t[reward] = ((t[reward] as num?) ?? 0).toInt() + 1;
      out['tokens'] = t;
    } else if (reward != null) {
      out['stash'] = [...((out['stash'] as List?) ?? const []), reward];
    }
    // O plano da equipe vilã: o capanga derrotado atrasa o plano.
    Json? plot;
    if (run['encounter']['plot'] != null && !fled) {
      final prev = (run['plot'] as Map?)?['region'] == run['boss']['region'] ? ((run['plot'] as Map)['foiled'] as List?) ?? const [] : const [];
      out['plot'] = {'region': run['boss']['region'], 'foiled': [...prev, run['boss']['step']]};
      _giveItem(out, plotReward);
      plot = {'chapter': run['encounter']['plot'], 'team': run['encounter']['grunt'], 'item': plotReward};
    }
    // A missão da rota: os derrotados (e o capturado) do tipo contam; completa, dá dinheiro e um item.
    Json? mission;
    final m = run['mission'] as Map?;
    if (m != null && _int(m['done']) < _int(m['need'])) {
      bool fits(Map f) => ((data.speciesOf(_int(f['id']))?.elementAtOrNull(4) as List?) ?? const []).contains(m['type']);
      final add = m['kind'] == 'grunts'
          ? (run['encounter']['grunt'] != null ? 1 : 0)
          : m['kind'] == 'defeat'
              ? foes.where(fits).length
              : captured && fits(foes.first)
                  ? 1
                  : 0;
      if (add > 0) {
        final next = {...Map<String, dynamic>.from(m), 'done': math.min(_int(m['need']), _int(m['done']) + add)};
        out['mission'] = next;
        if (_int(next['done']) >= _int(m['need'])) {
          final item = _pick(aceRewards, rand);
          final cash = (missionMoney * priceScale(_int(run['floor']))).round();
          _giveItem(out, item);
          out['money'] = _int(out['money']) + cash;
          mission = {...next, 'item': item, 'money': cash};
        }
      }
    }
    // Na Liga não tem Centro: as lutas vêm uma atrás da outra, só com a Bolsa (a Enfermeira Joy não aparece).
    final joy = rand() < joyChance && !_inLeague(data, out);
    if (joy) out['team'] = [for (final m in teamOf(out)) {...m, 'hp': 1}];
    // O que veio com o selvagem capturado: o remédio vai para a Bolsa, o valioso vira dinheiro (o segurado vem com ele).
    final loot = wildLoot(captured && kind == 'wild' && foes.isNotEmpty ? (capturedIndex != null && capturedIndex >= 0 && capturedIndex < foes.length ? foes[capturedIndex] : foes.first) : null);
    if (loot != null && loot.$2 == 'bag') {
      final k = loot.$1 == 'max-revive' ? 'revive' : loot.$1;
      out['bag'] = {...Map<String, dynamic>.from((out['bag'] as Map?) ?? const {}), k: _int((out['bag'] as Map?)?[k] ?? 0) + 1};
    }
    if (loot != null && loot.$2 == 'money') out['money'] = _int(out['money']) + loot.$3;
    // Thief / Covet: o item que ele roubou na luta fica com ele (se não segurava nada).
    if (stolen != null) {
      final t = teamOf(out);
      out['team'] = [for (var i = 0; i < t.length; i++) i < stolen.length && stolen[i] != null && (t[i]['item'] == null || t[i]['item'] == '') ? {...t[i], 'item': stolen[i]} : t[i]];
    }
    out['team'] = withVivillon(teamOf(out), data, out);
    // Funfest Mission: conta o que vale, paga se cumpriu, acaba se passou do prazo.
    Json? funfest;
    final ff = run['funfest'] as Map?;
    if (ff != null && !fled) {
      final type = '${ff['type'] ?? ''}';
      bool fits(Map f) => type.isEmpty || ((data.speciesOf(_int(f['id']))?[4] as List?) ?? const []).contains(type);
      final add = ff['kind'] == 'catch'
          ? (captured && fits(capturedIndex != null && capturedIndex >= 0 && capturedIndex < foes.length ? foes[capturedIndex] : foes.isNotEmpty ? foes.first : const {}) ? 1 : 0)
          : ff['kind'] == 'defeat' ? foes.where((f) => fits(f)).length : kind == 'trainer' ? 1 : 0;
      final done = math.min(_int(ff['need']), _int(ff['done']) + add);
      if (done >= _int(ff['need'])) {
        final item = _pick(aceRewards, rand);
        final cash = (funfestMoney * priceScale(_int(run['floor']))).round();
        _giveItem(out, item);
        out['money'] = _int(out['money']) + cash;
        out['funfest'] = null;
        funfest = {...Map<String, dynamic>.from(ff), 'done': done, 'won': true, 'item': item, 'money': cash};
      } else if (_int(run['floor']) >= _int(ff['until'])) {
        out['funfest'] = null;
        funfest = {...Map<String, dynamic>.from(ff), 'done': done, 'lost': true};
      } else {
        out['funfest'] = {...Map<String, dynamic>.from(ff), 'done': done};
      }
    }
    // A Pyramid da Battle Frontier: sempre acha um item.
    // A sorte: 1% das vitórias, alguém que passava cura o time todo (até quem desmaiou). Igual ao site.
    final lucky = !fled && followRoll(run, 2971215073) < luckyHeal;
    if (lucky) out['team'] = [for (final m in teamOf(out)) {...m, 'hp': 1}];
    final pyramid = run['encounter']['frontier'] == 'pyramid' && !fled ? pyramidItems[(followRoll(run, 2654435761) * pyramidItems.length).floor()] : null;
    if (pyramid != null) _giveItem(out, pyramid);
    // O Pokémon Sombrio do treinador (Orre): roubado com a Snag Machine.
    final shadowFoe = !fled && (kind == 'trainer' || kind == 'boss') ? foes.where((f) => f['shadow'] == true).firstOrNull : null;
    final snag = shadowFoe == null ? null : {'id': shadowFoe['id'], 'level': shadowFoe['level'], 'shadow': shadowPurify, if (shadowFoe['shiny'] == true) 'shiny': true};
    // O evento em cadeia: vencendo, ele continua (o próximo passo) ou acaba (o prêmio).
    final chainNext = run['saga'] != null ? _chainAfterWin(out, data, rand, fled) : null;
    final born = _hatch(out, captured && (kind == 'wild' || kind == 'wildboss'));
    // Venceu o selvagem sem capturar: o rival pode pegar e treinar ele.
    if (kind == 'wild' && !captured && !fled && run['encounter']['chain'] != true && foes.isNotEmpty) {
      final id = _int((foes.first as Map)['id']);
      final missed = [for (final x in (run['missed'] as List?) ?? const []) if (_int(x) != id) _int(x), id];
      out['missed'] = missed.sublist(math.max(0, missed.length - missedMax));
    }
    // O museu revive um fóssil para quem vence o chefe dele (os de lá: Omanyte, Kabuto e Aerodactyl em Pewter...).
    final fossils = run['dungeon'] != null && kind == 'dboss' && born == null
        ? [for (final id in ((featuresOf(data, run)['museum'] as Map?)?[run['dungeon']['place']] as List?) ?? const []) if (data.species[_int(id)] != null && _monoOk(run, data, _int(id))) _int(id)]
        : const <int>[];
    final fossil = fossils.isEmpty ? null : {'id': _pick(fossils, rand), 'level': foeLevelAt(_int(run['floor'])), 'fossil': true};
    final cardsPick = kind == 'boss' ? _pickCards(rand, ((run['cardCount'] as num?) ?? 3).toInt(), [for (final r in (run['relics'] as List?) ?? const []) '$r']) : null;
    // A loja da cidade: chegando nela, logo antes do chefe (no resto da rota, os Poké Marts do mapa).
    final cityWin = kind == 'boss' && _cityKinds.contains(run['encounter']['boss']['kind']);
    final shopPick = !cityWin && atCity(data, out) && !_inLeague(data, out) && !townHub(data, out) ? _pickShop(rand, data, _int(run['floor']), 8, run['townMap'] == true) : null;
    out['pending'] = {
      'exp': exp, 'gains': gains, 'money': money, 'levels': levels, 'joy': joy, 'drop': drop, 'story': story, 'reward': reward,
      if (champion) 'champion': true,
      if (picked.isNotEmpty) 'picked': picked,
      if (lost.isNotEmpty) 'lost': lost,
      if (shed) 'shed': true,
      if (pieces.isNotEmpty) 'pieces': pieces,
      // O capturado ou o ovo que chocou (a mesma tela).
      // No reide, vencendo, o chefe é seu (sem jogar bola).
      'capture': run['encounter']?['raid'] != null && foes.isNotEmpty
          ? _raidPrize(foes.first as Map)
          : captured && (kind == 'wild' || kind == 'wildboss') ? (capturedIndex != null && capturedIndex >= 0 && capturedIndex < foes.length ? foes[capturedIndex] : foes.first) : born ?? fossil ?? snag,
      if (coins > 0) 'coins': coins,
      if (fossilFound != null) 'fossil': fossilFound,
      if (loot != null) 'loot': [loot.$1, loot.$2, loot.$3],
      if (stolen != null && stolen.any((x) => x != null)) 'stolen': stolen,
      if (run['encounter']?['raid'] != null)
        'raid': {
          'kind': run['encounter']['raid'],
          'stars': run['encounter']['stars'] ?? 1,
          if (candy != null) 'candy': [candy.$1, candy.$2],
          if (raidShards(run) > 0) 'shards': raidShards(run),
          if (raidShards(run) > 0) 'type': ((run['encounter']['foes'] as List).first as Map)['tera'],
        },
      // A Poké Ball em que ele foi capturado (o sprite dela na tela da captura). Igual ao site.
      if (captured && ball != null) 'ball': ball,
      'cards': cardsPick,
      'shop': shopPick,
      // O chefe que acabou de perder (as falas depois da luta) e a missão completa.
      if (kind == 'boss' || kind == 'rival')
        'beat': {
          'kind': run['encounter']['boss']['kind'], 'name': run['encounter']['boss']['name'], 'region': run['encounter']['boss']['region'],
          if (run['encounter']['boss']['game'] != null) 'game': run['encounter']['boss']['game'],
          if (kind == 'boss' && bossCity(data, run) != null) 'city': bossCity(data, run),
        },
      if (mission != null) 'mission': mission,
      if (run['encounter']['payback'] != null) 'payback': run['encounter']['payback'],
      if (funfest != null) 'funfest': funfest,
      if (pyramid != null) 'pyramid': pyramid,
      if (purified.isNotEmpty) 'purified': purified,
      if (snag != null && born == null && fossil == null) 'snag': true,
      if (run['encounter']['blackCity'] == true) 'blackCity': true else if (run['encounter']['whiteForest'] == true) 'whiteForest': true,
      if (run['encounter']['totem'] == true) 'totem': true,
      if (lucky) 'lucky': true,
      if (chainNext?.step != null) 'chain': chainNext!.step,
      if (chainNext?.end != null) 'chainEnd': chainNext!.end,
      if (hm != null) 'hm': hm,
      if (badge != null) 'badge': badge,
      if (pokerus.isNotEmpty) 'pokerus': pokerus,
      if (scale) 'scale': true,
      if (questDone != null) 'quest': {'id': questDone, 'prize': questPrize} else if (questFight) 'quest': {'id': allFoes.isNotEmpty ? allFoes.first['id'] : null, 'lost': true},
      if (key != null) 'key': key,
      if (placeReward != null) 'placeReward': placeReward,
      if (fled) 'fled': roamer,
      if (flawless) 'flawless': leagueFlawless,
      if (plot != null) 'plot': plot,
      if (dowsed != null) 'dowsed': dowsed,
    };
    out['encounter'] = null;
    return out;
  }

  static List<String> _pickCards(double Function() rand, [int count = 3, List<String> owned = const []]) {
    final ids = cards.keys.toList();
    final out = <String>[];
    while (out.length < count) {
      final id = _pick(ids, rand);
      if (!out.contains(id)) out.add(id);
    }
    // Às vezes uma relíquia (que você ainda não tem) entra no lugar da última carta.
    final free = relics.keys.where((id) => !owned.contains(id)).toList();
    if (free.isNotEmpty && rand() < relicChance) out[out.length - 1] = _pick(free, rand);
    return out;
  }

  /// Alguém do time (ou guardado) já tem esse item.
  static bool _hasItem(Json run, String id) =>
      ((run['stash'] as List?) ?? const []).contains(id) || teamOf(run).any((m) => m['item'] == id || ((m['extras'] as List?) ?? const []).contains(id));

  /// As bolas e os remédios em escada (do pior ao melhor) e as bolas especiais.
  static const ballTiers = ['poke-ball', 'great-ball', 'ultra-ball'];
  static const healTiers = ['potion', 'super-potion', 'hyper-potion', 'max-potion'];
  static const specialBalls = ['quick-ball', 'net-ball', 'dusk-ball', 'timer-ball'];

  /// Um item da escada: conforme o andar, os melhores ficam mais prováveis (um degrau a cada [step] andares). Igual ao site.
  /// Um da lista, com a chance de cada um proporcional ao peso. Igual ao site.
  static T _pickWeighted<T>(List<T> list, List<double> weights, double Function() rand) {
    var total = 0.0;
    for (final w in weights) {
      total += w;
    }
    var roll = rand() * total;
    for (var i = 0; i < list.length; i++) {
      roll -= weights[i];
      if (roll < 0) return list[i];
    }
    return list.last;
  }

  static String tierPick(List<String> list, int floor, int step, double Function() rand) {
    final p = math.min(list.length - 1, floor / step);
    final weights = <double>[for (var i = 0; i < list.length; i++) math.max(0.08, 1 - (i - p).abs()).toDouble()];
    var total = 0.0;
    for (final w in weights) {
      total += w;
    }
    var roll = rand() * total;
    for (var i = 0; i < list.length; i++) {
      roll -= weights[i];
      if (roll < 0) return list[i];
    }
    return list.last;
  }

  static List<String> _pickShop(double Function() rand, FactoryData data, int floor, [int size = 8, bool hasMap = false]) {
    final out = <String>[];
    void add(String id) {
      if (!out.contains(id)) out.add(id);
    }

    // Dois tipos de bola (melhores conforme o andar), às vezes uma especial; a Master Ball é rara.
    for (var k = 0; k < 4 && out.length < 2; k++) {
      add(tierPick(ballTiers, floor, 25, rand));
    }
    if (floor >= 5 && rand() < 0.6) add(_pick(specialBalls, rand));
    if (rand() < math.min(0.08, 0.01 + floor / 1500)) add('master-ball');
    // Dois remédios (melhores conforme o andar) e, às vezes, Revive.
    final before = out.length;
    for (var k = 0; k < 4 && out.length < before + 2; k++) {
      add(tierPick(healTiers, floor, 20, rand));
    }
    if (rand() < 0.5) add('revive');
    // O Mapa aparece fácil (até ser comprado).
    if (!hasMap && rand() < townMapChance) add('town-map');
    final ids = [for (final id in shop.keys) if (!ballIds.contains(id) && !healTiers.contains(id) && id != 'revive' && id != 'town-map' && id != 'repel') id];
    // TM e pedra de evolução, às vezes.
    if (data.tms.isNotEmpty && rand() < 0.6) out.add('tm:${_pick(data.tms, rand)}');
    if (data.stones.isNotEmpty && rand() < 0.45) out.add('evo:${_pick(data.stones, rand)}');
    if (rand() < mintChance) out.add(_pick(mints.keys.toList(), rand));
    while (out.length < size) {
      final id = _pick(ids, rand);
      if (!out.contains(id)) out.add(id);
    }
    // O Repelente sempre à venda (como nos jogos), no fim da lista.
    out.add('repel');
    return out;
  }

  static Json? pendingOf(Json run) => run['pending'] == null ? null : Map<String, dynamic>.from(run['pending'] as Map);

  /// O Pokémon capturado na batalha entra no time (replace: posição a trocar com o time cheio).
  /// Quem entra no time ao capturar (o mesmo sorteio da captura): a tela mostra o gênero e a Nature antes de decidir.
  /// Igual ao site.
  /// [into]: a corrida em que o sorteio avança (na captura de verdade).
  static Json? capturedMon(Json run, [Json? into]) {
    final foe = pendingOf(run)?['capture'];
    if (foe == null) return null;
    final rand = _dice(into ?? _copy(run));
    var mon = newMon(_int(foe['id']), _int(foe['level']), rand, foe['egg'] == true ? eggIvs : _int(foe['minIv'] ?? 0), foe['shiny'] == true);
    // O do Hidden Grotto: com a habilidade oculta.
    if (foe['ha'] == true) mon = {...mon, 'ha': true};
    // O Pokémon Sombrio roubado continua Sombrio (purifica lutando).
    if (_int(foe['shadow'] ?? 0) > 0) mon = {...mon, 'shadow': foe['shadow']};
    // A letra do Unown e o padrão do Vivillon vêm junto.
    if (foe['variant'] != null) mon = {...mon, 'variant': foe['variant']};
    // O item que o selvagem segurava vem junto (como nos jogos).
    if (foe['held'] == true && foe['item'] != null && (mon['item'] == null || mon['item'] == '')) mon = {...mon, 'item': foe['item']};
    // O Alfa capturado continua Alfa (maior e mais forte).
    if (foe['alpha'] == true) mon = {...mon, 'alpha': true};
    // O do Reide Tera continua com o Tera Type dele.
    if (foe['tera'] != null) mon = {...mon, 'tera': foe['tera']};
    // A Poké Ball em que ele foi capturado (ele sai dela nas batalhas).
    if (pendingOf(run)?['ball'] != null) mon = {...mon, 'ball': pendingOf(run)!['ball']};
    // Do ovo da Creche: os 3 melhores IVs do pai passam para o filhote (fica o maior). Igual ao site.
    if ((foe['parent'] as Map?)?['ivs'] is Map) mon = {...mon, 'ivs': inheritIvs(mon['ivs'] as Map?, (foe['parent'] as Map)['ivs'] as Map)};
    // Synchronize em quem vai na frente: metade das vezes, o capturado vem com a Nature dele.
    final lead = _leadOf(run);
    if (foe['egg'] != true && lead != null && synchronize.contains(_int(lead['id'])) && rand() < 0.5) mon = {...mon, 'nature': lead['nature']};
    return mon;
  }

  /// Com o time cheio, o capturado vai para o PC (capture com [toPc]).
  static const toPc = -1;

  static Json capture(Json run, [int? replace]) {
    final foe = pendingOf(run)?['capture'];
    if (foe == null) return run;
    final out = _copy(run);
    final mon = capturedMon(run, out)!;
    if (foe['mythic'] == true) out['mythics'] = ((run['mythics'] as num?) ?? 0).toInt() + 1;
    final team = teamOf(out);
    if (team.length < teamRoom(out)) {
      team.add(mon);
    } else if (replace == toPc) {
      // Time cheio: o capturado vai para o PC (dá para trocar no Centro Pokémon da cidade).
      final pc = pcPut(run, mon);
      if (pc == null) return run;
      out['pc'] = pc;
    } else if (replace != null && replace >= 0 && replace < team.length) {
      // Quem sai do time vai para o PC.
      final pc = pcPut(run, {...team[replace], 'hp': 1});
      if (pc == null) return run;
      out['pc'] = pc;
      team[replace] = mon;
    } else {
      return run;
    }
    out['team'] = team;
    (out['pending'] as Map)['capture'] = null;
    _addDex(out, _int(foe['id']));
    _note(out, run, foe['egg'] == true ? 'h' : 'c', foe['id'], foe['shiny'] == true);
    if (foe['shiny'] == true) out['shinyCaught'] = _int(run['shinyCaught'] ?? 0) + 1;
    return out;
  }

  /// A Pokédex da corrida: quem você já teve (o inicial, os capturados, os trocados e os chocados). A cada marca, um prêmio.
  /// Igual ao site.
  static const dexRewards = <Json>[
    {'at': 5, 'item': 'great-ball', 'count': 3, 'money': 200},
    {'at': 10, 'item': 'ultra-ball', 'count': 3, 'money': 400},
    {'at': 15, 'item': 'max-potion', 'count': 2, 'money': 700},
    {'at': 20, 'item': 'revive', 'count': 3, 'money': 1000},
    {'at': 30, 'item': 'master-ball', 'count': 1, 'money': 2000},
  ];
  static List<int> dexOf(Json run) =>
      run['dex'] != null ? [for (final id in run['dex'] as List) _int(id)] : (run['starter'] != null ? [_int(run['starter'])] : <int>[]);

  /// O prêmio que entrar com id daria (null se ele já está na Pokédex ou não chega numa marca).
  static Json? dexRewardFor(Json run, int id) {
    final dex = dexOf(run);
    if (dex.contains(id)) return null;
    return dexRewards.where((r) => r['at'] == dex.length + 1).firstOrNull;
  }

  /// O Shiny Charm (como nos jogos): completou a Pokédex da conta (todos capturados) e fica com ele para sempre: 3× de
  /// chance de shiny nas corridas. Igual ao site.
  static const shinyCharm = 3;

  /// Completou a Pokédex agora: o Charm entra na conta (charmNew: o aviso da primeira vez). Senão, a mesma conta.
  static Json withShinyCharm(Json factory, FactoryData? data) {
    if (factory['charm'] == true || data == null) return factory;
    final book = dexBook(factory, data);
    return book.all.isNotEmpty && book.all.every(book.caught.contains) ? {...factory, 'charm': true, 'charmNew': true} : factory;
  }

  /// A Pokédex da conta (como nos jogos): todos os Pokémon pelo número (1 a 1025, sem as formas), os capturados (na conta,
  /// nesta corrida e no time) e os vistos (os capturados contam como vistos). Igual ao site.
  static ({List<int> all, Set<int> caught, Set<int> seen}) dexBook(Json factory, FactoryData data) {
    final all = [for (final id in data.species.keys) if (id >= 1 && id <= 1025) id]..sort();
    final run = factory['run'] as Map?;
    final caught = <int>{
      for (final x in (factory['caught'] as List?) ?? const []) _int(x),
      if (run != null) ...dexOf(Json.from(run)),
      if (run != null) for (final m in teamOf(Json.from(run))) _int(m['id']),
    };
    final seen = <int>{for (final x in (factory['seen'] as List?) ?? const []) _int(x), ...caught};
    return (all: all, caught: caught, seen: seen);
  }

  static void _addDex(Json out, int id) {
    final reward = dexRewardFor(out, id);
    if (dexOf(out).contains(id)) return;
    out['dex'] = [...dexOf(out), id];
    if (reward == null) return;
    final bag = Map<String, dynamic>.from(out['bag'] as Map);
    bag['${reward['item']}'] = ((bag[reward['item']] as num?) ?? 0).toInt() + (reward['count'] as int);
    out['bag'] = bag;
    out['money'] = _int(out['money']) + (reward['money'] as int);
  }

  /// As MOs (HMs), uma por insígnia até a 7ª. Cut abre um caminho escondido; Flash ilumina cavernas; Surf deixa ir para o
  /// mar; Rock Smash quebra uma rocha (um selvagem raro de pedra); Dive leva ao fundo do mar; Strength empurra uma pedra
  /// (um treinador forte, que sempre deixa um item); Waterfall sobe a cachoeira do Mar até a gruta atrás dela. Igual ao site.
  /// O TM que o líder dá junto com a insígnia (como nos jogos): um golpe do tipo do ginásio (o seguinte a cada insígnia).
  /// Igual ao site.
  static const gymTms = <String, List<String>>{
    'normal': ['facade', 'body-slam', 'hyper-voice'], 'fire': ['flamethrower', 'fire-blast', 'overheat'], 'water': ['water-pulse', 'surf', 'scald'],
    'grass': ['giga-drain', 'energy-ball'], 'electric': ['shock-wave', 'thunderbolt', 'volt-switch'], 'ice': ['icy-wind', 'ice-beam', 'avalanche'],
    'fighting': ['brick-break', 'aura-sphere'], 'poison': ['sludge-bomb', 'venoshock'], 'ground': ['dig', 'earthquake', 'bulldoze'],
    'flying': ['aerial-ace', 'air-slash', 'acrobatics'], 'psychic': ['psychic', 'psyshock'], 'bug': ['u-turn', 'struggle-bug', 'x-scissor'],
    'rock': ['rock-tomb', 'stone-edge', 'rock-slide'], 'ghost': ['shadow-ball', 'hex', 'shadow-claw'], 'dragon': ['dragon-claw', 'dragon-pulse', 'dragon-tail'],
    'dark': ['dark-pulse', 'payback', 'snarl'], 'steel': ['iron-tail', 'flash-cannon', 'steel-wing'], 'fairy': ['dazzling-gleam', 'draining-kiss'],
  };

  /// O TM do líder vencido (o n-ésimo da lista do tipo, pelas insígnias), ou null.
  static String? gymTmOf(FactoryData data, String type, int badges) {
    final list = [for (final m in gymTms[type] ?? const <String>[]) if (data.tms.contains(m)) m];
    return list.isEmpty ? null : list[(math.max(1, badges) - 1) % list.length];
  }

  /// Parou a evolução (como apertar B nos jogos): ele volta a ser o de antes; tenta de novo no próximo nível. Igual ao site.
  static Json cancelEvolution(Json run, int index, int from) {
    final team = teamOf(run);
    final p = run['pending'] as Map?;
    final levels = (p?['levels'] as List?)?.cast<Map>() ?? const <Map>[];
    if (index < 0 || index >= team.length || !levels.any((l) => l['index'] == index && l['evolved'] != null)) return run;
    return {
      ...run,
      'team': [for (final (i, m) in team.indexed) i == index ? {...m, 'id': from} : m],
      'pending': {
        ...Map<String, dynamic>.from(p!),
        'levels': [for (final l in levels) l['index'] == index && l['evolved'] != null ? {...l, 'evolved': null, 'stopped': true} : l],
      },
    };
  }

  static const hmBadges = {1: 'cut', 2: 'flash', 3: 'surf', 4: 'rock-smash', 5: 'dive', 6: 'strength', 7: 'waterfall'};
  /// Tem a MO: ganhou com a insígnia ou um Pokémon do time sabe o golpe (não precisa passar do ginásio). Igual ao site.
  static bool hasHm(Json run, String hm) =>
      (run['hms'] as List? ?? const []).contains(hm) ||
      (run['team'] as List? ?? const []).any((m) => m is Map && (m['moves'] as List? ?? const []).contains(hm));

  /// A MO que falta para ir por este caminho (null se nada falta): o mar pede Surf; o fundo do mar, Dive.
  static String? hmNeeded(Json run, Map? node) {
    final deep = (node?['biome'] == 'underwater' && (run['route'] as Map?)?['biome'] != 'underwater') ||
        (node?['kind'] == 'dungeon' && node?['scene'] == 'underwater');
    final Object? place = node?['kind'] == 'dungeon' ? (node?['scene']) : null;
    final need = deep ? 'dive' : place == 'water' ? 'surf' : place == 'waterfall' ? 'waterfall' : null;
    return need != null && !hasHm(run, need) ? need : null;
  }

  static bool nodeBlocked(Json run, Map? node) => hmNeeded(run, node) != null || (node?['kind'] == 'safari' && ((run['money'] as num?) ?? 0) < safariFee) ||
      (node?['needs'] != null && !hasKey(run, node?['needs'])) ||
      (node?['blocker'] != null && !hasKey(run, node?['blocker']));

  // ------------------------------------------------------------ rodada 14: pesca, árvores, frutas, bicicleta, balsa, hordas e os desafios dos ginásios

  /// A balsa dos portos (com o S.S. Ticket): os treinadores a bordo, no cenário do navio, e um prêmio no fim. Igual ao site.
  static const ferry = (id: 'ferry', name: 'S.S. Ferry', scene: 'ship', prize: 'max-revive');

  /// A balsa sai dos portos e das ilhas.
  static const ferryTowns = ['port', 'island'];

  /// As hordas (como em X/Y): a partir do andar hordeFloor, às vezes vêm hordeSize iguais, hordeLevels níveis abaixo.
  static const hordeFloor = 8, hordeSize = 5, hordeLevels = 5;
  static const hordeChance = 0.07;

  /// As varas, da pior para a melhor: a Old Rod só traz os comuns, a Good Rod os do meio e a Super Rod os raros.
  static const rods = ['old-rod', 'good-rod', 'super-rod'];
  static int rodOf(Json run) {
    var best = -1;
    for (var k = 0; k < rods.length; k++) {
      if (hasKey(run, rods[k])) best = k;
    }
    return best;
  }

  /// Onde dá para pescar: rotas de água, praia e pântano, os lagos e as rotas que têm mar por perto.
  static const fishBiomes = ['water', 'beach', 'swamp', 'lake', 'lakeside', 'seacave', 'waterfall'];
  static List<({int id, int bst, int rarity, int rate})> _fishPool(FactoryData data, List<({int id, int bst, int rarity, int rate})> common, int tier) {
    final water = [for (final p in common) if (((data.species[p.id]?.elementAtOrNull(4) as List?) ?? const []).contains('water')) p];
    final pool = tier <= 0
        ? [for (final p in water) if (p.rate >= 150) p]
        : tier == 1
            ? [for (final p in water) if (p.rate >= 60 && p.rate < 225) p]
            : [for (final p in water) if (p.rate <= 90) p];
    return pool.isNotEmpty ? pool : water;
  }

  /// O acampamento (como o curry de Sword/Shield e o sanduíche de Scarlet/Violet): uma vez por rota, cozinha com uma
  /// fruta guardada. O curry (Sitrus Berry) cura curryHeal do HP de quem está de pé, dá um ponto de amizade e
  /// curryBoost a mais em tudo por campFloors andares; o sanduíche (Lum Berry) dá sandwichShiny× de chance de shiny e
  /// sandwichCatch% a mais na captura pelos mesmos andares. Igual ao site.
  static const meals = {'curry': 'sitrus-berry', 'sandwich': 'lum-berry'};
  static const campFloors = 3, sandwichShiny = 2, sandwichCatch = 10;
  static const curryHeal = 0.5, curryBoost = 0.05;

  /// A refeição kind ainda vale (nos campFloors andares depois de comer).
  static bool mealOn(Json? run, String kind) => run?['meal'] is Map && run!['meal']['kind'] == kind && _int(run['floor']) < _int(run['meal']['until']);

  /// Quantos andares a refeição ainda vale (0: acabou).
  static int mealLeft(Json? run) => run?['meal'] is Map && _int(run!['floor']) < _int(run['meal']['until']) ? _int(run['meal']['until']) - _int(run['floor']) : 0;

  /// Acampar e cozinhar kind (curry ou sanduíche). null se não dá (já acampou nesta rota, sem a fruta, fora da rota).
  static Json? campMeal(Json run, String kind) {
    final berry = meals[kind];
    final stash = [for (final x in (run['stash'] as List?) ?? const []) '$x'];
    final at = berry == null ? -1 : stash.indexOf(berry);
    if (at < 0 || !_routeAction(run) || run['campLeg'] == (run['leg'] ?? 1)) return null;
    final out = {...run, 'stash': [for (var k = 0; k < stash.length; k++) if (k != at) stash[k]], 'campLeg': run['leg'] ?? 1, 'meal': {'kind': kind, 'until': _int(run['floor']) + campFloors}};
    if (kind == 'curry') {
      out['team'] = [
        for (final m in teamOf(run))
          hpOf(m) > 0 ? {...m, 'hp': math.min(1.0, _round3(hpOf(m) + curryHeal)), 'friendship': math.min(friendMax, _int(m['friendship'] ?? 0) + 1)} : m,
      ];
    }
    return out;
  }

  static bool _routeAction(Json run) {
    final route = run['route'] as Map?;
    return route != null && route['town'] != true && ((route['options'] as List?) ?? const []).isNotEmpty && run['encounter'] == null && run['pending'] == null;
  }

  static Json _withOption(Json run, Json extra, Json option) => {
        ...run,
        ...extra,
        'route': {
          ...Map<String, dynamic>.from(run['route'] as Map),
          'options': [...(run['route']['options'] as List), option],
        },
      };

  /// Pescar (uma vez por rota): abre um caminho com um Pokémon de Água; quem vem depende da vara. null se não dá.
  static Json? fishPath(Json run, FactoryData data) {
    final tier = rodOf(run);
    final here = fishBiomes.contains(run['route']?['biome']) || (run['dungeon'] == null && featuresOf(data, run)['water'] != null);
    if (tier < 0 || !_routeAction(run) || !here || run['fishLeg'] == (run['leg'] ?? 1)) return null;
    return _withOption(run, {'fishLeg': run['leg'] ?? 1}, {'kind': 'wild', 'biome': 'water', 'fish': tier});
  }

  /// As árvores (Headbutt e mel, como em Johto e Sinnoh): onde há árvores e quem só cai delas.
  static const treeBiomes = ['forest', 'grass', 'bamboo', 'flowers', 'swamp'];
  static const treeMons = {
    'headbutt': [214, 204, 190, 163, 102, 10, 13, 165, 167, 21, 265, 412],
    'honey': [446, 214, 415, 412, 190, 420, 216, 265, 415, 420],
  };
  static const honeyFloors = 3, honeyShiny = 2;
  static bool _treeHere(Json run) => _routeAction(run) && treeBiomes.contains(run['route']['biome']);

  /// Headbutt: sacode a árvore (uma vez por rota) e cai um Pokémon que vive nela. null se não dá.
  static Json? headbuttPath(Json run) {
    if (!_treeHere(run) || run['headbuttLeg'] == (run['leg'] ?? 1)) return null;
    return _withOption(run, {'headbuttLeg': run['leg'] ?? 1}, {'kind': 'wild', 'biome': run['route']['biome'], 'tree': 'headbutt'});
  }

  /// Mel: passa mel na árvore (uma vez por rota); honeyFloors andares depois, um Pokémon raro está lambendo o mel.
  static Json? slatherHoney(Json run) {
    if (!_treeHere(run) || run['honey'] != null || run['honeyLeg'] == (run['leg'] ?? 1)) return null;
    return {
      ...run,
      'honeyLeg': run['leg'] ?? 1,
      'honey': {'floor': run['floor']},
    };
  }

  static bool honeyReady(Json run) => run['honey'] != null && _int(run['floor']) - _int(run['honey']['floor']) >= honeyFloors;
  static Json? honeyPath(Json run) {
    if (!honeyReady(run) || !_routeAction(run)) return null;
    return _withOption(run, {'honey': null}, {'kind': 'wild', 'biome': run['route']['biome'], 'tree': 'honey'});
  }

  /// O vaso de frutas (os Berry Pots): planta uma fruta e colhe várias alguns andares depois; com chuva, cresce mais rápido e dá mais.
  static const berries = ['sitrus-berry', 'lum-berry'];
  static const berryFloors = 5, berryRainFloors = 3, berryYield = 2;
  static Json? plantBerry(Json run, FactoryData data) {
    if (!_routeAction(run) || run['berry'] != null) return null;
    final out = _copy(run);
    final rand = _dice(out);
    final rain = weatherOf(run, shownScene(run, '${run['route']['biome']}', data), null, data) == 'rain';
    out['berry'] = {'floor': run['floor'], 'item': _pick(berries, rand), 'need': rain ? berryRainFloors : berryFloors, 'count': berryYield + (rain ? 1 : 0)};
    return out;
  }

  static bool berryReady(Json run) => run['berry'] != null && _int(run['floor']) - _int(run['berry']['floor']) >= _int(run['berry']['need']);
  static Json? harvestBerry(Json run) {
    if (!berryReady(run) || run['encounter'] != null || run['pending'] != null) return null;
    final count = _int(run['berry']['count']);
    final out = _copy(run)
      ..['berry'] = null
      ..['harvested'] = _n(run, 'harvested') + count;
    for (var k = 0; k < count; k++) {
      _giveItem(out, '${run['berry']['item']}');
    }
    return out;
  }

  /// O Poké Radar (vem com a radarBadges ª insígnia): nas rotas de mato, abre um caminho com o mato balançando. Vencendo
  /// ou capturando, a corrente sobe e o próximo do radar é da mesma espécie, com mais chance de shiny (radarShiny) e IVs
  /// mais altos (radarIvs). Escolher outro caminho quebra a corrente. Não vale no último andar da rota. Igual ao site.
  static const radarBadges = 3;
  static const radarMax = 40;
  static const radarBiomes = ['grass', 'forest', 'flowers', 'bamboo', 'swamp', 'wildarea'];
  static int radarShiny(Map? chain) => 1 + math.min(radarMax, _int(chain?['n'] ?? 0)) ~/ 5;
  static int radarIvs(int n) => n >= 30 ? 31 : n >= 20 ? 25 : n >= 10 ? 20 : 0;
  static Json? radarPath(Json run) {
    if (!hasKey(run, 'poke-radar') || !_routeAction(run) || run['dungeon'] != null || !radarBiomes.contains(run['route']['biome']) || routePos(run) >= routeLength - 1) return null;
    if ((run['route']['options'] as List).any((o) => o['radar'] == true)) return null;
    return _withOption(run, const {}, {'kind': 'wild', 'radar': true, 'biome': run['route']['biome']});
  }

  /// O Hidden Grotto: nas rotas de mato, às vezes um buraco escondido na segunda bifurcação (uma vez por rota). Dentro, um
  /// Pokémon com a habilidade oculta (e IVs de pelo menos grottoIvs) ou um item raro. Igual ao site.
  static const grottoBiomes = ['grass', 'forest', 'flowers', 'bamboo', 'swamp'];
  static const grottoChance = 0.35;
  static const grottoMon = 0.6;
  static const grottoIvs = 20;
  static const grottoItems = ['bottle-cap', 'rare-candy', 'ultra-ball', 'max-potion', 'leftovers', 'focus-sash', 'heart-scale'];

  /// A Bicycle: uma vez por rota (duas na Cycling Road), passa um andar sem batalha. Não vale no último andar da rota.
  static int bikeUses(FactoryData data, Json run) => featuresOf(data, run)['cycling'] == true ? 2 : 1;
  static Json? bikePath(Json run, FactoryData data) {
    if (!hasKey(run, 'bicycle') || !_routeAction(run) || run['dungeon'] != null || routePos(run) >= routeLength - 1) return null;
    final bike = run['bike'] as Map?;
    final used = bike?['leg'] == (run['leg'] ?? 1) ? _int(bike!['n']) : 0;
    if (used >= bikeUses(data, run) || (run['route']['options'] as List).any((o) => o['kind'] == 'bike')) return null;
    return _withOption(run, {
      'bike': {'leg': run['leg'] ?? 1, 'n': used + 1}
    }, {
      'kind': 'bike'
    });
  }

  /// As fotos da corrida: um álbum com os momentos guardados (o lugar, o Pokémon e o andar). Até photoMax.
  static const photoMax = 24;
  static Json? takePhoto(Json run, Map? photo) {
    final list = (run['photos'] as List?) ?? const [];
    if (photo == null || list.length >= photoMax || list.any((p) => p['floor'] == run['floor'] && p['kind'] == photo['kind'] && p['id'] == photo['id'])) return null;
    return {
      ...run,
      'photos': [
        ...list,
        {'floor': run['floor'], 'scene': run['scene'] ?? 'grass', ...Map<String, dynamic>.from(photo)}
      ],
    };
  }

  /// A foto que dá para tirar agora: o capturado (ou o ovo que nasceu) e a vitória sobre um chefe. null se não há o que fotografar.
  static Json? photoNow(Json run) {
    final p = run['pending'] as Map?;
    final capture = p?['capture'] as Map?;
    if (capture != null) return {'kind': capture['fossil'] == true ? 'fossil' : 'capture', 'id': capture['id'], if (capture['shiny'] == true) 'shiny': true};
    final beat = p?['beat'] as Map?;
    final team = (run['team'] as List?) ?? const [];
    if (beat != null && p?['exp'] != null) {
      return {'kind': beat['kind'], 'id': team.isEmpty ? null : team.first['id'], 'name': beat['name'], if (team.isNotEmpty && team.first['shiny'] == true) 'shiny': true};
    }
    return null;
  }

  /// Os desafios dos ginásios: antes do líder, um quebra-cabeça só daquele ginásio, inspirado no dos jogos (as lixeiras
  /// do Lt. Surge, os teleportes da Sabrina, os ladrilhos giratórios do Giovanni, o gelo do Pryce, a ponte invisível do
  /// Morty, as barreiras do Wattson, os Wooloo do Milo, a azeitona da Katy...); sem um nos jogos, um no tema do líder.
  /// Obrigatório: o líder só aparece depois de vencer (perdendo, tenta de novo com outro sorteio). Vencendo, um prêmio.
  /// Igual ao site.
  static const gymPuzzles = {
    'normal': 'silhouette', 'fire': 'quiz', 'water': 'tiles', 'grass': 'maze', 'electric': 'switches', 'ice': 'slide', 'fighting': 'memory', 'poison': 'maze', 'ground': 'slide',
    'flying': 'slide', 'psychic': 'memory', 'bug': 'switches', 'rock': 'tiles', 'ghost': 'maze', 'dragon': 'memory', 'dark': 'silhouette', 'steel': 'slide', 'fairy': 'quiz',
  };

  /// Os labirintos de paredes que não se veem (no desafio pelo tipo, sem um do líder).
  static const puzzleHidden = ['poison', 'ghost'];

  /// O desafio de cada líder: [mecânica, ajustes, título, o desenho das casas]. Igual ao site.
  static const gymChallenges = <String, List<Object>>{
    'Brock': ['boulder', {'cols': 5, 'rows': 4, 'min': 5, 'max': 10}, 'As pedras do Ginásio de Pewter', <String, Object>{}],
    'Misty': ['arrows', {'cols': 6, 'rows': 5, 'arrows': 0.3}, 'As correntezas da piscina da Misty', {'floor': '🟦'}],
    'Lt. Surge': ['switches', {'cols': 5, 'rows': 3, 'left': 5}, 'As lixeiras do Lt. Surge', <String, Object>{}],
    'Erika': ['maze', {'cols': 7, 'rows': 5, 'density': 0.7}, 'As árvores do jardim da Erika', {'wall': '🌳'}],
    'Koga': ['maze', {'cols': 7, 'rows': 5, 'hidden': true, 'bumps': 3}, 'As paredes invisíveis do Koga', <String, Object>{}],
    'Sabrina': ['teleport', {'rooms': 9, 'min': 3, 'max': 6}, 'Os teleportes da Sabrina', <String, Object>{}],
    'Blaine': ['quiz', {'topics': ['strong', 'typeOf', 'hasType']}, 'O quiz do Blaine', <String, Object>{}],
    'Giovanni': ['arrows', {'cols': 7, 'rows': 5, 'arrows': 0.4, 'min': 6, 'max': 11}, 'Os ladrilhos giratórios do Giovanni', <String, Object>{}],
    'Falkner': ['slide', {'cols': 6, 'rows': 5, 'rocks': 9}, 'As correntes de vento do Falkner', {'floor': '☁️'}],
    'Bugsy': ['gates', {'cols': 6, 'rows': 5}, 'Os trilhos de teia do Bugsy', {'switch': '🕷️'}],
    'Whitney': ['maze', {'cols': 6, 'rows': 5, 'density': 0.55, 'slack': 1}, 'O labirinto de flores da Whitney', {'wall': '🌷'}],
    'Morty': ['maze', {'cols': 6, 'rows': 6, 'hidden': true, 'bumps': 2}, 'A ponte invisível do Morty', {'wall': '🕳️'}],
    'Chuck': ['boulder', {'cols': 6, 'rows': 5, 'min': 8, 'max': 14}, 'As pedras da cachoeira do Chuck', <String, Object>{}],
    'Jasmine': ['lights', {'cols': 4, 'rows': 4, 'taps': 4}, 'As luzes do farol da Jasmine', <String, Object>{}],
    'Pryce': ['slide', {'cols': 6, 'rows': 6, 'rocks': 10, 'min': 5, 'max': 8}, 'O gelo do Pryce', {'floor': '🧊'}],
    'Clair': ['arrows', {'cols': 6, 'rows': 6, 'arrows': 0.35, 'walls': 0.15}, 'Os ladrilhos-dragão sobre a lava da Clair', {'wall': '🌋'}],
    'Janine': ['pairs', {'pairs': 6, 'misses': 5}, 'Os disfarces da Janine', <String, Object>{}],
    'Blue': ['quiz', {'n': 6, 'need': 5, 'topics': ['strong', 'beats', 'typeOf', 'evo']}, 'A prova final do Blue', <String, Object>{}],
    'Roxanne': ['quiz', {'topics': ['typeOf', 'hasType', 'dexNo']}, 'A Escola de Treinadores da Roxanne', <String, Object>{}],
    'Brawly': ['maze', {'cols': 7, 'rows': 5, 'dark': true, 'slack': 4}, 'O ginásio escuro do Brawly', <String, Object>{}],
    'Wattson': ['gates', {'cols': 7, 'rows': 5}, 'As barreiras elétricas do Wattson', {'switch': '⚡'}],
    'Flannery': ['tiles', {'cols': 6, 'rows': 3, 'holes': 1, 'extra': 3}, 'O chão que desaba da Flannery', {'done': '🔥', 'floor': '🟫'}],
    'Norman': ['quiz', {'topics': ['beats']}, 'As salas do Norman', <String, Object>{}],
    'Winona': ['gates', {'cols': 7, 'rows': 5, 'switches': 3}, 'Os portões giratórios da Winona', {'switch': '🪶'}],
    'Tate & Liza': ['teleport', {'rooms': 7, 'min': 3, 'max': 5}, 'As plataformas de Tate & Liza', <String, Object>{}],
    'Wallace': ['tiles', {'cols': 5, 'rows': 4, 'holes': 2, 'extra': 2}, 'O piso de gelo de Sootopolis', {'done': '💧', 'floor': '🧊'}],
    'Juan': ['tiles', {'cols': 4, 'rows': 5, 'holes': 2, 'extra': 1}, 'O piso de gelo do Juan', {'done': '💧', 'floor': '🧊'}],
    'Roark': ['tiles', {'cols': 6, 'rows': 3, 'holes': 1, 'extra': 2}, 'As lajes da mina do Roark', {'done': '🪨', 'floor': '⬜'}],
    'Gardenia': ['memory', {'len': 6, 'syms': 6}, 'O relógio de flores da Gardenia', <String, Object>{}],
    'Fantina': ['quiz', {'topics': ['math']}, 'A matemática da Fantina', <String, Object>{}],
    'Maylene': ['memory', {'len': 8, 'syms': 4}, 'Os sacos de pancada da Maylene', <String, Object>{}],
    'Wake': ['gates', {'cols': 6, 'rows': 5, 'switches': 2}, 'O nível da água do Wake', {'switch': '🌊'}],
    'Byron': ['teleport', {'rooms': 6, 'min': 3, 'max': 5}, 'Os elevadores do Byron', <String, Object>{}],
    'Candice': ['slide', {'cols': 5, 'rows': 6, 'rocks': 9}, 'As bolas de neve da Candice', {'floor': '❄️', 'rock': '⛄'}],
    'Volkner': ['lights', {'cols': 5, 'rows': 4, 'taps': 5}, 'As engrenagens de luz do Volkner', <String, Object>{}],
    'Cilan': ['quiz', {'topics': ['beats', 'strong']}, 'O cardápio do Cilan', <String, Object>{}],
    'Lenora': ['switches', {'cols': 6, 'rows': 4, 'left': 6}, 'Os livros da biblioteca da Lenora', {'closed': '📚', 'hit': '📕'}],
    'Burgh': ['maze', {'cols': 7, 'rows': 5, 'density': 0.65}, 'As paredes de mel do Burgh', {'wall': '🍯'}],
    'Elesa': ['gates', {'cols': 7, 'rows': 5, 'switches': 3}, 'A montanha-russa da Elesa', {'switch': '🎢'}],
    'Clay': ['boulder', {'cols': 6, 'rows': 5, 'min': 6, 'max': 12}, 'Os vagões da mina do Clay', {'boulder': '🛒'}],
    'Skyla': ['arrows', {'cols': 6, 'rows': 6, 'arrows': 0.3}, 'Os canhões da Skyla', <String, Object>{}],
    'Brycen': ['slide', {'cols': 6, 'rows': 5, 'rocks': 8, 'min': 5, 'max': 8}, 'O set de filmagem gelado do Brycen', {'floor': '🧊'}],
    'Drayden': ['memory', {'len': 7, 'syms': 6}, 'As estátuas de dragão do Drayden', <String, Object>{}],
    'Cheren': ['quiz', {'topics': ['strong', 'typeOf']}, 'A aula do Cheren', <String, Object>{}],
    'Roxie': ['pairs', {'pairs': 6, 'misses': 6}, 'O show da Roxie', <String, Object>{}],
    'Marlon': ['arrows', {'cols': 7, 'rows': 5, 'arrows': 0.35}, 'As ondas do Marlon', {'floor': '🟦'}],
    'Viola': ['silhouette', {'n': 5, 'need': 4}, 'As fotos da Viola', <String, Object>{}],
    'Grant': ['tiles', {'cols': 5, 'rows': 4, 'holes': 3, 'extra': 1}, 'A parede de escalada do Grant', {'done': '🧗', 'floor': '🟫'}],
    'Korrina': ['arrows', {'cols': 6, 'rows': 5, 'arrows': 0.4}, 'A pista de patins da Korrina', <String, Object>{}],
    'Ramos': ['maze', {'cols': 7, 'rows': 5, 'density': 0.7, 'slack': 1}, 'Os cipós do Ramos', {'wall': '🌿'}],
    'Clemont': ['quiz', {'topics': ['strong', 'typeOf', 'hasType', 'dexNo']}, 'O quiz do robô do Clemont', <String, Object>{}],
    'Valerie': ['teleport', {'rooms': 8, 'min': 3, 'max': 6}, 'Os espelhos da Valerie', <String, Object>{}],
    'Olympia': ['lights', {'cols': 4, 'rows': 4, 'taps': 5}, 'As constelações da Olympia', {'on': '⭐'}],
    'Wulfric': ['gates', {'cols': 6, 'rows': 6, 'switches': 2}, 'As engrenagens de gelo do Wulfric', {'switch': '⚙️'}],
    'Ilima': ['switches', {'cols': 5, 'rows': 4, 'left': 6}, 'As tocas da Verdant Cavern', {'closed': '🕳️', 'hit': '🐾'}],
    'Hala': ['quiz', {'topics': ['beats', 'strong'], 'n': 5, 'need': 4}, 'O ritual do Kahuna Hala', <String, Object>{}],
    'Lana': ['switches', {'cols': 6, 'rows': 3, 'left': 5}, 'Os respingos do Brooklet Hill', {'closed': '💦', 'hit': '🐟'}],
    'Kiawe': ['memory', {'len': 6, 'syms': 6}, 'A dança do fogo do Kiawe', <String, Object>{}],
    'Mallow': ['pairs', {'pairs': 6, 'misses': 6}, 'Os ingredientes da Mallow', <String, Object>{}],
    'Olivia': ['tiles', {'cols': 5, 'rows': 4, 'holes': 2, 'extra': 2}, 'As ruínas da Olivia', {'done': '💎', 'floor': '⬜'}],
    'Molayne': ['lights', {'cols': 4, 'rows': 4, 'taps': 4}, 'Os geradores do observatório', <String, Object>{}],
    'Sophocles': ['lights', {'cols': 5, 'rows': 4, 'taps': 4}, 'Os geradores do Sophocles', <String, Object>{}],
    'Nanu': ['maze', {'cols': 7, 'rows': 5, 'dark': true, 'slack': 3}, 'O supermercado escuro do Nanu', <String, Object>{}],
    'Mina': ['silhouette', {'n': 5, 'need': 4}, 'As pinturas da Mina', <String, Object>{}],
    'Hapu': ['boulder', {'cols': 6, 'rows': 5, 'min': 7, 'max': 13}, 'As pedras do cânion da Hapu', <String, Object>{}],
    'Milo': ['boulder', {'cols': 6, 'rows': 5, 'min': 6, 'max': 12}, 'Os Wooloo do Milo', {'boulder': '🐑', 'target': '🚪'}],
    'Nessa': ['gates', {'cols': 7, 'rows': 5, 'switches': 2}, 'As comportas da Nessa', {'switch': '🚰'}],
    'Kabu': ['quiz', {'topics': ['beats'], 'n': 6, 'need': 5}, 'O desafio de fogo do Kabu', <String, Object>{}],
    'Bea': ['arrows', {'cols': 6, 'rows': 6, 'arrows': 0.4}, 'As esteiras da Bea', <String, Object>{}],
    'Opal': ['quiz', {'topics': ['typeOf', 'hasType', 'strong', 'evo']}, 'O quiz da Opal', <String, Object>{}],
    'Gordie': ['maze', {'cols': 7, 'rows': 5, 'hidden': true, 'bumps': 3}, 'Os buracos do Gordie', {'wall': '🕳️'}],
    'Piers': ['pairs', {'pairs': 6, 'misses': 5}, 'O show do Piers', <String, Object>{}],
    'Raihan': ['memory', {'len': 7, 'syms': 4}, 'O clima do Raihan', <String, Object>{}],
    'Katy': ['boulder', {'cols': 6, 'rows': 5, 'min': 6, 'max': 12}, 'A azeitona da Katy', {'boulder': '🫒', 'target': '🥅'}],
    'Brassius': ['switches', {'cols': 6, 'rows': 4, 'left': 6}, 'Os Sunflora escondidos do Brassius', {'closed': '🌿', 'hit': '🌻'}],
    'Iono': ['silhouette', {'n': 5, 'need': 4}, 'Quem apareceu na live da Iono?', <String, Object>{}],
    'Kofu': ['memory', {'len': 6, 'syms': 6}, 'As compras do Kofu', <String, Object>{}],
    'Larry': ['quiz', {'topics': ['math', 'dexNo']}, 'O pedido do Larry', <String, Object>{}],
    'Ryme': ['memory', {'len': 8, 'syms': 4}, 'O ritmo da Ryme', <String, Object>{}],
    'Tulip': ['silhouette', {'n': 6, 'need': 5}, 'A sessão de fotos da Tulip', <String, Object>{}],
    'Grusha': ['slide', {'cols': 5, 'rows': 6, 'rocks': 8}, 'A pista de snowboard do Grusha', {'floor': '❄️'}],
    'Lian': ['boulder', {'cols': 5, 'rows': 5, 'min': 6, 'max': 11}, 'As pedras de Obsidian', <String, Object>{}],
    'Arezu': ['pairs', {'pairs': 6, 'misses': 6}, 'As flores de Crimson', <String, Object>{}],
    'Melli': ['maze', {'cols': 6, 'rows': 5, 'dark': true, 'slack': 3}, 'O vulcão escuro de Cobalt', <String, Object>{}],
    'Ingo': ['gates', {'cols': 6, 'rows': 5, 'switches': 2}, 'Os trilhos do Ingo', {'switch': '🚂'}],
    'Gaeric': ['slide', {'cols': 6, 'rows': 6, 'rocks': 11}, 'O gelo de Alabaster', {'floor': '🧊'}],
    'Miror B.': ['memory', {'len': 8, 'syms': 6}, 'A dança do Miror B.', <String, Object>{}],
    'Dakim': ['boulder', {'cols': 6, 'rows': 4, 'min': 5, 'max': 10}, 'As rochas do Dakim', <String, Object>{}],
    'Venus': ['silhouette', {'n': 5, 'need': 4}, 'O show da Venus', <String, Object>{}],
    'Ein': ['lights', {'cols': 5, 'rows': 4, 'taps': 5}, 'O laboratório do Ein', <String, Object>{}],
    'Nascour': ['quiz', {'topics': ['strong', 'beats', 'math']}, 'O teste do Nascour', <String, Object>{}],
    'Billy Jo': ['arrows', {'cols': 6, 'rows': 5, 'arrows': 0.35}, 'As correntezas de Fall City', <String, Object>{}],
    'Lavana': ['maze', {'cols': 7, 'rows': 5, 'density': 0.6, 'slack': 2}, 'O vulcão de Summerland', {'wall': '🌋'}],
    'Clyde': ['slide', {'cols': 5, 'rows': 5, 'rocks': 7}, 'O gelo de Wintown', {'floor': '🧊'}],
    'Garret': ['teleport', {'rooms': 7, 'min': 3, 'max': 6}, 'As trilhas de Sekra', <String, Object>{}],
    'Heath': ['switches', {'cols': 5, 'rows': 4, 'left': 5}, 'Os esconderijos de Pueltown', <String, Object>{}],
    'Wendy': ['quiz', {'topics': ['typeOf', 'dexNo']}, 'O teste da Wendy', <String, Object>{}],
    'Sven': ['tiles', {'cols': 5, 'rows': 4, 'holes': 2, 'extra': 2}, 'As placas de Boyleland', <String, Object>{}],
    'Kincaid': ['gates', {'cols': 7, 'rows': 5, 'switches': 3}, 'Os portões do Altru Building', <String, Object>{}],
    'Purple Eyes': ['teleport', {'rooms': 8, 'min': 3, 'max': 6}, 'Os portais de Renbow', <String, Object>{}],
    'Blue Eyes': ['memory', {'len': 7, 'syms': 6}, 'Os símbolos de Mitonga', <String, Object>{}],
    'Red Eyes': ['lights', {'cols': 5, 'rows': 4, 'taps': 5}, 'As tochas de Faldera', {'on': '🔥'}],
    'Munkidori': ['pairs', {'pairs': 6, 'misses': 5}, 'As maçãs de Apple Hills', <String, Object>{}],
    'Okidogi': ['boulder', {'cols': 6, 'rows': 5, 'min': 7, 'max': 12}, 'As pedras do Oni Mountain', <String, Object>{}],
    'Fezandipiti': ['maze', {'cols': 7, 'rows': 5, 'dark': true, 'slack': 3}, 'A noite em Kitakami Hall', <String, Object>{}],
    'Crispin': ['arrows', {'cols': 6, 'rows': 5, 'arrows': 0.35}, 'O desafio do Crispin', <String, Object>{}],
    'Lacey': ['quiz', {'topics': ['strong', 'typeOf', 'hasType', 'evo'], 'n': 6, 'need': 5}, 'O quiz da Lacey', <String, Object>{}],
    'Amarys': ['tiles', {'cols': 6, 'rows': 3, 'holes': 1, 'extra': 2}, 'O cânion da Amarys', <String, Object>{}],
    'Drayton': ['memory', {'len': 8, 'syms': 6}, 'O desafio do Drayton', <String, Object>{}],
    'Paxton': ['switches', {'cols': 6, 'rows': 3, 'left': 5}, 'Os esconderijos de Three Island', <String, Object>{}],
    'Gideon': ['quiz', {'topics': ['dexNo', 'evo']}, 'O teste do Gideon', <String, Object>{}],
    'Avery': ['teleport', {'rooms': 7, 'min': 3, 'max': 5}, 'O poder psíquico do Avery', <String, Object>{}],
    'Klara': ['maze', {'cols': 7, 'rows': 5, 'hidden': true, 'bumps': 3}, 'O pântano da Klara', <String, Object>{}],
    'Kubfu': ['boulder', {'cols': 6, 'rows': 5, 'min': 6, 'max': 12}, 'O dojo do Kubfu', <String, Object>{}],
    'Regieleki': ['lights', {'cols': 4, 'rows': 4, 'taps': 5}, 'As ruínas de Split-Decision', <String, Object>{}],
    'Calyrex': ['silhouette', {'n': 6, 'need': 5}, 'O altar do Calyrex', <String, Object>{}],
    'Cissy': ['switches', {'cols': 5, 'rows': 4, 'left': 5}, 'Os alvos da Cissy', {'closed': '🎯', 'hit': '💥'}],
    'Danny': ['slide', {'cols': 6, 'rows': 5, 'rocks': 8}, 'A descida de gelo do Danny', {'floor': '🧊'}],
    'Rudy': ['memory', {'len': 7, 'syms': 4}, 'A dança do Rudy', <String, Object>{}],
    'Luana': ['quiz', {'topics': ['strong', 'beats']}, 'A dupla da Luana', <String, Object>{}],
  };

  /// Os ajustes de cada mecânica (o que o líder não muda).
  static const _puzzleDefaults = <String, Map<String, Object>>{
    'quiz': {'n': 5, 'need': 4, 'topics': ['strong', 'typeOf', 'hasType']},
    'silhouette': {'n': 5, 'need': 4},
    'switches': {'cols': 6, 'rows': 4, 'left': 7},
    'slide': {'cols': 5, 'rows': 5, 'rocks': 8, 'min': 4, 'max': 7},
    'maze': {'cols': 7, 'rows': 5, 'density': 0.6, 'hidden': false, 'dark': false, 'slack': 2, 'bumps': 3},
    'tiles': {'cols': 5, 'rows': 4, 'holes': 2, 'extra': 2},
    'memory': {'len': 7, 'syms': 4},
    'teleport': {'rooms': 8, 'min': 3, 'max': 6, 'slack': 3},
    'boulder': {'cols': 6, 'rows': 5, 'walls': 0.18, 'min': 6, 'max': 14, 'slack': 4},
    'arrows': {'cols': 6, 'rows': 5, 'arrows': 0.3, 'walls': 0.12, 'min': 4, 'max': 9, 'slack': 2},
    'gates': {'cols': 6, 'rows': 5, 'walls': 0.12, 'red': 0.14, 'blue': 0.14, 'switches': 2, 'min': 6, 'max': 14, 'slack': 4},
    'lights': {'cols': 4, 'rows': 4, 'taps': 4, 'slack': 3},
    'pairs': {'pairs': 6, 'cols': 4, 'misses': 6},
  };
  static const gymEdgeLevels = 2, puzzleMoney = 150;

  /// Quem ganha de quem (atacante → os tipos em que ele é super efetivo): para o quiz.
  static const superEffective = <String, List<String>>{
    'normal': [], 'fire': ['grass', 'ice', 'bug', 'steel'], 'water': ['fire', 'ground', 'rock'], 'grass': ['water', 'ground', 'rock'], 'electric': ['water', 'flying'],
    'ice': ['grass', 'ground', 'flying', 'dragon'], 'fighting': ['normal', 'ice', 'rock', 'dark', 'steel'], 'poison': ['grass', 'fairy'], 'ground': ['fire', 'electric', 'poison', 'rock', 'steel'],
    'flying': ['grass', 'fighting', 'bug'], 'psychic': ['fighting', 'poison'], 'bug': ['grass', 'psychic', 'dark'], 'rock': ['fire', 'ice', 'flying', 'bug'], 'ghost': ['psychic', 'ghost'],
    'dragon': ['dragon'], 'dark': ['psychic', 'ghost'], 'steel': ['ice', 'rock', 'fairy'], 'fairy': ['fighting', 'dragon', 'dark'],
  };
  static List<String> get _types18 => superEffective.keys.toList();
  static int _randInt(double Function() rand, int n) => (rand() * n).floor();
  static List<int> _range(int n) => [for (var i = 0; i < n; i++) i];

  /// Embaralha (Fisher–Yates) com o sorteio da corrida.
  static List<T> _shuffled<T>(List<T> list, double Function() rand) {
    final out = [...list];
    for (var i = out.length - 1; i > 0; i--) {
      final j = _randInt(rand, i + 1);
      final t = out[i];
      out[i] = out[j];
      out[j] = t;
    }
    return out;
  }

  static List<int> _neighbors(int i, int cols, int rows) {
    final x = i % cols, y = i ~/ cols;
    return [if (y > 0) i - cols, if (x < cols - 1) i + 1, if (y < rows - 1) i + cols, if (x > 0) i - 1];
  }

  static const _dirs = [(0, -1), (1, 0), (0, 1), (-1, 0)];

  /// A casa ao lado na direção d (0 cima, 1 direita, 2 baixo, 3 esquerda), ou -1 fora do tabuleiro.
  static int _stepDir(int i, int d, int cols, int rows) {
    final x = i % cols + _dirs[d].$1, y = i ~/ cols + _dirs[d].$2;
    return x < 0 || y < 0 || x >= cols || y >= rows ? -1 : y * cols + x;
  }

  /// De que lado fica a casa vizinha (ou -1 se não é vizinha).
  static int _dirTo(int from, int to, int cols, int rows) {
    if (to < 0) return -1;
    for (var d = 0; d < 4; d++) {
      if (_stepDir(from, d, cols, rows) == to) return d;
    }
    return -1;
  }

  /// Deslizar no gelo: de pos na direção (dx, dy) até bater numa pedra ou na borda; passando pela saída, para nela.
  static int _slideTo(Map p, int pos, int dx, int dy) {
    final cols = _int(p['cols']), rows = _int(p['rows']), goal = _int(p['goal']);
    final rocks = p['rocks'] as List;
    var x = pos % cols, y = pos ~/ cols;
    for (;;) {
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= cols || ny >= rows || rocks.contains(ny * cols + nx)) break;
      x = nx;
      y = ny;
      if (y * cols + x == goal) break;
    }
    return y * cols + x;
  }

  /// O menor número de jogadas (busca em largura); -1 se não dá. step(estado) devolve os alcançáveis numa jogada.
  static int _shortest(int start, bool Function(int) done, Iterable<int> Function(int) step) {
    final dist = {start: 0};
    final queue = [start];
    for (var k = 0; k < queue.length; k++) {
      final at = queue[k];
      if (done(at)) return dist[at]!;
      for (final to in step(at)) {
        if (!dist.containsKey(to)) {
          dist[to] = dist[at]! + 1;
          queue.add(to);
        }
      }
    }
    return -1;
  }

  /// Nas setas: anda pela seta até parar (numa casa sem seta, numa parede, na borda, no líder ou voltando ao caminho).
  static int _ride(Map p, int at) {
    final cols = _int(p['cols']), rows = _int(p['rows']), goal = _int(p['goal']);
    final arrows = p['arrows'] as List, walls = p['walls'] as List;
    var pos = at;
    final seen = [pos];
    while (_int(arrows[pos]) >= 0 && pos != goal) {
      final to = _stepDir(pos, _int(arrows[pos]), cols, rows);
      if (to < 0 || walls.contains(to) || seen.contains(to)) break;
      pos = to;
      seen.add(pos);
    }
    return pos;
  }

  /// Nas barreiras: dá para pisar (parede não; a vermelha sobe com a chave em 0, a azul com a chave em 1).
  static bool _gateOpen(Map p, int i, int flag) =>
      !(p['walls'] as List).contains(i) && !(flag == 0 && (p['red'] as List).contains(i)) && !(flag == 1 && (p['blue'] as List).contains(i));

  /// Acender: a casa e as vizinhas trocam.
  static List<bool> _flip(List on, int i, int cols, int rows) {
    final out = [for (final x in on) x == true];
    for (final k in [i, ..._neighbors(i, cols, rows)]) {
      out[k] = !out[k];
    }
    return out;
  }

  static List<int> _speciesIds(FactoryData data) => [for (final id in data.species.keys) if (id > 0 && id <= 1025) id]..sort();
  static List _typesOfId(FactoryData data, int id) => (data.species[id]?.elementAtOrNull(4) as List?) ?? const [];
  static Json _quizQuestion(FactoryData data, double Function() rand, List<int> ids, List topics) {
    final kind = '${_pick(topics, rand)}';
    final all = _types18;
    if (kind == 'strong') {
      final target = _pick([for (final t in all) if (all.any((a) => superEffective[a]!.contains(t))) t], rand);
      final right = _pick([for (final a in all) if (superEffective[a]!.contains(target)) a], rand);
      final wrong = _shuffled([for (final a in all) if (!superEffective[a]!.contains(target)) a], rand).take(3);
      final options = _shuffled([right, ...wrong], rand);
      return {'q': kind, 'type': target, 'options': options, 'answer': options.indexOf(right)};
    }
    if (kind == 'typeOf') {
      final id = _pick(ids, rand);
      final types = _typesOfId(data, id);
      final right = '${types.first}';
      final others = _shuffled([for (final t in all) if (!types.contains(t)) t], rand).take(3);
      final options = _shuffled([right, ...others], rand);
      return {'q': kind, 'mon': id, 'options': options, 'answer': options.indexOf(right)};
    }
    if (kind == 'beats') {
      // Qual tipo vence este Pokémon (super efetivo contra um dos tipos dele)?
      final id = _pick(ids, rand);
      final types = _typesOfId(data, id);
      final good = [for (final a in all) if (types.any((t) => superEffective[a]!.contains(t))) a];
      final right = _pick(good, rand);
      final others = _shuffled([for (final a in all) if (!good.contains(a)) a], rand).take(3);
      final options = _shuffled([right, ...others], rand);
      return {'q': kind, 'mon': id, 'options': options, 'answer': options.indexOf(right)};
    }
    if (kind == 'math') {
      // A conta da Fantina (Platinum): o resultado entre 4 números.
      final op = _pick(const ['+', '-', '×'], rand);
      final a = op == '×' ? 2 + _randInt(rand, 8) : 10 + _randInt(rand, 40);
      final b = op == '×' ? 2 + _randInt(rand, 8) : 2 + _randInt(rand, op == '-' ? a - 2 : 40);
      final right = op == '+' ? a + b : op == '-' ? a - b : a * b;
      final wrong = _shuffled([for (final n in [right - 3, right - 2, right - 1, right + 1, right + 2, right + 3]) if (n >= 0) n], rand).take(3);
      final options = _shuffled([right, ...wrong], rand);
      return {'q': kind, 'a': a, 'b': b, 'op': op, 'nums': true, 'options': options, 'answer': options.indexOf(right)};
    }
    if (kind == 'dexNo') {
      final id = _pick(ids, rand);
      final near = [for (final x in ids) if (x != id && (x - id).abs() <= 40) x];
      final options = _shuffled([id, ..._shuffled(near, rand).take(3)], rand);
      return {'q': kind, 'mon': id, 'nums': true, 'options': options, 'answer': options.indexOf(id)};
    }
    // evo: em quem ele evolui?
    List<int> into(int id) => [for (final e in data.evolutions[id] ?? const <List>[]) if (ids.contains(_int(e[0]))) _int(e[0])];
    final from = [for (final id in ids) if (into(id).isNotEmpty) id];
    final id = _pick(from, rand);
    final targets = into(id);
    final right = _pick(targets, rand);
    final others = _shuffled([for (final x in ids) if (x != id && !targets.contains(x)) x], rand).take(3);
    final options = _shuffled([right, ...others], rand);
    return {'q': 'evo', 'mon': id, 'options': options, 'answer': options.indexOf(right)};
  }

  /// Venceu o desafio do ginásio desta cidade (o líder já pode ser enfrentado).
  static bool gymCleared(Json run) {
    final edge = run['gymEdge'] as Map?;
    return edge?['leg'] == legOf(run) && edge?['won'] == true;
  }

  /// O líder do ginásio ainda trancado: o desafio dele é obrigatório (vence e o líder aparece). Igual ao site.
  static bool gymLocked(FactoryData data, Json run, Map? node) => node?['kind'] == 'boss' && gymPuzzleOf(data, run) != null;

  /// O desafio do ginásio de agora (type, kind, gym) ou null: só na cidade de um ginásio, até vencer (obrigatório).
  static ({String type, String kind, String? gym})? gymPuzzleOf(FactoryData data, Json run) {
    if (run['town'] == null || run['dungeon'] != null || run['encounter'] != null || run['pending'] != null || gymCleared(run)) return null;
    final boss = bossOf(data, run);
    if (boss['kind'] != 'gym') return null;
    final type = leaderType(data, boss);
    final own = gymChallenges['${boss['name']}'];
    if (own != null) return (type: type, kind: own[0] as String, gym: '${boss['name']}');
    final kind = gymPuzzles[type];
    return kind == null ? null : (type: type, kind: kind, gym: null);
  }

  /// O título do desafio do líder (null: o do tipo).
  static String? puzzleTitle(String? gym) => gymChallenges[gym]?[2] as String?;

  /// O desenho das casas do desafio do líder (o que muda do do tipo).
  static Map<String, String> puzzleSkin(String? gym) => Map<String, String>.from((gymChallenges[gym]?[3] as Map?) ?? const {});

  /// Monta o desafio (sempre com solução) e abre a tela dele.
  static Json? startPuzzle(Json run, FactoryData data) {
    final info = gymPuzzleOf(data, run);
    return info == null ? null : puzzleOfType(data, run, info.type, info.gym);
  }

  /// O desafio de um líder (gym) ou, sem ele, o do tipo do ginásio (o do líder de agora é o startPuzzle).
  static Json? puzzleOfType(FactoryData data, Json run, String type, [String? gym]) {
    final own = gym == null ? null : gymChallenges[gym];
    final kind = own != null ? own[0] as String : gymPuzzles[type];
    if (kind == null) return null;
    final o = <String, Object>{
      ..._puzzleDefaults[kind]!,
      if (own != null) ...(own[1] as Map).cast<String, Object>() else if (kind == 'maze' && puzzleHidden.contains(type)) 'hidden': true,
    };
    int oi(String k) => (o[k] as num).toInt();
    double od(String k) => (o[k] as num).toDouble();
    final out = _copy(run)..['puzzleLeg'] = legOf(run);
    final rand = _dice(out);
    final p = <String, dynamic>{'kind': kind, 'type': type, if (own != null) 'gym': gym, 'done': false, 'won': false};
    final cols = o['cols'] == null ? 0 : oi('cols'), rows = o['rows'] == null ? 0 : oi('rows'), size = cols * rows;
    final start = (rows - 1) * cols + cols ~/ 2, top = cols ~/ 2;
    if (kind == 'quiz') {
      final ids = _speciesIds(data);
      p.addAll({'qs': [for (var k = 0; k < oi('n'); k++) _quizQuestion(data, rand, ids, o['topics'] as List)], 'at': 0, 'right': 0, 'need': oi('need')});
    } else if (kind == 'silhouette') {
      final ids = _speciesIds(data);
      final qs = <Json>[];
      for (var k = 0; k < oi('n'); k++) {
        final options = _shuffled(ids, rand).take(4).toList();
        final right = _pick(options, rand);
        qs.add({'mon': right, 'options': options, 'answer': options.indexOf(right)});
      }
      p.addAll({'qs': qs, 'at': 0, 'right': 0, 'need': oi('need')});
    } else if (kind == 'switches') {
      final a = _randInt(rand, size);
      p.addAll({'cols': cols, 'rows': rows, 'a': a, 'b': _pick(_neighbors(a, cols, rows), rand), 'open': <String, dynamic>{}, 'found': 0, 'left': oi('left')});
    } else if (kind == 'slide') {
      p.addAll({'cols': cols, 'rows': rows, 'pos': start, 'goal': top, 'rocks': <int>[], 'left': 3});
      // Um caminho de min a max deslizadas, e só uma jogada de sobra.
      for (var k = 0; k < 200; k++) {
        final goal = _randInt(rand, cols);
        final rocks = _shuffled([for (final i in _range(size)) if (i != start && i != goal) i], rand).take(oi('rocks')).toList();
        final trial = {...p, 'goal': goal, 'rocks': rocks};
        final n = _shortest(start, (at) => at == goal, (at) => [for (final d in _dirs) _slideTo(trial, at, d.$1, d.$2)].where((to) => to != at));
        if (n >= oi('min') && n <= oi('max')) {
          p.addAll({'goal': goal, 'rocks': rocks, 'left': n + 1});
          break;
        }
      }
    } else if (kind == 'maze') {
      // Um caminho garantido da entrada até o líder; o resto vira parede (as que não se veem, no do Koga e no do Morty;
      // no escuro, só se vê em volta de onde você já passou).
      final goal = top;
      final seen = {start};
      List<int>? walk(int at) {
        if (at == goal) return [at];
        for (final to in _shuffled(_neighbors(at, cols, rows), rand)) {
          if (seen.contains(to)) continue;
          seen.add(to);
          final rest = walk(to);
          if (rest != null) return [at, ...rest];
        }
        return null;
      }

      final path = walk(start)!;
      final walls = [for (final i in _range(size)) if (!path.contains(i) && rand() < od('density')) i];
      final n = _shortest(start, (at) => at == goal, (at) => _neighbors(at, cols, rows).where((to) => !walls.contains(to)));
      final hidden = o['hidden'] == true;
      p.addAll({
        'cols': cols,
        'rows': rows,
        'pos': start,
        'goal': goal,
        'walls': walls,
        'seen': <int>[],
        'hidden': hidden,
        if (o['dark'] == true) ...{'dark': true, 'trail': [start]},
        'left': hidden ? oi('bumps') : n + oi('slack'),
      });
    } else if (kind == 'tiles') {
      // Com buracos (onde não dá para pisar): um caminho que passa por todas as lajes existe sempre (procurado antes de
      // mostrar); você tem de achar um.
      final from = (rows - 1) * cols;
      for (var tries = 0; tries < 200; tries++) {
        final holes = _shuffled([for (final i in _range(size)) if (i != from) i], rand).take(oi('holes') + _randInt(rand, oi('extra'))).toList();
        final free = size - holes.length;
        // Busca em profundidade por um caminho que passa por todas as lajes (poucas: é rápido).
        bool tour(int at, Set<int> seen) {
          if (seen.length == free) return true;
          for (final to in _neighbors(at, cols, rows)) {
            if (holes.contains(to) || seen.contains(to)) continue;
            seen.add(to);
            if (tour(to, seen)) return true;
            seen.remove(to);
          }
          return false;
        }

        if (tour(from, {from})) {
          p.addAll({'cols': cols, 'rows': rows, 'pos': from, 'visited': [from], 'holes': holes});
          break;
        }
      }
      if (p['cols'] == null) p.addAll({'cols': cols, 'rows': rows, 'pos': from, 'visited': [from], 'holes': <int>[]});
    } else if (kind == 'memory') {
      p.addAll({'seq': [for (var k = 0; k < oi('len'); k++) _randInt(rand, oi('syms'))], 'syms': oi('syms'), 'shown': true, 'at': 0});
    } else if (kind == 'teleport') {
      // Salas com 4 plataformas, cada uma leva para outra sala; o líder está na última. Já usada, mostra o destino.
      final rooms = oi('rooms');
      List<int>? warps;
      var n = -1;
      for (var tries = 0; tries < 300; tries++) {
        final trial = [
          for (var k = 0; k < rooms * 4; k++)
            () {
              final d = _randInt(rand, rooms - 1);
              return d >= k ~/ 4 ? d + 1 : d;
            }()
        ];
        n = _shortest(0, (r) => r == rooms - 1, (r) => [for (var k = 0; k < 4; k++) trial[r * 4 + k]]);
        if (n >= oi('min') && n <= oi('max')) {
          warps = trial;
          break;
        }
      }
      if (warps == null) {
        warps = [for (var k = 0; k < rooms * 4; k++) k % 4 == 0 ? math.min(rooms - 1, k ~/ 4 + 1) : 0];
        n = rooms - 1;
      }
      p.addAll({'cols': 2, 'rows': 2, 'rooms': rooms, 'room': 0, 'goal': rooms - 1, 'warps': warps, 'known': [for (var k = 0; k < rooms * 4; k++) -1], 'left': n + oi('slack')});
    } else if (kind == 'boulder') {
      // Empurrar a pedra (Strength) até o alvo: você anda até ela e continua na mesma direção.
      int solve(List<int> walls, int me, int box, int goal) => _shortest(me * size + box, (s) => s % size == goal, (s) {
            final at = s ~/ size, b = s % size;
            final next = <int>[];
            for (var d = 0; d < 4; d++) {
              final to = _stepDir(at, d, cols, rows);
              if (to < 0 || walls.contains(to)) continue;
              if (to != b) {
                next.add(to * size + b);
                continue;
              }
              final nb = _stepDir(b, d, cols, rows);
              if (nb >= 0 && !walls.contains(nb)) next.add(to * size + nb);
            }
            return next;
          });
      for (var tries = 0; tries < 400 && p['cols'] == null; tries++) {
        final walls = [for (final i in _range(size)) if (rand() < od('walls')) i];
        final free = [for (final i in _range(size)) if (!walls.contains(i)) i];
        if (free.length < 6) continue;
        final pick = _shuffled(free, rand).take(3).toList();
        final n = solve(walls, pick[0], pick[1], pick[2]);
        if (n >= oi('min') && n <= oi('max')) {
          p.addAll({'cols': cols, 'rows': rows, 'walls': walls, 'pos': pick[0], 'box': pick[1], 'goal': pick[2], 'left': n + oi('slack')});
        }
      }
      if (p['cols'] == null) p.addAll({'cols': cols, 'rows': rows, 'walls': <int>[], 'pos': 2 * cols + 1, 'box': cols + 1, 'goal': 1, 'left': 1 + oi('slack')});
    } else if (kind == 'arrows') {
      // As setas (os ladrilhos giratórios do Giovanni, os canhões da Skyla): pisou, vai na direção dela até parar.
      final goal = top;
      for (var tries = 0; tries < 400 && p['cols'] == null; tries++) {
        final walls = <int>[], arrows = <int>[];
        for (var i = 0; i < size; i++) {
          final r = rand();
          if (i == start || i == goal) {
            arrows.add(-1);
          } else if (r < od('walls')) {
            walls.add(i);
            arrows.add(-1);
          } else if (r < od('walls') + od('arrows')) {
            arrows.add(_randInt(rand, 4));
          } else {
            arrows.add(-1);
          }
        }
        final trial = <String, dynamic>{'cols': cols, 'rows': rows, 'goal': goal, 'walls': walls, 'arrows': arrows};
        final n = _shortest(start, (at) => at == goal, (at) => [for (final to in _neighbors(at, cols, rows)) if (!walls.contains(to)) _ride(trial, to)]);
        if (n >= oi('min') && n <= oi('max')) p.addAll({...trial, 'pos': start, 'left': n + oi('slack')});
      }
      if (p['cols'] == null) p.addAll({'cols': cols, 'rows': rows, 'goal': goal, 'walls': <int>[], 'arrows': [for (var i = 0; i < size; i++) -1], 'pos': start, 'left': rows + oi('slack')});
    } else if (kind == 'gates') {
      // As barreiras (Wattson, Nessa): cada interruptor sobe as vermelhas e desce as azuis, ou o contrário.
      final goal = top;
      for (var tries = 0; tries < 500 && p['cols'] == null; tries++) {
        final walls = <int>[], red = <int>[], blue = <int>[];
        for (var i = 0; i < size; i++) {
          final r = rand();
          if (i == start || i == goal) continue;
          if (r < od('walls')) {
            walls.add(i);
          } else if (r < od('walls') + od('red')) {
            red.add(i);
          } else if (r < od('walls') + od('red') + od('blue')) {
            blue.add(i);
          }
        }
        final floor = [for (final i in _range(size)) if (i != start && i != goal && !walls.contains(i) && !red.contains(i) && !blue.contains(i)) i];
        final switches = _shuffled(floor, rand).take(oi('switches')).toList();
        final trial = <String, dynamic>{'walls': walls, 'red': red, 'blue': blue, 'switches': switches};
        Iterable<int> Function(int) moves(bool toggle) => (s) {
              final at = s >> 1, flag = s & 1;
              return [for (final to in _neighbors(at, cols, rows)) if (_gateOpen(trial, to, flag)) to * 2 + (toggle && switches.contains(to) ? 1 - flag : flag)];
            };
        final n = _shortest(start * 2, (s) => s >> 1 == goal, moves(true));
        if (n < oi('min') || n > oi('max') || _shortest(start * 2, (s) => s >> 1 == goal, moves(false)) != -1) continue;
        p.addAll({'cols': cols, 'rows': rows, 'goal': goal, ...trial, 'pos': start, 'flag': 0, 'left': n + oi('slack')});
      }
      if (p['cols'] == null) {
        p.addAll({'cols': cols, 'rows': rows, 'goal': goal, 'walls': <int>[], 'red': <int>[], 'blue': <int>[], 'switches': <int>[], 'pos': start, 'flag': 0, 'left': rows + oi('slack')});
      }
    } else if (kind == 'lights') {
      // Acender todas (as constelações da Olympia): tocar troca a casa e as vizinhas.
      final sol = _shuffled(_range(size), rand).take(oi('taps')).toList();
      List<bool> on = [for (var i = 0; i < size; i++) true];
      for (final i in sol) {
        on = _flip(on, i, cols, rows);
      }
      p.addAll({'cols': cols, 'rows': rows, 'on': on, 'sol': sol, 'left': oi('taps') + oi('slack')});
    } else {
      // pairs: os pares de cartas (virando duas de cada vez).
      final ids = _shuffled(_speciesIds(data), rand).take(oi('pairs')).toList();
      p.addAll({'cols': oi('cols'), 'rows': oi('pairs') * 2 ~/ oi('cols'), 'cards': _shuffled([...ids, ...ids], rand), 'found': <int>[], 'open': <int>[], 'left': oi('misses')});
    }
    out['pending'] = {'puzzle': p};
    return out;
  }

  /// Uma jogada no desafio: i é a casa (ou a resposta) tocada; -1 é "memorizei" (no de memória).
  static Json puzzleAct(Json run, FactoryData data, int i) {
    final p0 = (run['pending'] as Map?)?['puzzle'] as Map?;
    if (p0 == null || p0['done'] == true) return run;
    final p = Map<String, dynamic>.from(p0);
    void end(bool won) {
      p['done'] = true;
      p['won'] = won;
    }

    // Gastou uma jogada: no fim delas, perdeu.
    void spend() {
      p['left'] = _int(p['left']) - 1;
      if (_int(p['left']) <= 0) end(false);
    }

    final kind = p['kind'];
    final cols = _int(p['cols'] ?? 0), rows = _int(p['rows'] ?? 0);
    List<int> ints(String k) => [for (final x in (p[k] as List?) ?? const []) _int(x)];
    if (kind == 'quiz' || kind == 'silhouette') {
      final qs = p['qs'] as List;
      final at = _int(p['at']);
      if (at >= qs.length) return run;
      final q = qs[at] as Map;
      if (i < 0 || i >= (q['options'] as List).length) return run;
      p['picked'] = i;
      if (i == q['answer']) p['right'] = _int(p['right']) + 1;
      p['at'] = at + 1;
      if (at + 1 >= qs.length) end(_int(p['right']) >= _int(p['need'] ?? 4));
    } else if (kind == 'switches') {
      final open = Map<String, dynamic>.from(p['open'] as Map);
      if (i < 0 || i >= cols * rows || open['$i'] != null) return run;
      final targets = [for (final t in [_int(p['a']), _int(p['b'])]) if (open['$t'] == null) t];
      if (targets.contains(i)) {
        open['$i'] = 'hit';
        p['open'] = open;
        p['found'] = _int(p['found']) + 1;
        if (_int(p['found']) >= 2) end(true);
      } else {
        final dist = [for (final t in targets) ((t % cols) - (i % cols)).abs() + ((t ~/ cols) - (i ~/ cols)).abs()].reduce(math.min);
        open['$i'] = dist;
        p['open'] = open;
        spend();
      }
    } else if (kind == 'slide') {
      final pos = _int(p['pos']);
      if (i < 0 || i >= cols * rows || i == pos) return run;
      final dx = (i % cols) - (pos % cols), dy = (i ~/ cols) - (pos ~/ cols);
      final to = dx.abs() >= dy.abs() ? _slideTo(p, pos, dx.sign, 0) : _slideTo(p, pos, 0, dy.sign);
      if (to == pos) return run;
      p['pos'] = to;
      if (to == p['goal']) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'maze') {
      if (!_neighbors(_int(p['pos']), cols, rows).contains(i)) return run;
      final hidden = p['hidden'] == true;
      if ((p['walls'] as List).contains(i)) {
        if (!hidden || (p['seen'] as List).contains(i)) return run;
        p['seen'] = [...(p['seen'] as List), i];
        spend();
      } else {
        p['pos'] = i;
        if (p['dark'] == true && !(p['trail'] as List).contains(i)) p['trail'] = [...(p['trail'] as List), i];
        if (i == p['goal']) {
          end(true);
        } else if (!hidden) {
          spend();
        }
      }
    } else if (kind == 'tiles') {
      final holes = (p['holes'] as List?) ?? const [];
      if (!_neighbors(_int(p['pos']), cols, rows).contains(i) || holes.contains(i)) return run;
      final visited = p['visited'] as List;
      if (visited.contains(i)) {
        end(false);
      } else {
        p['pos'] = i;
        final now = [...visited, i];
        p['visited'] = now;
        if (now.length >= cols * rows - holes.length) {
          end(true);
        } else if (_neighbors(i, cols, rows).every((n) => now.contains(n) || holes.contains(n))) {
          end(false);
        }
      }
    } else if (kind == 'memory') {
      final seq = p['seq'] as List;
      if (p['shown'] == true) {
        if (i != -1) return run;
        p['shown'] = false;
      } else if (i < 0 || i >= _int(p['syms'] ?? 4)) {
        return run;
      } else if (seq[_int(p['at'])] == i) {
        p['at'] = _int(p['at']) + 1;
        if (_int(p['at']) >= seq.length) end(true);
      } else {
        end(false);
      }
    } else if (kind == 'teleport') {
      if (i < 0 || i > 3) return run;
      final k = _int(p['room']) * 4 + i;
      final warps = ints('warps');
      p['known'] = [for (final (j, x) in ints('known').indexed) j == k ? warps[k] : x];
      p['room'] = warps[k];
      if (p['room'] == p['goal']) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'boulder') {
      final pos = _int(p['pos']), box = _int(p['box']);
      final walls = ints('walls');
      final d = _dirTo(pos, i, cols, rows);
      if (d < 0 || walls.contains(i)) return run;
      if (i == box) {
        final nb = _stepDir(box, d, cols, rows);
        if (nb < 0 || walls.contains(nb)) return run;
        p['box'] = nb;
      }
      p['pos'] = i;
      if (p['box'] == p['goal']) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'arrows') {
      if (!_neighbors(_int(p['pos']), cols, rows).contains(i) || ints('walls').contains(i)) return run;
      p['pos'] = _ride(p, i);
      if (p['pos'] == p['goal']) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'gates') {
      final flag = _int(p['flag']);
      if (!_neighbors(_int(p['pos']), cols, rows).contains(i) || !_gateOpen(p, i, flag)) return run;
      p['pos'] = i;
      if (ints('switches').contains(i)) p['flag'] = 1 - flag;
      if (i == p['goal']) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'lights') {
      if (i < 0 || i >= cols * rows) return run;
      final on = _flip(p['on'] as List, i, cols, rows);
      p['on'] = on;
      if (on.every((x) => x)) {
        end(true);
      } else {
        spend();
      }
    } else if (kind == 'pairs') {
      final cards = ints('cards'), found = ints('found'), open0 = ints('open');
      if (i < 0 || i >= cards.length || found.contains(i) || open0.contains(i)) return run;
      // As duas erradas ficam à mostra até a próxima carta.
      final open = [if (open0.length < 2) ...open0, i];
      p['open'] = open;
      if (open.length == 2) {
        if (cards[open[0]] == cards[open[1]]) {
          p['found'] = [...found, ...open];
          p['open'] = <int>[];
          if (found.length + 2 >= cards.length) end(true);
        } else {
          spend();
        }
      }
    }
    return {
      ...run,
      'pending': {...Map<String, dynamic>.from(run['pending'] as Map), 'puzzle': p},
    };
  }

  /// Sai do desafio (ou desiste dele): guarda se venceu (o líder aparece) e dá o prêmio.
  static Json finishPuzzle(Json run) {
    final p = (run['pending'] as Map?)?['puzzle'] as Map?;
    if (p == null) return run;
    final won = p['done'] == true && p['won'] == true;
    final money = won ? (puzzleMoney * priceScale(_int(run['floor']))).round() : 0;
    return {
      ...run,
      'pending': null,
      'money': _n(run, 'money') + money,
      'gymEdge': {'leg': legOf(run), 'won': won},
      'puzzles': _n(run, 'puzzles') + (won ? 1 : 0),
    };
  }

  /// O desafio como a tela mostra: as casas (c: o que tem nela), quantas colunas e o que perguntar. As casas:
  /// 'me' você, 'goal' o líder, 'rock' pedra, 'wall' parede (vista), 'floor' chão, 'done' ladrilho pisado, 'closed' lixeira
  /// fechada, 'num' vazia (n: a distância até o interruptor), 'hit' interruptor, 'type' (type), 'mon' (mon), 'ans' (n: um
  /// número para responder), 'sym' (n), 'dark' (no escuro), 'pad' (n: a sala de destino, ou null), 'boulder', 'target',
  /// 'arrow' (n: a direção), 'red' e 'blue' (up: levantada), 'switch', 'on' e 'off' (as luzes), 'back' (carta virada),
  /// 'card' (mon, à mostra) e 'pair' (mon, par achado).
  static Json? puzzleView(Json run) {
    final p = (run['pending'] as Map?)?['puzzle'] as Map?;
    if (p == null) return null;
    final base = <String, dynamic>{'kind': p['kind'], 'type': p['type'], 'gym': p['gym'], 'done': p['done'], 'won': p['won']};
    final kind = p['kind'];
    final cols = _int(p['cols'] ?? 0), count = cols * _int(p['rows'] ?? 0);
    final done = p['done'] == true;
    List<int> ints(String k) => [for (final x in (p[k] as List?) ?? const []) _int(x)];
    List<Json> cells(Json Function(int) f) => [for (var i = 0; i < count; i++) f(i)];
    if (kind == 'quiz' || kind == 'silhouette') {
      final qs = p['qs'] as List;
      final q = qs[math.min(_int(p['at']), qs.length - 1)] as Map;
      return {
        ...base,
        'cols': 2,
        'cells': [
          for (final o in q['options'] as List)
            q['nums'] == true
                ? {'c': 'ans', 'n': o}
                : o is num
                    ? {'c': 'mon', 'mon': o.toInt()}
                    : {'c': 'type', 'type': o}
        ],
        'prompt': kind == 'silhouette'
            ? {'q': 'who', 'mon': q['mon']}
            : {'q': q['q'], if (q['type'] != null) 'type': q['type'], if (q['mon'] != null) 'mon': q['mon'], if (q['op'] != null) ...{'a': q['a'], 'b': q['b'], 'op': q['op']}},
        'at': p['at'],
        'total': qs.length,
        'right': p['right'],
        'need': p['need'] ?? 4,
      };
    }
    if (kind == 'switches') {
      final open = p['open'] as Map;
      return {
        ...base,
        'cols': cols,
        'left': p['left'],
        'found': p['found'],
        'cells': cells((i) => open['$i'] == null
            ? (done && (i == p['a'] || i == p['b']) ? {'c': 'hit'} : {'c': 'closed'})
            : open['$i'] == 'hit'
                ? {'c': 'hit'}
                : {'c': 'num', 'n': open['$i']}),
      };
    }
    if (kind == 'slide') {
      final rocks = ints('rocks');
      return {...base, 'cols': cols, 'left': p['left'], 'cells': cells((i) => {'c': i == p['pos'] ? 'me' : i == p['goal'] ? 'goal' : rocks.contains(i) ? 'rock' : 'floor'})};
    }
    if (kind == 'maze') {
      final walls = ints('walls'), seen = ints('seen'), trail = ints('trail');
      final rows = _int(p['rows']);
      final dark = p['dark'] == true;
      bool shown(int i) => walls.contains(i) && (p['hidden'] != true || seen.contains(i) || done);
      bool lit(int i) => !dark || done || i == p['goal'] || trail.any((t) => t == i || _neighbors(t, cols, rows).contains(i));
      return {
        ...base,
        'cols': cols,
        'left': p['left'],
        'hidden': p['hidden'],
        'dark': dark,
        'cells': cells((i) => {'c': i == p['pos'] ? 'me' : i == p['goal'] ? 'goal' : !lit(i) ? 'dark' : shown(i) ? 'wall' : 'floor'}),
      };
    }
    if (kind == 'tiles') {
      final visited = ints('visited'), holes = ints('holes');
      return {
        ...base,
        'cols': cols,
        'left': count - holes.length - visited.length,
        'cells': cells((i) => {'c': i == p['pos'] ? 'me' : holes.contains(i) ? 'wall' : visited.contains(i) ? 'done' : 'floor'}),
      };
    }
    if (kind == 'memory') {
      final syms = _int(p['syms'] ?? 4);
      return {
        ...base,
        'cols': syms == 6 ? 3 : 4,
        'seq': p['shown'] == true || done ? p['seq'] : null,
        'at': p['at'],
        'total': (p['seq'] as List).length,
        'cells': [for (var n = 0; n < syms; n++) {'c': 'sym', 'n': n}],
      };
    }
    if (kind == 'teleport') {
      final known = ints('known'), room = _int(p['room']);
      return {
        ...base,
        'cols': 2,
        'left': p['left'],
        'room': room + 1,
        'rooms': p['rooms'],
        'cells': [for (var k = 0; k < 4; k++) {'c': 'pad', 'n': known[room * 4 + k] >= 0 ? known[room * 4 + k] + 1 : null}],
      };
    }
    if (kind == 'boulder') {
      final walls = ints('walls');
      return {
        ...base,
        'cols': cols,
        'left': p['left'],
        'cells': cells((i) => {'c': i == p['pos'] ? 'me' : i == p['box'] ? 'boulder' : i == p['goal'] ? 'target' : walls.contains(i) ? 'wall' : 'floor'}),
      };
    }
    if (kind == 'arrows') {
      final walls = ints('walls'), arrows = ints('arrows');
      return {
        ...base,
        'cols': cols,
        'left': p['left'],
        'cells': cells((i) => i == p['pos']
            ? {'c': 'me'}
            : i == p['goal']
                ? {'c': 'goal'}
                : walls.contains(i)
                    ? {'c': 'wall'}
                    : arrows[i] >= 0
                        ? {'c': 'arrow', 'n': arrows[i]}
                        : {'c': 'floor'}),
      };
    }
    if (kind == 'gates') {
      final walls = ints('walls'), red = ints('red'), blue = ints('blue'), switches = ints('switches');
      final flag = _int(p['flag']);
      return {
        ...base,
        'cols': cols,
        'left': p['left'],
        'cells': cells((i) => i == p['pos']
            ? {'c': 'me'}
            : i == p['goal']
                ? {'c': 'goal'}
                : walls.contains(i)
                    ? {'c': 'wall'}
                    : red.contains(i)
                        ? {'c': 'red', 'up': flag == 0}
                        : blue.contains(i)
                            ? {'c': 'blue', 'up': flag == 1}
                            : switches.contains(i)
                                ? {'c': 'switch'}
                                : {'c': 'floor'}),
      };
    }
    if (kind == 'lights') {
      final on = p['on'] as List;
      return {...base, 'cols': cols, 'left': p['left'], 'cells': cells((i) => {'c': on[i] == true ? 'on' : 'off'})};
    }
    final cards = ints('cards'), found = ints('found'), open = ints('open');
    return {
      ...base,
      'cols': cols,
      'left': p['left'],
      'cells': [
        for (final (i, mon) in cards.indexed)
          found.contains(i)
              ? {'c': 'pair', 'mon': mon}
              : open.contains(i) || done
                  ? {'c': 'card', 'mon': mon}
                  : {'c': 'back'}
      ],
    };
  }

  /// O Pokérus (como nos jogos): 1 em pokerusRate andares alguém pega; passa para os vizinhos no time (1 em 3) e some em
  /// pokerusFloors andares. Quem teve ganha o dobro de EVs para sempre. Uma conta fixa (não mexe nos sorteios). Igual ao site.
  static const pokerusRate = 200, pokerusFloors = 4;
  static int _fnv32(String text) {
    var h = 2166136261;
    for (final c in text.codeUnits) {
      h = ((h ^ c) * 16777619) & 0xFFFFFFFF;
    }
    return h;
  }

  /// Passa o Pokérus no time (muda a lista) e devolve quem pegou agora.
  static List<int> _pokerusStep(List<Json> team, Json run) {
    int h(String tag) => _fnv32('${run['seed']}:${run['floor']}:$tag');
    final active = [for (final m in team) _int((m['pokerus'] as Map?)?['left'] ?? 0) > 0];
    final got = <int>[];
    final next = [for (final m in team) Map<String, dynamic>.from(m)];
    void infect(int i) {
      next[i] = {...next[i], 'pokerus': {'left': pokerusFloors}};
      got.add(_int(next[i]['id']));
    }

    for (var i = 0; i < team.length; i++) {
      if (team[i]['pokerus'] != null || ![for (var k = 0; k < team.length; k++) active[k] && (k - i).abs() == 1].contains(true)) continue;
      if (h('spread$i') % 3 == 0) infect(i);
    }
    if (team.isNotEmpty && !team.any((m) => m['pokerus'] != null) && h('new') % pokerusRate == 0) infect(h('who') % team.length);
    for (var i = 0; i < team.length; i++) {
      team[i] = active[i] ? {...next[i], 'pokerus': {'left': _int(next[i]['pokerus']['left']) - 1}} : next[i];
    }
    return got;
  }

  /// Os Concursos Pokémon (como nos jogos): uma vez por cidade, um Pokémon do time numa categoria (Estilo, Beleza, Fofura,
  /// Esperteza ou Força) apresenta 3 golpes; o golpe do tipo da categoria vale mais, repetir vale menos e às vezes a
  /// plateia vibra. Contra 3 rivais: o 1º lugar ganha a fita da categoria (fica no Pokémon) e o prêmio. Igual ao site.
  static const contestCats = {'cool': ('😎', 'Estilo'), 'beauty': ('🌸', 'Beleza'), 'cute': ('🎀', 'Fofura'), 'smart': ('🧠', 'Esperteza'), 'tough': ('💪', 'Força')};
  static const contestOfType = {
    'fire': 'cool', 'electric': 'cool', 'dragon': 'cool', 'flying': 'cool', 'water': 'beauty', 'ice': 'beauty', 'psychic': 'beauty', 'normal': 'cute', 'fairy': 'cute', 'grass': 'cute',
    'ghost': 'smart', 'dark': 'smart', 'poison': 'smart', 'bug': 'smart', 'rock': 'tough', 'ground': 'tough', 'fighting': 'tough', 'steel': 'tough',
  };
  static const contestRounds = 3, contestPrize = 300;

  /// Dá para entrar no concurso agora (na cidade, uma vez por visita).
  static bool contestOpen(Json run) =>
      run['town'] is Map && run['encounter'] == null && run['pending'] == null && (run['town'] as Map)['contest'] != true && teamOf(run).isNotEmpty;

  static Json? startContest(Json run, int index, String cat) {
    if (!contestOpen(run) || index < 0 || index >= teamOf(run).length || !contestCats.containsKey(cat)) return null;
    final out = {...run, 'town': {...Map<String, dynamic>.from(run['town'] as Map), 'contest': true}};
    final rand = _dice(out);
    final rivals = [
      for (var k = 0; k < 3; k++) {'name': _pick(tradeNames, rand), 'rounds': [for (var r = 0; r < 3; r++) 2 + _randInt(rand, 5)]}
    ];
    out['pending'] = {'contest': {'cat': cat, 'index': index, 'round': 0, 'hearts': <int>[], 'used': <String>[], 'rivals': rivals, 'done': false}};
    return out;
  }

  /// Uma rodada: o golpe (e o tipo dele) que ele apresenta.
  static Json contestAct(Json run, String move, String type) {
    final c0 = (run['pending'] as Map?)?['contest'] as Map?;
    if (c0 == null || c0['done'] == true || move.isEmpty) return run;
    final out = {...run};
    final rand = _dice(out);
    final match = contestOfType[type] == c0['cat'];
    final used = [for (final m in c0['used'] as List) '$m'];
    final repeat = used.contains(move);
    final cheer = rand() < 0.3;
    final hearts = math.max(0, 2 + (match ? 3 : 0) - (repeat ? 2 : 0) + (cheer ? 1 : 0));
    final list = [for (final h in c0['hearts'] as List) _int(h), hearts];
    final c = <String, dynamic>{
      ...Map<String, dynamic>.from(c0),
      'round': _int(c0['round']) + 1,
      'hearts': list,
      'used': [...used, move],
      'last': {'move': move, 'hearts': hearts, 'match': match, 'repeat': repeat, 'cheer': cheer},
    };
    if (_int(c['round']) >= contestRounds) {
      final total = list.fold(0, (a, b) => a + b);
      final rivals = (c['rivals'] as List).cast<Map>();
      final place = 1 + rivals.where((r) => (r['rounds'] as List).fold<int>(0, (a, b) => a + _int(b)) > total).length;
      c['place'] = place;
      c['done'] = true;
      final prize = place == 1 ? contestPrize : place == 2 ? contestPrize / 2 : 0;
      c['prize'] = (prize * priceScale(_int(run['floor']))).round();
      out['money'] = _int(run['money']) + _int(c['prize']);
      if (place == 1) {
        final index = _int(c['index']);
        out['team'] = [
          for (final (i, m) in teamOf(run).indexed)
            i == index ? {...m, 'ribbons': {...[for (final r in (m['ribbons'] as List?) ?? const []) '$r'], c['cat']}.toList()} : m
        ];
      }
    }
    out['pending'] = {...Map<String, dynamic>.from(run['pending'] as Map), 'contest': c};
    return out;
  }

  /// Sai do concurso (acabou).
  static Json finishContest(Json run) => ((run['pending'] as Map?)?['contest'] as Map?)?['done'] == true ? {...run, 'pending': null} : run;

  /// Quantos andares o Repelente dura.
  static const repelFloors = 5;

  /// O Repelente está valendo (os caminhos de selvagens somem).
  static bool repelOn(Json run) => run['repel'] is Map && _int(run['floor']) - _int(run['repel']['floor']) < repelFloors;

  /// Andares que o Repelente ainda dura (0: acabou).
  static int repelLeft(Json run) => repelOn(run) ? repelFloors - (_int(run['floor']) - _int(run['repel']['floor'])) : 0;

  /// Os caminhos sem os de selvagens, com o Repelente (se sobrar algum). Igual ao site.
  static Json? _repelled(Json run, Json? route) {
    if (!repelOn(run) || route == null || route['options'] is! List) return route;
    final options = [for (final o in route['options'] as List) if ((o as Map)['kind'] != 'wild') o];
    return options.isEmpty ? route : {...route, 'options': options};
  }

  /// Usa um Repelente (da bolsa): vale já nos caminhos de agora e por repelFloors andares. null se não dá.
  static Json? applyRepel(Json run) {
    if (_int(run['repels'] ?? 0) <= 0 || repelOn(run) || run['encounter'] != null || run['pending'] != null) return null;
    final out = {...run, 'repels': _int(run['repels']) - 1, 'repel': {'floor': run['floor']}};
    return {...out, 'route': _repelled(out, run['route'] == null ? null : Map<String, dynamic>.from(run['route'] as Map))};
  }

  /// Cut: uma vez por rota, corta a árvore e abre um caminho escondido (um selvagem raro do lugar). null se não dá.
  static Json? cutPath(Json run) {
    final route = run['route'] as Map?;
    final options = route?['options'] as List? ?? const [];
    if (!hasHm(run, 'cut') || route == null || options.length < 2 || run['encounter'] != null || run['pending'] != null) return null;
    if (run['cutLeg'] == (run['leg'] ?? 1)) return null;
    return {
      ...run,
      'cutLeg': run['leg'] ?? 1,
      'route': {
        ...Map<String, dynamic>.from(route),
        'options': [...options, {'kind': 'wild', 'biome': route['biome'], 'rare': true, 'cut': true}],
      },
    };
  }
  /// Onde há rochas para quebrar (Rock Smash) e pedras para empurrar (Strength).
  static const smashBiomes = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'desert', 'dunes', 'ruins', 'volcano', 'waterfall'];
  static const strengthBiomes = ['cave', 'mountain', 'icecave', 'crystal', 'lavacave', 'poisoncave', 'seacave', 'ruins', 'temple', 'waterfall'];
  static bool _hmPathOk(Json run, String hm, List<String> biomes, String leg) {
    final route = run['route'] as Map?;
    return hasHm(run, hm) &&
        route != null &&
        biomes.contains(route['biome']) &&
        (route['options'] as List? ?? const []).length >= 2 &&
        route['town'] != true &&
        run['encounter'] == null &&
        run['pending'] == null &&
        run[leg] != (run['leg'] ?? 1);
  }

  static Json _withPath(Json run, String leg, Json node) {
    final route = Map<String, dynamic>.from(run['route'] as Map);
    return {...run, leg: run['leg'] ?? 1, 'route': {...route, 'options': [...route['options'] as List, node]}};
  }

  /// Rock Smash: uma vez por rota, nos lugares de pedra, quebra a rocha e aparece um selvagem raro de lá. null se não dá.
  static Json? smashPath(Json run) => _hmPathOk(run, 'rock-smash', smashBiomes, 'smashLeg')
      ? _withPath(run, 'smashLeg', {'kind': 'wild', 'biome': (run['route'] as Map)['biome'], 'rare': true, 'smash': true})
      : null;

  /// Strength: uma vez por rota, nas cavernas e montanhas, empurra a pedra e abre o caminho de um treinador forte (sempre
  /// deixa um item).
  static Json? strengthPath(Json run) =>
      _hmPathOk(run, 'strength', strengthBiomes, 'strengthLeg') ? _withPath(run, 'strengthLeg', {'kind': 'ace', 'strength': true}) : null;


  /// Dupla de treinadores: chance de um treinador vir acompanhado.
  static const doubleChance = 0.2;

  /// A partir deste andar, a dupla de treinadores é batalha dupla de verdade (2 contra 2), se você tem 2 de pé. Igual ao site.
  static const doubleFloor = 15;

  /// Na dupla de treinadores, quantos de cada um (os dois juntos: no máximo 6, o limite da batalha). Igual ao site.
  static const pairTeam = 3;
  static bool isDoubleBattle(Json run) =>
      run['encounter']?['pair'] == true && _int(run['floor']) >= doubleFloor && teamOf(run).where((m) => hpOf(m) > 0).length >= 2;

  /// A revanche: o Campeão vencido vem com o time de alguns andares à frente.
  static const rematchFloors = 5;
  /// A área do Nuzlocke (um capturado em cada): a rota, a cidade dela ou o lugar (caverna, floresta...) em que você está.
  /// Igual ao site.
  /// Nuzlocke: a área já deu o encontro dela (vale para sempre na corrida: voltar para a floresta ou para a caverna
  /// não dá outra captura). Igual ao site.
  static bool areaUsed(Json run) => ((run['caughtAreas'] as List?) ?? const []).contains(nuzlockeArea(run)) || run['caughtArea'] == nuzlockeArea(run);

  static String nuzlockeArea(Json run) =>
      '${legOf(run)}:${run['dungeon']?['place'] ?? (routePos(run) >= routeLength ? 'city' : 'route')}';

  /// O começo da rota de agora (o andar depois da última cidade).
  static int legOf(Json run) => _int(run['floor']) - routePos(run) - _n(run, 'detour');

  /// O rival da região que aparece de surpresa: o último que você já enfrentou na história (ou o primeiro). null se a região
  /// não tem rival. Igual ao site.
  static Json? rivalBoss(FactoryData data, Json run) {
    final game = data.bosses[_int(run['boss']['region'])];
    final leaders = (game['leaders'] as List).cast<Map>();
    final step = _int(run['boss']['step']);
    final rivals = [for (var k = 0; k < leaders.length; k++) if (leaders[k]['kind'] == 'rival' && leaders[k]['guest'] != true) k];
    if (rivals.isEmpty) return null;
    final met = rivals.where((k) => k < step).toList();
    return withRivalStarter(data, run, {'region': game['region'], 'game': game['game'], ...Map<String, dynamic>.from(leaders[met.isNotEmpty ? met.last : rivals.first])});
  }

  static Json rematchBoss(FactoryData data, Json run) {
    final game = data.bosses[_int(run['rematch']?['region'] ?? run['boss']['region'])];
    final leaders = (game['leaders'] as List).cast<Map>();
    final champ = leaders.where((l) => l['kind'] == 'champion').firstOrNull ?? leaders.last;
    return {'region': game['region'], 'game': game['game'], ...Map<String, dynamic>.from(champ)};
  }

  /// A Creche (na cidade): deixa um Pokémon, ele ganha um nível por andar; buscando depois de daycareEgg andares, vem junto
  /// um ovo (a forma básica dele, com IVs bons), que vai no time (🥚, ocupando uma vaga, sem lutar) e choca depois de
  /// eggBattles vitórias. Igual ao site.
  static const daycareEgg = 4;
  static const eggBattles = 10;

  /// Vagas para Pokémon no time: cada ovo ocupa uma.
  static int teamRoom(Json run) => maxTeam - eggsOf(run).length;

  /// O PC (como nos jogos): os capturados que não cabem no time ficam guardados nele, em [pcBoxes] caixas de 6×6 (com
  /// nome); no Centro Pokémon da cidade dá para mexer: arrastar um Pokémon para outra vaga (do time ou do PC) troca os
  /// dois. Quem está no PC fica curado. run['pc']: as vagas (null = vazia). Igual ao site.
  static const pcBox = 36, pcBoxes = 8, pcSize = pcBox * pcBoxes;

  /// As vagas do PC (null = vazia), [pcSize] no total.
  static List<Json?> pcSlots(Json run) {
    final pc = (run['pc'] as List?) ?? const [];
    return [for (var k = 0; k < pcSize; k++) k < pc.length && pc[k] != null ? Map<String, dynamic>.from(pc[k] as Map) : null];
  }

  /// Os guardados (sem as vagas vazias).
  static List<Json> pcOf(Json run) => [for (final m in (run['pc'] as List?) ?? const []) if (m != null) Map<String, dynamic>.from(m as Map)];

  /// O nome da caixa (o que você escolheu ou "Box 1"...).
  static String boxName(Json run, int box) {
    final names = (run['pcNames'] as List?) ?? const [];
    final name = box < names.length ? '${names[box] ?? ''}' : '';
    return name.isNotEmpty ? name : 'Box ${box + 1}';
  }

  static List<Json?> _trimPc(List<Json?> pc) {
    final out = [...pc];
    while (out.isNotEmpty && out.last == null) {
      out.removeLast();
    }
    return out;
  }

  /// O PC com o Pokémon na primeira vaga vazia (null: cheio).
  static List<Json?>? pcPut(Json run, Json mon) {
    final pc = pcSlots(run);
    final k = pc.indexOf(null);
    if (k < 0) return null;
    pc[k] = mon;
    return _trimPc(pc);
  }

  /// Está no Centro Pokémon da cidade (onde fica o PC).
  static bool atPc(Json run) => pendingOf(run)?['center'] == true && pendingOf(run)?['town'] == true;

  /// Na Creche (o evento do andar): dá para deixar ou buscar o Pokémon. Igual ao site.
  static bool atDaycare(Json run) => (pendingOf(run)?['event'] as Map?)?['kind'] == 'daycare';

  /// Arrasta um Pokémon (from) para outra vaga (to): (where: 'team' | 'pc', index). Vaga com alguém: os dois trocam de
  /// lugar; vaga vazia: ele vai para lá (na vaga vazia do time, entra no fim do time). O time nunca fica vazio. Igual ao site.
  static Json? pcMove(Json run, ({String where, int index}) from, ({String where, int index}) to) {
    if (!atPc(run) || (from.where == to.where && from.index == to.index)) return null;
    final team = <Json?>[...teamOf(run)];
    final pc = pcSlots(run);
    Json? get(({String where, int index}) l) => l.where == 'team' ? (l.index >= 0 && l.index < team.length ? team[l.index] : null) : (l.index >= 0 && l.index < pc.length ? pc[l.index] : null);
    void set(({String where, int index}) l, Json? m) => l.where == 'team' ? team[l.index] = m : pc[l.index] = m;
    final a = get(from);
    if (a == null || (to.where == 'pc' && !(to.index >= 0 && to.index < pcSize)) || (to.where == 'team' && to.index < 0)) return null;
    final b = get(to);
    if (to.where == 'team' && b == null) {
      // Na vaga vazia do time: entra no fim (se couber).
      if (from.where == 'team' || team.length >= teamRoom(run)) return null;
      set(from, null);
      team.add(a);
    } else {
      set(to, a);
      set(from, b);
    }
    final heal = from.where == 'pc' || to.where == 'pc';
    final nextTeam = [for (final m in team) if (m != null) heal ? {...m, 'hp': 1} : m];
    if (nextTeam.isEmpty) return null;
    final out = _copy(run);
    out['team'] = nextTeam;
    out['pc'] = _trimPc([for (final m in pc) m == null ? null : {...m, 'hp': 1}]);
    return out;
  }

  /// Organiza a caixa (as vagas cheias primeiro): pelo número da Pokédex ('dex'), pelo nível (do maior para o menor) ou
  /// pelo tipo (o primeiro tipo, depois o número). Igual ao site.
  static const pcSorts = ['dex', 'level', 'type'];
  static Json sortBox(Json run, int box, String by, FactoryData data) {
    if (box < 0 || box >= pcBoxes || !pcSorts.contains(by)) return run;
    final pc = pcSlots(run);
    final start = box * pcBox;
    final mons = [for (var k = start; k < start + pcBox; k++) if (pc[k] != null) pc[k]!];
    String type(Json m) => '${(data.speciesOf(_int(m['id']))?.elementAtOrNull(4) as List?)?.firstOrNull ?? 'zzz'}';
    int byId(Json a, Json b) => _int(a['id']) - _int(b['id']);
    mons.sort((a, b) => switch (by) {
          'level' => _int(b['level']) - _int(a['level']) != 0 ? _int(b['level']) - _int(a['level']) : byId(a, b),
          'type' => type(a).compareTo(type(b)) != 0 ? type(a).compareTo(type(b)) : byId(a, b),
          _ => byId(a, b) != 0 ? byId(a, b) : _int(b['level']) - _int(a['level']),
        });
    for (var k = 0; k < pcBox; k++) {
      pc[start + k] = k < mons.length ? mons[k] : null;
    }
    return {...run, 'pc': _trimPc(pc)};
  }

  /// Os fundos das caixas do PC (como nos jogos). Igual ao site.
  static const pcWalls = ['classic', 'forest', 'cave', 'sea', 'desert', 'snow', 'volcano', 'night'];

  /// O fundo da caixa.
  static String boxWall(Json run, int box) {
    final walls = (run['pcWalls'] as List?) ?? const [];
    final w = box < walls.length ? walls[box] : null;
    return pcWalls.contains(w) ? w as String : pcWalls[box % pcWalls.length];
  }

  /// Troca o fundo da caixa pelo seguinte.
  static Json nextWall(Json run, int box) {
    if (box < 0 || box >= pcBoxes) return run;
    final walls = [for (var k = 0; k < pcBoxes; k++) boxWall(run, k)];
    walls[box] = pcWalls[(pcWalls.indexOf(walls[box]) + 1) % pcWalls.length];
    return {...run, 'pcWalls': walls};
  }

  /// O apelido (até 12 letras; vazio tira) de quem está no time ou no PC.
  static Json setNick(Json run, ({String where, int index}) at, String nick) {
    var clean = nick.trim();
    if (clean.length > 12) clean = clean.substring(0, 12);
    Json put(Map m) => {...Map<String, dynamic>.from(m)..remove('nick'), if (clean.isNotEmpty) 'nick': clean};
    if (at.where == 'team') {
      final team = teamOf(run);
      if (at.index < 0 || at.index >= team.length) return run;
      team[at.index] = put(team[at.index]);
      return {...run, 'team': team};
    }
    final pc = [...((run['pc'] as List?) ?? const [])];
    if (at.index < 0 || at.index >= pc.length || pc[at.index] == null) return run;
    pc[at.index] = put(pc[at.index] as Map);
    return {...run, 'pc': pc};
  }

  /// O jogo da corrida (1º, 2º...): cada um é um degrau de dificuldade ([gameTier]).
  static int gameOf(Json run) => tierOf(run) + 1;

  /// O próximo chefe é a primeira da Elite dos Quatro: depois dele, as lutas da Liga vêm uma atrás da outra.
  static bool leagueAhead(FactoryData data, Json run) {
    final boss = run['boss'] as Map?;
    final region = boss?['region'];
    if (region is! int || region < 0 || region >= data.bosses.length) return false;
    final leaders = data.bosses[region]['leaders'] as List;
    final step = _int(boss!['step']);
    return step < leaders.length && leaders[step]['kind'] == 'elite' && (step == 0 || leaders[step - 1]['kind'] != 'elite');
  }

  /// Dá nome à caixa (até 16 letras; vazio volta ao "Box N").
  static Json renameBox(Json run, int box, String name) {
    if (box < 0 || box >= pcBoxes) return run;
    final old = (run['pcNames'] as List?) ?? const [];
    final names = [for (var k = 0; k < pcBoxes; k++) k < old.length ? '${old[k] ?? ''}' : ''];
    final clean = name.trim();
    names[box] = clean.length > 16 ? clean.substring(0, 16) : clean;
    return {...run, 'pcNames': names};
  }
  static const eggIvs = 20;
  static const eggLevel = 5;
  static Json? leaveDaycare(Json run, int index, [FactoryData? data]) {
    if (data != null && !daycareHere(data, run) && !atDaycare(run)) return null;
    final team = teamOf(run);
    if (run['daycare'] != null || team.length < 2 || index < 0 || index >= team.length) return null;
    final mon = team.removeAt(index);
    return {...run, 'team': team, 'daycare': {'mon': mon, 'floor': run['floor']}};
  }

  static Json? takeDaycare(Json run, FactoryData data) {
    final care = run['daycare'] as Map?;
    // O Pokémon volta para o time e, com o ovo pronto, ele também precisa de uma vaga.
    final egg = math.max(0, _int(run['floor']) - _int(care?['floor'])) >= daycareEgg;
    if (care == null || teamOf(run).length + (egg ? 1 : 0) >= teamRoom(run)) return null;
    final out = _copy(run)..['daycare'] = null;
    final rand = _dice(out);
    final steps = math.max(0, _int(run['floor']) - _int(care['floor']));
    final mon = Map<String, dynamic>.from(care['mon'] as Map);
    final (grown, _) = levelTo(mon, _int(mon['level']) + steps, data, rand, regionOf(data, run));
    out['team'] = [...teamOf(run), grown];
    // O ovo leva o que o filhote herda (como nos jogos): os IVs e os golpes de quem ficou na Creche.
    if (steps >= daycareEgg) out['eggs'] = [...((run['eggs'] as List?) ?? const []), {'id': baseForm(data, _int(mon['id'])), 'left': eggBattles, 'parent': parentOf(mon)}];
    return out;
  }

  /// Os ovos que vão com você (cada um: {id, left: vitórias que faltam}).
  /// O que o ovo da Creche leva de quem ficou lá: os IVs e os golpes (para o filhote herdar). Igual ao site.
  static Json parentOf(Map mon) => {
        'id': mon['id'],
        'ivs': {for (final s in stats) s: _int((mon['ivs'] as Map?)?[s] ?? 0)},
        'moves': [for (final m in (mon['moves'] as List?) ?? const []) '$m'],
      };

  /// Os 3 melhores IVs do pai (empate: na ordem dos atributos) passam para o filhote, ficando o maior.
  static Json inheritIvs(Map? ivs, Map parent) {
    final best = ([...stats]..sort((a, b) => _int(parent[b] ?? 0) - _int(parent[a] ?? 0) != 0 ? _int(parent[b] ?? 0) - _int(parent[a] ?? 0) : stats.indexOf(a) - stats.indexOf(b))).take(3).toList();
    return {for (final s in stats) s: best.contains(s) ? math.max(_int(ivs?[s] ?? 0), _int(parent[s] ?? 0)) : _int(ivs?[s] ?? 0)};
  }

  /// Os golpes do filhote (como nos jogos): os do pai que ele aprende (de ovo ou por nível) primeiro e, no resto, os do
  /// nível dele. learnset: os golpes da espécie ([golpe, método, nível]); own: os do nível. Até 4. Igual ao site.
  static List<String> eggMoves(List? parentMoves, List learnset, List<String> own) {
    final can = {for (final m in learnset.cast<List>()) if (m[1] == 'egg' || m[1] == 'level-up') '${m[0]}'};
    final out = <String>[];
    for (final m in [...[for (final x in parentMoves ?? const []) '$x'].where(can.contains), ...own]) {
      if (!out.contains(m) && out.length < 4) out.add(m);
    }
    return out;
  }

  static List<Json> eggsOf(Json run) => [for (final e in (run['eggs'] as List?) ?? const []) Map<String, dynamic>.from(e as Map)];

  /// Mais uma vitória para os ovos; o primeiro pronto choca (se a captura da luta não ocupou a vez, ele espera a próxima).
  static Json? _hatch(Json out, bool captured) {
    final eggs = [for (final e in eggsOf(out)) {...e, 'left': math.max(0, _int(e['left']) - 1)}];
    if (eggs.isEmpty) return null;
    Json? born;
    final ready = captured ? -1 : eggs.indexWhere((e) => _int(e['left']) <= 0);
    if (ready >= 0) {
      final egg = eggs.removeAt(ready);
      born = {'id': egg['id'], 'level': eggLevel, 'egg': true, if (egg['mystery'] == true) 'mystery': true, if (egg['shiny'] == true) 'shiny': true, if (egg['parent'] != null) 'parent': egg['parent']};
    }
    out['eggs'] = eggs;
    return born;
  }

  /// Solta o capturado (o time está cheio e você não quer trocar ninguém).
  static Json skipCapture(Json run) {
    if (run['pending'] == null) return run;
    final out = _copy(run);
    (out['pending'] as Map)['capture'] = null;
    return out;
  }

  /// A troca: quem está na posição index vai e vem o oferecido, tradeLevels níveis acima (evolui se der), com o item dele. Igual ao site.
  static const tradeLevels = 3;
  static Json tradeMon(Json run, int index, FactoryData data) {
    final offer = pendingOf(run)?['trade'] as Map?;
    final team = teamOf(run);
    if (offer == null || index < 0 || index >= team.length) return run;
    final out = _copy(run);
    (out['pending'] as Map)['trade'] = null;
    out['trades'] = ((run['trades'] as num?) ?? 0).toInt() + 1;
    _tradeIn(run, out, index, offer, data);
    return out;
  }

  /// Quem evolui ao ser trocado (como nos jogos): chega já evoluído, seja qual for o nível. Igual ao site.
  static const tradeEvos = {64: 65, 67: 68, 75: 76, 93: 94, 525: 526, 533: 534, 708: 709, 710: 711};

  /// Quem vem de uma troca chega com o apelido e o nome do treinador de antes (o OT), como nos jogos. Os das trocas
  /// famosas têm o apelido de lá; os outros, um da lista. Não gasta o sorteio da corrida. Igual ao site.
  static const tradeNicks = {122: 'Marcel', 124: 'Zynx', 83: "Ch'Ding", 108: 'Marc', 101: 'Doris', 114: 'Tangeny', 86: 'Sailor', 30: 'Rickey', 33: 'Spot', 63: 'Abby', 66: 'Muscle', 296: 'Makit', 415: 'Cherry'};
  static const tradeNames = ['Buddy', 'Lucky', 'Sunny', 'Pip', 'Coco', 'Biscuit', 'Nugget', 'Mochi', 'Pepper', 'Ziggy', 'Bubbles', 'Rocky'];
  static const tradeOts = ['Turner', 'Doris', 'Clifton', 'Norma', 'Mallory', 'Kimi', 'Sid', 'Tyler', 'Emy', 'Haden', 'Garret', 'Wendy'];
  static Json tradeTag(Json run, int id) {
    final k = {'seed': run['seed'], 'floor': _int(run['floor']) * 31 + _n(run, 'trades')};
    final nick = tradeNicks[id] ?? tradeNames[(followRoll(k, 2246822519) * tradeNames.length).floor()];
    return {'nick': nick, 'ot': tradeOts[(followRoll(k, 3266489917) * tradeOts.length).floor()]};
  }

  /// O oferecido entra no lugar de quem foi: tradeLevels acima (sem passar do limite de nível), evoluído pela troca,
  /// com mais XP dali em diante. Na rota vem a forma do nível dele; o morador da cidade dá exatamente o que ofereceu.
  static void _tradeIn(Json run, Json out, int index, Map offer, FactoryData data, {bool exact = false}) {
    final mon = teamOf(run)[index];
    final team = teamOf(out);
    final rand = _dice(out);
    final from = _int(mon['level']);
    final cap = levelCapOf(data, run);
    final level = math.max(from, cap == null ? from + tradeLevels : math.min(from + tradeLevels, cap));
    final fresh = newMon(exact ? _int(offer['id']) : devolve(data, _int(offer['id']), from), from, rand, 10, offer['shiny'] == true);
    var (grown, _) = levelTo(fresh, level, data, rand, regionOf(data, run));
    final evo = tradeEvos[_int(grown['id'])];
    if (evo != null && data.species[evo] != null) grown = {...grown, 'id': evo};
    team[index] = {...grown, 'traded': true, ...tradeTag(run, _int(grown['id'])), 'item': mon['item'], 'extras': mon['extras'] ?? <String>[]};
    out['team'] = team;
    _addDex(out, _int(grown['id']));
  }

  /// A troca da cidade (as trocas com moradores dos jogos): só nas cidades que têm uma, com os Pokémon de lá (em Pewter,
  /// um Abra por um Mr. Mime). Uma por cidade; serve qualquer estágio da linha pedida. Igual ao site.
  /// A família (a primeira forma da linha): a troca aceita o pedido em qualquer estágio.
  static int familyOf(FactoryData data, int id) => devolve(data, id, 0);

  static bool _monoOk(Json run, FactoryData data, int id) {
    final mono = run['mono'] as List?;
    return mono == null || ((data.speciesOf(id)?.elementAtOrNull(4) as List?) ?? const []).any(mono.contains);
  }

  /// A troca da cidade de agora, como nos jogos (FEATURES.trade: quem o morador quer e quem ele dá); null se lá não tem.
  static Map<String, dynamic>? _townTradeOffer(Json run, FactoryData data, double Function() rand) {
    final trade = featuresOf(data, run)['trade'] as List?;
    if (trade == null || trade.length < 2) return null;
    final want = _int(trade[0]), give = _int(trade[1]);
    if (data.species[want] == null || data.species[give] == null || !_monoOk(run, data, give)) return null;
    return {'want': want, 'give': give, if (rand() < shinyChance * ((run['shinyRate'] as num?) ?? 1)) 'shiny': true};
  }

  /// Quem do time serve para a troca da cidade (posições). Igual ao site.
  static List<int> townTradeable(Json run, FactoryData data) {
    final offer = (run['town'] as Map?)?['trade'] as Map?;
    if (offer == null || offer['done'] == true || run['encounter'] != null || run['pending'] != null) return const [];
    final team = teamOf(run);
    final want = familyOf(data, _int(offer['want']));
    return [for (var i = 0; i < team.length; i++) if (team[i]['egg'] != true && familyOf(data, _int(team[i]['id'])) == want) i];
  }

  /// Faz a troca da cidade com quem está na posição index. Igual ao site.
  static Json townTrade(Json run, int index, FactoryData data) {
    if (!townTradeable(run, data).contains(index)) return run;
    final out = _copy(run);
    final offer = Map<String, dynamic>.from((out['town'] as Map)['trade'] as Map);
    (out['town'] as Map)['trade'] = {...offer, 'done': true};
    out['trades'] = ((run['trades'] as num?) ?? 0).toInt() + 1;
    _tradeIn(run, out, index, {'id': offer['give'], 'shiny': offer['shiny']}, data, exact: true);
    ((out['town'] as Map)['trade'] as Map)['got'] = teamOf(out)[index]['id'];
    return out;
  }

  /// A Safari Zone (como nos jogos): um caminho sem batalha que às vezes aparece na rota. Você paga a entrada e recebe
  /// safariBalls Safari Balls; aparecem até safariEncounters Pokémon raros, um de cada vez. Em cada um: jogar a bola, a
  /// isca (ele foge menos, mas fica mais difícil de pegar) ou a pedra (mais fácil de pegar, mas foge mais). Igual ao site.
  static const safariFee = 500, safariBalls = 10, safariEncounters = 5, safariFlee = 0.15;
  static const safariMons = [113, 115, 123, 127, 128, 147, 111, 102, 114, 214, 203, 241, 234, 193, 453, 455, 451, 108, 84, 46, 29, 32, 25, 440];

  /// Quem pode aparecer no Safari desta corrida (no Monotipo, só os do tipo).
  static List<int> safariPool(Json run, FactoryData data) => [for (final id in safariMons) if (data.species[id] != null && _monoOk(run, data, id)) id];

  /// As chances de agora: de a Safari Ball pegar e de ele fugir depois da sua jogada.
  static ({double catchRate, double flee}) safariRates(FactoryData data, Map? safari) {
    final mon = safari?['mon'] as Map?;
    if (mon == null) return (catchRate: 0, flee: 0);
    final base = math.min(0.9, 0.2 + (_int(data.speciesOf(_int(mon['id']))?.elementAtOrNull(5) ?? 45) / 255) * 0.6);
    final mood = safari?['mood'];
    return (
      catchRate: math.min(0.95, base * (mood == 'angry' ? 1.6 : mood == 'eating' ? 0.6 : 1)),
      flee: math.min(0.9, safariFlee * (mood == 'angry' ? 2 : mood == 'eating' ? 0.35 : 1)),
    );
  }

  /// O próximo Pokémon do Safari (mon: null quando acabaram as bolas ou os encontros).
  static Map<String, dynamic> _safariNext(Map safari, Json run, FactoryData data, double Function() rand) {
    final pool = safariPool(run, data);
    final next = Map<String, dynamic>.from(safari);
    if (_int(safari['balls'] ?? 0) <= 0 || _int(safari['left'] ?? 0) <= 0 || pool.isEmpty) return next..['mon'] = null..['mood'] = null;
    final id = pool[(rand() * pool.length).floor()];
    final shiny = rand() < shinyChance * ((run['shinyRate'] as num?) ?? 1);
    return next
      ..['left'] = _int(safari['left']) - 1
      ..['mood'] = null
      ..['mon'] = {'id': id, 'level': foeLevelAt(_int(run['floor'])), if (shiny) 'shiny': true};
  }

  /// Uma jogada no Safari: 'ball', 'bait', 'rock' ou 'run' (deixa este e procura outro). Igual ao site.
  static Json safariAct(Json run, FactoryData data, String action) {
    final safari = pendingOf(run)?['safari'] as Map?;
    final mon = safari?['mon'] as Map?;
    if (safari == null || mon == null || pendingOf(run)?['capture'] != null) return run;
    if (!const ['ball', 'bait', 'rock', 'run'].contains(action)) return run;
    if (action == 'ball' && _int(safari['balls'] ?? 0) <= 0) return run;
    final out = _copy(run);
    final rand = _dice(out);
    final pending = out['pending'] as Map;
    var next = <String, dynamic>{...Map<String, dynamic>.from(safari), 'last': null, 'lastId': mon['id']};
    if (action == 'ball') {
      next['balls'] = _int(safari['balls']) - 1;
      if (rand() < safariRates(data, safari).catchRate) {
        pending['capture'] = {'id': mon['id'], 'level': mon['level'], if (mon['shiny'] == true) 'shiny': true};
        pending['ball'] = 'safari-ball';
        pending['safari'] = _safariNext({...next, 'caught': _int(safari['caught'] ?? 0) + 1, 'last': 'caught'}, out, data, rand);
        return out;
      }
      next['last'] = 'broke';
    } else if (action == 'bait') {
      next = {...next, 'mood': 'eating', 'last': 'bait'};
    } else if (action == 'rock') {
      next = {...next, 'mood': 'angry', 'last': 'rock'};
    } else {
      pending['safari'] = _safariNext({...next, 'last': 'left'}, out, data, rand);
      return out;
    }
    // Depois da sua jogada, ele pode fugir (sem bolas, o Safari acaba).
    if (_int(next['balls'] ?? 0) <= 0) {
      next = {...next, 'mon': null, 'mood': null};
    } else if (rand() < safariRates(data, next).flee) {
      next = _safariNext({...next, 'last': 'fled'}, out, data, rand);
    }
    pending['safari'] = next;
    return out;
  }

  /// Sai do Safari (as bolas que sobraram ficam lá). Igual ao site.
  static Json leaveSafari(Json run) {
    if (pendingOf(run)?['safari'] == null) return run;
    final out = _copy(run);
    (out['pending'] as Map)['safari'] = null;
    return out;
  }

  /// Sorteia os caminhos do andar de novo (melhoria "reroll": algumas vezes por corrida). null se não dá. Igual ao site.
  static Json? rerollRoute(Json run, FactoryData data) {
    final left = ((run['rerolls'] as num?) ?? 0).toInt();
    if (left <= 0 || run['route'] == null || run['encounter'] != null || run['pending'] != null) return null;
    final out = _copy(run)..['rerolls'] = left - 1;
    out['route'] = routeOptions(out, data, _dice(out));
    return out;
  }

  /// Recusa a troca.
  /// O clima de cada lugar (chances): sol e areia no deserto, chuva no mar e no pântano, neve na neve, sol no vulcão; às
  /// vezes sol ou chuva na grama, na floresta e na cidade. Lugares fechados (todas as cavernas e grutas, esgoto, torre,
  /// ginásio, Liga) sem clima: lá dentro não chove. Igual ao site.
  static const sceneWeather = <String, List<(String, double)>>{
    'desert': [('sand', 0.6), ('sun', 0.25)], 'volcano': [('sun', 0.6)], 'snow': [('snow', 0.65)],
    'beach': [('sun', 0.35), ('rain', 0.25)], 'water': [('rain', 0.55), ('sun', 0.1)], 'swamp': [('rain', 0.5)],
    'grass': [('sun', 0.15), ('rain', 0.15)], 'forest': [('rain', 0.2), ('sun', 0.1)], 'mountain': [('sun', 0.1)],
    'sky': [('sun', 0.2), ('rain', 0.2)], 'city': [('rain', 0.12), ('sun', 0.12)],
    'ruins': [('sun', 0.15)], 'flowers': [('sun', 0.25), ('rain', 0.1)], 'dunes': [('sand', 0.55)], 'bamboo': [('rain', 0.2), ('sun', 0.1)],
    'lake': [('rain', 0.7)], 'lakeside': [('sun', 0.2), ('rain', 0.2)], 'acuity': [('snow', 0.65)], 'wildarea': [('sun', 0.2), ('rain', 0.2)], 'skypillar': [('sun', 0.2)],
  };

  /// A música do mapa (andando na rota e na cidade): um tema original por região, mais calmo. Igual ao site.
  /// O lugar da última batalha das regiões sem arena de campeão (os outros jogos e as expansões). Igual ao site.
  static const championArenas = {'hisui': 'spearpillar', 'orre': 'tower', 'fiore': 'temple', 'almia': 'mansion', 'oblivia': 'ruins', 'kitakami': 'crystal', 'blueberry': 'league', 'sevii': 'tower', 'armor': 'dojo', 'crown': 'snow', 'orange': 'league'};
  static const mapRegions = ['kanto', 'johto', 'hoenn', 'sinnoh', 'unova', 'kalos', 'alola', 'galar', 'paldea', 'hisui', 'orre', 'fiore', 'almia', 'oblivia', 'kitakami', 'blueberry', 'sevii', 'armor', 'crown', 'orange'];
  static String? mapMusic(FactoryData data, Map? run) {
    final region = regionOf(data, run)?.toLowerCase();
    return region == null ? null : 'map_${mapRegions.contains(region) ? region : 'kanto'}';
  }

  /// A música das batalhas da corrida (selvagens e treinadores; os chefes têm a deles): o tema da região,
  /// o mesmo do mapa (que continua tocando). Igual ao site.
  static String battleMusic(FactoryData data, Map? run) => mapMusic(data, run) ?? 'map_kanto';

  /// Quem cura fora da cidade (a Enfermeira Joy só fica no Centro Pokémon da cidade): um por andar. Igual ao site.
  static const healers = [('sd-pokemonbreederf', 'Pokémon Breeder'), ('sd-doctor', 'Doctor'), ('sd-pokemonrangerf', 'Pokémon Ranger'), ('sd-aromalady', 'Aroma Lady')];
  static (String, String) healerOf(Json run) => healers[(_int(run['seed'] ?? 0) + _int(run['floor'])) % healers.length];

  /// Os lugares da cidade (onde ficam o Poké Mart e a Enfermeira Joy).
  static bool inTown(String scene) => isCity(scene) || scene == 'center' || scene == 'tower' || scene.startsWith('gym-') || scene.startsWith('champion-');

  /// As estações (como no Black & White: mudam a cada mês) e a noite (pelo relógio de verdade). Igual ao site.
  static const seasons = ['spring', 'summer', 'autumn', 'winter'];

  /// Os tipos que aparecem mais em cada estação e à noite.
  static const seasonTypes = {'spring': ['grass', 'fairy'], 'summer': ['fire', 'water'], 'autumn': ['bug', 'ground'], 'winter': ['ice']};
  static const nightTypes = ['ghost', 'dark'];

  /// Quem só aparece de noite ou só de dia (como nos jogos de Johto em diante): Hoothoot, Gastly, Murkrow, Misdreavus,
  /// Spinarak, Oddish... à noite; Pidgey, Ledyba, Sentret, Sunkern, Caterpie... de dia. Só vale com a hora de quem joga
  /// (node.night). Igual ao site.
  static const nightOnly = [163, 164, 92, 93, 198, 200, 167, 168, 43, 44, 269, 290, 425, 426, 570, 571, 714, 734, 735, 821];
  static const dayOnly = [16, 165, 166, 161, 162, 191, 10, 13, 187, 263, 396, 504, 505, 506, 731, 819, 761];

  /// Neve só onde é lugar de neve e areia só onde é deserto (fora os lugares do mapa que têm isso nos jogos: CLIMATE). Igual ao site.
  static const snowScenes = ['snow', 'acuity'];
  static const sandScenes = ['desert', 'dunes'];

  /// A hora e a estação de agora: noite das 19h às 6h; a estação pelo mês (jan primavera, fev verão, mar outono, abr inverno...).
  /// A Pokédex de habitat (como a de Diamond/Pearl e a de Legends: Arceus): onde a espécie vive (os lugares da rota),
  /// se só sai de dia ou à noite e se é o surto de hoje (day: o dia de clockOf). Igual ao site.
  static ({List<String> places, String? time, bool outbreak}) habitatOf(FactoryData data, int id, [int? day]) => (
        places: [for (final b in (data.species[id]?.elementAtOrNull(6) as List?) ?? const []) '$b'],
        time: dayOnly.contains(id) ? 'day' : nightOnly.contains(id) ? 'night' : null,
        outbreak: day != null && outbreakOf(data, day) == id,
      );

  static ({bool night, bool dusk, String season, int? day}) clockOf([DateTime? date]) {
    final now = date ?? DateTime.now();
    // day: o dia de quem joga (muda à meia-noite; o surto do dia). dusk: o crepúsculo (17h e 18h), antes da noite.
    return (
      night: now.hour >= 19 || now.hour < 6,
      dusk: now.hour >= 17 && now.hour < 19,
      season: seasons[(now.month - 1) % 4],
      day: DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 86400000,
    );
  }

  /// O clima com que a batalha do andar começa ('' sem clima): pelo lugar, sempre o mesmo para a mesma corrida e andar.
  /// O clima único desta rota ou deste lugar, como nos jogos (tool/factory_routes.py, CLIMATE): a chuva sem parar no
  /// Lake of Rage, as cinzas da Route 113, o Diamond Dust de Snowpoint, as Moon Stones caindo no Mt. Moon... {w, f} ou
  /// null (aí vale o clima normal do tipo de lugar). Nas arenas (ginásio, Liga) e na cidade não vale. Igual ao site.
  static Map? climateOf(FactoryData? data, Json run, [String scene = '']) {
    final climate = data == null ? null : featuresOf(data, run)['climate'] as Map?;
    if (climate == null || scene.startsWith('gym-') || scene.startsWith('champion-') || scene == 'league') return null;
    if (run['dungeon'] is Map) return climate[run['dungeon']['place']] as Map?;
    return routePos(run) < routeLength ? climate['route'] as Map? : null;
  }

  static List<(String, double)>? _climateTable(Object? list) =>
      list is List ? [for (final e in list) ('${(e as List)[0]}', (e[1] as num).toDouble())] : null;

  /// Os lugares a céu aberto: só neles o clima do lugar (chuva, sol forte, areia, neve) acontece sozinho. Igual ao site.
  /// O clima é sorteado uma vez, no primeiro andar da rota (ou ao entrar num lugar), e fica o mesmo até o fim dela: não
  /// muda de andar para andar. A chave do sorteio: o andar em que a rota começou; num lugar, o andar em que você entrou.
  static int climateKey(Json run) => run['dungeon'] is Map ? _int(run['dungeon']['start'] ?? run['floor']) + 7919 : legOf(run);

  /// O clima da rota atrai Pokémon diferentes: os tipos que aparecem mais (e passam a aparecer ali) com cada clima. Igual ao site.
  /// Quanto o clima puxa os selvagens dos tipos dele (por cima do peso dos tipos do lugar).
  static const weatherWeight = 3;
  static const weatherTypes = {'rain': ['water', 'electric', 'bug'], 'sun': ['fire', 'grass', 'ground'], 'sand': ['rock', 'ground', 'steel'], 'snow': ['ice']};

  /// Os efeitos de lugar que vêm do céu: como o clima, só a céu aberto.
  static const skyFields = ['storm', 'aurora', 'wind', 'fog'];

  /// Os efeitos de lugar que atraem Pokémon: na neblina aparecem mais Fantasma.
  static const fieldTypes = {
    'fog': ['ghost']
  };
  static const openScenes = ['grass', 'forest', 'water', 'beach', 'swamp', 'mountain', 'desert', 'volcano', 'snow', 'city', 'sky', 'ruins', 'flowers', 'dunes', 'bamboo', 'lake', 'lakeside', 'acuity', 'wildarea', 'skypillar', 'spearpillar', 'bridge', 'park'];

  // season: não muda mais o clima (a neve do inverno caía em qualquer lugar aberto, mesmo onde não neva).
  static String weatherOf(Json run, String scene, [String? season, FactoryData? data]) {
    // Em lugar fechado não chove, não neva nem faz sol forte: lá dentro o clima só muda por golpe ou habilidade de Pokémon.
    scene = _sceneBase(scene);
    if (!openScenes.contains(scene)) return '';
    final table = _climateTable(climateOf(data, run, scene)?['w']) ??
        sceneWeather[scene];
    if (table == null) return '';
    final mixed = (_int(run['seed'] ?? 0) ^ ((climateKey(run) * 40503) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    double at(int k) => ((mixed * k) & 0xFFFFFFFF) / 4294967296;
    var roll = at(2246822519);
    var first = '';
    for (final (weather, chance) in table) {
      if (roll < chance) {
        first = weather;
        break;
      }
      roll -= chance;
    }
    // O tempo vira no meio da rota: outro clima de lá (ou o céu abre).
    if (!weatherShifts(run)) return first;
    final others = <String>[];
    for (final w in [for (final (weather, _) in table) weather, '']) {
      if (w != first && !others.contains(w)) others.add(w);
    }
    return others.isEmpty ? first : others[(at(668265263) * others.length).floor()];
  }

  /// O tempo vira da metade da rota em diante ([weatherShift] das rotas; não nos lugares nem na cidade). Igual ao site.
  static const weatherShift = 0.35, weatherShiftAt = 5;
  static bool weatherShifts(Json run) {
    if (run['dungeon'] != null || routePos(run) < weatherShiftAt || routePos(run) >= routeLength) return false;
    final mixed = (_int(run['seed'] ?? 0) ^ ((climateKey(run) * 40503) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return ((mixed * 3266489917) & 0xFFFFFFFF) / 4294967296 < weatherShift;
  }

  /// O efeito de cada lugar (chances): terrenos de verdade, os efeitos do lugar que ferem ou curam por turno e, no céu,
  /// ventos fortes (Delta Stream). Os ginásios têm o terreno do tipo. Igual ao site.
  static const sceneField = <String, List<(String, double)>>{
    'cave': [('diamonds', 0.3)], 'mountain': [('rockfall', 0.25)], 'volcano': [('ashes', 0.4)], 'swamp': [('miasma', 0.35)], 'sewer': [('miasma', 0.25)],
    'icecave': [('chill', 0.35), ('aurora', 0.1)], 'snow': [('chill', 0.2), ('aurora', 0.2)], 'tower': [('haunt', 0.35), ('psychic', 0.15)], 'underwater': [('current', 0.4)], 'water': [('current', 0.15)],
    'grass': [('grassy', 0.2)], 'forest': [('grassy', 0.3), ('fog', 0.1)], 'city': [('electric', 0.25)], 'beach': [('fog', 0.1)], 'sky': [('wind', 0.3), ('storm', 0.15)],
    'desert': [('quicksand', 0.2)], 'ruins': [('psychic', 0.2), ('haunt', 0.15)], 'flowers': [('spores', 0.3), ('misty', 0.15)], 'plant': [('storm', 0.35), ('electric', 0.25)],
    'crystal': [('diamonds', 0.4)], 'lavacave': [('ashes', 0.4)], 'poisoncave': [('miasma', 0.4)], 'seacave': [('current', 0.3)], 'waterfall': [('current', 0.3)], 'dunes': [('quicksand', 0.35), ('haunt', 0.1)], 'bamboo': [('spores', 0.2), ('grassy', 0.2)], 'temple': [('psychic', 0.3)],
    'seafoam': [('chill', 0.4), ('current', 0.3)], 'silph': [('electric', 0.3), ('psychic', 0.2)], 'radio': [('electric', 0.5)],
    'library': [('psychic', 0.2)], 'mansion': [('ashes', 0.3), ('haunt', 0.2)], 'lab': [('electric', 0.3)], 'observatory': [('psychic', 0.25)], 'coldstorage': [('chill', 0.5)],
    'dragonsden': [('current', 0.35)], 'spearpillar': [('psychic', 0.35)], 'origin': [('current', 0.3)], 'burnedtower': [('ashes', 0.4), ('haunt', 0.15)], 'lighthouse': [('electric', 0.3)],
    'skypillar': [('wind', 0.5)], 'whirl': [('current', 0.5)], 'acuity': [('chill', 0.2), ('aurora', 0.3)], 'hotel': [('haunt', 0.4)], 'wildarea': [('grassy', 0.2)],
    'gym-grass': [('grassy', 0.6)], 'gym-electric': [('electric', 0.6)], 'gym-psychic': [('psychic', 0.6)], 'gym-fairy': [('misty', 0.6)], 'gym-ghost': [('haunt', 0.6)],
    'gym-rock': [('rockfall', 0.4)], 'gym-fire': [('ashes', 0.4)], 'gym-poison': [('miasma', 0.4)], 'gym-ice': [('chill', 0.4)], 'gym-water': [('current', 0.4)],
  };

  /// O efeito com que a batalha do andar começa ('' sem efeito): pelo lugar, sempre o mesmo para a mesma corrida e andar.
  static String fieldOf(Json run, String scene, [FactoryData? data]) {
    scene = _sceneBase(scene);
    // Os efeitos do céu (tempestade, aurora, ventos fortes) também só acontecem a céu aberto.
    final all = _climateTable(climateOf(data, run, scene)?['f']) ?? sceneField[scene];
    final table = all != null && !openScenes.contains(scene) ? [for (final e in all) if (!skyFields.contains(e.$1)) e] : all;
    if (table == null) return '';
    final mixed = (_int(run['seed'] ?? 0) ^ ((climateKey(run) * 69069) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    var roll = ((mixed * 2654435761) & 0xFFFFFFFF) / 4294967296;
    for (final (effect, chance) in table) {
      if (roll < chance) return effect;
      roll -= chance;
    }
    return '';
  }

  /// Chance de o Mapa estar na loja (até ser comprado).
  static const townMapChance = 0.75;

  /// Sem o Mapa, na bifurcação você não vê os caminhos: segue por um deles às cegas (sempre o mesmo para a mesma corrida e
  /// andar). Igual ao site (blindPick).
  static int blindPick(Json run) {
    final n = ((run['route'] as Map?)?['options'] as List?)?.length ?? 1;
    final mixed = (_int(run['seed'] ?? 0) ^ ((_int(run['floor']) * 2654435761) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    final first = ((mixed * 1597334677) & 0xFFFFFFFF) % n;
    // Sem Surf, não mergulha: o próximo caminho.
    final options = (run['route'] as Map?)?['options'] as List?;
    for (var k = 0; k < n; k++) {
      if (!nodeBlocked(run, options?[(first + k) % n] as Map?)) return (first + k) % n;
    }
    return first;
  }

  /// Quem abre a batalha: passa o Pokémon da posição para a frente do time (para treinar os mais fracos). Igual ao site.
  /// Troca dois do time de lugar (arrastando um em cima do outro na tela do time). Igual ao site.
  static Json swapTeam(Json run, int a, int b) {
    final team = teamOf(run);
    if (a == b || a < 0 || b < 0 || a >= team.length || b >= team.length) return run;
    final x = team[a];
    team[a] = team[b];
    team[b] = x;
    return {...run, 'team': team};
  }

  static Json setLead(Json run, int index) {
    final team = teamOf(run);
    if (index <= 0 || index >= team.length) return run;
    final mon = team.removeAt(index);
    return {...run, 'team': [mon, ...team]};
  }

  static Json skipTrade(Json run) {
    if (run['pending'] == null) return run;
    final out = _copy(run);
    (out['pending'] as Map)['trade'] = null;
    return out;
  }

  /// Perdeu com uma Escape Rope na Bolsa: gasta ela e o time foge com pouco HP (escapeHp), no mesmo andar, com o mapa
  /// de novo. hp e bag: como a batalha terminou (factoryAfter). null sem a corda. Igual ao site.
  static Json? escapeRope(Json run, FactoryData data, {List<double>? hp, Map<String, int>? bag}) {
    final ropes = (((run['bag'] as Map?)?['escape-rope'] as num?) ?? 0).toInt();
    if (ropes <= 0) return null;
    final out = _copy(run);
    out['bag'] = {...Map<String, dynamic>.from(run['bag'] as Map), ...?bag, 'escape-rope': ropes - 1};
    final team = teamOf(run);
    out['team'] = [for (var i = 0; i < team.length; i++) {...team[i], 'hp': math.max(hp != null && i < hp.length ? hp[i] : 0.0, escapeHp)}];
    out['encounter'] = null;
    out['pending'] = null;
    out['ropes'] = ((run['ropes'] as num?) ?? 0).toInt() + 1;
    // Dentro de um lugar (esgoto, base vilã...), a corda leva de volta para onde você entrou (a rota ou a cidade).
    if (run['dungeon'] != null) _leavePlace(run, out);
    out['route'] = routeOptions(out, data, _dice(out));
    return out;
  }

  /// Conquistas da Battle Factory: cada uma dá moedas uma vez só (fica na conta). Igual ao site.
  static final achievements = <String, ({String label, int coins, bool Function(Json run) done})>{
    'badge': (label: 'Primeira insígnia', coins: 50, done: (r) => _n(r, 'badges') >= 1),
    'badges8': (label: '8 insígnias numa corrida', coins: 300, done: (r) => _n(r, 'badges') >= 8),
    'solo': (label: 'Vencer um ginásio só com o inicial', coins: 250, done: (r) => r['soloGym'] == true),
    'champion': (label: 'Vencer um Campeão (Hall da Fama)', coins: 600, done: (r) => _n(r, 'champions') >= 1),
    'champion2': (label: 'Vencer o Campeão de duas regiões', coins: 1500, done: (r) => _n(r, 'champions') >= 2),
    'floor25': (label: 'Chegar ao andar 25', coins: 100, done: (r) => _n(r, 'floor') > 25),
    'floor50': (label: 'Chegar ao andar 50', coins: 300, done: (r) => _n(r, 'floor') > 50),
    'floor100': (label: 'Chegar ao andar 100', coins: 1000, done: (r) => _n(r, 'floor') > 100),
    'full': (label: 'Time completo (6 Pokémon)', coins: 80, done: (r) => teamOf(r).length >= maxTeam),
    'shiny': (label: 'Um shiny no time', coins: 200, done: (r) => teamOf(r).any((m) => m['shiny'] == true)),
    'level50': (label: 'Um Pokémon no nível 50', coins: 150, done: (r) => teamOf(r).any((m) => _int(m['level']) >= 50)),
    'level100': (label: 'Um Pokémon no nível 100', coins: 400, done: (r) => teamOf(r).any((m) => _int(m['level']) >= 100)),
    'trade': (label: 'Fazer uma troca', coins: 40, done: (r) => _n(r, 'trades') >= 1),
    'rope': (label: 'Escapar com a Escape Rope', coins: 40, done: (r) => _n(r, 'ropes') >= 1),
    'dungeon': (label: 'Vencer o chefe de um lugar (esgoto, casa assombrada...)', coins: 120, done: (r) => _n(r, 'dungeons') >= 1),
    'dungeon5': (label: 'Vencer 5 lugares numa corrida', coins: 400, done: (r) => _n(r, 'dungeons') >= 5),
    'rival3': (label: 'Vencer o rival de surpresa 3 vezes', coins: 150, done: (r) => _n(r, 'rivalRaces') >= 3),
    'dex30': (label: '30 na Pokédex da corrida', coins: 300, done: (r) => dexOf(r).length >= 30),
    'friend': (label: 'Evoluir um Pokémon pela amizade', coins: 150, done: (r) => _n(r, 'friendEvos') >= 1),
    'mythic': (label: 'Capturar um Pokémon mítico', coins: 500, done: (r) => _n(r, 'mythics') >= 1),
    'meteor': (label: 'Ver uma chuva de meteoros', coins: 100, done: (r) => _n(r, 'meteors') >= 1),
    'nuzlocke': (label: 'Ganhar uma insígnia no Nuzlocke', coins: 300, done: (r) => r['nuzlocke'] == true && _n(r, 'badges') >= 1),
    'shedinja': (label: 'Ganhar um Shedinja (o Nincada virando Ninjask com vaga no time)', coins: 200, done: (r) => teamOf(r).any((m) => _int(m['id']) == 292)),
    // Estas contam todas as corridas (os capturados da conta).
    'hitmons': (label: 'Ter os três: Hitmonlee, Hitmonchan e Hitmontop', coins: 400, done: (r) => const [106, 107, 237].every(_metaCaught(r).contains)),
    'regional5': (label: 'Capturar 5 formas regionais', coins: 300, done: (r) => _metaCaught(r).where(isRegionalForm).length >= 5),
  };

  /// Uma forma regional (Alola, Galar, Hisui, Paldea) pelo id.
  static bool isRegionalForm(int id) => id >= 10091 && id <= 10254;
  static Set<int> _metaCaught(Json r) => {for (final x in (r['_caught'] as List?) ?? const []) _int(x), ...dexOf(r), for (final m in teamOf(r)) _int(m['id'])};
  static int _n(Json r, String k) => ((r[k] as num?) ?? 0).toInt();

  /// As conquistas novas da corrida (com as moedas delas) e o Hall da Fama (o time que venceu o Campeão). Igual ao site.
  static (Json, List<String>) progress(Json factory, Json? run) {
    if (run == null) return (factory, const []);
    final have = [for (final x in (factory['achievements'] as List?) ?? const []) '$x'];
    // As conquistas de todas as corridas veem os capturados da conta.
    final ctx = {...run, '_caught': factory['caught'] ?? const []};
    final earned = [for (final e in achievements.entries) if (!have.contains(e.key) && e.value.done(ctx)) e.key];
    var out = factory;
    if (earned.isNotEmpty) {
      out = {...out, 'achievements': [...have, ...earned], 'coins': _int(out['coins']) + earned.fold<int>(0, (s, id) => s + achievements[id]!.coins)};
    }
    if (pendingOf(run)?['champion'] == true) {
      final key = '${run['seed']}-${run['floor']}';
      final hall = [for (final h in (out['hall'] as List?) ?? const []) Map<String, dynamic>.from(h as Map)];
      if (!hall.any((h) => h['key'] == key)) {
        final entry = {
          'key': key, 'floor': _int(run['floor']) - 1, 'champions': _n(run, 'champions') == 0 ? 1 : _n(run, 'champions'),
          'team': [for (final m in teamOf(run)) {'id': m['id'], 'level': m['level'], if (m['shiny'] == true) 'shiny': true}],
        };
        out = {...out, 'hall': [entry, ...hall].take(20).toList()};
      }
    }
    return (out, earned);
  }

  /// Fica com a relíquia: a regra dela vale até o fim da corrida.
  static Json _takeRelic(Json run, String id) {
    final relic = relics[id]!;
    final out = _copy(run);
    out['relics'] = [...((out['relics'] as List?) ?? const []), id];
    (out['pending'] as Map)['cards'] = null;
    if (relic.team != null) {
      final boost = (out['teamBoost'] as Map?) ?? const {};
      out['teamBoost'] = {for (final s in stats) s: _round3(((boost[s] as num?) ?? 0) + (relic.team![s] ?? 0))};
    }
    for (final (k, v) in relic.mults) {
      (out['mult'] as Map)[k] = math.max(0.4, _round3(_mult(out, k) + v));
    }
    if (relic.winHeal > 0) out['winHeal'] = math.min(maxWinHeal, ((out['winHeal'] as num?) ?? 0).toInt() + relic.winHeal);
    if (relic.catchBonus > 0) out['catchBonus'] = math.min(maxCatch, ((out['catchBonus'] as num?) ?? 0).toInt() + relic.catchBonus);
    return out;
  }

  static Json takeCard(Json run, String id, FactoryData data) {
    if (relics.containsKey(id) && ((pendingOf(run)?['cards'] as List?)?.contains(id) ?? false)) return _takeRelic(run, id);
    final card = cards[id];
    if (card == null || !((pendingOf(run)?['cards'] as List?)?.contains(id) ?? false)) return run;
    final out = _copy(run);
    out['cards'] = [...(out['cards'] as List), id];
    (out['pending'] as Map)['cards'] = null;
    if (card.team != null) {
      final boost = (out['teamBoost'] as Map?) ?? const {};
      final power = cardPower((run['floor'] as num?)?.toInt());
      out['teamBoost'] = {for (final s in stats) s: _round3(((boost[s] as num?) ?? 0) + (card.team![s] ?? 0) * power)};
    }
    if (card.mult != null) (out['mult'] as Map)[card.mult!] = math.max(0.4, _round3(_mult(out, card.mult!) + card.by));
    if (card.balls > 0) {
      final bag = Map<String, dynamic>.from(out['bag'] as Map);
      bag['poke-ball'] = ((bag['poke-ball'] as num?) ?? 0).toInt() + card.balls;
      out['bag'] = bag;
    }
    if (card.heal) {
      // Na Liga não tem cura: a carta só dá a Max Potion (para a Bolsa).
      if (!_inLeague(data, run)) out['team'] = [for (final m in teamOf(out)) {...m, 'hp': 1}];
      final bag = Map<String, dynamic>.from(out['bag'] as Map);
      bag['max-potion'] = ((bag['max-potion'] as num?) ?? 0).toInt() + 1;
      out['bag'] = bag;
    }
    if (card.levels > 0) {
      final rand = _dice(out);
      final before = teamOf(out);
      final cap = levelCapOf(data, out);
      int to(Json m) => cap == null ? _int(m['level']) + card.levels : math.max(_int(m['level']), math.min(cap, _int(m['level']) + card.levels));
      out['team'] = withShedinja(out, before, [for (final m in before) levelTo(m, to(m), data, rand, regionOf(data, out)).$1], rand);
    }
    return out;
  }

  /// Preço do item no andar (com o desconto das cartas). O Rare Candy também sobe com o nível do time.
  static int shopPrice(Json run, String id) {
    // O Rare Candy sobe com o nível do time (e não com o tamanho dos times dos treinadores).
    final candy = id == 'rare-candy';
    final top = candy ? teamOf(run).fold(startLevel, (int a, m) => math.max(a, _int(m['level']))) : startLevel;
    final base = id.startsWith('tm:') ? tmPrice : id.startsWith('evo:') ? evoPrice : mints.containsKey(id) ? mintPrice : shop[id] ?? 0;
    final scale = candy ? 1 + (_int(run['floor']) - 1) / 20 : priceScale(_int(run['floor']));
    return math.max(1, (base * scale * (top / startLevel) * _mult(run, 'shop')).round());
  }

  /// Evoluções que o Pokémon faz com o item (pedra).
  /// Já na forma em que ele vira (a da região, a feminina). Igual ao site.
  static List<int> canEvolveWith(FactoryData data, Map mon, String item, [String? region]) =>
      [for (final e in evolutionsOf(data, mon, region)) if (e.length > 2 && e[2] == item) evolvedForm(data, mon, e[0] as int, region)];

  /// Dynamax Band e Tera Orb são uma vez só.
  static bool shopOwned(Json run, String id) => (id == 'dynamax-band' && run['dmax'] == true) || (id == 'tera-orb' && run['tera'] == true) || (id == 'exp-share' && run['expShare'] == true) || (id == 'town-map' && run['townMap'] == true);

  /// Compra um item da loja (index: o Pokémon que recebe; itens da Bolsa e Poké Ball não precisam). null se não dá.
  static Json? buyItem(Json run, String id, int index, FactoryData data) {
    if (!shop.containsKey(id) && !mints.containsKey(id) && !id.startsWith('tm:') && !id.startsWith('evo:')) return null;
    final price = shopPrice(run, id);
    if (!((pendingOf(run)?['shop'] as List?)?.contains(id) ?? false) || (run['money'] as num) < price || shopOwned(run, id)) return null;
    final out = _copy(run);
    out['money'] = _int(out['money']) - price;
    if (id == 'dynamax-band') return out..['dmax'] = true;
    if (id == 'tera-orb') return out..['tera'] = true;
    if (id == 'exp-share') return out..['expShare'] = true;
    if (id == 'town-map') return out..['townMap'] = true;
    if (id == 'repel') return out..['repels'] = _int(out['repels'] ?? 0) + 1;
    if (tokens.contains(id)) {
      final t = Map<String, dynamic>.from((out['tokens'] as Map?) ?? const {});
      t[id] = ((t[id] as num?) ?? 0).toInt() + 1;
      return out..['tokens'] = t;
    }
    if (id.startsWith('tm:')) {
      final tms = Map<String, dynamic>.from((out['tms'] as Map?) ?? const {});
      final move = id.substring(3);
      tms[move] = ((tms[move] as num?) ?? 0).toInt() + 1;
      return out..['tms'] = tms;
    }
    if (bagItems.contains(id)) {
      final bag = Map<String, dynamic>.from(out['bag'] as Map);
      bag[id] = ((bag[id] as num?) ?? 0).toInt() + 1;
      return out..['bag'] = bag;
    }
    var team = teamOf(out);
    if (index < 0 || index >= team.length) return null;
    final mon = team[index];
    if (id.startsWith('evo:')) {
      // Pedra de evolução: evolui na hora (se ele evolui com ela).
      final to = canEvolveWith(data, mon, id.substring(4), regionOf(data, run));
      if (to.isEmpty) return null;
      team[index] = {...mon, 'id': to.first};
    } else if (id == 'rare-candy') {
      // Nuzlocke com limite de nível: o Rare Candy não passa do limite.
      final cap = levelCapOf(data, run);
      if (cap != null && _int(mon['level']) >= cap) return null;
      final rand = _dice(out);
      team[index] = levelTo(mon, _int(mon['level']) + 1, data, rand, regionOf(data, out)).$1;
      team = withShedinja(out, [...team]..[index] = mon, team, rand);
    } else if (vitamins.containsKey(id)) {
      team[index] = {...mon, 'evs': _add(mon['evs'] as Map?, {vitamins[id]!: vitaminEvs})};
    } else if (id == 'bottle-cap') {
      team[index] = {...mon, 'ivs': _add(mon['ivs'] as Map?, {for (final s in stats) s: bottleCapIvs})};
    } else if (mints.containsKey(id)) {
      if (mon['nature'] == mints[id]) return null;
      team[index] = {...mon, 'nature': mints[id]};
    } else if (id == abilityCapsule) {
      // Com a oculta, a Capsule não serve (como nos jogos).
      if (mon['ha'] == true) return null;
      team[index] = {...mon}..remove('ab');
      if (mon['ab'] == null || mon['ab'] == 0) team[index]['ab'] = 1;
    } else if (id == abilityPatch) {
      team[index] = {...mon}..remove('ha');
      if (mon['ha'] != true) team[index]['ha'] = true;
    } else if (heldBoost.containsKey(id)) {
      // Sem item: vira o segurado; já com um: entra nos extras (sem limite de itens).
      team[index] = mon['item'] != null ? {...mon, 'extras': [...((mon['extras'] as List?) ?? const []), id]} : {...mon, 'item': id};
    } else {
      return null;
    }
    out['team'] = team;
    return out;
  }

  /// Troca o item principal pelo extra da posição (o principal volta para os extras).
  /// Tira o item (extra: a posição de um extra; sem ela, o principal) e guarda: dá para equipar em outro. Igual ao site.
  static Json unequipItem(Json run, int index, [int? extra]) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length) return run;
    final mon = team[index];
    final extras = [for (final x in (mon['extras'] as List?) ?? const []) '$x'];
    final id = extra == null ? mon['item'] as String? : (extra >= 0 && extra < extras.length ? extras[extra] : null);
    if (id == null) return run;
    if (extra == null) {
      team[index] = {...mon, 'item': null};
    } else {
      extras.removeAt(extra);
      team[index] = {...mon, 'extras': extras};
    }
    return {...run, 'team': team, 'stash': [...(run['stash'] as List? ?? const []), id]};
  }

  static Json setMainItem(Json run, int index, int extra) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length) return run;
    final mon = team[index];
    final extras = [for (final x in (mon['extras'] as List?) ?? const []) '$x'];
    if (extra < 0 || extra >= extras.length) return run;
    final id = extras[extra];
    if (mon['item'] != null) {
      extras[extra] = '${mon['item']}';
    } else {
      extras.removeAt(extra);
    }
    team[index] = {...mon, 'item': id, 'extras': extras};
    return {...run, 'team': team};
  }

  /// Usa um item da Bolsa fora da batalha (poção em quem está ferido, Revive em quem desmaiou). null se não dá.
  static Json? applyBagItem(Json run, String id, int index) {
    final team = teamOf(run);
    final bag = bagOf(run);
    if (index < 0 || index >= team.length || !((bag[id] ?? 0) > 0)) return null;
    final hp = hpOf(team[index]);
    double next;
    if (id == 'revive') {
      if (hp > 0) return null;
      next = 0.5;
    } else if (healShare.containsKey(id)) {
      if (!(hp > 0) || hp >= 1) return null;
      next = math.min(1, _round3(hp + healShare[id]!));
    } else {
      return null;
    }
    team[index] = {...team[index], 'hp': next};
    return {...run, 'team': team, 'bag': {...Map<String, dynamic>.from(run['bag'] as Map), id: bag[id]! - 1}};
  }

  /// Ensina um golpe (TM, Move Tutor ou Move Reminder): gasta o TM ou a ficha e troca o golpe da posição slot (ou acrescenta). Igual ao site.
  static Json? teachMove(Json run, int index, String move, List<String> current, int slot, String source) {
    final team = teamOf(run);
    if (index < 0 || index >= team.length || move.isEmpty || current.contains(move)) return null;
    final out = {...run};
    if (source == 'tm') {
      final tms = Map<String, dynamic>.from((run['tms'] as Map?) ?? const {});
      if (!(((tms[move] as num?) ?? 0) > 0)) return null;
      tms[move] = _int(tms[move]) - 1;
      out['tms'] = tms;
    } else if (tokens.contains(source)) {
      final t = Map<String, dynamic>.from((run['tokens'] as Map?) ?? const {});
      if (!(((t[source] as num?) ?? 0) > 0)) return null;
      t[source] = _int(t[source]) - 1;
      out['tokens'] = t;
    } else {
      return null;
    }
    final moves = [...current];
    if (moves.length < 4) {
      moves.add(move);
    } else if (slot >= 0 && slot < moves.length) {
      moves[slot] = move;
    } else {
      return null;
    }
    team[index] = {...team[index], 'moves': moves};
    return out..['team'] = team;
  }

  /// Dá um item guardado (Mega Pedra, Cristal Z) para um Pokémon: vira o principal (o antigo vai para os extras).
  static Json equipFromStash(Json run, int stashIndex, int index) {
    final stash = [for (final x in (run['stash'] as List?) ?? const []) '$x'];
    final team = teamOf(run);
    if (stashIndex < 0 || stashIndex >= stash.length || index < 0 || index >= team.length) return run;
    final id = stash.removeAt(stashIndex);
    final mon = team[index];
    final extras = [for (final x in (mon['extras'] as List?) ?? const []) '$x', if (mon['item'] != null) '${mon['item']}'];
    team[index] = {...mon, 'item': id, 'extras': extras};
    return {...run, 'team': team, 'stash': stash};
  }

  /// As mecânicas que ele pode usar: Mega (com a Mega Pedra dele), Z (com Cristal Z), Dynamax (Band) e Tera (Orb).
  static List<String> gimmicksOf(FactoryData data, Json run, Map mon) {
    final out = <String>[];
    final item = mon['item'];
    final species = data.forms[_int(mon['id'])] ?? _int(mon['id']);
    if (item != null && (data.megas[species] ?? const []).any((m) => m[0] == item)) out.add('mega');
    if (item != null && data.zcrystals.values.contains(item)) out.add('z');
    if (run['dmax'] == true) out.add('dmax');
    if (run['tera'] == true) out.add('tera');
    return out;
  }

  /// A mecânica dele na batalha: a escolhida (se ainda pode) ou a primeira que tiver.
  static String gimmickOf(FactoryData data, Json run, Map mon) {
    final options = gimmicksOf(data, run, mon);
    final chosen = mon['gimmick'];
    if (options.contains(chosen)) return '$chosen';
    if (chosen == 'none') return '';
    return options.isEmpty ? '' : options.first;
  }

  static Json setGimmick(Json run, int index, String gimmick) {
    final team = teamOf(run);
    team[index] = {...team[index], 'gimmick': gimmick};
    return {...run, 'team': team};
  }

  /// O time inteiro desmaiado (não dá para seguir).
  static bool teamDown(Json run) => teamOf(run).every((m) => !(hpOf(m) > 0));

  /// Sai da loja (ou não tinha): os caminhos do próximo andar no mapa.
  static Json nextFloor(Json run, FactoryData data) {
    final out = _copy(run)
      ..['pending'] = null
      ..['encounter'] = null
      ..['saga'] = null
      ..['visiting'] = null;
    final rand = _dice(out);
    // Chegou na cidade: o estoque do Poké Mart dela e o lugar com batalha perto dela.
    if (townHub(data, out) && out['town']?['leg'] != legOf(out)) {
      out['town'] = {'leg': legOf(out), 'shop': _pickShop(rand, data, _int(out['floor']), 8, run['townMap'] == true)};
      final trade = _townTradeOffer(out, data, rand);
      if (trade != null) (out['town'] as Map)['trade'] = trade;
      // O que a cidade te dá ao chegar (como nos jogos): a vara do Fishing Guru, a Bicycle, o S.S. Ticket.
      final got = [for (final k in (featuresOf(data, out)['arrive'] as List?) ?? const []) _addKey(out, k)].whereType<String>().toList();
      if (got.isNotEmpty) (out['town'] as Map)['got'] = got;
    }
    out['route'] = _repelled(out, routeOptions(out, data, rand));
    // Começo de uma rota nova: a missão dela.
    if (routePos(out) == 0 && !atCity(data, out) && run['mission']?['leg'] != _int(out['leg'] ?? 1)) out['mission'] = newMission(out, data, rand);
    return out;
  }

  /// Perdeu: a corrida acaba; a pontuação vira moedas e o recorde fica salvo.
  /// A corrida da semana (o torneio entre amigos): a mesma semente, o mesmo inicial e uma regra para todo mundo na semana
  /// ({week}: a segunda-feira, "AAAA-MM-DD"); o ranking é o andar alcançado. Igual ao site.
  static const weeklyRules = ['normal', 'nuzlocke', 'noItems'];
  static ({String week, int seed, int starter, String rule}) weeklyOf(FactoryData data, String week) {
    var h = 2166136261;
    for (final ch in week.codeUnits) {
      h = ((h ^ ch) * 16777619) & 0xFFFFFFFF;
    }
    return (week: week, seed: h, starter: data.starters[h % data.starters.length], rule: weeklyRules[(h >> 8) % weeklyRules.length]);
  }

  static Json? startWeekly(Json factory, FactoryData data, String week) {
    final w = weeklyOf(data, week);
    return startRun(factory, data, w.starter, w.seed, weekly: week, rule: w.rule, nuzlocke: w.rule == 'nuzlocke');
  }

  /// A loja de cosméticos (com as moedas da Factory): a Poké Ball que você joga nas batalhas e a moldura da caixa de texto.
  /// Igual ao site.
  static const cosmeticBalls = {
    'premier-ball': 300, 'luxury-ball': 600, 'heal-ball': 300, 'friend-ball': 400, 'love-ball': 500, 'moon-ball': 500,
    'fast-ball': 400, 'dusk-ball': 400, 'dream-ball': 1000, 'beast-ball': 1200, 'cherish-ball': 1500,
  };
  static const cosmeticFrames = {'gold': 500, 'crystal': 600, 'night': 400, 'sakura': 600};
  static bool hasCosmetic(Json factory, String kind, String id) => ((factory['cosmetics']?[kind] as List?) ?? const []).contains(id);

  /// Compra (com moedas) e já usa; null sem moedas ou se não existe.
  static Json? buyCosmetic(Json factory, String kind, String id) {
    final price = (kind == 'ball' ? cosmeticBalls : cosmeticFrames)[id];
    if (price == null || hasCosmetic(factory, kind, id) || _int(factory['coins']) < price) return null;
    final cosmetics = {...Map<String, dynamic>.from((factory['cosmetics'] as Map?) ?? const {}), kind: [...((factory['cosmetics']?[kind] as List?) ?? const []), id]};
    return {...factory, 'coins': _int(factory['coins']) - price, 'cosmetics': cosmetics, kind == 'ball' ? 'ball' : 'frame': id};
  }

  /// Usa um que já tem (null volta para o padrão).
  static Json equipCosmetic(Json factory, String kind, String? id) {
    if (id != null && !hasCosmetic(factory, kind, id)) return factory;
    return {...factory, kind == 'ball' ? 'ball' : 'frame': id};
  }

  static Json endRun(Json factory, Json run) {
    // A melhoria de moedas soma uma porcentagem ao que a corrida rendeu.
    // Moedas a mais: a melhoria Moedas e todas as de efeito 'coins' (Tesouro e os nós pequenos).
    var bonus = upgradeValue(factory, 'coins');
    for (final e in upgradeFx.entries) {
      if (e.value.$1 == 'coins') bonus += upgradeValue(factory, e.key);
    }
    final coins = (runCoins(run) * (1 + bonus / 100)).round();
    return {
      ...factory,
      'coins': _int(factory['coins']) + coins,
      if (run['pieces'] is Map) 'pieces': _addPieces(piecesOf(factory), piecesOf(run)),
      'best': math.max(_int(factory['best']), _int(run['floor']) - 1),
      'run': null,
      'last': {
        'floor': _int(run['floor']) - 1, 'coins': coins, if (run['pieces'] is Map) 'pieces': piecesOf(run),
        if (_int(run['games'] ?? 0) > 0) 'games': _int(run['games']),
        if (run['weekly'] != null) 'weekly': run['weekly'], 'summary': runSummary(run),
      },
      'gallery': addToGallery(factory['gallery'] as List?, run),
      'history': addToHistory(factory['history'] as List?, run, coins),
      if (factory['hunt'] is Map) 'hunt': huntAfter(factory, run),
      // O PC da conta: só o time da corrida (o PC do Centro Pokémon é da corrida e acaba com ela).
      'box': addToBox(factory['box'] as List?, teamOf(run)),
      // O recorde de jogos zerados numa corrida.
      if (_int(run['games'] ?? 0) > _int(factory['bestGames'] ?? 0)) 'bestGames': _int(run['games']),
    };
  }

  /// Quantos Pokémon cabem no PC (os mais antigos saem).
  static const boxSize = 300;

  /// O Pokémon como fica guardado no PC: espécie, nível, Nature, IVs, EVs (o gênero sai deles), golpes, item e shiny. Igual ao site.
  static Json boxEntry(Map mon, [String? date]) => {
        'id': _int(mon['id']), 'level': _int(mon['level'] ?? 1), 'nature': '${mon['nature'] ?? 'Hardy'}',
        'ivs': {for (final s in stats) s: _int((mon['ivs'] as Map?)?[s] ?? 0)},
        'evs': {for (final s in stats) s: _int((mon['evs'] as Map?)?[s] ?? 0)},
        'moves': [for (final m in (mon['moves'] as List?) ?? const []) '$m'],
        if (mon['item'] != null && '${mon['item']}'.isNotEmpty) 'item': '${mon['item']}',
        if (mon['shiny'] == true) 'shiny': true,
        'date': date ?? DateTime.now().toIso8601String().substring(0, 10),
      };

  /// Põe os Pokémon no PC (os novos primeiro). Igual ao site.
  static List<Json> addToBox(List? box, List<Map> mons, [String? date]) =>
      [for (final m in mons) if (_int(m['id']) > 0 && m['egg'] != true) boxEntry(m, date), for (final b in box ?? const []) Map<String, dynamic>.from(b as Map)]
          .take(boxSize)
          .toList();

  /// Solta o Pokémon da posição [index] do PC.
  static Json releaseFromBox(Json factory, int index) {
    final box = [for (final b in (factory['box'] as List?) ?? const []) Map<String, dynamic>.from(b as Map)];
    if (index < 0 || index >= box.length) return factory;
    return {...factory, 'box': box..removeAt(index)};
  }

  /// O Pokémon do PC como membro de um time (o formato de lib/services/team_sets.dart). Sem golpes guardados, [moves]
  /// (os que ele sabe pelo nível). Igual ao site.
  static Json boxToSet(Map entry, List<String> moves) {
    final own = [for (final m in (entry['moves'] as List?) ?? const []) '$m'];
    final list = own.isNotEmpty ? own : moves;
    return {
      'level': _int(entry['level'] ?? 50).clamp(1, 100), 'shiny': entry['shiny'] == true, 'nature': '${entry['nature'] ?? 'Hardy'}',
      'item': '${entry['item'] ?? ''}', 'ability': '',
      'moves': [for (var i = 0; i < 4; i++) i < list.length ? list[i] : ''],
      'evs': {for (final s in stats) s: _int((entry['evs'] as Map?)?[s] ?? 0).clamp(0, 252)},
      'ivs': {for (final s in stats) s: _int((entry['ivs'] as Map?)?[s] ?? 31).clamp(0, 31)},
    };
  }

  /// Quantas corridas o histórico guarda.
  static const historySize = 10;

  /// As últimas corridas (a mais nova primeiro): o dia, o andar, as moedas, os itens da árvore, o modo e o resumo.
  /// Igual ao site.
  static List<Map<String, dynamic>> addToHistory(List? history, Json run, int coins, [String? date]) {
    final old = [for (final h in history ?? const []) Map<String, dynamic>.from(h as Map)];
    final entry = {
      'date': date ?? DateTime.now().toIso8601String().substring(0, 10),
      'floor': _int(run['floor']) - 1, 'coins': coins,
      if (run['pieces'] is Map) 'pieces': piecesOf(run),
      'modes': [if (run['nuzlocke'] == true) 'nuzlocke', for (final m in runModes) if (run[m] != null && run[m] != false) m],
      'summary': runSummary(run),
      if (((run['diary'] as List?) ?? const []).isNotEmpty) 'diary': run['diary'],
    };
    return [entry, ...old].take(historySize).toList();
  }

  /// O resumo da corrida que acabou (igual ao site): capturas, treinadores
  /// vencidos, chefes, insígnias, quem caiu no Nuzlocke, o time e o MVP (quem
  /// mais ganhou XP; sem XP contado, o de nível mais alto) — [id, nível, shiny].
  static Json runSummary(Json run) {
    final team = teamOf(run);
    List<int> card(Map m) => [_int(m['id']), _int(m['level'] ?? 1), m['shiny'] == true ? 1 : 0];
    Map? mvp;
    for (final m in team) {
      if (mvp == null || _int(m['xpRun'] ?? 0) > _int(mvp['xpRun'] ?? 0) ||
          (_int(m['xpRun'] ?? 0) == _int(mvp['xpRun'] ?? 0) && _int(m['level'] ?? 1) > _int(mvp['level'] ?? 1))) {
        mvp = m;
      }
    }
    return {
      'captures': math.max(0, dexOf(run).length - 1),
      'defeated': _int(run['defeated'] ?? 0),
      'bosses': _int(run['bosses'] ?? 0),
      'badges': _int(run['badges'] ?? 0),
      if (run['nuzlocke'] == true) 'fallen': _int(run['fallen'] ?? 0),
      if (_int(run['shinySeen'] ?? 0) > 0 || _int(run['shinyCaught'] ?? 0) > 0) ...{'shinySeen': _int(run['shinySeen'] ?? 0), 'shinyCaught': _int(run['shinyCaught'] ?? 0)},
      'team': [for (final m in team) card(m)],
      if (mvp != null) 'mvp': card(mvp),
    };
  }

  /// A Pokédex do Pokelike: os Pokémon vistos (os adversários de cada batalha)
  /// e os capturados (os do time e da Pokédex da corrida) ficam na conta, para
  /// a Pokédex marcar "visto" e "capturado". Devolve a mesma Factory se não
  /// mudou nada. Igual ao site.
  static Json withSeen(Json factory, [FactoryData? data]) {
    final run = factory['run'] as Map?;
    if (run == null) return factory;
    final seen = <int>{for (final id in (factory['seen'] as List?) ?? const []) _int(id)};
    final caught = <int>{for (final id in (factory['caught'] as List?) ?? const []) _int(id)};
    final before = (seen.length, caught.length);
    // A forma regional marca também a espécie dela (o Meowth de Galar conta como Meowth).
    int? species(int id) => data == null ? null : _int(data.formSpecies[id]?.elementAtOrNull(8) ?? 0) == 0 ? null : _int(data.formSpecies[id]![8]);
    for (final f in ((run['encounter'] as Map?)?['foes'] as List?) ?? const []) {
      final id = _int((f as Map)['id']);
      seen.add(id);
      if (species(id) case final s?) seen.add(s);
    }
    // Capturados na corrida (e quem evoluiu no time).
    caught.addAll(dexOf(Map<String, dynamic>.from(run)));
    for (final m in (run['team'] as List?) ?? const []) {
      caught.add(_int((m as Map)['id']));
    }
    for (final id in [...caught]) {
      if (species(id) case final s?) caught.add(s);
    }
    // As letras do Unown que você já teve (a coleção das Ruínas de Alph: unownLetters). Igual ao site.
    final unown = <String>{for (final l in (factory['unown'] as List?) ?? const []) '$l'};
    final had = unown.length;
    for (final m in [...((run['team'] as List?) ?? const []), ...((run['pc'] as List?) ?? const [])]) {
      if (m is Map && _int(m['id']) == 201) unown.add('${m['variant'] ?? ''}');
    }
    if ((seen.length, caught.length) == before && unown.length == had) return factory;
    return {
      ...factory,
      'seen': seen.toList()..sort(),
      'caught': caught.toList()..sort(),
      if (unown.isNotEmpty) 'unown': [for (final l in unownLetters) if (unown.contains(l)) l],
    };
  }

  /// Quantas corridas a galeria guarda (as melhores).
  static const gallerySize = 5;

  /// A galeria das melhores corridas (igual ao site): o andar, o time ([id,
  /// nível, shiny]) e o dia, as de andar mais alto primeiro.
  static List<Map<String, dynamic>> addToGallery(List? gallery, Json run, [String? date]) {
    final old = [for (final g in gallery ?? const []) Map<String, dynamic>.from(g as Map)];
    final floor = _int(run['floor']) - 1;
    if (floor < 1) return old;
    final entry = {
      'floor': floor,
      'team': [
        for (final m in (run['team'] as List?) ?? const []) [_int((m as Map)['id']), _int(m['level'] ?? 1), m['shiny'] == true ? 1 : 0],
      ],
      'date': date ?? DateTime.now().toIso8601String().substring(0, 10),
      if (run['nuzlocke'] == true) 'nuzlocke': true,
      if (run['weekly'] != null) 'weekly': true,
      if (_int(run['games'] ?? 0) > 0) 'games': _int(run['games']),
    };
    return ([...old, entry]..sort((a, b) => _int(b['floor']) - _int(a['floor']))).take(gallerySize).toList();
  }

  // ------------------------------------------------------------ para a batalha

  /// Nível mínimo para um golpe pelo poder (os evoluídos aprendem coisa forte "no nível 1"). Igual ao site.
  static int movePowerLevel(num power) => math.max(0, ((power - 40) * 0.6).floor());

  /// Golpes que dobram de força a cada turno contam como mais fortes.
  static const _escalating = {'rollout': 80, 'ice-ball': 80};

  /// Golpes que ele sabe no nível (os aprendidos por nível até ali), os melhores 4. Igual ao site.
  /// Os golpes novos subindo de [from] para [to] (os por nível que ficam liberados no caminho, com a regra do poder), na ordem
  /// em que ele aprende. Igual ao site (movesLearnedBetween).
  /// Os golpes que ele aprende ao evoluir (como nos jogos novos): os de nível 1 da forma nova que a de antes não aprendia
  /// por nível (Charizard: Wing Attack; Charmeleon não aprende). Igual ao site (evolutionMoves).
  static List<String> evolutionMoves(List newForm, List oldForm, Map<String, Map<String, dynamic>> moves) {
    final before = {for (final m in oldForm.cast<List>()) if (m[1] == 'level-up') '${m[0]}'};
    final out = <String>[];
    for (final m in newForm.cast<List>()) {
      final name = '${m[0]}';
      if (m[1] == 'level-up' && (m[2] as num) <= 1 && moves.containsKey(name) && !before.contains(name) && !out.contains(name)) out.add(name);
    }
    return out;
  }

  static List<String> movesLearnedBetween(List formMoves, int from, int to, Map<String, Map<String, dynamic>> moves) {
    bool knows(List m, int level) =>
        m[1] == 'level-up' && (m[2] as num) <= level && moves.containsKey(m[0]) && level >= movePowerLevel(_escalating[m[0]] ?? (moves[m[0]]!['power'] as num?) ?? 0);
    final levelUp = [for (final m in formMoves) if (m is List) m];
    final order = [for (var i = 0; i < levelUp.length; i++) i]..sort((a, b) {
        final d = (levelUp[a][2] as num).compareTo(levelUp[b][2] as num);
        return d != 0 ? d : a.compareTo(b);
      });
    final before = {for (final m in levelUp) if (knows(m, from)) m[0] as String};
    final out = <String>[];
    for (final i in order) {
      final slug = levelUp[i][0] as String;
      if (knows(levelUp[i], to) && !before.contains(slug) && !out.contains(slug)) out.add(slug);
    }
    return out;
  }

  /// Aprende [move] subindo de nível: com vaga entra no fim; com 4, no lugar do golpe [slot]. [current]: os golpes de agora.
  static Json learnMove(Json run, int index, String move, List<String> current, [int slot = -1]) {
    final team = teamOf(run);
    if (index >= team.length || current.contains(move)) return run;
    final moves = [...current];
    if (moves.length < 4) {
      moves.add(move);
    } else if (slot >= 0 && slot < moves.length) {
      moves[slot] = move;
    } else {
      return run;
    }
    return {...run, 'team': [for (var i = 0; i < team.length; i++) i == index ? {...team[i], 'moves': moves} : team[i]]};
  }

  static List<String> movesAt(List formMoves, int level, List<String> types, Map<String, Map<String, dynamic>> moves) {
    final levelUp = [for (final m in formMoves) if (m is List && m[1] == 'level-up' && (m[2] as num) <= level) m];
    // Ordenação estável (como a do site).
    final order = [for (var i = 0; i < levelUp.length; i++) i]..sort((a, b) {
        final d = (levelUp[a][2] as num).compareTo(levelUp[b][2] as num);
        return d != 0 ? d : a.compareTo(b);
      });
    final learned = <String>[];
    for (final i in order) {
      final slug = levelUp[i][0] as String;
      if (!learned.contains(slug) && moves.containsKey(slug) && level >= movePowerLevel(_escalating[slug] ?? (moves[slug]!['power'] as num?) ?? 0)) learned.add(slug);
    }
    double power(String s) {
      final m = moves[s]!;
      final p = (m['power'] as num?) ?? 0;
      final category = '${m['damage_class'] ?? m['category']}';
      if (category == 'status' || p <= 0) return 0;
      return p * (types.contains(m['type']) ? 1.5 : 1) * (((m['accuracy'] as num?) ?? 100) / 100);
    }

    final damaging = [for (final s in learned) if (power(s) > 0) s];
    final rank = {for (var i = 0; i < damaging.length; i++) damaging[i]: i};
    damaging.sort((a, b) {
      final d = power(b).compareTo(power(a));
      return d != 0 ? d : rank[a]!.compareTo(rank[b]!);
    });
    final chosen = <String>[];
    for (final s in damaging) {
      if (chosen.length < 3 && !chosen.any((c) => moves[c]!['type'] == moves[s]!['type'])) chosen.add(s);
    }
    for (final s in damaging) {
      if (chosen.length < 3 && !chosen.contains(s)) chosen.add(s);
    }
    for (final s in learned.reversed) {
      if (chosen.length < 4 && !chosen.contains(s)) chosen.add(s);
    }
    return chosen.isEmpty ? ['tackle'] : chosen;
  }

  /// A personalidade de cada chefe (líder, Elite, Campeão, vilão, rival), sempre a mesma para o mesmo nome: o agressivo
  /// só ataca e nunca troca; o estrategista prepara a luta (status, clima, bônus); o que troca muito busca a vantagem.
  /// Igual ao site.
  static const bossStyles = ['aggressive', 'tactical', 'switcher'];
  static String bossStyleOf(Object? name) {
    var h = 2166136261;
    for (final ch in '$name'.codeUnits) {
      h = ((h ^ ch) * 16777619) & 0xFFFFFFFF;
    }
    return bossStyles[h % bossStyles.length];
  }

  static String bossStyle(Json run) {
    final kind = run['encounter']?['kind'];
    if (kind != 'boss' && kind != 'rival' && kind != 'rematch') return '';
    return bossStyleOf(run['encounter']['boss']?['name'] ?? run['encounter']['rival']?['name'] ?? kind);
  }

  /// A Bolsa de cada lado: a sua é a da corrida; só os chefes da história usam itens. Igual ao site.
  static List<Map<String, int>?> bagsFor(Json run) {
    final floor = _int(run['floor']);
    final kind = run['encounter']?['kind'];
    final none = {for (final id in bagItems) id: 0};
    final foe = kind == 'boss'
        // Os itens X do chefe (como nos jogos): um de cada, a partir do andar 10.
        ? {...none, 'hyper-potion': 1 + floor ~/ 40, 'max-potion': floor >= 60 ? 1 : 0, 'revive': floor >= 100 ? 1 : 0, 'x-attack': floor >= 10 ? 1 : 0, 'x-sp-atk': floor >= 10 ? 1 : 0}
        : none;
    final mine = {...none, ...bagOf(run)};
    // Nuzlocke sem itens na batalha: só as Poké Balls entram (as poções ficam para fora dela).
    return [nuzRule(run, 'noBattleItems') ? {for (final e in mine.entries) e.key: ballIds.contains(e.key) ? e.value : 0} : mine, foe];
  }

  /// A ordem na batalha: quem está de pé primeiro (o primeiro entra em campo). Posições no time da corrida.
  /// Nuzlocke (leaderCount): contra o líder, a Elite dos Quatro e o Campeão, só tantos quantos ele tem. Igual ao site.
  static List<int> battleOrder(Json run) {
    final team = teamOf(run);
    final order = [
      for (var i = 0; i < team.length; i++) if (hpOf(team[i]) > 0) i,
      for (var i = 0; i < team.length; i++) if (!(hpOf(team[i]) > 0)) i,
    ];
    final encounter = run['encounter'] as Map?;
    final boss = encounter?['kind'] == 'boss' && _cityKinds.contains((encounter?['boss'] as Map?)?['kind']);
    return boss && nuzRule(run, 'leaderCount') ? order.take(math.max(1, foesOf(run).length)).toList() : order;
  }

  /// Sem limite de IVs e EVs: o que passa de 31 e 252 vira pontos (IV + EV/4) × nível / 100.
  static Json overflowPoints(Map? ivs, Map? evs, int level) => {
        for (final s in stats)
          s: (((math.max(0, ((ivs?[s] as num?) ?? 0) - 31) + math.max(0, ((evs?[s] as num?) ?? 0) - 252) / 4) * level) / 100).floor()
      };
  static Json _cap(Map? values, int max) => {for (final s in stats) s: math.min(max, math.max(0, ((values?[s] as num?) ?? 0).floor()))};

  /// A porcentagem a mais nos atributos: os itens extras, as cartas do time e o shiny.
  static Map<String, double> boostOf(Json run, Map mon) {
    final out = {for (final s in stats) s: (((run['teamBoost'] as Map?)?[s] as num?) ?? 0).toDouble()};
    if (mon['shiny'] == true) {
      for (final s in stats) {
        out[s] = out[s]! + shinyBoost;
      }
    }
    if (mon['alpha'] == true) {
      for (final s in stats) {
        out[s] = out[s]! + alphaBoost;
      }
    }
    if (mealOn(run, 'curry')) {
      for (final s in stats) {
        out[s] = out[s]! + curryBoost;
      }
    }
    // Nuzlocke sem itens de segurar: os extras também não contam.
    for (final id in nuzRule(run, 'noHeldItems') ? const [] : (mon['extras'] as List?) ?? const []) {
      for (final e in (heldBoost['$id'] ?? const <String, double>{}).entries) {
        out[e.key] = out[e.key]! + e.value;
      }
    }
    return {for (final s in stats) s: _round3(out[s]!)};
  }

  /// O Pokémon da corrida como membro de time (TurnBattleSetup.mons).
  static (int, Json) memberOf(Json run, Json mon, List<String> moveList, [FactoryData? data]) {
    final gimmick = data == null ? '' : gimmickOf(data, run, mon);
    final own = [for (final m in (mon['moves'] as List?) ?? const []) '$m'];
    return (
        _int(mon['id']),
        {
          'level': mon['level'], 'levelCap': 'none', 'nature': mon['nature'], 'ivs': _cap(mon['ivs'] as Map?, 31), 'evs': _cap(mon['evs'] as Map?, 252),
          'item': nuzRule(run, 'noHeldItems') ? '' : mon['item'] ?? '', 'moves': own.isNotEmpty ? own : moveList, 'lockMoves': true, 'shiny': mon['shiny'] == true,
          if (gimmick.isNotEmpty) 'gimmick': gimmick,
          if (mon['ha'] == true) 'ability': 'hidden' else if (mon['ab'] != null && mon['ab'] != 0) 'ability': 'second',
          if (mon['ball'] != null) 'ball': mon['ball'],
          if (mon['alpha'] == true) 'alpha': true,
          if ('${mon['variant'] ?? ''}'.isNotEmpty) 'variant': mon['variant'],
          if (_int(mon['shadow'] ?? 0) > 0) 'shadow': true,
          if (mon['tera'] != null) 'tera': mon['tera'],
          'bonus': overflowPoints(mon['ivs'] as Map?, mon['evs'] as Map?, _int(mon['level'])), 'boost': boostOf(run, mon), 'hpRatio': hpOf(mon),
        }
      );
  }

  /// Os tipos para o Terastal dos chefes dos lugares.
  static const teraTypes = ['normal', 'fire', 'water', 'grass', 'electric', 'ice', 'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy'];

  /// Os chefes dos lugares (fim da rota, cavernas, mar...): Mega (se ele tiver), senão Gigantamax (se tiver), senão Tera de um tipo ao acaso.
  static Json bossGimmick(FactoryData data, Json f, double Function() rand) {
    final megas = data.megas[_int(f['id'])] ?? const [];
    if (megas.isNotEmpty) return {...f, 'item': _pick(megas, rand)[0], 'gimmick': 'mega'};
    if (data.gmax.contains(_int(f['id']))) return {...f, 'gimmick': 'dmax'};
    // Sem Mega nem Gigantamax: Z-Move (com o Cristal Z do tipo dele) ou Tera, meio a meio.
    final types = (data.speciesOf(_int(f['id']))?.elementAtOrNull(4) as List?) ?? const [];
    final crystal = types.isEmpty ? null : data.zcrystals['${types.first}'];
    if (crystal != null && rand() < 0.5) return {...f, 'item': crystal, 'gimmick': 'z'};
    return {...f, 'gimmick': 'tera', 'tera': _pick(teraTypes, rand)};
  }

  /// Um adversário do andar como membro de time.
  static (int, Json) foeMember(Json foe, List<String> moveList) {
    final ivs = {for (final s in stats) s: foe['iv']}, evs = {for (final s in stats) s: foe['ev'] ?? 0};
    final boost = ((foe['boost'] as num?) ?? 0).toDouble() + (foe['shiny'] == true ? foeShinyBoost : 0);
    // O chefe do reide: muito mais HP.
    final raidHp = ((foe['raidHp'] as num?) ?? 0).toDouble();
    return (
      _int(foe['id']),
      {
        'level': foe['level'], 'levelCap': 'none', 'ivs': _cap(ivs, 31), 'evs': _cap(evs, 252), 'moves': moveList, 'lockMoves': true,
        'bonus': overflowPoints(ivs, evs, _int(foe['level'])),
        if (boost != 0 || raidHp != 0) 'boost': {for (final s in stats) s: _round3(boost + (s == 'hp' ? raidHp : 0))},
        if (foe['shiny'] == true) 'shiny': true,
        if (foe['ha'] == true) 'ability': 'hidden',
        if (foe['alpha'] == true) 'alpha': true,
        if ('${foe['variant'] ?? ''}'.isNotEmpty) 'variant': foe['variant'],
        if (foe['shadow'] == true) 'shadow': true,
        if (foe['totem'] == true) 'totem': true,
        if (foe['ultra'] == true) 'ultra': true,
        if (foe['item'] != null) 'item': foe['item'],
        if (foe['gimmick'] != null) 'gimmick': foe['gimmick'],
        if (foe['tera'] != null) 'tera': foe['tera'],
        if (foe['hpRatio'] != null) 'hpRatio': foe['hpRatio'],
      }
    );
  }
}
