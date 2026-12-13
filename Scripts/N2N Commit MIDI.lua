-- @description N2N Commit MIDI (direct output recording test)
-- @version 0.10.2
-- @author Rock Kennedy
-- @about Select N2N generator tracks in a checklist and record MIDI output
--   directly on all chosen tracks in one pass with all FX enabled.
--   Choose the full song, time selection, or one project region.
--   Place MIDI as legacy takes (empty live take active), muted items, or new muted instrument tracks.
--   Real-time audible/silent capture; replace only eligible performance items within range.
--   TEST ONLY; do not distribute to classrooms before validation.

local r=reaper
local project=r.EnumProjects(-1,"")
local notice, pending, capturing, ui_done, cancel_capture
local function message(s)
  notice=notice and (notice.."\n\n"..s) or s
end
local function need(ok,s) if not ok then error(s,0) end end
local function trackname(tr) local _,n=r.GetTrackName(tr); return n end
local function fxname(tr,i) local _,n=r.TrackFX_GetFXName(tr,i,""); return n end
local function n2n_generator(n)
  n=n:lower():gsub("[_%-]"," ")
  return n:find("n2n arp",1,true) or n:find("n2n drum arranger",1,true) or n:find("n2n step",1,true)
end
local function n2n_fx(n)
  n=n:lower():gsub("[_%-]"," ")
  return n:find("n2n ",1,true)~=nil
end
if r.GetPlayState()~=0 then message("Stop playback before committing MIDI.") end
local function inspect_track(tr)
  local count,active,boundary=0,0,nil
  local kind
  local fx_count=r.TrackFX_GetCount(tr)
  for i=0,fx_count-1 do
    local name=fxname(tr,i)
    if n2n_generator(name) then
      count=count+1
      if r.TrackFX_GetEnabled(tr,i) and not r.TrackFX_GetOffline(tr,i) then
        active=active+1; boundary=i; kind=name
      end
      kind=kind or name
    end
  end
  if count==0 then return nil end
  local reason
  if r.GetMediaTrackInfo_Value(tr,"I_FOLDERDEPTH")>0 then reason="Folder parent"
  elseif r.GetMediaTrackInfo_Value(tr,"B_MUTE")~=0 then reason="Muted"
  elseif r.GetMediaTrackInfo_Value(tr,"I_FXEN")==0 then reason="FX disabled"
  elseif r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")==2 then
    local _,managed=r.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N_COMMIT_LANES","",false)
    if managed~="1" then reason="Existing custom lanes" end
  elseif r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")==1 then reason="Free item positioning"
  elseif r.GetMediaTrackInfo_Value(tr,"C_LANESCOLLAPSED")==2 then reason="Hidden fixed lanes"
  elseif active==0 then reason="Generator bypassed/offline"
  elseif active>1 then reason="Multiple active generators" end
  local label=kind:lower():gsub("[_%-]"," ")
  local typ=label:find("drum arranger",1,true) and "Drum Arranger" or label:find("n2n step",1,true) and "Step" or "Arp"
  return {source=tr,fx_count=fx_count,boundary=boundary,generator_name=kind,type=typ,
    guid=r.GetTrackGUID(tr),name=trackname(tr),number=math.floor(r.GetMediaTrackInfo_Value(tr,"IP_TRACKNUMBER")),
    reason=reason,checked=not reason and r.IsTrackSelected(tr)}
end

local rows={}
for i=0,r.CountTracks(project)-1 do
  local row=inspect_track(r.GetTrack(project,i))
  if row then rows[#rows+1]=row end
end
local eligible=0
for _,row in ipairs(rows) do if not row.reason then eligible=eligible+1 end end
local function list_regions()
  local regions={}
  local i=0
  while true do
    local ok,isrgn,pos,ending,name,id=r.EnumProjectMarkers3(project,i)
    if not ok or ok==0 then break end
    if isrgn and ending>pos+0.0001 then
      regions[#regions+1]={id=id,a=pos,b=ending,name=name~="" and name or ("Region "..id)}
    end
    i=i+1
  end
  table.sort(regions,function(x,y) if x.a==y.a then return x.id<y.id end; return x.a<y.a end)
  return regions
end
local function full_song_end(regions)
  local ending=r.GetProjectLength(project)
  for _,reg in ipairs(regions) do ending=math.max(ending,reg.b) end
  return ending
end
local function format_pos(t)
  return r.format_timestr_pos(t,"",2)
end
local time_a,time_b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
local regions=list_regions()
local range_mode="song"
local region_id=nil

local function resolve_range()
  if range_mode=="section" then
    for _,reg in ipairs(list_regions()) do
      if reg.id==region_id then return reg.a,reg.b,"Section: "..reg.name,true end
    end
    return nil,nil,"Choose a region",true
  elseif range_mode=="selection" then
    local a,b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
    if b>a+0.0001 then return a,b,"Time selection",true end
    return nil,nil,"No time selection",true
  end
  local ending=full_song_end(list_regions())
  if ending>0.0001 then return 0,ending,"Full song",false end
  return nil,nil,"Project has no duration",false
end

-- Legacy N2N conductor items contain channel-16 PC only, or tiny
-- channel-16 cue notes. Preserve these and Topline-owned clips.
local function performance_item(it)
  local tk=r.GetActiveTake(it)
  if not tk or not r.TakeIsMIDI(tk) then return false end
  local _,tag=r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMITTED_MIDI","",false)
  if tag=="1" then return true end
  -- Do not delete alternate takes which may contain original cue material.
  if r.CountTakes(it)~=1 then return false end
  local _,uid=r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMITTED_UID","",false)
  local _,top=r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_TOPLINE_NOTES","",false)
  if uid~="" or top~="" then return false end
  local _,nc=r.MIDI_CountEvts(tk)
  for n=0,nc-1 do
    local ok,_,_,sp,ep,ch,pitch,vel=r.MIDI_GetNote(tk,n)
    if ok then
      local dt=r.MIDI_GetProjTimeFromPPQPos(tk,ep)-r.MIDI_GetProjTimeFromPPQPos(tk,sp)
      if not (ch==15 and vel==1 and pitch>=1 and pitch<=88 and dt<=0.004) then return true end
    end
  end
  return false
end
local function existing_midi(jobs,a,b,placement)
  local count,replacements=0,{}
  for _,job in ipairs(jobs) do
    if not r.ValidatePtr2(project,job.source,"MediaTrack*") then return nil end
    for i=0,r.CountTrackMediaItems(job.source)-1 do
      local it=r.GetTrackMediaItem(job.source,i)
      local tk=r.GetActiveTake(it)
      local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
      local e=p+r.GetMediaItemInfo_Value(it,"D_LENGTH")
      if tk and r.TakeIsMIDI(tk) and p<b-1e-8 and e>a+1e-8 then
        if performance_item(it) then
          count=count+1
          if p>=a-1e-8 and e<=b+1e-8 then
            local _,guid=r.GetSetMediaItemInfo_String(it,"GUID","",false)
            replacements[guid]=true
          end
        end
      end
    end
  end
  return count,replacements
end
local function run_capture(jobs,a,b,range_label,selected_range,silent,replacements,placement)
if #jobs==0 then return end
if r.EnumProjects(-1,"")~=project or r.GetPlayState()~=0 then message("Project changed or transport running. Reopen Commit MIDI."); return end
local chosen={}
for _,job in ipairs(jobs) do
  local tr=job.source
  if not r.ValidatePtr2(project,tr,"MediaTrack*") or r.GetTrackGUID(tr)~=job.guid then message("Track list changed. Reopen Commit MIDI."); return end
  local fresh=inspect_track(tr)
  if not fresh or fresh.reason or fresh.boundary~=job.boundary or fresh.fx_count~=job.fx_count then message("A generator changed. Reopen Commit MIDI."); return end
  chosen[tr]=job
  job.original_mute=r.GetMediaTrackInfo_Value(tr,"B_MUTE")
  job.source_settings={}; job.source_items={}; job.source_guids={}; job.capture_items={}
  job.snapshot_ready=false; job.dest=nil; job.lane_changed=false; job.rollback_chunk=nil; job.items=nil
  job.old_folder_depth=nil; job.lane_snapshot=nil; job.take_changed=false
end

-- Fail before altering anything if an earlier copy of the service is running.
local sec="N2N_COMMIT_MIDI"
local token=tostring(r.time_precise())
local previous=tonumber(r.GetExtState(sec,"heartbeat"))
if previous and math.abs(r.time_precise()-previous)<3 then message("A MIDI commit is already running."); return end
r.SetExtState(sec,"owner",token,false)
r.SetExtState(sec,"heartbeat",token,false)

local old_items={}
for i=0,r.CountSelectedMediaItems(project)-1 do old_items[#old_items+1]=r.GetSelectedMediaItem(project,i) end
local old_tracks={}
for i=0,r.CountSelectedTracks(project)-1 do old_tracks[#old_tracks+1]=r.GetSelectedTrack(project,i) end
local track_states={}
local track_keys={"B_AUTO_RECARM","I_RECARM","I_RECMODE","I_RECMODE_FLAGS","I_RECMONITEMS","I_RECMON","I_RECINPUT","B_MUTE","I_SOLO","I_AUTOMODE"}
local settings_restored=false
local restore_issues={}
local function attempt(label,fn)
  local ok,err=pcall(fn)
  if not ok then restore_issues[#restore_issues+1]=label..": "..tostring(err) end
  return ok
end
local capture_configured=false
local overlap_old,overlap_new
local overlap_diagnostic=""
local overlap_restore={}
local record_configured=false
local repeat_configured=false
local master=r.GetMasterTrack(project)
local old_master_volume=r.GetMediaTrackInfo_Value(master,"D_VOL")
local master_volume_changed=false
local temporary_item_mutes={}
local old_cursor=r.GetCursorPositionEx(project)
local old_view_a,old_view_b=r.GetSet_ArrangeView2(project,false,0,0,0,0)
local old_time_a,old_time_b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
local old_loop_a,old_loop_b=r.GetSet_LoopTimeRange2(project,false,true,0,0,false)
local old_repeat=r.GetSetRepeatEx(project,-1)
local old_record_action
for _,id in ipairs({40252,40076,40253}) do
  if r.GetToggleCommandStateEx(0,id)==1 then old_record_action=id; break end
end
local finished,started,undo_open,setup_done=false,false,false,false
local last_pos=a
local function project_exists()
  local i=0
  while true do
    local p=r.EnumProjects(i,"")
    if not p then return false end
    if p==project then return true end
    i=i+1
  end
end
local function valid_track(t) return t and project_exists() and r.ValidatePtr2(project,t,"MediaTrack*") end
local function valid_item(t) return t and project_exists() and r.ValidatePtr2(project,t,"MediaItem*") end
local function item_guid(it)
  local _,g=r.GetSetMediaItemInfo_String(it,"GUID","",false)
  return g
end
local function active_take_guid(it)
  local take=r.GetActiveTake(it)
  if not take then return "" end
  local _,g=r.GetSetMediaItemTakeInfo_String(take,"GUID","",false)
  return g
end
local function new_source_items(job)
  local source,source_guids=job.source,job.source_guids
  local items={}
  if job.snapshot_ready and valid_track(source) then
    for i=0,r.CountTrackMediaItems(source)-1 do
      local it=r.GetTrackMediaItem(source,i)
      if not source_guids[item_guid(it)] then items[#items+1]=it end
    end
  end
  return items
end
local function originals_intact(job)
  local source,source_guids=job.source,job.source_guids
  if not valid_track(source) then return false end
  local seen={}
  for i=0,r.CountTrackMediaItems(source)-1 do
    local it=r.GetTrackMediaItem(source,i)
    local g=item_guid(it)
    local v=source_guids[g]
    if v then
      seen[g]=true
      if math.abs(r.GetMediaItemInfo_Value(it,"D_POSITION")-v.pos)>1e-8
        or math.abs(r.GetMediaItemInfo_Value(it,"D_LENGTH")-v.len)>1e-8
        or r.CountTakes(it)~=v.takes or active_take_guid(it)~=v.take then return false end
    end
  end
  for g in pairs(source_guids) do if not seen[g] then return false end end
  return true
end
local function recover_originals(job)
  local source,source_guids,source_items=job.source,job.source_guids,job.source_items
  if not job.snapshot_ready then return true end
  if not valid_track(source) then return false end
  if originals_intact(job) then return true end
  -- Only used if REAPER unexpectedly alters the original item structure.
  local found={}
  for i=0,r.CountTrackMediaItems(source)-1 do
    local it=r.GetTrackMediaItem(source,i)
    local g=item_guid(it); if source_guids[g] then found[g]=it end
  end
  local ok=true
  for _,v in ipairs(source_items) do
    local it=found[v.guid] or r.AddMediaItemToTrack(source)
    if not it or not r.SetItemStateChunk(it,v.chunk,false) then ok=false end
  end
  return ok and originals_intact(job)
end
local function find_overlap_actions()
  local section=r.SectionFromUniqueID(0)
  if not section then overlap_diagnostic="Main action section unavailable."; return end
  local media_active,lane_active,seen={},{},{}
  local function inspect(id,name)
    if seen[id] then return end
    seen[id]=true
    local n=(name or ""):lower():gsub("%s+"," ")
    if not n:find("new recording",1,true) or n:find("toggle",1,true) then return end
    local layer=n:find("adds media items in layers",1,true) or n:find("creates new media items",1,true)
    local media=layer or n:find("splits existing items",1,true) or n:find("trims existing items",1,true)
    local lane=n:find("adds lanes",1,true) or n:find("does not add lanes",1,true)
    if not media and not lane then return end
    local state=r.GetToggleCommandStateEx(0,id)
    overlap_diagnostic=overlap_diagnostic..string.format("%d [%d] %s\n",id,state,name)
    if layer then overlap_new=id end
    if state==1 then
      local group=media and media_active or lane_active
      group[#group+1]=id
    end
  end
  for k=0,100000 do
    local id,name=r.kbd_enumerateActions(section,k)
    if not id or id==0 then break end
    inspect(id,name)
  end
  -- Legacy actions can be exposed by command ID even when omitted from
  -- enumeration. Verify their actual names rather than assuming IDs.
  for _,id in ipairs({41329,41330,41331}) do
    inspect(id,r.kbd_getTextFromCmd(id,section))
  end
  -- If layering is already enabled, nothing needs to be changed or
  -- restored. Lane toggles are not evidence that media mode is unknown.
  if overlap_new and r.GetToggleCommandStateEx(0,overlap_new)==1 then
    overlap_old=overlap_new
    return
  end
  if #media_active==1 and #lane_active<=1 then
    overlap_old=media_active[1]
    overlap_restore={overlap_old}
    if #lane_active==1 then overlap_restore[#overlap_restore+1]=lane_active[1] end
  elseif #media_active==0 and #lane_active==1 then
    overlap_old=lane_active[1]
    overlap_restore={overlap_old}
  end
end
local function restore_track_state(v)
  if not valid_track(v.track) then
    restore_issues[#restore_issues+1]="Missing original track: "..v.name
    return
  end
  -- Auto-arm is restored after selection, and explicit arm state last.
  for _,key in ipairs(track_keys) do
    if key~="B_AUTO_RECARM" and key~="I_RECARM" then
      local value=v.values[key]
      if r.GetMediaTrackInfo_Value(v.track,key)~=value then
        attempt(v.name.." "..key,function()
          need(r.SetMediaTrackInfo_Value(v.track,key,value),"Could not restore")
          need(r.GetMediaTrackInfo_Value(v.track,key)==value,"Readback differs")
        end)
      end
    end
  end
end
local function restore_selection()
  if not project_exists() then return end
  r.SelectAllMediaItems(project,false)
  for i=0,r.CountTracks(project)-1 do r.SetTrackSelected(r.GetTrack(project,i),false) end
  for _,tr in ipairs(old_tracks) do if valid_track(tr) then r.SetTrackSelected(tr,true) end end
  for _,it in ipairs(old_items) do if valid_item(it) then r.SetMediaItemSelected(it,true) end end
end
local function track_set(tr,key,value)
  need(r.SetMediaTrackInfo_Value(tr,key,value),"Cannot set "..key)
end
local function snapshot_lanes(job)
  local tr=job.source
  local mode=r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")
  if mode~=2 then return end
  local n=math.floor(r.GetMediaTrackInfo_Value(tr,"I_NUMFIXEDLANES"))
  local v={count=n,settings=math.floor(r.GetMediaTrackInfo_Value(tr,"C_LANESETTINGS")),collapsed=r.GetMediaTrackInfo_Value(tr,"C_LANESCOLLAPSED"),plays={},items={}}
  for i=0,n-1 do v.plays[i]=r.GetMediaTrackInfo_Value(tr,"C_LANEPLAYS:"..i) end
  for i=0,r.CountTrackMediaItems(tr)-1 do
    local it=r.GetTrackMediaItem(tr,i)
    v.items[item_guid(it)]=r.GetMediaItemInfo_Value(it,"I_FIXEDLANE")
  end
  job.lane_snapshot=v
end
local function restore_lane_playback(job,extra_lane)
  local tr,v=job.source,job.lane_snapshot
  local n=math.floor(r.GetMediaTrackInfo_Value(tr,"I_NUMFIXEDLANES"))
  local expected={}
  for i=0,n-1 do expected[i]=v and (v.plays[i] or 0)>0 or (not v and i==0) end
  if extra_lane then expected[extra_lane]=false end
  -- Start with the set playing, then turn off all unwanted lanes.
  track_set(tr,"C_ALLLANESPLAY",1)
  for i=0,n-1 do if not expected[i] then track_set(tr,"C_LANEPLAYS:"..i,0) end end
  for i=0,n-1 do
    need((r.GetMediaTrackInfo_Value(tr,"C_LANEPLAYS:"..i)>0)==expected[i],"Lane playback verification failed on "..job.name)
  end
end
-- Legacy takes: the active take must contain no MIDI, while the actual
-- performance remains intact in an inactive take. Never put cues in the
-- carrier, and never enable all-takes playback.
local live_take_name="N2N Live (empty)"
local function is_empty_midi(tk)
  if not tk or not r.TakeIsMIDI(tk) then return false end
  local ok,n,c,t=r.MIDI_CountEvts(tk)
  return ok and n==0 and c==0 and t==0
end
local function find_live_take(it)
  for i=0,r.CountTakes(it)-1 do
    local tk=r.GetTake(it,i)
    local _,tag=r.GetSetMediaItemTakeInfo_String(tk,"P_EXT:N2N_COMMIT_LIVE","",false)
    if tag=="1" and is_empty_midi(tk) then return tk end
  end
end
local function new_live_take(job,it)
  local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
  local e=p+r.GetMediaItemInfo_Value(it,"D_LENGTH")
  -- Use REAPER's own empty MIDI-item constructor for a valid MIDI source
  -- of the correct length. SetMediaItemTake_Source duplicates an existing
  -- project source, so the template can be removed after assignment.
  local template=r.CreateNewMIDIItemInProj(job.source,p,e,false)
  need(template and template~=it,"Could not create empty MIDI source")
  local original=r.GetActiveTake(template)
  need(is_empty_midi(original),"Empty MIDI source was not empty")
  local live=r.AddTakeToMediaItem(it)
  need(live,"Could not create empty take")
  local source=r.GetMediaItemTake_Source(original)
  need(source and r.SetMediaItemTake_Source(live,source),"Could not assign empty MIDI source")
  need(r.GetMediaItemTake_Source(live)~=source,"Empty take source is not independent")
  need(is_empty_midi(live),"New live take contains MIDI")
  need(r.DeleteTrackMediaItem(job.source,template),"Could not remove temporary MIDI item")
  need(is_empty_midi(live),"Empty take source did not survive template removal")
  r.GetSetMediaItemTakeInfo_String(live,"P_NAME",live_take_name,true)
  r.GetSetMediaItemTakeInfo_String(live,"P_EXT:N2N_COMMIT_LIVE","1",true)
  return live
end
local function select_live(it,live)
  need(is_empty_midi(live),"Live take is not empty")
  need(r.SetMediaItemInfo_Value(it,"B_ALLTAKESPLAY",0),"Cannot disable all-takes playback")
  r.SetActiveTake(live)
  need(r.GetActiveTake(it)==live and r.GetMediaItemInfo_Value(it,"B_ALLTAKESPLAY")==0,"Could not activate only the empty take")
  need(r.SetMediaItemInfo_Value(it,"I_MIXFLAG",1),"Could not preserve overlapping cue playback")
  need(r.SetMediaItemInfo_Value(it,"B_MUTE",0) and r.GetMediaItemInfo_Value(it,"B_MUTE")==0,"Could not unmute take carrier")
  r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMITTED_MIDI","1",true)
  r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMIT_TAKES","1",true)
  r.UpdateItemInProject(it)
end
local function copy_performance_take(from,dest)
  local ok,data=r.MIDI_GetAllEvts(from)
  need(ok,"Cannot read captured MIDI")
  local tk=r.AddTakeToMediaItem(dest)
  need(tk,"Cannot add performance take")
  local src=r.GetMediaItemTake_Source(from)
  need(src and r.SetMediaItemTake_Source(tk,src),"Cannot copy captured source")
  need(r.GetMediaItemTake_Source(tk)~=src and r.TakeIsMIDI(tk),"Copied source is not independent MIDI")
  for _,key in ipairs({"D_STARTOFFS","D_PLAYRATE","D_VOL","D_PAN","D_PITCH","B_PPITCH"}) do
    need(r.SetMediaItemTakeInfo_Value(tk,key,r.GetMediaItemTakeInfo_Value(from,key)),"Cannot copy take "..key)
  end
  local _,name=r.GetSetMediaItemTakeInfo_String(from,"P_NAME","",false)
  r.GetSetMediaItemTakeInfo_String(tk,"P_NAME",name,true)
  local good,copy=r.MIDI_GetAllEvts(tk)
  need(good and copy==data,"Copied MIDI event data differs")
  local item=r.GetMediaItemTake_Item(from)
  local p=r.GetMediaItemInfo_Value(item,"D_POSITION")
  local e=p+r.GetMediaItemInfo_Value(item,"D_LENGTH")
  for _,time in ipairs({p,(p+e)/2,e}) do
    need(math.abs(r.MIDI_GetPPQPosFromProjTime(from,time)-r.MIDI_GetPPQPosFromProjTime(tk,time))<1e-5,"Copied take timing differs")
  end
  return tk
end
local function place_legacy_takes(job)
  local selected={}
  for _,it in ipairs(job.items) do
    local captured=r.GetActiveTake(it)
    need(captured and r.TakeIsMIDI(captured),"Captured take missing")
    local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
    local len=r.GetMediaItemInfo_Value(it,"D_LENGTH")
    local dest,live
    -- Add: only append to an N2N-created carrier with identical item
    -- bounds. Different ranges stay separate; no arbitrary takes touched.
    if not replacements then
      for n=0,r.CountTrackMediaItems(job.source)-1 do
        local candidate=r.GetTrackMediaItem(job.source,n)
        if job.source_guids[item_guid(candidate)] and math.abs(r.GetMediaItemInfo_Value(candidate,"D_POSITION")-p)<1e-7
          and math.abs(r.GetMediaItemInfo_Value(candidate,"D_LENGTH")-len)<1e-7
          and r.GetMediaItemInfo_Value(candidate,"C_MUTE_SOLO")==0 then
          local _,tag=r.GetSetMediaItemInfo_String(candidate,"P_EXT:N2N_COMMIT_TAKES","",false)
          if tag=="1" then
            local blank=find_live_take(candidate)
            if blank then dest,live=candidate,blank; break end
          end
        end
      end
    end
    if dest then
      job.take_changed=true -- rollback the original carrier on any failure
      local tk=copy_performance_take(captured,dest)
      select_live(dest,live)
      need(r.DeleteTrackMediaItem(job.source,it),"Could not remove temporary capture after adding take")
      need(r.ValidatePtr2(project,tk,"MediaItem_Take*") and r.TakeIsMIDI(tk),"Copied performance did not survive")
      selected[#selected+1]=dest
    else
      live=new_live_take(job,it)
      select_live(it,live)
      need(r.ValidatePtr2(project,captured,"MediaItem_Take*") and r.TakeIsMIDI(captured),"Original performance take was lost")
      selected[#selected+1]=it
    end
  end
  job.items=selected
end
local function place_new_track(job)
  local source=job.source
  local index=math.floor(r.GetMediaTrackInfo_Value(source,"IP_TRACKNUMBER"))
  job.old_folder_depth=r.GetMediaTrackInfo_Value(source,"I_FOLDERDEPTH")
  r.InsertTrackAtIndex(index,false)
  local dest=r.GetTrack(project,index)
  need(valid_track(dest) and dest~=source,"Could not create MIDI track")
  job.dest=dest
  track_set(source,"I_FOLDERDEPTH",0)
  track_set(dest,"I_FOLDERDEPTH",job.old_folder_depth)
  r.GetSetMediaTrackInfo_String(dest,"P_NAME",job.name.." — MIDI",true)
  r.GetSetMediaTrackInfo_String(dest,"P_EXT:N2N_COMMIT_SOURCE",job.guid,true)
  for _,key in ipairs({"D_VOL","D_PAN","D_WIDTH","D_DUALPANL","D_DUALPANR","I_PANMODE","D_PANLAW","I_NCHAN","B_MAINSEND","C_MAINSEND_OFFS","C_MAINSEND_NCH","I_CUSTOMCOLOR","I_PHASE"}) do
    track_set(dest,key,r.GetMediaTrackInfo_Value(source,key))
  end
  track_set(dest,"B_MUTE",1)
  track_set(dest,"I_RECARM",0)
  track_set(dest,"B_AUTO_RECARM",0)
  track_set(dest,"I_RECINPUT",-1)
  for i=job.boundary+1,job.fx_count-1 do
    if not n2n_fx(fxname(source,i)) then
      local j=r.TrackFX_GetCount(dest)
      r.TrackFX_CopyToTrack(source,i,dest,j,false)
      need(r.TrackFX_GetCount(dest)==j+1,"Could not copy downstream FX")
      r.TrackFX_SetEnabled(dest,j,r.TrackFX_GetEnabled(source,i))
    end
  end
  for i=0,r.GetTrackNumSends(source,0)-1 do
    local target=r.GetTrackSendInfo_Value(source,0,i,"P_DESTTRACK")
    if valid_track(target) and target~=source and target~=dest then
      local j=r.CreateTrackSend(dest,target)
      need(j>=0,"Could not copy track send")
      for _,key in ipairs({"D_VOL","D_PAN","D_PANLAW","B_MUTE","B_PHASE","B_MONO","I_SENDMODE","I_SRCCHAN","I_DSTCHAN","I_MIDIFLAGS"}) do
        r.SetTrackSendInfo_Value(dest,0,j,key,r.GetTrackSendInfo_Value(source,0,i,key))
      end
    end
  end
  for _,it in ipairs(job.items) do
    need(r.MoveMediaItemToTrack(it,dest),"Could not move captured MIDI")
    need(r.SetMediaItemInfo_Value(it,"B_MUTE",0),"Could not unmute item on muted track")
    r.UpdateItemInProject(it)
  end
end
local function clear_owner()
  if r.GetExtState(sec,"owner")==token then
    r.DeleteExtState(sec,"owner",false); r.DeleteExtState(sec,"heartbeat",false)
  end
end
local function stop_capture()
  if started and project_exists() and (r.GetPlayStateEx(project)&7)~=0 then
    r.Main_OnCommandEx(40667,0,project) -- Stop, save recorded media
  end
  started=false
end
local function restore_capture_settings()
  if not project_exists() or settings_restored then return end
  if master_volume_changed then
    attempt("Master volume",function()
      need(r.SetMediaTrackInfo_Value(master,"D_VOL",old_master_volume),"Could not restore")
      need(math.abs(r.GetMediaTrackInfo_Value(master,"D_VOL")-old_master_volume)<1e-8,"Readback differs")
      master_volume_changed=false
    end)
  end
  for _,v in ipairs(temporary_item_mutes) do
    attempt("Restore previous committed item mute",function()
      need(valid_item(v.item),"Original item disappeared")
      need(r.SetMediaItemInfo_Value(v.item,"B_MUTE_ACTUAL",v.mute),"Could not restore mute")
      need(r.SetMediaItemInfo_Value(v.item,"C_MUTE_SOLO",v.solo),"Could not restore item solo")
      need(r.GetMediaItemInfo_Value(v.item,"B_MUTE_ACTUAL")==v.mute and r.GetMediaItemInfo_Value(v.item,"C_MUTE_SOLO")==v.solo,"Mute/solo readback differs")
    end)
  end
  for _,job in ipairs(jobs) do
    if job.lane_snapshot and job.lane_changed then
      attempt("Restore lane recording settings",function()
        track_set(job.source,"C_LANESETTINGS",job.lane_snapshot.settings & ~1)
        restore_lane_playback(job,nil)
      end)
    end
  end
  for _,v in ipairs(track_states) do restore_track_state(v) end
  if capture_configured then
    attempt("Recording overlap mode",function()
      for _,id in ipairs(overlap_restore) do
        if r.GetToggleCommandStateEx(0,id)~=1 then r.Main_OnCommandEx(id,0,project) end
      end
      for _,id in ipairs(overlap_restore) do
        need(r.GetToggleCommandStateEx(0,id)==1,"Original recording mode readback differs")
      end
    end)
  end
  if repeat_configured then attempt("Repeat",function() r.GetSetRepeatEx(project,old_repeat); need(r.GetSetRepeatEx(project,-1)==old_repeat,"Readback differs") end) end
  if record_configured and old_record_action and old_record_action~=40252 then
    attempt("Recording mode",function()
      r.Main_OnCommandEx(old_record_action,0,project)
      need(r.GetToggleCommandStateEx(0,old_record_action)==1,"Readback differs")
    end)
  end
  settings_restored=true
end
local function restore_view_and_arming()
  if not project_exists() or not undo_open then return end
  -- Prevent auto-arm from changing another track when restoring selection.
  for _,v in ipairs(track_states) do
    if valid_track(v.track) then
      attempt(v.name.." temporarily disable auto-arm",function()
        if r.GetMediaTrackInfo_Value(v.track,"B_AUTO_RECARM")~=0 then r.SetMediaTrackInfo_Value(v.track,"B_AUTO_RECARM",0) end
      end)
    end
  end
  attempt("Original selection",restore_selection)
  for _,v in ipairs(track_states) do
    if valid_track(v.track) then
      for _,key in ipairs({"B_AUTO_RECARM","I_RECARM"}) do
        attempt(v.name.." "..key,function()
          local value=v.values[key]
          if r.GetMediaTrackInfo_Value(v.track,key)~=value then
            need(r.SetMediaTrackInfo_Value(v.track,key,value),"Could not restore")
            need(r.GetMediaTrackInfo_Value(v.track,key)==value,"Readback differs")
          end
        end)
      end
    end
  end
  attempt("Time selection / loop range",function()
    r.GetSet_LoopTimeRange2(project,true,false,old_time_a,old_time_b,false)
    r.GetSet_LoopTimeRange2(project,true,true,old_loop_a,old_loop_b,false)
  end)
  attempt("Edit cursor / arrange view",function()
    r.SetEditCurPos2(project,old_cursor,false,false)
    r.GetSet_ArrangeView2(project,true,0,0,old_view_a,old_view_b)
  end)
end
local function cleanup(success)
  if finished then return end
  finished=true
  if project_exists() then
    attempt("Stop transport",stop_capture)
    attempt("Restore capture settings",restore_capture_settings)
    if not success then
      for _,job in ipairs(jobs) do
        local source=job.source
        attempt("Recover "..job.name,function()
          if valid_track(job.dest) then
            track_set(job.dest,"I_FOLDERDEPTH",0)
            r.DeleteTrack(job.dest); job.dest=nil
            if valid_track(source) and job.old_folder_depth~=nil then track_set(source,"I_FOLDERDEPTH",job.old_folder_depth) end
          end
          if job.rollback_chunk and valid_track(source) and (job.lane_changed or job.take_changed or r.GetMediaTrackInfo_Value(source,"I_FREEMODE")~=job.original_mode) then
            need(r.SetTrackStateChunk(source,job.rollback_chunk,false),"Could not restore original lane layout")
            r.UpdateTimeline()
          end
          local new_items=new_source_items(job)
          local recovered=recover_originals(job)
          if recovered and valid_track(source) then
            for _,it in ipairs(new_items) do
              if valid_item(it) and not job.source_guids[item_guid(it)] then r.DeleteTrackMediaItem(source,it) end
            end
          end
          if valid_track(source) then r.SetMediaTrackInfo_Value(source,"B_MUTE",job.original_mute) end
          need(recovered,"Original item recovery could not be verified; inspect source track")
        end)
      end
    end
    attempt("Restore view and arming",restore_view_and_arming)
    if success and placement=="takes" then
      -- Select the item, not the inactive performance take. The empty
      -- active take is what keeps MIDI from reaching the generator.
      r.SelectAllMediaItems(project,false)
      for _,job in ipairs(jobs) do
        for _,it in ipairs(job.items or {}) do if valid_item(it) then r.SetMediaItemSelected(it,true) end end
      end
    end
    if undo_open then
      attempt("Close undo block",function()
        r.Undo_EndBlock2(project,success and "N2N Commit MIDI" or "N2N Commit MIDI (cancelled or failed)",-1)
      end)
      undo_open=false
    end
    r.TrackList_AdjustWindows(false); r.UpdateArrange()
  end
  clear_owner()
  capturing=false
  cancel_capture=nil
  if success and #restore_issues==0 then ui_done=true end
  if #restore_issues>0 then
    message("Restoration warning — inspect the project before continuing.\n\n"..table.concat(restore_issues,"\n").."\n\nUse REAPER Undo if needed.")
  end
end
r.atexit(function() cleanup(false) end)
local function abort(reason)
  cleanup(false)
  message(reason)
end
cancel_capture=function()
  cleanup(false)
end

-- Use the generator track's native color for the item AND every take,
-- including the empty live take, rather than REAPER's recording-pass colors.
local function match_source_color(job)
  local color=math.floor(r.GetMediaTrackInfo_Value(job.source,"I_CUSTOMCOLOR"))
  if (color & 0x1000000)==0 then
    local native=r.GetTrackColor(job.source)
    color=native~=0 and (native | 0x1000000) or 0
  end
  for _,it in ipairs(job.items or {}) do
    need(r.SetMediaItemInfo_Value(it,"I_CUSTOMCOLOR",color),"Could not set committed item color")
    for n=0,r.CountTakes(it)-1 do
      local tk=r.GetTake(it,n)
      need(r.SetMediaItemTakeInfo_Value(tk,"I_CUSTOMCOLOR",color),"Could not set committed take color")
    end
    r.UpdateItemInProject(it)
  end
end
local function prepare_recording(job)
  local source,generator_name=job.source,job.generator_name
  local items={}
  local notes,cc,cues=0,0,0
  for _,it in ipairs(new_source_items(job)) do
    local take=r.GetActiveTake(it)
    if take and r.TakeIsMIDI(take) then
      local _,nc,ce=r.MIDI_CountEvts(take)
      -- Remove notes beyond the requested range, and trim trailing notes.
      -- Preserve the original pitch, channel, velocity and onset.
      local lo=r.MIDI_GetPPQPosFromProjTime(take,a)
      local hi=r.MIDI_GetPPQPosFromProjTime(take,b)
      r.MIDI_DisableSort(take)
      for j=nc-1,0,-1 do
        local good,_,_,sp,ep,ch,pitch,vel=r.MIDI_GetNote(take,j)
        if good then
          if sp>=hi or ep<=lo then r.MIDI_DeleteNote(take,j)
          else
            local ns,ne=math.max(sp,lo),math.min(ep,hi)
            if ne>ns then
              if ns~=sp or ne~=ep then r.MIDI_SetNote(take,j,nil,nil,ns,ne,nil,nil,nil,true) end
              notes=notes+1
              if n2n_generator(generator_name) and ch==15 and vel==1 and pitch>=1 and pitch<=88 then
                local dt=r.MIDI_GetProjTimeFromPPQPos(take,ne)-r.MIDI_GetProjTimeFromPPQPos(take,ns)
                if dt<=0.004 then cues=cues+1 end
              end
            else r.MIDI_DeleteNote(take,j) end
          end
        end
      end
      for j=ce-1,0,-1 do
        local good,_,_,ppq=r.MIDI_GetCC(take,j)
        if good then
          if ppq<lo or ppq>=hi then r.MIDI_DeleteCC(take,j) else cc=cc+1 end
        end
      end
      r.MIDI_Sort(take)
      local pos=r.GetMediaItemInfo_Value(it,"D_POSITION")
      local ending=pos+r.GetMediaItemInfo_Value(it,"D_LENGTH")
      if ending>b then r.SetMediaItemInfo_Value(it,"D_LENGTH",math.max(0.0001,b-pos)) end
      r.SetMediaItemInfo_Value(it,"B_LOOPSRC",0)
      r.GetSetMediaItemTakeInfo_String(take,"P_NAME","Committed MIDI — "..trackname(source).." — "..range_label,true)
      need(r.SetMediaItemInfo_Value(it,"I_MIXFLAG",1),"Could not enable mixing for the captured item.")
      need(r.SetMediaItemInfo_Value(it,"B_MUTE",1) and r.GetMediaItemInfo_Value(it,"B_MUTE")==1,"Could not mute the captured item.")
      r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMITTED_MIDI","1",true)
      r.UpdateItemInProject(it)
      items[#items+1]=it
    else error("Unexpected non-MIDI recording; cancelling.",0)
    end
  end
  job.items=items
  job.notes,job.cc,job.cues=notes,cc,cues
end

local function complete()
  stop_capture()
  restore_capture_settings()
  need(#restore_issues==0,"Temporary settings could not be fully restored. Cancelling commit.")
  -- Validate every source before changing any recorded material.
  for _,job in ipairs(jobs) do
    need(valid_track(job.source),"Source track disappeared: "..job.name)
    need(originals_intact(job),"REAPER changed an existing item on "..job.name..". Cancelling to protect original content.")
  end
  local successes={}
  local skipped={}
  for _,job in ipairs(jobs) do
    prepare_recording(job)
    if job.notes>job.cues then
      successes[#successes+1]=job
    else
      skipped[#skipped+1]=job.name
    end
  end
  need(#successes>0,"No musical notes captured on any checked track. Original tracks preserved.")
  for _,job in ipairs(jobs) do
    if job.notes<=job.cues then
      if job.rollback_chunk and (job.lane_changed or r.GetMediaTrackInfo_Value(job.source,"I_FREEMODE")~=job.original_mode) then
        need(r.SetTrackStateChunk(job.source,job.rollback_chunk,false),"Could not restore layout on uncaptured track")
        r.UpdateTimeline()
        job.lane_changed=false
        need(originals_intact(job),"Could not verify original items on uncaptured track")
      else
        for _,it in ipairs(new_source_items(job)) do
          if valid_item(it) then r.DeleteTrackMediaItem(job.source,it) end
        end
      end
    end
  end
  for _,job in ipairs(successes) do
    if placement=="track" then
      if job.lane_snapshot then restore_lane_playback(job,nil) end
      place_new_track(job)
    elseif job.lane_snapshot then
      -- Keep muted clips on an existing playing lane, not a newly
      -- recorded silent lane, and preserve original playback flags.
      local playing
      for n=0,job.lane_snapshot.count-1 do if job.lane_snapshot.plays[n]>0 then playing=n; break end end
      need(playing~=nil,"No original playing lane on "..job.name)
      for _,it in ipairs(job.items) do need(r.SetMediaItemInfo_Value(it,"I_FIXEDLANE",playing),"Cannot place muted item") end
      restore_lane_playback(job,nil)
    end
  end
  -- Restore lane structure for the requested placement. Native recording
  -- may create temporary fixed lanes: they must not escape into the result.
  for _,job in ipairs(successes) do
    local tr,v=job.source,job.lane_snapshot
    if not v and r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")==2 then
      job.lane_changed=true
      for n=0,r.CountTrackMediaItems(tr)-1 do
        local it=r.GetTrackMediaItem(tr,n)
        need(r.SetMediaItemInfo_Value(it,"I_FIXEDLANE",0),"Could not restore original single-lane layout")
      end
      track_set(tr,"C_ALLLANESPLAY",1)
      track_set(tr,"I_NUMFIXEDLANES",1)
      track_set(tr,"I_FREEMODE",job.original_mode)
      r.UpdateTimeline()
      need(r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")==job.original_mode,"Unexpected fixed-lane layout remains")
    elseif v then
      local desired=v.count
      local current=math.floor(r.GetMediaTrackInfo_Value(tr,"I_NUMFIXEDLANES"))
      if current>desired then
        for n=0,r.CountTrackMediaItems(tr)-1 do
          local it=r.GetTrackMediaItem(tr,n)
          need(r.GetMediaItemInfo_Value(it,"I_FIXEDLANE")<desired,"Cannot remove a nonempty temporary lane")
        end
        track_set(tr,"I_NUMFIXEDLANES",desired)
        r.UpdateTimeline()
        need(r.GetMediaTrackInfo_Value(tr,"I_NUMFIXEDLANES")==desired,"Temporary lane could not be removed")
      end
    end
  end
  -- Validate original item placement before deleting anything.
  for _,job in ipairs(successes) do
    need(originals_intact(job),"Original item structure changed during placement")
    local v=job.lane_snapshot
    if v then
      for i=0,r.CountTrackMediaItems(job.source)-1 do
        local it=r.GetTrackMediaItem(job.source,i)
        local lane=v.items[item_guid(it)]
        if lane~=nil then need(r.GetMediaItemInfo_Value(it,"I_FIXEDLANE")==lane,"Original lane assignment changed") end
      end
      track_set(job.source,"C_LANESETTINGS",v.settings)
      track_set(job.source,"C_LANESCOLLAPSED",v.collapsed)
    end
  end
  -- Create/append takes after verifying original items and restoring the
  -- track's previous lane structure. No new fixed lanes are requested.
  if placement=="takes" then
    for _,job in ipairs(successes) do
      place_legacy_takes(job)
      need(r.GetMediaTrackInfo_Value(job.source,"I_FREEMODE")==job.original_mode,"Take placement unexpectedly changed track layout")
      if job.lane_snapshot then
        need(r.GetMediaTrackInfo_Value(job.source,"I_NUMFIXEDLANES")==job.lane_snapshot.count,"Take placement unexpectedly created a fixed lane")
      end
    end
  end
  -- Apply color after placement, including takes created or appended to
  -- an existing managed carrier. Do not recolor original cue items.
  for _,job in ipairs(successes) do match_source_color(job) end
  -- Delete explicitly approved, fully contained performance items only
  -- after successful capture and placement; never delete recognized cues.
  for _,job in ipairs(successes) do
    for n=r.CountTrackMediaItems(job.source)-1,0,-1 do
      local it=r.GetTrackMediaItem(job.source,n)
      local guid=item_guid(it)
      if replacements and replacements[guid] and job.source_guids[guid] then
        local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
        local e=p+r.GetMediaItemInfo_Value(it,"D_LENGTH")
        need(performance_item(it) and p>=a-1e-8 and e<=b+1e-8,"Replacement item changed during capture")
        need(r.DeleteTrackMediaItem(job.source,it),"Could not replace previous MIDI item")
      end
    end
  end
  for _,job in ipairs(successes) do
    if replacements then
      for n=0,r.CountTrackMediaItems(job.source)-1 do
        local it=r.GetTrackMediaItem(job.source,n)
        need(not replacements[item_guid(it)],"An approved replacement clip remains")
      end
    end
  end
  cleanup(true)
  if #skipped>0 then
    ui_done=false
    message("No musical notes captured on: "..table.concat(skipped,", ")..". Existing clips on those tracks were retained.")
  end
end
local function poll()
  if finished then return end
  r.SetExtState(sec,"heartbeat",tostring(r.time_precise()),false)
  local ok,err=xpcall(function()
    need(project_exists() and r.EnumProjects(-1,"")==project,"Project switched; capture cancelled.")
    for _,job in ipairs(jobs) do need(valid_track(job.source),"Source track was removed; capture cancelled.") end
    local ps=r.GetPlayStateEx(project)
    local pos=r.GetPlayPositionEx(project)
    if (ps&4)~=0 then
      last_pos=math.max(last_pos,pos)
      if pos>=b then complete(); return end
      if pos<a-0.5 and r.time_precise()-setup_done>10 then error("Transport did not reach the capture range.",0) end
    elseif r.time_precise()-setup_done>0.5 then
      if last_pos>=b-0.15 then complete(); return end
      error("Recording stopped before the requested end. Original unchanged.",0)
    end
    r.defer(poll)
  end,function(e) return tostring(e) end)
  if not ok then abort("Capture failed: "..err) end
end
local ok,err=xpcall(function()
  need(old_record_action~=nil,"Could not identify REAPER's current recording mode.")
  -- Do not run playback in a mode that can write or preview automation.
  local global_auto=r.GetGlobalAutomationOverride()
  need(global_auto==-1 or global_auto==0 or global_auto==1 or global_auto==5,"Switch global automation to Read/Trim before committing MIDI.")
  if global_auto==-1 then
    need(r.GetMediaTrackInfo_Value(master,"I_AUTOMODE")<=1,"Switch master automation to Read/Trim before committing MIDI.")
    for i=0,r.CountTracks(project)-1 do
      local tr=r.GetTrack(project,i)
      need(r.GetMediaTrackInfo_Value(tr,"I_AUTOMODE")<=1,"Switch automation to Read/Trim on "..trackname(tr).." before committing MIDI.")
    end
  end
  for i=0,r.CountTracks(project)-1 do
    local tr=r.GetTrack(project,i)
    local v={track=tr,name=trackname(tr),values={}}
    for _,key in ipairs(track_keys) do v.values[key]=r.GetMediaTrackInfo_Value(tr,key) end
    track_states[#track_states+1]=v
  end
  r.Undo_BeginBlock2(project); undo_open=true
  -- Snapshot source media before REAPER records into the existing track.
  -- Never rely on selected items after recording to identify the new material.
  local has_items=false
  for _,job in ipairs(jobs) do
    local source=job.source
    local ok,chunk=r.GetTrackStateChunk(source,"",false)
    need(ok,"Cannot snapshot source track for safe recovery")
    job.rollback_chunk=chunk
    job.original_mode=r.GetMediaTrackInfo_Value(source,"I_FREEMODE")
    snapshot_lanes(job)
    for i=0,r.CountTrackMediaItems(source)-1 do
      local it=r.GetTrackMediaItem(source,i)
      local g=item_guid(it)
      local ok,chunk=r.GetItemStateChunk(it,"",false)
      need(ok and g and g~="","Could not snapshot original items on "..job.name)
      local v={guid=g,chunk=chunk,pos=r.GetMediaItemInfo_Value(it,"D_POSITION"),len=r.GetMediaItemInfo_Value(it,"D_LENGTH"),takes=r.CountTakes(it),take=active_take_guid(it)}
      job.source_items[#job.source_items+1]=v; job.source_guids[g]=v
      -- Only items intersecting capture (including a conservative
      -- post-stop margin) need overlap protection.
      if v.pos<b+1 and v.pos+v.len>a then has_items=true end
    end
    job.snapshot_ready=true
  end
  -- Prevent previously committed MIDI (including manually unmuted clips)
  -- from feeding the generator during a new capture. Restore exact mute/solo.
  for _,job in ipairs(jobs) do
    for i=0,r.CountTrackMediaItems(job.source)-1 do
      local it=r.GetTrackMediaItem(job.source,i)
      local _,tag=r.GetSetMediaItemInfo_String(it,"P_EXT:N2N_COMMITTED_MIDI","",false)
      if tag=="1" or (replacements and replacements[item_guid(it)]) then
        local mute=r.GetMediaItemInfo_Value(it,"B_MUTE_ACTUAL")
        local solo=r.GetMediaItemInfo_Value(it,"C_MUTE_SOLO")
        if mute~=1 or solo~=0 then
          temporary_item_mutes[#temporary_item_mutes+1]={item=it,mute=mute,solo=solo}
          need(r.SetMediaItemInfo_Value(it,"B_MUTE",1) and r.GetMediaItemInfo_Value(it,"B_MUTE")==1,"Could not mute prior committed MIDI")
        end
      end
    end
  end
  if has_items then
    find_overlap_actions()
    if not overlap_old or not overlap_new then
      r.ShowConsoleMsg("\nN2N Commit MIDI: recording actions (ID [toggle state] name)\n"..overlap_diagnostic)
      error("Cannot verify overlapping recording settings. Set Options > Overlapping recording behavior > Add media items in layers, then retry. Original items retained.",0)
    end
    if overlap_old~=overlap_new then
      capture_configured=true
      r.Main_OnCommandEx(overlap_new,0,project)
    end
    need(r.GetToggleCommandStateEx(0,overlap_new)==1,"Could not enable separate recorded items safely.")
  end
  for _,job in ipairs(jobs) do
    if job.lane_snapshot then
      job.lane_changed=true
      track_set(job.source,"C_LANESETTINGS",(job.lane_snapshot.settings & ~5)|18)
    end
  end
  -- Protect all other tracks from recording, without disarming input monitors.
  for i=0,r.CountTracks(project)-1 do
    local tr=r.GetTrack(project,i)
    if not chosen[tr] then
      local mode=r.GetMediaTrackInfo_Value(tr,"I_RECMODE")
      if mode~=2 then
        need(r.SetMediaTrackInfo_Value(tr,"I_RECMODE",2) and r.GetMediaTrackInfo_Value(tr,"I_RECMODE")==2,"Could not protect non-selected track "..trackname(tr))
      end
    end
  end
  for _,job in ipairs(jobs) do
    local source=job.source
    r.SetMediaTrackInfo_Value(source,"B_AUTO_RECARM",0)
    r.SetMediaTrackInfo_Value(source,"I_RECMODE",4)
    r.SetMediaTrackInfo_Value(source,"I_RECMODE_FLAGS",0)
    r.SetMediaTrackInfo_Value(source,"I_RECMONITEMS",1)
    r.SetMediaTrackInfo_Value(source,"I_RECARM",1)
    need(r.GetMediaTrackInfo_Value(source,"I_RECMODE")==4 and r.GetMediaTrackInfo_Value(source,"I_RECARM")==1,"Could not set MIDI output recording on "..job.name)
  end
  repeat_configured=true; r.GetSetRepeatEx(project,0)
  record_configured=true; r.Main_OnCommandEx(40252,0,project)
  r.SetEditCurPos2(project,a,false,false)
  if silent then
    -- Silence only the final audio path. Do not mute generator tracks,
    -- change the playrate or edit the tempo map.
    for i=0,r.CountTrackEnvelopes(master)-1 do
      local env=r.GetTrackEnvelope(master,i)
      local _,name=r.GetEnvelopeName(env,"")
      if name:lower():find("volume",1,true) then
        local ok,chunk=r.GetEnvelopeStateChunk(env,"",false)
        need(ok and not chunk:match("\nACT%s+1[%s\n]"),"Silent capture is unavailable with active master volume automation. Choose audible capture.")
      end
    end
    for n=-1,r.CountTracks(project)-1 do
      local tr=n==-1 and master or r.GetTrack(project,n)
      for i=0,r.GetTrackNumSends(tr,1)-1 do
        if r.GetTrackSendInfo_Value(tr,1,i,"I_SRCCHAN")>=0 and r.GetTrackSendInfo_Value(tr,1,i,"B_MUTE")==0 then
          need(tr==master and r.GetTrackSendInfo_Value(tr,1,i,"I_SENDMODE")==0,"Silent capture cannot silence a direct or pre-fader hardware audio send. Choose audible capture.")
        end
      end
    end
    master_volume_changed=true
    need(r.SetMediaTrackInfo_Value(master,"D_VOL",0),"Could not silence the master output.")
    need(r.GetMediaTrackInfo_Value(master,"D_VOL")==0,"Could not verify silence at the master fader.")
  end
  -- Verify every track after arming in case grouping affected another track.
  for _,v in ipairs(track_states) do
    local expected=chosen[v.track] and 4 or 2
    need(r.GetMediaTrackInfo_Value(v.track,"I_RECMODE")==expected,"Recording setup changed unexpectedly on "..v.name)
    if chosen[v.track] then need(r.GetMediaTrackInfo_Value(v.track,"I_RECARM")==1,"Record arm changed unexpectedly on "..v.name) end
  end
  r.TrackList_AdjustWindows(false); r.UpdateArrange()
  capturing=true
  started=true; setup_done=r.time_precise()
  r.Main_OnCommandEx(1013,0,project)
  r.defer(poll)
end,function(e) return tostring(e) end)
if not ok then abort("Capture setup failed: "..err) end

end -- run_capture

-- Checklist uses native gfx, no additional extension dependency.
if eligible==0 then
  message(#rows==0 and "No N2N Arp, Drum Arranger or Step tracks found." or "No eligible N2N generator tracks. Enable/unmute the desired tracks and try again.")
end
local offset=0
local last_down=false
local silent=false
local placement="takes" -- default: empty active take, stored MIDI inactive
local w=680
local h=math.min(690,math.max(378,268+#rows*32))
-- Center on the display from which the user launched the action, using
-- the native REAPER work-area API (including taskbar/menu-bar offsets).
local mx,my=r.GetMousePosition()
local l,t,rr,bb=r.my_getViewport(0,0,0,0,mx,my,mx+1,my+1,true)
if type(l)=="number" and type(t)=="number" and type(rr)=="number" and type(bb)=="number" and rr>l and bb>t then
  local x=math.max(l,math.floor(l+(rr-l-w)/2))
  local y=math.max(t,math.floor(t+(bb-t-h)/2))
  gfx.init("N2N Commit MIDI",w,h,0,x,y)
else
  gfx.init("N2N Commit MIDI",w,h)
end
local function text_at(x,y,label,rr,gg,bb)
  gfx.set(rr or .90,gg or .92,bb or .95,1); gfx.x=x; gfx.y=y; gfx.drawstr(label)
end
local function button(x,y,bw,bh,label,enabled,pressed)
  local hot=gfx.mouse_x>=x and gfx.mouse_x<x+bw and gfx.mouse_y>=y and gfx.mouse_y<y+bh
  gfx.set(enabled and (hot and .19 or .13) or .10,enabled and (hot and .42 or .30) or .12,enabled and (hot and .43 or .32) or .14,1)
  gfx.rect(x,y,bw,bh,1)
  gfx.set(.32,.48,.50,enabled and 1 or .4); gfx.rect(x,y,bw,bh,0)
  local tw,th=gfx.measurestr(label)
  text_at(x+(bw-tw)/2,y+(bh-th)/2,label,enabled and .95 or .50,enabled and .98 or .52,enabled and .98 or .53)
  return enabled and hot and pressed
end
local function picker()
  local key=gfx.getchar()
  if ui_done or key<0 or r.EnumProjects(-1,"")~=project then
    if capturing and cancel_capture then cancel_capture() end
    gfx.quit(); return
  end
  if key==27 then
    if pending then pending=nil
    elseif capturing and cancel_capture then cancel_capture()
    else gfx.quit(); return end
  end
  local down=(gfx.mouse_cap&1)~=0
  local pressed=down and not last_down
  last_down=down
  local W,H=gfx.w,gfx.h
  local overlay=notice or pending or capturing
  local main_pressed=pressed and not overlay
  local main_key=not overlay and key or 0
  local count=0
  for _,row in ipairs(rows) do if row.checked then count=count+1 end end
  local visible=math.max(0,math.floor((H-257)/32))
  if gfx.mouse_wheel~=0 then
    offset=math.max(0,math.min(math.max(0,#rows-visible),offset-(gfx.mouse_wheel>0 and 3 or -3)))
    gfx.mouse_wheel=0
  end
  offset=math.min(offset,math.max(0,#rows-visible))
  gfx.set(.10,.12,.15,1); gfx.rect(0,0,W,H,1)
  gfx.setfont(1,"Arial",19)
  text_at(16,12,"Commit MIDI — Select generator tracks")
  gfx.setfont(1,"Arial",14)
  text_at(16,41,"Capture range",.66,.73,.80)
  local function range_button(x,bw,label,mode,enabled)
    local active=range_mode==mode
    local hit=button(x,62,bw,28,label,enabled,main_pressed)
    if active then
      gfx.set(.30,.90,.70,1); gfx.rect(x,62,bw,28,0); gfx.rect(x+1,63,bw-2,26,0)
    end
    return hit
  end
  time_a,time_b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
  regions=list_regions()
  if range_button(16,112,"Full song","song",true) then range_mode="song" end
  if range_button(136,134,"Time selection","selection",time_b>time_a+0.0001) then range_mode="selection" end
  if range_button(278,math.max(120,W-294),"Section (choose region)","section",#regions>0) then
    local entries={}
    for _,reg in ipairs(regions) do
      -- Region names are user text, not gfx menu control syntax.
      local name=reg.name:gsub("[|!#<>]"," "):gsub("[%c]"," ")
      entries[#entries+1]=(region_id==reg.id and range_mode=="section" and "!" or "")..
        string.format("%d. %s  [%s - %s]",reg.id,name,format_pos(reg.a),format_pos(reg.b))
    end
    gfx.x,gfx.y=278,90
    local c=gfx.showmenu(table.concat(entries,"|"))
    if c>0 and regions[c] then range_mode="section"; region_id=regions[c].id end
  end
  local a,b,range_label,selected_range=resolve_range()
  local range_text=a and (range_label.."  |  "..format_pos(a).." - "..format_pos(b)..string.format("  (%.1f sec)",b-a)) or range_label
  while #range_text>4 and gfx.measurestr(range_text)>W-34 do range_text=range_text:sub(1,-2) end
  text_at(16,99,range_text,.66,.80,.84)
  if button(16,129,92,27,count==eligible and "None" or "All",true,main_pressed) then
    local value=count~=eligible
    for _,row in ipairs(rows) do row.checked=value and not row.reason end
    count=value and eligible or 0
  end
  text_at(120,135,string.format("%d of %d eligible selected",count,eligible),.76,.86,.88)
  if #rows>visible and visible>0 then
    if button(W-106,129,40,27,"Up",offset>0,main_pressed) then offset=math.max(0,offset-visible) end
    if button(W-60,129,44,27,"Down",offset+visible<#rows,main_pressed) then offset=math.min(#rows-visible,offset+visible) end
  end
  for slot=1,visible do
    local row=rows[offset+slot]
    if not row then break end
    local y=165+(slot-1)*32
    local hot=gfx.mouse_x>=16 and gfx.mouse_x<W-16 and gfx.mouse_y>=y and gfx.mouse_y<y+30
    gfx.set(hot and .20 or .15,hot and .24 or .18,hot and .27 or .21,1); gfx.rect(16,y,W-32,30,1)
    if hot and main_pressed and not row.reason then row.checked=not row.checked; count=count+(row.checked and 1 or -1) end
    gfx.set(row.reason and .35 or .55,row.reason and .35 or .72,row.reason and .35 or .72,1); gfx.rect(24,y+6,18,18,0)
    if row.checked then
      gfx.set(.30,.90,.70,1); gfx.rect(26,y+8,14,14,1)
      gfx.set(.08,.18,.16,1); gfx.line(28,y+15,31,y+18,1); gfx.line(31,y+18,38,y+11,1)
    end
    local label=string.format("%d. %s",row.number,row.name)
    local available=math.max(30,W-300)
    while #label>4 and gfx.measurestr(label)>available do label=label:sub(1,-2) end
    if label~=string.format("%d. %s",row.number,row.name) then label=label.."..." end
    text_at(52,y+7,label,row.reason and .55 or .91,row.reason and .58 or .94,row.reason and .61 or .96)
    text_at(W-236,y+7,row.type..(row.reason and " — "..row.reason or ""),.66,.77,.81)
  end
  local py=H-81
  text_at(16,py+7,"Placement",.66,.73,.80)
  for i,opt in ipairs({{"muted","Muted Clips"},{"takes","Legacy Takes"},{"track","New Tracks"}}) do
    local x=110+(i-1)*math.floor((W-126)/3)
    local bw=math.floor((W-126)/3)-8
    if button(x,py,bw,30,opt[2],true,main_pressed) then placement=opt[1] end
    if placement==opt[1] then gfx.set(.30,.90,.70,1); gfx.rect(x,py,bw,30,0); gfx.rect(x+1,py+1,bw-2,28,0) end
  end
  local by=H-43
  if button(16,by,166,30,silent and "Silent capture" or "Audible capture",true,main_pressed) then silent=not silent end
  text_at(192,by+7,"Real-time",.65,.72,.78)
  local go=button(W-245,by,144,30,"Commit ("..count..")",count>0 and a~=nil,main_pressed)
  if button(W-91,by,75,30,"Cancel",true,main_pressed) then gfx.quit(); return end
  local function begin(jobset,replace)
    pending=nil
    capturing=true
    run_capture(jobset.jobs,jobset.a,jobset.b,jobset.label,jobset.partial,jobset.silent,replace,jobset.placement)
    if not cancel_capture then capturing=false end
  end
  if go or (main_key==13 and count>0 and a~=nil) then
    local jobs={}
    for _,row in ipairs(rows) do if row.checked and not row.reason then jobs[#jobs+1]=row end end
    local n,replace=existing_midi(jobs,a,b,placement)
    if n==nil then message("Track list changed. Close and reopen Commit MIDI.")
    else
      local jobset={jobs=jobs,a=a,b=b,label=range_label,partial=selected_range,silent=silent,placement=placement,count=n,replace=replace,replace_count=0}
      for _ in pairs(replace) do jobset.replace_count=jobset.replace_count+1 end
      if n>0 then pending=jobset else begin(jobset,nil) end
    end
    pressed=false -- do not pass the initiating click through to a modal
  end
  -- Draw our own modal over the centered picker. No OS message boxes.
  if notice or pending or capturing then
    gfx.set(0,0,0,.68); gfx.rect(0,0,W,H,1)
    local bw=math.min(540,W-24)
    local bh=math.min(H-16,notice and 255 or 226)
    local x,y=math.floor((W-bw)/2),math.floor((H-bh)/2)
    gfx.set(.13,.17,.21,1); gfx.rect(x,y,bw,bh,1)
    gfx.set(.32,.65,.64,1); gfx.rect(x,y,bw,bh,0)
    gfx.setfont(1,"Arial",18)
    text_at(x+16,y+13,notice and "Commit MIDI" or pending and "Existing MIDI clips" or "Capturing MIDI...")
    gfx.setfont(1,"Arial",14)
    local function wrapped(str,yy)
      local maxw=bw-32
      for paragraph in (str.."\n"):gmatch("([^\n]*)\n") do
        local line=""
        for word in paragraph:gmatch("%S+") do
          local trial=line=="" and word or line.." "..word
          if gfx.measurestr(trial)>maxw and line~="" then
            if yy<y+bh-55 then text_at(x+16,yy,line,.84,.88,.91) end
            yy=yy+19; line=word
          else line=trial end
        end
        if yy<y+bh-55 then text_at(x+16,yy,line,.84,.88,.91) end
        yy=yy+19
      end
    end
    local btn_y=y+bh-42
    if notice then
      wrapped(notice,y+42)
      if button(x+bw-106,btn_y,90,30,"Close",true,pressed) then gfx.quit(); return end
    elseif pending then
      local p=pending
      wrapped(string.format("%d overlapping performance MIDI clip(s) on the selected tracks.\nReplace: remove %d clip(s) fully inside the range after successful capture. Cues and clips crossing the range are retained.\nAdd: keep existing MIDI; append a take when the range matches.",p.count,p.replace_count),y+43)
      local b1=button(x+16,btn_y,112,30,"Replace",p.replace_count>0,pressed)
      local b2=button(x+136,btn_y,112,30,"Add",true,pressed)
      local b3=button(x+bw-106,btn_y,90,30,"Cancel",true,pressed)
      if b1 then begin(p,p.replace)
      elseif b2 then begin(p,nil)
      elseif b3 then pending=nil end
    else
      wrapped("Real-time capture in progress. The new MIDI will remain silent. Original settings will be restored when capture finishes.",y+43)
      if button(x+bw-106,btn_y,90,30,"Cancel",true,pressed) and cancel_capture then cancel_capture() end
    end
  end
  gfx.update()
  r.defer(picker)
end
picker()
