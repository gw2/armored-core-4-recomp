// Armored Core 4 - the KEYBOARD CONFIGURATION screen.
//
// The SDK's keyboard emulation presses the pad's buttons for keys, set by
// `keybind_*` settings (`keybind_a = "Semicolon,Space"`). This screen shows and
// changes them from the game's own menus, laid out like KEY CONFIGURATION: a
// group selector on top (LEFT STICK, RIGHT STICK, BUTTONS, ...) and a row for
// each pad input in the group, with its key beside it. Pressing A on a row
// asks for a key; pressing the new key (Esc cancels) puts it in the row.
//
// The screen is a dialog added to the System layout (see ac4_menu_patch.cpp),
// made and driven the same way as VIDEO OPTIONS (ac4_video_menu.cpp). Changes
// are held until OK, which applies them and writes them to ac4.toml; the back
// command drops them; DEFAULT selects the standard keys. Applying them only on
// OK matters here: binding the key you are using to something else would
// otherwise take effect at once.

#include "ac4_keys_menu.h"

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstring>
#include <mutex>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>

#include "ac4_video_menu.h"

REX_EXTERN(sub_821F6198);  // operator new(size, file, line)
REX_EXTERN(sub_824A6230);  // dialog base constructor(dialog, id)
REX_EXTERN(sub_82382A48);  // bind dialog to layout(resource, dialog, name, owner)
REX_EXTERN(sub_823800D0);  // dialog list: add(list, dialog)
REX_EXTERN(sub_823800E0);  // dialog list: open(list, dialog, help id, -1, 0)
REX_EXTERN(sub_82380180);  // dialog list: close(list, -1, 0)
REX_EXTERN(sub_824A6C08);  // dialog: focus control(dialog, id)
REX_EXTERN(sub_824A7458);  // dialog: set text(dialog, name, text)
REX_EXTERN(sub_824A43B0);  // dialog base message handler(dialog, message)
REX_EXTERN(sub_822F6B50);  // dialog deleting destructor(dialog, 1)
REX_EXTERN(sub_82384198);  // play a menu sound(id)
REX_EXTERN(sub_824A6FE0);  // dialog: find an object by name (ASCII)(dialog, name) -> object
REX_EXTERN(sub_824A7B60);  // object: show (non-zero) or hide (0)(object, flag)

namespace {

// --- what can be bound ----------------------------------------------------------------

struct KeyInput {
  const char* label;
  const char* cvar;
  const char* standard;  // the SDK's default
};

struct Group {
  const char16_t* name;
  std::vector<KeyInput> inputs;
};

const std::vector<Group>& Groups() {
  static const std::vector<Group> groups = {
      {u"MOVE",
       {{"Left Stick Up", "keybind_lstick_up", "W"},
        {"Left Stick Down", "keybind_lstick_down", "S"},
        {"Left Stick Left", "keybind_lstick_left", "A"},
        {"Left Stick Right", "keybind_lstick_right", "D"},
        {"Left Stick Press", "keybind_lstick_press", "F"}}},
      {u"CAMERA",
       {{"Right Stick Up", "keybind_rstick_up", "Up"},
        {"Right Stick Down", "keybind_rstick_down", "Down"},
        {"Right Stick Left", "keybind_rstick_left", "Left"},
        {"Right Stick Right", "keybind_rstick_right", "Right"},
        {"Right Stick Press", "keybind_rstick_press", "K"}}},
      {u"BUTTONS",
       {{"A Button", "keybind_a", "Semicolon,Space"},
        {"B Button", "keybind_b", "Quote,Backspace"},
        {"X Button", "keybind_x", "L"},
        {"Y Button", "keybind_y", "P"}}},
      {u"TRIGGERS",
       {{"Left Trigger", "keybind_left_trigger", "Q,I"},
        {"Right Trigger", "keybind_right_trigger", "E,O"},
        {"Left Bumper", "keybind_left_shoulder", "1"},
        {"Right Bumper", "keybind_right_shoulder", "3"}}},
      {u"D-PAD",
       {{"D-Pad Up", "keybind_dpad_up", "Shift+Up"},
        {"D-Pad Down", "keybind_dpad_down", "Shift+Down"},
        {"D-Pad Left", "keybind_dpad_left", "Shift+Left"},
        {"D-Pad Right", "keybind_dpad_right", "Shift+Right"}}},
      {u"START",
       {{"Start", "keybind_start", "X,Return"}, {"Back", "keybind_back", "Z,Tab"}}},
  };
  return groups;
}

// All inputs in one list, for the pending values.
std::vector<const KeyInput*> AllInputs() {
  std::vector<const KeyInput*> all;
  for (const Group& g : Groups())
    for (const KeyInput& k : g.inputs) all.push_back(&k);
  return all;
}

// The text shown for a key list ("Semicolon,Space" -> "SEMICOLON +1").
std::u16string Display(const std::string& keys) {
  const size_t comma = keys.find(',');
  std::string first = keys.substr(0, comma);
  for (char& c : first) c = char(std::toupper(static_cast<unsigned char>(c)));
  if (first.empty()) first = "NONE";
  if (comma != std::string::npos) first += " +" + std::to_string(std::count(keys.begin(), keys.end(), ',')) ;
  return std::u16string(first.begin(), first.end());
}

// --- guest memory helpers -------------------------------------------------------------

uint32_t Load32(uint8_t* base, uint32_t addr) {
  const uint8_t* p = base + addr;
  return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) | (uint32_t(p[2]) << 8) | uint32_t(p[3]);
}
void Store32(uint8_t* base, uint32_t addr, uint32_t v) {
  uint8_t* p = base + addr;
  p[0] = uint8_t(v >> 24);
  p[1] = uint8_t(v >> 16);
  p[2] = uint8_t(v >> 8);
  p[3] = uint8_t(v);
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

template <typename Fn>
uint32_t Call(Fn fn, PPCContext& ctx, uint8_t* base, uint32_t a = 0, uint32_t b = 0, uint32_t c = 0,
              uint32_t d = 0, uint32_t e = 0) {
  ctx.r3.u64 = a;
  ctx.r4.u64 = b;
  ctx.r5.u64 = c;
  ctx.r6.u64 = d;
  ctx.r7.u64 = e;
  fn(ctx, base);
  return ctx.r3.u32;
}

// --- state ----------------------------------------------------------------------------

constexpr uint32_t kDialogClassVtable = 0x82030B98;  // the Regulations dialog's class
constexpr uint32_t kSceneSourceFile = 0x82030BF0;
constexpr uint32_t kOkButton = 0x232F, kDefaultButton = 0x2331;
constexpr uint32_t kSceneDialogList = 0x4CC, kSceneResource = 0x18;
constexpr uint32_t kHelpBar = 0x4C6;

// Scratch memory in the guest: the dialog's name, the object names to set
// (label "obj1_k", value "valuek", 0x20 apart) and a buffer for text.
constexpr uint32_t kScratchSize = 0x1000;
constexpr uint32_t kScratchDialogName = 0x000;
constexpr uint32_t kScratchLabelNames = 0x040;  // rows 0..5
constexpr uint32_t kScratchValueNames = 0x140;  // rows 0..5
constexpr uint32_t kScratchHelpName = 0x240;  // L"LineText", the help box
constexpr uint32_t kScratchTypeName = 0x280;  // L"Type", the key type label
constexpr uint32_t kScratchHintNames = 0x400;  // L"KeyHint0".."KeyHint4", 0x20 apart: the controls listed in the right panel
constexpr uint32_t kScratchRowParts = 0x500;  // ASCII names of each row's four objects, 0x20 apart, 0x80 per row
constexpr uint32_t kScratchText = 0x300;

constexpr char16_t kHelp[] =
    u"Enter, then press the new key (Esc cancels).\n"
    u"OK keeps the keys.";
constexpr char16_t kHelpCapturing[] = u"Press the key to use.\nEsc cancels.";

bool g_available = false;
Ac4KeysHost g_host;
uint32_t g_scratch = 0;
uint32_t g_scene = 0;
uint32_t g_dialog = 0;
bool g_open = false;
int g_group = 0;
std::vector<std::string> g_pending;  // the key list of each input, not yet applied
int g_capturing = -1;                // the input being rebound, or -1

std::mutex g_captured_mutex;
std::optional<std::string> g_captured;  // from the UI thread: the key, "" if cancelled

std::chrono::steady_clock::time_point g_ignore_until{};

uint32_t SetText(PPCContext& ctx, uint8_t* base, uint32_t object_name, std::u16string_view text) {
  StoreWide(base, g_scratch + kScratchText, text);
  return Call(sub_824A7458, ctx, base, g_dialog, object_name, g_scratch + kScratchText);
}

// Index into the all-inputs list of group g's i-th input.
int FlatIndex(int group, int i) {
  int n = 0;
  for (int g = 0; g < group; ++g) n += int(Groups()[g].inputs.size());
  return n + i;
}

int g_help_row = -2;  // the row whose help text is showing

int FocusedRow(uint8_t* base);

// The help box: what the focused row is, or the capture prompt.
void ShowHelp(PPCContext& ctx, uint8_t* base) {
  if (!g_scratch || !g_dialog) return;
  const int row = FocusedRow(base);
  g_help_row = row;
  std::u16string text;
  if (g_capturing >= 0) {
    text = kHelpCapturing;
  } else if (row >= 1 && row - 1 < int(Groups()[g_group].inputs.size())) {
    const KeyInput& k = Groups()[g_group].inputs[row - 1];
    text = std::u16string(k.label, k.label + std::strlen(k.label)) + u": the key for this input.\nEnter changes it (Esc cancels).";
  } else {
    text = kHelp;
  }
  SetText(ctx, base, g_scratch + kScratchHelpName, text);
}

// Shows or hides one key row (its bar, button, name and key text). The game hides rows it has no use for
// the same way: look the object up by name, then set its visible flag.
void SetRowVisible(PPCContext& ctx, uint8_t* base, int row, bool visible) {
  for (int i = 0; i < 4; ++i) {
    const uint32_t name = g_scratch + kScratchRowParts + uint32_t(row - 1) * 0x80 + uint32_t(i) * 0x20;
    const uint32_t object = Call(sub_824A6FE0, ctx, base, g_dialog, name);
    if (object) Call(sub_824A7B60, ctx, base, object, visible ? 1 : 0);
  }
}

void ShowAll(PPCContext& ctx, uint8_t* base) {
  if (!g_scratch || !g_dialog) return;
  const Group& group = Groups()[g_group];
  SetText(ctx, base, g_scratch + kScratchValueNames, group.name);
  for (int row = 1; row < kAc4KeysRowCount; ++row) {
    const int i = row - 1;
    const bool used = i < int(group.inputs.size());
    SetRowVisible(ctx, base, row, used);
    const uint32_t label_result =
        SetText(ctx, base, g_scratch + kScratchLabelNames + uint32_t(row) * 0x20,
                used ? std::u16string(group.inputs[i].label, group.inputs[i].label + std::strlen(group.inputs[i].label))
                     : std::u16string());
    if (row == 1) REXLOG_INFO("[ac4] keyboard keys: label row 1 set -> {:08X}", label_result);
    std::u16string value;
    if (used) value = g_capturing == row ? u"PRESS A KEY" : Display(g_pending[FlatIndex(g_group, i)]);
    SetText(ctx, base, g_scratch + kScratchValueNames + uint32_t(row) * 0x20, value);
  }
  SetText(ctx, base, g_scratch + kScratchTypeName, u"KEYBOARD");
  static constexpr const char16_t* kHintLines[5] = {u"ENTER   Change the key", u"ESC   Cancel a change", u"LB / RB   Change group",
                                                    u"UP / DOWN   Choose input", u"OK   Keep the keys"};
  for (int line = 0; line < 5; ++line) SetText(ctx, base, g_scratch + kScratchHintNames + uint32_t(line) * 0x20, kHintLines[line]);
  ShowHelp(ctx, base);
}

int FocusedRow(uint8_t* base) {
  const uint32_t control = Load32(base, g_dialog + 0x68);
  if (!control) return -1;
  const uint32_t id = Load32(base, control + 4);
  return id >= kAc4KeysRowButtonBase && id < kAc4KeysRowButtonBase + kAc4KeysRowCount
             ? int(id - kAc4KeysRowButtonBase)
             : -1;
}

void LoadPending() {
  g_pending.clear();
  for (const KeyInput* k : AllInputs()) g_pending.push_back(rex::cvar::GetFlagByName(k->cvar));
}

void CloseDialog(PPCContext& ctx, uint8_t* base) {
  Call(sub_82380180, ctx, base, g_scene + kSceneDialogList, 0xFFFFFFFFu, 0);
}

}  // namespace

void Ac4KeysMenuSetHost(Ac4KeysHost host) { g_host = std::move(host); }
void Ac4KeysMenuSetAvailable(bool available) { g_available = available; }

void Ac4KeysMenuOnSceneSetup(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  if (!g_available) return;
  if (!g_scratch) {
    g_scratch = Call(sub_821F6198, ctx, base, kScratchSize, kSceneSourceFile, 1);
    if (!g_scratch) return;
    std::memset(base + g_scratch, 0, kScratchSize);
    std::memcpy(base + g_scratch + kScratchDialogName, kAc4KeysDialogName, sizeof(kAc4KeysDialogName));
    for (int row = 0; row < kAc4KeysRowCount; ++row) {
      std::u16string label = u"KeyLabel";
      label.push_back(char16_t(u'0' + row));
      StoreWide(base, g_scratch + kScratchLabelNames + uint32_t(row) * 0x20, label);
      std::u16string value = u"KeyValue";
      value.push_back(char16_t(u'0' + row));
      if (row == 0) value = u"Category";
      StoreWide(base, g_scratch + kScratchValueNames + uint32_t(row) * 0x20, value);
    }
    StoreWide(base, g_scratch + kScratchHelpName, u"LineText");
    StoreWide(base, g_scratch + kScratchTypeName, u"Type");
    for (int line = 0; line < 5; ++line) {
      std::u16string hint = u"KeyHint";
      hint.push_back(char16_t(u'0' + line));
      for (int row = 1; row < kAc4KeysRowCount; ++row) {
      const std::string r = std::to_string(row);
      const std::string names[4] = {"formspr7_k" + r, "REGULATION_k" + r, "KeyLabel" + r, "KeyValue" + r};
      for (int i = 0; i < 4; ++i) {
        char* dst = reinterpret_cast<char*>(base + g_scratch + kScratchRowParts + uint32_t(row - 1) * 0x80 + uint32_t(i) * 0x20);
        std::memcpy(dst, names[i].c_str(), names[i].size() + 1);
      }
    }
    StoreWide(base, g_scratch + kScratchHintNames + uint32_t(line) * 0x20, hint);
    }
  }
  const uint32_t dialog = Call(sub_821F6198, ctx, base, 0x140, kSceneSourceFile, 1);
  if (!dialog) return;
  const uint64_t result = ctx.r3.u64;
  Call(sub_824A6230, ctx, base, dialog, kAc4KeysDialogId);
  Store32(base, dialog, kDialogClassVtable);
  Store32(base, dialog + 0x138, 0);
  Store32(base, dialog + 0x13C, 0);
  Call(sub_82382A48, ctx, base, scene + kSceneResource, dialog, g_scratch + kScratchDialogName, scene);
  Call(sub_823800D0, ctx, base, scene + kSceneDialogList, dialog);
  g_scene = scene;
  g_dialog = dialog;
  ctx.r3.u64 = result;
  REXLOG_INFO("[ac4] keyboard keys: dialog {:08X} added to the System screen {:08X}", dialog, scene);
}

namespace {
// While this screen is open the keyboard works even if INPUT DEVICE is set to CONTROLLER (Enter,
// the arrow keys and so on drive the menu, so a key can be changed without a pad). The setting
// goes back to what it was when the screen closes. Safe to call twice.
void ForceKeyboard(bool on) {
  static bool forced = false;
  static std::string previous = "false";
  if (on && !forced) {
    previous = rex::cvar::GetFlagByName("mnk_mode");
    rex::cvar::SetFlagByName("mnk_mode", "true");
    forced = true;
  } else if (!on && forced) {
    rex::cvar::SetFlagByName("mnk_mode", previous);
    forced = false;
  }
}

}  // namespace

void Ac4KeysMenuOnSceneTeardown(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  if (g_dialog && scene == g_scene) {
    if (g_capturing >= 0 && g_host.cancel_capture) g_host.cancel_capture();
    Call(sub_822F6B50, ctx, base, g_dialog, 1);
    g_dialog = 0;
    g_scene = 0;
    g_open = false;
    ForceKeyboard(false);
    g_capturing = -1;
  }
}

namespace {
std::chrono::steady_clock::time_point g_busy_until{};
}  // namespace

bool Ac4KeysMenuBusy() { return g_open || std::chrono::steady_clock::now() < g_busy_until; }

bool Ac4KeysMenuOnCommand(PPCContext& ctx, uint8_t* base, uint32_t control_id, uint32_t code) {
  constexpr uint32_t kBackCommand = 0x8084, kButtonPressed = 0x8036;
  if (!g_dialog) return false;
  if (g_open) g_busy_until = std::chrono::steady_clock::now() + std::chrono::milliseconds(1200);
  // The button on CONTROL OPTIONS: open the screen.
  if (control_id == kAc4KeysOpenButtonId && (code >> 16) == kButtonPressed) {
    LoadPending();
    g_group = 0;
    g_capturing = -1;
    Call(sub_824A6C08, ctx, base, g_dialog, kAc4KeysRowButtonBase + 1);
    ShowAll(ctx, base);
    Call(sub_823800E0, ctx, base, g_scene + kSceneDialogList, g_dialog, kHelpBar, 0xFFFFFFFFu, 0);
    g_open = true;
    ForceKeyboard(true);
    REXLOG_INFO("[ac4] keyboard keys: opened");
    return true;
  }
  if (!g_open) return false;
  if (control_id == 0x8000 && code == 0) {
    using clock = std::chrono::steady_clock;
    const int row = FocusedRow(base);
    if (g_capturing < 0 && clock::now() >= g_ignore_until && row >= 1 && row - 1 < int(Groups()[g_group].inputs.size()) &&
        g_host.capture_key) {
      g_ignore_until = clock::now() + std::chrono::milliseconds(300);
      g_capturing = row;
      g_host.capture_key([](std::string name) {
        std::lock_guard<std::mutex> lock(g_captured_mutex);
        g_captured = std::move(name);
      });
      Call(sub_82384198, ctx, base, 5);
      ShowAll(ctx, base);
    }
    return true;  // swallowed either way: no KEY GUIDE here
  }
  if (control_id == kBackCommand) {
    if (g_capturing >= 0) {  // back cancels the capture, not the screen
      if (g_host.cancel_capture) g_host.cancel_capture();
      g_capturing = -1;
      ShowAll(ctx, base);
      return true;
    }
    g_open = false;
    ForceKeyboard(false);
    REXLOG_INFO("[ac4] keyboard keys: left without keeping changes");
    return false;
  }
  if ((code >> 16) != kButtonPressed || (code & 0xFFFF) != kAc4KeysDialogId) return false;
  if (control_id == kOkButton) {
    std::vector<std::pair<std::string, std::string>> file;
    const auto all = AllInputs();
    for (size_t i = 0; i < all.size(); ++i) {
      rex::cvar::SetFlagByName(all[i]->cvar, g_pending[i]);
      file.emplace_back(all[i]->cvar, "\"" + g_pending[i] + "\"");
    }
    if (g_host.save_settings) g_host.save_settings(std::move(file));
    g_open = false;
    ForceKeyboard(false);
    REXLOG_INFO("[ac4] keyboard keys: keys kept and saved");
    CloseDialog(ctx, base);
    return true;
  }
  if (control_id == kDefaultButton) {
    const auto all = AllInputs();
    for (size_t i = 0; i < all.size(); ++i) g_pending[i] = all[i]->standard;
    ShowAll(ctx, base);
    return true;
  }
  return false;
}

bool Ac4KeysMenuHandleMessage(PPCContext& ctx, uint8_t* base) {
  if (!g_open || !g_dialog || ctx.r3.u32 != g_dialog) return false;
  constexpr uint32_t kKeyMessage = 0x180;
  constexpr uint32_t kKeyA = 0x5801, kKeyLeft = 0x5812, kKeyRight = 0x5813, kStickRight = 0x5822, kStickLeft = 0x5823;
  const uint32_t message = ctx.r4.u32;
  const uint32_t type = Load32(base, message), key = Load32(base, message + 4);
  const uint64_t lr = ctx.lr;
  using clock = std::chrono::steady_clock;
  if (type == kKeyMessage) {
    // While a key is being asked for, or just after, the menu hears the same
    // key press; ignore everything.
    if (g_capturing >= 0 || clock::now() < g_ignore_until) {
      ctx.r3.u64 = 0;
      return true;
    }
    const int row = FocusedRow(base);
    // Up from OK or DEFAULT: the game has no link back to the rows (its own list code did that), and the
    // number of rows changes with the group, so go to the last visible one here.
    constexpr uint32_t kKeyUp = 0x5810, kStickUp = 0x5820;
    if (row < 0 && (key == kKeyUp || key == kStickUp)) {
      const int rows = int(Groups()[g_group].inputs.size());
      if (rows > 0) {
        Call(sub_824A6C08, ctx, base, g_dialog, kAc4KeysRowButtonBase + uint32_t(rows));
        Call(sub_82384198, ctx, base, 5);
        ctx.r3.u64 = 0;
        ctx.lr = lr;
        return true;
      }
    }
    const bool left = key == kKeyLeft || key == kStickLeft, right = key == kKeyRight || key == kStickRight;
    // The bumpers change the key group (the game's "< MOVE >" box); left and right do nothing here.
    constexpr uint32_t kKeyRightBumper = 0x5804, kKeyLeftBumper = 0x5805;
    const bool next_group = key == kKeyRightBumper, previous_group = key == kKeyLeftBumper;
    if (next_group || previous_group) {
      static clock::time_point settle{};
      if (clock::now() >= settle) {
        settle = clock::now() + std::chrono::milliseconds(250);
        const int count = int(Groups().size());
        g_group = ((g_group + (next_group ? 1 : -1)) % count + count) % count;
        Call(sub_82384198, ctx, base, 5);
        ShowAll(ctx, base);
      }
    } else if (row >= 1 && key == kKeyA) {
      ctx.r3.u64 = 0;  // A does nothing on a key row here: Enter changes the key
      ctx.lr = lr;
      return true;
    }
  }
  const uint32_t result = Call(sub_824A43B0, ctx, base, g_dialog, message);
  ctx.r3.u64 = result;
  ctx.lr = lr;
  return true;
}

void Ac4KeysMenuTick(PPCContext& ctx, uint8_t* base) {
  if (g_open && g_capturing < 0 && g_dialog && FocusedRow(base) != g_help_row) {
    const uint64_t r3 = ctx.r3.u64, r4 = ctx.r4.u64, r5 = ctx.r5.u64, lr = ctx.lr;
    ShowHelp(ctx, base);
    ctx.r3.u64 = r3; ctx.r4.u64 = r4; ctx.r5.u64 = r5; ctx.lr = lr;
  }
  if (g_capturing < 0) return;
  std::optional<std::string> key;
  {
    std::lock_guard<std::mutex> lock(g_captured_mutex);
    key = std::move(g_captured);
    g_captured.reset();
  }
  if (!key) return;
  const uint64_t r3 = ctx.r3.u64, r4 = ctx.r4.u64, r5 = ctx.r5.u64, lr = ctx.lr;
  if (!key->empty() && g_dialog) {
    const int i = g_capturing - 1;
    if (i >= 0 && i < int(Groups()[g_group].inputs.size())) g_pending[FlatIndex(g_group, i)] = *key;
  }
  g_capturing = -1;
  g_ignore_until = std::chrono::steady_clock::now() + std::chrono::milliseconds(400);
  ShowAll(ctx, base);
  ctx.r3.u64 = r3;
  ctx.r4.u64 = r4;
  ctx.r5.u64 = r5;
  ctx.lr = lr;
}

// KEYBOARD KEYS sits to the right of KEY CONFIGURATION on CONTROL OPTIONS. The
// game only moves focus up and down, so left and right hop between the two.
bool Ac4KeysMenuHopFocus(PPCContext& ctx, uint8_t* base) {
  constexpr uint32_t kKeyMessage = 0x180;
  constexpr uint32_t kKeyLeft = 0x5812, kKeyRight = 0x5813, kStickRight = 0x5822, kStickLeft = 0x5823;
  constexpr uint32_t kKeyAssignId = 0x2337;
  const uint32_t dialog = ctx.r3.u32;
  const uint32_t message = ctx.r4.u32;
  if (g_available && dialog && message && Load32(base, message) == kKeyMessage) {
    const uint32_t key = Load32(base, message + 4);
    const uint32_t focused = Load32(base, dialog + 0x68);
    const uint32_t id = focused ? Load32(base, focused + 4) : 0;
    uint32_t target = 0;
    if (id == kKeyAssignId && (key == kKeyRight || key == kStickRight)) target = kAc4KeysOpenButtonId;
    if (id == kAc4KeysOpenButtonId && (key == kKeyLeft || key == kStickLeft)) target = kKeyAssignId;
    if (target) {
      Call(sub_824A6C08, ctx, base, dialog, target);
      Call(sub_82384198, ctx, base, 5);
      ctx.r3.u64 = 1;
      return true;
    }
  }
  return false;
}
