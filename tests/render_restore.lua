-- Exercise commit, source verification and fallback in the real Lua Hub module.
local request,signature,stamp=nil,nil,"1/1"
local notes,grid,region,tempo,offset="notes","grid","Verse",90,0
local function yes() return true end
local function zero() return 0 end
local function id(v) return v end
local commits,fallback,hashes=0,0,0
local master={project="A",take=0,cells={
    [3000000]=1,[3000001]=1,[3000002]=5,[3000003]=5,
    [3000010]=65,[3000011]=0,[3000012]=1,[3000013]=89,
    [3100000]=1,[3100001]=1,[3100002]=0,[3100003]=2741
}}
local spans={{0,4,5}}
reaper={
    N2N_DraftContextV1=yes, GetPlayStateEx=zero, ValidatePtr2=yes,
    GetExtState=function() return stamp end,
    SetExtState=function(_,_,v) request=v end,
    EnumProjects=function() return "A" end,
    CountTracks=function() return 2 end, GetTrack=function(_,i) return i end,
    GetSetMediaTrackInfo_String=function(t) return true,t==0 and "17_0" or "15_1" end,
    GetTrackName=function() return true,"" end, CountTrackMediaItems=function() return 1 end,
    GetTrackMediaItem=id, GetActiveTake=id, TakeIsMIDI=yes,
    MIDI_CountEvts=function() return true,1 end,
    MIDI_GetHash=function(t) hashes=hashes+1; return true,t==0 and notes or grid end,
    GetMediaItemTake_Item=id, GetMediaItemInfo_Value=function() return offset end,
    GetMediaItemTakeInfo_Value=zero, MIDI_GetProjQNFromPPQPos=function(_,ppq) return ppq/960 end,
    TimeMap_GetTimeSigAtTime=function() return 4,4,tempo end,
    CountTempoTimeSigMarkers=zero, CountProjectMarkers=function() return 1,0,1 end,
    EnumProjectMarkers3=function() return 1,true,0,4,region end,
    N2N_CapturePlaybackV1=function() fallback=fallback+1;return true end,
    N2N_CommitRenderV1=function()
        signature=assert(request:match("|put|%x+|(%x+)$"))
        assert(#signature==16);commits=commits+1;return true
    end,
    N2N_RestoreRenderV1=function() return request==stamp.."|source|"..signature end
}
local gm=dofile("Scripts/Notes2Numbers/numbers2notes_gmem.lua")
master.stamp=stamp
assert(gm.CapturePlayback(master,spans,60,nil,stamp))
gm.PublishExistingHarmony=function() master.stamp=stamp;return true,master end
package.loaded.numbers2notes_project_state={bind=function() return true,{header="Swing: 0",groove=""} end}
local session=1
local function reopen(expected)
    session=session+1;stamp=session.."/1"
    assert(gm.RestorePlaybackCache(spans,false))
    assert(fallback==expected and commits==1)
end
reopen(0)
local before=hashes
gm.RestorePlaybackCache(spans,false)
assert(before==hashes)
notes="edit";reopen(1);notes="notes"
grid="edit";reopen(2);grid="grid"
region="Chorus";reopen(3);region="Verse"
tempo=120;reopen(4);tempo=90
offset=1;reopen(5);offset=0
spans[1][3]=13;reopen(6);spans[1][3]=5
reopen(6)
reaper.N2N_RestoreRenderV1=function() return request==stamp.."|current" end
before=hashes;reopen(6);assert(hashes==before)
print("PASS: saved frame selection, source edits, one check per session and Hub restart")
