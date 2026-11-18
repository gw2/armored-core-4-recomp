// Armored Core 4 - ONLINE: connect to a match by IP address. See ac4_online.h.
//
// The MULTIPLAYER menu's first button was "Xbox Live" (greyed out: there is no Xbox Live). It is now ONLINE:
//   - The game greys the button unless a "network state" word reads 2 (signed in to Live). That word is built by sub_8235F0F0 for the
//     menu's own two readers (return addresses 82325754 and 8232994C); it is made 2 there, so the button is lit and selectable.
//   - Its label and help text come from the text table (ids 10110 and 10120): the text lookup (sub_8249C270) answers ours.
//   - Pressing it (the button's key handler, sub_82388E08, with key 5800 for the control with id 1B58) opens the on-screen keyboard for
//     the host's address instead of the game's Xbox Live path. Accepted, the SYSTEM LINK button is pressed for the player: the
//     SYSTEM LINK screen (ENTER MATCH / CREATE MATCH) follows, with the session search sent to that address (see ac4_netlog.cpp)
//     instead of being broadcast on the LAN. An empty address means "host": CREATE MATCH, and others type this PC's address.
//   - Pressing SYSTEM LINK itself goes back to the LAN broadcast.

#include "ac4_online.h"

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>

#include <atomic>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <string>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/system/kernel_state.h>

#include "ac4_hooks.h"
#include "ac4_keyboard.h"
#include "ac4_userdata.h"

REXCVAR_DEFINE_BOOL(ac4_online, true, "AC4", "MULTIPLAYER: the Xbox Live button is ONLINE, connecting to a match by IP address");
REXCVAR_DEFINE_STRING(ac4_online_host, "", "AC4", "ONLINE: the address the keyboard starts with (empty: the last one typed)");
REXCVAR_DEFINE_BOOL(ac4_online_ask, true, "AC4", "ONLINE: ask for the address with the keyboard (false: use ac4_online_host at once, for tests)");

REX_EXTERN(__imp__sub_8235F0F0);
REX_EXTERN(__imp__sub_8249C270);
REX_EXTERN(__imp__sub_82388E08);
REX_EXTERN(__imp__sub_824A4D68);  // press the control with an id on a dialog (what A does on a button; the mouse calls it too)

namespace {

constexpr uint32_t kLiveButtonId = 0x1B58, kSystemLinkButtonId = 0x1B59, kButtonVtable = 0x820438B8;
constexpr uint32_t kTextOnline = 10110, kTextOnlineHelp = 10120, kTextSystemLinkMatch = 10844;

std::atomic<bool> g_active{false};       // the ONLINE button started this SYSTEM LINK visit
std::atomic<uint32_t> g_host_ip{0};      // the address typed (0: host)
std::atomic<int> g_pending{0};           // 1: press the SYSTEM LINK button
std::atomic<bool> g_pressing{false};     // the press in flight is ours
std::mutex g_mutex;
std::string g_last_host;
bool g_last_loaded = false;

uint32_t Load32(const uint8_t* base, uint32_t a) {
  return (uint32_t(base[a]) << 24) | (uint32_t(base[a + 1]) << 16) | (uint32_t(base[a + 2]) << 8) | base[a + 3];
}
void Store32(uint8_t* base, uint32_t a, uint32_t v) {
  base[a] = uint8_t(v >> 24); base[a + 1] = uint8_t(v >> 16); base[a + 2] = uint8_t(v >> 8); base[a + 3] = uint8_t(v);
}

std::filesystem::path HostFile() {
  const auto root = Ac4UserDataRoot();
  return root.empty() ? std::filesystem::path() : root / "online_host.txt";
}
std::string LoadLastHost() {
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_last_loaded) {
    g_last_loaded = true;
    g_last_host = REXCVAR_GET(ac4_online_host);
    if (g_last_host.empty()) {
      const auto f = HostFile();
      std::ifstream in(f);
      if (!f.empty() && in) std::getline(in, g_last_host);
    }
  }
  return g_last_host;
}
void SaveLastHost(const std::string& host) {
  std::lock_guard<std::mutex> lock(g_mutex);
  g_last_host = host;
  const auto f = HostFile();
  if (f.empty()) return;
  std::ofstream out(f, std::ios::trunc);
  if (out) out << host << "\n";
}

// "a.b.c.d" or a name; 0 if it is neither (or resolves to nothing).
uint32_t Resolve(const std::string& text) {
  in_addr a{};
  if (inet_pton(AF_INET, text.c_str(), &a) == 1) return ntohl(a.s_addr);
  addrinfo hints{}, *res = nullptr;
  hints.ai_family = AF_INET;
  hints.ai_socktype = SOCK_DGRAM;
  uint32_t ip = 0;
  if (getaddrinfo(text.c_str(), nullptr, &hints, &res) == 0 && res) {
    ip = ntohl(reinterpret_cast<sockaddr_in*>(res->ai_addr)->sin_addr.s_addr);
    freeaddrinfo(res);
  }
  return ip;
}

std::string Narrow(const std::u16string& s) {
  std::string r;
  for (char16_t c : s) if (c >= 32 && c < 127) r.push_back(char(c));
  return r;
}
std::string Trim(std::string s) {
  while (!s.empty() && (s.back() == ' ' || s.back() == '\t')) s.pop_back();
  size_t i = 0;
  while (i < s.size() && (s[i] == ' ' || s[i] == '\t')) ++i;
  return s.substr(i);
}

void AskAddress(const std::u16string& note);

// "192.168.001.5" typed on the numpad: leading zeros go (some resolvers read 010 as octal).
std::string NormalizeIp(const std::string& t) {
  if (t.empty() || t.find_first_not_of("0123456789.") != std::string::npos) return t;
  std::string out, part;
  int octets = 0;
  for (size_t i = 0; i <= t.size(); ++i) {
    if (i == t.size() || t[i] == '.') {
      if (part.empty() || part.size() > 3) return t;
      if (octets++) out += '.';
      out += std::to_string(std::stoi(part));
      part.clear();
    } else part.push_back(t[i]);
  }
  return octets == 4 ? out : t;
}

void Accepted(const std::string& typed) {
  std::string host = NormalizeIp(Trim(typed));
  uint32_t ip = 0;
  if (!host.empty()) {
    ip = Resolve(host);
    if (!ip) {
      REXLOG_INFO("[ac4] online: '{}' is not an address", host);
      AskAddress(u"That is not an address. Try 203.0.113.7");
      return;
    }
  }
  SaveLastHost(host);
  g_host_ip = ip;
  g_active = true;
  g_pending = 1;
  REXLOG_INFO("[ac4] online: {} ({}.{}.{}.{})", host.empty() ? "hosting (no address typed)" : "connecting to " + host, ip >> 24, (ip >> 16) & 255,
              (ip >> 8) & 255, ip & 255);
}

void AskAddress(const std::u16string& note) {
  std::u16string initial;
  const std::string last = LoadLastHost();
  for (char c : last) initial.push_back(char16_t(uint8_t(c)));
  const bool numeric = last.find_first_not_of("0123456789.") == std::string::npos;  // (a name starts on the full keyboard)
  if (!Ac4KeyboardRequest(u"ONLINE", note, initial, 64, [](bool ok, const std::u16string& text) { if (ok) Accepted(Narrow(text)); }, numeric))
    REXLOG_INFO("[ac4] online: the keyboard is busy");
}

void OnlinePressed() {
  if (!REXCVAR_GET(ac4_online_ask)) {
    const std::string host = REXCVAR_GET(ac4_online_host);
    Accepted(host == "-" ? "" : host);  // ("-": no address, host a match; an empty command-line value is not taken)
    return;
  }
  AskAddress(u"Host's IP address. Empty: host a match");
}

// Guest copies of the texts (UTF-16, big-endian), made once.
uint32_t GuestText(uint8_t* base, int which, const char16_t* text) {
  static uint32_t addr[3] = {0, 0, 0};
  if (!addr[which]) {
    size_t n = 0;
    while (text[n]) ++n;
    const uint32_t a = REX_KERNEL_MEMORY()->SystemHeapAlloc(uint32_t((n + 1) * 2));
    for (size_t i = 0; i <= n; ++i) {
      base[a + i * 2] = uint8_t(uint16_t(text[i]) >> 8);
      base[a + i * 2 + 1] = uint8_t(uint16_t(text[i]));
    }
    addr[which] = a;
  }
  return addr[which];
}

// The button with an id among a dialog's controls (0 if there is none).
uint32_t FindButton(const uint8_t* base, uint32_t dialog, uint32_t id) {
  if (dialog < 0x1000) return 0;
  const uint32_t arr = Load32(base, dialog + 0x18), cnt = Load32(base, dialog + 0x1C);
  if (!arr || cnt == 0 || cnt > 400) return 0;
  for (uint32_t i = 0; i < cnt; ++i) {
    const uint32_t c = Load32(base, arr + i * 4);
    if (c > 0x1000 && Load32(base, c) == kButtonVtable && Load32(base, c + 4) == id) return c;
  }
  return 0;
}

}  // namespace

bool Ac4OnlineActive() { return g_active.load(); }
uint32_t Ac4OnlineHostIp() { return g_active.load() ? g_host_ip.load() : 0; }

// The "network state" of the two readers inside the MULTIPLAYER menu (sub_82325710 chooses the first focus, sub_823297A8 lights or
// greys the Xbox Live button): 2 means signed in to Xbox Live.
REX_HOOK_RAW(sub_8235F0F0) {
  const uint32_t lr = uint32_t(ctx.lr), out = ctx.r3.u32;
  __imp__sub_8235F0F0(ctx, base);
  if (REXCVAR_GET(ac4_online) && out && (lr == 0x82325754 || lr == 0x8232994C)) Store32(base, out, 2);
}

// The text table lookup (table, id) -> UTF-16 string.
REX_HOOK_RAW(sub_8249C270) {
  const uint32_t id = ctx.r4.u32;
  __imp__sub_8249C270(ctx, base);
  if (!REXCVAR_GET(ac4_online)) return;
  if (id == kTextOnline) ctx.r3.u32 = GuestText(base, 0, u"ONLINE");
  else if (id == kTextOnlineHelp) ctx.r3.u32 = GuestText(base, 1, u"Connect to a match over the internet\nby typing the host's IP address");
  else if (id == kTextSystemLinkMatch && g_active.load()) ctx.r3.u32 = GuestText(base, 2, u"ONLINE MATCH");
}

// A button's key handler (control, message {0x180, key, 0, 0}).
REX_HOOK_RAW(sub_82388E08) {
  const uint32_t ctl = ctx.r3.u32, msg = ctx.r4.u32;
  if (REXCVAR_GET(ac4_online) && ctl && msg && Load32(base, ctl) == kButtonVtable && Load32(base, msg) == 0x180 && Load32(base, msg + 4) == 0x5800) {
    const uint32_t id = Load32(base, ctl + 4);
    if (id == kLiveButtonId) {
      REXLOG_INFO("[ac4] online: ONLINE pressed");
      OnlinePressed();
      ctx.r3.u64 = 1;
      return;
    }
    if (id == kSystemLinkButtonId && !g_pressing.load()) g_active = false;  // the player's own SYSTEM LINK: the LAN broadcast again
  }
  __imp__sub_82388E08(ctx, base);
}

// A button press on a dialog (dialog, id): true when ONLINE took it. (The mouse calls this too: it presses buttons without the hook.)
bool Ac4OnlineButton(uint8_t* base, uint32_t dialog, uint32_t id) {
  if (!REXCVAR_GET(ac4_online) || (id != kLiveButtonId && id != kSystemLinkButtonId)) return false;
  if (!FindButton(base, dialog, kLiveButtonId) || !FindButton(base, dialog, kSystemLinkButtonId)) return false;
  if (id == kLiveButtonId) {
    REXLOG_INFO("[ac4] online: ONLINE pressed");
    OnlinePressed();
    return true;
  }
  if (!g_pressing.load()) g_active = false;  // the player's own SYSTEM LINK: the LAN broadcast again
  return false;
}

// dialog, id: the player pressed a button (A on it).
REX_HOOK_RAW(sub_824A4D68) {
  if (Ac4OnlineButton(base, ctx.r3.u32, ctx.r4.u32)) {
    ctx.r3.u64 = 1;
    return;
  }
  __imp__sub_824A4D68(ctx, base);
}

// Called from the pad read on the game thread: presses SYSTEM LINK once the address is in.
void Ac4OnlineTick(PPCContext& ctx, uint8_t* base) {
  if (g_pending.load() != 1 || Ac4KeyboardActive()) return;
  const uint32_t top = Ac4TopDialog(base);
  if (!top || !FindButton(base, top, kSystemLinkButtonId)) return;  // (the MULTIPLAYER menu is not up)
  g_pending = 0;
  g_pressing = true;
  ctx.r3.u64 = top;
  ctx.r4.u64 = kSystemLinkButtonId;
  ctx.lr = 0;
  __imp__sub_824A4D68(ctx, base);
  g_pressing = false;
  REXLOG_INFO("[ac4] online: pressed SYSTEM LINK for the player");
}
