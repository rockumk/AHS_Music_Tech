-- Exercise the real coroutine and frame encoder without REAPER or a live bus.
local base="Scripts/Notes2Numbers/"
local function noop() end
local function yes() return true end
local stamp,request,commits,captures="1/1",nil,0,0
local function commit() commits=commits+1; return true end
reaper={
    N2N_DraftContextV1=yes, N2N_CommitRenderV1=commit,
    N2N_CapturePlaybackV1=function() captures=captures+1; return true end,
    EnumProjects=function() return "A" end, ValidatePtr2=yes,
    GetExtState=function() return stamp end,
    SetExtState=function(_,_,value) request=value end,
    Undo_BeginBlock=noop, PreventUIRefresh=noop
}
gmem_export=dofile(base.."numbers2notes_gmem.lua")
local file=assert(io.open(base.."Numbers2Notes.lua","r"))
local source=file:read("a");file:close()
assert(load(assert(source:match("(function Start_Render_Coroutine%(%).-)function import_onemotion"))))()
config={LoadBuilderForProject=noop}
form=dofile(base.."numbers2notes_form.lua")
assert(load(assert(source:match("(function inital_swaps%b().-\nend)"))))()
reaper.time_precise=function() return 1 end
local undo=0
reaper.Undo_BeginBlock=function() undo=undo+1 end
header_area="Form: # V"
for _,empty in ipairs({"","   ","{#}\n- -\n{V}\n","{C}\n1 4 5"}) do
    chord_charting_area=empty
    assert(Start_Render_Coroutine()==false and not render_co and undo==0)
end
chord_charting_area="{#}\n- -\n{V}\n1 4 5"
musictheory={key_table={}}
PreRender_Setup,Scan_Existing_Tracks,Organize_Tracks_And_Routing=noop,noop,noop
Make_Monster_Drums_32_Chan,Apply_Project_Settings,Parse_Chord_Data=noop,noop,noop
place_TEXT_data,Set_Back2Key_Transpositions,Set_Mood2Mode_Parameters=noop,noop,noop
Compile_Dynamic_Track_Table=function() return {} end
place_MIDI_data=function() return "",960 end
local frame={project="A",take=1,cells={
    [3000000]=1,[3000001]=1,[3000002]=5,[3000003]=5,
    [3000010]=65,[3000011]=0,[3000012]=1,[3000013]=89,
    [3100000]=1,[3100001]=1,[3100002]=0,[3100003]=2741
}}
function Export_To_GMEM() frame.stamp=stamp; return 5,5,frame end
local spans={{0,4,5}}
function Generate_Arranger_Conductors() return spans end
Generate_Spectrums=noop
starting_swing=60
local function run(fail,switch)
    PostRender_Cleanup=function() if fail then error("cleanup failed") end end
    render_co=nil
    Start_Render_Coroutine()
    assert(coroutine.resume(render_co))
    if switch then stamp="1/3" end
    while coroutine.status(render_co)~="dead" do
        local ok,err=coroutine.resume(render_co)
        if not ok then assert(fail and err:find("cleanup failed")); return end
    end
    assert(not fail)
end
run(true,false)
run(false,true)
assert(commits==0 and captures==0 and request==nil)
run(false,false)
assert(commits==1 and captures==0 and request:match("^1/3|put|3FF0000000000000404E000000000000"))
assert(gmem_export.CapturePlayback(frame,spans,60,nil))
assert(commits==1 and captures==1)
reaper.N2N_CommitRenderV1=nil
run(false,false)
assert(commits==1 and captures==2)
print("PASS: render completion, cleanup failure, tab switch, reconstruction and old Core")
