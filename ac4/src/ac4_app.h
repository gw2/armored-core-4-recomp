// ac4 - ReXGlue Recompiled Project
//
// Customize your app by overriding virtual hooks from rex::ReXApp.

#pragma once

#include <filesystem>
#include <memory>
#include <system_error>

#include <rex/filesystem/devices/host_path_device.h>
#include <rex/filesystem/vfs.h>
#include <rex/logging.h>
#include <rex/rex_app.h>
#include <rex/ui/keybinds.h>

#include "ac4_regulations.h"
#include "ac4_toast.h"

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
    std::error_code ec;
    auto host_dir = cache_root() / "title_cache";
    std::filesystem::create_directories(host_dir, ec);
    if (ec) {
      return;
    }
    constexpr const char* kMount = "\\Device\\Ac4Cache";
    auto device = std::make_unique<rex::filesystem::HostPathDevice>(kMount, host_dir, false);
    auto* fs = runtime()->file_system();
    if (device->Initialize() && fs->RegisterDevice(std::move(device))) {
      fs->RegisterSymbolicLink("cache:", kMount);
    }
  }

  // If no game folder was configured (or the settings file failed to parse),
  // look for a "game" folder holding default.xex next to the executable or in
  // any parent directory, so the build runs without command-line arguments.
  void OnConfigurePaths(rex::PathConfig& paths) override {
    if (!paths.game_data_root.empty()) {
      return;
    }
    std::error_code ec;
    auto dir = paths.config_path.parent_path();
    for (int i = 0; i < 8 && !dir.empty(); ++i) {
      auto candidate = dir / "game";
      if (std::filesystem::is_regular_file(candidate / "default.xex", ec)) {
        paths.game_data_root = candidate;
        return;
      }
      auto parent = dir.parent_path();
      if (parent == dir) {
        break;
      }
      dir = parent;
    }
  }

  // First line of every log: which version of the port this is.
  void OnPostInitLogging() override {
    REXLOG_INFO("[ac4] Armored Core 4 recomp v{}", AC4_RECOMP_VERSION);
  }

  // Runs once logging and the window are up but before the game folder is
  // mounted, which is the point where the regulation file can still be
  // swapped safely.
  std::optional<rex::PathConfig> OnFinalizePaths(const rex::PathConfig& defaults,
                                                 std::function<void(rex::PathConfig)> resume) override {
    (void)resume;
    const Ac4RegulationResult result = Ac4EnsureRegulations(defaults.game_data_root);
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
