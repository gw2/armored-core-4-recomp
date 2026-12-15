// Armored Core 4 - network call trace (testing). With ac4_log_net on, every socket and XNet call the game makes is logged
// (arguments and result), so SYSTEM LINK can be worked out from facts: what a created match sends, what the game waits for.
// Read-only: each hook calls the original unchanged.

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <dbghelp.h>
#pragma comment(lib, "dbghelp.lib")
#pragma comment(lib, "ws2_32.lib")

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <map>
#include <mutex>
#include <random>
#include <vector>
#include <string>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/system/kernel_state.h>
#include <rex/system/xsocket.h>

#include "ac4_online.h"
#include "tunnel.h"

REXCVAR_DEFINE_BOOL(ac4_log_net, false, "AC4", "Log every socket and XNet call the game makes (testing)");

REXCVAR_DEFINE_BOOL(ac4_net_link, true, "AC4", "SYSTEM LINK: report an Ethernet link to the game (the SDK reports none, so the game never tried the network)");

REXCVAR_DEFINE_BOOL(ac4_net_reuse, true, "AC4", "SYSTEM LINK: bind sockets with address reuse so two copies of the game on one PC can both listen on the game's ports");

REXCVAR_DEFINE_STRING(ac4_net_ip, "", "AC4",
                      "SYSTEM LINK: this copy's own IPv4 address (empty: the PC's LAN address). Two copies on one PC use 127.0.0.1 and 127.0.0.2");
REXCVAR_DEFINE_STRING(ac4_net_announce, "", "AC4",
                      "SYSTEM LINK: the address this copy announces in its XNADDR instead of its own (testing: a host behind NAT announces a private address)");
REXCVAR_DEFINE_STRING(ac4_net_peers, "", "AC4",
                      "SYSTEM LINK: comma-separated addresses the session search is sent to instead of a LAN broadcast (empty: broadcast), e.g. 127.0.0.1,127.0.0.2");

void Ac4EarlyProfileId();

REX_EXTERN(__imp__sub_828C19E0);  // the game's fatal-assert (formats a message, then stores to address 0)
REX_EXTERN(__imp__sub_82960568);  // socket(owner, af, type, proto)
REX_EXTERN(__imp__sub_82960580);  // closesocket(owner, s)
REX_EXTERN(__imp__sub_829605A0);  // ioctlsocket(owner, s, cmd, argp)
REX_EXTERN(__imp__sub_829605B8);  // setsockopt(owner, s, level, name, val, len)
REX_EXTERN(__imp__sub_829605F8);  // getsockname(owner, s, addr, lenp)
REX_EXTERN(__imp__sub_82960610);  // bind(owner, s, addr, len)
REX_EXTERN(__imp__sub_82960638);  // recvfrom(owner, s, buf, len, flags, from, fromlenp)
REX_EXTERN(__imp__sub_82960658);  // sendto(owner, s, buf, len, flags, to, tolen)
REX_EXTERN(__imp__sub_827B7E18);  // XNetStartup(params)
REX_EXTERN(__imp__sub_827B7EF8);  // XNetCreateKey(kid, key)
REX_EXTERN(__imp__sub_827B7F08);  // XNetRegisterKey(kid, key)
REX_EXTERN(__imp__sub_827B7F28);  // XNetXnAddrToInAddr(xnaddr, kid, inaddr)
REX_EXTERN(__imp__sub_827B7F40);  // XNetInAddrToXnAddr(inaddr, xnaddr, kid)
REX_EXTERN(__imp__sub_827B7F98);  // XNetGetTitleXnAddr(xnaddr)
REX_EXTERN(__imp__sub_827B7FA8);  // XNetGetEthernetLinkStatus()

namespace {
bool On() { return REXCVAR_GET(ac4_log_net); }

uint32_t Be32(const uint8_t* base, uint32_t a) {
  return (uint32_t(base[a]) << 24) | (uint32_t(base[a + 1]) << 16) | (uint32_t(base[a + 2]) << 8) | base[a + 3];
}

// "AF 2 port 3074 addr 192.168.1.5" for a guest sockaddr_in.
std::string Addr(const uint8_t* base, uint32_t a) {
  if (!a) return "(null)";
  char b[96];
  std::snprintf(b, sizeof b, "af %u port %u addr %u.%u.%u.%u", (base[a] << 8) | base[a + 1], (base[a + 2] << 8) | base[a + 3],
                base[a + 4], base[a + 5], base[a + 6], base[a + 7]);
  return b;
}

std::string Hex(const uint8_t* base, uint32_t a, uint32_t n) {
  if (!a) return "";
  if (n > 48) n = 48;
  std::string s;
  char b[4];
  for (uint32_t i = 0; i < n; ++i) { std::snprintf(b, sizeof b, "%02X", base[a + i]); s += b; if ((i & 3) == 3) s += ' '; }
  return s;
}

// The host socket behind a guest socket handle (the SDK keeps it in an XSocket object).
uint64_t HostSocket(uint32_t handle) {
  auto sock = REX_KERNEL_OBJECTS()->LookupObject<rex::system::XSocket>(handle);
  return sock ? sock->native_handle() : ~0ull;
}
void HostOption(uint32_t handle, int level, int name, int value) {
  const uint64_t h = HostSocket(handle);
  if (h == ~0ull) return;
  const int r = setsockopt(static_cast<SOCKET>(h), level, name, reinterpret_cast<const char*>(&value), sizeof value);
  if (On()) REXLOG_INFO("[ac4] net: host setsockopt(socket {}, level {}, name {}, {}) = {}", handle, level, name, value, r);
}

// This copy's IPv4 address (network byte order bytes as a host-order u32, a.b.c.d = 0xAABBCCDD): ac4_net_ip, else the address of
// the interface the PC would use to reach the LAN, else 127.0.0.1.
uint32_t ParseIp(const std::string& t) {
  in_addr a{};
  if (inet_pton(AF_INET, t.c_str(), &a) == 1) return ntohl(a.s_addr);
  return 0;
}
uint32_t LocalIp() {
  if (tunnel::IsOpen()) return tunnel::LocalAddress();  // ONLINE
  const std::string cfg = REXCVAR_GET(ac4_net_ip);
  if (!cfg.empty()) { if (uint32_t v = ParseIp(cfg)) return v; }
  static uint32_t detected = 0;
  if (!detected) {
    SOCKET t = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    sockaddr_in to{};
    to.sin_family = AF_INET;
    to.sin_port = htons(53);
    inet_pton(AF_INET, "192.0.2.1", &to.sin_addr);  // nothing is sent: connect only picks the interface
    if (connect(t, reinterpret_cast<sockaddr*>(&to), sizeof to) == 0) {
      sockaddr_in me{};
      int ml = sizeof me;
      if (getsockname(t, reinterpret_cast<sockaddr*>(&me), &ml) == 0) detected = ntohl(me.sin_addr.s_addr);
    }
    closesocket(t);
    if (!detected) detected = 0x7F000001;
  }
  return detected;
}
std::vector<uint32_t> Peers() {
  std::vector<uint32_t> out;
  const std::string cfg = REXCVAR_GET(ac4_net_peers);
  size_t i = 0;
  while (i <= cfg.size()) {
    size_t j = cfg.find(',', i);
    if (j == std::string::npos) j = cfg.size();
    if (uint32_t v = ParseIp(cfg.substr(i, j - i))) out.push_back(v);
    i = j + 1;
  }
  return out;
}
// The port each of the game's sockets is bound to. While ONLINE is on, what the game sends and fetches goes through the tunnel by
// these numbers, and its own sockets carry nothing.
std::mutex g_ports_mutex;
std::map<uint32_t, uint16_t> g_ports;
void NotePort(uint32_t socket, uint16_t port) {
  std::lock_guard<std::mutex> lock(g_ports_mutex);
  g_ports[socket] = port;
}
uint16_t PortOf(uint32_t socket) {
  std::lock_guard<std::mutex> lock(g_ports_mutex);
  const auto it = g_ports.find(socket);
  return it == g_ports.end() ? 0 : it->second;
}
// True when it was the last one.
bool ForgetPort(uint32_t socket) {
  std::lock_guard<std::mutex> lock(g_ports_mutex);
  return g_ports.erase(socket) && g_ports.empty();
}
uint16_t AddrPort(const uint8_t* base, uint32_t addr) { return uint16_t((base[addr + 2] << 8) | base[addr + 3]); }
void PutPort(uint8_t* base, uint32_t addr, uint16_t port) {
  base[addr + 2] = uint8_t(port >> 8);
  base[addr + 3] = uint8_t(port);
}
void PutIp(uint8_t* base, uint32_t a, uint32_t ip) {
  base[a] = uint8_t(ip >> 24); base[a + 1] = uint8_t(ip >> 16); base[a + 2] = uint8_t(ip >> 8); base[a + 3] = uint8_t(ip);
}
// Fills a guest XNADDR (ina, inaOnline, wPortOnline, abEnet[6], abOnline[20]) for this copy: the SDK leaves the address at
// 127.0.0.1 and the MAC uninitialised, so two copies (or two PCs) would look identical to each other.
void FillXnAddr(uint8_t* base, uint32_t xn, uint32_t ip) {
  std::memset(base + xn, 0, 36);
  PutIp(base, xn, ip);
  base[xn + 10] = 0x02; base[xn + 11] = 0x00;
  PutIp(base, xn + 12, ip);
}
}  // namespace

REX_HOOK_RAW(sub_82960568) {
  const uint32_t af = ctx.r3.u32, type = ctx.r4.u32, proto = ctx.r5.u32;
  __imp__sub_82960568(ctx, base);
  if (On()) REXLOG_INFO("[ac4] net: socket(af {}, type {}, proto {}) = {}", af, type, proto, ctx.r3.s32);
}

REX_HOOK_RAW(sub_82960580) {
  const uint32_t s = ctx.r3.u32;
  __imp__sub_82960580(ctx, base);
  if (ForgetPort(s)) Ac4OnlineNetworkStopped();
  if (On()) REXLOG_INFO("[ac4] net: closesocket({}) = {}", s, ctx.r3.s32);
}

REX_HOOK_RAW(sub_829605B8) {
  const uint32_t s = ctx.r3.u32, level = ctx.r4.u32, name = ctx.r5.u32, val = ctx.r6.u32, len = ctx.r7.u32;
  __imp__sub_829605B8(ctx, base);
  // The SDK accepts SO_BROADCAST (Xbox 0xFFFF / 0x20) but never sets it on the host socket, so a broadcast send fails with
  // WSAEACCES (10013). Set it here.
  if (level == 0xFFFF && name == 0x20 && val && Be32(base, val)) HostOption(s, SOL_SOCKET, SO_BROADCAST, 1);
  if (On()) REXLOG_INFO("[ac4] net: setsockopt({}, level {:X}, name {}, value {}, len {}) = {}", s, level, name,
                        (val && len >= 4) ? Be32(base, val) : 0, len, ctx.r3.s32);
}

REX_HOOK_RAW(sub_829605A0) {
  const uint32_t s = ctx.r3.u32, cmd = ctx.r4.u32, argp = ctx.r5.u32;
  __imp__sub_829605A0(ctx, base);
  if (On()) REXLOG_INFO("[ac4] net: ioctlsocket({}, cmd {:X}, arg {}) = {}", s, cmd, argp ? Be32(base, argp) : 0, ctx.r3.s32);
}

REX_HOOK_RAW(sub_82960610) {
  const uint32_t s = ctx.r3.u32, addr = ctx.r4.u32;
  if (REXCVAR_GET(ac4_net_reuse)) HostOption(s, SOL_SOCKET, SO_REUSEADDR, 1);
  // With an explicit address for this copy, sockets bound to "any" are bound to it instead, so two copies on one PC (127.0.0.1 and
  // 127.0.0.2) each get their own datagrams on the same port numbers.
  // While ONLINE is on they carry nothing (see the tunnel), so they do not listen on the network either: any free port of 127.0.0.1.
  const uint32_t ip = Be32(base, addr + 4);
  const uint16_t port = AddrPort(base, addr);
  if (tunnel::IsOpen()) {
    PutIp(base, addr + 4, 0x7F000001);
    PutPort(base, addr, 0);
  } else if (!REXCVAR_GET(ac4_net_ip).empty() && ip == 0) {
    PutIp(base, addr + 4, LocalIp());
  }
  __imp__sub_82960610(ctx, base);
  PutIp(base, addr + 4, ip);
  PutPort(base, addr, port);
  if (ctx.r3.s32 == 0) NotePort(s, port);
  if (On()) REXLOG_INFO("[ac4] net: bind({}, {}) = {}", s, Addr(base, addr), ctx.r3.s32);
}

REX_HOOK_RAW(sub_829605F8) {
  const uint32_t s = ctx.r3.u32, addr = ctx.r4.u32;
  __imp__sub_829605F8(ctx, base);
  if (const uint16_t port = PortOf(s); port && addr && ctx.r3.s32 >= 0 && tunnel::IsOpen()) PutPort(base, addr, port);  // (the one it asked for)
  if (On()) REXLOG_INFO("[ac4] net: getsockname({}) = {} ({})", s, ctx.r3.s32, Addr(base, addr));
}

REX_HOOK_RAW(sub_82960658) {
  const uint32_t s = ctx.r3.u32, buf = ctx.r4.u32, len = ctx.r5.u32, flags = ctx.r6.u32, to = ctx.r7.u32;
  const bool is_broadcast = to && Be32(base, to + 4) == 0xFFFFFFFFu;
  if (to && tunnel::IsOpen()) {  // ONLINE
    tunnel::Send(PortOf(s), Be32(base, to + 4), AddrPort(base, to), base + buf, len);
    if (On()) REXLOG_INFO("[ac4] net: sendto({}, {} bytes to {}) through the tunnel : {}", s, len, Addr(base, to), Hex(base, buf, len));
    ctx.r3.s64 = len;
    return;
  }
  // A copy with its own LAN address (ac4_net_ip, e.g. a second address on a test LAN adapter) and no peer list sends the way a PC
  // with that address does: real broadcasts, below. Only a loopback address (127.x, which cannot broadcast) or a peer list takes
  // this way.
  if (to && !REXCVAR_GET(ac4_net_ip).empty() && ((LocalIp() >> 24) == 127 || !Peers().empty())) {
    // This copy has its own address (two copies on one PC): the SDK turns the destination of every datagram on a socket flagged for
    // broadcast into the broadcast address (the send then fails as unreachable from a loopback address), so the datagram is sent
    // straight from the host socket: to the peers instead of a broadcast, to the given address otherwise.
    const uint64_t h = HostSocket(s);
    sockaddr_in to_in{};
    to_in.sin_family = AF_INET;
    to_in.sin_port = htons(uint16_t((base[to + 2] << 8) | base[to + 3]));
    int sent = -1, e = 0;
    const uint16_t to_port = AddrPort(base, to);
    std::vector<uint32_t> dests;
    if (is_broadcast) dests = Peers(); else dests.push_back(Be32(base, to + 4));
    for (const uint32_t d : dests) {
      to_in.sin_addr.s_addr = htonl(d);
      const int r = sendto(static_cast<SOCKET>(h), reinterpret_cast<const char*>(base + buf), int(len), int(flags), reinterpret_cast<sockaddr*>(&to_in), sizeof to_in);
      if (r >= 0) sent = r; else e = WSAGetLastError();
      if (On()) REXLOG_INFO("[ac4] net: sendto({}, {} bytes to {}.{}.{}.{}:{}{}) = {} (host error {}) : {}", s, len, d >> 24, (d >> 16) & 255, (d >> 8) & 255, d & 255,
                            to_port, is_broadcast ? " [broadcast sent to a peer]" : "", r, r < 0 ? e : 0, Hex(base, buf, len));
    }
    if (dests.empty() && is_broadcast) sent = int(len);  // nobody to tell: the broadcast is "sent"
    ctx.r3.s64 = sent >= 0 ? sent : -1;
    return;
  }
  if (to && !is_broadcast) {
    // A datagram to one address goes straight from the host socket to it. The SDK's own send fails on a socket flagged for
    // broadcast (WSAENETUNREACH, 10051: the join after a LAN search never reached the host).
    sockaddr_in to_in{};
    to_in.sin_family = AF_INET;
    to_in.sin_port = htons(AddrPort(base, to));
    std::memcpy(&to_in.sin_addr, base + to + 4, 4);
    const int r = sendto(static_cast<SOCKET>(HostSocket(s)), reinterpret_cast<const char*>(base + buf), int(len), int(flags),
                         reinterpret_cast<sockaddr*>(&to_in), sizeof to_in);
    const int e = r < 0 ? WSAGetLastError() : 0;
    ctx.r3.s64 = r;
    if (On()) REXLOG_INFO("[ac4] net: sendto({}, {} bytes to {}) = {} (host error {}) : {}", s, len, Addr(base, to), r, e, Hex(base, buf, len));
    return;
  }
  __imp__sub_82960658(ctx, base);
  int err = ctx.r3.s32 < 0 ? WSAGetLastError() : 0;
  bool proxied = false;
  if (err == WSAEACCES && to) {
    // The game's host socket refuses broadcast datagrams with WSAEACCES (10013) although SO_BROADCAST reads back as set (a fresh
    // socket sends them fine; the cause was not found). Send from a short-lived socket bound to the same local port instead, so
    // the datagram carries the same source port, and report the send as done.
    const uint64_t h = HostSocket(s);
    sockaddr_in me{};
    int ml = sizeof me;
    getsockname(static_cast<SOCKET>(h), reinterpret_cast<sockaddr*>(&me), &ml);
    sockaddr_in to_in{};
    to_in.sin_family = AF_INET;
    to_in.sin_port = htons(uint16_t((base[to + 2] << 8) | base[to + 3]));
    std::memcpy(&to_in.sin_addr, base + to + 4, 4);
    SOCKET t = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    int one = 1;
    setsockopt(t, SOL_SOCKET, SO_BROADCAST, reinterpret_cast<const char*>(&one), sizeof one);
    setsockopt(t, SOL_SOCKET, SO_REUSEADDR, reinterpret_cast<const char*>(&one), sizeof one);
    bind(t, reinterpret_cast<sockaddr*>(&me), sizeof me);
    const int r2 = sendto(t, reinterpret_cast<const char*>(base + buf), int(len), int(flags), reinterpret_cast<sockaddr*>(&to_in), sizeof to_in);
    err = r2 < 0 ? WSAGetLastError() : 0;
    closesocket(t);
    if (r2 >= 0) { ctx.r3.s64 = r2; proxied = true; }
  }
  if (On()) REXLOG_INFO("[ac4] net: sendto({}, {} bytes to {}) = {}{} (host error {}) : {}", s, len, Addr(base, to), ctx.r3.s32, proxied ? " via proxy socket" : "", err, Hex(base, buf, len));
}

// What a search gets back is looked at before the game sees it (ac4_net_checks.cpp).
bool Ac4SearchAnswerMakesSense(const uint8_t* p, uint32_t size);
constexpr uint32_t kSearchReads = 0x821D9DA4;  // where the game's search fetches an answer

static void ReceiveDatagram(PPCContext& ctx, uint8_t* base) {
  const uint32_t s = ctx.r3.u32, buf = ctx.r4.u32, size = ctx.r5.u32, from = ctx.r7.u32;
  if (tunnel::IsOpen()) {  // ONLINE
    uint32_t ip = 0;
    uint16_t port = 0;
    const int n = tunnel::Receive(PortOf(s), base + buf, size, &ip, &port);
    if (n >= 0) {
      if (from) {
        std::memset(base + from, 0, 16);
        base[from + 1] = AF_INET;
        PutPort(base, from, port);
        PutIp(base, from + 4, ip);
      }
      ctx.r3.s64 = n;
      if (On()) REXLOG_INFO("[ac4] net: recvfrom({}) = {} bytes from {} through the tunnel : {}", s, n, Addr(base, from), Hex(base, buf, uint32_t(n)));
      return;
    }
    // Nothing waiting: the game's own socket says so the way the game expects. (What does arrive on it is not ONLINE's. It is dropped.)
    const PPCContext asked = ctx;
    for (int i = 0; i < 16; ++i) {
      ctx = asked;
      __imp__sub_82960638(ctx, base);
      if (ctx.r3.s32 < 0) return;
    }
    ctx.r3.s64 = -1;
    return;
  }
  // An empty datagram is dropped: the game sends none, and takes one for a connection that ended. From an address it does not know, that is a
  // fatal error ("Got completion from unknown destination").
  const PPCContext asked = ctx;
  do {
    ctx = asked;
    __imp__sub_82960638(ctx, base);
  } while (ctx.r3.s32 == 0 && size != 0);
  const int32_t r = ctx.r3.s32;
  // The SDK stores the sender's port already in network order into a big-endian field, so the game would read it byte-swapped
  // (5003 as 35603). Swap it back.
  if (r > 0 && from) std::swap(base[from + 2], base[from + 3]);
  if (On() && r > 0) REXLOG_INFO("[ac4] net: recvfrom({}) = {} bytes from {} : {}", s, r, Addr(base, from), Hex(base, buf, uint32_t(r)));
}

REX_HOOK_RAW(sub_82960638) {
  const PPCContext asked = ctx;
  for (;;) {
    ReceiveDatagram(ctx, base);
    if (ctx.r3.s32 <= 0 || uint32_t(asked.lr) != kSearchReads || Ac4SearchAnswerMakesSense(base + asked.r4.u32, ctx.r3.u32)) return;
    REXLOG_WARN("[ac4] net: the answer to a search makes no sense, {} bytes dropped", ctx.r3.s32);
    ctx = asked;
  }
}

REX_HOOK_RAW(sub_827B7E18) {
  Ac4EarlyProfileId();
  const uint32_t p = ctx.r4.u32;
  __imp__sub_827B7E18(ctx, base);
  if (On()) REXLOG_INFO("[ac4] net: XNetStartup(params {:X}: {}) = {}", p, Hex(base, p, 12), ctx.r3.s32);
}

// XNetCreateKey(kid, key): the SDK returns 1 (failure) and leaves both buffers alone, and the game then gives up starting the
// SYSTEM LINK host ("Failed to start host service", Xbox360SystemLinkSession.cpp line 2395). Fill them with random bytes (a
// system-link key id has the top nibble 0) and report success.
REX_HOOK_RAW(sub_827B7EF8) {
  const uint32_t kid = ctx.r3.u32, key = ctx.r4.u32;
  const int32_t sdk = ctx.r3.s32;
  if (REXCVAR_GET(ac4_net_link) && kid && key) {
    std::random_device rd;
    for (int i = 0; i < 8; ++i) base[kid + i] = uint8_t(rd());
    base[kid] &= 0x0F;
    for (int i = 0; i < 16; ++i) base[key + i] = uint8_t(rd());
    ctx.r3.s64 = 0;
  } else {
    __imp__sub_827B7EF8(ctx, base);
  }
  if (On()) REXLOG_INFO("[ac4] net: XNetCreateKey() = {} (kid {}, key {})", ctx.r3.s32, Hex(base, kid, 8), Hex(base, key, 16));
  (void)sdk;
}

REX_HOOK_RAW(sub_827B7F08) {
  const uint32_t kid = ctx.r3.u32, key = ctx.r4.u32;
  __imp__sub_827B7F08(ctx, base);
  if (REXCVAR_GET(ac4_net_link)) ctx.r3.s64 = 0;
  if (On()) REXLOG_INFO("[ac4] net: XNetRegisterKey(kid {}, key {}) = {}", Hex(base, kid, 8), Hex(base, key, 16), ctx.r3.s32);
}

REX_HOOK_RAW(sub_827B7F28) {
  const uint32_t xn = ctx.r3.u32, kid = ctx.r4.u32, ina = ctx.r5.u32;
  __imp__sub_827B7F28(ctx, base);
  // The SDK reports failure (1) and leaves the output alone; the address is the XNADDR's own (a LAN or loopback address).
  if (REXCVAR_GET(ac4_net_link) && xn && ina) {
    std::memcpy(base + ina, base + xn, 4);
    if (tunnel::IsOpen()) tunnel::Join(Be32(base, ina));
    ctx.r3.s64 = 0;
  }
  if (On()) REXLOG_INFO("[ac4] net: XNetXnAddrToInAddr(xnaddr {}, kid {}) = {} (in_addr {})", Hex(base, xn, 36), Hex(base, kid, 8), ctx.r3.s32, ina ? Hex(base, ina, 4) : "");
}

REX_HOOK_RAW(sub_827B7F40) {
  const uint32_t ina = ctx.r3.u32, xn = ctx.r4.u32;
  __imp__sub_827B7F40(ctx, base);
  if (REXCVAR_GET(ac4_net_link) && xn) { FillXnAddr(base, xn, ina); ctx.r3.s64 = 0; }
  if (On()) REXLOG_INFO("[ac4] net: XNetInAddrToXnAddr(in_addr {:08X}) = {} (xnaddr {})", ina, ctx.r3.s32, Hex(base, xn, 36));
}

REX_HOOK_RAW(sub_827B7F98) {
  const uint32_t xn = ctx.r3.u32;
  __imp__sub_827B7F98(ctx, base);
  if (REXCVAR_GET(ac4_net_link) && xn) {
    const uint32_t announce = ParseIp(REXCVAR_GET(ac4_net_announce));
    FillXnAddr(base, xn, announce && !tunnel::IsOpen() ? announce : LocalIp());
  }
  if (On()) REXLOG_INFO("[ac4] net: XNetGetTitleXnAddr() = {:X} (xnaddr {})", ctx.r3.u32, Hex(base, xn, 36));
}

REX_HOOK_RAW(sub_827B7FA8) {
  __imp__sub_827B7FA8(ctx, base);
  const uint32_t sdk = ctx.r3.u32;
  // The SDK answers 0 (no cable) and the game then never opens a socket for SYSTEM LINK. Report an active 100 Mbit full-duplex
  // link (XNET_ETHERNET_LINK_ACTIVE 1 | 100MBPS 2 | FULL_DUPLEX 8).
  if (REXCVAR_GET(ac4_net_link) && sdk == 0) ctx.r3.u64 = 0x0B;
  if (On()) REXLOG_INFO("[ac4] net: XNetGetEthernetLinkStatus() = {:X} (SDK said {:X})", ctx.r3.u32, sdk);
}

// With ac4_log_net on: when the game reads or writes a guest address below 0x1000 (a null-ish pointer), log the host call stack
// (the game's recompiled functions show up as sub_XXXXXXXX) before the SDK reports the unhandled fault.
namespace {
LONG CALLBACK NullDerefLogger(PEXCEPTION_POINTERS ep) {
  if (!REXCVAR_GET(ac4_log_net)) return EXCEPTION_CONTINUE_SEARCH;
  if (ep->ExceptionRecord->ExceptionCode != EXCEPTION_ACCESS_VIOLATION || ep->ExceptionRecord->NumberParameters < 2)
    return EXCEPTION_CONTINUE_SEARCH;
  const uint64_t addr = ep->ExceptionRecord->ExceptionInformation[1];
  if ((addr & 0xFFFFFFFF) >= 0x1000 || (addr >> 32) == 0) return EXCEPTION_CONTINUE_SEARCH;
  static bool once = false;
  if (once) return EXCEPTION_CONTINUE_SEARCH;
  once = true;
  HANDLE proc = GetCurrentProcess();
  SymSetOptions(SYMOPT_UNDNAME | SYMOPT_DEFERRED_LOADS);
  SymInitialize(proc, nullptr, TRUE);
  void* frames[48];
  const USHORT n = CaptureStackBackTrace(0, 48, frames, nullptr);
  REXLOG_ERROR("[ac4] null deref at {:X}, host stack:", addr);
  alignas(SYMBOL_INFO) char buf[sizeof(SYMBOL_INFO) + 256];
  for (USHORT i = 0; i < n; ++i) {
    auto* sym = reinterpret_cast<SYMBOL_INFO*>(buf);
    sym->SizeOfStruct = sizeof(SYMBOL_INFO);
    sym->MaxNameLen = 255;
    DWORD64 disp = 0;
    if (SymFromAddr(proc, reinterpret_cast<DWORD64>(frames[i]), &disp, sym))
      REXLOG_ERROR("[ac4]   {} {}+{:X}", i, sym->Name, disp);
    else
      REXLOG_ERROR("[ac4]   {} {}", i, frames[i]);
  }
  return EXCEPTION_CONTINUE_SEARCH;
}
const bool g_veh = (AddVectoredExceptionHandler(1, NullDerefLogger), true);
}  // namespace

namespace {
std::string GuestStr(const uint8_t* base, uint32_t a) {
  if (a < 0x10000 || a > 0xBFFFFFFF) { char b[16]; std::snprintf(b, sizeof b, "%X", a); return b; }
  std::string r;
  for (int i = 0; i < 200 && base[a + i]; ++i) r += char(base[a + i]);
  return r;
}
}  // namespace

REX_HOOK_RAW(sub_828C19E0) {
  if (REXCVAR_GET(ac4_log_net)) {
    REXLOG_ERROR("[ac4] game assert: format \"{}\" args {} | {} | {}", GuestStr(base, 0x820F30C0), GuestStr(base, ctx.r3.u32),
                 GuestStr(base, ctx.r4.u32), GuestStr(base, ctx.r5.u32));
  }
  __imp__sub_828C19E0(ctx, base);
}
