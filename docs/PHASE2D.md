# Phase 2D | Restore the saved playback frame

Phase 2C passed the live Windows save/reopen check. A retained its origin and reported 24 render chunks, 1120 cells and 5/5 sequencers. Phase 2D adds restore on first stopped activation. It does not monitor edits continuously during an open session or alter transport policy.

## Source check

On an explicit render the Hub appends a 16-digit uppercase hex fingerprint to the commit request when Core exposes N2N_RestoreRenderV1. Lua computes FNV-1a 64 over delimited source values, rounding numbers to nine decimal places. Inputs include source and grid MIDI note hashes, item and take placement, mapping from PPQ to quarter notes, receiver Back2Key state, tempo and meter, region names and bounds, and resolved spans. Draft text, draft swing, selection and runtime IDs are excluded. Core adds one optional line alongside the unchanged V1 frame.

    N2N_RENDER_SOURCE 1 <fingerprint> <frame-crc32>

The fingerprint is a change detector. It depends on REAPER returning stable note hashes after a save. If the Hub cannot collect inputs it leaves the frame in the 2C format. Older builds may discard the extra line on save.

## Restore flow

The Hub calls N2N_RestoreRenderV1 using the existing transient playback request channel and the session/activation stamp. The current operation detects a populated session on Hub restart. The source operation asks Core to validate the record and seed an empty stopped cache on a fingerprint match. The full frame stays native until the normal bank exchange. Restoring does not grant ownership, dirty the project, rewrite MIDI, update the chart or invoke a render.

A 2C frame has no source line. The verify operation requires an independent MIDI reconstruction with matching tonic, modal center, counts, form spans, notes and scales. Only swing and groove may differ. In this case Core stages the original frame, including its rendered swing and groove. No migration occurs until a successful explicit render and save.

Missing records, damaged records and mismatches use guarded MIDI reconstruction when possible. A mismatched signed frame cannot be accepted through verify. Reconstruction can use draft timing. Ambiguous sources can remain unarmed. Diagnostics identify saved render, saved render (MIDI verified), MIDI reconstruction or new render.

## Validation

Windows x64 simulated DLL host passed restore, stale activation, recording, corrupt or mismatched source, unchanged save, limited APIs and comparison of staged bytes with a 2C fixture at swing 60 against reconstructed swing 0. Lua 5.4 tests/render_commit.lua and tests/render_restore.lua passed, including MIDI, grid, region, tempo, position and span edits, and a Hub restart. The existing Hub and DLL playback harness passed A/B/A switching and recording protection.

Live check pending. On a copy, render, save, close and reopen. Look for Playback source reporting saved render before another render. An older 2C project can show saved render (MIDI verified) until the next explicit render. A fallback on an unchanged fresh render warrants checking source hash stability in REAPER.
