#include "universal_pip_plugin.h"

#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cmath>
#include <string>

namespace universal_pip {

namespace {

// The PiP window's width at 100% scale: where it opens, and its limits when
// the user resizes it.
constexpr int kWidth = 360;
constexpr int kMinWidth = 240;
constexpr int kMaxWidth = 640;
// Away from the screen's edges.
constexpr int kMargin = 16;

int Scaled(int value, HWND window) {
  const UINT dpi = ::GetDpiForWindow(window);
  return ::MulDiv(value, dpi == 0 ? 96 : dpi, 96);
}

const flutter::EncodableValue* Argument(const flutter::EncodableValue* arguments,
                                        const char* key) {
  const auto* map = std::get_if<flutter::EncodableMap>(arguments);
  if (map == nullptr) return nullptr;
  auto it = map->find(flutter::EncodableValue(key));
  return it == map->end() ? nullptr : &it->second;
}

// How many cells a video call's content shows, one above the other; zero
// without content.
int CellCount(const flutter::EncodableValue* content) {
  const auto* participants = Argument(content, "participants");
  const auto* list = participants == nullptr
                         ? nullptr
                         : std::get_if<flutter::EncodableList>(participants);
  return list == nullptr ? 0 : static_cast<int>(list->size());
}

}  // namespace

// static
void UniversalPipPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto methods =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "universal_pip/methods",
          &flutter::StandardMethodCodec::GetInstance());
  auto events =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          registrar->messenger(), "universal_pip/events",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<UniversalPipPlugin>(registrar);
  UniversalPipPlugin* plugin_pointer = plugin.get();

  methods->SetMethodCallHandler(
      [plugin_pointer](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });
  events->SetStreamHandler(
      std::make_unique<
          flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
          [plugin_pointer](
              const flutter::EncodableValue*,
              std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&&
                  sink)
              -> std::unique_ptr<
                  flutter::StreamHandlerError<flutter::EncodableValue>> {
            plugin_pointer->events_ = std::move(sink);
            return nullptr;
          },
          [plugin_pointer](const flutter::EncodableValue*)
              -> std::unique_ptr<
                  flutter::StreamHandlerError<flutter::EncodableValue>> {
            plugin_pointer->events_ = nullptr;
            return nullptr;
          }));

  registrar->AddPlugin(std::move(plugin));
}

UniversalPipPlugin::UniversalPipPlugin(
    flutter::PluginRegistrarWindows* registrar)
    : registrar_(registrar) {
  window_proc_delegate_ = registrar_->RegisterTopLevelWindowProcDelegate(
      [this](HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
        return HandleWindowMessage(window, message, wparam, lparam);
      });
}

UniversalPipPlugin::~UniversalPipPlugin() {
  registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_delegate_);
}

void UniversalPipPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

  if (method == "isSystemPipSupported") {
    result->Success(flutter::EncodableValue(true));
  } else if (method == "getLastSystemPipError") {
    result->Success();
  } else if (method == "configureSystemPip") {
    const auto* enabled = Argument(call.arguments(), "enabled");
    const bool* flag =
        enabled == nullptr ? nullptr : std::get_if<bool>(enabled);
    enabled_ = flag != nullptr && *flag;
    const auto* ratio = Argument(call.arguments(), "aspectRatio");
    if (const auto* value =
            ratio == nullptr ? nullptr : std::get_if<double>(ratio)) {
      if (*value > 0) aspect_ratio_ = *value;
    }
    // The call ended while the window was small: put it back.
    if (!enabled_ && active_) Exit();
    result->Success();
  } else if (method == "enterSystemPip") {
    result->Success(flutter::EncodableValue(enabled_ && Enter()));
  } else if (method == "exitSystemPip") {
    Exit();
    result->Success(flutter::EncodableValue(true));
  } else if (method == "startSystemPipDrag") {
    StartDrag();
    result->Success();
  } else if (method == "setNativeContent") {
    // The app draws the content itself, in its own window; its cells, at
    // 16:9 one above the other, give the window its shape.
    FitCells(CellCount(call.arguments()));
    result->Success();
  } else if (method == "updateSourceRectHint") {
    result->Success();
  } else {
    result->NotImplemented();
  }
}

HWND UniversalPipPlugin::AppWindow() const {
  if (registrar_->GetView() == nullptr) return nullptr;
  return ::GetAncestor(registrar_->GetView()->GetNativeWindow(), GA_ROOT);
}

bool UniversalPipPlugin::Enter() {
  if (active_) return true;
  HWND window = AppWindow();
  if (window == nullptr) return false;

  saved_placement_ = WINDOWPLACEMENT{};
  saved_placement_.length = sizeof(saved_placement_);
  if (!::GetWindowPlacement(window, &saved_placement_)) return false;
  saved_style_ = ::GetWindowLongPtrW(window, GWL_STYLE);
  saved_ex_style_ = ::GetWindowLongPtrW(window, GWL_EXSTYLE);

  // Out of the Dock-like states first, without taking the focus from the app
  // the user went to.
  if (::IsIconic(window) || ::IsZoomed(window)) {
    WINDOWPLACEMENT normal = saved_placement_;
    normal.showCmd = SW_SHOWNOACTIVATE;
    ::SetWindowPlacement(window, &normal);
  }

  // No title bar; edges to resize it by.
  const LONG_PTR style =
      (saved_style_ & ~static_cast<LONG_PTR>(WS_CAPTION | WS_SYSMENU |
                                             WS_MINIMIZEBOX | WS_MAXIMIZEBOX)) |
      WS_POPUP | WS_THICKFRAME;
  ::SetWindowLongPtrW(window, GWL_STYLE, style);

  MONITORINFO monitor{};
  monitor.cbSize = sizeof(monitor);
  ::GetMonitorInfoW(::MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                    &monitor);
  const RECT& work = monitor.rcWork;
  const int width = Scaled(kWidth, window);
  const int height = static_cast<int>(width / aspect_ratio_);
  const int margin = Scaled(kMargin, window);
  ::SetWindowPos(window, HWND_TOPMOST, work.right - width - margin,
                 work.bottom - height - margin, width, height,
                 SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_SHOWWINDOW);

  active_ = true;
  SendMode(true);
  return true;
}

void UniversalPipPlugin::Exit() {
  if (!active_) return;
  active_ = false;
  HWND window = AppWindow();
  if (window != nullptr) {
    ::SetWindowLongPtrW(window, GWL_STYLE, saved_style_);
    ::SetWindowLongPtrW(window, GWL_EXSTYLE, saved_ex_style_);
    ::SetWindowPos(window, HWND_NOTOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE |
                       SWP_FRAMECHANGED);
    WINDOWPLACEMENT placement = saved_placement_;
    // Minimized when it became the PiP: comes back where it was before that.
    if (placement.showCmd == SW_SHOWMINIMIZED) {
      placement.showCmd = (placement.flags & WPF_RESTORETOMAXIMIZED)
                              ? SW_SHOWMAXIMIZED
                              : SW_SHOWNORMAL;
    }
    ::SetWindowPlacement(window, &placement);
    ::SetForegroundWindow(window);
  }
  SendMode(false);
}

// Windows moves the window with the mouse until the button goes up, as if
// the user had pressed a title bar.
void UniversalPipPlugin::StartDrag() {
  HWND window = AppWindow();
  if (!active_ || window == nullptr) return;
  ::ReleaseCapture();
  ::SendMessageW(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
}

std::optional<LRESULT> UniversalPipPlugin::HandleWindowMessage(
    HWND window, UINT message, WPARAM wparam, LPARAM lparam) {
  // Minimizing during a call (the minimize button, the taskbar button,
  // Win+Down) shrinks the window into the PiP instead, as Teams does.
  // Entering once the window is minimized doesn't work: Windows is still
  // minimizing it and keeps it there.
  if (!active_) {
    if (message == WM_SYSCOMMAND && (wparam & 0xFFF0) == SC_MINIMIZE &&
        enabled_ && Enter()) {
      return 0;
    }
    return std::nullopt;
  }
  switch (message) {
    case WM_SIZING:
      KeepAspectWhileSizing(wparam, reinterpret_cast<RECT*>(lparam));
      return TRUE;
    // Windows' own ways back to the app: clicking its taskbar button
    // (which asks to minimize the window in front) and Win+Up (maximize).
    case WM_SYSCOMMAND: {
      const WPARAM command = wparam & 0xFFF0;
      if (command == SC_MINIMIZE || command == SC_MAXIMIZE) {
        Exit();
        return 0;
      }
      break;
    }
    default:
      break;
  }
  (void)window;
  return std::nullopt;
}

// The user resizes by any edge or corner: the size follows the pointer within
// the limits, at the PiP's aspect ratio, the opposite corner staying put.
void UniversalPipPlugin::KeepAspectWhileSizing(WPARAM edge,
                                               RECT* rect) const {
  HWND window = AppWindow();
  if (window == nullptr) return;
  const bool by_height = edge == WMSZ_TOP || edge == WMSZ_BOTTOM;
  int width = by_height ? static_cast<int>((rect->bottom - rect->top) *
                                           aspect_ratio_)
                        : rect->right - rect->left;
  width = (std::clamp)(width, Scaled(kMinWidth, window),
                       Scaled(kMaxWidth, window));
  const int height = static_cast<int>(width / aspect_ratio_);

  const bool from_left = edge == WMSZ_LEFT || edge == WMSZ_TOPLEFT ||
                         edge == WMSZ_BOTTOMLEFT;
  const bool from_top = edge == WMSZ_TOP || edge == WMSZ_TOPLEFT ||
                        edge == WMSZ_TOPRIGHT;
  if (from_left) {
    rect->left = rect->right - width;
  } else {
    rect->right = rect->left + width;
  }
  if (from_top) {
    rect->top = rect->bottom - height;
  } else {
    rect->bottom = rect->top + height;
  }
}

// Taller or shorter for [cells], the width kept unless the screen is too
// short, the bottom-right corner put.
void UniversalPipPlugin::FitCells(int cells) {
  if (cells <= 0) return;
  const double aspect_ratio = (16.0 / 9.0) / cells;
  if (std::abs(aspect_ratio - aspect_ratio_) < 0.001) return;
  aspect_ratio_ = aspect_ratio;
  HWND window = AppWindow();
  if (!active_ || window == nullptr) return;

  RECT rect{};
  if (!::GetWindowRect(window, &rect)) return;
  MONITORINFO monitor{};
  monitor.cbSize = sizeof(monitor);
  ::GetMonitorInfoW(::MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                    &monitor);
  const RECT& work = monitor.rcWork;
  const int width = (std::min)(
      static_cast<int>(rect.right - rect.left),
      static_cast<int>((work.bottom - work.top) * aspect_ratio_));
  const int height = static_cast<int>(width / aspect_ratio_);
  const int bottom = (std::min)(static_cast<int>(rect.bottom),
                                static_cast<int>(work.bottom));
  const int top = (std::max)(bottom - height, static_cast<int>(work.top));
  ::SetWindowPos(window, nullptr, rect.right - width, top, width, height,
                 SWP_NOZORDER | SWP_NOACTIVATE);
}

void UniversalPipPlugin::SendMode(bool active) {
  if (events_) events_->Success(flutter::EncodableValue(active));
}

}  // namespace universal_pip
