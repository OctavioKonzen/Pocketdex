// As trocas de tela do app (a corrida e a batalha, as telas do lugar): a tela de antes some e só
// depois a nova aparece, num fade curto, sem zoom e sem deslizar. As duas nunca ficam uma por cima
// da outra (o crossfade deixava "fantasmas"). Igual ao site (.screen-fade).

import 'package:flutter/widgets.dart';

/// Quanto dura a troca inteira (metade saindo, metade entrando).
const fadeThroughDuration = Duration(milliseconds: 360);

/// O transitionBuilder do AnimatedSwitcher: a que sai some na primeira metade, a que entra aparece na segunda.
Widget fadeThrough(Widget child, Animation<double> animation) =>
    FadeTransition(opacity: CurvedAnimation(parent: animation, curve: const Interval(0.5, 1, curve: Curves.easeOut)), child: child);

/// Empilha a que sai e a que entra no mesmo lugar (sem mudar o tamanho no meio da troca).
Widget fadeThroughLayout(Widget? current, List<Widget> previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]);
