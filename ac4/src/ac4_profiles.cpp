// Armored Core 4 - player profiles.
//
// The SDK knows one profile, for user 0 (the first controller): its calls answer "no such user" for users 1 to 3, and the save-data calls
// ignore the user number. The game takes any of the four controllers: whoever presses START at PRESS START is its first player, and whoever
// else presses START in SPLIT-SCREEN is the second. So all four users are signed in here, each with saves, a name and a network ID of their
// own, and nothing takes the user number from a player's place (Ac4PlayerUser below).
// With ac4_log_users on, the log has which users the game asks about and what it gets back.

#include <algorithm>
#include <atomic>
#include <bit>
#include <cmath>
#include "ac4_online.h"
#include "ac4_hooks.h"
#include <cstdint>
#include <cstring>
#include <iterator>
#include <mutex>
#include <random>
#include <set>
#include <chrono>
#include <thread>
#include <string_view>
#include <tuple>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/system/kernel_state.h>
#include <rex/system/xam/user_profile.h>
#include "ac4_keep_registers.h"

REXCVAR_DEFINE_BOOL(ac4_log_users, false, "AC4",
                    "Log which player numbers the game asks the sign-in, save-data and input calls about (testing)");

REXCVAR_DEFINE_BOOL(ac4_local_profiles, true, "AC4",
                    "Players 2 to 4 count as signed in (the SDK only signs in player 1), so START from a pad in "
                    "any slot starts the game instead of asking to sign in");

REXCVAR_DEFINE_INT32(ac4_signin_state, 1, "AC4", "Sign-in state reported for players 2 to 4 (testing): 1 local, 2 Live");

// The game reaches these through small stub functions and wrappers of its own.
REX_EXTERN(__imp__sub_8258AFD8);  // XamUserGetSigninState(user)
REX_EXTERN(__imp__sub_8258AFD0);  // XamUserGetName(user, buffer, length)
REX_EXTERN(__imp__sub_8258B220);  // wrapper around XamUserGetXUID(user, type, out)
REX_EXTERN(__imp__sub_82968EF0);  // wrapper around XamUserWriteProfileSettings (the game never writes any: it is logged only)
REX_EXTERN(__imp__sub_82968E88);  // wrapper around XamUserReadProfileSettings(title, user, ...)
REX_EXTERN(__imp__sub_82202198);  // reads a user's starting settings from their Xbox profile (out: inversion, vibration, chat volume; -, user)
REX_EXTERN(__imp__sub_82319D58);  // split-screen: makes a match's rules and its two players (out, scene)
REX_EXTERN(__imp__sub_825896C8);  // wrapper around XamContentCreateEx(user, ...)
REX_EXTERN(__imp__sub_82589758);  // XamContentCreateEnumerator(user, ...)
REX_EXTERN(__imp__sub_82589730);  // XamContentDelete(content data, ...)
REX_EXTERN(__imp__sub_82589750);  // XamContentGetCreator(user, ...)
REX_EXTERN(__imp__sub_8235F1A8);
REX_EXTERN(__imp__sub_8235F648);
REX_EXTERN(__imp__sub_8235F2C8);
REX_EXTERN(__imp__sub_82318C40);
REX_EXTERN(__imp__sub_82318B40);
REX_EXTERN(__imp__sub_82318550);
REX_EXTERN(__imp__sub_824A4D68);  // dialog: press the control with this id(dialog, id)  // split-screen: writes a player's panel text (self, player, data + 0x2E4C, data + 4)
REX_EXTERN(__imp__sub_823182D8);
REX_EXTERN(__imp__sub_82318238);  // split-screen: asks "Load 1P data?" (state 6)  // split-screen: connect player 2 and load their data
REX_EXTERN(__imp__sub_82960678);  // WSAEventSelect(socket, event, mask)
REX_EXTERN(__imp__sub_829606B0);  // WSAWaitForMultipleEvents(count, events, wait_all, timeout, alertable)
REX_EXTERN(__imp__NetDll_ioctlsocket);
REX_EXTERN(__imp__sub_8258AFE8);  // wrapper around XamUserCheckPrivilege(user, ...)

void Ac4LogUser(const char* call, uint32_t user, uint64_t result) {
  if (!REXCVAR_GET(ac4_log_users)) return;
  static std::mutex mutex;
  static std::set<std::tuple<std::string, uint32_t, uint64_t>> seen;
  std::lock_guard<std::mutex> lock(mutex);
  // INPUT polls happen every frame: one line per different answer. The rest are logged every time (in order),
  // so the sequence around a button press can be read.
  const bool poll = std::string_view(call) == "InputGetState" || std::string_view(call) == "SigninState";
  if (poll && !seen.insert({call, user, result}).second) return;
  REXLOG_INFO("[ac4] users: {}(user {}) -> {:X}", call, user, result);
}

namespace {

void LogAfter(PPCContext& ctx, const char* call, uint32_t user) { Ac4LogUser(call, user, ctx.r3.u64); }

constexpr uint64_t kPlayer1Xuid = 0xB13EBABEBABEBABE;
}  // namespace
// Player 1's profile ID is moved by this much (a second copy of the game on the same PC for SYSTEM LINK tests needs a different one,
// or the lobby sees the same player twice). The save folder follows the ID.
REXCVAR_DEFINE_INT32(ac4_xuid_offset, 0, "AC4", "Added to player 1's profile ID (testing SYSTEM LINK with two copies on one PC)");
namespace {

// The profile's ID is a private member of the SDK's profile object; find it by value once.
uint64_t* ProfileXuidField() {
  static uint64_t* field = [] () -> uint64_t* {
    auto* state = REX_KERNEL_STATE();
    if (!state || !state->user_profile()) return nullptr;
    auto* bytes = reinterpret_cast<uint8_t*>(state->user_profile());
    for (size_t off = 0; off + 8 <= 256; off += 8) {
      uint64_t value;
      std::memcpy(&value, bytes + off, 8);
      if (value == kPlayer1Xuid) {
        REXLOG_INFO("[ac4] profiles: profile ID found at offset {}", off);
        auto* f = reinterpret_cast<uint64_t*>(bytes + off);
        if (REXCVAR_GET(ac4_xuid_offset)) {
          *f += uint64_t(int64_t(REXCVAR_GET(ac4_xuid_offset)));
          REXLOG_INFO("[ac4] profiles: profile ID moved to {:X}", *f);
        }
        return f;
      }
    }
    REXLOG_WARN("[ac4] profiles: could not find the profile ID; players 2 to 4 share player 1's saves");
    return nullptr;
  }();
  return field;
}

std::atomic<uint32_t> g_active_user{0};  // the player the game last used the save-data calls for

// Makes the save-data calls see the asking player's profile ID: player 1 keeps the SDK's, the others get the
// next numbers (so their saves live in their own folders next to player 1's).
class AsPlayer {
 public:
  explicit AsPlayer(uint32_t user) {
    if (!REXCVAR_GET(ac4_local_profiles) || user == 0 || user > 3) return;
    field_ = ProfileXuidField();
    if (!field_) return;
    saved_ = *field_;
    *field_ = kPlayer1Xuid + uint64_t(int64_t(REXCVAR_GET(ac4_xuid_offset))) + user;
    if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] profiles: save-data call for player {} uses ID {:X}", user + 1, *field_);
  }
  ~AsPlayer() {
    if (field_) *field_ = saved_;
  }
  AsPlayer(const AsPlayer&) = delete;
  AsPlayer& operator=(const AsPlayer&) = delete;

 private:
  uint64_t* field_ = nullptr;
  uint64_t saved_ = 0;
};

}  // namespace

REX_HOOK_RAW(sub_8258AFD8) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_8258AFD8(ctx, base);
  // 1 is "signed in locally". The SDK only has a profile for player 1.
  if (REXCVAR_GET(ac4_local_profiles) && user >= 1 && user <= 3) ctx.r3.u64 = uint32_t(REXCVAR_GET(ac4_signin_state));
  LogAfter(ctx, "SigninState", user);
}
// The SDK has a profile for user 0 only: the name and the ID of users 1 to 3 are asked for as user 0's, then made their own below.
static bool HasLocalProfile(uint32_t user) { return user >= 1 && user <= 3 && REXCVAR_GET(ac4_local_profiles); }
REX_HOOK_RAW(sub_8258AFD0) {
  const uint32_t user = ctx.r3.u32, buffer = ctx.r4.u32, length = ctx.r5.u32;
  if (HasLocalProfile(user)) ctx.r3.u64 = 0;
  __imp__sub_8258AFD0(ctx, base);
  // (the SDK's profile has no gamertag: other players would all see the same one. It is the pilot's name instead)
  if (const std::string name = Ac4PilotName(); (user == 0 || HasLocalProfile(user)) && !name.empty() && buffer && length) {
    const uint32_t n = std::min<uint32_t>(uint32_t(name.size()), length - 1);
    for (uint32_t i = 0; i < n; ++i) base[buffer + i] = uint8_t(name[i]);
    base[buffer + n] = 0;
    ctx.r3.u64 = 0;
  }
  LogAfter(ctx, "GetName", user);
}
// The ID the other players know this copy by. The SDK gives every PC the same profile ID, and a lobby does not take the same ID twice
// (the player who joins becomes the host of an empty lobby of their own). So the network library's questions for it are answered
// with one made up when the game starts; the saves keep the profile's.
REX_HOOK_RAW(sub_8258B220) {
  // (the library's own player, its LAN session, and the property of a player that its other parts read the ID from)
  constexpr uint32_t kNetworkCallers[] = {0x821AD7E0, 0x821C4BE4, 0x82946154};
  const uint32_t user = ctx.r3.u32, out = ctx.r4.u32, caller = uint32_t(ctx.lr);
  if (HasLocalProfile(user)) ctx.r3.u64 = 0;
  __imp__sub_8258B220(ctx, base);
  if (ctx.r3.u32 == 0 && out && std::find(std::begin(kNetworkCallers), std::end(kNetworkCallers), caller) != std::end(kNetworkCallers)) {
    static const uint64_t first = [] {
      std::random_device random;
      return (kPlayer1Xuid & 0xFFFF000000000000ull) | ((uint64_t(random()) << 32 | random()) & 0x0000FFFFFFFFFFFFull);
    }();
    const uint64_t id = first ^ user;  // (each user of this copy their own)
    for (int i = 0; i < 8; ++i) base[out + i] = uint8_t(id >> (56 - 8 * i));
    static std::atomic<uint32_t> said{0};
    if (!(said.fetch_or(1u << (user & 31)) & (1u << (user & 31)))) REXLOG_INFO("[ac4] profiles: the network knows this copy as {:X} (user {})", id, user);
  }
  LogAfter(ctx, "XUID wrapper 8258B220", user);
}
// The settings of the console's own profile. The game takes three from there, as what a new pilot (and DEFAULT) starts with: Y inversion,
// vibration and chat volume. What a player sets in the game's menus is in their save. The SDK answers for user 0 only, and the game then falls
// back to numbers of its own (chat volume 80, not 100): every user gets the same answer here.
REX_HOOK_RAW(sub_82968E88) {
  const uint32_t user = ctx.r4.u32;
  if (HasLocalProfile(user)) ctx.r4.u64 = 0;
  __imp__sub_82968E88(ctx, base);
  LogAfter(ctx, "ReadProfileSettings", user);
}
REX_HOOK_RAW(sub_82202198) {
  const uint32_t out = ctx.r3.u32, user = ctx.r5.u32;
  __imp__sub_82202198(ctx, base);
  if (REXCVAR_GET(ac4_log_users)) {
    auto word = [&](uint32_t a) { return (uint32_t(base[a]) << 24) | (uint32_t(base[a + 1]) << 16) | (uint32_t(base[a + 2]) << 8) | base[a + 3]; };
    REXLOG_INFO("[ac4] users: starting settings of user {}: inversion {}, vibration {}, chat volume {}", user, word(out), word(out + 4), word(out + 8));
  }
}
REX_HOOK_RAW(sub_82968EF0) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_82968EF0(ctx, base);
  LogAfter(ctx, "WriteProfileSettings", user);
}
REX_HOOK_RAW(sub_825896C8) {
  const uint32_t user = ctx.r3.u32;
  const uint32_t data = ctx.r5.u32, flags = ctx.r6.u32;
  std::string name;
  uint32_t type = 0;
  if (data) {
    for (uint32_t i = 0; i < 42 && base[data + 264 + i]; ++i) name.push_back(char(base[data + 264 + i]));
    type = (uint32_t(base[data + 4]) << 24) | (uint32_t(base[data + 5]) << 16) | (uint32_t(base[data + 6]) << 8) | base[data + 7];
  }
  g_active_user.store(user);
  {
    AsPlayer as(user);
    __imp__sub_825896C8(ctx, base);
  }
  if (REXCVAR_GET(ac4_log_users)) {
    REXLOG_INFO("[ac4] users: ContentOpen(user {}, '{}', type {:X}, flags {:X}) -> {}", user, name, type, flags, ctx.r3.u32);
  }
}
REX_HOOK_RAW(sub_82589758) {
  const uint32_t user = ctx.r3.u32;
  g_active_user.store(user);
  {
    AsPlayer as(user);
    __imp__sub_82589758(ctx, base);
  }
  LogAfter(ctx, "ContentCreateEnumerator", user);
}
// Deleting and asking who made a save belong to the player whose saves are open.
REX_HOOK_RAW(sub_82589730) {
  AsPlayer as(g_active_user.load());
  __imp__sub_82589730(ctx, base);
}
REX_HOOK_RAW(sub_82589750) {
  AsPlayer as(ctx.r3.u32);
  __imp__sub_82589750(ctx, base);
}

REX_HOOK_RAW(sub_8258AFE8) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_8258AFE8(ctx, base);
  LogAfter(ctx, "CheckPrivilege", user);
}

// Tracing the split-screen's own decisions (testing): which controller, what it answers.
namespace {
void TraceOnce(const char* what, uint32_t a, uint32_t b, uint64_t result) {
  if (!REXCVAR_GET(ac4_log_users)) return;
  static std::mutex mutex;
  static std::set<std::tuple<std::string, uint32_t, uint32_t, uint64_t>> seen;
  std::lock_guard<std::mutex> lock(mutex);
  if (!seen.insert({what, a, b, result}).second) return;
  REXLOG_INFO("[ac4] trace: {}({:X}, {:X}) -> {:X}", what, a, b, result);
}
}  // namespace
REX_HOOK_RAW(sub_8235F1A8) {
  const uint32_t a = ctx.r3.u32, b = ctx.r4.u32 & 0xFF;
  __imp__sub_8235F1A8(ctx, base);
  TraceOnce("SlotOfController", 0, b, uint32_t(ctx.r3.u32));
}
REX_HOOK_RAW(sub_8235F648) {
  const uint32_t b = ctx.r4.u32 & 0xFF;
  __imp__sub_8235F648(ctx, base);
  TraceOnce("ControllerHasUser", 0, b, ctx.r3.u32 & 0xFF);
}
REX_HOOK_RAW(sub_8235F2C8) {
  const uint32_t b = ctx.r4.u32 & 0xFF, c = ctx.r5.u32;
  __imp__sub_8235F2C8(ctx, base);
  TraceOnce("ControllerUserCheck", b, c, ctx.r3.u32 & 0xFF);
}

// Network calls (testing the SYSTEM LINK hang).
// WSAEventSelect(socket, event, mask): on the console this also puts the socket in non-blocking mode (the
// events say when to read). The SDK's version is an empty stub, so the game's sockets stayed blocking, and a
// recvfrom with no data waited for ever while holding the network lock the main thread needs: choosing SYSTEM
// LINK froze the whole game. This sets non-blocking mode (blocking again for an empty mask) and reports success.
REX_HOOK_RAW(sub_82960678) {
  const uint32_t socket = ctx.r3.u32, event = ctx.r4.u32, mask = ctx.r5.u32;
  if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] net: WSAEventSelect(socket {:X}, event {:X}, mask {:X})", socket, event, mask);
  const uint64_t lr = ctx.lr, sp = ctx.r1.u64;
  const uint32_t scratch = uint32_t(sp) - 0x40;  // below the stack pointer: free while this runs
  const uint32_t value = mask ? 1 : 0;
  base[scratch] = uint8_t(value >> 24);
  base[scratch + 1] = uint8_t(value >> 16);
  base[scratch + 2] = uint8_t(value >> 8);
  base[scratch + 3] = uint8_t(value);
  ctx.r3.u64 = 1;          // caller id
  ctx.r4.u64 = socket;
  ctx.r5.u64 = 0x8004667E;  // FIONBIO
  ctx.r6.u64 = scratch;
  __imp__NetDll_ioctlsocket(ctx, base);
  ctx.r1.u64 = sp;
  ctx.lr = lr;
  ctx.r3.u64 = 0;          // success
}
// WSAWaitForMultipleEvents: the game's network thread polls with a zero timeout in a tight loop, so give the
// processor a moment each time (the events are never signalled by sockets here anyway).
REX_HOOK_RAW(sub_829606B0) {
  const uint32_t timeout = ctx.r6.u32;
  __imp__sub_829606B0(ctx, base);
  if (timeout == 0) std::this_thread::sleep_for(std::chrono::milliseconds(2));
}

REXCVAR_DEFINE_BOOL(ac4_split_force_p2, true, "AC4",
                    "SPLIT-SCREEN: when player 2 joins, load their own newest save instead of asking \"Load 1P data?\" (false: ask)");
namespace {
uint32_t Be32(const uint8_t* base, uint32_t a) { return (uint32_t(base[a]) << 24) | (uint32_t(base[a + 1]) << 16) | (uint32_t(base[a + 2]) << 8) | base[a + 3]; }
}  // namespace

// The user (0 to 3) whose controller plays a place (0 the first player, 1 the second), as the game has it: two bytes at 82B3A914 say which
// of its pads each place has, and the pads' owner (the application object at 87C93C04, +0x18) which user each pad was given to when they
// pressed START (sub_821FA358 / sub_821FA368 and sub_821F9988 read the same). Before that a place has no user: its own number then.
uint32_t Ac4PlayerUser(const uint8_t* base, uint32_t place) {
  const uint32_t pad = base[0x82B3A914 + place], application = Be32(base, 0x87C93C04);
  const uint32_t pads = application ? Be32(base, application + 0x18) : 0;
  const uint32_t user = pads && pad < 4 ? Be32(base, pads + 8 + 4 * pad) : ~0u;
  return user < 4 ? user : place;
}


// A SPLIT-SCREEN match is made: what each player's own save gave it (testing). The match's players are 7860 bytes each, from +552: their
// controls at +7829 (6 and 7 are the look up and down, 4 5 or, inverted, 5 4), the vibration's strength (0 to 1) at +7856.
REX_HOOK_RAW(sub_82319D58) {
  const uint32_t match = ctx.r3.u32;
  __imp__sub_82319D58(ctx, base);
  if (!REXCVAR_GET(ac4_log_users)) return;
  for (uint32_t place = 0; place < 2; ++place) {
    const uint32_t player = match + 552 + 7860 * place;
    REXLOG_INFO("[ac4] split: the match has player {} (user {}) with vibration {}, up and down {} {}", place + 1, Ac4PlayerUser(base, place),
                int(std::lround(std::bit_cast<float>(Be32(base, player + 7856)) * 100.0f)), base[player + 7829 + 6], base[player + 7829 + 7]);
  }
}

// The per-frame split-screen step (sub_82318C40) assigns the controller that pressed START to player 2 and then, when the "player 2's
// data loaded" flag (+0x31D4) is still 0, asks "Load 1P data?" (sub_82318238, message 0x291F) instead of loading player 2's own data:
// sub_82318B40 loads both players' data and sets the flag. Called here, right after the assignment, it makes player 2 read their own
// save automatically.
REX_EXTERN(sub_821E1A50);
REX_EXTERN(sub_821E0BE8);
REX_EXTERN(sub_821E11B8);
// Asks the game's storage layer to pick a device for `user`, the way its save/load scene does when the "No storage device has been
// selected" prompt is answered OK (sub_824CDD70: the singleton scene at 82B34CD8, its request record at +21656).
static void RequestStorageDevice(PPCContext& ctx, uint8_t* base, uint32_t user) {
  constexpr uint32_t kScene = 0x82B34CD8, kRequest = kScene + 21656;
  const uint64_t sp = ctx.r1.u64, lr = ctx.lr;
  ctx.r1.u64 = sp - 0x100;
  const uint32_t scratch = uint32_t(ctx.r1.u64) + 0x80;
  base[scratch] = uint8_t(user >> 24); base[scratch + 1] = uint8_t(user >> 16); base[scratch + 2] = uint8_t(user >> 8); base[scratch + 3] = uint8_t(user);
  ctx.r3.u64 = kRequest;
  ctx.r4.u64 = (Be32(base, kScene + 21876) & 0x10000) ? 11928 : 0;
  sub_821E1A50(ctx, base);
  sub_821E0BE8(ctx, base);
  ctx.r4.u64 = kRequest;
  ctx.r5.u64 = scratch;
  ctx.r6.u64 = kScene;
  sub_821E11B8(ctx, base);
  ctx.r1.u64 = sp;
  ctx.lr = lr;
}
// Player 2 joining: the game asks "Load 1P data?" because player 2's data was never loaded (flag +0x31D4 still 0), and loading it by
// hand fails with "No storage device has been selected" since the game only ever asked for player 1's device. So: ask for player 2's
// device first, give the storage thread a moment, then run the game's own connect-and-load (sub_82318B40) instead of the
// question, which makes player 2 read their own save.

// Asks the game's storage scene to load the newest save of a place's player (0 the first, 1 the second) into their data, the way its SYSTEM > LOAD GAME does after a slot is
// chosen: it fills the scene's request fields (user +380, target data +360, slot +9112, request +21872/+21876/+21880/+21884) and its
// per-frame update (sub_824CFAB0) carries the request out.
static void RequestPlayerLoad(uint8_t* base, uint32_t split, uint32_t place) {
  constexpr uint32_t kScene = 0x82B34CD8;
  const uint32_t user = Ac4PlayerUser(base, place);
  auto put = [&](uint32_t a, uint32_t v) { base[a] = uint8_t(v >> 24); base[a + 1] = uint8_t(v >> 16); base[a + 2] = uint8_t(v >> 8); base[a + 3] = uint8_t(v); };
  if (Be32(base, kScene + 21872) != 0) return;  // the scene is busy
  // Player 2's data sits inside the split-screen object; player 1's is pointed to from +0x258.
  const uint32_t data = place == 1 ? split + 0x260 : Be32(base, split + 0x258);
  if (data < 0x83000000u || data >= 0x88000000u) return;
  if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: loading player {}'s newest save (user {}) into {:X}", place + 1, user, data);
  put(kScene + 380, user);
  put(kScene + 360, data);
  put(kScene + 9112, 0);
  put(kScene + 21872, 4);
  put(kScene + 21876, 0x20001);
  put(kScene + 21880, 1);
  put(kScene + 21884, 3);
}
static std::atomic<int> g_p2_wait{0};
static std::atomic<int> g_p2_phase{0};  // 1: player 1's data is being loaded, 2: player 2's  // frames since player 2's device was asked for (0 = nothing pending)
REX_HOOK_RAW(sub_82318238) {
  const uint32_t self = ctx.r3.u32;
  if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: the \"Load 1P data?\" question comes up (flag +31D4 {}, state {})", Be32(base, self + 0x31D4), Be32(base, self + 0x31D0));
  // Player 2's storage device is asked for here, so their SYSTEM > LOAD GAME works without the "No storage device has been selected" prompt.
  static std::chrono::steady_clock::time_point last{};
  const auto now = std::chrono::steady_clock::now();
  if (now - last > std::chrono::seconds(10)) {
    last = now;
    const uint32_t user = Ac4PlayerUser(base, 1);
    if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: asking for player 2's storage device (user {})", user);
    {
      const Ac4KeepRegisters keep(ctx);  // (the question's own arguments, for the call below)
      RequestStorageDevice(ctx, base, user);
    }
    if (REXCVAR_GET(ac4_split_force_p2)) g_p2_wait.store(1);
  }
  if (REXCVAR_GET(ac4_split_force_p2)) return;
  __imp__sub_82318238(ctx, base);
}
static std::atomic<uint32_t> g_split_self{0};
static std::atomic<uint32_t> g_split_vt{0};
// Runs every frame from the storage scene's update (the split-screen object's own step stops being called while its loads run): sees the
// loads through, answers "Game data loaded." and redraws the panels.
static void ProgressSplitLoads(PPCContext& ctx, uint8_t* base) {
  const uint32_t self = g_split_self.load();
  const int w = g_p2_wait.load();
  if (!self || w < 100) return;
  {
    g_p2_wait.store(w + 1);
    // (the scene runs its request through +21872 / +21880 and has them back at 0 when it is done; +21884 stays 3 afterwards)
    const bool idle = Be32(base, 0x82B34CD8 + 21872) == 0 && Be32(base, 0x82B34CD8 + 21880) == 0;
    static bool answered = false;
    if (w < 160) answered = false;
    if (w >= 160 && w < 1200 && !answered) {
      // "Game data loaded." stays up until OK: the load was started here, so it is answered here, the way a click on OK does
      // (the prompt's button is pressed by its owner).
      const uint32_t top = Ac4TopDialog(base);
      if (top && Be32(base, top) == 0x82047908) {
        const uint32_t arr = Be32(base, top + 0x18), cnt = Be32(base, top + 0x1C);
        for (uint32_t i = 0; i < cnt && i < 40; ++i) {
          const uint32_t c = Be32(base, arr + i * 4);
          if (c && Be32(base, c) == 0x820438B8 && Be32(base, c + 4) != 0xFFFFFFFFu && (base[c + 0x14] & 0x40)) {
            ctx.r3.u64 = Be32(base, c + 0xC);
            ctx.r4.u64 = Be32(base, c + 4);
            __imp__sub_824A4D68(ctx, base);
            answered = true;
            if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: \"Game data loaded.\" answered");
            break;
          }
        }
        ctx.r3.u64 = self;
      }
    }
    if (g_p2_phase.load() == 1 && idle && w > 170) {
      RequestPlayerLoad(base, self, 1);
      g_p2_phase.store(2);
      g_p2_wait.store(100);
      answered = false;
      ctx.r3.u64 = self;
      return;
    }
    if (g_p2_phase.load() == 2 && w > 130 && (idle || w % 30 == 0)) {
      if (idle) g_p2_wait.store(0);
      const uint32_t data = self + 0x260;
      ctx.r3.u64 = self; ctx.r4.u64 = 1; ctx.r5.u64 = data + 0x2E4C; ctx.r6.u64 = data + 4;
      __imp__sub_82318550(ctx, base);
      {  // player 1's panel too (it is written before player 1's own data is in, and shows the default AC otherwise)
        const uint32_t d1 = Be32(base, self + 0x258);
        if (d1 >= 0x83000000u && d1 < 0x88000000u) {
          ctx.r3.u64 = self; ctx.r4.u64 = 0; ctx.r5.u64 = d1 + 0x2E4C; ctx.r6.u64 = d1 + 4;
          __imp__sub_82318550(ctx, base);
        }
      }
      ctx.r3.u64 = self;
      if (idle && REXCVAR_GET(ac4_log_users)) {
        auto name = [base](uint32_t d) {  // (the pilot's name in a player's data, as TakePilotName reads it)
          std::string n;
          for (uint32_t a = d + 0x2E4C; n.size() < 24 && (base[a] || base[a + 1]); a += 2) n += !base[a] && base[a + 1] >= 32 && base[a + 1] < 127 ? char(base[a + 1]) : '?';
          return n;
        };
        const uint32_t d1 = Be32(base, self + 0x258);
        REXLOG_INFO("[ac4] split: both loaded: player 1 is '{}' (user {}), player 2 is '{}' (user {})", d1 >= 0x83000000u && d1 < 0x88000000u ? name(d1) : "",
                    Ac4PlayerUser(base, 0), name(data), Ac4PlayerUser(base, 1));
        REXLOG_INFO("[ac4] split: player 2's panel redrawn");
      }
    } else if (w > 1500) g_p2_wait.store(0);
  }
}
// The split-screen object's per-frame step. With a device request pending, give the storage thread a moment and then run the game's
// own connect-and-load.
REX_HOOK_RAW(sub_82318C40) {
  const uint32_t self = ctx.r3.u32;
  g_split_self = self;
  g_split_vt = Be32(base, self);
  const int w = g_p2_wait.load();
  if (w > 0 && w < 40) { g_p2_wait.store(w + 1); }
  if (w == 40) {
    g_p2_wait.store(41);
    if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: loading player 2's own data");
    ctx.r3.u64 = self;
    __imp__sub_82318B40(ctx, base);
    if (REXCVAR_GET(ac4_log_users)) REXLOG_INFO("[ac4] split: loaded; flag +31D4 {}, state {}", Be32(base, self + 0x31D4), Be32(base, self + 0x31D0));
    RequestPlayerLoad(base, self, 0);  // player 1's panel needs player 1's data in the split-screen object too
    g_p2_phase.store(1);
    g_p2_wait.store(Be32(base, 0x82B34CD8 + 21884) == 3 ? 100 : 0);
    return;
  }
  __imp__sub_82318C40(ctx, base);
}

// Called every frame from the pad read (the split-screen object's own step stops while its saves load): sees player 1's and
// player 2's loads through.
void Ac4SplitProgress(PPCContext& ctx, uint8_t* base) {
  if (!g_split_self.load() || g_p2_wait.load() < 100) return;
  const uint64_t r3 = ctx.r3.u64, r4 = ctx.r4.u64, r5 = ctx.r5.u64, r6 = ctx.r6.u64, lr = ctx.lr, sp = ctx.r1.u64;
  ctx.r1.u64 = sp - 0x100;
  ProgressSplitLoads(ctx, base);
  ctx.r1.u64 = sp; ctx.r3.u64 = r3; ctx.r4.u64 = r4; ctx.r5.u64 = r5; ctx.r6.u64 = r6; ctx.lr = lr;
}

// True while the split-screen object (the screens of the second player's session) is up: the object keeps its vtable and "player 2's
// data loaded" flag while it lives.
bool Ac4SplitScreenActive(const uint8_t* base) {
  const uint32_t self = g_split_self.load();
  if (!self) return false;
  const uint32_t vt = (uint32_t(base[self]) << 24) | (uint32_t(base[self + 1]) << 16) | (uint32_t(base[self + 2]) << 8) | base[self + 3];
  return vt != 0 && vt == g_split_vt.load() && Be32(const_cast<uint8_t*>(base), self + 0x31D4) == 1;
}

// Applies ac4_xuid_offset as early as possible (called at boot from the network hooks): the game reads the profile ID for its save
// folder and its network identity, so it has to be moved before either is used.
void Ac4EarlyProfileId() { ProfileXuidField(); }
