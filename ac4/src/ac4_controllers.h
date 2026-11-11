// Armored Core 4 - controller mapping list. See ac4_controllers.cpp.

#pragma once

#include <filesystem>

// Where the mapping list is kept: <user_root>/gamecontrollerdb.txt.
inline std::filesystem::path Ac4ControllerDbPath(const std::filesystem::path& user_root) {
  return user_root / "gamecontrollerdb.txt";
}

// True if the list should be fetched: automatic download is on and the file
// is not there yet. Local check only.
bool Ac4ControllerDbWanted(const std::filesystem::path& db_file);

// Downloads the list to `db_file` if it is missing. Blocks on the network for
// up to ac4_regulations_timeout seconds, so call it off the UI thread. Returns
// true if the file was installed by this call. Failure is only logged: the
// game runs without the file, and the download is tried again next launch.
bool Ac4EnsureControllerDb(const std::filesystem::path& db_file);
