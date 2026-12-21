#include "beat_window.h"

#include <flutter/standard_method_codec.h>

#include <variant>

BeatWindow::BeatWindow(const flutter::DartProject& project)
    : FlutterWindow(project) {}

bool BeatWindow::OnCreate() {
  if (!FlutterWindow::OnCreate()) {
    return false;
  }
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger(), "sh4downome/beat_window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const auto* always_on_top = std::get_if<bool>(call.arguments());
    if (call.method_name() == "setAlwaysOnTop" && always_on_top) {
      SetAlwaysOnTop(*always_on_top);
      result->Success();
    } else if (call.method_name() == "close") {
      // As if closed by hand. Flutter's own way to exit takes 3 seconds.
      ::PostMessage(GetHandle(), WM_CLOSE, 0, 0);
      result->Success();
    } else {
      result->NotImplemented();
    }
  });
  return true;
}

void BeatWindow::OnDestroy() {
  channel_ = nullptr;
  FlutterWindow::OnDestroy();
}

void BeatWindow::SetAlwaysOnTop(bool always_on_top) {
  ::SetWindowPos(GetHandle(), always_on_top ? HWND_TOPMOST : HWND_NOTOPMOST, 0,
                 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}
