import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/screens/turn_battle_screen.dart';

// O clima no chão da batalha: o mesmo sorteio do site (groundHash em web-site/src/lib/weatherGround.js).
void main() {
  test('o sorteio do chão é igual ao do site', () {
    expect(groundHash(3, 5), closeTo(0.8102571997769701, 1e-6));
    expect(groundHash(12, 7), closeTo(0.09987501400792098, 1e-6));
    expect(groundHash(0, 0), 0);
  });
}
