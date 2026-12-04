-- N2N Core Stage 1: run only in a disposable test REAPER project.
local r=reaper
local required={"N2N_Start","N2N_OpenGUI","N2N_CloseGUI","N2N_Quit","N2N_IsRunning","N2N_IsGUIOpen"}
for _,name in ipairs(required) do
    if not r.APIExists(name) then
        r.MB("Missing API: "..name.."\nInstall the matching Stage 1 extension.","N2N Core smoke test",0)
        return
    end
end
if r.MB("Run this lifecycle test in a test REAPER project only.\nIt opens and closes the Numbers2Notes interface and stops/restarts its background service.\nContinue?","N2N Core smoke test",4)~=6 then return end
local initialRunning=r.N2N_IsRunning()
local initialGUI=r.N2N_IsGUIOpen()
local steps={
    {"Start",function() return r.N2N_Start() end,function() return r.N2N_IsRunning() end},
    {"Close GUI",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Open GUI",function() return r.N2N_OpenGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Open GUI again",function() return r.N2N_OpenGUI() end,function() return r.N2N_IsRunning() and r.N2N_IsGUIOpen() end},
    {"Close GUI",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Close GUI again",function() return r.N2N_CloseGUI() end,function() return r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Quit",function() return r.N2N_Quit() end,function() return not r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end},
    {"Remain stopped",function() return true end,function() return not r.N2N_IsRunning() and not r.N2N_IsGUIOpen() end,3},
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
r.ShowConsoleMsg("\nN2N Core Stage 1 lifecycle smoke test\n")
tick()
