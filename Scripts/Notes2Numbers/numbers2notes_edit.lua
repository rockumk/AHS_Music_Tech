-- @noindex
-- @version 1.2.0
-- Detached Lua edits. Only the bound Numbers2Notes editor commits them.
local M={}
local ns="N2N_CHART_EDIT_V1"
local function stamp(r)
    return r.N2N_QueryContextV1 and r.N2N_QueryContextV1():match("^(%d+/%d+/%d+)/")
end
local function read(r,key) return r.GetExtState(ns,key) end
local function write(r,key,value) r.SetExtState(ns,key,value,false) end
local function pending(r)
    local id,deadline,rev,cmd,data=read(r,"request"):match("^([^|]+)|([%d%.]+)|([^|]+)|(%a+)|(.*)$")
    if id and tonumber(deadline) and tonumber(deadline)>r.time_precise() then return id,rev,cmd,data end
    if id then r.DeleteExtState(ns,"request",false) end
end
local function result(r,id,status,detail)
    if status~="updating" then
        local slot=((tonumber(read(r,"latest")) or 0)%64)+1
        local old=read(r,"slot"..slot)
        if old~="" then r.DeleteExtState(ns,"result"..old,false) end
        write(r,"slot"..slot,id)
        write(r,"latest",tostring(slot))
    end
    write(r,"result"..id,status.."|"..(detail or ""))
end
local function field(c) return c.mode==7 and "letters" or "numbers" end
local aliases={ts=true,time=true,timesignature=true,meter=true,metre=true}
-- Source offsets, never expanded Form occurrences or rendered ties.
local function scan(s,rhythm)
    local list,i={},1
    while i<=#s do
        local ch=s:sub(i,i)
        local name,eq=s:match("^(%a+[ \t]*%a*)[ \t]*()=",i)
        if ch=="{" then
            i=(s:find("}",i,true) or #s)+1
        elseif ch=="=" or (name and aliases[name:lower():gsub("%s","")]) then
            i=(eq or i)+1
            repeat
                local stop=s:match("^[ \t]*[^,%s%[%]%(%){%=}]+()",i)
                if not stop then break end
                if rhythm then rhythm.directive(s:sub(i,stop-1)) end
                i=stop
                if s:sub(i,i)~="," then break end
                i=i+1
            until i>#s
        else
            local token=s:match("^[^%s%[%]%(%){}=|]+",i)
            local isWeight=token and token:match("^%d+$") and s:sub(i+#token,i+#token):match("[%[(]")
            if token and not isWeight then
                list[#list+1]={first=i,last=i+#token-1,text=token}
            end
            if rhythm then rhythm.consume(ch,token,#list,isWeight) end
            i=i+(token and #token or 1)
        end
    end
    return list
end

-- Timed insertion works on written measures, before compound-meter pulse conversion.
-- Each chord has weight one in its immediate group. A prefix like 3(...) gives
-- the group weight three. Wrapping one leaf leaves all its siblings in place.
local function layout(c,s)
    local header="\n"..c.header.."\n"
    local meter=header:match("\n%s*[Mm]eter:[ \t]*([^\r\n]+)") or header:match("\n%s*[Tt]ime:[ \t]*([^\r\n]+)") or "4/4"
    local function measure(v)
        local a,b=v:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
        assert(a and ({["2/4"]=1,["3/4"]=1,["4/4"]=1,["6/8"]=1,["12/8"]=1})[a.."/"..b],"Unsupported meter")
        return tonumber(a)/tonumber(b),b=="8" and 3/8 or 1/4
    end
    local bar,pulse=measure(meter:match("%S") and meter or "4/4")
    local group,weight,measureNo,spans=nil,1,1,{}
    local function consume(ch,token,count,isWeight)
        if isWeight then weight=tonumber(token)
        elseif token then
            spans[count]={bar=bar,pulse=pulse,measure=measureNo,parent=group,offset=group and group.total or 0}
            if group then group.total=group.total+1 else measureNo=measureNo+1 end
        elseif ch=="[" or ch=="(" then
            assert((ch=="[")==(group==nil),"Invalid rhythm group")
            assert(weight>0 and weight<=65536,"Invalid group weight")
            if group then group.total=group.total+weight end
            group={parent=group,total=0,weight=weight,offset=group and group.total-weight or 0,close=ch=="[" and "]" or ")"}
            weight=1
        elseif ch=="]" or ch==")" then
            assert(group and group.close==ch and group.total>0,"Invalid rhythm group")
            if not group.parent then measureNo=measureNo+group.weight end
            group=group.parent
        end
    end
    scan(s,{
        directive=function(v) if v:find("/",1,true) then bar,pulse=measure(v) end end,
        consume=consume
    })
    assert(not group,"Unclosed rhythm group")
    for _,t in ipairs(spans) do
        local length,g,depth,offset=1,t.parent,0,t.offset
        while g do
            assert(depth<23,"Rhythm group too deep")
            length=length*g.weight/g.total
            offset=g.offset+offset*g.weight/g.total
            depth=depth+1
            g=g.parent
        end
        t.start,t.length=t.measure+offset,length*t.bar
    end
    return spans,bar
end

local function noteLength(note)
    local duration
    if type(note)=="number" then duration=note
    elseif type(note)=="string" then
        local a,b,dot=note:match("^(%d+)/(%d+)(%.?)$")
        if a then duration=tonumber(a)/tonumber(b)*(dot=="." and 1.5 or 1) end
    end
    assert(duration and duration>0 and duration<math.huge,"Expected a note value such as 1/4")
    return duration
end

local function timed(c,s,index,t,value,note)
    local duration=noteLength(note)
    assert(not value:find("<",1,true) and not (t and t.text:find("<",1,true)),"Remove the push before timed insertion")
    assert(value~="%" and (not t or t.text~="%"),"Expand the repeated measure first")
    local spans,bar=layout(c,s)
    local length,inside=t and spans[index].length or bar,t and spans[index].parent
    local ratio=duration/length
    assert(ratio<=1+1e-10,"Note exceeds available duration")
    local a=t and s:sub(1,t.first-1) or s..(s:match("%S$") and " " or "")
    local b=t and s:sub(t.last+1) or ""
    if math.abs(ratio-1)<1e-10 then
        if not t or t.text=="-" then return a..value..b end
        assert(not inside,"No time left for the original chord. Use SetChord to replace it.")
        return a..value.." "..t.text..b
    end
    local function part(n,v) return n==1 and v or n.."("..v..")" end
    for total=2,3840 do
        local n=math.floor(total*ratio+.5)
        if n>0 and n<total and math.abs(n/total-ratio)<1e-10 then
            local pair=part(n,value).." "..part(total-n,t and t.text or "-")
            return a..(inside and "("..pair..")" or "["..pair.."]")..b
        end
    end
    error("Note value cannot be expressed in this group",0)
end

-- Beat 1 is the start of a written measure. In 6/8 and 12/8 a beat is a dotted quarter.
local function atPosition(c,tokens,measure,beat,value,note,insert)
    assert(type(measure)=="number" and measure>=1 and measure%1==0 and
        type(beat)=="number" and beat>=1 and beat<math.huge,"Expected one-based measure and beat")
    assert(type(value)=="string" and value:match("^[^%s%[%]%(%){}=|,%%<%z]+$"),"Expected one unpushed chord")
    local s=c[field(c)]
    local spans=layout(c,s)
    for i,t in ipairs(spans) do
        local start=(measure-t.start)*t.bar+(beat-1)*t.pulse
        if start>=-1e-10 and start<t.length-1e-10 then
            assert((beat-1)*t.pulse<t.bar-1e-10,"Beat outside measure")
            local old=tokens[i]
            assert(old.text~="%" and not old.text:find("<",1,true),"Expand repeats or remove pushes before editing")
            local duration=note~=nil and noteLength(note) or t.length-start
            assert(duration<=t.length-start+1e-10,"Duration crosses a chord boundary")
            assert(not insert or start>1e-10 or old.text=="-" or duration<t.length-1e-10,
                "Use SetChordAt to replace the entire chord")
            for total=1,3840 do
                local left=math.floor(total*start/t.length+.5)
                local n=math.floor(total*duration/t.length+.5)
                if n>0 and left+n<=total and math.abs(left/total-start/t.length)<1e-10
                    and math.abs(n/total-duration/t.length)<1e-10 then
                    local parts={}
                    local function add(k,v)
                        if k>0 then parts[#parts+1]=k==1 and v or k.."("..v..")" end
                    end
                    add(left,old.text);add(n,value);add(total-n-left,old.text)
                    local body=table.concat(parts," ")
                    if #parts>1 then body=t.parent and "("..body..")" or "["..body.."]" end
                    return s:sub(1,old.first-1)..body..s:sub(old.last+1)
                end
            end
            error("Duration cannot be represented in this group",0)
        end
    end
    error("Position outside written chart",0)
end

function M.client(A,r,codec)
    local bindings=setmetatable({},{__mode="k"})
    function A.GetChart()
        local rev=stamp(r)
        if not rev then return nil,"Core draft API unavailable" end
        local send,c=codec.bind(r,r.EnumProjects(-1,""))
        if not send then return nil,c end
        if rev~=stamp(r) then return nil,"Project changed" end
        c=c or {header="Title: \nWriter: \nBPM: 120\nMeter: 4/4\nKey: C\nSwing: 0\nForm: ",
            mode=1,numbers="",letters="",lyrics="",notes="",groove=string.rep("0,",32)}
        c.chart_notes=c.chart_notes or ""
        bindings[c]=rev
        return c
    end
    function A.GetChordTokens(c)
        if not bindings[c] or type(c[field(c)])~="string" then return nil,"Use GetChart first" end
        return scan(c[field(c)])
    end
    local function edit(c,index,op,value,note)
        local list,err=A.GetChordTokens(c)
        if not list then return nil,err end
        local k=field(c)
        local s,t=c[k],list[index]
        if op~="delete" then
            if type(value)~="string" or not value:match("^[^%s%[%]%(%){}=|,%z]+$") then return nil,"Expected one chord" end
        end
        if note~=nil then
            if not t and index~=#list+1 then return nil,"Chord index out of range" end
            local ok,replacement=pcall(timed,c,s,index,t,value,note)
            if not ok then return nil,replacement end
            c[k]=replacement
        elseif op=="insert" and index==#list+1 then
            c[k]=s..(s:match("%S$") and " " or "")..value
        elseif not t then return nil,"Chord index out of range"
        else
            local a,b=s:sub(1,t.first-1),s:sub(t.last+1)
            if op=="insert" then
                -- Do not turn a chord immediately before a group into a repeat count.
                c[k]=a..value.." "..t.text..b
            elseif op=="delete" then
                c[k]=a..b:gsub("^[ \t]","")
            else
                local push=t.text:match("^<%.") or t.text:match("^2?[tT]<") or t.text:match("^<<?") or ""
                if value:find("<",1,true) then push="" end
                c[k]=a..push..value..b
            end
        end
        return true
    end
    function A.SetChord(c,i,v) return edit(c,i,"set",v) end
    function A.InsertChord(c,i,v,note) return edit(c,i,"insert",v,note) end
    function A.DeleteChord(c,i) return edit(c,i,"delete") end

    local function position(c,m,b,v,n,insert)
        local tokens,why=A.GetChordTokens(c)
        if not tokens then return nil,why end
        local ok,s=pcall(atPosition,c,tokens,m,b,v,n,insert)
        if not ok then return nil,s end
        c[field(c)]=s
        return true
    end
    function A.InsertChordAt(c,m,b,v,n)
        if n==nil then return nil,"Specify a note value" end
        return position(c,m,b,v,n,true)
    end
    function A.SetChordAt(c,m,b,v,n) return position(c,m,b,v,n,false) end
    function A.DeleteChordAt(c,m,b,n) return position(c,m,b,"-",n,false) end

    local function enqueue(rev,cmd,data)
        if not rev or stamp(r)~=rev then return nil,"Project or draft changed. Read again." end
        if pending(r) then return nil,"Another edit is queued" end
        if not r.N2N_OpenGUI or not r.N2N_OpenGUI() then return nil,"Cannot open Numbers2Notes" end
        local id=r.genGuid()
        write(r,"request",id.."|"..("%.6f"):format(r.time_precise()+15).."|"..rev.."|"..cmd.."|"..data)
        return id
    end
    function A.SetChart(c,opts)
        if not bindings[c] then return nil,"Use the chart returned by GetChart" end
        if opts~=nil and type(opts)~="table" then return nil,"Expected options table" end
        if c.mode~=1 and c.mode~=7 then return nil,"Invalid mode" end
        -- The editor derives the other spelling using its own key changes.
        local size=0
        for _,k in ipairs{"numbers","letters","header","notes","lyrics","chart_notes","groove"} do
            if type(c[k])~="string" or c[k]:find("%z") then return nil,"Invalid "..k end
            size=size+#c[k]
        end
        if size>1048542 then return nil,"Draft too large" end
        if not c[field(c)]:find("%S") then return nil,"Empty chart" end
        return enqueue(bindings[c],opts and opts.update==true and "both" or "save",codec.encode(c))
    end
    A.BeginChartEdit=A.GetChart
    function A.CommitChartEdit(c,opts)
        local ticket,why=A.SetChart(c,opts)
        if ticket then bindings[c]=nil end
        return ticket,why
    end
    function A.CancelChartEdit(c)
        if not bindings[c] then return nil,"No open chart edit" end
        bindings[c]=nil
        return true
    end
    function A.UndoChart() return enqueue(stamp(r),"undo","") end
    function A.Update() return enqueue(stamp(r),"update","") end
    function A.GetEditStatus(id)
        if type(id)~="string" then return nil,"Invalid ticket" end
        local state,why=read(r,"result"..id):match("^(%a+%_?%a*)|(.*)$")
        if state then return state,why end
        if pending(r)==id then return "queued" end
        return nil,"Unknown or expired ticket"
    end
end

function M.validate(c,preview,theory,guard,toLetters,toNumbers)
    local function header(k)
        return ("\n"..c.header.."\n"):match("\n"..k..":[ \t]*([^\r\n]-)[ \t]*[\r\n]")
    end
    local key=header("Key")
    if not key or key=="" then key="C" end
    assert(theory.key_table[key],"Invalid key")
    local meter=header("Meter")
    assert(not meter or meter=="" or ({["2/4"]=1,["3/4"]=1,["4/4"]=1,["6/8"]=1,["12/8"]=1})[meter],"Invalid meter")
    local bpm,swing=header("BPM"),header("Swing")
    assert(not bpm or bpm=="" or (tonumber(bpm) and tonumber(bpm)>=2 and tonumber(bpm)<=960),"Invalid BPM")
    if swing then swing=swing:gsub("%%$","") end
    assert(not swing or swing=="" or (tonumber(swing) and tonumber(swing)>=0 and tonumber(swing)<=100),"Invalid swing")
    local source=c[field(c)]
    assert(source:find("%S"),"Empty chart")
    local stack,close={}, {["("]=")",["["]="]",["{"]="}"}
    for sym in source:gmatch("[%[%]%(%){}]") do
        if close[sym] then stack[#stack+1]=close[sym]
        else assert(table.remove(stack)==sym,"Unbalanced chart groups") end
    end
    assert(#stack==0,"Unclosed chart group")
    if c.mode==7 then c.numbers=toNumbers(key,c.letters) else c.letters=toLetters(key,c.numbers) end
    local song=preview(c.header,c.numbers,false)
    local events={}
    for _,section in ipairs(song.sections) do
        for _,bar in ipairs(section.bars) do
            for _,e in ipairs(bar) do events[#events+1]={0,0,e.length*960,e.num} end
        end
    end
    assert(guard.validate(events,theory,""))
end

function M.frame(r,L,codec,busy,validate,update,running)
    local active=L.editTicket
    if active then
        if not running then
            result(r,active,L.editPublished and "updated" or "update_failed",
                L.editPublished and "" or "Update cancelled or failed. Check Render feedback.")
            L.editTicket,L.editPublished=nil,nil
        end
        return
    end
    local id,rev,cmd,data=pending(r)
    if not id then return end
    r.DeleteExtState(ns,"request",false)
    local saved=false
    local ok,err=pcall(function()
        assert(rev==stamp(r),"Project or draft changed")
        assert(not busy and not running,"Editor busy. Retry when idle.")
        if cmd=="update" then assert(r.N2N_QueryContextV1():match("/1$"),"No embedded draft to update") end
        assert(cmd=="save" or cmd=="both" or cmd=="update" or cmd=="undo","Invalid request")
        if cmd~="update" then
            -- Keep an editor-local stack. An intervening manual write or tab switch
            -- invalidates the stack rather than undoing across unrelated changes.
            local stack=L.editUndo
            if not stack or stack.rev~=rev then stack={} end
            local c
            if cmd=="undo" then
                c=assert(stack[#stack],"No matching chart transaction to undo")
            else
                c=assert(codec.decode(data))
                validate(c)
            end
            assert(rev==stamp(r),"Draft changed during validation")
            local ok,previous=L.draft.commitChart(c)
            assert(ok,previous)
            saved=true
            stack.rev=stamp(r)
            if cmd=="undo" then table.remove(stack)
            elseif stack.rev~=rev then
                stack[#stack+1]=previous
                if #stack>16 then table.remove(stack,1) end
            end
            L.editUndo=stack
            if cmd~="both" then return result(r,id,"saved") end
        end
        L.editTicket,L.editPublished=id,false
        assert(update())
        result(r,id,"updating")
    end)
    if not ok then
        L.editTicket,L.editPublished=nil,nil
        result(r,id,(saved or cmd=="update") and "update_failed" or "rejected",tostring(err))
    end
end
return M
