# Phase 2E | Song settings and empty chart protection

The Phase 2D Windows live reopen check showed saved render, 24 chunks, 1120 cells and five linked sequencers. A different older project had no embedded draft or render. Its saved items had no MIDI notes after an update. This exposed a path that could replace existing material with an empty song.

The Hub reads RenderMode, legacy DrumCueMode and ArpCueMode with the builder recipe on project binding. Core session changes distinguish reused project pointers. Without Core, the project pointer remains the fallback. Missing or invalid modes default to Relative, drum cues every four bars and arp cues every section. Active recipe cue rows take precedence. Dormant cue tracks stay disabled. Global docking and mixer preferences remain unchanged. No new state records, GMEM addresses or DLL changes are needed.

Render mode and recipe writes check the selected project and session. Existing projects keep their N2N project extension keys. Loading and switching alone do not write settings. Changes affect the next render.

Both render entry points check the expanded form before starting undo or altering tracks. Blank input, empty sections, unmatched forms and rest-only forms show a brief hint above the render buttons. This is an empty-input safeguard, not a full chord syntax validator or a rollback for failed renders.

Windows Lua 5.4 syntax, project_settings.lua, render_keys.lua and render_commit.lua passed. Cases include A/B/A, reused project pointer, stale writes, no Core, failed writes, empty input, unmatched sections and render failure. Live GUI validation remains pending. Restart the Hub before testing. Check Relative and Absolute in separate tabs. Check the empty-input hint only on a disposable copy.
