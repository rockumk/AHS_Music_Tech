-- @noindex
-- Read-only diagnostic. Run in REAPER's Actions window after installing the overlay.
local r=reaper
local file=r.GetResourcePath().."/Scripts/AHS_Music_Tech/Scripts/Notes2Numbers/N2N_API.lua"
local ok,N=pcall(dofile,file)
assert(ok,tostring(N))
assert(N.CheckCompatibility,"Install the matching Lua client")
local ready,msg=N.CheckCompatibility("0.4.0-rc.1",{"chart-transaction-v1","chart-position-v1","harmony-v1","takes-v1","boost-v1"})
local report={"N2N Core "..tostring(N.GetVersion()),"Lua client "..N.GetClientVersion(),ready and "Required interfaces detected" or msg}
if ready then
    local c,why=N.GetContext()
    if c then
        report[#report+1]="Embedded chart present: "..tostring(c.hasDraft)
        report[#report+1]="Draft revision "..c.draftRevision..", render revision "..c.renderRevision
    else report[#report+1]=tostring(why) end
end
r.ShowConsoleMsg(table.concat(report,"\n").."\n")
