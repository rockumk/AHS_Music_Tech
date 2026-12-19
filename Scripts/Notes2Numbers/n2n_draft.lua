-- @noindex
local M={}
local function checksum(s)
  local n=2166136261
  for i=1,#s do n=((n ~ s:byte(i))*16777619)&0xffffffff end
  return ("%08X"):format(n)
end
local fields={"header","numbers","letters","lyrics","notes","groove"}
function M.encode(c)
  assert(c.mode==1 or c.mode==7)
  local parts={tostring(c.mode)}
  for _,k in ipairs(fields) do
    assert(type(c[k])=="string",k)
    parts[#parts+1]=string.pack("<s4",c[k])
  end
  local raw=table.concat(parts)
  return "D1"..checksum(raw)..(raw:gsub(".",function(b) return ("%02X"):format(b:byte()) end))
end
function M.decode(value)
  if value=="" then return nil,"absent" end
  if value:sub(1,2)~="D1" then return nil,"unknown" end
  local hex=value:sub(11)
  if #hex%2~=0 or hex:find("[^0-9A-F]") then return nil,"damaged" end
  local raw=hex:gsub("..",function(pair) return string.char(tonumber(pair,16)) end)
  if checksum(raw)~=value:sub(3,10) then return nil,"damaged" end
  local c={mode=tonumber(raw:sub(1,1))}
  if c.mode~=1 and c.mode~=7 then return nil,"damaged" end
  local pos=2
  for _,k in ipairs(fields) do
    local ok,s,nextpos=pcall(string.unpack,"<s4",raw,pos)
    if not ok then return nil,"damaged" end
    c[k],pos=s,nextpos
  end
  if pos~=#raw+1 then return nil,"damaged" end
  return c
end

-- Bind only when opening or explicitly resolving a changed project.
-- On failure retain user text. Never retry by blindly reading a new stamp.
local ns="N2N_CORE_DRAFT_V1"
local function exchange(r,api,request)
  if request then r.SetExtState(ns,"request",request,false) end
  local success,accepted=pcall(api)
  local result=r.GetExtState(ns,"response")
  r.DeleteExtState(ns,"request",false)
  r.DeleteExtState(ns,"response",false)
  if not success or not accepted then return nil end
  return result:match("^(%d+/%d+/%d+|)(.*)$")
end
function M.bind(r,p)
  if not p or p==0 or p~=r.EnumProjects(-1,"") then return nil,"wrong project" end
  if not r.N2N_ReadDraftV1 or not r.N2N_WriteDraftV1 then return nil,"unavailable" end
  local stamp,data=exchange(r,r.N2N_ReadDraftV1)
  if not stamp then return nil,"read rejected" end
  local draft,why=M.decode(data)
  if not draft and why~="absent" then return nil,why end
  local function submit(chart)
    if p~=r.EnumProjects(-1,"") then return false,"wrong project" end
    local rawSize=25
    if type(chart)~="table" then return false,"invalid draft" end
    for _,k in ipairs(fields) do
      if type(chart[k])~="string" then return false,"missing "..k end
      rawSize=rawSize+#chart[k]
    end
    if rawSize*2+10>2097152 then return false,"oversize" end
    if chart.mode~=1 and chart.mode~=7 then return false,"invalid mode" end
    local payload=M.encode(chart)
    local nextStamp,tail=exchange(r,r.N2N_WriteDraftV1,stamp..payload)
    if not nextStamp or tail~="" then return false,"write rejected" end
    local changed=stamp~=nextStamp
    stamp=nextStamp
    return true,changed and "edited" or "unchanged"
  end
  return submit,draft
end
return M
