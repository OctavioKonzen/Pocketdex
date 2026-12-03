import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/services/damage_calc.dart';
import 'package:pocket_dex/services/factory_run.dart';
import 'package:pocket_dex/services/league.dart';
import 'package:pocket_dex/services/turn_battle.dart';
import 'package:pocket_dex/widgets/pokemon_sprite.dart';

/// O desafio do ginásio é obrigatório: nos testes que vão até o líder, quem joga vence o desafio antes (como um jogador).
/// Igual ao site (clearGym).
Json _choose(Json run, FactoryData data, int i, [({bool night, bool dusk, String season, int? day})? clock]) {
  final options = (run['route'] as Map?)?['options'] as List?;
  final node = options != null && i >= 0 && i < options.length ? options[i] as Map : null;
  final r = FactoryRun.gymLocked(data, run, node) ? {...run, 'gymEdge': {'leg': FactoryRun.legOf(run), 'won': true}} : run;
  return FactoryRun.chooseNode(r, data, i, clock);
}

void main() {
  test('Shiny Charm: completou a Pokédex da conta, o Charm para sempre e 3× de shiny nas corridas (igual ao site)', () async {
    final data = await FactoryData.load();
    final all = [for (final id in data.species.keys) if (id >= 1 && id <= 1025) id];
    final almost = {...FactoryRun.empty(), 'caught': all.skip(1).toList()};
    expect(identical(FactoryRun.withShinyCharm(almost, data), almost), isTrue);
    final done = FactoryRun.withShinyCharm({...almost, 'caught': all}, data);
    expect([done['charm'], done['charmNew']], [true, true]);
    expect(FactoryRun.withShinyCharm({...done, 'caught': <int>[]}, data)['charm'], true);
    expect(FactoryRun.startRun({...FactoryRun.empty(), 'charm': true}, data, 1, 42)!['shinyRate'], FactoryRun.shinyCharm);
    expect(FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!['shinyRate'], isNull);
  });

  test('Repelente: tira os caminhos de selvagens por repelFloors andares (se sobrar algum) (igual ao site)', () {
    final run = <String, dynamic>{'floor': 3, 'encounter': null, 'pending': null, 'repels': 1, 'route': {'floor': 3, 'biome': 'grass', 'options': [{'kind': 'wild'}, {'kind': 'trainer'}]}};
    final r = FactoryRun.applyRepel(run)!;
    expect(r['repels'], 0);
    expect(r['route']['options'], [{'kind': 'trainer'}]);
    expect(FactoryRun.repelLeft(r), FactoryRun.repelFloors);
    expect(FactoryRun.applyRepel(r), isNull);
    expect(FactoryRun.repelOn({...r, 'floor': 3 + FactoryRun.repelFloors}), isFalse);
    expect(FactoryRun.applyRepel({...run, 'repels': 0}), isNull);
    final onlyWild = FactoryRun.applyRepel({...run, 'route': {'floor': 3, 'options': [{'kind': 'wild'}]}})!;
    expect(onlyWild['route']['options'], [{'kind': 'wild'}]);
  });

  test('golpes da evolução: os de nível 1 da forma nova que a de antes não aprendia por nível (igual ao site)', () {
    final moves = <String, Map<String, dynamic>>{'wing-attack': {}, 'scratch': {}, 'growl': {}, 'air-slash': {}};
    final charmeleon = [['scratch', 'level-up', 1], ['growl', 'level-up', 1], ['ember', 'level-up', 9]];
    final charizard = [['scratch', 'level-up', 1], ['wing-attack', 'level-up', 1], ['air-slash', 'level-up', 1], ['air-slash', 'machine', 0], ['growl', 'level-up', 1], ['flamethrower', 'level-up', 46]];
    expect(FactoryRun.evolutionMoves(charizard, charmeleon, moves), ['wing-attack', 'air-slash']);
    expect(FactoryRun.evolutionMoves(charmeleon, charmeleon, moves), isEmpty);
  });

  test('golpes novos subindo de nível (com a regra do poder) e aprender no lugar de outro, como no site', () {
    final form = [['tackle', 'level-up', 1], ['ember', 'level-up', 13], ['flamethrower', 'level-up', 20], ['growl', 'egg', 0]];
    final moves = <String, Map<String, dynamic>>{'tackle': {'power': 40}, 'ember': {'power': 40}, 'flamethrower': {'power': 90}, 'growl': {'power': null}};
    expect(FactoryRun.movesLearnedBetween(form, 12, 20, moves), ['ember']);
    // Flamethrower (90 de poder) só a partir do nível 30.
    expect(FactoryRun.movesLearnedBetween(form, 20, 30, moves), ['flamethrower']);
    final run = <String, dynamic>{'team': [{'id': 4, 'moves': ['tackle', 'ember', 'growl', 'scratch']}]};
    expect(FactoryRun.teamOf(FactoryRun.learnMove(run, 0, 'flamethrower', ['tackle', 'ember', 'growl', 'scratch'], 2))[0]['moves'], ['tackle', 'ember', 'flamethrower', 'scratch']);
    expect(FactoryRun.teamOf(FactoryRun.learnMove(run, 0, 'flamethrower', ['tackle']))[0]['moves'], ['tackle', 'flamethrower']);
    // Com 4 e sem escolher qual esquecer, nada muda.
    expect(identical(FactoryRun.learnMove(run, 0, 'flamethrower', ['tackle', 'ember', 'growl', 'scratch']), run), isTrue);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  final data = FactoryData.parse(jsonDecode(File('assets/database/factory.json').readAsStringSync()) as Map<String, dynamic>);
  final moves = {
    for (final m in jsonDecode(File('assets/database/moves.json').readAsStringSync()) as List) '${m['name']}': Map<String, dynamic>.from(m as Map)
  };
  final pokemon = {for (final p in jsonDecode(File('assets/database/pokemon.json').readAsStringSync()) as List) p['id'] as int: p as Map};

  test('o sorteio é o mesmo do site (mulberry32)', () {
    final (a, s1) = FactoryRun.nextRandom(1);
    expect(a, closeTo(0.6270739405881613, 1e-12));
    expect(FactoryRun.nextRandom(s1).$1, closeTo(0.002735721180215478, 1e-12));
  });

  test('começa com um inicial grátis no nível 5, 5 Poké Balls e a Bolsa; a mesma semente dá a mesma corrida', () {
    final f = FactoryRun.empty();
    expect(FactoryRun.startRun(f, data, 150, 1), isNull);
    final run = FactoryRun.startRun(f, data, 1, 42)!;
    expect(run['team'], hasLength(1));
    expect(run['team'][0]['level'], 5);
    expect(run['bag'], FactoryRun.startBag);
    expect(run['bag']['poke-ball'], 5);
    expect(jsonEncode(FactoryRun.startRun(f, data, 1, 42)), jsonEncode(run));
    // O mesmo que o site sorteia (web-site/src/lib/factoryRun.test.js): a corrida continua de um no outro.
    expect(run['seed'], 3535249274);
    expect(run['team'][0]['ivs'], {'hp': 25, 'atk': 22, 'def': 29, 'spa': 26, 'spd': 17, 'spe': 23});
    expect(run['team'][0]['nature'], 'Docile');
    expect(run['boss'], {'region': 14, 'step': 0});
    expect(run['encounter'], isNull);
    expect(run['route'], {
      'floor': 1, 'biome': 'grass',
      'options': [{'kind': 'trainer', 'rarity': 'common'}, {'kind': 'event', 'rarity': 'common'}, {'kind': 'wild', 'biome': 'grass', 'rarity': 'common', 'hidden': 'move-tutor'}],
    });
    expect(_choose(run, data, 2)['encounter'], {
      'kind': 'wild', 'foes': [{'id': 519, 'level': 3, 'iv': 0, 'ev': 3}], 'biome': 'grass', 'scene': 'grass',
    });
  });

  test('cartas de atributo crescem lá no fundo junto com os adversários (igual ao site)', () {
    expect(FactoryRun.cardPower(30), 1);
    expect(FactoryRun.cardPower(130), 2);
    expect(FactoryRun.cardText('+6 % d’Attaque', 'atk', 130), '+12 % d’Attaque');
    expect(FactoryRun.cardText('+5 Poké Balls', 'balls', 130), '+5 Poké Balls');
    // Cada jogo vencido na corrida é um degrau a mais (sem teto); o primeiro é só o nível do andar.
    expect(FactoryRun.foeEvsAt(500), 252);
    expect(FactoryRun.foeIvsAt(500), 31);
    final enc = {'foes': [{'id': 1, 'level': 50, 'iv': 31, 'ev': 150}]};
    expect(FactoryRun.tierFoes(enc, {'games': 0}), same(enc));
    final third = (FactoryRun.tierFoes(enc, {'games': 2})['foes'] as List).first as Map;
    expect(third['iv'], 31 + 2 * FactoryRun.gameTier.iv);
    expect(third['ev'], 150 + 2 * FactoryRun.gameTier.ev);
    expect(third['boost'], closeTo(FactoryRun.foeBoostAt(2), 1e-9));
  });

  test('80 andares iguais ao site (test/fixtures/factory_trace.json): mapa, chefes, captura, carta e loja', () {
    final expected = jsonDecode(File('test/fixtures/factory_trace.json').readAsStringSync()) as List;
    var run = FactoryRun.startRun(FactoryRun.empty(), data, 7, 2029)!;
    final out = [];
    // 1.0 no Dart é 1 no site.
    Object? n(Object? v) => v is double && v == v.roundToDouble() ? v.toInt() : v;
    for (var i = 0; i < 80; i++) {
      final options = [for (final o in FactoryRun.routeOf(run)!['options'] as List) Map<String, dynamic>.from(o as Map)];
      // Na cidade: compra no Poké Mart dela antes de escolher (o ginásio ou o lugar perto dela).
      if (FactoryRun.routeOf(run)!['town'] == true) {
        run = FactoryRun.townShop({...run, 'money': (run['money'] as int) + 500});
        for (final id in FactoryRun.pendingOf(run)!['shop'] as List) {
          run = FactoryRun.buyItem(run, '$id', 0, data) ?? run;
        }
        run = {...run, 'pending': null};
      }
      // Na caverna escura, segue o primeiro caminho (o de sempre).
      run = _choose(run, data, FactoryRun.darkCave(run) ? 0 : i % options.length);
      // Num lugar da cidade: sai logo (o andar conta).
      if (run['visiting'] != null) run = {...run, 'floor': (run['floor'] as int) + 1, 'visiting': null};
      final encounter = run['encounter'] == null ? null : Map<String, dynamic>.from(run['encounter'] as Map);
      final foes = FactoryRun.foesOf(run);
      if (encounter != null) {
        final team = FactoryRun.teamOf(run);
        run = FactoryRun.winFloor(run, data, hp: [for (var k = 0; k < team.length; k++) k == 0 ? 0.7 : 1.0], captured: i % 3 == 0);
      }
      // O evento em cadeia: sempre a primeira escolha, até acabar.
      for (var g = 0; g < 6 && FactoryRun.pendingOf(run)?['chain'] != null; g++) {
        run = FactoryRun.resolveChain(run, data, 0)!;
        if (run['encounter'] != null) run = FactoryRun.winFloor(run, data, hp: [for (final _ in FactoryRun.teamOf(run)) 1.0]);
      }
      run = {...run, 'pending': FactoryRun.pendingOf(run) ?? <String, dynamic>{}};
      if (FactoryRun.pendingOf(run)!['capture'] != null) run = FactoryRun.capture(run, FactoryRun.teamOf(run).length >= FactoryRun.maxTeam ? 1 : null);
      if (FactoryRun.pendingOf(run)!['cards'] != null) run = FactoryRun.takeCard(run, '${(FactoryRun.pendingOf(run)!['cards'] as List).first}', data);
      run = {...run, 'money': (run['money'] as int) + 500};
      for (final id in (FactoryRun.pendingOf(run)!['shop'] as List?) ?? const []) {
        run = FactoryRun.buyItem(run, '$id', 0, data) ?? run;
      }
      final pending = FactoryRun.pendingOf(run)!;
      run = FactoryRun.nextFloor(run, data);
      out.add([
        run['seed'], run['floor'], run['money'], run['bag'], run['boss']['region'], run['boss']['step'],
        [for (final m in FactoryRun.teamOf(run)) [m['id'], m['level'], m['exp'], m['item'] ?? '', (m['extras'] as List).length, n(m['hp'])]],
        [for (final o in options) '${o['kind']}${o['biome'] != null ? ':${o['biome']}' : ''}'],
        encounter?['kind'] ?? '',
        [for (final f in foes) [f['id'], f['level'], f['shiny'] == true ? 1 : 0]],
        pending['event'], pending['reward'], run['stash'],
      ]);
    }
    for (var i = 0; i < expected.length; i++) {
      expect(jsonEncode(out[i]), jsonEncode(expected[i]), reason: 'andar ${i + 1}');
    }
  });

  test('só a primeira forma à venda; contas antigas ficam com a primeira; melhorias permanentes (igual ao site)', () {
    expect(FactoryRun.baseForm(data, 6), 4);
    expect(FactoryRun.forSale(data, 6), isFalse);
    final rich = {...FactoryRun.empty(), 'owned': [1], 'coins': 999999};
    expect(FactoryRun.buyPokemon(rich, data, 6), isNull);
    expect(FactoryRun.normalizeOwned({...FactoryRun.empty(), 'owned': [1, 6, 5, 3], 'shinies': [6]}, data), containsPair('owned', [1, 4]));
    // Lendários e míticos não são iniciais: fora da loja e da escolha; quem já tinha recebe as moedas de volta.
    expect(FactoryRun.forSale(data, 150), isFalse);
    expect(FactoryRun.forSale(data, 151), isFalse);
    expect(FactoryRun.buyPokemon(rich, data, 150), isNull);
    expect(FactoryRun.startersOf({...FactoryRun.empty(), 'owned': [1, 150]}, data), [1]);
    int legendPrice(int id) => FactoryRun.pokemonPrice((data.species[id]![1] as num).toInt());
    final legend = FactoryRun.normalizeOwned({...FactoryRun.empty(), 'coins': 10, 'owned': [1, 1007, 151], 'shinies': [1007]}, data);
    expect([legend['owned'], legend['shinies'], legend['coins']], [[1], [], 10 + legendPrice(1007) + legendPrice(151)]);
    expect(FactoryRun.startRun({...FactoryRun.empty(), 'owned': [1, 1007]}, data, 1007, 42), isNull);
    // A exceção: o lendário capturado shiny na corrida vira inicial (já shiny), e não é devolvido.
    final caught = FactoryRun.unlockShiny({...FactoryRun.empty(), 'owned': [1]}, data, {'id': 1007, 'shiny': true});
    expect([caught['owned'], caught['shinies'], caught['legends']], [[1, 1007], [1007], [1007]]);
    expect(FactoryRun.startersOf(caught, data), [1, 1007]);
    expect(identical(FactoryRun.normalizeOwned(caught, data), caught), isTrue);
    final legendRun = FactoryRun.startRun(caught, data, 1007, 42, shiny: true)!;
    expect([FactoryRun.teamOf(legendRun).first['id'], FactoryRun.teamOf(legendRun).first['shiny']], [1007, true]);
    expect(FactoryRun.unlockShiny({...FactoryRun.empty(), 'owned': [1]}, data, {'id': 1007})['owned'], [1]);
    var f = {...rich, 'best': 999, 'owned': [1, 4, 7, 152, 155, 158, 252, 255, 387, 390]};
    f = _buyAll(f);
    final run = FactoryRun.startRun(f, data, 1, 42)!;
    expect(FactoryRun.teamOf(run).first['level'], 10);
    expect(run['money'], 500);
    expect(run['bag']['revive'], 4);
    expect(run['mult'], {'money': 1.25, 'exp': 1.4, 'shop': 0.8});
    // A árvore grande: bônus no time (atributo + Mestre), itens guardados, Bolsa e fichas. Igual ao site.
    expect(run['teamBoost'], {'hp': 0.15, 'atk': 0.15, 'def': 0.15, 'spa': 0.15, 'spd': 0.15, 'spe': 0.15});
    expect(run['stash'], containsAll(['leftovers', 'lucky-egg']));
    expect((run['stash'] as List).length, FactoryRun.upgradeFx.entries.where((e) => e.value.$1 == 'stash' && !e.key.contains('~')).length);
    expect([run['bag']['ultra-ball'], run['bag']['master-ball'], run['bag']['max-potion']], [3, 1, 2]);
    expect(run['tokens'], {'move-tutor': 3, 'move-reminder': 3});
    // Os ramos novos: Great Balls, Escape Rope, Mapa, Dynamax Band, Tera Orb e moedas a mais no fim.
    expect([run['bag']['great-ball'], run['bag']['escape-rope'], run['townMap'], run['dmax'], run['tera']], [3, 2, true, true, true]);
    expect(((FactoryRun.endRun(f, {...run, 'floor': 11, 'defeated': 0, 'bosses': 0})['last']) as Map)['coins'], 160);
    expect(FactoryRun.upgradeNeeds({...FactoryRun.empty(), 'best': 999}, 'tera'), contains(equals({'kind': 'up', 'id': 'dmax', 'level': 1})));
    // 2 nós por melhoria, cada um com o efeito de vários dos 8 antigos: o ramo dá o mesmo total de antes (igual ao site).
    expect(FactoryRun.upgrades.keys.where((k) => k.contains('~')).length, 63);
    expect(FactoryRun.upgrades['atk~1']!.per, 2); // o começo da árvore escala pouco (depthPower)
    expect(FactoryRun.upgrades['level~1']!.max, 1);
    expect(FactoryRun.upgradeNeeds({...f, 'upgrades': {...f['upgrades'] as Map, 'atk': 0}}, 'atk~1'), contains(equals({'kind': 'up', 'id': 'atk', 'level': 1})));
    expect(FactoryRun.upgradeTree['atk~1']!.needs, ('atk', 1));
    expect(FactoryRun.upgradeTree['atk~1']!.best, 7);
    final all = _buyAll({...f, 'coins': 9999999}, FactoryRun.upgrades.keys);
    final big = FactoryRun.startRun(all, data, 1, 42)!;
    // A árvore inteira: forte no fim, não no começo (os nós valem pela profundidade, depthPower). Igual ao site.
    expect(big['teamBoost'], {'hp': 0.36, 'atk': 0.66, 'def': 0.6, 'spa': 0.68, 'spd': 0.44, 'spe': 0.6});
    expect(big['mult'], {'money': 1.67, 'exp': 1.92, 'shop': 0.75});
    final bag = big['bag'] as Map;
    expect([bag['poke-ball'], bag['great-ball'], bag['ultra-ball'], bag['potion'], bag['revive'], bag['escape-rope']], [20, 11, 17, 15, 7, 2]);
    expect(big['shinyRate'] as int, inInclusiveRange(12, FactoryRun.maxShinyRate));
    // Os efeitos que mudam a corrida: dinheiro no começo, cura depois de cada vitória, nível e IVs do inicial.
    final starter = (big['team'] as List).first as Map;
    expect([big['money'], big['winHeal'], starter['level'], (starter['ivs'] as Map).values.cast<num>().reduce(min), big['rerolls'], (big['stash'] as List).length, big['catchBonus']],
        [815, 28, 12, 31, 7, 40, 147]);
    // A captura mais fácil vai para a batalha (o motor multiplica a taxa de captura).
    expect(FactoryRun.captureFor({...big, 'encounter': {'kind': 'wild', 'foes': [{'id': 16}]}}, data)!['bonus'], 147);
    expect(big['tokens'], {'move-tutor': 14, 'move-reminder': 10});
    expect(((FactoryRun.endRun(all, {...big, 'floor': 11, 'defeated': 0, 'bosses': 0})['last']) as Map)['coins'], 215);
    // A cura depois da vitória: só em quem está de pé, até o HP cheio.
    final healRun = {
      ...big,
      'team': [{...starter, 'hp': 0.3}, {...starter, 'hp': 0.0}, {...starter, 'hp': 0.8}],
      'encounter': {'kind': 'wild', 'foes': [{'id': 16, 'level': 3, 'iv': 0, 'ev': 0}]},
    };
    expect([for (final m in FactoryRun.winFloor(healRun, data, hp: [0.3, 0, 0.8], fought: [[0]])['team'] as List) (m as Map)['hp']], [0.58, 0, 1]);
    // Um nó que saiu da árvore: as moedas voltam.
    final stale = FactoryRun.normalizeOwned({...all, 'coins': 0, 'upgrades': {...all['upgrades'] as Map, 'atk~9': 1}}, data);
    expect((stale['upgrades'] as Map).containsKey('atk~9'), isFalse);
    expect(stale['coins'], FactoryRun.legacyMinorPrice(200, 9));
    // O mesmo preço do site (a metade do que era: 150 e 455).
    expect(FactoryRun.upgradePrice(FactoryRun.empty(), 'level'), 150);
    expect(FactoryRun.upgradePrice({...FactoryRun.empty(), 'upgrades': {'level': 1}}, 'level'), 455);
  });

  test('devolve moedas na troca para a primeira forma; melhorias que mudam o jogo; chefes com itens (igual ao site)', () {
    int price(int id) => FactoryRun.pokemonPrice(data.species[id]![1] as int);
    final fixed = FactoryRun.normalizeOwned({...FactoryRun.empty(), 'coins': 0, 'owned': [1, 6, 5, 4]}, data);
    expect(fixed['owned'], [1, 4]);
    expect(fixed['coins'], price(6) + price(5));
    expect(FactoryRun.normalizeOwned({...FactoryRun.empty(), 'coins': 10, 'owned': [1, 6]}, data)['coins'], 10 + price(6) - price(4));
    var f = {...FactoryRun.empty(), 'coins': 999999, 'best': 999, 'owned': [1, 4, 7, 152, 155, 158, 252, 255]};
    f = _buyAll(f);
    final run = FactoryRun.startRun(f, data, 1, 42)!;
    expect(run['expShare'], true);
    expect(run['cardCount'], 4);
    expect(run['rerolls'], 2);
    // A melhoria grande: +2× por nível, 5 níveis (11×). Igual ao site.
    expect(run['shinyRate'], 11);
    expect(FactoryRun.rerollRoute(run, data)!['rerolls'], 1);
    expect(FactoryRun.rerollRoute({...run, 'rerolls': 0}, data), isNull);
    var state = 5;
    double rand() {
      final (v, s) = FactoryRun.nextRandom(state);
      state = s;
      return v;
    }
    final boss = FactoryRun.encounterFor(data, 20, rand, FactoryRun.bossOf(data, FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!));
    expect((boss['foes'] as List).every((x) => FactoryRun.foeItems.contains(x['item'])), isTrue);
  });

  test('Mapa: aparece fácil na loja até ser comprado; sem ele, a bifurcação vai às cegas (igual ao site)', () {
    final cases = [(42, 2, 3), (123456789, 5, 2), (2147483647, 9, 3), (7, 100, 3)];
    expect([for (final (seed, floor, n) in cases) FactoryRun.blindPick({'seed': seed, 'floor': floor, 'route': {'options': List.filled(n, {})}})], [1, 0, 1, 2]);
    final run = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'money': 9999, 'pending': {'shop': ['town-map']}};
    final bought = FactoryRun.buyItem(run, 'town-map', 0, data)!;
    expect(bought['townMap'], true);
    expect(FactoryRun.buyItem(bought, 'town-map', 0, data), isNull);
  });

  test('base da equipe vilã: só capangas com os Pokémon da equipe; cenário de cada chefe (igual ao site)', () {
    // A base é um lugar da cidade (com a equipe vilã na cidade): na rota, o lugar do ginásio.
    final run = {
      ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!,
      'floor': 23, 'leg': 3, 'boss': {'region': 0, 'step': 11}, 'dungeon': {'place': 'base', 'scene': 'base-rocket', 'start': 21},
    };
    expect(FactoryRun.routeBiome(data, run), 'base-rocket');
    expect(FactoryRun.routeBiome(data, {...run, 'dungeon': null}), isNot('base-rocket'));
    var state = 11;
    double rand() {
      final (v, s) = FactoryRun.nextRandom(state);
      state = s;
      return v;
    }
    for (var i = 0; i < 30; i++) {
      final route = FactoryRun.routeOptions({...run, 'floor': 21 + (i % 9)}, data, rand);
      expect((route['options'] as List).any((o) => ['wild', 'mart', 'trade', 'wildboss'].contains(o['kind'])), isFalse);
    }
    final grunt = FactoryRun.encounterFor(data, 23, rand, null, false, {'kind': 'trainer', 'biome': 'base-rocket'});
    expect(grunt['grunt'], 'rocket');
    final brock = (data.bosses[0]['leaders'] as List).cast<Map>().firstWhere((l) => l['id'] == 'kanto-brock');
    expect(FactoryRun.bossScene(data, {...brock, 'region': 'Kanto'}), 'gym-rock');
    expect(FactoryRun.bossScene(data, {'kind': 'champion', 'region': 'Kanto'}), 'champion-kanto');
    // Cada membro da Elite dos Quatro na sala dele, no tipo dele (igual ao site).
    final red = (data.bosses.firstWhere((b) => b['game'] == 'Red/Blue')['leaders'] as List).cast<Map>();
    expect([for (final n in ['Lorelei', 'Bruno', 'Agatha', 'Lance']) FactoryRun.bossScene(data, red.firstWhere((l) => l['name'] == n && l['kind'] == 'elite'))],
        ['elite-ice', 'elite-fighting', 'elite-ghost', 'elite-dragon']);
    expect(FactoryRun.bossScene(data, {'kind': 'champion', 'region': 'Hisui'}), 'spearpillar');
    expect(FactoryRun.bossScene(data, {'kind': 'champion', 'region': 'Kitakami'}), 'crystal');
    expect(FactoryRun.bossScene(data, {'kind': 'villain', 'name': 'Archie'}), 'base-aqua');
    expect(FactoryRun.bossScene(data, null, 'forest'), 'forest');
  });

  test('troca, Escape Rope e conquistas (iguais ao site)', () {
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final first = FactoryRun.teamOf(base).first;
    final run = {...base, 'team': [{...first, 'level': 10, 'item': 'leftovers'}], 'pending': {'trade': {'id': 19}}};
    final traded = FactoryRun.teamOf(FactoryRun.tradeMon(run, 0, data)).first;
    expect(traded['id'], 19);
    expect(traded['level'], 13);
    expect(traded['ivs'], {'hp': 25, 'atk': 23, 'def': 10, 'spa': 20, 'spd': 28, 'spe': 11});
    expect(traded['nature'], 'Naive');
    expect(traded['item'], 'leftovers');
    expect(FactoryRun.escapeRope(base, data, hp: [0]), isNull);
    final escaped = FactoryRun.escapeRope({...base, 'floor': 7, 'bag': {...base['bag'] as Map, 'escape-rope': 1}}, data, hp: [0])!;
    expect(escaped['route']['floor'], 7);
    expect(escaped['route']['options'], isNotEmpty);
    expect(FactoryRun.teamOf(escaped).first['hp'], FactoryRun.escapeHp);
    expect(escaped['bag']['escape-rope'], 0);
    final (f1, earned) = FactoryRun.progress(
        {...FactoryRun.empty(), 'coins': 0}, {...base, 'floor': 30, 'badges': 1, 'champions': 1, 'pending': {'champion': true}});
    expect(earned, containsAll(['badge', 'champion', 'floor25']));
    expect((f1['hall'] as List), hasLength(1));
    final (f2, again) = FactoryRun.progress(f1, {...base, 'floor': 30, 'badges': 1, 'champions': 1, 'pending': {'champion': true}});
    expect(again, isEmpty);
    expect(identical(f1, f2), isTrue);
  });

  Json toCity(int g, String city, [Json extra = const {}]) => {
        ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!,
        'leg': 1, 'boss': {'region': g, 'step': (data.bosses[g]['leaders'] as List).indexWhere((l) => l['city'] == city)}, 'encounter': null, 'pending': null, ...extra,
      };
  int gameOf(String name) => data.bosses.indexWhere((b) => b['game'] == name);

  test('o tempo vira no meio da rota: da metade em diante, às vezes muda (sempre para outro) (igual ao site)', () {
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'leg': 1, 'boss': {'region': 0, 'step': 1}};
    final shifts = [];
    for (var s = 1; s <= 40; s++) {
      final r = {...base, 'seed': s};
      expect(FactoryRun.weatherShifts({...r, 'floor': 3}), isFalse);
      expect(FactoryRun.weatherShifts({...r, 'floor': 1 + FactoryRun.routeLength}), isFalse);
      final before = FactoryRun.weatherOf({...r, 'floor': 3}, 'grass', null, data), after = FactoryRun.weatherOf({...r, 'floor': 7}, 'grass', null, data);
      if (FactoryRun.weatherShifts({...r, 'floor': 7})) {
        expect(after, isNot(before));
        shifts.add([s, before, after]);
      } else {
        expect(after, before);
      }
    }
    expect(shifts, [[1, '', 'rain'], [4, 'rain', 'sun'], [5, '', 'sun'], [8, '', 'sun'], [12, '', 'rain'], [17, '', 'sun'], [21, '', 'rain'], [24, 'sun', ''], [25, '', 'rain'], [29, '', 'rain'], [33, 'sun', ''], [34, '', 'rain'], [38, '', 'sun']]);
  });

  test('o rival lembra de você: quem você venceu sem capturar vai para o time dele (igual ao site)', () {
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'floor': 6};
    final won = FactoryRun.winFloor({...base, 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    expect(won['missed'], [19]);
    final caught = FactoryRun.winFloor({...base, 'encounter': {'kind': 'wild', 'foes': [{'id': 16, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, captured: true);
    expect(caught['missed'] ?? [], isEmpty);
    expect(FactoryRun.winFloor({...base, 'missed': [1, 2, 3, 4, 5, 19], 'encounter': {'kind': 'wild', 'foes': [{'id': 25, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [1])['missed'], [2, 3, 4, 5, 19, 25]);
    final enc = <String, dynamic>{'kind': 'rival', 'boss': {'kind': 'rival', 'name': 'Blue'}, 'foes': [{'id': 18, 'level': 30}, {'id': 6, 'level': 32}]};
    final paid = FactoryRun.rivalPayback(enc, {'missed': [19]}, data);
    expect([paid['payback'], paid['foes'][0]['id'], paid['foes'][0]['level'], paid['foes'][0]['item'], paid['foes'][1]['id']], [19, 19, 30, null, 6]);
    expect(identical(FactoryRun.rivalPayback(enc, {'missed': []}, data), enc), isTrue);
    expect(FactoryRun.rivalPayback({...enc, 'foes': [(enc['foes'] as List)[1]]}, {'missed': [19]}, data)['payback'], isNull);
    expect(FactoryRun.rivalPayback({...enc, 'boss': {'kind': 'gym'}}, {'missed': [19]}, data)['payback'], isNull);
    final beat = FactoryRun.winFloor({...base, 'encounter': {...enc, 'payback': 19, 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    expect(FactoryRun.pendingOf(beat)!['payback'], 19);
  });

  test('as cadeias da história: só na cidade e nos jogos delas, uma vez por corrida; o Gyarados vermelho no fim (igual ao site)', () {
    Json at(String g, String city, [Json extra = const {}]) => toCity(gameOf(g), city, extra);
    expect(FactoryRun.storiesHere(data, at('Gold/Silver', 'Mahogany Town')), ['gyarados']);
    expect(FactoryRun.storiesHere(data, at('HeartGold/SoulSilver', 'Ecruteak City')), ['kimono']);
    expect(FactoryRun.storiesHere(data, at('Crystal', 'Ecruteak City')), isEmpty);
    expect(FactoryRun.storiesHere(data, at('Emerald', 'Fortree City')), ['weather']);
    expect(FactoryRun.storiesHere(data, at('X/Y', 'Lumiose City')), ['lysandre']);
    expect(FactoryRun.storiesHere(data, at('Red/Blue', 'Celadon City')), isEmpty);
    expect(FactoryRun.storiesHere(data, at('FireRed/LeafGreen', 'Saffron City')), ['silph']);
    expect(FactoryRun.storiesHere(data, at('Platinum', 'Veilstone City')), ['galactic']);
    expect(FactoryRun.storiesHere(data, at('Black/White', 'Opelucid City')), ['plasma']);
    expect(FactoryRun.storiesHere(data, at('Ultra Sun/Ultra Moon', 'Hokulani Observatory')), ['wormhole']);
    expect(FactoryRun.storiesHere(data, at('Sword/Shield', 'Hammerlocke')), ['darkest']);
    expect(FactoryRun.storiesHere(data, at('Scarlet/Violet', 'Glaseado')), ['areazero']);
    expect(FactoryRun.storiesHere(data, at('Gold/Silver', 'Mahogany Town', {'stories': ['gyarados']})), isEmpty);
    final town = FactoryRun.nextFloor(at('Gold/Silver', 'Mahogany Town', {'floor': 1 + FactoryRun.routeLength}), data);
    // O que tem na cidade (e o que já usou): o Mart, o Centro e a história do jogo.
    expect(FactoryRun.cityChecklist(data, town), [('mart', false), ('center', false), ('story:gyarados', false)]);
    expect(FactoryRun.cityChecklist(data, {...town, 'stories': ['gyarados'], 'used': {'key': '${FactoryRun.legOf(town)}:city', 'kinds': ['mart']}}), [('mart', true), ('center', false), ('story:gyarados', true)]);
    final celadon = FactoryRun.nextFloor(at('Red/Blue', 'Celadon City', {'floor': 1 + FactoryRun.routeLength}), data);
    expect([for (final (k, _) in FactoryRun.cityChecklist(data, celadon)) k], ['mart', 'center', 'gift', 'store', 'corner']);
    // A carta misteriosa: o mesmo sorteio do site ([semente, caminho, tipo]).
    final mystery = [
      for (var s = 1; s <= 60; s++)
        for (final (k, o) in (FactoryRun.routeOptions({...town, 'seed': s, 'floor': (town['floor'] as num).toInt() + 2}, data, League.seededRandom(s))['options'] as List).indexed)
          if ((o as Map)['mystery'] == true) [s, k, o['kind']],
    ];
    expect(mystery, [[3, 0, 'visit'], [14, 1, 'ace'], [30, 1, 'ace'], [41, 2, 'event']]);
    // O Pokémon que segue você sente: a história (❗) ou uma cadeia/algo lendário (✨) num dos caminhos.
    String? mood(List options) => FactoryRun.followerMood(data, {...town, 'route': {...town['route'] as Map, 'options': options}})?['mood'] as String?;
    expect([mood([{'kind': 'wild'}, {'kind': 'chain', 'chain': 'gyarados'}]), mood([{'kind': 'chain', 'chain': 'lost'}]), mood([{'kind': 'wildboss', 'pick': 'legend'}])], ['story', 'sense', 'sense']);
    expect(['story', 'sense'].contains(mood([{'kind': 'wild'}, {'kind': 'trainer'}])), isFalse);
    var run = FactoryRun.chooseNode({...town, 'route': {...town['route'] as Map, 'options': [{'kind': 'chain', 'chain': 'gyarados'}]}}, data, 0);
    expect(run['stories'], ['gyarados']);
    run = FactoryRun.resolveChain(run, data, 0)!;
    expect(run['encounter']['foes'][0]['id'], 129);
    run = FactoryRun.winFloor(run, data, hp: [for (final _ in FactoryRun.teamOf(run)) 1]);
    expect(FactoryRun.pendingOf(run)!['chain']['step'], 'finale');
    run = FactoryRun.resolveChain(run, data, 0)!;
    expect([run['encounter']['foes'][0]['id'], run['encounter']['foes'][0]['shiny']], [130, true]);
    // O contador de shiny: visto agora; pego, se capturar.
    expect(run['shinySeen'], 1);
    expect(FactoryRun.capture(FactoryRun.winFloor(run, data, captured: true))['shinyCaught'], 1);
    run = FactoryRun.winFloor(run, data, hp: [for (final _ in FactoryRun.teamOf(run)) 1]);
    expect([FactoryRun.runSummary(run)['shinySeen'], FactoryRun.runSummary(run)['shinyCaught']], [1, 0]);
    final end = (FactoryRun.pendingOf(run)!['chainEnd'] ?? FactoryRun.pendingOf(run)!['event']) as Map;
    expect([end['id'], end['end']], ['gyarados', 'gyarados']);
  });

  group('os shiny de presente: eventos comemorativos, o Haxorus da Nature Preserve e o ovo misterioso de Crystal', () {
    String day(DateTime d) => d.toIso8601String().substring(0, 10);
    List keys(int y, int m, int d, String? country) => [for (final e in FactoryRun.giftEventsOn(y, m, d, country)) e['key']];
    test('as datas mudam com o país e com o ano (igual ao site)', () {
      expect([day(FactoryRun.easterOf(2026)), day(FactoryRun.easterOf(2026, 'GR')), day(FactoryRun.easterOf(2027)), day(FactoryRun.easterOf(2027, 'GR'))], ['2026-04-05', '2026-04-12', '2027-03-28', '2027-05-02']);
      expect(keys(2026, 6, 12, 'BR'), ['namorados:2026']);
      expect(keys(2026, 6, 12, 'US'), isEmpty);
      expect(keys(2026, 2, 15, 'US'), ['ano-lunar:2026', 'namorados:2026']);
      expect(keys(2027, 1, 2, 'BR'), ['ano-novo:2026']);
      expect(keys(2026, 5, 5, 'JP'), ['criancas:2026']);
      expect(keys(2026, 5, 5, 'US'), isEmpty);
      expect(keys(2026, 10, 12, 'BR'), ['criancas:2026']);
      expect(keys(2026, 4, 3, 'US'), ['pascoa:2026']);
      expect(keys(2026, 4, 3, 'GR'), isEmpty);
      expect(keys(2026, 4, 10, 'GR'), ['pascoa:2026']);
      expect(keys(2026, 12, 2, null), isEmpty);
    });
    test('resgatar: vira inicial shiny uma vez por ano; antes do primeiro inicial, não dá (igual ao site)', () {
      expect(FactoryRun.redeemGift(FactoryRun.empty(), data, 'criancas:2026'), isNull);
      final f = {...FactoryRun.empty(), 'owned': [4]};
      final got = FactoryRun.redeemGift(f, data, 'criancas:2026')!;
      expect([got['owned'], got['shinies'], got['giftsTaken']], [[4, 129], [129], ['criancas:2026']]);
      expect(FactoryRun.redeemGift(got, data, 'criancas:2026'), isNull);
      expect(FactoryRun.redeemGift(got, data, 'criancas:2027')!['giftsTaken'], ['criancas:2026', 'criancas:2027']);
      final mew = FactoryRun.redeemGift(f, data, 'dia-pokemon:2026')!;
      expect([mew['shinies'], mew['legends']], [[151], [151]]);
      expect((FactoryRun.startRun(mew, data, 151, 3, shiny: true)!['team'] as List).first['shiny'], isTrue);
    });
    test('o Haxorus shiny só na Nature Preserve de Black 2/White 2; o ovo misterioso só em Crystal (igual ao site)', () {
      // (O Haxorus é o fim da cadeia do avião da Skyla, em Mistralton, só em Black 2/White 2.)
      expect([FactoryRun.storyChains['preserve']!.legend, FactoryRun.storyChains['preserve']!.shiny], [[612], true]);
      expect(FactoryRun.storiesHere(data, toCity(gameOf('Black 2/White 2'), 'Mistralton City')), ['preserve']);
      expect(FactoryRun.storiesHere(data, toCity(gameOf('Black/White'), 'Mistralton City')), isEmpty);
      Json town(String g, int seed) => FactoryRun.nextFloor(toCity(gameOf(g), 'Goldenrod City', {'floor': 1 + FactoryRun.routeLength, 'seed': seed}), data);
      expect(FactoryRun.townGifts(data, town('Gold/Silver', 1)).any((g) => g['odd'] != null), isFalse);
      final eggs = [
        for (var s = 1; s <= 300; s++)
          () {
            final run = town('Crystal', s);
            return ((FactoryRun.takeGift(run, data, FactoryRun.townGifts(data, run).firstWhere((g) => g['odd'] != null)['k'] as int)!['eggs'] as List).last as Map);
          }(),
      ];
      expect(eggs.every((e) => e['mystery'] == true && const [172, 173, 174, 236, 238, 239, 240].contains(e['id'])), isTrue);
      final shiny = eggs.where((e) => e['shiny'] == true).length / eggs.length;
      expect(shiny, inInclusiveRange(0.07, 0.22));
      // O mesmo sorteio no site.
      expect([for (final e in eggs.take(12)) [e['id'], e['shiny'] == true ? 1 : 0]], [[236, 1], [173, 1], [236, 1], [174, 0], [172, 0], [173, 0], [173, 0], [239, 1], [240, 0], [236, 0], [174, 0], [236, 0]]);
    });
  });

  test('o mapa: as chaves são cidades de verdade e toda rota de praia ou de mar tem mar (igual ao site)', () {
    final cities = data.routes['cities'] as Map, features = data.routes['features'] as Map, rare = data.routes['rare'] as Map;
    for (final e in features.entries) {
      expect(cities[e.key], isNotNull, reason: '${e.key}');
      for (final id in (e.value['trade'] as List?) ?? const []) {
        expect(data.species[id], isNotNull, reason: '${e.key} $id');
      }
      for (final m in ((e.value['museum'] as Map?) ?? const {}).entries) {
        if ('${m.key}'.endsWith('museum')) expect(FactoryRun.placeScenes[m.key], 'museum');
        for (final id in m.value as List) {
          expect(data.species[id], isNotNull);
        }
      }
    }
    for (final e in cities.entries) {
      if (const ['beach', 'water'].contains((e.value as List)[0])) expect(FactoryRun.waterReaches[(features[e.key] as Map?)?['water']] ?? 0, greaterThan(0), reason: '${e.key}');
    }
    for (final b in data.bosses) {
      expect((rare[b['region']] as List?) ?? const [], isNotEmpty, reason: '${b['region']}');
      for (final id in rare[b['region']] as List) {
        expect(FactoryRun.rarePlaces[id], isNotNull, reason: '$id');
        for (final l in FactoryRun.rarePlaces[id]!.legends) {
          expect(data.species[l], isNotNull);
        }
      }
    }
  });

  test('troca da cidade: só onde há uma nos jogos, com os Pokémon de lá; quem evolui por troca chega evoluído (igual ao site)', () {
    final red = gameOf('Red/Blue');
    final first = FactoryRun.teamOf(toCity(red, 'Pewter City')).first;
    final team = [{...first, 'level': 20, 'exp': FactoryRun.expAt(20)}, {...first, 'id': 64, 'level': 12, 'exp': FactoryRun.expAt(12), 'item': 'leftovers'}];
    final pewter = FactoryRun.nextFloor(toCity(red, 'Pewter City', {'floor': 1 + FactoryRun.routeLength, 'team': team}), data);
    expect(pewter['town']['trade'], {'want': 63, 'give': 122});
    expect(FactoryRun.nextFloor(toCity(red, 'Saffron City', {'floor': 1 + FactoryRun.routeLength}), data)['town']['trade'], isNull);
    expect(FactoryRun.townTradeable(pewter, data), [1]);
    expect(identical(FactoryRun.townTrade(pewter, 0, data), pewter), isTrue);
    final out = FactoryRun.townTrade(pewter, 1, data);
    final got = FactoryRun.teamOf(out)[1];
    expect([got['id'], got['level'], got['item'], got['traded']], [122, 12 + FactoryRun.tradeLevels, 'leftovers', true]);
    expect([out['town']['trade']['done'], out['town']['trade']['got']], [true, 122]);
    expect(out['trades'], 1);
    expect(FactoryRun.townTradeable(out, data), isEmpty);
    final haunter = FactoryRun.townTrade({...pewter, 'town': {...pewter['town'] as Map, 'trade': {'want': 63, 'give': 93}}}, 1, data);
    expect(FactoryRun.teamOf(haunter)[1]['id'], FactoryRun.tradeEvos[93]);
    expect(FactoryRun.familyOf(data, 18), 16);
    for (final e in FactoryRun.tradeEvos.entries) {
      expect(data.species[e.key], isNotNull);
      expect(data.species[e.value], isNotNull);
    }
  });

  test('Safari: só nas rotas que têm um, uma vez por rota; paga a entrada, joga bola, isca e pedra (igual ao site)', () {
    final red = gameOf('Red/Blue');
    final safaris = [for (final e in (data.routes['features'] as Map).entries) if (e.value['safari'] != null && !data.bosses.any((b) => '${e.key}'.startsWith('${b['game']}:'))) '${e.key}']..sort();
    expect(safaris, ['Cianwood City', 'Fuchsia City', 'Mossdeep City', 'Pastoria City']);
    final fuchsia = toCity(red, 'Fuchsia City', {'floor': 1 + FactoryRun.forks[1], 'money': FactoryRun.safariFee + 7});
    List optionsOf(Json r) => FactoryRun.routeOf(FactoryRun.nextFloor(r, data))!['options'] as List;
    expect(optionsOf(fuchsia), contains(equals({'kind': 'safari', 'name': 'Safari Zone'})));
    expect(optionsOf(toCity(red, 'Pewter City', {'floor': 1 + FactoryRun.forks[1]})).any((o) => o['kind'] == 'safari'), isFalse);
    expect(optionsOf({...fuchsia, 'nuzlocke': true}).any((o) => o['kind'] == 'safari'), isFalse);
    expect(optionsOf({...fuchsia, 'safariLeg': FactoryRun.legOf(fuchsia)}).any((o) => o['kind'] == 'safari'), isFalse);
    expect(optionsOf(toCity(gameOf('Diamond/Pearl'), 'Pastoria City', {'floor': 1 + FactoryRun.forks[1]})), contains(equals({'kind': 'safari', 'name': 'Great Marsh'})));
    final base = {...fuchsia, 'route': {'floor': fuchsia['floor'], 'biome': 'grass', 'options': [{'kind': 'safari', 'name': 'Safari Zone'}]}};
    expect(FactoryRun.nodeBlocked({...base, 'money': FactoryRun.safariFee - 1}, {'kind': 'safari'}), isTrue);
    expect(_choose({...base, 'money': FactoryRun.safariFee - 1}, data, 0)['pending'], isNull);
    var run = _choose(base, data, 0);
    expect(run['money'], 7);
    expect(run['floor'], (base['floor'] as int) + 1);
    expect(run['safariLeg'], FactoryRun.legOf(base));
    Map safari() => FactoryRun.pendingOf(run)!['safari'] as Map;
    expect([safari()['balls'], safari()['left'], safari()['caught']], [FactoryRun.safariBalls, FactoryRun.safariEncounters - 1, 0]);
    expect(FactoryRun.safariMons, contains(safari()['mon']['id']));
    expect(safari()['mon']['level'], FactoryRun.foeLevelAt(run['floor'] as int));
    final calm = FactoryRun.safariRates(data, {...safari(), 'mood': null});
    final eating = FactoryRun.safariRates(data, {...safari(), 'mood': 'eating'});
    final angry = FactoryRun.safariRates(data, {...safari(), 'mood': 'angry'});
    expect(eating.catchRate, lessThan(calm.catchRate));
    expect(eating.flee, lessThan(calm.flee));
    expect(angry.catchRate, greaterThan(calm.catchRate));
    expect(angry.flee, greaterThan(calm.flee));
    var caught = 0;
    for (var guard = 0; guard < 200 && safari()['mon'] != null; guard++) {
      run = FactoryRun.safariAct(run, data, guard % 4 == 3 ? 'rock' : 'ball');
      if (FactoryRun.pendingOf(run)!['capture'] != null) {
        caught++;
        expect(FactoryRun.pendingOf(run)!['ball'], 'safari-ball');
        expect(identical(FactoryRun.safariAct(run, data, 'ball'), run), isTrue);
        run = FactoryRun.capture(run, FactoryRun.teamOf(run).length >= FactoryRun.maxTeam ? FactoryRun.toPc : null);
      }
    }
    expect(safari()['mon'], isNull);
    expect(safari()['caught'], caught);
    expect(safari()['balls'] == 0 || safari()['left'] == 0, isTrue);
    expect(FactoryRun.pendingOf(FactoryRun.leaveSafari(run))!['safari'], isNull);
    final moved = FactoryRun.pendingOf(FactoryRun.safariAct(_choose(base, data, 0), data, 'run'))!['safari'] as Map;
    expect([moved['balls'], moved['left'], moved['last']], [FactoryRun.safariBalls, FactoryRun.safariEncounters - 2, 'left']);
    expect(FactoryRun.safariPool({...base, 'mono': ['dragon']}, data), [147]);
  });

  test('Creche só onde há uma; lugares raros só os da região; caverna secreta só onde há cavernas; museu com fóssil (igual ao site)', () {
    final red = gameOf('Red/Blue');
    final vermilion = toCity(red, 'Vermilion City'), pewter = toCity(red, 'Pewter City');
    expect(FactoryRun.daycareHere(data, vermilion), isTrue);
    expect(FactoryRun.daycareHere(data, pewter), isFalse);
    final first = FactoryRun.teamOf(pewter).first;
    final two = {...pewter, 'team': [first, {...first, 'id': 16}]};
    expect(FactoryRun.leaveDaycare(two, 1, data), isNull);
    expect(FactoryRun.leaveDaycare({...two, 'boss': vermilion['boss']}, 1, data)!['daycare']['mon']['id'], 16);
    expect(FactoryRun.daycareOpen(data, pewter), isFalse);
    expect(FactoryRun.daycareOpen(data, {...pewter, 'daycare': {'mon': first, 'floor': 1}}), isTrue);
    expect(FactoryRun.rarePlacesOf(data, pewter), ['cerulean-cave', 'navel-rock']);
    expect(FactoryRun.rarePlacesOf(data, toCity(gameOf('Gold/Silver'), 'Violet City')), ['bell-tower']);
    expect(FactoryRun.secretBiomes, contains('cave'));
    expect(FactoryRun.secretBiomes, isNot(contains('grass')));
    // O museu: cenário próprio e, vencendo o chefe dele, um fóssil de lá revivido.
    final museum = toCity(red, 'Pewter City', {'floor': 15, 'dungeon': {'place': 'pewter-museum', 'scene': 'ruins', 'start': 12}});
    expect(FactoryRun.shownScene(museum, 'ruins'), 'museum');
    final foes = {'kind': 'dboss', 'foes': [{'id': 74, 'level': 8, 'iv': 0, 'ev': 0}]};
    final won = FactoryRun.winFloor({...museum, 'encounter': foes}, data, hp: [1]);
    final fossil = FactoryRun.pendingOf(won)!['capture'] as Map;
    expect(((data.routes['features'] as Map)['Pewter City']['museum']['pewter-museum'] as List), contains(fossil['id']));
    expect([fossil['level'], fossil['fossil']], [FactoryRun.foeLevelAt(15), true]);
    expect(FactoryRun.teamOf(FactoryRun.capture(won)).last['id'], fossil['id']);
    final other = FactoryRun.winFloor({...museum, 'dungeon': {'place': 'viridian-forest', 'scene': 'forest', 'start': 12}, 'encounter': foes}, data, hp: [1]);
    expect(FactoryRun.pendingOf(other)!['capture'], isNull);
  });

  test('cavernas escuras: cada andar se divide; sem Flash, dois caminhos; com Flash, três; o andar do chefe não (igual ao site)', () {
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': null, 'pending': null, 'floor': 12, 'dungeon': {'place': 'mt-moon', 'scene': 'cave', 'start': 10}};
    for (var seed = 1; seed <= 10; seed++) {
      final dark = FactoryRun.routeOptions({...base, 'seed': seed}, data, League.seededRandom(seed))['options'] as List;
      expect(dark.length, 2);
      expect(dark[0]['kind'], isNot(dark[1]['kind']));
      final lit = FactoryRun.routeOptions({...base, 'seed': seed, 'hms': ['flash']}, data, League.seededRandom(seed))['options'] as List;
      expect(lit.length, 3);
      expect(jsonEncode(lit.sublist(0, 2)), jsonEncode(dark));
    }
    expect(FactoryRun.darkCave(base), isTrue);
    expect(FactoryRun.darkCave({...base, 'dungeon': {...base['dungeon'] as Map, 'scene': 'sewer'}}), isFalse);
    expect((FactoryRun.routeOptions({...base, 'floor': 10 + FactoryRun.dungeonLength - 1}, data, League.seededRandom(1))['options'] as List).length, 1);
  });

  test('personalidade dos chefes: sempre a mesma para o mesmo nome (igual ao site)', () {
    expect(['Brock', 'Misty', 'Lance', 'Cynthia', 'Giovanni', 'Gary', 'Élite'].map(FactoryRun.bossStyleOf).toList(),
        ['aggressive', 'aggressive', 'switcher', 'switcher', 'tactical', 'tactical', 'switcher']);
    expect(FactoryRun.bossStyle({'encounter': {'kind': 'wild'}}), '');
    final bags = FactoryRun.bagsFor({...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'floor': 12, 'encounter': {'kind': 'boss', 'boss': {'name': 'Brock'}}});
    expect(bags[1]!['x-attack'], 1);
    expect(bags[1]!['x-sp-atk'], 1);
  });

  test('loja, Centro e cura: uma vez por cidade (ou rota); o lendário selvagem é o mais raro (igual ao site)', () {
    final red = gameOf('Red/Blue');
    final city = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'floor': 14, 'leg': 1, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': 1}};
    final route = FactoryRun.routeOptions(city, data, League.seededRandom(1));
    final used = FactoryRun.chooseNode({...city, 'route': {...route, 'options': [{'kind': 'mart'}]}}, data, 0);
    expect(used['used'], {'key': '${FactoryRun.legOf(city)}:city', 'kinds': ['mart']});
    final both = FactoryRun.chooseNode({...used, 'pending': null, 'route': {...route, 'options': [{'kind': 'center'}]}}, data, 0);
    expect(both['used']['kinds'], ['mart', 'center']);
    for (var s = 1; s <= 60; s++) {
      final r = FactoryRun.routeOptions({...city, 'seed': s, 'floor': 15, 'used': both['used']}, data, League.seededRandom(s));
      expect((r['options'] as List).any((o) => o['kind'] == 'mart' || o['kind'] == 'center'), isFalse);
    }
    expect(FactoryRun.usedHere({...city, 'floor': 5, 'used': both['used']}, false), isEmpty);
    expect(FactoryRun.wildBossOdds['legend']!, lessThan(FactoryRun.wildBossOdds['gmax']!));
    expect(FactoryRun.rarityOf({'kind': 'wildboss', 'pick': 'legend'}), 'legendary');
    // O torneio relâmpago: uma vez por região.
    final t = FactoryRun.chooseNode({...city, 'route': {...route, 'options': [{'kind': 'chain', 'chain': 'tourney'}]}}, data, 0);
    expect(t['tourneys'], [red]);
    for (var s = 1; s <= 80; s++) {
      expect((FactoryRun.routeOptions({...city, 'seed': s, 'floor': 15, 'tourneys': t['tourneys']}, data, League.seededRandom(s))['options'] as List).any((o) => o['chain'] == 'tourney'), isFalse);
    }
  });

  test('raridades e o que era do botão AÇÕES: Raro 25%, Épico 10%, Lendário 1%; pesca e loja viram eventos (igual ao site)', () {
    final red = gameOf('Red/Blue');
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'floor': 15, 'leg': 11, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': 2}};
    final count = {'common': 0, 'rare': 0, 'epic': 0, 'legendary': 0};
    var n = 0;
    for (var s = 1; s <= 3000; s++) {
      for (final o in FactoryRun.routeOptions({...base, 'seed': s}, data, League.seededRandom(s))['options'] as List) {
        if (o['rarity'] == null) continue;
        count[o['rarity'] as String] = count[o['rarity']]! + 1;
        n++;
      }
    }
    expect(count['legendary']! / n, inInclusiveRange(0.004, 0.02));
    expect(count['epic']! / n, inInclusiveRange(0.06, 0.14));
    expect(count['rare']! / n, inInclusiveRange(0.18, 0.32));
    final celadon = (data.bosses[red]['leaders'] as List).indexWhere((l) => l['city'] == 'Celadon City');
    final city = FactoryRun.nextFloor({...base, 'floor': 1 + FactoryRun.routeLength, 'leg': 1, 'boss': {'region': red, 'step': celadon}}, data);
    final visiting = FactoryRun.chooseNode({...city, 'route': {...city['route'] as Map, 'options': [{'kind': 'visit', 'place': 'store'}]}}, data, 0);
    expect(FactoryRun.visitOf(visiting), 'store');
    expect(visiting['floor'], city['floor']);
    final left = FactoryRun.leaveVisit(visiting, data)!;
    expect(left['floor'], (city['floor'] as int) + 1);
    expect(FactoryRun.visitOf(left), isNull);
  });

  test('rodada 18 igual ao site (test/fixtures/round18.json): os eventos em cadeia, até acabar', () {
    final expected = jsonDecode(File('test/fixtures/round18.json').readAsStringSync()) as List;
    Object? norm(Object? v) => jsonDecode(jsonEncode(v));
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': null, 'pending': null};
    final red = gameOf('Red/Blue');
    final out = [];
    for (final id in FactoryRun.chains.keys) {
      for (var seed = 1; seed <= 10; seed++) {
        for (final policy in [0, 1]) {
          final city = id == 'tourney';
          final floor = city ? 14 : 5;
          var run = {
            ...base, 'seed': FactoryRun.startRun(FactoryRun.empty(), data, 1, seed)!['seed'], 'floor': floor, 'leg': 1, 'boss': {'region': red, 'step': 1},
            'route': {'floor': floor, 'biome': city ? 'city' : 'grass', if (city) 'town': true, 'options': [{'kind': 'chain', 'chain': id}]},
          };
          run = FactoryRun.chooseNode(run, data, 0);
          final steps = [];
          for (var g = 0; g < 8 && FactoryRun.pendingOf(run)?['chain'] != null; g++) {
            final c = FactoryRun.pendingOf(run)!['chain'] as Map;
            steps.add([c['step'], c['options'], c['item'], c['round'], c['money']]);
            run = FactoryRun.resolveChain(run, data, g == 1 ? policy : 0)!;
            if (run['encounter'] != null) {
              steps.add(['battle', run['encounter']['kind'], [for (final f in run['encounter']['foes'] as List) [f['id'], f['level'], f['ha'] == true]]]);
              run = FactoryRun.winFloor(run, data, hp: [for (final _ in FactoryRun.teamOf(run)) 1.0]);
              if (FactoryRun.pendingOf(run)!['chainEnd'] != null) steps.add(['end', FactoryRun.pendingOf(run)!['chainEnd']]);
            }
          }
          if (FactoryRun.pendingOf(run)?['event'] != null) steps.add(['end', FactoryRun.pendingOf(run)!['event']]);
          out.add([id, seed, policy, run['floor'], run['money'], run['stash'] ?? [], [for (final e in (run['eggs'] as List?) ?? const []) e['id']], steps]);
        }
      }
    }
    final got = norm(out) as List;
    for (var i = 0; i < expected.length; i++) {
      expect(got[i], expected[i], reason: 'cadeia $i');
    }
  });

  test('rodada 17 igual ao site (test/fixtures/round17.json): Pokémon Dominante e Ultra Beasts', () {
    final expected = jsonDecode(File('test/fixtures/round17.json').readAsStringSync()) as Map;
    Object? norm(Object? v) => jsonDecode(jsonEncode(v));
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': null, 'pending': null};
    List? sum(Json r) {
      final e = r['encounter'] as Map?;
      if (e == null) return null;
      return [
        e['kind'], e['totem'] == true, e['pair'] == true, e['ultra'] == true, e['beastBalls'],
        [for (final f in e['foes'] as List) [f['id'], f['level'], f['iv'], f['boost'] ?? 0, f['totem'] == true, f['ultra'] == true]],
        r['scene'], (r['bag'] as Map?)?['beast-ball'] ?? 0,
      ];
    }
    final totems = [
      for (final game in ['Sun/Moon', 'Ultra Sun/Ultra Moon'])
        for (final (step, l) in (data.bosses[gameOf(game)]['leaders'] as List).indexed)
          if (l['kind'] == 'gym')
            [game, l['name'], sum(FactoryRun.chooseNode({...base, 'floor': 20, 'boss': {'region': gameOf(game), 'step': step}, 'route': {'floor': 20, 'biome': 'city', 'options': [{'kind': 'boss'}]}}, data, 0))],
    ];
    expect(norm(totems), expected['totems']);
    final g = gameOf('Sun/Moon');
    Json wildAt(int k) {
      final floor = 15 + k % 9;
      return FactoryRun.chooseNode({...base, 'seed': k + 1, 'floor': floor, 'boss': {'region': g, 'step': 1}, 'route': {'floor': floor, 'biome': 'grass', 'options': [{'kind': 'wild'}]}}, data, 0);
    }
    final wild = [for (var k = 0; k < 60; k++) [k, sum(wildAt(k))]];
    expect(norm(wild), expected['wild']);
    final ub = wild.firstWhere((w) => (w[1] as List?)?[3] == true);
    expect(norm(FactoryRun.captureFor(wildAt(ub[0] as int), data)), expected['capture']);
  });

  test('rodada 16 igual ao site (test/fixtures/round16.json): Battle Frontier, Funfest, Black City/White Forest e Sombrios', () {
    final expected = jsonDecode(File('test/fixtures/round16.json').readAsStringSync()) as Map;
    Object? norm(Object? v) => jsonDecode(jsonEncode(v));
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': null, 'pending': null};
    List sum(Json r) {
      final e = r['encounter'] as Map?;
      if (e == null) return [r['pending'] == null ? null : (r['pending'] as Map).keys.toList()];
      return [
        e['kind'], e['frontier'], e['arcade'], e['weather'], e['blackCity'] == true, e['whiteForest'] == true,
        [for (final f in e['foes'] as List) [f['id'], f['level'], f['shadow'] == true, f['shiny'] == true]],
        r['scene'], r['blackWhite'],
      ];
    }
    final nodes = [
      for (final g in ['Black/White', 'Emerald', 'Platinum', 'Crystal', 'Colosseum/XD'])
        for (var k = 0; k < 40; k++)
          () {
            final floor = 20 + k % 7;
            final r = FactoryRun.chooseNode({...base, 'seed': k + 1, 'floor': floor, 'boss': {'region': gameOf(g), 'step': 1}, 'route': {'floor': floor, 'biome': 'grass', 'options': [{'kind': k % 3 != 0 ? 'trainer' : 'wild'}]}}, data, 0);
            return [g, k, sum(r)];
          }(),
    ];
    final want = expected['nodes'] as List;
    for (var i = 0; i < nodes.length; i++) {
      expect(norm(nodes[i]), want[i], reason: 'nó $i');
    }
    final pike = [
      for (var k = 0; k < 8; k++)
        () {
          final r = {...base, 'seed': k + 5, 'floor': 22, 'pending': {'pike': {'enc': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 20, 'iv': 0, 'ev': 0}]}}}};
          return [
            FactoryRun.pikeDoors(r),
            [for (var i = 0; i < 3; i++) () { final o = FactoryRun.pikeDoor(r, data, i)!; return [(o['encounter'] as Map?)?['foes']?[0]['level'], (o['pending'] as Map?)?['event']]; }()],
          ];
        }(),
    ];
    expect(norm(pike), expected['pike']);
    final town = {...base, 'floor': 1 + FactoryRun.routeLength, 'leg': 1, 'town': {'leg': 1}};
    expect(norm([for (var k = 0; k < 12; k++) FactoryRun.funfestOffer(data, {...town, 'seed': k + 1})]), expected['fun']);
    final ff = FactoryRun.acceptFunfest({...town, 'seed': 3}, data)!;
    expect(norm(ff['funfest']), expected['ff']);
    final won = FactoryRun.winFloor({...ff, 'town': null, 'funfest': {'kind': 'trainers', 'type': '', 'need': 1, 'done': 0, 'until': (ff['floor'] as num).toInt() + 6}, 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    expect(norm([won['pending']['funfest'], won['money'], won['funfest']]), expected['won']);
    final shadowWin = FactoryRun.winFloor({...base, 'floor': 9, 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0, 'shadow': true}]}}, data, hp: [1]);
    expect(norm([shadowWin['pending']['capture'], shadowWin['pending']['snag']]), expected['snag']);
    final pyr = FactoryRun.winFloor({...base, 'floor': 25, 'encounter': {'kind': 'trainer', 'frontier': 'pyramid', 'foes': [{'id': 19, 'level': 25, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    expect(pyr['pending']['pyramid'], expected['pyramid']);
    final first = (base['team'] as List).first as Map;
    final purified = FactoryRun.winFloor({...base, 'floor': 9, 'team': [{...first, 'shadow': 1, 'shadowExp': 40}], 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    final pm = (purified['team'] as List).first as Map;
    expect(norm([purified['pending']['purified'], pm['shadow'], pm['level'], pm['exp']]), expected['purified']);
    // O Pokémon roubado continua Sombrio.
    expect(FactoryRun.capturedMon(shadowWin)!['shadow'], FactoryRun.shadowPurify);
  });

  test('rodada 15 igual ao site (test/fixtures/round15.json): errantes, plano vilão, ovos, trocas, dia e noite e amizade', () {
    final expected = jsonDecode(File('test/fixtures/round15.json').readAsStringSync()) as Map;
    Object? norm(Object? v) => jsonDecode(jsonEncode(v));
    final run = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final games = [for (final g in ['Red/Blue', 'Gold/Silver', 'Ruby/Sapphire', 'Diamond/Pearl', 'Black/White', 'X/Y', 'Sun/Moon']) gameOf(g)].where((g) => g >= 0).toList();
    final roam = [
      for (final g in games)
        for (final seed in [1, 7])
          for (final floor in [15, 22, 31, 40])
            () {
              final r = {...run, 'seed': seed, 'floor': floor, 'boss': {'region': g, 'step': 1}};
              return [g, seed, floor, FactoryRun.roamerId(r, data), FactoryRun.roamerAt(data, r), FactoryRun.roamerNode(r, data)];
            }()
    ];
    expect(norm(roam), expected['roam']);
    final plot = [
      for (final g in games)
        () {
          final p = FactoryRun.villainPlot(data, {...run, 'boss': {'region': g, 'step': 0}});
          return [g, p?['team'], p == null ? null : [for (final c in p['chapters'] as List) c['step']]];
        }()
    ];
    expect(norm(plot), expected['plot']);
    final eggs = [
      for (var k = 0; k < 30; k++)
        FactoryRun.mysteryEgg(data, {...run, 'seed': k + 1, 'floor': 1 + FactoryRun.routeLength, 'leg': 1, 'town': {'leg': 1}, 'encounter': null, 'pending': null}),
    ];
    expect(norm(eggs), expected['eggs']);
    final tags = [for (var k = 0; k < 12; k++) FactoryRun.tradeTag({...run, 'seed': k + 3, 'floor': k * 5}, k.isOdd ? 122 : 19)];
    expect(norm(tags), expected['tags']);
    final wild = [
      for (final night in [true, false])
        for (var k = 0; k < 20; k++)
          (FactoryRun.encounterFor(data, 14, League.seededRandom(k + 1), null, false, {'kind': 'wild', 'biome': 'grass', 'night': night})['foes'] as List).first['id'],
    ];
    expect(norm(wild), expected['wild']);
    final first = (run['team'] as List).first as Map;
    final fr = {
      ...run,
      'team': [
        {...first, 'friendship': 3},
        {...first, 'id': 447, 'friendship': 9},
        {...first, 'id': 19, 'friendship': 4},
      ],
      'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
    };
    final friends = [
      for (final night in [null, true, false]) [for (final m in FactoryRun.winFloor(fr, data, hp: [1, 1, 0], night: night)['team'] as List) [m['id'], m['friendship']]],
    ];
    expect(norm(friends), expected['friends']);
    // A Liga: sem a Enfermeira Joy depois da primeira luta e o prêmio sem desmaios.
    final red = gameOf('Red/Blue');
    final leaders = data.bosses[red]['leaders'] as List;
    final e = leaders.indexWhere((l) => l['kind'] == 'elite');
    final champ = leaders.indexWhere((l) => l['kind'] == 'champion');
    Json fight(int step, [Json extra = const {}]) => {
          ...run, 'leg': 1, 'floor': 1 + FactoryRun.routeLength, 'boss': {'region': red, 'step': step}, 'pending': null, ...extra,
          'encounter': {'kind': 'boss', 'boss': {...Map<String, dynamic>.from(leaders[step] as Map), 'region': 'Kanto'}, 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
        };
    for (var seed = 1; seed < 60; seed++) {
      expect(FactoryRun.winFloor(fight(e, {'seed': seed}), data)['pending']['joy'], false);
    }
    expect(FactoryRun.winFloor(fight(e), data, hp: [0])['leagueFaints'], 1);
    expect(FactoryRun.winFloor(fight(champ, {'leagueFaints': 0}), data)['pending']['flawless'], FactoryRun.leagueFlawless);
    expect(FactoryRun.winFloor(fight(champ, {'leagueFaints': 1}), data)['pending']['flawless'], null);
  });

  test('rodada 14 igual ao site (test/fixtures/round14.json): desafios dos ginásios, hordas, pesca, árvores e frutas', () {
    final expected = jsonDecode(File('test/fixtures/round14.json').readAsStringSync()) as Map;
    final red = gameOf('Red/Blue');
    final step = (data.bosses[red]['leaders'] as List).indexWhere((l) => l['city'] == 'Pewter City' && l['kind'] == 'gym');
    Json gym(int seed) => FactoryRun.nextFloor({
          ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!,
          'seed': seed, 'leg': 1, 'floor': 1 + FactoryRun.routeLength, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': step},
        }, data);
    Object? norm(Object? v) => jsonDecode(jsonEncode(v));
    final puzzles = [
      for (final type in FactoryRun.gymPuzzles.keys)
        for (final seed in [3, 11])
          () {
            final r = FactoryRun.puzzleOfType(data, gym(seed), type)!;
            return [type, seed, r['pending']['puzzle'], r['seed'], FactoryRun.puzzleView(r)];
          }()
    ];
    expect(norm(puzzles), expected['puzzles']);
    // O desafio de cada líder e umas jogadas nele (as mesmas no site).
    final gyms = [
      for (final name in FactoryRun.gymChallenges.keys)
        () {
          final r = FactoryRun.puzzleOfType(data, gym(3), 'rock', name)!;
          var played = r;
          for (final i in const [-1, 0, 1, 2, 3, 1, 0, 2, 5, 4, 7, 6]) {
            played = FactoryRun.puzzleAct(played, data, i);
          }
          return [name, r['pending']['puzzle'], FactoryRun.puzzleView(r), played['pending']['puzzle'], FactoryRun.puzzleView(played)];
        }()
    ];
    expect(norm(gyms), expected['gyms']);
    // Venceu o líder: a insígnia e o TM dele; e parar a evolução (as mesmas no site).
    final redLeaders = (data.bosses[red]['leaders'] as List).cast<Map>();
    expect(redLeaders.indexWhere((l) => l['kind'] == 'gym'), expected['gymStep']);
    final gymLeaders = [for (final l in redLeaders) if (l['kind'] == 'gym') l].take(3).toList();
    final badges = [
      for (final (n, l) in gymLeaders.indexed)
        () {
          final won = FactoryRun.winFloor({
            ...gym(5), 'badges': n,
            'encounter': {'kind': 'boss', 'boss': {...l, 'region': 'Kanto'}, 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
          }, data);
          return [won['pending']['badge'], won['tms'], won['badges']];
        }()
    ];
    expect(norm(badges), expected['badges']);
    final base = gym(5);
    final evo = {
      ...base,
      'team': [{...(base['team'] as List).first as Map, 'id': 5}],
      'pending': {'levels': [{'index': 0, 'from': 15, 'to': 16, 'evolved': 5}]},
    };
    final stopped = FactoryRun.cancelEvolution(evo, 0, 4);
    expect(norm([stopped['team'][0]['id'], stopped['pending']['levels']]), expected['stopped']);
    // O Pokérus: passa para os vizinhos, some e dá o dobro de EVs (o mesmo no site).
    final first = (base['team'] as List).first as Map;
    final sick = [
      for (var k = 0; k < 12; k++)
        () {
          final won = FactoryRun.winFloor({
            ...base, 'seed': 100 + k, 'floor': 3 + k,
            'team': [first, {...first, 'id': 7, 'pokerus': {'left': 2}}, {...first, 'id': 1}],
            'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
          }, data);
          return [[for (final m in won['team'] as List) m['pokerus']], [for (final m in won['team'] as List) m['evs']], won['pending']['pokerus']];
        }()
    ];
    expect(norm(sick), expected['sick']);
    final fresh = [
      for (var k = 0; k < 400; k++)
        () {
          final x = FactoryRun.winFloor({...base, 'seed': 7, 'floor': 3 + k, 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data)['pending']['pokerus'];
          return x == null ? null : [k, x];
        }()
    ].whereType<List>().toList();
    expect(norm(fresh), expected['fresh']);
    // O ovo da Creche: o que ele leva e o que o filhote herda (o mesmo no site).
    final parentMon = {...first, 'id': 6, 'level': 36, 'ivs': {'hp': 31, 'atk': 5, 'def': 31, 'spa': 31, 'spd': 2, 'spe': 31}, 'moves': ['dragon-dance', 'flamethrower']};
    final cared = FactoryRun.takeDaycare({...base, 'team': [first], 'daycare': {'mon': parentMon, 'floor': (base['floor'] as int) - 6}}, data)!;
    final egg = (cared['eggs'] as List).first as Map;
    final born = FactoryRun.capturedMon({...base, 'pending': {'capture': {'id': egg['id'], 'level': 5, 'egg': true, 'parent': egg['parent']}}})!;
    final inherit = [
      egg,
      born['ivs'],
      FactoryRun.eggMoves(['dragon-dance', 'flamethrower', 'tackle'], [['dragon-dance', 'egg', 0], ['flamethrower', 'level-up', 38], ['scratch', 'level-up', 1]], ['scratch', 'growl']),
    ];
    expect(norm(inherit), expected['inherit']);
    // Os eventos de época: as datas e os selvagens (o mesmo no site).
    expect([for (final (m, d) in const [(10, 19), (10, 20), (11, 3), (11, 4), (12, 31), (1, 6), (1, 7), (2, 12), (2, 27), (3, 3), (7, 1)]) FactoryRun.eventOn(m, d)], expected['days']);
    final season = [
      for (final event in const ['halloween', 'natal', 'aniversario'])
        [
          for (var k = 0; k < 30; k++)
            [for (final f in FactoryRun.encounterFor(data, 20, League.seededRandom(k + 1), null, false, {'kind': 'wild', 'biome': 'grass', 'event': event})['foes'] as List) [f['id'], f['shiny'] == true ? 1 : 0]]
        ]
    ];
    expect(norm(season), expected['season']);
    // O Concurso Pokémon: as rodadas, o lugar, o prêmio e a fita (o mesmo no site).
    final contest = [
      for (final (k, cat) in const ['cool', 'cute', 'tough'].indexed)
        () {
          var r = FactoryRun.startContest({...base, 'seed': 50 + k, 'town': {'leg': 1}, 'encounter': null, 'pending': null}, 0, cat)!;
          for (final (move, type) in const [('ember', 'fire'), ('ember', 'fire'), ('tackle', 'normal')]) {
            r = FactoryRun.contestAct(r, move, type);
          }
          return [r['pending']['contest'], (r['money'] as num) - (base['money'] as num), (r['team'] as List).first['ribbons'], FactoryRun.finishContest(r)['pending']];
        }()
    ];
    expect(norm(contest), expected['contest']);
    // A missão do lendário: as pistas e o covil no mapa, seguir a pista e o covil (capturando ou não). O mesmo no site.
    Json questAt(int seed, int floor, int clues, List<int>? legends) => {
          ...FactoryRun.startRun({...FactoryRun.empty(), if (legends != null) 'legends': legends}, data, 1, 42)!,
          'seed': seed, 'floor': floor, 'leg': 1, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': 2},
          'quest': {'region': 'Kanto', 'id': legends != null ? 144 : 150, 'clues': clues},
        };
    final quest = [
      for (var k = 0; k < 52; k++)
        () {
          final r = FactoryRun.nextFloor(questAt(30 + k % 4, 3 + k ~/ 4, const [0, 2, 3, 3][k % 4], k % 4 == 3 ? [150] : null), data);
          final opts = [for (final o in (r['route']?['options'] as List?) ?? const []) o as Map];
          final at = opts.indexWhere((o) => o['kind'] == 'clue' || o['quest'] == true);
          final next = at >= 0 ? FactoryRun.chooseNode(r, data, at) : null;
          List? fight(bool captured) {
            if (next?['encounter'] == null) return null;
            final won = FactoryRun.winFloor(next!, data, captured: captured, capturedIndex: captured ? 0 : null);
            return [won['quest'], won['legends'], (won['money'] as num) - (next['money'] as num), won['pending']['quest']];
          }

          return [
            [for (final o in opts) [o['kind'], o['target'] ?? o['legend'], o['quest'] == true ? 1 : 0, o['biome']]],
            FactoryRun.legendQuest(data, r),
            next == null ? null : [next['quest'], next['pending'], next['encounter']?['quest'], ((next['encounter']?['foes'] as List?)?.firstOrNull as Map?)?['id']],
            fight(true),
            fight(false),
          ];
        }()
    ];
    expect(norm(quest), expected['quest']);
    expect(
        norm(FactoryRun.withLegends({
          'legends': [150],
          'run': {'legends': [150, 144]},
        })),
        expected['kept']);
    // O Poké Radar: a corrente, a espécie, o shiny e os IVs; e o Hidden Grotto (o mesmo no site).
    final rt = {...gym(5), 'town': null, 'floor': 3, 'route': {'floor': 3, 'biome': 'grass', 'options': [{'kind': 'trainer'}]}};
    final radar = [
      for (final (k, chain) in const [null, {'id': 16, 'n': 4}, {'id': 16, 'n': 12}, {'id': 19, 'n': 25}, {'id': 16, 'n': 40}].indexed)
        () {
          final r0 = {...rt, 'seed': 60 + k, 'keyItems': ['poke-radar'], if (chain != null) 'chain': chain};
          final opened = FactoryRun.radarPath(r0)!;
          final at = (opened['route']['options'] as List).length - 1;
          final met = FactoryRun.chooseNode(opened, data, at);
          final won = FactoryRun.winFloor(met, data, captured: true, capturedIndex: 0);
          final other = FactoryRun.chooseNode(opened, data, 0);
          return [opened['route']['options'][at], met['encounter']['foes'], met['encounter']['radar'], won['chain'], FactoryRun.capturedMon(won)!['ivs'], other['chain']];
        }()
    ];
    expect(norm(radar), expected['radar']);
    final grotto = [
      for (var k = 0; k < 50; k++)
        () {
          final r = k >= 40
              ? {...rt, 'seed': 80 + k, 'floor': 5 + k, 'route': {'floor': 5 + k, 'biome': 'forest', 'options': [{'kind': 'trainer'}, {'kind': 'grotto'}]}}
              : FactoryRun.nextFloor({...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'seed': 70 + k % 5, 'floor': 3 + k ~/ 5, 'leg': 1, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': 0}}, data);
          final opts = (r['route']?['options'] as List?) ?? const [];
          final at = opts.indexWhere((o) => o['kind'] == 'grotto');
          if (at < 0) return [r['route']?['biome'], null];
          final next = FactoryRun.chooseNode(r, data, at);
          final won = next['encounter'] != null ? FactoryRun.winFloor(next, data, captured: true, capturedIndex: 0) : null;
          final mon = won != null ? FactoryRun.capturedMon(won) : null;
          return [
            r['route']['biome'], next['grottoLeg'], next['pending'], next['encounter']?['foes'],
            mon == null ? null : [mon['ha'], mon['ivs'], FactoryRun.memberOf(won!, mon, ['tackle']).$2['ability']],
          ];
        }()
    ];
    expect(norm(grotto), expected['grotto']);
    // O Pokégear, o seguidor, a Heart Scale, o Z-Crystal do Kahuna, a bola e o diário (o mesmo no site).
    final calls = [
      for (var k = 0; k < 30; k++)
        () {
          final r0 = {...rt, 'seed': 90 + k, 'badges': 1 + k % 3, 'defeated': k % 7, 'leg': 1 + k % 4};
          final call = FactoryRun.callOf(data, r0);
          Json? opened;
          for (var floor = 1; floor < 14 && opened == null; floor++) {
            final r = FactoryRun.nextFloor({
              ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!,
              'seed': 90 + k, 'badges': 1 + k % 3, 'defeated': 3, 'floor': floor, 'leg': 1 + k % 4, 'encounter': null, 'pending': null, 'boss': {'region': red, 'step': 2},
            }, data);
            if (((r['route']?['options'] as List?) ?? const []).any((o) => o['call'] != null)) opened = r;
          }
          final at = opened == null ? -1 : (opened['route']['options'] as List).indexWhere((o) => o['call'] != null);
          final met = at >= 0 ? FactoryRun.chooseNode(opened!, data, at) : null;
          return [
            call, at, at >= 0 ? opened!['route']['options'][at] : null,
            met == null ? null : [met['encounter']['kind'], met['encounter']['call'], [for (final f in met['encounter']['foes'] as List) [f['id'], f['minIv'], f['shiny'] == true ? 1 : 0]]],
          ];
        }()
    ];
    expect(norm(calls), expected['calls']);
    final moods = [
      for (final (id, biome, hp, friendship, night) in const [(4, 'volcano', 1, 0, false), (4, 'water', 1, 0, false), (92, 'grass', 1, 0, true), (25, 'grass', 0.2, 0, false), (87, 'desert', 1, 0, false), (25, 'cave', 1, 255, false), (25, 'cave', 1, 0, false), (1, 'forest', 1, 0, false)])
        FactoryRun.followerMood(data, {...rt, 'team': [{...(rt['team'] as List).first as Map, 'id': id, 'hp': hp, 'friendship': friendship}], 'route': {...rt['route'] as Map, 'biome': biome}}, night),
    ];
    expect(norm(moods), expected['moods']);
    final luvdisc = FactoryRun.winFloor({...rt, 'route': {...rt['route'] as Map, 'biome': 'water'}, 'encounter': {'kind': 'wild', 'foes': [{'id': 370, 'level': 5, 'iv': 0, 'ev': 0}]}}, data);
    final alola = data.bosses.indexWhere((b) => b['region'] == 'Alola');
    final kahuna = (data.bosses[alola]['leaders'] as List).firstWhere((l) => l['kind'] == 'gym') as Map;
    final zWon = FactoryRun.winFloor({
      ...gym(5), 'boss': {'region': alola, 'step': (data.bosses[alola]['leaders'] as List).indexOf(kahuna)},
      'encounter': {'kind': 'boss', 'boss': {...kahuna, 'region': 'Alola'}, 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
    }, data);
    final caught = FactoryRun.capture({...rt, 'team': [(rt['team'] as List).first], 'pending': {'capture': {'id': 16, 'level': 5, 'shiny': true}, 'ball': 'great-ball'}});
    final ct = caught['team'] as List;
    final fainted = FactoryRun.winFloor({...caught, 'pending': null, 'team': [{...ct[0] as Map, 'hp': 1}, {...ct[1] as Map, 'hp': 1}], 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}}, data, hp: [0, 0.5]);
    final rs = data.bosses.indexWhere((b) => b['game'] == 'Ruby/Sapphire');
    final extras = [
      luvdisc['scales'], luvdisc['pending']['scale'], zWon['pending']['badge'], zWon['stash'], ct[1]['ball'], fainted['diary'], FactoryRun.addToHistory([], fainted, 10, '2026-01-01').first['diary'],
      for (final scales in const [1, 0])
        () {
          final r = FactoryRun.townReminder({
            ...rt, 'money': 5000, 'scales': scales, 'boss': {'region': rs, 'step': (data.bosses[rs]['leaders'] as List).indexWhere((l) => l['city'] == 'Lavaridge Town')},
            'town': {'leg': 1}, 'encounter': null, 'pending': null,
          }, data);
          return r == null ? null : [r['money'], r['scales'], r['tokens']['move-reminder']];
        }(),
    ];
    expect(norm(extras), expected['extras']);
    // O Pokémon Alfa (igual ao site).
    final alpha = [
      for (var k = 0; k < 80; k++)
        () {
          final r = {...rt, 'seed': 200 + k, 'floor': 12, 'route': {'floor': 12, 'biome': 'grass', 'options': [{'kind': 'wild'}]}};
          final next = FactoryRun.chooseNode(r, data, 0);
          final enc = next['encounter'] as Map;
          final foes = [for (final f in enc['foes'] as List) [f['id'], f['level'], f['boost'], f['minIv'], f['alpha']]];
          if (enc['alpha'] != true) return [null, foes];
          final won = FactoryRun.winFloor(next, data, captured: true, capturedIndex: 0);
          final mon = FactoryRun.capturedMon(won)!;
          return [true, foes, mon['alpha'], mon['ivs'], FactoryRun.memberOf(won, mon, ['tackle']).$2['boost'], FactoryRun.foeMember((enc['foes'] as List).first as Json, ['tackle']).$2['alpha']];
        }()
    ];
    expect(norm(alpha), expected['alpha']);
    // A Batalha de Rotação (igual ao site).
    final unova = data.bosses.indexWhere((b) => b['game'] == 'Black/White');
    final rotation = [
      for (var k = 0; k < 60; k++)
        () {
          final r = {...rt, 'seed': 300 + k, 'floor': 8 + (k % 10), 'boss': {'region': k < 50 ? unova : 0, 'step': 0}, 'route': {'floor': 8 + (k % 10), 'biome': 'grass', 'options': [{'kind': 'trainer'}]}};
          final enc = FactoryRun.chooseNode(r, data, 0)['encounter'] as Map;
          return [enc['kind'], (enc['foes'] as List).length, enc['rotation']];
        }()
    ];
    expect(norm(rotation), expected['rotation']);
    // Os reides (igual ao site).
    final galar = data.bosses.indexWhere((b) => b['game'] == 'Sword/Shield'), paldea = data.bosses.indexWhere((b) => b['game'] == 'Scarlet/Violet');
    final raid = [
      for (var k = 0; k < 6; k++)
        () {
          final node = {'kind': 'wildboss', 'raid': k.isOdd ? 'tera' : 'max', 'stars': 1 + (k % 5)};
          final r = {...rt, 'seed': 400 + k, 'floor': 20 + k, 'boss': {'region': k.isOdd ? paldea : galar, 'step': 0}, 'route': {'floor': 20 + k, 'biome': 'grass', 'options': [node]}};
          final met = FactoryRun.chooseNode(r, data, 0);
          final enc = met['encounter'] as Map;
          final won = FactoryRun.winFloor(met, data, hp: [0.5]);
          final mon = FactoryRun.capturedMon(won);
          final shards = won['teraShards'] as Map?;
          final tera = shards != null ? FactoryRun.setTera({...won, 'pending': null}, 0, '${shards.keys.first}') : null;
          return [
            enc['raid'], enc['stars'],
            [for (final f in enc['foes'] as List) [f['id'], f['level'], f['gimmick'], f['tera'], f['raidHp']]],
            FactoryRun.captureFor(met, data), FactoryRun.pendingOf(won)!['raid'], won['teraShards'],
            mon == null ? null : [mon['id'], mon['tera']],
            tera == null ? null : [FactoryRun.teamOf(tera).first['tera'], tera['teraShards']],
            met['raidLeg'],
          ];
        }()
    ];
    expect(norm(raid), expected['raid']);
    // As moedas de Gimmighoul (igual ao site).
    final coins = [
      for (var k = 0; k < 20; k++)
        () {
          final team0 = (rt['team'] as List).first as Map;
          final gim = {...team0, 'id': 999, 'level': 20, 'friendship': 0};
          final r = {...rt, 'seed': 600 + k, 'floor': 10 + k, 'gimmiCoins': k >= 15 ? FactoryRun.gimmiCoins - 1 : 0, 'team': [k.isOdd ? gim : team0], 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}};
          final won = FactoryRun.winFloor(r, data, hp: [1]);
          return [FactoryRun.pendingOf(won)!['coins'], won['gimmiCoins'], FactoryRun.teamOf(won).first['id']];
        }()
    ];
    expect(norm(coins), expected['coins']);
    // Mints, Ability Capsule e Ability Patch (igual ao site).
    const shopIds = ['adamant-mint', 'timid-mint', 'ability-capsule', 'ability-patch'];
    final items = [
      for (final id in shopIds)
        for (final twice in [0, 1])
          () {
            final r = FactoryRun.buyItem({...rt, 'money': 99999, 'pending': {'shop': shopIds}}, id, 0, data);
            final again = twice == 1 && r != null ? FactoryRun.buyItem({...r, 'pending': {'shop': shopIds}}, id, 0, data) : r;
            final m = again == null ? null : FactoryRun.teamOf(again).first;
            return [FactoryRun.shopPrice(rt, id), m == null ? null : [m['nature'], m['ab'], m['ha']]];
          }()
    ];
    expect(norm(items), expected['items']);
    // O rival com o inicial da geração dele que vence o seu (igual ao site).
    final rival = [
      for (final starter in [1, 4, 7, 25, 155, 258, 393, 495, 656, 722, 813, 909])
        for (var g = 0; g < data.bosses.length; g++)
          () {
            final leaders = (data.bosses[g]['leaders'] as List).cast<Map>();
            final step = leaders.indexWhere((l) => l['kind'] == 'rival' && l['guest'] != true);
            if (step < 0) return null;
            final r = {...rt, 'starter': starter, 'boss': {'region': g, 'step': step + 1}};
            return [FactoryRun.bossOf(data, {...r, 'boss': {'region': g, 'step': step}})['team'], FactoryRun.rivalBoss(data, r)?['team']];
          }()
    ];
    expect(norm(rival), expected['rival']);
    // Os fósseis achados e revividos (igual ao site).
    final fossil = [
      for (var k = 0; k < 60; k++)
        () {
          final r = {...rt, 'seed': 700 + k, 'floor': 10 + k, 'scene': k % 3 != 0 ? 'cave' : 'grass', 'boss': {'region': k % data.bosses.length, 'step': 0}, 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}};
          final won = FactoryRun.winFloor(r, data, hp: [1]);
          final town = {...won, 'pending': null, 'encounter': null, 'town': {'leg': 1}};
          final back = FactoryRun.reviveFossil(town, data);
          return [FactoryRun.pendingOf(won)!['fossil'], won['fossils'], FactoryRun.fossilReady(data, town), back == null ? null : [[for (final m in FactoryRun.teamOf(back)) m['id']], back['fossils'], back['revived']]];
        }()
    ];
    expect(norm(fossil), expected['fossil']);
    // Exp. Candy, itens dos selvagens (segurado, Bolsa, dinheiro, Thief) e as formas do Unown e do Vivillon (igual ao site).
    final candy = [
      for (final (k, c) in FactoryRun.expCandies.keys.indexed)
        () {
          final team0 = (rt['team'] as List).first as Map;
          final r = {...rt, 'candies': {c: 1}, 'team': [{...team0, 'level': 10 + k * 5, 'exp': (10 + k * 5) * (10 + k * 5) * (10 + k * 5)}]};
          final out = FactoryRun.eatCandy(r, data, 0, c);
          if (out == null) return null;
          final m = FactoryRun.teamOf(out).first;
          return [m['id'], m['level'], m['exp'], (out['candies'] as Map)[c]];
        }()
    ];
    expect(norm(candy), expected['candy']);
    final held = [
      for (final id in [25, 113, 35, 74, 41, 19, 12, 15, 143, 201, 666])
        for (var k = 0; k < 10; k++)
          () {
            final e = FactoryRun.wildItems({'kind': 'wild', 'foes': [{'id': id, 'level': 20, 'iv': 0, 'ev': 0}]}, {...rt, 'seed': 900 + k * 7 + id, 'floor': 10 + k}, data);
            final f = (e['foes'] as List).first as Map;
            final l = FactoryRun.wildLoot(f);
            return [f['item'], f['loot'], f['held'], l == null ? null : [l.$1, l.$2, l.$3]];
          }()
    ];
    expect(norm(held), expected['held']);
    final loot = [
      for (final it in ['nugget', 'potion', 'max-revive', 'light-ball'])
        () {
          final foe = it == 'light-ball' ? {'id': 25, 'level': 5, 'iv': 0, 'ev': 0, 'item': it, 'held': true} : {'id': 25, 'level': 5, 'iv': 0, 'ev': 0, 'loot': it};
          final team0 = (rt['team'] as List).first as Map;
          final r = {...rt, 'seed': 77, 'floor': 9, 'money': 0, 'team': [{...team0}], 'encounter': {'kind': 'wild', 'foes': [foe]}};
          final won = FactoryRun.winFloor(r, data, hp: [1], captured: true, capturedIndex: 0, stolen: [it == 'nugget' ? 'leftovers' : null]);
          return [won['money'], (won['bag'] as Map)['potion'] ?? 0, (won['bag'] as Map)['revive'] ?? 0, FactoryRun.teamOf(won).first['item'], FactoryRun.pendingOf(won)!['loot'], FactoryRun.capturedMon(won)?['item']];
        }()
    ];
    expect(norm(loot), expected['loot']);
    final forms = [
      for (var g = 0; g < data.bosses.length; g++)
        () {
          final r = {...rt, 'seed': 30 + g, 'boss': {'region': g, 'step': 0}};
          final e = FactoryRun.wildForms({'kind': 'wild', 'foes': [{'id': 201, 'level': 9}, {'id': 666, 'level': 9}, {'id': 25, 'level': 9}]}, r, data);
          final foes = (e['foes'] as List).cast<Map>();
          return [
            [for (final f in foes) f['variant']],
            [for (final m in FactoryRun.withVivillon([{'id': 666}, {'id': 666, 'variant': 'sun'}, {'id': 25}], data, r)) m['variant']],
            FactoryRun.unownLetter(foes.first['variant']),
          ];
        }()
    ];
    expect(norm(forms), expected['forms']);
    final wild = [
      for (var k = 0; k < 60; k++)
        () {
          final e = FactoryRun.encounterFor(data, 30, League.seededRandom(k + 1), null, false, {
            'kind': 'wild', 'biome': k % 3 == 0 ? 'water' : 'grass',
            if (k % 3 == 0) 'fish': k % 9 == 0 ? 0 : 2,
            if (k % 3 == 1) 'tree': k % 2 == 1 ? 'honey' : 'headbutt',
          });
          return [e['horde'] == true ? 1 : 0, [for (final f in e['foes'] as List) [f['id'], f['level'], f['shiny'] == true ? 1 : 0]]];
        }()
    ];
    expect(norm(wild), expected['wild']);
    final route = {...gym(5), 'town': null, 'floor': 3, 'route': {'floor': 3, 'biome': 'grass', 'options': [{'kind': 'trainer'}]}};
    final berry = [
      for (final seed in [5, 6, 7, 8])
        () {
          final r = FactoryRun.plantBerry({...route, 'seed': seed}, data)!;
          return [r['berry'], r['seed']];
        }()
    ];
    expect(norm(berry), expected['berry']);
  });

  test('pesca, árvores, frutas, bicicleta, balsa, hordas, fotos e os desafios dos ginásios (igual ao site)', () {
    final red = gameOf('Red/Blue');
    Json onRoute(String biome, [Json extra = const {}]) => {
          ...toCity(red, 'Pewter City'),
          'floor': 3,
          'route': {'floor': 3, 'biome': biome, 'options': [{'kind': 'wild', 'biome': biome}, {'kind': 'trainer'}]},
          ...extra,
        };
    Map last(Json r) => (r['route']['options'] as List).last as Map;
    // A cidade dá os itens-chave ao chegar.
    final cerulean = FactoryRun.nextFloor(toCity(red, 'Cerulean City', {'floor': 1 + FactoryRun.routeLength}), data);
    expect(cerulean['town']['got'], ['ss-ticket', 'bicycle']);
    expect(FactoryRun.hasKey(cerulean, 'bicycle'), isTrue);
    // Pesca.
    expect(FactoryRun.rodOf(onRoute('water')), -1);
    expect(FactoryRun.fishPath(onRoute('water'), data), isNull);
    final fishing = FactoryRun.fishPath(onRoute('water', {'keyItems': ['old-rod', 'super-rod']}), data)!;
    expect(last(fishing), {'kind': 'wild', 'biome': 'water', 'fish': 2});
    expect(FactoryRun.fishPath(fishing, data), isNull);
    // Headbutt e mel.
    expect(FactoryRun.headbuttPath(onRoute('cave')), isNull);
    final shaken = FactoryRun.headbuttPath(onRoute('forest'))!;
    expect(last(shaken), {'kind': 'wild', 'biome': 'forest', 'tree': 'headbutt'});
    expect(FactoryRun.headbuttPath(shaken), isNull);
    final honey = FactoryRun.slatherHoney(onRoute('forest'))!;
    expect(honey['honey'], {'floor': 3});
    expect(FactoryRun.honeyPath({...honey, 'floor': 3 + FactoryRun.honeyFloors - 1}), isNull);
    final licked = FactoryRun.honeyPath({...honey, 'floor': 3 + FactoryRun.honeyFloors})!;
    expect([licked['honey'], last(licked)['tree']], [null, 'honey']);
    // Frutas.
    final planted = FactoryRun.plantBerry(onRoute('grass'), data)!;
    expect(FactoryRun.berries, contains(planted['berry']['item']));
    expect(FactoryRun.harvestBerry({...planted, 'floor': 3 + FactoryRun.berryFloors - 1}), isNull);
    final picked = FactoryRun.harvestBerry({...planted, 'floor': 3 + FactoryRun.berryFloors})!;
    expect(picked['berry'], isNull);
    expect((picked['stash'] as List).where((x) => x == planted['berry']['item']).length,
        ((planted['stash'] as List?) ?? const []).where((x) => x == planted['berry']['item']).length + FactoryRun.berryYield);
    // Bicicleta.
    expect(FactoryRun.bikePath(onRoute('grass'), data), isNull);
    final rider = onRoute('grass', {'keyItems': ['bicycle']});
    final ride = FactoryRun.bikePath(rider, data)!;
    expect(last(ride), {'kind': 'bike'});
    final rode = _choose(ride, data, (ride['route']['options'] as List).length - 1);
    expect([rode['floor'], rode['pending'], rode['encounter']], [(rider['floor'] as int) + 1, {'event': {'kind': 'bike'}}, null]);
    expect(FactoryRun.bikePath({...rider, 'bike': ride['bike']}, data), isNull);
    expect(FactoryRun.bikeUses(data, toCity(red, 'Fuchsia City')), 2);
    // Balsa.
    final gymStep = (data.bosses[red]['leaders'] as List).indexWhere((l) => l['city'] == 'Vermilion City' && l['kind'] == 'gym');
    final port = FactoryRun.nextFloor(toCity(red, 'Vermilion City', {'floor': 1 + FactoryRun.routeLength + FactoryRun.forks[0], 'boss': {'region': red, 'step': gymStep}}), data);
    final ferry = (FactoryRun.routeOf(port)!['options'] as List).firstWhere((o) => o['place'] == 'ferry') as Map;
    expect(ferry, {'kind': 'dungeon', 'place': 'ferry', 'scene': 'ship', 'needs': 'ss-ticket'});
    expect([FactoryRun.nodeBlocked(port, ferry), FactoryRun.nodeBlocked({...port, 'keyItems': ['ss-ticket']}, ferry)], [true, false]);
    expect(FactoryRun.placeInfo(data, port, 'ferry').name, 'S.S. Ferry');
    final sailed = FactoryRun.winFloor({
      ...toCity(red, 'Vermilion City'), 'floor': 1 + FactoryRun.dungeonLength, 'dungeon': {'place': 'ferry', 'scene': 'ship', 'start': 2},
      'encounter': {'kind': 'dboss', 'foes': [{'id': 66, 'level': 20, 'iv': 0, 'ev': 0}]},
    }, data, hp: [1]);
    expect(FactoryRun.pendingOf(sailed)!['placeReward'], FactoryRun.ferry.prize);
    // Hordas: a captura é a do que você pegou.
    final foes = [for (var k = 0; k < 5; k++) {'id': 19, 'level': 10, 'iv': 0, 'ev': 0, if (k == 3) 'shiny': true}];
    final caught = FactoryRun.winFloor({...onRoute('grass'), 'encounter': {'kind': 'wild', 'foes': foes, 'horde': true}}, data, hp: [1], captured: true, capturedIndex: 3);
    expect(FactoryRun.pendingOf(caught)!['capture']['shiny'], true);
    // Neblina e fotos.
    expect([FactoryRun.skyFields.contains('fog'), FactoryRun.fieldTypes['fog']], [true, ['ghost']]);
    final shot = {...onRoute('grass'), 'scene': 'forest', 'pending': {'capture': {'id': 25, 'level': 9, 'shiny': true}}};
    expect(FactoryRun.photoNow(shot), {'kind': 'capture', 'id': 25, 'shiny': true});
    final one = FactoryRun.takePhoto(shot, FactoryRun.photoNow(shot))!;
    expect(one['photos'], [{'floor': 3, 'scene': 'forest', 'kind': 'capture', 'id': 25, 'shiny': true}]);
    expect(FactoryRun.takePhoto(one, FactoryRun.photoNow(one)), isNull);
    // O desafio do ginásio: uma vez por ginásio; errando perde, acertando o líder vem mais fraco e sai o prêmio.
    final step = (data.bosses[red]['leaders'] as List).indexWhere((l) => l['city'] == 'Pewter City' && l['kind'] == 'gym');
    final base = FactoryRun.nextFloor({...toCity(red, 'Pewter City'), 'floor': 1 + FactoryRun.routeLength, 'boss': {'region': red, 'step': step}}, data);
    expect(FactoryRun.gymPuzzleOf(data, base), (type: 'rock', kind: 'boulder', gym: 'Brock'));
    expect(FactoryRun.puzzleTitle('Brock'), 'As pedras do Ginásio de Pewter');
    expect(FactoryRun.startPuzzle(FactoryRun.startPuzzle(base, data)!, data), isNull);
    expect(FactoryRun.gymPuzzles.keys.toSet(), FactoryRun.superEffective.keys.toSet());
    var quiz = FactoryRun.puzzleOfType(data, base, 'fire')!;
    var wrong = quiz;
    for (var k = 0; k < 5; k++) {
      final p = wrong['pending']['puzzle'] as Map;
      wrong = FactoryRun.puzzleAct(wrong, data, ((p['qs'] as List)[p['at'] as int]['answer'] as int) + 1 & 3);
    }
    expect([wrong['pending']['puzzle']['done'], wrong['pending']['puzzle']['won']], [true, false]);
    final lost = FactoryRun.finishPuzzle(wrong);
    expect([lost['pending'], lost['money'], lost['gymEdge']], [null, base['money'], {'leg': FactoryRun.legOf(base), 'won': false}]);
    for (var k = 0; k < 5; k++) {
      final p = quiz['pending']['puzzle'] as Map;
      quiz = FactoryRun.puzzleAct(quiz, data, (p['qs'] as List)[p['at'] as int]['answer'] as int);
    }
    final won = FactoryRun.finishPuzzle(quiz);
    expect(won['money'], (base['money'] as int) + (FactoryRun.puzzleMoney * FactoryRun.priceScale(base['floor'] as int)).round());
    Json atBoss(Json r) => FactoryRun.nextFloor({...r, 'floor': 1 + FactoryRun.cityBoss}, data);
    // Perdeu: o líder fica trancado e o desafio volta (outro sorteio).
    final lockedRun = atBoss(lost);
    expect(FactoryRun.gymLocked(data, lockedRun, (lockedRun['route']['options'] as List).first as Map), isTrue);
    expect(identical(FactoryRun.chooseNode(lockedRun, data, 0), lockedRun), isTrue);
    expect(FactoryRun.startPuzzle(lockedRun, data)?['pending']?['puzzle'], isNotNull);
    // Venceu: o líder aparece, no nível de sempre (sem desconto).
    final openRun = atBoss(won);
    expect(FactoryRun.gymLocked(data, openRun, (openRun['route']['options'] as List).first as Map), isFalse);
    final fight = FactoryRun.chooseNode(openRun, data, 0)['encounter'] as Map;
    expect(fight['boss']['kind'], 'gym');
    expect(fight['edge'], isNull);
  });

  test('cada cidade tem o cenário do tipo dela: porto, metrópole, neve, vulcão, Liga... (igual ao site)', () {
    final red = gameOf('Red/Blue'), dp = gameOf('Diamond/Pearl');
    String scene(int g, String city) => FactoryRun.shownScene(toCity(g, city, {'floor': 1 + FactoryRun.routeLength}), 'city', data);
    expect([scene(red, 'Vermilion City'), scene(red, 'Saffron City'), scene(red, 'Cinnabar Island'), scene(red, 'Pewter City'), scene(red, 'Indigo Plateau'), scene(dp, 'Snowpoint City')],
        ['town-port', 'town-metro', 'town-volcano', 'town-mountain', 'town-league', 'town-snow']);
    expect(FactoryRun.shownScene(toCity(red, 'Vermilion City'), 'grass', data), 'grass');
    expect(FactoryRun.shownScene(toCity(red, 'Saffron City', {'dungeon': {'place': 'silph-co-', 'scene': 'base-rocket', 'start': 3}}), 'city', data), 'silph');
    expect(FactoryRun.shownScene(toCity(red, 'Vermilion City'), 'city'), 'city');
    for (final city in (data.routes['cities'] as Map).keys) {
      expect((data.routes['features'] as Map)[city]?['town'], isNotNull, reason: '$city');
      expect(File('assets/database/sprites/battle/town-${(data.routes['features'] as Map)[city]['town']}.webp').existsSync(), isTrue, reason: '$city');
    }
    expect([FactoryRun.inTown('town-port'), FactoryRun.isCity('town-old'), FactoryRun.isCity('grass')], [true, true, false]);
    final run = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    Set<String> weathers(String sc) => {for (var k = 0; k < 200; k++) FactoryRun.weatherOf({...run, 'seed': k + 1}, sc)};
    expect(weathers('town-snow'), contains('snow'));
    expect(weathers('town-port'), isNot(contains('snow')));
    expect(weathers('town-desert'), contains('sand'));
    final walked = FactoryRun.nextFloor(toCity(red, 'Vermilion City', {'floor': 1 + FactoryRun.routeLength}), data);
    final fight = _choose({...walked, 'route': {...walked['route'] as Map, 'options': [{'kind': 'trainer'}]}}, data, 0);
    expect(fight['encounter']['scene'], 'town-port');
  });

  test('clima único de cada rota e lugar: Lake of Rage, Mt. Moon, Snowpoint; fora deles, o clima normal (igual ao site)', () {
    final gs = gameOf('Gold/Silver'), red = gameOf('Red/Blue'), dp = gameOf('Diamond/Pearl');
    double share(bool Function(int) fn) => [for (var seed = 1; seed <= 400; seed++) if (fn(seed)) 1].length / 400;
    final lake = toCity(gs, 'Blackthorn City', {'floor': 5, 'dungeon': {'place': 'lake-of-rage', 'scene': 'swamp', 'start': 3}});
    expect(FactoryRun.climateOf(data, lake, 'lake'), {'w': [['rain', 1.0]]});
    expect(share((seed) => FactoryRun.weatherOf({...lake, 'seed': seed}, 'lake', null, data) == 'rain'), 1);
    final moon = toCity(red, 'Cerulean City', {'floor': 5, 'dungeon': {'place': 'mt--moon', 'scene': 'cave', 'start': 3}});
    expect(share((seed) => FactoryRun.fieldOf({...moon, 'seed': seed}, 'cave', data) == 'diamonds'), greaterThan(0.6));
    expect(share((seed) => FactoryRun.fieldOf({...moon, 'seed': seed}, 'cave') == 'diamonds'), lessThan(0.4));
    final snow = toCity(dp, 'Snowpoint City', {'floor': 4});
    expect(share((seed) => FactoryRun.weatherOf({...snow, 'seed': seed}, 'snow', null, data) == 'snow'), greaterThan(0.85));
    expect(share((seed) => FactoryRun.fieldOf({...snow, 'seed': seed}, 'snow', data) == 'diamonds'), greaterThan(0.4));
    // O mesmo sorteio do site.
    expect([for (var seed = 1; seed <= 12; seed++) FactoryRun.fieldOf({...snow, 'seed': seed}, 'snow', data)].join(','), 'diamonds,diamonds,,,,,diamonds,diamonds,diamonds,diamonds,,');
    expect(FactoryRun.climateOf(data, {...snow, 'floor': 1 + FactoryRun.routeLength}, 'city'), isNull);
    expect(FactoryRun.climateOf(data, snow, 'gym-ice'), isNull);
    expect(FactoryRun.climateOf(null, lake, 'lake'), isNull);
    // Em lugar fechado o clima não acontece sozinho (só por golpe ou habilidade de Pokémon).
    for (final scene in ['cave', 'icecave', 'tower', 'gym-water', 'center', 'silph', 'radio', 'seafoam', 'library', 'lab', 'dojo', 'lighthouse', 'underwater', 'base-rocket', 'museum', 'store']) {
      for (var seed = 1; seed <= 60; seed++) {
        expect(FactoryRun.weatherOf({...lake, 'seed': seed}, scene, 'winter', data), '', reason: scene);
      }
    }
    for (final scene in FactoryRun.sceneWeather.keys) {
      expect(FactoryRun.openScenes, contains(scene));
    }
    // Neve só onde é lugar de neve e areia só onde é deserto.
    for (final e in FactoryRun.sceneWeather.entries) {
      if (e.value.any((w) => w.$1 == 'snow')) expect(FactoryRun.snowScenes, contains(e.key));
      if (e.value.any((w) => w.$1 == 'sand')) expect(FactoryRun.sandScenes, contains(e.key));
    }
    for (final scene in FactoryRun.openScenes.where((s) => !FactoryRun.snowScenes.contains(s))) {
      for (var seed = 1; seed <= 80; seed++) {
        expect(FactoryRun.weatherOf({...lake, 'dungeon': null, 'seed': seed}, scene, 'winter'), isNot('snow'), reason: scene);
      }
    }
    for (final scene in ['plant', 'icecave', 'cave', 'tower', 'lab']) {
      for (var seed = 1; seed <= 200; seed++) {
        expect(FactoryRun.skyFields, isNot(contains(FactoryRun.fieldOf({...lake, 'seed': seed}, scene, data))), reason: scene);
      }
    }
    for (final e in (data.routes['features'] as Map).entries) {
      for (final c in ((e.value['climate'] as Map?) ?? const {}).values) {
        for (final f in (c['f'] as List?) ?? const []) {
          expect(FactoryRun.sceneField.values.any((t) => t.any((x) => x.$1 == f[0])), isTrue, reason: '${e.key} ${f[0]}');
        }
      }
    }
  });

  test('o clima é sorteado no primeiro andar da rota e fica até a metade dela (depois pode virar); num lugar, o dele; e atrai Pokémon diferentes (igual ao site)', () {
    final base = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'leg': 1};
    var changed = 0;
    for (var seed = 1; seed <= 120; seed++) {
      final route = {for (var k = 0; k < FactoryRun.weatherShiftAt; k++) FactoryRun.weatherOf({...base, 'seed': seed, 'floor': 1 + k}, 'water')};
      expect(route, hasLength(1), reason: 'seed $seed');
      expect({for (var k = 0; k < FactoryRun.routeLength; k++) FactoryRun.fieldOf({...base, 'seed': seed, 'floor': 1 + k}, 'forest')}, hasLength(1));
      if (FactoryRun.weatherOf({...base, 'seed': seed, 'floor': 21, 'leg': 21}, 'water') != route.first) changed++;
      final place = {
        for (var k = 0; k < FactoryRun.dungeonLength; k++)
          FactoryRun.weatherOf({...base, 'seed': seed, 'floor': 6 + k, 'dungeon': {'place': 'x', 'scene': 'swamp', 'start': 5}}, 'swamp')
      };
      expect(place, hasLength(1));
    }
    expect(changed, greaterThan(20));
    // O mesmo sorteio do site.
    expect([for (var seed = 1; seed <= 12; seed++) FactoryRun.weatherOf({...base, 'seed': seed, 'floor': 4}, 'water')].join(','), ',rain,,rain,,rain,sun,rain,,rain,,rain');
    expect(FactoryRun.weatherTypes.keys, ['rain', 'sun', 'sand', 'snow']);
    double share(String weather, List<String> types) {
      var n = 0;
      for (var seed = 1; seed <= 300; seed++) {
        final foe = (FactoryRun.encounterFor(data, 30, League.seededRandom(seed), null, false, {'kind': 'wild', 'biome': 'grass', if (weather.isNotEmpty) 'weather': weather})['foes'] as List).first;
        if (((data.speciesOf(foe['id'] as int)?.elementAtOrNull(4) as List?) ?? const []).any(types.contains)) n++;
      }
      return n / 300;
    }

    expect(share('snow', ['ice']), greaterThan(share('', ['ice']) + 0.03));
    expect(share('rain', FactoryRun.weatherTypes['rain']!), greaterThan(share('', FactoryRun.weatherTypes['rain']!) + 0.1));
    // O mesmo sorteio do site: quantos de Gelo em 300 selvagens com neve.
    expect((share('snow', ['ice']) * 300).round(), 18);
  });

  test('lendários dos lugares, Snorlax e Sudowoodo, itens-chave (igual ao site)', () {
    final red = gameOf('Red/Blue'), gs = gameOf('Gold/Silver');
    Json inPlace(int g, String city, String place, String scene, [Json extra = const {}]) =>
        toCity(g, city, {'floor': 1 + FactoryRun.dungeonLength, 'dungeon': {'place': place, 'scene': scene, 'start': 2}, ...extra});
    List optionsOf(Json r) => FactoryRun.routeOf(r)!['options'] as List;
    final plant = FactoryRun.nextFloor(inPlace(red, 'Saffron City', 'power-plant', 'plant'), data);
    expect(optionsOf(plant), [{'kind': 'wildboss', 'legend': 145, 'placeLegend': true}]);
    final fight = _choose(plant, data, 0);
    expect(fight['encounter']['foes'][0]['id'], 145);
    expect(fight['encounter']['placeLegend'], true);
    final won = FactoryRun.winFloor(fight, data, captured: true);
    expect(won['dungeon'], isNull);
    expect(FactoryRun.pendingOf(won)!['capture']['id'], 145);
    expect(FactoryRun.placeLegendOf(data, toCity(red, 'Cinnabar Island'), 'seafoam-islands'), {'id': 144});
    // (O Gyarados vermelho agora é o fim da cadeia da história em Mahogany, não o chefe do Lake of Rage.)
    expect(FactoryRun.placeLegendOf(data, toCity(gs, 'Blackthorn City'), 'lake-of-rage'), isNull);
    final victory = FactoryRun.nextFloor(toCity(red, 'Indigo Plateau', {'floor': FactoryRun.routeLength}), data);
    expect(optionsOf(victory), [{'kind': 'wildboss', 'legend': 146, 'routeLegend': true}]);
    // O Snorlax: sem a Poké Flute, só dando a volta.
    final road = toCity(red, 'Fuchsia City', {'floor': 1 + FactoryRun.forks[0]});
    final opts = optionsOf(FactoryRun.nextFloor(road, data));
    expect(opts, [{'kind': 'wildboss', 'legend': 143, 'blocker': 'poke-flute'}, {'kind': 'trainer', 'around': true}]);
    expect(FactoryRun.nodeBlocked(road, opts[0] as Map), isTrue);
    final around = _choose(FactoryRun.nextFloor(road, data), data, 1);
    expect(around['blockLeg'], FactoryRun.legOf(road));
    expect(FactoryRun.blockerOf(data, around), isNull);
    final flute = FactoryRun.nextFloor({...road, 'keyItems': ['poke-flute']}, data);
    expect(FactoryRun.nodeBlocked(flute, optionsOf(flute)[0] as Map), isFalse);
    final snorlax = _choose(flute, data, 0);
    expect(snorlax['encounter']['foes'][0]['id'], 143);
    expect(FactoryRun.winFloor(snorlax, data)['blockLeg'], FactoryRun.legOf(road));
    // Celadon: sem o Silph Scope, a Pokémon Tower fica fechada; o Rocket Hideout dá o Silph Scope e a torre, a Poké Flute.
    var celadon = FactoryRun.nextFloor(toCity(red, 'Celadon City', {'floor': 1 + FactoryRun.routeLength + FactoryRun.forks[0], 'boss': {'region': red, 'step': (data.bosses[red]['leaders'] as List).indexWhere((l) => l['city'] == 'Celadon City' && l['kind'] == 'gym')}}), data);
    Map towerOf(Json r) => optionsOf(r).firstWhere((o) => o['place'] == 'pok-mon-tower') as Map;
    expect(FactoryRun.nodeBlocked(celadon, towerOf(celadon)), isTrue);
    final dboss = {'kind': 'dboss', 'foes': [{'id': 92, 'level': 20, 'iv': 0, 'ev': 0}]};
    final hideout = FactoryRun.winFloor({...inPlace(red, 'Celadon City', 'rocket-hideout', 'base-rocket'), 'encounter': dboss}, data, hp: [1]);
    expect(FactoryRun.pendingOf(hideout)!['key'], 'silph-scope');
    expect(FactoryRun.hasKey(hideout, 'silph-scope'), isTrue);
    celadon = {...celadon, 'keyItems': ['silph-scope']};
    expect(FactoryRun.nodeBlocked(celadon, towerOf(celadon)), isFalse);
    final tower = FactoryRun.winFloor({...inPlace(red, 'Celadon City', 'pok-mon-tower', 'tower', {'keyItems': ['silph-scope']}), 'encounter': dboss}, data, hp: [1]);
    expect(FactoryRun.pendingOf(tower)!['key'], 'poke-flute');
    // A Squirt Bottle: vencendo a Whitney (ginásio de Goldenrod).
    final step = (data.bosses[gs]['leaders'] as List).indexWhere((l) => l['city'] == 'Goldenrod City' && l['kind'] == 'gym');
    final whitney = toCity(gs, 'Goldenrod City', {'floor': 1 + FactoryRun.cityBoss, 'boss': {'region': gs, 'step': step}});
    final gym = FactoryRun.winFloor(_choose(FactoryRun.nextFloor(whitney, data), data, 0), data);
    expect(FactoryRun.pendingOf(gym)!['key'], 'squirt-bottle');
    expect(FactoryRun.blockerOf(data, toCity(gs, 'Ecruteak City')), {'id': 185, 'item': 'squirt-bottle'});
    expect(FactoryRun.keyItems.keys.take(3), ['silph-scope', 'poke-flute', 'squirt-bottle']);
    // O prêmio da história: a Master Ball da Silph Co.
    final silph = FactoryRun.winFloor({...inPlace(red, 'Saffron City', 'silph-co-', 'base-rocket'), 'encounter': dboss}, data, hp: [1]);
    expect(FactoryRun.pendingOf(silph)!['placeReward'], 'master-ball');
    expect(silph['bag']['master-ball'], greaterThan(0));
  });

  test('presentes da cidade, Game Corner, Department Store e Move Deleter/Reminder (igual ao site)', () {
    final red = gameOf('Red/Blue'), gs = gameOf('Gold/Silver');
    Json inTown(int g, String city, [Json extra = const {}]) => FactoryRun.nextFloor(toCity(g, city, {'floor': 1 + FactoryRun.routeLength, ...extra}), data);
    final celadon = inTown(red, 'Celadon City', {'money': 50000});
    expect([for (final g in FactoryRun.townGifts(data, celadon)) g['id']], [133]);
    final got = FactoryRun.takeGift(celadon, data, 0)!;
    final eevee = FactoryRun.teamOf(got).last;
    expect([eevee['id'], eevee['level']], [133, max(5, FactoryRun.foeLevelAt(celadon['floor'] as int))]);
    // O mesmo sorteio do site (IVs e natureza iguais).
    expect(eevee['ivs'], {'hp': 25, 'atk': 19, 'def': 25, 'spa': 18, 'spd': 20, 'spe': 27});
    expect(FactoryRun.townGifts(data, got), isEmpty);
    expect(FactoryRun.takeGift(got, data, 0), isNull);
    final saffron = inTown(red, 'Saffron City');
    expect(FactoryRun.townGifts(data, saffron), isEmpty);
    final after = {...saffron, 'places': ['silph-co-', 'fighting-dojo']};
    expect([for (final g in FactoryRun.townGifts(data, after)) g['k']], [0, 1]);
    expect(FactoryRun.takeGift(after, data, 1, 25), isNull);
    expect(FactoryRun.teamOf(FactoryRun.takeGift(after, data, 1, 107)!).last['id'], 107);
    final violet = inTown(gs, 'Violet City');
    final egg = FactoryRun.takeGift(violet, data, 0)!;
    expect((egg['eggs'] as List).last, {'id': 175, 'left': FactoryRun.eggBattles});
    expect((egg['team'] as List).length, (violet['team'] as List).length);
    // Game Corner.
    expect(FactoryRun.cornerOf(data, celadon)!['name'], 'Rocket Game Corner');
    expect(FactoryRun.cornerOf(data, inTown(red, 'Pewter City')), isNull);
    var run = FactoryRun.buyCoins(celadon, data)!;
    expect([run['money'], run['gcCoins']], [50000 - FactoryRun.cornerPackPrice, FactoryRun.cornerPack]);
    var total = 0;
    for (var k = 0; k < 400; k++) {
      final next = FactoryRun.spinSlots(run, data) ?? FactoryRun.spinSlots(FactoryRun.buyCoins(run, data)!, data)!;
      final reels = next['slots']['reels'] as List;
      expect(reels, hasLength(3));
      if ((next['slots']['won'] as int) > 0) expect(reels.toSet(), hasLength(1));
      total += next['slots']['won'] as int;
      run = next;
    }
    expect(total, lessThan(400 * FactoryRun.cornerSpin));
    expect(total, 758);
    expect(FactoryRun.cornerPrize({...run, 'gcCoins': 0}, data, 137), isNull);
    final porygon = FactoryRun.cornerPrize({...run, 'gcCoins': 1000}, data, 137)!;
    expect(porygon['gcCoins'], 0);
    expect([...FactoryRun.teamOf(porygon), ...(porygon['pc'] as List? ?? const [])].any((m) => m?['id'] == 137), isTrue);
    final hoenn = data.bosses.indexWhere((b) => b['region'] == 'Hoenn');
    final tm = FactoryRun.cornerPrize({...inTown(hoenn, 'Mauville City'), 'gcCoins': 400}, data, 'tm:thunderbolt')!;
    expect(tm['tms']['thunderbolt'], 1);
    // Department Store.
    final store = FactoryRun.enterStore(celadon, data);
    expect(FactoryRun.pendingOf(store)!['store'], 'Celadon Department Store');
    expect(FactoryRun.pendingOf(store)!['shop'], contains('evo:moon-stone'));
    expect(FactoryRun.storeOf(data, inTown(red, 'Pewter City')), isNull);
    // Move Deleter e Reminder.
    // (Red/Blue não tem Move Deleter: ele é da 2ª geração; em FireRed/LeafGreen fica em Fuchsia.)
    expect(FactoryRun.tutorsOf(data, inTown(red, 'Fuchsia City')), isEmpty);
    final fuchsia = inTown(gameOf('FireRed/LeafGreen'), 'Fuchsia City');
    expect(FactoryRun.tutorsOf(data, fuchsia), ['deleter']);
    final mon = {...FactoryRun.teamOf(fuchsia).first, 'moves': ['scratch', 'growl', 'ember']};
    expect(FactoryRun.teamOf(FactoryRun.forgetMove({...fuchsia, 'team': [mon]}, data, 0, 1)!).first['moves'], ['scratch', 'ember']);
    expect(FactoryRun.forgetMove({...fuchsia, 'team': [{...mon, 'moves': ['scratch']}]}, data, 0, 0), isNull);
    expect(FactoryRun.townReminder(fuchsia, data), isNull);
    // O Move Reminder de graça (Blackthorn, em HeartGold/SoulSilver).
    final cinnabar = inTown(gameOf('HeartGold/SoulSilver'), 'Blackthorn City');
    final reminded = FactoryRun.townReminder(cinnabar, data)!;
    expect(reminded['tokens']['move-reminder'], ((cinnabar['tokens']['move-reminder'] as num?) ?? 0) + 1);
    expect(reminded['money'], cinnabar['money']);
    expect(FactoryRun.townReminder(reminded, data), isNull);
    final pastoria = inTown(gameOf('Diamond/Pearl'), 'Pastoria City', {'money': 99999});
    expect(FactoryRun.reminderCost(data, pastoria), greaterThan(0));
    expect(FactoryRun.townReminder(pastoria, data)!['money'], 99999 - FactoryRun.reminderCost(data, pastoria));
    final galar = data.bosses.indexWhere((b) => b['region'] == 'Galar');
    final city = '${(data.bosses[galar]['leaders'] as List).firstWhere((l) => l['city'] != null)['city']}';
    expect(FactoryRun.tutorsOf(data, inTown(galar, city)), ['deleter', 'reminder']);
  });

  test('XP inteiro para quem lutou; o banco ganha um quarto e, com o Exp. Share, a metade (igual ao site)', () {
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final first = FactoryRun.teamOf(base).first;
    final run = {
      ...base,
      'team': [first, {...first, 'id': 4}, {...first, 'id': 7, 'hp': 0.0}],
      'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 7, 'iv': 0, 'ev': 0}, {'id': 16, 'level': 7, 'iv': 0, 'ev': 0}]},
    };
    int e(int id, int lvl) => FactoryRun.expFor(data.species[id]![0] as int, 7, lvl);
    final after = FactoryRun.winFloor(run, data, fought: [[0], [0, 1]]);
    expect(FactoryRun.pendingOf(after)!['gains'], [e(19, 5) + e(16, 5), e(16, 5) + (e(19, 5) * FactoryRun.expBench).floor(), 0]);
    expect(FactoryRun.winFloor(run, data, fought: [[0], [0]])['pending']['gains'][1], (e(19, 5) * FactoryRun.expBench).floor() + (e(16, 5) * FactoryRun.expBench).floor());
    expect(FactoryRun.benchShare(run), FactoryRun.expBench);
    // Quem veio de uma troca ganha mais XP.
    final traded = FactoryRun.winFloor({...run, 'team': [{...first, 'traded': true}, {...first, 'id': 4}, {...first, 'id': 7, 'hp': 0.0}]}, data, fought: [[0], [0]]);
    expect(traded['pending']['gains'][0], (e(19, 5) * FactoryRun.tradeExp).floor() + (e(16, 5) * FactoryRun.tradeExp).floor());
    final shared = FactoryRun.buyItem({...run, 'money': 99999, 'pending': {'shop': ['exp-share']}}, 'exp-share', 0, data)!;
    expect(shared['expShare'], true);
    final half = FactoryRun.winFloor({...shared, 'encounter': run['encounter']}, data, fought: [[0], [0]]);
    expect(half['pending']['gains'][1], (e(19, 5) * FactoryRun.expShare).floor() + (e(16, 5) * FactoryRun.expShare).floor());
    expect(FactoryRun.expProgress({'level': 5, 'exp': 125}), 0);
    expect(FactoryRun.expProgress({'level': 5, 'exp': 125}, 9999), 1);
  });

  test('venceu: XP só para quem está de pé; HP continua; o capturado na batalha entra no time; shiny libera o inicial shiny', () {
    var run = FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!;
    run = {
      ...run,
      'team': [...FactoryRun.teamOf(run), {...FactoryRun.teamOf(run).first, 'id': 7}],
      'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0, 'shiny': true}]},
    };
    final after = FactoryRun.winFloor(run, data, hp: [0.4, 0], captured: true);
    expect(after['floor'], 2);
    expect(FactoryRun.pendingOf(FactoryRun.winFloor(run, data))!['capture'], isNull);
    final team = FactoryRun.teamOf(after);
    expect(team[0]['exp'], FactoryRun.expAt(5) + FactoryRun.expFor(data.species[19]![0] as int, 5, 5));
    expect(team[1]['exp'], FactoryRun.expAt(5));
    final caught = FactoryRun.capture(after);
    expect(caught['team'][2]['shiny'], true);
    expect(FactoryRun.teamOf(FactoryRun.skipCapture(after)), hasLength(2));
    final f = FactoryRun.empty();
    // Capturar normal não libera nada; qualquer shiny capturado vira inicial shiny (a primeira forma dele). Igual ao site.
    expect(identical(FactoryRun.unlockShiny(f, data, {'id': 4}), f), isTrue);
    final rattata = FactoryRun.unlockShiny(f, data, {'id': 20, 'shiny': true});
    expect([rattata['owned'], rattata['shinies']], [[19], [19]]);
    final charmander = FactoryRun.unlockShiny(f, data, {'id': 4, 'shiny': true});
    expect([charmander['owned'], charmander['shinies']], [[4], [4]]);
    expect(identical(FactoryRun.unlockShiny(charmander, data, {'id': 4, 'shiny': true}), charmander), isTrue);
    final bulba = FactoryRun.unlockShiny({...f, 'owned': [1]}, data, {'id': 2, 'shiny': true});
    expect([bulba['owned'], bulba['shinies']], [[1], [1]]);
  });

  test('itens sem limite: principal e extras (porcentagem); Bolsa fora da batalha', () {
    var run = FactoryRun.startRun(FactoryRun.empty(), data, 1, 5)!;
    run = {...run, 'money': 1000000000, 'pending': {'shop': ['leftovers', 'choice-band', 'protein', 'super-potion', 'poke-ball']}};
    run = FactoryRun.buyItem(run, 'leftovers', 0, data)!;
    run = FactoryRun.buyItem(run, 'choice-band', 0, data)!;
    run = FactoryRun.buyItem(run, 'poke-ball', 0, data)!;
    expect(run['bag']['poke-ball'], 6);
    expect(run['team'][0]['item'], 'leftovers');
    expect(FactoryRun.memberOf(run, FactoryRun.teamOf(run)[0], ['tackle']).$2['boost']['atk'], 0.05);
    final swapped = FactoryRun.setMainItem(run, 0, 0);
    expect([swapped['team'][0]['item'], swapped['team'][0]['extras']], ['choice-band', ['leftovers']]);
    for (var i = 0; i < 20; i++) {
      run = FactoryRun.buyItem(run, 'protein', 0, data)!;
    }
    final set = FactoryRun.memberOf(run, FactoryRun.teamOf(run)[0], ['tackle']).$2;
    expect(set['evs']['atk'], 252);
    expect(set['bonus']['atk'], FactoryRun.overflowPoints(run['team'][0]['ivs'] as Map, run['team'][0]['evs'] as Map, 5)['atk']);
    final hurt = {...run, 'team': [{...FactoryRun.teamOf(run)[0], 'hp': 0.3}]};
    expect(FactoryRun.applyBagItem(hurt, 'super-potion', 0)!['team'][0]['hp'], 0.8);
    expect(FactoryRun.applyBagItem(hurt, 'revive', 0), isNull);
    expect(FactoryRun.teamDown({...run, 'team': [{'hp': 0}]}), isTrue);
  });

  test('perdeu: moedas pela pontuação; moedas compram Pokémon pela força', () {
    final run = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 5)!, 'floor': 21, 'defeated': 30, 'bosses': 2};
    final f = FactoryRun.endRun({...FactoryRun.empty(), 'best': 7}, run);
    expect([f['coins'], f['best'], f['run']], [300, 20, null]);
    // Primeiro um inicial grátis (de qualquer geração); os outros se compram (1 em 4096 de vir shiny).
    expect(FactoryRun.buyPokemon({...f, 'coins': 10000}, data, 150), isNull);
    final picked = FactoryRun.claimStarter(f, data, 906);
    expect(FactoryRun.startersOf(picked, data), [906]);
    // Lendários e míticos não estão à venda (não são iniciais); os outros sim, pela força.
    expect(FactoryRun.buyPokemon({...picked, 'coins': 10000}, data, 150), isNull);
    final bought = FactoryRun.buyPokemon({...picked, 'coins': 10000}, data, 147)!;
    expect(bought['owned'], [906, 147]);
    expect(bought['shinies'], isEmpty);
    // Comprar não dá shiny (o shiny só vem capturando na corrida).
    expect(FactoryRun.shiniesOf(FactoryRun.buyPokemon({...picked, 'coins': 10000}, data, 147)!), isEmpty);
    expect(FactoryRun.startersOf(bought, data), contains(147));
  });

  test('chefe sem treinador (Mega deixa a Mega Pedra), loja nova, golpes, itens guardados e mecânicas', () {
    var run = FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!;
    run = {...run, 'floor': 25, 'encounter': {'kind': 'wildboss', 'foes': [{'id': 6, 'level': 20, 'iv': 31, 'ev': 50, 'item': 'charizardite-x', 'gimmick': 'mega', 'title': 'mega'}]}};
    var after = FactoryRun.winFloor(run, data, captured: true);
    expect(after['stash'], contains('charizardite-x'));
    expect(FactoryRun.pendingOf(after)!['capture']['id'], 6);
    expect(FactoryRun.foeMember(FactoryRun.foesOf(run).first, ['tackle']).$2['gimmick'], 'mega');
    after = {...after, 'money': 1000000, 'team': [...FactoryRun.teamOf(after), {...FactoryRun.teamOf(after).first, 'id': 133}, {...FactoryRun.teamOf(after).first, 'id': 6}],
      'pending': {'shop': ['tm:thunderbolt', 'move-tutor', 'evo:thunder-stone', 'dynamax-band', 'tera-orb']}};
    expect(FactoryRun.buyItem(after, 'evo:thunder-stone', 0, data), isNull);
    after = FactoryRun.buyItem(after, 'evo:thunder-stone', 1, data)!;
    expect(after['team'][1]['id'], 135);
    after = FactoryRun.buyItem(after, 'tm:thunderbolt', 0, data)!;
    final taught = FactoryRun.teachMove(after, 1, 'thunderbolt', ['tackle', 'growl', 'quick-attack', 'thunder-shock'], 3, 'tm')!;
    expect(taught['team'][1]['moves'], ['tackle', 'growl', 'quick-attack', 'thunderbolt']);
    expect(FactoryRun.memberOf(taught, FactoryRun.teamOf(taught)[1], ['tackle']).$2['moves'], ['tackle', 'growl', 'quick-attack', 'thunderbolt']);
    after = FactoryRun.buyItem(FactoryRun.buyItem(after, 'dynamax-band', 0, data)!, 'tera-orb', 0, data)!;
    expect(FactoryRun.buyItem(after, 'dynamax-band', 0, data), isNull);
    after = FactoryRun.equipFromStash(after, 0, 2);
    expect(FactoryRun.gimmicksOf(data, after, FactoryRun.teamOf(after)[2]), ['mega', 'dmax', 'tera']);
    expect(FactoryRun.memberOf(after, FactoryRun.teamOf(after)[2], ['ember'], data).$2['gimmick'], 'mega');
    for (final region in {for (final b in data.bosses) '${b['region']}'}) {
      expect(FactoryRun.storyLine(data, region, 'intro').length, greaterThan(20));
    }
  });

  test('golpes pelo nível, iguais ao site; golpes fortes esperam um nível compatível', () {
    expect(FactoryRun.movesAt(pokemon[4]!['moves'] as List, 5, ['fire'], moves), ['scratch', 'growl']);
    final golem = FactoryRun.movesAt(pokemon[76]!['moves'] as List, 9, ['rock', 'ground'], moves);
    expect(golem, isNot(contains('explosion')));
    expect(golem, isNot(contains('rollout')));
  });

  test('na batalha: passa do nível 100, os bônus somam, o HP continua e o selvagem fica sem bolsa', () async {
    final start = FactoryRun.startRun(FactoryRun.empty(), data, 4, 7)!;
    final strong = {...FactoryRun.teamOf(start)[0], 'level': 150, 'extras': ['choice-scarf', 'choice-scarf'], 'hp': 0.5};
    final run = {...start, 'team': [strong, {...strong, 'hp': 0}], 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}};
    final moveList = FactoryRun.movesAt(pokemon[4]!['moves'] as List, 150, ['fire'], moves);
    final plain = {...strong, 'extras': <String>[], 'hp': 1};
    final mons = await TurnBattleSetup.mons([
      for (final i in FactoryRun.battleOrder(run)) FactoryRun.memberOf(run, FactoryRun.teamOf(run)[i], moveList),
      FactoryRun.memberOf(run, plain, moveList),
    ], (row) => '${row['name']}');
    expect(mons[0].level, 150);
    final foes = await TurnBattleSetup.mons([for (final f in FactoryRun.foesOf(run)) FactoryRun.foeMember(f, const ['tackle'])], (row) => '${row['name']}');
    final battle = TurnBattle([mons[0], mons[1]], foes, League.seededRandom(1), startBags: FactoryRun.bagsFor(run), healPct: true);
    final reference = TurnBattle([mons[2]], foes, League.seededRandom(1));
    expect(battle.bags[1].values.every((n) => n == 0), isTrue);
    expect(battle.bags[0]['potion'], 4);
    // No motor: +10% de Velocidade (2 extras), metade do HP e o segundo continua desmaiado.
    expect(battle.teams[0][0].spe, (reference.teams[0][0].spe * 1.1).floor());
    expect(battle.teams[0][0].hp, (battle.teams[0][0].maxHp / 2).ceil());
    expect(battle.teams[0][1].hp, 0);
    battle.dispose();
    reference.dispose();
  });

  test('o Golisopod selvagem foge ao cair abaixo da metade do HP (Emergency Exit); no treinador, não (igual ao site)', () async {
    Future<List> play(bool wildExit) async {
      final mons = await TurnBattleSetup.mons([
        FactoryRun.foeMember({'id': 151, 'level': 50, 'iv': 31, 'ev': 0}, const ['seismic-toss']),
        FactoryRun.foeMember({'id': 768, 'level': 25, 'iv': 31, 'ev': 0}, const ['harden']),
      ], (row) => '${row['name']}');
      final b = TurnBattle([mons[0]], [mons[1]], League.seededRandom(7))..wildExit = wildExit;
      final keys = [...b.start(), ...b.playTurn((a, d, s, c, [p, w = '']) => null, move: 0)].map((e) => e.key).toList();
      final out = [keys.contains('wildExit'), b.fled, b.winner, b.active(1).hp > 0];
      b.dispose();
      return out;
    }
    expect(await play(true), [true, true, 0, true]);
    expect(await play(false), [false, false, null, true]);
  });

  test('mapa: cidades, caminhos (sempre uma batalha), bioma, treinador forte, Poké Mart, Centro e eventos; bolas antigas vão para a Bolsa', () {
    final kanto = data.bosses.firstWhere((b) => b['game'] == 'Red/Blue');
    final brock = (kanto['leaders'] as List).firstWhere((l) => l['name'] == 'Brock');
    expect(brock['city'], 'Pewter City');
    Map<String, dynamic> at(int floor, [int seed = 3]) => {...FactoryRun.startRun(FactoryRun.empty(), data, 4, seed)!, 'floor': floor};
    var state = 5;
    double rand() {
      final (v, s) = FactoryRun.nextRandom(state);
      state = s;
      return v;
    }

    // Até o ginásio (Brock): o caminho só se divide nas bifurcações; o líder só na cidade dele.
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final leaders = data.bosses[red]['leaders'] as List;
    Map<String, dynamic> on(int floor, int step, [int leg = 1]) => {...at(floor), 'leg': leg, 'boss': {'region': red, 'step': step}};
    double Function() seq(List<double> v) {
      var i = 0;
      return () => v[i++ % v.length];
    }

    for (var pos = 0; pos < FactoryRun.routeLength; pos++) {
      final options = FactoryRun.routeOptions(on(11 + pos, 1, 11), data, rand)['options'] as List;
      // Na última bifurcação, a entrada do lugar no caminho (Viridian Forest, a caminho de Pewter City).
      // Todo andar tem 3 eventos com raridade (o rival de surpresa é um caminho só; no último, o chefe). Igual ao site.
      expect(options, hasLength(pos == FactoryRun.routeLength - 1 || (options.first as Map)['kind'] == 'rival' ? 1 : pos == FactoryRun.forks[2] ? 4 : 3));
      for (final o in options) {
        expect(FactoryRun.rarities, contains(FactoryRun.rarityOf(o as Map)));
      }
    }
    // O 10º andar da rota é o chefe dela; o líder fica no último andar da cidade.
    expect(FactoryRun.routeOptions(on(FactoryRun.routeLength, 1), data, rand)['options'], [{'kind': 'dboss'}]);
    expect(FactoryRun.routeOptions(on(1 + FactoryRun.cityBoss, 1), data, rand)['options'], [{'kind': 'boss'}]);
    // O lugar raro: às vezes na última bifurcação; dentro, só selvagens e, no fim, o lendário do lugar; vencer deixa uma
    // Master Ball. Igual ao site.
    final rare = (FactoryRun.routeOptions(on(1 + FactoryRun.forks[2], 1), data, () => 0.01)['options'] as List)
        .firstWhere((o) => FactoryRun.rarePlaces.containsKey(o['place'])) as Map;
    final inside = {...on(20, 1), 'dungeon': {'place': rare['place'], 'scene': rare['scene'], 'start': 11}};
    expect((FactoryRun.routeOptions({...inside, 'floor': 13}, data, rand)['options'] as List).every((o) => o['kind'] != 'trainer' && o['kind'] != 'ace'), isTrue);
    final end = (FactoryRun.routeOptions(inside, data, rand)['options'] as List).first as Map;
    expect(end['kind'], 'wildboss');
    expect(end['rare'], isTrue);
    expect(FactoryRun.rarePlaces[rare['place']]!.legends, contains(end['legend']));
    final rareWon = FactoryRun.winFloor({
      ...inside, 'team': FactoryRun.teamOf(at(20)), 'bag': {...(at(20)['bag'] as Map), 'master-ball': 0},
      'encounter': {'kind': 'wildboss', 'foes': [{'id': end['legend'], 'level': 30, 'iv': 31, 'ev': 0}]},
    }, data);
    expect((rareWon['bag'] as Map)['master-ball'], 1);
    expect(rareWon['dungeon'], isNull);
    // O rival: em qualquer andar da rota; no último, sempre. Liga: a Elite dos Quatro e o Campeão em sequência.
    expect(FactoryRun.routeOptions(on(3, 0), data, seq([0.1, 0.5]))['options'], [{'kind': 'boss'}]);
    expect((FactoryRun.routeOptions(on(1, 0), data, seq([0.9, 0.5]))['options'] as List).first['kind'], isNot('boss'));
    expect(FactoryRun.routeOptions(on(FactoryRun.cityBoss, 0), data, seq([0.9, 0.5]))['options'], [{'kind': 'boss'}]);
    final first = leaders.indexWhere((l) => l['kind'] == 'elite');
    expect((FactoryRun.routeOptions(on(5, first), data, seq([0.1, 0.5]))['options'] as List).first['kind'], isNot('boss'));
    for (var step = first + 1; step < leaders.length; step++) {
      expect(FactoryRun.routeOptions(on(12, step, 12), data, seq([0.5]))['options'], [{'kind': 'boss'}]);
    }
    expect(FactoryRun.routeCities(data, on(12, first + 1, 12)), (from: 'Indigo Plateau', to: 'Indigo Plateau'));
    // Selvagem: só quem vive no lugar (o habitat dele, dos locais de encontro dos jogos).
    var local = 0;
    for (var i = 0; i < 100; i++) {
      final water = FactoryRun.encounterFor(data, 20, rand, null, false, {'kind': 'wild', 'biome': 'water'});
      if ((data.species[water['foes'][0]['id']]![6] as List).contains('water')) local++;
    }
    expect(local, 100);
    final cave = {...at(20), 'encounter': {'kind': 'wild', 'biome': 'cave', 'foes': [{'id': 74, 'level': 20}]}};
    expect(FactoryRun.captureFor(cave, data), {'rates': [255], 'dusk': true, 'dex': 1});
    final ace = FactoryRun.encounterFor(data, 30, rand, null, false, {'kind': 'ace'});
    final won = FactoryRun.winFloor({...at(30), 'encounter': {...ace, 'reward': 'ultra-ball'}}, data);
    expect(won['bag']['ultra-ball'], 1);
    final base = {...at(4), 'team': [{...FactoryRun.teamOf(at(4)).first, 'hp': 0}]};
    final center = _choose({...base, 'route': {'floor': 4, 'options': [{'kind': 'center'}]}}, data, 0);
    expect([center['floor'], center['team'][0]['hp']], [5, 1]);
    final mart = _choose({...base, 'route': {'floor': 4, 'options': [{'kind': 'mart'}]}}, data, 0);
    expect((FactoryRun.pendingOf(mart)!['shop'] as List).length, greaterThanOrEqualTo(10));
    final old = FactoryRun.of({'factory': {'run': {...at(3), 'balls': 7}}});
    expect([old['run']['balls'], old['run']['bag']['poke-ball']], [null, 12]);
  });

  test('na batalha: a bola só no selvagem; a Master Ball captura e acaba a batalha (igual ao site)', () async {
    final hit = TurnBattleSetup.hitter(await DamageData.load());
    Map<String, dynamic> set(List<String> moves) => {'level': 50, 'moves': moves};
    final a = await TurnBattleSetup.mons([(25, set(['thunderbolt']))], (row) => '${row['name']}');
    final b = await TurnBattleSetup.mons([(150, set(['psychic']))], (row) => '${row['name']}');
    final wild = TurnBattle(a, b, League.seededRandom(3), startBags: [{'master-ball': 1}, null], capture: {'rates': [3], 'dusk': false});
    addTearDown(wild.dispose);
    wild.start();
    expect(wild.canUseItem(0, 'master-ball', 0), isTrue);
    expect(wild.canUseItem(0, 'poke-ball', 0), isFalse);
    final events = wild.playTurn(hit, item: 'master-ball', target: wild.activeIndex[1]);
    expect([wild.captured, wild.winner, wild.bags[0]['master-ball']], [0, 0, 0]);
    final ball = events.firstWhere((e) => e.t == 'ball');
    expect([ball.slug, ball.value, ball.index], ['master-ball', 3, 1]);
    expect(events.any((e) => e.key == 'caught'), isTrue);
    final c = await TurnBattleSetup.mons([(150, set(['psychic']))], (row) => '${row['name']}');
    final trainer = TurnBattle(await TurnBattleSetup.mons([(25, set(['thunderbolt']))], (row) => '${row['name']}'), c, League.seededRandom(3), startBags: [{'master-ball': 1}, null]);
    addTearDown(trainer.dispose);
    expect(trainer.canUseItem(0, 'master-ball', 0), isFalse);
  });

  test('evoluídos só a partir do nível em que evoluem: abaixo dele, a forma anterior (igual ao site)', () {
    expect([FactoryRun.minLevelOf(data, 252), FactoryRun.minLevelOf(data, 253), FactoryRun.minLevelOf(data, 254)], [1, 16, 36]);
    expect([FactoryRun.devolve(data, 254, 2), FactoryRun.devolve(data, 254, 20), FactoryRun.devolve(data, 254, 40)], [252, 253, 254]);
    expect(FactoryRun.minLevelOf(data, 26), 25);
    var state = 8;
    double rand() {
      final (v, s) = FactoryRun.nextRandom(state);
      state = s;
      return v;
    }

    for (var floor = 1; floor <= 30; floor++) {
      for (final node in [{'kind': 'wild', 'biome': 'forest'}, {'kind': 'trainer'}, {'kind': 'ace'}]) {
        for (final f in FactoryRun.encounterFor(data, floor, rand, null, false, node)['foes'] as List) {
          expect(f['level'] as int, greaterThanOrEqualTo(FactoryRun.minLevelOf(data, f['id'] as int)));
        }
      }
      for (final f in FactoryRun.encounterFor(data, floor, rand, null, true)['foes'] as List) {
        expect(f['level'] as int, greaterThanOrEqualTo(FactoryRun.minLevelOf(data, f['id'] as int)));
      }
    }
  });

  test('história: rival com o inicial da geração dele que vence o seu, lendário da região, missão da rota e escolhas (igual ao site)', () {
    expect(FactoryRun.starterLine(data, 1), [1, 2, 3]);
    // O inicial oficial do rival no jogo (o Blue com o Squirtle): a geração de onde sai o inicial dele.
    expect(((data.bosses.firstWhere((b) => b['game'] == 'Red/Blue')['leaders'] as List).firstWhere((l) => l['kind'] == 'rival')['team'] as List), contains(7));
    // Depois do Campeão, o pós-jogo (o Red no Mt. Silver): não é o rival, então não aparece de surpresa (igual ao site).
    final hgss = data.bosses.indexWhere((b) => b['game'] == 'HeartGold/SoulSilver');
    final leaders = data.bosses[hgss]['leaders'] as List;
    expect([leaders.last['name'], leaders.last['guest']], ['Red', true]);
    expect(FactoryRun.rivalBoss(data, {'boss': {'region': hgss, 'step': leaders.length}})!['name'], 'Silver');
    // Jessie e James: fora da ordem fixa (de surpresa na rota, por sorteio), juntos (em dupla), com a marca no encontro (igual ao site).
    final rb = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final jj = FactoryRun.rocketBoss(data, {'boss': {'region': rb, 'step': 0}})!;
    expect([jj['name'], jj['trainer'], jj['pair'], jj['guest']], ['Jessie e James', 'sd-teamrocket', true, true]);
    final enc = FactoryRun.encounterFor(data, 20, () => 0.5, jj);
    expect([enc['pair'], enc['boss']['guest']], [true, true]);
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    expect(base['starter'], 1);
    expect(FactoryRun.regionLegends[data.bosses[base['boss']['region'] as int]['region']], contains(FactoryRun.regionLegend(data, base)));
    expect(['defeat', 'catch'], contains(base['mission']['kind']));
    expect(base['mission']['leg'], 1);
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    Json step(String kind) => {'region': red, 'step': (data.bosses[red]['leaders'] as List).indexWhere((l) => l['kind'] == kind)};
    expect(
        FactoryRun.newMission({...base, 'boss': step('villain'), 'dungeon': {'place': 'base', 'scene': 'base-rocket', 'start': 1}}, data, () => 0.5)['kind'],
        'grunts');
    final rival = _choose({
      ...base,
      'boss': step('rival'),
      'floor': 9,
      'route': {'floor': 9, 'biome': 'grass', 'options': [{'kind': 'boss'}]},
    }, data, 0);
    // O rival leva o inicial que vence o seu (como nos jogos): com o Bulbasaur, o Blue vem com o Charmander.
    expect((rival['encounter']['foes'] as List).any((f) => [4, 5, 6].contains(f['id'])), isTrue);
    expect((rival['encounter']['foes'] as List).any((f) => [7, 8, 9].contains(f['id'])), isFalse);
    // Sempre um inicial da geração dele: com o Squirtle, o Bulbasaur; com o Pikachu, não o Squirtle (fraco contra ele),
    // o Bulbasaur; com o Geodude (Pedra/Terra), o Squirtle (empata com o Bulbasaur: fica o oficial); com o Rattata, o oficial.
    List vs(int starter) => [
          for (final f in _choose({...base, 'starter': starter, 'boss': step('rival'), 'floor': 9, 'route': {'floor': 9, 'biome': 'grass', 'options': [{'kind': 'boss'}]}}, data, 0)['encounter']['foes'] as List) f['id']
        ];
    expect([vs(7), vs(25), vs(74), vs(19)], [[1], [1], [7], [7]]);
    final run = {
      ...base,
      'money': 0,
      'mission': {'leg': 1, 'kind': 'defeat', 'type': 'normal', 'need': 3, 'done': 2},
      'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
    };
    final won = FactoryRun.winFloor(run, data, bag: {'potion': 1});
    expect(won['mission']['done'], 3);
    expect(won['pending']['mission']['money'] as int, greaterThanOrEqualTo(FactoryRun.missionMoney));
    expect(won['money'] as int, greaterThanOrEqualTo(won['pending']['mission']['money'] as int));
    expect(FactoryRun.winFloor({...run, 'mission': {...run['mission'] as Map, 'type': 'fire'}}, data)['mission']['done'], 2);
    final at = {...base, 'money': 1000, 'floor': 4, 'scene': 'grass'};
    Json help(Json r) => {...r, 'pending': {'choice': {'kind': 'help', 'cost': 100}}};
    expect(FactoryRun.resolveChoice(help(at), data, false)['pending']['event']['kind'], 'declined');
    final helped = FactoryRun.resolveChoice(help(at), data, true);
    expect(helped['money'], 900);
    expect(helped['pending']['event']['kind'], 'helped');
    expect(FactoryRun.resolveChoice(help({...at, 'money': 10}), data, true)['money'], 10);
    expect(FactoryRun.resolveChoice({...at, 'hms': ['flash'], 'pending': {'choice': {'kind': 'secret'}}}, data, true)['pending']['event']['kind'], 'secretFound');
    final follow = FactoryRun.resolveChoice({...at, 'pending': {'choice': {'kind': 'follow'}}}, data, true);
    expect(follow['floor'], 3);
    expect(follow['encounter']['kind'], 'wild');
    expect(data.species[follow['encounter']['foes'][0]['id']]![5] as num, lessThanOrEqualTo(75));
  });

  test('lendário que foge, surto do dia e Dowsing Machine (igual ao site)', () {
    double Function() same(double v) => () => v;
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    // O lendário que foge: o da região (pela semente); só a partir de roamFloor; anda pela região a cada andar.
    final region = data.bosses[base['boss']['region'] as int]['region'];
    final id = FactoryRun.roamerId(base, data);
    expect(FactoryRun.regionRoamers[region] ?? FactoryRun.roamers, contains(id));
    expect(FactoryRun.roamerNode({...base, 'floor': FactoryRun.roamFloor - 1}, data), isNull);
    expect(FactoryRun.roamTurns, 1);
    final floors = [for (var f = 0; f < 300; f++) {...base, 'floor': FactoryRun.roamFloor + f}];
    final seen = floors.where((r) => FactoryRun.roamerNode(r, data) != null).toList();
    expect(seen.length, greaterThan(30));
    expect(seen.length, lessThan(100));
    final at = seen.first;
    expect(FactoryRun.roamerNode(at, data), {'kind': 'wildboss', 'legend': id, 'roam': true});
    expect(FactoryRun.roamerSeen(data, at)!['here'], true);
    // Com o HP que ficou; derrubado ou capturado, não volta (nesta região).
    expect(FactoryRun.roamerNode({...at, 'roamer': {'id': id, 'region': region, 'hp': 0.4}}, data)!['roamHp'], 0.4);
    expect(FactoryRun.roamerNode({...at, 'roamer': {'id': id, 'region': region, 'done': 'caught'}}, data), isNull);
    expect(FactoryRun.roamerNode({...at, 'roamer': {'id': 1, 'region': 'Outra', 'done': 'caught'}}, data), isNotNull);
    final enc = FactoryRun.encounterFor(data, 30, same(0.5), null, true, {'kind': 'wildboss', 'legend': 245, 'roam': true, 'roamHp': 0.4});
    final foe = (enc['foes'] as List).first as Map;
    expect([foe['id'], foe['roam'], foe['hpRatio']], [245, true, 0.4]);
    expect(FactoryRun.foeMember(Map<String, dynamic>.from(foe), ['surf']).$2['hpRatio'], 0.4);
    // Fugiu: não conta como derrotado; o HP dele fica guardado.
    final fight = {...at, 'encounter': enc};
    final fled = FactoryRun.winFloor(fight, data, fled: true, foeHp: 0.35);
    expect(fled['roamer'], {'id': 245, 'region': region, 'hp': 0.35});
    expect(fled['pending']['fled'], 245);
    expect(fled['defeated'], fight['defeated']);
    expect(fled['pending']['money'], 0);
    expect(FactoryRun.winFloor(fight, data)['roamer'], {'id': 245, 'region': region, 'done': 'fainted'});
    expect(FactoryRun.winFloor(fight, data, captured: true)['roamer'], {'id': 245, 'region': region, 'done': 'caught'});
    // O surto do dia: a mesma espécie o dia todo, outra no outro dia; só uma forma básica que vive em algum lugar.
    final today = FactoryRun.outbreakOf(data, 20400)!;
    expect(FactoryRun.outbreakOf(data, 20400), today);
    expect(FactoryRun.outbreakOf(data, null), isNull);
    expect({for (var d = 0; d < 10; d++) FactoryRun.outbreakOf(data, 20400 + d)}.length, greaterThan(5));
    final home = (data.species[today]![6] as List).first;
    Object? wild(double v, [bool burst = true]) =>
        ((FactoryRun.encounterFor(data, 5, same(v), null, false, {'kind': 'wild', 'biome': home, if (burst) 'outbreak': today})['foes'] as List).first as Map)['id'];
    expect(wild(0.1), today);
    expect(wild(0.95), wild(0.95, false));
    // As formas do meio fracas que só existem tarde (Pikachu, Marowak...) aparecem logo que podem existir.
    var r0 = 7;
    double lcg() {
      r0 = (r0 * 1103515245 + 12345) & 0xFFFFFFFF;
      return r0 / 4294967296;
    }

    final got = <int>{};
    for (var k = 0; k < 4000; k++) {
      for (final f in FactoryRun.encounterFor(data, 46 + k % 20, lcg, null, false, {'kind': 'wild', 'biome': ['grass', 'forest', 'cave'][k % 3]})['foes'] as List) {
        got.add((f['id'] as num).toInt());
      }
    }
    expect(got.containsAll([25, 105]), isTrue);
    // A Dowsing Machine: às vezes um caminho com batalha tem um item escondido; vencendo, o item fica.
    ({Json r, int k, String item})? hidden;
    for (var f = 2; f < 400 && hidden == null; f++) {
      final r = FactoryRun.nextFloor({...base, 'seed': f, 'floor': 2 + f % 8, 'leg': 1}, data);
      final options = (r['route']?['options'] as List?) ?? const [];
      final k = options.indexWhere((o) => o['hidden'] != null);
      if (k >= 0) hidden = (r: r, k: k, item: '${options[k]['hidden']}');
    }
    expect(hidden, isNotNull);
    expect(FactoryRun.dowseItems, contains(hidden!.item));
    final picked = _choose(hidden.r, data, hidden.k);
    expect(picked['dowsed'], hidden.item);
    final won = FactoryRun.winFloor(picked, data);
    expect(won['pending']['dowsed'], hidden.item);
    expect(won['dowsed'], isNull);
    int count(Json r) => ((r['bag'] as Map)[hidden!.item] as num? ?? 0).toInt() + (((r['tokens'] as Map?)?[hidden.item] as num?) ?? 0).toInt();
    expect(count(won), greaterThanOrEqualTo(count(picked) + 1));
  });

  test('jogabilidade: MOs pelas insígnias, Pokédex da corrida, Creche com ovo, revanche do Campeão (igual ao site)', () {
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    expect(FactoryRun.hmBadges, {1: 'cut', 2: 'flash', 3: 'surf', 4: 'rock-smash', 5: 'dive', 6: 'strength', 7: 'waterfall'});
    final sea = {
      ...base,
      'route': {
        'floor': 2,
        'biome': 'water',
        'options': [{'kind': 'wild', 'biome': 'underwater'}, {'kind': 'trainer'}],
      },
    };
    final dive = (sea['route'] as Map)['options'][0] as Map;
    expect(FactoryRun.nodeBlocked(sea, dive), isTrue);
    expect(identical(_choose(sea, data, 0), sea), isTrue);
    expect(FactoryRun.blindPick(sea), 1);
    expect(FactoryRun.hmNeeded(sea, dive), 'dive');
    expect(FactoryRun.nodeBlocked({...sea, 'hms': ['surf']}, dive), isTrue);
    expect(FactoryRun.nodeBlocked({...sea, 'hms': ['dive']}, dive), isFalse);
    // O mar pede Surf; o fundo do mar, Dive.
    expect(FactoryRun.hmNeeded(base, {'kind': 'dungeon', 'place': 'sea', 'scene': 'water'}), 'surf');
    expect(FactoryRun.hmNeeded({...base, 'hms': ['surf']}, {'kind': 'dungeon', 'place': 'sea', 'scene': 'water'}), isNull);
    expect(FactoryRun.hmNeeded({...base, 'hms': ['surf']}, {'kind': 'dungeon', 'place': 'deep', 'scene': 'underwater'}), 'dive');
    expect(FactoryRun.hmNeeded(base, {'kind': 'trainer'}), isNull);
    // Não precisa da insígnia: basta um Pokémon do time que saiba o golpe.
    final diver = {
      ...sea,
      'team': [...sea['team'] as List, {...(sea['team'] as List)[0] as Map, 'moves': ['tackle', 'dive']}],
    };
    expect(FactoryRun.nodeBlocked(diver, dive), isFalse);
    expect(FactoryRun.hasHm({...base, 'team': [{...(base['team'] as List)[0] as Map, 'moves': ['surf']}]}, 'surf'), isTrue);
    expect(FactoryRun.cutPath(sea), isNull);
    final cut = FactoryRun.cutPath({...sea, 'hms': ['cut']})!;
    expect((cut['route']['options'] as List).last, {'kind': 'wild', 'biome': 'water', 'rare': true, 'cut': true});
    expect(FactoryRun.cutPath(cut), isNull);
    // Rock Smash e Strength: uma vez por rota, só nos lugares de pedra; com o golpe no time já vale.
    final cave = {
      ...base,
      'route': {
        'floor': 2,
        'biome': 'cave',
        'options': [{'kind': 'wild', 'biome': 'cave'}, {'kind': 'trainer'}],
      },
    };
    expect(FactoryRun.smashPath(cave), isNull);
    expect(FactoryRun.smashPath({...sea, 'hms': ['rock-smash']}), isNull);
    final smashed = FactoryRun.smashPath({...cave, 'hms': ['rock-smash']})!;
    expect((smashed['route']['options'] as List).last, {'kind': 'wild', 'biome': 'cave', 'rare': true, 'smash': true});
    expect(FactoryRun.smashPath(smashed), isNull);
    final pusher = {...cave, 'team': [{...(cave['team'] as List)[0] as Map, 'moves': ['strength']}]};
    final pushed = FactoryRun.strengthPath(pusher)!;
    expect((pushed['route']['options'] as List).last, {'kind': 'ace', 'strength': true});
    expect(FactoryRun.strengthPath(pushed), isNull);
    expect(FactoryRun.strengthPath({...pusher, 'route': {...pusher['route'] as Map, 'biome': 'grass'}}), isNull);
    expect(_choose(pushed, data, (pushed['route']['options'] as List).length - 1)['encounter']['kind'], 'ace');
    // Waterfall: a gruta da cachoeira pede Waterfall.
    const fallNode = {'kind': 'dungeon', 'place': 'waterfall', 'scene': 'waterfall'};
    expect(FactoryRun.hmNeeded({...base, 'hms': ['surf']}, fallNode), 'waterfall');
    expect(FactoryRun.hmNeeded({...base, 'hms': ['waterfall']}, fallNode), isNull);
    // O clima mais forte: muita chuva no mar e areia no deserto.
    final many = [for (var f = 0; f < 400; f++) {...base, 'seed': f + 1}];
    double share(String scene, String w) => many.where((r) => FactoryRun.weatherOf(r, scene) == w).length / many.length;
    expect(share('water', 'rain'), greaterThan(0.45));
    expect(share('desert', 'sand'), greaterThan(0.5));
    expect(share('cave', 'rain'), 0);
    // Dentro das cavernas e grutas não chove (nem neva, nem faz sol).
    for (final scene in ['cave', 'seacave', 'waterfall', 'icecave', 'lavacave', 'poisoncave', 'crystal']) {
      expect(many.every((r) => FactoryRun.weatherOf(r, scene, 'winter') == ''), isTrue, reason: scene);
    }
    expect(FactoryRun.dexOf(base), [1]);
    final four = {...base, 'dex': [1, 2, 3, 4]};
    expect(FactoryRun.dexRewardFor(four, 4), isNull);
    expect(FactoryRun.dexRewardFor(four, 19), FactoryRun.dexRewards[0]);
    final caught = FactoryRun.capture({...four, 'money': 0, 'pending': {'capture': {'id': 19, 'level': 5}}});
    expect(caught['dex'], [1, 2, 3, 4, 19]);
    expect(caught['money'], FactoryRun.dexRewards[0]['money']);
    final item = '${FactoryRun.dexRewards[0]['item']}';
    expect(caught['bag'][item], ((base['bag'][item] as num?) ?? 0) + (FactoryRun.dexRewards[0]['count'] as int));
    final first = FactoryRun.teamOf(base).first;
    final two = {...base, 'team': [first, {...first, 'id': 19, 'level': 10}]};
    expect(FactoryRun.leaveDaycare(base, 0), isNull);
    final left = FactoryRun.leaveDaycare(two, 1)!;
    expect((left['team'] as List).length, 1);
    final back = FactoryRun.takeDaycare({...left, 'floor': (left['floor'] as int) + FactoryRun.daycareEgg}, data)!;
    expect(FactoryRun.teamOf(back)[1]['level'], 10 + FactoryRun.daycareEgg);
    // O ovo vai junto e choca depois de eggBattles vitórias (a captura da luta passa na frente).
    expect([for (final e in back['eggs'] as List) [e['id'], e['left'], (e['parent'] as Map)['id']]], [[19, FactoryRun.eggBattles, 19]]);
    expect(back['pending'], left['pending']);
    var walk = back;
    for (var k = 0; k < FactoryRun.eggBattles; k++) {
      walk = FactoryRun.winFloor({...walk, 'pending': null, 'encounter': {'kind': 'trainer', 'foes': [{'id': 16, 'level': 3}]}}, data,
          captured: false);
      expect(walk['pending']['capture'], k < FactoryRun.eggBattles - 1 ? isNull : allOf(containsPair('id', 19), containsPair('level', 5), containsPair('egg', true)));
    }
    expect(walk['eggs'], isEmpty);
    // O ovo ocupa uma vaga: com 5 Pokémon e um ovo, o time está cheio (o capturado só entra trocando alguém).
    final five = {...back, 'team': [for (var k = 0; k < 5; k++) first], 'pending': {'capture': {'id': 16, 'level': 3}}};
    expect(FactoryRun.teamRoom(five), 5);
    expect(identical(FactoryRun.capture(five), five), isTrue);
    expect((FactoryRun.teamOf(FactoryRun.capture(five, 0))[0])['id'], 16);
    final egg = FactoryRun.capture(walk);
    expect((FactoryRun.teamOf(egg)[2]['ivs'] as Map).values.cast<int>().reduce(min), greaterThanOrEqualTo(FactoryRun.eggIvs));
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final re = {...base, 'rematch': {'region': red}};
    expect(FactoryRun.rematchBoss(data, re)['kind'], 'champion');
    final fight = _choose({
      ...re,
      'route': {'floor': 2, 'biome': 'grass', 'options': [{'kind': 'rematch'}]},
    }, data, 0);
    expect(fight['encounter']['kind'], 'rematch');
    expect(fight['encounter']['boss']['kind'], 'champion');
    final won = FactoryRun.winFloor(fight, data);
    expect(won['rematch'], isNull);
    expect(won['rematches'], 1);
    expect(won['boss'], fight['boss']);
  });

  test('lugares novos, noite e estações (pelo relógio) e os efeitos novos (igual ao site)', () {
    for (final b in ['ruins', 'flowers', 'plant', 'crystal', 'dunes', 'bamboo', 'temple']) {
      expect(FactoryRun.biomeIds, contains(b));
      expect(data.species.values.any((s) => (s[6] as List).contains(b)), isTrue);
    }
    expect(FactoryRun.clockOf(DateTime(2026, 1, 10, 21)), (night: true, dusk: false, season: 'spring', day: 20463));
    expect(FactoryRun.clockOf(DateTime(2026, 4, 10, 12)), (night: false, dusk: false, season: 'winter', day: 20553));
    expect(FactoryRun.clockOf(DateTime(2026, 10, 13, 5)), (night: true, dusk: false, season: 'summer', day: 20739));
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final floors = [for (var k = 0; k < 40; k++) {...base, 'floor': k + 1}];
    expect(floors.any((r) => FactoryRun.weatherOf(r, 'grass', 'winter') == 'snow'), isFalse);
    expect(floors.any((r) => FactoryRun.weatherOf(r, 'grass', 'summer') == 'snow'), isFalse);
    expect([for (var k = 0; k < 40; k++) FactoryRun.fieldOf({...base, 'seed': k + 1}, 'flowers')], contains('spores'));
    int ghosts(bool night) {
      var n = 0;
      for (var seed = 1; seed <= 60; seed++) {
        final run = {
          ...FactoryRun.startRun(FactoryRun.empty(), data, 1, seed)!,
          'floor': 40,
          'route': {'floor': 40, 'biome': 'grass', 'options': [{'kind': 'trainer'}]},
        };
        final out = _choose(run, data, 0, night ? (night: true, dusk: false, season: 'spring', day: null) : null);
        n += ((out['encounter'] as Map?)?['foes'] as List? ?? const []).where((f) => ((data.species[f['id']] ?? data.formSpecies[f['id']])?[4] as List? ?? const []).any((t) => t == 'ghost' || t == 'dark')).length;
      }
      return n;
    }

    expect(ghosts(true), greaterThan(ghosts(false)));
  });

  test('as batalhas da corrida tocam o tema de batalha da região, como num ginásio (igual ao site)', () {
    for (var i = 0; i < data.bosses.length; i++) {
      final track = FactoryRun.battleMusic(data, {'boss': {'region': i}});
      expect(track, 'map_${'${data.bosses[i]['region']}'.toLowerCase()}');
      expect(File('assets/database/sounds/music/$track.ogg').existsSync(), isTrue, reason: track);
    }
    expect(FactoryRun.battleMusic(data, null), 'map_kanto');
  });

  test('a música do mapa de cada região (o arquivo existe; igual ao site)', () {
    expect(FactoryRun.mapMusic(data, null), isNull);
    for (var i = 0; i < data.bosses.length; i++) {
      final track = FactoryRun.mapMusic(data, {'boss': {'region': i}})!;
      expect(track, 'map_${'${data.bosses[i]['region']}'.toLowerCase()}');
      expect(File('assets/database/sounds/music/$track.ogg').existsSync(), isTrue, reason: track);
    }
  });

  test('árvore de melhorias (igual ao site)', () {
    final f = {...FactoryRun.empty(), 'coins': 99999};
    expect(FactoryRun.upgradeNeeds(f, 'level'), isEmpty);
    expect(FactoryRun.upgradeNeeds(f, 'ivs'), [
      {'kind': 'up', 'id': 'level', 'level': 2},
      {'kind': 'best', 'floor': 8},
    ]);
    expect(FactoryRun.buyUpgrade(f, 'ivs'), isNull);
    var g = FactoryRun.buyUpgrade(f, 'level')!;
    expect(FactoryRun.upgradeNeeds(g, 'level'), [{'kind': 'best', 'floor': 3}]);
    g = FactoryRun.buyUpgrade({...g, 'best': 3}, 'level')!;
    expect(FactoryRun.buyUpgrade({...g, 'best': 7}, 'ivs'), isNull);
    expect(FactoryRun.buyUpgrade({...g, 'best': 8}, 'ivs')!['upgrades']['ivs'], 1);
    expect(FactoryRun.upgradeNeeds({...g, 'best': 99, 'upgrades': {'reroll': 1}}, 'cards'), [{'kind': 'owned', 'count': 8}]);
    expect([for (final b in FactoryRun.upgradeBranches) ...b.$3]..sort(), FactoryRun.upgrades.keys.toList()..sort());
  });

  test('tirar o item equipado (igual ao site)', () {
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final first = FactoryRun.teamOf(base).first;
    final run = {
      ...base,
      'team': [
        {...first, 'item': 'leftovers', 'extras': ['life-orb']},
        {...first, 'item': null, 'extras': <String>[]},
      ],
      'stash': <String>[],
    };
    final off = FactoryRun.unequipItem(run, 0);
    expect(FactoryRun.teamOf(off)[0]['item'], isNull);
    expect(off['stash'], ['leftovers']);
    final extra = FactoryRun.unequipItem(off, 0, 0);
    expect(FactoryRun.teamOf(extra)[0]['extras'], isEmpty);
    expect(extra['stash'], ['leftovers', 'life-orb']);
    expect(FactoryRun.teamOf(FactoryRun.equipFromStash(extra, 0, 1))[1]['item'], 'leftovers');
    expect(identical(FactoryRun.unequipItem(run, 1), run), isTrue);
  });

  test('batalhas duplas a partir do andar doubleFloor, com 2 de pé (igual ao site)', () {
    Map<String, dynamic> run(int floor, bool pair, double hp) => {'floor': floor, 'encounter': {'pair': pair}, 'team': [{'hp': 1}, {'hp': hp}]};
    expect(FactoryRun.isDoubleBattle(run(FactoryRun.doubleFloor, true, 0.5)), isTrue);
    expect(FactoryRun.isDoubleBattle(run(FactoryRun.doubleFloor - 1, true, 0.5)), isFalse);
    expect(FactoryRun.isDoubleBattle(run(FactoryRun.doubleFloor, false, 0.5)), isFalse);
    expect(FactoryRun.isDoubleBattle(run(FactoryRun.doubleFloor, true, 0)), isFalse);
  });

  test('rota (10 andares, chefe no último) → cidade (10 andares, líder no último); só lugares de cidade, dá para entrar em mais de um (igual ao site)', () {
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final erika = (data.bosses[red]['leaders'] as List).indexWhere((l) => l['name'] == 'Erika');
    final start = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'leg': 1, 'boss': {'region': red, 'step': erika}};
    const r = FactoryRun.routeLength, f = FactoryRun.forks;
    var run = FactoryRun.nextFloor({...start, 'floor': 1 + r}, data);
    expect(FactoryRun.townHub(data, run), isTrue);
    expect(FactoryRun.routeOf(run)!['town'], isTrue);
    expect(FactoryRun.routeOf(run)!['biome'], 'city');
    expect(FactoryRun.pendingOf(FactoryRun.townShop(run))!['shop'], run['town']['shop']);
    expect(FactoryRun.teamOf(FactoryRun.townCenter({...run, 'team': [for (final m in FactoryRun.teamOf(run)) {...m, 'hp': 0}]})).every((m) => m['hp'] == 1), isTrue);
    run = FactoryRun.nextFloor({...run, 'floor': 1 + r + f[0]}, data);
    List places(Json run) => [for (final o in FactoryRun.routeOf(run)!['options'] as List) if (o['kind'] == 'dungeon') o['place']];
    expect(places(run), ['rocket-hideout', 'pok-mon-tower']);
    final options = FactoryRun.routeOf(run)!['options'] as List;
    run = _choose(run, data, options.indexWhere((o) => o['place'] == 'rocket-hideout'));
    expect(FactoryRun.townHub(data, run), isFalse);
    expect(FactoryRun.routeOf(run)!['biome'], 'base-rocket');
    run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + FactoryRun.dungeonLength - 1}, data);
    expect(FactoryRun.routeOf(run)!['options'], [{'kind': 'dboss'}]);
    run = FactoryRun.nextFloor(FactoryRun.winFloor(_choose(run, data, 0), data), data);
    expect(FactoryRun.routePos(run), r + f[0]);
    expect((FactoryRun.routeOf(run)!['options'] as List).any((o) => o['kind'] == 'dungeon'), isFalse);
    run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + f[1] - f[0]}, data);
    expect(places(run), ['pok-mon-tower']);
    run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + FactoryRun.cityBoss - r - f[1]}, data);
    expect(FactoryRun.routePos(run), FactoryRun.cityBoss);
    expect(FactoryRun.routeOf(run)!['options'], [{'kind': 'boss'}]);
    final won = FactoryRun.winFloor(_choose(run, data, 0), data);
    expect(won['leg'], won['floor']);
    expect(won.containsKey('places'), isFalse);
    expect(won.containsKey('detour'), isFalse);
  });

  test('a água em ordem: praia → mar → fundo do mar → caverna aquática; vencendo, segue ou volta (igual ao site)', () {
    expect(FactoryRun.waterNext('beach'), (id: 'sea', name: 'Mar', scene: 'water'));
    expect(FactoryRun.waterNext('water')!.id, 'deep');
    expect(FactoryRun.waterNext('underwater'), (id: 'seacave', name: 'Caverna aquática', scene: 'seacave'));
    expect(FactoryRun.waterNext('seacave'), isNull);
    // Até onde a água vai depende da rota: só o mar, até o fundo (Dive) ou até a caverna aquática.
    expect(FactoryRun.waterNext('beach', 0), isNull);
    expect(FactoryRun.waterNext('water', 1), isNull);
    expect(FactoryRun.waterNext('underwater', 2), isNull);
    {
      // Com o mapa de verdade, perto de Olivine City só há o mar: vencido o chefe dele, volta para a rota.
      final gs = data.bosses.indexWhere((b) => b['game'] == 'Gold/Silver');
      final at = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'leg': 1, 'boss': {'region': gs, 'step': (data.bosses[gs]['leaders'] as List).indexWhere((l) => l['name'] == 'Jasmine')}, 'hms': ['surf', 'dive', 'waterfall']};
      expect(FactoryRun.waterReach(data, at), 1);
      expect(FactoryRun.hasWaterfall(data, at), isFalse);
      var sea = FactoryRun.nextFloor({...at, 'floor': 1 + FactoryRun.forks[1]}, data);
      sea = _choose(sea, data, (FactoryRun.routeOf(sea)!['options'] as List).indexWhere((o) => o['kind'] == 'dungeon'));
      sea = FactoryRun.nextFloor({...sea, 'floor': (sea['floor'] as int) + FactoryRun.dungeonLength - 1}, data);
      sea = FactoryRun.winFloor(_choose(sea, data, 0), data);
      expect(sea['dungeon'], isNull);
    }
    // O resto do teste usa um mapa em que a rota de Olivine tem a água inteira e a cachoeira.
    final raw = jsonDecode(File('assets/database/factory.json').readAsStringSync()) as Map<String, dynamic>;
    ((raw['routes'] as Map)['features'] as Map)['Olivine City'] = {'water': 'cave', 'fall': true};
    final full = FactoryData.parse(raw);
    final gs = full.bosses.indexWhere((b) => b['game'] == 'Gold/Silver');
    final jasmine = (full.bosses[gs]['leaders'] as List).indexWhere((l) => l['name'] == 'Jasmine');
    final start = {...FactoryRun.startRun(FactoryRun.empty(), full, 4, 3)!, 'leg': 1, 'boss': {'region': gs, 'step': jasmine}, 'hms': ['surf', 'dive', 'waterfall']};
    const f = FactoryRun.forks;
    var run = FactoryRun.nextFloor({...start, 'floor': 1 + f[1]}, full);
    expect(FactoryRun.routeOf(run)!['biome'], 'beach');
    final options = FactoryRun.routeOf(run)!['options'] as List;
    final k = options.indexWhere((o) => o['kind'] == 'dungeon');
    expect(options[k], {'kind': 'dungeon', 'place': 'sea', 'scene': 'water'});
    expect(FactoryRun.nodeBlocked({...run, 'hms': []}, options[k] as Map), isTrue);
    run = _choose(run, full, k);
    run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + FactoryRun.dungeonLength - 1}, full);
    run = FactoryRun.nextFloor(FactoryRun.winFloor(_choose(run, full, 0), full), full);
    expect(FactoryRun.routeOf(run)!['options'], [
      {'kind': 'dungeon', 'place': 'deep', 'scene': 'underwater', 'deeper': true},
      {'kind': 'dungeon', 'place': 'waterfall', 'scene': 'waterfall', 'deeper': true},
      {'kind': 'leave'},
    ]);
    final fallOption = (FactoryRun.routeOf(run)!['options'] as List)[1] as Map;
    expect(FactoryRun.nodeBlocked(run, fallOption), isFalse);
    expect(FactoryRun.nodeBlocked({...run, 'hms': ['surf', 'dive']}, fallOption), isTrue);
    // A gruta da cachoeira: 10 andares de selvagens e um chefe forte.
    var fall = _choose(run, full, 1);
    expect(FactoryRun.routeOf(fall)!['biome'], 'waterfall');
    expect(FactoryRun.placeInfo(full, fall, 'waterfall').name, 'Gruta da cachoeira');
    expect((FactoryRun.routeOf(fall)!['options'] as List).every((o) => o['kind'] == 'wild'), isTrue);
    fall = FactoryRun.nextFloor({...fall, 'floor': (fall['floor'] as int) + FactoryRun.dungeonLength - 1}, full);
    expect(FactoryRun.routeOf(fall)!['options'], [{'kind': 'wildboss', 'area': true}]);
    run = _choose(run, full, 0);
    expect(run['dungeon']['entry'], 1 + f[1]);
    run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + FactoryRun.dungeonLength - 1}, full);
    run = FactoryRun.nextFloor(FactoryRun.winFloor(_choose(run, full, 0), full), full);
    run = _choose(run, full, 1);
    expect(run['dungeon'], isNull);
    expect(FactoryRun.routePos(run), f[1]);
    expect(FactoryRun.townHub(full, run), isFalse);
    expect(run['places'], ['sea', 'deep']);
  });

  test('rota de mar: começa pela praia e vira mar; o fundo do mar é opcional; as cavernas combinam com o lugar (igual ao site)', () {
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    int step(int region, String name) => (data.bosses[region]['leaders'] as List).indexWhere((l) => l['name'] == name);
    Json at(int floor, String name) => {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'leg': 1, 'floor': floor, 'boss': {'region': red, 'step': step(red, name)}, 'hms': ['surf']};
    expect(FactoryRun.routeBiome(data, at(1, 'Blaine')), 'beach');
    expect(FactoryRun.routeBiome(data, at(FactoryRun.shore, 'Blaine')), 'beach');
    expect(FactoryRun.routeBiome(data, at(1 + FactoryRun.shore, 'Blaine')), 'water');
    const f = FactoryRun.forks;
    expect((FactoryRun.routeOf(FactoryRun.nextFloor(at(1 + f[1], 'Blaine'), data))!['options'] as List).any((o) => o['place'] == 'sea'), isFalse);
    // Em Kanto não há Dive: o fundo do mar não aparece. Em Hoenn, na rota até Mossdeep City, aparece.
    expect((FactoryRun.routeOf(FactoryRun.nextFloor(at(1 + f[2], 'Blaine'), data))!['options'] as List).any((o) => o['place'] == 'deep'), isFalse);
    final hoenn = data.bosses.indexWhere((b) => b['region'] == 'Hoenn');
    final tate = {...at(1 + f[2], 'Blaine'), 'boss': {'region': hoenn, 'step': (data.bosses[hoenn]['leaders'] as List).indexWhere((l) => l['city'] == 'Mossdeep City')}};
    expect(FactoryRun.routeOf(FactoryRun.nextFloor(tate, data))!['options'], contains(equals({'kind': 'dungeon', 'place': 'deep', 'scene': 'underwater'})));
    final sinnoh = data.bosses.indexWhere((b) => b['game'] == 'Diamond/Pearl');
    final wake = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'boss': {'region': sinnoh, 'step': step(sinnoh, 'Wake')}};
    expect(FactoryRun.routeInfo(data, wake)!.side, (id: 'ruin-maniac-cave', name: 'Ruin Maniac Cave', scene: 'poisoncave'));
    expect(FactoryRun.routeInfo(data, at(1, 'Blaine'))!.side!.scene, 'icecave');
    expect(FactoryRun.routeInfo(data, at(1, 'Brock'))!.side!.scene, 'forest');
    expect(FactoryRun.caveOf['volcano'], 'lavacave');
  });

  test('lugar sem treinadores: só selvagens e o chefe é um selvagem forte, capturável (igual ao site)', () {
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final start = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'leg': 1, 'boss': {'region': red, 'step': 1}, 'dungeon': {'place': 'seacave', 'scene': 'seacave', 'start': 30}};
    for (var k = 0; k < 30; k++) {
      final o = (FactoryRun.routeOptions({...start, 'floor': 31 + k % 8}, data, () => (k % 10) / 10)['options'] as List).first;
      expect(['wild', 'event'], contains(o['kind']));
    }
    var run = FactoryRun.nextFloor({...start, 'floor': 39}, data);
    expect(FactoryRun.routeOf(run)!['options'], [{'kind': 'wildboss', 'area': true}]);
    run = _choose(run, data, 0);
    expect(run['encounter']['kind'], 'wildboss');
    expect(run['encounter']['area'], true);
    expect(((run['encounter']['foes'] as List).first as Map)['iv'], greaterThanOrEqualTo(31));
    expect(['mega', 'dmax', 'tera', 'z'], contains(((run['encounter']['foes'] as List).first as Map)['gimmick']));
    final won = FactoryRun.winFloor(run, data, captured: true);
    expect(won['dungeon'], isNull);
    expect(won['pending']['capture'], isNotNull);
  });

  test('chefes dos lugares usam Mega (a pedra dele), Gigantamax ou Tera (igual ao site)', () {
    expect(FactoryRun.bossGimmick(data, {'id': 6}, () => 0.99), containsPair('item', 'charizardite-y'));
    expect(FactoryRun.bossGimmick(data, {'id': 6}, () => 0.99)['gimmick'], 'mega');
    expect(FactoryRun.bossGimmick(data, {'id': 12}, () => 0), {'id': 12, 'gimmick': 'dmax'});
    expect(FactoryRun.bossGimmick(data, {'id': 16}, () => 0.99), {'id': 16, 'gimmick': 'tera', 'tera': 'fairy'});
    final set = FactoryRun.foeMember({'id': 16, 'level': 30, 'iv': 31, 'gimmick': 'tera', 'tera': 'fairy'}, ['tackle']).$2;
    expect(set['tera'], 'fairy');
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    // A partir de dbossGimmickFloor, o mais forte usa a mecânica; antes, nada disso, só 2 Pokémon e no nível do andar + 1 (igual ao site).
    final start = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'floor': FactoryRun.dbossGimmickFloor, 'leg': 3, 'boss': {'region': red, 'step': 3}};
    final run = _choose({...start, 'route': {'options': [{'kind': 'dboss'}], 'biome': 'grass'}}, data, 0);
    expect(run['encounter']['kind'], 'dboss');
    expect(['mega', 'dmax', 'tera', 'z'], contains(((run['encounter']['foes'] as List).last as Map)['gimmick']));
    final early = _choose({...start, 'floor': 9, 'leg': 1, 'route': {'options': [{'kind': 'dboss'}], 'biome': 'grass'}}, data, 0);
    final earlyFoes = (early['encounter']['foes'] as List).cast<Map>();
    expect(earlyFoes.length, lessThanOrEqualTo(2));
    expect(earlyFoes.any((f) => f['gimmick'] != null), isFalse);
    expect(earlyFoes.map((f) => f['level'] as int).reduce(max), lessThanOrEqualTo(11));
  });

  test('o rival no começo (antes do andar 10) vem com um Pokémon só, sem IVs e EVs a mais (igual ao site)', () {
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final run = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'floor': 5, 'boss': {'region': red, 'step': 0}};
    final foes = FactoryRun.encounterFor(data, 5, () => 0.5, FactoryRun.rivalBoss(data, run))['foes'] as List;
    expect(foes, hasLength(1));
    expect(foes.first['iv'], lessThan(31));
    expect(FactoryRun.rivalFloor, greaterThanOrEqualTo(10));
  });

  test('itens da árvore: cada tipo de chefe deixa o seu e ele destrava os ramos dele (igual ao site)', () {
    final base = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    Map<String, dynamic> foe([Map<String, dynamic> extra = const {}]) => {'id': 19, 'level': 3, 'iv': 0, 'ev': 0, ...extra};
    Map<String, int> drops(String kind, List foes) => FactoryRun.piecesFor(data, {'encounter': {'kind': kind, 'foes': foes}});
    expect(drops('boss', [foe()]), isEmpty);
    expect(drops('dboss', [foe(), foe({'gimmick': 'mega'})]), {'key-stone': 1});
    expect(drops('dboss', [foe({'gimmick': 'z'})]), {'sparkling-stone': 1});
    expect(drops('wildboss', [foe({'gimmick': 'dmax'})]), {'comet-shard': 1});
    expect(drops('dboss', [foe({'gimmick': 'tera'})]), {'comet-shard': 1});
    expect(drops('wildboss', [{'id': 150, 'level': 50, 'iv': 31, 'ev': 0, 'title': 'legend'}]), {'relic-crown': 1});
    final won = FactoryRun.winFloor({...base, 'encounter': {'kind': 'dboss', 'foes': [foe({'gimmick': 'mega'})]}}, data);
    expect([(won['pieces'] as Map)['key-stone'], FactoryRun.pendingOf(won)!['pieces']], [1, {'key-stone': 1}]);
    final over = FactoryRun.endRun({...FactoryRun.empty(), 'pieces': {'key-stone': 2}}, {...won, 'pieces': {'key-stone': 1, 'relic-crown': 2}});
    expect(over['pieces'], {'key-stone': 3, 'sparkling-stone': 0, 'comet-shard': 0, 'relic-crown': 2});
    expect([for (final id in ['atk~1', 'dmax', 'level', 'potions~1', 'map', 'money', 'shiny~1']) FactoryRun.pieceOf(id)],
        ['key-stone', 'key-stone', 'sparkling-stone', 'sparkling-stone', 'comet-shard', 'comet-shard', 'relic-crown']);
    final f = {...FactoryRun.empty(), 'coins': 99999, 'best': 999, 'upgrades': {'atk': 1}};
    expect(FactoryRun.upgradeNeeds(f, 'atk~1'), contains(equals({'kind': 'pieces', 'item': 'key-stone', 'count': 1})));
    expect(FactoryRun.buyUpgrade({...f, 'pieces': {'relic-crown': 5}}, 'atk~1'), isNull);
    expect((FactoryRun.buyUpgrade({...f, 'pieces': {'key-stone': 1}}, 'atk~1')!['pieces'] as Map)['key-stone'], 0);
    expect([
      FactoryRun.upgradePieces(f, 'atk'),
      FactoryRun.upgradePieces({...f, 'upgrades': {'atk': 2}}, 'atk'),
      FactoryRun.upgradePieces({...f, 'upgrades': {'atk': 3}}, 'atk'),
    ], [0, 1, 2]);
    expect(FactoryRun.normalizeOwned({...FactoryRun.empty(), 'best': 31}, data)['pieces'], {'key-stone': 3, 'sparkling-stone': 3, 'comet-shard': 3, 'relic-crown': 3});
    expect(FactoryRun.normalizeOwned({...FactoryRun.empty(), 'best': 31, 'pieces': {'key-stone': 0}}, data)['pieces'], {'key-stone': 0});
    expect({for (final r in [0.1, 0.9]) FactoryRun.bossGimmick(data, foe({'id': 20}), () => r)['gimmick']}, {'z', 'tera'});
  });

  test('evoluções especiais: Shedinja na vaga, Sylveon com golpe de Fada, pedras da Eevee, troca sem pular estágio (igual ao site)', () {
    Json base() => {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}};
    final first = FactoryRun.teamOf(base()).first;
    final nincada = {...first, 'id': 290, 'level': 19, 'exp': FactoryRun.expAt(20) - 1};
    final won = FactoryRun.winFloor({...base(), 'floor': 40, 'team': [nincada]}, data);
    expect([for (final m in FactoryRun.teamOf(won)) m['id']], [291, 292]);
    expect(FactoryRun.pendingOf(won)!['shed'], true);
    final full = FactoryRun.winFloor({...base(), 'floor': 40, 'team': [nincada, for (var i = 1; i < FactoryRun.maxTeam; i++) {...first, 'hp': 1}]}, data);
    expect([for (final m in FactoryRun.teamOf(full)) m['id']].contains(292), isFalse);
    expect(FactoryRun.pendingOf(full)!['shed'], isNull);
    final eevee = {...first, 'id': 133, 'friendship': FactoryRun.friendEvolve - 1, 'moves': ['tackle', 'baby-doll-eyes']};
    expect(FactoryRun.teamOf(FactoryRun.winFloor({...base(), 'team': [eevee]}, data)).first['id'], 700);
    expect(FactoryRun.canEvolveWith(data, {'id': 133}, 'leaf-stone'), [470]);
    expect(FactoryRun.canEvolveWith(data, {'id': 133}, 'ice-stone'), [471]);
    expect(data.evolutions[489], isNull);
    expect(data.evolutions[625]!.first[1] as int, greaterThan(data.evolutions[624]!.first[1] as int));
    expect(FactoryRun.levelTo({...first, 'id': 111}, 42, data, () => 0).$1['id'], 112);
  });

  test('resumo da corrida: capturas, quem caiu, o time e o MVP (igual ao site)', () {
    final first = FactoryRun.teamOf(FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!).first;
    final run = {
      ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'nuzlocke': true, 'fallen': 2, 'defeated': 9, 'badges': 1, 'dex': [1, 16, 19],
      'team': [{...first, 'id': 1, 'level': 12, 'xpRun': 50}, {...first, 'id': 16, 'level': 14, 'xpRun': 900, 'shiny': true}],
    };
    final sum = FactoryRun.runSummary(run);
    expect(sum['captures'], 2);
    expect(sum['fallen'], 2);
    expect(sum['mvp'], [16, 14, 1]);
    expect(sum['team'], [[1, 12, 0], [16, 14, 1]]);
    expect((FactoryRun.endRun(FactoryRun.empty(), {...run, 'floor': 8})['last'] as Map)['summary'], sum);
  });

  test('ideias: amizade (Eevee de dia e à noite), Pickup, Synchronize e Nuzlocke (igual ao site)', () {
    Json base([int seed = 42]) => {
          ...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!,
          'seed': seed,
          'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]},
        };
    final first = FactoryRun.teamOf(base()).first;
    final eevee = {...base(), 'team': [{...first, 'id': 133, 'friendship': FactoryRun.friendEvolve - 1}]};
    expect(FactoryRun.teamOf(FactoryRun.winFloor(eevee, data)).first['id'], 196);
    expect(FactoryRun.teamOf(FactoryRun.winFloor(eevee, data, night: true)).first['id'], 197);
    expect(FactoryRun.levelTo({...first, 'id': 133}, 40, data, () => 0).$1['id'], 133);
    // Evoluções especiais: Inkay com a tela virada, Pancham com um Sombrio no time, Farfetch'd de Galar com 3 críticos.
    final m = {...first, 'friendship': 0};
    expect(FactoryRun.levelTo({...m, 'id': 686, 'level': 29}, 40, data, () => 0).$1['id'], 686);
    expect(FactoryRun.levelTo({...m, 'id': 674, 'level': 31}, 40, data, () => 0).$1['id'], 674);
    expect(FactoryRun.levelTo({...m, 'id': 10166, 'level': 24}, 40, data, () => 0).$1['id'], 10166);
    final inkay = {...base(), 'team': [{...m, 'id': 686, 'level': 30}]};
    expect(FactoryRun.flipWaiting(data, inkay), isTrue);
    // O Inkay no nível evolui na próxima vitória (a tela só avisa para virar o aparelho). Igual ao site.
    expect(FactoryRun.teamOf(FactoryRun.winFloor(inkay, data)).first['id'], 687);
    final flipped = FactoryRun.winFloor(FactoryRun.flipScreen(inkay), data);
    expect([FactoryRun.teamOf(flipped).first['id'], flipped['flip']], [687, null]);
    expect((FactoryRun.pendingOf(flipped)!['levels'] as List).any((l) => l['evolved'] == 687), isTrue);
    expect(FactoryRun.flipWaiting(data, {...base(), 'team': [{...m, 'id': 686, 'level': 29}]}), isFalse);
    expect(FactoryRun.teamOf(FactoryRun.winFloor({...base(), 'team': [{...m, 'id': 674, 'level': 32}, {...m, 'id': 19}]}, data)).first['id'], 674);
    expect(FactoryRun.teamOf(FactoryRun.winFloor({...base(), 'team': [{...m, 'id': 674, 'level': 32}, {...m, 'id': 197}]}, data)).first['id'], 675);
    final farfetchd = {...base(), 'team': [{...m, 'id': 10166, 'level': 10}]};
    expect(FactoryRun.teamOf(FactoryRun.winFloor(farfetchd, data, crits: [2])).first['id'], 10166);
    expect(FactoryRun.teamOf(FactoryRun.winFloor(farfetchd, data, crits: [FactoryRun.critEvolve])).first['id'], 865);
    // Pokémon-Amie (teste): o Poké Puff dá amizade, um por andar. Igual ao site.
    final amieRun = {...base(), 'encounter': null, 'team': [{...first, 'friendship': 3}, {...first, 'hp': 0}]};
    final fed = FactoryRun.feedPuff(amieRun, 0)!;
    expect([FactoryRun.teamOf(fed)[0]['friendship'], fed['amieFloor']], [3 + FactoryRun.amiePuff, amieRun['floor']]);
    expect(FactoryRun.feedPuff(fed, 0), isNull);
    expect(FactoryRun.teamOf(FactoryRun.feedPuff({...fed, 'floor': (amieRun['floor'] as num).toInt() + 1}, 0)!)[0]['friendship'], 3 + 2 * FactoryRun.amiePuff);
    expect(FactoryRun.feedPuff(amieRun, 1), isNull);
    expect(FactoryRun.feedPuff({...amieRun, 'encounter': {'kind': 'wild', 'foes': []}}, 0), isNull);
    // O Lycanroc na forma da hora (no andar 40: o limite de nível deixa ele subir). Igual ao site.
    final rr = {...base(), 'floor': 40, 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 30, 'iv': 0, 'ev': 0}]}};
    final rockruff = {...rr, 'team': [{...first, 'id': 744, 'level': 24, 'exp': FactoryRun.expAt(25) - 1, 'friendship': 0}]};
    int lyc({bool? night, bool? dusk}) => FactoryRun.teamOf(FactoryRun.winFloor(rockruff, data, gained: [10], night: night, dusk: dusk)).first['id'] as int;
    expect([lyc(night: false, dusk: false), lyc(night: true, dusk: false), lyc(night: false, dusk: true)], [745, 10126, 10152]);
    expect(FactoryRun.teamOf(FactoryRun.winFloor({...rr, 'team': [{...first, 'id': 745, 'level': 40, 'friendship': 0}]}, data, night: true)).first['id'], 745);
    expect(FactoryRun.clockOf(DateTime(2026, 1, 10, 17, 30)).dusk, isTrue);
    expect([SpriteVariant.seasonNow(DateTime(2026, 1, 5)), SpriteVariant.seasonNow(DateTime(2026, 2, 5)), SpriteVariant.seasonNow(DateTime(2026, 4, 5))], ['spring', 'summer', 'winter']);
    expect([SpriteVariant.battle(421, 'sun'), SpriteVariant.battle(421, 'rain'), SpriteVariant.battle(25, 'sun')], ['sunshine', '', '']);
    // A Pokédex de habitat: onde vive, só de dia ou à noite e o surto de hoje. Igual ao site.
    final pidgey = FactoryRun.habitatOf(data, 16);
    expect([pidgey.places, pidgey.time, pidgey.outbreak], [[for (final b in data.species[16]![6] as List) '$b'], 'day', false]);
    expect(FactoryRun.habitatOf(data, 163).time, 'night');
    expect(FactoryRun.habitatOf(data, 25).time, isNull);
    expect(FactoryRun.habitatOf(data, FactoryRun.outbreakOf(data, 20000)!, 20000).outbreak, isTrue);
    // O acampamento: curry (Sitrus) e sanduíche (Lum), uma vez por rota. Igual ao site.
    final campRun = {...base(), 'encounter': null, 'pending': null, 'leg': 2, 'route': {'floor': 4, 'biome': 'grass', 'options': [{'kind': 'trainer'}]}, 'stash': ['sitrus-berry', 'lum-berry']};
    final camp = {...campRun, 'team': [{...first, 'hp': 0.3, 'friendship': 2}, {...first, 'hp': 0}]};
    final curry = FactoryRun.campMeal(camp, 'curry')!;
    expect([for (final x in FactoryRun.teamOf(curry)) [x['hp'], x['friendship'] ?? 0]], [[0.8, 3], [0, first['friendship'] ?? 0]]);
    expect(curry['stash'], ['lum-berry']);
    expect(curry['meal'], {'kind': 'curry', 'until': (campRun['floor'] as num).toInt() + FactoryRun.campFloors});
    expect(FactoryRun.campMeal(curry, 'sandwich'), isNull);
    expect(FactoryRun.mealLeft(curry), FactoryRun.campFloors);
    expect(FactoryRun.boostOf(curry, FactoryRun.teamOf(curry)[0])['atk'], closeTo(FactoryRun.boostOf(camp, FactoryRun.teamOf(camp)[0])['atk']! + 0.05, 1e-9));
    expect(FactoryRun.mealLeft({...curry, 'floor': (campRun['floor'] as num).toInt() + FactoryRun.campFloors}), 0);
    expect(FactoryRun.campMeal({...campRun, 'stash': []}, 'curry'), isNull);
    final sandwich = FactoryRun.campMeal(campRun, 'sandwich')!;
    expect(sandwich['stash'], ['sitrus-berry']);
    expect(FactoryRun.captureFor({...sandwich, 'encounter': {'kind': 'wild', 'biome': 'grass', 'foes': [{'id': 16, 'level': 5}]}}, data)!['bonus'], 10);
    // Formas por item: Rotom Catalog, Gracidea (só de dia) e Meteorite. Igual ao site.
    final rotom = {...base(), 'team': [{...first, 'id': 479}, {...first, 'id': 19}]};
    expect(FactoryRun.itemFormsOf(data, FactoryRun.teamOf(rotom)[0]), [479, 10008, 10009, 10010, 10011, 10012]);
    expect(FactoryRun.formItemOf(data, FactoryRun.teamOf(rotom)[0]), 'rotom-catalog');
    final heat = FactoryRun.setForm(rotom, data, 0, 10008)!;
    expect(FactoryRun.teamOf(heat)[0]['id'], 10008);
    expect(FactoryRun.itemFormsOf(data, FactoryRun.teamOf(heat)[0]), [479, 10008, 10009, 10010, 10011, 10012]);
    expect(FactoryRun.teamOf(FactoryRun.setForm(heat, data, 0, 479)!)[0]['id'], 479);
    expect(FactoryRun.setForm(rotom, data, 0, 10006), isNull);
    expect(FactoryRun.setForm(rotom, data, 1, 10008), isNull);
    final shaymin = {...base(), 'team': [{...first, 'id': 492}]};
    expect(FactoryRun.teamOf(FactoryRun.setForm(shaymin, data, 0, 10006, false)!)[0]['id'], 10006);
    expect(FactoryRun.setForm(shaymin, data, 0, 10006, true), isNull);
    expect(FactoryRun.itemFormsOf(data, {'id': 386}), [386, 10001, 10002, 10003]);
    var found = 0;
    for (var seed = 1; seed < 60; seed++) {
      final r = FactoryRun.winFloor({...base(seed), 'team': [{...first, 'id': FactoryRun.pickup.first}]}, data);
      if (FactoryRun.pendingOf(r)!['picked'] != null) found++;
    }
    expect(found, greaterThan(0));
    final nuz = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42, nuzlocke: true)!;
    final two = {...nuz, 'team': [first, {...first, 'id': 7, 'hp': 0}], 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': 5, 'iv': 0, 'ev': 0}]}};
    final after = FactoryRun.winFloor(two, data, hp: [1, 0]);
    expect([for (final m in FactoryRun.teamOf(after)) m['id']], [first['id']]);
    expect(FactoryRun.pendingOf(after)!['lost'], [7]);
    final wild = {...nuz, 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5}]}};
    expect(FactoryRun.captureFor(wild, data), isNotNull);
    // Um capturado por área: capturou na rota, na rota não dá mais; na cidade e em cada lugar, dá de novo.
    final caught = FactoryRun.winFloor(wild, data, captured: true);
    expect(caught['caughtArea'], FactoryRun.nuzlockeArea(wild));
    final route = {...caught, 'floor': wild['floor'], 'encounter': wild['encounter']};
    expect(FactoryRun.captureFor(route, data), isNull);
    final city = {...route, 'floor': (wild['floor'] as int) + FactoryRun.routeLength};
    expect(FactoryRun.nuzlockeArea(city), endsWith(':city'));
    expect(FactoryRun.captureFor(city, data), isNotNull);
    expect(FactoryRun.captureFor({...route, 'dungeon': {'place': 'cave'}}, data), isNotNull);
    // Cada área vale para sempre: capturou na caverna, voltar para a rota ou para a caverna não dá outra captura.
    final caughtCave = FactoryRun.winFloor({...route, 'dungeon': {'place': 'cave'}}, data, captured: true);
    final backRoute = {...caughtCave, 'floor': wild['floor'], 'dungeon': null, 'encounter': wild['encounter']};
    expect(FactoryRun.captureFor(backRoute, data), isNull);
    expect(FactoryRun.captureFor({...backRoute, 'dungeon': {'place': 'cave'}}, data), isNull);
    expect(FactoryRun.captureFor({...backRoute, 'dungeon': {'place': 'forest'}}, data), isNotNull);
    // As regras que dá para escolher (já vêm ligadas: sem itens na batalha, repetidos e shiny). Igual ao site.
    expect(nuz['nuzRules'], ['noBattleItems', 'dupes', 'shinyClause', 'firstOnly']);
    final full = {...wild, 'bag': {...(nuz['bag'] as Map), 'potion': 3, 'poke-ball': 5}};
    final inBattle = FactoryRun.bagsFor(full).first!;
    expect([inBattle['potion'], inBattle['poke-ball']], [0, 5]);
    // Fora da batalha a poção continua na Bolsa (e cura igual); da batalha volta só a conta das bolas.
    final used = FactoryRun.winFloor(full, data, bag: {...inBattle, 'poke-ball': 4});
    final plainUsed = FactoryRun.winFloor({...full, 'nuzRules': <String>[]}, data, bag: {...FactoryRun.bagOf(full), 'potion': 1, 'poke-ball': 4});
    // (com as regras, as 3 poções ficam; sem elas, só a 1 que voltou; o resto é o que achou depois.) Igual ao site.
    expect((FactoryRun.bagOf(used)['potion'] as num) - (FactoryRun.bagOf(plainUsed)['potion'] as num), 2);
    expect(FactoryRun.bagOf(used)['poke-ball'], FactoryRun.bagOf(plainUsed)['poke-ball']);
    // Cláusula do shiny: dá para capturar mesmo depois do primeiro da área, e não gasta o encontro.
    final shiny = {...route, 'encounter': {'kind': 'wild', 'foes': [{'id': 19, 'level': 5, 'shiny': true}]}};
    expect(FactoryRun.captureFor(shiny, data), isNotNull);
    expect(FactoryRun.winFloor({...shiny, 'caughtArea': null}, data, captured: true)['caughtArea'], isNull);
    // Com as regras desligadas, como antes.
    expect(FactoryRun.bagsFor({...full, 'nuzRules': <String>[]}).first!['potion'], 3);
    expect(FactoryRun.captureFor({...shiny, 'nuzRules': <String>[]}, data), isNull);
    // Cláusula de repetidos: o primeiro da área não é de uma linha que você já teve.
    var other = 0;
    for (var seed = 1; seed <= 30; seed++) {
      final at = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, seed, nuzlocke: true)!, 'floor': 12, 'route': {'floor': 12, 'biome': 'grass', 'options': [{'kind': 'wild'}]}};
      final first = (_choose({...at, 'nuzRules': <String>[]}, data, 0)['encounter']['foes'] as List).first['id'] as int;
      final next = (_choose({...at, 'dex': [FactoryRun.baseForm(data, first)]}, data, 0)['encounter']['foes'] as List).first['id'] as int;
      if (FactoryRun.baseForm(data, next) != FactoryRun.baseForm(data, first)) other++;
    }
    expect(other, greaterThanOrEqualTo(27));
    // O memorial: quem caiu, com o nível e o andar.
    expect(after['memorial'], [{'id': 7, 'level': first['level'], 'floor': two['floor']}]);
    // Só o primeiro encontro: venceu o primeiro selvagem da área sem capturar, a área acabou.
    expect(FactoryRun.winFloor(wild, data)['caughtArea'], FactoryRun.nuzlockeArea(wild));
    expect(FactoryRun.winFloor({...wild, 'nuzRules': <String>[]}, data)['caughtArea'], isNull);
    // Sem lendários: o lendário não dá para capturar.
    final legend = data.species.entries.firstWhere((e) => e.value[2] == 1).key;
    final legendary = {...nuz, 'nuzRules': ['noLegendary'], 'encounter': {'kind': 'wildboss', 'foes': [{'id': legend, 'level': 50}]}};
    expect(FactoryRun.captureFor(legendary, data), isNull);
    expect(FactoryRun.captureFor({...legendary, 'nuzRules': <String>[]}, data), isNotNull);
    // Sem itens de segurar: o time luta sem itens.
    final held = {...first, 'item': 'life-orb', 'extras': ['choice-band']};
    expect(FactoryRun.memberOf({...nuz, 'nuzRules': ['noHeldItems']}, held, ['tackle']).$2['item'], '');
    expect(FactoryRun.memberOf(nuz, held, ['tackle']).$2['item'], 'life-orb');
    // Contra o líder: só tantos quantos ele tem.
    final six = {...nuz, 'nuzRules': ['leaderCount'], 'team': List.filled(6, first), 'encounter': {'kind': 'boss', 'boss': {'kind': 'gym'}, 'foes': [{'id': 74}, {'id': 95}]}};
    expect(FactoryRun.battleOrder(six), hasLength(2));
    expect(FactoryRun.battleOrder({...six, 'encounter': {...(six['encounter'] as Map), 'boss': {'kind': 'rival'}}}), hasLength(6));
    expect(FactoryRun.battleOrder({...six, 'nuzRules': <String>[]}), hasLength(6));
    // Limite de nível: o do mais forte do próximo líder; o XP para nele e o Rare Candy não passa dele.
    final capped = {...nuz, 'nuzRules': ['levelCap']};
    final cap = FactoryRun.levelCapOf(data, capped)!;
    expect(cap, greaterThan(FactoryRun.foeLevelAt(FactoryRun.cityBoss)));
    // Sem a regra: o limite geral, 5 acima do próximo chefe.
    expect(FactoryRun.levelCapOf(data, nuz), cap + 4);
    final atCap = {...capped, 'team': [{...first, 'level': cap, 'exp': FactoryRun.expAt(cap)}], 'money': 99999, 'pending': {'shop': ['rare-candy']}};
    expect(FactoryRun.buyItem(atCap, 'rare-candy', 0, data), isNull);
    expect(FactoryRun.buyItem({...atCap, 'nuzRules': <String>[]}, 'rare-candy', 0, data), isNotNull);
    final won = FactoryRun.winFloor({...atCap, 'pending': null, 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': cap, 'iv': 0, 'ev': 0}]}}, data, hp: [1]);
    expect(FactoryRun.teamOf(won).first['level'], cap);
    // A troca não passa do limite de nível.
    final swapped = FactoryRun.tradeMon({...nuz, 'team': [{...first, 'level': cap + 3, 'exp': FactoryRun.expAt(cap + 3)}], 'pending': {'trade': {'id': 19}}}, 0, data);
    expect(FactoryRun.teamOf(swapped).first['level'], cap + 4);
    expect(FactoryRun.teamOf(swapped).first['traded'], true);
    // Fora do Nuzlocke também: no limite geral o time não ganha nível.
    final free = {...nuz, 'team': [{...first, 'level': cap + 4, 'exp': FactoryRun.expAt(cap + 4)}], 'encounter': {'kind': 'trainer', 'foes': [{'id': 19, 'level': cap + 4, 'iv': 0, 'ev': 0}]}};
    expect(FactoryRun.teamOf(FactoryRun.winFloor(free, data, hp: [1])).first['level'], cap + 4);
  });

  test('PC do Centro Pokémon: com o time cheio, o capturado vai para o PC; no Centro da cidade dá para tirar, guardar e trocar (igual ao site)', () {
    final start = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
    final first = FactoryRun.teamOf(start).first;
    final full = {...start, 'team': [for (var k = 0; k < 6; k++) {...first, 'id': 10 + k}], 'pending': {'capture': {'id': 19, 'level': 5}}};
    final sent = FactoryRun.capture(full, FactoryRun.toPc);
    expect(FactoryRun.teamOf(sent), hasLength(6));
    expect([for (final m in FactoryRun.pcOf(sent)) m['id']], [19]);
    // Fora do Centro, o PC não abre.
    ({String where, int index}) t(int i) => (where: 'team', index: i);
    ({String where, int index}) p(int i) => (where: 'pc', index: i);
    expect(FactoryRun.pcMove(sent, p(0), t(0)), isNull);
    final center = {...sent, 'pending': {'center': true, 'town': true}, 'team': [for (final m in FactoryRun.teamOf(sent)) {...m, 'hp': 0.5}]};
    expect(FactoryRun.atPc(center), isTrue);
    // Arrastar do PC para alguém do time: os dois trocam de lugar (curados).
    final swapped = FactoryRun.pcMove(center, p(0), t(2))!;
    expect(FactoryRun.teamOf(swapped)[2]['id'], 19);
    expect(FactoryRun.pcOf(swapped).first['id'], 12);
    expect(FactoryRun.pcOf(swapped).first['hp'], 1);
    // Do time para uma vaga vazia do PC (em outra caixa): guarda.
    final stored = FactoryRun.pcMove(center, t(0), p(FactoryRun.pcBox + 5))!;
    expect(FactoryRun.teamOf(stored), hasLength(5));
    expect(FactoryRun.pcSlots(stored)[FactoryRun.pcBox + 5]!['id'], 10);
    // Do PC para a vaga vazia do time: entra no fim.
    final back = FactoryRun.pcMove(stored, p(0), t(5))!;
    expect([for (final m in FactoryRun.teamOf(back)) m['id']], [11, 12, 13, 14, 15, 19]);
    // Dentro do PC: muda de vaga (e de caixa).
    final moved = FactoryRun.pcMove(stored, p(FactoryRun.pcBox + 5), p(3))!;
    expect(FactoryRun.pcSlots(moved)[3]!['id'], 10);
    // O time nunca fica vazio; a caixa ganha nome.
    expect(FactoryRun.pcMove({...center, 'team': [FactoryRun.teamOf(center).first]}, t(0), p(9)), isNull);
    expect(FactoryRun.boxName(FactoryRun.renameBox(center, 1, '  Dragões  '), 1), 'Dragões');
    expect(FactoryRun.boxName(center, 2), 'Box 3');
    // Fundo da caixa, apelido e o fim da corrida: o PC é da corrida (só o time vai para a caixa da conta). Igual ao site.
    expect(FactoryRun.boxWall(center, 0), 'classic');
    expect(FactoryRun.boxWall(FactoryRun.nextWall(center, 0), 0), 'forest');
    final nick = FactoryRun.setNick(center, t(1), '  Faísca  ');
    expect(FactoryRun.teamOf(nick)[1]['nick'], 'Faísca');
    expect(FactoryRun.teamOf(FactoryRun.setNick(nick, t(1), ''))[1]['nick'], isNull);
    expect(FactoryRun.pcOf(FactoryRun.setNick(center, p(0), 'Pedra')).first['nick'], 'Pedra');
    final ended = FactoryRun.endRun(FactoryRun.empty(), {...center, 'floor': 10, 'games': 2});
    expect([for (final m in ended['box'] as List) m['id']], [for (final m in FactoryRun.teamOf(center)) m['id']]);
    expect(ended['bestGames'], 2);
    expect((ended['gallery'] as List).first['games'], 2);
    expect(FactoryRun.gameOf({'games': 2}), 3);
    // Os lugares da cidade com cenário próprio (só a imagem muda). Igual ao site.
    expect(FactoryRun.shownScene({'dungeon': {'place': 'trainers-school'}}, 'city'), 'school');
    expect(FactoryRun.shownScene({'dungeon': {'place': 'rocket-game-corner'}}, 'city'), 'casino');
    expect(FactoryRun.shownScene({'dungeon': {'place': 'cave'}}, 'cave'), 'cave');
    expect(FactoryRun.shownScene({}, 'grass'), 'grass');
    // Ordenar a caixa: pelo número, pelo nível ou pelo tipo (as vagas cheias primeiro). Igual ao site.
    Json mon(int id, int level) => {'id': id, 'level': level, 'hp': 1};
    final messy = {...center, 'pc': [null, mon(25, 20), null, mon(4, 30), mon(1, 10)]};
    expect([for (final m in FactoryRun.pcSlots(FactoryRun.sortBox(messy, 0, 'dex', data)).take(4)) m?['id']], [1, 4, 25, null]);
    expect([for (final m in FactoryRun.pcSlots(FactoryRun.sortBox(messy, 0, 'level', data)).take(3)) m!['id']], [4, 25, 1]);
    expect([for (final m in FactoryRun.pcSlots(FactoryRun.sortBox(messy, 0, 'type', data)).take(3)) m!['id']], [25, 4, 1]);
    // O rival evolui junto: +1 nível por vitória contra ele (até +6); o rival convidado e os outros chefes não.
    final rivalEnc = {'kind': 'boss', 'boss': {'kind': 'rival'}, 'foes': [{'id': 1, 'level': 20}]};
    expect((FactoryRun.rivalGrowth(rivalEnc, {'rivalWins': 3})['foes'] as List).first['level'], 23);
    expect((FactoryRun.rivalGrowth(rivalEnc, {'rivalWins': 30})['foes'] as List).first['level'], 26);
    expect((FactoryRun.rivalGrowth({...rivalEnc, 'boss': {'kind': 'rival', 'guest': true}}, {'rivalWins': 3})['foes'] as List).first['level'], 20);
    expect((FactoryRun.rivalGrowth({...rivalEnc, 'boss': {'kind': 'gym'}}, {'rivalWins': 3})['foes'] as List).first['level'], 20);
    // O aviso da Liga: só antes da primeira da Elite dos Quatro.
    final elite = (data.bosses[0]['leaders'] as List).indexWhere((l) => l['kind'] == 'elite');
    expect(FactoryRun.leagueAhead(data, {'boss': {'region': 0, 'step': elite}}), isTrue);
    expect(FactoryRun.leagueAhead(data, {'boss': {'region': 0, 'step': elite + 1}}), isFalse);
    expect(FactoryRun.leagueAhead(data, {'boss': {'region': 0, 'step': 0}}), isFalse);
  });

  test('corrida da semana e cosméticos (igual ao site)', () {
    final a = FactoryRun.weeklyOf(data, '2026-10-12');
    expect(a, FactoryRun.weeklyOf(data, '2026-10-12'));
    // Os mesmos do site (src/lib/factoryRun.js weeklyOf).
    expect([a.seed, a.starter, a.rule], [1283409593, 656, 'normal']);
    final b = FactoryRun.weeklyOf(data, '2026-10-19');
    expect([b.seed, b.starter, b.rule], [1367297688, 152, 'nuzlocke']);
    final run = FactoryRun.startWeekly(FactoryRun.empty(), data, '2026-10-12')!;
    expect(run['weekly'], '2026-10-12');
    expect(FactoryRun.teamOf(run).first['id'], a.starter);
    final rich = {...FactoryRun.empty(), 'coins': 2000};
    final bought = FactoryRun.buyCosmetic(rich, 'ball', 'luxury-ball')!;
    expect([bought['coins'], bought['ball']], [2000 - FactoryRun.cosmeticBalls['luxury-ball']!, 'luxury-ball']);
    expect(FactoryRun.buyCosmetic(bought, 'ball', 'luxury-ball'), isNull);
    expect(FactoryRun.equipCosmetic(bought, 'ball', null)['ball'], isNull);
  });

  test('mapa do jogo: Viridian Forest no caminho para Pewter City; 10 andares sem desvio e volta no mesmo andar da rota (igual ao site)', () {
    final red = data.bosses.indexWhere((b) => b['game'] == 'Red/Blue');
    final start = {...FactoryRun.startRun(FactoryRun.empty(), data, 4, 3)!, 'boss': {'region': red, 'step': 1}};
    expect(FactoryRun.routeInfo(data, start)!.name, 'Route 1 · Route 2');
    expect(FactoryRun.routeCities(data, {...start, 'boss': {'region': red, 'step': 0}}).from, 'Pallet Town');
    final fork = FactoryRun.forks[2];
    var run = FactoryRun.nextFloor({...start, 'floor': 1 + fork}, data);
    expect(FactoryRun.routePos(run), fork);
    final options = FactoryRun.routeOf(run)!['options'] as List;
    final k = options.indexWhere((o) => o['kind'] == 'dungeon');
    expect(options[k], {'kind': 'dungeon', 'place': 'viridian-forest', 'scene': 'forest'});
    run = _choose(run, data, k);
    expect(run['dungeon'], {'place': 'viridian-forest', 'scene': 'forest', 'start': 1 + fork});
    for (var i = 0; i < FactoryRun.dungeonLength - 1; i++) {
      expect(FactoryRun.dungeonPos(run), i);
      expect(FactoryRun.routeOf(run)!['options'], hasLength(1));
      run = FactoryRun.nextFloor({...run, 'floor': (run['floor'] as int) + 1}, data);
    }
    expect(FactoryRun.routeOf(run)!['options'], [{'kind': 'dboss'}]);
    run = FactoryRun.nextFloor(FactoryRun.winFloor(_choose(run, data, 0), data), data);
    expect(run['dungeon'], isNull);
    expect(FactoryRun.routePos(run), fork);
    expect(FactoryRun.legOf(run), 1);
    expect((FactoryRun.routeOf(run)!['options'] as List).any((o) => o['kind'] == 'dungeon'), isFalse);
    expect(run['places'], ['viridian-forest']);
    var rope = _choose(FactoryRun.nextFloor({...start, 'floor': 1 + fork, 'bag': {'escape-rope': 1}}, data), data, k);
    rope = FactoryRun.escapeRope({...rope, 'floor': (rope['floor'] as int) + 3}, data)!;
    expect(FactoryRun.routePos(rope), fork);
    expect((FactoryRun.routeOf(rope)!['options'] as List).any((o) => o['kind'] == 'dungeon'), isFalse);
    expect(FactoryRun.routeInfo(data, {...start, 'boss': {'region': red, 'step': 2}})!.side!.name, 'Mt. Moon');
  });

  test('dupla de treinadores salva com os dois times inteiros: fica com 3 de cada (a batalha aceita 6)', () {
    final foes = [for (var i = 0; i < 11; i++) {'id': 1 + i, 'level': 40}];
    final run = {...FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!, 'encounter': {'kind': 'trainer', 'foes': foes, 'pair': true}};
    final fixed = FactoryRun.normalizeOwned({...FactoryRun.empty(), 'run': run}, data);
    expect([for (final f in FactoryRun.foesOf(fixed['run'] as Map<String, dynamic>)) f['id']], [1, 2, 3, 9, 10, 11]);
  });

  test('a história em cenas: ao chegar, antes, no meio e depois da luta, na língua escolhida (igual ao site)', () {
    final data = FactoryData.parse(jsonDecode(File('assets/database/factory.json').readAsStringSync()) as Map<String, dynamic>);
    expect(FactoryRun.sceneLines(data, 'Kanto', 'city', 'Saffron City').first.$2, contains('Silph Co.'));
    expect(FactoryRun.sceneLines(data, 'Kanto', 'city', 'Saffron City', 'en').first.$2, contains('Saffron City is locked down'));
    final before = FactoryRun.sceneLines(data, 'Kanto', 'before', 'Giovanni@Saffron City', 'fr');
    expect(before.first.$1, 'Giovanni');
    expect(before.first.$2, contains('Master Ball'));
    expect(FactoryRun.sceneLines(data, 'Kanto', 'last', 'Brock@Pewter City', 'es').first.$2, contains('último'));
    expect([for (final l in FactoryRun.sceneLines(data, 'Kanto', 'after', 'Blue@Indigo Plateau')) l.$1], ['Blue', 'Oak']);
    expect(FactoryRun.sceneLines(data, 'Johto', 'city', 'Nowhere'), isEmpty);
    // A história de cada jogo (docs/historia): as falas do jogo primeiro, as da região quando ele não tem; sem a língua, o inglês.
    final rb = data.bosses.firstWhere((b) => b['game'] == 'Red/Blue') as Map;
    final yellow = data.bosses.firstWhere((b) => b['game'] == 'Yellow') as Map;
    expect(FactoryRun.sceneRegion(rb), 'Kanto|Red/Blue');
    expect(FactoryRun.sceneLines(data, FactoryRun.sceneRegion(rb), 'before', 'Brock@Pewter City').first.$2, contains('defesa sólida'));
    expect(FactoryRun.sceneLines(data, FactoryRun.sceneRegion(rb), 'before', 'Brock@Pewter City', 'fr').first.$2, contains('rock-hard defense'));
    expect(FactoryRun.sceneLines(data, FactoryRun.sceneRegion(yellow), 'before', 'Blue@Pewter City').first.$2, contains('Eevee'));
    expect(FactoryRun.sceneLines(data, FactoryRun.sceneRegion(yellow), 'last', 'Brock@Pewter City'), FactoryRun.sceneLines(data, 'Kanto', 'last', 'Brock@Pewter City'));
    expect(FactoryRun.storyLine(data, FactoryRun.sceneRegion(yellow), 'intro'), contains('Pikachu'));
    for (final g in data.bosses) {
      for (final l in g['leaders'] as List) {
        for (final kind in const ['before', 'after']) {
          expect(FactoryRun.sceneLines(data, FactoryRun.sceneRegion(g as Map), kind, '${l['name']}@${l['city']}'), isNotEmpty, reason: '${g['game']} ${l['name']}@${l['city']} $kind');
        }
      }
    }
    expect(FactoryRun.bossCity(data, {'boss': {'region': 0, 'step': 1}}), 'Pewter City');
  });
}

/// Compra todas as melhorias (em várias passadas: umas pedem outras), enquanto dá.
// Com Star Pieces de sobra (o requisito da árvore tem teste próprio).
Map<String, dynamic> _buyAll(Map<String, dynamic> f, [Iterable<String>? ids]) {
  f = {...f, 'pieces': {for (final k in FactoryRun.pieceItems) k: 99999}};
  for (var pass = 0; pass < 6; pass++) {
    for (final id in ids ?? FactoryRun.upgrades.keys.where((k) => !k.contains('~'))) {
      for (var next = FactoryRun.buyUpgrade(f, id); next != null; next = FactoryRun.buyUpgrade(f, id)) {
        f = next;
      }
    }
  }
  return f;

}
