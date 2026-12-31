local m=dofile("Scripts/Notes2Numbers/numbers2notes_project_state.lua")
local p,state,stamp,data=1,{},"1/1/0|",""
local r={
 EnumProjects=function()return p end,
 SetExtState=function(_,k,v,persist)assert(not persist);state[k]=v end,
 GetExtState=function(_,k)return state[k] or "" end,
 DeleteExtState=function(_,k)state[k]=nil end,
 N2N_ReadDraftV1=function()state.response=stamp..data;return true end,
 N2N_WriteDraftV1=function()
  local s=state.request
  if s:sub(1,#stamp)~=stamp then return false end
  if data~=s:sub(#stamp+1) then
   data=s:sub(#stamp+1)
   stamp=stamp:gsub("(%d+)|$",function(n)return (tonumber(n)+1).."|" end)
  end
  state.response=stamp;return true
 end
}
local edit,draft=m.bind(r,p)
assert(edit and draft==nil)
local other=m.bind(r,p)
local c={mode=7,header="",numbers="1",letters="F",lyrics="",notes="",groove=""}
assert(edit(c))
assert(data=="D12A76873F370000000001000000310100000046000000000000000000000000")
assert(not other(c))
c.notes=("  B♭  \t//Test\r\n"):rep(400)
assert(edit(c))
local _,restored=m.bind(r,p)
assert(restored.notes==c.notes and restored.mode==7)
c.chart_notes="Public ♭ <&>\n"
assert(edit(c) and data:sub(1,2)=="D2")
assert(m.decode(data).chart_notes==c.chart_notes and m.decode(data).notes==c.notes)
if arg[1] then local f=assert(io.open(arg[1],"wb"));f:write(data);f:close() end
local ok,what=edit(c);assert(ok and what=="unchanged")
p=2;assert(not edit(c));p=1
c.letters="";c.numbers="";assert(edit(c))
assert(m.decode(data).letters=="")
assert(not next(state))
print("PASS Lua bridge, stale edit, Unicode, CRLF, long draft, clear")
