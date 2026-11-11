// Armored Core 4 - regulation file bootstrap. See ac4_regulations.cpp.

#pragma once

#include <filesystem>
#include <string>

enum class Ac4RegulationStatus {
  kAlreadyInstalled,  // complete archive present; nothing done
  kInstalled,         // downloaded, verified and installed this launch
  kDisabled,          // auto-download turned off; left as found
  kFailed,            // tried and could not download / verify / install
  kSkipped,           // no game folder to work with
};

struct Ac4RegulationResult {
  Ac4RegulationStatus status = Ac4RegulationStatus::kSkipped;
  // One or two short lines suitable for showing to the player.
  std::string message;
};

// Checks <game_root>/param/regulation.bin and, if it is the disc's 1.00-only
// archive (or is missing), downloads, verifies and installs the complete
// 1.00 - 1.60 archive. Must run before the game folder is mounted. Never
// throws; on any failure the existing file is left untouched.
Ac4RegulationResult Ac4EnsureRegulations(const std::filesystem::path& game_root);
