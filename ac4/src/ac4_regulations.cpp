// Armored Core 4 - regulation file bootstrap.
//
// The disc ships game:\param\regulation.bin holding only regulation 1.00. The
// later balance updates (1.10 - 1.60) were delivered over Xbox Live, which no
// longer serves them. The final regulation archive (same BND3 container, all
// seven versions inside) is preserved on the Internet Archive, so on startup
// we check which archive is installed and fetch the complete one if needed.
//
// The archive is kept in the player's data folder (regulations\regulation.bin)
// and the game is pointed at it there; the game folder is never written to.
// The download is verified against a known size and MD5 before it is used.

#include "ac4_regulations.h"

#include <array>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>
#include <system_error>
#include <vector>

#include <fmt/format.h>

#include <rex/cvar.h>
#include <rex/logging.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

#include <bcrypt.h>
#include <urlmon.h>
#include <wininet.h>
#endif

REXCVAR_DEFINE_BOOL(ac4_auto_regulations, true, "AC4",
                    "Download and install the complete regulation archive (1.00 - 1.60) at "
                    "startup when only the disc's 1.00 file is present");

REXCVAR_DEFINE_STRING(ac4_regulations_url,
                      "https://archive.org/download/AC4REG1.60/regulation.bin", "AC4",
                      "Where to download the complete regulation archive from");

namespace {

constexpr char kWantedTag[] = "ver160x";
constexpr uintmax_t kExpectedSize = 179324;
constexpr std::array<uint8_t, 16> kExpectedMd5 = {0xD1, 0xAB, 0x37, 0x2E, 0x1D, 0xEB, 0xFD, 0x53,
                                                  0x95, 0x20, 0x58, 0xD1, 0xFB, 0xAA, 0xD2, 0x34};

// Returns the BND3 version tag ("ver100x", "ver160x", ...) or empty if the
// file is missing or is not a BND3 archive.
std::string ReadVersionTag(const std::filesystem::path& path) {
  std::ifstream in(path, std::ios::binary);
  char header[12] = {};
  if (!in.read(header, sizeof(header)) || std::memcmp(header, "BND3", 4) != 0) {
    return {};
  }
  return std::string(header + 4, strnlen(header + 4, 8));
}

// "ver100x" -> "1.00"
std::string PrettyVersion(const std::string& tag) {
  if (tag.size() >= 6 && tag.compare(0, 3, "ver") == 0) {
    return fmt::format("{}.{}", tag.substr(3, 1), tag.substr(4, 2));
  }
  return tag;
}

Ac4RegulationResult Result(Ac4RegulationStatus status, std::string message) {
  if (status == Ac4RegulationStatus::kFailed) {
    REXLOG_WARN("[ac4] regulations: {}", message);
  } else {
    REXLOG_INFO("[ac4] regulations: {}", message);
  }
  return {status, std::move(message)};
}

#ifdef _WIN32
bool Md5OfFile(const std::filesystem::path& path, std::array<uint8_t, 16>& out) {
  std::ifstream in(path, std::ios::binary);
  if (!in) {
    return false;
  }
  std::vector<char> data((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
  BCRYPT_ALG_HANDLE alg = nullptr;
  if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_MD5_ALGORITHM, nullptr, 0) < 0) {
    return false;
  }
  bool ok = BCryptHash(alg, nullptr, 0, reinterpret_cast<PUCHAR>(data.data()),
                       static_cast<ULONG>(data.size()), out.data(),
                       static_cast<ULONG>(out.size())) >= 0;
  BCryptCloseAlgorithmProvider(alg, 0);
  return ok;
}

// Returns 0 on success, otherwise the failing HRESULT.
uint32_t Download(const std::string& url, const std::filesystem::path& dest) {
  std::wstring wide_url(url.begin(), url.end());
  // Never satisfy this from the WinINet cache: a stale or partial cached copy
  // would fail verification every launch.
  DeleteUrlCacheEntryW(wide_url.c_str());
  HRESULT hr = URLDownloadToFileW(nullptr, wide_url.c_str(), dest.c_str(), 0, nullptr);
  return FAILED(hr) ? static_cast<uint32_t>(hr) : 0;
}
#endif

}  // namespace

Ac4RegulationResult Ac4EnsureRegulations(const std::filesystem::path& game_root,
                                         const std::filesystem::path& regulation_dir) {
  std::error_code ec;
  if (regulation_dir.empty()) {
    return Result(Ac4RegulationStatus::kSkipped,
                  "No player data folder; regulations not checked.");
  }
  std::filesystem::create_directories(regulation_dir, ec);
  const auto target = regulation_dir / "regulation.bin";
  const std::string installed = ReadVersionTag(target);
  if (installed == kWantedTag) {
    return Result(Ac4RegulationStatus::kAlreadyInstalled,
                  "Regulations 1.00 - 1.60 are already installed.");
  }
  // A leftover file here that is not a regulation archive would be loaded in
  // place of the disc's; remove it so the game can fall back to the disc.
  if (installed.empty()) {
    std::filesystem::remove(target, ec);
  }

  // What the game will use if nothing can be downloaded: an older archive in
  // the player's folder, else the copy on the disc.
  std::string fallback = installed;
  if (fallback.empty() && !game_root.empty()) {
    fallback = ReadVersionTag(game_root / "param" / "regulation.bin");
  }
  const std::string have = fallback.empty()
                               ? std::string("No regulation file is installed.")
                               : fmt::format("Only regulation {} is installed.",
                                             PrettyVersion(fallback));

  if (!REXCVAR_GET(ac4_auto_regulations)) {
    return Result(Ac4RegulationStatus::kDisabled,
                  have + "\nAutomatic download is turned off (ac4_auto_regulations).");
  }

#ifdef _WIN32
  REXLOG_INFO("[ac4] regulations: {} Downloading the complete archive.", have);
  auto temp = target;
  temp += ".download";
  std::filesystem::remove(temp, ec);

  if (uint32_t hr = Download(REXCVAR_GET(ac4_regulations_url), temp)) {
    std::filesystem::remove(temp, ec);
    return Result(Ac4RegulationStatus::kFailed,
                  fmt::format("{}\nCould not download regulations 1.10 - 1.60 (error {:08X}). "
                              "Check your internet connection.",
                              have, hr));
  }

  std::array<uint8_t, 16> md5{};
  const uintmax_t size = std::filesystem::file_size(temp, ec);
  if (ec || size != kExpectedSize || !Md5OfFile(temp, md5) || md5 != kExpectedMd5 ||
      ReadVersionTag(temp) != kWantedTag) {
    std::filesystem::remove(temp, ec);
    return Result(Ac4RegulationStatus::kFailed,
                  have + "\nThe downloaded regulation file failed verification and was discarded.");
  }

  std::filesystem::rename(temp, target, ec);
  if (ec) {
    // rename cannot replace an existing file on some filesystems.
    std::filesystem::copy_file(temp, target, std::filesystem::copy_options::overwrite_existing,
                               ec);
    std::error_code ignore;
    std::filesystem::remove(temp, ignore);
  }
  if (ec) {
    return Result(Ac4RegulationStatus::kFailed,
                  have + "\nCould not install the downloaded regulation file: " + ec.message());
  }
  return Result(Ac4RegulationStatus::kInstalled,
                "Downloaded and installed regulations 1.00 - 1.60.");
#else
  return Result(Ac4RegulationStatus::kDisabled,
                have + "\nAutomatic download is only available on Windows.");
#endif
}