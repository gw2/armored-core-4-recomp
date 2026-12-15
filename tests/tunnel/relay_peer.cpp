// One player of relay_core.h with tunnel_core.h on top, on a real socket of this PC, for test_relay_server.py:
//   relay_peer <server's UDP port> <token> <room key>                     hosts
//   relay_peer <server's UDP port> <token> <match id> <match key>         joins that match
// Sends "ping" to the other's game every 50 ms, answers with "pong", and ends well once it has had 20 of them.
#include <winsock2.h>
#include <ws2tcpip.h>

#include <chrono>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>

#include "relay_core.h"

using namespace tunnel;

int main(int argc, char** argv) {
  if (argc != 4 && argc != 5) return 2;
  WSADATA wsa;
  WSAStartup(MAKEWORD(2, 2), &wsa);
  const SOCKET s = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
  sockaddr_in me{};
  me.sin_family = AF_INET;
  me.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  bind(s, reinterpret_cast<sockaddr*>(&me), sizeof me);
  const DWORD wait = 20;
  setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&wait), sizeof wait);
  auto now = [] { return uint64_t(std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count()); };
  std::random_device rd;
  auto random = [&rd](uint8_t* p, size_t n) { while (n--) *p++ = uint8_t(rd()); };
  auto out = [s](const Endpoint& to, const uint8_t* p, size_t n) {
    sockaddr_in a{};
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(to.ip);
    a.sin_port = htons(to.port);
    sendto(s, reinterpret_cast<const char*>(p), int(n), 0, reinterpret_cast<sockaddr*>(&a), sizeof a);
  };
  auto log = [](const std::string& text) { std::printf("%s\n", text.c_str()); };
  const bool hosting = argc == 4;
  Paths paths(out, random, log);
  Core core(Game{{'T', 'S', 'T', '2'}, {5003, 6001}, true}, hosting, Core::RandomAddress(random),
            [&](const Endpoint& to, const uint8_t* p, size_t n) { Paths::IsStandIn(to) ? paths.Send(to, p, n, now()) : out(to, p, n); }, random, log);
  core.SetKeys([&](const Endpoint& at) -> Core::Trust {
    const auto key = paths.KeyOf(at);
    return {key.has_value(), key};
  });
  const auto token = Paths::TokenFrom(argv[2]);
  const auto key = Paths::KeyFrom(argv[hosting ? 3 : 4]);
  if (!token || !key) return 2;
  paths.UseServer({INADDR_LOOPBACK, uint16_t(std::atoi(argv[1]))}, *token, {}, now(), hosting ? key : std::nullopt);
  if (!hosting) core.SetHosts(paths.Call({{*Paths::MatchFrom(argv[3]), *key}}, now()), now());
  int pongs = 0;
  uint64_t ticked = 0, pinged = 0;
  uint32_t other = 0;
  for (const uint64_t end = now() + 15000; now() < end && pongs < 20;) {
    uint8_t buffer[2048];
    sockaddr_in from{};
    int length = sizeof from;
    const int n = recvfrom(s, reinterpret_cast<char*>(buffer), sizeof buffer, 0, reinterpret_cast<sockaddr*>(&from), &length);
    if (n > 0) {
      const Endpoint at{ntohl(from.sin_addr.s_addr), ntohs(from.sin_port)};
      Endpoint player;
      const uint8_t* inner;
      size_t size;
      if (paths.Arrived(buffer, size_t(n), at, now(), &player, &inner, &size) && inner) core.Arrived(inner, size, player, now());
    }
    if (now() - ticked >= 100) {
      ticked = now();
      paths.Tick(ticked);
      core.Tick(ticked);
    }
    Packet p;
    while (core.Receive(5003, &p)) other = p.from;  // (the joiner's search tells the host who is there)
    while (core.Receive(6001, &p)) {
      other = p.from;
      if (std::memcmp(p.data.data(), "ping", 4) == 0) core.SendData(6001, p.from, 6001, reinterpret_cast<const uint8_t*>("pong"), 4, now());
      else ++pongs;
    }
    if (now() - pinged >= 50) {
      pinged = now();
      if (!hosting) core.SendData(5003, kBroadcast, 5003, reinterpret_cast<const uint8_t*>("?"), 1, now());
      if (hosting && other) core.SendData(5003, kBroadcast, 5003, reinterpret_cast<const uint8_t*>("!"), 1, now());
      if (other) core.SendData(6001, other, 6001, reinterpret_cast<const uint8_t*>("ping"), 4, now());
    }
  }
  std::printf("pongs %d\n", pongs);
  // (the other side may still wait for some of ours)
  for (const uint64_t end = now() + 1500; now() < end;) {
    uint8_t buffer[2048];
    const int n = recv(s, reinterpret_cast<char*>(buffer), sizeof buffer, 0);
    Endpoint player;
    const uint8_t* inner;
    size_t size;
    if (n > 0 && paths.Arrived(buffer, size_t(n), {INADDR_LOOPBACK, uint16_t(std::atoi(argv[1]))}, now(), &player, &inner, &size) && inner) core.Arrived(inner, size, player, now());
    Packet p;
    while (core.Receive(6001, &p))
      if (std::memcmp(p.data.data(), "ping", 4) == 0) core.SendData(6001, p.from, 6001, reinterpret_cast<const uint8_t*>("pong"), 4, now());
  }
  return pongs >= 20 ? 0 : 1;
}
