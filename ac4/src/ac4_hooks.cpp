// Armored Core 4 - game-specific hooks.
//
// Movie aspect handling: every movie on the disc is 1280x720, but the game
// stretches it over the whole back buffer, which is wrong on an ultrawide
// guest mode (e.g. 1720x720). While a full-screen movie is playing we tell the
// host presenter that the display is 16:9, so it pillarboxes the (stretched)
// frame back to its real proportions, then restore the configured mode.

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <map>
#include <set>
#include <mutex>
#include <set>
#include <thread>
#include <cstdint>
#include <cstring>
#include <functional>
#include <string>
#include <unordered_map>
#include <utility>

#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>
#include "ac4_keep_registers.h"

#include "ac4_hooks.h"
#include "ac4_keyboard.h"
#include "ac4_control_menu.h"
#include "ac4_controllers.h"
#include "ac4_keys_menu.h"
#include "ac4_mouse_menu.h"
#include "ac4_online.h"
#include "ac4_video_menu.h"

REXCVAR_DECLARE(bool, ac4_log_state);
REXCVAR_DECLARE(int32_t, video_mode_width);
REXCVAR_DECLARE(int32_t, video_mode_height);
REXCVAR_DECLARE(double, video_mode_refresh_rate);

// Developer aid: log the commands the menu system routes (control id and code),
// to find out what a button press sends. Housekeeping notifications are left out.
REXCVAR_DEFINE_BOOL(ac4_log_commands, false, "AC4",
                    "Developer aid: log the menu commands the game receives (id and code)");

namespace {

// --- Picture shape: 16:9 everywhere except gameplay ---
//
// The game draws everything into a 1280x720 picture; the host decides how
// wide to show it from video_mode_width, which it reads every frame. Menus
// and movies were made for 16:9, so they are shown that way with bars at the
// sides, and only gameplay uses the wider shape chosen in VIDEO OPTIONS.
//
// "Gameplay" means the player's HUD exists: PlayerFrontend is set up by
// sub_823C7508 when a mission, arena match or versus round starts and
// released by sub_823C6850 when it ends (pausing keeps it).
std::atomic<bool> g_movie_active{false};
std::atomic<bool> g_in_gameplay{false};
std::atomic<int32_t> g_gameplay_width{0};  // the configured width; 0 = not read yet

// Reads a short printable guest string for logging; empty if it isn't one.
std::string GuestString(uint8_t* base, uint32_t addr) {
  if (addr < 0x40000000u || addr >= 0xC0000000u) {
    return {};
  }
  const char* p = reinterpret_cast<const char*>(base + addr);
  std::string out;
  for (int i = 0; i < 96 && p[i]; ++i) {
    if (p[i] < 0x20 || p[i] > 0x7E) {
      return {};
    }
    out.push_back(p[i]);
  }
  return out.size() >= 3 ? out : std::string{};
}

int32_t SixteenByNine() { return REXCVAR_GET(video_mode_height) * 16 / 9; }

void ApplyPictureShape();

// Other code can put video_mode_width back to its configured value behind our
// back (changing the window's resolution from VIDEO OPTIONS does), which
// would leave a menu stretched across an ultrawide display until the next
// mission. A small background thread keeps the width where it should be.
void StartPictureShapeKeeper() {
  static std::once_flag once;
  std::call_once(once, [] {
    std::thread([] {
      for (;;) {
        std::this_thread::sleep_for(std::chrono::milliseconds(200));
        ApplyPictureShape();
      }
    }).detach();
  });
}

void ApplyPictureShape() {
  if (g_gameplay_width.load() == 0) {
    g_gameplay_width.store(REXCVAR_GET(video_mode_width));
    StartPictureShapeKeeper();
  }
  const int32_t wide = g_gameplay_width.load();
  const int32_t narrow = std::min(wide, SixteenByNine());
  const int32_t target = g_in_gameplay.load() && !g_movie_active.load() ? wide : narrow;
  static std::atomic<int32_t> s_said{0};  // (the first shape is told too, not only a change)
  if (REXCVAR_GET(video_mode_width) != target || s_said.exchange(target) != target) {
    s_said = target;
    REXCVAR_SET(video_mode_width, target);
    REXLOG_INFO("[ac4] picture: shown {}x{} ({})", target, REXCVAR_GET(video_mode_height),
                g_movie_active.load() ? "movie" : g_in_gameplay.load() ? "gameplay" : "menus");
  }
}

void SetMovieMode(bool active) {
  g_movie_active.store(active);
  ApplyPictureShape();
}

void SetGameplay(bool active, const char* why) {
  if (g_in_gameplay.exchange(active) != active) {
    REXLOG_INFO("[ac4] picture: {} ({})", active ? "gameplay, full width" : "menus, 16:9", why);
  }
  ApplyPictureShape();
}

}  // namespace

bool Ac4InGameplay() { return g_in_gameplay.load(); }

// --- Field of view ---
//
// sub_82205200 is the camera's SetPerspective(camera, source, fov, ...): fov
// (radians, vertical; the horizontal view follows from the picture's shape, so
// ultrawide already shows more at the sides) arrives in f1. The game uses
// 60 degrees as its default. FIELD OF VIEW in VIDEO OPTIONS scales it during
// missions only, so the garage and videos are left alone.
REXCVAR_DEFINE_INT32(ac4_fov_percent, 100, "AC4",
                     "Field of view during missions as a percentage of the game's own (80 to 150)");
REX_EXTERN(__imp__sub_82205200);

// The game re-applies a camera's stored field of view whenever its viewport
// changes (sub_82360F40 passes the camera's own value back in), so scaling
// every call would compound. Remember, per camera, the value it was last given
// and what that was scaled from, and recognise our own output coming back.
REX_HOOK_RAW(sub_82205200) {
  static std::mutex mutex;
  struct Applied {
    double original;
    double scaled;
  };
  static std::map<uint32_t, Applied> applied;

  const int percent = std::clamp(REXCVAR_GET(ac4_fov_percent), 80, 150);
  const uint32_t camera = ctx.r3.u32;
  const double fov = ctx.f1.f64;
  {
    std::lock_guard<std::mutex> lock(mutex);
    if (percent != 100 && g_in_gameplay.load() && !g_movie_active.load() && fov > 0.2 && fov < 2.0) {
      auto it = applied.find(camera);
      const double original =
          it != applied.end() && std::abs(fov - it->second.scaled) < 1e-6 ? it->second.original : fov;
      const double scaled = std::min(original * percent / 100.0, 2.4);
      applied[camera] = {original, scaled};
      ctx.f1.f64 = scaled;
    } else {
      applied.erase(camera);
    }
  }
  __imp__sub_82205200(ctx, base);
}

// --- Title screen: skip the Xbox Live regulation check ---
//
// After START is pressed, TitleScene step sub_8235D268 decides whether to look
// for a newer Regulations file on Xbox Live:
//   - regulation manager says no check is needed  -> state 8 (title menu)
//   - not signed in to Xbox Live                   -> YES/NO prompt "If you are
//     not signed into Xbox Live, you cannot download the latest Regulations
//     file. Continue with the default Regulations file?"
//   - signed in                                    -> sub_8235CDE8 starts the
//     download, which can only fail now that the service is gone.
// The complete regulation archive is installed from disk at startup instead
// (see ac4_regulations.cpp), so always take the game's own "no check needed"
// path: advance the scene straight to state 8, as its branch at 0x8235D3B0
// does.
REXCVAR_DECLARE(bool, ac4_online);
REX_EXTERN(sub_8235C930);  // TitleScene::SetState(this, state)

//
// Answering YES to that prompt runs sub_8235CEC0, which sets the regulation
// manager's "use the default (on-disc) Regulations file" flag (+0x120) and
// then moves to state 8. Without the flag the game looks for a downloaded
// Regulations save on the storage device after loading a save and reports
// "No Regulations file found on the storage device you selected", so set it
// here exactly as YES would. The "+0x118" flag (latest file downloaded from
// Xbox Live, which gates the online menus) is deliberately left alone.
REX_HOOK_RAW(sub_8235D268) {
  constexpr uint32_t kRegulationManagerPtr = 0x82B3A928;
  constexpr uint32_t kAcceptedFlagOffset = 0x120;
  const uint8_t* p = base + kRegulationManagerPtr;
  const uint32_t manager = (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) |
                           (uint32_t(p[2]) << 8) | uint32_t(p[3]);
  if (manager != 0) {
    const uint8_t one_be[4] = {0, 0, 0, 1};
    std::memcpy(base + manager + kAcceptedFlagOffset, one_be, sizeof(one_be));
    // ONLINE: the Xbox Live submenu (RANKED / PLAYER MATCH ...) refuses with "The Regulations file has not been fully checked"
    // unless the "latest file downloaded" flag (+0x118) is set. The complete archive is on disk (ac4_regulations.cpp), so the
    // file is as checked as it can be.
    if (REXCVAR_GET(ac4_online)) std::memcpy(base + manager + 0x118, one_be, sizeof(one_be));
  }
  REXLOG_INFO("[ac4] title: skipping the Xbox Live regulation check (manager {:08X})", manager);
  Ac4KeysTitlePassed();
  ctx.r4.u64 = 8;
  sub_8235C930(ctx, base);
}

// --- Title screen: skip the "select a storage device" notice ---
//
// The first time START is pressed no storage device has been chosen, so
// TitleScene step sub_8235D3C8 posts an OK-only notice (message 0x2EF2,
// "Select a storage device to use for gameplay") and, once it is dismissed,
// runs sub_8235CED8, which opens the system device selector. On this port
// there is only ever one device and the selector answers by itself, so the
// notice tells the player nothing. Intercept that one post and go straight to
// the step that follows it.
//
// The post is made through the scene's generic message helper sub_8235E460,
// so match on the call site and message id; r30 still holds the scene pointer
// at that point in sub_8235D3C8.
REX_EXTERN(__imp__sub_8235E460);
REX_EXTERN(sub_8235CED8);  // TitleScene: open the storage device selector

REX_HOOK_RAW(sub_8235E460) {
  constexpr uint32_t kStorageNoticeCaller = 0x8235D4C8;
  constexpr uint32_t kStorageNoticeMessage = 0x2EF2;
  if (static_cast<uint32_t>(ctx.lr) == kStorageNoticeCaller &&
      ctx.r3.u32 == kStorageNoticeMessage) {
    REXLOG_INFO("[ac4] title: skipping the storage device notice");
    ctx.r3.u64 = ctx.r30.u32;
    sub_8235CED8(ctx, base);
    return;
  }
  __imp__sub_8235E460(ctx, base);
}

// --- Regulation loader: log each time the game (re)loads regulation.bin ---
//
// sub_821FB980 is the regulation manager's "load game:/param\regulation.bin"
// routine. It has many callers, so the game reloads the file at several
// points. Logging the caller shows when, which is what decides how late the
// file can be put in place.
REX_EXTERN(__imp__sub_821FB980);

REX_HOOK_RAW(sub_821FB980) {
  const uint32_t lr = static_cast<uint32_t>(ctx.lr);
  __imp__sub_821FB980(ctx, base);
  REXLOG_INFO("[ac4] regulations: game loaded the regulation file (caller {:08X}) -> {}", lr,
              ctx.r3.u32);
}

// The regulation in use, for the tests (ac4_log_state). The manager (its pointer is at 82B3A928) has the number of regulations in the file at
// +0x90 and the name of the one in use, a string object, at +0x94 (its text's address at +4). sub_821FBE18(manager, name, again) puts one in use by
// its name and sub_821FC280(manager, number, again) by its place in the file: a match's host tells that number, and who joins takes it over.
std::string Ac4RegulationInUse(const uint8_t* base) {
  auto word = [&](uint32_t at) { return (uint32_t(base[at]) << 24) | (uint32_t(base[at + 1]) << 16) | (uint32_t(base[at + 2]) << 8) | base[at + 3]; };
  const uint32_t manager = word(0x82B3A928u);
  if (manager < 0x40000000u) return "none";
  const uint32_t text = word(manager + 0x98);
  std::string name;
  if (text >= 0x40000000u)
    for (uint32_t i = 0; i < 32 && base[text + i] >= 0x20 && base[text + i] < 0x7F; ++i) name += char(base[text + i]);
  return name.empty() ? "none" : name + " of " + std::to_string(word(manager + 0x90));
}
REX_EXTERN(__imp__sub_821FBE18);
REX_HOOK_RAW(sub_821FBE18) {
  __imp__sub_821FBE18(ctx, base);
  if (!REXCVAR_GET(ac4_log_state)) return;
  static std::string s_last;
  const std::string now = Ac4RegulationInUse(base);
  if (now != s_last) REXLOG_INFO("[ac4] state: regulation in use: {}", now);
  s_last = now;
}
// The number last asked for that is not in this copy's file, or -1 (ac4_online.cpp: the lobby is left then).
static std::atomic<int32_t> g_regulation_missing{-1};
int32_t Ac4RegulationMissing() { return g_regulation_missing.load(); }
REX_EXTERN(__imp__sub_821FC280);
REX_HOOK_RAW(sub_821FC280) {
  const uint32_t manager = ctx.r3.u32;
  const int32_t number = ctx.r4.s32;
  __imp__sub_821FC280(ctx, base);
  const int32_t there = (int32_t(base[manager + 0x90]) << 24) | (int32_t(base[manager + 0x91]) << 16) | (int32_t(base[manager + 0x92]) << 8) | base[manager + 0x93];
  g_regulation_missing = !ctx.r3.u32 && number >= there ? number : -1;
  if (REXCVAR_GET(ac4_log_state)) REXLOG_INFO("[ac4] state: regulation number {} asked for: {}, in use {}", number, ctx.r3.u32 ? "taken" : "refused", Ac4RegulationInUse(base));
}

// --- Storage device hint ---
//
// The save/load screens list a "CHANGE STORAGE" key hint. A PC has one
// device, so the hint is hidden. Hints are set one slot at a time by
// sub_8239DC70(guide, slot, icon text, label text), with UTF-16BE strings; an
// empty string hides the half it is given for. (The storage buttons in GAME
// OPTIONS are removed from the layout instead, see ac4_menu_patch.cpp.)
REX_EXTERN(__imp__sub_8239DC70);

REX_HOOK_RAW(sub_8239DC70) {
  // A guest address that holds a zero halfword (it is in read-only data).
  constexpr uint32_t kEmptyString = 0x820205F8;
  static constexpr char16_t kHint[] = u"CHANGE STORAGE";
  const uint32_t label = ctx.r6.u32;
  if (label >= 0x10000 && label < 0xC0000000u) {
    const uint8_t* p = base + label;
    bool match = true;
    for (size_t i = 0; i <= 14 && match; ++i) {
      const char16_t c = char16_t((p[i * 2] << 8) | p[i * 2 + 1]);
      match = c == kHint[i];
    }
    if (match) {
      static std::atomic<bool> logged{false};
      if (!logged.exchange(true)) {
        REXLOG_INFO("[ac4] menu: hiding the CHANGE STORAGE key hint (slot {})", ctx.r4.u32);
      }
      ctx.r5.u32 = kEmptyString;
      ctx.r6.u32 = kEmptyString;
    }
  }
  __imp__sub_8239DC70(ctx, base);
}

// --- Physical memory: allocations that ask for no access rights ---
//
// sub_8258A4D8(size, address, alignment, protect) is the game's wrapper around
// MmAllocatePhysicalMemoryEx. When it creates its Direct3D device (twice at
// startup) the game allocates its own command ring buffers, 256 KB and 4 MB,
// with protect = 0x20000400: large pages + write-combine, but neither the
// read-only nor the read-write bit. The console's kernel accepts that; the
// SDK's rejects it ("bad protection bits") and returns null, after which
// Direct3D quietly allocates the same two buffers itself, so the only symptom
// was four error lines per launch. Add the read-write bit so the request
// succeeds as it does on the console.
REX_EXTERN(__imp__sub_8258A4D8);

REX_HOOK_RAW(sub_8258A4D8) {
  constexpr uint32_t kPageReadOnly = 0x02;
  constexpr uint32_t kPageReadWrite = 0x04;
  if ((ctx.r6.u32 & (kPageReadOnly | kPageReadWrite)) == 0) {
    ctx.r6.u64 = ctx.r6.u32 | kPageReadWrite;
  }
  __imp__sub_8258A4D8(ctx, base);
}

// --- System menu: the added buttons ---
//
// The System menu layout is patched to carry one more button (see
// tools/drb_patch.py), with a control id no screen in the game uses. Menu
// screens route button presses through sub_824DBE60(this, control id, code,
// ...), an MFC-style OnCmdMsg that looks the id up in the screen's message
// map and calls the handler. The game has no entries for our ids, so they
// are answered here and reported as handled.
REX_EXTERN(__imp__sub_824DBE60);

namespace {
std::function<void()> g_quit_to_desktop;
std::function<void()> g_restart;
}  // namespace

void Ac4SetRestartHandler(std::function<void()> handler) { g_restart = std::move(handler); }

void Ac4SetQuitToDesktopHandler(std::function<void()> handler) {
  g_quit_to_desktop = std::move(handler);
}

// QUIT TO DESKTOP asks first, the way QUIT TO TITLE does. The game raises
// its own prompt with sub_8235E588(message id, 0x101, tag): a sound, then
// sub_8235E460 posts a yes/no prompt whose text comes from the message table.
// sub_8235E400(text, type, tag) is the same thing with the text given
// directly, which is what we need for wording the game does not have. The
// answer comes back through sub_824DBE60 as message 0x800E with the tag in the
// low half of the code and the result as the id (1 = yes; "no" is simply not
// routed anywhere). The game's own tags on this screen are 1-8 and 0x64.
REX_EXTERN(sub_821F6198);  // operator new(size, file, line)
REX_EXTERN(sub_82384198);  // play a menu sound(id)
REX_EXTERN(sub_8235E400);  // post a prompt with literal text(text, type, tag)

namespace {
constexpr uint32_t kQuitToDesktopPromptTag = 0x66, kRestartPromptTag = 0x67, kAbandonPromptTag = 0x68;
constexpr char16_t kQuitToDesktopPrompt[] =
    u"Returning to the desktop. Any unsaved game data will be lost.  \nContinue?";
constexpr char16_t kRestartPrompt[] =
    u"Some of these changes need the game to restart to take effect.  \nAny unsaved game data will be lost.  \nRestart now?";
uint32_t g_quit_prompt_text = 0;  // the prompts' text, in guest memory
uint32_t g_restart_prompt_text = 0;
uint32_t g_abandon_prompt_text = 0;
constexpr char16_t kAbandonPrompt[] =
    u"You have changed some settings.  \nLeaving now will abandon those changes.  \nLeave anyway?";

// Posts a yes/no prompt with the given text (copied into guest memory the
// first time, in `cache`). Returns false if there was no memory for the text.
bool AskYesNo(PPCContext& ctx, uint8_t* base, uint32_t& cache, const char16_t* text, size_t bytes,
              uint32_t tag) {
  if (!cache) {
    ctx.r3.u64 = bytes;
    ctx.r4.u64 = 0x82030BF0;  // the SystemSettingScene.cpp path, for the allocator's records
    ctx.r5.u64 = 1;
    sub_821F6198(ctx, base);
    cache = ctx.r3.u32;
    if (!cache) {
      return false;
    }
    uint8_t* p = base + cache;
    for (size_t i = 0; i < bytes / 2; ++i) {  // includes the terminator; big-endian
      *p++ = uint8_t(text[i] >> 8);
      *p++ = uint8_t(text[i]);
    }
  }
  ctx.r3.u64 = 0x27;  // the sound QUIT TO TITLE's prompt opens with
  sub_82384198(ctx, base);
  ctx.r3.u64 = cache;
  ctx.r4.u64 = 0x101;  // yes / no
  ctx.r5.u64 = tag;
  sub_8235E400(ctx, base);
  return true;
}

void AskQuitToDesktop(PPCContext& ctx, uint8_t* base) {
  if (!AskYesNo(ctx, base, g_quit_prompt_text, kQuitToDesktopPrompt, sizeof(kQuitToDesktopPrompt),
                kQuitToDesktopPromptTag)) {
    if (g_quit_to_desktop) g_quit_to_desktop();  // no memory for a prompt: just quit
  }
}
}  // namespace

void Ac4AskAbandonChanges(PPCContext& ctx, uint8_t* base) {
  AskYesNo(ctx, base, g_abandon_prompt_text, kAbandonPrompt, sizeof(kAbandonPrompt), kAbandonPromptTag);
}

void Ac4AskRestart(PPCContext& ctx, uint8_t* base) {
  AskYesNo(ctx, base, g_restart_prompt_text, kRestartPrompt, sizeof(kRestartPrompt), kRestartPromptTag);
}

REX_HOOK_RAW(sub_824DBE60) {
  // The code's high half is the message. The menu system also sends each
  // control housekeeping notifications (0x100, 0x101) when a screen opens;
  // only 0x8036, a button being pressed, is the one to act on.
  constexpr uint32_t kButtonPressed = 0x8036, kPromptAnswered = 0x800E, kAnswerYes = 1;
  const uint32_t message = ctx.r5.u32 >> 16, detail = ctx.r5.u32 & 0xFFFF;
  if (REXCVAR_GET(ac4_log_commands) && message != 0x100 && message != 0x101) {
    REXLOG_INFO("[ac4] command: id {:08X} code {:08X} (this {:08X}, lr {:08X})", ctx.r4.u32, ctx.r5.u32,
                ctx.r3.u32, uint32_t(ctx.lr));
  }
  if (ctx.r4.u32 == kAc4QuitToDesktopButtonId && message == kButtonPressed) {
    REXLOG_INFO("[ac4] menu: QUIT TO DESKTOP selected; asking for confirmation");
    AskQuitToDesktop(ctx, base);
    ctx.r3.u64 = 1;
    return;
  }
  if (message == kPromptAnswered && detail == kQuitToDesktopPromptTag) {
    if (ctx.r4.u32 == kAnswerYes) {
      REXLOG_INFO("[ac4] menu: QUIT TO DESKTOP confirmed");
      if (g_quit_to_desktop) g_quit_to_desktop();
    }
    ctx.r3.u64 = 1;
    return;
  }
  if (message == kPromptAnswered && detail == kAbandonPromptTag) {
    if (ctx.r4.u32 == kAnswerYes) {
      Ac4VideoMenuLeaveConfirmed(ctx, base);
    }
    ctx.r3.u64 = 1;
    return;
  }
  if (message == kPromptAnswered && detail == kRestartPromptTag) {
    if (ctx.r4.u32 == kAnswerYes) {
      REXLOG_INFO("[ac4] menu: restart confirmed");
      if (g_restart) g_restart();
    }
    ctx.r3.u64 = 1;
    return;
  }
  bool consumed = false;
  {
    const Ac4KeepRegisters keep(ctx);
    const uint32_t id = ctx.r4.u32, code = ctx.r5.u32;
    if (!Ac4KeyboardActive()) Ac4MouseMenuTick(ctx, base);
    ctx = keep.saved;
    // The KEYBOARD CONFIGURATION screen: applies a captured key, opens, and handles
    // OK, DEFAULT and back.
    Ac4KeysMenuTick(ctx, base);
    ctx = keep.saved;
    consumed = Ac4KeysMenuOnCommand(ctx, base, id, code);
    // OK, DEFAULT and back on CONTROL OPTIONS (never consumed).
    if (!consumed) {
      ctx = keep.saved;
      consumed = Ac4ControlMenuOnCommand(ctx, base, id, code);
    }
    // The VIDEO OPTIONS button and the buttons of the screen it opens.
    if (!consumed) {
      ctx = keep.saved;
      consumed = Ac4VideoMenuOnCommand(ctx, base, id, code);
    }
  }
  if (consumed) {
    ctx.r3.u64 = 1;
    return;
  }
  __imp__sub_824DBE60(ctx, base);
}

int Ac4GameplayWidth() {
  ApplyPictureShape();  // makes sure the configured width has been read
  return g_gameplay_width.load();
}

void Ac4SetGameplayWidth(int width) {
  g_gameplay_width.store(width);
  ApplyPictureShape();
}

void Ac4ApplyPictureShape() { ApplyPictureShape(); }

// The SDK reads the refresh rate once at start-up, so the game cannot be told
// to switch between 60 and the chosen rate while it runs. Instead the game
// runs at the chosen rate and is held to 60 outside missions by making it wait
// between frames (menus and videos were made for 60, and videos fall well
// below 60 when asked for more).
void Ac4PaceFrame() {
  static std::chrono::steady_clock::time_point next{};
  const bool fast = REXCVAR_GET(video_mode_refresh_rate) > 61.0;
  if (!fast || (g_in_gameplay.load() && !g_movie_active.load())) {
    next = {};
    Ac4FrameHeld(0);
    return;
  }
  using clock = std::chrono::steady_clock;
  const auto interval = std::chrono::microseconds(16667);
  const auto now = clock::now();
  if (next == clock::time_point{} || now - next > interval * 4) {
    next = now;  // first frame, or far behind: do not try to catch up
  }
  next += interval;
  // Sleep most of the wait, then spin for the last millisecond.
  const auto spin_from = next - std::chrono::milliseconds(1);
  if (clock::now() < spin_from) {
    std::this_thread::sleep_until(spin_from);
  }
  while (clock::now() < next) {
  }
  Ac4FrameHeld(uint32_t(std::chrono::duration_cast<std::chrono::microseconds>(clock::now() - now).count()));
}

REX_EXTERN(__imp__sub_823C7508);  // PlayerFrontend set-up
REX_EXTERN(__imp__sub_823C6850);  // PlayerFrontend release (also the first thing set-up does)

REX_HOOK_RAW(sub_823C7508) {
  __imp__sub_823C7508(ctx, base);
  SetGameplay(true, "HUD set up");
}

REX_HOOK_RAW(sub_823C6850) {
  __imp__sub_823C6850(ctx, base);
  SetGameplay(false, "HUD released");
}

REX_EXTERN(__imp__sub_82369E18);
REX_EXTERN(__imp__sub_82369BC8);

// AppMoviePlayer open/start.
REX_HOOK_RAW(sub_82369E18) {
  uint32_t lr = static_cast<uint32_t>(ctx.lr);
  uint32_t r4 = ctx.r4.u32, r5 = ctx.r5.u32, r6 = ctx.r6.u32;
  std::string s4 = GuestString(base, r4);
  __imp__sub_82369E18(ctx, base);
  // Only the generic movie-scene wrapper (sub_8233D060: opening, chapter and
  // other full-screen movies) gets pillarboxed. The title screen opens its
  // looping background (title_nosound.wmv) from its own call site and draws
  // menus over it, so that one stays at the full display width.
  // Mission briefings (brf_*.wmv) and chapter movies (chap_*.wmv) are opened
  // from a second wrapper and are full-screen too.
  constexpr uint32_t kFullScreenMovieCaller = 0x8233D0D4;
  constexpr uint32_t kBriefingMovieCaller = 0x8248FEC8;
  bool full_screen =
      (lr == kFullScreenMovieCaller || lr == kBriefingMovieCaller) && ctx.r3.u32 != 0;
  REXLOG_INFO("[ac4] movie open: caller={:08X} '{}' {}x{} -> {}{}", lr, s4, r5, r6, ctx.r3.u32,
              full_screen ? " (16:9 pillarbox on)" : "");
  SetMovieMode(full_screen);
}

// AppMoviePlayer close/stop.
REX_HOOK_RAW(sub_82369BC8) {
  uint32_t lr = static_cast<uint32_t>(ctx.lr);
  bool was_active = g_movie_active.load();
  __imp__sub_82369BC8(ctx, base);
  if (was_active) {
    REXLOG_INFO("[ac4] movie close: caller={:08X} (pillarbox off)", lr);
  }
  SetMovieMode(false);
}

// --- X on the SAVE, LOAD and DELETE screens ---
//
// On the console, X there ("CHANGE STORAGE") lets the player pick another
// storage device. A PC has one, so the hint is blanked in the layout (see
// ac4_menu_patch.cpp) and the button is hidden from the game while one of
// those screens is on top.
//
// The request itself cannot just be skipped: pressing X starts a wait in the
// screen that only the request's completion ends, so skipping it leaves the
// menu dimmed and frozen (see the notes in ROADMAP.md). The path from X to the
// device selector is left untouched, so setting ac4_block_change_storage to
// false brings the button back.
//
// "On top" is tracked from the menu system's dialog list: the SAVE, LOAD and
// DELETE screens are one dialog class (vtable 0x82041F10) opened with
// sub_823800E0(list, dialog, ...) and closed with sub_82380180(list, ...).
REXCVAR_DEFINE_BOOL(ac4_block_change_storage, true, "AC4",
                    "Hide the X button (CHANGE STORAGE) from the game on the SAVE, LOAD and DELETE screens");
REX_EXTERN(__imp__sub_823800E0);
REX_EXTERN(__imp__sub_82380180);
REX_EXTERN(__imp__sub_8258A5F8);
REX_EXTERN(__imp__sub_8258A620);

namespace {
constexpr uint32_t kSaveLoadDialogVtable = 0x82041F10;
std::mutex g_dialog_mutex;
std::map<uint32_t, std::vector<uint32_t>> g_dialog_stacks;  // list -> open dialogs, top last
std::atomic<int> g_save_load_open{0};                        // SaveLoad dialogs in those stacks
std::set<uint32_t> g_closed_dialogs;                         // closed and not opened again since

uint32_t GuestWord(const uint8_t* base, uint32_t addr) {
  return uint32_t(base[addr] << 24) | uint32_t(base[addr + 1] << 16) | uint32_t(base[addr + 2] << 8) |
         uint32_t(base[addr + 3]);
}

bool IsSaveLoadDialog(const uint8_t* base, uint32_t dialog) {
  return dialog >= 0x1000 && GuestWord(base, dialog) == kSaveLoadDialogVtable;
}
}  // namespace

bool Ac4MovieActive() { return g_movie_active.load(); }

uint32_t g_last_list = 0;  // the dialog list that was last opened on (guarded by g_dialog_mutex)

// The dialog on top of the list the menus last changed (0 if none is open).
uint32_t Ac4TopDialog(const uint8_t* base) {
  std::lock_guard<std::mutex> lock(g_dialog_mutex);
  // An entry whose close was missed stays here after the game has dropped the dialog, and would pass for the top once the real
  // top closes. The game's own stack of that list (entries from list + 4, their count at list + 0x84) says which are open.
  auto top_of = [&](uint32_t list, const std::vector<uint32_t>& stack) -> uint32_t {
    if (list < 0x1000) return 0;
    const uint32_t n = GuestWord(base, list + 0x84);
    for (auto d = stack.rbegin(); d != stack.rend(); ++d)
      for (uint32_t i = 0; i < n && i < 32; ++i)
        if (GuestWord(base, list + 4 + i * 4) == *d) return *d;
    return 0;
  };
  auto it = g_dialog_stacks.find(g_last_list);
  if (it != g_dialog_stacks.end())
    if (const uint32_t d = top_of(it->first, it->second)) return d;
  for (auto& [list, stack] : g_dialog_stacks)
    if (const uint32_t d = top_of(list, stack)) return d;
  return 0;
}

bool Ac4DialogClosed(uint32_t dialog) {
  std::lock_guard<std::mutex> lock(g_dialog_mutex);
  return g_closed_dialogs.count(dialog) != 0;
}

void Ac4DialogInUse(uint32_t dialog) {
  std::lock_guard<std::mutex> lock(g_dialog_mutex);
  g_closed_dialogs.erase(dialog);
}

std::vector<std::pair<uint32_t, uint32_t>> Ac4AllDialogs() {
  std::lock_guard<std::mutex> lock(g_dialog_mutex);
  std::vector<std::pair<uint32_t, uint32_t>> all;
  for (auto& [list, stack] : g_dialog_stacks)
    for (uint32_t d : stack) all.push_back({list, d});
  return all;
}

void Ac4ResetDialogTracking() {
  std::lock_guard<std::mutex> lock(g_dialog_mutex);
  g_dialog_stacks.clear();
  g_closed_dialogs.clear();
  g_save_load_open.store(0);
  Ac4ControlMenuReset();
}

REX_HOOK_RAW(sub_823800E0) {
  const uint32_t opened = ctx.r4.u32;
  {
    std::lock_guard<std::mutex> lock(g_dialog_mutex);
    g_dialog_stacks[ctx.r3.u32].push_back(ctx.r4.u32);
    g_closed_dialogs.erase(ctx.r4.u32);
    g_last_list = ctx.r3.u32;
    if (IsSaveLoadDialog(base, ctx.r4.u32)) g_save_load_open.fetch_add(1);
  }
  __imp__sub_823800E0(ctx, base);
  const Ac4KeepRegisters keep(ctx);  // (the original's result)
  Ac4ControlMenuOnDialogOpen(ctx, base, opened);
}

REX_HOOK_RAW(sub_82380180) {
  uint32_t closed = 0;
  {
    std::lock_guard<std::mutex> lock(g_dialog_mutex);
    auto it = g_dialog_stacks.find(ctx.r3.u32);
    if (it != g_dialog_stacks.end() && !it->second.empty()) {
      if (IsSaveLoadDialog(base, it->second.back()) && g_save_load_open.load() > 0) g_save_load_open.fetch_sub(1);
      closed = it->second.back();
      it->second.pop_back();
    }
  }
  __imp__sub_82380180(ctx, base);
  // (marked after the game's close, so that focus calls made while it closes do not take the mark off again)
  if (closed != 0) {
    std::lock_guard<std::mutex> lock(g_dialog_mutex);
    g_closed_dialogs.insert(closed);
  }
}

REXCVAR_DECLARE(bool, ac4_log_state);
REXCVAR_DEFINE_BOOL(ac4_log_pad, false, "AC4", "Testing: log player 1's controller, as the game reads it, whenever it changes (keyboard tests)");

// sub_8258A5F8(user, state): XamInputGetState. wButtons is a big-endian word
// at offset 4 of the state; X is 0x4000.
void Ac4LogUser(const char* call, uint32_t user, uint64_t result);
void Ac4SplitProgress(PPCContext& ctx, uint8_t* base);
void Ac4CrashLogInstall();

REX_HOOK_RAW(sub_8258A5F8) {
  Ac4CrashLogInstall();
  const uint32_t state = ctx.r4.u32;
  const uint32_t user = ctx.r3.u32;
  // While the on-screen keyboard or an ONLINE form is open it reads the PC keyboard itself: the keyboard emulation is left out of this read,
  // or each key would act twice, typed and as its pad button (Backspace typed and B closed the keyboard). With no pad connected the
  // game is told of an idle one, not of one pulled out.
  const bool typing = Ac4KeyboardOpen();
  Ac4SetKeyboardAside(typing);
  __imp__sub_8258A5F8(ctx, base);
  Ac4SetKeyboardAside(false);
  if (typing && user == 0 && state && ctx.r3.u32 != 0) {
    std::memset(base + state, 0, 16);
    ctx.r3.u64 = 0;
  }
  Ac4LogUser("InputGetState", user, ctx.r3.u64);
  // (diagnostic: did the game get player 2's buttons? Split-screen's SYSTEM page has not always closed on their B)
  if (user == 1 && state && ctx.r3.u32 == 0) {
    static std::atomic<uint16_t> last_two{0};
    const uint16_t buttons = uint16_t(base[state + 4] << 8 | base[state + 5]);
    if (last_two.exchange(buttons) != buttons) REXLOG_INFO("[ac4] pad 2 buttons {:04X}", buttons);
  }
  // (testing, ac4_log_state: the game reads player 1's controller every frame; a quarter of a second or more without a read is a
  // stall, a freeze or a load, which a fixed wait in a test would hide; the menu suite notes those of a second or more as SLOW)
  if (user == 0 && REXCVAR_GET(ac4_log_state)) {
    static std::atomic<int64_t> last_read{0};
    const int64_t ms = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
    const int64_t before = last_read.exchange(ms);
    if (before && ms - before >= 250) REXLOG_INFO("[ac4] stall: the game read no controller for {} ms", ms - before);
  }
  // (testing, ac4_log_pad: what player 1's controller, the keyboard emulation included, gives the game, one line for each change; the
  // sticks as -1, 0 or 1. The keyboard tests read which input a key gives from it, also in a mission.)
  if (user == 0 && state && ctx.r3.u32 == 0 && REXCVAR_GET(ac4_log_pad)) {
    auto axis = [&](uint32_t o) { const int16_t v = int16_t(base[state + o] << 8 | base[state + o + 1]); return v > 16000 ? 1 : v < -16000 ? -1 : 0; };
    const std::array<int, 7> now = {base[state + 4] << 8 | base[state + 5], base[state + 6] > 100, base[state + 7] > 100, axis(8), axis(10), axis(12), axis(14)};
    static std::mutex pad_mutex;
    static std::array<int, 7> last{};
    std::lock_guard<std::mutex> lock(pad_mutex);
    if (now != last) {
      last = now;
      REXLOG_INFO("[ac4] state: pad buttons={:04X} lt={} rt={} l={},{} r={},{}", now[0], now[1], now[2], now[3], now[4], now[5], now[6]);
    }
  }
  {
    const Ac4KeepRegisters keep(ctx);  // (the read's result is in r3)
    if (user == 0) Ac4SplitProgress(ctx, base);
    ctx = keep.saved;
    Ac4KeyboardFilterPad(base, user, state);  // while the on-screen keyboard is up, the pad is its own
    if (user == 0) Ac4OnlineTick(ctx, base);
    ctx = keep.saved;
    if (user == 0 && !Ac4KeyboardActive()) Ac4MouseMenuTick(ctx, base);  // also from here: the router is not called while a prompt is up
  }
  if (state && g_save_load_open.load() > 0 && REXCVAR_GET(ac4_block_change_storage)) {
    base[state + 4] &= uint8_t(~0x40);
  }
}

// sub_8258A620(user, flags, keystroke): XamInputGetKeystrokeEx. X is virtual
// key 0x5802 (a big-endian word at offset 0).
REX_HOOK_RAW(sub_8258A620) {
  const uint32_t stroke = ctx.r5.u32;
  __imp__sub_8258A620(ctx, base);
  if (Ac4KeyboardActive()) ctx.r3.u64 = 4306;  // ERROR_EMPTY: no key presses for the game while the keyboard is up
  if (stroke && ctx.r3.u32 == 0 && g_save_load_open.load() > 0 && REXCVAR_GET(ac4_block_change_storage) &&
      base[stroke] == 0x58 && base[stroke + 1] == 0x02) {
    base[stroke] = base[stroke + 1] = 0;
  }
}

// sub_821F8790(pad, seconds): once a frame for each of the four pads. +4 the buttons held, +8 those pressed in this frame, +0xC those that act now:
// pressed, or held so long that they repeat. A count for each of the 26 buttons (+0x2C) starts at 15 and goes down by one a FRAME; below 0 the
// button acts again, every second frame from then on. That is a quarter of a second, then 30 times a second, at the console's 60 frames. The menus
// run at hundreds of frames a second with VSYNC off, and an ordinary press of a direction acted up to 13 times (found 2026-12-20). The count
// goes down with the clock now, at most once in a sixtieth of a second: the same at any frame rate, and as before at 60 and below.
REX_EXTERN(__imp__sub_821F8790);
REX_HOOK_RAW(sub_821F8790) {
  using clock = std::chrono::steady_clock;
  constexpr uint32_t kButtons = 26, kHeld = 0x4, kPressed = 0x8, kActs = 0xC, kCounts = 0x2C;
  constexpr auto kStep = std::chrono::microseconds(16667), kEarly = std::chrono::microseconds(1500);  // (a 60 Hz frame can come a little early)
  auto Load32 = [base](uint32_t a) { return uint32_t(base[a]) << 24 | uint32_t(base[a + 1]) << 16 | uint32_t(base[a + 2]) << 8 | base[a + 3]; };
  auto Store32 = [base](uint32_t a, uint32_t v) { for (int i = 0; i < 4; ++i) base[a + i] = uint8_t(v >> (24 - 8 * i)); };
  const uint32_t pad = ctx.r3.u32;
  std::array<uint32_t, kButtons> before;
  for (uint32_t i = 0; i < kButtons; ++i) before[i] = Load32(pad + kCounts + 4 * i);
  __imp__sub_821F8790(ctx, base);

  static std::mutex mutex;
  static std::unordered_map<uint32_t, clock::time_point> next;
  bool counts = false;
  {
    std::lock_guard<std::mutex> lock(mutex);
    const auto now = clock::now();
    auto& due = next[pad];
    if (now + kEarly >= due) {
      counts = true;
      due = std::max(due + kStep, now);  // (after a stall it goes on from now: the time lost is not made up)
    }
  }
  if (counts) return;
  const uint32_t held = Load32(pad + kHeld), pressed = Load32(pad + kPressed);
  uint32_t acts = Load32(pad + kActs);
  for (uint32_t i = 0; i < kButtons; ++i) {
    const uint32_t bit = 1u << i;
    if (!(held & bit) || (pressed & bit)) continue;
    Store32(pad + kCounts + 4 * i, before[i]);
    acts &= ~bit;
  }
  Store32(pad + kActs, acts);
}

// sub_8235E078(application, pad state): once a frame, a message to the game for each button newly pressed. The mouse's menu keys follow them.
REX_EXTERN(__imp__sub_8235E078);
REX_HOOK_RAW(sub_8235E078) {
  const uint32_t app = ctx.r3.u32;
  __imp__sub_8235E078(ctx, base);
  if (!Ac4KeyboardActive()) Ac4MouseMenuFrameKeys(ctx, base, app);
}
