// Armored Core 4 - a test of the cheat detection: a copy that cheats. What it sends of its own match is falsified on the way out, as a changed
// game would, so everything after it (the other copy's game, the server) is the real thing. Only in the test's own build (AC4_NET_FUZZ=ON,
// tools/fuzz_build.ps1), never in one for playing.
//
//   --ac4_cheat=ap|shield|speed|clock|result|tuning|blade      (result: the match's host decides it, so only the host can cheat there)
//   --ac4_cheat=@<file>      what the file says now, or nothing: another cheat in the next match without starting the game again

#include "ac4_cheat_test.h"

#include <algorithm>
#include <bit>
#include <chrono>
#include <cmath>
#include <cstring>
#include <fstream>
#include <map>
#include <mutex>
#include <string>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/system/function_dispatcher.h>
#include <rex/system/kernel_state.h>

#include "ac4_keep_registers.h"

REXCVAR_DEFINE_STRING(ac4_cheat, "", "AC4", "Cheat in matches (testing the cheat detection): ap, shield, speed, clock, result, tuning or blade, or @ and a file that says which");

REX_EXTERN(__imp__sub_824B41F0);   // Match::Send(match, place, type, data, size): how this pilot's AC is
REX_EXTERN(__imp__sub_824B4270);   // Match::SendToAll(match, type, data, size)
REX_EXTERN(__imp__sub_8232EBB0);   // Lobby::Item: what it sends of itself
REX_EXTERN(__imp__sub_822A1460);   // Ac::Outside: whether it has left the battlefield
REX_EXTERN(sub_82216CF8);          // the battlefield, from what an AC has at +0xD0
REX_EXTERN(sub_822A3528);          // Battlefield::Inside(battlefield, matrix)

namespace {

constexpr uint32_t kState = 0x400, kStateSize = 38, kLongest = 0x80;  // (matches of two; with more pilots the form is another)
constexpr uint32_t kX = 11, kY = 15, kZ = 19, kAp = 35;
constexpr float kJump = 1200;  // metres, to a place inside the battlefield: outside it the match would be over
constexpr float kRoom = 1.5f;  // ... and half as far again is still inside
constexpr float kUp = 300;  // ... and this much higher: where the ground is low the other copy lets the AC fall, and 100 m down it is under the battlefield
constexpr double kFrom = 5;  // seconds into the match
constexpr double kJumpsTo = 35;  // ... until which it jumps (speed, blade): from then on it is where it says, so that the fight can end the match

uint32_t Get(const uint8_t* base, uint32_t a) { return uint32_t(base[a]) << 24 | uint32_t(base[a + 1]) << 16 | uint32_t(base[a + 2]) << 8 | base[a + 3]; }
void Put(uint8_t* base, uint32_t a, uint32_t v) {
  for (int i = 0; i < 4; ++i) base[a + i] = uint8_t(v >> (24 - 8 * i));
}
// The cheat now. A file is looked at five times a second.
std::string Cheat() {
  const std::string set = REXCVAR_GET(ac4_cheat);
  if (!set.starts_with('@')) return set;
  static std::mutex mutex;
  static std::string said;
  static std::chrono::steady_clock::time_point looked{};
  std::lock_guard<std::mutex> lock(mutex);
  if (const auto now = std::chrono::steady_clock::now(); now - looked > std::chrono::milliseconds(200)) {
    looked = now;
    std::string word;
    std::ifstream(set.substr(1)) >> word;
    said = word;
  }
  return said;
}
bool Is(const char* cheat) { return Cheat() == cheat; }

struct Match {
  std::chrono::steady_clock::time_point began{}, last{};
  int ap = 0;
  uint8_t blade = 0;
  bool told = false;
} g_match;

// Where each AC is, and how it can jump and still be inside the battlefield.
struct Jump {
  float x = 0, z = 0, by_x = 0, by_z = 0;
  int way = 0;  // (of the sixteen that are tried)
};
std::map<uint32_t, Jump> g_jumps;
std::mutex g_jumps_mutex;

float GetFloat(const uint8_t* base, uint32_t a) { return std::bit_cast<float>(Get(base, a)); }
void PutFloat(uint8_t* base, uint32_t a, float v) { Put(base, a, std::bit_cast<uint32_t>(v)); }

// The jump of the AC whose place is in the message at `p`.
void JumpAway(uint8_t* p) {
  const float x = GetFloat(p, kX), z = GetFloat(p, kZ);
  std::lock_guard<std::mutex> lock(g_jumps_mutex);
  const Jump* mine = nullptr;
  auto away = [&](const Jump& j) { return std::hypot(j.x - x, j.z - z); };
  for (const auto& [ac, jump] : g_jumps)
    if (!mine || away(jump) < away(*mine)) mine = &jump;
  if (!mine) return;
  PutFloat(p, kX, x + mine->by_x);
  PutFloat(p, kZ, z + mine->by_z);
  PutFloat(p, kY, GetFloat(p, kY) + kUp);
}

// Changes a message about this pilot's AC (at `p`, of `size` bytes, with room behind it). Returns its new size.
uint32_t Falsify(uint8_t* p, uint32_t size) {
  const auto now = std::chrono::steady_clock::now();
  const int ap = p[kAp] << 8 | p[kAp + 1];
  if (now - g_match.last > std::chrono::seconds(5)) {
    g_match = {};
    std::lock_guard<std::mutex> lock(g_jumps_mutex);
    g_jumps.clear();
    g_match.began = now;
  }
  g_match.last = now;
  g_match.ap = std::max(g_match.ap, ap);
  auto say = [&](int said) { p[kAp] = uint8_t(said >> 8), p[kAp + 1] = uint8_t(said); };
  if (Is("shield") && ap > 0) say(g_match.ap);
  const double t = std::chrono::duration<double>(now - g_match.began).count();
  if (t < kFrom) return size;
  if (!g_match.told) REXLOG_INFO("[ac4] cheat: '{}' begins", Cheat());
  g_match.told = true;
  if (Is("ap") && ap > 0) say(std::min(ap + 20000, 65535));
  if (Is("clock")) Put(p, 0, Get(p, 0) + uint32_t((t - kFrom) * 1000));  // (twice as fast)
  const bool jumps = t < kJumpsTo;
  if (jumps && ((Is("speed") && int(t) % 6 >= 3) || Is("blade"))) JumpAway(p);
  // (a hit with a blade: a flag, and at the end a number that goes up. Behind it nothing else may be)
  if (jumps && Is("blade") && int(t * 10) % 10 == 0 && !(p[5] & 3) && !(p[6] & 0x80)) {
    p[6] |= 0x80;
    p[size++] = ++g_match.blade;
  }
  return size;
}

}  // namespace

bool Ac4CheatNoDamage() { return Is("shield"); }

REX_HOOK_RAW(sub_824B41F0) {
  const uint32_t type = ctx.r5.u32, data = ctx.r6.u32, size = ctx.r7.u32;
  if (type == kState && size >= kStateSize && size < kLongest - 0x10 && !Cheat().empty()) {
    static const uint32_t copy = REX_KERNEL_MEMORY()->SystemHeapAlloc(kLongest);
    std::memcpy(base + copy, base + data, size);
    ctx.r7.u64 = Falsify(base + copy, size);
    ctx.r6.u64 = copy;
  }
  __imp__sub_824B41F0(ctx, base);
}

// Asked every frame for every pilot's AC: finds a jump for it with the game's own test of the battlefield.
REX_HOOK_RAW(sub_822A1460) {
  constexpr uint32_t kMatrixMethod = 0x38, kField = 0xD0, kPlaceX = 0x30, kPlaceY = 0x34, kPlaceZ = 0x38, kMatrixSize = 0x40;
  const uint32_t ac = ctx.r3.u32;
  if (Is("speed") || Is("blade")) {
    const Ac4KeepRegisters keep(ctx);
    static const uint32_t copy = REX_KERNEL_MEMORY()->SystemHeapAlloc(kMatrixSize);
    ctx.r3.u64 = Get(base, ac + kField);
    sub_82216CF8(ctx, base);
    const uint32_t field = ctx.r3.u32;
    PPCFunc* const matrix = REX_KERNEL_STATE()->function_dispatcher()->GetFunction(Get(base, Get(base, ac) + kMatrixMethod));
    if (field && matrix) {
      ctx.r3.u64 = ac;
      matrix(ctx, base);
      std::memcpy(base + copy, base + ctx.r3.u32, kMatrixSize);
      Jump jump{GetFloat(base, copy + kPlaceX), GetFloat(base, copy + kPlaceZ)};
      PutFloat(base, copy + kPlaceY, GetFloat(base, copy + kPlaceY) + kUp);
      auto inside = [&](float by_x, float by_z) {
        PutFloat(base, copy + kPlaceX, jump.x + by_x);
        PutFloat(base, copy + kPlaceZ, jump.z + by_z);
        ctx.r3.u64 = field;
        ctx.r4.u64 = copy;
        sub_822A3528(ctx, base);
        return ctx.r3.u32 != 0;
      };
      {
        std::lock_guard<std::mutex> lock(g_jumps_mutex);
        if (const auto last = g_jumps.find(ac); last != g_jumps.end()) jump.way = last->second.way;
      }
      // (the same way as before while it can be, and well inside: this AC flies, and the other copy moves it on between two messages. A jump
      // that turned at the edge ended the match on that copy, 2026-12-27)
      for (int i = 0; i < 16 && !jump.by_x && !jump.by_z; ++i) {
        const int way = (jump.way + i) % 16;
        const float by_x = kJump * std::cos(float(way) * 0.3926991f), by_z = kJump * std::sin(float(way) * 0.3926991f);
        if (inside(by_x, by_z) && inside(by_x * kRoom, by_z * kRoom)) jump.by_x = by_x, jump.by_z = by_z, jump.way = way;
      }
      std::lock_guard<std::mutex> lock(g_jumps_mutex);
      if (!g_jumps.contains(ac)) REXLOG_INFO("[ac4] cheat: an AC at {:.0f} {:.0f} can jump by {:.0f} {:.0f}", jump.x, jump.z, jump.by_x, jump.by_z);
      g_jumps[ac] = jump;
    }
  }
  __imp__sub_822A1460(ctx, base);
  // (said once for each time it happens: it ends the match on this copy)
  if (REXCVAR_GET(ac4_cheat).empty()) return;
  static std::mutex mutex;
  static std::map<uint32_t, bool> s_out;
  const bool out = ctx.r3.u32 != 0;
  std::lock_guard<std::mutex> lock(mutex);
  if (s_out[ac] == out) return;
  s_out[ac] = out;
  if (!out) return;
  const Ac4KeepRegisters keep(ctx);
  PPCFunc* const matrix = REX_KERNEL_STATE()->function_dispatcher()->GetFunction(Get(base, Get(base, ac) + kMatrixMethod));
  if (!matrix) return;
  ctx.r3.u64 = ac;
  matrix(ctx, base);
  const uint32_t m = ctx.r3.u32;
  REXLOG_INFO("[ac4] cheat: an AC at {:.0f} {:.0f} {:.0f} is outside the battlefield", GetFloat(base, m + kPlaceX), GetFloat(base, m + kPlaceY), GetFloat(base, m + kPlaceZ));
}

// The result, from the host: it wins, and everybody else is destroyed.
REX_HOOK_RAW(sub_824B4270) {
  constexpr uint32_t kResult = 0x402, kResultSize = 0xA8, kFirst = 4, kEach = 20, kLeft = 4;
  const uint32_t data = ctx.r5.u32;
  if (ctx.r4.u32 == kResult && ctx.r6.u32 == kResultSize && Is("result")) {
    static const uint32_t copy = REX_KERNEL_MEMORY()->SystemHeapAlloc(kResultSize);
    std::memcpy(base + copy, base + data, kResultSize);
    const uint32_t pilots = std::min(Get(base, copy), 8u);
    for (uint32_t i = 0; i < pilots; ++i) {
      Put(base, copy + kFirst + i * kEach, i ? 1 : 0);
      Put(base, copy + kFirst + i * kEach + kLeft, i ? 0 : 30000);
    }
    ctx.r5.u64 = copy;
    REXLOG_INFO("[ac4] cheat: 'result' sent");
  }
  __imp__sub_824B4270(ctx, base);
}

REX_HOOK_RAW(sub_8232EBB0) {
  constexpr uint32_t kAcItem = 5, kAcSize = 0x1E1C, kTuning = 0x4E;
  const uint32_t which = ctx.r4.u32, to = ctx.r6.u32, size = ctx.r7.u32;
  __imp__sub_8232EBB0(ctx, base);
  if (which == kAcItem && Is("tuning") && ctx.r3.u32 && to && size && Get(base, size) == kAcSize) {
    base[to + kTuning] = 60;
    REXLOG_INFO("[ac4] cheat: 'tuning' begins");
  }
}
