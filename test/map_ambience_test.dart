import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/widgets/battle_scene.dart';

// O cenário vivo do mapa: o que se mexe em cada lugar e hora. Igual ao site (uiFeedback.test.js, ambienceKinds).
void main() {
  test('nuvens de dia nos lugares abertos, vagalumes à noite no mato, nada nos fechados', () {
    expect(MapAmbience.kindsOf('grass', 12), ['clouds']);
    expect(MapAmbience.kindsOf('grass', 22), ['fireflies']);
    expect(MapAmbience.kindsOf('forest', 12), ['clouds', 'leaves']);
    expect(MapAmbience.kindsOf('beach', 12), ['clouds', 'waves']);
    expect(MapAmbience.kindsOf('town-industrial', 12), ['clouds', 'smoke']);
    expect(MapAmbience.kindsOf('snow', 2), ['snow']);
    expect(MapAmbience.kindsOf('cave', 12), isEmpty);
    expect(MapAmbience.kindsOf('gym', 22), isEmpty);
  });

  test('a estação nos lugares abertos: flores, folhas laranja e neve (no verão e nos fechados, nada)', () {
    expect(MapAmbience.kindsOf('grass', 12, 'spring'), ['spring', 'clouds']);
    expect(MapAmbience.kindsOf('forest', 12, 'autumn'), ['autumn', 'clouds', 'leaves']);
    expect(MapAmbience.kindsOf('grass', 22, 'winter'), ['winter', 'fireflies']);
    expect(MapAmbience.kindsOf('grass', 12, 'summer'), ['clouds']);
    expect(MapAmbience.kindsOf('cave', 12, 'winter'), isEmpty);
    expect(MapAmbience.kindsOf('snow', 12, 'winter'), isNot(contains('winter')));
  });

  test('os NPCs parados: só nas cidades, quatro diferentes, olhando para os dois lados (igual ao site)', () {
    expect(TownWalkers.of('grass'), isEmpty);
    final walk = TownWalkers.of('town-village');
    expect(walk.map((w) => w.id).toList(), ['lady', 'beauty', 'hiker', 'youngster']);
    expect(walk.any((w) => w.left) && walk.any((w) => !w.left), isTrue);
    // Ninguém na água nem na lagoa do vulcão.
    expect(TownWalkers.of('town-water'), isEmpty);
    expect(TownWalkers.of('town-volcano').map((w) => w.x).toList(), [0.18, 0.82]);
    expect(TownWalkers.spotsOf.keys.toList(), ['town-village', 'town-port', 'town-metro', 'town-snow', 'town-mountain', 'town-island', 'town-old', 'town-forest', 'town-flower', 'town-desert', 'town-industrial', 'town-water', 'town-volcano', 'town-league']);
  });

  test('a luz da hora muda aos poucos (igual ao site)', () {
    expect(skyStrength(12, 0), 1);
    expect(skyStrength(17, 0), closeTo(0.35, 1e-9));
    expect(skyStrength(18, 0), closeTo(0.675, 1e-9));
    expect(skyStrength(19, 30), closeTo(0.8, 1e-9));
    expect(skyStrength(5, 30), closeTo(0.8, 1e-9));
    expect(skyStrength(7, 0), closeTo(0.675, 1e-9));
    expect(skyStrength(23, 0), 1);
  });
}
