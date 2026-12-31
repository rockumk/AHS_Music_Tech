local base="Scripts/Notes2Numbers/"
local cfg=dofile(base.."numbers2notes_config.lua")
local review=dofile(base.."numbers2notes_track_review.lua")
local p,depth,decision="A",0,nil
local function rgb(r,g,b) return (r | g<<8 | b<<16) end
local function custom(v) return rgb(table.unpack(v)) | 0x1000000 end
local function track(guid,role,name,color)
    return {guid=guid,["P_EXT:N2N:ID"]=role,P_NAME=name,tint=color}
end
local old=custom(cfg.legacyTracks["16_1"].color)
local rose=custom(cfg.track_table[16][1][8])
local mine=custom({123,4,66})
local tracks={track("a","16_1","N2N Arp Chord 1",old),
    track("b","16_1","My lead",mine),
    track("c","16_1","N2N Arp Chord 3",mine),
    track("d","16_1","My other lead",old),
    track("e","","N2N Arp Chord 4",old)}
local rows={}
for i=1,4 do
    local t=tracks[i]
    table.insert(rows,1,{type_id=16,mode_id=1,recipe_row={bound_guid=t.guid},
        [1]="#♫ Chord Arp "..i,[8]=cfg.track_table[16][1][8]})
end
local function noop() end
reaper={
    ColorToNative=rgb,CountTracks=function()return #tracks end,GetTrack=function(_,i)return tracks[i+1] end,
    GetTrackGUID=function(t)return t.guid end,GetTrackColor=function(t)return t.tint end,
    SetTrackColor=function(t,v)assert(depth==1);t.tint=v end,
    GetSetMediaTrackInfo_String=function(t,k,v,set)
        if set then assert(depth==1);t[k]=v end
        return true,t[k] or ""
    end,
    EnumProjects=function()return p end,GetPlayStateEx=function()return 0 end,
    ValidatePtr2=function()return true end,Undo_BeginBlock2=function() depth=depth+1 end,
    Undo_EndBlock2=function()depth=depth-1 end,TrackList_AdjustWindows=noop,UpdateArrange=noop,
    SetProjExtState=function(_,_,k,v) assert(k=="LegacyAppearanceV1");decision=v end
}
local plan=review.plan(cfg,rows,p,"C")
assert(plan.legacy==2 and #plan==4)
local q={names=true,colors=true,custom=false}
p="B";assert(not review.apply(plan,q))
p="A";tracks[3].P_NAME="Edit";assert(not review.apply(plan,q) and not decision and depth==0)
tracks[3].P_NAME="N2N Arp Chord 3"
assert(review.apply(plan,q) and depth==0 and decision=="updated")
assert(tracks[1].P_NAME=="#♫ Chord Arp 1" and tracks[1].tint==rose)
assert(tracks[2].P_NAME=="My lead" and tracks[2].tint==mine)
assert(tracks[3].P_NAME=="#♫ Chord Arp 3" and tracks[3].tint==mine)
assert(tracks[4].P_NAME=="My other lead" and tracks[4].tint==rose)
q.custom=true
assert(review.apply(review.plan(cfg,rows,p,"C"),q))
assert(tracks[2].P_NAME=="#♫ Chord Arp 2" and tracks[2].tint==rose)
assert(tracks[5].P_NAME=="N2N Arp Chord 4" and tracks[5].tint==old)
print("PASS legacy names, independent colors, user overrides, tab and edit guards")
