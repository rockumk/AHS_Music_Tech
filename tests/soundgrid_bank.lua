-- @noindex
-- Run with Lua 5.4 from repo root. Optional argument is a WDL capture directory.
local function read(path)
  local f=assert(io.open(path,"rb"))
  local s=f:read("a"):gsub("\r\n","\n")
  f:close()
  return s
end
local g=read("Scripts/Notes2Numbers/numbers2notes_gmem.lua")
local function between(first,last)
  local a=assert(g:find(first,1,true))
  return g:sub(a,assert(g:find(last,a,true))-1)
end
local DB={maxvalues=65544}
assert(load(between("local function valid_number(","\nend\n").."\nend\n"..
  between("function DB.soundValues","-- For a different kit"),"bank","t",setmetatable({DB=DB},{__index=_G})))()
local records={}
local function doubles(...)
  local a={}
  for i,v in ipairs({...}) do a[i]=string.pack("<d",v) end
  return table.concat(a)
end
if arg[1] then
  for t=-1,83 do
    local f=assert(io.open(arg[1].."/record"..t,"rb"))
    records[t+2]=f:read("a")
    f:close()
  end
else
  records[1]=doubles(80,0,2,4,50,0)..doubles(0):rep(14*128)..doubles(3,0xffffff)..doubles(0):rep(256)
  for i=2,84 do records[i]=doubles(0,-1,-1,-1,0,0,0) end
  records[85]=doubles(4,4,30,100,1,3,1,16383,988,17,-8)
end
local s={t={kind="SOUNDGRID"},kit="SoundGrid",records=records}
local bytes=DB.pack_set(s)
local function decode(b) return DB.unpack_set(b,false,false,true) end
local copy=decode(bytes)
assert(#copy.records==85)
for i=1,85 do assert(copy.records[i]==records[i]) end
assert(not pcall(decode,bytes:sub(1,-2)))
assert(not pcall(DB.unpack_set,bytes,false,true,false))
records[85]=doubles(4,4,30,100,1,3,1,16384,988,17,-8)
assert(not pcall(decode,DB.pack_set(s)))
records[85]=copy.records[85]
records[1]=records[1]:sub(1,1798*8)..doubles(3,0xff00ff)..doubles(0):rep(256)
assert(not pcall(decode,DB.pack_set(s)))
for i,name in ipairs({"Drum Arranger","Arp","Step","Cell FX","SoundGrid"}) do
  local js=read("Effects/N2N "..name..".jsfx")
  assert(tonumber(js:match("MY_TYPE_ID%s*=%s*(%d+)"))==i,name)
  assert(tonumber(js:match("nb_kind%s*=%s*(%d+)"))==(({2,1})[i] or i),name)
end
print("PASS SoundGrid bank validation, 84 tabs and sequencer IDs")
