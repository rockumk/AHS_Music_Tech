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
print("Enhancement policy assertions passed")
