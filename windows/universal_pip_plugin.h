#ifndef FLUTTER_PLUGIN_UNIVERSAL_PIP_PLUGIN_H_
#define FLUTTER_PLUGIN_UNIVERSAL_PIP_PLUGIN_H_

// Must come before the other Windows headers.
#include <windows.h>

#include <string>

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
// After the headers above: it uses std::string and EncodableValue without
// including them.
#include <flutter/event_sink.h>

#include <memory>
#include <optional>

namespace universal_pip {

// The system PiP on Windows: the app's own window becomes a small window
// above the others, in a corner of its screen, and the app draws the PiP
// content in it, as Android does. Exiting puts the window back as it was.
class UniversalPipPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit UniversalPipPlugin(flutter::PluginRegistrarWindows* registrar);
  ~UniversalPipPlugin() override;

  UniversalPipPlugin(const UniversalPipPlugin&) = delete;
  UniversalPipPlugin& operator=(const UniversalPipPlugin&) = delete;

 private:
  flutter::PluginRegistrarWindows* registrar_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> events_;
  int window_proc_delegate_ = 0;

  bool enabled_ = false;
  double aspect_ratio_ = 16.0 / 9.0;
  bool active_ = false;

  // The window as it was before entering, to put it back on exit.
  WINDOWPLACEMENT saved_placement_{};
  LONG_PTR saved_style_ = 0;
  LONG_PTR saved_ex_style_ = 0;

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::optional<LRESULT> HandleWindowMessage(HWND window, UINT message,
                                             WPARAM wparam, LPARAM lparam);

  HWND AppWindow() const;
  bool Enter();
  void Exit();
  void StartDrag();
  void KeepAspectWhileSizing(WPARAM edge, RECT* rect) const;
  void FitCells(int cells);
  void SendMode(bool active);
};

}  // namespace universal_pip

#endif  // FLUTTER_PLUGIN_UNIVERSAL_PIP_PLUGIN_H_
