#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>

#include <memory>

#include "win32_window.h"
#include "audio_capture.h"
#include "floating_widget.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  AudioCapture capture_;
  bool force_quit_ = false;
  bool listening_ = false;
  bool tray_added_ = false;
  bool floating_enabled_ = false;
  bool hidden_to_tray_ = false;
  bool minimized_ = false;
  std::unique_ptr<FloatingWidget> floating_widget_;
  std::thread decode_worker_;
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> decode_result_;
  std::vector<uint8_t> decoded_audio_;
  std::string decode_error_;
  void UpdateTray(const std::wstring& text = L"");
  void RestoreMainWindow();
  void SyncFloatingVisibility();
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
