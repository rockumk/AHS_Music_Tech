-- @noindex
-- Run once in the active project. Read the actual hub scanner without starting
-- its services or publishing anything to shared memory.
local r=reaper
local function scanner()
    local path=r.GetResourcePath().."/Scripts/AHS_Music_Tech/Scripts/Notes2Numbers/numbers2notes_gmem.lua"
    local f=assert(io.open(path,"rb"),"Cannot find the installed Numbers2Notes hub module")
    local source=f:read("a"):gsub("\r\n","\n")
    f:close()
    local chunks={}
    for _,name in ipairs({"kind_of","is_topline","is_sustained","scan_lua"}) do
        local body=source:match("\n(local function "..name.."%b().-\nend)\n")
        assert(body,"Hub scanner changed. Update this diagnostic.")
        chunks[#chunks+1]=body
    end
    -- Whitelist read-only APIs. No access to file, transport or write functions.
    local api={}
    for name in ("CountTracks GetTrack GetTrackName GetTrackColor ColorFromNative GetTrackGUID "..
        "GetSetMediaTrackInfo_String GetMediaTrackInfo_Value TrackFX_GetCount TrackFX_GetFXName "..
        "TrackFX_GetNamedConfigParm TrackFX_GetNumParams TrackFX_GetParam TrackFX_GetFXGUID"):gmatch("%S+") do
        api[name]=r[name]
    end
    api.GetSetMediaTrackInfo_String=function(track,key)
        return r.GetSetMediaTrackInfo_String(track,key,"",false)
    end
    return assert(load(table.concat(chunks,"\n").."\nreturn scan_lua","hub inventory","t",
        {reaper=api,math=math,type=type}))()
end
local function check()
    for _,name in ipairs({"N2N_RegistryV2","N2N_RefreshRegistryNow"}) do
        if not r.APIExists(name) then return "SKIP  Core V2 unavailable. Lua discovery remains active." end
    end
    local scan=scanner()
    local function get(key) return r.GetExtState("N2N_CORE_REGISTRY_V2",key) end
    local p=assert(r.EnumProjects(-1,""),"No active project")
    local function active() assert(p==r.EnumProjects(-1,""),"Active project changed. Retry.") end
    local t0=r.time_precise()
    assert(r.N2N_RefreshRegistryNow() and r.N2N_RegistryV2(),"No current Core inventory")
    active()
    local t1=r.time_precise()
    local caps=get("capabilities")
    assert((","..caps..","):find(",inventory-v2,",1,true),"Missing inventory-v2 capability")
    local data=get("snapshot")
    local session,activation,generation,change,body=data:match("^V2\t(%d+)\t(%d+)\t(%d+)\t(%-?%d+)\n(.*)END\n$")
    assert(session and session~="0" and generation==get("generation"),"Incomplete or stale inventory")
    local function valid()
        active()
        assert(tonumber(change)==r.GetProjectStateChangeCount(p),"Project changed during scan. Retry.")
        assert(get("generation")==generation and get("snapshot")==data and get("capabilities")==caps,
            "Core inventory changed during scan. Retry.")
    end
    valid()
    local from=r.time_precise()
    local rows=scan(p)
    local elapsed=r.time_precise()-from
    valid()
    local kinds={arp="ARP",drum="DRUM",["drum-arranger"]="DRUM",rhythm="DRUM",step="STEP"}
    local lua,core,tracks,slots,seen={}, {}, {}, {}, {}
    local totals={ARP=0,DRUM=0,STEP=0}
    local problems,extra,issues={},{},{}
    local function mismatch(s) problems[#problems+1]=s end
    local function loc(i,f) return ("Track %d, FX %d"):format(i,f+1) end
    for _,row in ipairs(rows) do
        if row.fx~=nil then
            local key=loc(row.number,row.fx)
            assert(not lua[key],"Duplicate Lua entry at "..key)
            lua[key]=row
            totals[row.kind]=totals[row.kind]+1
        end
    end
    local count=r.CountTracks(p)
    assert(body=="" or (body:sub(-1)=="\n" and not body:find("\n\n",1,true) and body:sub(1,1)~="\n"),"Malformed inventory")
    local cached={}
    local current=0
    for line in body:gmatch("[^\n]+") do
        local row={}
        for v in (line.."\t"):gmatch("([^\t]*)\t") do row[#row+1]=v end
        local i=tonumber(row[2])
        if row[1]=="T" then
            assert(#row==3 and i==current+1 and i<=count,"Invalid track sequence")
            current=i
            local tr=r.GetTrack(p,i-1)
            assert(tr and row[3]~="" and r.GetTrackGUID(tr):upper()==row[3]:upper(),"Track identity mismatch at "..i)
            tracks[i]=tr
        else
            local f,slot=tonumber(row[3]),tonumber(row[5])
            local tr=tracks[i]
            assert(row[1]=="F" and #row==8 and tr and i==current and f and f%1==0 and f>=0
                and f<r.TrackFX_GetCount(tr) and slot and slot%1==0,"Invalid FX row")
            local key=loc(i,f)
            assert(not core[key],"Duplicate Core entry at "..key)
            local id=row[4]:upper()
            assert(id~="" and id==r.TrackFX_GetFXGUID(tr,f):upper(),"FX identity mismatch at "..key)
            assert(not seen[id],"Duplicate FX identity at "..key)
            seen[id]=true
            assert(row[6]:match("^[a-z0-9_.%-]+$") and #row[6]<=64 and row[7]:match("^[a-z0-9_.%-]+$")
                and #row[7]<=64 and (row[8]..","):match("^slot,") and #row[8]<=101,"Invalid descriptor at "..key)
            for cap in (row[8]..","):gmatch("([^,]*),") do
                assert(cap:match("^[a-z0-9_.%-]+$") and #cap<=64,"Invalid capability at "..key)
            end
            local raw=r.TrackFX_GetNumParams(tr,f)>4 and r.TrackFX_GetParam(tr,f,4) or -1
            local live=type(raw)=="number" and math.abs(raw)<=1000000 and math.floor(raw+.5) or -1
            if slot~=live then mismatch(key.." has a stale slot") end
            if slot<1 or slot>512 then issues[#issues+1]=key.." has invalid slot "..slot
            elseif slots[slot] then issues[#issues+1]="Slot "..slot.." shared by "..slots[slot].." and "..key
            else slots[slot]=key end
            cached[#cached+1]={index=i,fx=f,guid=id,slot=slot}
            core[key]=true
            local expected=lua[key]
            if expected then
                if expected.guid:upper()~=id or expected.track~=tr or expected.id~=slot or kinds[row[6]]~=expected.kind then
                    mismatch(key.." differs. Lua "..expected.kind.." "..expected.id..", Core "..row[6].." "..slot)
                end
            elseif kinds[row[6]] then mismatch(key.." only in Core ("..row[6]..")")
            else extra[#extra+1]=key.."  "..row[6].." "..row[7].."  "..row[8] end
        end
    end
    assert(current==count,"Missing track in Core inventory")
    for key,row in pairs(lua) do if not core[key] then mismatch(key.." only in Lua ("..row.kind..")") end end
    valid()
    local known=totals.ARP+totals.DRUM+totals.STEP
    local status=#problems>0 and "FAIL" or #issues>0 and "REVIEW" or known==0 and "SKIP" or "PASS"
    local out={status.."  N2N component comparison  |  Session "..session.." / "..activation,
        ("Tracks %d   Arp %d   Drum %d   Step %d   Additional %d"):format(count,totals.ARP,totals.DRUM,totals.STEP,#extra),
        ("Differences %d   Slot warnings %d   Core refresh %.2f ms   Lua scan %.2f ms"):format(
            #problems,#issues,(t1-t0)*1000,elapsed*1000)}
    if known==0 then out[#out+1]="No sequencers found by Lua. Try a populated project." end
    if not (","..caps..","):find(",component-slot-v1,",1,true) then out[#out+1]="Generic discovery unavailable." end
    for _,list in ipairs({problems,issues,extra}) do
        table.sort(list)
        for i=1,math.min(#list,12) do out[#out+1]=list[i] end
        if #list>12 then out[#out+1]="... and "..(#list-12).." more" end
    end
    -- Measure a warm lookup separately from checking every cached FX.
    -- Never trust the timer alone as evidence that a project is unchanged.
    if status=="PASS" and (r.GetPlayStateEx(p)&5)==0 then
        local function lookup()
            active()
            assert(r.N2N_RegistryV2() and get("generation")==generation
                and r.GetProjectStateChangeCount(p)==tonumber(change),"Inventory changed during timing. Retry.")
            return cached
        end
        local function verified()
            for _,entry in ipairs(lookup()) do
                local tr=r.GetTrack(p,entry.index-1)
                assert(tr and tracks[entry.index]==tr and entry.fx<r.TrackFX_GetCount(tr)
                    and r.TrackFX_GetFXGUID(tr,entry.fx):upper()==entry.guid
                    and math.floor(r.TrackFX_GetParam(tr,entry.fx,4)+0.5)==entry.slot,
                    "Cached FX changed during timing. Retry.")
            end
        end
        local function median(values)
            table.sort(values)
            return values[math.floor(#values/2)+1]*1000
        end
        local function sample(fn,n)
            local start=r.time_precise()
            for i=1,n do fn(p) end
            return (r.time_precise()-start)/n
        end
        local hits,checks,scans={},{},{}
        local start=r.time_precise()
        for i=1,9 do
            if r.time_precise()-start>0.040 or (r.GetPlayStateEx(p)&5)~=0 then break end
            hits[i]=sample(lookup,32)
            checks[i]=sample(verified,1)
            scans[i]=sample(scan,1)
        end
        valid()
        if #hits>=3 then
            out[#out+1]=("Median (%d rounds)   Cached lookup %.4f ms   With FX checks %.4f ms   Lua scan %.4f ms")
                :format(#hits,median(hits),median(checks),median(scans))
        else out[#out+1]="Timing skipped. Too few stable samples." end
    elseif status=="PASS" then
        out[#out+1]="Timing skipped during playback or recording."
    end
    return table.concat(out,"\n")
end
local ok,result=pcall(check)
r.ShowConsoleMsg((ok and result or "FAIL  "..tostring(result):gsub("^.-:%d+: ","")).."\n")
