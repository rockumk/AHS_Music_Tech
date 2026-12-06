-- @noindex
-- @version 1.1.0
-- Passive factory state catalog. Lua databases contain the exact native REAPER Base64 captures.
-- Surge variants replace only the one verified Base64 character encoding mpeEnabled.
local M={}
local root=debug.getinfo(1,"S").source:match("^@(.*[/\\])")
local modules={surge="SurgeXT",vital="Vital",keyzone="KeyzoneClassic"}
local cache={}
local entries={
  ["N2N_Ambient2"]={"surge",false,77092,52364,"w","x",0},
  ["N2N_Ambient3"]={"surge",false,77092,52364,"w","x",1},
  ["N2N_Ambient"]={"surge",false,77096,52368,"w","x",0},
  ["N2N_Bass 1"]={"surge",false,313856,50887,"A","E",0},
  ["N2N_Bass"]={"surge",false,313852,50886,"C","S",0},
  ["N2N_Blips"]={"surge",false,71368,48714,"C","S",0},
  ["N2N_Chill"]={"surge",false,161340,51283,"A","E",0},
  ["N2N_Chords"]={"surge",false,72600,49946,"C","S",0},
  ["N2N_Delay Pops 2"]={"surge",false,92896,48382,"C","S",0},
  ["N2N_Distort"]={"surge",false,1013324,51298,"C","S",0},
  ["N2N_Like"]={"surge",false,461728,51298,"C","S",0},
  ["N2N_Pie"]={"surge",false,72136,49482,"C","S",0},
  ["N2N_Plucks"]={"surge",false,117916,51556,"w","x",0},
  ["N2N Vital Default"]={"vital",false,159260},
  ["N2N Default"]={"keyzone",false,4696},
}
M.defaults={vital="N2N Vital Default"}
function M.family(preset)
  local e=entries[preset]; return e and e[1]
end
function M.get(preset,mpe)
  local e=entries[preset]
  if not e then return nil,"Unknown N2N snapshot: "..tostring(preset) end
  if not root then return nil,"Cannot locate N2N state library folder" end
  local family=e[1]
  if not cache[family] then
    local ok,db=pcall(dofile,root.."PresetLibrary/"..modules[family]..".lua")
    if not ok or type(db)~="table" then return nil,"Cannot load preset database: "..tostring(db) end
    cache[family]=db
  end
  local data=cache[family][preset]
  if type(data)~="string" or #data~=e[3] or data:find("[^A-Za-z0-9+/=]") then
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
