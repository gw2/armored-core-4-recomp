// Armored Core 4 - a small timed on-screen notice drawn over the game.

#pragma once

#include <algorithm>
#include <chrono>
#include <string>

#include <imgui.h>

#include <rex/ui/imgui_dialog.h>

// Shows a title and message in the top-right corner for a few seconds, then
// removes itself. Create with Ac4Toast::Show(); the dialog owns itself.
class Ac4Toast : public rex::ui::ImGuiDialog {
 public:
  enum class Kind { kInfo, kWarning };

  static void Show(rex::ui::ImGuiDrawer* drawer, Kind kind, std::string title, std::string body,
                   double seconds = 10.0) {
    if (drawer) {
      new Ac4Toast(drawer, kind, std::move(title), std::move(body), seconds);
    }
  }

 protected:
  void OnDraw(ImGuiIO& io) override {
    using clock = std::chrono::steady_clock;
    // Start the timer on the first drawn frame so time spent loading before
    // anything is on screen doesn't use it up.
    if (!started_) {
      started_ = true;
      shown_at_ = clock::now();
    }
    const double elapsed = std::chrono::duration<double>(clock::now() - shown_at_).count();
    if (elapsed >= seconds_) {
      Close();
      return;
    }
    // Fade out over the last second.
    const float alpha = static_cast<float>(std::min(1.0, seconds_ - elapsed));
    const float margin = 24.0f;
    ImGui::SetNextWindowPos(ImVec2(io.DisplaySize.x - margin, margin), ImGuiCond_Always,
                            ImVec2(1.0f, 0.0f));
    ImGui::SetNextWindowBgAlpha(0.85f * alpha);
    ImGui::PushStyleVar(ImGuiStyleVar_Alpha, alpha);
    const ImGuiWindowFlags flags = ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoInputs |
                                   ImGuiWindowFlags_AlwaysAutoResize | ImGuiWindowFlags_NoNav |
                                   ImGuiWindowFlags_NoFocusOnAppearing |
                                   ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoMove;
    if (ImGui::Begin("##ac4_toast", nullptr, flags)) {
      // The overlay font is sized for 720p; scale it so the notice stays
      // readable on high-resolution displays.
      ImGui::SetWindowFontScale(std::clamp(io.DisplaySize.y / 720.0f, 1.0f, 3.0f));
      const ImVec4 color = kind_ == Kind::kWarning ? ImVec4(1.0f, 0.72f, 0.25f, 1.0f)
                                                   : ImVec4(0.55f, 0.85f, 1.0f, 1.0f);
      ImGui::TextColored(color, "%s", title_.c_str());
      ImGui::Separator();
      ImGui::TextUnformatted(body_.c_str());
    }
    ImGui::End();
    ImGui::PopStyleVar();
  }

 private:
  Ac4Toast(rex::ui::ImGuiDrawer* drawer, Kind kind, std::string title, std::string body,
           double seconds)
      : rex::ui::ImGuiDialog(drawer),
        kind_(kind),
        title_(std::move(title)),
        body_(std::move(body)),
        seconds_(seconds) {}

  Kind kind_;
  std::string title_;
  std::string body_;
  double seconds_;
  bool started_ = false;
  std::chrono::steady_clock::time_point shown_at_{};
};
