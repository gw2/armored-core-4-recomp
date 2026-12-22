// Armored Core 4 - mouse control of the menus. See ac4_mouse_menu.cpp.

#pragma once

#include <cstdint>
#include <functional>
#include <utility>

#include <rex/ppc.h>

namespace rex::ui {
class WindowInputListener;
}

struct Ac4MouseMenuHost {
  // The window's size in pixels (the menus are drawn 16:9 in the middle of it).
  std::function<std::pair<uint32_t, uint32_t>()> window_size;
  // Hides the pointer and lets it move without end (true), or gives it back (false).
  std::function<void(bool)> free_mouse;
};
void Ac4MouseMenuSetHost(Ac4MouseMenuHost host);

// The window listener that sees the mouse (register it with a high priority so it can keep the clicks from
// reaching the keyboard emulation while a menu is open).
rex::ui::WindowInputListener* Ac4MouseMenuListener();

// Called very often on a game thread (from the command router hook): hover focuses the control under the
// mouse, a left click presses it (or steps a selector), the wheel moves up and down, a right click goes back.
void Ac4MouseMenuTick(PPCContext& ctx, uint8_t* base);
// Is one of the game's messages or questions up, over whatever menu?
bool Ac4MouseMenuPromptUp(const uint8_t* base);

// Called after the game has turned the frame's pad presses into messages: gives it the mouse's queued keys the same way.
void Ac4MouseMenuFrameKeys(PPCContext& ctx, uint8_t* base, uint32_t app);

// APPLY DECAL (PAINT, DECAL: the decal on the AC, moved and sized) is up: the mouse works on the part and the decal, there is no pointer.
bool Ac4MouseMenuApplyDecal();

// The list of LEADERBOARDS' ranking while it is the screen in front, or 0.
uint32_t Ac4RankingList(const uint8_t* base);
