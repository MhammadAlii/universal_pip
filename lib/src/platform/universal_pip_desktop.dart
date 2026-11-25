import 'dart:ui';

import '../models/native_pip_content.dart';
import 'universal_pip_platform.dart';

/// macOS, Windows and Linux: no system picture-in-picture, so the call stays
/// in the in-app PiP, which is drawn by Flutter and needs no native side.
class UniversalPipDesktop extends UniversalPipPlatform {
  UniversalPipDesktop();

  static void registerWith() {
    UniversalPipPlatform.instance = UniversalPipDesktop();
  }

  @override
  Future<bool> isSystemPipSupported() async => false;

  @override
  Future<String?> getLastSystemPipError() async =>
      'System Picture-in-Picture is not available on desktop; '
      'the in-app PiP is used instead.';

  @override
  Future<void> configureSystemPip({
    required bool enabled,
    double? aspectRatio,
    bool? androidSeamlessResize,
    bool? androidAutoEnterOnUserLeave,
  }) async {}

  @override
  Future<void> setNativeContent(NativePipContent? content) async {}

  @override
  Future<bool> enterSystemPip() async => false;

  @override
  Future<bool> exitSystemPip() async => true;

  @override
  Future<void> updateSourceRectHint(Rect? rect) async {}
}
