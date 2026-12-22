-- @noindex
-- Run with Lua 5.4 from repo root. Uses a virtual filesystem and mocked REAPER UI.
local path=arg[1] or "Scripts/Notes2Numbers/Numbers2Notes.lua"
local f=assert(io.open(path))
local src=f:read("a"):gsub("\r\n","\n");f:close()
local code=assert(src:match("(N2N_Lifecycle.chart_notes = .-)user_left_section_empty")).."\n"..assert(src:match("(local History = {}.-)%-%- End HISTORY"))
local fs,btn,dest,prj,disabled,popup={},nil,nil,"song1",false,false
local fail,dialogs,alerts=false,0,0
local function noop() end
local function click(label) return not disabled and label==btn end

local function open(p,m)
 if m=="rb" then
  if fs[p] then return {read=function() return fs[p] end,close=function()return true end} end
  return
 end
 if fail and p:find(fail,1,true) then return nil end
 return {write=function(_,s) fs[p]=s;return true end,close=function()return true end}
end
local names
local function enumerate(d,i)
 if i==-1 then
  names={}
  for k in pairs(fs) do
   if k:match("^(.*)/[^/]+$")==d then names[#names+1]=k:match("[^/]+$") end
  end
 else return names[i+1] end
end
local row,query=0,nil
local arrow
local R={
 ImGui_IsWindowFocused=function()return true end,
 ImGui_Key_DownArrow=function()return 1 end,ImGui_Key_UpArrow=function()return -1 end,
 ImGui_IsKeyPressed=function(_,key)return key==arrow end,ImGui_IsItemVisible=function()return true end,
 ImGui_GetContentRegionAvail=function()return 1000,600 end,
 ImGui_GetFrameHeightWithSpacing=function()return 20 end,
 ImGui_BeginChild=function()return true end,ImGui_EndChild=noop,
 ImGui_PushStyleColor=noop,ImGui_PopStyleColor=noop,ImGui_TextColored=noop,
 ImGui_Col_ChildBg=noop,ImGui_Col_Text=noop,ImGui_Col_Header=noop,
 ImGui_Col_HeaderActive=noop,ImGui_Col_HeaderHovered=noop,ImGui_Separator=noop,
 ImGui_CalcTextSize=function(_,text)return #text*8 end,
 ImGui_IsItemHovered=noop,ImGui_PushID=noop,ImGui_PopID=noop,
 ImGui_InputTextWithHint=function()return query~=nil,query end,
 ImGui_SmallButton=function(_,label)return click(label) end,
 ImGui_Selectable=function()row=row+1;return click(row) end,
 genGuid=function()return "GUID" end,GetResourcePath=function()return "demo" end,
 EnumProjects=function()return {},prj end,RecursiveCreateDirectory=noop,EnumerateFiles=enumerate,
 ImGui_RadioButton=function(_,label)return click(label) end,ImGui_Button=function(_,label)return click(label) end,
 ImGui_Text=noop,ImGui_SameLine=noop,ImGui_InputTextMultiline=function(_,id,s) RENDERED=s end,
 ImGui_BeginDisabled=function()disabled=true end,ImGui_EndDisabled=function()disabled=false end,
 ImGui_OpenPopup=function()popup=true end,ImGui_CloseCurrentPopup=function()popup=false end,
 ImGui_BeginPopupModal=function()return popup end,ImGui_EndPopup=noop,ImGui_InputTextFlags_ReadOnly=noop,
 ImGui_WindowFlags_AlwaysAutoResize=noop,ImGui_InputText=noop,ImGui_SetNextItemWidth=noop,
 JS_Dialog_BrowseForSaveFile=function() dialogs=dialogs+1;return dest and 1 or 0,dest or "" end,
 MB=function()alerts=alerts+1;return 7 end
}
local env=setmetatable({reaper=R,N2N_Lifecycle={mono_input=function(_,_,text) RENDERED=text end},io={open=open},os={date=os.date,remove=function(x)fs[x]=nil end,
 rename=function(x,y) fs[y]=fs[x];fs[x]=nil;return true end},chart_editors={{revision=0}},
 groove_data={},set_the_key=function()return "F" end,letters_to_numbers=function()return "1 4" end},{__index=_G})
for i=1,32 do env.groove_data[i]=i/64 end
local function start()
 return assert(load(code.."\nreturn History","@demo/Numbers2Notes.lua","t",env))()
end
local H=start()
local function draw(s) row=0;btn=s;H.draw();btn=nil end
env.header_area="Title: Test\nKey: F\nBPM: 108"
env.lyrics_charting_area="test lyrics";env.notes_charting_area="notes"
env.chord_charting_area="1 4";H.tick(0);assert(H.capture());assert(H.capture())
env.last_charting_tab=7;env.chord_charting_area_letters="F  Bb";H.tick(61)
env.chord_charting_area_letters="draft"
H.refresh=true;draw(1);assert(RENDERED:find("F  Bb",1,true))
arrow=1;draw();assert(RENDERED:find("1 4",1,true))
arrow=-1;draw();assert(RENDERED:find("F  Bb",1,true) and env.chord_charting_area_letters=="draft")
arrow=nil
query="absent";draw();assert(row==0 and RENDERED:find("No snapshots"))
query="Test";draw(1);query=nil
assert(row==2 and RENDERED:find("F  Bb",1,true) and env.chord_charting_area_letters=="draft")
draw("Load Chart");assert(popup);draw("Cancel");assert(not popup and dialogs==0)
draw("Load Chart");draw("Save and Load");assert(dialogs==1 and env.chord_charting_area_letters=="draft")
dest="demo/ChordCharts/old.txt";fail="old.txt"
draw("Load Chart");draw("Save and Load");assert(alerts==1 and env.chord_charting_area_letters=="draft")
fail=false
draw("Load Chart");draw("Save and Load")
assert(env.chord_charting_area_letters=="F  Bb" and H.goto_tab==7 and fs[dest]:find("draft"))
assert(env.groove_data[32]==0.5 and env.lyrics_charting_area=="test lyrics")
H=start();H.refresh=true;draw(2);assert(RENDERED:find("draft"))
query="";draw("Saved Files");query=nil;assert(RENDERED:find("draft"))
local original=fs[dest]
env.last_charting_tab=1;env.chord_charting_area="unsaved"
dest="demo/ChordCharts/new.txt";fail="/History/";assert(H.save());H.refresh=false
local before=dialogs
fail="/History/";draw("Load Chart");assert(env.chord_charting_area=="unsaved" and dialogs==before)
fail=false;draw("Load Chart");assert(env.chord_charting_area_letters=="draft" and dialogs==before)
prj="song2";draw("This Project");assert(RENDERED:find("No snapshots"))
for i=1,120 do env.chord_charting_area_letters="take "..i;assert(H.capture()) end
local count=0;for k in pairs(fs)do if k:match("%.n2h$") then count=count+1 end end
assert(count==100 and fs["demo/ChordCharts/old.txt"]==original)
H=start();H.refresh=true;draw();assert(RENDERED:find("take 120"))
print("PASS two-pane preview, search, canceled and failed saves, archive failure, Letters, groove, legacy files, project filter, restart and 100-entry retention")

-- A draft save and failed publication must leave the previous render intact.
fail=false
env.last_charting_tab=1
env.header_area="Title: With/Slash"
env.chord_charting_area="1 4 5"
local rendered=H.writeChart("render")
local old=fs[rendered]
assert(old and old:find("1 4 5"))
env.chord_charting_area="1 6m 4 5"
local draft=H.writeChart("draft")
assert(draft~=rendered and fs[draft]:find("1 6m 4 5") and fs[rendered]==old)
local first,second=H.writeChart("backup"),H.writeChart("backup")
assert(first~=second and fs[first]==fs[second] and first:find("With%-Slash"))
fail=".tmp"
assert(not pcall(H.writeChart,"render") and fs[rendered]==old)
fail=false
local rename=env.os.rename
env.os.rename=function(a,b)
    if b==rendered and a:match("%.tmp$") then return false end
    return rename(a,b)
end
assert(not pcall(H.writeChart,"render") and fs[rendered]==old)
env.os.rename=rename
assert(H.writeChart("render")==rendered and fs[rendered]~=old)
print("PASS draft isolation, distinct timestamped backups, failed writes and rename recovery")

-- The last render belongs to the project and survives a fresh editor instance.
local records,updates={},0
R.EnumProjects=function()return prj,prj end
R.GetProjExtState=function(p,_,key) assert(key=="RenderedChartV1"); return 1,records[prj] or "" end
R.SetProjExtState=function(p,_,key,v) assert(key=="RenderedChartV1");records[p]=v;return 1 end
env.Action_Update=function() updates=updates+1 end
env.chord_charting_area="1  4"
env.last_charting_tab=1
popup=false
H.afterLoad();H.offerUpdate();assert(not popup and not H.updateNeeded())
H.rememberRender(prj,{header=env.header_area,raw=env.chord_charting_area})
H=start()
env.last_charting_tab=7;env.chord_charting_area_letters="F Bb"
H.afterLoad();H.offerUpdate();assert(not popup and not H.updateNeeded())
env.last_charting_tab=1
env.chord_charting_area="1 5"
assert(H.updateNeeded() and not popup)
H.afterLoad();H.offerUpdate();assert(popup)
btn="Load Chart Only";H.offerUpdate();assert(not popup and updates==0 and H.updateNeeded())
btn="Update Arrangement";H.afterLoad();H.offerUpdate();assert(not popup and updates==1 and H.updateNeeded())
btn=nil;H.afterLoad();H.offerUpdate();assert(popup)
local prior=prj;prj="unrendered";btn="Update Arrangement";H.offerUpdate()
assert(not popup and updates==1 and not H.updateNeeded())
prj=prior;env.chord_charting_area="1 4";assert(not H.updateNeeded())
env.groove_data[2]=1;assert(H.updateNeeded())
H.rememberRender(prj,{header=env.header_area,raw=env.chord_charting_area})
assert(not H.updateNeeded())
env.header_area="Key: G";assert(H.updateNeeded())

-- The update cue changes only the button and never the action or its neighbors.
local colors,now={},0
R.time_precise=function()return now end
for _,key in ipairs({"Text","Button","ButtonHovered","ButtonActive"}) do
    R["ImGui_Col_"..key]=function()return key end
end
R.ImGui_PushStyleColor=function(_,key,color)colors[key]=color end
local fill
R.ImGui_Button=function(_,label,w,h)
    assert(label=="Update" and w==60 and h==30)
    fill=colors.Button
    if fill then assert(colors.Text==0xFFFFFFFF and colors.ButtonHovered and colors.ButtonActive) end
    return btn==label
end
R.ImGui_PopStyleColor=function(_,n)assert(n==4);colors={} end
btn=nil
H.updateButton(60,30);assert(fill==0x984208FF and not next(colors))
now=2;H.updateButton(60,30);assert(fill==0xAE5008FF and not next(colors))
env.render_co=true;H.updateButton(60,30);assert(not fill)
env.render_co=nil;btn="Update";H.updateButton(60,30);assert(updates==2 and not next(colors))
H.rememberRender(prj,{header=env.header_area,raw=env.chord_charting_area})
btn=nil;H.updateButton(60,30);assert(not fill)

-- Route Core requests through the real chart reader and defer application
-- until the correct project is bound for its next editor frame.
R.N2N_DraftContextV1=function()return true end
R.GetExtState=function()return "2/8" end
R.GetPlayStateEx=function()return 0 end
R.GetUserFileNameForRead=function()return true,"folder/Manifest.tsv" end
R.EnumerateSubdirectories=function(_,i)if i==0 then return "Test" end end
R.file_exists=function()return true end
R.ImGui_GetWindowPos=function()return 0,0 end
R.ImGui_GetWindowSize=function()return 1000,800 end
R.ImGui_SetNextWindowPos=noop;R.ImGui_SetNextWindowSize=noop;R.ImGui_Cond_Appearing=noop
R.ImGui_PushStyleColor=noop;R.ImGui_PopStyleColor=noop
R.ImGui_TextWrapped=noop
R.ImGui_Button=function(_,name)return name==btn end
env.config={}
local calls=0
local prior=H.backupDocument()
env.gmem_export={
PatternDestinations=function()return true,{} end,
BrowsePatternBackup=function(dir)
    assert(dir=="demo/Data/Numbers2Notes/Pattern Backups/")
    return R.GetUserFileNameForRead()
end,
ReviewPatternBackup=function()return {rows={}} end,
DrawPatternDialog=function(q)
    assert(q.parentX==500 and q.parentY==400)
    return true,q.files and 8 or 6
end,BackUpPatterns=function(chart,report,restore)
    calls=calls+1
    assert((chart~=nil)==(calls%2==0))
    if restore then
        assert(restore.path=="folder/Manifest.tsv")
        if chart then restore.prepareChart(prior)() else assert(not restore.prepareChart) end
    end
    report("done")
end}
env.chord_charting_area="1 2 3 4"
for _,mode in ipairs({"backup","backupchart","restore","restorechart"}) do
    H.patternRequest="patterns:"..mode..":2/8"
    H.patternFrame()
    if H.patternReview then
        btn=mode=="restore" and "Restore Patterns" or "Restore Patterns and Chart"
        H.patternDialog();H.patternDialog()
    end
    assert(env.chord_charting_area=="1 2 3 4")
end
assert(calls==4 and H.restored)
H.patternFrame()
assert(H.backupDocument()==prior)
print("PASS four Core pattern commands and editable chart restore")
