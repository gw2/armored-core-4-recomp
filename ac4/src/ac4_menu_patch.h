// Armored Core 4 - System menu additions. See ac4_menu_patch.cpp.

#pragma once

#include <filesystem>

// Makes sure the game's cache folder holds a copy of the System menu bundle
// (bind\us\lang\us\menu\systemsetting.000/.001/.002) with a QUIT TO DESKTOP
// button added below QUIT GAME. The game looks in its cache before the game
// folder, so the game folder is only read.
//
// <game_root> is the extracted game; <title_cache> is the host folder mounted
// as cache:. Does nothing if the patched copy is already there. Returns false
// (and leaves the cache without a System menu bundle, so the game uses its
// own) if the bundle is missing or is not laid out as expected.
bool Ac4InstallSystemMenuPatch(const std::filesystem::path& game_root,
                               const std::filesystem::path& title_cache);
