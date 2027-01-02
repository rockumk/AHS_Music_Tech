-- Run from src using Lua 5.4. No live REAPER access.
local dir="Scripts/Notes2Numbers/"
package.path=dir.."?.lua;"..package.path
local f=assert(io.open(dir.."Numbers2Notes.lua","rb"))
local source=f:read("a"):gsub("\r\n","\n")
f:close()
for _,name in ipairs{"set_the_time_sig","orgainize_input_into_bars","process_data_chunks","N2N_PrintChartData"} do
    assert(load(assert(source:match("function "..name.."%b().-\nend")),"@"..name))()
end
form=require("numbers2notes_form")
config={regions={},playerOptions=function()return {} end}
N2N_Lifecycle={}
musictheory={key_table={C=true},root_table={["1"]=1,["4"]=4,["5"]=5,["6"]=6,["7"]=7},type_table={z=true,m=true}}
function numbers_to_letters(_,s) return (s:gsub("1","C")) end
function letters_to_numbers(_,s) return (s:gsub("C","1")) end
function Get_Stretched_ABCD_Index() return 1 end
local guard=require("numbers2notes_protection")
local M=require("numbers2notes_edit")
local codec=require("numbers2notes_project_state")
local ns="N2N_CORE_DRAFT_V1"
local ext,p,now,rev,serial,activation,bytes={}, {},0,0,0,1,""
local function stamp() return "2/"..activation.."/"..rev end
local function set(n,k,v) ext[n..k]=v end
local function get(n,k) return ext[n..k] or "" end
reaper={EnumProjects=function()return p,"" end,GetExtState=get,SetExtState=set,DeleteExtState=function(n,k)set(n,k,nil)end,
    CountTracks=function()return 0 end,CountProjectMarkers=function()return 0 end,
    time_precise=function()return now end,genGuid=function()serial=serial+1;return "id"..serial end,
    N2N_OpenGUI=function() return true end,
    N2N_QueryContextV1=function()return stamp().."/0/0/1" end,
    N2N_DraftContextV1=function() set(ns,"context","2/"..activation);return true end,
    N2N_ReadDraftV1=function()set(ns,"response",stamp().."|"..bytes);return true end,
    N2N_WriteDraftV1=function()
        local s,v=get(ns,"request"):match("^([^|]+)|(.*)$")
        if s~=stamp() then return false end
        bytes=v;rev=rev+1;set(ns,"response",stamp().."|");return true
    end}
local A=dofile(dir.."N2N_API.lua")
local L=N2N_Lifecycle
groove_data={}
local archive=true
local function bind()
    L.draft=require("numbers2notes_project_editor").new(reaper,
        {capture=function()return archive end,attachDraft=function()return p end,draftOwner=function()return p end},codec,L)
end
bind()
local function validate(c)
    M.validate(c,N2N_PrintChartData,musictheory,guard,numbers_to_letters,letters_to_numbers)
end
local function frame(id,expected,busy,update)
    L.draft.begin()
    M.frame(reaper,L,codec,busy,validate,update or function()return true end,false)
    L.draft.finish()
    local status,err=A.GetEditStatus(id)
    assert(status==expected,tostring(status).." expected "..tostring(expected).." "..tostring(err))
end
reaper.N2N_GetVersion=function()return "0.4.0-rc.1" end
reaper.N2N_GetCapabilities=function()return "context-v1,chart-history-v1" end
assert(A.CheckCompatibility("0.4.0-rc.1",{"chart-transaction-v1","chart-position-v1"}))
assert(not A.CheckCompatibility("0.4.0"))
assert(not A.CheckCompatibility(nil,{"missing"}))
local c=assert(A.GetChart())
local function checkDuration(source,i,note,expected,barIndex,eventIndex)
    c.numbers=source
    assert(A.InsertChord(c,i,"5/7",note))
    assert(c.numbers==expected,c.numbers)
    validate(c)
    local bar=N2N_PrintChartData(c.header,c.numbers,false).sections[1].bars[barIndex or 1]
    local event=bar[eventIndex or 1]
    local top,den=bar[1].meter.top,bar[1].meter.den
    local a,b=tostring(note):match("(%d+)/(%d+)")
    local want=a and a/b or note
    if tostring(note):match("%.$") then want=want*1.5 end
    assert(event.num=="5/7" and math.abs(event.length*top/den-want)<1e-9)
end
checkDuration("1 4",1,"1/4","[5/7 3(1)] 4")
checkDuration("[1 4]",2,"1/8","[1 (5/7 3(4))]",1,2)
checkDuration("[1 3(4)]",2,"1/4","[1 3((5/7 2(4)))]",1,2)
checkDuration("1 =3/4, 90, 20% 4",2,"1/4","1 =3/4, 90, 20% [5/7 2(4)]",2)
checkDuration("TS=6/8 1",1,"1/4.","TS=6/8 [5/7 1]")
checkDuration("=12/8 1",1,"3/8","=12/8 [5/7 3(1)]")
checkDuration("=2/4 1",1,0.25,"=2/4 [5/7 1]")
checkDuration("1",1,"1/12","[5/7 11(1)]")
checkDuration("",1,"1/4","[5/7 3(-)]")
checkDuration("1",2,"1/2","1 [5/7 -]",2)
checkDuration("1",1,"1/1","5/7 1")
c.numbers="[1 4]"
for _,v in ipairs{"1/0","0/4","3/4","quarter",-1,"1/2"} do
    assert(not A.InsertChord(c,1,"5",v) and c.numbers=="[1 4]")
end
c.mode=7;c.letters="C"
assert(A.InsertChord(c,1,"G","1/4") and c.letters=="[G 3(C)]")
c.mode=1
print("PASS timed insertion, nested splits, all five meters, append, letters and rejected edits")
c.numbers="{V1} TS=3/4, 90, 20% [1 5/7] 2(6m 4) <1"
local t=A.GetChordTokens(c)
assert(#t==5 and t[2].text=="5/7" and t[4].text=="4")
assert(A.SetChord(c,5,"4") and c.numbers:sub(-2)=="<4")
assert(not A.SetChord(c,0,"4") and not A.InsertChord(c,1,"4 4"))
c.numbers="{V1} 1 4 5/7"
c.notes="preserve";c.chart_notes="chart notes";c.lyrics="words"
assert(A.InsertChord(c,2,"6m"));assert(A.DeleteChord(c,3))
assert(c.numbers=="{V1} 1 6m 5/7")
local tx=assert(A.BeginChartEdit())
tx.numbers="1 =6/8 [4 1] =12/8 5"
assert(A.InsertChordAt(tx,1,2,"4","1/4"))
assert(A.SetChordAt(tx,2,2,"5"))
assert(A.DeleteChordAt(tx,3,3,"3/8"))
assert(tx.numbers=="[1 4 2(1)] =6/8 [4 5] =12/8 [2(5) - 5]",tx.numbers)
validate(tx)
assert(not A.InsertChordAt(tx,2,3,"1","1/4"))
assert(not A.SetChordAt(tx,1,1,"5","1/2"))
assert(not A.SetChordAt(tx,4,1,"5"))
tx.numbers="[1 3(4)]"
assert(A.SetChordAt(tx,1,2.5,"5","1/8"))
assert(tx.numbers=="[1 3((4 5 4(4)))]",tx.numbers)
validate(tx)
assert(A.CancelChartEdit(tx) and not A.CommitChartEdit(tx))
local id=assert(A.SetChart(c))
assert(not A.Update() and A.GetEditStatus(id)=="queued")
frame(id,"saved")
assert(rev==1 and chord_charting_area==c.numbers and not A.SetChart(c))
bind()
c=assert(A.GetChart())
assert(c.chart_notes=="chart notes" and c.notes=="preserve" and c.lyrics=="words")
for _,bad in ipairs{"[1","1 invalid","-","[ ]"} do
    c.numbers=bad
    frame(assert(A.SetChart(c)),"rejected")
    assert(rev==1)
end
c.numbers="4"
archive=false;frame(assert(A.SetChart(c)),"rejected");archive=true
frame(assert(A.SetChart(c)),"rejected",true)
id=assert(A.SetChart(c));now=20;frame(id,nil);assert(rev==1)
id=assert(A.SetChart(c));activation=2;frame(id,"rejected")
assert(rev==1)
c=assert(A.GetChart());c.mode=7;c.letters="C C"
id=assert(A.SetChart(c,{update=true}));frame(id,"updating")
assert(rev==2 and chord_charting_area=="1 1")
L.editPublished=true;frame(id,"updated")
id=assert(A.Update());frame(id,"updating");frame(id,"update_failed")
c=assert(A.GetChart());c.letters="C"
frame(assert(A.SetChart(c,{update=true})),"update_failed",false,function()return false,"F7 first" end)
assert(rev==3 and A.GetChart().letters=="C")
tx=assert(A.BeginChartEdit())
assert(A.SetChordAt(tx,1,1,"C","1/4"))
tx.notes="transaction"
frame(assert(A.CommitChartEdit(tx)),"saved")
assert(not A.CommitChartEdit(tx) and A.GetChart().notes=="transaction")
frame(assert(A.UndoChart()),"saved")
assert(A.GetChart().notes=="preserve" and A.GetChart().letters=="C")
assert(rev==5)
-- Reject an in-flight request when the user saves a newer revision.
c=assert(A.GetChart())
c.letters="C C C"
id=assert(A.SetChart(c))
L.draft.begin()
notes_charting_area="newer manual edit"
L.draft.finish()
frame(id,"rejected")
assert(A.GetChart().notes=="newer manual edit" and rev==6)
frame(assert(A.UndoChart()),"rejected")
-- A newer direct Core write invalidates even a fresh request on a stale editor.
rev=rev+1
c=assert(A.GetChart())
c.letters="C C"
frame(assert(A.SetChart(c)),"rejected")
assert(A.GetChart().letters=="C" and rev==7)
print("PASS written chord edits, parser, History, revision guards, persistence, letters, Update and failure handling")
