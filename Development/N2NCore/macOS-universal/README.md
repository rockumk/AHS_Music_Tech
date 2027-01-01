# N2N Core 0.4.0-rc.1 — universal macOS development build

Supports Apple Silicon (arm64) and Intel (x86_64), targeting macOS 11 or later. Built locally from the supplied N2N-Core-0.4.0-rc.1 source handoff, not from the older native source currently on master.

- [Development overlay ZIP](N2N-Core-0.4.0-rc.1-mac-universal.zip)
- [ZIP SHA-256](N2N-Core-0.4.0-rc.1-mac-universal.zip.sha256)
- ZIP SHA-256: `a2e3b2ef452211a10d238af2e9256f463904bb5d0d8d89552e844e96540c4992`
- dylib SHA-256: `e32877b26317c9ab0e22832f409e60ca7ca252b516bc0509c4c5af5b44a8da54`

Both architecture slices and their ReaperPluginEntry exports were verified. Harmony and foundation CTest tests passed on the Apple Silicon host. Lua 5.4 tests were not run. Live REAPER loading, playback and Intel execution remain unverified.

**Signature: ad hoc only. This RC is not Developer ID signed or Apple notarized.** macOS may refuse to load downloaded code. This is not a no-warning replacement for the historical signed/notarized Core 0.2.0 release, which remains available. Do not disable Gatekeeper or other system security protections.

## ReaPack installation

Use the existing AHS_Music_Tech subscription and update Numbers2Notes and your installed N2N effects together. Native Core remains owned by the Numbers2Notes script package, with the same UserPlugins/reaper_n2n_core.dylib target for Intel and Apple Silicon. Quit and restart REAPER after synchronizing. Remove any standalone old ruler plug-in from UserPlugins before using Core's integrated ruler; keep backups outside UserPlugins. Test using a separate profile and copies of projects first.

## Manual overlay

The ZIP is **not a complete installation**. Start with the existing Numbers2Notes 2.0.45 installation and dependencies in a disposable profile. With REAPER closed, merge ReplacementScripts and ReplacementEffects into their existing AHS_Music_Tech script/effect directories; do not replace entire directories. Copy UserPlugins/reaper_n2n_core.dylib into that profile's UserPlugins. Keep one Core binary only. Restart and run the included RC check. Restore your backup with REAPER closed to roll back.

The published Windows Core binary is unchanged; the new Core 0.4 public API is not available on that older Windows binary. No self-hosted runner is required for these downloads.
