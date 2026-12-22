#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <memory>

#include "beat_window.h"
#include "flutter_window.h"
#include "utils.h"

namespace {

// How the main window starts the Beat Window. Also known to
// engine/crates/bridge/src/beat_window.rs.
constexpr char kBeatWindowOption[] = "--beat-window";

// OBS finds the Beat Window by this title and class name, so changing them
// breaks people's scenes.
constexpr wchar_t kBeatWindowTitle[] = L"SH4DOWNOME Beat Window";
constexpr wchar_t kBeatWindowClass[] = L"SH4DOWNOME_BEAT_WINDOW";

std::unique_ptr<Win32Window> OpenMainWindow(flutter::DartProject& project) {
  auto window = std::make_unique<FlutterWindow>(project);
  window->RememberPlaceIn(L"main-window.ini");
  bool is_open = window->Create(L"SH4DOWNOME", Win32Window::Point(10, 10),
                                Win32Window::Size(1180, 800));
  // app/test/features/player/fitting_test.dart checks that everything fits.
  window->SetMinimumSize(Win32Window::Size(380, 560));
  return is_open ? std::move(window) : nullptr;
}

std::unique_ptr<Win32Window> OpenBeatWindow(flutter::DartProject& project) {
  // In app/lib/main.dart.
  project.set_dart_entrypoint("beatWindowMain");
  Win32Window::SetClassName(kBeatWindowClass);
  auto window = std::make_unique<BeatWindow>(project);
  window->RememberPlaceIn(L"beat-window.ini");
  // Just right of where the main window opens, in the shape of the design.
  bool is_open = window->Create(kBeatWindowTitle, Win32Window::Point(1200, 10),
                                Win32Window::Size(420, 680));
  return is_open ? std::move(window) : nullptr;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  bool is_beat_window =
      std::find(command_line_arguments.begin(), command_line_arguments.end(),
                kBeatWindowOption) != command_line_arguments.end();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  std::unique_ptr<Win32Window> window =
      is_beat_window ? OpenBeatWindow(project) : OpenMainWindow(project);
  if (!window) {
    return EXIT_FAILURE;
  }
  window->SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  window = nullptr;
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
