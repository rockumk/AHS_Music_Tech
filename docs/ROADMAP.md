# Numbers2Notes | Roadmap and decisions
**16 December 2026** · [Current handoff](HANDOFF.md) · [Architecture and state](ARCHITECTURE.md) · [Protocols](GMEM_PROTOCOL.md) · [Build and test record](BUILD_AND_RELEASE.md)

## Development status

**Released on master.** Numbers2Notes 2.0.23 adds [HISTORY](ARCHITECTURE.md#chart-history) and File > Get My Chart Back! Topline 6.2 uses full-height movement in the center of wide notes. The [current version comparison](HANDOFF.md#three-different-states) matters because equal version labels can hide development changes.

**Phase 1.** Development Core and the sequencer registration changes are on the GitHub development branch. The creator reported that adding scripts and folders worked and the factory and Customize follow-up seemed good. Still verify Shift timing, reset on restart, missing picker APIs and Mac menus. See the [Core guide](../Extensions/N2NCore/README.md).

The slot 29 incident led to a development-only registration update for all three sequencers. The hub retires observed, absent owners and Core reports the results. Windows live checks passed for Arp ID reuse, simultaneous mixed-sequencer cleanup, pattern restoration on both populated duplicates and controlled Undo/Redo. Basic Windows slot protection passed with one populated and one empty tab. The live Windows Arp pattern-set round-trip passed. The creator accepted the 500 ms double-click timing on Windows. Test single-pattern and full-set save/load in Drum Arranger and Step. Review behavior on both Mac architectures before release.

**Current sequence (supersedes older phase numbers)**

1. Consolidate GitHub, the Windows development checkout and installed files. See the handoff for test coverage.
2. Core. Investigate immediate project Save, simultaneous playback, registry coverage for full backups and preset feasibility before choosing native interfaces. Keep editor and musical policy in Lua or JSFX. Plan Windows and universal Mac builds after the native changes.
3. Protect and recover. Complete exact editable chart persistence, safe Update, one-command backup of every Arp/Drum/Step bank plus chart and manifest, and evidence-based preset management. Verify backups with matching decoders. Distinguish empty banks from failed reads.
4. Creative work. Resume Boost, pickup bass, section dimming, interaction consistency, single-pattern dialogs and the remaining roadmap.

**Proposed Core menu revision.** Separate factory and personal menu roots with Top Level and Divisions. Mix Lua and action links. Only populated divisions produce separators. Support nested menus. Shift reveals Add Action and Add Folder only in personal menus, including an empty root. Retire persistent Customize. Leave script installation to ReaPackLab. Preserve existing personal items during migration. Optional menu.txt semantics remain open.

## What matters for release

**Public home before launch (creator decision, 12 December 2026).** Establish Numbers2Notes in its own repository, separate from AHS. A direct copy is acceptable. Keeping AHS_Music_Tech as a customized school distribution is an option. The public name, ownership, school overrides and update process remain open. This is a plan only. No move, deployment or publication is authorized.

Before enabling deployment, review school-specific content, redistribution rights, history, workflows, ReaPack index and source URLs, native assets, setup instructions and updater targets. Test clean public installs, school upgrades and rollback using copies. Check saved FX paths, action IDs, shortcuts, charts, presets and resource paths in older projects on both platforms. Account for users who have both feeds so they avoid duplicate Core binaries or one channel overwriting the other. Decide on any path migration separately.

The Lua hub is still the musical coordinator, including when hidden. Core 0.2.0 manages its lifecycle and caches tracks. The sequencers play and save their own patterns. Development Core supplies session identity and optional component slots. The hub still needs parity tests before switching its inventory reader. Verify menu state on macOS. Lua already computes ordered quarter-note spans and can restore harmony from rendered MIDI. Reuse those paths.

**Before a standalone public launch, review three risks.**

1. **Unresolved student chord loss.** The working chart and last-chart file can outlive a project switch. Update can begin replacing project content before the final parse. No causal link to Topline is established. Preserve original projects and text files. Run reproductions only on copies. See the [incident record](ARCHITECTURE.md#incident-cl-01).
2. **Scope of Update.** Current code deletes all project markers and regions, resets tempo markers, and can clear every media item on selected reused tracks. These are observable code paths, independent of the incident. The [Update safety plan](ARCHITECTURE.md#update-safety-plan) requires advance warning and confirmation for manual work at risk.
3. **Installation and upgrades.** The December 14 package check passed after excluding test scripts. Verify clean and upgraded installations, especially the saved last-chart resource and cross-platform Core deployment.

## Decisions since the audit

| Status | Direction |
|---|---|
| Approved design | [Extensible component discovery](GMEM_PROTOCOL.md#proposed-component-registration). Restore Step coverage and allow future compatible effects to declare capabilities without a new Core build for each type. |
| Approved separate workstream | [Project chart persistence](ARCHITECTURE.md#planned-chart-behavior). Keep the global chart for new work, persist the latest saved editable source even without rendering and protect unrelated or unsaved edits. CL-01 remains unresolved. |
| Release requirement | Deliver Windows x64 Core through the Numbers2Notes ReaPack package alongside both Mac targets. Review signing before public release. |
| Confirmed JSFX notification | Recommend a project reload for affected running effects. Only save and reload on explicit selection. Later or dismissal leaves the session untouched. |
| Approved update coordination | [ReaPackLab and Core](JSFX_UPDATE_PLAN.md#classroom-update-experience) may coordinate when both are present. One plain-language recommendation per update, no forced refresh and no dependency on network access or ReaPackLab for ordinary work. |
| Preferred approach under test | [Save and reload the project](JSFX_UPDATE_PLAN.md) after an external JSFX update. The creator’s A → D probe retained all eight steps and ran the new engine. Real sequencers and automation remain untested. |
| Compatibility requirement | Preserve older REAPER support. Use a [dedicated ruler lane](ARCHITECTURE.md#dedicated-numbers2notes-ruler-lane) only on capable hosts. Keep a shared-timeline path with selective updates. No new minimum version for this feature. |
| Exploratory | Linux x86-64 feasibility. No Linux release commitment. |

The earlier proposal to replace individual FX is superseded. Keep pattern-set transfers for creative use. Treat rendering a chart with Update and refreshing installed JSFX as separate operations.

## Core inventory and proposed division of work

The following table records the original f2f9cef audit. For implemented changes see [current development status](HANDOFF.md) and the [Phase 1 contract](GMEM_PROTOCOL.md#phase-1-branch-contract).

| Requested capability | Verified at f2f9cef | Original recommendation |
|---|---|---|
| 1. Context menus | Always inserts commands. Attempts to disable four. Windows has a second popup callback. macOS behavior is reported, unverified here. | Apply enabled states at display time and keep dispatch guards. Trace actual SWELL callbacks before adding any platform workaround. |
| 2. Actions | 15 registered actions, five shortcut dialogs, ten callable Boolean APIs. Cue is available from Lua. | Keep named IDs and existing shortcuts. Test direct invocation alongside menus. No new command needed for availability. |
| 3. Section availability | Region-derived form, pattern occupancy and live cues exist separately. No unified manual cue scan. | Lua scans relevant takes once per change, merges valid cues with song sections. JSFX handles live events instantly. |
| 4. Order and duration | Existing form has ordered, clipped, sometimes segmented spans in quarter notes. | Retain playback format. Lua can expose raw occurrences alongside it if a consumer needs exact boundaries. |
| 5. Harmony and bass | Lua publishes timed pitches, velocities and scale masks. Topline can request restoration. Arp derives lanes from incoming MIDI. | Index true chord onsets and encoded bass once per revision in Lua. Keep playback decisions in Arp. Avoid a second native music parser. |
| 6. Project and track changes | Active-tab registry, change counter, cached ID checks and forced scan. Lua explicitly bypasses it for Step. | Discover Step through shared capabilities without a hardcoded Step type. Compare against Lua before enabling the fast path. Keep fresh validation for writes. |
| 7. Isolation | Several project guards exist. Shared memory, last chart and lifecycle commands have different scopes. | Core issues a session identity per open project plus activation generation. Lua binds requests and snapshots to that identity. JSFX rejects stale data. |
| 8. Boost | Mix identifies source tracks at depth zero. No verified temporary listening service. | Attenuate competing first-layer sources only. Evaluate a transient multiplier inside existing N2N Mix Meters. |
| 9. Diagnostics | Console report with launch, status, inventory, duplicate IDs and timing. | Include selected inventory path, generation, age, capability set, last rejection and scan cost. Bound history. Exclude chart content, student names and file paths from shareable logs. |
| 10. Compatibility | V1 registry, marker strings, API probes, heartbeat, file signatures and several independent protocols. | Add an optional capability query with versioned features. Fall back independently. Never repurpose old offsets or reinterpret Step as Drum in V1. |

## Implementation notes by workstream

**Branch choice.** Establish documentation and agent instructions first. Use an isolated branch for this consolidated Core update. For small, low-risk changes the creator may choose direct work on master. A push to master triggers the distribution workflow. Branch choice alone does not authorize publishing.

**Baseline.** Use the reviewed revision. Capture fixtures, actions, package manifests, timings and project diffs. Use the dated validation evidence in BUILD_AND_RELEASE.md. Open a parallel safety workstream for CL-01 and Update ownership, with separate review and release criteria. No chart migration in the Core change.

**Native boundary.** Preserve actions. Add menu diagnostics and state refresh, capability detection, project identity and an extensible registry covering Step. Compare old and new inventories with stale IDs, missing FX and transport running. Gate on Apple Silicon menu behavior, Windows parity and correct tab attribution before switching any consumer.

**Lua integration.** Prefer the new registry only after capability and snapshot validation. Retain Lua scanning on older systems. Publish changes from one shared region/cue scan, invalidating on project, tempo, take, routing or track changes. Coalesce edit bursts. Measure idle, playback and recording with a classroom-sized project. Verify no repeated full MIDI scan per instance or audio block.

**Dimming.** Apply a strong visual dim only to known-absent sections. Keep Default exempt, order fixed and every pattern accessible. Use each effect’s existing cue dictionary and leave playback priority unchanged. A valid live cue lights immediately. Unknown or expired availability leaves controls undimmed. Verify zero changes to MIDI, serialized patterns and existing timeline indicators.

**Anticipation.** Opt in per Arp bass event in Bass and the bass side of Split only. Allow a known next chord across section boundaries, including inversions. No automatic loop wrapping initially. Proposed interaction uses a small directional arrow. Preserve timing, duration, velocity and groove. Old data defaults off. Test repeated chords, rests, loops, jumps, missing harmony and all preset, copy, undo, pattern and set paths. Prevent silent loss on export to older formats.

**Confirmed beat-one rule.** A cross-section pickup requires a playable bass event on beat 1 of the destination section. Check the effective pattern after fallback and mutes. If the part rests on beat 1, suppress the marked pickup even if bass enters on beat 2. Do not search ahead for a later entrance. Leave the destination performance unchanged. No special exception for dramatic pauses in the initial design.

**Proposed fallback for unavailable data.** If the destination harmony or effective bass pattern cannot be verified, suppress only the marked pickup. Keep this distinct from a verified rest in diagnostics.

**Boost, contingent on safety.** A small drawn white bolt follows OFF, black idle and orange active. Mutually exclusive with OFF, no Solo. Test a short-lived focus lease with a single owner identified by project, track and FX GUID. **Confirmed scope: first-layer sources only.** Leave the selected source at unity relative to its mix. Attenuate only other verified source tracks with a compatible existing N2N Mix Meter. Exclude FX returns, buses, summing folders, master, unmanaged tracks and ambiguous routes. Use Scripts/N2N Mix.lua lines 433–483 as a starting point. Depth zero alone is insufficient because pre-FX sends and some upstream tracks do not contribute to the depth count. Apply no gain to downstream stages. Post-FX sends can naturally receive a quieter source. Test a smooth temporary output multiplier that expires to unity without UI intervention. Require protection against recording, rendering and Auto Mix analysis. If safety cannot be proven, leave Boost unavailable. Never snapshot and restore faders, mute, solo or automation as a substitute. Test focus loss, floating and docked closure, FX bypass, deletion, tab change, save, crash, restart and extension unload. No production activation without a passing test.

**Release review.** Require the [compatibility matrix](BUILD_AND_RELEASE.md#acceptance-matrix), a clean upgrade and rollback, and explicit authorization for publication. Treat chord protection and any changes to destructive Update behavior as independent deliverables.

## Agreed behavior for upcoming work

* Disable unavailable macOS menu commands. Keep action dispatch guards.
* A manual cue contributes availability only to its actual recipients. A dedicated cue child affects its associated sequencer. Recompute after deletion, muting or rerouting. A stored cue remains effective across stops while valid. Live-only activation is immediate and expires on stop or project change.
* Cross-section anticipation is allowed for a known destination. An intentional opening bass rest suppresses the pickup.
* Boost only through eligible first-layer N2N source tracks with the final N2N Mix Meter. Never adjust REAPER faders. No buses, FX returns or unsupported routing.
* Windows Core installation through ReaPack is required after installation and upgrade tests. The legacy standalone Lua path is still relevant for recovery.

## Decisions requested

| Decision | Suggested starting point |
|---|---|
| Update scope | Warning and confirmation are agreed. Reserve track, folder, routing and FX setup for Setup & Render? Offer to keep the complete project tempo and time-signature map together? |
| Boost | First-layer scope settled. Audition −9 dB as a starting point. Final attenuation remains open. |

## Deferred work and proposals

### Pattern files and Step track setup

- When saving an empty pattern, tell the user it is empty and offer to save the suggested pattern instead.
- Use the improved centered script dialog for single-pattern saves and file selection.
- Save the MIDI note map with N2N Step patterns and offer the same map replacement choices on load as N2N Drum Arranger.
- Verify the reported wrong Step dropdown on new tracks. Build_Single_Track already calls SelectDrumMap with the header key on new type 42 tracks. Test F → 06 F.txt in both modes and confirm an existing custom map survives Update.
- Development now includes Step 0.1.21 with slider 21 for global octave transpose (−3 to +3) and ruler transposition. Clarify any additional global semitone need and check for double transposition with Back2Key.

### Setup and maintenance proposal

The creator accepts guided installation with explicit confirmation. Aim for a usable setup without an account. A standalone helper could install Core initially and later be launched from Extensions. Keep platform-specific downloads, checksums, versions and instructions in a maintained manifest. Reuse ReaPack and ReaPackLab where available. The personal Python updaters are development tools, not a public installer. Verify licensing, signed downloads, library placement, offline behavior and school permissions before distribution.

* Evaluate a **basic JSFX setup** using chmaha drum families and synths. Existing drum maps include Busk Stop, Captain's Kit, Goldibops, Led Head and Scoring Synth. Synth choices include Scoring Synth, Sound Blasted! and Major General MIDI. Audition sounds and test actual map, preset, sample library and routing availability on both platforms.
* Keep MONSTER Drums and Surge XT as preferred enhanced candidates. Vital is still configured for Topline and both Live defaults. An optional Vital path and a new lead preset are proposals. Instrument selection remains open. Use fallbacks for new tracks, ask before substituting on existing projects.
* Prefer capability checks over requiring every plugin. Monitor on setup, project activation and relevant changes, with infrequent idle checks. Avoid repeated temporary-track probes. Keep optional failures quiet and offer guided repair. Preserve deliberate bypasses, custom instruments and unrelated projects. See [current audition behavior](ARCHITECTURE.md#audition-track).
* A school profile could customize the future independent public repository described above. No installer, profile, dependency policy or repository move has been implemented by this checkpoint.

### Other proposals

**Deferred · N2N FX Sequencer (working title).** Outside the current development sequence. Revisit only when the creator requests it. Explore an audio JSFX inspired by [Saike SEQS](https://github.com/JoepVanlier/JSFX/blob/master/SequencedFX/SequencedFX.jsfx). Use a Drum Arranger-style section grid with one effect per row. Painted spans engage the effect and the bottom panel edits the selected effect. Consider shared song form, cues and pattern services through capability discovery. The bottom panel sets the effect controls for the selected row. Reuse the velocity bars for one parameter per effect that can vary independently per painted block. Label the bars with the parameter and display its musical units. For example, Retrigger blocks could use different beat divisions while sharing the other row settings. Decide whether the parameter is fixed per effect or selectable per row. Concept only. Review dependency notices and retain applicable credits if adapting source.

**Proposal for review · N2N Mix dynamics lane.** Optionally display the song-wide intensity row as colored regions in a separate ruler lane. Merge adjacent equal values. Use **Crescendo** for increasing intensity and **Decrescendo** for decreasing intensity. For narrow regions, **Cresc.** and **Decresc.** are optional abbreviations. Omit directional arrows for readability. Keep Mix authoritative. This view must never change automation. Before enabling, scope all section readers and layout checks to the song lane, test mixed installations and verify interaction with region-based rendering. On older hosts retain the existing Mix display without adding regions to the shared timeline. No implementation approved.

**Deferred only.** Shared chord labels over Arp/Drum, Step chord tones and bass strips on all three should suppress absent sections. Blocks would share the left pane with Numbers and Letters, with a horizontal lane, variable durations, drag/resize, Z zoom, chord and section audition, visual form and lossless round trips. Explore an original design lab and reusable Lua/JSFX drawing routines separately. Keep first-occurrence button ordering deferred. Investigate Mood2Mode Black Key Live recalculation separately. None is included in this implementation request.
