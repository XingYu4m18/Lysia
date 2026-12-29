#ifndef RUNNER_FLOATING_WIDGET_H_
#define RUNNER_FLOATING_WIDGET_H_

#include <windows.h>

#include <functional>
#include <optional>
#include <string>

struct FloatingCallbacks {
  std::function<void()> on_toggle_recognition;
  std::function<void()> on_restore_main;
  std::function<void()> on_hide_floating;
  std::function<void()> on_quit;
  std::function<void(int x, int y)> on_position_changed;
};

class FloatingWidget {
 public:
  explicit FloatingWidget(FloatingCallbacks callbacks);
  ~FloatingWidget();

  FloatingWidget(const FloatingWidget&) = delete;
  FloatingWidget& operator=(const FloatingWidget&) = delete;

  bool Create(HINSTANCE instance);
  void Destroy();

  void Show();
  void Hide();
  bool IsVisible() const { return visible_; }

  void SetPosition(std::optional<int> x, std::optional<int> y);
  void UpdateState(const std::string& state, const std::wstring& title,
                   const std::wstring& subtitle, bool listening);

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;
  LRESULT HandleMessage(HWND hwnd, UINT message, WPARAM wparam,
                        LPARAM lparam) noexcept;

  void Render();
  void UpdateAnimationTimer();
  void EnsurePosition();
  POINT ClampToWorkArea(int x, int y, int width, int height) const;
  double GetScaleFactor() const;
  void ShowContextMenu();

  FloatingCallbacks callbacks_;
  HWND hwnd_ = nullptr;
  HINSTANCE instance_ = nullptr;
  ULONG_PTR gdiplus_token_ = 0;

  bool visible_ = false;
  bool hovered_ = false;
  bool tracking_mouse_ = false;
  bool pointer_down_ = false;
  bool is_dragging_ = false;
  bool has_position_ = false;

  POINT drag_start_cursor_{};
  POINT drag_start_window_{};
  int pos_x_ = 0;
  int pos_y_ = 0;

  std::string state_ = "idle";
  std::wstring title_ = L"聆汐 · 待机";
  std::wstring subtitle_ = L"左键开始 · 右键菜单";
  bool listening_ = false;
  int pulse_phase_ = 0;
};

#endif  // RUNNER_FLOATING_WIDGET_H_
