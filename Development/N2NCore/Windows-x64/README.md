# Numbers2Notes Core · Windows x64 development build

December 21, 2026 development build with the Topline launcher and direct drum preset changes. This unsigned DLL is separate from the ReaPack release. It matches the creator's installed Windows build.

- [reaper_n2n_core.dll](reaper_n2n_core.dll) · 304,128 bytes
- Core report: `0.2.0 + foundation (development, slots v2, actions)`
- SHA-256: `8e13e3902dd9db9a165c676c766b2a7d596fcd5aed4e68548a0d8f1d769a2f41`
- [Matching source and build instructions](../../../Extensions/N2NCore)

CMake Release build with MSVC x64. The accompanying scripts use the installed VST3 preference. The parent commit preserves uninstalled VST2 and timing diagnostics. The full and reduced simulated hosts passed. See [draft verification](../../../docs/PHASE2.md). Use a disposable REAPER x64 profile for live tests. Close that instance, back up the previous DLL outside UserPlugins, place one copy in the profile's UserPlugins directory and restart. Check the Core report before opening copies of projects. Restore the previous DLL with REAPER closed if needed.

Keep the Lua scripts and effects matched to development. Do not use this Windows binary on macOS. Replace this snapshot and its checksum together when the native source changes.
