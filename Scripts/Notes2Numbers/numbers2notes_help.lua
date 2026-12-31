-- @description numbers2notes_help
-- @version 1.0.14
-- @author Rock Kennedy
-- @noindex
-- @about
--   # numbers2notes_help
--   Numbers2Notes Support File.
-- @changelog
--   + Describe the Turnaround section color as slate purple.
--   + Restored Section Help and added a Turnaround example.
--   + Corrected chord symbols, rests, subdivisions and push examples.


local help =
{

chart_entry = [[]],

Lyric_output = "Rendered lyrics appear here.",
BIAB_output = "Use Export to BIAB to prepare a Band-in-a-Box chart.",
Onemotion_output = "Use Export to OneMotion.com for the chord player.",
Chordsheet_output = "Use Export to Chordsheet.com for a printable chart.",

Sample_song = [[
Title: First rehearsal
Writer:
BPM: 96
Meter: 4/4
Key: G
Swing: 0
Form: # I V C V C O

{#}
-   -

{I}
1       4       1/5     5

{V}
1       [4 5]   6m      4
1       4       [2m 5]  1

{C}
[1 (4 5) 6m 4]  5       4       1
1               4       [1/5 5] 1

{O}
4   5   2[1]
]],

Template = [[
Title: 
Writer: 
BPM: 
Meter: 4/4
Key: 
Swing: 
Form: # I V C V C C O

{#}
-   -

{I}


{C}


{V}


{O}


]],

Codes_out = [[See Code Help for the current header and chart commands.]],

Code_help = [[
HEADER
Put each field on its own line above the chord entry area.

Title: First rehearsal
Writer:
BPM: 96
Meter: 4/4
Key: G
Swing: 0
Form: # I V C V C O

Use a major key. For a minor song, use the relative major
and treat 6m as the tonal center. Spell flats with b, as in Bb.

FORM
The form lists sections in playback order. Reuse a section
by repeating its code. Use {V2} for a different second verse.
Quote names containing spaces in the form.

Form: I V C V2 C B C O
Form: "Spoken Intro" V C "Sax Solo" C

METER AND PULSE
Use 2/4, 3/4, 4/4, 6/8 or 12/8. N2N shows the written meter.
REAPER uses two quarter-note pulses for 6/8 and four for
12/8. A switch from 4/4 to 12/8 keeps the main pulse steady.

Place a change before the bar it affects.
=3/4                 Change meter
TS=4/4               Return to common time
=90, 6/8, 20%        Change tempo, meter and swing together

Separate combined settings with commas. Spaces are optional.
A slash chord such as 1/5 has no equals sign.

WORKFLOW
F7 opens Track Builder. Choose the chart outputs, MIDI grids
and Harmony rhythm lane there. Auto shows rhythm when the
chart contains subdivisions. F8 updates an existing setup.
Tracks opens in Song order. Sections shows the complete grid.
In Print/Web, link the selected page to publish after F7/F8.
Include Project Notes shares the entire Notes tab.
]],

Section_out = [[
						-- Count In
{#} 

						-- Section Marks	
{$1} = {Section 1}
{$2} = {Section 2}
{$9} = {Section 9}
{$A} = {Section A}
{$B} = {Section B}
{$Z} = {Section Z}



]],
Section_help = [[
SECTIONS

A section heading goes on its own line in the chord editor.
Put the chords underneath it. In the Form field, list the
sections in playback order without the braces.

Try this short example. Enter V C T V C in the Form field.

{V}
1    4    1    5

{C}
4    5    6m   1

{T}
2m   5

The two-bar Turnaround leads from the first Chorus back
into the Verse. The last Chorus ends the song. You only
need to enter the Verse and Chorus chords once.

SECTION CODES

N2N expands these short codes into section names. Colors
below identify the section buttons in the Tracks tab.
Turnaround uses slate purple in the timeline and buttons.

Mark  Section       Color    Sequencer patterns
{#}   Count-In      Gray     Dedicated
{I}   Intro         Teal     A-D
{V}   Verse         Blue     1-3, each with A-D
{P}   Pre-Chorus    Purple   1-3, each with A-D
{C}   Chorus        Red      1-3, each with A-D
{T}   Turnaround    Slate    A-D (shown as Turn)
{B}   Bridge        Yellow   A-D
{S}   Solo          Green    A-D
{O}   Outro         Teal     A-D
{M}   Middle 8      Yellow   Shares Bridge
{R}   Ramp          Purple   Shares Pre-Chorus
{D}   Drop          Gray     Dedicated
{F}   Fadeout       Gray     Dedicated
{X}   Breakdown     Gray     Dedicated
{1}   User 1        Gray     Dedicated
{2}   User 2        Gray     Dedicated
{3}   User 3        Gray     Dedicated

NUMBERED SECTIONS AND VARIATIONS

Use {V2} for a different second verse or {C3} for a
different third chorus. Include V2 or C3 in the Form field
where you want to hear the new material.

{V}, {V1} and {Verse 1} address the first Verse pattern
group. {V2} and {V3} have their own groups. Pre-Chorus and
Chorus work the same way. {R} uses Pre-Chorus 1, {R2} uses
Pre-Chorus 2 and {R3} uses Pre-Chorus 3.

The number chooses a group. A-D are variations WITHIN that
group. In a 16-bar Verse, A covers bars 1-4, B covers 5-8,
C covers 9-12 and D covers 13-16. Longer sections can reuse
variations. A dedicated slot has no separate B, C or D.

CUSTOM SECTION MARKS

You can name a section yourself. Put quotes around names
with spaces in the Form field.

Heading             Form entry          Pattern
{Sax}               Sax                 MAIN
{Interlude}         Interlude          MAIN
{Half Verse}        "Half Verse"        MAIN
{Anything at all}   "Anything at all"   MAIN

Other single-character marks include
{A} {E} {J} {K} {L} {N} {Q} {U} {W} {Y} {Z} and {4} to {9}.

Unrecognized names share MAIN. For an independent pattern,
use {1}, {2} or {3}. For example, use {1} for an Interlude
that needs its own drum part. Enter 1 in the Form field.

FOLLOWING THE SONG

N2N sends the song form to the sequencers through shared
memory (GMEM). Normal song following needs no MIDI cue track.

Follow Song      Plays the patterns assigned to the form.
Single Pattern   Plays MAIN throughout the song.
Section Lock     Keeps the chosen pattern playing.

Changing the view changes what you see. The playback mode
determines what you hear. Empty patterns can inherit from
compatible patterns in the same meter.

For manual cueing in Arp and Drum Arranger, you can create
MIDI note cues to override normal song following.
]],

Chord_help = [[
CHORD NOTATION

-     rest, no chord
1     Major Chord built on 1 (tonic - ex. C in the Key of C)
2m    Minor Chord built on scale step 2 (ex. Dm in the Key of C)
2-    Minor Chord built on scale step 2 (ex. Dm in the Key of C)
3m7   Minor 7 Chord built on scale step 3 (ex. Em7 in the Key of C)
4j7   Major 7 Chord built on scale step 4 (ex. Fmaj7 in the Key of C)
57    Dominant 7 Chord built on scale step 5 (ex. G7 in the Key of C)


STAND ALONE SYMBOLS

%         Repeat Bar (when found alone!)


CHORD OVER BASS

		Examples in the key of C:
			
			1/5     =   C chord over a G in the bass
			2m7/3   =   Dm7 over E in the bass
			5/4     =   G chord over F in the bass
			
The following codes go immediately after the root number.

CHORD NAME          CODE OPTIONS

Major               No symbol needed
Unison              u
sus2                sus2
sus2 7              sus27, 7sus2
sus2 maj7           sus2maj7, sus2j7, maj7sus2, j7sus2
sus24               sus24		
sus24 7             sus247, 7sus24
sus24 maj7          sus24maj7, sus24j7, maj7sus24, j7sus24
minor               m, -
minor add 2         madd2, -add2
minor add b2        maddb2, -addb2
minor add 4         madd4, -add4
minor 6             m6, -6
minor b6            mb6, -b6
minor 7             m7, -7
minor maj7          mmaj7, mj7, -maj7, -j7
minor 9             m9, -9
minor 11            m11, -11
minor 13            m13, -13
add 2               add2
add 4               add4
6                   6
maj7                maj7, j7
9                   9
b9                  b9
11                  11
13                  13
(sus 4)             sus
sus7                sus7, 7sus
sus47               sus47, 7sus4, 7sus
(7sus)              sus47, 7sus4, 7sus
(7sus4)             sus47, 7sus4, 7sus
sus maj7            susmaj7, susj7, maj7sus, maj7sus4, j7sus4, j7sus
sus4 maj7           susmaj7, susj7, maj7sus, maj7sus4, j7sus4, j7sus
(maj7 sus)          susmaj7, susj7, maj7sus, maj7sus4, j7sus4, j7sus
diminished          dim, o
Diminished triad    dim, o
dim7                dim7, o7
fully diminished 7  dim7, o7
half diminished 7   hdim7, %, %7
5                   5
powerchord          5
57                  57
5maj7               5maj7, 5j7
59                  59
5b9                 5b9
augmented           aug, +
+                   aug, +
augmented 7         aug7, +7, 7aug7, 7+
7 augmented         aug7, +7, 7aug7, 7+
augmented maj 7     augmaj7, augj7, +maj7, +j7, maj7aug, j7aug, maj7+, j7+
maj7 augmented      augmaj7, augj7, +maj7, +j7, maj7aug, j7aug, maj7+, j7+

]],

Rhythm_help = [[
RHYTHMIC NOTATION - BARS (4/4 examples) ------------------------------

FULL BAR
1              (full bar of 1)
 
SPLIT BAR
[1 4]          (two beats of 1 and 2 beats of 4)   
     
SPLIT BAR WITH REST
[1 -]          (two beats of 1 and 2 beats of rest)

MULTI BARS
4[5]           (four bars of 5)
2[1 4 1]       (two bars comprising three whole note triplets) 

UNEVEN SPLIT BARS 
[2(1) 4 5]     (two beats of 1, a beat of 4, and a beat of 5)
[3m 2(6m) 5]   (one beat of 3m, two beats of 6m, and a beat of 5)
[3(1) 5(6m)]   (3 eighth notes of 1, 5 eighth notes of 6m)

EVEN SEPTUPLET SPLIT BAR
[5 1 4 b7 b3 b6 b2]

MIXED SUBDIVISIONS
[1 (2m 4 5) (6m 5 4 3m) 1]
In 4/4 the four beats contain a quarter note, three triplet
eighths, four sixteenths and a final quarter note.

RHYTHMIC NOTATION - PUSHES -------------------------------------------

Put the push directly before the chord you want to start early.
Leave a space between chords. Keep the push shorter than the
preceding chord so both chords have time to sound.

1 <5           Eighth note early          (1/2 beat)
1 <<5          Sixteenth note early       (1/4 beat)
1 t<5          Eighth-note triplet early  (1/3 beat)
1 <.5          Dotted eighth early        (3/4 beat)

In 1 <5, the 1 lasts 3 1/2 beats and the 5 lasts 4 1/2 beats.
In [1 <5], the 5 starts on the "and" of beat 2.

RHYTHMIC NOTATION - SUBDIVIDING A BEAT ------------------------------

In a 4/4 bar, use four equal groups inside square brackets.
Parentheses divide one group into smaller parts.

[(1 2m) 4 5 1]        Beat 1 has two eighth notes.
[1 (6m7 -) 4 5]       Beat 2 has an eighth note and an eighth rest.
[(1 5 4) 4 5 1]       Beat 1 has three equal triplet notes.
[(2(1) 4) 4 5 1]      On beat 1, play 1 for 2/3 and 4 for 1/3.

NESTED SUBDIVISIONS
[(1 (2m 1 2m)) 4 5 1]
On beat 1, play 1 for an eighth note, then 2m, 1 and 2m as
sixteenth-note triplets. Play 4, 5 and 1 on beats 2, 3 and 4.

]],

Groove_help = [[

GROOVE NOTATION                     (express patterns override groove)

1            Whole Note Pulse
4            1/4 Note Pulse
8            1/8th Note Pulse (default)
16           16th Note Pulse
8T           1/8th Note Triplet Pulse
16T          16th Note Triplet Pulse
8.8 (55:45)           1/8th Note Pulse with a 55% / 45% swing
8.8 (55.100:45.80)    1/8th Note Pulse with a 55% / 45% swing with the first 8th at a velocity of 100 and the second at 80
8.8.8.8.8.8.8.8 (50.110:50.70 : 50.80:50.50 : 50.100:50.60 : 50.80:50.50)    Every beat of Bar with difined length and velocity


OTHER EXAMPLE GROOVES
16.16.16.16 (30:30:20:20)
16.16.16.16 (30.110:30.80.:20.100:20.70)
16.8.16 (20.60.20)
8.8.8.8.8.8.8.8 (50.120:50.70 : 50.80:50.50 : 50.100:50.60 : 50.80:50.50) 8.8.8.8.8.8.8.8 (50.110:50.70 : 50.80:50.50 : 50.100:50.60 : 50.80:50.50)

]]
}

return help
