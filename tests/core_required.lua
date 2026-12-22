-- @noindex
local script="Scripts/Notes2Numbers/Numbers2Notes.lua"
local function launch(r)
    local env=setmetatable({reaper=r},{__index=_G})
    assert(loadfile(script,"t",env))()
end
local message,draw,closed,colors=nil,nil,false,0
local r={APIExists=function(k) assert(k=="N2N_OpenGUI");return false end,
    ShowConsoleMsg=function(s) message=s end}
launch(r)
assert(message:find("Core is required") and message:find("reinstall Numbers2Notes"))
local expected=message
message=nil
setmetatable(r,{__index=function(_,k)
    assert(k:match("^ImGui_"),"Unexpected startup call "..k)
    return function() return 1 end
end})
r.defer=function(fn) draw=fn end
r.ImGui_Begin=function() return true,true end
r.ImGui_TextWrapped=function(_,s) message=s end
r.ImGui_PushStyleColor=function() colors=colors+1 end
r.ImGui_PopStyleColor=function(_,n) colors=colors-n end
r.ImGui_Button=function() return closed end
launch(r)
draw()
assert(message.."\n"==expected and colors==0)
local nextFrame=draw
draw=nil
closed=true
nextFrame()
assert(draw==nil and colors==0)
r.APIExists=function()return true end
r.GetExtState=function(_,key) return key=="command" and "start" or "10" end
r.time_precise=function()return 10 end
r.set_action_options=function()end
launch(r)
assert(not draw)
print("PASS missing Core, missing UI, dismissal and managed startup")
