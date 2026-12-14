// Armored Core 4 - checks the game's own network code lacks. It was written for a living room: it believes the lengths, numbers and texts in
// what other players send. Found with tests/tunnel/fuzz_proxy.py, with ac4_net_fuzz.cpp, and by reading the code that takes messages apart.

#include <atomic>
#include <cstdint>
#include <cstring>

#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>

#ifdef AC4_NET_FUZZ
#include "ac4_net_fuzz.h"
#endif

REX_EXTERN(__imp__sub_824B8330);  // SetMotion(machine, player, state): what another player's AC is doing
REX_EXTERN(__imp__sub_821A4FF0);  // NRSession::Receive(player, type, to, size*, when*): the size is the room there is
REX_EXTERN(__imp__sub_824B4160);  // Match::Receive(player, type, to, room)
REX_EXTERN(__imp__sub_824B4120);  // Match::PlayerAt(place)
REX_EXTERN(__imp__sub_821D8028);  // NRSocket::Receive(player, message**, size*): a whole message in memory of its own
REX_EXTERN(__imp__sub_821DFB38);  // NRVDPSocket::Receive, the same

namespace {

uint32_t Be16(const uint8_t* base, uint32_t a) { return (uint32_t(base[a]) << 8) | base[a + 1]; }
uint32_t Be32(const uint8_t* base, uint32_t a) { return (Be16(base, a) << 16) | Be16(base, a + 2); }
void Put32(uint8_t* base, uint32_t a, uint32_t v) {
  for (int i = 0; i < 4; ++i) base[a + i] = uint8_t(v >> (24 - 8 * i));
}

template <typename Receive>
void ReceiveOne(PPCContext& ctx, uint8_t* base, Receive receive) {
  const PPCContext asked = ctx;
  receive(ctx, base);
#ifdef AC4_NET_FUZZ
  const uint32_t socket = asked.r3.u32, player = asked.r4.u32, message = asked.r5.u32, size = asked.r6.u32, port = Be32(base, socket + 4) << 4 | Be32(base, socket + 8);
  if (ctx.r3.u32) {
    const uint32_t at = Be32(base, message), n = Be32(base, size);
    Ac4FuzzReceived(base + at, n, n >= 8 ? Be32(base, at + 4) : 0, port, uint32_t(asked.lr));
  } else if (Be32(base, socket + 0x10) && Be32(base, socket + (player + 5) * 4) != 0xFFFFFFFFu && !base[socket + 0x94 + player] &&
             !base[socket + 0xB4 + player] && Be32(base, socket + 0xD4 + player * 12 + 4) == 0) {
    Ac4FuzzForge(ctx, base, socket * 8 + player, port, message, size);
  }
#endif
}

}  // namespace

REX_HOOK_RAW(sub_821D8028) { ReceiveOne(ctx, base, __imp__sub_821D8028); }
REX_HOOK_RAW(sub_821DFB38) { ReceiveOne(ctx, base, __imp__sub_821DFB38); }

// The pages read every message into one array on their stack and take it for whole. What a short one leaves out is 0, not what the last one said.
REX_HOOK_RAW(sub_821A4FF0) {
  const uint32_t reader = uint32_t(ctx.lr), type = ctx.r5.u32, to = ctx.r6.u32, size = ctx.r7.u32;
  if (const uint32_t room = to && size ? Be32(base, size) : 0; room && room <= 0x10000) std::memset(base + to, 0, room);
  __imp__sub_821A4FF0(ctx, base);
  if ((ctx.r3.u32 & 0xFF) == 0) return;
  // In the lobby, type 0 is a player's record. It starts with the name, 24 letters that are copied as far as the 0 at their end.
  const bool lobby = reader == 0x824C36C4 || reader == 0x824C371C || reader == 0x824C3970 || reader == 0x824C3A04;
  if (lobby && type == 0) base[to + 0x2E] = base[to + 0x2F] = 0;
}

// In a match, the message with room for 168 bytes is the result one player worked out: how many players, and 20 bytes for each with the place
// of another at +12. The reader has room for 8 and believes both numbers.
REX_HOOK_RAW(sub_824B4160) {
  constexpr uint32_t kResult = 0x402, kResultSize = 0xA8, kPlayers = 8;
  const uint32_t type = ctx.r5.u32, to = ctx.r6.u32, room = ctx.r7.u32;
  __imp__sub_824B4160(ctx, base);
  if (ctx.r3.u32 == 0 || type != kResult || room != kResultSize) return;
  const uint32_t players = Be32(base, to);
  if (players > kPlayers) {
    REXLOG_WARN("[ac4] net: a result for {} players dropped", players);
    std::memset(base + to, 0, 4);  // (none yet)
    ctx.r3.u64 = 0;
    return;
  }
  for (uint32_t i = 0; i < players; ++i)
    if (const uint32_t place = to + 4 + i * 20 + 12; Be32(base, place) >= kPlayers) Put32(base, place, i);
}

REX_HOOK_RAW(sub_824B4120) {
  if (ctx.r4.u32 >= 8) ctx.r4.u64 = 0;
  __imp__sub_824B4120(ctx, base);
}

// The answer to a search, from anybody whose address is searched at: 1, the search's number 8, the host 0x44, the size of what follows 4,
// how many properties 4, and for each its id 4, its kind 4, its value (a number 8; kind 4 is a text: its size 4 and the UTF-16 letters with
// the 0 at their end), 1 byte and 4 bytes. The game believes the sizes: it would ask for that much memory, and stop when there is none.
bool Ac4SearchAnswerMakesSense(const uint8_t* p, uint32_t size) {
  constexpr uint32_t kSizeAt = 0x50, kProperties = 0x54, kMostProperties = 64;
  if (size < kProperties) return true;  // (the game says so itself)
  const uint32_t length = Be32(p, kSizeAt);
  if (length < 4 || length > size - kProperties) return false;
  const uint32_t end = kProperties + length, count = Be32(p, kProperties);
  if (count > kMostProperties) return false;
  uint32_t at = kProperties + 4;
  for (uint32_t i = 0; i < count; ++i) {
    if (end - at < 8) return false;
    const bool text = Be32(p, at + 4) == 4;
    at += 8;
    uint32_t value = 8;
    if (text) {
      if (end - at < 4) return false;
      value = Be32(p, at);
      at += 4;
      if (value < 2 || value % 2 || value > end - at || p[at + value - 2] || p[at + value - 1]) return false;
    }
    if (end - at < value + 5) return false;
    at += value + 5;
  }
  return true;
}

// What another player's AC is doing (walking, boosting, falling, ...) comes as a number, and the game takes it for a place in its table of
// 27 states (at +0x2C of the machine, as far as +0x98). With one that is not there, the AC goes on with what it does.
REX_HOOK_RAW(sub_824B8330) {
  constexpr uint32_t kStates = 27;
  if (ctx.r5.u32 >= kStates) {
    static std::atomic<int> told{0};
    if (told.fetch_add(1) < 5) REXLOG_WARN("[ac4] net: there is no state {} for an AC", ctx.r5.u32);
    return;
  }
  __imp__sub_824B8330(ctx, base);
}
