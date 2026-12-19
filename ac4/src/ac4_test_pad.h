// Armored Core 4 - a test copy's private controller (testing only). See ac4_test_pad.cpp.
#pragma once
#include <cstdint>

#include <rex/input/device.h>
#include <rex/input/input_system.h>

// ac4_test_pad / ac4_test_pad2 from this number up name a private controller; below it, one of Windows' slots (0 to 3).
inline constexpr int32_t kAc4PrivatePad = 10;
rex::input::DeviceId Ac4TestPadId(int32_t number);
// Adds the private controllers the settings name (nothing without them). Call before the device assignment is set.
void Ac4InstallTestPad(rex::input::InputSystem* input, rex::ui::Window* window);
