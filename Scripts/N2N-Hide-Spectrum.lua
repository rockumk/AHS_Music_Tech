-- @description N2N - Hide Spectrum tracks and enable MIDI background selection
-- @noindex
-- The flag identifies candidates for the N2N MIDI background picker.
-- Visibility in the editor itself is still controlled by REAPER.
local function markBackground(track,force)
    local r=reaper
    local function tag(key)
        local ok,s=r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:"..key,"",false)
        return ok and s or ""
    end
    local id=tag("ID")
    if id~="7_1" and id~="15_1" then return false end
    local owner=tag("OWNER")
    if owner~="" and owner~=r.GetTrackGUID(track) then return false end
    if tag("Backgroundable")=="1" then
        if not force then return false end
    elseif not r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:Backgroundable","1",true) then
        return false
    end
    if r.GetMediaTrackInfo_Value(track,"B_SHOWINTCP")~=0 then
        r.SetMediaTrackInfo_Value(track,"B_SHOWINTCP",0)
    end
    -- Retain expansion and unrelated flags, clear exclude and auto-pruned.
    local flags=math.tointeger(r.GetMediaTrackInfo_Value(track,"I_MIDI_TRACKSEL_FLAG") or 0)
    if flags and flags>=0 and (flags&6)~=0 then
        r.SetMediaTrackInfo_Value(track,"I_MIDI_TRACKSEL_FLAG",flags & ~6)
    end
    return true
end

local r=reaper
local p=r.EnumProjects(-1,"")
local grids={}
for i=0,r.CountTracks(p)-1 do
    local tr=r.GetTrack(p,i)
    local _,id=r.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
    if id=="7_1" or id=="15_1" then
        if grids[id] then
            r.MB("Duplicate N2N background grid ID "..id..". No tracks changed.","Numbers2Notes",0)
            return
        end
        grids[id]=tr
    end
end
if not next(grids) then r.MB("No N2N Spectrum tracks found.","Numbers2Notes",0) return end
local marked=0
r.Undo_BeginBlock2(p)
local ok,err=pcall(function()
    for _,tr in pairs(grids) do
        if markBackground(tr,true) then marked=marked+1 end
    end
end)
r.TrackList_AdjustWindows(false)
r.UpdateArrange()
r.Undo_EndBlock2(p,"N2N: Hide and tag Spectrum tracks",-1)
if not ok then r.MB(tostring(err),"Numbers2Notes",0)
elseif marked==0 then r.MB("No matching original Spectrum tracks could be tagged.","Numbers2Notes",0) end
