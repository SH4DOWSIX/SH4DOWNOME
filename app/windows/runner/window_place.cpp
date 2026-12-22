#include "window_place.h"

#include <cwchar>

namespace {

// The app's folder, as app/lib/data/app_folder.dart finds it.
constexpr wchar_t kCompanyFolder[] = L"\\SH4DOWSIX";
constexpr wchar_t kAppFolder[] = L"\\SH4DOWNOME";
constexpr wchar_t kSection[] = L"Window";

// How much of the top of the window has to be on a screen, so that it can be
// grabbed and moved, in pixels.
constexpr LONG kGrabWidth = 100;
constexpr LONG kGrabHeight = 30;

// Anything larger was not written by this program.
constexpr LONG kLargestSide = 32767;

std::wstring AppFolder() {
  wchar_t app_data[MAX_PATH];
  DWORD length = ::GetEnvironmentVariableW(L"APPDATA", app_data, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    return L"";
  }
  std::wstring folder = std::wstring(app_data) + kCompanyFolder;
  ::CreateDirectoryW(folder.c_str(), nullptr);
  folder += kAppFolder;
  ::CreateDirectoryW(folder.c_str(), nullptr);
  return folder;
}

// GetPrivateProfileInt cannot read the negative positions of a monitor to the
// left of or above the main one.
std::optional<LONG> ReadNumber(const std::wstring& path, const wchar_t* key) {
  wchar_t text[16];
  ::GetPrivateProfileStringW(kSection, key, L"", text, 16, path.c_str());
  wchar_t* end = nullptr;
  long number = std::wcstol(text, &end, 10);
  if (end == text || *end != L'\0') {
    return std::nullopt;
  }
  return number;
}

void WriteNumber(const std::wstring& path, const wchar_t* key, LONG number) {
  ::WritePrivateProfileStringW(kSection, key, std::to_wstring(number).c_str(),
                               path.c_str());
}

bool CanBeGrabbed(const RECT& frame) {
  RECT top = {frame.left, frame.top, frame.right, frame.top + kGrabHeight};
  HMONITOR monitor = ::MonitorFromRect(&top, MONITOR_DEFAULTTONULL);
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  if (!monitor || !::GetMonitorInfo(monitor, &info)) {
    return false;
  }
  RECT visible;
  return ::IntersectRect(&visible, &top, &info.rcWork) &&
         visible.right - visible.left >= kGrabWidth &&
         visible.bottom - visible.top >= kGrabHeight;
}

}  // namespace

WindowPlace::WindowPlace(const wchar_t* file_name) {
  std::wstring folder = AppFolder();
  if (!folder.empty()) {
    path_ = folder + L"\\" + file_name;
  }
}

std::optional<WindowPlace::Saved> WindowPlace::Read() const {
  if (path_.empty()) {
    return std::nullopt;
  }
  auto left = ReadNumber(path_, L"Left");
  auto top = ReadNumber(path_, L"Top");
  auto width = ReadNumber(path_, L"Width");
  auto height = ReadNumber(path_, L"Height");
  auto is_maximized = ReadNumber(path_, L"Maximized");
  if (!left || !top || !width || !height || !is_maximized) {
    return std::nullopt;
  }
  if (*width <= 0 || *height <= 0 || *width > kLargestSide ||
      *height > kLargestSide) {
    return std::nullopt;
  }
  RECT frame = {*left, *top, *left + *width, *top + *height};
  if (!CanBeGrabbed(frame)) {
    return std::nullopt;
  }
  return Saved{frame, *is_maximized != 0};
}

void WindowPlace::Save(const Saved& saved) const {
  if (path_.empty()) {
    return;
  }
  const RECT& frame = saved.frame;
  WriteNumber(path_, L"Left", frame.left);
  WriteNumber(path_, L"Top", frame.top);
  WriteNumber(path_, L"Width", frame.right - frame.left);
  WriteNumber(path_, L"Height", frame.bottom - frame.top);
  WriteNumber(path_, L"Maximized", saved.is_maximized ? 1 : 0);
}
