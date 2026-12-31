# Refreshing running Numbers2Notes sequencers
[Handoff](HANDOFF.md) · [Architecture](ARCHITECTURE.md) · [Protocols](GMEM_PROTOCOL.md) · [Release tests](BUILD_AND_RELEASE.md)

**Preferred design after the creator’s probe tests, 12 December 2026.** Offer Save & Reload Project after an external JSFX update. This supersedes the proposal to replace individual instances and transfer pattern sets. No production refresh service has been implemented. Software refresh must never invoke the chart editor’s Update command.

## Observed results

Creator-reported REAPER tests on a disposable Reload Probe. Exact REAPER build, OS version and six-digit IDs were not recorded. Each pattern below is an eight-step sequence.

| Trial | What changed | Observation |
|---|---|---|
| 1 · A → B in the editor | Processing changed, serialization stayed V1 | Save changed 5050 to 6765 and preserved 78386713. Full Recompile then showed no valid pattern. Post-reset engine result was not reported. |
| 2 · A → B in the editor, save and reopen project | Processing changed, serialization stayed V1 | Reopened at 6765 with 12624286 intact. The editor had already been used to save B, so this trial alone cannot establish external update behavior. |
| 3 · A → C in the editor | Same calculation, new V2 serialization | Save showed C and retained 37422123. Reopening verified the V2 checksum with the same steps. Format change alone did not require Full Recompile in this trial. |
| 4 · A → D by external replacement | Both processing and serialization changed | Immediately after replacement the running effect still showed A, 5050 and 78113516. After saving, closing and reopening the project without restarting REAPER it showed D, 6765 and the same pattern. The V2 reader reported decoding V1. |

**Interpretation.** Trial 4 demonstrates activation of the new processing code and successful backward reading of the saved pattern in this experiment. It does not identify the compiler or cache mechanism, prove every JSFX update works, or explain all prior failures. A disk copy simulated package replacement. ReaPack itself was not tested. Use one path and replace the source externally for trial 4.

## Classroom update experience

**Approved direction, pending implementation.** ReaPackLab may report scan progress, completion, changed files and failures to Core. Core should work independently when that information is unavailable. Detect changes to native files inside script packages too. Explore a short, bounded delay of automatic background startup only during a confirmed active installation. A manual launch must not wait for a network check. A missing, outdated or silent updater must not prevent normal startup.

* If nothing needs attention, show nothing. When idle, offer one nonblocking recommendation for the whole batch. Choose the least disruptive action that covers all confirmed changes. Restart an affected running script, reopen a project for running effects, or restart REAPER for a loaded native extension. If several steps are necessary, offer one guided action. A project reload alone may leave background scripts running.
* Example for project reload: “New effects are ready. Save and reopen this project to use them. You can keep working and do this later.” Buttons: “Save & Reopen” and “Later”. Make clear that all current project edits will be saved and undo history may change. Never auto-save, force a restart or repeat a dismissed recommendation for the same update.
* Keep filenames, version comparisons, scan failures and technical diagnostics in Status. Do not infer failure from an unknown version. If a real problem affects a student, say what happened and what they can do. For a canceled or unconfirmed save, leave the project open. A failed optional update must not disable unrelated controls.

## Proposed workflow

1. Detect stable installed changes and compare with running build IDs. Put affected components, counts and unverifiable versions in Status. Distinguish an FX source update from a native binary update that requires a host restart.
2. **Confirmed decision.** Recommend a reload for affected running instances. Never force one. Offer **Save & Reload Project** or **Later**. Later or dismissal leaves the session untouched, with no automatic save or scheduled reload. Explain that reloading saves the whole project, including unrelated edits. Warn about possible undo-history changes and instrument reload time. Wait for stopped transport and no active recording, render, analysis or pattern transfer. Do not interrupt other tabs.
3. Preserve the unsaved editor draft and association separately from the last successfully rendered chart. Confirm project identity and path. For an unnamed project, allow Save As and cancellation. If the save is canceled, fails, cannot be verified or newer edits appear, do not close the project. Establish a reliable verification method in a disposable host before automating closure.
4. Reopen only the confirmed project, invalidate stale session bindings and reacquire the project, tracks and FX. Restore pending editor work without writing it over the embedded chart. Verify running versions, instance counts and available state comparisons. Avoid a retry loop if old code persists. Do not fall back automatically to Full Recompile or individual replacement.
5. Report verified, pending and failed updates separately. Do not claim that every pattern was verified from a version check. Defer other tabs to their own user-approved refresh. If reopening fails, preserve the saved path and recovery data and explain the failure.

## Remaining gates

Test actual Arp, Drum and Step versions on Windows, Apple Silicon and supported Intel Macs. Begin with isolated fixtures and an external source replacement, then test real ReaPack synchronization. Include multiple instances and tabs, legacy formats, empty and muted sections, kit and tonal maps, automation, routing, MIDI output, unsaved drafts, failed saves, unavailable plug-ins and undo behavior. Check a tab left running the old build while another reloads. Confirm the new build using an independent runtime identifier. Keep backward-compatible @serialize readers and test old saves with each schema change.

The manual set protocol in numbers2notes_gmem.lua remains valuable for pattern exchange. It does not preserve all host relationships. Revisit individual replacement only after a demonstrated reload limitation and separate safety review.

### Drum kit selection
Restored the original native slider10 dropdown. Core waits for the same map to be observed for at least 500 ms and discards intermediate selections. After a preset worker finishes, Core waits at least 1.5 seconds before the next application. Instrument replacements still wait for stop. Windows Release CTest 4/4 passed, including scrolling, a slow worker, cancellation, playback and project isolation. Live MONSTER Drums stability is unverified.
Fresh setups include Delay with new sends at zero gain. Reverb starts at -12 dB. Existing sends retain their levels. Lua track default tests passed.

### First setup and render
On new Drum Arranger insertion, try the named REAPER preset before selecting the map directly. Leave existing banks alone. Across slow setup batches revalidate tracks, item state, markers and timing when the host revision changes. Retain exact review checks for user decisions. Windows Lua tests passed for project identity, FX revision, edited MIDI, tempo and preset/map fallback. The standard install retains VST3 preference. The development fixture expects VST2, so the installed-catalog check must use its VST3 expectation. First-build host verification still pending.

### Topline track selection
The track launcher selects its output by track GUID on startup and when already open. Outputs > Select Output Track still provides manual reassignment. One project draft is shared. Changing the destination auditions the draft and leaves the previous committed clips in place. Region-only navigation retains the saved draft output. Tested with duplicate track names and missing or wrong-project targets in Lua. Live host verification is pending.
