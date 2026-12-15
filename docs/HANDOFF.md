# Numbers2Notes | Start here

**14 December 2026** · Sequencers integrated from production `8a31929` onto development `50dd848`.

Open the existing checkout **work/audit** in the Codex workspace. Read [AGENTS.md](../AGENTS.md) and this page. Run `git status -sb`, `git branch -vv` and `git log -5 --oneline`. Use [dev/n2n-core-foundation](https://github.com/rockumk/AHS_Music_Tech/tree/dev/n2n-core-foundation) for development. Fetch and fast-forward the clean local branch before using the personal updaters, which read local commits. A fresh clone of GitHub master alone lacks the development work and these instructions. Recheck GitHub before integrating or publishing. A local incremental Git backup at `work/n2n-development-2026-12-14.bundle` covers development through `50dd848` before sequencer integration. Restoring requires the original f2f9cef history. It excludes the personal updater and REAPER profile.

## Three different states

| Area | [GitHub master 8a31929](https://github.com/rockumk/AHS_Music_Tech/tree/8a3192941364502d22d8a8aae24d1d1d78aefad9) | Development branch |
|---|---|---|
| Numbers2Notes | 2.0.23 with HISTORY | Same version plus absolute label and grid fix `27b9207` |
| Harmony library | Original equal-count comparison | `b0f6503` handles octave-expanded grids. Both say 1.9.73 |
| Topline | 6.2 | Development adds outward lower-corner arrows. Full-height movement and 5 px end handles from 20 displayed pixels, recalculated at 3x in the zoom loupe and again on exit. Windows Lua hit and drawing tests passed, live REAPER check pending. |
| Arp / Drum Arranger / Step | 12.4.23 / 7.8.28 / 0.1.21 | Same versions with slot wrap, cleanup coordination and 500 ms double-clicks |
| Core | Mac 0.2.0 is bundled. Windows package pending | Local x64 development DLL, V2 inventory, session tracking, slot reports and [N2N Actions](../Extensions/N2NCore/README.md#n2n-actions-development) |

**Installed copies and Git history.** The Windows profile still had 12.4.21 / 7.8.26 / 0.1.18 at integration. Use the full development updater to test the new effects. The development branch incorporates master through `8a31929`, including its unchanged release index. Before release compare against live master and preserve both the graphics and development slot changes. Keep the production ReaPack index separate.

## Next decisions and tests

1. **Protect musical work.** HISTORY is local recovery. The unresolved [CL-01 incident](ARCHITECTURE.md#incident-cl-01), project-specific chart storage and safe Update are separate. On copies, verify cancel/save failure, raw Letters drafts, tab changes, restart and old text recovery. Never use Update to test the only copy of a student's song.
2. **Confirm priorities with the creator.** [Phase 1B](ROADMAP.md#development-status) is a proposed grouping. Single-pattern dialogs, empty saves and Step map handling can proceed independently of chart protection. No new feature was authorized by this checkpoint.
3. **Test the F case.** Compare Relative and Absolute with 1 4 5, both grids, Topline reopen/refresh and Black Key Live. [Key routing](ARCHITECTURE.md#render-keys-and-live-instruments) explains the reproduced analysis tie. No Mood2Mode repair has shipped here.
4. **Release gates.** Windows simulations and selected live reports do not cover Apple Silicon or Intel macOS. Verify the new UI, transfers and upgrades on disposable profiles. Development Core has no new signed Mac build or public Windows binary.

## Where to look

* [Build, release and local updaters](BUILD_AND_RELEASE.md#development-updaters-on-this-pc) covers the personal tools outside Git. The development marker suspends automatic production installs.
* [State and lifecycle](ARCHITECTURE.md) and [gmem contracts](GMEM_PROTOCOL.md) distinguish the original audit from later changes. Use symbol names when line numbers move.
* [Roadmap](ROADMAP.md) records musical decisions, the future public home, setup and instrument choices. [JSFX update tests](JSFX_UPDATE_PLAN.md) explain why Full Recompile is unsafe for patterns.

Refresh this page at handoff with the branch, production SHA, installed differences, outstanding failures and next test. Never commit personal charts, backups or machine-specific updater state.
