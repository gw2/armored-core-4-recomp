// Armored Core 4 - keyboard and mouse rows on the CONTROL OPTIONS screen.
// See ac4_control_menu.cpp.

#pragma once

#include <cstdint>

#include <rex/ppc.h>

// The rows are added to the game's CONTROL OPTIONS dialog ("GameOption" in the
// System layout) by ac4_menu_patch.cpp, below the auto-assist rows. These
// values tie the layout to the code.
inline constexpr uint32_t kAc4ControlDialogId = 0x386;      // the dialog's id in the game
inline constexpr uint32_t kAc4ControlDialogVtable = 0x82048FE8;  // the dialog's class
inline constexpr uint32_t kAc4ControlRowButtonBase = 0x2430;     // row i's button id is base + i
inline constexpr int kAc4ControlRowCount = 2;
// Names of the objects the code sets: the INPUT DEVICE value text, and the
// MOUSE SENSITIVITY slider's bar and the frame the bar fills.
inline constexpr char16_t kAc4ControlDeviceValueName[] = u"InputDeviceValue";
inline constexpr const char16_t* kAc4ControlRowLabels[kAc4ControlRowCount] = {u"INPUT DEVICE",
                                                                              u"MOUSE SPEED"};

// The dialog was opened (called from the dialog list hook).
void Ac4ControlMenuOnDialogOpen(PPCContext& ctx, uint8_t* base, uint32_t dialog);

// The MOUSE SPEED bar clicked or dragged: set the step nearest to t (0: the bar's left end, 1: its right).
void Ac4ControlMenuSetSpeed(PPCContext& ctx, uint8_t* base, uint32_t dialog, double t);

// Forget the dialog (the System screen is being torn down).
void Ac4ControlMenuReset();

// Called from the menu command hook (sub_824DBE60) for OK, DEFAULT and the
// back command while the dialog is open. Never consumes the command: the
// game's own handling still runs.
// Returns true when the command is answered here and the game must not see it (DEFAULT, see the .cpp).
bool Ac4ControlMenuOnCommand(PPCContext& ctx, uint8_t* base, uint32_t control_id, uint32_t code);
