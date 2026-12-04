import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_pip/universal_pip.dart';
import 'package:universal_pip/src/platform/universal_pip_platform.dart';
import 'package:universal_pip/src/widgets/native_pip_content_surface.dart';

class _Platform extends UniversalPipPlatform {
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
  Future<bool> enterSystemPip() async => true;

  @override
  Future<bool> exitSystemPip() async => true;
}

void main() {
  for (final (platform, shows) in [
    (TargetPlatform.windows, true),
    (TargetPlatform.macOS, false),
  ]) {
    testWidgets(
      'in system PiP, ${platform.name} ${shows ? 'draws' : "doesn't draw"} '
      'the PiP content in the app window',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final controller = UniversalPipController(platform: _Platform());
        controller.show(
          content: NativePipContent.videoCall(participants: const []),
          initialBounds: const Rect.fromLTWH(16, 16, 160, 90),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: UniversalPip(
              controller: controller,
              inAppBuilder: (context, state) => const Text('in-app'),
              nativeSurfaceBuilder: (context, state, content) =>
                  const Text('system surface'),
              child: const SizedBox.expand(),
            ),
          ),
        );
        await controller.enterSystemPip(
          aspectRatio: 16 / 9,
          preRenderSystemSurface: false,
        );
        await tester.pump();

        expect(controller.state.isSystemPipActive, isTrue);
        expect(
          find.text('system surface'),
          shows ? findsOneWidget : findsNothing,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  testWidgets('on Windows, coming back to the front keeps the PiP', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = UniversalPipController(platform: _Platform());
    controller.show(
      content: NativePipContent.videoCall(participants: const []),
      initialBounds: const Rect.fromLTWH(16, 16, 160, 90),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: UniversalPip(
          controller: controller,
          inAppBuilder: (context, state) => const Text('in-app'),
          nativeSurfaceBuilder: (context, state, content) =>
              const Text('system surface'),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await controller.enterSystemPip(
      aspectRatio: 16 / 9,
      preRenderSystemSurface: false,
    );
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(controller.state.isSystemPipActive, isTrue);
    expect(find.text('system surface'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('non-web in-app PiP uses the platform-neutral builder', (
    tester,
  ) async {
    final controller = UniversalPipController();
    controller.show(
      content: NativePipContent.videoPlayer(title: 'Demo'),
      initialBounds: const Rect.fromLTWH(16, 16, 120, 120),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: UniversalPip(
          controller: controller,
          inAppBuilder: (context, state) => const Text('in-app'),
          webInAppBuilder: (context, state) => const Text('web in-app'),
          child: const SizedBox.expand(),
        ),
      ),
    );

    expect(find.text('in-app'), findsOneWidget);
    expect(find.text('web in-app'), findsNothing);

    controller.dispose();
  });

  testWidgets('video-call avatar uses configured fallback text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NativePipContentSurface(
          content: NativePipContent.videoCall(
            participants: const [
              PipParticipant(
                id: 'remote',
                displayName: 'Remote User',
                avatarFallbackText: 'Guest',
                isCameraEnabled: false,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Guest'), findsOneWidget);
  });
}
