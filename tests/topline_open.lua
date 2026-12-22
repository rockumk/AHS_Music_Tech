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

-- A launcher must target the clicked track even when both tracks have
-- identical names and a draft is already assigned to the other track.
local editor=source(arg[3] or "Scripts/N2N Topline.lua")
local a,b={guid="A"},{guid="B"}
local draft={notes={{pitch=60}},cc_events={},pc_events={},commit_state="committed",
    audition_mode="committed",output_track_guid="A",sections={},raise_window=function()end}
local raw
local host={
    GetExtState=function()return raw end,DeleteExtState=function()raw="" end,
    CountTracks=function()return 2 end,GetTrack=function(_,i)return i==0 and a or b end,
    GetTrackGUID=function(tr)return tr.guid end,GetTrackName=function()return true,"Topline" end,
    ValidatePtr2=function(_,tr)return tr==a or tr==b end,time_precise=function()return 10 end,
    GetSetMediaTrackInfo_String=function()end
}
local ctx=setmetatable({owner_project_key="P",owner_project="P",reaper=host,state=draft,
    select_output_track=function(tr)draft.output_track=tr;draft.output_track_guid=tr.guid end,
    find_track_by_name=function()end,refresh_regions_and_sections=function()end},{__index=_G})
local read,apply=assert(load(assert(editor:match("(local function read_hub_request.-)function state.draw_chromatic_pitch_overlay")).." return read_hub_request,apply_hub_request","editor","t",ctx))()
raw="P\tB\t-1\t10";apply(read())
assert(draft.output_track==b and draft.audition_mode=="draft" and draft.notes[1].pitch==60)
raw="P\tA\t-1\t10";apply(read())
assert(draft.output_track==a and draft.output_track_guid=="A")
raw="P\tB\t17\t10";apply(read());assert(draft.output_track==a)
raw="Q\tB\t-1\t10";assert(read()==nil)
raw="P\tMissing\t-1\t10";assert(read()==nil)
print("PASS cold and running Topline, duplicate names, shared draft, region and project guards")
