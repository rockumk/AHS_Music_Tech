-- @noindex
-- Run from repository root with Lua 5.4. No host, files or audio devices used.
local module="Scripts/Notes2Numbers/numbers2notes_gmem.lua"
local function scenario(kind,mode)
    local now,mem,report,visits=10,{},"",0
    local reg=8000029
    local addr=(kind=="Arp" and 6700000 or 6600000)+32+28*4
    local owner={id=29,guid="prior"}
    local a,b={tracks={{owner}},master={}},{tracks={},master={}}
    local active=a
    local function at(t,i)
        if i==0x1000000 then return t.input end
        if i==0x2000002 then return t[1].child end
        return t[i+1]
    end
    reaper={
        GetExtState=function() return "" end,
        SetExtState=function(section,key,value,persist)
            assert(section=="N2N_SLOT_WATCH" and key=="status" and not persist)
            report=value
        end,
        gmem_attach=function(ns) assert(ns=="N2N_Ecosystem_RSKennedy") end,
        gmem_read=function(i) return mem[i] or 0 end,
        gmem_write=function(i,v) mem[i]=v end,
        time_precise=function() return now end,
        EnumProjects=function(i)
            if i==-1 then return active elseif i==0 then return a elseif i==1 then return b
            elseif i==0x40000000 and mode=="render" then return a end
        end,
        GetCurrentProjectInLoadSave=function() if mode=="load" then return a end end,
        GetPlayStateEx=function(p) return p.play or 0 end,
        GetProjectStateChangeCount=function() return 3 end,
        CountTracks=function(p) return #p.tracks end,
        GetMasterTrack=function(p) visits=visits+1;return p.master end,
        GetTrack=function(p,i) return p.tracks[i+1] end,
        GetTrackName=function() return true,"Audio" end,
        GetTrackColor=function() return 0 end,
        GetMediaTrackInfo_Value=function() return 1 end,
        GetSetMediaTrackInfo_String=function() return true,"" end,
        TrackFX_GetRecCount=function(t) return t.input and 1 or 0 end,
        CountMediaItems=function(p) return p.item and 1 or 0 end,
        GetMediaItem=function(p) return p.item end,
        CountTakes=function() return 1 end,
        GetTake=function(item) return item end
    }
    for _,api in ipairs({"TrackFX_","TakeFX_"}) do
        local function set(k,v) reaper[api..k]=v end
        set("GetCount",function(t) return #t end)
        set("GetFXGUID",function(t,i) return at(t,i).guid end)
        set("GetFXName",function(t,i) return true,at(t,i).child and "Container" or "JS: N2N "..kind end)
        set("GetNamedConfigParm",function(t,i,k)
            if at(t,i).child then
                if k=="container_count" then return true,"1" end
                if k=="container_item.0" and mode~="unknown" then return true,tostring(0x2000002) end
            end
            return false,""
        end)
        set("GetNumParams",function(t,i) return at(t,i).child and 0 or 5 end)
        set("GetParamName",function() return true,"Instance ID" end)
        set("GetParam",function(t,i) return at(t,i).id end)
    end
    mem[reg],mem[addr],mem[addr+1]=143,143,now
    mem[reg+1],mem[7100500+28],mem[7000000+16*28]=987,42,123
    local e=dofile(module)
    local function tick(t) now=t;e.PublishTrackIdentity(false) end
    tick(10)
    assert(visits==0)
    if mode=="switch" then active=b else a.tracks={} end
    tick(11)
    if mode=="tab" then b.tracks={{owner}}
    elseif mode=="undo" then a.tracks={{owner}}
    elseif mode=="master" then b.master={owner}
    elseif mode=="monitor" then b.master.input=owner
    elseif mode=="input" then b.tracks={{input=owner}}
    elseif mode=="take" then b.item={owner}
    elseif mode=="container" or mode=="unknown" then b.tracks={{{guid="folder",child=owner}}}
    elseif mode=="changed" then mem[reg]=144
    elseif mode=="newfx" then b.tracks={{{id=29,guid="different"}}}
    elseif mode=="transport" then b.play=1
    elseif mode=="beat" then mem[addr+1]=13.9
    elseif mode=="command" then mem[addr+2]=1
    elseif mode=="transfer" then mem[6400000]=1
    elseif mode=="rebuild" then render_co=true
    elseif mode=="offline" then b.tracks={{{id=0,guid=owner.guid}}}
    end
    tick(13)
    assert(mem[reg]~=0)
    tick(14)
    render_co=nil
    if mode=="switch" then assert(visits==0) end
    assert(not report:match("incomplete host"),report)
    assert(mem[reg+1]==987)
    if mode=="delete" then
        assert(mem[reg]==0 and mem[7100500+28]==0 and mem[7000000+16*28]==0,report)
        assert(report:match("released 1, last ID 29"))
        tick(30)
        assert(visits==2 and mem[reg+1]==987)
    else
        assert(mem[reg]~=0 and mem[7100500+28]==42,mode.." "..report)
    end
end
for _,kind in ipairs({"Arp","Drum Arranger","Step"}) do
    for _,mode in ipairs({"delete","tab","undo","master","monitor","input","take","container","unknown","changed","newfx","transport","beat","command","transfer","load","render","rebuild","offline","switch"}) do
        scenario(kind,mode)
    end
end
print("PASS: registration cleanup and owner protection (3 sequencers, 20 cases each)")
