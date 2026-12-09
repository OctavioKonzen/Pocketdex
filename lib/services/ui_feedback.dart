// lib/services/ui_feedback.dart
//
// Os sons da interface (curtinhos, como os menus dos jogos de bolso: tool/build_battle_sounds.py) e a vibração do
// celular nos momentos fortes (crítico, supereficaz, captura, evolução). Os dois podem ser desligados nas
// Configurações. Igual ao site (web-site/src/lib/uiFeedback.js).

import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'app_settings.dart';
import 'battle_sounds.dart';
import 'cry_player.dart';

class UiFeedback {
  UiFeedback._();

  static final bool _test = Platform.environment.containsKey('FLUTTER_TEST');
  static final Map<String, AudioPlayer> _players = {};

  /// ui_click (tocar num botão), ui_open (abrir a Bolsa, um menu) ou ui_tab (trocar de aba).
  static Future<void> sound(String name) async {
    if (_test || !AppSettings.instance.uiSounds) return;
    try {
      var player = _players[name];
      if (player == null) {
        player = AudioPlayer()..positionUpdater = null;
        _players[name] = player;
        await player.setAudioContext(BattleSounds.mixed);
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('database/sounds/$name.mp3'));
      }
      await player.stop();
      await player.setVolume(0.5);
      await player.resume();
    } catch (_) {
      // Sem som: o app continua.
    }
  }

  static void click() => sound('ui_click');
  static void open() => sound('ui_open');
  static void tab() => sound('ui_tab');

  /// O grito ao abrir um Pokémon (Pokédex): só as espécies (até 1025).
  static void cry(int id) {
    if (_test || !AppSettings.instance.uiSounds || id < 1 || id > 1025) return;
    CryPlayer.instance.play(id);
  }

  /// A vibração: 'light' (crítico, supereficaz), 'medium' (captura) ou 'heavy' (evolução).
  static void buzz([String strength = 'light']) {
    if (!AppSettings.instance.vibration) return;
    switch (strength) {
      case 'heavy':
        HapticFeedback.heavyImpact();
      case 'medium':
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.lightImpact();
    }
  }
}
