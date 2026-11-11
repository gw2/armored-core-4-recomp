// ac4 - ReXGlue Recompiled Project
//
// Customize your app by overriding virtual hooks from rex::ReXApp.

#pragma once

#include <filesystem>
#include <memory>
#include <system_error>

#include <rex/cvar.h>
#include <rex/filesystem.h>
#include <rex/filesystem/devices/host_path_device.h>
#include <rex/filesystem/devices/host_path_entry.h>
#include <rex/filesystem/entry.h>
#include <rex/filesystem/vfs.h>
#include <rex/logging.h>
#include <rex/rex_app.h>
#include <rex/ui/keybinds.h>

#include "ac4_regulations.h"
#include "ac4_toast.h"
#include "ac4_userdata.h"

REXCVAR_DECLARE(std::string, user_data_root);
REXCVAR_DECLARE(std::string, cache_root);

class Ac4App : public rex::ReXApp {
 public:
  using rex::ReXApp::ReXApp;

  static std::unique_ptr<rex::ui::WindowedApp> Create(
      rex::ui::WindowedAppContext& ctx) {
    return std::unique_ptr<Ac4App>(new Ac4App(ctx, "ac4",
        PPCImageConfig));
  }

  // The game expects the console's hard-drive cache partition at cache:\ and
  // probes it before every disc read. The SDK leaves it unmounted, which works
  // (the game falls back to game:\) but logs three lines per probe. Back it
  // with a real, writable host folder so the probes get a clean answer.
  void OnPostLoadXexImage() override {
    auto* fs = runtime()->file_system();
    std::error_code ec;

    auto cache_dir = cache_root() / "title_cache";
    std::filesystem::create_directories(cache_dir, ec);
    if (!ec) {
      constexpr const char* kCacheMount = "\\Device\\Ac4Cache";
      auto device =
          std::make_unique<rex::filesystem::HostPathDevice>(kCacheMount, cache_dir, false);
      if (device->Initialize() && fs->RegisterDevice(std::move(device))) {
        fs->RegisterSymbolicLink("cache:", kCacheMount);
      }
    }

    // Regulations live in the player's folder, not the game folder. The game
    // always asks for game:\param\regulation.bin: its own file layer rejects
    // device names it doesn't know, so the path can't be changed, and the VFS
    // resolves the folder before the file, so a per-file link is never
    // consulted. Instead, swap that one file entry in the mounted game folder
    // for one backed by the player's copy. If the player's folder has no file
    // (nothing could be downloaded), nothing is swapped and the game reads its
    // disc copy.
    const auto user_regulation = Ac4RegulationDir(user_data_root()) / "regulation.bin";
    if (std::filesystem::is_regular_file(user_regulation, ec)) {
      if (RedirectGameFile(fs, "game:\\param\\regulation.bin", user_regulation)) {
        REXLOG_INFO("[ac4] regulations: loading from {}", user_regulation.string());
      } else {
        REXLOG_WARN("[ac4] regulations: could not redirect to {}; using the disc file",
                    user_regulation.string());
      }
    }
  }

  // Makes an existing file in a mounted host folder read from a different
  // host file. The guest path, name and position in the folder stay the same;
  // only the backing file (and so its size and contents) changes.
  static bool RedirectGameFile(rex::filesystem::VirtualFileSystem* fs, std::string_view guest_path,
                               const std::filesystem::path& host_file) {
    rex::filesystem::Entry* original = fs->ResolvePath(guest_path);
    if (!original || !original->parent()) {
      return false;
    }
    rex::filesystem::FileInfo info;
    if (!rex::filesystem::GetInfo(host_file, &info)) {
      return false;
    }
    rex::filesystem::Entry* parent = original->parent();
    std::unique_ptr<rex::filesystem::Entry> replacement(
        rex::filesystem::HostPathEntry::Create(original->device(), parent, host_file, info));
    if (!replacement) {
      return false;
    }
    // Entry exposes its children read-only; this is the one place we need to
    // replace one, and nothing else is using the tree yet (the game has not
    // started).
    auto& children =
        const_cast<std::vector<std::unique_ptr<rex::filesystem::Entry>>&>(parent->children());
    for (auto& child : children) {
      if (child.get() == original) {
        child = std::move(replacement);
        return true;
      }
    }
    return false;
  }

  // Player data (saves, profile, shader cache, regulations, settings, logs)
  // goes under "<Saved Games>\Armored Core 4". The game folder is only read.
  //
  // If no game folder was configured, look for a "game" folder holding
  // default.xex next to the executable or in any parent directory, so the
  // build runs without command-line arguments.
  void OnConfigurePaths(rex::PathConfig& paths) override {
    std::error_code ec;
    const auto exe_dir = paths.config_path.parent_path();

    if (REXCVAR_GET(user_data_root).empty()) {
      if (auto user_root = Ac4UserDataRoot(); !user_root.empty()) {
        std::filesystem::create_directories(user_root, ec);
        if (!ec) {
          paths.user_data_root = user_root;
          if (REXCVAR_GET(cache_root).empty()) {
            paths.cache_root = user_root / "cache";
          }
          // Settings move with the player's data. Carry over an existing
          // settings file from beside the executable the first time.
          const auto new_config = user_root / paths.config_path.filename();
          if (!std::filesystem::exists(new_config, ec) &&
              std::filesystem::exists(paths.config_path, ec)) {
            std::filesystem::copy_file(paths.config_path, new_config, ec);
          }
          paths.config_path = new_config;
        }
      }
    }

    if (paths.game_data_root.empty()) {
      auto dir = exe_dir;
      for (int i = 0; i < 8 && !dir.empty(); ++i) {
        auto candidate = dir / "game";
        if (std::filesystem::is_regular_file(candidate / "default.xex", ec)) {
          paths.game_data_root = candidate;
          break;
        }
        auto parent = dir.parent_path();
        if (parent == dir) {
          break;
        }
        dir = parent;
      }
    }
  }

  // Logs go with the rest of the player's data unless log_file says otherwise.
  void OnConfigureLogging(rex::LogConfig& config) override {
    if (auto user_root = Ac4UserDataRoot(); !user_root.empty()) {
      config.log_dir = user_root / "logs";
    }
  }

  // First line of every log: which version of the port this is.
  void OnPostInitLogging() override {
    REXLOG_INFO("[ac4] Armored Core 4 recomp v{}", AC4_RECOMP_VERSION);
    REXLOG_INFO("[ac4] player data folder: {}", user_data_root().string());
  }

  // Runs once logging and the window are up but before anything is mounted,
  // which is the point where the regulation file can still be put in place.
  std::optional<rex::PathConfig> OnFinalizePaths(const rex::PathConfig& defaults,
                                                 std::function<void(rex::PathConfig)> resume) override {
    (void)resume;
    const Ac4RegulationResult result = Ac4EnsureRegulations(
        defaults.game_data_root, Ac4RegulationDir(defaults.user_data_root));
    // Say so on screen whenever something happened or went wrong; stay quiet
    // on the normal launch where the files are already in place.
    switch (result.status) {
      case Ac4RegulationStatus::kInstalled:
        Ac4Toast::Show(imgui_drawer(), Ac4Toast::Kind::kInfo, "Regulation files", result.message);
        break;
      case Ac4RegulationStatus::kFailed:
      case Ac4RegulationStatus::kDisabled:
        Ac4Toast::Show(imgui_drawer(), Ac4Toast::Kind::kWarning, "Regulation files",
                       result.message, 15.0);
        break;
      case Ac4RegulationStatus::kAlreadyInstalled:
      case Ac4RegulationStatus::kSkipped:
        break;
    }
    return defaults;
  }

  // The game has no "exit to desktop" of its own (a console title never
  // needed one), so give the host window a quit key and a fullscreen toggle.
  // Both are rebindable from the F4 settings overlay.
  void OnCreateDialogs(rex::ui::ImGuiDrawer* drawer) override {
    (void)drawer;
    rex::ui::RegisterBind("bind_quit", "F10", "Quit the game", [this] {
      if (window()) {
        window()->RequestClose();
      }
    });
    rex::ui::RegisterBind("bind_fullscreen", "F11", "Toggle fullscreen", [this] {
      if (window()) {
        window()->SetFullscreen(!window()->IsFullscreen());
      }
    });
  }
};
