-- Standalone Lua 5.4 test: simulated host/audio acknowledgements; no REAPER project.
local mem,now,transport,project={},100,0,"project"
local track={ARP="arp",DRUM="drum"}
local ids={arp=11,drum=12}
local mode=0
local messages,dirty,saved={},0,{}
local accept=true
local filedata
reaper={
    GetExtState=function() return "" end,
    gmem_attach=function() end,
    gmem_read=function(i) return mem[i] or 0 end,
    gmem_write=function(i,v) mem[i]=v end,
    time_precise=function() return now end,
    EnumProjects=function() return project end,
    GetPlayStateEx=function() return transport end,
    ValidatePtr2=function(_,t) return ids[t]~=nil end,
    TrackFX_GetCount=function() return 1 end,
    TrackFX_GetFXGUID=function(t) return t end,
    TrackFX_GetParam=function(t,_,p) if p==4 then return ids[t] else return mode end end,
    TrackFX_GetFormattedParamValue=function() return true,"Test Kit" end,
    GetResourcePath=function() return "/n2n-protocol-test-nonexistent" end,
    RecursiveCreateDirectory=function() end,
    GetUserInputs=function() return accept,"Test" end,
    GetUserFileNameForRead=function() return accept,"test-set" end,
    MB=function(m) messages[#messages+1]=m; return 6 end,
    MarkProjectDirty=function() dirty=dirty+1 end
}
local e=dofile(arg[1] or "Scripts/Notes2Numbers/numbers2notes_gmem.lua")
local function up(f,name,replacement)
    for i=1,100 do
        local n,v=debug.getupvalue(f,i)
        if not n then break end
        if n==name then
            if replacement then debug.setupvalue(f,i,replacement) end
            return v
        end
    end
    error("Missing upvalue "..name)
end
local DB=up(e.ServiceDrumPatternSets,"DB")
local AB=up(e.ServiceDrumPatternSets,"AB")
local inventory={{kind="ARP",track=track.ARP,guid=track.ARP,id=11},{kind="DRUM",track=track.DRUM,guid=track.DRUM,id=12}}
local function scan() return inventory,{[11]=1,[12]=1} end
up(DB.tick,"scan",scan)
up(AB.tick,"scan",scan)
DB.write_manual=function(path,data) saved[path]=data end
DB.read=function() return assert(filedata) end
local function pack(a)
    local t={}
    for i,v in ipairs(a) do t[i]=string.pack("<d",v) end
    return table.concat(t)
end
local function meta(bank)
    local a
    if bank==AB then
        a={110,0,2,4,0,0,110,0,0}
        for i=10,777 do a[i]=0 end
    else
        a={110,0,2,4,0,16,0,0,18}
        for i=10,1417 do a[i]=0 end
        for row=1,128 do a[9+384+row]=1 end
    end
    return a
end
local section={0,-1,-1,-1,0,0,0}
local function service()
    now=now+.01
    for _,bank in ipairs({DB,AB}) do
        local id=bank==AB and 11 or 12
        local a=bank.slot(id)
        mem[8000000+id]=id+100
        mem[a]=id+100
        mem[a+1]=now
    end
    e.ServiceDrumPatternSets()
end
local function queue(bank,cmd)
    local id=bank==AB and 11 or 12
    local b,a=bank.base,bank.slot(id)
    mem[b+16]=id;mem[b+17]=id+100;mem[b+18]=1
    mem[b+19]=0;mem[b+20]=cmd;mem[b+21]=now
    mem[a+3]=now;mem[a+2]=cmd
end
local function phase(bank) return mem[bank.base+18] end
local function wait_phase(bank,p)
    for i=1,100 do
        if phase(bank)==p then return end
        service()
    end
    error("Expected phase "..p..", got "..tostring(phase(bank)))
end
local function ack(bank)
    local b=bank.base
    local op=mem[b]
    if op==1 then
        local vals=mem[b+3]==-1 and meta(bank) or section
        mem[b+4]=#vals
        for i,v in ipairs(vals) do mem[bank.data+i-1]=v end
        mem[b+5]=1;mem[b]=2
    elseif op==3 then mem[b+5]=1;mem[b]=5
    elseif op==4 then mem[b]=5
    elseif op==6 then mem[b]=7
    else error("Unexpected mailbox operation: "..tostring(op)) end
end
local function run(bank,cmd,duplicate)
    local b=bank.base
    queue(bank,cmd)
    service()
    assert(phase(bank)==1,"opening state must survive first service")
    wait_phase(bank,2)
    local steps,last=0,0
    local start=now
    while phase(bank)>=2 and phase(bank)<=4 do
        if duplicate and steps==3 then
            local id=bank==AB and 11 or 12
            local a=bank.slot(id)
            mem[a+2]=cmd;mem[a+3]=now
        end
        ack(bank);service();steps=steps+1
        local frac=mem[b+19]
        assert(frac>=last and frac<=1,"progress monotonic")
        assert(phase(bank)==5 or frac<1,"success not premature")
        last=frac
        assert(steps<300,"transfer stuck")
    end
    assert(phase(bank)==5,"operation did not complete")
    assert(mem[b+19]==1 and mem[b]==0,"terminal acknowledgement")
    assert(now-start<steps*.015,"active service should not wait 30 ms per record")
    for i=1,70 do service() end
    assert(phase(bank)==5,"duplicate request restarted transfer")
    return steps
end
service()
assert(mem[AB.base+22]==3 and mem[DB.base+22]==3)
assert(run(AB,1,true)==129)
local arpfile
for p,data in pairs(saved) do if p:find(".n2arpset",1,true) then arpfile=data end end
filedata=assert(arpfile)
assert(run(AB,2,true)==260)
assert(dirty==1)
assert(run(DB,1,true)==81)
local drumfile
for p,data in pairs(saved) do if p:find(".n2drumset",1,true) then drumfile=data end end
filedata=assert(drumfile)
assert(run(DB,2,true)==164)
assert(dirty==2)
accept=false;queue(AB,1);wait_phase(AB,6);assert(mem[AB.base]==0)
accept=true;transport=1;queue(AB,2);wait_phase(AB,7);assert(mem[AB.base]==0)
transport=0;queue(AB,1);wait_phase(AB,2);ack(AB);transport=1;service()
assert(phase(AB)==7 and mem[AB.base]==0)
transport=0
queue(DB,1);wait_phase(DB,2);ack(DB);project="other";service()
assert(phase(DB)==7 and mem[DB.base]==0)
assert(dirty==2)
-- Exercise the new nonblocking dialog handshake without pretending to test
-- the actual ImGui renderer. Native browsing remains a separate user step.
project="project";transport=0;service()
local dlg=up(AB.tick,"bulk_dialog")
reaper.ImGui_CreateContext=function() end
reaper.ImGui_Begin=function() end
local dialog_draws=0
dlg.draw=function(q)
    dialog_draws=dialog_draws+1
    if dialog_draws==1 then return false end
    assert(q.input and q.title=="Save All Arp Patterns")
    return true,true,"Dialog Test"
end
queue(AB,1)
for i=1,40 do service();if AB.dialog then break end end
assert(AB.dialog and AB.active and phase(AB)==1)
service();assert(AB.dialog and phase(AB)==1)
service();assert(not AB.dialog and phase(AB)==2)
while phase(AB)>=2 and phase(AB)<=4 do ack(AB);service() end
assert(phase(AB)==5 and dialog_draws==2)
-- A different drum map must be resolved, carried into the final commit,
-- and confirmed by the host before the UI announces success.
reaper.ImGui_CreateContext=nil;reaper.ImGui_Begin=nil
local kit_index=0
local old_param=reaper.TrackFX_GetParam
reaper.TrackFX_GetParam=function(t,f,p)
    if t=="drum" and p==9 then return kit_index,0,1 end
    return old_param(t,f,p)
end
reaper.TrackFX_GetFormattedParamValue=function() return true,kit_index==0 and "Test Kit" or "Other Kit" end
reaper.TrackFX_FormatParamValue=function(_,_,_,i) return true,i==0 and "Test Kit" or "Other Kit" end
local snapshot=DB.unpack_set(drumfile)
snapshot.kit="Other Kit";filedata=DB.pack_set(snapshot)
mem[DB.base+3120+12]=112
queue(DB,2);wait_phase(DB,2)
while phase(DB)>=2 and phase(DB)<=4 do
    if mem[DB.base]==6 then
        assert(mem[DB.base+7]==2)
        kit_index=1
    end
    ack(DB);service()
end
assert(phase(DB)==5 and kit_index==1)
print("PASS: Arp and Drum full save/load, progress, acknowledgement, fast active service, duplicate suppression, cancellation, project/transport checks, nonblocking dialog handshake, and drum map commit verification")
