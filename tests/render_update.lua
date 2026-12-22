-- @noindex
-- Real F7/F8 entry points, scanner and coroutine, isolated from REAPER.
local file=assert(io.open("Scripts/Notes2Numbers/Numbers2Notes.lua"))
local src=file:read("a"):gsub("\r\n","\n")
file:close()
for _,fn in ipairs{"Action_SetupAndRender","Action_Update","Scan_Existing_Tracks",
                   "Set_Mood2Mode_Parameters","Make_Monster_Drums_32_Chan"} do
    assert(load(assert(src:match("\n(function "..fn.."%b().-\nend)\n"),fn)))()
end
assert(load(assert(src:match("(function Start_Render_Coroutine%b().-)function import_onemotion"))))()
local tracks,state,rows={}, {}, {}
local function noop() end
gmem_export={CheckInventory=function() return true end,UpdateGeneratedName=function() end}
local calls,rendered,undo,refresh,notice,project=0,0,0,0,nil,"A"
local function count() calls=calls+1 end
config={LoadBuilderForProject=noop}
reaper={
    CountTracks=function() return #tracks end, GetTrack=function(_,i) return tracks[i+1] end,
    GetSetMediaTrackInfo_String=function(tr,k,_,set)
        assert(not set)
        return true,k=="P_EXT:N2N:ID" and tr.id or tr.baseline or ""
    end,
    GetProjExtState=function(_,_,k) return 1,state[k] or "" end,
    SetProjExtState=function(_,_,k,v) state[k]=v;return 1 end,
    EnumProjects=function() return project end,
    GetProjectStateChangeCount=function() return 0 end,
    CountTempoTimeSigMarkers=function() return 0 end,CountProjectMarkers=function() return 0,0,0 end,
    IsTrackSelected=function(t) return t.selected or false end,
    SetTrackSelected=function(t,v) t.selected=v end,
    Undo_BeginBlock2=function() undo=undo+1 end, Undo_EndBlock2=function() undo=undo-1 end,
    PreventUIRefresh=function(n) refresh=refresh+n end,
    ShowMessageBox=function(msg) notice=msg;return 7 end,
    CountTrackMediaItems=function(t) return #(t.items or {}) end,
    GetTrackMediaItem=function(t,i) return t.items[i+1] end,
    GetTrackName=function(t) return true,t.name end,
    GetMediaItemInfo_Value=function(t,k) return t[k] or 0 end,
    CountTakes=function(t) return t.takes or 1 end,GetActiveTake=function(t) return t.take end,
    GetSetMediaItemInfo_String=function(t,k) return true,t[k] or "" end,
    TakeIsMIDI=function(t) return t=="midi" end,
    MIDI_GetHash=function() return true,"abc" end,
    DeleteTrackMediaItem=function() error("unexpected deletion") end
}
local dir="Scripts/Notes2Numbers/"
config.guard=dofile(dir.."numbers2notes_protection.lua")
config.regions=dofile(dir.."numbers2notes_regions.lua")
musictheory=dofile(dir.."numbers2notes_musictheory.lua")
do
    local r=reaper
    local source,grid={take="midi"},{take="midi"}
    local chord,personal={takes=0,P_NOTES="5"},{takes=0,P_NOTES="Bring in drums"}
    local function track(kind,name,...)
        return {[4]=1,type_id=kind,track_ptr={name=name,items={...}}}
    end
    local batch={track(1,"Numbers",personal,chord),track(15,"Grid",grid),track(17,"Source",source)}
    r.AddTakeToMediaItem,r.SetMediaItemTake_Source=noop,noop
    r.GetSetMediaItemTakeInfo_String=function()return true,"take" end
    r.MIDI_CountEvts=function()return true,1,0,0 end
    for _,answer in ipairs({false,"active","keep"}) do
        local co=coroutine.create(function()return config.guard.planItems(batch,"A",10)end)
        local ok,prompt=coroutine.resume(co)
        assert(ok and prompt.detail:find("Replace 1 chord") and prompt.detail:find("background grids"))
        for _,opt in ipairs(prompt.options) do assert(opt[3]) end
        local done,result=coroutine.resume(co,answer)
        assert(done and coroutine.status(co)=="dead" and result==(answer~=false))
        if answer then
            assert(batch[3].action==answer and batch[2].action=="active")
            assert(#batch[1].replace_items==1 and batch[1].replace_items[1]==chord)
        end
    end
    r.AddTakeToMediaItem,r.SetMediaItemTake_Source=nil,nil
    r.GetItemStateChunk=function(t)return true,t.chunk end
    r.SetItemStateChunk=function(t,c)t.chunk=c;return true end
    for _,flags in ipairs({"","IMGRESOURCEFLAGS 0\n"}) do
        chord.chunk="<ITEM\n"..flags.."<NOTES\n|5\n>\n>\n"
        assert(config.guard.stretchLabel(chord))
        assert(chord.chunk=="<ITEM\nIMGRESOURCEFLAGS 3\n<NOTES\n|5\n>\n>\n")
    end
    r.GetItemStateChunk,r.SetItemStateChunk=nil,nil
end
header_area="BPM: 120"
render_feedback=""
for _,fn in ipairs{"set_the_time_sig","set_the_bpm","Set_The_Current_Simulated_Userinput_Data",
    "orgainize_input_into_bars","process_data_chunks","asign_ticks_per_split_portion",
    "process_nested_split_sections","process_pushes","presentdata","Parse_Chord_Data"} do
    assert(load(assert(src:match("\n(function "..fn.."%b().-\nend)\n"),fn)))()
end
reaper.GetProjectTimeSignature2=function() return 120,4 end
reaper.TimeMap_GetTimeSigAtTime=function() return 4,4,120 end
reaper.TimeMap2_QNToTime=function(_,n) return n/2 end
reaper.GetSetMediaItemTakeInfo_String=function() return true,"take" end
reaper.GetMediaItemTakeInfo_Value=function() return 0 end
reaper.MIDI_CountEvts=function() return true,3,0,0 end
reaper.GetTrackGUID=function(t) return t.guid end
form={process_the_form=function() return "{V} 1 4 5" end}
inital_swaps=function(s) return s end
Compile_Dynamic_Track_Table=function() return rows end
PreRender_Setup=noop
Build_Single_Track,Organize_Tracks_And_Routing=count,count
local monster=Make_Monster_Drums_32_Chan
Make_Monster_Drums_32_Chan=count
Render_Chart_Contents=function()
    rendered=rendered+1
    if tracks[1] then tracks[1].selected=false end
end
local function update(switch)
    is_track_builder_open,notice,render_co=false,nil,nil
    Action_Update()
    if render_co then
        assert(coroutine.resume(render_co))
        if switch then project="B" end
        local ok,q=coroutine.resume(render_co)
        assert(ok,q)
        if type(q)=="table" then
            notice=q.title.." "..q.detail.." "..(q.more or "")
            assert(coroutine.resume(render_co,false))
        end
        assert(coroutine.status(render_co)=="dead")
        render_co=nil
        project="A"
    end
    assert(undo==0 and refresh==0 and calls==0)
end
local function parse(header,raw)
    local expanded=dofile(dir.."numbers2notes_form.lua").process_the_form(header,raw)
    return Prepare_Chart_Events({header=header,expanded=expanded})
end
local valid=assert(parse("Form: V\nBPM: 94","{V}\n1 [4 5] 6m 1/3"))
assert(valid.bpm==94 and valid.qn==16)
assert(not parse("Form: V","{V}\n1 5 2bad"))
assert(not parse("Form: V","{V}\n1 [4 5"))
assert(not parse("Form: V","{V}\n- - -"))
local checked=0
for key,song in pairs(dofile(dir.."numbers2notes_songs.lua")) do
    if type(song)=="string" and song:find("{",1,true) then
        local header,chart=song:match("^(.-)({.*)$")
        local result,why=parse(header,chart)
        if not result then
            -- Existing sample ends in 4[1]s. The old renderer wrote an error
            -- label and skipped its final chord. Never overwrite on this input.
            assert(key=="song02" and why:find("1s",1,true),key.." "..tostring(why))
        else checked=checked+1 end
    end
end
assert(checked>=5)
local personal={id="",selected=true}
tracks={personal}
update()
assert(is_track_builder_open and rendered==0)
state.BuilderRecipeV1="saved but not built"
update()
assert(is_track_builder_open and rendered==0)
local a,b={id="16_1"},{id="16_1"}
tracks={personal,a,b}
rows={{"arp1",type_id=16,mode_id=1},{"arp2",type_id=16,mode_id=1}}
update(true)
assert(not is_track_builder_open and rendered==0)
update()
assert(not is_track_builder_open and rendered==1 and state.SetupCompleteV1=="1")
assert(G_RENDER_TARGETS[16][1]==a and G_RENDER_TARGETS[16][2]==b and personal.selected)
a.guid,b.guid="{AA}","{BB}"
local bound={{"first",type_id=16,mode_id=1,recipe_row={bound_guid=a.guid}},
             {"second",type_id=16,mode_id=1,recipe_row={bound_guid=b.guid}}}
tracks={personal,b,a}
Scan_Existing_Tracks()
assert(Plan_Render_Tracks(bound,true) and bound[1].track_ptr==a and bound[2].track_ptr==b)
tracks={personal,b}
Scan_Existing_Tracks()
assert(not Plan_Render_Tracks(bound,true) and not bound[1].track_ptr and bound[2].track_ptr==b)
update()
assert(not is_track_builder_open and notice:find("arp2") and rendered==1)
tracks={personal}
update()
assert(not is_track_builder_open and notice:find("arp1") and notice:find("arp2") and rendered==1)
local grid={id="7_1",name="grid",items={{take="audio"}}}
tracks={grid}
rows={{"grid",true,false,1,type_id=7,mode_id=1}}
update()
assert(rendered==2 and not notice)
grid.items={{take="midi",C_LOCK=1,GUID="item",["P_EXT:N2N:RenderV1"]="item|old"}}
update()
assert(rendered==2 and notice:find("locked"))
grid.items={{take="midi",D_LENGTH=4}}
update()
assert(rendered==2 and notice:find("Legacy MIDI"))
grid.baseline="1"
update()
assert(rendered==3 and not notice and rows[1].overlap)
local t=grid.items[1]
t.GUID="item"
t["P_EXT:N2N:RenderV1"]=config.guard.record(t)
assert(config.guard.planItems(rows,"A",10) and rows[1].replace_items[1]==t)
t.D_POSITION=2
update()
assert(rendered==3 and notice:find("position"))
rows={{"arp1",type_id=16,mode_id=1}}
Start_Render_Coroutine()
assert(coroutine.resume(render_co))
assert(coroutine.resume(render_co))
assert(calls==3 and rendered==4 and refresh==0 and undo==0)
local jam,drums,old={},{},{}
G_DYNAMIC_TABLE={{type_id=16},{track_ptr=jam,type_id=21},{track_ptr=drums,type_id=31,is_new=true},{track_ptr=old,type_id=31}}
reaper.TrackFX_GetCount=function(track) assert(track);return 1 end
reaper.TrackFX_GetFXName=function(t) return true,t==jam and "Mood2Mode" or "Monster Drums" end
reaper.TrackFX_SetParam=function(t,_,p,v) assert(t==jam);t[p]=v end
reaper.GetMediaTrackInfo_Value=function() return 2 end
reaper.SetMediaTrackInfo_Value=function(t,k,v) assert(t==drums);t[k]=v end
Set_Mood2Mode_Parameters(0,0)
monster()
assert(jam[3]==2 and drums.I_NCHAN==32 and not old.I_NCHAN)
print("PASS first use, saved-only recipe, legacy tracks, tab switch, F8 reuse, missing tracks, media warnings, F7 and scoped FX")

-- Run the real compiler, parser, label writer, MIDI writer and region writer
-- twice. Exercise the generated ownership records on the second render.
src=src:gsub("%-%-%[%[.-%]%]", "")
local function extract(fn)
    assert(load(assert(src:match("\n(function "..fn.."%b().-\nend)\n"),fn)))()
end
for _,fn in ipairs({"place_TEXT_data","place_MIDI_data","set_the_key","Apply_Project_Settings",
    "place_special","PreRender_Setup","PostRender_Cleanup","inital_swaps"}) do extract(fn) end
assert(load(assert(src:match("(local function DeepCopy.-)\nfunction Track_Needs_Cue_Child"))))()
assert(load(assert(src:match("(function Render_Chart_Contents%b().-\nend)\n"))))()
local r=reaper
config=dofile(dir.."numbers2notes_config.lua")
config.guard=dofile(dir.."numbers2notes_protection.lua")
config.regions=dofile(dir.."numbers2notes_regions.lua")
config.SaveBuilderForProject=noop
config.LoadBuilderForProject=noop
advanced_user_setup={}
gmem_export={CheckInventory=function() return true end,UpdateGeneratedName=function() end}
form=dofile(dir.."numbers2notes_form.lua")
for _,row in ipairs(config.track_recipe) do row.active=row.type==1 or row.type==6 or row.type==16 end
History={capture=noop,rememberRender=noop}
Export_Groove_To_GMEM=noop
groove_data={};for i=1,32 do groove_data[i]=0 end
local saved,backup,serial=0,0,0
function Autosave() backup=backup+1 end
function SaveLastNumbers2NotesChart() saved=saved+1 end
Sync_Chart_Colors,Set_Back2Key_Transpositions,Set_Mood2Mode_Parameters,Generate_Spectrums,set_the_swing=noop,noop,noop,noop,noop
local timeline={}
function Generate_Arranger_Conductors(plan) place_special(plan);return {} end
function Export_To_GMEM(item) assert(item and #item.take>0);return 0,0 end
function r.CountProjectMarkers() return #timeline,0,#timeline end
function r.EnumProjectMarkers3(_,i) return 1,true,table.unpack(timeline[i+1]) end
function r.AddProjectMarker2(_,region,x,y,name,_,color)
    serial=serial+1;timeline[#timeline+1]={x,y,name,serial,color};return serial
end
function r.DeleteProjectMarkerByIndex(_,i) table.remove(timeline,i+1);return true end
r.TimeMap2_beatsToTime=r.TimeMap2_QNToTime
r.ColorToNative=function() return 1 end
local function make(track)
    serial=serial+1
    local item={GUID="id"..serial}
    table.insert(track.items,item)
    return item
end
r.AddMediaItemToTrack=make
function r.CreateNewMIDIItemInProj(track,a,b)
    local item=make(track)
    item.take={}
    item.D_POSITION=a/2
    item.D_LENGTH=(b-a)/2
    return item
end
function r.GetMediaItemTake(item) return item.take end
function r.TakeIsMIDI(t) return type(t)=="table" end
function r.CountTakes(item) return item.take and 1 or 0 end
function r.DeleteTrackMediaItem(track,item)
    for i,v in ipairs(track.items) do if v==item then table.remove(track.items,i);return true end end
    error("unexpected item")
end
function r.GetSetMediaItemInfo_String(item,k,v,set)
    if set then item[k]=v end
    return true,item[k] or ""
end
function r.GetSetMediaTrackInfo_String(track,k,v,set)
    if k=="P_EXT:N2N:ID" then return true,track.id end
    return r.GetSetMediaItemInfo_String(track,k,v,set)
end
function r.MIDI_GetHash(t) return true,tostring(#t) end
function r.GetMediaItemInfo_Value(t,k) return t[k] or 0 end
function r.SetMediaItemInfo_Value(t,k,v) t[k]=v end
function r.ULT_SetMediaItemNote(item,note) item.P_NOTES=note end
function r.MIDI_InsertNote(t,...) t[#t+1]={...};return true end
function r.MIDI_GetProjQNFromPPQPos(_,ppq) return ppq/960 end
header_area="Title: Demo\nForm: V C\nKey: F\nBPM: 120"
do
    extract("N2N_PrintChartData");extract("numbers_to_letters");extract("letters_to_numbers")
    N2N_Lifecycle={chart_notes="Start soft"}
    local old=chord_table
    local song=N2N_PrintChartData(header_area,"{V}\n1 4 5 1\n{C}\n1 6m 4 5",false)
    assert(song.chartNotes=="Start soft" and #song.sections==2 and #song.sections[1].bars==4 and chord_table==old)
    N2N_Lifecycle=nil
end
chord_charting_area="{V}\n1 4 5 1\n{C}\n1 6m 4 5"
tracks={}
for i,tr in ipairs(Compile_Dynamic_Track_Table(config.track_recipe)) do
    tracks[i]={name=tr[1],guid="{"..i.."}",id=tr.type_id.."_"..tr.mode_id,items={}}
end
calls=0
gmem_export.CheckInventory=function() return false end
update()
assert(saved==0 and backup==0 and #timeline==0 and #tracks[1].items==0 and render_feedback:find("Core inventory unavailable"))
gmem_export.CheckInventory=function() return true end
update()
assert(not notice and saved==1 and #timeline==2,notice)
local personalText=make(tracks[1])
personalText.P_NOTES="My comment"
local count=#tracks[1].items
assert(count>8)
timeline[#timeline+1]={0,3,"Personal",999,0}
update()
assert(not notice and saved==2 and backup==2 and #timeline==3 and timeline[1][3]=="Personal",notice)
assert(#tracks[1].items==count and tracks[1].items[1]==personalText and not personalText.I_CUSTOMCOLOR)
chord_charting_area="{V}\n1 2invalid 5\n{C}\n1"
update()
assert(not notice and config.select_render and render_feedback:find("2invalid") and saved==2 and backup==2 and #timeline==3 and #tracks[1].items==count)
print("PASS repeated real F8 compilation, parsing, label and MIDI generation, region rebuild, personal text and invalid chord rejection")

for _,case in ipairs({
    {"{V}\n1 = 120 5\n{C}\n1", '"= 120". Use "=120"'},
    {"{B}\n= 85\n{V}\n1 = 120 5\n{C}\n1", '"= 120". Use "=120"'},
    {"{V}\n1 = oops 5\n{C}\n1", '"= oops"'},
    {"{V}\n1 [4 5\n{C}\n1", 'Missing "]"'},
    {"{V}\n1 =oops 5\n{C}\n1", '"=oops"'},
    {"{V}\n1 =9999 5\n{C}\n1", '=9999'},
    {"{V}\n1 4", "missing in the Chart"}
}) do
    local prior=render_feedback
    config.select_render=nil
    chord_charting_area=case[1]
    update()
    assert(not notice and config.select_render and render_feedback:sub(1,#prior)==prior)
    assert(render_feedback:sub(#prior+1):find(case[2],1,true),render_feedback)
    assert(saved==2 and backup==2 and #timeline==3 and #tracks[1].items==count)
end
local tempo=assert(parse("Form: V","{V}\n1 =120 5"))
assert(tempo.changes[1].bpm==120)

-- Empty charts must still allow explicit setup without entering musical render.
assert(load(assert(src:match("(function config%.ChartIsBlank%b().-\nend)"))))()
assert(load(assert(src:match("(local function Safe_Add_FX.-)\nfunction Organize_Tracks_And_Routing"))))()
extract("Organize_Tracks_And_Routing")
extract("Track_Needs_Cue_Child")
assert(src:find('Start_Render_Coroutine("setup")',1,true))
r.time_precise=function() return 100 end
r.SetTrackColor,r.SetTrackUIVolume,r.TrackList_AdjustWindows,r.UpdateArrange=noop,noop,noop,noop
r.SetMediaTrackInfo_Value=function(t,k,v) t[k]=v end
function r.InsertTrackAtIndex(i)
    assert(i==#tracks)
    tracks[i+1]={items={},guid="{"..(i+1).."}"}
end
local get=r.GetSetMediaTrackInfo_String
function r.GetSetMediaTrackInfo_String(t,k,v,set)
    if k=="P_EXT:N2N:ID" and set then t.id=v end
    return get(t,k,v,set)
end
for _,row in ipairs(config.track_recipe) do
    row.active=row.type==6 or row.type==7
    row.bound_guid=nil
end
for _,key in ipairs({"F7","F8"}) do
    tracks,state,render_co,is_track_builder_open={}, {},nil,false
    chord_charting_area=key=="F7" and "" or "{#}\n- -\n{I}\n{V}\n{C}"
    local before=#timeline
    if key=="F7" then Action_SetupAndRender() else Action_Update() end
    assert(is_track_builder_open and not render_co)
    Start_Render_Coroutine("setup")
    assert(coroutine.resume(render_co))
    assert(coroutine.resume(render_co))
    assert(coroutine.status(render_co)=="dead" and #tracks==2 and tracks[1].B_SHOWINTCP==1)
    assert(state.SetupCompleteV1=="1" and not state.ChartTempoV1)
    local existing=make(tracks[1])
    existing.P_NOTES="Keep"
    render_co=nil
    Action_Update()
    assert(not render_co and #tracks==2)
    Start_Render_Coroutine("setup")
    assert(coroutine.resume(render_co))
    assert(coroutine.resume(render_co))
    assert(#tracks==2 and tracks[1].items[1]==existing and #timeline==before)
    assert(saved==2 and backup==2 and undo==0 and refresh==0)
end
print("PASS blank F7 and first F8 setup, real track creation, no duplicate tracks or chart changes")

-- The previous Setup produced a chart and a grid. Remove the grid, then
-- exercise all three decisions using real compilation and track creation.
render_co=nil
Make_Monster_Drums_32_Chan=monster
calls=0
local surviving=tracks[1]
local removed=table.remove(tracks)
local oldGuid=removed.guid
surviving.P_NAME="My track"
surviving["P_EXT:N2N:GeneratedV1"]="1"
r.GetTrackName=function(t) return true,t.P_NAME end
local userItem=surviving.items[1]
chord_charting_area="{V}\n1 4 5 1\n{C}\n1 6m 4 5"
Export_To_GMEM=function() return 0,0 end
r.ShowMessageBox=function(msg) error("Native alert: "..msg) end
r.InsertTrackAtIndex=function(i)
    assert(i==1 and #tracks==1)
    tracks[2]={items={},guid="{REPAIRED}"}
end
local function missingChoice(answer,switch)
    render_co=nil
    Action_Update()
    assert(coroutine.resume(render_co))
    local ok,question=coroutine.resume(render_co)
    assert(ok,question)
    assert(question.options[1][1]=="repair" and question.options[2][1]=="skip")
    assert(question.cancel=="Cancel the update")
    assert(#tracks==1 and undo==0 and refresh==0)
    if switch then project="B" end
    local done,msg=coroutine.resume(render_co,answer)
    assert(done,msg)
    assert(coroutine.status(render_co)=="dead" and undo==0 and refresh==0)
    project="A"
    assert(tracks[1]==surviving and surviving.P_NAME=="My track" and surviving.items[1]==userItem)
end
missingChoice(false)
missingChoice("repair",true)
assert(saved==2 and #tracks==1)
missingChoice("skip")
assert(#tracks==1 and saved==3 and #surviving.items>1)
missingChoice("repair")
assert(#tracks==2 and saved==4 and tracks[2].id==removed.id and tracks[2].guid~=oldGuid)
assert(#tracks[2].items==1 and tracks[2].items[1].take)
update()
assert(#tracks==2 and saved==5 and not notice)
local a,b,c,fx={},{},{},{}
local sends={}
r.GetTrackNumSends=function()return 0 end
r.CreateTrackSend=function(from,to)
    assert(from==c or to==c)
    sends[#sends+1]={from,to}
    return 0
end
r.SetTrackSendInfo_Value=noop
Organize_Tracks_And_Routing({
    {track_ptr=a,type_id=17,mode_id=0,[6]={2,3}},
    {track_ptr=b,type_id=16,mode_id=1},
    {track_ptr=c,type_id=16,mode_id=1,is_new=true},
    {track_ptr=fx,type_id=30,mode_id=1}
},true)
assert(#sends==2 and sends[1][1]==a and sends[1][2]==c and sends[2][2]==fx)
print("PASS cancel, stale review, skip, repair, next update and scoped sends")

-- New return sends carry audio only. Existing levels and routing survive.
local dry,reverb,delay={},{},{}
local original={P_DESTTRACK=reverb,D_VOL=.37,I_MIDIFLAGS=7}
local routes={original}
r.GetTrackNumSends=function(t) assert(t==dry);return #routes end
r.GetTrackSendInfo_Value=function(_,_,index,key) return routes[index+1][key] end
r.CreateTrackSend=function(t,d)
    assert(t==dry and d==delay)
    routes[#routes+1]={P_DESTTRACK=d}
    return #routes-1
end
r.SetTrackSendInfo_Value=function(_,_,index,key,v) routes[index+1][key]=v end
local setup={{track_ptr=dry,type_id=42,mode_id=1},
    {track_ptr=reverb,type_id=30,mode_id=1},{track_ptr=delay,type_id=30,mode_id=1,initial_send_level=0}}
setup[3].return_ready=false
Organize_Tracks_And_Routing(setup,false)
assert(#routes==1)
setup[3].return_ready=true
Organize_Tracks_And_Routing(setup,false)
Organize_Tracks_And_Routing(setup,false)
assert(#routes==2 and original.D_VOL==.37 and original.I_MIDIFLAGS==7)
assert(routes[2].I_MIDIFLAGS==31 and routes[2].D_VOL==0)
print("PASS separate audio sends, no duplicates, preserve custom sends, skip failed returns")
