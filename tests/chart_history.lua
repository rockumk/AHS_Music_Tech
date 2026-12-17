-- @noindex
-- Run with Lua 5.4 from repo root. Uses a virtual filesystem and mocked REAPER UI.
local path=arg[1] or "Scripts/Notes2Numbers/Numbers2Notes.lua"
local f=assert(io.open(path))
local src=f:read("a"):gsub("\r\n","\n");f:close()
local code=assert(src:match("(local History = {}.-)%-%- End HISTORY"))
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
local R={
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
draw(2);assert(RENDERED:find("1 4",1,true))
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
