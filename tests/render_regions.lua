-- @noindex
local regions=dofile("Scripts/Notes2Numbers/numbers2notes_regions.lua")
local state,rev,entries={},0,{}
local r={}
reaper=r
function r.EnumProjects() return "A" end
function r.GetProjectStateChangeCount() return rev end
function r.GetProjExtState(_,_,k) return 1,state[k] or "" end
function r.SetProjExtState(_,_,k,v) state[k]=v;rev=rev+1;return 1 end
function r.CountProjectMarkers() return #entries,1,#entries-1 end
function r.EnumProjectMarkers3(_,i)
    local v=entries[i+1]
    if not v then return 0 end
    return 1,v.region,0,4,v.name,v.id,0
end
function r.DeleteProjectMarkerByIndex(_,i)
    assert(entries[i+1].name=="Verse" or entries[i+1].name=="Chorus")
    table.remove(entries,i+1)
    rev=rev+1
    return true
end
local marker={id=1,region=false,name="Count",lane=0}
local personal={id=2,region=true,name="Personal",lane=0}
local function create(id,name)
    entries[#entries+1]={id=id,name=name,region=true,lane=0}
    rev=rev+1
end
local function noPrompt() error("Unexpected question") end
entries={marker,personal}
create(3,"Verse")
local plan=regions.plan("A",noPrompt)
regions.begin("A",plan)
assert(#entries==3 and entries[1]==marker and entries[2]==personal)
local edited=entries[3]
create(4,"Chorus")
regions.finish("A",plan,1)
assert(not select(2,regions.enum("A",1)) and select(2,regions.enum("A",3)))
plan=regions.plan("A",noPrompt)
regions.begin("A",plan)
assert(#entries==3 and entries[3]==edited)
local lanes={"user"}
function r.GetRegionOrMarker(_,i) return entries[i+1] end
function r.GetSetRegionOrMarkerInfo_String(_,obj) return true,"guid-"..obj.id end
function r.GetRegionOrMarkerInfo_Value(_,obj) return obj.lane end
function r.SetRegionOrMarkerInfo_Value(_,obj,k,v) obj.lane=v;return v end
function r.GetSetProjectInfo_String(_,k,v,set)
    if set then assert(k=="RULER_LANE_NAME:1");return true,v end
    return true,lanes[tonumber(k:match(":(%d+)"))+1]
end
local locked=false
function r.GetSetProjectInfo(_,k,v,set)
    if k=="RULER_LANE_COUNT" then return #lanes end
    if set then
        if v==-1 then
            lanes[#lanes+1]=#lanes==1 and "generated" or "personal"
        else
            assert(v==0 and k=="RULER_LANE_ORDER:1")
            lanes[1],lanes[2]=lanes[2],lanes[1]
            for _,item in ipairs(entries) do item.lane=1-item.lane end
        end
        return 1
    end
    return locked and k=="RULER_LANE_LOCKED:0" and 1 or 0
end
function r.ShowMessageBox(msg) assert(msg:find("locked")) end
state.SongRegionsV1="V1\n"
plan=regions.plan("A",noPrompt)
regions.begin("A",plan)
create(5,"Verse")
regions.finish("A",plan,1)
assert(entries[4].lane==0 and state.SongLaneV1=="generated")
assert(select(2,regions.enum("A",3)))
personal.lane=0
marker.lane=0
plan=regions.plan("A",noPrompt)
regions.begin("A",plan)
assert(#entries==3 and personal.lane==2 and marker.lane==2 and entries[3]==edited and edited.lane==1)
create(6,"Chorus")
regions.finish("A",plan,1)
locked=true
assert(not regions.plan("A",noPrompt))
assert(#entries==4)
print("PASS legacy preservation, top song lane, automatic personal lane, protected unrelated lane and locked ruler")

-- An empty ruler needs no extra lane until personal content arrives.
locked=false
local hidden,names,added
function r.GetSetProjectInfo_String(_,k,v,set)
    local index=tonumber(k:match(":(%d+)"))
    if k:find("_NAME:") then
        if set then names[index]=v end
        return true,names[index] or ""
    end
    return true,lanes[index+1]
end
function r.GetSetProjectInfo(_,k,v,set)
    if k=="RULER_LANE_COUNT" then return #lanes end
    local index=tonumber(k:match(":(%d+)"))
    if k:find("_HIDDEN:") then
        if set then hidden[index]=v end
        return hidden[index] or 0
    end
    if k:find("_DEFAULT:") then return index+1 end
    if set then
        assert(k=="RULER_LANE_ORDER:1" and v==-1)
        added=added+1
        lanes[2]="new"
    end
    return 0
end
for _,dual in ipairs({false,true}) do
    state,entries,hidden,names,added={},{},{},{},0
    lanes=dual and {"primary","secondary"} or {"primary"}
    plan=regions.plan("A",noPrompt)
    regions.begin("A",plan)
    create(10,"Verse")
    regions.finish("A",plan,1)
    assert(added==0 and names[0]=="Numbers2Notes" and state.SongLaneV1=="primary")
    if dual then assert(hidden[1]==1) end
    create(11,"Personal")
    plan=regions.plan("A",noPrompt)
    regions.begin("A",plan)
    assert(#entries==1 and entries[1].name=="Personal" and entries[1].lane==1)
    assert(added==(dual and 0 or 1) and #lanes==2 and hidden[1]~=1)
    create(12,"Verse")
    regions.finish("A",plan,1)
    regions.begin("A",regions.plan("A",noPrompt))
    assert(#lanes==2 and #entries==1 and entries[1].lane==1)
end
print("PASS one visible lane initially, on-demand personal lane and reuse")

-- Simulate REAPER undoing the ruler but retaining the newer project metadata.
create(12,"Verse")
local old=entries[2]
plan=regions.plan("A")
regions.begin("A",plan)
create(13,"Chorus")
regions.finish("A",plan,1)
local newer=entries[2]
entries[2]=old
create(14,"Verse") -- same name, times and color, different GUID
local myVerse=entries[3]
regions=dofile("Scripts/Notes2Numbers/numbers2notes_regions.lua")
assert(select(2,regions.enum("A",1)) and not select(2,regions.enum("A",2)))
plan=regions.plan("A")
assert(plan.remove["guid-12"] and plan.move["guid-14"])
regions.begin("A",plan)
assert(#entries==2 and entries[2]==myVerse and myVerse.lane==1)
create(15,"Chorus")
regions.finish("A",plan,1)
entries[3]=newer
rev=rev+1
assert(regions.plan("A").remove["guid-13"])
print("PASS restored song GUIDs and same-name personal region")
