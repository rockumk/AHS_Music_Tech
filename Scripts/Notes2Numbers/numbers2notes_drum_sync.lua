-- @description Numbers2Notes - Drum synchronization
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Private, synchronous Core worker. Manual invocation has no effect.
local r=reaper
r.defer(function() end) -- suppress the implicit action undo point
local section="N2N_CORE_DRUM_V1"
if r.GetExtState(section,"guid")=="" then return end
local dir=debug.getinfo(1,"S").source:match("^@(.+[\\/])")
local ok,result=pcall(function()
    return dofile(dir.."numbers2notes_gmem.lua").ApplyCoreDrumMap()
end)
r.SetExtState(section,"result",ok and result or "error",false)
if not ok then r.ShowConsoleMsg("N2N drum sync: "..tostring(result).."\n") end
