# Numbers2Notes | Communication reference
[Architecture and source key](ARCHITECTURE.md) · [Brief](ROADMAP.md) · [Build](BUILD_AND_RELEASE.md)

Baseline inventory at f2f9cef with development additions below. See [branch differences](HANDOFF.md#three-different-states). Offsets are numeric cells, inclusive where bounded. A gap is **not** an available allocation. Reserve the full stride for every existing client. JSFX mem arrays and file_mem lengths are local and do not reserve matching gmem addresses. Core does not write gmem.

## Phase 1 branch contract

### Slot registration and retirement (development, December 12)

This coordinated change is on the local development branch. The integrated ruler changes from master 8a31929 retain the ownership checks. Step appends slider 21 for global octave transpose (default 0). Existing slider declarations and @serialize sections are unchanged in all three effects.

Arp, Drum Arranger and Step try their requested ID first, then wrap once over 1–512. A conditional claim accepts only a free cell or the instance's own key. A conflicting manual change leaves the current owner in place. An instance unable to register retains its local pattern data, suppresses slot-specific lock, play, type and individual cue access, and retries once a second during block processing. The slider can still display a requested ID when exhausted. A displayed number alone is never proof of ownership. See [REAPER JSFX atomic operations](https://www.reaper.fm/sdk/js/advfunc.php). The Lua side does not have a shared compare-and-swap operation with the audio thread.

The existing hub's PublishTrackIdentity poll watches uniquely identified active track FX with matching registration and recent bank announcement. The slot service only tracks claims it has observed in this hub run. It never sweeps unknown keys or uses a stopped heartbeat alone. When a watched owner disappears, require three seconds of stable absence and a quiet matching key. Defer during transport, song rebuild, host render/load/save and pending transfer work. Another open tab retains its watched owners. Before releasing, check every open project for the ID or FX GUID, including master, record/monitor, containers and take chains. The census does not filter by enabled state. Incomplete scans defer cleanup. Retry a blocked candidate after ten seconds. These checks limit risk without guaranteeing atomicity during concurrent changes.

On confirmed absence, invalidate only the slot's lock/play magic, individual cue, type and four occupancy masks, then recheck key and heartbeat before releasing 8000000 + ID. No new gmem allocation, pattern format, slider definition or persisted project field. Session ExtState N2N_SLOT_WATCH / status carries release count, last released ID and pending count to Core Diagnostics. Counts reset with the Lua service. Older Core versions do not display the report. Older hubs do not retire claims.

### Native inventory

Development only. No gmem writes or layout changes. The following service supplements the baseline below. Existing Lua still scans independently.

1. Check APIExists("N2N_RegistryV2") and call reaper.N2N_RegistryV2(). On failure use the existing discovery path. Never rely on leftover ExtState. Read session section N2N_CORE_REGISTRY_V2, key capabilities. Exact comma-separated tokens are inventory-v2, project-session-v1 (load hook plus project context) and component-slot-v1 (parameter name support). Only the first is guaranteed.
2. Read snapshot. Rows end with LF, fields use tabs. Header fields are V2, project session token, activation counter, publication generation and project state change count. T rows carry one-based track number and track GUID. F rows carry track number, zero-based FX index, FX GUID, rounded slot, component key, build and comma-separated capabilities. END terminates the snapshot. Check the separate generation key against the header. Reject incomplete rows. Only ordinary project tracks and top-level track FX participate.
3. Treat fields as discovery hints. Slots outside 1–512 or duplicates are diagnostic. Never assign or transfer based on them. Routine refresh is throttled to one second and may defer during playback. For an immediate comparison call N2N_RefreshRegistryNow. Revalidate the active project, activation, track GUID, FX GUID and slot before targeting anything. No snapshot grants write authority.
4. Tokens live only in this loaded Core. Switching A → B → A preserves A's token but increments activation on each observed switch. Load notifications retire the affected identity, or all identities if context is unavailable. Undo invalidates the scan without rotating the token. Closed tabs are pruned. Without project-session-v1, assume reload identity may be ambiguous. No chart or Lua editor isolation is implied.

Generic JSFX discovery reads slider 5 (parameter 4). Existing N2N filenames with Instance ID derive a lowercase key with spaces converted to hyphens. Legacy Arp and Drum classification remains a fallback. Optional future metadata uses a slider name such as N2N/1/keys/1.2/sections. One leading minus is accepted. Key, build and each capability use ASCII letters, digits, dots, underscores or hyphens, 1–64 characters each. Capabilities are comma separated, up to 96 characters total. Core lowercases fields and adds slot. No production FX metadata changed. Verify actual host parameter labels before relying on discovery.

## Session control outside gmem

**Development actions.** The 15 baseline actions below are joined by N2NCORERefreshActions and N2NCORECustomizeActions. Folder and item commands are dynamic. The action menu uses files and native commands, with no new gmem cells. HISTORY likewise uses local files.

* C:59–65, 98–107, 160–257 and N:85–106, 2140–2225. Core checks N2N_CORE_STAGE1 and N2N_CORE_TRACKS_V1 in the Lua file. N2N_CORE_STAGE1 carries command, protocol 1, gui and track-specific Topline requests. N2N_EDITOR_WINDOWS carries numbers2notes:heartbeat and focus, with analogous n2nmix keys. N publishes about once per second, Core accepts a heartbeat younger than three seconds. N2N_TOPLINE_HUB has a separate owner, heartbeat, focus and request handling. These are session channels, not durable queues.
* C:247–257 registers N2N_Start, N2N_OpenGUI, N2N_OpenTracks, N2N_ToggleGUI, N2N_CloseGUI, N2N_Quit, N2N_IsRunning, N2N_IsGUIOpen, N2N_RefreshRegistry and N2N_RefreshRegistryNow. Boolean request acceptance precedes completion. Check liveness and visibility on later defer cycles.
* C:535–550, 614–727. Prefix N2NCORE plus OpenGUI, ToggleGUI, OpenMix, OpenTopline, TrackList, Status, CloseGUI, Start, Restart, Quit, BindOpen, BindToggle, BindMix, BindTopline and BindTracks. Bind actions open shortcut dialogs. Close requires managed visible, Start requires stopped, Restart and Quit require managed running, all four require no pending launch/restart. Status and open commands remain available. The popup callback attempts disabling via MIIM_STATE. Only Windows adds WM_INITMENUPOPUP. Hook dispatch also guards unavailable actions.
* N2N_CORE_REGISTRY_V1 snapshot contains V1, tab-separated T rows (track number and GUID), F rows (track number, FX index, GUID, ARP/DRUM and ID), END. generation increments after snapshot publication. C:307–435 caches active project, state-change count and IDs. G:723–788 validates and can cache by generation but bypasses the native reader. The snapshot has no portable project ID. Do not feed unknown record kinds to existing readers.
* N2N_HARMONY_REQUEST_V1 request holds active project string and timestamp separated by a tab. The hub polls at 100 ms, defers during rendering, rejects wrong owner or age over ten seconds, and echoes request plus ok or error in reply. Topline:1100–1158 tracks failures by chord revision. Requests do not restore the chart or force Update.
* Development (13 December 2026). PublishExistingHarmony compares the master with the relative C grid by time, channel, velocity and pitch class. Accept compact grids and complete octave expansions from make_full_spectrum (10 or 11 copies per note), preserving multiplicities. A unique transposition identifies the source key. Missing evidence still permits the existing relative-only Back2Key fallback. No layout changes. The earlier equal-count check failed Absolute restoration on a 16-note source with 174 grid notes. Lua tests/render_keys.lua passed with mocked REAPER calls and the Topline 5.9 and local 6.1 readers. Live check pending. Open Topline after an Absolute F render with both grids, refresh and reopen, then compare Relative mode.

## N2N_Ecosystem_RSKennedy

Let i be slider 5, 1 to 512, and z = i − 1. Keys are JSFX-generated instance claims. They are distinct from project, track, FX and recipe identity.

| Addresses or formula | Writer → reader and meaning |
|---|---|
| 1, 2 | N writes starting swing to 2. SwingProjectMIDI reads 2 and writes effective swing to 1. Track swing effects and sequencers read 1. Topline also checks 2 and can temporarily read unnamed memory at 2 before reattaching. |
| 3000000 = H | G:76–118 → Topline and Arp. H ready, +1 note count, +2 relative tonic, +3 modal center, +4 revision modulo 1,000,000. From +10, four cells per MIDI note in pitch, adjusted start QN, true end QN, velocity order. Start advances by 0.0625 QN, floored at zero. Arp reads tonic and uses incoming MIDI for actual lane pitches. |
| 3100000 = S | G:121–208 → Arp and Topline. Ready, count, then pairs from +2 of adjusted start QN and relative pitch-class mask. Lookahead 0.09375 QN. Changed masks only. No joint completion counter with H. |
| 5000000–5000031 and 5000100 | N:545 writes groove for sequencers and Topline. 5000100 is reserved for record cue mode. Cue_Pattern_Filter_N2N reads it. No active writer confirmed in this tree. |
| 6000000 = F | G:344–447 → three sequencers, Tracks and Mix. Magic 0x4E324631, +1 revision, +2 span count, +10+i unique key or zero. +1024 through +13311 holds up to 4096 triples of start QN, end QN, section slot. |
| 6200000, 6400000, 6800000 | Single pattern mailboxes for Drum, Arp, Step respectively. Factory catalogs begin at 6300000, 6500000, 6900000. See below. |
| 6600000 and 6700000 | Full set banks for Drum/Step together and Arp separately. 6600009 is also the kit service heartbeat read by N2N_Drum_System. |
| 7000000 + 16z | Each JSFX stores magic 0x44504531, lock at +1 and playing section at +2. Cue reads current tab. Reserve 7000000–7008191. |
| 7100000, 7100200, 7100300 + type, 7100500 + z | Legacy mode base declared in Drum/Step. Global and type broadcasts plus per-instance cue. Cue writes program + 1, zero means none. Drum and Step report type 1, Arp 2. Instance overrides type then global in raw selection. Do not allocate a 512-cell mode array over broadcast slots. |
| 7500000 + 4z | JSFX → Tracks and Cue. Four occupancy masks per instance. Arp and legacy Drum bit mappings differ. Occupied patterns do not establish song usage. |
| 8000000 + i, 8100000 + z | JSFX slot claim and type report. Key ownership is checked for many requests. Avoid stale claims after deletion, duplicate IDs or tab reuse. |
| 8200000 + 4z | G:960–989 writes track number and RGB or clears stale identity. Cue:530–582 provides a fallback when the hub appears offline. |
| 8300000 + 2z | Mix:2057–2059 → sequencer editor. Key and slot + 1. Consumer checks ownership and clears the command. |
| 8320000, 8320004 + 4z | Hub heartbeat followed by JSFX → G:887–959 requests, ending at 8322051. Key, command, timestamp, payload. Lua polls at 30 ms, consumes command, checks key, age under two seconds, uniqueness and target. Commands 1 instrument, 2 hub, 3 Mix, 4 section play, 5 stop/panic, 6 pause, 7 panic, 8 stopped seek. Negative payload can signal failure. |

### Song form and cues

G polls every 250 ms or on force. It sorts regions, clips overlaps at the next start, fills interior gaps and unknown names with Default 26, splits variant families into 16 QN phrases and merges some matching neighbors. SectionSlot handles aliases, numbered families and specials. Signature covers project, spans and keys. A writer sets odd revision before writing and even after. JSFX stage a copy and recheck revision and owner before swapping. Serialized cached form can outlive the publisher. Empty, stale, over-limit and absent service need distinct handling. Exceeding the cap returns early and can leave the previous snapshot visible.

On MIDI channel 16, positive note-on and program change feed the effect’s get_tab_from_pc. CC0 supplies the start bar in applicable modes. Cue writes bank then program one tick later and uses CC119 for swing. Existing code reconciles legacy redundant cues, locks, form and live overrides. New availability must not modify this arbitration. Cue’s tagged items are useful evidence but hand-placed MIDI may lack that tag. Scan relevant active takes, cue children and routed sources, respecting mute, channel mapping, loops and item boundaries. Reject unrelated program changes. Define ambiguous routing behavior before shipping.

### Pattern traffic

* **Single pattern, G:450–648.** At each library base +0 is operation, +1 ID, +2 tab, +3…7 timing/options, +8 service heartbeat, +9 count, +10 flags, +11 timestamp, +12 key, +13 mode, +14 entry, +15 catalog revision. +16…98319 accommodates 16,384 six-cell records. Preserve effect-specific row meaning. Operations 1/4 save, 2/6/7 load paths, 5 busy, 3 data ready, 0 idle, 8/9/10 feedback. Validate owner, count, signature and acknowledgment. Library poll 100 ms. Offline or bypassed FX may never acknowledge.
* **Catalog.** Base +100000 + mode × 16384, revision then count then up to 100 records of 100 cells for length and label. Arp modes 0 Chords, 1 Split, 2 Bass. Others use 0. Odd/even publication. Two-second discovery while stopped. Files use .n2arppat, .n2drumpat and .n2steppat with corresponding N2N_*_PATTERN 1 signatures.
* **Full sets, G:1742–2474.** Bank +0 operation, +1 ID, +2 key, +3 record, +4 count, +5 result, +6 token, +7 optional drum map, +8 heartbeat. +16…22 owner, key, UI phase, fraction, command, time and protocol 3. +32 + 4z contains key, announcement time, command and request time. Drum bank also uses +2080+i status, +2600+i kit result and +3120+i capability key. Payload begins +4096. Reserve 65,544 cells there per bank, with tighter record checks including Arp’s 65,543 read limit. UI phases 1–4 are active, 5–7 success/cancel/failure. Transfer requests use 1 capture, 3 begin stage, 4 stage record, 6 commit. Drum/Step use +10 for section capacity. Lua clears this field on each request. An upgraded effect replies with 84 on capture and begin-stage. Zero indicates the original 80. N2N_DRUM_SET and N2N_STEP_SET version 2 store 84 sections after the header record. Version 1 has 80 sections and loads with four empty Turn patterns. A version 2 set requires the updated effect. N2N_ARP_SET 1 retains 128 slots. Lua coordinates dialogs, validation, timeouts, project/FX checks and stopped transport. JSFX stage and commit. Pattern set coordination is already implemented outside Core.

## N2N_Mix_Analysis_v1

Mix:1188–1201, 1541–1568 and Mix Meter:224–290. Lua disarms, publishes run token, count and mode in 0…3, section start/end seconds at 16…527, then arms. Up to 256 slots and 256 occurrences. Meter heartbeat at 1024 + 8 × (slot − 1) reports token, block counts, play state and position. Let k = 256 × (slot − 1) + occurrence − 1. Result at 4096 + 8k holds token, status, loudness, peak, samples, rate, windows and total. Extended result at 528384 + 4k holds token, peak estimate and maximum/mean reduction, ending at 790527. Results publish token last. Mix temporarily attaches to the ecosystem namespace for arranger commands. Ensure subsequent analysis reattaches correctly.

## Proposed component registration

**Approved architectural direction. No new offsets or APIs assigned.** Keep the V1 registry readable by legacy consumers. Introduce an independently detectable interface for newer effects. The transport and record layout remain open.

* Core identifies the project session, activation generation, track GUID, FX GUID and location. A JSFX advertises an open-ended component identifier, running build ID, protocol version, supported capabilities and, when applicable, pattern schema versions, slot and instance key. Lua bridges gmem if needed. The current native binary has no direct gmem interface.
* Step must work without adding a STEP case to Core. Treat the component identifier as descriptive. A previously unknown identifier advertising a supported capability and compatible schema should receive the same service. Keep Step-specific tonal maps and pattern formats in Lua and JSFX. Test registration with Step and an unfamiliar identifier using the same native binary.
* Select services by capability, such as section awareness, cue reception, pattern transfer or harmony consumption. A future effect using existing services should not require native code changes. Unknown capabilities must not grant write access. Keep legacy identification and Lua inventory fallback until parity is demonstrated.
* Treat installed source, running build and persisted data schema as three separate values. A disk update does not prove the instance changed. Verify the running build after [project reload](JSFX_UPDATE_PLAN.md). Unidentified legacy builds remain unverified. Invalidate old keys and pending commands before rebinding after a reload.
* Maintain backward readers for released @serialize layouts. Test old projects independently of manual set files. The probe’s V1/V2 signatures are experimental and unrelated to registry V1 or production pattern versions.

## Compatibility and proposed safeguards

No proven overlapping live writes were identified within the normal bounds reviewed. The larger risks are stale ownership, shared Drum/Step types and banks, and unchecked lengths. Specifically, 24,998 four-cell notes from H+10 reach S. Restoration enforces 24,997 notes and 1–8192 root markers. The direct render sender lacks the equivalent local cap. Harmony revision advances before scale publication. Lookahead clamping also loses original positions near zero. Do not infer exact future bass times from adjusted starts alone.

Proposed additive contract only. Use a capability probe, explicit project/session generation, validity, count, units, revision and expiry. Recheck identity and revision after copying. Clear validity before a switch and publish a fresh snapshot only after validation. Reject pending work from the prior generation. Old Core keeps Lua scans. Old JSFX keep existing addresses. New JSFX with no trustworthy publisher stay visually neutral and use existing musical behavior. Do not assign new offsets until all consumers and reserved strides have been checked.
## Development playback capture V1

The optional N2N_CapturePlaybackV1 call consumes a transient request in N2N_CORE_PLAYBACK_V1 under request. The envelope is session/activation|put| followed by 16 hexadecimal digits per big-endian double. No chart text, project path or pointer is included. Only the current Core session and activation are accepted. Payload order is version, chart swing, relative tonic, modal center, span count, note count, scale count, reserved zero, 32 reserved groove values, span triples, note quadruples and scale pairs. The native validator limits counts to 4096 spans, 24997 notes and 8192 scale entries. Loading another project invalidates the previous session and closed sessions are pruned. The bank exchange and playback policy are private. This entry point cannot grant ownership or change transport. No new GMEM allocations.
## Playback bank reader V1

The earlier capture-only milestone now feeds the development reader. In N2N_Ecosystem_RSKennedy, 4000000 holds the page base, 4000001 the generation, 4000002 the Hub heartbeat. Two 131072-cell pages start at 4000016 and 4131088. Each has generation, session, revision, payload size and the V1 payload above. Lua stages the alternate page while managed playback is stopped, validates readback, commits in Core and switches generation last. Each slot i uses 4300000+32*i, with offsets 0..10 for challenge, key, zero-based track, kind, reply, confirmation, session, FX position, reserved, accepted generation and bound session. The private JSFX state is never serialized. The Hub sets a transient listener for the selected destination. The Core hook checks the current session, transport, listener ticket and heartbeat before swallowing a Play command. Live production verification remains pending.

## Core V2 component discovery

The hub requires Core V2 for active project membership. It caches the decoded registry by project, generation and project revision, then checks live FX GUIDs and slots before use. A stale read gets one immediate retry while stopped. During playback or recording, routine polling defers forced rescans. Explicit operations can request a fresh inventory. Failed validation blocks musical rendering before the undo block. The Lua reference scan is diagnostic only.

Unknown component types reserve slots. Only recognized arrangers with unique valid slots receive song form keys. Assignment and retirement also check other open projects, master and input chains, nested FX and take FX. No GMEM offsets or saved formats changed.

In a 19-track REAPER project the nine-round comparison medians were 0.0004 ms for a cached lookup, 0.0069 ms with FX checks and 0.4637 ms for the Lua reference scan. These measure the diagnostic, not end-to-end hub performance.

## Boost request v1 (development, sender only)

Arp, Drum Arranger and Step draw a white bolt after OFF. Black means idle and orange means requested. No receiver, gain change, saved setting, slider or Undo action is included. One request wins across all sequencers in N2N_Ecosystem_RSKennedy. The sender uses an independent area outside the existing Hub commands.

| Cell | Meaning |
|---|---|
| 8330000 | Latest ticket counter. Atomic increment on acquisition only. Never reset or treat this alone as active. |
| A = 8330001 + 8 × (slot − 1), slots 1–512 | Ticket published last. Zero releases. Last reserved cell is 8334096. |
| A+1, +2 | Registry key and kind (1 Arp, 2 Drum, 3 Step) |
| A+3, +4 | Playback session (zero if unmanaged) and binding challenge |
| A+5, +6, +7 | Start and UI heartbeat in time_precise seconds, then protocol version 1 |

Only a positive ticket equal to the latest counter is eligible. Check both tickets again after reading the record. Release uses compare-and-clear. Reject stale, future or missing heartbeats (age must be under 0.5 seconds). Window closure or stalled redraws may leave a stale record. Expiry is required even when no explicit release arrives. A click toggles. OFF, focus or visibility loss, recording, changed slot, binding or session, or a newer ticket cancels on redraw. Only explicit activation can reacquire.

The future receiver must independently verify the live project, session, track and FX identity, registration, focus, routing and final meter. Reject unmanaged or uncertain requests. Require a fresh click after receiver startup or any safety interruption. Stay neutral during recording, render, freeze and analysis. Expiry alone cannot protect offline output.

Development checks on the Step branch compared the three sender bodies, confirmed unchanged @block and @serialize sections, and exercised 69 simulated transitions in a JS translation with mocked zero-initialized shared memory. Live JSFX compilation, docked and floating focus, close/reopen, and Windows and Mac host behavior remain unverified.

## Section matrix and Turn

The three editors, Tracks and Cue show Count-In (#) before Intro, Default centered in row two, and Solo below it. Verse, Pre and Chorus stay aligned. Turn, Bridge and Outro finish the three rows before User and special buttons. In the JSFX, Count-In sits one column left of the original Intro position. Default occupies the middle three of five columns. New instances start locked to Default. Saved locks and Follow state seed the slot when restored. Selecting Follow returns to the requested section, including Count-In.

Use T, Turn or Turnaround for the four-phrase family at IDs 80–83, MIDI program values 15–18 (zero-based). Arp shares these with its existing numbered slots. Drum and Step extend the old 80 entries, preserving IDs 0–79. Update the hub and effects together before saving a project using Turn. Older builds cannot interpret the additional section records. Turn checks earlier variations first, then the corresponding Intro and Intro A before normal Default resolution. During playback the arrow takes both endpoints from the same audio snapshot.

Windows WDL fixtures exercise all 64 visible buttons, 4,032 ordered pairs per editor, opening selection, Turn fallback and MIDI mapping, and sparse Turn D storage. Lua fixtures cover the form aliases, old and extended pattern banks, upgrade and restore. Live REAPER checks remain for fonts, clicks, playback and project reload on both platforms.

## Sequencer guides v1

Read-only display in the Arp, Drum Arranger and Step editors. The shared hub publishes the active rendered arrangement, never the unrendered draft. Check project state and the form signature at the existing form poll. Reuse the last scan on unchanged polls. Rebuild on project, revision, session, membership or form changes. Skip publication during render. No new Core API or saved FX fields.

| N2N_Ecosystem_RSKennedy cells | Fields |
|---|---|
| 6020000..6020004 | Revision (odd during write), time_precise heartbeat in seconds, session, event count (0..8192), protocol 1 |
| 6020000 + 8 × slot, slots 1..512 | Registry key, kind (Arp 1, Drum 2, Step 3), zero-based host track and FX positions, three 30-bit masks of MIDI programs/notes 0..88, reserved |
| 6025000 + 6 × event, zero-based through 6074151 | Absolute start and end QN, relative root and bass pitch classes, spelling index (0 automatic, 1..7 flats, 8..14 natural, 15..21 sharps), quality dictionary index (0 major or omitted) |

One record per attack. Never coalesce equal neighbors. Prefer rendered Nashville items. With a missing or empty chart track use the verified MIDI source with actual unadvanced timestamps and velocity tags 89 and 90, omitting extensions. Use the local form for occurrences and the edited pattern's length and half speed for repeats. Follow a matching occurrence during playback, otherwise show the first. Default previews the transport's musical span or the first musical span outside Count-In and gaps. During playback a MIDI override uses the current span when viewing the requested tab. Other unassociated tabs stay blank. Equal copies at one timestamp count once. Conflicting items at one timestamp leave a gap without suppressing later attacks. The top label shortens from full suffix to root to color. The five-pixel bass strip uses Topline colors at 68% intensity, matching the chord strip. The Arp bass field derives from track RGB 160,179,207.

Both lanes reserve space even when empty. To acquire a display, readers require an even positive revision, matching key and placement, matching playback session when managed or current form ownership otherwise, and a heartbeat younger than 1.5 seconds. A delayed heartbeat may retain previously verified harmony while its timestamp remains positive and unchanged and the revision, form, session, ownership, slot and placement still match. A handoff between managed and local form requires the same published form revision and instance key. An explicit invalidation or failed check drops the display until fresh publication. A delayed poll retains the verified dimming. While a new revision is being written, the last complete masks can still be drawn for the same verified form and owner. Unknown ownership leaves tabs undimmed. Help shows the current status and recent interruptions for 30 seconds. Combine form usage with the existing per-effect cue dictionary, routed item evidence and transient live cues. Keep Default, selection borders, locks, playback and population indicators. Stored cue scans cover active takes, normal folder and send routing, mute, MIDI channel selection/remapping, trim and QN loops. They cannot predict arbitrary MIDI transformations by other plug-ins.

Windows tests with Lua 5.4 mocks and extracted WDL EEL2 code passed for repeated attacks vs holds, slash bass, cue routing, availability, timing and stale ownership. Existing slot, ruler, pattern, backup, registry, render key and restoration fixtures passed. Additional Windows fixtures passed for A/B, Default, live override, stacked chart items and inherited Step accidentals at different subdivisions. The scroll indicators defer layout changes during a gesture. Check scrollbar dragging, wheel scrolling, new Step C4 centering, bass lane contrast, control icons and focus loss/return in the host. Windows WDL tests also cover empty lanes, delayed publication, placement and revision changes, invalidation, recovery and Arp population. A full empty Arp population scan took roughly 6 ms versus 77 ms in the portable VM. This measures the scan alone. Verify actual launch time and font rendering in REAPER. An isolated REAPER launch failed during DLL loading, so the reported focus issue remains unconfirmed. Still verify live Windows and macOS display, text fitting, routing and project switching in REAPER. Check a held 1 vs four 1 attacks, a pushed slash chord, a repeated section, a cue child and narrow windows.

## Webcast refresh

Save Webcast establishes a destination for the approved chart. Successful F7 and F8 renders refresh linked pages. Editing alone does not publish. The live and control pages have separate stable channels and use a monotonically increasing revision plus a save identifier. An older unlinked browser page needs a one-time reload. A saved project can reconnect to its previous publication on this computer through local Numbers2Notes_Webcast_v1 ExtState, provided its project path and the published file match. No project path is exposed to the browser. The count of explicitly shared Project Notes bytes lets the renderer retain that exact suffix without sharing later edits.

Windows Lua and WDL tests covered refresh, pause, restart, retry, mismatched projects, layout, arrow endpoints, lock seeding, delayed polls and writer transitions. A Node simulation checked browser revision and save-ID changes. Live REAPER focus switching and webcast timing still need host testing.

## LastDayOf26 — sequencer identities and SoundGrid sets

| Component | Legacy cue and type report | Playback and guide kind |
| --- | --- | --- |
| Drum Arranger | 1 | 2 |
| Arp | 2 | 1 |
| Step | 3 | 3 |
| Cell FX | 4 | 4 |
| SoundGrid | 5 | 5 |
| Future FX | 6 reserved | 6 reserved |

The two ID spaces retain their historical Arp/Drum ordering. These numbers do
not change the instance ID on slider 5. Core V2 reports the key `soundgrid`.
The Lua runtime includes it alongside Cell FX without creating another mixer
track. Update the directory loader and SoundGrid together. The loader checks
the slot owner and legacy type 5. A placeholder FX has no SoundGrid bank.

SoundGrid participates in stopped project backup and restore through the
6600000 mailbox, project lock and existing capture / stage / commit handshake.
Files use .n2sgset, N2N_SOUNDGRID_SET 2 and kit SoundGrid. The header contains
sliders 1–4, 6 and 9, fourteen 128-row columns (mute through color, harmony,
sync, AUTO bars and root override), then the sample directory, 128 labels and
128 sample references. Each string uses a byte count and up to three bytes
per double, low byte first. The header must fit 65544 doubles. No audio is
embedded. Keep the referenced files accessible when restoring.

Each of 84 records starts with bars, subdivision, humanize, swing, half speed,
tab flags and cell count. Sorted tuples contain index, 128 × trigger + volume,
duration and pitch. Destination identity and UI selection stay local. Loading
needs 5505024 free local words after the sample heap for staging. A reload
invalidates the transfer. Only a complete staged bank replaces live data.
The existing REAPER project serialization format is unchanged.

Windows checks: Lua 5.4 syntax, tests/sequencer_guides.lua and
tests/soundgrid_bank.lua, plus an extracted WDL EEL2 bank round trip using
simulated host strings and time. Checked interrupted capture and invalid
last-tab rejection. In a disposable REAPER project still verify type-specific
cues, guide colors, directory load, backup and restore with real samples,
missing media, and project reopen on both platforms.
