import 'package:flutter/material.dart';

import '../i18n/i18n.dart';

/// Carregando: o Pikachu da tela de login correndo de um lado para o outro numa pista, levantando poeira, e
/// "Carregando..." embaixo. Igual ao site (Loader, .pika-loader).
class PikachuLoadingIndicator extends StatefulWidget {
  final double size;

  const PikachuLoadingIndicator({super.key, this.size = 80.0});

  @override
  State<PikachuLoadingIndicator> createState() => _PikachuLoadingIndicatorState();
}

class _PikachuLoadingIndicatorState extends State<PikachuLoadingIndicator> with SingleTickerProviderStateMixin {
  // Uma corrida de um lado ao outro a cada 2,6 s.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pika = widget.size * 0.7;
    final color = DefaultTextStyle.of(context).style.color ?? const Color(0xFF64748B);
    return Center(
      key: const ValueKey('loader'),
      // Num lugar pequeno (o cartão do Pokémon), encolhe junto em vez de passar da caixa.
      child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (context, box) {
          final w = (widget.size * 3).clamp(0.0, box.maxWidth.isFinite ? box.maxWidth : widget.size * 3);
          return SizedBox(
            width: w,
            height: pika + 10,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final ms = (_c.lastElapsedDuration?.inMilliseconds ?? 0).toDouble();
                  final x = -pika * 1.4 + (w + pika * 1.4) * _c.value;
                  return Stack(clipBehavior: Clip.none, children: [
                    // A pista: a linha do chão e os tracinhos correndo para trás.
                    Positioned(left: 0, right: 0, bottom: 0, height: 3, child: ColoredBox(color: const Color(0xFF64748B).withValues(alpha: 0.55))),
                    for (var d = -((ms / 400 * 16) % 16); d < w; d += 16)
                      Positioned(left: d, bottom: -1, width: 6, height: 2, child: ColoredBox(color: const Color(0xFF64748B).withValues(alpha: 0.35))),
                    // A poeira atrás dele.
                    for (var i = 0; i < 3; i++)
                      () {
                        final a = ((ms / 450) + i * 0.33) % 1;
                        final r = pika * 0.16 * (0.5 + 0.9 * a);
                        return Positioned(
                          left: x + pika * 0.04 - pika * 0.3 * a,
                          bottom: 2 + pika * 0.2 * a,
                          width: r,
                          height: r,
                          child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFCBD5E1).withValues(alpha: 0.75 * (1 - a)))),
                        );
                      }(),
                    Positioned(
                      left: x,
                      bottom: 0,
                      height: pika,
                      child: Image.asset('assets/images/pika_loader.gif', height: pika, gaplessPlayback: true, filterQuality: FilterQuality.none),
                    ),
                  ]);
                },
              ),
            ),
          );
        }),
        if (widget.size >= 60) ...[
        const SizedBox(height: 6),
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final dots = '.' * ((((_c.lastElapsedDuration?.inMilliseconds ?? 0) / 300).floor()) % 4);
            return Text('${tr('Carregando')}$dots', style: TextStyle(fontFamily: 'PixelifySans', fontSize: 14, fontWeight: FontWeight.w700, color: color.withValues(alpha: 0.8)));
          },
        ),
        ],
      ])),
    );
  }
}
