import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/widgets/pikachu_loading_indicator.dart';
import 'package:pocket_dex/widgets/pokemon_sprite.dart';

// O brilho do shiny em todo lugar (Pokédex, time, PC), menos na batalha. Igual ao site (PokeIcon, ShinySparkle).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(SpriteBoxes.load);
  testWidgets('o shiny brilha; o normal e o da batalha, não', (tester) async {
    Future<void> show(Widget w) => tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Center(child: SizedBox(width: 96, height: 96, child: w))));
    await show(const PokemonSprite(25, shiny: true, lite: true));
    expect(find.byKey(const ValueKey('shiny-sparkle')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await show(const PokemonSprite(25, lite: true));
    expect(find.byKey(const ValueKey('shiny-sparkle')), findsNothing);
    await show(const PokemonSprite(25, shiny: true, lite: true, battle: true));
    expect(find.byKey(const ValueKey('shiny-sparkle')), findsNothing);
  });

  testWidgets('carregando: o Pikachu correndo e o texto (pequeno, só ele, sem passar da caixa)', (tester) async {
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: Center(child: SizedBox(width: 300, height: 200, child: PikachuLoadingIndicator()))));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('loader')), findsOneWidget);
    expect(find.textContaining('Carregando'), findsOneWidget);
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: Center(child: SizedBox(width: 40, height: 40, child: PikachuLoadingIndicator(size: 40)))));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.textContaining('Carregando'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
