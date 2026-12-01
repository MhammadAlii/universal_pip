/// A button pressed on a system PiP window that has its own buttons: the
/// floating call window on macOS.
enum SystemPipAction {
  returnToCall,
  hangUp,
  stopPresenting,
  toggleMute,
  toggleCamera,

  /// The window was closed; the call goes on.
  close,
}
