-- @description N2N Commit MIDI - BPM experiment (DISPOSABLE PROJECT COPY ONLY)
-- @version 0.1.0
-- @author Rock Kennedy
-- @about Select N2N generator tracks in a checklist and record MIDI output
--   directly on all chosen tracks in one pass with all FX enabled.
--   Choose the full song, time selection, or one project region.
--   Leave new MIDI recordings muted on their original tracks.
--   Existing items and generator patterns are retained.
--   TEST ONLY; do not distribute to classrooms before validation.

local r=reaper
local project=r.EnumProjects(-1,"")
local title="N2N Commit MIDI — BPM Experiment"
local function message(s) r.MB(s,title,0) end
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
if r.GetPlayState()~=0 then message("Stop playback before committing MIDI."); return end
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
  elseif r.GetMediaTrackInfo_Value(tr,"I_FREEMODE")==2 then reason="Fixed lanes"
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

local function run_capture(jobs,a,b,range_label,selected_range,speed)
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
local record_configured=false
local repeat_configured=false
local master=r.GetMasterTrack(project)
local old_rate=r.Master_GetPlayRate(project)
local old_master_volume=r.GetMediaTrackInfo_Value(master,"D_VOL")
local old_bpm=r.GetProjectTimeSignature2(project)
local tempo_changed=false
local original_items={}
local original_markers={}
local capture_a,capture_b=a,b
local qn_a=r.TimeMap2_timeToQN(project,a)
local qn_b=r.TimeMap2_timeToQN(project,b)
local captured_bounds={}
local master_volume_changed=false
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
  if not section then return end
  for i=0,100000 do
    local id,name=r.kbd_enumerateActions(section,i)
    if not id or id==0 then break end
    local n=(name or ""):lower()
    if n:find("new recording",1,true) and (n:find("new media items",1,true) or n:find("splits existing items",1,true) or n:find("trims existing items",1,true) or n:find("new takes",1,true)) then
      if n:find("new media items",1,true) and not n:find("splits existing",1,true) and not n:find("trims existing",1,true) then overlap_new=id end
      if r.GetToggleCommandStateEx(0,id)==1 then overlap_old=id end
    end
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
local function check_original_timeline(in_beats)
  for _,v in ipairs(original_items) do
    need(valid_item(v.item),"An original item disappeared")
    local p=r.GetMediaItemInfo_Value(v.item,"D_POSITION")
    local e=p+r.GetMediaItemInfo_Value(v.item,"D_LENGTH")
    if in_beats then
      need(math.abs(r.TimeMap2_timeToQN(project,p)-v.qp)<1e-5 and math.abs(r.TimeMap2_timeToQN(project,e)-v.qe)<1e-5,"Original item failed to follow tempo")
    else
      need(math.abs(p-v.p)<1e-7 and math.abs(e-v.e)<1e-7,"Original item did not return to its position")
    end
  end
  local seen=0
  for i=0,#original_markers do
    local ok,region,p,e,name,id=r.EnumProjectMarkers3(project,i)
    if not ok or ok==0 then break end
    local v=original_markers[i+1]
    need(v and v.id==id and v.region==region and v.name==name,"Marker/region list changed")
    if in_beats then
      need(math.abs(r.TimeMap2_timeToQN(project,p)-v.qp)<1e-5 and (not region or math.abs(r.TimeMap2_timeToQN(project,e)-v.qe)<1e-5),"Marker/region failed to follow tempo")
    else
      need(math.abs(p-v.p)<1e-7 and (not region or math.abs(e-v.e)<1e-7),"Marker/region did not return to its position")
    end
    seen=seen+1
  end
  need(seen==#original_markers,"Marker/region count changed")
end
local function restore_capture_settings()
  if not project_exists() or settings_restored then return end
  if tempo_changed then
    attempt("Restore original BPM",function()
      r.SetCurrentBPM(project,old_bpm,false)
      need(math.abs(r.GetProjectTimeSignature2(project)-old_bpm)<0.001,"BPM readback differs")
      tempo_changed=false
      check_original_timeline(false)
    end)
  end
  if master_volume_changed then
    attempt("Master volume",function()
      need(r.SetMediaTrackInfo_Value(master,"D_VOL",old_master_volume),"Could not restore")
      need(math.abs(r.GetMediaTrackInfo_Value(master,"D_VOL")-old_master_volume)<1e-8,"Readback differs")
      master_volume_changed=false
    end)
  end
  for _,v in ipairs(track_states) do restore_track_state(v) end
  if overlap_old and overlap_new and overlap_old~=overlap_new and capture_configured then
    attempt("Recording overlap mode",function()
      r.Main_OnCommandEx(overlap_old,0,project)
      need(r.GetToggleCommandStateEx(0,overlap_old)==1,"Readback differs")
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
    if undo_open then
      attempt("Close undo block",function()
        r.Undo_EndBlock2(project,success and "N2N Commit MIDI" or "N2N Commit MIDI (cancelled or failed)",-1)
      end)
      undo_open=false
    end
    r.TrackList_AdjustWindows(false); r.UpdateArrange()
  end
  clear_owner()
  if #restore_issues>0 then
    message("Restoration warning — inspect the project before continuing.\n\n"..table.concat(restore_issues,"\n").."\n\nUse REAPER Undo if needed.")
  end
end
r.atexit(function() cleanup(false) end)
local function abort(reason)
  cleanup(false)
  message(reason)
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
  if tempo_changed then
    for _,job in ipairs(jobs) do
      for _,it in ipairs(new_source_items(job)) do
        local take=r.GetActiveTake(it)
        need(take and r.TakeIsMIDI(take),"Unexpected non-MIDI capture")
        local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
        local e=p+r.GetMediaItemInfo_Value(it,"D_LENGTH")
        local _,nc,cc=r.MIDI_CountEvts(take)
        local v={item=it,take=take,qp=r.TimeMap2_timeToQN(project,p),qe=r.TimeMap2_timeToQN(project,e),notes={},cc={}}
        for n=0,nc-1 do
          local ok,_,_,sp,ep=r.MIDI_GetNote(take,n)
          need(ok,"Could not read captured note")
          v.notes[#v.notes+1]={r.MIDI_GetProjQNFromPPQPos(take,sp),r.MIDI_GetProjQNFromPPQPos(take,ep)}
        end
        for n=0,cc-1 do
          local ok,_,_,ppq=r.MIDI_GetCC(take,n)
          need(ok,"Could not read captured CC")
          v.cc[#v.cc+1]=r.MIDI_GetProjQNFromPPQPos(take,ppq)
        end
        need(r.SetMediaItemInfo_Value(it,"C_BEATATTACHMODE",1),"Could not set beat-based item timebase")
        captured_bounds[#captured_bounds+1]=v
      end
    end
  end
  restore_capture_settings()
  for _,v in ipairs(captured_bounds) do
    local p=r.GetMediaItemInfo_Value(v.item,"D_POSITION")
    local e=p+r.GetMediaItemInfo_Value(v.item,"D_LENGTH")
    need(math.abs(r.TimeMap2_timeToQN(project,p)-v.qp)<1e-5 and math.abs(r.TimeMap2_timeToQN(project,e)-v.qe)<1e-5,"Captured item moved in beats after tempo restoration")
    local _,nc,cc=r.MIDI_CountEvts(v.take)
    need(nc==#v.notes and cc==#v.cc,"Captured event count changed")
    for n,expected in ipairs(v.notes) do
      local ok,_,_,sp,ep=r.MIDI_GetNote(v.take,n-1)
      need(ok and math.abs(r.MIDI_GetProjQNFromPPQPos(v.take,sp)-expected[1])<1e-5 and math.abs(r.MIDI_GetProjQNFromPPQPos(v.take,ep)-expected[2])<1e-5,"Captured note moved in beats after tempo restoration")
    end
    for n,expected in ipairs(v.cc) do
      local ok,_,_,ppq=r.MIDI_GetCC(v.take,n-1)
      need(ok and math.abs(r.MIDI_GetProjQNFromPPQPos(v.take,ppq)-expected)<1e-5,"Captured controller moved in beats after tempo restoration")
    end
  end
  need(#restore_issues==0,"Temporary settings could not be fully restored. Cancelling commit.")
  -- Validate every source before changing any recorded material.
  for _,job in ipairs(jobs) do
    need(valid_track(job.source),"Source track disappeared: "..job.name)
    need(originals_intact(job),"REAPER changed an existing item on "..job.name..". Cancelling to protect original content.")
  end
  local successes={}
  local report={}
  for _,job in ipairs(jobs) do
    prepare_recording(job)
    if job.notes>job.cues then
      successes[#successes+1]=job
      report[#report+1]=string.format("%s: %d notes, %d CC/expression%s",job.name,job.notes,job.cc,job.cues>0 and string.format(" (%d possible cue notes; inspect)",job.cues) or "")
    else
      report[#report+1]=job.name..": no musical notes — original retained"
    end
  end
  need(#successes>0,"No musical notes captured on any checked track. Original tracks preserved.")
  for _,job in ipairs(jobs) do
    if job.notes<=job.cues then
      for _,it in ipairs(new_source_items(job)) do
        if valid_item(it) then r.DeleteTrackMediaItem(job.source,it) end
      end
    end
  end
  local result=string.format("Committed MIDI on %d track(s).\n%s\n\n",#successes,range_label)..table.concat(report,"\n").."\n\n"
  result=result.."New MIDI items are muted on their original tracks. No generators or tracks were disabled. To use the committed performance, bypass the N2N generator in the FX chain and unmute its new MIDI items."
  -- Preserve the original selection rather than automatically selecting copies.
  cleanup(true)
  message(result)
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
      if pos>=capture_b then complete(); return end
      if pos<capture_a-0.5 and r.time_precise()-setup_done>10 then error("Transport did not reach the capture range.",0) end
    elseif r.time_precise()-setup_done>0.5 then
      if last_pos>=capture_b-0.001 then complete(); return end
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
  if speed>1 then
    need(r.CountTempoTimeSigMarkers(project)==0,"BPM test requires a constant-tempo project with no tempo/time-signature markers.")
    need(math.abs(old_rate-1)<0.001,"Set master playrate to 1.0 before the BPM test.")
    need(r.GetSetProjectInfo(project,"PROJECT_TIMEBASE",0,false)==1,"Set project timebase to Beats (position, length, rate) first.")
    need(speed>old_bpm,"Test BPM must be higher than original BPM.")
    for i=0,r.CountMediaItems(project)-1 do
      local it=r.GetMediaItem(project,i)
      local take=r.GetActiveTake(it)
      need(take and r.TakeIsMIDI(take),"BPM test supports MIDI-only test projects.")
      local p=r.GetMediaItemInfo_Value(it,"D_POSITION")
      local e=p+r.GetMediaItemInfo_Value(it,"D_LENGTH")
      original_items[#original_items+1]={item=it,p=p,e=e,qp=r.TimeMap2_timeToQN(project,p),qe=r.TimeMap2_timeToQN(project,e)}
    end
    local i=0
    while true do
      local ok,region,p,e,name,id=r.EnumProjectMarkers3(project,i)
      if not ok or ok==0 then break end
      original_markers[#original_markers+1]={region=region,p=p,e=e,name=name,id=id,qp=r.TimeMap2_timeToQN(project,p),qe=r.TimeMap2_timeToQN(project,e)}
      i=i+1
    end
  end
  r.Undo_BeginBlock2(project); undo_open=true
  -- Snapshot source media before REAPER records into the existing track.
  -- Never rely on selected items after recording to identify the new material.
  local has_items=false
  for _,job in ipairs(jobs) do
    local source=job.source
    for i=0,r.CountTrackMediaItems(source)-1 do
      local it=r.GetTrackMediaItem(source,i)
      local g=item_guid(it)
      local ok,chunk=r.GetItemStateChunk(it,"",false)
      need(ok and g and g~="","Could not snapshot original items on "..job.name)
      local v={guid=g,chunk=chunk,pos=r.GetMediaItemInfo_Value(it,"D_POSITION"),len=r.GetMediaItemInfo_Value(it,"D_LENGTH"),takes=r.CountTakes(it),take=active_take_guid(it)}
      job.source_items[#job.source_items+1]=v; job.source_guids[g]=v
      has_items=true
    end
    job.snapshot_ready=true
  end
  find_overlap_actions()
  if has_items then
    need(overlap_old and overlap_new,"Cannot identify the non-destructive recording overlap mode. No recording started; original items retained.")
    capture_configured=true
    if overlap_old~=overlap_new then r.Main_OnCommandEx(overlap_new,0,project) end
    need(r.GetToggleCommandStateEx(0,overlap_new)==1,"Could not enable separate recorded items safely.")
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
  if speed>1 then
    -- Test actual project BPM, not playrate. Keep generators processing.
    for i=0,r.CountTrackEnvelopes(master)-1 do
      local env=r.GetTrackEnvelope(master,i)
      local _,name=r.GetEnvelopeName(env,"")
      if name:lower():find("playrate",1,true) or name:lower():find("play rate",1,true) or name:lower():find("volume",1,true) then
        local ok,chunk=r.GetEnvelopeStateChunk(env,"",false)
        need(ok and not chunk:match("\nACT%s+1[%s\n]"),"Fast capture is unavailable with active master volume or playrate automation. Use normal capture.")
      end
    end
    master_volume_changed=true
    need(r.SetMediaTrackInfo_Value(master,"D_VOL",0),"Could not silence the master output.")
    tempo_changed=true
    r.SetCurrentBPM(project,speed,false)
    need(math.abs(r.GetProjectTimeSignature2(project)-speed)<0.001,"REAPER did not accept the requested BPM.")
    need(r.CountTempoTimeSigMarkers(project)==0,"Unexpected tempo marker created")
    check_original_timeline(true)
    capture_a=r.TimeMap2_QNToTime(project,qn_a)
    capture_b=r.TimeMap2_QNToTime(project,qn_b)
    last_pos=capture_a
    r.SetEditCurPos2(project,capture_a,false,false)
  end
  -- Verify every track after arming in case grouping affected another track.
  for _,v in ipairs(track_states) do
    local expected=chosen[v.track] and 4 or 2
    need(r.GetMediaTrackInfo_Value(v.track,"I_RECMODE")==expected,"Recording setup changed unexpectedly on "..v.name)
    if chosen[v.track] then need(r.GetMediaTrackInfo_Value(v.track,"I_RECARM")==1,"Record arm changed unexpectedly on "..v.name) end
  end
  r.TrackList_AdjustWindows(false); r.UpdateArrange()
  started=true; setup_done=r.time_precise()
  r.Main_OnCommandEx(1013,0,project)
  r.defer(poll)
end,function(e) return tostring(e) end)
if not ok then abort("Capture setup failed: "..err) end

end -- run_capture

-- Checklist uses native gfx, no additional extension dependency.
if eligible==0 then
  message(#rows==0 and "No N2N Arp, Drum Arranger or Step tracks found." or "No eligible N2N generator tracks. Enable/unmute the desired tracks and try again.")
  return
end
local offset=0
local last_down=false
local speed=500
local w=680
local h=math.min(650,math.max(340,230+#rows*32))
-- Center on the display from which the user launched the action, using
-- the native REAPER work-area API (including taskbar/menu-bar offsets).
local mx,my=r.GetMousePosition()
local l,t,rr,bb=r.my_getViewport(0,0,0,0,mx,my,mx+1,my+1,true)
if type(l)=="number" and type(t)=="number" and type(rr)=="number" and type(bb)=="number" and rr>l and bb>t then
  local x=math.max(l,math.floor(l+(rr-l-w)/2))
  local y=math.max(t,math.floor(t+(bb-t-h)/2))
  gfx.init("N2N Commit MIDI — BPM Test",w,h,0,x,y)
else
  gfx.init("N2N Commit MIDI — BPM Test",w,h)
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
  if key<0 or key==27 then gfx.quit(); return end
  if r.EnumProjects(-1,"")~=project then gfx.quit(); return end
  local down=(gfx.mouse_cap&1)~=0
  local pressed=down and not last_down
  last_down=down
  local W,H=gfx.w,gfx.h
  local count=0
  for _,row in ipairs(rows) do if row.checked then count=count+1 end end
  local visible=math.max(0,math.floor((H-219)/32))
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
    local hit=button(x,62,bw,28,label,enabled,pressed)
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
  if button(16,129,92,27,count==eligible and "None" or "All",true,pressed) then
    local value=count~=eligible
    for _,row in ipairs(rows) do row.checked=value and not row.reason end
    count=value and eligible or 0
  end
  text_at(120,135,string.format("%d of %d eligible selected",count,eligible),.76,.86,.88)
  if #rows>visible and visible>0 then
    if button(W-106,129,40,27,"Up",offset>0,pressed) then offset=math.max(0,offset-visible) end
    if button(W-60,129,44,27,"Down",offset+visible<#rows,pressed) then offset=math.min(#rows-visible,offset+visible) end
  end
  for slot=1,visible do
    local row=rows[offset+slot]
    if not row then break end
    local y=165+(slot-1)*32
    local hot=gfx.mouse_x>=16 and gfx.mouse_x<W-16 and gfx.mouse_y>=y and gfx.mouse_y<y+30
    gfx.set(hot and .20 or .15,hot and .24 or .18,hot and .27 or .21,1); gfx.rect(16,y,W-32,30,1)
    if hot and pressed and not row.reason then row.checked=not row.checked; count=count+(row.checked and 1 or -1) end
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
  local by=H-43
  if button(16,by,150,30,speed>1 and (speed.." BPM (test)") or "Normal speed",true,pressed) then
    speed=(speed==500 and 960) or (speed==960 and 1) or 500
  end
  text_at(176,by+7,speed>1 and "Experimental" or "Real-time capture",.65,.72,.78)
  local go=button(W-245,by,144,30,"Commit ("..count..")",count>0 and a~=nil,pressed)
  if button(W-91,by,75,30,"Cancel",true,pressed) then gfx.quit(); return end
  gfx.update()
  if go or (key==13 and count>0 and a~=nil) then
    local jobs={}
    for _,row in ipairs(rows) do if row.checked and not row.reason then jobs[#jobs+1]=row end end
    gfx.quit()
    if speed>1 and r.MB("DISPOSABLE PROJECT COPY ONLY. This test temporarily changes project tempo to "..speed.." BPM and silences the master, without changing playrate. Close other editing scripts first. Timing, duration, tempo restoration and undo are not validated. Use a separately saved copy, not the original project. Continue?",title,4)~=6 then return end
    run_capture(jobs,a,b,range_label,selected_range,speed)
    return
  end
  r.defer(picker)
end
picker()
