-- @description N2N Mix
-- @author Rock Kennedy
-- @version 0.2.44
-- @changelog
--   + Read the song region lane, keep track names visible during rebuilds, and use shared colors.
--   + Unified continuous dynamics: ALT edits the same musical level, with nearest icon, fill, performance and gain.
--   + Visible independent measure fold controls; fine fader overlay window; compact corner values.
--   + Measure-to-beat unfolding; ALT-drag fine gain and pan; persistent fine gain offsets.
-- Live estimated Track/Master Squash; Auto Mix measures only the selected settings.
local r=reaper
local proj=r.EnumProjects(-1,"")
local NS="N2N_Mix_Analysis_v1"
local STORE="N2N Mix v1"
local MAX=256
local FXNAME="N2N Mix Meter"
local PERFNAME="N2N Dynamics"
local timbres={"None","Brass / Sax","Drums","Acoustic Guitar","Voice","Piano","Bowed Strings","Electric Bass","Upright Bass","Electric Guitar","Small Plucked","Clarinet","Flute","Double Reeds","Low Brass / Bari Sax"}
local roles={"Lead Vocal","Lead Instrument","Drums","Bass","Primary Accomp.","BG Vocals","Secondary Accomp.","Traditional Arp","Pad / Texture","Effects","Unclassified","Buss"}
local defaults={-22,-24,-25,-25,-27,-28,-30,-32,-35,-40,-30,-27}
-- Preserve stored IDs: 5 is section transition, 6 is Silent; 7 is retired track level.
local intensity={-3,0,2,4,[6]=-60}
local intens_names={"Soft","Normal","Strong","Very Strong",[5]="Transition",[6]="Silent"}
local intensity_ids={6,1,2,3,4,5}
local levels={-60,-10,-5,0,5,10,15,15}
local simple={"Mute","Very Low","Low","Mid","High","Very High","Very High","Star"}
local trad={"0","p","mp","•","mf","f","f","★"}
local tool_ids={1,2,3,4,5,6,8,9}
local presets={{"YouTube",-14},{"Spotify",-14},{"Apple Music",-16},{"General streaming",-14},{"Dynamic master",-18},{"Premaster",-20},{"EBU R128",-23},{"Custom",-16}}
local sections,rows,master,groups={}, {},nil,{}
local job,pass=nil,nil
local status="Ready."
local log={}
local traditional=false
local tool=4
local intensity_tool=2
local mono_push
local expanded={}
local dirty={}
local master_dirty=false
local transition_start=nil
local last_paint=nil
local stroke=nil
local ui_font=nil
local UI_SIZE=13
local CELL_H=26
local LEFT_W=535
local ui={role=true,timbre=true,pan_transition=false,pan_start=nil,pan_stroke=nil}
function ui.header_width()
  return 161+3*(22+3)+6+(ui.role and 153 or 35)+(ui.timbre and 153 or 35)
end
local ALL_W=68
local TARGET_H=CELL_H
local edit_mode="levels"
local show_parameters=false
local pan_dirty={}
local pan_scan_pending=true
local pan_drag=nil
local GAP=3
local display_cols={}
local font_new_api=nil
local preset=1
local custom=-16
local DEFAULT_PRESET=1
local last_preset,last_custom=1,-16
local target_popup=false
local peak_ceiling=-2 -- sample-peak guard; not a true-peak guarantee
local boundary_ramp=0.250 -- seconds; ordinary level changes, not explicit transitions
local alert_text,alert_until="",0
local pending_start=nil
local alert_x,alert_y
local refresh_at=0
local layout_sig=""
local last_stats=""
local last_verified=""
local ctx
local function note(s) ui.report(s); status=s end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
local function get(k,d)
  local ok,v=r.GetProjExtState(proj,STORE,k)
  if ok>0 then return v end
  return d
end
local function put(k,v)
  v=tostring(v)
  if get(k,nil)~=v then
    r.SetProjExtState(proj,STORE,k,v)
    r.MarkProjectDirty(proj)
  end
end
-- Project-local report and measurements; never use global ExtState for mix data.
function ui.save_report()
  local value=table.concat(log,"\n")
  -- Encode newlines and percent signs for safe project-state round trips.
  value=value:gsub("[%%\r\n]",function(c) return string.format("%%%02X",c:byte()) end)
  put("report_text",value)
  put("last_stats",last_stats);put("last_verified",last_verified)
end
function ui.report(message)
  message=tostring(message or ""):gsub("\r\n","\n"):gsub("\n+$","")
  if message=="" then return end
  log[#log+1]=message
  -- Keep the report bounded without discarding the newest diagnostics.
  if #log>4096 then table.remove(log,1) end
  if not job then ui.save_report() end
end
function ui.restore_report()
  local value=get("report_text",""):gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)
  log={}
  if value~="" then log[1]=value end
  last_stats=get("last_stats","");last_verified=get("last_verified","")
end
function ui.select_mode(mode)
  edit_mode=mode;transition_start=nil;ui.pan_start=nil
  put("edit_mode",mode)
end
function ui.load_measurement(prefix)
  local v=get("measurement:"..prefix,"")
  local state,lufs,peak,coverage=v:match("^([^,]+),([^,]+),([^,]+),([^,]+)$")
  state,lufs,peak,coverage=tonumber(state),tonumber(lufs),tonumber(peak),tonumber(coverage)
  if (state==1 or state==2) and lufs and peak and coverage and math.abs(coverage-1)<=0.02 then
    return {state=state,lufs=lufs,peak=peak,coverage=coverage}
  end
end
function ui.save_measurement(t,j,v)
  if not v or (v.state~=1 and v.state~=2) or math.abs(v.coverage-1)>0.02 then return end
  put("measurement:"..t.key..":"..sections[j].key,string.format("%d,%.9g,%.9g,%.9g",v.state,v.lufs,v.peak,v.coverage))
end
local function num(k,d) return tonumber(get(k,"")) or d end
local function new_ramp()
  local id=num("ramp_serial",0)+1;put("ramp_serial",id);return id
end
local function attach() r.gmem_attach(NS) end
-- A closed project may leave a stale ReaProject pointer. Check enumeration
-- before any project-specific API, and distinguish a replaced project in the
-- same tab by its master track GUID.
ui.project_master_guid=r.GetTrackGUID(r.GetMasterTrack(proj))
function ui.project_alive()
  local i=0
  while true do
    local p=r.EnumProjects(i,"")
    if not p then return false end
    if p==proj then
      local m=r.GetMasterTrack(p)
      return m~=nil and r.GetTrackGUID(m)==ui.project_master_guid
    end
    i=i+1
  end
end
local function valid(t) return t~=nil and r.ValidatePtr2(proj,t,"MediaTrack*") end
local function stopped() return r.EnumProjects(-1,"")==proj and r.GetPlayStateEx(proj)==0 end
local function track_key(t) return r.GetTrackGUID(t) end
local function fx_index(t)
  if not valid(t.track) or not t.fxguid then return nil end
  for i=0,r.TrackFX_GetCount(t.track)-1 do
    if r.TrackFX_GetFXGUID(t.track,i)==t.fxguid then return i end
  end
end
local function perf_index(t)
  if not valid(t.track) or not t.perfguid then return nil end
  for i=0,r.TrackFX_GetCount(t.track)-1 do
    if r.TrackFX_GetFXGUID(t.track,i)==t.perfguid then
      -- Ignore legacy ownership of unreleased TickleWhale without touching the FX.
      local _,name=r.TrackFX_GetFXName(t.track,i,"")
      if (name or ""):lower():gsub("[%s%-_]",""):find("ticklewhale",1,true) then return nil end
      return i
    end
  end
end
-- Match the region ownership rules used by Topline and the hub. Standalone
-- projects without a manifest still use the native regions.
do
  local dir=debug.getinfo(1,"S").source:match("^@(.+[\\/])")
  local regions=dir and loadfile(dir.."Notes2Numbers/numbers2notes_regions.lua")
  local colors=dir and loadfile(dir.."Notes2Numbers/numbers2notes_colors.lua")
  ui.songRegionAt=regions and regions().enum or r.EnumProjectMarkers3
  ui.palette=colors and colors() or {}
  ui.ink=ui.palette.ui or {}
end
local function read_sections()
  local a={}
  local i=0
  while true do
    local ok,region,x,y,name,id,col=ui.songRegionAt(proj,i)
    if ok==0 then break end
    if region and y>x then a[#a+1]={a=x,b=y,name=name~="" and name or ("Region "..id),id=id,color=col} end
    i=i+1
  end
  table.sort(a,function(x,y) return x.a<y.a end)
  if #a==0 or #a>MAX then return nil,"Need 1–256 non-overlapping N2N section regions." end
  -- Region IDs and absolute times can change when N2N rebuilds the form.
  -- Use section name plus occurrence, retaining existing legacy grid data.
  local occurrences,legacy,old_by_name={},{},{}
  local idx=0
  while true do
    local ok,k,v=r.EnumProjExtState(proj,STORE,idx)
    if not ok or ok==0 then break end
    legacy[#legacy+1]={k=k,v=v}
    idx=idx+1
  end
  for _,old in ipairs(sections) do
    local list=old_by_name[old.name] or {};old_by_name[old.name]=list
    list[#list+1]=old.key
  end
  for j,s in ipairs(a) do
    if s.a<0 then
      return nil,string.format("Negative-time region: %s (ID %d), %.6f to %.6f s.",s.name,s.id,s.a,s.b)
    end
    if j>1 and s.a<a[j-1].b-0.00001 then
      local prev=a[j-1]
      return nil,string.format("Overlapping regions: %s (ID %d, %.6f–%.6f s) and %s (ID %d, %.6f–%.6f s). Overlap %.6f s.",prev.name,prev.id,prev.a,prev.b,s.name,s.id,s.a,s.b,math.min(prev.b,s.b)-s.a)
    end
    local legacy_key=string.format("%d:%s:%.6f:%.6f",s.id,s.name,s.a,s.b)
    occurrences[s.name]=(occurrences[s.name] or 0)+1
    local occurrence=occurrences[s.name]
    s.key="section2:"..#s.name..":"..s.name..":"..occurrence
    if get("identity:"..s.key,nil)==nil then
      local source=old_by_name[s.name] and old_by_name[s.name][occurrence] or legacy_key
      -- On first upgrade, prefer exact legacy identity; if the form has
      -- already shifted, recover a uniquely identifiable legacy section.
      local candidates={}
      local exact=false
      for _,entry in ipairs(legacy) do
        local k=entry.k
        local p,q,name,aa,bb=k:find(":%d+:(.-):(%-?%d+%.%d+):(%-?%d+%.%d+)")
        if p and name==s.name then
          local key=k:sub(p+1,q)
          candidates[key]=true
          if key==legacy_key then exact=true end
        end
      end
      if source==legacy_key and not exact then
        local only,count=nil,0
        for key in pairs(candidates) do only=key;count=count+1 end
        if count==1 and occurrence==1 then source=only end
      end
      for _,entry in ipairs(legacy) do
        local p,q=entry.k:find(":"..source,1,true)
        if p and (q==#entry.k or entry.k:sub(q+1,q+1)==":") then
          local prefix=entry.k:sub(1,p-1)
          -- Preserve user choices; measured loudness is only reusable
          -- when the exact old region still matches.
          if prefix~="identity" and (source==legacy_key or (not prefix:match("^base:") and not prefix:match("^measurement:"))) then
            local dest=entry.k:sub(1,p)..s.key..entry.k:sub(q+1)
            if get(dest,nil)==nil then put(dest,entry.v) end
          end
        end
      end
      put("identity:"..s.key,1)
    end
    expanded[s.key]=num("expanded:"..s.key,0)==1
    s.countin=s.name:lower():gsub("[^a-z]","")=="countin"
    s.int=clamp(num("int:"..s.key,2),1,6)
    s.bars={};s.measures={}
    local q=r.TimeMap2_timeToQN(proj,s.a)
    local qend=r.TimeMap2_timeToQN(proj,s.b)
    local start=s.a
    -- N2N generates 4/4; subdivide each generated region in four quarter notes.
    while start<s.b-0.00001 do
      q=math.min(q+4,qend)
      local e=math.min(s.b,r.TimeMap2_QNToTime(proj,q))
      if e<=start+0.000001 then e=s.b end
      local m=#s.measures+1
      local measure={a=start,b=e,first=#s.bars+1,number=m,open=num("beatopen:"..s.key..":"..m,0)==1}
      s.measures[m]=measure
      local split=num("beatsplit:"..s.key..":"..m,0)==1
      local q0=r.TimeMap2_timeToQN(proj,start)
      local n=split and math.max(1,math.ceil(q-q0-0.000001)) or 1
      for beat=1,n do
        local aa=split and r.TimeMap2_QNToTime(proj,q0+beat-1) or start
        local zz=split and math.min(e,r.TimeMap2_QNToTime(proj,q0+beat)) or e
        local key=split and (m.."."..beat) or tostring(m)
        s.bars[#s.bars+1]={a=aa,b=zz,measure=m,beat=beat,key=key,
          int=clamp(num("int:"..s.key..":"..key,num("int:"..s.key..":"..m,s.int)),1,6),
          ramp=num("iramp:"..s.key..":"..key,num("iramp:"..s.key..":"..m,0))}
      end
      measure.last=#s.bars
      start=e
      if #s.measures>4096 then return nil,"Section too long for grid." end
    end
  end
  return a
end
-- Internal spans retain stable measure/beat keys even when the view is folded.
function ui.range(j,b)
  local s=sections[j]
  if not b then return 1,#s.bars end
  local m=s.measures[s.bars[b].measure]
  if not m.open then return m.first,m.last end
  return b,b
end
function ui.summary(j,b,values)
  local a,z=ui.range(j,b)
  local v=values[a]
  for k=a+1,z do if values[k]~=v then return nil end end
  return v
end
-- Fixed levels are one continuous musical value. The legacy integer cell
-- is retained as its nearest display/communication code, not a second gain.
function ui.nearest_level(db)
  return ({2,3,4,5,6,8})[clamp(math.floor((db+10)/5+0.5)+1,1,6)]
end
function ui.level_db(t,j,b)
  local v=t.cells[j][b]
  return t.dynamics[j][b] or levels[v] or 0
end
function ui.level_interp(db,values)
  local p=clamp((db+10)/5,0,5)
  local i=math.min(5,math.floor(p)+1)
  return values[i]+(values[i+1]-values[i])*(p-i+1)
end
function ui.level_fill(db)
  return ui.level_interp(db,{1/6,2/6,3/6,4/6,5/6,1})
end
function ui.level_perf(db)
  return ui.level_interp(db,{-100,-50,0,33,67,100})
end
local function role_guess(t,name,bus)
  local n=name:lower()
  local plain=n:gsub("^#♫%s*",""):gsub("^n2n%s+","")
  if n:find("lexikan",1,true) or n:find("reverb",1,true) or n:find("delay return",1,true) or n:find("fx return",1,true) or n:find("effects",1,true) then return 10 end
  if n:find("topline",1,true) or n:find("black key live",1,true) or n:find("white key live",1,true) or plain:match("^audio%s*%d*$") then return 2 end
  if n:find("background vocal",1,true) or n:find("backing vocal",1,true) or n:find("bg vocal",1,true) then return 6 end
  if n:find("vocal",1,true) then return 1 end
  if n:find("drum",1,true) then return 3 end
  if n:find("sust",1,true) and n:find("chord",1,true) then return 9 end
  if n:find("chord",1,true) then return 5 end -- chord-bass is accompaniment
  if n:find("bass",1,true) then return 4 end
  if n:find("pad",1,true) or n:find("texture",1,true) then return 9 end
  if n:find("arp",1,true) and not n:find("n2n",1,true) then return 8 end
  for i=0,r.TrackFX_GetCount(t)-1 do
    local _,fx=r.TrackFX_GetFXName(t,i,"")
    fx=fx:lower()
    if fx:find("drum arranger",1,true) then return 3 end
    if fx:find("n2n arp",1,true) then return 5 end
  end
  return bus and 12 or 11
end
local function get_owned(t)
  local _,g=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_FX","",false)
  return g~="" and g or nil
end
local function project_layout_signature()
  local parts={}
  local function add(...) local v={...};for i=1,#v do v[i]=tostring(v[i]) end;parts[#parts+1]=table.concat(v,"|") end
  for i=0,r.CountTracks(proj)-1 do
    local t=r.GetTrack(proj,i);local _,name=r.GetTrackName(t)
    add(track_key(t),name,r.GetMediaTrackInfo_Value(t,"B_SHOWINMIXER"),r.GetMediaTrackInfo_Value(t,"B_MAINSEND"),r.GetMediaTrackInfo_Value(t,"I_FOLDERDEPTH"))
    for k=0,r.GetTrackNumSends(t,0)-1 do
      local dest=r.GetTrackSendInfo_Value(t,0,k,"P_DESTTRACK")
      add(dest and track_key(dest) or "",r.GetTrackSendInfo_Value(t,0,k,"I_SRCCHAN"),r.GetTrackSendInfo_Value(t,0,k,"I_SENDMODE"),r.GetTrackSendInfo_Value(t,0,k,"B_MUTE"))
    end
  end
  local i=0
  while true do
    local ok,region,a,b,name,id,col=ui.songRegionAt(proj,i)
    if ok==0 then break end
    if region then add(id,a,b,name,col,r.TimeMap2_timeToQN(proj,a),r.TimeMap2_timeToQN(proj,b)) end
    i=i+1
  end
  return table.concat(parts,"\n")
end
local function refresh()
  local next_sig=project_layout_signature()
  local a,err=read_sections()
  if not a then
    -- N2N may temporarily remove or overlap regions while rebuilding.
    -- Keep the previous grid and retry; never apply stale automation.
    ui.layout_waiting=true
    pan_scan_pending=false
    status="Waiting for valid song regions: "..tostring(err)
    -- Never overwrite the user's clipboard. Keep this list separate from
    -- the editable rows until the region and routing checks succeed.
    ui.waitingTracks={}
    for i=0,r.CountTracks(proj)-1 do
      local t=r.GetTrack(proj,i)
      if r.GetMediaTrackInfo_Value(t,"B_SHOWINMIXER")>0 then
        local _,name=r.GetTrackName(t)
        ui.waitingTracks[#ui.waitingTracks+1]=name
      end
    end
    return false
  end
  ui.layout_waiting=false
  if ui.waitingTracks then status="Ready.";ui.waitingTracks=nil end
  layout_sig=next_sig
  pan_scan_pending=true;pan_dirty={};pan_drag=nil;ui.pan_start=nil;ui.pan_stroke=nil
  sections=a; rows={}; groups={}; dirty={}; master_dirty=false; transition_start=nil
  local byptr={}
  for i=0,r.CountTracks(proj)-1 do
    local t=r.GetTrack(proj,i)
    if r.GetMediaTrackInfo_Value(t,"B_SHOWINMIXER")>0 then
      local _,name=r.GetTrackName(t)
      local row={track=t,key=track_key(t),name=name,fxguid=get_owned(t),cells={},ramps={},pans={},panramps={},base={},reports={},deps={},depth=0}
      local _,initial=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_INITIAL_DB","",false)
      row.initial=clamp(tonumber(initial) or 0,-60,30)
      row.bus=false
      for k=0,r.GetTrackNumSends(t,-1)-1 do
        if r.GetTrackSendInfo_Value(t,-1,k,"I_SRCCHAN")>=0 and r.GetTrackSendInfo_Value(t,-1,k,"B_MUTE")==0 then row.bus=true;break end
      end
      local _,role_tag=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_ROLE","",false)
      row.role=clamp(num("role:"..row.key,tonumber(role_tag) or role_guess(t,name,row.bus)),1,#roles)
      row.target=num("target:"..row.key,defaults[row.role])
      local _,pg=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_PERF_FX","",false)
      local _,pm=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_PERF_MODEL","",false)
      row.perfguid=pg~="" and pg or nil
      local _,id=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:ID","",false)
      local recipe=tonumber(id:match("^(%d+)_"))
      local known=recipe==31 and 1 or recipe==20 and 6 or -1
      local _,model_tag=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_MODEL","",false)
      row.model=clamp(tonumber(pm) or tonumber(model_tag) or known,-1,13)
      -- A MIDI receive may still have audio channels configured. Role, not
      -- the mere presence of receives, determines timbre eligibility.
      row.timbre_allowed=row.role~=10 and row.role~=12
      for j,s in ipairs(sections) do
        local prefix=row.key..":"..s.key
        row.cells[j]={};row.ramps[j]={};row.pans[j]={};row.panramps[j]={};row.dynamics=row.dynamics or {};row.dynamics[j]={}
        for b=1,#s.bars do
          local span=s.bars[b]
          local function inherited(kind,default)
            return num(kind..":"..prefix..":"..span.key,num(kind..":"..prefix..":"..span.measure,default))
          end
          local v=clamp(inherited("cell",4),1,9)
          row.cells[j][b]=v==7 and 6 or v
          row.ramps[j][b]=inherited("ramp",0)
          row.pans[j][b]=clamp(inherited("pan",0),-100,100)
          row.panramps[j][b]=inherited("panramp",0)
          local raw=get("dynamics:"..prefix..":"..span.key,nil)
          if raw==nil then raw=get("dynamics:"..prefix..":"..span.measure,nil) end
          -- Read the previous offset format once, without altering the
          -- project's old keys. "standard" explicitly suppresses inheritance.
          if v~=1 and v~=9 then
            local db=tonumber(raw)
            if raw==nil then db=(levels[row.cells[j][b]] or 0)+inherited("tweak",0) end
            if db then
              db=clamp(db,-10,15)
              row.cells[j][b]=ui.nearest_level(db)
              if math.abs(db-levels[row.cells[j][b]])>0.00001 then row.dynamics[j][b]=db end
            end
          end
        end
        local cached=tonumber(get("base:"..prefix,""))
        if cached and fx_index(row) then row.base[j]=cached end
        if fx_index(row) then row.reports[j]=ui.load_measurement(prefix) end
      end
      rows[#rows+1]=row; byptr[t]=row
    end
  end
  -- Plan from audio edges, not track labels or folder status. Hidden tracks
  -- may carry audio, but are traversed read-only and never receive a meter.
  local nodes={}
  for i=0,r.CountTracks(proj)-1 do
    local t=r.GetTrack(proj,i)
    nodes[t]={track=t,row=byptr[t],incoming={}}
  end
  local function is_n2n_midi_only(t)
    local _,id=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:ID","",false)
    local _,cue=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:IS_CUECHILD","",false)
    if cue=="1" then return true end
    return not byptr[t] and (id:match("^%d+_0$")~=nil or id:match("^[1567]_1$")~=nil or id=="15_1" or id=="4_1")
  end
  local function edge(src,dst)
    if nodes[src] and nodes[dst] then nodes[dst].incoming[src]=true end
  end
  for t in pairs(nodes) do
    if not is_n2n_midi_only(t) then
      for i=0,r.GetTrackNumSends(t,0)-1 do
        local dest=r.GetTrackSendInfo_Value(t,0,i,"P_DESTTRACK")
        local chan=r.GetTrackSendInfo_Value(t,0,i,"I_SRCCHAN")
        local muted=r.GetTrackSendInfo_Value(t,0,i,"B_MUTE")
        local mode=r.GetTrackSendInfo_Value(t,0,i,"I_SENDMODE")
        -- Pre-FX sends are independent of our end-of-chain gain.
        if chan>=0 and muted==0 and mode~=1 then edge(t,dest) end
      end
      local parent=r.GetParentTrack(t)
      if parent and r.GetMediaTrackInfo_Value(t,"B_MAINSEND")>0 then edge(t,parent) end
    end
  end
  local visiting={}
  local function depth(node)
    if node.done then return node.depth end
    if visiting[node] then error("Audio routing feedback detected. Auto Mix cannot safely order a feedback loop.") end
    visiting[node]=true
    local d=0
    for src in pairs(node.incoming) do
      local upstream=nodes[src]
      d=math.max(d,depth(upstream)+(upstream.row and 1 or 0))
    end
    node.depth=d;node.done=true;visiting[node]=nil
    return d
  end
  local ok,e=pcall(function()
    for _,row in ipairs(rows) do
      local d=depth(nodes[row.track])
      row.depth=d
      groups[d]=groups[d] or {};groups[d][#groups[d]+1]=row
    end
  end)
  if not ok then groups={};status=tostring(e);return false end
  local t=r.GetMasterTrack(proj)
  master={track=t,key=track_key(t),name="Master",fxguid=get_owned(t),reports={}}
  if #rows==0 or #rows>MAX then status="Need 1–256 MCP-visible tracks.";return false end
  return true
end
local function active_env(env)
  if not env then return false end
  local ok,c=r.GetEnvelopeStateChunk(env,"",false)
  return not ok or c:match("[\r\n]ACT%s+1")~=nil
end
local function is_performance_name(n)
  n=(n or ""):lower()
  return n:find("performance dynamics",1,true) or n:find("n2n dynamics",1,true)
end
local function has_position(t,f)
  if not f or f<0 or r.TrackFX_GetNumParams(t.track,f)<=10 then return false end
  local _,fxname=r.TrackFX_GetFXName(t.track,f,"")
  -- VST3 mapping is intentionally deferred; never write JSFX indices to it.
  if fxname:lower():gsub("[%s%-_]",""):find("ticklewhale",1,true) then return false end
  local ok,name=r.TrackFX_GetParamName(t.track,f,10,"")
  local _,lo,hi=r.TrackFX_GetParam(t.track,f,10)
  return ok and (name:lower():find("position",1,true) or name:lower():find("pan",1,true)) and lo and hi and lo<=-100 and hi>=100
end
function ui.has_volume_envelope(t)
  return active_env(r.GetTrackEnvelopeByChunkName(t.track,"<VOLENV2")) or active_env(r.GetTrackEnvelopeByChunkName(t.track,"<VOLENV")) or active_env(r.GetTrackEnvelopeByName(t.track,"Volume"))
end
function ui.set_unity_unless_automated(t)
  if not ui.has_volume_envelope(t) then r.SetMediaTrackInfo_Value(t.track,"D_VOL",1) end
end
local function safe_row(t)
  if not valid(t.track) then return false,"Track no longer exists: "..t.name end
  if r.GetMediaTrackInfo_Value(t.track,"I_FXEN")==0 then return false,"Track FX chain bypassed: "..t.name end
  local mode=r.GetMediaTrackInfo_Value(t.track,"I_AUTOMODE")
  if mode>1 then return false,"Change automation mode to Trim/Read or Read: "..t.name end
  local i=fx_index(t)
  if i and i~=r.TrackFX_GetCount(t.track)-1 then return false,"Move owned N2N meter to end of FX chain: "..t.name end
  if i then
    local _,owned_name=r.TrackFX_GetFXName(t.track,i,"")
    if not owned_name:find(FXNAME,1,true) then return false,"Owned FX GUID no longer identifies N2N meter: "..t.name end
    if not r.TrackFX_GetEnabled(t.track,i) or r.TrackFX_GetOffline(t.track,i) then return false,"Enable N2N meter: "..t.name end
    local env=r.GetFXEnvelope(t.track,i,0,false)
    if env and r.CountAutomationItems(env)>0 then return false,"N2N gain envelope has automation items: "..t.name end
  else
    for f=0,r.TrackFX_GetCount(t.track)-1 do
      local _,n=r.TrackFX_GetFXName(t.track,f,"")
      if n:find(FXNAME,1,true) then return false,"Unowned N2N meter already on "..t.name.."; remove it before mixing." end
    end
  end
  local pf=perf_index(t)
  if pf then
    local _,n=r.TrackFX_GetFXName(t.track,pf,"")
    if not is_performance_name(n) then return false,"Owned Performance Dynamics GUID mismatch: "..t.name end
    if i and pf~=i-1 then return false,"Move dynamics processor immediately before N2N Mix Meter: "..t.name end
    if not has_position(t,pf) then
      local count=r.TrackFX_GetNumParams(t.track,pf)
      local ok,pname=r.TrackFX_GetParamName(t.track,pf,10,"")
      return false,string.format("%s: incompatible dynamics FX '%s' (%d parameters; parameter 11: %s). Install N2N Dynamics or Dynamics Lite and replace the legacy FX after preserving its automation.",t.name,n,count,ok and pname or "missing")
    end
    local pe=r.GetFXEnvelope(t.track,pf,0,false)
    if pe and r.CountAutomationItems(pe)>0 then return false,"Performance intensity envelope has automation items: "..t.name end
  end
  return true
end
local function ensure_fx(t)
  local f=fx_index(t)
  if f then return f end
  local at=-1000-r.TrackFX_GetCount(t.track)
  f=r.TrackFX_AddByName(t.track,"JS: N2N Mix Meter.jsfx",false,at)
  if f<0 then f=r.TrackFX_AddByName(t.track,"JS: N2N Mix Meter",false,at) end
  if f<0 then f=r.TrackFX_AddByName(t.track,"JS: N2N Mix Meter (diagnostic)",false,at) end
  if f<0 then error("Install N2N Mix Meter.jsfx first.") end
  t.fxguid=r.TrackFX_GetFXGUID(t.track,f)
  r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_MIX_FX",t.fxguid,true)
  return f
end
local function envelope(t,live,fx,param,force_hidden)
  local f=fx or ensure_fx(t)
  param=param or 0
  local env=r.GetFXEnvelope(t.track,f,param,true)
  if not env then error("Cannot create gain envelope: "..t.name) end
  local ok,c=r.GetEnvelopeStateChunk(env,"",false)
  if not ok then error("Cannot read gain envelope: "..t.name) end
  -- Raw PARMENV range may be native slider units or normalized, depending on FX.
  local lo,hi=c:match("<PARMENV%s+%S+%s+([%+%-%.%deE]+)%s+([%+%-%.%deE]+)")
  lo,hi=tonumber(lo),tonumber(hi)
  if not lo or not hi or hi<=lo then error("Unrecognized PARMENV range: "..t.name) end
  c=c:gsub("([\r\n]ACT%s+)%d+", function(p) return p.."1" end,1)
  c=c:gsub("([\r\n]VIS%s+)%d+", function(p) return p..(show_parameters and not force_hidden and "1" or "0") end,1)
  c=c:gsub("([\r\n]ARM%s+)%d+", function(p) return p.."0" end,1)
  if live then return env,lo,hi,c end
  if not r.SetEnvelopeStateChunk(env,c,false) then error("Cannot configure gain envelope: "..t.name) end
  env=r.GetFXEnvelope(t.track,f,param,false)
  if r.CountAutomationItems(env)>0 then error("Unexpected automation items: "..t.name) end
  r.DeleteEnvelopePointRangeEx(env,-1,-1e9,1e9)
  return env,lo,hi
end
local function write_points(t,pts,fx,minval,maxval,param,force_hidden)
  minval,maxval=minval or -60,maxval or 30
  local live=(r.GetPlayStateEx(proj)&1)~=0
  local env,lo,hi,chunk=envelope(t,live,fx,param,force_hidden)
  if live then
    -- Replace the point list in one host update during playback, rather than
    -- leaving a temporarily empty gain envelope between individual calls.
    if r.CountAutomationItems(env)>0 then error("Unexpected automation items: "..t.name) end
    chunk=chunk:gsub("\r\n","\n"):gsub("\n[ \t]*PT[ \t][^\n]*","")
    local close=chunk:match("()>%s*$")
    if not close then error("Invalid envelope chunk: "..t.name) end
    local lines={}
    for _,p in ipairs(pts) do
      local raw=lo+(clamp(p[2],minval,maxval)-minval)/(maxval-minval)*(hi-lo)
      lines[#lines+1]=string.format("PT %.12f %.12f %d 0 0",p[1],raw,p[3] or 0)
    end
    local replacement=chunk:sub(1,close-1):gsub("%s*$","").."\n"..table.concat(lines,"\n").."\n"..chunk:sub(close)
    if not r.SetEnvelopeStateChunk(env,replacement,false) then error("Cannot update live gain envelope: "..t.name) end
    return
  end
  for _,p in ipairs(pts) do
    local db=clamp(p[2],minval,maxval)
    local raw=lo+(db-minval)/(maxval-minval)*(hi-lo)
    if not r.InsertEnvelopePointEx(env,-1,p[1],raw,p[3] or 0,0,false,true) then error("Cannot insert gain point: "..t.name) end
  end
  r.Envelope_SortPointsEx(env,-1)
end
local function flat(t,db) write_points(t,{{0,db,0}}) end
local section_fill={[6]=0,[1]=0.25,[2]=0.5,[3]=0.75,[4]=1}
-- Fade progress is a linear musical contour, not a linear interpolation of -60 dB.
local function section_db(f)
  f=clamp(f,0,1)
  if f<=0 then return -60 end
  if f<0.25 then return math.max(-60,-3+20*math.log(f/0.25,10)) end
  if f<0.5 then return -3+12*(f-0.25) end
  return 8*(f-0.5)
end
local function ramp_chain(all,first,transition,fill,low,high)
  -- Contiguous transition bars are divided into individual painted spans.
  -- Legacy spans have id 0. Adjacent independently painted spans alternate
  -- peak/valley at their shared boundaries instead of collapsing into one.
  local i=first;local spans={}
  while i<=#all and all[i].v==transition and not all[i].ignore and (i==first or math.abs(all[i].a-all[i-1].b)<0.001) do
    local x=all[i];local span=spans[#spans]
    if not span or span.id~=x.ramp then span={first=i,last=i,id=x.ramp};spans[#spans+1]=span else span.last=i end
    i=i+1
  end
  local p,n=all[first-1],all[i]
  local left=p and not p.ignore and math.abs(p.b-all[first].a)<0.001 and p or nil
  local right=n and not n.ignore and math.abs(n.a-all[i-1].b)<0.001 and n or nil
  local rising=not left or fill(left.v)<=0.5
  for k,span in ipairs(spans) do
    span.left=k==1 and left or nil;span.right=k==#spans and right or nil
    span.lv=k==1 and (left and left.v or low) or ((k%2==0)==rising and high or low)
    span.rv=k==#spans and (right and right.v or low) or ((k%2==1)==rising and high or low)
  end
  return spans,i
end
local function intensity_contour()
  local all,map={},{}
  for j,s in ipairs(sections) do
    map[j]={}
    for b,bar in ipairs(s.bars) do
      local x={a=bar.a,b=bar.b,v=bar.int,ramp=bar.ramp or 0,ignore=false}
      all[#all+1]=x;map[j][b]=x
    end
  end
  local i=1
  while i<=#all do
    local x=all[i]
    if x.v~=5 or x.ignore then
      x.f0=x.ignore and 0.5 or (section_fill[x.v] or 0.5);x.f1=x.f0
      x.d0=section_db(x.f0);x.d1=x.d0;i=i+1
    else
      local spans,next_i=ramp_chain(all,i,5,function(v) return section_fill[v] or 0.5 end,6,4)
      i=next_i
      for _,span in ipairs(spans) do
        local a,z=section_fill[span.lv],section_fill[span.rv]
        local t0,t1=all[span.first].a,all[span.last].b
        for k=span.first,span.last do
          local b=all[k]
          b.f0=a+(z-a)*(b.a-t0)/(t1-t0);b.f1=a+(z-a)*(b.b-t0)/(t1-t0)
          b.d0=section_db(b.f0);b.d1=section_db(b.f1)
        end
      end
    end
  end
  return map
end
local function section_intensity(s,j)
  local contour=intensity_contour()[j]
  local energy,duration=0,0
  for _,b in ipairs(contour) do
    local d=b.b-b.a
    local x,y=10^(math.max(-3,b.d0)/10),10^(math.max(-3,b.d1)/10)
    local mean=math.abs(x-y)<1e-8 and x or (y-x)/(math.log(y)-math.log(x))
    energy=energy+d*mean;duration=duration+d
  end
  return duration>0 and 10*math.log(energy/duration,10) or 0
end
local function perf_volume(t,p)
  return p>=0 and p*(t.perfboost or 5.5)/100 or p*(t.perfcut or 3)/100
end
local function calc_base(t,j,v)
  if not v or v.state~=1 or math.abs(v.coverage-1)>0.02 then return nil end
  local adjustment=t.depth>0 and section_intensity(sections[j],j) or 0
  -- Measure the changed timbre and room directly; estimate the nominal volume
  -- component across the section to retain rather than erase the grid contour.
  if t.perfplan and t.perfplan[j] then
    local desired,residual,duration=0,0,0
    for b,span in ipairs(sections[j].bars) do
      local p=t.perfplan[j][b]
      if p and not p.mute then
        for k=1,16 do
          local u=(k-0.5)/16;local d=(span.b-span.a)/16
          local want=p.want(u);local nominal=perf_volume(t,p.value(u))
          desired=desired+d*10^(want/10)
          residual=residual+d*10^((want-nominal)/10)
          duration=duration+d
        end
      end
    end
    if duration>0 and residual>0 then adjustment=10*math.log(desired/residual,10) end
  end
  return clamp(t.target+adjustment-v.lufs,-30,24)
end
local function offset(v) return levels[v] or 0 end
local function contour_points(bars,initial)
  local pts={}
  local function add(t,v,shape) 
    if #pts>0 and math.abs(pts[#pts][1]-t)<0.0000001 then pts[#pts]={t,v,shape} else pts[#pts+1]={t,v,shape} end
  end
  add(0,initial,1)
  for k,b in ipairs(bars) do
    local prev=bars[k-1]
    if not prev or b.a>prev.b+0.00001 then
      if b.a>0 then
        local gap=prev and b.a-prev.b or b.a
        add(b.a-math.min(boundary_ramp,gap*0.5),initial,0)
      end
      add(b.a,b.g0,0)
    else add(b.a,b.g0,0) end
    local nextb=bars[k+1]
    local e=b.b
    if nextb and math.abs(nextb.a-e)<0.00001 then
      -- Ease ordinary steps over the last 250 ms, capped at a quarter of the bar.
      -- Explicit transition spans already meet their neighbors and remain untouched.
      if math.abs(b.g1-nextb.g0)>0.0001 then
        local ramp=math.min(boundary_ramp,(e-b.a)*0.25)
        local before=b.g0+(b.g1-b.g0)*(1-ramp/(e-b.a))
        add(e-ramp,before,0)
      end
    elseif nextb then
      add(e-math.min(boundary_ramp,(e-b.a)*0.25),b.g1,0)
      add(e,initial,1)
    else
      add(e,b.g1,1) -- preserve final gain through instrument / reverb tails
    end
  end
  return pts
end
local function track_fill(v) return v==0 and 0.5 or v==8 and 1 or (math.min(v,6)-1)/6 end
local perf_levels={[1]=0,[2]=-100,[3]=-50,[4]=0,[5]=33,[6]=67,[8]=100}
local function section_perf(f)
  if f<=0.25 then return -20 end
  if f<0.5 then return -20+80*(f-0.25) end
  return 60*(f-0.5)
end
local function make_perf_plan(t)
  local all,map={},{}
  local section=intensity_contour()
  for j,s in ipairs(sections) do
    map[j]={}
    for b,bar in ipairs(s.bars) do
      local v=t.cells[j][b]
      local x={a=bar.a,b=bar.b,v=v,db=ui.level_db(t,j,b),ramp=t.ramps[j][b] or 0,ignore=false,sec=section[j][b]}
      all[#all+1]=x;map[j][b]=x
    end
  end
  local i=1
  while i<=#all do
    local x=all[i]
    if x.v~=9 or x.ignore then
      x.p0=x.ignore and 0 or x.v==1 and 0 or ui.level_perf(x.db);x.p1=x.p0
      x.w0=x.ignore and 0 or x.db;x.w1=x.w0;i=i+1
    else
      local spans,next_i=ramp_chain(all,i,9,track_fill,1,8)
      i=next_i
      for _,s in ipairs(spans) do
        local w0=s.left and s.left.db or levels[s.lv] or 0
        local w1=s.right and s.right.db or levels[s.rv] or 0
        local p0=s.lv==1 and -100 or ui.level_perf(w0)
        local p1=s.rv==1 and -100 or ui.level_perf(w1)
        local a,z=all[s.first].a,all[s.last].b
        for k=s.first,s.last do
          local b=all[k];local u,v=(b.a-a)/(z-a),(b.b-a)/(z-a)
          b.p0=p0+(p1-p0)*u;b.p1=p0+(p1-p0)*v
          b.w0=w0+(w1-w0)*u;b.w1=w0+(w1-w0)*v
        end
      end
    end
  end
  for _,p in ipairs(all) do
    p.mute=p.v==1 or p.ignore
    p.value=function(u)
      if p.ignore then return 0 end
      if p.mute then return -100 end
      local f=p.sec.f0+(p.sec.f1-p.sec.f0)*u
      return clamp(p.p0+(p.p1-p.p0)*u+(t.depth==0 and section_perf(f) or 0),-100,100)
    end
    p.want=function(u)
      local f=p.sec.f0+(p.sec.f1-p.sec.f0)*u
      return p.w0+(p.w1-p.w0)*u+(t.depth==0 and math.max(-3,section_db(f)) or 0)
    end
  end
  return map
end
-- Install or reuse the processor for position on every visible track.
-- The older ten-slider version is deliberately not treated as a pan FX.
local function ensure_position_fx(t)
  local f=perf_index(t)
  if f then
    local _,name=r.TrackFX_GetFXName(t.track,f,"")
    if not is_performance_name(name) then return nil,"Owned performance FX mismatch: "..t.name end
  else
    local found
    for i=0,r.TrackFX_GetCount(t.track)-1 do
      local _,name=r.TrackFX_GetFXName(t.track,i,"")
      if is_performance_name(name) then
        if found then return nil,"Multiple performance processors: "..t.name end
        found=i
      end
    end
    if found then
      if not has_position(t,found) then return nil,"Update N2N Dynamics: "..t.name.." (no Position slider 11)" end
      for _,p in ipairs({0,10}) do
        local e=r.GetFXEnvelope(t.track,found,p,false)
        if e and active_env(e) then return nil,"Existing unowned performance automation: "..t.name end
      end
      f=found
    else
      if not stopped() then return nil,"Stop transport to install Performance Dynamics." end
      local meter=fx_index(t)
      local at=meter or r.TrackFX_GetCount(t.track)
      local candidates={{"JS: N2N Dynamics.jsfx",false},{"JS: N2N Dynamics",false},{"JS: N2N Dynamics Lite.jsfx",true},{"JS: N2N Dynamics Lite",true}}
      for _,candidate in ipairs(candidates) do
        local added=r.TrackFX_AddByName(t.track,candidate[1],false,-1000-at)
        if added>=0 then
          local _,name=r.TrackFX_GetFXName(t.track,added,"")
          local key=name:lower()
          local lite=key:find("n2n dynamics lite",1,true)~=nil
          if key:find("n2n dynamics",1,true) and lite==candidate[2] and has_position(t,added) then
            f=added;break
          end
          r.TrackFX_Delete(t.track,added)
        end
      end
      if not f or f<0 then return nil,"Install N2N Dynamics or N2N Dynamics Lite." end
    end
    t.perfguid=r.TrackFX_GetFXGUID(t.track,f)
    r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_FX",t.perfguid,true)
    local _,name=r.TrackFX_GetFXName(t.track,f,"")
    local tier=(name or ""):lower():find("n2n dynamics lite",1,true) and "lite" or "full"
    r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_TIER",tier,true)
  end
  if not has_position(t,f) then return nil,"Update N2N Dynamics: "..t.name.." (no Position slider 11)" end
  local meter=fx_index(t)
  if meter and f~=meter-1 then return nil,"Move dynamics processor immediately before N2N Mix Meter: "..t.name end
  if r.TrackFX_GetOffline(t.track,f) then return nil,"Bring dynamics processor online: "..t.name end
  return f
end
-- None means no expressive intensity, not bypass of the entire pan processor.
local function position_only(t,f)
  local _,name=r.TrackFX_GetFXName(t.track,f,"")
  if name:lower():find("n2n dynamics lite",1,true) then
    r.TrackFX_SetEnabled(t.track,f,true)
    write_points(t,{{0,0,0}},f,-100,100,0)
    t.perfplan=nil
    return
  end
  local _,room=r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_SAVED_ROOM","",false)
  if room=="" then
    r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_SAVED_ROOM",tostring(r.TrackFX_GetParam(t.track,f,8)),true)
  end
  r.TrackFX_SetParam(t.track,f,8,0)
  r.TrackFX_SetEnabled(t.track,f,true)
  write_points(t,{{0,0,0}},f,-100,100,0)
  t.perfplan=nil
end
local function restore_performance_room(t,f)
  local _,room=r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_SAVED_ROOM","",false)
  if tonumber(room) then
    r.TrackFX_SetParam(t.track,f,8,tonumber(room))
    r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_SAVED_ROOM","",true)
  end
end
-- A transition stores a span ID, leaving the fixed pan values available
-- as fallback endpoints. Neighboring fixed cells determine the audible ramp.
function ui.pan_contour(t)
  local all,map={},{}
  for j,s in ipairs(sections) do
    map[j]={}
    for b,bar in ipairs(s.bars) do
      local x={a=bar.a,b=bar.b,v=t.pans[j][b],ramp=t.panramps[j][b] or 0}
      all[#all+1]=x;map[j][b]=x
    end
  end
  local i=1
  while i<=#all do
    local x=all[i]
    if x.ramp==0 then x.g0=x.v;x.g1=x.v;i=i+1
    else
      local first=i
      while i<#all and all[i+1].ramp==x.ramp and math.abs(all[i].b-all[i+1].a)<0.001 do i=i+1 end
      local last=i
      local prev,nextb=all[first-1],all[last+1]
      local a=prev and math.abs(prev.b-x.a)<0.001 and (prev.g1 or prev.v) or x.v
      local z=nextb and math.abs(all[last].b-nextb.a)<0.001 and nextb.v or all[last].v
      local begin,finish=x.a,all[last].b
      for k=first,last do
        local b=all[k]
        b.g0=a+(z-a)*(b.a-begin)/(finish-begin)
        b.g1=a+(z-a)*(b.b-begin)/(finish-begin)
      end
      i=last+1
    end
  end
  return all,map
end
-- Display-only arranger parameters, independent of gain correction.
-- Look up by label because the Drum Arranger leaves slider13/14 unused.
function ui.mirror_mix_points(t,pts,kind)
  if not valid(t.track) then return end
  local label=kind=="prominence" and "n2n mix prominence" or kind=="intensity" and "n2n mix intensity" or "n2n mix position"
  local lo,hi=kind=="prominence" and 0 or -100,kind=="prominence" and 9 or 100
  for fx=0,r.TrackFX_GetCount(t.track)-1 do
    local _,name=r.TrackFX_GetFXName(t.track,fx,"")
    local n=(name or ""):lower()
    if n:find("n2n arp",1,true) or n:find("n2n drum arranger",1,true) then
      for p=0,r.TrackFX_GetNumParams(t.track,fx)-1 do
        local ok,pname=r.TrackFX_GetParamName(t.track,fx,p,"")
        if ok and pname:lower():gsub("^%-","")==label then
          local _,a,b=r.TrackFX_GetParam(t.track,fx,p)
          if a and b and math.abs(a-lo)<.001 and math.abs(b-hi)<.001 then
            local env=r.GetFXEnvelope(t.track,fx,p,false)
            if not env or r.CountAutomationItems(env)==0 then
              local success,err=pcall(write_points,t,pts,fx,lo,hi,p,true)
              if not success then ui.report("N2N Mix display mirror: "..t.name..": "..tostring(err).."\n") end
            else ui.report("N2N Mix display mirror: automation items on "..t.name.."; skipped.\n") end
          end
          break
        end
      end
    end
  end
end
-- The symbolic level follows the painted cell exactly, including Transition.
-- Square envelope segments keep the symbol stable until a new bar begins.
function ui.mirror_prominence(t)
  local pts={{0,0,1}}
  local function add(time,v)
    if math.abs(pts[#pts][1]-time)<1e-7 then pts[#pts]={time,v,1}
    elseif pts[#pts][2]~=v then pts[#pts+1]={time,v,1} end
  end
  local ending=0
  for j,s in ipairs(sections) do
    if s.a>ending+1e-6 then add(ending,0) end
    for b,bar in ipairs(s.bars) do add(bar.a,t.cells[j][b]) end
    ending=s.b
  end
  if #sections>0 then add(ending,0) end
  ui.mirror_mix_points(t,pts,"prominence")
end
-- Copy an already-existing intensity envelope on initialization, so an
-- updated arranger immediately displays the current automation.
function ui.mirror_existing_intensity(t)
  local fx=perf_index(t)
  if not fx or not r.TrackFX_GetEnabled(t.track,fx) then ui.mirror_mix_points(t,{{0,0,1}},"intensity");return end
  local env=r.GetFXEnvelope(t.track,fx,0,false)
  if not env or not active_env(env) then
    ui.mirror_mix_points(t,{{0,r.TrackFX_GetParam(t.track,fx,0),1}},"intensity");return
  end
  if r.CountAutomationItems(env)>0 then return end
  local ok,c=r.GetEnvelopeStateChunk(env,"",false)
  if not ok then return end
  local lo,hi=c:match("<PARMENV%s+%S+%s+([%+%-%.%deE]+)%s+([%+%-%.%deE]+)")
  lo,hi=tonumber(lo),tonumber(hi)
  if not lo or not hi or hi<=lo then return end
  local pts={}
  for i=0,r.CountEnvelopePointsEx(env,-1)-1 do
    local got,time,v,shape=r.GetEnvelopePointEx(env,-1,i)
    if got then pts[#pts+1]={time,-100+200*(v-lo)/(hi-lo),shape} end
  end
  if #pts>0 then ui.mirror_mix_points(t,pts,"intensity") end
end
local function apply_pan(t,f)
  local state=r.GetPlayStateEx(proj)
  if (state&4)~=0 or r.GetGlobalAutomationOverride()>1 or r.GetMediaTrackInfo_Value(t.track,"I_AUTOMODE")>1 then error("Use Read or Trim/Read before editing pan: "..t.name,0) end
  if r.GetMediaTrackInfo_Value(t.track,"I_FXEN")==0 then error("Track FX chain bypassed: "..t.name,0) end
  f=f or perf_index(t)
  if not has_position(t,f) then error("Updated Position slider 11 required: "..t.name,0) end
  local e=r.GetFXEnvelope(t.track,f,10,false)
  if e and r.CountAutomationItems(e)>0 then error("Position envelope contains automation items: "..t.name,0) end
  local bars=ui.pan_contour(t)
  local pts=contour_points(bars,0)
  write_points(t,pts,f,-100,100,10)
  ui.mirror_mix_points(t,pts,"position")
end
function ui.read_gain_ranges(t,f)
  if not has_position(t,f) then return false end
  local ok1,n1=r.TrackFX_GetParamName(t.track,f,4,"")
  local ok2,n2=r.TrackFX_GetParamName(t.track,f,5,"")
  if not ok1 or not ok2 or not n1:lower():find("loud",1,true) or not n2:lower():find("soft",1,true) then return false end
  local boost=r.TrackFX_GetParam(t.track,f,4)
  local cut=math.abs(r.TrackFX_GetParam(t.track,f,5))
  local changed=t.perfboost~=boost or t.perfcut~=cut
  t.perfboost,t.perfcut=boost,cut
  return true,changed
end
local function configure_perf(t)
  ui.mirror_prominence(t)
  local f=perf_index(t)
  if not t.timbre_allowed then
    if has_position(t,f) then position_only(t,f)
    elseif f then r.TrackFX_SetEnabled(t.track,f,false) end
    t.perfplan=nil
    ui.mirror_mix_points(t,{{0,0,1}},"intensity")
    return
  end
  ensure_fx(t)
  local msg
  f,msg=ensure_position_fx(t)
  if not f then error(msg,0) end
  r.TrackFX_SetEnabled(t.track,f,true)
  local _,name=r.TrackFX_GetFXName(t.track,f,"")
  if not name:lower():find("n2n dynamics lite",1,true) then
    if t.model>=0 then
      restore_performance_room(t,f)
      r.TrackFX_SetParam(t.track,f,1,t.model)
      r.TrackFX_SetParam(t.track,f,13,1)
    else
      position_only(t,f)
      r.TrackFX_SetParam(t.track,f,13,0)
    end
    r.TrackFX_SetParam(t.track,f,6,0)
  end
  if not ui.read_gain_ranges(t,f) then error("Cannot read dynamics gain ranges: "..t.name,0) end
  t.perfplan=make_perf_plan(t)
  local bars={}
  for j,s in ipairs(sections) do
    for b,span in ipairs(s.bars) do
      local p=t.perfplan[j][b]
      local n=(math.abs(p.p1-p.p0)>1e-9 or math.abs(p.sec.f1-p.sec.f0)>1e-9) and 8 or 1
      for k=1,n do
        local u,v=(k-1)/n,k/n
        bars[#bars+1]={a=span.a+(span.b-span.a)*u,b=span.a+(span.b-span.a)*v,g0=p.value(u),g1=p.value(v)}
      end
    end
  end
  local pts=contour_points(bars,0)
  write_points(t,pts,f,-100,100)
  ui.mirror_mix_points(t,pts,"intensity")
end

local function apply_row(t)
  local bars={}
  local contour=intensity_contour()
  for j,s in ipairs(sections) do
    for b,span in ipairs(s.bars) do
      local v=t.cells[j][b]
      local d=contour[j][b]
      bars[#bars+1]={a=span.a,b=span.b,j=j,bar=b,v=v,db=ui.level_db(t,j,b),ramp=t.ramps[j][b] or 0,f0=d.f0,f1=d.f1,ignore=false}
    end
  end
  local function db_at(x,off)
    local s=sections[x.j]
    if x.ignore then return t.initial or 0 end
    if off<=-59.9 then return -60 end
    -- Section intensity is applied at source only, not again to downstream busses.
    return (t.base[x.j] or t.initial or 0)+off
  end
  local i=1
  while i<=#bars do
    local x=bars[i]
    if x.v~=9 or x.ignore then
      x.g0=db_at(x,x.db);x.g1=x.g0;i=i+1
    else
      local spans,next_i=ramp_chain(bars,i,9,track_fill,1,8)
      i=next_i
      local previous_end
      for _,span in ipairs(spans) do
        local a=previous_end or (span.left and db_at(span.left,span.left.db) or -60)
        local z=span.right and db_at(span.right,span.right.db) or
          (span.rv==1 and -60 or db_at(bars[span.last],offset(span.rv)))
        local t0,t1=bars[span.first].a,bars[span.last].b
        for k=span.first,span.last do
          local b=bars[k];b.g0=a+(z-a)*(b.a-t0)/(t1-t0);b.g1=a+(z-a)*(b.b-t0)/(t1-t0)
        end
        previous_end=z
      end
    end
  end
  -- Split only at the musical intensity breakpoints; master handles below Soft.
  local result={}
  t.squash_gain={}
  for _,b in ipairs(bars) do
    local cuts={0,1}
    local pp=t.perfplan and t.perfplan[b.j][b.bar]
    if pp and not pp.mute and (math.abs(pp.p1-pp.p0)>1e-9 or math.abs(pp.sec.f1-pp.sec.f0)>1e-9) then for k=1,7 do cuts[#cuts+1]=k/8 end end
    local add_int=t.depth==0 and not b.ignore and b.v~=1
    if add_int and math.abs(b.f1-b.f0)>1e-9 then
      for _,f in ipairs({0.25,0.5,0.75}) do
        local cross=(f-b.f0)/(b.f1-b.f0)
        if cross>0 and cross<1 then cuts[#cuts+1]=cross end
      end
    end
    table.sort(cuts)
    local function value(u)
      local g=b.g0+(b.g1-b.g0)*u
      if add_int and g>-60 then g=g+math.max(-3,section_db(b.f0+(b.f1-b.f0)*u)) end
      if pp and not pp.mute and g>-60 then g=g-perf_volume(t,pp.value(u)) end
      return clamp(g,-60,30)
    end
    for k=2,#cuts do
      local a,z=cuts[k-1],cuts[k]
      if z-a>1e-9 then
        local ga,gz=value(a),value(z)
        result[#result+1]={a=b.a+(b.b-b.a)*a,b=b.a+(b.b-b.a)*z,g0=ga,g1=gz}
        local q=t.squash_gain[b.j] or {energy=0,duration=0,peak=-60}
        local dt=(b.b-b.a)*(z-a)
        local ea,ez=10^(ga/10),10^(gz/10)
        local e=math.abs(ga-gz)<0.00001 and ea or (ez-ea)/((gz-ga)*math.log(10)/10)
        q.energy=q.energy+dt*e;q.duration=q.duration+dt;q.peak=math.max(q.peak,ga,gz)
        t.squash_gain[b.j]=q
      end
    end
  end
  local pts=contour_points(result,t.initial or 0)
  write_points(t,pts)
  ui.mirror_prominence(t)
end
-- Global silence is applied at the master, after effects and busses.
-- Normal section intensity stays at the sources; only the portion below Soft
-- is assigned to the master, avoiding duplicate gain changes in routing.
local function apply_master(gain)
  local contour=intensity_contour()
  local bars={}
  local function value(d)
    if d<=-60+1e-8 then return -60 end
    return clamp(gain+math.min(0,d+3),-60,30)
  end
  for j,s in ipairs(sections) do
    for b,span in ipairs(s.bars) do
      local d=contour[j][b]
      -- Approximate the amplitude-linear fade in dB with closely spaced
      -- points, retaining exact endpoints and the Soft crossing.
      local cuts={0,1}
      if math.abs(d.f1-d.f0)>1e-9 then
        for k=1,31 do cuts[#cuts+1]=k/32 end
        local cross=(0.25-d.f0)/(d.f1-d.f0)
        if cross>0 and cross<1 then cuts[#cuts+1]=cross end
        table.sort(cuts)
      end
      for k=2,#cuts do
        local a,b=cuts[k-1],cuts[k]
        if b-a>1e-9 then
          bars[#bars+1]={a=span.a+(span.b-span.a)*a,b=span.a+(span.b-span.a)*b,
            g0=value(section_db(d.f0+(d.f1-d.f0)*a)),g1=value(section_db(d.f0+(d.f1-d.f0)*b))}
        end
      end
    end
  end
  write_points(master,contour_points(bars,gain))
end
function ui.apply_estimated_master()
  if not master or #sections==0 then return end
  -- Prepare the master stage before playback so a first preview never needs
  -- to insert an FX while the transport is running.
  local safe,msg=safe_row(master);if not safe then error(msg,0) end
  ensure_fx(master)
  apply_master(num("mastergain",0))
end
local function save_cells(t,j)
  local s=sections[j]
  for b,v in ipairs(t.cells[j]) do
    put("cell:"..t.key..":"..s.key..":"..s.bars[b].key,v)
    put("ramp:"..t.key..":"..s.key..":"..s.bars[b].key,t.ramps[j][b] or 0)
    put("dynamics:"..t.key..":"..s.key..":"..s.bars[b].key,t.dynamics[j][b] or "standard")
  end
end
local function action_id()
  local sec=r.SectionFromUniqueID(0)
  for i=0,100000 do
    local cmd,n=r.kbd_enumerateActions(sec,i)
    if not cmd or cmd<=0 then break end
    if n=="Calculate loudness of master mix within time selection via dry run render" then return cmd end
  end
end
function ui.is_enh_measure(p) return p and p.kind=="squash_check" end
local function poll()
  if not pass or (pass.kind~="track" and not ui.is_enh_measure(pass)) then return 0,0 end
  attach()
  local done,total=0,#pass.rows*#sections
  for i,t in ipairs(pass.rows) do
    local reports=ui.is_enh_measure(pass) and pass.reports[t] or t.reports
    for j,s in ipairs(sections) do
      local addr=4096+((i-1)*256+j-1)*8
      if r.gmem_read(addr)==pass.token then
        local n,rate=r.gmem_read(addr+4),r.gmem_read(addr+5)
        local v={state=r.gmem_read(addr+1),lufs=r.gmem_read(addr+2),peak=r.gmem_read(addr+3),coverage=rate>0 and n/rate/(s.b-s.a) or 0}
        local ext=528384+((i-1)*256+j-1)*4
        if r.gmem_read(ext)==pass.token then v.tp=r.gmem_read(ext+1);v.gr=r.gmem_read(ext+2);v.gravg=r.gmem_read(ext+3) end
        reports[j]=v
      end
      if reports[j] then done=done+1 end
    end
  end
  return done,total
end
local function cleanup()
  attach();r.gmem_write(0,0);r.gmem_write(3,0)
  if job then
    for t,flags in pairs(job.perf or {}) do if valid(t) then r.SetMediaTrackInfo_Value(t,"I_PERFFLAGS",flags) end end
    for t,state in pairs(job.states or {}) do if valid(t) then
      r.SetMediaTrackInfo_Value(t,"B_MUTE",state.mute)
      r.SetMediaTrackInfo_Value(t,"I_SOLO",state.solo)
    end end
    for t,guid in pairs(job.temporary or {}) do
      if valid(t) then
        for i=r.TrackFX_GetCount(t)-1,0,-1 do if r.TrackFX_GetFXGUID(t,i)==guid then r.TrackFX_Delete(t,i);break end end
        r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_FX","",true)
      end
    end
    r.TrackList_AdjustWindows(false)
    r.GetSet_LoopTimeRange2(proj,true,false,job.a,job.b,false)
    r.GetSetRepeatEx(proj,job.repeat_state)
    r.SetEditCurPos2(proj,job.cursor,false,false)
  end
end
local function finish(msg)
  if not job then return end
  if not ui.project_alive() then
    -- No restoration or Undo call may target a closed/replaced project.
    attach();r.gmem_write(0,0);job=nil;pass=nil
    return
  end
  cleanup()
  note(msg..string.format(" (%d dry runs)",job.renders or 0))
  ui.select_mode("report")
  local complete=msg:match("^Auto Mix complete")~=nil
  put("run_outcome",complete and "complete" or "incomplete")
  put("enh:valid",complete and job.master_verified and 1 or 0)
  if not complete then ui.preview_pending=false end
  ui.save_report()
  r.Undo_EndBlock2(proj,"N2N Mix: "..job.kind,-1)
  job=nil;pass=nil
  if msg:match("^Auto Mix complete") or msg:match("^Enhancement complete") or msg:match("^Verification complete") then alert_text="Processing done.";alert_until=r.time_precise()+1.8 else alert_text="";alert_until=0 end
  r.UpdateArrange()
end
local function fail(e)
  local msg="Stopped: "..tostring(e)..". Undo N2N Mix to revert partial changes."
  if r.CF_SetClipboard then r.CF_SetClipboard(msg) elseif r.ImGui_SetClipboardText and ctx then pcall(r.ImGui_SetClipboardText,ctx,msg) end
  finish(msg)
end
local function stats_value(s,k) return tonumber((s or ""):match("%f[%w_]"..k..":%s*([%+%-%.%d]+)")) end
local function master_target()
  return preset==#presets and custom or presets[preset][2]
end
-- Optional enhancement is independent of the original gain envelopes.
-- The first three parameters and baseline report bank remain unchanged.
ui.mix_modes={"Off","Light","Mid","Heavy","Custom"}
ui.master_modes=ui.mix_modes
ui.mix_descriptions={
  "Keep the original sound. Adjust volume only.",
  "Natural and open. Allow a little squash.",
  "Full and even. Allow more squash.",
  "Tight and powerful. Allow the most squash.",
  "Choose your own balance of natural and powerful."
}
ui.master_descriptions=ui.mix_descriptions
ui.enh_schema=3
ui.master_tolerance=0.35
ui.master_max_attempts=2
ui.enh_role={
  {0.08,0,0.92,1.5,12}, -- lead vocal
  {0.08,0.12,0.80,1.5,11}, -- lead instrument
  {0.10,0.65,0.25,3,10}, -- drums
  {0.25,0.05,0.70,2,10}, -- bass
  {0.12,0.28,0.60,2,11}, -- primary accompaniment
  {0.10,0,0.90,1.5,11}, -- backing vocals
  {0.10,0.25,0.65,2,11}, -- secondary accompaniment
  {0.10,0.35,0.55,2,11}, -- traditional arp
  {0,0,1,1,12}, -- pad
  {0,0,1,1,12}, -- effects
  {0,0,1,1,12}, -- unclassified
  {0.03,0.07,0.90,1.5,10} -- bus
}
function ui.enh_off() return {0,0,0,0,0,0,0,-2,0,80} end
function ui.stage_fx(t)
  local f=fx_index(t)
  if f and r.TrackFX_GetNumParams(t.track,f)>=13 then
    local ok,n=r.TrackFX_GetParamName(t.track,f,3,"")
    if ok and n:lower():find("enhancement",1,true) then return f end
  end
end
function ui.stage_read(t)
  local f=ui.stage_fx(t)
  if not f then return nil end
  local a={}
  for p=3,12 do a[#a+1]=r.TrackFX_GetParam(t.track,f,p) end
  return a
end
function ui.stage_write(t,a)
  local f=ui.stage_fx(t)
  if not f then return a[1]==0 end
  -- Disable before changing inactive targets; enable only after setting all targets.
  if a[1]==0 and r.TrackFX_GetParam(t.track,f,3)~=0 then r.TrackFX_SetParam(t.track,f,3,0) end
  for k=2,10 do
    if math.abs(r.TrackFX_GetParam(t.track,f,k+2)-a[k])>0.00001 then
      if not r.TrackFX_SetParam(t.track,f,k+2,a[k]) then error("Cannot set Mix Stage: "..t.name,0) end
    end
  end
  if math.abs(r.TrackFX_GetParam(t.track,f,3)-a[1])>0.00001 then
    if not r.TrackFX_SetParam(t.track,f,3,a[1]) then error("Cannot switch Mix Stage: "..t.name,0) end
  end
  return true
end
function ui.stage_rows()
  local a={}
  for _,t in ipairs(rows) do a[#a+1]=t end
  if master then a[#a+1]=master end
  return a
end
function ui.pack_enh(a)
  local out={};for i,v in ipairs(a) do out[i]=string.format("%.9g",v) end
  return table.concat(out,",")
end
function ui.unpack_enh(s,n)
  local a={};for v in tostring(s or ""):gmatch("[^,]+") do
    local x=tonumber(v);if not x or x~=x or math.abs(x)>10000 then return nil end
    a[#a+1]=x
  end
  if #a==n then return a end
end
function ui.enh_custom(prefix)
  return {clamp(num(prefix..":s",100),0,200),clamp(num(prefix..":c",100),0,200),clamp(num(prefix..":l",100),0,200)}
end
function ui.enh_invalidate()
  put("enh:valid",0)
  ui.preview_pending=true
end
function ui.enh_ready()
  return num("enh:valid",0)==1 and num("enh:schema",0)==ui.enh_schema and math.abs(num("enh:target",999)-master_target())<0.001
end
function ui.enh_aggregate(reports)
  local power,duration,pk,tp,gr=0,0,-240,-240,0
  for j,s in ipairs(sections) do
    local v=reports[j]
    if not v or (v.state~=1 and v.state~=2) or math.abs(v.coverage-1)>0.02 then return nil,"incomplete section "..s.name end
    if v.state==1 then
      local d=s.b-s.a
      power=power+d*10^(v.lufs/10);duration=duration+d
    end
    pk=math.max(pk,v.peak);tp=math.max(tp,v.tp or v.peak);gr=math.max(gr,v.gr or 0)
  end
  return {lufs=duration>0 and 10*math.log(math.max(power/duration,1e-24),10) or -1000,peak=pk,tp=tp,gr=gr}
end
function ui.track_policy(t,mode)
  if mode==0 then return 0,nil end
  local override=t.key and clamp(math.floor(num("enh:track:"..t.key,-1)),-1,4) or -1
  if override>=0 then return override,override==4 and ("enh:trackcustom:"..t.key) or nil end
  return mode,nil
end
function ui.enh_candidate(t,v,mode)
  local a=ui.enh_off()
  local custom_prefix
  mode,custom_prefix=ui.track_policy(t,mode)
  if mode==0 then return a,0 end
  if v.lufs<=-70 or v.peak<=-70 then return a,0 end
  local p=ui.enh_role[t.depth>0 and 12 or t.role] or ui.enh_role[11]
  local sw,cw,lw,budget,crest=p[1],p[2],p[3],p[4],p[5]
  -- Instrument assignment can refine role, but never mandates processing.
  if t.depth==0 and t.model==1 then sw,cw,lw=0.10,0.65,0.25
  elseif t.depth==0 and (t.model==6 or t.model==7 or t.model==3) then cw=0;lw=1-sw
  elseif t.depth==0 and (t.model==4 or t.model==5) then cw=cw*0.4;lw=1-sw-cw end
  local scale=({[1]=0.5,[2]=1,[3]=1.65,[4]=1})[mode] or 0
  if mode==4 then
    local c=ui.enh_custom(custom_prefix or "enh:custom")
    local function weight(w,x) return w>0 and w*x/100 or 0.1*math.max(0,x-100)/100 end
    sw,cw,lw=weight(sw,c[1]),weight(cw,c[2]),weight(lw,c[3])
  end
  local sum=sw+cw+lw
  if sum<=0 then return a,0 end
  -- Avoid changing already-dense signals. Budget is for the entire chain.
  local relief=math.min(budget*scale,math.max(0,v.peak-v.lufs-crest)*0.5)*math.min(1,sum)
  if relief<0.2 then return a,0 end
  local sd,cd,ld=relief*sw/sum,relief*cw/sum,relief*lw/sum
  local peak=math.max(v.peak,v.tp)
  a[1]=1
  if sd>=0.12 then a[3]=clamp(peak-2-2.5*sd,-60,24);a[4]=100 end
  if cd>=0.12 then a[5]=1;a[6]=clamp(peak-sd-cd,-60,24) end
  if ld>=0.12 then a[7]=1;a[8]=clamp(peak-relief,-60,24) end
  if a[4]==0 and a[5]==0 and a[7]==0 then return ui.enh_off(),0 end
  a[10]=t.role==3 and 55 or t.role==4 and 120 or 80
  return a,relief
end
function ui.master_policy(mode)
  local budget=({[0]=0,[1]=1,[2]=2,[3]=4,[4]=2})[mode] or 0
  local weights=mode==1 and {0,0,1} or mode==3 and {0.08,0.20,0.72} or {0,0.10,0.90}
  if mode==4 then
    local c=ui.enh_custom("enh:mastercustom")
    weights={0.08*math.max(0,c[1]-100)/100,weights[2]*c[2]/100,weights[3]*c[3]/100}
  end
  local sum=weights[1]+weights[2]+weights[3]
  if mode==0 or sum<=0 then budget=0 else budget=budget*math.min(1,sum) end
  return budget,weights,sum
end
function ui.master_config(mode,mix,v,drive_override)
  local a=ui.enh_off()
  if not v or v[1]<=-70 then return a end
  local lufs,peak=v[1],math.max(v[2],v[3] or v[2])
  local ceiling=clamp(num("enh:ceiling",-2),-3,-0.5)
  local budget,weights,sum=ui.master_policy(mode)
  local want=master_target()-lufs
  local headroom=ceiling-peak-0.25
  if mode==0 then return a end
  local drive=clamp(math.min(drive_override or want,headroom+budget),-24,24)
  a[1]=math.abs(drive)>0.001 and 1 or 0;a[2]=drive
  local relief=math.max(0,drive-headroom)
  if mode>0 and sum>0 and relief>0.1 then
    local sd,cd=relief*weights[1]/sum,relief*weights[2]/sum
    if sd>0.12 then a[3]=clamp(peak+drive-2-2.5*sd,-60,24);a[4]=100 end
    if cd>0.12 then a[5]=1;a[6]=clamp(peak+drive-sd-cd,-60,24) end
    if weights[3]>0 then a[7]=1;a[8]=ceiling-0.25 end
    a[1]=1
  end
  if a[4]>0 or a[5]>0 or a[7]>0 then a[10]=120 end
  return a
end
function ui.master_result(lufs,peak,tp)
  local c=clamp(num("enh:ceiling",-2),-3,-0.5)
  local p=math.max(peak,tp or peak)
  return {lufs,peak,tp or peak,tp and 1 or 0,
    math.abs(lufs-master_target())<=ui.master_tolerance and p<=c+0.01 and 1 or 0}
end
function ui.master_summary(v)
  local target=master_target()
  local s=string.format("Target %.1f LUFS | Measured %.2f LUFS-I | %.2f dBFS peak",target,v[1],v[2])
  if v[4]==1 then s=s..string.format(" | %.2f dBTP",v[3]) end
  if v[5]==1 then s=s.." | Target reached"
  elseif v[1]<target-ui.master_tolerance then s=s..string.format(" | %.2f LU below target (processing/peak limits)",target-v[1])
  elseif v[1]>target+ui.master_tolerance then s=s.." | Above target; inspect"
  else s=s.." | Peak limit not verified" end
  if v[4]~=1 then s=s.." | Sample peak only" end
  return s
end
-- Estimate the level entering the Squash stage from the same measurements and
-- gain curve used for the Intelligent Mix. No new render is needed for a preview.
function ui.track_estimate(t,reports)
  local energy,duration,pk,tp=0,0,-240,-240
  local known=false
  for j,s in ipairs(sections) do
    local v=(reports or t.reports)[j]
    if v and v.state==1 then
      known=true
      local d=s.b-s.a
      local q=t.squash_gain and t.squash_gain[j]
      local avg=q and q.duration>0 and 10*math.log(math.max(q.energy/q.duration,1e-12),10) or t.base[j] or t.initial or 0
      local peakgain=q and q.peak or avg
      if avg>-59.9 then
        energy=energy+d*10^((v.lufs+avg)/10);duration=duration+d
        pk=math.max(pk,v.peak+peakgain);tp=math.max(tp,(v.tp or v.peak)+peakgain)
      end
    elseif v and v.state==2 then known=true end
  end
  if duration>0 then return {lufs=10*math.log(math.max(energy/duration,1e-24),10),peak=pk,tp=tp},true end
  if known then return {lufs=-1000,peak=-240,tp=-240},true end
  local role=ui.enh_role[t.depth>0 and 12 or t.role] or ui.enh_role[11]
  local level=t.target or defaults[t.role] or -30
  return {lufs=level,peak=level+role[5]+4,tp=level+role[5]+4},false
end
function ui.check_stage(t,needed,install)
  if not needed and not fx_index(t) then return end
  local ok,e=safe_row(t);if not ok then error(e,0) end
  if needed and not fx_index(t) and install then ensure_fx(t) end
  local f=ui.stage_fx(t)
  if needed and not f then error("Update N2N Mix Meter.jsfx on "..t.name,0) end
  if f then
    for k=3,12 do
      if active_env(r.GetFXEnvelope(t.track,f,k,false)) then error("Disable Squash parameter automation on "..t.name,0) end
    end
  end
end
function ui.preview_master_input()
  local v=ui.unpack_enh(get("enh:premaster",""),3)
  if v then
    local g=num("mastergain",0)
    return {v[1]+g,v[2]+g,v[3]+g}
  end
  return {master_target()-3,-2,-2}
end
function ui.apply_enh_modes(mix,mm,quiet)
  if job or pending_start or ui.layout_waiting or not master then return false end
  if r.GetGlobalAutomationOverride()>1 or (r.GetPlayStateEx(proj)&4)~=0 then status="Use Read/Trim automation and stop recording before changing Squash.";return false end
  local staged,old={},{}
  local ok,e=pcall(function()
    for _,t in ipairs(rows) do
      local v=ui.track_estimate(t)
      local a=ui.enh_candidate(t,v,mix)
      ui.check_stage(t,a[1]>0,stopped())
      staged[#staged+1]={t,a};old[t]=ui.stage_read(t)
    end
    local a=ui.master_config(mm,mix,ui.preview_master_input())
    ui.check_stage(master,a[1]>0,stopped())
    staged[#staged+1]={master,a};old[master]=ui.stage_read(master)
  end)
  if not ok then status=tostring(e);return false end
  if not quiet then r.Undo_BeginBlock2(proj) end
  ok,e=pcall(function()
    for _,x in ipairs(staged) do if not ui.stage_write(x[1],x[2]) then error("Cannot change Squash: "..x[1].name,0) end end
  end)
  if ok then
    put("enh:mix",mix);put("enh:mastermode",mm);put("enh:valid",0)
    put("enh:schema",ui.enh_schema);ui.preview_pending=false
    status="Estimated preview. Auto Mix measures the selected settings."
  else
    for t,a in pairs(old) do pcall(ui.stage_write,t,a) end
    status=tostring(e)
  end
  if not quiet then r.Undo_EndBlock2(proj,"N2N Mix: Squash preview",-1) end
  return ok
end
function ui.check_squash(p)
  for _,t in ipairs(p.rows) do
    local pre=job.squash_pre[t]
    local a=ui.stage_read(t)
    local v,e=ui.enh_aggregate(p.reports[t] or {})
    if not a or not pre or not v or v.lufs<=-70 then
      ui.stage_write(t,ui.enh_off())
      ui.report(t.name..": Squash check unavailable ("..tostring(e or "quiet").."); left off.")
    else
      -- The pre-stage baseline is estimated from measured input and the actual gain
      -- envelope; the selected processed output is measured in this one extra pass.
      local trim=clamp(pre.lufs-v.lufs,-3,3)
      local relief=math.max(pre.peak,pre.tp)-math.max(v.peak,v.tp)-trim
      local budget=job.squash_budget[t] or 0
      if relief<0.15 or relief>budget+0.75 or v.gr>budget+0.75 then
        a=ui.enh_off()
        ui.report(t.name..": Squash bypassed (little benefit or excessive estimated reduction).")
      else
        a[9]=trim
        if a[7]>0 then a[8]=clamp(a[8]+trim,-60,24) end
        ui.report(string.format("%s: measured Squash output %.2f LUFS-I; estimated relief %.2f dB; trim %+.2f dB.",t.name,v.lufs,relief,trim))
      end
      ui.stage_write(t,a)
    end
  end
end
function ui.arm_squash(p)
  attach()
  local tok=(math.floor(r.gmem_read(1))%2000000000)+1
  r.gmem_write(0,0);r.gmem_write(1,tok);r.gmem_write(2,#sections);r.gmem_write(3,2)
  for j,s in ipairs(sections) do r.gmem_write(16+2*(j-1),s.a);r.gmem_write(17+2*(j-1),s.b) end
  p.reports={}
  for i,t in ipairs(p.rows) do
    local f=ui.stage_fx(t);if not f then error("Update Mix Stage on "..t.name,0) end
    p.reports[t]={}
    r.TrackFX_SetNamedConfigParm(t.track,f,"force_auto_bypass","0")
    if not r.TrackFX_SetParam(t.track,f,1,i) or not r.TrackFX_SetParam(t.track,f,2,tok) then error("Cannot arm Squash meter: "..t.name,0) end
    for k=0,7 do r.gmem_write(1024+(i-1)*8+k,0) end
    for j=1,#sections do
      r.gmem_write(4096+((i-1)*256+j-1)*8,0)
      r.gmem_write(528384+((i-1)*256+j-1)*4,0)
    end
  end
  p.token=tok;pass=p;r.gmem_write(0,1)
  r.GetSet_LoopTimeRange2(proj,true,false,sections[1].a,sections[#sections].b+0.1,false)
  note(p.name)
end
local function track_diagnostic(t,i,p)
  local f=fx_index(t)
  local slot=f and r.TrackFX_GetParam(t.track,f,1) or -1
  local tok=f and r.TrackFX_GetParam(t.track,f,2) or -1
  local ab
  if f then local ok,v=r.TrackFX_GetNamedConfigParm(t.track,f,"force_auto_bypass");if ok then ab=v end end
  local addr=1024+(i-1)*8
  local beat=r.gmem_read(addr)==p.token
  return string.format("%s: mute=%d, recarm=%d, chain=%d, main=%d, sends=%d, slot=%.0f/%d, token=%.0f/%d, auto-bypass=%s, meter heartbeat=%s, blocks=%d, active blocks=%d",t.name,r.GetMediaTrackInfo_Value(t.track,"B_MUTE"),r.GetMediaTrackInfo_Value(t.track,"I_RECARM"),r.GetMediaTrackInfo_Value(t.track,"I_FXEN"),r.GetMediaTrackInfo_Value(t.track,"B_MAINSEND"),r.GetTrackNumSends(t.track,0),slot,i,tok,p.token,tostring(ab),beat and "yes" or "no",beat and r.gmem_read(addr+1) or 0,beat and r.gmem_read(addr+2) or 0)
end
local function complete_pass(stats)
  if not job or not pass then return end
  local done,total=poll()
  attach();r.gmem_write(0,0);r.gmem_write(3,0)
  local p=pass
  pass=nil
  -- Track calibration requires per-section reports. Master/verification use
  -- REAPER's native rendered-output statistics, not the meter's pre-gain reports.
  if p.kind=="track" then
    local failures,diagnostics,missing_rows={},{},{}
    for i,t in ipairs(p.rows) do
      local failed=false
      local absent=next(t.reports)==nil
      -- In current-audition mode REAPER may suspend nonsoloed tracks. Do
      -- not alter a track that the host did not process, or treat partial reports as silence.
      if job.keep_solo and absent and r.GetMediaTrackInfo_Value(t.track,"I_SOLO")==0 and r.GetMediaTrackInfo_Value(t.track,"B_SOLO_DEFEAT")==0 then
        t.skip_analysis=true
        note("Excluded from current audition: "..t.name)
      else
      t.skip_analysis=false
      for j,s in ipairs(sections) do
        local v=t.reports[j]
        local reason
        if not v then reason="missing report"
        elseif v.state~=1 and v.state~=2 then reason="meter status "..tostring(v.state)
        elseif math.abs(v.coverage-1)>0.02 then reason=string.format("%.1f%% coverage",v.coverage*100) end
        if reason then failures[#failures+1]=t.name.." / "..s.name..": "..reason;failed=true end
      end
      if failed then missing_rows[#missing_rows+1]=t;diagnostics[#diagnostics+1]=track_diagnostic(t,i,p) end
      end
    end
    if #failures>0 then
      local detail=p.name..": "..done.."/"..total.." reports; "..#failures.." incomplete.\n"..table.concat(failures,"\n")
      ui.report("N2N Mix analysis:\n"..detail.."\nTrack state:\n"..table.concat(diagnostics,"\n").."\nNative render stats: "..tostring(stats).."\n")
      if not p.retried then
        p.retried=true
        for _,t in ipairs(missing_rows) do
          local flags=math.floor(r.GetMediaTrackInfo_Value(t.track,"I_PERFFLAGS"))
          if job.perf[t.track]==nil then job.perf[t.track]=flags end
          r.SetMediaTrackInfo_Value(t.track,"I_PERFFLAGS",flags|2)
        end
        note(p.name..": incomplete reports; retrying with anticipative FX disabled on affected tracks.")
        return
      end
      error(p.name..": "..#failures.." incomplete; "..failures[1]..". Full details in N2N Mix Report",0)
    end
    note(string.format("%s: %d/%d reports complete.",p.name,done,total))
  end
  if p.kind=="track" then
    local check={}
    for _,t in ipairs(p.rows) do
      if not t.skip_analysis then
      ui.set_unity_unless_automated(t)
      for j,v in pairs(t.reports) do
        t.base[j]=calc_base(t,j,v)
        put("base:"..t.key..":"..sections[j].key,t.base[j] or "")
      end
      apply_row(t)
      -- Only persist measurements for validated, applied track passes.
      for j,v in pairs(t.reports) do
        ui.save_measurement(t,j,v)
        ui.report(string.format("%s / %s: %s | peak %.2f dBFS | coverage %.1f%% | base %+.2f dB",
          t.name,sections[j].name,v.state==1 and string.format("%.2f LUFS-I",v.lufs) or "quiet (below gate)",
          v.peak,v.coverage*100,t.base[j] or 0))
      end
      job.temporary[t.track]=nil
      if job.mix>0 then
        local v=ui.track_estimate(t,t.reports)
        local a,budget=ui.enh_candidate(t,v,job.mix)
        ui.check_stage(t,a[1]>0,false)
        ui.stage_write(t,a)
        if a[1]>0 then
          job.squash_pre[t]=v;job.squash_budget[t]=budget
          check[#check+1]=t
        end
      end
      end
    end
    -- One additional measurement per routing layer, only if Squash is active.
    if #check>0 then table.insert(job.queue,job.index+1,{kind="squash_check",name="Check Track Squash ("..#check.." tracks)",rows=check}) end
  elseif p.kind=="squash_check" then
    ui.check_squash(p)
  elseif p.kind=="master" then
    local lufs,peak=stats_value(stats,"LUFSI"),stats_value(stats,"PEAK")
    local tp=stats_value(stats,"TRUEPEAK") or stats_value(stats,"TRUEPK") or stats_value(stats,"TPEAK") or stats_value(stats,"TPK")
    if not lufs or not peak or lufs<=-70 then
      ui.report("N2N Mix master render: "..tostring(stats))
      error("No valid native master loudness/peak result; see N2N Mix Report",0)
    end
    local ceiling=clamp(num("enh:ceiling",-2),-3,-0.5)
    local requested=master_target()-lufs
    local gain=clamp(math.min(requested,ceiling-math.max(peak,tp or peak)-0.25),-60,30)
    apply_master(gain);put("mastergain",gain)
    put("enh:premaster",ui.pack_enh({lufs,peak,tp or peak}))
    job.master_input={lufs+gain,peak+gain,(tp or peak)+gain}
    local a=ui.master_config(job.mm,job.mix,job.master_input)
    ui.check_stage(master,a[1]>0,false)
    ui.stage_write(master,a)
    job.master_config=a
    last_stats=string.format("Premaster %.2f LUFS / %.2f dBFS; base gain %+.2f dB; Master Squash %s.",lufs,peak,gain,ui.master_modes[job.mm+1])
    ui.report("Native premaster stats: "..tostring(stats))
    note(last_stats)
  elseif p.kind=="verify" then
    local lufs,peak=stats_value(stats,"LUFSI"),stats_value(stats,"PEAK")
    local tp=stats_value(stats,"TRUEPEAK") or stats_value(stats,"TRUEPK") or stats_value(stats,"TPEAK") or stats_value(stats,"TPK")
    if not lufs or not peak or lufs<=-70 then
      ui.report("N2N Mix verification render: "..tostring(stats))
      error("No native verification result; see N2N Mix Report",0)
    end
    ui.report("Native verification stats: "..tostring(stats))
    local v=ui.master_result(lufs,peak,tp)
    local ceiling=clamp(num("enh:ceiling",-2),-3,-0.5)
    local pmax=math.max(peak,tp or peak)
    local correction=math.min(master_target()-lufs,ceiling-pmax-0.25)
    local over=pmax>ceiling+0.10 or lufs>master_target()+ui.master_tolerance
    local can_raise=lufs<master_target()-ui.master_tolerance and ceiling-pmax>0.55
    last_verified=ui.master_summary(v)
    -- At most one additional full render. Never chase an unreachable target.
    if (over or can_raise) and not job.master_retry and math.abs(correction)>0.20 then
      local g=num("mastergain",0)
      local nextg=clamp(g+correction,-60,30)
      if math.abs(nextg-g)>0.20 then
        job.master_retry=true
        -- Correct after nonlinear processing, not by driving it harder. When
        -- limiting is active, use the final output trim AND shift its ceiling.
        local a=ui.stage_read(master) or ui.enh_off()
        if job.mm>0 and a[1]>0 then
          local shift=clamp(correction,-6,3)
          if shift>0 and a[7]>0 then shift=math.min(shift,ceiling-a[8]) end
          a[9]=clamp(a[9]+shift,-24,24)
          if a[7]>0 then a[8]=clamp(a[8]+shift,-60,24) end
          ui.stage_write(master,a)
        else
          apply_master(nextg);put("mastergain",nextg)
        end
        job.queue[#job.queue+1]={kind="verify",name="Master recheck",rows={master}}
        last_verified=last_verified.." One correction; remeasuring."
      else job.master_verified=true end
    else job.master_verified=true end
    if job.master_verified then
      if next(job.states or {}) then ui.report("Measured result uses temporary full-mix mute/solo settings; restored audition may differ.") end
      put("enh:target",master_target());put("enh:schema",ui.enh_schema)
      put("enh:measured",ui.pack_enh(v))
      if pmax>ceiling+0.10 then
        last_verified=last_verified.." WARNING: peak ceiling not met. Check master routing/FX before export."
      end
    end
    note(last_verified)
  end
  job.index=job.index+1
end
local function arm(p)
  if p.kind=="squash_check" then ui.arm_squash(p);return end
  attach()
  local tok=(math.floor(r.gmem_read(1))%2000000000)+1
  r.gmem_write(0,0);r.gmem_write(1,tok);r.gmem_write(2,#sections);r.gmem_write(3,0)
  for j,s in ipairs(sections) do r.gmem_write(16+2*(j-1),s.a);r.gmem_write(17+2*(j-1),s.b) end
  for i,t in ipairs(p.kind=="track" and p.rows or {}) do
    t.reports={}
    local existing=fx_index(t)
    local f=ensure_fx(t)
    if not existing then job.temporary[t.track]=t.fxguid end
    -- The current-audition option can suspend non-soloed tracks. Do not
    -- change their performance FX in advance of a report.
    if not job.keep_solo or r.GetMediaTrackInfo_Value(t.track,"I_SOLO")~=0 or r.GetMediaTrackInfo_Value(t.track,"B_SOLO_DEFEAT")~=0 then
      local pf,msg=ensure_position_fx(t)
      configure_perf(t)
      pf=perf_index(t)
      if has_position(t,pf) then apply_pan(t,pf)
      elseif msg then ui.report("N2N Mix Pan: "..t.name..": "..msg.."\n") end
    end
    f=fx_index(t)
    r.TrackFX_SetNamedConfigParm(t.track,f,"force_auto_bypass","0")
    if not r.TrackFX_SetParam(t.track,f,1,i) or not r.TrackFX_SetParam(t.track,f,2,tok) then error("Cannot arm meter: "..t.name,0) end
    local slot_now=r.TrackFX_GetParam(t.track,f,1)
    local token_now=r.TrackFX_GetParam(t.track,f,2)
    if math.abs(slot_now-i)>0.1 or math.abs(token_now-tok)>0.1 then
      error(string.format("Meter parameter mismatch: %s (slot %.2f/%d, token %.2f/%d)",t.name,slot_now,i,token_now,tok),0)
    end
    for k=0,7 do r.gmem_write(1024+(i-1)*8+k,0) end
    for j=1,#sections do r.gmem_write(4096+((i-1)*256+j-1)*8,0) end
  end
  if p.kind=="master" then
    ensure_fx(master);ui.set_unity_unless_automated(master);apply_master(0)
  end
  p.token=tok; p.phase="armed";pass=p
  r.gmem_write(0,p.kind=="track" and 1 or 0)
  r.GetSet_LoopTimeRange2(proj,true,false,sections[1].a,sections[#sections].b+0.1,false)
  note(p.name.." — offline analysis")
end
local function step()
  if not job or r.time_precise()<job.ready_at then return end
  if not pass then
    local p=job.queue[job.index]
    if not p then finish("Auto Mix complete. "..last_verified);return end
    arm(p);return
  end
  job.renders=job.renders+1
  ui.report(string.format("N2N Mix dry run %d: %s\n",job.renders,pass.name))
  local _,stats=r.GetSetProjectInfo_String(proj,"RENDER_STATS",tostring(job.cmd),false)
  complete_pass(stats)
end
local function start(policy)
  if next(dirty) or master_dirty then status="Finish current grid edit first.";return end
  if not stopped() then status="Stop transport before Auto Mix.";return end
  if not refresh() then return end
  if math.abs(r.Master_GetPlayRate(proj)-1)>0.0001 then status="Set project play rate to 1.0.";return end
  if r.GetGlobalAutomationOverride()>1 then status="Disable global automation write/bypass override.";return end
  attach()
  if r.gmem_read(0)==1 then
    status="An analysis flag is still armed. Close any other N2N Mix instance and reopen REAPER before retrying."
    return
  end
  local cmd=action_id()
  if not cmd then status="Native dry-run action not found.";return end
  local q,selected,skipped={},{},{}
  local function skip_muted(t)
    if r.GetMediaTrackInfo_Value(t.track,"B_MUTE")==0 then return false end
    -- A muted track can still supply pre-fader audio depending on REAPER's
    -- preferences. Never assume that such a send is silent.
    for i=0,r.GetTrackNumSends(t.track,0)-1 do
      if r.GetTrackSendInfo_Value(t.track,0,i,"I_SRCCHAN")>=0 and
         r.GetTrackSendInfo_Value(t.track,0,i,"B_MUTE")==0 and
         r.GetTrackSendInfo_Value(t.track,0,i,"I_SENDMODE")~=0 then return false end
    end
    return true
  end
  for d=0,#rows do
    local eligible={}
    for _,t in ipairs(groups[d] or {}) do
      if policy~="all" and skip_muted(t) then skipped[#skipped+1]=t.name else eligible[#eligible+1]=t end
    end
    if #eligible>0 then
      local label=d==0 and "Source tracks" or ("Downstream audio layer "..d)
      q[#q+1]={kind="track",name=label.." ("..#eligible.." tracks)",rows=eligible}
    end
  end
  if #skipped>0 then ui.report("N2N Mix: preserving muted tracks: "..table.concat(skipped,", ").."\n") end
  if #q==0 then status="No unmuted tracks to analyze.";return end
  q[#q+1]={kind="master",name="Master",rows={master}}
  q[#q+1]={kind="verify",name="Master verification",rows={master}}
  for _,p in ipairs(q) do for _,t in ipairs(p.rows) do selected[t]=true end end
  for t in pairs(selected) do
    local ok,e=safe_row(t);if not ok then status=e;return end
    if ui.has_volume_envelope(t) then ui.report("N2N Mix: preserving conventional volume automation and fader on "..t.name..". Per-track targets are pre-fader; downstream and master analysis include its effect.\n") end
  end
  local a,b=r.GetSet_LoopTimeRange2(proj,false,false,0,0,false)
  r.Undo_BeginBlock2(proj)
  local mix=clamp(math.floor(num("enh:mix",0)),0,4)
  local mm=clamp(math.floor(num("enh:mastermode",0)),0,4)
  put("enh:valid",0);ui.preview_pending=false
  job={queue=q,index=1,kind="Auto Mix",cmd=cmd,a=a,b=b,cursor=r.GetCursorPositionEx(proj),repeat_state=r.GetSetRepeatEx(proj,-1),ready_at=r.time_precise(),perf={},states={},temporary={},renders=0,keep_solo=policy=="current" and r.AnyTrackSolo(proj),mix=mix,mm=mm,squash_pre={},squash_budget={}}
  -- Downstream layers retain the measured settings of the preceding layers.
  for t in pairs(selected) do
    ui.check_stage(t,false,false)
    ui.stage_write(t,ui.enh_off())
  end
  last_verified="";last_stats=""
  -- Persist only an accepted Auto Mix run, not merely opening the dialog.
  last_preset,last_custom=preset,custom
  put("preset",last_preset);put("custom",last_custom)
  put("preview_preset",last_preset);put("preview_custom",last_custom)
  local ok,e=pcall(function()
    if policy=="all" then
      for i=-1,r.CountTracks(proj)-1 do
        local t=i<0 and r.GetMasterTrack(proj) or r.GetTrack(proj,i)
        local mute=r.GetMediaTrackInfo_Value(t,"B_MUTE")
        local solo=r.GetMediaTrackInfo_Value(t,"I_SOLO")
        local change_mute=mute~=0 and (i<0 or r.GetMediaTrackInfo_Value(t,"B_SHOWINMIXER")>0)
        if change_mute or solo~=0 then
          job.states[t]={mute=mute,solo=solo}
          if change_mute then r.SetMediaTrackInfo_Value(t,"B_MUTE",0) end
          if solo~=0 then r.SetMediaTrackInfo_Value(t,"I_SOLO",0) end
        end
      end
    end
    note(string.format("Audio routing: %d track layers, master and verification. Track Squash %s; Master Squash %s.",#q-2,ui.mix_modes[mix+1],ui.master_modes[mm+1]))
    local plan={}
    for _,p in ipairs(q) do
      local names={};for _,t in ipairs(p.rows) do names[#names+1]=t.name end
      plan[#plan+1]=p.name..": "..table.concat(names,", ")
    end
    ui.report("N2N Mix planned stages:\n"..table.concat(plan,"\n").."\n")
  end)
  if not ok then fail(e) end
end
local function request_start()
  if pending_start or job then return end
  if not stopped() then status="Stop transport before Auto Mix.";return end
  local restricted=r.AnyTrackSolo(proj) or r.GetMediaTrackInfo_Value(r.GetMasterTrack(proj),"B_MUTE")~=0
  for i=0,r.CountTracks(proj)-1 do
    local t=r.GetTrack(proj,i)
    if r.GetMediaTrackInfo_Value(t,"B_SHOWINMIXER")>0 and r.GetMediaTrackInfo_Value(t,"B_MUTE")~=0 then restricted=true end
  end
  local policy="current"
  if restricted then
    local answer=r.MB("Some tracks are muted or soloed.\n\nYes: Temporarily unmute visible tracks and clear solos for a full mix.\nNo: Mix the current audible arrangement.\nCancel: Do not process.\n\nOriginal mute and solo settings are restored afterward.","N2N Mix",3)
    if answer==2 then return end
    if answer==6 then policy="all" end
  end
  if policy=="current" and r.GetMediaTrackInfo_Value(r.GetMasterTrack(proj),"B_MUTE")~=0 then status="Master is muted. Choose the full-mix option.";return end
  pending_start=policy;status="Preparing Auto Mix...";alert_text="";alert_until=0
end
-- Normalize endpoints as inclusive cell ranges, including folded regions.
function ui.span_bounds(j,b,k,n)
  local aj,ab,zj,zb=j,b,k,n
  if j>k or (j==k and (b or 1)>(n or 1)) then aj,ab,zj,zb=k,n,j,b end
  if j==k and (not b or not n) then return j,1,j,#sections[j].bars end
  local first=ui.range(aj,ab)
  local _,last=ui.range(zj,zb)
  return aj,first,zj,last
end
local function edit_cell(t,j,b,chosen)
  local chosen=chosen or tool
  if chosen==9 then
    if not transition_start or transition_start.t~=t then transition_start={t=t,j=j,b=b};status="Select transition end on the same track.";return end
    local s0=transition_start;transition_start=nil
    local start_j,start_b,end_j,end_b=ui.span_bounds(s0.j,s0.b,j,b)
    local ramp=new_ramp()
    for k=start_j,end_j do
      do
        local x=k==start_j and start_b or 1
        local y=k==end_j and end_b or #sections[k].bars
        for n=x or 1,y or #sections[k].bars do t.cells[k][n]=9;t.ramps[k][n]=ramp;t.dynamics[k][n]=nil end
        save_cells(t,k)
      end
    end
  else
    local a,z=ui.range(j,b);for k=a,z do t.cells[j][k]=chosen;t.ramps[j][k]=0;t.dynamics[j][k]=nil end
    save_cells(t,j)
  end
  dirty[t]=true
end
local function rgba(rr,gg,bb,aa) return (rr<<24)|(gg<<16)|(bb<<8)|aa end
local function rgb(native)
  if native==0 then return 100,112,125 end
  return r.ColorFromNative(native & 0xffffff)
end
local function contrast(rr,gg,bb)
  return (rr*0.299+gg*0.587+bb*0.114)>145 and 0x101010FF or 0xFFFFFFFF
end
local function centered(dl,x,y,w,h,label,col,outline)
  local tw,th=r.ImGui_CalcTextSize(ctx,label)
  local tx,ty=x+(w-tw)/2,y+(h-th)/2
  if outline then
    for dx=-1,1 do for dy=-1,1 do
      if dx~=0 or dy~=0 then r.ImGui_DrawList_AddText(dl,tx+dx,ty+dy,outline,label) end
    end end
  end
  r.ImGui_DrawList_AddText(dl,tx,ty,col,label)
end
local function line(dl,x1,y1,x2,y2)
  r.ImGui_DrawList_AddLine(dl,x1,y1,x2,y2,0xFFFFFFD0,4)
  r.ImGui_DrawList_AddLine(dl,x1,y1,x2,y2,0x151515FF,2.2)
end
local function symbol(dl,x,y,w,h,v)
  local cx,cy=x+w/2,y+h/2
  if v==0 then centered(dl,x,y,w,h,"...",0x101010FF)
  elseif v==1 then
    r.ImGui_DrawList_AddCircle(dl,cx,cy,6,0xFFFFFFFF,0,3.5)
    r.ImGui_DrawList_AddCircle(dl,cx,cy,6,0x151515FF,0,1.8)
    line(dl,cx-4,cy+4,cx+4,cy-4)
  elseif v==4 then
    r.ImGui_DrawList_AddCircleFilled(dl,cx,cy,4,0xFFFFFFFF)
    r.ImGui_DrawList_AddCircleFilled(dl,cx,cy,2.5,0x151515FF)
  elseif v==8 then
    local pts={}
    for i=0,9 do
      local ang=-math.pi/2+i*math.pi/5
      local rad=i%2==0 and 9 or 3.8
      pts[i+1]={cx+math.cos(ang)*rad,cy+math.sin(ang)*rad}
    end
    for i=1,10 do
      local p,q=pts[i],pts[i%10+1]
      r.ImGui_DrawList_AddLine(dl,p[1],p[2],q[1],q[2],0xFFFFFFFF,2.4)
    end
    for i=1,10 do
      local p,q=pts[i],pts[i%10+1]
      r.ImGui_DrawList_AddTriangleFilled(dl,cx,cy,p[1],p[2],q[1],q[2],0x151515FF)
    end
  elseif v==9 then
    line(dl,cx-10,cy+6,cx+10,cy-6)
    line(dl,cx+4,cy-6,cx+10,cy-6)
    line(dl,cx+10,cy-6,cx+10,cy)
  elseif traditional then centered(dl,x,y,w,h,trad[v],0x101010FF)
  else
    local n=v==2 and 2 or v==3 and 1 or math.min(v-4,2)
    local up=v>4
    for i=1,n do
      local xx=cx+(i-(n+1)/2)*9
      local tip=cy+(up and -7 or 7)
      local tail=cy+(up and 6 or -6)
      local wing=tip+(up and 4.5 or -4.5)
      line(dl,xx,tail,xx,tip)
      line(dl,xx-3.5,wing,xx,tip);line(dl,xx+3.5,wing,xx,tip)
    end
  end
end
local fill_for=track_fill
-- Display musical prominence using the same time interpolation as the audio transition.
local function transition_fills(t)
  local all,map={},{}
  for j,s in ipairs(sections) do
    map[j]={}
    for b,bar in ipairs(s.bars) do
      local v=t.cells[j][b]
      local x={a=bar.a,b=bar.b,v=v,db=ui.level_db(t,j,b),ramp=t.ramps[j][b] or 0,ignore=false}
      all[#all+1]=x;map[j][b]=x
    end
  end
  local i=1
  while i<=#all do
    local x=all[i]
    if x.v~=9 or x.ignore then
      x.f0=(x.ignore or x.v==1) and 0 or ui.level_fill(x.db);x.f1=x.f0;i=i+1
    else
      local spans,next_i=ramp_chain(all,i,9,fill_for,1,8)
      i=next_i
      for _,span in ipairs(spans) do
        local a=span.left and (span.left.v==1 and 0 or ui.level_fill(span.left.db)) or fill_for(span.lv)
        local z=span.right and (span.right.v==1 and 0 or ui.level_fill(span.right.db)) or fill_for(span.rv)
        local t0,t1=all[span.first].a,all[span.last].b
        for k=span.first,span.last do
          local b=all[k];b.f0=a+(z-a)*(b.a-t0)/(t1-t0);b.f1=a+(z-a)*(b.b-t0)/(t1-t0)
        end
      end
    end
  end
  return map
end
-- Use the same view-only editor mailbox as the Numbers2Notes Tracks panel.
-- Pattern numbers in the published song form are shared by Arp and Drums.
local function section_pattern_slot(s)
  local n=(s.name or ""):upper():match("^%s*(.-)%s*$"):gsub("^%{(.*)%}$","%1")
  local fixed={["#"]=77,["COUNT IN"]=77,["COUNT-IN"]=77,D=75,DROP=75,X=76,BREAKDOWN=76,F=78,FADEOUT=78,["1"]=27,["USER 1"]=27,["2"]=28,["USER 2"]=28,["3"]=29,["USER 3"]=29}
  if fixed[n] then return fixed[n],false end
  local single={I=1,INTRO=1,B=17,BRIDGE=17,M=17,["MIDDLE 8"]=17,S=44,SOLO=44,O=71,OUTRO=71}
  if single[n] then return single[n],true end
  for _,family in ipairs({{{"V","VERSE"},{5,32,59}},{{"P","PC","PRE","PRE-CHORUS","PRE CHORUS","R","RAMP"},{9,36,63}},{{"C","CHORUS"},{13,40,67}}}) do
    for _,p in ipairs(family[1]) do
      for i=1,3 do
        if n==p..i or n==p.." "..i or (i==1 and n==p) then return family[2][i],true end
      end
    end
  end
  return 26,false
end
local function is_arranger_name(name)
  name=name:lower()
  if name:find("n2n drum arranger",1,true) then return "N2N Drum Arranger" end
  if name:find("n2n arp",1,true) then return "N2N Arp" end
end
local function open_track_plugin(t,fx,j,b,arranger)
  if job or pending_start or not valid(t.track) then return end
  if arranger and j and r.TrackFX_GetEnabled(t.track,fx) and not r.TrackFX_GetOffline(t.track,fx) then
    local s=sections[j]
    local instance=math.floor(r.TrackFX_GetParam(t.track,fx,4)+0.5)
    if s and instance>=1 and instance<=512 then
      -- Never send a view command to an ambiguous instance ID.
      local matches=0
      for i=0,r.CountTracks(proj)-1 do
        local tr=r.GetTrack(proj,i)
        for f=0,r.TrackFX_GetCount(tr)-1 do
          local _,name=r.TrackFX_GetFXName(tr,f,"")
          if is_arranger_name(name or "") and math.floor(r.TrackFX_GetParam(tr,f,4)+0.5)==instance then matches=matches+1 end
        end
      end
      if matches==1 then
        r.gmem_attach("N2N_Ecosystem_RSKennedy")
        local key=r.gmem_read(8000000+instance)
        if key>0 then
          local slot,variants=section_pattern_slot(s)
          local q=r.TimeMap2_timeToQN(proj,b and s.bars[b].a or s.a)
          local base=6000000
          local rev=r.gmem_read(base+1)
          local count=math.floor(r.gmem_read(base+2))
          if r.gmem_read(base)==0x4E324631 and rev>0 and rev%2==0 and count>=0 and count<=4096 and r.gmem_read(base+10+instance)==key then
            for i=0,count-1 do
              local p=base+1024+i*3
              local a,z,candidate=r.gmem_read(p),r.gmem_read(p+1),math.floor(r.gmem_read(p+2))
              if q>=a-1e-7 and q<z-1e-7 then
                -- Accept only a slot from the matching region family.
                if variants and candidate>=slot and candidate<=slot+3 and r.gmem_read(base+1)==rev then slot=candidate end
                break
              end
            end
          end
          local mailbox=8300000+(instance-1)*2
          r.gmem_write(mailbox,key)
          r.gmem_write(mailbox+1,slot+1)
        end
        attach()
      end
    end
  end
  r.TrackFX_Show(t.track,fx,3)
end
function ui.is_topline(t)
  return t.name:lower():find("n2n topline",1,true)~=nil
end
function ui.launch_topline(t,j)
  if job or pending_start or not valid(t.track) then return end
  local sec="N2N_TOPLINE_HUB"
  local owner=r.GetExtState(sec,"owner")
  local hb=tonumber(r.GetExtState(sec,"heartbeat"))
  local running=owner~="" and hb and math.abs(r.time_precise()-hb)<2
  if running and owner:match("^[^\t]+")~=tostring(proj) then
    r.MB("Close Topline in the other project before opening this track.","N2N Topline",0);return
  end
  local path
  if not running then
    if r.JS_Window_Find and r.JS_Window_Find("N2N Topline",true) then
      r.MB("Close the existing Topline window and reopen it to enable navigation.","N2N Topline",0);return
    end
    local source=debug.getinfo(1,"S").source:sub(2)
    local dir=source:match("^(.*[/\\])")
    if dir then
      local candidate=dir.."N2N Topline.lua"
      local file=io.open(candidate,"rb")
      if file then file:close();path=candidate end
    end
    local function search(dir,depth)
      if depth>7 then return end
      local i=0
      while true do
        local file=r.EnumerateFiles(dir,i);if not file then break end
        if file:lower()=="n2n topline.lua" then return dir.."/"..file end
        i=i+1
      end
      i=0
      while true do
        local sub=r.EnumerateSubdirectories(dir,i);if not sub then break end
        local found=search(dir.."/"..sub,depth+1);if found then return found end
        i=i+1
      end
    end
    path=path or search(r.GetResourcePath().."/Scripts",0)
    if not path then r.MB("Install N2N Topline.lua first.","N2N Mix",0);return end
  end
  local region=j and sections[j].id or -1
  r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N:TOPLINE","1",true)
  r.SetExtState(sec,"request",table.concat({tostring(proj),t.key,tostring(region),tostring(r.time_precise())},"\t"),false)
  if not running then
    local cmd=r.AddRemoveReaScript(true,0,path,true)
    if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
    else r.DeleteExtState(sec,"request",false);r.MB("Could not launch N2N Topline.","N2N Mix",0) end
  end
end
local function plugin_menu(t,j,b,no_divider)
  local inst=r.TrackFX_GetInstrument(t.track)
  local arrangers={}
  for fx=0,r.TrackFX_GetCount(t.track)-1 do
    local _,name=r.TrackFX_GetFXName(t.track,fx,"")
    local kind=is_arranger_name(name or "")
    if kind then arrangers[#arrangers+1]={fx=fx,label=kind};if inst==fx then inst=-1 end end
  end
  local top=ui.is_topline(t)
  if inst>=0 or #arrangers>0 or top then
    if not no_divider then r.ImGui_Separator(ctx) end
    if top and r.ImGui_Selectable(ctx,"Open N2N Topline",false) then ui.launch_topline(t,j) end
    for _,a in ipairs(arrangers) do
      if r.ImGui_Selectable(ctx,"Open "..a.label.."##"..a.fx,false) then open_track_plugin(t,a.fx,j,b,true) end
    end
    if inst>=0 and r.ImGui_Selectable(ctx,"Open Instrument",false) then open_track_plugin(t,inst,j,b,false) end
  end
end
local function popup_level(t,j,b,v,id)
  local n=mono_push(true)
  if r.ImGui_BeginPopupContextItem(ctx,"##options"..id) then
    for i=#tool_ids-1,1,-1 do
      local k=tool_ids[i]
      if k~=9 then
      local label=traditional and (trad[k].."  "..simple[k]) or simple[k]
      if r.ImGui_Selectable(ctx,label,k==v) then
        transition_start=nil;edit_cell(t,j,b,k)
      end
      end
    end
    if r.ImGui_Selectable(ctx,"Transition",v==9) then
      local ramp=new_ramp()
      local a,z=ui.range(j,b);for k=a,z do t.cells[j][k]=9;t.ramps[j][k]=ramp;t.dynamics[j][k]=nil end
      save_cells(t,j);dirty[t]=true;transition_start=nil
    end
    plugin_menu(t,j,b)
    r.ImGui_EndPopup(ctx)
  end
  r.ImGui_PopStyleColor(ctx,n)
end
-- The whole-row cell is a derived summary, not another independent setting.
-- All edits go through the same stored bar values as the ordinary grid.
local function row_level(t)
  local v
  for j,s in ipairs(sections) do
    do
      for _,level in ipairs(t.cells[j]) do
        if level==9 or (v~=nil and level~=v) then return 0 end
        v=level
      end
    end
  end
  return v
end
local function set_row_level(t,v)
  if job or not v or v==9 or v==0 then return end
  transition_start=nil
  for j,s in ipairs(sections) do
    do edit_cell(t,j,nil,v) end
  end
end
local function row_level_cell(t)
  local v=row_level(t)
  local w,h=ALL_W,CELL_H
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local id="##alllevel"..t.key
  local clicked=r.ImGui_InvisibleButton(ctx,id,w,h)
  local hover=r.ImGui_IsItemHovered(ctx)
  local rr,gg,bb=rgb(r.GetTrackColor(t.track))
  local light=rgba(math.floor(rr*.55+110),math.floor(gg*.55+110),math.floor(bb*.55+110),255)
  local dark=rgba(math.floor(rr*.70),math.floor(gg*.70),math.floor(bb*.70),255)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,light,0)
  if v and v~=0 then
    local f=fill_for(v)
    if f>0 then r.ImGui_DrawList_AddRectFilled(dl,x,y+h*(1-f),x+w,y+h,dark,0) end
  end
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,hover and 0xFFFFFFFF or 0x00000080,0,0,hover and 2 or 1)
  if job or v==nil then centered(dl,x,y,w,h,"—",0x101010FF)
  elseif v==0 then centered(dl,x,y,w,h,"Mixed",0x101010FF)
  else symbol(dl,x,y,w,h,v) end
  if not job and v~=nil then
    if clicked then
      if tool~=9 then set_row_level(t,tool) else status="Select a fixed level to paint the whole row." end
    end
    local n=mono_push(true)
    if r.ImGui_BeginPopupContextItem(ctx,"##alloptions"..t.key) then
      for i=#tool_ids-1,1,-1 do
        local k=tool_ids[i]
        if k~=9 then
          local label=traditional and (trad[k].."  "..simple[k]) or simple[k]
          if r.ImGui_Selectable(ctx,label,v==k) then set_row_level(t,k) end
        end
      end
      plugin_menu(t,nil,nil)
      r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,n)
  end
end
local function cell(t,j,b,w,fills,ri,ci)
  local s=sections[j]
  local v=ui.summary(j,b,t.cells[j]) or 0
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local h=CELL_H
  local id="##"..t.key..":"..j..":"..(b or 0)
  r.ImGui_InvisibleButton(ctx,id,w,h)
  local hovered=r.ImGui_IsItemHovered(ctx,r.ImGui_HoveredFlags_AllowWhenBlockedByActiveItem())
  local rr,gg,bb=rgb(r.GetTrackColor(t.track))
  local light=rgba(math.floor(rr*.55+110),math.floor(gg*.55+110),math.floor(bb*.55+110),255)
  local dark=rgba(math.floor(rr*.70),math.floor(gg*.70),math.floor(bb*.70),255)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,light,0)
  local first,last=ui.range(j,b)
  local fine=ui.fine
  local preview=fine and fine.kind=="gain" and fine.t==t and fine.j==j and fine.b==b and fine.changed
  if preview then v=ui.nearest_level(fine.value) end
  local ta,tz=s.bars[first].a,s.bars[last].b
  for k=first,last do
    local f0,f1=fills[j][k].f0,fills[j][k].f1
    if preview then f0=ui.level_fill(fine.value);f1=f0 end
    local xa=x+w*(s.bars[k].a-ta)/(tz-ta)
    local xb=x+w*(s.bars[k].b-ta)/(tz-ta)
    if f0>0 or f1>0 then
      r.ImGui_DrawList_AddQuadFilled(dl,xa,y+h*(1-f0),xb,y+h*(1-f1),xb,y+h,xa,y+h,dark)
    end
  end
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,hovered and 0xFFFFFFFF or 0x00000050,0,0,hovered and 2 or 1)
  local report=t.reports[j]
  if job then
    centered(dl,x,y,w,h,report and (report.state==1 and string.format("%.1f",report.lufs) or "OK") or "·",0x101010FF)
  elseif v~=9 then symbol(dl,x,y,w,h,v) end
  if not job then
    ui.draw_tweak(t,j,b,dl,x,y,w,h)
    if hovered and r.ImGui_IsMouseClicked(ctx,0) and r.ImGui_IsKeyDown(ctx,r.ImGui_Mod_Alt()) and not pending_start then
      ui.begin_fine(t,j,b,"gain",x,y,w,h)
    elseif hovered and r.ImGui_IsMouseClicked(ctx,0) and not ui.fine then
      stroke={kind="level",t=t,j=j,b=b,tool=tool,ri=ri,ci=ci}
      if tool~=9 then edit_cell(t,j,b,tool);last_paint=id end
    elseif hovered and stroke and stroke.kind=="level" and r.ImGui_IsMouseDown(ctx,0) then
      if stroke.tool~=9 and last_paint~=id then
        -- Interpolate between sampled mouse positions so fast dragging does not skip cells.
        local dr,dc=ri-stroke.ri,ci-stroke.ci
        local steps=math.max(math.abs(dr),math.abs(dc),1)
        for k=1,steps do
          local rr=math.floor(stroke.ri+dr*k/steps+0.5)
          local cc=math.floor(stroke.ci+dc*k/steps+0.5)
          local col=display_cols[cc]
          if rows[rr] and col then edit_cell(rows[rr],col.j,col.b,stroke.tool) end
        end
        stroke.ri,stroke.ci=ri,ci;last_paint=id
      elseif stroke.tool==9 and stroke.t==t then stroke.endj=j;stroke.endb=b end
    end
    popup_level(t,j,b,v,id)
  end
end
local function set_intensity(j,b,v,ramp)
  ramp=v==5 and (ramp or new_ramp()) or 0
  local s=sections[j]
  if not b then s.int=v;put("int:"..s.key,v) end
  local a,z=ui.range(j,b)
  for k=a,z do local bar=s.bars[k];bar.int=v;bar.ramp=ramp;put("int:"..s.key..":"..bar.key,v);put("iramp:"..s.key..":"..bar.key,ramp) end
  for _,t in ipairs(rows) do if t.depth==0 then dirty[t]=true end end
  master_dirty=true
end
local function draw_section_tile(dl,x,y,w,h,f0,f1,label,selected,hover,segments)
  local light=selected and (ui.ink.hover or 0xE5D6A3FF) or 0xDADADAFF
  local dark=selected and (ui.ink.pressed or 0xB89B4EFF) or 0x858585FF
  local rim=selected and (ui.ink.selected or 0xD3B86DFF) or hover and 0xEEEEEEFF or 0x303030FF
  local rad=4
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,light,rad)
  -- Keep the sloped interior inside the rounded silhouette. Fill the central
  -- polygon, then cover the lower corners using a rounded base where needed.
  if segments then
    local inset=2;local bot=y+h-inset
    for _,seg in ipairs(segments) do
      local a=x+inset+(w-2*inset)*seg.a
      local b=x+inset+(w-2*inset)*seg.b
      local ya=y+inset+(h-2*inset)*(1-seg.f0)
      local yb=y+inset+(h-2*inset)*(1-seg.f1)
      if seg.f0>0 or seg.f1>0 then r.ImGui_DrawList_AddQuadFilled(dl,a,ya,b,yb,b,bot,a,bot,dark) end
    end
  elseif f0>0 or f1>0 then
    if f0==f1 then
      local top=y+h*(1-f0)
      r.ImGui_DrawList_AddRectFilled(dl,x,top,x+w,y+h,dark,math.min(rad,(y+h-top)*0.5),f0==1 and 0 or r.ImGui_DrawFlags_RoundCornersBottom())
    else
      local inset=2
      local a,b=x+inset,x+w-inset
      local bot=y+h-inset
      local top0=y+inset+(h-2*inset)*(1-f0)
      local top1=y+inset+(h-2*inset)*(1-f1)
      r.ImGui_DrawList_AddQuadFilled(dl,a,top0,b,top1,b,bot,a,bot,dark)
    end
  end
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,rim,rad,0,selected and 2 or 1)
  if label~="" then centered(dl,x,y,w,h,label,0x101010FF) end
end
local function all_intensity_cell()
  local v
  for _,s in ipairs(sections) do
    do
      for _,b in ipairs(s.bars) do
        if v==nil then v=b.int elseif v~=b.int then v=0 end
        if v==5 then v=0 end
      end
    end
  end
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local clicked=r.ImGui_InvisibleButton(ctx,"##allintensity",ALL_W,CELL_H)
  local hover=r.ImGui_IsItemHovered(ctx)
  local f=section_fill[v] or (v==0 and 0.5 or 0)
  local label=job or v==nil
  label=label and "—" or v==0 and "Mixed" or v==4 and "V.Strong" or intens_names[v]
  draw_section_tile(dl,x,y,ALL_W,CELL_H,f,f,label,false,hover)
  local function set_all(k)
    if k==5 then status="Select a fixed section level to paint the whole row.";return end
    for j,s in ipairs(sections) do do set_intensity(j,nil,k) end end
  end
  if not job and v~=nil then
    if clicked then set_all(intensity_tool) end
    local n=mono_push(true)
    if r.ImGui_BeginPopupContextItem(ctx,"##allintensityoptions") then
      for i=#intensity_ids-1,1,-1 do
        local k=intensity_ids[i]
        if k~=5 and r.ImGui_Selectable(ctx,intens_names[k],v==k) then intensity_tool=k;set_all(k) end
      end
      r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,n)
  end
end
local function intensity_cell(c,contour,ci)
  local s=sections[c.j]
  local first,last=ui.range(c.j,c.b)
  local v=s.bars[first].int
  for k=first+1,last do if s.bars[k].int~=v then v=0;break end end
  local label=v==0 and "Mixed" or v==5 and "" or (c.b and v==4 and "V.Strong" or intens_names[v])
  local id="##int"..c.j..":"..(c.b or 0)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local clicked=r.ImGui_InvisibleButton(ctx,id,c.w,CELL_H)
  local hover=r.ImGui_IsItemHovered(ctx,r.ImGui_HoveredFlags_AllowWhenBlockedByActiveItem())
  local f0,f1
  if v==5 then
    local a=contour[c.j][first]
    local b=contour[c.j][last]
    f0,f1=a.f0,b.f1
  elseif v==0 then f0,f1=0.5,0.5
  else f0,f1=section_fill[v],section_fill[v] end
  local segments
  if v==5 and not c.b then
    segments={}
    for k,bar in ipairs(s.bars) do
      local d=contour[c.j][k]
      segments[#segments+1]={a=(bar.a-s.a)/(s.b-s.a),b=(bar.b-s.a)/(s.b-s.a),f0=d.f0,f1=d.f1}
    end
  end
  draw_section_tile(dl,x,y,c.w,CELL_H,f0,f1,label,false,hover,segments)
  if not job then
    if hover and r.ImGui_IsMouseClicked(ctx,0) then
      local chosen=intensity_tool
      stroke={kind="intensity",ci=ci,value=chosen,ramp=chosen==5 and new_ramp() or 0};set_intensity(c.j,c.b,chosen,stroke.ramp)
    elseif hover and stroke and stroke.kind=="intensity" and r.ImGui_IsMouseDown(ctx,0) and stroke.ci~=ci then
      for k=math.min(ci,stroke.ci),math.max(ci,stroke.ci) do
        local col=display_cols[k];if col then set_intensity(col.j,col.b,stroke.value,stroke.ramp) end
      end
      stroke.ci=ci
    end
  end
  local n=mono_push(true)
  if not job and r.ImGui_BeginPopupContextItem(ctx,"##opts"..id) then
    for i=#intensity_ids-1,1,-1 do local k=intensity_ids[i];if r.ImGui_Selectable(ctx,intens_names[k],v==k) then intensity_tool=k;set_intensity(c.j,c.b,k) end end
    if r.ImGui_Selectable(ctx,"Transition",v==5) then intensity_tool=5;set_intensity(c.j,c.b,5) end
    r.ImGui_EndPopup(ctx)
  end
  r.ImGui_PopStyleColor(ctx,n)
end
local function play_section(s,bars_early,go_only)
  if job or pending_start or r.EnumProjects(-1,"")~=proj then return end
  local state=r.GetPlayStateEx(proj)
  if (state&4)~=0 then status="Stop recording before jumping to a section.";return end
  -- Stop first so REAPER cannot restore its previous edit cursor over our cue.
  if state~=0 then r.Main_OnCommand(1016,0) end
  local q=r.TimeMap2_timeToQN(proj,s.a)
  local pos=math.max(0,r.TimeMap2_QNToTime(proj,q-4*bars_early))
  r.SetEditCurPos2(proj,pos,true,false)
  if not go_only then r.Main_OnCommand(1007,0) end
end
function ui.playback_glow(dl,x,y,w,h)
  r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,(((ui.ink.progress or 0xFFFF40FF) & 0xFFFFFF00) | 0x55),3,0,5)
  r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,(((ui.ink.progress or 0xFFFF40FF) & 0xFFFFFF00) | 0xAA),3,0,2.5)
  r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,(((ui.ink.progress or 0xFFFF40FF) & 0xFFFFFF00) | 0xFF),3,0,1)
end
function ui.toggle_measure(s,m)
  if job or pending_start or not stopped() or ui.fine then return end
  put("beatopen:"..s.key..":"..m.number,m.open and 0 or 1)
  if not m.open then put("beatsplit:"..s.key..":"..m.number,1) end
  -- Do not mutate the displayed range halfway through drawing the grid.
  ui.beat_refresh=true
  ui.section_hover=nil;stroke=nil;transition_start=nil;ui.pan_start=nil
end
local function color_header(c)
  local s=sections[c.j]
  local id="##sec"..c.j..":"..(c.b or 0)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local rr,gg,bb=rgb(s.color)
  local section=ui.palette.sectionRGB and ui.palette.sectionRGB(s.name)
  if section then rr,gg,bb=table.unpack(section) end
  local col=contrast(rr,gg,bb)
  local measure=c.b and s.measures[s.bars[c.b].measure]
  local section_fold=not c.b or c.b==1
  local measure_fold=measure and c.b==measure.first
  local fold_w=18
  local main_w=c.w-(section_fold and fold_w or 0)-(measure_fold and fold_w or 0)
  local clicked=r.ImGui_InvisibleButton(ctx,id,main_w,CELL_H)
  local hover=r.ImGui_IsItemHovered(ctx)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+c.w,y+CELL_H,rgba(rr,gg,bb,255),3)
  local first,last=ui.range(c.j,c.b)
  local span={a=s.bars[first].a,b=s.bars[last].b}
  if ui.play_pos and ui.play_pos>=span.a and ui.play_pos<span.b then ui.playback_glow(dl,x,y,c.w,CELL_H) end
  local label=not measure and s.name or (measure.open and (measure.number.."."..s.bars[c.b].beat) or tostring(measure.number))
  if c.b==1 then label=s.name.." "..label end
  r.ImGui_DrawList_PushClipRect(dl,x+2,y,x+main_w-2,y+CELL_H,true)
  centered(dl,x,y,main_w,CELL_H,label,col)
  r.ImGui_DrawList_PopClipRect(dl)
  if not job and not pending_start then
    if measure and hover and r.ImGui_IsMouseDoubleClicked(ctx,0) and stopped() and not ui.fine then
      ui.toggle_measure(s,measure)
    elseif clicked and r.ImGui_IsKeyDown(ctx,r.ImGui_Mod_Shift()) then
      ui.section_hover=nil;play_section(s,1)
    elseif hover and not r.ImGui_IsMouseDown(ctx,0) then
      ui.section_hover={s=s,x=x,y=y,until_time=r.time_precise()+0.45}
    end
    local n=mono_push(true)
    if r.ImGui_BeginPopupContextItem(ctx,"##secplay"..c.j..":"..(c.b or 0)) then
      ui.section_hover=nil
      if r.ImGui_Selectable(ctx,"Go to Section") then play_section(s,0,true) end
      r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,n)
  end
  local fx=x+main_w
  local function fold_button(suffix,is_open,tooltip,action)
    r.ImGui_SameLine(ctx,0,0)
    local pressed=r.ImGui_InvisibleButton(ctx,id..suffix,fold_w,CELL_H)
    local over=r.ImGui_IsItemHovered(ctx)
    if over then
      ui.section_hover=nil
      r.ImGui_DrawList_AddRectFilled(dl,fx,y,fx+fold_w,y+CELL_H,0xFFFFFF30,2)
      r.ImGui_SetTooltip(ctx,tooltip)
    end
    r.ImGui_DrawList_AddLine(dl,fx,y+3,fx,y+CELL_H-3,0x00000040,1)
    local tx,ty=fx+fold_w/2,y+CELL_H/2
    if is_open then
      r.ImGui_DrawList_AddTriangleFilled(dl,tx-4,ty+2,tx+4,ty+2,tx,ty-3,col)
    else
      r.ImGui_DrawList_AddTriangleFilled(dl,tx-3,ty-5,tx+3,ty,tx-3,ty+5,col)
    end
    if pressed and not job and not pending_start then action() end
    fx=fx+fold_w
  end
  if measure_fold then
    fold_button("beatfold",measure.open,measure.open and "Collapse measure to one cell" or "Expand measure to beats",function() ui.toggle_measure(s,measure) end)
  end
  if section_fold then
    fold_button("sectionfold",expanded[s.key],expanded[s.key] and "Collapse section" or "Expand section to measures",function()
      expanded[s.key]=not expanded[s.key];put("expanded:"..s.key,expanded[s.key] and 1 or 0)
    end)
  end
end
-- A small input-capable floating strip, rather than a non-clickable tooltip.
-- The brief grace interval lets the pointer cross from title to controls.
function ui.section_play_strip()
  local h=ui.section_hover
  if not h or job or pending_start or r.time_precise()>h.until_time then ui.section_hover=nil;return end
  local flags=r.ImGui_WindowFlags_NoTitleBar() | r.ImGui_WindowFlags_AlwaysAutoResize() |
    r.ImGui_WindowFlags_NoSavedSettings() | r.ImGui_WindowFlags_NoFocusOnAppearing() |
    r.ImGui_WindowFlags_NoMove() | r.ImGui_WindowFlags_NoResize() | r.ImGui_WindowFlags_NoDocking()
  r.ImGui_SetNextWindowPos(ctx,h.x-6,h.y-2,r.ImGui_Cond_Always(),0,1)
  r.ImGui_SetNextWindowBgAlpha(ctx,1)
  local visible=r.ImGui_Begin(ctx,"##sectionPlaybackStrip",nil,flags)
  if visible then
    if r.ImGui_IsWindowHovered(ctx) then h.until_time=r.time_precise()+0.45 end
    local n=mono_push(true)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameRounding(),3)
    local choice
    if r.ImGui_Button(ctx,"-2",29,22) then choice=2 end
    r.ImGui_SameLine(ctx,0,3)
    if r.ImGui_Button(ctx,"-1",29,22) then choice=1 end
    r.ImGui_SameLine(ctx,0,3)
    if r.ImGui_Button(ctx,"►",29,22) then choice=0 end
    r.ImGui_PopStyleVar(ctx)
    r.ImGui_PopStyleColor(ctx,n)
    if choice~=nil then ui.section_hover=nil;play_section(h.s,choice) end
    r.ImGui_End(ctx)
  end
end
local function track_header(t)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local w=161
  local clicked=r.ImGui_InvisibleButton(ctx,"##track"..t.key,w,CELL_H)
  local rr,gg,bb=rgb(r.GetTrackColor(t.track))
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+CELL_H,rgba(rr,gg,bb,255),3)
  local _,th=r.ImGui_CalcTextSize(ctx,t.name)
  r.ImGui_DrawList_PushClipRect(dl,x+5,y,x+w-5,y+CELL_H,true)
  r.ImGui_DrawList_AddText(dl,x+6,y+(CELL_H-th)/2,contrast(rr,gg,bb),t.name)
  r.ImGui_DrawList_PopClipRect(dl)
  if not job then
    local n=mono_push(true)
    if clicked then r.ImGui_OpenPopup(ctx,"##trackmenu"..t.key) end
    if r.ImGui_BeginPopupContextItem(ctx,"##trackmenu"..t.key) then
      plugin_menu(t,nil,nil,true)
      r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,n)
  end
end
function ui.track_switch(t,label,param)
  local value=r.GetMediaTrackInfo_Value(t.track,param)
  local active=value~=0
  r.ImGui_SameLine(ctx,0,3)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),active and (ui.ink.selected or 0x8A8A8AFF) or (ui.ink.panel or 0x303030FF))
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),active and (ui.ink.hover or 0xAAAAAAFF) or (ui.ink.panelHover or 0x555555FF))
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),0x707070FF)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),active and 0x151515FF or 0xD0D0D0FF)
  if r.ImGui_Button(ctx,label.."##"..param..t.key,22,CELL_H) and not job and not pending_start then
    if param=="I_SOLO" then r.SetMediaTrackInfo_Value(t.track,param,active and 0 or 2)
    else r.SetMediaTrackInfo_Value(t.track,param,active and 0 or 1) end
    r.TrackList_AdjustWindows(false);r.UpdateArrange()
  end
  r.ImGui_PopStyleColor(ctx,4)
end
local function tool_button(i)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local w=i==9 and 82 or 32
  local clicked=r.ImGui_InvisibleButton(ctx,"##tool"..i,w,CELL_H)
  local hover=r.ImGui_IsItemHovered(ctx)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+CELL_H,tool==i and (ui.ink.selected or 0xD3B86DFF) or hover and (ui.ink.hover or 0xB5BEC8FF) or (ui.ink.button or 0x8F9BA7FF),0)
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+CELL_H,tool==i and 0xFFFFFFFF or 0x11111180,0,0,tool==i and 2.5 or 1)
  if i==9 then centered(dl,x,y,w,CELL_H,"Transition",0x101010FF,0xFFFFFFFF)
  else symbol(dl,x,y,w,CELL_H,i) end
  if hover then r.ImGui_SetTooltip(ctx,i==9 and "Transition" or simple[i]) end
  if clicked then tool=i;transition_start=nil end
end
local function set_pan(t,j,b,v)
  v=clamp(math.floor(v+0.5),-100,100)
  local first,last=j or 1,j or #sections
  for k=first,last do
    local s=sections[k]
    local a,z=ui.range(k,j and b or nil)
    for n=a,z do
      t.pans[k][n]=v;t.panramps[k][n]=0
      local key=s.bars[n].key
      put("pan:"..t.key..":"..s.key..":"..key,v);put("panramp:"..t.key..":"..s.key..":"..key,0)
    end
  end
  pan_dirty[t]=true
end
function ui.paint_pan_transition(t,j,b,k,n)
  local aj,ab,zj,zb=ui.span_bounds(j,b,k,n)
  local id=new_ramp()
  for s=aj,zj do
    for p=(s==aj and ab or 1),(s==zj and zb or #sections[s].bars) do
      t.panramps[s][p]=id
      put("panramp:"..t.key..":"..sections[s].key..":"..sections[s].bars[p].key,id)
    end
  end
  pan_dirty[t]=true;ui.pan_start=nil
end
function ui.pan_transition_cell(t,j,b)
  if not j then return false end
  local a,z=ui.range(j,b)
  for n=a,z do
    if t.panramps[j][n]~=0 then return true end
  end
  return false
end
function ui.pan_label(v)
  return v==0 and "C" or (v<0 and "L" or "R")..math.floor(math.abs(v)+0.5)
end
local function pan_summary(t,j,b)
  local value
  for k=j or 1,j or #sections do
    local a,z=ui.range(k,j and b or nil)
    for n=a,z do
      local p=t.pans[k][n]
      if t.panramps[k][n]~=0 then return nil end
      if value~=nil and value~=p then return nil end
      value=p
    end
  end
  return value
end
local function pan_cell(t,j,b,w,map)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local id="##pan"..t.key..":"..(j or 0)..":"..(b or 0)
  local v=pan_summary(t,j,b)
  local available=has_position(t,perf_index(t)) and t.position_ready~=false
  r.ImGui_InvisibleButton(ctx,id,w,CELL_H)
  local hover=r.ImGui_IsItemHovered(ctx,r.ImGui_HoveredFlags_AllowWhenBlockedByActiveItem())
  local rr,gg,bb=rgb(r.GetTrackColor(t.track))
  local light=rgba(math.floor(rr*.55+110),math.floor(gg*.55+110),math.floor(bb*.55+110),255)
  local dark=rgba(math.floor(rr*.70),math.floor(gg*.70),math.floor(bb*.70),255)
  local transition=ui.pan_transition_cell(t,j,b)
  local split=x+w*((v or 0)+100)/200
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+CELL_H,light)
  if transition and map then
    local first,last=ui.range(j,b)
    local ta,tz=map[j][first].a,map[j][last].b
    for k=first,last do
      local p=map[j][k]
      local xa,xb=x+w*(p.a-ta)/(tz-ta),x+w*(p.b-ta)/(tz-ta)
      local ya=y+CELL_H*(1-(p.g0+100)/200)
      local yb=y+CELL_H*(1-(p.g1+100)/200)
      r.ImGui_DrawList_AddQuadFilled(dl,xa,ya,xb,yb,xb,y+CELL_H,xa,y+CELL_H,dark)
      r.ImGui_DrawList_AddLine(dl,xa,ya,xb,yb,0x111111FF,2)
    end
  else
    r.ImGui_DrawList_AddRectFilled(dl,x,y,split,y+CELL_H,dark)
    r.ImGui_DrawList_AddLine(dl,x+w/2,y+2,x+w/2,y+CELL_H-2,0xFFFFFFA0,1)
    if v~=nil then r.ImGui_DrawList_AddLine(dl,split,y,split,y+CELL_H,0x111111FF,2) end
  end
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+CELL_H,hover and 0xFFFFFFFF or 0x00000060,0,0,hover and 2 or 1)
  local label=not available and "No Pan FX" or v==nil and "Mixed" or v==0 and "C" or (v<0 and "L" or "R")..math.abs(v)
  if transition and available and map then
    local first,last=ui.range(j,b)
    local a=map[j][first].g0;local z=map[j][last].g1
    centered(dl,x,y,w,CELL_H,ui.pan_label(a).." > "..ui.pan_label(z),0x101010FF)
  else centered(dl,x,y,w,CELL_H,label,0x101010FF) end
  if not job and not pending_start then
    if available and hover and r.ImGui_IsMouseClicked(ctx,0) then
      if r.ImGui_IsKeyDown(ctx,r.ImGui_Mod_Alt()) then
        ui.begin_fine(t,j,b,"pan",x,y,w,CELL_H,v or 0)
      elseif ui.pan_transition then
        if j then ui.pan_stroke={t=t,j=j,b=b} else status="Select a section or bar for a pan transition." end
      else pan_drag={id=id} end
    end
    if available and hover and ui.pan_stroke and ui.pan_stroke.t==t and j and r.ImGui_IsMouseDown(ctx,0) then
      ui.pan_stroke.endj=j;ui.pan_stroke.endb=b
    end
    if available and pan_drag and pan_drag.id==id and r.ImGui_IsMouseDown(ctx,0) then
      local mx=r.ImGui_GetMousePos(ctx)
      local p=clamp(math.floor(((mx-x)/w*200-100)+0.5),-100,100)
      if v~=p then set_pan(t,j,b,p) end
    end
    local n=mono_push(true)
    if r.ImGui_BeginPopupContextItem(ctx,id.."menu") then
      if available then
        if r.ImGui_Selectable(ctx,"Center",v==0) then set_pan(t,j,b,0) end
        if r.ImGui_Selectable(ctx,"Hard Left",v==-100) then set_pan(t,j,b,-100) end
        if r.ImGui_Selectable(ctx,"Hard Right",v==100) then set_pan(t,j,b,100) end
        if j and r.ImGui_Selectable(ctx,"Transition",transition) then ui.paint_pan_transition(t,j,b,j,b) end
      else r.ImGui_Text(ctx,"Position slider 11 unavailable") end
      plugin_menu(t,j,b)
      r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,n)
  end
end
-- ALT drag uses relative pointer motion; the enlarged visual is non-modal.
function ui.begin_fine(t,j,b,kind,x,y,w,h,initial)
  local mx,my=r.ImGui_GetMousePos(ctx)
  local start=initial
  if kind=="gain" then
    local a,z=ui.range(j,b)
    local plan=make_perf_plan(t)
    local sum,duration=0,0
    for k=a,z do
      local span=sections[j].bars[k]
      local p=plan[j][k]
      local db=p.mute and -10 or (p.w0+p.w1)/2
      local dt=span.b-span.a
      sum=sum+dt*db;duration=duration+dt
    end
    start=clamp(math.floor((duration>0 and sum/duration or 0)*10+0.5)/10,-10,15)
  end
  ui.fine={t=t,j=j,b=b,kind=kind,x=x+w/2,y=y+h/2,mx=mx,my=my,start=start or 0,value=start or 0}
  if r.ImGui_IsMouseDoubleClicked(ctx,0) then ui.fine.reset=true end
  stroke=nil;pan_drag=nil;ui.pan_stroke=nil;transition_start=nil;ui.pan_start=nil
end
function ui.draw_tweak(t,j,b,dl,x,y,w,h)
  local a,z=ui.range(j,b)
  local v,any,mixed
  for k=a,z do
    local db=ui.level_db(t,j,k)
    if t.dynamics[j][k]~=nil then any=true end
    if v~=nil and v~=db then mixed=true end
    v=db
  end
  local f=ui.fine
  if f and f.kind=="gain" and f.t==t and f.j==j and f.b==b and f.changed then
    v=f.value;mixed=false;any=math.abs(v-levels[ui.nearest_level(v)])>0.00001
  end
  local label
  if any then label=mixed and "±" or string.format("%+.1f",v) end
  if label then
    local tw,th=r.ImGui_CalcTextSize(ctx,label)
    local size=9;local scale=size/r.ImGui_GetFontSize(ctx)
    if r.ImGui_DrawList_AddTextEx and r.ImGui_GetFont then
      r.ImGui_DrawList_AddRectFilled(dl,x+w-tw*scale-4,y+h-th*scale-3,x+w-1,y+h-1,0x20262DE0,2)
      r.ImGui_DrawList_AddTextEx(dl,r.ImGui_GetFont(ctx),size,x+w-tw*scale-2,y+h-th*scale-2,0xFFFFFFFF,label)
    else r.ImGui_DrawList_AddText(dl,x+2,y+h-th,0xFFFFFFFF,label) end
  end
end
function ui.service_fine()
  local f=ui.fine
  if not f then return end
  if job or pending_start or not valid(f.t.track) or r.EnumProjects(-1,"")~=proj then ui.fine=nil;return end
  local mx,my=r.ImGui_GetMousePos(ctx)
  local gain=f.kind=="gain"
  local v=f.reset and (gain and levels[ui.nearest_level(f.start)] or 0) or gain and clamp(math.floor((f.start+(f.my-my)*.1)*10+.5)/10,-10,15) or clamp(math.floor(f.start+(mx-f.mx)*.5+.5),-100,100)
  f.value=v;f.changed=v~=f.start or f.reset
  if not r.ImGui_IsMouseDown(ctx,0) then
    if v~=f.start or f.reset then
      if gain then
        local a,z=ui.range(f.j,f.b)
        for k=a,z do
          local nearest=ui.nearest_level(v)
          f.t.cells[f.j][k]=nearest
          f.t.ramps[f.j][k]=0
          f.t.dynamics[f.j][k]=math.abs(v-levels[nearest])>0.00001 and v or nil
        end
        save_cells(f.t,f.j);dirty[f.t]=true
      else set_pan(f.t,f.j,f.b,v) end
    end
    ui.fine=nil;return
  end
  local x,y=f.x,f.y
  local w,h=gain and 100 or 246,gain and 208 or 82
  -- Keep the overlay inside the main window bounds.
  x=clamp(x-w/2,(ui.fine_wx or 0)+5,math.max((ui.fine_wx or 0)+5,(ui.fine_wx or 0)+(ui.fine_ww or 1000)-w-5))
  y=clamp(y-h/2,(ui.fine_wy or 0)+5,math.max((ui.fine_wy or 0)+5,(ui.fine_wy or 0)+(ui.fine_wh or 500)-h-5))
  -- Use an actual top-level ReaImGui window, not a foreground draw list
  -- (which may refer to a different viewport on desktop/docked setups).
  local flags=r.ImGui_WindowFlags_NoTitleBar() | r.ImGui_WindowFlags_NoResize() |
    r.ImGui_WindowFlags_NoMove() | r.ImGui_WindowFlags_NoCollapse() |
    r.ImGui_WindowFlags_NoSavedSettings() | r.ImGui_WindowFlags_NoDocking() |
    r.ImGui_WindowFlags_NoFocusOnAppearing() | r.ImGui_WindowFlags_NoInputs()
  r.ImGui_SetNextWindowPos(ctx,x,y,r.ImGui_Cond_Always())
  r.ImGui_SetNextWindowSize(ctx,w,h,r.ImGui_Cond_Always())
  r.ImGui_SetNextWindowBgAlpha(ctx,1)
  local visible=r.ImGui_Begin(ctx,"N2N Mix Fine Adjustment##fine",nil,flags)
  if visible then
  local dl=r.ImGui_GetWindowDrawList(ctx)
  x,y=r.ImGui_GetWindowPos(ctx)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,0x232D38FF,6)
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,0xB0C2D8FF,6)
  centered(dl,x,y,w,25,gain and string.format("%+.1f dB",v) or ui.pan_label(v),0xFFFFFFFF)
  if gain then
    local top,bot=y+35,y+h-15
    local cy=top+(15-v)/25*(bot-top)
    r.ImGui_DrawList_AddLine(dl,x+w/2,top,x+w/2,bot,0x0C1118FF,6)
    for _,n in ipairs({15,10,5,0,-5,-10}) do
      local yy=top+(15-n)/25*(bot-top)
      r.ImGui_DrawList_AddLine(dl,x+59,yy,x+66,yy,0xC0C8D0FF,1)
      r.ImGui_DrawList_AddText(dl,x+69,yy-6,0xDDE5EEFF,tostring(n))
    end
    r.ImGui_DrawList_AddRectFilled(dl,x+30,cy-5,x+58,cy+5,0xCFDAE6FF,2)
  else
    local a,z=x+15,x+w-15
    local cx=a+(v+100)/200*(z-a)
    r.ImGui_DrawList_AddLine(dl,a,y+48,z,y+48,0x0C1118FF,6)
    r.ImGui_DrawList_AddLine(dl,x+w/2,y+37,x+w/2,y+59,0xDDE5EEFF,1)
    r.ImGui_DrawList_AddRectFilled(dl,cx-5,y+36,cx+5,y+60,0xCFDAE6FF,2)
  end
  r.ImGui_End(ctx)
  end
end
local function set_parameters_visible()
  show_parameters=not show_parameters
  put("show_parameters",show_parameters and 1 or 0)
  for _,t in ipairs(rows) do
    local f,p=fx_index(t),perf_index(t)
    local list={}
    if f then list[#list+1]={f,0} end
    if p then
      list[#list+1]={p,0}
      if has_position(t,p) then list[#list+1]={p,10} end
    end
    for _,v in ipairs(list) do
      local e=r.GetFXEnvelope(t.track,v[1],v[2],false)
      if e then
        local ok,chunk=r.GetEnvelopeStateChunk(e,"",false)
        if ok then
          chunk=chunk:gsub("([\r\n]VIS%s+)%d+",function(prefix) return prefix..(show_parameters and "1" or "0") end,1)
          r.SetEnvelopeStateChunk(e,chunk,false)
        end
      end
    end
  end
  r.TrackList_AdjustWindows(false);r.UpdateArrange()
end
local function install_visible_position()
  if not pan_scan_pending or not stopped() or job or pending_start then return end
  pan_scan_pending=false
  local missing,ready=0,0
  r.Undo_BeginBlock2(proj)
  for _,t in ipairs(rows) do
    local ok,err=pcall(function()
      if r.GetMediaTrackInfo_Value(t.track,"I_FXEN")==0 or r.GetMediaTrackInfo_Value(t.track,"I_AUTOMODE")>1 or r.GetGlobalAutomationOverride()>1 then error("Enable FX and use Read or Trim/Read first.",0) end
      local f,msg=ensure_position_fx(t)
      if not f then error(msg,0) end
      configure_perf(t)
      apply_pan(t,f)
      apply_row(t)
    end)
    t.position_ready=ok
    if ok then ready=ready+1 else missing=missing+1;ui.report("N2N Mix Pan: "..t.name..": "..tostring(err).."\n") end
  end
  local master_ok,master_err=pcall(ui.apply_estimated_master)
  if not master_ok then ui.report("N2N Mix master fade: "..tostring(master_err).."\n");status=tostring(master_err) end
  r.Undo_EndBlock2(proj,"N2N Mix: initialize track position",-1)
  if missing>0 then
    local msg=string.format("Position ready on %d/%d tracks. Update Performance Dynamics with slider 11; see Report.",ready,#rows)
    ui.report("N2N Mix: "..msg.."\n")
    if not ui.start_rejected then status=msg end
  end
end
local function apply_dirty()
  if ui.layout_waiting then return end
  if (not next(dirty) and not next(pan_dirty) and not master_dirty) or job or r.EnumProjects(-1,"")~=proj or (r.GetPlayStateEx(proj)&4)~=0 then return end
  if r.GetGlobalAutomationOverride()>1 then status="Disable global automation write/bypass before editing.";return end
  ui.enh_invalidate()
  r.Undo_BeginBlock2(proj)
  local ok,e=pcall(function()
    if master_dirty and master then
      ui.apply_estimated_master()
    end
    for t in pairs(pan_dirty) do
      if valid(t.track) and r.GetMediaTrackInfo_Value(t.track,"B_SHOWINMIXER")>0 then
        local f,msg=ensure_position_fx(t)
        if not f then error(msg,0) end
        apply_pan(t,f)
      end
    end
    for t in pairs(dirty) do
      if valid(t.track) and r.GetMediaTrackInfo_Value(t.track,"B_SHOWINMIXER")>0 then
        if fx_index(t) or perf_index(t) or t.timbre_allowed then
          local safe,msg=safe_row(t);if not safe then error(msg) end
          configure_perf(t)
          apply_row(t)
        else
          ui.mirror_prominence(t)
          ui.mirror_mix_points(t,{{0,0,1}},"intensity")
        end
      end
    end
  end)
  r.Undo_EndBlock2(proj,"N2N Mix grid edit",-1)
  dirty={};pan_dirty={};master_dirty=false
  if not ok then note("Grid update stopped: "..tostring(e)) end
end
local function same() r.ImGui_SameLine(ctx) end
local function button(s,fn)
  if r.ImGui_Button(ctx,s) then fn() end
end
mono_push=function(gray)
  local base=gray and (ui.ink.tab or 0xC4C4C4FF) or (ui.ink.utility or 0xEAEAEAFF)
  local colors={
    {r.ImGui_Col_Text(),0x111111FF},
    {r.ImGui_Col_Button(),base},
    {r.ImGui_Col_ButtonHovered(),ui.ink.hover or 0xE0E0E0FF},
    {r.ImGui_Col_ButtonActive(),ui.ink.pressed or 0xABABABFF},
    {r.ImGui_Col_FrameBg(),base},
    {r.ImGui_Col_FrameBgHovered(),ui.ink.hover or 0xE5E5E5FF},
    {r.ImGui_Col_FrameBgActive(),ui.ink.pressed or 0xD4D4D4FF},
    {r.ImGui_Col_PopupBg(),base},
    {r.ImGui_Col_Header(),ui.ink.selected or 0xB8B8B8FF},
    {r.ImGui_Col_HeaderHovered(),ui.ink.hover or 0xD4D4D4FF},
    {r.ImGui_Col_HeaderActive(),ui.ink.pressed or 0xA0A0A0FF},
    {r.ImGui_Col_Border(),0x202020FF},
    {r.ImGui_Col_TextSelectedBg(),0xAAAAAAFF},
  }
  for _,x in ipairs(colors) do r.ImGui_PushStyleColor(ctx,x[1],x[2]) end
  return #colors
end
local function radio(label,value)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local tw,th=r.ImGui_CalcTextSize(ctx,label)
  local clicked=r.ImGui_InvisibleButton(ctx,"##notation"..label,tw+22,CELL_H)
  local cy=y+CELL_H/2
  r.ImGui_DrawList_AddCircleFilled(dl,x+8,cy,7,0xEAEAEAFF)
  r.ImGui_DrawList_AddCircle(dl,x+8,cy,7,0x111111FF,0,1.5)
  if traditional==value then r.ImGui_DrawList_AddCircleFilled(dl,x+8,cy,3.8,0x111111FF) end
  local text_color=r.ImGui_GetStyleColor(ctx,r.ImGui_Col_Text())
  r.ImGui_DrawList_AddText(dl,x+19,y+(CELL_H-th)/2,text_color,label)
  if clicked then traditional=value;put("traditional",value and 1 or 0) end
end
-- The song grid has a frozen track header. Tool palettes are anchored to
-- the visible editing area, not to the full window or the scrolled song.
local function song_palette_x(x,avail,w)
  local left=x+LEFT_W+ALL_W+12
  return left+math.max(0,(x+avail-left-w)/2)
end
local function section_tool_width()
  local w=0
  for _,k in ipairs(intensity_ids) do w=math.max(w,r.ImGui_CalcTextSize(ctx,intens_names[k])+18) end
  return w,w*#intensity_ids+4*(#intensity_ids-1)
end
-- Keep the current volume palette separate from the transport and notation
-- layout, so other editing contexts can provide their own tools later.
local function cell_palette_width()
  local w=0
  for _,i in ipairs(tool_ids) do w=w+(i==9 and 82 or 32) end
  return w+4*(#tool_ids-1)
end
local function draw_cell_palette()
  for k,i in ipairs(tool_ids) do if k>1 then same() end;tool_button(i) end
end
local function notation_width()
  return r.ImGui_CalcTextSize(ctx,"Simple")+r.ImGui_CalcTextSize(ctx,"Traditional")+48
end
-- Transport symbols are drawn with geometry rather than font glyphs so the
-- appearance is consistent on macOS and Windows, even at small font sizes.
function ui.transport_icon(dl,i,x,y,color)
  local function ln(a,b,c,d,w)
    r.ImGui_DrawList_AddLine(dl,x+a,y+b,x+c,y+d,color,w or 1.6)
  end
  local function rect(a,b,c,d)
    r.ImGui_DrawList_AddRectFilled(dl,x+a,y+b,x+c,y+d,color,0.7)
  end
  local function tri(a,b,c,d,e,f)
    r.ImGui_DrawList_AddTriangleFilled(dl,x+a,y+b,x+c,y+d,x+e,y+f,color)
  end
  if i==1 then
    -- Panic / all notes off.
    ln(0,-6,0,1,2);r.ImGui_DrawList_AddCircleFilled(dl,x,y+5,1.3,color)
  elseif i==2 then
    r.ImGui_DrawList_AddCircleFilled(dl,x,y,5.5,color)
  elseif i==3 then
    tri(-4,-6,-4,6,6,0)
  elseif i==4 then
    rect(-5,-5,5,5)
  elseif i==5 then
    rect(-5,-6,-1,6);rect(1,-6,5,6)
  elseif i==6 then
    -- Two arrows in a compact repeat loop.
    ln(-6,0,-6,-4);ln(-6,-4,4,-4)
    ln(1,-7,4,-4);ln(1,-1,4,-4)
    ln(6,0,6,4);ln(6,4,-4,4)
    ln(-1,1,-4,4);ln(-1,7,-4,4)
  elseif i==7 then
    rect(-7,-6,-5,6);tri(4,-6,4,6,-4,0)
  elseif i==8 then
    ln(5,0,-5,0);ln(-5,0,0,-5);ln(-5,0,0,5)
  elseif i==9 then
    ln(-5,0,5,0);ln(5,0,0,-5);ln(5,0,0,5)
  elseif i==10 then
    rect(5,-6,7,6);tri(-4,-6,-4,6,4,0)
  end
end
-- Canonicalize script paths before registering actions or loading modules.
-- Preserve Windows drive/UNC roots and Unix roots; do not treat "." as a module.
function ui.canonical_script_path(path)
    path=path:gsub("\\","/")
    local root,rest=path:match("^(//[^/]+/[^/]+/?)/*(.*)$")
    if not root then root,rest=path:match("^(%a:/)/*(.*)$") end
    if not root then root,rest=path:match("^(/)/*(.*)$") end
    root,rest=root or "",rest or path
    if root~="" and root:sub(-1)~="/" then root=root.."/" end
    local parts={}
    for part in rest:gmatch("[^/]+") do
        if part==".." then
            if #parts>0 and parts[#parts]~=".." then parts[#parts]=nil
            elseif root=="" then parts[#parts+1]=part end
        elseif part~="." then parts[#parts+1]=part end
    end
    return root..table.concat(parts,"/")
end
function ui.raise_window(title)
    local r=reaper
    local hwnd=r.JS_Window_Find and r.JS_Window_Find(title,true)
    if not hwnd and r.JS_Window_FindTop then hwnd=r.JS_Window_FindTop(title,true) end
    if not hwnd then return false end
    if r.JS_Window_IsVisible and not r.JS_Window_IsVisible(hwnd) and r.JS_Window_Show then r.JS_Window_Show(hwnd,"SHOW") end
    if r.JS_Window_SetZOrder then r.JS_Window_SetZOrder(hwnd,"TOP") end
    if r.JS_Window_SetForeground then r.JS_Window_SetForeground(hwnd) end
    if r.JS_Window_SetFocus then r.JS_Window_SetFocus(hwnd) end
    return true
end
function ui.open_numbers2notes()
  local sec="N2N_EDITOR_WINDOWS"
  local hb=tonumber(r.GetExtState(sec,"numbers2notes:heartbeat"))
  if hb and math.abs(r.time_precise()-hb)<3 then
    r.SetExtState(sec,"numbers2notes:focus",tostring(r.time_precise()),false)
    ui.raise_window("Numbers2Notes - Nashville Number Charts for Reaper")
    return
  end
  if ui.raise_window("Numbers2Notes - Nashville Number Charts for Reaper") then return end
  local function search(dir,depth)
    if depth>7 then return end
    local i=0
    while true do
      local name=r.EnumerateFiles(dir,i)
      if not name then break end
      if name:lower()=="numbers2notes.lua" then return dir.."/"..name end
      i=i+1
    end
    i=0
    while true do
      local sub=r.EnumerateSubdirectories(dir,i)
      if not sub then break end
      local path=search(dir.."/"..sub,depth+1)
      if path then return path end
      i=i+1
    end
  end
  local source=ui.canonical_script_path(debug.getinfo(1,"S").source:gsub("^@",""))
  local dir=source:match("^(.*[/])")
  local path
  if dir then
    local candidate=dir.."Notes2Numbers/Numbers2Notes.lua"
    local f=io.open(candidate,"rb")
    if f then f:close();path=candidate end
  end
  path=path or search(r.GetResourcePath().."/Scripts",0)
  if not path then r.MB("Install Numbers2Notes.lua first.","N2N Mix",0);return end
  path=ui.canonical_script_path(path)
  local cmd=r.AddRemoveReaScript(true,0,path,true)
  if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
  else r.MB("Could not launch Numbers2Notes.","N2N Mix",0) end
end
-- REAPER's native all-notes/all-sounds-off action reaches instrument FX
-- and MIDI outputs; StuffMIDIMessage would only inject at a MIDI input.
function ui.panic(report)
  if r.EnumProjects(-1,"")~=proj then return end
  local action=40345
  local old_name,new_name="",""
  if r.SectionFromUniqueID and r.kbd_getTextFromCmd then
    local section=r.SectionFromUniqueID(0)
    if section then
      old_name=r.kbd_getTextFromCmd(40349,section) or ""
      new_name=r.kbd_getTextFromCmd(40345,section) or ""
      local function all_off(name)
        name=name:lower():gsub("%-"," ")
        return name:find("all notes off",1,true) and name:find("all sounds off",1,true)
      end
      -- Prefer the action that explicitly sends both all-notes-off and all-sounds-off.
      if not all_off(new_name) and all_off(old_name) then action=40349 end
    end
  end
  r.Main_OnCommandEx(action,0,proj)
  if r.GetPlayStateEx(proj)==0 then ui.panic_due=r.time_precise()+0.075;ui.panic_action=action end
  if report then
    ui.report(string.format("MIDI Panic: invoked native action %d (%s); previous button action 40349: %s. A second reset is scheduled if transport is stopped.",
      action,action==40345 and new_name or old_name,old_name~="" and old_name or "name unavailable"))
    status="MIDI panic sent."
  end
end
function ui.service_panic()
  if not ui.panic_due or r.time_precise()<ui.panic_due then return end
  ui.panic_due=nil
  if r.EnumProjects(-1,"")==proj and r.GetPlayStateEx(proj)==0 then
    r.Main_OnCommandEx(ui.panic_action or 40345,0,proj)
  end
end
local function transport()
  local repeat_on=r.GetSetRepeat(-1)==1
  local state=r.GetPlayStateEx(proj)
  local recording=(state&4)~=0
  local paused=(state&2)~=0
  local playing=(state&1)~=0 and not paused
  local items={
    {"!",40345},
    {"F9",1013,r.ImGui_Key_F9()},
    {"F10",1007,r.ImGui_Key_F10()},
    {"F11",1016,r.ImGui_Key_F11()},
    {"F12",1008,r.ImGui_Key_F12()},
    {"",nil},
    {"Home",40042,r.ImGui_Key_Home()},
    {"Pg ↓",40172,r.ImGui_Key_PageDown()},
    {"Pg ↑",40173,r.ImGui_Key_PageUp()},
    {"End",40043,r.ImGui_Key_End()},
  }
  local keys_allowed=r.ImGui_IsWindowFocused(ctx) and not r.ImGui_IsAnyItemActive(ctx)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local w,h=26,22
  r.ImGui_BeginGroup(ctx)
  for i,v in ipairs(items) do
    if i>1 then r.ImGui_SameLine(ctx,0,(i==2 or i==7) and 6 or 3) end
    local x,y=r.ImGui_GetCursorScreenPos(ctx)
    local active=(i==2 and recording) or (i==3 and playing) or (i==5 and paused) or (i==6 and repeat_on)
    local accent=i==2 and (ui.ink.record or 0xCF7777FF) or i==3 and (ui.ink.play or 0x9DC6A7FF) or (ui.ink.gold or 0xD3B86DFF)
    local icon=active and accent or (i==2 and 0xBA8585FF or 0xCCCCCCFF)
    if v[1]~="" then
      local tw,th=r.ImGui_CalcTextSize(ctx,v[1])
      r.ImGui_DrawList_AddText(dl,x+(w-tw)/2,y-th-1,0xE0E0E0FF,v[1])
    end
    local click=r.ImGui_InvisibleButton(ctx,"##mixtransport"..i,w,h)
    local hover=r.ImGui_IsItemHovered(ctx)
    local pressed=r.ImGui_IsItemActive(ctx)
    local bg=pressed and 0x4A4A4AFF or hover and 0x393939FF or active and 0x333333FF or 0x252525FF
    r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,bg,4)
    r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,active and accent or 0x515151FF,4,0,1)
    ui.transport_icon(dl,i,x+w/2,y+h/2,icon)
    local key=keys_allowed and v[3] and r.ImGui_IsKeyPressed(ctx,v[3],false)
    if i==1 and keys_allowed then
      key=r.ImGui_IsKeyDown(ctx,r.ImGui_Mod_Shift()) and r.ImGui_IsKeyPressed(ctx,r.ImGui_Key_1(),false)
    end
    if (click or key) and not pending_start then
      if i==6 then r.GetSetRepeat(repeat_on and 0 or 1)
      elseif i==1 then ui.panic(true)
      else
        r.Main_OnCommand(v[2],0)
        if i==4 then ui.panic(false);ui.panic_due=r.time_precise()+0.075 end
      end
    end
  end
  r.ImGui_SameLine(ctx,0,12)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local label="Open Numbers2Notes"
  local bw=r.ImGui_CalcTextSize(ctx,label)+18
  local click=r.ImGui_InvisibleButton(ctx,"##openNumbers2Notes",bw,h)
  local hover=r.ImGui_IsItemHovered(ctx)
  local pressed=r.ImGui_IsItemActive(ctx)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+bw,y+h,pressed and 0x4A4A4AFF or hover and 0x393939FF or 0x252525FF,4)
  r.ImGui_DrawList_AddRect(dl,x,y,x+bw,y+h,0x515151FF,4,0,1)
  centered(dl,x,y,bw,h,label,0xCCCCCCFF)
  if click and not pending_start then ui.open_numbers2notes() end
  r.ImGui_EndGroup(ctx)
end

local function show_target_popup()
  if job or pending_start then return end
  if not stopped() then status="Stop transport before Auto Mix.";return end
  ui.section_hover=nil
  target_popup=not target_popup
end
local function master_options()
  if not target_popup then return end
  r.ImGui_SetNextWindowPos(ctx,ui.target_x+10,ui.target_y+10,r.ImGui_Cond_Always(),0,0)
  r.ImGui_SetNextWindowBgAlpha(ctx,1)
  local chosen,custom_requested
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_WindowBg(),0x000000FF)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xFFFFFFFF)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Border(),0x515151FF)
  local flags=r.ImGui_WindowFlags_AlwaysAutoResize()|r.ImGui_WindowFlags_NoTitleBar()|r.ImGui_WindowFlags_NoSavedSettings()|r.ImGui_WindowFlags_NoMove()|r.ImGui_WindowFlags_NoResize()|r.ImGui_WindowFlags_NoDocking()
  if r.ImGui_Begin(ctx,"Auto Mix Settings##target",nil,flags) then
    r.ImGui_Text(ctx,ui.target_preview_only and "Preview delivery loudness" or "Choose master loudness")
    local n=mono_push(true)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameRounding(),4)
    if not ui.target_preview_only then
      if r.ImGui_Button(ctx,"Use Selected Target",320,30) then chosen={preset,custom} end
      r.ImGui_Text(ctx,string.format("%s  |  %.1f LUFS",presets[preset][1],master_target()))
    end
    if r.ImGui_Button(ctx,"Use Default",320,30) then chosen={DEFAULT_PRESET,last_custom} end
    r.ImGui_Text(ctx,"YouTube / general listening  |  -14 LUFS")
    if r.ImGui_Button(ctx,"Use Last Used Settings",320,30) then chosen={last_preset,last_custom} end
    local previous=last_preset==#presets and last_custom or presets[last_preset][2]
    r.ImGui_Text(ctx,string.format("%s  |  %.1f LUFS",presets[last_preset][1],previous))
    r.ImGui_PopStyleVar(ctx)
    r.ImGui_PopStyleColor(ctx,n)
    r.ImGui_Separator(ctx)
    r.ImGui_Text(ctx,"Other master targets")
    -- Draw text after hit testing so normal and hovered text can differ.
    for i,p in ipairs(presets) do
      local label=i<#presets and string.format("%s  |  %.0f LUFS",p[1],p[2]) or "Custom..."
      local x,y=r.ImGui_GetCursorScreenPos(ctx)
      local w,h=340,22
      local clicked=r.ImGui_InvisibleButton(ctx,"##master_target"..i,w,h)
      local hovered=r.ImGui_IsItemHovered(ctx)
      local dl=r.ImGui_GetWindowDrawList(ctx)
      if hovered then r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,0xD4D4D4FF,3) end
      local _,th=r.ImGui_CalcTextSize(ctx,label)
      r.ImGui_DrawList_AddText(dl,x+6,y+(h-th)/2,hovered and 0x111111FF or 0xFFFFFFFF,label)
      if clicked then
        if i<#presets then chosen={i,last_custom} else custom_requested=true end
      end
    end
    r.ImGui_Separator(ctx)
    r.ImGui_Text(ctx,"Integrated LUFS (LUFS-I)")
    r.ImGui_PushTextWrapPos(ctx,r.ImGui_GetCursorPosX(ctx)+340)
    r.ImGui_TextWrapped(ctx,"Auto Mix measures only the selected Track Squash and Master Squash. Higher settings allow more processing, not a louder delivery target.")
    r.ImGui_PopTextWrapPos(ctx)
    n=mono_push(true)
    local avail=r.ImGui_GetContentRegionAvail(ctx)
    r.ImGui_SetCursorPosX(ctx,r.ImGui_GetCursorPosX(ctx)+math.max(0,(avail-100)/2))
    local cancel=r.ImGui_Button(ctx,"Cancel",100,26)
    r.ImGui_PopStyleColor(ctx,n)
    if chosen or custom_requested or cancel then target_popup=false end
    r.ImGui_End(ctx)
  end
  r.ImGui_PopStyleColor(ctx,3)
  if custom_requested then
    local ok,s=r.GetUserInputs("Custom Master Loudness",1,"Target LUFS-I (-35 to -8):",tostring(last_custom))
    if ok then
      local v=tonumber(s)
      if v and v>=-35 and v<=-8 then chosen={#presets,v}
      else r.MB("Enter a numeric LUFS target between -35 and -8.","Custom Master Loudness",0);target_popup=true end
    else target_popup=true end
  end
  if chosen then
    preset,custom=chosen[1],chosen[2]
    if ui.target_preview_only then
      ui.enh_invalidate()
      put("preview_preset",preset);put("preview_custom",custom)
    else request_start() end
    ui.target_preview_only=false
  elseif not target_popup then ui.target_preview_only=false end
end
-- Read-only nominal target display. Measurements and base corrections are
-- section-level, not per-bar measurements, and are labelled accordingly.
local function target_cell(t,j,b,w,plan,bus_offset)
  local s=sections[j]
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  r.ImGui_Dummy(ctx,w,TARGET_H)
  local rr,gg,bb=rgb(r.GetTrackColor(t.track))
  local color=rgba(math.floor(rr*.55+110),math.floor(gg*.55+110),math.floor(bb*.55+110),255)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+TARGET_H,color,0)
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+TARGET_H,0x00000050)
  local energy,duration=0,0
  local first,last=ui.range(j,b)
  for k=first,last do
    local p=plan[j][k]
    local dt=(s.bars[k].b-s.bars[k].a)/16
    for i=1,16 do
      local u=(i-0.5)/16
      if not p.mute then energy=energy+dt*10^((p.want(u)+bus_offset)/10) end
      duration=duration+dt
    end
  end
  local label=energy>0 and duration>0 and string.format("%.1f",t.target+10*math.log(energy/duration,10)) or "Mute"
  local base=t.base[j]
  local gain=base and string.format("G%+.1f",base) or "G—"
  local line=label.." / "..gain
  local tw,th=r.ImGui_CalcTextSize(ctx,line)
  local native_size=r.ImGui_GetFontSize(ctx)
  local size=math.min(10,native_size*math.max(1,w-4)/math.max(1,tw))
  if r.ImGui_DrawList_AddTextEx and r.ImGui_GetFont then
    local scale=size/native_size
    r.ImGui_DrawList_AddTextEx(dl,r.ImGui_GetFont(ctx),size,x+(w-tw*scale)/2,y+(TARGET_H-th*scale)/2,0x101010FF,line)
  else centered(dl,x,y,w,TARGET_H,line,0x101010FF) end
end
local function target_section_cell(c,contour)
  local s=sections[c.j]
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  r.ImGui_Dummy(ctx,c.w,CELL_H)
  local energy,duration=0,0
  local first,last=ui.range(c.j,c.b)
  for k=first,last do
    local d=contour[c.j][k]
    local dt=(d.b-d.a)/16
    for i=1,16 do
      local f=d.f0+(d.f1-d.f0)*(i-0.5)/16
      if f>0 then energy=energy+dt*10^(section_db(f)/10) end
      duration=duration+dt
    end
  end
  local label=energy>0 and duration>0 and string.format("%+.1f dB",10*math.log(energy/duration,10)) or "Silent"
  draw_section_tile(dl,x,y,c.w,CELL_H,0,0,label,false,false)
end
local function alert_window()
  if alert_text=="" or r.time_precise()>=alert_until then return end
  local flags=r.ImGui_WindowFlags_NoTitleBar() | r.ImGui_WindowFlags_NoResize() |
    r.ImGui_WindowFlags_NoCollapse() | r.ImGui_WindowFlags_NoSavedSettings() |
    r.ImGui_WindowFlags_NoDocking()
  r.ImGui_SetNextWindowPos(ctx,alert_x or 300,alert_y or 200,r.ImGui_Cond_Always(),0.5,0.5)
  r.ImGui_SetNextWindowSize(ctx,280,68,r.ImGui_Cond_Always())
  r.ImGui_SetNextWindowBgAlpha(ctx,1)
  r.ImGui_SetNextWindowFocus(ctx)
  local visible=r.ImGui_Begin(ctx,"N2N Mix Processing##notice",nil,flags)
  if visible then
    local dl=r.ImGui_GetWindowDrawList(ctx)
    local x,y=r.ImGui_GetCursorScreenPos(ctx)
    local w,h=r.ImGui_GetContentRegionAvail(ctx)
    centered(dl,x,y,w,h,alert_text,r.ImGui_GetStyleColor(ctx,r.ImGui_Col_Text()))
    r.ImGui_End(ctx)
  end
end
-- One composed panel. All controls share the same baselines, dimensions and
-- color palette; invisible hit targets are drawn like the existing transport.
function ui.squash_button(id,label,x,y,w,h,selected,accent)
  r.ImGui_SetCursorScreenPos(ctx,x,y)
  local clicked=r.ImGui_InvisibleButton(ctx,"##"..id,w,h)
  local hovered=r.ImGui_IsItemHovered(ctx)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local fill=selected and (accent or (ui.ink.selected or 0xD3B86DFF)) or hovered and (ui.ink.panelHover or 0x3B4149FF) or (ui.ink.panel or 0x282E35FF)
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,fill,5)
  if not selected then r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,0x414952FF,5,0,1) end
  centered(dl,x,y,w,h,label,selected and (ui.ink.panel or 0x171C22FF) or 0xE5E9EEFF)
  return clicked,hovered
end
function ui.enh_controls()
  local mix=clamp(math.floor(num("enh:mix",0)),0,4)
  local mm=clamp(math.floor(num("enh:mastermode",0)),0,4)
  local x,y=r.ImGui_GetCursorScreenPos(ctx)
  local w=r.ImGui_GetContentRegionAvail(ctx)
  local dl=r.ImGui_GetWindowDrawList(ctx)
  local pad=12
  local labelw=126
  local h=27
  local gap=4
  local sx=x+pad+labelw
  local buttonw=math.min(91,math.floor((w-labelw-330)/5))
  buttonw=math.max(62,buttonw)
  local endx=sx+5*buttonw+4*gap
  local infox=endx+20
  local cardh=102
  r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+cardh,(ui.ink.panel or 0x171C22FF),8)
  r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+cardh,0x363E47FF,8,0,1)
  local function draw_label(text,yy)
    local _,th=r.ImGui_CalcTextSize(ctx,text)
    r.ImGui_DrawList_AddText(dl,x+pad,yy+(h-th)/2,0xF1F3F5FF,text)
  end
  for row=1,2 do
    local yy=y+pad+(row-1)*(h+7)
    draw_label(row==1 and "Track Squash" or "Master Squash",yy)
    for m=0,4 do
      local selected=(row==1 and mix or mm)==m
      local click,hover=ui.squash_button("squash_"..row.."_"..m,ui.mix_modes[m+1],sx+m*(buttonw+gap),yy,buttonw,h,selected,(ui.ink.selected or 0xD3B86DFF))
      if hover then r.ImGui_SetTooltip(ctx,ui.mix_descriptions[m+1]) end
      if click then
        if row==1 then ui.apply_enh_modes(m,mm) else ui.apply_enh_modes(mix,m) end
      end
    end
  end
  r.ImGui_DrawList_AddLine(dl,infox-10,y+12,infox-10,y+76,0x363E47FF,1)
  local measured=ui.enh_ready()
  local result=measured and ui.unpack_enh(get("enh:measured",""),5)
  local warning=result and result[5]~=1
  local state=warning and "MEASURED / CHECK LEVELS" or measured and "MEASURED MIX" or "ESTIMATED PREVIEW"
  r.ImGui_DrawList_AddText(dl,infox,y+13,measured and not warning and (ui.ink.play or 0x9ED2A9FF) or (ui.ink.gold or 0xD3B86DFF),state)
  local bx=x+w-pad-126
  local targetclick,targethover=ui.squash_button("squash_delivery",string.format("%s  /  %.1f LUFS",presets[preset][1],master_target()),infox,y+31,math.max(180,math.min(250,bx-infox-10)),24,false)
  if targethover then r.ImGui_SetTooltip(ctx,"Choose delivery loudness for preview (no offline render).") end
  if targetclick then
    ui.target_x,ui.target_y=infox,y+56
    ui.target_preview_only=true
    show_target_popup()
  end
  local info=result and string.format("Actual %.2f LUFS | %.2f dBFS",result[1],result[2]) or "Auto Mix measures your choices."
  r.ImGui_DrawList_AddText(dl,infox,y+59,0xAAB4C0FF,info)
  if bx>infox+190 then
    local c=ui.squash_button("squash_advanced",ui.enh_open and "Hide settings" or "Advanced",bx,y+12,126,h,false)
    if c then ui.enh_open=not ui.enh_open end
    local c2=ui.squash_button("squash_original","Original mix",bx,y+46,126,h,false)
    if c2 then ui.apply_enh_modes(0,0) end
  end
  r.ImGui_DrawList_AddText(dl,x+pad,y+82,0xAAB4C0FF,"Higher settings allow more squash, not a louder finished song.")
  r.ImGui_SetCursorScreenPos(ctx,x,y+cardh+4)
  r.ImGui_Dummy(ctx,1,1)
  if ui.enh_open then
    local function custom_controls(prefix,label)
      r.ImGui_AlignTextToFramePadding(ctx);r.ImGui_Text(ctx,label)
      local startx=r.ImGui_GetCursorPosX(ctx)
      for i,v in ipairs({{"Saturation","s"},{"Clipping","c"},{"Limiting","l"}}) do
        r.ImGui_SameLine(ctx,startx+150+(i-1)*225)
        r.ImGui_SetNextItemWidth(ctx,100)
        local changed,n=r.ImGui_SliderDouble(ctx,v[1].."##"..prefix..v[2],num(prefix..":"..v[2],100),0,200,"%.0f%%")
        if changed then put(prefix..":"..v[2],n);ui.enh_invalidate() end
      end
      r.ImGui_SameLine(ctx,startx+825)
      if r.ImGui_Button(ctx,"Reset##"..prefix,78,0) then
        for _,k in ipairs({"s","c","l"}) do put(prefix..":"..k,100) end
        ui.enh_invalidate()
      end
    end
    local n=mono_push(true)
    custom_controls("enh:custom","Track Custom")
    custom_controls("enh:mastercustom","Master Custom")
    -- A track override is an allowance, not a forced effect. Global Off always wins.
    if #rows>0 then
      r.ImGui_Separator(ctx)
      if r.ImGui_Button(ctx,ui.track_enh_open and "Hide Track Overrides" or "Track Overrides") then
        ui.track_enh_open=not ui.track_enh_open
      end
      if ui.track_enh_open then
        local t
        for _,row in ipairs(rows) do if row.key==ui.track_enh_key then t=row;break end end
        t=t or rows[1];ui.track_enh_key=t.key
        r.ImGui_Text(ctx,"Track");r.ImGui_SameLine(ctx)
        r.ImGui_SetNextItemWidth(ctx,235)
        if r.ImGui_BeginCombo(ctx,"##enh_track",t.name) then
          for _,row in ipairs(rows) do
            if r.ImGui_Selectable(ctx,row.name.."##enh_track_"..row.key,row.key==t.key) then
              t=row;ui.track_enh_key=row.key
            end
          end
          r.ImGui_EndCombo(ctx)
        end
        r.ImGui_SameLine(ctx);r.ImGui_Text(ctx,"Allowance");r.ImGui_SameLine(ctx)
        local key="enh:track:"..t.key
        local mode=clamp(math.floor(num(key,-1)),-1,4)
        r.ImGui_SetNextItemWidth(ctx,130)
        if r.ImGui_BeginCombo(ctx,"##enh_track_policy",mode<0 and "Global" or ui.mix_modes[mode+1]) then
          for m=-1,4 do
            if r.ImGui_Selectable(ctx,m<0 and "Global" or ui.mix_modes[m+1],mode==m) then
              put(key,m);mode=m;ui.enh_invalidate()
            end
          end
          r.ImGui_EndCombo(ctx)
        end
        r.ImGui_SameLine(ctx);r.ImGui_Text(ctx,roles[t.role] or "Unclassified")
        if mode==4 then
          local prefix="enh:trackcustom:"..t.key
          r.ImGui_Text(ctx,"Track Custom (100% = Mid)")
          for _,v in ipairs({{"S","s"},{"C","c"},{"L","l"}}) do
            r.ImGui_SameLine(ctx);r.ImGui_SetNextItemWidth(ctx,105)
            local changed,x=r.ImGui_SliderDouble(ctx,v[1].."##"..prefix..v[2],num(prefix..":"..v[2],100),0,200,"%.0f%%")
            if changed then put(prefix..":"..v[2],x);ui.enh_invalidate() end
          end
          r.ImGui_SameLine(ctx)
          if r.ImGui_Button(ctx,"Reset##"..prefix) then
            for _,k in ipairs({"s","c","l"}) do put(prefix..":"..k,100) end
            ui.enh_invalidate()
          end
        end
        r.ImGui_TextWrapped(ctx,"Overrides are previewed immediately. Track Squash Off bypasses them all.")
      end
    end
    r.ImGui_SetNextItemWidth(ctx,130)
    local changed,x=r.ImGui_SliderDouble(ctx,"Master sample-peak ceiling (dBFS)##enh",num("enh:ceiling",-2),-3,-0.5,"%.1f")
    if changed then
      put("enh:ceiling",x)
      ui.enh_invalidate()
    end
    r.ImGui_TextWrapped(ctx,"100% = Mid. Changes are estimated until Auto Mix. Master and track settings share the selected delivery target.")
    r.ImGui_PopStyleColor(ctx,n)
  end
end
local function draw()
  local state=r.GetPlayStateEx(proj)
  ui.play_pos=not job and (state&5)~=0 and r.GetPlayPositionEx(proj) or nil
  r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_Alpha(),1)
  r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FramePadding(),4,3)
  r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),4,3)
  r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_CellPadding(),3,2)
  local bg=r.ImGui_GetStyleColor(ctx,r.ImGui_Col_WindowBg()) | 0xff
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_WindowBg(),bg)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),bg)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_TitleBg(),0x080808FF)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_TitleBgActive(),0x666666FF)
  r.ImGui_PushStyleColor(ctx,r.ImGui_Col_TitleBgCollapsed(),0x080808FF)
  if ui_font then
    -- Probe PushFont itself: CreateFont can accept a numeric flags argument
    -- in 0.10, so successful font creation does not identify the API version.
    if font_new_api==nil then
      local ok=pcall(r.ImGui_PushFont,ctx,ui_font,UI_SIZE)
      font_new_api=ok
      if not ok then r.ImGui_PushFont(ctx,ui_font) end
    elseif font_new_api then
      r.ImGui_PushFont(ctx,ui_font,UI_SIZE)
    else
      r.ImGui_PushFont(ctx,ui_font)
    end
  end
  -- Reserve enough width for both centered palettes and the far-right
  -- notation selector, even if a previously saved window was narrower.
  LEFT_W=ui.header_width()
  local _,section_w=section_tool_width()
  local transport_w=10*26+7*3+2*6+12+r.ImGui_CalcTextSize(ctx,"Open Numbers2Notes")+18
  local min_w=math.max(LEFT_W,300)+ALL_W+12+math.max(section_w,cell_palette_width()+2*(notation_width()+8))+28
  -- Keep the added launcher clear of the centered tool palette even when
  -- the Role and Timbre columns are collapsed.
  min_w=math.max(min_w,2*transport_w+cell_palette_width()-LEFT_W-ALL_W+52,1120)
  r.ImGui_SetNextWindowSizeConstraints(ctx,min_w,300,100000,100000)
  r.ImGui_SetNextWindowSize(ctx,math.max(1300,min_w),480,r.ImGui_Cond_FirstUseEver())
  r.ImGui_SetNextWindowBgAlpha(ctx,1)
  local focus=r.GetExtState("N2N_EDITOR_WINDOWS","n2nmix:focus")
  if focus~="" then
    r.DeleteExtState("N2N_EDITOR_WINDOWS","n2nmix:focus",false)
    r.ImGui_SetNextWindowFocus(ctx)
    ui.raise_window("N2N Mix")
  end
  local visible,open=r.ImGui_Begin(ctx,"N2N Mix",true)
  if visible and ui.layout_waiting and not job then
    r.ImGui_TextWrapped(ctx,status)
    r.ImGui_TextWrapped(ctx,"Mixer tracks (read-only). Editing resumes when playback is stopped and the song regions are ready.")
    r.ImGui_Separator(ctx)
    for _,name in ipairs(ui.waitingTracks) do r.ImGui_Text(ctx,name) end
    if #ui.waitingTracks==0 then r.ImGui_Text(ctx,"No tracks are visible in the REAPER mixer.") end
    r.ImGui_End(ctx)
  elseif visible then
    local wx,wy=r.ImGui_GetWindowPos(ctx)
    local ww,wh=r.ImGui_GetWindowSize(ctx)
    ui.fine_wx,ui.fine_wy,ui.fine_ww,ui.fine_wh=wx,wy,ww,wh
    alert_x,alert_y=wx+ww/2,wy+wh/2
    local hx,hy=r.ImGui_GetCursorScreenPos(ctx)
    local hw=r.ImGui_GetContentRegionAvail(ctx)
    local dl=r.ImGui_GetWindowDrawList(ctx)
    local bh=30
    r.ImGui_DrawList_AddRectFilled(dl,hx,hy,hx+hw,hy+bh+12,(ui.ink.panel or 0x171C22FF),7)
    r.ImGui_DrawList_AddRect(dl,hx,hy,hx+hw,hy+bh+12,0x363E47FF,7,0,1)
    ui.target_x,ui.target_y=hx+6,hy+6
    local action=job and "Cancel" or pending_start and "Preparing..." or "Auto Mix"
    if ui.squash_button("mix_action",action,hx+6,hy+6,110,bh,true,(ui.ink.selected or 0xD3B86DFF)) then
      if job then finish("Cancelled. Undo to revert partial changes.") elseif not pending_start then ui.target_preview_only=false;show_target_popup() end
    end
    local textx=hx+130
    if not job then
      if ui.squash_button("mix_lanes",show_parameters and "Hide Envelopes" or "Show Envelopes",hx+124,hy+6,150,bh,false) then set_parameters_visible() end
      textx=hx+286
    end
    -- Clip long status messages to the fixed header. Full text remains available
    -- in the hover tooltip and project report, without shifting any controls.
    r.ImGui_SetCursorScreenPos(ctx,textx,hy+6)
    r.ImGui_InvisibleButton(ctx,"##mix_status",math.max(1,hx+hw-12-textx),bh)
    if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,status) end
    r.ImGui_DrawList_PushClipRect(dl,textx,hy+6,hx+hw-12,hy+6+bh,true)
    local single_line=(status:gsub("[\r\n]"," "))
    local _,th=r.ImGui_CalcTextSize(ctx,single_line)
    r.ImGui_DrawList_AddText(dl,textx,hy+6+(bh-th)/2,0xC9D1DBFF,single_line)
    r.ImGui_DrawList_PopClipRect(dl)
    r.ImGui_SetCursorScreenPos(ctx,hx,hy+bh+15)
    r.ImGui_Dummy(ctx,1,1)
    if not job and not pending_start then ui.enh_controls() end
    if job then
      local d,n=poll()
      r.ImGui_ProgressBar(ctx,n>0 and d/n or 0,-1,0,n>0 and string.format("Stage %d/%d | %d/%d reports",job.index,#job.queue,d,n) or string.format("Stage %d/%d | Native render statistics",job.index,#job.queue))
    else
      local section_w,palette_w=section_tool_width()
      local start_x=r.ImGui_GetCursorPosX(ctx)
      local avail=r.ImGui_GetContentRegionAvail(ctx)
      -- Mode buttons occupy the fixed left portion; future modes can sit beside Levels.
      local mc=mono_push(true)
      r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameRounding(),4)
      local function mode_button(label,mode,w)
        local selected=edit_mode==mode
        if selected then r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),(ui.ink.selected or 0xD3B86DFF)) end
        if r.ImGui_Button(ctx,label.."##editmode",w,CELL_H) then ui.select_mode(mode) end
        if selected then r.ImGui_PopStyleColor(ctx) end
      end
      mode_button("Levels","levels",84)
      same();mode_button("Pan","pan",84)
      same();mode_button("Target Luffs","targets",104)
      same();mode_button("Report","report",84)

      r.ImGui_PopStyleVar(ctx)
      r.ImGui_PopStyleColor(ctx,mc)
      if edit_mode=="pan" then
        local legend="Position (%)   |   L100           C           R100"
        r.ImGui_SameLine(ctx,song_palette_x(start_x,avail,r.ImGui_CalcTextSize(ctx,legend)))
        r.ImGui_AlignTextToFramePadding(ctx);r.ImGui_Text(ctx,legend)
      elseif edit_mode=="targets" then
        local legend="Target LUFS  |  M: measured section LUFS  |  G: base gain correction (dB)"
        r.ImGui_SameLine(ctx,song_palette_x(start_x,avail,r.ImGui_CalcTextSize(ctx,legend)))
        r.ImGui_AlignTextToFramePadding(ctx);r.ImGui_Text(ctx,legend)
      elseif edit_mode=="levels" then
      r.ImGui_SameLine(ctx,song_palette_x(start_x,avail,palette_w))
      for i,k in ipairs(intensity_ids) do
        if i>1 then same() end
        local dl=r.ImGui_GetWindowDrawList(ctx)
        local x,y=r.ImGui_GetCursorScreenPos(ctx)
        local clicked=r.ImGui_InvisibleButton(ctx,"##paintint"..k,section_w,CELL_H)
        local hover=r.ImGui_IsItemHovered(ctx)
        local f0=k==5 and 0 or section_fill[k]
        local f1=k==5 and 1 or f0
        draw_section_tile(dl,x,y,section_w,CELL_H,f0,f1,intens_names[k],k==intensity_tool,hover)
        if clicked then intensity_tool=k end
      end
      end
    end
    r.ImGui_Separator(ctx)
    -- Dedicated clearance for the floating -2 / -1 / Play strip.
    if not job and edit_mode~="report" then r.ImGui_Dummy(ctx,0,38) end
    if edit_mode=="report" and not job then
      local flags=r.ImGui_TableFlags_ScrollY() | r.ImGui_TableFlags_SizingStretchProp()
      if r.ImGui_BeginTable(ctx,"##mixreport",1,flags,0,-(CELL_H+29)) then
        r.ImGui_TableSetupColumn(ctx,"Report")
        r.ImGui_TableNextRow(ctx);r.ImGui_TableSetColumnIndex(ctx,0)
        r.ImGui_TextWrapped(ctx,"N2N Mix Report | Saved with the project")
        local outcome=get("run_outcome","")
        if outcome~="" then r.ImGui_TextWrapped(ctx,"Last accepted run: "..outcome..". Measurements reflect the time of that run; reanalyze after changing source audio.") end
        r.ImGui_Separator(ctx)
        if #log==0 then r.ImGui_TextWrapped(ctx,"No report yet. Run Auto Mix to generate one.") end
        for _,entry in ipairs(log) do
          r.ImGui_TableNextRow(ctx);r.ImGui_TableSetColumnIndex(ctx,0)
          r.ImGui_TextWrapped(ctx,entry)
        end
        r.ImGui_EndTable(ctx)
      end
    elseif #sections>0 then
      local cols,total={},0
      for j,s in ipairs(sections) do
        if expanded[s.key] then
          for _,m in ipairs(s.measures) do
            for b=m.first,(m.open and m.last or m.first) do
              local w=b==1 and math.max(110,r.ImGui_CalcTextSize(ctx,s.name)+48) or (m.open and 76 or 70)
              cols[#cols+1]={j=j,b=b,w=w};total=total+w+GAP
            end
          end
        else
          local w=math.max(94,r.ImGui_CalcTextSize(ctx,s.name)+24)
          cols[#cols+1]={j=j,w=w};total=total+w+GAP
        end
      end
      display_cols=cols
      local flags=r.ImGui_TableFlags_ScrollX() | r.ImGui_TableFlags_ScrollY() | r.ImGui_TableFlags_SizingFixedFit()
      -- Freeze both the track information and whole-row control. The song
      -- strip remains one scrollable column to avoid ImGui's column limit.
      local role_open,timbre_open=ui.role,ui.timbre
      if r.ImGui_BeginTable(ctx,"##mixgrid_v2",3,flags,0,job and 0 or -(CELL_H+29),LEFT_W+ALL_W+total+38) then
        r.ImGui_TableSetupColumn(ctx,"Track",r.ImGui_TableColumnFlags_WidthFixed(),LEFT_W)
        r.ImGui_TableSetupColumn(ctx,"All",r.ImGui_TableColumnFlags_WidthFixed(),ALL_W)
        r.ImGui_TableSetupColumn(ctx,"Song",r.ImGui_TableColumnFlags_WidthFixed(),total+8)
        r.ImGui_TableSetupScrollFreeze(ctx,2,2)
        local function across(fn)
          for i,c in ipairs(cols) do
            if i>1 then r.ImGui_SameLine(ctx,0,GAP) end
            fn(c,i)
          end
        end
        r.ImGui_TableNextRow(ctx,0,CELL_H)
        r.ImGui_TableSetColumnIndex(ctx,0)
        local dl=r.ImGui_GetWindowDrawList(ctx)
        local hx,hy=r.ImGui_GetCursorScreenPos(ctx)
        r.ImGui_Dummy(ctx,236,CELL_H)
        r.ImGui_DrawList_AddText(dl,hx+5,hy+(CELL_H-UI_SIZE)/2,r.ImGui_GetStyleColor(ctx,r.ImGui_Col_Text()),"Track")
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),ui.ink.panel or 0x303030FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),ui.ink.panelHover or 0x505050FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),0x707070FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xD0D0D0FF)
        r.ImGui_SameLine(ctx,0,GAP)
        if r.ImGui_Button(ctx,role_open and "Role −" or "R+##role",role_open and 150 or 32,CELL_H) then ui.role=not role_open;put("show_role",ui.role and 1 or 0) end
        r.ImGui_SameLine(ctx,0,GAP)
        if r.ImGui_Button(ctx,timbre_open and "Timbre −" or "T+##timbre",timbre_open and 150 or 32,CELL_H) then ui.timbre=not timbre_open;put("show_timbre",ui.timbre and 1 or 0) end
        r.ImGui_PopStyleColor(ctx,4)
        r.ImGui_TableSetColumnIndex(ctx,1)
        do
          local dl=r.ImGui_GetWindowDrawList(ctx)
          local x,y=r.ImGui_GetCursorScreenPos(ctx)
          r.ImGui_Dummy(ctx,ALL_W,CELL_H)
          centered(dl,x,y,ALL_W,CELL_H,edit_mode=="targets" and not job and "Base LUFS" or "All",r.ImGui_GetStyleColor(ctx,r.ImGui_Col_Text()))
        end
        r.ImGui_TableSetColumnIndex(ctx,2);across(color_header)
        r.ImGui_TableNextRow(ctx,0,CELL_H)
        local targets=edit_mode=="targets" and not job
        local pan_mode=edit_mode=="pan" and not job
        r.ImGui_TableSetColumnIndex(ctx,0);r.ImGui_AlignTextToFramePadding(ctx);r.ImGui_Text(ctx,targets and "Section offset (dB)" or pan_mode and "Position (L / R)" or "Section intensity")
        local contour=intensity_contour()
        local bus_offsets={}
        if targets then for j,s in ipairs(sections) do bus_offsets[j]=section_intensity(s,j) end end
        r.ImGui_TableSetColumnIndex(ctx,1)
        if targets or pan_mode then r.ImGui_Dummy(ctx,ALL_W,CELL_H) else all_intensity_cell() end
        r.ImGui_TableSetColumnIndex(ctx,2)
        if targets then across(function(c) target_section_cell(c,contour) end)
        elseif pan_mode then across(function(c) r.ImGui_Dummy(ctx,c.w,CELL_H) end)
        else across(function(c,ci) intensity_cell(c,contour,ci) end) end
        for ri,t in ipairs(rows) do
          r.ImGui_TableNextRow(ctx,0,targets and TARGET_H or CELL_H)
          r.ImGui_TableSetColumnIndex(ctx,0)
          track_header(t)
          ui.track_switch(t,"S","I_SOLO");ui.track_switch(t,"A","I_RECARM");ui.track_switch(t,"M","B_MUTE")
          r.ImGui_SameLine(ctx,0,GAP)
          if role_open then
          local role_colors=mono_push(true)
          r.ImGui_SetNextItemWidth(ctx,150)
          if r.ImGui_BeginCombo(ctx,"##role"..t.key,roles[t.role]) then
            for i,name in ipairs(roles) do
              if r.ImGui_Selectable(ctx,name,i==t.role) and not job then
                local old=t.target;t.role=i;t.target=defaults[i];put("role:"..t.key,i);put("target:"..t.key,t.target)
                t.timbre_allowed=i~=10 and i~=12
                for j,base in pairs(t.base) do t.base[j]=clamp(base+t.target-old,-30,24);put("base:"..t.key..":"..sections[j].key,t.base[j]) end
                dirty[t]=true
              end
            end
            r.ImGui_EndCombo(ctx)
          end
          r.ImGui_PopStyleColor(ctx,role_colors)
          else r.ImGui_Dummy(ctx,32,CELL_H) end
          r.ImGui_SameLine(ctx,0,GAP)
          if timbre_open then
          local tint=mono_push(true)
          r.ImGui_SetNextItemWidth(ctx,150)
          if r.ImGui_BeginCombo(ctx,"##timbre"..t.key,timbres[t.model+2] or "None") then
            for k,name in ipairs(timbres) do
              if r.ImGui_Selectable(ctx,name,t.model==k-2) and not job then
                if not stopped() then status="Stop playback before changing timbre."
                elseif k>1 and not t.timbre_allowed then status="Timbre processing is for source tracks, not busses or effects."
                else
                  t.model=k-2
                  local saved=r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N_PERF_MODEL",tostring(t.model),true)
                  if saved then
                    dirty[t]=true;status=t.name..": "..name..". Run Auto Mix to recalibrate loudness."
                  else
                    status="Could not save timbre for "..t.name
                  end
                end
              end
            end
            r.ImGui_EndCombo(ctx)
          end
          r.ImGui_PopStyleColor(ctx,tint)
          else r.ImGui_Dummy(ctx,32,CELL_H) end
          r.ImGui_TableSetColumnIndex(ctx,1)
          if targets then
            r.ImGui_SetNextItemWidth(ctx,ALL_W)
            local tc=mono_push(false)
            local ch,v=r.ImGui_InputDouble(ctx,"##target"..t.key,t.target,0,0,"%.1f")
            r.ImGui_PopStyleColor(ctx,tc)
            if ch then
              local old=t.target;t.target=clamp(v,-60,-8);put("target:"..t.key,t.target)
              for j,base in pairs(t.base) do t.base[j]=clamp(base+t.target-old,-30,24);put("base:"..t.key..":"..sections[j].key,t.base[j]) end
              dirty[t]=true
            end
            r.ImGui_TableSetColumnIndex(ctx,2)
            local plan=make_perf_plan(t)
            across(function(c) target_cell(t,c.j,c.b,c.w,plan,t.depth>0 and bus_offsets[c.j] or 0) end)
          elseif pan_mode then
            local _,map=ui.pan_contour(t)
            pan_cell(t,nil,nil,ALL_W,map)
            r.ImGui_TableSetColumnIndex(ctx,2)
            across(function(c) pan_cell(t,c.j,c.b,c.w,map) end)
          else
            row_level_cell(t)
            r.ImGui_TableSetColumnIndex(ctx,2)
            local fills=transition_fills(t)
            across(function(c,ci) cell(t,c.j,c.b,c.w,fills,ri,ci) end)
          end
        end
        r.ImGui_EndTable(ctx)
      end
    end
    if not job then
      r.ImGui_Separator(ctx)
      -- Space above the transport for the same floating shortcut labels
      -- as Numbers2Notes. All three footer groups share one horizontal row.
      r.ImGui_Dummy(ctx,0,13)
      local x=r.ImGui_GetCursorPosX(ctx);local avail=r.ImGui_GetContentRegionAvail(ctx)
      transport()
      if edit_mode=="levels" then
        r.ImGui_SameLine(ctx,song_palette_x(x,avail,cell_palette_width()))
        draw_cell_palette()
        r.ImGui_SameLine(ctx,x+avail-notation_width())
        radio("Simple",false);same();radio("Traditional",true)
      elseif edit_mode=="pan" then
        r.ImGui_SameLine(ctx,song_palette_x(x,avail,180))
        local n=mono_push(true)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),not ui.pan_transition and (ui.ink.selected or 0xD3B86DFF) or 0xC4C4C4FF)
        if r.ImGui_Button(ctx,"Position",86,CELL_H) then ui.pan_transition=false;ui.pan_start=nil end
        r.ImGui_PopStyleColor(ctx);same()
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),ui.pan_transition and (ui.ink.selected or 0xD3B86DFF) or 0xC4C4C4FF)
        if r.ImGui_Button(ctx,"Transition",90,CELL_H) then ui.pan_transition=true;ui.pan_start=nil end
        r.ImGui_PopStyleColor(ctx);r.ImGui_PopStyleColor(ctx,n)
      end
    end
    r.ImGui_End(ctx)
  end
  if ui.layout_waiting and not job then
    if ui_font then r.ImGui_PopFont(ctx) end
    r.ImGui_PopStyleColor(ctx,5);r.ImGui_PopStyleVar(ctx,4)
    return open
  end
  if target_popup then ui.section_hover=nil;master_options() else ui.section_play_strip() end
  alert_window()
  ui.service_fine()
  if ui_font then r.ImGui_PopFont(ctx) end
  r.ImGui_PopStyleColor(ctx,5);r.ImGui_PopStyleVar(ctx,4)
  if not r.ImGui_IsMouseDown(ctx,0) then
    if stroke and stroke.kind=="level" and stroke.tool==9 and not job then
      local s=stroke
      if s.endj and (s.j~=s.endj or s.b~=s.endb) then
        transition_start={t=s.t,j=s.j,b=s.b};edit_cell(s.t,s.endj,s.endb,9)
      else edit_cell(s.t,s.j,s.b,9) end
    end
    if ui.pan_stroke and not job then
      local s=ui.pan_stroke
      if s.endj and (s.j~=s.endj or s.b~=s.endb) then
        ui.paint_pan_transition(s.t,s.j,s.b,s.endj,s.endb)
      elseif ui.pan_start and ui.pan_start.t==s.t then
        ui.paint_pan_transition(s.t,ui.pan_start.j,ui.pan_start.b,s.j,s.b)
      else
        ui.pan_start={t=s.t,j=s.j,b=s.b};status="Select pan transition end on the same track."
      end
    end
    ui.pan_stroke=nil;stroke=nil;pan_drag=nil;last_paint=nil;apply_dirty()
  end
  return open
end
if not r.ImGui_CreateContext then r.MB("ReaImGui is required.","N2N Mix",0);return end
ctx=r.ImGui_CreateContext("N2N Mix")
-- ReaImGui 0.10: CreateFont(family[, flags]), PushFont(ctx,font,size).
-- ReaImGui 0.9: CreateFont(family,size[, flags]), PushFont(ctx,font).
local ok_font,font=pcall(r.ImGui_CreateFont,"sans-serif")
if ok_font and font then
  ui_font=font
else
  ui_font=r.ImGui_CreateFont("sans-serif",UI_SIZE)
end
r.ImGui_Attach(ctx,ui_font)
last_preset=clamp(math.floor(num("preset",DEFAULT_PRESET)),1,#presets)
last_custom=clamp(num("custom",-16),-35,-8)
preset=clamp(math.floor(num("preview_preset",last_preset)),1,#presets)
custom=clamp(num("preview_custom",last_custom),-35,-8)
show_parameters=num("show_parameters",0)==1
ui.role=num("show_role",1)==1;ui.timbre=num("show_timbre",1)==1
traditional=num("traditional",0)==1
ui.restore_report()
edit_mode=get("edit_mode","levels")
if edit_mode~="levels" and edit_mode~="pan" and edit_mode~="targets" and edit_mode~="report" then edit_mode="levels" end
-- Retire the earlier preview cache without editing the legacy gain envelopes.
refresh()
if num("enh:schema",0)~=ui.enh_schema then
  put("enh:valid",0);put("enh:schema",ui.enh_schema)
  -- Retire the old exhaustive preset cache, preserving the selected IDs.
  ui.preview_pending=true
end
local function loop()
  if not ui.project_alive() then
    if job then attach();r.gmem_write(0,0);job=nil;pass=nil end
    return
  end
  if r.EnumProjects(-1,"")~=proj then if job then fail("Project changed") end;return end
  -- Never draw stale track pointers, even during the layout refresh interval.
  local stale=master and not valid(master.track)
  if not stale then
    for _,t in ipairs(rows) do if not valid(t.track) then stale=true;break end end
  end
  if stale then
    if job then fail("Track layout changed");return end
    if not stopped() then r.defer(loop);return end
    if not refresh() and not ui.layout_waiting then r.defer(loop);return end
  end
  r.SetExtState("N2N_EDITOR_WINDOWS","n2nmix:heartbeat",tostring(r.time_precise()),false)
  ui.service_panic()
  if ui.beat_refresh and not job and not ui.fine and not next(dirty) and not next(pan_dirty) and not master_dirty then
    ui.beat_refresh=nil;refresh()
  end
  if not job and not ui.fine and not stroke and not transition_start and not ui.pan_start and not ui.pan_stroke and not next(dirty) and not next(pan_dirty) and not master_dirty and r.time_precise()>=refresh_at and stopped() then
    refresh_at=r.time_precise()+0.75
    if ui.layout_waiting or project_layout_signature()~=layout_sig then ui.enh_invalidate();refresh() end
  end
  if pending_start then
    local policy=pending_start;pending_start=nil;alert_text="";alert_until=0
    ui.start_rejected=false
    log={}
    ui.report("Auto Mix requested.")
    local ok,e=pcall(start,policy)
    if not ok then if job then fail(e) else status=tostring(e) end end
    if job then
      alert_text="Processing please wait.";alert_until=r.time_precise()+1.2
      job.ready_at=alert_until
      ui.start_rejected=false
    else
      ui.start_rejected=true
      pan_scan_pending=false -- do not overwrite a preflight failure
      local msg=status
      ui.report("N2N Mix Auto Mix start blocked: "..msg.."\n")
      ui.select_mode("report")
      r.MB(msg,"Auto Mix could not start",0)
    end
  end
  if job then
    local ok,e=pcall(step)
    if not ok then
      local msg=tostring(e)
      fail(e)
      ui.start_rejected=true;pan_scan_pending=false
      ui.report("N2N Mix Auto Mix failed: "..msg.."\n")
      ui.select_mode("report")
      r.MB(msg,"Auto Mix stopped",0)
    end
  elseif not ui.layout_waiting then
    install_visible_position()
    if ui.preview_pending and not pending_start and (r.GetPlayStateEx(proj)&4)==0 then
      ui.preview_pending=false
      ui.apply_enh_modes(clamp(math.floor(num("enh:mix",0)),0,4),clamp(math.floor(num("enh:mastermode",0)),0,4),true)
    end
    if r.time_precise()>=(ui.gain_scan_at or 0) then
      ui.gain_scan_at=r.time_precise()+0.25
      for _,t in ipairs(rows) do
        local f=perf_index(t)
        if f and t.timbre_allowed then
          local ok,changed=ui.read_gain_ranges(t,f)
          if ok and changed then dirty[t]=true end
        end
      end
      if not stroke and not ui.pan_stroke then apply_dirty() end
    end
  end
  local ok,open=pcall(draw)
  if not ok then if job then fail(open) end;ui.report("N2N Mix GUI error: "..tostring(open).."\n");r.MB(tostring(open),"N2N Mix GUI error",0);return end
  if open then r.defer(loop) elseif job then finish("Closed. Undo to revert partial changes.") end
end
r.atexit(function()
  r.DeleteExtState("N2N_EDITOR_WINDOWS","n2nmix:heartbeat",false)
  r.DeleteExtState("N2N_EDITOR_WINDOWS","n2nmix:focus",false)
  if job then
    if ui.project_alive() then finish("Closed. Undo to revert partial changes.")
    else attach();r.gmem_write(0,0);job=nil;pass=nil end
  end
end)
loop()
