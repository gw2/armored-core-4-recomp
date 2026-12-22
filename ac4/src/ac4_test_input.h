// Armored Core 4 - a test copy's own mouse and keyboard (testing only, ac4_test_input).
#pragma once
#include <functional>

namespace rex::ui { class Window; }

// Starts the test input if ac4_test_input names a folder: from then on this copy ignores the real mouse and keyboard and takes
// its mouse and keys from that folder only. Call on the UI thread once the window exists; run_in_ui_thread hands a function to
// the UI thread (the app context's CallInUIThread).
bool Ac4TestInputOn();  // (the test input is on: this copy's mouse and keyboard are the test's)
bool Ac4KeyHeld(int vk);  // (Shift, Ctrl or Alt by its Windows key code: held now? The test's keys with the test input)
void Ac4TestInputStart(rex::ui::Window* window, std::function<void(std::function<void()>)> run_in_ui_thread);
