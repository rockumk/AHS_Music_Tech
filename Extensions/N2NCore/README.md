# N2N Core

Production 0.2.0 is distributed with Numbers2Notes for both Mac architectures. [Release provenance](https://github.com/rockumk/AHS_Music_Tech/releases/tag/n2n-core-v0.2.0). Windows packaging remains planned. The historical Stage 2A test overlay is not a complete installation.

Core registers actions and manages the Lua hub. It does not own the chart, generate harmony, assign IDs or write JSFX memory. The production hub uses its Lua inventory to retain Step. See [architecture](../../docs/ARCHITECTURE.md), [API and wire formats](../../docs/GMEM_PROTOCOL.md) and [platform build instructions](../../docs/BUILD_AND_RELEASE.md#build-and-installation).

## Phase 1 development branch

The lifecycle menu now applies enabled states by position after matching command IDs at display time. Diagnostics show callback, match and failure counts, session identity, inventory timing and slot conflicts. Windows retains the native popup hook. macOS behavior needs verification. Registry V2 adds optional component discovery and session tracking. Step discovery needs no new type, shortcut or gmem range. V1 remains available.

After building, run `ctest --test-dir build/n2n-core -C Release --output-on-failure` from the repository root. The portable foundation test checks session and descriptor logic. Windows also loads the actual DLL into a simulated host with full and reduced APIs. No profile required.

Inside the disposable host run [the registry comparison](tests/N2N_Registry_V2_Test.lua) with Arp, Drum Arranger and Step on separate tracks. Check each PASS or SKIP. Repeat after reordering, renaming, duplicating, deleting, undoing and switching A → B → A. Compare session and activation numbers. Reopen a copy in the same tab to verify rotation. Check Diagnostics before forcing a scan to assess idle caching. Test menus while stopped, starting, headless, visible and quitting. A zero callback count after opening Extensions is useful evidence if menu states fail.

## N2N Actions (development)

Open Extensions → Numbers2Notes. After Open N2N Tracks, Core inserts the contents of the package folder `Scripts/AHS_Music_Tech/Scripts/N2N Factory Actions`. A Lua file becomes a command and a directory becomes a submenu. The development package includes Samples. Core reads this section at startup, omits it when empty and never offers editing commands there. Restart REAPER after a package change. Earlier development samples under the package's old N2N Actions folder are ignored and left intact.

**N2N Actions** uses the personal folder `Scripts/N2N Actions` under the REAPER resource path. **Customize Actions** toggles editing until turned off or Core reloads. Hold Shift while opening N2N Actions for temporary access without changing the checkmark. Both modes show **+ Add Action...** and **+ Add Folder...** in every personal folder. Changes appear when reopening the menu. Use **Refresh Actions** for external edits to personal files. Refresh and Customize are assignable Main actions.

Choose a Main action and edit its title to save a personal .n2naction file with a stable named command or built-in number. Existing files are preserved. If the picker API is missing, Lua files still work. Scripts register in Main and run only on selection. Use trusted scripts. Moving a registered script may leave its separate REAPER action behind.

See [action_menu.hpp](src/action_menu.hpp). Scanning skips dot names, symbolic links, Windows hidden entries and junctions, and folders beyond 24 levels. Diagnostics list both paths. The picker polls only during selection. No continuous file watcher or project state.

## Host acceptance

Use only a spare REAPER profile with the matching released Lua modules and effects. Close that instance before installing the test binary. Confirm exactly one copy. Restore the original profile after testing.

* Start empty. Check Extensions → Numbers2Notes → System Status / Diagnostics. Expect a hidden hub when dependencies are present. With missing dependencies ordinary REAPER remains usable.
* Run tests/N2N_Core_Smoke_Test.lua on a disposable project. Manually check Tracks, Mix and Topline and all shortcut dialogs. Opening twice must not create duplicate windows. X hides a managed GUI. Quit stays stopped.
* Test duplicate arranger IDs, bypass, rename, FX reorder, tab switches, close, reopen and undo. Verify no automatic repairs or edits. Confirm normal playback and recording. Compare snapshots with direct track enumeration.
* Run the [full matrix](../../docs/BUILD_AND_RELEASE.md#acceptance-matrix) before release. Record host results separately for Windows, Apple Silicon and Intel macOS.
