import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocket_dex/i18n/i18n.dart';
import 'package:pocket_dex/screens/factory_panels.dart';
import 'package:pocket_dex/screens/turn_battle_screen.dart';
import 'package:pocket_dex/services/app_settings.dart';
import 'package:pocket_dex/services/factory_run.dart';
import 'package:pocket_dex/widgets/pokemon_sprite.dart';

// A passagem Poké Ball do Pokélike para a batalha: quando a bola some, a batalha continua a mesma
// (antes a tela era remontada, a batalha começava de novo por baixo e quebrava no meio da luta).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({'pocketdex-language': 'pt'});
  setUpAll(() async {
    await I18n.load();
    await AppSettings.instance.load();
    await SpriteBoxes.load();
  });

  testWidgets('a batalha não é remontada quando a Poké Ball abre e some', (tester) async {
    TurnBattleScreen.ballZoomInTests = true;
    addTearDown(() => TurnBattleScreen.ballZoomInTests = false);
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final run = await tester.runAsync(() async {
      final data = FactoryData.parse(jsonDecode(File('assets/database/factory.json').readAsStringSync()) as Map<String, dynamic>);
      var seed = 9;
      double rand() {
        final (v, s) = FactoryRun.nextRandom(seed);
        seed = s;
        return v;
      }
      final run = FactoryRun.startRun(FactoryRun.empty(), data, 1, 42)!;
      final team = [for (var k = 0; k < 3; k++) FactoryRun.newMon(1 + (rand() * 1000).floor(), 12, rand)];
      final enc = FactoryRun.encounterFor(data, 3, rand, null, false, {'kind': 'trainer', 'biome': 'grass'});
      return {...run, 'team': team, 'floor': 3, 'encounter': {...enc, 'kind': 'trainer'}};
    });
    await tester.pumpWidget(const MaterialApp(home: TurnBattleScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.textContaining('Pokelike').first);
    await tester.pump();
    await tester.tap(find.textContaining('Pokelike').first);
    for (var i = 0; i < 30 && (find.byType(FactoryHub).evaluate().isEmpty || tester.widget<FactoryHub>(find.byType(FactoryHub)).busy); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    tester.widget<FactoryHub>(find.byType(FactoryHub)).onContinue();
    for (var i = 0; i < 10 && find.byType(FactoryScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final screen = tester.widget<FactoryScreen>(find.byType(FactoryScreen));
    // Começa a batalha do andar (como tocar no evento do mapa): a bola fecha, a batalha monta, a bola abre.
    final going = screen.onBattle(run!);
    for (var i = 0; i < 40 && find.byType(BattleView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() => going);
    expect(find.byType(BattleView), findsOneWidget);
    final before = tester.element(find.byType(BattleView));
    final state = tester.state(find.byType(BattleView));
    // A bola abre e some.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(BattleView), findsOneWidget);
    expect(identical(tester.element(find.byType(BattleView)), before), isTrue);
    expect(identical(tester.state(find.byType(BattleView)), state), isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
