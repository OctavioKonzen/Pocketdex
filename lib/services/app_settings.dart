// lib/services/app_settings.dart
//
// Preferências deste aparelho (não vão para a conta): tema de Pokémon, tamanho do texto e
// animações da Pokébola (ao abrir um Pokémon e girando no fundo). As mesmas do site. O tema fica em
// UserData (vai para a conta) e o idioma em lib/i18n/i18n.dart.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'daily_pokemon.dart';
import 'user_data.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const _textKey = 'settings_text_size';
  static const _pokeballKey = 'settings_pokeball_animation';
  static const _backgroundKey = 'settings_background_pokeball';
  static const _animatedSpritesKey = 'settings_animated_sprites';
  static const _battleSoundsKey = 'settings_battle_sounds';
  static const _textSpeedKey = 'settings_text_speed';
  static const _battleAnimsKey = 'settings_battle_anims';
  static const _battleMusicKey = 'settings_battle_music';
  static const _musicVolumeKey = 'settings_music_volume';
  static const _battleStyleKey = 'settings_battle_style';
  static const _amieKey = 'settings_amie_test';
  static const _uiSoundsKey = 'settings_ui_sounds';
  static const _vibrationKey = 'settings_vibration';

  /// Os sprites se mexem ou ficam parados: (chave, nome).
  static const spriteMotions = [('on', 'Animados'), ('off', 'Parados')];

  /// Tamanhos do texto: (chave, nome, escala).
  static const textSizes = [('normal', 'Normal', 1.0), ('large', 'Grande', 1.125), ('larger', 'Maior', 1.25)];

  String textSize = 'normal';
  bool pokeballAnimation = true;
  /// Pokébola girando no fundo das telas.
  bool backgroundAnimation = true;

  /// Sprites animados em todo o app (vêm dentro do app,
  /// lib/services/animated_sprites.dart).
  bool animatedSprites = true;

  /// Sons da batalha (golpes, Poké Ball...) e a música (battle_sounds.dart).
  bool battleSounds = true;

  /// A velocidade do texto da batalha (como nos jogos): 'slow', 'normal' ou 'fast'. Igual ao site.
  String textSpeed = 'normal';

  /// As animações dos golpes e das cenas (câmera, efeitos); desligadas, a batalha anda mais rápido. Igual ao site.
  bool battleAnims = true;

  /// Os sons da interface (tocar nos botões, abrir a Bolsa, trocar de aba e o grito ao abrir um Pokémon). Igual ao site.
  bool uiSounds = true;

  /// O celular vibra no crítico, no supereficaz, na captura e na evolução. Igual ao site.
  bool vibration = true;

  /// Quanto o texto fica na tela (multiplica a espera de cada fala).
  double get textFactor => textSpeed == 'slow' ? 1.6 : textSpeed == 'fast' ? 0.55 : 1.0;
  bool battleMusic = true;

  /// Volume da música (0 a 1; 0,5 é o volume de sempre). Igual ao site.
  double musicVolume = 0.5;

  /// Contra o computador: 'shift' (pergunta se quer trocar quando o do adversário
  /// desmaia) ou 'set' (como no competitivo, sem a pergunta). Igual ao site.
  String battleStyle = 'shift';

  /// Pokémon-Amie (em teste): acariciar e dar Poké Puff ao Pokémon no Pokelike (TIME > OPÇÕES). Desligado de início. Igual ao site.
  bool amieTest = false;

  /// Tema de Pokémon (0: o padrão). O app fica na cor dele e o desenho dele
  /// aparece no fundo no lugar da Pokébola (widgets/pokeball_background.dart).
  /// Fica na conta (UserData 'themePokemon'): vale no app e no site.
  int get themePokemon => (UserData.instance['themePokemon'] as num?)?.toInt() ?? 0;

  /// O tema "Pokémon do dia" (themePokemon −1): troca sozinho todo dia. Igual ao site.
  static const dailyTheme = -1;

  /// O Pokémon do tema escolhido (o do dia, se for o tema do dia).
  int get themeId => themePokemon == dailyTheme ? DailyPokemon.today : themePokemon;

  /// Cor do tema de cada Pokémon (assets/database/theme_colors.json, feito
  /// por tool/build_theme_colors.py).
  static Map<String, Color> _themeColors = const {};

  /// A versão shiny do tema: liberada ao capturar o Pokémon shiny no Pokelike.
  bool get themeShiny => UserData.instance['themeShiny'] == true && shinyUnlocked(themeId);
  static bool shinyUnlocked(int id) =>
      ((((UserData.instance['league'] as Map?)?['factory'] as Map?)?['shinies'] as List?) ?? const []).any((x) => (x as num).toInt() == id);
  void setThemeShiny(bool on) => UserData.instance.update({'themeShiny': on});

  /// O fundo de campeão: liberado ao entrar no Hall da Fama (traços e brilho dourados). Igual ao site.
  static bool get championUnlocked => (((UserData.instance['league'] as Map?)?['hall'] as List?) ?? const []).isNotEmpty;
  bool get themeChampion => UserData.instance['themeChampion'] == true && championUnlocked;
  void setThemeChampion(bool on) => UserData.instance.update({'themeChampion': on});
  static const championGold = Color(0xFFF5C518);

  /// A cor do Pokémon do tema; null no padrão.
  Color? get themeAccent => themeId == 0 ? null : themeColorOf(themeId, shiny: themeShiny);

  static Color? themeColorOf(int id, {bool shiny = false}) => (shiny ? _themeColors['s$id'] : null) ?? _themeColors['$id'];

  double get textScale => textSizes.firstWhere((t) => t.$1 == textSize, orElse: () => textSizes.first).$3;

  Future<void> load() async {
    // O tema de Pokémon vem da conta: quando ele muda (aqui ou no site), o app redesenha.
    var lastTheme = (themePokemon, themeShiny, themeChampion);
    UserData.instance.addListener(() {
      if ((themePokemon, themeShiny, themeChampion) == lastTheme) return;
      lastTheme = (themePokemon, themeShiny, themeChampion);
      notifyListeners();
    });
    try {
      final json = jsonDecode(await rootBundle.loadString('assets/database/theme_colors.json')) as Map<String, dynamic>;
      _themeColors = {for (final e in json.entries) e.key: Color(0xFF000000 | int.parse((e.value as String).substring(1), radix: 16))};
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      textSize = prefs.getString(_textKey) ?? 'normal';
      pokeballAnimation = prefs.getBool(_pokeballKey) ?? true;
      backgroundAnimation = prefs.getBool(_backgroundKey) ?? true;
      animatedSprites = prefs.getBool(_animatedSpritesKey) ?? true;
      battleSounds = prefs.getBool(_battleSoundsKey) ?? true;
      textSpeed = prefs.getString(_textSpeedKey) ?? 'normal';
      battleAnims = prefs.getBool(_battleAnimsKey) ?? true;
      battleMusic = prefs.getBool(_battleMusicKey) ?? true;
      musicVolume = (prefs.getDouble(_musicVolumeKey) ?? 0.5).clamp(0.0, 1.0);
      battleStyle = prefs.getString(_battleStyleKey) ?? 'shift';
      amieTest = prefs.getBool(_amieKey) ?? false;
      uiSounds = prefs.getBool(_uiSoundsKey) ?? true;
      vibration = prefs.getBool(_vibrationKey) ?? true;
    } catch (_) {}
  }

  void setThemePokemon(int id) => UserData.instance.update({'themePokemon': id, 'themeShiny': false});

  Future<void> setTextSize(String value) async {
    textSize = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_textKey, value);
    } catch (_) {}
  }

  Future<void> setPokeballAnimation(bool value) async {
    pokeballAnimation = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_pokeballKey, value);
    } catch (_) {}
  }

  Future<void> setBackgroundAnimation(bool value) async {
    backgroundAnimation = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_backgroundKey, value);
    } catch (_) {}
  }

  Future<void> setAnimatedSprites(bool value) async {
    animatedSprites = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_animatedSpritesKey, value);
    } catch (_) {}
  }

  Future<void> setBattleSounds(bool value) async {
    battleSounds = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_battleSoundsKey, value);
    } catch (_) {}
  }

  Future<void> setBattleMusic(bool value) async {
    battleMusic = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_battleMusicKey, value);
    } catch (_) {}
  }

  /// Arrastando o controle: [save] false só muda o volume; ao soltar, salva.
  Future<void> setMusicVolume(double value, {bool save = true}) async {
    musicVolume = value.clamp(0.0, 1.0);
    notifyListeners();
    if (!save) return;
    try {
      await (await SharedPreferences.getInstance()).setDouble(_musicVolumeKey, musicVolume);
    } catch (_) {}
  }

  Future<void> setTextSpeed(String value) async {
    textSpeed = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_textSpeedKey, value);
    } catch (_) {}
  }

  Future<void> setBattleAnims(bool value) async {
    battleAnims = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_battleAnimsKey, value);
    } catch (_) {}
  }

  Future<void> setUiSounds(bool value) async {
    uiSounds = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_uiSoundsKey, value);
    } catch (_) {}
  }

  Future<void> setVibration(bool value) async {
    vibration = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_vibrationKey, value);
    } catch (_) {}
  }

  Future<void> setAmieTest(bool value) async {
    amieTest = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_amieKey, value);
    } catch (_) {}
  }

  Future<void> setBattleStyle(String value) async {
    battleStyle = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_battleStyleKey, value);
    } catch (_) {}
  }
}
