# Numbers2Notes Core · Windows x64 development build

Phase 2 draft-storage development build for Windows. This unsigned DLL is separate from the ReaPack release. It matches the creator's installed Windows build.

- [reaper_n2n_core.dll](reaper_n2n_core.dll) · 189,440 bytes
- Core report: `0.2.0 + foundation (development, slots v2, actions)`
- SHA-256: `c246e1e534211cd42da5eaf32baa4d8dabe2d210de0199b2f2cafab176c6545a`
- [Matching source and build instructions](../../../Extensions/N2NCore)

MSVC x64 direct build. The full and reduced simulated hosts passed. See [draft verification](../../../docs/PHASE2.md). Use a disposable REAPER x64 profile for live tests. Close that instance, back up the previous DLL outside UserPlugins, place one copy in the profile's UserPlugins directory and restart. Check the Core report before opening copies of projects. Restore the previous DLL with REAPER closed if needed.

Keep the Lua scripts and effects matched to development. Do not use this Windows binary on macOS. Replace this snapshot and its checksum together when the native source changes.
