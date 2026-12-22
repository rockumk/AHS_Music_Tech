local dir="Scripts/Notes2Numbers/"
local adapter=dofile(dir.."numbers2notes_project_editor.lua")
local codec=dofile(dir.."numbers2notes_project_state.lua")
local selected=1
local id="1/1"
local docs,shared,writes={},{},0
local function stamp()return id.."/"..writes.."|" end
local r={
 EnumProjects=function()return selected,selected==1 and "" or "legacy.rpp" end,
 N2N_DraftContextV1=function() shared.context=id;return true end,
 GetExtState=function(_,k)return shared[k] or "" end,
 SetExtState=function(_,k,v)shared[k]=v end,DeleteExtState=function(_,k)shared[k]=nil end,
 CountTracks=function()return 0 end,CountProjectMarkers=function()return 0 end,
 N2N_ReadDraftV1=function()shared.response=stamp()..(docs[selected] or "");return true end,
 N2N_WriteDraftV1=function()
   if shared.request:sub(1,#stamp())~=stamp() then return false end
   docs[selected]=shared.request:sub(#stamp()+1)
   writes=writes+1;shared.response=stamp();return true
 end,
 ShowConsoleMsg=function()error("Unexpected warning")end
}
local history={attachDraft=function()return selected end,draftOwner=function()return selected end,
 capture=function(owner)assert(owner~=selected);return true end}
groove_data={};chord_charting_area="initial"
local life={}
local state=adapter.new(r,history,codec,life)
local function idle() state.begin();state.finish() end
idle();assert(writes==0)
state.begin();chord_charting_area="1 5\n  ";groove_data[1]=0.125;state.finish()
assert(writes==1 and codec.decode(docs[1]).numbers=="1 5\n  ")
idle();assert(writes==1)
life.include_project_notes=true
selected,id=2,"2/2";idle()
assert(not life.include_project_notes and life.chart_notes=="")
assert(chord_charting_area=="1 5\n  " and not docs[2] and groove_data[1]==0.125 and writes==1)
state.begin();life.chart_notes="Only B";last_charting_tab=7;chord_charting_area_letters="G  D";state.finish()
selected,id=1,"1/3";idle();assert(life.chart_notes=="")
assert(chord_charting_area=="1 5\n  " and groove_data[1]==0.125 and writes==2)
selected,id=2,"2/4";idle();assert(life.chart_notes=="Only B")
assert(chord_charting_area_letters=="G  D" and last_charting_tab==7)
state.begin();chord_charting_area_letters="";state.finish()
assert(codec.decode(docs[2]).letters=="" and writes==3)
print("PASS editor idle, exact edit, legacy, A-B-A, letters, groove, clear")
state.begin(); life.chart_notes="Updated B"; state.finish()
assert(codec.decode(docs[2]).chart_notes=="Updated B" and writes==4)
state.begin(); life.chart_notes=""; state.finish()
assert(docs[2]:sub(1,2)=="D1" and codec.decode(docs[2]).chart_notes=="" and writes==5)
print("PASS chart-note-only changes and clearing back to D1")

local save=r.N2N_WriteDraftV1
local copies=0
history.capture=function(who)assert(who==selected);copies=copies+1;return true end
r.N2N_WriteDraftV1=function()return false end
state.begin();life.chart_notes="A";state.finish()
assert(state.problem=="Core rejected Chart Notes" and not state.blocked and copies==1)
idle();assert(life.chart_notes=="A" and writes==5)
state.begin();life.chart_notes="AB";state.finish()
assert(life.chart_notes=="AB" and not state.blocked and copies==1)
r.N2N_WriteDraftV1=save
state.retry=true;idle()
assert(not state.problem and codec.decode(docs[2]).chart_notes=="AB" and writes==6)
writes=writes+1
state.begin();life.chart_notes="ABC";state.finish()
assert(state.problem=="draft changed elsewhere" and life.chart_notes=="ABC")
state.retry=true;idle()
assert(state.problem and codec.decode(docs[2]).chart_notes=="AB" and writes==7)
print("PASS rejected Chart Notes stay visible, retry and stale-write protection")
