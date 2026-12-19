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
local state=adapter.new(r,history,codec)
local function idle() state.begin();state.finish() end
idle();assert(writes==0)
state.begin();chord_charting_area="1 5\n  ";groove_data[1]=0.125;state.finish()
assert(writes==1 and codec.decode(docs[1]).numbers=="1 5\n  ")
idle();assert(writes==1)
selected,id=2,"2/2";idle()
assert(chord_charting_area=="" and not docs[2] and groove_data[1]==0)
state.begin();last_charting_tab=7;chord_charting_area_letters="G  D";state.finish()
selected,id=1,"1/3";idle()
assert(chord_charting_area=="1 5\n  " and groove_data[1]==0.125 and writes==2)
selected,id=2,"2/4";idle()
assert(chord_charting_area_letters=="G  D" and last_charting_tab==7)
state.begin();chord_charting_area_letters="";state.finish()
assert(codec.decode(docs[2]).letters=="" and writes==3)
print("PASS editor idle, exact edit, legacy, A-B-A, letters, groove, clear")
