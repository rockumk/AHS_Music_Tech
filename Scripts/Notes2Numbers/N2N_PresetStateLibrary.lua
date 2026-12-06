-- @noindex
-- @version 1.0.0
-- Passive factory state catalog. Files contain the exact native REAPER Base64 captures.
-- Surge variants replace only the one verified Base64 character encoding mpeEnabled.
local M={}
local root=debug.getinfo(1,"S").source:match("^@(.*[/\\])")
local entries={
  ["N2N_Ambient2"]={"surge","N2N_Ambient2.b64",77092,52364,"w","x",0},
  ["N2N_Ambient3"]={"surge","N2N_Ambient3.b64",77092,52364,"w","x",1},
  ["N2N_Ambient"]={"surge","N2N_Ambient.b64",77096,52368,"w","x",0},
  ["N2N_Bass 1"]={"surge","N2N_Bass_1.b64",313856,50887,"A","E",0},
  ["N2N_Bass"]={"surge","N2N_Bass.b64",313852,50886,"C","S",0},
  ["N2N_Blips"]={"surge","N2N_Blips.b64",71368,48714,"C","S",0},
  ["N2N_Chill"]={"surge","N2N_Chill.b64",161340,51283,"A","E",0},
  ["N2N_Chords"]={"surge","N2N_Chords.b64",72600,49946,"C","S",0},
  ["N2N_Delay Pops 2"]={"surge","N2N_Delay_Pops_2.b64",92896,48382,"C","S",0},
  ["N2N_Distort"]={"surge","N2N_Distort.b64",1013324,51298,"C","S",0},
  ["N2N_Like"]={"surge","N2N_Like.b64",461728,51298,"C","S",0},
  ["N2N_Pie"]={"surge","N2N_Pie.b64",72136,49482,"C","S",0},
  ["N2N_Plucks"]={"surge","N2N_Plucks.b64",117916,51556,"w","x",0},
  ["N2N Vital Default"]={"vital","N2N_Vital_Default.b64",159260},
  ["N2N Default"]={"keyzone","N2N_Default.b64",4696},
}
M.defaults={vital="N2N Vital Default"}
function M.family(preset)
  local e=entries[preset]; return e and e[1]
end
function M.get(preset,mpe)
  local e=entries[preset]
  if not e then return nil,"Unknown N2N snapshot: "..tostring(preset) end
  if not root then return nil,"Cannot locate N2N state library folder" end
  local f,err=io.open(root.."N2N_PresetStates/"..e[2],"rb")
  if not f then return nil,"Cannot open state file: "..tostring(err) end
  local data=f:read("*a"); f:close()
  if not data or #data~=e[3] or data:find("[^A-Za-z0-9+/=]") then
    return nil,"Corrupt snapshot: "..preset
  end
  if e[1]=="surge" and mpe~=nil then
    local pos=e[4]
    local captured=e[7]==1 and e[6] or e[5]
    if data:sub(pos,pos)~=captured then return nil,"MPE signature mismatch: "..preset end
    local desired=mpe and e[6] or e[5]
    if desired~=captured then data=data:sub(1,pos-1)..desired..data:sub(pos+1) end
  end
  return {e[1]=="surge" and "clap_chunk" or "vst_chunk",data}
end
return M
