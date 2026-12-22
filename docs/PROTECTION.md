# Protection checkpoint 1B

This development change follows ff438f7. It supersedes the 1A behavior for MIDI, tempo and regions. The updated work order is Protection, Core and recovery, Setup and mixer, Creative tools, Printing and Webcast, Mid-song changes, then release preparation. Chords and Bass indication is a Creative tools discussion, separate from pickup bass.

## Scope

- Project track GUIDs accompany the original builder recipe. A mismatched companion is ignored. Bind legacy instances on successful rendering and confirm ambiguous F7 patch targets. Losing a bound track cannot redirect Update to a different instrument. F8 still opens Setup for an unbuilt project.
- Parse the expanded chart before backup, undo, changing BPM or clearing items. Check chart identity, project revision and Core activation around deferred decisions. Repeated Setup and Update use the same checks.
- Compare item and take identifiers, timing, MIDI, take count and playback settings. Offer Keep, Regenerate or classic new takes where compatible. Regeneration of a single take replaces the item. Multi-take items retain their existing takes. A moved item cannot accept a new take starting at zero without changing timing. A longer take may be clipped by the shared item bounds. Keep leaves the user edit active and eligible for review again. Extra MIDI stays separate. Legacy text and regions have a review path. Never infer that all old items belong to the chart.
- Rebuild only approved regions, with a dedicated ruler lane when the API supports it. Use region GUIDs where possible and a conservative numeric and content fallback elsewhere. Personal markers, regions, text and recordings remain outside generated content. Hub, Cue, Drum Layout Tool, Mix, Topline and playback readers share the filter. Unreviewed projects use their old timeline until the first successful render. Shared memory layouts are unchanged.
- Tempo and meter review covers existing maps and recordings. Keeping the map suppresses base and inline tempo writes. Apply uses one map before MIDI generation. This is protection for the existing syntax. Ramps, new key and meter syntax and swing automation are future work.
- Verify timestamped chart documents, preserve editable drafts separately from the last rendered chart, and never auto-load a global chart into an existing song. Chart backups contain no MIDI or automation. An interrupted mutation can require Undo. Post-render failures are not a complete transactional rollback of all REAPER state.

## Test record and open issues

Windows, Lua 5.4.8. Eleven test files passed against simulated APIs, including two successive updates with real chart parsing and item generation, altered and locked items, both new-take choices, missing tracks, reorder, tab changes, shared and dedicated rulers, a locked lane, failure cleanup, duplicate backup timestamps and failed document writes. The first run exposed outdated fixtures for the extracted renderer, a missing generated-item result and an incorrect simulated project-state return value. Updated the fixtures and reran them. The bundled song02 ends in 4[1]s and produces unsupported 1s. Keep the original intact and reject that input before replacement.

Pending live verification on disposable projects includes menu operation, current REAPER lane creation and persistence, MIDI source duplication and hash stability, inactive take recall, legacy recognition, cold reopen, edited tempo maps with audio, project switching, undo and both Mac targets. Check for doubled notes, unexpected active take changes and unplanned second-render prompts. A kept or manually edited take can intentionally prompt again. The student chart-loss report remains unresolved. No public release or native/JSFX changes.

## MIDI review feedback

The creator reported that all four MIDI decisions and Cancel worked in the Windows live check. The revised prompt puts regeneration first and keeping edits last before Cancel. The warning also covers generating a new take while leaving edited MIDI active. Windows Lua render_protection and render_update passed. UI wording awaits the next installation.

## Plain-language MIDI choices

The preferred choice now plays the regenerated MIDI and saves the edit as another take. The second choice reverses those roles. Discard and Keep follow, with the consequence of each choice shown below its button. Cancel stops the whole render. The first choice is a recommendation only. Detailed comparisons are available on demand. All eleven Lua fixtures passed on Windows. Live appearance and wrapping remain to be checked after installation.

## Ruler lane follow-up

The Windows test showed three ruler lanes on an initial render. Reuse a visible unlocked unnamed empty lane. In the empty two-default layout hide the unused marker lane, then reveal it when needed. When the song lane stands alone, add a destination only when the next render finds personal content on it. Keep custom and locked lanes intact. All 11 Lua tests passed including simulated single and dual defaults. Actual host appearance awaits installation.

## Chart authority and quieter renders

The chart drives ordinary F7 and F8 changes. Replace identified chart labels and song sections without confirmation. Leave unrelated content alone. Move the Numbers2Notes ruler lane first and relocate personal entries found there to a separate lane on demand. Preserve unverified older regions outside the generated form. Refuse a locked destination. MIDI choices apply only to the item being reviewed. Refresh an unchanged generated take in place while preserving backup takes. Overlap notices go to render feedback. Legacy items without reliable identity still need ownership review.

Compare live timing against the last rendered map. Apply routine tempo changes silently. Warn only when manual timing or recordings are at risk, with details collapsed. Apply the chart or cancel the render instead of continuing with mismatched timing. This supersedes the keep-map option. All eleven Windows Lua simulations passed. Live ruler order, source replacement with inactive takes and the timing dialog still need host verification.

## Blank-chart setup

A blank chart or empty section template with count-in rests now offers Build Tracks from F7 and first-run F8. Explicit Setup can create tracks without running the chart renderer. Ordinary F8 still leaves existing data alone on empty input. A nonempty chart with no matching form remains protected. Windows Lua tests passed for both entry points, actual builder logic with simulated REAPER track insertion, repeat setup, retained items and no timing or render publication. Live verification pending.

## Startup and chart recovery

Opening the GUI checks the installed FX catalog without inserting tracks. Create or reuse the current project's hidden preview track on the first chord audition. History skips Save and Load for empty templates or when the current chart matches a verified backup or the last rendered chart on disk. Protect changed charts and leave REAPER project save prompts intact. All twelve Windows Lua simulations passed, including preview track reuse across tabs, plug-in detection, edits and damaged backups. Live startup and preview testing pending.

## Loaded charts and Update Needed

After successful publication, store a compact comparison of the header, numbered chord text and groove in project state. Ignore differences in horizontal spacing between chords. File and History offer Update Arrangement (F8) or Load Chart Only when the loaded input differs. Show Update Needed in the menu bar during ordinary edits, with no prompt. Projects without a recorded render stay silent until the next successful render. This compares chart input, not manual arrangement edits. The twelve Lua simulations passed including both choices, changed projects, cancellation, failed publication and switching chart views. Live verification pending.

## Ruler ownership across Undo

Keep up to 17 recent sets of generated region GUIDs in the project, scoped to the Numbers2Notes lane. This covers an older ruler restored with newer project metadata. Do not infer ownership from region names, timing, colors or reused display numbers. Leave entries already moved to personal lanes alone. The twelve Windows Lua simulations passed, including restored sections and a same-name user region. Live Undo followed by F8 remains to verify.

When Update Needed is visible, the Update button cycles slowly between two dark oranges with steady white text. Rendering restores the normal style. All twelve Lua simulations passed including color endpoints, style restoration and click dispatch. Live appearance pending.

## Chart input feedback

F7 and F8 append chart validation failures and missing form sections to Render Feedback and select the Render tab. Show the offending expression and suggest a valid joined tempo or key command when possible. Preserve the previous render. Project protection decisions and unexpected runtime errors retain their dialogs. Twelve simulated Lua suites passed including malformed chords, split bars, commands, missing sections, prior feedback retention and valid tempo parsing. Live tab display pending.

Render Feedback wraps inside a scrollable panel. New output scrolls into view, and Copy All preserves the original text. Thirteen Lua simulations passed including narrow panel sizing, copy and scroll behavior. Live layout pending.

## Tempo changes and generated MIDI

Store musical start and end positions alongside the previous seconds-based comparison. A change in elapsed time alone can pass when both musical bounds, the MIDI event hash, take identity, take count and playback settings still match. Older records use the saved ChartTempoV1 step map to reconstruct beats when possible. Missing or ambiguous comparisons retain the prompt. All thirteen Lua simulations passed including both background grids, source, trims, moves, mute and MIDI changes. Live timing verification pending.

## Missing tracks during F8

F8 lists all missing recipe tracks in one centered N2N review. Regenerate builds only those tracks from Setup and restores default sends touching a new endpoint. Deleted recordings, user patterns and customizations cannot be recovered by rebuilding. Ignore skips missing rows for this update and retains their saved bindings. Cancel and stale reviews exit before project changes. Track conflicts and locked items or ruler lanes also use N2N review. This supersedes the F7-only missing track warning. All thirteen simulated Lua suites passed including grid regeneration, a subsequent update without duplicates, skip, cancel, project switching, and selective routing. Test instrument recovery and visual placement in REAPER.

## Repeat updates with custom tempos

Use the last tempo command at each beat, including beat zero. Compare the normalized chart request and the REAPER map saved at render completion so host rounding does not cause another timing prompt. Projects without a saved request still compare marker values directly. All thirteen simulated Lua suites passed, including consecutive updates with audio, manual changes and changed chart tempos. Live verification pending.

## Studio 8.3 integration and legacy updates

Print/Web uses the Studio renderer. Preview pages follow successful F7/F8 renders. New saved pages follow the open project session by default. Save Backup creates a separate unlinked snapshot. After confirmation, Save Webcast targets N2N-control.html or N2N-live.html in reaper_www_root. Print/Web detects saved REAPER HTTP ports and local IPv4 addresses on Windows and macOS when first opened or when Detect is clicked. A manual selection or edit is remembered until a successful explicit detection. This does not check server reachability. Windows detection was checked with local settings and macOS parsing with sample output. The Link checkbox pauses and resumes F7/F8 refresh for the current project. Pages created while paused remain independent. Setup shows the supplied reference screenshot after step 5. Only the latest page of each kind is linked. Edited files are detached, included private notes are frozen at export, and changing project resets the inclusion checkbox. No server configuration is changed. Linked viewers check for revisions every five seconds while visible.

D1 and N2H1 remain readable. Chart Notes use D2 and N2H2 when present, requiring the matching Core for project drafts. A project without a draft shows the last editor chart as a starting point without writing on open. The common legacy update groups source MIDI, grid backup takes and recognized chord text, with individual review available. Generated text items use Stretch Image/Text.

Windows checks passed for 16 Lua tests, four CTest cases, the long D2 host fixture and JS syntax for print and webcast. Live REAPER, browser reload, printing and second-device control still need host verification.

### Chart Notes save failures

A rejected draft write leaves the editor open with an inline status, a Retry save button and an initial History capture attempt. Edits and retries retain the original project and revision guard. Read or binding failures still block access to an unverified project. Lua tests cover rejection, retry and stale revisions. The installed Windows DLL accepted a synthetic single-character D2 note through the host save/reload fixture. The cause of the reported window closure remains unconfirmed.

### Back Up All Patterns

With playback stopped, the Core menu command Back Up All Patterns captures active project Arp, Drum and Step instances in the Core inventory, one at a time. The hub uses read operation 1 and reserves the existing bulk UI while collecting sets. No pattern load, commit or project save is requested. Avoid editing during capture. Back Up All Patterns and Chart also copies the editable chart at the start. Each bank is checked during its own transfer.

Under the REAPER resource folder, Data/Numbers2Notes/Pattern Backups holds dated project folders with optional Chart.txt, Manifest.tsv and individually loadable .n2arpset, .n2drumset and .n2stepset files. A zero count describes stored steps, not an absent bank. Only a folder finalized without .partial is a complete backup. The original project is still required for instruments, routing, audio and other project settings. The existing Load All commands can still load individual sets.

Windows Lua simulations cover three bank types, empty and populated sets, interrupted transfers and tab changes. Live REAPER verification is pending.

The four permanent Core actions follow Open N2N Tracks. Restore Pattern Backup ignores the chart even when present. Restore All Patterns and Chart requires Chart.txt and restores the editor without rendering the arrangement. Choose a backup in the floating list or use Browse to select Manifest.tsv, confirm, and keep transport stopped. The review lists each saved sequencer and its destination. Exact track and FX GUIDs take priority, followed by unique type, name and mode or kit matches, then unique type and mode or kit matches. Choose other same-type destinations manually or skip rows. Only selected tracks are backed up for recovery and changed. In a blank project use Setup & Render first. Validate all files before collecting a recovery copy of the affected data. Stage and commit one bank at a time under its captured edit epoch. An interruption can leave an earlier bank restored. Use File > Open Last Pattern Backup to locate the recovery copy. No single undo across sequencers is promised.

Windows host tests verify menu position, action dispatch and custom menu refresh. Lua simulations cover both restore modes, deferred chart application, malformed final bank, missing chart, identity mismatch and automatic recovery capture. Live host and macOS checks are pending.

A separator follows Open N2N Tracks. The four commands bring up the editor and select Render. The pattern dialog uses the Numbers2Notes window center and follows its movement. Individual JSFX commands retain their own positioning. Render Feedback supports read-only selection and standard copying. Turn Wrap off to copy paths without display line breaks. Copy All always copies the unwrapped log. Windows native tests and Lua simulations cover the divider, positioning, chart-inclusion message and feedback control. Live UI checks are pending.

### Cross-project load and progress

Browse requests the Pattern Backups directory as its initial folder. The progress panel follows the JSFX 420 x 92 layout, with blue capture and load progress and a two-second green success indication. Windows Lua simulations cover a different project, selected subsets, mismatched types, empty project messaging, folder selection, capture and completion colors. Live REAPER verification remains pending.

## Instrument snapshots

Fresh recipes enable Step with the Surge XT CLAP preset N2N Step. Saved choices remain authoritative. Recipes predating Step migrate with it disabled. Existing instruments are only patched after explicit Setup selection.

The local library lives under the REAPER resource folder in `Scripts/Presets`. Use `CLAPi_ Surge XT (Surge Synth Team)` or `VST3i_ Vital (Matt Tytel)` and a configured preset alias plus .json. No personal files are distributed. Only missing files allow native named preset lookup. Invalid files, unsupported parameter approximations and incompatible identities are skipped with feedback. Product and vendor must match with case and spacing tolerance. CLAP and VST3 stay separate. The capture helper includes fx_ident. Historical captures lack it and plug-in versions are unverified. A changed state readback cannot prove audible equivalence.

Windows Lua 5.4 tests passed, including a simulated load of 15 personal files using tests/snapshots.lua with the resource directory argument. In REAPER check Step, Vital and Surge sound after Setup, manual patch retention on F8, existing recipe restoration and blank-chart feedback. Mac remains untested.

## Slow setup

Setup checks elapsed time after each complete track. At 650 ms it restores selection, releases UI suppression and closes its Undo block before yielding progress to REAPER. The project, revision and chart must still match before resuming. Completed batches can be undone individually if interrupted. Ordinary F8 without repairs has no added yields. A single blocking instrument load or the final chart pass can still trigger a host warning.

Fresh Chord, Chord-Bass and Bass Arps verify Chords, Split and Bass via Input Mode. New Chord-Bass recipes use MONSTER Grand v1 VST3 with no patch. Saved recipes retain Keyzone or other selections.

Windows Lua 5.4 simulated slow builds, tab changes, mode readback and existing track preservation passed. Verify live plug-in loading, timings, undo and the progress display in REAPER. Mac untested.
