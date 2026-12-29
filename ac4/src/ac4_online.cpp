// Armored Core 4 - ONLINE: matches over the internet through the matchmaking server. See ac4_online.h.
//
// The MULTIPLAYER menu's first button was "Xbox Live" (greyed out: there is no Xbox Live). It is now ONLINE and opens the game's own
// Xbox Live menu (RANKED MATCH, PLAYER MATCH, TRADE, LEADERBOARDS); PLAYER MATCH has QUICK MATCH, CUSTOM MATCH and CREATE MATCH.
//   - The game greys the button unless a "network state" word reads 2 (signed in to Live): it is made 2 for the menu's own readers
//     (sub_8235F0F0 from return addresses 82325754 and 8232994C). The regulation manager's "latest file downloaded" flag (+0x118) is set at
//     the title (ac4_hooks.cpp) so PLAYER MATCH does not refuse.
//   - The label and help texts come from the text table (ids 10110 and 10120): the text lookup (sub_8249C270) answers ours.
//   - Pressing ONLINE (the "press the control with this id" call sub_824A4D68, which the pad's A ends in and the mouse code calls
//     through Ac4OnlineButton) asks the match-select scene (sub_82329D48, scene + page) for the Xbox Live page: the game's own press
//     would fail its Xbox Live checks.
//   - RANKED MATCH asks the server for opponents (1 VS 1, or 4 or 8 pilots). Of the pilots it puts together one hosts: its room is made with
//     the RULES for that many (CREATE MATCH's page and its OK, for the player), and the others enter it like a match from the list. Only
//     these results count for the two leaderboards.
//   - TRADE is the game's own trade screen between two pilots. With Xbox Live its host invited a friend; here the open trades are on the
//     matchmaking server's list (under a version of their own, so they are never among the matches): the player joins one, or opens their own
//     and waits for the other pilot in the trade screen. A trade's room is a system link session of the type TRADE, and the game takes who
//     joins one to the trade screen by itself. In an ONLINE match's lobby the TRADE button is lit too: a trade with a pilot in the room.
//   - QUICK MATCH and CUSTOM MATCH ask for the matchmaking server with the connect form, and join a match from its list; CREATE MATCH
//     hosts and lists the match there. Nobody connects by address (tunnel.cpp refuses it). The Xbox Live buttons
//     would start Xbox Live sessions, so the player's path to the working system link ones is taken for them: back to the MULTIPLAYER
//     menu (page 0), SYSTEM LINK pressed, then ENTER MATCH or CREATE MATCH (ids 1B78 and 1B79 on its own dialog). The session search
//     then goes to the host the server brought instead of a LAN broadcast, and with everything else the game sends through one UDP port
//     (tunnel.h), which is open until the game closes its sockets.
//   - Pressing SYSTEM LINK itself goes back to the LAN broadcast.

#include "ac4_online.h"

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <bit>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <vector>
#include <thread>
#include <chrono>

#include <fmt/format.h>
#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include <rex/system/kernel_state.h>

#include "ac4_hooks.h"
#include "ac4_keep_registers.h"
#include "ac4_keyboard.h"
#include "ac4_match_watch.h"
#include "ac4_mouse_menu.h"
#include "match_watch.h"
#include "ac4_userdata.h"
#include "server_http.h"
#include "tunnel.h"

REXCVAR_DEFINE_BOOL(ac4_online, true, "AC4", "MULTIPLAYER: the Xbox Live button is ONLINE, matches through the matchmaking server");
REXCVAR_DEFINE_INT32(ac4_native_board_fake, 0, "AC4", "Test: pad the native board with fake rows up to this many");
REXCVAR_DEFINE_BOOL(ac4_native_board, true, "AC4", "LEADERBOARDS shows the game's own ranking scene (fed by our server); false: our own list (with the pilot page)");
REXCVAR_DEFINE_INT32(ac4_debug_page, -1, "AC4", "Testing: once the MULTIPLAYER menu is up, ask the game's match-select scene for this page (1 = the Xbox Live submenu); -1: off");
REXCVAR_DEFINE_INT32(ac4_online_port, 0, "AC4", "ONLINE: the port the form starts with / testing: used when ac4_online_ask is false (0: 5003)");
REXCVAR_DEFINE_STRING(ac4_online_server, "", "AC4", "ONLINE: the matchmaking server the form starts with (a name or an IP address, asked over HTTPS; :port if it is not 443; #fingerprint for a server with a certificate of its own; empty: the last one used, at first the server for everybody); testing: with ac4_online_ask=false it is used at once");
REXCVAR_DEFINE_STRING(ac4_online_directory, server_http::kCentral, "AC4", "ONLINE: where SERVER LIST comes from: the server that keeps the list of matchmaking servers (empty: no list)");
REXCVAR_DEFINE_STRING(ac4_online_name, "Pilot", "AC4", "ONLINE: the name the matchmaking server knows this player by");
REXCVAR_DEFINE_STRING(ac4_online_dir, "", "AC4", "Testing: keep online.txt and online_key.txt in this folder instead of next to the saves (two copies on one PC)");
REXCVAR_DEFINE_BOOL(ac4_online_direct, true, "AC4",
                    "Testing: false sends everything of a match through the matchmaking server, as between routers that let nothing through directly");
REXCVAR_DEFINE_STRING(ac4_online_bind, "", "AC4",
                      "Testing: ONLINE listens on this address only (two copies on one PC use 127.0.0.1, which Windows Firewall does not ask about)");
REXCVAR_DEFINE_BOOL(ac4_online_ask, true, "AC4", "ONLINE: ask for the server with the connect form (false: use ac4_online_server and the last settings at once, for tests)");

REX_EXTERN(__imp__sub_8235F0F0);
REX_EXTERN(__imp__sub_8232ACA8);  // a versus match ended: fills the result screen (match scene, results, match data)
REX_EXTERN(__imp__sub_822720A0);  // the display: the AC on show (every frame)
REX_EXTERN(__imp__sub_823C5DF8);  // the display: one of its weapons
REX_EXTERN(sub_823D25B0);  // an AC: empty
REX_EXTERN(sub_823D4680);  // an AC: put together from a record's
REX_EXTERN(sub_823D1E18);  // an AC's parts: the place of a kind of part
REX_EXTERN(sub_824C5268);  // a member list: how many are in it (list)
REX_EXTERN(sub_82324998);  // this copy's slot in the match (the match scene's session)
REX_EXTERN(sub_82327AB8);  // CREATE MATCH's OK (the match-select scene): makes the room with the conditions on the page
REX_EXTERN(__imp__sub_8249C270);
REX_EXTERN(sub_8236F8E8);  // the menu resources (singleton getter)
REX_EXTERN(sub_8235DF60);  // their text tables: messages, menus, ...
REX_EXTERN(__imp__sub_82388E08);
REX_EXTERN(sub_822F3748);  // a container scene: make a child scene the active one (container, child)
REX_EXTERN(__imp__sub_8232F4B8);  // MatchSelectScene init (the container of the match-select page scene and the ranking sub-scene)
REX_EXTERN(__imp__sub_824C82B8);  // the Live manager's 'connecting' check (the ranking scene shows 'Connecting to Xbox Live' while it is true)
REX_EXTERN(__imp__sub_8258B1C0);  // XamUserCreateStatsEnumerator by player (title, xuid, rows, specs count, specs, &size, &handle)
REX_EXTERN(__imp__sub_8258B160);  // XamUserCreateStatsEnumerator by rank (title, first rank, rows, specs count, specs, &size, &handle)
REX_EXTERN(__imp__sub_829B2C78);  // XamEnumerate (handle, buffer, size, &count, overlapped)
REX_EXTERN(__imp__sub_824C8910);
REX_EXTERN(__imp__sub_824C8670);
REX_EXTERN(__imp__sub_821C36B0);
REX_EXTERN(__imp__sub_821C5240);  // statistics requests: the pause after each call (the time it began, in seconds)
REX_EXTERN(sub_821AC470);  // the network manager (singleton getter)
REX_EXTERN(__imp__sub_821AD3B8);
REX_EXTERN(__imp__sub_821AD458);
REX_EXTERN(__imp__sub_821AD660);
REX_EXTERN(__imp__sub_821AD6E0);
REX_EXTERN(__imp__sub_821ADA10);
REX_EXTERN(__imp__sub_821ACE88);
REX_EXTERN(__imp__sub_821C34A0);
REX_EXTERN(__imp__sub_821AC640);
REX_EXTERN(__imp__sub_821AD8C0);
REX_EXTERN(__imp__sub_821AC7D8);
REX_EXTERN(__imp__sub_821ADC48);
REX_EXTERN(sub_821C34A0);  // a stats request: update
REX_EXTERN(sub_821B88E0);  // creates the Live/LAN service object (the global at 0x87E77AEC)
REX_EXTERN(sub_824C8910);  // the reader: fetch a page of rows (reader, first row, kind)
REX_EXTERN(__imp__sub_8219ED88);  // the game's error log (log object, UTF-16BE message)
REX_EXTERN(__imp__sub_8219D080);  // the same with a number (log object, message, value)
REX_EXTERN(sub_824CAFB8);  // the reader's message handler (reader, message): 0x20 = a request finished
REX_EXTERN(sub_821F6198);  // operator new(size, file, line)
REX_EXTERN(__imp__sub_82329D48);  // the match-select scene: go to a page (scene, page)
REX_EXTERN(__imp__sub_824A4D68);  // press the control with an id on a dialog (what A does on a button; the mouse calls it too)

REX_EXTERN(__imp__sub_82325128);  // the lobby: its texts and which buttons are lit (page UI, Xbox Live, match settings, place settings)
REX_EXTERN(sub_824A6FE0);  // a control of a dialog by its name (dialog, name)
REX_EXTERN(sub_824A7B60);  // a control is drawn or not (control, 0 = not)
REX_EXTERN(__imp__sub_82325710);  // the match-select scene's pages: bring one up (page UI, page, hosting, ranked)
REX_EXTERN(sub_82324428);  // the match-select scene: go to another scene (scene, 2 = TRADE)
REX_EXTERN(sub_824CB138);  // a trade's connection: 1 while there is no partner (connection)
REX_EXTERN(sub_823DC118);  // how many schematics are saved (the schematics' store)
REX_EXTERN(sub_82388C50);  // how many entries a list has (list)
REX_EXTERN(__imp__sub_8234F6A0);  // the trade screen: a partner came (screen + 20)
REX_EXTERN(__imp__sub_8234DF38);  // the trade screen: the Xbox guide's friends, to invite one (screen)
REX_EXTERN(__imp__sub_824CB140);  // may what the partner made be shown? (connection)
REX_EXTERN(__imp__sub_824CB1C8);  // may this player trade with the partner? (connection)
REX_EXTERN(__imp__sub_824C3588);  // the lobby: may this player trade with that one? (session manager, player)
REX_EXTERN(sub_824CB128);  // a trade's connection: 1 when it has no session manager
REX_EXTERN(sub_824C18A0);  // (session manager, player): 1 when that player cannot be asked at all
REX_EXTERN(sub_8235E5F8);  // closes the message with this tag
REX_EXTERN(sub_82190138);  // a session event's kind
REX_EXTERN(__imp__sub_8234FA20);  // the partner offers a schematic (screen + 20, schematic, slot)
REX_EXTERN(__imp__sub_8234FA70);  // the partner offers an image (screen + 20, image, slot)
REX_EXTERN(__imp__sub_8234FAE8);  // the partner cleared a slot (screen + 20, slot)
REX_EXTERN(__imp__sub_8234EEA0);  // the partner pressed OK (screen + 20)
REX_EXTERN(__imp__sub_8234E7C0);  // both pressed OK: what the partner offered is saved (screen)
REX_EXTERN(__imp__sub_8234F0C0);  // the trade screen closes (screen, next scene)

REXCVAR_DECLARE(bool, ac4_log_state);  // (the multiplayer tests: the result of a SYSTEM LINK match in the log)

namespace {

constexpr uint32_t kLiveButtonId = 0x1B58, kSystemLinkButtonId = 0x1B59, kButtonVtable = 0x820438B8;
constexpr uint32_t kTextOnline = 10110, kTextOnlineHelp = 10120, kTextSystemLinkMatch = 10844;

std::atomic<bool> g_active{false};       // the ONLINE button started this SYSTEM LINK visit
std::atomic<bool> g_hosting{false};      // it was CREATE MATCH
std::mutex g_native_rows_mutex;
std::vector<Ac4BoardRow> g_native_rows;  // the server's ranking, fetched before the scene opens
std::atomic<bool> g_native_multi{false}; // it is the one of the matches of more than two pilots
std::atomic<uint32_t> g_container{0};    // MatchSelectScene: holds the match-select page scene and the game's ranking scene
std::atomic<int> g_pending{0};           // 1: press the SYSTEM LINK button
std::atomic<bool> g_pressing{false};     // the press in flight is ours
std::mutex g_mutex;
Ac4ConnectResult g_last;
bool g_last_loaded = false;

uint32_t Load32(const uint8_t* base, uint32_t a) {
  return (uint32_t(base[a]) << 24) | (uint32_t(base[a + 1]) << 16) | (uint32_t(base[a + 2]) << 8) | base[a + 3];
}
void Store32(uint8_t* base, uint32_t a, uint32_t v) {
  base[a] = uint8_t(v >> 24); base[a + 1] = uint8_t(v >> 16); base[a + 2] = uint8_t(v >> 8); base[a + 3] = uint8_t(v);
}

std::filesystem::path OnlineDir() {
  const std::string d = REXCVAR_GET(ac4_online_dir);
  return d.empty() ? Ac4UserDataRoot() : std::filesystem::path(d);
}
std::filesystem::path HostFile() {
  const auto root = OnlineDir();
  return root.empty() ? std::filesystem::path() : root / "online.txt";
}
// What the form starts with: the last server and port. A player who has not chosen a server yet has the one for everybody.
Ac4ConnectResult LoadLast() {
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_last_loaded) {
    g_last_loaded = true;
    g_last.server = REXCVAR_GET(ac4_online_server);
    if (REXCVAR_GET(ac4_online_port) > 0) g_last.port = REXCVAR_GET(ac4_online_port);
    const auto f = HostFile();
    std::ifstream in(f);
    std::string line;
    while (!f.empty() && in && std::getline(in, line)) {
      const size_t eq = line.find('=');
      if (eq == std::string::npos) continue;
      const std::string key = line.substr(0, eq), val = line.substr(eq + 1);
      if (key == "server" && REXCVAR_GET(ac4_online_server).empty()) g_last.server = val;
      else if (key == "port" && REXCVAR_GET(ac4_online_port) <= 0) { const int p = std::atoi(val.c_str()); if (p >= 1 && p <= 65000) g_last.port = p; }
    }
  }
  Ac4ConnectResult r = g_last;
  if (r.server.empty()) r.server = server_http::kCentral;
  r.error.clear();
  return r;
}
void SaveLast(const Ac4ConnectResult& c) {
  std::lock_guard<std::mutex> lock(g_mutex);
  g_last = c;
  g_last.error.clear();
  const auto f = HostFile();
  if (f.empty()) return;
  std::ofstream out(f, std::ios::trunc);
  if (out) out << "port=" << c.port << "\nserver=" << c.server << "\n";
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


std::atomic<bool> g_ranked{false};   // the match this copy hosts or enters is one the server made (RANKED MATCH)
std::atomic<int> g_ranked_pilots{2}; // for how many
std::atomic<int> g_notice{0};        // to be said once the player is in the lobby (1: the ranked match is over; 2: the others are gone; 3: only g_not_counted)
std::mutex g_not_counted_mutex;
std::string g_not_counted;           // ... and before it: why the last match does not count (cheating was seen)
std::string g_ticket;                // hosting a ranked match: this copy's ticket for it (g_mutex)
std::atomic<bool> g_trade{false};    // the form and the list are TRADE's, and the room hosted is a trade
std::atomic<bool> g_quick{false};    // the search is QUICK MATCH (the first match) and not CUSTOM MATCH (a list)
std::atomic<bool> g_in_live{false};  // between pressing ONLINE and the SYSTEM LINK press that takes over (our own or the player's)

// ---- the matchmaking server (server\ac4_server.py): HTTPS + JSON (server_http.h), on worker threads (never the game thread) ----
constexpr const char* kTradeProtocol = "5-trade";  // (the trades are listed apart from the matches)
constexpr const char* kProtocol = "5";  // matches are listed and found by this: both sides must run the same one (and speak the same tunnel_core.h)

using HttpReply = server_http::Reply;
HttpReply Http(const std::string& method, const std::string& base, const std::string& path, const std::string& key, const std::string& body) {
  return server_http::Request("ac4", method, base, path, key, body);
}

// The value of "key" in the JSON text (a string without escapes or a number); empty if there is none.
std::string JsonValue(const std::string& j, const std::string& key) {
  const std::string k = "\"" + key + "\"";
  size_t i = j.find(k);
  if (i == std::string::npos) return "";
  i += k.size();
  while (i < j.size() && (j[i] == ' ' || j[i] == ':')) ++i;
  std::string v;
  if (i < j.size() && j[i] == '"') {
    for (++i; i < j.size() && j[i] != '"'; ++i) v.push_back(j[i]);
  } else {
    for (; i < j.size() && (isalnum(uint8_t(j[i])) || j[i] == '-' || j[i] == '.'); ++i) v.push_back(j[i]);
  }
  return v;
}

// The matches in the server's JSON array (objects of plain strings and numbers: the server strips everything else from them).
// key: what the match is sealed with, which the server gave this player (tunnel_core.h).
struct ListedMatch {
  std::string id, key, host_name;
  int players = 0, max_players = 0;
  std::string ping;  // its host's to the server, as the list shows it ("-": the host's game or the server is too old to say)
};
std::vector<ListedMatch> ParseMatches(const std::string& j) {
  std::vector<ListedMatch> out;
  size_t i = 0;
  while ((i = j.find('{', i)) != std::string::npos && out.size() < 50) {
    const size_t e = j.find('}', i);
    if (e == std::string::npos) break;
    const std::string o = j.substr(i, e - i + 1);
    i = e + 1;
    ListedMatch m;
    m.id = JsonValue(o, "id");
    m.key = JsonValue(o, "key");
    m.host_name = JsonValue(o, "host_name");
    m.players = std::atoi(JsonValue(o, "players").c_str());
    m.max_players = std::atoi(JsonValue(o, "max_players").c_str());
    const std::string ping = JsonValue(o, "host_ping");
    m.ping = ping.empty() ? "-" : std::to_string(std::atoi(ping.c_str())) + " ms";
    if (!m.id.empty()) out.push_back(std::move(m));
  }
  return out;
}

std::string ServerBase(const std::string& typed) {
  const auto root = OnlineDir();
  server_http::TrustFile(root.empty() ? std::filesystem::path() : root / "online_servers.txt");
  return server_http::Address(typed);
}

// Goes on to the server at `typed`, after asking the player if it has a certificate of its own that is new to them. `stop` gets the
// reason when they say no, or when it is another certificate than the one they accepted. (Any other trouble is found by `go`.)
void WithServer(const std::string& typed, std::function<void()> go, std::function<void(const std::string&)> stop) {
  std::thread([typed, go = std::move(go), stop = std::move(stop)] {
    const std::string server = ServerBase(typed);
    const HttpReply r = Http("GET", server, "/v1/health", "", "");
    if (r.unknown.empty()) {
      go();
      return;
    }
    if (r.changed) {
      REXLOG_WARN("[ac4] online: {} has another certificate than the accepted one: {}", server, r.unknown);
      stop(server_http::Trouble(r));
      return;
    }
    REXLOG_INFO("[ac4] online: {} has a certificate of its own: asking about {}", server, r.unknown);
    const bool up = Ac4TrustRequest(server, server_http::Grouped(r.unknown), [server, print = r.unknown, go, stop](int pick) {
      if (pick != 0) {
        stop("The server was not trusted");
        return;
      }
      server_http::Trust(server, print);
      REXLOG_INFO("[ac4] online: {} is trusted from now on", server);
      go();
    });
    if (!up) REXLOG_INFO("[ac4] online: the server question is busy");
  }).detach();
}

std::mutex g_key_mutex;

// This player's key on the server (registered on first use; kept in online_key.txt next to the saves, for that server).
std::string PlayerKey(const std::string& server, std::string* error) {
  std::lock_guard<std::mutex> lock(g_key_mutex);
  const auto root = OnlineDir();
  const auto f = root.empty() ? std::filesystem::path() : root / "online_key.txt";
  std::string for_server, key, line;
  {
    std::ifstream in(f);
    while (!f.empty() && in && std::getline(in, line)) {
      if (line.rfind("server=", 0) == 0) for_server = line.substr(7);
      else if (line.rfind("key=", 0) == 0) key = line.substr(4);
    }
  }
  if (!key.empty() && for_server == server) return key;
  std::string name;
  for (char c : REXCVAR_GET(ac4_online_name)) if (isalnum(uint8_t(c)) || c == ' ' || c == '.' || c == '_' || c == '-') name.push_back(c);
  if (name.empty()) name = "Pilot";
  const HttpReply r = Http("POST", server, "/v1/players", "", "{\"name\": \"" + name.substr(0, 24) + "\"}");
  key = JsonValue(r.body, "key");
  if (r.status != 201 || key.empty()) {
    if (error) *error = server_http::Trouble(r);
    return "";
  }
  if (!f.empty()) {
    std::ofstream out(f, std::ios::trunc);
    if (out) out << "server=" << server << "\nkey=" << key << "\n";
  }
  const std::string given = JsonValue(r.body, "name");  // (with a number, if somebody has this name already)
  REXLOG_INFO("[ac4] online: registered with {} as '{}'", server, given.empty() ? name : given);
  return key;
}

// A request with this player's key, which is left in *key. A key the server does not know any more (its data was reset) is
// replaced and the request made once more. Status 0 and *error set: there is no key to be had.
HttpReply HttpWithKey(const std::string& method, const std::string& server, const std::string& path, const std::string& body,
                      std::string* key, std::string* error) {
  *key = PlayerKey(server, error);
  if (key->empty()) return {};
  HttpReply r = Http(method, server, path, *key, body);
  if (r.status != 401) return r;
  REXLOG_INFO("[ac4] online: {} does not know this player any more: registering again", server);
  {
    std::lock_guard<std::mutex> lock(g_key_mutex);
    std::error_code ec;
    if (const auto root = OnlineDir(); !root.empty()) std::filesystem::remove(root / "online_key.txt", ec);
  }
  *key = PlayerKey(server, error);
  return key->empty() ? HttpReply{} : Http(method, server, path, *key, body);
}

void AskConnect(bool host, const std::string& error);
void AskRanked(const std::string& error);
void SearchRoom(const std::string& server, const std::string& token, const std::string& id, const std::string& match_key,
                const std::function<void(const std::string&)>& failed);
void OpenTrade(Ac4ConnectResult c);

// The match this copy is in on the matchmaking server (hosting a listed match, or joined from the list): where the results go. A room
// stays for several matches; a ranked match is played once.
struct ReportTarget {
  std::mutex m;
  std::string server, key, id;
} g_report;
void SetReportTarget(const std::string& server, const std::string& key, const std::string& id) {
  std::lock_guard<std::mutex> lock(g_report.m);
  g_report.server = server; g_report.key = key; g_report.id = id;
}

// This copy's own result ("win", "loss" or "draw"), and what it flew.
struct MatchResult {
  std::string outcome, schematic;
  uint32_t seconds = 0, ap = 0, kills = 0, deaths = 0, players = 2, shots = 0;
  std::vector<std::string> parts;
  std::vector<std::pair<std::string, uint32_t>> others;  // the other pilots as this copy saw them: outcome, AP left (empty: one of them has no result)
  Ac4Watched watched;                                    // cheating this copy saw
};
// The player is told, in the lobby, that the match does not count, and what was seen. `own`: in this copy's own game, by the others'.
void SayNotCounted(const std::string& cheat, bool own) {
  const std::string what = match_watch::InWords(cheat);
  if (what.empty()) return;
  {
    std::lock_guard<std::mutex> lock(g_not_counted_mutex);
    g_not_counted = std::string("This match does not count: cheating was seen.\n") + (own ? "By your game, the others say: " : "By another pilot's game: ") + what + ".";
  }
  int none = 0;
  g_notice.compare_exchange_strong(none, 3);
}
void ReportResult(const MatchResult& mine) {
  std::string server, key, id;
  {
    std::lock_guard<std::mutex> lock(g_report.m);
    server = g_report.server; key = g_report.key; id = g_report.id;
    if (g_ranked.load()) g_report.id.clear();
  }
  if (id.empty()) { REXLOG_INFO("[ac4] online: result {}: not a listed match, nothing reported", mine.outcome); return; }
  // (names: letters the server takes, and nothing that would end the text)
  auto quoted = [](const std::string& text) {
    std::string out = "\"";
    for (char c : text.substr(0, 32)) out.push_back(c >= 32 && c < 127 && c != '"' && c != '\\' ? c : '?');
    return out + "\"";
  };
  std::string body = "{\"outcome\": \"" + mine.outcome + "\", \"seconds\": " + std::to_string(mine.seconds) + ", \"ap\": " + std::to_string(mine.ap) +
                     ", \"kills\": " + std::to_string(mine.kills) + ", \"deaths\": " + std::to_string(mine.deaths) + ", \"players\": " +
                     std::to_string(mine.players) + ", \"shots\": " + std::to_string(std::min<uint32_t>(mine.shots, 100000));
  if (!mine.schematic.empty()) body += ", \"schematic\": " + quoted(mine.schematic);
  body += ", \"parts\": [";
  for (size_t i = 0; i < mine.parts.size() && i < 40; ++i) body += (i ? ", " : "") + quoted(mine.parts[i]);
  body += "]";
  for (size_t i = 0; i < mine.others.size(); ++i) body += (i ? ", [\"" : ", \"others\": [[\"") + mine.others[i].first + "\", " + std::to_string(mine.others[i].second) + "]";
  if (!mine.others.empty()) body += "]";
  if (mine.watched.place >= 0) body += ", \"place\": " + std::to_string(mine.watched.place);
  for (size_t i = 0; i < mine.watched.caught.size(); ++i)
    body += (i ? ", [" : ", \"caught\": [[") + std::to_string(mine.watched.caught[i].first) + ", \"" + mine.watched.caught[i].second + "\"]";
  body += mine.watched.caught.empty() ? "}" : "]}";
  std::thread([server, key, id, outcome = mine.outcome, body]() {
    // (the server asks a game to say it again while the others' reports are not in, so that everybody hears how the match was counted)
    for (int i = 0; i < 6; ++i) {
      if (i) std::this_thread::sleep_for(std::chrono::seconds(4));
      const HttpReply r = Http("POST", server, "/v1/matches/" + id + "/result", key, body);
      if (i) REXLOG_INFO("[ac4] online: the server asked again about match {}: status {} {}", id, r.status, r.body);
      else REXLOG_INFO("[ac4] online: result {} reported for match {}: status {} {}", outcome, id, r.status, r.body);
      if (const std::string cheat = JsonValue(r.body, "caught"); !cheat.empty()) SayNotCounted(cheat, JsonValue(r.body, "who") == "you");
      if (r.status != 200 || JsonValue(r.body, "again").empty()) break;
    }
  }).detach();
}

// This copy's way to the server's rooms (its token), or *error.
std::string RelayToken(const std::string& server, const std::string& key, std::string* error) {
  const HttpReply t = Http("POST", server, "/v1/relay", key, "{\"sealed\": 2}");
  const std::string token = JsonValue(t.body, "token");
  if (t.status == 200 && !token.empty()) return token;
  *error = t.status == 404 ? "The server is too old for this version of the game" : server_http::Trouble(t);
  return "";
}

// MATCHMAKING search: asks the server for open matches; QUICK MATCH joins the first, CUSTOM MATCH shows them.
void SearchServer(Ac4ConnectResult c) {
  const bool trade = g_trade.load(), quick = !trade && g_quick.load();
  std::thread([c, quick, trade]() {
    const std::string server = ServerBase(c.server);
    std::string key, err;
    const HttpReply r = HttpWithKey("GET", server, std::string("/v1/matches?version=") + (trade ? kTradeProtocol : kProtocol), "", &key, &err);
    if (!key.empty()) {
      if (r.status != 200) err = server_http::Trouble(r);
    }
    std::vector<ListedMatch> matches;
    std::string token;
    if (err.empty()) {
      matches = ParseMatches(r.body);
      if (matches.empty() && !trade) err = "No matches listed on the server. Host one, or try again later";
    }
    if (err.empty()) token = RelayToken(server, key, &err);
    if (!err.empty()) {
      REXLOG_INFO("[ac4] online: matchmaking: {}", err);
      AskConnect(false, err);
      return;
    }
    // Join one of them (the match's id and key).
    auto join = [server, key, token](const ListedMatch& match) {
      REXLOG_INFO("[ac4] online: matchmaking: match {}", match.id);
      SetReportTarget(server, key, match.id);
      std::thread([server, key, token, match]() {
        Http("POST", server, "/v1/matches/" + match.id + "/join", key, "");  // (so the result can be reported later)
        SearchRoom(server, token, match.id, match.key, [](const std::string& why) { AskConnect(false, why); });
      }).detach();
    };
    if (quick) {  // QUICK MATCH: the first one
      join(matches[0]);
      return;
    }
    if (trade) {  // TRADE: the open trades, after a row to open one's own
      REXLOG_INFO("[ac4] online: matchmaking: {} trades listed", matches.size());
      Ac4ListScreen screen;
      screen.title = "TRADE";
      screen.about = std::to_string(matches.size()) + (matches.size() == 1 ? " pilot waiting to trade" : " pilots waiting to trade");
      screen.rows.push_back({"OPEN YOUR OWN TRADE", "", ""});
      for (const ListedMatch& m : matches)
        screen.rows.push_back({m.host_name.empty() ? "-" : m.host_name, "", std::to_string(m.players) + " / " + std::to_string(m.max_players)});
      if (!Ac4ListRequest(std::move(screen), [c, join, matches](int pick) {
            if (pick > 0 && pick <= int(matches.size())) join(matches[size_t(pick) - 1]);
            else if (pick == 0) OpenTrade(c);
            else if (pick == -2) SearchServer(c);
            else AskConnect(false, "");
          }))
        REXLOG_INFO("[ac4] online: the trade list is busy");
      return;
    }
    // CUSTOM MATCH: the player chooses from the list (BACK: the form again; REFRESH: ask the server again)
    REXLOG_INFO("[ac4] online: matchmaking: {} matches listed", matches.size());
    Ac4ListScreen screen;
    screen.title = "MATCH LIST";
    for (const ListedMatch& m : matches)
      screen.rows.push_back({m.host_name.empty() ? "-" : m.host_name, m.ping, std::to_string(m.players) + " / " + std::to_string(m.max_players)});
    if (!Ac4ListRequest(std::move(screen), [c, join, matches](int pick) {
          if (pick >= 0 && pick < int(matches.size())) join(matches[size_t(pick)]);
          else if (pick == -2) SearchServer(c);
          else AskConnect(false, "");
        }))
      REXLOG_INFO("[ac4] online: the match list is busy");
  }).detach();
}

// SERVER LIST: the servers the keeper of the list knows, each asked how far away it is, the nearest first. The one chosen is the
// player's server from then on; `again` brings back the form it was asked from.
struct ListedServer {
  std::string name, address;
  int ping = -1;
};
std::string AskForServers(std::vector<ListedServer>* out) {
  const std::string from = REXCVAR_GET(ac4_online_directory);
  if (from.empty()) return "No server list is set in the settings file";
  const HttpReply r = Http("GET", ServerBase(from), "/v1/servers", "", "");
  if (r.status == 404) return "The server at " + from + " keeps no list of servers";
  if (r.status != 200) return server_http::Trouble(r);
  for (size_t i = 0; (i = r.body.find('{', i)) != std::string::npos && out->size() < 500;) {
    const size_t e = r.body.find('}', i);
    if (e == std::string::npos) break;
    const std::string o = r.body.substr(i, e - i + 1);
    i = e + 1;
    ListedServer one{JsonValue(o, "name"), JsonValue(o, "address")};
    if (one.address.empty()) continue;
    if (const std::string print = JsonValue(o, "fingerprint"); !print.empty()) one.address += "#" + print;
    out->push_back(std::move(one));
  }
  std::vector<std::thread> asking;
  constexpr size_t kAtOnce = 32;
  std::atomic<size_t> next{0};
  for (size_t i = 0; i < std::min(kAtOnce, out->size()); ++i)
    asking.emplace_back([&] {
      for (size_t n; (n = next++) < out->size();) (*out)[n].ping = server_http::Ping(server_http::Base((*out)[n].address));
    });
  for (std::thread& t : asking) t.join();
  std::stable_sort(out->begin(), out->end(), [](const ListedServer& a, const ListedServer& b) { return unsigned(a.ping) < unsigned(b.ping); });
  REXLOG_INFO("[ac4] online: {} servers on the list of {}", out->size(), from);
  return "";
}
void ChooseServer(std::function<void()> again) {
  std::thread([again] {
    std::vector<ListedServer> servers;
    const std::string error = AskForServers(&servers);
    if (!error.empty()) REXLOG_INFO("[ac4] online: server list: {}", error);
    Ac4ListScreen screen;
    screen.title = "SERVER LIST";
    screen.about = "nearest first";
    screen.nothing = error.empty() ? "No servers are listed. REFRESH to look again." : error + ".";
    for (const ListedServer& one : servers)
      screen.rows.push_back({one.name, one.address.substr(0, one.address.find('#')), one.ping < 0 ? "no answer" : std::to_string(one.ping) + " ms"});
    const bool up = Ac4ListRequest(std::move(screen), [servers, again](int pick) {
      if (pick == -2) {
        ChooseServer(again);
        return;
      }
      if (pick >= 0 && pick < int(servers.size())) {
        Ac4ConnectResult keep = LoadLast();
        keep.server = servers[size_t(pick)].address;
        SaveLast(keep);
      }
      again();
    });
    if (!up) REXLOG_INFO("[ac4] online: the server list is busy");
  }).detach();
}

// The leaderboard rows in the server's JSON array (objects of plain strings and numbers).
std::vector<Ac4BoardRow> ParseBoard(const std::string& j) {
  std::vector<Ac4BoardRow> out;
  size_t i = 0;
  while ((i = j.find('{', i)) != std::string::npos && out.size() < 100) {
    const size_t e = j.find('}', i);
    if (e == std::string::npos) break;
    const std::string o = j.substr(i, e - i + 1);
    i = e + 1;
    auto num = [&](const char* k) { return std::atoi(JsonValue(o, k).c_str()); };
    Ac4BoardRow b;
    b.name = JsonValue(o, "name");
    if (b.name.empty()) continue;
    b.rank = num("rank"); b.rating = num("rating"); b.battles = num("battles"); b.wins = num("wins"); b.losses = num("losses");
    b.draws = num("draws"); b.kills = num("kills"); b.deaths = num("deaths"); b.seconds = num("seconds"); b.best_ap = num("best_ap");
    out.push_back(b);
  }
  return out;
}

// LEADERBOARDS: one of the server's two rankings (1 VS 1, or the matches of more than two pilots), on the list screen (REFRESH asks again,
// BACK returns to the menu).
void ShowBoard(int select, bool multi);
std::string BoardPath(bool multi, int limit) { return "/v1/leaderboard?game=ac4&limit=" + std::to_string(limit) + "&board=" + (multi ? "multi" : "duel"); }

// A pilot's page: the server's totals and recent matches for the name (BACK returns to the board on the same row; over the game's own
// ranking, row -1, the page just closes: that board is still there).
void ShowPilot(std::string name, int row, int rank, bool multi) {
  std::thread([name, row, rank, multi]() {
    std::string server = REXCVAR_GET(ac4_online_server);
    if (server.empty()) server = LoadLast().server;
    Ac4PilotStats ps;
    ps.total.name = name;
    ps.total.rank = rank;
    std::string note;
    std::string enc;  // (pilot names are letters, digits, space . _ -: only the space needs encoding)
    for (char c : name) enc += c == ' ' ? std::string("%20") : std::string(1, c);
    const HttpReply r = Http("GET", ServerBase(server), "/v1/pilots/" + enc + "?limit=4&game=ac4", "", "");
    if (r.status != 200) note = server_http::Trouble(r) + ".";
    else {
      const size_t at = r.body.find("\"recent\"");
      const std::string head = r.body.substr(0, at), tail = at == std::string::npos ? std::string() : r.body.substr(at);
      auto num = [&](const char* key) { return std::atoi(JsonValue(head, key).c_str()); };
      Ac4BoardRow& t = ps.total;
      t.rating = num("rating"); t.battles = num("battles"); t.wins = num("wins"); t.losses = num("losses"); t.draws = num("draws");
      t.kills = num("kills"); t.deaths = num("deaths"); t.seconds = num("seconds"); t.best_ap = num("best_ap");
      ps.rating_multi = num("rating_multi");
      if (const HttpReply st = Http("GET", ServerBase(server), "/v1/pilots/" + enc + "/statistics?game=ac4", "", ""); st.status == 200) {
        const size_t parts = st.body.find("\"parts\""), schematics = st.body.find("\"schematics\"");
        ps.shots = std::atoi(JsonValue(st.body, "shots").c_str());
        ps.average_ap = std::atoi(JsonValue(st.body, "average_ap").c_str());
        auto used = [&](size_t from, size_t to, std::vector<Ac4Used>* out) {
          for (size_t i = from; (i = st.body.find('{', i)) < to && out->size() < 5;) {
            const size_t e = st.body.find('}', i);
            if (e == std::string::npos) break;
            const std::string o = st.body.substr(i, e - i + 1);
            i = e + 1;
            out->push_back({JsonValue(o, "name"), std::atoi(JsonValue(o, "count").c_str())});
          }
        };
        if (parts != std::string::npos && schematics != std::string::npos) {
          used(parts, schematics, &ps.parts);
          used(schematics, st.body.size(), &ps.schematics);
        }
      }
      for (size_t i = 0; (i = tail.find('{', i)) != std::string::npos && ps.recent.size() < 4;) {
        const size_t e = tail.find('}', i);
        if (e == std::string::npos) break;
        const std::string o = tail.substr(i, e - i + 1);
        i = e + 1;
        Ac4PilotMatch m;
        m.opponent = JsonValue(o, "opponent"); m.outcome = JsonValue(o, "outcome");
        m.kills = std::atoi(JsonValue(o, "kills").c_str()); m.deaths = std::atoi(JsonValue(o, "deaths").c_str());
        m.seconds = std::atoi(JsonValue(o, "seconds").c_str()); m.ap = std::atoi(JsonValue(o, "ap").c_str());
        ps.recent.push_back(m);
      }
    }
    std::string recent;
    for (const Ac4PilotMatch& m : ps.recent) recent += (recent.empty() ? " (" : " ") + m.outcome;
    REXLOG_INFO("[ac4] online: pilot {}: rating {}, {} won, {} lost, {} drawn; {} recent matches{}{}{}", name, ps.total.rating, ps.total.wins, ps.total.losses,
                ps.total.draws, ps.recent.size(), recent.empty() ? "" : recent + ")", note.empty() ? "" : ": ", note);
    if (!Ac4PilotRequest(ps, note, [row, multi](int) { if (row >= 0) ShowBoard(row, multi); })) REXLOG_INFO("[ac4] online: the pilot screen is busy");
  }).detach();
}

void ShowBoard(int select, bool multi) {
  std::thread([select, multi]() {
    std::string server = REXCVAR_GET(ac4_online_server);
    if (server.empty()) server = LoadLast().server;
    std::vector<Ac4BoardRow> rows;
    std::string note;
    if (Trim(server).empty()) note = "No server set. Enter one under CUSTOM MATCH first.";
    else {
      const HttpReply r = Http("GET", ServerBase(server), BoardPath(multi, 50), "", "");
      if (r.status != 200) note = server_http::Trouble(r) + ". REFRESH to try again.";
      else rows = ParseBoard(r.body);
    }
    REXLOG_INFO("[ac4] online: leaderboards: {} rows{}{}", rows.size(), note.empty() ? "" : ": ", note);
    if (!Ac4BoardRequest(rows, note, [rows, multi](int pick) {
          if (pick == -2) ShowBoard(0, multi);
          else if (pick >= 0 && pick < int(rows.size())) ShowPilot(rows[pick].name, pick, rows[pick].rank, multi);
        }, select))
      REXLOG_INFO("[ac4] online: the leaderboards screen is busy");
  }).detach();
}

std::atomic<int> g_list_gen{0};
std::atomic<bool> g_room_open{false};             // the hosted match is in its lobby: others may still join
std::atomic<int> g_room_pilots{1};                // how many are in that lobby, this copy with them
// The match being played (sub_824BED28): its number, from 1, how many pilots are in it, and when it was last seen going on (milliseconds).
std::atomic<int> g_battle{0};
std::atomic<uint32_t> g_battle_pilots{0};
std::atomic<int64_t> g_battle_at{0};
int64_t Milliseconds() { return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count(); }
std::optional<Ac4ConnectResult> g_to_list;        // hosting, and not on the server's list yet (g_mutex)

// Hosting: list the match, for as many players as its RULES are for, and keep it alive (a heartbeat every 20 seconds) while this copy is hosting.
// While it is played it is on the list for nobody.
// ticket: of a ranked match (the server knows who plays in it, and nobody else sees it).
void ListOnServer(Ac4ConnectResult c, int places, bool trade, std::string ticket) {
  const int gen = ++g_list_gen;
  std::thread([c, gen, places, trade, ticket]() {
    const std::string server = ServerBase(c.server);
    std::string key, err;
    // This copy's ping to the server, for the others' lists of matches: measured now, and with every heartbeat while others can join.
    std::string host_ping;
    auto measure = [&server, &host_ping] {
      const int ms = server_http::Ping(server);
      if (ms < 0) return;
      host_ping = ", \"host_ping\": " + std::to_string(ms);
      REXLOG_INFO("[ac4] online: matchmaking: this host's ping to the server is {} ms", ms);
    };
    measure();
    const HttpReply r = HttpWithKey("POST", server, "/v1/matches",
                                    "{\"port\": " + std::to_string(c.port) + ", \"version\": \"" + (trade ? kTradeProtocol : kProtocol) + "\", \"max_players\": " + std::to_string(places) +
                                        (trade ? std::string() : ticket.empty() ? std::string(", \"rematch\": true, \"vouches\": true") : ", \"vouches\": true, \"ranked\": \"" + ticket + "\"") + ", \"relay\": true, \"sealed\": 2" + host_ping + "}", &key, &err);
    if (key.empty()) { REXLOG_INFO("[ac4] online: matchmaking: not listed: {}", err); return; }
    const std::string id = JsonValue(r.body, "id");
    if (r.status != 201 || id.empty()) {
      REXLOG_INFO("[ac4] online: matchmaking: not listed: {}", server_http::Trouble(r));
      if (!ticket.empty()) g_notice = 2;  // (the others waited too long, or are gone)
      return;
    }
    REXLOG_INFO("[ac4] online: matchmaking: listed as {} on {}, {} {} players", id, server, trade ? "a trade for" : "for", places);
    SetReportTarget(server, key, trade ? "" : id);
    if (!tunnel::UseServer(server, JsonValue(r.body, "relay"), JsonValue(r.body, "room_key"))) REXLOG_WARN("[ac4] online: matchmaking: nobody can join through the server");
    int waited = 0;
    bool told_open = true, gone = false;  // (what the server takes a new listing for: open, one pilot)
    int told_pilots = 1, told_battle = g_battle.load();
    while (g_list_gen.load() == gen && g_active.load() && g_hosting.load()) {
      std::this_thread::sleep_for(std::chrono::milliseconds(500));
      const bool open = g_room_open.load();
      const int pilots = g_room_pilots.load();
      // A match is being played: the server is told who is in it, and takes its results from them alone.
      if (const int battle = g_battle.load(); !trade && !gone && battle != told_battle && Milliseconds() - g_battle_at.load() < 1000) {
        const std::vector<std::string> playing = tunnel::PlayersInBattle();
        if (playing.size() + 1 == g_battle_pilots.load()) {
          std::string ids;
          for (const std::string& one : playing) ids += (ids.empty() ? "\"" : ", \"") + one + "\"";
          const HttpReply told = Http("PUT", server, "/v1/matches/" + id, key, "{\"playing\": [" + ids + "], \"round\": " + std::to_string(battle) + "}");
          REXLOG_INFO("[ac4] online: matchmaking: the server knows the {} pilots of match {}: status {}", playing.size() + 1, battle, told.status);
          if (told.status == 200) told_battle = battle;
        }
      }
      const bool heartbeat = !gone && ++waited % 40 == 0;
      if (gone || (!heartbeat && open == told_open && pilots == told_pilots)) continue;
      if (heartbeat && open) measure();
      const HttpReply kept = Http("PUT", server, "/v1/matches/" + id, key,
                                  "{\"players\": " + std::to_string(pilots) + ", \"open\": " + (open ? "true" : "false") + host_ping + "}");
      if (open != told_open) REXLOG_INFO("[ac4] online: matchmaking: listing {} {}: status {}", id, open ? "open again" + std::string(trade ? "" : ", in the lobby") : trade ? "closed, the trade is not open" : "closed, the match begins", kept.status);
      if (pilots != told_pilots) REXLOG_INFO("[ac4] online: matchmaking: listing {} has {} of {} players: status {}", id, pilots, places, kept.status);
      told_open = open;  // (a server that does not answer is told again with the next heartbeat)
      told_pilots = pilots;
      gone = kept.status == 401 || kept.status == 404 || kept.status == 410;  // (a ranked match with a result reported: the server has closed it)
    }
    if (gone && !ticket.empty()) return;
    Http("DELETE", server, "/v1/matches/" + id, key, "");
    REXLOG_INFO("[ac4] online: matchmaking: listing {} removed", id);
  }).detach();
}

// ONLINE's connection: everything the game sends goes through one UDP port (tunnel.h). The game's own ports are 5001 to 5003, 5020
// and 6001; its host answers a search with a broadcast.
const tunnel::Game kTunnelGame{{'A', 'C', 'T', '4'}, {5001, 5002, 5003, 5020, 6001}, true};
bool OpenTunnel(int port, bool host, std::string* error) {
  tunnel::NeverDirect(!REXCVAR_GET(ac4_online_direct));
  return tunnel::Open(kTunnelGame, uint16_t(port), host, REXCVAR_GET(ac4_online_bind), error);
}
// To host what the form says. c->port becomes the port it is hosted on (another one if the player's is taken, tunnel::OpenHost).
bool OpenHost(Ac4ConnectResult* c, std::string* error) {
  tunnel::NeverDirect(!REXCVAR_GET(ac4_online_direct));
  return tunnel::OpenHost(kTunnelGame, &c->port, !c->server.empty(), REXCVAR_GET(ac4_online_bind), error);
}

void Connected(const Ac4ConnectResult& r, bool host, bool asked = false);

// Searches for a match on the server's list, which brings this copy and its host together (neither has to forward a port). On a worker thread.
void SearchRoom(const std::string& server, const std::string& token, const std::string& id, const std::string& match_key,
                const std::function<void(const std::string&)>& failed) {
  std::string error;
  if (OpenTunnel(0, false, &error) && !tunnel::UseServer(server, token)) error = "The server could not be used to reach the match";
  if (error.empty() && match_key.size() != 64) error = "The server gave no key for this match: it may be older than this game";
  if (error.empty()) {
    tunnel::SetRooms({id}, {match_key}, 4000);
    if (!tunnel::ServerAnswers()) error = "The server does not answer over UDP: its port has to be open for UDP as well";
  }
  if (!error.empty()) {
    REXLOG_INFO("[ac4] online: matchmaking: {}", error);
    tunnel::Close();
    failed(error);
    return;
  }
  REXLOG_INFO("[ac4] online: searching through the server for match {}", id);
  g_hosting = false;
  g_active = true;
  g_pending = 3;
}

// The form was accepted. Every match goes through the server: a host lists its room there, a search asks it for the list.
void Connected(const Ac4ConnectResult& r, bool host, bool asked) {
  g_ranked = false;
  if (host) {
    Ac4ConnectResult keep = LoadLast();  // (hosting changes the port and the server)
    keep.port = r.port;
    keep.server = r.server;
    SaveLast(keep);
    if (!asked) {
      WithServer(r.server, [r] { Connected(r, true, true); }, [](const std::string& why) { AskConnect(true, why); });
      return;
    }
    std::string error;
    Ac4ConnectResult at = r;
    if (!OpenHost(&at, &error)) {
      AskConnect(true, error);
      return;
    }
    g_hosting = true;
    g_active = true;
    g_pending = 4;
    REXLOG_INFO("[ac4] online: hosting on port {}", at.port);
    std::lock_guard<std::mutex> lock(g_mutex);
    g_ticket.clear();
    g_to_list = at;  // (on the list once its lobby is there, with RULES chosen: ListTheRoom)
    return;
  }
  Ac4ConnectResult keep = LoadLast();  // (a search changes the server; the host's port stays)
  keep.server = r.server;
  SaveLast(keep);
  REXLOG_INFO("[ac4] online: searching on the server {}", r.server);
  WithServer(r.server, [r] { SearchServer(r); }, [](const std::string& why) { AskConnect(false, why); });
}

// TRADE, "open your own": as hosting a match, on the port of the last one, but the room is a trade.
void OpenTrade(Ac4ConnectResult c) {
  std::string error;
  if (!OpenHost(&c, &error)) {
    AskConnect(false, error);
    return;
  }
  g_hosting = true;
  g_active = true;
  g_pending = 6;
  REXLOG_INFO("[ac4] online: opening a trade on port {}", c.port);
  std::lock_guard<std::mutex> lock(g_mutex);
  g_to_list = c;  // (on the list once the trade screen has its room: ListTheTrade)
}

void AskConnect(bool host, const std::string& error) {
  Ac4ConnectResult initial = LoadLast();
  if (!Ac4ConnectRequest(host, initial, error, [host](bool ok, const Ac4ConnectResult& r) {
        if (ok && r.list) ChooseServer([host] { AskConnect(host, ""); });
        else if (ok) Connected(r, host);
      }))
    REXLOG_INFO("[ac4] online: the connect form is busy");
}

// RANKED MATCH: waits on the server until it has put this pilot together with others for a match of so many (server\ac4_server.py), or
// until `stop`. Then this copy either hosts the match, with its ticket, or has the match's id and key. Returns what went wrong, or "".
struct RankedMatch {
  bool host = false;
  std::string server, player_key, ticket, id, key;
};
std::string FindOpponents(const std::string& server, int pilots, const std::function<bool()>& stop, RankedMatch* out) {
  constexpr int kAskEvery = 6, kMostSilent = 5;  // (in half seconds; how many questions in a row may go unanswered)
  std::string ticket, key, error;
  for (int silent = 0;;) {
    if (ticket.empty()) {
      const HttpReply r = HttpWithKey("POST", server, "/v1/ranked", std::string("{\"game\": \"ac4\", \"version\": \"") + kProtocol +
                                          "\", \"size\": " + std::to_string(pilots) + ", \"sealed\": 2}", &key, &error);
      if (key.empty()) return error;
      if (r.status == 404) return "The server is too old for RANKED MATCH";
      ticket = JsonValue(r.body, "ticket");
      if (r.status != 201 || ticket.empty()) return server_http::Trouble(r);
      REXLOG_INFO("[ac4] online: ranked: waiting for a match of {} on {}", pilots, server);
    }
    const HttpReply r = Http("GET", server, "/v1/ranked/" + ticket, key, "");
    if (r.status == 404) {  // (the server was started again, or heard nothing of this copy for too long: in the queue again)
      ticket.clear();
    } else if (r.status != 200) {
      if (++silent > kMostSilent) return server_http::Trouble(r);
    } else {
      silent = 0;
      const std::string state = JsonValue(r.body, "state");
      if (!stop() && (state == "host" || state == "join")) {
        *out = {state == "host", server, key, ticket, JsonValue(r.body, "id"), JsonValue(r.body, "key")};
        REXLOG_INFO("[ac4] online: ranked: opponents found: this copy {}", out->host ? "hosts the match" : "joins match " + out->id);
        return "";
      }
    }
    for (int i = 0; i < kAskEvery; ++i) {
      if (stop()) {
        if (!ticket.empty()) Http("DELETE", server, "/v1/ranked/" + ticket, key, "");
        REXLOG_INFO("[ac4] online: ranked: no longer waiting");
        return "";
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(500));
    }
  }
}

// The opponents are there: into the match, as its host or like a match from the list.
void EnterRanked(const Ac4ConnectResult& form, const RankedMatch& found) {
  g_ranked_pilots = form.pilots;
  g_notice = 0;
  if (!found.host) {
    std::thread([found] {
      std::string error;
      const std::string token = RelayToken(found.server, found.player_key, &error);
      if (!error.empty()) {
        AskRanked(error);
        return;
      }
      SetReportTarget(found.server, found.player_key, found.id);
      g_ranked = true;
      SearchRoom(found.server, token, found.id, found.key, [](const std::string& why) {
        g_ranked = false;
        AskRanked(why);
      });
    }).detach();
    return;
  }
  std::string error;
  Ac4ConnectResult at = form;
  if (!OpenHost(&at, &error)) {
    AskRanked(error);
    return;
  }
  g_ranked = true;
  g_hosting = true;
  g_active = true;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    g_ticket = found.ticket;
    g_to_list = at;
  }
  g_pending = 4;
}

// The form was answered: a message until the server has found opponents.
void Ranked(const Ac4ConnectResult& form) {
  struct Wait {
    std::mutex mutex;
    bool cancelled = false;
    std::string error;
    RankedMatch found;
  };
  const auto wait = std::make_shared<Wait>();
  const auto cancelled = [wait] {
    std::lock_guard<std::mutex> lock(wait->mutex);
    return wait->cancelled;
  };
  const bool up = Ac4WaitRequest("RANKED MATCH", form.pilots == 2 ? "Looking for an opponent..." : "Looking for opponents...", [wait, form](int pick) {
    RankedMatch found;
    std::string error;
    {
      std::lock_guard<std::mutex> lock(wait->mutex);
      if (pick != 0) {
        wait->cancelled = true;
        return;
      }
      found = wait->found;
      error = wait->error;
    }
    if (error.empty()) EnterRanked(form, found);
    else AskRanked(error);
  });
  if (!up) {
    REXLOG_INFO("[ac4] online: ranked: another screen is up");
    return;
  }
  std::thread([wait, form, cancelled] {
    RankedMatch found;
    const std::string error = FindOpponents(ServerBase(form.server), form.pilots, cancelled, &found);
    if (!error.empty()) REXLOG_INFO("[ac4] online: ranked: {}", error);
    {
      std::lock_guard<std::mutex> lock(wait->mutex);
      wait->error = error;
      wait->found = found;
    }
    Ac4WaitDone();
  }).detach();
}
void AskRanked(const std::string& error) {
  static std::atomic<int> s_pilots{2};  // (the last choice, for the next time)
  Ac4ConnectResult form = LoadLast();
  form.pilots = s_pilots;
  const bool up = Ac4ConnectRequest(false, form, error, [](bool accepted, const Ac4ConnectResult& answer) {
    if (!accepted) return;
    s_pilots = answer.pilots;
    if (answer.list) {
      ChooseServer([] { AskRanked(""); });
      return;
    }
    Ac4ConnectResult keep = LoadLast();
    keep.server = answer.server;
    SaveLast(keep);
    WithServer(answer.server, [answer] { Ranked(answer); }, [](const std::string& why) { AskRanked(why); });
  });
  if (!up) REXLOG_INFO("[ac4] online: the ranked form is busy");
}

// LEADERBOARDS: which of the two.
void OpenBoard(bool multi) {
  if (!REXCVAR_GET(ac4_native_board) || !g_container.load()) {
    ShowBoard(0, multi);
    return;
  }
  // Fetch the ranking first, off the game thread; the scene opens from it (a server that does not answer shows our own list with the note).
  std::thread([multi]() {
    std::string server = REXCVAR_GET(ac4_online_server);
    if (server.empty()) server = LoadLast().server;
    if (!Trim(server).empty()) {
      const HttpReply r = Http("GET", ServerBase(server), BoardPath(multi, 100), "", "");
      if (r.status == 200) {
        std::vector<Ac4BoardRow> rows = ParseBoard(r.body);
        REXLOG_INFO("[ac4] online: the ranking: {} rows from {}", rows.size(), ServerBase(server));
        { std::lock_guard<std::mutex> lk(g_native_rows_mutex); g_native_rows = std::move(rows); }
        g_native_multi = multi;
        g_pending = 5;
        return;
      }
    }
    REXLOG_INFO("[ac4] online: the ranking did not load: our own list instead");
    ShowBoard(0, multi);
  }).detach();
}
void ChooseBoard() {
  Ac4ListScreen screen;
  screen.title = "LEADERBOARDS";
  screen.about = "ranked matches only";
  screen.refresh = false;
  screen.rows = {{"1 VS 1", "matches of 2 pilots", ""}, {"MORE THAN 2 PILOTS", "matches of 3 to 8", ""}};
  const bool up = Ac4ListRequest(std::move(screen), [](int pick) {
    if (pick < 0) return;
    REXLOG_INFO("[ac4] online: leaderboards: {}", pick == 0 ? "1 VS 1" : "more than 2 pilots");
    OpenBoard(pick == 1);
  });
  if (!up) REXLOG_INFO("[ac4] online: the leaderboards are busy");
}

void StartSearch() {
  if (!REXCVAR_GET(ac4_online_ask)) {  // (testing: the server and port come from the settings)
    Connected(LoadLast(), false);
    return;
  }
  AskConnect(false, "");
}

void StartHost() {
  if (!REXCVAR_GET(ac4_online_ask)) {
    Connected(LoadLast(), true);
    return;
  }
  AskConnect(true, "");
}

// Guest copies of the texts (UTF-16, big-endian), made once.
uint32_t GuestText(uint8_t* base, int which, const char16_t* text) {
  static uint32_t addr[6] = {};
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

// The open dialog that holds a button with this id (0 if none): the second menu (ENTER MATCH / CREATE MATCH, QUICK / CUSTOM / CREATE) is a
// dialog of its own that is not always the one the menus report as the top one.
uint32_t DialogWithButton(const uint8_t* base, uint32_t id, uint32_t not_this) {
  for (const auto& [a, b] : Ac4AllDialogs()) {
    for (uint32_t d : {a, b}) {
      if (d != not_this && FindButton(base, d, id)) return d;
    }
  }
  return 0;
}

}  // namespace

bool Ac4OnlineActive() { return g_active.load(); }
void Ac4OnlineNetworkStopped() {
  if (!g_active.exchange(false)) return;
  g_ranked = false;
  SetReportTarget("", "", "");
  REXLOG_INFO("[ac4] online: left");
  tunnel::Close();
}

// The "network state" of the two readers inside the MULTIPLAYER menu (sub_82325710 chooses the first focus, sub_823297A8 lights or
// greys the Xbox Live button): 2 means signed in to Xbox Live.
REX_HOOK_RAW(sub_8235F0F0) {
  const uint32_t lr = uint32_t(ctx.lr), out = ctx.r3.u32;
  __imp__sub_8235F0F0(ctx, base);
  if (REXCVAR_GET(ac4_online) && out && (lr == 0x82325754 || lr == 0x8232994C)) Store32(base, out, 2);
}

// A versus match ended: the game hands its own results to the result screen (match scene, results, match data). The results are
// the number of players, then 20 bytes for each slot (outcome, AP left, full AP, the slot that destroyed this pilot or its own,
// pilots destroyed: these two stay empty in a 1 VS 1), and the match time in seconds at +0xA4. The outcome is what the screen shows as WIN, LOSE or DRAW (read from
// sub_82355180) and what the game counts for its own statistics. 3 to 5 are matches the game gave up on because the connection or
// the other players were lost (sub_824BE8E0): nobody won those, so they are not reported.
namespace {
constexpr uint32_t kResultSlots = 4, kResultSize = 20, kResultTime = 0xA4;
constexpr uint32_t kSceneSession = 0x44;

// SHOTS: the game's display is given each weapon of the AC on show every frame (sub_822720A0: the AC; sub_823C5DF8: a weapon, its place at
// +0x49, its rounds left at +0x10 and the most it holds at +0x18). A round less is a round fired. After its own AC is down the display can
// show another pilot's, which does not count; nor does a weapon that takes the place of one thrown away. Counted from the first frame of a
// match (g_shots.playing: Ac4OnlineTick ends it in the menus).
struct ShotsFired {
  struct Weapon {
    bool known = false;
    int32_t left = 0, most = 0;
  };
  std::array<Weapon, 32> weapons{};
  uint32_t on_show = 0, own = 0, fired = 0;
  bool playing = false;
};
ShotsFired g_shots;

// PARTS and SCHEMATIC: the match has a record for each pilot (sub_82352F70 reads it): the AC's name at +0x40 and the AC at +0xA0, from which
// the game puts one together. Each kind of part then has its place in it (sub_823D1E18).
void WhatWasFlown(PPCContext& ctx, uint8_t* base, uint32_t match, uint32_t pilot, MatchResult* out) {
  constexpr uint32_t kPilots = 0x228, kPilotSize = 0x1EB4, kAcName = 0x40, kNoAc = 0x80, kAc = 0xA0;
  constexpr uint32_t kKinds = 0x87CA8B9C, kKindCount = 0x27, kParts = 0x20, kPartName = 0x10;
  const uint32_t record = match + kPilots + pilot * kPilotSize;
  if (base[record + kNoAc]) return;
  for (uint32_t i = 0; i < 23; ++i) {
    const uint32_t c = (uint32_t(base[record + kAcName + 2 * i]) << 8) | base[record + kAcName + 2 * i + 1];
    if (!c) break;
    out->schematic.push_back(c >= 32 && c < 127 ? char(c) : '?');
  }
  static uint32_t ac = 0;
  if (!ac) ac = REX_KERNEL_MEMORY()->SystemHeapAlloc(0x800);
  const Ac4KeepRegisters keep(ctx);
  ctx.r3.u64 = ac;
  sub_823D25B0(ctx, base);
  ctx = keep.saved;
  ctx.r3.u64 = ac;
  ctx.r4.u64 = record + kAc;
  sub_823D4680(ctx, base);
  for (uint32_t i = 0; i < kKindCount; ++i) {
    ctx = keep.saved;
    ctx.r3.u64 = ac + kParts;
    ctx.r4.u64 = base[kKinds + i];
    sub_823D1E18(ctx, base);
    const uint32_t part = ctx.r3.u32 ? Load32(base, ctx.r3.u32) : 0;  // (0: nothing there)
    if (!part) continue;
    std::string name;
    for (uint32_t c = part + kPartName; name.size() < 32 && base[c]; ++c) name.push_back(base[c] >= 32 && base[c] < 127 ? char(base[c]) : '?');
    if (!name.empty() && std::find(out->parts.begin(), out->parts.end(), name) == out->parts.end()) out->parts.push_back(name);  // (two of a kind: once)
  }
  ctx = keep.saved;
}

// (online: false: a SYSTEM LINK or split-screen match, only logged, with ac4_log_state: the multiplayer tests read its result too)
void ReportGameResult(PPCContext& ctx, uint8_t* base, uint32_t scene, uint32_t results, uint32_t match, bool online) {
  const uint32_t players = Load32(base, results);
  if (!online && (players < 2 || players > 8)) {
    REXLOG_INFO("[ac4] match over (SYSTEM LINK or split screen: nothing reported)");
    return;
  }
  if (online && (players < 2 || players > 8)) {
    REXLOG_INFO("[ac4] online: match over with {} players: nothing reported", players);
    return;
  }
  uint32_t slot;
  {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = Load32(base, scene + kSceneSession);
    sub_82324998(ctx, base);
    slot = ctx.r3.u32;
  }
  if (slot >= players) {
    REXLOG_WARN("[ac4] online: match over, but slot {} of {} is not in it: nothing reported", slot, players);
    return;
  }
  const uint32_t mine = results + kResultSlots + slot * kResultSize;
  const uint32_t code = Load32(base, mine);
  static constexpr const char* kOutcomes[] = {"win", "loss", "draw"};
  if (code >= std::size(kOutcomes)) {
    REXLOG_INFO("[ac4] online: match over without a result (code {}): nothing reported", code);
    return;
  }
  const float time = std::bit_cast<float>(Load32(base, results + kResultTime));
  MatchResult result;
  result.outcome = kOutcomes[code];
  result.players = players;
  result.ap = uint32_t(std::clamp(int32_t(Load32(base, mine + 4)), 0, 999999));
  result.seconds = time > 0.0f ? uint32_t(std::min(time, 86400.0f)) : 0;
  result.deaths = result.ap == 0 ? 1 : 0;
  if (players == 2) {
    const int32_t other_ap = int32_t(Load32(base, results + kResultSlots + (1 - slot) * kResultSize + 4));
    result.kills = other_ap <= 0 && result.ap > 0 ? 1 : 0;
  } else {
    result.kills = uint32_t(std::clamp(int32_t(Load32(base, mine + 16)), 0, int32_t(players) - 1));
  }
  result.shots = g_shots.fired;
  for (uint32_t i = 0; i < players; ++i) {
    const uint32_t other = results + kResultSlots + i * kResultSize, their_code = Load32(base, other);
    if (i == slot) continue;
    if (their_code >= std::size(kOutcomes)) {  // (who has no result does not report one)
      result.others.clear();
      break;
    }
    result.others.push_back({kOutcomes[their_code], uint32_t(std::clamp(int32_t(Load32(base, other + 4)), 0, 999999))});
  }
  std::string seen;
  for (const auto& [outcome, ap] : result.others) seen += fmt::format("{}{} {}", seen.empty() ? "" : ", ", outcome, ap);
  REXLOG_INFO("[ac4] match over: the others: {}", seen.empty() ? "not all have a result" : seen);
  WhatWasFlown(ctx, base, match, slot, &result);
  result.watched = Ac4WatchOver(base, results, match, slot);
  std::string parts;
  for (const std::string& one : result.parts) parts += (parts.empty() ? "" : ", ") + one;
  REXLOG_INFO("[ac4] {}: slot {} of {}: {}, AP {}, {} destroyed, {} s", online ? "online: match over" : "match over (SYSTEM LINK or split screen: nothing reported)",
              slot, players, result.outcome, result.ap, result.kills, result.seconds);
  REXLOG_INFO("[ac4] match over: flown '{}', {} shots, {} parts: {}", result.schematic, result.shots, result.parts.size(), parts);
  if (!online) return;
  ReportResult(result);
  if (g_ranked.load()) g_notice = 1;
}
}  // namespace

// The versus match's per-frame update (scene, seconds in f1), for the multiplayer tests (ac4_log_state): scene + 52 has 16 bytes for each
// pilot, the first word its pilot object, whose virtual method +84 answers the AP left (what the game puts in the results, sub_823578D8);
// the number of pilots is at +0x1F3AC.
// By it the host also knows that a match is being played, and with how many pilots.
// Every change is told, at most twice a second and always the last two, before a pilot is down and then: "state: match AP <slot 0> <slot 1>". The tests see by it that shots
// decided the match, on both copies, and not a pilot who left the battlefield. Only read, and only with the setting.
// And five times a second what tools\pad_duel.ps1 flies by, as in For Answer: "state: sight <metres> <degrees> <slot>[ partner <metres> <degrees>]...", where the nearest enemy still
// flying is for this copy's own pilot (slot 0), degrees to the right of straight ahead. An AC's matrix (virtual method +56) has its axes at +0 (left),
// +16 (up) and +32 (backward) and its place at +48. The match's judge is at +0xC0, with each slot's team (1 or 2) in the bytes at +0xDC (it decides
// a team match by them: sub_82358F70): a partner is no enemy, and shots hit partners too, so it says where they are.
// Whether the enemy is on the screen, for the same tests: sub_824708C0(model, renderer, matrix) is the game's own decision, for each model and each
// picture it makes, whether the model is drawn (1) or not. The picture being made is told by a number (1: what the player sees; others: shadows and
// the like), and the camera is at the renderer's +0x400, its view-projection at +0x140. An AC is drawn as many models, all near its place, so the
// models drawn within 15 m of the enemy's place are its own: "state: enemy drawn <models> at <x> <y>, <metres> m, <degrees>" (the place on a picture
// of 1280 x 720; 0 models: it is in front of the camera and not drawn), or "state: enemy outside the picture, <metres> m, <degrees>": the camera turns
// ahead of the AC, so an enemy near by can be beside the picture although the AC faces it.
struct EnemySeen {
  std::mutex mutex;  // (the models are drawn on another thread than the match runs on)
  bool known = false;
  float place[3] = {};
  uint32_t models = 0;
  bool in_picture = false;
  float x = 0.0f, y = 0.0f;
};
static EnemySeen g_enemy_seen;
REX_EXTERN(__imp__sub_824708C0);
REX_HOOK_RAW(sub_824708C0) {
  const uint32_t renderer = ctx.r4.u32, matrix = ctx.r5.u32;
  __imp__sub_824708C0(ctx, base);
  if (!REXCVAR_GET(ac4_log_state) || ctx.r3.u32 != 1) return;
  if (Milliseconds() - g_battle_at.load() > 1000) return;
  const uint32_t picture = Load32(base, 0x82B0CC64u + 4 * Load32(base, 0x82B0CC70u));
  if (picture < 0x40000000u || Load32(base, picture + 0x1018) != 1) return;
  auto number = [&](uint32_t at) { return std::bit_cast<float>(Load32(base, at)); };
  std::lock_guard<std::mutex> lock(g_enemy_seen.mutex);
  if (!g_enemy_seen.known) return;
  const float* const e = g_enemy_seen.place;
  const uint32_t view = renderer + 0x400 + 0x140;
  auto clip = [&](uint32_t i) { return e[0] * number(view + 4 * i) + e[1] * number(view + 16 + 4 * i) + e[2] * number(view + 32 + 4 * i) + number(view + 48 + 4 * i); };
  const float w = clip(3);
  if (!(w > 0.0f) || std::abs(clip(0)) > w || std::abs(clip(1)) > w) return;
  g_enemy_seen.in_picture = true;
  g_enemy_seen.x = 640.0f + 640.0f * clip(0) / w;
  g_enemy_seen.y = 360.0f - 360.0f * clip(1) / w;
  const float dx = number(matrix + 0x30) - e[0], dy = number(matrix + 0x34) - e[1], dz = number(matrix + 0x38) - e[2];
  if (dx * dx + dy * dy + dz * dz < 15.0f * 15.0f) ++g_enemy_seen.models;
}

static void LogSight(PPCContext& ctx, uint8_t* base, uint32_t scene, const std::vector<int32_t>& left) {
  static std::chrono::steady_clock::time_point s_told{};
  const auto now = std::chrono::steady_clock::now();
  const bool tell = now - s_told >= std::chrono::milliseconds(200);
  if (left[0] <= 0) {
    std::lock_guard<std::mutex> lock(g_enemy_seen.mutex);
    g_enemy_seen.known = false;
    return;
  }
  if (tell) s_told = now;
  constexpr uint32_t kTeams = 0xC0 + 0xDC;
  auto matrix_of = [&](uint32_t slot) -> std::array<float, 16> {
    std::array<float, 16> m{};
    const uint32_t pilot = Load32(base, scene + 52 + 16 * slot), method = Load32(base, Load32(base, pilot) + 56);
    PPCFunc* const matrix = method >= 0x82000000u && method < 0x83000000u ? REX_KERNEL_STATE()->function_dispatcher()->GetFunction(method) : nullptr;
    if (!matrix) return m;
    ctx.r3.u64 = pilot;
    matrix(ctx, base);
    if (const uint32_t at = ctx.r3.u32; at >= 0x40000000u && at < 0xE0000000u)
      for (uint32_t i = 0; i < 16; ++i) m[i] = std::bit_cast<float>(Load32(base, at + 4 * i));
    return m;
  };
  const auto me = matrix_of(0);
  std::array<float, 16> foe{};
  uint32_t enemy = 0;
  float nearest = 0.0f, degrees = 0.0f;
  std::string partners;
  for (uint32_t i = 1; i < left.size(); ++i) {
    if (left[i] <= 0) continue;
    const auto them = matrix_of(i);
    const float dx = them[12] - me[12], dz = them[14] - me[14], away = std::hypot(dx, dz);
    const float right = std::atan2(-(dx * me[0] + dz * me[2]), -(dx * me[8] + dz * me[10])) * 57.29578f;
    if (left.size() > 2 && base[scene + kTeams + i] == base[scene + kTeams]) {
      partners += fmt::format(" partner {:.0f} {:.0f}", away, right);
      continue;
    }
    if (enemy && away >= nearest) continue;
    enemy = i;
    nearest = away;
    degrees = right;
    foe = them;
  }
  // (the enemy's place is kept up with every frame: an AC flies 20 m and more in the time between two lines)
  uint32_t models = 0;
  float x = 0.0f, y = 0.0f;
  bool looked = false, in_picture = false;
  {
    std::lock_guard<std::mutex> lock(g_enemy_seen.mutex);
    looked = g_enemy_seen.known;
    g_enemy_seen.known = enemy != 0;
    for (int i = 0; i < 3; ++i) g_enemy_seen.place[i] = foe[12 + i];
    if (tell) models = std::exchange(g_enemy_seen.models, 0u), in_picture = std::exchange(g_enemy_seen.in_picture, false), x = g_enemy_seen.x, y = g_enemy_seen.y;
  }
  if (!tell) return;
  // (and where this pilot is, and how much higher the enemy: an AC braced by its own heavy weapon does not move)
  if (enemy) REXLOG_INFO("[ac4] state: own place {:.1f} {:.1f} {:.1f}, the enemy {:.1f} higher", me[12], me[13], me[14], foe[13] - me[13]);
  if (enemy) REXLOG_INFO("[ac4] state: sight {:.0f} {:.0f} {}{}", nearest, degrees, enemy, partners);
  if (enemy && looked && in_picture) REXLOG_INFO("[ac4] state: enemy drawn {} at {:.0f} {:.0f}, {:.0f} m, {:.0f}", models, x, y, nearest, degrees);
  else if (enemy && looked) REXLOG_INFO("[ac4] state: enemy outside the picture, {:.0f} m, {:.0f}", nearest, degrees);
}

// A lobby's message to the player, by the number of its text, for the tests.
REX_EXTERN(__imp__sub_8232A9C8);
REX_HOOK_RAW(sub_8232A9C8) {
  if (REXCVAR_GET(ac4_log_state)) REXLOG_INFO("[ac4] state: lobby message {:X}", ctx.r4.u32);
  __imp__sub_8232A9C8(ctx, base);
}

std::string Ac4RegulationInUse(const uint8_t* base);  // (ac4_hooks.cpp)
REX_EXTERN(__imp__sub_824BED28);
REX_HOOK_RAW(sub_824BED28) {
  const uint32_t scene = ctx.r3.u32;
  __imp__sub_824BED28(ctx, base);
  const uint32_t players = Load32(base, scene + 0x10000 + 62380);
  if (players < 2 || players > 8) return;
  if (const int64_t now = Milliseconds(); true) {  // (what a host tells the server: ListOnServer. A pause this long is the way from one match to the next)
    if (now - g_battle_at.load() > 5000) {
      ++g_battle;
      if (REXCVAR_GET(ac4_log_state)) REXLOG_INFO("[ac4] state: the match is played on regulation {}", Ac4RegulationInUse(base));
    }
    g_battle_pilots = players;
    g_battle_at = now;
  }
  Ac4WatchMatch(ctx, base, scene);
  if (!REXCVAR_GET(ac4_log_state)) return;
  const Ac4KeepRegisters keep(ctx);
  std::string line;
  std::vector<int32_t> left;
  bool down = false;
  for (uint32_t i = 0; i < players; ++i) {
    const uint32_t pilot = Load32(base, scene + 52 + 16 * i);
    if (pilot < 0x82000000u || pilot >= 0xE0000000u) return;
    const uint32_t method = Load32(base, Load32(base, pilot) + 84);
    if (method < 0x82000000u || method >= 0x83000000u) return;
    ctx.r3.u64 = pilot;
    PPCFunc* const ap_left = REX_KERNEL_STATE()->function_dispatcher()->GetFunction(method);
    if (!ap_left) return;
    ap_left(ctx, base);
    const int32_t ap = ctx.r3.s32;
    down = down || ap <= 0;
    left.push_back(ap);
    line += fmt::format(" {}", ap);
  }
  LogSight(ctx, base, scene, left);
  static std::string s_last;
  static std::chrono::steady_clock::time_point s_told{};
  const auto now = std::chrono::steady_clock::now();
  static std::string s_untold;  // (a change since the last one told: said before the line in which a pilot is down, so what they had left is known)
  if (line == s_last) return;
  if (!down && now - s_told < std::chrono::milliseconds(500)) {
    s_untold = line;
    return;
  }
  if (down && !s_untold.empty() && s_untold != s_last) REXLOG_INFO("[ac4] state: match AP{}", s_untold);
  s_untold.clear();
  s_last = line;
  s_told = now;
  REXLOG_INFO("[ac4] state: match AP{}", line);
}

REX_HOOK_RAW(sub_8232ACA8) {
  if (const bool online = REXCVAR_GET(ac4_online) && g_active.load(); online || REXCVAR_GET(ac4_log_state)) ReportGameResult(ctx, base, ctx.r3.u32, ctx.r4.u32, ctx.r5.u32, online);
  else REXLOG_INFO("[ac4] match over (SYSTEM LINK or split screen: nothing reported)");  // (what the tests wait for)
  __imp__sub_8232ACA8(ctx, base);
}

REX_HOOK_RAW(sub_822720A0) {
  g_shots.on_show = ctx.r3.u32;
  __imp__sub_822720A0(ctx, base);
}
REX_HOOK_RAW(sub_823C5DF8) {
  const uint32_t weapon = ctx.r4.u32;
  if (!g_shots.playing) {
    const uint32_t on_show = g_shots.on_show;
    g_shots = {};
    g_shots.on_show = g_shots.own = on_show;
    g_shots.playing = true;
  }
  if (g_shots.own == g_shots.on_show) {
    ShotsFired::Weapon& w = g_shots.weapons[base[weapon + 0x49] & 31];
    const int32_t left = int32_t(Load32(base, weapon + 0x10)), most = int32_t(Load32(base, weapon + 0x18));
    if (w.known && w.most == most && left < w.left) {
      g_shots.fired += uint32_t(w.left - left);
      if (REXCVAR_GET(ac4_log_state))
        REXLOG_INFO("[ac4] state: shot {} (weapon {}: {} left, before {}; of {}, {} and {})", g_shots.fired, base[weapon + 0x49], left, w.left, most,
                    Load32(base, weapon + 0x14), Load32(base, weapon + 0x1C));
    }
    w = {true, left, most};
  }
  __imp__sub_823C5DF8(ctx, base);
}

// The text table lookup (table, id) -> UTF-16 string. The menus' texts are one table, the messages' another with ids of its own (10120
// is "%s has left the session." there): only the menus' are ours.
namespace {
bool IsTextTable(PPCContext& ctx, uint8_t* base, uint32_t table, uint32_t which) {
  const Ac4KeepRegisters keep(ctx);
  sub_8236F8E8(ctx, base);  // the resources, with the tables in them
  if (!ctx.r3.u32) return false;
  sub_8235DF60(ctx, base);
  const uint32_t tables = ctx.r3.u32;
  return tables && table && Load32(base, tables + which) == Load32(base, table);
}
}  // namespace

REX_HOOK_RAW(sub_8249C270) {
  const uint32_t table = ctx.r3.u32, id = ctx.r4.u32;
  __imp__sub_8249C270(ctx, base);
  if (!REXCVAR_GET(ac4_online)) return;
  int slot = -1;
  const char16_t* text = nullptr;
  if (id == kTextOnline) slot = 0, text = u"ONLINE";
  else if (id == kTextOnlineHelp) slot = 1, text = u"Play over the internet,\nthrough a matchmaking server";
  else if (id == 10323 && g_in_live.load()) slot = 4, text = u"Show the pilots' ranking from the matchmaking server.";
  else if (id == 10320 && g_in_live.load()) slot = 3, text = u"The server finds opponents of about your rating.\nThe result counts for the leaderboards.";  // (RANKED MATCH)
  else if (id == kTextSystemLinkMatch && g_active.load()) slot = 2, text = u"ONLINE MATCH";
  // (the game asks to choose a friend, for the Xbox guide's list: here the trade is on the server's list, and somebody comes from there)
  else if (id == 12125 && g_active.load() && g_trade.load()) slot = 5, text = u"Your trade is on the server's list.\nWaiting for a pilot to trade with...";
  if (text && IsTextTable(ctx, base, table, id == 12125 ? 0 : 4)) {
    ctx.r3.u32 = GuestText(base, slot, text);
    static std::atomic<uint32_t> said{0};  // (one bit a slot: each text is logged once, for the menu tests)
    if (REXCVAR_GET(ac4_log_state) && !(said.fetch_or(1u << slot) & (1u << slot))) {
      std::string t;
      for (const char16_t* c = text; *c; ++c) t += *c == u'\n' ? ' ' : char(*c);
      REXLOG_INFO("[ac4] state: text {} '{}'", id, t);
    }
  }
}

// The match-select scene (scene object, page): remembered, and what the pages are called here (watched, the state word at +0x30D3C):
// 0 = the MULTIPLAYER menu, 1 = the Xbox Live menu, 2 = the second menu: PLAYER MATCH (QUICK / CUSTOM / CREATE MATCH) with the scene's
// flag at +0x1B0 clear, SYSTEM LINK (ENTER / CREATE MATCH) with it set.
std::atomic<uint32_t> g_scene{0};
constexpr uint32_t kPageWord = 0x30D3C, kSystemLinkFlag = 0x1B0;
// 8 = the lobby, 9 = the lobby after READY (the host's START; the word at +0x1B0 becomes 1 as the match begins). The match's RULES: 0 = 1 VS 1,
// 1 = TEAM MATCH 4, 2 = TEAM MATCH 8, set by OK of CREATE MATCH; the lobby cannot change them. (Watched, 2026-12-21.)
constexpr uint32_t kLobbyPage = 8, kReadyPage = 9, kRulesWord = 0x30D14;
constexpr uint32_t kCreatePage = 6, kPageRules = 0x30D48;  // (CREATE MATCH: the conditions on the page are at +0x30D40; its OK copies them to +0x30D0C)
constexpr uint32_t kMembers = 0x21698;  // the lobby's member list, eight places (sub_824C5268 counts who is in it)
constexpr uint32_t kRankedId = 0x1B6C, kTradeId = 0x1B6E, kLeaderboardsId = 0x1B6F;      // the Xbox Live menu (PLAYER MATCH is 0x1B6D)
constexpr uint32_t kQuickId = 0x1B7A, kCustomId = 0x1B76, kCreateId = 0x1B77;           // PLAYER MATCH
constexpr uint32_t kRulesId = 0x1B81;  // CREATE MATCH: its RULES row
constexpr uint32_t kEnterMatchId = 0x1B78, kCreateMatchId = 0x1B79;                      // SYSTEM LINK (watched: its own dialog, focus on these)

// A button press on a dialog (dialog, id): true when ONLINE took it. (The mouse calls this too: it presses buttons without the hook.)
bool Ac4OnlineButton(uint8_t* base, uint32_t dialog, uint32_t id) {
  if (!REXCVAR_GET(ac4_online)) return false;
  const uint32_t scene = g_scene.load();
  if (!scene) return false;
  // The MULTIPLAYER menu.
  if ((id == kLiveButtonId || id == kSystemLinkButtonId) && FindButton(base, dialog, kLiveButtonId) && FindButton(base, dialog, kSystemLinkButtonId)) {
    if (id == kLiveButtonId) {
      // ONLINE opens the game's own Xbox Live menu: the scene is asked for that page, as the press would after its Xbox Live checks
      // (which fail without Live: "Lost connection to Xbox Live").
      REXLOG_INFO("[ac4] online: ONLINE pressed: Xbox Live menu");
      g_pending = 2;
      g_in_live = true;
      return true;
    }
    g_in_live = false;
    if (!g_pressing.load()) Ac4OnlineNetworkStopped();  // the player's own SYSTEM LINK: the LAN broadcast again
    return false;
  }
  const uint32_t page = Load32(base, scene + kPageWord);
  // The Xbox Live menu: RANKED MATCH, TRADE and LEADERBOARDS go through the server, PLAYER MATCH is the game's own page (its buttons are taken over below).
  if (g_in_live.load() && page == 1 && (id == kRankedId || id == kTradeId || id == kLeaderboardsId) && FindButton(base, dialog, id)) {
    if (id == kLeaderboardsId) {
      REXLOG_INFO("[ac4] online: LEADERBOARDS pressed");
      ChooseBoard();
      return true;
    }
    if (id == kRankedId) {
      REXLOG_INFO("[ac4] online: RANKED MATCH pressed");
      g_trade = false;
      AskRanked("");
      return true;
    }
    if (id == kTradeId) {
      REXLOG_INFO("[ac4] online: TRADE pressed");
      g_trade = true;
      StartSearch();
      return true;
    }
    REXLOG_INFO("[ac4] online: {:X} needs Xbox Live: not available", id);
    return true;
  }
  // PLAYER MATCH (not SYSTEM LINK: the scene's flag is clear): its three buttons become the system link search and create.
  if (g_in_live.load() && page == 2 && FindButton(base, dialog, kCreateId)) {
    if (id == kQuickId || id == kCustomId) {
      REXLOG_INFO("[ac4] online: {} MATCH pressed: asking for the address", id == kQuickId ? "QUICK" : "CUSTOM");
      g_quick = id == kQuickId;
      g_trade = false;
      StartSearch();
      return true;
    }
    if (id == kCreateId) {
      REXLOG_INFO("[ac4] online: CREATE MATCH pressed");
      g_trade = false;
      StartHost();
      return true;
    }
  }
  return false;
}

// A button's key handler (control, message {0x180, key, 0, 0}): the pad's A and the keyboard's Enter.
REX_HOOK_RAW(sub_82388E08) {
  const uint32_t ctl = ctx.r3.u32, msg = ctx.r4.u32;
  if (REXCVAR_GET(ac4_online) && ctl && msg && Load32(base, ctl) == kButtonVtable && Load32(base, msg) == 0x180 && Load32(base, msg + 4) == 0x5800) {
    if (Ac4OnlineButton(base, Load32(base, ctl + 0xC), Load32(base, ctl + 4))) {
      ctx.r3.u64 = 1;
      return;
    }
  }
  __imp__sub_82388E08(ctx, base);
}

// dialog, id: the player pressed a button (A on it).
REX_HOOK_RAW(sub_824A4D68) {
  if (Ac4OnlineButton(base, ctx.r3.u32, ctx.r4.u32)) {
    ctx.r3.u64 = 1;
    return;
  }
  __imp__sub_824A4D68(ctx, base);
}

REX_HOOK_RAW(sub_8232F4B8) {
  g_container = ctx.r3.u32;
  __imp__sub_8232F4B8(ctx, base);
  const uint32_t c = g_container.load();
  REXLOG_INFO("[ac4] online: container {:08X}: +44 {:08X} +48 {:08X} +4C {:08X} +50 {:08X} +54 {:08X} children +58 {:08X} +5C {:08X} +60 {:08X} +64 {:08X} +68 {:08X}", c,
              Load32(base, c + 0x44), Load32(base, c + 0x48), Load32(base, c + 0x4C), Load32(base, c + 0x50), Load32(base, c + 0x54),
              Load32(base, c + 0x58), Load32(base, c + 0x5C), Load32(base, c + 0x60), Load32(base, c + 0x64), Load32(base, c + 0x68));
}

std::atomic<bool> g_native_board{false};
std::vector<uint32_t> g_native_requests;  // (game thread only)
uint32_t g_native_reader = 0;
bool g_native_fetched = false;
REX_HOOK_RAW(sub_824C82B8) {
  __imp__sub_824C82B8(ctx, base);
  if (g_native_board.load()) {
    const uint32_t manager = Load32(base, 0x87E77AEC);
    if (manager) base[manager + 0x121] = 1;  // (the Live manager's 'connected' byte: the statistics call checks it)
  }
  if (g_native_board.load() && ctx.r3.u32) {
    ctx.r3.u64 = 0;  // (never 'connecting': the board's data comes from our server)
  }
}


// --- the game's own ranking board, fed from our server --------------------------------------------------------------------------------
// The board asks the Xbox Live statistics service for ranked rows: an enumerator by rank (sub_8258B160, answering with a buffer size and a
// handle) and then XamEnumerate (sub_829B2C78) with a buffer to fill with an XUSER_STATS_READ_RESULTS: {numViews, pViews}, each view
// {viewId, totalRows, numRows, pRows}, each row 0x30 bytes {xuid 8, rank 4, pad 4, rating 8, gamertag 16, numColumns 4, pColumns 4}.
// While the board is open both are answered here, with the server's leaderboard, one view per spec the game asked for.
struct NativeStats {
  std::vector<Ac4BoardRow> rows;
  std::vector<uint32_t> views;
};
std::map<uint32_t, NativeStats> g_stats;
uint32_t g_next_stats_handle = 0x7A5C0001;
uint32_t NativeStatsSize(const NativeStats& st) { return 8 + 16 * uint32_t(st.views.size()) + 0x30 * uint32_t(st.rows.size() * st.views.size()); }

void Store64(uint8_t* base, uint32_t a, uint64_t v) { Store32(base, a, uint32_t(v >> 32)); Store32(base, a + 4, uint32_t(v)); }

// Answers an enumerator request: `first` is the first rank wanted, `count` the rows, the specs say which views.
void NativeStatsStart(PPCContext& ctx, uint8_t* base, uint32_t first, uint32_t count) {
  const uint32_t nspecs = ctx.r6.u32, specs = ctx.r7.u32, p_size = ctx.r8.u32, p_handle = ctx.r9.u32;
  NativeStats st;
  {
    {
      std::vector<Ac4BoardRow> all;
      { std::lock_guard<std::mutex> lk(g_native_rows_mutex); all = g_native_rows; }
      for (int k = int(all.size()) + 1; k <= REXCVAR_GET(ac4_native_board_fake); ++k) { Ac4BoardRow f; f.rank = k; f.rating = 900 - k; f.name = "Fake" + std::to_string(k); all.push_back(f); }
      for (uint32_t i = first > 0 ? first - 1 : 0; i < all.size() && st.rows.size() < count; ++i) st.rows.push_back(all[i]);
    }
  }
  for (uint32_t i = 0; i < nspecs && i < 8; ++i) st.views.push_back(Load32(base, specs + 0x88 * i));
  const uint32_t handle = g_next_stats_handle++;
  const uint32_t size = NativeStatsSize(st);
  REXLOG_INFO("[ac4] online: ranking board asked for ranks {}.. ({} rows), {} views: {} rows from the server, buffer {}", first, count, st.views.size(), st.rows.size(), size);
  g_stats[handle] = std::move(st);
  Store32(base, p_size, size);
  Store32(base, p_handle, handle);
  ctx.r3.u64 = 0;
}

// by rank (title, first rank, rows, ...)
REX_HOOK_RAW(sub_8258B160) {
  if (!g_native_board.load()) {
    __imp__sub_8258B160(ctx, base);
    return;
  }
  NativeStatsStart(ctx, base, ctx.r4.u32, ctx.r5.u32);
}

// by player (title, xuid, rows, ...): our server has no xuids, so the top rows answer it too
REX_HOOK_RAW(sub_8258B1C0) {
  if (!g_native_board.load()) {
    __imp__sub_8258B1C0(ctx, base);
    return;
  }
  NativeStatsStart(ctx, base, 1, ctx.r5.u32 ? ctx.r5.u32 : 50);
}

REX_HOOK_RAW(sub_829B2C78) {
  const auto it = g_stats.find(ctx.r3.u32);
  if (it == g_stats.end()) {
    __imp__sub_829B2C78(ctx, base);
    return;
  }
  const NativeStats& st = it->second;
  const uint32_t buf = ctx.r4.u32, size = ctx.r5.u32, p_count = ctx.r6.u32;
  if (size < NativeStatsSize(st)) {
    ctx.r3.u64 = 0x7A;  // ERROR_INSUFFICIENT_BUFFER
    return;
  }
  std::memset(base + buf, 0, size);
  const uint32_t nviews = uint32_t(st.views.size());
  Store32(base, buf, nviews);
  Store32(base, buf + 4, buf + 8);
  uint32_t row_at = buf + 8 + 16 * nviews;
  for (uint32_t v = 0; v < nviews; ++v) {
    const uint32_t view = buf + 8 + 16 * v;
    Store32(base, view, st.views[v]);
    Store32(base, view + 4, uint32_t(st.rows.size()));
    Store32(base, view + 8, uint32_t(st.rows.size()));
    Store32(base, view + 12, row_at);
    for (size_t i = 0; i < st.rows.size(); ++i, row_at += 0x30) {
      const Ac4BoardRow& b = st.rows[i];
      Store64(base, row_at, 0xE000000000000000ull | uint64_t(b.rank));
      Store32(base, row_at + 8, uint32_t(b.rank));
      Store64(base, row_at + 16, uint64_t(int64_t(b.rating)));
      std::memcpy(base + row_at + 24, b.name.data(), std::min<size_t>(b.name.size(), 15));
    }
  }
  if (p_count) Store32(base, p_count, nviews);
  ctx.r3.u64 = 0;  // ERROR_SUCCESS
}


// The pad's keys come to the menu root as a message ({0x180, key}; the pad's A, Enter and a click on a row are 0x5801; B is 0x5800). A on LEADERBOARDS' ranking opens
// the pilot's page. The game's own, RankingDetail, wants Xbox Live. The rows on the page (up to 50, in the server's order) are at +0x1B0 of the list; the
// first word is the first one's rank.
REX_EXTERN(__imp__sub_82386490);
REX_HOOK_RAW(sub_82386490) {
  const uint32_t msg = ctx.r4.u32;
  const bool press = g_native_board.load() && msg && Load32(base, msg) == 0x180 && Load32(base, msg + 4) == 0x5801 && !Ac4KeyboardActive();
  const uint32_t list = press ? Ac4RankingList(base) : 0;
  if (list) {
    const uint32_t row = Load32(base, list + 0x34), count = Load32(base, list + 0x3C), rows = Load32(base, list + 0x1B0);
    const uint32_t from = rows && row < count ? Load32(base, rows) : 0;
    std::string name;
    int rank = 0;
    {
      std::lock_guard<std::mutex> lk(g_native_rows_mutex);
      size_t at = 0;
      while (at < g_native_rows.size() && uint32_t(g_native_rows[at].rank) != from) ++at;
      if (from && at + row < g_native_rows.size()) { name = g_native_rows[at + row].name; rank = g_native_rows[at + row].rank; }
    }
    if (!name.empty()) {
      REXLOG_INFO("[ac4] online: the ranking: row {} chosen, rank {}, {}", row, rank, name);
      ShowPilot(name, -1, rank, g_native_multi.load());
      ctx.r3.u64 = 1;
      return;
    }
    REXLOG_WARN("[ac4] online: the ranking: row {} of {} has no pilot (the page starts at rank {})", row, count, from);
  }
  __imp__sub_82386490(ctx, base);
}

REX_HOOK_RAW(sub_824C8910) {
  if (g_native_board.load()) REXLOG_INFO("[ac4] board: reader fetch page (reader {:08X}, page {}, kind {})", ctx.r3.u32, int(ctx.r4.u32), ctx.r5.u32);
  __imp__sub_824C8910(ctx, base);
}
REX_HOOK_RAW(sub_824C8670) {
  if (g_native_board.load()) {
    g_native_reader = ctx.r3.u32;
    PPCContext c = ctx;
    sub_821AC470(c, base);
    const uint32_t m = c.r3.u32, vt = m ? Load32(base, m) : 0;
    REXLOG_INFO("[ac4] board: reader request (reader {:08X}, kind {}); manager {:08X} vtable {:08X}: +8 {:08X} +C {:08X} +10 {:08X} +14 {:08X}", ctx.r3.u32, ctx.r4.u32, m, vt,
                vt ? Load32(base, vt + 8) : 0, vt ? Load32(base, vt + 0xC) : 0, vt ? Load32(base, vt + 0x10) : 0, vt ? Load32(base, vt + 0x14) : 0);
  }
  __imp__sub_824C8670(ctx, base);
}
REX_HOOK_RAW(sub_821C36B0) {
  if (g_native_board.load()) {
    if (!Load32(base, 0x87E77AEC)) {
      PPCContext c = ctx;
      sub_821B88E0(c, base);
    }
    const uint32_t service = Load32(base, 0x87E77AEC);
    if (service) base[service + 0x121] = 1;  // ('the LAN cable is not connected' otherwise)
    REXLOG_INFO("[ac4] board: stats submit (request {:08X}), service {:08X}", ctx.r3.u32, service);
  }
  __imp__sub_821C36B0(ctx, base);
  if (g_native_board.load()) REXLOG_INFO("[ac4] board: stats submit returned {}", ctx.r3.u32);
}

// The pause after each statistics call (the time the call began, in f1; it returns the time now): it sleeps until a second has passed since
// then, so that Xbox Live is not asked more often. The game's network worker slept there; here Ac4OnlineTick runs the requests on the game
// thread, and the game stood still for a second for each of them. Our server's rows are there already, so nothing is waited for: with a
// beginning long ago the game's own function finds the second over and returns the time.
REX_HOOK_RAW(sub_821C5240) {
  if (g_native_board.load()) ctx.f1.f64 = -1000.0;
  __imp__sub_821C5240(ctx, base);
}

REX_HOOK_RAW(sub_821AD3B8) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AD3B8 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AD3B8(ctx, base);
}
REX_HOOK_RAW(sub_821AD458) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AD458 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AD458(ctx, base);
}
REX_HOOK_RAW(sub_821AD660) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AD660 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AD660(ctx, base);
}
REX_HOOK_RAW(sub_821AD6E0) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AD6E0 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AD6E0(ctx, base);
}
REX_HOOK_RAW(sub_821ADA10) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821ADA10 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821ADA10(ctx, base);
}
REX_HOOK_RAW(sub_821ACE88) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821ACE88 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821ACE88(ctx, base);
}
REX_HOOK_RAW(sub_821C34A0) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821C34A0 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821C34A0(ctx, base);
}
REX_HOOK_RAW(sub_821AC640) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AC640 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AC640(ctx, base);
}
REX_HOOK_RAW(sub_821AD8C0) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AD8C0 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AD8C0(ctx, base);
}
REX_HOOK_RAW(sub_821AC7D8) {
  static int n = 0;
  if (g_native_board.load() && n < 4) { ++n; REXLOG_INFO("[ac4] board: sub_821AC7D8 ({:08X}, {:08X})", ctx.r3.u32, ctx.r4.u32); }
  __imp__sub_821AC7D8(ctx, base);
}
REX_HOOK_RAW(sub_821ADC48) {
  // The network manager's queue takes a request (node at *r4, the request at node + 4). Its worker never runs here, so the request
  // is kept for Ac4OnlineTick, which runs its update (sub_821C34A0) until it has gone out.
  if (g_native_board.load()) {
    const uint32_t node = Load32(base, ctx.r4.u32), request = node ? Load32(base, node + 4) : 0;
    REXLOG_INFO("[ac4] board: request queued: node {:08X} request {:08X}", node, request);
    g_native_requests.push_back(node);  // (the node: its update, sub_821C36A8 -> sub_821C34A0, takes the node)
  }
  __imp__sub_821ADC48(ctx, base);
}

std::string GuestUtf16(const uint8_t* base, uint32_t a) {
  std::string out;
  for (int i = 0; a && i < 120; ++i, a += 2) {
    const uint32_t c = (uint32_t(base[a]) << 8) | base[a + 1];
    if (!c) break;
    out += c < 0x80 ? char(c) : '?';
  }
  return out;
}
REX_HOOK_RAW(sub_8219ED88) {
  if (g_native_board.load()) REXLOG_INFO("[ac4] board: game says: {}", GuestUtf16(base, ctx.r4.u32));
  __imp__sub_8219ED88(ctx, base);
}
REX_HOOK_RAW(sub_8219D080) {
  if (g_native_board.load()) REXLOG_INFO("[ac4] board: game says: {} ({:X})", GuestUtf16(base, ctx.r4.u32), ctx.r5.u32);
  __imp__sub_8219D080(ctx, base);
}

// The pilot's name, from the player's data of the match-select scene: a SYSTEM LINK lobby lists its pilots by it already, but the trade
// screen, its questions and the messages about players who come and go use the gamertag, and there is no Xbox Live profile to have one.
// (Ac4PilotName: at most 15 letters, as a gamertag; letters past 126 as '?'.)
static std::mutex g_pilot_mutex;
static std::string g_pilot;
std::string Ac4PilotName() {
  std::lock_guard<std::mutex> lock(g_pilot_mutex);
  return g_pilot;
}
static void TakePilotName(const uint8_t* base, uint32_t scene) {
  constexpr uint32_t kPlayerData = 0x21694, kPilotName = 0x2E4C, kGamertagLetters = 15;
  const uint32_t player = Load32(base, scene + kPlayerData);
  if (!player) return;
  std::string name;
  for (uint32_t i = 0; i < kGamertagLetters; ++i) {
    const uint32_t c = (uint32_t(base[player + kPilotName + i * 2]) << 8) | base[player + kPilotName + i * 2 + 1];
    if (!c) break;
    name += c >= 32 && c < 127 ? char(c) : '?';
  }
  std::lock_guard<std::mutex> lock(g_pilot_mutex);
  if (name != g_pilot) REXLOG_INFO("[ac4] pilot: {}", name.empty() ? "without a name" : "'" + name + "'");
  g_pilot = name;
}

// The title of the two SYSTEM LINK screens (pages 3 and 6), which ONLINE's searches and rooms go through: SYSTEM LINK, or with ONLINE the
// title of the menu the player came from. The titles are on both screens (ac4_menu_patch.cpp, AddOnlineTitles) and one is shown.
constexpr uint32_t kPageUi = 0x20;  // (the page UI is a part of the match-select scene)
static void ShowMatchTitle(PPCContext& ctx, uint8_t* base, uint32_t ui, uint32_t coming_up) {  // (coming_up: the page that is about to)
  struct Title { uint32_t name; const char* says; };  // (the names as the game's own code has them; "piece%d" takes a number)
  constexpr Title kTitles[] = {{0x8202B898, "SYSTEM LINK"}, {0x8202B7C0, "PLAYER MATCH"}, {0x8202B7CC, "RANKED MATCH"}, {0x8202B708, "TRADE"}};
  constexpr struct { uint32_t page, at; } kScreens[] = {{3, 0x434}, {6, 0x440}};
  constexpr uint32_t kStrip = 8, kFlags = 0x14, kDrawn = 0x40;
  const size_t want = !g_active.load() ? 0 : g_trade.load() ? 3 : g_ranked.load() ? 2 : 1;
  const Ac4KeepRegisters keep(ctx);
  for (const auto& screen : kScreens) {
    const uint32_t dialog = Load32(base, ui + screen.at);
    if (!dialog) continue;
    uint32_t objects[std::size(kTitles)] = {};
    for (size_t i = 0; i < std::size(kTitles); ++i) {
      ctx.r3.u64 = dialog; ctx.r4.u64 = kTitles[i].name; ctx.r5.u64 = kStrip;
      sub_824A6FE0(ctx, base);
      objects[i] = ctx.r3.u32;
    }
    if (!objects[want]) continue;  // (the game's own layout: it has the one title)
    bool changed = false;
    for (size_t i = 0; i < std::size(kTitles); ++i) {
      if (!objects[i] || ((base[objects[i] + kFlags] & kDrawn) != 0) == (i == want)) continue;
      ctx.r3.u64 = objects[i]; ctx.r4.u64 = i == want;
      sub_824A7B60(ctx, base);
      changed = true;
    }
    if ((!changed && screen.page != coming_up) || !REXCVAR_GET(ac4_log_state)) continue;
    std::string says;  // (for the tests: what is drawn, read back)
    for (size_t i = 0; i < std::size(kTitles); ++i)
      if (objects[i] && (base[objects[i] + kFlags] & kDrawn)) says += (says.empty() ? "" : " + ") + std::string(kTitles[i].says);
    REXLOG_INFO("[ac4] state: title of page {} '{}'", screen.page, says);
  }
}

// (before a page comes up, so that no other title is seen first)
REX_HOOK_RAW(sub_82325710) {
  ShowMatchTitle(ctx, base, ctx.r3.u32, ctx.r4.u32);
  __imp__sub_82325710(ctx, base);
}

REX_HOOK_RAW(sub_82329D48) {
  g_native_board = false;
  g_scene = ctx.r3.u32;
  TakePilotName(base, ctx.r3.u32);
  __imp__sub_82329D48(ctx, base);
}

static uint32_t TradeScreen(const uint8_t* base);

// Who is in the lobby, by the game's own member list (eight places, a pilot's name at +0xC), which its MEMBER list shows. Said in the log when it
// changes, for the tests.
REX_EXTERN(sub_824C5200);  // a member list's place: is it empty (place)
static void SayTheMembers(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  constexpr uint32_t kPlaces = 8, kPlaceSize = 0x1ECC, kName = 0xC, kNameLetters = 0x18;
  static std::string said;
  const uint32_t page = Load32(base, scene + kPageWord);
  if (Ac4InGameplay() || (page != kLobbyPage && page != kReadyPage)) return;
  std::string names;
  const Ac4KeepRegisters keep(ctx);
  for (uint32_t k = 0; k < kPlaces; ++k) {
    const uint32_t place = scene + kMembers + k * kPlaceSize;
    ctx.r3.u64 = place;
    ctx.lr = 0;
    sub_824C5200(ctx, base);
    if (ctx.r3.u32 & 0xFF) continue;
    std::string name;
    for (uint32_t i = 0; i < kNameLetters; ++i) {
      const uint32_t c = (uint32_t(base[place + kName + i * 2]) << 8) | base[place + kName + i * 2 + 1];
      if (!c) break;
      name += c >= 32 && c < 127 ? char(c) : '?';
    }
    names += (names.empty() ? "'" : ", '") + name + "'";
  }
  if (names == said) return;
  said = names;
  REXLOG_INFO("[ac4] lobby: members {}", names.empty() ? "none" : names);
}

// The hosted match's lobby is there: it goes on the server's list, for the players its RULES are for. Then whether others may still join.
static void ListTheRoom(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  if (!g_active.load() || !g_hosting.load() || g_trade.load()) return;
  if (Ac4InGameplay()) {  // (the menu's scene need not be there during a match)
    g_room_open = false;
    return;
  }
  const uint32_t page = Load32(base, scene + kPageWord);
  g_room_open = page == kLobbyPage || (page == kReadyPage && Load32(base, scene + kSystemLinkFlag) == 0);
  if (TradeScreen(base)) g_room_open = false;  // (its host is trading with a pilot of the room: nobody would answer who joins)
  if (page != kLobbyPage && page != kReadyPage) return;
  {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = scene + kMembers;
    ctx.lr = 0;
    sub_824C5268(ctx, base);
    g_room_pilots = std::clamp(int(ctx.r3.s32), 1, 8);
  }
  if (page != kLobbyPage) return;
  std::optional<Ac4ConnectResult> r;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    r.swap(g_to_list);
  }
  if (!r) return;
  const uint32_t rules = Load32(base, scene + kRulesWord);
  std::string ticket;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    ticket.swap(g_ticket);
  }
  ListOnServer(*r, rules == 1 ? 4 : rules == 2 ? 8 : 2, false, ticket);
}

// What a ranked match has to say to its player, once they are in the lobby.
static void SayNotice(uint8_t* base, uint32_t scene) {
  if (!g_notice.load() || Ac4InGameplay() || Ac4KeyboardActive()) return;
  if (!g_active.load()) {  // (they have left)
    g_notice = 0;
    return;
  }
  if (Load32(base, scene + kPageWord) != kLobbyPage || Load32(base, scene + kSystemLinkFlag) != 0) return;
  const int what = g_notice.exchange(0);
  std::string not_counted;
  {
    std::lock_guard<std::mutex> lock(g_not_counted_mutex);
    not_counted.swap(g_not_counted);
  }
  Ac4ListScreen screen;
  screen.title = g_ranked.load() ? "RANKED MATCH" : "MATCH NOT COUNTED";
  screen.refresh = false;
  screen.nothing = what == 1   ? "This match is over. For the next one, leave the lobby and choose RANKED MATCH again."
                   : what == 2 ? "Your opponents are gone. Leave the lobby and choose RANKED MATCH again."
                               : "";
  if (!not_counted.empty()) screen.nothing = not_counted + (screen.nothing.empty() ? "" : "\n" + screen.nothing);
  if (screen.nothing.empty()) return;
  REXLOG_INFO("[ac4] online: told the player: {}", screen.nothing);
  if (Ac4ListRequest(std::move(screen), [](int) {})) return;
  std::lock_guard<std::mutex> lock(g_not_counted_mutex);
  g_not_counted = not_counted;
  g_notice = what;
}

// ---- TRADE ----
// The trade screen (a child of the match-select container, +0x60). +0x24C: its connection, with the session in the second word; +0x270: 1 when
// it opened its own room; +0x280: the schematics' store; +0x420: 1 while the screen is there; +0x424 and +0x7EF4: four slots each, the
// partner's and the player's own (kind first: 0 schematic, 1 image, 2 empty); +0xFAD0: how it ended (2: traded, 0: still going).
constexpr uint32_t kTradeChild = 0x60, kTradeLink = 0x24C, kTradeStore = 0x280, kTradeThere = 0x420, kTradeEnd = 0xFAD0, kTradeImages = 0x240;
constexpr uint32_t kSlotSize = 0x1EB4, kTheirSlots = 0x424, kSlotName = 4;
constexpr uint32_t kSessionPlayer = 0x68;  // of a session: this copy's place in it, once the session is up

static uint32_t TradeScreen(const uint8_t* base) {
  const uint32_t c = g_container.load(), t = c ? Load32(base, c + kTradeChild) : 0;
  return t && Load32(base, t + kTradeThere) == 1 ? t : 0;
}

// The opened trade has its room: it goes on the server's list. Nobody else may join once a partner is there, or when the screen is closed.
static void ListTheTrade(PPCContext& ctx, uint8_t* base) {
  if (!g_active.load() || !g_hosting.load() || !g_trade.load()) return;
  const uint32_t t = Ac4InGameplay() ? 0 : TradeScreen(base);
  const uint32_t session = t ? Load32(base, t + kTradeLink + 4) : 0;
  if (!session || !Load32(base, session + kSessionPlayer)) {
    g_room_open = false;
    return;
  }
  bool alone;
  {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = t + kTradeLink;
    ctx.lr = 0;
    sub_824CB138(ctx, base);
    alone = ctx.r3.u32 != 0;
  }
  g_room_open = alone;
  g_room_pilots = alone ? 1 : 2;
  std::optional<Ac4ConnectResult> r;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    r.swap(g_to_list);
  }
  if (r) ListOnServer(*r, 2, true, "");
}

// How many schematics and images this pilot has, for the log (the tests see by it that a trade was saved).
static std::string Possessions(PPCContext& ctx, uint8_t* base, uint32_t t) {
  const uint32_t store = Load32(base, t + kTradeStore), images = Load32(base, t + kTradeImages);
  const Ac4KeepRegisters keep(ctx);
  int schematics = -1, pictures = -1;
  if (store) {
    ctx.r3.u64 = store;
    sub_823DC118(ctx, base);
    schematics = ctx.r3.s32;
  }
  if (images) {
    ctx.r3.u64 = Load32(base, images + 0x138);
    sub_82388C50(ctx, base);
    pictures = ctx.r3.s32;
  }
  return fmt::format("{} schematics, {} images", schematics, pictures);
}
static std::string GuestName(const uint8_t* base, uint32_t a) {
  std::string out;
  for (int i = 0; a && i < 48; ++i, a += 2) {
    const uint32_t c = (uint32_t(base[a]) << 8) | base[a + 1];
    if (!c) break;
    out += c >= 32 && c < 127 ? char(c) : '?';
  }
  return out;
}

// Xbox Live's content sharing setting of the profile decides whether a player may trade ("Cannot trade due to content sharing privilege
// settings."). No profile here has one, so over ONLINE the answer is yes, but for the game's own other reasons to say no.
static bool Asked(PPCContext& ctx, uint8_t* base, void (*question)(PPCContext&, uint8_t*), uint64_t a, uint64_t b) {
  const Ac4KeepRegisters keep(ctx);
  ctx.r3.u64 = a;
  ctx.r4.u64 = b;
  question(ctx, base);
  return ctx.r3.u32 != 0;
}
REX_HOOK_RAW(sub_824CB140) {
  const uint64_t link = ctx.r3.u64;
  __imp__sub_824CB140(ctx, base);
  if (!ctx.r3.u32 && g_active.load() && !Asked(ctx, base, sub_824CB128, link, 0)) ctx.r3.u64 = 1;
}
REX_HOOK_RAW(sub_824CB1C8) {
  const uint64_t link = ctx.r3.u64;
  __imp__sub_824CB1C8(ctx, base);
  if (!ctx.r3.u32 && g_active.load() && !Asked(ctx, base, sub_824CB128, link, 0)) ctx.r3.u64 = 1;
}
REX_HOOK_RAW(sub_824C3588) {
  const uint64_t sessions = ctx.r3.u64, player = ctx.r4.u64;
  __imp__sub_824C3588(ctx, base);
  if (!ctx.r3.u32 && g_active.load() && !Asked(ctx, base, sub_824C18A0, sessions, player)) ctx.r3.u64 = 1;
}

// OK on "Select a player to trade with." opens the Xbox's friends list (sub_824CB288: XamShowFriendsUI) and then the trade screen itself, which
// loads the player's schematics and images and takes the pad from then on. There is no friends list here: the partner comes from the
// server's list. So OK only opens the screen, and a partner who comes before OK is pressed opens it too.
REX_EXTERN(sub_8234F600);
static void OpenTradeScreen(PPCContext& ctx, uint8_t* base, uint32_t t) {
  constexpr uint32_t kLink = 0x24C, kOpening = 0x28, kStarted = 0x24, kListener = 20;
  if (!Load32(base, t + kLink + kOpening)) return;
  const Ac4KeepRegisters keep(ctx);
  ctx.r3.u64 = t + kListener;
  sub_8234F600(ctx, base);
  Store32(base, t + kLink + kOpening, 0);
  Store32(base, t + kLink + kStarted, 0);
}
REX_HOOK_RAW(sub_8234DF38) {
  if (!g_active.load()) {
    __imp__sub_8234DF38(ctx, base);
    return;
  }
  REXLOG_INFO("[ac4] trade: waiting for a partner from the server's list");
  OpenTradeScreen(ctx, base, ctx.r3.u32);
}
// (the trade's own session events, for the log)
REX_EXTERN(__imp__sub_824CC2A0);
REX_HOOK_RAW(sub_824CC2A0) {
  const uint32_t link = ctx.r3.u32;
  const uint64_t event = ctx.r4.u64;
  uint32_t kind;
  {
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = event;
    sub_82190138(ctx, base);
    kind = ctx.r3.u32;
  }
  REXLOG_INFO("[ac4] trade: session event {} (own session {}, opening {})", kind, Load32(base, link + 0x20), Load32(base, link + 0x28));
  __imp__sub_824CC2A0(ctx, base);
}
REX_EXTERN(__imp__sub_8234F600);
REX_HOOK_RAW(sub_8234F600) {
  REXLOG_INFO("[ac4] trade: connected");
  __imp__sub_8234F600(ctx, base);
}
REX_HOOK_RAW(sub_8234F6A0) {
  constexpr uint32_t kWaitingMessage = 0x6A4;
  const uint32_t t = ctx.r3.u32 - 20;
  if (g_active.load()) OpenTradeScreen(ctx, base, t);
  __imp__sub_8234F6A0(ctx, base);
  if (g_active.load()) {  // (nobody has to press OK on "waiting" any more)
    const Ac4KeepRegisters keep(ctx);
    ctx.r3.u64 = kWaitingMessage;
    sub_8235E5F8(ctx, base);
  }
  REXLOG_INFO("[ac4] trade: a partner came ({})", Possessions(ctx, base, t));
}
REX_HOOK_RAW(sub_8234FA20) {
  const uint32_t design = ctx.r4.u32, slot = ctx.r5.u32;
  __imp__sub_8234FA20(ctx, base);
  REXLOG_INFO("[ac4] trade: the partner offers a schematic in slot {}: {}", slot, GuestName(base, design));
}
REX_HOOK_RAW(sub_8234FA70) {
  const uint32_t slot = ctx.r5.u32;
  __imp__sub_8234FA70(ctx, base);
  REXLOG_INFO("[ac4] trade: the partner offers an image in slot {}", slot);
}
REX_HOOK_RAW(sub_8234FAE8) {
  const uint32_t slot = ctx.r4.u32;
  __imp__sub_8234FAE8(ctx, base);
  REXLOG_INFO("[ac4] trade: the partner cleared slot {}", slot);
}
REX_HOOK_RAW(sub_8234EEA0) {
  REXLOG_INFO("[ac4] trade: the partner pressed OK");
  __imp__sub_8234EEA0(ctx, base);
}
REX_HOOK_RAW(sub_8234E7C0) {
  const uint32_t t = ctx.r3.u32;
  const std::string before = Possessions(ctx, base, t);
  __imp__sub_8234E7C0(ctx, base);
  for (uint32_t i = 0; i < 4; ++i) {
    const uint32_t slot = t + kTheirSlots + i * kSlotSize, kind = Load32(base, slot);
    if (kind < 2) REXLOG_INFO("[ac4] trade: received {}{}", kind == 0 ? "the schematic " : "an image", kind == 0 ? GuestName(base, slot + kSlotName) : "");
  }
  REXLOG_INFO("[ac4] trade: saved: had {}, now {}", before, Possessions(ctx, base, t));
}
REX_HOOK_RAW(sub_8234F0C0) {
  const uint32_t t = ctx.r3.u32;
  REXLOG_INFO("[ac4] trade: the trade screen closes (how it ended: {})", Load32(base, t + kTradeEnd));
  __imp__sub_8234F0C0(ctx, base);
  if (g_trade.load()) g_hosting = false;  // (its listing goes; a trade from a match's lobby leaves the match's)
}

// The lobby's buttons: the game lights TRADE with Xbox Live only (r4), so in an ONLINE lobby it is lit here. Client's and host's dialogs.
REX_HOOK_RAW(sub_82325128) {
  const uint32_t ui = ctx.r3.u32, settings = ctx.r5.u32;
  __imp__sub_82325128(ctx, base);
  if (!REXCVAR_GET(ac4_online) || !g_active.load() || !Load32(base, settings)) return;
  constexpr uint32_t kLobbyDialogs[] = {0x450, 0x454}, kTrade = 0x8202B708, kTradeDark = 0x8202B710;
  const Ac4KeepRegisters keep(ctx);
  for (const uint32_t at : kLobbyDialogs) {
    const uint32_t dialog = Load32(base, ui + at);
    if (!dialog) continue;
    ctx.r3.u64 = dialog; ctx.r4.u64 = kTrade;
    sub_824A6FE0(ctx, base);
    if (const uint32_t button = ctx.r3.u32) base[button + 0x14] |= 0x20;  // (can be chosen)
    ctx.r3.u64 = dialog; ctx.r4.u64 = kTradeDark;
    sub_824A6FE0(ctx, base);
    if (!ctx.r3.u32) continue;
    ctx.r4.u64 = 0;
    sub_824A7B60(ctx, base);
  }
}

// A match is played on the regulation its host sets, which the lobby tells by its place in the file. Who does not have it kept their own, and fought
// with other part stats than the rest: they leave the lobby instead, the game's own way (as B and YES), and are told why. Every way into a match
// comes through this lobby (ONLINE's list, QUICK MATCH, RANKED MATCH and SYSTEM LINK), and a host who changes the regulation there is seen too.
int32_t Ac4RegulationMissing();  // (ac4_hooks.cpp)
REX_EXTERN(sub_82327F48);        // the match-select scene: leave the match (scene)
static void KeepToTheRegulation(PPCContext& ctx, uint8_t* base, uint32_t scene) {
  static int64_t since = 0, left_at = 0;
  static bool left = false, tell = false;
  const uint32_t page = Load32(base, scene + kPageWord);
  if (Ac4InGameplay()) return;
  if (page != kLobbyPage && page != kReadyPage) {
    since = 0;
    left = false;
    if (!tell || Ac4KeyboardActive() || Ac4MouseMenuPromptUp(base)) return;
    // (once the menu they are back on is up: the page is there before its buttons)
    const uint32_t top = Ac4TopDialog(base);
    bool menu = false;
    for (const uint32_t id : {0x1B78u, kSystemLinkButtonId, 0x1B6Cu, 0x1B76u}) menu = menu || (top && FindButton(base, top, id));
    if (!menu && Milliseconds() - left_at < 15000) return;
    Ac4ListScreen screen;
    screen.title = "REGULATION NEEDED";
    screen.refresh = false;
    screen.nothing = "This match uses a regulation your game does not have, so you did not join.\nThe game downloads the regulations when it starts: start it again while connected to the internet.";
    const std::string said = screen.nothing;
    if (!Ac4ListRequest(std::move(screen), [](int) {})) return;
    tell = false;
    REXLOG_INFO("[ac4] regulations: told the player: {}", said);
    return;
  }
  if (left) return;
  const int32_t missing = Ac4RegulationMissing();
  if (missing < 0) {
    since = 0;
    return;
  }
  const int64_t now = Milliseconds();
  if (!since) since = now;
  if (now - since < 500) return;  // (the number may be the last lobby's until this one has told its own)
  left = tell = true;
  left_at = now;
  REXLOG_INFO("[ac4] regulations: the host's regulation (number {}) is not in this game's file: leaving the lobby", missing);
  const Ac4KeepRegisters keep(ctx);
  ctx.r3.u64 = scene;
  ctx.lr = 0;
  sub_82327F48(ctx, base);
}

REX_EXTERN(sub_82327EC8);  // the match-select scene: end the network (scene)
// Called from the pad read on the game thread: carries out what a press asked for once the screen is ready.
void Ac4OnlineTick(PPCContext& ctx, uint8_t* base) {
  if (!Ac4InGameplay()) g_shots.playing = false;
  const uint32_t scene = g_scene.load();
  if (!scene) return;
  ListTheRoom(ctx, base, scene);
  KeepToTheRegulation(ctx, base, scene);
  SayNotice(base, scene);
  SayTheMembers(ctx, base, scene);
  ListTheTrade(ctx, base);
  static uint32_t last_page = 0xFFFFFFFF, last_flag = 0xFFFFFFFF;
  const uint32_t page = Load32(base, scene + kPageWord), flag = Load32(base, scene + kSystemLinkFlag);
  if (page != last_page || flag != last_flag) {
    last_page = page; last_flag = flag;
    REXLOG_INFO("[ac4] online: scene {:08X} state: page {} system-link flag {}", scene, page, flag);
  }
  static bool debug_done = false;
  const uint32_t top = Ac4TopDialog(base);
  // ONLINE can end while its screen is up, when a search finds nothing: what the screen does next is SYSTEM LINK, and its title says so.
  static bool titled = false;
  if (const bool active = g_active.load(); active != titled && (page == 3 || page == 6) && top && (FindButton(base, top, kEnterMatchId) || FindButton(base, top, kRulesId))) {
    titled = active;
    ShowMatchTitle(ctx, base, scene + kPageUi, page);
  }
  if (!debug_done && REXCVAR_GET(ac4_debug_page) >= 0 && top && FindButton(base, top, kSystemLinkButtonId)) {
    debug_done = true;
    REXLOG_INFO("[ac4] online: asking the scene {:08X} for page {}", scene, REXCVAR_GET(ac4_debug_page));
    ctx.r3.u64 = scene;
    ctx.r4.u64 = uint32_t(REXCVAR_GET(ac4_debug_page));
    ctx.lr = 0;
    __imp__sub_82329D48(ctx, base);
  }
  const int pending = g_pending.load();
  if (g_native_board.load() && !g_native_requests.empty()) {
    for (size_t i = 0; i < g_native_requests.size();) {
      // The request's data (request + 4): first rank (64-bit at +0x30) and row count (+0x38). The game's own flow sets them with a second
      // request; here the first is the one that goes out, so it asks for the top 50.
      const uint32_t data = Load32(base, g_native_requests[i] + 4);  // (node + 4: the request)
      if (data) {
        if (Load32(base, data + 0x30) == 0 && Load32(base, data + 0x34) == 0) Store64(base, data + 0x30, 1);
        if (Load32(base, data + 0x38) == 0) Store32(base, data + 0x38, 50);
      }
      if (data) {
        std::string w;
        for (uint32_t o = 0; o < 0x48; o += 4) w += fmt::format(" {:02X}:{:08X}", o, Load32(base, data + o));
        REXLOG_INFO("[ac4] board: request data {:08X}:{}", data, w);
      }
      ctx.r3.u64 = g_native_requests[i];
      ctx.lr = 0;
      sub_821C34A0(ctx, base);
      const uint32_t state = Load32(base, g_native_requests[i] + 0x18);
      REXLOG_INFO("[ac4] board: request {:08X} updated: state {}", g_native_requests[i], state);
      if (state >= 2) {
        g_native_requests.erase(g_native_requests.begin() + i);
        // What the manager's worker would do: tell the reader the request finished (message code 0x20).
        static uint32_t message = 0;
        if (!message) {
          ctx.r3.u64 = 16; ctx.r4.u64 = 0x8202B854; ctx.r5.u64 = 1; ctx.lr = 0;
          sub_821F6198(ctx, base);
          message = ctx.r3.u32;
        }
        if (message && g_native_reader) {
          std::memset(base + message, 0, 16);
          Store32(base, message, 0x20);
          ctx.r3.u64 = g_native_reader; ctx.r4.u64 = message; ctx.lr = 0;
          sub_824CAFB8(ctx, base);
          REXLOG_INFO("[ac4] board: the reader was told the request finished");
        }
      } else ++i;
    }
    if (g_native_requests.empty() && !g_native_fetched && g_native_reader) {  // the first request is done: ask for the first page of rows
      g_native_fetched = true;
      ctx.r3.u64 = g_native_reader;
      ctx.r4.u64 = 1;
      ctx.r5.u64 = 0;
      ctx.lr = 0;
      REXLOG_INFO("[ac4] board: asking the reader for the first page (reader {:08X})", g_native_reader);
      sub_824C8910(ctx, base);
      REXLOG_INFO("[ac4] board: page asked for");
    }
  }
  // Back on the ONLINE menu after a trade, the game still has the trade's network running (Xbox Live's would stay on there), and SYSTEM LINK would not
  // start it again for the next match or trade: it is ended the game's own way, which leads to the MULTIPLAYER menu, and the player put back here.
  constexpr uint32_t kNetwork = 0xFD48;  // the scene's network: its first word is 0 while it does not run
  static bool ending_network = false;
  if (!top) return;
  if (ending_network) {
    if (Load32(base, scene + kNetwork) || !FindButton(base, top, kLiveButtonId) || Ac4MouseMenuPromptUp(base)) return;
    ending_network = false;
    REXLOG_INFO("[ac4] online: the trade's network has ended");
    g_pending = 2;
    return;
  }
  if (pending == 0 && page == 1 && g_active.load() && Load32(base, scene + kNetwork) && FindButton(base, top, kTradeId) && !Ac4MouseMenuPromptUp(base)) {
    ending_network = true;
    REXLOG_INFO("[ac4] online: ending the trade's network");
    ctx.r3.u64 = scene;
    ctx.lr = 0;
    sub_82327EC8(ctx, base);
    return;
  }
  if (pending == 0 || Ac4KeyboardActive()) return;
  static int step = 0, wait = 0;
  static uint32_t root = 0;
  if (pending == 5) {  // the game's own ranking scene: the container makes its ranking child the active scene
    g_pending = 0;
    g_native_fetched = false;
    g_native_requests.clear();
    const uint32_t c = g_container.load(), child = Load32(base, c + 0x64);
    REXLOG_INFO("[ac4] online: container {:08X} asked to show its child {:08X}", c, child);
    if (c && child) {
      ctx.r3.u64 = c;
      ctx.r4.u64 = child;
      ctx.lr = 0;
      g_native_board = true;
      sub_822F3748(ctx, base);
      REXLOG_INFO("[ac4] online: ranking scene asked for");
    }
    return;
  }
  if (pending == 2) {  // ONLINE: the Xbox Live menu (from the MULTIPLAYER menu)
    if (!FindButton(base, top, kLiveButtonId)) return;
    g_pending = 0;
    Store32(base, scene + kSystemLinkFlag, 0);
    ctx.r3.u64 = scene;
    ctx.r4.u64 = 1;
    ctx.lr = 0;
    g_in_live = true;
    __imp__sub_82329D48(ctx, base);
    REXLOG_INFO("[ac4] online: went to the Xbox Live menu");
    return;
  }
  if (pending == 7) {  // hosting a ranked match: CREATE MATCH's page is up, gets the RULES for its pilots, and OK
    if (page != kCreatePage || flag != 0) {
      constexpr int kPatience = 1800;  // (about half a minute)
      if (++wait < kPatience) return;
      REXLOG_WARN("[ac4] online: ranked: CREATE MATCH's page did not come up (page {}, flag {})", page, flag);
      g_pending = 0;
      return;
    }
    g_pending = 0;
    const int pilots = g_ranked_pilots.load();
    Store32(base, scene + kPageRules, pilots == 8 ? 2 : pilots == 4 ? 1 : 0);
    ctx.r3.u64 = scene;
    ctx.lr = 0;
    sub_82327AB8(ctx, base);
    REXLOG_INFO("[ac4] online: ranked: the room for {} is being made", pilots);
    return;
  }
  // 3 = search, 4 = host: the game's own Xbox Live buttons would start Xbox Live sessions, so the player's path to the working ones is
  // taken for them: back to the MULTIPLAYER menu (the scene asked for page 0), SYSTEM LINK pressed, and then ENTER MATCH or CREATE MATCH.
  // 6 = open a trade: the same path, and from the SYSTEM LINK menu the scene is asked for the trade screen, which opens its room itself.
  if (pending == 3 || pending == 4 || pending == 6) {
    if (step == 0) {
      Store32(base, scene + kSystemLinkFlag, 0);
      ctx.r3.u64 = scene;
      ctx.r4.u64 = 0;
      ctx.lr = 0;
      __imp__sub_82329D48(ctx, base);
      step = 1;
      wait = 20;
      return;
    }
    if (step == 1) {  // wait for the MULTIPLAYER menu, then press SYSTEM LINK
      if (--wait > 0 || !FindButton(base, top, kLiveButtonId) || !FindButton(base, top, kSystemLinkButtonId)) return;
      root = top;
      g_pressing = true;
      ctx.r3.u64 = top;
      ctx.r4.u64 = kSystemLinkButtonId;
      ctx.lr = 0;
      __imp__sub_824A4D68(ctx, base);
      g_pressing = false;
      g_in_live = false;
      step = 2;
      wait = 30;
      return;
    }
    // step 2: the SYSTEM LINK menu (another dialog than the MULTIPLAYER menu, with ENTER MATCH and CREATE MATCH): press the one asked for
    if (--wait > 0) return;
    uint32_t match_dialog = FindButton(base, top, kEnterMatchId) && top != root ? top : DialogWithButton(base, kEnterMatchId, root);
    static int logged = 0;
    if (logged++ % 60 == 0) REXLOG_INFO("[ac4] online: waiting for the SYSTEM LINK menu (dialog {:08X}, top {:08X}, root {:08X})", match_dialog, top, root);
    if (!match_dialog || !FindButton(base, match_dialog, kCreateMatchId)) return;
    if (pending == 6) {
      constexpr uint32_t kHostingWord = 0x30CF8, kMatchTypeWord = 0x30D0C, kPlayerMatch = 1, kTradeScene = 2;
      step = 0;
      g_pending = 0;
      Store32(base, scene + kHostingWord, 0);
      Store32(base, scene + kMatchTypeWord, kPlayerMatch);  // (what the game goes back to after the trade: this menu)
      ctx.r3.u64 = scene;
      ctx.r4.u64 = kTradeScene;
      ctx.lr = 0;
      sub_82324428(ctx, base);
      REXLOG_INFO("[ac4] online: went to the trade screen");
      return;
    }
    const uint32_t id = pending == 3 ? kEnterMatchId : kCreateMatchId;
    step = 0;
    wait = 0;
    g_pending = pending == 4 && g_ranked.load() ? 7 : 0;
    g_pressing = true;
    ctx.r3.u64 = match_dialog;
    ctx.r4.u64 = id;
    ctx.lr = 0;
    __imp__sub_824A4D68(ctx, base);
    g_pressing = false;
    REXLOG_INFO("[ac4] online: pressed {} for the player", pending == 3 ? "ENTER MATCH" : "CREATE MATCH");
  }
}
