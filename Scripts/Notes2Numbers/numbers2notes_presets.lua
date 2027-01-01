-- @description Numbers2Notes - Preset snapshots
-- @version 1.1.1
-- @author Rock Kennedy
-- @noindex
-- PresetCaptureApply flat JSON snapshots. The filename is the user's alias.
local M={}
local surge={name="CLAPi: Surge XT (Surge Synth Team)",key="clap_chunk",format="clap"}
local vital={name="VST3i: Vital (Matt Tytel)",key="vst_chunk",format="vst3"}
local products={["CLAP: Surge XT"]=surge,["VST3i: Vital"]=vital}
local function clean(s)
    return s:lower():gsub("%s+"," "):match("^%s*(.-)%s*$")
end
local function matches(name,p)
    local fmt,title=clean(name):match("^(%w+)%s*:%s*(.+)$")
    return fmt and fmt:gsub("i$","")==p.format and title==clean(p.name):match(": (.*)")
end
local function named(t,i,key)
    local ok,value=reaper.TrackFX_GetNamedConfigParm(t,i,key)
    if ok and value and value~="" then return value end
end
-- Vital VST3 class from the original N2N capture. Ignore the host-specific path.
local vitalID="56535456697461766974616C00000000"
local function classID(id)
    local hex=(id or ""):match("{(%x+)}?$") or (id or ""):match("^(%x+)$")
    if hex and #hex==32 then return hex:upper() end
end
local function compatible(p,saved,live)
    if p==vital and classID(saved) then
        return classID(saved)==vitalID and classID(live)==vitalID
    end
    return saved==live
end
local function identify(t,i,p)
    local name=named(t,i,"fx_name")
    local ok,label=reaper.TrackFX_GetFXName(t,i,"")
    name=name or (ok and label) or ""
    local kind=named(t,i,"fx_type")
    local fmt=kind and clean(kind):gsub("i$","")
    local id=named(t,i,"fx_ident")
    local prefix=clean(name):match("^(%w+)%s*:")
    prefix=prefix and prefix:gsub("i$","")
    if p==vital and classID(id) then
        -- A generic VST label alone cannot identify VST3.
        if classID(id)==vitalID and (not fmt or fmt=="vst3" or fmt=="vst")
           and (not prefix or prefix=="vst3" or prefix=="vst")
           and (fmt=="vst3" or prefix=="vst3" or id:lower():find(".vst3<",1,true)) then
            return true
        end
    elseif (not fmt or fmt==p.format) and matches(name,p) then
        return true
    end
    return false,("Expected %s. Found %s (type %s, ID %s)"):format(
        p.name,name,kind or "unknown",classID(id) or "unrecognized")
end

-- Accept only a flat object with string values. Never execute a preset.
local function parse(s)
    local pos=1
    local function token(c)
        pos=assert(s:match("^%s*"..c.."()",pos))
    end
    local function str()
        token('"')
        local parts={}
        while true do
            local j=assert(s:find('["\\%c]',pos))
            parts[#parts+1]=s:sub(pos,j-1)
            pos=j+1
            if s:sub(j,j)=='"' then return table.concat(parts) end
            assert(s:sub(j,j)=='\\')
            local char=s:sub(pos,pos)
            if char=="u" then
                local hex=assert(s:match("^u00(%x%x)",pos))
                parts[#parts+1]=string.char(tonumber(hex,16))
                pos=pos+5
            else
                parts[#parts+1]=assert(( {['"']='"',['\\']='\\',['/']='/',n='\n',r='\r',t='\t'} )[char])
                pos=pos+1
            end
        end
    end
    local d={}
    token("{")
    for n=1,12 do
        local k=str()
        assert(not d[k])
        token(":")
        d[k]=str()
        if s:match("^%s*}%s*$",pos) then return d end
        token(",")
    end
    error("Too many fields")
end
local function valid(s)
    if not s or #s<8 or #s%4~=0 or s:find("[^A-Za-z0-9+/=]") then return false end
    local pad=s:find("=",1,true)
    return not pad or pad==#s or (pad==#s-1 and s:sub(-1)=="=")
end
local function unpack_snapshot(s,p)
    local ok,d=pcall(parse,s)
    if not ok or not d.fx_name or not matches(d.fx_name,p) then return nil end
    local chunk
    if d.mode=="chunk" and d.chunk_key==p.key and not d.vst_chunk and not d.clap_chunk then
        chunk=d.chunk
    elseif not d.mode and not d.chunk_key and not d.chunk and not (d.clap_chunk and d.vst_chunk) then
        chunk=d[p.key]
    end
    if valid(chunk) then return chunk,d end
end
-- Factory assets are read-only. Captures and overrides stay in the personal directory.
local scriptDir=debug.getinfo(1,"S").source:match("^@(.+[\\/])")
local function directory(p)
    return reaper.GetResourcePath().."/Scripts/Presets/"..p.name:gsub(":","_")
end
local function safe(alias)
    return alias and alias~="" and not alias:find('[<>:"/\\|?*%c]') and not alias:find("[. ]$")
end
-- Capture for callers that provide their own save UI. Return JSON without
-- touching the instrument, creating directories or replacing personal files.
function M.capture(t,i,search,alias)
    local p=products[search]
    if not p or not safe(alias) or not identify(t,i,p) then return nil,"Invalid instrument or alias" end
    local state=named(t,i,p.key)
    local id=named(t,i,"fx_ident")
    if not valid(state) or not id or id:find("%c") then return nil,"Missing state or plug-in identifier" end
    local function quote(s)
        return '"'..s:gsub('\\','\\\\'):gsub('"','\\"')..'"'
    end
    local json='{"mode":"chunk","chunk_key":"'..p.key..'","fx_name":'..quote(p.name)
        ..',"fx_ident":'..quote(id)..',"fx_preset":'..quote(alias)..',"chunk":"'..state..'"}'
    if #json>16*1024*1024 then return nil,"Snapshot too large" end
    return json,directory(p).."/"..alias..".json"
end

-- Surge can enqueue a CLAP patch until the audio engine processes a block.
-- Check newly created instances only. Existing-FX replacement needs synchronous
-- confirmation before the original instrument may be removed.
local pending={}
function M.resetChecks() pending={} end
local function patchName(chunk)
    if not chunk then return end
    local digits="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local bytes,bits,n={},0,0
    for j=1,math.min(#chunk,2048) do
        local d=digits:find(chunk:sub(j,j),1,true)
        if not d then break end
        bits=(bits<<6)|(d-1);n=n+6
        if n>=8 then
            n=n-8
            bytes[#bytes+1]=string.char(bits>>n)
            bits=bits&((1<<n)-1)
        end
    end
    return table.concat(bytes):match('<meta%s+name="([^"]+)"')
end
function M.poll(now)
    if #pending==0 then return end
    local r=reaper
    local project=r.EnumProjects(-1,"")
    local messages={}
    for j=#pending,1,-1 do
        local q=pending[j]
        if project~=q.project then
            table.remove(pending,j)
        elseif now>=q.next then
            local fx
            if r.ValidatePtr2(project,q.track,"MediaTrack*") then
                for k=0,r.TrackFX_GetCount(q.track)-1 do
                    if r.TrackFX_GetFXGUID(q.track,k)==q.guid then fx=k;break end
                end
            end
            local state=fx and named(q.track,fx,surge.key)
            local got=patchName(state)
            local msg
            if not fx then msg="instrument removed before verification"
            elseif state==q.expected then msg="snapshot confirmed"
            elseif got and q.name and got==q.name and got~=q.oldName then
                msg="patch name confirmed ("..got.."), exact settings unverified"
            elseif q.tries>=2 then
                msg=not state and "could not read Surge state" or state==q.old and "Surge still reports its previous state" or
                    "settings unverified"..(got and " (reported patch: "..got..")" or "")
            else
                q.tries=q.tries+1
                q.next=now+(q.tries==1 and .25 or .75)
            end
            if msg then
                messages[#messages+1]=q.alias.." - "..msg.."."
                table.remove(pending,j)
            end
        end
    end
    if #messages>0 then return table.concat(messages,"\n") end
end

function M.apply(t,i,search,alias,newInstance)
    local p=products[search]
    if not p then
        if reaper.TrackFX_SetPreset(t,i,alias) then return true end
        return false,"Preset not found or rejected"
    end
    if not safe(alias) then return false,"Invalid snapshot filename" end
    local identified,reason=identify(t,i,p)
    if not identified then return false,reason end
    local path=directory(p).."/"..alias..".json"
    local file,err,errno=io.open(path,"rb")
    if not file and errno==2 and scriptDir then
        path=scriptDir.."Presets/"..(p==surge and "SurgeXT-CLAP" or "Vital-VST3").."/"..alias..".json"
        file,err,errno=io.open(path,"rb")
    end
    if not file then
        if errno==2 and reaper.TrackFX_SetPreset(t,i,alias) then return true end
        return false,"Snapshot unavailable: "..(err or path)
    end
    local data=file:read(16*1024*1024+1)
    file:close()
    if not data or #data>16*1024*1024 then return false,"Empty or oversized snapshot" end
    local chunk,d=unpack_snapshot(data,p)
    if not chunk then return false,"Invalid or incompatible snapshot for "..alias end
    if d.fx_ident and not compatible(p,d.fx_ident,named(t,i,"fx_ident")) then return false,"Different plug-in identifier" end
    if d.fx_version or d.plugin_version then return false,"Cannot verify plug-in version" end
    local previous=named(t,i,p.key)
    if not previous then return false,"Cannot read "..p.key end
    if previous==chunk then return true end
    if not reaper.TrackFX_SetNamedConfigParm(t,i,p.key,chunk) then
        return false,"Instrument rejected "..alias
    end
    if newInstance and p==surge then
        local guid=reaper.TrackFX_GetFXGUID(t,i)
        if not guid or guid=="" then return false,"Missing FX identity for verification" end
        pending[#pending+1]={project=reaper.EnumProjects(-1,""),track=t,guid=guid,
            alias=alias,old=previous,expected=chunk,oldName=patchName(previous),name=patchName(chunk),
            next=reaper.time_precise()+.1,tries=0}
        return true,"queued"
    end
    local after=named(t,i,p.key)
    if not after or after==previous then
        if not after then reaper.TrackFX_SetNamedConfigParm(t,i,p.key,previous) end
        return false,"Could not confirm change for "..alias
    end
    return true
end
return M

