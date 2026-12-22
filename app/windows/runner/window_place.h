#ifndef RUNNER_WINDOW_PLACE_H_
#define RUNNER_WINDOW_PLACE_H_

#include <windows.h>

#include <optional>
#include <string>

// Where a window was, and how big, when it last closed, so that it opens there
// again. Each window has a file of its own in the app's folder, because the
// Beat Window is a program of its own, and both can close at the same moment.
class WindowPlace {
 public:
  // Where the window opens, from the file.
  struct Saved {
    // In screen pixels, as it was when neither maximized nor minimized.
    RECT frame;
    bool is_maximized;
  };

  explicit WindowPlace(const wchar_t* file_name);

  // Nothing if there is no file yet, or the window would no longer be on a
  // screen, as when a monitor was unplugged.
  std::optional<Saved> Read() const;

  void Save(const Saved& saved) const;

 private:
  std::wstring path_;
};

#endif  // RUNNER_WINDOW_PLACE_H_
