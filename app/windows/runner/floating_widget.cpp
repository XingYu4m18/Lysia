#include "floating_widget.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>

using std::max;
using std::min;
#include <objidl.h>
#include <gdiplus.h>

namespace {
constexpr wchar_t kFloatingClassName[] = L"LYSIA_FLOATING_WIDGET";
constexpr UINT_PTR kPulseTimerId = 1;
constexpr UINT kPulseIntervalMs = 80;
constexpr int kLogicalWidth = 198;
constexpr int kLogicalHeight = 48;
constexpr int kShadowMargin = 6;
constexpr int kDefaultEdgeMargin = 24;

constexpr UINT kMenuRestore = 1;
constexpr UINT kMenuToggle = 2;
constexpr UINT kMenuHide = 3;
constexpr UINT kMenuQuit = 4;

bool g_class_registered = false;

void AddRoundRectPath(Gdiplus::GraphicsPath& path, Gdiplus::RectF rect,
                      float radius) {
  const float max_r = min(rect.Width, rect.Height) * 0.5f;
  const float r = min(radius, max_r);
  const float d = r * 2.0f;
  path.Reset();
  path.AddArc(rect.X, rect.Y, d, d, 180.0f, 90.0f);
  path.AddArc(rect.X + rect.Width - d, rect.Y, d, d, 270.0f, 90.0f);
  path.AddArc(rect.X + rect.Width - d, rect.Y + rect.Height - d, d, d, 0.0f,
              90.0f);
  path.AddArc(rect.X, rect.Y + rect.Height - d, d, d, 90.0f, 90.0f);
  path.CloseFigure();
}

void DrawMusicNoteGlyph(Gdiplus::Graphics& graphics, float cx, float cy,
                        float s, const Gdiplus::Color& color) {
  Gdiplus::SolidBrush brush(color);
  Gdiplus::Pen pen(color, max(1.3f, 1.5f * s));
  pen.SetStartCap(Gdiplus::LineCapRound);
  pen.SetEndCap(Gdiplus::LineCapRound);
  pen.SetLineJoin(Gdiplus::LineJoinRound);

  // Two tiny note heads + stems + slanted beam (zero font dependency).
  graphics.FillEllipse(&brush, cx - 4.7f * s, cy + 1.4f * s, 4.2f * s,
                       3.2f * s);
  graphics.FillEllipse(&brush, cx + 1.1f * s, cy + 0.2f * s, 4.2f * s,
                       3.2f * s);
  graphics.DrawLine(&pen, cx - 1.1f * s, cy + 2.6f * s, cx - 1.1f * s,
                    cy - 3.6f * s);
  graphics.DrawLine(&pen, cx + 4.7f * s, cy + 1.4f * s, cx + 4.7f * s,
                    cy - 4.9f * s);
  graphics.DrawLine(&pen, cx - 1.1f * s, cy - 3.6f * s, cx + 4.7f * s,
                    cy - 4.9f * s);
}

UINT WindowDpi(HWND hwnd) {
  using GetDpiForWindowFn = UINT(WINAPI*)(HWND);
  static auto fn = reinterpret_cast<GetDpiForWindowFn>(
      GetProcAddress(GetModuleHandleW(L"user32.dll"), "GetDpiForWindow"));
  if (fn && hwnd) {
    UINT dpi = fn(hwnd);
    if (dpi > 0) return dpi;
  }
  HDC dc = GetDC(nullptr);
  UINT dpi = dc ? static_cast<UINT>(GetDeviceCaps(dc, LOGPIXELSX)) : 96;
  if (dc) ReleaseDC(nullptr, dc);
  return dpi > 0 ? dpi : 96;
}
}  // namespace

FloatingWidget::FloatingWidget(FloatingCallbacks callbacks)
    : callbacks_(std::move(callbacks)) {}

FloatingWidget::~FloatingWidget() { Destroy(); }

bool FloatingWidget::Create(HINSTANCE instance) {
  if (hwnd_) return true;
  instance_ = instance;

  if (gdiplus_token_ == 0) {
    Gdiplus::GdiplusStartupInput input;
    if (Gdiplus::GdiplusStartup(&gdiplus_token_, &input, nullptr) !=
        Gdiplus::Ok) {
      gdiplus_token_ = 0;
      return false;
    }
  }

  if (!g_class_registered) {
    WNDCLASSEXW wc{};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = FloatingWidget::WndProc;
    wc.hInstance = instance_;
    wc.hCursor = LoadCursorW(nullptr, IDC_HAND);
    wc.lpszClassName = kFloatingClassName;
    if (!RegisterClassExW(&wc)) {
      DWORD err = GetLastError();
      if (err != ERROR_CLASS_ALREADY_EXISTS) return false;
    }
    g_class_registered = true;
  }

  hwnd_ = CreateWindowExW(
      WS_EX_LAYERED | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
      kFloatingClassName, L"聆汐悬浮窗", WS_POPUP, 0, 0,
      kLogicalWidth + kShadowMargin * 2, kLogicalHeight + kShadowMargin * 2,
      nullptr, nullptr, instance_, this);
  if (!hwnd_) return false;

  EnsurePosition();
  Render();
  return true;
}

void FloatingWidget::Destroy() {
  visible_ = false;
  if (hwnd_) {
    KillTimer(hwnd_, kPulseTimerId);
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
  if (gdiplus_token_ != 0) {
    Gdiplus::GdiplusShutdown(gdiplus_token_);
    gdiplus_token_ = 0;
  }
}

void FloatingWidget::Show() {
  if (!hwnd_) return;
  EnsurePosition();
  const double scale = GetScaleFactor();
  const int w = static_cast<int>(std::lround((kLogicalWidth + kShadowMargin * 2) * scale));
  const int h = static_cast<int>(std::lround((kLogicalHeight + kShadowMargin * 2) * scale));
  POINT clamped = ClampToWorkArea(pos_x_, pos_y_, w, h);
  pos_x_ = clamped.x;
  pos_y_ = clamped.y;
  SetWindowPos(hwnd_, HWND_TOPMOST, pos_x_, pos_y_, w, h,
               SWP_NOACTIVATE | SWP_SHOWWINDOW);
  visible_ = true;
  Render();
  UpdateAnimationTimer();
}

void FloatingWidget::Hide() {
  if (!hwnd_) return;
  visible_ = false;
  hovered_ = false;
  tracking_mouse_ = false;
  if (pointer_down_) {
    pointer_down_ = false;
    is_dragging_ = false;
    ReleaseCapture();
  }
  KillTimer(hwnd_, kPulseTimerId);
  ShowWindow(hwnd_, SW_HIDE);
}

void FloatingWidget::SetPosition(std::optional<int> x, std::optional<int> y) {
  if (x.has_value() && y.has_value()) {
    pos_x_ = *x;
    pos_y_ = *y;
    has_position_ = true;
  } else {
    has_position_ = false;
  }
  if (hwnd_) {
    EnsurePosition();
    const double scale = GetScaleFactor();
    const int w = static_cast<int>(std::lround((kLogicalWidth + kShadowMargin * 2) * scale));
    const int h = static_cast<int>(std::lround((kLogicalHeight + kShadowMargin * 2) * scale));
    POINT clamped = ClampToWorkArea(pos_x_, pos_y_, w, h);
    pos_x_ = clamped.x;
    pos_y_ = clamped.y;
    SetWindowPos(hwnd_, nullptr, pos_x_, pos_y_, 0, 0,
                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
  }
}

void FloatingWidget::UpdateState(const std::string& state,
                                 const std::wstring& title,
                                 const std::wstring& subtitle,
                                 bool listening) {
  const bool changed = state_ != state || title_ != title ||
                       subtitle_ != subtitle || listening_ != listening;
  state_ = state;
  title_ = title;
  subtitle_ = subtitle;
  listening_ = listening;
  if (changed && hwnd_ && visible_) {
    Render();
    UpdateAnimationTimer();
  }
}

void FloatingWidget::UpdateAnimationTimer() {
  if (!hwnd_) return;
  const bool should_animate =
      visible_ && (state_ == "capturing" || state_ == "recognizing");
  if (should_animate) {
    SetTimer(hwnd_, kPulseTimerId, kPulseIntervalMs, nullptr);
  } else {
    KillTimer(hwnd_, kPulseTimerId);
    pulse_phase_ = 0;
  }
}

double FloatingWidget::GetScaleFactor() const {
  return static_cast<double>(WindowDpi(hwnd_)) / 96.0;
}

POINT FloatingWidget::ClampToWorkArea(int x, int y, int width,
                                      int height) const {
  RECT probe{x, y, x + width, y + height};
  HMONITOR monitor = MonitorFromRect(&probe, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  if (!GetMonitorInfoW(monitor, &info)) {
    return {x, y};
  }
  const RECT& work = info.rcWork;
  const int max_x = max(static_cast<int>(work.left),
                        static_cast<int>(work.right) - width);
  const int max_y = max(static_cast<int>(work.top),
                        static_cast<int>(work.bottom) - height);
  return {
      min(max(x, static_cast<int>(work.left)), max_x),
      min(max(y, static_cast<int>(work.top)), max_y),
  };
}

void FloatingWidget::EnsurePosition() {
  const double scale = GetScaleFactor();
  const int w = static_cast<int>(std::lround((kLogicalWidth + kShadowMargin * 2) * scale));
  const int h = static_cast<int>(std::lround((kLogicalHeight + kShadowMargin * 2) * scale));
  if (!has_position_) {
    RECT work{};
    if (!SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0)) {
      work = {0, 0, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN)};
    }
    const int margin = static_cast<int>(std::lround(kDefaultEdgeMargin * scale));
    pos_x_ = work.right - w - margin;
    pos_y_ = work.bottom - h - margin;
    has_position_ = true;
  }
  POINT clamped = ClampToWorkArea(pos_x_, pos_y_, w, h);
  pos_x_ = clamped.x;
  pos_y_ = clamped.y;
}

void FloatingWidget::Render() {
  if (!hwnd_ || gdiplus_token_ == 0) return;

  const double scale = GetScaleFactor();
  const float s = static_cast<float>(scale);
  const int bmp_w =
      static_cast<int>(std::lround((kLogicalWidth + kShadowMargin * 2) * scale));
  const int bmp_h =
      static_cast<int>(std::lround((kLogicalHeight + kShadowMargin * 2) * scale));

  HDC screen_dc = GetDC(nullptr);
  if (!screen_dc) return;
  HDC mem_dc = CreateCompatibleDC(screen_dc);
  if (!mem_dc) {
    ReleaseDC(nullptr, screen_dc);
    return;
  }

  BITMAPINFO bmi{};
  bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bmi.bmiHeader.biWidth = bmp_w;
  bmi.bmiHeader.biHeight = -bmp_h;  // Top-down DIB
  bmi.bmiHeader.biPlanes = 1;
  bmi.bmiHeader.biBitCount = 32;
  bmi.bmiHeader.biCompression = BI_RGB;

  void* bits = nullptr;
  HBITMAP dib = CreateDIBSection(mem_dc, &bmi, DIB_RGB_COLORS, &bits, nullptr, 0);
  if (!dib) {
    DeleteDC(mem_dc);
    ReleaseDC(nullptr, screen_dc);
    return;
  }
  HGDIOBJ old_bitmap = SelectObject(mem_dc, dib);

  {
    Gdiplus::Graphics g(mem_dc);
    g.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
    g.SetPixelOffsetMode(Gdiplus::PixelOffsetModeHighQuality);
    g.SetTextRenderingHint(Gdiplus::TextRenderingHintAntiAliasGridFit);
    g.Clear(Gdiplus::Color(0, 0, 0, 0));

    const float pad = kShadowMargin * s;
    const float pill_w = kLogicalWidth * s;
    const float pill_h = kLogicalHeight * s;
    const float pill_r = pill_h * 0.5f;

    // Soft translucent warm shadow.
    Gdiplus::GraphicsPath shadow_path;
    for (int i = 3; i >= 1; --i) {
      const float spread = static_cast<float>(i) * 1.4f * s;
      Gdiplus::RectF sr(pad - spread * 0.4f, pad + static_cast<float>(i) * 0.7f * s,
                        pill_w + spread * 0.8f, pill_h + spread * 0.6f);
      AddRoundRectPath(shadow_path, sr, pill_r + spread * 0.4f);
      Gdiplus::SolidBrush sb(Gdiplus::Color(static_cast<BYTE>(16 - i * 3), 68, 55, 47));
      g.FillPath(&sb, &shadow_path);
    }

    // Translucent warm-cream capsule matching Lysia's palette.
    Gdiplus::RectF pill_rect(pad, pad, pill_w, pill_h);
    Gdiplus::GraphicsPath pill_path;
    AddRoundRectPath(pill_path, pill_rect, pill_r);

    BYTE bg_alpha = hovered_ ? 240 : 226;
    Gdiplus::Color bg_color(bg_alpha, 255, 249, 238);
    if (state_ == "matched") {
      bg_color = Gdiplus::Color(hovered_ ? 242 : 230, 255, 245, 230);
    }
    Gdiplus::SolidBrush bg_brush(bg_color);
    g.FillPath(&bg_brush, &pill_path);

    // Subtle border accent by status.
    Gdiplus::Color border_color(220, 234, 217, 195);
    if (state_ == "recognizing" || state_ == "matched") {
      border_color = Gdiplus::Color(165, 191, 100, 45);
    } else if (state_ == "capturing") {
      border_color = Gdiplus::Color(155, 105, 148, 119);
    }
    Gdiplus::Pen border_pen(border_color, max(1.0f, 1.15f * s));
    g.DrawPath(&border_pen, &pill_path);

    // Left circular status badge.
    const float badge_d = 30.0f * s;
    const float badge_x = pad + 9.0f * s;
    const float badge_y = pad + (pill_h - badge_d) * 0.5f;
    const float badge_cx = badge_x + badge_d * 0.5f;
    const float badge_cy = badge_y + badge_d * 0.5f;

    if (state_ == "recognizing") {
      Gdiplus::SolidBrush halo(Gdiplus::Color(36, 191, 100, 45));
      g.FillEllipse(&halo, badge_x, badge_y, badge_d, badge_d);
      Gdiplus::Pen arc_pen(Gdiplus::Color(255, 191, 100, 45), max(1.8f, 2.2f * s));
      arc_pen.SetStartCap(Gdiplus::LineCapRound);
      arc_pen.SetEndCap(Gdiplus::LineCapRound);
      const float inset = 4.0f * s;
      const float start_angle = static_cast<float>((pulse_phase_ * 22) % 360);
      g.DrawArc(&arc_pen, badge_x + inset, badge_y + inset,
                badge_d - inset * 2.0f, badge_d - inset * 2.0f, start_angle,
                250.0f);
      Gdiplus::SolidBrush center(Gdiplus::Color(255, 191, 100, 45));
      const float dot = 6.0f * s;
      g.FillEllipse(&center, badge_cx - dot * 0.5f, badge_cy - dot * 0.5f, dot,
                    dot);
    } else if (state_ == "capturing") {
      const float wave =
          0.5f + 0.5f * std::sin(static_cast<float>(pulse_phase_) * 0.42f);
      const BYTE halo_alpha = static_cast<BYTE>(34 + wave * 38);
      const float ring_expand = (wave * 2.2f) * s;
      Gdiplus::SolidBrush halo(Gdiplus::Color(halo_alpha, 105, 148, 119));
      g.FillEllipse(&halo, badge_x - ring_expand * 0.5f,
                    badge_y - ring_expand * 0.5f, badge_d + ring_expand,
                    badge_d + ring_expand);
      const float dot = 10.5f * s;
      Gdiplus::SolidBrush dot_brush(Gdiplus::Color(255, 105, 148, 119));
      g.FillEllipse(&dot_brush, badge_cx - dot * 0.5f, badge_cy - dot * 0.5f,
                    dot, dot);
    } else if (state_ == "matched") {
      Gdiplus::SolidBrush badge_brush(Gdiplus::Color(255, 191, 100, 45));
      g.FillEllipse(&badge_brush, badge_x, badge_y, badge_d, badge_d);
      DrawMusicNoteGlyph(g, badge_cx, badge_cy, s,
                         Gdiplus::Color(255, 255, 251, 245));
    } else {
      // Idle state: honey dot inside soft warm circle.
      Gdiplus::SolidBrush halo(Gdiplus::Color(48, 232, 186, 98));
      g.FillEllipse(&halo, badge_x, badge_y, badge_d, badge_d);
      const float dot = 10.0f * s;
      Gdiplus::SolidBrush dot_brush(Gdiplus::Color(255, 232, 186, 98));
      g.FillEllipse(&dot_brush, badge_cx - dot * 0.5f, badge_cy - dot * 0.5f,
                    dot, dot);
    }

    // Primary & secondary text stack.
    const float text_x = badge_x + badge_d + 9.0f * s;
    const float text_w = pad + pill_w - 13.0f * s - text_x;

    Gdiplus::FontFamily family(L"Microsoft YaHei UI");
    Gdiplus::Font primary_font(&family, 12.2f * s, Gdiplus::FontStyleBold,
                               Gdiplus::UnitPixel);
    Gdiplus::Font secondary_font(&family, 9.8f * s, Gdiplus::FontStyleRegular,
                                 Gdiplus::UnitPixel);

    Gdiplus::SolidBrush primary_brush(Gdiplus::Color(255, 68, 55, 47));
    Gdiplus::SolidBrush secondary_brush(Gdiplus::Color(255, 139, 123, 110));

    Gdiplus::StringFormat fmt(Gdiplus::StringFormatFlagsNoWrap);
    fmt.SetTrimming(Gdiplus::StringTrimmingEllipsisCharacter);
    fmt.SetLineAlignment(Gdiplus::StringAlignmentCenter);

    Gdiplus::RectF primary_rect(text_x, pad + 6.5f * s, text_w, 19.0f * s);
    Gdiplus::RectF secondary_rect(text_x, pad + 24.5f * s, text_w, 16.0f * s);

    g.DrawString(title_.c_str(), -1, &primary_font, primary_rect, &fmt,
                 &primary_brush);
    g.DrawString(subtitle_.c_str(), -1, &secondary_font, secondary_rect, &fmt,
                 &secondary_brush);
  }

  POINT src_pt{0, 0};
  POINT dst_pt{pos_x_, pos_y_};
  SIZE wnd_size{bmp_w, bmp_h};
  BLENDFUNCTION blend{};
  blend.BlendOp = AC_SRC_OVER;
  blend.SourceConstantAlpha = 255;
  blend.AlphaFormat = AC_SRC_ALPHA;

  UpdateLayeredWindow(hwnd_, screen_dc, &dst_pt, &wnd_size, mem_dc, &src_pt, 0,
                      &blend, ULW_ALPHA);

  SelectObject(mem_dc, old_bitmap);
  DeleteObject(dib);
  DeleteDC(mem_dc);
  ReleaseDC(nullptr, screen_dc);
}

void FloatingWidget::ShowContextMenu() {
  HMENU menu = CreatePopupMenu();
  if (!menu) return;
  AppendMenuW(menu, MF_STRING, kMenuRestore, L"显示主窗口");
  AppendMenuW(menu, MF_STRING, kMenuToggle,
              listening_ ? L"暂停自动识曲" : L"开始自动识曲");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kMenuHide, L"隐藏悬浮窗");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kMenuQuit, L"退出聆汐");

  POINT cursor{};
  GetCursorPos(&cursor);
  SetForegroundWindow(hwnd_);
  int selected = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON, cursor.x,
                                cursor.y, 0, hwnd_, nullptr);
  PostMessageW(hwnd_, WM_NULL, 0, 0);
  DestroyMenu(menu);

  switch (selected) {
    case kMenuRestore:
      if (callbacks_.on_restore_main) callbacks_.on_restore_main();
      break;
    case kMenuToggle:
      if (callbacks_.on_toggle_recognition) callbacks_.on_toggle_recognition();
      break;
    case kMenuHide:
      if (callbacks_.on_hide_floating) callbacks_.on_hide_floating();
      break;
    case kMenuQuit:
      if (callbacks_.on_quit) callbacks_.on_quit();
      break;
    default:
      break;
  }
}

LRESULT CALLBACK FloatingWidget::WndProc(HWND hwnd, UINT message, WPARAM wparam,
                                         LPARAM lparam) noexcept {
  FloatingWidget* self = nullptr;
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    self = static_cast<FloatingWidget*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
    self->hwnd_ = hwnd;
  } else {
    self = reinterpret_cast<FloatingWidget*>(
        GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  }
  if (self) {
    return self->HandleMessage(hwnd, message, wparam, lparam);
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

LRESULT FloatingWidget::HandleMessage(HWND hwnd, UINT message, WPARAM wparam,
                                      LPARAM lparam) noexcept {
  switch (message) {
    case WM_TIMER:
      if (wparam == kPulseTimerId && visible_) {
        ++pulse_phase_;
        Render();
      }
      return 0;

    case WM_DPICHANGED: {
      if (visible_) {
        const double scale = GetScaleFactor();
        const int w = static_cast<int>(
            std::lround((kLogicalWidth + kShadowMargin * 2) * scale));
        const int h = static_cast<int>(
            std::lround((kLogicalHeight + kShadowMargin * 2) * scale));
        POINT clamped = ClampToWorkArea(pos_x_, pos_y_, w, h);
        pos_x_ = clamped.x;
        pos_y_ = clamped.y;
        SetWindowPos(hwnd, nullptr, pos_x_, pos_y_, w, h,
                     SWP_NOZORDER | SWP_NOACTIVATE);
        Render();
      }
      return 0;
    }

    case WM_MOUSEMOVE: {
      if (!tracking_mouse_) {
        TRACKMOUSEEVENT tme{};
        tme.cbSize = sizeof(tme);
        tme.dwFlags = TME_LEAVE;
        tme.hwndTrack = hwnd;
        TrackMouseEvent(&tme);
        tracking_mouse_ = true;
        hovered_ = true;
        Render();
      }
      if (pointer_down_) {
        POINT cursor{};
        GetCursorPos(&cursor);
        const int dx = cursor.x - drag_start_cursor_.x;
        const int dy = cursor.y - drag_start_cursor_.y;
        const int threshold = min(max(GetSystemMetrics(SM_CXDRAG), 4), 8);
        if (!is_dragging_ &&
            (std::abs(dx) >= threshold || std::abs(dy) >= threshold)) {
          is_dragging_ = true;
        }
        if (is_dragging_) {
          RECT rect{};
          GetWindowRect(hwnd, &rect);
          const int w = rect.right - rect.left;
          const int h = rect.bottom - rect.top;
          POINT clamped = ClampToWorkArea(drag_start_window_.x + dx,
                                          drag_start_window_.y + dy, w, h);
          pos_x_ = clamped.x;
          pos_y_ = clamped.y;
          has_position_ = true;
          SetWindowPos(hwnd, nullptr, pos_x_, pos_y_, 0, 0,
                       SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
        }
      }
      return 0;
    }

    case WM_MOUSELEAVE:
      tracking_mouse_ = false;
      hovered_ = false;
      if (visible_) Render();
      return 0;

    case WM_LBUTTONDOWN:
      SetCapture(hwnd);
      pointer_down_ = true;
      is_dragging_ = false;
      GetCursorPos(&drag_start_cursor_);
      {
        RECT rect{};
        GetWindowRect(hwnd, &rect);
        drag_start_window_ = {rect.left, rect.top};
      }
      return 0;

    case WM_LBUTTONUP:
      if (pointer_down_) {
        const bool was_dragging = is_dragging_;
        pointer_down_ = false;
        is_dragging_ = false;
        ReleaseCapture();
        if (was_dragging) {
          if (callbacks_.on_position_changed) {
            callbacks_.on_position_changed(pos_x_, pos_y_);
          }
        } else {
          if (callbacks_.on_toggle_recognition) {
            callbacks_.on_toggle_recognition();
          }
        }
      }
      return 0;

    case WM_CAPTURECHANGED:
      pointer_down_ = false;
      is_dragging_ = false;
      return 0;

    case WM_RBUTTONUP:
      ShowContextMenu();
      return 0;

    case WM_MOUSEACTIVATE:
      return MA_NOACTIVATE;

    case WM_DESTROY:
      KillTimer(hwnd, kPulseTimerId);
      hwnd_ = nullptr;
      return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}
