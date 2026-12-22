// Armored Core 4 - a test copy's own mouse and keyboard (testing only).
//
// --ac4_test_input=<folder>: the copy no longer hears the real mouse and keyboard at all, the way --ac4_test_pad ties it to one
// pad. Its mouse and keys come from <folder>\input.cmd instead, which a test script writes (tools\nav.ps1, Nav-Input): the lines
// are turned into the same SDL events the real devices make and handed to the window's own event handlers on the UI thread, so
// every part of the game that takes the mouse or the keyboard (the mouse menus, the key screens, the keyboard emulation of the
// pad, mouse look, the host's own windows) gets them exactly as it would from a person. The real devices' events still come to
// the window, but a listener in front of all others takes them (marks them handled), so nothing behind it sees them. The places that
// read Shift, Ctrl and Alt straight from Windows (Ac4KeyHeld: the wheel and the movement on APPLY DECAL) read the test's keys instead. The real cursor is never moved and no real key is pressed, so a test runs while the person goes on using
// the PC, and two copies each have their own.
//
// input.cmd, one command a line (written whole, then renamed to input.cmd; the copy renames it to input.cmd.taken while it works through it and deletes that once every line is done):
//   move X Y          the pointer to (X, Y) in the window's client area, in pixels
//   rel DX DY         a relative movement (mouse look)
//   down B / up B     a button: left, right, middle, x1, x2
//   click B           down, 60 ms, up
//   wheel N           N notches (positive away from the user)
//   keydown K / keyup K / key K    a key by its SDL name (Return, Escape, Left, A, F1, Left Shift, ...), key = down, 60 ms, up
//   text T            typed text (the rest of the line)
//   wait MS           a pause between commands
//   focus             tells the copy it has the focus (the keyboard emulation and key screens only listen while focused)
// Unknown lines are logged and skipped.
#include "ac4_test_input.h"

#include <windows.h>

#include <SDL3/SDL.h>

#include <atomic>
#include <chrono>
#include <deque>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>

#include <rex/cvar.h>
#include <rex/logging.h>
#include <rex/ui/window_listener.h>
#include <rex/ui/window_sdl.h>

REXCVAR_DEFINE_STRING(ac4_test_input, "", "AC4",
                      "Testing: a folder whose input.cmd gives this copy its mouse and keyboard; with it the copy ignores the "
                      "real mouse and keyboard (tools\\nav.ps1, Nav-Input)");

namespace {
rex::ui::WindowSDL* g_window = nullptr;
std::function<void(std::function<void()>)> g_ui;
bool g_injecting = false;  // (UI thread only: set while the test's own event goes through the window)
float g_x = 0, g_y = 0;
SDL_MouseButtonFlags g_buttons = 0;
std::atomic<bool> g_shift{false}, g_ctrl{false}, g_alt{false};  // (the test's modifier keys, for Ac4KeyHeld)
std::mutex g_text_mutex;
std::deque<std::string> g_texts;  // (a text event points at its text: kept, the last 64)

// In front of every other listener: a real device's event is marked handled here, so no listener behind sees it.
class Blocker final : public rex::ui::WindowInputListener {
 public:
  void OnKeyDown(rex::ui::KeyEvent& e) override { Take(e); }
  void OnKeyUp(rex::ui::KeyEvent& e) override { Take(e); }
  void OnKeyChar(rex::ui::KeyEvent& e) override { Take(e); }
  void OnMouseDown(rex::ui::MouseEvent& e) override { Take(e); }
  void OnMouseMove(rex::ui::MouseEvent& e) override { Take(e); }
  void OnMouseUp(rex::ui::MouseEvent& e) override { Take(e); }
  void OnMouseWheel(rex::ui::MouseEvent& e) override { Take(e); }
  void OnTouchEvent(rex::ui::TouchEvent& e) override { Take(e); }

 private:
  template <typename E>
  static void Take(E& e) { if (!g_injecting) e.set_handled(true); }
};
Blocker g_blocker;

// Hands one event to the window on the UI thread, as the app context does with a real one, and waits until it is through.
void Send(SDL_Event e) {
  e.common.timestamp = SDL_GetTicksNS();
  std::atomic<bool> done{false};
  g_ui([e, &done]() mutable {
    if (g_window) {
      g_injecting = true;
      switch (e.type) {
        case SDL_EVENT_MOUSE_MOTION: case SDL_EVENT_MOUSE_BUTTON_DOWN: case SDL_EVENT_MOUSE_BUTTON_UP: case SDL_EVENT_MOUSE_WHEEL:
          g_window->HandleMouseEvent(e); break;
        case SDL_EVENT_KEY_DOWN: case SDL_EVENT_KEY_UP: g_window->HandleKeyEvent(e); break;
        case SDL_EVENT_TEXT_INPUT: g_window->HandleTextInputEvent(e); break;
        default: g_window->HandleWindowEvent(e); break;
      }
      g_injecting = false;
    }
    done = true;
  });
  for (int i = 0; i < 2000 && !done.load(); ++i) std::this_thread::sleep_for(std::chrono::milliseconds(1));
}

Uint8 ButtonOf(const std::string& b) {
  if (b == "left") return SDL_BUTTON_LEFT;
  if (b == "right") return SDL_BUTTON_RIGHT;
  if (b == "middle") return SDL_BUTTON_MIDDLE;
  if (b == "x1") return SDL_BUTTON_X1;
  if (b == "x2") return SDL_BUTTON_X2;
  return 0;
}

void Move(float x, float y, float dx, float dy) {
  SDL_Event e{};
  e.type = SDL_EVENT_MOUSE_MOTION;
  e.motion.state = g_buttons;
  e.motion.x = x;
  e.motion.y = y;
  e.motion.xrel = dx;
  e.motion.yrel = dy;
  Send(e);
}

void Button(Uint8 b, bool down) {
  if (down) g_buttons |= SDL_BUTTON_MASK(b); else g_buttons &= ~SDL_BUTTON_MASK(b);
  SDL_Event e{};
  e.type = down ? SDL_EVENT_MOUSE_BUTTON_DOWN : SDL_EVENT_MOUSE_BUTTON_UP;
  e.button.button = b;
  e.button.down = down;
  e.button.clicks = 1;
  e.button.x = g_x;
  e.button.y = g_y;
  Send(e);
}

// Keys by SDL name (the scancode names: Return, Escape, Left, A, F1, Left Shift, ...). The table is SDL's own, compiled in here.
void Key(const std::string& name, bool down) {
  const SDL_Scancode sc = SDL_GetScancodeFromName(name.c_str());
  if (sc == SDL_SCANCODE_UNKNOWN) { REXLOG_WARN("[ac4] test input: no key named '{}'", name); return; }
  // (a held Shift, Ctrl or Alt goes with every key, as a real keyboard's does)
  static SDL_Keymod mods = SDL_KMOD_NONE;
  const SDL_Keymod mod = sc == SDL_SCANCODE_LSHIFT ? SDL_KMOD_LSHIFT : sc == SDL_SCANCODE_RSHIFT ? SDL_KMOD_RSHIFT
                       : sc == SDL_SCANCODE_LCTRL ? SDL_KMOD_LCTRL : sc == SDL_SCANCODE_RCTRL ? SDL_KMOD_RCTRL
                       : sc == SDL_SCANCODE_LALT ? SDL_KMOD_LALT : sc == SDL_SCANCODE_RALT ? SDL_KMOD_RALT : SDL_KMOD_NONE;
  mods = SDL_Keymod(down ? mods | mod : mods & ~mod);
  g_shift = (mods & SDL_KMOD_SHIFT) != 0;
  g_ctrl = (mods & SDL_KMOD_CTRL) != 0;
  g_alt = (mods & SDL_KMOD_ALT) != 0;
  SDL_Event e{};
  e.type = down ? SDL_EVENT_KEY_DOWN : SDL_EVENT_KEY_UP;
  e.key.mod = mods;
  e.key.scancode = sc;
  e.key.key = SDL_GetKeyFromScancode(sc, SDL_KMOD_NONE, false);
  e.key.down = down;
  Send(e);
}

void Run(const std::string& line) {
  std::istringstream in(line);
  std::string op;
  in >> op;
  auto pause = [](int ms) { std::this_thread::sleep_for(std::chrono::milliseconds(ms)); };
  if (op == "move") { float x = 0, y = 0; in >> x >> y; Move(x, y, x - g_x, y - g_y); g_x = x; g_y = y; }
  else if (op == "rel") { float dx = 0, dy = 0; in >> dx >> dy; Move(g_x, g_y, dx, dy); }
  else if (op == "down" || op == "up" || op == "click") {
    std::string b; in >> b;
    const Uint8 n = ButtonOf(b);
    if (!n) { REXLOG_WARN("[ac4] test input: no button '{}'", b); return; }
    if (op == "click") { Button(n, true); pause(60); Button(n, false); } else Button(n, op == "down");
  } else if (op == "wheel") {
    int n = 0; in >> n;
    SDL_Event e{};
    e.type = SDL_EVENT_MOUSE_WHEEL;
    e.wheel.y = float(n);
    e.wheel.integer_y = n;
    e.wheel.direction = SDL_MOUSEWHEEL_NORMAL;
    e.wheel.mouse_x = g_x;
    e.wheel.mouse_y = g_y;
    Send(e);
  } else if (op == "keydown" || op == "keyup" || op == "key") {
    std::string name; std::getline(in >> std::ws, name);
    if (op == "key") { Key(name, true); pause(60); Key(name, false); } else Key(name, op == "keydown");
  } else if (op == "text") {
    std::string t; std::getline(in >> std::ws, t);
    const char* p;
    {
      std::lock_guard<std::mutex> lock(g_text_mutex);
      g_texts.push_back(t);
      if (g_texts.size() > 64) g_texts.pop_front();
      p = g_texts.back().c_str();
    }
    SDL_Event e{};
    e.type = SDL_EVENT_TEXT_INPUT;
    e.text.text = p;
    Send(e);
  } else if (op == "wait") { int ms = 0; in >> ms; pause(ms); }
  else if (op == "focus") { SDL_Event e{}; e.type = SDL_EVENT_WINDOW_FOCUS_GAINED; Send(e); }
  else if (!op.empty()) { REXLOG_WARN("[ac4] test input: unknown command '{}'", line); return; }
  if (!op.empty()) REXLOG_INFO("[ac4] test input: {}", line);
}

void Loop(std::filesystem::path dir) {
  // (input.cmd is renamed to input.cmd.taken before it is read, and only that is deleted once its lines are done: a next input.cmd
  // the script writes meanwhile, after it gave up waiting on a game that did not answer, is never deleted unread)
  const auto cmd = dir / "input.cmd", taken = dir / "input.cmd.taken";
  for (;;) {
    std::error_code ec;
    if (std::filesystem::exists(cmd, ec)) {
      std::filesystem::rename(cmd, taken, ec);
      if (ec) { std::this_thread::sleep_for(std::chrono::milliseconds(5)); continue; }
      // (another program may hold the file for a moment, a virus scanner say: opened again for up to 2 s. Lines that could not be read
      // are said so: the suite fails the case, where before the input was lost without a word)
      std::ifstream f(taken);
      for (int i = 0; !f.is_open() && i < 200; ++i) {
        std::this_thread::sleep_for(std::chrono::milliseconds(10));
        f.clear();
        f.open(taken);
      }
      if (!f.is_open()) REXLOG_WARN("[ac4] test input: LOST: {} could not be read", taken.string());
      std::string line;
      std::deque<std::string> lines;
      while (std::getline(f, line)) { if (!line.empty() && line.back() == '\r') line.pop_back(); lines.push_back(line); }
      f.close();
      for (const auto& l : lines) Run(l);
      std::filesystem::remove(taken, ec);  // (done: the script waits for this)
    }
    std::this_thread::sleep_for(std::chrono::milliseconds(5));
  }
}
}  // namespace

bool Ac4TestInputOn() { return g_window != nullptr; }

void Ac4TestInputStart(rex::ui::Window* window, std::function<void(std::function<void()>)> run_in_ui_thread) {
  const std::string dir = REXCVAR_GET(ac4_test_input);
  if (dir.empty() || g_window || !window) return;
  g_window = dynamic_cast<rex::ui::WindowSDL*>(window);
  if (!g_window) { REXLOG_WARN("[ac4] test input: the window is not an SDL window; not on"); return; }
  g_ui = std::move(run_in_ui_thread);
  window->AddInputListener(&g_blocker, 1000000);  // (in front of every other listener)
  std::error_code ec;
  std::filesystem::create_directories(dir, ec);
  std::filesystem::remove(std::filesystem::path(dir) / "input.cmd", ec);  // (an old one is not this copy's)
  std::filesystem::remove(std::filesystem::path(dir) / "input.cmd.taken", ec);
  std::thread(Loop, std::filesystem::path(dir)).detach();
  REXLOG_INFO("[ac4] test input: on, from {}; the real mouse and keyboard are ignored", dir);
}

bool Ac4KeyHeld(int vk) {
  if (Ac4TestInputOn()) return vk == VK_SHIFT ? g_shift.load() : vk == VK_CONTROL ? g_ctrl.load() : vk == VK_MENU ? g_alt.load() : false;
  return (GetAsyncKeyState(vk) & 0x8000) != 0;
}
