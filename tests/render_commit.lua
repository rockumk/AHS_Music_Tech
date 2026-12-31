-- @noindex
-- Exercise the real coroutine and frame encoder without REAPER or a live bus.
local base="Scripts/Notes2Numbers/"
local function noop() end
local function yes() return true end
local stamp,request,commits,captures="1/1",nil,0,0
local function commit() commits=commits+1; return true end
reaper={
    N2N_DraftContextV1=yes, N2N_CommitRenderV1=commit,
    N2N_CapturePlaybackV1=function() captures=captures+1; return true end,
    EnumProjects=function() return "A" end, ValidatePtr2=yes,
    GetExtState=function() return stamp end,
    SetExtState=function(_,_,value) request=value end,
    Undo_BeginBlock=noop, PreventUIRefresh=noop
}
gmem_export=dofile(base.."numbers2notes_gmem.lua")
gmem_export.CheckInventory=yes
local file=assert(io.open(base.."Numbers2Notes.lua","r"))
local source=file:read("a");file:close()
assert(load(assert(source:match("(function Start_Render_Coroutine%b().-)function import_onemotion"))))()
config={LoadBuilderForProject=noop,guard=dofile(base.."numbers2notes_protection.lua")}
form=dofile(base.."numbers2notes_form.lua")
assert(load(assert(source:match("(function inital_swaps%b().-\nend)"))))()
assert(load(assert(source:match("(function config%.ChartIsBlank%b().-\nend)"))))()
reaper.time_precise=function() return 1 end
local undo=0
local depth,refresh,last=0,0,0
reaper.Undo_BeginBlock2=function(p) assert(p=="A"); undo=undo+1; depth=depth+1 end
reaper.Undo_EndBlock2=function(p) assert(p=="A");depth=depth-1 end
reaper.PreventUIRefresh=function(n) refresh=refresh+n end
reaper.CountTracks=function() return 0 end
reaper.CountProjectMarkers=function() return 0,0,0 end
reaper.CountTempoTimeSigMarkers=function() return 0 end
reaper.GetProjectStateChangeCount=function() return 0 end
reaper.GetProjExtState=function() return 0,"" end
reaper.SetProjExtState=noop
local remembered=0
Export_Groove_To_GMEM=noop
History={rememberRender=function(p,input)
    assert(p=="A" and input.raw==chord_charting_area)
    remembered=remembered+1
end}
SaveLastNumbers2NotesChart=function() last=last+1 end
header_area="Form: # V"
for _,empty in ipairs({"","   ","{#}\n- -\n{V}\n","{C}\n1 4 5"}) do
    chord_charting_area=empty
    assert(Start_Render_Coroutine()==false and not render_co and undo==0)
end
chord_charting_area="{#}\n- -\n{V}\n1 4 5"
musictheory=dofile(base.."numbers2notes_musictheory.lua")
config.regions=dofile(base.."numbers2notes_regions.lua")
set_the_time_sig=function() return 4,4 end
set_the_bpm=function() return 120 end
Set_The_Current_Simulated_Userinput_Data=function(x) return x end
reaper.TimeMap_GetTimeSigAtTime=function() return 4,4,120 end
reaper.TimeMap2_QNToTime=function(_,n) return n/2 end
PreRender_Setup,Scan_Existing_Tracks,Organize_Tracks_And_Routing=noop,noop,noop
Make_Monster_Drums_32_Chan,Apply_Project_Settings,Parse_Chord_Data=noop,noop,function() chord_table={{0,0,960,"1"}} end
place_TEXT_data,Set_Back2Key_Transpositions,Set_Mood2Mode_Parameters=noop,noop,noop
FOUND_TRACKS={}
Build_Single_Track=noop
place_TEXT_data=function() return 0,nil,nil,nil,nil,nil,{} end
chord_table={{0,0,960,"1"}}
Compile_Dynamic_Track_Table=function() return {{type_id=1,mode_id=1}} end
place_MIDI_data=function() return "",960 end
local frame={project="A",take=1,cells={
    [3000000]=1,[3000001]=1,[3000002]=5,[3000003]=5,
    [3000010]=65,[3000011]=0,[3000012]=1,[3000013]=89,
    [3100000]=1,[3100001]=1,[3100002]=0,[3100003]=2741
}}
function Export_To_GMEM() frame.stamp=stamp; return 5,5,frame end
local spans={{0,4,5}}
function Generate_Arranger_Conductors() return spans end
Generate_Spectrums=noop
starting_swing=60
local function run(fail,switch)
    PostRender_Cleanup=function() if fail then error("cleanup failed") end end
    render_co=nil
    Start_Render_Coroutine()
    assert(coroutine.resume(render_co))
    if switch then stamp="1/3" end
    while coroutine.status(render_co)~="dead" do
        local ok,err=coroutine.resume(render_co)
        if not ok then assert(fail and err:find("cleanup failed"),err); return end
    end
    assert(not fail)
end
run(true,false)
assert(depth==0 and refresh==0 and last==0 and undo==1)
run(false,true)
assert(depth==0 and refresh==0 and last==0 and undo==1)
assert(commits==0 and captures==0 and request==nil and remembered==0)
run(false,false)
assert(commits==1 and captures==0 and request:match("^1/3|put|3FF0000000000000404E000000000000"))
assert(gmem_export.CapturePlayback(frame,spans,60,nil))
assert(commits==1 and captures==1)
reaper.N2N_CommitRenderV1=nil
run(false,false)
assert(commits==1 and captures==2)
assert(depth==0 and refresh==0 and last==2 and undo==3 and remembered==2)
print("PASS: render completion, cleanup failure, tab switch, reconstruction and old Core")

-- Simulate costly FX insertion. The host must be free between batches.
local now,built=0,0
local revision=0
reaper.GetProjectStateChangeCount=function() return revision end
reaper.time_precise=function() return now end
Compile_Dynamic_Track_Table=function()
    return {{"First",type_id=1,mode_id=1},{"Second",type_id=2,mode_id=1}}
end
Build_Single_Track=function()
    assert(depth==1 and refresh==1)
    built=built+1
    now=now+0.8
end
render_feedback=""
local function startSlow()
    render_co=nil
    Start_Render_Coroutine("setup")
    assert(coroutine.resume(render_co))
    local ok,msg=coroutine.resume(render_co)
    assert(ok and config.buildProgress==0.5,tostring(msg))
    assert(depth==0 and refresh==0)
end
startSlow()
assert(built==1)
-- The host advances its revision after initializing plug-ins between frames.
revision=revision+1
assert(config.guard.checkReview())
assert(coroutine.resume(render_co))
assert(config.buildProgress==1 and depth==0 and refresh==0 and built==2)
assert(coroutine.resume(render_co))
assert(coroutine.status(render_co)=="dead" and remembered==3 and not config.buildProgress)
assert(render_feedback:find("Slowest track",1,true))
reaper.N2N_CommitRenderV1=commit
startSlow()
stamp="2/4"
assert(not config.guard.checkReview() and depth==0 and refresh==0 and built==3)
assert(remembered==3)
print("PASS: slow setup survives FX notifications between frames and checks project identity")
local bpm=120
reaper.TimeMap_GetTimeSigAtTime=function() return 4,4,bpm end
local valid=config.guard.setupCheckpoint("A",{})
assert(valid())
bpm=123;assert(not valid())

-- A revision alone can be harmless, but an edit on a generated item must stop the batch.
do
 local track,item={},{}
 local data="original"
 local old=reaper
 reaper=setmetatable({
    CountTracks=function()return 1 end,GetTrack=function()return track end,
    GetTrackGUID=function()return "test" end,GetMediaTrackInfo_Value=function()return 0 end,
    GetSetMediaTrackInfo_String=function()return true,"ID" end,
    TrackFX_GetCount=function()return 0 end,CountTrackMediaItems=function()return 1 end,
    GetTrackMediaItem=function()return item end,
    GetItemStateChunk=function()return true,data end
 },{__index=old})
 local safe=config.guard.setupCheckpoint("A",{{track_ptr=track,[4]=1}})
 assert(safe());data="edited";assert(not safe())
 reaper=old
end

local arp=assert(source:match("(local arp_input_mode = .-)\n    tr.is_new = is_new"))
local apply=assert(load("return function(tr_type,tr_mode,is_new,track_to_use,tr) "..arp.." end"))()
local value,writes=2,0
reaper.TrackFX_GetCount=function() return 1 end
reaper.TrackFX_GetFXName=function() return true,"JS: N2N Arp" end
reaper.TrackFX_GetNumParams=function() return 2 end
reaper.TrackFX_GetParamName=function(_,_,p) return true,p==1 and "-Input Mode" or "Other" end
reaper.TrackFX_GetParam=function(_,_,p) assert(p==1);return value end
reaper.TrackFX_SetParam=function(_,_,p,v) assert(p==1);writes=writes+1;value=v end
for _,row in ipairs({{16,0},{17,1},{20,2}}) do
    apply(row[1],1,true,{},{"Arp"})
    assert(value==row[2])
end
apply(17,1,false,{},{"Existing"})
assert(writes==3 and value==2)
local cfg=dofile(base.."numbers2notes_config.lua")
for _,row in ipairs(cfg.track_recipe) do
    if row.type==17 then assert(row.vsti_choice.search=="VST3i: MONSTER Grand v1" and row.vsti_choice.preset=="") end
end
print("PASS: new Arp input modes, existing Arp retention and Grand default")
