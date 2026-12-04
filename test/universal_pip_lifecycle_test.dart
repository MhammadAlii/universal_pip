import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_pip/universal_pip.dart';
import 'package:universal_pip/src/platform/universal_pip_platform.dart';

class _Platform extends UniversalPipPlatform {
  int entered = 0;

  @override
  Future<bool> isSystemPipSupported() async => true;

  @override
  Future<String?> getLastSystemPipError() async => null;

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
  Future<void> updateSourceRectHint(Rect? rect) async {}

  @override
  Future<bool> enterSystemPip() async {
    entered++;
    return true;
  }

  @override
  Future<bool> exitSystemPip() async => true;
}

void main() {
  Future<(_Platform, UniversalPipController)> pumpVisiblePip(
    WidgetTester tester, {
    required bool enterWhenInactive,
  }) async {
    final platform = _Platform();
    final controller = UniversalPipController(platform: platform)
      ..show(
        content: NativePipContent.videoPlayer(title: 'Demo'),
        initialBounds: const Rect.fromLTWH(16, 16, 120, 120),
      );
    await tester.pumpWidget(
      MaterialApp(
        home: UniversalPip(
          controller: controller,
          config: UniversalPipConfig(
            preRenderSystemSurfaceBeforeSystemPip: false,
            autoEnterSystemPipWhenInactive: enterWhenInactive,
          ),
          inAppBuilder: (context, state) => const SizedBox.shrink(),
          child: const SizedBox.expand(),
        ),
      ),
    );
    return (platform, controller);
  }

  Future<void> tearDownPip(
    WidgetTester tester,
    UniversalPipController controller,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  }

  testWidgets('losing focus enters system PiP when asked to', (tester) async {
    final (platform, controller) = await pumpVisiblePip(
      tester,
      enterWhenInactive: true,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();

    expect(platform.entered, 1);
    await tearDownPip(tester, controller);
  });

  testWidgets('losing focus waits for the app to be hidden otherwise', (
    tester,
  ) async {
    final (platform, controller) = await pumpVisiblePip(
      tester,
      enterWhenInactive: false,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    expect(platform.entered, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    expect(platform.entered, 1);
    await tearDownPip(tester, controller);
  });

  testWidgets('on Windows, hiding leaves the PiP to the plugin', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final (platform, controller) = await pumpVisiblePip(
      tester,
      enterWhenInactive: false,
    );

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pumpAndSettle();

    expect(platform.entered, 0);
    await tearDownPip(tester, controller);
    debugDefaultTargetPlatformOverride = null;
  });
}
