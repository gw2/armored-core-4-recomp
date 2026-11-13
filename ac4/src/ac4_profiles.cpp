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
#include <tuple>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/system/kernel_state.h>
#include <rex/system/xam/user_profile.h>

REXCVAR_DEFINE_BOOL(ac4_log_users, false, "AC4",
                    "Log which player numbers the game asks the sign-in, save-data and input calls about (testing)");

REXCVAR_DEFINE_BOOL(ac4_local_profiles, false, "AC4",
                    "Players 2 to 4 count as signed in (the SDK only signs in player 1), so START from a pad in "
                    "any slot starts the game instead of asking to sign in");

// The game reaches these through small stub functions and wrappers of its own.
REX_EXTERN(__imp__sub_8258AFD8);  // XamUserGetSigninState(user)
REX_EXTERN(__imp__sub_8258AFD0);  // XamUserGetName(user, buffer, length)
REX_EXTERN(__imp__sub_8258B220);  // wrapper around XamUserGetXUID(user, type, out)
REX_EXTERN(__imp__sub_82968EF0);  // wrapper around XamUserGetXUID
REX_EXTERN(__imp__sub_825896C8);  // wrapper around XamContentCreateEx(user, ...)
REX_EXTERN(__imp__sub_82589758);  // XamContentCreateEnumerator(user, ...)
REX_EXTERN(__imp__sub_82589730);  // XamContentDelete(content data, ...)
REX_EXTERN(__imp__sub_82589750);  // XamContentGetCreator(user, ...)

void Ac4LogUser(const char* call, uint32_t user, uint64_t result) {
  if (!REXCVAR_GET(ac4_log_users)) return;
  static std::mutex mutex;
  static std::set<std::tuple<std::string, uint32_t, uint64_t>> seen;
  std::lock_guard<std::mutex> lock(mutex);
  if (!seen.insert({call, user, result}).second) return;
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
  if (REXCVAR_GET(ac4_local_profiles) && user >= 1 && user <= 3) ctx.r3.u64 = 1;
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
  g_active_user.store(user);
  {
    AsPlayer as(user);
    __imp__sub_825896C8(ctx, base);
  }
  LogAfter(ctx, "ContentCreate wrapper", user);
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
