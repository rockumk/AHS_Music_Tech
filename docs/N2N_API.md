# Numbers2Notes API | Core 0.4.0-rc.1 and Lua client 0.3.0

Use a disposable REAPER x64 profile with the published Numbers2Notes 2.0.45 setup. Close REAPER, replace the DLL under UserPlugins and overlay the matching script and effect files at the locations of the existing copies. Only load one Core DLL. Remove the legacy standalone ruler from this test profile. Restart REAPER, open Numbers2Notes, and run F7 or F8 on a disposable chart. Keep all five sequencers matched to the hub. This local build is unsigned and has not been tested in a live DAW.

## Getting started

```lua
local file = reaper.GetResourcePath() ..
  "/Scripts/AHS_Music_Tech/Scripts/Notes2Numbers/N2N_API.lua"
local N2N = dofile(file)
local h, why = N2N.GetHarmony()
if h then
  reaper.ShowConsoleMsg(("%s  %s  %s\n"):format(
    h.section or "", h.number or "?", h.chord or "?"))
elseif why then
  reaper.ShowConsoleMsg(why .. "\n")
end
```

Load the client once per script. Time arguments accept seconds or a table like `{qn=12}` for project quarter notes. Omit the argument for the playhead during playback or recording and the edit cursor otherwise. Intervals include their start and exclude their end. Event and section indices start at one. Missing information returns nil, with a reason when available.

## Rendered music

- `GetHarmony(position)` returns index, startQN, endQN, number, chord, key, keyPC, root, bass, notes, scale, mode, modalRoot, modalRootPC, swing, section, slot and rest where available. All numeric pitches are pitch classes from C = 0 through B = 11. Labels use the rendered chart's spelling. The bass can differ from the root. A separately encoded bass does not add a chord member.
- `GetChord`, `GetNumber`, `GetRoot`, `GetBass`, `GetChordNotes`, `GetKey`, `GetScale`, `GetModalRoot`, `GetMode` and `GetSwing` accept the same position. Scale reports the existing mask as pitch classes. Mode uses the analyzed song center offset transposed with the section key. It does not infer a new mode from every chord.
- `GetHarmonyCount()`, `GetHarmonyByIndex(i)`, `GetNextHarmony(position)` and `GetPreviousHarmony(position)` include re-entered chords and explicit rests when rendered with this build.
- `GetSongInfo()` returns title, writer, form, initial key, meter, BPM, swing and counts. `GetBeat(position)` returns bar, beat, phase, subdivision, subdivisions, beats, qn, startQN, endQN, top, den, meter and bpm. Beats and subdivisions start at one. `GetMeter(position)` returns the written meter string, numerator and denominator. The live tempo map supplies bar boundaries. N2N's written 6/8 and 12/8 retain two and four pulses.
- `GetSection(position)`, `GetSectionCount()` and `GetSectionByIndex(i)` use playback spans. Variants A–D have separate indices. Each entry includes slot, name, label and QN bounds. Repeated labels are distinct entries.
- `GotoSection(section)` moves the cursor. `PlaySection(section, preRollBars)` accepts a one-based index, name or label and 0, 1 or 2 preceding measures. Names select the first match. Pre-roll clamps at project start and follows actual bar boundaries. Both refuse recording or rendering.

Queries use Core's current validated playback bank. They never parse unsaved edits as rendered harmony. A successful render also saves a bounded read-only lookup of labels, header, swing and key changes in project extension state. It is checked against the bank fingerprint and chart receipt. Older or reconstructed banks may supply only source MIDI pitch classes and times. A sourceOnly row may be relative to C and lacks verified absolute labels. Run F7 or F8 once for complete metadata. A missing bank or chart gap yields no active harmony.

## Status and colors

- `GetVersion()`, `GetCapabilities()`, `GetContext()`, `GetChartRevision()`, `GetRenderRevision()`, `HasChart()`, `NeedsUpdate()`. Compare revisions within one session and activation. Draft and playback revisions change independently. HasChart reports a stored draft or render. NeedsUpdate uses the editor's status and returns nil when stale or rendering.
- `GetPitchColor("b6")`, `GetSectionColor("Verse 1")`, `GetTrackColor("bass")` return packed RGB. `GetThemeColor("Text")` returns packed RGBA. The shared color module defines the keys.
- Native functions are `reaper.N2N_GetVersion()`, `N2N_GetCapabilities()`, `N2N_QueryContextV1()` and `N2N_ReadRenderPageV1(page)`. Context contains session, activation, draft revision, render revision, bank fingerprint and draft presence separated by slashes. Pages are zero-based 32768-character slices of the immutable hex-encoded render. The Lua client handles decoding, caching and project checks.

## Sequencers and monitoring

- `GetSequencers()` returns the validated Core inventory. `GetSequencerInfo(id)` takes a unique instance ID. `OpenSequencer(id)` opens the editor. Stale inventories and ambiguous IDs are rejected.
- `GetPlayingPattern(id)` and `GetViewedPattern(id)` return the source pattern with section, inherited and lock fields. Both attach the caller to N2N_Ecosystem_RSKennedy. Reattach your own gmem namespace afterwards if needed. The audio and editor publish independent timestamps at 8340000 + 16 × (ID − 1), offsets 0 and 8. Each record stores timestamp, key, binding, owner, source, section and lock. The reader checks the live registry and binding. Stopped playback, a closed editor, or missing/stale data may return nil.
- `BoostTrack(track)`, `ClearBoost()` and `GetBoostedTrack()` are native wrappers. Manual ownership survives Stop. The matching hub and final Mix Meter are required for attenuation. Do not use experimental Boost for production recording or rendering.
- `RetryTake()` and `CancelTake()` discard the active recording on all armed tracks immediately. The one-second hold belongs to the GUI only.

## Project chart editing (Lua client 0.3.0)

Use the matching editor, project modules and Core. This API is available through N2N_API.lua. The Lua client reports `GetCapabilities()["chart-edit-v1"]` when the native prerequisites are present. The editor opens to process submissions.

```lua
-- After loading N2N as above, on a test chart with at least two chords
local chart = assert(N2N.GetChart())
assert(N2N.SetChord(chart, 2, chart.mode == 7 and "G" or "5"))
local ticket = assert(N2N.SetChart(chart))  -- draft only
local function poll()
  local state, detail = N2N.GetEditStatus(ticket)
  if state == "queued" or state == "updating" then
    return reaper.defer(poll)
  end
  reaper.ShowConsoleMsg(tostring(state) .. " " .. (detail or "") .. "\n")
end
poll()
```

- `GetChart()` reads the embedded draft into a detached table. If there is no embedded draft, it returns a blank C template. Check `GetContext().hasDraft` before replacing a legacy chart. A History suggestion or rendered MIDI is not an embedded draft.
- Edit the returned table. Use `mode=1` with `numbers` or `mode=7` with `letters`. The editor derives the other spelling. The string fields are `header`, `lyrics`, `notes`, `chart_notes`, and `groove` (32 comma-terminated values). Leave unrelated fields intact.
- `GetChordTokens(chart)` returns text and inclusive first/last byte offsets. `SetChord(chart,i,text)`, `InsertChord(chart,i,text[,noteValue])` and `DeleteChord(chart,i)` mutate only that table. Indices start at 1 in written order including rests. Group counts, directives and section labels are skipped. Slash chords are one token. Insert before i or append at count+1. Replace retains a push. For structural changes edit the source string directly.
- `SetChart(chart)` queues one validated replacement. The editor checks the project, activation and draft revision, archives the prior chart and writes through Core. Save the REAPER project normally to persist to disk. No automatic project save or track rebuild.
- `SetChart(chart,{update=true})` requests F8 after a successful write. Alternatively call `Update()` after saved. F7 setup remains manual. An update failure leaves the saved draft available.
- Requests return a ticket or nil and a reason. Poll with defer. States are queued, saved, rejected, updating, updated and update_failed. Unclaimed requests expire after 15 seconds. Only the last 64 completed results are retained. A missing ticket is not proof of success. Re-read the draft after a save, conflict or unknown outcome. Run with transport stopped and no other active editor interaction.
- Updating can require normal render review. The published render receipt signals completion. Check Render feedback for warnings from individual outputs.


### Insert a chord with a written duration

```lua
-- Suppose the numbers chart starts with 1 4 in 4/4.
local chart = assert(N2N.GetChart())
assert(N2N.InsertChord(chart, 1, "5/7", "1/4"))
-- Now [5/7 3(1)] 4. The 4 still starts on the second measure.
local ticket = assert(N2N.SetChart(chart))
```

Pass a fraction of a whole note such as `"1/8"`, `"1/12"` (eighth-note triplet), `"3/8"` or `"1/4."` (dotted quarter). Lua expressions like `1/4` work too. Omit the value for the original insertion behavior.

A shorter note takes time from the beginning of the indexed chord or rest. Its remaining time stays with the original symbol. Duration uses the written header meter and preceding inline changes in source order, before Form expansion. For sections played under different meters, specify the meter at section entry. In 6/8 a dotted quarter fills half a bar. In 12/8 it fills a quarter of a bar.

Appending creates a bar with a trailing rest if needed. Target that rest to fill it. An exact fit replaces a rest. A full measure before a standalone chord adds a measure. An exact fit on a chord inside a group requires SetChord instead. Oversize notes, pushes, repeat signs and unsupported divisions return nil and a reason without changing the chart. Ratios must fit within 3840 parts of the target. Always check the return value.

## Transactions and compatibility

```lua
-- Use a disposable chart that has a full first bar of 4/4.
assert(N2N.CheckCompatibility("0.4.0-rc.1", {
    "chart-transaction-v1", "chart-position-v1"
}))
local c = assert(N2N.BeginChartEdit())
assert(c.mode == 1)
assert(N2N.InsertChordAt(c, 1, 2, "4", "1/4"))
assert(N2N.SetChordAt(c, 1, 3, "5/7", "1/4"))
local ticket = assert(N2N.CommitChartEdit(c))
-- Poll GetEditStatus(ticket) using the example above.
-- After saved, a later script can call N2N.UndoChart() and poll its ticket.
```

- `GetClientVersion()` reports the Lua client version. `GetVersion()` reports the loaded native Core. `CheckCompatibility(minimum, required)` returns true or nil and a diagnostic. Supply a minimum like 0.4.0-rc.1 or nil, and a list of capability strings or nil. Pre-release order is dev, alpha, beta, rc, stable. A release candidate does not satisfy a stable minimum of the same version.
- `GetCapabilities()` returns a table of flags. Native protocols include context-v1, render-pages-v1, harmony-v1, sections-v1, timing-v1, colors-v1, sequencers-v1 and chart-history-v1. The client checks for the draft, take and Boost functions and adds chart-edit-v1, chart-position-v1, chart-transaction-v1, takes-v1 and boost-v1 where available. These describe installed interfaces. A matching running editor and usable chart or transport are separate runtime requirements.
- `BeginChartEdit()` returns a detached GetChart table. `CancelChartEdit(c)` discards its binding. `CommitChartEdit(c,opts)` submits once and closes the handle on queue acceptance. It uses the same ticket and optional update flag as SetChart. A rejection leaves the project draft unchanged. Re-read instead of retrying stale data. Avoid overlapping request tickets.
- `UndoChart()` queues restoration of the complete pre-edit editor contents, including notes and groove, and returns a ticket. Poll for saved. The last 16 changed API submissions are held in the running editor. Each commit or SetChart counts once. Undo is guarded by project, activation and revision. Switching projects, manual changes or restarting the editor invalidates earlier undo. Undo of a first write restores prior editor contents as a draft. It does not remove the project record, change REAPER's Ctrl-Z history or undo rendered tracks. Request Update separately. History remains available for recovery.

## Editing by written position

- `InsertChordAt(c, measure, beat, symbol, noteValue)` carves a span from the containing chord and retains its surrounding portions. It can fill a rest. To replace a whole chord use SetChordAt.
- `SetChordAt(c, measure, beat, symbol[, noteValue])` replaces the specified interval. Omit duration to replace from that beat through the end of the containing written chord.
- `DeleteChordAt(c, measure, beat[, noteValue])` replaces the interval with a rest, keeping later events aligned. DeleteChord by index removes the written token instead.
- All three return true or nil and a reason. Measures and beats start at 1. A fractional beat like 2.5 is halfway through beat 2. In 6/8 the two beats are dotted quarters. In 12/8 there are four. Duration is a fraction of a whole note. Number and letter modes use the active spelling.
- These are source coordinates before Form expansion. Repeated sections share the same source. Do not blindly pass a playback bar from GetBeat when Form reorders or repeats sections. Specify the meter explicitly at sections where inherited meter would be ambiguous. Positions must lie in an existing measure. Edits spanning multiple source chords, pushes at the target, and % placeholders require explicit source editing. Split the request into separate edits and commit once. For new measures use InsertChord at the end. A chart still needs at least one playable chord.

## Native host controls

Use the Lua client for musical queries and all writes. REAPER also exposes the following controls under reaper.N2N_ followed by the listed name. Control requests return a boolean. Poll IsRunning or IsGUIOpen for lifecycle completion.

- Start, Quit, OpenGUI, CloseGUI, ToggleGUI and OpenTracks manage the hub and its windows.
- RefreshRegistry requests an inventory scan. RefreshRegistryNow runs it immediately. Use GetSequencers in the client to read the result.
- RetryTake, CancelTake, BoostTrack(track), GetBoostedTrack and ClearBoost are covered above. GetBoostedTrack returns a track or nil.
- Draft, render, playback, pulse and ruler transport functions are internal. Direct calls can bypass editor synchronization and History. For musical edits use the detached client transaction.

## SoundGrid

Keep the matched SoundGrid JSFX, directory loader, gmem module and Core. The directory loader is a background companion. Run the action when the loader is needed. The .n2sgset format includes 84 tabs plus a header with the directory, 128 row names and 128 path references. Copy the original media separately. Relative paths need their source directory and absolute paths need the original location. A moved library may require reselecting the directory or reassigning rows. Confirm row order before saving over a known-good set.
