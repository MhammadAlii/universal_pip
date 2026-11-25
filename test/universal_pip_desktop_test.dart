import 'package:flutter_test/flutter_test.dart';
import 'package:universal_pip/universal_pip.dart';

void main() {
  test('desktop has no system PiP, so the in-app PiP is used', () async {
    final platform = UniversalPipDesktop();

    expect(await platform.isSystemPipSupported(), isFalse);
    expect(await platform.enterSystemPip(), isFalse);
    expect(await platform.systemPipModeStream.isEmpty, isTrue);
  });

  test('entering system PiP on desktop keeps the in-app PiP', () async {
    final controller = UniversalPipController(platform: UniversalPipDesktop());
    addTearDown(controller.dispose);

    controller.show();
    final entered = await controller.enterSystemPip(aspectRatio: 16 / 9);

    expect(entered, isFalse);
    expect(controller.state.mode, UniversalPipMode.inApp);
    expect(controller.state.isSystemPipActive, isFalse);
  });
}
