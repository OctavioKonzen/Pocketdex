// lib/screens/turn_battle_screen.dart
//
// Batalha por turnos (como nos jogos de GBA), igual ao site
// (TurnBattlePage.jsx): seu time contra o time de um amigo (ou um time
// aleatório), com o computador jogando pelo outro lado. O motor fica em
// lib/services/turn_battle.dart.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Text;
import '../utils/hud_colors.dart';
import 'package:flutter/material.dart' as m show Text;

import '../i18n/i18n.dart';
import '../i18n/text.dart';
import '../services/app_settings.dart';
import '../services/phone_orientation.dart';
import '../services/run_guard.dart';
import '../services/damage_calc.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/league.dart';
import '../services/team_battle.dart';
import '../models/move.dart';
import '../services/local_database.dart';
import '../widgets/battle_juice.dart';
import '../widgets/map_fx.dart' show MoreArrow;
import '../widgets/fade_through.dart';
import '../widgets/type_chip.dart';
import '../services/move_anim.dart';
import '../services/turn_battle.dart';
import '../services/party_battle.dart';
import '../services/user_data.dart';
import '../services/weekly_battle.dart';
import '../services/rule_battle.dart';
import '../services/battle_analysis.dart';
import '../services/account_sync.dart';
import '../utils/pokemon_colors.dart';
import '../utils/responsive.dart';
import '../utils/site_ui.dart';
import '../utils/string_extensions.dart';
import '../utils/team_analysis.dart' show allTypes;
import '../widgets/pokemon_sprite.dart';
import '../services/animated_sprites.dart';
import '../widgets/trainer_sprite.dart';
import '../services/trainers.dart';
import '../services/battle_log.dart';
import '../services/battle_sounds.dart';
import '../services/battle_speed.dart';
import '../services/gym_challenge.dart';
import '../services/gym_leaders.dart';
import '../services/factory_run.dart';
import 'factory_panels.dart';
import '../widgets/battle_scene.dart';
import '../widgets/bw_bag.dart';
import '../widgets/bw_party.dart';
import '../widgets/port_party.dart';
import '../widgets/bw_summary.dart';
import '../widgets/ds_layout.dart';
import '../services/battle_fx.dart';
import '../services/ui_feedback.dart';
import '../widgets/battle_fx_painter.dart';

/// Um time para a batalha: nome e membros (id + set).
class BattleTeam {
  final String name;
  final List<Member> members;

  /// O time de defesa do amigo (duelo assíncrono).
  final bool defense;
  const BattleTeam(this.name, this.members, {this.defense = false});

  static BattleTeam? fromMap(Map<String, dynamic> t) {
    final ids = (t['pokemon'] as List?) ?? const [];
    final sets = (t['sets'] as List?) ?? const [];
    final members = <Member>[
      for (var i = 0; i < ids.length && i < 6; i++)
        if (ids[i] is num) ((ids[i] as num).toInt(), i < sets.length && sets[i] is Map ? Map<String, dynamic>.from(sets[i] as Map) : null),
    ];
    return members.isEmpty ? null : BattleTeam('${t['name'] ?? 'Time'}', members);
  }
}

String battleMonName(Map<String, dynamic> row) => I18n.pokemonName((row['name'] as String).split('-').first.capitalise());

class TurnBattleScreen extends StatefulWidget {
  /// Nos testes a passagem Poké Ball fica desligada; este liga para conferir que a batalha não é remontada.
  @visibleForTesting
  static bool ballZoomInTests = false;

  /// Vindo do Draft: começa direto com esses times.
  final List<Member>? mine, theirs;
  final String foeName;

  /// Vindo do perfil de um amigo (⚔️ Atacar): já escolhe ele, com o time de defesa dele.
  final String? duel;

  /// Com os times prontos (mine e theirs): chamado ao vencer (o desafio do Pokémon do dia dá as moedas).
  final VoidCallback? onWin;

  /// Quando a batalha acaba (vencendo ou não), com ela: a Raid conta o dano feito no chefe.
  final void Function(TurnBattle battle)? onEnd;
  const TurnBattleScreen({super.key, this.mine, this.theirs, this.foeName = '', this.duel, this.onWin, this.onEnd});

  @override
  State<TurnBattleScreen> createState() => _TurnBattleScreenState();
}

class _TurnBattleScreenState extends State<TurnBattleScreen> {
  static const _random = '__random__';
  int? _mine = -1;
  String _difficulty = 'normal';
  String _friend = _random;
  List<BattleTeam>? _friendTeams = const [];
  int? _theirs;
  bool _busy = false;
  int _count = 1;
  bool _npcPartner = false;
  TurnBattle? _battle;
  String _foeName = '';
  String? _foeTrainer;
  // Jornada (gym_challenge.dart): {kind: 'gym' | 'league', leader | region, step, difficulty}.
  Map<String, dynamic>? _challenge;
  String _endNote = '';
  ({String label, VoidCallback onTap})? _next;
  List<Member> _lastMine = const [];
  GymLeader? get _foeLeader {
    final ch = _challenge;
    if (ch == null) return null;
    if (ch['kind'] == 'factory') return null;
    if (ch['kind'] == 'league') {
      final region = _regions.where((r) => r.region == ch['region']).firstOrNull;
      final order = region == null ? const <GymLeader>[] : GymChallenge.leagueOrder(region);
      final step = ch['step'] as int;
      return step < order.length ? order[step] : null;
    }
    return _regions.expand((r) => r.leaders).where((l) => l.id == ch['leader']).firstOrNull;
  }
  // Adversário 'gym:<id>': um líder, Elite dos Quatro ou campeão (gym_leaders.json).
  static const _gym = 'gym:';
  // Torre (sequência de vitórias, gym_challenge.dart) e Battle Factory (subir andares com um inicial, factory_run.dart).
  static const _tower = '__tower__', _factory = '__factory__';
  // Desafio semanal: o mesmo time para todos (weekly_battle.dart).
  static const _weekly = '__weekly__';
  // Desafio com regra: uma regra nova toda semana (rule_battle.dart).
  static const _rule = '__rule__';
  final _weekRule = RuleBattle.ofWeek();
  bool get _isRule => _friend == _rule;
  String? get _streak => _friend == _tower ? 'tower' : null;
  bool get _isFactory => _friend == _factory;
  bool get _isWeekly => _friend == _weekly;
  FactoryData? _factoryData;
  // Battle Factory: a posição de cada um da batalha no time da corrida (para ler o HP no fim).
  List<int> _factoryOrder = const [];
  // Battle Factory: a corrida em tela cheia (resultado, loja, mapa) no lugar da batalha.
  bool _factoryScreen = false;

  /// Battle Factory: a batalha voltou de onde parou (sem a abertura de novo).
  bool _resumed = false;
  /// Na sequência, a partir da 4ª batalha o computador usa sets competitivos.
  static String _streakDifficulty(int wins, String difficulty) => wins >= 3 ? 'hard' : difficulty;
  List<({String region, List<GymLeader> leaders})> _regions = const [];
  GymLeader? get _leader => _friend.startsWith(_gym)
      ? _regions.expand((r) => r.leaders).where((l) => l.id == _friend.substring(_gym.length)).firstOrNull
      : null;

  /// Prévia dos times (como no Showdown): os dois times e você escolhe quem começa.
  ({List<BattleMon> a, List<BattleMon> b, List<Member> ma, List<Member> mb, double Function() random, String foeName, String? foeTrainer, Map<String, dynamic>? challenge})? _preview;

  /// A batalha individual com a sua própria semente: o replay refaz tudo igual (battle_log.dart).
  TurnBattle _single(List<BattleMon> a, List<BattleMon> b, List<Member> ma, List<Member> mb, double Function() random) {
    final seed = (random() * (1 << 31)).floor();
    final battle = TurnBattle(a, b, League.seededRandom(seed))
      ..ai = _difficulty == 'easy' && !_isWeekly ? 'easy' : 'normal'
      ..seed = seed;
    // Só quando todos entraram (o time do registro bate com o da batalha).
    if (a.length == ma.length && b.length == mb.length) battle.members = (mine: BattleLog.toRecord(ma), theirs: BattleLog.toRecord(mb));
    return battle;
  }
  BattleHit? _hit;
  double Function(String, List<String>)? _typeEff;
  int _key = 0;

  List<BattleTeam> get _myTeams => [for (final t in UserData.instance.teams) BattleTeam.fromMap(t)].whereType<BattleTeam>().toList();

  @override
  void initState() {
    super.initState();
    // Na tela da Batalha (e na Battle Factory) o celular pode deitar: o campo e os menus lado a lado (DsLayout).
    PhoneOrientation.any();
    RunGuard.takeovers.addListener(_onTakeover);
    DamageData.load().then((data) {
      if (mounted) {
        setState(() {
          _hit = TurnBattleSetup.hitter(data);
          _typeEff = TurnBattleSetup.typeEffect(data);
        });
      }
    });
    if (widget.mine != null && widget.theirs != null) _start(widget.mine!, widget.theirs!, widget.foeName);
    if (widget.duel != null) _pickFriend(widget.duel!);
    GymLeaders.load().then((regions) => mounted ? setState(() => _regions = regions) : null).catchError((_) => null);
  }

  Future<void> _pickFriend(String uid) async {
    setState(() {
      _friend = uid;
      _theirs = null;
      _friendTeams = uid == _random || uid == _tower || uid == _factory || uid == _weekly || uid == _rule || uid.startsWith(_gym) ? const [] : null;
      if (uid == _rule) _count = 1;
      // Desafio semanal: individual e com um dos seus times.
      if (uid == _weekly) {
        _count = 1;
        _mine = _myTeams.isEmpty ? null : (_mine == null || _mine! < 0 ? 0 : _mine);
      }
    });
    if (uid == _random || uid == _tower || uid == _factory || uid == _weekly || uid == _rule || uid.startsWith(_gym)) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('publicTeams').where('ownerUid', isEqualTo: uid).get();
      final teams = [for (final d in snap.docs) BattleTeam.fromMap(d.data())].whereType<BattleTeam>().toList();
      // O time de defesa do amigo (duelo assíncrono) vem primeiro.
      final defense = await AccountSync.instance.defense(uid).catchError((_) => null);
      final shield = defense == null ? null : BattleTeam.fromMap({...defense, 'name': '🛡️ ${tr('Defesa')}: ${defense['teamName'] ?? ''}'});
      if (mounted && _friend == uid) {
        setState(() {
          _friendTeams = [if (shield != null) BattleTeam(shield.name, shield.members, defense: true), ...teams];
          if (shield != null) _theirs = 0;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _friendTeams = const []);
    }
  }

  Future<void> _start(List<Member>? mine, List<Member>? theirs, String foeName, {GymLeader? pick, Map<String, dynamic>? challenge}) async {
    setState(() => _busy = true);
    try {
    final leader = theirs == null ? pick ?? _leader : null;
    final streak = leader == null && theirs == null ? _streak : null;
    final weekly = leader == null && theirs == null && _isWeekly;
    final ruled = leader == null && theirs == null && _isRule;
    final rule = ruled ? _weekRule : null;
    // Desafio com regra: o seu time precisa seguir a regra.
    if (ruled && mine != null) {
      final species = await LocalDatabase.instance.speciesById();
      final misfit = <String>[];
      for (final (id, _) in mine) {
        final row = await LocalDatabase.instance.pokemonRow(id);
        if (row != null && !TurnBattleSetup.fitsRule(_weekRule, row, species)) misfit.add('${row['name']}'.replaceAll('-', ' ').capitalise());
      }
      if (misfit.isNotEmpty) {
        if (mounted) {
          setState(() => _busy = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Esse time não segue a regra: {0}.').replaceAll('{0}', misfit.join(', ')))));
        }
        return;
      }
    }
    final week = League.weekKey();
    // Desafio semanal: o mesmo sorteio para todos (o time e a batalha).
    final random = weekly ? WeeklyBattle.random(week) : League.seededRandom(Random().nextInt(1 << 31));
    challenge ??= leader != null
        ? {'kind': 'gym', 'leader': leader.id, 'difficulty': _difficulty}
        : streak != null
            ? {'kind': streak, 'wins': 0, 'difficulty': _difficulty}
            : weekly
                ? {'kind': 'weekly', 'week': week}
                : ruled
                    ? {'kind': 'rule', 'week': week, 'rule': _weekRule.key, 'difficulty': _difficulty}
                    : null;
    // Torre: o seu time contra um aleatório.
    final ma = mine ?? await TurnBattleSetup.randomTeam(random, difficulty: _difficulty, rule: rule);
    if (streak != null) {
      final league = UserData.instance.league;
      UserData.instance.update({'league': {...league, streak: {...league[streak] as Map, 'streak': 0}}});
    }
    final mb = theirs ??
        (leader != null
            ? await leader.members(random, difficulty: _difficulty)
            : await TurnBattleSetup.randomTeam(random, difficulty: weekly ? 'hard' : _difficulty, rule: rule));
    final foeTrainer = leader?.trainer;
    final a = await TurnBattleSetup.mons(ma, battleMonName);
    final b = await TurnBattleSetup.mons(mb, battleMonName);
    final rosters = <String, List<BattleMon>>{'me': a, 'npc3': b};
    final own = [for (var slot = 0; slot < _count; slot++) slot > 0 && _npcPartner ? 'npc$slot' : 'me'];
    for (final uid in own.where((uid) => uid != 'me')) {
      rosters[uid] = await TurnBattleSetup.mons(await TurnBattleSetup.randomTeam(random, difficulty: _difficulty), battleMonName);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (a.isNotEmpty && b.isNotEmpty) {
        if ((_count == 1 || challenge?['kind'] == 'league' || streak != null || weekly || ruled) && widget.mine == null) {
          _preview = (a: a, b: b, ma: ma, mb: mb, random: random, foeName: foeName, foeTrainer: foeTrainer, challenge: challenge);
          return;
        }
        _battle = _count == 1 ? _single(a, b, ma, mb, random) : PartyBattle.create(rosters, [...own, ...List.filled(_count, 'npc3')], _count, random);
        _foeName = foeName;
        _foeTrainer = foeTrainer;
        _challenge = challenge;
        _endNote = '';
        _next = null;
        _lastMine = ma;
        _key++;
      }
    });
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível iniciar a batalha. Confira os times e tente novamente.')));
      }
    }
  }

  /// Batalhar de novo; revanche ([same]): com a mesma semente, tudo sai igual enquanto você jogar igual.
  void _again({bool same = false}) {
    final b = _battle!;
    final seed = same && b.seed != null ? b.seed! : Random().nextInt(1 << 31);
    setState(() {
      _battle = TurnBattle(
          [for (final m in b.teams[0]) m.fresh()], [for (final m in b.teams[1]) m.fresh()], League.seededRandom(seed), mode: b.mode, controllers: b.controllers)
        ..ai = b.ai
        ..seed = seed
        ..members = b.members;
      _endNote = '';
      _next = null;
      _key++;
    });
    b.dispose();
  }

  /// Liga: o próximo da Elite dos Quatro (ou o Campeão) com o mesmo time seu.
  Future<void> _nextLeague() async {
    final ch = _challenge!;
    final region = _regions.firstWhere((r) => r.region == ch['region']);
    final step = (ch['step'] as int) + 1;
    final foe = GymChallenge.leagueOrder(region)[step];
    final difficulty = '${ch['difficulty'] ?? 'normal'}';
    final random = League.seededRandom(Random().nextInt(1 << 31));
    final mb = await foe.members(random, difficulty: difficulty);
    final a = await TurnBattleSetup.mons(_lastMine, battleMonName);
    final b = await TurnBattleSetup.mons(mb, battleMonName);
    if (!mounted || a.isEmpty || b.isEmpty) return;
    final old = _battle;
    setState(() {
      _difficulty = difficulty;
      _battle = _single(a, b, _lastMine, mb, random);
      _foeName = foe.name;
      _foeTrainer = foe.trainer;
      _challenge = {...ch, 'step': step};
      _endNote = '';
      _next = null;
      _key++;
    });
    old?.dispose();
  }

  /// Torre: o próximo adversário aleatório.
  Future<void> _nextStreak() async {
    final ch = _challenge!;
    final wins = (ch['wins'] as int) + 1;
    final difficulty = '${ch['difficulty'] ?? 'normal'}';
    final random = League.seededRandom(Random().nextInt(1 << 31));
    final ma = _lastMine;
    final mb = await TurnBattleSetup.randomTeam(random, difficulty: _streakDifficulty(wins, difficulty));
    final a = await TurnBattleSetup.mons(ma, battleMonName);
    final b = await TurnBattleSetup.mons(mb, battleMonName);
    if (!mounted || a.isEmpty || b.isEmpty) return;
    final old = _battle;
    setState(() {
      // O computador deixa de jogar ao acaso a partir da 4ª batalha.
      _difficulty = wins >= 3 && difficulty == 'easy' ? 'normal' : difficulty;
      _battle = _single(a, b, ma, mb, random);
      _difficulty = difficulty;
      _lastMine = ma;
      _foeName = '';
      _foeTrainer = null;
      _challenge = {...ch, 'wins': wins};
      _endNote = '';
      _next = null;
      _key++;
    });
    old?.dispose();
  }

  /// A passagem do mapa para a batalha: 'close' (a Poké Ball cobre a tela), 'open' (abre ao meio) ou null.
  String? _ball;
  Timer? _ballEnd;

  /// A Poké Ball por cima da tela toda durante a passagem. Igual ao site (BallZoom).
  /// A tela fica sempre no mesmo lugar da árvore (com ou sem a bola): se ela fosse remontada, a batalha
  /// começaria de novo por baixo (start() duas vezes) e quebraria no meio da luta.
  Widget _withBall(Widget child) => Stack(children: [
        child,
        if (_ball != null) Positioned.fill(child: IgnorePointer(child: _BallZoom(key: ValueKey('ball-$_ball'), phase: _ball!))),
      ]);

  /// Battle Factory: a batalha do andar atual da corrida.
  Future<void> _factoryFloor(Json run) async {
    // A Poké Ball fecha a tela enquanto a batalha é montada (nos testes, sem ela).
    final zoom = AppSettings.instance.battleAnims && (TurnBattleScreen.ballZoomInTests || !Platform.environment.containsKey('FLUTTER_TEST'));
    _ballEnd?.cancel();
    setState(() {
      _busy = true;
      if (zoom) _ball = 'close';
    });
    try {
      _factoryData ??= await FactoryData.load();
      final making = factoryBattle(run);
      if (zoom) await Future<void>.delayed(const Duration(milliseconds: _BallZoom.ms));
      var (battle, order) = await making;
      // Saiu no meio da batalha do andar: refaz as jogadas guardadas (mesma semente) e continua de onde parou.
      final saved = run['battle'] is Map && (run['battle'] as Map)['floor'] == run['floor'] ? ((run['battle'] as Map)['actions'] as List?) ?? const [] : const [];
      var resumed = false;
      if (saved.isNotEmpty) {
        try {
          battle.start();
          battle.replayActions(saved, _hit!);
          resumed = battle.winner == null;
        } catch (_) {}
        // Não deu para refazer (os dados mudaram) ou já tinha acabado: começa de novo.
        if (!resumed) {
          battle.dispose();
          (battle, order) = await factoryBattle(run);
        }
      }
      // Cada jogada fica guardada na corrida (saindo no meio, a batalha volta daqui).
      final logged = battle;
      logged.onLogged = () {
        final f = currentFactory();
        final r = f['run'] as Map?;
        if (r == null || r['floor'] != run['floor']) return;
        saveFactory({...f, 'run': {...r, 'battle': {'floor': r['floor'], 'actions': [...logged.actions]}}});
      };
      final foe = factoryFoe(run);
      if (!mounted) return;
      final old = _battle;
      setState(() {
        _busy = false;
        _factoryScreen = false;
        _battle = battle;
        _resumed = resumed;
        _factoryOrder = order;
        _foeName = foe.foeName;
        _foeTrainer = foe.foeTrainer;
        _challenge = foe.challenge;
        _endNote = '';
        _next = null;
        _key++;
        if (zoom) _ball = 'open';
      });
      if (zoom) _ballEnd = Timer(const Duration(milliseconds: _BallZoom.ms), () => mounted ? setState(() => _ball = null) : null);
      old?.dispose();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _ball = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível iniciar a batalha. Confira os times e tente novamente.')));
      }
    }
  }

  /// Battle Factory: a tela da corrida (resultado, captura, carta, loja e mapa) no lugar da batalha.
  void _openFactory() {
    final old = _battle;
    setState(() {
      _battle = null;
      _factoryScreen = true;
      _key++;
    });
    old?.dispose();
  }

  /// Fim de uma batalha da jornada: insígnia, próxima da Liga ou Hall da Fama; Torre: a sequência; Factory: o andar.
  Future<void> _finishChallenge() async {
    final kind = _challenge?['kind'];
    if (kind == 'factory') {
      final factory = currentFactory();
      // A batalha acabou: as jogadas guardadas (para continuar de onde parou) saem da corrida.
      final run = factory['run'] == null ? null : (Map<String, dynamic>.from(factory['run'] as Map)..remove('battle'));
      if (run == null || run['encounter'] == null) return;
      final floor = run['floor'];
      String note;
      if (_battle?.winner == 0) {
        final data = _factoryData ??= await FactoryData.load();
        final after = factoryAfter(_battle!, _factoryOrder, run);
        saveFactory({...factory, 'run': FactoryRun.winFloor(run, data, hp: after.hp, bag: after.bag, captured: after.captured, capturedIndex: after.capturedIndex, fought: after.fought, gained: after.gained, crits: after.crits, ball: after.ball, night: FactoryRun.clockOf().night, dusk: FactoryRun.clockOf().dusk, fled: after.fled, foeHp: after.foeHp, stolen: after.stolen)});
        // Uma tela de vitória só: a do resultado do andar (XP, níveis, dinheiro), logo depois.
        note = '';
      } else {
        // Com uma Escape Rope na Bolsa, o time foge (pouco HP) e a corrida continua.
        final data = _factoryData ??= await FactoryData.load();
        final lost = factoryAfter(_battle!, _factoryOrder, run);
        final escaped = FactoryRun.escapeRope(run, data, hp: lost.hp, bag: lost.bag);
        if (escaped != null) {
          saveFactory({...factory, 'run': escaped});
          note = '🪢 ${tr('Escape Rope! O time fugiu com pouco HP e a corrida continua.')}';
        } else {
          final after = FactoryRun.endRun(factory, run);
          saveFactory(after);
          note = tr('A corrida acabou no andar {0}: +{1} moedas. Recorde: andar {2}.')
              .replaceAll('{0}', '$floor')
              .replaceAll('{1}', '${(after['last'] as Map)['coins']}')
              .replaceAll('{2}', '${after['best']}');
        }
      }
      if (mounted) {
        setState(() {
          _endNote = note;
          // "Continuar": a tela da corrida no lugar da batalha.
          _next = (label: '${tr('Continuar')} →', onTap: _openFactory);
        });
        // A batalha vira sozinha a tela da corrida (resultado, Enfermeira Joy, captura, loja e mapa), no mesmo lugar.
        final key = _key;
        Future<void>.delayed(Duration(milliseconds: _battle?.winner == 0 ? 700 : 1800), () {
          if (mounted && !_factoryScreen && _key == key && _battle != null) _openFactory();
        });
      }
      return;
    }
    if (kind == 'duel') {
      // Duelo assíncrono: o resultado vai para o dono da defesa (ele recebe o aviso).
      final b = _battle;
      if (b == null) return;
      final won = b.winner == 0;
      AccountSync.instance.saveDuel('${_challenge!['owner']}', won: won, turns: max(1, b.turn - 1));
      setState(() {
        _endNote = '🛡️ ${tr(won ? 'Você venceu a defesa de {0}! O resultado foi enviado.' : 'A defesa de {0} venceu. O resultado foi enviado.').replaceAll('{0}', _foeName.isEmpty ? tr('seu amigo') : _foeName)}';
        _next = null;
      });
      return;
    }
    if (kind == 'rule') {
      final won = _battle?.winner == 0;
      final week = '${_challenge!['week']}';
      if (won) UserData.instance.update({'league': RuleBattle.win(UserData.instance.league, week)});
      setState(() {
        _endNote = won ? '📜 ${tr('Vitória na regra da semana! Vitórias nesta semana: {0}').replaceAll('{0}', '${RuleBattle.wins(UserData.instance.league, week)}')}' : '';
        _next = null;
      });
      return;
    }
    if (kind == 'weekly') {
      final b = _battle;
      if (b == null) return;
      final week = '${_challenge!['week']}';
      var note = tr('Não foi dessa vez. Tente de novo: o time da semana é sempre o mesmo.');
      if (b.winner == 0) {
        final turns = max(1, b.turn - 1);
        final league = WeeklyBattle.win(UserData.instance.league, turns, week);
        UserData.instance.update({'league': league});
        AccountSync.instance.saveWeekly(week, WeeklyBattle.turnsToScore(turns), 'battle');
        note = '🏆 ${tr('Você venceu o desafio da semana em {0} turnos! Recorde: {1}.').replaceAll('{0}', '$turns').replaceAll('{1}', '${WeeklyBattle.best(league, week)}')}';
      }
      setState(() {
        _endNote = note;
        _next = null;
      });
      return;
    }
    if (kind == 'tower') {
      final won = _battle?.winner == 0;
      final after = GymChallenge.streakResult(UserData.instance.league, '$kind', won);
      UserData.instance.update({'league': after});
      final wins = _challenge!['wins'] as int;
      setState(() {
        _endNote = won
            ? '🔥 ${tr('{0} vitórias seguidas!').replaceAll('{0}', '${wins + 1}')}'
            : tr('A sequência terminou com {0} vitórias. Recorde: {1}.').replaceAll('{0}', '$wins').replaceAll('{1}', '${(after[kind] as Map)['best']}');
        _next = won ? (label: '⚔️ ${tr('Próximo adversário')}', onTap: () => _nextStreak()) : null;
      });
      return;
    }
    final ch = _challenge, foe = _foeLeader, b = _battle;
    if (ch == null || foe == null || b == null) return;
    final won = b.winner == 0;
    final league = UserData.instance.league;
    final region = GymChallenge.regionOf(_regions, foe.id);
    if (region == null) return;
    var note = '';
    ({String label, VoidCallback onTap})? next;
    if (ch['kind'] == 'gym') {
      if (won) {
        final after = GymChallenge.winBadge(league, _regions, foe);
        UserData.instance.update({'league': after});
        if (GymChallenge.badgesOf(after, region).length > GymChallenge.badgesOf(league, region).length) {
          note = '🏅 ${tr('Você ganhou a insígnia de {0}!').replaceAll('{0}', foe.name)}';
          if (!GymChallenge.leagueOpen(league, region) && GymChallenge.leagueOpen(after, region)) {
            note += ' ${tr('A Liga de {0} foi liberada!').replaceAll('{0}', region.region)}';
          }
        }
      }
    } else {
      final order = GymChallenge.leagueOrder(region);
      final step = ch['step'] as int;
      if (!won) {
        note = tr('A Liga acabou. Tente de novo!');
      } else if (step < order.length - 1) {
        final upcoming = order[step + 1];
        note = tr('Próximo desafiante: {0}').replaceAll('{0}', upcoming.name);
        next = (label: '⚔️ ${tr('Enfrentar {0}').replaceAll('{0}', upcoming.name)}', onTap: _nextLeague);
      } else {
        UserData.instance.update({
          'league': GymChallenge.addHallOfFame(league, region, [for (final m in _lastMine) m.$1], UserData.instance.trainer, DateTime.now().millisecondsSinceEpoch),
        });
        note = '🏆 ${tr('Você venceu a Liga de {0} e entrou no Hall da Fama!').replaceAll('{0}', region.region)}';
      }
    }
    setState(() {
      _endNote = note;
      _next = next;
    });
  }

  /// A corrida foi continuada em outro aparelho: a batalha daqui (velha) fecha
  /// sem gravar, e a tela da corrida mostra onde ela está agora. Igual ao site.
  void _onTakeover() {
    if (!mounted || !(_factoryScreen || _challenge?['kind'] == 'factory')) return;
    _openFactory();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Corrida continuada em outro aparelho. Ela segue de onde parou lá.'))));
  }

  @override
  void dispose() {
    RunGuard.takeovers.removeListener(_onTakeover);
    _ballEnd?.cancel();
    _battle?.dispose();
    PhoneOrientation.portrait();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final battle = _battle;
    // O lugar: o ginásio do líder ou a Liga (Elite dos Quatro e Campeão); a Battle Factory já vem com o dela.
    if (battle != null && battle.scene.isEmpty) battle.scene = sceneOfBoss(_challenge?['kind'] as String?) ?? '';
    // Deitado: sem a barra de cima (a altura é pouca; voltar pelo gesto do celular).
    final lying = DsLayout.lying(context);
    return _withBall(Scaffold(
      appBar: lying ? null : AppBar(title: const Text('Batalha')),
      body: SafeArea(
        top: lying,
        bottom: false,
        child: ReadableWidth(
        maxWidth: lying ? double.infinity : 760,
        // A troca entre a tela da corrida e a batalha: a de antes some e a nova aparece (fadeThrough).
        // Vindo da Poké Ball, a troca é na hora (a bola já cobre a tela e revela a batalha).
        child: AnimatedSwitcher(
          duration: _ball != null ? Duration.zero : fadeThroughDuration,
          transitionBuilder: fadeThrough,
          layoutBuilder: fadeThroughLayout,
          child: KeyedSubtree(
            key: ValueKey(_factoryScreen ? 'factory-$_key' : battle != null && _hit != null ? 'battle-$_key' : 'setup'),
            child: _factoryScreen
            ? ListView(
                padding: const EdgeInsets.all(12),
                // A tela do Pokelike fica travada (cabe inteira; Sair e Desistir ficam na AJUDA): o arrastar do PC e do time
                // não vira rolagem, nem ao virar o celular.
                physics: const NeverScrollableScrollPhysics(),
                children: [
                FactoryScreen(
                  key: ValueKey('factory-$_key'),
                  onBattle: _factoryFloor,
                  busy: _busy || _hit == null,
                  onExit: () => setState(() => _factoryScreen = false),
                ),
              ])
            : battle != null && _hit != null
            ? ListView(
                // Deitado: sem margem, a batalha ocupa a tela inteira (o celular fica em tela cheia).
                padding: lying ? EdgeInsets.zero : const EdgeInsets.all(12),
                // Deitado, a tela da batalha fica travada (cabe inteira); no fim, solta para chegar aos botões do resultado.
                physics: lying && battle.winner == null ? const NeverScrollableScrollPhysics() : null,
                children: [
                  BattleView(
                    key: ValueKey(_key),
                    edge: lying,
                    battle: battle,
                    hit: _hit!,
                    typeEff: _typeEff!,
                    foeName: _foeName,
                    foeTrainer: _foeTrainer,
                    intro: !(_resumed && _challenge?['kind'] == 'factory'),
                    music: _challenge?['boss'] is Map
                        ? GymChallenge.musicFor('${_challenge!['boss']['name']}', '${_challenge!['boss']['kind']}', '${_challenge!['boss']['region']}')
                        // Sem chefe: o tema de batalha da região, como num ginásio dela. Na Battle Factory, a da
                        // corrida; fora dela, a do primeiro Pokémon do adversário. Igual ao site.
                        : _challenge?['kind'] == 'factory' && _foeLeader == null && FactoryData.loaded != null
                            ? FactoryRun.battleMusic(FactoryData.loaded!, currentFactory()['run'] as Map?)
                            : GymChallenge.musicOf(_foeLeader, foe: battle.active(1).id, seed: battle.seed ?? 0),
                    endNote: _endNote,
                    next: _next,
                    wild: _challenge?['wild'] == true,
                    keepMine: _challenge?['kind'] == 'factory',
                    taunt: _challenge?['kind'] == 'factory' && _challenge?['boss'] is Map && FactoryData.loaded != null
                        ? [
                            for (final l in FactoryRun.sceneLines(FactoryData.loaded!, FactoryRun.sceneRegion(_challenge!['boss'] as Map), 'last',
                                '${_challenge!['boss']['name']}@${FactoryRun.bossCity(FactoryData.loaded!, currentFactory()['run'] as Map<String, dynamic>?)}', I18n.language))
                              l.$1.isNotEmpty ? '${tr(l.$1)}: ${l.$2}' : l.$2
                          ]
                        : const [],
                    // A tela VS: o líder da Jornada ou o chefe da Battle Factory.
                    vs: _resumed && _challenge?['kind'] == 'factory'
                        ? null
                        : _foeLeader != null
                        ? {'name': _foeLeader!.name, 'kind': _foeLeader!.kind}
                        : _challenge?['boss'] is Map
                            ? _challenge!['boss'] as Map
                            : null,
                    canAgain: !const ['league', 'tower', 'factory', 'weekly'].contains(_challenge?['kind']),
                    onRematch: const ['league', 'tower', 'factory'].contains(_challenge?['kind']) || battle.seed == null ? null : () => _again(same: true),
                    onFinish: (foeTrainer) {
                      final b = _battle;
                      if (mounted) setState(() {}); // solta a rolagem (deitado) para os botões do fim
                      // A Factory fica fora do histórico: o replay não refaz as bolsas da corrida.
                      if (b != null && b.members != null && b.seed != null && _challenge?['kind'] != 'factory') {
                        BattleLog.add(BattleLog.record(b, foeName: _foeName, foeTrainer: foeTrainer));
                      }
                      if (b?.winner == 0) widget.onWin?.call();
                      if (b != null) widget.onEnd?.call(b);
                      _finishChallenge();
                    },
                    onAgain: _again,
                    onExit: () {
                      if (widget.mine != null) { Navigator.pop(context); }
                      else { _battle?.dispose(); setState(() => _battle = null); }
                    },
                  ),
                ],
              )
            : _preview != null
                ? _previewView(context, _preview!)
                : _setup(context),
          ),
        ),
      )),
    ));
  }

  /// Prévia dos times: o do adversário e o seu, tocando em quem começa.
  Widget _previewView(BuildContext context, ({List<BattleMon> a, List<BattleMon> b, List<Member> ma, List<Member> mb, double Function() random, String foeName, String? foeTrainer, Map<String, dynamic>? challenge}) p) {
    final c = SiteColors.of(context);
    void lead(int i) {
      List<T> first<T>(List<T> list) => [list[i], for (var j = 0; j < list.length; j++) if (j != i) list[j]];
      setState(() {
        _preview = null;
        _battle = _single(first(p.a), p.b, p.ma.length == p.a.length ? first(p.ma) : p.ma, p.mb, p.random);
        _foeName = p.foeName;
        _foeTrainer = p.foeTrainer;
        _challenge = p.challenge;
        _endNote = '';
        _next = null;
        _lastMine = p.ma.length == p.a.length ? first(p.ma) : p.ma;
        _key++;
      });
    }

    Widget icon(BattleMon mon, double size) => SizedBox.square(dimension: size, child: PokemonSprite(mon.id, shiny: mon.shiny, fill: 0.95));
    return ListView(
      key: const ValueKey('team-preview'),
      padding: const EdgeInsets.all(16),
      children: [
        Text('Prévia dos times', style: TextStyle(color: c.text, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Text(p.foeName.isNotEmpty ? tr('Time de {0}').replaceAll('{0}', p.foeName) : 'Time do adversário', style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final mon in p.b)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [icon(mon, 48), m.Text(mon.name, style: TextStyle(color: c.text, fontSize: 11, fontWeight: FontWeight.w700))]),
            ),
        ]),
        const SizedBox(height: 16),
        Text('Escolha quem começa', style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.85,
          children: [
            for (var i = 0; i < p.a.length; i++)
              InkWell(
                key: ValueKey('lead-$i'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => lead(i),
                child: Container(
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.all(6),
                  child: Column(children: [
                    Expanded(child: LayoutBuilder(builder: (context, box) => icon(p.a[i], box.biggest.shortestSide))),
                    m.Text(p.a[i].name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text, fontSize: 12, fontWeight: FontWeight.w800)),
                    Wrap(spacing: 2, children: [for (final t in p.a[i].types) TypeBadge(t, small: true)]),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => setState(() => _preview = null), child: const Text('Voltar')),
      ],
    );
  }

  Widget _teamRow(BattleTeam t) => Row(
        children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: m.Text(t.name, maxLines: 1))),
          for (final mb in t.members) SizedBox.square(dimension: 28, child: PokemonSprite(mb.$1, shiny: mb.$2?['shiny'] == true, fill: 0.95)),
        ],
      );

  Widget _setup(BuildContext context) {
    final c = SiteColors.of(context);
    if (widget.mine != null) return const Center(child: CircularProgressIndicator());
    final myTeams = _myTeams;
    final friends = FriendsService.instance.friends;
    InputDecoration deco(String label) => InputDecoration(labelText: tr(label), border: const OutlineInputBorder(), isDense: true);
    final ready = _isWeekly
        ? _mine != null && _mine! >= 0
        : (_mine == -1 || _mine != null && myTeams[_mine!].members.length >= (_npcPartner ? 1 : _count)) &&
            (_friend == _random || _streak != null || _leader != null || _isRule || _theirs != null && _friendTeams![_theirs!].members.length >= _count);
    // Quem é o adversário: um card com Pokémon para cada tipo (como no site).
    final kind = _friend == _random ? 'random' : _friend == _tower ? 'tower' : _isFactory ? 'factory' : _isWeekly ? 'weekly' : _isRule ? 'rule' : _friend.startsWith(_gym) ? 'gym' : 'friend';
    final firstLeader = _regions.isEmpty || _regions.first.leaders.isEmpty ? null : '$_gym${_regions.first.leaders.first.id}';
    final foes = [
      ('random', 'Time aleatório', 'Um time sorteado', 201, _random, const Color(0xFF64748B)),
      ('tower', 'Torre de Batalha', 'Vitórias seguidas', 376, _tower, const Color(0xFF38BDF8)),
      ('factory', 'Pokelike', 'Suba andares com um inicial', 133, _factory, const Color(0xFFF59E0B)),
      ('gym', 'Líderes e campeões', 'Insígnias e a Liga', 95, firstLeader, const Color(0xFFEF4444)),
      ('weekly', 'Desafio semanal', 'O mesmo time para todos', 445, _weekly, const Color(0xFFEAB308)),
    ];
    Widget title(String text) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(text, style: TextStyle(color: c.text, fontSize: 17, fontWeight: FontWeight.w700)));
    Widget card(List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
            _isFactory
                ? 'Pokelike: sem nível máximo. Batalha por turnos como nos jogos, com o computador jogando pelo outro lado.'
                : 'Nível máximo 50. Batalha por turnos como nos jogos: seu time contra o de um amigo (ou um aleatório), com o computador jogando pelo outro lado.',
            style: TextStyle(color: c.muted, fontSize: 13)),
        const SizedBox(height: 14),
        card([
          title(tr('Contra quem?')),
          LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth >= 640 ? 7 : box.maxWidth >= 420 ? 4 : box.maxWidth >= 330 ? 3 : 2;
            final width = (box.maxWidth - 8 * (columns - 1)) / columns;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (key, label, hint, pokemon, value, color) in foes)
                SizedBox(
                  width: width,
                  child: _FoeCard(
                    key: ValueKey('foe-$key'),
                    label: label,
                    hint: hint,
                    pokemon: pokemon,
                    color: color,
                    selected: kind == key,
                    onTap: value == null || _busy || kind == key ? null : () => _pickFriend(value),
                  ),
                ),
            ]);
          }),
          if (kind == 'gym') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _friend,
              isExpanded: true,
              decoration: deco('Adversário'),
              items: [
                for (final r in _regions) ...[
                  DropdownMenuItem(enabled: false, value: 'region:${r.region}', child: m.Text(r.region, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w800))),
                  for (final l in r.leaders)
                    DropdownMenuItem(value: '$_gym${l.id}', child: m.Text('   ${l.name}${const {'elite': ' · E4', 'champion': ' · 👑', 'kahuna': ' · Kahuna'}[l.kind] ?? ''}')),
                ],
              ],
              onChanged: (v) => _pickFriend(v ?? _random),
            ),
          ],
          if (kind == 'friend') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _friend,
              isExpanded: true,
              decoration: deco('Adversário'),
              items: [for (final f in friends) DropdownMenuItem(value: f.uid, child: m.Text(f.name))],
              onChanged: (v) => _pickFriend(v ?? _random),
            ),
          ],
        ]),
        if (!_isFactory)
          card([
            title(tr('Formato')),
            _Segments<int>(
              value: _count,
              options: _isWeekly || _isRule ? const [(1, 'Individual', null)] : const [(1, 'Individual', null), (2, 'Dupla', null), (3, 'Tripla', null)],
              color: const Color(0xFFEF3B36),
              onChanged: _busy ? null : (v) => setState(() => _count = v),
            ),
            if (_count > 1) CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Jogar com parceiros NPC'), subtitle: const Text('Desmarcado: você controla todos os Pokémon.'), value: _npcPartner, onChanged: _busy ? null : (v) => setState(() => _npcPartner = v!)),
            const SizedBox(height: 14),
            title(tr('Seu time')),
            DropdownButtonFormField<int>(
              initialValue: _mine,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
              items: [
                if (_isRule)
                  DropdownMenuItem(value: -1, child: Text('🎲 ${tr('Time sorteado dentro da regra')}'))
                else if (!_isWeekly)
                  const DropdownMenuItem(value: -1, child: Text('🎲 Time aleatório')),
                for (final (i, t) in myTeams.indexed) DropdownMenuItem(value: i, child: _teamRow(t)),
              ],
              onChanged: (v) => setState(() => _mine = v),
            ),
            if (_isWeekly && _mine == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('Escolha um dos seus times (o aleatório não vale no desafio).'), style: TextStyle(color: c.muted, fontSize: 12)),
              ),
            if (_friend == _random || _streak != null || _leader != null || _isRule || _npcPartner) ...[
              const SizedBox(height: 14),
              title(tr('Dificuldade dos NPCs')),
              _Segments<String>(
                value: _difficulty,
                options: const [
                  ('easy', 'Fácil', 'Ataca ao acaso, sem trocas nem itens'),
                  ('normal', 'Normal', 'IVs e EVs aleatórios'),
                  ('hard', 'Difícil', 'Sets competitivos'),
                ],
                color: const Color(0xFF38BDF8),
                onChanged: _busy ? null : (v) => setState(() => _difficulty = v),
              ),
            ],
          ]),
        if (_leader != null) ...[const SizedBox(height: 10), _LeaderCard(leader: _leader!)],
        if (_streak != null) ...[const SizedBox(height: 10), _StreakCard(kind: _streak!)],
        if (_isWeekly) ...[const SizedBox(height: 10), const _WeeklyBattleCard()],
        if (_isRule) ...[const SizedBox(height: 10), _RuleCard(rule: _weekRule)],
        if (_isFactory) ...[const SizedBox(height: 10), FactoryHub(onContinue: _openFactory, busy: _busy || _hit == null)],
        if (_leader != null && GymChallenge.regionOf(_regions, _leader!.id) != null) ...[
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: UserData.instance,
            builder: (context, _) => _RegionProgress(
              region: GymChallenge.regionOf(_regions, _leader!.id)!,
              enabled: !_busy && _hit != null && (_mine == -1 || _mine != null),
              onLeague: (first, region) => _start(_mine == -1 ? null : myTeams[_mine!].members, null, first.name,
                  pick: first, challenge: {'kind': 'league', 'region': region.region, 'step': 0, 'difficulty': _difficulty}),
            ),
          ),
        ],
        if (_friend != _random && _leader == null && _streak == null && !_isFactory && !_isWeekly && !_isRule) ...[
          const SizedBox(height: 12),
          if (_friendTeams == null)
            const Center(child: CircularProgressIndicator())
          else if (_friendTeams!.isEmpty)
            Text('Esse amigo ainda não montou nenhum time.', style: TextStyle(color: c.muted))
          else
            DropdownButtonFormField<int>(
              initialValue: _theirs,
              isExpanded: true,
              decoration: deco('Time do amigo'),
              items: [for (final (i, t) in _friendTeams!.indexed) DropdownMenuItem(value: i, child: _teamRow(t))],
              onChanged: (v) => setState(() => _theirs = v),
            ),
        ],
        const SizedBox(height: 10),
        Text(
            'O computador joga pelo adversário. Golpes com PP, precisão, prioridade, crítico, status, mudanças de atributo e clima.',
            style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 14),
        if (!_isFactory)
        PillButton(
          label: _busy ? tr('Preparando...') : '⚔️ ${tr('Começar batalha')}',
          expand: true,
          gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF9333EA)]),
          onPressed: _busy || !ready || _hit == null
              ? null
              : () {
                  final leader = _leader;
                  final foe = leader?.name ?? (_friend == _random ? '' : friends.where((f) => f.uid == _friend).firstOrNull?.name ?? '');
                  final theirs = _friend == _random || leader != null || _streak != null || _isWeekly || _isRule ? null : _friendTeams![_theirs!];
                  _start(_mine == -1 ? null : myTeams[_mine!].members, theirs?.members, foe,
                      challenge: theirs?.defense == true ? {'kind': 'duel', 'owner': _friend} : null);
                },
        ),
      ],
    );
  }
}

/// Card de um tipo de adversário (Time aleatório, Torre, Pokelike...): o
/// Pokémon animado, o nome e uma linha curta, marcado na cor dele.
class _FoeCard extends StatelessWidget {
  final String label, hint;
  final int pokemon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;
  const _FoeCard({super.key, required this.label, required this.hint, required this.pokemon, required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    return Opacity(
      opacity: onTap == null && !selected ? 0.45 : 1,
      child: Material(
        color: selected ? color.withAlpha(0x22) : c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: selected ? color : c.line, width: selected ? 2 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
            child: Column(children: [
              SizedBox(height: 64, child: AspectRatio(aspectRatio: 1, child: PokemonSprite(pokemon, fill: 0.95, alignBottom: true))),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center, style: TextStyle(color: c.text, fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(hint, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 11)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Botões lado a lado no lugar de uma lista (formato, dificuldade): (valor,
/// nome, descrição opcional).
class _Segments<T> extends StatelessWidget {
  final T value;
  final List<(T, String, String?)> options;
  final Color color;
  final ValueChanged<T>? onChanged;
  const _Segments({required this.value, required this.options, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, (v, label, hint)) in options.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: v == value ? color.withAlpha(0x22) : c.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: v == value ? color : c.line, width: v == value ? 1.5 : 1)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('segment-$v'),
              onTap: onChanged == null ? null : () => onChanged!(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Column(children: [
                  Text(label, textAlign: TextAlign.center, style: TextStyle(color: v == value ? c.text : c.muted, fontSize: 13, fontWeight: FontWeight.w800)),
                  if (hint != null) ...[
                    const SizedBox(height: 2),
                    Text(hint, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 11)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// Desafio com regra: a regra da semana e as suas vitórias nela.
class _RuleCard extends StatelessWidget {
  final BattleRule rule;
  const _RuleCard({required this.rule});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    return Container(
      key: const ValueKey('rule-battle'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        m.Text('📜 ${tr('Regra da semana')}', style: TextStyle(color: c.text, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Row(children: [
          if (rule.key.startsWith('type:')) ...[TypeBadge(rule.arg!, small: true), const SizedBox(width: 6)],
          Expanded(child: m.Text(RuleBattle.text(rule, tr), key: const ValueKey('rule-text'), style: TextStyle(color: c.text, fontSize: 15, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 4),
        Text('O seu time e o do adversário seguem a regra. Use um time seu que siga a regra ou um sorteado dentro dela. Toda segunda-feira a regra muda.',
            style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 4),
        m.Text(tr('Vitórias nesta semana: {0}').replaceAll('{0}', '${RuleBattle.wins(UserData.instance.league)}'),
            style: TextStyle(color: c.text, fontWeight: FontWeight.w800, fontSize: 13)),
      ]),
    );
  }
}

/// Desafio semanal: o time da semana e o ranking de quem venceu em menos turnos.
class _WeeklyBattleCard extends StatefulWidget {
  const _WeeklyBattleCard();

  @override
  State<_WeeklyBattleCard> createState() => _WeeklyBattleCardState();
}

class _WeeklyBattleCardState extends State<_WeeklyBattleCard> {
  final _week = League.weekKey();
  // O time da semana (o mesmo sorteio para todos).
  late final Future<List<Member>> _team = TurnBattleSetup.randomTeam(WeeklyBattle.random(_week), difficulty: 'hard');

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    final best = WeeklyBattle.best(UserData.instance.league, _week);
    final logged = AccountSync.instance.uid != null;
    return Container(
      key: const ValueKey('weekly-battle'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        m.Text('🏆 ${tr('Desafio semanal')}', style: TextStyle(color: c.text, fontWeight: FontWeight.w900)),
        Text('Todo mundo enfrenta o mesmo time nesta semana, com sets competitivos. Vença com um dos seus times no menor número de turnos.',
            style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 6),
        FutureBuilder<List<Member>>(
          future: _team,
          builder: (context, snap) => Wrap(spacing: 4, runSpacing: 4, children: [
            for (final mon in snap.data ?? const <Member>[]) SizedBox.square(dimension: 44, child: PokemonSprite(mon.$1, fill: 0.95)),
          ]),
        ),
        if (best != null) ...[
          const SizedBox(height: 4),
          m.Text(tr('Seu recorde: {0} turnos').replaceAll('{0}', '$best'), style: TextStyle(color: c.text, fontWeight: FontWeight.w800, fontSize: 13)),
        ],
        const SizedBox(height: 6),
        if (!logged)
          Text(tr('Entre na conta para aparecer no ranking.'), style: TextStyle(color: c.muted, fontSize: 12))
        else
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: AccountSync.instance.watchRanking(10, 'battle', _week),
            builder: (context, snap) {
              final rows = snap.data ?? const [];
              if (rows.isEmpty) return Text(tr('Ninguém venceu ainda nesta semana.'), style: TextStyle(color: c.muted, fontSize: 12));
              return Column(key: const ValueKey('weekly-ranking'), children: [
                for (var k = 0; k < rows.length; k++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: rows[k]['uid'] == AccountSync.instance.uid ? const Color(0x26F59E0B) : c.card, borderRadius: BorderRadius.circular(6)),
                    child: Row(children: [
                      Expanded(child: m.Text('${k + 1}. ${rows[k]['name']}', style: TextStyle(color: c.text, fontSize: 12))),
                      m.Text(tr('{0} turnos').replaceAll('{0}', '${WeeklyBattle.scoreToTurns((rows[k]['score'] as num).toInt())}'),
                          style: TextStyle(color: c.text, fontSize: 12, fontWeight: FontWeight.bold)),
                    ]),
                  ),
              ]);
            },
          ),
      ]),
    );
  }
}

/// Torre de Batalha: como funciona e o seu recorde.
class _StreakCard extends StatelessWidget {
  final String kind;
  const _StreakCard({required this.kind});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    final best = ((UserData.instance.league[kind] as Map?)?['best'] as num? ?? 0).toInt();
    return Container(
      key: const ValueKey('streak-card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        m.Text('🗼 ${tr('Torre de Batalha')}', style: TextStyle(color: c.text, fontWeight: FontWeight.w900)),
        Text(
            'Seu time contra adversários aleatórios em sequência; a partir da 4ª vitória eles usam sets competitivos. Perdeu, a sequência acaba.',
            style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 4),
        m.Text(tr('Recorde: {0} vitórias seguidas').replaceAll('{0}', '$best'), style: TextStyle(color: c.text, fontWeight: FontWeight.w800, fontSize: 13)),
      ]),
    );
  }
}

/// A região do líder: as insígnias e a Liga (liberada com as insígnias).
class _RegionProgress extends StatelessWidget {
  final Region region;
  final bool enabled;
  final void Function(GymLeader first, Region region) onLeague;
  const _RegionProgress({required this.region, required this.enabled, required this.onLeague});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    final league = UserData.instance.league;
    final have = GymChallenge.badgesOf(league, region);
    final open = GymChallenge.leagueOpen(league, region);
    final order = GymChallenge.leagueOrder(region);
    final halls = [for (final h in league['hall'] as List) if ((h as Map)['region'] == region.region) h].length;
    return Container(
      key: const ValueKey('region-progress'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          m.Text('${tr('Insígnias de {0}').replaceAll('{0}', region.region)}: ${have.length}/${GymChallenge.badgesNeeded(region)}${halls > 0 ? '   🏆 ×$halls' : ''}',
              style: TextStyle(color: c.text, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final l in GymChallenge.regionGyms(region))
              Tooltip(
                message: l.name,
                child: Container(
                  key: ValueKey('badge-${l.id}-${have.contains(l.id) ? 'on' : 'off'}'),
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: have.contains(l.id) ? getColorForType(l.type) : const Color(0x5564748B),
                    border: have.contains(l.id) ? Border.all(color: const Color(0xFFFBBF24), width: 2) : null,
                  ),
                  child: have.contains(l.id) ? const m.Text('★', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)) : null,
                ),
              ),
          ]),
          const SizedBox(height: 8),
          PillButton(
            key: const ValueKey('league-button'),
            label: '🏆 ${tr('Desafiar a Liga de {0}').replaceAll('{0}', region.region)}',
            expand: true,
            gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFDC2626)]),
            onPressed: open && enabled && order.isNotEmpty ? () => onLeague(order.first, region) : null,
          ),
          const SizedBox(height: 4),
          m.Text(
            open
                ? tr('Elite dos Quatro e Campeão em sequência ({0} batalhas). Perdeu, recomeça.').replaceAll('{0}', '${order.length}')
                : tr('Vença os líderes de ginásio para ganhar as insígnias e liberar a Liga.'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// O líder escolhido: o treinador e o time (todos no nível 50, já evoluídos).
class _LeaderCard extends StatelessWidget {
  final GymLeader leader;
  const _LeaderCard({required this.leader});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    final trainer = Trainers.byId(leader.trainer);
    return Container(
      key: const ValueKey('leader-card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          if (trainer != null) TrainerSprite(trainer, box: 84),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                m.Text(leader.name, style: TextStyle(color: c.text, fontWeight: FontWeight.w900, fontSize: 16)),
                Text(leader.kindLabel, style: TextStyle(color: c.muted, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(spacing: 2, runSpacing: 2, children: [
                  for (final id in leader.team) SizedBox.square(dimension: 40, child: PokemonSprite(id, fill: 0.95)),
                ]),
                Text('Time original, já evoluído, todos no nível 50.', style: TextStyle(color: c.muted, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OnlineBattleControl {
  final String uid;
  final Map<String, dynamic> names;
  final int round;
  final List<BattleEvent> events;
  final List<int>? before;
  final bool locked, waitForSwitch;
  final String message;
  final void Function(Map<String, dynamic>) onAction;
  final VoidCallback onClose;

  /// Replay (battle_history_screen.dart): os eventos do começo também passam
  /// na tela, e [onPlayed] avisa quando cada rodada terminou de passar.
  final bool replay;
  final VoidCallback? onPlayed;
  const OnlineBattleControl({required this.round, required this.events, this.before, this.uid = 'me', this.names = const {},
    required this.locked, required this.waitForSwitch, required this.message,
    required this.onAction, required this.onClose, this.replay = false, this.onPlayed});
}

class BattleView extends StatefulWidget {
  final TurnBattle battle;
  final BattleHit hit;
  final double Function(String, List<String>) typeEff;
  final String foeName;
  final VoidCallback onAgain, onExit;
  final OnlineBattleControl? online;

  /// A abertura: os treinadores aparecem, lançam a Poké Ball e os Pokémon saem.
  final bool intro;

  /// O treinador do adversário (id de trainers.json; null: um sorteado).
  final String? foeTrainer;

  /// A batalha acabou (com o treinador do adversário): histórico e replay.
  final void Function(String? foeTrainer)? onFinish;

  /// Jornada (gym_challenge.dart): a música, a mensagem do fim e o próximo desafiante.
  /// A música; sem ela, o tema de batalha da região do primeiro Pokémon do adversário.
  final String? music;
  final String endNote;
  final ({String label, VoidCallback onTap})? next;
  final bool canAgain;

  /// Revanche: a mesma batalha (a mesma semente) de novo.
  final VoidCallback? onRematch;

  /// Pokémon selvagem (Battle Factory): sem treinador do outro lado.
  final bool wild;

  /// O chefe ({name, kind}): a tela VS antes da luta, como no Black & White.
  final Map? vs;

  /// Battle Factory: o seu Pokémon já está em campo (veio da tela da corrida): sem o treinador e a Poké Ball do seu lado.
  final bool keepMine;

  /// Na história do Pokelike: o que o chefe diz quando manda o último Pokémon (a fala daquele momento da trama).
  final List<String> taunt;

  /// Deitado no celular: sem margem em volta (a batalha ocupa a tela inteira).
  final bool edge;
  const BattleView(
      {super.key,
      required this.battle,
      required this.hit,
      required this.typeEff,
      required this.foeName,
      required this.onAgain,
      required this.onExit,
      this.online,
      this.intro = false,
      this.foeTrainer,
      this.onFinish,
      this.music,
      this.endNote = '',
      this.next,
      this.canAgain = true,
      this.onRematch,
      this.wild = false,
      this.vs,
      this.keepMine = false,
      this.taunt = const [],
      this.edge = false});

  @override
  State<BattleView> createState() => BattleViewState();
}

class BattleViewState extends State<BattleView> with TickerProviderStateMixin, RouteAware {
  static const _step = Duration(milliseconds: 1100);
  late final List<int> _active = [widget.battle.activeIndex[0], widget.battle.activeIndex[1]];
  late final List<List<int>> _hp = [
    for (final t in widget.battle.teams) [for (final mon in t) mon.hp]
  ];
  late final List<List<String>> _status = [
    for (final t in widget.battle.teams) [for (final mon in t) mon.status]
  ];
  late final List<bool> _fainted = [for (final s in [0, 1]) widget.battle.active(s).hp <= 0];

  /// Forma na tela (Mega / Gigantamax) e se está dinamaxizado.
  late final List<int?> _form = [for (final s in [0, 1]) widget.battle.active(s).id];
  late final List<bool> _dmax = [for (final s in [0, 1]) widget.battle.active(s).dmax > 0];

  /// Tipo Tera de quem terastalizou ('' se não): brilho de cristal e joia na tela.
  late final List<String> _tera = [for (final s in [0, 1]) _teraOf(widget.battle.active(s))];

  /// Estágios dos atributos de quem está em campo (Swords Dance: Atq +2, +4... até +6).
  late final List<Map<String, int>> _boosts = [for (final s in [0, 1]) Map.of(widget.battle.active(s).boosts)];

  /// Clima na tela (o cenário muda com ele).
  late String _weather = widget.battle.weather;
  late String _terrain = widget.battle.terrain;
  late String _place = widget.battle.place;

  /// A faixa da habilidade em ação (como nos jogos): (lado, Pokémon, habilidade).
  (int, String, String)? _ability;
  /// O tamanho de dentro da caixa de texto (para dividir as falas que não cabem).
  Size _dialogSize = Size.zero;
  TextScaler _dialogScale = TextScaler.noScaling;
  // O registro da batalha (botão 📜, igual ao do site): (tipo, lado, texto), com tipo 'turn', 'text' ou 'hp'.
  final List<(String, int, String)> _log = [];
  int _turnNo = 1;
  // Para o resumo do fim: dano causado e recebido e nocautes de cada Pokémon ((lado, índice) → números).
  final Map<(int, int), List<int>> _stats = {};
  (int, int)? _lastAttacker;
  // Os nocautes em ordem (para a análise do fim: battle_analysis.dart).
  final List<BattleKo> _kos = [];
  List<int> _statOf(int side, int index) => _stats.putIfAbsent((side, index), () => [0, 0, 0]);
  void _note(String kind, int side, String text) => _log.add((kind, side, text));
  void _noteHp(int side, int index, int hp) {
    final mon = _b.teams[side][index];
    final diff = hp - _hp[side][index];
    if (diff == 0 || mon.maxHp <= 0) return;
    if (diff < 0) {
      _statOf(side, index)[1] += -diff;
      final by = _lastAttacker;
      if (by != null && by.$1 != side) _statOf(by.$1, by.$2)[0] += -diff;
    }
    final pct = (diff.abs() / mon.maxHp * 100).round();
    _note('hp', side, '${mon.name}: ${diff < 0 ? '−' : '+'}${diff.abs()} HP ($pct%) → ${hp < 0 ? 0 : hp}/${mon.maxHp}');
  }

  late String _text = widget.wild ? _wildIntro(widget.battle.active(1)) : widget.foeName.isNotEmpty ? tr('{0} quer batalhar!').replaceAll('{0}', widget.foeName) : tr('Um treinador quer batalhar!');
  bool _busy = false;
  String _menu = 'main'; // main | fight | party | bag | rotate

  /// Batalha de Rotação: quem vai girar para a frente (os golpes dele aparecem e ele ataca no mesmo turno).
  int? _rotatePick;
  String? _item; // item da Bolsa escolhido (falta escolher em quem)
  int? _summary; // os dados de quem (na tela do time)

  /// Os dados de um Pokémon do seu time (o motor dá os atributos, a habilidade e o item).
  SummaryData _summaryOf(int i) => summaryOf(_b, 0, i);

  /// O tocado na tela do time (as opções TROCAR / DADOS / CANCELAR ficam nos botões de baixo).
  int? _partyPick;

  /// O item tocado na Bolsa (USAR fica nos botões de baixo).
  String? _bagPick;
  String? _gimmickPick;
  int? _gimmickMon;
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  // O golpe supereficaz: a tela para um instante e dá um soco de zoom. Igual ao site.
  late final _punch = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  // O brilho no chão quando o Pokémon sai da Poké Ball (o lado e uma chave para recomeçar). Igual ao site.
  (int, int)? _glow;

  /// A câmera viva do Black & White 2: enquanto você escolhe, ela aproxima e afasta devagar; para (suave) quando a
  /// ação começa. Nos testes, parada. Igual ao site (idleCam).
  static final bool _idleCamOff = Platform.environment.containsKey('FLUTTER_TEST');
  static const _idleCamZoom = 0.03;
  late final _idleCam = AnimationController(vsync: this, duration: const Duration(milliseconds: 7000));
  double _idleAmp = 0;

  /// O HP dos adversários que a barra de XP já contou: ela só enche no "ganhou X de XP" (como no Black & White).
  late List<int> _expFoe = [for (final m in widget.battle.teams[1]) m.hp];
  // A animação nova de cada golpe (como no port de Black & White): o plano dele e o tempo correndo.
  MoveFxPlan? _fxPlan;
  late final _fxCtl = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  bool _fxReady = BattleFx.ready;
  int _flash = 0;

  /// A transformação em andamento (lado, 'mega' | 'dmax' | 'tera', contador): a aura em volta do Pokémon.
  (int, String, int)? _morph;

  /// O chefe já falou ao mandar o último Pokémon (só uma vez).
  bool _lastWords = false;

  /// O treinador ao lado do Pokémon dele quando fala no meio da batalha: 'in' entrando/falando, 'out' saindo.
  String? _talker;

  /// O treinador adversário reagindo no canto (bravo quando perde um Pokémon, contente no supereficaz): o humor, a
  /// chave e se está saindo. Igual ao site.
  (String, int, bool)? _react;

  /// O último Pokémon do chefe: a música acelera e a borda do campo fica vermelha (como no Black & White 2). Igual ao site.
  bool _lastStand = false;

  void _showReact(String? mood) {
    if (mood == null || !AppSettings.instance.battleAnims) return;
    final key = ++_impactKey;
    setState(() => _react = (mood, key, false));
    _wait(reactMs - 380).then((_) => mounted && _react?.$2 == key ? setState(() => _react = (mood, key, true)) : null);
    _wait(reactMs).then((_) => mounted && _react?.$2 == key ? setState(() => _react = null) : null);
  }

  /// O impacto do golpe (onde, a cor do tipo, contador) e a cor do último golpe que acertou.
  (Point<double>, Color, int)? _impact;
  int _impactKey = 0;

  /// O corte do golpe crítico e os números de dano (onde o último golpe acertou). Igual ao site.
  final List<(Point<double>, int, int)> _pops = [];
  Point<double>? _lastAt;
  (Point<double>, int)? _critStamp;
  Color? _lastHit;

  /// O brilho de quem é shiny ao entrar (lado, contador).
  (int, int)? _shine;
  int _shineCount = 0;

  /// As partículas da Poké Ball ao abrir (lado, bola, contador). Igual ao site.
  (int, String, int)? _burst;
  int _burstCount = 0;
  int _morphCount = 0;

  /// Como nos jogos: a aura envolve o Pokémon, ele muda no meio dela e ela some.
  /// O tema épico que já está tocando (mega_theme ou dmax_theme): troca só uma vez para cada.
  String? _epic;
  void _epicMusic(String track) {
    if (_epic == track) return;
    _epic = track;
    BattleSounds.startMusic(track, this);
  }

  Future<void> _transform(int side, String kind, VoidCallback change, {bool sound = true}) async {
    setState(() => _morph = (side, kind, ++_morphCount));
    if (sound) BattleSounds.play('throw', volume: 0.5);
    await _wait(700);
    if (!mounted) return;
    setState(() {
      _flash++;
      change();
    });
    await _wait(650);
    if (mounted) setState(() => _morph = null);
  }
  Completer<void>? _skip;
  final _sprites = [GlobalKey<_SpriteState>(), GlobalKey<_SpriteState>()];

  /// O meio do corpo de quem está em campo (em % do campo): os golpes saem dele e acertam o outro,
  /// seja ele pequeno ou grande (pela altura, como o sprite é desenhado), no Dinamax e na plataforma do lugar.
  Point<double> _centerOf(int side) {
    final id = _form[side] ?? _b.active(side).id;
    final scale = battleScale(battleHeights[id]) * (_dmax[side] ? (side == 0 ? 1.35 : 1.15) : 1);
    // O campo é 4:3 (altura = 0,75 da largura); o sprite fica embaixo e no meio da caixa dele.
    if (side == 0) return Point(30, 100 - 22 - 0.58 / 0.75 * 100 * 0.95 * 0.42 * scale);
    final scene = battleScene(_b.scene, _b.seed);
    return Point(76, 100 - foeBottom(scene) * 100 - 0.26 / 0.75 * 100 * 0.95 * 0.45 * scale);
  }
  (FxPlan, Color, int)? _fx; // animação do golpe na tela
  int _fxKey = 0;

  /// A animação de cada golpe (estilo, símbolo e variação).
  Map<String, dynamic>? _anims;
  Future<void> _onlineQueue = Future.value();

  /// Os treinadores da abertura: o seu (de costas) e o do adversário.
  // "generic:<semente>:<lugar>": um treinador comum (de rota) que faz sentido no lugar, nunca um líder ou um personagem importante.
  late final Trainer? _rawCoach = widget.wild
      ? null
      : widget.foeTrainer?.startsWith('generic:') == true
          ? Trainers.generic(int.tryParse(widget.foeTrainer!.split(':')[1]) ?? 0, widget.foeTrainer!.split(':').elementAtOrNull(2))
          : widget.foeTrainer != null
              ? Trainers.byId(widget.foeTrainer)
              : Trainers.random();

  /// O treinador comum com nome e fala (como nos jogos: "Youngster Joel"; a fala antes e quando perde). Igual ao site.
  late final ({String name, String intro, String beat})? _persona = _rawCoach != null && widget.foeTrainer?.startsWith('generic:') == true
      ? Trainers.persona(_rawCoach, int.tryParse(widget.foeTrainer!.split(':')[1]) ?? 0)
      : null;
  Trainer? get _coach => _rawCoach;
  String? get _coachName => _persona?.name ?? _rawCoach?.name;
  late final Trainer? _myTrainer = Trainers.mine;

  /// A tela VS no começo da batalha contra treinador, chefe e online, com o nome de quem joga; tocar pula. Contra
  /// Pokémon selvagem não tem (ele aparece direto, como nos jogos). Igual ao site.
  late bool _vsOn = (widget.intro || widget.online != null) && widget.battle.turn <= 1 && !widget.wild;
  late final Map _vsInfo = widget.vs?['name'] != null && _vsKinds.containsKey(widget.vs?['kind'])
      ? widget.vs!
      : widget.wild
          ? {'kind': 'wild', 'name': widget.battle.teams[1][widget.battle.activeIndex[1]].name}
          : {'kind': widget.online != null ? 'online' : 'trainer', 'name': widget.foeName.isNotEmpty ? widget.foeName : _coachName ?? tr('Treinador')};
  final _vsSkip = Completer<void>();
  bool _introOn = false;
  bool _finished = false;
  bool _foeGone = false, _meGone = false;
  int _backFrame = 0;

  /// Cada Pokémon: '' na tela, 'hidden' dentro da Poké Ball, 'release' saindo, 'recall' voltando.
  final List<String> _poke = ['', ''];

  /// A Poké Ball de cada lado: 'throw' (lançada) ou 'open' (abrindo na plataforma).
  final List<String?> _ball = [null, null];

  /// Qual Poké Ball cada lado jogou (o sprite dela, como no Black & White).
  // A sua Poké Ball: a escolhida na loja de cosméticos da Battle Factory (senão, a Poké Ball).
  final List<String> _ballKind = ['${currentFactory()['ball'] ?? 'poke-ball'}', 'poke-ball'];

  @override
  void initState() {
    super.initState();
    // A velocidade escolhida (⏩ na faixa): as animações andam nela enquanto a batalha está aberta.
    BattleSpeed.enter();
    if (_b.mode != 'singles') return;
    // Contra o computador: depois de derrubar o Pokémon dele, pergunta se quer trocar (estilo "Troca";
    // nas Configurações dá para escolher o "Fixo", sem a pergunta).
    if (widget.online == null) _b.shift = AppSettings.instance.battleStyle != 'set' && !_b.noShift;
    // No celular a batalha é sempre deitada e em tela cheia (como no port de Black & White). Igual ao site.
    PhoneOrientation.landscape();
    // A música da batalha (para quando sai da tela).
    if (_b.winner == null) BattleSounds.startMusic(widget.music ?? GymChallenge.musicOf(null, foe: _b.active(1).id, seed: _b.seed ?? 0), this);
    LocalDatabase.instance.moveAnims().then((t) => _anims = t).catchError((_) => <String, dynamic>{});
    BattleFx.load().then((_) {
      if (mounted && BattleFx.ready != _fxReady) setState(() => _fxReady = BattleFx.ready);
    });
    // Começo: as habilidades de clima de quem entrou (Drizzle, Drought...).
    _menu = _b.needSwitch ? 'party' : 'main';
    _summary = null;
    final online = widget.online;
    if (online != null) {
      // Online (sem a abertura): a tela VS some sozinha (ou com um toque).
      if (_vsOn) Future.any([_wait(2000), _vsSkip.future]).then((_) => mounted ? setState(() => _vsOn = false) : null);
      // Replay: a primeira rodada (o começo da batalha) também passa na tela.
      if (online.replay) {
        _busy = true;
        _onlineQueue = _onlineQueue.then((_) async {
          await _wait(300);
          if (mounted) await _play(online.events, online.before);
          if (mounted) online.onPlayed?.call();
        });
      }
      return;
    }
    _introOn = widget.intro;
    // Com a abertura, quem entrou já saiu da Poké Ball nela: sem repetir o "enviou".
    final opening = [
      for (final e in _b.start())
        if (!_introOn || (e.t != 'switch' && e.key != 'go' && e.key != 'foeSent')) e
    ];
    if (_introOn) {
      _poke.setAll(0, [widget.keepMine ? '' : 'hidden', 'hidden']);
      if (widget.keepMine) _meGone = true;
      // No selvagem, a caixa fica vazia até ele aparecer (como no Black & White, o texto vem junto com ele). Igual ao site.
      if (widget.wild) _text = '';
      _busy = true;
      _runIntro().then((_) {
        if (!mounted) return;
        if (opening.isNotEmpty) {
          _play(opening);
        } else {
          setState(() => _busy = false);
        }
      });
    } else if (opening.isNotEmpty) {
      _busy = true;
      _wait((_step.inMilliseconds * AppSettings.instance.textFactor).round()).then((_) => mounted ? _play(opening) : null);
    }
  }

  /// A Poké Ball abre na plataforma e o Pokémon sai dela.
  /// As cenas como no Black & White (mesma câmera e efeitos dos golpes): 'sendout' (a Poké Ball voa e abre),
  /// 'recall' (o raio vermelho) e 'faint' (desmaio). Devolve false quando não dá (sem os dados): usa a de antes.
  /// A bola de quem entra: a da captura dele (Battle Factory) ou a escolhida nos cosméticos. Igual ao site.
  String _ballOf(int side) => side == 0 ? (_b.teams[0][_active[0]].ball ?? _ballKind[0]) : 'poke-ball';

  Future<bool> _playScene(String kind, int side) async {
    if (!_fxReady || !mounted || !AppSettings.instance.battleAnims) return false;
    final near = _form[0] ?? _b.teams[0][_active[0]].id, far = _form[1] ?? _b.teams[1][_active[1]].id;
    if (_portStage(near, far, _b.teams[0][_active[0]].shiny, _b.teams[1][_active[1]].shiny) == null) return false;
    final p = BattleFx.scene(kind: kind, side: side, near: near, far: far, seed: (_turnNo * 7 + side) % 997, ball: _ballOf(side));
    if (p == null) return false;
    if (kind == 'sendout') BattleSounds.play('open');
    if (kind == 'recall') BattleSounds.play('recall');
    // O som do status (queimou, envenenou, paralisado, dormindo, congelado, confuso). Igual ao site.
    if (_statusEmoji.containsKey(kind)) BattleSounds.play('status_$kind');
    // Sai da Poké Ball: o sprite já existe (escondido pela cena até a bola abrir).
    setState(() {
      _fxPlan = p;
      if (kind == 'sendout') {
        _ball[side] = null;
        _poke[side] = '';
        _glow = (side, (_glow?.$2 ?? 0) + 1);
      }
    });
    _fxCtl.duration = Duration(milliseconds: max(1, BattleSpeed.ms(p.dur.round())));
    try {
      await _fxCtl.forward(from: 0).orCancel;
    } catch (_) {
      // Cancelado (saiu da batalha).
    }
    if (!mounted) return true;
    // Voltou para a Poké Ball ou desmaiou: continua fora (no mesmo quadro em que a cena acaba).
    setState(() {
      _fxPlan = null;
      if (kind == 'recall') _poke[side] = 'hidden';
      if (kind == 'faint') _fainted[side] = true;
    });
    if (kind == 'sendout') {
      setState(() => _burst = (side, _ballOf(side), ++_burstCount));
      await _sparkleIfShiny(side);
    }
    return true;
  }

  Future<void> _release(int side) async {
    BattleSounds.play('open');
    setState(() => _ball[side] = 'open');
    await _wait(260);
    if (!mounted) return;
    setState(() {
      _ball[side] = null;
      _poke[side] = 'release';
      _burst = (side, _ballOf(side), ++_burstCount);
    });
    await _wait(420);
    if (mounted) setState(() => _poke[side] = '');
    await _sparkleIfShiny(side);
  }

  /// Shiny entrando: estrelinhas em volta dele e o som de brilho, como nos jogos.
  Future<void> _sparkleIfShiny(int side) async {
    // O grito de quem entra (como nos jogos).
    if (mounted) BattleSounds.cry(_b.teams[side][_active[side]].id);
    if (!mounted || !_b.teams[side][_active[side]].shiny) return;
    BattleSounds.play('shiny', volume: 0.7);
    setState(() => _shine = (side, ++_shineCount));
    await _wait(900);
    if (mounted) setState(() => _shine = null);
  }

  /// A abertura: os treinadores aparecem, lançam a Poké Ball e os Pokémon saem.
  Future<void> _runIntro() async {
    if (_vsOn) {
      await Future.any([_wait(_vsTime(_coach, widget.vs?['name'] != null ? 2200 : 1600)), _vsSkip.future]);
      if (!mounted) return;
      setState(() => _vsOn = false);
    }
    await _wait(700);
    if (!mounted) return;
    if (widget.foeName.isEmpty && _coach != null) {
      setState(() => _text = tr('{0} quer batalhar!').replaceAll('{0}', _coachName!) + (_persona != null ? ' “${tr(_persona.intro)}”' : ''));
    }
    _note('text', 1, _text);
    await _wait(1100);
    if (!mounted) return;
    final who = widget.foeName.isNotEmpty ? widget.foeName : _coachName ?? tr('O adversário');
    if (widget.wild) {
      // Selvagem: ele já está ali, sem Poké Ball. Como no Black & White: primeiro a silhueta escura, depois a cor (com o grito).
      setState(() {
        _foeGone = true;
        _poke[1] = 'reveal';
      });
      await _wait(650);
      if (!mounted) return;
      setState(() {
        _text = _wildIntro(_b.active(1));
        _note('text', 1, _text);
      });
      await _sparkleIfShiny(1);
      await _wait(900);
      if (mounted && _poke[1] == 'reveal') setState(() => _poke[1] = '');
    } else {
      setState(() {
        _text = tr('{0} enviou {1}!').replaceAll('{0}', who).replaceAll('{1}', _b.active(1).name);
        _note('text', 1, _text);
        _foeGone = true;
      });
      BattleSounds.play('throw');
      // O treinador saiu: a Poké Ball voa, abre e o Pokémon sai (a cena nova); sem ela, a de antes.
      await _wait(380);
      if (!mounted) return;
      if (!await _playScene('sendout', 1)) {
        setState(() => _ball[1] = 'throw');
        await _wait(520);
        if (!mounted) return;
        await _release(1);
      }
    }
    if (!mounted) return;
    if (widget.keepMine) {
      setState(() => _introOn = false);
      return;
    }
    setState(() => _text = tr('Vai, {0}!').replaceAll('{0}', _b.active(0).name));
    _note('text', 0, _text);
    for (var f = 1; f < 5; f++) {
      setState(() => _backFrame = f);
      await _wait(90);
      if (!mounted) return;
    }
    setState(() => _meGone = true);
    BattleSounds.play('throw');
    if (!await _playScene('sendout', 0)) {
      setState(() {
        _ballKind[0] = _ballOf(0);
        _ball[0] = 'throw';
      });
      await _wait(520);
      if (!mounted) return;
      await _release(0);
    }
    if (mounted) setState(() => _introOn = false);
  }

  @override
  void didUpdateWidget(covariant BattleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_b.mode != 'singles') return;
    final online = widget.online;
    if (online == null || online.round == oldWidget.online?.round) return;
    _busy = true;
    _onlineQueue = _onlineQueue.then((_) async {
      if (mounted) await _play(online.events, online.before);
      if (mounted) online.onPlayed?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      BattleSounds.routes.unsubscribe(this);
      BattleSounds.routes.subscribe(this, route);
    }
  }

  // Outra tela abriu por cima da batalha: a música pausa; voltou, continua.
  @override
  void didPushNext() => BattleSounds.setCovered(true, this);
  @override
  void didPopNext() => BattleSounds.setCovered(false, this);

  bool _lowHpOn = false;

  @override
  void dispose() {
    if (_lowHpOn) BattleSounds.alarm(false);
    BattleSpeed.leave();
    for (final t in _timers) {
      t.cancel();
    }
    _shake.dispose();
    _punch.dispose();
    _idleCam.dispose();
    _fxCtl.dispose();
    BattleSounds.routes.unsubscribe(this);
    BattleSounds.musicSpeed(1);
    BattleSounds.stopMusic(this);
    if (_b.mode == 'singles') PhoneOrientation.leaveLandscape();
    super.dispose();
  }

  /// Voltar no meio da batalha: pergunta antes de sair.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da batalha?'),
        content: const Text('A batalha em andamento será perdida.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Continuar batalhando')),
          FilledButton(key: const ValueKey('confirm-leave'), onPressed: () => Navigator.pop(context, true), child: const Text('Sair')),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    BattleSounds.stopMusic(this);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _b.winner != null || widget.online?.replay == true,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        // Deitado (celular na horizontal): a batalha e o registro lado a lado, sem o botão 📜.
        child: DsLayout.lying(context)
            ? _battleBody(context)
            : MediaQuery.orientationOf(context) == Orientation.landscape && _b.mode == 'singles'
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _battleBody(context)),
                const SizedBox(width: 12),
                SizedBox(
                  key: const ValueKey('battle-log-side'),
                  width: 300,
                  height: MediaQuery.sizeOf(context).height - 110,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: SiteColors.of(context).card, borderRadius: BorderRadius.circular(16), border: Border.all(color: SiteColors.of(context).line)),
                    child: _logList(context, padding: const EdgeInsets.all(12), newestFirst: true),
                  ),
                ),
              ])
            // Em pé: o botão 📜 do registro fica na faixa do campo (_FieldBar).
            : _battleBody(context),
      );

  /// O botão 📜 do registro na faixa: só em pé (deitado, o registro já fica ao lado).
  VoidCallback? _logButton(BuildContext context) =>
      DsLayout.lying(context) || MediaQuery.orientationOf(context) == Orientation.landscape && _b.mode == 'singles' ? null : _showLog;

  /// O registro da batalha (e, no fim, o resumo) numa folha que sobe de baixo.
  void _showLog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, scroll) => _logList(context, controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24)),
      ),
    );
  }

  /// O resumo (no fim) e o registro: na folha do botão 📜 e ao lado da batalha deitada.
  /// [newestFirst]: o mais novo em cima (ao lado da batalha, sem precisar rolar).
  Widget _logList(BuildContext context, {ScrollController? controller, EdgeInsets padding = EdgeInsets.zero, bool newestFirst = false}) {
    final c = SiteColors.of(context);
    final log = newestFirst ? _log.reversed : _log;
    return ListView(controller: controller, padding: padding, children: [
            if (_b.winner != null) ...[_BattleSummary(battle: _b, stats: _stats, turns: _turnNo - 1, kos: _kos), const Divider(height: 28)],
            Text(tr('Registro da batalha'), style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final (kind, side, text) in log)
              kind == 'turn'
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 4),
                      child: Row(children: [
                        Expanded(child: Divider(color: c.line)),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: m.Text(text.toUpperCase(), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2))),
                        Expanded(child: Divider(color: c.line)),
                      ]),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 6, right: 8),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: side == 0 ? const Color(0xFF38BDF8) : side == 1 ? const Color(0xFFF87171) : kind == 'field' ? const Color(0xFFA3E635) : Colors.transparent),
                        ),
                        Expanded(
                          child: m.Text(text,
                              style: TextStyle(color: kind == 'hp' ? c.text : c.muted, fontSize: kind == 'hp' ? 12 : 14, fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                      ]),
                    ),
          ]);
  }

  /// Esperas da animação: canceladas quando a tela fecha (nada fica rodando).
  final Set<Timer> _timers = {};
  /// Toca o golpe: a câmera move o campo, os efeitos são desenhados por cima e os sprites mudam (fxPlan).
  Future<void> _playFx(MoveFxPlan p) async {
    // Um golpe por vez: o anterior termina antes.
    await _fxRunning;
    if (!mounted) return;
    setState(() => _fxPlan = p);
    _fxCtl.duration = Duration(milliseconds: max(1, BattleSpeed.ms(p.dur.round())));
    final done = () async {
      try {
        await _fxCtl.forward(from: 0).orCancel;
      } catch (_) {
        // Cancelado (saiu da batalha).
      }
      if (mounted && identical(_fxPlan, p)) setState(() => _fxPlan = null);
    }();
    _fxRunning = done;
    // O dano (a vida caindo) começa no impacto, não depois da animação inteira (a volta e o piscar terminam por cima).
    final hit = p.hitMs;
    if (hit == null || hit >= p.dur - 50) return done;
    await _wait(hit.round() + 120);
  }

  /// A animação do golpe que ainda está terminando (a próxima espera por ela).
  Future<void> _fxRunning = Future.value();

  /// Onde ficam os dois como no port (guardado: muda só quando troca o Pokémon). Null sem os dados ou sem o GIF.
  ({FxSpot near, FxSpot far})? _stageVal;
  String? _stageKey;
  ({FxSpot near, FxSpot far})? _portStage(int near, int far, bool nearShiny, bool farShiny) {
    if (!_fxReady) return null;
    final key = '$near-$far-$nearShiny-$farShiny';
    if (key == _stageKey) return _stageVal;
    _stageKey = key;
    final sprites = AnimatedSprites.instance;
    // O seu de costas: a imagem de costas (animada ou parada) ou, sem ela, a de frente espelhada (os Gigantamax).
    final ok = (sprites.battleSource(near, shiny: nearShiny, back: true) ?? sprites.source(near, shiny: nearShiny)) != null && sprites.source(far, shiny: farShiny) != null;
    _stageVal = ok ? BattleFx.stage(near, far) : null;
    return _stageVal;
  }

  /// A sombra do Pokémon (como no Black & White 2): o mesmo desenho animado, preto e deitado no chão logo abaixo dos pés.
  /// Anda junto quando ele avança ou recua no golpe; quando ele salta, fica no chão; some no piscar branco e quando ele
  /// desmaia. Quanto escurece: o lugar, o clima e a hora (shadowAlpha). Igual ao site.
  Widget _portShadow(int side, double f, FxSpot spot, BattleMon mon, int id, String scene) {
    final alpha = shadowAlpha(scene, _weather);
    if (alpha <= 0) return const SizedBox.shrink();
    final v = SpriteVariant.of(id, _spriteVariant(id, mon));
    final back = side == 0;
    final src = AnimatedSprites.instance.battleSource(id, shiny: mon.shiny, back: back, variant: v) ?? (back ? AnimatedSprites.instance.source(id, shiny: mon.shiny, variant: v) : null);
    if (src == null) return const SizedBox.shrink();
    final mirrored = back && AnimatedSprites.instance.battleSource(id, shiny: mon.shiny, back: true, variant: v) == null;
    final feet = ((spot.ground - spot.top) / spot.boxH).clamp(0.0, 1.0);
    Widget img = Image.network(src.url, fit: BoxFit.fill, filterQuality: FilterQuality.none, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    if (mirrored) img = Transform.flip(flipX: true, child: img);
    final shade = IgnorePointer(
      child: Transform(
        alignment: Alignment(0, feet * 2 - 1),
        // Deitada no chão, logo abaixo dos pés (o desenho de ponta-cabeça e achatado).
        transform: Matrix4.diagonal3Values(1, -0.22, 1),
        child: ColorFiltered(colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: alpha), BlendMode.srcIn), child: img),
      ),
    );
    return AnimatedOpacity(
      opacity: _fainted[side] ? 0 : 1,
      duration: const Duration(milliseconds: 500),
      child: AnimatedBuilder(
        animation: _fxCtl,
        child: shade,
        builder: (context, child) {
          final p = _fxPlan;
          if (p == null) return child!;
          final look = BattleFx.sprite(p, (side == p.from) ? 'A' : 'T', _fxMs);
          if (look.hidden || look.white) return const SizedBox.shrink();
          // Anda para os lados com ele (o avanço e o recuo do golpe), mas não sobe quando ele salta; some quando ele afunda.
          return Opacity(opacity: (look.alpha * (1 - look.sink)).clamp(0.0, 1.0), child: Transform.translate(offset: Offset(look.dx * f, 0), child: child));
        },
      ),
    );
  }

  /// O sprite durante o golpe: anda, estica, fica da cor do golpe, pisca branco ou some (BattleFx.sprite).
  Widget _fxLook(int side, double f, Widget child) => AnimatedBuilder(
        animation: _fxCtl,
        child: child,
        builder: (context, child) {
          final p = _fxPlan;
          if (p == null) return child!;
          final look = BattleFx.sprite(p, (side == p.from) ? 'A' : 'T', _fxMs);
          Widget out = child!;
          if (look.tint != null && look.tintA > 0) {
            out = ColorFiltered(colorFilter: ColorFilter.mode(_fxColor(look.tint!).withValues(alpha: look.tintA.clamp(0.0, 1.0)), BlendMode.srcATop), child: out);
          }
          if (look.white) out = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: out);
          // Desmaio: afunda no chão, cortado na linha dos pés. Sempre na mesma árvore (só corta quando afunda),
          // para o sprite não ser remontado no meio do golpe.
          final sink = look.sink;
          final sunk = out;
          out = ClipRect(
            clipBehavior: sink > 0 ? Clip.hardEdge : Clip.none,
            child: LayoutBuilder(builder: (context, c) => Transform.translate(offset: Offset(0, sink * (c.maxHeight.isFinite ? c.maxHeight : 96)), child: sunk)),
          );
          return Opacity(
            opacity: look.hidden ? 0 : look.alpha.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(look.dx * f, look.dy * f),
              child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(look.sx, look.sy, 1), child: out),
            ),
          );
        },
      );

  /// A HUD some durante o golpe e volta depois (BattleFx.hud).
  Widget _fxHud(Widget child) => AnimatedBuilder(
        animation: _fxCtl,
        child: child,
        builder: (context, child) => _fxPlan == null ? child! : Opacity(opacity: BattleFx.hud(_fxPlan!, _fxMs).clamp(0.0, 1.0), child: child),
      );

  static Color _fxColor(String hex) {
    var h = hex.substring(1);
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    return Color(0xFF000000 | int.parse(h, radix: 16));
  }

  /// O tempo do golpe agora (em ms do plano).
  double get _fxMs => _fxPlan == null ? 0 : _fxCtl.value * _fxPlan!.dur;

  Future<void> _wait(int ms) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(Duration(milliseconds: BattleSpeed.ms(ms)), () {
      _timers.remove(timer);
      done.complete();
    });
    _timers.add(timer);
    return done.future;
  }

  TurnBattle get _b => widget.battle;

  /// No selvagem, como no Black & White: "Fulano selvagem desmaiou!" (não "inimigo"). Igual ao site.
  static const _wildLines = {'fainted': '{0} selvagem desmaiou!'};

  String _format(BattleEvent e) {
    final (base, args) = TurnBattle.lineOf(e);
    final first = e.args.firstOrNull;
    final line = widget.wild && first is (int, String) && first.$1 == 1 && _wildLines.containsKey(e.key) ? _wildLines[e.key]! : base;
    var text = tr(line);
    for (var i = 0; i < args.length; i++) {
      // Nomes dos atributos (Ataque, Defesa...) também são traduzidos.
      text = text.replaceFirst('{$i}', statNames.containsValue(args[i]) ? tr(args[i]) : args[i]);
    }
    return text;
  }

  /// [before]: o id de cada lado antes do turno (o motor já mudou a Mega; a tela muda no evento).
  Future<void> _play(List<BattleEvent> events, [List<int>? before]) async {
    setState(() {
      _busy = true;
      if (before != null) {
        for (final s in [0, 1]) {
          if (!_dmax[s]) _form[s] = before[s];
        }
      }
    });
    try {
    String? lastEffect;
    if (events.any((e) => e.t == 'attack')) _note('turn', -1, tr('Turno {0}').replaceAll('{0}', '${_turnNo++}'));
    for (final e in events) {
      if (!mounted) return;
      if (e.t == 'attack') _lastAttacker = (e.side, _active[e.side]);
      if (e.t == 'faint' && _lastAttacker != null && _lastAttacker!.$1 != e.side) _statOf(_lastAttacker!.$1, _lastAttacker!.$2)[2]++;
      if (e.t == 'faint') _kos.add((turn: max(1, _turnNo - 1), side: e.side, by: _lastAttacker != null && _lastAttacker!.$1 != e.side ? _lastAttacker : null));
      // Som de cada evento (golpe, super efetivo, desmaio, atributos, cura).
      if (e.t == 'text' && (e.key == 'super' || e.key == 'weak')) lastEffect = e.key;
      final sound = BattleSounds.of(e, lastEffect);
      if (sound != null) BattleSounds.play(sound);
      // Supereficaz: a tela para um instante (hit-stop), dá um soco de zoom e o celular vibra.
      if (e.t == 'hp' && lastEffect == 'super' && AppSettings.instance.battleAnims) {
        await Future.delayed(const Duration(milliseconds: 110));
        if (!mounted) return;
        _punch.forward(from: 0);
        UiFeedback.buzz();
      }
      if (e.t == 'hp') _showReact(trainerMood('hp', e.side, lastEffect, coach: _coach != null, talking: _talker != null));
      if (e.t == 'hp') lastEffect = null;
      switch (e.t) {
        case 'attack':
          // Cada golpe com a sua animação (move_anims.json + move_anim.dart), nas cores do tipo:
          // os de status também (Swords Dance sobe, Toxic no alvo, Rain Dance no campo...).
          final entry = _anims?[e.slug];
          final rules = _b.active(e.side).moves.where((m) => m.slug == e.slug).firstOrNull?.rules;
          final self = rules?['t'] == 'self' || rules?['h'] != null;
          final kind = entry is List
              ? '${entry[0]}'
              : e.category == 'status'
                  ? (self ? 'boost' : 'status')
                  : moveAnim(e.slug, e.type, e.category);
          final variant = entry is List ? (entry[2] as num).toInt() : 0;
          // A animação nova (como no Black & White): câmera, fases, efeitos desenhados saindo da boca ou da frente.
          // (Só com os Pokémon no lugar do port: sem o sprite animado de um deles, eles ficam onde ficavam antes e o
          // golpe novo, que mira o lugar do port, erraria o alvo. Aí vai a animação de antes, que mira onde eles estão.)
          final near = _form[0] ?? _b.teams[0][_active[0]].id, far = _form[1] ?? _b.teams[1][_active[1]].id;
          if (_fxReady && AppSettings.instance.battleAnims && _portStage(near, far, _b.teams[0][_active[0]].shiny, _b.teams[1][_active[1]].shiny) != null) {
            final p = BattleFx.plan(
              slug: e.slug,
              type: e.type,
              category: e.category,
              from: e.side,
              near: near,
              far: far,
              self: self,
              entry: entry is List ? entry : null,
              seed: _turnNo,
              boosts: _b.active(e.side).boosts,
            );
            if (p != null) {
              if (e.category != 'status') _lastHit = getColorForType(e.type);
              await _playFx(p);
              if (!mounted) return;
              continue;
            }
          }
          final plan = fxPlan(kind, e.type, e.side, _centerOf(e.side), _centerOf(1 - e.side), entry is List ? '${entry[1]}' : null, variant);
          if (!selfKinds.contains(kind)) _sprites[e.side].currentState?.lunge(dash: contactKinds.contains(kind));
          setState(() => _fx = (plan, getColorForType(e.type), ++_fxKey));
          if (e.category != 'status') _lastHit = getColorForType(e.type);
          if (plan.shake) _shake.forward(from: 0);
          if (plan.flash) _wait(250).then((_) => mounted ? setState(() => _flash++) : null);
          await _wait(plan.duration + 80);
          if (!mounted) return;
          setState(() => _fx = null);
        case 'status':
          setState(() => _status[e.side][_active[e.side]] = e.type);
        case 'heal':
          _noteHp(e.side, e.index, e.value);
          setState(() {
            _hp[e.side][e.index] = e.value;
            if (e.index == _active[e.side]) _fainted[e.side] = false;
          });
          await _wait(500);
        case 'miss':
          // Errou: quem ataca dá o passo à toa, o alvo pula de lado e sobe um "Errou!" pequeno (o pop com 0). Igual ao site.
          _sprites[e.side].currentState?.lunge();
          _sprites[1 - e.side].currentState?.dodge();
          if (AppSettings.instance.battleAnims) {
            final pop = (_centerOf(1 - e.side), 0, ++_impactKey);
            setState(() {
              if (_pops.length > 3) _pops.removeAt(0);
              _pops.add(pop);
            });
            _wait(1000).then((_) => mounted ? setState(() => _pops.remove(pop)) : null);
          }
          await _wait(420);
        case 'text':
          // Golpe crítico: o clarão e a tela tremendo.
          if (e.key == 'crit') {
            setState(() {
              _flash++;
              // O carimbo "CRÍTICO!" estoura em cima de quem levou o golpe (o HP vem antes do texto) e some subindo. Igual ao site.
              if (AppSettings.instance.battleAnims) _critStamp = (_lastAt ?? const Point(76.0, 44.0), ++_impactKey);
            });
            final stamp = _critStamp;
            if (stamp != null) _wait(950).then((_) => mounted && _critStamp == stamp ? setState(() => _critStamp = null) : null);
            _shake.forward(from: 0);
            UiFeedback.buzz();
          }
          // Item segurado em ação (Leftovers, Sitrus Berry, Focus Sash...): a mesma faixa das habilidades, com o texto junto.
          if (const {'ateItem', 'itemUsedUp', 'itemActive', 'healedBy', 'itemShow'}.contains(e.key) && e.args.length > 1 && e.args.first is (int, String)) {
            final who = e.args.first as (int, String);
            final shown = (who.$1, who.$2, '🎒 ${e.args[1]}');
            setState(() => _ability = shown);
            Future.delayed(const Duration(milliseconds: 2200), () {
              if (mounted && identical(_ability, shown)) setState(() => _ability = null);
            });
          }
          // Habilidade em ação: a faixa do lado do Pokémon, como nos jogos.
          if (e.key == 'abilityShow' && e.args.length > 1 && e.args.first is (int, String)) {
            final who = e.args.first as (int, String);
            final shown = (who.$1, who.$2, '${e.args[1]}');
            _note('text', who.$1, '${tr('Habilidade')} · ${who.$2}: ${e.args[1]}');
            setState(() => _ability = shown);
            Future.delayed(const Duration(milliseconds: 2200), () {
              if (mounted && identical(_ability, shown)) setState(() => _ability = null);
            });
            // Como no Black & White: só a faixa (sem repetir "Habilidade de Fulano!" na caixa de texto).
            await _wait(900);
            continue;
          }
          // Estágio do atributo na caixa de HP, junto com o texto (o fim do turno confere com o motor).
          final by = _boostText[e.key];
          final who = e.args.isNotEmpty && e.args.first is (int, String) ? (e.args.first as (int, String)).$1 : -1;
          // O status na vez dele, como nos jogos (chamas da queimadura, bolhas do veneno, Zzz, faíscas...). Igual ao site.
          final statusScene = _statusTextScene[e.key];
          if (statusScene != null && (who == 0 || who == 1) && !_fainted[who]) await _playScene(statusScene, who);
          if (!mounted) return;
          if (by != null && e.args.length > 1 && (who == 0 || who == 1)) {
            final stat = '${e.args[1]}';
            setState(() => _boosts[who][stat] = ((_boosts[who][stat] ?? 0) + by).clamp(-6, 6));
          }
          if (e.key == 'statsReset') {
            setState(() {
              for (final b in _boosts) {
                b.clear();
              }
            });
          }
          final line = _format(e);
          if (line.isEmpty) continue;
          _note('text', who, line);
          // "Fulano ganhou X de XP!": a barra enche com o som subindo, junto com o texto (como no Black & White). Igual ao site.
          if (e.key == 'gainExp' && who == 0) {
            setState(() => _expFoe = [..._hp[1]]);
            BattleSounds.play('exp', volume: 0.45);
          }
          // Não cabe na caixa: em partes, uma depois da outra (como nos jogos; a caixa não aumenta).
          for (final page in dialogPages(line, _dialogSize, _dialogScale)) {
            if (!mounted) return;
            setState(() => _text = page);
            _skip = Completer<void>();
            await Future.any([_wait((_step.inMilliseconds * AppSettings.instance.textFactor).round()), _skip!.future]);
            _skip = null;
          }
        case 'hp':
          // O número do dano (ou da cura, em verde) subindo do Pokémon.
          final was = _hp[e.side][_active[e.side]];
          _lastAt = _centerOf(e.side);
          if (was != e.value && AppSettings.instance.battleAnims) {
            final pop = (_lastAt!, e.value - was, ++_impactKey);
            setState(() {
              if (_pops.length > 3) _pops.removeAt(0);
              _pops.add(pop);
            });
            _wait(1000).then((_) => mounted ? setState(() => _pops.remove(pop)) : null);
          }
          _noteHp(e.side, _active[e.side], e.value);
          _sprites[e.side].currentState?.hurt();
          // O impacto do golpe na cor do tipo, bem onde ele acerta (só quando perde HP depois de um ataque). Igual ao site.
          final hit = _lastHit;
          if (hit != null && e.value < _hp[e.side][_active[e.side]]) {
            _lastHit = null;
            setState(() => _impact = (_centerOf(e.side), hit, ++_impactKey));
          }
          setState(() => _hp[e.side][_active[e.side]] = e.value);
          // Espera piscar e a barra de HP descer.
          await _wait(550);
        case 'faint':
          // Desmaio como no jogo: a câmera chega perto, ele escurece e afunda (a cena nova).
          await _playScene('faint', e.side);
          if (!mounted) return;
          setState(() => _fainted[e.side] = true);
          final foeLeft = [for (var k = 0; k < _hp[1].length; k++) if (k != _active[1] && _hp[1][k] > 0) k].length;
          _showReact(trainerMood('faint', e.side, null, coach: _coach != null, foeLeft: foeLeft));
        case 'switch':
          // Personagem importante (chefe com tela VS): fala no meio da batalha, como nos jogos,
          // quando manda o último Pokémon.
          if (e.side == 1 && !_lastWords &&
              isLastStand(boss: widget.vs != null, teamSize: _b.teams[1].length, othersAlive: [for (var k = 0; k < _b.teams[1].length; k++) if (k != e.value && _hp[1][k] > 0) k].length)) {
            _lastWords = true;
            setState(() {
              _react = null;
              _lastStand = true;
            });
            BattleSounds.musicSpeed(lastStandSpeed);
            final name = '${widget.vs!['name'] ?? widget.foeName}';
            // Na história do Pokelike, a fala daquele momento da trama; fora dela, uma das falas comuns. Igual ao site.
            final words = widget.taunt.isNotEmpty ? widget.taunt : ['$name: ${tr(_lastLines[(name.length + _b.teams[1].length) % _lastLines.length])}'];
            // O treinador aparece ao lado do Pokémon dele enquanto fala (como nos jogos) e depois sai.
            if (_coach != null) {
              setState(() => _talker = 'in');
              await _wait(380);
            }
            for (final w in words) {
              if (!mounted) return;
              setState(() => _text = w);
              _note('text', 1, _text);
              _skip = Completer<void>();
              await Future.any([_wait(1800), _skip!.future]);
              _skip = null;
            }
            _skip = null;
            if (!mounted) return;
            if (_talker != null) {
              setState(() => _talker = 'out');
              await _wait(480);
              if (!mounted) return;
              setState(() => _talker = null);
            }
          }
          // Volta para a Poké Ball (se não desmaiou) e o outro sai dela.
          if (!_fainted[e.side] && _active[e.side] != e.value && !await _playScene('recall', e.side)) {
            BattleSounds.play('recall');
            setState(() => _poke[e.side] = 'recall');
            await _wait(380);
            if (!mounted) return;
          }
          setState(() {
            _poke[e.side] = 'hidden';
            _active[e.side] = e.value;
            _fainted[e.side] = false;
            _form[e.side] = null;
            _dmax[e.side] = false;
            _tera[e.side] = '';
            _boosts[e.side].clear();
          });
          if (!await _playScene('sendout', e.side)) await _release(e.side);
        case 'mega':
          // A fanfarra da Mega e, dali até o fim da batalha, o tema épico. Igual ao site.
          BattleSounds.play('mega', volume: 0.8, from: BattleSounds.syncedStart(BattleSpeed.speed.value));
          _epicMusic('mega_theme');
          await _transform(e.side, 'mega', () => _form[e.side] = e.value, sound: false);
        case 'form':
          // Forma que muda na batalha (Aegislash, Mimikyu, Darmanitan, Palafin...).
          if (!_dmax[e.side]) setState(() => _form[e.side] = e.value);
          await _wait(400);
        case 'dmax':
          // Entrando no Dynamax: a aura vermelha; saindo, só volta ao normal.
          if (e.index == 1) {
            // A orquestra gigante: a fanfarra e, dali até o fim da batalha, o tema dela. Igual ao site.
            BattleSounds.play('dmax', volume: 0.85, from: BattleSounds.syncedStart(BattleSpeed.speed.value));
            _epicMusic('dmax_theme');
            await _transform(e.side, 'dmax', sound: false, () {
              _form[e.side] = e.value;
              _dmax[e.side] = true;
            });
          } else {
            setState(() {
              _form[e.side] = e.value;
              _dmax[e.side] = false;
            });
            await _wait(700);
          }
        case 'tera':
          await _transform(e.side, 'tera', () => _tera[e.side] = e.type.isEmpty ? 'normal' : e.type);
        case 'weather':
          // O cenário muda com o clima (céu, chão, chuva caindo...).
          setState(() => _weather = e.type);
          await _wait(600);
        case 'terrain':
          // Terreno (do lugar ou de um golpe): o chão do campo muda.
          setState(() => _terrain = e.type);
          await _wait(500);
        case 'place':
          // O efeito do lugar (Battle Factory): diamantes caindo, névoa tóxica...
          setState(() => _place = e.type);
          await _wait(500);
        case 'ball':
          // Battle Factory: a bola no selvagem; ele entra nela, ela balança (até 3 vezes) e pega ou abre.
          BattleSounds.play('throw');
          setState(() {
            _ballKind[1] = e.slug.isNotEmpty ? e.slug : 'poke-ball';
            _ball[1] = 'catch';
          });
          await _wait(520);
          if (!mounted) return;
          BattleSounds.play('recall');
          setState(() => _poke[1] = 'recall');
          await _wait(380);
          if (!mounted) return;
          setState(() {
            _poke[1] = 'hidden';
            _ball[1] = 'still';
          });
          // Captura crítica: a bola brilha dourada e balança uma vez só.
          final crit = e.index & 2 != 0;
          if (crit) {
            BattleSounds.play('shiny');
            setState(() => _ball[1] = 'crit');
            await _wait(700);
            if (!mounted) return;
          }
          for (var k = 0; k < e.value; k++) {
            await _wait(250);
            if (!mounted) return;
            // O 3º balanço é o mais tenso: mais forte e mais lento (como nos jogos). Igual ao site.
            final tense = !crit && k == 2;
            setState(() => _ball[1] = crit ? 'critshake' : tense ? 'shake3' : 'shake');
            await _wait(tense ? 680 : 520);
            if (!mounted) return;
            setState(() => _ball[1] = crit ? 'crit' : 'still');
          }
          await _wait(300);
          if (!mounted) return;
          if (e.index & 1 != 0) {
            setState(() => _ball[1] = 'caught');
            UiFeedback.buzz('medium');
          } else {
            await _release(1);
          }
      }
    }
    // A última animação termina antes do menu voltar.
    await _fxRunning;
    } catch (error, stack) {
      debugPrint('Battle presentation failed: $error\n$stack');
    // Fim do turno: o clima e o terreno com os turnos que faltam, no registro.
    if (events.any((e) => e.t == 'attack')) {
      for (final line in _b.fieldLines()) {
        _note('field', -1, line);
      }
    }
    } finally {
      if (mounted) setState(() {
        // The simulator already resolved the turn. Always restore its final
        // state, even if one visual event could not be displayed.
        for (final side in [0, 1]) {
          _active[side] = _b.activeIndex[side];
          for (final (index, mon) in _b.teams[side].indexed) {
            _hp[side][index] = mon.hp;
            _status[side][index] = mon.status;
          }
          _fainted[side] = _b.active(side).hp <= 0;
          _form[side] = _b.active(side).dmax > 0 ? _b.active(side).gmax ?? _b.active(side).id : _b.active(side).id;
          _dmax[side] = _b.active(side).dmax > 0;
          _boosts[side] = Map.of(_b.active(side).boosts);
          _tera[side] = _teraOf(_b.active(side));
        }
        _weather = _b.weather;
        _terrain = _b.terrain;
        _place = _b.place;
        _fx = null;
        _skip = null;
        _busy = false;
        _menu = _b.needSwitch ? 'party' : 'main';
        _summary = null;
        if (_b.needSwitch) _text = tr('Escolha o próximo Pokémon.');
      });
      // Acabou: vai para o histórico (só as batalhas contra o computador).
      if (mounted && _b.winner != null && !_finished) {
        _finished = true;
        // Fim: a música para; vencendo, a fanfarra.
        BattleSounds.stopMusic(this);
        if (_b.winner == 0) BattleSounds.play('victory', volume: 0.7);
        if (widget.online == null) widget.onFinish?.call(_coach?.id);
      }
      _autoLocked();
    }
  }

  /// Golpe em sequência: não pergunta nada, só continua o golpe.
  Future<void> _autoLocked() async {
    if (!mounted || widget.online != null || _b.winner != null || _b.needSwitch) return;
    final locked = _b.lockedMove();
    if (locked == null) return;
    setState(() {
      _busy = true;
      _text = tr('{0} continua com {1}!').replaceAll('{0}', _b.active(0).name).replaceAll('{1}', locked.name);
    });
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    _busy = false;
    _fight(locked.index < 0 ? 0 : locked.index);
  }

  /// Tocar no Pokémon: o seu mostra tudo; o do adversário, só o que já apareceu na batalha.
  void _inspect(int side) {
    final d = _b.monDetails(side);
    final mon = _b.active(side);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final c = SiteColors.of(context);
        const stat = {'hp': 'HP', 'atk': 'Atk', 'def': 'Def', 'spa': 'SpA', 'spd': 'SpD', 'spe': 'Spe'};
        Widget line(String label, String? value) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$label: ', style: TextStyle(color: c.text, fontWeight: FontWeight.w800)),
                Expanded(child: m.Text(value ?? '?', style: TextStyle(color: value == null ? c.muted : c.text))),
              ]),
            );
        return SafeArea(
          child: Padding(
            key: const ValueKey('mon-details'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              m.Text(mon.name, style: TextStyle(color: c.text, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              if (d != null) ...[
                Wrap(spacing: 4, children: [for (final t in d.types) TypeBadge(t)]),
                const SizedBox(height: 8),
                line(tr('Habilidade'), d.ability),
                line(tr('Item'), d.item ?? (side == 0 ? '—' : null)),
                line(side == 0 ? tr('Golpes') : tr('Golpes vistos'), d.moves.isEmpty ? null : d.moves.join(', ')),
                if (d.stats != null)
                  m.Text([for (final e in stat.entries) if (d.stats![e.key] != null) '${e.value} ${d.stats![e.key]}'].join(' · '), style: TextStyle(color: c.text)),
                if (side == 1) Text('Do adversário aparece só o que ele já mostrou na batalha.', style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ]),
          ),
        );
      },
    );
  }

  List<(String, String)> get _gimmickOptions {
    final mon = _b.active(0);
    return [
      ('mega', 'Mega Evolução'),
      ('tera', 'Tera'),
      ('dmax', mon.gmax != null ? 'Gigantamax' : 'Dynamax'),
      ('z', 'Movimento Z'),
    ].where((option) => option.$1 == mon.gimmick).where((option) => option.$1 == 'z'
        ? mon.moves.indexed.any((move) => _b.canGimmick(0, 'z', move.$1))
        : _b.canGimmick(0, option.$1)).toList();
  }

  String get _selectedGimmick => _gimmickMon == _b.active(0).id &&
      _gimmickOptions.any((option) => option.$1 == _gimmickPick)
      ? _gimmickPick! : 'none';

  void _fight(int i) {
    if (_busy || widget.online?.locked == true || _b.needSwitch || _b.winner != null) return;
    final before = [_b.active(0).id, _b.active(1).id];
    final gimmick = _rotatePick != null ? 'none' : _selectedGimmick;
    final rotate = _rotatePick;
    setState(() { _gimmickPick = null; _gimmickMon = null; _rotatePick = null; });
    if (widget.online != null) {
      widget.online!.onAction({'kind': 'move', 'index': i, 'gimmick': gimmick});
      return;
    }
    _act(() => _b.playTurn(widget.hit, move: i, gimmick: gimmick, rotate: rotate), before);
  }
  void _choose(int i) {
    if (_busy || widget.online?.locked == true || _b.winner != null) return;
    setState(() { _gimmickPick = null; _gimmickMon = null; _partyPick = null; });
    if (widget.online != null) { widget.online!.onAction({'kind': 'switch', 'index': i}); return; }
    final item = _item;
    if (item != null) {
      _item = null;
      _act(() => _b.playTurn(widget.hit, item: item, target: i));
      return;
    }
    _act(() => _b.needSwitch ? _b.replace(i) : _b.shiftPending ? _b.shiftSwitch(i) : _b.playTurn(widget.hit, switchTo: i));
  }

  /// A forma do sprite na batalha: a do clima (o Cherrim no sol) ou a do Pokémon (a letra do Unown, o Vivillon). Igual ao site.
  String _spriteVariant(int id, BattleMon mon) {
    final weather = SpriteVariant.battle(id, _weather);
    return weather.isNotEmpty ? weather : id == mon.id ? mon.variant : '';
  }

  /// O item X vai direto em quem está em campo (como nos jogos). Igual ao site.
  void _applyX(String slug) {
    if (_busy || widget.online?.locked == true || _b.winner != null) return;
    setState(() { _gimmickPick = null; _gimmickMon = null; });
    _act(() => _b.playTurn(widget.hit, item: slug, target: _b.activeIndex[0]));
  }

  void _throwBall(String slug) {
    if (_busy || widget.online != null || _b.winner != null) return;
    setState(() => _menu = 'main');
    _act(() => _b.playTurn(widget.hit, item: slug, target: _b.activeIndex[1]));
  }

  Future<void> _act(List<BattleEvent> Function() action, [List<int>? before]) async {
    setState(() => _busy = true);
    try {
      await _play(action(), before);
    } catch (error, stack) {
      debugPrint('Battle action failed: $error\n$stack');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _fx = null;
        _menu = _b.needSwitch ? 'party' : 'main';
        _summary = null;
        _text = tr('Não foi possível executar esta ação. Escolha novamente.');
      });
    }
  }

  Future<void> _run() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('Fugir da batalha? Conta como derrota.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Fugir')),
        ],
      ),
    );
    if (ok == true) {
      if (widget.online != null) { widget.online!.onClose(); }
      else { _play(_b.forfeit()); }
    }
  }

  /// O texto do selvagem que aparece (o Alfa, a Ultra Beast pelo Ultra Wormhole). Igual ao site.
  static String _wildIntro(BattleMon mon) =>
      tr(mon.alpha ? 'Um {0} Alfa apareceu!' : mon.ultra ? 'Um Ultra Wormhole se abriu! {0} apareceu!' : 'Um {0} selvagem apareceu!').replaceAll('{0}', mon.name);

  // O Battle Palace: quando é a sua vez, o seu Pokémon escolhe o golpe sozinho. Igual ao site.
  bool _palaceArmed = false;
  void _palaceTick() {
    if (!_b.palace || _palaceArmed || _busy || _introOn || widget.online != null || _b.winner != null || _b.needSwitch || _b.shiftPending) return;
    _palaceArmed = true;
    _wait(900).then((_) {
      _palaceArmed = false;
      if (!mounted || _busy || _b.winner != null || _b.needSwitch || _b.shiftPending) return;
      final pick = _b.recommend(0).firstOrNull;
      _fight(pick?['kind'] == 'move' ? ((pick!['index'] as num?)?.toInt() ?? 0) : 0);
    });
  }

  Widget _battleBody(BuildContext context) {
    _palaceTick();
    if (_b.mode != 'singles') {
      return _MultiBattleView(
          foeName: widget.foeName, foeTrainer: widget.foeTrainer,
          battle: _b, hit: widget.hit, typeEff: widget.typeEff, online: widget.online, onExit: widget.onExit, onAgain: widget.onAgain, onFinish: widget.onFinish, onLog: _logButton(context));
    }
    final me = _b.teams[0][_active[0]];
    final foe = _b.teams[1][_active[1]];
    final current = _b.active(0);
    // Na Rotação, quem vai girar para a frente mostra os golpes dele; e os outros da roda que podem girar (de pé).
    final mover = _rotatePick != null && _rotatePick! < _b.teams[0].length ? _b.teams[0][_rotatePick!] : current;
    final rotateOptions = _b.rotation && _b.rotationTrio != null
        ? [for (final i in _b.rotationTrio![0]) if (i != _b.activeIndex[0] && i < _b.teams[0].length && _b.teams[0][i].hp > 0) i]
        : const <int>[];
    // O alarme de vida baixa (como nos jogos): toca enquanto o seu está no vermelho, até a batalha acabar.
    final lowHp = _b.winner == null && me.maxHp > 0 && _hp[0][_active[0]] > 0 && _hp[0][_active[0]] / me.maxHp <= 0.2;
    if (lowHp != _lowHpOn) {
      _lowHpOn = lowHp;
      BattleSounds.alarm(lowHp);
    }
    final waiting = !_busy && !(widget.online?.locked ?? false) && _b.winner == null;
    // Efetividade (como nos jogos): nos golpes, nas fraquezas do inimigo e na troca.
    final rival = _b.active(1);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // A Bolsa e o time abrem por cima do campo (a mesma tela, como no jogo; dá para jogar com o celular de lado).
    // A Bolsa: em cima da caixa de texto (a descrição do item aparece nela); USAR e Voltar nos botões fixos de baixo.
    final bagPockets = <BagPocket>[
                  // Os itens X no bolso "Itens de batalha" (como nos jogos).
                  for (final (id, label, img, ball, x) in const [('medicine', 'Remédios', 'potion', false, false), ('balls', 'Poké Balls', 'poke-ball', true, false), ('battle', 'Itens de batalha', 'x-attack', false, true)])
                    BagPocket(id: id, label: label, img: img, items: [
                      for (final it in battleItems)
                        if ((x ? it.x.isNotEmpty : it.x.isEmpty && it.ball == ball) && (_b.bags[0][it.slug] ?? 0) > 0)
                          BagEntry(
                            id: it.slug,
                            name: it.name,
                            count: _b.bags[0][it.slug] ?? 0,
                            icon: it.slug,
                            help: _itemHelp(it, _b.healPct),
                            disabled: ![for (var i = 0; i < _b.teams[0].length; i++) i].any((i) => _b.canUseItem(0, it.slug, i)),
                            use: it.ball ? tr('JOGAR') : tr('USAR'),
                            // A bola vai direto no selvagem; o item X, em quem está em campo; os remédios perguntam em quem.
                            onUse: () => it.ball
                                ? _throwBall(it.slug)
                                : it.x.isNotEmpty
                                ? _applyX(it.slug)
                                : setState(() {
                                    _item = it.slug;
                                    _menu = 'party';
                                    _summary = null;
                                  }),
                          ),
                    ]),
                ];
    final bagPicked = bagPockets.expand((p) => p.items).where((it) => it.id == _bagPick).firstOrNull;
    final Widget? fieldPanel = waiting && _menu == 'bag'
        ? BwBag(
                testKey: 'bag',
                fill: true,
                external: true,
                onSelect: (id) => setState(() => _bagPick = id),
                pockets: bagPockets,
              )
        : waiting && _menu == 'party' && _summary != null
            // Os dados do Pokémon (como no jogo).
            ? SingleChildScrollView(
                child: BwSummary(
                  _summaryOf(_summary!),
                  onBack: () => setState(() => _summary = null),
                  onSwitch: _item == null && _b.canSwitch(0, _summary!)
                      ? () {
                          final i = _summary!;
                          setState(() => _summary = null);
                          _choose(i);
                        }
                      : null,
                ),
              )
        : waiting && _menu == 'party'
            // A tela do time do Black & White (compacta, em 2 colunas), por cima do campo.
            // Os 6 cabem exatamente na tela (como no jogo); o título vai para a caixa de texto e as opções para os
            // botões fixos de baixo.
            // A mesma tela do time do Pokelike: quem está em campo grande à esquerda (se for o primeiro), os outros à direita.
            ? PortParty(
                testKey: 'battle-single-switch',
                selected: _partyPick,
                onSelect: _item == null ? (i) => setState(() => _partyPick = i) : null,
                active: _b.activeIndex[0],
                team: [
                  for (final (k, mon) in _b.teams[0].indexed)
                    PartySlot(
                      id: mon.id,
                      shiny: mon.shiny,
                      name: mon.name,
                      level: mon.level,
                      hp: mon.maxHp > 0 ? mon.hp / mon.maxHp : 0,
                      status: mon.status,
                      sub: mon.hp <= 0
                          ? tr('Desmaiado')
                          : _item == null
                              ? '${mon.hp}/${mon.maxHp} · ${_matchupText(TurnBattle.switchMatchup(widget.hit, mon, rival, widget.typeEff))}${_heldTag(_b, 0, k)}'
                              : '${mon.hp}/${mon.maxHp}${_heldTag(_b, 0, k)}',
                    ),
                ],
                disabled: (i) => !(_item != null ? _b.canUseItem(0, _item!, i) : _b.canSwitch(0, i)),
                onPick: _choose,
                // Quem está em campo à esquerda; arrastar outro para cima dele troca.
                leads: [_b.activeIndex[0]],
                onMove: _item == null ? (from, to) => to == _b.activeIndex[0] && _b.canSwitch(0, from) ? _choose(from) : null : null,
                // A tela do time na tela inteira (como fora da batalha): a fala e os botões ficam embaixo dela.
                footer: _PortScope(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Container(
                        key: const ValueKey('party-prompt'),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(color: const Color(0xEB14161C), border: Border.all(color: const Color(0xFF8B93A1), width: 2)),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: m.Text(_b.needSwitch ? tr('Escolha o próximo Pokémon') : _item != null ? tr('Usar em qual Pokémon?') : tr('Escolha um Pokémon.'),
                              style: const TextStyle(fontFamily: 'PixelifySans', color: Colors.white, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    for (final b in [
                      if (_item == null && _partyPick != null) ...[
                        _MenuButton(key: const ValueKey('battle-single-switch-pick'), tr('TROCAR'), _b.canSwitch(0, _partyPick!) ? () => _choose(_partyPick!) : null),
                        _MenuButton(key: const ValueKey('battle-single-switch-info'), tr('DADOS'), () => setState(() => _summary = _partyPick)),
                        _MenuButton(key: const ValueKey('battle-single-switch-close'), tr('CANCELAR'), () => setState(() => _partyPick = null)),
                      ] else if (!_b.needSwitch)
                        _MenuButton(
                            key: const ValueKey('battle-single-switch-cancel'),
                            'Voltar',
                            () => setState(() {
                                  _menu = _item != null ? 'bag' : 'main';
                                  _item = null;
                                  _partyPick = null;
                                })),
                    ]) ...[const SizedBox(width: 6), Flexible(child: SizedBox(width: 120, child: b))],
                  ]),
                ),
              )
            : null;
    // A mecânica do set (montador) ativa sozinha no primeiro ataque, como nos
    // jogos: o menu já mostra os Z-Moves / Max Moves que vão sair.
    final selected = _selectedGimmick;
    final maxed = current.dmax > 0 || (selected == 'dmax' && _b.canGimmick(0, 'dmax'));
    final border = Hud.edge;
    // O menu e os golpes ficam dentro do campo, embaixo à direita (como no port de Black & White: tudo numa tela só).
    final Widget? controlsGrid = !waiting || (widget.online?.waitForSwitch ?? false)
              ? null
              : _menu == 'main' && _b.shiftPending
                      ? _menuGrid([
                          _MenuButton(
                              key: const ValueKey('shift-yes'),
                              'SIM',
                              () => setState(() {
                                    _item = null;
                                    _menu = 'party';
                                    _summary = null;
                                    _partyPick = null;
                                  })),
                          _MenuButton(key: const ValueKey('shift-no'), 'NÃO', () => _act(() => _b.shiftSwitch(null))),
                        ])
              : _menu == 'main' && !_b.needSwitch
                      ? _menuGrid([
                          _MenuButton(key: const ValueKey('battle-fight'), 'LUTAR', () {
                            if (TurnBattle.usableMoves(current).isEmpty) {
                              _fight(-1);
                            } else {
                              setState(() => _menu = 'fight');
                            }
                          }),
                          _MenuButton('BOLSA', widget.online == null ? () => setState(() { _menu = 'bag'; _bagPick = null; }) : null),
                          _MenuButton(
                              'POKÉMON',
                              () => setState(() {
                                    _item = null;
                                    _menu = 'party';
                                    _summary = null;
                                    _partyPick = null;
                                  })),
                          // Na Rotação (contra treinador), no lugar de FUGIR: girar a roda. Igual ao site.
                          if (_b.rotation)
                            _MenuButton(key: const ValueKey('battle-rotate'), '🔄 ${tr('GIRAR')}', rotateOptions.isEmpty ? null : () => setState(() => _menu = 'rotate'))
                          else
                            _MenuButton('FUGIR', _run),
                        ])
                      : _menu == 'rotate'
                          ? _menuGrid([
                              for (final i in rotateOptions)
                                _MenuButton(key: ValueKey('rotate-$i'), '🔄 ${_b.teams[0][i].name}', () => setState(() {
                                      _rotatePick = i;
                                      _menu = 'fight';
                                    })),
                            ])
                      : _menu == 'bag' && bagPicked != null
                          // Tocou num item: USAR (ou JOGAR) e CANCELAR nos botões fixos.
                          ? _menuGrid([
                              _MenuButton(key: const ValueKey('bag-use'), bagPicked.use ?? tr('USAR'), bagPicked.disabled ? null : bagPicked.onUse),
                              _MenuButton(key: const ValueKey('bag-cancel'), tr('CANCELAR'), () => setState(() => _bagPick = null)),
                            ])
                      : _menu == 'party' && _summary == null
                          // A tela do time tem a fala e as opções dentro dela (na tela inteira).
                          ? null
                      : _menu == 'fight'
                          // A mecânica (Mega, Z, Dynamax, Tera): o botão redondo no meio dos 4 golpes; ligado, ativa no ataque.
                          ? Stack(alignment: Alignment.center, children: [
                  moveGrid(context, [
                    for (final (i, mv) in mover.moves.indexed)
                      _MoveButton(
                        inkKey: ValueKey('battle-single-move-$i'),
                        color: getColorForType(mv.type),
                        faded: mv.pp <= 0,
                        onTap: mv.pp > 0 && !mv.disabled ? () => _fight(i) : null,
                        onLongPress: () => showMoveInfo(context, mv,
                            foe: rival.name,
                            damage: TurnBattle.damageRange(widget.hit, mover, rival, mv, _weather),
                            crit: TurnBattle.critChance(mover, mv),
                            eff: TurnBattle.moveEffect(widget.hit, mover, rival, mv)),
                        // Com Z-Move / Dinamax: o nome do golpe especial (o poder dele no lugar do PP).
                        label: mv.category == 'status'
                            ? mv.name
                            : selected == 'z' && _b.canGimmick(0, 'z', i)
                                ? TurnBattle.zMoves[mv.type]!
                                : maxed
                                    ? TurnBattle.maxMoves[mv.type]!
                                    : mv.name,
                        details: [
                                  m.Text(
                                      mv.category != 'status' && ((selected == 'z' && _b.canGimmick(0, 'z', i)) || maxed)
                                          ? '${tr('Poder')} ${selected == 'z' && !maxed ? TurnBattle.zPower(mv.power) : TurnBattle.maxPower(mv.power, mv.type)}'
                                          : 'PP ${mv.pp}/${mv.maxPp}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                  // A chance de crítico (dano 1,5×).
                                  if (!maxed && !(selected == 'z' && _b.canGimmick(0, 'z', i)))
                                    if (TurnBattle.critChance(mover, mv) case final c?)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 6),
                                        child: m.Text('💥${c == c.roundToDouble() ? c.toInt() : c}%',
                                            key: ValueKey('crit-chance-$i'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                      ),
                                  // Dano estimado (em % da vida do adversário).
                                  if (!maxed && !(selected == 'z' && _b.canGimmick(0, 'z', i)))
                                    if (TurnBattle.damageRange(widget.hit, mover, rival, mv, _weather) case final r?)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 6),
                                        child: m.Text(r.low == r.high ? '${r.low}%' : '${r.low}–${r.high}%',
                                            key: ValueKey('damage-range-$i'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                                      ),
                        ],
                        effect: _EffectTag(TurnBattle.moveEffect(widget.hit, mover, rival, mv)),
                      ),
                  ]),
                  for (final option in _rotatePick != null ? const <(String, String)>[] : _gimmickOptions) _GimmickButton(key: ValueKey(option.$1), kind: option.$1, label: tr(option.$2), on: selected == option.$1,
                      onTap: () => setState(() {
                            _gimmickPick = selected == option.$1 ? null : option.$1;
                            _gimmickMon = current.id;
                          })),
                ])
                          : null;
    final Widget? controlsFooter = waiting && (_menu == 'fight' || _menu == 'rotate')
              ? _MenuButton('Voltar', () => setState(() {
                    _menu = 'main';
                    _rotatePick = null;
                  }))
              : waiting && _menu == 'bag'
                  ? _MenuButton(key: const ValueKey('bag-close'), 'Voltar', () => setState(() {
                        _menu = 'main';
                        _bagPick = null;
                      }))
                  : null;
    return DsLayout(
      single: true,
      gap: widget.edge ? 0 : 32,
      // Como no port: tudo numa tela só (o registro abre pelo botão 📜 da barra de dicas).
      side: null,
      top: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Campo (tocar em qualquer lugar dele passa o texto, como tocar na caixa)
        GestureDetector(
          key: const ValueKey('battle-field-tap'),
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_skip != null && !_skip!.isCompleted) _skip!.complete();
          },
          child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            // Como o port de Black & White: tela larga (16:9), tudo numa tela só.
            aspectRatio: 16 / 9,
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: border, width: 4), color: const Color(0xFF9FDCFF)),
              child: LayoutBuilder(builder: (context, box) {
                final w = box.maxWidth, h = box.maxHeight;
                final scene = battleScene(_b.scene, _b.seed);
                // Onde cada Pokémon fica (como no port), num mundo de 960 × 540.
                final f = w / 960;
                final st = _portStage(_form[0] ?? me.id, _form[1] ?? foe.id, me.shiny, foe.shiny);
                // Terremoto: o campo treme.
                return AnimatedBuilder(
                  animation: Listenable.merge([_shake, _punch]),
                  builder: (context, child) => Transform.translate(
                    offset: Offset(_shake.isAnimating ? sin(_shake.value * pi * 10) * w * 0.015 : 0, 0),
                    child: Transform.scale(scale: 1 + 0.06 * sin(pi * _punch.value), child: child),
                  ),
                  child: Stack(
                    children: [
                      // O mundo da batalha (fundo, clima, Pokémon, treinadores): a câmera dos golpes move tudo junto.
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _idleCam,
                          builder: (context, child) {
                            // Durante o golpe, a câmera parada: os efeitos são desenhados fora deste movimento e sairiam
                            // do lugar dos Pokémon.
                            if (_idleCamOff || _fxPlan != null) {
                              _idleAmp = 0;
                              return child!;
                            }
                            if (!_idleCam.isAnimating) _idleCam.repeat();
                            final on = !_busy && _b.winner == null && _fxPlan == null;
                            _idleAmp += ((on ? 1 : 0) - _idleAmp) * (on ? 0.03 : 0.15);
                            if (_idleAmp < 0.002) return child!;
                            final k = _idleAmp * (1 - cos(_idleCam.value * 2 * pi)) / 2;
                            return Transform(
                              alignment: const Alignment(0, 0.2),
                              transform: Matrix4.translationValues(-0.012 * k * w, 0.008 * k * h, 0)..scaleByDouble(1 + _idleCamZoom * k, 1 + _idleCamZoom * k, 1, 1),
                              child: child,
                            );
                          },
                          child: AnimatedBuilder(
                          animation: _fxCtl,
                          builder: (context, child) => _fxPlan == null ? child! : Transform(transform: fxCameraMatrix(_fxPlan!, _fxMs, Size(w, h)), child: child),
                          child: Stack(clipBehavior: Clip.none, children: [
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 800),
                          child: SceneBleed(key: ValueKey(_weather), child: BattleBackdrop(scene: scene, weather: _weather)),
                        ),
                      ),
                      // No ginásio (e na sala da Elite) do tipo: brasas, faíscas, bolhas... Igual ao site.
                      if (MapAmbience.gymKind(scene) != null && AppSettings.instance.battleAnims) Positioned.fill(child: IgnorePointer(child: MapAmbience(scene: scene))),
                      // Clima, terreno e efeito do lugar fazem parte do cenário: atrás dos Pokémon e das caixas.
                      Positioned.fill(child: _WeatherFx(_weather, terrain: _terrain, place: _place)),
                      // O clima e o terreno com os turnos que faltam (como no registro), no alto do campo. Igual ao site.
                      Positioned(top: 4, left: 0, right: 0, child: IgnorePointer(child: _FieldChip(_weather, _terrain, _b.weatherTurns, _b.terrainTurns))),
                      // Como no port de Black & White: o adversário no meio-direita, no tamanho do sprite dele; o seu de costas
                      // à esquerda, grande e cortado embaixo (BattleFx.stage, pelo fx_anchors.json). Sem os dados, como antes.
                      if (st == null) ...[
                      // Como no Black & White: o adversário lá atrás à direita (menor), o seu de costas na frente à esquerda (grande, cortado pela caixa do texto).
                      Positioned(
                          // O inimigo fica mais longe: menor e com os pés na
                          // frente do meio da plataforma (pisando nela, como o seu).
                          right: w * 0.11,
                          bottom: h * foeBottom(scene),
                          width: w * 0.26,
                          height: w * 0.26,
                          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                            PlatformBase(scene: scene, side: 'foe', id: _form[1] ?? foe.id),
                            _PokeOut(
                                state: _poke[1],
                                child: _Sprite(key: _sprites[1], mon: foe, id: _form[1] ?? foe.id, dmax: _dmax[1], tera: _tera[1], fainted: _fainted[1], variant: _spriteVariant(_form[1] ?? foe.id, foe))),
                            if (_morph?.$1 == 1) Positioned.fill(child: _Morph(key: ValueKey(('morph', _morph!.$3)), kind: _morph!.$2, type: foe.teraType)),
                            if (_shine?.$1 == 1) Positioned.fill(child: _Sparkles(key: ValueKey(('shine', _shine!.$2)))),
                            if (_burst?.$1 == 1) Positioned.fill(child: _BallBurst(key: ValueKey(('burst', _burst!.$3)), ball: _burst!.$2)),
                          ])),
                      if (_ball[1] != null)
                        Positioned(right: w * 0.11, bottom: h * foeBottom(scene), width: w * 0.26, height: w * 0.26, child: _Ball(side: 1, phase: _ball[1]!, kind: _ballKind[1])),
                      Positioned(
                          left: w * 0.01,
                          bottom: h * 0.22,
                          width: w * 0.58,
                          height: w * 0.58,
                          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                            PlatformBase(scene: scene, side: 'mine', id: _form[0] ?? me.id),
                            _PokeOut(
                                state: _poke[0],
                                child: _Sprite(key: _sprites[0], mon: me, id: _form[0] ?? me.id, dmax: _dmax[0], tera: _tera[0], back: true, fainted: _fainted[0], variant: _spriteVariant(_form[0] ?? me.id, me))),
                            if (_morph?.$1 == 0) Positioned.fill(child: _Morph(key: ValueKey(('morph', _morph!.$3)), kind: _morph!.$2, type: me.teraType)),
                            if (_shine?.$1 == 0) Positioned.fill(child: _Sparkles(key: ValueKey(('shine', _shine!.$2)))),
                            if (_burst?.$1 == 0) Positioned.fill(child: _BallBurst(key: ValueKey(('burst', _burst!.$3)), ball: _burst!.$2)),
                          ])),
                      if (_ball[0] != null)
                        Positioned(left: w * 0.01, bottom: h * 0.22, width: w * 0.58, height: w * 0.58, child: _Ball(side: 0, phase: _ball[0]!, kind: _ballKind[0])),
                      ] else
                        for (final side in [1, 0]) ...[
                          Positioned(
                            key: ValueKey('port-${side == 1 ? 'foe' : 'me'}'),
                            left: (side == 1 ? st.far : st.near).left * f,
                            top: (side == 1 ? st.far : st.near).top * f,
                            width: (side == 1 ? st.far : st.near).w * f,
                            height: (side == 1 ? st.far : st.near).boxH * f,
                            child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                              // O brilho no chão quando ele sai da Poké Ball (a luz cresce e some; a sombra cresce junto com ele).
                              if (_glow?.$1 == side)
                                Positioned(
                                  left: ((side == 1 ? st.far : st.near).x - (side == 1 ? st.far : st.near).left - (side == 1 ? st.far : st.near).w * 0.45) * f,
                                  top: ((side == 1 ? st.far : st.near).ground - (side == 1 ? st.far : st.near).top - (side == 1 ? st.far : st.near).w * 0.12) * f,
                                  width: (side == 1 ? st.far : st.near).w * 0.9 * f,
                                  height: (side == 1 ? st.far : st.near).w * 0.24 * f,
                                  child: _GroundGlow(key: ValueKey(('glow', _glow!.$2))),
                                ),
                              // A sombra (como no Black & White 2): o próprio desenho, escuro e deitado no chão a partir dos pés.
                              _PokeOut(state: _poke[side], child: _portShadow(side, f, side == 1 ? st.far : st.near, side == 1 ? foe : me, _form[side] ?? (side == 1 ? foe : me).id, scene)),
                              _PokeOut(
                                state: _poke[side],
                                child: _fxLook(
                                  side,
                                  f,
                                  _PortSprite(
                                    mon: side == 1 ? foe : me,
                                    id: _form[side] ?? (side == 1 ? foe : me).id,
                                    back: side == 0,
                                    dmax: _dmax[side],
                                    tera: _tera[side],
                                    fainted: _fainted[side],
                                    // O Cherrim no sol forte abre as pétalas. Igual ao site.
                                    variant: _spriteVariant(_form[side] ?? (side == 1 ? foe : me).id, side == 1 ? foe : me),
                                    weather: _weather,
                                    fallback: _Sprite(key: _sprites[side], mon: side == 1 ? foe : me, id: _form[side] ?? (side == 1 ? foe : me).id, dmax: _dmax[side], tera: _tera[side], back: side == 0, fainted: _fainted[side], variant: _spriteVariant(_form[side] ?? (side == 1 ? foe : me).id, side == 1 ? foe : me)),
                                  ),
                                ),
                              ),
                              if (_morph?.$1 == side) Positioned.fill(child: _Morph(key: ValueKey(('morph', _morph!.$3)), kind: _morph!.$2, type: (side == 1 ? foe : me).teraType)),
                              if (_shine?.$1 == side) Positioned.fill(child: _Sparkles(key: ValueKey(('shine', _shine!.$2)))),
                              if (_burst?.$1 == side) Positioned.fill(child: _BallBurst(key: ValueKey(('burst', _burst!.$3)), ball: _burst!.$2)),
                              if (_ball[side] != null) Positioned.fill(child: _Ball(side: side, phase: _ball[side]!, kind: _ballKind[side])),
                            ]),
                          ),
                        ],
                      // O treinador entra depois da tela de VS (desliza pela direita), fica no lugar do Pokémon dele e sai para mandá-lo.
                      if (_introOn && _coach != null && !_vsOn)
                        Positioned(
                          left: w * 0.44,
                          bottom: h * (1 - 335 / 540),
                          width: w * 0.34,
                          height: w * 0.34,
                          child: _TrainerSlide(
                            key: const ValueKey('foe-trainer'),
                            gone: _foeGone,
                            child: Align(alignment: Alignment.bottomCenter, child: TrainerSprite(_coach!, height: farPerson(w) * 1.25)),
                          ),
                        ),
                      // Fala no meio da batalha: o treinador ao lado do Pokémon dele.
                      if (_talker != null && _coach != null)
                        Positioned(
                          right: w * 0.01,
                          bottom: h * (1 - 335 / 540) - h * 0.02,
                          width: w * 0.24,
                          height: w * 0.3,
                          child: _TrainerSlide(
                            key: ValueKey(('foe-talker', _talker)),
                            gone: _talker == 'out',
                            child: Align(alignment: Alignment.bottomCenter, child: TrainerSprite(_coach!, height: farPerson(w) * 1.25)),
                          ),
                        ),
                      // Reagindo no canto: bravo (treme) ou contente (pula), com o balão de emoção em pixel. Igual ao site.
                      if (_react != null && _coach != null && _talker == null && !_introOn)
                        Positioned(
                          right: w * 0.01,
                          bottom: h * (1 - 335 / 540) - h * 0.02,
                          width: w * 0.24,
                          height: w * 0.3,
                          child: _TrainerSlide(
                            key: ValueKey(('foe-react', _react!.$2)),
                            gone: _react!.$3,
                            child: Stack(clipBehavior: Clip.none, children: [
                              Positioned.fill(child: _Jiggle(mood: _react!.$1, child: Align(alignment: Alignment.bottomCenter, child: TrainerSprite(_coach!, height: farPerson(w) * 1.25)))),
                              // Em cima da cabeça: os pés ficam embaixo da caixa e um adulto tem essa altura. Igual ao site.
                              Positioned(bottom: farPerson(w) * 1.25 * 0.92, right: w * 0.024, child: Emote(mood: _react!.$1, size: min(34.0, w * 0.065))),
                            ]),
                          ),
                        ),
                      if (_introOn && _myTrainer != null && !widget.keepMine)
                        Positioned(
                          left: w * 0.02,
                          bottom: 0,
                          child: AnimatedSlide(
                            key: const ValueKey('my-trainer'),
                            offset: _meGone ? const Offset(-1.3, 0) : Offset.zero,
                            duration: const Duration(milliseconds: 520),
                            curve: Curves.easeIn,
                            // Na frente de tudo (mais perto que o seu Pokémon): a mesma escala de uma pessoa, um pouco maior pela perspectiva.
                            child: TrainerBack(_myTrainer, frame: _backFrame, height: nearPerson(w) * 0.94),
                          ),
                        ),
                          ]),
                        ),
                        ),
                      ),
                      // Os efeitos dos golpes, desenhados por cima do mundo (battle_fx_painter.dart).
                      if (_fxPlan != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _fxCtl,
                              builder: (context, _) => _fxPlan == null ? const SizedBox() : CustomPaint(painter: FxPainter(_fxPlan!, _fxMs)),
                            ),
                          ),
                        ),
                      // As caixas de vida ficam sempre por cima dos Pokémon (como nos jogos): um Pokémon grande não cobre a vida.
                      // As caixas de HP do port: a do adversário em cima à esquerda, a sua embaixo à direita (somem no golpe).
                      Positioned(
                          left: w * 0.0125,
                          top: h * 0.019,
                          width: w * 0.315,
                          // Desmaiou: a caixa dele sai deslizando (como no Black & White). Igual ao site.
                          child: _fxHud(AnimatedSlide(
                            offset: Offset(_fainted[1] ? -1.1 : 0, 0),
                            duration: const Duration(milliseconds: 300),
                            child: AnimatedOpacity(
                              opacity: (_introOn && _poke[1] == 'hidden') || _fainted[1] ? 0 : 1,
                              duration: const Duration(milliseconds: 200),
                              child: GestureDetector(
                                  key: const ValueKey('inspect-foe'),
                                  onTap: () => _inspect(1),
                                  child: _LiveHp(hp: _hp[1][_active[1]], max: foe.maxHp, child: _PortHp(mon: foe, hp: _hp[1][_active[1]], status: _status[1][_active[1]], dmax: _dmax[1], w: w))))))),
                      Positioned(
                          right: w * 0.0125,
                          bottom: h * 0.24,
                          width: w * 0.315,
                          // Desmaiou: a caixa dele sai deslizando (como no Black & White). Igual ao site.
                          child: _fxHud(AnimatedSlide(
                            offset: Offset(_fainted[0] ? 1.1 : 0, 0),
                            duration: const Duration(milliseconds: 300),
                            child: AnimatedOpacity(
                              opacity: (_introOn && _poke[0] == 'hidden') || _fainted[0] ? 0 : 1,
                              duration: const Duration(milliseconds: 200),
                              child: GestureDetector(
                                  key: const ValueKey('inspect-me'),
                                  onTap: () => _inspect(0),
                                  child: _LiveHp(hp: _hp[0][_active[0]], max: me.maxHp, child: _PortHp(mon: me, hp: _hp[0][_active[0]], status: _status[0][_active[0]], dmax: _dmax[0], mine: true, w: w, exp: expBarOf(_b, _active[0], _expFoe)))))))),
                      // A habilidade em ação: a faixa sai do lado do Pokémon (o adversário à direita, o seu à esquerda).
                      if (_ability != null)
                        Positioned(
                          key: ValueKey(('ability', _ability)),
                          right: _ability!.$1 == 1 ? 0 : null,
                          left: _ability!.$1 == 0 ? 0 : null,
                          top: _ability!.$1 == 1 ? h * 0.30 : null,
                          bottom: _ability!.$1 == 0 ? h * 0.34 : null,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 1, end: 0),
                            duration: const Duration(milliseconds: 260),
                            builder: (context, v, child) => FractionalTranslation(translation: Offset(_ability!.$1 == 1 ? v : -v, 0), child: child),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5B5B5B), Color(0xFF2C2C2C)]),
                                border: Border.all(color: const Color(0xFF181818), width: 2),
                                borderRadius: _ability!.$1 == 1 ? const BorderRadius.horizontal(left: Radius.circular(8)) : const BorderRadius.horizontal(right: Radius.circular(8)),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                // Nomes como no jogo (não traduz).
                                m.Text(_ability!.$2, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, shadows: _bwShadow)),
                                m.Text(_ability!.$3, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, shadows: _bwShadow)),
                              ]),
                            ),
                          ),
                        ),
                      if (_fx != null) _MoveFx(key: ValueKey(('fx', _fx!.$3)), plan: _fx!.$1, color: _fx!.$2, w: w, h: h),
                      if (_impact != null)
                        Positioned(
                          key: ValueKey(('impact', _impact!.$3)),
                          left: _impact!.$1.x / 100 * w - w * 0.11,
                          top: _impact!.$1.y / 100 * h - w * 0.11,
                          width: w * 0.22,
                          height: w * 0.22,
                          child: _Impact(color: _impact!.$2),
                        ),
                      if (_flash > 0) _Flash(key: ValueKey(('flash', _flash))),
                      // O último Pokémon do chefe: a borda pisca em vermelho (nos testes, fixa).
                      if (_lastStand && _b.winner == null)
                        Positioned.fill(child: LastStandBorder(width: max(2.0, w * 0.004), blink: AppSettings.instance.battleAnims && !Platform.environment.containsKey('FLUTTER_TEST'))),
                      if (_critStamp != null)
                        Positioned(
                          key: ValueKey(('crit-stamp', _critStamp!.$2)),
                          left: _critStamp!.$1.x.clamp(18.0, 82.0) / 100 * w,
                          top: max(12.0, _critStamp!.$1.y - 20) / 100 * h,
                          child: IgnorePointer(child: _CritStamp(w: w)),
                        ),
                      for (final p in _pops)
                        Positioned(
                          key: ValueKey(('dmg-pop', p.$3)),
                          left: p.$1.x / 100 * w,
                          top: p.$1.y / 100 * h,
                          child: IgnorePointer(child: _DmgPop(value: p.$2, w: w)),
                        ),
                      // A mensagem dentro da tela, embaixo, como nos jogos (tocar passa o texto).
                      Positioned(
                        left: w * 0.0125,
                        right: w * 0.373,
                        bottom: h * 0.085,
                        height: h * 0.145,
                        child: _DialogBox(
                          key: const ValueKey('battle-text'),
                          dark: dark,
                          port: true,
                          onSize: (size) {
                            _dialogSize = size;
                            _dialogScale = MediaQuery.textScalerOf(context);
                          },
                          onTap: () { if (_skip != null && !_skip!.isCompleted) _skip!.complete(); },
                          // Já traduzido (nomes e golpes não mudam).
                          text: !_busy && widget.online != null
                              ? tr(widget.online!.message)
                              // A Bolsa: a descrição do item tocado (ou a pergunta) na caixa.
                              : waiting && _menu == 'bag'
                                  ? (bagPicked != null ? '${bagPicked.name}: ${bagPicked.help}' : tr('Escolha um item.'))
                              // O time aberto: a pergunta dele na caixa (como no jogo).
                              : waiting && _menu == 'party' && _summary == null
                                  ? (_b.needSwitch ? tr('Escolha o próximo Pokémon') : _item != null ? tr('Usar em qual Pokémon?') : tr('Escolha um Pokémon.'))
                              // Derrubou o do adversário: a pergunta do "Shift", com quem ele vai mandar (como nos jogos).
                              : waiting && _b.shiftPending && _menu == 'main'
                                  ? (_b.shiftNext != null && _b.shiftNext! >= 0 && _b.shiftNext! < _b.teams[1].length
                                      ? tr('O adversário vai mandar {0}. Quer trocar de Pokémon?').replaceAll('{0}', '${_b.teams[1][_b.shiftNext!].name} (${_b.teams[1][_b.shiftNext!].types.map((t) => tr('${t[0].toUpperCase()}${t.substring(1)}')).join('/')})')
                                      : tr('O adversário vai mandar outro Pokémon. Quer trocar de Pokémon?'))
                              // Hora de escolher (como no jogo e na dupla): "O que Charizard vai fazer?".
                              : waiting && _menu == 'rotate'
                                  ? tr('Quem gira para a frente?')
                              : waiting && (_menu == 'main' || _menu == 'fight') && !_b.needSwitch
                                  ? '${tr('O que')} ${(_rotatePick != null && _rotatePick! < _b.teams[0].length ? _b.teams[0][_rotatePick!] : current).name} ${tr('vai fazer?')}'
                                  // No fim, o recado do resultado também vem na caixa (em partes, se precisar).
                                  : !_busy && _b.winner != null && (widget.endNote.isNotEmpty || (_persona != null && _b.winner == 0))
                                      ? '$_text${_persona != null && _b.winner == 0 ? ' 💬 ${_persona.name}: “${tr(_persona.beat)}”' : ''}${widget.endNote.isNotEmpty ? ' ${widget.endNote}' : ''}'
                                      : _text,
                        ),
                      ),
                      // O menu e os golpes dentro da tela, acima da sua caixa de HP (como no port).
                      if (controlsGrid != null && !_vsOn)
                        Positioned(
                          key: const ValueKey('battle-bottom-grid'),
                          right: w * 0.0125,
                          // Com o time ou a Bolsa abertos por cima do campo, as opções ficam embaixo, ao lado do texto.
                          // Ao lado da caixa de texto, embaixo da sua caixa de vida.
                          bottom: h * 0.085,
                          width: w * 0.36,
                          height: h * 0.145,
                          child: _PortScope(child: controlsGrid)),
                      // A barra de dicas embaixo (como no port): o que o toque faz, os efeitos do campo, a velocidade, o registro e o Voltar.
                      Positioned(
                        key: const ValueKey('battle-bottom-footer'),
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: h * 0.067,
                        child: MediaQuery.withNoTextScaling(child: Container(
                          decoration: const BoxDecoration(color: Color(0xFF15181F), border: Border(top: BorderSide(color: Color(0xFF22D3EE), width: 2))),
                          padding: EdgeInsets.symmetric(horizontal: w * 0.01),
                          child: Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(border: Border.all(color: const Color(0xFF9CA3AF), width: 1.5), borderRadius: BorderRadius.circular(4)),
                              child: m.Text('✋', style: TextStyle(fontSize: w * 0.016)),
                            ),
                            SizedBox(width: w * 0.01),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: m.Text(
                                  waiting && _menu == 'fight' ? tr('Toque: usar · Segure: detalhes') : waiting ? tr('Toque: escolher') : tr('Toque: próximo'),
                                  style: TextStyle(fontFamily: 'PixelifySans', color: const Color(0xFFCBD5E1), fontSize: w * 0.017, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                            SizedBox(width: w * 0.01),
                            // Preso ao golpe pelo item de escolha: o aviso aqui também.
                            if (waiting && _menu == 'fight') _ChoiceLock(_b.active(0)),
                            Expanded(child: _FieldBar(conditions: _b.fieldConditions(), onLog: _logButton(context), bare: true)),
                            if (controlsFooter != null) SizedBox(height: h * 0.055, width: w * 0.12, child: _PortScope(child: controlsFooter)),
                          ]),
                        )),
                      ),
                      // A Bolsa ocupa o campo inteiro (a lista rola por dentro); o time rola se não couber.
                      if (fieldPanel != null)
                        // O time fica em cima da caixa de texto (a fala "Escolha um Pokémon" aparece nela).
                        Positioned(
                            key: const ValueKey('battle-panel'),
                            left: 0,
                            right: 0,
                            top: 0,
                            bottom: _menu == 'bag' ? h * 0.235 : 0,
                            child: _Appear(key: ValueKey(_menu), child: _menu == 'bag' || _summary == null ? fieldPanel : SingleChildScrollView(child: fieldPanel))),
                      // A tela VS por cima de tudo: só os dois treinadores (o resto some até ela acabar).
                      if (_vsOn)
                        Positioned.fill(
                          child: _VsSplash(
                            vs: _vsInfo,
                            me: _myTrainer,
                            myName: _myName(),
                            foeMon: widget.wild ? widget.battle.teams[1][widget.battle.activeIndex[1]] : null,
                            coach: widget.wild ? null : _coach,
                            width: w,
                            onSkip: () => _vsSkip.isCompleted ? null : _vsSkip.complete(),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
        ),
      ]),
        // Texto e menus: a tela de baixo (como no DS), sempre do mesmo tamanho e com lugar fixo para cada coisa.
        bottom: _BottomScreen(
          // No menu principal também (antes ficava vazio): as fraquezas do adversário. Igual ao site.
          inField: true,
          extra: waiting && (widget.online?.waitForSwitch ?? false)
              ? FilledButton(onPressed: () => widget.online!.onAction({'kind': 'wait', 'index': 0}), child: const Text('Aguardar troca do amigo'))
              : !_busy && _b.winner != null
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // O recado do resultado (endNote) aparece na caixa de texto.
            // Battle Factory (keepMine): vencendo, a tela do andar abre sozinha (uma confirmação só: a do resultado).
            if (!_busy && _b.winner != null && widget.online == null && widget.next != null && !(widget.keepMine && _b.winner == 0)) ...[
              const SizedBox(height: 14),
              PillButton(
                key: const ValueKey('next-challenger'),
                label: widget.next!.label,
                expand: true,
                gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFDC2626)]),
                onPressed: widget.next!.onTap,
              ),
            ],
            if (!_busy && _b.winner != null && widget.online == null && !(widget.keepMine && _b.winner == 0)) ...[
              if (widget.canAgain) ...[
              const SizedBox(height: 14),
              PillButton(
                label: tr('Batalhar de novo'),
                expand: true,
                gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF9333EA)]),
                onPressed: widget.onAgain,
              ),
              ],
              if (widget.onRematch != null && _b.winner != 0) ...[
                const SizedBox(height: 8),
                PillButton(
                  key: const ValueKey('rematch'),
                  label: '🔁 ${tr('Revanche (o mesmo sorteio)')}',
                  expand: true,
                  gradient: const LinearGradient(colors: [Color(0xFF0EA5E9), Color(0xFF6366F1)]),
                  onPressed: widget.onRematch,
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(onPressed: widget.onExit, child: Text(widget.foeName.isEmpty ? 'Trocar os times' : 'Sair')),
            ],
            if (!_busy && _b.winner != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(key: const ValueKey('battle-summary'), onPressed: _showLog, icon: const Icon(Icons.receipt_long), label: const Text('Resumo e registro')),
            ],
                ])
              : null,
        ),
    );
  }
}

/// O resumo do fim da batalha (igual ao do site): turnos, o MVP e o dano
/// causado, recebido e os nocautes de cada Pokémon dos dois lados.
class _BattleSummary extends StatelessWidget {
  final TurnBattle battle;
  final Map<(int, int), List<int>> stats;
  final int turns;
  final List<BattleKo> kos;
  const _BattleSummary({required this.battle, required this.stats, required this.turns, this.kos = const []});

  @override
  Widget build(BuildContext context) {
    final c = SiteColors.of(context);
    final mine = stats.entries.where((e) => e.key.$1 == 0).toList()..sort((a, b) => b.value[0] != a.value[0] ? b.value[0] - a.value[0] : b.value[2] - a.value[2]);
    final mvp = mine.isEmpty || mine.first.value[0] == 0 ? null : mine.first;
    final title = battle.winner == 0 ? 'Vitória!' : battle.winner == -1 ? 'Empate' : 'Derrota';
    Widget row(int side, int index) {
      final mon = battle.teams[side][index];
      final r = stats[(side, index)] ?? const [0, 0, 0];
      final style = TextStyle(color: mon.hp <= 0 ? c.muted : c.text, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()]);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          SizedBox.square(dimension: 26, child: PokemonSprite(mon.id, shiny: mon.shiny, fill: 0.95)),
          const SizedBox(width: 6),
          Expanded(child: m.Text(mon.name, overflow: TextOverflow.ellipsis, style: TextStyle(color: mon.hp <= 0 ? c.muted : c.text, fontSize: 13, decoration: mon.hp <= 0 ? TextDecoration.lineThrough : null))),
          SizedBox(width: 56, child: m.Text('⚔️ ${r[0]}', textAlign: TextAlign.right, style: style)),
          SizedBox(width: 56, child: m.Text('🛡️ ${r[1]}', textAlign: TextAlign.right, style: style)),
          SizedBox(width: 40, child: m.Text('💥 ${r[2]}', textAlign: TextAlign.right, style: style)),
        ]),
      );
    }

    return Column(key: const ValueKey('battle-summary-card'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(title, style: TextStyle(color: c.text, fontSize: 20, fontWeight: FontWeight.w800))),
        m.Text(tr('{0} turnos').replaceAll('{0}', '$turns'), style: TextStyle(color: c.muted, fontSize: 12)),
      ]),
      if (mvp != null) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0x1AFFCB05), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x66FFCB05))),
          child: Row(children: [
            SizedBox.square(dimension: 48, child: PokemonSprite(battle.teams[0][mvp.key.$2].id, shiny: battle.teams[0][mvp.key.$2].shiny)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const m.Text('MVP', style: TextStyle(color: Color(0xFFFFCB05), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                m.Text(battle.teams[0][mvp.key.$2].name, style: TextStyle(color: c.text, fontWeight: FontWeight.w700)),
                m.Text(tr('{0} de dano · {1} nocautes').replaceAll('{0}', '${mvp.value[0]}').replaceAll('{1}', '${mvp.value[2]}'), style: TextStyle(color: c.muted, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ],
      for (final (icon, text) in BattleAnalysis.of(kos, [for (final t in battle.teams) t.length], [for (final t in battle.teams) [for (final mon in t) mon.name]], battle.winner))
        Padding(
          key: const ValueKey('battle-analysis'),
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            m.Text(icon),
            const SizedBox(width: 6),
            Expanded(child: m.Text(text, style: TextStyle(color: c.text, fontSize: 12))),
          ]),
        ),
      for (final side in [0, 1]) ...[
        const SizedBox(height: 10),
        Text(side == 0 ? 'Seu time' : 'Adversário', style: TextStyle(color: side == 0 ? const Color(0xFF38BDF8) : const Color(0xFFF87171), fontSize: 12, fontWeight: FontWeight.w800)),
        for (var i = 0; i < battle.teams[side].length; i++) row(side, i),
      ],
    ]);
  }
}

/// Os botões dentro do campo, no estilo do port de Black & White (o menu em 4 cores, os golpes escuros com a cor do
/// tipo na borda). Fora dele (a dupla e a tripla), o estilo de sempre.
class _PortScope extends InheritedWidget {
  const _PortScope({required super.child});
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_PortScope>() != null;
  @override
  bool updateShouldNotify(_PortScope old) => false;
}

/// As cores do menu do port: LUTAR vermelho, BOLSA amarelo, POKÉMON verde, FUGIR azul.
const _portMenuColors = {
  'LUTAR': [Color(0xFFC62828), Color(0xFF7F1D1D), Color(0xFFFCA5A5)],
  'BOLSA': [Color(0xFFCA8A04), Color(0xFF854D0E), Color(0xFFFDE68A)],
  'POKÉMON': [Color(0xFF15803D), Color(0xFF14532D), Color(0xFF86EFAC)],
  'FUGIR': [Color(0xFF1D4ED8), Color(0xFF1E3A8A), Color(0xFF93C5FD)],
};

const _portMenuText = TextStyle(fontFamily: 'PixelifySans', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15, shadows: [Shadow(color: Colors.black, offset: Offset(1, 1))]);

const _portCut = BeveledRectangleBorder(borderRadius: BorderRadius.only(topLeft: Radius.circular(7), bottomRight: Radius.circular(7)));

/// Embaixo da tela do time na batalha (na tela inteira): a pergunta e os botões (TROCAR / DADOS / CANCELAR ou Voltar).
Widget _partyFooter(String prompt, List<Widget> buttons) => _PortScope(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Container(
            key: const ValueKey('party-prompt'),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: const Color(0xEB14161C), border: Border.all(color: const Color(0xFF8B93A1), width: 2)),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(prompt, style: const TextStyle(fontFamily: 'PixelifySans', color: Colors.white, fontWeight: FontWeight.w600))),
          ),
        ),
        for (final b in buttons) ...[const SizedBox(width: 6), Flexible(child: SizedBox(width: 120, child: b))],
      ]),
    );

class _MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _MenuButton(this.label, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    if (_PortScope.of(context)) {
      final c = _portMenuColors[label];
      return SizedBox.expand(
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Material(
            shape: _portCut.copyWith(side: BorderSide(color: c?[2] ?? const Color(0xFF8B93A1), width: 2)),
            clipBehavior: Clip.antiAlias,
            color: c == null ? const Color(0xEB14161C) : null,
            child: Ink(
              decoration: c == null ? null : BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c[0], c[1]])),
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: c == null ? Alignment.center : Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Text('▸ ', style: _portMenuText),
                        Text(tr(label), style: _portMenuText),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    // No tema: escuro no tema escuro, branco no claro (igual ao site).
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Ocupa o lugar dela na tela de baixo (a grade do menu ou a linha do Voltar).
    return SizedBox.expand(
        child: Material(
          color: dark ? const Color(0xFF3A3A3A) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: dark ? const Color(0xFF7A7A7A) : Colors.transparent)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Opacity(opacity: onTap == null ? 0.4 : 1, child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: dark ? Colors.white : const Color(0xFF0F172A), fontWeight: FontWeight.w900))),
                ),
              ),
            ),
          ),
        ),
      );
  }
}

/// O item que ele segura (para a tela do time na troca): ' · 🎒 item', ou vazio.
String _heldTag(TurnBattle b, int side, int i) {
  final item = summaryOf(b, side, i).item;
  return item.isEmpty ? '' : ' · 🎒 $item';
}

/// Os dados de um Pokémon (a tela de resumo, como no jogo). Na normal e na dupla.
SummaryData summaryOf(TurnBattle b, int side, int i) {
    final mon = b.teams[side][i];
    final team = (b.simulatorState?['sides'] as List?)?[side]?['team'] as List?;
    final st = team != null && i < team.length ? team[i] as Map : null;
    final stMoves = (st?['moves'] as List?)?.cast<Map>() ?? const [];
    return SummaryData(
      id: mon.id,
      shiny: mon.shiny,
      name: mon.name,
      level: mon.level,
      hp: mon.hp,
      maxHp: mon.maxHp,
      status: mon.status,
      types: [for (final t in (st?['types'] as List?) ?? mon.types) '$t'.toLowerCase()],
      ability: '${st?['ability'] ?? mon.ability}',
      item: '${st?['item'] ?? mon.simulationItem ?? ''}',
      stats: {for (final e in ((st?['stats'] as Map?) ?? const {}).entries) if (e.key != 'hp') '${e.key}': (e.value as num).toInt()},
      boosts: {for (final e in mon.boosts.entries) e.key: e.value},
      moves: [
        for (var k = 0; k < mon.moves.length; k++)
          SummaryMove(mon.moves[k].name, mon.moves[k].type, ((k < stMoves.length ? stMoves[k]['pp'] : null) as num?)?.toInt() ?? mon.moves[k].pp,
              ((k < stMoves.length ? stMoves[k]['maxPp'] : null) as num?)?.toInt() ?? mon.moves[k].maxPp),
      ],
    );
  }

/// O que abre por cima do campo (a Bolsa, o time) aparece subindo de leve e clareando, em vez de surgir de uma vez.
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child)),
        child: child,
      );
}

/// O estilo das falas na caixa de texto (o mesmo para medir e para mostrar).
const _dialogStyle = TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.bold);

/// O tamanho da letra da caixa: o do celular, mas sempre cabendo duas linhas (como nos jogos).
TextScaler dialogScaler(Size box, TextScaler scaler) =>
    box.isEmpty ? scaler : TextScaler.linear(min(scaler.scale(14) / 14, box.height / (2 * 14 * 1.25 + 1)));

/// Divide a fala em partes que cabem na caixa de texto (como nos jogos: a caixa não aumenta; o resto vem depois).
List<String> dialogPages(String text, Size box, TextScaler scaler) {
  if (box.isEmpty || text.isEmpty) return [text];
  scaler = dialogScaler(box, scaler);
  bool fits(String part) {
    final painter = TextPainter(text: TextSpan(text: part, style: _dialogStyle), textDirection: TextDirection.ltr, textScaler: scaler)..layout(maxWidth: box.width);
    return painter.height <= box.height + 0.5;
  }
  if (fits(text)) return [text];
  final pages = <String>[];
  var page = '';
  for (final word in text.split(' ')) {
    final next = page.isEmpty ? word : '$page $word';
    if (page.isEmpty || fits(next)) {
      page = next;
    } else {
      pages.add(page);
      page = word;
    }
  }
  if (page.isNotEmpty) pages.add(page);
  return pages;
}

/// A caixa de texto da batalha (a mesma na normal e na dupla): sempre do mesmo tamanho; toda fala aparece nela e,
/// se não couber, em partes (tocar passa para a próxima parte; na última, passa a fala).
class _DialogBox extends StatefulWidget {
  const _DialogBox({super.key, required this.text, required this.dark, this.onTap, this.onSize, this.port = false});
  final String text;
  final bool dark;

  /// Como no port de Black & White: escura, de cantos cortados, com a fonte de pixel.
  final bool port;
  final VoidCallback? onTap;
  final ValueChanged<Size>? onSize;

  @override
  State<_DialogBox> createState() => _DialogBoxState();
}

class _DialogBoxState extends State<_DialogBox> {
  int _page = 0;

  @override
  void didUpdateWidget(covariant _DialogBox old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _page = 0;
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark || widget.port;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      // A caixa de diálogo no tema: escura no tema escuro, branca no claro (igual ao site).
      decoration: widget.port
          ? ShapeDecoration(color: const Color(0xE614161C), shape: _portCut.copyWith(side: const BorderSide(color: Color(0xFF8B93A1), width: 2)))
          : dark
          ? BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Hud.tint(const Color(0xFF4D4D4D), 0.12), Hud.tint(const Color(0xFF2E2E2E), 0.12)]),
              border: Border.all(color: const Color(0xFF1A1A1A), width: 3),
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Color(0xFF7A7A7A), spreadRadius: -2, blurRadius: 0)],
            )
          : BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFF334155), width: 3), borderRadius: BorderRadius.circular(8)),
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        widget.onSize?.call(size);
        final pages = dialogPages(widget.text, size, MediaQuery.textScalerOf(context));
        final page = min(_page, pages.length - 1);
        final more = page < pages.length - 1;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => more ? setState(() => _page = page + 1) : widget.onTap?.call(),
          child: Stack(children: [
            Positioned.fill(
              child: ClipRect(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: m.Text(pages[page], textScaler: dialogScaler(size, MediaQuery.textScalerOf(context)), style: _dialogStyle.copyWith(fontFamily: widget.port ? 'PixelifySans' : null, color: dark ? Colors.white : const Color(0xFF0F172A), shadows: dark ? _bwShadow : null)),
                ),
              ),
            ),
            // Tem mais: a setinha piscando no canto, como nos jogos.
            if (more) Positioned(right: 0, bottom: 0, child: MoreArrow(key: const ValueKey('battle-text-more'), color: dark ? Colors.white : const Color(0xFF0F172A))),
          ]),
        );
      }),
    );
  }
}

/// O menu da batalha (LUTAR, BOLSA / POKÉMON, FUGIR) em 2×2, no mesmo lugar dos golpes.
Widget _menuGrid(List<Widget> buttons) => Column(children: [
      for (final (row, pair) in [buttons.take(2).toList(), buttons.skip(2).take(2).toList()].indexed) ...[
        if (row > 0) const SizedBox(height: 6),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Sempre as duas fileiras (cada botão no seu lugar), mesmo com menos de 4.
            Expanded(child: pair.isNotEmpty ? pair[0] : const SizedBox()),
            const SizedBox(width: 6),
            Expanded(child: pair.length > 1 ? pair[1] : const SizedBox()),
          ]),
        ),
      ],
    ]);

/// Embaixo da tela da batalha (que agora tem tudo dentro, como no port de Black & White): só as escolhas do fim
/// (Continuar, Batalhar de novo, Sair...).
class _BottomScreen extends StatelessWidget {
  const _BottomScreen({this.extra, this.inField = true});

  /// Sempre dentro do campo (o menu e os golpes ficam lá).
  final bool inField;

  final Widget? extra;

  /// A altura que a tela de baixo tinha (o Pokelike ainda usa a mesma para as telas dele não mudarem de tamanho).
  static double height(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) * 2 + 6 + 6 + (12 + MediaQuery.textScalerOf(context).scale(18) + MediaQuery.textScalerOf(context).scale(19)) * 2 + 6 + 6 + MediaQuery.textScalerOf(context).scale(20) + 24;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (extra != null) Padding(key: const ValueKey('battle-extra'), padding: const EdgeInsets.only(top: 10), child: extra),
      ]);
}

/// A altura da tela de baixo da batalha (com a borda) e a da faixa entre o campo e ela: a corrida usa as mesmas, para
/// nada mudar de tamanho nem de lugar entre a corrida e a batalha.
double battleBottomHeight(BuildContext context) => _BottomScreen.height(context) + 16;
double battleBarHeight(BuildContext context) => MediaQuery.textScalerOf(context).scale(15) + 12;

/// O que o item da Bolsa faz (na caixa de texto, ao tocar nele). Igual ao site.
/// O que cada item X faz (a ajuda na Bolsa). Igual ao site.
const _xHelp = {'atk': 'Ataque', 'def': 'Defesa', 'spa': 'Ataque Especial', 'spd': 'Defesa Especial', 'spe': 'Velocidade', 'accuracy': 'Precisão'};

String _itemHelp(BattleItem it, bool healPct) => it.ball
    ? tr('Jogar no Pokémon selvagem')
    : it.x == 'crit'
    ? tr('Aumenta a chance de golpe crítico de quem está em campo')
    : it.x == 'mist'
    ? tr('Protege os atributos do time contra quedas por 5 turnos')
    : it.x.isNotEmpty
    ? tr('+2 de {0} para quem está em campo').replaceAll('{0}', tr(_xHelp[it.x]!))
    : it.revive
        ? tr('Revive com metade do HP')
        : it.heal >= 9999
            ? tr('Recupera todo o HP')
            : healPct
                ? tr('Recupera {0}% do HP').replaceAll('{0}', '${((const {'potion': 0.25, 'super-potion': 0.5, 'hyper-potion': 0.75}[it.slug] ?? 0) * 100).round()}')
                : tr('Recupera {0} de HP').replaceAll('{0}', '${it.heal}');


/// Os 4 golpes (2 por linha), iguais na batalha normal e na dupla/tripla: a altura pelas duas linhas de texto
/// (cresce com o texto maior).
Widget moveGrid(BuildContext outer, List<Widget> children) => Builder(builder: (context) => _PortScope.of(context) ? _menuGrid(children) : GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: 12 + MediaQuery.textScalerOf(context).scale(18) + MediaQuery.textScalerOf(context).scale(19),
      ),
      children: children,
    ));

/// O botão de golpe (e de alvo): a cor do tipo, o nome em cima; embaixo o PP/crítico/dano à esquerda e a eficácia
/// à direita (os dois diminuem se não couberem). O mesmo na batalha normal e na dupla/tripla.
class _MoveButton extends StatelessWidget {
  const _MoveButton(
      {this.inkKey, required this.label, required this.color, required this.onTap, this.onLongPress, this.details = const [], this.effect, this.faded = false, this.wide = false});
  final Key? inkKey;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  /// Segurar: a janela do golpe (o que ele faz, poder, precisão, dano...).
  final VoidCallback? onLongPress;
  final List<Widget> details;
  final Widget? effect;
  final bool faded;

  /// Na dupla: o nome e o PP em cima e, embaixo, a linha inteira para como o golpe pega em cada adversário.
  final bool wide;

  /// Como no port: escuro, com a cor do tipo na borda esquerda, o nome grande e o PP embaixo.
  Widget _port() => Opacity(
        opacity: faded || onTap == null ? 0.45 : 1,
        child: Material(
          shape: _portCut.copyWith(side: const BorderSide(color: Color(0xFF8B93A1), width: 2)),
          clipBehavior: Clip.antiAlias,
          color: const Color(0xEB14161C),
          child: InkWell(
            key: inkKey,
            onTap: onTap,
            onLongPress: onLongPress,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 5, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  // Tudo encolhe para caber no botão (o tamanho do botão vem da tela, como no port).
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      m.Text(label, maxLines: 1, style: const TextStyle(fontFamily: 'PixelifySans', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15, shadows: [Shadow(color: Colors.black, offset: Offset(1, 1))])),
                      if (details.isNotEmpty || effect != null) Row(mainAxisSize: MainAxisSize.min, children: [for (final d in details) ...[d, const SizedBox(width: 4)], ?effect]),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => _PortScope.of(context) ? _port() : Material(
        color: color.withAlpha(faded || onTap == null ? 100 : 255),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: inkKey,
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: wide
                  ? [
                      // Em cima o nome e o PP; embaixo como pega em cada adversário e o resto (a chance de crítico).
                      Row(children: [
                        Expanded(child: m.Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13))),
                        if (details.isNotEmpty) details.first,
                      ]),
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [?effect, ...details.skip(1)])),
                      ),
                    ]
                  : [
                m.Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
                Row(children: [
                  Flexible(
                    flex: 6,
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: details)),
                  ),
                  const Spacer(),
                  if (effect != null)
                    Flexible(
                      flex: 4,
                      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: effect),
                    ),
                ]),
                    ],
            ),
          ),
        ),
      );
}

/// O clima caindo por cima do campo (chuva, areia, granizo, neve) ou o brilho
/// do sol. Igual ao site (index.css, .weather-*).
const _fieldChip = {
  'rain': ('🌧️', 'Chuva'), 'sun': ('☀️', 'Sol forte'), 'sand': ('🏜️', 'Tempestade de areia'), 'hail': ('🧊', 'Granizo'), 'snow': ('❄️', 'Neve'), 'wind': ('🌪️', 'Ventos fortes'),
  'grassy': ('🌿', 'Campo de grama'), 'electric': ('⚡', 'Campo elétrico'), 'misty': ('🌫️', 'Campo de névoa'), 'psychic': ('🔮', 'Campo psíquico'),
};

/// O clima e o terreno no alto do campo, com os turnos que faltam (sem número: sem fim). Igual ao site.
class _FieldChip extends StatelessWidget {
  const _FieldChip(this.weather, this.terrain, this.weatherTurns, this.terrainTurns);
  final String weather, terrain;
  final int weatherTurns, terrainTurns;

  @override
  Widget build(BuildContext context) {
    final items = [(weather, weatherTurns), (terrain, terrainTurns)].where((i) => _fieldChip.containsKey(i.$1)).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(key: const ValueKey('field-chip'), mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final (k, turns) in items)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(99)),
          child: Text('${_fieldChip[k]!.$1} ${tr(_fieldChip[k]!.$2)}${turns > 0 ? ' · $turns' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
        ),
    ]);
  }
}

class _WeatherFx extends StatefulWidget {
  const _WeatherFx(this.weather, {this.terrain = '', this.place = ''});
  final String weather;

  /// Terreno (o chão muda de cor e brilha) e o efeito do lugar (diamantes, pedras e cinzas caindo, névoa, frio, aura,
  /// correnteza). Igual ao site (index.css, .terrain-* e .place-*).
  final String terrain, place;
  @override
  State<_WeatherFx> createState() => _WeatherFxState();
}

class _WeatherFxState extends State<_WeatherFx> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_WeatherFx old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Só anima com clima (e sem "reduzir animações" no celular).
  void _sync() {
    if (widget.weather.isNotEmpty || widget.terrain.isNotEmpty || widget.place.isNotEmpty) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => CustomPaint(
            painter: _WeatherPainter(widget.weather, still ? 0 : _clock.value * 6, terrain: widget.terrain, place: widget.place),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

/// Desenha as partículas do clima no tempo [t] (segundos, volta a cada 6).
class _WeatherPainter extends CustomPainter {
  const _WeatherPainter(this.weather, this.t, {this.terrain = '', this.place = ''});
  final String weather, terrain, place;
  final double t;

  /// O terreno: a metade de baixo do campo na cor dele, pulsando.
  void _terrain(Canvas canvas, Size size) {
    final color = const {'grassy': Color(0xFF4ADE80), 'electric': Color(0xFFFACC15), 'misty': Color(0xFFF472B6), 'psychic': Color(0xFFC084FC)}[terrain];
    if (color == null) return;
    final pulse = 0.75 + 0.25 * cos(t * pi * 2 / 2.4);
    final rect = Rect.fromLTWH(0, size.height * 0.45, size.width, size.height * 0.55);
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, color.withValues(alpha: 0.45 * pulse)]).createShader(rect));
  }

  /// O efeito do lugar: partículas simples (caindo, de lado ou flutuando).
  void _place(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (place) {
      case 'miasma' || 'haunt':
        final color = place == 'miasma' ? const Color(0xFFA855F7) : const Color(0xFFA78BFA);
        for (var i = 0; i < 4; i++) {
          // No chão do cenário.
          final c = Offset((_hash(i, 1) + 0.04 * sin(t + i)) * w, (0.6 + 0.35 * _hash(i, 2)) * h);
          canvas.drawCircle(c, w * (0.12 + 0.08 * _hash(i, 3)), Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.32), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: w * 0.2)));
        }
        return;
      case 'current' || 'chill':
        final paint = Paint()
          ..color = (place == 'current' ? const Color(0xFFBAE6FD) : const Color(0xFFE0F2FE)).withValues(alpha: 0.65)
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 24; i++) {
          final x = ((_hash(i, 1) + t * (place == 'current' ? 0.5 : 0.8)) % 1.0) * w;
          // A correnteza no chão (na água); o frio pelo ar.
          final y = (place == 'current' ? 0.5 + 0.5 * _hash(i, 2) : _hash(i, 2)) * h;
          canvas.drawLine(Offset(x, y), Offset(x + w * 0.05, y + (place == 'current' ? sin(t * 3 + i) * 3 : 0)), paint);
        }
        return;
      case 'spores':
        // Esporos subindo devagar.
        for (var i = 0; i < 24; i++) {
          final y = (1 - (_hash(i, 1) + t * 0.15) % 1.0) * h;
          final x = (_hash(i, 2) + 0.03 * sin(t + i)) * w;
          canvas.drawCircle(Offset(x, y), 1.4 + 1.2 * _hash(i, 3), Paint()..color = const Color(0xCCD9F99D));
        }
        return;
      case 'quicksand':
        final c = Offset(w * 0.5, h * 0.85);
        canvas.drawOval(Rect.fromCenter(center: c, width: w * (0.9 + 0.05 * sin(t * 2)), height: h * 0.3),
            Paint()..shader = const RadialGradient(colors: [Color(0x73B48C50), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: w * 0.5)));
        return;
      case 'storm':
        // No céu do cenário: nuvens escuras e um clarão de vez em quando (a cada 3 s).
        final sky = Rect.fromLTWH(0, 0, w, h * 0.5);
        canvas.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x401E1E3C), Colors.transparent]).createShader(sky));
        if (t % 3 > 2.65) {
          canvas.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x8CFFFFDC), Colors.transparent]).createShader(sky));
        }
        return;
      case 'fog':
        // A neblina cobre o campo todo, andando devagar.
        canvas.drawRect(Offset.zero & size, Paint()..shader = LinearGradient(
              begin: Alignment(-1 + sin(t * 0.25), 0),
              end: Alignment(1 + sin(t * 0.25), 0),
              colors: const [Color(0x8CE2E8F0), Color(0x40E2E8F0), Color(0x99E2E8F0), Color(0x4DE2E8F0)],
              stops: const [0, 0.3, 0.6, 1]).createShader(Offset.zero & size));
        return;
      case 'aurora':
        // No céu do cenário.
        final rect = Rect.fromLTWH(0, 0, w, h * 0.5);
        canvas.drawRect(rect, Paint()..shader = LinearGradient(
              begin: Alignment(-1 + sin(t * 0.5), -1),
              end: Alignment(1 + sin(t * 0.5), 0.2),
              colors: const [Color(0x4D34D399), Colors.transparent, Color(0x40818CF8), Colors.transparent],
              stops: const [0, 0.3, 0.45, 0.6]).createShader(rect));
        return;
      case 'diamonds' || 'rockfall' || 'ashes':
        if (place == 'ashes') canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x26783214));
        for (var i = 0; i < 36; i++) {
          final speed = place == 'ashes' ? 0.2 : place == 'rockfall' ? 1.1 : 0.7;
          final y = ((_hash(i, 1) + t * speed * (0.75 + 0.5 * _hash(i, 3))) % 1.0) * h;
          final x = (_hash(i, 2) + (place == 'ashes' ? y / h * 0.1 : 0)) % 1.0 * w;
          if (place == 'diamonds') {
            final s = 2.5 + 2 * _hash(i, 4);
            canvas.drawPath(Path()..moveTo(x, y - s)..lineTo(x + s * 0.7, y)..lineTo(x, y + s)..lineTo(x - s * 0.7, y)..close(), Paint()..color = const Color(0xFFE0F2FE));
          } else {
            canvas.drawCircle(Offset(x, y), place == 'rockfall' ? 2.5 + 1.5 * _hash(i, 4) : 1.6, Paint()..color = place == 'rockfall' ? const Color(0xFF857A6A) : (i.isEven ? const Color(0xFFFB923C) : const Color(0xFF78716C)));
          }
        }
    }
  }

  /// Posição fixa (0 a 1) de cada partícula, sem sorteio a cada quadro.
  static double _hash(int i, int k) {
    final v = sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    _terrain(canvas, size);
    _place(canvas, size);
    paintWeatherGround(canvas, weather, t, w, h);
    if (weather == 'wind') {
      // Ventos fortes (Delta Stream): riscos brancos passando de lado.
      final paint = Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 26; i++) {
        final x = (1 - (_hash(i, 1) + t * 1.6) % 1.0) * w;
        final y = _hash(i, 2) * h;
        canvas.drawLine(Offset(x, y), Offset(x + w * (0.06 + 0.06 * _hash(i, 3)), y), paint);
      }
      return;
    }
    if (weather == 'sun') {
      // Brilho do sol pulsando no canto.
      final glow = 0.8 + 0.2 * cos(t * pi * 2 / 3);
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(0.68, -0.88),
              radius: 0.9,
              colors: [const Color(0xFFFFF4C8).withValues(alpha: 0.75 * glow), const Color(0xFFFFD678).withValues(alpha: 0.25 * glow), Colors.transparent],
              stops: const [0, 0.3, 0.6],
            ).createShader(Offset.zero & size));
      return;
    }
    if (weather == 'sand') canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x40C9A063));
    // (quantas, velocidade em alturas por segundo, deriva x por y, cor, tamanho)
    final (count, speed, drift, color, len) = switch (weather) {
      'rain' => (70, 3.2, -0.25, const Color(0xBFDBE9FF), 0.06),
      'sand' => (60, 0.6, 0.0, const Color(0xCCE7C58A), 0.012),
      'hail' => (40, 1.6, -0.1, const Color(0xFFF4FBFF), 0.012),
      'snow' => (50, 0.35, 0.25, const Color(0xE6FFFFFF), 0.012),
      _ => (0, 0.0, 0.0, Colors.transparent, 0.0),
    };
    final paint = Paint()
      ..color = color
      ..strokeWidth = weather == 'rain' ? 1.3 : 1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final sp = speed * (0.75 + 0.5 * _hash(i, 3));
      final y = ((_hash(i, 1) + t * sp) % 1.0) * h;
      // A areia voa de lado; o resto cai inclinado (deriva).
      final dx = weather == 'sand' ? -t * 0.9 : y / h * drift;
      final x = (_hash(i, 2) + dx) % 1.0 * w;
      if (weather == 'rain') {
        canvas.drawLine(Offset(x, y), Offset(x + drift * len * h, y + len * h), paint);
      } else if (weather == 'snow') {
        canvas.drawCircle(Offset(x + sin(t * 2 + i) * 4, y), (1.4 + _hash(i, 4)) * 1.2, paint);
      } else {
        canvas.drawCircle(Offset(x, y), len * h * (0.8 + _hash(i, 4)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_WeatherPainter old) => old.t != t || old.weather != weather || old.terrain != terrain || old.place != place;
}

/// O Pokémon como no port de Black & White: o GIF animado inteiro, no tamanho de pixel do sprite (a caixa já vem do
/// tamanho certo, BattleFx.stage). Shiny, de costas, Dinamax (maior, contorno vermelho), Tera (brilho na cor do tipo) e
/// desmaiado (desce e some). Sem o GIF, o sprite de sempre ([fallback]). Igual ao site (PortSprite).
/// A caixa de HP do port de Black & White: escura com o canto cortado, o nome, "Lv.50", o "HP" em verde-amarelo e a
/// barra fina; a sua com os números e o XP embaixo. Igual ao site (PortHp).
/// A caixa de HP viva: treme quando ele perde vida e, com 20% ou menos, a borda pisca em vermelho (com o alarme dos
/// jogos, que já toca). Igual ao site.
class _LiveHp extends StatefulWidget {
  const _LiveHp({required this.hp, required this.max, required this.child});
  final int hp, max;
  final Widget child;

  @override
  State<_LiveHp> createState() => _LiveHpState();
}

class _LiveHpState extends State<_LiveHp> with TickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  bool get _low => widget.max > 0 && widget.hp > 0 && widget.hp / widget.max <= 0.2;

  @override
  void initState() {
    super.initState();
    if (_low) _blink.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LiveHp old) {
    super.didUpdateWidget(old);
    if (widget.hp < old.hp && AppSettings.instance.battleAnims) _shake.forward(from: 0);
    if (_low && !_blink.isAnimating) _blink.repeat(reverse: true);
    if (!_low && _blink.isAnimating) _blink.reset();
  }

  @override
  void dispose() {
    _shake.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_shake, _blink]),
        child: widget.child,
        builder: (context, child) {
          final dx = _shake.isAnimating ? sin(_shake.value * pi * 6) * 4 * (1 - _shake.value) : 0.0;
          return Transform.translate(
            offset: Offset(dx, 0),
            child: _low
                ? DecoratedBox(
                    key: const ValueKey('hp-low'),
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25 + 0.6 * _blink.value), width: 2)),
                    child: child)
                : child,
          );
        },
      );
}

/// O brilho no chão quando o Pokémon sai da Poké Ball: a luz cresce e some (como no Black & White 2). Igual ao site.
class _GroundGlow extends StatefulWidget {
  const _GroundGlow({super.key});

  @override
  State<_GroundGlow> createState() => _GroundGlowState();
}

class _GroundGlowState extends State<_GroundGlow> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final k = Curves.easeOut.transform(_c.value);
            return Opacity(
              opacity: (1 - _c.value).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.3 + 0.9 * k,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.rectangle,
                    gradient: RadialGradient(colors: [Color(0xE6FFFFFF), Color(0x80FFF3B0), Color(0x00FFF3B0)], stops: [0, 0.4, 1]),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

/// Um número de 0 a 1 que parece sorteado, sempre o mesmo para (i, n). Igual ao site (groundHash).
double groundHash(num i, num n) {
  final v = sin(i * 12.9898 + n * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// O clima no chão da batalha: os respingos da chuva nas poças, a poeira baixa da areia e o granizo
/// quicando, no tempo [t] (segundos). A mesma conta do site (paintWeatherGround em lib/weatherGround.js).
void paintWeatherGround(Canvas canvas, String weather, double t, double w, double h) {
  final s = w / 480;
  if (weather == 'rain') {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, 1.5 * s);
    for (var i = 0; i < 12; i++) {
      final cycle = 1.1 + (i % 3) * 0.2;
      final k = t / cycle + i * 0.37;
      final n = k.floor();
      final p = k - n;
      final x = groundHash(i, n) * w;
      final y = (0.6 + 0.36 * groundHash(i + 50, n)) * h;
      final rx = (4 + p * 18) * s;
      paint.color = Colors.white.withValues(alpha: (1 - p) * 0.55);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: rx * 0.6), paint);
    }
  } else if (weather == 'sand') {
    for (var i = 0; i < 7; i++) {
      final x = (((i * 0.31 - t * 0.22) % 1) + 1) % 1 * w * 1.4 - w * 0.2;
      final y = (0.66 + (i % 3) * 0.1) * h;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 140 * s, height: 18 * s), Paint()..color = const Color(0xFFD6B478).withValues(alpha: 0.16 + (i % 2) * 0.06));
    }
  } else if (weather == 'hail') {
    final size = max(3.0, 4.5 * s);
    for (var i = 0; i < 9; i++) {
      final k = t / 0.9 + i * 0.29;
      final n = k.floor();
      final p = k - n;
      final x0 = groundHash(i + 7, n) * w;
      final gy = (0.6 + 0.35 * groundHash(i + 90, n)) * h;
      final bounce = p < 0.5 ? sin(p / 0.5 * pi) * 14 * s : sin((p - 0.5) / 0.5 * pi) * 6 * s;
      final x = x0 + p * 10 * s;
      canvas.drawRect(Rect.fromLTWH(x.roundToDouble(), (gy - bounce - size).roundToDouble(), size, size), Paint()..color = const Color(0xFFF0F9FF).withValues(alpha: 1 - p * 0.8));
      if (p < 0.15) {
        canvas.drawRect(Rect.fromLTWH((x0 - 3 * s).roundToDouble(), gy.roundToDouble(), (6 * s + size).roundToDouble(), max(1.0, s.roundToDouble())), Paint()..color = Colors.white.withValues(alpha: 0.6 * (1 - p / 0.15)));
      }
    }
  }
}

/// Toca [builder] (t de 0 a 1) quando [value] sobe; parado, t = 1. A barra de EXP brilhando e o nível pulando.
class _OnRise extends StatefulWidget {
  const _OnRise({required this.value, required this.ms, required this.builder});
  final double value;
  final int ms;
  final Widget Function(double t) builder;

  @override
  State<_OnRise> createState() => _OnRiseState();
}

class _OnRiseState extends State<_OnRise> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms), value: 1);

  @override
  void didUpdateWidget(_OnRise old) {
    super.didUpdateWidget(old);
    if (widget.value > old.value && AppSettings.instance.battleAnims) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(_c.value));
}

/// O número do dano subindo do Pokémon (em verde quando cura). Igual ao site (.dmg-pop).
/// Golpe crítico: o carimbo "CRÍTICO!" em pixel (amarelo com contorno vermelho) estoura grande, assenta, fica um pouco
/// e some subindo. Igual ao site (.crit-stamp).
class _CritStamp extends StatelessWidget {
  const _CritStamp({required this.w});
  final double w;

  @override
  Widget build(BuildContext context) {
    const out = 3.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      builder: (context, t, _) {
        // Igual ao @keyframes crit-stamp: 0% grande e apagado, 15% menor, 25% um pouco maior, 32–80% parado, depois sobe e some.
        final scale = t < 0.15 ? 2.4 - (t / 0.15) * 1.5 : t < 0.25 ? 0.9 + (t - 0.15) / 0.1 * 0.15 : t < 0.32 ? 1.05 - (t - 0.25) / 0.07 * 0.05 : 1.0;
        final opacity = t < 0.15 ? t / 0.15 : t > 0.8 ? 1 - (t - 0.8) / 0.2 : 1.0;
        final rise = t > 0.8 ? (t - 0.8) / 0.2 * 0.4 : 0.0;
        final angle = (t < 0.15 ? -8 + (t / 0.15) * 2 : -6) * pi / 180;
        return FractionalTranslation(
          translation: Offset(-0.5, -0.5 - rise),
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: scale,
                child: m.Text(tr('CRÍTICO!'),
                    key: const ValueKey('crit-stamp'),
                    style: TextStyle(fontFamily: 'PixelifySans', fontSize: (w * 0.054).clamp(18.0, 44.0), fontWeight: FontWeight.w900, letterSpacing: 1.5, color: const Color(0xFFFDE047), shadows: [
                      for (final o in const [Offset(out, 0), Offset(-out, 0), Offset(0, out), Offset(0, -out), Offset(out, out)]) Shadow(color: const Color(0xFFB91C1C), offset: o),
                      const Shadow(color: Color(0x73000000), offset: Offset(5, 5)),
                    ])),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DmgPop extends StatelessWidget {
  const _DmgPop({required this.value, required this.w});
  final int value;
  final double w;

  @override
  Widget build(BuildContext context) {
    final out = w * 0.003;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      builder: (context, t, _) {
        final rise = t < 0.15 ? t / 0.15 * 0.4 : 0.4 + (t - 0.15) / 0.85 * 1.1;
        final opacity = t < 0.15 ? t / 0.15 : t > 0.7 ? (1 - (t - 0.7) / 0.3) : 1.0;
        final scale = t < 0.15 ? 0.6 + t / 0.15 * 0.6 : 1.2 - (t - 0.15).clamp(0.0, 0.2);
        return FractionalTranslation(
          translation: Offset(-0.5, -0.5 - rise),
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              // 0: o golpe errou ("Errou!", menor).
              child: m.Text(value == 0 ? tr('Golpe errou!') : value > 0 ? '+$value' : '$value',
                  key: value == 0 ? const ValueKey('miss-pop') : null,
                  style: TextStyle(fontFamily: 'PixelifySans', fontSize: value == 0 ? (w * 0.026).clamp(10.0, 16.0) : (w * 0.034).clamp(12.0, 22.0), fontWeight: FontWeight.w900, color: value == 0 ? const Color(0xFFE2E8F0) : value > 0 ? const Color(0xFF4ADE80) : Colors.white, shadows: [
                    for (final o in [Offset(out, 0), Offset(-out, 0), Offset(0, out), Offset(0, -out)]) Shadow(color: const Color(0xFF111111), offset: o),
                  ])),
            ),
          ),
        );
      },
    );
  }
}

/// Uma estrelinha amarela (a captura).
class _StarPainter extends CustomPainter {
  const _StarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const pts = [(0.5, 0.0), (0.61, 0.38), (1.0, 0.38), (0.69, 0.6), (0.8, 1.0), (0.5, 0.76), (0.2, 1.0), (0.31, 0.6), (0.0, 0.38), (0.39, 0.38)];
    final path = Path()..moveTo(pts[0].$1 * size.width, pts[0].$2 * size.height);
    for (final (x, y) in pts.skip(1)) {
      path.lineTo(x * size.width, y * size.height);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFDE047));
  }

  @override
  bool shouldRepaint(_StarPainter old) => false;
}

class _PortHp extends StatelessWidget {
  const _PortHp({required this.mon, required this.hp, required this.w, this.status, this.dmax = false, this.mine = false, this.exp});
  final BattleMon mon;
  final int hp;
  final double w;
  final String? status;
  final bool dmax, mine;
  final double? exp;

  /// Como no Black & White: a barra com o brilho em cima (verde, amarela, vermelha).
  static List<Color> _fill(double pct) => pct > 0.5
      ? const [Color(0xFF8CF7A6), Color(0xFF22C55E)]
      : pct > 0.2
          ? const [Color(0xFFFDE68A), Color(0xFFEAB308)]
          : const [Color(0xFFFCA5A5), Color(0xFFDC2626)];

  @override
  Widget build(BuildContext context) {
    final pct = mon.maxHp > 0 ? (hp / mon.maxHp).clamp(0.0, 1.0) : 0.0;
    // O contorno preto das letras (como a fonte do jogo).
    final outline = [
      Shadow(color: const Color(0xFF111111), offset: Offset(w * 0.0015, w * 0.0015)),
      Shadow(color: const Color(0xFF111111), offset: Offset(-w * 0.001, w * 0.001)),
      Shadow(color: const Color(0xFF111111), offset: Offset(w * 0.001, -w * 0.001)),
      Shadow(color: const Color(0xFF111111), offset: Offset(-w * 0.001, -w * 0.001)),
    ];
    final font = TextStyle(fontFamily: 'PixelifySans', color: Colors.white, fontSize: w * 0.023, fontWeight: FontWeight.w600, shadows: outline);
    final label = font.copyWith(fontSize: w * 0.0115, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, shadows: const [Shadow(color: Colors.black, offset: Offset(1, 1))]);
    Widget tag(String text, Color bg) => Container(
          margin: EdgeInsets.only(left: w * 0.006),
          padding: EdgeInsets.symmetric(horizontal: w * 0.005),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(2)),
          child: m.Text(text, style: font.copyWith(fontSize: w * 0.011, fontWeight: FontWeight.w700, shadows: const [])),
        );
    Widget bar(double value, List<Color> fill, Color track, double height, {bool steps = false}) => Container(
          height: height,
          decoration: BoxDecoration(color: track, border: Border.all(color: const Color(0xFF15171B), width: w * 0.0015)),
          child: Align(
            alignment: Alignment.centerLeft,
            // A de HP desce em degraus (pixels), como nos jogos; a de EXP enche lisa. Igual ao site.
            child: AnimatedFractionallySizedBox(
              duration: Duration(milliseconds: steps ? 800 : 700),
              curve: steps ? const StepCurve(16) : Curves.linear,
              widthFactor: value,
              heightFactor: 1,
              child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [fill[0], fill[0], fill[1], fill[1]], stops: const [0, 0.38, 0.38, 1]))),
            ),
          ),
        );
    final gender = mon.gender == 'M' ? ('♂', const Color(0xFF4FA3FF)) : mon.gender == 'F' ? ('♀', const Color(0xFFFF6B9D)) : null;
    // Tamanho fixo pela tela (como no port): o texto maior do celular não empurra a caixa.
    return MediaQuery.withNoTextScaling(
      child: ClipPath(
        key: ValueKey(mine ? 'port-hp-me' : 'port-hp-foe'),
        clipper: _CutCorner(w * 0.032, left: mine),
        child: Container(
          padding: mine ? EdgeInsets.fromLTRB(w * 0.036, w * 0.004, w * 0.012, w * 0.005) : EdgeInsets.fromLTRB(w * 0.012, w * 0.004, w * 0.036, w * 0.006),
          decoration: const BoxDecoration(
            // A caixa de vida do Black & White: cinza-escura com brilho em cima e a borda clara embaixo. Igual ao site.
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF04E525C), Color(0xF02C2F36), Color(0xF01E2025)], stops: [0, 0.45, 1]),
            border: Border(bottom: BorderSide(color: Color(0x8CC8CED8), width: 2)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              // O Alfa: a marca vermelha antes do nome. Igual ao site.
              if (mon.alpha)
                Padding(
                  padding: EdgeInsets.only(right: w * 0.003),
                  child: m.Text('α', key: const ValueKey('hp-alpha'), style: font.copyWith(color: const Color(0xFFDC2626), fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.white, blurRadius: 2)])),
                ),
              // Nome como no jogo (não traduz).
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: m.Text(mon.name, style: font))),
              if (gender != null)
                Padding(
                  padding: EdgeInsets.only(left: w * 0.004),
                  child: m.Text(gender.$1, key: const ValueKey('hp-gender'), style: font.copyWith(color: gender.$2, fontSize: w * 0.02, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.black, offset: Offset(1, 1))])),
                ),
              if (dmax) tag('DMAX', const Color(0xFFE11D48)),
              if (status != null && status!.isNotEmpty) tag(status!.toUpperCase(), const Color(0xFF6B7280)),
              const Spacer(),
              // O nível pisca amarelo e pula quando sobe (como no Black & White). Igual ao site (.lv-up).
              _OnRise(
                value: mon.level.toDouble(),
                ms: 900,
                builder: (t) {
                  final lv = m.Text.rich(TextSpan(children: [
                    TextSpan(text: 'Lv', style: label.copyWith(color: const Color(0xFFFCD34D))),
                    TextSpan(text: '${mon.level}', style: font.copyWith(fontSize: w * 0.021, fontWeight: FontWeight.w700)),
                  ]));
                  if (t >= 1) return lv;
                  final k = sin(t * pi * 2).abs();
                  return Transform.scale(
                    key: const ValueKey('lv-up'),
                    scale: 1 + 0.3 * k,
                    child: ColorFiltered(colorFilter: ColorFilter.mode(const Color(0xFFFDE047).withValues(alpha: 0.85 * k), BlendMode.srcATop), child: lv),
                  );
                },
              ),
            ]),
            SizedBox(height: w * 0.0035),
            Row(children: [
              ClipPath(
                clipper: _CutCorner(w * 0.005, left: true, full: true),
                child: Container(color: const Color(0xFF1C1E23), padding: EdgeInsets.fromLTRB(w * 0.005, w * 0.0015, w * 0.006, w * 0.0015), child: m.Text('HP', style: label)),
              ),
              Expanded(child: bar(pct, _fill(pct), const Color(0xFF2A2F38), w * 0.0085, steps: true)),
            ]),
            if (mine)
              Align(
                alignment: Alignment.centerRight,
                child: m.Text('$hp/ ${mon.maxHp}', key: const ValueKey('port-hp-num'), style: font.copyWith(fontSize: w * 0.023, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, letterSpacing: w * 0.0015)),
              ),
            if (mine) ...[
              SizedBox(height: w * 0.002),
              Row(children: [
                m.Text('EXP', style: label.copyWith(color: const Color(0xFF38BDF8))),
                SizedBox(width: w * 0.005),
                Expanded(
                  child: Stack(children: [
                    bar((exp ?? 0).clamp(0.0, 1.0), const [Color(0xFF7DD3FC), Color(0xFF0EA5E9)], const Color(0xFFE5E7EB), w * 0.006),
                    // O brilho correndo na barra quando ela enche. Igual ao site (.exp-shine).
                    Positioned.fill(
                      child: ClipRect(
                        child: _OnRise(
                          value: exp ?? 0,
                          ms: 900,
                          builder: (t) => t >= 1
                              ? const SizedBox.shrink()
                              : FractionallySizedBox(
                                  key: const ValueKey('exp-shine'),
                                  alignment: Alignment.centerLeft,
                                  widthFactor: 0.35,
                                  child: FractionalTranslation(
                                    translation: Offset(-1 + 3.9 * Curves.easeOut.transform(t), 0),
                                    child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [const Color(0x00FFFFFF), Colors.white.withValues(alpha: 0.95 * (1 - 0.8 * t)), const Color(0x00FFFFFF)]))),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

class _CutCorner extends CustomClipper<Path> {
  /// O canto cortado embaixo à direita (full: a ponta inteira inclinada); left: a ponta da esquerda inclinada.
  const _CutCorner(this.cut, {this.left = false, this.full = false});
  final double cut;
  final bool left, full;
  @override
  Path getClip(Size size) {
    // À esquerda: a ponta inteira inclinada (a sua caixa de vida e a plaquinha do HP).
    if (left) {
      return Path()
        ..moveTo(cut, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
    }
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, full ? 0 : size.height - cut)
      ..lineTo(size.width - cut, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_CutCorner old) => old.cut != cut || old.left != left || old.full != full;
}

/// O treinador entrando pela direita e saindo para a direita ([gone]), como no site (trainer-enter-1 / trainer-leave-1).
/// O treinador reagindo: bravo treme de lado, contente pula (em degraus, como pixel). Igual ao site.
class _Jiggle extends StatelessWidget {
  const _Jiggle({required this.mood, required this.child});
  final String mood;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (context, t, child) {
          final angry = mood == 'angry';
          final on = (t * (angry ? 6 : 4)).floor().isOdd && t < 1;
          return FractionalTranslation(translation: on ? (angry ? const Offset(0.04, 0) : const Offset(0, -0.06)) : Offset.zero, child: child);
        },
        child: child,
      );
}

class _TrainerSlide extends StatelessWidget {
  const _TrainerSlide({super.key, required this.gone, required this.child});
  final bool gone;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1.4, end: 0),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOut,
        builder: (context, v, child) => FractionalTranslation(translation: Offset(v, 0), child: Opacity(opacity: (1 - v / 1.4).clamp(0.0, 1.0), child: child)),
        child: AnimatedSlide(
          offset: gone ? const Offset(1.6, 0) : Offset.zero,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeIn,
          child: AnimatedOpacity(opacity: gone ? 0 : 1, duration: const Duration(milliseconds: 520), child: child),
        ),
      );
}

class _PortSprite extends StatelessWidget {
  const _PortSprite({required this.mon, required this.id, required this.back, required this.dmax, required this.tera, required this.fainted, required this.fallback, this.variant = '', this.weather = ''});
  final BattleMon mon;
  final String variant;

  /// O clima (o Pokémon reage: na chuva, mais frio e com gotas; na neve, o contorno branco e flocos; no sol, o brilho).
  final String weather;
  final int id;
  final bool back, dmax, fainted;
  final String tera;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final v = SpriteVariant.of(id, variant);
    final own = AnimatedSprites.instance.battleSource(id, shiny: mon.shiny, back: back, variant: v);
    // Sem imagem de costas: a de frente espelhada (a boca e a frente também, no BattleFx.stage).
    final mirrored = own == null && back;
    final src = own ?? (back ? AnimatedSprites.instance.source(id, shiny: mon.shiny, variant: v) : null);
    if (src == null) return fallback;
    // O Alfa: maior e com o brilho vermelho. Igual ao site.
    final glow = dmax ? const Color(0xFFE11D48) : tera.isNotEmpty ? getColorForType(tera) : mon.alpha ? const Color(0xFFDC2626) : mon.totem ? const Color(0xFFF59E0B) : mon.shadow ? const Color(0xFF6B21A8) : null;
    Widget img = Image.network(
      src.url,
      key: ValueKey('port-sprite-$id-$back-$variant'),
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => fallback,
    );
    img = weatherLook(img, weather);
    if (glow != null) {
      img = Stack(fit: StackFit.expand, children: [
        ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: ColorFiltered(colorFilter: ColorFilter.mode(glow, BlendMode.srcIn), child: img)),
        img,
      ]);
    }
    return AnimatedSlide(
      offset: fainted ? const Offset(0, 0.3) : Offset.zero,
      duration: const Duration(milliseconds: 500),
      child: AnimatedOpacity(
        opacity: fainted ? 0 : 1,
        duration: const Duration(milliseconds: 500),
        // No Dynamax, ele cresce aos poucos (como nos jogos).
        child: AnimatedScale(
            scale: dmax ? 1.3 : mon.alpha ? 1.25 : mon.totem ? 1.3 : 1,
            alignment: Alignment.bottomCenter,
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutBack,
            child: mirrored ? Transform.flip(flipX: true, child: img) : img),
      ),
    );
  }
}

/// O Pokémon reage ao clima (como a prévia aprovada): na chuva, mais frio e com gotas escorrendo; na neve/granizo, o
/// contorno branco e flocos presos; no sol forte, mais claro e com um brilho quente; na areia, amarelado. Igual ao site.
Widget weatherLook(Widget img, String weather) {
  // Um grupo isolado: as gotas e os flocos só aparecem em cima do corpo (srcATop).
  // (0,99: com 0,999 o Flutter arredonda para 255 e não cria a camada; sem ela, as gotas cairiam no cenário também.)
  Widget masked(Widget base, String kind) => Opacity(
        opacity: 0.99,
        child: Stack(fit: StackFit.expand, children: [base, IgnorePointer(child: _WeatherOnMon(kind: kind))]),
      );
  switch (weather) {
    case 'rain':
      return masked(
          ColorFiltered(
              key: const ValueKey('mon-rain'),
              colorFilter: const ColorFilter.matrix([0.82, 0, 0.04, 0, 0, 0, 0.86, 0.04, 0, 0, 0.02, 0.04, 0.96, 0, 4, 0, 0, 0, 1, 0]),
              child: img),
          'rain');
    case 'snow' || 'hail':
      Widget rim(Offset o) => Transform.translate(offset: o, child: ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: img));
      return masked(
          Stack(key: const ValueKey('mon-snow'), fit: StackFit.expand, children: [rim(const Offset(0, -1)), rim(const Offset(1, 0)), rim(const Offset(-1, 0)), img]),
          'snow');
    case 'sun':
      return Stack(key: const ValueKey('mon-sun'), fit: StackFit.expand, children: [
        ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xB3FFC850), BlendMode.srcIn), child: img)),
        ColorFiltered(colorFilter: const ColorFilter.matrix([1.1, 0, 0, 0, 6, 0, 1.08, 0, 0, 4, 0, 0, 1.02, 0, 0, 0, 0, 0, 1, 0]), child: img),
      ]);
    case 'sand':
      return ColorFiltered(
          key: const ValueKey('mon-sand'),
          colorFilter: const ColorFilter.matrix([0.9, 0.1, 0.03, 0, 0, 0.06, 0.92, 0.03, 0, 0, 0.05, 0.08, 0.8, 0, 0, 0, 0, 0, 1, 0]),
          child: img);
  }
  return img;
}

/// As gotas que escorrem (chuva) ou os flocos presos (neve), desenhados só em cima do corpo (srcATop).
class _WeatherOnMon extends StatefulWidget {
  const _WeatherOnMon({required this.kind});
  final String kind;

  @override
  State<_WeatherOnMon> createState() => _WeatherOnMonState();
}

class _WeatherOnMonState extends State<_WeatherOnMon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _WeatherOnMonPainter(widget.kind, widget.kind == 'rain' ? _c.value : 0), size: Size.infinite),
      );
}

class _WeatherOnMonPainter extends CustomPainter {
  _WeatherOnMonPainter(this.kind, this.t);
  final String kind;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == 'rain') {
      final p = Paint()
        ..color = const Color(0x8CC8E6FF)
        ..strokeWidth = size.width / 110
        ..blendMode = BlendMode.srcATop;
      final gap = size.width / 7;
      final shift = t * gap * 2;
      for (var x = -size.height * 0.2; x < size.width + gap; x += gap) {
        for (var y = -gap * 2 + shift; y < size.height; y += gap * 2) {
          canvas.drawLine(Offset(x + y * 0.18, y), Offset(x + (y + gap * 0.8) * 0.18, y + gap * 0.8), p);
        }
      }
    } else {
      final p = Paint()
        ..color = Colors.white
        ..blendMode = BlendMode.srcATop;
      for (final (x, y) in const [(0.35, 0.22), (0.55, 0.45), (0.7, 0.2), (0.45, 0.7), (0.8, 0.6), (0.25, 0.5)]) {
        canvas.drawCircle(Offset(size.width * x, size.height * y), size.width / 70, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherOnMonPainter old) => old.t != t || old.kind != kind;
}

class _Sprite extends StatefulWidget {
  final BattleMon mon;

  /// A forma na tela (Mega / Gigantamax).
  final int id;
  final bool back, fainted, dmax;

  /// Tipo Tera ('' se não terastalizou).
  final String tera;
  const _Sprite({super.key, required this.mon, required this.id, this.back = false, this.fainted = false, this.dmax = false, this.tera = '', this.variant = ''});

  /// A forma só de sprite (o Cherrim no sol).
  final String variant;

  @override
  State<_Sprite> createState() => _SpriteState();
}

class _SpriteState extends State<_Sprite> with TickerProviderStateMixin {
  late final _lunge = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final _hurt = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _dodge = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  /// Terastal: o reflexo de cristal passando pelo corpo e o brilho pulsando.
  late final _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void initState() {
    super.initState();
    if (widget.tera.isNotEmpty) _shine.repeat();
    _loadHeight();
  }

  /// A altura de quem está na tela (a forma: Mega, Gigantamax...).
  void _loadHeight() => loadBattleHeight(widget.id, () => mounted ? setState(() {}) : null);

  @override
  void didUpdateWidget(covariant _Sprite old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _loadHeight();
    if (widget.tera.isNotEmpty && !_shine.isAnimating) _shine.repeat();
    if (widget.tera.isEmpty && _shine.isAnimating) _shine.stop();
  }

  /// Quem ataca avança na direção do outro ([dash]: vai até ele, golpe corpo a corpo).
  void lunge({bool dash = false}) {
    _dash = dash;
    _lunge.forward(from: 0);
  }

  bool _dash = false;

  /// Levou o golpe: pisca e treme.
  void hurt() => _hurt.forward(from: 0);

  /// O golpe errou: pula para o lado (para trás, longe de quem ataca) em dois passos e volta.
  void dodge() => _dodge.forward(from: 0);

  @override
  void dispose() {
    _lunge.dispose();
    _hurt.dispose();
    _dodge.dispose();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dir = widget.back ? 1.0 : -1.0;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 500),
      offset: widget.fainted ? const Offset(0, 0.4) : Offset.zero,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 500),
        opacity: widget.fainted ? 0 : 1,
        child: AnimatedBuilder(
          animation: Listenable.merge([_lunge, _hurt, _dodge]),
          builder: (context, child) {
            final l = _lunge.value, h = _hurt.value, d = _dodge.value;
            final push = (l < 0.4 ? l / 0.4 : (1 - l) / 0.6) * (_dash ? 6.8 : 1);
            final shaking = h > 0 && h < 1;
            return FractionalTranslation(
              translation: Offset(
                dir * 0.14 * push + (shaking ? sin(h * pi * 6) * 0.05 : 0) - dir * dodgeShift(d) * 0.24,
                -dir * (_dash ? 0.11 : 0.10) * push,
              ),
              child: Opacity(opacity: shaking && (h * 5).floor().isEven ? 0.15 : 1, child: child),
            );
          },
          // Trocou de Pokémon (ou megaevoluiu): começa do zero. Do nosso banco,
          // de frente ou de costas, todos do mesmo tamanho (como na Pokédex).
          child: KeyedSubtree(
            key: ValueKey((widget.id, widget.mon.shiny)),
            // Dinamax: gigante e com um brilho vermelho em volta do contorno
            // dele (não da caixa), como o drop-shadow do site.
            child: AnimatedSlide(
              // O do adversário (lá no alto do campo) cresce menos e desce um pouco, para não passar do topo.
              offset: Offset(0, widget.dmax && !widget.back ? 0.06 : 0),
              duration: const Duration(milliseconds: 700),
              child: AnimatedScale(
              // O tamanho dele (pela altura) e, no Dinamax, gigante.
              // A Mega (ou outra forma) com o mesmo tamanho de pixel da forma de antes: uma mais larga não encolhe.
              scale: battleScale(battleHeights[widget.id]) *
                  (widget.dmax ? (widget.back ? 1.35 : 1.15) : widget.mon.alpha ? 1.25 : widget.mon.totem ? 1.3 : 1) *
                  (widget.dmax || widget.id == widget.mon.baseId ? 1 : AnimatedSprites.instance.pixelRatio(widget.mon.baseId, widget.id, shiny: widget.mon.shiny, back: widget.back)),
              alignment: Alignment.bottomCenter,
              // No Dynamax, ele cresce aos poucos (como nos jogos).
              duration: Duration(milliseconds: widget.dmax ? 1200 : 700),
              curve: widget.dmax ? Curves.easeOutBack : Curves.linear,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.dmax || widget.mon.alpha || widget.mon.totem || widget.mon.shadow)
                    ImageFiltered(
                      key: widget.dmax ? null : ValueKey(widget.mon.alpha ? 'alpha-glow' : widget.mon.totem ? 'totem-glow' : 'shadow-glow'),
                      imageFilter: ImageFilter.blur(sigmaX: widget.mon.shadow && !widget.mon.alpha && !widget.dmax ? 4 : 3, sigmaY: widget.mon.shadow && !widget.mon.alpha && !widget.dmax ? 4 : 3),
                      child: ColorFiltered(
                        // O Alfa: vermelho; o Sombrio (Orre): roxo. Igual ao site.
                        colorFilter: ColorFilter.mode(widget.dmax ? const Color(0xFFE11D48) : widget.mon.alpha ? const Color(0xFFDC2626) : widget.mon.totem ? const Color(0xFFF59E0B) : const Color(0xFF6B21A8), BlendMode.srcIn),
                        child: PokemonSprite(widget.id, shiny: widget.mon.shiny, back: widget.back, fill: 0.95, alignBottom: true, battle: true, variant: widget.variant),
                      ),
                    ),
                  if (widget.tera.isNotEmpty) ..._teraBack(),
                  PokemonSprite(widget.id,
                      variant: widget.variant,
                      shiny: widget.mon.shiny,
                      back: widget.back,
                      fill: 0.95,
                      alignBottom: true,
                      battle: true,
                      // Terastal: a coroa de cristal na cabeça, acompanhando a animação.
                      crown: widget.tera.isEmpty ? null : CustomPaint(painter: _TeraCrownPainter(getColorForType(widget.tera))),
                      // e o corpo cristalizado (facetas e reflexo).
                      crystal: widget.tera.isEmpty ? null : getColorForType(widget.tera)),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tipo Tera de quem terastalizou ('' se não).
String _teraOf(BattleMon mon) => mon.terastal ? (mon.teraType.isEmpty ? 'normal' : mon.teraType) : '';

extension on _SpriteState {
  PokemonSprite _plain() => PokemonSprite(widget.id, shiny: widget.mon.shiny, back: widget.back, fill: 0.95, alignBottom: true, battle: true, variant: widget.variant);

  /// Atrás do Pokémon: brilho na cor do tipo em volta do contorno, pulsando.
  List<Widget> _teraBack() {
    final color = getColorForType(widget.tera);
    return [
      AnimatedBuilder(
        animation: _shine,
        builder: (context, child) => Opacity(opacity: 0.55 + 0.45 * sin(_shine.value * pi), child: child),
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
          child: ColorFiltered(colorFilter: ColorFilter.mode(color, BlendMode.srcIn), child: _plain()),
        ),
      ),
    ];
  }
}

/// O Pokémon entrando ('release': sai da Poké Ball num clarão), voltando
/// ('recall': encolhe numa luz vermelha) ou guardado ('hidden'). Igual ao site.
class _PokeOut extends StatelessWidget {
  final String state;
  final Widget child;
  const _PokeOut({required this.state, required this.child});

  @override
  Widget build(BuildContext context) {
    if (state == 'hidden') return Opacity(opacity: 0, child: child);
    // O selvagem aparecendo: a silhueta escura e depois a cor (como no Black & White). Igual ao site.
    if (state == 'reveal') {
      return TweenAnimationBuilder<double>(
        key: const ValueKey('reveal'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1200),
        builder: (context, t, child) => ColorFiltered(colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: t < 0.5 ? 1 : (1 - (t - 0.5) / 0.5).clamp(0, 1)), BlendMode.srcATop), child: child),
        child: child,
      );
    }
    if (state != 'release' && state != 'recall') return child;
    final release = state == 'release';
    return TweenAnimationBuilder<double>(
      key: ValueKey(state),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: release ? 420 : 380),
      builder: (context, t, child) {
        final scale = release ? (t < 0.6 ? t / 0.6 * 1.08 : 1.08 - (t - 0.6) / 0.4 * 0.08) : 1 - t;
        final tint = release ? Colors.white.withValues(alpha: (1 - t).clamp(0, 1)) : const Color(0xFFE53935).withValues(alpha: (t * 1.6).clamp(0, 0.8));
        return Transform.scale(
          scale: scale,
          alignment: const Alignment(0, 0.7),
          child: ColorFiltered(colorFilter: ColorFilter.mode(tint, BlendMode.srcATop), child: child),
        );
      },
      child: child,
    );
  }
}

/// A Poké Ball: lançada em arco até a plataforma ('throw') ou abrindo nela ('open'); na Battle Factory,
/// a sua no selvagem ('catch'), parada ('still'), balançando ('shake') e fechada ('caught'). Igual ao site.
class _Ball extends StatelessWidget {
  final int side;
  final String phase;

  /// A Poké Ball (o sprite do item: poke-ball, great-ball...).
  final String kind;
  const _Ball({required this.side, required this.phase, this.kind = 'poke-ball'});

  /// O sprite da bola, em pixel art; com glow, brilha (abrindo).
  Widget _sprite([double glow = 0]) => Image.asset('assets/database/sprites/items/$kind.png',
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      color: glow > 0 ? Colors.white.withValues(alpha: (glow * 0.8).clamp(0, 1)) : null,
      colorBlendMode: glow > 0 ? BlendMode.srcATop : null,
      errorBuilder: (_, __, ___) => const CustomPaint(painter: _BallPainter()));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = box.maxWidth * 0.3;
      final ground = Offset(box.maxWidth / 2 - size / 2, box.maxHeight * 0.92 - size);
      return TweenAnimationBuilder<double>(
        key: ValueKey(phase),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: phase == 'throw' || phase == 'catch' || phase == 'shake' || phase == 'critshake' ? 520 : phase == 'shake3' ? 680 : phase == 'open' ? 260 : phase == 'crit' || phase == 'caught' ? 700 : 1),
        curve: phase == 'throw' || phase == 'catch' ? const Cubic(.3, .7, .5, 1) : phase == 'shake' || phase == 'critshake' || phase == 'shake3' ? Curves.easeInOut : Curves.easeOut,
        builder: (context, t, _) {
          // Captura crítica: a bola com brilho dourado (parada ou balançando).
          if (phase == 'crit' || phase == 'critshake') {
            final pulse = phase == 'crit' ? sin(t * pi) : 0.0;
            return Stack(children: [
              Positioned(
                left: ground.dx,
                top: ground.dy,
                width: size,
                height: size,
                child: DecoratedBox(
                  key: const ValueKey('ball-crit'),
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: const Color(0xFFFDE047).withValues(alpha: 0.7), blurRadius: 10 + 14 * pulse, spreadRadius: 2 + 4 * pulse),
                  ]),
                  child: Transform.rotate(
                    alignment: Alignment.bottomCenter,
                    angle: phase == 'critshake' ? sin(t * 2 * pi) * 0.38 : 0,
                    child: _sprite(pulse * 0.6),
                  ),
                ),
              ),
            ]);
          }
          // Battle Factory: a bola parada no chão, balançando ou fechada (capturou).
          if (phase == 'still' || phase == 'shake' || phase == 'shake3' || phase == 'caught') {
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: ground.dx,
                top: ground.dy,
                width: size,
                height: size,
                child: Opacity(
                  opacity: phase == 'caught' ? 0.8 : 1,
                  child: Transform.rotate(
                    alignment: Alignment.bottomCenter,
                    angle: phase == 'shake'
                        ? sin(t * 2 * pi) * 0.38
                        : phase == 'shake3'
                            ? sin(t * 2.5 * pi) * 0.52 * (1 - t * 0.6)
                            : 0,
                    child: _sprite(),
                  ),
                ),
              ),
              // Capturou: três estrelinhas saem da bola quando ela trava (como nos jogos). Igual ao site.
              if (phase == 'caught' && t < 1)
                for (final d in const [-1, 0, 1])
                  Positioned(
                    key: ValueKey(('catch-star', d)),
                    left: ground.dx + size * 0.35 + d * size * 1.4 * t,
                    top: ground.dy + size * 0.2 - size * 1.6 * t,
                    width: size * 0.3,
                    height: size * 0.3,
                    child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: Transform.rotate(angle: d * t * pi / 2, child: const CustomPaint(painter: _StarPainter()))),
                  ),
            ]);
          }
          if (phase == 'open') {
            return Stack(children: [
              Positioned(
                left: ground.dx,
                top: ground.dy - size * 0.1 * t,
                width: size,
                height: size,
                child: Opacity(
                  opacity: t < 0.6 ? 1 : (1 - (t - 0.6) / 0.4).clamp(0, 1),
                  child: Transform.scale(scale: 1 + 0.6 * t, child: _sprite(t)),
                ),
              ),
            ]);
          }
          // Do treinador até a plataforma, num arco (a sua vem da esquerda, a dele de trás).
          // 'catch': a sua bola no selvagem (sai lá de baixo, da sua mão).
          final start = phase == 'catch'
              ? Offset(ground.dx - box.maxWidth * 2.2, ground.dy + box.maxHeight * 1.6)
              : side == 0
                  ? Offset(ground.dx - box.maxWidth * 0.9, ground.dy - box.maxHeight * 0.2)
                  : Offset(ground.dx + box.maxWidth * 0.5, ground.dy - box.maxHeight * 0.6);
          final pos = Offset.lerp(start, ground, t)! - Offset(0, sin(t * pi) * box.maxHeight * (side == 0 || phase == 'catch' ? 0.9 : 0.6));
          return Stack(children: [
            Positioned(
              left: pos.dx,
              top: pos.dy,
              width: size,
              height: size,
              child: Transform.rotate(angle: (side == 0 || phase == 'catch' ? -1 : 1) * t * 4 * pi, child: _sprite()),
            ),
          ]);
        },
      );
    });
  }
}

/// A bola desenhada (só se o sprite não carregar).
class _BallPainter extends CustomPainter {
  const _BallPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final edge = Paint()
      ..color = const Color(0xFF1F2937)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.16;
    final rect = Rect.fromCircle(center: c, radius: r * 0.9);
    canvas
      ..drawCircle(c, r * 0.9, Paint()..color = Colors.white)
      ..drawArc(rect, pi, pi, true, Paint()..color = const Color(0xFFE3350D))
      ..drawCircle(c, r * 0.9, edge)
      ..drawLine(Offset(c.dx - r * 0.9, c.dy), Offset(c.dx + r * 0.9, c.dy), edge)
      ..drawCircle(c, r * 0.28, Paint()..color = Colors.white)
      ..drawCircle(c, r * 0.28, edge..strokeWidth = r * 0.12);
  }

  @override
  bool shouldRepaint(_BallPainter old) => false;
}

/// A coroa de cristal do Terastal na cor do Tera Type (igual ao site, TeraCrown).
class _TeraCrownPainter extends CustomPainter {
  final Color color;
  const _TeraCrownPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Desenhada numa grade de 24 × 16, como o SVG do site.
    canvas.scale(size.width / 24, size.height / 16);
    Path poly(List<double> p) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      return path..close();
    }

    final parts = [
      poly([1, 15, 4, 5, 8, 12]),
      poly([16, 12, 20, 5, 23, 15]),
      poly([6, 15, 12, 0, 18, 15]),
      poly([1, 15, 23, 15, 21, 11, 3, 11]),
    ];
    final glow = Paint()
      ..color = Colors.white.withAlpha(0xE6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1);
    final fill = Paint()..color = color;
    final edge = Paint()
      ..color = Colors.black.withAlpha(0x8C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeJoin = StrokeJoin.round;
    for (final p in parts) {
      canvas.drawPath(p, glow);
    }
    for (final p in parts) {
      canvas
        ..drawPath(p, fill)
        ..drawPath(p, edge);
    }
    final light = Paint()..color = Colors.white.withAlpha(0x8C);
    canvas
      ..drawPath(poly([12, 1.5, 12, 14, 8.5, 14]), light)
      ..drawPath(poly([4, 6, 4.4, 12, 2.6, 13]), Paint()..color = Colors.white.withAlpha(0x80))
      ..drawPath(poly([20, 6, 19.6, 12, 17.6, 11.6]), Paint()..color = Colors.white.withAlpha(0x59))
      ..drawRect(const Rect.fromLTWH(3, 12, 18, 1), Paint()..color = Colors.white.withAlpha(0x66));
  }

  @override
  bool shouldRepaint(_TeraCrownPainter old) => old.color != color;
}

/// O que o chefe diz ao mandar o último Pokémon (igual ao site).
const _lastLines = [
  'Ainda não acabou! Este é o meu último Pokémon!',
  'Você é bom... mas agora eu vou com tudo!',
  'Meu parceiro mais forte vai decidir esta batalha!',
];

/// O botão redondo da mecânica, no meio dos golpes (aceso quando ligado).
class _GimmickButton extends StatelessWidget {
  const _GimmickButton({super.key, required this.kind, required this.label, required this.on, required this.onTap});
  final String kind, label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = switch (kind) {
      'mega' => const [Color(0xFFD946EF), Color(0xFFFBBF24), Color(0xFF0EA5E9)],
      'dmax' => const [Color(0xFFEF4444), Color(0xFFBE185D)],
      'tera' => const [Color(0xFF67E8F9), Color(0xFFA78BFA)],
      _ => const [Color(0xFFFBBF24), Color(0xFFF59E0B)],
    };
    final short = const {'mega': 'MEGA', 'dmax': 'MAX', 'tera': 'TERA', 'z': 'Z'}[kind] ?? kind.toUpperCase();
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: on ? SweepGradient(colors: [...colors, colors.first]) : null,
            color: on ? null : const Color(0xFF334155),
            border: Border.all(color: on ? Colors.white : colors.first, width: 3),
            boxShadow: [if (on) BoxShadow(color: colors.first.withValues(alpha: 0.8), blurRadius: 14, spreadRadius: 2), const BoxShadow(color: Colors.black45, blurRadius: 4)],
          ),
          child: m.Text(on ? '$short ✓' : short,
              textAlign: TextAlign.center, style: TextStyle(color: on ? Colors.white : colors.first, fontWeight: FontWeight.w900, fontSize: short.length > 3 ? 12 : 16, shadows: const [Shadow(blurRadius: 2)])),
        ),
      ),
    );
  }
}

/// O impacto do golpe: um clarão redondo na cor do tipo, com um anel abrindo e sumindo.
class _Impact extends StatelessWidget {
  const _Impact({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOut,
          builder: (context, t, _) => Opacity(
            opacity: (t < 0.6 ? 1.0 : (1 - t) / 0.4).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 0.2 + 1.1 * t,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Colors.white, color, color.withValues(alpha: 0)], stops: const [0, 0.35, 0.7]),
                  border: Border.all(color: color, width: 4 - 3 * t),
                ),
              ),
            ),
          ),
        ),
      );
}

/// O brilho do shiny: estrelinhas abrindo em volta do Pokémon e sumindo.
class _Sparkles extends StatelessWidget {
  const _Sparkles({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          builder: (context, t, _) => LayoutBuilder(builder: (context, box) {
            final c = Offset(box.maxWidth / 2, box.maxHeight * 0.6);
            final r = box.maxWidth * (0.15 + 0.35 * t);
            return Stack(children: [
              for (var k = 0; k < 8; k++)
                Positioned(
                  left: c.dx + cos(k / 8 * 2 * pi + t * 2) * r - 9,
                  top: c.dy + sin(k / 8 * 2 * pi + t * 2) * r * 0.8 - 9,
                  child: Opacity(
                    opacity: (t < 0.7 ? 1.0 : (1 - t) / 0.3).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.6 + 0.6 * sin(t * pi * 3 + k).abs(),
                      child: const m.Text('✦', style: TextStyle(fontSize: 18, color: Color(0xFFFDE68A), shadows: [Shadow(color: Colors.white, blurRadius: 6)])),
                    ),
                  ),
                ),
            ]);
          }),
        ),
      );
}

/// A aura da transformação em volta do Pokémon: Mega (arco-íris girando e se
/// fechando), Dynamax (vermelha, crescendo) e Tera (cristais na cor do tipo).
class _Morph extends StatelessWidget {
  const _Morph({super.key, required this.kind, this.type = ''});
  final String kind, type;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1350),
          builder: (context, t, _) => Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _MorphPainter(kind, t, kind == 'tera' ? getColorForType(type.isEmpty ? 'normal' : type) : null)),
            // Mega: o casulo de luz em pixel; Tera: os cristais se fechando e o brilho de cristal. Igual ao site.
            if (kind == 'mega' || kind == 'tera') CustomPaint(painter: MorphPixelsPainter(kind, t, getColorForType(type.isEmpty ? 'normal' : type))),
            // Na Mega, o símbolo (a Key Stone) aparece no meio do arco-íris, como nos jogos. Igual ao site.
            if (kind == 'mega')
              Align(
                alignment: const Alignment(0, -0.1),
                child: FractionallySizedBox(
                  widthFactor: 0.26,
                  child: Opacity(
                    opacity: t < 0.35 ? t / 0.35 : t < 0.75 ? 1 : ((1 - t) / 0.25).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: t < 0.35 ? 1.25 * t / 0.35 : t < 0.75 ? 1.25 - 0.25 * (t - 0.35) / 0.4 : 1 + 0.5 * (t - 0.75) / 0.25,
                      child: Image.asset('assets/database/sprites/items/key-stone.png', filterQuality: FilterQuality.none, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// As partículas da Poké Ball que abriu: o símbolo e a cor de cada bola (corações na Love Ball, faíscas na Ultra Ball,
/// sombra na Dusk Ball, bolhas na Dive/Net/Lure Ball, folhas na Nest/Friend Ball, estrelas na Moon/Dream Ball...).
/// Igual ao site (BALL_BITS).
const ballBits = <String, (String, Color)>{
  'poke-ball': ('✦', Color(0xFFFECACA)), 'great-ball': ('✦', Color(0xFF93C5FD)), 'ultra-ball': ('✦', Color(0xFFFACC15)), 'master-ball': ('✦', Color(0xFFC084FC)), 'premier-ball': ('✦', Color(0xFFFFFFFF)),
  'love-ball': ('♥', Color(0xFFF472B6)), 'dusk-ball': ('●', Color(0xFF6D28D9)), 'dive-ball': ('○', Color(0xFF38BDF8)), 'net-ball': ('○', Color(0xFF2DD4BF)), 'lure-ball': ('○', Color(0xFF22D3EE)),
  'nest-ball': ('❦', Color(0xFF84CC16)), 'friend-ball': ('❦', Color(0xFF22C55E)), 'safari-ball': ('❦', Color(0xFF65A30D)), 'moon-ball': ('★', Color(0xFF93C5FD)), 'dream-ball': ('★', Color(0xFFF9A8D4)),
  'heal-ball': ('✚', Color(0xFFF9A8D4)), 'quick-ball': ('➤', Color(0xFF38BDF8)), 'fast-ball': ('➤', Color(0xFFFBBF24)), 'timer-ball': ('◷', Color(0xFFF87171)), 'repeat-ball': ('↻', Color(0xFFFB923C)),
  'luxury-ball': ('◆', Color(0xFFFCD34D)), 'level-ball': ('▲', Color(0xFFFACC15)), 'heavy-ball': ('■', Color(0xFF94A3B8)), 'beast-ball': ('✦', Color(0xFF38BDF8)), 'cherish-ball': ('✿', Color(0xFFF87171)),
};

class _BallBurst extends StatelessWidget {
  const _BallBurst({super.key, required this.ball});
  final String ball;

  @override
  Widget build(BuildContext context) {
    final (bit, color) = ballBits[ball] ?? ballBits['poke-ball']!;
    return IgnorePointer(
      key: ValueKey('ball-burst-$ball'),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (context, t, _) => LayoutBuilder(builder: (context, box) {
          final c = Offset(box.maxWidth / 2, box.maxHeight * 0.6);
          final r = box.maxWidth * 0.45 * t;
          return Stack(children: [
            for (var k = 0; k < 10; k++)
              Positioned(
                left: c.dx + sin(k / 10 * 2 * pi) * r - 9,
                top: c.dy - cos(k / 10 * 2 * pi) * r - 9,
                child: Opacity(
                  opacity: (t < 0.7 ? 1.0 : (1 - t) / 0.3).clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.5 + 0.65 * t,
                    child: m.Text(bit, style: TextStyle(fontSize: 16, color: color, shadows: [Shadow(color: color, blurRadius: 6)])),
                  ),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}

class _MorphPainter extends CustomPainter {
  _MorphPainter(this.kind, this.t, this.tint);
  final String kind;
  final double t;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.55);
    final r = size.shortestSide * 0.5;
    // Fecha até a metade (o Pokémon muda) e abre de novo.
    final close = t < 0.5 ? 1 - t * 2 : (t - 0.5) * 2;
    final fade = t < 0.85 ? 1.0 : (1 - t) / 0.15;
    final colors = switch (kind) {
      'mega' => const [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFF34D399), Color(0xFF60A5FA), Color(0xFFA78BFA), Color(0xFFF472B6)],
      'dmax' => const [Color(0xFFEF4444), Color(0xFFF472B6), Color(0xFFB91C1C), Color(0xFFEF4444)],
      _ => [tint ?? Colors.white, Colors.white, tint ?? Colors.white],
    };
    // No Dynamax, a energia vermelha subindo do chão. Igual ao site.
    if (kind == 'dmax') {
      final rise = t < 0.6 ? t / 0.6 * 1.2 : 1.2 + (t - 0.6) / 0.4 * 0.2;
      final h = size.height * 1.15 * rise;
      final rect = Rect.fromLTWH(size.width * 0.18, size.height - h, size.width * 0.64, h);
      canvas.drawRect(
          rect,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
            ..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [const Color(0xFFEF4444).withValues(alpha: 0.8 * (t < 0.6 ? 1 : (1 - t) / 0.4)), const Color(0x00F472B6)]).createShader(rect));
    }
    // O brilho no meio.
    canvas.drawCircle(
        c,
        r * (0.55 + 0.45 * (1 - close)),
        Paint()
          ..shader = RadialGradient(colors: [colors[1].withValues(alpha: 0.75 * fade), colors[0].withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    // Os anéis girando.
    for (var k = 0; k < 3; k++) {
      final rr = r * (0.35 + 0.75 * close) * (1 - k * 0.18);
      canvas.drawCircle(
          c,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0 + k
            ..shader = SweepGradient(colors: colors, transform: GradientRotation(t * 12 + k)).createShader(Rect.fromCircle(center: c, radius: rr))
            ..color = Colors.white.withValues(alpha: fade));
    }
    // As faíscas (Mega e Dynamax) ou os cristais (Tera) indo para o centro e voltando.
    final paint = Paint()..color = colors[kind == 'tera' ? 0 : 1].withValues(alpha: fade);
    for (var k = 0; k < 10; k++) {
      final a = k / 10 * 2 * pi + t * 3;
      final p = c + Offset(cos(a), sin(a)) * (r * (0.25 + 0.9 * close));
      if (kind == 'tera') {
        final path = Path()
          ..moveTo(p.dx, p.dy - 7)
          ..lineTo(p.dx + 4, p.dy)
          ..lineTo(p.dx, p.dy + 7)
          ..lineTo(p.dx - 4, p.dy)
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(p, 3, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MorphPainter old) => old.t != t;
}

/// Clarão branco (crítico, relâmpago, meteoro).
class _Flash extends StatelessWidget {
  const _Flash({super.key});

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 0),
            duration: const Duration(milliseconds: 260),
            builder: (context, t, _) => ColoredBox(color: Colors.white.withValues(alpha: t)),
          ),
        ),
      );
}

/// As peças da animação do golpe por cima do campo (move_anim.dart).
class _MoveFx extends StatefulWidget {
  final FxPlan plan;
  final Color color;
  final double w, h;
  const _MoveFx({super.key, required this.plan, required this.color, required this.w, required this.h});

  @override
  State<_MoveFx> createState() => _MoveFxState();
}

class _MoveFxState extends State<_MoveFx> with SingleTickerProviderStateMixin {
  late final int _total = widget.plan.parts.fold(1, (m, p) => max(m, p.delay + p.dur));
  late final _clock = AnimationController(vsync: this, duration: Duration(milliseconds: _total))..forward();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// Progresso de uma peça (null = ainda não começou).
  double? _t(FxPart p) {
    final elapsed = _clock.value * _total;
    if (elapsed < p.delay) return null;
    return Curves.easeOut.transform(((elapsed - p.delay) / p.dur).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w, h = widget.h;
    double lerp(double a, double b, double t) => a + (b - a) * t;
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (final p in widget.plan.parts.where((p) => p.shape == 'wave'))
                if (_t(p) case final t?)
                  Positioned(
                    left: lerp(p.dir > 0 ? -0.6 : 1.05, p.dir > 0 ? 1.05 : -0.6, t) * w,
                    bottom: -0.05 * h,
                    width: 0.55 * w,
                    height: 0.75 * h,
                    child: Opacity(
                      opacity: lerp(0.9, 0.6, t),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.vertical(top: Radius.elliptical(0.275 * w, 0.375 * h)),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [widget.color.withAlpha(0xdd), widget.color.withAlpha(0x55)],
                          ),
                        ),
                      ),
                    ),
                  ),
              CustomPaint(
                size: Size(w, h),
                painter: _FxPainter([
                  for (final p in widget.plan.parts)
                    if (p.shape == 'line' || p.shape == 'ring')
                      if (_t(p) case final t?) (p, t),
                ], widget.color),
              ),
              // Órbita (Swords Dance): gira em volta de quem usa, aparecendo e sumindo devagar.
              for (final p in widget.plan.parts.where((p) => p.shape == 'orbit'))
                if (_clock.value * _total >= p.delay)
                  () {
                    final t = ((_clock.value * _total - p.delay) / p.dur).clamp(0.0, 1.0);
                    final ang = lerp(p.a0, p.a1, t) * pi / 180;
                    final size = p.size * 0.5 / 100 * w;
                    final opacity = t < 0.1 ? t / 0.1 : t > 0.85 ? (1 - t) / 0.15 : 1.0;
                    return Positioned(
                      left: (p.x0 + cos(ang) * p.r) / 100 * w - size,
                      top: (p.y0 + sin(ang) * p.r * 0.8) / 100 * h - size,
                      width: size * 2,
                      height: size * 2,
                      child: Opacity(
                        opacity: opacity.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.85 + sin(ang) * 0.15,
                          child: Center(child: m.Text(p.char, style: TextStyle(fontSize: size, height: 1))),
                        ),
                      ),
                    );
                  }(),
              for (final p in widget.plan.parts.where((p) => p.shape == 'emoji'))
                if (_t(p) case final t?)
                  () {
                    final size = p.size * 0.5 / 100 * w;
                    return Positioned(
                      left: lerp(p.x0, p.x1, t) / 100 * w - size,
                      top: lerp(p.y0, p.y1, t) / 100 * h - size,
                      width: size * 2,
                      height: size * 2,
                      child: Opacity(
                        opacity: lerp(p.o0, p.o1, t).clamp(0.0, 1.0),
                        child: Transform.rotate(
                          angle: p.rot * t * pi / 180,
                          child: Transform.scale(
                            scale: lerp(p.s0, p.s1, t),
                            child: Center(child: m.Text(p.char, style: TextStyle(fontSize: size, height: 1))),
                          ),
                        ),
                      ),
                    );
                  }(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Linhas (raio, corte, relâmpago) e anéis das animações.
class _FxPainter extends CustomPainter {
  final List<(FxPart, double)> parts;
  final Color color;
  _FxPainter(this.parts, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    for (final (p, t) in parts) {
      if (p.shape == 'ring') {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.008
          ..color = color.withValues(alpha: 1 - t);
        canvas.drawCircle(Offset(p.x0 / 100 * size.width, p.y0 / 100 * size.height), size.width * 0.07 * (0.2 + 2 * t), paint);
        continue;
      }
      // Linha: se desenha até 55% do tempo e depois some.
      final grow = (t / 0.55).clamp(0.0, 1.0);
      final alpha = t < 0.55 ? 1.0 : 1 - (t - 0.55) / 0.45;
      final a = Offset(p.x0 / 100 * size.width, p.y0 / 100 * size.height);
      final b = Offset.lerp(a, Offset(p.x1 / 100 * size.width, p.y1 / 100 * size.height), grow)!;
      for (final (c, width) in [(color, p.width * 1.6), (Colors.white, p.width * 0.6)]) {
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = c.withValues(alpha: alpha)
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => true;
}

/// A sombra do texto no estilo Black & White.
const _bwShadow = [Shadow(color: Colors.black, offset: Offset(1, 1))];




class _MultiBattleView extends StatefulWidget {
  final TurnBattle battle;
  final OnlineBattleControl? online;
  final VoidCallback onExit, onAgain;
  final void Function(String? foeTrainer)? onFinish;

  /// Eficácia de um tipo contra os tipos de quem defende (para as fraquezas e os golpes, como na batalha normal).
  final double Function(String, List<String>) typeEff;

  /// O dano de um golpe (para o dano estimado nos golpes, como na batalha normal).
  final BattleHit hit;
  /// O botão 📜 do registro na faixa (null: sem o botão).
  final VoidCallback? onLog;
  /// O adversário: o nome e o treinador ("pair:<semente>": dois treinadores comuns juntos).
  final String foeName;
  final String? foeTrainer;
  const _MultiBattleView({required this.battle, required this.hit, required this.typeEff, this.online, required this.onExit, required this.onAgain, this.onFinish, this.onLog, this.foeName = '', this.foeTrainer});
  @override
  State<_MultiBattleView> createState() => _MultiBattleViewState();
}
class _MultiBattleViewState extends State<_MultiBattleView> {
  final Map<int, Map<String, dynamic>> _choices = {};
  // Como na batalha normal: o menu (LUTAR / POKÉMON), os golpes e, no golpe com alvo, em quem usar.
  String _menu = 'main';
  Map<String, dynamic>? _aim;
  bool _gimmickOn = false;
  String? _error;
  bool _finished = false;
  TurnBattle get _b => widget.battle;
  // A tela VS no começo (como no site). Em dupla, dois treinadores juntos (o sprite com os dois: gêmeas, casal,
  // irmãos...); em tripla não há sprite com três: como uma horda, aparecem os Pokémon. Online, cada um é um jogador.
  late bool _vsOn = _b.turn <= 1;
  late final Trainer? _pairCoach = widget.online != null || _count != 2
      ? null
      : Trainers.list.where((t) => t.id == widget.foeTrainer && Trainers.isPair(t)).firstOrNull ??
          Trainers.pair(widget.foeTrainer?.startsWith('pair:') == true ? int.tryParse(widget.foeTrainer!.substring(5)) ?? 0 : _b.seed ?? 0);
  @override
  void initState() {
    super.initState();
    if (_vsOn) {
      late final Timer timer;
      timer = Timer(Duration(milliseconds: _vsTime(_pairCoach, 1600)), () {
        _timers.remove(timer);
        if (mounted) setState(() => _vsOn = false);
      });
      _timers.add(timer);
    }
  }
  String get _uid => widget.online?.uid ?? 'me';
  int get _side => _b.controllers!.indexWhere((team) => team.contains(_uid));
  int get _count => _b.controllers![0].length;
  Map get _own => _b.simulatorState!['sides'][_side] as Map;
  List<Map> get _slots => (_own['slots'] as List).cast<Map>();
  bool get _forced => _slots.any((slot) => slot['forceSwitch'] == true);
  bool get _locked => widget.online?.locked == true || _b.winner != null || _playing;
  String _choicePhase(TurnBattle battle) {
    final state = battle.simulatorState!;
    return jsonEncode([state['turn'], for (final side in state['sides'] as List) [side['wait'], for (final slot in side['slots'] as List) [slot['slot'], slot['index'], slot['forceSwitch'], slot['pass']]]]);
  }
  @override
  void didUpdateWidget(covariant _MultiBattleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_choicePhase(oldWidget.battle) != _choicePhase(_b) || oldWidget.online?.round != widget.online?.round) {
      _choices.clear(); _aim = null; _gimmickOn = false; _error = null; _menu = 'main'; _item = null; _bagPick = null;
    }
  }
  Map<String, dynamic>? _automatic(Map slot) => _own['wait'] == true
      ? {'kind': 'wait', 'index': 0}
      : slot['pass'] == true || _forced && slot['forceSwitch'] != true ? {'kind': 'pass', 'index': 0}
      // Desmaiou e não sobrou ninguém para entrar (o outro já chamou o último do banco): a posição fica vazia. Igual ao site.
      : slot['forceSwitch'] == true && !_choices.containsKey(slot['slot']) && _switchOptions(slot).isEmpty ? {'kind': 'pass', 'index': 0}
      : slot['locked'] != null && !_forced ? {'kind': 'move', 'index': 0, 'gimmick': 'none'} : null;
  // Golpe em sequência (Outrage, recarga...) em todos os seus: joga sozinho.
  String? _autoSent;
  void _autoLocked() {
    final phase = _choicePhase(_b);
    if (_locked || _autoSent == phase || _own['wait'] == true || _forced) return;
    final owned = _owned;
    if (owned.isEmpty || owned.any((slot) => _automatic(slot) == null) || !owned.any((slot) => slot['locked'] != null)) return;
    _autoSent = phase;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _choicePhase(_b) == phase) _send();
    });
  }
  Map<String, dynamic>? _picked(Map slot) => _automatic(slot) ?? _choices[slot['slot'] as int];
  List<Map> get _owned => _slots.where((slot) => _b.controllers![_side][slot['slot'] as int] == _uid).toList();
  List<Map> get _pending => _owned.where((slot) => _automatic(slot) == null).toList();
  // Fecha a escolha deste Pokémon; depois do último, o turno acontece (na ordem da velocidade, como nos jogos).
  void _commit(Map slot, Map<String, dynamic> choice) {
    _choices[slot['slot'] as int] = choice;
    _aim = null;
    _gimmickOn = false;
    _menu = 'main';
    _partyPick = null;
    _summary = null;
    _bagPick = null;
    _item = null;
    if (_pending.every((p) => _choices.containsKey(p['slot']))) {
      _send();
    } else {
      setState(() {});
    }
  }
  void _chooseMove(Map slot, int index) {
    final position = slot['slot'] as int, mon = _b.teams[_side][slot['index'] as int];
    final canZ = (slot['request'] as Map?)?['canZMove'];
    // Z-Move só nos golpes que têm Z (o motor diz quais).
    final gimmick = _gimmickOn && (mon.gimmick != 'z' || canZ is List && index < canZ.length && canZ[index] != null) ? mon.gimmick : '';
    final result = _b.targets(_side, position, index, gimmick);
    final targets = (result['targets'] as List).cast<Map>();
    if (result['automatic'] != true && targets.length > 1) {
      setState(() => _aim = {'kind': 'move', 'index': index, 'gimmick': gimmick});
      return;
    }
    _commit(slot, {'kind': 'move', 'index': index, 'gimmick': gimmick, 'target': targets.firstOrNull?['loc'] ?? 0});
  }
  // Voltar: do alvo para os golpes, dos golpes para o menu, do menu para o Pokémon anterior.
  void _back() => setState(() {
        if (_aim != null) {
          _aim = null;
          return;
        }
        if (_menu != 'main') {
          // Do time escolhendo em quem usar o item: volta para a Bolsa.
          _menu = _menu == 'party' && _item != null ? 'bag' : 'main';
          _item = null;
          _bagPick = null;
          _gimmickOn = false;
          _partyPick = null;
          _summary = null;
          return;
        }
        final last = _pending.reversed.where((slot) => _choices.containsKey(slot['slot'])).firstOrNull;
        if (last != null) _choices.remove(last['slot']);
        _gimmickOn = false;
      });
  void _send() {
    final owned = _slots.where((slot) => _b.controllers![_side][slot['slot'] as int] == _uid);
    final submitted = [for (final slot in owned) {'seat': _side * _count + (slot['slot'] as int), ..._picked(slot)!}];
    final switches = [for (final c in submitted) if (c['kind'] == 'switch') c['index']];
    if (switches.toSet().length != switches.length) { setState(() { _error = 'Escolha Pokémon diferentes para as substituições.'; _choices.clear(); }); return; }
    final action = <String, dynamic>{'kind': 'team', 'choices': submitted};
    if (widget.online != null) { setState(() {}); widget.online!.onAction(action); return; }
    // Como estava antes do turno: a tela mostra cada ação na ordem (a vida descendo em quem levou o golpe).
    final before = _snapshot();
    try {
      final events = PartyBattle.play(_b, [action], order: true);
      for (var attempt = 0; attempt < 12 && _b.winner == null; attempt++) {
        final state = _b.simulatorState!['sides'][_side] as Map;
        final slots = (state['slots'] as List).cast<Map>();
        final forced = slots.any((s) => s['forceSwitch'] == true);
        final needsChoice = slots.any((s) => _b.controllers![_side][s['slot'] as int] == _uid && state['wait'] != true && s['pass'] != true && (!forced || s['forceSwitch'] == true));
        if (needsChoice) break;
        final waiting = {'kind': 'team', 'choices': [for (final s in slots) if (_b.controllers![_side][s['slot'] as int] == _uid) {'seat': _side * _count + (s['slot'] as int), 'kind': state['wait'] == true ? 'wait' : 'pass', 'index': 0}]};
        events.addAll(PartyBattle.play(_b, [waiting]));
      }
      _choices.clear();
      _error = null;
      _play(events, before);
    } catch (e) { setState(() { _error = e is StateError ? e.message : 'Não foi possível executar estas ações. Escolha novamente.'; _choices.clear(); }); }
  }
  String _trainer(String controller) => controller == _uid ? tr('Você') : '${widget.online?.names[controller] ?? 'NPC'}';

  // ---- O turno na tela, uma ação de cada vez (como na batalha normal) ----

  /// Durante o turno: a vida, o status e quem está em cada posição como a tela mostra agora (null: o estado do motor).
  ({Map<(int, int), int> hp, Map<(int, int), String> status, List<List<int>> slots})? _shown;
  bool _playing = false;
  String _text = '';
  /// O tamanho de dentro da caixa de texto (para dividir as falas que não cabem).
  Size _dialogSize = Size.zero;
  TextScaler _dialogScale = TextScaler.noScaling;
  List<BattleEvent>? _played;
  Completer<void>? _skip;
  final _timers = <Timer>{};
  final _keys = <(int, int), GlobalKey<_SpriteState>>{};
  GlobalKey<_SpriteState> _key(int side, int index) => _keys.putIfAbsent((side, index), GlobalKey<_SpriteState>.new);

  ({Map<(int, int), int> hp, Map<(int, int), String> status, List<List<int>> slots}) _snapshot() => (
        hp: {for (final side in [0, 1]) for (final (i, mon) in _b.teams[side].indexed) (side, i): mon.hp},
        status: {for (final side in [0, 1]) for (final (i, mon) in _b.teams[side].indexed) (side, i): mon.status},
        slots: [for (final side in [0, 1]) [for (final slot in (_b.simulatorState!['sides'][side]['slots'] as List).cast<Map>()) slot['index'] as int]],
      );
  int _hpOf(int side, int index) => _shown?.hp[(side, index)] ?? _b.teams[side][index].hp;
  String _statusOf(int side, int index) => _shown?.status[(side, index)] ?? _b.teams[side][index].status;

  /// Espera (tocar na caixa de texto passa).
  Future<void> _wait(int ms) {
    final done = Completer<void>();
    _skip = done;
    late final Timer timer;
    timer = Timer(Duration(milliseconds: BattleSpeed.ms(ms)), () {
      _timers.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    _timers.add(timer);
    return done.future;
  }

  String _format(BattleEvent e) {
    final (line, args) = TurnBattle.lineOf(e);
    var text = tr(line);
    for (var i = 0; i < args.length; i++) {
      text = text.replaceFirst('{$i}', statNames.containsValue(args[i]) ? tr(args[i]) : args[i]);
    }
    return text;
  }

  /// Quem é no time o Pokémon da posição [pos] (pelo que a tela mostra).
  /// O símbolo do status subindo em cima de um Pokémon (lado, posição no time, status, chave).
  (int, int, String, int)? _burst;
  int _burstKey = 0;

  int _at(BattleEvent e) {
    if (e.at >= 0) return e.at;
    if (e.side < 0 || e.side > 1) return -1;
    final slots = _shown?.slots[e.side];
    return slots != null && e.pos >= 0 && e.pos < slots.length ? slots[e.pos] : -1;
  }

  /// O turno: primeiro a ordem (pela velocidade e prioridade), depois cada golpe, a vida descendo, os desmaios e as trocas.
  Future<void> _play(List<BattleEvent> events, [({Map<(int, int), int> hp, Map<(int, int), String> status, List<List<int>> slots})? before]) async {
    _played = events;
    setState(() {
      _playing = true;
      _shown = before;
      _menu = 'main';
    });
    String? lastEffect;
    for (final e in events) {
      if (!mounted) return;
      if (e.t == 'text' && (e.key == 'super' || e.key == 'weak')) lastEffect = e.key;
      final sound = BattleSounds.of(e, lastEffect);
      if (sound != null) BattleSounds.play(sound);
      if (e.t == 'hp') lastEffect = null;
      final at = _at(e);
      switch (e.t) {
        case 'text':
          // O status na vez dele (como na batalha normal): o símbolo subindo em cima dele e o som. Igual ao site.
          final burst = _statusTextScene[e.key];
          // O lado do evento é o mesmo do campo (como no 'hp': _key(e.side, ...)).
          final who = e.side >= 0 ? e.side : e.args.isNotEmpty && e.args.first is (int, String) ? (e.args.first as (int, String)).$1 : -1;
          // Quem é: a posição do evento ou, sem ela, o do nome do texto entre os que estão em campo.
          final named = e.args.isNotEmpty && e.args.first is (int, String) ? (e.args.first as (int, String)).$2 : null;
          final target = at >= 0 || who < 0 || who > 1
              ? at
              : [for (final i in _shown?.slots[who] ?? const <int>[]) if (i >= 0 && _b.teams[who][i].name == named) i].firstOrNull ?? -1;
          if (burst != null && target >= 0 && (who == 0 || who == 1) && AppSettings.instance.battleAnims) {
            BattleSounds.play('status_$burst');
            setState(() => _burst = (who, target, burst, ++_burstKey));
          }
          // Não cabe na caixa: em partes, uma depois da outra (como nos jogos; a caixa não aumenta).
          for (final page in dialogPages(_format(e), _dialogSize, _dialogScale)) {
            if (!mounted) return;
            setState(() => _text = page);
            await _wait(((e.key == 'turnOrder' ? 1600 : 1000) * AppSettings.instance.textFactor).round());
          }
        case 'attack':
          if (at >= 0 && e.category != 'status') _key(e.side, at).currentState?.lunge();
          await _wait(450);
        case 'hp' || 'heal':
          final index = at >= 0 ? at : e.index;
          if (_shown != null && index >= 0) {
            if (e.value < _hpOf(e.side, index)) _key(e.side, index).currentState?.hurt();
            setState(() => _shown!.hp[(e.side, index)] = e.value);
          }
          await _wait(600);
        case 'faint':
          if (_shown != null && at >= 0) setState(() => _shown!.hp[(e.side, at)] = 0);
          await _wait(500);
        case 'status':
          if (_shown != null && at >= 0) setState(() => _shown!.status[(e.side, at)] = e.type);
        case 'switch':
          if (_shown != null && e.pos >= 0 && e.pos < _shown!.slots[e.side].length) setState(() => _shown!.slots[e.side][e.pos] = e.value);
          await _wait(500);
        case 'miss':
          await _wait(300);
        default:
          await _wait(300);
      }
    }
    if (!mounted) return;
    setState(() {
      _playing = false;
      _shown = null;
      _text = '';
    });
    // Acabou (Factory em dupla): avisa uma vez só, depois de mostrar o turno.
    if (_b.winner != null && !_finished && widget.online == null) {
      _finished = true;
      widget.onFinish?.call(null);
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  /// O campo da dupla/trio, como na batalha normal (e no Black & White): o cenário do lugar, os adversários lá atrás
  /// à direita em plataformas, os seus de costas na frente à esquerda (maiores), as caixas de vida no estilo BW
  /// (as dos adversários no alto à esquerda, as suas embaixo à direita) e a caixa de texto dentro da tela, embaixo.
  Widget _field(String text, [Widget? panel, ({Widget? info, Widget? grid, Widget? footer})? controls]) {
    final scene = battleScene(_b.scene, _b.seed);
    final dark = Theme.of(context).brightness == Brightness.dark;
    List<int> live(int side) => [
          for (final index in _shown?.slots[side] ?? [for (final slot in (_b.simulatorState!['sides'][side]['slots'] as List).cast<Map>()) slot['index'] as int])
            if (index >= 0) index,
        ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      // Como a batalha normal (o port de Black & White: 16:9, tudo numa tela só), em dupla e em tripla.
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: Hud.edge, width: 4), color: const Color(0xFF9FDCFF)),
          child: LayoutBuilder(builder: (context, constraints) {
            final w = constraints.maxWidth, h = constraints.maxHeight;
            Widget mon(int side, int index) {
              final mon = _b.teams[side][index];
              final id = mon.dmax > 0 ? mon.gmax ?? mon.id : mon.id;
              return Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                    PlatformBase(scene: scene, side: side == _side ? 'mine' : 'foe', id: id),
                    _Sprite(key: _key(side, index), mon: mon, id: id, dmax: mon.dmax > 0, tera: _teraOf(mon), back: side == _side, fainted: _hpOf(side, index) <= 0),
                    if (_burst case (final bs, final bi, final kind, final k) when bs == side && bi == index)
                      Positioned.fill(child: _StatusBurst(key: ValueKey('burst-$k'), emoji: _statusEmoji[kind]!)),
                  ]),
                ),
              );
            }

            final foes = live(1 - _side), mine = live(_side);
            final foeW = w * (_count == 3 ? 0.44 : 0.36), myW = w * (_count == 3 ? 0.50 : 0.44);
            Widget info(int side) {
              final mineSide = side == _side;
              // Como no port: as do adversário em cima à esquerda, as suas embaixo à direita (empilhadas; somem no golpe).
              return Positioned(
                left: mineSide ? null : w * 0.0125,
                right: mineSide ? w * 0.0125 : null,
                top: mineSide ? null : h * 0.019,
                bottom: mineSide ? h * 0.24 : null,
                width: w * 0.26,
                child: Column(key: ValueKey('battle-info-$side'), mainAxisSize: MainAxisSize.min, children: [
                  for (final (pos, index) in live(side).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Builder(builder: (_) {
                        final mon = _b.teams[side][index];
                        return Semantics(
                            label: '${_trainer(_b.controllers![side][min(pos, _count - 1)])} · ${mon.name}',
                            child: _PortHp(mon: mon, hp: _hpOf(side, index), mine: mineSide, status: _statusOf(side, index), dmax: mon.dmax > 0, w: w * 0.8));
                      }),
                    ),
                ]),
              );
            }

            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: SceneBleed(child: BattleBackdrop(scene: scene, weather: _b.weather))),
              // Os adversários: lá atrás, à direita, pisando no chão do cenário.
              Positioned(
                right: w * 0.345,
                bottom: h * 0.42,
                width: foeW,
                height: foeW / max(2, _count),
                child: Row(key: ValueKey('battle-sprites-${1 - _side}'), crossAxisAlignment: CrossAxisAlignment.end, children: [for (final index in foes) mon(1 - _side, index)]),
              ),
              // Os seus: de costas, na frente, maiores (a caixa do texto corta embaixo, como nos jogos).
              Positioned(
                left: 0,
                bottom: h * 0.18,
                width: myW,
                height: myW / max(2, _count),
                child: Row(key: ValueKey('battle-sprites-$_side'), crossAxisAlignment: CrossAxisAlignment.end, children: [for (final index in mine) mon(_side, index)]),
              ),
              info(1 - _side),
              info(_side),
              // A mensagem dentro da tela, embaixo (tocar passa o texto).
              Positioned(
                left: w * 0.0125,
                right: w * 0.373,
                bottom: h * 0.085,
                height: h * 0.145,
                child: _DialogBox(
                  key: const ValueKey('battle-text'),
                  dark: dark,
                  port: true,
                  text: text,
                  onSize: (size) {
                            _dialogSize = size;
                            _dialogScale = MediaQuery.textScalerOf(context);
                          },
                  onTap: () {
                    if (_skip != null && !_skip!.isCompleted) _skip!.complete();
                  },
                ),
              ),
              // O menu, os golpes e os alvos acima das suas caixas (como no port); a barra de dicas embaixo.
              if (controls?.grid != null && !_vsOn)
                Positioned(
                    key: const ValueKey('battle-bottom-grid'),
                    right: w * 0.0125,
                    // Com o time ou a Bolsa abertos por cima do campo, as opções ficam embaixo, ao lado do texto.
                    // Ao lado da caixa de texto, embaixo das suas caixas de vida.
                    bottom: h * 0.085,
                    width: w * 0.36,
                    height: h * 0.145,
                    child: _PortScope(child: controls!.grid!)),
              Positioned(
                key: const ValueKey('battle-bottom-footer'),
                left: 0,
                right: 0,
                bottom: 0,
                height: h * 0.067,
                child: MediaQuery.withNoTextScaling(
                  child: Container(
                    decoration: const BoxDecoration(color: Color(0xFF15181F), border: Border(top: BorderSide(color: Color(0xFF22D3EE), width: 2))),
                    padding: EdgeInsets.symmetric(horizontal: w * 0.01),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(border: Border.all(color: const Color(0xFF9CA3AF), width: 1.5), borderRadius: BorderRadius.circular(4)),
                        child: m.Text('✋', style: TextStyle(fontSize: w * 0.016)),
                      ),
                      SizedBox(width: w * 0.01),
                      if (controls?.info != null)
                        Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: controls!.info!)))
                      else
                        Expanded(child: _FieldBar(conditions: _b.fieldConditions(), onLog: widget.onLog, bare: true)),
                      if (controls?.footer != null) SizedBox(height: h * 0.055, width: w * 0.12, child: _PortScope(child: controls!.footer!)),
                    ]),
                  ),
                ),
              ),
              // A troca abre por cima do campo, em cima da caixa de texto (a pergunta aparece nela), como na batalha normal.
              if (panel != null) Positioned(key: const ValueKey('battle-panel'), left: 0, right: 0, top: 0, bottom: _summary != null || panel is PortParty ? 0 : h * 0.235, child: _Appear(child: panel)),
              if (_vsOn)
                Positioned.fill(
                  child: _VsSplash(
                    vs: {
                      'kind': widget.online != null ? 'online' : 'trainer',
                      'name': widget.foeName.isNotEmpty ? widget.foeName : _pairCoach?.name ?? (_count == 3 && widget.online == null ? tr('Horda') : tr('Adversários')),
                    },
                    me: Trainers.mine,
                    myName: _myName(),
                    coach: _pairCoach,
                    foeMons: _count == 3 && widget.online == null ? [for (final i in foes) _b.teams[1 - _side][i]] : null,
                    width: w,
                    onSkip: () => setState(() => _vsOn = false),
                  ),
                ),
            ]);
          }),
        ),
      ),
    );
  }

  /// A pergunta na caixa de texto enquanto escolhe (como na batalha normal: "O que Pikachu vai fazer?").
  String _prompt() {
    final pending = _pending;
    final current = pending.where((slot) => !_choices.containsKey(slot['slot'])).firstOrNull;
    if (current == null) return widget.online?.locked == true ? tr('Aguardando os outros jogadores…') : '';
    final mon = _b.teams[_side][current['index'] as int];
    final step = pending.length > 1 ? ' (${pending.indexOf(current) + 1}/${pending.length})' : '';
    if (_aim != null) {
      final moves = ((current['request'] as Map?)?['moves'] as List?)?.cast<Map>() ?? [];
      final index = _aim!['index'] as int;
      return '${tr('Em quem')} ${mon.name} ${tr('vai usar')} ${index < moves.length ? moves[index]['move'] : ''}?$step';
    }
    if (current['forceSwitch'] == true) return '${tr('Quem entra no lugar de')} ${mon.name}?$step';
    if (_menu == 'bag') {
      final picked = _pockets().expand((p) => p.items).where((it) => it.id == _bagPick).firstOrNull;
      return picked != null ? '${picked.name}: ${picked.help}' : '${tr('Escolha um item.')}$step';
    }
    if (_menu == 'party') return '${tr(_item != null ? 'Usar em qual Pokémon?' : 'Escolha um Pokémon.')}$step';
    return '${tr('O que')} ${mon.name} ${tr('vai fazer?')}$step';
  }

  /// Quem pode entrar no lugar (quem outro já escolheu para entrar não aparece de novo).
  List<int> _switchOptions(Map slot) {
    final taken = {for (final c in _choices.values) if (c['kind'] == 'switch') c['index']};
    return [for (final i in (slot['switchOptions'] as List?) ?? const []) if (!taken.contains(i)) i as int];
  }

  /// A tela do time do Black & White por cima do campo (a mesma da batalha normal).
  Widget? _partyPanel() {
    if (_playing || _b.winner != null) return null;
    final slot = _pending.where((slot) => !_choices.containsKey(slot['slot'])).firstOrNull;
    if (slot == null || _aim != null) return null;
    final forced = slot['forceSwitch'] == true;
    // A Bolsa abre no mesmo lugar (a descrição do item vai para a caixa de texto).
    if (!forced && _menu == 'bag') {
      return BwBag(testKey: 'bag', fill: true, external: true, onSelect: (id) => setState(() => _bagPick = id), pockets: _pockets());
    }
    if (!forced && _menu != 'party') return null;
    final position = slot['slot'] as int, options = _switchOptions(slot);
    final item = forced ? null : _item;
    // Os dados (como na batalha normal).
    if (_summary != null) {
      return SingleChildScrollView(child: BwSummary(summaryOf(_b, _side, _summary!), onBack: () => setState(() => _summary = null)));
    }
    // Os 6 cabem exatamente na tela (como no jogo); a pergunta vai para a caixa de texto e as opções para os botões de baixo.
    return PortParty(
      testKey: 'battle-switch-$position',
      selected: _partyPick,
      onSelect: (i) => setState(() => _partyPick = i),
      active: slot['index'] as int,
      team: [
        for (final (k, mon) in _b.teams[_side].indexed)
          PartySlot(
            id: mon.id,
            shiny: mon.shiny,
            name: mon.name,
            level: mon.level,
            hp: mon.maxHp > 0 ? mon.hp / mon.maxHp : 0,
            status: mon.status,
            sub: mon.hp <= 0 ? tr('Desmaiado') : '${mon.hp}/${mon.maxHp}${_heldTag(_b, _side, k)}',
          ),
      ],
      disabled: (i) => _locked || (item != null ? !_canItem(item, i) : !options.contains(i)),
      onPick: (i) => _commit(slot, item != null ? {'kind': 'item', 'item': item, 'index': i} : {'kind': 'switch', 'index': i}),
      // Quem está em campo (2 na dupla, 3 na tripla) à esquerda; arrastar um de fora para cima do desta vez troca.
      leads: [for (final s in _slots) if ((s['index'] as int) >= 0) s['index'] as int],
      onMove: item == null && !_locked
          ? (from, to) {
              if (to == slot['index']) {
                if (options.contains(from)) _commit(slot, {'kind': 'switch', 'index': from});
              }
            }
          : null,
      // Na tela inteira (como a 1v1): a pergunta e as opções embaixo do time.
      footer: _partyFooter(_prompt(), [
        if (_partyPick != null) ...[
          item != null
              ? _MenuButton(key: ValueKey('battle-switch-$position-pick'), tr('USAR'), _locked || !_canItem(item, _partyPick!) ? null : () => _commit(slot, {'kind': 'item', 'item': item, 'index': _partyPick!}))
              : _MenuButton(key: ValueKey('battle-switch-$position-pick'), tr('TROCAR'), _locked || !options.contains(_partyPick) ? null : () => _commit(slot, {'kind': 'switch', 'index': _partyPick!})),
          _MenuButton(key: ValueKey('battle-switch-$position-info'), tr('DADOS'), () => setState(() => _summary = _partyPick)),
          _MenuButton(key: ValueKey('battle-switch-$position-close'), tr('CANCELAR'), () => setState(() => _partyPick = null)),
        ] else if (!_locked && (!forced || _pending.any((s) => _choices.containsKey(s['slot']))))
          _MenuButton(key: const ValueKey('battle-back'), 'Voltar', _back),
      ]),
    );
  }

  /// O tocado na tela do time e os dados abertos.
  int? _partyPick, _summary;

  /// A Bolsa (como na batalha normal): o item tocado e o escolhido para usar (aí o time pergunta em quem).
  String? _bagPick, _item;

  /// Quantos ainda tem do item (tirando o que outro Pokémon seu já vai usar neste turno).
  int _left(String slug) => (_b.bags[_side][slug] ?? 0) - _choices.values.where((c) => c['kind'] == 'item' && c['item'] == slug).length;

  bool _canItem(String slug, int index) =>
      _left(slug) > 0 &&
      _b.canUseItem(_side, slug, index) &&
      // Reviver o mesmo duas vezes no turno: não.
      !(slug == 'revive' && _choices.values.any((c) => c['kind'] == 'item' && c['item'] == 'revive' && c['index'] == index));

  /// Os remédios da Bolsa (na dupla não tem captura).
  List<BagPocket> _pockets() => [
        BagPocket(id: 'medicine', label: 'Remédios', img: 'potion', items: [
          for (final it in battleItems)
            if (!it.ball && it.x.isEmpty && _left(it.slug) > 0)
              BagEntry(
                id: it.slug,
                name: it.name,
                count: _left(it.slug),
                icon: it.slug,
                help: _itemHelp(it, _b.healPct),
                disabled: ![for (var i = 0; i < _b.teams[_side].length; i++) i].any((i) => _canItem(it.slug, i)),
                use: tr('USAR'),
                onUse: () => setState(() {
                  _item = it.slug;
                  _menu = 'party';
                  _bagPick = null;
                  _partyPick = null;
                  _summary = null;
                }),
              ),
        ]),
      ];

  /// Fugir (como na batalha normal): conta como derrota.
  Future<void> _run() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('Fugir da batalha? Conta como derrota.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Fugir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (widget.online != null) {
      widget.online!.onClose();
    } else {
      _play(_b.forfeit());
    }
  }

  /// Embaixo da tela, como na batalha normal e nos mesmos lugares: em cima a informação (fraquezas, quem já
  /// escolheu), no meio a grade (menu, golpes, alvos) e embaixo o Voltar.
  ({Widget? info, Widget? grid, Widget? footer}) _panel() {
    final pending = _pending;
    final current = pending.where((slot) => !_choices.containsKey(slot['slot'])).firstOrNull;
    final chosen = pending.where((slot) => _choices.containsKey(slot['slot'])).toList();
    if (current == null) return (info: null, grid: null, footer: null);
    final slot = current, position = slot['slot'] as int, mon = _b.teams[_side][slot['index'] as int];
    final req = slot['request'] as Map?;
    final moves = (req?['moves'] as List?)?.cast<Map>() ?? [];
    final foes = [
      for (final s in (_b.simulatorState!['sides'][1 - _side]['slots'] as List).cast<Map>())
        if ((s['index'] as int) >= 0 && _b.teams[1 - _side][s['index'] as int].hp > 0) _b.teams[1 - _side][s['index'] as int],
    ];
    List<String> typesOf(BattleMon foe) => foe.terastal && foe.teraType.isNotEmpty ? [foe.teraType] : foe.types;
    final forced = slot['forceSwitch'] == true;
    final menu = forced ? 'party' : _menu;
    Widget? info, grid;
    if (_aim != null) {
      // Em quem: os adversários (e o aliado), com como o golpe pega em cada um.
      final index = _aim!['index'] as int;
      final targets = (_b.targets(_side, position, index, '${_aim!['gimmick']}')['targets'] as List).cast<Map>();
      List<Map> row(bool ally) => targets.where((t) => (t['ally'] == true) == ally).toList()..sort((a, b) => (a['slot'] as int).compareTo(b['slot'] as int));
      // Os alvos com o mesmo botão dos golpes: os adversários em vermelho, o aliado em azul.
      grid = moveGrid(context, [
        for (final ally in [false, true])
          for (final target in row(ally))
            _MoveButton(
              inkKey: ValueKey('battle-target-${target['loc']}'),
              label: '${target['name']}',
              color: ally ? const Color(0xFF0369A1) : const Color(0xFFB91C1C),
              onTap: _locked ? null : () => _commit(slot, {..._aim!, 'target': target['loc']}),
              details: [
                m.Text('${tr(ally ? 'Aliado' : 'Adversário')} · ${(target['slot'] as int) + 1}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                // O dano estimado neste alvo (em % da vida dele), como na batalha normal.
                if (index < mon.moves.length)
                  if (TurnBattle.damageRange(widget.hit, mon, _b.teams[target['side'] as int][target['index'] as int], mon.moves[index], _b.weather) case final r?)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: m.Text(r.low == r.high ? '${r.low}%' : '${r.low}–${r.high}%',
                          key: ValueKey('damage-range-target-${target['loc']}'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
              ],
              effect: index < mon.moves.length && mon.moves[index].power > 0 && mon.moves[index].category != 'status'
                  ? _EffectTag(widget.typeEff(mon.moves[index].type, typesOf(_b.teams[target['side'] as int][target['index'] as int])))
                  : null,
            ),
      ]);
    } else if (menu == 'main') {
      grid = _menuGrid([
        _MenuButton(key: const ValueKey('battle-fight'), 'LUTAR', _locked ? null : () => setState(() => _menu = 'fight')),
        _MenuButton(key: const ValueKey('battle-bag'), 'BOLSA', _locked || widget.online != null ? null : () => setState(() { _menu = 'bag'; _bagPick = null; _item = null; })),
        _MenuButton(key: const ValueKey('battle-party'), 'POKÉMON', _locked ? null : () => setState(() { _menu = 'party'; _item = null; })),
        _MenuButton(key: const ValueKey('battle-run'), 'FUGIR', _locked ? null : _run),
      ]);
    } else if (menu == 'fight') {
      final mechanic = mon.gimmick;
      final available = switch (mechanic) {
        'mega' => req?['canMegaEvo'] == true,
        'tera' => req?['canTerastallize'] != null && req?['canTerastallize'] != false,
        'dmax' => req?['canDynamax'] == true,
        'z' => req?['canZMove'] is List && (req!['canZMove'] as List).any((z) => z != null),
        _ => false,
      };
      final reserved = _choices.values.any((c) => c['gimmick'] == mechanic);
      // As fraquezas de cada adversário em campo e, em cada golpe, como pega em cada um (como na batalha normal).
      info = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        for (final foe in foes) _Weak(foe, TurnBattle.weaknesses(typesOf(foe), allTypes, widget.typeEff), dark: true),
      ]);
      grid = Stack(alignment: Alignment.center, children: [
        Container(
          key: ValueKey('battle-moves-$position'),
          child: moveGrid(context, [
            for (final (i, move) in moves.indexed)
              _MoveButton(
                inkKey: ValueKey('battle-move-$position-$i'),
                wide: true,
                label: '${move['move']}',
                color: getColorForType(i < mon.moves.length ? mon.moves[i].type : 'normal'),
                faded: move['pp'] == 0,
                onTap: _locked || move['disabled'] == true || move['pp'] == 0 ? null : () => _chooseMove(slot, i),
                onLongPress: i < mon.moves.length
                    ? () => showMoveInfo(context, mon.moves[i],
                        foe: foes.length == 1 ? foes.first.name : null,
                        damage: foes.length == 1 ? TurnBattle.damageRange(widget.hit, mon, foes.first, mon.moves[i], _b.weather) : null,
                        crit: TurnBattle.critChance(mon, mon.moves[i]),
                        eff: foes.length == 1 ? TurnBattle.moveEffect(widget.hit, mon, foes.first, mon.moves[i]) : null)
                    : null,
                details: [
                  m.Text('${move['pp'] ?? '—'}/${i < mon.moves.length ? mon.moves[i].maxPp : move['pp'] ?? '—'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  // A chance de crítico (dano 1,5×), como na batalha normal.
                  if (i < mon.moves.length)
                    if (TurnBattle.critChance(mon, mon.moves[i]) case final c?)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: m.Text('💥${c == c.roundToDouble() ? c.toInt() : c}%', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      ),
                ],
                // Como pega em cada adversário: "Pidgey ×2", "Oddish ×½"...
                effect: i < mon.moves.length && mon.moves[i].power > 0 && mon.moves[i].category != 'status' && foes.isNotEmpty
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final foe in foes)
                          Padding(
                            padding: const EdgeInsets.only(left: 3),
                            child: () {
                              final eff = widget.typeEff(mon.moves[i].type, typesOf(foe));
                              final label = TurnBattle.effectLabel(eff) ?? 'Efetivo';
                              // E o dano estimado em cada um (em % da vida dele), como na batalha normal.
                              final r = TurnBattle.damageRange(widget.hit, mon, foe, mon.moves[i], _b.weather);
                              final damage = r == null || eff == 0 ? '' : ' ${r.low == r.high ? '${r.low}' : '${r.low}–${r.high}'}%';
                              return _Tag('${foe.name.length > 8 ? foe.name.substring(0, 8) : foe.name} ${eff == 0 ? '✕' : '×${_times(eff)}'}$damage', _effectColors[label]!,
                                  key: ValueKey('damage-range-$position-$i-${foes.indexOf(foe)}'));
                            }(),
                          ),
                      ])
                    : null,
              ),
          ]),
        ),
        // A mecânica (Mega, Z, Dynamax, Tera): o botão redondo no meio dos golpes, como na batalha normal.
        if (available && !reserved)
          _GimmickButton(
              key: ValueKey('battle-gimmick-$position'),
              kind: mechanic,
              label: mechanic == 'dmax' && mon.gmax != null ? 'Gigantamax' : const {'mega': 'Mega', 'tera': 'Terastal', 'dmax': 'Dynamax', 'z': 'Z-Move'}[mechanic] ?? mechanic,
              on: _gimmickOn,
              onTap: () => setState(() => _gimmickOn = !_gimmickOn)),
      ]);
    } else if (menu == 'bag') {
      // Tocou num item: USAR e CANCELAR nos botões fixos (como na batalha normal).
      final picked = _pockets().expand((p) => p.items).where((it) => it.id == _bagPick).firstOrNull;
      grid = picked == null
          ? null
          : _menuGrid([
              _MenuButton(key: const ValueKey('bag-use'), picked.use ?? tr('USAR'), picked.disabled || _locked ? null : picked.onUse),
              _MenuButton(key: const ValueKey('bag-cancel'), tr('CANCELAR'), () => setState(() => _bagPick = null)),
            ]);
    } else {
      // A troca abre por cima do campo (a tela do time, na tela inteira): as opções ficam dentro dela.
      if (foes.isNotEmpty) info = _Weak(foes.first, TurnBattle.weaknesses(typesOf(foes.first), allTypes, widget.typeEff), dark: true);
      grid = null;
    }
    final canBack = !_locked && (_aim != null || menu == 'fight' || menu == 'bag' || menu == 'party' && !forced || chosen.isNotEmpty && (menu == 'main' || forced));
    // Na tela do time (na tela inteira) o Voltar fica nela.
    final inParty = (menu == 'party' || forced) && _summary == null;
    return (info: info, grid: grid, footer: canBack && !inParty ? _MenuButton(key: const ValueKey('battle-back'), 'Voltar', _back) : null);
  }

  @override
  Widget build(BuildContext context) {
    // Online: as ações do turno chegam prontas; a tela mostra uma de cada vez também.
    final online = widget.online?.events;
    if (online != null && online.isNotEmpty && !identical(online, _played) && !_playing) {
      _played = online;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _play(online);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _autoLocked(); });
    final status = widget.online?.message ?? (_b.winner != null ? _b.winner == -1 ? 'Empate!' : _b.winner == _side ? 'Você venceu!' : 'A equipe adversária venceu!' : '${tr('Turno')} ${_b.turn}');
    // Online travado (aguardando o amigo, partida encerrada...): a mensagem da partida na caixa de texto, sem menu.
    final choosing = !_playing && _b.winner == null && _pending.isNotEmpty && widget.online?.locked != true;
    // Todo texto na caixa de texto (o erro também).
    final text = _playing ? _text : _error ?? (choosing ? _prompt() : status);
    final panel = choosing ? _panel() : (info: null, grid: null, footer: null);
    return DsLayout(
      single: true,
      top: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Tocar em qualquer lugar do campo passa o texto (como tocar na caixa).
        GestureDetector(
          key: const ValueKey('battle-field-tap'),
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_skip != null && !_skip!.isCompleted) _skip!.complete();
          },
          child: _field(text.isEmpty ? status : text, _partyPanel(), panel),
        ),
      ]),
      // Embaixo do campo: a mesma tela de baixo da batalha normal (do mesmo tamanho, cada coisa no seu lugar).
      bottom: Builder(builder: (context) {
        final more = !_playing && _b.winner == null && _pending.isEmpty && widget.online?.locked != true;
        final end = widget.online == null && _b.winner != null && !_playing && widget.onFinish == null;
        return _BottomScreen(
          inField: true,
          // As outras escolhas: embaixo dos botões fixos (no fim, como na batalha normal; a Factory abre a tela do andar sozinha).
          extra: more || end
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (more) FilledButton(onPressed: _locked ? null : _send, child: const Text('Continuar')),
                  if (end) ...[
                    PillButton(label: tr('Batalhar de novo'), expand: true, gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF9333EA)]), onPressed: widget.onAgain),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: widget.onExit, child: const Text('Sair')),
                  ],
                ])
              : null,
        );
      }),
    );
  }
}

/// Quanto o texto do turno muda o estágio (statUp2 = +2...).
/// O símbolo de cada status (na dupla e na tripla, subindo em cima dele). Igual ao site.
const _statusEmoji = {'brn': '🔥', 'psn': '💜', 'par': '⚡', 'slp': '💤', 'frz': '❄️', 'cnf': '💫'};

/// O status em cima do Pokémon (dupla e tripla): o símbolo sobe em leque e some.
class _StatusBurst extends StatelessWidget {
  const _StatusBurst({super.key, required this.emoji});
  final String emoji;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1000),
          builder: (context, v, _) => LayoutBuilder(
            builder: (context, box) => Stack(clipBehavior: Clip.none, children: [
              for (var k = 0; k < 5; k++)
                Positioned(
                  left: box.maxWidth * (0.15 + k * 0.17),
                  top: box.maxHeight * (0.55 - v * (0.45 + (k % 2) * 0.15)),
                  child: Opacity(opacity: (v < 0.7 ? 1.0 : (1 - v) / 0.3).clamp(0.0, 1.0), child: Text(emoji, style: TextStyle(fontSize: box.maxWidth * 0.16))),
                ),
            ]),
          ),
        ),
      );
}

/// O texto da batalha que mostra a cena de status (as mesmas do site: STATUS_TEXT_SCENE).
const _statusTextScene = {'hurtBurn': 'brn', 'hurtPoison': 'psn', 'fullPara': 'par', 'asleep': 'slp', 'isFrozen': 'frz', 'isConfused': 'cnf'};

const _boostText = {'statUp': 1, 'statUp2': 2, 'statUp3': 3, 'statDown': -1, 'statDown2': -2, 'statDown3': -3};


/// Armadilhas, telas e efeitos do campo (como no Showdown), entre o campo e o texto.
class _FieldBar extends StatelessWidget {
  final List<List<String>> conditions;

  /// O botão 📜 do registro, na ponta direita da faixa (null: sem o botão).
  final VoidCallback? onLog;
  const _FieldBar({required this.conditions, this.onLog, this.bare = false});

  /// Dentro da barra de dicas do campo (como no port): sem fundo nem borda.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final [mine, theirs, all] = conditions;
    Widget chip(String text, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
          child: m.Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
        );
    const label = TextStyle(color: Color(0xFFCBD5E1), fontSize: 11, fontWeight: FontWeight.w800);
    // Sempre a mesma altura (uma linha que rola de lado): aparecer um efeito não empurra a tela de baixo.
    return Container(
      key: const ValueKey('field-bar'),
      decoration: bare ? null : BoxDecoration(color: Hud.tint(const Color(0xFF334155)), border: Border.symmetric(vertical: BorderSide(color: Hud.edge, width: 4))),
      height: bare ? null : battleBarHeight(context),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final w in [
                if (theirs.isNotEmpty) const Text('Adversário:', style: label),
                for (final x in theirs) chip(x, const Color(0xFFB45309)),
                if (mine.isNotEmpty) const Text('Você:', style: label),
                for (final x in mine) chip(x, const Color(0xFF0369A1)),
                for (final x in all) chip(x, const Color(0xFF7C3AED)),
              ])
                Padding(padding: const EdgeInsets.only(right: 4), child: w),
            ]),
          ),
        ),
        // A velocidade da batalha (1×, 2× ou 4×), guardada neste aparelho. Igual ao site.
        ValueListenableBuilder<int>(
          valueListenable: BattleSpeed.speed,
          builder: (context, speed, _) => Semantics(
            button: true,
            label: tr('Velocidade da batalha'),
            child: InkWell(
              key: const ValueKey('battle-speed'),
              onTap: BattleSpeed.toggle,
              borderRadius: BorderRadius.circular(99),
              child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: speed > 1 ? const Color(0xFFF59E0B) : const Color(0xFF0F172A), borderRadius: BorderRadius.circular(99)),
                alignment: Alignment.center,
                child: FittedBox(child: m.Text('⏩ $speed×', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900))),
              ),
            ),
          ),
        ),
        // O registro da batalha (antes por cima do campo, cobrindo a vida do adversário).
        if (onLog != null)
          Semantics(
            button: true,
            label: tr('Registro da batalha'),
            child: InkWell(
              key: const ValueKey('battle-log'),
              onTap: onLog,
              borderRadius: BorderRadius.circular(99),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(99)),
                alignment: Alignment.center,
                child: const FittedBox(child: m.Text('📜', style: TextStyle(fontSize: 12))),
              ),
            ),
          ),
      ]),
    );
  }
}



// Cores da efetividade: verde = bom para quem ataca, vermelho = ruim.
const _effectColors = {
  'Super efetivo': Color(0xFF15803D),
  'Efetivo': Color(0xFF475569),
  'Pouco efetivo': Color(0xFFB45309),
  'Não afeta': Color(0xFF1F2937),
};

String _times(double x) => x == 0.25 ? '¼' : x == 0.5 ? '½' : x == x.roundToDouble() ? '${x.toInt()}' : '$x';

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        // Já traduzido.
        child: m.Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
      );
}

/// "Super efetivo ×2", "Pouco efetivo ×½", "Não afeta"... (nada para golpe de status).
/// Segurando um golpe na batalha: a janela dele (como a descrição dos jogos), com o tipo, a categoria, o poder, a precisão,
/// o PP, a prioridade, o que ele faz e, contra o adversário, o dano estimado, a chance de crítico e a efetividade. Igual ao site.
Future<void> showMoveInfo(BuildContext context, BattleMove mv, {String? foe, ({int low, int high})? damage, double? crit, double? eff}) {
  final color = getColorForType(mv.type);
  // A descrição; sem ela (golpes novos), o texto do jogo.
  final effect = LocalDatabase.instance.moveJson(mv.slug).then((j) {
    if (j == null) return null;
    final text = Move.fromApiJson(j).effect;
    final flavor = ((j['flavor_text_entries'] as List?)?.firstOrNull as Map?)?['flavor_text'] as String?;
    return text == 'Sem descrição.' && flavor != null ? flavor : text;
  }).catchError((_) => null);
  const categories = {'physical': ('💥', 'Físico'), 'special': ('🌀', 'Especial'), 'status': ('✨', 'Status')};
  final (catIcon, catLabel) = categories[mv.category] ?? ('', mv.category);
  Widget stat(String label, String value, {Key? key}) => Expanded(
        child: Container(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.white.withAlpha(0x1A), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            m.Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            m.Text(tr(label), style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    // Em celular pequeno (ou com texto grande) a janela rola, em vez de cortar embaixo.
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Container(
        key: const ValueKey('move-info'),
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, Color.lerp(color, Colors.black, 0.55)!]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withAlpha(0x40), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          m.Text(mv.name, style: const TextStyle(color: Colors.white, fontSize: 22, height: 1.15, fontWeight: FontWeight.w900, shadows: _bwShadow)),
          const SizedBox(height: 4),
          Row(children: [
            TypeChip(mv.type),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Colors.black.withAlpha(0x40), borderRadius: BorderRadius.circular(99)),
              child: m.Text('$catIcon ${tr(catLabel)}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            stat('Poder', mv.power > 0 ? '${mv.power}' : '—', key: const ValueKey('move-info-power')),
            const SizedBox(width: 6),
            stat('Precisão', mv.accuracy == null ? '—' : '${mv.accuracy}%', key: const ValueKey('move-info-accuracy')),
            const SizedBox(width: 6),
            stat('PP', '${mv.pp}/${mv.maxPp}'),
            if (mv.priority != 0) ...[const SizedBox(width: 6), stat('Prioridade', mv.priority > 0 ? '+${mv.priority}' : '${mv.priority}')],
          ]),
          if (foe != null && mv.category != 'status' && (damage != null || eff != null)) ...[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('move-info-damage'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.black.withAlpha(0x38), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(
                  child: m.Text(
                      damage == null
                          ? tr('Contra {0}').replaceAll('{0}', foe)
                          : '${tr('Contra {0}').replaceAll('{0}', foe)}: ${damage.low == damage.high ? '${damage.low}%' : '${damage.low}–${damage.high}%'} ${tr('da vida')}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                if (crit != null) m.Text('💥${crit == crit.roundToDouble() ? crit.toInt() : crit}%', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                if (eff != null) ...[const SizedBox(width: 6), _EffectTag(eff)],
              ]),
            ),
          ],
          const SizedBox(height: 10),
          FutureBuilder<String?>(
            future: effect,
            builder: (context, snap) => m.Text(
              snap.connectionState != ConnectionState.done ? '…' : snap.data ?? tr('Sem descrição.'),
              key: const ValueKey('move-info-text'),
              style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35),
            ),
          ),
        ]),
      ),
      ),
    ),
  );
}

class _EffectTag extends StatelessWidget {
  final double? eff;
  const _EffectTag(this.eff);

  @override
  Widget build(BuildContext context) {
    final label = TurnBattle.effectLabel(eff);
    if (label == null) return const SizedBox.shrink();
    final mult = eff == 0 || eff == 1 ? '' : ' ×${_times(eff!)}';
    return _Tag('${tr(label)}$mult', _effectColors[label]!);
  }
}

/// A troca em texto curto (no cartão do time): ⚔ como ele ataca o adversário · 🛡 como recebe.
String _matchupText(({double? attack, double defense}) m) {
  final d = m.defense, a = m.attack;
  final take = d == 0 ? tr('Imune') : d < 1 ? tr('Resiste') : d > 1 ? '${tr('Fraco')} ×${_times(d)}' : tr('Neutro');
  final hit = a == null ? '' : a == 0 ? tr('Sem efeito') : a < 1 ? tr('Pouco efetivo') : a > 1 ? tr('Super efetivo') : tr('Efetivo');
  return [if (hit.isNotEmpty) '⚔ $hit', '🛡 $take'].join(' · ');
}


/// Preso a um golpe pelo item de escolha (Choice Band/Scarf/Specs): só ele até trocar de Pokémon.
class _ChoiceLock extends StatelessWidget {
  final BattleMon mon;
  const _ChoiceLock(this.mon);

  @override
  Widget build(BuildContext context) {
    final item = mon.calc?.item ?? '';
    final move = item.startsWith('Choice ') && mon.moves.any((mv) => mv.disabled) ? mon.moves.where((mv) => !mv.disabled).firstOrNull : null;
    if (move == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: m.Text(tr('🔒 {0}: {1} só pode usar {2} até trocar de Pokémon').replaceAll('{0}', item).replaceAll('{1}', mon.name).replaceAll('{2}', move.name),
          key: const ValueKey('choice-lock'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
    );
  }
}

/// Fraquezas do inimigo (tipos que causam ×2 ou ×4).
class _Weak extends StatelessWidget {
  final BattleMon mon;
  final List<({String type, double mult})> list;
  final bool dark;
  const _Weak(this.mon, this.list, {this.dark = false});

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        m.Text(tr('{0} é fraco contra:').replaceAll('{0}', mon.name),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: dark ? Colors.white : null)),
        for (final w in list) _Tag('${w.type.toUpperCase()} ×${_times(w.mult)}', getColorForType(w.type)),
      ]),
    );
  }
}

/// As cores da tela VS de cada chefe (líder, Elite dos Quatro, Campeão, rival, vilão). Igual ao site.
const _vsKinds = <String, (String, Color)>{
  'gym': ('Líder de ginásio', Color(0xFFF97316)),
  'elite': ('Elite dos Quatro', Color(0xFF7C3AED)),
  'champion': ('Campeão', Color(0xFFEAB308)),
  'rival': ('Rival', Color(0xFF2563EB)),
  'villain': ('Vilão', Color(0xFFDC2626)),
  // Toda batalha tem a tela VS: treinador comum, Pokémon selvagem e online.
  'trainer': ('Treinador', Color(0xFF0D9488)),
  'wild': ('Pokémon selvagem', Color(0xFF16A34A)),
  'online': ('Online', Color(0xFF0284C7)),
};

/// A faixa da tela VS: um paralelogramo (a diagonal do Black & White 2). Igual ao site (clip-path).
/// A passagem do mapa do Pokélike para a batalha: a Poké Ball vem girando do meio e cresce até cobrir a tela ('close'),
/// depois abre ao meio, a metade de cima subindo e a de baixo descendo ('open'). Igual ao site (BallZoom, index.css).
class _BallZoom extends StatefulWidget {
  const _BallZoom({super.key, required this.phase});
  final String phase;
  static const ms = 450;

  @override
  State<_BallZoom> createState() => _BallZoomState();
}

class _BallZoomState extends State<_BallZoom> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _BallZoom.ms))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          key: ValueKey('ball-zoom-${widget.phase}'),
          painter: _BallZoomPainter(widget.phase == 'close', widget.phase == 'close' ? const Cubic(0.5, 0, 0.9, 0.6).transform(_c.value) : Curves.easeIn.transform(_c.value)),
          size: Size.infinite,
        ),
      );
}

class _BallZoomPainter extends CustomPainter {
  _BallZoomPainter(this.closing, this.k);
  final bool closing;
  final double k;
  static const _red = Color(0xFFEF4444), _white = Color(0xFFF8FAFC), _black = Color(0xFF111827);

  @override
  void paint(Canvas canvas, Size size) {
    final vmax = max(size.width, size.height) / 100;
    final band = 1.4 * vmax, button = 9 * vmax;
    final c = size.center(Offset.zero);
    if (closing) {
      // A bola inteira (260vmax de diâmetro no fim), girando enquanto cresce.
      final r = 130 * vmax * (0.02 + 0.98 * k);
      final s = r / (130 * vmax);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-3 * pi * (1 - k));
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
      canvas.drawRect(Rect.fromLTRB(-r, -r, r, 0), Paint()..color = _red);
      canvas.drawRect(Rect.fromLTRB(-r, 0, r, r), Paint()..color = _white);
      canvas.drawRect(Rect.fromLTRB(-r, -band * s, r, band * s), Paint()..color = _black);
      canvas.drawCircle(Offset.zero, (button + band) * s, Paint()..color = _black);
      canvas.drawCircle(Offset.zero, button * s, Paint()..color = _white);
      canvas.restore();
      return;
    }
    // Abre: a metade de cima sobe e a de baixo desce (cada uma com a metade do botão).
    final h = size.height / 2;
    final dy = h * 1.05 * k;
    canvas.save();
    canvas.translate(0, -dy);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, h), Paint()..color = _red);
    canvas.drawRect(Rect.fromLTWH(0, h - band, size.width, band), Paint()..color = _black);
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, h));
    canvas.drawCircle(Offset(c.dx, h), button + band, Paint()..color = _black);
    canvas.drawCircle(Offset(c.dx, h), button, Paint()..color = _white);
    canvas.restore();
    canvas.save();
    canvas.translate(0, dy);
    canvas.drawRect(Rect.fromLTWH(0, h, size.width, h), Paint()..color = _white);
    canvas.drawRect(Rect.fromLTWH(0, h, size.width, band), Paint()..color = _black);
    canvas.clipRect(Rect.fromLTWH(0, h, size.width, h));
    canvas.drawCircle(Offset(c.dx, h), button + band, Paint()..color = _black);
    canvas.drawCircle(Offset(c.dx, h), button, Paint()..color = _white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BallZoomPainter old) => old.k != k || old.closing != closing;
}

/// O VS de cada tipo: a cor e as sombras (igual ao index.css do site).
Color _vsTextColor(String kind) => switch (kind) { 'champion' => const Color(0xFFFEF08A), 'villain' => const Color(0xFFFEE2E2), _ => Colors.white };
List<Shadow> _vsShadows(String kind) => switch (kind) {
      'rival' => const [Shadow(color: Color(0xFF2563EB), offset: Offset(-4, 0)), Shadow(color: Color(0xFFDC2626), offset: Offset(4, 0)), Shadow(color: Colors.white, blurRadius: 14)],
      'gym' => const [Shadow(color: Color(0xFFF97316), blurRadius: 12), Shadow(color: Color(0xFF7C2D12), offset: Offset(0, 4))],
      'elite' => const [Shadow(color: Color(0xFFA855F7), blurRadius: 14), Shadow(color: Color(0xFF3B0764), offset: Offset(0, 4))],
      'champion' => const [Shadow(color: Color(0xFFFACC15), blurRadius: 16), Shadow(color: Color(0xFF713F12), offset: Offset(0, 4))],
      'villain' => const [Shadow(color: Color(0xFF22D3EE), offset: Offset(-4, 0)), Shadow(color: Color(0xFFEF4444), offset: Offset(4, 0))],
      _ => const [Shadow(color: Color(0xFFF59E0B), blurRadius: 12), Shadow(color: Color(0xFF7C2D12), offset: Offset(0, 4))],
    };

/// O pulo da falha (glitch) do Vilão no instante [ms] (igual ao @keyframes vs-glitch do site, em degraus).
double _vsGlitch(int ms, int delay, int period, {bool reverse = false}) {
  if (ms < delay) return 0;
  var p = ((ms - delay) % period) / period;
  if (reverse) p = 1 - p;
  if (p >= 0.08 && p < 0.12) return -14;
  if (p >= 0.12 && p < 0.16) return 9;
  if (p >= 0.6 && p < 0.63) return 6;
  return 0;
}

/// O raio do Rival entre as duas faixas (o mesmo zigue-zague do site).
class _VsCrackPainter extends CustomPainter {
  const _VsCrackPainter();
  static const _pts = [(0, 5), (12, 2), (22, 8), (34, 3), (46, 7), (54, 2), (66, 8), (78, 3), (88, 7), (100, 4)];
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (final (i, (x, y)) in _pts.indexed) {
      final o = Offset(size.width * x / 100, size.height * y / 10);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, Paint()..color = const Color(0xFF93C5FD)..style = PaintingStyle.stroke..strokeWidth = 8..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawPath(path, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// O anel tracejado atrás do Líder de ginásio.
class _VsRingPainter extends CustomPainter {
  const _VsRingPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 3;
    final c = size.center(Offset.zero);
    final paint = Paint()..color = const Color(0x59FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 6;
    const n = 28;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * 2 * pi / n, pi / n, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// As linhas de TV do Vilão (descem devagar).
class _VsScanPainter extends CustomPainter {
  _VsScanPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x1FFF0000);
    for (var y = -5 + (t * 5) % 5; y < size.height; y += 5) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2), p);
    }
  }

  @override
  bool shouldRepaint(_VsScanPainter old) => old.t != t;
}

/// Quanto a tela VS fica: uma volta da animação do treinador (como no site); sem animação, [fallback] ms.
int _vsTime(Trainer? coach, int fallback) => coach != null && coach.frames > 1 ? coach.frames * 90 + 900 : fallback;

class _VsBandClip extends CustomClipper<Path> {
  const _VsBandClip();
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * 0.08, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width * 0.92, s.height)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

/// A cor da faixa com as linhas de velocidade correndo ([shift] de 0 a 1 por volta) e, no Campeão, o brilho passando.
class _VsLinesPainter extends CustomPainter {
  _VsLinesPainter(this.color, this.shift, {this.sweep, this.diag = false});
  final Color color;
  final double shift;
  final double? sweep;

  /// O Líder: listras diagonais em vez das linhas retas.
  final bool diag;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    if (diag) {
      const step = 34.0;
      final lean = size.height * 0.58;
      final stripe = Paint()..color = const Color(0x33FFFFFF);
      for (var x = shift * step * 2.3 - step - lean; x < size.width + step; x += step) {
        canvas.drawPath(Path()..moveTo(x + lean, 0)..lineTo(x + lean + 10, 0)..lineTo(x + 10, size.height)..lineTo(x, size.height)..close(), stripe);
      }
      return;
    }
    const period = 61.0;
    final strong = Paint()..color = const Color(0x38FFFFFF);
    final weak = Paint()..color = const Color(0x1AFFFFFF);
    for (var x = shift * period - period; x < size.width + period; x += period) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 3, size.height), strong);
      canvas.drawRect(Rect.fromLTWH(x + 26, 0, 2, size.height), weak);
    }
    final t = sweep;
    if (t != null) {
      // 2,8 s por volta: o brilho atravessa em 1,4 s depois de 0,45 s.
      final k = ((t * 2800 - 450) / 1400);
      if (k > 0 && k < 1) {
        final cx = size.width * (1.3 - 1.6 * k);
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)])
                .createShader(Rect.fromCenter(center: Offset(cx, size.height / 2), width: size.width * 0.3, height: size.height)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_VsLinesPainter old) => old.shift != shift || old.sweep != sweep || old.color != color || old.diag != diag;
}

/// O nome do jogador cadastrado (a conta), senão "Você".
String _myName() => AuthService.instance.user?.name ?? tr('Você');

/// A tela VS (como no Black & White 2): as faixas diagonais entram dos lados com as linhas de velocidade correndo, os
/// treinadores deslizam e param, e o VS pisca. A Elite dos Quatro tem o fundo piscando roxo; o Campeão, o brilho dourado
/// passando, estrelinhas e um clarão. Toque para pular. Igual ao site.
class _VsSplash extends StatefulWidget {
  const _VsSplash({required this.vs, required this.me, required this.myName, this.foeMon, this.foeMons, required this.coach, required this.width, required this.onSkip});
  final Map vs;
  final Trainer? me, coach;
  final String myName;
  final BattleMon? foeMon;
  /// A horda (tripla): os Pokémon dela, um do lado do outro.
  final List<BattleMon>? foeMons;
  final double width;
  final VoidCallback onSkip;

  @override
  State<_VsSplash> createState() => _VsSplashState();
}

class _VsSplashState extends State<_VsSplash> with TickerProviderStateMixin {
  // As linhas de velocidade (uma volta a cada 0,4 s) e o relógio da tela (o VS piscando, o clarão, o brilho).
  late final AnimationController _lines = AnimationController(vsync: this, duration: const Duration(milliseconds: 400))..repeat();
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();

  @override
  void dispose() {
    _lines.dispose();
    _clock.dispose();
    super.dispose();
  }

  Map get vs => widget.vs;
  Trainer? get me => widget.me;
  Trainer? get coach => widget.coach;
  String get myName => widget.myName;
  BattleMon? get foeMon => widget.foeMon;
  List<BattleMon>? get foeMons => widget.foeMons;
  double get width => widget.width;
  VoidCallback get onSkip => widget.onSkip;

  @override
  Widget build(BuildContext context) {
    final kind = _vsKinds.containsKey(vs['kind']) ? '${vs['kind']}' : 'trainer';
    final (label, color) = _vsKinds[kind]!;
    // A faixa diagonal com as linhas de velocidade correndo (a de cima para a esquerda, a de baixo para a direita).
    Widget bandOf(Color c, {required bool top}) => ClipPath(
          clipper: const _VsBandClip(),
          child: AnimatedBuilder(
            animation: Listenable.merge([_lines, _clock]),
            builder: (context, _) => CustomPaint(
              painter: _VsLinesPainter(c, top ? -_lines.value : _lines.value, sweep: top && kind == 'champion' ? _clock.value : null, diag: kind == 'gym'),
              child: const SizedBox.expand(),
            ),
          ),
        );
    Widget slide(Widget child, {required bool fromRight, int delay = 0}) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: Duration(milliseconds: 450 + delay),
          curve: Interval(delay / (450 + delay), 1, curve: Curves.easeOut),
          builder: (context, v, child) => FractionalTranslation(translation: Offset((fromRight ? 1.1 : -1.1) * v, 0), child: child),
          child: child,
        );
    // O Vilão: a faixa falha (pula para os lados de repente), igual ao vs-glitch do site.
    Widget glitch(Widget child, int delay, int period, bool on, {bool reverse = false}) => !on
        ? child
        : AnimatedBuilder(
            animation: _clock,
            child: child,
            builder: (context, child) => Transform.translate(offset: Offset(_vsGlitch(_clock.lastElapsedDuration?.inMilliseconds ?? 0, delay, period, reverse: reverse), 0), child: child),
          );
    return GestureDetector(
      key: const ValueKey('vs-splash'),
      onTap: onSkip,
      child: ColoredBox(
        color: kind == 'villain' ? const Color(0xFF1C0505) : const Color(0xFF020617),
        child: LayoutBuilder(builder: (context, box) {
          final band = box.maxHeight * 0.36;
          return Stack(children: [
            // A Elite dos Quatro: o fundo pisca roxo.
            if (kind == 'elite')
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) => ColoredBox(color: Color.lerp(const Color(0xFF020617), const Color(0xFF2E1065), 0.5 - 0.5 * cos(_clock.value * 2 * pi * 2.33))!),
                ),
              ),
            // O Vilão: fundo vermelho escuro com linhas de TV.
            if (kind == 'villain')
              Positioned.fill(
                child: AnimatedBuilder(animation: _lines, builder: (context, _) => CustomPaint(painter: _VsScanPainter(_lines.value))),
              ),
            Positioned(left: 0, right: 0, top: box.maxHeight * 0.1, height: band, child: slide(glitch(bandOf(color, top: true), 600, 1400, kind == 'villain'), fromRight: true)),
            // O Líder: um anel tracejado girando atrás dele.
            if (kind == 'gym')
              Positioned(
                right: box.maxWidth * 0.04,
                top: box.maxHeight * 0.06,
                width: box.maxHeight * 0.44,
                height: box.maxHeight * 0.44,
                child: slide(
                    AnimatedBuilder(
                      animation: _clock,
                      builder: (context, _) => Transform.rotate(
                        angle: (_clock.lastElapsedDuration?.inMilliseconds ?? 0) / 4000 * 2 * pi,
                        child: const CustomPaint(key: ValueKey('vs-ring'), painter: _VsRingPainter()),
                      ),
                    ),
                    fromRight: true,
                    delay: 100),
              ),
            Positioned(
                left: 0,
                right: 0,
                bottom: box.maxHeight * 0.1,
                height: band,
                child: slide(glitch(bandOf(kind == 'rival' ? const Color(0xFFB91C1C) : const Color(0xFF1E293B), top: false), 1100, 1400, kind == 'villain', reverse: true), fromRight: false)),
            // O Rival: um raio branco entre a faixa dele e a sua.
            if (kind == 'rival')
              Positioned(
                left: 0,
                right: 0,
                top: box.maxHeight * 0.46,
                height: box.maxHeight * 0.08,
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) {
                    final ms = _clock.lastElapsedDuration?.inMilliseconds ?? 0;
                    final grow = Curves.easeOut.transform(((ms - 400) / 350).clamp(0.0, 1.0));
                    final f = ms < 900 ? 1.0 : (((ms - 900) % 600) / 600 < 0.2 || (((ms - 900) % 600) / 600 >= 0.4 && ((ms - 900) % 600) / 600 < 0.6) || ((ms - 900) % 600) / 600 >= 0.8 ? 0.15 : 1.0);
                    return Opacity(
                      opacity: grow <= 0 ? 0 : f,
                      child: Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(grow, 1, 1), child: const CustomPaint(key: ValueKey('vs-crack'), painter: _VsCrackPainter(), child: SizedBox.expand())),
                    );
                  },
                ),
              ),
            // O Campeão: estrelinhas na faixa de cima.
            if (kind == 'champion')
              for (final (k, (x, y)) in const [(0.12, 0.3), (0.3, 0.7), (0.55, 0.2), (0.72, 0.62), (0.88, 0.35)].indexed)
                Positioned(
                  left: box.maxWidth * x,
                  top: box.maxHeight * 0.1 + band * y,
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (context, _) {
                      final ms = _clock.lastElapsedDuration?.inMilliseconds ?? 0;
                      final a = ms < 500 + k * 180 ? 0.0 : sin((((ms - 500 - k * 180) / 1100) % 1) * pi);
                      return Opacity(
                        key: ValueKey('vs-star-$k'),
                        opacity: a,
                        child: Transform.scale(scale: 0.3 + 0.95 * a, child: Text('✦', style: TextStyle(color: Colors.white, fontSize: band * 0.14, shadows: const [Shadow(color: Color(0xFFFDE047), blurRadius: 8)]))),
                      );
                    },
                  ),
                ),
            Positioned(
              right: box.maxWidth * 0.08,
              top: box.maxHeight * 0.1,
              height: band,
              child: slide(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(tr(label).toUpperCase(), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: width * 0.026)),
                      ConstrainedBox(constraints: BoxConstraints(maxWidth: width * 0.55), child: FittedBox(fit: BoxFit.scaleDown, child: Text('${vs['name']}', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: width * 0.08)))),
                    ]),
                    const SizedBox(width: 8),
                    if (coach != null)
                      TrainerSprite(coach!, box: band * 0.9)
                    else if (foeMons != null)
                      for (final m in foeMons!) SizedBox(width: band * 0.6, height: band * 0.6, child: PokemonSprite(m.id, shiny: m.shiny, fill: 0.9))
                    else if (foeMon != null)
                      SizedBox(width: band * 0.9, height: band * 0.9, child: PokemonSprite(foeMon!.id, shiny: foeMon!.shiny, fill: 0.9)),
                  ]),
                  fromRight: true,
                  delay: 150),
            ),
            Positioned(
              left: box.maxWidth * 0.08,
              bottom: box.maxHeight * 0.1,
              height: band,
              child: slide(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (me != null) TrainerSprite(me!, box: band * 0.9, flip: true),
                    const SizedBox(width: 8),
                    Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Treinador').toUpperCase(), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: width * 0.026)),
                      ConstrainedBox(constraints: BoxConstraints(maxWidth: width * 0.55), child: FittedBox(fit: BoxFit.scaleDown, child: Text(myName, key: const ValueKey('vs-my-name'), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: width * 0.08)))),
                    ]),
                  ]),
                  fromRight: false,
                  delay: 150),
            ),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1.5),
                duration: const Duration(milliseconds: 1500),
                curve: Curves.linear,
                builder: (context, t, child) {
                  // 0,5 s a 1 s: o VS entra crescendo; de 1 s a 1,5 s, pisca três vezes. Igual ao site.
                  final v = Curves.easeOutBack.transform(((t - 0.5) / 0.5).clamp(0.0, 1.0));
                  final blink = t >= 1 && t < 1.5 && (((t - 1) / 0.1).floor().isEven) ? 0.15 : 1.0;
                  return Opacity(opacity: (v.clamp(0.0, 1.0) * blink).toDouble(), child: Transform.scale(scale: 3 - 2 * v, child: child));
                },
                // O Rival: o VS treme; o Vilão: falha. Igual ao site.
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, child) {
                    final ms = _clock.lastElapsedDuration?.inMilliseconds ?? 0;
                    var dx = 0.0, dy = 0.0;
                    if (kind == 'rival' && ms >= 1000 && ms < 1640) {
                      final q = ((ms - 1000) % 80) / 80;
                      final w = q < 0.25 ? q / 0.25 : q < 0.75 ? 1 - (q - 0.25) / 0.25 : -1 + (q - 0.75) / 0.25;
                      dx = -5 * w;
                      dy = 2 * w;
                    }
                    if (kind == 'villain') dx = _vsGlitch(ms, 1000, 900);
                    return Transform.translate(offset: Offset(dx, dy), child: child);
                  },
                  child: Text('VS', style: TextStyle(color: _vsTextColor(kind), fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, fontSize: width * 0.16, shadows: _vsShadows(kind))),
                ),
              ),
            ),
            // O Campeão: um clarão branco quando o VS aparece.
            if (kind == 'champion')
              Positioned.fill(
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: const ValueKey('vs-flash'),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1000),
                    builder: (context, t, _) => ColoredBox(color: Colors.white.withValues(alpha: t < 0.55 ? 0 : 0.85 * (1 - ((t - 0.55) / 0.45)).clamp(0.0, 1.0))),
                  ),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}
