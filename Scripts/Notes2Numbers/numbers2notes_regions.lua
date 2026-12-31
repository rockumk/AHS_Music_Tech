-- @description Numbers2Notes - Song regions
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Read only the song's generated regions once a project has an ownership
-- list. Legacy projects continue to play their existing form until reviewed.
local M={}
local function identity(p,i,id)
    local r=reaper
    if r.GetRegionOrMarker and r.GetSetRegionOrMarkerInfo_String then
        local obj=r.GetRegionOrMarker(p,i,"")
        if obj then
            local ok,guid=r.GetSetRegionOrMarkerInfo_String(p,obj,"GUID","",false)
            if ok and guid~="" then return guid,obj end
        end
    end
    if r.GetSetProjectInfo_String then
        local ok,guid=r.GetSetProjectInfo_String(p,"MARKER_GUID:"..i,"",false)
        if ok and guid~="" then return guid end
    end
    return "id:"..tostring(id)
end
local function record(a,b,name,color)
    return ("%.8f %.8f %d %s"):format(a,b,color or 0,(name or ""):gsub("[\r\n]"," "))
end
-- Undo can restore an older generation of regions while project extension
-- state still describes the latest render. Keep only GUIDs generated or replaced
-- on this song lane. Display numbers are reusable and never establish history.
local function previous(p,lane)
    local rows={}
    if lane and lane~="" then
        local _,data=reaper.GetProjExtState(p,"N2N","SongRegionUndoV1")
        if data and data:match("^([^\n]+)")==lane then
            for row in data:gmatch("\n([^\n]+)") do rows[#rows+1]=row end
        end
    end
    return rows
end
local function rememberGenerations(p,plan,entries)
    if not plan.lane then return end
    local keys={}
    for key in pairs(plan.remove) do
        if not key:match("^id:") then keys[#keys+1]=key end
    end
    local lane=plan.lane.guid
    local rows=previous(p,lane)
    local function push(ids)
        if #ids==0 then return end
        table.sort(ids)
        local row=table.concat(ids," ")
        for i=#rows,1,-1 do if rows[i]==row then table.remove(rows,i) end end
        table.insert(rows,1,row)
    end
    push(keys)
    local fresh={}
    for _,entry in ipairs(entries) do
        local key=entry:match("^%S+")
        if not key:match("^id:") then fresh[#fresh+1]=key end
    end
    push(fresh)
    if #rows==0 then return end
    local data=lane.."\n"..table.concat(rows,"\n",1,math.min(17,#rows))
    assert(reaper.SetProjExtState(p,"N2N","SongRegionUndoV1",data)>0,"Could not save region history")
end
local lanes
local cached={}
local function manifest(p,refresh)
    local r=reaper
    if not r.GetProjExtState then return end
    if p==0 then p=r.EnumProjects(-1,"") end
    local rev=r.GetProjectStateChangeCount and r.GetProjectStateChangeCount(p)
    if not refresh and rev and cached.p==p and cached.rev==rev then return cached.map end
    local _,data=r.GetProjExtState(p,"N2N","SongRegionsV1")
    local map
    if data and data:sub(1,3)=="V1\n" then
        map={}
        for key,info in data:gmatch("\n(%S+) ([^\n]+)") do map[key]=info end
    end
    if map then
        local _,lane=r.GetProjExtState(p,"N2N","SongLaneV1")
        local rows=previous(p,lane)
        local active=#rows>0 and lanes(p)[lane]
        for _,row in ipairs(active and rows or {}) do
            for key in row:gmatch("%S+") do
                if not key:match("^id:") and not map[key] then map[key]=active.index end
            end
        end
    end
    cached={p=p,rev=rev,map=map}
    return map
end

function M.enum(p,i)
    local ok,region,a,b,name,id,color=reaper.EnumProjectMarkers3(p,i)
    if region then
        local map=manifest(p,i==0)
        if map then
            local key,obj=identity(p,i,id)
            local entry=map[key]
            if type(entry)=="number" then
                region=obj~=nil and reaper.GetRegionOrMarkerInfo_Value(p,obj,"I_LANENUMBER")==entry
            else
                region=entry~=nil and (not key:match("^id:") or entry==record(a,b,name,color))
            end
        end
    end
    return ok,region,a,b,name,id,color
end

local function scan(p)
    local r,list=reaper,{}
    local _,nm,nr=r.CountProjectMarkers(p)
    for i=0,nm+nr-1 do
        local ok,region,a,b,name,id,color=r.EnumProjectMarkers3(p,i)
        assert(ok and ok~=0,"Could not read project markers")
        local key,obj=identity(p,i,id)
        local lane=obj and r.GetRegionOrMarkerInfo_Value and r.GetRegionOrMarkerInfo_Value(p,obj,"I_LANENUMBER")
        list[#list+1]={index=i,key=key,obj=obj,lane=lane,region=region,id=id,
            info=record(a,b,name,color),label=("%s  %.2f–%.2f s"):format(name,a,b)}
    end
    return list
end

lanes=function(p)
    local r=reaper
    local list={}
    if r.GetRegionOrMarker and r.GetRegionOrMarkerInfo_Value and r.SetRegionOrMarkerInfo_Value
        and r.GetSetProjectInfo and r.GetSetProjectInfo_String then
        local n=r.GetSetProjectInfo(p,"RULER_LANE_COUNT",0,false)
        for i=0,n-1 do
            local ok,guid=r.GetSetProjectInfo_String(p,"RULER_LANE_GUID:"..i,"",false)
            if ok and guid~="" then
                local _,name=r.GetSetProjectInfo_String(p,"RULER_LANE_NAME:"..i,"",false)
                list[guid]={guid=guid,index=i,name=name,
                    hidden=r.GetSetProjectInfo(p,"RULER_LANE_HIDDEN:"..i,0,false)~=0,
                    default=r.GetSetProjectInfo(p,"RULER_LANE_DEFAULT:"..i,0,false),
                    locked=r.GetSetProjectInfo(p,"RULER_LANE_LOCKED:"..i,0,false)~=0}
            end
        end
    end
    return list
end

function M.plan(p)
    cached={}
    local map=manifest(p)
    local list=scan(p)
    local _,laneId=reaper.GetProjExtState(p,"N2N","SongLaneV1")
    local available=lanes(p)
    local occupied={}
    for _,v in ipairs(list) do if v.lane then occupied[v.lane]=true end end
    local lane=available[laneId]
    local plan={remove={},move={},lane=lane,available=available}
    if not lane then
        -- Reuse an empty unnamed lane, preferring REAPER's region default.
        for _,candidate in pairs(available) do
            if not candidate.locked and not candidate.hidden and candidate.name==""
                and not occupied[candidate.index] then
                local rank=candidate.index+(candidate.default%2==1 and 0 or 10000)
                if not plan.rank or rank<plan.rank then plan.rank,plan.adopt=rank,candidate end
            end
        end
        -- Hide only the untouched empty companion in a dual-default ruler.
        -- Keep its GUID so we can reveal it instead of adding another lane.
        if plan.adopt and plan.adopt.default==1 and #list==0 and not map and laneId==""
            and reaper.GetSetProjectInfo(p,"RULER_LANE_COUNT",0,false)==2 then
            for _,other in pairs(available) do
                if other.default==2 and not other.hidden and not other.locked and other.name==""
                    and reaper.GetSetProjectInfo(p,"RULER_LANE_COLOR:"..other.index,0,false)==0 then
                    plan.spare=other
                end
            end
        end
    end
    if lane and lane.locked then
        return nil,"The Numbers2Notes ruler lane is locked. No changes made."
    end
    -- Only known generated sections are replaced. A name or lane alone
    -- doesn't establish ownership, even for a section named Verse.
    for _,v in ipairs(list) do
        local generated=v.region and map and map[v.key]
        if generated and v.key:match("^id:") and generated~=v.info then generated=nil end
        if generated and (not lane or v.lane==lane.index) then
            for _,l in pairs(available) do
                if l.index==v.lane and l.locked then
                    return nil,"A song region is locked. No changes made."
                end
            end
            plan.remove[v.key]=true
        elseif lane and v.lane==lane.index then
            plan.move[v.key]=true
        end
    end
    return plan
end

local function appendLane(p,plan)
    local r=reaper
    local n=r.GetSetProjectInfo(p,"RULER_LANE_COUNT",0,false)
    r.GetSetProjectInfo(p,"RULER_LANE_ORDER:"..n,-1,true)
    local updated=lanes(p)
    if plan.lane then plan.lane=assert(updated[plan.lane.guid],"Song lane disappeared") end
    local old=plan.available
    plan.available=updated
    for guid,lane in pairs(updated) do
        if not old[guid] and not lane.locked then return lane end
    end
end

function M.begin(p,plan)
    local r=reaper
    -- Retire only intact chord lanes owned by the previous builder.
    for i=1,4 do
        local _,data=r.GetProjExtState(p,"N2N","ChartLaneV1_"..i)
        local guid=(data or ""):match("^([^\n]+)")
        local lane=guid and plan.available[guid]
        if lane and not lane.locked and not lane.hidden and lane~=plan.lane and lane~=plan.adopt then
            local known,ok={},true
            for id,info in data:gmatch("\n(%S+) ([^\n]+)") do known[id]=info end
            for _,v in ipairs(scan(p)) do
                if v.lane==lane.index and (not v.region or known[v.key]~=v.info) then ok=false end
                if known[v.key] and v.lane~=lane.index then ok=false end
            end
            if ok and next(known) then r.GetSetProjectInfo(p,"RULER_LANE_HIDDEN:"..lane.index,1,true) end
        end
    end
    if not plan.lane and next(plan.available) then
        plan.lane=plan.adopt or appendLane(p,plan)
        if plan.lane then
            r.GetSetProjectInfo_String(p,"RULER_LANE_NAME:"..plan.lane.index,"Numbers2Notes",true)
            r.SetProjExtState(p,"N2N","SongLaneV1",plan.lane.guid)
            if plan.spare then
                r.SetProjExtState(p,"N2N","HiddenSpareV1",plan.spare.guid)
                r.GetSetProjectInfo(p,"RULER_LANE_HIDDEN:"..plan.spare.index,1,true)
            end
        else
            r.ShowConsoleMsg("N2N is preserving personal entries on the shared ruler.\n")
        end
    end
    if next(plan.move) then
        local _,personalId=r.GetProjExtState(p,"N2N","PersonalLaneV1")
        local _,spareId=r.GetProjExtState(p,"N2N","HiddenSpareV1")
        local target=plan.available[personalId]
        if target and (target==plan.lane or target.hidden or target.locked) then target=nil end
        local spare=plan.available[spareId]
        if not target and spare and spare~=plan.lane and not spare.locked and spare.name=="" then
            target=spare
            r.GetSetProjectInfo(p,"RULER_LANE_HIDDEN:"..target.index,0,true)
            r.SetProjExtState(p,"N2N","HiddenSpareV1","")
        end
        if not target then target=appendLane(p,plan) end
        local dest=target and target.index
        if target then r.SetProjExtState(p,"N2N","PersonalLaneV1",target.guid) end
        if dest then
            for _,v in ipairs(scan(p)) do
                if plan.move[v.key] and v.obj then
                    r.SetRegionOrMarkerInfo_Value(p,v.obj,"I_LANENUMBER",dest)
                    assert(r.GetRegionOrMarkerInfo_Value(p,v.obj,"I_LANENUMBER")==dest,"Could not move personal ruler entry")
                end
            end
        else
            r.ShowConsoleMsg("N2N could not move personal entries. They were preserved in place.\n")
        end
    end
    -- Move the song lane as a whole. REAPER renumbers every affected
    -- lane, so resolve the stored GUID again before assigning new regions.
    if plan.lane and plan.lane.index~=0 then
        r.GetSetProjectInfo(p,"RULER_LANE_ORDER:"..plan.lane.index,0,true)
        plan.lane=assert(lanes(p)[plan.lane.guid],"Song lane disappeared")
    end
    local list=scan(p)
    plan.existing={}
    for i=#list,1,-1 do
        local v=list[i]
        if v.region and plan.remove[v.key] then
            assert(r.DeleteProjectMarkerByIndex(p,v.index),"Could not replace a song region")
        elseif v.region then plan.existing[v.key]=true end
    end
end

function M.finish(p,plan,expected)
    local r=reaper
    local entries={}
    for _,v in ipairs(scan(p)) do
        if v.region and not plan.existing[v.key] then
            if plan.lane and v.obj and v.lane~=plan.lane.index then
                r.SetRegionOrMarkerInfo_Value(p,v.obj,"I_LANENUMBER",plan.lane.index)
                assert(r.GetRegionOrMarkerInfo_Value(p,v.obj,"I_LANENUMBER")==plan.lane.index,"Could not assign the song ruler lane")
            end
            entries[#entries+1]=v.key.." "..v.info
        end
    end
    assert(#entries==expected,"Song region count mismatch")
    rememberGenerations(p,plan,entries)
    assert(r.SetProjExtState(p,"N2N","SongRegionsV1","V1\n"..table.concat(entries,"\n"))>0,"Could not save region identities")
    cached={}
end
function M.preferred(recipe)
    for _,tr in ipairs(recipe) do
        if tr.type==4 and tr.active then
            local choice=tr.vst_choice or tr.vsti_choice
            if choice and choice.selection_label then return choice.selection_label end
        end
    end
    return "G"
end
return M
