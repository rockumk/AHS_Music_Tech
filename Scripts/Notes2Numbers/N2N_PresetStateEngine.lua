-- @noindex
-- @version 0.1.0
-- N2N factory snapshot application. Library delivered separately for developer audition.
local M={}
local r=reaper
local names={}
for _,p in ipairs({"N2N_Ambient2","N2N_Ambient3","N2N_Ambient","N2N_Bass 1","N2N_Bass","N2N_Blips","N2N_Chill","N2N_Chords","N2N_Delay Pops 2","N2N_Distort","N2N_Like","N2N_Pie","N2N_Plucks"}) do names[p]="surge" end
names["N2N Vital Default"]="vital"
names["N2N Default"]="keyzone"
local library
function M.apply(track,fx,preset,typ)
  local _,name=r.TrackFX_GetFXName(track,fx,"")
  local _,ident=r.TrackFX_GetNamedConfigParm(track,fx,"fx_ident")
  name=(name or ""):lower(); ident=(ident or ""):lower()
  local family
  if name:find("surge xt",1,true) and name:match("^clap") and ident:find("org.surge-synth-team.surge-xt",1,true) then family="surge"
  elseif name:find("vital",1,true) and name:match("^vst3") and ident:find("56535456697461766974616c00000000",1,true) then family="vital"
  elseif name:find("keyzone classic",1,true) and name:match("^vsti?:") and ident:find("1266300468",1,true) then family="keyzone" end
  preset=preset or ""
  if preset=="" and name:find("vital",1,true) and name:match("^vst3") then preset="N2N Vital Default" end
  local expected=names[preset]
  if not expected then
    if preset=="" then return true end
    return r.TrackFX_SetPreset(track,fx,preset),"Native preset not found: "..preset
  end
  if family~=expected then return false,"Snapshot identity/format mismatch: "..preset.." ("..name.." / "..ident..")" end
  if not library then
    local ok,data=pcall(require,"N2N_PresetStateLibrary")
    if not ok or type(data)~="table" then return false,"N2N snapshot library unavailable: "..tostring(data) end
    library=data
  end
  local group=library[family]
  local key=preset
  if family=="surge" then key=preset..(typ==41 and "#1" or "#0") end
  local entry=group and group[key]
  if not entry or type(entry[2])~="string" or entry[2]=="" then return false,"Snapshot data missing: "..key end
  if r.GetPlayState()~=0 then return false,"Stop playback before restoring state" end
  local ok,old=r.TrackFX_GetNamedConfigParm(track,fx,entry[1])
  if not ok or not old or old=="" then return false,"Cannot save current plugin state" end
  local function rollback(reason)
    if not r.TrackFX_SetNamedConfigParm(track,fx,entry[1],old) then reason=reason.."; previous state rollback failed" end
    return false,reason
  end
  if not r.TrackFX_SetNamedConfigParm(track,fx,entry[1],entry[2]) then return rollback("Snapshot rejected: "..preset) end
  local read,after=r.TrackFX_GetNamedConfigParm(track,fx,entry[1])
  if not read or not after or after=="" then return rollback("Snapshot readback failed: "..preset) end
  r.ShowConsoleMsg("N2N snapshot applied: "..preset..(after==entry[2] and " (exact readback)" or " (state readback differs; audition required)").."\n")
  return true
end
return M
