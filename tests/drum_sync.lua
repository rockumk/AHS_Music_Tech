-- Exercise the exact one-shot action against a synthetic REAPER track.
local base="Scripts/Notes2Numbers/"
local section="N2N_CORE_DRUM_V1"
local ext={session="7",guid="A",track="0",fx="0",slot="2"}
local chain={{name="JS: N2N Drum Arranger",guid="A"},{name="VST3i: MONSTER Drums v3",guid="M"}}
local playing,adds,deletes,sets,depth,saved=1,0,0,0,0,nil
local function noop() end
local function at(_,i) return chain[i+1] end
local function stopped() assert(playing==0) end
local function exists(i)
    if i==0 then return true,"VST3i: Drum8 (Test)","Drum8.vst3" end
    return false
end
reaper={
    defer=noop,ShowConsoleMsg=error,
    GetExtState=function(s,k)
        if s=="N2N_CORE_REGISTRY_V2" then return "V2\t7\t1\t1\t1\n" end
        if s==section then return ext[k] or "" end
        return ""
    end,
    SetExtState=function(s,k,v) assert(s==section);ext[k]=v end,
    SetProjExtState=function(_,s,k,v) assert(s=="N2N_DrumKitSync" and k=="map:A");saved=v end,
    GetTrack=function() return chain end,EnumProjects=function() return "project" end,
    GetPlayStateEx=function() return playing end,
    TrackFX_GetCount=function() return #chain end,
    TrackFX_GetFXName=function(t,i) return true,at(t,i).name end,
    TrackFX_GetFXGUID=function(t,i) return at(t,i).guid end,
    TrackFX_GetEnabled=function(t,i) return not at(t,i).off end,
    TrackFX_GetFormattedParamValue=function(_,i,p) assert(i==0 and p==9);return true,ext.map end,
    TrackFX_GetParam=function(_,i,p) assert(i==0 and p==4);return 2 end,
    TrackFX_GetPreset=function(t,i) return true,at(t,i).preset end,
    TrackFX_SetPreset=function(t,i,v)
        assert(i>0);sets=sets+1
        if v=="Missing" then return false end
        at(t,i).preset=v;return true
    end,
    TrackFX_SetEnabled=stopped,TrackFX_GetFloatingWindow=noop,
    TrackFX_AddByName=function(_,name,_,where)
        stopped();assert(where==-1001);adds=adds+1
        table.insert(chain,2,{name=name,guid="D"});return 1
    end,
    TrackFX_Delete=function(_,i) stopped();assert(i>0);deletes=deletes+1;table.remove(chain,i+1);return true end,
    GetSetMediaTrackInfo_String=function() stopped();return true,"M" end,
    GetTrackNumSends=function() return 0 end,
    EnumInstalledFX=function(i) stopped();return exists(i) end,
    Undo_BeginBlock2=function() depth=depth+1 end,Undo_EndBlock2=function() depth=depth-1 end,
    gmem_attach=noop,gmem_write=noop,MarkProjectDirty=noop,
}
local function run(map,expect)
    ext.map=map;ext.result=nil
    dofile(base.."numbers2notes_drum_sync.lua")
    assert(ext.result==expect,tostring(ext.result).." for "..map)
    assert(depth==0)
end
run("MONSTER Drums - [8-BIT] 01 Game Over.txt","review")
assert(sets==0 and deletes==0 and chain[2].guid=="M")
chain[2].name="VSTi: MONSTER Drums v3 (AgusHardiman.TV)"
run("MONSTER Drums - [8-BIT] 01 Game Over.txt","done")
assert(chain[2].preset=="[8-BIT] 01 Game Over" and sets==1)
if arg[1] then
    reaper.GetResourcePath=function() return arg[1] end
    local factory={}
    for line in io.lines(arg[1].."/presets/vst-MONSTER Drums v3-builtin.ini") do
        local index,name=line:match("^(%d+)=(.*)$")
        if index then factory[index]=name end
    end
    local n=0
    for line in io.lines(arg[1].."/presets/vst3-MONSTER Drums v3-builtin.ini") do
        local index,name=line:match("^(%d+)=(.*)$")
        if index and name~="START PAGE" then
            run("MONSTER Drums - "..name..".txt","done")
            assert(chain[2].preset==factory[index],name)
            n=n+1
        end
    end
    print("PASS factory names",n)
    run("MONSTER Drums - [8-BIT] 01 Game Over.txt","done")
end
run("Drum8 - 01 Start Kit.txt","stop")
playing=2
run("Drum8 - 02 Reel Kit.txt","stop")
assert(adds==0 and deletes==0 and saved:find("Game Over"))
playing=0
run("Drum8 - Missing.txt","review")
assert(adds==1 and deletes==1 and chain[2].guid=="M")
run("Drum8 - 02 Reel Kit.txt","done")
assert(adds==2 and deletes==2 and chain[2].preset=="02 Reel Kit")
playing=1
run("Drum8 - 01 Start Kit.txt","done")
assert(chain[2].preset=="01 Start Kit")
chain[2].name="VSTi: Drumtastic"
run("Drumtastic - Beat Maker.txt","done")
assert(chain[2].preset=="Beat Maker")
ext.guid="stale"
run("Drumtastic - Analogue Steam.txt","retry")
assert(chain[2].preset=="Beat Maker" and adds==2 and deletes==2)
print("PASS drum action playback, stop, failure rollback, stale identity")
