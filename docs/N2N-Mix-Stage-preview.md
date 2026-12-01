# N2N Mix: Squash preview and selected Auto Mix

## Workflow
- Track Squash and Master Squash: Off / Light / Mid / Heavy / Custom. Both use the same descriptors.
- Clicking a setting applies a conservative estimated preview with no dry runs. Uses cached source measurements and the current gain contour if available; otherwise role/target-based assumptions. Master preview uses the latest premaster estimate or a conservative fallback. Preview loudness is not verified.
- Auto Mix preserves the selected settings. Each routing layer is measured with its own stage disabled; the calibrated gain and estimated Squash settings are applied. If any candidate is active, one extra pass measures that layer's processed output. Reject candidates that offer little benefit or exceed the estimated allowance. Apply approximate balance compensation before the next routing layer. No precomputation of other settings.
- After all layers, measure the premaster, calculate gain and Master Squash against the chosen delivery target, then verify. At most one additional master correction/recheck. For two routing layers, typically 4–6 dry runs, at most 7 for successful reports (excluding the existing missing-report retry). Off/Off retains the ordinary gain-only process. A peak-limit shortfall is reported prominently instead of aborting the completed mix. Unmet ceilings are not guaranteed safe for export.
- Custom and track overrides live under Advanced. Changes preview without rendering; Off bypasses all overrides. Re-run Auto Mix when satisfied. Unchanged original filename and slider IDs preserve compatibility.
- The composed header and Squash panel use manually drawn aligned buttons, shared dimensions, spacing and palette. No separate Analyze Presets or Monitoring FX.

## Validation
Standalone DSP smoke tests and Lua syntax/policy checks. Actual REAPER playback, offline measurement/automation timing, real musical material, dynamic source repeatability, screen layout and true-peak accuracy require host testing. Cached measurements are estimates when project content or processing changes; external edits may require manually re-running Auto Mix.
