# Phase 1A development checkpoint

Read [the six-phase agreement](RENDER_PLAN.md) for the intended behavior. This is an intermediate local change on the Phase 2F branch. Keep it out of production.

## F8 entry

When no completed build or tagged track exists, invoke the F7 builder. Its Cancel action leaves the project eligible for first use even if a recipe was saved. A legacy project with tagged tracks goes directly to Update. A successful build or update records SetupCompleteV1 in that project. Subsequent missing tracks are reported together, with no new tracks created. Legacy projects with all tags already gone and no completion flag are indistinguishable from first use. Opening Setup gives the user a chance to review.

## Development changes

- F8 binds existing tagged tracks before writing. It skips track creation, patch application, routing setup and Monster Drums setup. F7 limits new defaults to new tracks and avoids global reordering. Mood2Mode uses managed tracks and role IDs.
- A single deferred check precedes the synchronous mutation block. Project context, selection, UI refresh and undo are guarded. This can pause the interface during a long F7. Recovery after an error may require Undo.
- Generated items carry an initial GUID, time and text or MIDI comparison record. Retain audio, untagged personal text after baseline, and ordinary markers. Flag legacy and edited output and changes to the current region/tempo list before replacement. Locked items, multiple takes and extra MIDI on baselined grids currently stop rendering. Treat warnings as destructive. Cancel if ownership is unclear.
- Removed global FX window closing and console clearing. Render-path last-chart writes follow cleanup. Independent editor save and recovery paths still exist.

## Still pending

Personal region separation, tempo retention and audio-aware map warnings, precise legacy ownership and MIDI choices, full pre-write validation, stable identities for repeated recipe IDs, detailed patch intent and automation handling, instrument diagnostics and reset commands are incomplete. The existing region rebuild still replaces all regions after approval. The timing map can still be rewritten. The timeline comparison detects edits to existing entries, not all proposed chart changes. No changes to shared memory or legacy JSFX serialization.

## Verification

Windows Lua 5.4.8 syntax and nine standalone tests in tests/*.lua passed with simulated REAPER APIs. The initial render_commit test failed to extract the changed function signature. Updated the fixture and added explicit undo, refresh and save assertions. render_update exercises first use, cancellation with a saved recipe, legacy recognition, switched projects, missing tracks, item conflicts, F7 dispatch and FX scope. render_keys exercises generated item references.

Live REAPER verification remains pending. Use disposable project copies to verify first F8, cancel and retry, second F8, deleted tracks, save/reopen, undo, duplicate instruments, cue nesting, chart text and hash persistence, custom folders, audio and tempo handling. Never accept replacement on an original project to test this checkpoint.
