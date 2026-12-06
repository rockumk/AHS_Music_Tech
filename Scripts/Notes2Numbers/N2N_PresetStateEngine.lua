-- @noindex
-- @version 0.2.1
-- Factory snapshot application; unmanaged presets retain native REAPER behavior.
local M={}
local r=reaper
local library
local function getinfo(track,fx,key)
  local ok,v=r.TrackFX_GetNamedConfigParm(track,fx,key)
  return ok and (v or ""):lower() or ""
end
local function identify(track,fx)
  local _,name=r.TrackFX_GetFXName(track,fx,"")
  local ident=getinfo(track,fx,"fx_ident")
  local typ=getinfo(track,fx,"fx_type")
  local display=(name or ""):lower()
  if typ=="" then typ=display end
  local hint,valid
  if ident:find("org.surge-synth-team.surge-xt",1,true) or display:find("surge xt",1,true) then
    hint="surge"; valid=typ:match("^clap") and ident=="org.surge-synth-team.surge-xt"
  elseif ident:find("56535456697461766974616c00000000",1,true) or display:find("vital",1,true) then
    hint="vital"; valid=typ:match("^vst3") and ident:find("56535456697461766974616c00000000",1,true)
  elseif ident:find("1266300468",1,true) or display:find("keyzone classic",1,true) then
    hint="keyzone"; valid=(typ:match("^vsti?$") or typ:match("^vsti?:")) and ident:find("1266300468",1,true)
  end
  return hint,valid,name or "",ident
end
local function native(track,fx,preset)
  if preset=="" then return true end
  if r.TrackFX_SetPreset(track,fx,preset) then return true end
  return false,"Native preset not found: "..preset
end
function M.apply(track,fx,preset,typ,initial)
  preset=preset or ""
  local family,valid,name,ident=identify(track,fx)
  if not family then return native(track,fx,preset) end
  if not library then
    local ok,data=pcall(require,"N2N_PresetStateLibrary")
    if not ok or type(data)~="table" then
      if preset=="" and family~="vital" then return true end
      return false,"N2N snapshot library unavailable: "..tostring(data)
    end
    library=data
  end
  if preset=="" then preset=library.defaults[family] or "" end
  local expected=library.family(preset)
  if not expected then return native(track,fx,preset) end
  if family~=expected or not valid then
    return false,"Snapshot identity/format mismatch: "..preset.." ("..name.." / "..ident..")"
  end
  local entry,reason=library.get(preset,typ==41)
  if not entry then return false,reason end
  if r.GetPlayState()~=0 then return false,"Stop playback before restoring state" end
  local key,data=entry[1],entry[2]
  -- New instruments have no user state to protect. A synchronous readback
  -- may lag or be normalized by the plugin, so never undo an accepted initial
  -- write based on that readback. Existing-track replacement stays strict.
  if initial then
    local accepted=r.TrackFX_SetNamedConfigParm(track,fx,key,data)
    if not accepted then return false,"Snapshot rejected: "..preset end
    local read,after=r.TrackFX_GetNamedConfigParm(track,fx,key)
    local status=read and after==data and "exact readback" or "readback unverified; audition required"
    r.ShowConsoleMsg("N2N snapshot submitted: "..preset..(family=="surge" and (typ==41 and " [MPE 48]" or " [MPE off]") or "").." ("..status..")\n")
    return true
  end
  local ok,old=r.TrackFX_GetNamedConfigParm(track,fx,key)
  if not ok or not old or old=="" then return false,"Cannot save current plugin state" end
  local function rollback(why)
    if not r.TrackFX_SetNamedConfigParm(track,fx,key,old) then why=why.."; previous state rollback failed" end
    return false,why
  end
  if not r.TrackFX_SetNamedConfigParm(track,fx,key,data) then return rollback("Snapshot rejected: "..preset) end
  local read,after=r.TrackFX_GetNamedConfigParm(track,fx,key)
  if not read or not after or after=="" then return rollback("Snapshot readback failed: "..preset) end
  if after==old and data~=old then return rollback("Plugin state did not change: "..preset) end
  r.ShowConsoleMsg("N2N snapshot applied: "..preset..(family=="surge" and (typ==41 and " [MPE 48]" or " [MPE off]") or "")..(after==data and " (exact readback)" or " (state readback differs; audition required)").."\n")
  return true
end
return M
