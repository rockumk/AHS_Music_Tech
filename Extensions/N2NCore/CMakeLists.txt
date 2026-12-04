cmake_minimum_required(VERSION 3.21)
project(N2NCore VERSION 0.2.0 LANGUAGES CXX)
if(NOT WIN32 AND NOT APPLE)
  message(FATAL_ERROR "Stage 1 targets Windows x64 and macOS only")
endif()
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
include(FetchContent)
# Use the official permissively licensed SDK, not ReaPack's LGPL source.
FetchContent_Declare(reaper_sdk
  GIT_REPOSITORY https://github.com/justinfrankel/reaper-sdk.git
  GIT_TAG 61cc0d4ada1e4d8438186ed8ba5e5f9d72b148b9)
FetchContent_MakeAvailable(reaper_sdk)
add_library(n2n_core MODULE src/n2n_core.cpp)
target_include_directories(n2n_core PRIVATE "${reaper_sdk_SOURCE_DIR}/sdk")
set_target_properties(n2n_core PROPERTIES PREFIX "reaper_" OUTPUT_NAME "n2n_core")
if(WIN32)
  if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "Use a 64-bit MSVC generator for REAPER x64")
  endif()
  target_compile_definitions(n2n_core PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN)
  target_compile_options(n2n_core PRIVATE /utf-8 /W4)
  target_link_libraries(n2n_core PRIVATE user32 comctl32)
elseif(APPLE)
  enable_language(OBJCXX)
  FetchContent_Declare(wdl
    GIT_REPOSITORY https://github.com/justinfrankel/WDL.git
    GIT_TAG 7e9c721bfc2a0bd0a439f9dac60bdd2c66612b41)
  FetchContent_MakeAvailable(wdl)
  # The SDK includes ../WDL/swell/swell.h. Match its expected layout.
  if(NOT EXISTS "${reaper_sdk_SOURCE_DIR}/WDL/swell/swell.h")
    file(CREATE_LINK "${wdl_SOURCE_DIR}/WDL" "${reaper_sdk_SOURCE_DIR}/WDL" SYMBOLIC)
  endif()
  target_sources(n2n_core PRIVATE "${wdl_SOURCE_DIR}/WDL/swell/swell-modstub.mm")
  target_compile_definitions(n2n_core PRIVATE SWELL_PROVIDED_BY_APP)
  target_link_libraries(n2n_core PRIVATE "-framework Cocoa")
  set_target_properties(n2n_core PROPERTIES SUFFIX ".dylib")
endif()
install(TARGETS n2n_core LIBRARY DESTINATION UserPlugins RUNTIME DESTINATION UserPlugins)
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/Numbers2Notes.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_gmem.lua"
  DESTINATION ReplacementScripts/Notes2Numbers)
install(FILES README.md DESTINATION .)

install(FILES tests/N2N_Core_Smoke_Test.lua DESTINATION Tests)

# Stage 2B matched JSFX; replace only these effects, not their presets or data.
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Arp.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Drum Arranger.jsfx"
  DESTINATION ReplacementEffects)
