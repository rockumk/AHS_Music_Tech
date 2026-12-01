# @noindex
cmake_minimum_required(VERSION 3.14)
project(N2NMixStageSmoke LANGUAGES C CXX ASM)
set(YSFX_PLUGIN OFF CACHE BOOL "" FORCE)
set(YSFX_GFX ON CACHE BOOL "" FORCE)
set(YSFX_TOOLS OFF CACHE BOOL "" FORCE)
set(YSFX_TESTS OFF CACHE BOOL "" FORCE)
# The pinned upstream checksum script assumes it is the root CMake project.
# Its source is pinned by SHA; use the portable EEL2 engine in this test harness.
set(YSFX_PORTABLE ON CACHE BOOL "" FORCE)
set(YSFX_SKIP_CHECKSUM ON CACHE BOOL "" FORCE)
add_subdirectory("${YSFX_SOURCE_DIR}" ysfx)
add_executable(mix_stage_smoke smoke.cpp)
target_link_libraries(mix_stage_smoke PRIVATE ysfx::ysfx)
target_compile_features(mix_stage_smoke PRIVATE cxx_std_17)
