// Armored Core 4 - ONLINE: matches over the internet through the matchmaking server. See ac4_online.cpp.
//
// The MULTIPLAYER menu's "Xbox Live" button is ONLINE: it asks for the matchmaking server with the connect form and goes on to the
// SYSTEM LINK screen, whose session search then goes to the host the server brought instead of a LAN broadcast.

#pragma once

#include <cstdint>
#include <string>

#include <rex/ppc.h>

// True from pressing ONLINE until the player presses SYSTEM LINK itself.
bool Ac4OnlineActive();
// The game has closed its last socket: ONLINE is over, and its connection with it.
void Ac4OnlineNetworkStopped();
// Called from the pad read on a game thread (presses SYSTEM LINK once the keyboard is closed).
void Ac4OnlineTick(PPCContext& ctx, uint8_t* base);
// A button press on a dialog (dialog, id), from the mouse code: true when ONLINE took it (the game must not press it).
bool Ac4OnlineButton(uint8_t* base, uint32_t dialog, uint32_t id);

// The name of the pilot whose data is in use in the MULTIPLAYER menus, as a gamertag (at most 15 letters; empty: no name).
std::string Ac4PilotName();
