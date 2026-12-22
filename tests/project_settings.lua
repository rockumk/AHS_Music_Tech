-- @noindex
-- Run from the repository root. Exercise the actual builder against two tabs.
local dir="Scripts/Notes2Numbers/"
local file=assert(io.open(dir.."Numbers2Notes.lua"))
local source=file:read("a"):gsub("\r\n","\n")
file:close()
config=dofile(dir.."numbers2notes_config.lua")
local current,stamp,writes,reads="A","1/1",0,0
local settings={A={RenderMode="1",DrumCueMode="On/Off",ArpCueMode="Every 4 Bars"},B={}}
local fail=false
reaper={
    CountTracks=function() return 0 end,
    EnumProjects=function() return current end,
    N2N_DraftContextV1=function() return true end,
    GetExtState=function() return stamp end,
    GetProjExtState=function(p,section,key)
        assert(p==current and section=="N2N")
        reads=reads+1
        local v=settings[p][key]
        return v and 1 or 0,v or ""
    end,
    SetProjExtState=function(p,section,key,value)
        assert(p==current and section=="N2N")
        if fail then return 0 end
        settings[p][key]=value;writes=writes+1;return 1
    end
}
assert(load(assert(source:match("(%-%- Builder persistence:.-)\n%-%- GROOVE VARIABLES"))))()
assert(load(assert(source:match("(function Resolve_Cue_Placement_Modes%(%).-\nend)"))))()
local function check(mode,drum,arp)
    Resolve_Cue_Placement_Modes()
    assert(G_render_mode==mode and G_DRUM_CUE_PLACEMENT==drum and G_ARP_CUE_PLACEMENT==arp)
end
check(1,"On/Off","Every 4 Bars")
local before=reads
assert(not config.LoadBuilderForProject())
config.SaveBuilderForProject()
assert(reads==before and writes==0)
local original=config.track_recipe[1].active
config.track_recipe[1].active=not original
config.SaveBuilderForProject()
assert(writes==1)
current,stamp="B","2/2"
assert(not config.SetRenderMode(0))
config.SaveBuilderForProject(true)
assert(writes==1 and config.LoadBuilderForProject())
check(0,"Every 4 Bars","Every Section")
assert(config.track_recipe[1].active==original)
fail=true;assert(not config.SetRenderMode(1) and G_render_mode==0);fail=false
assert(config.SetRenderMode(1) and config.SetRenderMode(1))
assert(config.SetRenderMode(0) and settings.B.RenderMode=="0" and writes==3)
current,stamp="A","1/3"
assert(config.LoadBuilderForProject())
check(1,"On/Off","Every 4 Bars")
assert(config.track_recipe[1].active==not original)
-- Same REAPER pointer, new Core session.
stamp="3/4";settings.A={RenderMode="bad",DrumCueMode="bad"}
config.SaveBuilderForProject(true)
assert(not config.SetRenderMode(0) and writes==3)
assert(config.LoadBuilderForProject())
check(0,"Every 4 Bars","Every Section")
assert(config.track_recipe[1].active==original)
reaper.N2N_DraftContextV1=nil
current="B";settings.B.RenderMode="1"
assert(config.LoadBuilderForProject())
check(1,"Every 4 Bars","Every Section")
assert(writes==3)
print("PASS: A/B/A modes, recipe and cue defaults, idle reads/writes, stale sessions, failed write and no Core")

-- Changing TCP order must not change which recipe row owns a saved GUID.
config.track_recipe[1].bound_guid="{AA-11}"
config.SaveBuilderForProject(true)
local originalRecipe=settings.B.BuilderRecipeV1
assert(settings.B.BuilderLinksV1:find("{AA-11}",1,true))
current="A";assert(config.LoadBuilderForProject())
current="B";assert(config.LoadBuilderForProject())
assert(config.track_recipe[1].bound_guid=="{AA-11}")
settings.B.BuilderLinksV1="1 {BB-22}\n\nstale"
current="A";config.LoadBuilderForProject()
current="B";config.LoadBuilderForProject()
assert(not config.track_recipe[1].bound_guid and originalRecipe==settings.B.BuilderRecipeV1)
print("PASS stable track binding, stale binding rejection, original recipe compatibility")
-- Two independent defaults, persisted as a normal + row. A user who
-- removes the delay and old projects with a single return retain that choice.
local function returns()
    local fx={}
    for i,row in ipairs(config.track_recipe) do
        if row.type==30 then fx[#fx+1]={row=row,index=i} end
    end
    return fx
end
local fx=returns()
assert(#fx==2 and fx[1].row.vst_choice.search=="JS: Red Lexikan S2")
assert(fx[2].row.is_clone and fx[2].row.vst_choice.search=="JS: Matrix Delay S2")
table.remove(config.track_recipe,fx[2].index)
config.SaveBuilderForProject(true)
current="A";config.LoadBuilderForProject()
current="B";config.LoadBuilderForProject()
assert(#returns()==1)
current="A";settings.A={SetupCompleteV1="1"};config.LoadBuilderForProject()
assert(#returns()==1)
current="B";settings.B={};config.LoadBuilderForProject()
assert(#returns()==2)
print("PASS fresh, saved, removed and legacy shared returns")
