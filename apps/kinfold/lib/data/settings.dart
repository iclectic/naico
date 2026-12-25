import 'package:flutter/foundation.dart';

import 'persistence.dart';

/// Display preferences: text size and reduced motion.
///
/// Saved on the device with the rest of the player's data. Missing or
/// unreadable values fall back to the defaults, so older installs keep
/// working unchanged.
///
/// Sounds are not a setting yet because the app makes no sounds. Add an
/// on/off switch here when the first sound is added.
class AppSettings extends ChangeNotifier {
  AppSettings({KeyValueStore? store, double? textScale, bool? reduceMotion})
    : _store = store ?? InMemoryStore() {
    _textScale = clampTextScale(
      textScale ?? double.tryParse(_store.read(_textScaleKey) ?? '') ?? 1,
    );
    _reduceMotion = reduceMotion ?? _store.read(_reduceMotionKey) == 'true';
  }

  static const _textScaleKey = 'settings.textScale';
  static const _reduceMotionKey = 'settings.reduceMotion';

  /// Text sizes offered on the Settings screen, as multiples of the
  /// standard size (100% to 200%).
  static const textScaleSteps = [1.0, 1.25, 1.5, 1.75, 2.0];

  static const minTextScale = 1.0;
  static const maxTextScale = 2.0;

  /// Keeps a scale within 100% to 200%. Larger sizes break layouts on
  /// phone screens, and smaller ones go below the 18-point minimum.
  static double clampTextScale(double scale) =>
      scale.isFinite ? scale.clamp(minTextScale, maxTextScale) : 1;

  final KeyValueStore _store;
  late double _textScale;
  late bool _reduceMotion;

  /// The player's chosen text size: 1.0 is standard, 2.0 is double.
  double get textScale => _textScale;

  /// Whether to turn off page transitions and other moving effects.
  bool get reduceMotion => _reduceMotion;

  set textScale(double value) {
    final scale = clampTextScale(value);
    if (scale == _textScale) return;
    _textScale = scale;
    safeWrite(_store, _textScaleKey, scale.toString());
    notifyListeners();
  }

  set reduceMotion(bool value) {
    if (value == _reduceMotion) return;
    _reduceMotion = value;
    safeWrite(_store, _reduceMotionKey, value.toString());
    notifyListeners();
  }

  /// Back to the standard text size with motion on, without saving: for
  /// Delete everything, once the saved values have gone, so what is shown
  /// matches what Kinfold will read when it next starts.
  void forget() {
    if (_textScale == 1 && !_reduceMotion) return;
    _textScale = 1;
    _reduceMotion = false;
    notifyListeners();
  }

  /// The text scale to use, given the phone's own text size setting.
  ///
  /// Takes the larger of the two rather than multiplying them: someone who
  /// already has large text on their phone gets at least that, and the
  /// slider in Settings still shows what they will see. Never more than
  /// 200%, so screens stay usable.
  double effectiveTextScale(double platformScale) =>
      clampTextScale(platformScale > _textScale ? platformScale : _textScale);
}
