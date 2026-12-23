-- @noindex
-- Run from the repository root. No live REAPER state or server is used.
local files,prefs,seq,project={},{},0,"alpha.rpp"
local function renderer()
    local env=setmetatable({io={},os={}},{__index=_G})
    function env.io.open(p,mode)
        if mode=="rb" and not files[p] then return nil end
        return {read=function()return files[p] end,
            write=function(_,s)files[p]=s return true end,close=function()return true end}
    end
    function env.os.rename(a,b) files[b],files[a]=files[a],nil return true end
    function env.os.remove(a) files[a]=nil return true end
    return assert(loadfile("Scripts/Notes2Numbers/numbers2notes_chart.lua","t",env))()
end
local r={
    EnumProjects=function()return project,project end,
    GetExtState=function(s,k)return prefs[s..k] or "" end,
    SetExtState=function(s,k,v)prefs[s..k]=v end,
    genGuid=function()seq=seq+1 return "guid"..seq end,
    RecursiveCreateDirectory=function()end,GetResourcePath=function()return "test" end
}
local function build()
    return {title="New",chartNotes="Updated",top=4,den=4,sections={}}
end
local m=renderer()
local path=m.webPath(r,false)
local function publish(follow)
    local song=build()
    song.studio,song.remote,song.title=true,true,"Old"
    song.sharedNotes='Saved "notes"'
    song.chartNotes='Old\n'..song.sharedNotes
    m.export(song,r,true,follow,false)
    return song
end
local old=publish(true)
local nextPage=publish(true)
assert(old.link==nextPage.link and nextPage.revision==2 and nextPage.saveId~=old.saveId)
local function check(rev)
    assert(files[path]:find('"revision":'..rev..'[,}]'))
end
m=renderer()
project="beta.rpp"
assert(m.refresh(r,build))
check(2)
project="alpha.rpp"
assert(m.refresh(r,build))
check(3)
assert(files[path]:find('Updated\\u000a\\u000aSaved \\u0022notes\\u0022',1,true))
m.setLinked(r,false)
m=renderer()
assert(not m.linked(r) and m.refresh(r,build))
check(3)
m.setLinked(r,true)
assert(m.refresh(r,build))
check(4)
assert(not m.refresh(r,function()error("temporary")end))
assert(m.refresh(r,build))
check(5)
publish(false)
m.setLinked(r,true)
assert(m.refresh(r,build))
check(7)
files[path]=files[path].."edited"
m=renderer()
assert(m.refresh(r,build) and files[path]:sub(-6)=="edited")
print("PASS webcast save, relink, render, restart, pause, ownership and retry")
