/// The buttons of the floating call window on a desktop, and the state of
/// this user's microphone and camera they show.
class DesktopPipControls {
  const DesktopPipControls({
    required this.isMuted,
    required this.isCameraOn,
    required this.canUseCamera,
    required this.muteLabel,
    required this.unmuteLabel,
    required this.cameraLabel,
    required this.returnLabel,
    required this.minimizeLabel,
    required this.closeLabel,
    required this.hangUpLabel,
    this.stopPresentingLabel,
  });

  final bool isMuted;
  final bool isCameraOn;
  final bool canUseCamera;
  final String muteLabel;
  final String unmuteLabel;
  final String cameraLabel;
  final String returnLabel;
  final String minimizeLabel;

  /// Hides the window; the call goes on.
  final String closeLabel;
  final String hangUpLabel;

  /// Set while this user presents, which shows Stop presenting.
  final String? stopPresentingLabel;

  Map<String, Object?> toMap() => {
    'isMuted': isMuted,
    'isCameraOn': isCameraOn,
    'canUseCamera': canUseCamera,
    'muteLabel': muteLabel,
    'unmuteLabel': unmuteLabel,
    'cameraLabel': cameraLabel,
    'returnLabel': returnLabel,
    'minimizeLabel': minimizeLabel,
    'closeLabel': closeLabel,
    'hangUpLabel': hangUpLabel,
    'stopPresentingLabel': stopPresentingLabel,
  };
}
