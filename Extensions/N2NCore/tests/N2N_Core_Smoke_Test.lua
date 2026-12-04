-- N2N Core Stage 2A: run only in a disposable test REAPER project.
local r=reaper
local required={"N2N_Start","N2N_OpenGUI","N2N_CloseGUI","N2N_Quit","N2N_IsRunning","N2N_IsGUIOpen","N2N_ToggleGUI","N2N_RefreshRegistry","N2N_RefreshRegistryNow"}
for _,name in ipairs(required) do
    if not r.APIExists(name) then
        r.MB("Missing API: "..name.."\nInstall the matching Stage 2A extension.","N2N Core smoke test",0)
        return
    end
end
if r.MB("Run this lifecycle test in a test REAPER project only.\nIt opens and closes the Numbers2Notes interface and stops/restarts its background service.\nContinue?","N2N Core smoke test",4)~=6 then return end
-- Verify that the native snapshot is exactly the direct REAPER track/FX inventory.
-- Read-only: the test never creates, deletes, renumbers or edits an arranger.
local function verify_registry()
    assert(r.N2N_RefreshRegistryNow(),"Native refresh rejected")
    local project=r.EnumProjects(-1,"")
    local expected={"V1"}
    local track_count,arranger_count=0,0
    local ids={}
    for i=0,r.CountTracks(project)-1 do
        local tr=r.GetTrack(project,i)
        track_count=track_count+1
        expected[#expected+1]=table.concat({"T",i+1,r.GetTrackGUID(tr):upper()},"\t")
        for fx=0,r.TrackFX_GetCount(tr)-1 do
            local _,name=r.TrackFX_GetFXName(tr,fx,"")
            local _,ident=r.TrackFX_GetNamedConfigParm(tr,fx,"fx_ident")
            local label=((name or "").." "..(ident or "")):lower()
            local kind=(label:find("n2n drum arranger",1,true) or label:find("n2n rhythm",1,true)) and "DRUM"
                or label:find("n2n arp",1,true) and "ARP" or nil
            if kind then
                local raw=r.TrackFX_GetNumParams(tr,fx)>4 and r.TrackFX_GetParam(tr,fx,4) or -1
                local id=type(raw)=="number" and raw==raw and math.abs(raw)<=1000000 and math.floor(raw+.5) or -1
                ids[id]=(ids[id] or 0)+1
                arranger_count=arranger_count+1
                expected[#expected+1]=table.concat({"F",i+1,fx,r.TrackFX_GetFXGUID(tr,fx):upper(),kind,id},"\t")
            end
        end
    end
    expected[#expected+1]="END"
    local section="N2N_CORE_REGISTRY_V1"
    local generation=r.GetExtState(section,"generation")
    local actual=r.GetExtState(section,"snapshot"):upper()
    assert(actual==table.concat(expected,"\n").."\n","Native snapshot differs from live track/FX inventory")
    assert(generation~="","Missing generation")
    assert(r.N2N_RefreshRegistry(),"Scheduled refresh rejected")
    assert(generation==r.GetExtState(section,"generation"),"Immediate cached read unexpectedly rescanned")
    local conflicts,invalid=0,0
    for id,n in pairs(ids) do
        if n>1 then conflicts=conflicts+1 end
        if id<1 or id>512 then invalid=invalid+n end
    end
    r.ShowConsoleMsg(("PASS: shared inventory (%d tracks, %d arrangers, %d duplicate IDs, %d invalid instances)\n"):format(track_count,arranger_count,conflicts,invalid))
    r.ShowConsoleMsg("PASS: cached inventory generation reused\n")
end
r.ShowConsoleMsg("\nN2N Core Stage 2A registry and lifecycle smoke test\n")
local registry_ok,registry_err=pcall(verify_registry)
if not registry_ok then r.ShowConsoleMsg("FAIL: registry: "..tostring(registry_err).."\n");return end
local initialRunning=r.N2N_IsRunning()
local initialGUI=r.N2N_IsGUIOpen()
local steps={
    {"Start",function() return r.N2N_Start() end,function() return r.N2N_IsRunning() end},
    {"Close GUI",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Open GUI",function() return r.N2N_OpenGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Open GUI again",function() return r.N2N_OpenGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Close GUI",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Close GUI again",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Show with toggle",function() return r.N2N_ToggleGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Hide with toggle",function() return r.N2N_ToggleGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Quit",function() return r.N2N_Quit() end,function() return not r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Remain stopped",function() return true end,function() return not r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end,3},
    {"Toggle from stopped",function() return r.N2N_ToggleGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Quit again",function() return r.N2N_Quit() end,function() return not r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Restart hidden",function() return r.N2N_Start() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
}
local index,started,stable=1,nil,nil
local function restore()
    if initialRunning then
        if initialGUI then r.N2N_OpenGUI() else r.N2N_Start();r.N2N_CloseGUI() end
    else r.N2N_Quit() end
end
local function done(ok,why)
    r.ShowConsoleMsg((ok and "PASS: lifecycle smoke test" or "FAIL: "..why).."\n")
    restore()
end
local function tick()
    local step=steps[index]
    if not step then done(true);return end
    local now=r.time_precise()
    if not started then
        started=now;stable=nil
        if not step[2]() then done(false,step[1].." request rejected");return end
    end
    if step[3]() then
        stable=stable or now
        if now-stable>=(step[4] or .25) then
            r.ShowConsoleMsg("PASS: "..step[1].."\n")
            index=index+1;started=nil;stable=nil
        end
    else stable=nil end
    if started and now-started>20 then done(false,step[1].." timed out");return end
    r.defer(tick)
end
tick()
