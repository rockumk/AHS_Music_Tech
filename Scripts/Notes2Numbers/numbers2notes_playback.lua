-- @description Numbers2Notes - Playback between projects
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Background playback service. Session identity comes only from Core.
local M={}
local r=reaper
local ns="N2N_CORE_PLAYBACK_V1"
local page,gen,pulse=4000000,4000001,4000002
local read,write=r.gmem_read,r.gmem_write
local function set(k,v) r.SetExtState(ns,k,v,false) end
local function get(k) return r.GetExtState(ns,k) end
local function clear(k) r.DeleteExtState(ns,k,false) end
local function attach() r.gmem_attach("N2N_Ecosystem_RSKennedy") end
local function rpc(input)
    set("request",input)
    if not r.N2N_PlaybackV1() then return end
    local value=get("response");clear("response")
    return value
end
local function status()
    return (rpc("status") or ""):match("^(%d+/%d+)|(%d+)|(.*)$")
end

local function publish(stamp,ticket)
    local session=stamp:match("^%d+")
    local command=ticket=="" and "stage" or ("transfer|"..ticket.."|"..session)
    local response=rpc(stamp.."|"..command)
    if not response then return end
    local grant,hex=response:match("^(%d+/%d+/%d+/[01])|([A-F0-9]+)$")
    if not grant then return end
    local id,g,rev,index=grant:match("^(%d+)/(%d+)/(%d+)/([01])$")
    local base=4000016+tonumber(index)*131072
    local function put(i,x)
        write(i,x);assert(read(i)==x,"GMEM readback failed")
    end
    local function stage()
        assert(id==session and #hex%16==0 and #hex<=128700*16)
        put(base,0)
        local function number(i)
            local bytes=hex:sub(16*i+1,16*i+16):gsub("..",function(v)return string.char(tonumber(v,16))end)
            return (string.unpack(">d",bytes))
        end
        local count=#hex//16
        assert(number(0)==1 and count==40+3*number(4)+4*number(5)+2*number(6))
        put(base+1,tonumber(id));put(base+2,tonumber(rev));put(base+3,count)
        for i=0,count-1 do put(base+4+i,number(i)) end
        assert(rpc(stamp.."|commit|"..grant)=="ok")
        put(gen,0);put(base,tonumber(g));put(page,base);put(gen,tonumber(g))
    end
    local ok=pcall(stage)
    if not ok then
        rpc(stamp.."|cancel|"..grant);rpc(stamp.."|release|"..grant)
        write(gen,0);return
    end
    return grant
end

local projects={}
local kinds={ARP=1,DRUM=2,STEP=3,CELLFX=4,SOUNDGRID=5,FX5=5,FX6=6}
local serial=math.floor(r.time_precise()*1000000)%1000000000+100
local function valid(s)
    return s and r.ValidatePtr(s.p,"ReaProject*") and projects[s.id]==s
end
local function state(s) if valid(s) then return r.GetPlayStateEx(s.p) end end
local function name(s)
    local text=r.GetProjectName(s.p,""):gsub("%.[Rr][Pp][Pp]$","")
    return text~="" and text or "Untitled project"
end
local function bind(s,inventory,counts,now)
    local count,ready=0,0
    for _,t in ipairs(inventory) do
        local kind,slot=kinds[t.kind],t.id
        if kind and slot and slot>=1 and slot<=512 and counts[slot]==1
           and r.ValidatePtr2(s.p,t.track,"MediaTrack*") and r.TrackFX_GetFXGUID(t.track,t.fx)==t.guid
           and not r.TrackFX_GetOffline(t.track,t.fx) and r.TrackFX_GetEnabled(t.track,t.fx) then
            local key=read(8000000+slot)
            local box=4300000+32*slot
            count=count+1
            if key>0 then
                local b=s.bindings[slot]
                if not b or read(box+3)~=kind or b.key~=key or b.guid~=t.guid or b.track~=t.number or b.fx~=t.fx
                    or read(box)~=b.seq or (now>b.deadline and read(box+10)~=tonumber(s.id)) then
                    serial=serial+1
                    b={key=key,guid=t.guid,track=t.number,fx=t.fx,seq=serial,deadline=now+1}
                    s.bindings[slot]=b
                    write(box+5,0);write(box+10,0);write(box+1,key);write(box+2,t.number-1)
                    write(box+3,kind);write(box+7,t.fx);write(box,b.seq)
                elseif read(box+4)==b.seq and read(box+5)~=b.seq then
                    write(box+6,tonumber(s.id));write(box+5,b.seq)
                elseif read(box+10)==tonumber(s.id) and read(box+5)==b.seq then
                    ready=ready+1
                end
            end
        end
    end
    s.ready=ready;s.count=count
end

local ask=get("ask")=="1"
local notify=get("notify")~="0"
local view,ctx,font
function M.menu(context)
    if not r.ImGui_BeginMenu(context,"Playback between projects") then return end
    if r.ImGui_MenuItem(context,"Switch playback to the selected project",nil,not ask) then ask=false;r.SetExtState(ns,"ask","0",true) end
    if r.ImGui_MenuItem(context,"Ask before stopping the other project",nil,ask) then ask=true;r.SetExtState(ns,"ask","1",true) end
    if r.ImGui_MenuItem(context,"Show a notice after switching",nil,notify) then notify=not notify;r.SetExtState(ns,"notify",notify and "1" or "0",true) end
    r.ImGui_EndMenu(context)
end
local function draw(now)
    if not view or (view.untilTime and now>view.untilTime) then view,ctx,font=nil,nil,nil;return end
    if not ctx then
        ctx=r.ImGui_CreateContext("Numbers2Notes playback")
        font=r.ImGui_CreateFont("Arial",16);r.ImGui_Attach(ctx,font)
    end
    local flags=r.ImGui_WindowFlags_AlwaysAutoResize() | r.ImGui_WindowFlags_NoDecoration() | r.ImGui_WindowFlags_NoFocusOnAppearing()
    if view.untilTime then flags=flags | r.ImGui_WindowFlags_NoInputs() end
    local function color(id,v)r.ImGui_PushStyleColor(ctx,id,v)end
    color(r.ImGui_Col_WindowBg(),0x506070FF);color(r.ImGui_Col_Text(),0xFFFFFFFF)
    color(r.ImGui_Col_Button(),0x82C7E3FF);color(r.ImGui_Col_ButtonHovered(),0xD0E9F5FF)
    color(r.ImGui_Col_ButtonActive(),0xADD8EBFF)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_WindowPadding(),32,26)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_WindowRounding(),6)
    r.ImGui_PushFont(ctx,font)
    local x,y
    if r.JS_Window_GetRect and r.ImGui_PointConvertNative then
        local ok,left,top,right,bottom=r.JS_Window_GetRect(r.GetMainHwnd())
        if ok and right>left and top~=bottom and left> -30000 then
            x,y=r.ImGui_PointConvertNative(ctx,(left+right)/2,(top+bottom)/2)
        end
    end
    if not x then x,y=r.ImGui_Viewport_GetCenter(r.ImGui_GetMainViewport(ctx)) end
    r.ImGui_SetNextWindowPos(ctx,x,y,r.ImGui_Cond_Always(),.5,.5)
    r.ImGui_SetNextWindowSize(ctx,450,0,r.ImGui_Cond_Always())
    if r.ImGui_Begin(ctx,"Numbers2Notes playback",nil,flags) then
        if view.untilTime then
            r.ImGui_TextWrapped(ctx,"Playback switched to "..view.to)
            r.ImGui_TextWrapped(ctx,"Numbers2Notes plays one project at a time.")
        else
            r.ImGui_TextWrapped(ctx,"Numbers2Notes supports playback of only one of its projects at a time.")
            r.ImGui_TextWrapped(ctx,view.from.." is currently playing.")
            color(r.ImGui_Col_Text(),0x111E29FF)
            if r.ImGui_Button(ctx,"Switch to "..view.to.."###switch",-1,32) then view.accept=true end
            if r.ImGui_Button(ctx,"Keep Playing "..view.from.."###keep",-1,32) then view=nil end
            r.ImGui_PopStyleColor(ctx)
        end
        r.ImGui_End(ctx)
    end
    r.ImGui_PopFont(ctx);r.ImGui_PopStyleVar(ctx,2);r.ImGui_PopStyleColor(ctx,5)
end

local armed,focused,focus,nextScan,nextPulse,revisionSeen
local function listen(value)
    if armed==value then return end
    clear("intent")
    if value then set("armed",value) else clear("armed") end
    armed=value
end
local function validPage(ticket)
    local id,g,revision,idx=ticket:match("^(%d+)/(%d+)/(%d+)/([01])$")
    if not id then return end
    local p=4000016+tonumber(idx)*131072
    return read(page)==p and read(gen)==tonumber(g) and read(p)==tonumber(g)
       and read(p+1)==tonumber(id) and read(p+2)==tonumber(revision)
end
local function service(hub,rendering,now)
    local selected=r.EnumProjects(-1,"")
    if not selected or rendering then listen(nil);nextScan=0;return end
    local changed=focus~=selected
    if changed then
        focus=selected;focused=nil;listen(nil)
        if view and not view.untilTime then view=nil end
    end
    local intent=get("intent")
    local urgent=intent~="" or (view and not view.untilTime)
    if not changed and not urgent and now<(nextScan or 0) then return end
    nextScan=now+.12
    local stamp,rev,ticket=status()
    if not stamp then listen(nil);return end
    attach()
    if now>=(nextPulse or 0) then
        nextPulse=now+.35;write(pulse,now);set("pulse",("%.9f"):format(now))
        for id,s in pairs(projects) do if not valid(s) then projects[id]=nil end end
    end
    local id=stamp:match("^%d+")
    if rev=="0" then
        listen(nil);set("health","no bank for selected project")
        if view and not view.untilTime then view=nil end
        return
    end
    local s=projects[id]
    if not s or s.p~=selected then
        for key,prior in pairs(projects) do if prior.p==selected then projects[key]=nil end end
        s={id=id,p=selected,bindings={},ready=0,count=0}
        projects[id]=s
    end
    local ownerID,_,ownerRev=ticket:match("^(%d+)/(%d+)/(%d+)/")
    local source=projects[ownerID]
    local st=state(s)
    local scan=hub.PlaybackInventory
    if scan and scan.project==selected and st==0 and (s.scan~=scan or s.ready<s.count) then
        bind(s,scan.tracks,scan.counts,now)
        s.scan=scan
        if s.ready<s.count then nextScan=0 end
    end
    focused=s
    local sourceState=state(source)
    local different=ownerID and ownerID~=id
    local target=different and source and ticket.."|"..id or nil
    local requested=false
    if intent~="" then
        clear("intent")
        local dest,old,ts=intent:match("^(.+)|(%d+)|([%d.]+)$")
        requested=dest and dest==target and old==tostring(sourceState) and math.abs(now-tonumber(ts))<1
    end
    if different and st==1 and (sourceState==0 or sourceState==1) then
        r.OnStopButtonEx(selected);st=state(s);requested=true
    end
    listen(target)
    if view and not view.untilTime then
        if view.ticket~=ticket or view.id~=id or sourceState~=1 or st~=0 then view=nil
        elseif view.accept then requested=true end
    end
    local switched=false
    if requested and st==0 and different and sourceState==1 then
        if ask and not (view and view.accept) then
            view={ticket=ticket,id=id,from=name(source),to=name(s)}
            return
        end
        -- Recheck both live handles immediately before changing transport.
        if state(source)~=1 or state(s)~=0 or r.EnumProjects(-1,"")~=s.p then return end
        for _,other in pairs(projects) do
            if other~=source and (state(other) or 0)~=0 then return end
        end
        r.OnStopButtonEx(source.p)
        sourceState=state(source);switched=true;view=nil
    end
    if st==0 and (not source or sourceState==0) and
       (different or ownerRev~=rev or not validPage(ticket)) then
        local fresh=publish(stamp,ticket)
        if fresh then
            ticket=fresh;listen(nil);different=false
        elseif requested then
            set("health","bank transfer delayed");return
        end
    end
    if requested and not different and state(s)==0 and validPage(ticket) and r.EnumProjects(-1,"")==s.p then
        r.OnPlayButtonEx(s.p)
        if switched and notify and not ask and state(s)==1 then view={untilTime=now+3,to=name(s)} end
    end
    local health=("session %s, %d/%d sequencers linked, owner %s"):format(id,s.ready,s.count,ticket:match("^%d+") or "none")
    if health~=get("health") then set("health",health) end
end
function M.tick(hub,rendering)
    local now=r.time_precise()
    local ok,err=pcall(service,hub,rendering,now)
    if not ok then
        listen(nil);set("health","service error: "..tostring(err));nextScan=now+1
    end
    if view or ctx then
        local drawn,why=pcall(draw,now)
        if not drawn then view,ctx,font=nil,nil,nil;set("health","display error: "..tostring(why)) end
    end
end
function M.close()
    clear("armed");clear("pulse");clear("intent")
    attach();write(pulse,0)
end
return M

