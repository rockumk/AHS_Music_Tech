# Numbers2Notes development specification

This is a design agreement. Implementation status belongs in the checkpoint log. The numbered references follow N2N-Update-Decisions-Revised.csv. Later decisions below supersede earlier CSV entries. Keep that original intact. Use N2N-Palette.csv as the editable color reference.

## 1. Separate Setup & Render from Update

**F8** opens the same builder as F7 on first use in a project. Cancelling it keeps this first-use behavior. A saved recipe alone does not establish a completed setup. Existing N2N track tags support older projects without a completion flag. Once built, F8 immediately updates the project and skips the builder. Match by project and stable identity even after renaming or reordering. Flag missing tracks with their names and direct the musician to F7. Never create tracks, repair sends, open reset dialogs, reapply patches, reconfigure instruments or rearrange a workspace on Update. Missing instruments get a nonblocking notice. Preserve selections, console, FX windows, patterns, mutes, automation, faders, pan and user mix metadata. Initialize new sections with defaults. Only interrupt when work is at risk or a necessary input is missing. (24–36, 41–46, 52–62)

**F7** creates requested tracks and initializes their routing, instruments, levels, Mix roles and FX. Preserve existing customizations. An explicit new instrument or patch selection authorizes that change without a second prompt, superseding 43–44. A saved recipe alone gives no permission to restore an old patch. Use + for a new track. Preserve generators, musical data, unrelated FX order, routing and compatible automation. Warn about incompatible automation. Missing instruments offer Locate, Replace, Ignore or Cancel. Keep new FX windows closed. Close only the replaced instrument's window. Offer the two Mix FX on personal tracks separately and remember the choice per project.

Keep N2N-installed Monster Drums on one track with 32 internal channels and stereo downmix. Leave manual instances alone. Offer repair for altered configurations. Separate output expansion and collapse scripts are deferred add-ons. Respect manual Arp input mode changes and offer a choice before overwriting them.

**Both** validate the expanded music and identify conflicts before writes. Capture history before and after. Back up after validation and before replacement. Rebuild generated labels, grids, harmony, bass and section data on every successful render. Preserve manual items per phase 4. Recalculate scale and harmony. Use an N2N ruler lane where available and move personal markers and regions to another lane intact. Warn where lanes are unavailable or edits to N2N regions would be overwritten. Preserve personal content on cancellation. Derive playback form solely from N2N sections. (01–16, 46–51)

Scope work to the originating project across every yield. Balance undo and UI refresh on error, cancellation, exit and success. Publish eligible playback after cleanup and update the last-chart file only on successful render. Retain draft recovery separately. Keep old projects readable. (48–53, 63)

**Acceptance** — Compare a customized project before and after F8. Reorder duplicate instruments, change a patch, remove a send, collapse a folder and add a personal track. Confirm no structural changes. Exercise missing tracks, missing FX, switching tabs, script exit, undo and a forced failure.

## 2. Names, colors and layout

Use the #♫ prefix after testing font support in TCP, mixer and routing on Windows and macOS. Use the palette's actual song and preferred keys, with C Rel and Pref qualifiers to disambiguate matching keys. Update generated labels only while unmodified. Use short roles such as Chord Arp, Chord Pad, Split Arp, Bass Pad, Step, Topline and Jam. Append meaningful patch or instrument names when known and number duplicates. Use internal roles for behavior. Keep audio names unprefixed. Your Cues inherits the actual parent's RGB multiplied by 1.10 and capped at 255. Preserve custom colors. Default new setups to separate Reverb and Delay returns with independent sends and EQ.

Preserve existing order, visual separators, folder hierarchy, collapsed state, heights and TCP/mixer visibility. Position new tracks and create requested cue children in F7. A separator is a visual gap. A cue folder is a parent and child relationship affecting routing.

**Acceptance** — Test a song in C, a preferred key matching the song, a renamed Black Key Jam, a custom parent color and a mixed folder containing personal tracks.

## 3. Optional F7 commands

**Reset Layout…** opens with order, separators, cue folders, heights and visibility checked. Names and colors start unchecked. Offer Select All, Select None, Cancel and Reset Selected. Preserve personal folders and warn about order conflicts. Leave routing and musical content alone. One undo step.

**Reset Routing & FX…** initially selects restoring missing MIDI and audio sends, drum channels, missing generators, supporting JSFX and Mix components. Optional choices include send levels, channel assignments, FX order, enabling bypassed FX, missing instruments, EQ and dynamics, shared returns and patches. Offer removal of user-added FX explicitly, off by default. Keep destructive cleanup out of Select All. Removal of user sends and receives remains a proposal. Preserve personal routing by default. Preview affected tracks and warn before replacing customizations. Limit both commands to managed tracks and preserve patterns, automation and musical data. Group routing and FX reset into one undo step where practical.

**Acceptance** — Cancel changes nothing. Run each option independently with personal FX, disabled FX, existing sends and saved patterns. Confirm unrelated settings survive and undo works.

## 4. Generated content and MIDI edits

Compare generated items and takes to their original generation. Identify tracks and edits before replacement. Offer Regenerate, Keep As Is, add a classic REAPER take with the user's edit active, or add a take with the new generation active. Preserve separate MIDI and warn only about playback conflicts. Retain audio, personal text, empty items, locked items and manual cue MIDI. Flag locked conflicts. Treat uncertain legacy ownership conservatively. Preserve Topline edits in place pending a decision on moving them with rearranged sections. (01–12, 54–59)

**Acceptance** — Exercise all four choices, multi-take items, legacy projects without a comparison baseline, locked conflicts and a second identical render. Verify active take, timing and playback data.

## 5. Mid-song changes

Every section occurrence starts from header values, which default to song settings. Use distinct sections such as V and V2 for variants. Commands consume no time. Accept case and spacing variations, preserve original text and support typed composite lists such as `=G, 4/4, 60%, 100` in any order subject to placement rules. (17–23, 37–41, 55)

| Property | Examples | Rule |
|---|---|---|
| Tempo | T=90, Tempo=90, BPM=90, =90 | Any musical event. Use native tempo markers. T=90< ends at an explicit T=120. Use > for slowing. Reject missing or contradictory arrivals. |
| Swing | S=40%, Swing=40%, =40% | Musical bar starts only. Flag mid-bar commands. Swing only in 2/4 and 4/4. |
| Meter | TS=6/8, TimeSignature=6/8, Time Signature=6/8, =6/8 | Section start only. Support 2/4, 4/4, 6/8 and 12/8 over underlying REAPER 4/4. Defer 3/4. |
| Key | K=G, Key=G, =G | Section start only. Revert to header key at the next unqualified section. |

Show affected bars, BPM and meter before replacing manual maps. Offer to retain tempo. Warn about existing audio when tempo changes. Use project Swing FX automation. Saved P follows the project, numeric settings including zero remain local. Suppress all swing in compound sections without changing saved overrides. Keep project isolation and agree on timing across sequencers and Topline.

Count 2/4 and 6/8 as two musical bars per host bar, 4/4 and 12/8 as one. Align main GUI patterns and highlights to musical bars from section start. Test odd bar counts. Use straight and compound divisions. Relative MIDI remains normalized with local Back2Key transposition. Absolute MIDI follows the local key. Mood2Mode and Arp receive local data. Drums ignore key. Step shifts diatonically including inherited patterns, preserving scale degrees, accidentals, timing and stored notes. Topline lane colors follow local keys and the keyboard follows the playback position.

**Acceptance** — Test repeated sections, seek, ramps, pushed chords, inherited patterns, saved swing overrides, held notes crossing key changes and a return to defaults. Resolve push timing, incompatible pattern inheritance and Step octave placement before release.

## 6. Printing and Webcast

Use the last successful render for both views, including after reopen and undo. Edits, failed renders and cancellation leave the published version intact. Preserve viewer preferences, display key, formatting and position where possible. Refresh print content without printing or exporting automatically. Connected browsers check a small revision token every two seconds, fetch content only when changed, retain the last good version on disconnect and retry automatically.

**Acceptance** — Test two viewers with different preferences, failed F8, undo, reopening, a missed update and reconnection. Verify one coherent revision across chart, playback and both views.

## Checkpoints

Test each phase on a development branch, record automated evidence separately from disposable REAPER checks and verify legacy projects. Keep deployment separate. Open decisions include Topline relocation, optional routing removal and the musical edge cases above.

### Implemented track defaults and kit picker

New tracks use the #♫ palette and short roles. Letter and grid labels reflect chart keys. Previously generated labels are refreshed only when the stored generated name matches the track. Existing custom names and colors are preserved. Cue and Topline recognize internal IDs and old chart names. Return colors follow the selected FX. Separate default send routing remains a future change.

Fresh drum recipes select MONSTER Drums - [POP] 10 Teffy's Kit.txt by filename. The config consumes the existing background catalog, including maps-only families and General maps. Selecting a file uses the arranger file slider, leaving saved full arranger presets separate. The Windows read-only catalog fixture found 250 usable files in 19 groups after excluding Step files and unrelated text. Check actual map selection, TCP/mixer glyphs and custom track retention in REAPER. Mac untested.

### Shared returns

New projects start with Red Lexikan S2 and Matrix Delay S2 as independent shared FX rows, each with ReEQ. The Delay uses the ordinary clone format to preserve V1 row positions. Existing recipes, projects with managed tracks and projects where Delay was removed retain their configuration. New instrument sends start at -12 dB with MIDI disabled. Existing sends are untouched. The default returns set the dry controls to their minimum on creation only. A newly missing effect or unverified dry setting mutes the return, skips its new sends and logs a warning.

Windows Lua tests exercised fresh and saved projects, removal, chain generation, EQ, colors, dry controls, independent sends and repeat builds. Confirm levels and installed Tukan JSFX control names in live REAPER. macOS untested.
