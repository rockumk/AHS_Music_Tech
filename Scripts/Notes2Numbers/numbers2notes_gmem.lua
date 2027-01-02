-- @description numbers2notes_gmem
-- @version 1.9.92
-- @author Rock Kennedy
-- @noindex
-- @about
--   # numbers2notes_gmem
--   Numbers2Notes Support File.
-- @changelog
--   + Publish chord membership and service precise pattern, bar and chord playback requests.
--   + Avoid competing meter writes when Core owns Boost.
--   + Share the validated meter service with Topline and tolerate asynchronous meter updates.
--   + Honor a temporary strong Boost request for the active Topline output.
--   + Accept Boost from a verified SoundGrid instance on an ordinary track.
--   + Handle a Boost ticket observed before its JSFX finishes publishing.
--   + Include the active project Master FX chain in the sequencer inventory.
--   + Restore the rendered source tonic for Topline without an optional relative grid.
--   + Preserve pattern meters in libraries and verified bank backups.
--   + Include Cell FX inserts in pattern backups and publish separate guide intensities.
--   + Publish section and pitch colors for sequencer displays.
--   + Share section colors across Song and Sections views.
--   + Fit track names and pattern grids to the resized Tracks panel.
--   + Song view, occurrence highlighting and inventory recovery.
--   + Route Cell FX and expansion sequencers separately from instrument banks.
--   + Seek from the sequencer measure map and refresh guides on render.




-- RESERVE local REC_CUES_ON = 5000100;


-- Standalone installations without the Hub still use the host timeline.
local songRegionAt
do
    local dir=debug.getinfo(1,"S").source:match("^@(.+[\\/])")
    local loadRegions=dir and loadfile(dir.."numbers2notes_regions.lua")
    songRegionAt=loadRegions and loadRegions().enum or reaper.EnumProjectMarkers3
end

local export = {}
-- Core V2 derives the key from the JSFX basename and slider 5 (Instance ID).
-- These are sequencer kinds, independent of the cue broadcast type numbers.
local insertKinds={soundgrid="SOUNDGRID",["cell-fx"]="CELLFX",["fx-5"]="FX5",["fx-6"]="FX6"}
local songView={}
local scan -- shared active-project inventory, assigned below
local transfer_busy -- assigned after the two bulk transfer services are defined

local note_map = {
    ["C"]=0, ["C#"]=1, ["Db"]=1, ["D"]=2, ["D#"]=3, ["Eb"]=3,
    ["E"]=4, ["F"]=5, ["F#"]=6, ["Gb"]=6, ["G"]=7, ["G#"]=8, ["Ab"]=8,
    ["A"]=9, ["A#"]=10, ["Bb"]=10, ["B"]=11, ["Cb"]=11
}

local function normalize_key(k)
    if not k then return "C" end
    return k:gsub("%s+", "")
end

-- =========================================================
-- 1. ANALYZE (Unchanged)
-- =========================================================
function export.Analyze(take, current_key_string)
    local r = reaper
    if not take or not r.ValidatePtr(take, "MediaItem_Take*") then return 0, 0 end

    local clean_key = normalize_key(current_key_string)
    local rel_tonic = note_map[clean_key] or 0
    
    local scores = {}
    for i = 0, 11 do scores[i] = 0 end

    local _, notecnt, _, _ = r.MIDI_CountEvts(take)
    if notecnt == 0 then return rel_tonic, rel_tonic end

    local start_qn = r.MIDI_GetProjQNFromPPQPos(take, 0)
    local ppq_per_qn = r.MIDI_GetPPQPosFromProjQN(take, start_qn + 1) - r.MIDI_GetPPQPosFromProjQN(take, start_qn)
    local ticks_per_bar = ppq_per_qn * 4
    
    for i = 0, notecnt - 1 do
        local _, _, _, startppq, endppq, _, pitch, _ = r.MIDI_GetNote(take, i)
        local duration = endppq - startppq
        local bar_num_abs = math.floor(startppq / ticks_per_bar)
        local bar_in_phrase = bar_num_abs % 4
        
        local weight = 1
        if bar_in_phrase == 0 then weight = 2 end 
        if bar_in_phrase == 3 then weight = 4 end 
        
        local pc = pitch % 12
        scores[pc] = scores[pc] + (duration * weight)
    end

    local modal_center = rel_tonic
    local max_score = -1
    for i = 0, 11 do
        if scores[i] > max_score then max_score = scores[i]; modal_center = i; end
    end
    
    return rel_tonic, modal_center
end

-- =========================================================
-- 2. SEND CHORDS (Offset -0.0625 / 1/64th Note)
-- =========================================================
local guideSource
function export.SendToGMEM(take, rel_tonic, modal_center, sink)
    local r = sink or reaper
    if not take or not r.ValidatePtr(take, "MediaItem_Take*") then return end

    r.gmem_attach('N2N_Ecosystem_RSKennedy')
    local OFFSET = 3000000
    
    local _, notecnt, _, _ = r.MIDI_CountEvts(take)
    
    r.gmem_write(OFFSET + 1, notecnt)
    r.gmem_write(OFFSET + 2, rel_tonic)
    r.gmem_write(OFFSET + 3, modal_center)
    
    local idx = OFFSET + 10
    
    -- TIMING OFFSET: 1/64th Note
    local CHORD_LOOKAHEAD = 0.0625 
    
    for i = 0, notecnt - 1 do
        local _, _, _, startppq, endppq, _, pitch, vel = r.MIDI_GetNote(take, i)
        
        local start_qn = r.MIDI_GetProjQNFromPPQPos(take, startppq)
        local end_qn   = r.MIDI_GetProjQNFromPPQPos(take, endppq)
        
        -- Apply Offset
        local adj_start = start_qn - CHORD_LOOKAHEAD
        if adj_start < 0 then adj_start = 0 end
        
        -- Note: We generally don't shift the END time, or notes might overlap.
        -- Keeping end_qn 'true' allows the Arp to sustain until the actual end.
        
        r.gmem_write(idx,     pitch)
        r.gmem_write(idx + 1, adj_start)
        r.gmem_write(idx + 2, end_qn)
        r.gmem_write(idx + 3, vel) 
        idx = idx + 4 
    end
    
    r.gmem_write(OFFSET, 1)
    r.gmem_write(OFFSET+4,(r.gmem_read(OFFSET+4)+1)%1000000)
    if not r.guideCacheOnly and r.MIDI_GetHash then
        local ok,hash=r.MIDI_GetHash(take,true,"")
        if ok and hash~="" then
            guideSource={take=take,project=r.EnumProjects(-1,""),hash=hash,rev=r.gmem_read(OFFSET+4),tonic=rel_tonic}
        end
    end
end

-- =========================================================
-- 3. SEND SCALE MAP (Offset -0.09375 / Dotted 1/64th)
-- =========================================================
function export.SendScaleToGMEM(take, rel_tonic, sink)
    local r = sink or reaper
    if not take or not r.ValidatePtr(take, "MediaItem_Take*") then return end

    -- Work in semitones relative to the chart tonic. The renderer tags roots
    -- with velocity 89 and duplicates the bass separately at velocity 90.
    local parent = {[0]=true,[2]=true,[4]=true,[5]=true,[7]=true,[9]=true,[11]=true}
    local function has(chord, interval)
        return chord.tones[(chord.root + interval) % 12]
    end
    local function scale(chord, landing)
        local root, tones = chord.root, chord.tones
        local slots = {}
        for p in pairs(parent) do slots[p] = true end

        -- Keep the old flat interpretation unless a major third or perfect
        -- fifth on a diatonic root identifies a raised degree (e.g. B7).
        local major = has(chord,4) and not has(chord,3)
        for p = 1, 10 do
            if tones[p] and not parent[p] then
                local interval = (p-root)%12
                local raised = parent[root] and major and (interval==4 or interval==7)
                local replace = raised and p-1 or p+1
                local other = raised and p+1 or p-1
                if tones[replace] and parent[other] and not tones[other] then replace=other end
                if slots[replace] and not tones[replace] then
                    slots[replace],slots[p] = nil,true
                end
            end
        end

        -- Only a dominant resolving up a fourth can borrow the destination's
        -- third. A7 -> D or D7 adds F#, A7 -> Dm or no resolution keeps F.
        -- An applied major triad (e.g. II) can imply the same resolution.
        local applied = major and parent[root] and not has(chord,11) and
            (has(chord,10) or (has(chord,7) and not parent[(root+4)%12]))
        if applied and landing and landing.root==(root+5)%12 then
            local minorThird, majorThird = has(landing,3), has(landing,4)
            if minorThird ~= majorThird then
                local pitch = (landing.root + (majorThird and 4 or 3))%12
                local replace = majorThird and pitch-1 or pitch+1
                if not parent[pitch] and not slots[pitch] and slots[replace] and
                   parent[replace] and not tones[replace] then
                    slots[replace],slots[pitch] = nil,true
                end
            end
        end
        local mask = 0
        for p in pairs(slots) do mask = mask + 2^p end
        return math.floor(mask)
    end

    r.gmem_attach('N2N_Ecosystem_RSKennedy')
    local OFFSET, SCALE_LOOKAHEAD = 3100000, 0.09375
    local _, count = r.MIDI_CountEvts(take)
    local entries, last, pending, group = 0, -1
    local function emit(chord, landing)
        local mask = scale(chord, landing)
        if mask ~= last then
            local qn = r.MIDI_GetProjQNFromPPQPos(take,chord.start)
            local ptr = OFFSET + 2 + entries*2
            r.gmem_write(ptr,math.max(0,qn-SCALE_LOOKAHEAD))
            r.gmem_write(ptr+1,mask)
            entries,last = entries+1,mask
        end
    end
    local function accept(chord)
        if not chord or not chord.root then return end
        -- Collapse repeated harmonies regardless of inversion or voicing.
        if pending then
            if pending.root==chord.root and pending.signature==chord.signature then return end
            emit(pending,chord)
        end
        pending=chord
    end
    for i=0,count-1 do
        local ok,_,_,ppq,_,_,pitch,vel = r.MIDI_GetNote(take,i)
        if ok and vel~=90 then
            if not group or math.abs(ppq-group.anchor)>10 then
                accept(group)
                group={anchor=ppq,tones={},signature=0}
            end
            local p=(pitch-rel_tonic)%12
            if vel==89 then group.root,group.start=p,ppq end
            if not group.tones[p] then
                group.tones[p]=true
                group.signature=group.signature+2^p
            end
        end
    end
    accept(group)
    if pending then emit(pending,nil) end
    r.gmem_write(OFFSET+1,entries)
    r.gmem_write(OFFSET,1)
end

--[=[
Previous scale generator (before one-chord lookahead), preserved verbatim.
To revert, replace the active SendScaleToGMEM above with this function.
function export.SendScaleToGMEM(take, rel_tonic, sink)
    local r = sink or reaper
    if not take or not r.ValidatePtr(take, "MediaItem_Take*") then return end

    r.gmem_attach('N2N_Ecosystem_RSKennedy')
    local OFFSET = 3100000 
    
    local _, notecnt, _, _ = r.MIDI_CountEvts(take)
    local scale_entries = 0
    local header_idx = OFFSET + 1
    local write_idx = OFFSET + 2
    local PARENT_MASK = 2741 
    local last_mask = -1 
    
    -- TIMING OFFSET: Dotted 1/64th Note (1.5 * 0.0625)
    local SCALE_LOOKAHEAD = 0.09375
    
    local i = 0
    while i < notecnt do
        local _, _, _, startppq, endppq, _, pitch, vel = r.MIDI_GetNote(take, i)
        
        if vel == 89 then -- ROOTS ONLY
            
            -- 1. Init
            local key_slots = {}
            for k = 0, 11 do
                local key_interval = (k - rel_tonic + 12) % 12
                if (PARENT_MASK & (1 << key_interval)) ~= 0 then
                    key_slots[k] = true
                else
                    key_slots[k] = false
                end
            end
            
            -- 2. Inject
            local j = i
            while j < notecnt do
                local _, _, _, s2, _, _, p2, v2 = r.MIDI_GetNote(take, j)
                if math.abs(s2 - startppq) > 10 then break end 
                key_slots[p2 % 12] = true 
                j = j + 1
            end
            
            -- 3. Cleanup
            for k = 0, 11 do
                if key_slots[k] == true then
                    local interval = (k - rel_tonic + 12) % 12
                    if interval == 1 then key_slots[(rel_tonic + 2) % 12] = false end
                    if interval == 3 then key_slots[(rel_tonic + 4) % 12] = false end
                    if interval == 6 then key_slots[(rel_tonic + 7) % 12] = false end
                    if interval == 8 then key_slots[(rel_tonic + 9) % 12] = false end
                    if interval == 10 then key_slots[(rel_tonic + 11) % 12] = false end
                end
            end
            
            -- 4. Build
            local final_mask = 0
            for k = 0, 11 do
                if key_slots[k] == true then
                    local interval = (k - rel_tonic + 12) % 12
                    final_mask = final_mask | (1 << interval)
                end
            end
            
            -- 5. WRITE WITH TIMING OFFSET
            if final_mask ~= last_mask then
                
                local start_qn = r.MIDI_GetProjQNFromPPQPos(take, startppq)
                local adjusted_start = start_qn - SCALE_LOOKAHEAD
                if adjusted_start < 0 then adjusted_start = 0 end
                
                r.gmem_write(write_idx, adjusted_start)
                r.gmem_write(write_idx + 1, final_mask)
                
                write_idx = write_idx + 2
                scale_entries = scale_entries + 1
                
                last_mask = final_mask
            end
        end
        i = i + 1
    end
    
    r.gmem_write(header_idx, scale_entries)
    r.gmem_write(OFFSET, 1) 
end
]=]


-- Stage 2C: restore only the existing rendered harmony. No track/item,
-- tempo, project settings, or pattern changes. Never use the global chart.
local HARMONY_SEC="N2N_HARMONY_REQUEST_V1"
local harmony_poll=-math.huge
local pc_names={"C","C#","D","Eb","E","F","F#","G","Ab","A","Bb","B"}
local function harmony_take(project,id,name)
    local r=reaper
    local found
    for i=0,r.CountTracks(project)-1 do
        local tr=r.GetTrack(project,i)
        local _,tag=r.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
        local _,label=r.GetTrackName(tr)
        if tag==id or (tag=="" and label==name) then
            if found then return nil,"Multiple "..name.." tracks" end
            found=tr
        end
    end
    if not found then return nil,"Missing "..name end
    local take,generated,multiple
    for i=0,r.CountTrackMediaItems(found)-1 do
        local item=r.GetTrackMediaItem(found,i)
        local t=r.GetActiveTake(item)
        if t and r.TakeIsMIDI(t) then
            local owned=false
            if r.GetSetMediaItemInfo_String then
                local _,meta=r.GetSetMediaItemInfo_String(item,"P_EXT:N2N:RenderV1","",false)
                local _,guid=r.GetSetMediaItemInfo_String(item,"GUID","",false)
                owned=meta and guid and guid~="" and meta:match("^[^|]+")==guid
            end
            local ok,n=r.MIDI_CountEvts(t)
            if owned then
                if generated then return nil,"Multiple generated items on "..name end
                if not ok or n<1 then return nil,"No rendered MIDI on "..name end
                generated=t
            elseif ok and n>0 then
                multiple=take~=nil
                take=t
            end
        end
    end
    if generated then return generated end
    local _,base=r.GetSetMediaTrackInfo_String(found,"P_EXT:N2N:GeneratedV1","",false)
    if base=="1" then return nil,"Missing generated item on "..name end
    if multiple then return nil,"Multiple MIDI items on "..name end
    if take then return take end
    return nil,"No rendered MIDI on "..name
end
-- Match simultaneous notes independent of MIDI sort order. Full-spectrum grids
-- repeat each source note at every MIDI octave. Only collapse complete sets.
local function harmony_events(take,n,expanded)
    local r=reaper
    local events={}
    for i=0,n-1 do
        local good,_,_,st,en,ch,p,v=r.MIDI_GetNote(take,i)
        if not good or p<0 or p>127 then return end
        local sq=r.MIDI_GetProjQNFromPPQPos(take,st)
        local eq=r.MIDI_GetProjQNFromPPQPos(take,en)
        local k=string.format("%.6f:%.6f:%d:%d",sq,eq,ch,v)
        local pitches=events[k]
        if not pitches then pitches={};events[k]=pitches end
        local pitch=expanded and p or p%12
        pitches[pitch]=(pitches[pitch] or 0)+1
    end
    if expanded then
        for k,pitches in pairs(events) do
            local compact={}
            for pitch,times in pairs(pitches) do
                local pc=pitch%12
                if not compact[pc] then
                    for octave=pc,127,12 do
                        if pitches[octave]~=times then return end
                    end
                    compact[pc]=times
                end
            end
            events[k]=compact
        end
    end
    return events
end

-- Only F7/F8 knows the actual pitch space of the MIDI source. An absolute
-- render uses the song tonic, a relative render uses C. The optional spectrum
-- tracks and the user's currently open chart are not authoritative.
local function source_tonic(take,writeTonic)
    local r=reaper
    if not (r.GetMediaItemTake_Item and r.GetSetMediaItemInfo_String and r.MIDI_GetHash) then return end
    local item=r.GetMediaItemTake_Item(take)
    if not item or r.GetActiveTake(item)~=take then return end
    local info=r.GetSetMediaItemInfo_String
    local ok,guid=info(item,"GUID","",false)
    if not ok or not guid or guid=="" then return end
    local _,owner=info(item,"P_EXT:N2N:RenderV1","",false)
    if not owner or owner:match("^[^|]+")~=guid then return end
    local valid,hash=r.MIDI_GetHash(take,true,"")
    if not valid or not hash or hash=="" then return end
    local tag="P_EXT:N2N:SourceTonicV1"
    local prefix=guid.."|"..hash.."|"
    local _,data=info(item,tag,"",false)
    if writeTonic~=nil then
        if not pc_names[writeTonic+1] then return end
        local value=prefix..string.format("%d",writeTonic)
        if data~=value then info(item,tag,value,true) end
    elseif data and data:sub(1,#prefix)==prefix then
        local pc=tonumber(data:sub(#prefix+1):match("^%d%d?$"))
        if pc then return pc_names[pc+1] end
    end
end

local function harmony_key(project,take,count)
    local saved=source_tonic(take)
    if saved then return saved end
    local r=reaper
    local grid=harmony_take(project,"15_1","N2N Rel. Bckgrd Grid")
    if grid then
        local ok,n=r.MIDI_CountEvts(grid)
        -- Each pitch class has 10 or 11 representatives in MIDI 0..127.
        if ok and (n==count or (n>=10*count and n<=11*count)) then
            local relative=harmony_events(grid,n,n~=count)
            local master=relative and harmony_events(take,count,false)
            if master then
                local function matches(shift)
                    local total=0
                    for k,pitches in pairs(relative) do
                        local target=master[k]
                        if not target then return false end
                        for pc,times in pairs(pitches) do
                            if target[(pc+shift)%12]~=times then return false end
                            total=total+times
                        end
                    end
                    return total==count
                end
                local match
                for shift=0,11 do
                    if matches(shift) then
                        if match~=nil then return nil,"Rendered key is ambiguous" end
                        match=shift
                    end
                end
                if match~=nil then return pc_names[match+1] end
            end
        end
    end
    -- Older relative projects may have no background grid. A receiver
    -- with the enabled Back2Key FX provides independent evidence of C space.
    local relative,absolute=false,false
    for i=0,r.CountTracks(project)-1 do
        local tr=r.GetTrack(project,i)
        local _,tag=r.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
        if tag:match("^16_[1-9]") or tag:match("^17_[1-9]") or tag:match("^20_[1-9]") then
            for fx=0,r.TrackFX_GetCount(tr)-1 do
                local ok,label=r.TrackFX_GetFXName(tr,fx,"")
                if ok and label:find("Back2Key_N2N",1,true) then
                    if r.TrackFX_GetEnabled(tr,fx) then relative=true else absolute=true end
                end
            end
        end
    end
    if relative and not absolute then return "C" end
    return nil,"Rendered key could not be verified; use Numbers2Notes Update"
end
function export.PublishExistingHarmony(project,cacheOnly)
    local r=reaper
    if r.EnumProjects(-1,"")~=project then return false,"Project changed" end
    local take,why=harmony_take(project,"17_0","N2N MIDI Source")
    if not take then return false,why end
    local ok,count=r.MIDI_CountEvts(take)
    -- Chord payload must not reach the adjacent scale memory block.
    if not ok or count<1 or count>24997 then return false,"Invalid harmony MIDI size" end
    local roots=0
    for i=0,count-1 do
        local valid,_,_,st,en,_,_,vel=r.MIDI_GetNote(take,i)
        if not valid or en<=st then return false,"Invalid harmony MIDI note" end
        if vel==89 then roots=roots+1 end
    end
    if roots==0 or roots>8192 then return false,"Invalid harmony root count" end
    local key,reason=harmony_key(project,take,count)
    if not key then return false,reason end
    local tonic,center=export.Analyze(take,key)
    if cacheOnly then return true,export.RenderHarmony(take,tonic,center,true) end
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    export.SendToGMEM(take,tonic,center)
    export.SendScaleToGMEM(take,tonic)
    return true
end
function export.ServiceHarmonyRequest(render_busy)
    local r=reaper
    local now=r.time_precise()
    if now-harmony_poll<.1 then return end
    harmony_poll=now
    local request=r.GetExtState(HARMONY_SEC,"request")
    if request=="" or render_busy then return end
    r.DeleteExtState(HARMONY_SEC,"request",false)
    local project=r.EnumProjects(-1,"")
    local owner,stamp=request:match("^([^\t]+)\t([^\t]+)$")
    stamp=tonumber(stamp)
    if owner~=tostring(project) or not stamp or math.abs(now-stamp)>10 then return end
    local called,ok,why=pcall(export.PublishExistingHarmony,project)
    local result=called and ok and "ok" or ("error:"..tostring(called and why or ok))
    r.SetExtState(HARMONY_SEC,"reply",request.."\t"..result,false)
end

-- 4. Shared song-form protocol. Actual quarter-note boundaries, no MIDI cue track.
-- 6000000: magic, revision (odd while writing), entry count; 6000011..6000522 instance keys.
-- 6001024: triples {start QN, end QN, drum pattern slot}. 4096 spans maximum.
local FORM_BASE, FORM_MAX = 6000000, 4096
local last_sig, last_project, last_poll = nil, nil, -math.huge
local function section_slot(name)
    local n = (name or ""):upper():match("^%s*(.-)%s*$")
    n = n:gsub("^%{(.*)%}$", "%1")
    if n == "#" or n == "COUNT IN" or n == "COUNT-IN" then return 77, false end
    if n == "D" or n == "DROP" then return 75, false end
    if n == "X" or n == "BREAKDOWN" then return 76, false end
    if n == "F" or n == "FADEOUT" then return 78, false end
    if n == "1" or n == "USER 1" then return 27, false end
    if n == "2" or n == "USER 2" then return 28, false end
    if n == "3" or n == "USER 3" then return 29, false end
    if n == "I" or n == "INTRO" then return 1, true end
    if n == "B" or n == "BRIDGE" or n == "M" or n == "MIDDLE 8" then return 17, true end
    if n=="T" or n=="TURN" or n=="TURNAROUND" then return 80,true end
    if n == "S" or n == "SOLO" then return 44, true end
    if n == "O" or n == "OUTRO" then return 71, true end
    local prefixes = {
        {{"V","VERSE"},{5,32,59}},
        {{"P","PC","PRE","PRE-CHORUS","PRE CHORUS","R","RAMP"},{9,36,63}},
        {{"C","CHORUS"},{13,40,67}},
    }
    for _, family in ipairs(prefixes) do
        for _, p in ipairs(family[1]) do
            for i=1,3 do
                if n == p..i or n == p.." "..i or (i==1 and n==p) then
                    return family[2][i], true
                end
            end
        end
    end
    return 26, false
end
export.SectionSlot = section_slot

-- Read-only sequencer guides V1. Keep display timing independent of scheduler lookahead.
do
    local r = reaper
    local BASE, EVENTS = 6020000, 6025000
    local previous = {}
    -- Code 61 has no label or chord mask. Unknown extensions must not imply major.
    local suffix = {}
    for i,name in ipairs({"","m","7","maj7","m7","dim","dim7","%7","m11","m13","m6","m9","madd2","madd4","maddb2","mb6","mmaj7","+","+7","+maj7","11","13","5","57","59","5b9","5maj7","6","7+","7aug7","7sus","7sus2","7sus24","7sus4","9","add2","add4","aug","aug7","augmaj7","b6","b9","maj7+","maj7aug","maj7sus","maj7sus2","maj7sus24","maj7sus4","sus","sus2","sus24","sus247","sus24maj7","sus27","sus2maj7","sus4","sus47","sus4maj7","sus7","susmaj7","u"}) do
        suffix[name]=i-1
    end
    local alias={["-"]="m",["-11"]="m11",["-13"]="m13",["-6"]="m6",["-7"]="m7",["-9"]="m9",["-add2"]="madd2",["-add4"]="madd4",["-addb2"]="maddb2",["-b6"]="mb6",["-j7"]="mmaj7",["-maj7"]="mmaj7",["%"]="%7",["+j7"]="+maj7",["5j7"]="5maj7",["augj7"]="augmaj7",["hdim7"]="%7",["j7"]="maj7",["j7+"]="maj7+",["j7aug"]="maj7aug",["j7sus"]="maj7sus",["j7sus2"]="maj7sus2",["j7sus24"]="maj7sus24",["j7sus4"]="maj7sus4",["mj7"]="mmaj7",["o"]="dim",["o7"]="dim7",["sus24j7"]="sus24maj7",["sus2j7"]="sus2maj7",["sus4j7"]="sus4maj7",["susj7"]="susmaj7",["z"]=""}
    local natural={0,2,4,5,7,9,11}
    local function degree(label)
        local accidental,n=label:match("^([#b]?)([1-7])$")
        if not n then return end
        local delta=accidental=="#" and 1 or accidental=="b" and -1 or 0
        return (natural[tonumber(n)]+delta)%12,tonumber(n)+7*(delta+1)
    end
    -- Read the rendered Numbers column of Harmony 0.18, independent of
    -- the visible letter view. Use its original QN, never playback lookahead.
    local function direct_chart(track)
        if r.CountTrackMediaItems(track)~=1 then return end
        local item=r.GetTrackMediaItem(track,0)
        local take=r.GetActiveTake(item)
        if not take or r.CountTakes(item)~=1 or
           r.GetMediaSourceType(r.GetMediaItemTake_Source(take),"")~="N2NRULERDEMO" or
           math.abs(r.GetMediaItemInfo_Value(item,"D_POSITION"))>1e-6 or
           math.abs(r.GetMediaItemTakeInfo_Value(take,"D_STARTOFFS"))>1e-6 or
           math.abs(r.GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")-1)>1e-6 then return end
        local ok,chunk=r.GetItemStateChunk(item,"",false)
        if not ok then return end
        local expected,rows,last=nil,0,0
        local events={}
        for line in chunk:gmatch("[^\r\n]+") do
            if not expected then
                expected=tonumber(line:match("^%s*CHART%s+(%d+)%s+1%s+1%s*$"))
                if expected and (expected<1 or expected>8192) then return end
            elseif line:match("^%s*ROW%s") then
                local hex,a,b=line:match("^%s*ROW%s+%S+%s+%S+%s+(%x+)%s+(%S+)%s+(%S+)%s*$")
                a,b=tonumber(a),tonumber(b)
                if not hex or #hex~=384 or not a or not b or a<0 or a<last-1e-7 or b<=a or b>=1.1e7 then return end
                rows,last=rows+1,b
                local label=hex:sub(1,96):gsub("..",function(h)return string.char(tonumber(h,16)) end)
                label=label:match("^[^%z]*"):gsub("♭","b"):gsub("♯","#")
                if label~="Rest" and label~="-" then
                    local root,ext,bass=label:match("^([#b]?[1-7])([^/%s]*)/?([#b]?[1-7]?)$")
                    if not root then return end
                    local pc,name=degree(root)
                    local low=degree(bass=="" and root or bass)
                    if not low then return end
                    events[#events+1]={a,b,pc,low,name,suffix[alias[ext] or ext] or 61}
                end
            end
        end
        if rows==expected then return events end
    end
    local function chart(project)
        local track,direct,duplicate
        for i=0,r.CountTracks(project)-1 do
            local t=r.GetTrack(project,i)
            local _,id=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:ID","",false)
            if select(2,r.GetSetMediaTrackInfo_String(t,"P_EXT:N2NDirectV1","",false))=="1" then
                if direct then return {} end
                direct=t
            end
            if id=="1_1" or (id=="" and select(2,r.GetTrackName(t))=="N2N Nashville # Chart") then
                if track then duplicate=true end
                track=t
            end
        end
        if direct then
            local ok,rows=pcall(direct_chart,direct)
            if ok and rows then return rows end
        end
        if duplicate then return {} end
        local events={}
        if track then
            for i=0,r.CountTrackMediaItems(track)-1 do
                local item=r.GetTrackMediaItem(track,i)
                local ok,label=r.GetSetMediaItemInfo_String(item,"P_NOTES","",false)
                if not ok or not label then
                    label=r.ULT_GetMediaItemNote and r.ULT_GetMediaItemNote(item) or ""
                end
                local root,ext,bass=label:match("^%s*([#b]?[1-7])([^/%s]*)/?([#b]?[1-7]?)%s*$")
                if root and r.GetMediaItemInfo_Value(item,"B_MUTE")==0 then
                    local start=r.GetMediaItemInfo_Value(item,"D_POSITION")
                    local finish=start+r.GetMediaItemInfo_Value(item,"D_LENGTH")
                    local pc,spelling=degree(root)
                    local low=degree(bass=="" and root or bass)
                    if finish>start and low then
                        events[#events+1]={r.TimeMap2_timeToQN(project,start),r.TimeMap2_timeToQN(project,finish),
                            pc,low,spelling,suffix[alias[ext] or ext] or 61}
                    end
                end
            end
        end
        -- Without usable number items use the unadvanced MIDI source only when its
        -- processing key is verifiable. Collapse octave copies, never repeated attacks.
        if not track or r.CountTrackMediaItems(track)==0 then
            local take=harmony_take(project,"17_0","N2N MIDI Source")
            if not take then return events end
            local ok,n=r.MIDI_CountEvts(take)
            if not ok or n<1 or n>24997 then return events end
            local tonic
            if guideSource and guideSource.project==project and guideSource.take==take and
               r.gmem_read(3000000)==1 and r.gmem_read(3000004)==guideSource.rev and
               r.gmem_read(3000002)==guideSource.tonic and r.gmem_read(3000001)==n then
                local valid,hash=r.MIDI_GetHash(take,true,"")
                if valid and hash==guideSource.hash then tonic=r.gmem_read(3000002) end
            end
            if not tonic then
                local key=harmony_key(project,take,n)
                tonic=key and note_map[key]
            end
            if not tonic then return events end
            local groups={}
            for i=0,n-1 do
                local valid,_,muted,a,b,_,p,v=r.MIDI_GetNote(take,i)
                if valid and not muted and (v==89 or v==90) then
                    local g=groups[a] or {}
                    groups[a]=g
                    g[v]=(p-tonic)%12
                    if v==89 then g.finish=b end
                end
            end
            for a,g in pairs(groups) do
                if g[89] and g.finish>a then
                    events[#events+1]={r.MIDI_GetProjQNFromPPQPos(take,a),
                        r.MIDI_GetProjQNFromPPQPos(take,g.finish),g[89],g[90] or g[89],0,0}
                end
            end
        end
        if #events>8192 then return {} end
        table.sort(events,function(a,b) return a[1]<b[1] end)
        -- A stacked item must not erase the rest of the song. Leave conflicts blank.
        local unique,i={},1
        while i<=#events do
            local event=events[i]
            local conflict=false
            i=i+1
            while i<=#events and events[i][1]==event[1] do
                for k=2,6 do
                    if events[i][k]~=event[k] then conflict=true end
                end
                i=i+1
            end
            if events[i] then event[2]=math.min(event[2],events[i][1]) end
            if not conflict then unique[#unique+1]=event end
        end
        return unique
    end
    -- Cache item reads per track. Propagate only MIDI channels which reach
    -- channel 16 of this receiver through enabled sends or folder routing.
    local function routes(project)
        local children,cache={},{}
        for i=0,r.CountTracks(project)-1 do
            local t=r.GetTrack(project,i)
            local parent=r.GetParentTrack(t)
            if parent and r.GetMediaTrackInfo_Value(t,"B_MAINSEND")>0 then
                children[parent]=children[parent] or {}
                table.insert(children[parent],t)
            end
        end
        local function messages(t)
            if cache[t] then return cache[t] end
            local out={}
            cache[t]=out
            for j=0,r.CountTrackMediaItems(t)-1 do
                local item=r.GetTrackMediaItem(t,j)
                local take=r.GetActiveTake(item)
                if take and r.TakeIsMIDI(take) and r.GetMediaItemInfo_Value(item,"B_MUTE")==0 then
                    local start=r.GetMediaItemInfo_Value(item,"D_POSITION")
                    local a=r.MIDI_GetPPQPosFromProjTime(take,start)
                    local b=r.MIDI_GetPPQPosFromProjTime(take,start+r.GetMediaItemInfo_Value(item,"D_LENGTH"))
                    local period
                    if r.GetMediaItemInfo_Value(item,"B_LOOPSRC")>0 then
                        local len,qn=r.GetMediaSourceLength(r.GetMediaItemTake_Source(take))
                        if qn and len>0 then
                            local rate=r.GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")
                            period=(r.MIDI_GetPPQPosFromProjQN(take,1)-r.MIDI_GetPPQPosFromProjQN(take,0))*len/rate
                        end
                    end
                    local function add(ppq,ch,code)
                        if period and period>0 then ppq=ppq+math.ceil((a-ppq-1e-6)/period)*period end
                        if ppq>=a-1e-6 and ppq<b-1e-6 and code<=88 then
                            out[ch+1]=out[ch+1] or {}
                            out[ch+1][code]=true
                        end
                    end
                    local ok,notes,cc=r.MIDI_CountEvts(take)
                    assert(ok)
                    for k=0,notes-1 do
                        local valid,_,muted,ppq,_,ch,pitch,vel=r.MIDI_GetNote(take,k)
                        if valid and not muted and vel>0 then add(ppq,ch,pitch) end
                    end
                    for k=0,cc-1 do
                        local valid,_,muted,ppq,msg,ch,pc=r.MIDI_GetCC(take,k)
                        if valid and not muted and msg==192 then add(ppq,ch,pc) end
                    end
                end
            end
            return out
        end
        return function(track)
            local seen,used={},{}
            local function visit(t,ch)
                if not t or r.GetMediaTrackInfo_Value(t,"B_MUTE")>0 then return end
                seen[t]=seen[t] or {}
                if seen[t][ch] then return end
                seen[t][ch]=true
                for pc in pairs(messages(t)[ch] or {}) do used[pc]=true end
                for _,child in ipairs(children[t] or {}) do visit(child,ch) end
                for i=0,r.GetTrackNumSends(t,-1)-1 do
                    local function get(field) return r.GetTrackSendInfo_Value(t,-1,i,field) end
                    local flags=get("I_MIDIFLAGS")
                    local src,dst=flags%32,math.floor(flags/32)%32
                    if get("B_MUTE")==0 and src<=16 and (dst==0 or dst==ch) then
                        local source=get("P_SRCTRACK")
                        if src~=0 then visit(source,src)
                        elseif dst==0 then visit(source,ch)
                        else for c=1,16 do visit(source,c) end end
                    end
                end
            end
            visit(track,16)
            local masks={0,0,0}
            for pc in pairs(used) do
                local n=math.floor(pc/30)+1
                masks[n]=masks[n]+2^(pc%30)
            end
            return masks
        end
    end
    local kinds={ARP=1,DRUM=2,STEP=3,CELLFX=4,SOUNDGRID=5,FX5=5,FX6=6}
    local function publish(project,inventory,keys,sig,now)
        local change=r.GetProjectStateChangeCount(project)
        local session=tonumber(r.GetExtState("N2N_CORE_DRAFT_V1","context"):match("^(%d+)/")) or 0
        local rev=r.gmem_read(BASE)
        if previous.project==project and previous.change==change and previous.sig==sig and
           previous.session==session and previous.rev==rev and rev>0 then
            r.gmem_write(BASE+1,now)
            return
        end
        local events=chart(project)
        local cues=routes(project)
        local records={}
        for _,client in ipairs(inventory) do
            local id=client.id
            local kind=kinds[client.kind]
            if kind and keys[id] then
                local m=cues(client.track)
                records[id]={keys[id],kind,client.number-1,client.fx,m[1],m[2],m[3]}
            end
        end
        assert(r.EnumProjects(-1,"")==project and change==r.GetProjectStateChangeCount(project))
        rev=math.floor(rev/2)*2+2
        local write=r.gmem_write
        write(BASE,rev-1)
        write(BASE+1,now)
        write(BASE+2,session)
        write(BASE+3,#events)
        write(BASE+4,1)
        -- Relative pitch masks by extension, in the gap following the display palette.
        -- Versioned with the same guide snapshot. Do not infer a triad from MIDI roots.
        local theory=package.loaded.numbers2notes_musictheory
        local types=theory and theory.type_table or {}
        write(6024299,rev)
        for name,code in pairs(suffix) do
            local mask=0
            for _,interval in ipairs(types[name=="" and "z" or name] or {}) do
                mask=mask | (1 << (interval%12))
            end
            write(6024300+code,mask)
        end
        for id=1,512 do
            local addr=BASE+8*id
            local record=records[id]
            if record then
                for k=1,7 do write(addr+k-1,record[k]) end
            else write(addr,0) end
        end
        for i,event in ipairs(events) do
            for k=1,6 do write(EVENTS+(i-1)*6+k-1,event[k]) end
        end
        write(BASE,rev)
        previous={project=project,change=change,sig=sig,session=session,rev=rev}
    end
    function export.invalidateGuides()
        previous={}
        last_poll=-math.huge
    end
    function export.PublishSequencerGuides(project,inventory,keys,sig,now)
        local ok,err=pcall(publish,project,inventory,keys,sig,now)
        if not ok then
            previous={}
            r.gmem_write(BASE+1,-1)
            export.GuideError=tostring(err)
        else export.GuideError=nil end
    end
end

function export.PublishSongForm(stretched_index, force, busy)
    local r = reaper
    local now = r.time_precise()
    if not force and now-last_poll < 0.25 then return end
    last_poll = now
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    export.PublishDisplayColors(r)
    local project = r.EnumProjects(-1, "")
    local regions, keys, spans, gaps, labels = {}, {}, {}, {}, {}
    local _, markers, count = r.CountProjectMarkers(project)
    for i=0, markers+count-1 do
        local _, is_region, pos, finish, name = songRegionAt(project,i)
        if is_region and finish>pos then
            regions[#regions+1] = {r.TimeMap2_timeToQN(project,pos),r.TimeMap2_timeToQN(project,finish),name or ""}
        end
    end
    table.sort(regions,function(a,b) if a[1]==b[1] then return a[2]<b[2] end return a[1]<b[1] end)
    local function add(a,b,t,merge)
        if b<=a+1e-8 then return end
        local prev=spans[#spans]
        if merge and prev and prev[3]==t and math.abs(prev[2]-a)<1e-7 then prev[2]=b
        else spans[#spans+1]={a,b,t} end
    end
    for i,region in ipairs(regions) do
        local a,b=region[1],region[2]
        if regions[i+1] then b=math.min(b,regions[i+1][1]) end
        local prior=spans[#spans]
        if prior and a>prior[2]+1e-8 then add(prior[2],a,26,false); gaps[#spans]=true end
        local before=#spans
        local slot,variants=section_slot(region[3])
        if b>a+1e-8 then
            if variants then
                -- A variation spans four real measures, including mixed meters.
                -- Probe inside both edges to tolerate QN roundoff at bar lines.
                local eps=math.min(1e-6,(b-a)/4)
                local first=r.TimeMap_QNToMeasures(project,a+eps)
                local last=r.TimeMap_QNToMeasures(project,b-eps)
                local phrases=math.max(1,math.ceil((last-first+1)/4))
                if phrases>FORM_MAX then return false,"Song form exceeds 4096 spans" end
                local left=a
                for p=0,phrases-1 do
                    local right=b
                    if p+1<phrases then
                        right=select(2,r.TimeMap_GetMeasureInfo(project,first+4*(p+1)))
                        if not right or right<=left or right>=b then return false,"Invalid measure boundary" end
                    end
                    add(left,right,slot+stretched_index(p,phrases),p>0)
                    left=right
                end
            else add(a,b,slot,false) end
        end
        for j=before+1,#spans do labels[j]=region[3] end
        if #spans>FORM_MAX then return false,"Song form exceeds 4096 spans" end
    end
    local inventory,counts=scan(project,force,true)
    if not inventory then return false,export.InventoryError end
    songView={project=project,spans=spans,gaps=gaps,labels=labels}
    export.PlaybackInventory={project=project,tracks=inventory,counts=counts}
    for _,client in ipairs(inventory) do
        local id=client.id
        if id and id>=1 and id<=512 and counts[id]==1 then
            local key=r.gmem_read(8000000+id)
            if key>0 then keys[id]=key end
        end
    end
    local sig={tostring(project)}
    for _,v in ipairs(spans) do sig[#sig+1]=string.format("%.12f:%.12f:%d",v[1],v[2],v[3]) end
    for i=1,512 do if keys[i] then sig[#sig+1]=i..":"..keys[i] end end
    sig=table.concat(sig,"|")
    if not force and not busy then export.PublishSequencerGuides(project,inventory,keys,sig,now) end
    if sig==last_sig and project==last_project and r.gmem_read(FORM_BASE)==0x4E324631 and r.gmem_read(FORM_BASE+1)==export.lastFormRevision then return true,nil,spans end
    local rev=math.floor(r.gmem_read(FORM_BASE+1)/2)*2+2
    r.gmem_write(FORM_BASE+1,rev-1)
    r.gmem_write(FORM_BASE,0x4E324631)
    r.gmem_write(FORM_BASE+2,#spans)
    for i=1,512 do r.gmem_write(FORM_BASE+10+i,keys[i] or 0) end
    for i,v in ipairs(spans) do
        local p=FORM_BASE+1024+(i-1)*3
        for j=1,3 do r.gmem_write(p+j-1,v[j]) end
    end
    r.gmem_write(FORM_BASE+1,rev)
    export.lastFormRevision=rev
    last_sig,last_project=sig,project
    return true, nil, spans
end

-- The render coroutine owns this buffer. Do not reconstruct a song from
-- shared memory, which may contain values left by a different project.
function export.RenderHarmony(take, tonic, center, cacheOnly)
    local r = reaper
    local frame, sink
    if r.N2N_CapturePlaybackV1 and r.N2N_DraftContextV1 and r.N2N_DraftContextV1() then
        local project = r.EnumProjects(-1, "")
        if r.ValidatePtr2(project, take, "MediaItem_Take*") then
            local cells = {}
            frame = {project=project, take=take, cells=cells,
                     stamp=r.GetExtState("N2N_CORE_DRAFT_V1", "context")}
            sink = setmetatable({gmem_write=function(i,x)
                if not cacheOnly then r.gmem_write(i,x) end
                if i>=3000000 and i<3200000 then cells[i]=x end
            end}, {__index=r})
        end
    end
    if cacheOnly then
        if not sink then return end
        sink.guideCacheOnly=true
        sink.gmem_attach=function()end
        sink.gmem_read=function(i)return frame.cells[i] or 0 end
    end
    export.SendToGMEM(take, tonic, center, sink)
    export.SendScaleToGMEM(take, tonic, sink)
    if not cacheOnly then source_tonic(take,tonic) end
    return frame
end

-- Compare inputs only at commit and first stopped activation. Never hash the
-- editor, session IDs, playback positions, selection or a live GMEM bank.
local function render_source(project,spans,expected)
    local r=reaper
    local hash=0xcbf29ce484222325
    local function add(value)
        assert(value~=nil)
        local s=type(value)=="number" and string.format("%.9f",value+0.0) or tostring(value)
        for i=1,#s do hash=(hash ~ s:byte(i))*0x100000001b3 end
        hash=(hash ~ 0xff)*0x100000001b3
    end
    local function midi(take)
        local ok,notes=r.MIDI_GetHash(take,true,"")
        assert(ok and notes and notes~="")
        add(notes)
        local item=r.GetMediaItemTake_Item(take)
        for _,key in ipairs({"D_POSITION","D_LENGTH","B_LOOPSRC","B_MUTE"}) do
            add(r.GetMediaItemInfo_Value(item,key))
        end
        for _,key in ipairs({"D_STARTOFFS","D_PLAYRATE","D_PITCH"}) do
            add(r.GetMediaItemTakeInfo_Value(take,key))
        end
        add(r.MIDI_GetProjQNFromPPQPos(take,0))
        add(r.MIDI_GetProjQNFromPPQPos(take,960))
    end
    local take=harmony_take(project,"17_0","N2N MIDI Source")
    if not take or (expected and take~=expected) then return end
    midi(take)
    local grid,why=harmony_take(project,"15_1","N2N Rel. Bckgrd Grid")
    if grid then midi(grid)
    elseif why and why:match("^Multiple") then return
    else add("no grid") end
    for i=0,r.CountTracks(project)-1 do
        local tr=r.GetTrack(project,i)
        local _,tag=r.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
        if tag:match("^16_[1-9]") or tag:match("^17_[1-9]") or tag:match("^20_[1-9]") then
            for fx=0,r.TrackFX_GetCount(tr)-1 do
                local ok,name=r.TrackFX_GetFXName(tr,fx,"")
                if ok and name:find("Back2Key_N2N",1,true) then
                    add(tag);add(r.TrackFX_GetEnabled(tr,fx));add(r.TrackFX_GetParam(tr,fx,0))
                end
            end
        end
    end
    local num,den,bpm=r.TimeMap_GetTimeSigAtTime(project,0)
    add(num);add(den);add(bpm)
    for i=0,r.CountTempoTimeSigMarkers(project)-1 do
        local ok,t,_,_,tempo,n,d,linear=r.GetTempoTimeSigMarker(project,i)
        assert(ok)
        add(t);add(tempo);add(n);add(d);add(linear)
    end
    local _,markers,count=r.CountProjectMarkers(project)
    for i=0,markers+count-1 do
        local ok,region,a,b,name=songRegionAt(project,i)
        assert(ok and ok~=0)
        if region then add(a);add(b);add(name) end
    end
    for _,span in ipairs(spans) do add(span[1]);add(span[2]);add(span[3]) end
    return string.format("%016X",hash)
end

function export.CapturePlayback(frame, spans, swing, groove, completedStamp, rebuilding)
    local r = reaper
    if not frame or not spans or #spans>4096 then return false end
    if completedStamp and completedStamp~=frame.stamp then return false end
    local cells = frame.cells
    local notes, scales = cells[3000001], cells[3100001]
    if cells[3000000]~=1 or cells[3100000]~=1 or not notes or notes<1 or notes>24997
        or not scales or scales<1 or scales>8192 then return false end
    local payload = {}
    local function add(x)
        payload[#payload+1] = string.format("%016X", (string.unpack(">i8",string.pack(">d",x))))
    end
    add(1); add(tonumber(swing) or 0); add(cells[3000002]); add(cells[3000003])
    add(#spans); add(notes); add(scales); add(0)
    for i=1,32 do add(groove and groove[i] or 0) end
    for _,span in ipairs(spans) do add(span[1]); add(span[2]); add(span[3]) end
    for i=1,notes*4 do add(cells[3000009+i]) end
    for i=1,scales*2 do add(cells[3100001+i]) end
    if r.EnumProjects(-1,"")~=frame.project or not r.ValidatePtr2(frame.project,frame.take,"MediaItem_Take*")
        or not r.N2N_DraftContextV1() or r.GetExtState("N2N_CORE_DRAFT_V1","context")~=frame.stamp then return false end
    local encoded=table.concat(payload)
    local suffix=""
    local accepted=false
    if r.N2N_RestoreRenderV1 then
        if rebuilding then
            r.SetExtState("N2N_CORE_PLAYBACK_V1","request",frame.stamp.."|verify|"..encoded,false)
            accepted=r.N2N_RestoreRenderV1()
        elseif completedStamp then
            local ok,signature=pcall(render_source,frame.project,spans,frame.take)
            if ok and signature then suffix="|"..signature end
        end
    end
    -- Only the explicit render coroutine can supply its original activation.
    -- MIDI reconstruction and older Hubs keep the session-only capture API.
    local submit = r.N2N_CapturePlaybackV1
    if completedStamp and completedStamp==frame.stamp and r.N2N_CommitRenderV1 then
        submit = r.N2N_CommitRenderV1
    end
    if not accepted then
        r.SetExtState("N2N_CORE_PLAYBACK_V1","request",frame.stamp.."|put|"..encoded..suffix,false)
        accepted=submit()
    end
    if accepted then
        export._playbackSessions=export._playbackSessions or {}
        export._playbackSessions[frame.project]=frame.stamp:match("^(%d+)/")
    end
    return accepted
end

-- Session-scoped, read-only reconstruction. Never read global editor fields
-- or publish the reconstructed data to the live JSFX bus.
function export.RestorePlaybackCache(spans, rendering)
    local r = reaper
    if rendering or not spans or not r.N2N_CapturePlaybackV1 or not r.N2N_DraftContextV1 then return end
    local project = r.EnumProjects(-1,"")
    if not project or r.GetPlayStateEx(project)~=0 or not r.N2N_DraftContextV1() then return end
    local stamp = r.GetExtState("N2N_CORE_DRAFT_V1","context")
    local session = stamp:match("^(%d+)/%d+$")
    if not session then return end
    local seen = export._playbackSessions
    if not seen then seen={}; export._playbackSessions=seen end
    if seen[project]==session then return end
    seen[project]=session
    if r.N2N_RestoreRenderV1 then
        -- A restarted Hub must not rebuild over an existing Core session.
        r.SetExtState("N2N_CORE_PLAYBACK_V1","request",stamp.."|current",false)
        if r.N2N_RestoreRenderV1() then return true end
        local ok,signature=pcall(render_source,project,spans)
        if ok and signature then
            r.SetExtState("N2N_CORE_PLAYBACK_V1","request",stamp.."|source|"..signature,false)
            if r.N2N_RestoreRenderV1() then return true end
        end
    end
    local ok, frame = export.PublishExistingHarmony(project,true)
    if not ok or not frame or frame.stamp~=stamp then return false end

    local swing, groove = 0, nil
    local loaded, state = pcall(require,"numbers2notes_project_state")
    if loaded and state.bind then
        local submit, draft = state.bind(r,project)
        if submit and draft then
            local value = tonumber(("\n"..draft.header):match("\n[ \t]*Swing:[ \t]*(%d+%.?%d*)"))
            if value and value>=0 and value<=100 then swing=value end
            local values={}
            for token in draft.groove:gmatch("([^,]+),") do
                local n=tonumber(token)
                if not n or n~=n or math.abs(n)==math.huge then values={};break end
                values[#values+1]=n
            end
            if #values==32 then groove=values end
        end
    end
    return export.CapturePlayback(frame,spans,swing,groove,nil,true)
end

-- 5. Pattern library mailbox, serviced only while the Numbers2Notes GUI is running.
-- Sparse note/channel/step/velocity/grid/duration tuples; never execute loaded text.
local DRUM_LIB, ARP_LIB, STEP_LIB=6200000,6400000,6800000
local function valid_number(n,a,b)
    return type(n)=="number" and n==n and n>=a and n<=b
end
-- Low three bits are the old bar count. Eight base-six digits above
-- them encode either unassigned or meters 2,3,4,6,12. Legacy counts work.
local function pattern_bars(v,lo)
    if not valid_number(v,0,13436927) or v%1~=0 or v%8<lo or v%8>4 then return false end
    local tag=v//8
    if tag==0 then return true end
    for i=1,8 do
        if tag%6==0 then return false end
        tag=tag//6
    end
    return tag==0
end
local ARP_MODES = {[0]="Chords", [1]="Split", [2]="Bass"}
-- Catalogues occupy the space after the sparse payload, inside each mailbox.
-- Each mode: revision, count, then up to 100 records of 100 bytes (length + text).
local CATALOG_OFFSET, CATALOG_STRIDE, CATALOG_MAX, RECORD_SIZE = 100000, 16384, 100, 100
local catalogues, catalog_poll = {}, -math.huge
local library_poll = -math.huge
local function pattern_path(is_arp, mode, factory, is_step)
    local p=reaper.GetResourcePath().."/Data/AHS_Music_Tech/"..(is_step and "N2NStep" or is_arp and "Arp" or "DrumArranger").."/Patterns"
    if factory then p=p.."/Factory" end
    if is_arp then p=p.."/"..(ARP_MODES[mode] or ARP_MODES[0]) end
    reaper.RecursiveCreateDirectory(p,0)
    return p
end
-- The native legacy dialog may remember an unrelated directory. Use an
-- explicit initial folder when js_ReaScriptAPI is installed.
local function browse_pattern_file(dir,title,extension)
    local r=reaper
    if r.JS_Dialog_BrowseForOpenFiles then
        local filter="N2N pattern files (*"..extension..")\0*"..extension.."\0\0"
        local result,path=r.JS_Dialog_BrowseForOpenFiles(title,dir,"",filter,false)
        if result==0 then return false,"" end
        if result<0 then error("File browser failed (code "..result..").",0) end
        if type(path)~="string" or path=="" then error("File browser returned no selected file.",0) end
        return true,path
    end
    return r.GetUserFileNameForRead(dir.."/",title,extension)
end
local function update_catalogue(LIB,is_arp,mode)
    local r=reaper
    local dir=pattern_path(is_arp,mode,true,LIB==STEP_LIB)
    local extension=LIB==STEP_LIB and ".n2steppat" or is_arp and ".n2arppat" or ".n2drumpat"
    local names={}
    -- Reset REAPER's cached directory enumeration before rescanning.
    r.EnumerateFiles(dir,-1)
    local i=0
    while true do
        local name=r.EnumerateFiles(dir,i)
        if not name then break end
        if name:sub(-#extension):lower()==extension then names[#names+1]=name end
        i=i+1
    end
    table.sort(names,function(a,b) if a:lower()==b:lower() then return a<b end return a:lower()<b:lower() end)
    while #names>CATALOG_MAX do names[#names]=nil end
    local base=LIB+CATALOG_OFFSET+mode*CATALOG_STRIDE
    local key=table.concat(names,"\0")
    local previous=catalogues[base]
    if previous and previous.key==key and r.gmem_read(base)==previous.rev then return end
    local rev=math.floor(r.gmem_read(base)/2)*2+2
    if rev<2 or rev>2000000000 then rev=2 end
    r.gmem_write(base,rev-1)
    for index,name in ipairs(names) do
        local label=name:sub(1,-#extension-1):gsub("[%c|]"," ")
        if #label>=RECORD_SIZE then
            local pos=100
            while pos>1 and (label:byte(pos) or 0)>=128 and (label:byte(pos) or 0)<192 do pos=pos-1 end
            label=label:sub(1,pos-1)
        end
        local addr=base+2+(index-1)*RECORD_SIZE
        r.gmem_write(addr,#label)
        for j=1,#label do r.gmem_write(addr+j,label:byte(j)) end
    end
    r.gmem_write(base+1,#names)
    catalogues[base]={key=key,rev=rev,names=names,dir=dir}
    r.gmem_write(base,rev)
end
local function service_pattern_library(LIB,is_arp)
    local r=reaper
    local kind=LIB==STEP_LIB and "Step" or is_arp and "arp" or "drum"
    local extension=LIB==STEP_LIB and ".n2steppat" or is_arp and ".n2arppat" or ".n2drumpat"
    local signature=LIB==STEP_LIB and "N2N_STEP_PATTERN 1" or is_arp and "N2N_ARP_PATTERN 1" or "N2N_DRUM_PATTERN 1"
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    r.gmem_write(LIB+8,r.time_precise())
    local op=r.gmem_read(LIB)
    if op==8 or op==9 or op==10 then
        r.gmem_write(LIB,0)
        if op==8 then r.MB("The selected pattern needs additional MIDI note/channel rows, but there are not enough unused rows available. The destination pattern and existing drum map were not changed.",kind.." Pattern Library",0)
        elseif op==9 then r.MB("Pattern loaded, but some notes did not match the current drum map.",kind.." Pattern Library",0)
        else r.MB("The destination section is no longer valid. No pattern was loaded.",kind.." Pattern Library",0) end
        return
    end
    if op==3 then
        local invalid=r.gmem_read(8000000+math.floor(r.gmem_read(LIB+1)))~=r.gmem_read(LIB+12)
        if invalid or r.time_precise()-r.gmem_read(LIB+11)>5 then
            r.gmem_write(LIB,0)
            r.MB(invalid and "The target instance changed before the pattern could be loaded." or "The pattern file was read, but the target FX did not acknowledge the load. Check that FX processing is enabled while stopped and the track is not bypassed or offline.",kind.." Pattern Library",0)
        end
        return
    end
    if op~=1 and op~=2 and op~=4 and op~=6 and op~=7 then return end
    local id=math.floor(r.gmem_read(LIB+1))
    if id<1 or id>512 or r.gmem_read(8000000+id)~=r.gmem_read(LIB+12) then
        r.gmem_write(LIB,0)
        r.MB("The target FX is not registered. Check that it is online and processing.",kind.." Pattern Library",0)
        return
    end
    r.gmem_write(LIB,5)
    local ok,err=pcall(function()
        local mode=is_arp and math.floor(r.gmem_read(LIB+13)) or 0
        if not ARP_MODES[mode] then error("Invalid Arp mode") end
        local factory=op==4 or op==6 or op==7
        local dir=pattern_path(is_arp,mode,factory,LIB==STEP_LIB)
        if op==1 or op==4 then
            local accepted,name=r.GetUserInputs((op==4 and "Export factory " or "Save ")..kind.." pattern"..(is_arp and " ("..ARP_MODES[mode]..")" or ""),1,"Pattern name:", "My Pattern")
            if not accepted then r.gmem_write(LIB,0); return end
            name=name:match("^%s*(.-)%s*$")
            if name=="" or name:find("[/\\:*?\"<>|%c]") or name=="." or name==".." then error("Invalid pattern name") end
            local path=dir.."/"..name..extension
            local old=io.open(path,"rb")
            if old then old:close(); if r.MB("Replace the existing pattern?","Save Pattern",4)~=6 then r.gmem_write(LIB,0); return end end
            local file,why=io.open(path,"wb")
            if not file then error(why or "Cannot save pattern") end
            file:write(signature,"\n")
            local header={}
            for i=3,7 do header[#header+1]=r.gmem_read(LIB+i) end
            header[1]=header[1]%16777216
            header[#header+1]=r.gmem_read(LIB+10)
            local n=math.max(0,math.min(16384,math.floor(r.gmem_read(LIB+9))))
            header[#header+1]=n
            file:write(table.concat(header," "),"\n")
            for i=0,n-1 do
                local row={}
                for j=0,5 do row[#row+1]=r.gmem_read(LIB+16+i*6+j) end
                file:write(table.concat(row," "),"\n")
            end
            local closed,why=file:close(); if not closed then error(why or "Could not finish writing") end
            r.gmem_write(LIB,0)
            if op==4 then update_catalogue(LIB,is_arp,mode) end
        else
            local path
            if op==6 then
                local base=LIB+CATALOG_OFFSET+mode*CATALOG_STRIDE
                local cat=catalogues[base]
                local index=math.floor(r.gmem_read(LIB+14))
                if not cat or cat.rev~=r.gmem_read(LIB+15) or not cat.names[index] then
                    error("Factory catalogue changed. Please reopen LIBRARY.")
                end
                path=cat.dir.."/"..cat.names[index]
            else
                local accepted
                accepted,path=browse_pattern_file(dir,"Load "..kind.." pattern"..(is_arp and " ("..ARP_MODES[mode]..")" or ""),extension)
                if not accepted then r.gmem_write(LIB,0); return end
            end
            local file,why=io.open(path,"rb"); if not file then error(why or "Cannot open pattern") end
            local data=file:read(2097153); file:close()
            if not data or #data>2097152 then error("Pattern file is too large") end
            local lines={}
            for line in data:gmatch("[^\r\n]+") do lines[#lines+1]=line end
            if lines[1]~=signature then error("Unrecognized pattern format") end
            local function fields(line,n)
                local out={}
                for v in (line or ""):gmatch("%S+") do
                    local x=tonumber(v); if not x or x~=x or math.abs(x)==math.huge then error("Invalid pattern number") end
                    out[#out+1]=x
                end
                if #out~=n then error("Invalid pattern record") end
                return out
            end
            local h=fields(lines[2],7)
            if h[1]>=8 and r.gmem_read(LIB+3)<16777216 then error("Update this sequencer before loading a meter-aware library file.") end
            local n=h[7]
            if not(pattern_bars(h[1],1) and ({[8]=true,[12]=true,[16]=true,[24]=true,[32]=true})[h[2]]
                and valid_number(h[3],0,25) and valid_number(h[4],0,100) and (h[5]==0 or h[5]==1)
                and (h[6]==0 or h[6]==2) and valid_number(n,0,16384) and n%1==0 and #lines==n+2) then error("Invalid pattern header") end
            local rows={}
            for i=1,n do
                local v=fields(lines[i+2],6)
                if not(valid_number(v[1],0,127) and v[1]%1==0 and valid_number(v[2],1,16) and v[2]%1==0
                    and valid_number(v[3],0,127) and v[3]%1==0 and valid_number(v[4],0,127)
                    and valid_number(v[5],0,127) and valid_number(v[6],0,128)) then error("Invalid pattern step") end
                rows[i]=v
            end
            for i=1,5 do r.gmem_write(LIB+2+i,h[i]) end
            r.gmem_write(LIB+10,h[6]); r.gmem_write(LIB+9,n)
            for i,v in ipairs(rows) do for j=1,6 do r.gmem_write(LIB+16+(i-1)*6+j-1,v[j]) end end
            r.gmem_write(LIB+11,r.time_precise())
            r.gmem_write(LIB,3)
        end
    end)
    if not ok then r.gmem_write(LIB,0); r.MB(tostring(err),kind.." Pattern Library",0) end
end


function export.ServicePatternLibrary()
    if export.BackupRunning then return end
    local r=reaper
    local now=r.time_precise()
    if now-library_poll<.1 then return end
    library_poll=now
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    if now-catalog_poll>=2 and (r.GetPlayState()&5)==0 then
        catalog_poll=now
        -- Directory access failures must not interfere with song-form publishing.
        pcall(update_catalogue,DRUM_LIB,false,0)
        pcall(update_catalogue,STEP_LIB,false,0)
        for mode=0,2 do pcall(update_catalogue,ARP_LIB,true,mode) end
    end
    service_pattern_library(DRUM_LIB,false)
    service_pattern_library(STEP_LIB,false)
    service_pattern_library(ARP_LIB,true)
end

-- 6. Shared track inventory and compact management panel.
local INFO_BASE, REG_BASE, INV_BASE, EDIT_BASE = 8200000, 8000000, 7500000, 8300000
local tracks, duplicate, last_project_tracks = {}, {}, nil
local show_other_mixer_tracks = reaper.GetExtState("Numbers2Notes","TracksShowOtherMixerTracks") ~= "0"
local identity_last_poll = -math.huge
local identity_generation=nil
local fx_hover, hover_until, hover_pos, id_popup, id_popup_open, id_suggestion
local function kind_of(track,fx)
    local ok, name = reaper.TrackFX_GetFXName(track,fx,"")
    if reaper.TrackFX_GetNamedConfigParm then
        local got, ident = reaper.TrackFX_GetNamedConfigParm(track,fx,"fx_ident")
        if got and ident and ident~="" then name=(name or "").." "..ident end
    end
    if not ok or not name then return end
    local lower=name:lower()
    if lower:find("n2n step",1,true) then return "STEP" end
    if lower:find("n2n drum arranger",1,true) or lower:find("n2n rhythm",1,true) then return "DRUM" end
    if lower:find("n2n arp",1,true) then return "ARP" end
end
local function is_topline(tr,name)
    if name=="__N2N_Topline_Hidden" or name=="__N2N_Melody_Engine_Hidden" then return false end
    local _,tag=reaper.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:TOPLINE","",false)
    local _,recipe=reaper.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
    return tag=="1" or (recipe or ""):match("^41_")~=nil
        or (name or ""):lower():find("n2n topline",1,true)~=nil
end
local function is_sustained(tr,name)
    local _,recipe=reaper.GetSetMediaTrackInfo_String(tr,"P_EXT:N2N:ID","",false)
    if recipe=="16_2" or recipe=="17_2" or recipe=="20_2" then return true end
    local lower=(name or ""):lower()
    return lower:find("^n2n%s+sust%.?%s+chord")~=nil or lower:find("^n2n%s+sust%.?%s+bass")~=nil
end
-- Reference scanner for N2N_Registry_V2_Test.lua only. Never a runtime fallback.
local function scan_lua(project)
    local result, counts={},{}
    for i=0,reaper.CountTracks(project)-1 do
        local tr=reaper.GetTrack(project,i)
        local _,name=reaper.GetTrackName(tr)
        local native=reaper.GetTrackColor(tr)
        local red,green,blue=.5,.5,.5
        if native and native~=0 then
            local rr,gg,bb=reaper.ColorFromNative(native)
            red,green,blue=rr/255,gg/255,bb/255
        end
        local before=#result
        if is_topline(tr,name) then
            result[#result+1]={track=tr,guid=reaper.GetTrackGUID(tr),name=name,number=i+1,kind="Topline",r=red,g=green,b=blue}
        elseif is_sustained(tr,name) then
            result[#result+1]={track=tr,guid=reaper.GetTrackGUID(tr),name=name,number=i+1,kind="Sustained",r=red,g=green,b=blue}
        end
        for fx=0,reaper.TrackFX_GetCount(tr)-1 do
            local kind=kind_of(tr,fx)
            if kind then
                local raw=reaper.TrackFX_GetNumParams(tr,fx)>4 and reaper.TrackFX_GetParam(tr,fx,4) or -1
                local id=type(raw)=="number" and raw==raw and math.abs(raw)<=1000000 and math.floor(raw+.5) or -1
                local guid=reaper.TrackFX_GetFXGUID(tr,fx)
                result[#result+1]={track=tr,fx=fx,guid=guid,name=name,number=i+1,kind=kind,id=id,r=red,g=green,b=blue}
                counts[id]=(counts[id] or 0)+1
            end
        end
        if #result==before and reaper.GetMediaTrackInfo_Value(tr,"B_SHOWINMIXER")>0 then
            result[#result+1]={track=tr,guid=reaper.GetTrackGUID(tr),name=name,number=i+1,kind="Other",r=red,g=green,b=blue}
        end
    end
    return result,counts
end

-- Core supplies numbered tracks. The hub adds Master sequencers,
-- presentation and musical roles. Unknown clients reserve slots but do
-- not receive sequencer commands or transfers.
local native_cache={}
local refresh={nextTry=0}
local view={song=true,page=1}

local function invalidate_inventory()
    native_cache={}
end
do
    local section="N2N_CORE_REGISTRY_V2"
    local kinds={arp="ARP",drum="DRUM",["drum-arranger"]="DRUM",rhythm="DRUM",step="STEP"}
    local function get(k) return reaper.GetExtState(section,k) end
    local function has(caps,key) return (","..caps..","):find(","..key..",",1,true) end
    local function descriptor(s)
        return #s<=64 and s:match("^[a-z0-9_.%-]+$")
    end
    -- Registry V2 enumerates ordinary tracks only. Mirror Core's slider 5
    -- protocol for normal Master inserts. Never enumerate monitoring FX.
    local function master_key(tr,fx)
        local r=reaper
        if r.TrackFX_GetNumParams(tr,fx)<5 then return end
        local ok,param=r.TrackFX_GetParamName(tr,fx,4,"")
        if not ok then return end
        param=param:lower():gsub("^%-","")
        if param~="instance id" and param:sub(1,6)~="n2n/1/" then return end
        local got,file=r.TrackFX_GetNamedConfigParm(tr,fx,"fx_ident")
        file=got and file:lower() or ""
        local _,display=r.TrackFX_GetFXName(tr,fx,"")
        display=(display or ""):lower()
        if not file:find(".jsfx",1,true) and not display:match("^js:") then return end
        if param=="instance id" then
            local name=file~="" and file:match("[^/\\]+$") or display:match("^js:%s*(.*)")
            if not name then return end
            name=name:gsub("%.jsfx$","")
            local key=name:match("^n2n%s+(.+)$")
            if key then return (key:gsub("%s+","-")) end
            return
        end
        local key,build,caps=param:match("^n2n/1/([^/]+)/([^/]+)/(.+)$")
        if not key or not descriptor(key) or not descriptor(build) or #caps>96 then return end
        for cap in (caps..","):gmatch("([^,]*),") do if not descriptor(cap) then return end end
        return key
    end
    local function decode(p,gen,rev)
        local r=reaper
        local raw=get("snapshot")
        local token,activation,generation,change,body=raw:match("^V2\t(%d+)\t(%d+)\t(%d+)\t(%-?%d+)\n(.*)END\n$")
        if not token or token=="0" or generation~=gen or tonumber(change)~=rev
            or (body~="" and (body:sub(-1)~="\n" or body:sub(1,1)=="\n" or body:find("\n\n",1,true))) then return end
        local result,counts,components,seen,inserts={},{},{},{},{}
        local t,n=nil,0
        local function add(kind,guid,fx,id)
            result[#result+1]={track=t.track,number=n,name=t.name,r=t.r,g=t.g,b=t.b,
                kind=kind,guid=guid,fx=fx,id=id}
        end
        local function finish()
            if t and #result==t.before and r.GetMediaTrackInfo_Value(t.track,"B_SHOWINMIXER")>0 then
                add("Other",t.guid)
            end
        end
        for line in body:gmatch("[^\n]+") do
            if line:sub(1,2)=="T\t" then
                finish()
                local index,guid=line:match("^T\t(%d+)\t([^\t]+)$")
                n=n+1
                if tonumber(index)~=n or seen[guid:upper()] then return end
                local tr=r.GetTrack(p,n-1)
                local actual=tr and r.GetTrackGUID(tr)
                if not actual or actual:upper()~=guid:upper() then return end
                seen[guid:upper()]=true
                local _,name=r.GetTrackName(tr)
                local color=r.GetTrackColor(tr)
                t={track=tr,guid=actual,name=name,before=#result,r=.5,g=.5,b=.5,last=-1}
                if color and color~=0 then
                    local a,b,c=r.ColorFromNative(color)
                    t.r,t.g,t.b=a/255,b/255,c/255
                end
                if is_topline(tr,name) then add("Topline",actual)
                elseif is_sustained(tr,name) then add("Sustained",actual) end
            else
                local index,fx,guid,id,key,build,caps=line:match(
                    "^F\t(%d+)\t(%d+)\t([^\t]+)\t(%-?%d+)\t([^\t]+)\t([^\t]+)\t([^\t]+)$")
                fx,id=tonumber(fx),tonumber(id)
                if not t or tonumber(index)~=n or not fx or fx<=t.last or fx>=r.TrackFX_GetCount(t.track)
                    or not id or seen[guid:upper()] or not descriptor(key) or not descriptor(build)
                    or #caps>101 or not (caps..","):match("^slot,") then return end
                for cap in (caps..","):gmatch("([^,]*),") do if not descriptor(cap) then return end end
                local actual=r.TrackFX_GetFXGUID(t.track,fx)
                if not actual or actual:upper()~=guid:upper() then return end
                seen[guid:upper()]=true
                t.last=fx
                local kind=kinds[key]
                if kind and kind_of(t.track,fx)~=kind then return end
                components[#components+1]={number=n,track=t.track,fx=fx,guid=actual,id=id,
                    key=key,build=build,capabilities=caps,kind=kind}
                counts[id]=(counts[id] or 0)+1
                if kind then add(kind,actual,fx,id)
                elseif insertKinds[key] then
                    -- Keep inserts out of the instrument mixer and Arp/Drum/Step
                    -- bank transfers, even when hosted on the same track.
                    inserts[#inserts+1]={number=n,track=t.track,fx=fx,guid=actual,id=id,
                        kind=insertKinds[key],insert=true,name=t.name,r=t.r,g=t.g,b=t.b}
                end
            end
        end
        finish()
        if n~=r.CountTracks(p) then return end
        -- Number 0 yields JSFX host index -1 in both guide and transport
        -- records. Keep Master out of the Tracks panel and instrument actions.
        local master=r.GetMasterTrack and r.GetMasterTrack(p)
        local masterCount=master and r.TrackFX_GetCount(master) or 0
        for fx=0,masterCount-1 do
            local key=master_key(master,fx)
            local kind=kinds[key] or insertKinds[key]
            if kind then
                local guid=r.TrackFX_GetFXGUID(master,fx)
                local raw=r.TrackFX_GetParam(master,fx,4)
                local id=type(raw)=="number" and math.abs(raw)<=1000000 and math.floor(raw+.5) or -1
                if guid and guid~="" and id>=1 and id<=512 then
                    counts[id]=(counts[id] or 0)+1
                    if not seen[guid:upper()] then
                        seen[guid:upper()]=true
                        local entry={number=0,track=master,fx=fx,guid=guid,id=id,key=key,
                            kind=kind,insert=true,master=true,name="Master",r=.5,g=.5,b=.5}
                        components[#components+1]=entry
                        inserts[#inserts+1]=entry
                    end
                end
            end
        end
        local runtime=result
        if #inserts>0 then
            runtime={}
            for _,v in ipairs(result) do runtime[#runtime+1]=v end
            for _,v in ipairs(inserts) do runtime[#runtime+1]=v end
        end
        return {project=p,generation=gen,revision=rev,session=token,activation=activation,runtime=runtime,
            tracks=result,counts=counts,components=components,size=n,master=master,masterCount=masterCount}
    end
    local function matches(c)
        local r=reaper
        if r.CountTracks(c.project)~=c.size then return false end
        local master=r.GetMasterTrack and r.GetMasterTrack(c.project)
        if master~=c.master or (master and r.TrackFX_GetCount(master)~=c.masterCount) then return false end
        for _,v in ipairs(c.components) do
            local track=master
            if not v.master then track=r.GetTrack(c.project,v.number-1) end
            if track~=v.track or v.fx>=r.TrackFX_GetCount(v.track)
                or r.TrackFX_GetFXGUID(v.track,v.fx)~=v.guid then return false end
            local raw=r.TrackFX_GetNumParams(v.track,v.fx)>4 and r.TrackFX_GetParam(v.track,v.fx,4) or -1
            local slot=type(raw)=="number" and math.abs(raw)<=1000000 and math.floor(raw+.5) or -1
            if slot~=v.id then return false end
        end
        return true
    end
    local function read(p,force)
        local r=reaper
        if not p or p~=r.EnumProjects(-1,"") or not r.N2N_RegistryV2 or not r.N2N_RefreshRegistryNow then return end
        if force and not r.N2N_RefreshRegistryNow() then return end
        if not r.N2N_RegistryV2() or p~=r.EnumProjects(-1,"") then return end
        local caps=get("capabilities")
        if not has(caps,"inventory-v2") or not has(caps,"component-slot-v1") then return end
        local gen,rev=get("generation"),r.GetProjectStateChangeCount(p)
        local c=native_cache
        if force or c.project~=p or c.generation~=gen or c.revision~=rev then c=decode(p,gen,rev) end
        if not c or not matches(c) or p~=r.EnumProjects(-1,"")
            or rev~=r.GetProjectStateChangeCount(p) or gen~=get("generation") then return end
        return c
    end
    scan=function(p,force,includeInserts)
        local c=read(p,force)
        if not c and not force and p and p==reaper.EnumProjects(-1,"") then
            -- Core skips automatic scans while playing. Only retry a stale
            -- snapshot with Tracks visible, never force a scan while recording.
            local now=reaper.time_precise()
            local transport=reaper.GetPlayStateEx(p)
            if (transport&5)==0 or ((transport&4)==0 and now<(refresh.visible or 0) and now>=refresh.nextTry) then
                refresh.nextTry=now+1
                c=read(p,true)
            end
        end
        if not c then
            invalidate_inventory()
            export.PlaybackInventory=nil
            tracks,duplicate,identity_generation={},{},nil
            export.InventoryError="Waiting for Core"
            return
        end
        native_cache=c
        export.InventoryError=nil
        return includeInserts and c.runtime or c.tracks,c.counts,c.generation,c.runtime
    end
    function export.CheckInventory(project)
        return scan(project,false)~=nil
    end
end
local function locate(t)
    local project=reaper.EnumProjects(-1,"")
    if not t or not reaper.ValidatePtr2(project,t.track,"MediaTrack*") then return end
    for fx=0,reaper.TrackFX_GetCount(t.track)-1 do
        if reaper.TrackFX_GetFXGUID(t.track,fx)==t.guid then
            local value=reaper.TrackFX_GetNumParams(t.track,fx)>4 and reaper.TrackFX_GetParam(t.track,fx,4) or -1
            local id=type(value)=="number" and math.abs(value)<=1000000 and math.floor(value+.5) or -1
            if id==t.id then return fx end
            return
        end
    end
end
-- UI requests from the arranger: per-instance key, command, timestamp, payload.
-- 1 instrument, 2 hub, 3 mixer, 4 section playback (tab*3 + pre-roll bars), 5 stop, 6 pause, 7 panic, 8 go to section bar (tab*3).
local HUB_UI_BASE=8320000
local pending_arranger_play
local arranger_ui_poll=-math.huge
-- Negative payload is a failure acknowledgement, consumed by the requesting FX.
local function arranger_play_failed(id,key,stamp,payload)
    local r=reaper
    local base=HUB_UI_BASE+4+(id-1)*4
    if r.gmem_read(base)==key and r.gmem_read(base+1)==0
        and r.gmem_read(base+2)==stamp and r.gmem_read(base+3)==payload then
        r.gmem_write(base+3,-payload)
    end
end
local function service_pending_arranger_play(project,now)
    local p=pending_arranger_play
    if not p then return end
    local r=reaper
    if p.project~=project or r.gmem_read(REG_BASE+p.id)~=p.key then
        pending_arranger_play=nil
        return
    end
    if now>=p.deadline then
        pending_arranger_play=nil
        arranger_play_failed(p.id,p.key,p.stamp,p.payload)
        return
    end
    -- A separate defer iteration, a short settle interval and confirmed stop
    -- prevent a seek during playback and give REAPER time to flush old notes.
    if (r.GetPlayStateEx(project)&4)~=0 then
        pending_arranger_play=nil
        arranger_play_failed(p.id,p.key,p.stamp,p.payload)
        return
    end
    if now<p.ready or r.GetPlayStateEx(project)~=0 then return end
    pending_arranger_play=nil
    r.SetEditCurPos2(project,p.target,true,false)
    r.Main_OnCommand(1007,0)
end
local function arranger_launch(project,id,key,stamp,payload,target)
    local r=reaper
    if (r.GetPlayStateEx(project)&4)~=0 then return end
    pending_arranger_play=nil
    if r.GetPlayStateEx(project)~=0 then
        r.Main_OnCommand(1016,0)
        local now=r.time_precise()
        pending_arranger_play={project=project,id=id,key=key,stamp=stamp,payload=payload,
            target=target,ready=now+0.05,deadline=now+2}
    else
        r.SetEditCurPos2(project,target,true,false)
        r.Main_OnCommand(1007,0)
    end
end
-- Commands 9..11 use the visible absolute quarter-note position, including
-- fractional attacks and repeat passes. Count back real project measures.
local function arranger_position(project,id,key,stamp,q,pre)
    local r=reaper
    if not (q>=0 and q<1.1e7) or (r.GetPlayStateEx(project)&4)~=0 then return end
    local bar=r.TimeMap_QNToMeasures(project,q+1e-7)
    if not bar or bar<0 then return end
    local target
    if pre>0 then target=r.TimeMap_GetMeasureInfo(project,math.max(0,bar-pre))
    else target=r.TimeMap2_QNToTime(project,q) end
    if target and target>=0 then arranger_launch(project,id,key,stamp,q,target) end
end
local function play_arranger_section(project, id, key, stamp, payload, stretched_index, seek_only)
    local r=reaper
    -- Old clients send an integer. Song buttons include a one-based measure
    -- in the fractional bits, preserving the tab and preroll in the integer.
    local code=math.floor(payload)
    local requested=(payload-code)*16384
    if type(stretched_index)~="function" or requested%1~=0 or requested>8192 or code<3 or (code>=237 and code<240) or code>251 then return end
    if (r.GetPlayStateEx(project)&4)~=0 then arranger_play_failed(id,key,stamp,payload); return end
    if seek_only and r.GetPlayStateEx(project)~=0 then arranger_play_failed(id,key,stamp,payload); return end
    local tab,preroll=math.floor(code/3),code%3
    -- Rebuild from the active project's rendered regions before resolving the request.
    local published,_,spans=export.PublishSongForm(stretched_index,true)
    if not published or r.gmem_read(FORM_BASE+10+id)~=key then
        arranger_play_failed(id,key,stamp,payload)
        return
    end
    local pos=(r.GetPlayStateEx(project)&1)~=0 and r.GetPlayPositionEx(project) or r.GetCursorPositionEx(project)
    local q=r.TimeMap2_timeToQN(project,pos)
    local first,upcoming,current
    -- Look up the same four-measure spans that drive the editor and audio.
    -- A forced refresh may have changed the form owner since the last GUI tick.
    if export.arrangerMeterMap then spans=export.arrangerMeterMap(spans,true) end
    local requestedQN
    if requested>0 then
        requestedQN=select(2,r.TimeMap_GetMeasureInfo(project,requested-1))
        if not requestedQN then arranger_play_failed(id,key,stamp,payload);return end
    end
    for _,span in ipairs(spans) do
        local a,b,t=span[1],span[2],span[3]
        if t==tab and (not requestedQN or math.abs(a-requestedQN)<1e-5) then
            first=first or a
            if q>=a-1e-8 and q<b-1e-8 then current=a;break end
            if a>=q-1e-8 and not upcoming then upcoming=a end
        end
    end
    local start=current or upcoming or first
    if not start then
        arranger_play_failed(id,key,stamp,payload)
        return
    end
    local target=r.TimeMap2_QNToTime(project,start)
    -- Read the native downbeat in seconds, avoiding round trips at tempo changes.
    local measure=requested>0 and requested-1 or r.TimeMap_QNToMeasures(project,start+1e-6)
    local downbeat,qn=r.TimeMap_GetMeasureInfo(project,measure)
    if downbeat and qn and math.abs(qn-start)<1e-5 then target=downbeat end
    if preroll>0 then
        target=r.TimeMap_GetMeasureInfo(project,math.max(0,measure-preroll))
    end
    target=math.max(0,target)
    if seek_only then
        if r.GetPlayStateEx(project)~=0 then arranger_play_failed(id,key,stamp,payload); return end
        pending_arranger_play=nil
        r.SetEditCurPos2(project,target,true,false)
        return
    end
    arranger_launch(project,id,key,stamp,payload,target)
end
-- One owner in Core. Bridge only live UI requests to final source meters.
do
    local seq,base=8330000,800000
    local boostKinds={ARP=1,DRUM=2,STEP=3,SOUNDGRID=5}
    local last,slot,sourceGuid,sourceProject,searchUntil
    local previous={}
    local observed={}
    -- Track a moving audio heartbeat even when the audio and UI clocks differ.
    local function live(a,nonce,stamp,now)
        if stamp<=0 then return false end
        if math.abs(now-stamp)<.05 or (now>=stamp and now-stamp<.35) then return true end
        local last=observed[a]
        if not last or last.nonce~=nonce then
            observed[a]={nonce=nonce,stamp=stamp}
        elseif stamp~=last.stamp then
            last.stamp,last.at=stamp,now
        end
        return last and last.nonce==nonce and last.at and now>=last.at and now-last.at<.15
    end
    local function sender(r,p,now,ticket)
        local read=r.gmem_read
        if ticket~=last then
            last,slot,sourceGuid,sourceProject=ticket,nil,nil,p
            searchUntil=now+.25
        end
        -- The sender reserves a ticket before it publishes the slot.
        if not slot and ticket>0 and p==sourceProject and now<=searchUntil then
            for i=1,512 do
                if read(seq+1+(i-1)*8)==ticket then slot=i;break end
            end
        end
        if not slot or p~=sourceProject then return end
        local a=seq+1+(slot-1)*8
        local box=4300000+32*slot
        local key,kind,session,binding=read(a+1),read(a+2),read(a+3),read(a+4)
        local age=now-read(a+6)
        if read(a)~=ticket or age<0 or age>=.5 or read(a+7)~=1 or key<=0 or session<=0 or binding<=0
            or read(8000000+slot)~=key or read(box)~=binding or read(box+1)~=key or read(box+3)~=kind
            or read(box+5)~=binding or read(box+6)~=session or read(4000002)<=0 or math.abs(now-read(4000002))>=2
            or not r.GetTouchedOrFocusedFX then return end
        local list,counts=scan(p,false,true)
        if not list or counts[slot]~=1 then return end
        local ok,tr,item,_,fx,flag=r.GetTouchedOrFocusedFX(1)
        if not ok or item~=-1 or (flag&1)~=0 or tr~=read(box+2) or fx~=read(box+7) then return end
        for _,t in ipairs(list) do
            if not t.master and t.id==slot and boostKinds[t.kind]==kind and t.number==tr+1 and t.fx==fx
                and (not sourceGuid or sourceGuid==t.guid) and locate(t)==fx
                and r.TrackFX_GetEnabled(t.track,fx) and not r.TrackFX_GetOffline(t.track,fx)
                and read(seq)==ticket and read(a)==ticket then
                sourceGuid=t.guid
                return t.track
            end
        end
    end
    local function source(r,t)
        local v=r.GetMediaTrackInfo_Value
        if v(t,"I_FOLDERDEPTH")>0 or v(t,"I_FXEN")==0 or v(t,"I_NCHAN")~=2 or v(t,"B_MAINSEND")==0
            or r.GetTrackNumSends(t,1)>0 then return false end
        for i=0,r.GetTrackNumSends(t,-1)-1 do
            if r.GetTrackSendInfo_Value(t,-1,i,"I_SRCCHAN")~=-1 then return false end
        end
        for i=0,r.GetTrackNumSends(t,0)-1 do
            if r.GetTrackSendInfo_Value(t,0,i,"I_SRCCHAN")~=-1 and r.GetTrackSendInfo_Value(t,0,i,"I_SENDMODE")==1 then return false end
        end
        return true
    end
    local function meters(r,p,now,owner)
        local read,write=r.gmem_read,r.gmem_write
        local nextSet={}
        local active,final,grants=0,0,0
        local strong=false
        if owner and r.ValidatePtr2(p,owner,"MediaTrack*") and source(r,owner) then
            -- Only the current output may request stronger attenuation.
            local age=now-read(839001)
            strong=read(839001)>0 and age>=0 and age<.35 and read(839000)>0
                and read(839000)==r.GetMediaTrackInfo_Value(owner,"IP_TRACKNUMBER")
            for i=0,math.min(4096,r.CountTracks(p))-1 do
                local t=r.GetTrack(p,i)
                local a=base+i*8
                local fx=r.TrackFX_GetCount(t)-1
                local nonce,stamp=read(a),read(a+2)
                local fresh=t~=owner and nonce>0 and live(a,nonce,stamp,now)
                if fresh then active=active+1 end
                if fresh and fx>=0 and read(a+1)==fx then final=final+1 end
                if fresh and fx>=0 and read(a+1)==fx
                    and source(r,t) and r.TrackFX_GetEnabled(t,fx) and not r.TrackFX_GetOffline(t,fx) then
                    local ok,id=r.TrackFX_GetNamedConfigParm(t,fx,"fx_ident")
                    local meter=ok and ("/"..id:gsub("\\","/"):lower()):match("/n2n mix meter%.jsfx$")
                    if not meter then
                        -- Some installations report a different JSFX identifier.
                        -- Require the builder's exact FX GUID plus a live meter lease.
                        local _,tag=r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N_MIX_FX","",false)
                        meter=tag and tag~="" and tag==r.TrackFX_GetFXGUID(t,fx)
                    end
                    if meter and nonce==read(a) then
                        nextSet[a]=nonce
                        grants=grants+1
                        -- Echo the meter clock, so the JSFX timeout uses its own time base.
                        write(a+4,math.abs(now-stamp)<.05 and math.max(now,stamp) or stamp)
                    end
                end
            end
        elseif owner then r.N2N_ClearBoost() end
        for a in pairs(previous) do if not nextSet[a] then write(a+3,0) end end
        for a,nonce in pairs(nextSet) do
            write(a+7,strong and 15 or 9)
            write(a+3,nonce)
        end
        previous=nextSet
        write(839003,active)
        write(839004,final)
        write(839005,grants)
        write(839006,owner and r.GetMediaTrackInfo_Value(owner,"IP_TRACKNUMBER") or 0)
        write(839002,now)
    end
    -- Called only by the manual owner when the hub heartbeat is missing.
    -- This must never claim a sequencer ticket or touch the saved mix.
    function export.ManualBoost(r,p,now,track)
        if r.N2N_NativeBoostV1 and r.N2N_NativeBoostV1() then return end
        if not track or r.EnumProjects(-1,"")~=p or r.N2N_GetBoostedTrack()~=track then return end
        if r.gmem_read(0)~=0 or (r.GetPlayStateEx(p)&4)~=0 or r.EnumProjects(0x40000000,"") then
            r.N2N_ClearBoost()
            meters(r,p,now,nil)
            return
        end
        local owner=r.N2N_BoostPulseV1(track,0)
        if owner==track then meters(r,p,now,track) end
    end
    local function tick(r,p,now)
        local ticket=r.gmem_read(seq)
        local t=sender(r,p,now,ticket)
        r.gmem_attach("N2N_Mix_Analysis_v1")
        -- Core accepts each new ticket once. Hold it until its slot exists.
        local owner=r.N2N_BoostPulseV1(t,slot and ticket or 0)
        if r.gmem_read(0)~=0 or (r.GetPlayStateEx(p)&4)~=0 or r.EnumProjects(0x40000000,"") then
            r.N2N_ClearBoost()
            owner=nil
        end
        meters(r,p,now,owner)
        r.gmem_write(839007,now) -- hub only, never refreshed by manual fallback
    end
    function export.ServiceBoost(r,p,now)
        if r.N2N_NativeBoostV1 and r.N2N_NativeBoostV1() then return end
        if not r.N2N_BoostPulseV1 then return end
        local ok,err=pcall(tick,r,p,now)
        r.gmem_attach("N2N_Ecosystem_RSKennedy")
        if not ok then r.N2N_ClearBoost();export.BoostError=tostring(err) end
    end
end

-- Topline needs only the audition service, without the hub or its GUI dependencies.
if ...=="N2N_MANUAL_BOOST_ONLY" then return export.ManualBoost end

function export.ServiceArrangerUIRequests(stretched_index,panic)
    local r=reaper
    local project=r.EnumProjects(-1,"")
    local now=r.time_precise()
    if now-arranger_ui_poll<.03 then return false,false end
    arranger_ui_poll=now
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    export.ServiceBoost(r,project,now)
    r.gmem_write(HUB_UI_BASE,now)
    local raise,mix=false,false
    for id=1,512 do
        local base=HUB_UI_BASE+4+(id-1)*4
        local cmd=r.gmem_read(base+1)
        if cmd~=0 then
            local key,stamp,payload=r.gmem_read(base),r.gmem_read(base+2),r.gmem_read(base+3)
            r.gmem_write(base+1,0)
            if (cmd==1 or cmd==2 or cmd==3 or cmd==4 or cmd==5 or cmd==6 or cmd==7 or cmd==8 or cmd==9 or cmd==10 or cmd==11) and key>0 and key==r.gmem_read(REG_BASE+id) and math.abs(now-stamp)<2 then
                local inventory,counts=scan(project,true,true)
                if inventory and counts[id]==1 then
                    for _,t in ipairs(inventory) do
                        if t.id==id and not (cmd==1 and t.insert) and locate(t) then
                            if cmd==2 then raise=true
                            elseif cmd==3 then mix=true
                            elseif cmd>=9 then arranger_position(project,id,key,stamp,payload,cmd-9)
                            elseif cmd==4 then play_arranger_section(project,id,key,stamp,payload,stretched_index)
                            elseif cmd==8 then play_arranger_section(project,id,key,stamp,payload,stretched_index,true)
                            elseif cmd==7 then
                                if type(panic)=="function" then panic(false) end
                            elseif cmd==5 then
                                pending_arranger_play=nil
                                if (r.GetPlayStateEx(project)&4)==0 then
                                    r.Main_OnCommand(1016,0)
                                    if type(panic)=="function" then panic(true) end
                                end
                            elseif cmd==6 then
                                pending_arranger_play=nil
                                local state=r.GetPlayStateEx(project)
                                -- Pause is not a toggle: never resume an already paused transport.
                                if (state&1)~=0 and (state&2)==0 then r.OnPauseButtonEx(project) end
                            else
                                local tr=t.track
                                local fx=r.TrackFX_GetInstrument(tr)
                                if fx<0 then
                                    -- Some N2N recipes put the arranger on a MIDI-only track.
                                    -- Follow only an unambiguous direct MIDI send.
                                    local dest,ambiguous
                                    for i=0,r.GetTrackNumSends(tr,0)-1 do
                                        if r.GetTrackSendInfo_Value(tr,0,i,"B_MUTE")==0 and (math.floor(r.GetTrackSendInfo_Value(tr,0,i,"I_MIDIFLAGS"))&31)~=31 then
                                            local d=r.GetTrackSendInfo_Value(tr,0,i,"P_DESTTRACK")
                                            if d and r.ValidatePtr2(project,d,"MediaTrack*") and r.TrackFX_GetInstrument(d)>=0 then
                                                if dest and dest~=d then ambiguous=true end
                                                dest=d
                                            end
                                        end
                                    end
                                    if dest and not ambiguous then tr=dest;fx=r.TrackFX_GetInstrument(tr) end
                                end
                                if fx>=0 then
                                    r.TrackFX_Show(tr,fx,3)
                                    local hwnd=r.TrackFX_GetFloatingWindow(tr,fx)
                                    if hwnd then
                                        if r.JS_Window_SetZOrder then r.JS_Window_SetZOrder(hwnd,"TOP") end
                                        if r.JS_Window_SetForeground then r.JS_Window_SetForeground(hwnd) end
                                        if r.JS_Window_SetFocus then r.JS_Window_SetFocus(hwnd) end
                                    end
                                else r.MB("No unique instrument found for "..t.name..".","Numbers2Notes",0) end
                            end
                            break
                        end
                    end
                end
            end
        end
    end
    service_pending_arranger_play(project,now)
    return raise,mix
end
-- Track claims only while observed on real, running track FX. The active
-- inventory is evidence of presence, never sufficient evidence of absence.
local maintain_claims,protected_slots
do
    local r=reaper
    local watched, released, last, last_report={},0,0,nil
    local section="N2N_SLOT_WATCH"
    local function report(text)
        if text~=last_report then
            r.SetExtState(section,"status",text,false)
            last_report=text
        end
    end
    local function protect_chain(obj,api,first,count,protected,guids,depth)
        if depth>32 or count<0 then return false end
        local named=r[api.."GetNamedConfigParm"]
        for fx=first,first+count-1 do
            local guid=r[api.."GetFXGUID"](obj,fx)
            if not guid or guid=="" then return false end
            guids[guid]=true
            local container,n=named(obj,fx,"container_count")
            if container then
                n=tonumber(n)
                if not n or n<0 or n>65536 then return false end
                for j=0,n-1 do
                    local ok,index=named(obj,fx,"container_item."..j)
                    if not ok or not tonumber(index) or not protect_chain(obj,api,tonumber(index),1,protected,guids,depth+1) then return false end
                end
            end
            -- Count even offline, bypassed, renamed and unrecognized clients.
            local ok,file=named(obj,fx,"fx_ident")
            local _,label=r[api.."GetFXName"](obj,fx,"")
            local identity=((ok and file or "").." "..(label or "")):lower()
            local candidate=identity:find("n2n arp",1,true) or identity:find("n2n step",1,true)
                or identity:find("n2n drum arranger",1,true) or identity:find("n2n rhythm",1,true)
            if r[api.."GetNumParams"](obj,fx)>4 then
                local _,name=r[api.."GetParamName"](obj,fx,4,"")
                name=(name or ""):lower():gsub("^%-","")
                if candidate or name=="instance id" or name:match("^n2n/") then
                    local v=r[api.."GetParam"](obj,fx,4)
                    if not v or v~=v then return false end
                    protected[math.floor(v+.5)]=true
                end
            end
        end
        return true
    end

    -- Expensive paths (other tabs, takes, containers) only when a previously
    -- live claim may retire or a new slot is requested. An incomplete walk postpones cleanup.
    local function census()
        local protected,guids={},{}
        for tab=0,1024 do
            local project=r.EnumProjects(tab,"")
            if not project then
                if tab>0 then return protected,guids end
                return
            end
            if r.GetPlayStateEx(project)~=0 then return end
            local revision=r.GetProjectStateChangeCount(project)
            for i=-1,r.CountTracks(project)-1 do
                local tr
                if i==-1 then tr=r.GetMasterTrack(project) else tr=r.GetTrack(project,i) end
                if not tr or not protect_chain(tr,"TrackFX_",0,r.TrackFX_GetCount(tr),protected,guids,0)
                    or not protect_chain(tr,"TrackFX_",0x1000000,r.TrackFX_GetRecCount(tr),protected,guids,0) then return end
            end
            for i=0,r.CountMediaItems(project)-1 do
                local item=r.GetMediaItem(project,i)
                if not item then return end
                for j=0,r.CountTakes(item)-1 do
                    local take=r.GetTake(item,j)
                    if take and not protect_chain(take,"TakeFX_",0,r.TakeFX_GetCount(take),protected,guids,0) then return end
                end
            end
            if revision~=r.GetProjectStateChangeCount(project) then return end
        end
    end

    protected_slots=census
    local function unchanged(id,w)
        return r.gmem_read(REG_BASE+id)==w.key and r.gmem_read(w.addr)==w.key
            and r.gmem_read(w.addr+1)==w.beat
    end
    local function retire(id,w)
        if not unchanged(id,w) then return end
        local z=id-1
        -- Invalidate the previous lock/play cache, one-shot cue, type and
        -- occupancy before making this slot available. Never touch patterns.
        r.gmem_write(7000000+16*z,0)
        r.gmem_write(7100500+z,0)
        r.gmem_write(8100000+z,0)
        for i=0,3 do r.gmem_write(INV_BASE+4*z+i,0) end
        if unchanged(id,w) then
            r.gmem_write(REG_BASE+id,0)
            released,last=released+1,id
            watched[id]=nil
        end
    end
    local function update(now,inventory,counts,project)
        local due,pending={},0
        -- An owner in another open tab is expected to vanish from this
        -- inventory. Don't schedule repeated deep scans for ordinary switches.
        local inactive={}
        for tab=0,1024 do
            local p=r.EnumProjects(tab,"")
            if not p then break end
            if p~=project then inactive[p]=true end
        end
        for _,t in ipairs(inventory) do
            local id=t.id
            if id and id>=1 and id<=512 and counts[id]==1 and t.guid and t.guid~="" then
                local addr=(t.kind=="ARP" and 6700000 or 6600000)+32+4*(id-1)
                local key,beat=r.gmem_read(REG_BASE+id),r.gmem_read(addr+1)
                if key>0 and r.gmem_read(addr)==key and beat>0 and math.abs(now-beat)<2 then
                    watched[id]={addr=addr,key=key,beat=beat,guid=t.guid,project=project}
                end
            end
        end
        for id,w in pairs(watched) do
            if counts[id] then
                if counts[id]~=1 then watched[id]=nil else w.missing=nil end
            elseif r.gmem_read(REG_BASE+id)~=w.key or r.gmem_read(w.addr)~=w.key then
                watched[id]=nil
            elseif inactive[w.project] then
                w.missing=nil
            else
                local beat=r.gmem_read(w.addr+1)
                if not w.missing or beat~=w.beat then
                    w.missing,w.beat,w.retry=now,beat,now+3
                end
                pending=pending+1
                if now>=w.retry and now-beat>=3 then
                    due[id]=w
                    w.retry=now+10
                end
            end
        end
        -- Numbers2Notes owns the global render_co while rebuilding the song.
        if next(due) and not render_co and not r.EnumProjects(0x40000000,"") and not (transfer_busy and transfer_busy())
            and not (r.GetCurrentProjectInLoadSave and r.GetCurrentProjectInLoadSave()) then
            local protected,guids=census()
            if protected then
                for id,w in pairs(due) do
                    if not protected[id] and not guids[w.guid] and r.gmem_read(w.addr+2)==0 then
                        retire(id,w)
                        if not watched[id] then pending=pending-1 end
                    end
                end
            end
        end
        report(("released %d, last ID %s, pending %d"):format(released,last>0 and last or "-",pending))
    end
    maintain_claims=function(now,inventory,counts,project)
        if not r.SetExtState or not r.GetMasterTrack or not r.TrackFX_GetRecCount then return end
        local ok=pcall(update,now,inventory,counts,project)
        if not ok then report("cleanup deferred (incomplete host scan)") end
    end
end


function export.PublishTrackIdentity(force)
    local r=reaper
    local now=r.time_precise()
    local project=r.EnumProjects(-1,"")
    if not force and project==last_project_tracks then
        if now-identity_last_poll<.35 then return end
        if (r.GetPlayStateEx(project)&5)~=0 and now>=(refresh.visible or 0) then return end
    end
    local project_changed=project~=last_project_tracks
    identity_last_poll,last_project_tracks=now,project
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    local inventory,counts,generation,runtime=scan(project,force)
    if not inventory then return end
    if project and r.GetPlayStateEx(project)==0 then maintain_claims(now,inventory,counts,project) end
    -- Revisions can change names, colors or mixer visibility without
    -- changing the registry generation.
    if not force and not project_changed and generation and generation==identity_generation and refresh.snapshot==inventory then return end
    refresh.snapshot=inventory
    tracks,duplicate,identity_generation=inventory,counts,generation
    local slots={}
    for _,t in ipairs(runtime) do
        if t.id and t.id>=1 and t.id<=512 and duplicate[t.id]==1 then slots[t.id]=t end
    end
    -- Clear stale identities on the first scan and on project/track changes.
    for id=1,512 do
        local t=slots[id]
        local values=t and {t.number,t.r,t.g,t.b} or {0,0,0,0}
        local base=INFO_BASE+(id-1)*4
        for j=1,4 do
            if r.gmem_read(base+j-1)~=values[j] then r.gmem_write(base+j-1,values[j]) end
        end
    end
end
local groups={
    {{1,4,"I",0,0,0,11},{5,4,"V",0,0,0,36},{9,4,"P",0,0,0,48},{13,4,"C",0,0,0,60},{80,4,"T",0,0,0,15},{27,1,"U1",0,0,0,27},{75,1,"D",0,0,0,84},{77,1,"#",0,0,0,86}},
    {{26,1,"Def",0,0,0,25},{32,4,"V",0,0,0,40},{36,4,"P",0,0,0,52},{40,4,"C",0,0,0,64},{17,4,"B",0,0,0,72},{28,1,"U2",0,0,0,28},{76,1,"X",0,0,0,85}},
    {{44,4,"S",0,0,0,76},{59,4,"V",0,0,0,44},{63,4,"P",0,0,0,56},{67,4,"C",0,0,0,68},{71,4,"O",0,0,0,80},{29,1,"U3",0,0,0,29},{78,1,"F",0,0,0,87}}
}
local names={{"Intro","Verse 1","Pre-Chorus 1","Chorus 1","Turn","User 1","Drop","Count-In"},{"Default","Verse 2","Pre-Chorus 2","Chorus 2","Bridge","User 2","Breakdown"},{"Solo","Verse 3","Pre-Chorus 3","Chorus 3","Outro","User 3","Fadeout"}}
-- The empty slot matches its region. Populated patterns keep the bright treatment.
do
    local sections=require("numbers2notes_colors").sections
    for row,list in ipairs(groups) do
        for col,g in ipairs(list) do
            local name=names[row][col]
            local rgb=sections[name] or sections[name:gsub(" %d+$","")]
            for i=1,3 do g[3+i]=rgb[i]/102 end
        end
    end
end
-- Display palette V1 between the last guide owner (6024102) and events (6025000).
-- 1..12 are Harmony ink colors. 16+slot is the normal region fill, in 0xRRGGBB.
do
    local base,magic=6024200,0x4E324331
    local palette=require("numbers2notes_colors")
    local data={}
    for i,key in ipairs({"1","b2","2","b3","3","4","b5","5","b6","6","b7","7"}) do
        data[i]=palette.harmony.ink[key] or palette.reference[key]
    end
    local guides=palette.guides or {}
    data[13],data[14]=guides.diatonic or 375,guides.chromatic or 575
    for _,list in ipairs(groups) do
        for _,g in ipairs(list) do
            local packed=0
            for channel=4,6 do packed=(packed<<8)|math.floor(g[channel]*102+.5) end
            for v=0,g[2]-1 do data[16+g[1]+v]=packed end
        end
    end
    local sent=false
    function export.PublishDisplayColors(r)
        if sent and r.gmem_read(base)==magic then return end
        r.gmem_write(base,0)
        for offset,rgb in pairs(data) do r.gmem_write(base+offset,rgb) end
        r.gmem_write(base,magic)
        sent=true
    end
end
local function color(r,g,b,a)
    return reaper.ImGui_ColorConvertDouble4ToU32(r,g,b,a or 1)
end
local function open_fx(track,fx)
    if fx and fx>=0 then reaper.TrackFX_Show(track,fx,3) end
end
local function find_free_id()
    -- Slot assignment also needs a safety veto from inactive projects,
    -- containers, record chains and take FX outside Core's active inventory.
    local project=reaper.EnumProjects(-1,"")
    local _,counts=scan(project,true)
    if not counts then return end
    local ok,used=pcall(protected_slots)
    if not ok or not used or project~=reaper.EnumProjects(-1,"") then return end
    for id in pairs(counts) do used[id]=true end
    reaper.gmem_attach("N2N_Ecosystem_RSKennedy")
    for id=1,512 do
        if not used[id] and reaper.gmem_read(REG_BASE+id)==0 then return id end
    end
end
local function find_script(wanted, exact_filename)
    local r=reaper
    local function search(dir,depth)
        if depth>7 then return end
        local i=0
        while true do
            local file=r.EnumerateFiles(dir,i)
            if not file then break end
            local name=file:lower():gsub("[%s_%-]","")
            if exact_filename then
                if file:lower()==exact_filename:lower() then return dir.."/"..file end
            elseif name==wanted..".lua" or name==wanted then return dir.."/"..file end
            i=i+1
        end
        i=0
        while true do
            local sub=r.EnumerateSubdirectories(dir,i)
            if not sub then break end
            local found=search(dir.."/"..sub,depth+1)
            if found then return found end
            i=i+1
        end
    end
    return search(r.GetResourcePath().."/Scripts",0)
end
-- Shared launcher for the chart, mixer and standalone Topline editor.
-- ReaImGui scripts use their own focus mailbox, avoiding a JS extension
-- dependency for those windows. Topline's native gfx window uses JS focus.
function export.OpenEditor(wanted,title)
    local r=reaper
    local sec="N2N_EDITOR_WINDOWS"
    local heartbeat=tonumber(r.GetExtState(sec,wanted..":heartbeat"))
    if heartbeat and math.abs(r.time_precise()-heartbeat)<3 then
        r.SetExtState(sec,wanted..":focus",tostring(r.time_precise()),false)
        return
    end
    if wanted=="n2ntopline" then
        local top="N2N_TOPLINE_HUB"
        local hb=tonumber(r.GetExtState(top,"heartbeat"))
        if hb and math.abs(r.time_precise()-hb)<3 then
            r.SetExtState(top,"focus",tostring(r.time_precise()),false)
            if r.JS_Window_Find and r.JS_Window_SetFocus then
                local hwnd=r.JS_Window_Find(title,true)
                if hwnd then r.JS_Window_SetFocus(hwnd) end
            end
            return
        end
    end
    if r.JS_Window_Find and r.JS_Window_SetFocus then
        local hwnd=r.JS_Window_Find(title,true)
        if hwnd then r.JS_Window_SetFocus(hwnd);return end
    end
    local path
    if wanted=="n2ntopline" or wanted=="n2nmix" then
        local source=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/")
        local parent=source:match("^(.*)/Notes2Numbers/[^/]+$")
        if parent then
            local candidate=parent.."/"..title..".lua"
            local file=io.open(candidate,"rb")
            if file then file:close();path=candidate end
        end
    end
    path=path or find_script(wanted)
    if not path then r.MB("Install "..title..".lua first.","Numbers2Notes",0);return end
    local cmd=r.AddRemoveReaScript(true,0,path,true)
    if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
    else r.MB("Could not launch "..title..".","Numbers2Notes",0) end
end
local function launch_cue()
    local r=reaper
    local source=debug.getinfo(1,"S").source:gsub("^@",""):gsub("\\","/")
    local parent=source:match("^(.*)/Notes2Numbers/[^/]+$")
    local path=parent and (parent.."/N2N Cue.lua")
    local file=path and io.open(path,"rb")
    if file then file:close() else path=find_script("n2ncue","N2N Cue.lua") end
    if not path then
        local accepted
        accepted,path=r.GetUserFileNameForRead(r.GetResourcePath().."/Scripts/","Locate installed N2N Cue script",".lua")
        if not accepted then return end
        if not path or path:match("([^/\\]+)$")~="N2N Cue.lua" then
            r.MB("Please select the renamed N2N Cue.lua script, not the old N2NCue.lua.","N2N Tracks",0)
            return
        end
    end
    local cmd=r.AddRemoveReaScript(true,0,path,true)
    if cmd and cmd>0 then r.Main_OnCommand(cmd,0) else r.MB("Could not launch N2N Cue.","N2N Tracks",0) end
end
-- Topline is region based, rather than a library of repeating A-D patterns.
local function valid_topline(t)
    return reaper.ValidatePtr2(reaper.EnumProjects(-1,""),t.track,"MediaTrack*")
        and reaper.GetTrackGUID(t.track)==t.guid
end
local function launch_topline(t,region)
    local r=reaper
    if not valid_topline(t) then return end
    local project=r.EnumProjects(-1,"")
    local sec="N2N_TOPLINE_HUB"
    local owner=r.GetExtState(sec,"owner")
    local heartbeat=tonumber(r.GetExtState(sec,"heartbeat"))
    local running=owner~="" and heartbeat and math.abs(r.time_precise()-heartbeat)<2
    if running and owner:match("^[^\t]+")~=tostring(project) then
        -- The existing editor exits on a project-tab change. Retry after
        -- its heartbeat clears rather than asking the user to close it.
        local deadline=r.time_precise()+3
        local function retry()
            if r.EnumProjects(-1,"")~=project or not valid_topline(t) then return end
            local current=r.GetExtState(sec,"owner")
            local hb=tonumber(r.GetExtState(sec,"heartbeat"))
            if current=="" or not hb or math.abs(r.time_precise()-hb)>=2 or current:match("^[^\t]+")==tostring(project) then
                launch_topline(t,region)
            elseif r.time_precise()<deadline then r.defer(retry)
            else r.MB("Topline is still running in another project. Switch to that project to close it.","N2N Topline",0) end
        end
        r.defer(retry)
        return
    end
    local path
    if not running then
        -- A title match is not evidence of a running editor: REAPER may
        -- return a hidden/stale HWND or a same-named window. Only a fresh
        -- owner heartbeat is authoritative for the launch protocol.
        r.DeleteExtState(sec,"owner",false)
        r.DeleteExtState(sec,"heartbeat",false)
        r.DeleteExtState(sec,"focus",false)
        -- Prefer the script beside this package before searching other scripts.
        local source=debug.getinfo(1,"S").source:sub(2)
        local dir=source:match("^(.*[/\\])")
        local sibling=dir and dir.."../N2N Topline.lua"
        if sibling then local file=io.open(sibling,"rb"); if file then file:close(); path=sibling end end
        path=path or find_script("n2ntopline")
        if not path then
            r.MB("Install N2N Topline.lua first.","N2N Tracks",0)
            return
        end
    end
    r.GetSetMediaTrackInfo_String(t.track,"P_EXT:N2N:TOPLINE","1",true)
    r.SetExtState(sec,"request",table.concat({tostring(project),t.guid,tostring(region or -1),tostring(r.time_precise())},"\t"),false)
    if not running then
        local cmd=r.AddRemoveReaScript(true,0,path,true)
        if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
        else r.DeleteExtState(sec,"request",false); r.MB("Could not launch N2N Topline.","N2N Tracks",0) end
    else
        r.SetExtState(sec,"focus",tostring(r.time_precise()),false)
    end
end
-- Stage 1 extension reuses the existing safe Topline request protocol.
function export.OpenToplineTrackByGUID(guid)
    local project=reaper.EnumProjects(-1,"")
    for i=0,reaper.CountTracks(project)-1 do
        local track=reaper.GetTrack(project,i)
        local _,name=reaper.GetTrackName(track)
        if reaper.GetTrackGUID(track)==guid and is_topline(track,name) then
            launch_topline({track=track,guid=guid},-1)
            return true
        end
    end
    return false
end
local function topline_regions()
    local r=reaper
    local list,i={},0
    while true do
        local ok,is_region,pos,ending,name,id,native=songRegionAt(0,i)
        if ok==0 then break end
        if is_region and ending>pos then
            local rr,gg,bb=.45,.52,.62
            if native and native~=0 then local a,b,c=r.ColorFromNative(native); rr,gg,bb=a/255,b/255,c/255 end
            list[#list+1]={pos=pos,ending=ending,id=id,name=name~="" and name or "Region "..id,r=rr,g=gg,b=bb}
        end
        i=i+1
    end
    table.sort(list,function(a,b) return a.pos==b.pos and a.id<b.id or a.pos<b.pos end)
    return list
end
local function playback_glow(ctx,x,y,w,h)
    local r=reaper
    local dl=r.ImGui_GetWindowDrawList(ctx)
    r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,0xFFFF4055,2,0,4)
    r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,0xFFFF40AA,2,0,2)
    r.ImGui_DrawList_AddRect(dl,x+1,y+1,x+w-1,y+h-1,0xFFFFA0FF,2,0,1)
end
local function topline_grid(ctx,t,regions,width,scale,gap)
    local r=reaper
    local x=r.ImGui_GetCursorPosX(ctx)
    local w=math.floor((width-6*gap)/7*.8)
    local countw=math.min(w,math.max(12,r.ImGui_CalcTextSize(ctx,"#")+8))
    local used=0
    local h=math.floor(math.floor(10*scale+.5)*.75+.5)
    if #regions==0 then
        r.ImGui_TextDisabled(ctx,"No song regions. Render the song form first.")
        return
    end
    local play_pos=(r.GetPlayState()&5)~=0 and r.GetPlayPosition() or nil
    for i,sec in ipairs(regions) do
        local normalized=sec.name:lower():gsub("[%s%-_]","")
        local countin=normalized=="countin" or normalized=="countoff" or normalized=="#"
        local bw=countin and countw or w
        if used>0 and used+gap+bw<=width then
            r.ImGui_SameLine(ctx); used=used+gap+bw
        else
            r.ImGui_SetCursorPosX(ctx,x); used=bw
        end
        local label=countin and "#" or sec.name
        while not countin and #label>0 and r.ImGui_CalcTextSize(ctx,label)>bw-4 do
            local p=utf8.offset(label,-1); label=label:sub(1,(p or #label)-1)
        end
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),color(sec.r,sec.g,sec.b))
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),color(math.min(1,sec.r+.12),math.min(1,sec.g+.12),math.min(1,sec.b+.12)))
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),color(sec.r*.85,sec.g*.85,sec.b*.85))
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),(sec.r*.299+sec.g*.587+sec.b*.114)>.55 and 0x101010FF or 0xFFFFFFFF)
        -- A visible # followed by ## becomes ### in ImGui, hiding the label.
        -- Scope the ID separately and pass the visible label unchanged.
        r.ImGui_PushID(ctx,sec.id)
        local bx,by=r.ImGui_GetCursorScreenPos(ctx)
        if r.ImGui_Button(ctx,label,bw,h) then launch_topline(t,sec.id) end
        if play_pos and play_pos>=sec.pos and play_pos<sec.ending then playback_glow(ctx,bx,by,bw,h) end
        r.ImGui_PopID(ctx)
        r.ImGui_PopStyleColor(ctx,4)
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,sec.name.."\nOpen this region in N2N Topline") end
    end
end
-- Fixed Tracks-tab scale. Ignore obsolete saved zoom preferences.
local TRACK_SCALE_DEFAULT=175
local track_fonts, track_small_fonts = {}, {}
-- Header rectangle widths in unscaled pixels, in display order.
-- The five footer fields show/edit their actual scaled pixel widths.
-- User-approved widths at 170%; normalize to the zoom reference.
local header_defaults={278/1.7,91/1.7,91/1.7,44/1.7,44/1.7}
local HEADER_WIDTH_KEY="TracksHeaderWidthV2"
local header_widths={}
for i,default in ipairs(header_defaults) do
    header_widths[i]=math.max(10,math.min(500,tonumber(reaper.GetExtState("Numbers2Notes",HEADER_WIDTH_KEY..i)) or default))
end
function export.InitTrackFonts(ctx, family, normal_size, small_size)
    track_fonts, track_small_fonts = {}, {}
    local cache = {}
    local function font_at(size)
        size=math.max(7,math.floor(size+.5))
        if not cache[size] then
            cache[size]=reaper.ImGui_CreateFont(family,size)
            reaper.ImGui_Attach(ctx,cache[size])
        end
        return cache[size]
    end
    local percent=TRACK_SCALE_DEFAULT
    local text_scale=.85+(percent-100)*.002
    track_fonts[percent]=font_at(normal_size*text_scale)
    track_small_fonts[percent]=font_at(math.min(12,small_size*(1+(percent-100)*.003)))
end
-- Preserve original region names and skip synthetic gaps when the meter
-- publisher repositions A/B/C/D boundaries in a mixed-meter project.
function export.SetTrackSongSpans(project,mapped)
    if not mapped or songView.project~=project or songView.spans==mapped then return end
    local old=songView
    local i=1
    local labels,gaps={},{}
    for j,span in ipairs(mapped) do
        while old.spans[i] and old.spans[i][2]<=span[1]+1e-7 do i=i+1 end
        labels[j]=old.labels[i] or "MAIN"
        gaps[j]=old.gaps[i]
    end
    songView={project=project,spans=mapped,gaps=gaps,labels=labels}
end
local function prepareSong(r)
    local p=r.EnumProjects(-1,"")
    local q=(r.GetPlayState()&5)~=0 and r.TimeMap2_timeToQN(p,r.GetPlayPosition())
    if view.project~=p then view.page,view.lastLive,view.project=1,nil,p end
    local list,live={}
    if songView.project==p then
        for i,span in ipairs(songView.spans) do
            if not songView.gaps[i] then
                list[#list+1]={tab=span[3],name=songView.labels[i]}
                if q and q>=span[1] and q<span[2] then live=#list end
            end
        end
    end
    view.pages=math.max(1,math.ceil(#list/24))
    if live and live~=view.lastLive then view.page=(live-1)//24+1 end
    view.list,view.live,view.lastLive=list,live,live
    view.page=math.min(view.page,view.pages)
end
local function songGrid(ctx,t,x,y,w,height,gap,known,bits,mx,my)
    local r=reaper
    local dl=r.ImGui_GetWindowDrawList(ctx)
    local list=view.list
    if #list==0 then
        r.ImGui_DrawList_AddText(dl,x,y+3,0xAAAAAAFF,"No song sections. Render the chart or choose Sections.")
        return
    end
    local start=(view.page-1)*24
    local count=math.min(24,#list-start)
    local rows=math.ceil(count/12)
    local cols=math.ceil(count/rows)
    local h=math.floor((height+gap)/rows)-gap
    for i=0,count-1 do
        local index=start+i+1
        local slot=list[index].tab
        local col=i%cols
        local left=x+math.floor(col*(w+gap)/cols)
        local right=x+math.floor((col+1)*(w+gap)/cols)-gap
        local top=y+(i//cols)*(h+gap)
        for row,gs in ipairs(groups) do
            for gi,g in ipairs(gs) do
                local v=slot-g[1]
                if v>=0 and v<g[2] then
                    local bit=(t.kind=="ARP" and g[1] or g[7])+v
                    local filled=known and ((bits[bit//32] or 0)&(1<<(bit%32)))~=0
                    local shade=filled and 1 or .4
                    local key=g[3]
                    if gi>=2 and gi<=4 then key=key..row end
                    if slot==26 then key=list[index].name~="" and list[index].name or "MAIN" end
                    local label=key..(g[2]==4 and " "..string.char(65+v) or "")
                    local tw,th=r.ImGui_CalcTextSize(ctx,label)
                    if tw>right-left-2 then label=slot==26 and "MAIN" or label:gsub(" ","");tw,th=r.ImGui_CalcTextSize(ctx,label) end
                    r.ImGui_DrawList_AddRectFilled(dl,left,top,right,top+h,color(g[4]*shade,g[5]*shade,g[6]*shade))
                    local ink=(g[4]*.299+g[5]*.587+g[6]*.114)*shade>.57 and 0x101010FF or 0xFFFFFFFF
                    if tw<=right-left then r.ImGui_DrawList_AddText(dl,math.floor((left+right-tw)/2),math.floor(top+(h-th)/2),ink,label) end
                    if index==view.live then playback_glow(ctx,left,top,right-left,h) end
                    if mx>=left and mx<right and my>=top and my<top+h then
                        view.hover={tab=slot,label=(slot==26 and list[index].name or names[row][gi])..(g[2]==4 and " "..string.char(65+v) or ""),populated=filled}
                    end
                end
            end
        end
    end
end
local function pattern_grid(ctx,t,width,scale,gap)
    local r=reaper
    local dl=r.ImGui_GetWindowDrawList(ctx)
    local x,y=r.ImGui_GetCursorScreenPos(ctx)
    -- Seven section groups separated by the same gap as the header.
    -- The final two single-button groups each get half a full group.
    local groupw=(width-6*gap)/6
    local lastw=groupw/2
    local h=math.floor(math.floor(10*scale+.5)*.75+.5)
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    local known=t.id>=1 and t.id<=512 and duplicate[t.id]==1 and r.gmem_read(REG_BASE+t.id)>0 and r.TrackFX_GetEnabled(t.track,t.fx) and not r.TrackFX_GetOffline(t.track,t.fx)
    local bits={}
    if known then for i=0,3 do bits[i]=math.floor(r.gmem_read(INV_BASE+(t.id-1)*4+i)) end end
    local mx,my=r.ImGui_GetMousePos(ctx)
    local hovered
    local grid_height=3*h+2*gap
    if view.song then
        local rows=math.max(1,math.ceil(math.min(24,#view.list-(view.page-1)*24)/12))
        grid_height=rows*h+(rows-1)*gap
        view.hover=nil
        songGrid(ctx,t,x,y,width,grid_height,gap,known,bits,mx,my)
        hovered=view.hover
    else
    -- Read the shared requested song-form location for every track, even
    -- when its pattern is empty or inherited. Attach explicitly because other
    -- UI services may have changed the Lua script's current GMEM namespace.
    local active_tab
    if (r.GetPlayState()&5)~=0 then
        r.gmem_attach("N2N_Ecosystem_RSKennedy")
        local rev=r.gmem_read(FORM_BASE+1)
        if r.gmem_read(FORM_BASE)==0x4E324631 and rev%2==0 then
            local q=r.TimeMap2_timeToQN(0,r.GetPlayPosition())
            local n=math.min(FORM_MAX,math.max(0,math.floor(r.gmem_read(FORM_BASE+2))))
            for i=0,n-1 do
                local p=FORM_BASE+1024+i*3
                if q>=r.gmem_read(p) and q<r.gmem_read(p+1) then active_tab=r.gmem_read(p+2);break end
            end
            if r.gmem_read(FORM_BASE+1)~=rev then active_tab=nil end
        end
    end
    for row,gs in ipairs(groups) do
        for gi,g in ipairs(gs) do
            local gx=x+(gi<=5 and (gi-1)*(groupw+gap) or 5*(groupw+gap)+(gi-6)*(lastw+gap))
            local gw=gi<=5 and groupw or lastw
            local col=(groupw+gap)/5
            if gi==8 then gx,gw=x,col-gap
            elseif gi==1 then gx,gw=x+col,groupw-col*(row==2 and 2 or 1) end
            local first=g[2]==4 and math.min(15*scale,gw*.4,(gw-3*gap)*.55) or gw
            local mini=(gw-first-3*gap)/3
            for v=0,g[2]-1 do
                local bx=gx+(v==0 and 0 or first+gap+(v-1)*(mini+gap))
                local bw=v==0 and first or mini
                local by=y+(row-1)*(h+gap)
                local bit=(t.kind=="DRUM" or t.kind=="STEP") and g[7]+v or g[1]+v
                local populated=known and ((bits[bit//32] or 0)&(1<<(bit%32)))~=0
                local shade=populated and 1 or .4
                r.ImGui_DrawList_AddRectFilled(dl,bx,by,bx+bw,by+h,color(g[4]*shade,g[5]*shade,g[6]*shade))
                if populated then r.ImGui_DrawList_AddRect(dl,bx+.5,by+.5,bx+bw-.5,by+h-.5,0xFFFFFFFF) end
                if v==0 then
                    local tw,th=r.ImGui_CalcTextSize(ctx,g[3])
                    if tw<=bw then
                        local lum=(g[4]*.299+g[5]*.587+g[6]*.114)*shade
                        r.ImGui_DrawList_AddText(dl,bx+(bw-tw)/2,by+math.floor((h-th)/2+.5)+1,lum>.57 and 0x101010FF or 0xFFFFFFFF,g[3])
                    end
                end
                if active_tab==g[1]+v then playback_glow(ctx,bx,by,bw,h) end
                if mx>=bx and mx<bx+bw and my>=by and my<by+h then
                    hovered={tab=g[1]+v,label=names[row][gi]..(g[2]==4 and " "..string.char(65+v) or ""),populated=populated}
                end
            end
        end
    end
    end
    r.ImGui_InvisibleButton(ctx,"##pattern_grid",width,grid_height+math.max(0,math.floor(2*scale+.5)+2*math.floor(scale+.5)-2*gap))
    if hovered and r.ImGui_IsItemHovered(ctx) then
        r.ImGui_SetTooltip(ctx,hovered.label..(not known and " (inventory unavailable)" or hovered.populated and " (populated)" or " (empty / inherited)").."\nClick to open pattern for editing")
        if r.ImGui_IsItemClicked(ctx,0) then
            local fx=locate(t)
            if fx then
                if known then
                    local base=EDIT_BASE+(t.id-1)*2
                    r.gmem_write(base,r.gmem_read(REG_BASE+t.id))
                    r.gmem_write(base+1,hovered.tab+1)
                end
                open_fx(t.track,fx)
            end
        end
    end
end
export.ToplineFooterLauncher=true
-- Named factory programs from the Chmaha integration audit, 2026-11-27.
-- Only channel-specific parameter selectors; no MIDI routing changes.
local synth_patches={
    scoring={{0,"Grand Piano"},{1,"Bright Grand Piano"},{2,"Electric Grand Piano"},{3,"Honky-Tonk Piano"},{4,"Tine Electric Piano"},{5,"FM Electric Piano"},{6,"Harpsichord"},{7,"Clavinet"},{8,"Celeste"},{9,"Glockenspiel"},{10,"Music Box"},{11,"Vibraphone"},{12,"Marimba"},{13,"Xylophone"},{14,"Tubular Bells"},{15,"Dulcimer"},{16,"Tonewheel Organ"},{17,"Percussive Organ"},{18,"Rock Organ"},{19,"Pipe Organ"},{20,"Reed Organ"},{21,"Accordion"},{22,"Harmonica"},{23,"Bandoneon"},{24,"Nylon Guitar"},{25,"Steel Guitar"},{26,"Jazz Guitar"},{27,"Clean Guitar"},{28,"Muted Guitar"},{29,"Overdrive Guitar"},{30,"Distortion Guitar"},{31,"Guitar Harmonics"},{32,"Acoustic Bass"},{33,"Finger Bass"},{34,"Pick Bass"},{35,"Fretless Bass"},{36,"Slap Bass 1"},{37,"Slap Bass 2"},{38,"Synth Bass 1"},{39,"Synth Bass 2"},{40,"Violin"},{41,"Viola"},{42,"Cello"},{43,"Double Bass"},{44,"Tremolo Strings"},{45,"Pizzicato Strings"},{46,"Orchestral Harp"},{47,"Timpani"},{48,"Fast Strings"},{49,"Slow Strings"},{50,"Synth Strings 1"},{51,"Synth Strings 2"},{52,"Concert Choir"},{53,"Voice Oohs"},{54,"Synth Voice"},{55,"Orchestra Hit"},{56,"Trumpet"},{57,"Trombone"},{58,"Tuba"},{59,"Muted Trumpet"},{60,"French Horns"},{61,"Brass Section"},{62,"Synth Brass 1"},{63,"Synth Brass 2"},{64,"Soprano Sax"},{65,"Alto Sax"},{66,"Tenor Sax"},{67,"Baritone Sax"},{68,"Oboe"},{69,"English Horn"},{70,"Bassoon"},{71,"Clarinet"},{72,"Piccolo"},{73,"Flute"},{74,"Recorder"},{75,"Pan Flute"},{76,"Bottle Blow"},{77,"Shakuhachi"},{78,"Whistle"},{79,"Ocarina"},{80,"Square Lead"},{81,"Saw Lead"},{82,"Synth Calliope"},{83,"Chiffer Lead"},{84,"Charang"},{85,"Solo Vox"},{86,"5th Saw Wave"},{87,"Bass & Lead"},{88,"Fantasia"},{89,"Warm Pad"},{90,"Polysynth"},{91,"Space Voice"},{92,"Bowed Glass"},{93,"Metal Pad"},{94,"Halo Pad"},{95,"Sweep Pad"},{96,"Ice Rain"},{97,"Soundtrack"},{98,"Crystal"},{99,"Atmosphere"},{100,"Brightness"},{101,"Goblin"},{102,"Echo Drops"},{103,"Star Theme"},{104,"Sitar"},{105,"Banjo"},{106,"Shamisen"},{107,"Koto"},{108,"Kalimba"},{109,"Bagpipes"},{110,"Fiddle"},{111,"Shenai"},{112,"Tinker Bell"},{113,"Agogo"},{114,"Steel Drums"},{115,"Wood Block"},{116,"Taiko Drum"},{117,"Melodic Tom"},{118,"Synth Drum"},{119,"Reverse Cymbal"},{120,"Fret Noise"},{121,"Breath Noise"},{122,"Seashore"},{123,"Birds"},{124,"Telephone 1"},{125,"Helicopter"},{126,"Applause"},{127,"Gun Shot"},{166,"Synth Bass 101"},{172,"Tremolo Strings Mono"},{176,"Fast Strings Mono"},{177,"Slow Strings Mono"},{180,"Concert Choir Mono"},{184,"Trumpet 2"},{185,"Trombone 2"},{188,"Solo French Horn"},{189,"Brass Section Mono"},{208,"Square Wave"},{209,"Saw Wave"},{226,"Synth Mallet"},{248,"Cut Noise"},{249,"Fl. Key Click"},{250,"Rain"},{251,"Dog"},{252,"Telephone 2"},{253,"Car-Engine"},{254,"Laughing"},{255,"Machine Gun"},{358,"Echo Pan"},{376,"String Slap"},{378,"Thunder"},{379,"Horse Gallop"},{380,"Door Creaking"},{381,"Car-Stop"},{382,"Scream"},{383,"Lasergun"},{506,"Wind"},{507,"Bird 2"},{508,"Door"},{509,"Car-Pass"},{510,"Punch"},{511,"Explosion"},{634,"Stream"},{636,"Scratch"},{637,"Car-Crash"},{638,"Heart Beat"},{762,"Bubbles"},{764,"Windchime"},{765,"Siren"},{766,"Footsteps"},{893,"Train"},{1021,"Jet Plane"},{1028,"Chorused Tine EP"},{1029,"Chorused FM EP"},{1030,"Coupled Harpsichord"},{1038,"Church Bells"},{1040,"Detuned Tnwl. Organ"},{1041,"Detuned Perc. Organ"},{1043,"Pipe Organ 2"},{1045,"Italian Accordion"},{1048,"Ukulele"},{1049,"12-String Guitar"},{1050,"Hawaiian Guitar"},{1051,"Chorused Clean Gt."},{1052,"Funk Guitar"},{1054,"Feedback Guitar"},{1055,"Guitar Feedback"},{1062,"Acid Bass"},{1063,"Beef FM Bass"},{1072,"Orchestra Pad"},{1074,"Synth Strings 3"},{1085,"Brass Section 2"},{1086,"Synth Brass 3"},{1087,"Synth Brass 4"},{1104,"Sine Wave"},{1105,"Doctor Solo"},{1131,"Taisho Koto"},{1139,"Castanets"},{1140,"Concert Bass Drum"},{1141,"Melodic Tom 2"},{1142,"808 Tom"},{1149,"Starship"},{1166,"Carillon"},{1277,"Burst Noise"},{1408,"Piano & Str.-Fade"},{1409,"Piano & Str.-Sus"},{1412,"Tine & FM EPs"},{1413,"Piano & FM EP"},{1414,"Harpsichord noVel"},{1416,"Tinkling Bells"},{1419,"Vibraphone No Trem."},{1422,"Bell Tower"},{1424,"Tonewheel Org noVel"},{1425,"Percussive Org noVel"},{1426,"Rock Organ noVel"},{1427,"Pipe Organ noVel"},{1428,"Reed Organ noVel"},{1437,"Wah Guitar (CC21)"},{1446,"Techno Bass"},{1447,"Pulse Bass"},{1457,"Velo Strings"},{1458,"Synth Strings 4"},{1459,"Synth Strings 5"},{1469,"Brass Section 3"},{1486,"Whistlin'"},{1489,"Sawtooth Stab"},{1496,"Harpsi Pad"},{1497,"Solar Wind"},{1504,"Mystery Pad"},{1506,"Synth Chime"},{1508,"Bright Saw Stack"},{1527,"Cymbal Crash"},{1529,"Filter Snap"},{1530,"Howling Winds"},{1535,"Interference"},{1536,"Bell Piano"},{1540,"Bell Tine EP"},{1542,"Coupled Harpsi noVel"},{1546,"Christmas Bells"},{1552,"Detun Tnwl Org noVel"},{1553,"Detun Perc Org noVel"},{1555,"Pipe Organ 2 noVel"},{1563,"Clean Guitar 2"},{1574,"Mean Saw Bass"},{1584,"Full Orchestra"},{1585,"Velo Strings Mono"},{1616,"Square Lead 2"},{1617,"Saw Lead 2"},{1624,"Fantasia 2"},{1625,"Solar Wind 2"},{1655,"Tambourine"},{1658,"White Noise Wave"},{1663,"Shooting Star"},{1712,"Woodwind Choir"},{1744,"Square Lead 3"},{1745,"Saw Lead 3"},{1752,"Night Vision"},{2073,"Mandolin"},{3147,"Tin Whistle"},{3275,"Tin Whistle Nm"},{3403,"Tin Whistle Or"},{15360,"Standard 1 Kit"},{15361,"Standard 2 Kit"},{15362,"Standard 3 Kit"},{15368,"Room Kit"},{15376,"Power Kit"},{15384,"Electronic Kit"},{15385,"808/909 Kit"},{15386,"Dance Kit"},{15392,"Jazz Kit"},{15400,"Brush Kit"},{15408,"Orchestral Kit"},{15416,"SFX Kit"},{15487,"CM-64/32L Kit"},{16384,"Standard 1"},{16385,"Standard 2"},{16386,"Standard 3"},{16392,"Room"},{16400,"Power"},{16408,"Electronic"},{16409,"808/909"},{16410,"Dance"},{16416,"Jazz"},{16424,"Brush"},{16432,"Orchestral"},{16440,"SFX"},{16511,"CM-64/32L"}},
    sound={{0,"Grand Piano"},{1,"House Piano"},{2,"Electric Grand"},{3,"Honky Tonk"},{4,"Electric Piano 1"},{5,"Electric Piano 2"},{6,"Harpsichord"},{7,"Clav"},{8,"Celesta"},{9,"Glockenspiel"},{10,"Music Box"},{11,"Vibraphone"},{12,"Marimba"},{13,"Xylophone"},{14,"Tubular Bells"},{15,"Dulcimer"},{16,"Drawbar Organ"},{17,"Percussive Organ"},{18,"Rock Organ"},{19,"Church Organ"},{20,"Reed Organ"},{21,"Accordion"},{22,"Harmonica"},{23,"Tango Accordion"},{24,"Nylon Guitar"},{25,"Steel Guitar"},{26,"Jazz Guitar"},{27,"Clean Guitar"},{28,"Muted Guitar"},{29,"Overdrive Guitar"},{30,"Distortion Guitar"},{31,"Guitar Harmonics"},{32,"Acoustic Bass"},{33,"Finger Bass"},{34,"Picked Bass"},{35,"Fretless Bass"},{36,"Slap Bass 1"},{37,"Slap Bass 2"},{38,"Synth Bass 1"},{39,"Synth Bass 2"},{40,"Violin"},{41,"Viola"},{42,"Cello"},{43,"Contrabass"},{44,"Tremolo Strings"},{45,"Pizzicato Strings"},{46,"Harp"},{47,"Timpani"},{48,"String Ensemble 1"},{49,"String Ensemble 2"},{50,"Synth Strings 1"},{51,"Synth Strings 2"},{52,"Choir Aahs"},{53,"Voice Oohs"},{54,"Synth Voice"},{55,"Orchestral Hit"},{56,"Trumpet"},{57,"Trombone"},{58,"Tuba"},{59,"Muted Trumpet"},{60,"French Horn"},{61,"Brass Section"},{62,"Synth Brass 1"},{63,"Synth Brass 2"},{64,"Soprano Sax"},{65,"Alto Sax"},{66,"Tenor Sax"},{67,"Baritone Sax"},{68,"Oboe"},{69,"English Horn"},{70,"Bassoon"},{71,"Clarinet"},{72,"Piccolo"},{73,"Flute"},{74,"Recorder"},{75,"Pan Flute"},{76,"Blown Bottle"},{77,"Shakuhachi"},{78,"Whistle"},{79,"Ocarina"},{80,"Square Wave"},{81,"Saw Wave"},{82,"Calliope Lead"},{83,"Chiff Lead"},{84,"Charang"},{85,"Solo Vox"},{86,"Fifths Lead"},{87,"Bass + Lead"},{88,"New Age"},{89,"Warm Pad"},{90,"Polysynth"},{91,"Space Voice"},{92,"Bowed Glass"},{93,"Metalic Pad"},{94,"Halo"},{95,"Sweep Pad"},{96,"Ice Rain"},{97,"Soundtrack"},{98,"Crystal"},{99,"Atmosphere"},{100,"Brightness"},{101,"Goblins"},{102,"Echoes"},{103,"Sci-Fi"},{104,"Sitar"},{105,"Banjo"},{106,"Shamisen"},{107,"Koto (Guzheng)"},{108,"Kalimba"},{109,"Bagpipe"},{110,"Fiddle"},{111,"Shehnai"},{112,"Tinkle Bells"},{113,"Agogo"},{114,"Steel Drums"},{115,"Woodblock"},{116,"Taiko Drum"},{117,"Melodic Tom"},{118,"Synth Drum"},{119,"Reverse Cymbal"},{120,"Guitar Fret Noise"},{121,"Breath Noise"},{122,"Seashore"},{123,"Bird Tweet"},{124,"Telephone Ring"},{125,"Helicopter"},{126,"Applause"},{127,"Gunshot"},{16384,"Drums"}},
    major={{0,"Acoustic Grand Piano"},{1,"Bright Acoustic Piano"},{2,"Electric Grand Piano"},{3,"Honky-tonk Piano"},{4,"Electric Piano 1"},{5,"Electric Piano 2"},{6,"Harpsichord"},{7,"Clavi"},{8,"Celesta"},{9,"Glockenspiel"},{10,"Music Box"},{11,"Vibraphone"},{12,"Marimba"},{13,"Xylophone"},{14,"Tubular Bells"},{15,"Dulcimer"},{16,"Drawbar Organ"},{17,"Percussive Organ"},{18,"Rock Organ"},{19,"Church Organ"},{20,"Reed Organ"},{21,"Accordion"},{22,"Harmonica"},{23,"Tango Accordion"},{24,"Acoustic Guitar (nylon)"},{25,"Acoustic Guitar (steel)"},{26,"Electric Guitar (jazz)"},{27,"Electric Guitar (clean)"},{28,"Electric Guitar (muted)"},{29,"Overdriven Guitar"},{30,"Distortion Guitar"},{31,"Guitar Harmonics"},{32,"Acoustic Bass"},{33,"Electric Bass (finger)"},{34,"Electric Bass (pick)"},{35,"Fretless Bass"},{36,"Slap Bass 1"},{37,"Slap Bass 2"},{38,"Synth Bass 1"},{39,"Synth Bass 2"},{40,"Violin"},{41,"Viola"},{42,"Cello"},{43,"Contrabass"},{44,"Tremolo Strings"},{45,"Pizzicato Strings"},{46,"Orchestral Harp"},{47,"Timpani"},{48,"String Ensemble 1"},{49,"String Ensemble 2"},{50,"Synth Strings 1"},{51,"Synth Strings 2"},{52,"Choir Aahs"},{53,"Voice Oohs"},{54,"Synth Voice"},{55,"Orchestra Hit"},{56,"Trumpet"},{57,"Trombone"},{58,"Tuba"},{59,"Muted Trumpet"},{60,"French Horn"},{61,"Brass Section"},{62,"Synth Brass 1"},{63,"Synth Brass 2"},{64,"Soprano Sax"},{65,"Alto Sax"},{66,"Tenor Sax"},{67,"Baritone Sax"},{68,"Oboe"},{69,"English Horn"},{70,"Bassoon"},{71,"Clarinet"},{72,"Piccolo"},{73,"Flute"},{74,"Recorder"},{75,"Pan Flute"},{76,"Blown Bottle"},{77,"Shakuhachi"},{78,"Whistle"},{79,"Ocarina"},{80,"Lead 1 (square)"},{81,"Lead 2 (sawtooth)"},{82,"Lead 3 (calliope)"},{83,"Lead 4 (chiff)"},{84,"Lead 5 (charang)"},{85,"Lead 6 (voice)"},{86,"Lead 7 (fifths)"},{87,"Lead 8 (bass + lead)"},{88,"Pad 1 (new age)"},{89,"Pad 2 (warm)"},{90,"Pad 3 (polysynth)"},{91,"Pad 4 (choir)"},{92,"Pad 5 (bowed)"},{93,"Pad 6 (metallic)"},{94,"Pad 7 (halo)"},{95,"Pad 8 (sweep)"},{96,"FX 1 (rain)"},{97,"FX 2 (soundtrack)"},{98,"FX 3 (crystal)"},{99,"FX 4 (atmosphere)"},{100,"FX 5 (brightness)"},{101,"FX 6 (goblins)"},{102,"FX 7 (echoes)"},{103,"FX 8 (sci-fi)"},{104,"Sitar"},{105,"Banjo"},{106,"Shamisen"},{107,"Koto"},{108,"Kalimba"},{109,"Bag pipe"},{110,"Fiddle"},{111,"Shanai"},{112,"Tinkle Bell"},{113,"Agogo"},{114,"Steel Drums"},{115,"Woodblock"},{116,"Taiko Drum"},{117,"Melodic Tom"},{118,"Synth Drum"},{119,"Reverse Cymbal"},{120,"Guitar Fret Noise"},{121,"Breath Noise"},{122,"Seashore"},{123,"Bird Tweet"},{124,"Telephone Ring"},{125,"Helicopter"},{126,"Applause"},{127,"Gunshot"},{128,"Drum Kit"}},
}
function export.SynthPatchFamily(name)
    name=(name or ""):lower()
    if name:find("scoring synth",1,true) then return "scoring" end
    if name:find("sound blasted",1,true) then return "sound" end
    if name:find("major general midi",1,true) then return "major" end
end
-- Build bank indexes once, lazily; no disk scanning or per-frame catalog copies.
local synth_banks={}
function export.SynthPatchCatalog(family)
    if not synth_patches[family] then return end
    if not synth_banks[family] then
        local banks,by_number={},{}
        for _,patch in ipairs(synth_patches[family]) do
            local n=family=="major" and 0 or math.floor(patch[1]/128)
            if not by_number[n] then
                local bank={number=n,patches={}};by_number[n]=bank;banks[#banks+1]=bank
            end
            local list=by_number[n].patches;list[#list+1]=patch
        end
        synth_banks[family]=banks
    end
    return synth_banks[family]
end
local function synth_family(track,fx)
    if not fx or fx<0 then return nil end
    local r=reaper
    local ok,name=r.TrackFX_GetFXName(track,fx,"")
    if not ok then return nil end
    name=(name or ""):lower()
    if not name:find("chmaha",1,true) then return nil end
    if name:find("scoring synth",1,true) then return "scoring" end
    if name:find("sound blasted",1,true) then return "sound" end
    if name:find("major general midi",1,true) then return "major" end
end
local function synth_channel_param(track,fx,family,ch)
    local r=reaper
    local wanted="Channel "..ch..(family=="major" and "" or " Preset (bank x 128 + program)")
    for i=0,r.TrackFX_GetNumParams(track,fx)-1 do
        local ok,n=r.TrackFX_GetParamName(track,fx,i,"")
        if ok and n:lower()==wanted:lower() then return i end
    end
end
export.SynthFXFamily=synth_family
function export.ApplySynthPatch(track,fx,family,raw,ch)
    local r=reaper
    if r.GetPlayState()~=0 then return false,"Stop playback first" end
    if synth_family(track,fx)~=family then return false,"Instrument mismatch" end
    local p=synth_channel_param(track,fx,family,ch or 1)
    if p==nil then return false,"Patch selector not found" end
    local value,lo,hi=r.TrackFX_GetParam(track,fx,p)
    if not lo or not hi or raw<lo or raw>hi then return false,"Patch outside parameter range" end
    if math.abs(value-raw)<.5 then return true end
    if not r.TrackFX_SetParam(track,fx,p,raw) then return false,"Instrument rejected patch" end
    r.MarkProjectDirty(0)
    return true
end
local function draw_synth_patch_menu(ctx,track,fx,family)
    local r=reaper
    if not family then return end
    if r.ImGui_BeginPopupContextItem(ctx,"##ChmahaPatch") then
        r.ImGui_Text(ctx,"Factory patches (MIDI channel 1)")
        local p=synth_channel_param(track,fx,family,1)
        if p==nil then
            r.ImGui_TextDisabled(ctx,"Patch selector not found; use instrument GUI.")
        elseif r.GetPlayState()~=0 then
            r.ImGui_TextDisabled(ctx,"Stop playback to change patches.")
        else
            local value,lo,hi=r.TrackFX_GetParam(track,fx,p)
            local current_bank=-1
            local opened=false
            for _,patch in ipairs(synth_patches[family]) do
                local raw,label=patch[1],patch[2]
                local bank=family=="major" and 0 or math.floor(raw/128)
                if bank~=current_bank then
                    if opened then r.ImGui_EndMenu(ctx) end
                    current_bank=bank
                    opened=r.ImGui_BeginMenu(ctx,"Bank "..bank)
                end
                if opened and raw>=lo and raw<=hi then
                    if r.ImGui_MenuItem(ctx,label.."##"..raw,nil,math.abs(value-raw)<.5) then
                        if r.TrackFX_SetParam(track,fx,p,raw) then r.MarkProjectDirty(0)
                        else r.MB("Instrument rejected the patch.","Factory Patch",0) end
                    end
                end
            end
            if opened then r.ImGui_EndMenu(ctx) end
        end
        r.ImGui_EndPopup(ctx)
    end
end
function export.DrawTracks(ctx,font,open_topline,ui_font,panel_bottom,requested_width)
    local r=reaper
    local percent=TRACK_SCALE_DEFAULT
    local main_x,main_y=r.ImGui_GetWindowPos(ctx)
    local main_w,main_h=r.ImGui_GetWindowSize(ctx)
    local scale=percent/100
    local normal_font=ui_font or track_fonts[percent]
    local small_font=track_small_fonts[percent] or font
    local function px(n) return math.max(1,math.floor(n*scale+.5)) end
    refresh.visible=r.time_precise()+.75
    export.PublishTrackIdentity(false)
    -- Match the Render Feedback tab's heading and 592 x 598 content area.
    --ZZ EDIT HERE  Tracks tab content width and total height, including footer.
    local panel_width,panel_height=requested_width or 588,593
    local footer_height,footer_gap=22,5
    -- The original Render box is the TOTAL vertical budget, including footer.
    local list_height=panel_height-footer_height-footer_gap-4
    r.ImGui_Dummy(ctx,0,0)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FramePadding(),3,0)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),5,2)
    for _,title in ipairs({"Song","Sections"}) do
        local active=view.song==(title=="Song")
        if active then r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),0x286650FF) end
        if r.ImGui_SmallButton(ctx,title) then view.song=title=="Song";view.lastLive=nil end
        if active then r.ImGui_PopStyleColor(ctx) end
        r.ImGui_SameLine(ctx)
    end
    if view.song then
        prepareSong(r)
        if view.pages>1 then
            if r.ImGui_SmallButton(ctx,"<##song") then view.page=math.max(1,view.page-1) end
            r.ImGui_SameLine(ctx);r.ImGui_Text(ctx,view.page.."/"..view.pages);r.ImGui_SameLine(ctx)
            if r.ImGui_SmallButton(ctx,">##song") then view.page=math.min(view.pages,view.page+1) end
            r.ImGui_SameLine(ctx)
        end
    end
    if r.ImGui_SmallButton(ctx,"Refresh") then
        export.PublishTrackIdentity(true)
        export.invalidateGuides()
    end
    r.ImGui_SameLine(ctx)
    local changed,show=r.ImGui_Checkbox(ctx,"Other mixer tracks",show_other_mixer_tracks)
    r.ImGui_SameLine(ctx)
    local conflicts,count=0,0
    for id,n in pairs(duplicate) do if n>1 or id<1 or id>512 then conflicts=conflicts+1 end end
    for _,t in ipairs(tracks) do if t.kind~="Other" or show then count=count+1 end end
    local warn=export.InventoryError or (conflicts>0 and conflicts.." ID conflict(s)")
    r.ImGui_TextColored(ctx,warn and 0xFF8888FF or 0xA0E0A0FF,warn or (count.." rows"))
    r.ImGui_PopStyleVar(ctx,2)
    if changed then
        show_other_mixer_tracks=show
        r.SetExtState("Numbers2Notes","TracksShowOtherMixerTracks",show and "1" or "0",true)
    end
    local box_x=r.ImGui_GetCursorPosX(ctx)
    local box_screen_x=r.ImGui_GetCursorScreenPos(ctx)
    local footer_width=math.min(panel_width,r.ImGui_GetContentRegionAvail(ctx))
    if normal_font then r.ImGui_PushFont(ctx,normal_font) end
    -- Four pixels at 170%: old two-pixel vertical gap plus two.
    -- All intra-track gaps, including between variants, are identical.
    local track_gap=math.max(1,math.floor(4*percent/170+.5))
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),track_gap,track_gap)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FramePadding(),px(2),0)
    -- Modern UI fonts use centered labels; retain legacy alignment for older callers.
    local text_y=ui_font and .5 or .85
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ButtonTextAlign(),.5,text_y)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_WindowPadding(),4,4)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),0x000000FF)
    local row_height=math.floor(px(14)*.75+.5)
    local actual_widths={}
    local max_header_width=0
    local border_flag=r.ImGui_ChildFlags_Borders and r.ImGui_ChildFlags_Borders()
        or r.ImGui_ChildFlags_Border and r.ImGui_ChildFlags_Border() or true
    if panel_bottom then
        list_height=math.max(60,panel_bottom-select(2,r.ImGui_GetCursorScreenPos(ctx))-footer_height-footer_gap-track_gap)
    end
    local visible=r.ImGui_BeginChild(ctx,"##N2NTrackScroll",panel_width,list_height,border_flag,r.ImGui_WindowFlags_AlwaysVerticalScrollbar())
    if visible then
        -- Measure once at the child's starting cursor, not after the previous
        -- track's buttons or separator. All tracks share one fixed geometry.
        local row_x=r.ImGui_GetCursorPosX(ctx)
        local available=r.ImGui_GetContentRegionAvail(ctx)
        max_header_width=math.floor(available-4*track_gap)
        local total=0
        for i,v in ipairs(header_widths) do actual_widths[i]=px(v); total=total+actual_widths[i] end
        -- Fit a narrower host viewport without letting the header overflow.
        if total<max_header_width then
            actual_widths[1]=actual_widths[1]+max_header_width-total
        elseif total>max_header_width then
            local overflow=total-max_header_width
            for i=1,5 do
                local reduction=math.min(overflow,math.max(0,actual_widths[i]-px(10)))
                actual_widths[i]=actual_widths[i]-reduction
                overflow=overflow-reduction
            end
        end
        local namew,arpw,instw,idw,fxw=table.unpack(actual_widths)
        local width=namew+arpw+instw+idw+fxw+4*track_gap
        -- Avoid shrinking the pattern buttons to an unusable width when
        -- experimenting with exceptionally narrow header fields.
        local pattern_width=math.min(available,math.max(width,px(200)))
        local regions
        for _,t in ipairs(tracks) do
            local top=t.kind=="Topline"
            local other=t.kind=="Other"
            local sustained=t.kind=="Sustained" or other
            local plain=top or sustained
            local fx=not plain and locate(t)
            if (not other or show_other_mixer_tracks) and ((plain and valid_topline(t)) or fx) then
                if not plain then t.fx=fx end
                r.ImGui_SetCursorPosX(ctx,row_x)
                r.ImGui_PushID(ctx,t.guid)
                local label=("%d. %s"):format(t.number,t.name)
                if r.ImGui_CalcTextSize(ctx,label)>namew-px(4) then
                    while #label>0 and r.ImGui_CalcTextSize(ctx,label.."…")>namew-px(4) do
                        local pos=utf8.offset(label,-1)
                        label=label:sub(1,(pos or #label)-1)
                    end
                    label=label.."…"
                end
                local lum=t.r*.299+t.g*.587+t.b*.114
                -- Entire header uses the track's color, including hover/press.
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),color(t.r,t.g,t.b))
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),color(math.min(1,t.r+.12),math.min(1,t.g+.12),math.min(1,t.b+.12)))
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),color(t.r*.85,t.g*.85,t.b*.85))
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),lum>.55 and 0x101010FF or 0xFFFFFFFF)
                r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ButtonTextAlign(),0,text_y)
                if r.ImGui_Button(ctx,label,namew,row_height) then
                    r.SetOnlyTrackSelected(t.track)
                    r.TrackList_AdjustWindows(false)
                end
                r.ImGui_PopStyleVar(ctx)
                if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,t.name) end
                r.ImGui_SameLine(ctx)
                if sustained then
                    r.ImGui_Dummy(ctx,arpw,row_height)
                elseif r.ImGui_Button(ctx,t.kind,arpw,row_height) then
                    if top then launch_topline(t) else open_fx(t.track,fx) end
                end
                r.ImGui_SameLine(ctx)
                if not plain then
                local bad=(duplicate[t.id] or 0)>1 or t.id<1 or t.id>512
                if bad then
                    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameBorderSize(),2)
                    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Border(),0xFF3333FF)
                end
                if r.ImGui_Button(ctx,"ID "..t.id,idw,row_height) then id_popup=t; id_popup_open=true; id_suggestion=find_free_id() end
                if bad then
                    r.ImGui_PopStyleColor(ctx)
                    r.ImGui_PopStyleVar(ctx)
                    if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Instance ID conflict") end
                end
                else
                    local dl=r.ImGui_GetWindowDrawList(ctx)
                    local x,y=r.ImGui_GetCursorScreenPos(ctx)
                    r.ImGui_DrawList_AddRectFilled(dl,x,y,x+idw,y+row_height,0x000000FF)
                    r.ImGui_Dummy(ctx,idw,row_height)
                end
                r.ImGui_SameLine(ctx)
                local inst=r.TrackFX_GetInstrument(t.track)
                if inst<0 or inst==fx then r.ImGui_BeginDisabled(ctx) end
                if r.ImGui_Button(ctx,"Instrument",instw,row_height) then open_fx(t.track,inst) end
                if inst>=0 and inst~=fx and not (t.kind=="DRUM") then
                    local family=synth_family(t.track,inst)
                    if family then
                        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Left click: instrument. Right click: factory patches (channel 1).") end
                        draw_synth_patch_menu(ctx,t.track,inst,family)
                    end
                end
                if inst<0 or inst==fx then r.ImGui_EndDisabled(ctx) end
                r.ImGui_SameLine(ctx)
                -- Hover alone opens the interactive flyout. There is no click-open menu.
                r.ImGui_Button(ctx,"FX",fxw,row_height)
                if r.ImGui_IsItemHovered(ctx) then
                    local left,button_top=r.ImGui_GetItemRectMin(ctx)
                    local _,button_bottom=r.ImGui_GetItemRectMax(ctx)
                    hover_pos={left,button_top,button_bottom}
                    fx_hover=t
                    hover_until=r.time_precise()+.5
                end
                r.ImGui_PopStyleColor(ctx,4)
                if not sustained then
                    r.ImGui_SetCursorPosX(ctx,row_x)
                    if small_font then r.ImGui_PushFont(ctx,small_font) end
                    if top then
                        regions=regions or topline_regions()
                        topline_grid(ctx,t,regions,pattern_width,scale,track_gap)
                    else pattern_grid(ctx,t,pattern_width,scale,track_gap) end
                    if small_font then r.ImGui_PopFont(ctx) end
                    r.ImGui_SetCursorPosX(ctx,row_x)
                    r.ImGui_Separator(ctx)
                end
                r.ImGui_PopID(ctx)
            end
        end
    end
    r.ImGui_EndChild(ctx)
    r.ImGui_PopStyleColor(ctx)
    r.ImGui_PopStyleVar(ctx,4)
    if normal_font then r.ImGui_PopFont(ctx) end
    -- Two launchers, aligned with the left and right edges of the panel.
    local launcher_width=196
    local topline_width=math.max(220,r.ImGui_CalcTextSize(ctx,"Open N2N Topline Editor")+12)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),3,1)
    r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FramePadding(),2,2)
    r.ImGui_SetCursorPosY(ctx,r.ImGui_GetCursorPosY(ctx)+footer_gap)
    r.ImGui_SetCursorPosX(ctx,box_x)
    if r.ImGui_Button(ctx,"N2N Advanced Cueing",launcher_width,footer_height) then launch_cue() end
    if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Open N2N Cue for manual cue placement and live cueing") end
    -- SameLine's absolute offset is relative to the current group in ImGui.
    -- Position in screen coordinates instead to avoid double-counting the right panel.
    r.ImGui_SameLine(ctx)
    local next_x,next_y=r.ImGui_GetCursorScreenPos(ctx)
    local right_x=box_screen_x+footer_width-topline_width
    if right_x>next_x then r.ImGui_SetCursorScreenPos(ctx,right_x,next_y) end
    if r.ImGui_Button(ctx,"Open N2N Topline Editor",topline_width,footer_height) then
        if open_topline then open_topline() else export.OpenEditor("n2ntopline","N2N Topline") end
    end
    r.ImGui_PopStyleVar(ctx,2)
    if id_popup then
        if id_popup_open then r.ImGui_OpenPopup(ctx,"N2N Instance ID"); id_popup_open=false end
        if r.ImGui_BeginPopupModal(ctx,"N2N Instance ID",nil,r.ImGui_WindowFlags_AlwaysAutoResize()) then
            local t=id_popup
            local fx=locate(t)
            r.ImGui_Text(ctx,t.name.." | "..t.kind.." | ID "..t.id)
            for _,other in ipairs(tracks) do
                if other.id==t.id and other.guid~=t.guid then r.ImGui_TextColored(ctx,0xFF7777FF,"Conflict: "..other.name.." ("..other.kind..")") end
            end
            r.ImGui_TextWrapped(ctx,"Assign a free ID while transport is stopped. Existing patterns are preserved.")
            local free=id_suggestion
            local busy=transfer_busy and transfer_busy()
            if busy then r.ImGui_TextWrapped(ctx,"Finish the current pattern transfer before changing IDs.") end
            local disabled=not fx or not free or r.GetPlayState()~=0 or busy
            if disabled then r.ImGui_BeginDisabled(ctx) end
            if r.ImGui_Button(ctx,free and ("Assign ID "..free) or "No free registered ID") then
                local now_free=find_free_id()
                local project=r.EnumProjects(-1,"")
                fx=locate(t)
                if now_free==free and fx~=nil and r.GetPlayStateEx(project)==0 and not (transfer_busy and transfer_busy()) then
                    -- Validate the exact GUID and original ID immediately before writing.
                    local live_id=math.floor(r.TrackFX_GetParam(t.track,fx,4)+.5)
                    if live_id~=t.id or kind_of(t.track,fx)~=t.kind then
                        r.MB("The arranger identity changed. Reopen the ID dialog.","N2N Tracks",0)
                    else
                        r.Undo_BeginBlock2(project)
                        local ok=r.TrackFX_SetParam(t.track,fx,4,free)
                        local verified=ok and math.floor(r.TrackFX_GetParam(t.track,fx,4)+.5)==free
                        r.Undo_EndBlock2(project,"N2N: Reassign arranger instance ID",-1)
                        invalidate_inventory()
                        export.PublishTrackIdentity(true)
                        if verified then id_popup=nil; r.ImGui_CloseCurrentPopup(ctx)
                        else r.MB("The new ID could not be verified. Check the arranger before continuing.","N2N Tracks",0) end
                    end
                else id_suggestion=now_free end
            end
            if disabled then r.ImGui_EndDisabled(ctx) end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx,"Close") then id_popup=nil; r.ImGui_CloseCurrentPopup(ctx) end
            r.ImGui_EndPopup(ctx)
        else id_popup=nil end
    end
    -- Use an input-capable floating window, rather than a menu or a
    -- standard tooltip (which cannot receive clicks reliably).
    if id_popup then fx_hover=nil end
    if fx_hover and r.time_precise()<=hover_until and
        (((fx_hover.kind=="Topline" or fx_hover.kind=="Sustained" or fx_hover.kind=="Other") and valid_topline(fx_hover)) or locate(fx_hover)) then
        local t=fx_hover
        local n=r.TrackFX_GetCount(t.track)
        local width=math.max(200,r.ImGui_CalcTextSize(ctx,t.name.." FX")+28,
            r.ImGui_CalcTextSize(ctx,"Click: Open   Shift+Click: Bypass")+28)
        for fx=0,n-1 do
            local _,name=r.TrackFX_GetFXName(t.track,fx,"")
            -- Reserve space for state prefixes so bypassing does not move the flyout.
            width=math.max(width,r.ImGui_CalcTextSize(ctx,"[Bypassed] "..(name or ""))+36)
        end
        local line=r.ImGui_GetTextLineHeightWithSpacing(ctx)
        local height=math.max(68,(n+2)*line+30)
        local inset=4
        local left=main_x+inset
        local upper=main_y+inset
        local lower=main_y+main_h-inset
        width=math.min(width,math.max(80,hover_pos[1]-left-2))
        height=math.min(height,math.max(60,lower-upper))
        local x=math.max(left,hover_pos[1]-width-2)
        local y=hover_pos[2]
        if y+height>lower then y=hover_pos[3]-height end
        y=math.max(upper,math.min(y,lower-height))
        r.ImGui_SetNextWindowPos(ctx,x,y)
        r.ImGui_SetNextWindowSize(ctx,width,height)
        local flags=r.ImGui_WindowFlags_NoTitleBar()|r.ImGui_WindowFlags_NoSavedSettings()|r.ImGui_WindowFlags_NoFocusOnAppearing()|r.ImGui_WindowFlags_NoMove()|r.ImGui_WindowFlags_NoResize()|r.ImGui_WindowFlags_HorizontalScrollbar()
        local vis=r.ImGui_Begin(ctx,"##N2NHoverFX",nil,flags)
        if vis then
            -- Keep the flyout alive as the mouse travels from the FX
            -- button into the window or interacts with its rows.
            if r.ImGui_IsWindowHovered(ctx) then hover_until=r.time_precise()+.5 end
            r.ImGui_Text(ctx,t.name.." FX")
            r.ImGui_Separator(ctx)
            for fx=0,n-1 do
                local _,name=r.TrackFX_GetFXName(t.track,fx,"")
                local enabled=r.TrackFX_GetEnabled(t.track,fx)
                local offline=r.TrackFX_GetOffline(t.track,fx)
                r.ImGui_PushID(ctx,fx)
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),offline and 0xFF6666FF or enabled and 0xFFFFFFFF or 0x888888FF)
                if r.ImGui_Selectable(ctx,(offline and "[Offline] " or enabled and "" or "[Bypassed] ")..name,false) then
                    if (r.ImGui_GetKeyMods(ctx)&r.ImGui_Mod_Shift())~=0 then
                        if not offline then
                            r.Undo_BeginBlock()
                            r.TrackFX_SetEnabled(t.track,fx,not enabled)
                            r.Undo_EndBlock("N2N: Toggle FX bypass",-1)
                        end
                    else open_fx(t.track,fx) end
                    hover_until=r.time_precise()+.5
                end
                r.ImGui_PopStyleColor(ctx)
                r.ImGui_PopID(ctx)
            end
            r.ImGui_Separator(ctx)
            r.ImGui_TextDisabled(ctx,"Click: Open   Shift+Click: Bypass")
            r.ImGui_End(ctx)
        end
    else fx_hover=nil end
end


-- =========================================================
-- Manual drum pattern-set transfer.
-- No REAPER FX presets, state-chunk replacement, or executable serialization.
-- =========================================================
local drum_bank={base=6600000,data=6604096,maxvalues=65544,poll=0,serial=0}
local DB=drum_bank
DB.setsig="N2N_DRUM_SET 1\n"
-- Stage 2B UI mailbox (bank +16..+22, outside request slots and payload).
-- id, instance key, phase, fraction, operation, timestamp, protocol.
-- phases: 1 opening, 2 capturing, 3 staging, 4 finalizing, 5 success,
-- 6 cancelled, 7 failed. Terminal states do not hold the library lock.
local function bank_ui(bank,id,key,phase,fraction,cmd)
    local r=reaper
    local b=bank.base
    r.gmem_write(b+16,id);r.gmem_write(b+17,key)
    r.gmem_write(b+19,phase>=1 and phase<=4 and math.min(fraction or 0,.99) or fraction or 0);r.gmem_write(b+20,cmd or 0)
    r.gmem_write(b+21,r.time_precise());r.gmem_write(b+18,phase)
end
local function bank_session_ui(bank,s,phase,fraction)
    if not s.backup then bank_ui(bank,s.id,s.key,phase,fraction,s.cmd) end
end
local function bank_end(bank,s,phase)
    local r=reaper
    local a=bank.slot(s.id)
    -- Discard repeat clicks made during this same operation, not other owners.
    if r.gmem_read(a)==s.key then r.gmem_write(a+2,0) end
    bank_session_ui(bank,s,phase,phase==5 and 1 or 0)
    bank.active=nil
end
-- Shared, nonblocking arranger-local dialogs. A separate ReaImGui context
-- works even with the main Numbers2Notes window hidden.
local bulk_dialog={}
function bulk_dialog.ask(s,title,message,choices,default)
    local r=reaper
    if not r.ImGui_CreateContext or not r.ImGui_Begin then
        if default~=nil then return r.GetUserInputs(title,1,"Set name:",default) end
        if #choices==3 then message=message.."\n\nYES: Switch kit. NO: Keep current kit. CANCEL: Cancel." end
        return r.MB(message,title,#choices==3 and 3 or 4)
    end
    local q={session=s,title=title,message=message,choices=choices,value=default}
    if default~=nil then q.input=true end
    return coroutine.yield(q)
end
function bulk_dialog.draw(q)
    local r=reaper
    local holder=q.session and bulk_dialog or q
    if not holder.ctx or (r.ImGui_ValidatePtr and not r.ImGui_ValidatePtr(holder.ctx,"ImGui_Context*")) then
        holder.ctx=r.ImGui_CreateContext("N2N Pattern Set Dialog")
        q.positioned=false
    end
    local c=holder.ctx
    if q.parentX then q.cx,q.cy=q.parentX,q.parentY end
    if not q.positioned then
        q.positioned=true
        local fx=q.session and locate(q.session.t)
        local hwnd=fx~=nil and r.TrackFX_GetFloatingWindow(q.session.t.track,fx)
        if not q.parentX and not hwnd and r.GetMainHwnd then hwnd=r.GetMainHwnd() end
        if hwnd and r.JS_Window_GetRect then
            local ok,l,t,rr,b=r.JS_Window_GetRect(hwnd)
            if ok and rr>l and math.abs(b-t)>0 then
                q.cx,q.cy=(l+rr)/2,(t+b)/2
                if r.ImGui_PointConvertNative then q.cx,q.cy=r.ImGui_PointConvertNative(c,q.cx,q.cy,false) end
            end
        end
        if not q.cx and r.ImGui_Viewport_GetCenter then
            q.cx,q.cy=r.ImGui_Viewport_GetCenter(r.ImGui_GetMainViewport(c))
        end
        r.ImGui_SetNextWindowFocus(c)
    end
    if q.cx then r.ImGui_SetNextWindowPos(c,q.cx,q.cy,r.ImGui_Cond_Always(),.5,.5) end
    local flags=r.ImGui_WindowFlags_AlwaysAutoResize()|r.ImGui_WindowFlags_NoSavedSettings()
    if r.ImGui_WindowFlags_TopMost then flags=flags|r.ImGui_WindowFlags_TopMost() end
    if q.progress then
        -- Match the 420 x 92 Save All Patterns status drawn by the JSFX.
        local w,h=420,92
        r.ImGui_SetNextWindowSize(c,w,h,r.ImGui_Cond_Always())
        flags=flags | r.ImGui_WindowFlags_NoDecoration() | r.ImGui_WindowFlags_NoInputs()
        if r.ImGui_Begin(c,"##N2NPatternProgress",nil,flags) then
            local x,y=r.ImGui_GetWindowPos(c)
            local dl=r.ImGui_GetWindowDrawList(c)
            local function rect(l,t,width,height,color)
                r.ImGui_DrawList_AddRectFilled(dl,x+l,y+t,x+l+width,y+t+height,color)
            end
            local function label(l,t,color,message)
                r.ImGui_DrawList_AddText(dl,x+l,y+t,color,message)
            end
            local fraction=q.complete and 1 or math.max(0,math.min(.99,export.BackupFraction or 0))
            local title=q.complete and (q.restore and "Patterns loaded" or "Patterns saved") or q.title
            rect(0,0,w,h,0x12171FFF)
            r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,0x475C75FF)
            label((w-r.ImGui_CalcTextSize(c,title))/2,8,q.complete and 0xD9FFA6FF or 0xD9E0F2FF,title)
            label(12,33,0xD4DBE6FF,q.complete and "Complete - playback is safe" or export.BackupStatus or "Preparing...")
            rect(12,54,w-24,9,0x38404DFF)
            if fraction>0 then rect(12,54,(w-24)*fraction,9,q.complete and 0x59CC66FF or 0x59A3E6FF) end
            if not q.complete then label(12,70,0xCCCCCCFF,math.floor(fraction*100).."%  -  keep playback stopped") end
            r.ImGui_End(c)
        end
        return false
    end
    local closable=true
    local shown,open=r.ImGui_Begin(c,q.title.."##N2NBulkDialog",closable,flags)
    local result,name
    if shown then
        r.ImGui_PushTextWrapPos(c,r.ImGui_GetCursorPosX(c)+420)
        if q.message and q.message~="" then r.ImGui_TextWrapped(c,q.message) end
        r.ImGui_PopTextWrapPos(c)
        if q.files then
            r.ImGui_SetNextItemWidth(c,420)
            if r.ImGui_BeginCombo(c,"##backup",q.selection or "Choose a backup...") then
                for _,folder in ipairs(q.files) do
                    if r.ImGui_Selectable(c,folder,q.selection==folder) then q.selection=folder end
                end
                r.ImGui_EndCombo(c)
            end
        end
        if q.plan then
            local picked={}
            local count=0
            for _,v in ipairs(q.plan.rows) do
                if v.to then picked[v.to]=v;count=count+1 end
            end
            if r.ImGui_BeginChild(c,"##track_matches",430,math.min(300,64*#q.plan.rows+12)) then
                for i,v in ipairs(q.plan.rows) do
                    r.ImGui_PushID(c,i)
                    r.ImGui_Text(c,v.label)
                    r.ImGui_SetNextItemWidth(c,405)
                    if r.ImGui_BeginCombo(c,"##destination",v.to and v.to.label or "Skip this track") then
                        if r.ImGui_Selectable(c,"Skip this track",not v.to) then v.to=nil end
                        for _,t in ipairs(q.plan.targets) do
                            if t.kind==v.kind and (not picked[t] or picked[t]==v) then
                                if r.ImGui_Selectable(c,t.label.."##"..t.fx,v.to==t) then v.to=t end
                            end
                        end
                        r.ImGui_EndCombo(c)
                    end
                    r.ImGui_PopID(c)
                end
                r.ImGui_EndChild(c)
            end
            q.none=count==0
            r.ImGui_Text(c,("%d of %d selected"):format(count,#q.plan.rows))
        end
        if q.input then
            r.ImGui_SetNextItemWidth(c,420)
            if not q.focused then r.ImGui_SetKeyboardFocusHere(c);q.focused=true end
            local entered
            entered,q.value=r.ImGui_InputText(c,"##setname",q.value,r.ImGui_InputTextFlags_EnterReturnsTrue())
            if entered or r.ImGui_Button(c,"Save",110,0) then result=true;name=q.value end
            r.ImGui_SameLine(c)
            if r.ImGui_Button(c,"Cancel",110,0) then result=false end
        else
            for _,choice in ipairs(q.choices) do
                local disabled=choice[2]==6 and ((q.files and not q.selection) or q.none)
                if disabled then r.ImGui_BeginDisabled(c) end
                if r.ImGui_Button(c,choice[1],420,0) then result=choice[2] end
                if disabled then r.ImGui_EndDisabled(c) end
            end
        end
        if r.ImGui_IsKeyPressed(c,r.ImGui_Key_Escape()) then result=q.input and false or 2;if q.input then result=false end end
        r.ImGui_End(c)
    end
    if not open then if q.input then result=false else result=2 end end
    if result~=nil then return true,result,name end
    return false
end
export.DrawPatternDialog=bulk_dialog.draw
function bulk_dialog.resume(bank,...)
    local ok,q=coroutine.resume(bank.dialog_co,...)
    if not ok then bank.dialog_co=nil;bank.dialog=nil;error(q,0) end
    if coroutine.status(bank.dialog_co)=="dead" then bank.dialog_co=nil;bank.dialog=nil
    else bank.dialog=q end
end
function bulk_dialog.start(bank,fn,...)
    bank.dialog_co=coroutine.create(fn)
    bulk_dialog.resume(bank,...)
end
function bulk_dialog.tick(bank)
    if not bank.dialog_co then return false end
    local q=bank.dialog
    local s=bank.active
    if not s or reaper.EnumProjects(-1,"")~=s.project or locate(s.t)==nil then
        bank.dialog_co=nil;bank.dialog=nil;error("Project or arranger changed; operation cancelled.",0)
    end
    if reaper.GetPlayStateEx(s.project)~=0 then
        bank.dialog_co=nil;bank.dialog=nil;error("Transport started; operation cancelled.",0)
    end
    local done,a,b=bulk_dialog.draw(q)
    if done then bulk_dialog.resume(bank,a,b) end
    return true
end
function DB.slot(id) return DB.base+32+(id-1)*4 end
function DB.status(id,value) reaper.gmem_write(DB.base+2080+id,value) end
function DB.safe_id(value)
    local v=tostring(value or ""):gsub("[^%w%-]","")
    if v=="" then error("Missing project, track or FX identity",0) end
    return v
end
function DB.kit(t)
    if t.kind=="SOUNDGRID" then return "SoundGrid" end
    if t.kind=="CELLFX" then return "Cell FX" end
    local fx=locate(t)
    if fx==nil then error("Drum Arranger no longer exists",0) end
    local _,name=reaper.TrackFX_GetFormattedParamValue(t.track,fx,9,"")
    return name or ""
end
-- Resolve the saved kit against the actual host file-slider choices. Never
-- guess from directory ordering, which may differ across installations.
function DB.find_kit(t,name)
    local r=reaper
    local fx=locate(t)
    if fx==nil or not r.TrackFX_FormatParamValue or name=="" then return nil end
    local _,param=r.TrackFX_GetParamName(t.track,fx,9,"")
    if t.kind=="STEP" and param and param:find("Manual Key",1,true) then
        for i,pc in ipairs({"C","Db","D","Eb","E","F","F#","G","Ab","A","Bb","B"}) do
            if name==pc or name==("%02d %s.txt"):format(i,pc) or name==("%02d %s"):format(i,pc) then return i-1 end
        end
    end
    local _,lo,hi=r.TrackFX_GetParam(t.track,fx,9)
    if not lo or not hi or lo<0 or hi<lo or hi-lo>10000 then return nil end
    local found,canonical,ambiguous
    for v=math.ceil(lo),math.floor(hi) do
        local ok,label=r.TrackFX_FormatParamValue(t.track,fx,9,v,"")
        if ok and label==name then
            if found~=nil then return nil end
            found=v
        elseif ok and export.CanonicalDrumMapName and
            export.CanonicalDrumMapName(label):lower()==export.CanonicalDrumMapName(name):lower() then
            if canonical~=nil then ambiguous=true end
            canonical=v
        end
    end
    if found~=nil then return found end
    return not ambiguous and canonical or nil
end
function DB.read(path,limit)
    local f,err=io.open(path,"rb")
    if not f then error(err or ("Cannot open "..path),0) end
    local data=f:read(limit+1);f:close()
    if not data or #data>limit then error("Invalid or oversized drum set file: "..path,0) end
    return data
end
function DB.write_new(path,data)
    local tmp=path..".tmp"
    local f,err=io.open(tmp,"wb")
    if not f then error(err or "Cannot write pattern set",0) end
    local ok,why=f:write(data);local closed,cerr=f:close()
    if not ok or not closed then os.remove(tmp);error(why or cerr or "Incomplete pattern set",0) end
    local renamed,msg=os.rename(tmp,path)
    if not renamed then os.remove(tmp);error(msg or "Cannot finalize pattern set",0) end
end
function DB.write_manual(path,data)
    local f=io.open(path,"rb")
    if not f then DB.write_new(path,data);return end
    f:close()
    -- Preserve the previous file even on Windows, where rename does not
    -- replace an existing destination. User already confirmed overwrite.
    local old=path..".old_"..DB.safe_id(reaper.genGuid())
    local moved,err=os.rename(path,old)
    if not moved then error(err or "Cannot protect previous pattern set",0) end
    local ok,why=pcall(DB.write_new,path,data)
    if not ok then os.rename(old,path);error(why,0) end
    os.remove(old)
end
-- Cell FX banks contain one global/row record, then 84 sparse tab records.
-- Every tab has six overrides, count, 128 modulation levels and sorted
-- (index, effect value, probability, duration) tuples.
function DB.cellValues(a,record,integer)
    local function check(ok) if not ok then error("Invalid Cell FX pattern record "..record,0) end end
    local function ranges(offset,limits)
        for i,r in ipairs(limits) do check((offset==0 and record==-1 and i==5 and valid_number(a[5],0,100)) or integer(a[offset+i],r[1],r[2])) end
    end
    if record==-1 then
        check(#a==167)
        ranges(0,{{1,127},{0,25},{0,4},{1,4},{0,100},{0,1},{-50,60}})
        local seen={}
        for i=0,19 do
            local off=7+i*8
            ranges(off,{{0,1},{0,1},{0,19},{0,100},{-1,100},{0,256},{-50,60},{0,17}})
            local id=a[off+3]
            check(not seen[id] and (i>=7 or id==i))
            seen[id]=true
        end
    else
        check(integer(record,0,83) and #a>=135)
        check(pattern_bars(a[1],0))
        ranges(0,{{0,13436927},{-1,4},{-1,100},{-1,100},{0,1},{0,3},{0,2560}})
        check(#a==135+4*a[7])
        for i=8,135 do check(a[i]>=0 and a[i]<=1) end
        local last=-1
        for j=136,#a,4 do
            check(integer(a[j],last+1,2559) and integer(a[j+1],0,127)
                and integer(a[j+2],0,127) and integer(a[j+3],0,256))
            last=a[j]
        end
    end
    return a
end
-- Validate the complete bank before sending any staged SoundGrid restore.
function DB.soundValues(a,record,integer)
local function require_value(ok)
  if not ok then error("Invalid SoundGrid record "..record,0) end
end
if record==-1 then
  require_value(#a>=2055 and integer(a[1],1,100) and integer(a[2],0,25)
    and integer(a[3],0,4) and integer(a[4],1,4) and valid_number(a[5],0,100) and integer(a[6],0,1))
  local bounds={{0,1},{0,1},{-24,24},{0,2},{0,100},{-1,100},{0,127},{0,127},{-50,60},{0,17},{0,3},{0,7},{-1,4},{-2,127}}
  local i=7
  for col,b in ipairs(bounds) do
    for row=1,128 do
      local scale=col==13 and 4 or 1
      require_value(integer(a[i]*scale,b[1]*scale,b[2]*scale))
      i=i+1
    end
  end
  for s=1,257 do
    local len=a[i]
    require_value(integer(len,0,4095))
    i=i+1
    while len>0 do
      local n=math.min(3,len)
      local v=a[i]
      require_value(integer(v,1,256^n-1))
      for byte=1,n do require_value(v%256~=0) v=v//256 end
      len=len-n
      i=i+1
    end
  end
  require_value(i==#a+1)
else
  require_value(#a>=7 and integer(a[1],0,4) and integer(a[2],-1,4)
    and integer(a[3],-1,100) and valid_number(a[4],-1,100)
    and integer(a[5],0,1) and integer(a[6],0,3) and integer(a[7],0,16384) and #a==7+4*a[7])
  local last=-1
  for i=8,#a,4 do
    require_value(integer(a[i],last+1,16383) and integer(a[i+1],0,1023)
      and integer(a[i+2],0,256) and integer(a[i+3],-12,12))
    last=a[i]
  end
end
return a
end

function DB.values(data,record,cell,sound)
    if type(data)~="string" or #data%8~=0 or #data>DB.maxvalues*8 then error("Invalid drum record size",0) end
    local a={}
    for i=1,#data,8 do
        local v=string.unpack("<d",data,i)
        if not valid_number(v,-1000000,sound and 16777215 or (record>=0 and i==1) and 13436927 or 1000000) then error("Invalid number in drum record",0) end
        a[#a+1]=v
    end
    local function integer(v,lo,hi) return valid_number(v,lo,hi) and v%1==0 end
    if sound then return DB.soundValues(a,record,integer) end
    if cell then return DB.cellValues(a,record,integer) end
    if record==-1 then
        if #a<1417 or #a>35000 then error("Invalid drum settings record",0) end
        local ranges={{1,127},{0,25},{0,4},{1,4},{0,100},{1,128},{0,128},{0,1},{10,30}}
        for i,v in ipairs(ranges) do if not valid_number(a[i],v[1],v[2]) then error("Invalid drum global setting",0) end end
        for row=1,128 do
            if not integer(a[9+256+row],-1,127) or not integer(a[9+384+row],1,16) then error("Invalid drum row map",0) end
        end
        local pos=1290
        for row=1,128 do
            local n=a[pos]
            if not integer(n,0,255) or pos+n>#a then error("Invalid drum row name",0) end
            for j=1,n do if not integer(a[pos+j],0,255) then error("Invalid drum row name byte",0) end end
            pos=pos+n+1
        end
        if pos~=#a+1 then error("Invalid trailing row settings",0) end
    else
        if #a<7 or not integer(a[7],0,16384) or #a~=7+a[7]*4 then error("Invalid drum section record",0) end
        if not pattern_bars(a[1],0) or not integer(a[2],-1,4) or not valid_number(a[3],-1,25)
            or not valid_number(a[4],-1,100) or not integer(a[5],0,1) or not integer(a[6],0,3) then error("Invalid section settings",0) end
        local last=-1
        for i=8,#a,4 do
            if not integer(a[i],0,16383) or a[i]<=last or not valid_number(a[i+1],0,127)
                or not valid_number(a[i+2],0,127) or not valid_number(a[i+3],0,1000000) then error("Invalid drum step",0) end
            last=a[i]
        end
    end
    return a
end
function DB.pack_set(snapshot)
    local sig=snapshot.t and snapshot.t.kind=="SOUNDGRID" and "N2N_SOUNDGRID_SET 1\n" or snapshot.t and snapshot.t.kind=="CELLFX" and "N2N_CELL_SET 1\n" or snapshot.t and snapshot.t.kind=="STEP" and "N2N_STEP_SET 1\n" or DB.setsig
    local count=#snapshot.records
    if count==85 then sig=sig:gsub("1\n$","2\n")
    elseif count~=81 then error("Incomplete section bank",0) end
    local out={sig,string.pack("<s4",snapshot.kit)}
    for i=1,count do out[#out+1]=string.pack("<s4",snapshot.records[i]) end
    return table.concat(out)
end
function DB.unpack_set(data,is_step,cell,sound)
    local sig=sound and "N2N_SOUNDGRID_SET 1\n" or cell and "N2N_CELL_SET 1\n" or is_step and "N2N_STEP_SET 1\n" or DB.setsig
    local count=81
    local extended=sig:gsub("1\n$","2\n")
    if data:sub(1,#extended)==extended then sig,count=extended,85 end
    if data:sub(1,#sig)~=sig then error("Incorrect arranger pattern set format",0) end
    local kit,pos=string.unpack("<s4",data,#sig+1)
    if sound and (count~=85 or kit~="SoundGrid") then error("Invalid SoundGrid bank",0) end
    if cell and (count~=85 or kit~="Cell FX") then error("Invalid Cell FX bank",0) end
    if #kit>4096 then error("Invalid kit name",0) end
    local snapshot={kit=kit,records={}}
    for i=1,count do
        local blob;blob,pos=string.unpack("<s4",data,pos)
        DB.values(blob,i-2,cell,sound)
        snapshot.records[i]=blob
    end
    if pos~=#data+1 then error("Unexpected data in drum pattern set",0) end
    return snapshot
end
-- For a different kit, preserve the destination's row map and kit-specific
-- settings. Match used source rows by MIDI note/channel, not row order.
-- Unmatched rows may use truly unassigned destination map slots.
function DB.remap_set(target,current)
    local src=DB.values(target.records[1],-1)
    local dst=DB.values(current.records[1],-1)
    local function names(a)
        local out,pos={},1290
        for row=1,128 do
            local n=a[pos]
            local bytes={}
            for i=0,n do bytes[#bytes+1]=a[pos+i] end
            out[row]=bytes
            pos=pos+n+1
        end
        return out
    end
    local sn,dn=names(src),names(dst)
    local function slot(group,row) return 9+group*128+row end
    local function pack(a)
        local out={}
        for i,v in ipairs(a) do out[i]=string.pack("<d",v) end
        return table.concat(out)
    end
    local sections,used={},{}
    for i=2,#target.records do
        local a=DB.values(target.records[i],i-2)
        sections[i]=a
        for p=8,#a,4 do used[math.floor(a[p]/128)+1]=true end
    end
    local mapping,taken={},{}
    -- Reserve all existing matches before allocating any new rows.
    for row=1,128 do
        if used[row] and src[slot(2,row)]>=0 then
            for d=1,128 do
                if not taken[d] and dst[slot(2,d)]==src[slot(2,row)] and dst[slot(3,d)]==src[slot(3,row)] then
                    mapping[row]=d;taken[d]=true;break
                end
            end
        end
    end
    for row=1,128 do
        if used[row] and not mapping[row] then
            local free
            for d=1,128 do
                if not taken[d] and dst[slot(2,d)]==-1 and dn[d][1]==0 then free=d;break end
            end
            if not free then
                error("Not enough unused drum rows to preserve every note/channel in this pattern set. The current arrangement and kit were not changed.",0)
            end
            mapping[row]=free;taken[free]=true
            for group=0,9 do dst[slot(group,free)]=src[slot(group,row)] end
            dn[free]=sn[row]
            if dn[free][1]==0 and src[slot(2,row)]>=0 then
                local name="Drum "..math.floor(src[slot(2,row)])
                dn[free]={#name}
                for p=1,#name do dn[free][#dn[free]+1]=name:byte(p) end
            end
        end
    end
    -- Preserve destination display and existing row settings, but restore
    -- the pattern set's inherited musical defaults.
    for i=1,5 do dst[i]=src[i] end
    dst[8]=src[8]
    local meta={}
    for i=1,1289 do meta[i]=dst[i] end
    for row=1,128 do for _,v in ipairs(dn[row]) do meta[#meta+1]=v end end
    local out={kit=current.kit,records={pack(meta)}}
    DB.values(out.records[1],-1)
    for i=2,#target.records do
        local a=sections[i]
        local steps={}
        for p=8,#a,4 do
            local row=math.floor(a[p]/128)+1
            steps[#steps+1]={(mapping[row]-1)*128+a[p]%128,a[p+1],a[p+2],a[p+3]}
        end
        table.sort(steps,function(x,y) return x[1]<y[1] end)
        local vals={}
        for p=1,7 do vals[p]=a[p] end
        for _,step in ipairs(steps) do for _,v in ipairs(step) do vals[#vals+1]=v end end
        out.records[i]=pack(vals)
        DB.values(out.records[i],i-2)
    end
    return out
end
function DB.send(session,op,record,blob)
    local r=reaper
    if r.gmem_read(DB.base)~=0 then error("Drum-set transfer mailbox is occupied",0) end
    local values=blob and DB.values(blob,record,session.t.kind=="CELLFX",session.t.kind=="SOUNDGRID") or nil
    if op==1 then r.gmem_write(DB.base+11,0) end
    if values and record>=0 and values[1]>=8 and not session.meterCapable then
        error("Update this sequencer before restoring a meter-aware bank.",0)
    end
    if values then for i,v in ipairs(values) do r.gmem_write(DB.data+i-1,v) end end
    r.gmem_write(DB.base+1,session.id);r.gmem_write(DB.base+2,session.key)
    r.gmem_write(DB.base+10,0) -- old JSFX reply without a capacity
    r.gmem_write(DB.base+3,record or -1);r.gmem_write(DB.base+4,values and #values or 0)
    r.gmem_write(DB.base+5,0);r.gmem_write(DB.base+6,session.token)
    r.gmem_write(DB.base+7,op==6 and session.switch_kit~=nil and session.switch_kit+1 or 0)
    session.pending=op;session.deadline=r.time_precise()+4
    r.gmem_write(DB.base,op)
end
function DB.live(session)
    local r=reaper
    if r.EnumProjects(-1,"")~=session.project or r.gmem_read(REG_BASE+session.id)~=session.key then return false end
    local fx=locate(session.t)
    if fx==nil or math.floor(r.TrackFX_GetParam(session.t.track,fx,4)+.5)~=session.id then return false end
    local addr=DB.slot(session.id)
    return r.gmem_read(addr)==session.key and math.abs(r.time_precise()-r.gmem_read(addr+1))<4
end
function DB.abort(message)
    local r=reaper
    local s=DB.active
    if not s then return end
    if r.gmem_read(DB.base+6)==s.token then r.gmem_write(DB.base,0) end
    DB.status(s.id,0)
    DB.dialog_co=nil;DB.dialog=nil
    bank_end(DB,s,7)
    r.MB(tostring(message),"Drum Pattern Set",0)
end
function DB.finish(session)
    DB.status(session.id,0)
    bank_end(DB,session,5)
end
function DB.manual_choice(session,cmd)
    local r=reaper
    local is_step=session.t.kind=="STEP"
    local label=is_step and "Step" or "Drum"
    local ext=is_step and ".n2stepset" or ".n2drumset"
    local dir=r.GetResourcePath().."/Data/AHS_Music_Tech/"..(is_step and "N2NStep" or "DrumArranger").."/Pattern Sets"
    r.RecursiveCreateDirectory(dir,0)
    if cmd==1 then
        local accepted,name=bulk_dialog.ask(session,"Save All "..label.." Patterns","Pattern set name",nil,"My Arrangement")
        if not accepted then return false end
        name=name:match("^%s*(.-)%s*$")
        if name=="" or name=="." or name==".." or name:find("[/\\:*?\"<>|%c]") then error("Invalid pattern set name",0) end
        if name:sub(-#ext):lower()~=ext then name=name..ext end
        session.savepath=dir.."/"..name
        local f=io.open(session.savepath,"rb")
        if f then f:close();if bulk_dialog.ask(session,"Replace "..label.." Pattern Set","Replace the existing pattern set?",{{"Replace",6},{"Cancel",7}})~=6 then return false end end
    else
        if r.GetPlayStateEx(session.project)~=0 then error("Stop playback before loading or restoring a drum pattern set.",0) end
            local accepted,path=browse_pattern_file(dir,"Load "..label.." Pattern Set",ext)
            if not accepted then return false end
            session.target=DB.unpack_set(DB.read(path,45000000),is_step)
        if session.target.kit~=session.kit then
            local answer=bulk_dialog.ask(session,"Different Drum Kit","Saved kit: "..session.target.kit.."\nCurrent kit: "..session.kit.."\n\nSave your project first if you want to keep the current arrangement.",{{"Switch Kit & Load",6},{"Keep Current Kit & Load",7},{"Cancel",2}})
            if answer==2 then return false end
            if answer==6 then
                local supported=r.gmem_read(DB.base+3120+session.id)==session.key
                local index=supported and DB.find_kit(session.t,session.target.kit) or nil
                if index~=nil then session.switch_kit=index
                else
                    local why=supported and "The saved kit could not be uniquely located on this system." or "Update Drum Arranger to enable automatic kit switching."
                    if bulk_dialog.ask(session,"Saved Kit Unavailable",why.."\n\nLoad with the current kit instead?",{{"Keep Current Kit & Load",6},{"Cancel",7}})~=6 then return false end
                end
            elseif answer~=7 then return false end
        elseif bulk_dialog.ask(session,"Load All Drum Patterns","Replace all section patterns and row settings? Save your project first if you want to keep the current arrangement.",{{"Load",6},{"Cancel",7}})~=6 then return false end
    end
    return true
end
function DB.begin(project,t,cmd,key)
    local r=reaper
    DB.serial=(DB.serial%1000000000)+1
    local token=math.floor(r.time_precise()*1000)%1000000000+DB.serial
    local session={project=project,t=t,id=t.id,key=key,token=token,manual=cmd>0,
        duekey=tostring(project)..":"..t.guid,phase="capture",record=-1,records={}}
    DB.active=session;session.cmd=cmd
    bank_session_ui(DB,session,1,0)
    if r.GetPlayStateEx(project)~=0 then error("Stop playback before saving or loading an entire drum pattern set.",0) end
    session.kit=DB.kit(t)
    if not DB.manual_choice(session,cmd) then bank_end(DB,session,6);return end
    if r.EnumProjects(-1,"")~=project or locate(t)==nil then error("Project or Drum Arranger changed before transfer.",0) end
    if r.GetPlayStateEx(project)~=0 then error("Transport started before drum transfer.",0) end
    bank_session_ui(DB,session,2,0)
    session.prior_status=r.gmem_read(DB.base+2080+t.id)
    DB.status(t.id,2)
    r.gmem_write(DB.base+8,r.time_precise())
    DB.send(session,1,-1)
end
function DB.advance(session)
    local r=reaper
    if not DB.live(session) then error("Sequencer became unavailable during transfer.",0) end
    local op=r.gmem_read(DB.base)
    if r.gmem_read(DB.base+6)~=session.token then error("Pattern transfer ownership changed.",0) end
    if op==-1 then error("Sequencer rejected the pattern-set operation; no staged load was committed.",0) end
    local expected=session.pending==1 and 2 or session.pending==6 and 7 or 5
    if op~=expected then
        if r.time_precise()>session.deadline then error("Pattern transfer timed out. Enable FX processing while stopped and retry.",0) end
        return
    end
    if session.pending~=6 and r.GetPlayStateEx(session.project)~=0 then error("Transport started during pattern transfer; operation cancelled.",0) end
    if session.pending==1 or session.pending==3 then
        local capacity=r.gmem_read(DB.base+10)==84 and 84 or 80
        if session.capacity and session.capacity~=capacity then error("Pattern bank changed during transfer",0) end
        session.capacity=capacity
        if session.target and #session.target.records>capacity+1 then
            error("Update the sequencer to load a set with Turn patterns.",0)
        end
    end
    local count=session.capacity+1
    if session.phase=="capture" then
        session.meterCapable=r.gmem_read(DB.base+11)==71542
        local n=r.gmem_read(DB.base+4)
        local epoch=r.gmem_read(DB.base+5)
        if not valid_number(n,1,DB.maxvalues) or n%1~=0 then error("Invalid pattern transfer size",0) end
        if session.epoch~=nil and session.epoch~=epoch then error("Pattern state changed during transfer; retry manually.",0) end
        session.epoch=epoch
        local parts={}
        for i=0,n-1 do parts[i+1]=string.pack("<d",r.gmem_read(DB.data+i)) end
        local blob=table.concat(parts)
        DB.values(blob,session.record,session.t.kind=="CELLFX",session.t.kind=="SOUNDGRID")
        session.records[session.record+2]=blob
        bank_session_ui(DB,session,2,(session.record+2)/(session.target and 2*count or count))
        r.gmem_write(DB.base,0)
        if session.record<session.capacity-1 then
            session.record=session.record+1;DB.send(session,1,session.record);return
        end
        if DB.kit(session.t)~=session.kit then error("Drum map changed during transfer; retry manually.",0) end
        if session.backup then session.complete=true;return end
        -- A manual Save All is independent of automatic recovery storage.
        if session.savepath then bank_session_ui(DB,session,4,1);DB.write_manual(session.savepath,DB.pack_set(session)) end
        if not session.target then DB.finish(session);return end
        if session.target.kit~=session.kit and session.switch_kit==nil then
            session.target=DB.remap_set(session.target,session)
        end
        -- Begin staged load after validated capture for kit remapping.
        if r.GetPlayStateEx(session.project)~=0 then error("Transport started; pattern set was not loaded.",0) end
        session.phase="stage";session.record=-1
        bank_session_ui(DB,session,3,.5)
        DB.send(session,3,-1);return
    end
    r.gmem_write(DB.base,0)
    if session.pending==6 then
        if session.switch_kit~=nil and DB.find_kit(session.t,session.target.kit)~=session.switch_kit then error("Saved drum map disappeared during commit.",0) end
        if session.switch_kit~=nil and math.floor(r.TrackFX_GetParam(session.t.track,locate(session.t),9)+.5)~=session.switch_kit then error("Patterns committed, but the drum map selection was not confirmed.",0) end
        r.MarkProjectDirty(session.project)
        if session.loading then session.committed=true else DB.finish(session) end
        return
    end
    if session.pending==3 then
        if r.gmem_read(DB.base+5)~=session.epoch then error("Pattern state changed before load; no patterns were changed.",0) end
        session.record=-1
    else session.record=session.record+1 end
    if r.GetPlayStateEx(session.project)~=0 or DB.kit(session.t)~=session.kit then error("Transport or kit changed during load; no staged load was committed.",0) end
    bank_session_ui(DB,session,3,(count+session.record+1)/(2*count))
    if session.record<session.capacity then
        local blob=session.target.records[session.record+2]
        if not blob and session.record>=80 and #session.target.records==81 then
            blob=string.pack("<ddddddd",0,-1,-1,-1,0,0,0) -- v1 sets predate Turn
        end
        DB.send(session,4,session.record,assert(blob))
    else
        if session.switch_kit~=nil and DB.find_kit(session.t,session.target.kit)~=session.switch_kit then
            error("The saved kit is no longer available. No staged load was committed.",0)
        end
        bank_session_ui(DB,session,4,1)
        DB.send(session,6,-1)
    end
end
function DB.tick()
    local r=reaper
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    local now=r.time_precise()
    r.gmem_write(DB.base+8,now)
    local project=r.EnumProjects(-1,"")
    if DB.project~=project then
        if DB.active then DB.abort("Project changed; transfer cancelled.") end
        DB.project=project;DB.poll=0;r.gmem_write(DB.base,0)
    end
    if DB.active then if not bulk_dialog.tick(DB) then DB.advance(DB.active) end;return end
    if now<DB.poll then return end
    DB.poll=now+.1
    -- No inventory scan on the idle path. Validate the exact target only
    -- once a real request arrives.
    for id=1,512 do
        local addr=DB.slot(id)
        local cmd=r.gmem_read(addr+2)
        if (cmd==1 or cmd==2) and now-r.gmem_read(addr+3)>=.12 then
            local key=r.gmem_read(REG_BASE+id)
            r.gmem_write(addr+2,0)
            if key>0 and key==r.gmem_read(addr) and key==r.gmem_read(REG_BASE+id)
                and math.abs(now-r.gmem_read(addr+1))<3
                and math.abs(now-r.gmem_read(addr+3))<5 then
                local inventory,counts=scan(project,true,true)
                if inventory and counts[id]==1 then
                    for _,t in ipairs(inventory) do
                        if (t.kind=="DRUM" or t.kind=="STEP") and t.id==id and locate(t)~=nil then bulk_dialog.start(DB,DB.begin,project,t,cmd,key);return end
                    end
                end
            end
            bank_ui(DB,id,r.gmem_read(addr),7,0,cmd)
        end
    end
end
-- Arp full sets are independent of drum sets and retain the target's MIDI routing.
-- 128 internal slots, including empty/inherited slots and explicit silence.
local AB={base=6700000,data=6704096,sig="N2N_ARP_SET 1\n",poll=0,serial=0}
function AB.slot(id) return AB.base+32+(id-1)*4 end
function AB.mode(t)
    local fx=locate(t)
    if fx==nil then error("Arp no longer exists",0) end
    local mode=math.floor(reaper.TrackFX_GetParam(t.track,fx,13)+.5)
    if not ARP_MODES[mode] then error("Invalid Arp mode",0) end
    return mode
end
function AB.values(blob,record)
    if record~=-1 then return DB.values(blob,record) end
    if #blob~=777*8 then error("Invalid Arp global record size",0) end
    local a={}
    for i=1,#blob,8 do
        local v=string.unpack("<d",blob,i)
        if not valid_number(v,-1000000,1000000) then error("Invalid Arp setting",0) end
        a[#a+1]=v
    end
    local ranges={{1,127},{0,25},{0,4},{1,4},{0,100},{0,1},{1,127},{0,100},{0,2}}
    for i,range in ipairs(ranges) do
        if not valid_number(a[i],range[1],range[2]) then error("Invalid Arp global setting",0) end
    end
    if a[3]%1~=0 or a[4]%1~=0 or a[6]%1~=0 or a[9]%1~=0 then error("Invalid Arp discrete setting",0) end
    for row=1,128 do
        local function v(group) return a[9+group*128+row] end
        if not valid_number(v(0),0,1) or not valid_number(v(1),0,1)
            or not valid_number(v(2),-1,100) or not valid_number(v(3),-1,100)
            or not valid_number(v(4),-1,127) then error("Invalid Arp row setting",0) end
    end
    return a
end
function AB.pack(records)
    local out={AB.sig}
    for i=1,129 do out[#out+1]=string.pack("<s4",records[i]) end
    return table.concat(out)
end
function AB.unpack(data)
    if data:sub(1,#AB.sig)~=AB.sig then error("Not an N2N Arp pattern set",0) end
    local records,pos={},#AB.sig+1
    for i=1,129 do
        local blob;blob,pos=string.unpack("<s4",data,pos)
        AB.values(blob,i-2)
        records[i]=blob
    end
    if pos~=#data+1 then error("Unexpected data in Arp pattern set",0) end
    return records
end
function AB.send(s,op,record,blob)
    local r=reaper
    if r.gmem_read(AB.base)~=0 then error("Arp-set transfer mailbox is occupied",0) end
    local a=blob and AB.values(blob,record)
    if op==1 then r.gmem_write(AB.base+11,0) end
    if a and record>=0 and a[1]>=8 and not s.meterCapable then
        error("Update this sequencer before restoring a meter-aware bank.",0)
    end
    if a then for i,v in ipairs(a) do r.gmem_write(AB.data+i-1,v) end end
    r.gmem_write(AB.base+1,s.id);r.gmem_write(AB.base+2,s.key)
    r.gmem_write(AB.base+3,record);r.gmem_write(AB.base+4,a and #a or 0)
    r.gmem_write(AB.base+5,0);r.gmem_write(AB.base+6,s.token)
    s.pending=op;s.deadline=r.time_precise()+5
    r.gmem_write(AB.base,op)
end
function AB.abort(message)
    local r=reaper
    local s=AB.active
    if s and r.gmem_read(AB.base+6)==s.token then r.gmem_write(AB.base,0) end
    AB.dialog_co=nil;AB.dialog=nil
    if s then bank_end(AB,s,7) end
    if s then r.MB(tostring(message),"Arp Pattern Set",0) end
end
function AB.begin(project,t,key,cmd)
    local r=reaper
    AB.serial=AB.serial+1
    local s={project=project,t=t,id=t.id,key=key,token=math.floor(r.time_precise()*1000)%1000000000+AB.serial,
        phase="capture",record=-1,records={},cmd=cmd}
    AB.active=s
    bank_session_ui(AB,s,1,0)
    s.mode=AB.mode(t)
    if r.GetPlayStateEx(project)~=0 then error("Stop playback before saving or loading an entire Arp pattern set.",0) end
    local root=r.GetResourcePath().."/Data/AHS_Music_Tech/Arp/Pattern Sets"
    local dir=root.."/"..ARP_MODES[s.mode]
    r.RecursiveCreateDirectory(dir,0)
    if cmd==1 then
        local ok,name=bulk_dialog.ask(s,"Save All Arp Patterns","Pattern set name",nil,"My Arrangement")
        if not ok then bank_end(AB,s,6);return end
        name=name:match("^%s*(.-)%s*$")
        if name=="" or name=="." or name==".." or name:find("[/\\:*?\"<>|%c]") then error("Invalid Arp set name",0) end
        if name:sub(-9):lower()~=".n2arpset" then name=name..".n2arpset" end
        s.path=dir.."/"..name
        local f=io.open(s.path,"rb")
        if f then f:close();if bulk_dialog.ask(s,"Replace Arp Pattern Set","Replace the existing Arp set?",{{"Replace",6},{"Cancel",7}})~=6 then bank_end(AB,s,6);return end end
    else
        local ok,path=browse_pattern_file(dir,"Load All Arp Patterns",".n2arpset")
        if not ok then bank_end(AB,s,6);return end
        s.target=AB.unpack(DB.read(path,70000000))
        local targetmode=AB.values(s.target[1],-1)[9]
        local prompt="Replace all Arp patterns and musical settings? Save your project first if you want to keep the current arrangement."
        if targetmode~=s.mode then
            prompt="Saved mode: "..ARP_MODES[targetmode].."\nCurrent mode: "..ARP_MODES[s.mode].."\n\nSwitch to the saved mode and load all patterns? Save your project first if you want to keep the current arrangement."
        end
        if bulk_dialog.ask(s,"Load All Arp Patterns",prompt,{{"Load",6},{"Cancel",7}})~=6 then bank_end(AB,s,6);return end
    end
    if r.EnumProjects(-1,"")~=project then error("Project changed before Arp transfer.",0) end
    if r.GetPlayStateEx(project)~=0 or AB.mode(t)~=s.mode then error("Transport or mode changed before Arp transfer.",0) end
    bank_session_ui(AB,s,2,0)
    r.gmem_write(AB.base+8,r.time_precise())
    AB.send(s,1,-1)
end
function AB.advance(s)
    local r=reaper
    local fx=locate(s.t)
    local a=AB.slot(s.id)
    if r.EnumProjects(-1,"")~=s.project or fx==nil or r.gmem_read(REG_BASE+s.id)~=s.key
        or math.floor(r.TrackFX_GetParam(s.t.track,fx,4)+.5)~=s.id
        or r.gmem_read(a)~=s.key or math.abs(r.time_precise()-r.gmem_read(a+1))>4 then error("Arp became unavailable during transfer.",0) end
    local op=r.gmem_read(AB.base)
    if r.gmem_read(AB.base+6)~=s.token then error("Arp-set transfer ownership changed.",0) end
    if op==-1 then error("Arp rejected the pattern-set operation; no staged load was committed.",0) end
    local expected=s.pending==1 and 2 or s.pending==6 and 7 or 5
    if op~=expected then
        if r.time_precise()>s.deadline then error("Arp-set transfer timed out. Enable FX processing while stopped and retry.",0) end
        return
    end
    if s.pending==6 then
        r.gmem_write(AB.base,0);r.MarkProjectDirty(s.project)
        if s.loading then s.committed=true else bank_end(AB,s,5) end
        return
    end
    if r.GetPlayStateEx(s.project)~=0 or AB.mode(s.t)~=s.mode then error("Transport or mode changed during Arp transfer; operation cancelled.",0) end
    if s.phase=="capture" then
        s.meterCapable=r.gmem_read(AB.base+11)==71542
        local n,epoch=r.gmem_read(AB.base+4),r.gmem_read(AB.base+5)
        if not valid_number(n,1,65543) or n%1~=0 then error("Invalid Arp transfer size",0) end
        if s.epoch and epoch~=s.epoch then error("Arp state changed during capture; operation cancelled.",0) end
        s.epoch=epoch
        local parts={}
        for i=0,n-1 do parts[i+1]=string.pack("<d",r.gmem_read(AB.data+i)) end
        local blob=table.concat(parts)
        AB.values(blob,s.record)
        s.records[s.record+2]=blob
        bank_session_ui(AB,s,2,(s.record+2)/(s.target and 258 or 129))
        r.gmem_write(AB.base,0)
        if s.record<127 then s.record=s.record+1;AB.send(s,1,s.record);return end
        if s.backup then s.complete=true;return end
        if s.path then bank_session_ui(AB,s,4,1);DB.write_manual(s.path,AB.pack(s.records));bank_end(AB,s,5);return end
        s.phase="stage";s.record=-1;bank_session_ui(AB,s,3,.5);AB.send(s,3,-1);return
    end
    r.gmem_write(AB.base,0)
    if s.pending==3 then
        if r.gmem_read(AB.base+5)~=s.epoch then error("Arp state changed before load; no patterns changed.",0) end
        s.record=-1
    else s.record=s.record+1 end
    bank_session_ui(AB,s,3,(129+s.record+1)/258)
    if s.record<=127 then AB.send(s,4,s.record,s.target[s.record+2])
    else bank_session_ui(AB,s,4,1);AB.send(s,6,-1) end
end
function AB.tick()
    local r=reaper
    local now=r.time_precise()
    local project=r.EnumProjects(-1,"")
    if AB.active then if not bulk_dialog.tick(AB) then AB.advance(AB.active) end;return end
    if DB.active then return end
    if now<AB.poll then return end
    AB.poll=now+.1
    -- Fast idle path: look only at pending request slots, scan tracks on demand.
    for id=1,512 do
        local a=AB.slot(id)
        local cmd=r.gmem_read(a+2)
        if (cmd==1 or cmd==2) and now-r.gmem_read(a+3)>=.12 then
            local key=r.gmem_read(a)
            r.gmem_write(a+2,0)
            if key>0 and key==r.gmem_read(a) and key==r.gmem_read(REG_BASE+id)
                and math.abs(now-r.gmem_read(a+1))<4
                and math.abs(now-r.gmem_read(a+3))<5 then
                local inventory,counts=scan(project,true,true)
                if inventory and counts[id]==1 then
                    for _,t in ipairs(inventory) do
                        if t.kind=="ARP" and t.id==id and locate(t)~=nil then bulk_dialog.start(AB,AB.begin,project,t,key,cmd);return end
                    end
                end
            end
            bank_ui(AB,id,r.gmem_read(a),7,0,cmd)
        end
    end
end
transfer_busy=function()
    local r=reaper
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    return DB.active~=nil or AB.active~=nil or r.gmem_read(DRUM_LIB)~=0 or r.gmem_read(ARP_LIB)~=0 or r.gmem_read(STEP_LIB)~=0
end
local transfer_poll=-math.huge
local transfer_initialized=false
local function reset_bulk_bank(bank)
    local r=reaper
    local b=bank.base
    local id,key,phase=r.gmem_read(b+16),r.gmem_read(b+17),r.gmem_read(b+18)
    if phase>=1 and phase<=4 then
        if id>=1 and id<=512 and id%1==0 then
            local a=bank.slot(id)
            if r.gmem_read(a)==key then r.gmem_write(a+2,0) end
            bank_ui(bank,id,key,7,0,r.gmem_read(b+20))
        else r.gmem_write(b+18,0) end
    end
    r.gmem_write(b,0)
end
-- Capture a verified recovery copy before any restore staging or commits.
do
    local r=reaper
    local extensions={ARP=".n2arpset",DRUM=".n2drumset",STEP=".n2stepset",CELLFX=".n2cellset",SOUNDGRID=".n2sgset"}
    local function check(ok,msg) if not ok then error(msg,0) end end
    local function clean(s) return (tostring(s):gsub("[%c]"," ")) end
    local function write(job,name,data)
        local path=job.temp.."/"..name
        DB.write_new(path,data)
        local copy=DB.read(path,#data)
        check(copy==data,"Could not verify "..name)
        return copy
    end
    local function identity(job)
        check(r.EnumProjects(-1,"")==job.project and r.N2N_DraftContextV1()
            and r.GetExtState("N2N_CORE_DRAFT_V1","context")==job.stamp,"Project changed.")
        check(r.GetPlayStateEx(job.project)==0,"Stop playback before backing up patterns.")
        check(job.revision==r.GetProjectStateChangeCount(job.project),"Project changed during backup. Please retry.")
    end
    local function available(t,bank,key)
        local a=bank.slot(t.id)
        check(locate(t)~=nil and key>0 and r.gmem_read(REG_BASE+t.id)==key and r.gmem_read(a)==key
            and math.abs(r.time_precise()-r.gmem_read(a+1))<4,
            "Enable processing for "..t.name.." and retry.")
    end
    local emptyProject="No N2N sequencer tracks found. Add Arp, Drum Arranger, Step, Cell FX or SoundGrid first."
    local function sources(path)
        path=path:gsub("\\","/")
        local dir=path:match("^(.*)/Manifest%.tsv$")
        check(dir and not dir:match("%.partial$"),"Choose Manifest.tsv from a completed backup.")
        local raw=DB.read(path,2097152):gsub("\r\n","\n")
        local lines={}
        for line in raw:gmatch("([^\n]*)\n") do lines[#lines+1]=line end
        local count=tonumber((lines[4] or ""):match("^Banks\t(%d+)$"))
        local chart=lines[5]=="Chart\tChart.txt"
        local header=chart and 6 or 5
        check(lines[1]=="N2N Pattern Backup 1" and raw:sub(-1)=="\n" and count and count>=1 and count<=512
            and #lines==header+count and lines[header]:match("^File\tTrack\tName\tTrack GUID\tFX GUID\t"),"Invalid backup manifest.")
        local rows,seen={},{}
        for i=1,count do
            local file,tr,name,tg,fg,id,mode,sections,steps=lines[header+i]:match(
                "^([^\t]+)\t(%d+)\t([^\t]*)\t([^\t]+)\t([^\t]+)\t(%d+)\t([^\t]*)\t(%d+)\t(%d+)$")
            local kind=file and file:match("^%d+%-(%u+)%-")
            check(extensions[kind] and not seen[fg] and file==("%02d-%s-%d"):format(i,kind,tonumber(id))..extensions[kind],
                "Invalid or duplicate pattern set in manifest.")
            seen[fg]=true
            rows[i]={file=file,track=tg,fx=fg,kind=kind,name=name,mode=mode,sections=tonumber(sections),steps=tonumber(steps),
                label=(tr=="0" and "Master" or tr.."  "..name).."  ("..kind..(mode~="" and " / "..mode or "")..")"}
        end
        return rows,dir,chart,raw
    end
    local function destinations()
        local p=r.EnumProjects(-1,"")
        local inventory,counts=scan(p,true,true)
        check(inventory,export.InventoryError)
        local targets={}
        for _,t in ipairs(inventory) do
            if extensions[t.kind] then
                local mode=t.kind=="ARP" and ARP_MODES[AB.mode(t)] or DB.kit(t)
                targets[#targets+1]={fx=t.guid,track=r.GetTrackGUID(t.track),kind=t.kind,mode=mode,name=t.name,
                    label=("%s  (%s / %s, ID %d)"):format(t.master and "Master" or t.number.."  "..t.name,t.kind,mode,t.id)}
            end
        end
        check(#targets>0,emptyProject)
        return targets
    end
    function export.PatternDestinations()
        return pcall(destinations)
    end
    function export.BrowsePatternBackup(dir)
        r.RecursiveCreateDirectory(dir,0)
        return browse_pattern_file(dir,"Choose Manifest.tsv from a pattern backup",".tsv")
    end
    function export.ReviewPatternBackup(path,withChart)
        local rows,_,chart,raw=sources(path)
        check(not withChart or chart,"This backup contains patterns only. Choose Restore Pattern Backup.")
        local targets=destinations()
        local taken={}
        -- Reserve exact GUIDs before suggesting unique name and mode matches.
        local function eligible(v,t,pass)
            if v.kind~=t.kind then return false end
            if pass==1 then return v.fx==t.fx and v.track==t.track end
            if pass==2 then return v.name==t.name and v.mode==t.mode end
            return v.mode==t.mode
        end
        for pass=1,3 do
            local candidates,uses={},{}
            for _,v in ipairs(rows) do
                if not v.to then
                    for _,t in ipairs(targets) do
                        if not taken[t] and eligible(v,t,pass) then
                            uses[t]=(uses[t] or 0)+1
                            if candidates[v]==nil then candidates[v]=t else candidates[v]=false end
                        end
                    end
                end
            end
            for v,t in pairs(candidates) do
                if t and uses[t]==1 then v.to=t;taken[t]=true end
            end
        end
        return {rows=rows,targets=targets,raw=raw}
    end
    local function prepare(job,restore)
        local rows,dir,chart,raw=sources(restore.path)
        local plan=restore.plan
        if plan then check(raw==plan.raw,"Backup changed. Review the tracks again.") end
        local byFX,selected={},{}
        for _,s in ipairs(job.items) do byFX[s.t.guid]=s end
        for i,v in ipairs(rows) do
            local to=plan and plan.rows[i].to
            if not plan then to=v end
            if to then
                local s=byFX[to.fx]
                check(s and r.GetTrackGUID(s.t.track)==to.track and v.kind==s.t.kind,"A track or sequencer does not match this project.")
                byFX[to.fx]=nil
                local t=s.t
                local arp=s.bank==AB
                if plan then
                    local mode=arp and ARP_MODES[AB.mode(t)] or DB.kit(t)
                    check(mode==to.mode and t.name==to.name,"A destination changed. Review the tracks again.")
                end
                local bytes=DB.read(dir.."/"..v.file,arp and 70000000 or 45000000)
                s.target=arp and AB.unpack(bytes) or DB.unpack_set(bytes,t.kind=="STEP",t.kind=="CELLFX",t.kind=="SOUNDGRID")
                local records=arp and s.target or s.target.records
                local n=0
                for j=2,#records do n=n+string.unpack("<d",records[j],49) end
                check(v.sections==#records-1 and n==v.steps,"Backup contents differ from the manifest.")
                if not arp and s.target.kit~=DB.kit(t) then
                    if r.gmem_read(DB.base+3120+s.id)==s.key then s.switch_kit=DB.find_kit(t,s.target.kit) end
                    check(s.switch_kit~=nil,"Select the saved kit for "..t.name.." before restoring.")
                end
                selected[#selected+1]=s
            end
        end
        check(#selected>0,"Choose at least one matching sequencer track.")
        job.items=selected
        job.skipped=#rows-#selected
        if restore.prepareChart then
            check(chart,"This backup contains patterns only. Choose Restore Pattern Backup.")
            job.applyChart=restore.prepareChart(DB.read(dir.."/Chart.txt",2097152))
        end
        job.restore=true
    end
    local function restoreNext(job,s)
        local bank=s.bank
        if not s.loading then
            check(not transfer_busy(),"Another transfer started.")
            available(s.t,bank,s.key)
            if bank==AB then check(AB.mode(s.t)==s.mode,"Arp mode changed.")
            else check(DB.kit(s.t)==s.kit,"Kit changed.") end
            s.loading=true
            s.phase="stage"
            s.record=-1
            s.cmd=2
            bank.active=s
            bank.send(s,3,-1)
        else
            bank.advance(s)
            if s.committed then
                bank.active=nil
                s.target=nil
                job.i=job.i+1
                job.revision=r.GetProjectStateChangeCount(job.project)
            end
        end
    end
    local function start(job,chart,restore)
        check(not render_co and not transfer_busy(),"Finish the current operation first.")
        for _,bank in ipairs({DB,AB}) do
            local phase=r.gmem_read(bank.base+18)
            check((phase<1 or phase>4) and r.gmem_read(bank.base)==0,"Finish the current pattern transfer first.")
        end
        local p,path=r.EnumProjects(-1,"")
        check(p and r.N2N_DraftContextV1(),"No active project.")
        job.project=p
        job.stamp=r.GetExtState("N2N_CORE_DRAFT_V1","context")
        job.revision=r.GetProjectStateChangeCount(p)
        identity(job)
        local list,counts=scan(p,true,true)
        check(list,export.InventoryError)
        local wanted,total=nil,0
        if restore and restore.plan then
            wanted={}
            for _,v in ipairs(restore.plan.rows) do if v.to then wanted[v.to.fx]=true end end
        end
        for _,t in ipairs(list) do
            if extensions[t.kind] then total=total+1 end
            if extensions[t.kind] and (not wanted or wanted[t.guid]) then
                check(t.id>=1 and t.id<=512 and counts[t.id]==1,"Resolve the ID conflict on "..t.name.." first.")
                local bank=t.kind=="ARP" and AB or DB
                local key=r.gmem_read(REG_BASE+t.id)
                available(t,bank,key)
                job.items[#job.items+1]={t=t,project=p,bank=bank,id=t.id,key=key,phase="capture",record=-1,cmd=1,records={}}
            end
        end
        check(total>0,emptyProject)
        check(#job.items>0,"Choose at least one available sequencer track.")
        job.total=total
        if restore then prepare(job,restore) end
        local song=(path or ""):match("([^/\\]+)%.[Rr][Pp][Pp]$") or "Untitled"
        local name=song:gsub('[<>:"/\\|?*%c]',"_")
        job.path=r.GetResourcePath().."/Data/Numbers2Notes/Pattern Backups/"..name.." "..os.date("%Y-%m-%d %H-%M-%S").." "..DB.safe_id(r.genGuid()):sub(1,8)
        job.temp=job.path..".partial"
        r.RecursiveCreateDirectory(job.temp,0)
        job.lines={"N2N Pattern Backup 1",clean(song),os.date("%Y-%m-%d %H:%M:%S"),"Banks\t"..#job.items}
        if chart then
            write(job,"Chart.txt",chart())
            job.hasChart=true
            job.lines[#job.lines+1]="Chart\tChart.txt"
        end
        job.lines[#job.lines+1]="File\tTrack\tName\tTrack GUID\tFX GUID\tSlot\tMode or kit\tSections\tStored steps"
        -- Reserve the existing bulk UI lock without claiming an individual FX.
        bank_ui(DB,0,0,2,0,1)
        DB.backup=job
    end
    local function finish(job,message)
        if DB.backup==job and r.gmem_read(DB.base+16)==0 then bank_ui(DB,0,0,0,0,0) end
        DB.backup=nil
        export.BackupRunning=false
        export.BackupStatus=nil
        export.BackupFraction=nil
        job.report(message,job.success)
    end
    function export.BackUpPatterns(chart,report,restore)
        if DB.backup then return end
        local job={items={},i=1,report=report}
        local ok,err=pcall(start,job,chart,restore)
        if not ok then finish(job,(restore and "Restore stopped. " or "Pattern backup stopped. ")..tostring(err));return end
        export.BackupRunning=true
        export.BackupFraction=0
        export.BackupStatus=restore and "Backing up current patterns..." or "Preparing pattern backup..."
    end
    local function save(job,s)
        local t=s.t
        local file=("%02d-%s-%d"):format(job.i,t.kind,t.id)..extensions[t.kind]
        local arp=s.bank==AB
        local raw=arp and AB.pack(s.records) or DB.pack_set(s)
        local bytes=write(job,file,raw)
        local records=arp and AB.unpack(bytes) or DB.unpack_set(bytes,t.kind=="STEP",t.kind=="CELLFX",t.kind=="SOUNDGRID").records
        local steps=0
        for i=2,#records do steps=steps+string.unpack("<d",records[i],49) end
        job.lines[#job.lines+1]=table.concat({file,t.number,clean(t.name),r.GetTrackGUID(t.track),t.guid,t.id,
            clean(arp and ARP_MODES[s.mode] or s.kit),#records-1,math.floor(steps)},"\t")
        s.records=nil
        job.i=job.i+1
    end
    local function advance(job)
        identity(job)
        check(r.gmem_read(DB.base+16)==0 and r.gmem_read(DB.base+18)==2,"Transfer lock changed.")
        local s=job.items[job.i]
        local part=s and (s.record+1)/(s.bank==AB and 129 or (s.capacity or 80)+1) or 0
        local f=(job.i-1+part)/#job.items
        export.BackupFraction=job.restore and ((job.restoring and 1 or 0)+f)/2 or f
        bank_ui(DB,0,0,2,export.BackupFraction,1)
        if not s then
            local list,counts=scan(job.project,true,true)
            check(list,export.InventoryError)
            local n=0
            for _,t in ipairs(list) do if extensions[t.kind] then n=n+1 end end
            check(n==job.total,"Sequencer count changed.")
            for _,v in ipairs(job.items) do
                available(v.t,v.bank,v.key)
                check(counts[v.id]==1,"Sequencer ID changed.")
            end
            if job.restoring then
                if job.applyChart then job.applyChart() end
                job.success=true
                finish(job,"Loaded "..#job.items.." pattern banks"..(job.applyChart and " and chart" or "")..
                    ". Skipped "..job.skipped..". Recovery copy:\n"..job.path)
                return
            end
            write(job,"Manifest.tsv",table.concat(job.lines,"\n").."\n")
            check(os.rename(job.temp,job.path),"Could not finalize the backup folder.")
            export.LastPatternBackup=job.path
            if job.restore then
                job.restoring=true
                job.i=1
                return
            end
            job.success=true
            finish(job,"Verified "..n.." pattern banks"..(job.hasChart and " and saved the editable chart (Chart.txt)" or " (patterns only)")..".\n"..job.path)
            return
        end
        local bank=s.bank
        if job.restoring then
            export.BackupStatus=("Restoring %d/%d   %s"):format(job.i,#job.items,s.t.kind)
            restoreNext(job,s)
            return
        end
        export.BackupStatus=("Backing up %d/%d   %s"):format(job.i,#job.items,s.t.kind)
        if not s.token then
            available(s.t,bank,s.key)
            check(not transfer_busy(),"Another pattern transfer started.")
            bank.serial=bank.serial+1
            s.token=math.floor(r.time_precise()*1000)%1000000000+bank.serial
            if bank==AB then s.mode=AB.mode(s.t) else s.kit=DB.kit(s.t) end
            s.backup=true
            bank.active=s
            bank.send(s,1,-1)
        else
            bank.advance(s)
            if s.complete then
                bank.active=nil
                save(job,s)
            end
        end
    end
    function DB.tickBackup()
        local job=DB.backup
        local ok,err=pcall(advance,job)
        if not ok then
            local s=job.items[job.i]
            if s and s.bank.active==s then
                local b=s.bank.base
                if r.gmem_read(b+6)==s.token then r.gmem_write(b,0) end
                s.bank.active=nil
            end
            if job.restoring then
                finish(job,"Restore interrupted. Some banks may have changed. "..tostring(err).."\nRecovery copy: "..job.path)
            else
                finish(job,"Pattern backup incomplete. "..tostring(err))
            end
        end
    end
end
function export.ServiceDrumPatternSets()
    local r=reaper
    local now=r.time_precise()
    if not DB.active and not AB.active and now-transfer_poll<.03 then return end
    transfer_poll=now
    r.gmem_attach("N2N_Ecosystem_RSKennedy")
    if not transfer_initialized then
        reset_bulk_bank(DB);reset_bulk_bank(AB)
        transfer_initialized=true
    end
    r.gmem_write(AB.base+8,now)
    r.gmem_write(AB.base+22,3);r.gmem_write(DB.base+22,3)
    -- Expire a request whose instance disappeared before the host could claim it.
    for _,bank in ipairs({DB,AB}) do
        local b=bank.base
        if not bank.active and r.gmem_read(b+18)==1 and now-r.gmem_read(b+21)>5 then
            reset_bulk_bank(bank)
        end
    end
    if DB.backup then
        r.gmem_write(DB.base+8,now)
        DB.tickBackup()
        return
    end
    -- Serialize the two bulk transfers. Both heartbeats remain live.
    if AB.active then
        r.gmem_write(DB.base+8,r.time_precise())
    else
        local ok,err=pcall(DB.tick)
        if not ok then
            if DB.active then DB.abort(err)
            else DB.poll=r.time_precise()+1 end
        end
    end
    local ok,err=pcall(AB.tick)
    if not ok then
        if AB.active then AB.abort(err)
        else AB.poll=r.time_precise()+1 end
    end
end


-- Drum map is authoritative. Do not monitor instrument preset changes or
-- set a Drum Arranger FX preset: that could replace all serialized patterns.
local kit_sync={pending={}}
function kit_sync.map_name(track,fx)
    local ok,name=reaper.TrackFX_GetFormattedParamValue(track,fx,9,"")
    if not ok then return "" end
    return (name or ""):gsub("\\","/"):match("([^/]+)$") or ""
end
-- Canonical, version-independent drum families used by imports and both selectors.
local drum={alias={},families={},installed=nil,choices={},association_section="N2N_DrumMapAssociations"}
for _,f in ipairs({
 {"MONSTER Drums","monsterdrums","monsterdrum"},{"Drum8","drum8"},{"Drumtastic","drumtastic"},
 {"Dum Drums","dumdrums","dumdrum","dd101","saikedumdrums","saikedumdrum","saikedrums","saikedumdrumsdd101","saikedumdrumdd101","dumdrumsdd101","dd101dumdrums"},
 {"MT-PowerDrumKit","mtpowerdrumkit","mtpowerdrumkit2","mtpowerdrumkit3"},
 {"EZDrummer","ezdrummer","ezdrummer2","ezdrummer3"},{"Pro Punk Drums","propunkdrums"},
 {"SSD5","ssd5","stevenslatedrums5"},{"Roland SRX","rolandsrx"},{"Spitfire LABS","spitfirelabs","labs"},
 {"AVL Drumkits","avldrumkits","avldrumkit"},{"Busk Stop","buskstop","buskstopbychmaha"},
 {"Captain's Kit","captainskit","captainskitbychmaha"},{"Goldibops","goldibops","goldibop","goldibopsbychmaha"},{"Led Head","ledhead","ledheadbychmaha"},
 {"Kick Back","kickback"},{"Dr. Nine","drnine","dr9","drninedrum","drninedrumsynthesizer"},
 {"Scoring Synth","scoringsynth"},{"Tukan PADS","tukanpads","pads","padstukan","padstukanstudios"},{"General","general"}
}) do
 drum.families[#drum.families+1]=f[1]
 for i=2,#f do drum.alias[f[i]]=f[1] end
end
function drum.display_name(s)
 -- REAPER appends the JSFX source path in square brackets. Strip only a
 -- trailing JSFX path, not bracketed text that belongs to an instrument name.
 return (s or ""):gsub("%s*%[[^%]]-%.[Jj][Ss][Ff][Xx]%]%s*$","")
end
function drum.clean(s)
 s=drum.display_name(s):lower():gsub("^%s+",""):gsub("%s+$","")
 s=s:gsub("^vst3i?%s*:%s*",""):gsub("^vst2i?%s*:%s*",""):gsub("^vsti?%s*:%s*","")
    :gsub("^clapi?%s*:%s*",""):gsub("^aui?%s*:%s*",""):gsub("^js%s*:%s*","")
 s=s:gsub("%b()",""):gsub("%s+by%s+chmaha%s*$",""):gsub("%.jsfx%s*$",""):gsub("%s+$","")
 -- JS effects sometimes expose a repository-relative path as their display name.
 s=s:gsub("\\","/"):match("([^/]+)$") or s
 s=s:gsub("[%s_%-]+version[%.%s]*%d+[%d%.]*%s*$",""):gsub("[%s_%-]+v[%.%s]*%d+[%d%.]*%s*$",""):gsub("%s+%d+[%d%.]*%s*$","")
 return (s:gsub("[^%w]",""))
end
function drum.one_edit(a,b)
 if math.abs(#a-#b)>1 then return false end
 local i,j,e=1,1,0
 while i<=#a and j<=#b do
  if a:sub(i,i)==b:sub(j,j) then i=i+1;j=j+1
  else e=e+1;if e>1 then return false end
   if #a>=#b then i=i+1 end;if #b>=#a then j=j+1 end
  end
 end
 return e+(#a-i+1)+(#b-j+1)==1
end
function drum.family(s,fuzzy)
 local k=drum.clean(s);local f=drum.alias[k]
 if not f and (k:find("saikedrums",1,true) or k:find("saikedumdrums",1,true) or k:find("dumdrumsdd101",1,true)) then f="Dum Drums" end
 if not f and k~="" then
  local remembered=reaper.GetExtState(drum.association_section,"family:"..k)
  if remembered~="" then f=remembered end
 end
 if f or not fuzzy then return f end
 -- Accept a known family followed by a version without whitespace, e.g. MonsterDrumsV3.
 local stripped=k:gsub("v%d+$","")
 if stripped~=k and drum.alias[stripped] then return drum.alias[stripped] end
 if #k<7 then return nil end
 for a,v in pairs(drum.alias) do
  if v~="General" and #a>=7 and drum.one_edit(k,a) then
   if f and f~=v then return nil end;f=v
  end
 end
 return f
end
-- Search the instrument's main text, independent of host decorations.
-- Keep map-prefix parsing exact; this relaxed search is for plugin names only.
function drum.plugin_family(s)
 local exact=drum.family(s)
 if exact and exact~="AVL Drumkits" then return exact end
 local raw=(s or ""):lower()
 local compact=raw:gsub("[^%w]","")
 local found
 for _,f in ipairs(drum.families) do
  if f~="General" and f~="AVL Drumkits" then
   local key=f:lower():gsub("[^%w]","")
   if raw:find(f:lower(),1,true) or compact:find(key,1,true) then
    if found and found~=f then return nil end
    found=f
   end
  end
 end
 if found then return found end
 if exact then return exact end
 -- Distinctive aliases cover alternative spelling and file identifiers.
 for key,f in pairs(drum.alias) do
  if #key>=7 and f~="General" and f~="AVL Drumkits" and compact:find(key,1,true) then
   if found and found~=f then return nil end
   found=f
  end
 end
 return found or drum.family(s,true)
end
function drum.stem(s)
 return ((s or ""):gsub("\\","/"):match("([^/]+)$") or ""):gsub("%.[Tt][Xx][Tt]$","")
end
function drum.split(s)
 local n=drum.stem(s)
 -- Chmaha AVL is a display grouping, not the name of an instrument.
 local grouped=n:match("^[Cc][Hh][Mm][Aa][Hh][Aa]%s+[Aa][Vv][Ll]%s+%-%s+(.+)$")
 if not grouped then
  local rest=n:match("^[Gg][Ee][Nn][Ee][Rr][Aa][Ll]%s+%-%s+(.+)$")
  if rest then grouped=rest:match("^[Cc][Hh][Mm][Aa][Hh][Aa]%s+[Aa][Vv][Ll]%s+%-%s+(.+)$") end
 end
 if grouped then
  local instrument,kit=grouped:match("^(.-) %- (.+)$")
  local f=drum.family(instrument or grouped)
  if f=="Busk Stop" or f=="Captain's Kit" or f=="Goldibops" or f=="Led Head" then
   return f,kit or "Default"
  end
 end
 local p,k=n:match("^(.-) %- (.+)$")
 local f=p and drum.family(p)
 if f=="General" and k then
  -- Recover maps previously imported as General when the entire name is
  -- actually a recognized instrument, without guessing at generic maps.
  local bare=drum.family(k)
  if bare and bare~="General" then return bare,"Default" end
 end
 if f then
  -- Normalize legacy repeated prefixes, including General - Monster Drums V3.
  while true do
   local nextp,nextk=k:match("^(.-) %- (.+)$")
   local nextf=nextp and drum.family(nextp)
   if not nextf or (f~="General" and nextf~=f) then break end
   f=nextf;k=nextk
  end
  return f,k
 end
 local bare=drum.family(n)
 if bare and bare~="General" then return bare,"Default" end
 if n:match("^%[[^%]]+%]%s+%d%d%s+") then return "MONSTER Drums",n end
end
function drum.map_name(s)
 local n=drum.stem(s);local f,k=drum.split(n)
 if f then return f.." - "..k..".txt" end
 if n:lower()=="nashville copy" then return "General - Nashville Numbers.txt" end
 if n:lower()=="ssd5 frees" then return "SSD5 - Frees.txt" end
 f=drum.family(n)
 if f and f~="General" then return f.." - Default.txt" end
 if drum.clean(n):match("^ezdrummer") then return "EZDrummer - "..n..".txt" end
 -- Unknown imports are manual General maps. Recognized prefixes were handled above.
 return "General - "..n..".txt"
end
function drum.dir() return reaper.GetResourcePath().."/Data/AHS_Music_Tech/DrumArranger/MIDINoteNames" end
-- The selected display name is kept readable; known product families retain
-- their canonical spellings. No host type, developer/output labels or versions.
function drum.short_instrument(name)
 local f=drum.plugin_family(name)
 if f and f~="General" then return f end
 local n=drum.display_name(name):gsub("^%s*[%w]+:%s*","")
 n=n:gsub("\\","/"):match("([^/]+)$") or n
 n=n:gsub("%b()",""):gsub("%s+[Bb][Yy]%s+[Cc][Hh][Mm][Aa][Hh][Aa]%s*$",""):gsub("%.[Jj][Ss][Ff][Xx]$","")
 n=n:gsub("[%s_%-]+[Vv][Ee][Rr][Ss][Ii][Oo][Nn][%.%s]*%d+[%d%.]*%s*$","")
 n=n:gsub("[%s_%-]+[Vv][%.%s]*%d+[%d%.]*%s*$","")
 n=n:gsub('[<>:"/\\|%?%*]',' '):gsub("%s+"," "):gsub("^%s+",""):gsub("[%s%.]+$","")
 return n
end
function drum.association(map)
 return reaper.GetExtState(drum.association_section,"map:"..drum.stem(map):lower())
end
function drum.remember_association(map,plugin)
 local r=reaper
 local family=drum.short_instrument(plugin)
 if family=="" then return false,"Could not derive a usable instrument name." end
 local old=drum.stem(map)
 local _,kit=old:match("^(.-) %- (.+)$")
 kit=kit or old
 if kit=="" then return false,"No map name is available." end
 local target=family.." - "..kit..".txt"
 local oldfile=old..".txt"
 local src=io.open(drum.dir().."/"..oldfile,"rb")
 if not src then return false,"Cannot read the original MIDI map: "..oldfile end
 local data=src:read("*a");src:close()
 if not data then return false,"Could not read the original MIDI map." end
 -- Never overwrite a different existing kit or remove a file referenced by
 -- existing REAPER presets/projects. Keep the old name as a compatibility alias.
 if target:lower()~=oldfile:lower() then
  local existing=io.open(drum.dir().."/"..target,"rb")
  if existing then
   local prior=existing:read("*a");existing:close()
   if prior~=data then
    local base=family.." - "..kit
    local i=2
    repeat
     target=base.." ("..i..").txt";i=i+1
     existing=io.open(drum.dir().."/"..target,"rb")
     if existing then
      prior=existing:read("*a");existing:close()
      if prior==data then break end
     end
    until not existing
    if not existing then prior=nil end
   end
   if prior==data then existing=true else existing=nil end
  end
  if not existing then
   local out,err=io.open(drum.dir().."/"..target,"wb")
   if not out then return false,err or "Cannot create associated map." end
   local ok=out:write(data);local closed=out:close()
   if not ok or not closed then os.remove(drum.dir().."/"..target);return false,"Could not write associated map." end
  end
 end
 r.SetExtState(drum.association_section,"family:"..drum.clean(family),family,true)
 r.SetExtState(drum.association_section,"map:"..old:lower(),target,true)
 r.SetExtState(drum.association_section,"map:"..drum.stem(target):lower(),target,true)
 if export.StartDrumCatalog then export.StartDrumCatalog() end
 return true,target
end
function drum.files(dir,ext)
 local out={}
 for i=0,math.huge do local n=reaper.EnumerateFiles(dir,i);if not n or n=="" then break end
  if n:lower():sub(-#ext)==ext then out[#out+1]=n end
 end
 return out
end
-- Older Step releases installed twelve tonal maps. Keep these out of the
-- drum import path even when a user has placed them in REAPER's native folder.
drum.step_map_names={"01 C.txt","02 Db.txt","03 D.txt","04 Eb.txt","05 E.txt","06 F.txt",
 "07 F#.txt","08 G.txt","09 Ab.txt","10 A.txt","11 Bb.txt","12 B.txt"}
drum.step_map_lookup={}
for _,name in ipairs(drum.step_map_names) do drum.step_map_lookup[name:lower()]=true end
function export.ImportDrumNoteNames(checkpoint)
 local r=reaper;local dest=drum.dir();r.RecursiveCreateDirectory(dest,0)
 local exists={}
 for _,n in ipairs(drum.files(dest,".txt")) do exists[drum.map_name(n):lower()]=true;exists[n:lower()]=true end
 local count=0
 -- Root maps win over native maps when both are new; never overwrite migrated maps.
 for _,src in ipairs({r.GetResourcePath().."/Data/AHS_Music_Tech/DrumArranger",r.GetResourcePath().."/MIDINoteNames"}) do
  for _,n in ipairs(drum.files(src,".txt")) do
   if checkpoint then checkpoint() end
   if n:lower()~="read_me_for_kit_info.txt" and not drum.step_map_lookup[n:lower()] then
    local target=drum.map_name(n)
    if not exists[target:lower()] then
     local f=io.open(src.."/"..n,"rb")
     if f then local body=f:read("*a");f:close()
      local out=body and io.open(dest.."/"..target,"wb")
      if out then local ok=out:write(body);local closed=out:close()
       if ok and closed then exists[target:lower()]=true;count=count+1 else os.remove(dest.."/"..target) end
      end
     end
    end
   end
  end
 end
 return count
end
function drum.rank(s)
 local p=s:lower():match("^%s*([^:]+):") or ""
 if p=="clap" or p=="clapi" then return 1 end
 if p=="vst3" or p=="vst3i" then return 2 end
 if p=="vst" or p=="vsti" or p=="vst2" or p=="vst2i" then return 3 end
 if p=="au" or p=="aui" then return 4 end
 return 5
end
function drum.version(s)
 local n=s:lower():gsub("%b()",""):gsub("%s+$","")
 local v=n:match("[%s_%-]+v%s*(%d+[%d%.]*)$") or n:match("[%s_%-]+version%s*(%d+[%d%.]*)$") or n:match("%s+(%d+[%d%.]*)$") or ""
 local t={};for x in v:gmatch("%d+") do t[#t+1]=tonumber(x) end;return t
end
function drum.newer(a,b)
 for i=1,math.max(#a,#b) do local x,y=a[i] or 0,b[i] or 0;if x~=y then return x>y end end
 return false
end
function drum.refresh_installed(checkpoint)
 local best,all={},{}
 for i=0,math.huge do
  local ok,name,ident=reaper.EnumInstalledFX(i);if not ok then break end
  if checkpoint then checkpoint() end
  all[#all+1]={name=name,ident=ident}
  local f=drum.plugin_family(name) or drum.plugin_family(ident)
  local exact=f and (drum.family(name)==f or drum.family(ident)==f)
  if f and f~="General" then
   local x={name=name,rank=drum.rank(name),version=drum.version(name),exact=exact==true};local o=best[f]
   if not o or x.rank<o.rank or (x.rank==o.rank and (drum.newer(x.version,o.version) or (not drum.newer(o.version,x.version) and x.exact and not o.exact))) then best[f]=x end
  end
 end
 drum.installed=best;drum.all_installed=all;return best
end
function export.DrumInstrumentFamily(s) return drum.plugin_family(s) end
function export.CanonicalDrumMapName(s) return drum.map_name(s) end
function export.BestDrumInstrument(s)
 local f=drum.plugin_family(s);local best=drum.installed or {}
 return f and best[f] and best[f].name or nil
end
local function installed_drum_replacement(f)
 local r=reaper
 local saved=r.GetExtState("N2N_DrumInstrumentReplacements",f)
 if saved=="" then return nil end
 for i=0,math.huge do local ok,n=r.EnumInstalledFX(i);if not ok then break end
  if n==saved then return n end
 end
end
-- Search the complete filename against installed FX names first.
function drum.find_filename(map,entries)
 local needle=drum.stem(map):lower()
 if needle=="" then return nil end
 local best
 local function consider(name)
  if not name then return end
  local fmt=name:lower():match("^%s*([^:]+):")
  local instrument=fmt=="vsti" or fmt=="vst3i" or fmt=="vst2i" or fmt=="clapi" or fmt=="aui" or fmt=="lv2i" or fmt=="js" or fmt=="clap"
  if not instrument then return end
  local display=drum.display_name(name):lower()
  if display:find("n2n ",1,true) or display:find("numbers2notes",1,true) then return end
  if not display:find(needle,1,true) then return end
  if not best or drum.rank(name)<drum.rank(best) or
     (drum.rank(name)==drum.rank(best) and drum.newer(drum.version(name),drum.version(best))) then best=name end
 end
 if entries then
  for _,entry in ipairs(entries) do consider(entry.name) end
 else
  for i=0,math.huge do local ok,name=reaper.EnumInstalledFX(i);if not ok then break end;consider(name) end
 end
 return best
end
local function sync_family(map)
 local f,k=drum.split(map)
 if f then return f,k end
 -- A deliberately prefixed map from a newer library can identify a family
 -- even before it has been added to the built-in alias table.
 local p,kit=drum.stem(map):match("^(.-) %- (.+)$")
 if p and p:lower()~="general" then return p,kit end
end
local function is_same_plugin(a,b)
 return (a or ""):lower()==(b or ""):lower() or
  (drum.rank(a or "")==drum.rank(b or "") and drum.clean(a)==drum.clean(b))
end
local function installed_family(f)
 local r=reaper
 local n=export.BestDrumInstrument(f)
 if not n and not drum.installed and not drum.job then drum.refresh_installed();n=export.BestDrumInstrument(f) end
 if n then return n end
 -- Exact normalized matching for a newly introduced instrument family.
 local best
 local wanted=drum.clean(f)
 for i=0,math.huge do local ok,name,ident=r.EnumInstalledFX(i);if not ok then break end
   local known=drum.plugin_family(name) or drum.plugin_family(ident)
  local main=(name or ""):lower()
  local id=(ident or ""):lower()
  local match=known==f or (not known and wanted~="" and
   (main:find(f:lower(),1,true) or id:find(f:lower(),1,true) or drum.clean(name)==wanted or drum.clean(ident)==wanted))
  if match and (not best or drum.rank(name)<drum.rank(best) or
   (drum.rank(name)==drum.rank(best) and drum.newer(drum.version(name),drum.version(best)))) then best=name end
 end
 return best
end
-- Compact, non-executable disk cache. The huge REAPER preset INIs are never
-- rewritten or loaded in full, and are scanned only by a time-sliced job.
drum.revision=0
drum.options={}
drum.cache_ready=false
function drum.cache_path() return drum.dir().."/../DrumLibraryCache-v6.tsv" end
function drum.pack(s)
 return (tostring(s or ""):gsub("%%","%%25"):gsub("\t","%%09"):gsub("\r","%%0D"):gsub("\n","%%0A"))
end
function drum.unpack(s)
 return (s:gsub("%%(%x%x)",function(x)return string.char(tonumber(x,16)) end))
end
function drum.publish(best,lists)
 local options,remaining,added={},{},{}
 local function offer(f)
  local installed=best[f]
  if not installed and (not lists[f] or #lists[f]==0) then return end
  local label=f=="General" and "General maps" or f..(installed and "" or " (maps only)")
  options[#options+1]={selection_label=label,search=installed and installed.name or "",family=f,preset="",pluginsources=0}
  added[f]=true
 end
 for _,f in ipairs(drum.families) do if best[f] and f~="General" then offer(f) end end
 for f in pairs(lists) do if not added[f] then remaining[#remaining+1]=f end end
 table.sort(remaining)
 for _,f in ipairs(remaining) do offer(f) end
 options[#options+1]={selection_label="Select Other...",search="",preset="",pluginsources=0}
 drum.installed=best;drum.choices=lists;drum.options=options
 drum.cache_ready=true;drum.revision=drum.revision+1
end
function drum.load_cache()
 local file=io.open(drum.cache_path(),"rb")
 if not file then return end
 if file:read("*l")~="N2N_DRUM_CACHE_V2" then file:close();return end
 local best,lists={},{}
 for line in file:lines() do
  local kind,a,b,c,d=line:match("^([IP])\t([^\t]*)\t([^\t]*)\t?([^\t]*)\t?(.*)$")
  if kind then
   a,b,c,d=drum.unpack(a),drum.unpack(b),drum.unpack(c),drum.unpack(d)
   if kind=="I" and a~="" and b~="" then best[a]={name=b}
   elseif kind=="P" and a~="" and b~="" then
    lists[a]=lists[a] or {}
    lists[a][#lists[a]+1]={preset=b,map=c~="" and c or nil,selection_label=d}
   end
  end
 end
 file:close();drum.publish(best,lists)
end
function drum.save_cache(best,lists)
 local path=drum.cache_path();local tmp=path..".tmp"
 local f=io.open(tmp,"wb");if not f then return end
 local ok=f:write("N2N_DRUM_CACHE_V2\n")
 for family,x in pairs(best) do
  if ok then ok=f:write("I\t",drum.pack(family),"\t",drum.pack(x.name),"\t\t\n") end
 end
 for family,list in pairs(lists) do
  for _,x in ipairs(list) do
   if ok then ok=f:write("P\t",drum.pack(family),"\t",drum.pack(x.preset),"\t",drum.pack(x.map),"\t",drum.pack(x.selection_label),"\n") end
  end
 end
 local closed=f:close()
 if not ok or not closed then os.remove(tmp);return end
 if not os.rename(tmp,path) then os.remove(path);if not os.rename(tmp,path) then os.remove(tmp) end end
end
-- Scan bounded blocks instead of reading giant Data= lines using file:lines().
-- Preserve only short lines beginning Name=; never assemble serialized data.
function drum.scan_names(path,add,checkpoint)
 local file=io.open(path,"rb");if not file then return end
 local partial,skip="",false
 while true do
  local block=file:read(65536);if not block then break end
  local p=1
  while p<=#block do
   local e=block:find("\n",p,true)
   local last=e and e-1 or #block
   if not skip then
    local len=last-p+1
    if #partial+len<=4096 then partial=partial..block:sub(p,last) else partial="";skip=true end
   end
   if e then
    if not skip and partial:sub(1,5)=="Name=" then add(partial:sub(6):gsub("\r$","")) end
    partial="";skip=false;p=e+1
   else break end
  end
  checkpoint()
 end
 if not skip and partial:sub(1,5)=="Name=" then add(partial:sub(6):gsub("\r$","")) end
 file:close()
end
function drum.build_catalog()
 local deadline=reaper.time_precise()+.003
 local function checkpoint()
  if reaper.time_precise()>=deadline then coroutine.yield();deadline=reaper.time_precise()+.003 end
 end
 export.ImportDrumNoteNames(checkpoint)
 local best=drum.refresh_installed(checkpoint);local lists,seen={},{}
 local function add(f,n,map,kit)
  if not f or n:lower():match("^n2n step%s+%-") then return end
  local key=f.."\0"..n:lower();if seen[key] then return end;seen[key]=true
  local list=lists[f] or {};lists[f]=list
  list[#list+1]={selection_label=kit,preset=n,map=map}
 end
 for _,n in ipairs(drum.files(drum.dir(),".txt")) do
  local associated=drum.association(n)
  local lower=n:lower()
  local usable=not (lower:match("^n2n step%s+%-") or drum.step_map_lookup[lower])
  if usable and lower:match("^general %- ") then
   -- Older imports include chart backups and unrelated text documents.
   local file=io.open(drum.dir().."/"..n,"rb")
   local sample=file and file:read(8192) or ""
   if file then file:close() end
   usable=not sample:find("<Numbers2NotesProject>",1,true) and ("\n"..sample):find("\n[ \t]*%d+%s+[^\r\n ]")
  end
  if usable and (associated=="" or drum.stem(associated):lower()==drum.stem(n):lower()) then
   local f,k=drum.split(n)
   if not f or f=="General" then
    local direct=drum.find_filename(n,drum.all_installed)
    if not direct and f=="General" then direct=drum.find_filename(k,drum.all_installed) end
    if direct then
     f=drum.plugin_family(direct) or drum.stem(n)
     k="Default"
     if not best[f] then best[f]={name=direct,rank=drum.rank(direct),version=drum.version(direct)} end
    end
   end
   add(f or "General",drum.stem(n),n,k or drum.stem(n))
  end
  checkpoint()
 end
 -- Publish installed instruments and maps immediately; user presets follow.
 for _,list in pairs(lists) do table.sort(list,function(a,b)return a.selection_label:lower()<b.selection_label:lower() end) end
 if not drum.cache_ready then
  local snapshot={}
  for f,list in pairs(lists) do snapshot[f]={table.unpack(list)} end
  drum.publish(best,snapshot)
 end
 for _,n in ipairs(drum.files(reaper.GetResourcePath().."/presets",".ini")) do
  if n:lower():match("^js%-") and n:lower():find("n2n drum arranger",1,true) then
   drum.scan_names(reaper.GetResourcePath().."/presets/"..n,function(name)
    local associated=drum.association(name)
    local f,k=drum.split(associated~="" and associated or name)
    if f then
     if associated~="" and drum.stem(associated):lower()~=drum.stem(name):lower() then k=k.." (saved preset)" end
     add(f,name,nil,k)
    end
   end,checkpoint)
  end
 end
 for _,list in pairs(lists) do table.sort(list,function(a,b)return a.selection_label:lower()<b.selection_label:lower() end) end
 drum.publish(best,lists);drum.save_cache(best,lists)
end
function export.StartDrumCatalog()
 if not drum.started then drum.started=true;drum.load_cache() end
 if drum.job then drum.refresh_requested=true;return end
 drum.job=coroutine.create(drum.build_catalog)
end
function export.ServiceDrumCatalog()
 if not drum.job or (reaper.GetPlayState()&5)~=0 then return end
 local ok,why=coroutine.resume(drum.job)
 if not ok or coroutine.status(drum.job)=="dead" then
  drum.job=nil
  if not ok then reaper.ShowConsoleMsg("N2N drum catalog: "..tostring(why).."\n") end
  if drum.refresh_requested then drum.refresh_requested=false;export.StartDrumCatalog() end
 end
end
function export.RefreshDrumChoices()
 return drum.options,drum.revision,drum.job~=nil,drum.cache_ready,drum.choices
end
function export.FilterDrumChoices(choice,current)
 local f=choice and (choice.family or drum.plugin_family(choice.search))
 local options=drum.choices[f or "General"] or {}
 if #options==0 then options={{selection_label="No matching presets",preset=""}} end
 if current then
  for _,o in ipairs(options) do if current.map and o.map==current.map then return options,o end end
  for _,o in ipairs(options) do if o.preset==current.preset then return options,o end end
  for _,o in ipairs(options) do if o.selection_label==current.preset then return options,o end end
 end
 if f=="MONSTER Drums" then
  for _,o in ipairs(options) do if o.map=="MONSTER Drums - [POP] 10 Teffy's Kit.txt" then return options,o end end
 end
 return options,options[1]
end
function export.SelectDrumMap(track,fx,map)
 if not map or not reaper.TrackFX_FormatParamValue then return false end
 local _,lo,hi=reaper.TrackFX_GetParam(track,fx,9)
 if not lo or not hi then return false end
 local canonical,ambiguous
 for v=math.ceil(lo),math.floor(hi) do
  local ok,label=reaper.TrackFX_FormatParamValue(track,fx,9,v,"")
  if ok then
   if drum.stem(label):lower()==drum.stem(map):lower() then return reaper.TrackFX_SetParam(track,fx,9,v) end
   if drum.map_name(label):lower()==drum.map_name(map):lower() then
    if canonical~=nil then ambiguous=true else canonical=v end
   end
  end
 end
 if canonical~=nil and not ambiguous then return reaper.TrackFX_SetParam(track,fx,9,canonical) end
 return false
end
function kit_sync.find_on(track,f,replacement)
 local r=reaper;local first
 for fx=0,r.TrackFX_GetCount(track)-1 do
  local ok,n=r.TrackFX_GetFXName(track,fx,"")
  local matches=ok and ((replacement and is_same_plugin(n,replacement)) or
   (not replacement and (drum.plugin_family(n)==f or drum.clean(n)==drum.clean(f))))
  if matches then
   if r.TrackFX_GetEnabled(track,fx) then return fx end
   first=first or fx
  end
 end
 return first
end
function kit_sync.instrument(project,track,f,arranger,replacement,direct,lookupOnly)
 local r=reaper;local target=replacement or direct
 local fx=kit_sync.find_on(track,f,target)
 if not fx and direct and not replacement and drum.family(f) then fx=kit_sync.find_on(track,f) end
 if fx then return track,fx end
 local dest,dfx
 for i=0,r.GetTrackNumSends(track,0)-1 do
  if r.GetTrackSendInfo_Value(track,0,i,"B_MUTE")==0 and (math.floor(r.GetTrackSendInfo_Value(track,0,i,"I_MIDIFLAGS"))&31)~=31 then
   local d=r.GetTrackSendInfo_Value(track,0,i,"P_DESTTRACK")
   if d and r.ValidatePtr2(project,d,"MediaTrack*") then
    local x=kit_sync.find_on(d,f,target)
     if not x and direct and not replacement and drum.family(f) then x=kit_sync.find_on(d,f) end
    if x then if dest and dest~=d then return nil,nil,"Multiple matching MIDI destinations" end;dest,dfx=d,x end
   end
  end
 end
 if dest then return dest,dfx end
 if lookupOnly or r.GetPlayStateEx(project)~=0 then return nil,nil,"stop" end
 local name=target or installed_family(f)
 if not name then return nil,nil,"Instrument not installed: "..f end
 -- Place it before downstream audio effects, without replacing arranger state.
 fx=r.TrackFX_AddByName(track,name,false,-1000-(arranger+1))
 if fx<0 then return nil,nil,"Could not load "..name end
 return track,fx,nil,true
end
local function ensure_drum_audio(track,fx)
 local r=reaper
 -- Do not shrink existing track channel counts or remove the downmix.
 if r.TrackFX_GetIOSize then
  local _,_,outputs=r.TrackFX_GetIOSize(track,fx)
  if outputs and outputs>2 and outputs<=64 then
   local needed=math.min(64,math.ceil(outputs/2)*2)
   if r.GetMediaTrackInfo_Value(track,"I_NCHAN")<needed then
    r.SetMediaTrackInfo_Value(track,"I_NCHAN",needed)
   end
  end
 end
end
local function avl_param(track,fx,name,value)
 local r=reaper
 for i=0,r.TrackFX_GetNumParams(track,fx)-1 do
  local ok,label=r.TrackFX_GetParamName(track,fx,i,"")
  if ok and label:lower()==name:lower() then
   return r.TrackFX_SetParam(track,fx,i,value)
  end
 end
 return false
end
function export.UpdateGeneratedName(track,label)
 local r=reaper
 local _,prior=r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:DEFAULT_NAME","",false)
 if not prior or prior=="" or prior==label then return end
 local _,actual=r.GetSetMediaTrackInfo_String(track,"P_NAME","",false)
 if actual==prior then
  r.GetSetMediaTrackInfo_String(track,"P_NAME",label,true)
  r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:DEFAULT_NAME",label,true)
 end
end
local function switch_drum(project,track,arranger,f,preset,replacement,direct)
 local r=reaper
 local dest,fx,why,added=kit_sync.instrument(project,track,f,arranger,replacement,direct)
 if not dest then return false,why end
 local live=r.GetPlayStateEx(project)~=0
 if live and not r.TrackFX_GetEnabled(dest,fx) then return false,"stop" end
 local guid=r.TrackFX_GetFXGUID(dest,fx)
 -- Configure the replacement before deleting any old instrument.
 local avl=f=="Busk Stop" or f=="Captain's Kit" or f=="Goldibops" or f=="Led Head"
 if f=="Dr. Nine" and not replacement and (not preset or preset:lower()=="default" or preset:lower()=="general midi" or preset:lower()=="chromatic from c1") then
  local mode=preset and preset:lower()=="chromatic from c1" and 1 or 0
  if not avl_param(dest,fx,"Note Map",mode) or not avl_param(dest,fx,"MIDI Channel",0) then
   if added then r.TrackFX_Delete(dest,fx) end
   return false,"Could not initialize Dr. Nine. Previous instrument retained."
  end
 elseif avl and not replacement then
  if not avl_param(dest,fx,"MIDI Channel",0) or (f=="Goldibops" and preset and
    (preset:lower()=="sticks" or preset:lower()=="hot rods") and
    not avl_param(dest,fx,"Kit",preset:lower()=="hot rods" and 1 or 0)) then
   if added then r.TrackFX_Delete(dest,fx) end
   return false,"Could not initialize "..f..". Previous instrument retained."
  end
 elseif not replacement and preset and preset:lower()~="default" then
  local _,current=r.TrackFX_GetPreset(dest,fx,"")
  if current~=preset and not r.TrackFX_SetPreset(dest,fx,preset) then
   if added then r.TrackFX_Delete(dest,fx) end
   return false,"Native preset not found: "..f.." - "..preset..". Previous instrument retained."
  end
 end
 -- During playback only change the existing kit. Never edit routing,
 -- enable an instrument, delete another FX or resize a track.
 if live or r.GetPlayStateEx(project)~=0 then r.MarkProjectDirty(project);return true end
 ensure_drum_audio(dest,fx)
 r.TrackFX_SetEnabled(dest,fx,true)
 if added and dest==track then
  local _,previous=r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N_ACTIVE_DRUM_FX","",false)
  local remove,unknown={},{}
  for i=arranger+1,r.TrackFX_GetCount(track)-1 do
   if i~=fx then
    local ok,n=r.TrackFX_GetFXName(track,i,"");local family=ok and drum.plugin_family(n)
    local fmt=ok and n:lower():match("^%s*([^:]+):")
    local instrument=fmt=="vsti" or fmt=="vst3i" or fmt=="vst2i" or fmt=="clapi" or fmt=="aui" or fmt=="lv2i"
    if (family and family~="General") or (previous and previous~="" and r.TrackFX_GetFXGUID(track,i)==previous) then
     remove[#remove+1]=i
    elseif instrument and r.TrackFX_GetEnabled(track,i) then unknown[#unknown+1]=i end
   end
  end
  -- Leave unrelated effects and ambiguous instruments alone.
  if #remove==0 and #unknown==1 then remove[1]=unknown[1] end
  -- Preserve floating editor visibility across instrument swaps.
  local reopen=false
  for _,i in ipairs(remove) do
   local hwnd=r.TrackFX_GetFloatingWindow(track,i)
   if hwnd and (not r.JS_Window_IsVisible or r.JS_Window_IsVisible(hwnd)) then reopen=true end
  end
  table.sort(remove,function(x,y)return x>y end)
  for _,i in ipairs(remove) do
   if not r.TrackFX_Delete(track,i) then
    r.ShowConsoleMsg("N2N Drum Kit Sync: Could not remove previous instrument.\n")
    r.TrackFX_SetEnabled(track,i,false)
   end
  end
  r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N_ACTIVE_DRUM_FX",guid,true)
  local _,prior=r.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:DEFAULT_NAME","",false)
  if prior and prior:find("#♫ Drums · ",1,true)==1 then
   local label=replacement and drum.short_instrument(replacement) or f
   export.UpdateGeneratedName(track,"#♫ Drums · "..label..(prior:match(" %d+$") or ""))
  end
  if reopen then
   -- Deleting previous FX may shift the replacement index; resolve its GUID.
   for i=0,r.TrackFX_GetCount(track)-1 do
    if r.TrackFX_GetFXGUID(track,i)==guid then r.TrackFX_Show(track,i,3);break end
   end
  end
 end
 r.MarkProjectDirty(project)
 return true
end
local section="N2N_CORE_DRUM_V1"
local function session()
 return reaper.GetExtState("N2N_CORE_REGISTRY_V2","snapshot"):match("^V2\t(%d+)\t")
end
-- Setup requests a first sync even when the new arranger already displays
-- its desired map. An ordinary project open only establishes a baseline.
function export.SyncDrumInstrument(project,track,arranger)
 local token=session()
 if not token then return false,"Core project unavailable" end
 reaper.SetExtState(section,"force:"..token..":"..reaper.TrackFX_GetFXGUID(track,arranger),"1",false)
 return true
end
local function resolve(project,track,arranger,map,interactive)
 local r=reaper
 local associated=drum.association(map)
 local source=associated~="" and associated or map
 local f,preset=sync_family(source)
 local direct
 -- Do not enumerate thousands of installed FX for a known kit change.
 if not f or f=="General" or not drum.family(f) then
  direct=drum.find_filename(source,drum.all_installed)
  if not direct then
   local bare=drum.stem(source):match("^[Gg][Ee][Nn][Ee][Rr][Aa][Ll]%s+%-%s+(.+)$")
   if bare then direct=drum.find_filename(bare,drum.all_installed) end
  end
 end
 if direct then f=drum.plugin_family(direct) or drum.stem(source);preset="Default"
 elseif not f then f,preset="General",drum.stem(map) end
 local q={project=project,track=track,guid=r.TrackFX_GetFXGUID(track,arranger),
          map=map,family=f,preset=preset,direct=direct,filter="",mode=0}
 if f~="General" then
  if not interactive and r.GetPlayStateEx(project)==0 and not direct and
     not kit_sync.find_on(track,f) and not installed_family(f) then q.replacement=installed_drum_replacement(f) end
  if associated~="" then q.preset=nil end
 end
 return q
end
local function pending_arranger(q)
 local r=reaper
 if r.EnumProjects(-1,"")~=q.project or not r.ValidatePtr2(q.project,q.track,"MediaTrack*") then return nil end
 for i=0,r.TrackFX_GetCount(q.track)-1 do
  if r.TrackFX_GetFXGUID(q.track,i)==q.guid and kit_sync.map_name(q.track,i)==q.map then return i end
 end
end
local function replacement_list()
 local r=reaper;local out={}
 for i=0,math.huge do
  local ok,n=r.EnumInstalledFX(i);if not ok then break end
  local p=n:lower():match("^%s*([^:]+):")
  if p=="vsti" or p=="vst3i" or p=="vst2i" or p=="clapi" or p=="clap" or p=="aui" or p=="lv2i" or p=="js" then
   out[#out+1]=n
  end
 end
 table.sort(out,function(a,b)return a:lower()<b:lower() end)
 return out
end
-- Called only by the synchronous Core action, never by the editor loop.
function export.ApplyCoreDrumMap()
 local r=reaper
 local function field(k) return r.GetExtState(section,k) end
 local project=r.EnumProjects(-1,"")
 local token=session()
 local guid,map,old=field("guid"),field("map"),field("previous")
 if not project or field("session")~=token or guid=="" or map=="" then return "retry" end
 local track=r.GetTrack(project,tonumber(field("track")))
 local fx,id=tonumber(field("fx")),tonumber(field("slot"))
 if not track or not fx or fx<0 or fx>=r.TrackFX_GetCount(track) or
    r.TrackFX_GetFXGUID(track,fx)~=guid or kit_sync.map_name(track,fx)~=map or
    not id or id<1 or id>512 or math.floor(r.TrackFX_GetParam(track,fx,4)+.5)~=id then return "retry" end
 local same=old~="" and drum.map_name(old):lower()==drum.map_name(map):lower()
 local q,ok,why=nil,true,nil
 if not same then
  q=resolve(project,track,fx,map,false)
  if q.family=="General" then ok=false
  else
   if r.GetPlayStateEx(project)~=0 then
    local dest,existing=kit_sync.instrument(project,track,q.family,fx,q.replacement,q.direct,true)
    if not dest or not r.TrackFX_GetEnabled(dest,existing) then return "stop" end
   end
   r.Undo_BeginBlock2(project)
   local called
   called,ok,why=pcall(switch_drum,project,track,fx,q.family,q.preset,q.replacement,q.direct)
   r.Undo_EndBlock2(project,"N2N: Sync drum kit",-1)
   if not called then why=tostring(ok);ok=false end
   if why=="stop" then return "stop" end
  end
 end
 if not ok then
  local list=field("notices")
  local key=token..":"..guid
  r.SetExtState(section,"notice:"..key,map.."\n"..(why or ""),false)
  if not list:find(key.."\n",1,true) then r.SetExtState(section,"notices",list..key.."\n",false) end
 end
 r.gmem_attach("N2N_Ecosystem_RSKennedy")
 r.gmem_write(6602600+id,ok and 1 or -1)
 r.SetProjExtState(project,"N2N_DrumKitSync","map:"..guid,map)
 return ok and "done" or "review"
end

-- Only the interactive exception dialog and the legacy Launchpad heartbeat
-- belong to the editor. Core can sync kits when the editor is not running.
function export.ServiceDrumNotices(building)
 local r=reaper
 local now=r.time_precise()
 r.gmem_attach("N2N_Ecosystem_RSKennedy")
 r.gmem_write(6600009,now)
 if DB.active or export.BackupRunning or building then
  r.SetExtState(section,"busy",tostring(now),false)
  kit_sync.busy=true
  return
 elseif kit_sync.busy then r.DeleteExtState(section,"busy",false);kit_sync.busy=nil end
 local list=r.GetExtState(section,"notices")
 if list=="" then return end
 local token=session()
 local project=r.EnumProjects(-1,"")
 for key in list:gmatch("[^\n]+") do
  local owner,guid=key:match("^(%d+):(.+)$")
  if owner==token then
   local data=r.GetExtState(section,"notice:"..key)
   local map,why=data:match("^([^\n]+)\n(.*)$")
   local i,j=list:find(key.."\n",1,true)
   r.SetExtState(section,"notices",list:sub(1,i-1)..list:sub(j+1),false)
   r.DeleteExtState(section,"notice:"..key,false)
   for n=0,r.CountTracks(project)-1 do
    local tr=r.GetTrack(project,n)
    for fx=0,r.TrackFX_GetCount(tr)-1 do
     if r.TrackFX_GetFXGUID(tr,fx)==guid and kit_sync.map_name(tr,fx)==map then
      local q=resolve(project,tr,fx,map,true)
      if why~="" and not why:find("Instrument not installed:",1,true) and not why:find("Could not load ",1,true) then q.failure=why end
      kit_sync.pending[#kit_sync.pending+1]=q
      return
     end
    end
   end
   return
  end
 end
end
function export.DrumInstrumentFallbackToken()
    local q=kit_sync.pending[1]
    if q then return q end
end
function export.ResetDrumFallbackGUI()
    for _,q in ipairs(kit_sync.pending) do q.opened=false end
end
function export.DrawDrumInstrumentFallback(ctx)
 local r=reaper;local q=kit_sync.pending[1]
 if not q then return end
 local fx=pending_arranger(q)
 if fx==nil then
  if not q.opened then table.remove(kit_sync.pending,1);return end
  q.invalid=true
 end
 if not q.opened then
  q.opened=true
  r.ImGui_OpenPopup(ctx,"Drum instrument##N2NDrumInstrument")
  -- Resolve this exact FX instance, not a title shared by multiple arrangers.
  local hwnd=fx~=nil and r.TrackFX_GetFloatingWindow(q.track,fx)
  if hwnd and r.JS_Window_GetRect and (not r.JS_Window_IsVisible or r.JS_Window_IsVisible(hwnd)) then
   local ok,left,top,right,bottom=r.JS_Window_GetRect(hwnd)
   if ok and right>left and math.abs(bottom-top)>0 then
    q.cx,q.cy=(left+right)/2,(top+bottom)/2
    if r.ImGui_PointConvertNative then q.cx,q.cy=r.ImGui_PointConvertNative(ctx,q.cx,q.cy,false) end
   end
  end
  if not q.cx then
   local x,y=r.ImGui_GetWindowPos(ctx)
   local w,h=r.ImGui_GetWindowSize(ctx)
   q.cx,q.cy=x+w/2,y+h/2
  end
  r.ImGui_SetNextWindowFocus(ctx)
 end
 -- Use a center pivot even as the dialog expands to the instrument picker.
 if q.cx then r.ImGui_SetNextWindowPos(ctx,q.cx,q.cy,r.ImGui_Cond_Always(),.5,.5) end
 local flags=r.ImGui_WindowFlags_AlwaysAutoResize()|r.ImGui_WindowFlags_NoSavedSettings()
 if r.ImGui_WindowFlags_TopMost then flags=flags|r.ImGui_WindowFlags_TopMost() end
 local shown=r.ImGui_BeginPopupModal(ctx,"Drum instrument##N2NDrumInstrument",nil,flags)
 if not shown then q.opened=false;return end
 local function finish()
  table.remove(kit_sync.pending,1);r.ImGui_CloseCurrentPopup(ctx)
 end
 if q.invalid then
  r.ImGui_Text(ctx,"The drum map or project changed.")
  if r.ImGui_Button(ctx,"Close") then finish() end
 elseif q.loading then
  local name=q.selected or q.replacement or q.direct or q.family
  r.ImGui_Text(ctx,"Loading drum instrument...")
  r.ImGui_TextWrapped(ctx,name)
  if q.preset and not q.selected and not q.replacement then r.ImGui_TextWrapped(ctx,"Kit: "..q.preset) end
  r.ImGui_TextWrapped(ctx,"Please wait. Loading an instrument or kit can take a moment.")
  r.ImGui_TextWrapped(ctx,"The previous instrument is retained until the replacement is configured.")
  local now=r.time_precise()
  q.notice_frames=(q.notice_frames or 0)+1
  q.notice_at=q.notice_at or now
  if q.notice_frames>=3 and now-q.notice_at>=.2 and r.GetPlayStateEx(q.project)==0 then
   r.Undo_BeginBlock2(q.project)
   local called,ok,why=pcall(switch_drum,q.project,q.track,fx,q.family,q.preset,q.selected or q.replacement,q.direct)
   r.Undo_EndBlock2(q.project,"N2N: Switch drum instrument",-1)
   if not called then why=ok;ok=false end
   q.loading=false;q.notice_frames=nil;q.notice_at=nil
   local id=math.floor(r.TrackFX_GetParam(q.track,fx,4)+.5)
   if id>=1 and id<=512 then r.gmem_write(6602600+id,ok and 1 or -1) end
   if ok then
    if q.mode==2 then
     local saved,target=drum.remember_association(q.map,q.selected)
     if not saved then q.error="Instrument loaded, but map association was not saved: "..tostring(target)
     else
      if export.SelectDrumMap(q.track,fx,target) then
       r.SetProjExtState(q.project,"N2N_DrumKitSync","map:"..q.guid,target)
      end
      finish()
     end
    else finish() end
   else q.error=tostring(why) end
  elseif r.GetPlayStateEx(q.project)~=0 then
   r.ImGui_TextWrapped(ctx,"Waiting for playback to stop.")
  end
 elseif q.failure then
  r.ImGui_TextWrapped(ctx,q.failure)
  if r.ImGui_Button(ctx,"Close") then finish() end
 elseif q.mode==0 then
  r.ImGui_Text(ctx,q.family=="General" and "No instrument associated with this map" or "No match found for "..q.family)
  r.ImGui_TextWrapped(ctx,"Map: "..q.map)
  if r.ImGui_Button(ctx,"Keep the current instrument",490,0) then finish()
  elseif r.ImGui_Button(ctx,"Load a replacement instrument",490,0) then q.mode=1;q.list=replacement_list()
  elseif r.ImGui_Button(ctx,"Load a replacement instrument and use it from now on",490,0) then q.mode=2;q.list=replacement_list() end
 else
  r.ImGui_Text(ctx,q.mode==2 and "Choose an instrument to associate with this map" or "Choose a replacement for this track")
  if q.mode==2 and q.selected then
   local _,kit=drum.stem(q.map):match("^(.-) %- (.+)$")
   r.ImGui_TextWrapped(ctx,drum.short_instrument(q.selected).." - "..(kit or drum.stem(q.map))..".txt")
  end
  r.ImGui_SetNextItemWidth(ctx,460)
  local changed;q.filter=q.filter or "";changed,q.filter=r.ImGui_InputText(ctx,"##drumreplacementfilter",q.filter)
  if r.ImGui_BeginChild(ctx,"##drumreplacementlist",460,300,0) then
   local filter=q.filter:lower()
   for _,n in ipairs(q.list) do
    if n:lower():find(filter,1,true) and r.ImGui_Selectable(ctx,n,q.selected==n) then q.selected=n end
   end
   r.ImGui_EndChild(ctx)
  end
  if q.error then r.ImGui_TextWrapped(ctx,q.error) end
  if q.selected and r.ImGui_Button(ctx,"Load selected instrument") then
   if (r.GetPlayStateEx(q.project)&4)~=0 then q.error="Stop recording before changing instruments."
   else q.loading=true;q.error=nil;q.notice_frames=nil;q.notice_at=nil end
  end
  r.ImGui_SameLine(ctx)
  if r.ImGui_Button(ctx,"Back") then q.mode=0;q.error=nil end
 end
 r.ImGui_EndPopup(ctx)
end
return export
