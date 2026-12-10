import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/material.dart';

import '../services/app_settings.dart';

/// Os detalhes do mapa do Pokélike: a placa do lugar ao chegar, as pegadas do caminho e o "!" do chefe.
/// Igual ao site (lib/mapFx.js e .place-sign, .foot-step, .boss-alert, .field-zoom no index.css).
class MapFx {
  MapFx._();

  /// O nome que desce na placa ao chegar num lugar (null: sem placa neste andar).
  /// Dentro de um lugar, no primeiro andar dele; na cidade, ao chegar; na rota, no primeiro andar.
  static String? placeSign({String? inside, bool town = false, int pos = 0, int dungeonPos = 0, int routeLength = 10, String to = '', String route = ''}) {
    if (inside != null) return dungeonPos == 0 ? inside : null;
    if (town) return pos == routeLength ? to : null;
    return pos == 0 ? route : null;
  }

  /// As pegadas do caminho: as já andadas ('done'), a de agora ('now') e as que faltam ('todo').
  static List<String> footSteps(int total, int cur) {
    final now = max(0, min(total - 1, cur));
    return [for (var i = 0; i < total; i++) i < now ? 'done' : i == now ? 'now' : 'todo'];
  }
}

/// Uma animação que toca uma vez ao aparecer (depois de um atraso), só com as animações ligadas.
/// value: de 0 a 1 depois do atraso (sem as animações, já no fim).
abstract class _OnceState<T extends StatefulWidget> extends State<T> with SingleTickerProviderStateMixin {
  Duration get length;
  static const delay = Duration(milliseconds: 300);
  late final c = AnimationController(vsync: this, duration: delay + length, value: AppSettings.instance.battleAnims ? 0 : 1)..forward();
  double get value => Interval(delay.inMilliseconds / (delay + length).inMilliseconds, 1).transform(c.value);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }
}

/// A placa do lugar descendo no topo: desce, fica um pouco e sobe (sem as animações, não aparece).
class PlaceSign extends StatefulWidget {
  const PlaceSign(this.name, {super.key});
  final String name;

  @override
  State<PlaceSign> createState() => _PlaceSignState();
}

class _PlaceSignState extends _OnceState<PlaceSign> {
  @override
  Duration get length => const Duration(milliseconds: 2600);

  @override
  Widget build(BuildContext context) {
    if (!AppSettings.instance.battleAnims) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (context, child) {
          final t = value;
          // 0–14%: desce; até 82%: fica; depois sobe (igual ao @keyframes place-sign). Escondida em cima antes e depois.
          final k = t < 0.14 ? Curves.easeOut.transform(t / 0.14) : t < 0.82 ? 1.0 : 1 - Curves.easeIn.transform((t - 0.82) / 0.18);
          return FractionalTranslation(translation: Offset(0, -1.1 * (1 - k)), child: child);
        },
        child: Container(
          key: const ValueKey('place-sign'),
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.fromLTRB(14, 5, 14, 6),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            border: Border(left: BorderSide(color: Color(0xFF334155), width: 3), right: BorderSide(color: Color(0xFF334155), width: 3), bottom: BorderSide(color: Color(0xFF334155), width: 3)),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
            boxShadow: [BoxShadow(color: Color(0x40000000), offset: Offset(0, 3))],
          ),
          child: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
        ),
      ),
    );
  }
}

/// As pegadas do caminho: as andadas acesas, a de agora piscando e a bandeirinha no fim.
class FootSteps extends StatefulWidget {
  const FootSteps(this.steps, {super.key});
  final List<String> steps;

  @override
  State<FootSteps> createState() => _FootStepsState();
}

class _FootStepsState extends State<FootSteps> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.battleAnims) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _mark(String k, bool blink) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.only(right: 3),
        decoration: BoxDecoration(
          color: k == 'done'
              ? Colors.white
              : k == 'now'
                  ? (blink ? Colors.white : const Color(0xFFFDE047))
                  : const Color(0x730F172A),
          border: Border.all(color: k == 'todo' ? const Color(0x59FFFFFF) : const Color(0x990F172A), width: 1, strokeAlign: BorderSide.strokeAlignOutside),
        ),
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final blink = _c.value >= 0.5;
            return Row(key: const ValueKey('route-steps'), mainAxisSize: MainAxisSize.min, children: [
              for (final k in widget.steps) _mark(k, blink),
              const CustomPaint(size: Size(7, 9), painter: _FlagPainter()),
            ]);
          },
        ),
      );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0, 0, 2, size.height), Paint()..color = const Color(0xFF1E293B));
    canvas.drawPath(
        Path()
          ..moveTo(2, 0)
          ..lineTo(size.width, size.height * 0.25)
          ..lineTo(2, size.height * 0.55)
          ..close(),
        Paint()..color = const Color(0xFFEF4444));
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) => false;
}

/// O "!" sobre o chefe que apareceu: pula uma vez e fica.
class BossAlert extends StatefulWidget {
  const BossAlert({super.key});

  @override
  State<BossAlert> createState() => _BossAlertState();
}

class _BossAlertState extends _OnceState<BossAlert> {
  @override
  Duration get length => const Duration(milliseconds: 500);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (context, child) {
            final t = value;
            final scale = t < 0.5 ? 1.25 * Curves.easeOut.transform(t / 0.5) : 1.25 - 0.25 * ((t - 0.5) / 0.5);
            final lift = t < 0.5 ? -8 * (t / 0.5) : -8 * (1 - (t - 0.5) / 0.5);
            return Transform.translate(offset: Offset(0, lift), child: Transform.scale(scale: scale, alignment: Alignment.bottomCenter, child: child));
          },
          child: Column(key: const ValueKey('boss-alert'), mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 22,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFF0F172A), width: 2), borderRadius: BorderRadius.circular(4)),
              child: const Text('!', style: TextStyle(fontSize: 17, height: 1, fontWeight: FontWeight.w900, color: Color(0xFFDC2626))),
            ),
            const CustomPaint(size: Size(10, 5), painter: _TailPainter()),
          ]),
        ),
      );
}

class _TailPainter extends CustomPainter {
  const _TailPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = const Color(0xFF0F172A));

  @override
  bool shouldRepaint(_TailPainter oldDelegate) => false;
}

/// O campo chegando um pouco mais perto e voltando (o chefe apareceu). Fica sempre na árvore; só anima com active.
class FieldZoom extends StatefulWidget {
  const FieldZoom({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<FieldZoom> createState() => _FieldZoomState();
}

class _FieldZoomState extends State<FieldZoom> with SingleTickerProviderStateMixin {
  // 350 ms de espera (a passagem do andar) e 600 ms de zoom.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: 1);

  void _play() {
    if (widget.active && AppSettings.instance.battleAnims) _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(FieldZoom oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _play();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = const Interval(350 / 950, 1).transform(_c.value);
          final k = t < 0.45 ? Curves.easeInOut.transform(t / 0.45) : 1 - Curves.easeInOut.transform((t - 0.45) / 0.55);
          return Transform.scale(scale: 1 + 0.06 * k, alignment: const Alignment(0.4, 0.1), child: child);
        },
        child: widget.child,
      );
}

/// A Pokédex revelando quem você capturou: a silhueta preta, um clarão e as cores. Igual ao site (.dex-reveal).
class DexReveal extends StatefulWidget {
  const DexReveal({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  /// O brilho (0 preto, 1 normal, mais que 1 o clarão) no tempo t de 0 a 1. Igual ao @keyframes dex-reveal.
  static double brightness(double t) => t < 0.4
      ? 0
      : t < 0.55
          ? 3 * (t - 0.4) / 0.15
          : 3 - 2 * (t - 0.55) / 0.45;

  @override
  State<DexReveal> createState() => _DexRevealState();
}

class _DexRevealState extends State<DexReveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: widget.on && AppSettings.instance.battleAnims ? 0 : 1)..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          if (_c.isCompleted) return child!;
          final b = DexReveal.brightness(_c.value);
          return ColorFiltered(colorFilter: ColorFilter.matrix([b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]), child: child);
        },
      );
}

/// O confete em pixel no fim da corrida (com o troféu). Igual ao site (lib/confetti.js).
const confettiMs = 4500;
const _confettiColors = [Color(0xFFEF4444), Color(0xFFFACC15), Color(0xFF22C55E), Color(0xFF3B82F6), Color(0xFFEC4899), Color(0xFFF8FAFC)];

double _hash(num i, num n) {
  final v = sin(i * 12.9898 + n * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// Onde cada pedaço está no tempo ms (0 a confettiMs), num quadro w×h: (x, y, largura, altura, cor, opacidade).
List<(int, int, int, int, Color, double)> confettiPieces(double ms, double w, double h) {
  final s = w / 480;
  final t = ms / 1000;
  final fade = ms > confettiMs - 1000 ? max(0.0, (confettiMs - ms) / 1000) : 1.0;
  final out = <(int, int, int, int, Color, double)>[];
  for (var i = 0; i < 48; i++) {
    final speed = 0.22 + 0.3 * _hash(i, 2);
    final y = -12 * s + t * speed * h - _hash(i, 3) * h * 0.5;
    if (y < -12 * s || y > h) continue;
    final x = _hash(i, 1) * w + sin(t * 2.6 + i) * 10 * s;
    final size = max(3, (5 * s).round());
    // Girando: fica fino e largo de novo.
    final flip = cos(t * 5 + i * 0.7).abs();
    out.add((x.round(), y.round(), max(1, (size * flip).round()), size, _confettiColors[i % _confettiColors.length], fade));
  }
  return out;
}

/// O confete caindo uma vez (uns 4 segundos), só com as animações ligadas.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: confettiMs))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppSettings.instance.battleAnims) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => _c.isCompleted ? const SizedBox.shrink() : CustomPaint(key: const ValueKey('over-confetti'), painter: _ConfettiPainter(_c.value * confettiMs), size: Size.infinite),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.ms);
  final double ms;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, pw, ph, color, a) in confettiPieces(ms, size.width, size.height)) {
      canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), pw.toDouble(), ph.toDouble()), Paint()..color = color.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => oldDelegate.ms != ms;
}

/// O troféu do fim da corrida: cai pulando e brilha de vez em quando. Igual ao site (.trophy-pop).
class TrophyPop extends StatefulWidget {
  const TrophyPop({super.key, this.size = 40});
  final double size;

  @override
  State<TrophyPop> createState() => _TrophyPopState();
}

class _TrophyPopState extends State<TrophyPop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700), value: AppSettings.instance.battleAnims ? 0 : 1)..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final v = Curves.easeOutBack.transform(_c.value);
          return Opacity(
            opacity: _c.value.clamp(0.0, 1.0),
            child: FractionalTranslation(translation: Offset(0, -1.2 * (1 - v)), child: Transform.scale(scale: 0.6 + 0.4 * v, child: child)),
          );
        },
        child: Text('🏆', key: const ValueKey('over-trophy'), style: TextStyle(fontSize: widget.size, height: 1, shadows: const [Shadow(color: Color(0x59000000), offset: Offset(0, 3))])),
      );
}

/// A setinha ▼ da caixa de texto (tem mais): pisca e desce um pouquinho em dois quadros, como nos jogos.
/// Parada nos testes (repete sem parar). Igual ao site (.text-more).
class MoreArrow extends StatefulWidget {
  const MoreArrow({super.key, required this.color, this.size = 12});
  final Color color;
  final double size;

  @override
  State<MoreArrow> createState() => _MoreArrowState();
}

class _MoreArrowState extends State<MoreArrow> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.battleAnims && !Platform.environment.containsKey('FLUTTER_TEST')) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final down = _c.isAnimating && _c.value >= 0.5;
          return Transform.translate(
            offset: Offset(0, down ? 2 : 0),
            child: Opacity(opacity: down ? 0.55 : 1, child: Text('▼', style: TextStyle(fontSize: widget.size, height: 1, color: widget.color))),
          );
        },
      );
}
