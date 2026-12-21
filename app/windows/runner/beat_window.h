#ifndef RUNNER_BEAT_WINDOW_H_
#define RUNNER_BEAT_WINDOW_H_

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

#include "flutter_window.h"

// The Beat Window. It is the only window of its own process, because two
// Flutter windows in one process crash. See
// engine/crates/bridge/src/beat_window.rs.
class BeatWindow : public FlutterWindow {
 public:
  explicit BeatWindow(const flutter::DartProject& project);

 protected:
  bool OnCreate() override;
  void OnDestroy() override;

 private:
  void SetAlwaysOnTop(bool always_on_top);

  // The other side is app/lib/features/beat_window/follow_main_window.dart. Empty while
  // there is no window.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_BEAT_WINDOW_H_
