// Armored Core 4 - keyboard and mouse rows on the CONTROL OPTIONS screen.
//
// The SDK can read the keyboard (and mouse) as a controller: `mnk_mode` turns
// that on, `mnk_mouse` lets the mouse drive the right stick, `mnk_sensitivity`
// scales it. Two rows added to the game's CONTROL OPTIONS dialog change them:
//
//   INPUT DEVICE       CONTROLLER / KEYBOARD / KEY + MOUSE
//   MOUSE SENSITIVITY  a slider, 0.25X ... 5X
//
// Changes are held until OK, which applies them and writes them to ac4.toml;
// the back command drops them; DEFAULT selects the standard ones. (Applying
// them as they are stepped would let a keyboard-only player switch the
// keyboard off and be left with nothing to press.) The game's own
// handler for the dialog (sub_823B1C18) does everything else (moving between
// rows, its own settings), so we only look at left and right on our rows.

#include "ac4_control_menu.h"
#include "ac4_keys_menu.h"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <functional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include <fmt/format.h>
#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include "ac4_keep_registers.h"

#include "ac4_controllers.h"
#include "ac4_video_menu.h"

REX_EXTERN(sub_821F6198);  // operator new(size, file, line)
REX_EXTERN(sub_824A7458);  // dialog: set text(dialog, name, text)
REXCVAR_DECLARE(bool, ac4_keyboard_only);
REXCVAR_DEFINE_BOOL(ac4_log_controls, false, "AC4", "Log the controls of the CONTROL OPTIONS dialog when it opens (testing the mouse menus)");

REX_EXTERN(sub_824A6C08);  // dialog: focus control(dialog, id)
REX_EXTERN(sub_82384198);  // play a menu sound(id)
REX_EXTERN(sub_823AFC68);  // slider: fill a bar to a fraction of its frame(dialog, bar, frame, f1)
REX_EXTERN(__imp__sub_823B1C18);  // the CONTROL OPTIONS dialog's message handler

namespace {

struct Setting {
  std::vector<std::u16string> options;
  std::function<int()> get;
  std::function<void(int)> set;
  int fallback;
};

bool GetBool(const char* name) { return rex::cvar::GetFlagByName(name) == "true"; }
// MOUSE LOOK (KEYBOARD CONFIGURATION, CAMERA group): whether the mouse aims when the keyboard is on.
bool MouseLookOn() { return rex::cvar::GetFlagByName("ac4_mouse_look") == "true"; }
void SetBool(const char* name, bool v) { rex::cvar::SetFlagByName(name, v ? "true" : "false"); }

double GetNumber(const char* name, double fallback) {
  try {
    return std::stod(rex::cvar::GetFlagByName(name));
  } catch (...) {
    return fallback;
  }
}

// The speed of our own mouse look (ac4_mouse_look.cpp): the movement of each frame x this x 200 (of 32767).
// The last step is MAX: any movement turns at full speed, at the angle the mouse moved.
constexpr double kSensitivities[] = {1.0, 2.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0, 32.0, 45.0, 60.0, 1000.0};
constexpr int kSensitivityCount = int(sizeof(kSensitivities) / sizeof(kSensitivities[0]));

std::vector<Setting> BuildSettings() {
  std::vector<Setting> settings;
  // INPUT DEVICE
  // CONTROLLER: the pad only. KEYBOARD: keyboard and mouse only, pads ignored. KEY + CON:
  // keyboard, mouse and pad together. The mouse aims whenever the keyboard is on.
  settings.push_back({{u"CONTROLLER", u"KEYBOARD", u"KEY + CON"},
                      [] {
                        if (!GetBool("mnk_mode")) return 0;
                        return GetBool("ac4_keyboard_only") ? 1 : 2;
                      },
                      [](int v) {
                        SetBool("mnk_mode", v != 0);
                        SetBool("mnk_mouse", v != 0 && MouseLookOn());
                        SetBool("ac4_keyboard_only", v == 1);
                        Ac4SetKeyboardOnly(v == 1);
                      },
                      0});
  // MOUSE SENSITIVITY
  Setting sens;
  for (double s : kSensitivities) {
    char text[16];
    std::snprintf(text, sizeof(text), "%gX", s);  // the game's font has no percent sign
    sens.options.emplace_back(text, text + std::strlen(text));
  }
  sens.get = [] {
    const double value = GetNumber("ac4_mouse_speed", 12.0);
    int best = 0;
    for (int i = 1; i < kSensitivityCount; ++i) {
      if (std::abs(kSensitivities[i] - value) < std::abs(kSensitivities[best] - value)) best = i;
    }
    return best;
  };
  sens.set = [](int v) {
    char text[32];
    std::snprintf(text, sizeof(text), "%g", kSensitivities[std::clamp(v, 0, kSensitivityCount - 1)]);
    rex::cvar::SetFlagByName("ac4_mouse_speed", text);
  };
  sens.fallback = 5;  // 12x
  settings.push_back(std::move(sens));
  return settings;
}

// The settings file lines for the current values.
std::vector<std::pair<std::string, std::string>> FileValues() {
  const int device = BuildSettings()[0].get();
  char sens[32];
  std::snprintf(sens, sizeof(sens), "%g", kSensitivities[BuildSettings()[1].get()]);
  return {{"mnk_mode", device != 0 ? "true" : "false"},
          {"ac4_keyboard_only", device == 1 ? "true" : "false"},
          {"mnk_mouse", device != 0 && MouseLookOn() ? "true" : "false"},
          {"ac4_mouse_speed", sens}};
}

// --- guest memory helpers -----------------------------------------------------

uint32_t Load32(uint8_t* base, uint32_t addr) {
  const uint8_t* p = base + addr;
  return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) | (uint32_t(p[2]) << 8) | uint32_t(p[3]);
}

void StoreWide(uint8_t* base, uint32_t addr, std::u16string_view text) {
  uint8_t* p = base + addr;
  for (char16_t c : text) {
    *p++ = uint8_t(c >> 8);
    *p++ = uint8_t(c);
  }
  *p++ = 0;
  *p = 0;
}

void StoreAscii(uint8_t* base, uint32_t addr, const char* text) {
  uint8_t* p = base + addr;
  while (*text) *p++ = uint8_t(*text++);
  *p = 0;
}

template <typename Fn>
uint32_t Call(Fn fn, PPCContext& ctx, uint8_t* base, uint32_t a = 0, uint32_t b = 0, uint32_t c = 0) {
  ctx.r3.u64 = a;
  ctx.r4.u64 = b;
  ctx.r5.u64 = c;
  fn(ctx, base);
  return ctx.r3.u32;
}

// --- state ------------------------------------------------------------------------

constexpr uint32_t kSourceFile = 0x82030BF0;  // "...\\SystemSettingScene.cpp", for the allocator
constexpr uint32_t kScratchSize = 0x200;
constexpr uint32_t kScratchNames = 0x000;  // the value objects' names, 0x40 apart
constexpr uint32_t kScratchText = 0x100;   // text being set

uint32_t g_scratch = 0;
uint32_t g_dialog = 0;
bool g_open = false;
std::vector<int> g_pending;  // the value of each row on screen, not yet applied

std::vector<Setting>& Settings() {
  static std::vector<Setting> settings = BuildSettings();
  return settings;
}

void ShowValues(PPCContext& ctx, uint8_t* base) {
  if (!g_scratch) return;
  const uint32_t device_name = g_scratch + kScratchNames, bar_name = g_scratch + kScratchNames + 0x40,
                 frame_name = g_scratch + kScratchNames + 0x80;
  // INPUT DEVICE: the option's text.
  {
    const Setting& s = Settings()[0];
    const int value = std::clamp(g_pending[0], 0, int(s.options.size()) - 1);
    StoreWide(base, g_scratch + kScratchText, s.options[value]);
    Call(sub_824A7458, ctx, base, g_dialog, device_name, g_scratch + kScratchText);
  }
  // MOUSE SENSITIVITY: the bar fills a fraction of its frame, the way the
  // game draws VIBRATION.
  {
    const Setting& s = Settings()[1];
    const int steps = int(s.options.size());
    ctx.f1.f64 = double(std::clamp(g_pending[1], 0, steps - 1)) / double(std::max(1, steps - 1));
    Call(sub_823AFC68, ctx, base, g_dialog, bar_name, frame_name);
    // (for the menu test suite: the bar has no label, so its step is said when it changes: "state: value 2431 <step>")
    static int s_shown = -1;
    if (g_pending[1] != s_shown) {
      if (s_shown >= 0) REXLOG_INFO("[ac4] state: value 2431 {}", std::clamp(g_pending[1], 0, steps - 1));
      s_shown = g_pending[1];
    }
  }
}

// Which of our rows has the focus, or -1. The dialog keeps its focused
// control at +0x68 and the control's id at +4.
int FocusedRow(uint8_t* base) {
  const uint32_t control = Load32(base, g_dialog + 0x68);
  if (!control) return -1;
  const uint32_t id = Load32(base, control + 4);
  return id >= kAc4ControlRowButtonBase && id < kAc4ControlRowButtonBase + kAc4ControlRowCount
             ? int(id - kAc4ControlRowButtonBase)
             : -1;
}

}  // namespace

void Ac4ControlMenuOnDialogOpen(PPCContext& ctx, uint8_t* base, uint32_t dialog) {
  if (dialog < 0x1000 || Load32(base, dialog) != kAc4ControlDialogVtable) {
    return;
  }
  const uint64_t result = ctx.r3.u64;
  if (!g_scratch) {
    g_scratch = Call(sub_821F6198, ctx, base, kScratchSize, kSourceFile, 1);
    if (g_scratch) {
      StoreWide(base, g_scratch + kScratchNames, kAc4ControlDeviceValueName);
      // The slider function looks its objects up with plain (ASCII) names.
      StoreAscii(base, g_scratch + kScratchNames + 0x40, "MouseSensBar");
      StoreAscii(base, g_scratch + kScratchNames + 0x80, "MouseSensBarFrame");
    }
  }
  if (g_scratch) {
    g_dialog = dialog;
    g_open = true;
    g_pending.clear();
    for (const Setting& s : Settings()) g_pending.push_back(s.get());
    ShowValues(ctx, base);
    REXLOG_INFO("[ac4] control options: opened (dialog {:08X})", dialog);
    if (REXCVAR_GET(ac4_log_controls)) {
      const uint32_t array = Load32(base, dialog + 0x18), count = Load32(base, dialog + 0x1C);
      REXLOG_INFO("[ac4] controls: dialog {:08X} has {} controls (array {:08X})", dialog, count, array);
      for (uint32_t i = 0; i < count && i < 80; ++i) {
        const uint32_t c = Load32(base, array + i * 4);
        std::string words;
        for (uint32_t w = 0; w < 0x70; w += 4) words += fmt::format("{:08X} ", Load32(base, c + w));
        REXLOG_INFO("[ac4] controls: #{} {:08X} id {:X}: {}", i, c, Load32(base, c + 4), words);
      }
    }
  }
  ctx.r3.u64 = result;
}

// A click or drag on the MOUSE SPEED bar: the step nearest to the pointer (t: 0 at the bar's left end, 1 at its right).
void Ac4ControlMenuSetSpeed(PPCContext& ctx, uint8_t* base, uint32_t dialog, double t) {
  if (!g_open || dialog != g_dialog || g_pending.size() < 2) return;
  const int last = int(Settings()[1].options.size()) - 1;
  const int step = std::clamp(int(std::lround(t * last)), 0, last);
  if (step == g_pending[1]) return;
  g_pending[1] = step;
  Call(sub_82384198, ctx, base, 5);
  ShowValues(ctx, base);
  REXLOG_INFO("[ac4] control options: MOUSE SPEED bar set to step {} of {}", step, last);
}

void Ac4ControlMenuReset() {
  g_open = false;
  g_dialog = 0;
}

namespace {
// The game's own CONTROLLER CONFIGURATION screen opens on top of this one. Its back (and OK) commands
// pass through here too, and say nothing about which screen they belong to, so a trip into it is
// tracked: the next back command, and the repeats the game sends of it, are that screen's.
bool g_in_sub_screen = false;
std::chrono::steady_clock::time_point g_sub_busy_until{};
}  // namespace

bool Ac4ControlMenuOnCommand(PPCContext& ctx, uint8_t* base, uint32_t control_id, uint32_t code) {
  // B with changes asks whether to disregard them (message 0x800E, tag 3: OK is id 1, CANCEL id 2). The back command closed the screen's
  // state before the question; CANCEL keeps the screen, so the state comes back (OK, the arrows and DEFAULT all stopped working after a
  // CANCEL before; found by the menu test suite).
  if (!g_open && g_dialog && control_id == 2 && (code >> 16) == 0x800E && (code & 0xFFFF) == 3 && ctx.r3.u32 == g_dialog) {
    g_open = true;
    REXLOG_INFO("[ac4] control options: back cancelled, the screen stays");
    return false;
  }
  if (!g_open) {
    return false;
  }
  // The caller still needs its own arguments afterwards.
  const uint64_t r3 = ctx.r3.u64, r4 = ctx.r4.u64, r5 = ctx.r5.u64, lr = ctx.lr;
  struct Restore {
    PPCContext& ctx;
    uint64_t r3, r4, r5, lr;
    ~Restore() {
      ctx.r3.u64 = r3;
      ctx.r4.u64 = r4;
      ctx.r5.u64 = r5;
      ctx.lr = lr;
    }
  } restore{ctx, r3, r4, r5, lr};
  constexpr uint32_t kBackCommand = 0x8084, kButtonPressed = 0x8036, kOkButton = 0x232F,
                     kDefaultButton = 0x2331;
  constexpr uint32_t kKeyAssignButton = 0x2337;
  if (control_id == kKeyAssignButton && (code >> 16) == kButtonPressed && (code & 0xFFFF) == kAc4ControlDialogId) {
    g_in_sub_screen = true;  // CONTROLLER CONFIGURATION was opened
    return false;
  }
  // OK or DEFAULT of another screen (not this dialog's): that screen is closing.
  if ((control_id == kOkButton || control_id == kDefaultButton) && (code >> 16) == kButtonPressed &&
      (code & 0xFFFF) != kAc4ControlDialogId) {
    if (g_in_sub_screen) g_sub_busy_until = std::chrono::steady_clock::now() + std::chrono::milliseconds(1200);
    g_in_sub_screen = false;
    return false;
  }
  // DEFAULT's question answered YES (message 0x800E, tag 7, from the prompt's YES button, id 6) for this dialog: the game puts its own rows back
  // and the two rows added here follow. Found by the menu test suite (INPUT DEVICE and MOUSE SPEED stayed as they were).
  if (control_id == 6 && (code >> 16) == 0x800E && (code & 0xFFFF) == 7 && r3 == g_dialog) {
    for (int row = 0; row < kAc4ControlRowCount; ++row) g_pending[row] = Settings()[row].fallback;
    ShowValues(ctx, base);
    REXLOG_INFO("[ac4] control options: DEFAULT answered YES (our two rows put back)");
    return false;
  }
  if (control_id == kBackCommand) {
    if (g_in_sub_screen) {  // the sub-screen's back: not ours
      g_in_sub_screen = false;
      g_sub_busy_until = std::chrono::steady_clock::now() + std::chrono::milliseconds(1200);
      return false;
    }
    if (std::chrono::steady_clock::now() < g_sub_busy_until) return false;  // repeats of that back command
    if (Ac4KeysMenuBusy()) return false;  // that is the keyboard screen's back command (or its repeats)
    g_open = false;  // the pending values are simply dropped
    REXLOG_INFO("[ac4] control options: left without keeping changes");
    return false;
  }
  if ((code >> 16) != kButtonPressed || (code & 0xFFFF) != kAc4ControlDialogId) {
    return false;
  }
  if (control_id == kOkButton) {
    for (int row = 0; row < kAc4ControlRowCount; ++row) Settings()[row].set(g_pending[row]);
    Ac4SaveSettings(FileValues());
    g_open = false;
    REXLOG_INFO("[ac4] control options: settings kept and saved");
  }
  // DEFAULT asks its question first (the game's); the YES answer is handled above.
  return false;
}

// The dialog's message handler: left and right on one of our rows steps its
// value; everything else (including moving the focus) is the game's.
REX_HOOK_RAW(sub_823B1C18) {
  if (Ac4KeysMenuHopFocus(ctx, base)) {
    return;
  }
  if (g_open && ctx.r3.u32 == g_dialog) {
    const PPCContext entry = ctx;  // (all of it goes back before the original runs: ac4_keep_registers.h)
    const uint64_t lr = ctx.lr;
    constexpr uint32_t kKeyMessage = 0x180;
    constexpr uint32_t kKeyLeft = 0x5812, kKeyRight = 0x5813, kStickRight = 0x5822, kStickLeft = 0x5823;
    const uint32_t message = ctx.r4.u32;
    const uint32_t type = Load32(base, message), key = Load32(base, message + 4);
    const int row = FocusedRow(base);
    if (REXCVAR_GET(ac4_log_controls) && type == kKeyMessage) {
      std::string words;
      for (uint32_t w = 0; w < 0x40; w += 4) words += fmt::format("{:08X} ", Load32(base, message + w));
      REXLOG_INFO("[ac4] controls: key message at {:08X}: {}", message, words);
    }
    // KEYBOARD KEYS sits to the right of KEY CONFIGURATION; the game only
    // moves focus up and down, so left and right hop between the two here.
    if (type == kKeyMessage) {
      const uint32_t focused = Load32(base, g_dialog + 0x68);
      const uint32_t id = focused ? Load32(base, focused + 4) : 0;
      constexpr uint32_t kKeyAssignId = 0x2337;
      const bool to_right = key == kKeyRight || key == kStickRight;
      const bool to_left = key == kKeyLeft || key == kStickLeft;
      uint32_t target = 0;
      if (id == kKeyAssignId && to_right) target = kAc4KeysOpenButtonId;
      if (id == kAc4KeysOpenButtonId && to_left) target = kKeyAssignId;
      if (target) {
        Call(sub_824A6C08, ctx, base, g_dialog, target);
        Call(sub_82384198, ctx, base, 5);
        ctx.r3.u64 = 1;
        return;
      }
    }
    if (type == kKeyMessage && row >= 0) {
      const bool left = key == kKeyLeft || key == kStickLeft;
      const bool right = key == kKeyRight || key == kStickRight;
      // Ignore presses for a moment after a change: a stall reads as the
      // direction being held and would repeat it (see the VIDEO OPTIONS screen).
      using clock = std::chrono::steady_clock;
      static clock::time_point ignore_until{};
      if ((left || right) && clock::now() >= ignore_until) {
        ignore_until = clock::now() + std::chrono::milliseconds(250);
        // (MOUSE SPEED moves whatever INPUT DEVICE and Mouse Look say: the value is only used when the mouse is. It was locked before, and the menu
        // test suite found a bar that did not answer.)
        const Setting& s = Settings()[row];
        const int count = int(s.options.size());
        // A slider stops at its ends; a selector wraps round.
        const int next = g_pending[row] + (right ? 1 : -1);
        g_pending[row] = row == 1 ? std::clamp(next, 0, count - 1) : (next % count + count) % count;
        Call(sub_82384198, ctx, base, 5);
        ShowValues(ctx, base);
        ctx = entry;
      }
    }
  }
  __imp__sub_823B1C18(ctx, base);
}
