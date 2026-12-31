-- @noindex
local src=assert(io.open("Scripts/Notes2Numbers/Numbers2Notes.lua")):read("*a")
local function extract(name)
    assert(load(assert(src:match("\n(function "..name.."%b().-\nend)\n"))))()
end
local fx={"PadSynth","SwingProjectMIDI","N2N Chooser","N2N Arp","N2N Drum Arranger"}
local surge="CLAPi: Surge XT (Surge Synth Team)"
config={pluginsources={}}
reaper={EnumInstalledFX=function(i)
    if fx[i+1] then return true,"JS: "..fx[i+1],i==0 and "Synth\\pad-synth.jsfx" or "" end
    if i==5 then return true,surge,"" end
    return false
end}
extract("Check_Plugins_On_Startup")
assert(not Check_Plugins_On_Startup())
surge="CLAP: Surge XT FX"
assert(Check_Plugins_On_Startup() and G_startup_missing_report:find("Surge XT"))
surge="VST3i: Surge XT"
assert(not Check_Plugins_On_Startup() and G_startup_missing_report=="")
reaper.EnumInstalledFX=nil
assert(not Check_Plugins_On_Startup())
local tracks={}
local function noop() end
reaper.CountTracks=function() return #tracks end
reaper.ValidatePtr2=function(_,t) return tracks[1]==t end
reaper.InsertTrackAtIndex=function() table.insert(tracks,{}) end
reaper.GetTrack=function(_,i) return tracks[i+1] end
reaper.GetSetMediaTrackInfo_String=function(t,k,v,set) if set then t[k]=v end return true,t[k] end
reaper.SetMediaTrackInfo_Value=function(t,k,v) t[k]=v end
reaper.TrackFX_AddByName=function() return -1 end
reaper.GetMIDIInputName=function() return true,"" end
reaper.ColorToNative=function() return 0 end
reaper.SetTrackColor=noop
extract("Ensure_Audition_Track_Exists")
extract("Begin_N2N_Audition")
assert(select(2,src:gsub("Ensure_Audition_Track_Exists%(",""))==2)
assert(#tracks==0)
Begin_N2N_Audition()
Begin_N2N_Audition()
assert(#tracks==1 and tracks[1].B_MUTE==0)
local first=tracks
tracks={}
Begin_N2N_Audition()
assert(#tracks==1 and tracks[1]~=first[1])
tracks=first
Begin_N2N_Audition()
assert(#tracks==1 and audition_track==first[1])

local files={}
reaper.GetResourcePath=function() return "." end
reaper.genGuid=function() return "test" end
reaper.RecursiveCreateDirectory=noop
local env=setmetatable({N2N_Lifecycle={},io={open=function(p,m)
    if m=="rb" and not files[p] then return nil end
    return {read=function() return files[p] end,close=function() return true end,
        write=function(_,b) files[p]=b return true end}
end},os={date=os.date,rename=function(a,b) files[b],files[a]=files[a],nil return true end}}, {__index=_G})
local history=assert(src:match("(local History = {}.-)\n    local function load_chart"))
history=assert(src:match("(N2N_Lifecycle.chart_notes = .-)user_left_section_empty"))..history
local H,needs=assert(load(history.."\nreturn H,needs_save end","@test/main.lua","t",env))()
groove_data={}
assert(not needs())
header_area="Title: \nWriter: \nBPM: \nKey: \nSwing: \nForm: # I V C V C C O"
chord_charting_area="{#}\n- -\n{I}\n{V}\n{C}\n{B}\n{O}"
assert(not needs())
chord_charting_area="{V}\n1 4 5 1"
assert(needs())
local path=H.writeChart("backup")
assert(not needs())
files[path]=nil
assert(needs())
local rendered=H.writeChart("render")
assert(not needs())
for _,k in ipairs({"header_area","chord_charting_area","lyrics_charting_area","notes_charting_area"}) do
    local old=_G[k]
    _G[k]="edit"
    assert(needs())
    _G[k]=old
end
groove_data[5]=42
assert(needs())
groove_data[5]=0.0
assert(not needs())
files[rendered]="truncated"
assert(needs())
