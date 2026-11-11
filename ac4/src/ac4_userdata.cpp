// Armored Core 4 - where the player's own files live. See ac4_userdata.h.

#include "ac4_userdata.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

#include <knownfolders.h>
#include <objbase.h>
#include <shlobj.h>
#endif

std::filesystem::path Ac4UserDataRoot() {
#ifdef _WIN32
  PWSTR raw = nullptr;
  std::filesystem::path result;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_SavedGames, KF_FLAG_CREATE, nullptr, &raw)) && raw) {
    result = std::filesystem::path(raw) / "Armored Core 4";
  }
  CoTaskMemFree(raw);
  return result;
#else
  return {};
#endif
}
