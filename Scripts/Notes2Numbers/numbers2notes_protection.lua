-- @description Numbers2Notes - Render protection
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Decisions are collected before the undo block. No GUI yield while writing.
local M={}
function M.ask(title,detail,options,more,cancel)
    local request={title=title,detail=detail,options=options,more=more,cancel=cancel}
    local answer=coroutine.yield(request)
    if not answer or (M.checkReview and not M.checkReview()) then return false end
    for _,option in ipairs(options) do if option[1]==answer then return answer end end
    return false
end

function M.validate(events,theory,errors)
    if errors and errors:find("%S") then return nil,errors end
    local ticks,notes,changes=0,0,{}
    for _,event in ipairs(events or {}) do
        local token,len=event[4],event[3]
        if type(token)~="string" or token=="" or not len or len<0 or len~=len or len==math.huge then
            return nil,"Invalid or negative duration near "..tostring(token)
        end
        local prefix=token:sub(1,1)
        if prefix=="{" or prefix=="=" then
            local value=prefix=="=" and token:sub(2) or token:match("BPM:%s*(%d+)")
            local bpm=tonumber(value)
            if event.commandQN and (value:match("^%d+/%d+$") or value:match("%%$")) then
                -- Validated by mapRecords. A meter boundary can precede a pushed note.
            elseif bpm then
                if bpm<2 or bpm>960 then return nil,"Tempo outside 2–960 BPM at "..token end
                changes[#changes+1]={qn=event.commandQN or ticks/960,bpm=bpm}
            elseif prefix=="=" and not theory.key_table[value] then
                return nil,"Unrecognized command "..token
            end
        elseif prefix~="-" then
            local root=token:match("^[#b]?%d")
            local quality=root and token:sub(#root+1) or ""
            local bass=quality:match("/(.*)$")
            if bass then quality=quality:match("^([^/]*)") end
            if len<=0 or not root or not theory.root_table[root] or
               (bass and not theory.root_table[bass]) or not theory.type_table[quality=="" and "z" or quality] then
                return nil,"Check the chord "..token.." before rendering."
            end
            notes=notes+1
        end
        ticks=ticks+len
    end
    if notes==0 then return nil,"No playable chords found. The previous render is unchanged." end
    return {qn=ticks/960,changes=changes}
end

local function guid(item)
    return select(2,reaper.GetSetMediaItemInfo_String(item,"GUID","",false))
end
local function itemInfo(item,key) return reaper.GetMediaItemInfo_Value(item,key) end
local function details(item)
    local r=reaper
    local t=r.GetActiveTake(item)
    local _,name=r.GetSetMediaItemTakeInfo_String(t,"P_NAME","",false)
    local _,notes,cc,text=r.MIDI_CountEvts(t)
    return ("%s\n%.2f–%.2f seconds, %d notes, %d CC, %d text events, %d takes"):format(
        name or "",itemInfo(item,"D_POSITION"),itemInfo(item,"D_POSITION")+itemInfo(item,"D_LENGTH"),
        notes,cc,text,r.CountTakes(item))
end
-- New take-less chord labels only. Keep the item GUID, notes and color intact.
function M.stretchLabel(item)
    local r=reaper
    if not r.GetItemStateChunk or not r.SetItemStateChunk then return end
    local ok,chunk=r.GetItemStateChunk(item,"",false)
    if not ok then return end
    local updated,n=chunk:gsub("(\n[ \t]*IMGRESOURCEFLAGS )%d+",function(prefix)return prefix.."3" end,1)
    if n==0 then updated=chunk:gsub("^(<ITEM[^\n]*\n)","%1IMGRESOURCEFLAGS 3\n",1) end
    if updated~=chunk then return r.SetItemStateChunk(item,updated,false) end
    return true
end

function M.record(item)
    local r=reaper
    local id=guid(item)
    local take=r.GetActiveTake(item)
    local ok,data
    if take then
        ok,data=r.MIDI_GetHash(take,false,"")
        if not ok or not data or data=="" then return end
        local _,tid=r.GetSetMediaItemTakeInfo_String(take,"GUID","",false)
        data=table.concat({data,tid,r.CountTakes(item),itemInfo(item,"B_LOOPSRC"),itemInfo(item,"B_MUTE"),
            string.format("%.8f",r.GetMediaItemTakeInfo_Value(take,"D_STARTOFFS")),
            string.format("%.8f",r.GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")),
            string.format("%.8f",r.GetMediaItemTakeInfo_Value(take,"D_PITCH"))},"|")
    else
        ok,data=r.GetSetMediaItemInfo_String(item,"P_NOTES","",false)
    end
    if not id or id=="" or not ok then return nil end
    local start,length=itemInfo(item,"D_POSITION"),itemInfo(item,"D_LENGTH")
    local record=string.format("%s|%.8f|%.8f|%s",id,start,length,data)
    if take and r.TimeMap2_timeToQN then
        record=record..("|QN:%.10f,%.10f"):format(r.TimeMap2_timeToQN(0,start),r.TimeMap2_timeToQN(0,start+length))
    end
    return record
end

-- Older comparisons store only seconds. Recover their musical bounds from
-- the last rendered step-tempo map. Never guess across ramps or missing data.
local function oldBeat(map,seconds)
    local bpm=tonumber(map:match("^([%d.]+) %d+/%d+"))
    if not bpm or bpm<=0 or seconds<0 then return end
    local elapsed,beats=0,0
    for row in map:gmatch("|([^|]+)") do
        local pos,nextBpm=row:match("^([%d.]+) ([%d.]+) %-?%d+/%-?%d+ false$")
        pos,nextBpm=tonumber(pos),tonumber(nextBpm)
        if not pos or pos<elapsed or not nextBpm or nextBpm<=0 then return end
        if pos>=seconds then break end
        beats=beats+(pos-elapsed)*bpm/60
        elapsed,bpm=pos,nextBpm
    end
    return beats+(seconds-elapsed)*bpm/60
end

local function unchangedMidi(project,item,old)
    local live=M.record(item)
    if not live then return false end
    if live==old then return true end
    local before,a,b=old:match("^(.*)|QN:([%d.-]+),([%d.-]+)$")
    local now,x,y=live:match("^(.*)|QN:([%d.-]+),([%d.-]+)$")
    if not now then return false end
    before=before or old
    if before==now then return true end
    local id,pos,len,data=before:match("^([^|]+)|([^|]+)|([^|]+)|(.+)$")
    local current,settings=now:match("^([^|]+)|[^|]+|[^|]+|(.+)$")
    -- Includes every MIDI event, take identity, take count and playback setting.
    if not id or id~=current or data~=settings then return false end
    if not a then
        local _,map=reaper.GetProjExtState(project,"N2N","ChartTempoV1")
        pos,len=tonumber(pos),tonumber(len)
        if not map or not pos or not len then return false end
        a,b=oldBeat(map,pos),oldBeat(map,pos+len)
    end
    a,b,x,y=tonumber(a),tonumber(b),tonumber(x),tonumber(y)
    return a and b and x and y and math.abs(a-x)<1e-5 and math.abs(b-y)<1e-5
end

local function midiChoice(tr,item,name,old,reason,legacy,batch)
    local r=reaper
    local p,l=itemInfo(item,"D_POSITION"),itemInfo(item,"D_LENGTH")
    if old then
        local a,b,h=old:match("^[^|]+|([^|]+)|([^|]+)|([^|]+)")
        local edits={}
        if tonumber(a) and math.abs(tonumber(a)-p)>1e-7 then edits[#edits+1]="position" end
        if tonumber(b) and math.abs(tonumber(b)-l)>1e-7 then edits[#edits+1]="length" end
        if h~=select(2,r.MIDI_GetHash(r.GetActiveTake(item),false,"")) then edits[#edits+1]="MIDI events" end
        reason="Changed "..(#edits>0 and table.concat(edits,", ") or "take or playback settings")
    end
    local options={}
    local kind=tr.type_id==17 and "N2N MIDI source" or "N2N background grid"
    local title="You've edited the "..kind..". Which MIDI should play?"
    local info="Track: "..name
    local more=reason.."\n"..details(item)
    local count=r.CountTakes(item)
    local takes=math.abs(p)<1e-7 and r.AddTakeToMediaItem and r.SetMediaItemTake_Source
    if legacy then
        title="This project has no saved comparison. Which MIDI should play?"
        info=info.."\n"..details(item)
    end
    if takes then
        options[#options+1]={"active","Play regenerated MIDI and back up my edits (Recommended)",
            "The MIDI will match the chord labels. Your edits stay available as another take."}
        options[#options+1]={"inactive","Play my edits and back up the regenerated MIDI",
            "The new MIDI is saved as another take. Your edits may differ from the chord labels."}
        more=more.."\nBoth takes share the same start and end. A longer take may be cut short."
    else
        info=info.."\nBackup takes are unavailable for this item."
    end
    if count==1 then
        options[#options+1]={"replace","Discard my edits and regenerate MIDI",
            "The MIDI will match the chord labels. No backup take will be kept."}
    else
        info=info.."\nYour existing takes will be preserved."
    end
    if legacy then
        options[#options+1]={"personal","Keep this as separate MIDI",
            "Generate a separate item alongside it. Both may play at once."}
    end
    options[#options+1]={"keep","Keep my edits and skip regeneration for this item",
        "The rest of the chart will update. The chord labels may no longer match what you hear."}
    if batch then
        title="Which source MIDI should play after this update?"
        info=info.."\n"..batch.summary
        more=more.."\n"..table.concat(batch.details,"\n")
        options[#options+1]={"review","Review these items individually","Choose which labels to keep and how to update each MIDI track."}
    end
    return M.ask(title,info,options,more)
end

-- Group only the ordinary legacy layout. Keep ambiguous items in individual review.
local function legacyLabel(note)
    if note=="Rest" or note=="-" then return true end
    local suffix=note:match("^[#b]?[1-7](.*)$") or note:match("^[A-G][#b]?(.*)$")
    if not suffix then return false end
    suffix=suffix:gsub("/[#b]?[1-7]$",""):gsub("/[A-G][#b]?$","")
    return suffix=="" or (musictheory and musictheory.type_table[suffix]~=nil)
end
local function legacyBatch(rows)
    local r=reaper
    local batch={details={},grids={},labels={}}
    local labels,grids=0,0
    for _,tr in ipairs(rows) do
        local track=tr.track_ptr
        if track and tr[4]==1 and select(2,r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:GeneratedV1","",false))~="1" then
            local kind=tr.type_id
            local text=kind==1 or kind==4 or kind==5 or kind==6
            local count=r.CountTrackMediaItems(track)
            local _,name=r.GetTrackName(track)
            for i=0,count-1 do
                local item=r.GetTrackMediaItem(track,i)
                if select(2,r.GetSetMediaItemInfo_String(item,"P_EXT:N2N:RenderV1","",false))~="" then return end
                if text then
                    if r.CountTakes(item)==0 and itemInfo(item,"C_LOCK")==0 then
                        local _,note=r.GetSetMediaItemInfo_String(item,"P_NOTES","",false)
                        if note and note~="" and legacyLabel(note) then
                            batch.labels[item]=true
                            labels=labels+1
                            batch.details[#batch.details+1]=name.."  "..note
                        end
                    end
                elseif count~=1 or itemInfo(item,"C_LOCK")~=0 or not r.GetActiveTake(item)
                    or not r.TakeIsMIDI(r.GetActiveTake(item)) then return
                elseif kind==17 and not batch.source then
                    batch.source,batch.item,batch.name=tr,item,name
                elseif (kind==15 or kind==7) and math.abs(itemInfo(item,"D_POSITION"))<1e-7
                    and r.AddTakeToMediaItem and r.SetMediaItemTake_Source then
                    batch.grids[tr]=true
                    grids=grids+1
                    batch.details[#batch.details+1]=name.." (backup take)"
                else return end
            end
        end
    end
    if not batch.source or grids+labels==0 then return end
    batch.summary="This older project has no comparison data."
    if labels>0 then batch.summary=batch.summary.."\nReplace "..labels.." chord labels. Other text stays in place." end
    if grids>0 then batch.summary=batch.summary.."\nRegenerate background grids and keep the originals as backup takes." end
    return batch
end

function M.planItems(rows,project,duration)
    local r=reaper
    local batch=legacyBatch(rows)
    if batch then
        batch.action=midiChoice(batch.source,batch.item,batch.name,nil,"Legacy MIDI",true,batch)
        if not batch.action then return false end
        if batch.action=="review" then batch=nil end
    end
    for _,tr in ipairs(rows) do
        local track=tr.track_ptr
        tr.replace_items={}
        tr.action,tr.original=nil,nil
        if track and tr[4]==1 then
            local labels=tr.type_id==1 or tr.type_id==4 or tr.type_id==5 or tr.type_id==6
            local _,name=r.GetTrackName(track)
            local _,base=r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:GeneratedV1","",false)
            local own,unknown,personal,changed={},{},{},{}
            for i=0,r.CountTrackMediaItems(track)-1 do
                local item=r.GetTrackMediaItem(track,i)
                local take=r.GetActiveTake(item)
                local midi=take and r.TakeIsMIDI(take)
                if (labels and r.CountTakes(item)==0) or (not labels and midi) then
                    local _,old=r.GetSetMediaItemInfo_String(item,"P_EXT:N2N:RenderV1","",false)
                    local owned=old~="" and old:match("^[^|]+")==guid(item)
                    local locked=itemInfo(item,"C_LOCK")~=0
                    if locked and owned then
                        M.ask("Render stopped",name.." has a locked generated item. No changes made.",{},nil,"Close")
                        return false
                    elseif owned then
                        own[#own+1]={item=item,old=old}
                    elseif base~="1" and old=="" and not locked then
                        unknown[#unknown+1]=item
                    elseif midi then
                        personal[#personal+1]=item
                    end
                end
            end
            if labels then
                for _,v in ipairs(own) do
                    -- Tagged labels are chart output. Manual text has no matching tag.
                    tr.replace_items[#tr.replace_items+1]=v.item
                end
                for _,item in ipairs(unknown) do
                    local _,note=r.GetSetMediaItemInfo_String(item,"P_NOTES","",false)
                    if note and note~="" then changed[#changed+1]=item end
                end
                if batch then
                    for _,item in ipairs(changed) do
                        if batch.labels[item] then tr.replace_items[#tr.replace_items+1]=item end
                    end
                elseif #changed>0 then
                    local list={}
                    for _,item in ipairs(changed) do
                        local _,note=r.GetSetMediaItemInfo_String(item,"P_NOTES","",false)
                        list[#list+1]=("%.2fs  %s"):format(itemInfo(item,"D_POSITION"),note)
                    end
                    local choice=M.ask("Edited or legacy labels · "..name,
                        "These labels cannot be verified. Keep personal text by reviewing individual labels.\n"..table.concat(list,"\n"),
                        {{"review","Review individually"},{"keep","Keep all and generate alongside"},{"replace","Replace all listed labels"}})
                    if not choice then return false end
                    for i,item in ipairs(changed) do
                        local action=choice
                        if action=="review" then
                            action=M.ask(name,list[i],{{"keep","Keep personal item"},{"replace","Replace generated label"}})
                        end
                        if not action then return false end
                        if action=="replace" then tr.replace_items[#tr.replace_items+1]=item end
                    end
                end
            else
                if #own>1 then
                    M.ask("Render stopped","Multiple generated items on "..name..". No changes made.",{},nil,"Close")
                    return false
                end
                local v=own[1]
                if v then
                    tr.original=v.item
                    if unchangedMidi(project,v.item,v.old) then
                        tr.action=r.CountTakes(v.item)==1 and "replace" or "refresh"
                    else tr.action=midiChoice(tr,v.item,name,v.old) end
                    if not tr.action then return false end
                end
                for _,item in ipairs(unknown) do
                    if not tr.original then
                        local action
                        if batch and tr==batch.source then action=batch.action
                        elseif batch and batch.grids[tr] then action="active"
                        else action=midiChoice(tr,item,name,nil,"Legacy MIDI · no original comparison available",true) end
                        if not action then return false end
                        if action~="personal" then tr.original,tr.action=item,action end
                    end
                    if tr.original~=item then personal[#personal+1]=item end
                end
                if tr.action~="keep" then
                    for _,item in ipairs(personal) do
                        local start=itemInfo(item,"D_POSITION")
                        local _,n,cc,txt=r.MIDI_CountEvts(r.GetActiveTake(item))
                        if itemInfo(item,"B_MUTE")==0 and n+cc+txt>0 and start<duration and start+itemInfo(item,"D_LENGTH")>0 then
                            tr.overlap=true
                            break
                        end
                    end
                end
                if tr.action=="replace" then tr.replace_items[1]=tr.original end
            end
        end
    end
    return true
end

-- The new item remains a separate source until REAPER has duplicated its
-- MIDI into the chosen classic take. Never write into a user's pooled source.
function M.finishItems(rows,generated,source)
    local r=reaper
    for _,tr in ipairs(rows) do
        local items=generated[tr.track_ptr]
        local old=tr.original
        if old and tr.action~="replace" then
            local fresh=assert(items and items[1],"No generated MIDI to merge")
            local active=assert(r.GetActiveTake(old))
            local new
            if tr.action~="keep" then
                local take=assert(r.GetActiveTake(fresh))
                local src=assert(r.GetMediaItemTake_Source(take))
                local previous
                if tr.action=="refresh" then
                    -- Refresh only the untouched generated take. Leave the
                    -- musician's inactive takes attached to the same item.
                    new=active
                    previous=r.GetMediaItemTake_Source(active)
                else
                    new=assert(r.AddTakeToMediaItem(old),"Could not add a MIDI take")
                end
                assert(r.SetMediaItemTake_Source(new,src),"Could not copy MIDI source")
                if previous then
                    r.PCM_Source_Destroy(previous)
                    assert(r.SetMediaItemInfo_Value(old,"D_LENGTH",itemInfo(fresh,"D_LENGTH")))
                end
                assert(r.TakeIsMIDI(new),"New take is not MIDI")
                local ok,hash=r.MIDI_GetHash(new,false,"")
                assert(ok and hash==select(2,r.MIDI_GetHash(take,false,"")),"New take verification failed")
                r.GetSetMediaItemTakeInfo_String(new,"P_NAME","N2N generation",true)
            end
            r.SetActiveTake(tr.action=="active" and new or active)
            if source==fresh then source=old end
            assert(r.DeleteTrackMediaItem(tr.track_ptr,fresh))
            items[1]=nil
            -- A kept edit is never reclassified as unmodified generated MIDI.
            if tr.action=="active" or tr.action=="refresh" then items[1]=old
            elseif select(2,r.GetSetMediaItemInfo_String(old,"P_EXT:N2N:RenderV1","",false))=="" then
                assert(r.GetSetMediaItemInfo_String(old,"P_EXT:N2N:RenderV1",guid(old).."|kept",true))
            end
        end
    end
    for _,tr in ipairs(rows) do
        for _,item in ipairs(tr.replace_items) do
            assert(r.DeleteTrackMediaItem(tr.track_ptr,item),"Could not replace generated item")
        end
    end
    return source
end

local function audioTracks(project)
    local r,names=reaper,{}
    for i=0,r.CountTracks(project)-1 do
        local track=r.GetTrack(project,i)
        for j=0,r.CountTrackMediaItems(track)-1 do
            local take=r.GetActiveTake(r.GetTrackMediaItem(track,j))
            if take and not r.TakeIsMIDI(take) then
                names[#names+1]=select(2,r.GetTrackName(track))
                break
            end
        end
    end
    return names
end

-- Compare live REAPER timing with what the last successful render wrote,
-- independently of the new chart. A chart edit isn't a manual map edit.
local function tempoRecord(p)
    local r=reaper
    local n,d,bpm=r.TimeMap_GetTimeSigAtTime(p,0)
    local out={("%.7f %d/%d"):format(bpm,n,d)}
    for i=0,r.CountTempoTimeSigMarkers(p)-1 do
        local ok,pos,_,_,t,num,den,ramp=r.GetTempoTimeSigMarker(p,i)
        assert(ok,"Cannot read tempo map")
        out[#out+1]=("%.7f %.7f %d/%d %s"):format(pos,t,num,den,tostring(ramp))
    end
    return table.concat(out,"|")
end

-- The last command at a given beat wins. A command at zero replaces
-- the starting BPM, just as it does when writing REAPER's first marker.
-- JSFX registration and plug-in initialization can advance the project
-- revision between setup frames. Verify render inputs without serializing FX.
function M.setupCheckpoint(p,rows)
    local r=reaper
    local protected={}
    for _,row in ipairs(rows) do
        if row.track_ptr and row[4]==1 then protected[row.track_ptr]=true end
    end
    local function read()
        local values={tempoRecord(p)}
        local function add(v) values[#values+1]=v end
        local _,nm,nr=r.CountProjectMarkers(p)
        for i=0,nm+nr-1 do
            local ok,isregion,a,b,name,id,color=r.EnumProjectMarkers3(p,i)
            if not ok or ok==0 then return end
            add(isregion);add(a);add(b);add(name);add(id);add(color)
            if r.GetRegionOrMarker and r.GetRegionOrMarkerInfo_Value then
                local obj=r.GetRegionOrMarker(p,i,"")
                if obj then add(r.GetRegionOrMarkerInfo_Value(p,obj,"I_LANENUMBER")) end
            end
        end
        for i=0,r.CountTracks(p)-1 do
            local t=r.GetTrack(p,i)
            add(t);add(r.GetTrackGUID(t));add(r.GetMediaTrackInfo_Value(t,"I_FOLDERDEPTH"))
            add(select(2,r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:ID","",false)))
            local fx=r.TrackFX_GetCount(t)
            add(fx)
            for j=0,fx-1 do add(r.TrackFX_GetFXGUID(t,j)) end
            local n=r.CountTrackMediaItems(t)
            add(n)
            for j=0,n-1 do
                local item=r.GetTrackMediaItem(t,j)
                add(item)
                if protected[t] then
                    local ok,data=r.GetItemStateChunk(item,"",false)
                    if not ok then return end
                    add(data)
                else
                    add(r.GetActiveTake(item) or false)
                    add(itemInfo(item,"D_POSITION"));add(itemInfo(item,"D_LENGTH"))
                end
            end
        end
        return values
    end
    local before=read()
    return function()
        local after=read()
        if not before or not after or #before~=#after then return false end
        for i,v in ipairs(before) do if after[i]~=v then return false end end
        return true
    end
end

-- Resolve simultaneous tempo and meter changes to one REAPER marker.
-- Preserve the pulse: the host sees one quarter for each N2N beat.
function M.mapTiming(plan)
    local changes,byQN={},{}
    local function at(q)
        local key=("%.8f"):format(q)
        if not byQN[key] then
            local c={qn=q}; byQN[key]=c;changes[#changes+1]=c
        end
        return byQN[key]
    end
    for _,c in ipairs(plan.changes) do at(c.qn).bpm=c.bpm end
    for _,m in ipairs(plan.measures) do
        if m.signature then
            local c=at(m.startQN)
            if m.den==8 and (m.top==6 or m.top==12) then
                c.num,c.den=m.top//3,4
            else c.num,c.den=m.top,m.den end
        end
    end
    table.sort(changes,function(a,b)return a.qn<b.qn end)
    local bpm=plan.bpm
    local index=1
    for _,c in ipairs(changes) do
        bpm=c.bpm or bpm;c.bpm=bpm
        if c.qn==0 and c.num then plan.num,plan.den=c.num,c.den end
        while plan.measures[index+1] and plan.measures[index+1].startQN<=c.qn+1e-8 do index=index+1 end
        local m=plan.measures[index]
        if m then c.bar=index;c.offset=(c.qn-m.startQN)*(m.top/(m.endQN-m.startQN))*(m.den==8 and (m.top==6 or m.top==12) and 1/3 or 1) end
    end
    local j=1
    bpm=plan.bpm
    for _,m in ipairs(plan.measures) do
        while changes[j] and changes[j].qn<=m.startQN+1e-8 do bpm=changes[j].bpm;j=j+1 end
        m.bpm=bpm
    end
    plan.changes=changes
end

local function normalizeTempo(plan)
    local changes={}
    for _,c in ipairs(plan.changes) do
        if c.qn==0 then
            plan.bpm=c.bpm
        elseif #changes>0 and changes[#changes].qn==c.qn then
            changes[#changes]=c
        else
            changes[#changes+1]=c
        end
    end
    plan.changes=changes
end

local function requestedTempo(plan)
    local out={("%.10f %d/%d"):format(plan.bpm,plan.num,plan.den)}
    for _,c in ipairs(plan.changes) do
        out[#out+1]=("%.10f %.10f"):format(c.qn,c.bpm)..(c.num and (" %d/%d"):format(c.num,c.den) or "")
    end
    return table.concat(out,"|")
end

function M.rememberTempo(p,plan)
    local r=reaper
    local actual=tempoRecord(p)
    local _,last=r.GetProjExtState(p,"N2N","ChartTempoV1")
    if last~=actual then r.SetProjExtState(p,"N2N","ChartTempoV1",actual) end
    if plan then
        local wanted=requestedTempo(plan)
        local _,prior=r.GetProjExtState(p,"N2N","ChartTempoRequestV1")
        if prior~=wanted then r.SetProjExtState(p,"N2N","ChartTempoRequestV1",wanted) end
    end
end

function M.planTempo(p,plan)
    local r=reaper
    normalizeTempo(plan)
    local _,last=r.GetProjExtState(p,"N2N","ChartTempoV1")
    local actual=tempoRecord(p)
    -- REAPER may round marker positions. Skip only when BOTH the chart
    -- request and the resulting live map still match the successful render.
    if last==actual then
        local _,prior=r.GetProjExtState(p,"N2N","ChartTempoRequestV1")
        if prior==requestedTempo(plan) then plan.keep=true;return true end
    end
    local n,d,bpm=r.TimeMap_GetTimeSigAtTime(p,0)
    local current={("Start  %g BPM  %d/%d"):format(bpm,n,d)}
    local proposed={("Start  %g BPM  %d/%d"):format(plan.bpm,plan.num,plan.den)}
    local count=r.CountTempoTimeSigMarkers(p)
    local base=false
    local same=n==plan.num and d==plan.den and math.abs(bpm-plan.bpm)<1e-7
    for i=0,count-1 do
        local ok,pos,bar,beat,t,num,den,ramp=r.GetTempoTimeSigMarker(p,i)
        assert(ok,"Cannot read tempo map")
        if i==0 and pos==0 then base=true end
        if not (i==0 and base and not ramp) then
            current[#current+1]=("Bar %d + %g  %g BPM  %s%s"):format(bar+1,beat,t,
                num>0 and num.."/"..den or "unchanged meter",ramp and " · ramp" or "")
            local target=plan.changes[i+(base and 0 or 1)]
            local sameMeter=target and ((target.num and num==target.num and den==target.den) or (not target.num and num<=0))
            same=same and not ramp and sameMeter and target~=nil and math.abs(t-target.bpm)<1e-7
               and math.abs(r.TimeMap2_timeToQN(p,pos)-target.qn)<1e-7
        end
    end
    for _,c in ipairs(plan.changes) do
        proposed[#proposed+1]=("Bar %d + %g  %g BPM"):format(c.bar or 1,c.offset or c.qn,c.bpm)..(c.num and ("  %d/%d"):format(c.num,c.den) or "")
    end
    plan.keep=same and #current==#proposed
    if plan.keep then return true end
    local manual=(last~="" and last~=actual) or (last=="" and #current>1)
    local audio=audioTracks(p)
    if #audio>0 or manual then
        local explanation={}
        if manual then
            explanation[#explanation+1]="The chart will replace tempo or meter changes already in REAPER."
        end
        if #audio>0 then
            explanation[#explanation+1]="Changing the timing may move or stretch your recordings."
        end
        local more="Current project\n"..table.concat(current,"\n").."\n\nChart\n"..table.concat(proposed,"\n")
        if #audio>0 then more=more.."\n\nAudio tracks\n"..table.concat(audio,"\n") end
        return M.ask("Use the chart's timing?",table.concat(explanation,"\n"),
            {{"apply","Apply chart timing and continue","Cancel the entire render to leave the project unchanged."}},more)=="apply"
    end
    return true
end

function M.applyTempo(p,plan)
    if plan.keep then return end
    local r=reaper
    local count=r.CountTempoTimeSigMarkers(p)
    local index=-1
    if count>0 and select(2,r.GetTempoTimeSigMarker(p,0))==0 then index=0 end
    for i=count-1,index+1,-1 do assert(r.DeleteTempoTimeSigMarker(p,i),"Cannot change tempo map") end
    assert(r.SetTempoTimeSigMarker(p,index,0,-1,-1,plan.bpm,plan.num,plan.den,false),"Cannot set initial tempo")
    for _,c in ipairs(plan.changes) do
        local pos=r.TimeMap2_QNToTime(p,c.qn)
        assert(r.SetTempoTimeSigMarker(p,c.qn==0 and 0 or -1,pos,-1,-1,c.bpm,
            c.num or 0,c.den or 0,false),"Cannot set tempo event")
    end
    r.UpdateTimeline()
end
return M
