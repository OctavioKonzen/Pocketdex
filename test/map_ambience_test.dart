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
}
