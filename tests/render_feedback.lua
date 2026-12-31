-- @noindex
local file=assert(io.open("Scripts/Notes2Numbers/Numbers2Notes.lua"))
local code=file:read("a"):match("(function N2N_Lifecycle%.drawRenderFeedback%b().-\nend)")
file:close()
local width,scrolls,depth=420,0,0
local drawn,copied
local function noop() end
local r=setmetatable({
    ImGui_GetContentRegionAvail=function() return width,80 end,
    ImGui_BeginChild=function(_,_,w) assert(w==math.min(592,width));return true end,
    ImGui_Checkbox=function()return false end,
    ImGui_GetTextLineHeight=function()return 16 end,
    ImGui_CalcTextSize=function()return 6,16 end,
    ImGui_InputTextFlags_ReadOnly=function()return 8 end,
    ImGui_InputTextMultiline=function(_,_,text,w,h,flags)
        assert(flags==8 and w>0 and h>=580)
        drawn=text
    end,
    ImGui_SmallButton=function(_,label) return label=="Copy All" end,
    ImGui_SetClipboardText=function(_,text) copied=text end,
    ImGui_SetScrollHereY=function(_,ratio) assert(ratio==1);scrolls=scrolls+1 end,
    ImGui_PushStyleColor=function() depth=depth+1 end,
    ImGui_PopStyleColor=function(_,n) depth=depth-n end
},{__index=function() return noop end})
local env=setmetatable({r=r,N2N_Lifecycle={foreground=noop},math=math},{__index=_G})
assert(load(code,"feedback","t",env))()
local draw=env.N2N_Lifecycle.drawRenderFeedback
env.render_feedback=string.rep('Unrecognized command "= 120". Use "=120" without a space.\n',30)
draw()
assert(drawn==env.render_feedback and copied==drawn and scrolls==1)
width=760
draw()
assert(scrolls==1)
env.render_feedback=env.render_feedback.."New feedback"
draw()
assert(scrolls==2 and depth==0 and copied==env.render_feedback)

env.render_feedback=string.rep("long name ",30)
draw();assert(drawn:find("\n") and copied==env.render_feedback)
env.N2N_Lifecycle.wrapFeedback=false
draw();assert(drawn==env.render_feedback and depth==0)
