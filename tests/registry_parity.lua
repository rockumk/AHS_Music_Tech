-- @noindex
-- Optionally supply the V2...END rows printed by the Windows host with
-- N2N_TEST_PRINT_REGISTRY=1. Default data matches that synthetic host.
local data="V2\t1\t1\t1\t17\nT\t1\t{100}\nF\t1\t0\t{101}\t1\tarp\t-\tslot\n"..
    "F\t1\t1\t{102}\t2\tdrum-arranger\t-\tslot\nF\t1\t2\t{103}\t6\tstep\t-\tslot\n"..
    "F\t1\t3\t{104}\t4\tkeys\t1.2\tslot,sections\nEND\n"
if arg[1] then
    local f=assert(io.open(arg[1],"r"))
    data=f:read("a"):gsub("\r\n","\n")
    f:close()
end
local test=assert(io.open("Extensions/N2NCore/tests/N2N_Registry_V2_Test.lua")):read("a")
local names={"N2N Arp","N2N Drum Arranger","N2N Step","Unfamiliar"}
local slots={1,2,6,4}
local map,report,switch,stale,active,change,available
local function yes() return true end
local play,reads=0,0
local r={
    GetPlayStateEx=function()return play end,
    APIExists=function() return available end, N2N_RefreshRegistryNow=yes,N2N_RegistryV2=yes,
    GetResourcePath=function()return "." end,EnumProjects=function()return active end,
    GetExtState=function(sec,k)
        if sec~="N2N_CORE_REGISTRY_V2" then return "" end
        if k=="snapshot" then return map end
        if k=="generation" then return stale and "2" or "1" end
        return "inventory-v2,project-session-v1,component-slot-v1"
    end,
    time_precise=function()reads=reads+1;return reads/1000000 end,GetProjectStateChangeCount=function()return change end,
    CountTracks=function()return 1 end,GetTrack=function(_,i)assert(i==0);return "t" end,
    GetTrackName=function()return true,"Renamed track" end,GetTrackColor=function()return 0 end,
    GetTrackGUID=function()return "{100}" end,
    GetSetMediaTrackInfo_String=function(_,_,_,set)assert(set==false);return true,"" end,
    TrackFX_GetCount=function()return #names end,
    TrackFX_GetFXName=function()return true,"Renamed" end,
    TrackFX_GetNamedConfigParm=function(_,i)return true,"AHS/Effects/"..names[i+1]..".jsfx" end,
    TrackFX_GetNumParams=function()return 8 end,
    TrackFX_GetParam=function(_,i,p)assert(p==4);if switch then active="B" end;return slots[i+1] end,
    TrackFX_GetFXGUID=function(_,i)return "{"..(101+i).."}" end,
    ShowConsoleMsg=function(s)report=s end
}
local env=setmetatable({reaper=r,io={open=function(path,mode)
    assert(mode=="rb" and path:match("numbers2notes_gmem.lua$"))
    return io.open("Scripts/Notes2Numbers/numbers2notes_gmem.lua",mode)
end}},{__index=_G})
local function run(expected,fragment)
    report=nil
    assert(load(test,"inventory","t",env))()
    assert(report:find(expected,1,true)==1 and report:find(fragment,1,true),report)
end
map,active,change,available=data,"A",17,true
run("PASS","Arp 1   Drum 1   Step 1   Additional 1")
assert(report:find("Median (9 rounds)",1,true))
for _,mode in ipairs({1,5}) do
    play=mode
    run("PASS","Timing skipped during playback or recording")
end
play=0
local original=r.N2N_RegistryV2
local calls=0
r.N2N_RegistryV2=function()calls=calls+1;return calls<5 end
run("FAIL","Inventory changed during timing")
r.N2N_RegistryV2=original
map=data:gsub("F\t1\t2[^\n]+\n","")
run("FAIL","only in Lua")
map=data:gsub("\tstep\t","\tarp\t")
run("FAIL","Lua STEP")
map=data:gsub("{103}","{999}")
run("FAIL","identity mismatch")
map=data:gsub("slot,sections","slot,,sections")
run("FAIL","Invalid capability")
map=data:gsub("\t6\tstep","\t1\tstep")
run("FAIL","stale slot")
slots[3]=1
run("REVIEW","Slot 1 shared")
slots[3]=6
map=data:sub(1,-5)
run("FAIL","Incomplete")
map=data
stale=true
run("FAIL","stale")
stale=false
switch=true
run("FAIL","Active project changed")
switch=false
active="A"
change=18
run("FAIL","Project changed")
available=false
run("SKIP","unavailable")
print("PASS registry comparison, renamed FX, stale state, malformed rows, duplicates and missing API")

-- Runtime hub. A future component reserves a slot but gets no arranger commands.
active,change,map,available="A",17,data,true
local writes,refresh,lookups={},0,0
r.GetMediaTrackInfo_Value=function()return 1 end
r.CountProjectMarkers=function()return 0,0,0 end
r.gmem_attach=yes
r.gmem_read=function()return 123 end
r.gmem_write=function(i,v)writes[i]=v end
r.N2N_RefreshRegistryNow=function()refresh=refresh+1;return true end
r.TrackFX_GetFXName=function()lookups=lookups+1;return true,"Renamed" end
local hub=assert(loadfile("Scripts/Notes2Numbers/numbers2notes_gmem.lua","t",env))()
assert(hub.PublishSongForm(nil,true))
local inv=hub.PlaybackInventory
assert(#inv.tracks==3 and inv.counts[4]==1 and writes[6000011]==123 and writes[6000014]==0)
local before=lookups
assert(hub.CheckInventory("A") and lookups==before and refresh==1)
assert(not hub.CheckInventory("B") and refresh==1)
assert(hub.CheckInventory("A"))
slots[3]=1
r.N2N_RefreshRegistryNow=function()
    refresh=refresh+1
    map=data:gsub("\t6\tstep","\t1\tstep")
    return true
end
play=5
assert(not hub.CheckInventory("A") and refresh==1)
play=0
assert(hub.CheckInventory("A") and refresh==2)
assert(hub.PublishSongForm(nil,true) and writes[6000011]==0)
slots[3]=6
r.N2N_RefreshRegistryNow=yes
writes={}
for _,bad in ipairs({data:sub(1,-5),data:gsub("{103}","{999}"),data:gsub("\tstep\t","\tarp\t"),(data:gsub("slot,sections","slot,,sections"))}) do
    map=bad
    assert(not hub.PublishSongForm(nil,true) and not next(writes) and not hub.PlaybackInventory)
end
map=data
assert(hub.CheckInventory("A"))
switch=true
assert(not hub.CheckInventory("A"))
switch,active,change=false,"A",18
assert(not hub.CheckInventory("A"))
change=17
r.N2N_RegistryV2=nil
assert(not hub.CheckInventory("A") and hub.InventoryError and not next(writes))
print("PASS Core hub cache, refresh, slot conflicts, inactive project and rejected writes")

-- Use the actual asynchronous capture paths against a virtual mailbox and disk.
r.N2N_RegistryV2=original
r.N2N_DraftContextV1=yes
r.ValidatePtr2=yes
r.RecursiveCreateDirectory=yes
r.genGuid=function()return "{00000000-123}" end
r.GetTrackName=function()return true,"Band" end
r.TrackFX_GetFormattedParamValue=function()return true,"Kit" end
r.TrackFX_GetParam=function(_,fx,param)return param==4 and slots[fx+1] or 0 end
local now,mem,files,done=1,{},{},0
r.time_precise=function()return now end
r.gmem_read=function(i)return mem[i] or 0 end
r.gmem_write=function(i,v)mem[i]=v end
env.io.open=function(path,mode)
    if mode=="wb" then
        return {write=function(_,v)files[path]=v;return true end,close=yes}
    end
    if files[path] then return {read=function()return files[path] end,close=yes} end
end
env.os=setmetatable({rename=function(a,b)
    if files[a] then files[b]=files[a];files[a]=nil
    else assert(files[a.."/Manifest.tsv"]);done=done+1 end
    return true
end},{__index=os})
local function heart()
    for i,id in ipairs({1,2,6}) do
        local slot=(i==1 and 6700000 or 6600000)+32+(id-1)*4
        mem[8000000+id]=id+40
        mem[slot],mem[slot+1]=id+40,now
    end
end
local commits,applied=0,0
r.MarkProjectDirty=function()
    change=change+1
    map=data:gsub("\t17\n","\t"..change.."\n",1)
end
local upgrade_drum,turn_restored,turn_cleared=false,false,false
local function tick(bad)
    now=now+.05
    heart()
    for _,b in ipairs({6700000,6600000}) do
        if b==6600000 and (mem[b+1]==6 or upgrade_drum) then
            mem[b+10]=84
            if mem[b]==4 and mem[b+3]==83 then
                if mem[b+1]==6 then turn_restored=mem[b+4]==11 and mem[b+4104]==100
                else turn_cleared=mem[b+4]==7 and mem[b+4097]==-1 and mem[b+4102]==0 end
            end
        end
        if mem[b]==3 then mem[b+5],mem[b]=1,5
        elseif mem[b]==4 then mem[b]=5
        elseif mem[b]==6 then commits=commits+1;mem[b]=7
        elseif mem[b]==1 then
            local arp=b==6700000
            local values={0,0,0,0,0,0,0}
            local size=7
            if mem[b+3]==-1 then
                values=arp and {100,0,0,1,0,0,1,0,0} or {100,0,0,1,0,1,0,0,10}
                size=arp and 777 or 1417
                if not arp then for i=1,128 do values[393+i]=1 end end
            elseif mem[b+1]==6 and mem[b+3]==83 then
                values={0,0,0,0,0,0,1,3,100,100,1};size=11
            end
            for i=1,size do mem[b+4095+i]=values[i] or 0 end
            mem[b+4],mem[b+5],mem[b]=bad and 0 or size,1,2
        end
    end
    hub.ServiceDrumPatternSets()
end
local function backup()
    report=nil
    hub.BackUpPatterns(function()return "chart" end,function(s) report=s end)
    assert(hub.BackupRunning,report)
end
tick();backup()
for i=1,330 do tick();if report then break end end
assert(done==1 and report:find("Verified 3") and report:find("Chart.txt",1,true),report)
local dir=hub.LastPatternBackup..".partial/"
local manifest=files[dir.."Manifest.tsv"]
assert(files[dir.."Chart.txt"]=="chart" and manifest:find("128\t0") and manifest:find("80\t0") and manifest:find("84\t1"))
backup();tick();tick(true)
assert(done==1 and not hub.BackupRunning and report:find("incomplete"),report)
backup();tick();active="B";tick()
assert(done==1 and not hub.BackupRunning and report:find("Project changed"),report)
print("PASS Arp, Drum, Step backup, empty bank, damaged read and tab switch")

active="A"
for _,name in ipairs({"Manifest.tsv","Chart.txt","01-ARP-1.n2arpset","02-DRUM-2.n2drumset","03-STEP-6.n2stepset"}) do
    files["saved/"..name]=assert(files[dir..name])
end
local function restore(chart,plan)
    report=nil
    hub.BackUpPatterns(chart and function()return "prior" end or nil,function(s)report=s end,
        {path="saved/Manifest.tsv",plan=plan,prepareChart=chart and function(bytes)
            assert(bytes=="chart")
            return function()applied=applied+1 end
        end or nil})
    for i=1,640 do if report then break end;tick() end
    assert(report,"No restore result")
end
upgrade_drum=true -- restore an 80-tab set into an upgraded instance
restore(false)
assert(turn_restored and turn_cleared,report)
assert(report:find("Loaded 3") and commits==3 and applied==0,report)
restore(true)
assert(report:find("Loaded 3") and commits==6 and applied==1,report)
files["saved/Manifest.tsv"]=manifest:gsub("Chart\tChart.txt\n","")
restore(true)
assert(report:find("patterns only") and commits==6 and applied==1,report)
files["saved/Manifest.tsv"]=manifest:gsub("{101}","{999}")
restore(false)
assert(report:find("does not match") and commits==6,report)
files["saved/Manifest.tsv"]=manifest
files["saved/Manifest.tsv"]=manifest:gsub("{100}","{900}"):gsub("{10(%d)}","{90%1}")
local dirTest="demo/Data/Numbers2Notes/Pattern Backups/"
r.JS_Dialog_BrowseForOpenFiles=function(title,initial,filename,filter,multiple)
    assert(initial==dirTest and not multiple and filter:find("*.tsv",1,true))
    return 1,"saved/Manifest.tsv"
end
assert(select(2,hub.BrowsePatternBackup(dirTest))=="saved/Manifest.tsv")
local beforeMap=map
map=map:gsub("F\t[^\n]*\n","")
local ready,why=hub.PatternDestinations()
assert(not ready and why:find("Setup & Render",1,true))
map=beforeMap
local projectPlan=hub.ReviewPatternBackup("saved/Manifest.tsv",false)
assert(projectPlan.rows[1].to.kind=="ARP" and projectPlan.rows[2].to.kind=="DRUM" and projectPlan.rows[3].to.kind=="STEP")
projectPlan.rows[2].to=nil
restore(false,projectPlan)
assert(report:find("Loaded 2") and report:find("Skipped 1") and commits==8,report)
projectPlan.rows[1].to=projectPlan.rows[3].to
restore(false,projectPlan)
assert(report:find("does not match") and commits==8,report)
files["saved/Manifest.tsv"]=manifest
files["saved/03-STEP-6.n2stepset"]="truncated"
restore(true)
assert(report:find("Restore stopped") and commits==8 and applied==1,report)
print("PASS separate and combined restore, project mismatch, missing chart and invalid final set")

-- A hub transfer uses the main GUI center, even after moving the window.
local cx,cy
local function noop()end
local function zero()return 0 end
r.ImGui_CreateContext=function()return {} end
r.ImGui_SetNextWindowFocus=noop
r.ImGui_SetNextWindowPos=function(_,x,y,_,px,py)cx,cy=x,y;assert(px==.5 and py==.5)end
r.ImGui_Cond_Always=zero
r.ImGui_WindowFlags_AlwaysAutoResize=zero
r.ImGui_WindowFlags_NoSavedSettings=zero
r.ImGui_WindowFlags_NoDecoration=zero
r.ImGui_WindowFlags_NoInputs=zero
r.ImGui_SetNextWindowSize=function(_,w,h) assert(w==420 and h==92) end
r.ImGui_GetWindowPos=function()return 0,0 end
r.ImGui_GetWindowDrawList=noop
r.ImGui_CalcTextSize=function()return 100 end
r.ImGui_DrawList_AddRect=noop
r.ImGui_DrawList_AddText=noop
local lastBar
r.ImGui_DrawList_AddRectFilled=function(_,x,y,x2,y2,color)if y==54 then lastBar={x2-x,color} end end
r.ImGui_Begin=function()return true,true end
r.ImGui_GetCursorPosX=zero
r.ImGui_PushTextWrapPos=noop
r.ImGui_TextWrapped=noop
r.ImGui_PopTextWrapPos=noop
r.ImGui_Dummy=noop
r.ImGui_IsKeyPressed=noop
r.ImGui_Key_Escape=zero
r.ImGui_End=noop
local q={progress=true,title="Back Up All Patterns",parentX=640,parentY=450}
hub.BackupFraction=.5
hub.DrawPatternDialog(q);assert(cx==640 and cy==450 and lastBar[1]==198 and lastBar[2]==0x59A3E6FF)
q.complete=true
q.parentX,q.parentY=-940,520
hub.DrawPatternDialog(q);assert(cx==-940 and cy==520)
assert(lastBar[1]==396 and lastBar[2]==0x59CC66FF)
