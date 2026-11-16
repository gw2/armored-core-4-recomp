// Armored Core 4 - on-screen keyboard in the game's own style. See ac4_keyboard.cpp.
//
// On the console the game asks the dashboard for a keyboard (XamShowKeyboardUI) whenever a name is typed (AC NAME, player
// names). The SDK answers with a small text box that takes the PC keyboard only. This replaces that call with a keyboard
// drawn like the game's own screens, driven by the controller, the mouse and the PC keyboard.
#pragma once

#include <cstdint>

#include <rex/ui/imgui_drawer.h>

// Creates the overlay; call once from OnCreateDialogs.
void Ac4CreateKeyboardOverlay(rex::ui::ImGuiDrawer* drawer);

// True while the keyboard is up. The menus' mouse handling and pad injection stand down meanwhile.
bool Ac4KeyboardActive();

// Called from the pad read (XamInputGetState): while the keyboard is up, the pad's buttons go to it and the game sees none.
// `state` is the guest XINPUT_STATE (wButtons at +4, big-endian).
void Ac4KeyboardFilterPad(uint8_t* base, uint32_t user, uint32_t state);
