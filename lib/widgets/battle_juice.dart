// lib/widgets/battle_juice.dart
//
// Os detalhes da batalha como nos jogos: a barra de HP descendo em degraus, o alvo pulando de lado quando o golpe
// erra. Igual ao site (src/lib/battleJuice.js).

import 'dart:math';

import 'package:flutter/widgets.dart';

/// A barra de HP desce em degraus (pixels), não desliza: como o steps(16, end) do site.
class StepCurve extends Curve {
  const StepCurve(this.steps);
  final int steps;

  @override
  double transformInternal(double t) => (t * steps).floor() / steps;
}

/// Quanto o alvo está de lado (0 a 1) no pulo do golpe que errou: vai rápido, fica, volta em dois passos. Igual aos
/// keyframes battle-dodge do site (20–45% fora, 65% no meio do caminho, 85% de volta).
double dodgeShift(double t) {
  if (t <= 0 || t >= 0.85) return 0;
  if (t < 0.2) return t / 0.2;
  if (t < 0.45) return 1;
  if (t < 0.65) return 1 - (t - 0.45) / 0.2 * (1 - 10 / 24);
  return 10 / 24 * (1 - (t - 0.65) / 0.2);
}

/// Quanto tempo o treinador fica no canto reagindo (ms). Igual ao site.
const reactMs = 1300;

/// A música no último Pokémon do chefe: um pouco mais rápida, como no Black & White 2. Igual ao site.
const lastStandSpeed = 1.12;

/// O treinador adversário reage a um evento da batalha: 'angry' quando perde um Pokémon (e ainda tem outro), 'happy'
/// quando o golpe dele é supereficaz no seu. Sem treinador (selvagem) ou com ele já falando, nada. Igual ao site.
String? trainerMood(String t, int side, String? lastEffect, {required bool coach, bool talking = false, int foeLeft = 0}) {
  if (!coach || talking) return null;
  if (t == 'faint' && side == 1 && foeLeft > 0) return 'angry';
  if (t == 'hp' && side == 0 && lastEffect == 'super') return 'happy';
  return null;
}

/// O último Pokémon do chefe: só em batalha de chefe (com tela VS) e com mais de um Pokémon, sem outro de pé. Igual ao site.
bool isLastStand({required bool boss, required int teamSize, required int othersAlive}) => boss && teamSize > 1 && othersAlive == 0;

/// Os balões de emoção em pixel (8 × 8): a veia de bravo e a nota de contente. Igual ao site.
const emotes = <String, (Color, List<String>)>{
  'angry': (Color(0xFFDC2626), ['.#....#.', '##....##', '..#..#..', '........', '........', '..#..#..', '##....##', '.#....#.']),
  'happy': (Color(0xFF2563EB), ['...####.', '...#..##', '...#...#', '...#....', '...#....', '.###....', '####....', '.##.....']),
};

/// Os quadradinhos acesos do balão (x, y).
List<(int, int)> emotePixels(String mood) => [
      for (final (y, row) in (emotes[mood]?.$2 ?? const <String>[]).indexed)
        for (var x = 0; x < row.length; x++)
          if (row[x] == '#') (x, y),
    ];

/// O balão de emoção em cima do treinador: estoura (cresce e assenta) e fica até ele sair.
class Emote extends StatelessWidget {
  const Emote({super.key, required this.mood, required this.size});
  final String mood;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        builder: (context, t, child) => Transform.scale(scale: t < 0.6 ? t / 0.6 * 1.25 : 1.25 - (t - 0.6) / 0.4 * 0.25, child: child),
        child: CustomPaint(key: ValueKey('trainer-emote-$mood'), size: Size.square(size), painter: _EmotePainter(mood)),
      );
}

class _EmotePainter extends CustomPainter {
  const _EmotePainter(this.mood);
  final String mood;

  @override
  void paint(Canvas canvas, Size size) {
    // A caixa 12 × 12 (o desenho 8 × 8 com 2 de margem), como o viewBox do site.
    final u = size.width / 12;
    final box = Path()
      ..moveTo(u * 1, 0)
      ..lineTo(u * 11, 0)
      ..lineTo(u * 11, u)
      ..lineTo(u * 12, u)
      ..lineTo(u * 12, u * 11)
      ..lineTo(u * 11, u * 11)
      ..lineTo(u * 11, u * 12)
      ..lineTo(u, u * 12)
      ..lineTo(u, u * 11)
      ..lineTo(0, u * 11)
      ..lineTo(0, u)
      ..lineTo(u, u)
      ..close();
    canvas.drawPath(box, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawPath(box, Paint()
      ..color = const Color(0xFF1F2937)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.6);
    final ink = Paint()..color = emotes[mood]?.$1 ?? const Color(0xFF000000);
    for (final (x, y) in emotePixels(mood)) {
      canvas.drawRect(Rect.fromLTWH(u * (x + 2), u * (y + 2), u, u), ink);
    }
  }

  @override
  bool shouldRepaint(covariant _EmotePainter old) => old.mood != mood;
}

/// O último Pokémon do chefe: a borda do campo pisca em vermelho (em degraus, como pixel). Nos testes, fixa.
class LastStandBorder extends StatefulWidget {
  const LastStandBorder({super.key, required this.width, this.blink = true});
  final double width;
  final bool blink;

  @override
  State<LastStandBorder> createState() => _LastStandBorderState();
}

class _LastStandBorderState extends State<LastStandBorder> with SingleTickerProviderStateMixin {
  late final _ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void initState() {
    super.initState();
    if (widget.blink) _ctl.repeat();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctl,
          builder: (context, _) => DecoratedBox(
            key: const ValueKey('last-stand'),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: _ctl.value < 0.5 ? 0.9 : 0.2), width: widget.width),
            ),
          ),
        ),
      );
}

const _rainbow = [Color(0xFFEF4444), Color(0xFFF59E0B), Color(0xFFFACC15), Color(0xFF22C55E), Color(0xFF3B82F6), Color(0xFFA855F7)];
const _cell = 4;

/// Os pixels da Mega e da Tera por cima do Pokémon (numa caixa 100 × 100), no instante t (0 a 1, em 1350 ms):
/// Mega: pontinhos de luz do arco-íris se juntando em degraus e o casulo de luz branca (ele muda dentro dele, em 0,52).
/// Tera: cristais (losangos de pixel) na cor do tipo se fechando e, depois da troca, o brilho de cristal passando.
/// Cada um: (x, y, tamanho, cor (null: a cor do tipo), opacidade). Igual ao site (morphPixels).
List<(int, int, int, Color?, double)> morphPixels(String kind, double t) {
  final out = <(int, int, int, Color?, double)>[];
  const cx = 50, cy = 58;
  const white = Color(0xFFFFFFFF);
  final close = (min(t / 0.5, 1) * 6).floor() / 6;
  if (kind == 'mega') {
    if (t < 0.52) {
      for (var k = 0; k < 12; k++) {
        final a = k * pi / 6;
        final r = 46 * (1 - close) + 8;
        out.add(((cx + r * cos(a) - 2).round(), (cy + r * sin(a) - 2).round(), _cell, _rainbow[k % 6], 1));
      }
    }
    if (t >= 0.2 && t < 0.56) {
      final alpha = (t * 20).floor() % 2 == 1 ? 0.9 : 0.6;
      for (var y = cy - 30; y < cy + 30; y += _cell) {
        for (var x = cx - 22; x < cx + 22; x += _cell) {
          final dx = (x + _cell / 2 - cx) / 22, dy = (y + _cell / 2 - cy) / 30;
          if (dx * dx + dy * dy <= 1) out.add((x, y, _cell, white, alpha));
        }
      }
    }
  } else if (kind == 'tera') {
    if (t < 0.52) {
      for (var k = 0; k < 6; k++) {
        final a = k * pi / 3 - pi / 2;
        final r = 40 - 14 * close;
        final sx = (cx + r * cos(a)).round(), sy = (cy + r * sin(a)).round();
        // Um losango de pixel (raio 2 células), a ponta de cima branca (o reflexo do cristal).
        for (var j = -2; j <= 2; j++) {
          for (var i = -2 + j.abs(); i <= 2 - j.abs(); i++) {
            out.add((sx + i * 2, sy + j * 2, 2, j == -2 ? white : null, 1));
          }
        }
      }
    } else if (t < 0.95) {
      // O brilho de cristal: uma faixa diagonal branca atravessando o corpo, em degraus.
      final band = -20 + ((t - 0.52) / 0.43 * 12).floor() * 12;
      for (var y = cy - 30; y < cy + 30; y += _cell) {
        for (var x = cx - 22; x < cx + 22; x += _cell) {
          final dx = (x + _cell / 2 - cx) / 22, dy = (y + _cell / 2 - cy) / 30;
          final d = x - cx + (y - cy) + 50;
          if (dx * dx + dy * dy <= 1 && d >= band - 10 && d < band) out.add((x, y, _cell, white, 0.75));
        }
      }
    }
  }
  return out;
}

/// Pinta os pixels da Mega e da Tera (morphPixels) na caixa do Pokémon.
class MorphPixelsPainter extends CustomPainter {
  const MorphPixelsPainter(this.kind, this.t, this.tera);
  final String kind;
  final double t;
  final Color tera;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100, sy = size.height / 100;
    for (final (x, y, s, c, a) in morphPixels(kind, t)) {
      canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, s * sx, s * sy), Paint()..color = (c ?? tera).withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(covariant MorphPixelsPainter old) => old.t != t || old.kind != kind || old.tera != tera;
}
