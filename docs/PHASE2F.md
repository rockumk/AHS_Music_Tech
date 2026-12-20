# Phase 2F | Sequencer state audit

The three installed Windows effects matched the local development sources at 5dfe3eb. No live files, projects or transport preferences changed during this audit.

## Ownership

Keep each pattern bank with its JSFX instance. REAPER stores the slider values in the JS block and the effect writes additional state in JS_SER. The Core render record serves a different purpose. Duplicating all three banks in Core would add file size, introduce competing copies and complicate FX copy and paste. Live slot ownership, staging tokens and playback grants must remain session scoped.

| Effect | What the current writer covers | Where to look |
| --- | --- | --- |
| Arp | 32 UI cells, 8 row arrays including input and output channels, five per-tab override arrays, three full pattern planes, input and output masks, per-tab mute flags and optional form cache | Effects/N2N Arp.jsfx 1566–1597 |
| Step | 32 UI cells, ten contiguous row arrays, 128 row strings, sparse tabs with five overrides, mute flags and three planes, requested start bar, record-cue state and form cache | Effects/N2N Step.jsfx 1761–1902 |
| Drum Arranger | Same sparse layout as Step, with its own kit, row names and slider settings | Effects/N2N Drum Arranger.jsfx 1838–1977 |

Arp reserves row_note_base and row_name_idx but neither is referenced beyond allocation. No evidence of an omitted editable Arp row map. Step and Drum include row note, channel, offset, color, level, humanize, length, mute, solo and name index in their contiguous block. Their flash array lies outside the block. The UI header includes some transport fields, so matching pattern data need not mean identical entire chunks.

## Findings in priority order

1. **An inherited section can lose mute or overrides.** Step lines 485 and 1881 and Drum lines 598 and 1956 use the playback population flag to decide whether to save a tab. A grid with no hits and mute value 1 has neither a positive cell nor bit 2. It is skipped. The loader resets mute to zero and overrides to defaults. A section deliberately muted over a suggested pattern can therefore play that suggestion after reopening. Mute value 2, the explicit empty pattern marker, is already covered. An empty tab with custom bars, subdivision, humanize, swing or half speed has the same omission risk. This is a source-level finding, not evidence of loss in the sampled projects.

   Use a separate save predicate that includes nondefault metadata alongside populated tabs. Keep playback population, fallback selection and inventory unchanged. A minimal fix can reuse 27060 and store an extra full tab for a metadata-only section. Its three planes cost 196,608 raw bytes. Test mute 1, explicit empty 2, overrides alone, a last-cell hit, and a plain inherited tab. Verify the inheritance result again after unmuting.
2. **Arp dominates disk use.** Its three arrays always contain 128 tabs by 128 rows by 128 steps. At four serialized bytes per cell they consume 25,165,824 bytes before headers and project text encoding. Even a completely blank instance pays this cost. In the Windows sample, the three Arp JS_SER payloads occupied 108,560,130 of 114,555,713 file bytes (94.8 percent). Only 8 of 384 tab positions had any nonzero pattern-plane bytes. Core's 1120-cell render is about 18 KB plus line overhead.

   Evaluate a versioned sparse Arp writer separately. Keep all small arrays, masks and mute metadata. Omit only planes proven empty, including checks for retained velocity and length values on cleared grids. Keep a legacy reader. Test older project loads, presets, copying, downgrade risks and exact byte comparisons before rollout. Do not add full-grid scans to the audio block.
3. **Legacy reader assumptions need fixtures.** Both sparse readers accept version 27050 and higher, then always consume a mute field. Both files describe 27050 as lacking mute. Verify with a real historical save before changing the parser. The loop also trusts the tab index, available data and terminator. Bound those reads and reject unsupported versions before using an index as a memory offset. No historical corruption is established.
4. **Live checks still needed.** Explicit project saves, automatic dirty indication for a grid-only edit, host undo, preset replacement, map reload and cross-platform recall are separate behaviors. Source inspection and saved bytes alone do not certify them. Start with one disposable Step and one Drum inherited mute case. No large playback test is needed for this audit.

## Evidence and limits

Run python tests/component_state.py first.rpp second.rpp with single-project files in the currently observed Windows format. It only reads files. It validates the current trailer and sparse structure, reports tab occupancy and compares stored tab indices and all three pattern planes in FX file order. It does not compare sliders, row names, overrides or UI state. Use the same FX order in both files.

Project A test matched its earlier 21:29 backup and Project A with chart across all five instances. Arp had 4, 0 and 4 nonzero tabs. Drum stored 3 tabs and Step stored 7. All five form caches contained 18 spans. No populated pattern loss was seen in these comparisons. The sample had no stored mute-only sparse tab. The earlier missing harmony MIDI in Project A was separate from the sequencer banks.
