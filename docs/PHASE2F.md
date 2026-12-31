# Phase 2F | Sequencer state audit

The three installed Windows effects matched the local development sources at 5dfe3eb. No live files, projects or transport preferences changed during this audit.

## Development checkpoint after 3d00c3c

Step and Drum now use should_save_tab only in the 27060 writer. A populated tab, mute flags or any difference from the reader defaults (0, -1, -1, -1, 0 for the five overrides) causes a full record. Each additional record costs 196,636 raw bytes including its index and settings. Playback population, fallback, GMEM, loaders and the installed effects are unchanged. A previously omitted setting cannot be reconstructed from a save.

Windows x64, MSVC 2022 and portable WDL EEL2. The slot_eel fixture runs the extracted sparse loops with in-memory file operations. Both original writers failed the record check. Both changed writers and the Arp control passed. Coverage includes plain inheritance, mute alone, each override alone, explicit empty with and without mute, the last grid cell and fallback after unmuting. The fallback list is synthetic. The fixture skips headers, row strings and trailers. On disposable copies of Project A test and Project A with chart, component_state.py matched all five banks. A separate comparison matched all stored Step and Drum tab settings across the two copies. These were existing saves.

Rock confirmed inherited mute recall and playback on locked Pre-Chorus sections outside the song structure in the standard Windows installation. Automatic transitions, dirty indication, undo and override-only recall still need host checks.

## Arp storage development checkpoint

The development Arp reads dense saves directly. Opening a project requires no conversion. Saving with this build writes sparse v1. **Keep original projects and presets.** Test with Save As in an isolated profile. The old effect cannot interpret sparse v1. For a downgrade use a separate copy of the updated JSFX with arp_write_dense set to 1 in @init. Load the sparse project with that build, Save As a separate dense copy, and verify the copy before going back to the older effect. Keep the JSFX path unchanged in the test profile. Never open a sparse project with the previous effect and save over it.

### Layout

All counts below are serialized floats. Dense formats begin with the 32 UI values. Three 128 × 128 × 128 arrays follow the row and override settings. The reader recognizes these versions by length and supplies defaults for absent fields.

| Dense layout | Row arrays | Overrides | Masks | Evidence |
|---|---:|---:|---:|---|
| Early | 7 | 4 | 0 | Archived first gmem attempt and one old preset |
| Intermediate | 7 | 5 | 1 | e24e81d1 and synthetic fixture |
| Before form extension | 8 | 5 | 2 | ffee7dd2, 46 project instances and eight presets |
| With 24632 extension | 8 | 5 | 2 | 477154b6 and 32 project instances |

Absent input channels default to -1, half speed to 0, input mask to 32767, output mask to 1, mutes and form count to 0. This avoids inheriting values from a previously loaded preset.

Sparse v1 starts with -24633, version 1, form span count and 128 masks. The 1,696 UI, row and override values retain their dense order. In tab order, bits 1, 2 and 4 select complete 16,384-value velocity, grid and length planes. Two channel masks, 128 mute flags and three values per form span follow. Directory bounds and payload length are checked before replacement. Omitted planes are cleared on load. Save uses mem_multiply_sum(-2,...) with exact zero comparison in @serialize only (REAPER 6.74+). No change to Core, GMEM or playback.

### Live reader correction

The first Windows REAPER 7.86 trial failed on legacy load. The diagnostic reported file_avail(0) equal to 1 both before and after reading the first value (40). The original fixture incorrectly returned a remaining count. The reader now uses availability only as a flag, stages the minimum payload except its final value, then counts a bounded tail. It validates the layout before updating active state and requests release of the temporary buffer after load. The fixture now reproduces the live flag behavior. The original reader failed that fixture. The revision passed it, including malformed and truncated data, and matched the six project instances and nine preset payloads after conversion back to dense. Windows REAPER 7.86 subsequently passed the one-instance legacy and sparse pattern checks. The live Save As copy shrank from 36,187,052 to 1,145,170 bytes. All three planes, rows, overrides, masks and mute flags matched. The current playback tab changed from 67 to 77. The 18 cached form spans became zero in the standalone project. Check the load snapshot separately from shared song updates before rollout. The larger 78-instance result below predates this correction.

### Full-project Windows test

The diagnostic loaded all 18 spans exactly before the shared song form replaced them with the empty test project's form. With the corrected standard Arp installed, Project A test (114,555,713 bytes) saved as Project A Test Skinny (8,535,538 bytes, 92.55% smaller). On disposable copies all five pattern banks matched byte for byte. All three Arp instances retained row settings, overrides, masks, mutes and the same 18 form spans. The first Arp editor tab changed from 40 to 68. Step and Drum serialized settings and form data matched.

Rock reported a hang closing the project after Save As and had to force quit REAPER. The sparse copy reopened successfully and unloaded cleanly on the next attempt. Cause unresolved. No current REAPER hang report was found in the accessible Windows archive and the application event log was unavailable. If it recurs, distinguish closing the legacy-loaded project after Save As from closing a reopened sparse project, and distinguish closing a tab from exiting REAPER.

### Windows verification

* MSVC 2022 and portable WDL EEL2, simulated file calls. The sequencer_slots fixture includes blank and full banks, independent planes, tiny opposite values, last cell, settings, legacy defaults and malformed sparse headers, masks and lengths. The comparison utility understands dense and sparse Arp and JS_DIMS before JS_SER.
* Offline test on disposable copies of 24 projects in the REAPER Media directory. All 78 Arp payloads passed dense to sparse to dense comparison with explicit defaults for absent fields. All nine preset payloads passed too. Four preset tab positions contained velocity or length data with an empty grid. The previous @serialize code read and re-saved the dense exports byte for byte. No user data is included in the test suite.
* Project A test had three Arp payloads of 25,173,352 bytes each. Sparse results were 794,476, 8,044 and 794,476 bytes. Applying the original text encoding and line lengths gives 8,291,303 estimated project bytes versus 114,555,713. Isolated optimized fixture saves took roughly 3–4 ms per instance. REAPER timing and actual on-disk size remain unmeasured.
* Host tests pending on Windows and Mac. Check compilation, legacy project and preset recall, Save As and reopen, copy/paste, undo, replacement, playback, actual save time, dense rollback and project size. Do not deploy to shared installations before verifying rollback.

## Original audit findings before the checkpoint

1. **An inherited section can lose mute or overrides.** Step lines 485 and 1881 and Drum lines 598 and 1956 use the playback population flag to decide whether to save a tab. A grid with no hits and mute value 1 has neither a positive cell nor bit 2. It is skipped. The loader resets mute to zero and overrides to defaults. A section deliberately muted over a suggested pattern can therefore play that suggestion after reopening. Mute value 2, the explicit empty pattern marker, is already covered. An empty tab with custom bars, subdivision, humanize, swing or half speed has the same omission risk. This is a source-level finding, not evidence of loss in the sampled projects.

   Use a separate save predicate that includes nondefault metadata alongside populated tabs. Keep playback population, fallback selection and inventory unchanged. A minimal fix can reuse 27060 and store an extra full tab for a metadata-only section. Its three planes cost 196,608 raw bytes. Test mute 1, explicit empty 2, overrides alone, a last-cell hit, and a plain inherited tab. Verify the inheritance result again after unmuting.
2. **Arp dominates disk use.** Its three arrays always contain 128 tabs by 128 rows by 128 steps. At four serialized bytes per cell they consume 25,165,824 bytes before headers and project text encoding. Even a completely blank instance pays this cost. In the Windows sample, the three Arp JS_SER payloads occupied 108,560,130 of 114,555,713 file bytes (94.8 percent). Only 8 of 384 tab positions had any nonzero pattern-plane bytes. Core's 1120-cell render is about 18 KB plus line overhead.

   Evaluate a versioned sparse Arp writer separately. Keep all small arrays, masks and mute metadata. Omit only planes proven empty, including checks for retained velocity and length values on cleared grids. Keep a legacy reader. Test older project loads, presets, copying, downgrade risks and exact byte comparisons before rollout. Do not add full-grid scans to the audio block.
3. **Legacy reader assumptions need fixtures.** Both sparse readers accept version 27050 and higher, then always consume a mute field. Both files describe 27050 as lacking mute. Verify with a real historical save before changing the parser. The loop also trusts the tab index, available data and terminator. Bound those reads and reject unsupported versions before using an index as a memory offset. No historical corruption is established.
4. **Live checks still needed.** Explicit project saves, automatic dirty indication for a grid-only edit, host undo, preset replacement, map reload and cross-platform recall are separate behaviors. Source inspection and saved bytes alone do not certify them. Start with one disposable Step and one Drum inherited mute case. No large playback test is needed for this audit.

## Evidence and limits

Run python tests/component_state.py first.rpp second.rpp with single-project files in the currently observed Windows format. It only reads files. It validates the current trailer and sparse structure, reports tab occupancy and compares stored tab indices and all three pattern planes in FX file order. It does not compare sliders, row names, overrides or UI state. Use the same FX order in both files.

Project A test matched its earlier 21:29 backup and Project A with chart across all five instances. Arp had 4, 0 and 4 nonzero tabs. Drum stored 3 tabs and Step stored 7. All five form caches contained 18 spans. No populated pattern loss was seen in these comparisons. The sample had no stored mute-only sparse tab. The earlier missing harmony MIDI in Project A was separate from the sequencer banks.
