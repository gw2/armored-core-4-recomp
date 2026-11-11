// Armored Core 4 - game-specific hooks. See ac4_hooks.cpp.

#pragma once

#include <cstdint>
#include <functional>

// Control ids of the buttons added to the System menu layout (see
// ac4_menu_patch.cpp). The game's own buttons there are 0x2328-0x2331 and
// 0x2346.
inline constexpr uint32_t kAc4QuitToDesktopButtonId = 0x2400;
inline constexpr uint32_t kAc4VideoOptionsButtonId = 0x2401;

// What selecting QUIT TO DESKTOP does. Called on a game thread.
void Ac4SetQuitToDesktopHandler(std::function<void()> handler);
