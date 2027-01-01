-- @description Numbers2Notes - Drum synchronization
-- @version 1.0.1
-- @author Rock Kennedy
-- @noindex
-- Private, synchronous Core worker. Manual invocation has no effect.
local r=reaper
r.defer(function() end) -- suppress the implicit action undo point
local section="N2N_CORE_DRUM_V1"
if r.GetExtState(section,"guid")=="" then return end
local dir=debug.getinfo(1,"S").source:match("^@(.+[\\/])")
-- Core invokes this worker in its own Lua state without the main editor's search path.
local prior=package.path
local ok,result=pcall(function()
    package.path=assert(dir,"Missing drum worker directory").."?.lua;"..prior
    return dofile(dir.."numbers2notes_gmem.lua").ApplyCoreDrumMap()
end)
package.path=prior
r.SetExtState(section,"result",ok and result or "error",false)
if not ok then r.ShowConsoleMsg("N2N drum sync: "..tostring(result).."\n") end
