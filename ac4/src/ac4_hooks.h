// Armored Core 4 - game-specific hooks. See ac4_hooks.cpp.

#pragma once

#include <utility>
#include <vector>

#include <cstdint>
#include <functional>
#include <string>

#include <rex/ppc.h>

// Control ids of the buttons added to the System menu layout (see
// ac4_menu_patch.cpp). The game's own buttons there are 0x2328-0x2331 and
// 0x2346.
inline constexpr uint32_t kAc4QuitToDesktopButtonId = 0x2400;
inline constexpr uint32_t kAc4VideoOptionsButtonId = 0x2401;

// What selecting QUIT TO DESKTOP does. Called on a game thread.
void Ac4SetQuitToDesktopHandler(std::function<void()> handler);

// What answering YES to "restart the game now?" does (see Ac4AskRestart).
void Ac4SetRestartHandler(std::function<void()> handler);
// Raises the game's yes/no prompt asking whether to restart now. Call from a
// game thread, from a handler running inside the menu system.
void Ac4AskRestart(PPCContext& ctx, uint8_t* base);

// The dialog on top of the dialog list the menus last changed, or 0 if none is open.
uint32_t Ac4TopDialog(const uint8_t* base);
// The user (0 to 3, whose controller) that plays a place: 0 the first player, 1 split-screen's second. Any controller can be either.
uint32_t Ac4PlayerUser(const uint8_t* base, uint32_t place);
// A mission or a match is played (the player's HUD is there).
bool Ac4InGameplay();
// Whether the dialog has been closed and not opened again.
bool Ac4DialogClosed(uint32_t dialog);
void Ac4DialogInUse(uint32_t dialog);  // takes the closed mark off
// Raises the yes/no prompt asking whether to leave VIDEO OPTIONS and abandon
// the changes made on it. Answering yes calls Ac4VideoMenuLeaveConfirmed.
void Ac4AskAbandonChanges(PPCContext& ctx, uint8_t* base);

// The picture is shown 16:9 in menus and movies and at the configured width
// in gameplay (see ac4_hooks.cpp). video_mode_width therefore changes while
// the game runs; these give the configured gameplay width instead.
int Ac4GameplayWidth();
void Ac4SetGameplayWidth(int width);
// Puts the right shape in place for the current state. Call once at start-up.
void Ac4ApplyPictureShape();
// Forget which dialogs are open (the System screen is being torn down).
void Ac4ResetDialogTracking();
// Called once per frame by the game's swap routine; holds menus and videos to
// 60 frames a second when a higher FRAME RATE is chosen.
void Ac4PaceFrame();

// (ac4_frameprof.cpp) What the frame rate log (ac4_log_fps) adds about a frame, and what Ac4PaceFrame tells it: how long it held the frame.
std::string Ac4FrameProfile();
void Ac4FrameHeld(uint32_t microseconds);

// Every dialog the menus have opened and not closed, as (list, dialog) pairs (testing).
std::vector<std::pair<uint32_t, uint32_t>> Ac4AllDialogs();

// A full-screen movie (the intro, cutscenes) is playing.
bool Ac4MovieActive();
