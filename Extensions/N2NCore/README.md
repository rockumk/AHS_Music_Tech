# N2N Core — Stage 2A (0.2.0 development)

**TEST ONLY.** This branch is not a classroom/ReaPack publication. It contains a
matched native extension and Numbers2Notes 2.0.9 replacement. It does not modify
the Arp or Drum Arranger JSFX, their serialized patterns, or the existing gmem
addresses/protocols. The Lua hub retains ownership of the musical and background
services.

## Build
Use CMake 3.21+, Git, and MSVC x64 on Windows, or Xcode on macOS.
From the repository root:

Windows:
```
cmake -S Extensions/N2NCore -B build/n2n-core -A x64
cmake --build build/n2n-core --config Release
cmake --install build/n2n-core --config Release --prefix stage1-package
```

macOS (universal Intel/Apple Silicon):
```
cmake -S Extensions/N2NCore -B build/n2n-core -DCMAKE_BUILD_TYPE=Release '-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64' -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0
cmake --build build/n2n-core --config Release
cmake --install build/n2n-core --config Release --prefix stage1-package
```

The build downloads pinned versions of Cockos's REAPER SDK and WDL/SWELL.
Their original license notices are retained by the upstream sources.
No ReaPackLab/ReaPack LGPL source is copied into this extension.

## Install on a test REAPER configuration
1. Use a portable Windows REAPER or a separate macOS test resource directory.
   Make a copy of the existing REAPER project for testing.
2. With REAPER closed, copy the binary from the package's UserPlugins folder
   into the test REAPER resource directory's UserPlugins folder.
3. Replace **both** Lua files in the installed Numbers2Notes package's
   Notes2Numbers folder. Keep all other existing companion files, including
   the song/config modules and resources. The common ReaPack path is
   Scripts/AHS_Music_Tech/Scripts/Notes2Numbers; a direct installation may
   use Scripts/Notes2Numbers instead. Do not create a second active copy.
4. Ensure ReaImGui and the existing N2N dependencies are installed.
5. Restart REAPER. The extension waits for REAPER and ReaImGui, then starts
   the compatible script in background mode once. It will not run an old,
   incompatible Numbers2Notes automatically.
6. Open Extensions > Numbers2Notes > System Status / Diagnostics; copy the
   report from the REAPER console if troubleshooting.

The release is not signed/notarized or published through ReaPack. macOS host
loading and code-signing behavior must be checked on an actual test computer.

## API (main-thread ReaScript calls)
```lua
reaper.N2N_Start()       -- start hidden, no-op if already running
reaper.N2N_OpenGUI()     -- start/open or bring the GUI forward
reaper.N2N_OpenTracks()  -- reveal GUI and select Tracks
reaper.N2N_ToggleGUI()   -- show/hide without stopping background services
reaper.N2N_RefreshRegistry() -- use the scheduled shared inventory
reaper.N2N_RefreshRegistryNow() -- explicit fresh read-only inventory
reaper.N2N_CloseGUI()    -- hide GUI; leave background services running
reaper.N2N_Quit()        -- stop the hub; no automatic restart
reaper.N2N_IsRunning()   -- live heartbeat
reaper.N2N_IsGUIOpen()   -- live managed GUI status
```
All functions return booleans. The six lifecycle control functions report request
acceptance, not completed asynchronous state. Allow the next defer cycle
before checking the status functions. Repeated calls are intended to be safe.
The managed window X hides rather than quits. Without the extension, the
replacement script retains its standalone closing behavior.

## Stage 2A design
- Native menu, action registration and shortcut dialogs; startup and registry timing in diagnostics.
- Native active-project inventory reused by Lua. One-second change checks, no routine scans during playback/recording, immediate read-only refresh for explicit requests. Native IDs are checked even if the project state-change counter is unchanged. Standalone Lua falls back to its own inventory.
- Open N2N Tracks opens the existing Numbers2Notes Tracks tab, with a native action and shortcut. Lifecycle menu options are enabled only when applicable.
- Existing mixer/topline focus mailboxes and track-specific Topline protocol.
  The track-specific action starts the background hub if explicitly stopped.
  Topline retains its existing one-draft-per-project protection.
- Registry does not assign IDs or change FX state. Duplicate IDs are diagnosed
  and explicit repair in Tracks revalidates GUID, old ID, free ID, stopped transport and pattern-transfer state before writing. No automatic ID changes. FX access covers the regular
  top-level track FX chain. Known N2N JSFX instruments are recognized if the
  native instrument API cannot identify one.
- Existing background service loop runs when hidden; the ImGui drawing path
  is skipped. ImGui resources are validated/recreated on reveal. A genuine
  drum instrument selection request may reveal the GUI for the modal.
- No startup plug-in-audit track is created while hidden. The existing plug-in
  audit is deferred until the first GUI opening. Headless startup does not
  publish the global last chart's groove into an unrelated project.
- Closing the managed GUI saves the last chart, but does not generate a new
  timestamped chart backup merely because the interface is hidden.
- Stage 2A throttles arranger requests to 30 ms, pattern-library polls to 100 ms, drum kit sync to 500 ms, and identity publishing to one second when changed. Song-form publishing reuses the inventory. The Lua heartbeat is one second; the JSFX mailbox heartbeats keep their service-specific cadence.
- This does not migrate native gmem or implement Stage 3 persistent harmony. Restarting REAPER can still expose the existing harmony/gmem limits.
  Multiple project tabs still use the legacy active-project gmem behavior.

## Manual acceptance tests (in REAPER, not simulated)
- Boot an empty test REAPER; the status says running / GUI closed, with no
  unexpected new track, dialog, or Build/Render.
- Open Numbers2Notes from menu; X closes the GUI but the status remains running.
  Repeat quickly and after idle time; confirm no ReaImGui resource/stack errors.
- Run the included registry/lifecycle smoke test; verify the snapshot and the Show / Hide action, then exercise the lifecycle APIs from a test ReaScript; verify start/open/close/quit
  transitions. Repeated calls must not launch duplicate instances. After Quit,
  wait and confirm it stays stopped. Start and Restart should work.
- Verify existing script action/shortcuts and new Key Commands dialogs.
- Open Mix and Topline twice; existing windows should be focused, not duplicated.
- On a saved N2N project copy, test the Tracks-tab launcher and shortcut, then the existing Tracks controls. Test reorder,
  delete, undo, rename, add/remove FX, and duplicate while the GUI is hidden.
  Verify duplicate IDs appear in diagnostics and patterns remain unchanged.
- In hidden mode, test Arp/Drum playback, transport, Save/Load, instrument
  opening, and kit selection. Check pending instrument dialog behavior.
- Switch projects, including non-N2N projects; do not Build/Render automatically.
- Save/reopen an existing project and compare patterns and project files.
- Test Windows x64 and macOS Apple Silicon separately before classroom use.

## Rollback
Quit REAPER; remove reaper_n2n_core.dll/dylib from UserPlugins and restore the
two previous Lua files (or reinstall the published ReaPack version). Existing
project and JSFX data formats have not changed. Keep the master branch and
public ReaPack index unchanged during this test.
