// Armored Core 4 - what the frame rate log adds about a frame. The counterpart
// of For Answer's acfa_frameprof.cpp.
//
// With --ac4_log_fps=true the game logs once a second its frame rate and, from
// here, the time step its main loop last handed on (which follows the real
// frame time, so the game's speed does not depend on the rate) and how long
// the last frame was held back.
//
// Where the two games differ: For Answer's frame function has a limiter of its
// own, a sleep the log reports. This game's (sub_8235F778, the same function
// otherwise) has none in it, and with a higher FRAME RATE the port holds menus
// and videos to 60 itself (Ac4PaceFrame in ac4_hooks.cpp). So "the limiter's
// last sleep" is that wait here, and 0 while nothing is held back (at 60, and
// in a mission at any rate).

#include <atomic>
#include <cstdint>
#include <string>

#include <fmt/format.h>

#include <rex/hook.h>
#include <rex/ppc.h>

#include "ac4_hooks.h"

namespace {
std::atomic<float> g_step{0};
std::atomic<uint32_t> g_held_us{0};
}  // namespace

// The main loop hands the frame's time step on (object, seconds).
REX_EXTERN(__imp__sub_821F9A98);
REX_HOOK_RAW(sub_821F9A98) {
  g_step.store(float(ctx.f1.f64), std::memory_order_relaxed);
  __imp__sub_821F9A98(ctx, base);
}

void Ac4FrameHeld(uint32_t microseconds) { g_held_us.store(microseconds, std::memory_order_relaxed); }

std::string Ac4FrameProfile() {
  return fmt::format(" step {:.5f}, the limiter's last sleep {} us", g_step.load(), g_held_us.load());
}
