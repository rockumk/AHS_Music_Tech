# AHS Music Tech Repository

A collection of effects and scripts primarily created for my students.  Versions for public use will likely be released in the future.


SCRIPTS

- Numbers2Notes - A Nashville Number System Chord Creation Tool
   - Import and Export Chord Charts
   - Create MIDI tracks
   - Print Chord Charts

There is a youtube video demonstrating an early version in action here:

**https://youtu.be/d9qhkUWvKKI?si=akMf5qpJ_tX5Myw2**

## ⚠️ Requirements & Setup
Before using the script, please check the list of required extensions and plugins here:

👉 **[Numbers2Notes - View Details, Installation Guide & Requirements](https://rockumk.github.io/AHS_Music_Tech/Numbers2Notes.html)**

- numbers2notes_spectrum - Creates a MIDI item containing the chord tones in all octaves.

EFFECTS

- N2N Drum Arranger - Drum sequencer tied into N2N song layout, groove, and swing.

- N2N Arp -  Advanced arpeggiator with full knowledge of your song's chord mapping, cued to the N2N song layout, groove, and swing.

- MidiOnOff - Simple Effect to turn MIDI on and OFF via MIDI

- ReaCenterMIDIpitch - Recenters MIDI pitches around a user definable center pitch.

- ReaPulse - A specialized version of RCJach's MIDI Note Beat Repeater effect.

- Swing Track MIDI - Applies swing to even eights from 0 to 100% on individual MIDI tracks.

- Swing Project MIDI - Applies swing to even eights from 0 to 100% across all tracks with the SwingTrackMIDI effect.

- Wait-A-Moment - Sets a short delay compensation for MIDI arpeggiators.

- Many more...

## Numbers2Notes development

Start with the [development handoff](docs/HANDOFF.md), then consult the [roadmap](docs/ROADMAP.md) and [architecture](docs/ARCHITECTURE.md).
See [Core](Extensions/N2NCore/README.md), [shared memory](docs/GMEM_PROTOCOL.md),
[build and release tests](docs/BUILD_AND_RELEASE.md) and [update coordination](docs/JSFX_UPDATE_PLAN.md).
