-- @noindex
-- Run from repository root with Lua 5.4. No REAPER project is opened.
local dir = "Scripts/Notes2Numbers/"
local f = assert(io.open(dir.."Numbers2Notes.lua"))
local source = f:read("a"):gsub("\r\n", "\n")
f:close()
source = source:gsub("%-%-%[%[.-%]%]", "")
musictheory = dofile(dir.."numbers2notes_musictheory.lua")
spectrum = dofile(dir.."numbers2notes_spectrum.lua")
for _,name in ipairs{"set_the_key","Apply_Project_Settings","place_TEXT_data","place_MIDI_data","Generate_Spectrums"} do
    local code = assert(source:match("\n(function "..name.."%b().-\nend)\n"), name)
    assert(load(code, name))()
end

local function noop() end
local function identity(x) return x end
reaper = {
    CountTempoTimeSigMarkers=function() return 0 end,
    SetTempoTimeSigMarker=noop, UpdateTimeline=noop,
    CreateNewMIDIItemInProj=identity, AddMediaItemToTrack=identity,
    GetMediaItemInfo_Value=noop, SetMediaItemInfo_Value=noop, DeleteTrackMediaItem=noop,
    ULT_SetMediaItemNote=function(track,label) table.insert(track,label) end,
    GetMediaItemTake=identity, ValidatePtr=identity,
    MIDI_GetProjQNFromPPQPos=function(_,ticks) return ticks/960 end,
    MIDI_InsertNote=function(take,...) table.insert(take,{...}) end,
    MIDI_Sort=noop, MIDI_DisableSort=noop,
    MIDI_CountEvts=function(take) return true,#take end,
    MIDI_GetNote=function(take,i) return true,table.unpack(take[i+1]) end,
    MIDI_DeleteNote=function(take,i) table.remove(take,i+1) end
}
set_the_bpm, set_the_time_sig, set_the_swing = noop, noop, noop
G_ticks_per_measure, groove_data = 3840, {}
config = {guard=dofile(dir.."numbers2notes_protection.lua"),track_recipe={{type=4,vst_choice={transpose=2,flat=false}}}}
G_SOURCE_INDICES = {[17]=1}

-- Exercise the real hub request handler with disposable tracks and memory.
local tracks, mem, ext = {}, {}, {}
local project, now = {}, 100
reaper.GetExtState=function(_,k) return ext[k] or "" end
reaper.SetExtState=function(_,k,v) ext[k]=v end
reaper.DeleteExtState=function(_,k) ext[k]=nil end
reaper.EnumProjects=function() return project end
reaper.time_precise=function() return now end
reaper.CountTracks=function() return #tracks end
reaper.GetTrack=function(_,i) return tracks[i+1] end
reaper.GetSetMediaTrackInfo_String=function(t) return true,t.tag end
reaper.GetTrackName=function() return true,"" end
reaper.CountTrackMediaItems=function(t) return t.take and 1 or 0 end
reaper.GetTrackMediaItem=function(t) return t.take end
reaper.GetActiveTake=identity
reaper.TakeIsMIDI=identity
reaper.TrackFX_GetCount=function() return 1 end
reaper.TrackFX_GetFXName=function() return true,"JS: Back2Key_N2N" end
reaper.TrackFX_GetEnabled=function(t) return t.enabled end
reaper.MIDI_GetPPQPosFromProjQN=function(_,qn) return qn*960 end
reaper.gmem_attach=function(ns) assert(ns=="N2N_Ecosystem_RSKennedy") end
reaper.gmem_read=function(i) return mem[i] or 0 end
reaper.gmem_write=function(i,v) mem[i]=v end
local hub=dofile(dir.."numbers2notes_gmem.lua")
-- Test Topline's reader without opening its GUI. Optional argument: local Topline script.
local reader=assert(io.open(arg[1] or "Scripts/N2N Topline.lua"))
local body=reader:read("a"):gsub("\r\n","\n")
reader:close()
local env=setmetatable({
    GMEM_NAMESPACE="N2N_Ecosystem_RSKennedy", GMEM_CHORD_BASE=3000000, GMEM_SCALE_BASE=3100000,
    CONFIG={note_names={}}, is_finite=function(x) return type(x)=="number" and math.abs(x)<math.huge end,
    round_guide_start_to_32nd=identity
},{__index=_G})
for i=1,12 do env.CONFIG.note_names[i]=tostring(i-1) end
local read=assert(load(assert(body:match("local (function read_gmem_harmony%b().-\nend)")),
    "Topline reader","t",env))
read()
local function restore(master,lead,mode,expected)
    tracks={{tag="17_0",take=master},{tag="15_1",take=lead},{tag="16_1",enabled=mode==0}}
    mem={}
    now=now+1
    local req=tostring(project).."\t"..now
    ext.request=req
    hub.ServiceHarmonyRequest(false)
    if expected==nil then
        assert(ext.reply:find("error:",1,true) and next(mem)==nil)
        return
    end
    assert(ext.reply==req.."\tok",ext.reply.." master="..#master.." grid="..#lead)
    assert(mem[3000001]==#master and mem[3000002]==expected and mem[3000004]==1)
    assert(mem[3100001]>0)
    env.state={harmony_request=req}
    assert(env.read_gmem_harmony(false))
    assert(#env.state.gmem_guides==#master and env.state.gmem_tonic_pc==expected)
    for i,note in ipairs(master) do
        assert(mem[3000010+4*(i-1)]==note[6])
    end
end

local function render(key,mode)
    header_area, G_render_mode = "Key: "..key.."\nBPM: 120\n", mode
    Apply_Project_Settings({bpm=90,num=4,den=4,keep=true})
    chord_table = {{0,0,960,"1"},{0,0,960,"4"},{0,0,960,"5"},{0,0,960,"1/3"}}
    local abs, rel, custom, grid, lead, master = {},{},{},{},{},{}
    G_RENDER_TARGETS = {[6]={abs}, [5]={rel}, [4]={custom}, [7]={grid}, [15]={lead}}
    local tracks={{track_ptr=master}}
    local count,l,c,b,cb,g,generated = place_TEXT_data(tracks)
    assert(#generated[abs]==4 and #generated[grid]==1 and #generated[master]==1)
    local _,_,gt,lt = place_MIDI_data(count,l,c,b,cb,g,tracks,generated)
    local compact={table.unpack(lead)}
    Generate_Spectrums(gt,lt)
    assert(rel[1]=="C" and rel[2]=="F" and rel[3]=="G" and custom[1]=="D")
    if key=="F" then
        assert(abs[1]=="F" and abs[2]=="Bb" and abs[3]=="C",table.concat(abs," "))
    end
    local shift = musictheory.key_table[key]
    local function check(take,offset)
        local seen={}
        for _,note in ipairs(take) do
            local start,pitch,vel=note[3],note[6],note[7]
            local root=({[0]=0,[960]=5,[1920]=7,[2880]=0})[start]
            local interval=({[89]=0,[87]=4,[85]=7,[90]=start==2880 and 4 or 0})[vel]
            assert(pitch%12==(root+interval+offset)%12, key.." mode "..mode.." pitch "..pitch)
            seen[start+vel]=true
        end
        for i=0,3 do
            for _,v in ipairs{89,87,85,90} do assert(seen[i*960+v]) end
        end
    end
    check(grid,shift)
    check(lead,0)
    local expected=mode==0 and 0 or shift
    check(master,expected)
    restore(master,lead,mode,expected)
    restore(master,compact,mode,expected)
    if key=="F" then
        restore(master,{},mode,mode==0 and 0 or nil)
        if mode==1 then
            lead[1][6]=lead[1][6]+12 -- duplicate one octave and omit another
            restore(master,lead,mode,nil)
        end
    end
end
for mode=0,1 do
    render("F",mode)
    for key in pairs(musictheory.key_table) do render(key,mode) end
end
print("PASS: letter labels, expanded grids, slash bass, playback source and Topline harmony restoration in both render modes")
