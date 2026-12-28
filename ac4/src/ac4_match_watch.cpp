// Armored Core 4 - cheat detection in the match: gives match_watch.h what this copy sees of the other pilots.
//
// Another player's AC is an object of the game's that takes that player's messages (sub_824BB538, every frame): +0x4C the AC, +0xB0C the
// player's place in the match, +0xB54 the reader of the messages, which has the last one's clock and gives its AP and position. The match's
// places are the same on every copy; its slots are not (every copy has its own pilot first), and the match has a table from one to the other.
// This copy sees its own shots hit the other ACs, and what they would take (sub_82284E58 with "only shown"); the AP itself is for the
// other game to say. With a blade it is the attacker's game that says it hit (sub_824BA860).

#include "ac4_match_watch.h"

#include <algorithm>
#include <bit>
#include <chrono>
#include <cmath>
#include <map>
#include <mutex>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/system/function_dispatcher.h>
#include <rex/system/kernel_state.h>

#include "ac4_keep_registers.h"
#include "match_watch.h"
#ifdef AC4_NET_FUZZ
#include "ac4_cheat_test.h"
#endif

REXCVAR_DECLARE(bool, ac4_log_state);

REX_EXTERN(__imp__sub_824BB538);
REX_EXTERN(__imp__sub_82284E58);
REX_EXTERN(__imp__sub_824BA860);
REX_EXTERN(sub_824B1EE0);  // the reader: the AP the last message says
REX_EXTERN(sub_824B24A0);  // ... the position (to, reader)

namespace {

constexpr uint32_t kMostPlaces = 8;
constexpr uint32_t kSlots = 0x34;                                            // of the match: the slot of each place
constexpr uint32_t kAcObject = 0x4C, kOwnIndex = 0xB08, kPlace = 0xB0C, kReader = 0xB54, kLocalAcs = 0xB14;  // of another player's AC
constexpr uint32_t kReaderMatch = 0x04, kReaderFresh = 0x0C, kReaderClock = 0x14;
constexpr uint32_t kFullAp = 0x2A8;                                          // of an AC
constexpr uint32_t kAmount = 0x08;                                           // of a hit
constexpr uint32_t kMatrixMethod = 0x38, kApMethod = 0x54, kPosition = 0x30;  // of an AC: virtual methods, and the place in the matrix
constexpr match_watch::Limits kLimits{.most_speed = 1000, .blade_reach = 1000, .respawns = false};

struct Watch {
  std::map<uint32_t, match_watch::Pilot> pilots;  // by place
  std::map<uint32_t, uint32_t> place_of;          // by AC
  uint32_t match = 0, own = 0, host = 0;
  int own_ap = -1;
  bool over = false;
  double touched = -1e9;
} g_watch;
std::mutex g_mutex;

uint32_t Load32(const uint8_t* base, uint32_t a) { return uint32_t(base[a]) << 24 | uint32_t(base[a + 1]) << 16 | uint32_t(base[a + 2]) << 8 | base[a + 3]; }
float LoadFloat(const uint8_t* base, uint32_t a) { return std::bit_cast<float>(Load32(base, a)); }
double Now() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

// A pause this long is the way from one match to the next. After a result nothing counts until then.
bool Watching(double now) {
  if (now - g_watch.touched > 5) g_watch = {};
  g_watch.touched = now;
  return !g_watch.over;
}

PPCFunc* Method(const uint8_t* base, uint32_t object, uint32_t which) {
  if (object < 0x40000000u || object >= 0xE0000000u) return nullptr;
  const uint32_t table = Load32(base, object);
  if (table < 0x82000000u || table >= 0x83000000u) return nullptr;
  const uint32_t method = Load32(base, table + which);
  return method >= 0x82000000u && method < 0x83000000u ? REX_KERNEL_STATE()->function_dispatcher()->GetFunction(method) : nullptr;
}

struct Point {
  double x, y, z;
};
Point SaidPosition(PPCContext& ctx, uint8_t* base, uint32_t reader) {
  static const uint32_t to = REX_KERNEL_MEMORY()->SystemHeapAlloc(0x20);
  const Ac4KeepRegisters keep(ctx);
  ctx.r3.u64 = to;
  ctx.r4.u64 = reader;
  sub_824B24A0(ctx, base);
  return {LoadFloat(base, to), LoadFloat(base, to + 4), LoadFloat(base, to + 8)};
}

match_watch::Pilot& PilotAt(uint32_t place) { return g_watch.pilots.try_emplace(place, kLimits).first->second; }

}  // namespace

REX_HOOK_RAW(sub_824BB538) {
  const uint32_t self = ctx.r3.u32;
  __imp__sub_824BB538(ctx, base);
  const uint32_t reader = Load32(base, self + kReader), place = Load32(base, self + kPlace), ac = Load32(base, self + kAcObject);
  if (!reader || !ac || place >= kMostPlaces || !Load32(base, reader + kReaderFresh)) return;
  int ap;
  {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = reader;
    sub_824B1EE0(ctx, base);
    ap = int(ctx.r3.u32 & 0xFFFF);
  }
  const Point at = SaidPosition(ctx, base, reader);
  const double now = Now();
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!Watching(now)) return;
  g_watch.match = Load32(base, reader + kReaderMatch);
  g_watch.place_of[ac] = place;
  PilotAt(place).Said(now, Load32(base, reader + kReaderClock), ap, LoadFloat(base, ac + kFullAp), at.x, at.y, at.z);
}

REX_HOOK_RAW(sub_82284E58) {
  if (ctx.r5.u32) {
    const float amount = LoadFloat(base, ctx.r4.u32 + kAmount);
    const double now = Now();
    std::lock_guard<std::mutex> lock(g_mutex);
    if (const auto it = g_watch.place_of.find(ctx.r3.u32); it != g_watch.place_of.end() && Watching(now)) {
      PilotAt(it->second).Hit(now, amount);
      if (amount >= 1.0f && REXCVAR_GET(ac4_log_state)) REXLOG_INFO("[ac4] state: hit the pilot at {} for {:.0f}", it->second, amount);  // (the tests: how many of the shots hit)
    }
  }
#ifdef AC4_NET_FUZZ
  if (!ctx.r5.u32 && Ac4CheatNoDamage()) {  // (the other pilots' ACs: what their games say, comes this way too)
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_watch.place_of.contains(ctx.r3.u32)) std::fill_n(base + ctx.r4.u32 + kAmount, 4, uint8_t(0));
  }
#endif
  __imp__sub_82284E58(ctx, base);
}

REX_HOOK_RAW(sub_824BA860) {
  const uint32_t self = ctx.r3.u32, reader = Load32(base, self + kReader), place = Load32(base, self + kPlace), index = Load32(base, self + kOwnIndex);
  if (reader && place < kMostPlaces && index < kMostPlaces) {
    const uint32_t own = Load32(base, self + kLocalAcs + 4 * index);
    if (PPCFunc* const matrix = Method(base, own, kMatrixMethod)) {
      const Point at = SaidPosition(ctx, base, reader);
      uint32_t m;
      {
        const Ac4KeepRegisters keep(ctx);
        ctx.r3.u64 = own;
        matrix(ctx, base);
        m = ctx.r3.u32;
      }
      const double away = std::hypot(at.x - LoadFloat(base, m + kPosition), at.y - LoadFloat(base, m + kPosition + 4), at.z - LoadFloat(base, m + kPosition + 8));
      std::lock_guard<std::mutex> lock(g_mutex);
      if (std::isfinite(away) && Watching(Now()) && PilotAt(place).heard()) PilotAt(place).Blade(away);
    }
  }
  __imp__sub_824BA860(ctx, base);
}

void Ac4WatchMatch(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  constexpr uint32_t kMatch = 0xFA90, kOwnPlace = 0x1F304, kHostPlace = 0x1F308, kPilots = 52, kPilotSize = 16;  // of the match's scene
  const uint32_t own = Load32(base, scene + kOwnPlace), host = Load32(base, scene + kHostPlace);
  if (own >= kMostPlaces || host >= kMostPlaces) return;
  const uint32_t slot = Load32(base, scene + kMatch + kSlots + 4 * own);
  if (slot >= kMostPlaces) return;
  int ap = -1;
  const uint32_t pilot = Load32(base, scene + kPilots + kPilotSize * slot);
  if (PPCFunc* const ap_left = Method(base, pilot, kApMethod)) {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = pilot;
    ap_left(ctx, base);
    ap = std::max(ctx.r3.s32, 0);
  }
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!Watching(Now())) return;
  g_watch.match = scene + kMatch;
  g_watch.own = own;
  g_watch.host = host;
  if (ap >= 0) g_watch.own_ap = ap;
}

Ac4Watched Ac4WatchOver(uint8_t* base, uint32_t results, uint32_t match, uint32_t own_slot) {
  constexpr uint32_t kFirst = 4, kSize = 20, kSeconds = 0xA4;                                     // of the results: a slot's outcome, its AP left; the match's time
  constexpr uint32_t kRecords = 0x228, kRecordSize = 0x1EB4, kNoAc = 0x80, kTuning = 0xA0 + 0x4E, kTuningSize = 32;  // of the match's data
  Ac4Watched out;
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_watch.match || g_watch.over) return out;
  g_watch.over = true;
  const uint32_t players = std::min(Load32(base, results), kMostPlaces);
  const bool duel = players == 2;
  auto slot_of = [&](uint32_t place) { return Load32(base, g_watch.match + kSlots + 4 * place); };
  auto outcome = [&](uint32_t slot) { return match_watch::Outcome(Load32(base, results + kFirst + slot * kSize)); };
  auto ap_left = [&](uint32_t slot) { return std::max(int(Load32(base, results + kFirst + slot * kSize + 4)), 0); };
  if (g_watch.own < players && slot_of(g_watch.own) == own_slot) out.place = int(g_watch.own);

  bool host_lies = false;
  for (auto& [place, pilot] : g_watch.pilots) {
    const uint32_t slot = slot_of(place);
    if (place >= players || slot >= players || slot == own_slot || !pilot.heard()) continue;
    const uint32_t record = match + kRecords + slot * kRecordSize;
    if (!base[record + kNoAc]) pilot.Tuning(*std::max_element(base + record + kTuning, base + record + kTuning + kTuningSize));
    pilot.Over(duel);
    host_lies = host_lies || pilot.MoreThanSaid(ap_left(slot));
    if (g_watch.own_ap >= 0 && (duel || place == g_watch.host))
      host_lies = host_lies || match_watch::HostLies(outcome(own_slot), ap_left(own_slot), LoadFloat(base, results + kSeconds), g_watch.own_ap, false, duel, pilot);
  }
  if (const auto host = g_watch.pilots.find(g_watch.host); host_lies && host != g_watch.pilots.end()) host->second.Found(match_watch::Cheat::kResult);

  REXLOG_INFO("[ac4] watch: place {} of {}, the host is {}, own AP {}", out.place, players, g_watch.host, g_watch.own_ap);
  for (const auto& [place, pilot] : g_watch.pilots) {
    std::string names;
    for (const auto cheat : pilot.found()) {
      names += std::string(names.empty() ? "" : ", ") + match_watch::Name(cheat);
      out.caught.push_back({int(place), match_watch::Name(cheat)});
    }
    REXLOG_INFO("[ac4] watch: the pilot at {}: {}: {}", place, names.empty() ? "nothing wrong" : "CHEATING (" + names + ")", pilot.Measured());
  }
  return out;
}
