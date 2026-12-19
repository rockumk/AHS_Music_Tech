# Phase 2 • Project drafts

This development snapshot supersedes the Phase 1 storage status. Public releases and Mac builds have not changed. Use the Windows development DLL, Numbers2Notes.lua and `numbers2notes_project_state.lua` and `numbers2notes_project_editor.lua` together. Verify the draft-v1 capability, since the earlier diagnostic title is unchanged.

On an accepted editor change Lua supplies mode, header, Numbers, Letters, lyrics, notes and groove. The native extension checks project session, tab activation, revision and envelope integrity before replacing an in-memory draft. REAPER Save writes N2N_DRAFT lines for the project in the save callback. Draft storage skips Undo and does not represent the last render. History remains local. Projects with no record require explicit chart recovery. No automatic matching or migration.

Use disposable copies. A host without matching Core may not retain these records when resaving. Keep external backups. The encoded record limit is 2 MiB. No student loss incident has been attributed to a particular cause. The production ReaPack index has not been changed.

## Evidence

REAPER 7.86 Windows x64 passed an immediate native save and reopen with synthetic data. The portable editor lab also saved typed Numbers without rendering and restored the chart from an RPP copy. Two prepared regular-profile tabs switched charts. Independent resave and cold reopen of both songs, Save As, interrupted render, legacy upgrade and native Mac verification remain outstanding.

Run Lua 5.4 tests/core_draft.lua with an optional fixture output path, then tests/draft_editor.lua and tests/chart_history.lua from the repository root. The Windows simulated host accepts the fixture as argument three after the DLL and root. Use --limited in its place to test reduced capabilities.

## Next

Keep playback ownership independent of focus. Prototype bounded project contexts within the original 8,388,608 entries. Never switch live data on focus alone. No changes to global transport preferences.

A separate printing and REAPER web-server feature is pending integration. Locate its actual branch before merging. Review Numbers2Notes.lua menu and editor changes, project binding, chart selection and saved versus draft text. A preview should use a consistent snapshot for the intended song. Avoid publishing a different tab's draft or triggering a render or Save. No web publishing is enabled by this change.

## Phase 2A and 2B checkpoints

Phase 2A (477154b) passed the standard Windows REAPER two-project check. The 7/7 and 5/5 sequencer sets followed their respective sessions. Core grants playback to one session and the Hub publishes its data.

Phase 2B stores N2N_PROJECT 1 {GUID} on a non-undo save for a valid embedded draft or a verified render, including a successfully restored legacy render. An effect alone is insufficient. Opening a project does not force a save. Save As and template copies can share an origin. Only live sessions determine playback ownership. Unknown and duplicate markers are retained.

Windows simulated host checks passed for repeated saves, reload, legacy recognition, unmarked projects, malformed markers, A/B/A playback, stale requests and recording protection. Live Phase 2B save and reopen verification remains pending. Compare the N2N project origin in Core diagnostics before and after reopening.
