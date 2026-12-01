-- @noindex
local root=arg[1] or "."
for _,path in ipairs({"Scripts/N2N Mix.lua","Scripts/Notes2Numbers/Numbers2Notes.lua","Scripts/Notes2Numbers/numbers2notes_config.lua"}) do
    assert(loadfile(root.."/"..path));print("Syntax OK: "..path)
end
local f=assert(io.open(root.."/Scripts/N2N Mix.lua","r"));local src=f:read("*a");f:close()
local a=assert(src:find("-- Optional enhancement is independent",1,true))
local z=assert(src:find("function ui.apply_enh_modes",a,true))
local env=setmetatable({ui={},num=function(k,d)return d end,clamp=function(x,a,b)return math.max(a,math.min(b,x))end,master_target=function()return -14 end}, {__index=_G})
assert(load(src:sub(a,z-1),"policies","t",env))()
local u=env.ui
local function eq(a,b) for k=1,#a do assert(math.abs(a[k]-b[k])<1e-8) end end
local drums={role=3,model=1,depth=0}
local bass={role=4,model=6,depth=0}
local pad={role=9,model=-1,depth=0}
local v={lufs=-30,peak=-10,tp=-9.8}
local light,lb=u.enh_candidate(drums,v,1)
local moderate,mb=u.enh_candidate(drums,v,2)
local strong,sb=u.enh_candidate(drums,v,3)
assert(lb<mb and mb<sb and moderate[5]==1)
eq(moderate,u.enh_candidate(drums,v,4))
assert(u.enh_candidate(bass,v,2)[5]==0)
assert(u.enh_candidate(pad,v,2)[4]==0 and u.enh_candidate(pad,v,2)[5]==0)
assert(u.enh_candidate(drums,{lufs=-12,peak=-10,tp=-10},3)[1]==0)
eq(u.master_config(0,0,{-18,-2,-2}),u.enh_off())
eq(u.master_config(2,1,{-18,-2,-2}),u.master_config(4,1,{-18,-2,-2}))
local ample={-20,-12,-11.7}
for mode=0,4 do
  local a=u.master_config(mode,2,ample)
  assert(math.abs(a[2]-6)<1e-9 and a[4]==0 and a[5]==0 and a[7]==0)
end
local tight={-18,-2,-1.9}
local gain=u.master_config(0,2,tight)
assert(gain[2]<0 and gain[7]==0)
local nat=u.master_config(1,2,tight)
local bal=u.master_config(2,2,tight)
local dense=u.master_config(3,2,tight)
assert(nat[2]<bal[2] and bal[2]<dense[2] and nat[7]==1)
assert(dense[2]<=4-0.35+1e-9)
local measured=u.master_result(-14,-1.7,-1.5)
assert(measured[5]==0 and not u.master_safe(measured))
local correction=u.master_next(3,2,tight,dense,measured,1)
assert(correction and correction[2]<dense[2])
assert(u.master_next(3,2,tight,dense,measured,4)==nil)
assert(u.master_result(-14.1,-2.2,-2.05)[5]==1)
assert(u.master_result(-16,-2.2,-2.05)[5]==0)
local values={}
env.num=function(k,d) return values[k]~=nil and values[k] or d end
drums.key="drums"
values["enh:track:drums"]=0
assert(u.enh_candidate(drums,v,3)[1]==0)
values["enh:track:drums"]=2
eq(u.enh_candidate(drums,v,1),moderate)
assert(u.enh_candidate(drums,v,0)[1]==0)
values["enh:track:drums"]=4
eq(u.enh_candidate(drums,v,3),moderate)
values["enh:trackcustom:drums:s"]=0
values["enh:trackcustom:drums:c"]=0
values["enh:trackcustom:drums:l"]=0
assert(u.enh_candidate(drums,v,3)[1]==0)
print("Enhancement, track overrides and bounded mastering policy assertions passed")
