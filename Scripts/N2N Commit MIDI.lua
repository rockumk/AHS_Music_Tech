-- @description N2N Commit MIDI (experimental offline capture)
-- @version 0.1.0
-- @author Rock Kennedy
-- @about Select one generator track. Use time selection, or whole project.
--   Capture through the selected MIDI generator, create a clean instrument
--   track with the downstream FX, and keep the original generator intact.
--   Proof of concept: empty carrier / gmem-driven generators only.
--   Do not publish until offline transport and harmony fidelity are verified.

local r=reaper
local project=r.EnumProjects(-1,"")
local title="N2N Commit MIDI — Test"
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
if generator_name:lower():find("n2n arp",1,true) and r.TrackFX_GetParam(source,boundary,9)>=0.5 then
  message("Arp is using Live MIDI chords. This first offline test requires N2N Script/gmem harmony. Live-input capture is not implemented yet."); return
end
local a,b=r.GetSet_LoopTimeRange2(project,false,false,0,0,false)
local selected_range=b>a+0.0001
if not selected_range then a,b=0,r.GetProjectLength(project) end
if b<=a+0.0001 then message("Set a time selection covering the desired song or section."); return end
local source_has_items=false
for i=0,r.CountTrackMediaItems(source)-1 do
  local item=r.GetTrackMediaItem(source,i)
  local pos=r.GetMediaItemInfo_Value(item,"D_POSITION")
  if r.GetMediaItemInfo_Value(item,"B_MUTE")==0 and pos<b and pos+r.GetMediaItemInfo_Value(item,"D_LENGTH")>a then source_has_items=true; break end
end
local warning=""
if source_has_items or r.GetTrackNumSends(source,-1)>0 then
  warning="\n\nThis source has items or receives. The offline test uses an empty MIDI carrier and does NOT explicitly feed those items/receives to the generator. Continue only if it uses shared gmem or internal patterns."
end
local range=string.format("%.2f–%.2f sec",a,b)
local prompt="Capture "..generator_name.." on ["..trackname(source).."]?\nRange: "..range..
  "\n\nA clean copy of the instrument track will be created. FX through the generator are baked into MIDI and omitted from the copy; downstream non-N2N FX are copied. The original is preserved."..warning
if r.MB(prompt,title,4)~=6 then return end

local old_items={}
for i=0,r.CountSelectedMediaItems(project)-1 do old_items[#old_items+1]=r.GetSelectedMediaItem(project,i) end
local old_tracks={}
for i=0,r.CountSelectedTracks(project)-1 do old_tracks[#old_tracks+1]=r.GetSelectedTrack(project,i) end
local saved_enabled={}
local carrier,dest=nil,nil
local completed=false
local note_count,cc_count=0,0
local cue_candidates=0
local original_mute=r.GetMediaTrackInfo_Value(source,"B_MUTE")
local function valid_track(t) return t and r.ValidatePtr2(project,t,"MediaTrack*") end
local function valid_item(t) return t and r.ValidatePtr2(project,t,"MediaItem*") end
local function restore_fx()
  if valid_track(source) then
    for i,enabled in pairs(saved_enabled) do r.TrackFX_SetEnabled(source,i,enabled) end
  end
  saved_enabled={}
end
local function restore_selection()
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
r.Undo_BeginBlock2(project)
r.PreventUIRefresh(1)
local ok,err=xpcall(function()
  -- Capture on the ORIGINAL generator. Do not instantiate a second copy
  -- with the same N2N ID while gmem registration is active.
  for i=boundary+1,fx_count-1 do
    saved_enabled[i]=r.TrackFX_GetEnabled(source,i)
    r.TrackFX_SetEnabled(source,i,false)
  end
  carrier=r.CreateNewMIDIItemInProj(source,a,b,false)
  need(valid_item(carrier),"Could not create temporary MIDI item.")
  r.SetMediaItemInfo_Value(carrier,"B_LOOPSRC",0)
  local empty=r.GetActiveTake(carrier)
  need(empty and r.TakeIsMIDI(empty),"Could not create an empty MIDI take.")
  r.SelectAllMediaItems(project,false)
  r.SetOnlyTrackSelected(source)
  r.SetMediaItemSelected(carrier,true)
  -- Item: Apply track/take FX to items (MIDI output).
  r.Main_OnCommandEx(40436,0,project)
  restore_fx()
  need(valid_item(carrier),"REAPER did not retain the carrier item.")
  local take=r.GetActiveTake(carrier)
  need(take and take~=empty and r.TakeIsMIDI(take),"REAPER did not create a new MIDI take.")
  local _,nc,cc=r.MIDI_CountEvts(take)
  note_count,cc_count=nc or 0,cc or 0
  need(note_count>0,"No notes generated. Offline transport or harmony may not be available. Original left unchanged.")
  -- Flag the reserved N2N short velocity-1 cue signature for inspection;
  -- do not delete musical events merely because they use channel 16.
  if n2n_generator(generator_name) then
    for i=0,note_count-1 do
      local good,_,_,sp,ep,ch,pitch,vel=r.MIDI_GetNote(take,i)
      if good and ch==15 and vel==1 and pitch>=1 and pitch<=88 then
        local duration=r.MIDI_GetProjTimeFromPPQPos(take,ep)-r.MIDI_GetProjTimeFromPPQPos(take,sp)
        if duration<=0.004 then cue_candidates=cue_candidates+1 end
      end
    end
  end
  need(note_count>cue_candidates,"Only possible internal cue notes were captured; original left unchanged.")
  -- Crop only the disposable carrier to its rendered active take.
  r.SelectAllMediaItems(project,false); r.SetMediaItemSelected(carrier,true)
  r.Main_OnCommandEx(40131,0,project)
  need(valid_item(carrier) and r.CountTakes(carrier)==1,"Could not crop rendered take.")
  clone_mix_and_fx()
  need(r.MoveMediaItemToTrack(carrier,dest),"Could not move captured MIDI to new track.")
  take=r.GetActiveTake(carrier)
  r.GetSetMediaItemTakeInfo_String(take,"P_NAME",trackname(source).." — committed MIDI",true)
  r.SetMediaItemInfo_Value(carrier,"B_LOOPSRC",0)
  r.UpdateItemInProject(carrier)
  completed=true
end,function(e) return tostring(e) end)
restore_fx()
if not completed then
  if valid_item(carrier) then
    local tr=r.GetMediaItemTrack(carrier)
    if valid_track(tr) then r.DeleteTrackMediaItem(tr,carrier) end
  end
  if valid_track(dest) then r.DeleteTrack(dest) end
  if valid_track(source) then r.SetMediaTrackInfo_Value(source,"B_MUTE",original_mute) end
  restore_selection()
  r.PreventUIRefresh(-1)
  r.Undo_EndBlock2(project,"N2N Commit MIDI (cancelled or failed)",-1)
  r.UpdateArrange()
  message("Capture failed: "..tostring(err or "Unknown error"))
  return
end
r.PreventUIRefresh(-1)
r.UpdateArrange()
local result=string.format("Captured %d notes and %d CC/expression events.\n\n",note_count,cc_count)
if cue_candidates>0 then result=result..string.format("Warning: %d possible internal cue notes remain in this test capture. Inspect the MIDI before using it.\n\n",cue_candidates) end
if selected_range then result=result.."The original will be muted for the ENTIRE song if you switch to this range-only copy.\n\n" end
result=result.."Switch to the committed track now?\nYes = mute original, play MIDI copy.\nNo = keep original audible and leave MIDI copy muted."
if r.MB(result,title,4)==6 then
  r.SetMediaTrackInfo_Value(source,"B_MUTE",1)
  r.SetMediaTrackInfo_Value(dest,"B_MUTE",0)
end
r.SelectAllMediaItems(project,false)
r.SetOnlyTrackSelected(dest)
r.SetMediaItemSelected(carrier,true)
r.Undo_EndBlock2(project,"N2N Commit MIDI — create editable instrument copy",-1)
r.TrackList_AdjustWindows(false)
r.UpdateArrange()
