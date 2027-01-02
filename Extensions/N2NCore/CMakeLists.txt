cmake_minimum_required(VERSION 3.21)
project(N2NCore VERSION 0.4.0 LANGUAGES CXX)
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
  GIT_SUBMODULES ""
  GIT_TAG 61cc0d4ada1e4d8438186ed8ba5e5f9d72b148b9)
FetchContent_MakeAvailable(reaper_sdk)
FetchContent_Declare(wdl
  GIT_REPOSITORY https://github.com/justinfrankel/WDL.git
  GIT_SUBMODULES ""
  GIT_TAG 7e9c721bfc2a0bd0a439f9dac60bdd2c66612b41)
FetchContent_MakeAvailable(wdl)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS harmony/glyphs.zip)
file(ARCHIVE_EXTRACT INPUT "${CMAKE_CURRENT_SOURCE_DIR}/harmony/glyphs.zip"
     DESTINATION "${CMAKE_CURRENT_BINARY_DIR}/glyphs")
function(harmony_target target)
  target_include_directories(${target} PRIVATE "${reaper_sdk_SOURCE_DIR}/sdk" "${wdl_SOURCE_DIR}/WDL" "${CMAKE_CURRENT_BINARY_DIR}/glyphs")
  if(WIN32)
    target_compile_definitions(${target} PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN _CRT_SECURE_NO_WARNINGS)
    target_compile_options(${target} PRIVATE /utf-8)
  endif()
endfunction()
add_library(n2n_core MODULE src/n2n_core.cpp harmony/ruler.cpp)
harmony_target(n2n_core)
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
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_drum_sync.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/N2N_API.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_edit.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_project_editor.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_project_state.lua"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/Notes2Numbers/numbers2notes_colors.lua"
  DESTINATION ReplacementScripts/Notes2Numbers)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/N2N SoundGrid - Load Directory.lua" DESTINATION ReplacementScripts)
install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../../Scripts/N2N Factory Actions" DESTINATION ReplacementScripts)
install(FILES README.md "${CMAKE_CURRENT_SOURCE_DIR}/../../docs/N2N_API.md" DESTINATION .)

install(FILES tests/N2N_RC_Check.lua tests/N2N_Core_Smoke_Test.lua tests/N2N_Registry_V2_Test.lua DESTINATION Tests)

# Matched development sequencers. Resource files come from the base installation.
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Arp.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Drum Arranger.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Step.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Cell FX.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N SoundGrid.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Mix Meter.jsfx"
  DESTINATION ReplacementEffects)

install(FILES harmony/DejaVu-LICENSE.txt DESTINATION .)
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2N Ruler Control.jsfx"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../Effects/N2NRulerDisplay.jsfx"
  DESTINATION ReplacementEffects)
include(CTest)
if(BUILD_TESTING)
  add_executable(n2n_harmony_test harmony/test_ruler.cpp)
  harmony_target(n2n_harmony_test)
  foreach(f fixture rhythm meter nested)
    configure_file(harmony/${f}.txt ${f}.txt COPYONLY)
  endforeach()
  add_test(NAME harmony COMMAND n2n_harmony_test)
  add_executable(n2n_foundation_test tests/foundation_test.cpp)
  add_test(NAME foundation COMMAND n2n_foundation_test)
  set(N2N_EEL_DIR "" CACHE PATH "Optional WDL/eel2 checkout for JSFX slot tests")
  if(N2N_EEL_DIR)
    enable_language(C)
    add_executable(n2n_slot_test tests/slot_eel.cpp)
    foreach(part caltab cfunc compiler eval lextab ram yylex)
      target_sources(n2n_slot_test PRIVATE "${N2N_EEL_DIR}/nseel-${part}.c")
    endforeach()
    target_include_directories(n2n_slot_test PRIVATE "${N2N_EEL_DIR}")
    target_compile_definitions(n2n_slot_test PRIVATE EEL_TARGET_PORTABLE)
    add_test(NAME sequencer_slots COMMAND n2n_slot_test
      "Effects/N2N Arp.jsfx" "Effects/N2N Drum Arranger.jsfx" "Effects/N2N Step.jsfx"
      WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../..")
  endif()
endif()
if(BUILD_TESTING AND WIN32)
  add_executable(n2n_host_test tests/host_win.cpp)
  target_include_directories(n2n_host_test PRIVATE "${reaper_sdk_SOURCE_DIR}/sdk")
  target_link_libraries(n2n_host_test PRIVATE user32)
  add_test(NAME windows_host COMMAND n2n_host_test $<TARGET_FILE:n2n_core> "${CMAKE_CURRENT_SOURCE_DIR}/../..")
  add_test(NAME native_boost COMMAND n2n_host_test $<TARGET_FILE:n2n_core> "${CMAKE_CURRENT_SOURCE_DIR}/../.." --native)
  add_test(NAME windows_limited COMMAND n2n_host_test $<TARGET_FILE:n2n_core> "${CMAKE_CURRENT_SOURCE_DIR}/../.." --limited)
endif()
