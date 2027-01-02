# N2N Core 0.4.0-rc.3

The native source for Windows x64 and universal macOS lives in `Extensions/N2NCore`. It includes the Harmony ruler, Retry and Cancel Take, Boost ownership, and the native interfaces used by the Lua chart editor. The matching Lua client is `Scripts/Notes2Numbers/N2N_API.lua` version 0.3.0. See `docs/N2N_API.md` in the repository for API usage.

## Native Boost

Core drives parameter 14 on N2N Mix Meter 0.2.5 directly. The meter consumes a -9 or -15 dB command, or +1 to release, and returns the command parameter to zero. The displayed Boost trim follows the smoothed audio gain. Mix Gain and all previous parameter numbers are unchanged. Neither the mixer nor the chart window is required. The existing analysis bus is used only for mix analysis.

Core follows ordinary sends and enabled folder routing in each direction from the selected track. It skips that entire signal path and addresses one enabled, compatible meter per remaining track, anywhere in the normal chain. It does not traverse FX containers. The status reports parameter commands, not audio measurements. Stop clears attenuation while retaining a manual selection for the next play. Recording, rendering and project changes release Boost. The JSFX also clears its runtime trim on state recall and suspends it during mix analysis.

Topline uses N2N_BoostStrong(bool) and N2N_BoostStatus(). Shared memory is used only for sequencer button requests. In the ecosystem bus, 8334100 through 8334107 hold a focused request and 8334108 carries the Core heartbeat. Managed legacy tickets remain supported. Deploy this Core and the updated meter together.

## Build from the repository root

Use CMake 3.21 or later, Git, and a C++17 toolchain. CMake fetches pinned REAPER SDK and WDL revisions. Keep the directory structure intact so the install step can find the current scripts, effects and documentation.

### Windows x64

Run in a Visual Studio 2022 developer shell with the C++ workload.

```powershell
cmake -S Extensions/N2NCore -B build/n2n-core -G "Visual Studio 17 2022" -A x64
cmake --build build/n2n-core --config Release --parallel
ctest --test-dir build/n2n-core -C Release --output-on-failure
cmake --install build/n2n-core --config Release --prefix stage
```

The test extension is `stage/UserPlugins/reaper_n2n_core.dll`.

### macOS

With Xcode Command Line Tools and CMake installed, run `bash mac/build.sh`. The script builds arm64 and x86_64 for macOS 11 or later, runs CTest, verifies both entry points, and ad hoc signs the extension. The ZIP in `out/` contains `UserPlugins/reaper_n2n_core.dylib`. Developer ID signing and notarization are separate release steps.

### Verification and distribution

- Run `lua5.4 tests/chart_edit.lua` from the repository root for chart editing tests. The Mac script runs these when Lua 5.4 is available.
- For live testing, close REAPER and back up a test profile with the current Numbers2Notes package installed. Replace only the Core binary in its UserPlugins directory. Restart REAPER and run `Extensions/N2NCore/tests/N2N_RC_Check.lua` via Actions. Restore the backup to roll back.
- The existing **N2N Core with Harmony** GitHub Actions workflow can also be dispatched manually on master.
- Building leaves the published files in `Extensions/N2NCore/releases/` unchanged. A new release requires separately publishing the binaries and updating the package references in Numbers2Notes.lua. Files under `Development/N2NCore` are historical snapshots.

## Earlier development notes

The following material describes earlier milestones. Use the build and installation steps above for 0.4.0-rc.3.

## 0.3.0-dev.2 · Harmony integration on LastDayOf26

Use an isolated REAPER profile and a copy of your project. Quit REAPER. Back up the old Core and move every standalone reaper_n2nruler plug-in outside UserPlugins. Install one matching Core in UserPlugins and both supplied controller files under Effects. New tracks use N2N Ruler Control.jsfx. Keep N2NRulerDisplay.jsfx at its original relative path for existing projects. Keep the branch's Numbers2Notes scripts installed together. Restart REAPER and check Core diagnostics for "Harmony ruler: built-in". To revert, quit and restore both old plug-ins together.

Core skips the built-in source if the old plug-in is at the standard location or its API is already registered. Never load a renamed standalone copy alongside Core. Keep the old project backed up until Harmony is visible. This is a development build. Mac CI uses an ad hoc signature, without Apple notarization.

The original 0.18 renderer, fixtures and fonts come from N2N-Meter-0.18-arm64.zip. The later color controls were reconstructed from the Lua protocol. Build V1–V3, Colors V1/V2, N2NRULERDEMO, CHART/ROW/PREF/RHY/MTR, the display JSFX and the existing action IDs remain compatible. The Lua palette overrides the fallback colors. Preview changes stay in memory. CMake unpacks the DejaVu glyph table from harmony/glyphs.zip. Optional regeneration uses font.py with Pillow and DejaVu fonts and make_symbols.cjs with sharp from the harmony folder. Include DejaVu-LICENSE.txt with the build.

Windows x64 Release checks with MSVC and the pinned SDK/WDL covered saved charts, tempo edits, meter, clipping, three color styles, the normal and reduced host, duplicate provider detection and unload. The default local debug compiler probe hit C1902. Configuring with CMAKE_TRY_COMPILE_CONFIGURATION=Release succeeded. Live REAPER checks remain for reopening existing charts, F7/F8, project switching, the embedded panel, Topline, mixed meter and rollback on both platforms.

## Earlier builds

Production 0.2.0 is distributed with Numbers2Notes for both Mac architectures. [Release provenance](https://github.com/rockumk/AHS_Music_Tech/releases/tag/n2n-core-v0.2.0). Windows packaging remains planned. The historical Stage 2A test overlay is not a complete installation.

Core registers actions and manages the Lua hub. It does not own the chart, generate harmony, assign IDs or write JSFX memory. The production hub uses its Lua inventory to retain Step. See [architecture](../../docs/ARCHITECTURE.md), [API and wire formats](../../docs/GMEM_PROTOCOL.md) and [platform build instructions](../../docs/BUILD_AND_RELEASE.md#build-and-installation).

## Phase 1 development branch

The lifecycle menu now applies enabled states by position after matching command IDs at display time. Diagnostics show callback, match and failure counts, session identity, inventory timing and slot conflicts. Windows retains the native popup hook. macOS behavior needs verification. Registry V2 adds optional component discovery and session tracking. Step discovery needs no new type, shortcut or gmem range. V1 remains available.

After building, run `ctest --test-dir build/n2n-core -C Release --output-on-failure` from the repository root. The portable foundation test checks session and descriptor logic. Windows also loads the actual DLL into a simulated host with full and reduced APIs. No profile required.

Inside the disposable host run [the registry comparison](tests/N2N_Registry_V2_Test.lua) with Arp, Drum Arranger and Step on separate tracks. Check each PASS or SKIP. Repeat after reordering, renaming, duplicating, deleting, undoing and switching A → B → A. Compare session and activation numbers. Reopen a copy in the same tab to verify rotation. Check Diagnostics before forcing a scan to assess idle caching. Test menus while stopped, starting, headless, visible and quitting. A zero callback count after opening Extensions is useful evidence if menu states fail.

## Numbers2Notes menus (development)

Open Extensions → Numbers2Notes. The five opening commands stay first, followed by populated factory groups, personal groups, Key Commands and lifecycle utilities. Empty folders and divisions disappear in ordinary use. Hold Shift while opening Numbers2Notes to reveal **+ Add Action...**, **+ Add Folder...** and **Refresh Actions**. Reopen without Shift to hide them. The old Customize identifier is reserved and has no toggle. Refresh remains assignable as N2NCORERefreshActions.

Paths relative to the REAPER resource directory

- Personal writes go under `Scripts/Numbers2Notes/N2N User Menu Addons`, outside the package. The first addition creates the needed folders. Root additions go to `Top Level`. Nested additions use the corresponding personal folder.
- Optional factory additions live under `Scripts/AHS_Music_Tech/Numbers2Notes/N2N Factory Menu Addons`. Factory folders never offer editing. Package staging retains the existing sample location until distribution is coordinated.
- Core also reads `Scripts/N2N Actions` and `Scripts/AHS_Music_Tech/Scripts/N2N Factory Actions` as personal and factory top-level content respectively. Nothing is copied or moved. An addition to a legacy personal submenu creates its counterpart in the new tree. Existing bindings keep their original file paths.

Both roots support **Top Level** and **Divisions**. Each immediate folder in Divisions becomes a flat group. Files directly in Divisions are ignored. Create division directories in the filesystem and refresh. Shift → Edit Divisions targets an existing personal division. Deeper folders become submenus. Folders precede commands, sorted by ASCII-folded names with original spelling as a tie breaker. Keep visible prefixes. No menu.txt syntax is interpreted.

Choose a Main action and title to create a .n2naction link. Trusted Lua files and existing links work without a picker. Only selecting a command runs it. Same-title entries get a distinguishing suffix. Exact same-name copies up to 4 MiB in the two top levels appear once, preferring personal content. Menu bindings remain separate. Diagnostics report roots, skipped entries and collisions. Refresh rescans both sections. Scans skip hidden paths, symlinks, Windows junctions and deep nesting. Use ReaPackLab for script installation.

Windows x64 development check at the menu checkpoint following fa410e6. The old host assertions required the removed wrapper. Updated full and reduced API simulations passed alongside foundation and sequencer slot tests. Tested empty and populated layouts, separators, Shift reset, divisions, picker cancellation, invalid and duplicate names, legacy shortcuts, Unicode, mixed links and scripts, stale commands and unrelated menu entries. Live Windows and macOS mouse and keyboard opening, native menu caching and installer behavior still require verification.

## Host acceptance

Use only a spare REAPER profile with the matching released Lua modules and effects. Close that instance before installing the test binary. Confirm exactly one copy. Restore the original profile after testing.

* Start empty. Check Extensions → Numbers2Notes → System Status / Diagnostics. Expect a hidden hub when dependencies are present. With missing dependencies ordinary REAPER remains usable.
* Run tests/N2N_Core_Smoke_Test.lua on a disposable project. Manually check Tracks, Mix and Topline and all shortcut dialogs. Opening twice must not create duplicate windows. X hides a managed GUI. Quit stays stopped.
* Test duplicate arranger IDs, bypass, rename, FX reorder, tab switches, close, reopen and undo. Verify no automatic repairs or edits. Confirm normal playback and recording. Compare snapshots with direct track enumeration.
* Run the [full matrix](../../docs/BUILD_AND_RELEASE.md#acceptance-matrix) before release. Record host results separately for Windows, Apple Silicon and Intel macOS.
## Development integration | rendered playback cache

The Windows development build includes a capture-only connection between the Hub render and Core. The Lua render still populates existing GMEM. During that same render a private buffer collects chord and scale data. The Hub submits that buffer with the requested swing and generated form after conductor placement. Core keeps the last accepted snapshot per live project session in memory. Diagnostics reports the active session's revision and cell count. No automatic playback switching or new audio-thread readers are enabled. The groove fields are reserved and zero until a project-owned groove source is connected.

A simulated Windows host loaded the DLL, accepted a frame from the Lua writers, rejected stale, malformed and non-capture requests and passed the existing draft, menu, inventory and unload checks. Lua output matched the previous GMEM behavior for the fixture. Standard Windows profile installation was verified by hash. Native REAPER render verification, production reader binding and macOS integration remain open. No public package or version change.
## Automatic playback cache reconstruction

The standard Windows Hub now attempts to rebuild Core's memory-only cache once per selected project session while stopped and outside rendering. It requires a unique rendered MIDI source and a verified key. It uses the existing song-form scan and the project draft for swing and groove when available. Missing draft values default to zero. A draft can differ from the last render. Ambiguous or unsupported songs are skipped. Re-rendering can still replace the cache. Reconstruction never writes to the JSFX bus or edits the project.

Both installed Lua files were verified by hash. Simulated tests passed for saved MIDI, legacy defaults, reused project pointers, ambiguous items, busy playback and unchanged legacy GMEM output. Live host verification is pending. Use Restart Numbers2Notes with transport stopped if the Hub was running during installation. Check Playback cache in Diagnostics before rendering.
## Development playback banks V1

The Windows development profile now uses N2N_PlaybackV1 for active project bank selection. The Hub handles publication and automatic switching. Arp, Drum Arranger and Step use private instance confirmations and immutable playback data. Their saved pattern fields are unchanged. The ordinary legacy path remains available without a live binding. Project capture is in memory and requires a recognizable rendered project.

Switching defaults to automatic. The Hub Playback menu can ask first or turn off the three-second notification. Foreground tab selection alone does not stop another playing song. The native command hook handles 1007, 40044 and 40073 for a confirmed destination. Starts that bypass it are observed by the Hub, so transport may move briefly. The switch only stops a playing owner, never a recording or paused owner. Core refuses exchanges with active managed transports.

The Windows simulated host ran the compiled extension with the Lua service through A/B/A, recording and stale request checks. EEL tested the common bank reader with both pages and heartbeat fallback. All six previous files were backed up. Seven installed files passed hash checks. Rollback was tested on a profile replica. Full REAPER playback, switch notification appearance, optional confirmation and Mac behavior remain to be verified.

### Drum map synchronization

The native Core timer checks the active project's cached Drum Arranger slots every 500 ms. It validates track and FX GUIDs, unique slot and the formatted map, tracks pending changes per project session, and waits for a stable map for 500 ms. For one enabled, online local instrument matching a conventional family and preset name, Core calls TrackFX_SetPreset directly. A failed preset lookup queues the existing notice without retrying through Lua. Custom associations, ambiguous matches, routed instruments and replacements use the private numbers2notes_drum_sync.lua action. This synchronous worker shares instrument matching with Setup. Instrument replacement waits for stop. Core allows at least 1.5 seconds after the previous application returns before applying another preset.

Windows Release CTest passed all four tests, including 100 simulated native switches without a worker launch, a slow load, selection cancellation and missing preset handling. The first direct build crashed in MONSTER Drums v3 after the preset call returned, with the Core return address at the explicit Undo_EndBlock2 call. The revised direct path marks the project dirty without requesting a separate FX undo snapshot. Replacement undo is unchanged. Repeated simulated switches passed without undo blocks. Live verification is pending. It does not run an editor loop. Install the Core and scripts as a set. The session-only N2N_CORE_DRUM_V1 section carries dispatch, setup requests, transfer holds and exception notices. Existing map baselines and the Launchpad heartbeat remain compatible.

A playing or paused project can change kits on a matching enabled instrument, including a unique MIDI destination. Insertion, activation and replacement wait for full stop. Selecting another map supersedes queued work. Initial discovery respects the current patch unless a saved map differs or Setup explicitly requested synchronization. Only manual exception dialogs require the hub.

Windows x64 simulated host tests cover timing, baseline, cancellation, pause, stop, and project changes. The Lua worker test covers MONSTER Drums, Drum8, Drumtastic, a rejected preset, stale FX and retaining the previous instrument. Test audible changes and the host action dispatch in REAPER. macOS is untested.

### Track review

Core observes registry generations using per-session track GUIDs. Only newly seen copies of 16, 17 and 20 receiver rows can be offered a MIDI connection to the unique 17_0 source. Existing sends, including muted sends, are respected. F7 stamps each new track with its own owner GUID. On older tracks a matching role, name and FX chain provide evidence for duplication. A copied arranger with a shared slot produces a warning. JSFX retains slot ownership. No automatic manual ID reassignment is attempted.

Core queues prompts and applies accepted MIDI-only routing when stopped. The N2N_CORE_TRACK_REVIEW_V1 mailbox is session-only. Preferences can reopen appearance review and clear the project's remembered duplicate choice. The editor matches tagged legacy defaults against the configured palette, validates the preview before applying, and groups the changes into one undo action. Ask Later defers until the next project session. Save the project to persist choices.

Windows simulated host tests cover connection, existing sends, deletion, exclusions and remembered opt-out. Lua fixtures cover customized names and colors, stable bindings, unrelated tracks and stale projects. Confirm actual duplication, modal focus, routing and undo in REAPER. Mac remains untested.

### N2N Topline Open

New type 41 tracks get this window-only JSFX first in their configured chain. Core recognizes a focused floating or chain FX on a Topline track, closes its window, and sends the existing track GUID request to the managed hub. It ignores take FX, input FX, containers and stale focus. No gmem allocation is needed. Older projects can add the JSFX manually. Mix uses the launcher when available and keeps its direct region navigation.

Windows Release CTest passed all four tests including simulated focus. All 21 Lua suites passed. Verify the first FX, TCP focus, repeat launches and section navigation in REAPER.
