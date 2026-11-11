// Armored Core 4 - where the player's own files live.

#pragma once

#include <filesystem>

// Returns "<Saved Games>\Armored Core 4", using Windows' Saved Games known
// folder (so it follows the user if they relocate that folder). Empty if the
// folder cannot be resolved, in which case the SDK default is kept.
std::filesystem::path Ac4UserDataRoot();

// The settings overlay saves Windows paths with bare backslashes
// (log_file = "C:\Users\..."), which is not valid TOML: the whole file then
// fails to load and every setting silently falls back to its default. Rewrites
// such values with forward slashes before the file is loaded. Only quoted
// values that look like a Windows path are touched. Returns true if the file
// was changed.
bool Ac4RepairConfigPaths(const std::filesystem::path& config_file);

// Folder inside the user data root that holds regulation.bin.
inline std::filesystem::path Ac4RegulationDir(const std::filesystem::path& user_root) {
  return user_root / "regulations";
}
