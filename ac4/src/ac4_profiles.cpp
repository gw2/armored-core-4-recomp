// Armored Core 4 - player profiles (work in progress).
//
// The SDK knows one profile, for player 1: the sign-in calls answer "no such user" for players 2 to 4 (so START from
// a pad in another slot asks the player to sign in), and the save-data calls ignore the player number. These hooks
// are read-only for now: with ac4_log_users on they log which player numbers the game asks about and what it gets
// back, once for each different (call, player, result), so the next step can be designed from facts.

#include <atomic>
#include <cstdint>
#include <cstring>
#include <mutex>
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
REX_EXTERN(__imp__sub_82968EF0);  // wrapper around XamUserGetXUID
REX_EXTERN(__imp__sub_825896C8);  // wrapper around XamContentCreateEx(user, ...)
REX_EXTERN(__imp__sub_82589758);  // XamContentCreateEnumerator(user, ...)
REX_EXTERN(__imp__sub_82589730);  // XamContentDelete(content data, ...)
REX_EXTERN(__imp__sub_82589750);  // XamContentGetCreator(user, ...)
REX_EXTERN(__imp__sub_8235F1A8);
REX_EXTERN(__imp__sub_8235F648);
REX_EXTERN(__imp__sub_8235F2C8);
REX_EXTERN(__imp__sub_82318C40);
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
        return reinterpret_cast<uint64_t*>(bytes + off);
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
    *field_ = kPlayer1Xuid + user;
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
REX_HOOK_RAW(sub_8258AFD0) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_8258AFD0(ctx, base);
  LogAfter(ctx, "GetName", user);
}
REX_HOOK_RAW(sub_8258B220) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_8258B220(ctx, base);
  LogAfter(ctx, "XUID wrapper 8258B220", user);
}
REX_HOOK_RAW(sub_82968EF0) {
  const uint32_t user = ctx.r3.u32;
  __imp__sub_82968EF0(ctx, base);
  LogAfter(ctx, "XUID wrapper 82968EF0", user);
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
REX_HOOK_RAW(sub_82318C40) {
  const uint32_t self = ctx.r3.u32;
  const uint32_t waiting = (uint32_t(base[self + 0x31D8]) << 24) | (uint32_t(base[self + 0x31D9]) << 16) | (uint32_t(base[self + 0x31DA]) << 8) | base[self + 0x31DB];
  const uint32_t loaded = (uint32_t(base[self + 0x31D4]) << 24) | (uint32_t(base[self + 0x31D5]) << 16) | (uint32_t(base[self + 0x31D6]) << 8) | base[self + 0x31D7];
  __imp__sub_82318C40(ctx, base);
  TraceOnce("SplitScreenStep waiting/flag31D4", waiting, loaded, 0);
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
