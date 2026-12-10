// lib/widgets/achievement_toast.dart
//
// O pop-up "🏆 Nova conquista!" que desce do alto quando algo é liberado (as conquistas do jogo e as do Pokelike).
// Igual ao site (src/components/AchievementToast.jsx e src/lib/achievementToast.js).

import 'dart:io' show Platform;
import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:pocket_dex/i18n/text.dart' show tr;

import '../services/achievements.dart';
import '../services/factory_run.dart';
import '../services/user_data.dart';

/// Quanto tempo o aviso fica (desce, fica e sobe), em ms.
const toastMs = 3200;

/// Logo depois de abrir (ou entrar na conta), as conquistas que chegam da conta não são novas: espera assentar.
const settleMs = 4000;

/// Os ids liberados agora: as do jogo e as do Pokelike ('factory-<id>').
List<String> unlockedIds({required Map<String, dynamic> stats, int rankedRecord = 0, List<int> favorites = const [], List<Map<String, dynamic>> teams = const [], Map? league}) => [
      for (final a in Achievements.of(stats: stats, rankedRecord: rankedRecord, favorites: favorites, teams: teams))
        if (a.unlocked) a.id,
      for (final id in (FactoryRun.of(league)['achievements'] as List?) ?? const []) 'factory-$id',
    ];

/// As novas desde a última vez. Muitas de uma vez (mais de 3) são a conta carregando, não conquistas novas.
List<String> freshUnlocks(List<String>? prev, List<String> next) {
  if (prev == null) return const [];
  final seen = prev.toSet();
  final fresh = [for (final id in next) if (!seen.contains(id)) id];
  return fresh.length > 3 ? const [] : fresh;
}

/// O nome e o ícone de uma conquista ('factory-<id>' é do Pokelike).
({String icon, String title, int coins})? achievementInfo(String id) {
  if (id.startsWith('factory-')) {
    final a = FactoryRun.achievements[id.substring(8)];
    return a == null ? null : (icon: '🎲', title: a.label, coins: a.coins);
  }
  final a = Achievements.of(stats: const {}, rankedRecord: 0, favorites: const [], teams: const []).where((x) => x.id == id).firstOrNull;
  return a == null ? null : (icon: a.icon, title: a.title, coins: 0);
}

/// Quanto o aviso está para baixo (0 escondido em cima, 1 no lugar) em ms: desce em 4 degraus (80 ms cada), fica e sobe.
double toastDrop(int ms) {
  if (ms < 0 || ms >= toastMs) return 0;
  if (ms < 320) return ((ms ~/ 80) + 1) / 4;
  if (ms < toastMs - 320) return 1;
  return 1 - (((ms - (toastMs - 320)) ~/ 80) + 1) / 4;
}

/// Por cima de todo o app: olha as conquistas e mostra o aviso das novas, uma de cada vez.
class AchievementToastLayer extends StatefulWidget {
  const AchievementToastLayer({super.key, required this.child, this.enabled, this.settle = settleMs});
  final Widget child;

  /// Nos testes fica desligado (a não ser que o teste ligue).
  final bool? enabled;
  final int settle;

  @override
  State<AchievementToastLayer> createState() => _AchievementToastLayerState();
}

class _AchievementToastLayerState extends State<AchievementToastLayer> with SingleTickerProviderStateMixin {
  late final _ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: toastMs));
  final _since = DateTime.now();
  List<String>? _prev;
  final _queue = <String>[];

  bool get _on => widget.enabled ?? !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    UserData.instance.addListener(_check);
    _ctl.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _queue.removeAt(0));
        if (_queue.isNotEmpty) _ctl.forward(from: 0);
      }
    });
    _check();
  }

  void _check() {
    if (!_on) return;
    final data = UserData.instance;
    final list = unlockedIds(stats: data.stats, rankedRecord: data.rankedRecord, favorites: data.favorites, teams: data.teams, league: data.league);
    final fresh = DateTime.now().difference(_since).inMilliseconds < widget.settle ? const <String>[] : freshUnlocks(_prev, list);
    _prev = list;
    if (fresh.isEmpty || !mounted) return;
    setState(() => _queue.addAll(fresh));
    if (!_ctl.isAnimating) _ctl.forward(from: 0);
  }

  @override
  void dispose() {
    UserData.instance.removeListener(_check);
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = _queue.isEmpty ? null : achievementInfo(_queue.first);
    return Stack(children: [
      widget.child,
      if (info != null)
        Positioned(
          top: MediaQuery.paddingOf(context).top + 12,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctl,
              builder: (context, child) => FractionalTranslation(translation: Offset(0, -1.4 * (1 - toastDrop((_ctl.value * toastMs).round()))), child: child),
              child: Center(child: _ToastBox(icon: info.icon, title: tr(info.title), coins: info.coins)),
            ),
          ),
        ),
    ]);
  }
}

class _ToastBox extends StatelessWidget {
  const _ToastBox({required this.icon, required this.title, required this.coins});
  final String icon, title;
  final int coins;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Container(
          key: const ValueKey('achievement-toast'),
          constraints: BoxConstraints(maxWidth: min(MediaQuery.sizeOf(context).width * 0.92, 360)),
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1E23),
            border: Border.all(color: const Color(0xFFFBBF24), width: 3),
            boxShadow: const [BoxShadow(color: Color(0xFF1C1E23), spreadRadius: 3), BoxShadow(color: Color(0x59000000), offset: Offset(0, 6))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('🏆', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Nova conquista!'), style: const TextStyle(fontFamily: 'PixelifySans', fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFFFDE047))),
                Text('$icon $title${coins > 0 ? ' · 🪙$coins' : ''}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'PixelifySans', fontSize: 13, color: Colors.white)),
              ]),
            ),
          ]),
        ),
      );
}
