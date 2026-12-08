import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_pip/universal_pip.dart';
import 'package:universal_pip/src/platform/method_channel_universal_pip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelUniversalPip();
  const methodChannel = MethodChannel('universal_pip/methods');

  final calls = <MethodCall>[];

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (methodCall) async {
          calls.add(methodCall);
          return switch (methodCall.method) {
            'isSystemPipSupported' => true,
            'getLastSystemPipError' => 'Not supported here',
            'enterSystemPip' => true,
            'exitSystemPip' => true,
            _ => null,
          };
        });
  });

  tearDown(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
  });

  test('startSystemPipDrag calls platform channel', () async {
    await platform.startSystemPipDrag();
    expect(calls.single.method, 'startSystemPipDrag');
  });

  test('isSystemPipSupported calls platform channel', () async {
    expect(await platform.isSystemPipSupported(), isTrue);
    expect(calls.single.method, 'isSystemPipSupported');
  });

  test('getLastSystemPipError calls platform channel', () async {
    expect(await platform.getLastSystemPipError(), 'Not supported here');
    expect(calls.single.method, 'getLastSystemPipError');
  });

  test('configureSystemPip sends enabled and aspect ratio', () async {
    await platform.configureSystemPip(
      enabled: true,
      aspectRatio: 16 / 9,
      androidSeamlessResize: true,
      androidAutoEnterOnUserLeave: true,
    );

    expect(calls.single.method, 'configureSystemPip');
    expect(calls.single.arguments, {
      'enabled': true,
      'aspectRatio': 16 / 9,
      'androidSeamlessResize': true,
      'androidAutoEnterOnUserLeave': true,
    });
  });

  test('setNativeContent sends iOS video player URL', () async {
    await platform.setNativeContent(
      NativePipContent.videoPlayer(
        iosVideoUrl: 'https://example.com/video.mp4',
        title: 'Demo',
      ),
    );

    expect(calls.single.method, 'setNativeContent');
    expect(calls.single.arguments, {
      'type': 'videoPlayer',
      'iosVideoUrl': 'https://example.com/video.mp4',
      'title': 'Demo',
      'subtitle': null,
      'posterUrl': null,
    });
  });

  test('setNativeContent sends iOS video call participants', () async {
    await platform.setNativeContent(
      NativePipContent.videoCall(
        cellColor: const Color(0xFF292929),
        speakingColor: const Color(0xFF7F85F5),
        participants: const [
          PipParticipant(
            id: 'remote',
            displayName: 'Remote User',
            isLocal: false,
            avatarUrl: 'https://example.com/avatar.png',
            avatarFallbackUrl: 'https://example.com/fallback.png',
            avatarFallbackText: 'Guest',
            isCameraEnabled: true,
            isSpeaking: true,
          ),
          PipParticipant(
            id: 'local',
            displayName: 'You',
            isLocal: true,
            isMuted: true,
            isCameraEnabled: false,
          ),
        ],
      ),
    );

    expect(calls.single.method, 'setNativeContent');
    expect(calls.single.arguments, {
      'type': 'videoCall',
      'backgroundColor': null,
      'fallbackBackgroundColor': null,
      'profileBackgroundColor': null,
      'cellColor': 0xFF292929,
      'speakingColor': 0xFF7F85F5,
      'iosPreferredContentSize': null,
      'iosLocalPreviewWidthRatio': null,
      'desktopControls': null,
      'participants': [
        {
          'id': 'remote',
          'displayName': 'Remote User',
          'avatarUrl': 'https://example.com/avatar.png',
          'avatarAuthToken': null,
          'avatarFallbackUrl': 'https://example.com/fallback.png',
          'avatarFallbackText': 'Guest',
          'nativeVideoTrackId': null,
          'isLocal': false,
          'isMuted': false,
          'isCameraEnabled': true,
          'isSpeaking': true,
          'isScreen': false,
        },
        {
          'id': 'local',
          'displayName': 'You',
          'avatarUrl': null,
          'avatarAuthToken': null,
          'avatarFallbackUrl': null,
          'avatarFallbackText': null,
          'nativeVideoTrackId': null,
          'isLocal': true,
          'isMuted': true,
          'isCameraEnabled': false,
          'isSpeaking': false,
          'isScreen': false,
        },
      ],
    });
  });

  test('updateSourceRectHint sends physical rect', () async {
    await platform.updateSourceRectHint(const Rect.fromLTWH(1, 2, 3, 4));

    expect(calls.single.method, 'updateSourceRectHint');
    expect((calls.single.arguments as Map<Object?, Object?>).keys, {
      'left',
      'top',
      'right',
      'bottom',
    });
  });

  group('events', () {
    const eventChannel = EventChannel('universal_pip/events');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventChannel, null);
    });

    test('modes and window buttons arrive on one channel together', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
            eventChannel,
            MockStreamHandler.inline(
              onListen: (_, sink) {
                sink.success(true);
                sink.success({'type': 'action', 'action': 'hangUp'});
                sink.success({'type': 'action', 'action': 'unknown'});
                sink.success({'type': 'debug', 'message': 'ignored'});
                sink.success({'type': 'action', 'action': 'stopPresenting'});
                sink.success(false);
                sink.endOfStream();
              },
            ),
          );
      final platform = MethodChannelUniversalPip();

      final results = await Future.wait([
        platform.systemPipModeStream.toList(),
        platform.systemPipActionStream.toList(),
      ]);

      expect(results[0], [true, false]);
      expect(results[1], [
        SystemPipAction.hangUp,
        SystemPipAction.stopPresenting,
      ]);
    });
  });

  test('setNativeContent sends the desktop window controls', () async {
    await platform.setNativeContent(
      NativePipContent.videoCall(
        participants: const [PipParticipant(id: 'remote', displayName: 'Dana')],
        desktopControls: const DesktopPipControls(
          isMuted: true,
          isCameraOn: false,
          canUseCamera: true,
          muteLabel: 'Mute',
          unmuteLabel: 'Unmute',
          cameraLabel: 'Video',
          returnLabel: 'Expand',
          minimizeLabel: 'Minimize',
          closeLabel: 'Close',
          hangUpLabel: 'Hang up',
        ),
      ),
    );

    final sent = calls.single.arguments as Map;
    expect(sent['desktopControls'], {
      'isMuted': true,
      'isCameraOn': false,
      'canUseCamera': true,
      'muteLabel': 'Mute',
      'unmuteLabel': 'Unmute',
      'cameraLabel': 'Video',
      'returnLabel': 'Expand',
      'minimizeLabel': 'Minimize',
      'closeLabel': 'Close',
      'hangUpLabel': 'Hang up',
      'stopPresentingLabel': null,
    });
  });
}
