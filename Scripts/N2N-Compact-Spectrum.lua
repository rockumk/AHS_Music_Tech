-- @description N2N - Show Spectrum tracks at minimum TCP height (test)
-- @noindex
-- Undo once to restore the prior layout. No MIDI, FX, mixer or routing edits.
local r=reaper
local project=r.EnumProjects(-1,"")
local title="N2N Compact Spectrum"
local labels={["7_1"]="Absolute",["15_1"]="Relative"}
local tracks,seen={},{}
local function tag(t,key)
    local ok,s=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:"..key,"",false)
    return ok and s or ""
end
for i=0,r.CountTracks(project)-1 do
    local t=r.GetTrack(project,i)
    local id=tag(t,"ID")
    if labels[id] then
        local owner=tag(t,"OWNER")
        if seen[id] or (owner~="" and owner~=r.GetTrackGUID(t)) then
            r.MB("Ambiguous Spectrum track identity ("..id.."). No changes made.",title,0)
            return
        end
        tracks[#tracks+1]={track=t,label=labels[id]}
        seen[id]=true
    end
end
if #tracks==0 then r.MB("No N2N Spectrum grids found.",title,0) return end
local get,set=r.GetMediaTrackInfo_Value,r.SetMediaTrackInfo_Value
local function apply()
    for _,g in ipairs(tracks) do
        local t=g.track
        set(t,"B_HEIGHTLOCK",0)
        set(t,"B_SHOWINTCP",1)
        set(t,"I_HEIGHTOVERRIDE",1)
        set(t,"B_HEIGHTLOCK",1)
        if tag(t,"Backgroundable")~="1" then
            r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:Backgroundable","1",true)
        end
    end
    r.TrackList_AdjustWindows(false)
    for _,g in ipairs(tracks) do
        local t=g.track
        local flags=math.tointeger(get(t,"I_MIDI_TRACKSEL_FLAG") or 0)
        if flags and flags>=0 and flags&6~=0 then set(t,"I_MIDI_TRACKSEL_FLAG",flags & ~6) end
    end
    r.UpdateArrange()
end
r.Undo_BeginBlock2(project)
local ok,err=pcall(apply)
r.Undo_EndBlock2(project,title,-1)
if not ok then r.MB(tostring(err).."\nUndo to restore the previous layout.",title,0) return end
local function report()
    if project~=r.EnumProjects(-1,"") then return end
    local lines={"Requested 1 px per Spectrum track.",""}
    for _,g in ipairs(tracks) do
        local t=g.track
        if not r.ValidatePtr2(project,t,"MediaTrack*") then return end
        local h=get(t,"I_TCPH")
        local lock=get(t,"B_HEIGHTLOCK")==1 and "locked" or "unlocked"
        local flags=math.tointeger(get(t,"I_MIDI_TRACKSEL_FLAG") or 0)
        local state=get(t,"B_SHOWINTCP")==0 and "TCP hidden" or
            (flags and flags&6~=0 and "MIDI list filtered" or "TCP shown")
        lines[#lines+1]=("%s  •  %d px  •  %s  •  %s"):format(g.label,h,lock,state)
    end
    lines[#lines+1]="\nCheck the MIDI editor's regular track list for both grids."
    r.MB(table.concat(lines,"\n"),title,0)
end
r.defer(report)
