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

REXCVAR_DECLARE(bool, ac4_log_state);
REXCVAR_DEFINE_BOOL(ac4_mouse_look, false, "AC4",
                    "The mouse aims the camera (needs the keyboard on, see INPUT DEVICE). While it is on the right "
                    "stick keys are unassigned. Set on the KEYBOARD CONFIGURATION screen, CAMERA group");

namespace {

// --- what can be bound ----------------------------------------------------------------

struct KeyInput {
  const char* label;
  const char* cvar;
  const char* standard;  // the SDK's default
  bool mouse_look_toggle = false;      // not a key: the MOUSE LOOK on/off row
  bool locked_by_mouse_look = false;   // a right stick direction: unused while the mouse aims
  int setting = 0;                     // 1 VERTICAL SPEED, 2 DEAD ZONE FIX: a choice, not a key
};

// Rows that hold a key (the others are switches and choices).
bool IsKey(const KeyInput& k) { return !k.mouse_look_toggle && k.setting == 0; }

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
        {"L3: Lock On Target", "keybind_lstick_press", "F"}}},
      {u"CAMERA",
       {{"Mouse Look", nullptr, nullptr, true, false},
        {"Right Stick Up", "keybind_rstick_up", "Up", false, true},
        {"Right Stick Down", "keybind_rstick_down", "Down", false, true},
        {"Right Stick Left", "keybind_rstick_left", "Left", false, true},
        {"Right Stick Right", "keybind_rstick_right", "Right", false, true},
        {"R3: Reset View", "keybind_rstick_press", "V,MMB"}}},
      {u"BUTTONS",
       {{"A: Right Weapon", "keybind_a", "RMB,Return"},
        {"B: Shoulder Weapon", "keybind_b", "R,Backspace"},
        {"X: Left Weapon", "keybind_x", "LMB"},
        {"Y: Over Boost", "keybind_y", "X"}}},
      {u"TRIGGERS",
       {{"LT: Boost", "keybind_left_trigger", "Space"},
        {"RT: Quick Boost", "keybind_right_trigger", "C"},
        {"LB: Switch Left Wpn", "keybind_left_shoulder", "Q"},
        {"RB: Switch Right Wpn", "keybind_right_shoulder", "E"}}},
      {u"D-PAD",
       {{"D-Pad Up", "keybind_dpad_up", "Up"},
        {"D-Pad Down", "keybind_dpad_down", "Down"},
        {"D-Pad Left", "keybind_dpad_left", "Left"},
        {"D-Pad Right", "keybind_dpad_right", "Right"}}},
      {u"START",
       {{"Start: Pause", "keybind_start", "Escape,P"}, {"Back", "keybind_back", "Tab"}}},
      {u"MOUSE",
       {{"Vertical Speed", nullptr, nullptr, false, false, 1}, {"Dead Zone Fix", nullptr, nullptr, false, false, 2}}},
  };
  return groups;
}

// The SDK's own defaults for the keys we set standards for.
const char* SdkDefault(const std::string& cvar) {
  static const std::vector<std::pair<const char*, const char*>> table = {
      {"keybind_a", "Semicolon,Space"}, {"keybind_b", "Quote,Backspace"}, {"keybind_x", "L"}, {"keybind_y", "P"},
      {"keybind_left_trigger", "Q,I"}, {"keybind_right_trigger", "E,O"}, {"keybind_left_shoulder", "1"},
      {"keybind_right_shoulder", "3"}, {"keybind_lstick_up", "W"}, {"keybind_lstick_down", "S"},
      {"keybind_lstick_left", "A"}, {"keybind_lstick_right", "D"}, {"keybind_lstick_press", "F"},
      {"keybind_rstick_up", "Up"}, {"keybind_rstick_down", "Down"}, {"keybind_rstick_left", "Left"},
      {"keybind_rstick_right", "Right"}, {"keybind_rstick_press", "K"}, {"keybind_dpad_up", "Shift+Up"},
      {"keybind_dpad_down", "Shift+Down"}, {"keybind_dpad_left", "Shift+Left"}, {"keybind_dpad_right", "Shift+Right"},
      {"keybind_back", "Z,Tab"}, {"keybind_start", "X,Return"}};
  for (const auto& [name, value] : table)
    if (cvar == name) return value;
  return nullptr;
}

std::string g_configured_start;     // the Start key as configured (before the title screen's extra Enter)
bool g_start_has_extra_enter = false;

// All inputs in one list, for the pending values.
std::vector<const KeyInput*> AllInputs() {
  std::vector<const KeyInput*> all;
  for (const Group& g : Groups())
    for (const KeyInput& k : g.inputs)
      if (IsKey(k)) all.push_back(&k);
  return all;
}

// The text shown for a key list ("Semicolon,Space" -> "SEMICOLON +1").
std::u16string Display(const std::string& keys) {
  // Every key bound to the input, shortened where the screen is narrow: "RMB / ENTER".
  std::string out;
  size_t at = 0;
  while (at <= keys.size()) {
    const size_t comma = keys.find(',', at);
    std::string key = keys.substr(at, comma == std::string::npos ? std::string::npos : comma - at);
    while (!key.empty() && key.front() == ' ') key.erase(key.begin());
    for (char& c : key) c = char(std::toupper(static_cast<unsigned char>(c)));
    if (key == "RETURN") key = "ENTER";
    else if (key == "ESCAPE") key = "ESC";
    else if (key == "BACKSPACE") key = "BKSP";
    else if (key == "SEMICOLON") key = ";";
    else if (key == "QUOTE") key = "'";
    if (!key.empty()) out += (out.empty() ? "" : " / ") + key;
    if (comma == std::string::npos) break;
    at = comma + 1;
  }
  if (out.empty()) out = "NONE";
  return std::u16string(out.begin(), out.end());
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
  for (int g = 0; g < group; ++g)
    for (const KeyInput& k : Groups()[g].inputs)
      if (IsKey(k)) ++n;
  const auto& inputs = Groups()[group].inputs;
  for (int j = 0; j < i; ++j)
    if (IsKey(inputs[j])) ++n;
  return n;
}

bool g_mouse_look = false;  // MOUSE LOOK as shown on the screen (kept with OK)

// The two choices of the MOUSE group: what each can be, and what it writes (a number in a setting).
struct ChoiceDef {
  const char* cvar;
  std::vector<std::u16string> names;
  std::vector<double> values;
  int standard;
};
const ChoiceDef& Choice(int setting) {
  static const ChoiceDef defs[3] = {
      {nullptr, {}, {}, 0},
      {"ac4_mouse_vertical", {u"0.5X", u"0.75X", u"1X", u"1.25X", u"1.5X", u"2X", u"3X"}, {0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0}, 2},
      {"ac4_mouse_deadzone", {u"OFF", u"LOW", u"MEDIUM", u"HIGH"}, {0.0, 0.15, 0.27, 0.4}, 2},
  };
  return defs[setting];
}
int g_choice[3] = {0, 2, 2};  // the chosen entry of each

int NearestChoice(int setting, double value) {
  const ChoiceDef& d = Choice(setting);
  int best = 0;
  for (size_t i = 1; i < d.values.size(); ++i)
    if (std::abs(d.values[i] - value) < std::abs(d.values[best] - value)) best = int(i);
  return best;
}

void CycleChoice(int setting, int direction) {
  const int n = int(Choice(setting).values.size());
  g_choice[setting] = ((g_choice[setting] + direction) % n + n) % n;
}

std::string Number(double v) {
  char text[32];
  std::snprintf(text, sizeof(text), "%g", v);
  return text;
}

// Whether input `k` can be changed now: the right stick directions are not while the mouse aims.
bool Locked(const KeyInput& k) { return g_mouse_look && k.locked_by_mouse_look; }

// A key name as the hint list shows it: the preferred key of the binding if it has it, else the first.
std::u16string HintKey(const char* cvar, const char* prefer) {
  const std::string value = rex::cvar::GetFlagByName(cvar);
  std::string pick, first;
  size_t at = 0;
  while (at <= value.size()) {
    const size_t comma = value.find(',', at);
    std::string key = value.substr(at, comma == std::string::npos ? std::string::npos : comma - at);
    if (first.empty()) first = key;
    if (prefer && key == prefer) pick = key;
    if (comma == std::string::npos) break;
    at = comma + 1;
  }
  if (pick.empty()) pick = first;
  for (char& c : pick) c = char(std::toupper(static_cast<unsigned char>(c)));
  if (pick == "RETURN") pick = "ENTER";
  if (pick == "ESCAPE") pick = "ESC";
  if (pick.empty()) pick = "-";
  return std::u16string(pick.begin(), pick.end());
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
    if (k.mouse_look_toggle) {
      text = u"Mouse Look: the mouse aims the camera.\nWhile on, the right stick keys are unassigned.";
    } else if (k.setting == 1) {
      text = u"Vertical Speed: how fast the camera tilts\ncompared with how fast it turns. 1X is equal.";
    } else if (k.setting == 2) {
      text = u"Dead Zone Fix: makes slow movements count.\nRaise it if they do nothing, lower it if it creeps.";
    } else if (Locked(k)) {
      text = std::u16string(k.label, k.label + std::strlen(k.label)) + u": not used while Mouse Look is on.\nTurn Mouse Look off to set it.";
    } else {
      text = std::u16string(k.label, k.label + std::strlen(k.label)) + u": the key for this input.\nEnter changes it (Esc cancels).";
    }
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
  std::string shown;  // (for the menu test suite, ac4_log_state: the whole group as the screen shows it, in one line)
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
    if (used) {
      const KeyInput& k = group.inputs[i];
      if (k.mouse_look_toggle) value = g_mouse_look ? u"ON" : u"OFF";
      else if (k.setting) value = Choice(k.setting).names[g_choice[k.setting]];
      else if (Locked(k)) value = u"MOUSE";
      else value = g_capturing == row ? u"PRESS A KEY" : Display(g_pending[FlatIndex(g_group, i)]);
    }
    SetText(ctx, base, g_scratch + kScratchValueNames + uint32_t(row) * 0x20, value);
    if (used) shown += std::string(group.inputs[i].label) + " = " + std::string(value.begin(), value.end()) + "; ";
  }
  if (REXCVAR_GET(ac4_log_state))
    REXLOG_INFO("[ac4] keyboard keys: group {}: {}", std::string(group.name, group.name + std::char_traits<char16_t>::length(group.name)), shown);
  SetText(ctx, base, g_scratch + kScratchTypeName, u"KEYBOARD");
  // The keyboard keys that do these things now (the keys bound to the pad buttons the screen answers to).
  const std::u16string hints[5] = {
      u"ENTER   Change the key",
      u"ESC   Cancel a change",
      HintKey("keybind_left_shoulder", nullptr) + u" / " + HintKey("keybind_right_shoulder", nullptr) + u"   Change group",
      HintKey("keybind_lstick_up", nullptr) + u" / " + HintKey("keybind_lstick_down", nullptr) + u"   Choose input",
      HintKey("keybind_a", "Return") + u"   Press OK or DEFAULT"};
  for (int line = 0; line < 5; ++line) SetText(ctx, base, g_scratch + kScratchHintNames + uint32_t(line) * 0x20, hints[line]);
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
  g_mouse_look = rex::cvar::GetFlagByName("ac4_mouse_look") == "true";
  for (int s = 1; s <= 2; ++s) {
    try {
      g_choice[s] = NearestChoice(s, std::stod(rex::cvar::GetFlagByName(Choice(s).cvar)));
    } catch (...) {
      g_choice[s] = Choice(s).standard;
    }
  }
}

// Turns MOUSE LOOK on or off. Turning it off gives back the standard key to a right stick direction that was
// left unassigned.
void ToggleMouseLook() {
  g_mouse_look = !g_mouse_look;
  if (g_mouse_look) return;
  const auto all = AllInputs();
  for (size_t i = 0; i < all.size(); ++i) {
    if (all[i]->locked_by_mouse_look && g_pending[i].empty()) g_pending[i] = all[i]->standard;
  }
}

void CloseDialog(PPCContext& ctx, uint8_t* base) {
  Call(sub_82380180, ctx, base, g_scene + kSceneDialogList, 0xFFFFFFFFu, 0);
}

}  // namespace

void Ac4KeysMenuSetHost(Ac4KeysHost host) { g_host = std::move(host); }
void Ac4KeysMenuSetAvailable(bool available) { g_available = available; }

void Ac4KeysApplyDefaultBindings() {
  // A key still set to the SDK's own default gets this port's standard (the layout on the screen, made for
  // this game). One that has been changed, or saved with other keys, is left alone.
  for (const KeyInput* k : AllInputs()) {
    const char* sdk = SdkDefault(k->cvar);
    if (sdk && rex::cvar::GetFlagByName(k->cvar) == sdk) rex::cvar::SetFlagByName(k->cvar, k->standard);
  }
  // The title screen wants Start and A does nothing there, so Enter counts as Start until the title screen has
  // been passed; after that Enter is Confirm (A) like in any menu.
  g_configured_start = rex::cvar::GetFlagByName("keybind_start");
  if (g_configured_start.find("Return") == std::string::npos) {
    rex::cvar::SetFlagByName("keybind_start", g_configured_start + ",Return");
    g_start_has_extra_enter = true;
  }
}

void Ac4KeysTitlePassed() {
  if (!g_start_has_extra_enter) return;
  rex::cvar::SetFlagByName("keybind_start", g_configured_start);
  g_start_has_extra_enter = false;
}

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
// the arrow keys and so on drive the menu, so a key can be changed without a pad), and Enter is the
// only key that counts as Start: by default X is bound to Start as well, and pressing it here would
// begin a key change. Both go back to what they were when the screen closes. Safe to call twice.
void ForceKeyboard(bool on) {
  static bool forced = false;
  static std::string previous = "false", previous_start = "X,Return";
  if (on && !forced) {
    previous = rex::cvar::GetFlagByName("mnk_mode");
    previous_start = rex::cvar::GetFlagByName("keybind_start");
    rex::cvar::SetFlagByName("mnk_mode", "true");
    rex::cvar::SetFlagByName("keybind_start", "Return");
    forced = true;
  } else if (!on && forced) {
    rex::cvar::SetFlagByName("mnk_mode", previous);
    rex::cvar::SetFlagByName("keybind_start", previous_start);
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
    const bool on_input = row >= 1 && row - 1 < int(Groups()[g_group].inputs.size());
    if (g_capturing < 0 && clock::now() >= g_ignore_until && on_input &&
        (Groups()[g_group].inputs[row - 1].mouse_look_toggle || Groups()[g_group].inputs[row - 1].setting != 0)) {
      g_ignore_until = clock::now() + std::chrono::milliseconds(300);
      const KeyInput& in = Groups()[g_group].inputs[row - 1];
      if (in.mouse_look_toggle) ToggleMouseLook(); else CycleChoice(in.setting, 1);
      Call(sub_82384198, ctx, base, 5);
      ShowAll(ctx, base);
    } else if (g_capturing < 0 && clock::now() >= g_ignore_until && on_input && Locked(Groups()[g_group].inputs[row - 1])) {
      g_ignore_until = clock::now() + std::chrono::milliseconds(300);  // not used while the mouse aims: nothing to change
    } else if (g_capturing < 0 && clock::now() >= g_ignore_until && on_input && g_host.capture_key) {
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
    g_open = false;
    ForceKeyboard(false);  // back to the INPUT DEVICE and Start key settings before the new keys are applied
    std::vector<std::pair<std::string, std::string>> file;
    const auto all = AllInputs();
    for (size_t i = 0; i < all.size(); ++i) {
      // While the mouse aims, the right stick directions are unassigned.
      const std::string value = g_mouse_look && all[i]->locked_by_mouse_look ? std::string() : g_pending[i];
      rex::cvar::SetFlagByName(all[i]->cvar, value);
      file.emplace_back(all[i]->cvar, "\"" + value + "\"");
    }
    const std::string look = g_mouse_look ? "true" : "false";
    rex::cvar::SetFlagByName("ac4_mouse_look", look);
    file.emplace_back("ac4_mouse_look", look);
    // The mouse only aims when the keyboard is on.
    const std::string mouse = (g_mouse_look && rex::cvar::GetFlagByName("mnk_mode") == "true") ? "true" : "false";
    rex::cvar::SetFlagByName("mnk_mouse", mouse);
    file.emplace_back("mnk_mouse", mouse);
    for (int s = 1; s <= 2; ++s) {
      const std::string value = Number(Choice(s).values[g_choice[s]]);
      rex::cvar::SetFlagByName(Choice(s).cvar, value);
      file.emplace_back(Choice(s).cvar, value);
    }
    if (g_host.save_settings) g_host.save_settings(std::move(file));
    REXLOG_INFO("[ac4] keyboard keys: keys kept and saved");
    CloseDialog(ctx, base);
    return true;
  }
  if (control_id == kDefaultButton) {
    const auto all = AllInputs();
    for (size_t i = 0; i < all.size(); ++i) g_pending[i] = all[i]->standard;
    g_mouse_look = false;  // the default is off
    for (int s = 1; s <= 2; ++s) g_choice[s] = Choice(s).standard;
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
        // (the highlight on a row this group does not have goes to its last one)
        if (const int rows = int(Groups()[g_group].inputs.size()); row > rows) Call(sub_824A6C08, ctx, base, g_dialog, kAc4KeysRowButtonBase + uint32_t(rows));
        Call(sub_82384198, ctx, base, 5);
        ShowAll(ctx, base);
      }
    } else if ((left || right) && row >= 1 && row - 1 < int(Groups()[g_group].inputs.size()) &&
               (Groups()[g_group].inputs[row - 1].mouse_look_toggle || Groups()[g_group].inputs[row - 1].setting != 0)) {
      static clock::time_point settle{};  // a switch or choice: left and right change it
      if (clock::now() >= settle) {
        settle = clock::now() + std::chrono::milliseconds(250);
        const KeyInput& in = Groups()[g_group].inputs[row - 1];
        if (in.mouse_look_toggle) ToggleMouseLook(); else CycleChoice(in.setting, right ? 1 : -1);
        Call(sub_82384198, ctx, base, 5);
        ShowAll(ctx, base);
      }
      ctx.r3.u64 = 0;
      ctx.lr = lr;
      return true;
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
    if (i >= 0 && i < int(Groups()[g_group].inputs.size()) && !Groups()[g_group].inputs[i].mouse_look_toggle)
      g_pending[FlatIndex(g_group, i)] = *key;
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
