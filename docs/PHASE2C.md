# Phase 2C | Rendered song storage

Phase 2C storage is implemented in the development sources. Phase 2B does not write these records. The live A/B/A test confirmed that A kept its origin across reopen, B had a different origin and A acquired a fresh playback session.

## State audit

| Data | Current owner and evidence | Decision |
| --- | --- | --- |
| Editable chart | Core N2N_DRAFT holds D1 from numbers2notes_project_state.lua. It carries mode, header, numbers, letters, lyrics, notes and groove. | Keep independently editable. Never overwrite a draft from a render. History stays local. |
| Origin | N2N_PROJECT 1 persists through Save As. | Never look up a playback bank by origin. Copies can share it. |
| Rendered harmony and form | Numbers2Notes.lua Export_To_GMEM analyzes the harmony take using processing_key. numbers2notes_gmem.lua CapturePlayback sends a numeric frame to BankBridge for the live session. | Store the accepted frame separately. Processing tonic and modal center do not encode written key spelling, chord symbols or section names. |
| Native timeline | REAPER saves MIDI items, named regions, tempo and meter markers. PublishSongForm derives phrase spans in project quarter notes. | Leave the tempo map, names, transpositions and tracks under REAPER control. No tempo or region writes on open. |
| Song options | N2N project extension state writes BuilderRecipeV1 and RenderMode. The Hub also reads RecipeState, ManualCueTrackState, DrumCueMode and ArpCueMode. Cue placement is resolved from the recipe. N2N_DrumKitSync maps tracks by GUID. | Keep existing keys. Check tab rebinding separately, especially startup reads of RenderMode and cue modes. |
| Patterns | Arp, Step and Drum Arranger have @serialize blocks for grids, velocities and row or tab settings. | Keep FX state in each instance. This inspection does not establish complete coverage of every control. |
| User preferences | Global ExtState includes mixer visibility and drum family associations. | Keep machine and UI preferences outside the song. |

## Why a separate render record

RestorePlaybackCache currently rebuilds from MIDI and regions, then reads swing and groove from the current draft with zero defaults. For example, rendering at swing 60 and editing the draft to 0 can change reopened playback without another render. A restored frame must retain 60 until the user renders again.

CapturePlayback is called both by legacy reconstruction and by Generate_Arranger_Conductors before Generate_Spectrums and PostRender_Cleanup. Neither a successful capture nor ProjectData.verifiedRender proves that a new render finished. Keep provenance explicit.

## V1 wire format

One header followed by ordered chunks per project. Decimal fields have no sign or leading zeroes. The checksum is eight uppercase hex digits of CRC-32/ISO-HDLC over decoded payload bytes.

    N2N_RENDER 1 <cells> <chunks> <crc32>
    N2N_RENDER_DATA <zero-based-index> <hex>

Reuse the existing playback V1 frame byte for byte. Each cell is a big-endian IEEE 754 binary64 encoded as 16 uppercase hex characters. Each chunk contains 768 characters except the final chunk, which contains 16 to 768 in multiples of 16. Require exactly ceil(cells / 48) chunks. Bound input before allocation.

| Zero-based cells | Meaning |
| --- | --- |
| 0 through 7 | Version 1, swing 0 to 100, processing tonic, modal center, span count S, note count N, scale count K, reserved zero |
| 8 through 39 | 32 groove values |
| Next 3S | Start QN, end QN, form code |
| Next 4N | MIDI pitch, start QN, end QN, velocity |
| Last 2K | Start QN, pitch-class mask |

Require 40 + 3S + 4N + 2K cells, S up to 4096, N from 1 to 24997 and K from 1 to 8192. Maximum 128700 cells. Reuse BankBridge validation for finite values, ranges, ordering and durations. Reject duplicate headers, gaps, reordered chunks, bad lengths, invalid checksums and unknown versions. Preserve opaque records on resave without activating them. Never partially replace a good frame.

The measured A and B frames need 17,920 and 21,824 hex characters respectively, plus line overhead. No additional GMEM range is needed. The frame restores numeric harmony and form. Exact printed chord text, resolved section labels and an immutable tempo history would need a separate source record if required later. Never infer those from a newer draft.

## Implemented storage boundary

The Hub binds the initial session and activation before the first yield. The frame and spans stay local to that coroutine until cleanup finishes. No native staging slot or candidate revision is necessary because there is no intermediate submission. The final call checks the frame stamp against both the starting stamp and the current Core context, then submits the existing playback request to N2N_CommitRenderV1. The render-state-v1 capability identifies this path. Older Core installations fall back to session capture. N2N_CapturePlaybackV1 remains memory only for MIDI reconstruction.

Core validates the frame, updates the session cache, and replaces one render record per project only on a changed explicit render. The API result reports cache acceptance. Unsupported or damaged records block persistent replacement while allowing session playback. The diagnostic line Rendered song state distinguishes none, V1, preserved and oversized records. It describes memory until REAPER saves. The normal save callback writes prebuilt lines. No additional timer, GMEM range, undo payload or automatic save is involved.

Opaque input is preserved up to 4 MiB of line contents or 8192 lines per project. Beyond either bound the remainder is discarded and diagnostics report truncation. A legitimate V1 frame always fits. The saved frame is never used to arm playback in this build. Until source checks exist, the last successful render can differ from the timeline after a failed render, undo or manual edit.

## Remaining restoration work

1. Before enabling automatic restore, define invalidation for manual changes to harmony, rendered key, form and timing. A payload checksum alone cannot detect timeline edits. Compare source evidence collected at commit with the reopened project, including take content and placement, region boundaries and labels, and tempo/meter mapping. Avoid rescanning on every tick. Missing or conflicting evidence must not silently restore stale playback.
2. For a valid matching record seed a new session cache before Lua attempts reconstruction. Keep the existing stopped-transport grant and recording protections. On absent, unsupported, damaged or stale data use the existing guarded reconstruction when unambiguous. Otherwise leave playback unarmed. No automatic render, conversion or popup.

## Minimal checks

A local format prototype round-tripped the 57-cell Lua fixture (header N2N_RENDER 1 57 2 F858F3BB) and rejected truncation, reordered chunks, duplication and a one-digit change. Windows x64 MSVC simulated host tests passed for explicit render, unchanged and changed commits, background save, undo exclusion, reload, malformed frame, stale context, damaged record preservation and missing APIs. The Hub and DLL playback harness passed A/B/A, recording protection and stale intent. The Lua 5.4 test tests/render_commit.lua passed for successful completion, failed cleanup, activation change, memory-only reconstruction and older Core. An initial test fixture used incorrect sparse Lua table indices and was corrected.

Live storage check pending. Render a copy of A, save, close and reopen. Look for Rendered song state with the same V1 chunk count both times. Edit and save the draft without rendering and verify that the render lines are unchanged. For a 1120-cell frame expect 24 chunks, for 1364 expect 29.

Once automatic restoration is implemented, render at swing 60, edit the draft to 0 without rendering, save and reopen. Expect draft 0 and playback 60. Confirm A/B/A isolation and that an unrelated project acquires no record.
