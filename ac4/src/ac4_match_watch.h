// Cheat detection in the match. See match_watch.h (what is looked for) and ac4_match_watch.cpp (where the match has it).

#pragma once

#include <cstdint>
#include <string>
#include <utility>
#include <vector>

#include <rex/ppc.h>

// Every frame of a versus match, from its scene.
void Ac4WatchMatch(PPCContext& ctx, uint8_t* base, uint32_t scene);

struct Ac4Watched {
  int place = -1;                                   // this copy's pilot's place in the match: the same number on every copy (-1: not known)
  std::vector<std::pair<int, std::string>> caught;  // the places of the pilots whose games did what no game can do, and what
};
// The match is over: `results` as the game has them, for its slots; `match`: the match's data, with the ACs.
Ac4Watched Ac4WatchOver(uint8_t* base, uint32_t results, uint32_t match, uint32_t own_slot);
