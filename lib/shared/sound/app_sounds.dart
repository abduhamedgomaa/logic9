import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Small sound facade for UI feedback.
///
/// It is intentionally permissive: audio failures (missing plugin in tests,
/// unsupported platform) are swallowed so gameplay never depends on sound.
class AppSounds {
  AppSounds._();

  static AppSounds instance = AppSounds._();

  static const String pressAsset =
      'sounds/ui-soft-button-press-brukowskij-soft-button-gentle-ui-press-5-3-0m00s.mp3';
  static const String completeAsset =
      'sounds/digital-alert-triple-bell-bosnow-2-2-00-00.mp3';
  static const String inputAsset =
      'sounds/notification-clicking-joshua-chivers-1-1-00-00.mp3';
  static const String boxCompleteAsset =
      'sounds/mixkit-arcade-game-jump-coin-216.wav';

  bool enabled = true;

  void playPress() => _safePlay(pressAsset);

  void playComplete() => _safePlay(completeAsset);

  /// Softer click used for in-puzzle interactions (cell select / number input).
  void playInput() => _safePlay(inputAsset);

  /// Played when a 3x3 box is completed.
  void playBoxComplete() => _safePlay(boxCompleteAsset);

  /// Wraps [action] so the press sound plays before it runs.
  static VoidCallback? pressed(VoidCallback? action) {
    if (action == null) {
      return null;
    }
    return () {
      instance.playPress();
      action();
    };
  }

  void _safePlay(String asset) {
    try {
      _play(asset).catchError((Object _) {});
    } catch (_) {
      // Sound is optional feedback; never block UI or gameplay.
    }
  }

  Future<void> _play(String asset) async {
    if (!enabled) {
      return;
    }
    try {
      final player = AudioPlayer();
      await player.play(AssetSource(asset));
      player.onPlayerComplete.listen((_) {
        player.dispose().catchError((Object _) {});
      });
    } catch (_) {
      // Sound is optional feedback; never block UI or gameplay.
    }
  }

  @visibleForTesting
  static void resetForTest() {
    instance = AppSounds._();
  }
}
