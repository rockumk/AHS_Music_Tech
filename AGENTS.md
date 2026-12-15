# Numbers2Notes development

Start with [docs/HANDOFF.md](docs/HANDOFF.md). Check the branch and working tree. Consult docs/ROADMAP.md for priorities and docs/ARCHITECTURE.md for state and lifecycle. Verify the live production ref independently of cached origin/master. Read docs/GMEM_PROTOCOL.md before changing any interface, and docs/BUILD_AND_RELEASE.md before testing or packaging. The Core guide is Extensions/N2NCore/README.md. Distinguish the audited production baseline from branch work.

## Classroom principles

* Keep music flowing. Explain necessary actions briefly. Put version details and diagnostic evidence in menu reports. Avoid repeated or technical prompts.
* Before blocking an operation identify the concrete danger or missing requirement. Continue every independent safe action. Never make an optional extension, update service, network connection or new host feature a prerequisite for existing work.
* Protect drafts, charts, MIDI, audio, patterns, automation, undo, transport, personal regions and other projects. Scope writes by live project and object identity. Warn before replacing manual work. Never force an update, save, reload or restart.
* Test both genuine failure and safe degraded operation. Preserve legacy formats and existing button order, IDs, action names and memory allocations. Review all readers before adding writers. Keep creative behavior in Lua and JSFX and shared native services general.
* CL-01 is unresolved. No speculative chart edits or state migrations in the Core foundation. Use disposable copies and separate host profiles. Never use the classroom or personal installation as a staging area.
* Keep consolidated work on an isolated branch. The creator can choose master for small low-risk updates. Pushing master invokes deployment. Keep publication, version increments, signing and binary distribution separate from development unless requested.
* Update relevant docs with the change. Record what ran, platform, failures and remaining host tests. A compile, fixture or simulation alone cannot verify REAPER behavior.
