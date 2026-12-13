-- @description N2N Commit MIDI (real-time capture test)
-- @version 0.2.0
-- @author Rock Kennedy
-- @about Capture generator output using real REAPER transport and MIDI output
--   recording on a temporary MIDI-only receiving track. Keep the original
--   generator and its patterns intact. Create a clean instrument-track copy.
--   TEST ONLY; do not distribute to classrooms before validation.

local r=reaper
local project=r.EnumProjects(-1,"")
local title="N2N Commit MIDI — Real-time Test"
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
if r.CountSelectedTracks(project)~=1 then message("Select exactly one MIDI generator track."); return end
local source=r.GetSelectedTrack(project,0)
if r.GetMediaTrackInfo_Value(source,"I_FOLDERDEPTH")>0 then message("Select a generator track rather than a folder parent."); return end
if r.GetMediaTrackInfo_Value(source,"B_MUTE")~=0 then message("Unmute the source generator before capturing it."); return end
if r.GetMediaTrackInfo_Value(source,"I_FXEN")==0 then message("Enable the source track FX before capturing."); return end
local fx_count=r.TrackFX_GetCount(source)
if fx_count==0 then message("The selected track has no FX."); return end
local boundary,recognized=nil,0
for i=0,fx_count-1 do
  if n2n_generator(fxname(source,i)) and r.TrackFX_GetEnabled(source,i) and not r.TrackFX_GetOffline(source,i) then
    boundary=i; recognized=recognized+1
  end
end
if recognized>1 then message("This test version supports one active N2N generator per track."); return end
if not boundary then
  local names={}
  for i=0,fx_count-1 do names[#names+1]=string.format("%d: %s",i+1,fxname(source,i)) end
  local ok,answer=r.GetUserInputs(title,1,"Last MIDI-generating FX number:", "")
  if not ok then return end
  local v=tonumber(answer)
  if not v or v%1~=0 or v<1 or v>fx_count then message("Invalid FX number.\n\n"..table.concat(names,"\n")); return end
  boundary=v-1
  if not r.TrackFX_GetEnabled(source,boundary) or r.TrackFX_GetOffline(source,boundary) then message("The selected FX is disabled or offline."); return end
end
local generator_name=fxname(source,boundary)
local a,b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
local selected_range=b>a+0.0001
if not selected_range then a,b=0,r.GetProjectLength(project) end
if b<=a+0.0001 then message("Set a time selection covering the desired song or section."); return end

local range=string.format("%.2f–%.2f sec",a,b)
local prompt="Capture "..generator_name.." on ["..trackname(source).."]?\nRange: "..range..
  "\n\nThis version plays the selected range in real time and records MIDI output. The original generator and its input routing remain in place. Its downstream FX are temporarily bypassed. Stop playback early to cancel.\n\nDo not change tracks, recording settings or project tabs during capture."
if r.MB(prompt,title,4)~=6 then return end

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
local saved_enabled,record_modes={},{}
local capture,dest,send=nil,nil,nil
local old_cursor=r.GetCursorPositionEx(project)
local old_repeat=r.GetSetRepeatEx(project,-1)
local old_record_action
for _,id in ipairs({40252,40076,40253}) do
  if r.GetToggleCommandStateEx(0,id)==1 then old_record_action=id; break end
end
local original_mute=r.GetMediaTrackInfo_Value(source,"B_MUTE")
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
local function restore_fx()
  if valid_track(source) then
    for i,enabled in pairs(saved_enabled) do r.TrackFX_SetEnabled(source,i,enabled) end
  end
  saved_enabled={}
end
local function restore_selection()
  if not project_exists() then return end
  r.SelectAllMediaItems(project,false)
  for i=0,r.CountTracks(project)-1 do r.SetTrackSelected(r.GetTrack(project,i),false) end
  for _,tr in ipairs(old_tracks) do if valid_track(tr) then r.SetTrackSelected(tr,true) end end
  for _,it in ipairs(old_items) do if valid_item(it) then r.SetMediaItemSelected(it,true) end end
end
local function clone_mix_and_fx()
  -- Insert immediately BEFORE the original, so even a folder-closing leaf
  -- retains its original folder-depth marker. Never duplicate managed GUIDs,
  -- instance IDs, source items, track groups, or N2N registration metadata.
  local index=math.floor(r.GetMediaTrackInfo_Value(source,"IP_TRACKNUMBER"))-1
  r.InsertTrackAtIndex(index,false)
  dest=r.GetTrack(project,index)
  need(valid_track(dest) and dest~=source,"Could not create destination track.")
  r.GetSetMediaTrackInfo_String(dest,"P_NAME",trackname(source).." — MIDI",true)
  for _,key in ipairs({"D_VOL","D_PAN","D_WIDTH","D_DUALPANL","D_DUALPANR","I_PANMODE","D_PANLAW","I_NCHAN","B_MAINSEND","C_MAINSEND_OFFS","C_MAINSEND_NCH","I_CUSTOMCOLOR","I_PHASE"}) do
    r.SetMediaTrackInfo_Value(dest,key,r.GetMediaTrackInfo_Value(source,key))
  end
  r.SetMediaTrackInfo_Value(dest,"B_MUTE",1)
  r.SetMediaTrackInfo_Value(dest,"I_RECARM",0)
  r.SetMediaTrackInfo_Value(dest,"I_RECMON",0)
  r.SetMediaTrackInfo_Value(dest,"I_RECINPUT",-1)
  r.SetMediaTrackInfo_Value(dest,"B_AUTO_RECARM",0)
  for i=boundary+1,fx_count-1 do
    local name=fxname(source,i)
    if not n2n_fx(name) then
      local j=r.TrackFX_GetCount(dest)
      r.TrackFX_CopyToTrack(source,i,dest,j,false)
      need(r.TrackFX_GetCount(dest)==j+1,"Could not copy downstream FX: "..name)
      r.TrackFX_SetEnabled(dest,j,r.TrackFX_GetEnabled(source,i))
    end
  end
  for i=0,r.GetTrackNumSends(source,0)-1 do
    local target=r.GetTrackSendInfo_Value(source,0,i,"P_DESTTRACK")
    if valid_track(target) and target~=source and target~=dest then
      local j=r.CreateTrackSend(dest,target)
      need(j>=0,"Could not copy an outgoing track send.")
      for _,key in ipairs({"D_VOL","D_PAN","D_PANLAW","B_MUTE","B_PHASE","B_MONO","I_SENDMODE","I_SRCCHAN","I_DSTCHAN","I_MIDIFLAGS"}) do
        r.SetTrackSendInfo_Value(dest,0,j,key,r.GetTrackSendInfo_Value(source,0,i,key))
      end
    end
  end
end

local function clear_owner()
  if r.GetExtState(sec,"owner")==token then
    r.DeleteExtState(sec,"owner",false); r.DeleteExtState(sec,"heartbeat",false)
  end
end
local function stop_capture()
  if started and project_exists() and (r.GetPlayStateEx(project)&5)~=0 then
    r.Main_OnCommandEx(40667,0,project) -- Stop, save recorded media
  end
  started=false
end
local function restore_capture_settings()
  if not project_exists() then return end
  restore_fx()
  if valid_track(source) and valid_track(capture) then
    -- Match by destination pointer rather than assuming the send index is unchanged.
    for i=r.GetTrackNumSends(source,0)-1,0,-1 do
      if r.GetTrackSendInfo_Value(source,0,i,"P_DESTTRACK")==capture then r.RemoveTrackSend(source,0,i) end
    end
  end
  if valid_track(capture) then r.SetMediaTrackInfo_Value(capture,"I_RECARM",0) end
  for _,v in ipairs(record_modes) do
    if valid_track(v.track) and r.GetMediaTrackInfo_Value(v.track,"I_RECMODE")==2 then
      r.SetMediaTrackInfo_Value(v.track,"I_RECMODE",v.mode)
    end
  end
  record_modes={}
  r.GetSetRepeatEx(project,old_repeat)
  if old_record_action and old_record_action~=40252 then r.Main_OnCommandEx(old_record_action,0,project) end
  r.SetEditCurPos2(project,old_cursor,false,false)
end
local function cleanup(success)
  if finished then return end
  finished=true
  if project_exists() then
    stop_capture()
    restore_capture_settings()
    if valid_track(capture) then r.DeleteTrack(capture); capture=nil end
    if not success then
      if valid_track(dest) then r.DeleteTrack(dest); dest=nil end
      if valid_track(source) then r.SetMediaTrackInfo_Value(source,"B_MUTE",original_mute) end
      restore_selection()
    end
    if undo_open then
      r.Undo_EndBlock2(project,success and "N2N Commit MIDI — editable instrument copy" or "N2N Commit MIDI (cancelled or failed)",-1)
      undo_open=false
    end
    r.TrackList_AdjustWindows(false); r.UpdateArrange()
  end
  clear_owner()
end
r.atexit(function() cleanup(false) end)
local function abort(reason)
  cleanup(false)
  message(reason)
end

local function complete()
  stop_capture()
  restore_capture_settings()
  need(valid_track(capture),"Capture track disappeared.")
  local count=r.CountTrackMediaItems(capture)
  need(count>0,"No MIDI items recorded. Check generator playback and routing.")
  local items={}
  local notes,cc,cues=0,0,0
  for i=0,count-1 do
    local it=r.GetTrackMediaItem(capture,i)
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
      r.GetSetMediaItemTakeInfo_String(take,"P_NAME",trackname(source).." — committed MIDI",true)
      items[#items+1]=it
    end
  end
  need(notes>cues,"No musical notes captured. Original preserved. Check whether the generator is sounding during normal playback.")
  clone_mix_and_fx()
  for _,it in ipairs(items) do
    need(r.MoveMediaItemToTrack(it,dest),"Could not move recorded MIDI to the new track.")
    r.UpdateItemInProject(it)
  end
  -- Keep both tracks safe until the user explicitly chooses which to hear.
  local result=string.format("Captured %d notes and %d CC/expression events.\n\n",notes,cc)
  if cues>0 then result=result..string.format("Warning: %d possible internal cue notes remain; inspect the MIDI.\n\n",cues) end
  if selected_range then result=result.."Switching mutes the original for the ENTIRE song, including outside the captured range.\n\n" end
  result=result.."Switch to the MIDI copy?\nYes = mute original, activate copy.\nNo = keep original audible, copy muted."
  if r.MB(result,title,4)==6 then
    r.SetMediaTrackInfo_Value(source,"B_MUTE",1)
    r.SetMediaTrackInfo_Value(dest,"B_MUTE",0)
  end
  r.SelectAllMediaItems(project,false); r.SetOnlyTrackSelected(dest)
  for _,it in ipairs(items) do if valid_item(it) then r.SetMediaItemSelected(it,true) end end
  cleanup(true)
end
local function poll()
  if finished then return end
  r.SetExtState(sec,"heartbeat",tostring(r.time_precise()),false)
  local ok,err=xpcall(function()
    need(project_exists() and r.EnumProjects(-1,"")==project,"Project switched; capture cancelled.")
    need(valid_track(source) and valid_track(capture),"A required track was removed; capture cancelled.")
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
  r.Undo_BeginBlock2(project); undo_open=true
  -- Prevent other tracks from recording without changing their arm/monitor
  -- state, so external/live harmony can still reach the source generator.
  for i=0,r.CountTracks(project)-1 do
    local tr=r.GetTrack(project,i)
    local mode=r.GetMediaTrackInfo_Value(tr,"I_RECMODE")
    if mode~=2 then
      record_modes[#record_modes+1]={track=tr,mode=mode}
      r.SetMediaTrackInfo_Value(tr,"I_RECMODE",2)
    end
  end
  for i=boundary+1,fx_count-1 do
    saved_enabled[i]=r.TrackFX_GetEnabled(source,i)
    r.TrackFX_SetEnabled(source,i,false)
  end
  -- A MIDI-only send receives the actual post-generator stream; no duplicate
  -- generator instance, no offline processing, no temporary source media.
  local index=math.floor(r.GetMediaTrackInfo_Value(source,"IP_TRACKNUMBER"))-1
  r.InsertTrackAtIndex(index,false); capture=r.GetTrack(project,index)
  need(valid_track(capture) and capture~=source,"Could not create capture track.")
  r.GetSetMediaTrackInfo_String(capture,"P_NAME","N2N temporary MIDI capture",true)
  for key,v in pairs({B_MAINSEND=0,B_MUTE=0,B_AUTO_RECARM=0,I_RECINPUT=-1,I_RECMON=1,I_RECMODE=4,I_RECMODE_FLAGS=2,I_RECARM=1}) do
    r.SetMediaTrackInfo_Value(capture,key,v)
  end
  send=r.CreateTrackSend(source,capture)
  need(send>=0,"Could not create MIDI-only capture send.")
  r.SetTrackSendInfo_Value(source,0,send,"I_SENDMODE",3)
  r.SetTrackSendInfo_Value(source,0,send,"I_SRCCHAN",-1)
  r.SetTrackSendInfo_Value(source,0,send,"I_MIDIFLAGS",0)
  r.GetSetRepeatEx(project,0)
  r.Main_OnCommandEx(40252,0,project)
  r.SetEditCurPos2(project,a,false,false)
  r.TrackList_AdjustWindows(false); r.UpdateArrange()
  started=true; setup_done=r.time_precise()
  r.Main_OnCommandEx(1013,0,project)
  r.defer(poll)
end,function(e) return tostring(e) end)
if not ok then abort("Capture setup failed: "..err) end
