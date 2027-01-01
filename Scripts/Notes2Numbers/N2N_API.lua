-- @noindex
-- @version 0.3.0
-- Numbers2Notes public Lua client. Positions are seconds, {qn=...}, or omitted.
local r,A=reaper,{}
local dir=debug.getinfo(1,"S").source:match("^@(.+[/\\])")
local colors=dofile(assert(dir).."numbers2notes_colors.lua")
local function copy(t)
    if type(t)~="table" then return t end
    local c={}
    for k,v in pairs(t) do c[k]=copy(v) end
    return c
end
local function project() return r.EnumProjects(-1,"") end
local function context()
    if not r.N2N_QueryContextV1 then return nil,"Core query API unavailable" end
    local stamp=r.N2N_QueryContextV1()
    local session,activation,draft,render,hash,has=stamp:match("^(%d+)/(%d+)/(%d+)/(%d+)/(%d+)/([01])$")
    if not session then return nil,"No active project context" end
    return {project=project(),stamp=stamp,session=session,activation=activation,draftRevision=tonumber(draft),
            renderRevision=tonumber(render),hash=hash,hasDraft=has=="1"}
end
A.GetContext=context
function A.GetVersion() return r.N2N_GetVersion and r.N2N_GetVersion() end
function A.GetCapabilities()
    local out={}
    for v in (r.N2N_GetCapabilities and r.N2N_GetCapabilities() or ""):gmatch("[^,]+") do out[v]=true end
    if out["context-v1"] and r.N2N_QueryContextV1 and r.N2N_OpenGUI and r.N2N_ReadDraftV1 and r.N2N_WriteDraftV1 then
        out["chart-edit-v1"],out["chart-position-v1"]=true,true
        if out["chart-history-v1"] then out["chart-transaction-v1"]=true end
    end
    if r.N2N_RetryTake and r.N2N_CancelTake then out["takes-v1"]=true end
    if r.N2N_BoostTrack and r.N2N_ClearBoost and r.N2N_GetBoostedTrack then out["boost-v1"]=true end
    return out
end
function A.GetClientVersion() return "0.3.0" end
local function parseVersion(v)
    if type(v)~="string" then return end
    local major,minor,patch,tail=v:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
    if not major then return end
    local tag,n=tail:match("^%-(%a+)%.(%d+)$")
    local rank=tail=="" and 4 or ({dev=0,alpha=1,beta=2,rc=3})[tag]
    if rank then return {tonumber(major),tonumber(minor),tonumber(patch),rank,tonumber(n) or 0} end
end
function A.CheckCompatibility(minimum,required)
    local actual=A.GetVersion()
    local current,want=parseVersion(actual),parseVersion(minimum or "0.0.0")
    if not current then return nil,"N2N Core missing or unrecognized" end
    if not want or (required~=nil and type(required)~="table") then return nil,"Invalid compatibility request" end
    for i=1,5 do
        if current[i]<want[i] then return nil,"Requires Core "..minimum.." or later. Found "..actual end
        if current[i]>want[i] then break end
    end
    local caps=A.GetCapabilities()
    for _,cap in ipairs(required or {}) do
        if not caps[cap] then return nil,"Missing N2N capability "..tostring(cap) end
    end
    return true
end
function A.GetChartRevision() local c,e=context(); if c then return c.draftRevision end return nil,e end
function A.GetRenderRevision() local c,e=context(); if c then return c.renderRevision end return nil,e end
function A.HasChart() local c,e=context(); if c then return c.hasDraft or c.renderRevision>0 end return nil,e end
function A.NeedsUpdate()
    local c,e=context(); if not c then return nil,e end
    local stamp,flag,when=r.GetExtState("N2N_QUERY_V1","status"):match("^(.-)|(%a+)|(.+)$")
    local age=r.time_precise()-(tonumber(when) or -10)
    if stamp~=c.stamp or age<0 or age>1 then return nil,"Waiting for current editor status" end
    if flag=="busy" then return nil,"Rendering" end
    if flag=="none" then return c.hasDraft and c.renderRevision==0 end
    return flag=="dirty"
end
local function qn(p,pos)
    if type(pos)=="table" then return assert(tonumber(pos.qn),"Expected {qn=number}") end
    if pos==nil then pos=(r.GetPlayStateEx(p)&5)~=0 and r.GetPlayPositionEx(p) or r.GetCursorPositionEx(p) end
    return r.TimeMap2_timeToQN(p,pos)
end
local function find(list,q)
    local lo,hi=1,#list
    while lo<=hi do
        local m=(lo+hi)//2
        if list[m].startQN<=q+1e-9 then lo=m+1 else hi=m-1 end
    end
    return hi
end
local function at(list,q)
    local row=list[find(list,q)]
    if row and q<row.endQN-1e-9 then return row end
end
local bases={[1]="Intro",[5]="Verse 1",[9]="Pre-Chorus 1",[13]="Chorus 1",[17]="Bridge",
    [32]="Verse 2",[36]="Pre-Chorus 2",[40]="Chorus 2",[44]="Solo",[59]="Verse 3",
    [63]="Pre-Chorus 3",[67]="Chorus 3",[71]="Outro",[80]="Turn"}
local names={[26]="MAIN",[27]="User 1",[28]="User 2",[29]="User 3",[75]="Drop",[76]="Breakdown",[77]="Count-In",[78]="Fadeout"}
local function slotInfo(slot)
    if names[slot] then return {slot=slot,name=names[slot],label=names[slot]} end
    for base,name in pairs(bases) do
        if slot>=base and slot<base+4 then
            local variant=string.char(65+slot-base)
            return {slot=slot,name=name,variant=variant,label=name.." "..variant}
        end
    end
end
local mode={[0]="Ionian",[2]="Dorian",[4]="Phrygian",[5]="Lydian",[7]="Mixolydian",[9]="Aeolian",[11]="Locrian"}
local sharp={"C","C#","D","D#","E","F","F#","G","G#","A","A#","B"}
local flat={"C","Db","D","Eb","E","F","Gb","G","Ab","A","Bb","B"}
local function pitchName(pc,key)
    return ((key=="F" or key:find("b")) and flat or sharp)[pc+1]
end
local function readLabels(c)
    local function get(key) return select(2,r.GetProjExtState(c.project,"N2N_QUERY_V1",key)) end
    local hash,n=get("manifest"):match("^(%d+)/(%d+)$")
    if hash~=c.hash or not n or tonumber(n)>700 then return end
    local pieces={}
    for i=1,tonumber(n) do
        local hex=get(tostring(i))
        assert(#hex<=3000 and #hex%2==0 and not hex:find("[^%x]"))
        pieces[i]=hex:gsub("..",function(x)return string.char(tonumber(x,16)) end)
    end
    local bytes=table.concat(pieces)
    local header,chart,relative,count,k=string.unpack("<s4s4I1I4",bytes)
    local _,expected=r.GetProjExtState(c.project,"N2N","RenderedChartV1")
    assert(chart==expected and count<=8192 and relative<=1)
    local rows={}
    for i=1,count do
        local a,b,key,spelling,num,letter,swing,nextPos=string.unpack("<ddI1s1s1s1i2",bytes,k)
        assert(key<12 and a>=0 and b>a and (i==1 or a>=rows[i-1].endQN-1e-8))
        rows[i]={startQN=a,endQN=b,keyPC=key,key=spelling,number=num,chord=letter,swing=swing,rest=num=="Rest"}
        k=nextPos
    end
    assert(k==#bytes+1)
    return rows,relative==1,header
end
local function decode(c)
    local blocks={}
    for i=0,127 do
        local s=r.N2N_ReadRenderPageV1(i)
        blocks[#blocks+1]=s
        if #s<32768 then break end
    end
    local hex=table.concat(blocks)
    local k=1
    local function read()
        local v=string.unpack(">d",string.pack(">I8",assert(tonumber(hex:sub(k,k+15),16))))
        k=k+16
        return v
    end
    assert(read()==1)
    local swing,tonic,center=read(),read(),read()
    local ns,nn,nm=read(),read(),read()
    assert(ns<=4096 and nn<=24997 and nm<=8192 and #hex==16*(40+ns*3+nn*4+nm*2))
    k=40*16+1
    local sections,scales,groups={},{},{}
    for i=1,ns do
        local a,b,slot=read(),read(),read()
        local row=slotInfo(slot) or {slot=slot,name="Unknown"}
        row.index,row.startQN,row.endQN=i,a,b
        sections[i]=row
    end
    for i=1,nn do
        local pitch,q,stop,vel=read(),read(),read(),read()
        q=q==0 and 0 or q+.0625
        local g=groups[#groups]
        if not g or math.abs(q-g.startQN)>1/96 then
            g={startQN=q,endQN=stop,notes={}};groups[#groups+1]=g
        end
        local pc=pitch%12
        if vel==90 then g.bass=pc
        else
            g.notes[pc]=true
            if vel==89 then g.root=pc end
        end
        g.endQN=math.max(stop,g.endQN)
    end
    for i=1,nm do
        local q,mask=read(),read()
        scales[i]={startQN=q==0 and 0 or q+.09375,mask=math.tointeger(mask)}
    end
    local ok,rows,relative,header=pcall(readLabels,c)
    if not ok or not rows then
        rows,header={},nil
        for i,g in ipairs(groups) do
            local b=math.min(g.endQN,groups[i+1] and groups[i+1].startQN or math.huge)
            if b>g.startQN then rows[#rows+1]={startQN=g.startQN,endQN=b,sourceOnly=true} end
        end
    end
    local offset=(center-tonic)%12
    for i,h in ipairs(rows) do
        h.index=i
        h.sourceKeyPC=tonic
        h.mode=mode[offset]
        local key=h.keyPC or tonic
        local shift=relative and key or 0
        h.modalRootPC=(key+offset)%12
        h.modalRoot=pitchName(h.modalRootPC,h.key or sharp[key+1])
        if not h.swing or h.swing<0 then h.swing=swing end
        local q=h.startQN
        local g=at(groups,q+math.min(.0001,(h.endQN-q)/2))
        h.notes={}
        if g and not h.rest then
            h.root=g.root and (g.root+shift)%12
            h.bass=g.bass and (g.bass+shift)%12 or h.root
            for note in pairs(g.notes) do h.notes[#h.notes+1]=(note+shift)%12 end
            table.sort(h.notes)
        end
        local scale=scales[find(scales,q+.00001)]
        if scale then
            h.scale={}
            for pc=0,11 do
                if scale.mask&(1<<pc)~=0 then h.scale[#h.scale+1]=(pc+tonic+shift)%12 end
            end
        end
        local section=at(sections,q)
        if section then h.section,h.slot=section.label,section.slot end
    end
    assert(c.stamp==r.N2N_QueryContextV1(),"Project changed")
    return {stamp=c.stamp,project=c.project,sections=sections,rows=rows,swing=swing,header=header}
end
local cache
local function snapshot()
    local c,e=context()
    if not c then return nil,e end
    if c.renderRevision==0 then return nil,"No validated render. Run F7 or F8." end
    local key=c.session.."/"..c.activation.."/"..c.renderRevision.."/"..c.hash
    if not cache or cache.key~=key or cache.project~=c.project then
        local ok,s=pcall(decode,c)
        if not ok then return nil,"Cannot read render: "..tostring(s) end
        cache=s;cache.key=key
    end
    return cache
end
local function query(which,pos,index,direction)
    local s,err=snapshot();if not s then return nil,err end
    local list=s[which]
    if index then return copy(list[index]) end
    local q=qn(s.project,pos)
    if direction then
        local i=find(list,q)
        if direction>0 then i=i+1 elseif at(list,q) then i=i-1 end
        return copy(list[i])
    end
    return copy(at(list,q))
end
function A.GetHarmony(pos) return query("rows",pos) end
function A.GetNextHarmony(pos) return query("rows",pos,nil,1) end
function A.GetPreviousHarmony(pos) return query("rows",pos,nil,-1) end
function A.GetSection(pos) return query("sections",pos) end
function A.GetSectionByIndex(i) if i then return query("sections",nil,i) end end
function A.GetHarmonyByIndex(i) if i then return query("rows",nil,i) end end
function A.GetSectionCount() local s,e=snapshot();if s then return #s.sections end return nil,e end
function A.GetHarmonyCount() local s,e=snapshot();if s then return #s.rows end return nil,e end
for name,key in pairs{Chord="chord",Number="number",Root="root",Bass="bass",ChordNotes="notes",Key="key",
                      Scale="scale",ModalRoot="modalRoot",Mode="mode",Swing="swing"} do
    A["Get"..name]=function(pos)
        local h,e=A.GetHarmony(pos)
        if not h then return nil,e end
        return h[key]
    end
end


function A.GetBeat(pos)
    local p=project()
    if not p then return nil,"No project" end
    local q=qn(p,pos)
    if q<0 then return nil,"Before project start" end
    local index=r.TimeMap_QNToMeasures(p,q)
    local _,a,b,n,d=r.TimeMap_GetMeasureInfo(p,index)
    if not a or not b or b<=a then return nil,"No measure" end
    local _,map=r.GetProjExtState(p,"Numbers2Notes","PulseMeters1")
    local tag=(map or ""):sub(index+1,index+1)
    if d==4 and math.abs(b-a-n)<1e-5 and ((n==2 and tag=="6") or (n==4 and tag=="C")) then n,d=n*3,8 end
    local compound=d==8 and (n==6 or n==12)
    local count=compound and n//3 or n
    local beat=(q-a)*count/(b-a)
    local phase=beat-math.floor(beat)
    local parts=compound and 3 or 2
    return {bar=index+1,beat=math.floor(beat)+1,phase=phase,subdivision=math.floor(phase*parts)+1,
        subdivisions=parts,beats=count,qn=q,startQN=a,endQN=b,top=n,den=d,meter=("%d/%d"):format(n,d),
        bpm=r.TimeMap_GetDividedBpmAtTime(p,r.TimeMap2_QNToTime(p,q))}
end
function A.GetMeter(pos)
    local b,e=A.GetBeat(pos)
    if b then return b.meter,b.top,b.den end
    return nil,e
end
function A.GetSongInfo()
    local s,e=snapshot();if not s then return nil,e end
    local text="\n"..(s.header or "")
    local function field(name) return text:match("\n[ \t]*"..name..":[ \t]*([^\r\n]*)") end
    local initial=A.GetBeat({qn=0}) or {}
    return {title=field("Title"),writer=field("Writer"),form=field("Form"),key=field("Key") or (s.rows[1] or {}).key,
            bpm=initial.bpm,meter=initial.meter,swing=s.swing,sections=#s.sections,events=#s.rows}
end
local function sectionTarget(which,pre)
    local s,e=snapshot(); if not s then return nil,e end
    local t
    if type(which)=="number" then t=s.sections[which]
    elseif type(which)=="string" then
        for _,v in ipairs(s.sections) do
            if which==v.label or which==v.name then t=v;break end
        end
    end
    if not t then return nil,"Unknown section" end
    pre=pre or 0
    if pre~=0 and pre~=1 and pre~=2 then return nil,"Use 0, 1 or 2 bars" end
    local q=t.startQN
    if pre>0 then
        local bar=r.TimeMap_QNToMeasures(s.project,q+1e-7)
        q=select(2,r.TimeMap_GetMeasureInfo(s.project,math.max(0,bar-pre)))
    end
    return s.project,r.TimeMap2_QNToTime(s.project,q)
end
local function navigate(section,bars,play)
    local p,time=sectionTarget(section,bars)
    if not p then return false,time end
    local state=r.GetPlayStateEx(p)
    if p~=project() or (state&4)~=0 or r.EnumProjects(0x40000000,"") then return false,"Transport busy" end
    r.SetEditCurPos2(p,time,true,play)
    if play and state&1==0 then r.OnPlayButtonEx(p) end
    return true
end
function A.PlaySection(section,pre) return navigate(section,pre,true) end
function A.GotoSection(section) return navigate(section,0,false) end
local aliases={["#1"]="b2",["#2"]="b3",["#4"]="b5",["#5"]="b6",["#6"]="b7"}
function A.GetPitchColor(degree)
    local name=tostring(degree):gsub("♭","b"):gsub("♯","#")
    return colors.reference[aliases[name] or name]
end
function A.GetSectionColor(name)
    if type(name)=="number" then name=(slotInfo(name) or {}).name end
    if type(name)~="string" then return nil end
    local v=colors.sectionRGB(name=="MAIN" and "Default" or name:gsub(" [ABCD]$",""))
    if v then return (v[1]<<16)|(v[2]<<8)|v[3] end
end
function A.GetTrackColor(name) return colors.tracks[tostring(name):lower()] end
function A.GetThemeColor(name) return colors.ui[name] end
local kinds={arp=1,drum=2,["drum-arranger"]=2,rhythm=2,step=3,["cell-fx"]=4,soundgrid=5,["fx-5"]=5,["fx-6"]=6}
function A.GetSequencers()
    local c,e=context(); if not c then return nil,e end
    if not r.N2N_RegistryV2 or not r.N2N_RegistryV2() then return nil,"Core registry unavailable" end
    local data=r.GetExtState("N2N_CORE_REGISTRY_V2","snapshot")
    local session,act,gen,rev=data:match("^V2\t(%d+)\t(%d+)\t(%d+)\t(%-?%d+)\n")
    if session~=c.session or act~=c.activation or tonumber(rev)~=r.GetProjectStateChangeCount(c.project)
        or not data:match("\nEND\n$") then return nil,"Waiting for a current registry" end
    local list,counts={},{}
    local track,number
    for line in data:gmatch("[^\n]+") do
        if line:sub(1,2)=="T\t" then
            local i,guid=line:match("^T\t(%d+)\t(.+)$")
            number=tonumber(i)
            track=r.GetTrack(c.project,number-1)
            if not track or r.GetTrackGUID(track):upper()~=guid:upper() then return nil,"Track changed" end
        elseif line:sub(1,2)=="F\t" then
            local i,fx,guid,id,key,build,caps=line:match("^F\t(%d+)\t(%d+)\t([^\t]+)\t(%-?%d+)\t([^\t]+)\t([^\t]+)\t(.+)$")
            id,fx=tonumber(id),tonumber(fx)
            if not id or not track or number~=tonumber(i) then return nil,"Invalid inventory" end
            counts[id]=(counts[id] or 0)+1
            if kinds[key] then
                if (r.TrackFX_GetFXGUID(track,fx) or ""):upper()~=guid:upper()
                    or math.floor(r.TrackFX_GetParam(track,fx,4)+.5)~=id then return nil,"Sequencer changed" end
                local _,name=r.GetTrackName(track)
                list[#list+1]={track=track,trackNumber=number,name=name,id=id,kind=key,fx=fx,guid=guid,
                    build=build,capabilities=caps,enabled=r.TrackFX_GetEnabled(track,fx) and not r.TrackFX_GetOffline(track,fx)}
            end
        end
    end
    for _,v in ipairs(list) do v.conflict=counts[v.id]~=1 or v.id<1 or v.id>512 end
    if c.stamp~=r.N2N_QueryContextV1() then return nil,"Project changed" end
    return list
end
function A.GetSequencerInfo(id)
    local list,e=A.GetSequencers();if not list then return nil,e end
    for _,v in ipairs(list) do
        if v.id==id then
            if v.conflict then return nil,"Ambiguous instance ID" end
            return v
        end
    end
    return nil,"Unknown sequencer"
end
function A.OpenSequencer(id)
    local v,e=A.GetSequencerInfo(id);if not v then return false,e end
    r.TrackFX_Show(v.track,v.fx,3)
    return true
end
local function pattern(id,view)
    local t,e=A.GetSequencerInfo(id);if not t then return nil,e end
    if not t.enabled then return nil,"Sequencer unavailable" end
    if not view and r.GetPlayStateEx(project())&1==0 then return nil,"Stopped" end
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    local read=r.gmem_read
    local box=4300000+32*id
    local addr=8340000+16*(id-1)+(view and 8 or 0)
    local stamp=read(addr)
    local key,token,owner=read(addr+1),read(addr+2),read(addr+3)
    local slot,target,lock=read(addr+4),read(addr+5),read(addr+6)
    local age=r.time_precise()-stamp
    if stamp<=0 or age<0 or age>.5 or key<=0 or token<=0 or owner<=0 or key~=read(8000000+id)
        or read(box)~=token or read(box+1)~=key or read(box+2)~=t.trackNumber-1 or read(box+3)~=kinds[t.kind]
        or read(box+5)~=token or read(box+6)~=owner or read(box+7)~=t.fx or stamp~=read(addr) then
        return nil,"No fresh bound sequencer status"
    end
    local result=slotInfo(slot)
    if not result then return nil,"No active pattern" end
    result.section=slotInfo(target)
    result.inherited=target~=slot
    result.lock=lock
    return result
end
function A.GetPlayingPattern(id) return pattern(id,false) end
function A.GetViewedPattern(id) return pattern(id,true) end
for _,name in ipairs{"RetryTake","CancelTake","BoostTrack","GetBoostedTrack","ClearBoost"} do
    A[name]=r["N2N_"..name]
end
dofile(dir.."numbers2notes_edit.lua").client(A,r,dofile(dir.."numbers2notes_project_state.lua"))
return A
