# ac4 - ReXGlue Recompiled Project
#
# SDK boilerplate lives in generated/rexglue.cmake.

cmake_minimum_required(VERSION 3.25)

# The port's version lives in the VERSION file at the repository root.
file(STRINGS "${CMAKE_CURRENT_LIST_DIR}/../VERSION" AC4_RECOMP_VERSION LIMIT_COUNT 1)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
             "${CMAKE_CURRENT_LIST_DIR}/../VERSION")

# CMake wants digits only; a letter suffix (0.4.98a) stays in the version string the game shows.
string(REGEX MATCH "^[0-9]+[.][0-9]+[.][0-9]+" AC4_CMAKE_VERSION "${AC4_RECOMP_VERSION}")
project(ac4 VERSION ${AC4_CMAKE_VERSION} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

include(generated/rexglue.cmake)

# Sources
set(AC4_SOURCES
    src/main.cpp
    src/ac4_hooks.cpp
    src/ac4_keyboard.cpp
    src/ac4_regulations.cpp
    src/ac4_controllers.cpp
    src/ac4_control_menu.cpp
    src/ac4_crashlog.cpp
    src/ac4_keys_menu.cpp
    src/ac4_match_watch.cpp
    src/ac4_menu_patch.cpp
    src/ac4_mouse_look.cpp
    src/ac4_mouse_menu.cpp
    src/ac4_test_input.cpp
    src/ac4_test_pad.cpp
    src/ac4_net_checks.cpp
    src/ac4_netlog.cpp
    src/ac4_online.cpp
    src/ac4_perf_overlay.cpp
    src/ac4_frameprof.cpp
    src/ac4_profiles.cpp
    src/ac4_relaunch.cpp
    src/ac4_video_menu.cpp
    src/ac4_userdata.cpp
    src/server_http.cpp
    src/tunnel.cpp
    src/tunnel_core.cpp
    src/match_crypto.cpp
    src/match_watch.cpp
    src/relay_core.cpp
)

if(WIN32)
    add_executable(ac4 WIN32 ${AC4_SOURCES})
else()
    add_executable(ac4 ${AC4_SOURCES})
endif()

rexglue_setup_target(ac4 GPU_PLUGINS xenos)

target_compile_definitions(ac4 PRIVATE AC4_RECOMP_VERSION="${AC4_RECOMP_VERSION}")

# Testing: a copy that damages what other players send it (src/ac4_net_fuzz.cpp), or cheats (src/ac4_cheat_test.cpp). Not for playing.
option(AC4_NET_FUZZ "Build the test of the game's network code in" OFF)
if(AC4_NET_FUZZ)
    target_sources(ac4 PRIVATE src/ac4_net_fuzz.cpp src/ac4_cheat_test.cpp)
    set_property(SOURCE src/ac4_net_checks.cpp src/ac4_match_watch.cpp APPEND PROPERTY COMPILE_DEFINITIONS AC4_NET_FUZZ)
endif()

if(WIN32)
    # Regulation bootstrap: WinINet download and the CNG MD5 provider.
    # Player data folder: the Saved Games known folder.
    target_link_libraries(ac4 PRIVATE wininet winhttp crypt32 bcrypt shell32 ole32 ws2_32)
endif()
