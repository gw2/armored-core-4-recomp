// Armored Core 4 - where the player's own files live.

#pragma once

#include <filesystem>

// Returns "<Saved Games>\Armored Core 4", using Windows' Saved Games known
// folder (so it follows the user if they relocate that folder). Empty if the
// folder cannot be resolved, in which case the SDK default is kept.
std::filesystem::path Ac4UserDataRoot();

// Folder inside the user data root that holds regulation.bin.
inline std::filesystem::path Ac4RegulationDir(const std::filesystem::path& user_root) {
  return user_root / "regulations";
}
