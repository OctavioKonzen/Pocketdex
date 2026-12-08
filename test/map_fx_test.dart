import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/widgets/map_fx.dart';

void main() {
  test('a placa só aparece ao chegar (igual ao site)', () {
    expect(MapFx.placeSign(pos: 0, route: 'Route 1'), 'Route 1');
    expect(MapFx.placeSign(pos: 3, route: 'Route 1'), isNull);
    expect(MapFx.placeSign(town: true, pos: 10, to: 'Pewter City'), 'Pewter City');
    expect(MapFx.placeSign(town: true, pos: 12, to: 'Pewter City'), isNull);
    expect(MapFx.placeSign(inside: 'Mt. Moon', pos: 4, dungeonPos: 0), 'Mt. Moon');
    expect(MapFx.placeSign(inside: 'Mt. Moon', pos: 0, dungeonPos: 2, route: 'Route 3'), isNull);
  });

  test('as pegadas acendem as andadas e piscam a de agora (igual ao site)', () {
    expect(MapFx.footSteps(4, 2), ['done', 'done', 'now', 'todo']);
    expect(MapFx.footSteps(3, 9), ['done', 'done', 'now']);
    expect(MapFx.footSteps(3, -1), ['now', 'todo', 'todo']);
  });

  test('o confete cai igual ao site', () {
    final mid = confettiPieces(1500, 480, 270);
    expect(mid.length, 46);
    expect(mid.first.$1, 81);
    expect(mid.first.$2, 44);
    expect(mid.first.$3, 2);
    expect(mid.first.$4, 5);
    expect(confettiPieces(confettiMs.toDouble(), 480, 270).every((p) => p.$6 == 0), isTrue);
  });

  test('a Pokédex revela: preta, clarão e as cores (igual ao site)', () {
    expect(DexReveal.brightness(0.2), 0);
    expect(DexReveal.brightness(0.55), closeTo(3, 1e-9));
    expect(DexReveal.brightness(1), closeTo(1, 1e-9));
  });
}
