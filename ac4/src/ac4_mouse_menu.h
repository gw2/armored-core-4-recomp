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
};
void Ac4MouseMenuSetHost(Ac4MouseMenuHost host);

// The window listener that sees the mouse (register it with a high priority so it can keep the clicks from
// reaching the keyboard emulation while a menu is open).
rex::ui::WindowInputListener* Ac4MouseMenuListener();

// Called very often on a game thread (from the command router hook): hover focuses the control under the
// mouse, a left click presses it (or steps a selector), the wheel moves up and down, a right click goes back.
void Ac4MouseMenuTick(PPCContext& ctx, uint8_t* base);

// Pad buttons (XInput bits) a mouse click is pressing now, to OR into player 1's pad state.
uint16_t Ac4MouseMenuButtons();
