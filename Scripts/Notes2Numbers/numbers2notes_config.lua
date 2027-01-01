-- @description numbers2notes_config
-- @version 1.7.15
-- @noindex
-- @author Rock Kennedy
-- @about
--   Configuration file for Numbers2Notes.
--   Contains Plugin Source URLs and the Master Track Layout.
-- @changelog
--   + Use the shared track palette, including pure red for Chord tracks.
--   + Default N2N Step Sequencer track, appended for saved recipe compatibility.
--   + Added N2N Topline Output Option

local config = {}

-- N2N Dynamics: zero-based instrument source, -1 = traditional dynamics without instrument-specific timbre.
-- Unknown synth patches must be classified by the musician in N2N Mix.
config.performance_dynamics_types = {[41]=-1,[21]=-1,[22]=-1,[16]=-1,[17]=-1,[20]=6,[31]=1,[42]=-1}


-- 1. PLUGIN SOURCES (Instructions/Links)
config.pluginsources = {
    [1] = "Included with Reaper (Cockos/Stillwell). No additional download needed.",
    [2] = "ReaPack: 'ReaTeam Scripts' repository.",
    [3] = "N2N JSFX: install from AHS Music Tech via ReaPack (includes Dynamics Lite and Mix Meter).",
    [4] = "ReaPack: 'Geraint's JSFX' repository. URL: https://github.com/geraintluff/jsfx-pad-synth",
    [5] = "ReaPack: 'Saike Tools' repository. URL: https://raw.githubusercontent.com/JoepVanlier/JSFX/master/index.xml",
    [6] = "Reapack: 'StevieKeys JSFX'. URL: https://raw.githubusercontent.com/Steviekeys/StevieKeys_JSFX2/master/index.xml",
    [7] = "ReaPack: 'Tukan Studios' repository. URL: https://raw.githubusercontent.com/TukanStudios/TUKAN_STUDIOS_PLUGINS/main/index2.xml",
    [8] = "Surge XT (Free Synth): https://surge-synthesizer.github.io/",
    [9] = "Airwindows (Calibre, Isolator, Holt, Tube, Drive): https://www.airwindows.com/",
    [10] = "Pro Punk Drums: https://www.propunkstudio.com/product/pro-punk-drums/",
    [11] = "STFU (Volume Shaper): https://zeeks.app/",
    [12] = "Keyzone Classic: https://plugins4free.com/plugin/2848/",
    [13] = "Drum8: https://audiolatry.gumroad.com/l/drum8",
    [14] = "Drum8: https://audiolatry.gumroad.com/l/drumtastic",
    [15] = "MT Power Drumkit2: https://www.powerdrumkit.com/download76187.php",
    [16] = "Vital: https://vital.audio/#getvital",
	[17] = "Chmaha's Airwindows Ports: https://github.com/chmaha/airwindows-JSFX-ports/raw/main/index.xml",
    [18] = "Sixth Sample Deelay: https://sixthsample.com/deelay/",
    [19] = "OMG Instruments BlueARP: https://omg-instruments.com/wp/?page_id=46",
	[20] = "Librearp: https://librearp.gitlab.io/download/",
	[21] = "https://drive.google.com/drive/folders/1z-N4sRaZBm2rlbc7fyfoCQB2Jkc57TNT?usp=sharing",
	[22] = "https://drive.google.com/drive/folders/1GnEYhEyXL7VYmq1IJ2xdkWSCI_HuEW9-?usp=sharing",
    [23] = "Chmaha DSP Ports: https://github.com/chmaha/DSP-Ports-JSFX/releases",
	[99] = "Unknown Source."
}

config.vsti_drum_options = {
    { selection_label = "MONSTER Drums", family="MONSTER Drums", search = "VSTi: MONSTER Drums v3", preset = "", pluginsources = 10 },
    { selection_label = "Pro Punk Drums", search = "VST3i: Pro Punk Drums", preset = "Pro Punk Drums", pluginsources = 10 },
    { selection_label = "Drum8", search = "Drum8", preset = "Drum8", pluginsources = 13 },
    { selection_label = "Drumtastic", search = "Drumtastic", preset = "Drumtastic", pluginsources = 14 },
    { selection_label = "MT Power Drum Kit 2", search = "MT Power Drum Kit 2", preset = "MT Power Drum Kit 2", pluginsources = 15 },
    { selection_label = "Select Other...", search = "", preset = "", pluginsources = 0 }
}


-- Stable map identity, independent of catalog sort order and native presets.
config.default_drum={selection_label="[POP] 10 Teffy's Kit",preset="MONSTER Drums - [POP] 10 Teffy's Kit",
    map="MONSTER Drums - [POP] 10 Teffy's Kit.txt"}
config.drum_preset_options={config.default_drum}
-- Reuse the time-sliced MIDI note-name scan instead of duplicating the library.
function config.setDrumCatalog(instruments,byFamily)
    config.vsti_drum_options=instruments
    config.drum_preset_options={}
    for _,instrument in ipairs(instruments) do
        for _,kit in ipairs(byFamily[instrument.family] or {}) do
            table.insert(config.drum_preset_options,kit)
        end
    end
end

config.vsti_synth_options = {
    { selection_label = "Surge Sustained", search = "CLAP: Surge XT", preset = "N2N_Ambient2", pluginsources = 8 },
    { selection_label = "Surge Pops", search = "CLAP: Surge XT", preset = "N2N_Delay Pops 2", pluginsources = 8 },
    { selection_label = "Surge Plucks", search = "CLAP: Surge XT", preset = "N2N_Plucks", pluginsources = 8 },
    { selection_label = "December Synth", search = "JS: December Synth", preset = "", pluginsources = 7 }, 
    { selection_label = "DecentSampler", search = "DecentSampler", preset = "", pluginsources = 7 },
    { selection_label = "Keyzone Classic", search = "Keyzone Classic", preset = "N2N Default", pluginsources = 12 },
    { selection_label = "POLY 24", search = "JS: POLY 24", preset = "", pluginsources = 7 },
    { selection_label = "Vital", search = "VST3i: Vital", preset = "", pluginsources = 16 },
    { selection_label = "WTFM Synth", search = "JS: WTFM Synth", preset = "", pluginsources = 7 },
    { selection_label = "Scoring Synth", search = "JS: Scoring Synth (Fluidsynth + GeneralUser GS port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Sound Blasted!", search = "JS: Sound Blasted! (FluidSynth port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Major General MIDI", search = "JS: Major General MIDI (Sonivox EAS port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Select Other...", search = "", preset = "", pluginsources = 0 }
}

config.vsti_bass_options = {
    { selection_label = "Surge Bass", search = "CLAP: Surge XT", preset = "N2N_Bass", pluginsources = 8 },
    { selection_label = "Surge Blips", search = "CLAP: Surge XT", preset = "N2N_Blips", pluginsources = 8 },
    { selection_label = "Surge Sustained", search = "CLAP: Surge XT", preset = "N2N_Ambient2", pluginsources = 8 },
    { selection_label = "Surge Plucks", search = "CLAP: Surge XT", preset = "N2N_Plucks", pluginsources = 8 },
    { selection_label = "December Synth", search = "JS: December Synth", preset = "", pluginsources = 7 }, 
    { selection_label = "DecentSampler", search = "DecentSampler", preset = "", pluginsources = 7 },
    { selection_label = "Keyzone Classic", search = "Keyzone Classic", preset = "N2N Default", pluginsources = 7 },
    { selection_label = "POLY 24", search = "JS: POLY 24", preset = "", pluginsources = 7 },
    { selection_label = "Vital", search = "VST3i: Vital", preset = "", pluginsources = 16 },
    { selection_label = "WTFM Synth", search = "JS: WTFM Synth", preset = "" , pluginsources = 7 },
    { selection_label = "Yutani Mono Bass Synth", search = "JS: Yutani Mono Bass Synth", preset = "", pluginsources = 5 },
    { selection_label = "Scoring Synth", search = "JS: Scoring Synth (Fluidsynth + GeneralUser GS port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Sound Blasted!", search = "JS: Sound Blasted! (FluidSynth port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Major General MIDI", search = "JS: Major General MIDI (Sonivox EAS port) by chmaha", preset = "", pluginsources = 23 },
    { selection_label = "Select Other...", search = "", preset = "", pluginsources = 0 }
}

config.vst_fx_options = {
    { selection_label = "Blue Lexikan S2", search = "JS: Blue Lexikan S2", preset = "", pluginsources = 7 },
    { selection_label = "Bricastic2", search = "CLAP: Bricastic2", preset = "", pluginsources = 17 },
    { selection_label = "Deelay", search = "CLAP: Deelay", preset = "", pluginsources = 18 },
    { selection_label = "Delay Machine2", search = "JS: Delay Machine2", preset = "", pluginsources = 7 },
    { selection_label = "Lava Reverb", search = "JS: Lava Reverb", preset = "", pluginsources = 5 },
    { selection_label = "Lexican 2", search = "JS: Lexican 2", preset = "", pluginsources = 7 },
    { selection_label = "Matrix Delay S2", search = "JS: Matrix Delay S2", preset = "", pluginsources = 7 },
    { selection_label = "Red Lexikan S2", search = "JS: Red Lexikan S2", preset = "", pluginsources = 7 },
    { selection_label = "Select Other...", search = "", preset = "", pluginsources = 0 }
}

-- Keep the V1 row order. New recipes start with a second shared FX row,
-- exactly like pressing + and choosing the delay.
function config.addDelayReturn(rows,copy)
    for i,tr in ipairs(rows) do
        if tr.type==30 then
            local delay=copy(tr)
            delay.is_clone=true
            delay.active=true -- Create the return with silent sends.
            delay.divider_before=false
            delay.Tr_divider_before=false
            delay.vst_choice=copy(config.vst_fx_options[7])
            table.insert(rows,i+1,delay)
            return
        end
    end
end

function config.returnRole(name)
    name=(name or ""):lower()
    if name:find("delay",1,true) or name=="deelay" then return "Delay" end
    if name:find("rev",1,true) or name:find("lexi",1,true) or name=="bricastic2" then return "Reverb" end
    return "FX"
end

-- Only initialize the verified dry controls on new default returns.
function config.initializeReturn(r,track,fx,search)
    local settings
    if search=="JS: Red Lexikan S2" then settings={["dry mix %"]=0}
    elseif search=="JS: Matrix Delay S2" or search=="Matrix Delay S2" then
        settings={["mix dry left"]=-60,["mix dry right"]=-60}
    else return true end
    for i=0,r.TrackFX_GetNumParams(track,fx)-1 do
        local ok,name=r.TrackFX_GetParamName(track,fx,i,"")
        local key=ok and name:lower():gsub("^%s*%-?%s*",""):gsub("%s+$","")
        local target=settings[key]
        if target and r.TrackFX_SetParam(track,fx,i,target) and
           math.abs(r.TrackFX_GetParam(track,fx,i)-target)<.001 then settings[key]=nil end
        if not next(settings) then return true end
    end
    return false
end

config.letter_render_key = {
    { selection_label = "C", transpose = 0, flat = false },
    { selection_label = "C#", transpose = 1, flat = false },
    { selection_label = "Db", transpose = 1, flat = true },
    { selection_label = "D", transpose = 2, flat = false },
    { selection_label = "D#", transpose = 3, flat = false }, 
    { selection_label = "Eb", transpose = 3, flat = true },
    { selection_label = "E", transpose = 4, flat = false },
    { selection_label = "F", transpose = 5, flat = false },	
	{ selection_label = "F#", transpose = 6, flat = false },
    { selection_label = "Gb", transpose = 6, flat = true },
    { selection_label = "G", transpose = 7, flat = false },	
	{ selection_label = "G#", transpose = 8, flat = false },
    { selection_label = "Ab", transpose = 8, flat = true },	
    { selection_label = "A", transpose = 9, flat = false },	
	{ selection_label = "A#", transpose = 10, flat = false },
    { selection_label = "Bb", transpose = 10, flat = true },		
    { selection_label = "B", transpose = 11, flat = false }	
}

config.audiochoice = {
    { selection_label = "Audio ##", mix_role = 11, mix_model = -1 },
    { selection_label = "Ac. Guitar Audio ##", mix_role = 5, mix_model = 2 },
    { selection_label = "Elec. Guitar Audio ##", mix_role = 5, mix_model = 8 },
    { selection_label = "Bass Audio", mix_role = 4, mix_model = 6 },
    { selection_label = "Drums Audio", mix_role = 3, mix_model = 1 },
    { selection_label = "Piano Audio", mix_role = 5, mix_model = 4 },
    { selection_label = "BG Vocals ##", mix_role = 6, mix_model = 3 },
    { selection_label = "Lead Vocals", mix_role = 1, mix_model = 3 },
    { selection_label = "Lead Guitar ##", mix_role = 2, mix_model = 8 },
    { selection_label = "Rhythm Guitar ##", mix_role = 5, mix_model = 8 },
    { selection_label = "Percussion ##", mix_role = 3, mix_model = 1 },
    { selection_label = "Strings ##", mix_role = 9, mix_model = 5 },
    { selection_label = "Synth Pad ##", mix_role = 9, mix_model = -1 },
    { selection_label = "Secondary Accompaniment ##", mix_role = 7, mix_model = -1 },
    { selection_label = "Sound Effects ##", mix_role = 10, mix_model = -1 },
    { selection_label = "Lead Instrument ##", mix_role = 2, mix_model = -1 },
    { selection_label = "Traditional Arp ##", mix_role = 8, mix_model = -1 },
    { selection_label = "Upright Bass ##", mix_role = 4, mix_model = 7 },
    { selection_label = "Brass ##", mix_role = 2, mix_model = 0 },
    { selection_label = "Flute ##", mix_role = 2, mix_model = 11 },
    { selection_label = "Clarinet ##", mix_role = 2, mix_model = 10 },
    { selection_label = "Piano Lead ##", mix_role = 2, mix_model = 4 }
}


config.mode_options = {"Arpeggiated - N2N Arp", "Sustained", "N2N Drum Arranger", "LibreArp", "Saike MIDI Arp", "Blue ARP" }
config.drum_arp_mode_options = {"On/Off", "Every Section", "Every 4 Bars"}


-- "Default Template" Recipe
-- Keep existing instrument indices and the final custom selection intact.
local step_choice
local grand={selection_label="MONSTER Grand",search="VST3i: MONSTER Grand v1",preset="",pluginsources=0}
for _,list in ipairs({config.vsti_synth_options,config.vsti_bass_options}) do
    table.insert(list,#list,grand)
    local seen={}
    for _,opt in ipairs(list) do
        if opt.search=="VST3i: Vital" then opt.preset="N2N Vital Default" end
        if opt.search=="CLAP: Surge XT" then seen[opt.preset]=true end
    end
    for _,alias in ipairs({"N2N Crisp Noise Brass","N2N_Ambient","N2N_Ambient2","N2N_Bass 1",
        "N2N_Bass","N2N_Blips","N2N_Chill","N2N_Chords","N2N_Delay Pops 2","N2N_Distort",
        "N2N_Like","N2N_Pie","N2N_Plucks","N2N Step"}) do
        if not seen[alias] then
            local opt={selection_label="Surge "..alias:sub(5),search="CLAP: Surge XT",preset=alias,pluginsources=8}
            table.insert(list,#list,opt)
            if alias=="N2N Step" and list==config.vsti_synth_options then step_choice=opt end
        end
    end
end

config.track_recipe = {
  { type = 0, ItemLabel = "Region Markers        Example:    Intro   Verse   Chorus   Verse   Chorus   Chorus    Outro", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = true, single = true, addchain = false },
  { type = 1, ItemLabel = "Nashville Number System Chord Chart                      Example in A:    1     4Maj7      2m7        5", IndentMIDI = -1, divider_before = true, Tr_divider_before = false, active = true, single = true, addchain = false  },
  { type = 6, ItemLabel = "Letter Based Chord Chart - Absolute                      Example in A:    A     DMaj7      F#m7       E", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = true, single = true, addchain = false  },
  { type = 5, ItemLabel = "Letter Based Chord Chart - Relative (Always C)           Example in A:    C     FMaj7      Dm7        G", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = false, single = true, addchain = false  },
  { type = 4, ItemLabel = "Letter Based Chord Chart - User Selection", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = false, single = true, vst_choice = config.letter_render_key[11], vst_list = config.letter_render_key, addchain = false },     -- ADD letter_render_key Select here!!!
  
  
  { type = 15, ItemLabel = "Relative Background Grid (C Major)         Useful for displaying all chord tones when used as a background track in the MIDI editor.", IndentMIDI = -1, divider_before = true, Tr_divider_before = false, active = true, single = true, addchain = false },
  { type = 7, ItemLabel = "Absolute Background Grid (Actual Key)", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = true, single = true, addchain = false },
  
  { type = 41, ItemLabel = "N2N Topline", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_synth_options[8], vsti_list = config.vsti_synth_options, addchain = true },
  
  { type = 21, ItemLabel = "Black Key Live", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_synth_options[8], vsti_list = config.vsti_synth_options, addchain = true },
  { type = 22, ItemLabel = "White Key Live", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = true, single = false, vsti_choice = config.vsti_synth_options[8], vsti_list = config.vsti_synth_options, addchain = true },
  
  
  -- INDENT THESE TO SHOW THEY GO TOGETHER
  
  -- TYPE SELECT Relative (default) | Absolute
  
  { type = 16, ItemLabel = "Chords", IndentMIDI = 0, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_synth_options[1], vsti_list = config.vsti_synth_options, mode = config.mode_options[2], addchain = true },
  { type = 16, ItemLabel = "Chords", IndentMIDI = 1, divider_before = false, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_synth_options[2], vsti_list = config.vsti_synth_options, mode = config.mode_options[1], addchain = true },
  { type = 17, ItemLabel = "Chords and Bass", IndentMIDI = 1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = grand, vsti_list = config.vsti_synth_options, mode = config.mode_options[1], addchain = true},
  { type = 20, ItemLabel = "Bass", IndentMIDI = 1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_bass_options[3], vsti_list = config.vsti_bass_options, mode = config.mode_options[2], addchain = true },
  { type = 20, ItemLabel = "Bass", IndentMIDI = 1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_bass_options[1], vsti_list = config.vsti_bass_options, mode = config.mode_options[1], addchain = true },

  
  -- END INDENTATION
  
  { type = 31, ItemLabel = "N2N Drum Arranger - N2N Swing and Groove integration", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = config.vsti_drum_options[1], vsti_list = config.vsti_drum_options, preset_choice = config.default_drum, preset_list = config.drum_preset_options, addchain = true },
  { type = 32, ItemLabel = "Create Cues for all N2N Drum Arranger tracks", IndentMIDI = -1, divider_before = true, Tr_divider_before = false, active = true, single = true, drum_arp_mode = config.drum_arp_mode_options[3], addchain = false },
  { type = 33, ItemLabel = "Create Cues for all N2N Arp tracks", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = true, single = true, drum_arp_mode = config.drum_arp_mode_options[3], addchain = false },
  
  { type = 99, ItemLabel = "Empty Tracks for Audio", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, audio_choice = config.audiochoice[1], audio_list = config.audiochoice, addchain = true },
	
  { type = 30, ItemLabel = "Shared FX with Sends on all N2N channels", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, vst_choice = config.vst_fx_options[8], vst_list = config.vst_fx_options, addchain = false },
  { type = 42, ItemLabel = "N2N Step Sequencer", IndentMIDI = -1, divider_before = true, Tr_divider_before = true, active = true, single = false, vsti_choice = step_choice, vsti_list = config.vsti_synth_options, addchain = true },
  { type = 43, ItemLabel = "N2N SoundGrid", IndentMIDI = -1, divider_before = false, Tr_divider_before = false, active = false, single = false, addchain = true }
  
  
  

  
  
}



-- =========================================================================================
-- MASTER TRACK TEMPLATE CONFIGURATION
-- =========================================================================================
-- [1] = Track Name (String). ("REPLACEFX" inserts Synth name, "##" inserts instance number)
-- [2] = Show in TCP? (Boolean). True = Visible in Track Control Panel, False = Hidden.
-- [3] = Show in MCP? (Boolean). True = Visible in Mixer Control Panel, False = Hidden.
-- [4] = Clear Items? (1 = yes and 0 = no).
-- [5] = FX Chain (Table). { "Name", Enabled(bool), "Preset", SourceID }
-- [6] = Sends (Table). Keep as {} -- The Compiler routes these automatically!
--[7] = Is MIDI? (Legacy integer, safe to ignore).
-- [8] = Track Color (Table). { R, G, B }
-- [9] = Initial gain (linear multiplier: 1.0 = 0 dB, 0.5 = -6 dB).
--       MCP-visible new tracks apply this in the final N2N Mix JSFX, not the fader.
--       Hidden MIDI/chart tracks keep their original fader values; rebuilds preserve existing mixes.
-- =========================================================================================

-- Example of the new condensed format:
-- [0] = {"N2N Chord MIDI Source", true, false, 1, {}, {}, 1, {107, 138, 145}, 0},


config.track_table = {
    [1] = {
        [1] = {"N2N Nashville # Chart", true, false, 1, { 
            {"SwingProjectMIDI", true, nil, 0}
        }, {}, 0, {150, 150, 150}, 0}
    },
    [6] = {
        [1] = {"N2N Letter Chart", true, false, 1, {}, {}, 0, {150, 150, 150}, 0}
    },
    [5] = {
        [1] = {"N2N Rel. Letter Chart", true, false, 1, {}, {}, 0, {150, 150, 150}, 0}
    },
	[4] = {
        [1] = {"N2N Pref. Letter Chart", true, false, 1, {}, {}, 0, {150, 150, 150}, 0}
    },
    [7] = {
        [1] = {"N2N Abs. Bckgrd Grid", true, false, 1, {}, {}, 0, {150, 150, 150}, 0}
    },
    [15] = {
        [1] = {"N2N Rel. Bckgrd Grid", true, false, 1, {}, {}, 0, {150, 150, 150}, 0}
    },

	[41] = {
		[1] = {"N2N Topline", true, true, 0, {
            {"JS: N2N Topline Open.jsfx", true, nil, 3},
            {"REPLACEFX", true, "N2N Vital Default", 0}
        }, {}, 0, {207, 179, 160}, 0.75}
    },	
	
	[21] = {
		[1] = {"Black Key Live", true, true, 0, {
            {"JS: Mood2Mode", true, nil, 0},
            {"JS: Back2Key_N2N.jsfx", false, nil, 3},
            {"REPLACEFX", true, "N2N Vital Default", 0}
        }, {}, 0, {207, 179, 160}, 0.75}
    },	
    [22] = {
		[1] = {"White Key Live", true, true, 0, {
            {"JS: Mood2Mode", true, nil, 0},
            {"JS: Back2Key_N2N.jsfx", false, nil, 3},
            {"REPLACEFX", true, "N2N Vital Default", 0}
        }, {}, 0, {207, 179, 160}, 0.75}
    },
    [16] = {[0] = {"N2N Chord MIDI Source", true, false, 1, {}, {}, 1, {107, 138, 145}, 0},
        [1] = {"N2N Arp Chord ##", true, true, 0, {
            {"JS: N2N Arp.jsfx", true, nil, 3},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.85},
        [2] = {"N2N Sust. Chord ##", true, true, 0, {
            {"Chords_Assign_N2N.jsfx", true, nil, 3},
            {"ReaCenterMIDIpitch", false, nil, 3},
            {"ReaPulsive-8ths", false, nil, 3},  
            {"SwingTrackMIDI", true, nil, 3},
            {"ThisTriggersThat", false, nil, 3},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.75},
        [3] = {"N2N DrumA. Chord ##", true, true, 0, {
            {"JS: N2N Drum Arranger", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.4},	
        [4] = {"N2N LibreA. Chord ##", true, true, 0, {
            {"VST3i: LibreArp", true, nil, 20},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.4},[5] = {"N2N SaikeMA. Chord ##", true, true, 0, {
            {"JS: Saike MIDI Arp", true, nil, 5},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.4},	
        [6] = {"N2N BlueA. Chord ##", true, true, 0, {
            {"VSTi: BlueARP", true, nil, 19},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {160, 198, 207}, 0.4}		
    },
    [17] = {
        [0] = {"N2N MIDI Source", true, false, 1, {}, {}, 1, {207, 160, 170}, 0}, 
        [1] = {"N2N Arp Chord-Bass ##", true, true, 0, {
            {"JS: N2N Arp.jsfx", true, nil, 3},  
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.50},
        [2] = {"N2N Sust. Chord-Bass ##", true, true, 0, {
            {"HeadStart", true, nil, 3},
            {"ReaCenterMIDIpitch", false, nil, 3},
            {"ReaPulsive-8ths", false, nil, 3},  
            {"SwingTrackMIDI", true, nil, 3},
            {"ThisTriggersThat", false, nil, 3},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.4},
        [3] = {"N2N DrumA. Chord-Bass ##", true, true, 0, {
            {"JS: N2N Drum Arranger", true, nil, 3},  
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.4},
        [4] = {"N2N LibreA. Chord-Bass ##", true, true, 0, {
            {"VST3i: LibreArp", true, nil, 20},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.4},
        [5] = {"N2N SaikeMA. Chord-Bass ##", true, true, 0, {
            {"JS: Saike MIDI Arp", true, nil, 5},  
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.4},
        [6] = {"N2N BlueA. Chord-Bass ##", true, true, 0, {
            {"VSTi: BlueARP", true, nil, 19},  
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACE PRESET", 0}
        }, {}, 0, {198, 160, 207}, 0.4}
    },
    [20] = {
        [0] = {"N2N Bass MIDI Source", true, false, 1, {}, {}, 1, {107, 122, 145}, 0},
        [1] = {"N2N Arp Bass ##", true, true, 0, {
            {"JS: N2N Arp.jsfx", true, nil, 3},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 0.65},
        [2] = {"N2N Sust. Bass ##", true, true, 0, {
            {"Bass_Assign_N2N.jsfx", true, nil, 3},
            {"ReaCenterMIDIpitch", false, nil, 3},
            {"ReaPulsive-8ths", false, nil, 3},  
            {"SwingTrackMIDI", true, nil, 3},
            {"ThisTriggersThat", false, nil, 3},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 1.55},
        [3] = {"N2N DrumA. Bass ##", true, true, 0, {
            {"JS: N2N Drum Arranger", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 1.3},[4] = {"N2N LibreA. Bass ##", true, true, 0, {
            {"VST3i: LibreArp", true, nil, 20},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 1.0},	
        [5] = {"N2N SaikeMA Bass ##", true, true, 0, {
            {"JS: Saike MIDI Arp", true, nil, 5},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 1.0},
        [6] = {"N2N BlueA. Bass ##", true, true, 0, {
            {"VSTi: BlueARP", true, nil, 19},
			{"JS: Back2Key_N2N.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {160, 179, 207}, 1.0}
    },
    [43] = {
        [1] = {"N2N SoundGrid ##", true, true, 0, {
            {"JS: N2N SoundGrid.jsfx", true, nil, 3}
        }, {}, 0, {160,198,207}, 1.0}
    },
    [42] = {
        [1] = {"N2N Step ##", true, true, 0, {
            {"JS: N2N Step.jsfx", true, nil, 3},
            {"REPLACEFX", true, "REPLACEPRESET", 0}
        }, {}, 0, {185, 160, 207}, 0.85}
    },
    [31] = {
        [1] = {"N2N Drums REPLACEFX ##", true, true, 0, {
            {"JS:N2N Drum Arranger.jsfx", true, "REPLACEPRESET", 0},
            {"REPLACEFX", true, nil, 0},
			{"JS: 32_to_2_Downmix_N2N", true, nil, 0},
			{"JS: Cue_Pattern_Filter_N2N", true, nil, 0},
            {"JS:Violet Envelope Shaper S2", false, nil, 7}
        }, {}, 0, {144, 144, 144}, 2.30}
    },
	[30] = {
		[1] = {"N2N REPLACEFX", false, true, 0, {
			{"REPLACEFX", true, "REPLACEPRESET", 0},
			{"JS:ReEQ", true, nil, 2}
		}, {}, 1, {250, 250, 250}, 0.32}
    },
	
    [99] = {
        [1] = {"Audio ##", true, true, 0, {{"", false, nil, 3}}, {}, 1, {207, 207, 160}, 0.75},
        [2] = {"Ac. Guitar Audio ##", true, true, 0, {{"", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [3] = {"Elec. Guitar Audio ##", true, true, 0, {{"", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [4] = {"Bass Audio", true, true, 0, {{"Bass Station S2", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [5] = {"Drums Audio", true, true, 0, {{"", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [6] = {"Piano Audio", true, true, 0, {{"", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [7] = {"BG Vocals ##", true, true, 0, {{"", true, nil, 0}}, {}, 0, {207, 207, 160}, 1.0},
        [8] = {"Lead Vocals", true, true, 0, {
		{"JS: Vocoder S2", false, nil, 0},
		{"VST: ReaPitch", false, nil, 0},
		{"JS: Lime Deesser S2", false, nil, 0}
		}, {}, 0, {207, 207, 160}, 1.0}
    }
	
	
}

-- New audio presets are empty tracks with metadata; retain the first eight recipe IDs.
for i=9,#config.audiochoice do
    config.track_table[99][i]={config.audiochoice[i].selection_label,true,true,0,{}, {},0,{207,207,160},1.0}
end
-- IDs and FX chains stay stable. Only the display layer uses these defaults.
config.legacyTracks={}
for id,modes in pairs(config.track_table) do
    for mode,row in pairs(modes) do
        config.legacyTracks[id.."_"..mode]={name=row[1],color=row[8]}
    end
end
local tracks=require("numbers2notes_colors").tracks
local palette={
    [1]={"Numbers",tracks.chart},[6]={"Letters",tracks.chart},[5]={"C Letters",tracks.chart},
    [4]={"Letters",tracks.chart},[7]={"BG Grid",tracks.chart},[15]={"C BG Grid",tracks.chart},
    [16]={"Chord",tracks.chord},[17]={"Split",tracks.split},[20]={"Bass",tracks.bass},
    [43]={"SoundGrid",tracks.audio},[42]={"Step",tracks.step},[31]={"Drums",tracks.drums},[41]={"Topline",tracks.topline},
    [21]={"Black Key Jam",tracks.black},[22]={"White Key Jam",tracks.white},
    [30]={"Reverb",tracks.reverb}
}
local function rgb(hex) return {hex>>16,(hex>>8)&255,hex&255} end
local modes={"Arp","Pad","Drum","LibreArp","Saike Arp","Blue Arp"}
for id,info in pairs(palette) do
    for mode,row in pairs(config.track_table[id]) do
        local role,color=info[1],info[2]
        if mode==0 then role,color="MIDI",tracks.midi
        elseif id==16 or id==17 or id==20 then role=role.." "..modes[mode] end
        row[1],row[8]="#♫ "..role,rgb(color)
    end
end
for _,row in pairs(config.track_table[99]) do row[8]=rgb(tracks.audio) end

local function keyName(key) return (key:gsub("b","♭"):gsub("#","♯")) end
function config.trackLabel(row,id,mode,choice,song)
    local label=row[1]
    if not palette[id] or mode==0 then return label end
    if id==6 or id==7 then return "#♫ "..keyName(song).." "..palette[id][1] end
    if id==5 or id==15 then
        if song=="C" then return (label:gsub("C ","C Rel ")) end
        return label
    end
    if not choice then return label end
    local name=choice.selection_label or ""
    if id==4 and choice.player then return "#♫ "..keyName(name).." "..(choice.bass and "Bass" or "Letters").." · "..choice.name end
    if id==4 then
        return "#♫ "..keyName(name)..((name==song or name=="C") and " Pref" or "").." Letters"
    end
    if id==30 then
        local role=config.returnRole(name)
        label="#♫ "..role
        if role=="Delay" then row[8]=rgb(tracks.delay) end
    end
    if id==31 then name=choice.family or name end
    if choice.patch_label then name=choice.patch_label end
    if name=="" or name=="Select Other..." then return label end
    return label.." · "..name
end
-- Player charts store an instruction. The key and capo are resolved for each song.
config.playerTypes={
 {"gG","Guitar","G shapes",shape=7},{"gD","Guitar","D shapes",shape=2},
 {"gC","Guitar","C shapes",shape=0},{"gA","Guitar","A shapes",shape=9},{"gE","Guitar","E shapes",shape=4},
 {"gCap","Guitar","Specify capo",cap=true},{"gHalf","Guitar","Tune down ½ step",shift=1},
 {"gWhole","Guitar","Tune down a whole step",shift=2},
 {"u","Ukulele","Standard",shift=0},{"uCap","Ukulele","Specify capo",cap=true},
 {"uG","Ukulele","Guitar shapes",shift=-5},{"uGC","Ukulele","Guitar shapes with capo",cap=true,shift=-5},
 {"bass","Bass","Standard",shift=0},{"bHalf","Bass","Tune down ½ step",shift=1},
 {"bWhole","Bass","Tune down a whole step",shift=2},
 {"bb","Band","B♭ instruments",shift=2},{"eb","Band","E♭ instruments",shift=9},
 {"f","Band","F instruments",shift=7},{"key","Custom","Specific key"},{"delta","Custom","Transpose"}
}
function config.playerKey(name)
    for _,k in ipairs(config.letter_render_key) do if k.selection_label==name then return k end end
end
function config.playerName(pc,flat)
    local names=flat and {"C","Db","D","Eb","E","F","Gb","G","Ab","A","Bb","B"}
        or {"C","C#","D","D#","E","F","F#","G","G#","A","A#","B"}
    return names[pc%12+1]
end
function config.playerResolve(input,song)
    local src=config.playerKey(song) or config.playerKey("C")
    local id=input.player or "key"
    local spec=config.playerTypes[#config.playerTypes-1]
    for _,v in ipairs(config.playerTypes) do if v[1]==id then spec=v;break end end
    id=spec[1]
    local arg=input.arg or input.selection_label or "G"
    local capo=spec.shape and (src.transpose-spec.shape)%12 or spec.cap and math.min(12,math.max(0,math.floor(tonumber(arg) or 0)))
    local shift=spec.shift or 0
    if id=="delta" then shift=math.max(-11,math.min(11,math.floor(tonumber(arg) or 0)));arg=shift end
    if spec.cap then arg=capo elseif id~="delta" and id~="key" then arg=0 end
    local pc=(src.transpose+shift-(capo or 0))%12
    local key=id=="key" and (config.playerKey(arg) or config.playerKey("G")).selection_label or
        (pc==src.transpose and src.selection_label or config.playerName(pc,pc==1 or pc==3 or pc==8 or pc==10 or (pc==6 and src.flat)))
    if id=="key" then arg=key end
    local k=config.playerKey(key)
    local function sign(s)return (s:gsub("b","♭"):gsub("#","♯")) end
    local group,title=spec[2],spec[3]
    local shapes=group=="Guitar" or id=="uG" or id=="uGC"
    local name=group.." · "..title
    if capo then name=group..(shapes and " · "..sign(key).." shapes" or "").." · Capo "..capo end
    if id=="uG" or id=="uGC" then name="Ukulele · Guitar shapes"..(capo and " · Capo "..capo or "") end
    if group=="Band" then name=title end
    if id=="key" then name="Specific key · "..sign(key) end
    if id=="delta" then name=("Transpose · %+d semitones"):format(shift) end
    local note=name
    if spec.shape or id=="gCap" then note="Guitar · Capo "..capo end
    if group=="Band" then note=title.." · Concert "..sign(src.selection_label).." · Written "..sign(key) end
    note=note.." · 1 = "..sign(key)..(shapes and " shape" or "")
    local bass=input.bass==true
    return {player=id,arg=arg,bass=bass,selection_label=key,transpose=k.transpose,flat=k.flat,
        name=name,note=note,capo=capo or false,uid=id.."-"..arg..(bass and "-bass" or "")}
end
function config.resolvePlayers(rows,song)
    for _,t in ipairs(rows) do if t.type==4 then t.vst_choice=config.playerResolve(t.vst_choice or {},song) end end
end
function config.playerOptions(rows,song)
    local out,seen={},{}
    local function add(input,group)
        local v=config.playerResolve(input,song)
        local id=(group=="Project" and "project/" or "")..v.uid
        if not seen[id] then v.group=group;out[#out+1]=v;seen[id]=true end
    end
    for _,t in ipairs(rows) do if t.type==4 and t.active then add(t.vst_choice,"Project") end end
    for _,v in ipairs(config.playerTypes) do
        if v[1]~="key" then
            for n=v[1]=="delta" and -11 or 0,v.cap and 12 or v[1]=="delta" and 11 or 0 do
                add({player=v[1],arg=n,bass=v[2]=="Bass"},v[2])
            end
        end
    end
    return out
end
-- Back2Key belongs immediately before the instrument on pitched receivers.
config.backToKeyTypes={[16]=true,[17]=true,[20]=true,[21]=true,[22]=true}
return config
