-- @noindex
-- Real decision logic and take routing, isolated host operations.
local guard=dofile("Scripts/Notes2Numbers/numbers2notes_protection.lua")
local r={}
reaper=r
local function choose(answer,fn,fragment)
    local co=coroutine.create(fn)
    local ok,prompt=coroutine.resume(co)
    assert(ok,prompt)
    assert(type(prompt)=="table" and (prompt.more or prompt.detail):find(fragment,1,true),tostring(prompt))
    if fragment=="MIDI events" then
        assert(prompt.options[1][1]=="active" and prompt.options[2][1]=="inactive")
        assert(prompt.options[3][1]=="replace" and prompt.options[4][1]=="keep")
        assert(prompt.options[1][2]:find("Recommended",1,true))
        assert(prompt.options[4][3]:find("rest of the chart",1,true))
        assert(prompt.title:find("N2N MIDI source",1,true) and not prompt.detail:find("CC"))
        for _,option in ipairs(prompt.options) do assert(option[3]:find("chord labels",1,true)) end
    end
    local found=not answer
    for _,pair in ipairs(prompt.options) do if pair[1]==answer then found=true end end
    assert(found,"missing option "..tostring(answer))
    local success,value=coroutine.resume(co,answer)
    assert(success,value)
    assert(coroutine.status(co)=="dead")
    return value
end
local function makeItem(id,hash)
    local item={GUID=id,D_POSITION=0,D_LENGTH=4,takes={}}
    local t={GUID=id.."take",item=item,src=hash}
    item.takes[1]=t
    item.active=t
    return item
end
local track={}
function r.GetTrackName() return true,"Test Track" end
function r.GetSetMediaTrackInfo_String() return true,"1" end
function r.CountTrackMediaItems(t) return #t end
function r.GetTrackMediaItem(t,i) return t[i+1] end
function r.GetActiveTake(item) return item.active end
function r.CountTakes(item) return #item.takes end
function r.TakeIsMIDI(t) return t.src~="audio" end
function r.GetMediaItemInfo_Value(item,k) return item[k] or 0 end
function r.GetMediaItemTakeInfo_Value(t,k) return t[k] or 0 end
function r.GetSetMediaItemInfo_String(item,k,v,set)
    if set then item[k]=v end
    return true,item[k] or ""
end
r.GetSetMediaItemTakeInfo_String=r.GetSetMediaItemInfo_String
function r.MIDI_CountEvts() return true,2,1,0 end
function r.MIDI_GetHash(t) return true,t.src end
function r.DeleteTrackMediaItem(t,item) assert(t==track and not item.deleted);item.deleted=true;return true end
function r.GetMediaItemTake_Source(t) return t.src end
function r.AddTakeToMediaItem(item)
    local t={item=item,GUID="new"}
    table.insert(item.takes,t)
    return t
end
function r.SetMediaItemTake_Source(t,src) t.src=src;return true end
function r.SetActiveTake(t) t.item.active=t end
local key="P_EXT:N2N:RenderV1"
for _,choice in ipairs({"keep","replace","active","inactive",false}) do
    local old=makeItem("old","original")
    old[key]=guard.record(old)
    old.active.src="edited"
    local fresh=makeItem("fresh","render")
    local audio=makeItem("audio","audio")
    audio.C_LOCK=1
    track={old,audio}
    local rows={{"Source",false,false,1,type_id=17,track_ptr=track}}
    local ready=choose(choice,function() return guard.planItems(rows,"A",8) end,"MIDI events")
    assert(not audio.deleted and not old.deleted and not fresh.deleted)
    if choice then
        assert(ready)
        local generated={[track]={fresh}}
        local source=guard.finishItems(rows,generated,fresh)
        if choice=="replace" then
            assert(old.deleted and not fresh.deleted and source==fresh)
        else
            assert(not old.deleted and fresh.deleted and source==old and old.takes[1].src=="edited")
            assert(#old.takes==(choice=="keep" and 1 or 2))
            assert(old.active.src==(choice=="active" and "render" or "edited"))
            if choice~="keep" then assert(old.takes[2].src=="render") end
        end
        assert(not audio.deleted)
    else assert(not ready) end
end
local writes=0
function r.CountTracks() return 1 end
function r.GetTrack() return track end
function r.TimeMap_GetTimeSigAtTime() return 4,4,110 end
function r.CountTempoTimeSigMarkers() return 2 end
function r.GetTempoTimeSigMarker(_,i) return true,i*8,i*4,0,110+i*5,4,4,false end
function r.TimeMap2_QNToTime(_,qn) return qn/2 end
function r.TimeMap2_timeToQN(_,pos) return pos*2 end
function r.DeleteTempoTimeSigMarker(_,i) assert(i==1);writes=writes+1;return true end
function r.SetTempoTimeSigMarker() writes=writes+1;return true end
function r.UpdateTimeline() end
local timing=""
function r.GetProjExtState() return 1,timing end
function r.SetProjExtState(_,_,_,v) timing=v end
for _,answer in ipairs({false,"apply"}) do
    local plan={bpm=120,num=4,den=4,changes={{qn=8,bpm=90}}}
    local ready=choose(answer,function() return guard.planTempo("A",plan) end,"Audio tracks")
    assert(writes==0 and ready==not not answer)
    if ready then guard.applyTempo("A",plan) end
    assert(writes==(answer=="apply" and 3 or 0))
end
print("PASS four edit choices, cancel, active source, locked audio and tempo retention")

track={}
guard.rememberTempo("A")
local changed={bpm=85,num=4,den=4,changes={}}
assert(guard.planTempo("A",changed) and not changed.keep)
timing="earlier map"
assert(not choose(false,function() return guard.planTempo("A",changed) end,"Current project"))
local old=makeItem("generated","before")
local backup={item=old,src="edit"}
old.takes[2]=backup
old[key]=guard.record(old)
track={old}
local rows={{"Source",false,false,1,type_id=17,track_ptr=track}}
assert(guard.planItems(rows,"A",8) and rows[1].action=="refresh")
function r.PCM_Source_Destroy(src) assert(src=="before") end
function r.SetMediaItemInfo_Value(t,k,v) t[k]=v;return true end
local fresh=makeItem("fresh","after")
fresh.D_LENGTH=8
assert(guard.finishItems(rows,{[track]={fresh}},fresh)==old)
assert(#old.takes==2 and old.active.src=="after" and old.takes[2].src=="edit" and old.D_LENGTH==8)
print("PASS silent chart tempo change, manual timing protection and backup take preservation")

-- A tempo marker changes elapsed seconds without editing the grid or source.
for _,kind in ipairs({7,15,17}) do
    local item=makeItem("original","notes")
    track={item}
    local targets={{"Grid",false,false,1,type_id=kind,track_ptr=track}}
    local function plan() return guard.planItems(targets,"A",10) end
    function r.TimeMap2_timeToQN(_,s) return s*2 end
    local record=guard.record(item)
    local legacy=record:match("^(.*)|QN:")
    timing="120.0000000 4/4|0.0000000 120.0000000 4/4 false"
    function r.TimeMap2_timeToQN(_,s) return s<=2 and s*2 or 4+(s-2)*1.5 end
    item.D_LENGTH=2+4/1.5
    for _,saved in ipairs({legacy,record}) do
        item[key]=saved
        assert(plan() and targets[1].action=="replace")
        item.active.src="changed"
        assert(not choose(false,plan,"events"))
        item.active.src="notes"
        item.D_LENGTH=item.D_LENGTH-.1
        assert(not choose(false,plan,"length"))
        item.D_LENGTH=item.D_LENGTH+.1
        item.D_POSITION=.2
        assert(not choose(false,plan,"position"))
        item.D_POSITION=0
        item.B_MUTE=1
        assert(not choose(false,plan,"length"))
        item.B_MUTE=0
    end
    item[key]=legacy
    timing="120.0000000 4/4|0.0000000 120.0000000 4/4 true"
    assert(not choose(false,plan,"length"))
    timing="120.0000000 4/4|2.0000000 90.0000000 0/0 false"
    item.D_LENGTH=4
    item[key]=guard.record(item):match("^(.*)|QN:")
    function r.TimeMap2_timeToQN(_,s) return s*2 end
    item.D_LENGTH=3.5
    assert(plan() and targets[1].action=="replace")
    timing=""
    assert(not choose(false,plan,"length"))
end
print("PASS tempo-only rescaling, legacy timing, trims, moves, MIDI and mute protection")

-- A chart starts with an override, then two commands on one beat.
-- Simulate an audio track and a host that rounds a marker position.
local map,stored={{0,120,4,4}},{}
track={makeItem("recording","audio")}
writes=0
function r.GetProjExtState(_,_,k) return 1,stored[k] or "" end
function r.SetProjExtState(_,_,k,v) stored[k]=v;return 1 end
function r.TimeMap_GetTimeSigAtTime() return 4,4,map[1][2] end
function r.CountTempoTimeSigMarkers() return #map end
function r.GetTempoTimeSigMarker(_,i)
    local m=map[i+1]
    return true,m[1],2*i,0,m[2],m[3],m[4],false
end
function r.TimeMap2_QNToTime(_,q) return q*60/map[1][2] end
function r.TimeMap2_timeToQN(_,s) return s*map[1][2]/60 end
function r.SetTempoTimeSigMarker(_,i,pos,_,_,bpm,num,den)
    writes=writes+1
    map[i==-1 and #map+1 or i+1]={pos>0 and pos+0.000002 or pos,bpm,num,den}
    return true
end
local function chart(bpm)
    return {bpm=120,num=4,den=4,changes={{qn=0,bpm=90},{qn=8,bpm=80},{qn=8,bpm=bpm or 105}}}
end
local first=chart()
assert(choose("apply",function() return guard.planTempo("A",first) end,"Audio tracks"))
guard.applyTempo("A",first)
guard.rememberTempo("A",first)
assert(writes==2 and #map==2 and map[1][2]==90 and map[2][2]==105)
for i=1,2 do
    local nextRender=chart()
    assert(guard.planTempo("A",nextRender) and nextRender.keep)
    guard.applyTempo("A",nextRender)
    guard.rememberTempo("A",nextRender)
    assert(writes==2)
end
assert(not choose(false,function() return guard.planTempo("A",chart(95)) end,"Audio tracks"))
map[2][2]=93
assert(not choose(false,function() return guard.planTempo("A",chart()) end,"Current project"))
assert(writes==2 and map[2][2]==93)
stored={}
map[2]={8*60/90,105,4,4}
local legacy=chart()
assert(guard.planTempo("A",legacy) and legacy.keep)
print("PASS first-beat override, repeated updates with audio, legacy map and manual tempo protection")
