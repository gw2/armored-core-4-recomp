// Armored Core 4 - mouse control of the menus.
//
// The menus are made of dialogs; each dialog keeps its controls (buttons and the selector and slider rows, which
// are buttons too) in an array, and each control has its rectangle, in the menu's own 1280 x 720 space, as four
// floats. The menus are drawn 16:9 in the middle of the window, so a mouse position converts to that space with
// one scale and an offset. Hovering sets the focus (the game's own call, as the pad's directions do), and clicks
// and the wheel are sent to the dialog as the key messages its pad buttons produce, so every dialog (the game's
// own, and the ones added in this port) reacts just as it does to a pad.

#include "ac4_mouse_menu.h"

#include <atomic>
#include <chrono>
#include <cmath>
#include <cstring>
#include <deque>
#include <mutex>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/input/mnk/mnk_input_driver.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/ppc/func.h>
#include <rex/ui/window_listener.h>

#include "ac4_hooks.h"

REXCVAR_DEFINE_BOOL(ac4_mouse_menus, true, "AC4",
                    "The mouse controls the menus: hover to select, left click to press (or step a selector), "
                    "wheel to move up and down, right click to go back");
REXCVAR_DEFINE_BOOL(ac4_log_mouse_menu, false, "AC4", "Log what the mouse does in the menus (testing)");

REX_EXTERN(sub_824A6C08);  // dialog: focus control(dialog, id)
REX_EXTERN(sub_821F6198);  // operator new(size, file, line)

namespace {

constexpr float kMenuWidth = 1280.0f, kMenuHeight = 720.0f;
constexpr uint32_t kSourceFile = 0x82030BF0;  // a file name string in the game, for the allocation

// The key messages the dialogs get from the pad (type 0x180, then this code).
constexpr uint32_t kMessageKey = 0x180;
constexpr uint32_t kKeyConfirm = 0x5800, kKeyBack = 0x5801, kKeyUp = 0x5810, kKeyDown = 0x5811, kKeyLeft = 0x5812,
                   kKeyRight = 0x5813;

std::function<std::pair<uint32_t, uint32_t>()> g_window_size;
std::atomic<int> g_x{-1}, g_y{-1};
std::atomic<bool> g_moved{false};
std::atomic<int> g_left_clicks{0}, g_right_clicks{0};
std::atomic<int> g_wheel{0};
std::atomic<bool> g_menu_open{false};

class Listener final : public rex::ui::WindowInputListener {
 public:
  void OnMouseMove(rex::ui::MouseEvent& e) override {
    g_x = e.x();
    g_y = e.y();
    g_moved = true;
  }
  void OnMouseDown(rex::ui::MouseEvent& e) override {
    if (!g_menu_open) return;
    if (e.button() == rex::ui::MouseEvent::Button::kLeft) ++g_left_clicks;
    else if (e.button() == rex::ui::MouseEvent::Button::kRight) ++g_right_clicks;
    else return;
    e.set_handled(true);  // not for the keyboard emulation's mouse-button keys
  }
  void OnMouseUp(rex::ui::MouseEvent& e) override {
    if (!g_menu_open) return;
    if (e.button() == rex::ui::MouseEvent::Button::kLeft || e.button() == rex::ui::MouseEvent::Button::kRight)
      e.set_handled(true);
  }
  void OnMouseWheel(rex::ui::MouseEvent& e) override {
    if (!g_menu_open) return;
    g_wheel += e.scroll_y();
    e.set_handled(true);
  }
};
Listener g_listener;

uint32_t Load32(const uint8_t* base, uint32_t addr) {
  return (uint32_t(base[addr]) << 24) | (uint32_t(base[addr + 1]) << 16) | (uint32_t(base[addr + 2]) << 8) | base[addr + 3];
}
void Store32(uint8_t* base, uint32_t addr, uint32_t v) {
  base[addr] = uint8_t(v >> 24);
  base[addr + 1] = uint8_t(v >> 16);
  base[addr + 2] = uint8_t(v >> 8);
  base[addr + 3] = uint8_t(v);
}
float LoadFloat(const uint8_t* base, uint32_t addr) {
  const uint32_t w = Load32(base, addr);
  float f;
  std::memcpy(&f, &w, 4);
  return f;
}

bool PlausibleGuestPointer(uint32_t p) { return p >= 0x82000000u && p < 0xA0000000u; }

struct Hit {
  uint32_t control = 0, id = 0;
  float left = 0, top = 0, right = 0, bottom = 0;
};

// The yes/no prompts keep their buttons' rectangles (ids 1 and 2, at +0xC0) relative to the prompt box, which is
// centred in the menu: the buttons are centred horizontally too, so the shift follows from their own extent.
constexpr uint32_t kPromptVtable = 0x82047908;
bool HitTestPrompt(const uint8_t* base, uint32_t dialog, float x, float y, Hit& out) {
  const uint32_t array = Load32(base, dialog + 0x18), count = Load32(base, dialog + 0x1C);
  if (!PlausibleGuestPointer(array) || count == 0 || count > 400) return false;
  float min_l = 1e9f, max_r = -1e9f;
  for (uint32_t i = 0; i < count; ++i) {
    const uint32_t c = Load32(base, array + i * 4);
    if (!PlausibleGuestPointer(c)) continue;
    const uint32_t id = Load32(base, c + 4);
    if ((id != 1 && id != 2) || !(base[c + 0x14] & 0x40)) continue;
    min_l = std::min(min_l, LoadFloat(base, c + 0xC0));
    max_r = std::max(max_r, LoadFloat(base, c + 0xC8));
  }
  if (!(max_r > min_l)) return false;
  const float shift = kMenuWidth * 0.5f - (min_l + max_r) * 0.5f;
  bool found = false;
  for (uint32_t i = 0; i < count; ++i) {
    const uint32_t c = Load32(base, array + i * 4);
    if (!PlausibleGuestPointer(c)) continue;
    const uint32_t id = Load32(base, c + 4);
    if ((id != 1 && id != 2) || !(base[c + 0x14] & 0x40)) continue;
    const float l = LoadFloat(base, c + 0xC0) + shift, r = LoadFloat(base, c + 0xC8) + shift;
    if (x >= l && x <= r && y >= 250.0f && y <= 520.0f) {  // the buttons are one row somewhere in the middle
      out = {c, id, l, 0, r, 0};
      found = true;
    }
  }
  return found;
}

// The control under (x, y) in menu space: the last one in the dialog's array wins, as the one drawn on top.
bool HitTest(const uint8_t* base, uint32_t dialog, float x, float y, Hit& out) {
  if (Load32(base, dialog) == kPromptVtable) return HitTestPrompt(base, dialog, x, y, out);
  const uint32_t array = Load32(base, dialog + 0x18), count = Load32(base, dialog + 0x1C);
  if (!PlausibleGuestPointer(array) || count == 0 || count > 400) return false;
  bool found = false;
  for (uint32_t i = 0; i < count; ++i) {
    const uint32_t c = Load32(base, array + i * 4);
    if (!PlausibleGuestPointer(c)) continue;
    const uint32_t id = Load32(base, c + 4);
    if (id == 0xFFFFFFFFu) continue;       // decoration, not a control that can be pressed
    if (!(base[c + 0x14] & 0x40)) continue;  // hidden
    const float l = LoadFloat(base, c + 0x54), t = LoadFloat(base, c + 0x58), r = LoadFloat(base, c + 0x5C),
                b = LoadFloat(base, c + 0x60);
    if (!(r > l && b > t) || r - l > kMenuWidth || b - t > kMenuHeight) continue;
    if (x >= l && x <= r && y >= t && y <= b) {
      out = {c, id, l, t, r, b};
      found = true;
    }
  }
  return found;
}

// Clicks become the pad's own keystrokes (virtual keys 0x58xx), handed to the game the next time it asks for one,
// so the game builds its messages itself.
std::mutex g_queue_mutex;
std::deque<uint32_t> g_queue;
uint32_t g_up_pending = 0;

void SendKey(PPCContext&, uint8_t*, uint32_t, uint32_t key) {
  std::lock_guard<std::mutex> lock(g_queue_mutex);
  if (g_queue.size() < 16) g_queue.push_back(key);
}

}  // namespace

void Ac4MouseMenuSetHost(Ac4MouseMenuHost host) { g_window_size = std::move(host.window_size); }

rex::ui::WindowInputListener* Ac4MouseMenuListener() { return &g_listener; }

void Ac4MouseMenuTick(PPCContext& ctx, uint8_t* base) {
  if (!REXCVAR_GET(ac4_mouse_menus) || !g_window_size) return;
  static std::mutex mutex;
  std::unique_lock<std::mutex> lock(mutex, std::try_to_lock);
  if (!lock.owns_lock()) return;
  using clock = std::chrono::steady_clock;
  static clock::time_point last{};
  const auto now = clock::now();
  if (now - last < std::chrono::milliseconds(8)) return;
  last = now;

  const uint32_t dialog = Ac4TopDialog(base);
  const bool open = dialog != 0 && PlausibleGuestPointer(Load32(base, dialog));
  if (open != g_menu_open.load()) {
    g_menu_open = open;
    // The keyboard emulation hides and locks the pointer while it looks around; in a menu it must be free.
    rex::input::mnk::SetMouseLookActive(!open);
    if (!open) {
      g_left_clicks = g_right_clicks = 0;
      g_wheel = 0;
    }
  }
  if (!open) return;

  // The registers belong to the caller (the router hook): keep them.
  const uint64_t r3 = ctx.r3.u64, r4 = ctx.r4.u64, r5 = ctx.r5.u64, lr = ctx.lr, r6 = ctx.r6.u64;
  struct Restore {
    PPCContext& ctx;
    uint64_t r3, r4, r5, r6, lr;
    ~Restore() {
      ctx.r3.u64 = r3;
      ctx.r4.u64 = r4;
      ctx.r5.u64 = r5;
      ctx.r6.u64 = r6;
      ctx.lr = lr;
    }
  } restore{ctx, r3, r4, r5, r6, lr};

  const auto [w, h] = g_window_size();
  if (w == 0 || h == 0) return;
  const float scale = std::min(float(w) / kMenuWidth, float(h) / kMenuHeight);
  const float ox = (float(w) - kMenuWidth * scale) * 0.5f, oy = (float(h) - kMenuHeight * scale) * 0.5f;
  const float mx = (float(g_x.load()) - ox) / scale, my = (float(g_y.load()) - oy) / scale;
  const bool inside = g_x.load() >= 0 && mx >= 0 && my >= 0 && mx <= kMenuWidth && my <= kMenuHeight;

  Hit hit;
  const bool over = inside && HitTest(base, dialog, mx, my, hit);
  const bool moved = g_moved.exchange(false);
  const uint32_t focused_control = Load32(base, dialog + 0x68);
  const uint32_t focused_id = PlausibleGuestPointer(focused_control) ? Load32(base, focused_control + 4) : 0xFFFFFFFFu;

  const int left_clicks = g_left_clicks.exchange(0), right_clicks = g_right_clicks.exchange(0);
  const int wheel = g_wheel.exchange(0);
  const bool log = REXCVAR_GET(ac4_log_mouse_menu);

  auto focus = [&](uint32_t id) {
    ctx.r3.u64 = dialog;
    ctx.r4.u64 = id;
    sub_824A6C08(ctx, base);
  };

  // Hover and click both select the control under the pointer.
  if (over && (moved || left_clicks) && hit.id != focused_id) {
    if (log)
      REXLOG_INFO("[ac4] mouse menu: focus {:X} at ({:.0f},{:.0f}) rect ({:.0f},{:.0f},{:.0f},{:.0f})", hit.id, mx, my,
                  hit.left, hit.top, hit.right, hit.bottom);
    focus(hit.id);
  }

  if (log && left_clicks && !over) {
    const uint32_t array = Load32(base, dialog + 0x18), count = Load32(base, dialog + 0x1C);
    REXLOG_INFO("[ac4] mouse menu: click at ({:.0f},{:.0f}) hit nothing; top dialog {:08X} vtable {:08X} ({} controls)", mx, my,
                dialog, Load32(base, dialog), count);
    for (uint32_t i = 0; i < count && i < 40; ++i) {
      const uint32_t c = Load32(base, array + i * 4);
      if (!PlausibleGuestPointer(c) || Load32(base, c + 4) == 0xFFFFFFFFu) continue;
      REXLOG_INFO("[ac4]   control id {:X} flags {:02X} rect ({:.0f},{:.0f},{:.0f},{:.0f})", Load32(base, c + 4), base[c + 0x14],
                  LoadFloat(base, c + 0x54), LoadFloat(base, c + 0x58), LoadFloat(base, c + 0x5C), LoadFloat(base, c + 0x60));
    }
  }
  for (int i = 0; i < left_clicks && over; ++i) {
    // A wide row is a selector or a slider: its right half steps up, its left half down. Anything else is pressed.
    const bool row = hit.right - hit.left > 600.0f;
    const uint32_t key = !row ? kKeyConfirm : (mx >= (hit.left + hit.right) * 0.5f ? kKeyRight : kKeyLeft);
    if (log) REXLOG_INFO("[ac4] mouse menu: click on {:X} -> key {:X}", hit.id, key);
    SendKey(ctx, base, dialog, key);
  }
  for (int i = 0; i < right_clicks; ++i) {
    if (log) REXLOG_INFO("[ac4] mouse menu: right click -> back");
    SendKey(ctx, base, dialog, kKeyBack);
  }
  const int steps = std::min(std::abs(wheel) / 120, 4);
  for (int i = 0; i < steps; ++i) SendKey(ctx, base, dialog, wheel > 0 ? kKeyUp : kKeyDown);
}

uint16_t Ac4MouseMenuButtons() {
  if (!g_menu_open.load()) return 0;
  using clock = std::chrono::steady_clock;
  static clock::time_point until{}, gap_until{};
  static uint16_t held = 0;
  std::lock_guard<std::mutex> lock(g_queue_mutex);
  const auto now = clock::now();
  if (held && now >= until) {
    held = 0;
    gap_until = now + std::chrono::milliseconds(90);  // released long enough for the game to see a new press
  }
  if (!held && now >= gap_until && !g_queue.empty()) {
    const uint32_t key = g_queue.front();
    g_queue.pop_front();
    switch (key) {
      case kKeyConfirm: held = 0x1000; break;
      case kKeyBack: held = 0x2000; break;
      case kKeyUp: held = 0x0001; break;
      case kKeyDown: held = 0x0002; break;
      case kKeyLeft: held = 0x0004; break;
      case kKeyRight: held = 0x0008; break;
    }
    until = now + std::chrono::milliseconds(110);
  }
  return held;
}
