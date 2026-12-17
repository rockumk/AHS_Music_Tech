# Numbers2Notes Core · Windows x64 development build

Archived 16 December 2026 for development and recovery. This unsigned DLL is separate from the ReaPack release. It matches the creator's installed Windows build.

- [reaper_n2n_core.dll](reaper_n2n_core.dll) · 177,152 bytes
- Core report: `0.2.0 + foundation (development, slots v2, actions)`
- SHA-256: `d036c6d3d502e8414ef57744989ce70029843dfef76316c2d9e36a8ca821bdc2`
- [Matching source and build instructions](https://github.com/rockumk/AHS_Music_Tech/tree/f491d596efd643b1fff974734d2d9b4bbee4f606/Extensions/N2NCore)

The Windows Release CTest suite passed all four tests, including full and reduced simulated hosts. Use a disposable REAPER x64 profile for live tests. Close that instance, back up the previous DLL outside UserPlugins, place one copy in the profile's UserPlugins directory and restart. Check the Core report before opening copies of projects. Restore the previous DLL with REAPER closed if needed.

Keep the Lua scripts and effects matched to development. Do not use this Windows binary on macOS. Replace this snapshot and its checksum together when the native source changes.
