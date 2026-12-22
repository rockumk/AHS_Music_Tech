-- Exercise the actual setup and Mix functions with a mock FX chain.
local function source(path)
    local f=assert(io.open(path))
    local text=f:read("a")
    f:close()
    return text
end
local base=arg[1] or "Scripts/Notes2Numbers/"
local cfg=dofile(base.."numbers2notes_config.lua")
local main=source(base.."Numbers2Notes.lua")
local mix=source(arg[2] or "Scripts/N2N Mix.lua")
local compile=assert(main:match("(local function DeepCopy.-function Compile_Dynamic_Track_Table.-\nend)"))
local setup=setmetatable({config=cfg,advanced_user_setup={},set_the_key=function()return "C" end},{__index=_G})
assert(load(compile,"recipe","t",setup))()
local recipe
for _,v in ipairs(cfg.track_recipe) do if v.type==41 then recipe=v end end
local rows=setup.Compile_Dynamic_Track_Table({recipe})
local chain=rows[1][5]
assert(chain[1][1]=="JS: N2N Topline Open.jsfx" and chain[1][2])
assert(chain[2][1]==recipe.vsti_choice.search)
local fx={"JS: N2N Topline Open","My instrument"}
local t={name="My melody",key="GUID",track={}}
local state,shown={},0
local r={
    TrackFX_GetCount=function()return #fx end,
    TrackFX_GetFXName=function(_,i)return true,fx[i+1] end,
    TrackFX_Show=function(tr,i,cmd)assert(tr==t.track and i==0 and cmd==3);shown=shown+1 end,
    GetSetMediaTrackInfo_String=function(_,key)return true,key=="P_EXT:N2N:ID" and "41_1" or "" end,
    GetExtState=function(_,k)return k=="owner" and "project\tGUID" or "8" end,
    SetExtState=function(_,k,v)state[k]=v end,
    time_precise=function()return 8 end
}
local env=setmetatable({reaper=r,r=r,ui={},proj="project",sections={{id=17}},valid=function()return true end},{__index=_G})
assert(load(assert(mix:match("(function ui.is_topline.-)local function plugin_menu")),"mix","t",env))()
assert(env.ui.is_topline(t))
env.ui.launch_topline(t)
assert(shown==1)
env.ui.launch_topline(t,1)
assert(shown==1 and state.request=="project\tGUID\t17\t8")
table.remove(fx,1)
env.ui.launch_topline(t)
assert(state.request=="project\tGUID\t-1\t8")
print("PASS Topline first FX, instrument, Mix, legacy tracks and section navigation")
