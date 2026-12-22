-- @noindex
-- Execute the editor export decision and real HTML renderer without web or file output.
local dir="Scripts/Notes2Numbers/"
local renderer=dofile(dir.."numbers2notes_chart.lua")
local f=assert(io.open(dir.."Numbers2Notes.lua","rb"))
local src=f:read("a"):gsub("\r\n","\n"); f:close()
local build=assert(src:match("(local song={title=field.-warnings={}})"))
local export=assert(src:match('local ok,msg=pcall%(function%(%)%s*(local renderer=require%("numbers2notes_chart"%).-return result)'))
local env=setmetatable({
 L={chart_notes="SHOW_THIS </script>"},notes_charting_area="PRIVATE_391",
 last_charting_tab=1,chord_charting_area="1 4 5 1",
 r={ShowMessageBox=function()return 6 end},field=function(_,d)return d end,
 require=function()return {timeline=function()end,export=function(song)return renderer.html(song)end} end
},{__index=_G})
env.N2N_Lifecycle=env.L
env.N2N_PrintChartData=assert(load(build.."\nreturn song","build","t",env))
local render=assert(load(export,"export","t",env))
for _,mode in ipairs({"preview","save","demo","broadcast"}) do
 env[mode]=true
 for _,include in ipairs({false,true}) do
  env.L.include_project_notes=include
  local page=render()
  assert(page:find("SHOW_THIS",1,true) and not page:find("SHOW_THIS </script>",1,true))
  assert((page:find("PRIVATE_391",1,true)~=nil)==include)
 end
 env[mode]=false
end
assert(src:find("if broadcast or backup then L.confirm_web=",1,true))
local session="1/1"
local tmp=os.tmpname();os.remove(tmp)
local path=tmp..".html"
local r={genGuid=function()return "abc" end,N2N_DraftContextV1=function()return true end,
 GetExtState=function()return session end,JS_Dialog_BrowseForSaveFile=function()return 1,path end}
local function read()
    local f=assert(io.open(path,"rb"));local data=f:read("a");f:close();return data
end
local function song()return {title="NextSong",chartNotes="public"}end
renderer.export({title="FirstSong",chartNotes="public"},r,true,true)
assert(renderer.linked(r))
renderer.setLinked(r,false)
assert(not renderer.linked(r) and renderer.refresh(r,song) and read():find("FirstSong"))
session="2/2"
assert(renderer.linked(r))
assert(renderer.refresh(r,song) and read():find("FirstSong"))
session="1/3"
assert(not renderer.linked(r))
renderer.setLinked(r,true)
assert(renderer.refresh(r,song) and read():find("NextSong"))
local f=assert(io.open(path,"wb"));f:write("user changes");f:close()
assert(not renderer.refresh(r,song) and read()=="user changes")
os.remove(path)
print("PASS notes, escaping, project-linked refresh, external edits")

assert(renderer.webBase(" http://192.168.1.64:222/ ")=="http://192.168.1.64:222/")
assert(renderer.webBase("http://[::1]:8080")=="http://[::1]:8080/")
assert(not renderer.webBase("http://user:pass@host:80"))
assert(not renderer.webBase("http://host:99999"))
assert(not renderer.webBase("file:///tmp/example"))
r.GetResourcePath=function()return "test" end
assert(renderer.webPath(r,true)=="test/reaper_www_root/N2N-control.html")
assert(renderer.webPath(r,false)=="test/reaper_www_root/N2N-live.html")
r.RecursiveCreateDirectory=function()end
renderer.webPath=function()return path end
r.JS_Dialog_BrowseForSaveFile=function()error("unexpected save dialog") end
renderer.export({title="Default",studio=true,remote=true},r,true,true)
assert(read():find("Default"))
os.remove(path)
print("PASS default webcast destination and REAPER Access URL")

-- Open setup twice, including cached screenshot reuse and style stack balance.
local colors,images,step=0,0,false
local ui=setmetatable({
 ImGui_GetContentRegionAvail=function()return 600,600 end,
 ImGui_GetTextLineHeight=function()return 16 end,
 ImGui_PushStyleColor=function()colors=colors+1 end,
 ImGui_PopStyleColor=function(_,n)colors=colors-(n or 1) end,
 ImGui_TextWrapped=function(_,s)if s:find("5. Click Detect",1,true) then step=true end end,
 ImGui_CollapsingHeader=function()return true end,
 ImGui_ValidatePtr=function()return true end,
 ImGui_CreateImage=function(p)local f=assert(io.open(p,"rb"));assert(f:read(4)=="\137PNG");f:close();return p end,
 ImGui_Image=function(_,_,w,h)assert(step and w==559 and h==432);images=images+1 end,
 GetExtState=function()return "" end,
 N2N_DraftContextV1=function()return false end
},{__index=function()return function()return false end end})
local panelEnv=setmetatable({r=ui,script_path=dir,require=function()return renderer end,
 N2N_Lifecycle={mono_input=function()return false end}},{__index=_G})
assert(load(src:match("(function N2N_ChartPanel%b().-\nend)\n"),"panel","t",panelEnv))()
for i=1,2 do step=false;panelEnv.N2N_ChartPanel();assert(images==i and colors==0) end

local ini=os.tmpname()
local cfg=assert(io.open(ini,"w"))
cfg:write("csurf_0=HTTP 0 222 'N2N-control.html' private\ncsurf_1=HTTP 1 333\ncsurf_2=HTTP 0 222\n")
cfg:close()
r.get_ini_file=function()return ini end
r.GetOS=function()return "Win64" end
r.ExecProcess=function(cmd)
    assert(cmd:find("ipconfig.exe",1,true))
    return "0\n IPv4 Address : 192.168.1.64\n IPv4 Address : 10.0.0.99\n"
end
local urls=renderer.detectWeb(r)
assert(#urls==2 and urls[1]=="http://192.168.1.64:222/" and urls[2]=="http://10.0.0.99:222/")
r.GetOS=function()return "OSX64" end
r.ExecProcess=function(cmd)
    assert(cmd=="/sbin/ifconfig -a")
    return "0\nlo0:\n\tinet 127.0.0.1\nen0:\n\tinet6 fe80::1\n\tinet 192.168.0.50 netmask 0xffffff00\n\tinet 169.254.0.2\n"
end
urls=renderer.detectWeb(r)
assert(#urls==1 and urls[1]=="http://192.168.0.50:222/")
r.ExecProcess=function()return nil end
assert(#renderer.detectWeb(r)==0)
os.remove(ini)
