# N2N Mix Stage development release candidate

## Workflow
1. Run original Auto Mix and choose the delivery target.
2. Analyze presets. The optional pass measures and applies bounded role-aware processing at each routing layer, then measures the premaster for each enhancement level. It calibrates every distinct mastering combination against the chosen target and ceiling, reusing verified equivalent results.
3. Compare Mix Enhancement (Off, Light, Moderate, Strong, Custom) and Mastering (Off, Natural, Balanced, Dense, Custom) live. No Monitoring FX or special listening gain. Custom begins as Moderate / Balanced. Changing Custom or the ceiling requires analysis; resetting Custom restores the corresponding measured factory preset.
4. Advanced Track Overrides lets a user select Global, Off, Light, Moderate, Strong or Custom for an individual track. Custom track weights begin at Moderate. The global Off switch always wins; reanalyze to apply edits.
5. Original Mix returns to the exact gain-only path. Verify current measures the output again. If a target is unreachable within its allowances, the measured shortfall is reported rather than forcing excessive processing.

## Implementation
- Preserve the original filename `N2N Mix Meter.jsfx`, ownership GUIDs, gain envelope, first three parameter IDs and original section report bank. Off is delayed identity (fixed PDC); live parameter transitions are smoothed. The new processing is independent of existing Dynamics and Lite.
- Source and bus candidate decisions use roles, instrument models, estimated section loudness, peak relief and a bounded reduction budget. A candidate is rejected if its measured relief is insufficient or excessive. Compensation approximates the original balance. Source processing deliberately does not seek identical crest factors on all tracks.
- The original gain-only Auto Mix also remeasures bounded gain corrections. Mastering tries ordinary gain where possible and limits extra drive according to the selected allowance. Up to four measured corrections per distinct combination, followed by a verified conservative gain-only fallback if no acceptable candidate exists. A safe candidate is retained when the requested loudness cannot be reached. Native integrated LUFS and peak results are authoritative; the combined peak-relief budget is an estimate, not an exact maximum per-sample gain-reduction cap. True-peak reporting depends on availability of the native true-peak statistic; otherwise label sample peak only. Do not claim standards-certified true-peak compliance.
- Cache schema 2 retires the earlier preview caches. Changes through Mix and track layout changes invalidate presets. External FX/media changes need manual reanalysis. No gain-envelope rewrite when switching presets. Cancel restores the enhancement parameters.
- N2N Mix Audition was removed. If installed from the preview, its watchdog returns to unity; remove the old instance manually from Monitoring FX before deleting the old file. Do not automatically modify unrelated monitoring chains.
- Audio recipes append IDs, preserve the first eight, and tag roles/instrument models. Manual role selection takes precedence. Sustained chords are pads; sustained bass remains bass.

## Validation
Standalone EEL2 and Lua tests check compile, delayed bypass, stereo linking, steady-state limiting and mastering policy boundaries. Test actual REAPER dry-run measurement timing, complete project routing, real musical material, live switching, peak limits, CPU and project reopen before classroom release. Not yet merged into the production branch.
