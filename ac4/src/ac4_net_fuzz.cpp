// Armored Core 4 - a test of the game's network code, from the inside: what other players send is damaged after it was put together, so
// that the damage reaches the code that uses the messages, which tests/tunnel/fuzz_proxy.py seldom does. Only in a build configured with
// -DAC4_NET_FUZZ=ON, never in one for playing.

#include "ac4_net_fuzz.h"

#include <algorithm>
#include <bit>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <map>
#include <mutex>
#include <random>
#include <string>
#include <vector>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/system/function_dispatcher.h>
#include <rex/system/kernel_state.h>

REXCVAR_DEFINE_STRING(ac4_net_fuzz, "", "AC4",
                      "Damage what other players send (testing): a text file with the share of messages to damage, e.g. 0.05, a seed, and how many "
                      "messages a second to make up for each stream. It is read every second, so they can change while the game runs");

REX_EXTERN(sub_821A34C0);  // NRRuntime's allocators: the one for messages is at +4, and has Allocate(size) at +0x24 of its table

namespace {

using Clock = std::chrono::steady_clock;

constexpr uint32_t kStart = 8;  // a message: the size of its data 2, who it is for 2 (0: who gets it), type 4

struct Message {
  uint32_t type;
  std::vector<uint8_t> data;
};

std::mutex g_mutex;  // everything below
std::mt19937 g_random;
double g_share = 0, g_made_up = 0;
uint32_t g_seed = 0;
Clock::time_point g_looked{};
std::map<uint32_t, std::vector<Message>> g_seen;        // by port
std::map<uint32_t, Clock::time_point> g_next;           // by stream

void Look() {
  const auto now = Clock::now();
  if (now - g_looked < std::chrono::seconds(1)) return;
  g_looked = now;
  double share = 0, made_up = 0;
  uint32_t seed = 0;
  std::ifstream f(REXCVAR_GET(ac4_net_fuzz));
  if (!(f >> share >> seed)) return;
  f >> made_up;
  if (seed != g_seed) g_random.seed(seed);
  g_seed = seed;
  g_share = share;
  g_made_up = made_up;
}

std::string Damage(uint8_t* p, uint32_t size) {
  static constexpr uint32_t kNumbers[] = {0xFFFFFFFF, 0x7FFFFFFF, 0x80000000, 0, 0xFFFF, 0x7FFF, 0x100, 64, 8};
  auto& r = g_random;
  std::string what;
  for (unsigned n = 1 + r() % 3; size && n--;) {
    uint32_t at = r() % size;
    uint32_t before = 0, after = 0, length = 1;
    if (r() % 8 == 0) {  // (a text without an end)
      length = std::min<uint32_t>(1 + r() % 200, size - at);
      before = p[at];
      after = 0x21;
      std::fill_n(p + at, length, uint8_t(after));
    } else if (r() % 3 == 0) {
      before = p[at];
      after = p[at] ^= uint8_t(1u << (r() % 8));
    } else {
      const uint32_t v = kNumbers[r() % std::size(kNumbers)];
      if (r() % 2) at &= ~3u;  // (most numbers are words)
      length = std::min<uint32_t>(r() % 3 ? 4 : 2, size - at);
      for (uint32_t i = 0; i < length; ++i) {
        before = before << 8 | p[at + i];
        p[at + i] = uint8_t(v >> (8 * (length - 1 - i)));
        after = after << 8 | p[at + i];
      }
    }
    char b[48];
    std::snprintf(b, sizeof b, " @%u/%u %X>%X", at, length, before, after);
    what += b;
  }
  return what;
}

}  // namespace

void Ac4FuzzReceived(uint8_t* message, uint32_t size, uint32_t type, uint32_t port, uint32_t reader) {
  if (REXCVAR_GET(ac4_net_fuzz).empty()) return;
  std::lock_guard<std::mutex> lock(g_mutex);
  Look();
  auto& seen = g_seen[port];
  const auto same = std::find_if(seen.begin(), seen.end(), [&](const Message& m) { return m.type == type; });
  if (same != seen.end()) same->data.assign(message, message + size);
  else {
    seen.push_back({type, {message, message + size}});
    char name[40];  // (each kind once, for looking at)
    std::snprintf(name, sizeof name, ".%X_%08X.bin", port, type);
    std::ofstream(REXCVAR_GET(ac4_net_fuzz) + name, std::ios::binary).write(reinterpret_cast<const char*>(message), size);
  }
  if (std::uniform_real_distribution<>()(g_random) >= g_share) return;
  if (size <= kStart) return;
  const std::string what = Damage(message + kStart, size - kStart);  // (what does not fit its own start is dropped at once)
  REXLOG_INFO("[ac4] fuzz: port {:X} type {:X}, {} bytes, for {:08X}:{}", port, type, size, reader, what);
}

bool Ac4FuzzForge(PPCContext& ctx, uint8_t* base, uint32_t stream, uint32_t port, uint32_t message, uint32_t size) {
  if (REXCVAR_GET(ac4_net_fuzz).empty()) return false;
  auto be32 = [base](uint32_t a) { return uint32_t(base[a]) << 24 | uint32_t(base[a + 1]) << 16 | uint32_t(base[a + 2]) << 8 | base[a + 3]; };
  auto put32 = [base](uint32_t a, uint32_t v) {
    for (int i = 0; i < 4; ++i) base[a + i] = uint8_t(v >> (24 - 8 * i));
  };
  Message m;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    Look();
    auto& seen = g_seen[port];
    const auto now = Clock::now();
    if (g_made_up <= 0 || seen.empty() || now < g_next[stream]) return false;
    g_next[stream] = now + std::chrono::microseconds(int64_t(1e6 / g_made_up));
    m = seen[g_random() % seen.size()];
    if (m.data.size() < kStart) return false;
    if (g_random() % 4 == 0) {  // another type: one of the others', or one near it
      const Message& other = seen[g_random() % seen.size()];
      if (other.data.size() >= kStart) std::copy_n(other.data.begin() + 4, 4, m.data.begin() + 4);
      if (g_random() % 2) m.data[7] = uint8_t(g_random() % 0x30);
    }
    if (g_random() % 4 == 0) m.data.resize(kStart + (g_random() % 2 ? g_random() % (m.data.size() - kStart + 1) : g_random() % 2000), uint8_t(g_random()));
    const std::string what = Damage(m.data.data() + kStart, uint32_t(m.data.size()) - kStart);
    if (g_random() % 20) m.data[0] = uint8_t((m.data.size() - kStart) >> 8), m.data[1] = uint8_t(m.data.size() - kStart);
    std::memcpy(&m.type, &m.data[4], 4);
    m.type = std::byteswap(m.type);
    REXLOG_INFO("[ac4] fuzz: made up port {:X} type {:X}, {} bytes:{}", port, m.type, m.data.size(), what);
  }
  // (in memory of its own from the game's allocator: the reader gives it back)
  const PPCContext asked = ctx;
  sub_821A34C0(ctx, base);
  const uint32_t allocator = be32(ctx.r3.u32 + 4);
  ctx.r3.u64 = allocator;
  ctx.r4.u64 = m.data.size();
  PPCFunc* const allocate = REX_KERNEL_STATE()->function_dispatcher()->GetFunction(be32(be32(allocator) + 0x24));
  if (allocate) allocate(ctx, base);
  const uint32_t at = allocate ? ctx.r3.u32 : 0;
  ctx = asked;
  if (!at) return false;
  std::copy(m.data.begin(), m.data.end(), base + at);
  put32(message, at);
  put32(size, uint32_t(m.data.size()));
  ctx.r3.u64 = 1;
  return true;
}
