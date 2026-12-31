# Numbers2Notes | Build, distribution and verification
[Decision brief](ROADMAP.md) · [Architecture](ARCHITECTURE.md) · [Protocol reference](GMEM_PROTOCOL.md)

## LastDayOf26 packaging review, 31 December 2026

Numbers2Notes 2.0.43 bundles the playback service under `@provides`. Internal modules keep `@noindex`. Their own versions help identify installed copies. Bump the parent package when shipping module changes. N2N Drum System 2.2.1 still requires the separately installed MapDrumsToLaunchpad.lua. The SoundGrid loader is an experimental companion matching 1.1.0-dev.1.

The Harmony builder and compact Spectrum layout supersede the one-off installer, comparison and Spectrum test scripts. Keep the Harmony Colors utility for manual adjustments.

Windows and repository checks covered the saved SoundGrid archive, all 19 local entries in Numbers2Notes' package manifest and references to retired scripts. The previous manifest omitted the playback module. The prior GitHub check also flagged the unversioned Topline Open JSFX and nine test files. The launcher now has a version and the test directory is excluded from ReaPack discovery. Before release, test a clean ReaPack installation and an upgrade in isolated REAPER profiles on Windows and macOS. Check playback with and without Core, the drum mapper and SoundGrid directory loading. This branch does not publish a new index.

## Phase 1 consolidation

16 December 2026 · Development 08811a6 plus production 37a5a53. Help and the index follow production. All three JSFX declare copy/paste/clear in @init and retain development slot and click behavior. The @serialize bodies match pre-merge development. No new native features were introduced.

Windows checks passed using the existing Release build and Lua 5.4.8. Four CTest cases covered foundation, extracted sequencer EEL, full and limited simulated Windows hosts. Five Lua fixtures covered the updated HISTORY browser including search and save failures, Topline zoom, key rendering, slot cleanup and Arp/Drum pattern-set transfers. The old HISTORY mock could not draw the new browser and was updated to select rows. Syntax checks covered the hub, Help, gmem and Topline.

**Live checks pending.** On Windows and Apple Silicon, plus Intel Mac where supported, use disposable older and new projects. Check all three effects compile, copy/paste/clear, saved patterns after reopening, single and full transfers including Step, duplicate/delete/undo, tab changes and 500 ms section double-clicks. Verify HISTORY previews leave the draft intact, cancellation preserves it and confirmed loads restore it. Check F Relative and Absolute with Topline and both grids. Toggle Z on a narrow note and verify full-height center movement only when wide. Avoid Full Recompile. Record host and build versions, results and failures. Do not infer live success from fixtures.

## Checkpoint · 14 December 2026

[Production 8a31929](https://github.com/rockumk/AHS_Music_Tech/commit/8a3192941364502d22d8a8aae24d1d1d78aefad9) includes [HISTORY and Topline 6.2](https://github.com/rockumk/AHS_Music_Tech/commit/af9085cac7bddfffbc93301d830ddd87ec77369c). ReaPack [indexed 2.0.23 and 6.2](https://github.com/rockumk/AHS_Music_Tech/commit/a8fb469efd64a6a60e72b21e7dc3725b797ec86b). The release validation initially treated two Lua tests as packages. Adding `-- @noindex` fixed it. Both [check](https://github.com/rockumk/AHS_Music_Tech/actions/runs/49411864068) and [deploy](https://github.com/rockumk/AHS_Music_Tech/actions/runs/49411863293) passed at 8a31929. The older failure below is historical. Preserve the exclusion on future Lua fixtures.

The [handoff table](HANDOFF.md#three-different-states) records different production and local versions. The local 2.0.23 includes a key fix absent from the public blob. Never publish by copying the entire development tree over current master.

**Sequencer integration on Windows.** Git transport failed DNS resolution. The GitHub connector supplied the three effects from 8a31929. Verified Git blob hashes and merged against f2f9cef and development 50dd848. Both sets of line edits matched before trimming trailing spaces on changed lines. Existing slider declarations and serialization matched after cleanup. Rebuilt n2n_slot_test. All four CTest cases and the Lua chart history, Topline drag, render keys, slot and pattern set tests passed. The EEL fixture covers fractional grid boundaries, pattern menu cancellation, empty clipboard, copy, clear, paste and transpose dispatch. It simulates host services and the transpose target.

On disposable older projects verify the PATTERN popup with both mouse buttons, bar versus whole-pattern actions, drum key spacing, narrow and wide grids, section double-click playback, Arp color and Step scale moves, octave limits, undo and saved patterns after reopening. Test Windows and macOS. Avoid Full Recompile.

**Rechecked on Windows at ddb1592.** The following commands passed from the repository root, using the local Lua 5.4.8 executable and existing x64 Release build. Tests exercise simulated REAPER calls, EEL fixtures and Win32 menus. No fresh build, live REAPER session, Mac run or classroom test is implied.

```text
lua tests/chart_history.lua
lua tests/topline_drag.lua
lua tests/render_keys.lua
ctest --test-dir ../phase1 -C Release --output-on-failure
```

CTest passed foundation, sequencer_slots, windows_host and windows_limited. The last Lua test includes the development Topline harmony reader and expanded grid cases. On copies, test HISTORY when saving fails or is canceled, during tab changes, with old chart files and after restart. Check shared note boundaries and zoom across the 20 px threshold. Confirm F Absolute harmony after reopening Topline. Also test headless and visible quick restarts between renders.

## Development updaters on this PC

Personal Windows tools live beside the checkout in `work/dev-update`, outside Git. The helper reads committed files from the local `dev/n2n-core-foundation` ref. It does not fetch GitHub or include uncommitted edits. The scheduled production monitor checks `development.json` first. While present or uncertain, leave installation to the on-demand actions. Do not delete the marker to switch channels casually.

| Action | Scope and operation |
|---|---|
| Quick update and restart Numbers2Notes | Includes Numbers2Notes.lua, direct numbers2notes_*.lua support files and N2N Topline.lua. Only the hub restarts automatically. If Topline is open, save your work and reopen Topline to load changes. Checks syntax on changes, waits for normal hub shutdown and restores visible or headless state. Even a no-change run requests a restart. Save work and run between renders. |
| N2N - Update to development build | Full development plan. Confirm first, save work and close REAPER. A separate helper waits for exit and reports completion. Includes managed scripts, effects, selected data and the Windows DLL. The full preview itself can build and run tests. |

From the chat workspace root, `python -I work/dev-update/update.py --quick --preview` checks hub and Topline files without installing. Omit `--quick` for the full plan. Both use the same lock, manifest, last-check report and verified ZIP backups with rollback. Inspect local differences before changing anything. Preserve personal N2N Actions, local Topline edits, ReaPulsive-8ths, Grid2Mix, chart files, preset libraries and experimental preset state. Skip retired QuickerMixer. Topline is managed by the quick action only. Its first update recognizes the separately verified 6.2 file from 02f9fca. Do not substitute a production sync for this workflow.

**Read-only profile comparison.** The full manifest records b0f6503 and the hub override ec2af01. The change to ddb1592 only annotated Lua tests. Of 217 recorded hashes, 214 matched exactly. The exceptions were the separately updated Topline, the mutable last-chart file and absent QuickerMixer. None calls for overwriting or restoring. Main, gmem, Topline and the sequencers matched development after newline normalization. Both installed updater scripts matched their local sources. UserPlugins/reaper_n2n_core.dll matched the local Release artifact byte for byte. These are on-disk observations only. The two updaters were previously exercised on disposable profiles. Verify live restart behavior separately.

## Phase 1 local verification · December 2026

### Chart and background grid keys

The creator reported that in F, switching MIDI Render Mode to Absolute corrected the absolute letter labels and background grid. The Lua fixture reproduced C labels and C grid notes in Relative mode before the fix. Run `lua tests/render_keys.lua` from the repository root. With Lua 5.4.8 and mocked REAPER calls, both modes passed for grid pitch classes, slash bass and master source in all supported keys, plus F/Bb/C letter spelling in F. In live REAPER, use a disposable copy to check 1 4 5 in F under both modes. Expect F Bb C on the absolute labels, F major on the absolute grid and C major on the relative grid. Live verification of the fix is pending.

### N2N Actions

Windows x64 Release built. The original 15-command test needed updating for Refresh Actions and generated menu commands. All four CTest checks passed after the update. The Win32 simulated host exercises nested samples, folder creation, canceled selection, built-in and named actions, duplicate and invalid names, refresh, missing files, picker shutdown and a missing picker API. Lua 5.4.8 mock checks cover the greeting, untitled project and zero, two and 25 selected tracks. No live REAPER or Mac verification yet.

The creator verified adding scripts and directories with the first Windows menu build. The next Windows build separates factory and personal menus. All four CTest checks passed, including Shift press/release using thread-local keyboard state, Customize checkmarks and nested personal editing with no factory editing controls. Real REAPER modifier timing and Mac behavior still need testing.

Install ReplacementScripts/N2N Factory Actions under the package Scripts folder. Leave the separate personal Scripts/N2N Actions folder untouched. In a disposable profile, run the samples, verify unchanged undo history, add a harmless Main action inside a new folder and reopen the menu. Check persistence on restart, Refresh Actions after external edits, missing extension actions, existing shortcuts and both Mac architectures.

### Registration development build (slots v2)

Local Windows x64 build passed four CTest cases. The simulated host test initially failed because the new diagnostics check refreshed the mocked heartbeat. Explicitly advancing the test clock restored the intended expiry check. The EEL test initially lacked WDL internal declarations and now includes ns-eel-int.h. To repeat, set N2N_EEL_DIR in CMake to WDL/eel2 from WDL revision 7e9c721bfc2a0bd0a439f9dac60bdd2c66612b41. The optional single-threaded VM runs the actual registration and refresh snippets extracted from all three effects with stub host functions. It covers wraparound, conflicting and explicit changes, ownership loss, exhaustion and recovery. Full JSFX execution, real concurrency and audio remain live host tests.

Lua 5.4.8 passed syntax checks for 33 scripts and the pattern-set, Mix and new Extensions/N2NCore/tests/N2N_Slot_Test.lua fixtures. Run the Lua tests from the repository root. The slot test covers 20 cases per sequencer. Compared with e3facb7, the three @serialize blocks, slider declarations and package versions are unchanged.

**Windows live startup baseline, 29e847e.** The creator reported slots v2, a responsive headless hub, 20 tracks, zero duplicate IDs and no cleanup pending or released. Arp slots were 24, 30, 23 and 25 on tracks 11, 12, 13 and 15. Drum used 26 and Step used 27 and 28. All seven IDs matched the pre-restart inventory.

**Windows headless Arp cleanup and reuse passed, 29e847e.** After deletion of the duplicate on track 12, the hub reported one release, last ID 30, zero pending. The project returned to 19 tracks with slots 23–28 intact and zero duplicates. The next duplicate of track 11 (ID 24) appeared on track 12 with ID 1. All six original IDs remained intact and no duplicates were reported. Arp defaults slider 5 to 1 and searches from its initialization value. Diagnostics does not capture that starting value. After deletion of the ID 1 duplicate in the same session, the headless hub reported two releases, last ID 1, zero pending. The original 19 tracks and slots 23–28 remained, with zero duplicates. Duplicating track 11 again in the same session put the new Arp on track 12 with ID 1. All six original IDs remained unchanged and Diagnostics reported zero duplicates. This confirms allocation, deletion, release and reuse for Arp on Windows.

**Windows mixed sequencer duplication and simultaneous cleanup passed, 29e847e.** With the Arp duplicate in slot 1, the creator confirmed that the Drum Arranger and Step duplicates received IDs 2 and 3. The creator confirmed the duplicates retained their patterns. After deleting the three duplicates together, the headless hub reported five cumulative releases (up from two), last ID 3 and zero pending. The original 19 tracks and all six original slot assignments remained intact, with no duplicate IDs.

**Windows undo after release, 29e847e.** Undo restored 22 tracks. Diagnostics showed Arp ID 1 on track 12, Drum Arranger ID 2 on track 17 and Step ID 3 on track 21. All six original IDs remained present. The headless hub reported five cumulative releases, zero pending and no duplicate IDs. The creator confirmed that both instances containing patterns before deletion recovered their patterns on undo (2 of 2). The third had no patterns to restore. The empty instance was not identified by sequencer type.

**Windows controlled Undo/Redo check passed, 29e847e.** The first attempt was inconclusive because inspecting the restored tracks introduced possible intervening undo points. On repeat, the creator deleted the three duplicates together, waited for cleanup, undid the deletion and left REAPER untouched for ten seconds. Edit > Redo still offered Remove tracks. After Redo, session 1 activation 1 returned to 19 tracks with IDs 23–28 in their original positions, zero duplicate IDs and zero pending releases. The headless hub reported 11 cumulative releases, up from 5 across the two deletions. This test found no interference with Redo. The cause of the first result remains unproven.

**Windows basic inactive-tab protection passed, 29e847e.** With the original project still open, the empty tab reported session 2, activation 2, zero tracks and no component slots. The headless hub stayed at 11 cumulative releases with zero pending. On return to session 1, activation 5, all 19 tracks were present. Arp IDs 24, 23 and 25 remained on tracks 11, 12 and 14, Drum 26 on track 15 and Step 27 and 28 on tracks 16 and 18. Releases remained at 11 with zero pending and zero duplicates. This covers one populated and one empty tab.

**Windows Arp pattern set round-trip passed, 29e847e.** The creator reported that the headless Save All Patterns / Load All Patterns test on a duplicate worked. Live single-pattern and full-set save/load checks remain open for both Drum Arranger and Step.

**Intermittent section double-click playback, Windows.** The creator reported intermittent Arp double-click failures with reliable menu playback. Both paths request command 4 with zero preroll for Play. The tested Arp build required two sampled left-button presses on the same label less than 300 ms apart. The test PC's Windows setting is 500 ms. The label excludes the rightmost 23 visible pixels reserved for the lock area, while the menu accepts the entire button. The production baseline has the same timing threshold. Compare centered clicks at different speeds on one known playable section, note any red failure flash and distinguish recognition from request handling. Root cause unconfirmed.

**Section click development update.** Arp (sections and numbered slots), Drum Arranger and Step accept consecutive sampled presses on the same label up to 500 ms apart. This fixed interval matches the test PC. Single-click selection remains immediate. An intervening press elsewhere cancels the pair. Lock, Shift-click and menu targets are unchanged. The EEL2 fixture exercised first-click selection, 400 and 500 ms pairs, a third click, 600 ms separation, target changes, intervening clicks and the recording guard. All four Windows CTest cases passed. The creator confirmed the revised timing feels right on Windows. Individual sequencer coverage was not specified. A release between graphics samples can still be missed.

**Next live checks on disposable project copies**

1. Start the matched development build. In System Status / Diagnostics verify slots v2 and Slot cleanup. With transport stopped, note the original IDs. Duplicate one populated sequencer. Let it run for several seconds before deletion so the hub can observe its registration. Verify patterns and IDs.
2. Delete only the duplicate. Wait at least five seconds with playback stopped. Check that the release count advances and last ID matches. Duplicate the original again and compare patterns and IDs. An earlier free slot may be chosen. Check undo and redo before and after reuse. A restored FX must never take another live owner's ID or pattern.
3. Repeat for Arp, Drum Arranger and Step. Include headless, inactive tabs, bypass, offline, containers, input and take FX, project close/reopen and busy transfers. Check large projects for stalls. Keep the original slot 29 observations below as pre-change evidence.

### Earlier foundation build

**Subsequent live Windows evidence, reported by the creator.** Development Core ran with the GUI open and the managed Lua hub responding. The 19-track project had three Arps, one Drum Arranger and two automatically recognized Step instances (tracks 16 and 18, slots 10 and 13). No duplicate IDs. V1 and V2, slot metadata, load notifications and native popup hook were present. Several menu commands behaved as expected, with 48 lifecycle item matches and zero reported state failures over 12 display callbacks. This is a partial menu check. The project in use during the upgrade appeared healthy. Legacy-project compatibility remains open.

The first launch request occurred 49.291 s after extension entry and the first heartbeat followed 177 ms later. The initial delay is unexplained. The 25 scans totaled 17.128 ms, maximum 0.818 ms. The 75.7 s age describes the snapshot before the forced diagnostic refresh. Next verify transfer behavior and both Mac targets.

**Windows two-tab inventory check passed, creator reports.** Session 6 at activations 7 and 9 retained 19 tracks, Arp slots 23–25, Drum 26 and Step 27–28 on the same tracks. Both scans reported zero duplicates. The other tab at session 7, activation 10 had one track, no component slots and zero duplicates. Diagnostics forces a fresh inventory. These checks cover the active inventory after refresh and identity on return. Background cache timing and editor chart isolation remain untested.

**Windows headless hub and inventory passed, creator report.** Returning to session 6 at activation 11 showed a responsive managed hub with the GUI closed. All 19 tracks and all six sequencer slots (23–28) remained visible in Diagnostics with zero duplicates. After reopening, Diagnostics reported the GUI open and the managed hub responding. Session 6, activation 11, project change count 140, track count and all six slot assignments were unchanged. No duplicate IDs or menu state failures were reported. The creator confirmed that playback continued normally while headless and only one Numbers2Notes window appeared on reopening.

**Windows track reorder passed, creator report.** After swapping adjacent Arp tracks, the refreshed inventory showed slot 24 on track 11 and slot 23 on track 12. Slots 25–28 remained on tracks 14, 15, 16 and 18 respectively. This verifies the displayed slot mapping after refresh.

**Windows duplicate track ID check passed, creator report.** In session 6, activation 11, duplicating track 11 increased the track count from 19 to 20. The original Arp retained slot 24 and the new Arp on track 12 appeared in slot 29. The other five sequencers retained slots 23 and 25–28, moving down one track each. Diagnostics reported zero duplicate IDs. The creator confirmed the duplicate retained its patterns.

**Delete and duplicate again, Windows.** The replacement Arp on track 12 showed slot 30. Slot 29 disappeared from the active inventory. The six original IDs were stable and duplicate count was zero. Arp initialization scans upward from slider 5 for an empty or self-owned claim. A subsequent two-second read-only probe across two open tabs found slot 29 still claimed at 8000029, with a matching Arp key, unchanged heartbeat and no matching top-level track FX. Slots 24 and 30 on tracks 11 and 12 had advancing heartbeats. A second run reproduced all three results. This is strong evidence of a stale claim following deletion. The probe cannot establish how long it persists, exclude all other FX contexts or prove the identity of the original claimant. A search starting at 24 can reach 29 without wrapping, but a different owner cannot take a claimed slot. The probe did not capture the actual starting ID at initialization. Test undo and redo on a disposable copy before enabling cleanup.

**Allocation review.** Arp searches from its requested slot through 512 without wrapping (Effects/N2N Arp.jsfx lines 77–83). Drum and Step check up to 512 slots with wraparound. All three initialization paths can copy slider 5 into my_slot without a successful claim. Test a free lower slot and a full registry separately. No exhaustion or pattern loss was observed in this test. Never clear a slot based only on absence from the active tab or an idle heartbeat.

**Separate reload observation.** Earlier project replacement and reopening produced different sessions and slot sets, including 17–22 in session 4. The saved project may have differed. Check registration reuse on repeated loads of one unchanged disposable copy before attributing this to stale shared memory.

On Windows x64, MSVC 19.44 and CMake 3.31.6 built the baseline and development DLLs. Initial SDK submodule setup failed in the sandbox. Baseline used the pinned checkout directly. The branch skips unused submodules and configured cleanly. Local staging included both test scripts. The development workflow runs CTest before staging and skips artifact upload on this branch. No remote job was launched.

* Passed all three CTest cases. The Windows harness compared startup, lifecycle, menu states, V1 fixture bytes and unload against the baseline. The new DLL also passed generic discovery, duplicate and changed slot detection, transport caching, project switching, undo, simulated reload and missing optional API checks.
* Lua 5.4.8 parsed all 32 tracked Lua files including the new host comparison. The existing pattern-set protocol and Mix policy tests passed. These are fixture tests.
* **Blocked** — REAPER 7.86 reported Illegal System DLL Relocation when launched with an isolated Windows profile. No live smoke or registry comparison ran. macOS compilation, menu behavior and both Mac architectures are unverified. The live [Core checklist](../Extensions/N2NCore/README.md#host-acceptance) remains open. No personal installation or project was used for acceptance.

## Release evidence on 12 December 2026

**Historical production baseline [master at f2f9cef](https://github.com/rockumk/AHS_Music_Tech/commit/f2f9cefe58610b0cc74b41aad8ada7a75ca63622).** GitHub default branch, remote HEAD, the installation guide’s master/index.xml URL and the deploy trigger agree. The December 8 publication followed ac0102b Arp, 5ae20b5 Drum and 13afc35 Step for independent timeline indicators and redundant legacy cues. December 7 includes fad5b29 map packaging and 20a69bd Step tonal-map separation.

* Ancestors of master include n2n-core-stage1 (06adb96), publish/n2n-core-notarized-0.2.0 (765e044), n2n-step-prototype (613abf4) and rollback/pre-n2n-release-2026-11-30 (55e4231). The rollback reference predates later fixes.
* Tips outside master ancestry include n2n-drum-arranger-refinement (86143e9), n2n-drum-auto-resize (862693e), n2n-preset-state-integration (710944c), test/n2n-builder-persistence, test/n2n-mix-analysis, test/topline-note-resize-macos-window and four November 18 Arp/Drum indicator and fallback-arrow tests. Ancestry alone cannot tell which ideas were ported. Compare patches before reusing any branch. No dedicated successor branch was selected or created.

| Indexed at f2f9cef | Version | Packaging notes |
|---|---|---|
| Numbers2Notes | 2.0.22 | Main, eight companion Lua files and two Mac platform references to the same dylib |
| N2N Core | 0.2.0 | Separate tag and release asset bundled by the main package on Mac |
| N2N Arp | 12.4.21 | JSFX |
| N2N Drum Arranger | 7.8.26 | 133 sources including effect. Help text still displays 7.8.23 |
| N2N Step | 0.1.18 | Effect and twelve tonal maps. Help text still displays 0.1.15 |
| Topline / Cue | 5.9 / 4.1.3 | Separate Lua actions |
| Mix / Mix Meter | 0.2.43 / 0.2.1 | Separate Lua and JSFX packages |
| Mood2Mode / N2N Drum System | 1.1.1 / 2.2 | Effect with resources / Lua companion |

Versions are package-specific, using Lua @version, JSFX version headers and index.xml history. Helpers may have @noindex and separate header versions. Core’s CMake project, C++ kVersion, tag and asset provenance are distinct from Lua and wire versions. The native tree has no diff between n2n-core-v0.2.0 and this master. The [release notes](https://github.com/rockumk/AHS_Music_Tech/releases/tag/n2n-core-v0.2.0) identify 06adb96, build 47271632857, universal macOS 11+, Developer ID signing and accepted notarization. Assets include dylib, ZIP, provenance JSON and checksums. These are publisher claims. No artifact was installed or independently signature-checked.

### What was checked

Read-only Git inspection of 229 tracked files by inventory, selected code and history. Parsed index.xml and resolved latest version source URLs for package names matching N2N, Numbers2Notes, Mood2Mode or Swing. URL-decoded 182 Git source entries at 18 pinned revisions and compared blob IDs with master. All 182 existed and matched. Two release URLs were handled separately. This verifies source identity only. It does not exercise ReaPack, destination paths, downloads or loaded binaries.

[Deploy succeeded](https://github.com/rockumk/AHS_Music_Tech/actions/runs/48091963213) but [check failed](https://github.com/rockumk/AHS_Music_Tech/actions/runs/48091962998/job/147567712177) on the same SHA. The validation log reports one failure in 205 packages. Drum Arranger line 29 declares ../Data/DrumArranger/[8-BIT] 01 Game Over.txt. Check reports file not found. Git tracks that exact name and index.xml:1418 encodes the brackets. Test literal vs glob handling in the same gem version and compare all resulting filenames and source counts. Do not rename student maps or assume deploy success resolves this.

## Build and installation

The following reproduces the checked-in procedure, **not a record of commands executed during orientation**. From the repository root, CMake 3.21+, C++17 and Git are required. FetchContent pins reaper-sdk 61cc0d4 and macOS WDL/SWELL 7e9c721. Windows links user32 and comctl32. Use a separate build folder per host.

Windows x64 with MSVC

```powershell
cmake -S Extensions/N2NCore -B build/n2n-core -A x64
cmake --build build/n2n-core --config Release --parallel
cmake --install build/n2n-core --config Release --prefix stage1-package
```

macOS with Xcode tools

```sh
cmake -S Extensions/N2NCore -B build/n2n-core -DCMAKE_BUILD_TYPE=Release '-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64' -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0
cmake --build build/n2n-core --config Release --parallel
cmake --install build/n2n-core --config Release --prefix stage1-package
lipo stage1-package/UserPlugins/reaper_n2n_core.dylib -verify_arch arm64 x86_64
```

* **Original audit environment.** Windows REAPER x64 7.86, Git, Python, MSBuild, MSVC 14.44 x64 and CMake 3.31.6 in Visual Studio Build Tools. CMake and cl were outside the ordinary shell PATH. Core DLL, ReaImGui, SWS, js_ReaScriptAPI and ReaPack files were present in the user profile. Their presence proves neither loading nor compatibility. Lua, luac, Ruby and reapack-index were not found on PATH. No isolated host session or Mac was exercised.
* **CI.** .github/workflows/n2n-core-stage1.yml targets the stage branch on matching pushes or manual dispatch. It checks selected files with Lua 5.4, runs a simulated pattern-set test, builds Windows and universal macOS, verifies slices and uploads artifacts. It does not document the complete signing and notarization procedure. Record that process before a release. The Mix Stage workflow targets the refinement branch or manual dispatch and uses Lua policy tests and a pinned ysfx smoke host. Ensure new development branches receive relevant checks.
* **Staging.** CMake installs UserPlugins/reaper_n2n_core.dll or .dylib, two replacement Lua files, Arp and Drum replacements, README and smoke test. Step, remaining support modules, maps and dependencies require a matched installation. Treat this as an overlay. Use a disposable portable Windows profile or separate Mac resource environment. Close REAPER before replacing a binary. Check duplicate script paths and unused old copies. Restart and record actual loaded version, arch and API results.
* **Distribution.** .reapack-index.conf uses README.md and excludes Extensions/N2NCore/. check.yml runs reapack-index --check on pushes and pull requests. deploy.yml on master runs reapack-index --commit and pushes. Lua @provides declares darwin64 and darwin-arm64. No equivalent Windows source was found in the current main package. The [setup page](https://rockumk.github.io/AHS_Music_Tech/Numbers2Notes.html) directs users to ReaBoot, ReaPack repositories, SWS, ReaImGui, js_ReaScriptAPI, instruments and external presets. Verify third-party downloads independently. Do not bundle external presets without checking permission.
* **ReaPackLab.** The local c76a945 checkout is historical. [Stable v0.14.5](https://github.com/rockumk/ReaPackLab#version-0145) identifies development revision 0710bb8. For eligible configurations, one managed scan is attempted per launch. Unchanged five-minute policy checks do not repeatedly scan. A revision change or Force Scan can initiate another. Verify the classroom build and ReaPackLab Status before applying this finding. Test stock and managed installs separately.
* **Activation timing.** Static review of the release source (src/main.cpp, src/lab/monitor.cpp, src/reapack.cpp and src/transaction.cpp) found asynchronous checks, timer-driven installation and no guarantee of completion before project restore or Core autostart. After sync, relaunch affected running Lua services including the hidden hub. Offer reload only for stale JSFX instances. If native code changed, recommend one full REAPER restart after saving work instead. No forced reload.
* **Restart warning gap to test.** In v0.14.5 src/receipt.cpp:45 checks the package type for the restart flag. Numbers2Notes.lua is indexed as a script with embedded Mac extension sources. A Core change could require restart without that flag. Verify loaded vs installed versions independently. Test with cold launch, auto-restored projects, delayed networking and a mid-session scan. No classroom runtime result yet.
* **Rollback.** Preserve profile, installed manifest, matched binary/scripts/effects, user chart files, patterns, maps, presets and copies of projects first. With the host closed, restore the matched previous installation through its original manager or restore the isolated profile. Remove only test-owned files. Reopen untouched fixture copies and verify ordinary REAPER actions, resource access and standalone N2N. Compare changed user files after upgrade and uninstall. No removal from a working classroom profile is part of this review.

## Branch choice

Use an isolated branch for the consolidated Core update. The creator may choose direct work on master for small, low-risk fixes. Account for the automatic ReaPack deploy trigger before pushing. No general authorization to publish is implied.

## Release targets after review

**Windows signing recommendation, pending release review.** Use unsigned development builds in isolated test profiles where permitted. Before public distribution evaluate a trusted Authenticode signature, verify the final DLL through the ReaPack install path, and test representative school policies. No signing purchase or enrollment is required for the current planning work.

**Windows x64 is required.** Publish a version-matched reaper_n2n_core.dll as a GitHub release asset and include its Windows platform entry in the Numbers2Notes ReaPack package. Retain both Mac entries. Verify checksums, provenance, platform selection, clean install, manual-DLL upgrade, duplicate prevention, restart, rollback and uninstall in isolated profiles. Decide Windows signing separately. No package changes have been made.

**Linux x86-64 is exploratory.** The current CMake configuration rejects Linux. A feasibility build would need Linux SWELL integration, a .so target and native host tests for menus, fonts, case-sensitive paths, dependencies and instruments. Keep this independent of the Windows and Mac release schedule.

**Creator-run experiment, separate from acceptance.** The [JSFX probe record](JSFX_UPDATE_PLAN.md#observed-results) documents external A → D replacement followed by Save, Close and Reopen without restarting REAPER. D ran and read the old pattern. The built-in editor Save path behaved differently from external replacement. The precise test host version was not recorded. No production sequencer has passed this gate yet.

## Acceptance matrix

All rows are **pending**. Run the applicable rows on Windows x64, native Apple Silicon and Intel macOS while supported. A universal build or Rosetta run alone does not establish Intel behavior. Record OS, REAPER build/architecture, component versions, fixture, steps, expected and observed results and evidence. Capture baseline and post-test project, MIDI and user-file differences.

| Fixture and procedure | Pass condition |
|---|---|
| For each new blocking check, exercise a safe case with missing or inconclusive information and a case where continuing would risk musical work. | The safe case continues without a needless prompt. The risky case stops only the unsafe action before data changes. Feedback gives a clear next step and technical details are available in menu reports. |
| Start offline, without ReaPackLab, with a stalled scan and with an older updater. Then simulate several updates while recording, dismiss the notice and repeat the same scan. | Working features stay available. No forced restart or recording interruption. At most one plain-language recommendation for the batch after recording stops. Later leaves work untouched and suppresses repeats. |
| Clean profile, upgrade and uninstall. Repeat without Core, with Core 0.2.0, new Core plus old hub, missing ReaImGui, missing map/instrument and offline JSFX. | No silent user file replacement, duplicate actions or unsafe launch. Clear dependencies and working fallback where available. All maps, especially bracketed names, resolve. |
| Run Extensions/N2NCore/tests/N2N_Core_Smoke_Test.lua on a disposable project. Boot empty, open, X, hide, Tracks, Mix, Topline, quit, restart and invoke all actions while menus are open. | One hub, correct visibility and command states, no surprise build or restart. Explicitly test OpenTracks and Step, beyond the older API list and V1 inventory test. |
| New, pre-Step, no-Topline and pre-recipe projects. Compare fixtures before Update, after Update, undo, redo and reopen. Include headings only and deliberate rests. | No unexplained chord, note, label, pattern, preset or automation loss. Stop on unexpected destructive differences. Record baseline failures separately. |
| Two tabs with identical names and IDs, duplicate tabs, unsaved tabs, Save As, non-N2N project. Switch or close during requests and render yields. | No cross-tab publication accepted, wrong-project writes, stale focus, hung dialog, unbalanced undo or UI freeze. |
| Add, remove, rename, duplicate, reorder, bypass, replace and undo FX/tracks while idle, playing and recording. | GUID and ID resolution agrees with direct enumeration. No accidental reassignment or stale edits. Registry and menu latency measured. |
| Run N2N_Pattern_Set_Protocol_Test.lua under Lua 5.4, then real Arp, Drum and Step loads, cancellation, timeout, map mismatch, malformed files and missing hub. | Original data survives failed transfers. Existing mocked inventory covers Arp and Drum only. Verify Step separately and round-trip legacy serialization. |
| Region gaps, repeats, tempo changes, variant boundaries, old conductor cues, manual PC/note cues, live input, missing form and cached form. | Correct dim and immediate reveal, unchanged button IDs and MIDI playback. No stale availability. Anticipation off reproduces legacy notes exactly. |
| Arp Bass and Split bass. Mark the last pickup of a verse. Compare chorus patterns with a playable beat 1, a first entrance on beat 2, a muted downbeat and no bass. Repeat with a fallback pattern. | Only a playable beat 1 in the effective destination pattern permits the pickup when harmony is known. Preserve the beat-2 entrance, unmarked events and all chord lanes. |
| Run tests/n2n_mix_stage/policy.lua and smoke.cpp through the Mix workflow. Test real routed instruments, folders, returns, automation modes, transport and focus changes. | Meter tokens match. No changes to unrelated faders, automation, arm, mute, solo, input monitoring or recorded/exported audio from temporary emphasis. |
| Ordinary REAPER session with user regions, tempo map, mixed-content items, custom shortcuts, another extension, docked FX and multiple audio block sizes. | No interference outside explicit ownership. Compare idle CPU, scan time, frame responsiveness and playback dropouts against baseline. |
| External update of real Arp, Drum and Step across supported hosts, including mixed versions, unsaved draft, two tabs, canceled save and unavailable instruments. | Confirm running build and legacy state, compare MIDI and automation, verify undo behavior, retain unsaved edits and never close after an uncertain save. |
| Run on a previously supported pre-7.62 host and a current host. Test missing individual APIs, old projects without ownership records, duplicate names, renumbered regions and a newer project opened and saved on an older host using copies. | Startup, playback and Update work without lane APIs. No forced migration or global deletion. Review uncertain matches and verify preserved user content and section order after reopening. Record any host-level lane metadata loss separately. |
| Rename, reorder, hide, lock or delete the N2N ruler lane. Add overlapping personal regions and markers on other lanes and a manual marker inside the N2N lane. Test legacy projects. | Personal content survives. Song order, Mix, Topline and Cue ignore unrelated regions. Missing or ambiguous ownership cannot trigger global clearing. |
| Edit generated MIDI, add audio to a reused track, move a region, add a personal marker, tempo ramp and meter change. Test Cancel, Keep Project Timing and confirmed replacement with and without a baseline. | Preview matches actual affected items. Cancel leaves project and recovery files untouched. Kept timing remains aligned. Unrelated content survives. |
| Inject render failures before and after each yield on disposable copies. | UI redraw resumes, undo closes on the owning project, partial edits are disclosed and the next unrelated edit has its own undo step. |
| Project chart persistence on new, legacy, duplicated and Save As fixtures, with hidden and visible editor. | Confirm ownership prompts, intentional mismatches, successful restore and recovery after failed or empty render. No hidden dialogs or unsolicited rendering. |

No workflow was dispatched during review. No production acceptance row is claimed as passing.

## Core V2 discovery comparison after 6d40e47

Windows x64, Release. All four CTest cases and fourteen Lua suites passed. The native DLL matched the standard profile DLL byte for byte. With N2N_TEST_PRINT_REGISTRY=1, the full Windows test host prints its simulated V2 snapshot. Pass the V2 through END rows as a file to lua tests/registry_parity.lua. The actual host rows matched the Lua scanner for Arp, Drum and Step. The additional keys component was reported separately. Deliberate stale slots, mismatched identities, missing instances, duplicate slots, bad rows, changed revisions, tab switches and missing APIs were detected. Simulated scan times do not measure REAPER performance.

Run Extensions/N2NCore/tests/N2N_Registry_V2_Test.lua once from the Main Actions list on a populated project. It reads the installed hub scanner functions in a restricted environment, refreshes Core session inventory and prints counts and exceptions. It does not load the hub, change projects, touch playback or assign slots. Compare ordinary track FX only. PASS covers the instances present. REVIEW flags slot conflicts. SKIP indicates absent coverage. A live Windows comparison and macOS verification remain pending. Keep the Lua inventory in production until parity and performance are established.

Live Windows follow-up. Session 2 reported 18 tracks and 3 Arps, 1 Drum and 1 Step. Duplicating, renaming and reordering gave 19 tracks and 4 Arps. Removal and Undo passed. Session 6 activation 7 reported 21 tracks and 4/1/2 sequencers. Returning to session 2 activation 8 gave 19 tracks and 4/1/1. Both switches had zero differences and zero slot warnings. Forced Core refresh took 0.73–0.76 ms on the two switch samples versus Lua 0.51–0.52 ms.

The diagnostic now samples warm generation and project checks, warm lookup plus FX pointer, GUID and slot checks, and fresh Lua scans. Short stopped-transport medians measure discovery costs only. They exclude building a cold cache and do not establish write safety or authorize switching the hub. Simulated checks cover stale timing samples and transport skips. Live medians pending.
