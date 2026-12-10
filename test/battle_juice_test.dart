import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_dex/widgets/achievement_toast.dart';
import 'package:pocket_dex/widgets/battle_juice.dart';

void main() {
  test('HP em degraus: a curva anda em 16 pulos', () {
    const c = StepCurve(16);
    expect(c.transform(0.03), 0);
    expect(c.transform(0.07), 1 / 16);
    expect(c.transform(0.5), 0.5);
    expect(c.transform(1), 1);
  });

  test('golpe errou: o alvo pula de lado e volta (igual aos keyframes do site)', () {
    expect(dodgeShift(0), 0);
    expect(dodgeShift(0.1), closeTo(0.5, 1e-9));
    expect(dodgeShift(0.3), 1);
    expect(dodgeShift(0.65), closeTo(10 / 24, 1e-9));
    expect(dodgeShift(0.9), 0);
  });

  test('treinador reagindo: bravo ao perder um (com outro), contente no supereficaz dele', () {
    expect(trainerMood('faint', 1, null, coach: true, foeLeft: 2), 'angry');
    expect(trainerMood('faint', 1, null, coach: true, foeLeft: 0), isNull);
    expect(trainerMood('faint', 0, null, coach: true, foeLeft: 2), isNull);
    expect(trainerMood('hp', 0, 'super', coach: true), 'happy');
    expect(trainerMood('hp', 1, 'super', coach: true), isNull);
    expect(trainerMood('hp', 0, 'super', coach: false), isNull);
    expect(trainerMood('hp', 0, 'super', coach: true, talking: true), isNull);
    // Os balões iguais aos do site.
    expect(emotePixels('angry'), hasLength(16));
    expect(emotePixels('happy'), hasLength(20));
    expect(emotePixels('angry').first, (1, 0));
  });

  test('último Pokémon do chefe', () {
    expect(isLastStand(boss: true, teamSize: 3, othersAlive: 0), isTrue);
    expect(isLastStand(boss: false, teamSize: 3, othersAlive: 0), isFalse);
    expect(isLastStand(boss: true, teamSize: 1, othersAlive: 0), isFalse);
    expect(isLastStand(boss: true, teamSize: 3, othersAlive: 1), isFalse);
    expect(lastStandSpeed, 1.12);
  });

  test('Mega e Tera em pixel: os mesmos números do site', () {
    expect(morphPixels('mega', 0), hasLength(12));
    final first = morphPixels('mega', 0).first;
    expect((first.$1, first.$2, first.$3, first.$4, first.$5), (102, 56, 4, const Color(0xFFEF4444), 1.0));
    expect(morphPixels('mega', 0.3), hasLength(145));
    expect(morphPixels('mega', 0.3).first.$1, 79);
    expect(morphPixels('mega', 0.6), isEmpty);
    expect(morphPixels('tera', 0.1), hasLength(78));
    expect(morphPixels('tera', 0.1).first.$1, 50);
    expect(morphPixels('tera', 0.1).first.$2, 16);
    expect(morphPixels('tera', 0.7), hasLength(26));
    expect(morphPixels('tera', 0.97), isEmpty);
    expect(morphPixels('dmax', 0.3), isEmpty);
  });

  test('pop-up de conquista: só as novas, em degraus', () {
    expect(freshUnlocks(null, ['first']), isEmpty);
    expect(freshUnlocks(['first'], ['first', 'streak']), ['streak']);
    expect(freshUnlocks([], ['a', 'b', 'c', 'd']), isEmpty);
    expect(unlockedIds(stats: {'correct': 1}), contains('first'));
    expect(achievementInfo('first')?.title, 'Primeiro acerto');
    expect(achievementInfo('nada'), isNull);
    expect([0, 80, 160, 240].map(toastDrop), [0.25, 0.5, 0.75, 1]);
    expect(toastDrop(1500), 1);
    expect(toastDrop(toastMs - 320), 0.75);
    expect(toastDrop(toastMs - 1), 0);
  });

  testWidgets('o balão de emoção e a borda do último Pokémon aparecem', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [Emote(mood: 'angry', size: 30), SizedBox(width: 200, height: 100, child: LastStandBorder(width: 3, blink: false))]),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trainer-emote-angry')), findsOneWidget);
    expect(find.byKey(const ValueKey('last-stand')), findsOneWidget);
  });
}
