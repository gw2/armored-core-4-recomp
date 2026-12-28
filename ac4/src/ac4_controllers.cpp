// Armored Core 4 - controller mapping list.
//
// SDL recognises common pads by itself. For the rest it needs a mapping line
// per device, and the community keeps a list of several thousand of them
// (SDL_GameControllerDB). The SDK reads that list from the file named by
// hid_mappings_file when input starts, and warns when it is missing. Fetch it
// once into the player's data folder so less common pads work.
//
// Input starts before a first-launch download can finish, so a freshly
// downloaded list takes effect from the next launch.

#include "ac4_controllers.h"
#include <rex/input/input_system.h>
#include <rex/ui/ui_event.h>
#include <rex/ui/window_listener.h>
#include <rex/ui/window.h>
#include <set>

#include <algorithm>
#include <atomic>
#include <fstream>
#include <iterator>
#include <string>
#include <system_error>
#include <vector>

#include <rex/cvar.h>
#include <rex/input/device_assignment.h>
#include <rex/logging.h>

#include "ac4_regulations.h"
#include "ac4_test_input.h"
#include "ac4_test_pad.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#endif

REXCVAR_DECLARE(int32_t, ac4_regulations_timeout);

REXCVAR_DEFINE_BOOL(ac4_background_input, true, "AC4",
                    "Keep reading the controllers when the game window is not the active window (Xbox pads and the others alike)");

REXCVAR_DEFINE_BOOL(ac4_keyboard_only, false, "AC4",
                    "Ignore controllers: only the keyboard and mouse control the game (needs mnk_mode). "
                    "Set by CONTROL OPTIONS > INPUT DEVICE > KEYBOARD");

REXCVAR_DEFINE_INT32(ac4_test_pad, -1, "AC4",
                     "Testing: this copy of the game listens to this Xbox controller only (0 to 3), as player 1. Two copies on one PC then have "
                     "a controller each (-1: off, every controller is a player). From 10 up: a private controller that only this copy "
                     "hears (tools\\testpad.ps1)");
REXCVAR_DEFINE_INT32(ac4_test_pad2, -1, "AC4",
                     "Testing, with ac4_test_pad: the controller (0 to 3, or a private one, 10 and up) that is player 2, for SPLIT-SCREEN (-1: none)");

REXCVAR_DEFINE_INT32(ac4_test_pad3, -1, "AC4", "Testing, with ac4_test_pad: a private controller (10 and up) in the third slot (-1: none)");
REXCVAR_DEFINE_INT32(ac4_test_pad4, -1, "AC4", "Testing, with ac4_test_pad: a private controller (10 and up) in the fourth slot (-1: none)");

REXCVAR_DEFINE_BOOL(ac4_auto_controller_db, true, "AC4",
                    "Download the community controller mapping list (gamecontrollerdb.txt) at "
                    "startup when it is missing");

REXCVAR_DEFINE_STRING(
    ac4_controller_db_url,
    "https://raw.githubusercontent.com/mdqinc/SDL_GameControllerDB/master/gamecontrollerdb.txt",
    "AC4", "Where to download the controller mapping list from");

namespace {

// ac4_background_input for SDL's controllers: the SDK's SDL driver drops its controllers' input whenever the window loses the focus (its own window
// listener). Once a controller of it is there, the driver stops listening to the window's focus, and is told the window has it.
// (InputSystem::DriverForDevice is private in the SDK: reached by the standard explicit-instantiation route, which may name a private member)
struct DriverForDeviceTag {
  using type = rex::input::InputDriver* (rex::input::InputSystem::*)(rex::input::DeviceId);
  friend type Member(DriverForDeviceTag);
};
template <typename Tag, typename Tag::type M>
struct Expose {
  friend typename Tag::type Member(Tag) { return M; }
};
template struct Expose<DriverForDeviceTag, &rex::input::InputSystem::DriverForDevice>;

rex::input::InputSystem* g_bg_input = nullptr;
rex::ui::Window* g_bg_window = nullptr;
std::function<void(std::function<void()>)> g_bg_on_ui;
std::set<rex::ui::WindowListener*> g_bg_done;
void KeepInBackground(const std::vector<rex::input::DeviceInfo>& devices) {
  if (!REXCVAR_GET(ac4_background_input) || !g_bg_input || !g_bg_window || !g_bg_on_ui) return;
  for (const auto& device : devices) {
    if (device.synthetic || (uint32_t(device.id) & 0xFFFF0000u) == 0x54500000u) continue;  // (the keyboard, a test's private pad)
    auto* listener = dynamic_cast<rex::ui::WindowListener*>((g_bg_input->*Member(DriverForDeviceTag{}))(device.id));
    if (!listener || !g_bg_done.insert(listener).second) continue;
    g_bg_on_ui([listener] {
      g_bg_window->RemoveListener(listener);
      rex::ui::UISetupEvent e(g_bg_window);
      listener->OnGotFocus(e);
      REXLOG_INFO("[ac4] input: controllers keep reaching the game while its window is in the background");
    });
  }
}

#ifdef _WIN32
// SDL delivers its controllers' events only while a window of the program has the focus, unless this hint says otherwise. SDL3 reads the
// environment once, when it starts, so it is set at the program's own start, before anything else runs (a value the player has set stays).
// Whether a controller still counts in the background is then ac4_background_input's to say (KeepInBackground above).
const bool g_background_hint = [] {
  if (GetEnvironmentVariableA("SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", nullptr, 0) == 0) SetEnvironmentVariableA("SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", "1");
  return true;
}();
#endif

std::atomic<bool> g_keyboard_only{false};
thread_local bool t_keyboard_aside = false;  // (Ac4SetKeyboardAside)

class Ac4DeviceAssignment final : public rex::input::DeviceAssignment {
 public:
  void OnDevicesChanged(const std::vector<rex::input::DeviceInfo>& devices) override {
    slots_.OnDevicesChanged(devices);
    KeepInBackground(devices);
    synthetic_.clear();
    for (const auto& device : devices) {
      if (device.synthetic) synthetic_.push_back(device.id);
      REXLOG_INFO("[ac4] controllers: {} ({}, id {:X}, guid '{}'{})", device.name, device.ordinal, uint64_t(device.id), device.guid,
                  device.synthetic ? ", keyboard and mouse" : "");
    }
  }
  void DevicesForUser(uint32_t user_index, std::vector<rex::input::DeviceId>& out) const override {
    AllDevicesForUser(user_index, out);
    if (t_keyboard_aside)
      std::erase_if(out, [&](rex::input::DeviceId id) { return std::find(synthetic_.begin(), synthetic_.end(), id) != synthetic_.end(); });
  }

 private:
  void AllDevicesForUser(uint32_t user_index, std::vector<rex::input::DeviceId>& out) const {
    if (const int32_t pad = REXCVAR_GET(ac4_test_pad); pad >= 0) {
      constexpr uint32_t kXInput = 0x58490000;  // ("XI", then the slot)
      out.clear();
      // (INPUT DEVICE on KEYBOARD ignores controllers: the test's pad too)
      const bool pads = !g_keyboard_only.load(std::memory_order_relaxed);
      if (user_index == 0 && pads) out.push_back(pad >= kAc4PrivatePad ? Ac4TestPadId(pad) : static_cast<rex::input::DeviceId>(kXInput + uint32_t(pad)));
      // (a copy with its own test mouse and keyboard, ac4_test_input, has the keyboard emulation as player 1 too: the real keyboard
      // never reaches it, only the test's)
      if (user_index == 0 && Ac4TestInputOn()) out.insert(out.end(), synthetic_.begin(), synthetic_.end());
      if (const int32_t pad2 = REXCVAR_GET(ac4_test_pad2); user_index == 1 && pad2 >= 0 && pads)
        out.push_back(pad2 >= kAc4PrivatePad ? Ac4TestPadId(pad2) : static_cast<rex::input::DeviceId>(kXInput + uint32_t(pad2)));
      const int32_t more = user_index == 2 ? REXCVAR_GET(ac4_test_pad3) : user_index == 3 ? REXCVAR_GET(ac4_test_pad4) : -1;
      if (more >= kAc4PrivatePad && pads) out.push_back(Ac4TestPadId(more));
      return;
    }
    if (!g_keyboard_only.load(std::memory_order_relaxed)) {
      slots_.DevicesForUser(user_index, out);
      return;
    }
    out.clear();
    if (user_index == 0) out = synthetic_;
  }

  rex::input::SlotAssignment slots_;
  std::vector<rex::input::DeviceId> synthetic_;  // the keyboard and mouse (and the stand-in device)
};

// The list is a few hundred kilobytes of text.
constexpr uintmax_t kMinSize = 50 * 1024;
constexpr uintmax_t kMaxSize = 8 * 1024 * 1024;

// A real list is plain text with one mapping per line, each tagged with its
// platform. Anything else (an error page, a truncated body) is rejected.
bool LooksLikeMappingList(const std::filesystem::path& file) {
  std::error_code ec;
  const uintmax_t size = std::filesystem::file_size(file, ec);
  if (ec || size < kMinSize || size > kMaxSize) {
    return false;
  }
  std::ifstream in(file, std::ios::binary);
  const std::string text((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
  if (text.find('\0') != std::string::npos || text.find("<html") != std::string::npos) {
    return false;
  }
  return text.find("platform:Windows") != std::string::npos;
}

}  // namespace

void Ac4KeepControllersInBackground(rex::input::InputSystem* input, rex::ui::Window* window, std::function<void(std::function<void()>)> on_ui) {
  g_bg_input = input;
  g_bg_window = window;
  g_bg_on_ui = std::move(on_ui);
}

void Ac4SetKeyboardAside(bool aside) { t_keyboard_aside = aside; }

void Ac4IgnoreVirtualControllers() {
#ifdef _WIN32
  // SDL reads its hints from the environment when it starts. Leave a value
  // the player has set themselves alone.
  constexpr char kHint[] = "SDL_GAMECONTROLLER_IGNORE_DEVICES";
  if (GetEnvironmentVariableA(kHint, nullptr, 0) == 0) {
    SetEnvironmentVariableA(kHint, "0x1234/0xBEAD");  // vJoy virtual joystick
  }
#endif
}

bool Ac4ControllerDbWanted(const std::filesystem::path& db_file) {
  std::error_code ec;
  return REXCVAR_GET(ac4_auto_controller_db) && !db_file.empty() &&
         !std::filesystem::exists(db_file, ec);
}

bool Ac4EnsureControllerDb(const std::filesystem::path& db_file) {
  if (!Ac4ControllerDbWanted(db_file)) {
    return false;
  }
  std::error_code ec;
  auto temp = db_file;
  temp += ".download";
  std::filesystem::remove(temp, ec);

  REXLOG_INFO("[ac4] controllers: no mapping list installed. Downloading it.");
  const int timeout = std::clamp(REXCVAR_GET(ac4_regulations_timeout), 3, 120);
  if (std::string why = Ac4Download(REXCVAR_GET(ac4_controller_db_url), temp, timeout, kMaxSize);
      !why.empty()) {
    std::filesystem::remove(temp, ec);
    REXLOG_WARN("[ac4] controllers: could not download the mapping list ({}).", why);
    return false;
  }
  if (!LooksLikeMappingList(temp)) {
    std::filesystem::remove(temp, ec);
    REXLOG_WARN("[ac4] controllers: the downloaded mapping list failed verification and was "
                "discarded.");
    return false;
  }
  std::filesystem::rename(temp, db_file, ec);
  if (ec) {
    std::filesystem::remove(temp, ec);
    REXLOG_WARN("[ac4] controllers: could not install the mapping list.");
    return false;
  }
  REXLOG_INFO("[ac4] controllers: downloaded and installed the mapping list (used from the next "
              "launch).");
  return true;
}

std::unique_ptr<rex::input::DeviceAssignment> Ac4MakeDeviceAssignment() {
  return std::make_unique<Ac4DeviceAssignment>();
}

void Ac4SetKeyboardOnly(bool on) { g_keyboard_only.store(on, std::memory_order_relaxed); }
