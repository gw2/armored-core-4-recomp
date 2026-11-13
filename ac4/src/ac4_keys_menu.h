// Armored Core 4 - the KEYBOARD CONFIGURATION screen. See ac4_keys_menu.cpp.

#pragma once

#include <cstdint>
#include <functional>
#include <string>
#include <utility>
#include <vector>

#include <rex/ppc.h>

// The screen is a dialog added to the System menu layout by ac4_menu_patch.cpp
// (a copy of the Regulations dialog, like VIDEO OPTIONS): a group selector on
// top and one row per key below it. These values tie the layout to the code.
inline constexpr char kAc4KeysDialogName[] = "KeyboardConfig";
inline constexpr uint32_t kAc4KeysDialogId = 0x38A;      // after VIDEO OPTIONS' 0x389
inline constexpr uint32_t kAc4KeysRowButtonBase = 0x2440;  // row i's button id is base + i
inline constexpr int kAc4KeysRowCount = 7;  // the group, then up to six inputs
// The button on CONTROL OPTIONS that opens the screen.
inline constexpr uint32_t kAc4KeysOpenButtonId = 0x2432;

// Initial row labels; rows 1 to 5 are rewritten from code for each group.
inline constexpr const char16_t* kAc4KeysRowLabels[kAc4KeysRowCount] = {u"KEY GROUP", u"", u"", u"", u"", u"", u""};

// What the screen needs from the host application.
struct Ac4KeysHost {
  // Asks for the next key the player presses. `done` is called on the UI
  // thread with the key's name as the SDK writes it ("Space", "L", "Up"), or
  // an empty string if the capture was cancelled.
  std::function<void(std::function<void(std::string)> done)> capture_key;
  // Stops a capture that is still waiting.
  std::function<void()> cancel_capture;
  // Writes settings (name, value text as it goes after the equals sign) to ac4.toml.
  std::function<void(std::vector<std::pair<std::string, std::string>>)> save_settings;
};
void Ac4KeysMenuSetHost(Ac4KeysHost host);

// Sets the standard keys (the layout on the KEYBOARD CONFIGURATION screen) for every key still on the SDK's own
// default, and lets Enter count as Start until the title screen has been passed. Call once at start-up.
void Ac4KeysApplyDefaultBindings();
// The title screen has been passed: Enter is Confirm from now on, not Start.
void Ac4KeysTitlePassed();

// Whether the patched layout (with the dialog in it) was installed.
void Ac4KeysMenuSetAvailable(bool available);

// System screen set-up and tear-down (called from the hooks in
// ac4_video_menu.cpp, which already see them): the dialog is created and
// destroyed with the screen.
void Ac4KeysMenuOnSceneSetup(PPCContext& ctx, uint8_t* base, uint32_t scene);
void Ac4KeysMenuOnSceneTeardown(PPCContext& ctx, uint8_t* base, uint32_t scene);

// The button on CONTROL OPTIONS, and the OK, DEFAULT and back commands while
// the screen is open. Returns true if the command was dealt with.
bool Ac4KeysMenuOnCommand(PPCContext& ctx, uint8_t* base, uint32_t control_id, uint32_t code);

// The dialog's message handler (sub_82349A58, hooked in ac4_video_menu.cpp).
// Returns true if the message was for this screen and has been handled.
bool Ac4KeysMenuHandleMessage(PPCContext& ctx, uint8_t* base);

// CONTROL OPTIONS message handler: left and right hop between KEY CONFIGURATION and
// KEYBOARD KEYS. Returns true if the message was used.
bool Ac4KeysMenuHopFocus(PPCContext& ctx, uint8_t* base);

// True while the keyboard screen is open and for a moment after it closes. The game repeats a
// command several times, so the repeats of the keyboard screen's back command arrive after it has
// closed and must not be taken for the back command of CONTROL OPTIONS underneath it.
bool Ac4KeysMenuBusy();

// Called often on a game thread: applies a key the host has captured.
void Ac4KeysMenuTick(PPCContext& ctx, uint8_t* base);
