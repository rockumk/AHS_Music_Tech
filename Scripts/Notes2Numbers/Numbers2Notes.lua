-- @description Numbers2Notes
-- @version 2.0.64
-- @author Rock Kennedy
-- @about
--   # Numbers2Notes 2.0.64
--   Nashville Number System Style Chord Charting for Reaper.
--   Now includes automated setup wizard and non-destructive track handling.
--   On Windows x64, includes N2N Core 0.4.0-rc.3 with Boost and the integrated Harmony ruler.
--   On macOS, includes universal N2N Core 0.4.0-rc.1 (ad hoc signed, not notarized).
--   This Mac RC needs live REAPER testing; macOS may block downloaded native code.
--   Restart REAPER after installing or updating the native extension.
-- @provides
--   numbers2notes_chart.lua
--   [nomain] numbers2notes_webcast.png
--   numbers2notes_project_state.lua
--   numbers2notes_project_editor.lua
--   numbers2notes_advanced_user_setup.lua
--   numbers2notes_colors.lua
--   numbers2notes_config.lua
--   numbers2notes_track_review.lua
--   numbers2notes_presets.lua
--   [nomain] Presets/*/*.json
--   [nomain] SongDatabase/*.txt
--   numbers2notes_form.lua
--   numbers2notes_gmem.lua
--   [nomain] numbers2notes_playback.lua
--   [nomain] N2N_API.lua
--   [nomain] numbers2notes_edit.lua
--   [nomain] numbers2notes_drum_sync.lua
--   numbers2notes_protection.lua
--   numbers2notes_regions.lua
--   numbers2notes_help.lua
--   numbers2notes_musictheory.lua
--   numbers2notes_songs.lua
--   numbers2notes_spectrum.lua
--   [win64 extension] reaper_n2n_core.dll https://raw.githubusercontent.com/rockumk/AHS_Music_Tech/$commit/Extensions/N2NCore/releases/0.4.0-rc.3/win64/reaper_n2n_core.dll
--   [darwin64 extension] reaper_n2n_core.dylib https://raw.githubusercontent.com/rockumk/AHS_Music_Tech/b146afe455be9f061366bec9bd7af68bcf1db871/Extensions/N2NCore/releases/0.4.0-rc.1/mac-universal/reaper_n2n_core.dylib
--   [darwin-arm64 extension] reaper_n2n_core.dylib https://raw.githubusercontent.com/rockumk/AHS_Music_Tech/b146afe455be9f061366bec9bd7af68bcf1db871/Extensions/N2NCore/releases/0.4.0-rc.1/mac-universal/reaper_n2n_core.dylib

-- @changelog
--   + Include JSFX timeline navigation and Step chord membership support.
--   + Include Windows Core with direct temporary Boost Trim control.
--   + Delegate Boost to native Core when available.
--   + Refresh Boost commands independently of the mixer and report meter response.
--   + Support optional stronger Topline Boost on eligible Mix Meter tracks.
--   + Enable temporary SoundGrid Boost alongside Arp, Drum Arranger and Step.
--   + Ship the Windows Core Boost receiver and retry incomplete sequencer requests.
--   + Connect Master FX sequencers to song form, playback, guides and pattern backups.
--   + Bundle SongDatabase text collections and open them by default in Theory.
--   + Add optional SoundGrid tracks, persistent webcast preferences, database diagnostics and drum map reload.
--   + Clarify History, show the running version in Help and add Clear to Render Feedback.
--   + Verify new Surge XT snapshots after setup without blocking the audio thread.
--   + Include Surge XT CLAP and Vital VST3 factory snapshots. Personal snapshots take precedence.
--   + Retry TCP embedding by FX GUID when Core cannot embed a new Harmony controller.
--   + Update Mac Core to universal 0.4.0-rc.1 with the matched API client, chart edits and query telemetry.
--   + Mac build is ad hoc signed, not notarized. Restart REAPER after updating; test on project copies.
--   + Keep the existing Windows Core 0.3.0 download and fallback paths.
--   + Install N2N Core 0.3.0 on Windows x64 for the Harmony track. Restart REAPER after syncing.
--   + Recognize N2N Ruler Control and preserve existing Harmony controller settings.
--   + Include the playback service for projects using N2N Core.
--   + Apply shared Harmony colors on startup, project changes and Harmony builds. Retire the F8 trial.
--   + Use shared GUI, Entry, track and section colors.
--   + Temporary 15-way F8 Harmony color trial for Ruler 0.19.
--   + Load Song Database charts into the header and Chord # editor.
--   + Theory tabs and searchable read-only song collections.
--   + Share the chart conversion between Update and its status indicator.
--   + Resizable editor panels, shared lower edge and optional neutral Entry background.
--   + Structured chart header, compact Song rows, aligned panels and hold-to-discard transport.
--   + Song and Sections views, take controls, chord spacing, project print settings and Help.
--   + Meter-aware audition, linked webcast publishing and scrollable transfer panels.
--   + Preserve musical button colors on hover and press; two-pane History browser.
--   + Default to Arial 14 for the interface, including Tracks headers.
--   + Temporary Font menu for live interface family and size comparisons.
--   + Separate UI and chart fonts; improve button and panel text contrast.
--   + HISTORY previews, saved chart search and save-before-load recovery.
--   + Recover missing N2N Step tonal maps from MIDI note names; exclude all twelve from drum imports.
--   + Section control refinements and recording-safe arranger navigation.
--   + Automatically select song-key map on newly built Step tracks.
--   + Retain pre-snapshot native presets; add opt-in N2N Step Sequencer and preserve saved builder recipes.
--   + Synchronize known drum kits without raising the Numbers2Notes window.
--   + Fix Tracks-tab Topline launch: recover stale window registration and open existing drafts without blocking.
--   + Stage 2C: republish existing project harmony on Topline request without rendering.
--   + macOS: install the signed and Apple-notarized universal N2N Core 0.2.0 extension with Numbers2Notes; restart REAPER after updating.
--   + Stage 2B: responsive pattern set transfers, shared arranger-local dialogs and drum map commit verification.
--   + Stage 2A: share the native track registry, reduce redundant background polling and harden manual ID repair.
--   + N2N Core Open Tracks command selects the existing Tracks tab and reveals the GUI.
--   + Stage 1: extension-managed background lifecycle; recreate the GUI only when requested.
--   + Fix title-bar fold crash: ReaImGui already ends collapsed windows when Begin returns false.
--   + Restore conditional End to prevent 'Calling End() too many times!' and startup failure.
--   + Temporarily exclude TickleWhale from automatic dynamics selection; use N2N Dynamics or Lite.
--   + Persist complete Setup and Render recipe per project, including added rows and instrument/patch choices.
--   + Select installed compatible TickleWhale, N2N Dynamics or Dynamics Lite for new track builds.
--   + Confirm explicit instrument replacements on reused tracks; preserve chain order and apply requested patch safely.
--   + Contextual factory patches in track builder and help/export wording updates.
--   + Organize track builder by role, instrument and contextual preset; compact selectors and taller dialog.
--   + Restore visible count-in hash on Topline region buttons.
--   + Optional other mixer tracks and compact Topline region buttons.
--   + Align Tracks columns in signal-chain order, with dedicated ID placeholders.
--   + Match rendered groove offsets to Arp and Drum Arranger; resolve exact N2N Cue filename.
--   + Use unhighlighted Arp section colors across regions and editors; rename N2N Cue launcher.
--   + Align N2N Advanced Cueing with current song sections and explicit live overrides.
--   + Remove Arp pre-load recovery files, matching Drum Arranger confirmation-only loading.
--   + Add three Chmaha channel-program synths and named patch selection.
--   + Remove automatic drum recovery backups; retain manual pattern sets and project serialization.
--   + Avoid creating empty recovery folders and report actual backup storage usage on limit.
--   + Search installed drum instruments using the actual MIDI note name filename first.
--   + Recognize standalone drum instrument map names, including Dr. Nine Drum.
--   + Accept Chmaha AVL grouping prefixes on drum maps while preserving individual instrument identity.
--   + Match drum instruments by their main name text, with format and version preference.
--   + Match JSFX drum instrument names with bracketed source paths.
--   + Recognize four AVL drum instruments and automatically prune old recovery backups.
--   + Reopen the replacement drum instrument editor if the previous instrument was floating.
--   + Show a topmost drum instrument loading modal and replace previous instruments after successful setup.
--   + Bound drum recovery storage and avoid redundant snapshots; report backup cleanup errors.
--   + Build the drum library incrementally at startup and reuse a compact cached catalog in Setup and Render.
--   + Center drum instrument replacement dialog over its requesting Drum Arranger window.
--   + Synchronize a stable drum kit selection during playback after a half-second delay.
--   + Associate unrecognized drum maps with a user-selected instrument and clean filename prefix.
--   + Offer replacement instruments when a drum kit's instrument is unavailable.
--   + Import drum maps without duplicate prefixes; match instruments and filter drum presets.
--   + Open the actual N2N Drum Arranger map directory from the Drums tab.
--   + Combined Theory and Chains into one scrollable Theory panel.
--   + Added Drums tab with a shortcut to REAPER's MIDI note names folder.
--   # Added small chord audition buttons to left panel.
--   + Improved warnings for missing sections.
--   + Improved audition voicing quality.
--   + Added "Classics" row of and better glowing.
--   + Reduced instructions font size.
--   + Fixed tempo stamping at cursor.
--   + Added dynamic tempo changes using =90 type expressions the sections.
--   + Added Section Transport with warnings for undefined sections.
--   + Updated the config file to support N2N Topline.

-- N2N_CORE_TRACKS_V1
-- Stage 1 protocol: extension and Lua communicate via session-only ExtState.
-- Check Core before loading the hub or touching project state.
local N2N_Lifecycle = {
    section = "N2N_CORE_STAGE1",
    window_section = "N2N_EDITOR_WINDOWS",
    managed = reaper.APIExists("N2N_OpenGUI"),
    gui = true,
    audit_done = false,
    opened = false,
    last_heartbeat = -math.huge,
    published_gui = nil,
}
if not N2N_Lifecycle.managed then
    local r=reaper
    local message="N2N Core is required. Please reinstall Numbers2Notes and restart REAPER."
    if not r.ImGui_CreateContext then
        r.ShowConsoleMsg(message.."\n")
        return
    end
    local ctx=r.ImGui_CreateContext("Numbers2Notes - Core required")
    local function notice()
        local x,y=r.ImGui_Viewport_GetCenter(r.ImGui_GetMainViewport(ctx))
        r.ImGui_SetNextWindowPos(ctx,x,y,r.ImGui_Cond_Appearing(),0.5,0.5)
        r.ImGui_SetNextWindowSize(ctx,420,0,r.ImGui_Cond_Always())
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_WindowBg(),0x2E3440FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xFFFFFFFF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),0x345C82FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),0x436E99FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),0x294B70FF)
        local visible,open=r.ImGui_Begin(ctx,"Numbers2Notes",true,r.ImGui_WindowFlags_NoCollapse())
        if visible then
            r.ImGui_TextWrapped(ctx,message)
            if r.ImGui_Button(ctx,"Close",-1,28) then open=false end
            r.ImGui_End(ctx)
        end
        r.ImGui_PopStyleColor(ctx,5)
        if open then r.defer(notice) end
    end
    r.defer(notice)
    return
end
do
    local request = reaper.GetExtState(N2N_Lifecycle.section,"command")
    N2N_Lifecycle.gui = request ~= "start" and request ~= "close" and request ~= "quit"
    if reaper.set_action_options then reaper.set_action_options(2|4) end
    local hb = tonumber(reaper.GetExtState(N2N_Lifecycle.window_section,"numbers2notes:heartbeat"))
    if hb and math.abs(reaper.time_precise()-hb)<3 then
        if request ~= "start" then
            reaper.SetExtState(N2N_Lifecycle.window_section,"numbers2notes:focus","1",false)
        end
        return
    end
end
package.path = reaper.ImGui_GetBuiltinPath() .. "/?.lua"
local ImGui = require "imgui" "0.8.6" -- Version of IMGUI used during development.

-- Canonicalize script paths before registering actions or loading modules.
-- Preserve Windows drive/UNC roots and Unix roots; do not treat "." as a module.
local function canonical_script_path(path)
    path=path:gsub("\\","/")
    local root,rest=path:match("^(//[^/]+/[^/]+/?)/*(.*)$")
    if not root then root,rest=path:match("^(%a:/)/*(.*)$") end
    if not root then root,rest=path:match("^(/)/*(.*)$") end
    root,rest=root or "",rest or path
    if root~="" and root:sub(-1)~="/" then root=root.."/" end
    local parts={}
    for part in rest:gmatch("[^/]+") do
        if part==".." then
            if #parts>0 and parts[#parts]~=".." then parts[#parts]=nil
            elseif root=="" then parts[#parts+1]=part end
        elseif part~="." then parts[#parts+1]=part end
    end
    return root..table.concat(parts,"/")
end
local info = debug.getinfo(1, "S")
-----------------------------------------------   REQUIRED FILES
local script_path = canonical_script_path(info.source:gsub("^@","")):match("^(.*[/])")
package.path = script_path .. "?.lua;" .. package.path
N2N_Lifecycle.colors = require("numbers2notes_colors")
local advanced_user_setup = require("numbers2notes_advanced_user_setup")
local musictheory = require("numbers2notes_musictheory")
local spectrum = require("numbers2notes_spectrum")
local songs = require("numbers2notes_songs")
local help = require("numbers2notes_help")
local form = require("numbers2notes_form")
local config = require("numbers2notes_config")
config.snapshots = require("numbers2notes_presets")
do
    local src=io.open(script_path.."Numbers2Notes.lua","rb")
    N2N_Lifecycle.version=src and (src:read(1024) or ""):match("@version%s+(%S+)") or "unknown"
    if src then src:close() end
end
config.trackReview = require("numbers2notes_track_review")
config.guard = require("numbers2notes_protection")
-- N2N_DIRECT_HARMONY_011
do
    local H,r={},reaper
    config.directHarmony=H
    local chart={[1]=true,[4]=true,[5]=true,[6]=true}
    function H.outputs(rows)
        local mask,prefs,used=0,{},{}
        for _,t in ipairs(rows) do
            if chart[t.type] and t.active and t.harmony then
                mask=mask|({[1]=1,[5]=2,[6]=4,[4]=8})[t.type]
                if t.type==4 then
                    local k=t.vst_choice.selection_label..(t.vst_choice.bass and "/" or "")
                    if not used[k] then prefs[#prefs+1]=t.vst_choice;used[k]=true end
                end
            end
        end
        local first=G_render_mode==0 and 1 or 2
        if mask&(1<<first)==0 then first=mask&4~=0 and 2 or mask&2~=0 and 1 or mask&8~=0 and 3 or 0 end
        return mask,prefs,first
    end
    function H.hasGrid(rows)
        for _,t in ipairs(rows) do if t.active and t.grid then return true end end
        return false
    end
    function H.text(t)
        return not chart[t.type] or t.text or (t.harmony and not (r.N2N_HarmonyBuildV3 or r.N2N_HarmonyBuildV2 or r.N2N_HarmonyBuildV1))
    end
    function H.fresh(p,rows)
        for _,t in ipairs(rows) do
            if chart[t.type] and not t.playerRow then
                t.active=t.type==1 or t.type==(G_render_mode==0 and 5 or 6)
                t.text=false;t.harmony=true;t.grid=t.type~=1 and t.active
            elseif t.type==7 or t.type==15 then t.active=false end
        end
    end
    function H.migrate(p,rows)
        local direct=select(2,r.GetProjExtState(p,"N2N","DirectHarmonyV1"))=="1"
        local prior={}
        for _,t in ipairs(rows) do prior[t.type]=t.active end
        for _,t in ipairs(rows) do
            if chart[t.type] and t.harmony==nil then
                t.text=t.active
                t.grid=t.type~=1 and (direct or (t.type==6 and prior[7]) or (t.type==5 and prior[15])) or false
                t.harmony=direct or not (t.active or t.grid)
                t.active=t.active or t.grid or (direct and (t.type==1 or t.type==(G_render_mode==0 and 5 or 6)))
                if t.type==4 then t.playerRow=t.active end
            elseif t.type==7 or t.type==15 then t.active=false end
        end
    end
    -- Position Step beside Topline without renumbering saved recipe links.
    function H.order(rows)
        local steps,indices={},{}
        for i,t in ipairs(rows) do
            if t.type==42 or t.type==43 then steps[#steps+1]=i else indices[#indices+1]=i end
        end
        local at=#indices
        for i,j in ipairs(indices) do if rows[j].type==41 then at=i end end
        for i,j in ipairs(steps) do table.insert(indices,at+i,j) end
        local n=0
        return function() n=n+1;local i=indices[n];if i then return i,rows[i] end end
    end
    function H.makeGridPlan(events,initial,theory,recipe)
        local result={keys={},notes={},shift={},length=0}
        local seen={}
        local origin=assert(theory.key_table[initial])
        result.origin=origin
        local modulates=false
        for _,e in ipairs(events) do
            local key=e[4]:match("^=(.+)$") or e[4]:match("^%{.-[Kk]ey:%s*([A-G][#b]?)")
            if key and theory.key_table[key] and theory.key_table[key]~=origin then modulates=true end
        end
        local function add(key,n,fixed)
            local id=n%12+((fixed and modulates) and 12 or 0)
            if seen[id] then return end
            seen[id]=true
            if fixed and modulates then key=key.." (Rel)" end
            result.keys[#result.keys+1]={name=key:gsub("b","♭"):gsub("#","♯"),pc=n%12,fixed=fixed}
        end
        for _,row in ipairs(recipe) do
            if row.active and row.grid and row.type==6 then add(initial,origin)
            elseif row.active and row.grid and row.type==5 then add("C",0,true)
            elseif row.active and row.grid and row.type==4 then
                local pick=row.vst_choice or row.vsti_choice
                if pick and pick.transpose then add(pick.selection_label or theory.sharps_table[pick.transpose%12],pick.transpose) end
            end
        end
        local change=0
        for _,e in ipairs(events) do
            local key=e[4]:match("^=(.+)$") or e[4]:match("^%{.-[Kk]ey:%s*([A-G][#b]?)")
            if key and theory.key_table[key] then change=(theory.key_table[key]-origin)%12 end
            result.shift[e]=change
            result.length=result.length+e[3]
        end
        return result
    end
    function H.note(grid,event,a,b,pitch,chan,vel)
        if not grid then return end
        grid.length=math.max(grid.length,b)
        grid.notes[#grid.notes+1]={a/960,b/960,pitch%12,chan,vel,grid.shift[event] or 0}
    end
    local function tag(t,k,v)
        return select(2,r.GetSetMediaTrackInfo_String(t,"P_EXT:N2N:"..k,v or "",v~=nil))
    end
    local function itag(t,k,v)
        return select(2,r.GetSetMediaItemInfo_String(t,"P_EXT:N2N:"..k,v or "",v~=nil))
    end
    local function fingerprint(item,legacy)
        local take=r.GetActiveTake(item)
        if r.CountTakes(item)~=1 or not take or not r.TakeIsMIDI(take) then return "" end
        local ok,hash=r.MIDI_GetHash(take,false,"")
        if not ok then return "" end
        local a=r.GetMediaItemInfo_Value(item,"D_POSITION")
        local len=r.GetMediaItemInfo_Value(item,"D_LENGTH")
        local timing
        if legacy then
            timing=("%.8f|%.8f"):format(a,len)
        else
            -- A tempo edit changes seconds without changing a MIDI item's
            -- musical start or end. Ignore sub-tick floating-point noise.
            timing=("QN|%.6f|%.6f"):format(r.TimeMap2_timeToQN(0,a),r.TimeMap2_timeToQN(0,a+len))
        end
        return table.concat({select(2,r.GetSetMediaItemTakeInfo_String(take,"GUID","",false)),hash,timing,
            ("%.8f"):format(r.GetMediaItemTakeInfo_Value(take,"D_PLAYRATE")),
            ("%.8f"):format(r.GetMediaItemTakeInfo_Value(take,"D_STARTOFFS"))},"|")
    end
    local function generatedItem(t)
        local count=r.CountTrackMediaItems(t)
        if count==0 then return nil end
        local item=r.GetTrackMediaItem(t,0)
        local hash=fingerprint(item)
        local saved=itag(item,"HarmonyGridHash")
        if count~=1 or hash=="" or (saved~=hash and saved~=fingerprint(item,true)) or r.GetMediaItemInfo_Value(item,"C_LOCK")~=0 then
            error("Edited or locked Spectrum MIDI preserved. Check the Harmony children.",0)
        end
        return item
    end
    local function fill(t,key,grid,origin)
        local item=assert(r.CreateNewMIDIItemInProj(t,0,grid.length/960,true),"Could not create Spectrum item")
        local ok,err=pcall(function()
            assert(r.SetMediaItemInfo_Value(item,"C_BEATATTACHMODE",1),"Could not set Spectrum beat timebase")
            local take=assert(r.GetActiveTake(item))
            local seen={}
            for _,note in ipairs(grid.notes) do
                local startAt=r.MIDI_GetPPQPosFromProjQN(take,note[1])
                local endAt=r.MIDI_GetPPQPosFromProjQN(take,note[2])
                local pc=(note[3]+key.pc+(key.fixed and 0 or note[6]))%12
                local sig=table.concat({startAt,endAt,pc},":")
                if not seen[sig] then
                    seen[sig]=true
                    for pitch=pc,127,12 do
                        assert(r.MIDI_InsertNote(take,false,false,startAt,endAt,note[4],pitch,note[5],true),"Could not write Spectrum notes")
                    end
                end
            end
            r.MIDI_Sort(take)
            local hash=fingerprint(item)
            itag(item,"HarmonyGridHash",hash)
            assert(hash~="" and itag(item,"HarmonyGridHash")==hash,"Could not verify Spectrum MIDI")
        end)
        if not ok then r.DeleteTrackMediaItem(t,item);error(err,0) end
        return item
    end
    function H.children(p,grid,job)
        if not grid then return "" end
        local parent,children,owner
        local get,set=r.GetMediaTrackInfo_Value,r.SetMediaTrackInfo_Value
        for i=0,r.CountTracks(p)-1 do
            local t=r.GetTrack(p,i)
            if select(2,r.GetSetMediaTrackInfo_String(t,"P_EXT:N2NDirectV1","",false))=="1" then
                if parent then return "Multiple Harmony tracks. Spectrum setup skipped." end
                parent=t
            end
        end
        local standalone
        for i=0,r.CountTracks(p)-1 do
            local t=r.GetTrack(p,i)
            if tag(t,"GridFolder")=="1" then
                if standalone then return "Duplicate Spectrum folders preserved." end
                standalone=t
            end
        end
        if parent and job and job.data then
            H.panel(parent,job)
            if tag(parent,"HiddenByBuilder")=="1" then
                set(parent,"B_SHOWINTCP",1);tag(parent,"HiddenByBuilder","")
            end
        end
        if not parent and not standalone and #grid.keys>0 then
            local n=r.CountTracks(p)
            r.InsertTrackAtIndex(0,false)
            assert(r.CountTracks(p)==n+1)
            standalone=r.GetTrack(p,0)
            tag(standalone,"GridFolder","1")
            r.GetSetMediaTrackInfo_String(standalone,"P_NAME","#♫ Spectrum",true)
            set(standalone,"B_SHOWINMIXER",0)
        end
        if not parent and not standalone then return "" end
        if standalone and parent and not (job and job.retire) then
            local warning=H.children(p,{keys={},notes={}},{retire=true})
            if warning~="" then return warning end
        end
        if job and job.retire then parent=standalone else parent=parent or standalone end
        if not parent then return "" end
        local hideParent=parent~=standalone and job and not job.data and get(parent,"B_SHOWINTCP")==1
        local function hide()
            if hideParent then set(parent,"B_SHOWINTCP",0);tag(parent,"HiddenByBuilder","1") end
        end
        if parent~=standalone and r.TrackFX_AddByName and tag(parent,"SwingChecked")~="1" then
            local found=false
            for i=0,r.CountTracks(p)-1 do
                if r.TrackFX_AddByName(r.GetTrack(p,i),"JS: SwingProjectMIDI",false,0)>=0 then found=true;break end
            end
            if found or r.TrackFX_AddByName(parent,"JS: SwingProjectMIDI",false,-1)>=0 then tag(parent,"SwingChecked","1") end
        end
        if #grid.keys==0 and get(parent,"I_FOLDERDEPTH")==0 then hide();return "" end
        owner=r.GetTrackGUID(parent)
        local start=get(parent,"IP_TRACKNUMBER")
        local depth=get(parent,"I_FOLDERDEPTH")
        if depth<0 or depth>1 then return "Existing folder boundary preserved." end
        children={}
        if depth==1 then
            for i=start,r.CountTracks(p)-1 do
                local t=r.GetTrack(p,i)
                local role=#children==0 and "Separator" or "Spectrum"
                if tag(t,"HarmonyParent")~=owner or tag(t,"HarmonyChild")~=role then
                    return "Existing manual folder preserved. Automatic Spectrum setup skipped."
                end
                children[#children+1]=t
                local d=get(t,"I_FOLDERDEPTH")
                if d==-1 then depth=0;break end
                if d~=0 then return "Nested folder preserved." end
            end
            if depth~=0 then return "Incomplete folder preserved." end
        end
        for i=0,r.CountTracks(p)-1 do
            local t=r.GetTrack(p,i)
            if tag(t,"HarmonyParent")==owner and (i<start or i>=start+#children) then
                return "A Spectrum child was moved. Folder preserved."
            end
        end
        local old={}
        for i=2,#children do old[i]=generatedItem(children[i]) end
        if parent==standalone then set(parent,"B_SHOWINTCP",#grid.keys>0 and 1 or 0) end
        local initial=#children
        local staged={}
        local ok,err=pcall(function()
            for i=initial+1,#grid.keys+1 do
                local n=r.CountTracks(p)
                r.InsertTrackAtIndex(start+i-1,false)
                assert(r.CountTracks(p)==n+1,"Could not add child")
                local t=r.GetTrack(p,start+i-1);children[i]=t
                tag(t,"HarmonyParent",owner);tag(t,"HarmonyChild",i==1 and "Separator" or "Spectrum")
                set(t,"B_MAINSEND",0);set(t,"B_SHOWINMIXER",0)
                set(t,"I_HEIGHTOVERRIDE",1)
                if i==1 then
                    r.GetSetMediaTrackInfo_String(t,"P_NAME","──────────",true)
                end
            end
            for i,key in ipairs(grid.keys) do
                staged[i+1]=fill(children[i+1],key,grid,grid.origin)
            end
        end)
        if not ok then
            for i,item in pairs(staged) do r.DeleteTrackMediaItem(children[i],item) end
            for i=#children,initial+1,-1 do r.DeleteTrack(children[i]) end
            error(err,0)
        end
        for i,item in pairs(old) do assert(r.DeleteTrackMediaItem(children[i],item)) end
        for i,t in ipairs(children) do
            set(t,"I_FOLDERDEPTH",i==#children and -1 or 0)
            local key=grid.keys[i-1]
            set(t,"B_SHOWINTCP",(key or (i==1 and #grid.keys>0)) and 1 or 0)
            if i>1 then
                tag(t,"Backgroundable",key and "1" or "0")
                r.GetSetMediaTrackInfo_String(t,"P_NAME",key and "#♫ Spectrum • "..key.name or "Unused Spectrum",true)

            end
        end
        set(parent,"I_FOLDERDEPTH",1)
        if initial==0 then set(parent,"I_FOLDERCOMPACT",2) end
        hide()
        r.TrackList_AdjustWindows(false);r.UpdateArrange()
        return ""
    end
    function H.menu(ctx)
        local p=r.EnumProjects(-1,"")
        if r.ImGui_BeginMenu(ctx,"Harmony track font") then
            local _,saved=r.GetProjExtState(p,"N2N","HarmonyFontV1")
            local current=tonumber(saved) or 0
            for i,name in ipairs({"DejaVu Sans Bold","DejaVu Sans Condensed Bold","DejaVu Serif Bold","DejaVu Sans Mono Bold"}) do
                if r.ImGui_MenuItem(ctx,name,nil,current==i-1) then
                    r.SetProjExtState(p,"N2N","HarmonyFontV1",tostring(i-1))
                    r.MarkProjectDirty(p)
                    r.UpdateArrange()
                end
            end
            r.ImGui_EndMenu(ctx)
        end
    end
    function H.primary(rows,mode)
        if config.SetRenderMode(mode) then
            for _,t in ipairs(rows) do
                if t.type==5 or t.type==6 then t.active=t.type==(mode==0 and 5 or 6);t.grid=t.active end
            end
        end
    end
    local edit
    local function popup(ctx,rows,key,open)
        local title="Player Chart##N2N_Player"
        if open then
            local old=rows[open]
            local p=old and old.vst_choice or {}
            edit={rows=rows,index=open,player=p.player or "gG",bass=p.bass or false,args={}}
            if p.player then edit.args[p.player]=p.arg end
            r.ImGui_OpenPopup(ctx,title)
        end
        if not edit then return end
        r.ImGui_SetNextWindowSize(ctx,620,590,r.ImGui_Cond_Appearing())
        if not r.ImGui_BeginPopupModal(ctx,title,nil) then return end
        local e=edit
        if rows~=e.rows then r.ImGui_CloseCurrentPopup(ctx);r.ImGui_EndPopup(ctx);edit=nil;return end
        r.ImGui_Text(ctx,"Song key   "..key)
        r.ImGui_SameLine(ctx,300);r.ImGui_Text(ctx,"Playing key")
        r.ImGui_SameLine(ctx,434);r.ImGui_Text(ctx,"Capo / Setting")
        r.ImGui_Separator(ctx)
        if r.ImGui_BeginChild(ctx,"##players",0,-113,0) then
            local group
            for _,spec in ipairs(config.playerTypes) do
                local id=spec[1]
                if group~=spec[2] then
                    group=spec[2];r.ImGui_Separator(ctx);r.ImGui_TextDisabled(ctx,group)
                end
                r.ImGui_PushID(ctx,id)
                local arg=e.args[id] or (id=="key" and "G" or 0)
                local function choose()
                    if id~=e.player then e.bass=group=="Bass" end
                    e.player=id
                end
                if r.ImGui_RadioButton(ctx,spec[3],e.player==id) then choose() end
                local v=config.playerResolve({player=id,arg=arg},key)
                r.ImGui_SameLine(ctx,300);r.ImGui_Text(ctx,v.selection_label)
                r.ImGui_SameLine(ctx,434)
                if spec.cap or id=="key" or id=="delta" then
                    r.ImGui_SetNextItemWidth(ctx,103)
                    if r.ImGui_BeginCombo(ctx,"##setting",tostring(arg)) then
                        local function option(x)
                            if r.ImGui_Selectable(ctx,tostring(x),arg==x) then choose();e.args[id]=x end
                        end
                        if id=="key" then for _,k in ipairs(config.letter_render_key) do option(k.selection_label) end
                        else for n=spec.cap and 0 or -11,spec.cap and 12 or 11 do option(n) end end
                        r.ImGui_EndCombo(ctx)
                    end
                elseif v.capo then r.ImGui_Text(ctx,v.capo==0 and "Open" or tostring(v.capo))
                else r.ImGui_TextDisabled(ctx,"—") end
                r.ImGui_PopID(ctx)
            end
        end
        r.ImGui_EndChild(ctx)
        r.ImGui_Separator(ctx)
        local choice=config.playerResolve({player=e.player,arg=e.args[e.player],bass=e.bass},key)
        r.ImGui_Text(ctx,choice.note)
        if r.ImGui_RadioButton(ctx,"Full Chords",not e.bass) then e.bass=false end
        r.ImGui_SameLine(ctx)
        if r.ImGui_RadioButton(ctx,"Bass Notes Only",e.bass) then e.bass=true end
        local dup=false
        for i,t in ipairs(rows) do
            if i~=e.index and t.type==4 and t.playerRow and choice.uid==t.vst_choice.uid then dup=true end
        end
        if dup then r.ImGui_TextDisabled(ctx,"This player chart is already in the list.")
        elseif r.ImGui_Button(ctx,e.index==0 and "Add Chart" or "Apply",128,28) then
            local t=rows[e.index]
            if not t then
                local last
                for i,row in ipairs(rows) do if row.type==4 then last=i end end
                t=rows[last]
                if t.playerRow then
                    local clone={};for k,v in pairs(t) do clone[k]=v end
                    t=clone;t.is_clone=true;t.bound_guid=nil;t.request_new=true
                    table.insert(rows,last+1,t)
                end
                t.active,t.playerRow,t.harmony,t.grid,t.text=true,true,true,true,false
            end
            t.vst_choice=choice
            r.ImGui_CloseCurrentPopup(ctx);edit=nil
        end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Cancel",100,28) then r.ImGui_CloseCurrentPopup(ctx);edit=nil end
        r.ImGui_EndPopup(ctx)
    end
    function H.builder(ctx)
        local rows=config.track_recipe
        local key=(header_area or ""):match("Key:%s*([A-G][b#]?)") or "C"
        config.resolvePlayers(rows,key)
        local function at(x)r.ImGui_SameLine(ctx,x) end
        local function box(t,k,id,x)
            if x then at(x) end
            local ok,on=r.ImGui_Checkbox(ctx,id,t[k]==true)
            if ok then t[k]=on end
        end
        for _,t in ipairs(rows) do if t.type==0 then box(t,"active","Region Markers") end end
        at(215);r.ImGui_TextDisabled(ctx,"Song sections only")
        at(507)
        local p=r.EnumProjects(-1,"")
        local _,mode=r.GetProjExtState(p,"N2N","HarmonyRhythmV1")
        local modes={"Off","Auto","Always"}
        r.ImGui_Text(ctx,"Rhythm lane")
        r.ImGui_SameLine(ctx)
        r.ImGui_SetNextItemWidth(ctx,100)
        if r.ImGui_BeginCombo(ctx,"##harmonyRhythm",modes[(tonumber(mode) or 1)+1] or "Auto") then
            for i,label in ipairs(modes) do
                if r.ImGui_Selectable(ctx,label,(tonumber(mode) or 1)==i-1) then
                    r.SetProjExtState(p,"N2N","HarmonyRhythmV1",tostring(i-1))
                    r.MarkProjectDirty(p);r.UpdateArrange()
                end
            end
            r.ImGui_EndCombo(ctx)
        end
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Auto shows rhythm when bars are subdivided. The Harmony track note button also changes this project setting.") end
        at(780)
        if r.ImGui_SmallButton(ctx,"Reset chart outputs") then H.fresh(p,rows) end
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Restore Numbers and the primary letter chart, with Harmony and the primary MIDI grid. Turn off text tracks.") end
        r.ImGui_Separator(ctx)
        r.ImGui_Text(ctx,"Primary Choice")
        for _,v in ipairs({{1,"Absolute Chords"},{0,"Relative Chords"}}) do
            at(v[1]==1 and 215 or 407)
            if r.ImGui_RadioButton(ctx,v[2],G_render_mode==v[1]) then H.primary(rows,v[1]) end
        end
        r.ImGui_Separator(ctx)
        r.ImGui_TextDisabled(ctx,"Chart")
        for _,h in ipairs({{401,"Key"},{507,"Harmony Track"},{668,"MIDI Background Grid"},{870,"Text Item Track"}}) do
            at(h[1]);r.ImGui_TextDisabled(ctx,h[2])
        end
        local open,remove,count=nil,nil,0
        for i,t in ipairs(rows) do
            if chart[t.type] and (t.type~=4 or t.playerRow) then
                r.ImGui_PushID(ctx,i)
                if t.type==4 then
                    count=count+1
                    box(t,"active","##master")
                    at(30)
                    if r.ImGui_Button(ctx,t.vst_choice.name..(t.vst_choice.bass and " · Bass only" or "").."##edit",350) then open=i end
                else
                    box(t,"active",({[1]="Nashville Number System Chord Chart",[6]="Letter Based Chord Chart - Absolute",[5]="Letter Based Chord Chart - Relative"})[t.type])
                end
                at(401);r.ImGui_Text(ctx,t.type==4 and t.vst_choice.selection_label or t.type==6 and key or t.type==5 and "C" or "—")
                if not t.active then r.ImGui_BeginDisabled(ctx) end
                box(t,"harmony","##h",546)
                if t.type~=1 then box(t,"grid","##g",729) end
                box(t,"text","##t",910)
                if not t.active then r.ImGui_EndDisabled(ctx) end
                if t.type==4 then at(1005);if r.ImGui_Button(ctx,"-",26) then remove=i end end
                r.ImGui_PopID(ctx)
            end
        end
        if remove then
            local t=rows[remove]
            if t.is_clone then table.remove(rows,remove)
            elseif rows[remove+1] and rows[remove+1].type==4 then
                table.remove(rows,remove);rows[remove].is_clone=nil
            else t.playerRow=false;t.active=false;t.bound_guid=nil;t.request_new=true end
        end
        if count<17 and r.ImGui_Button(ctx,"+ Add Player Chart",178,25) then open=0 end
        popup(ctx,rows,key,open)
        if not (r.N2N_HarmonyBuildV3 or r.N2N_HarmonyBuildV2 or r.N2N_HarmonyBuildV1) then r.ImGui_TextDisabled(ctx,"Harmony unavailable. Selected Harmony charts will use text items.") end
        r.ImGui_Separator(ctx)
        r.ImGui_TextDisabled(ctx,"Track")
        at(385);r.ImGui_TextDisabled(ctx,"Mode")
        at(535);r.ImGui_TextDisabled(ctx,"Instrument")
        at(765);r.ImGui_TextDisabled(ctx,"Preset")
    end
    -- Same WAK flag as Core. Only patch the controller we created, once.
    -- Locate by FXID because a track can have more than one FX or a different path.
    local function embedController(parent,fx)
        local guid=r.TrackFX_GetFXGUID(parent,fx)
        if not guid or guid=="" then return false end
        local function inspect()
            local ok,chunk=r.GetTrackStateChunk(parent,"",false)
            if not ok or not chunk:match(">%s*$") then return end
            local id="\nFXID "..guid
            local a,b=chunk:find(id,1,true)
            if not a or chunk:find(id,b+1,true) or not chunk:sub(b+1):match("^[ \t]*\r?\n") then return end
            local start,stop=chunk:find("\nWAK[ \t]+%-?%d+",b+1)
            if not start or chunk:sub(b+1,start):find("\n[<>]") or
                chunk:sub(b+1,start):find("\nFXID ") or chunk:sub(b+1,start):find("\nBYPASS ") then return end
            local rest=chunk:sub(stop+1)
            local spaces,bits=rest:match("^([ \t]+)(%d+)%s")
            if not bits and rest:match("^[ \t]*\r?\n") then
                return chunk,stop+1,0," 1"
            end
            local flags=tonumber(bits)
            if not flags or not math.tointeger(flags) then return end
            return chunk,stop+1+#spaces,#bits,(flags&1)==1 and "" or tostring(flags|1)
        end
        local chunk,pos,n,value=inspect()
        if not chunk then return false end
        if value=="" then return true end
        if not r.SetTrackStateChunk(parent,chunk:sub(1,pos-1)..value..chunk:sub(pos+n),false) then return false end
        local _,_,_,check=inspect()
        return check=="" and r.TrackFX_GetFXGUID(parent,fx)==guid
    end
    function H.panel(parent,job)
        local before=r.TrackFX_GetCount(parent)
        local fx=r.TrackFX_AddByName(parent,"JS: N2N Ruler Control",false,0)
        if fx<0 then fx=r.TrackFX_AddByName(parent,"JS: N2N Ruler Display",false,0) end
        if fx<0 then fx=r.TrackFX_AddByName(parent,"JS: N2NRulerDisplay",false,0) end
        if fx<0 then return end
        if job.tryEmbed or r.TrackFX_GetCount(parent)>before then
            local ok,embedded=pcall(embedController,parent,fx)
            job.embedded=ok and embedded==true
            if job.embedded then r.TrackList_AdjustWindows(false) end
        end
        local function put(index,v) r.TrackFX_SetParamNormalized(parent,fx,index,v) end
        local count=math.max(1,#job.prefs)
        local sig=job.mask.."/"..job.first.."/"..count
        for _,v in ipairs(job.prefs) do sig=sig.."/"..v.uid end
        local changed=tag(parent,"ChartViews")~=sig
        if r.TrackFX_GetNumParams(parent,fx)>=5 and changed then
            put(3,(count-1)/16);put(4,job.mask/15)
            put(2,0)
        end
        if changed then
            local old=math.floor(r.TrackFX_GetParamNormalized(parent,fx,0)*31+.5)
            put(0,((old&24)|(job.mask&1)|(job.first<<1))/31)
            tag(parent,"ChartViews",sig)
        end
    end
    function H.encode(events,initial,theory,recipe,queryRows)
        local spelling,swing=initial,-1
        local keys=theory.key_table
        local origin=assert(keys[initial],"Unknown song key")
        local tonic,flat=origin,theory.is_it_flat_table[initial]
        local _,prefs=H.outputs(recipe or {})
        local function spell(token,base,useFlats)
            if token=="Rest" then return token end
            local function note(part)
                local degree,tail=part:match("^([#b]?[1-7])(.*)$")
                local pitch=assert(theory.root_table[degree],"Unexpected degree in "..part)
                local accidental=degree:sub(1,1)
                local preferFlat=accidental=="b" or (accidental~="#" and useFlats)
                return (preferFlat and theory.flats_table or theory.sharps_table)[(base+pitch)%12]..tail
            end
            local root,bass=token:match("^(.-)/([#b]?[1-7])$")
            if root then return note(root).."/"..note(bass) end
            return note(token)
        end
        local ticks,rows=0,{r.N2N_HarmonyBuildV3 and "N2N3\n" or r.N2N_HarmonyBuildV2 and "N2N2\n" or "N2N1\n"}
        for _,entry in ipairs(events) do
            local token,duration=entry[4],entry[3]
            local stop=ticks+duration
            local prefix=token:sub(1,1)
            if prefix=="{" or prefix=="=" then
                local key=prefix=="=" and token:sub(2) or token:match("[Kk]ey:%s*([A-G][#b]?)")
                if queryRows then swing=tonumber(token:match("Swing:%s*(%d+)")) or swing end
                if key and keys[key] then spelling=key;tonic,flat=keys[key],theory.is_it_flat_table[key] end
            elseif duration>0 then
                if prefix=="-" then token="Rest" end
                assert(not token:find("[%c]"),"Invalid chord token")
                local labels={token,spell(token,0,false),spell(token,tonic,flat),
                    spell(token,tonic,flat)}
                for i,pick in ipairs(prefs) do
                    local part=token
                    if pick.bass then part=token:match("/([#b]?[1-7])$") or token:match("^([#b]?[1-7])") or token end
                    labels[3+i]=spell(part,(pick.transpose+tonic-origin)%12,pick.flat)
                end
                if queryRows then
                    queryRows[#queryRows+1]={ticks/960,stop/960,tonic,spelling,labels[1],labels[3],swing}
                end
                for _,label in ipairs(labels) do assert(#label<48,"Chord label exceeds 47 bytes") end
                rows[#rows+1]=("%.15g\t%.15g\t"):format(ticks,stop):gsub(",",".")..((r.N2N_HarmonyBuildV3 or r.N2N_HarmonyBuildV2) and (table.concat(entry.rh or {-1,0,0,0,0,0,0}," ").."\t") or "")..(r.N2N_HarmonyBuildV3 and ((entry.signature and (entry.signature.top.." "..entry.signature.den.." "..entry.signature.startQN) or "0 0 0").."\t") or "")..table.concat(labels,"\t").."\n"
            end
            ticks=stop
        end
        assert(#rows>1 and #rows<=8193,"Expected 1 to 8192 Harmony entries")
        return table.concat(rows)
    end
    function H.prepare(plan,key,theory,recipe)
        local p=r.EnumProjects(-1,"")
        config.resolvePlayers(recipe,key)
        local mask,prefs,first=H.outputs(recipe)
        local job={project=p,mask=mask,prefs=prefs,first=first,grid=H.makeGridPlan(plan.events,key,theory,recipe)}
        if mask~=0 and (r.N2N_HarmonyBuildV3 or r.N2N_HarmonyBuildV2 or r.N2N_HarmonyBuildV1) then job.data=H.encode(plan.events,key,theory,recipe) end
        return job
    end
    local reason={
        [-1]="The project changed before publication.",
        [-2]="Multiple ruler tracks found. No ruler was replaced.",
        [-3]="Check the chart timing and label lengths.",
        [-4]="An earlier demo or snapshot exists. Test in a copy without that ruler.",
        [-5]="Existing Harmony item was changed, moved or locked. Preserved.",
        [-6]="REAPER could not create or update the ruler.",
        [4]="Add N2N Ruler Control to the Harmony track.",
        [5]="Choose Show embedded UI in TCP for N2N Ruler Control."
    }
    -- Ruler colors are session state. Set them even when the editor is hidden
    -- and an existing project opens without rebuilding its Harmony item.
    function H.applyColors(project,force)
        local send=r.N2N_HarmonyColorsV2 or r.N2N_HarmonyColorsV1
        if not send or not project or (not force and H.colorProject==project) then return end
        local command=N2N_Lifecycle.colors.harmonyCommand()
        if not r.N2N_HarmonyColorsV2 then command=command:sub(1,74) end
        local ok,result=pcall(send,project,command)
        if ok and type(result)=="number" and result>0 then H.colorProject=project
        else H.colorProject=nil end
    end
    function H.send(p,job,update)
        if not job then return "" end
        local msg=job.error
        if not msg then
            if job.project~=p or p~=r.EnumProjects(-1,"") then return "Harmony skipped after tab change.\n" end
            if not job.data then
                local warning=H.children(p,job.grid,job)
                return warning=="" and "" or (warning.."\n")
            end
            local ok,result=pcall(r.N2N_HarmonyBuildV3 or r.N2N_HarmonyBuildV2 or r.N2N_HarmonyBuildV1,p,job.data)
            if ok and type(result)=="number" and result>0 then
                H.applyColors(p,true)
                job.tryEmbed=result==4 or result==5
                job.embedded=nil
                local success,info=pcall(H.children,p,job.grid,job)
                if job.embedded then result=1
                elseif job.embedded==false then result=5 end
                if not success or info~="" then
                    return "#♫ Harmony • "..(reason[result] or "Chart ready.").." Spectrum • "..tostring(info).."\n"
                end
            end
            if ok and result==1 then return "#♫ Harmony created in the arrange view.\n" end
            if ok and result==2 then return "#♫ Harmony updated.\n" end
            if ok and result==3 then return "#♫ Harmony is current.\n" end
            msg=reason[result] or tostring(result)
        end
        return "Harmony • "..msg.."\n"
    end
end

config.regions = require("numbers2notes_regions")
local gmem_export = require("numbers2notes_gmem")
if reaper.N2N_PlaybackV1 then
    local ok,service=pcall(require,"numbers2notes_playback")
    if ok then N2N_Lifecycle.playback=service end
end
local function Raise_N2N_Window(title)
    local r=reaper
    local hwnd=r.JS_Window_Find and r.JS_Window_Find(title,true)
    if not hwnd and r.JS_Window_FindTop then hwnd=r.JS_Window_FindTop(title,true) end
    if not hwnd then return false end
    if r.JS_Window_IsVisible and not r.JS_Window_IsVisible(hwnd) and r.JS_Window_Show then r.JS_Window_Show(hwnd,"SHOW") end
    if r.JS_Window_SetZOrder then r.JS_Window_SetZOrder(hwnd,"TOP") end
    if r.JS_Window_SetForeground then r.JS_Window_SetForeground(hwnd) end
    if r.JS_Window_SetFocus then r.JS_Window_SetFocus(hwnd) end
    return true
end
local function Open_N2N_Mix()
    local r=reaper
    -- N2N Mix is a sibling of the Notes2Numbers folder.
    -- Keep this launcher independent of the installed helper version.
    local sec="N2N_EDITOR_WINDOWS"
    local hb=tonumber(r.GetExtState(sec,"n2nmix:heartbeat"))
    if hb and math.abs(r.time_precise()-hb)<3 then
        r.SetExtState(sec,"n2nmix:focus",tostring(r.time_precise()),false)
        Raise_N2N_Window("N2N Mix")
    else
        if not Raise_N2N_Window("N2N Mix") then
            local path=canonical_script_path(script_path.."../N2N Mix.lua")
            local file=io.open(path,"rb")
            if file then
                file:close()
                local cmd=r.AddRemoveReaScript(true,0,path,true)
                if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
                else r.MB("Could not launch N2N Mix:\n"..path,"Numbers2Notes",0) end
            else
                r.MB("N2N Mix.lua was not found at:\n"..path.."\n\nInstall N2N Mix in the Scripts folder, one level above Notes2Numbers.","Numbers2Notes",0)
            end
        end
    end
end
local function Open_N2N_Topline_Editor()
    local r=reaper
    local sec="N2N_TOPLINE_HUB"
    local hb=tonumber(r.GetExtState(sec,"heartbeat"))
    if hb and math.abs(r.time_precise()-hb)<3 then
        r.SetExtState(sec,"focus",tostring(r.time_precise()),false)
        Raise_N2N_Window("N2N Topline")
    elseif Raise_N2N_Window("N2N Topline") then
        return
    else
        local path=canonical_script_path(script_path.."../N2N Topline.lua")
        local file=io.open(path,"rb")
        if file then
            file:close()
            local cmd=r.AddRemoveReaScript(true,0,path,true)
            if cmd and cmd>0 then r.Main_OnCommand(cmd,0)
            else r.MB("Could not launch N2N Topline:\n"..path,"Numbers2Notes",0) end
        else
            r.MB("N2N Topline.lua was not found at:\n"..path,"Numbers2Notes",0)
        end
    end
end
reaper.gmem_attach("N2N_Ecosystem_RSKennedy")
-- Meter side channel V1. Preserve the installed GMEM module, core bank and
-- normal registration checks. Rebuild the small form from actual bars.
do
    local base=6080000
    local function family(t)
        for _,a in ipairs({1,32,59,80}) do
            local last=({[1]=20,[32]=47,[59]=74,[80]=83})[a]
            if t>=a and t<=last then return t-(t-a)%4 end
        end
    end
    -- Native 2/4 and 4/4 alone cannot distinguish straight and compound bars.
    -- Persist the written feel only at successful render, never from a draft.
    function config.savePulseMeters(project,measures)
        local values={}
        for i,m in ipairs(measures) do
            values[i]=m.den==8 and (m.top==6 and "6" or m.top==12 and "C") or "."
        end
        local value=table.concat(values)
        if not value:find("[6C]") then value="" end
        local _,old=reaper.GetProjExtState(project,"Numbers2Notes","PulseMeters1")
        if old~=value then reaper.SetProjExtState(project,"Numbers2Notes","PulseMeters1",value) end
    end
    function config.meterRows(project,spans,ending,stretch)
        local r=reaper
        local _,written=r.GetProjExtState(project,"Numbers2Notes","PulseMeters1")
        written=written or ""
        local groups,measures,out={},{},{}
        for _,s in ipairs(spans) do
            local a,b,t=s[1],s[2],s[3]
            local head=family(t)
            local prior=groups[#groups]
            if head and t~=head and prior and prior.head==head and math.abs(a-prior.b)<1e-5 then
                prior.b=b
            else groups[#groups+1]={a=a,b=b,t=t,head=head==t and head or nil} end
        end
        if #groups>0 then ending=groups[#groups].b end
        local i=1
        while ending>0 and #measures<8192 do
            local _,a,b,n,d=r.TimeMap_GetMeasureInfo(project,#measures)
            if not a or a>=ending-1e-6 then break end
            if b<=a or not ((d==4 and (n==2 or n==3 or n==4)) or (d==8 and (n==6 or n==12))) then return {},spans end
            while groups[i] and a>=groups[i].b-1e-5 do i=i+1 end
            local group=groups[i]
            if group and math.abs(a-group.a)<1e-5 then group.first=#measures+1 end
            if group and math.abs(b-group.b)<1e-5 then group.last=#measures+1 end
            local tag=written:sub(#measures+1,#measures+1)
            if d==4 and math.abs(b-a-n)<1e-5 and
                ((n==2 and tag=="6") or (n==4 and tag=="C")) then
                n,d=n*3,8
            end
            measures[#measures+1]={a,b,n,d}
            if b>=ending-1e-6 then break end
        end
        if #measures==0 or measures[#measures][2]<ending-1e-5 then return {},spans end
        for _,g in ipairs(groups) do
            if not g.first or not g.last then return {},spans end
            local phrases=math.ceil((g.last-g.first+1)/4)
            for j=g.first,g.last,4 do
                local t=g.head and g.head+stretch((j-g.first)//4,phrases) or g.t
                local a,b=measures[j][1],measures[math.min(g.last,j+3)][2]
                if j>g.first and out[#out][3]==t then out[#out][2]=b
                else out[#out+1]={a,b,t} end
            end
        end
        if #out>4096 then return {},spans end
        return measures,out
    end
    -- Convert transport seconds to QN without using the denominator-dependent
    -- host beat counter. Linear tempo ramps are quadratic in elapsed seconds.
    -- The existing measure payload ends before 6125060 even at both limits.
    local clockBase=6125100
    local function clockRows(p,bars)
        local r=reaper
        if #bars==0 then return {} end
        local stop=r.TimeMap2_QNToTime(p,bars[#bars][2])
        local rows,start={},0
        local function interval(finish)
            if finish<=start then return end
            local a=r.TimeMap2_timeToQN(p,start)
            local mid=r.TimeMap2_timeToQN(p,(start+finish)*.5)-a
            local b=r.TimeMap2_timeToQN(p,finish)-a
            local dt=finish-start
            local v=(4*mid-b)/dt
            local slope=(b-2*mid)*2/(dt*dt)
            rows[#rows+1]={start,a,v,slope,finish}
            start=finish
        end
        for i=0,r.CountTempoTimeSigMarkers(p)-1 do
            local ok,t=r.GetTempoTimeSigMarker(p,i)
            if not ok then return {} end
            if t>=stop then break end
            interval(t)
            if #rows>=8192 then return {} end
        end
        interval(stop)
        return rows
    end
    local lastProject,lastRev,lastState,lastOut,lastKey
    function config.meterPublish(spans,force)
        local r=reaper
        local project=r.EnumProjects(-1,"")
        local owner=r.gmem_read(6000001)
        local state=r.GetProjectStateChangeCount(project)
        if not force and project==lastProject and owner==lastRev and state==lastState then return lastOut end
        local _,length=r.GetProjExtState(project,"Numbers2Notes","MeterLengthQN")
        local bars,out=config.meterRows(project,spans,tonumber(length) or 0,Get_Stretched_ABCD_Index)
        local data={owner,#bars,#out}
        for _,v in ipairs(bars) do
            data[#data+1]=v[1];data[#data+1]=v[2];data[#data+1]=v[3];data[#data+1]=v[4]
        end
        for _,v in ipairs(out) do
            data[#data+1]=v[1];data[#data+1]=v[2];data[#data+1]=v[3]
        end
        local clocks=clockRows(project,bars)
        local key=table.concat(data,"|")
        local times={}
        for i,row in ipairs(clocks) do times[i]=table.concat(row,",") end
        key=key.."@"..table.concat(times,";")
        if force or project~=lastProject or key~=lastKey then
            local rev=math.floor(r.gmem_read(base)/2)*2+2
            r.gmem_write(base,rev-1)
            for i,v in ipairs(data) do r.gmem_write(base+i,v) end
            r.gmem_write(clockBase+1,#clocks)
            for i,row in ipairs(clocks) do
                for j,v in ipairs(row) do r.gmem_write(clockBase+1+(i-1)*5+j,v) end
            end
            r.gmem_write(clockBase,rev)
            r.gmem_write(base,rev)
            lastKey=key
        end
        lastProject,lastRev,lastState,lastOut=project,owner,state,out
        return out
    end
end
gmem_export.arrangerMeterMap=config.meterPublish
-- End meter side channel
-- Arrange grid follows the pulse only in projects opted in this session.
-- REAPER exposes a single shared division for the arrange view and snap.
do
    local r,states=reaper,{}
    local function matches(p,s)
        local _,division,mode,amount=r.GetSetProjectGrid(p,false)
        return division and math.abs(division-s.last)<1e-8 and mode==0
    end
    local function release(p)
        local s=states[p]
        states[p]=nil
        if s and matches(p,s) then
            r.GetSetProjectGrid(p,true,s.division,s.mode,s.amount)
            r.UpdateArrange()
        end
    end
    function config.pulseGridTick()
        if not next(states) then return end
        local p=r.EnumProjects(-1,"")
        local s=states[p]
        if not s then return end
        local state=r.GetPlayStateEx(p)
        local pos=(state&3)~=0 and r.GetPlayPositionEx(p) or r.GetCursorPositionEx(p)
        local n,d=r.TimeMap_GetTimeSigAtTime(p,pos)
        local target=d==8 and (n==6 or n==12) and .375 or .25
        -- Respect manual changes instead of repeatedly overriding the user.
        if s.last and not matches(p,s) then states[p]=nil;return end
        if target~=s.last then
            r.GetSetProjectGrid(p,true,target,0,s.amount)
            s.last=target
            r.UpdateArrange()
        end
    end
    function config.pulseGridMenu(ctx)
        if not r.GetSetProjectGrid then return end
        local p=r.EnumProjects(-1,"")
        if r.ImGui_MenuItem(ctx,"Snap arrange grid to the beat (this session)",nil,states[p]~=nil) then
            if states[p] then release(p) else
                local _,division,mode,amount=r.GetSetProjectGrid(p,false)
                if division then
                    states[p]={division=division,mode=mode,amount=amount}
                    config.pulseGridTick()
                end
            end
        end
        if r.ImGui_IsItemHovered(ctx) then
            r.ImGui_SetTooltip(ctx,"Changes REAPER grid and snapping to one beat. Uses dotted quarters for native 6/8 and 12/8. Disable to restore the previous grid.")
        end
    end
    function config.pulseGridClose()
        local i=0
        while next(states) do
            local p=r.EnumProjects(i,"")
            if not p then break end
            if states[p] then release(p) end
            i=i+1
        end
    end
end
-- End arrange grid

local track_table = config.track_table
local pluginsources = config.pluginsources
local G_startup_missing_report = ""
local verylightgray = reaper.ImGui_ColorConvertDouble4ToU32(.9, .9, .9, 1)
real_song_key = "C"
processing_key = "C"

-----------------------------------------------   GUI VARIABLES AND SETUP

down_key_check = 0
last_element = 0
error_zone = ""
chosentheorychord = 1
chord_charting_area = ""
lead1_charting_area = ""
lead2_charting_area = ""
liveMIDI_playing_timer = 0
current_playing_tone_array = {}
last_play_root = 0
auidition_key_shift = 0
audition_track = nil
lyrics_charting_area = ""
notes_charting_area = "" -- Existing notes remain project-only.
N2N_Lifecycle.chart_notes = ""
function N2N_Lifecycle.chart_notes_tag(value)
    local escaped=(value or ""):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
    return "<chart_notes>\n"..escaped.."\n</chart_notes>\n"
end
function N2N_Lifecycle.read_chart_notes(raw)
    local v=raw:match("<chart_notes>\n(.-)\n</chart_notes>") or ""
    return (v:gsub("&gt;",">"):gsub("&lt;","<"):gsub("&amp;","&"))
end
user_left_section_empty = false
the_OM_fail = ""
OM_ex_warning = ""
cancel_OM_opperation = false
OMfalsesofar = 0
the_itemOM = ""

-- Builder persistence: store selected values, not the potentially large dynamic catalogs.
-- A versioned, hex-escaped scalar format avoids executing project-supplied Lua.
do
    local defaults = config.track_recipe
    local fields = {"active","manual_cue","mode","vsti_choice","vst_choice",
        "audio_choice","preset_choice","patch_pending","drum_arp_mode"}
    local allowed = {harmony=true,grid=true,text=true,playerRow=true,request_new=true}
    for _, k in ipairs(fields) do allowed[k] = true end
    local project, session, last_saved
    local function selected()
        local current = reaper.EnumProjects(-1,"")
        if not current then return end
        -- Core distinguishes a reopened song even if REAPER reuses its pointer.
        if reaper.N2N_DraftContextV1 and reaper.N2N_DraftContextV1() then
            local id = reaper.GetExtState("N2N_CORE_DRAFT_V1","context"):match("^(%d+)/%d+$")
            if id then return current,id end
        end
        return current
    end
    local function ownsSettings()
        local current,id = selected()
        return current and current==project and id==session
    end
    local function cue(key, fallback)
        local _,value = reaper.GetProjExtState(project,"N2N",key)
        for _,mode in ipairs(config.drum_arp_mode_options) do
            if mode==value then return mode end
        end
        return fallback
    end
    function config.SetRenderMode(mode)
        if (mode~=0 and mode~=1) or not ownsSettings() then return false end
        if mode==G_render_mode then return true end
        if reaper.SetProjExtState(project,"N2N","RenderMode",tostring(mode))<=0 then return false end
        G_render_mode=mode
        return true
    end
    local function copy(t)
        if type(t) ~= "table" then return t end
        local out = {}
        for k,v in pairs(t) do out[k] = copy(v) end
        return out
    end
    local function hex(s)
        return (s:gsub(".", function(c) return string.format("%02x", c:byte()) end))
    end
    local function unhex(s)
        assert(#s % 2 == 0 and not s:find("[^0-9a-f]"))
        return (s:gsub("..",function(c) return string.char(tonumber(c,16)) end))
    end
    local function encode(v)
        local t = type(v)
        if t == "boolean" then return v and "b1" or "b0" end
        if t == "number" then return "n"..tostring(v) end
        if t == "string" then return "s"..hex(v) end
        if t == "nil" then return "z" end
        if t == "table" then
            local entries = {}
            for k,val in pairs(v) do
                if type(k) == "string" and type(val) ~= "table" then
                    entries[#entries+1] = hex(k)..":"..encode(val)
                end
            end
            table.sort(entries)
            return "t"..hex(table.concat(entries,","))
        end
        return "z"
    end
    local function decode(s)
        local tag, data = s:sub(1,1), s:sub(2)
        if tag == "z" then return nil end
        if tag == "b" then assert(data=="0" or data=="1"); return data=="1" end
        if tag == "n" then return assert(tonumber(data)) end
        if tag == "s" then return unhex(data) end
        if tag == "t" then
            local out = {}
            for entry in unhex(data):gmatch("[^,]+") do
                local k,v = entry:match("^([0-9a-f]+):(.+)$")
                assert(k and v and v:sub(1,1)~="t")
                out[unhex(k)] = decode(v)
            end
            return out
        end
        error("Invalid builder value")
    end
    local function snapshot()
        local rows, base = {"N2N_BUILDER_1"},0
        for _,tr in ipairs(config.track_recipe) do
            if not tr.is_clone then base = base+1 end
            local row = {tostring(base),tostring(tr.type),tr.is_clone and "1" or "0"}
            for _,k in ipairs(fields) do row[#row+1] = k.."="..encode(tr[k]) end
            for _,k in ipairs({"harmony","grid","text","playerRow","request_new"}) do
                if tr[k]~=nil then row[#row+1]=k.."="..encode(tr[k]) end
            end
            rows[#rows+1] = table.concat(row,"|")
        end
        return table.concat(rows,"\n")
    end
    -- Optional companion to the unchanged V1 recipe. Reject stale row indices
    -- when an older Hub has edited or reordered the saved recipe.
    local function bindings(saved)
        local ids={}
        for i,row in ipairs(config.track_recipe) do
            if row.bound_guid then ids[#ids+1]=i.." "..row.bound_guid end
        end
        if #ids==0 then return "" end
        return table.concat(ids,"\n").."\n\n"..saved
    end
    local function restore(saved)
        assert(#saved < 2000000)
        local rows, base = {},0
        local header, body = saved:match("^([^\n]+)\n(.+)$")
        assert(header=="N2N_BUILDER_1")
        for line in body:gmatch("[^\n]+") do
            local idx,kind,clone,values = line:match("^(%d+)|(%d+)|([01])|(.+)$")
            idx,kind = tonumber(idx),tonumber(kind)
            local template = defaults[idx]
            assert(template and template.type==kind)
            if clone=="0" then assert(idx==base+1); base=idx
            else assert(idx==base and (kind==4 or not template.single)) end
            local tr = copy(template)
            if clone=="1" then
                tr.is_clone=true; tr.divider_before=false; tr.Tr_divider_before=false
            end
            local seen = {}
            for part in values:gmatch("[^|]+") do
                local k,v = part:match("^(%w[%w_]*)=(.+)$")
                assert(k and allowed[k] and not seen[k])
                seen[k]=true
                tr[k]=decode(v)
            end
            for _,k in ipairs(fields) do assert(seen[k]) end
            if tr.type==32 or tr.type==33 then tr.active=false end
            rows[#rows+1]=tr
        end
        -- Step was appended to the recipe; migrate existing projects without
        -- disturbing their original rows, clones or instrument selections.
        while base<#defaults and (defaults[base+1].type==42 or defaults[base+1].type==43) do
            rows[#rows+1]=copy(defaults[base+1])
            rows[#rows].active=false
            base=base+1
        end
        assert(base==#defaults)
        return rows
    end
    function config.LoadBuilderForProject()
        local current,id = selected()
        if not current or (project==current and session==id) then return false end
        project,session = current,id
        local _,mode = reaper.GetProjExtState(project,"N2N","RenderMode")
        G_render_mode = mode=="1" and 1 or 0
        config.drum_cue = cue("DrumCueMode","Every 4 Bars")
        config.arp_cue = cue("ArpCueMode","Every Section")
        G_DRUM_CUE_PLACEMENT,G_ARP_CUE_PLACEMENT = config.drum_cue,config.arp_cue
        local _, saved = reaper.GetProjExtState(project,"N2N","BuilderRecipeV1")
        local ok, rows = pcall(restore,saved or "")
        if ok then
            config.track_recipe=rows
            local _,links=reaper.GetProjExtState(project,"N2N","BuilderLinksV1")
            local ids,recipe=links:match("^(.-)\n\n(.*)$")
            if recipe==saved then
                for i,guid in ids:gmatch("(%d+) ({[%x%-]+})") do
                    if rows[tonumber(i)] then rows[tonumber(i)].bound_guid=guid end
                end
            end
        else
            config.track_recipe=copy(defaults)
            local _, legacy = reaper.GetProjExtState(project,"N2N","RecipeState")
            local _, cues = reaper.GetProjExtState(project,"N2N","ManualCueTrackState")
            -- Legacy positions cannot be trusted if added rows changed the row count.
            for i,tr in ipairs(config.track_recipe) do
                if (tr.type==42 or tr.type==43) and i>#legacy and (#legacy>0 or (saved or "")~="") then tr.active=false end
                if i<=#legacy and (#legacy>=#defaults-2 and #legacy<=#defaults) then tr.active=legacy:sub(i,i)=="1" end
                tr.manual_cue=i<=#cues and (#cues>=#defaults-2 and #cues<=#defaults) and cues:sub(i,i)=="1"
                if tr.type==32 or tr.type==33 then tr.active=false end
            end
            -- Older projects may have tagged tracks but no saved recipe.
            if legacy=="" and (saved or "")=="" and cues=="" then
                local _,built=reaper.GetProjExtState(project,"N2N","SetupCompleteV1")
                local fresh=built~="1"
                for i=0,reaper.CountTracks(project)-1 do
                    local _,tag=reaper.GetSetMediaTrackInfo_String(reaper.GetTrack(project,i),"P_EXT:N2N:ID","",false)
                    if tag and tag~="" then fresh=false;break end
                end
                if fresh then
                    if mode=="" then G_render_mode=1 end
                    config.addDelayReturn(config.track_recipe,copy)
                    config.directHarmony.fresh(project,config.track_recipe)
                end
            end
        end
        config.directHarmony.migrate(project,config.track_recipe)
        last_saved=snapshot()
        return true
    end
    function config.SaveBuilderForProject(force)
        if not ownsSettings() then return end
        local saved=snapshot()
        if (force or saved~=last_saved) and reaper.SetProjExtState(project,"N2N","BuilderRecipeV1",saved)>0 then
            reaper.SetProjExtState(project,"N2N","RenderMode",tostring(G_render_mode))
            local links=bindings(saved)
            if links~="" then
                assert(reaper.SetProjExtState(project,"N2N","BuilderLinksV1",links)>0,"Could not save track identities")
            end
            last_saved=saved
        end
    end
    config.LoadBuilderForProject()
end

-- GROOVE VARIABLES
groove_data = {}
groove_anchors = {}
for i = 1, 32 do
    groove_data[i] = 0.0
    groove_anchors[i] = false
end
-- Default anchors on beat starts for convenience
groove_anchors[1] = true
groove_anchors[9] = true
groove_anchors[17] = true
groove_anchors[25] = true

local JSFX_data_request1 = {
    "Nashville Numbers",
    "Roman Numerals",
    "Relative Letter Labels",
    "Relative Chord Grid",
    "Relative Chords",
    "Relative Chords and bass",
    "Relative Roots and 5ths",
    "Relative Roots",
    "Relative Bass",
    "Absolute Letter Labels",
    "Absolute Chord Grid",
    "Absolute Chords",
    "Absolute Chords and bass",
    "Absolute Roots and 5ths",
    "Absolute Roots",
    "Absolute Bass",
    "Preferred Letter Labels",
    "Preferred Chord Grid",
    "Preferred Chords",
    "Preferred Chords and bass",
    "Preferred Roots and 5ths",
    "Preferred Roots",
    "Preferred Bass"
}

local JSFX_data_request2 = {
    "Unset",
    "C#",
    "D#",
    "F#",
    "G#",
    "A#",
    "Db",
    "Eb",
    "Gb",
    "Ab",
    "Bb",
    "C",
    "D",
    "E",
    "F",
    "G",
    "A",
    "B"
}

header_area = [[Title: 
Writer: 
BPM: 
Meter: 4/4
Key: 
Swing: 
Form: # I V C V C C O]]

chord_charting_area = [[
{#}
- -

{I}




{V}  




{C}




{B}




{O}



]]

-- Interpolate values between checked anchors
function Groove_Interpolate()
    -- 1. Find all active anchor indices
    local indices = {}
    for i = 1, 32 do
        if groove_anchors[i] then
            table.insert(indices, i)
        end
    end

    local count = #indices
    if count == 0 then
        return
    end -- Nothing to do

    -- Single anchor? Flatten the whole board to that value
    if count == 1 then
        local val = groove_data[indices[1]]
        for i = 1, 32 do
            groove_data[i] = val
        end
        Export_Groove_To_GMEM()
        return
    end

    -- 2. Loop through pairs (including the wrap-around)
    for k = 1, count do
        local start_idx = indices[k]
        local end_idx = indices[(k % count) + 1] -- Wraps back to index 1

        local start_val = groove_data[start_idx]
        local end_val = groove_data[end_idx]

        -- Calculate distance (handling wrap)
        local dist = end_idx - start_idx
        if dist < 0 then
            dist = dist + 32
        end

        if dist > 1 then
            local step_val = (end_val - start_val) / dist

            -- Fill the gaps
            for j = 1, dist - 1 do
                local target_idx = (start_idx + j - 1) % 32 + 1
                groove_data[target_idx] = start_val + (step_val * j)
            end
        end
    end

    Export_Groove_To_GMEM()
end

-- Save to GMEM (Offset 5,000,000)
function Export_Groove_To_GMEM()
    -- Ensure we are attached to the right namespace

    for i = 1, 32 do
        -- Lua arrays are 1-based, GMEM is 0-based offset
        -- Write to 5,000,000 to 5,000,031
        reaper.gmem_write(5000000 + (i - 1), groove_data[i])
    end
end

-- GROOVE I/O FUNCTIONS
function Save_Groove()
    local retval, file =
        reaper.JS_Dialog_BrowseForSaveFile("Save Groove Preset", "", "MyGroove.n2ng", "N2N Groove (*.n2ng)\0*.n2ng\0")
    if retval and file ~= "" then
        -- Add extension if missing
        if not file:match("%.n2ng$") then
            file = file .. ".n2ng"
        end

        local f = io.open(file, "w")
        if f then
            for i = 1, 32 do
                f:write(tostring(groove_data[i]) .. "\n")
            end
            f:close()
        end
    end
end

function set_the_time_sig(stk_progression)
    -- Default to 4/4 if missing
    local num = 4
    local den = 4

    stk_progression="\n"..stk_progression
    local _, time_start = stk_progression:find("\n[ \t]*[Mm]eter:")
    if not time_start then _,time_start=stk_progression:find("\n[ \t]*[Tt]ime:") end

    if time_start then
        -- Find end of line
        local line_end = string.find(stk_progression, "\n", time_start)
        if not line_end then
            line_end = string.len(stk_progression)
        end

        -- Extract string "3/4" or "6/8"
        local time_str = string.sub(stk_progression, time_start + 1, line_end)

        -- Find the slash
        local slash = string.find(time_str, "/")

        if slash then
            -- Extract numbers
            local n_str = string.sub(time_str, 1, slash - 1)
            local d_str = string.sub(time_str, slash + 1)

            -- Clean and convert
            num = tonumber(string.match(n_str, "%d+")) or 4
            den = tonumber(string.match(d_str, "%d+")) or 4
        else
            -- Handle "3" or "4" (implied over 4)
            num = tonumber(string.match(time_str, "%d+")) or 4
        end
    end

    return num, den
end

function Load_Groove()
    local retval, file = reaper.GetUserFileNameForRead("", "Load Groove Preset", "n2ng")
    if retval then
        local f = io.open(file, "r")
        if f then
            local i = 1
            for line in f:lines() do
                if i <= 32 then
                    groove_data[i] = tonumber(line) or 0.0
                end
                i = i + 1
            end
            f:close()
        end
    end
end
-- ________________________________________________________ PLUGIN AUDIT SYSTEM

function Check_Plugins_On_Startup()
    G_startup_missing_report = ""
    -- Instantiating FX on a temporary track dirties even an empty project.
    if not reaper.EnumInstalledFX then return false end
    local installed = {}
    for i=0,math.huge do
        local ok,name,ident = reaper.EnumInstalledFX(i)
        if not ok then break end
        name = (name or ""):lower()
        local file = (ident or ""):lower():gsub("\\","/"):match("([^/]+)$") or ""
        installed[file:gsub("%.jsfx$","")] = true
        local js = name:match("^jsi?:%s*(.+)")
        if js then
            installed[js] = true
            if js:match("^padsynth %(") then installed["pad-synth"] = true end
        end
        local synth = name:match("^clapi?:%s*(.+)") or name:match("^vst3i:%s*(.+)")
        if synth and (synth=="surge xt" or synth:match("^surge xt%s*%(")) then installed.surge = true end
    end
    if not next(installed) then return false end
    local missing_log, missing_count = {}, 0
    local core_plugins = {
        {name="pad-synth", source=4},
        {name="SwingProjectMIDI", source=3},
        {name="N2N Chooser", alias="n2n_chooser", source=3},
        {name="N2N Arp", source=3},
        {name="N2N Drum Arranger", source=3},
        {name="Surge XT", alias="surge", source=8}
    }
    for _,plug in ipairs(core_plugins) do
        if not installed[plug.name:lower()] and not installed[plug.alias] then
            missing_count = missing_count + 1
            local source_msg = config.pluginsources[plug.source] or "Unknown Source"
            table.insert(missing_log, "CRITICAL MISSING: '" .. plug.name .. "'\nSource: " .. source_msg)
        end
    end

    if missing_count > 0 then
        G_startup_missing_report =
            "SYSTEM NOT READY: " ..
            missing_count .. " CORE COMPONENTS MISSING\n\n" .. "The script cannot operate without these plugins.\n\n"
        for _, msg in pairs(missing_log) do
            G_startup_missing_report = G_startup_missing_report .. msg .. "\n\n"
        end
        return true
    else
        return false
    end
end

-----------------------------------------------                 AUTO LOAD LAST NUMBERS2NOTES CHART
function LoadLastNumbers2NotesChart()
    local info = debug.getinfo(1, "S")
    local path = info.source:match [[^@?(.*[\/])[^\/]-$]]
    local chordchart_path = path .. "ChordCharts/"
    local filenamewillbe = "Last_Numbers2Notes_Chart.txt"
    local full_path = chordchart_path .. filenamewillbe

    -- 1. SET SAFE DEFAULTS
    if header_area == nil or header_area == "" then
        header_area = [[Title: 
Writer: 
BPM: 
Meter: 4/4
Key: 
Swing: 
Form: # I V C V C B C O]]
    end

    if chord_charting_area == nil or chord_charting_area == "" then
        chord_charting_area = [[
{#}
- -

{I}




{V}  




{C}




{B}




{O}



]]
    end

    if lyrics_charting_area == nil then
        lyrics_charting_area = ""
    end
    if notes_charting_area == nil then
        notes_charting_area = ""
    end

    -- 2. ATTEMPT TO LOAD FILE
    -- Existing projects bind their draft before considering a starting chart.
    local project,projectPath=reaper.EnumProjects(-1,"")
    if (projectPath and projectPath~="") or reaper.CountTracks(project)>0 or reaper.CountProjectMarkers(project)>0 then return end
    local settings = io.open(chordchart_path.."Last_Numbers2Notes_Draft.txt","r") or io.open(full_path,"r")

    if settings ~= nil then
        local readfilecontents = settings:read("*all"):gsub("\r\n","\n")
        settings:close()

        -- Extract the sections
        local _, header_startie = string.find(readfilecontents, "<header_area>\n")
        local header_endie, _ = string.find(readfilecontents, "\n</header_area>")

        local _, chords_startie = string.find(readfilecontents, "<chord_charting_area>\n")
        local chords_endie, _ = string.find(readfilecontents, "\n</chord_charting_area>")

        local _, lyrics_startie = string.find(readfilecontents, "<lyrics_charting_area>\n")
        local lyrics_endie, _ = string.find(readfilecontents, "\n</lyrics_charting_area>")

        local _, notes_startie = string.find(readfilecontents, "<notes_charting_area>\n")
        local notes_endie, _ = string.find(readfilecontents, "\n</notes_charting_area>")

        -- >>> GROOVE TAG FINDER <<<
        local _, gr_start = string.find(readfilecontents, "<groove_data>\n")
        local gr_end, _ = string.find(readfilecontents, "\n</groove_data>")

        -- Load content
        if header_startie and header_endie and header_endie > header_startie then
            header_area = string.sub(readfilecontents, header_startie + 1, header_endie - 1)
        end

        if chords_startie and chords_endie and chords_endie > chords_startie then
            chord_charting_area = string.sub(readfilecontents, chords_startie + 1, chords_endie - 1)
        end

        if lyrics_startie and lyrics_endie and lyrics_endie > lyrics_startie then
            lyrics_charting_area = string.sub(readfilecontents, lyrics_startie + 1, lyrics_endie - 1)
        end

        N2N_Lifecycle.chart_notes = N2N_Lifecycle.read_chart_notes(readfilecontents)
        notes_charting_area = ""
        if notes_startie and notes_endie and notes_endie > notes_startie then
            notes_charting_area = string.sub(readfilecontents, notes_startie + 1, notes_endie - 1)
        end

        -- >>> GROOVE LOADING LOGIC <<<
        -- 1. Default Reset (Important for old files!)
        for i = 1, 32 do
            groove_data[i] = 0.0
        end

        -- 2. Load if tag exists
        if gr_start and gr_end and gr_end > gr_start then
            local gr_str = string.sub(readfilecontents, gr_start + 1, gr_end - 1)

            local idx = 1
            for val in string.gmatch(gr_str, "([^,]+)") do
                if idx <= 32 then
                    groove_data[idx] = tonumber(val) or 0.0
                    idx = idx + 1
                end
            end
        end
        -- 3. Send to GMEM immediately so plugins update
        -- A headless start must not apply another project's last chart groove.
        if not N2N_Lifecycle.managed or N2N_Lifecycle.gui then Export_Groove_To_GMEM() end
    end
end

function Set_Mood2Mode_Parameters(r_tonic, m_center,changes)
    -- Calculate mode based on interval between Parent Major and Modal Center
    local interval = (m_center - r_tonic) % 12
    if interval < 0 then
        interval = interval + 12
    end

    local mode_val = 1 -- Default Major (Ionian)
    if interval == 2 then
        mode_val = 2 -- Dorian
    elseif interval == 4 then
        mode_val = 3 -- Phrygian
    elseif interval == 5 then
        mode_val = 4 -- Lydian
    elseif interval == 7 then
        mode_val = 5 -- Mixolydian
    elseif interval == 9 then
        mode_val = 6 -- Aeolian (Minor)
    elseif interval == 11 then
        mode_val = 7 -- Locrian
    end

    -- Only configured receivers belong to this render.
    for _, row in ipairs(G_DYNAMIC_TABLE) do
        local track = row.track_ptr
        -- Keep skipped recipe slots in place for routing indices.
        local fx_idx = -1
        for j = 0, (track and reaper.TrackFX_GetCount(track) or 0) - 1 do
            local retval, fx_name = reaper.TrackFX_GetFXName(track, j, "")
            if retval and fx_name:find("Mood2Mode") then
                fx_idx = j
                break
            end
        end

        if fx_idx >= 0 then
            -- Param 0 = Slider 1 (Mode 1-7)
            reaper.TrackFX_SetParam(track, fx_idx, 0, mode_val)
            local tonics,centers={{0,r_tonic}},{{0,m_center}}
            if G_render_mode==1 then
                for _,v in ipairs(changes) do
                    local i=tonics[#tonics][1]==v[1] and #tonics or #tonics+1
                    tonics[i]={v[1],v[2]};centers[i]={v[1],(v[2]+interval)%12}
                end
            end
            local ok=pcall(function()
                config.writeStepKeys(track,fx_idx,tonics,1,"MoodParent")
                config.writeStepKeys(track,fx_idx,centers,2,"MoodCenter")
            end)
            if not ok then render_feedback=render_feedback.."Check Mood2Mode key automation.\n" end

            -- Param 3 = Slider 4 (White vs Black Keys)
            if row.type_id == 21 then
                -- Use raw value: 2 = Black Keys 1
                reaper.TrackFX_SetParam(track, fx_idx, 3, 2)
            elseif row.type_id == 22 then
                -- Use raw value: 1 = White Keys
                reaper.TrackFX_SetParam(track, fx_idx, 3, 1)
            end
        end
    end
end

-----------------------------------------------                 CHECK IF A PROJECT IS OPEN
local function is_project_open()
    return reaper.GetProjectName(0, "") ~= ""
end

----------------------------------------------- CHECK OR BUILD "N2N Audition" TRACK
function Ensure_Audition_Track_Exists()
    -- 1. Check if we already have it safely cached
    if audition_track and reaper.ValidatePtr2(0, audition_track, "MediaTrack*") then
        return audition_track
    end

    -- 2. Scan project to see if it exists
    local track_count = reaper.CountTracks(0)
    for i = 0, track_count - 1 do
        local track = reaper.GetTrack(0, i)
        local _, track_name = reaper.GetSetMediaTrackInfo_String(track, "P_NAME", "", false)
        if track_name == "N2N Audition" then
            audition_track = track
            return track
        end
    end
  
    -- 3. Doesn't exist? Create it!
    reaper.InsertTrackAtIndex(reaper.CountTracks(0), false)
    local new_track = reaper.GetTrack(0, reaper.CountTracks(0) - 1)
    reaper.GetSetMediaTrackInfo_String(new_track, "P_NAME", "N2N Audition", true)

    -- Add FX
    reaper.TrackFX_AddByName(new_track, "pad-synth.jsfx", false, -1)
    
    local lex_idx = reaper.TrackFX_AddByName(new_track, "Red Lexikan S2", false, -1)
    if lex_idx >= 0 then
        reaper.TrackFX_SetPreset(new_track, lex_idx, "Plate Nicer Things")
    end

    -- Set Colors and hidden state
    local track_color = reaper.ColorToNative(222, 222, 222) | 0x10000000
    reaper.SetTrackColor(new_track, track_color)
    reaper.SetMediaTrackInfo_Value(new_track, "B_SHOWINTCP", 0)
    reaper.SetMediaTrackInfo_Value(new_track, "B_SHOWINMIXER", 0)
    reaper.SetMediaTrackInfo_Value(new_track, "I_RECARM", 1)
    reaper.SetMediaTrackInfo_Value(new_track, "I_RECMODE", 2)
    reaper.SetMediaTrackInfo_Value(new_track, "B_MUTE", 1)

    -- 4. Try Virtual Keyboard, fallback to All MIDI if not found
    local dev_id = nil
    for j = 0, 64 do
        local retval, nameout = reaper.GetMIDIInputName(j, "")
        if nameout:lower():match("virtual midi keyboard") then
            dev_id = j
            break
        end
    end

    local val = 6112 -- Safe fallback: All MIDI Inputs, All Channels
    if dev_id then
        val = 4096 + 1 + (dev_id << 5)
    end
    reaper.SetMediaTrackInfo_Value(new_track, "I_RECINPUT", val)

    audition_track = new_track
    return new_track
end

-----------------------------------------------                 GUI VARIABLES AND SETUP

render_feedback = ""
r = reaper
local ctx

-- DETECT OS AND SET FONT
local os_name = reaper.GetOS()
font_name = "Consolas" -- Windows Default
font_size = 15
font_small_size = 10

if os_name:match("OSX") or os_name:match("macOS") then
    -- Mac Settings: Bolder, two-word font
    font_name = "Andale Mono"
    font_size = 14
    font_small_size = 9
end

local font, fontsmall -- Existing monospaced chart and miniature annotation fonts.
-- Keep the additional handle on the existing lifecycle table (Lua local limit).
N2N_Lifecycle.ui_family = "Arial"
-- Interface font is a user preference shared across projects.
N2N_Lifecycle.ui_default_family = "Arial"
N2N_Lifecycle.ui_default_size = 14
N2N_Lifecycle.ui_size = N2N_Lifecycle.ui_default_size

function N2N_Lifecycle.init_ui_fonts(context)
    local L = N2N_Lifecycle
    L.ui_families = {}
    L.ui_fonts = {}
    local alternate = os_name:match("Win") and "Tahoma" or "Helvetica"
    -- Attach every candidate before the first frame; switching fonts never
    -- changes the atlas while drawing, or recreates the chart editor.
    local native = (os_name:match("OSX") or os_name:match("macOS")) and "Helvetica Neue"
        or (os_name:match("Win") and "Segoe UI" or "sans-serif")
    for _,family in ipairs({L.ui_default_family,native,"Verdana",alternate,"sans-serif",font_name}) do
        if not L.ui_fonts[family] then
            local sizes = {}
            L.ui_fonts[family] = sizes
            L.ui_families[#L.ui_families+1] = family
            for size=11,18 do
                if family==font_name and size==font_size then
                    sizes[size]=font
                else
                    local ok,candidate = pcall(r.ImGui_CreateFont,family,size)
                    if ok and candidate then
                        local attached=pcall(r.ImGui_Attach,context,candidate)
                        if attached then sizes[size]=candidate end
                    end
                end
            end
        end
    end
    local family=r.GetExtState("Numbers2Notes","InterfaceFamily")
    local size=tonumber(r.GetExtState("Numbers2Notes","InterfaceSize"))
    if L.ui_fonts[family] and L.ui_fonts[family][size] then L.ui_family,L.ui_size=family,size end
    L.ui_font = L.ui_fonts[L.ui_family] and L.ui_fonts[L.ui_family][L.ui_size]
    if not L.ui_font then
        L.ui_family,L.ui_size,L.ui_font=font_name,font_size,font
    end
end

function N2N_Lifecycle.draw_font_menu(context)
    local L=N2N_Lifecycle
    if not r.ImGui_BeginMenu(context,"Fonts") then return end
    local previous,points=L.ui_family,L.ui_size
    for _,family in ipairs(L.ui_families) do
        local label=family==font_name and (family.." (original)") or family
        local candidate=L.ui_fonts[family][L.ui_size]
        if r.ImGui_MenuItem(context,label,nil,L.ui_family==family,candidate~=nil) then
            L.ui_family,L.ui_font=family,candidate
        end
    end
    r.ImGui_Separator(context)
    if r.ImGui_BeginMenu(context,("Size: %d"):format(L.ui_size)) then
        for size=11,18 do
            local candidate=L.ui_fonts[L.ui_family][size]
            if r.ImGui_MenuItem(context,tostring(size),nil,L.ui_size==size,candidate~=nil) then
                L.ui_size,L.ui_font=size,candidate
            end
        end
        r.ImGui_EndMenu(context)
    end
    r.ImGui_Separator(context)
    local default=L.ui_fonts[L.ui_default_family][L.ui_default_size]
    if r.ImGui_MenuItem(context,"Reset to default",nil,false,default~=nil) then
        L.ui_family,L.ui_size,L.ui_font=L.ui_default_family,L.ui_default_size,default
    end
    if previous~=L.ui_family or points~=L.ui_size then
        r.SetExtState("Numbers2Notes","InterfaceFamily",L.ui_family,true)
        r.SetExtState("Numbers2Notes","InterfaceSize",tostring(L.ui_size),true)
    end
    r.ImGui_EndMenu(context)
end

-- Choose a readable foreground using the actual composited RGB background.
function N2N_Lifecycle.foreground(color, background)
    local a = (color & 0xFF) / 255
    local function channel(shift)
        local c = ((color >> shift) & 0xFF) * a + ((background >> shift) & 0xFF) * (1-a)
        c = c / 255
        return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055)^2.4
    end
    local lum = 0.2126*channel(24) + 0.7152*channel(16) + 0.0722*channel(8)
    return lum > 0.179 and 0x000000FF or 0xFFFFFFFF
end

-- Scope chart typography to the field, not the surrounding UI.
function N2N_Lifecycle.panelHeight()
    return math.max(80,N2N_Lifecycle.panel_bottom-select(2,r.ImGui_GetCursorScreenPos(ctx)))
end
function N2N_Lifecycle.panelWidth(base)
    return math.max(1,math.min(base+N2N_Lifecycle.panels.rightExtra,(r.ImGui_GetContentRegionAvail(ctx))))
end
function N2N_Lifecycle.drawRenderFeedback(starter)
    local text=render_feedback or ""
    -- Display-only so the reminder disappears with the starter chart.
    if starter then
        text=text..(text=="" and "" or "\n").."No chart saved in this project. Showing the last chart used. Check it before updating."
    end
    local width=N2N_Lifecycle.panelWidth(592)
    r.ImGui_TextColored(ctx,verylightgray,"Render Feedback")
    r.ImGui_SameLine(ctx)
    if r.ImGui_SmallButton(ctx,"Copy All") then r.ImGui_SetClipboardText(ctx,text) end
    local L=N2N_Lifecycle
    r.ImGui_SameLine(ctx)
    local toggle,wrap=r.ImGui_Checkbox(ctx,"Wrap##feedback",L.wrapFeedback~=false)
    if toggle then L.wrapFeedback=wrap end
    r.ImGui_SameLine(ctx)
    local right=r.ImGui_GetCursorPosX(ctx)+r.ImGui_GetContentRegionAvail(ctx)
    r.ImGui_SetCursorPosX(ctx,math.max(r.ImGui_GetCursorPosX(ctx),right-r.ImGui_CalcTextSize(ctx,"Clear")-16))
    if r.ImGui_SmallButton(ctx,"Clear##render") then
        render_feedback=""
        if not starter then text="" end
    end
    local bg=r.ImGui_GetStyleColor(ctx,r.ImGui_Col_FrameBg())
    local border=r.ImGui_ChildFlags_Borders and r.ImGui_ChildFlags_Borders()
        or r.ImGui_ChildFlags_Border and r.ImGui_ChildFlags_Border() or 0
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),bg)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),N2N_Lifecycle.foreground(bg,N2N_Lifecycle.colors.ui.window))
    if r.ImGui_BeginChild(ctx,"##feedback_zone",width,L.panelHeight(),border) then
        r.ImGui_PushFont(ctx,font)
        local fieldWidth=math.max(1,r.ImGui_GetContentRegionAvail(ctx)-2)
        local columns=math.max(8,math.floor((fieldWidth-20)/math.max(1,(r.ImGui_CalcTextSize(ctx,"M")))))
        if L.wrapFeedback==false then columns=0 end
        -- Cache the visual line breaks. Copy All always uses the original log.
        if L.feedbackSource~=text or L.feedbackColumns~=columns then
            local display=text
            if columns>0 then
                display=text:gsub("[^\r\n]+",function(line)
                    local parts={}
                    while #line>columns do
                        local ok,pos=pcall(utf8.offset,line,columns+1)
                        if not ok or not pos then break end
                        local prefix=line:sub(1,pos-1)
                        local cut=prefix:match(".*()%s") or #prefix
                        parts[#parts+1]=line:sub(1,cut)
                        line=line:sub(cut+1)
                    end
                    parts[#parts+1]=line
                    return table.concat(parts,"\n")
                end)
            end
            L.feedbackSource,L.feedbackColumns,L.feedbackDisplay=text,columns,display
            L.feedbackRows=1+select(2,display:gsub("\n",""))
        end
        local height=math.max(580,L.feedbackRows*r.ImGui_GetTextLineHeight(ctx)+16)
        r.ImGui_InputTextMultiline(ctx,"##feedback_selection",L.feedbackDisplay,fieldWidth,height,r.ImGui_InputTextFlags_ReadOnly())
        r.ImGui_PopFont(ctx)
        if r.ImGui_SetScrollHereY and text~=N2N_Lifecycle.lastFeedback then
            r.ImGui_Dummy(ctx,1,1)
            r.ImGui_SetScrollHereY(ctx,1)
            N2N_Lifecycle.lastFeedback=text
        end
    end
    r.ImGui_EndChild(ctx)
    r.ImGui_PopStyleColor(ctx,2)
end

function N2N_Lifecycle.mono_input(context, label, ...)
    local fg = N2N_Lifecycle.foreground(r.ImGui_GetStyleColor(context,r.ImGui_Col_FrameBg()),N2N_Lifecycle.colors.ui.window)
    r.ImGui_PushFont(context,label:match("^##help") and N2N_Lifecycle.help_font or font)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_Text(),fg)
    local visible_label = label:sub(1,2) ~= "##"
    if N2N_Lifecycle.draft and (label=="##header_area" or label=="##lyrics_charting_area" or label=="##notes_charting_area" or label=="##n2n_chart_notes") then
        label=label.."_"..N2N_Lifecycle.draft.epoch
    end
    local changed, value = r.ImGui_InputTextMultiline(context,visible_label and ("##"..label) or label,...)
    r.ImGui_PopStyleColor(context)
    r.ImGui_PopFont(context)
    if visible_label then
        r.ImGui_SameLine(context)
        r.ImGui_TextColored(context,0xECEFF4FF,label)
    end
    return changed,value
end

function N2N_Lifecycle.transfer_text(context, value)
    r.ImGui_PushTextWrapPos(context,r.ImGui_GetCursorPosX(context)+math.min(564,(r.ImGui_GetContentRegionAvail(context))))
    r.ImGui_TextColored(context,0xECEFF4FF,value)
    r.ImGui_PopTextWrapPos(context)
end

-- Preserve semantic chord/section colors. Hover/press colors must keep the
-- same foreground readable rather than inheriting a bright global hover.
function N2N_Lifecycle.push_musical_button(context,color,background)
    local bg=background or N2N_Lifecycle.colors.ui.window
    local fg=N2N_Lifecycle.foreground(color,bg)
    local alpha=(color & 0xFF)/255
    -- Work from the visible color, including translucent out-of-key chords.
    local function tint(target,amount)
        local out=0xFF
        for _,shift in ipairs({24,16,8}) do
            local c=((color >> shift)&0xFF)*alpha+((bg >> shift)&0xFF)*(1-alpha)
            local v=math.floor(c+(target-c)*amount+.5)
            out=out | (v << shift)
        end
        return out
    end
    local hover=tint(255,.18)
    if N2N_Lifecycle.foreground(hover,bg)~=fg then
        hover=tint(0,.16)
    end
    local active=tint(0,.25)
    if N2N_Lifecycle.foreground(active,bg)~=fg then
        active=tint(255,.30)
    end
    r.ImGui_PushStyleColor(context,r.ImGui_Col_Text(),fg)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_Button(),color)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_ButtonHovered(),hover)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_ButtonActive(),active)
end

-- Dark dialogs are deliberately distinct from the light main controls.
function N2N_Lifecycle.push_dialog_colors(context)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_PopupBg(),0x2E3440FF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_Text(),0xFFFFFFFF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_FrameBg(),0x4C566AFF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_InputTextCursor(),0xFFFFFFFF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_Button(),0x345C82FF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_ButtonHovered(),0x436E99FF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_ButtonActive(),0x294B70FF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_FrameBgHovered(),0x56647AFF)
    r.ImGui_PushStyleColor(context,r.ImGui_Col_FrameBgActive(),0x46536AFF)
end

local click_count, text = 0, ""
local window_flags =  r.ImGui_WindowFlags_MenuBar()

local win_w, win_h = 1305, 805
-- Keep all geometry in ImGui units. Always recompute from the minimum
-- so dragging a corner back and forth never accumulates rounding error.
function N2N_Lifecycle.measurePanels(w,h)
    local dx=math.max(0,math.floor(w-win_w))
    local dy=math.max(0,math.floor(h-win_h))
    local left=dx//2
    return {left=685+left,leftExtra=left,rightExtra=dx-left,
        historyWidth=375+math.floor(dx*.30),
        editorHeight=619+dy,importTop=253+dy//2,biabHeight=197+dy}
end
N2N_Lifecycle.neutralEntry=r.GetExtState("Numbers2Notes","NeutralEntry")=="1"

-- The ImGui context and resources are created on demand, not at startup.
-- A hidden context may be collected by ReaImGui, so do not retain its handles.

GridTrueFalse = true
ChordsTrueFalse = true
ChBassTrueFalse = true
Lead1TrueFalse = true
Lead2TrueFalse = true
BassTrueFalse = true
modal_on = false
show_headers = true
feedback_zone = "Use tabs above for more info and feedback."

--                                                                 IMGUI LINK FUNCTION

function Link(url)
    if not r.CF_ShellExecute then
        r.ImGui_Text(ctx, url)
        return
    end

    local color = r.ImGui_GetStyleColor(ctx, r.ImGui_Col_CheckMark())
    r.ImGui_TextColored(ctx, color, url)
    if r.ImGui_IsItemClicked(ctx) then
        r.CF_ShellExecute(url)
    elseif r.ImGui_IsItemHovered(ctx) then
        r.ImGui_SetMouseCursor(ctx, r.ImGui_MouseCursor_Hand())
    end
end

-- ==============================================================================
-- TRACK BUILDER UI & FX CHOOSER
-- ==============================================================================

local FX_CACHE = nil
local FX_CACHE_BUILT = false

local FXC = {
    open = false,
    tr = nil,
    field = nil,
    filter = "",
    results = {},
    sel = 1,
    instruments_only = false,
    fx_only = false,
    pending_open = false,
    pending_tr = nil,
    pending_field = nil
}

local function BuildFXCache()
    if FX_CACHE_BUILT then
        return
    end
    FX_CACHE = {"Container", "Video processor"}
    for i = 0, math.huge do
        local ret, name = reaper.EnumInstalledFX(i)
        if not ret then
            break
        end
        FX_CACHE[#FX_CACHE + 1] = name
    end
    table.sort(
        FX_CACHE,
        function(a, b)
            return a:lower() < b:lower()
        end
    )
    FX_CACHE_BUILT = true
end

local function Trim(s)
    return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function IsInstrumentFXName(name)
    return name:match("^VSTi: ") or name:match("^VST3i: ") or name:match("^AUi: ") or name:match("^CLAPi: ") or
        name:match("^LV2i: ")
end

local function FXC_TypePass(name)
    if FXC.instruments_only then
        return IsInstrumentFXName(name) ~= nil
    elseif FXC.fx_only then
        return IsInstrumentFXName(name) == nil
    end
    return true
end

local function FXC_UpdateResults()
    local f = Trim(FXC.filter):lower()
    local t = {}

    if f == "" then
        local added = 0
        for i = 1, #FX_CACHE do
            local name = FX_CACHE[i]
            if FXC_TypePass(name) then
                added = added + 1
                t[#t + 1] = {name = name, score = i}
                if added >= 500 then
                    break
                end
            end
        end
    else
        for i = 1, #FX_CACHE do
            local name = FX_CACHE[i]
            if FXC_TypePass(name) then
                local s = name:lower()
                local ok = true
                for w in f:gmatch("%S+") do
                    if not s:find(w, 1, true) then
                        ok = false
                        break
                    end
                end
                if ok then
                    t[#t + 1] = {name = name, score = (#name - #f)}
                end
            end
        end
        table.sort(
            t,
            function(a, b)
                if a.score == b.score then
                    return a.name:lower() < b.name:lower()
                end
                return a.score < b.score
            end
        )
    end

    FXC.results = t
    FXC.sel = math.max(1, math.min(FXC.sel, #t))
end

local function FXChooser_Open(tr_ref, field_name)
    BuildFXCache()
    FXC.tr = tr_ref
    FXC.field = field_name
    FXC.filter = ""
    FXC.sel = 1
    FXC.open = true
    FXC_UpdateResults()
    reaper.ImGui_OpenPopup(ctx, "Choose FX##N2N_FX_CHOOSER")
end

local function FXChooser_CommitSelection()
    local pick = FXC.results[FXC.sel] and FXC.results[FXC.sel].name
    if pick and FXC.tr and FXC.field then
        FXC.tr[FXC.field] = {
            selection_label = pick,
            search = pick,
            preset = ""
        }
        if FXC.field=="vsti_choice" then FXC.tr.patch_pending=true end
    end
    FXC.open = false
    reaper.ImGui_CloseCurrentPopup(ctx)
end

local function FXChooser_Draw()
    if not FXC.open then
        return
    end

    local vp_x, vp_y = reaper.ImGui_Viewport_GetCenter(reaper.ImGui_GetMainViewport(ctx))
    reaper.ImGui_SetNextWindowPos(ctx, vp_x, vp_y, reaper.ImGui_Cond_Appearing(), 0.5, 0.5)
    reaper.ImGui_SetNextWindowSize(ctx, 680, 560, reaper.ImGui_Cond_Appearing())

    local flags = reaper.ImGui_WindowFlags_NoCollapse() | reaper.ImGui_WindowFlags_NoSavedSettings()

    local visible, open = reaper.ImGui_BeginPopupModal(ctx, "Choose FX##N2N_FX_CHOOSER", true, flags)
    if visible and not FXC.tr then
        reaper.ImGui_CloseCurrentPopup(ctx)
        reaper.ImGui_EndPopup(ctx)
        FXC.open=false
        return
    end
    if visible then
        reaper.ImGui_Text(ctx, "Type to filter. Enter = choose. Esc = cancel. Double-click = choose.")
        reaper.ImGui_Separator(ctx)

        do
            local changed
            changed, FXC.instruments_only = reaper.ImGui_Checkbox(ctx, "Instruments only", FXC.instruments_only)
            if changed and FXC.instruments_only then
                FXC.fx_only = false
            end
            reaper.ImGui_SameLine(ctx)
            changed, FXC.fx_only = reaper.ImGui_Checkbox(ctx, "FX only", FXC.fx_only)
            if changed and FXC.fx_only then
                FXC.instruments_only = false
            end
            if changed then
                FXC_UpdateResults()
            end
        end

        reaper.ImGui_SetNextItemWidth(ctx, -1)
        if reaper.ImGui_IsWindowAppearing(ctx) then
            reaper.ImGui_SetKeyboardFocusHere(ctx)
        end
        local changed
        changed, FXC.filter = reaper.ImGui_InputTextWithHint(ctx, "##fx_filter", "Search installed FX...", FXC.filter)
        if changed then
            FXC_UpdateResults()
        end

        if reaper.ImGui_BeginChild(ctx, "##fx_list", 0, -40, 0) then
            for i = 1, #FXC.results do
                local selected = (i == FXC.sel)
                if reaper.ImGui_Selectable(ctx, FXC.results[i].name, selected) then
                    FXC.sel = i
                end
                if reaper.ImGui_IsItemHovered(ctx) and reaper.ImGui_IsMouseDoubleClicked(ctx, 0) then
                    FXC.sel = i
                    FXChooser_CommitSelection()
                end
            end
            reaper.ImGui_EndChild(ctx)
        end

        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_Escape()) then
            FXC.open = false
            reaper.ImGui_CloseCurrentPopup(ctx)
        end
        if
            reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_Enter()) or
                reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_KeypadEnter())
         then
            FXChooser_CommitSelection()
        end

        reaper.ImGui_EndPopup(ctx)
    end
    if not open then
        FXC.open = false
    end
end

-- Safely get text label whether it's a table or a string
local function GetLabel(item)
    if type(item) == "table" then
        return item.selection_label or "Unknown"
    end
    return tostring(item)
end

-- Dropdown Drawer
local function Draw_Dropdown(id, current_val, options, tr_ref, field_name, width, label_fn)
    local changed = false
    local new_val = current_val
    reaper.ImGui_SetNextItemWidth(ctx, width or 230)
    label_fn = label_fn or GetLabel

    local preview_str = label_fn(current_val)

    if reaper.ImGui_BeginCombo(ctx, id, preview_str) then
        for _, option in ipairs(options) do
            local opt_str = label_fn(option)
            local is_selected = (preview_str == opt_str)

            if reaper.ImGui_Selectable(ctx, opt_str, is_selected) then
                if opt_str == "Select Other..." then
                    FXC.pending_open = true
                    FXC.pending_tr = tr_ref
                    FXC.pending_field = field_name
                else
                    new_val = option
                    changed = true
                end
            end
            if is_selected then
                reaper.ImGui_SetItemDefaultFocus(ctx)
            end
        end
        reaper.ImGui_EndCombo(ctx)
    end

    if reaper.ImGui_IsItemHovered(ctx) then reaper.ImGui_SetTooltip(ctx,preview_str) end
    return changed, new_val
end

-- Separate the visible instrument and preset choices while retaining the original
-- recipe records, including preset names, plugin sources and track naming.
function Draw_Builder_Synth_Choices(tr, instrument_x, preset_x)
    local r=reaper
    local function instrument_name(opt)
        if opt.search == "CLAP: Surge XT" then return "Surge" end
        return GetLabel(opt)
    end
    local function preset_name(opt)
        if opt.search == "CLAP: Surge XT" then return GetLabel(opt):gsub("^Surge%s+", "") end
        return opt.preset and opt.preset~="" and opt.preset or "Default"
    end
    local current=tr.vsti_choice
    local instruments,seen={},{}
    for _,opt in ipairs(tr.vsti_list) do
        local name=instrument_name(opt)
        if not seen[name] then instruments[#instruments+1]=opt;seen[name]=true end
    end
    r.ImGui_SameLine(ctx,instrument_x)
    local changed,selected=Draw_Dropdown("##fxpick",current,instruments,tr,"vsti_choice",220,instrument_name)
    if changed and instrument_name(selected)~=instrument_name(current) then
        current=selected;tr.vsti_choice=selected;tr.patch_pending=true
    end
    local family=gmem_export.SynthPatchFamily(current.search)
    local catalog=family and gmem_export.SynthPatchCatalog(family)
    if catalog then
        r.ImGui_SameLine(ctx,preset_x)
        r.ImGui_SetNextItemWidth(ctx,230)
        local preview=current.patch_label or "Default"
        if r.ImGui_BeginCombo(ctx,"##factorypatch",preview) then
            if r.ImGui_Selectable(ctx,"Default",current.patch_raw==nil) then
                local choice={};for k,v in pairs(current) do choice[k]=v end
                choice.patch_raw=nil;choice.patch_label=nil;tr.vsti_choice=choice;tr.patch_pending=true
            end
            for _,bank in ipairs(catalog) do
                if r.ImGui_BeginMenu(ctx,"Bank "..bank.number) then
                    for _,patch in ipairs(bank.patches) do
                        if r.ImGui_Selectable(ctx,patch[2].."##"..patch[1],current.patch_raw==patch[1]) then
                            local choice={};for k,v in pairs(current) do choice[k]=v end
                            choice.patch_raw=patch[1];choice.patch_label=patch[2];tr.vsti_choice=choice
                            tr.patch_pending=true
                            r.ImGui_CloseCurrentPopup(ctx)
                        end
                    end
                    r.ImGui_EndMenu(ctx)
                end
            end
            r.ImGui_EndCombo(ctx)
        end
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,preview) end
        return
    end
    local presets={}
    for _,opt in ipairs(tr.vsti_list) do
        if opt.search==current.search and opt.selection_label~="Select Other..." then presets[#presets+1]=opt end
    end
    if #presets==0 then presets[1]=current end
    r.ImGui_SameLine(ctx,preset_x)
    if #presets==1 then r.ImGui_BeginDisabled(ctx) end
    local picked,choice=Draw_Dropdown("##synthpreset",current,presets,nil,nil,230,preset_name)
    if picked and choice~=current then tr.vsti_choice=choice;tr.patch_pending=true end
    if #presets==1 then r.ImGui_EndDisabled(ctx) end
end

is_track_builder_open = false -- Global state

local track_builder_was_open = false
local drum_catalog_revision = -1
local drum_catalog_scanning = false
local drum_catalog_ready = false

function config.ChartIsBlank(text)
    -- Empty section headings and the default count-in are not music.
    return not (text or ""):gsub("%b{}",""):find("[^%s%-%[%]|]")
end

function Draw_Track_Builder_Modal()
    if is_track_builder_open and config.LoadBuilderForProject() then
        drum_catalog_revision=-1
        FXC.tr,FXC.pending_tr,FXC.pending_open=nil,nil,false
    end
    -- Consume a small in-memory snapshot; never scan preset INIs from the modal.
    if is_track_builder_open and gmem_export.RefreshDrumChoices then
        local instruments,revision,scanning,ready,byFamily = gmem_export.RefreshDrumChoices()
        drum_catalog_scanning,drum_catalog_ready=scanning,ready
        if ready and revision~=drum_catalog_revision then
            drum_catalog_revision=revision
            config.setDrumCatalog(instruments,byFamily)
            for _,tr in ipairs(config.track_recipe) do
                if tr.type == 31 then
                    local prev = tr.vsti_choice
                    local family = prev and (prev.family or gmem_export.DrumInstrumentFamily(prev.search))
                    tr.vsti_list = instruments
                    local selected
                    for _,opt in ipairs(instruments) do if family and opt.family == family then selected=opt;break end end
                    if not selected and prev and not family and prev.search and prev.search~="" then selected=prev end
                    tr.vsti_choice = selected or instruments[1]
                    tr.preset_list,tr.preset_choice = gmem_export.FilterDrumChoices(tr.vsti_choice,tr.preset_choice)
                end
            end
        end
    end
    if is_track_builder_open and not track_builder_was_open then
        reaper.ImGui_OpenPopup(ctx, "Configure N2N Tracks")
    end
    track_builder_was_open = is_track_builder_open

    if not is_track_builder_open then
        return
    end

    local track_recipe = config.track_recipe
    local mode_options = config.mode_options
    local drum_arp_mode_options = config.drum_arp_mode_options

    -- Force standard colors for the modal so it's readable
    N2N_Lifecycle.push_dialog_colors(ctx)

    local vp_x, vp_y = reaper.ImGui_Viewport_GetCenter(reaper.ImGui_GetMainViewport(ctx))
    reaper.ImGui_SetNextWindowPos(ctx, vp_x, vp_y, reaper.ImGui_Cond_Appearing(), 0.5, 0.5)
    reaper.ImGui_OpenPopup(ctx, "Configure N2N Tracks")

    n2n_main_x, n2n_main_y = reaper.ImGui_GetWindowPos(ctx)
    n2n_main_w, n2n_main_h = reaper.ImGui_GetWindowSize(ctx)

    local center_x = n2n_main_x + (n2n_main_w * 0.5)
    local center_y = n2n_main_y + (n2n_main_h * 0.5)

    reaper.ImGui_SetNextWindowPos(ctx, center_x, center_y, reaper.ImGui_Cond_Appearing(), 0.5, 0.5)

    local vw,vh=reaper.ImGui_Viewport_GetSize(reaper.ImGui_GetMainViewport(ctx))
    reaper.ImGui_SetNextWindowSize(ctx,math.min(1160,vw-24),math.min(850,vh-56),reaper.ImGui_Cond_Appearing())
    if reaper.ImGui_BeginPopupModal(ctx, "Configure N2N Tracks", true) then
        reaper.ImGui_Text(ctx, "Configure your N2N Tracks for this project:")
        if drum_catalog_scanning then
            reaper.ImGui_SameLine(ctx)
            reaper.ImGui_TextDisabled(ctx, drum_catalog_ready and "Refreshing drum library..." or "Preparing drum library...")
        end
        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Dummy(ctx, 0, 5)

        local actions = {}

        reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ChildBg(), 0x242933FF)

        -- Reserve the footer while allowing the list to grow with the modal.
        if reaper.ImGui_BeginChild(ctx, "track_list_scroll", 0, -65, 0, reaper.ImGui_WindowFlags_HorizontalScrollbar()) then
            config.directHarmony.builder(ctx)
            reaper.ImGui_Separator(ctx)
            for i, tr in config.directHarmony.order(track_recipe) do
                -- Hide retired automatic cue rows without shifting recipe indices.
                if not ({[0]=true,[1]=true,[4]=true,[5]=true,[6]=true,[7]=true,[15]=true,[32]=true,[33]=true})[tr.type] then
                reaper.ImGui_PushID(ctx, i)

                if tr.IndentMIDI == -1 then
                    if tr.divider_before then
                        reaper.ImGui_Separator(ctx)
                    end
                end

                if tr.IndentMIDI == 0 then
                    if tr.divider_before then
                        reaper.ImGui_Separator(ctx)

                    end
                    reaper.ImGui_Dummy(ctx, 65, 0)
                    reaper.ImGui_SameLine(ctx)
                end

                if tr.IndentMIDI == 1 then
                    reaper.ImGui_Dummy(ctx, 65, 0)
                    reaper.ImGui_SameLine(ctx)
                end

                local rv, checked = reaper.ImGui_Checkbox(ctx, "##act", tr.active)
                if rv then
                    tr.active = checked
                end

                reaper.ImGui_SameLine(ctx)
                reaper.ImGui_SetNextItemWidth(ctx, 350) -- Trimmed text width to keep modal size clean

                -- DYNAMIC TEXT REPLACEMENT: Swap <TYPE SELECT> with the active radio button choice
                local display_label = tr.ItemLabel or ("Type " .. tostring(tr.type))
                if tr.type==31 then display_label="N2N Drum Arranger" end
                if tr.type==30 then display_label=config.returnRole(tr.vst_choice and tr.vst_choice.selection_label).." return" end
                if display_label:find("<TYPE SELECT>") then
                    local mode_str = (G_render_mode == 0) and "Relative" or "Absolute"
                    display_label = display_label:gsub("<TYPE SELECT>", mode_str)
                end

                -- Custom display: Shorten the text if it's too long, or just let it clip cleanly
                reaper.ImGui_Text(ctx, display_label)

                local role_x, instrument_x, preset_x, actions_x = 385, 535, 765, 1005
                local dropdown_x_offset = actions_x
                local list = tr.vsti_list or tr.vst_list or tr.audio_list
                local field = tr.vsti_list and "vsti_choice" or
                    (tr.vst_list and "vst_choice" or (tr.audio_list and "audio_choice" or nil))
                local cur = field and tr[field] or nil

                -- Keep legacy numeric template indices intact; only offer the two
                -- supported synth roles when configuring new tracks.
                if tr.mode then
                    reaper.ImGui_SameLine(ctx, role_x)
                    local mode_changed, new_mode = Draw_Dropdown("##mode", tr.mode,
                        {mode_options[2],mode_options[1]}, nil,nil,140,
                        function(v) return v==mode_options[1] and "N2N Arp" or GetLabel(v) end)
                    if mode_changed then tr.mode = new_mode end
                end

                if tr.vsti_list and cur and tr.type~=31 then
                    Draw_Builder_Synth_Choices(tr,instrument_x,preset_x)
                elseif list and field and cur then
                    reaper.ImGui_SameLine(ctx, instrument_x)
                    local changed, new_val = Draw_Dropdown("##fxpick", cur, list, tr, field, 220)
                    if changed then tr[field] = new_val end
                end

                if tr.type == 31 and drum_catalog_ready and gmem_export.FilterDrumChoices then
                    tr.preset_list,tr.preset_choice = gmem_export.FilterDrumChoices(tr.vsti_choice,tr.preset_choice)
                end
                if tr.preset_list and tr.preset_choice then
                    reaper.ImGui_SameLine(ctx, preset_x)
                    local preset_changed, new_preset =
                        Draw_Dropdown("##presetpick", tr.preset_choice, tr.preset_list, tr, "preset_choice",230)
                    if preset_changed then tr.preset_choice = new_preset end
                end

                if not tr.single then
                    reaper.ImGui_SameLine(ctx, dropdown_x_offset)

                    if reaper.ImGui_Button(ctx, "+") then
                        table.insert(
                            actions,
                            {
                                action = "add",
                                index = i,
                                data = {
                                    type = tr.type,
                                    ItemLabel = tr.ItemLabel,
                                    divider_before = false,
                                    Tr_divider_before = false,
                                    active = true,
                                    single = false,
                                    vsti_choice = tr.vsti_choice,
                                    patch_pending = tr.patch_pending,
                                    vsti_list = tr.vsti_list,
                                    vst_choice = tr.vst_choice,
                                    vst_list = tr.vst_list,
                                    audio_choice = tr.audio_choice,
                                    audio_list = tr.audio_list,
                                    preset_choice = tr.preset_choice,
                                    preset_list = tr.preset_list,
                                    mode = tr.mode,
                                    manual_cue = false,
                                    is_clone = true,
                                    request_new = true,
                                    addchain = tr.addchain,
                                    IndentMIDI = tr.IndentMIDI
                                }
                            }
                        )
                    end

                    if tr.is_clone then
                        reaper.ImGui_SameLine(ctx)
                        if reaper.ImGui_Button(ctx, "-") then
                            table.insert(actions, {action = "remove", index = i})
                        end
                    end
                end

                -- Per instrument, including clones and mode changes.
                local mode_key = 1
                if tr.mode then
                    for idx, name in ipairs(mode_options) do
                        if tr.mode == name then mode_key = idx; break end
                    end
                end
                local template = config.track_table[tr.type] and config.track_table[tr.type][mode_key]
                local has_arranger = false
                if template and template[5] then
                    for _, fx in ipairs(template[5]) do
                        local name = (fx[1] or ""):lower()
                        if name:find("n2n drum arranger",1,true) or name:find("n2n rhythm",1,true) or name:find("n2n arp",1,true) or name:find("n2n step",1,true) or name:find("n2n soundgrid",1,true) then
                            has_arranger = true; break
                        end
                    end
                end
                if tr.active and has_arranger then
                    reaper.ImGui_Dummy(ctx, tr.IndentMIDI >= 0 and 95 or 30, 0)
                    reaper.ImGui_SameLine(ctx)
                    local changed, enabled = reaper.ImGui_Checkbox(ctx, "Advanced - Include a cueing track", tr.manual_cue == true)
                    if changed then tr.manual_cue = enabled end
                    if reaper.ImGui_IsItemHovered(ctx) then
                        reaper.ImGui_SetTooltip(ctx, "Adds an empty Your Cues child track for manual MIDI overrides. Song following works without it. Existing cue tracks are preserved.")
                    end
                end
                reaper.ImGui_PopID(ctx)
                end
            end
            reaper.ImGui_EndChild(ctx)
        end
        reaper.ImGui_PopStyleColor(ctx)

        if #actions > 0 then
            table.sort(
                actions,
                function(a, b)
                    return a.index > b.index
                end
            )
            for _, act in ipairs(actions) do
                if act.action == "add" then
                    table.insert(track_recipe, act.index + 1, act.data)
                elseif act.action == "remove" then
                    table.remove(track_recipe, act.index)
                end
            end
        end

        reaper.ImGui_Dummy(ctx, 0, 5)
        reaper.ImGui_Separator(ctx)
        reaper.ImGui_Dummy(ctx, 0, 5)

        local buildOnly=config.ChartIsBlank(chord_charting_area)
        if reaper.ImGui_Button(ctx, buildOnly and "Build Tracks" or "Build Tracks & Render", 200, 35) then
            if drum_catalog_scanning and not drum_catalog_ready then
                reaper.ShowMessageBox("The initial drum library listing is still being prepared. Please try Build Tracks & Render again after the listing is ready.","Numbers2Notes",0)
            else
            config.SaveBuilderForProject(true)

            is_track_builder_open = false
            reaper.ImGui_CloseCurrentPopup(ctx)
            Start_Render_Coroutine("setup")
            end
        end

        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Cancel", 100, 35) then
            is_track_builder_open = false
            reaper.ImGui_CloseCurrentPopup(ctx)
        end

        if FXC.pending_open then
            FXC.pending_open = false
            FXChooser_Open(FXC.pending_tr, FXC.pending_field)
            FXC.pending_tr, FXC.pending_field = nil, nil
        end

        FXChooser_Draw()
        config.SaveBuilderForProject()
        reaper.ImGui_EndPopup(ctx)
    else
        is_track_builder_open = false
    end

    reaper.ImGui_PopStyleColor(ctx, 9) -- Dialog palette
end

----------------------------------------------- STYLE COLOR MANAGER
local n2n_styles = {
    {reaper.ImGui_Col_WindowBg(), N2N_Lifecycle.colors.ui.window},
    {reaper.ImGui_Col_TitleBg(), N2N_Lifecycle.colors.ui.TitleBg},
    {reaper.ImGui_Col_TitleBgActive(), N2N_Lifecycle.colors.ui.TitleBgActive},
    {reaper.ImGui_Col_TitleBgCollapsed(), N2N_Lifecycle.colors.ui.TitleBgCollapsed},
    {reaper.ImGui_Col_MenuBarBg(), N2N_Lifecycle.colors.ui.MenuBarBg},
    {reaper.ImGui_Col_InputTextCursor(), N2N_Lifecycle.colors.ui.InputTextCursor},
    {reaper.ImGui_Col_Text(), N2N_Lifecycle.colors.ui.Text},
    {reaper.ImGui_Col_ChildBg(), N2N_Lifecycle.colors.ui.ChildBg},
    {reaper.ImGui_Col_PopupBg(), N2N_Lifecycle.colors.ui.PopupBg},
    {reaper.ImGui_Col_BorderShadow(), N2N_Lifecycle.colors.ui.BorderShadow},
    {reaper.ImGui_Col_FrameBg(), N2N_Lifecycle.colors.ui.FrameBg},
    {reaper.ImGui_Col_FrameBgHovered(), N2N_Lifecycle.colors.ui.FrameBgHovered},
    {reaper.ImGui_Col_FrameBgActive(), N2N_Lifecycle.colors.ui.FrameBgActive},
    {reaper.ImGui_Col_ScrollbarBg(), N2N_Lifecycle.colors.ui.ScrollbarBg},
    {reaper.ImGui_Col_Button(), N2N_Lifecycle.colors.ui.button},
    {reaper.ImGui_Col_ButtonHovered(), N2N_Lifecycle.colors.ui.hover},
    {reaper.ImGui_Col_ButtonActive(), N2N_Lifecycle.colors.ui.pressed},
    {reaper.ImGui_Col_Tab(), N2N_Lifecycle.colors.ui.tab},
    {reaper.ImGui_Col_TabHovered(), N2N_Lifecycle.colors.ui.TabHovered},
    {reaper.ImGui_Col_TabActive(), N2N_Lifecycle.colors.ui.selected},
    {reaper.ImGui_Col_TabUnfocused(), N2N_Lifecycle.colors.ui.TabUnfocused},
    {reaper.ImGui_Col_TableHeaderBg(), N2N_Lifecycle.colors.ui.TableHeaderBg},
    {reaper.ImGui_Col_DockingEmptyBg(), N2N_Lifecycle.colors.ui.DockingEmptyBg},
    {reaper.ImGui_Col_TableRowBg(), N2N_Lifecycle.colors.ui.TableRowBg},
    {reaper.ImGui_Col_TableBorderLight(), N2N_Lifecycle.colors.ui.TableBorderLight}
}

local function Push_N2N_Styles(context)
    for _, style in ipairs(n2n_styles) do
        reaper.ImGui_PushStyleColor(context, style[1], style[2])
    end
end

local function Pop_N2N_Styles(context)
    reaper.ImGui_PopStyleColor(context, #n2n_styles)
end
-----------------------------------------------                 IMGUI LOOP FUNCTION

-- Keep the last real editor cursor/selection even while clicking chord
-- buttons elsewhere. Insert directly into the Lua chart string rather
-- than waiting for an InputText callback to become active again.
local chart_editors = {
    [1] = {label="##chord_charting_area", revision=0},
    [7] = {label="##chord_charting_area_letters", revision=0}
}
-- HISTORY: keep the editor independent of rendered MIDI and the last-chart file.
local History = {}
do
    local H, r = History, reaper
    local base = r.GetResourcePath().."/Data/Numbers2Notes/History"
    local charts = debug.getinfo(1,"S").source:match([[^@?(.*[\/])[^\/]-$]]).."ChordCharts"
    local session = r.genGuid()
    local previous, saved, owner, next_check = nil, nil, nil, 0
    local list, view, index, selected, filter = {}, 1, 1, nil, ""
    local views = {"Snapshots", "This Project", "Saved Files"}
    local extra_files = {} -- Explicitly browsed files, for this session only.
    local function project()
        local p, path = r.EnumProjects(-1,"")
        if not path or path=="" then return session..tostring(p) end
        return path
    end
    local function current()
        local values = {}
        for i=1,32 do values[i]=tostring(groove_data[i] or 0) end
        local letters = last_charting_tab==7 and chord_charting_area_letters~=nil
        return {header=header_area or "", text=(letters and chord_charting_area_letters or chord_charting_area) or "",
            mode=letters and 7 or 1, lyrics=lyrics_charting_area or "", notes=notes_charting_area or "",chart_notes=N2N_Lifecycle.chart_notes,
            groove=table.concat(values,",")..","}
    end
    local function pack(c)
        local data=string.pack("<Bs4s4s4s4s4",c.mode,c.header,c.text,c.lyrics,c.notes,c.groove)
        if (c.chart_notes or "")~="" then data=data..string.pack("<s4",c.chart_notes) end
        return data
    end
    local function checksum(s)
        local n=2166136261
        for i=1,#s do n=((n ~ s:byte(i))*16777619) & 0xffffffff end
        return string.pack("<I4",n)
    end
    local function read(path)
        local f=io.open(path,"rb")
        if not f then return end
        local s=f:read("*a")
        f:close()
        return s
    end
    local function write(path,bytes)
        local f=io.open(path,"wb")
        if not f then return false end
        local ok=f:write(bytes)
        return f:close() and ok and read(path)==bytes
    end
    local function unpack_snapshot(bytes)
        local version=bytes and bytes:sub(1,4)
        if (version~="N2H1" and version~="N2H2") or checksum(bytes:sub(9))~=bytes:sub(5,8) then return end
        local ok,who,mode,header,text,lyrics,notes,groove,pos=pcall(string.unpack,"<s4Bs4s4s4s4s4",bytes,9)
        local chart_notes=""
        if ok and version=="N2H2" then
            ok,chart_notes,pos=pcall(string.unpack,"<s4",bytes,pos)
        end
        if ok and pos==#bytes+1 and (mode==1 or mode==7) then
            return {header=header,text=text,lyrics=lyrics,notes=notes,chart_notes=chart_notes,groove=groove,mode=mode},who
        end
    end
    local function files(dir,pattern)
        local names={}
        r.EnumerateFiles(dir,-1)
        local i=0
        while true do
            local name=r.EnumerateFiles(dir,i)
            if not name then break end
            if name:match(pattern) then names[#names+1]=name end
            i=i+1
        end
        return names
    end
    local function snapshots()
        local names=files(base,"^n2n_%d%d%d%d%d%d%d%d%d%d%d%d%d%d_%d+%.n2h$")
        table.sort(names,function(a,b) return a>b end)
        return names
    end
    local function archive(c,who)
        local data=string.pack("<s4",who)..pack(c)
        if previous==data then return true end
        local record=((c.chart_notes or "")=="" and "N2H1" or "N2H2")..checksum(data)..data
        r.RecursiveCreateDirectory(base,0)
        local names=snapshots()
        if names[1] and read(base.."/"..names[1])==record then previous=data;return true end
        local stamp=os.date("%Y%m%d%H%M%S")
        local seq=0
        for _,name in ipairs(names) do
            local num=name:match("^n2n_"..stamp.."_(%d+)")
            if num then seq=math.max(seq,tonumber(num)+1) end
        end
        local path=base.."/n2n_"..stamp..("_%06d.n2h"):format(seq)
        local tmp=path.."."..session..".tmp"
        if not write(tmp,record) or not os.rename(tmp,path) then os.remove(tmp);return false end
        previous=data
        H.refresh=true
        -- Only retire verified snapshots in our private directory. Never prune .txt charts.
        for i=100,#names do
            local old=base.."/"..names[i]
            if unpack_snapshot(read(old)) then os.remove(old) end
        end
        return true
    end
    function H.capture(who)
        local ok,result=pcall(archive,current(),who or owner or project())
        H.failed=not (ok and result)
        return not H.failed
    end
    function H.tick(now)
        if now<next_check then return end
        next_check=now+1
        local key=project()
        if owner~=key then
            if owner then H.capture(owner) end
            owner=key
            H.refresh=true
            H.next_save=now+60
        elseif now>=H.next_save and not render_co then
            H.next_save=now+60
            H.capture()
        end
    end
    local function field(header,name)
        return (("\n"..header):match("\n"..name..":[ \t]*([^\r\n]*)") or "")
    end
    local function legacy(raw)
        if not raw then return end
        raw=raw:gsub("\r\n","\n")
        if not raw:find("<Numbers2NotesProject>",1,true) or not raw:find("</Numbers2NotesProject>",1,true) then return end
        local function get(k) return raw:match("<"..k..">\n(.-)\n</"..k..">") end
        local header,text=get("header_area"),get("chord_charting_area")
        if not header or not text then return end
        local letters=get("history_letters")
        return {header=header,text=letters or text,mode=letters and 7 or 1,lyrics=get("lyrics_charting_area") or "",
            chart_notes=N2N_Lifecycle.read_chart_notes(raw),notes=get("notes_charting_area") or "",groove=get("groove_data") or string.rep("0,",32)}
    end
    local function document(c)
        local numbers=c.text
        if c.mode==7 then numbers=letters_to_numbers(set_the_key(c.header),c.text) end
        local function tag(k,v) return "<"..k..">\n"..v.."\n</"..k..">\n" end
        return "<Numbers2NotesProject>\n"..tag("header_area",c.header)..tag("chord_charting_area",numbers)..
            tag("lyrics_charting_area",c.lyrics)..tag("notes_charting_area",c.notes)..N2N_Lifecycle.chart_notes_tag(c.chart_notes)..tag("groove_data",c.groove)..
            (c.mode==7 and tag("history_letters",c.text) or "").."</Numbers2NotesProject>"
    end
    -- Use the same verified document codec as Save As. Separate editable
    -- recovery from the last successful render, including when closing.
    function H.backupDocument(c)
        c=c or current()
        local bytes=document(c)
        local parsed=legacy(bytes)
        assert(parsed and pack(parsed)==pack(c),"Chart document could not be verified")
        return bytes
    end
    function H.writeChart(kind)
        local c=current()
        local bytes=H.backupDocument(c)
        r.RecursiveCreateDirectory(charts,0)
        local path
        if kind=="backup" then
            local title=field(c.header,"Title"):gsub('[\\/:*?"<>|%c]',"-")
            if title=="" or #title>30 then title="N2Nautobackup" end
            local stem=charts.."/"..title..os.date(" %Y-%m-%d %H-%M-%S")
            path=stem..".txt"
            local index=1
            while read(path) do
                index=index+1
                path=stem.." ("..index..").txt"
            end
        elseif kind=="draft" then
            path=charts.."/Last_Numbers2Notes_Draft.txt"
        else
            assert(kind=="render")
            path=charts.."/Last_Numbers2Notes_Chart.txt"
        end
        local tmp=path.."."..r.genGuid()..".tmp"
        local previous=read(path)
        if previous==bytes then return path end
        assert(write(tmp,bytes),"Failed to verify chart backup")
        if previous then assert(os.rename(path,tmp..".old"),"Cannot preserve previous chart") end
        if not os.rename(tmp,path) then
            if previous then os.rename(tmp..".old",path) end
            error("Could not finalize chart file. Recovery copy at "..tmp)
        end
        if previous then os.remove(tmp..".old") end
        if kind=="backup" then saved={path=path,bytes=bytes,data=pack(c)} end
        return path
    end
    local function error_message(msg) r.MB(msg,"Numbers2Notes",0) end
    local function save_as(c)
        if not r.JS_Dialog_BrowseForSaveFile then
            error_message("Save As is unavailable. Your chart is still open.")
            return false
        end
        r.RecursiveCreateDirectory(charts,0)
        local title=field(c.header,"Title"):gsub('[\\/:*?"<>|%c]',"-")
        if title=="" then title="My chart" end
        local ok,path=r.JS_Dialog_BrowseForSaveFile("Save Chord Chart as...",charts.."/",
            title..os.date(" %Y-%m-%d %H-%M-%S.txt"),".txt")
        if not ok or ok==0 or not path or path=="" then return false end
        if not path:lower():match("%.txt$") then path=path..".txt" end
        local good,bytes=pcall(document,c)
        if not good then error_message("Could not prepare this chart for saving.");return false end
        local parsed=legacy(bytes)
        if not parsed or pack(parsed)~=pack(c) then
            error_message("Could not verify the chart. Your editor is unchanged.")
            return false
        end
        local tmp=path.."."..session..".tmp"
        local function failed()
            os.remove(tmp)
            error_message("Could not save your chart. Choose a different name or folder.")
            return false
        end
        if not write(tmp,bytes) then return failed() end
        local old=read(path)
        if old then
            if r.MB("Replace the existing file?\n\n"..path,"Save chart",4)~=6 then os.remove(tmp);return false end
            if not os.rename(path,tmp..".old") then return failed() end
        end
        if not os.rename(tmp,path) or read(path)~=bytes then
            if old then os.rename(tmp..".old",path) end
            return failed()
        end
        if old then os.remove(tmp..".old") end
        return true,path,bytes
    end
    function H.save()
        local c=current()
        local ok,path,bytes=save_as(c)
        if ok then saved={path=path,bytes=bytes,data=pack(c)};H.capture();H.refresh=true end
        return ok
    end
    function H.reset(mode)
        H.updateAttempt=nil
        N2N_Lifecycle.chartPair=nil
        N2N_Lifecycle.confirm_web=nil
        N2N_Lifecycle.chart_message=nil
        last_charting_tab=mode
        H.goto_tab=mode
        for _,state in pairs(chart_editors) do
            state.buffer=nil
            state.active=false
            state.revision=state.revision+1
        end
    end
    H.draftOwner=project
    function H.lastEditorChart()
        for _,file in ipairs({"Last_Numbers2Notes_Draft.txt","Last_Numbers2Notes_Chart.txt"}) do
            local raw=read(charts.."/"..file)
            local c=legacy(raw)
            if c and c.text:find("%S") then
                c.numbers=raw:gsub("\r\n","\n"):match("<chord_charting_area>\n(.-)\n</chord_charting_area>")
                c.letters=c.mode==7 and c.text or ""
                return c
            end
        end
    end
    function H.attachDraft(mode,starter)
        H.starter=starter and pack(current()) or nil
        owner=project()
        saved,selected=nil,nil
        H.reset(mode)
        H.refresh=true
        H.next_save=r.time_precise()+60
        return owner
    end
    function H.mark_saved(path)
        local bytes=path and read(path)
        local c=legacy(bytes)
        local live=current()
        if c and live.groove==string.rep("0.0,",32) and c.groove==string.rep("0,",32) then
            c.groove=live.groove
        end
        if c and pack(c)==pack(live) then saved={path=path,bytes=bytes,data=pack(c)} end
    end

    local function choose(i)
        index=i
        local entry=list[index]
        selected=nil
        if not entry then return end
        local data=read(entry.path)
        if view==3 then selected=legacy(data) else selected=unpack_snapshot(data) end
        if not selected then return end
        local values={}
        for v in selected.groove:gmatch("[^,]+") do
            local n=tonumber(v)
            if not n or n~=n or math.abs(n)==math.huge then selected=nil;return end
            values[#values+1]=n
        end
        if #values~=32 then selected=nil;return end
        selected.values=values
        selected.preview=selected.header.."\n\n"..selected.text
        if selected.lyrics~="" then selected.preview=selected.preview.."\n\nLyrics\n"..selected.lyrics end
        if selected.chart_notes~="" then selected.preview=selected.preview.."\n\nChart Notes\n"..selected.chart_notes end
        if selected.notes~="" then selected.preview=selected.preview.."\n\nProject Notes\n"..selected.notes end
    end
    local function rebuild(preferred_path)
        H.refresh=false
        local old_path=preferred_path or (list[index] and list[index].path)
        local query=filter:lower()
        list={}
        if view==3 then
            local seen={}
            local function add(name,path)
                if not seen[path] and name:lower():find(query,1,true) then
                    seen[path]=true
                    local stamp=name:match("(%d%d%d%d%-%d%d%-%d%d %d%d%-%d%d%-%d%d)") or ""
                    list[#list+1]={name=name,path=path,order=stamp..name}
                end
            end
            for _,name in ipairs(files(charts,"%.[Tt][Xx][Tt]$")) do
                add(name,charts.."/"..name)
            end
            for path,name in pairs(extra_files) do add(name,path) end
            table.sort(list,function(a,b) return a.order>b.order end)
        else
            local key=project()
            for _,name in ipairs(snapshots()) do
                local path=base.."/"..name
                local c,who=unpack_snapshot(read(path))
                if c and (view==1 or who==key) then
                    local stamp=name:gsub("^n2n_(%d%d%d%d)(%d%d)(%d%d)(%d%d)(%d%d)(%d%d)_.*","%1-%2-%3  %4:%5:%6")
                    local title=field(c.header,"Title")
                    if title=="" then title="Untitled chart" end
                    if (title.." "..stamp):lower():find(query,1,true) then
                        list[#list+1]={name=title,stamp=stamp,path=path}
                    end
                end
            end
        end
        local next_index=1
        for i,entry in ipairs(list) do
            if entry.path==old_path then next_index=i; break end
        end
        choose(next_index)
    end
    -- Truncate only the display label, never a file path or chart text.
    local function fit_label(label,width)
        label=label:gsub("##","# #"):gsub("[%c]"," ")
        if r.ImGui_CalcTextSize(ctx,label)<=width then return label end
        while #label>0 and r.ImGui_CalcTextSize(ctx,label.."â€¦")>width do
            local ok,p=pcall(utf8.offset,label,-1)
            label=label:sub(1,(ok and p or #label)-1)
        end
        return label.."â€¦"
    end
    local function empty_template(c)
        if c.lyrics:find("%S") or c.notes:find("%S") or (c.chart_notes or ""):find("%S") then return false end
        for v in c.groove:gmatch("[^,]+") do if tonumber(v)~=0 then return false end end
        local header=c.header:gsub("%s",""):gsub("BPM:Meter:4/4Key:", "BPM:Key:")
        local text=c.text:gsub("%s","")
        local base="Title:Writer:BPM:Key:Swing:Form:"
        if text=="" then return header=="" or header==base end
        return text=="{#}--{I}{V}{C}{B}{O}" and
            (header==base.."#IVCVCCO" or header==base.."#IVCVCBCO" or header==base.."IVCVCBCO")
    end
    local function needs_save()
        local live=current()
        if H.starter==pack(live) or empty_template(live) then return false end
        if saved and saved.data==pack(live) and read(saved.path)==saved.bytes then return false end
        -- Reopening a project loses the in-memory receipt. Verify the last render on disk.
        local rendered=legacy(read(charts.."/Last_Numbers2Notes_Chart.txt"))
        if not rendered then return true end
        -- REAPER can restore integer groove values as floats.
        local function normalized(c)
            c.groove=c.groove:gsub("([^,]+),",function(v)
                local n=tonumber(v)
                return (n and math.tointeger(n) or v)..","
            end)
            return pack(c)
        end
        return normalized(rendered)~=normalized(live)
    end
    -- Compare the musical input, independent of chart files and the active editor tab.
    local renderKey="RenderedChartV1"
    local cachedHeader,cachedNumbers,cachedSignature
    local groove={}
    local function signature(header,numbers)
        local changed=header~=cachedHeader or numbers~=cachedNumbers
        for i=1,32 do
            local value=groove_data[i] or 0
            if groove[i]~=value then groove[i]=value; changed=true end
        end
        if changed then
            cachedHeader,cachedNumbers=header,numbers
            local bytes=string.pack("<s4s4"..string.rep("d",32),header:gsub("\r\n","\n"),
                numbers:gsub("[ \t]+"," "):gsub("\r\n","\n"),table.unpack(groove))
            local first=string.unpack("<I4",checksum(bytes))
            local second=string.unpack("<I4",checksum(bytes:reverse()))
            cachedSignature=("%d-%08x-%08x"):format(#bytes,first,second)
        end
        return cachedSignature
    end
    -- Letter conversion also depends on the preserved number spelling and
    -- the project that owns it. A different chart can have identical letters.
    local cache,receipt
    function H.editorNumbers()
        local numbers=chord_charting_area or ""
        local letters=chord_charting_area_letters
        if last_charting_tab~=7 or not letters then return numbers end
        local header=header_area or ""
        local p=r.EnumProjects(-1,"")
        local pair=N2N_Lifecycle.chartPair
        if not cache or cache.project~=p or cache.header~=header or cache.numbers~=numbers
            or cache.letters~=letters or cache.pair~=pair then
            cache={project=p,header=header,numbers=numbers,letters=letters,pair=pair,
                result=letters_to_numbers(set_the_key(header),letters)}
        end
        return cache.result
    end
    function H.rememberRender(project,input)
        H.starter=nil
        local header,numbers=input.header or "",input.raw or ""
        local id=signature(header,numbers)
        assert(r.SetProjExtState(project,"N2N",renderKey,id)>0,"Could not record the rendered chart")
        cache=nil
        receipt={project=project,id=id,header=header,numbers=numbers}
        H.updateAttempt=nil
    end
    function H.updateNeeded()
        local p=r.EnumProjects(-1,"")
        local _,prior=r.GetProjExtState(p,"N2N",renderKey)
        if not prior or prior=="" then return false end
        local header,numbers=header_area or "",H.editorNumbers()
        local id=signature(header,numbers)
        if prior==id then return false,id end
        local why="The chart or groove differs from the last render."
        if H.updateAttempt and H.updateAttempt.project==p and H.updateAttempt.id==id and not render_co then
            why="Update did not finish. Check the Render tab for details."
        elseif receipt and receipt.project==p and receipt.id==prior then
            if receipt.header~=header then why="The header changed since the last render."
            elseif receipt.numbers~=numbers then why="The chords changed since the last render."
            else why="The groove changed since the last render." end
        end
        return true,id,why
    end
    function H.updateButton(width,height)
        local highlight=not render_co and H.updateNeeded()
        if highlight then
            -- A gentle four-second cycle. Keep the label fully opaque.
            local t=0.5-0.5*math.cos(r.time_precise()*math.pi/2)
            local color=0x984208FF+(math.floor(22*t+0.5)<<24)+(math.floor(14*t+0.5)<<16)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xFFFFFFFF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),color)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),0xB45409FF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),0x803504FF)
        end
        local clicked=r.ImGui_Button(ctx,"Update",width,height)
        if highlight then r.ImGui_PopStyleColor(ctx,4) end
        if clicked then Action_Update() end
    end
    function H.afterLoad()
        H.loadedProject=r.EnumProjects(-1,"")
    end
    function H.offerUpdate()
        local title="Update arrangement?"
        local project=r.EnumProjects(-1,"")
        if H.loadedProject then
            local target=H.loadedProject
            H.loadedProject=nil
            if target==project and not render_co then
                local changed,id=H.updateNeeded()
                if changed then
                    H.offer={project=project,id=id}
                    r.ImGui_OpenPopup(ctx,title)
                end
            end
        end
        if H.offer and r.ImGui_BeginPopupModal(ctx,title,nil,r.ImGui_WindowFlags_AlwaysAutoResize()) then
            local changed,id=H.updateNeeded()
            local valid=project==H.offer.project and changed and id==H.offer.id and not render_co
            local update,keep=false,false
            if valid then
                r.ImGui_Text(ctx,"The loaded chart differs from the last render.")
                update=r.ImGui_Button(ctx,"Update Arrangement")
                r.ImGui_SameLine(ctx)
                keep=r.ImGui_Button(ctx,"Load Chart Only")
            end
            if not valid or update or keep then
                H.offer=nil
                r.ImGui_CloseCurrentPopup(ctx)
            end
            r.ImGui_EndPopup(ctx)
            if update then Action_Update() end
        end
    end
    local function patternReport(message,success)
        if success and H.patternProgress then
            H.patternProgress.complete=r.time_precise()+2
        else H.patternProgress=nil end
        render_feedback=(render_feedback or "").."\n"..message.."\n"
        config.select_render=true
        if charting_tab_mode==8 then H.goto_tab=last_charting_tab==7 and 7 or 1 end
    end
    local function prepareChart(bytes)
        local c=assert(legacy(bytes),"Unreadable backup chart.")
        local values={}
        for v in c.groove:gmatch("([^,]+),") do
            local n=tonumber(v)
            assert(n and n==n and math.abs(n)<math.huge,"Invalid chart groove.")
            values[#values+1]=n
        end
        assert(#values==32 and not c.groove:find(",,",1,true) and c.groove:sub(-1)==",","Incomplete chart groove.")
        local numbers=assert(bytes:gsub("\r\n","\n"):match("<chord_charting_area>\n(.-)\n</chord_charting_area>"))
        local before=H.backupDocument()
        return function()
            assert(before==H.backupDocument(),"Chart changed during restore. The current chart was kept.")
            assert(H.capture(),"Could not save current chart to History.")
            -- The bank service runs before draft.begin. Apply inside the editor
            -- frame so Core observes the change under the original session.
            H.restored={stamp=r.GetExtState("N2N_CORE_DRAFT_V1","context"),apply=function()
                header_area,lyrics_charting_area,notes_charting_area=c.header,c.lyrics,c.notes
                N2N_Lifecycle.chart_notes=c.chart_notes or ""
                chord_charting_area_letters=c.mode==7 and c.text or nil
                chord_charting_area=numbers
                for i=1,32 do groove_data[i]=values[i] end
                H.reset(c.mode)
                H.starter=nil
                H.refresh=true
                H.capture()
            end}
            N2N_Lifecycle.gui=true
        end
    end
    local function currentSession(stamp)
        return r.N2N_DraftContextV1() and stamp==r.GetExtState("N2N_CORE_DRAFT_V1","context")
    end
    function H.patternFrame()
        if H.restored then
            local pending=H.restored
            H.restored=nil
            if currentSession(pending.stamp) then pending.apply()
            else patternReport("Project changed. Chart was not applied.") end
        end
        local request=H.patternRequest
        if not request then return end
        H.patternRequest=nil
        local action,stamp=request:match("^patterns:(%a+):(%d+/%d+)$")
        if not action or not currentSession(stamp) then return patternReport("Project changed. Please try again.") end
        if gmem_export.BackupRunning or render_co or is_track_builder_open or H.patternReview then
            return patternReport("Finish the current operation before starting another.")
        end
        if r.GetPlayStateEx(0)~=0 then return patternReport("Stop playback before backing up or restoring patterns.") end
        local chart=action=="backupchart" or action=="restorechart"
        config.select_render=true
        if charting_tab_mode==8 then H.goto_tab=last_charting_tab==7 and 7 or 1 end
        H.patternProgress=nil
        if action=="backup" or action=="backupchart" then
            H.patternProgress={progress=true,title=chart and "Back Up All Patterns and Chart" or "Back Up All Patterns"}
            gmem_export.BackUpPatterns(chart and H.backupDocument or nil,patternReport)
        elseif action=="restore" or action=="restorechart" then
            local ready,why=gmem_export.PatternDestinations()
            if not ready then
                H.patternReview={stamp=stamp,title="N2N sequencer tracks",message=tostring(why),choices={{"Close",2}},notice=true}
                return patternReport(tostring(why))
            end
            local dir=r.GetResourcePath().."/Data/Numbers2Notes/Pattern Backups/"
            local files={}
            r.EnumerateSubdirectories(dir,-1)
            local i=0
            while true do
                local folder=r.EnumerateSubdirectories(dir,i)
                if not folder then break end
                i=i+1
                local root=dir..folder.."/"
                if not folder:match("%.partial$") and r.file_exists(root.."Manifest.tsv")
                    and (not chart or r.file_exists(root.."Chart.txt")) then files[#files+1]=folder end
            end
            table.sort(files,function(a,b)
                local function date(s) return s:match("%d%d%d%d%-%d%d%-%d%d %d%d%-%d%d%-%d%d") or "" end
                if date(a)==date(b) then return a>b end
                return date(a)>date(b)
            end)
            H.patternReview={stamp=stamp,dir=dir,files=files,chart=chart,
                title=chart and "Restore All Patterns and Chart" or "Restore Pattern Backup",
                message=#files>0 and "Choose a backup to review." or "No matching backups here. Browse for Manifest.tsv.",
                choices={{"Review Backup",6},{"Browse...",8},{"Cancel",2}}}
        end
    end
    function H.patternDialog()
        local q=H.patternReview or H.patternProgress
        if not q then return end
        local x,y=r.ImGui_GetWindowPos(ctx)
        local w,h=r.ImGui_GetWindowSize(ctx)
        q.parentX,q.parentY=x+w/2,y+h/2
        if q.progress then
            if q.complete and r.time_precise()>=q.complete then H.patternProgress=nil;return end
            gmem_export.DrawPatternDialog(q)
            return
        end
        if not currentSession(q.stamp) then
            H.patternReview=nil
            return patternReport("Project changed. Restore cancelled.")
        end
        local done,answer=gmem_export.DrawPatternDialog(q)
        if not done then return end
        if answer==2 then
            H.patternReview=nil
            if q.notice then return end
            return patternReport("Restore cancelled.")
        end
        if q.files then
            if answer==8 then
                local called,ok,path=pcall(gmem_export.BrowsePatternBackup,q.dir)
                if not called then q.message=tostring(ok);return end
                if not ok or not path or path=="" then return end
                q.path=path
            elseif q.selection then q.path=q.dir..q.selection.."/Manifest.tsv"
            else return end
            local ok,plan=pcall(gmem_export.ReviewPatternBackup,q.path,q.chart)
            if not ok then q.message=tostring(plan);patternReport(q.message);return end
            q.files=nil
            q.plan=plan
            q.message=q.path:gsub("\\","/"):match("([^/]+)/Manifest%.tsv$") or q.path
            q.message=q.message.."\n\nChoose a destination for each saved track. Only selected tracks will change. Saved modes and kits will be loaded."..
                (q.chart and "\nThe editable chart will also be replaced. Press F8 later to update the arrangement." or "\nYour chart stays as it is.")..
                "\nN2N will create a recovery copy first."
            q.choices={{q.chart and "Load Selected Patterns and Chart" or "Load Selected Patterns",6},{"Cancel",2}}
        elseif answer==6 then
            H.patternReview=nil
            q.progress=true
            q.restore=true
            q.title="Loading selected patterns"
            H.patternProgress=q
            gmem_export.BackUpPatterns(q.chart and H.backupDocument or nil,patternReport,
                {path=q.path,plan=q.plan,prepareChart=q.chart and prepareChart or nil})
        end
    end
    local function load_chart(c)
        if not c or render_co then return end
        if needs_save() and not H.save() then return end
        if not H.capture() then
            error_message("Could not keep a history copy. Your current chart is still open.")
            return
        end
        local numbers=c.text
        if c.mode==7 then
            local ok,value=pcall(letters_to_numbers,set_the_key(c.header),c.text)
            if not ok or type(value)~="string" then
                error_message("Could not read this chart. Your current chart is still open.")
                return
            end
            numbers=value
        end
        header_area,lyrics_charting_area,notes_charting_area=c.header,c.lyrics,c.notes
        N2N_Lifecycle.chart_notes=c.chart_notes or ""
        chord_charting_area_letters=c.mode==7 and c.text or nil
        chord_charting_area=numbers
        for i=1,32 do groove_data[i]=c.values[i] end
        H.reset(c.mode)
        H.afterLoad()
        H.refresh=true
        H.capture()
    end
    local function button(label,enabled)
        if not enabled then r.ImGui_BeginDisabled(ctx) end
        local clicked=r.ImGui_Button(ctx,label)
        if not enabled then r.ImGui_EndDisabled(ctx) end
        return enabled and clicked
    end
    local function historyTip(text)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0x000000FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_PopupBg(),0xF2F5F8FF)
        r.ImGui_SetTooltip(ctx,text)
        r.ImGui_PopStyleColor(ctx,2)
    end
    function H.draw()
        if H.refresh then rebuild() end
        local full_width=r.ImGui_GetContentRegionAvail(ctx)
        local gap=8
        local left_width=math.min(N2N_Lifecycle.panels.historyWidth,math.floor(full_width*.32))
        local right_width=math.max(1,full_width-left_width-gap)
        local height=N2N_Lifecycle.panels.editorHeight
        local border=r.ImGui_ChildFlags_Borders and r.ImGui_ChildFlags_Borders()
            or r.ImGui_ChildFlags_Border and r.ImGui_ChildFlags_Border() or true

        -- Browser pane: scope, search, browse, and a conventional scrollable file list.
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),0x344454FF)
        if r.ImGui_BeginChild(ctx,"##HistoryBrowser",left_width,height,border) then
            r.ImGui_TextColored(ctx,0xECEFF4FF,"Chart History")
            for i,name in ipairs(views) do
                if i>1 then r.ImGui_SameLine(ctx) end
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xECEFF4FF)
                if r.ImGui_RadioButton(ctx,name,view==i) then
                    if view~=i then view=i; list={}; choose(1); rebuild() end
                end
                if r.ImGui_IsItemHovered(ctx) then
                    r.ImGui_SetTooltip(ctx,({"History snapshots from all projects","Snapshots for this project only","Saved .txt chart files, including browsed files"})[i])
                end
                r.ImGui_PopStyleColor(ctx)
            end
            local search_width=r.ImGui_GetContentRegionAvail(ctx)
            r.ImGui_SetNextItemWidth(ctx,math.max(40,search_width-86))
            local changed,value=r.ImGui_InputTextWithHint(ctx,"##history_search","Search charts...",filter)
            if changed then filter=value; rebuild() end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx,"Browse...",78,0) then
                local ok,path=r.GetUserFileNameForRead(charts.."/","Preview a saved chord chart","txt")
                if ok and path and path~="" then
                    path=path:gsub("\\","/")
                    extra_files[path]=path:match("([^/]+)$") or path
                    view,filter=3,""
                    rebuild(path)
                end
            end
            r.ImGui_TextColored(ctx,0xD2DCE6FF,("%d %s"):format(#list,#list==1 and "chart" or "charts"))
            r.ImGui_SameLine(ctx)
            if r.ImGui_SmallButton(ctx,"Refresh") then rebuild() end
            r.ImGui_Separator(ctx)

            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),0x263544FF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xF0F4F8FF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Header(),0x365E83FF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_HeaderHovered(),0x466C8BFF)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_HeaderActive(),0x284A69FF)
            if r.ImGui_BeginChild(ctx,"##HistoryResults",0,0,0) then
                local width=r.ImGui_GetContentRegionAvail(ctx)-12
                local moved=false
                if #list>0 and r.ImGui_IsWindowFocused(ctx) then
                    local delta=r.ImGui_IsKeyPressed(ctx,r.ImGui_Key_DownArrow(),true) and 1
                        or r.ImGui_IsKeyPressed(ctx,r.ImGui_Key_UpArrow(),true) and -1 or 0
                    local nextIndex=math.max(1,math.min(#list,index+delta))
                    if nextIndex~=index then choose(nextIndex); moved=true end
                end
                for i,entry in ipairs(list) do
                    r.ImGui_PushID(ctx,entry.path)
                    local label=fit_label(entry.name,width)
                    if entry.stamp then label=label.."\n"..entry.stamp end
                    if r.ImGui_Selectable(ctx,label.."##history_file",i==index) then choose(i) end
                    if moved and i==index and not r.ImGui_IsItemVisible(ctx) then r.ImGui_SetScrollHereY(ctx,.5) end
                    if r.ImGui_IsItemHovered(ctx) then
                        historyTip(entry.name..(entry.stamp and "\n"..entry.stamp or "").."\n"..entry.path)
                    end
                    r.ImGui_PopID(ctx)
                end
                if #list==0 then r.ImGui_Text(ctx,"No matching charts.") end
                r.ImGui_EndChild(ctx)
            end
            r.ImGui_PopStyleColor(ctx,5)
            r.ImGui_EndChild(ctx)
        end
        r.ImGui_PopStyleColor(ctx)

        r.ImGui_SameLine(ctx,nil,gap)
        -- Preview pane: selecting a file never modifies the working chart.
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ChildBg(),0x344454FF)
        if r.ImGui_BeginChild(ctx,"##HistoryPreviewPane",right_width,height,border) then
            local entry=list[index]
            local width=r.ImGui_GetContentRegionAvail(ctx)
            r.ImGui_TextColored(ctx,0xECEFF4FF,entry and fit_label(entry.name,width-4) or "Chart Preview")
            if entry and r.ImGui_IsItemHovered(ctx) then historyTip(entry.path) end
            r.ImGui_TextColored(ctx,0xD2DCE6FF,entry and (entry.stamp or "Saved file") or "Select a chart to preview")
            r.ImGui_Separator(ctx)
            local empty=entry and "This file could not be read. Try another chart." or
                (view==3 and "No matching chart files." or "No snapshots yet. Try Saved Files for earlier charts.")
            local w,h=r.ImGui_GetContentRegionAvail(ctx)
            local footer=r.ImGui_GetFrameHeightWithSpacing(ctx)*2+6
            N2N_Lifecycle.mono_input(ctx,"##history_preview_"..(entry and entry.path or "empty"),
                selected and selected.preview or empty,w,math.max(40,h-footer),r.ImGui_InputTextFlags_ReadOnly())
            if button("Load Chart",selected and not render_co) then
                H.requestLoad(selected)
            end
            r.ImGui_SameLine(ctx)
            if button("Save As...",selected~=nil) then
                if save_as(selected) then H.refresh=true end
            end
            r.ImGui_SameLine(ctx)
            r.ImGui_TextColored(ctx,0xD2DCE6FF,"Read-only preview")
            if H.failed then r.ImGui_TextColored(ctx,0xFFD0A0FF,"History could not save a copy. Use File > Save as...") end
            r.ImGui_EndChild(ctx)
        end
        r.ImGui_PopStyleColor(ctx)

        H.loadPrompt()
    end
    function H.requestLoad(c)
        if render_co or not c then return end
        if needs_save() then
            H.pending=c; H.ask_to_load=true
            H.pendingOwner=r.EnumProjects(-1,"")
        else load_chart(c) end
    end
    function H.loadPrompt()
        if H.ask_to_load then
            H.ask_to_load=false
            r.ImGui_OpenPopup(ctx,"Save your current chart first")
        end
        if r.ImGui_BeginPopupModal(ctx,"Save your current chart first",nil,r.ImGui_WindowFlags_AlwaysAutoResize()) then
            r.ImGui_Text(ctx,"Save the chart you're working on before loading this one.")
            if r.ImGui_Button(ctx,"Save and Load") then
                r.ImGui_CloseCurrentPopup(ctx)
                if H.pendingOwner==r.EnumProjects(-1,"") then load_chart(H.pending) end
                H.pending=nil
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx,"Cancel") then H.pending=nil;r.ImGui_CloseCurrentPopup(ctx) end
            r.ImGui_EndPopup(ctx)
        end
    end
end
-- End HISTORY


local function get_chart_text(mode)
    return (mode==7 and chord_charting_area_letters or chord_charting_area) or ""
end
local function set_chart_text(mode,value)
    if mode==7 then chord_charting_area_letters=value
    else chord_charting_area=value end
end
local function chart_range(state,buffer)
    if state.buffer~=buffer then return #buffer,#buffer end
    local a=math.max(0,math.min(#buffer,state.first or #buffer))
    local b=math.max(0,math.min(#buffer,state.last or a))
    return math.min(a,b),math.max(a,b)
end
local function queue_chart_insert(value,mode)
    mode=mode or (charting_tab_mode==7 and 7 or 1)
    local state=chart_editors[mode]
    local buffer=get_chart_text(mode)
    local a,b=chart_range(state,buffer)
    local result=buffer:sub(1,a)..value..buffer:sub(b+1)
    set_chart_text(mode,result)
    state.buffer=result
    state.first=a+#value
    state.last=state.first
    -- An active ImGui text field can otherwise write its old internal
    -- buffer back over an external edit. Give it a fresh ID only when
    -- a programmatic edit interrupts active keyboard editing.
    if state.active then
        state.revision=state.revision+1
        state.active=false
    end
end
local function insert_number_text(value)
    if charting_tab_mode==7 then
        queue_chart_insert(numbers_to_letters(set_the_key(header_area),value),7)
    else queue_chart_insert(value,1) end
end
local chart_callback
function N2N_Lifecycle.create_gui()
    if ctx and (not r.ImGui_ValidatePtr or r.ImGui_ValidatePtr(ctx,"ImGui_Context*")) then return end
    ctx = r.ImGui_CreateContext("Numbers2Notes")
    font = r.ImGui_CreateFont(font_name,font_size)
    fontsmall = r.ImGui_CreateFont(font_name,font_small_size)
    r.ImGui_Attach(ctx,font)
    r.ImGui_Attach(ctx,fontsmall)
    N2N_Lifecycle.help_font=r.ImGui_CreateFont(font_name,12)
    r.ImGui_Attach(ctx,N2N_Lifecycle.help_font)
    N2N_Lifecycle.init_ui_fonts(ctx)
    if gmem_export.InitTrackFonts then gmem_export.InitTrackFonts(ctx,font_name,font_size,font_small_size) end
    chart_callback=r.ImGui_CreateFunctionFromEEL([[
    callback_ran=1;
    saved_first=min(SelectionStart,SelectionEnd);
    saved_last=max(SelectionStart,SelectionEnd);
    saved_first==saved_last ? (
        saved_first=CursorPos;
        saved_last=CursorPos;
    );
]])
    r.ImGui_Attach(ctx,chart_callback)
    local vp = r.ImGui_GetMainViewport(ctx)
    local vx,vy = r.ImGui_Viewport_GetPos(vp)
    local vw,vh = r.ImGui_Viewport_GetSize(vp)
    r.ImGui_SetNextWindowSize(ctx,win_w,win_h,r.ImGui_Cond_FirstUseEver())
    r.ImGui_SetNextWindowPos(ctx,vx+(vw-win_w)/2,vy+(vh-win_h)/2,r.ImGui_Cond_FirstUseEver())
    r.ImGui_SetNextWindowCollapsed(ctx,false,r.ImGui_Cond_FirstUseEver())
    r.ImGui_SetNextWindowBgAlpha(ctx,1)
end
function N2N_Lifecycle.publish_gui_state()
    local value=N2N_Lifecycle.gui and "1" or "0"
    if N2N_Lifecycle.managed and N2N_Lifecycle.published_gui~=value then
        r.SetExtState(N2N_Lifecycle.section,"gui",value,false)
        N2N_Lifecycle.published_gui=value
    end
end

function N2N_Lifecycle.hide_gui()
    N2N_Lifecycle.gui=false
    N2N_Lifecycle.reveal=true
    -- Finish the current frame before this function is called. No ImGui calls
    -- are made on subsequent hidden cycles; recreate all resources on reopen.
    for _,state in pairs(chart_editors) do state.active=false end
    if gmem_export.ResetDrumFallbackGUI then gmem_export.ResetDrumFallbackGUI() end
    -- Keep the handles only for an immediate reopen. ReaImGui will collect
    -- idle resources; create_gui validates them before reuse.
    if not r.ImGui_ValidatePtr then
        ctx,font,fontsmall,chart_callback=nil,nil,nil,nil
        N2N_Lifecycle.ui_font=nil
        N2N_Lifecycle.ui_fonts=nil
    end
    if r.JS_Window_Find and r.JS_Window_Show then
        local hwnd=r.JS_Window_Find("Numbers2Notes - Nashville Number Charts for Reaper",true)
        if hwnd then r.JS_Window_Show(hwnd,"HIDE") end
    end
    if N2N_Lifecycle.opened then
        History.capture()
        pcall(config.SaveBuilderForProject)
        local ok,err=pcall(History.writeChart,"draft")
        if not ok then r.ShowConsoleMsg("N2N chart save: "..tostring(err).."\n") end
    end
    N2N_Lifecycle.opened=false
    N2N_Lifecycle.publish_gui_state()
end
local function draw_chart_editor(mode,width,height)
    local state=chart_editors[mode]
    local buffer=get_chart_text(mode)
    r.ImGui_Function_SetValue(chart_callback,"callback_ran",0)
    local changed,new_text=N2N_Lifecycle.mono_input(ctx,state.label.."_"..state.revision,buffer,width,height,
        r.ImGui_InputTextFlags_AllowTabInput()|r.ImGui_InputTextFlags_CallbackAlways(),chart_callback)
    if changed then set_chart_text(mode,new_text) end
    state.active=r.ImGui_IsItemActive(ctx)
    -- A callback during deactivation must not replace the last genuine
    -- caret position with a stale or reset position from the editor.
    if state.active and r.ImGui_Function_GetValue(chart_callback,"callback_ran")~=0 then
        state.buffer=get_chart_text(mode)
        state.first=r.ImGui_Function_GetValue(chart_callback,"saved_first")
        state.last=r.ImGui_Function_GetValue(chart_callback,"saved_last")
    end
end

local function Draw_Sticky_Mini_Chord_Bar(context)
    local is_ctrl_down = reaper.ImGui_IsKeyDown(context, reaper.ImGui_Mod_Ctrl())

    -- === TWEAKABLE LAYOUT VARIABLES ==================================
    local helper_text_y_offset = 8 -- Nudges the "See Entry tab..." text
    local labels_y_offset = -11 -- Nudges the black F1-F6 labels (Negative = UP relative to the button)
    local buttons_y_offset = 2 -- Nudges the colored chord buttons

    local button_width = 25
    local button_height = 18
    local start_x_buttons = 504+N2N_Lifecycle.panels.leftExtra -- Where the first button starts
    local horizontal_spacing = 31 -- Space between each button block
    -- =================================================================

    -- Anchor ourselves to the current line (the Tab Bar)
    reaper.ImGui_SameLine(context, 345+N2N_Lifecycle.panels.leftExtra)
    local anchor_y = reaper.ImGui_GetCursorPosY(context)

    -- Draw Helper Text
    reaper.ImGui_SetCursorPosY(context, anchor_y + helper_text_y_offset)
    reaper.ImGui_PushFont(context, fontsmall)
    reaper.ImGui_PushStyleColor(context, reaper.ImGui_Col_Text(), verylightgray)
    reaper.ImGui_Text(context, "More chords in Entry")
    reaper.ImGui_PopFont(context)
    reaper.ImGui_PopStyleColor(context, 1)
    local quick_chords = {
        {label = "1", val = {"", "       ", {0, 4, 7}}, fkey = "F1", imkey = reaper.ImGui_Key_F1()},
        {label = "2m", val = {"m", "m      ", {0, 3, 7}}, fkey = "F2", imkey = reaper.ImGui_Key_F2()},
        {label = "3m", val = {"m", "m      ", {0, 3, 7}}, fkey = "F3", imkey = reaper.ImGui_Key_F3()},
        {label = "4", val = {"", "       ", {0, 4, 7}}, fkey = "F4", imkey = reaper.ImGui_Key_F4()},
        {label = "5", val = {"", "       ", {0, 4, 7}}, fkey = "F5", imkey = reaper.ImGui_Key_F5()},
        {label = "6m", val = {"m", "m      ", {0, 3, 7}}, fkey = "F6", imkey = reaper.ImGui_Key_F6()}
    }
    local quick_roots = {"1", "2", "3", "4", "5", "6"}

    -- Grab the DrawList to paint text outside the layout engine
    local draw_list = reaper.ImGui_GetWindowDrawList(context)
    local black_color = reaper.ImGui_ColorConvertDouble4ToU32(0, 0, 0, 1)

    for i, c in ipairs(quick_chords) do
        local current_root = quick_roots[i]
        local clean_name = c.val[1]
        local cur_x = start_x_buttons + ((i - 1) * horizontal_spacing)

        -- Position the cursor for the BUTTON
        reaper.ImGui_SetCursorPosY(context, anchor_y + buttons_y_offset)
        reaper.ImGui_SameLine(context, cur_x)

        -- Grab the absolute screen position where the button WILL be drawn
        local btn_screen_x, btn_screen_y = reaper.ImGui_GetCursorScreenPos(context)

        -- Draw the F-Key Label manually as a painted overlay! (Bypasses Layout limitations)
        reaper.ImGui_PushFont(context, fontsmall)
        local f_text_w = reaper.ImGui_CalcTextSize(context, c.fkey)
        reaper.ImGui_PopFont(context)

        local centered_x = btn_screen_x + ((button_width - f_text_w) / 2)
        local label_screen_y = btn_screen_y + labels_y_offset
        local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
        reaper.ImGui_DrawList_AddTextEx(
            draw_list,
            fontsmall,
            font_small_size,
            centered_x,
            label_screen_y,
            white_color,
            c.fkey
        )

        -- Keyboard States
        local f_pressed = reaper.ImGui_IsKeyPressed(context, c.imkey, false)
        local f_released = reaper.ImGui_IsKeyReleased(context, c.imkey)
        local is_held = reaper.ImGui_IsKeyDown(context, c.imkey)

        -- Color Logic (Lights up brightly if the F-Key is currently held down)
        local root_colors = N2N_Lifecycle.colors.entry[current_root] or {200, 200, 200}
        local r_val, g_val, b_val = root_colors[1] / 255, root_colors[2] / 255, root_colors[3] / 255

        if is_held then
            r_val = math.min(r_val + 0.4, 1.0)
            g_val = math.min(g_val + 0.4, 1.0)
            b_val = math.min(b_val + 0.4, 1.0)
        end

        local thecolor = reaper.ImGui_ColorConvertDouble4ToU32(r_val, g_val, b_val, 1)
        N2N_Lifecycle.push_musical_button(context,thecolor)

        -- Draw the Button
        reaper.ImGui_Button(context, c.label, button_width, button_height)
        r.ImGui_PopStyleColor(context, 4)

        -- Trigger logic on Mouse Click OR Keyboard Press
        if reaper.ImGui_IsItemActivated(context) or f_pressed then
            if is_ctrl_down then
                if charting_tab_mode == 1 then
                    queue_chart_insert(current_root .. clean_name .. "  ",1)
                elseif charting_tab_mode == 7 then
                    local cur_key = set_the_key(header_area)
                    local fake_chord = current_root .. clean_name
                    local letter_chord = numbers_to_letters(cur_key, fake_chord)
                    queue_chart_insert(letter_chord .. "  ",7)
                end
            end

            Kill_All_Audition_Notes()

            local this_type = (c.val[1] == "") and "z" or c.val[1]
            local tones = musictheory.type_table[this_type] or c.val[3]

            local root_val = musictheory.root_table[current_root] or 0
            local total_shift = (root_val + audition_key_shift) % 12

            Begin_N2N_Audition()

            for _, v in pairs(tones) do
                local pitch = (v + total_shift > 10) and (60 + total_shift + v - 12) or (60 + total_shift + v)
                reaper.StuffMIDIMessage(0, 144, pitch, 111)
                table.insert(N2N_Playing_Notes, pitch)

                if v == 0 then
                    reaper.StuffMIDIMessage(0, 144, pitch - 12, 115)
                    table.insert(N2N_Playing_Notes, pitch - 12)
                    reaper.StuffMIDIMessage(0, 144, pitch - 24, 120)
                    table.insert(N2N_Playing_Notes, pitch - 24)
                end
            end
        end

        -- Release logic on Mouse Up OR Keyboard Release
        if reaper.ImGui_IsItemDeactivated(context) or f_released then
            Kill_All_Audition_Notes()
        end
    end

    -- Restore the cursor to the baseline so the Tab bar finishes rendering cleanly
    reaper.ImGui_SetCursorPosY(context, anchor_y)
end

do
    local order={Title=1,Writer=2,BPM=3,Meter=4,Key=5,Swing=6,Form=7}
    local meters={"2/4","3/4","4/4","6/8","12/8"}
    local roots={"C","C#","Db","D","D#","Eb","E","F","F#","Gb","G","G#","Ab","A","A#","Bb","B"}
    -- Only replace the edited line. Preserve extra metadata and legacy line endings.
    function N2N_Lifecycle.headerField(text,key,new)
        local eol=text:find("\r\n") and "\r\n" or "\n"
        local before
        for pos,line in (text.."\n"):gmatch("()([^\n]*)\n") do
            local name,value=line:match("^%s*(%a+)%s*:[ \t]*(.-)\r?$")
            if name=="Time" or name=="time" or name=="meter" then name="Meter" end
            if name==key then
                if new==nil then return value end
                return text:sub(1,pos-1)..key..": "..new..text:sub(pos+#line-(line:sub(-1)=="\r" and 1 or 0))
            end
            if order[name] and order[name]>order[key] then before=before or pos end
        end
        if new==nil then return key=="Meter" and "4/4" or "" end
        local line=key..": "..new
        if before then return text:sub(1,before-1)..line..eol..text:sub(before) end
        return text..((text=="" or text:sub(-1)=="\n") and "" or eol)..line
    end

    function N2N_Lifecycle.headerUI(width)
        local x=r.ImGui_GetCursorPosX(ctx)
        local field=N2N_Lifecycle.headerField
        local function at(dx)
            r.ImGui_SameLine(ctx,0,0)
            r.ImGui_SetCursorPosX(ctx,x+dx)
        end
        local function label(s)
            r.ImGui_AlignTextToFramePadding(ctx)
            r.ImGui_TextColored(ctx,0xFFFFFFFF,s)
        end
        local function input(key,left,right)
            at(left)
            local value=field(header_area,key)
            if key=="Swing" then value=value:gsub("%%$","") end
            r.ImGui_SetNextItemWidth(ctx,right-left)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),N2N_Lifecycle.foreground(r.ImGui_GetStyleColor(ctx,r.ImGui_Col_FrameBg()),N2N_Lifecycle.colors.ui.window))
            if key=="Form" then r.ImGui_PushFont(ctx,font) end
            local changed,v=r.ImGui_InputText(ctx,"##"..key,value)
            if key=="Form" then r.ImGui_PopFont(ctx) end
            r.ImGui_PopStyleColor(ctx)
            if changed then
                if key=="Swing" and v~="" then
                    if not v:match("^%d+$") then return end
                    v=tostring(math.min(100,tonumber(v)))
                elseif key=="BPM" and not v:match("^%d*%.?%d*$") then return end
                header_area=field(header_area,key,v)
            end
        end
        local function choices(key,list,left,right)
            local current=field(header_area,key):gsub("%s","")
            if current=="" then current=key=="Key" and "C" or "4/4" end
            local stride=(right-left+3)/#list
            for i,s in ipairs(list) do
                local a=math.floor((i-1)*stride)
                at(left+a)
                local on=current==s
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),on and 0xA2C5A5FF or 0x293941FF)
                r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),on and 0x111820FF or 0xFFFFFFFF)
                if r.ImGui_Button(ctx,s,math.floor(i*stride)-a-3,0) then header_area=field(header_area,key,s) end
                r.ImGui_PopStyleColor(ctx,2)
            end
        end
        r.ImGui_PushID(ctx,"header_"..(N2N_Lifecycle.draft and N2N_Lifecycle.draft.epoch or 0))
        r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),3,3)
        r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FramePadding(),3,2)
        if r.ImGui_Button(ctx,"Hide Header Info",130,0) then show_headers=false end
        at(142) label("Title") input("Title",185,width)
        label("Writer") input("Writer",60,width)
        label("BPM") input("BPM",60,127)
        at(143) label("Meter") choices("Meter",meters,195,width-160)
        at(width-145) label("Swing %") input("Swing",width-67,width)
        label("Key") choices("Key",roots,60,width)
        label("Form") input("Form",60,width)
        r.ImGui_PopStyleVar(ctx,2)
        r.ImGui_PopID(ctx)
    end
end

-- Theory collection files are plain data. Never execute the supplied text.
do
    local D={folder=script_path.."SongDatabase",query="",sort="year",desc=false}
    D.default=D.folder
    local stored=r.GetExtState("Numbers2Notes","SongDatabaseFolder")
    if stored and stored~="" then D.folder=stored end
    N2N_Lifecycle.database=D
    local function fold(s) return s:lower():gsub("’","'") end
    function D.parse(text,source)
        local count=0
        for head,delimiter,chart in text:gsub("\r\n","\n"):gmatch("({%s*year%s*=.-)chart%s*=%s*%[(=*)%[\n?(.-)%]%2%]") do
            local song={year=head:match("year%s*=%s*(%d+)"),chart=chart,source=source}
            for k,v in head:gmatch('(%a+)%s*=%s*"(.-)"%s*,') do
                if k=="title" or k=="artist" or k=="genre" or k=="subgenre" or k=="note" then song[k]=v end
            end
            if song.title and song.artist and song.genre and song.year and chart:find("%S") then
                count=count+1
                song.id=#D.all+1
                song.search=fold(table.concat({song.title,song.artist,song.year,song.genre,song.subgenre or ""}," "))
                D.all[song.id]=song
            end
        end
        return count
    end
    function D.filter()
        local result,keep={},false
        local words={}
        for w in fold(D.query):gmatch("%S+") do words[#words+1]=w end
        for _,s in ipairs(D.all) do
            local match=true
            for _,w in ipairs(words) do if not s.search:find(w,1,true) then match=false;break end end
            if match then result[#result+1]=s; if s==D.selected then keep=true end end
        end
        table.sort(result,function(a,b)
            local x,y=fold(a[D.sort]),fold(b[D.sort])
            if x==y then
                if a.title==b.title then return a.id<b.id end
                return fold(a.title)<fold(b.title)
            end
            if D.desc then return x>y end
            return x<y
        end)
        D.rows=result
        if not keep then D.selected=result[1] end
        D.reset=true
    end
    function D.reload()
        D.all,D.errors,D.selected={},{},nil
        D.rev=(D.rev or 0)+1
        if D.folder==D.default then r.RecursiveCreateDirectory(D.folder,0) end
        r.EnumerateFiles(D.folder,-1)
        local i=0
        while true do
            local name=r.EnumerateFiles(D.folder,i)
            if not name then break end
            i=i+1
            if name:sub(1,1)~="." and name:lower():match("%.txt$") then
                local file=io.open(D.folder.."/"..name,"rb")
                local text=file and file:read("*a") or ""
                if file then file:close() end
                local _,expected=text:gsub("year%s*=%s*%d+","")
                local count=D.parse(text,name)
                if count==0 or count~=expected then D.errors[#D.errors+1]=name end
            end
        end
        D.filter()
    end
    -- Read the original chart only. The preview also displays separate commentary.
    function D.editorChart(song)
        local fields,lines={},{}
        local names={title="Title",writer="Writer",bpm="BPM",meter="Meter",time="Meter",key="Key",swing="Swing",form="Form"}
        local body=false
        for line in (song.chart:gsub("\r\n","\n"):gsub("\r","\n"):gsub("^\239\187\191","").."\n"):gmatch("([^\n]*)\n") do
            if line:lower():match("^%s*recording%s+notes%s*:?%s*$") or line:lower():match("^%s*recording%s+notes%s*:") then break end
            local tag,value=line:match("^%s*([%a]+)%s*:%s*(.-)%s*$")
            local key=tag and names[tag:lower()]
            if not body and key then fields[key]=value
            elseif body or line:find("%S") then
                body=true
                lines[#lines+1]=line
            end
        end
        local chords=table.concat(lines,"\n"):gsub("%s+$","")
        if not chords:find("%S") or not chords:gsub("%b{}",""):find("%S") then return nil,"No chord chart found." end
        if not fields.Form or fields.Form=="" then return nil,"Missing Form in this chart." end
        local header={}
        local defaults={Title=song.title,Key="C",Meter="4/4"}
        for _,name in ipairs({"Title","Writer","BPM","Meter","Key","Swing","Form"}) do
            local v=fields[name]
            if not v or v=="" then v=defaults[name] or "" end
            if name=="Swing" then v=v:gsub("%%$","") end
            header[#header+1]=name..": "..v
        end
        local values={}
        for i=1,32 do values[i]=0 end
        return {header=table.concat(header,"\n"),text=chords,mode=1,lyrics="",notes="",chart_notes="",values=values}
    end
    function D.draw()
        if not D.rows then D.reload() end
        local width=N2N_Lifecycle.panelWidth(592)
        r.ImGui_SetNextItemWidth(ctx,math.max(90,width-322))
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0x101010FF)
        local changed,q=r.ImGui_InputTextWithHint(ctx,"##SongFilter","Search title, artist, year, genre or subgenre",D.query)
        r.ImGui_PopStyleColor(ctx)
        if changed then D.query=q;D.filter() end
        r.ImGui_SameLine(ctx)
        local canLoad=D.selected and not render_co and not is_track_builder_open
        if not canLoad then r.ImGui_BeginDisabled(ctx) end
        if r.ImGui_Button(ctx,"Load",64,0) and canLoad then
            local chart,why=D.editorChart(D.selected)
            if chart then
                History.requestLoad(chart)
            else
                r.ShowMessageBox(why,"Song Database",0)
            end
        end
        if not canLoad then r.ImGui_EndDisabled(ctx) end
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Load the selected song into Chord #. Recording notes stay in the preview.") end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Reload") then D.reload() end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Folder...##collection") then
            local ok,path
            if r.JS_Dialog_BrowseForFolder then
                ok,path=r.JS_Dialog_BrowseForFolder("Song Database folder",D.folder)
                ok=ok==1 or ok==true
            else
                ok,path=r.GetUserInputs("Song Database",1,"Folder path,extrawidth=320",D.folder)
            end
            if ok and path and path~="" then
                D.folder=path
                r.SetExtState("Numbers2Notes","SongDatabaseFolder",path,true)
                D.reload()
            end
        end
        if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,D.folder) end
        r.ImGui_SameLine(ctx)
        r.ImGui_TextColored(ctx,0xFFFFFFFF,#D.rows.." / "..#D.all)
        if D.folder~=D.default and r.ImGui_SmallButton(ctx,"Use bundled database") then
            D.folder=D.default
            r.SetExtState("Numbers2Notes","SongDatabaseFolder","",true)
            D.reload()
        end
        if #D.errors>0 then r.ImGui_TextColored(ctx,0xFFDBA6FF,"Check file format: "..table.concat(D.errors,", ")) end
        if #D.rows==0 then
            r.ImGui_TextColored(ctx,0xFFFFFFFF,#D.all==0 and "Choose a folder containing collection .txt files, or copy them here and click Reload." or "No matches. Try fewer search terms.")
            r.ImGui_TextWrapped(ctx,D.folder)
        end
        local flags=r.ImGui_TableFlags_ScrollY()|r.ImGui_TableFlags_RowBg()|r.ImGui_TableFlags_Resizable()
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xFFFFFFFF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_TableRowBg(),0x283441FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_TableRowBgAlt(),0x344454FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Header(),0x286650FF)
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_HeaderHovered(),0x38647AFF)
        if r.ImGui_BeginTable(ctx,"##Collection",4,flags,width,math.floor(N2N_Lifecycle.panelHeight()*.41)) then
            local names={"Title","Artist","Year","Genre"}
            for j,name in ipairs(names) do
                r.ImGui_TableSetupColumn(ctx,name,r.ImGui_TableColumnFlags_WidthStretch(),({38,31,12,19})[j])
            end
            r.ImGui_TableSetupScrollFreeze(ctx,0,1)
            if D.reset then r.ImGui_SetScrollY(ctx,0);D.reset=false end
            r.ImGui_TableNextRow(ctx)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0x101010FF)
            for j,name in ipairs(names) do
                r.ImGui_TableSetColumnIndex(ctx,j-1)
                local key=name:lower()
                local suffix=D.sort==key and (D.desc and " v" or " ^") or ""
                if r.ImGui_Button(ctx,name..suffix.."###sort"..key,-1,0) then
                    D.desc=D.sort==key and not D.desc
                    D.sort=key;D.filter()
                end
            end
            r.ImGui_PopStyleColor(ctx)
            for _,s in ipairs(D.rows) do
                r.ImGui_TableNextRow(ctx)
                r.ImGui_TableSetColumnIndex(ctx,0)
                if r.ImGui_Selectable(ctx,s.title.."##song"..s.id,s==D.selected,r.ImGui_SelectableFlags_SpanAllColumns()) then D.selected=s end
                if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,s.title.." • "..s.artist.." ("..s.year..")\n"..s.genre.." / "..(s.subgenre or "")) end
                r.ImGui_TableSetColumnIndex(ctx,1);r.ImGui_Text(ctx,s.artist)
                r.ImGui_TableSetColumnIndex(ctx,2);r.ImGui_Text(ctx,s.year)
                r.ImGui_TableSetColumnIndex(ctx,3);r.ImGui_Text(ctx,s.genre)
            end
            r.ImGui_EndTable(ctx)
        end
        r.ImGui_PopStyleColor(ctx,5)
        local s=D.selected
        if not s then return end
        r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xFFFFFFFF)
        r.ImGui_TextWrapped(ctx,s.title.."   •   "..s.artist.."   •   "..s.year.."   •   "..(s.subgenre or s.genre))
        r.ImGui_PopStyleColor(ctx)
        local extra=s.note and ("\n\nRecording notes\n"..s.note) or ""
        N2N_Lifecycle.mono_input(ctx,"##SongPreview"..D.rev.."_"..s.id,s.chart..extra,width,N2N_Lifecycle.panelHeight(),r.ImGui_InputTextFlags_ReadOnly())
    end
end

function N2N_Lifecycle.takeAction(retry)
    local native
    if retry then native=r.N2N_RetryTake else native=r.N2N_CancelTake end
    if native then
        if not native() then N2N_Lifecycle.takeError="Take action unavailable or recording changed." end
        return
    end
    local p=r.EnumProjects(-1,"")
    if not p or (r.GetPlayStateEx(p)&4)==0 then return end
    local action
    if r.kbd_enumerateActions and r.SectionFromUniqueID then
        local section=r.SectionFromUniqueID(0)
        for i=0,100000 do
            local id,name=r.kbd_enumerateActions(section,i)
            if not id or id<=0 then break end
            if (name or ""):lower()=="transport: stop (delete all recorded media)" then action=id;break end
        end
    end
    if not action then
        N2N_Lifecycle.takeError="Stop and delete action unavailable. Recording continues."
        return
    end
    local cursor=r.GetCursorPositionEx(p)
    if r.EnumProjects(-1,"")~=p or (r.GetPlayStateEx(p)&4)==0 then return end
    r.Main_OnCommandEx(action,0,p)
    if retry and r.EnumProjects(-1,"")==p and r.GetPlayStateEx(p)==0 then
        r.SetEditCurPos2(p,cursor,false,false)
        r.Main_OnCommandEx(1013,0,p)
    end
end

function N2N_Lifecycle.takeButton(retry,recording,h)
    local L=N2N_Lifecycle
    local name=retry and "Retry" or "Cancel"
    local w=45
    local x,y=r.ImGui_GetCursorScreenPos(ctx)
    local dl=r.ImGui_GetWindowDrawList(ctx)
    r.ImGui_InvisibleButton(ctx,"##hold"..name,w,h)
    local hover=r.ImGui_IsItemHovered(ctx)
    local down=recording and hover and r.ImGui_IsItemActive(ctx) and r.ImGui_IsMouseDown(ctx,0) and r.ImGui_IsWindowFocused(ctx)
    local now=r.time_precise()
    if down and r.ImGui_IsItemActivated(ctx) then
        L.hold={name=name,project=r.EnumProjects(-1,""),start=now,last=now}
        L.takeError=nil
    end
    local hold=L.hold
    local progress=0
    if hold and hold.name==name then
        if not down or now-hold.last>.35 or hold.project~=r.EnumProjects(-1,"") then
            L.hold=nil
        else
            hold.last=now
            progress=math.min(1,now-hold.start)
            if progress>=1 then
                L.hold=nil
                L.takeAction(retry)
            end
        end
    end
    r.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,hover and 0x393939FF or 0x171717FF,4)
    r.ImGui_DrawList_AddRect(dl,x,y,x+w,y+h,0x515151FF,4,0,1)
    if progress>0 then r.ImGui_DrawList_AddRectFilled(dl,x,y+h-2,x+w*progress,y+h,0xF28B77FF) end
    r.ImGui_PushFont(ctx,fontsmall)
    for i,line in ipairs({name,"Take"}) do
        local tw,th=r.ImGui_CalcTextSize(ctx,line)
        r.ImGui_DrawList_AddText(dl,x+math.floor((w-tw)/2),y+math.floor((h-2*th)/2)+(i-1)*th,0xFFFFFFFF,line)
    end
    r.ImGui_PopFont(ctx)
    if hover then r.ImGui_SetTooltip(ctx,L.takeError or ("Hold for one second to discard this take on all armed tracks"..(retry and " and record again from the edit cursor." or "."))) end
end

function Action_SetupAndRender()
    chord_charting_area = History.editorNumbers()
    is_track_builder_open = true
    track_builder_was_open = false -- FIX: Forces the window to trigger even if closed previously!
end

function Action_Update(apiOnly)
    if render_co then return end
    config.LoadBuilderForProject()
    -- A recipe may be saved simply by editing or cancelling the builder.
    -- Only a completed setup or live tagged tracks establish a built project.
    local _,built=reaper.GetProjExtState(0,"N2N","SetupCompleteV1")
    if built~="1" then
        Scan_Existing_Tracks()
        if not next(FOUND_TRACKS) then
            if apiOnly=="api" then return false,"Run Setup and Render (F7) first" end
            return Action_SetupAndRender()
        end
    end
    chord_charting_area = History.editorNumbers()
    local _,id=History.updateNeeded()
    History.updateAttempt={project=reaper.EnumProjects(-1,""),id=id}
    Start_Render_Coroutine("update")
end

function Jump_To_Region_Index(target_idx, target_name, measure_offset)
    local target_pos = nil
    local _, num_markers, num_regions = reaper.CountProjectMarkers(0)
    local total = num_markers + num_regions
    
    -- 1. Parse name and instance (e.g. "C2" -> "C", 2)
    local base_name = target_name
    local target_instance = 1
    local parsed_name, parsed_num = target_name:match("^(%a+)%s*(%d*)$")
    if parsed_name then
        base_name = parsed_name
        if parsed_num and parsed_num ~= "" then target_instance = tonumber(parsed_num) end
    end
    
    -- Expand abbreviations like place_special does (e.g., "C" -> "Chorus")
    local expanded_name = base_name
    local u = base_name:upper()
    if u:match("^V") then expanded_name="Verse" elseif u:match("^C") then expanded_name="Chorus"
    elseif u:match("^P") then expanded_name="Pre-Chorus" elseif u:match("^B") then expanded_name="Bridge"
    elseif u:match("^O") then expanded_name="Outro" elseif u:match("^I") then expanded_name="Intro"
    elseif u:match("^M") then expanded_name="Middle 8" elseif u:match("^R") then expanded_name="Ramp"
    elseif u:match("^D") then expanded_name="Drop" elseif u:match("^S") then expanded_name="Solo"
    elseif u=="T" or u=="TURN" or u=="TURNAROUND" then expanded_name="Turn"
    elseif u:match("^F") then expanded_name="Fadeout" end
    
    local exact_search_name = expanded_name
    if target_instance > 1 or target_name:match("%d+$") then exact_search_name = expanded_name .. " " .. target_instance end
    
    -- STRATEGY A: Exact Name Match (e.g., "Chorus 2")
    for i = 0, total - 1 do
        local retval, isrgn, pos, rgnend, name = config.regions.enum(0, i)
        if isrgn and name:lower() == exact_search_name:lower() then
            target_pos = pos; break
        end
    end
    
    -- STRATEGY B: Fallback to the Nth instance of the base name (e.g., 2nd "Chorus")
    if not target_pos then
        local instance_count = 0
        for i = 0, total - 1 do
            local retval, isrgn, pos, rgnend, name = config.regions.enum(0, i)
            if isrgn and name:lower():match("^" .. expanded_name:lower()) then
                instance_count = instance_count + 1
                if instance_count == target_instance then
                    target_pos = pos; break
                end
            end
        end
    end
    
    -- STRATEGY C: Fallback to Chronological Index (original logic)
    if not target_pos then
        local current_region_idx = 0
        for i = 0, total - 1 do
            local retval, isrgn, pos, rgnend, name = config.regions.enum(0, i)
            if isrgn then
                current_region_idx = current_region_idx + 1
                if current_region_idx == target_idx then
                    target_pos = pos; break
                end
            end
        end
    end
    
    if not target_pos then
        render_feedback = render_feedback .. "\n[" .. os.date("%H:%M:%S") .. "] Section '" .. target_name .. "' not found. Render first.\n"
        return
    end
    
    -- Exact Measure Math fix
    if measure_offset < 0 then
        local retval, measures, cml, fullbeats, cdenom = reaper.TimeMap2_timeToBeats(0, target_pos)
        local target_measure = measures + measure_offset
        if target_measure < 0 then target_measure = 0 end
        target_pos = reaper.TimeMap2_beatsToTime(0, 0, target_measure)
    end
    
    reaper.Main_OnCommand(1016, 0) -- Stop playback to kill hanging notes!
    reaper.SetEditCurPos(target_pos, true, false)
    
    if reaper.ImGui_IsKeyDown(ctx, reaper.ImGui_Mod_Shift()) then
        reaper.Main_OnCommand(1013, 0) -- Record
    else
        reaper.Main_OnCommand(1007, 0) -- Play
    end
end

function Get_Transport_Sections(header_text, chord_text)
    local sections = {}
    local form_line = header_text:match("Form:%s*(.-)\n")
    if not form_line then form_line = header_text:match("Form:%s*(.*)$") end
    if not form_line then return sections end
    
    -- Compile a list of defined sections from the chord text to check for "Missing"
    local defined_sections = {}
    if chord_text then
        for sec in chord_text:gmatch("{([^}]+)}") do
            defined_sections[sec:match("^%s*(.-)%s*$")] = true
        end
    end
    
    local tokens = {}
    local s = form_line
    while s:len() > 0 do
        s = s:match("^%s*(.*)")
        if s:len() == 0 then break end
        if s:sub(1,1) == "{" then
            local e = s:find("}")
            if e then table.insert(tokens, s:sub(2, e-1)); s = s:sub(e+1)
            else table.insert(tokens, s:sub(2)); break end
        elseif s:sub(1,2) == "{$" then
            local e = s:find("%$}")
            if e then table.insert(tokens, s:sub(3, e-1)); s = s:sub(e+2)
            else table.insert(tokens, s:sub(3)); break end
        else
            local e = s:find("%s")
            if e then table.insert(tokens, s:sub(1, e-1)); s = s:sub(e)
            else table.insert(tokens, s); break end
        end
    end

    local rgn_idx = 1
    for _, token in ipairs(tokens) do
        local upper_token = token:upper()
        local base_name = token
        
        if upper_token:match("^V%d*$") or upper_token == "VERSE" then base_name = "Verse"
        elseif upper_token:match("^C%d*$") or upper_token == "CHORUS" then base_name = "Chorus"
        elseif upper_token:match("^P%d*$") or upper_token:match("^PC%d*$") or upper_token:match("^PRE[- ]?") then base_name = "Pre-Chorus"
        elseif upper_token:match("^B%d*$") or upper_token == "BRIDGE" then base_name = "Bridge"
        elseif upper_token:match("^O%d*$") or upper_token == "OUTRO" then base_name = "Outro"
        elseif upper_token:match("^I%d*$") or upper_token:match("^IN%d*$") or upper_token == "INTRO" then base_name = "Intro"
        elseif upper_token:match("^M%d*$") or upper_token == "MIDDLE 8" then base_name = "Middle 8"
        elseif upper_token:match("^R%d*$") or upper_token == "RAMP" then base_name = "Ramp"
        elseif upper_token:match("^D%d*$") or upper_token == "DROP" then base_name = "Drop"
        elseif upper_token=="T" or upper_token=="TURN" or upper_token=="TURNAROUND" then base_name="Turn"
        elseif upper_token:match("^S%d*$") or upper_token == "SOLO" then base_name = "Solo"
        elseif upper_token:match("^F%d*$") or upper_token == "FADEOUT" then base_name = "Fadeout"
        elseif upper_token == "X" or upper_token == "BREAKDOWN" then base_name = "Breakdown"
        elseif upper_token:match("^[123]$") then base_name = "User " .. upper_token
        elseif upper_token == "#" then base_name = "Count In"
        end
        
        local is_missing = false
        if not defined_sections[token] then
            local fallback_base = token:match("^(%a+)%s*%d*$")
            if not (fallback_base and defined_sections[fallback_base]) then
                is_missing = true
            end
        end

        local r, g, b = table.unpack(form.sections_colors["else"])
        if form and form.sections_colors then
            local c_vals = form.sections_colors[base_name] or form.sections_colors[token]
            if c_vals then r, g, b = c_vals[1], c_vals[2], c_vals[3] end
        end
        
        table.insert(sections, {
            raw_text = token,
            r = r/255.0, g = g/255.0, b = b/255.0,
            region_idx = rgn_idx,
            is_missing = is_missing
        })
        
        if not is_missing then rgn_idx = rgn_idx + 1 end
    end
    return sections
end 

-- Match the tested N2N Mix MIDI panic: native reset and a stopped-only retry.
do
    local pending
    function N2N_MIDI_Panic(after_stop)
        local project=reaper.EnumProjects(-1,"")
        local action=40345
        if reaper.SectionFromUniqueID and reaper.kbd_getTextFromCmd then
            local section=reaper.SectionFromUniqueID(0)
            if section then
                local function all_off(name)
                    name=(name or ""):lower():gsub("%-"," ")
                    return name:find("all notes off",1,true) and name:find("all sounds off",1,true)
                end
                if not all_off(reaper.kbd_getTextFromCmd(40345,section))
                    and all_off(reaper.kbd_getTextFromCmd(40349,section)) then action=40349 end
            end
        end
        reaper.Main_OnCommandEx(action,0,project)
        pending=nil
        if after_stop or reaper.GetPlayStateEx(project)==0 then
            pending={project=project,action=action,due=reaper.time_precise()+0.075}
        end
    end
    function N2N_Service_MIDI_Panic()
        if not pending then return end
        if reaper.EnumProjects(-1,"")~=pending.project then pending=nil;return end
        if reaper.time_precise()<pending.due then return end
        local p=pending;pending=nil
        if reaper.GetPlayStateEx(p.project)==0 then
            reaper.Main_OnCommandEx(p.action,0,p.project)
        end
    end
end

-- N2N chart preview. Build a disposable parser state, without running the track renderer.
function N2N_PrintChartData(header,source,letters)
    local function field(name,default)
        local s=("\n"..header):match("\n"..name..":[ \t]*([^\r\n]*)")
        return s and s:match("%S") and s:match("^%s*(.-)%s*$") or default
    end
    local key=field("Key","C")
    local top,den=set_the_time_sig(header.."\n")
    assert(top>0 and den>0,"Invalid meter")
    local song={title=field("Title","Untitled"),writer=field("Writer",""),key=key,
        players=config.playerOptions(config.track_recipe,key),
        preferredKey=(config.regions.preferred and config.regions.preferred(config.track_recipe) or real_song_key),
        swing=field("Swing",""),chartNotes=N2N_Lifecycle.chart_notes or "",
        tempo=field("BPM",""),top=top,den=den,letters=letters,sections={},warnings={}}
    if not field("Key") then table.insert(song.warnings,"No key entered. Assuming C.") end
    local expanded,err=form.process_the_form(header.."\n",(source:gsub("%^%^","~")))
    if err and err:find("missing in the Chart",1,true) then error(err,0) end
    if err and err:find("no defined sections") then table.insert(song.warnings,"No sections found. Using written order.") end
    local renderer=require("numbers2notes_chart")
    local scope=setmetatable({progression=renderer.directives(expanded).." ",measure="",splitbar=false,
        chord_table={},measuremultiplelist={},G_time_signature_top=top,G_ticks_per_measure=den,
        pdc_current_chord=""},{__index=_ENV})
    local _,problem=orgainize_input_into_bars("",scope)
    assert(problem=="",problem)
    song.measures=renderer.mapRecords(scope.chord_table,top,den,header,Get_Stretched_ABCD_Index)
    local opening=song.measures[1]
    if opening then
        song.top,song.den=opening.top,opening.den
        if opening.bpm then song.tempo=tostring(opening.bpm) end
        if opening.swing then song.swing=tostring(opening.swing) end
    end
    local section,change,tempoChange
    local function add(name)
        section={name=name,bars={}}
        table.insert(song.sections,section)
    end
    local function unfold(record,duration,out,depth)
        assert(depth<24,"Too many nested groups")
        local token=record[4]
        if token:sub(1,1)=="=" and record[1]==0 then
            local cmd=token:sub(2)
            if musictheory.key_table[cmd] then key=cmd end
            if not cmd:find("/",1,true) then
                if tonumber(cmd) then tempoChange=tonumber(cmd);cmd=cmd.." BPM" elseif cmd:find("%%") then cmd="Swing "..cmd end
                change=(change and change.." " or "")..cmd
            end
        elseif record[1]==1 then
            assert(select(2,token:gsub("%(",""))==select(2,token:gsub("%)","")),"Unbalanced parentheses")
            local parts,n,total,msg=process_data_chunks({},0,token.." ",0,"",scope)
            assert(msg=="" and total>0,"Check split measure ["..token.."]")
            require("numbers2notes_chart").splitRhythm(record,parts,total,duration*top*4/den)
            for _,part in ipairs(parts) do
                local w=tonumber(part[2])
                assert(w and w>=0,"Invalid duration in "..token)
                unfold(part,duration*w/total,out,depth+1)
            end
        else
            local push=token:match("^<%.") or token:match("^2?[tT]<") or token:match("^<<?") or ""
            local ch=token:sub(#push+1)
            local bass=ch:match("/([^/]+)$")
            local root=ch:gsub("/[^/]+$","")
            local function convert(v)
                if not musictheory.key_table[key] then return v end
                if letters then return letters_to_numbers(key,v) end
                return numbers_to_letters(key,v)
            end
            local alt=convert(root)..(bass and "/"..convert(bass) or "")
            table.insert(out,{num=letters and alt or ch,letter=letters and ch or alt,
                key=key,length=duration,push=push,change=change,tempo=tempoChange,_written=record._written})
            change=nil;tempoChange=nil
        end
    end
    local count,activeBPM=0,tonumber(song.tempo)
    for i=1,scope.chord_splitsection_count do
        local rec=assert(scope.chord_table[i],"Invalid measure repeat")
        if rec[4]:sub(1,1)=="{" then
            local newKey=rec[4]:match("[Kk]ey:%s*([A-G][#b]?)")
            if newKey and musictheory.key_table[newKey] then key=newKey;change=newKey
            else add(rec[4]:gsub('[{}$"]','')) end
        else
            if rec._bar then top,den=rec._bar.top,rec._bar.den end
            local notes={}
            unfold(rec,tonumber(rec[2]),notes,0)
            if #notes>0 then
                if not section then add("") end
                local span=tonumber(rec[2])
                assert(span>=1 and span%1==0 and span<=512,"Check measure count")
                local pos=0
                for b=1,span do
                    local bar={}
                    pos=0
                    for _,e in ipairs(notes) do
                        local stop=pos+e.length
                        local length=math.min(stop,b)-math.max(pos,b-1)
                        if length>1e-8 then
                            local f={}
                            for k,v in pairs(e) do f[k]=v end
                            f.length=length
                            if math.abs(length-e.length)>1e-7 then f._written=nil end
                            if pos<b-1-1e-8 then f.tie=true; f.change=nil; f.tempo=nil; f.push="" end
                            table.insert(bar,f)
                        end
                        pos=stop
                    end
                    assert(#bar>0,"Invalid empty measure")
                    bar[1].meter=song.measures[count+1]
                    for j,entry in ipairs(bar) do
                        activeBPM=entry.tempo or activeBPM
                        if j==1 then bar[1].meter.bpm=activeBPM end
                    end
                    renderer.markRhythm(bar,top,den,true)
                    table.insert(section.bars,bar)
                    count=count+1
                end
            end
        end
    end
    assert(count>0,"Enter chords before opening a chart.")
    return song
end

function N2N_ChartPanel()
    local L=N2N_Lifecycle
    local renderer=require("numbers2notes_chart")
    L.include_project_notes=renderer.panelOption(r,"notes")
    L.allow_web_control=renderer.panelOption(r,"control")
    local project=r.EnumProjects(-1,"")
    if L.webProject~=project then
        L.webProject=project
        L.confirm_web,L.chart_message=nil,nil
    end
    local width=math.max(120,math.min(564,r.ImGui_GetContentRegionAvail(ctx)-8))
    local white=0xFFFFFFFF
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),white)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_FrameBg(),0x263544FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_FrameBgHovered(),0x32495FFF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_FrameBgActive(),0x223445FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Button(),0x285474FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonHovered(),0x376887FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_ButtonActive(),0x1D405CFF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Header(),0x284A69FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_HeaderHovered(),0x376887FF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_HeaderActive(),0x1D405CFF)
    r.ImGui_PushStyleColor(ctx,r.ImGui_Col_CheckMark(),white)
    r.ImGui_Text(ctx,"Chart Notes")
    r.ImGui_PushFont(ctx,font)
    local h=4*r.ImGui_GetTextLineHeight(ctx)+12
    r.ImGui_PopFont(ctx)
    local changed,value=L.mono_input(ctx,"##n2n_chart_notes",L.chart_notes,width,h,r.ImGui_InputTextFlags_AllowTabInput())
    if changed then L.chart_notes=value end
    local toggled,include=r.ImGui_Checkbox(ctx,"Include Project Notes",L.include_project_notes==true)
    if toggled then L.include_project_notes=renderer.panelOption(r,"notes",include);L.confirm_web=nil end
    r.ImGui_TextWrapped(ctx,L.include_project_notes and
        "All projects will include their Notes tab in exports and webcasts, even when notes are hidden in the viewer." or
        "Only Chart Notes will be included. The Notes tab stays private.")
    r.ImGui_Dummy(ctx,0,6)
    local preview=r.ImGui_Button(ctx,"Print Chart...",133,31)
    if width>=300 then r.ImGui_SameLine(ctx) end
    local save=r.ImGui_Button(ctx,"Save HTML Chart...",150,31)
    r.ImGui_Dummy(ctx,0,8)
    r.ImGui_Separator(ctx)
    r.ImGui_TextColored(ctx,white,"Chart Webcast")
    local filename=renderer.webName(L.allow_web_control)
    if r.ImGui_CollapsingHeader(ctx,"Chart Webcast setup") then
        r.ImGui_TextWrapped(ctx,"1. Enable linking and render with F7 or F8, or use Save Webcast to create "..filename..".\n2. Open REAPER Preferences and select Control/OSC/web.\n3. Choose Web browser interface. If missing, click Add and select Web browser interface.\n4. Enable the server, choose a port and select "..filename.." as the default interface. Configure access protection and apply settings.\n5. Click Detect. Check the address against REAPER’s Access URL. Select another address or paste the correct one if needed. Copy the link to your other device on the same trusted network.")
        if not L.web_image or not r.ImGui_ValidatePtr(L.web_image,"ImGui_Image*") then
            local ok,image=pcall(r.ImGui_CreateImage,script_path.."numbers2notes_webcast.png")
            L.web_image=ok and image or nil
        end
        if L.web_image then
            local w=math.min(width,559)
            r.ImGui_Image(ctx,L.web_image,w,w*432/559)
        end
    end
    local changed_control,control=r.ImGui_Checkbox(ctx,"Allow remote control",L.allow_web_control==true)
    if changed_control then
        L.confirm_web=nil
        L.allow_web_control=control
        renderer.panelOption(r,"control",control)
    end
    filename=renderer.webName(L.allow_web_control)
    local linked=renderer.linked(r,L.allow_web_control)
    if r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,"Applies to all projects. Previously saved control pages remain on disk.") end
    r.ImGui_Text(ctx,"Access URL")
    r.ImGui_SameLine(ctx)
    local detect=r.ImGui_SmallButton(ctx,"Detect")
    if detect or not L.web_candidates then
        L.web_candidates=renderer.detectWeb(r)
        local manual=renderer.webBase(r.GetExtState("Numbers2Notes","WebAccessURL"))
        if detect and L.web_candidates[1] then
            manual=nil
            r.DeleteExtState("Numbers2Notes","WebAccessURL",true)
        end
        L.web_access=manual or L.web_candidates[1] or L.web_access or ""
    end
    if #L.web_candidates>1 then
        r.ImGui_SameLine(ctx)
        if r.ImGui_BeginCombo(ctx,"##web_choices","Other addresses") then
            for _,url in ipairs(L.web_candidates) do
                if r.ImGui_Selectable(ctx,url,url==L.web_access) then
                    L.web_access=url
                    r.SetExtState("Numbers2Notes","WebAccessURL",url,true)
                end
            end
            r.ImGui_EndCombo(ctx)
        end
    end
    r.ImGui_SetNextItemWidth(ctx,width)
    local edited,address=r.ImGui_InputText(ctx,"##web_access",L.web_access)
    if edited then
        L.web_access=address
        r.SetExtState("Numbers2Notes","WebAccessURL",renderer.webBase(address) or "",true)
    end
    if #L.web_candidates==0 and L.web_access~="" then
        r.ImGui_TextWrapped(ctx,"No address detected. Check this address against REAPER’s Access URL.")
    end
    local toggle,follow=r.ImGui_Checkbox(ctx,"Link pages to F7 and F8",linked)
    if toggle then
        renderer.setLinked(r,follow,L.allow_web_control)
        linked=follow
        L.confirm_web=nil
    end
    r.ImGui_TextWrapped(ctx,linked and
        ("For all projects, successful F7 and F8 renders publish "..filename.." automatically. Anyone with server access can see the chart and Chart Notes.") or
        ("Check to create or replace "..filename.." on F7 and F8. Anyone with server access can see the chart and Chart Notes."))
    local demo=r.ImGui_Button(ctx,"Preview Webcast...",160,31)
    if width>=348 then r.ImGui_SameLine(ctx) end
    local broadcast=r.ImGui_Button(ctx,"Save Webcast...",150,31)
    if width>=495 then r.ImGui_SameLine(ctx) end
    local backup=r.ImGui_Button(ctx,"Save Backup...",138,31)
    if broadcast or backup then L.confirm_web=backup and "backup" or "default";broadcast=false end
    backup=false
    if L.confirm_web then
        r.ImGui_TextWrapped(ctx,"Everyone with server access may see the chart and selected notes. REAPER Web can control playback. Save this webcast?")
        local copy=L.confirm_web=="backup"
        local exists=not copy and r.file_exists(renderer.webPath(r,L.allow_web_control))
        local label=copy and "Choose backup file..." or (exists and "Replace " or "Save ")..filename
        if r.ImGui_Button(ctx,label) then broadcast=true;backup=copy;L.confirm_web=nil end
        r.ImGui_SameLine(ctx)
        if r.ImGui_Button(ctx,"Cancel") then L.confirm_web=nil end
    end
    if preview or save or demo or broadcast then
        local ok,msg=pcall(function()
            local renderer=require("numbers2notes_chart")
            local letters=last_charting_tab==7 and chord_charting_area_letters~=nil
            local song=N2N_PrintChartData(header_area,letters and chord_charting_area_letters or chord_charting_area,letters)
            if L.include_project_notes and (notes_charting_area or ""):match("%S") then
                song.chartNotes=(song.chartNotes:match("%S") and song.chartNotes.."\n\n" or "")..notes_charting_area
            end
            if demo or broadcast then
                song.studio=true
                song.remote=broadcast
                if broadcast then
                    -- Capture the project tempo map at beat and chord boundaries.
                    song.operator=L.allow_web_control==true
                    renderer.timeline(song,r)
                end
            end
            if L.include_project_notes then song.sharedNotes=notes_charting_area end
            local result=renderer.export(song,r,save or broadcast,linked,backup)
            return result
        end)
        L.chart_message=(ok and "" or "Chart error  ")..tostring(msg)
    end
    if L.chart_message then r.ImGui_TextWrapped(ctx,L.chart_message) end
    local base=renderer.webBase(L.web_access)
    if base then
        local url=base..filename
        if r.ImGui_SmallButton(ctx,"Copy link") then r.ImGui_SetClipboardText(ctx,url) end
        r.ImGui_SameLine(ctx)
        if r.ImGui_SmallButton(ctx,url) then
            if r.CF_ShellExecute then r.CF_ShellExecute(url) else r.ImGui_SetClipboardText(ctx,url) end
        end
    else
        r.ImGui_TextWrapped(ctx,"Paste the Access URL including http:// and the port. See Chart Webcast setup above.")
    end

    r.ImGui_PopStyleColor(ctx,11)
end

function IM_GUI_Loop()
    N2N_Service_MIDI_Panic()
    local window_sec = "N2N_EDITOR_WINDOWS"
    local now=reaper.time_precise()
    if not render_co and config.snapshots.poll then
        local msg=config.snapshots.poll(now)
        if msg then render_feedback=(render_feedback or "")..msg.."\n" end
    end
    -- Keep a one-second margin against consumers' two/three-second expiry.
    if now-N2N_Lifecycle.last_heartbeat>=1 then
        reaper.SetExtState(window_sec,"numbers2notes:heartbeat",tostring(now),false)
        N2N_Lifecycle.last_heartbeat=now
        config.directHarmony.applyColors(r.EnumProjects(-1,""),false)
    end
    if N2N_Lifecycle.managed then
        if not N2N_Lifecycle.protocol_reported then
            r.SetExtState(N2N_Lifecycle.section,"protocol","1",false)
            N2N_Lifecycle.protocol_reported=true
        end
        local command = r.GetExtState(N2N_Lifecycle.section,"command")
        if command~="" then
            r.DeleteExtState(N2N_Lifecycle.section,"command",false)
            if command:match("^patterns:") then
                N2N_Lifecycle.gui=true
                N2N_Lifecycle.reveal=true
                History.patternRequest=command
            elseif command=="tracks" then
                N2N_Lifecycle.gui=true
                N2N_Lifecycle.select_tracks=true
                r.SetExtState(window_sec,"numbers2notes:focus","1",false)
            elseif command=="quit" then
                N2N_Lifecycle.hide_gui()
                return
            elseif command=="close" then
                N2N_Lifecycle.hide_gui()
                r.DeleteExtState(window_sec,"numbers2notes:focus",false)
            elseif command=="open" then
                N2N_Lifecycle.gui=true
                r.SetExtState(window_sec,"numbers2notes:focus","1",false)
            end
        end
    end
    if N2N_Lifecycle.managed then
        local guid=r.GetExtState(N2N_Lifecycle.section,"topline_request")
        if guid~="" then
            local path=r.GetExtState(N2N_Lifecycle.section,"topline_project")
            local stamp=tonumber(r.GetExtState(N2N_Lifecycle.section,"topline_stamp"))
            r.DeleteExtState(N2N_Lifecycle.section,"topline_request",false)
            local _,current_path=r.EnumProjects(-1,"")
            if current_path==path and stamp and math.abs(r.time_precise()-stamp)<5
                and gmem_export.OpenToplineTrackByGUID then
                gmem_export.OpenToplineTrackByGUID(guid)
            end
        end
    end
    local focus_request = reaper.GetExtState(window_sec,"numbers2notes:focus")
    local arranger_focus,arranger_mix
    if gmem_export and gmem_export.ServiceArrangerUIRequests then
        arranger_focus,arranger_mix=gmem_export.ServiceArrangerUIRequests(Get_Stretched_ABCD_Index,N2N_MIDI_Panic)
    end
    if arranger_mix then Open_N2N_Mix() end
    if focus_request ~= "" or arranger_focus then
        reaper.DeleteExtState(window_sec,"numbers2notes:focus",false)
        N2N_Lifecycle.gui=true
    end
    if gmem_export then
        if not render_co then config.pulseGridTick() end
        if gmem_export.ServiceHarmonyRequest then gmem_export.ServiceHarmonyRequest(render_co~=nil) end
        local published, _, spans = gmem_export.PublishSongForm(Get_Stretched_ABCD_Index, false, render_co~=nil)
        if published and spans and not render_co then
            spans=config.meterPublish(spans,false)
            gmem_export.SetTrackSongSpans(r.EnumProjects(-1,""),spans)
        end
        if published and spans and gmem_export.RestorePlaybackCache then
            pcall(gmem_export.RestorePlaybackCache, spans, render_co~=nil)
        end
        if N2N_Lifecycle.playback then N2N_Lifecycle.playback.tick(gmem_export,render_co~=nil) end
        gmem_export.PublishTrackIdentity(false)
        gmem_export.ServicePatternLibrary()
        if gmem_export.ServiceDrumPatternSets then gmem_export.ServiceDrumPatternSets() end
        if gmem_export.ServiceDrumCatalog then gmem_export.ServiceDrumCatalog() end
        gmem_export.ServiceDrumNotices(render_co~=nil)
        if now>=(config.nextTrackReview or 0) then
            config.nextTrackReview=now+.25
            if config.trackReview.check() then N2N_Lifecycle.gui=true end
        end
    end
    -- A delayed audition mute is a service, not a drawing operation.
    if audition_mute_time and reaper.time_precise() > audition_mute_time then
        if audition_track and reaper.ValidatePtr(audition_track,"MediaTrack*") then
            reaper.SetMediaTrackInfo_Value(audition_track,"B_MUTE",1)
        end
        audition_mute_time=nil
    end
    -- A drum instrument selection requires a visible modal. Reveal the GUI
    -- only when a real arranger request needs user input.
    if gmem_export.DrumInstrumentFallbackToken then
        local pending=gmem_export.DrumInstrumentFallbackToken()
        if pending and pending~=N2N_Lifecycle.last_fallback then
            N2N_Lifecycle.gui=true
        end
        N2N_Lifecycle.last_fallback=pending
    end
    if not N2N_Lifecycle.gui then
        N2N_Lifecycle.publish_gui_state()
        r.defer(IM_GUI_Loop)
        return
    end
    N2N_Lifecycle.create_gui()
    if N2N_Lifecycle.draft then
        if render_co and config.guard.checkReview
            and not config.guard.checkReview() then
            render_co,modal_on=nil,false
            if (config.buildProgress or 0)>0 then
                render_feedback=(render_feedback or "").."Setup stopped. Completed track batches remain in Undo History.\n"
                config.buildProgress=nil
            end
            if N2N_Lifecycle.draft.cancelReview then N2N_Lifecycle.draft.cancelReview() end
            Report_Chart_Error("The project or chart changed during review. Please render again.")
        end
        local prior_epoch = N2N_Lifecycle.draft.epoch
        N2N_Lifecycle.draft.begin()
        if N2N_Lifecycle.draft.blocked then
            N2N_Lifecycle.opened=false
            N2N_Lifecycle.gui=false
            N2N_Lifecycle.publish_gui_state()
            if N2N_Lifecycle.managed then r.defer(IM_GUI_Loop) end
            return
        end
        if prior_epoch~=N2N_Lifecycle.draft.epoch and not is_track_builder_open then
            if config.LoadBuilderForProject() then drum_catalog_revision=-1 end
        end
    end
    if N2N_Lifecycle.edit then
        N2N_Lifecycle.edit.frame(r,N2N_Lifecycle,N2N_Lifecycle.editCodec,
            is_track_builder_open or modal_on or History.offer or History.patternReview or
            gmem_export.BackupRunning or N2N_Lifecycle.editBusy or N2N_Lifecycle.draft.problem or
            r.GetPlayStateEx(0)~=0 or r.EnumProjects(0x40000000,""),
            function(c)
                N2N_Lifecycle.edit.validate(c,N2N_PrintChartData,musictheory,config.guard,numbers_to_letters,letters_to_numbers)
            end,
            function()
                local _,why=Action_Update("api")
                return render_co~=nil,why or "Update did not start"
            end,render_co~=nil)
    end
    History.patternFrame()
    History.tick(now)
    if r.N2N_QueryContextV1 and now>=(History.queryNext or 0) then
        History.queryNext=now+.2
        local stamp=r.N2N_QueryContextV1()
        if stamp~="" then
            local pending,id=History.updateNeeded()
            local flag=render_co and "busy" or (not id and "none" or (pending and "dirty" or "clean"))
            r.SetExtState("N2N_QUERY_V1","status",stamp.."|"..flag.."|"..tostring(now),false)
        end
    end
    N2N_Lifecycle.opened=true
    N2N_Lifecycle.publish_gui_state()
    if focus_request~="" or arranger_focus or N2N_Lifecycle.reveal then
        N2N_Lifecycle.reveal=false
        r.ImGui_SetNextWindowCollapsed(ctx,false,r.ImGui_Cond_Always())
        r.ImGui_SetNextWindowFocus(ctx)
        Raise_N2N_Window("Numbers2Notes - Nashville Number Charts for Reaper")
    end
    if not N2N_Lifecycle.audit_done then
        N2N_Lifecycle.audit_done=true
        if Check_Plugins_On_Startup() then modal_on=true end
    end
    local rv
    local rc

    local current_audition_key = set_the_key(header_area)
    audition_key_shift = musictheory.key_table[current_audition_key] or 0

    Push_N2N_Styles(ctx)
    reaper.ImGui_PushFont(ctx, N2N_Lifecycle.ui_font)

    -- Tracks and Theory own their scrolling regions; don't pass their wheel
    -- gestures to the outer Numbers2Notes window.
    local active_window_flags = window_flags
    -- The floating window can grow. Only an explicit reset forces its size.
    r.ImGui_SetNextWindowSizeConstraints(ctx,win_w,win_h,100000,100000)
    local allow_docking = r.GetExtState("Numbers2Notes", "AllowDocking") == "1"
    if N2N_Lifecycle.resetWindow then
        N2N_Lifecycle.resetWindow=nil
        local vp=r.ImGui_GetMainViewport(ctx)
        local x,y=r.ImGui_Viewport_GetPos(vp)
        local w,h=r.ImGui_Viewport_GetSize(vp)
        if r.ImGui_SetNextWindowDockID then r.ImGui_SetNextWindowDockID(ctx,0) end
        r.ImGui_SetNextWindowSize(ctx,win_w,win_h,r.ImGui_Cond_Always())
        r.ImGui_SetNextWindowPos(ctx,x+math.max(0,(w-win_w)/2),y+math.max(0,(h-win_h)/2),r.ImGui_Cond_Always())
        r.ImGui_SetNextWindowCollapsed(ctx,false,r.ImGui_Cond_Always())
    elseif not allow_docking then
        if r.ImGui_WindowFlags_NoDocking then active_window_flags = active_window_flags | r.ImGui_WindowFlags_NoDocking() end
        if r.ImGui_SetNextWindowDockID then r.ImGui_SetNextWindowDockID(ctx, 0) end
    end
    if (feedback_tab_mode==4 or feedback_tab_mode==5 or feedback_tab_mode==14) and charting_tab_mode~=8 then
        active_window_flags=active_window_flags | r.ImGui_WindowFlags_NoScrollbar() | r.ImGui_WindowFlags_NoScrollWithMouse()
    elseif feedback_tab_mode == 11 or feedback_tab_mode == 6 then
        active_window_flags = active_window_flags | r.ImGui_WindowFlags_NoScrollWithMouse()
    end
    local visible, open =
        reaper.ImGui_Begin(ctx, "Numbers2Notes - Nashville Number Charts for Reaper", true, active_window_flags)




    if visible then
    
    
        N2N_Lifecycle.panels=N2N_Lifecycle.measurePanels(r.ImGui_GetWindowSize(ctx))
        -- Handle global Hotkeys
        local is_shift_down = reaper.ImGui_IsKeyDown(ctx, reaper.ImGui_Mod_Shift())

        if not History.offer and reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F7(), false) then
            Action_SetupAndRender()
        end
        if not History.offer and reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F8(), false) then
            N2N_Lifecycle.updateAfterInput=true
        end

        -- Transport Hotkeys
        if is_shift_down and reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_1(), false) then
            N2N_MIDI_Panic(false)
        end -- Panic (!)
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F9(), false) then
            reaper.Main_OnCommand(1013, 0)
        end -- Record
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F10(), false) then
            reaper.Main_OnCommand(1007, 0)
        end -- Play
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F11(), false) then
            reaper.Main_OnCommand(1016, 0)
            N2N_MIDI_Panic(true)
        end -- Stop
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_F12(), false) then
            reaper.Main_OnCommand(1008, 0)
        end -- Pause
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_PageDown(), false) then
            reaper.Main_OnCommand(40172, 0)
        end -- Prev
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_PageUp(), false) then
            reaper.Main_OnCommand(40173, 0)
        end -- Next
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_Home(), false) then
            reaper.Main_OnCommand(40042, 0)
        end -- Prev
        if reaper.ImGui_IsKeyPressed(ctx, reaper.ImGui_Key_End(), false) then
            reaper.Main_OnCommand(40043, 0)
        end -- Next

        if modal_on == true then
            N2N_Lifecycle.push_dialog_colors(ctx)

            r.ImGui_OpenPopup(ctx, "Status:")

            local win_x, win_y = r.ImGui_GetWindowPos(ctx)
            local win_w, win_h = r.ImGui_GetWindowSize(ctx)

            r.ImGui_SetNextWindowPos(
                ctx,
                win_x + (win_w * 0.5),
                win_y + (win_h * 0.5),
                render_co and r.ImGui_Cond_Always() or r.ImGui_Cond_Appearing(),
                0.5,
                0.5
            )

            local compact=render_co and G_startup_missing_report=="" and type(render_status_msg)~="table"
            r.ImGui_SetNextWindowSize(ctx,compact and 405 or 720,compact and 0 or 460,r.ImGui_Cond_Always())

            if r.ImGui_BeginPopupModal(ctx, "Status:") then
                -- ERROR STATE: Show Missing Plugins
                if G_startup_missing_report ~= "" then
                    r.ImGui_TextColored(ctx, 0xFF5555FF, "MISSING DEPENDENCIES")
                    r.ImGui_Separator(ctx)

                    -- 1. Scrollable, Selectable Text Box (Allows Copying)
                    if r.ImGui_BeginChild(ctx, "error_scroll", 700, 350) then
                        N2N_Lifecycle.mono_input(
                            ctx,
                            "##report_display",
                            G_startup_missing_report,
                            -1,
                            -1,
                            r.ImGui_InputTextFlags_ReadOnly()
                        )
                        r.ImGui_EndChild(ctx)
                    end

                    r.ImGui_Separator(ctx)

                    -- 2. Buttons
                    if r.ImGui_Button(ctx, "Copy Report to Clipboard", 200, 30) then
                        r.ImGui_SetClipboardText(ctx, G_startup_missing_report)
                    end

                    r.ImGui_SameLine(ctx)

                    if r.ImGui_Button(ctx, "Refresh / Re-Scan", 200, 30) then
                        local still_broken = Check_Plugins_On_Startup()
                        if not still_broken then
                            modal_on = false
                            G_startup_missing_report = ""
                            r.ImGui_CloseCurrentPopup(ctx)
                        end
                    end

                    r.ImGui_SameLine(ctx)

                    if r.ImGui_Button(ctx, "Close Script", 120, 30) then
                        open = false
                    end
                else
                    -- A review request suspends only preflight. No edit,
                    -- undo block or refresh suppression spans this dialog.
                    local answer
                    local waiting=type(render_status_msg)=="table"
                    if waiting then
                        local request=render_status_msg
                        r.ImGui_TextWrapped(ctx,request.title)
                        r.ImGui_Separator(ctx)
                        if request.more then
                            -- Keep Cancel accessible even at large UI font sizes.
                            if r.ImGui_BeginChild(ctx,"review_midi",0,-44) then
                                r.ImGui_TextWrapped(ctx,request.detail)
                                for _,option in ipairs(request.options) do
                                    r.ImGui_Dummy(ctx,0,3)
                                    if r.ImGui_Button(ctx,option[2],-1,28) then answer=option[1] end
                                    r.ImGui_TextWrapped(ctx,option[3])
                                end
                                if r.ImGui_SmallButton(ctx,request.expanded and "Hide details" or "Show details") then
                                    request.expanded=not request.expanded
                                end
                                if request.expanded then r.ImGui_TextWrapped(ctx,request.more) end
                                r.ImGui_EndChild(ctx)
                            end
                        else
                            if r.ImGui_BeginChild(ctx,"review",0,185) then
                                r.ImGui_TextWrapped(ctx,request.detail)
                                r.ImGui_EndChild(ctx)
                            end
                            for _,option in ipairs(request.options) do
                                if r.ImGui_Button(ctx,option[2],-1,28) then answer=option[1] end
                            end
                        end
                        if r.ImGui_Button(ctx,request.cancel or "Cancel the entire render",-1,28) then answer=false end
                    else
                        r.ImGui_TextWrapped(ctx,render_status_msg)
                        if config.buildProgress then
                            r.ImGui_ProgressBar(ctx,config.buildProgress,-1,10,"")
                        end
                    end
                    -- Give the first status frame time to paint. Never delay F8 or a review reply.
                    if render_co and (waiting and answer~=nil or not waiting and now>=(config.buildReadyAt or 0)) then
                        local success,msg=coroutine.resume(render_co,answer)
                        if not success then
                            N2N_Lifecycle.editPublished=false
                            reaper.ShowConsoleMsg("Render Error: "..tostring(msg).."\n")
                            reaper.ShowMessageBox("Render stopped. "..tostring(msg):match("[^\n]+")..
                                "\nIf an interrupted render appears in Undo History, undo it to restore the project.","Numbers2Notes",0)
                        end
                        if coroutine.status(render_co)=="dead" then
                            render_co,modal_on=nil,false
                            if History.updateAttempt and History.updateAttempt.project==r.EnumProjects(-1,"") and History.updateNeeded() then
                                render_feedback=(render_feedback or "").."Update did not finish. The chart is still marked for update.\n"
                            end
                            config.buildProgress=nil
                            r.ImGui_CloseCurrentPopup(ctx)
                        else
                            render_status_msg=msg or "Rendering..."
                        end
                    end
                end

                r.ImGui_EndPopup(ctx)
            end
            reaper.ImGui_PopStyleColor(ctx, 9) -- Dialog palette
        end

        local draft=N2N_Lifecycle.draft
        if draft and draft.problem then
            r.ImGui_TextColored(ctx,0xFFD19BFF,"Chart not saved in this project ("..draft.problem.."). Use File > Save as... to keep a copy.")
            r.ImGui_SameLine(ctx)
            if r.ImGui_SmallButton(ctx,"Retry save") then draft.retry=true end
        end

        reaper.ImGui_BeginGroup(ctx)
        reaper.ImGui_Dummy(ctx, 0, 2) -- Change '8' to make the gap bigger or smaller
        -- Start the tabs
        r.ImGui_BeginTabBar(ctx, "Charting", r.ImGui_TabBarFlags_None())

        if r.ImGui_BeginTabItem(ctx, "Chord #",nil,History.goto_tab==1 and r.ImGui_TabItemFlags_SetSelected() or 0) then
            if History.goto_tab==1 then History.goto_tab=nil end
            if last_charting_tab == 7 then

                local cur_key = set_the_key(header_area)
                chord_charting_area = N2N_Lifecycle.swapChart(cur_key,chord_charting_area_letters,false)
            end
            last_charting_tab = 1
            charting_tab_mode = 1
            work_zone = chord_charting_area
            r.ImGui_EndTabItem(ctx)
        end

        if r.ImGui_BeginTabItem(ctx, "Letters",nil,History.goto_tab==7 and r.ImGui_TabItemFlags_SetSelected() or 0) then
            if History.goto_tab==7 then History.goto_tab=nil end
            if last_charting_tab == 1 then

                local cur_key = set_the_key(header_area)
                chord_charting_area_letters = N2N_Lifecycle.swapChart(cur_key,chord_charting_area,true)
            end
            last_charting_tab = 7
            charting_tab_mode = 7
            work_zone = chord_charting_area_letters
            r.ImGui_EndTabItem(ctx)
        end

        if r.ImGui_BeginTabItem(ctx, "Lyrics") then
            charting_tab_mode = 5
            work_zone = lyrics_charting_area
            r.ImGui_EndTabItem(ctx)
        end

        if r.ImGui_BeginTabItem(ctx, "Notes") then
            charting_tab_mode = 6
            work_zone = notes_charting_area
            r.ImGui_EndTabItem(ctx)
        end


        if r.ImGui_BeginTabItem(ctx,"History",nil,History.goto_tab==8 and r.ImGui_TabItemFlags_SetSelected() or 0) then
            if charting_tab_mode~=8 or History.goto_tab==8 then History.refresh=true end
            if History.goto_tab==8 then History.goto_tab=nil end
            charting_tab_mode=8
            r.ImGui_EndTabItem(ctx)
        end
        if charting_tab_mode~=8 then Draw_Sticky_Mini_Chord_Bar(ctx) end

        r.ImGui_EndTabBar(ctx)

        reaper.ImGui_Dummy(ctx, 0, 3) -- Change '8' to make the gap bigger or smaller

        if charting_tab_mode == 1 or charting_tab_mode == 7 then
                    local text_area_width = N2N_Lifecycle.panels.left
                    --ZZ EDIT HERE  Shared editor height includes the measured header.
                    local top=r.ImGui_GetCursorPosY(ctx)
                    if show_headers == true then
                        N2N_Lifecycle.headerUI(text_area_width)
                        r.ImGui_SetCursorPosY(ctx,r.ImGui_GetCursorPosY(ctx)+4)
                        local height_with_headers=math.max(80,N2N_Lifecycle.panels.editorHeight-(r.ImGui_GetCursorPosY(ctx)-top))
                        if charting_tab_mode == 1 then
                            draw_chart_editor(1,text_area_width,height_with_headers)
                        else
                            draw_chart_editor(7,text_area_width,height_with_headers)
                        end
                    else
                        if r.ImGui_Button(ctx, "Display Header Info", nil, nil) then
                            show_headers = true
                        end
                        
                        local height_no_headers=math.max(80,N2N_Lifecycle.panels.editorHeight-(r.ImGui_GetCursorPosY(ctx)-top))
                        if charting_tab_mode == 1 then
                            draw_chart_editor(1,text_area_width,height_no_headers)
                        else
                            draw_chart_editor(7,text_area_width,height_no_headers)
                        end
                    end
        elseif charting_tab_mode == 8 then
            History.draw()
        elseif charting_tab_mode == 2 then
            local changed_l1, new_l1 =
                N2N_Lifecycle.mono_input(
                ctx,
                "##lead1_charting_area",
                lead1_charting_area,
                685,
                589,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            if changed_l1 then
                lead1_charting_area = new_l1
            end

            reaper.ImGui_Dummy(ctx, 250, 5)
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Render Lead 1 Track", nil, nil) then
                render_lead1()
            end
        elseif charting_tab_mode == 3 then
            local changed_l2, new_l2 =
                N2N_Lifecycle.mono_input(
                ctx,
                "##lead2_charting_area",
                lead2_charting_area,
                685,
                589,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            if changed_l2 then
                lead2_charting_area = new_l2
            end

            reaper.ImGui_Dummy(ctx, 250, 5)
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Render Lead 2 Track", nil, nil) then
                render_lead2()
            end
        elseif charting_tab_mode == 4 then
            local changed_b, new_b =
                N2N_Lifecycle.mono_input(
                ctx,
                "##bass_charting_area",
                bass_charting_area,
                685,
                589,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            if changed_b then
                bass_charting_area = new_b
            end

            reaper.ImGui_Dummy(ctx, 250, 5)
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Render Bass Track", nil, nil) then
                render_bass()
            end
        elseif charting_tab_mode == 5 then
            local changed_ly, new_ly =
                N2N_Lifecycle.mono_input(
                ctx,
                "##lyrics_charting_area",
                lyrics_charting_area,
                N2N_Lifecycle.panels.left,
                N2N_Lifecycle.panels.editorHeight,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            if changed_ly then
                lyrics_charting_area = new_ly
            end
        elseif charting_tab_mode == 6 then
            local changed,value=N2N_Lifecycle.mono_input(ctx,"##notes_charting_area",
                notes_charting_area,N2N_Lifecycle.panels.left,N2N_Lifecycle.panels.editorHeight,r.ImGui_InputTextFlags_AllowTabInput())
            if changed then notes_charting_area=value end
        end

        reaper.ImGui_EndGroup(ctx) -- THIS CLOSES THE LEFT PANEL!
        N2N_Lifecycle.panel_bottom=select(2,r.ImGui_GetItemRectMax(ctx))
        -- F8 must see the current frame's edits to header, numbers and letters.
        if N2N_Lifecycle.updateAfterInput then
            N2N_Lifecycle.updateAfterInput=nil
            Action_Update()
        end
        -- History temporarily occupies both editor panels, but the menu bar
        -- and transport remain available. Retain feedback tab selection.
        if charting_tab_mode~=8 then
            r.ImGui_SameLine(ctx)
            reaper.ImGui_BeginGroup(ctx) -- THIS STARTS THE RIGHT PANEL!
        end

        if r.ImGui_BeginMenuBar(ctx) then
            if r.ImGui_BeginMenu(ctx, "File") then
                if gmem_export.LastPatternBackup and r.CF_ShellExecute and r.ImGui_MenuItem(ctx,"Open Last Pattern Backup") then
                    r.CF_ShellExecute(gmem_export.LastPatternBackup)
                end
                if r.ImGui_MenuItem(ctx,"Get My Chart Back!") then History.goto_tab=8 end
                if r.ImGui_MenuItem(ctx, "New Chart") then
                    History.capture()
                    History.reset(1)
                    N2N_Lifecycle.chart_notes=""
                    header_area = [[Title: 
Writer: 
BPM: 
Meter: 4/4
Key: 
Swing: 
Form: I V C V C B C O]]
                    chord_charting_area =
                        [[
{#}
- -

{I}




{V}  




{C}




{B}




{O}




]]
                end

                if r.ImGui_MenuItem(ctx, "Open Chart") then
                    local info = debug.getinfo(1, "S")
                    local path = info.source:match [[^@?(.*[\/])[^\/]-$]]
                    local chordchart_path = path .. "ChordCharts/"

                    retval, selected_path =
                        reaper.GetUserFileNameForRead(
                        chordchart_path,
                        "Select the Chord Chart you wish to open.",
                        "txt"
                    )

                    if retval then
                        local settings = io.open(selected_path, "r")
                        if settings ~= nil then
                            local readfilecontents = settings:read("*all"):gsub("\r\n","\n")
                            settings:close()

                            History.capture()
                            History.reset(1)
                            -- 1. RESET GROOVE TO DEFAULT (Crucial step for old files)
                            for i = 1, 32 do
                                groove_data[i] = 0.0
                            end

                            -- 2. FIND TAGS
                            local _, header_startie = string.find(readfilecontents, "<header_area>\n")
                            local header_endie, _ = string.find(readfilecontents, "\n</header_area>")

                            local _, chords_startie = string.find(readfilecontents, "<chord_charting_area>\n")
                            local chords_endie, _ = string.find(readfilecontents, "\n</chord_charting_area>")

                            local _, lyrics_startie = string.find(readfilecontents, "<lyrics_charting_area>\n")
                            local lyrics_endie, _ = string.find(readfilecontents, "\n</lyrics_charting_area>")

                            local _, notes_startie = string.find(readfilecontents, "<notes_charting_area>\n")
                            local notes_endie, _ = string.find(readfilecontents, "\n</notes_charting_area>")

                            -- >>> FIND GROOVE DATA <<<
                            local _, gr_start = string.find(readfilecontents, "<groove_data>\n")
                            local gr_end, _ = string.find(readfilecontents, "\n</groove_data>")

                            -- 3. LOAD CONTENT
                            if header_startie and header_endie and header_endie > header_startie then
                                header_area = string.sub(readfilecontents, header_startie + 1, header_endie - 1)
                            end

                            if chords_startie and chords_endie and chords_endie > chords_startie then
                                chord_charting_area = string.sub(readfilecontents, chords_startie + 1, chords_endie - 1)
                            end

                            if lyrics_startie and lyrics_endie and lyrics_endie > lyrics_startie then
                                lyrics_charting_area =
                                    string.sub(readfilecontents, lyrics_startie + 1, lyrics_endie - 1)
                            end

                            N2N_Lifecycle.chart_notes = N2N_Lifecycle.read_chart_notes(readfilecontents)
                            notes_charting_area = ""
                            if notes_startie and notes_endie and notes_endie > notes_startie then
                                notes_charting_area = string.sub(readfilecontents, notes_startie + 1, notes_endie - 1)
                            end

                            -- >>> LOAD GROOVE DATA <<<
                            if gr_start and gr_end and gr_end > gr_start then
                                local gr_str = string.sub(readfilecontents, gr_start + 1, gr_end - 1)
                                local idx = 1
                                for val in string.gmatch(gr_str, "([^,]+)") do
                                    if idx <= 32 then
                                        groove_data[idx] = tonumber(val) or 0.0
                                        idx = idx + 1
                                    end
                                end
                            end

                            History.mark_saved(selected_path)
                            History.afterLoad()
                            if not History.updateNeeded() then Export_Groove_To_GMEM() end
                        end
                    end
                end

                if r.ImGui_MenuItem(ctx, "Save") then
                    History.capture()
                    if last_charting_tab==7 then
                        chord_charting_area=letters_to_numbers(set_the_key(header_area),chord_charting_area_letters)
                    end
                    local path=Autosave()
                    History.mark_saved(path)
                    History.writeChart("draft")
                end
                if r.ImGui_MenuItem(ctx, "Save as...") then History.save() end

                --if r.ImGui_MenuItem(ctx, "Quit") then
                --r.ShowConsoleMsg("Quitting...\n")
                --end
                r.ImGui_EndMenu(ctx)
            end
            if r.ImGui_BeginMenu(ctx, "Preferences") then
                if r.ImGui_BeginMenu(ctx, "Window") then
                    if r.ImGui_MenuItem(ctx,"Reset to default size") then N2N_Lifecycle.resetWindow=true end
                    if r.ImGui_MenuItem(ctx,"Neutral Entry background",nil,N2N_Lifecycle.neutralEntry) then
                        N2N_Lifecycle.neutralEntry=not N2N_Lifecycle.neutralEntry
                        r.SetExtState("Numbers2Notes","NeutralEntry",N2N_Lifecycle.neutralEntry and "1" or "0",true)
                    end
                    if r.ImGui_MenuItem(ctx, "Allow docking (advanced)", nil, allow_docking) then
                        r.SetExtState("Numbers2Notes", "AllowDocking", allow_docking and "0" or "1", true)
                    end
                    r.ImGui_EndMenu(ctx)
                end
                if N2N_Lifecycle.playback then N2N_Lifecycle.playback.menu(ctx) end
                N2N_Lifecycle.draw_font_menu(ctx)
                config.pulseGridMenu(ctx)
                config.directHarmony.menu(ctx)
                config.trackReview.menu(ctx)
                r.ImGui_EndMenu(ctx)
            end
            --[[if r.ImGui_BeginMenu(ctx, "Edit") then
                if r.ImGui_MenuItem(ctx, "Select All") then             -- MENU ITEMS
                    r.ShowConsoleMsg("Selecting...\n")
                end
                if r.ImGui_MenuItem(ctx, "Cut") then
                    r.ShowConsoleMsg("Cutting...\n")
                end
                if r.ImGui_MenuItem(ctx, "Copy") then
                    r.ShowConsoleMsg("Copying...\n")
                end
                if r.ImGui_MenuItem(ctx, "Paste") then
                    r.ShowConsoleMsg("Pasting...\n")
                end
                r.ImGui_EndMenu(ctx)
            end
      ]]
            --[[
            if r.ImGui_BeginMenu(ctx, "Formats") then            -- MENU ITEMS
                if r.ImGui_MenuItem(ctx, "Get Formats Info") then
                    r.ShowConsoleMsg("Open Format Info...\n")
                end
                if r.ImGui_MenuItem(ctx, "Get info on BIAB") then
                    r.ShowConsoleMsg("Showing BIAB info\n")
                end
                if r.ImGui_MenuItem(ctx, "Get info on OneMotion.com Chord Player") then
                    r.ShowConsoleMsg("Chord Player Info\n")
                end
                if r.ImGui_MenuItem(ctx, 'Convert Clipboard contents from to Onemotion.com "Edit All"') then
                    import_onemotion()
                end
                if r.ImGui_MenuItem(ctx, 'Export to Onemotion.com Chord Player "Edit All" paste in') then
                    render_onemotion()
                end
                if r.ImGui_MenuItem(ctx, "Get info on ChordSheet.com") then
                    r.ShowConsoleMsg("Chordsheet.com Info\n")
                end
                if r.ImGui_MenuItem(ctx, "Go to Chordsheet.com") then
                    r.ShowConsoleMsg("Open Chordsheet.com website\n")
                end
                r.ImGui_EndMenu(ctx)                    -- MENU ITEMS
            end
            if r.ImGui_BeginMenu(ctx, "Audition and Render") then
                if r.ImGui_MenuItem(ctx, "Audition Selection") then
                    r.ShowConsoleMsg("Auditioning Selection\n")
                end
                if r.ImGui_MenuItem(ctx, "Audition Chart") then
                    r.ShowConsoleMsg("Auditioning Chart\n")
                end
                if r.ImGui_MenuItem(ctx, "Render Selection at Cursor") then
                    r.ShowConsoleMsg("Render Selection at Cursor\n")
                end
                if r.ImGui_MenuItem(ctx, "Render Chart at Cursor") then
                    r.ShowConsoleMsg("Render Chart at Cursor\n")
                end
                if r.ImGui_MenuItem(ctx, "Render New Chart Tracks") then
                    render_all()
                end                              -- MENU ITEMS
                r.ImGui_EndMenu(ctx)
            end
      ]]
            local pending,_,why=History.updateNeeded()
            if pending then
                r.ImGui_TextColored(ctx,0x800018FF,render_co and "Updating..." or "Update Needed")
                if not render_co and r.ImGui_IsItemHovered(ctx) then r.ImGui_SetTooltip(ctx,why) end
            end
            r.ImGui_EndMenuBar(ctx)
        end
        History.offerUpdate()

        if charting_tab_mode~=8 then
        reaper.ImGui_Dummy(ctx, 0, 2) -- Adjust this number to push the Right tabs down!

        if r.ImGui_BeginTabBar(ctx, "Feedback", r.ImGui_TabBarFlags_None()) then
            local render_flags=config.select_render and r.ImGui_TabItemFlags_SetSelected() or 0
            if r.ImGui_BeginTabItem(ctx, "Render",nil,render_flags) then
                config.select_render=nil
                feedback_tab_mode = 0
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Entry") then
                feedback_tab_mode = 1
                r.ImGui_EndTabItem(ctx)
            end
            local tracks_flags=N2N_Lifecycle.select_tracks and r.ImGui_TabItemFlags_SetSelected() or 0
            if r.ImGui_BeginTabItem(ctx, "Tracks", nil, tracks_flags) then
                feedback_tab_mode = 11
                N2N_Lifecycle.select_tracks=false
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Drums") then
                feedback_tab_mode = 13
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Mix") then
                feedback_tab_mode = 12
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Groove") then
                feedback_tab_mode = 10
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Theory") then
                feedback_tab_mode = 6
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Print/Web") then
                feedback_tab_mode = 14
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Import") then
                feedback_tab_mode = 4
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Export") then
                feedback_tab_mode = 5
                r.ImGui_EndTabItem(ctx)
            end
            if r.ImGui_BeginTabItem(ctx, "Help") then
                feedback_tab_mode = 8
                r.ImGui_EndTabItem(ctx)
            end
            r.ImGui_EndTabBar(ctx)
        end
        if feedback_tab_mode == 4 then
            if r.ImGui_BeginTabBar(ctx, "Import", r.ImGui_TabBarFlags_None()) then
                if r.ImGui_BeginTabItem(ctx, "Import Letter Chords") then
                    import_tab_mode = 1
                    r.ImGui_EndTabItem(ctx)
                end
                --[[]
        if r.ImGui_BeginTabItem(ctx, 'Import BIAB Chords') then
          import_tab_mode = 2
          r.ImGui_EndTabItem(ctx)
        end
        ]]
                if r.ImGui_BeginTabItem(ctx, "Import OneMotion Chords") then
                    import_tab_mode = 3
                    r.ImGui_EndTabItem(ctx)
                end
                r.ImGui_EndTabBar(ctx)
            end
        end

        if feedback_tab_mode == 5 then
            if r.ImGui_BeginTabBar(ctx, "Export", r.ImGui_TabBarFlags_None()) then
                if r.ImGui_BeginTabItem(ctx, "Export to BIAB") then
                    export_tab_mode = 1
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Export to OneMotion.com") then
                    export_tab_mode = 2
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Export to Chordsheet.com") then
                    export_tab_mode = 3
                    r.ImGui_EndTabItem(ctx)
                end
                r.ImGui_EndTabBar(ctx)
            end
        end

        local help_content_height
        if feedback_tab_mode == 8 then
            r.ImGui_TextColored(ctx,verylightgray,"Numbers2Notes setup and required plug-ins")
            r.ImGui_SameLine(ctx)
            local label="v"..N2N_Lifecycle.version
            local x=r.ImGui_GetCursorPosX(ctx)
            r.ImGui_SetCursorPosX(ctx,x+math.max(0,r.ImGui_GetContentRegionAvail(ctx)-r.ImGui_CalcTextSize(ctx,label)-4))
            r.ImGui_TextColored(ctx,verylightgray,label)
            Link("https://rockumk.github.io/AHS_Music_Tech/Numbers2Notes.html")
            r.ImGui_Separator(ctx)
            if r.ImGui_BeginTabBar(ctx, "Help", r.ImGui_TabBarFlags_None()) then
                if r.ImGui_BeginTabItem(ctx, "Sample Song") then
                    help_tab_mode = 1
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Template") then
                    help_tab_mode = 2
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Code Help") then
                    help_tab_mode = 3
                    r.ImGui_EndTabItem(ctx)
                end -- TABS
                if r.ImGui_BeginTabItem(ctx, "Section Help") then
                    help_tab_mode = 4
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Chord Help") then
                    help_tab_mode = 5
                    r.ImGui_EndTabItem(ctx)
                end
                if r.ImGui_BeginTabItem(ctx, "Rhythm Help") then
                    help_tab_mode = 6
                    r.ImGui_EndTabItem(ctx)
                end
                --if r.ImGui_BeginTabItem(ctx, "Swing Help") then
                --    help_tab_mode = 7
                --   r.ImGui_EndTabItem(ctx)
                --end
                r.ImGui_EndTabBar(ctx)
            end
        end
        if feedback_tab_mode == 11 then
            gmem_export.DrawTracks(ctx, fontsmall, Open_N2N_Topline_Editor, N2N_Lifecycle.ui_font,N2N_Lifecycle.panel_bottom,N2N_Lifecycle.panelWidth(588))
        end
        if feedback_tab_mode == 13 then
            r.ImGui_Dummy(ctx,0,8)
            r.ImGui_TextColored(ctx,0xECEFF4FF,"Drum Maps")
            r.ImGui_Separator(ctx)
            local midi_note_names_path = r.GetResourcePath() .. "/Data/AHS_Music_Tech/DrumArranger/MIDINoteNames"
            if r.ImGui_Button(ctx,"Open Drum Arranger Map Directory",0,30) then
                if r.CF_ShellExecute then
                    r.CF_ShellExecute(midi_note_names_path)
                else
                    r.ShowMessageBox("SWS Extension is required to open the folder automatically.\n\n" .. midi_note_names_path,"Drum Arranger Maps",0)
                end
            end
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xECEFF4FF)
            r.ImGui_TextWrapped(ctx,midi_note_names_path)
            r.ImGui_PopStyleColor(ctx)
            if gmem_export.StartDrumCatalog and r.ImGui_Button(ctx,"Refresh Drum Library",0,30) then
                gmem_export.StartDrumCatalog()
            end
            if gmem_export.RefreshDrumChoices then
                local _,_,scanning=gmem_export.RefreshDrumChoices()
                if scanning then r.ImGui_TextDisabled(ctx,"Refreshing instrument and preset listings...") end
            end
        end
        if feedback_tab_mode == 12 then
            r.ImGui_Dummy(ctx,0,8)
            r.ImGui_TextColored(ctx,0xECEFF4FF,"N2N Mix")
            r.ImGui_Separator(ctx)
            r.ImGui_PushTextWrapPos(ctx,r.ImGui_GetCursorPosX(ctx)+560)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xECEFF4FF)
            r.ImGui_TextWrapped(ctx,"N2N Mix is a song-structure-aware mixer for Numbers2Notes. Set the musical prominence, dynamics and stereo position of each instrument by section or bar, then use Auto Mix to balance tracks and buses against a master loudness target.")
            r.ImGui_PopStyleColor(ctx)
            r.ImGui_PopTextWrapPos(ctx)
            r.ImGui_Dummy(ctx,0,12)
            r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameRounding(),4)
            if r.ImGui_Button(ctx,"Open N2N Mix",180,30) then
                Open_N2N_Mix()
            end
            r.ImGui_PopStyleVar(ctx)
            r.ImGui_Dummy(ctx,0,24)
            r.ImGui_TextColored(ctx,0xECEFF4FF,"N2N Topline")
            r.ImGui_Separator(ctx)
            r.ImGui_PushTextWrapPos(ctx,r.ImGui_GetCursorPosX(ctx)+560)
            r.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xECEFF4FF)
            r.ImGui_TextWrapped(ctx,"N2N Topline is ideal for melody creation. It displays the song's harmony in the background of the note editor, making it easy to compose melodies against the changing chords. It also supports MPE (MIDI Polyphonic Expression) for expressive, individual-note pitch bends and other per-note expression.")
            r.ImGui_PopStyleColor(ctx)
            r.ImGui_PopTextWrapPos(ctx)
            r.ImGui_Dummy(ctx,0,12)
            r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_FrameRounding(),4)
            local topline_w=math.max(220,r.ImGui_CalcTextSize(ctx,"Open N2N Topline Editor")+24)
            if r.ImGui_Button(ctx,"Open N2N Topline Editor",topline_w,30) then Open_N2N_Topline_Editor() end
            r.ImGui_PopStyleVar(ctx)
        end

        if feedback_tab_mode == 0 then
            N2N_Lifecycle.drawRenderFeedback(History.starter)
        end

        wx = 77
        hx = 17

        if feedback_tab_mode == 1 then
            -- Fixed seven-column grid. Keep the same pitch colors in both themes.
            local entryBg=N2N_Lifecycle.neutralEntry and N2N_Lifecycle.colors.ui.charcoal or N2N_Lifecycle.colors.ui.window
            if N2N_Lifecycle.neutralEntry then
                local x,y=r.ImGui_GetCursorScreenPos(ctx)
                r.ImGui_DrawList_AddRectFilled(r.ImGui_GetWindowDrawList(ctx),x-2,y,x+590,y+619,entryBg)
            end
            r.ImGui_PushStyleVar(ctx,r.ImGui_StyleVar_ItemSpacing(),8,3)
            -- Check specifically if SHIFT is held down (returns true/false)
            local is_shift_down = reaper.ImGui_IsKeyDown(ctx, reaper.ImGui_Mod_Shift())

            --reaper.ImGui_Text(ctx, "Entry Buttons:")

            local utility = N2N_Lifecycle.colors.ui.utility

            reaper.ImGui_BeginGroup(ctx)
            reaper.ImGui_Dummy(ctx, 3, 5)
            N2N_Lifecycle.push_musical_button(ctx,utility,entryBg)
            if r.ImGui_Button(ctx, "Rest", wx, hx) then
                insert_number_text("-  ")
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Return", wx, hx) then
                insert_number_text(string.char(10))
            end

            r.ImGui_PopStyleColor(ctx, 4)
            reaper.ImGui_EndGroup(ctx)
            r.ImGui_SameLine(ctx)
            reaper.ImGui_Dummy(ctx, 55, 5)
            r.ImGui_SameLine(ctx)
            reaper.ImGui_PushFont(ctx, fontsmall)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)

            reaper.ImGui_Text(
                ctx,
                "Hold Shift for Flat Roots / Ctrl to place in chart.\nGlowing = Very Popular / Bright = In Key"
            )

            reaper.ImGui_PopStyleColor(ctx)
            reaper.ImGui_PopFont(ctx)


            reaper.ImGui_Separator(ctx)

            local is_shift_down = reaper.ImGui_IsKeyDown(ctx, reaper.ImGui_Mod_Shift())

            reaper.ImGui_Dummy(ctx, 0, 5)
            reaper.ImGui_SameLine(ctx, 97)

            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)

            reaper.ImGui_Text(ctx, "Classics")

            reaper.ImGui_PopStyleColor(ctx)

            local classics = {
                {r = "1", t = "", display = "       ", t_arr = {0, 4, 7}},
                {r = "2", t = "m", display = "m      ", t_arr = {0, 3, 7}},
                {r = "3", t = "m", display = "m      ", t_arr = {0, 3, 7}},
                {r = "4", t = "", display = "       ", t_arr = {0, 4, 7}},
                {r = "5", t = "", display = "       ", t_arr = {0, 4, 7}},
                {r = "6", t = "m", display = "m      ", t_arr = {0, 3, 7}},
                {r = "7", t = "dim", display = "dim    ", t_arr = {0, 3, 6}}
            }

            for i, c in ipairs(classics) do
                local play_r = c.r
                local v_in = {c.t, c.display, c.t_arr}
                local do_glow = true

                -- Shift Logic: No glow for ANY shifted chords.
                if is_shift_down then
                    do_glow = false
                    if c.r == "7" then
                        play_r = "b7"
                        v_in = {"", "       ", {0, 4, 7}} -- Changes to b7 Major!
                    elseif c.r ~= "1" and c.r ~= "4" then
                        play_r = "b" .. c.r
                    end
                else
                    -- Natural Logic: 7dim never glows
                    if c.r == "7" then
                        do_glow = false
                    end
                end

                N2N_Lifecycle.push_musical_button(ctx,N2N_Lifecycle.colors.bright[play_r],entryBg)
                play_button_midi(v_in, play_r, do_glow)

                r.ImGui_PopStyleColor(ctx, 4)

                if i < #classics then
                    reaper.ImGui_SameLine(ctx)
                end
            end

            reaper.ImGui_Dummy(ctx, 0, 5)

            for i, v in pairs(musictheory.button_table) do
                if v[1] == "L" then
                    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)
                    reaper.ImGui_Text(ctx, v[2])
                    reaper.ImGui_PopStyleColor(ctx)
                    r.ImGui_SameLine(ctx)
                    r.ImGui_Separator(ctx)
                else
                    -- Keep degree order and the existing Shift roots. Only the
                    -- unaltered columns use the chord table's in-key flags.
                    local palette=N2N_Lifecycle.colors
                    local roots=is_shift_down and palette.flatRoots or palette.naturalRoots
                    for degree,root in ipairs(roots) do
                        local bright=root==palette.naturalRoots[degree] and v[3][degree]~=nil
                        local fill=bright and palette.bright[root] or palette.subdued[root]
                        N2N_Lifecycle.push_musical_button(ctx,fill,entryBg)
                        play_button_midi(v, root)
                        r.ImGui_PopStyleColor(ctx, 4)
                        if degree<7 then r.ImGui_SameLine(ctx) end
                    end
                end
            end

            r.ImGui_PopStyleVar(ctx)
        end

        if feedback_tab_mode == 2 then
            r.ImGui_TextColored(ctx,0xECEFF4FF,"Not yet implemented.")

        --[[
    --N2N_Lifecycle.mono_input(ctx,"##feedback_zone", render_feedback, 577, 520,reaper.ImGui_InputTextFlags_AllowTabInput())
        reaper.ImGui_BeginGroup(ctx)
    reaper.ImGui_Dummy(ctx, 3, 5)
        if not type(bol) then bol = true end                -- BUTTONS
        rc, GridTrueFalse = r.ImGui_Checkbox(ctx, "Render Full-Range Chord Grid", GridTrueFalse)
        if not type(bol) then bol = true end
    rc, ChordsTrueFalse = r.ImGui_Checkbox(ctx, "Render Chords", ChordsTrueFalse)
        if not type(bol) then bol = true end
        rc, ChBassTrueFalse = r.ImGui_Checkbox(ctx, "Render Chord + Bass Combo", ChBassTrueFalse)    
        if not type(bol) then bol = true end
    reaper.ImGui_EndGroup(ctx)
    r.ImGui_SameLine(ctx)
    reaper.ImGui_BeginGroup(ctx)
    reaper.ImGui_Dummy(ctx, 3, 5)  
    reaper.ImGui_EndGroup(ctx)
    r.ImGui_SameLine(ctx)
    reaper.ImGui_BeginGroup(ctx)
        reaper.ImGui_Dummy(ctx, 3, 5)
    if not type(bol) then bol = true end
        rc, Lead1TrueFalse = r.ImGui_Checkbox(ctx, "Render Lead 1", Lead1TrueFalse)
    if not type(bol) then bol = true end
        rc, Lead2TrueFalse = r.ImGui_Checkbox(ctx, "Render Lead 2", Lead2TrueFalse)
        if not type(bol) then bol = true end
        rc, BassTrueFalse = r.ImGui_Checkbox(ctx, "Render Bass", BassTrueFalse)

    reaper.ImGui_EndGroup(ctx)
    ]]
        end
        if feedback_tab_mode == 3 then
            r.ImGui_TextColored(ctx,0xECEFF4FF,"Not yet implemented.")
        end

        do
        local scrolling=feedback_tab_mode==4 or feedback_tab_mode==5
        local visible=true
        if scrolling then
            if r.ImGui_GetScrollY(ctx)>0 then r.ImGui_SetScrollY(ctx,0) end
            local tab=feedback_tab_mode==4 and import_tab_mode or export_tab_mode
            --ZZ EDIT HERE  Import/Export viewport below both rows of tabs.
            visible=r.ImGui_BeginChild(ctx,"##Transfer"..feedback_tab_mode.."_"..tab,0,math.max(1,N2N_Lifecycle.panel_bottom-select(2,r.ImGui_GetCursorScreenPos(ctx))))
        end
        if visible then
        if feedback_tab_mode == 4 and import_tab_mode == 1 then
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)
            N2N_Lifecycle.transfer_text(ctx,
                'Paste or type in lettered chord names. See "Help:Rhythm Help" for\nrhythmic formatting.  Then convert to Numbers2Notes System.\n'
            )
            reaper.ImGui_PopStyleColor(ctx)
            Link("https://en.wikipedia.org/wiki/Nashville_Number_System")
            rv, letter_import =
                N2N_Lifecycle.mono_input(
                ctx,
                "##letter_import",
                letter_import,
                --ZZ EDIT HERE  Field width and height in pixels.
                N2N_Lifecycle.panelWidth(584),
                N2N_Lifecycle.panels.importTop,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            reaper.ImGui_Dummy(ctx, 0, 0)
            local midgray = reaper.ImGui_ColorConvertDouble4ToU32(1, .7, .5, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), midgray)
            rv, letter_to_num_key = N2N_Lifecycle.mono_input(ctx, "Key", letter_to_num_key, 35, 20, nil)
            reaper.ImGui_PopStyleColor(ctx)
            r.ImGui_SameLine(ctx)
            reaper.ImGui_Dummy(ctx, 44, 10)
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Convert Letters >> Numbers2Notes format", nil, nil) then
                numbers_from_Letters = letters_to_numbers(letter_to_num_key, letter_import)
            end
            reaper.ImGui_Dummy(ctx, 0, 0)
            rv, numbers_from_Letters =
                N2N_Lifecycle.mono_input(
                ctx,
                "##numbers_from_Letters",
                numbers_from_Letters,
                --ZZ EDIT HERE  Field width and height in pixels.
                N2N_Lifecycle.panelWidth(584),
                math.max(80,select(2,r.ImGui_GetContentRegionAvail(ctx))),
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
        end
        if feedback_tab_mode == 4 and import_tab_mode == 2 then
            r.ImGui_TextColored(ctx,0xECEFF4FF,"Not yet implemented.")
        end

        if feedback_tab_mode == 4 and import_tab_mode == 3 then
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)
            N2N_Lifecycle.transfer_text(ctx,
                "\nNumbers2Notes provides some support for importing from OneMotion.Com's \nChord Player.\n\n"
            )
            reaper.ImGui_PopStyleColor(ctx)
            Link("https://www.onemotion.com/chord-player/")
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), verylightgray)
            N2N_Lifecycle.transfer_text(ctx,
                '\nIt does not support importing chords with inversions and can only\nimport songs with a 4/4 time signature.\n\nMake sure to copy the data from OneMotion\'s "Edit All" dialog with units \nset to "Beat."\n\n '
            )
            reaper.ImGui_PopStyleColor(ctx)

            local midorange = reaper.ImGui_ColorConvertDouble4ToU32(1, .7, .5, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), midorange)
            rv, import_key =
                N2N_Lifecycle.mono_input(
                ctx,
                "Import Key",
                import_key,
                35,
                20,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )

            reaper.ImGui_PopStyleColor(ctx)
            r.ImGui_SameLine(ctx)
            reaper.ImGui_Dummy(ctx, 32, 1)
            r.ImGui_SameLine(ctx)

            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Convert clipboard: OneMotion >> Numbers2Notes format", nil, nil) then
                import_onemotion()
            end
            reaper.ImGui_Dummy(ctx, 0, 0)

            N2N_Lifecycle.mono_input(
                ctx,
                "##onemotionimport",
                onemotionimport,
                --ZZ EDIT HERE  Field width and height in pixels.
                N2N_Lifecycle.panelWidth(584),
                math.max(80,select(2,r.ImGui_GetContentRegionAvail(ctx))),
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
        end

        if feedback_tab_mode==14 then
            local _,remaining=r.ImGui_GetContentRegionAvail(ctx)
            -- Leave room for both transport rows below the two editor panels.
            if r.ImGui_BeginChild(ctx,"##PrintWeb",0,math.max(1,remaining-110)) then
                N2N_ChartPanel()
            end
            r.ImGui_EndChild(ctx)
        end
        if feedback_tab_mode == 5 and export_tab_mode == 1 then
            local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            N2N_Lifecycle.transfer_text(ctx,
                '\n1) Fill in all info including the BIAB style.\n2) In Band in a Box, go to the Edit menu.\n3) Select "Paste Special - from Clipboard text to Song(s) "Ctrl Shift V"\n4) Select "Paste as New Song"\n5) Click OK.\n6) Return to the Edit menu\n7) Again select "Paste Special - from Clipboard text to Song(s)...\n8) Select "Paste into Current Song"\n9) Click OK.\n'
            )
            reaper.ImGui_PopStyleColor(ctx)

            reaper.ImGui_Dummy(ctx, 0, 0)
            local midorange = reaper.ImGui_ColorConvertDouble4ToU32(1, .7, .5, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), midorange)
            rv, biab_style =
                N2N_Lifecycle.mono_input(
                ctx,
                "BIAB style",
                biab_style,
                --ZZ EDIT HERE  BIAB style width and height.
                200,
                20,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            reaper.ImGui_PopStyleColor(ctx)
            reaper.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Convert song to BIAB paste-in format", nil, nil) then
                export_biab()
            end
            reaper.ImGui_Dummy(ctx, 0, 0)
            rv, biab_export_area =
                N2N_Lifecycle.mono_input(
                ctx,
                "##biab_export_area",
                biab_export_area,
                --ZZ EDIT HERE  Field width and height in pixels.
                N2N_Lifecycle.panelWidth(584),
                N2N_Lifecycle.panels.biabHeight,
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
            student = false
            beta = true
            if student then
                N2N_Lifecycle.transfer_text(ctx, "Students...\n")
                N2N_Lifecycle.transfer_text(ctx, "1) Audition and select your style here:\n")
                Link("https://tinyurl.com/StylePick09844879") -- hidden database
                N2N_Lifecycle.transfer_text(ctx,
                    '2) Copy your selected style\'s "Copy Code" in 1st column.\n3) Paste the code into the BIAB Style blank above.\n4) Press the blue "Convert song to BIAB..." button\n5) Copy the output data and paste it in the form at this site...\n'
                )
                Link("https://forms.office.com/r/Tt2D8u0M6c") -- hidden Form
                N2N_Lifecycle.transfer_text(ctx, "6) Download your files here...\n")
                Link(
                    "https://k12mnps-my.sharepoint.com/:f:/g/personal/rkennedy_mnps_org/EuickG4Y9Z1Ig1i9gU2CYqcBzAI28jkiDF3hUZHgO3IEDw?e=vq4nCH"
                ) -- hidden files
            elseif beta then
                reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
                N2N_Lifecycle.transfer_text(ctx,
                    "Students, you can send me your output and I will try to post your \nfiles online for you. Please be patient it is not an automated process.\n"
                )
                reaper.ImGui_PopStyleColor(ctx)
                reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
                N2N_Lifecycle.transfer_text(ctx, "1) Audition and select your style here:\n")
                reaper.ImGui_PopStyleColor(ctx)
                Link("https://tinyurl.com/StylePick") -- hidden database
                reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
                N2N_Lifecycle.transfer_text(ctx,
                    '2) Copy your selected style\'s "Copy Code" in 1st column.\n3) Paste the code into the BIAB Style blank above.\n4) Press the blue "Convert song to BIAB..." button\n5) Copy the output data and paste it in the form at this site...\n'
                )
                reaper.ImGui_PopStyleColor(ctx)
                Link("https://forms.office.com/r/Tt2D8u0M6c") -- hidden Form
                reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
                N2N_Lifecycle.transfer_text(ctx, "6) Download your files here...\n")
                Link(
                    "https://k12mnps-my.sharepoint.com/:f:/g/personal/rkennedy_mnps_org/EuickG4Y9Z1Ig1i9gU2CYqcBzAI28jkiDF3hUZHgO3IEDw?e=vq4nCH"
                ) -- hidden files
                reaper.ImGui_PopStyleColor(ctx)
            else
            end
        end
        if feedback_tab_mode == 5 and export_tab_mode == 2 then
            local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            N2N_Lifecycle.transfer_text(ctx,
                "\nNumbers2Notes provides some support for exporting to OneMotion.Com's \nChord Player.\n"
            )
            reaper.ImGui_PopStyleColor(ctx)
            Link("https://www.onemotion.com/chord-player/")
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            N2N_Lifecycle.transfer_text(ctx,
                '\nIt does not support exporting chords with inversions. Make sure to copy\nthe data from OneMotion\'s "Edit All" dialog with units set to "Beat."\n\n'
            )
            reaper.ImGui_PopStyleColor(ctx)
            --if r.ImGui_Button(ctx, "Convert Chords: Numbers2Notes >> OneMotion Chord Player format", nil, nil) then
            --    render_onemotion()
            --end
            if r.ImGui_Button(ctx, "Convert Numbers2Notes >> OneMotion Chord Player format", nil, nil) then
                Export_OM()
            end
            reaper.ImGui_Dummy(ctx, 0, 0)
            N2N_Lifecycle.mono_input(
                ctx,
                "##onemotionoutput",
                onemotionoutput,
                --ZZ EDIT HERE  Field width and height in pixels.
                N2N_Lifecycle.panelWidth(584),
                math.max(80,select(2,r.ImGui_GetContentRegionAvail(ctx))),
                reaper.ImGui_InputTextFlags_AllowTabInput()
            )
        end

        if feedback_tab_mode == 5 and export_tab_mode == 3 then
            local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            N2N_Lifecycle.transfer_text(ctx,
                "\nNumbers2Notes provides some support for exporting to Chordsheet.Com's \nfree chord chart PDF creation service.\n\nA few things to keep in mind.\n\n  - Only quarter note changes are supported.\n  - Up to 8 chords per bar can be shown but no rhythms will be\n       indicated. Of course you can manually add them by writing\n       them on your print-outs.\n  - Custom links have a 2000 character limit, so very long chord\n       charts may not transfer in their entirety. You may wish to\n       render them in smaller chunks\n  - When you open the link you will need to save to see your PDF.\n  - Download to print.\n  - If you want to save your chord chart at Chordsheet.com, you\n       will need to sign up for their free membership.\n  - The owner of the site has been super cooperative. Please\n       support his efforts.\n\n"
            )
            reaper.ImGui_PopStyleColor(ctx)
            if ccc_renderd == true then
                if r.ImGui_Button(ctx, "Update my custom link.", nil, nil) then
                    export_ccc()
                end

                N2N_Lifecycle.transfer_text(ctx, "\n\nYour custom link...\n\n")
                Link(ccclink)
            else
                if r.ImGui_Button(ctx, "Create my custom link.", nil, nil) then
                    export_ccc()
                end
            end
        end

        end
        if scrolling then r.ImGui_EndChild(ctx) end
        end
        if feedback_tab_mode == 6 then
            if r.ImGui_BeginTabBar(ctx,"##TheoryTabs",0) then
                for i,name in ipairs({"Chord Popularity","Popular Progressions","Song Database"}) do
                    if r.ImGui_BeginTabItem(ctx,name) then
                        N2N_Lifecycle.theoryTab=i
                        r.ImGui_EndTabItem(ctx)
                    end
                end
                r.ImGui_EndTabBar(ctx)
            end
            local tab=N2N_Lifecycle.theoryTab or 1
            if tab==3 then
                N2N_Lifecycle.database.draw()
                History.loadPrompt()
            else
            if r.ImGui_BeginChild(ctx,"##N2NTheoryScroll"..tab,N2N_Lifecycle.panelWidth(592),N2N_Lifecycle.panelHeight(),0) then
                if tab==1 then
                r.ImGui_TextColored(ctx,0xECEFF4FF,"Chord Popularity")
                reaper.ImGui_Separator(ctx)
                r.ImGui_TextColored(ctx,0xECEFF4FF,"For more detailed, up-to-date information see:\n")
                Link("https://www.hooktheory.com/trends")
                reaper.ImGui_Separator(ctx)
                reaper.ImGui_Dummy(ctx, 4, 10)
                r.ImGui_PushFont(ctx,font)
                for itt = 1, 12, 1 do
                    if string.len(musictheory.major_trend_table[itt][1]) == 1 then
                        chordlabler = musictheory.major_trend_table[itt][1] .. " "
                    else
                        chordlabler = musictheory.major_trend_table[itt][1]
                    end
                    reaper.ImGui_PushStyleColor(ctx,r.ImGui_Col_Text(),0xECEFF4FF)
                    if chosentheorychord == itt then
                        if reaper.ImGui_RadioButton(ctx, chordlabler, true) then
                            chosentheorychord = itt
                        end
                    else
                        if reaper.ImGui_RadioButton(ctx, chordlabler, false) then
                            chosentheorychord = itt
                        end
                    end
                    r.ImGui_PopStyleColor(ctx)

                    reaper.ImGui_SameLine(ctx)
                    the_root_colors = musictheory.root_colors[musictheory.major_trend_table[itt][4]]
                    thecolor =
                        reaper.ImGui_ColorConvertDouble4ToU32(
                        the_root_colors[1] * (1.0 / 255.0),
                        the_root_colors[2] * (1.0 / 255.0),
                        the_root_colors[3] * (1.0 / 255.0),
                        1
                    )

                    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_PlotHistogram(), thecolor)
                    reaper.ImGui_ProgressBar(
                        ctx,
                        musictheory.major_trend_table[itt][2] / 50,
                        500,
                        20,
                        musictheory.major_trend_table[itt][2] .. "% of chords"
                    )
                    reaper.ImGui_PopStyleColor(ctx, 1)
                end
                reaper.ImGui_Dummy(ctx, 4, 10)
                reaper.ImGui_Separator(ctx)
                reaper.ImGui_Dummy(ctx, 4, 10)
                r.ImGui_TextColored(ctx,0xECEFF4FF,musictheory.major_trend_table[chosentheorychord][1] .. " Moves to...")
                next_chords = musictheory.major_trend_table[chosentheorychord][3]
                for i1, v1 in pairs(next_chords) do
                    if string.len(v1[1]) == 1 then
                        followchordlable = v1[1] .. "  "
                    elseif string.len(v1[1]) == 2 then
                        followchordlable = v1[1] .. " "
                    else
                        followchordlable = v1[1] .. ""
                    end
                    if i1 > 6 then
                        reaper.ImGui_SameLine(ctx)

                        reaper.ImGui_Text(ctx, "   ")
                        reaper.ImGui_SameLine(ctx)
                        r.ImGui_TextColored(ctx,0xECEFF4FF,v1[1])
                        reaper.ImGui_SameLine(ctx)
                        --reaper.ImGui_ProgressBar(ctx, musictheory.major_trend_table[itt][2] / 50, 500, 20, musictheory
                        rooty = string.gsub(v1[1], "m", "")

                        the_root_colors = musictheory.root_colors[rooty]
                        thecolor =
                            reaper.ImGui_ColorConvertDouble4ToU32(
                            the_root_colors[1] * (1.0 / 255.0),
                            the_root_colors[2] * (1.0 / 255.0),
                            the_root_colors[3] * (1.0 / 255.0),
                            1
                        )
                        N2N_Lifecycle.push_musical_button(ctx,thecolor)
                        r.ImGui_Button(ctx, v1[2] .. "% of the time", v1[2] * 10, nil)
                        r.ImGui_PopStyleColor(ctx, 4)
                    else
                        r.ImGui_TextColored(ctx,0xECEFF4FF,followchordlable)
                        reaper.ImGui_SameLine(ctx)
                        --reaper.ImGui_ProgressBar(ctx, musictheory.major_trend_table[itt][2] / 50, 500, 20, musictheory
                        rooty = string.gsub(v1[1], "m", "")

                        the_root_colors = musictheory.root_colors[rooty]
                        thecolor =
                            reaper.ImGui_ColorConvertDouble4ToU32(
                            the_root_colors[1] * (1.0 / 255.0),
                            the_root_colors[2] * (1.0 / 255.0),
                            the_root_colors[3] * (1.0 / 255.0),
                            1
                        )
                        N2N_Lifecycle.push_musical_button(ctx,thecolor)
                        r.ImGui_Button(ctx, v1[2] .. "% of the time", v1[2] * 10, nil)
                        r.ImGui_PopStyleColor(ctx, 4)
                    end
                end
                r.ImGui_PopFont(ctx)
                else
                r.ImGui_TextColored(ctx,0xECEFF4FF,"Classic Chord Progressions")
                Link("https://www.hooktheory.com/theorytab/common-chord-progressions")
                r.ImGui_PushFont(ctx,font)

                reaper.ImGui_Separator(ctx)

                for i, v in pairs(musictheory.chains_table) do
                    reaper.ImGui_Separator(ctx)
                    r.ImGui_TextColored(ctx,0xECEFF4FF,"       #" .. i .. ") " .. v[1])

                    thecolor = reaper.ImGui_ColorConvertDouble4ToU32(.95, .95, .95, 1)
                    N2N_Lifecycle.push_musical_button(ctx,thecolor)
                    if i < 10 then
                        if r.ImGui_Button(ctx, "Add #" .. i .. "  -->", nil) then
                            insert_number_text("\n" .. v[2] .. "\n")
                        end
                    else
                        if r.ImGui_Button(ctx, "Add #" .. i .. " -->", nil) then
                            insert_number_text("\n" .. v[2] .. "\n")
                        end
                    end

                    r.ImGui_PopStyleColor(ctx, 4)

                    for ji, kv in pairs(v[3]) do
                        reaper.ImGui_SameLine(ctx)

                        the_root_colors = musictheory.root_colors[kv[3]]
                        thecolor =
                            reaper.ImGui_ColorConvertDouble4ToU32(
                            the_root_colors[1] * (1.0 / 255.0),
                            the_root_colors[2] * (1.0 / 255.0),
                            the_root_colors[3] * (1.0 / 255.0),
                            1
                        )
                        N2N_Lifecycle.push_musical_button(ctx,thecolor)
                        r.ImGui_Button(ctx, kv[2], 44)
                        r.ImGui_PopStyleColor(ctx, 4)
                    end
                end
                r.ImGui_PopFont(ctx)
                end
            end
            r.ImGui_EndChild(ctx)
            end
        end

        if feedback_tab_mode==8 then
            help_content_height=N2N_Lifecycle.panelHeight()
        end
        if feedback_tab_mode == 8 and help_tab_mode == 1 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helpsample",
                help.Sample_song,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end
        if feedback_tab_mode == 8 and help_tab_mode == 2 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helptemplate",
                help.Template,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end
        if feedback_tab_mode == 8 and help_tab_mode == 3 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helpcode",
                help.Code_help,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end
        if feedback_tab_mode == 8 and help_tab_mode == 4 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helpsection",
                help.Section_help,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end
        if feedback_tab_mode == 8 and help_tab_mode == 5 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helpchord",
                help.Chord_help,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end
        if feedback_tab_mode == 8 and help_tab_mode == 6 then
            N2N_Lifecycle.mono_input(
                ctx,
                "##helpsrhythm",
                help.Rhythm_help,
                N2N_Lifecycle.panelWidth(592),
                help_content_height,
                r.ImGui_InputTextFlags_ReadOnly()
            )
        end

        if feedback_tab_mode == 10 then
            reaper.ImGui_Dummy(ctx, 0, 5)
            local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            reaper.ImGui_Text(ctx, "N2N Groove Editor (32nd Note Offsets)")
            reaper.ImGui_PopStyleColor(ctx)
            reaper.ImGui_Separator(ctx)

            -- TOOLBAR
            if r.ImGui_Button(ctx, "Interpolate Anchors") then
                Groove_Interpolate()
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Reset") then
                for i = 1, 32 do
                    groove_data[i] = 0.0
                end
                Export_Groove_To_GMEM()
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Load Preset") then
                Load_Groove()
                Export_Groove_To_GMEM()
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx, "Save Preset") then
                Save_Groove()
            end

            r.ImGui_Separator(ctx)

            -- =========================================================
            -- LAYOUT CONFIGURATION
            -- =========================================================
            local col_w_1 = 163 -- Width for Beat 1 (Has Labels)
            local col_w_rest = 135 -- Width for Beats 2,3,4 (No Labels)
            local gap_tight = 5 -- Gap between Checkbox and Slider for Beats 2-4
            -- =========================================================

            for beat = 0, 3 do
                if beat > 0 then
                    r.ImGui_SameLine(ctx)
                end

                -- 1. Determine Background Color (Alternating Grays)
                local bg_col
                if beat % 2 == 0 then
                    bg_col = 0xDEDEDEFF -- Light Gray (Even)
                else
                    bg_col = 0xC4C4C4FF -- Mid Gray (Odd)
                end

                r.ImGui_PushStyleColor(ctx, r.ImGui_Col_ChildBg(), bg_col)

                -- 2. Determine Column Width
                local current_width = (beat == 0) and col_w_1 or col_w_rest

                -- 3. Create Column (Child)
                if r.ImGui_BeginChild(ctx, "beat_col_" .. beat, current_width, 220, false) then
                    -- HEADER: Black Text
                    r.ImGui_TextColored(ctx, 0x000000FF, "BEAT " .. (beat + 1))
                    r.ImGui_Separator(ctx)

                    for step = 1, 8 do
                        local i = (beat * 8) + step
                        r.ImGui_PushID(ctx, i)

                        -- A. Anchor Checkbox
                        local rv, check = r.ImGui_Checkbox(ctx, "##anc", groove_anchors[i])
                        if rv then
                            groove_anchors[i] = check
                        end

                        -- B. Label Logic
                        if beat == 0 then
                            -- BEAT 1: Show Label
                            r.ImGui_SameLine(ctx)
                            r.ImGui_TextColored(ctx, 0x000000FF, string.format("%02d", i))
                            r.ImGui_SameLine(ctx) -- Standard Spacing
                        else
                            -- BEATS 2,3,4: No Label, Tight Spacing
                            r.ImGui_SameLine(ctx, nil, gap_tight)
                        end

                        -- C. Slider Colors
                        -- Early (< 0) = GREEN | Late (> 0) = RED
                        if groove_data[i] > 0.01 then
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_SliderGrab(), 0xFF4444FF) -- Red (Late)
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_FrameBg(), 0x55222255)
                        elseif groove_data[i] < -0.01 then
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_SliderGrab(), 0x44FF44FF) -- Green (Early)
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_FrameBg(), 0x22552255)
                        else
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_SliderGrab(), 0xAAAAAAFF) -- Grey
                            r.ImGui_PushStyleColor(ctx, r.ImGui_Col_FrameBg(), 0x55555555)
                        end

                        r.ImGui_SetNextItemWidth(ctx, 92)

                        -- D. Lock Index 1 (Bar Start)
                        if i == 1 then
                            groove_data[i] = 0.0 -- Force to 0
                            r.ImGui_BeginDisabled(ctx) -- Disable Input
                        end

                        local changed, val = r.ImGui_SliderDouble(ctx, "##v", groove_data[i], -1.0, 1.0, "%.3f")
                        if changed then
                            groove_data[i] = val
                            Export_Groove_To_GMEM()
                        end

                        if i == 1 then
                            r.ImGui_EndDisabled(ctx) -- Re-enable
                        end

                        r.ImGui_PopStyleColor(ctx, 2)
                        r.ImGui_PopID(ctx)
                    end
                    r.ImGui_EndChild(ctx)
                end

                r.ImGui_PopStyleColor(ctx) -- Pop ChildBg
            end

            r.ImGui_Separator(ctx)
            local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
            reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), white_color)
            r.ImGui_Text(ctx, "Left (Green) = Early | Right (Red) = Late | CTRL+Click to type value.")
            reaper.ImGui_PopStyleColor(ctx)
        end

        reaper.ImGui_EndGroup(ctx) -- THIS CLOSES THE RIGHT PANEL
        end -- History uses the full editor width

        -- ==============================================================
        -- FULL WIDTH ACTION BUTTONS & MINI TRANSPORT
        -- ==============================================================
        reaper.ImGui_Dummy(ctx, 0, 10)

        local draw_list = reaper.ImGui_GetWindowDrawList(ctx)
        local black_color = reaper.ImGui_ColorConvertDouble4ToU32(0, 0, 0, 1)
        local white_color = reaper.ImGui_ColorConvertDouble4ToU32(1, 1, 1, 1)
        local floating_label_y_offset = -12
        local btn_height = 22
        local mini_btn_h = 14
        local nav_btn_w = 26

        -- Helper function to draw F-Key text without triggering layout bugs
        local function DrawFloatingLabel(text, x, y, width, color)
            reaper.ImGui_PushFont(ctx, fontsmall)
            local text_w = reaper.ImGui_CalcTextSize(ctx, text)
            reaper.ImGui_PopFont(ctx)
            reaper.ImGui_DrawList_AddTextEx(
                draw_list,
                fontsmall,
                font_small_size,
                x + (width - text_w) / 2,
                y + floating_label_y_offset,
                color or white_color,
                text
            )
        end

        -- ROW 1: TRANSPORT CONTROLS
        reaper.ImGui_BeginGroup(ctx)

        local cx, cy = reaper.ImGui_GetCursorScreenPos(ctx)
        local btn1_w = 120
        DrawFloatingLabel("F7", cx, cy, btn1_w)
        if r.ImGui_Button(ctx, "Setup & Render", btn1_w, btn_height) then
            Action_SetupAndRender()
        end
        r.ImGui_SameLine(ctx)

        cx, cy = reaper.ImGui_GetCursorScreenPos(ctx)
        local btn2_w = 60
        DrawFloatingLabel("F8", cx, cy, btn2_w)
        History.updateButton(btn2_w,btn_height)
        r.ImGui_SameLine(ctx,0,18)

        local function DrawTransportIcon(dl,i,x,y,color)
          local function ln(a,b,c,d,w)
            r.ImGui_DrawList_AddLine(dl,x+a,y+b,x+c,y+d,color,w or 1.6)
          end
          local function rect(a,b,c,d)
            r.ImGui_DrawList_AddRectFilled(dl,x+a,y+b,x+c,y+d,color,0.7)
          end
          local function tri(a,b,c,d,e,f)
            r.ImGui_DrawList_AddTriangleFilled(dl,x+a,y+b,x+c,y+d,x+e,y+f,color)
          end
          if i==1 then
            -- Panic / all notes off.
            ln(0,-6,0,1,2);r.ImGui_DrawList_AddCircleFilled(dl,x,y+5,1.3,color)
          elseif i==2 then
            r.ImGui_DrawList_AddCircleFilled(dl,x,y,5.5,color)
          elseif i==3 then
            tri(-4,-6,-4,6,6,0)
          elseif i==4 then
            rect(-5,-5,5,5)
          elseif i==5 then
            rect(-5,-6,-1,6);rect(1,-6,5,6)
          elseif i==6 then
            -- Two arrows in a compact repeat loop.
            ln(-6,0,-6,-4);ln(-6,-4,4,-4)
            ln(1,-7,4,-4);ln(1,-1,4,-4)
            ln(6,0,6,4);ln(6,4,-4,4)
            ln(-1,1,-4,4);ln(-1,7,-4,4)
          elseif i==7 then
            rect(-7,-6,-5,6);tri(4,-6,4,6,-4,0)
          elseif i==8 then
            ln(5,0,-5,0);ln(-5,0,0,-5);ln(-5,0,0,5)
          elseif i==9 then
            ln(-5,0,5,0);ln(5,0,0,-5);ln(5,0,0,5)
          elseif i==10 then
            rect(5,-6,7,6);tri(-4,-6,-4,6,4,0)
          end
        end

        local repeat_on = reaper.GetSetRepeat(-1) == 1
        local state = reaper.GetPlayState()
        local recording = (state & 4) ~= 0
        local paused = (state & 2) ~= 0
        local playing = (state & 1) ~= 0 and not paused
        local items = {
            {"!",40345},
            {"F9",1013},
            {"F10",1007},
            {"F11",1016},
            {"F12",1008},
            {"",nil},
            {"Home",40042},
            {"Pg ↓",40172},
            {"Pg ↑",40173},
            {"End",40043},
        }
        for i,v in ipairs(items) do
            if i>1 then r.ImGui_SameLine(ctx,0,(i==2 or i==7) and 6 or 3) end
            local x,y = reaper.ImGui_GetCursorScreenPos(ctx)
            local active = (i==2 and recording) or (i==3 and playing) or (i==5 and paused) or (i==6 and repeat_on)
            local accent = i==2 and 0xCF7777FF or i==3 and 0x9DC6A7FF or 0xD3B86DFF
            local icon_color = active and accent or (i==2 and 0xBA8585FF or 0xCCCCCCFF)
            if v[1]~="" then DrawFloatingLabel(v[1],x,y,nav_btn_w,0xE0E0E0FF) end
            local click = reaper.ImGui_InvisibleButton(ctx,"##n2ntransport"..i,nav_btn_w,btn_height)
            local hover = reaper.ImGui_IsItemHovered(ctx)
            local pressed = reaper.ImGui_IsItemActive(ctx)
            local bg = pressed and 0x4A4A4AFF or hover and 0x393939FF or active and 0x333333FF or 0x252525FF
            reaper.ImGui_DrawList_AddRectFilled(draw_list,x,y,x+nav_btn_w,y+btn_height,bg,4)
            reaper.ImGui_DrawList_AddRect(draw_list,x,y,x+nav_btn_w,y+btn_height,active and accent or 0x515151FF,4,0,1)
            DrawTransportIcon(draw_list,i,x+nav_btn_w/2,y+btn_height/2,icon_color)
            if click then
                if i==6 then reaper.GetSetRepeat(repeat_on and 0 or 1)
                elseif i==1 then N2N_MIDI_Panic(false)
                else
                    reaper.Main_OnCommand(v[2],0)
                    if i==4 then N2N_MIDI_Panic(true) end
                end
            end
        end

        r.ImGui_SameLine(ctx,0,10)
        if not recording then r.ImGui_BeginDisabled(ctx) end
        N2N_Lifecycle.takeButton(true,recording,btn_height)
        r.ImGui_SameLine(ctx,0,4)
        N2N_Lifecycle.takeButton(false,recording,btn_height)
        if not recording then r.ImGui_EndDisabled(ctx) end
        reaper.ImGui_EndGroup(ctx) -- Close Row 1

        reaper.ImGui_Dummy(ctx, 0, 2) -- Natural Layout Spacing

        -- ROW 2: SCROLLING SECTIONS (Spans remaining window width)
        -- 4. SCROLLING SECTION BUTTONS
                if reaper.ImGui_BeginChild(ctx, "TransportSections", 0, 42, false, reaper.ImGui_WindowFlags_HorizontalScrollbar()) then
                -- Pass the active chord charting text so it can detect missing ones!

                local chord_content = chord_charting_area
                if charting_tab_mode == 7 then chord_content = chord_charting_area_letters end
            
                -- SMART CACHING: Only re-parse the text if the user actually typed something!
                if header_area ~= cached_header_area or chord_content ~= cached_chord_content then
                    cached_header_area = header_area
                    cached_chord_content = chord_content
                    cached_transport_sections = Get_Transport_Sections(header_area, chord_content)
                end
            
                local sections = cached_transport_sections
                local active_region_index
                if (reaper.GetPlayState() & 5) ~= 0 then
                    local play_pos = reaper.GetPlayPosition()
                    local region_index, mi = 0, 0
                    while true do
                        local ok, is_region, a, b = config.regions.enum(0, mi)
                        if ok == 0 then break end
                        if is_region then
                            region_index = region_index + 1
                            if play_pos >= a and play_pos < b then active_region_index = region_index; break end
                        end
                        mi = mi + 1
                    end
                end
                
                for i, sec in ipairs(sections) do
                    if i > 1 then reaper.ImGui_SameLine(ctx) end
                    reaper.ImGui_BeginGroup(ctx)
                    
                    if sec.is_missing then
                        reaper.ImGui_PushStyleVar(ctx, reaper.ImGui_StyleVar_Alpha(), 0.3)
                        reaper.ImGui_BeginDisabled(ctx)
                    end
                    
                    reaper.ImGui_SetCursorPosY(ctx, 2)
                    N2N_Lifecycle.push_musical_button(ctx,0xAAAAAAFF)
                    reaper.ImGui_PushStyleVar(ctx, reaper.ImGui_StyleVar_FramePadding(), 0, 0)
                    reaper.ImGui_PushFont(ctx, fontsmall)
                    
                    if reaper.ImGui_Button(ctx, "-2##"..i, 16, mini_btn_h) then Jump_To_Region_Index(sec.region_idx, sec.raw_text, -2) end
                    reaper.ImGui_SameLine(ctx, nil, 2)
                    reaper.ImGui_SetCursorPosY(ctx, 2)
                    if reaper.ImGui_Button(ctx, "-1##"..i, 16, mini_btn_h) then Jump_To_Region_Index(sec.region_idx, sec.raw_text, -1) end
                    
                    reaper.ImGui_PopFont(ctx)
                    reaper.ImGui_PopStyleVar(ctx, 1)
                    reaper.ImGui_PopStyleColor(ctx, 4)
                    
                    reaper.ImGui_SetCursorPosY(ctx, 18)
                    
                    N2N_Lifecycle.push_musical_button(ctx,reaper.ImGui_ColorConvertDouble4ToU32(sec.r, sec.g, sec.b, 1.0))
                    
                    local tw, th = reaper.ImGui_CalcTextSize(ctx, sec.raw_text)
                    local btn_w = math.max(34, tw + 16)
                    
                    local cx, cy = reaper.ImGui_GetCursorScreenPos(ctx)
                    
                    if reaper.ImGui_Button(ctx, sec.raw_text.." ##m"..i, btn_w, btn_height) then
                        Jump_To_Region_Index(sec.region_idx, sec.raw_text, 0)
                    end
                    
                    reaper.ImGui_PopStyleColor(ctx, 4)
                    
                    if not sec.is_missing and active_region_index == sec.region_idx then
                        reaper.ImGui_DrawList_AddRect(draw_list,cx+1,cy+1,cx+btn_w-1,cy+btn_height-1,0xFFFF4055,3,0,5)
                        reaper.ImGui_DrawList_AddRect(draw_list,cx+1,cy+1,cx+btn_w-1,cy+btn_height-1,0xFFFF40AA,3,0,2.5)
                        reaper.ImGui_DrawList_AddRect(draw_list,cx+1,cy+1,cx+btn_w-1,cy+btn_height-1,0xFFFFA0FF,3,0,1)
                    end
                    if sec.is_missing then
                        reaper.ImGui_EndDisabled(ctx)
                        reaper.ImGui_PopStyleVar(ctx, 1)
                        
                        -- Draw the big Red X and "Missing" overlay
                        local red = reaper.ImGui_ColorConvertDouble4ToU32(1.0, 0.0, 0.0, 1.0)
                        reaper.ImGui_DrawList_AddLine(draw_list, cx, cy, cx + btn_w, cy + btn_height, red, 2.0)
                        reaper.ImGui_DrawList_AddLine(draw_list, cx + btn_w, cy, cx, cy + btn_height, red, 2.0)
                        
                        reaper.ImGui_PushFont(ctx, fontsmall)
                        local msg = "Missing"
                        local msg_w = reaper.ImGui_CalcTextSize(ctx, msg)
                        reaper.ImGui_DrawList_AddTextEx(draw_list, fontsmall, font_small_size, cx + (btn_w - msg_w)/2, cy + btn_height + 2, red, msg)
                        reaper.ImGui_PopFont(ctx)
                    end
                    
                    reaper.ImGui_EndGroup(ctx)
                end
            end
            reaper.ImGui_EndChild(ctx)
        
        -- Add this line to draw the Setup Modal if it has been triggered!
        Draw_Track_Builder_Modal()
        if not is_track_builder_open and gmem_export.DrawDrumInstrumentFallback then
            gmem_export.DrawDrumInstrumentFallback(ctx)
        end

        History.patternDialog()
        config.trackReview.draw(ctx,config,N2N_Lifecycle,render_co~=nil or modal_on or is_track_builder_open
            or History.offer or History.patternReview or gmem_export.BackupRunning or N2N_Lifecycle.last_fallback)
        N2N_Lifecycle.editBusy=r.ImGui_IsAnyItemActive(ctx)
        r.ImGui_End(ctx) -- Close the Main Window
    end -- THIS ENDS 'if visible then'
    if N2N_Lifecycle.draft then N2N_Lifecycle.draft.finish() end

    Pop_N2N_Styles(ctx)
    r.ImGui_PopFont(ctx)
    if open then
        r.defer(IM_GUI_Loop)
    elseif N2N_Lifecycle.managed then
        N2N_Lifecycle.hide_gui()
        r.defer(IM_GUI_Loop)
    else
        reaper.DeleteExtState("N2N_EDITOR_WINDOWS","numbers2notes:heartbeat",false)
        reaper.DeleteExtState("N2N_EDITOR_WINDOWS","numbers2notes:focus",false)
        ctx = nil
        Autosave()
        History.writeChart("draft")
    end
end
--  ________________________________________________________      ADDITIONAL VARIABLES
G_split = 0
G_error_log = "START ERROR LOG - " .. string.char(10)
G_time_signature_top = 4
G_ticks_per_measure = 960
G_track_list = nil
G_track_table = nil
G_region_table = {}
G_modal_on = false
onemotionoutput = ""
inparenthetical = false

chord_table = {}
pushy_chord_table = {}
temp_chord_table = {}
updated_chord_table = {}

chord_splitsection_count = 0
temp_chord_splitsection_count = 0
updated_chord_splitsection_count = 0

--  VARIABLES AND LOOKUP TABLES
j = 0
k = 0
moment = ""
measure = ""
keyshift = 0
foundnum = 0
last_v = 0
rootshift = 0
splitbar = false
chord_type = ""
measurelist = {}

unstarted = true

current_key = ""

inprogress = false

current_chorded_root = "C"
running_ppqpos_total = 0
measuremultiplelist = {}

last_char_is_o_bracket = false

-- ________________________________________________________ ADDITIONAL FUNCTIONS________________________________

-- ____________________________________________  SET THE SIMULATED USER INPUT DATA  ____________________

function Set_The_Current_Simulated_Userinput_Data(datachunk)
    datachunk = datachunk .. " "
    return datachunk
end

-- ==============================================================================
-- TRACK COMPILER & GENERATOR
-- ==============================================================================

-- Removed "local" so the UI Loop can see these globally!
FOUND_TRACKS = {}
G_RENDER_TARGETS = {}
G_BUILD_REGIONS = false
G_DRUM_CUE_MODE = false
G_ARP_CUE_MODE = false
G_MISSING_PLUGINS = {}
G_SOURCE_INDICES = {}
final_ppqpos_total = 0 -- Add this so place_special doesn't crash!

function Set_Back2Key_Transpositions(changes)
    local r=reaper
    local points={{0,((musictheory.key_table[real_song_key] or 0)+5)%12}}
    for _,v in ipairs(changes) do
        local value=(v[2]+5)%12
        if points[#points][1]==v[1] then points[#points][2]=value
        elseif points[#points][2]~=value then points[#points+1]={v[1],value} end
    end
    for _,row in ipairs(G_DYNAMIC_TABLE) do
        local t=row.track_ptr
        if t and row.mode_id>0 and config.backToKeyTypes[row.type_id] then
            local fx=-1
            for i=0,r.TrackFX_GetCount(t)-1 do
                local _,name=r.TrackFX_GetFXName(t,i,"")
                if name:find("Back2Key_N2N",1,true) then fx=i;break end
            end
            if fx<0 and G_render_mode==0 then
                local synth=r.TrackFX_GetInstrument(t)
                if synth>=0 then fx=r.TrackFX_AddByName(t,"JS: Back2Key_N2N.jsfx",false,-1000-synth) end
            end
            if fx>=0 then
                if G_render_mode==0 then
                    local ok=pcall(config.writeStepKeys,t,fx,points,0,"Back2Key")
                    if not ok then render_feedback=render_feedback..row[1].." • Check Back2Key automation.\n" end
                end
                r.TrackFX_SetEnabled(t,fx,G_render_mode==0)
            elseif G_render_mode==0 then render_feedback=render_feedback..row[1].." • Missing Back2Key before instrument.\n" end
        end
    end
end

local function DeepCopy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == "table" then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[DeepCopy(orig_key)] = DeepCopy(orig_value)
        end
        setmetatable(copy, DeepCopy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end

function Compile_Dynamic_Track_Table(recipe)
    local dynamic_table = {}
    G_SOURCE_INDICES = {}
    local name_counts = {}
    local song=set_the_key(header_area or "")
    local current_idx = 1

    local function AddTrack(template, tr_data, type_id, mode_id)
        local t = DeepCopy(template)

        -- Lock the IDs into the track data so the Builder knows what it is!
        t.type_id = type_id
        t.mode_id = mode_id
        if mode_id>0 then t.recipe_row=tr_data end
        t.manual_cue = mode_id > 0 and tr_data and tr_data.manual_cue == true

        -- SPACER LOGIC (Source vs Receiver)
        if tr_data and tr_data.Tr_divider_before then
            -- Does this track type have a Source Track (Mode 0)?
            if config.track_table[type_id] and config.track_table[type_id][0] then
                -- Yes: Only put the spacer on the Source (0), not the receivers (1, 2, 3...)
                if mode_id == 0 then
                    t.Tr_divider_before = true
                end
            else
                -- No Source track (e.g. Drums, FX): Just put the spacer on it directly
                t.Tr_divider_before = true
            end
        end

        -- APPLY COMMON FX (ONLY TO RECEIVERS, NEVER TO MODE 0 SOURCE TRACKS)
        if tr_data and tr_data.addchain and advanced_user_setup.commonchain then
            if mode_id > 0 then
                for _, common_fx in ipairs(advanced_user_setup.commonchain) do
                    table.insert(t[5], DeepCopy(common_fx))
                end
            end
        end

        local choice = tr_data and (tr_data.vsti_choice or tr_data.vst_choice)
        local base_name = config.trackLabel(t,type_id,mode_id,choice,song)
        if type_id==30 then
            local role=config.returnRole(choice and choice.selection_label)
            t.initial_send_level=role=="Delay" and 0 or 10 ^ (-12.0 / 20)
        end

        name_counts[base_name] = (name_counts[base_name] or 0) + 1
        local instance_num = name_counts[base_name]

        if base_name:find("##") then
            t[1] = base_name:gsub("##", tostring(instance_num))
        else
            if instance_num > 1 then
                t[1] = base_name .. " " .. instance_num
            else
                t[1] = base_name
            end
        end

        dynamic_table[current_idx] = t
        current_idx = current_idx + 1
        return current_idx - 1
    end

    for _, tr in config.directHarmony.order(recipe) do
        if tr.active and config.directHarmony.text(tr) and tr.type ~= 32 and tr.type ~= 33 and config.track_table[tr.type] then
            -- =========================================================
            -- ROUTING CONSOLIDATION: Force Types 16 & 20 to use 17's Source
            -- =========================================================
            local source_type = tr.type
            if source_type == 16 or source_type == 20 then
                source_type = 17
            end

            -- A. Build Source Track (Mode 0)
            if config.track_table[source_type] and config.track_table[source_type][0] then
                if not G_SOURCE_INDICES[source_type] then
                    -- Pass 'tr' so the Source track inherits the divider!
                    G_SOURCE_INDICES[source_type] = AddTrack(config.track_table[source_type][0], tr, source_type, 0)
                end
            end

            -- Convert mode string to numeric index
            local mode_key = 1
            if tr.mode then
                for idx, m_name in ipairs(config.mode_options) do
                    if m_name == tr.mode then
                        mode_key = idx
                        break
                    end
                end
            elseif tr.audio_choice and config.audiochoice then
                -- Map the Audio dropdown selection to indices 1-8
                for idx, a_choice in ipairs(config.audiochoice) do
                    if a_choice.selection_label == tr.audio_choice.selection_label then
                        mode_key = idx
                        break
                    end
                end
            end

            -- B. Build Target Track
            if config.track_table[tr.type][mode_key] then
                local target_idx = AddTrack(config.track_table[tr.type][mode_key], tr, tr.type, mode_key)
                local t_data = dynamic_table[target_idx]
                local active_choice = tr.vsti_choice or tr.vst_choice or tr.audio_choice

                if tr.type~=31 and tr.vsti_choice then
                    t_data.synth_choice=tr.vsti_choice
                    t_data.patch_recipe=tr
                end
                if tr.type~=31 and tr.vsti_choice and tr.vsti_choice.patch_raw~=nil then
                    t_data.factory_patch=tr.vsti_choice.patch_raw
                    t_data.factory_family=gmem_export.SynthPatchFamily(tr.vsti_choice.search)
                    t_data.patch_recipe=tr
                end
                local chosen_drum_preset = tr.preset_choice and tr.preset_choice.preset or nil
                if tr.type == 31 then
                    t_data.drum_preset = chosen_drum_preset
                    t_data.drum_map = tr.preset_choice and tr.preset_choice.map or nil
                    if active_choice and gmem_export.BestDrumInstrument then
                        local best = gmem_export.BestDrumInstrument(active_choice.search)
                        if best then
                            local choice = {};for k,v in pairs(active_choice) do choice[k]=v end
                            choice.search=best;active_choice=choice
                        end
                    end
                end

                for _, fx_info in ipairs(t_data[5]) do
                    if fx_info[1] == "REPLACEFX" and active_choice then
                        fx_info[1] = active_choice.search or ""
                        fx_info[4] = active_choice.pluginsources or 0
                        if tr.type~=31 and tr.vsti_choice then fx_info[3]=active_choice.preset end
                    end

                    if fx_info[3] == "REPLACEPRESET" and active_choice then
                        fx_info[3] = active_choice.preset or nil
                    end
                end

                if tr.type == 31 then
                    for _, fx_info in ipairs(t_data[5]) do
                        if fx_info[1] and fx_info[1]:find("N2N Drum Arranger",1,true) then
                            fx_info[3] = chosen_drum_preset
                        elseif active_choice and fx_info[1] == (active_choice.search or "") then
                            -- The native kit is selected from the arranger's actual map after loading.
                            fx_info[3] = nil
                        end
                    end
                end

                local clean_fx = {}
                for _, fx_info in ipairs(t_data[5]) do
                    if fx_info[1] ~= "" and fx_info[1] ~= "Select Other..." then
                        table.insert(clean_fx, fx_info)
                    end
                end
                t_data[5] = clean_fx

                -- Link the receiver track to the consolidated Master MIDI Source
                if G_SOURCE_INDICES[source_type] then
                    local src_idx = G_SOURCE_INDICES[source_type]
                    table.insert(dynamic_table[src_idx][6], target_idx)
                end
            end
        end
    end
    return dynamic_table
end

function Track_Needs_Cue_Child(tr)
    if not tr or not tr[5] then
        return false
    end

    for _, fx_info in ipairs(tr[5]) do
        local fx_name = fx_info[1]
        if fx_name and (fx_name:find("N2N Drum Arranger") or fx_name:find("N2N Rhythm") or fx_name:find("N2N Arp") or fx_name:find("N2N Step")) then
            return true
        end
    end

    return false
end

function Brighten_RGB_10(rgb)
    local function clamp(v)
        if v < 0 then
            return 0
        end
        if v > 255 then
            return 255
        end
        return math.floor(v + 0.5)
    end

    return {
        clamp(rgb[1] * 1.10),
        clamp(rgb[2] * 1.10),
        clamp(rgb[3] * 1.10)
    }
end

function Find_Cue_Child_By_Unique_ID(unique_id,parent)
    local track_count = reaper.CountTracks(0)
    for i = 0, track_count - 1 do
        local tr = reaper.GetTrack(0, i)
        local retval, ext_val = reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:N2N:CUECHILD_FOR", "", false)
        if retval and ext_val == unique_id and reaper.GetParentTrack(tr)==parent then
            return tr
        end
    end
    return nil
end

function Ensure_Cue_Child_Track(parent_track, tr, unique_id)
    local cue_track = Find_Cue_Child_By_Unique_ID(unique_id,parent_track)

    if not cue_track then
        local parent_idx = reaper.CSurf_TrackToID(parent_track, false) - 1
        reaper.InsertTrackAtIndex(parent_idx + 1, true)
        cue_track = reaper.GetTrack(0, parent_idx + 1)

        reaper.GetSetMediaTrackInfo_String(cue_track, "P_NAME", "Your Cues", true)
        reaper.GetSetMediaTrackInfo_String(cue_track, "P_EXT:N2N:CUECHILD_FOR", unique_id, true)
        reaper.GetSetMediaTrackInfo_String(cue_track, "P_EXT:N2N:IS_CUECHILD", "1", true)
    end

    local color = reaper.GetTrackColor(parent_track)
    local bright = Brighten_RGB_10(color ~= 0 and {reaper.ColorFromNative(color)} or tr[8])
    local cue_color = reaper.ColorToNative(bright[1], bright[2], bright[3]) | 0x1000000
    reaper.SetTrackColor(cue_track, cue_color)

    -- minimal TCP height
    reaper.SetMediaTrackInfo_Value(cue_track, "B_HEIGHTLOCK", 1)
    reaper.SetMediaTrackInfo_Value(cue_track, "I_HEIGHTOVERRIDE", 24)

    -- keep visible in TCP, hide in mixer
    reaper.SetMediaTrackInfo_Value(cue_track, "B_SHOWINTCP", 1)
    reaper.SetMediaTrackInfo_Value(cue_track, "B_SHOWINMIXER", 0)

    return cue_track
end

function Scan_Existing_Tracks()
    FOUND_TRACKS = {}
    local track_count = reaper.CountTracks(0)
    for i = 0, track_count - 1 do
        local track = reaper.GetTrack(0, i)
        -- Reaper reads the invisible metadata string (e.g. "16_6")
        local retval, ext_val = reaper.GetSetMediaTrackInfo_String(track, "P_EXT:N2N:ID", "", false)
        if retval and ext_val ~= "" then
            if not FOUND_TRACKS[ext_val] then
                FOUND_TRACKS[ext_val] = {}
            end
            table.insert(FOUND_TRACKS[ext_val], track)
        end
    end
end

function Make_Monster_Drums_32_Chan()
    for _, row in ipairs(G_DYNAMIC_TABLE) do
        if row.is_new and row.type_id == 31 then
            local track = row.track_ptr
            for fx=0,reaper.TrackFX_GetCount(track)-1 do
                local ok,name=reaper.TrackFX_GetFXName(track,fx,"")
                if ok and name:lower():find("monster drums",1,true) then
                    if reaper.GetMediaTrackInfo_Value(track,"I_NCHAN") < 32 then
                        reaper.SetMediaTrackInfo_Value(track,"I_NCHAN",32)
                    end
                    break
                end
            end
        end
    end
end

local function Safe_Add_FX(track, fx_search_name, preset_name, source_id)
    if not fx_search_name or fx_search_name == "" then
        return
    end
    local fx_idx = reaper.TrackFX_AddByName(track, fx_search_name, false, -1)
    if fx_idx >= 0 then
        local loaded = true
        if preset_name and preset_name ~= "" then
            local why
            loaded,why = config.snapshots.apply(track,fx_idx,fx_search_name,preset_name,true)
            if not loaded and (fx_search_name=="CLAP: Surge XT" or fx_search_name=="VST3i: Vital") then
                render_feedback=(render_feedback or "")..preset_name.." skipped. "..why.."\n"
            end
        end
        return fx_idx,loaded
    else
        table.insert(G_MISSING_PLUGINS, {name = fx_search_name, source = source_id or 0})
        return -1,false
    end
end

-- Only use a complete Arranger preset on a newly inserted FX. Loading it
-- on an existing track could overwrite the user's pattern bank.
local function Initialize_Drum_Arranger(track,fx,preset,map)
    local r=reaper
    local function stem(v)
        return (v or ""):gsub("\\","/"):match("[^/]*$"):lower():gsub("%.txt$","")
    end
    if (not preset or preset=="") and map then preset=map:gsub("%.[Tt][Xx][Tt]$","") end
    local selected=false
    if preset and preset~="" and r.TrackFX_SetPreset(track,fx,preset) then
        if not map then return true end
        local ok,label=r.TrackFX_GetFormattedParamValue(track,fx,9,"")
        selected=ok and stem(label)==stem(map)
    end
    if not selected then
        selected=map and gmem_export.SelectDrumMap and gmem_export.SelectDrumMap(track,fx,map) or false
    end
    -- Only called on a new Arranger. The preset may contain rows from a different kit.
    if selected and r.TrackFX_GetParamName then
        local ok,name=r.TrackFX_GetParamName(track,fx,18,"")
        if ok and name and name:find("N2N Reload Kit",1,true) then return r.TrackFX_SetParam(track,fx,18,1) end
    end
    return selected
end

-- FIXED SIGNATURE: It only receives "tr", and pulls the types out safely!
-- Step keys are display/edit context. The pattern continues to store MIDI pitches.
-- JSFX slider 10 is manual, 22 selects the source and 23 follows the chart.
function config.stepFX(track,fn)
    local r=reaper
    for fx=0,r.TrackFX_GetCount(track)-1 do
        local ok,name=false,nil
        if r.TrackFX_GetNumParams(track,fx)>22 then ok,name=r.TrackFX_GetParamName(track,fx,22,"") end
        if ok and name:find("N2N Section Key",1,true) then fn(track,fx) end
    end
end

function config.stepKeyPoints(initial,changes,sections)
    local points={{0,initial}}
    for _,event in ipairs(changes) do
        local tick,pc=event[1],event[2]
        if tick==0 or sections[tick] then
            local last=points[#points]
            if tick==last[1] then last[2]=pc
            elseif pc~=last[2] then points[#points+1]={tick,pc} end
        end
    end
    return points
end

function config.writeStepKeys(track,fx,points,param,label)
    param=param or 22;label=label or "Step"
    local r=reaper
    local env=r.GetFXEnvelope(track,fx,param,false)
    if not env and #points==1 then
        if r.TrackFX_GetParam(track,fx,param)~=points[1][2] then
            assert(r.TrackFX_SetParam(track,fx,param,points[1][2]))
        end
        return
    end
    local tag="P_EXT:N2N:"..label.."Keys:"..r.TrackFX_GetFXGUID(track,fx)
    local _,owned=r.GetSetMediaTrackInfo_String(track,tag,"",false)
    local function snapshot()
        local rows,signature={},{}
        for i=0,r.CountEnvelopePoints(env)-1 do
            local ok,t,v,shape,tension,sel=r.GetEnvelopePoint(env,i)
            assert(ok)
            rows[#rows+1]={t,v,shape,tension,sel}
            signature[#signature+1]=("%.12f,%.12f,%d,%.12f"):format(t,v,shape,tension)
        end
        return rows,table.concat(signature,"|")
    end
    local nextRows={}
    for i,p in ipairs(points) do
        nextRows[i]={reaper.TimeMap2_QNToTime(0,p[1]/960),p[2]/11,1,0,false}
    end
    local fresh=not env
    env=env or assert(r.GetFXEnvelope(track,fx,param,true))
    local previous,signature=snapshot()
    if not fresh and (owned=="" or signature~=owned or r.CountAutomationItems(env)>0) then
        render_feedback=render_feedback..label.." kept your section key automation.\n"
        return
    end
    if not fresh and #previous==#nextRows then
        local same=true
        for i,p in ipairs(previous) do
            if math.abs(p[1]-nextRows[i][1])>1e-9 or math.abs(p[2]-nextRows[i][2])>1e-7 or p[3]~=1 then same=false end
        end
        if same then return end
    end
    local function replace(rows)
        assert(r.DeleteEnvelopePointRange(env,-1e12,1e12))
        for _,p in ipairs(rows) do
            assert(r.InsertEnvelopePoint(env,p[1],p[2],p[3],p[4],p[5],true))
        end
        r.Envelope_SortPoints(env)
    end
    local ok=pcall(function()
        replace(nextRows)
        local rows,saved=snapshot()
        assert(#rows==#nextRows)
        assert(r.GetSetMediaTrackInfo_String(track,tag,saved,true))
    end)
    if not ok then
        replace(previous)
        error("Could not update "..label.." keys")
    end
end

function config.applyStepKeys(changes,sections)
    local initial=musictheory.key_table[real_song_key] or 0
    local points=config.stepKeyPoints(initial,changes,sections)
    for _,track in ipairs(G_RENDER_TARGETS[42] or {}) do
        config.stepFX(track,function(t,fx)
            local ok=pcall(config.writeStepKeys,t,fx,points)
            if not ok then render_feedback=render_feedback.."Check Step section key automation.\n" end
        end)
    end
end

function Build_Single_Track(tr)
    local tr_type = tr.type_id
    local tr_mode = tr.mode_id

    -- Meta-Tracks
    if tr_type == 0 then
        G_BUILD_REGIONS = true
        return false
    end
    if tr_type == 32 then
        G_DRUM_CUE_MODE = true
        return false
    end
    if tr_type == 33 then
        G_ARP_CUE_MODE = true
        return false
    end

    -- The Unique ID the scanner looks for
    local unique_id = tostring(tr_type) .. "_" .. tostring(tr_mode)

    -- Use the exact row already checked during preflight.
    local track_to_use = tr.track_ptr
    local is_new = false
    if not track_to_use then
        is_new = true
        reaper.InsertTrackAtIndex(reaper.CountTracks(0), true)
        track_to_use = reaper.GetTrack(0, reaper.CountTracks(0) - 1)
        reaper.GetSetMediaTrackInfo_String(track_to_use, "P_NAME", tr[1], true)
        reaper.GetSetMediaTrackInfo_String(track_to_use,"P_EXT:N2N:DEFAULT_NAME",tr[1],true)
        reaper.GetSetMediaTrackInfo_String(track_to_use,"P_EXT:N2N:OWNER",reaper.GetTrackGUID(track_to_use),true)

        -- INVISIBLE TAG: Locks the track permanently!
        reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N:ID", unique_id, true)

        local plug_order = 1000
        local arranger_idx,arranger_ready
        local returnFX=tr_type==30 and tr.recipe_row and tr.recipe_row.vst_choice
        if returnFX then tr.return_ready=false end
        for _, fx_info in ipairs(tr[5]) do
            local fx_name = fx_info[1]
            local fx_enabled = fx_info[2]
            local fx_preset = fx_info[3]
            local fx_source = fx_info[4] or 0

            if fx_name and fx_name ~= "" then
                local arranger=tr_type==31 and fx_name:find("N2N Drum Arranger",1,true)
                local added_idx = Safe_Add_FX(track_to_use, fx_name, not arranger and fx_preset, fx_source)
                if added_idx and added_idx >= 0 then
                    reaper.TrackFX_SetEnabled(track_to_use, added_idx, fx_enabled)
                    if returnFX and fx_name==returnFX.search then
                        tr.return_ready=config.initializeReturn(reaper,track_to_use,added_idx,fx_name)
                    end
                    if arranger then
                        arranger_idx=added_idx
                        arranger_ready=Initialize_Drum_Arranger(track_to_use,added_idx,fx_preset,tr.drum_map)
                    end
                end
            end
            plug_order = plug_order - 1
        end
        if tr.return_ready==false then
            reaper.SetMediaTrackInfo_Value(track_to_use,"B_MUTE",1)
            render_feedback=(render_feedback or "")..tr[1].." muted. Check the effect and dry level before enabling this return.\n"
        end
        if arranger_idx and not arranger_ready and tr.drum_map then
            render_feedback=(render_feedback or "").."Could not select drum map "..tr.drum_map.."\n"
        end
        if arranger_idx and arranger_ready and gmem_export.SyncDrumInstrument then
            local ok,why=gmem_export.SyncDrumInstrument(0,track_to_use,arranger_idx)
            if not ok then reaper.ShowConsoleMsg("N2N drum kit: "..tostring(why).."\n") end
        end
    end

    -- Only explicit selections may change an existing instrument. Never replace
    -- the rest of the FX chain, and retain the old instrument until the new one
    -- has been inserted, verified and configured successfully.
    if tr.synth_choice and (is_new or tr.patch_recipe.patch_pending) then
        local r=reaper
        local choice=tr.synth_choice
        local function matches(fx)
            if fx<0 then return false end
            if tr.factory_family then return gmem_export.SynthFXFamily(track_to_use,fx)==tr.factory_family end
            local ok,name=r.TrackFX_GetFXName(track_to_use,fx,"")
            if not ok then return false end
            local function clean(v)
                return (v or ""):lower():gsub("^%s*[%w]+:%s*",""):gsub("^%s+",""):gsub("%s+$","")
            end
            local wanted=clean(choice.search)
            local actual=clean(name)
            if wanted=="" then return false end
            return actual==wanted or actual:sub(1,#wanted+2)==wanted.." ("
        end
        local function apply(fx)
            if tr.factory_family and tr.factory_patch~=nil then
                return gmem_export.ApplySynthPatch(track_to_use,fx,tr.factory_family,tr.factory_patch,1)
            elseif choice.preset and choice.preset~="" then
                return config.snapshots.apply(track_to_use,fx,choice.search,choice.preset)
            end
            return true
        end
        local old=r.TrackFX_GetInstrument(track_to_use)
        -- Some JSFX instruments are not reported as VSTi by REAPER. Use a
        -- unique matching FX only; never guess which effect to delete.
        local matching=-1
        if matches(old) then matching=old
        else
            for fx=0,r.TrackFX_GetCount(track_to_use)-1 do
                if matches(fx) then
                    if matching>=0 then matching=-2;break end
                    matching=fx
                end
            end
        end
        local done,kept=false,false
        local why
        if matching>=0 and (is_new or matching==old or old<0) then
            if is_new and tr.factory_patch==nil then done=true
            elseif r.GetPlayState()==0 then done,why=apply(matching)
            else why="Stop playback first" end
        elseif is_new then
            why="Requested instrument not found"
        elseif r.GetPlayState()~=0 then
            why="Stop playback before replacing the instrument"
        elseif old<0 then
            why="Could not identify the existing instrument safely; use the FX chain to replace it"
        else
            local _,old_name=r.TrackFX_GetFXName(track_to_use,old,"")
            local _,track_name=r.GetTrackName(track_to_use)
            local result=r.MB("Track: "..track_name.."\n\nExisting: "..old_name.."\nRequested: "..(choice.selection_label or choice.search).."\n\nYes: Replace instrument and apply selected preset.\nNo: Keep existing instrument.\n\nAutomation belonging to the replaced instrument itself cannot be transferred automatically.","N2N Instrument Replacement",4)
            if result~=6 then
                done,kept=true,true
            else
                local old_guid=r.TrackFX_GetFXGUID(track_to_use,old)
                local enabled=r.TrackFX_GetEnabled(track_to_use,old)
                local new=r.TrackFX_AddByName(track_to_use,choice.search,false,-1000-old)
                if new<0 then
                    why="Requested instrument could not be inserted; existing instrument retained"
                else
                    local new_guid=r.TrackFX_GetFXGUID(track_to_use,new)
                    local function locate_guid(guid)
                        for fx=0,r.TrackFX_GetCount(track_to_use)-1 do
                            if r.TrackFX_GetFXGUID(track_to_use,fx)==guid then return fx end
                        end
                        return -1
                    end
                    local old_now=locate_guid(old_guid)
                    if new_guid==old_guid or old_now<0 or not matches(new) then
                        why="Could not verify replacement safely"
                        if new_guid~=old_guid and old_now>=0 then r.TrackFX_Delete(track_to_use,new) end
                    else
                        local ok,reason=apply(new)
                        if ok then
                            r.TrackFX_SetEnabled(track_to_use,new,enabled)
                            if r.TrackFX_Delete(track_to_use,old_now) then done=true
                            else
                                why="Could not remove existing instrument; replacement rolled back"
                                local idx=locate_guid(new_guid)
                                if idx>=0 then r.TrackFX_Delete(track_to_use,idx) end
                            end
                        else
                            why=reason or "Preset rejected"
                            r.TrackFX_Delete(track_to_use,new)
                        end
                    end
                end
            end
        end
        if done and tr.patch_recipe.patch_pending then
            if not kept and not is_new then gmem_export.UpdateGeneratedName(track_to_use,tr[1]) end
            tr.patch_recipe.patch_pending=false
            config.SaveBuilderForProject()
        elseif not done and why then render_feedback=(render_feedback or "")..tr[1].." instrument unchanged. "..why.."\n" end
    end

    if is_new and tr_type==42 then
        local pc=musictheory.key_table[set_the_key(header_area)] or 0
        config.stepFX(track_to_use,function(track,fx)
            reaper.TrackFX_SetParam(track,fx,9,pc)
            reaper.TrackFX_SetParam(track,fx,22,pc)
            reaper.TrackFX_SetParam(track,fx,21,1)
        end)
    end

    -- Project-persistent Topline identification, independent of track name.
    -- Type 41 is the Topline recipe; mark both new and reused tracks.
    if tr_type == 41 then
        reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N:TOPLINE", "1", true)
    end

    -- Configure the Arp's existing Input Mode parameter after FX presets are loaded.
    -- Leave the input mode of reused tracks alone.
    local arp_input_mode = ({[16] = 0, [17] = 1, [20] = 2})[tr_type]
    if is_new and arp_input_mode ~= nil and tr_mode == 1 then
        local verified=false
        for fx=0,reaper.TrackFX_GetCount(track_to_use)-1 do
            local ok,name=reaper.TrackFX_GetFXName(track_to_use,fx,"")
            if ok and name:lower():find("n2n arp",1,true) then
                for p=0,reaper.TrackFX_GetNumParams(track_to_use,fx)-1 do
                    local found,label=reaper.TrackFX_GetParamName(track_to_use,fx,p,"")
                    if found and label:lower():match("^%s*%-?%s*input mode%s*$") then
                        if reaper.TrackFX_GetParam(track_to_use,fx,p)~=arp_input_mode then
                            reaper.TrackFX_SetParam(track_to_use,fx,p,arp_input_mode)
                        end
                        verified=reaper.TrackFX_GetParam(track_to_use,fx,p)==arp_input_mode
                        break
                    end
                end
                break
            end
        end
        if not verified then
            local mode=({"Chords","Split","Bass"})[arp_input_mode+1]
            render_feedback=(render_feedback or "")..tr[1].." could not confirm "..mode.." mode.\n"
        end
    end

    tr.is_new = is_new
    if is_new then
        reaper.SetTrackColor(track_to_use, reaper.ColorToNative(table.unpack(tr[8])) | 0x1000000)
    end

    -- Default musical role/instrument tags are independent of track names.
    -- Existing user-selected N2N Mix roles remain project overrides.
    if is_new and tr[3] ~= false then
        local mix_role = ({[41]=2,[21]=2,[22]=2,[16]=tr_mode==2 and 9 or 5,[17]=5,[20]=4,[31]=3,[30]=10})[tr_type]
        local mix_model = config.performance_dynamics_types and config.performance_dynamics_types[tr_type]
        if tr_type==99 then
            local choice=config.audiochoice[tr_mode]
            if choice then mix_role=choice.mix_role;mix_model=choice.mix_model end
        end
        if mix_role then
            reaper.GetSetMediaTrackInfo_String(track_to_use,"P_EXT:N2N_MIX_ROLE",tostring(mix_role),true)
        end
        if mix_model~=nil then
            reaper.GetSetMediaTrackInfo_String(track_to_use,"P_EXT:N2N_MIX_MODEL",tostring(mix_model),true)
        end
    end

    -- Select the highest available dynamics tier for new installations.
    -- Preserve existing processors and their automation on rebuilt tracks.
    local model = config.performance_dynamics_types and config.performance_dynamics_types[tr_type]
    if is_new and tr[3] ~= false and model ~= nil then
        local count = reaper.TrackFX_GetCount(track_to_use)
        local at, existing = count, nil
        for i = 0, count - 1 do
            local _, name = reaper.TrackFX_GetFXName(track_to_use, i, "")
            local key = name:lower():gsub("[%s%-_]", "")
            if key:find("n2nmixmeter", 1, true) then at = i end
            if key:find("n2ndynamics", 1, true)
                or key:find("performancedynamics", 1, true) then existing = i end
        end
        if existing == nil then
            local candidates = {
                {"JS: N2N Dynamics.jsfx", "full"},
                {"JS: N2N Dynamics", "full"},
                {"JS: N2N Dynamics Lite.jsfx", "lite"},
                {"JS: N2N Dynamics Lite", "lite"}
            }
            local perf_fx, tier
            for _, candidate in ipairs(candidates) do
                local f = reaper.TrackFX_AddByName(track_to_use, candidate[1], false, -1000 - at)
                if f >= 0 then
                    local _, name = reaper.TrackFX_GetFXName(track_to_use, f, "")
                    local key = name:lower():gsub("[%s%-_]", "")
                    local actual = key:find("n2ndynamicslite",1,true) and "lite"
                        or key:find("n2ndynamics",1,true) and "full"
                    if actual == candidate[2] then
                        local intensity, position
                        for p = 0, reaper.TrackFX_GetNumParams(track_to_use, f)-1 do
                            local ok, pn = reaper.TrackFX_GetParamName(track_to_use, f, p, "")
                            pn = pn:lower()
                            if ok and (pn:find("performance intensity",1,true) or pn == "intensity" or pn == "dynamics") then intensity = p end
                            if ok and (pn == "position" or pn == "position (%)" or pn == "pan" or pn == "panning") then position = p end
                        end
                        -- Do not select an incompatible build just because its name matches.
                        if intensity ~= nil and position ~= nil then
                            perf_fx, tier = f, actual
                            reaper.TrackFX_SetParamNormalized(track_to_use, f, intensity, 0.5)
                            if model >= 0 and tier ~= "lite" then
                                for p = 0, reaper.TrackFX_GetNumParams(track_to_use, f)-1 do
                                    local ok, pn = reaper.TrackFX_GetParamName(track_to_use, f, p, "")
                                    if ok and pn:lower() == "instrument source" then
                                        local _, lo, hi = reaper.TrackFX_GetParam(track_to_use, f, p)
                                        if lo == 0 and hi >= model and hi >= 13 then
                                            reaper.TrackFX_SetParam(track_to_use, f, p, model)
                                        end
                                        break
                                    end
                                end
                            end
                            break
                        end
                    end
                    reaper.TrackFX_Delete(track_to_use, f)
                end
            end
            if perf_fx ~= nil then
                reaper.TrackFX_SetEnabled(track_to_use, perf_fx, true)
                reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N_PERF_FX", reaper.TrackFX_GetFXGUID(track_to_use, perf_fx), true)
                reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N_PERF_MODEL", tostring(model), true)
                reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N_PERF_TIER", tier, true)
            else
                table.insert(G_MISSING_PLUGINS, {name = "N2N Dynamics Lite.jsfx (or higher tier)", source = 3})
            end
        end
    end

    -- Initialize only newly created tracks. Never reset a user's existing mix on rebuild.
    if is_new then
        local initial_linear = tonumber(tr[9]) or 1.0
        if tr[3] ~= false then
            -- All recipe/common FX have been added; append the tested stereo gain meter.
            local at = -1000 - reaper.TrackFX_GetCount(track_to_use)
            local mix_fx = reaper.TrackFX_AddByName(track_to_use, "JS: N2N Mix Meter.jsfx", false, at)
            if mix_fx < 0 then
                mix_fx = reaper.TrackFX_AddByName(track_to_use, "JS: N2N Mix Meter", false, at)
                if mix_fx < 0 then mix_fx = reaper.TrackFX_AddByName(track_to_use, "JS: N2N Mix Meter (diagnostic)", false, at) end
            end
            if mix_fx >= 0 then
                local db = math.max(-60, math.min(30, 20 * math.log(math.max(initial_linear, 0.001), 10)))
                reaper.TrackFX_SetParam(track_to_use, mix_fx, 0, db)
                reaper.TrackFX_SetParam(track_to_use, mix_fx, 1, 0)
                reaper.TrackFX_SetParam(track_to_use, mix_fx, 2, 0)
                -- Same ownership tag used by the N2N Mix script; reuse this FX during fine tuning.
                reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N_MIX_FX", reaper.TrackFX_GetFXGUID(track_to_use, mix_fx), true)
                reaper.GetSetMediaTrackInfo_String(track_to_use, "P_EXT:N2N_MIX_INITIAL_DB", tostring(db), true)
                reaper.SetTrackUIVolume(track_to_use, 1.0, false, true, 0)
            else
                -- Missing dependency: preserve the intended audio level rather than jump to unity.
                table.insert(G_MISSING_PLUGINS, {name = "N2N Mix Meter.jsfx", source = 3})
                reaper.SetTrackUIVolume(track_to_use, initial_linear, false, true, 0)
            end
        else
            -- Hidden chart/MIDI source tracks must never receive the N2N Mix JSFX.
            reaper.SetTrackUIVolume(track_to_use, initial_linear, false, true, 0)
        end
    end

    if is_new then
        reaper.SetMediaTrackInfo_Value(track_to_use, "B_SHOWINTCP", tr[2] ~= false and 1 or 0)
        reaper.SetMediaTrackInfo_Value(track_to_use, "B_SHOWINMIXER", tr[3] ~= false and 1 or 0)
    end

    if not G_RENDER_TARGETS[tr_type] then
        G_RENDER_TARGETS[tr_type] = {}
    end
    table.insert(G_RENDER_TARGETS[tr_type], track_to_use)

    tr.track_ptr = track_to_use

    -- Preserve existing manual cue children during rebuilds.
    -- New children are created only when requested for this instrument.
    if Track_Needs_Cue_Child(tr) then
        tr.cue_track_ptr = Find_Cue_Child_By_Unique_ID(unique_id,track_to_use)
        if tr.manual_cue and not tr.cue_track_ptr then
            tr.cue_track_ptr = Ensure_Cue_Child_Track(track_to_use, tr, unique_id)
            tr.new_cue = true
        end
    end

    return is_new
end

function Organize_Tracks_And_Routing(dynamic_table,repairOnly)
    local fx_indices = {}

    for i, tr in ipairs(dynamic_table) do
        if tr.type_id == 30 then
            table.insert(fx_indices, i)
        end
    end

    local function SendExists(src_track, dest_track)
        local num_sends = reaper.GetTrackNumSends(src_track, 0)
        for s = 0, num_sends - 1 do
            local dest = reaper.GetTrackSendInfo_Value(src_track, 0, s, "P_DESTTRACK")
            if dest == dest_track then
                return true
            end
        end
        return false
    end

    for i, tr in ipairs(dynamic_table) do
        local track = tr.track_ptr
        if not track then
            goto continue
        end

        local cue_track = tr.cue_track_ptr

        -- New cues are inserted immediately below their parent. Transfer the
        -- old folder closing depth so siblings and enclosing folders survive.
        if tr.new_cue then
            local depth = reaper.GetMediaTrackInfo_Value(track, "I_FOLDERDEPTH")
            if depth <= 0 then
                reaper.SetMediaTrackInfo_Value(track, "I_FOLDERDEPTH", 1)
                reaper.SetMediaTrackInfo_Value(cue_track, "I_FOLDERDEPTH", depth - 1)
            else
                reaper.SetMediaTrackInfo_Value(cue_track, "I_FOLDERDEPTH", 0)
            end
        end

        local is_instrument =
            (tr.type_id == 16 and tr.mode_id > 0) or (tr.type_id == 17 and tr.mode_id > 0) or
            (tr.type_id == 20 and tr.mode_id > 0) or
            (tr.type_id == 31) or (tr.type_id == 42) or (tr.type_id == 43)

        if is_instrument then
            for _, fx_idx in ipairs(fx_indices) do
                local fx_track = dynamic_table[fx_idx].track_ptr
                if fx_track and dynamic_table[fx_idx].return_ready~=false and
                   (not repairOnly or tr.is_new or dynamic_table[fx_idx].is_new) and not SendExists(track, fx_track) then
                    local new_send = reaper.CreateTrackSend(track, fx_track)
                    if new_send>=0 then
                        reaper.SetTrackSendInfo_Value(track,0,new_send,"I_MIDIFLAGS",31)
                        reaper.SetTrackSendInfo_Value(track,0,new_send,"D_VOL",dynamic_table[fx_idx].initial_send_level or 10^(-12/20))
                    else
                        render_feedback=(render_feedback or "").."Could not create send to "..dynamic_table[fx_idx][1].."\n"
                    end
                end
            end
        end

        for _, target_idx in ipairs(tr[6] or {}) do
            local target_track = dynamic_table[target_idx] and dynamic_table[target_idx].track_ptr
            if target_track and (not repairOnly or tr.is_new or dynamic_table[target_idx].is_new) and not SendExists(track, target_track) then
                reaper.CreateTrackSend(track, target_track)
            end
        end

        ::continue::
    end

    reaper.TrackList_AdjustWindows(false)
    reaper.UpdateArrange()

    -- Apply spacers only to parent tracks after ordering
    for i, tr in ipairs(dynamic_table) do
        local track = tr.track_ptr
        if track and tr.is_new then
            if tr.Tr_divider_before then
                reaper.SetMediaTrackInfo_Value(track, "I_SPACER", 1)
            else
                reaper.SetMediaTrackInfo_Value(track, "I_SPACER", 0)
            end
        end
    end

    reaper.TrackList_AdjustWindows(false)
    reaper.UpdateArrange()
end

-------------------------------------------------------------------- OLD SETUP TRACKS ENDS HERE

function Sync_Chart_Colors()
    -- Colors are now synced instantly via track pointers in place_MIDI_data.
    -- This function is safely retired!
end

function Normalize_Form_Line(header_text)
    local lines = {}

    -- Split the header line by line safely
    for line in header_text:gmatch("[^\r\n]+") do
        if line:match("^Form:") then
            local prefix, form_string = line:match("^(Form:%s*)(.*)$")
            if form_string then
                -- 1. First, convert any {Custom Words} into "Custom Words"
                form_string = form_string:gsub("%{(.-)%}", '"%1"')

                -- 2. Read the line left-to-right, respecting quotes
                local tokens = {}
                local in_quotes = false
                local current_token = ""

                for i = 1, #form_string do
                    local char = form_string:sub(i, i)
                    if char == '"' then
                        in_quotes = not in_quotes
                        current_token = current_token .. char
                    elseif char:match("%s") and not in_quotes then
                        if current_token ~= "" then
                            table.insert(tokens, current_token)
                            current_token = ""
                        end
                    else
                        current_token = current_token .. char
                    end
                end
                if current_token ~= "" then
                    table.insert(tokens, current_token)
                end

                -- 3. Check each word. If it's not a standard single letter, quote it.
                local standard = {
                    I = true,
                    V = true,
                    C = true,
                    B = true,
                    O = true,
                    P = true,
                    M = true,
                    S = true,
                    R = true,
                    F = true,
                    D = true,
                    ["#"] = true
                }

                for j, token in ipairs(tokens) do
                    -- If it doesn't start and end with a quote, and isn't a standard letter
                    if not token:match('^".*"$') and not standard[token] then
                        tokens[j] = '"' .. token .. '"'
                    end
                end

                line = prefix .. table.concat(tokens, " ")

            -- UNCOMMENT THIS LINE if you want to see the invisible translation in the console!
            -- reaper.ShowConsoleMsg("DEBUG FORM TRANSLATOR:\nOriginal User Input: " .. form_string .. "\nSent to form.lua: " .. table.concat(tokens, " ") .. "\n\n")
            end
        end
        table.insert(lines, line)
    end

    return table.concat(lines, "\n")
end

function inital_swaps(chunky1)
    databoy = string.gsub(chunky1, "%^%^", "~")
    --[[
  databoy = string.gsub(databoy, " r ", " - ")
  databoy = string.gsub(databoy, " R ", " - ")
  databoy = string.gsub(databoy, " r" .. string.char(10), " -" .. string.char(10))
  databoy = string.gsub(databoy, " R" .. string.char(10), " -" .. string.char(10))
  databoy = string.gsub(databoy, string.char(10) .. "r ", string.char(10) .. "- ")
  databoy = string.gsub(databoy, string.char(10) .. "R ", string.char(10) .. "r ")
  databoy = string.gsub(databoy, string.char(10) .. "r" .. string.char(10), string.char(10) .. "-" .. string.char(10))
  databoy = string.gsub(databoy, string.char(10) .. "R" .. string.char(10), string.char(10) .. "-" .. string.char(10))
  databoy = string.gsub(databoy, "(r ", "(- ")
  databoy = string.gsub(databoy, "(R ", "(- ")
  databoy = string.gsub(databoy, "(r)", "(-)")
  databoy = string.gsub(databoy, "(R)", "(-)")
  databoy = string.gsub(databoy, " r)", " -)")
  databoy = string.gsub(databoy, " R)", " -)")
  --Show_To_Dev(databoy)
]]
    return databoy
end

-- ____________________________________________  SET THE KEY  ____________________

function Autosave()
    return History.writeChart("backup")
end

function SaveLastNumbers2NotesChart()
    return History.writeChart("render")
end

function set_the_key(stk_progression)
    starting_key = ""
    _, key_endchar = string.find(stk_progression, "Key:")
    if key_endchar == nil then
        --Show_To_Dev("Key not set. Rendered in the Key of C" .. string.char(10))
        starting_key = "C"
    else
        return_char_location, _ =
            string.find((string.sub(stk_progression, key_endchar + 1, string.len(stk_progression))), string.char(10))
        --Show_To_Dev("return location: " .. return_char_location .. string.char(10))
        if return_char_location == nil then
            --Show_To_Dev("Odd situation where Key was not on it's own line. Rendered in C." .. string.char(10))
            starting_key = "C"
        else
            key_line = string.sub(stk_progression, key_endchar + 1, key_endchar + return_char_location - 1)
            --Show_To_Dev("keyline = '" .. key_line .. "'" .. string.char(10))
            for i = 1, string.len(key_line), 1 do
                if string.sub(key_line, i, i) == " " then
                    --Show_To_Dev("keyline character = space" .. string.char(10))
                else
                    --Show_To_Dev("keyline character = '" .. string.sub(key_line, i, i) ..  "'" .. string.char(10))
                    starting_key = starting_key .. string.sub(key_line, i, i)
                end
            end
            if musictheory.key_table[starting_key] == nil then
                --Show_To_Dev("Key '" .. starting_key .. "' not found - Rendered in the Key of C" .. string.char(10))
                starting_key = "C"
            else
                --Show_To_Dev("Key set to " .. starting_key .. string.char(10))
            end
        end
    end
    return starting_key
end

-- ____________________________________________  SET THE BPM  ____________________

function set_the_bpm(stk_progression)
    project_bpm, project_bpi = reaper.GetProjectTimeSignature2(0)
    stk_progression = stk_progression .. string.char(10)

    starting_bpm = ""
    _, key_endchar = string.find(stk_progression, "BPM:")
    if key_endchar == nil then
        --Show_To_Dev("BMP not set." .. string.char(10))
        starting_bpm = project_bpm
    else
        return_char_location, _ =
            string.find((string.sub(stk_progression, key_endchar + 1, string.len(stk_progression))), string.char(10))
        --Show_To_Dev("return location: " .. return_char_location .. string.char(10))
        if return_char_location == nil then
            --Show_To_Dev("Odd situation where BPM was not on it's own line. Rendered in C." .. string.char(10))
            starting_bpm = project_bpm
        else
            BPM_line = string.sub(stk_progression, key_endchar + 1, key_endchar + return_char_location - 1)
            --Show_To_Dev("BPM_line = '" .. BPM_line .. "'" .. string.char(10))
            for i = 1, string.len(BPM_line), 1 do
                if string.sub(BPM_line, i, i) == " " then
                    --Show_To_Dev("BPM_line character = space" .. string.char(10))
                else
                    --Show_To_Dev("BPM_line character = '" .. string.sub(BPM_line, i, i) ..  "'" .. string.char(10))
                    starting_bpm = starting_bpm .. string.sub(BPM_line, i, i)
                end
            end
            number_from_string = tonumber(string.match(starting_bpm, "%d+"))
            if number_from_string == nil then
                --Show_To_Dev("BPM '" .. starting_bpm .. "' not found - Project tempo left unchanged" .. string.char(10))
                starting_bpm = project_bpm
            else
                if number_from_string < 2 or number_from_string > 960 then
                    render_feedback =
                        render_feedback ..
                        "BPM '" ..
                            number_from_string ..
                                "' out of range (Minimum = 2 and Maximum = 960) \nProject tempo left unchanged.\n_____________" ..
                                    string.char(10)
                    starting_bpm = project_bpm
                else
                    starting_bpm = number_from_string
                    --Show_To_Dev("Tempo set to " .. starting_bpm .. string.char(10))
                end
            end
        end
    end
    --reaper.ShowConsoleMsg("=======BPM=======" .. starting_bpm .. "=======BPM=======")
    return starting_bpm
end

-- ____________________________________________  SET THE SWING  ____________________

function set_the_swing(stk_progression)
    project_swing = 0
    stk_progression = stk_progression .. string.char(10)

    starting_swing = ""
    _, key_endchar = string.find(stk_progression, "Swing")
    if key_endchar == nil then
        --Show_To_Dev("Swing not set." .. string.char(10))
        starting_swing = project_swing
    else
        return_char_location, _ =
            string.find((string.sub(stk_progression, key_endchar + 1, string.len(stk_progression))), string.char(10))
        --Show_To_Dev("return location: " .. return_char_location .. string.char(10))
        if return_char_location == nil then
            --Show_To_Dev("Odd situation where Swing was not on it's own line. Rendered in C." .. string.char(10))
            the_swing = 0
        else
            swing_line = string.sub(stk_progression, key_endchar + 1, key_endchar + return_char_location - 1)
            --Show_To_Dev("swing_line = '" .. swing_line .. "'" .. string.char(10))
            for i = 1, string.len(swing_line), 1 do
                if string.sub(swing_line, i, i) == " " then
                    --Show_To_Dev("swing_line character = space" .. string.char(10))
                else
                    --Show_To_Dev("swing_line character = '" .. string.sub(swing_line, i, i) ..  "'" .. string.char(10))
                    starting_swing = starting_swing .. string.sub(swing_line, i, i)
                end
            end
            number_from_string = tonumber(string.match(starting_swing, "%d+"))
            if number_from_string == nil then
                --Show_To_Dev("Swing '" .. starting_swing .. "' not found - Project tempo left unchanged" .. string.char(10))
                starting_swing = project_swing
            else
                if number_from_string < 0 or number_from_string > 100 then
                    render_feedback =
                        render_feedback ..
                        "Swing '" ..
                            number_from_string ..
                                "' out of range (Minimum = 0 and Maximum = 100) \nSwing set to 0.\n_____________" ..
                                    string.char(10)
                    starting_swing = project_swing
                else
                    starting_swing = number_from_string
                    reaper.gmem_write(2, starting_swing)

                    render_feedback = render_feedback .. "Swing set to " .. number_from_string .. string.char(10)
                end
            end
        end
    end
    --reaper.ShowConsoleMsg("=======BPM=======" .. starting_bpm .. "=======BPM=======")
    return starting_swing
end

-- ______________________________________________ORGANIZE INPUTS INTO BARS

function orgainize_input_into_bars(oiib_error_log,chart_scope)
    local _ENV=chart_scope or _ENV -- PLACE ALL THE USER INPUT INTO AN ORGANIZED TABLE
    local oiib_split = 0
    local oiib_measurecount = 0
    local oiib_inmeasure = false
    local oiib_last_char_is_space = true
    local oiib_measuremultiple = 1
    j = 1
    ::testchar::
    for i = j, string.len(progression), 1 do -- PROCESS EACH CHARACTER OF USER INPUT
        if string.sub(progression, i, i) == "{" then
            -- Support both {$ $} from the form expander, and normal { }
            local is_dollar = (string.sub(progression, i + 1, i + 1) == "$")
            local end_char = is_dollar and "$}" or "}"

            -- 'true' disables Lua's regex, making the search completely safe
            section_close_start, section_close_end = string.find(progression, end_char, i + 1, true)

            if section_close_end then
                -- Flush a pending complete bar before a section marker even
                -- if the form support file did not append a separator.
                if not oiib_last_char_is_space and not oiib_inmeasure and measure and measure~="" then
                    oiib_measurecount = oiib_measurecount + 1
                    oiib_measure_ticks = oiib_measuremultiple * G_time_signature_top * G_ticks_per_measure
                    measuremultiplelist[oiib_measurecount] = oiib_measure_ticks
                    if measure:sub(1,1)=="=" then
                        table.insert(chord_table, oiib_measurecount, {0,0,0,measure})
                    else
                        table.insert(chord_table, oiib_measurecount, {splitbar and 1 or 0,oiib_measuremultiple,oiib_measure_ticks,measure})
                    end
                    measure=""
                    splitbar=false
                    oiib_measuremultiple=1
                    oiib_last_char_is_space=true
                end
                section_name = string.sub(progression, i, section_close_end)
                oiib_measurecount = oiib_measurecount + 1
                oiib_measure_ticks = 0
                measuremultiplelist[oiib_measurecount] = oiib_measure_ticks
                table.insert(chord_table, oiib_measurecount, {0, 1, 0, section_name})
                j = section_close_end + 1
                goto testchar
            end
        elseif
            string.byte(progression, i) == 32 or string.byte(progression, i) == 10 or string.byte(progression, i) == 13 or
                string.byte(progression, i) == 9
         then --  WHEN CHARACTER IS A SPACER (SPACE, TAB, RETURN)
            if oiib_inmeasure == false then -- WHEN NOT WORKING WITH A SPLIT MEASURE
                if oiib_last_char_is_space == false then -- WHEN NOT AFTER A SPACE
                    oiib_last_char_is_space = true
                    oiib_measurecount = oiib_measurecount + 1
                    oiib_measure_ticks = oiib_measuremultiple * G_time_signature_top * G_ticks_per_measure
                    measuremultiplelist[oiib_measurecount] = oiib_measure_ticks
                    if string.sub(measure, 1, 1) == "=" then
                        -- Inline Meta Command (=90, =Bb): Takes 0 ticks!
                        table.insert(chord_table, oiib_measurecount, {0, 0, 0, measure})
                    elseif splitbar == false then
                        table.insert(
                            chord_table,
                            oiib_measurecount,
                            {0, oiib_measuremultiple, oiib_measure_ticks, measure}
                        )
                    else
                        table.insert(
                            chord_table,
                            oiib_measurecount,
                            {1, oiib_measuremultiple, oiib_measure_ticks, measure}
                        )
                    end
                    splitbar = false
                    measure = ""
                    oiib_measuremultiple = 1
                else
                    oiib_last_char_is_space = true -- WHEN AFTER A SPACE
                end
            else -- WHEN WORKING WITH A SPLIT MEASSURE
                if oiib_last_char_is_space == false then -- NOT AFTER A SPACE
                    oiib_last_char_is_space = true
                    measure = measure .. " "
                else -- AFTER A SPACE
                end
            end
        elseif string.byte(progression, i) == 91 then -- CHARACTER IS OPEN BRACKET
            splitbar = true
            if oiib_inmeasure == true then
                oiib_error_log = oiib_error_log .. '\n\nMissing "]" - Not all "split" bars were closed.'
            end
            if oiib_last_char_is_space == true then -- AND LAST CHARACTER WAS A SPACE (NOT A MULTIBAR)
                oiib_inmeasure = true
            else
                oiib_inmeasure = true -- AND LAST CHARACTER WAS A NOT A SPACE (IS A MULTIBAR)
                oiib_measuremultiple = measure
                measure = ""
                oiib_last_char_is_space = true
            end
        elseif string.byte(progression, i) == 93 then -- CHARACTER IS CLOSED BRACKET
            oiib_inmeasure = false -- NOT IN A SPLIT MEASURE
            oiib_last_char_is_space = false
        else -- IN A SPLIT MEASURE
            oiib_last_char_is_space = false
            measure = measure .. string.sub(progression, i, i)
        end
    end
    if oiib_inmeasure == true then
        oiib_error_log = oiib_error_log .. '\n\nMissing "]" - The final bar was not closed.'
    end

    finalcount = 0
    for i, value in ipairs(chord_table) do
        finalcount = finalcount + 1
    end

    for i = 1, finalcount, 1 do
        if chord_table[i][4] == "%" then --  PROCESS BAR REPEATS
            ----Show_To_Dev(chord_table[i][4]  .. " yes | " .. string.char(10))
            local k=i-1
            while k>0 and chord_table[k][4]:sub(1,1)=="=" do k=k-1 end
            local prev=chord_table[k]
            assert(prev and prev[3]>0,"No previous measure for %")
            chord_table[i]={prev[1],prev[2],prev[3],prev[4]}
        else
            ----Show_To_Dev(chord_table[i][4]  .. " no | " .. string.char(10))
        end
    end

    chord_splitsection_count = oiib_measurecount
    for i, v in pairs(chord_table) do
        --Show_To_Dev("YO!... " .. tostring(v[1])  .. " | " .. tostring(v[2])  .. " | " .. tostring(v[3]) .. " | " .. tostring(v[4]) .. " | " .. string.char(10))
    end
    return oiib_split, oiib_error_log
end

-- _______________________________________________________________________  PROCESS EACH CHARACTER OF USER INPUT  ____________________
function process_data_chunks(
    pdc_chord_table,
    pdc_chord_splitsection_count,
    pdc_current_chunk_data,
    pdc_split,
    pdc_error_log,chart_scope)
    local _ENV=chart_scope or _ENV
    local pdc_section_in_progress = false
    local pdc_chord_in_progress = false
    local pdc_parenthetical_depth = 0
    local pdc_multiple = 1
    for i = 1, string.len(pdc_current_chunk_data), 1 do -- PROCESS EACH CHARACTER OF USER INPUT
        if
            string.byte(pdc_current_chunk_data, i) == 32 or string.byte(pdc_current_chunk_data, i) == 9 or
                string.byte(pdc_current_chunk_data, i) == 10 or
                string.byte(pdc_current_chunk_data, i) == 13
         then
            --  IS THE CHARACTER IS A SPACER (SPACE, TAB, RETURN)               SPACE
            if pdc_section_in_progress == true then --  AND IN THE MIDST OF PROCESSING A SPLIT SECTION
                pdc_current_chord = pdc_current_chord .. " " --  CONVERT TO SPACE
            elseif pdc_chord_in_progress == true then --  IF IT ISN'T A SPLIT SECTION, BUT OCCURS AFTER THE PROGRESS OF WORKING WITH A SINGLE CHORD
                pdc_chord_splitsection_count = pdc_chord_splitsection_count + 1 --  THEN THERE A NEW CHORD HAS BEEN PROCESSED ADD IT TO THE COUNT
                if string.sub(pdc_current_chord, 1, 1) == "=" then
                    -- Inline Meta Command: Do not increment pdc_split!
                    table.insert(pdc_chord_table, pdc_chord_splitsection_count, {0, 0, 0, pdc_current_chord})
                else
                    --  INSERT THE NEW CHORD INTO THE TABLE OF CHORDS
                    --  {0 = NOT A SPLIT, MULTIPLE = 1 BECAUSE IT IS NOT SPLIT, 1 IS A PLACE HOLDER, THE CHORD)
                    pdc_split = pdc_split + pdc_multiple --  CALCULATE HOW MANY PORTIONS THE TIME HAS BEEN SPLIT INTO BY ADDING THE NEW CHORD'S PORTION
                    table.insert(pdc_chord_table, pdc_chord_splitsection_count, {0, pdc_multiple, 1, pdc_current_chord})
                end
                pdc_current_chord = "" --  CLEAR THE CURRENT CHORD VARIABLE SO IT'S READY FOR THE NEXT CHORD
                pdc_chord_in_progress = false --  STARTING FRESH IN THE SEARCH FOR THE NEXT CHORD = THERE IS NO CURRENT CHORD STARTED
                pdc_multiple = 1 --  THE MULTIPLE IS RESET TO 1 WHICH IS THE DEFAULT
            elseif pdc_chord_in_progress == false then --  IF THERE IS NO CHORD OR SECTION IN PROGRESS THEN THE SPACER IS NOT NEEDED
            else
                pdc_error_log = pdc_error_log .. "error 1 - Something wrong with input or program." .. string.char(10) --  IF NONE OF THESE IS THE CASE THERE MUST BE AN ERROR IN THE CODE OR THE USER ENTRY
            end
        elseif string.byte(pdc_current_chunk_data, i) == 40 then --  WHEN CHARACTER IS AN OPEN PARENTHESIS                           (
            pdc_parenthetical_depth = pdc_parenthetical_depth + 1 --  EACH "(" THAT SHOWS UP TAKES US A LEVEL DEEPER IN THE SPLITTING OF THE BAR AND BEATS
            --  THIS COUNT IS NEEDED TO MAKE SURE THAT THE USER CLOSES ALL OPEN PARANTHESIS WITH CLOSES
            if pdc_section_in_progress == true then --  IF A SECTION IS ALREADY IN PROGRESS IT IS SIMPLY STORED TO DEAL WITH LATER
                pdc_current_chord = pdc_current_chord .. "("
            elseif pdc_chord_in_progress == false then --  IF THERE IS NO SPLIT SECTION OR CHORD IN PROGRESS THE "(" WOULD SIGNIFY THE START OF A NEW SPLIT SECTION
                pdc_chord_in_progress = false
                pdc_section_in_progress = true
                pdc_current_chord = ""
            else --  THIS WOULD ONLY OCCUR WHEN THERE IS A MULTIPLE BEFORE THE START OF A SECTION
                pdc_section_in_progress = true
                pdc_chord_in_progress = false
                pdc_multiple = pdc_current_chord --  SO STORE THE MULTIPLE AND CLEAR THE CURRENT CHORD VARIABLE TO GET READY TO START STORING A NEW SECTION
                pdc_current_chord = ""
            end
        elseif string.byte(pdc_current_chunk_data, i) == 41 then --  WHEN CHARACTER IS AN OPEN PARENTHESIS                           )
            pdc_parenthetical_depth = pdc_parenthetical_depth - 1 --  pdc_parenthetical_depth IS REDUCED TO SHOW ONE SPLIT HAS BEEN CLOSED
            if pdc_parenthetical_depth < 0 then --  SINCE THERE SHOULD NEVER BE A CLOSE WITHOUT A CORRESPONDING OPENING HAVING HAPPENED FIRST,
                --  A NEGATIVE INDICATES AN ERROR IN THE USER INPUT
                pdc_error_log = pdc_error_log .. string.char(10) .. "Missing close parenthesis" .. string.char(10)
            elseif pdc_parenthetical_depth == 0 and pdc_section_in_progress == true then
                --  A pdc_parenthetical_depth OF 0 INDICATES THAT THE INTERNAL AND OVERALL SPLIT SECTIONS HAVE BEEN CLOSED
                pdc_chord_splitsection_count = pdc_chord_splitsection_count + 1 --  SPLIT COMPLETED AND ADDED TO THE COUNT
                pdc_split = pdc_split + pdc_multiple --  TRACKING OF HOW MANY SPLITS HAVE OCCURED IS INCREMENTED BY THE NEW SPLIT'S MULTIPLE
                table.insert(pdc_chord_table, pdc_chord_splitsection_count, {1, pdc_multiple, 1, pdc_current_chord})
                --  ADD THE SPLIT TO THE CHORD TABLE
                pdc_current_chord = "" --  CLEAR THE CURRENT CHORD VARIABLE TO PREP FOR THE NEXT CHORD SEARCH
                pdc_chord_in_progress = false --  STARTING FRESH SO NEITHER A CHORD OR SPLIT IS IN PROGRESS
                pdc_section_in_progress = false
                pdc_multiple = 1 --  MULTIPLE IS RESET TO DEFAULT VALUE OF 1
            elseif pdc_parenthetical_depth > 0 and pdc_section_in_progress == true then --  IF THE SECTION WAS ALREADY IN PROGRESS A POSITIVE VALUE WOULD INDICATED BEING IN THE MIDST OF A
                --  AN ONGOING SPLIT AND THAT THE CLOSE IS INTERNAL AND SIMPLY NEEDS TO BE ADDED TO THE SPLIT IN PROGRESS
                pdc_current_chord = pdc_current_chord .. ")"
            else
                pdc_error_log = pdc_error_log .. "error 2 - Something wrong with input or program." .. string.char(10) --  ANY OTHER OUTCOME INDICATES SOMETHING IS WRONG WITH EITHER THE PROGRAMMING OR THE USER INPUT
            end
        else --  WHEN THE CHARACTER IS ANYTHING ELSE                      FOR EXAMPLE  m, 4, 7, j
            if pdc_section_in_progress == true then --  WHEN IN THE MIDST OF A SPLIT SECTION JUST CONTINUE BY ADDING THE CURRENT CHAR TO THE SPLIT SECTION
                pdc_current_chord = pdc_current_chord .. string.sub(pdc_current_chunk_data, i, i)
            elseif pdc_chord_in_progress == true then --  WHEN IN THE MIDST OF A CHORD JUST CONTINUE BY ADDING THE CURRENT CHAR THE CHORD
                pdc_current_chord = pdc_current_chord .. string.sub(pdc_current_chunk_data, i, i)
            else
                pdc_chord_in_progress = true --  OTHERISE A NEW CHORD OR SPLIT STARTING WITH A MULTIPLE HAS BEGUN - IF IT IS A MULTIPL IT WILL BE DETERMINED LATER
                pdc_current_chord = string.sub(pdc_current_chunk_data, i, i)
                --  CURRENT CHORD = THE CURRENT CHARACTER
                pdc_multiple = 1 --  MULTIPLE SET TO DEFAULT OF 1 WHICH WILL BE CHANGED LATER IN THE CASE OF A MULTIPLE AND SPLIT
            end
        end
    end
    return pdc_chord_table, pdc_chord_splitsection_count, pdc_split, pdc_error_log
end

-- _______________________________________________________________________  ASSIGN EACH CHORD AND SPLIT SECTION IT'S PORTION OF TIME  ____________________

function asign_ticks_per_split_portion(at_chord_table, at_chord_splitsection_count, at_ticks_per, at_split)
    for i = 1, at_chord_splitsection_count, 1 do
        at_chord_table[i][3] = (at_chord_table[i][2]) * at_ticks_per / at_split --  BASE # OF TICKS * THE CHORD/SPLIT SECTION's MULTIPL
    end
    return at_chord_table
end

-- _______________________________________________________________________ PROCESS NESTED SPLITS  ____________________

function process_nested_split_sections(pnss_split, pnss_error_log,den)
    temp_chord_table = chord_table -- MAKE A COPY OF THE CHORD TABLE AND IT'S COUNT
    temp_chord_splitsection_count = chord_splitsection_count
    pnss_updated_chord_split_section_count = 0 -- CREATE NEW TABLES AND COUNTS FOR HOLDING DATA AS IT CHANGES
    pnss_updated_chord_table = {}
    pnss_still_more_nested = false

    for i = 1, temp_chord_splitsection_count, 1 do -- PROCESS THE DATA
        if temp_chord_table[i][1] == 0 then -- IF IT HAS NO SPLIT (0) THEN JUST COPY OVER
            pnss_updated_chord_split_section_count = pnss_updated_chord_split_section_count + 1
            table.insert(pnss_updated_chord_table, pnss_updated_chord_split_section_count, temp_chord_table[i])
        elseif temp_chord_table[i][1] == 1 then -- IF IT HAS A SPLIT (1) THEN
            pnss_still_more_nested = true
            chord_table = {}
            chord_splitsection_count = 0
            pnss_current_chunk_data = temp_chord_table[i][4] .. " "
            pnss_current_chunk_data = pnss_current_chunk_data .. " "
            pnss_split = 0
            --   ______________________________________________________________________     PROCESS DATA CHUNKS FUNCTION TRIGGERED HERE!!!
            chord_table, chord_splitsection_count, pnss_split, pnss_error_log =
                process_data_chunks(
                chord_table,
                chord_splitsection_count,
                pnss_current_chunk_data,
                pnss_split,
                pnss_error_log
            )

            local parentBar=temp_chord_table[i]._bar
            pnss_ticks_per_section = temp_chord_table[i][3]
            if den and den>0 then
                require("numbers2notes_chart").splitRhythm(temp_chord_table[i],chord_table,pnss_split,pnss_ticks_per_section/960)
            end
            --   ______________________________________________________________________        ASSIGN TICKS FUNCTION TRIGGERED HERE!!!
            chord_table =
                asign_ticks_per_split_portion(chord_table, chord_splitsection_count, pnss_ticks_per_section, pnss_split)
            for i = 1, chord_splitsection_count, 1 do
                pnss_updated_chord_split_section_count = pnss_updated_chord_split_section_count + 1
                chord_table[i]._bar=parentBar
                table.insert(pnss_updated_chord_table, pnss_updated_chord_split_section_count, chord_table[i])
            end
        end
    end

    chord_table = pnss_updated_chord_table
    chord_splitsection_count = pnss_updated_chord_split_section_count
    pnss_updated_chord_table = {}
    pnss_updated_chord_split_section_count = 0
    if pnss_still_more_nested == true then
        pnss_still_more_nested = false
        process_nested_split_sections(nil,nil,den)
    end
    return pnss_split, pnss_error_log
end

-- _______________________________________________________________________ PLACE TEXT ITEMS  /

function place_TEXT_data(dynamic_table)
    local origin=musictheory.key_table[real_song_key] or 0
    local shift=0
    local generated={}
    local function add(track,item)
        if item then
            generated[track]=generated[track] or {}
            table.insert(generated[track],item)
        end
    end
    local ptd_updating_start_ppqpos = 0
    local ptd_note_end_ppqpos = 0
    local ptd_measure_start_point = 0
    local ptd_measure_end_point = 0
    local ptd_first_run_start_point = 0
    local ptd_last_end_point = 0
    local ptd_text_item_count = 0

    local tr_nns = G_RENDER_TARGETS[1] and G_RENDER_TARGETS[1][1]

    -- Setup text targets and their transposition shifts
    local text_targets = {}

    if G_RENDER_TARGETS[6] then
        table.insert(
            text_targets,
            {
                tr = G_RENDER_TARGETS[6][1],
                shift = musictheory.key_table[real_song_key] or 0,
                use_flats = musictheory.is_it_flat_table[real_song_key]
            }
        )
    end

    if G_RENDER_TARGETS[5] then
        table.insert(text_targets, {tr = G_RENDER_TARGETS[5][1], shift = 0, fixed=true, use_flats = false})
    end

    for _,row in ipairs(dynamic_table) do
        if row.type_id==4 and row.track_ptr and row.recipe_row then
            local pick=row.recipe_row.vst_choice
            text_targets[#text_targets+1]={tr=row.track_ptr,shift=pick.transpose,use_flats=pick.flat,bass=pick.bass}
        end
    end

    for i, value in ipairs(chord_table) do
        ptd_note_end_ppqpos = ptd_updating_start_ppqpos + value[3]

        if ptd_updating_start_ppqpos == 0 then
            ptd_measure_start_point = 0
        else
            ptd_measure_start_point = ptd_updating_start_ppqpos / G_ticks_per_measure
        end
        local change=value[4]:match("^=(.+)$") or value[4]:match("^%{.-[Kk]ey:%s*([A-G][#b]?)")
        if change and musictheory.key_table[change] then shift=musictheory.key_table[change]-origin end
        -- SKIP DRAWING TEXT FOR INLINE COMMANDS
        local ptd_chord_entry_to_text = value[4]
        if string.sub(ptd_chord_entry_to_text, 1, 1) == "=" then
            ptd_updating_start_ppqpos = ptd_note_end_ppqpos
            goto skip_text_gen
        end
        if i == 1 then
            ptd_first_run_start_point = ptd_measure_start_point
        end

        if ptd_note_end_ppqpos == 0 then
            ptd_measure_end_point = 0
        else
            ptd_measure_end_point = ptd_note_end_ppqpos / G_ticks_per_measure
        end

        local ptd_chord_entry_to_text = value[4]
        if ptd_chord_entry_to_text == "-" then
            ptd_chord_entry_to_text = "Rest"
        end

        if tr_nns then
            local m_item = reaper.CreateNewMIDIItemInProj(tr_nns, ptd_measure_start_point, ptd_measure_end_point, true)
            local t_pos = reaper.GetMediaItemInfo_Value(m_item, "D_POSITION")
            local t_len = reaper.GetMediaItemInfo_Value(m_item, "D_LENGTH")
            local text_item = reaper.AddMediaItemToTrack(tr_nns)
            add(tr_nns,text_item)
            reaper.SetMediaItemInfo_Value(text_item, "D_POSITION", t_pos)
            reaper.SetMediaItemInfo_Value(text_item, "D_LENGTH", t_len)
            reaper.DeleteTrackMediaItem(tr_nns, m_item)
            reaper.ULT_SetMediaItemNote(text_item, ptd_chord_entry_to_text)
        end

        -- 2. Letter Charts (Loops through Active Types 4, 5, and 6)
        for _, tgt in ipairs(text_targets) do
            local m_item = reaper.CreateNewMIDIItemInProj(tgt.tr, ptd_measure_start_point, ptd_measure_end_point, true)
            local t_pos = reaper.GetMediaItemInfo_Value(m_item, "D_POSITION")
            local t_len = reaper.GetMediaItemInfo_Value(m_item, "D_LENGTH")
            local text_item = reaper.AddMediaItemToTrack(tgt.tr)
            add(tgt.tr,text_item)
            reaper.SetMediaItemInfo_Value(text_item, "D_POSITION", t_pos)
            reaper.SetMediaItemInfo_Value(text_item, "D_LENGTH", t_len)
            reaper.DeleteTrackMediaItem(tgt.tr, m_item)

            local raw=ptd_chord_entry_to_text
            if tgt.bass then raw=raw:match("/([b#]?[1-7])$") or raw:match("^([b#]?[1-7])") or raw end
            local function name(s)
                local degree,tail=s:match("^([b#]?[1-7])(.*)$")
                if not degree then return s end
                local pc=(musictheory.root_table[degree]+tgt.shift+(tgt.fixed and 0 or shift))%12
                local flat=degree:sub(1,1)=="b" or (degree:sub(1,1)~="#" and tgt.use_flats)
                return config.playerName(pc,flat)..tail
            end
            local root,bass=raw:match("^(.-)/([b#]?[1-7])$")
            local final_text=root and name(root).."/"..name(bass) or name(raw)
            reaper.ULT_SetMediaItemNote(text_item, final_text)
        end

        ptd_text_item_count = ptd_text_item_count + 1
        ptd_updating_start_ppqpos = ptd_note_end_ppqpos
        ptd_last_end_point = ptd_measure_end_point

        ::skip_text_gen::
    end
    --[[
    if ptd_last_end_point <= ptd_first_run_start_point then
        ptd_last_end_point = ptd_first_run_start_point + 1
    end

    local tr_abs_grid = G_RENDER_TARGETS[7] and G_RENDER_TARGETS[7][1]
    local tr_rel_grid = G_RENDER_TARGETS[15] and G_RENDER_TARGETS[15][1]  ]]
    --    local tr_chords = G_SOURCE_INDICES[16] and dynamic_table[G_SOURCE_INDICES[16]].track_ptr
    --   local tr_chbass = G_SOURCE_INDICES[17] and dynamic_table[G_SOURCE_INDICES[17]].track_ptr
    --  local tr_bass = G_SOURCE_INDICES[20] and dynamic_table[G_SOURCE_INDICES[20]].track_ptr
    --[[
    local grid_midi =
        tr_abs_grid and reaper.CreateNewMIDIItemInProj(tr_abs_grid, ptd_first_run_start_point, ptd_last_end_point, true)
    local lead_midi =
        tr_rel_grid and reaper.CreateNewMIDIItemInProj(tr_rel_grid, ptd_first_run_start_point, ptd_last_end_point, true)
    local chords_midi =
        tr_chords and reaper.CreateNewMIDIItemInProj(tr_chords, ptd_first_run_start_point, ptd_last_end_point, true)
    local chbass_midi =
        tr_chbass and reaper.CreateNewMIDIItemInProj(tr_chbass, ptd_first_run_start_point, ptd_last_end_point, true)
    local bass_midi =
        tr_bass and reaper.CreateNewMIDIItemInProj(tr_bass, ptd_first_run_start_point, ptd_last_end_point, true)



    return ptd_text_item_count, lead_midi, chords_midi, bass_midi, chbass_midi, grid_midi
end
]]
    if ptd_last_end_point <= ptd_first_run_start_point then
        ptd_last_end_point = ptd_first_run_start_point + 1
    end

    local tr_abs_grid = G_RENDER_TARGETS[7] and G_RENDER_TARGETS[7][1]
    local tr_rel_grid = G_RENDER_TARGETS[15] and G_RENDER_TARGETS[15][1]

    -- ONLY pull the track pointer for Type 17 (N2N Master MIDI Source)
    local tr_chbass = G_SOURCE_INDICES[17] and dynamic_table[G_SOURCE_INDICES[17]].track_ptr

    local grid_midi =
        tr_abs_grid and reaper.CreateNewMIDIItemInProj(tr_abs_grid, ptd_first_run_start_point, ptd_last_end_point, true)
    local lead_midi =
        tr_rel_grid and reaper.CreateNewMIDIItemInProj(tr_rel_grid, ptd_first_run_start_point, ptd_last_end_point, true)

    -- LEGACY PATHS MADE DORMANT
    local chords_midi = nil
    local bass_midi = nil

    -- Create the single unified MIDI item
    local chbass_midi =
        tr_chbass and reaper.CreateNewMIDIItemInProj(tr_chbass, ptd_first_run_start_point, ptd_last_end_point, true)

    add(tr_abs_grid,grid_midi)
    add(tr_rel_grid,lead_midi)
    add(tr_chbass,chbass_midi)
    return ptd_text_item_count, lead_midi, chords_midi, bass_midi, chbass_midi, grid_midi, generated
end

-- _______________________________________________________________________ PLACE MIDI

-- _______________________________________________________________________ PLACE MIDI

-- _______________________________________________________________________ PLACE MIDI

function place_MIDI_data(
    pmd_text_item_count,
    pmd_lead_id,
    pmd_chords_id,
    pmd_bass_id,
    pmd_chbass_id,
    pmd_grid_id,
    dynamic_table,generated,harmonyGrid)
    local pmd_running_ppqpos_total = 0
    local stepChanges,stepSections={},{}
    local pmd_note_end_ppqpos = 0
    local pmd_error_log = ""

    local lead_item_first_take = pmd_lead_id and reaper.GetMediaItemTake(pmd_lead_id, 0)
    local chord_item_first_take = pmd_chords_id and reaper.GetMediaItemTake(pmd_chords_id, 0)
    local bass_item_first_take = pmd_bass_id and reaper.GetMediaItemTake(pmd_bass_id, 0)
    local chbass_item_first_take = pmd_chbass_id and reaper.GetMediaItemTake(pmd_chbass_id, 0)
    local grid_item_first_take = pmd_grid_id and reaper.GetMediaItemTake(pmd_grid_id, 0)

    -- Safely grab the track if it exists
    local tr_nns = G_RENDER_TARGETS[1] and G_RENDER_TARGETS[1][1]
    local current_text_item_idx = 0 -- NEW: Independent counter for text items
    for i, value in ipairs(chord_table) do
        local pmd_root, rel_root, bass_note, rel_bass = "", 0, 0, 0
        local chord_type = ""

        -- Safely get the item to color ONLY if the track exists
        local pmd_item_to_color = nil
        if tr_nns and string.sub(value[4], 1, 1) ~= "=" then
            if generated then
                pmd_item_to_color = (generated[tr_nns] or {})[current_text_item_idx+1]
            else
                pmd_item_to_color = reaper.GetTrackMediaItem(tr_nns, current_text_item_idx)
            end
            current_text_item_idx = current_text_item_idx + 1
        end

        -- ============================================================
        -- COMMAND PARSER
        -- ============================================================
        if string.sub(value[4], 1, 1) == "{" then
            local tag_content = value[4]
            if tag_content:match("^{%$") or not tag_content:match("^%{%s*[%a]+%s*:") then
                stepSections[pmd_running_ppqpos_total]=true
            end
            local _, _, new_key_str = string.find(tag_content, "[Kk]ey:%s*([%a#b]+)")
            if new_key_str and musictheory.key_table[new_key_str] then
                current_key = new_key_str
                keyshift = musictheory.key_table[current_key]
                stepChanges[#stepChanges+1]={pmd_running_ppqpos_total,keyshift}
            end
            local _, _, new_sw_str = string.find(tag_content, "Swing:%s*(%d+)")
            if new_sw_str and grid_item_first_take then
                local sw_val = tonumber(new_sw_str)
                if sw_val then
                    if sw_val < 0 then
                        sw_val = 0
                    end
                    if sw_val > 100 then
                        sw_val = 100
                    end
                    local ins_pos = pmd_running_ppqpos_total
                    if ins_pos > 0 then
                        ins_pos = ins_pos - 1
                    end
                    reaper.MIDI_InsertCC(grid_item_first_take, false, false, ins_pos, 176, 0, 119, sw_val)
                end
            end
        elseif string.sub(value[4], 1, 1) == "=" then
            -- NEW INLINE META COMMANDS (=90 or =Bb)
            local cmd = string.sub(value[4], 2)
            -- All tempo events are applied once, before item generation.
            if musictheory.key_table[cmd] then
                -- Process a mid-song Key Change!
                current_key = cmd
                keyshift = musictheory.key_table[current_key]
                stepChanges[#stepChanges+1]={pmd_running_ppqpos_total,keyshift}
            end
            pmd_note_end_ppqpos = pmd_running_ppqpos_total
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
        end
        -- ============================================================
        -- PARSING & ERROR LOGIC
        -- ============================================================
        if string.sub(value[4], 1, 1) == "-" then
            pmd_note_end_ppqpos = pmd_running_ppqpos_total + value[3]
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
            if pmd_item_to_color then
                reaper.SetMediaItemInfo_Value(
                    pmd_item_to_color,
                    "I_CUSTOMCOLOR",
                    reaper.ColorToNative(133, 133, 133) | 0x1000000
                )
            end
        elseif (string.sub(value[4], 1, 1) == "b" and musictheory.root_table[string.sub(value[4], 1, 2)] == nil) then
            pmd_note_end_ppqpos = pmd_running_ppqpos_total + value[3]
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
            if pmd_item_to_color then
                reaper.SetMediaItemInfo_Value(
                    pmd_item_to_color,
                    "I_CUSTOMCOLOR",
                    reaper.ColorToNative(0, 0, 0) | 0x1000000
                )
                reaper.ULT_SetMediaItemNote(pmd_item_to_color, "!!! ENTRY ERROR !!!")
            end
            pmd_root = "-"
        elseif (string.sub(value[4], 1, 1) == "#" and musictheory.root_table[string.sub(value[4], 1, 2)] == nil) then
            pmd_note_end_ppqpos = pmd_running_ppqpos_total + value[3]
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
            if pmd_item_to_color then
                reaper.SetMediaItemInfo_Value(
                    pmd_item_to_color,
                    "I_CUSTOMCOLOR",
                    reaper.ColorToNative(0, 0, 0) | 0x1000000
                )
                reaper.ULT_SetMediaItemNote(pmd_item_to_color, "!!! ENTRY ERROR !!!")
            end
            pmd_root = "-"
        elseif
            (musictheory.root_table[string.sub(value[4], 1, 1)] == nil and string.sub(value[4], 1, 1) ~= "{" and
                string.sub(value[4], 1, 1) ~= "b" and
                string.sub(value[4], 1, 1) ~= "#")
         then
            pmd_note_end_ppqpos = pmd_running_ppqpos_total + value[3]
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
            if pmd_item_to_color then
                reaper.SetMediaItemInfo_Value(
                    pmd_item_to_color,
                    "I_CUSTOMCOLOR",
                    reaper.ColorToNative(0, 0, 0) | 0x1000000
                )
                reaper.ULT_SetMediaItemNote(pmd_item_to_color, "!!! ENTRY ERROR !!!")
            end
            pmd_root = "-"
        elseif
            (musictheory.root_table[string.sub(value[4], 1, 1)] == nil and string.sub(value[4], 1, 1) ~= "b" and
                string.sub(value[4], 1, 1) ~= "#")
         then
            -- MARKERS
            pmd_note_end_ppqpos = pmd_running_ppqpos_total + 0
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
            local raw = tostring(value[4] or "")
            local marker_name = raw:match("{%$(.-)%$}") or raw:match("{(.-)}") or raw
            marker_name = marker_name:gsub("^%s*", ""):gsub("%s*$", ""):gsub("%$$", "")
            table.insert(G_region_table, {value.sectionTick or pmd_running_ppqpos_total, marker_name})

            -- Smart Forward-Crawl for Colors

            local color_root = nil
            for search_idx = i + 1, #chord_table do
                local future_val = chord_table[search_idx] and chord_table[search_idx][4]
                -- Stop searching as soon as we hit a non-marker AND non-command item!
                if future_val and not future_val:match("^{") and not future_val:match("^=") then
                    if future_val == "-" then
                        color_root = "REST"
                    else
                        local first_char = string.sub(future_val, 1, 1)
                        if first_char == "b" or first_char == "#" then
                            color_root = string.sub(future_val, 1, 2)
                        else
                            color_root = first_char
                        end
                    end
                    break
                end
            end

            if pmd_item_to_color and color_root then
                if color_root == "REST" then
                    reaper.SetMediaItemInfo_Value(
                        pmd_item_to_color,
                        "I_CUSTOMCOLOR",
                        reaper.ColorToNative(133, 133, 133) | 0x1000000
                    )
                else
                    local color_table = musictheory.root_colors[color_root]
                    if color_table then
                        reaper.SetMediaItemInfo_Value(
                            pmd_item_to_color,
                            "I_CUSTOMCOLOR",
                            reaper.ColorToNative(color_table[1], color_table[2], color_table[3]) | 0x1000000
                        )
                    end
                end
            end
        else
            -- NORMAL CHORD PROCESSING
            if string.sub(value[4], 1, 1) == "b" or string.sub(value[4], 1, 1) == "#" then
                pmd_root = musictheory.root_table[string.sub(value[4], 1, 2)]
                chord_type = string.sub(value[4], 3, string.len(value[4]))
                if pmd_item_to_color then
                    local color_table = musictheory.root_colors[string.sub(value[4], 1, 2)]
                    reaper.SetMediaItemInfo_Value(
                        pmd_item_to_color,
                        "I_CUSTOMCOLOR",
                        reaper.ColorToNative(color_table[1], color_table[2], color_table[3]) | 0x1000000
                    )
                end
            else
                pmd_root = musictheory.root_table[string.sub(value[4], 1, 1)]
                chord_type = string.sub(value[4], 2, string.len(value[4]))
                if pmd_item_to_color then
                    local color_table = musictheory.root_colors[string.sub(value[4], 1, 1)]
                    reaper.SetMediaItemInfo_Value(
                        pmd_item_to_color,
                        "I_CUSTOMCOLOR",
                        reaper.ColorToNative(color_table[1], color_table[2], color_table[3]) | 0x1000000
                    )
                end
            end

            -----------------------------------------------------------------

            if string.find(chord_type, "/") then
                local _, slash_end = string.find(chord_type, "/")
                local bass_str = string.sub(chord_type, slash_end + 1)
                chord_type = string.sub(chord_type, 1, slash_end - 1)
                bass_note = musictheory.root_table[bass_str]
            else
                bass_note = pmd_root
            end

            if chord_type == "" then
                chord_type = "z"
            end

            -- PREPARE FOR PERFECT INVERSION MATH
            local processing_keyshift = G_render_mode==0 and 0 or musictheory.key_table[current_key] or musictheory.key_table[processing_key] or 0
            local real_keyshift = musictheory.key_table[real_song_key] or 0

            -- Calculate absolute roots for perfect voicing boundaries
            local abs_root = (pmd_root + processing_keyshift) % 12
            local abs_bass = (bass_note + processing_keyshift) % 12

            -- Source MIDI follows processing_key. Each grid has its own fixed
            -- destination key before the spectrum expands notes across octaves.
            local absolute_grid_shift = real_keyshift - processing_keyshift
            local relative_grid_shift = -processing_keyshift

            pmd_note_end_ppqpos = pmd_running_ppqpos_total + value[3]
            tiny_table_of_chord_tones = musictheory.type_table[chord_type]

            if tiny_table_of_chord_tones == nil then
                if pmd_item_to_color then
                    reaper.SetMediaItemInfo_Value(
                        pmd_item_to_color,
                        "I_CUSTOMCOLOR",
                        reaper.ColorToNative(0, 0, 0) | 0x1000000
                    )
                    reaper.ULT_SetMediaItemNote(pmd_item_to_color, "!!! ENTRY ERROR !!!")
                end
                pmd_running_ppqpos_total = pmd_note_end_ppqpos
            else
                -- GROOVE + VELOCITY LOGIC
                local start_qn_project = harmonyGrid and pmd_running_ppqpos_total/960 or 0
                if grid_item_first_take then
                    start_qn_project = reaper.MIDI_GetProjQNFromPPQPos(grid_item_first_take, pmd_running_ppqpos_total)
                end

                local start_bar_pos_qn = start_qn_project % 4
                local start_step_idx = math.floor(start_bar_pos_qn * 8) + 1
                if start_step_idx < 1 then
                    start_step_idx = 1
                end
                if start_step_idx > 32 then
                    start_step_idx = 1
                end

                -- Match the JSFX groove range: +/- 0.125 QN (one 32nd note).
                local start_ticks_shift = math.floor((groove_data[start_step_idx] or 0.0) * (G_ticks_per_measure / 8))

                local end_qn_project = harmonyGrid and pmd_note_end_ppqpos/960 or 0
                if grid_item_first_take then
                    end_qn_project = reaper.MIDI_GetProjQNFromPPQPos(grid_item_first_take, pmd_note_end_ppqpos)
                end

                local end_bar_pos_qn = end_qn_project % 4
                local end_step_idx = math.floor(end_bar_pos_qn * 8) + 1
                if end_step_idx < 1 then
                    end_step_idx = 1
                end
                if end_step_idx > 32 then
                    end_step_idx = 1
                end

                local end_ticks_shift = math.floor((groove_data[end_step_idx] or 0.0) * (G_ticks_per_measure / 8))

                local final_start = pmd_running_ppqpos_total + start_ticks_shift
                local raw_end = pmd_note_end_ppqpos + end_ticks_shift

                local grooved_duration = raw_end - final_start

                -- A tiny 10-tick gap to separate chords (keeps notes long and legato!)
                local trim_amount = 10
                if grooved_duration <= 20 then
                    trim_amount = math.floor(grooved_duration * 0.1)
                end

                local final_end = raw_end - trim_amount

                --[[
                local final_start = pmd_running_ppqpos_total + start_ticks_shift
                local raw_end = pmd_note_end_ppqpos + end_ticks_shift

                local grooved_duration = raw_end - final_start
                local trim_amount = math.floor(G_ticks_per_measure / 32)

                if grooved_duration <= (trim_amount * 2) then
                    trim_amount = math.floor(grooved_duration * 0.3)
                end

                local final_end = raw_end - trim_amount
   ]]
                if final_start < 0 then
                    final_start = 0
                end
                if final_end <= final_start then
                    final_end = final_start + 1
                end

                for _, v in pairs(tiny_table_of_chord_tones) do
                    local chan = 1
                    local vel, vel_bass = 80, 90
                    local is_dim = string.find(chord_type, "dim")

                    if v == 0 then
                        vel = 89
                    elseif v == 1 or v == 2 then
                        vel = 88
                    elseif v == 3 or v == 4 then
                        vel = 87
                    elseif v == 5 then
                        vel = 86
                    elseif v == 6 then
                        vel = is_dim and 85 or 86
                    elseif v == 7 or v == 8 then
                        vel = 85
                    elseif v == 9 then
                        vel = is_dim and 83 or 84
                    elseif v >= 10 then
                        vel = 83
                    end

                    -- Generate perfectly tuned Absolute pitch first

                    local pitch = (v + abs_root > 10) and (60 + abs_root + v - 12) or (60 + abs_root + v)

                    local rel_grid_pitch = pitch + relative_grid_shift
                    if harmonyGrid then config.directHarmony.note(harmonyGrid,value,final_start,final_end,rel_grid_pitch,chan,vel) end

                    if chord_item_first_take then
                        reaper.MIDI_InsertNote(chord_item_first_take, 0, 0, final_start, final_end, chan, pitch, vel)
                    end
                    if chbass_item_first_take then
                        reaper.MIDI_InsertNote(chbass_item_first_take, 0, 0, final_start, final_end, chan, pitch, vel)
                    end

                    -- Explicitly populate BOTH grids!
                    if grid_item_first_take then
                        reaper.MIDI_InsertNote(grid_item_first_take, 0, 0, final_start, final_end, chan, pitch + absolute_grid_shift, vel)
                    end
                    if lead_item_first_take then
                        reaper.MIDI_InsertNote(
                            lead_item_first_take,
                            0,
                            0,
                            final_start,
                            final_end,
                            chan,
                            rel_grid_pitch,
                            vel
                        )
                    end

                    if v == 0 then
                        local bp = (v + abs_root > 10) and (60 + abs_bass + v - 36) or (60 + abs_bass + v - 24)
                        local rel_grid_bp = bp + relative_grid_shift
                        if harmonyGrid then config.directHarmony.note(harmonyGrid,value,final_start,final_end,rel_grid_bp,chan,vel_bass) end

                        if bass_item_first_take then
                            reaper.MIDI_InsertNote(
                                bass_item_first_take,
                                0,
                                0,
                                final_start,
                                final_end,
                                chan,
                                bp,
                                vel_bass
                            )
                        end
                        if chbass_item_first_take then
                            reaper.MIDI_InsertNote(
                                chbass_item_first_take,
                                0,
                                0,
                                final_start,
                                final_end,
                                chan,
                                bp,
                                vel_bass
                            )
                        end

                        -- Explicitly populate BOTH grids with bass!
                        if grid_item_first_take then
                            reaper.MIDI_InsertNote(
                                grid_item_first_take,
                                0,
                                0,
                                final_start,
                                final_end,
                                chan,
                                bp + absolute_grid_shift,
                                vel_bass
                            )
                        end
                        if lead_item_first_take then
                            reaper.MIDI_InsertNote(
                                lead_item_first_take,
                                0,
                                0,
                                final_start,
                                final_end,
                                chan,
                                rel_grid_bp,
                                vel_bass
                            )
                        end
                    end
                end
            end
            pmd_running_ppqpos_total = pmd_note_end_ppqpos
        end
    end

    -- SAFE COLOR COPYING FOR ALL TEXT TRACKS
    local tr_source = G_RENDER_TARGETS[1] and G_RENDER_TARGETS[1][1]
    local dest_types = {4, 5, 6} -- Target the 3 Letter Chart types

    if tr_source then
        local item_count = generated and #(generated[tr_source] or {}) or reaper.CountTrackMediaItems(tr_source)
        for _, d_type in ipairs(dest_types) do
            for _,tr_dest in ipairs(G_RENDER_TARGETS[d_type] or {}) do
                for i = 0, item_count - 1 do
                    local item_src = generated and (generated[tr_source] or {})[i+1] or (not generated and reaper.GetTrackMediaItem(tr_source, i))
                    if item_src then
                        local color = reaper.GetMediaItemInfo_Value(item_src, "I_CUSTOMCOLOR")
                        local item_dst = generated and (generated[tr_dest] or {})[i+1] or (not generated and reaper.GetTrackMediaItem(tr_dest, i))
                        if item_dst then
                            reaper.SetMediaItemInfo_Value(item_dst, "I_CUSTOMCOLOR", color)
                        end
                    end
                end
            end
        end
    end

    return pmd_error_log, pmd_running_ppqpos_total, grid_item_first_take, lead_item_first_take, stepChanges, stepSections
end

function Get_Stretched_ABCD_Index(phrase_idx, total_phrases)
    if total_phrases <= 1 then
        return 0 -- A
    elseif total_phrases == 2 then
        return phrase_idx -- A B
    elseif total_phrases == 3 then
        return phrase_idx -- A B C
    elseif total_phrases == 4 then
        return phrase_idx -- A B C D
    elseif total_phrases == 5 then
        local map = {0, 0, 1, 2, 3} -- A A B C D
        return map[phrase_idx + 1]
    elseif total_phrases == 6 then
        local map = {0, 0, 1, 2, 2, 3} -- A A B C C D
        return map[phrase_idx + 1]
    elseif total_phrases == 7 then
        local map = {0, 0, 1, 1, 2, 2, 3} -- A A B B C C D
        return map[phrase_idx + 1]
    elseif total_phrases == 8 then
        local map = {0, 0, 0, 1, 2, 2, 2, 3} -- A A A B C C C D
        return map[phrase_idx + 1]
    else
        local t = phrase_idx / (total_phrases - 1)

        if t < 0.30 then
            return 0 -- A
        elseif t < 0.50 then
            return 1 -- B
        elseif t < 0.80 then
            return 2 -- C
        else
            return 3 -- D
        end
    end
end

-- =========================================================
-- DRUM CONDUCTOR HELPERS v4 (Final Corrections)
-- =========================================================

-- 1. VISUAL LOOKUP (Colors & Names for Text Items)
function Get_Drum_Visuals(pc)
    local name = "Section"
    local r, g, b = 0.7, 0.7, 0.7

    if pc == 24 then
        name = "Count-In"
        r, g, b = 0.3, 0.3, 0.3
    elseif pc >= 15 and pc <= 18 then
        name = "Turn-" .. string.char(65+pc-15)
        r, g, b = 1.0, 0.64, 0.25
    elseif pc >= 32 and pc <= 35 then
        local letter = string.char(64 + (pc - 31))
        name = "Intro-" .. letter
        r, g, b = 0.2, 1.0, 1.0
    elseif pc >= 36 and pc <= 39 then
        local letter = string.char(64 + (pc - 35))
        name = "Verse 1-" .. letter
        r, g, b = 0.4, 0.6, 1.0
    elseif pc >= 40 and pc <= 43 then
        local letter = string.char(64 + (pc - 39))
        name = "Verse 2-" .. letter
        r, g, b = 0.4, 0.6, 1.0
    elseif pc >= 44 and pc <= 47 then
        local letter = string.char(64 + (pc - 43))
        name = "Verse 3-" .. letter
        r, g, b = 0.4, 0.6, 1.0
    elseif pc >= 48 and pc <= 51 then
        local letter = string.char(64 + (pc - 47))
        name = "Pre 1-" .. letter
        r, g, b = 0.7, 0.4, 1.0
    elseif pc >= 52 and pc <= 55 then
        local letter = string.char(64 + (pc - 51))
        name = "Pre 2-" .. letter
        r, g, b = 0.7, 0.4, 1.0
    elseif pc >= 56 and pc <= 59 then
        local letter = string.char(64 + (pc - 55))
        name = "Pre 3-" .. letter
        r, g, b = 0.7, 0.4, 1.0
    elseif pc >= 60 and pc <= 63 then
        local letter = string.char(64 + (pc - 59))
        name = "Chorus 1-" .. letter
        r, g, b = 1.0, 0.4, 0.4
    elseif pc >= 64 and pc <= 67 then
        local letter = string.char(64 + (pc - 63))
        name = "Chorus 2-" .. letter
        r, g, b = 1.0, 0.4, 0.4
    elseif pc >= 68 and pc <= 71 then
        local letter = string.char(64 + (pc - 67))
        name = "Chorus 3-" .. letter
        r, g, b = 1.0, 0.4, 0.4
    elseif pc >= 72 and pc <= 75 then
        local letter = string.char(64 + (pc - 71))
        name = "Bridge-" .. letter
        r, g, b = 1.0, 0.9, 0.2
    elseif pc >= 76 and pc <= 79 then
        local letter = string.char(64 + (pc - 75))
        name = "Solo-" .. letter
        r, g, b = 0.8, 0.5, 0.9
    elseif pc >= 80 and pc <= 83 then
        local letter = string.char(64 + (pc - 79))
        name = "Outro-" .. letter
        r, g, b = 0.5, 0.8, 0.7
    end

    return name, r, g, b
end

-- 2. SELECTIVE CLEANUP - Only remove our PC stamps (24-83)
-- 2. SELECTIVE CLEANUP - Optimized
function Clean_Drum_Track(track)
    if not track then
        return
    end

    local r = reaper
    local item_count = r.CountTrackMediaItems(track)
    if item_count == 0 then
        return
    end

    -- Valid PC range that we manage (24-83)
    local valid_pcs = {}
    for i = 24, 83 do
        valid_pcs[i] = true
    end

    for i = item_count - 1, 0, -1 do
        local item = r.GetTrackMediaItem(track, i)
        local should_delete = false

        -- Check for text labels first (faster than MIDI parsing)
        local _, notes = r.GetSetMediaItemInfo_String(item, "P_NOTES", "", false)

        local _,turn_tag=r.GetSetMediaItemInfo_String(item,"P_EXT:N2N:TurnCue","",false)
        if turn_tag=="1" or (notes ~= "" and notes:match("^Drums ")) then
            should_delete = true
        else
            -- Only check MIDI if no text match
            local take = r.GetActiveTake(item)
            if take and r.TakeIsMIDI(take) then
                -- Check first CC only - assume PC is first event
                local _, _, cccnt, _ = r.MIDI_CountEvts(take)
                if cccnt > 0 then
                    local _, _, _, _, msgtype, _, msg2, _ = r.MIDI_GetCC(take, 0)
                    if msgtype >= 0xC0 and msgtype <= 0xCF and valid_pcs[msg2] then
                        should_delete = true
                    end
                end
            end
        end

        if should_delete then
            r.DeleteTrackMediaItem(track, item)
        end
    end
end

-- 3. MAP REGION TO PC
function Parse_Region_To_PC(name)
    if not name or name == "" then
        return nil
    end
    local map = {
        ["Intro"] = 11,
        ["Verse"] = 21,
        ["Pre"] = 31,
        ["Chorus"] = 41,
        ["Bridge"] = 51,
        ["Outro"] = 61,
        ["Minimal"] = 71,
        ["Hit"] = 71,
        ["Fill"] = 81
    }

    arpmap = {
        ["Intro"] = 8,
        ["Verse"] = 16,
        ["Pre"] = 24,
        ["Chorus"] = 32,
        ["Bridge"] = 40,
        ["Outro"] = 48
    }
    local base_pc = nil
    for key, pc in pairs(map) do
        if name:find(key) then
            base_pc = pc
            break
        end
    end
    if not base_pc then
        return nil
    end
    local var = tonumber(name:match("%d+")) or 1
    if var < 1 then
        var = 1
    end
    if var > 7 then
        var = 7
    end
    return base_pc + (var - 1)
end

-- 3. MAP REGION NAME TO BASE PC
function Parse_Region_To_Base_PC(name)
    if not name or name == "" then
        return nil
    end

    local upper = string.upper(name)

    -- Support the explicit '#' symbol or the word 'count'
    if upper == "#" or upper == "{#}" or upper:find("COUNT") or upper:find("OFF") then
        return 24
    elseif upper=="T" or upper=="TURN" or upper=="TURNAROUND" then
        return 15
    elseif upper:find("INTRO") or upper:find("INTERLUDE") or upper:match("^I%d*$") or upper:match("^IN%d*$") then
        return 32
    elseif upper:find("VERSE") or upper:match("^V%d*$") then
        local instance = tonumber(name:match("%d+")) or 1
        return 36 + (instance == 1 and 0 or (instance == 2 and 4 or 8))
    elseif upper:find("PRE") or upper:match("^P%d*$") or upper:match("^PC%d*$") then
        local instance = tonumber(name:match("%d+")) or 1
        return 48 + (instance == 1 and 0 or (instance == 2 and 4 or 8))
    elseif upper:find("CHORUS") or upper:match("^C%d*$") then
        local instance = tonumber(name:match("%d+")) or 1
        return 60 + (instance == 1 and 0 or (instance == 2 and 4 or 8))
    elseif upper:find("BRIDGE") or upper:match("^B%d*$") then
        return 72
    elseif upper:find("SOLO") or upper:match("^S%d*$") then
        return 76
    elseif upper:find("OUTRO") or upper:find("CODA") or upper:match("^O%d*$") then
        return 80
    else
        return nil -- Unrecognized words carry the previous groove gracefully
    end
end

-- 4. INSERT TRIGGER & TEXT (Text = 1 bar, Pattern = 4 bars)
function Insert_Drum_Trigger(track, time_pos, pc_val)
    local r = reaper

    -- MIDI EARLY (8th note early = 0.5 QN)
    local midi_qn = r.TimeMap2_timeToQN(0, time_pos) - 0.5
    if midi_qn < 0 then
        midi_qn = 0
    end

    local midi_time = r.TimeMap2_QNToTime(0, midi_qn)
    local end_time = r.TimeMap2_QNToTime(0, midi_qn + 1.0)

    local m_item = r.CreateNewMIDIItemInProj(track, midi_time, end_time, false)
    local m_take = r.GetActiveTake(m_item)
    if m_take then
        local ppq = r.MIDI_GetPPQPosFromProjTime(m_take, midi_time)
        if pc_val>=15 and pc_val<=18 then
            r.GetSetMediaItemInfo_String(m_item,"P_EXT:N2N:TurnCue","1",true)
        end
        r.MIDI_InsertCC(m_take, false, false, ppq, 0xC0, 15, pc_val, 0)
        r.MIDI_Sort(m_take)
    end

    -- TEXT LABEL - Only 1 bar long
    local section_name, rr, gg, bb = Get_Drum_Visuals(pc_val)
    local label = "Drums " .. section_name

    -- Text item spans 1 bar (changed from 4)
    local start_qn = r.TimeMap2_timeToQN(0, time_pos)
    local end_qn = start_qn + 4 -- 1 bar instead of 4
    local end_time_text = r.TimeMap2_QNToTime(0, end_qn)

    local t_item = r.AddMediaItemToTrack(track)
    if t_item then
        r.SetMediaItemInfo_Value(t_item, "D_POSITION", time_pos)
        r.SetMediaItemInfo_Value(t_item, "D_LENGTH", end_time_text - time_pos)
        r.GetSetMediaItemInfo_String(t_item, "P_NAME", label, true)
        r.GetSetMediaItemInfo_String(t_item, "P_NOTES", label, true)

        local native_color =
            r.ColorToNative(math.floor(rr * 255), math.floor(gg * 255), math.floor(bb * 255)) | 0x1000000
        r.SetMediaItemInfo_Value(t_item, "I_CUSTOMCOLOR", native_color)
    end
end

function Generate_Drum_Conductor_For_Track(drum_track)
    local r = reaper
    if not drum_track then
        return
    end

    Clean_Drum_Track(drum_track)

    local _, num_markers, num_regions = r.CountProjectMarkers(0)
    local total = num_markers + num_regions

    local first_region_pos = nil
    local last_region_end = 0
    local has_region_at_zero = false

    for i = 0, total - 1 do
        local _, isrgn, pos, rgnend = config.regions.enum(0,i)
        if isrgn then
            if first_region_pos == nil or pos < first_region_pos then
                first_region_pos = pos
            end
            if rgnend > last_region_end then
                last_region_end = rgnend
            end
            if pos <= 0.01 then
                has_region_at_zero = true
            end
        end
    end

    if G_DRUM_CUE_PLACEMENT == "On/Off" then
        if not has_region_at_zero then
            Insert_Drum_Trigger(drum_track, 0.0, 0)
        end

        if first_region_pos ~= nil then
            Insert_Drum_Trigger(drum_track, first_region_pos, 26)
        end

        if last_region_end > 0 then
            Insert_Drum_Trigger(drum_track, last_region_end, 0)
        end

        r.UpdateArrange()
        return
    end

    if not has_region_at_zero then
        Insert_Drum_Trigger(drum_track, 0.0, 24)
    end

    for i = 0, total - 1 do
        local _, isrgn, pos, rgnend, name = config.regions.enum(0,i)
        if isrgn then
            local base_pc = Parse_Region_To_Base_PC(name)

            if base_pc then
                if G_DRUM_CUE_PLACEMENT == "Every Section" then
                    Insert_Drum_Trigger(drum_track, pos, base_pc)
                elseif G_DRUM_CUE_PLACEMENT == "Every 4 Bars" then
                    local start_qn = r.TimeMap2_timeToQN(0, pos)
                    local end_qn = r.TimeMap2_timeToQN(0, rgnend)
                    local length_qn = end_qn - start_qn
                    local num_phrases = math.ceil(length_qn / 16)

                    for phrase = 0, num_phrases - 1 do
                        local phrase_start_qn = start_qn + (phrase * 16)
                        if phrase_start_qn >= end_qn then
                            break
                        end
                        local pattern_index = Get_Stretched_ABCD_Index(phrase, num_phrases)
                        local pc_val = base_pc + pattern_index
                        local phrase_time = r.TimeMap2_QNToTime(0, phrase_start_qn)
                        Insert_Drum_Trigger(drum_track, phrase_time, pc_val)
                    end
                end
            end
        end
    end

    if last_region_end > 0 then
        Insert_Drum_Trigger(drum_track, last_region_end, 24)
    end

    r.UpdateArrange()
end

-- HELPER: Find ALL tracks with N2N Drum Arranger FX
function Find_All_Tracks_With_Drum_FX()
    local r = reaper
    local target_fx = "N2N Drum Arranger"
    local matching_tracks = {}

    local track_count = r.CountTracks(0)
    for i = 0, track_count - 1 do
        local tr = r.GetTrack(0, i)
        local fx_count = r.TrackFX_GetCount(tr)

        for fx = 0, fx_count - 1 do
            local retval, buf = r.TrackFX_GetFXName(tr, fx, "")
            if retval and buf then
                local normalized = buf:lower()
                if normalized:find("n2n drum arranger",1,true) or normalized:find("n2n rhythm",1,true) then
                    table.insert(matching_tracks, tr)
                    break -- Found it on this track, move to next track
                end
            end
        end
    end
    return matching_tracks
end

-- 6. PROCESS ALL N2N DRUM ARRANGER TRACKS
function Generate_Drum_Conductor_All()
    local r = reaper
    local tracks = Find_All_Tracks_With_Drum_FX()

    for _, track in ipairs(tracks) do
        Generate_Drum_Conductor_For_Track(track)
    end

    r.UpdateArrange()
end

-- 1. PARSE REGION TO ARP PC (using arpmap)
function Parse_Region_To_Arp_PC(name)
    return Parse_Region_To_Base_PC(name)
end

-- 2. GET ARP VISUALS (colors/names for the Arp track)
function Get_Arp_Visuals(pc)
    return Get_Drum_Visuals(pc)
end

-- 3. INSERT ARP TRIGGER (similar to drum trigger but with arp-specific visuals)
function Insert_Arp_Trigger(track, time_pos, pc_val)
    local r = reaper

    -- MIDI timing (8th note early = 0.5 QN)
    local midi_qn = r.TimeMap2_timeToQN(0, time_pos) - 0.5
    if midi_qn < 0 then
        midi_qn = 0
    end

    local midi_time = r.TimeMap2_QNToTime(0, midi_qn)
    local end_time = r.TimeMap2_QNToTime(0, midi_qn + 1.0)

    -- Create MIDI item with Program Change
    local m_item = r.CreateNewMIDIItemInProj(track, midi_time, end_time, false)
    local m_take = r.GetActiveTake(m_item)
    if m_take then
        local ppq = r.MIDI_GetPPQPosFromProjTime(m_take, midi_time)
        -- Program Change on channel 1 (0xC0), value pc_val
        r.MIDI_InsertCC(m_take, false, false, ppq, 0xC0, 15, pc_val, 0)
        r.MIDI_Sort(m_take)
    end

    -- INSERT VISUAL TEXT LABEL
    local section_name, rr, gg, bb = Get_Arp_Visuals(pc_val)
    local label = "Arp " .. section_name

    local start_qn = r.TimeMap2_timeToQN(0, time_pos)
    local end_qn = start_qn + 4
    local end_time_label = r.TimeMap2_QNToTime(0, end_qn)

    local t_item = r.AddMediaItemToTrack(track)
    if t_item then
        r.SetMediaItemInfo_Value(t_item, "D_POSITION", time_pos)
        r.SetMediaItemInfo_Value(t_item, "D_LENGTH", end_time_label - time_pos)

        r.GetSetMediaItemInfo_String(t_item, "P_NAME", label, true)
        r.GetSetMediaItemInfo_String(t_item, "P_NOTES", label, true)

        local native_color =
            r.ColorToNative(math.floor(rr * 255), math.floor(gg * 255), math.floor(bb * 255)) | 0x1000000
        r.SetMediaItemInfo_Value(t_item, "I_CUSTOMCOLOR", native_color)
    end
end

-- 4. CLEAN ARP TRACK (similar to Clean_Drum_Track)
function Clean_Arp_Track(track)
    if not track then
        return
    end
    local r = reaper
    local item_count = r.CountTrackMediaItems(track)

    for i = item_count - 1, 0, -1 do
        local item = r.GetTrackMediaItem(track, i)
        local should_delete = false

        -- Check for Arp text labels
        local _, name = r.GetSetMediaItemInfo_String(item, "P_NAME", "", false)
        local _, notes = r.GetSetMediaItemInfo_String(item, "P_NOTES", "", false)

        if notes ~= "" and notes:match("^Arp ") then
            should_delete = true
        elseif
            name and
                (name:match("^Arp") or name:match("^Intro") or name:match("^Verse") or name:match("^Pre") or
                    name:match("^Chorus") or
                    name:match("^Bridge") or
                    name:match("^Outro") or
                    name:match("^Off"))
         then
            should_delete = true
        else
            -- Check for MIDI PC messages
            local take = r.GetActiveTake(item)
            if take and r.TakeIsMIDI(take) then
                local _, _, cccnt, _ = r.MIDI_CountEvts(take)
                for j = 0, cccnt - 1 do
                    local _, _, _, _, msgtype, _, msg2, _ = r.MIDI_GetCC(take, j)
                    if (msgtype >= 0xC0 and msgtype <= 0xCF) then
                        should_delete = true
                        break
                    end
                end
            end
        end

        if should_delete then
            r.DeleteTrackMediaItem(track, item)
        end
    end
end

function Generate_Arp_Conductor(arp_track)
    local r = reaper
    Clean_Arp_Track(arp_track)

    local _, num_markers, num_regions = r.CountProjectMarkers(0)
    local total = num_markers + num_regions

    local first_region_pos = nil
    local last_region_end = 0
    local has_region_at_zero = false

    for i = 0, total - 1 do
        local _, isrgn, pos, rgnend = config.regions.enum(0,i)
        if isrgn then
            if first_region_pos == nil or pos < first_region_pos then
                first_region_pos = pos
            end
            if rgnend > last_region_end then
                last_region_end = rgnend
            end
            if pos <= 0.01 then
                has_region_at_zero = true
            end
        end
    end

    if G_ARP_CUE_PLACEMENT == "On/Off" then
        if not has_region_at_zero then
            Insert_Arp_Trigger(arp_track, 0.0, 0)
        end

        if first_region_pos ~= nil then
            Insert_Arp_Trigger(arp_track, first_region_pos, 1) -- default ARP cue
        end

        if last_region_end > 0 then
            Insert_Arp_Trigger(arp_track, last_region_end, 0)
        end

        r.UpdateArrange()
        return
    end

    if not has_region_at_zero then
        Insert_Arp_Trigger(arp_track, 0.0, 0)
    end

    for i = 0, total - 1 do
        local _, isrgn, pos, rgnend, name = config.regions.enum(0,i)
        if isrgn then
            if G_ARP_CUE_PLACEMENT == "Every Section" then
                local pc = Parse_Region_To_Arp_PC(name)
                if pc then
                    Insert_Arp_Trigger(arp_track, pos, pc)
                end
            elseif G_ARP_CUE_PLACEMENT == "Every 4 Bars" then
                local base_pc = Parse_Region_To_Arp_PC(name)
                if base_pc then
                    local start_qn = r.TimeMap2_timeToQN(0, pos)
                    local end_qn = r.TimeMap2_timeToQN(0, rgnend)
                    local length_qn = end_qn - start_qn
                    local num_phrases = math.ceil(length_qn / 16)

                    for phrase = 0, num_phrases - 1 do
                        local phrase_start_qn = start_qn + (phrase * 16)
                        if phrase_start_qn >= end_qn then
                            break
                        end

                        local pattern_index = Get_Stretched_ABCD_Index(phrase, num_phrases)
                        local pc_val = base_pc + pattern_index
                        local phrase_time = r.TimeMap2_QNToTime(0, phrase_start_qn)
                        Insert_Arp_Trigger(arp_track, phrase_time, pc_val)
                    end
                end
            end
        end
    end

    r.UpdateArrange()
end

-- Find ALL tracks containing N2N Arp FX
function Find_All_Tracks_With_Arp_FX()
    local r = reaper
    local target_fx = "N2N Arp"
    local arp_tracks = {} -- Table to hold all matching tracks

    local track_count = r.CountTracks(0)
    for i = 0, track_count - 1 do
        local tr = r.GetTrack(0, i)
        local fx_count = r.TrackFX_GetCount(tr)

        for fx = 0, fx_count - 1 do
            local retval, buf = r.TrackFX_GetFXName(tr, fx, "")
            if retval and buf then
                local normalized = buf:lower()
                local target_lower = target_fx:lower()

                if
                    normalized:find(target_fx, 1, true) or normalized:find(target_lower, 1, true) or
                        normalized:find("js: " .. target_lower, 1, true)
                 then
                    -- Add to table instead of returning immediately
                    table.insert(arp_tracks, tr)
                    break -- Found FX on this track, move to next track
                end
            end
        end
    end

    return arp_tracks -- Return table of all matching tracks
end

function place_special(plan)
    config.regions.begin(0,plan)
    -- Track instance counts for each region type
    local region_counts = {}

    -- 2. Use ipairs() to strictly guarantee timeline chronological order
    for i, v in ipairs(G_region_table) do
        local region_end = 0
        if G_region_table[i + 1] == nil then
            region_end = reaper.TimeMap2_QNToTime(0, final_ppqpos_total / 960)
        else
            region_end = reaper.TimeMap2_QNToTime(0, G_region_table[i + 1][1] / 960)
        end

        local the_regions_name = v[2]

        -- Check if this region type should be numbered

        local should_number = false
        local region_type_upper = string.upper(the_regions_name)
        local display_name = the_regions_name
        local base_color_name = the_regions_name

        -- Tiny helper function to keep the counter perfectly synced with explicit numbers
        local function update_section(base_name, num)
            base_color_name = base_name
            if num then
                local n = tonumber(num)
                -- If they typed C2, force the internal counter to catch up!
                if n and n > (region_counts[base_name] or 0) then
                    region_counts[base_name] = n
                end
                display_name = base_name .. " " .. num
            else
                region_counts[base_name] = (region_counts[base_name] or 0) + 1
                if region_counts[base_name] == 1 then
                    display_name = base_name -- Just "Chorus" for the first one
                else
                    display_name = base_name .. " " .. region_counts[base_name] -- "Chorus 2" for the next
                end
            end
        end

        -- 1. Expand reserved shorthands dynamically!
        if region_type_upper:match("^V%d*$") or region_type_upper == "VERSE" then
            update_section("Verse", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^C%d*$") or region_type_upper == "CHORUS" then
            update_section("Chorus", region_type_upper:match("%d+"))
        elseif
            region_type_upper:match("^P%d*$") or region_type_upper:match("^PC%d*$") or
                region_type_upper:match("^PRE[- ]?")
         then
            update_section("Pre-Chorus", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^B%d*$") or region_type_upper == "BRIDGE" then
            update_section("Bridge", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^O%d*$") or region_type_upper == "OUTRO" then
            update_section("Outro", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^I%d*$") or region_type_upper:match("^IN%d*$") or region_type_upper == "INTRO" then
            update_section("Intro", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^M%d*$") or region_type_upper == "MIDDLE 8" then
            update_section("Middle 8", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^R%d*$") or region_type_upper == "RAMP" then
            update_section("Ramp", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^D%d*$") or region_type_upper == "DROP" then
            update_section("Drop", region_type_upper:match("%d+"))
        elseif region_type_upper=="T" or region_type_upper=="TURN" or region_type_upper=="TURNAROUND" then
            display_name, base_color_name = "Turn", "Turn"
        elseif region_type_upper:match("^S%d*$") or region_type_upper == "SOLO" then
            update_section("Solo", region_type_upper:match("%d+"))
        elseif region_type_upper:match("^F%d*$") or region_type_upper == "FADEOUT" then
            update_section("Fadeout", region_type_upper:match("%d+"))
        elseif region_type_upper == "X" or region_type_upper == "BREAKDOWN" then
            display_name, base_color_name = "Breakdown", "Breakdown"
        elseif region_type_upper:match("^[123]$") then
            display_name = "User " .. region_type_upper
            base_color_name = display_name
        end

        -- 2. Apply Colors using the expanded base_color_name!
        local region_item_color = reaper.ColorToNative(table.unpack(form.sections_colors["else"])) | 0x1000000

        -- Pull the color dictionary from form.lua
        if form.sections_colors and form.sections_colors[base_color_name] then
            local the_color_values = form.sections_colors[base_color_name]
            region_item_color =
                reaper.ColorToNative(the_color_values[1], the_color_values[2], the_color_values[3]) | 0x1000000
        elseif form.sections_colors and form.sections_colors[the_regions_name] then
            local the_color_values = form.sections_colors[the_regions_name]
            region_item_color =
                reaper.ColorToNative(the_color_values[1], the_color_values[2], the_color_values[3]) | 0x1000000
        end

        local starts_position = reaper.TimeMap2_QNToTime(0, v[1] / 960)

        if G_region_table[i + 1] == nil then
            region_end = reaper.TimeMap2_QNToTime(0, final_ppqpos_total / 960)
        else
            region_end = reaper.TimeMap2_QNToTime(0, G_region_table[i + 1][1] / 960)
        end

        if region_end <= starts_position then
            region_end = starts_position + 0.001
        end

        assert(reaper.AddProjectMarker2(0,true,starts_position,region_end,display_name,-1,region_item_color)>=0,
            "Could not create song region")
    end

    config.regions.finish(0,plan,#G_region_table)
    G_region_table = {}
end

goopy = 0

function process_pushes()
    pushy_chord_table = chord_table
    local last_element = #chord_table
    push_grab = 0

    for i = last_element, 1, -1 do
        -- SAFETY NET: Skip if the chord entry is blank or corrupted
        if not chord_table[i] or type(chord_table[i][4]) ~= "string" or string.sub(chord_table[i][4], 1, 1) == "=" or chord_table[i][4]:sub(1,1)=="{" then
            goto skip_push
        end
        chord_table[i][3] = chord_table[i][3] - push_grab
        if string.sub(chord_table[i][4], 1, 2) == "<." then
            --reaper.ShowConsoleMsg("Dottend 8th Push - " .. chord_table[i][4] .. "\n")
            chord_table[i][4] = string.sub(chord_table[i][4], 3, string.len(chord_table[i][4]))
            push_grab = 3 * (G_ticks_per_measure / 4)
        elseif string.sub(chord_table[i][4], 1, 3) == "2t<" or string.sub(chord_table[i][4], 1, 3) == "2T<" then
            --r
eaper.ShowConsoleMsg("Two Triplet Push - " .. chord_table[i][4] .. "\n")
            chord_table[i][4] = string.sub(chord_table[i][4], 4, string.len(chord_table[i][4]))
            push_grab = 2 * (G_ticks_per_measure / 3)
        elseif string.sub(chord_table[i][4], 1, 2) == "t<" or string.sub(chord_table[i][4], 1, 2) == "T<" then
            chord_table[i][4] = string.sub(chord_table[i][4], 3, string.len(chord_table[i][4]))
            --reaper.ShowConsoleMsg("Triplet Push - " .. chord_table[i][4] .. "\n")
            push_grab = G_ticks_per_measure / 3
        elseif string.sub(chord_table[i][4], 1, 2) == "<<" then
            chord_table[i][4] = string.sub(chord_table[i][4], 3, string.len(chord_table[i][4]))
            --reaper.ShowConsoleMsg("Sixteenth Push - " .. chord_table[i][4] .. "\n")
            push_grab = G_ticks_per_measure / 4
        elseif string.sub(chord_table[i][4], 1, 1) == "<" then
            chord_table[i][4] = string.sub(chord_table[i][4], 2, string.len(chord_table[i][4]))
            --reaper.ShowConsoleMsg("Eighth Push - " .. chord_table[i][4] .. "\n")
            push_grab = G_ticks_per_measure / 2
        else
            push_grab = 0
        end
        push_grab = push_grab * (chord_table[i].pushScale or 1)
        chord_table[i][3] = chord_table[i][3] + push_grab

        ::skip_push::
    end
end

function chords_to_onemotion()
    local is_synco_found = false
    local the_absolute_chord = ""
    local om_root = ""
    local om_type_start = 0
    onemotionoutput = ""
    local om_notice = ""
    local ombeats = 0
    for i, value in ipairs(chord_table) do
        --reaper.ShowConsoleMsg(value[4].."\n")
        if string.sub(value[4], 1, 2) == "{$" then
            om_marker = string.sub(value[4], 3, string.len(value[4]) - 2)

            onemotionoutput = onemotionoutput .. "<" .. om_marker .. "> "
        elseif string.sub(value[4], 1, 1) == "-" then
            reaper.ShowConsoleMsg(
                "ei 1 = " ..
                    value[1] .. " 2 = " .. value[2] .. " 3 = " .. (value[3]) / 960 .. " 4 = " .. value[4] .. "\n"
            )
            ombeats = math.floor(value[3] / G_ticks_per_measure)
            if ombeats ~= (value[3] / G_ticks_per_measure) then
                if is_synco_found == false then
                    om_notice =
                        "Notice! - Onemotion.com does not handle off-beat chord changes." ..
                        string.char(10) ..
                            "Chord changes rounded to nearest beat!" ..
                                string.char(10) ..
                                    "_________________________________________________________________" ..
                                        string.char(10) .. string.char(10)
                    is_synco_found = true
                else
                end
            end

            onemotionoutput = onemotionoutput .. ombeats .. "rest default "
        else
            --k = 0
            --for k, v in pairs(value) do
            --    datapeek = datapeek .. " k = " .. k .. " / value = " .. v .. string.char(10)
            --end
            ombeats = math.floor(value[3] / G_ticks_per_measure)
            reaper.ShowConsoleMsg(
                "e 1 = " ..
                    value[1] .. " 2 = " .. value[2] .. " 3 = " .. (value[3]) / 960 .. " 4 = " .. value[4] .. "\n"
            )
            if ombeats ~= (value[3] / G_ticks_per_measure) then
                if is_synco_found == false then
                    om_notice =
                        "Notice! - Onemotion.com does not handle off-beat chord changes." ..
                        string.char(10) ..
                            "Chord changes rounded to nearest beat!" ..
                                string.char(10) ..
                                    "_________________________________________________________________" ..
                                        string.char(10) .. string.char(10)
                    is_synco_found = true
                end
            end

            if ombeats == 0 then
                ombeats = 1
            end
            if string.sub(value[4], 1, 1) == "b" or string.sub(value[4], 1, 1) == "#" then
                om_root = string.sub(value[4], 1, 2)
                om_type_start = 3
            else
                om_root = string.sub(value[4], 1, 1)
                om_type_start = 2
            end
            current_key = set_the_key(header_area)
            current_key_shift = musictheory.key_table[current_key]

            local the_om_key_index = musictheory.root_table[om_root]
            if the_om_key_index == nil then
                --Show_To_Dev("!!!!!!!!!!!!!!!!!!!!! " .. om_root .. string.char(10))
            elseif the_om_key_index + current_key_shift < 0 then
                the_om_key_index = the_om_key_index + current_key_shift + 12
            elseif the_om_key_index + current_key_shift > 24 then
                the_om_key_index = the_om_key_index + current_key_shift - 24
            elseif the_om_key_index + current_key_shift >= 12 then
                the_om_key_index = the_om_key_index + current_key_shift - 12
            else
                the_om_key_index = the_om_key_index + current_key_shift
            end

            --reaper.ShowConsoleMsg(the_om_key_index.."\n")
            if musictheory.is_it_flat_table[current_key] == true then
                the_absolute_chord = musictheory.flats_table[the_om_key_index]
            else
                the_absolute_chord = musictheory.sharps_table[the_om_key_index]
            end
            if string.sub(value[4], om_type_start, string.len(value[4])) == "" then
                onemotionoutput = onemotionoutput .. ombeats .. the_absolute_chord .. " "
            else
                om_slash_start_pos, _ = string.find(value[4], "/")
                if om_slash_start_pos ~= nil then
                    reaper.ShowConsoleMsg("found one\n")
                    type_end_pos = om_slash_start_pos - 1
                else
                    type_end_pos = string.len(value[4])
                end

                onemotion_chord_type =
                    musictheory.to_onemotion_translation[string.sub(value[4], om_type_start, type_end_pos)]

                if onemotion_chord_type == nil then
                    --reaper.ShowConsoleMsg("value was ".. value[4] .. "\n")
                    onemotionoutput = onemotionoutput .. ombeats .. the_absolute_chord .. " "
                else
                    --reaper.ShowConsoleMsg(onemotion_chord_type.."\n")
                    onemotionoutput = onemotionoutput .. ombeats .. the_absolute_chord .. onemotion_chord_type .. " "
                end
            end
        end
    end
    reaper.ImGui_SetClipboardText(ctx, onemotionoutput)
    onemotionoutput = om_notice .. onemotionoutput
end

function PreRender_Setup(input)
    History.capture()
    Autosave()

    local thetime = os.date("%Y-%m-%d %H-%M-%S")
    render_feedback = render_feedback .. "Rendered at " .. thetime .. "\n"

    -- CHECK GROOVE STATUS
    local is_groove_active = false
    for i = 1, 32 do
        if math.abs(groove_data[i]) > 0.001 then
            is_groove_active = true
            break
        end
    end

    if is_groove_active then
        render_feedback = render_feedback .. "NOTE: Rendering with Custom Groove active.\n"
    end

    unfolded_user_data,error_zone=input.expanded,input.warnings
    if error_zone and error_zone ~= "" then
        render_feedback = render_feedback .. "\n[FORM WARNINGS]:\n" .. error_zone .. "\n"
    end
end

function Apply_Project_Settings(plan)
    real_song_key = set_the_key(header_area)

    if G_render_mode == 0 then
        processing_key = "C"
    else
        processing_key = real_song_key
    end

    current_key = processing_key

    current_bpm=plan.bpm
    G_time_signature_top=plan.num
    config.guard.applyTempo(0,plan)
    set_the_swing(header_area)
end

function Parse_Chord_Data(header)
    header=header or header_area or ""
    local chart=require("numbers2notes_chart")
    progression=chart.directives(progression)
    G_split, G_error_log = orgainize_input_into_bars(G_error_log)
    local top,den=set_the_time_sig(header)
    local map=chart.mapRecords(chord_table,top,den,header,Get_Stretched_ABCD_Index)
    G_split, G_error_log = process_nested_split_sections(G_split, G_error_log,den)
    chart.markMapped(chord_table)
    process_pushes()
    return map
end

function Export_To_GMEM(chbass_item_id)
    if gmem_export and chbass_item_id then
        local light_take = reaper.GetActiveTake(chbass_item_id)
        if light_take then
            -- CRITICAL: Must attach before any gmem_write!
            reaper.gmem_attach("N2N_Ecosystem_RSKennedy")

            local r_tonic, m_center = gmem_export.Analyze(light_take, processing_key)
            if gmem_export.RenderHarmony then
                local frame = gmem_export.RenderHarmony(light_take, r_tonic, m_center)
                return r_tonic, m_center, frame
            end
            gmem_export.SendToGMEM(light_take, r_tonic, m_center)
            gmem_export.SendScaleToGMEM(light_take, r_tonic)
            return r_tonic, m_center
        end
    end

    -- Fallback if GMEM isn't set up yet
    local fallback_key = musictheory.key_table[processing_key] or 0
    return fallback_key, fallback_key
end

function Resolve_Cue_Placement_Modes()
    G_DRUM_CUE_PLACEMENT = config.drum_cue
    G_ARP_CUE_PLACEMENT = config.arp_cue

    for _, tr in ipairs(config.track_recipe) do
        if tr.active and tr.drum_arp_mode then
            if tr.type == 32 then
                G_DRUM_CUE_PLACEMENT = tr.drum_arp_mode
            elseif tr.type == 33 then
                G_ARP_CUE_PLACEMENT = tr.drum_arp_mode
            end
        end
    end
end

function Generate_Arranger_Conductors(plan)
    Resolve_Cue_Placement_Modes()

    if not plan.disabled then place_special(plan) else G_region_table={} end
    if gmem_export then
        local ok, reason, spans = gmem_export.PublishSongForm(Get_Stretched_ABCD_Index, true)
        if ok then return spans end
        error(reason or "Could not publish the song form")
    end

    -- Drum Arranger follows GMEM by default. Do not create or delete MIDI cues here;
    -- existing or manually supplied channel-16 cues remain available as overrides.

    -- Arp also follows GMEM. Leave existing manually supplied MIDI cues untouched.
end

function Generate_Spectrums(grid_take, lead_take)
    -- A. Absolute Grid (Key of Song)
    if grid_take and reaper.ValidatePtr(grid_take, "MediaItem_Take*") then
        local notneeded = spectrum.make_full_spectrum(grid_take)
    end

    -- B. Relative Grid (Key of C - For Lead/Delay Track)
    if lead_take and reaper.ValidatePtr(lead_take, "MediaItem_Take*") then
        local notneeded = spectrum.make_full_spectrum(lead_take)
    end
end

function PostRender_Cleanup()
    History.capture()
    Sync_Chart_Colors()

    -- RESET VARIABLES
    G_split = 0
    G_error_log = "START ERROR LOG - " .. string.char(10)
    G_time_signature_top = 4
    G_ticks_per_measure = 960

    inparenthetical = false
    chord_table = {}
    temp_chord_table = {}
    updated_chord_table = {}

    chord_splitsection_count = 0
    temp_chord_splitsection_count = 0
    updated_chord_splitsection_count = 0
end

-- Global variables to hold our background rendering state
render_co = nil
render_status_msg = ""
G_DYNAMIC_TABLE = {}

function Start_Render_Coroutine(mode)
    if gmem_export.BackupRunning or (History and History.patternReview) then return false end
    -- A legacy song can have generated tracks but no embedded chart. Check
    -- the actual expanded form before undo, autosave or clearing any items.
    if render_co then return end
    if config.snapshots.resetChecks then config.snapshots.resetChecks() end
    config.guard.checkReview=nil
    config.buildProgress=nil
    local input={chart=inital_swaps(chord_charting_area or "")}
    input.buildOnly=mode=="setup" and config.ChartIsBlank(input.chart)
    if not input.buildOnly then
        input.expanded,input.warnings=form.process_the_form(header_area or "",input.chart)
        local body=(input.expanded or ""):gsub("%b{}","")
        if not body:find("[^%s%-%[%]|]") then
            if input.warnings and input.warnings:find("missing in the Chart",1,true)
                and not config.ChartIsBlank(input.chart) then
                Report_Chart_Error(input.warnings)
            else
                render_feedback=(render_feedback or "").."Add chords or load a chart first.\n"
            end
            return false
        end
    end
    config.LoadBuilderForProject()
    input.update = mode == "update"
    input.project = reaper.EnumProjects(-1, "")
    modal_on = true
    render_status_msg = input.update and "Updating chart..." or "Preparing tracks..."
    config.buildReadyAt=input.update and 0 or (reaper.time_precise or os.clock)()+.18
    if not input.update then config.buildProgress=0 end
    input.header=header_area
    input.raw=chord_charting_area
    input.letters=chord_charting_area_letters
    input.mode=G_render_mode
    -- Bind before the first yield. A tab change must never save this song
    -- under the activation that happens to be selected when rendering ends.
    local stamp
    if reaper.N2N_CommitRenderV1 and reaper.N2N_DraftContextV1 and reaper.N2N_DraftContextV1() then
        stamp = reaper.GetExtState("N2N_CORE_DRAFT_V1", "context")
    end
    config.guard.checkReview=function()
        return input.project==reaper.EnumProjects(-1,"") and (not stamp or
            (reaper.N2N_DraftContextV1() and stamp==reaper.GetExtState("N2N_CORE_DRAFT_V1","context")))
    end
    render_co = coroutine.create(function() Render_Process_Routine(stamp,input) end)
end

-- Resolve the whole recipe before any undo point, backup or destructive work.
-- Recipe IDs repeat for multiple instruments. Consume each occurrence once.
function Plan_Render_Tracks(rows,update)
    local used,missing = {},{}
    -- Reserve saved identities before allocating unbound legacy rows. A
    -- missing saved GUID must never fall back to a different instrument.
    for _,tr in ipairs(rows) do
        local id=tr.type_id.."_"..tr.mode_id
        local matches=FOUND_TRACKS[id] or {}
        tr.track_ptr=nil
        tr.expected_guid=tr.recipe_row and tr.recipe_row.bound_guid
        if tr[4]==1 and #matches>1 and (tr.type_id~=4 or not (tr.expected_guid or (tr.recipe_row and tr.recipe_row.request_new))) then
            return false,"Multiple tracks match "..tr[1]..". Resolve the duplicate before rendering."
        end
        if tr.expected_guid then
            for _,track in ipairs(matches) do
                if reaper.GetTrackGUID(track)==tr.expected_guid then
                    if used[track] or tr.track_ptr then return false,"Duplicate track identity for "..tr[1] end
                    tr.track_ptr=track
                    used[track]=true
                end
            end
            if not tr.track_ptr and tr[4]==1 and #matches>0 then
                return false,"The original "..tr[1].." was replaced. Check its identity before rendering."
            end
        end
    end
    for _,tr in ipairs(rows) do
        local matches=FOUND_TRACKS[tr.type_id.."_"..tr.mode_id] or {}
        if not tr.expected_guid and not (tr.recipe_row and tr.recipe_row.request_new) then
            for _,track in ipairs(matches) do
                if not used[track] then
                    tr.track_ptr=track
                    used[track]=true
                    break
                end
            end
        end
        if update and not tr.track_ptr then missing[#missing+1]=tr[1] end
    end
    if #rows==0 and config.directHarmony.outputs(config.track_recipe)==0 and not config.directHarmony.hasGrid(config.track_recipe) then return false,"No tracks configured. Use F7 Setup & Render to add tracks." end
    if #missing>0 then return false,table.concat(missing,"\n"),missing end
    return true
end

function Report_Chart_Error(message)
    local log=render_feedback or ""
    if log~="" and log:sub(-1)~="\n" then log=log.."\n" end
    render_feedback=log.."["..os.date("%H:%M:%S").."] Render stopped. "..message:match("^%s*(.-)%s*$").."\n"
    config.select_render=true
    if charting_tab_mode==8 then History.goto_tab=last_charting_tab==7 and 7 or 1 end
end

-- Public queries never write a chart. Only the successful render path stores
-- spelling and absolute transposition that are absent from relative MIDI.
function N2N_Lifecycle.saveQueryLabels(project,input,plan)
    if not r.N2N_QueryContextV1 or r.EnumProjects(-1,"")~=project or not plan.queryAccepted then return end
    local ctx=r.N2N_QueryContextV1()
    local id=ctx:match("/(%d+)/%d$")
    if not id or id=="0" then return end
    local rows={}
    config.directHarmony.encode(plan.events,real_song_key,musictheory,config.track_recipe,rows)
    local _,chart=r.GetProjExtState(project,"N2N","RenderedChartV1")
    local data={string.pack("<s4s4I1I4",input.header or "",chart or "",G_render_mode==0 and 1 or 0,#rows)}
    for _,e in ipairs(rows) do
        data[#data+1]=string.pack("<ddI1s1s1s1i2",table.unpack(e))
    end
    local bytes=table.concat(data)
    if #bytes>1048576 then return end
    local name="N2N_QUERY_V1"
    local n=math.ceil(#bytes/1500)
    local _,old=r.GetProjExtState(project,name,"manifest")
    local previous=math.min(700,tonumber((old or ""):match("/(%d+)$")) or 0)
    r.SetProjExtState(project,name,"manifest","")
    for i=1,n do
        local part=bytes:sub((i-1)*1500+1,i*1500):gsub(".",function(c)return ("%02X"):format(c:byte()) end)
        assert(r.SetProjExtState(project,name,tostring(i),part)>0)
    end
    for i=n+1,previous do r.SetProjExtState(project,name,tostring(i),"") end
    if ctx==r.N2N_QueryContextV1() then r.SetProjExtState(project,name,"manifest",id.."/"..n) end
end

function Prepare_Chart_Events(input)
    -- Do not normalize the editable chart in place. Only the expanded
    -- copy belongs to the renderer.
    G_split,G_error_log,G_ticks_per_measure=0,"",960
    G_time_signature_top=set_the_time_sig(input.header)
    inparenthetical,splitbar,measure,measuremultiplelist=false,false,"",{}
    chord_table,temp_chord_table,updated_chord_table={},{},{}
    chord_splitsection_count,temp_chord_splitsection_count,updated_chord_splitsection_count=0,0,0
    G_region_table,final_ppqpos_total={},0
    progression=Set_The_Current_Simulated_Userinput_Data(input.expanded)
    local parsed,map=pcall(Parse_Chord_Data,input.header)
    if not parsed then return nil,tostring(map) end
    local plan,why=config.guard.validate(chord_table,musictheory,G_error_log)
    if not plan then
        return nil,why
    end
    plan.num,plan.den=set_the_time_sig(input.header)
    if plan.num<=0 or plan.den<=0 then return nil,"Invalid time signature" end
    plan.bpm=set_the_bpm(input.header)
    plan.events=chord_table
    plan.measures=map
    if not config.guard.mapTiming then return nil,"Install the matching numbers2notes_protection.lua" end
    config.guard.mapTiming(plan)
    return plan
end

function Render_Process_Routine(render_stamp,input)
    local r,project=reaper,input.project
    local function current()
        if project~=r.EnumProjects(-1,"") then return false end
        if not render_stamp then return true end
        return r.N2N_DraftContextV1() and render_stamp==r.GetExtState("N2N_CORE_DRAFT_V1","context")
    end
    -- Leave no undo or UI suppression open across a deferred frame.
    coroutine.yield("Checking render targets...")
    if not current() then return end
    config.resolvePlayers(config.track_recipe,set_the_key(header_area or ""))
    local rows=Compile_Dynamic_Track_Table(config.track_recipe)
    Scan_Existing_Tracks()
    local ok,reason,missing=Plan_Render_Tracks(rows,input.update)
    local revision=r.GetProjectStateChangeCount(project)
    local function sameChart()
        return current()
            and input.header==header_area and input.raw==chord_charting_area
            and input.letters==chord_charting_area_letters and input.mode==G_render_mode
    end
    local function stillValid()
        return sameChart() and revision==r.GetProjectStateChangeCount(project)
    end
    -- A response can arrive many frames later. Discard stale project handles
    -- before looking up even the next item on the same track.
    config.guard.checkReview=stillValid
    local repair=false
    if missing then
        local plural=#missing>1
        local answer=config.guard.ask(plural and "These tracks are missing. What would you like to do?"
            or "This track is missing. What would you like to do?",
            reason.."\n\nRegeneration uses your Setup choices. It cannot recover deleted recordings, patterns or custom settings.",
            {{"repair",plural and "Regenerate the missing tracks" or "Regenerate the missing track"},
             {"skip","Ignore and update other items"}},nil,"Cancel the update")
        if not answer or not stillValid() then return end
        repair=answer=="repair"
    elseif not ok then
        config.guard.ask("Render stopped",reason,{},nil,"Close")
        return
    end
    if not input.update then
        for _,tr in ipairs(rows) do
            local candidates=FOUND_TRACKS[tr.type_id.."_"..tr.mode_id] or {}
            if tr.track_ptr and not tr.expected_guid and #candidates>1 and tr.patch_recipe and tr.patch_recipe.patch_pending then
                local _,name=r.GetTrackName(tr.track_ptr)
                if not config.guard.ask("Confirm legacy instrument",
                    "This project has multiple matching tracks and no stored link yet. Apply the selection for "..tr[1].." to "..name.."?",
                    {{"apply","Apply to this track"}}) then return end
            end
        end
    end
    local plan
    if not input.buildOnly then
        local why
        plan,why=Prepare_Chart_Events(input)
        if not plan then Report_Chart_Error(why); return end
        if input.warnings and input.warnings:find("missing in the Chart",1,true) then
            Report_Chart_Error(input.warnings)
            return
        end
        if not config.guard.planTempo(project,plan) or not current() then return end
        local duration=r.TimeMap2_QNToTime(project,plan.qn)
        if not config.guard.planItems(rows,project,duration) or not current() then return end
        local regionError
        local enabled=true
        for _,row in ipairs(config.track_recipe) do if row.type==0 then enabled=row.active end end
        if enabled then plan.regions,regionError=config.regions.plan(project) else plan.regions={disabled=true} end
        if not current() then return end
        if not plan.regions then
            if regionError then config.guard.ask("Render stopped",regionError,{},nil,"Close") end
            return
        end
    end
    if not stillValid() then
        Report_Chart_Error("The project or chart changed during review. Please render again.")
        return
    end
    if plan and not gmem_export.CheckInventory(project) then
        Report_Chart_Error(gmem_export.InventoryError or "Core inventory unavailable. Please restart REAPER.")
        return
    end
    if plan then chord_table=plan.events end
    G_RENDER_TARGETS,G_DYNAMIC_TABLE={},rows
    local selection={}
    for i=0,r.CountTracks(project)-1 do
        local track=r.GetTrack(project,i)
        selection[track]=r.IsTrackSelected(track)
    end
    -- Only slow builds need additional frames. Never leave a project transaction
    -- open while REAPER is processing another script or a project switch.
    local clock=r.time_precise or os.clock
    local started=clock()
    local batchStart,open,slowest,slowName=started,false,0,""
    local function beginBatch()
        batchStart=clock()
        r.Undo_BeginBlock2(project)
        r.PreventUIRefresh(1)
        open=true
    end
    local function finishBatch(label)
        local ok,why=pcall(function()
            for i=0,r.CountTracks(project)-1 do
                local track=r.GetTrack(project,i)
                local selected=selection[track] or false
                if r.IsTrackSelected(track)~=selected then r.SetTrackSelected(track,selected) end
            end
        end)
        r.PreventUIRefresh(-1)
        r.Undo_EndBlock2(project,"Numbers2Notes: "..label,-1)
        open=false
        if not ok then error(why,0) end
    end
    beginBatch()
    local success,err=xpcall(function()
        if plan then PreRender_Setup(input) end
        for index,tr in ipairs(rows) do
            if not input.update or (repair and not tr.track_ptr) then
                local before=clock()
                Build_Single_Track(tr)
                if repair then assert(tr.track_ptr,"Could not recreate "..tr[1]) end
                local now=clock()
                if now-before>slowest then slowest,slowName=now-before,tr[1] or "Track" end
                if now-batchStart>=0.65 and current() then
                    finishBatch("Build Tracks through "..index.." of "..#rows)
                    local unchanged=config.guard.setupCheckpoint(project,rows)
                    revision=r.GetProjectStateChangeCount(project)
                    -- Consent dialogs still require the exact project revision.
                    -- Batch boundaries tolerate internal FX changes only.
                    config.guard.checkReview=sameChart
                    config.buildProgress=index/#rows
                    coroutine.yield(("Built %d of %d tracks. %s"):format(index,#rows,
                        index<#rows and ("Next: "..(rows[index+1][1] or "track")) or "Finishing setup..."))
                    config.buildProgress=nil
                    if not sameChart() or (revision~=r.GetProjectStateChangeCount(project) and not unchanged()) then
                        Report_Chart_Error("The project changed during setup. Completed track batches remain in Undo History.")
                        return
                    end
                    beginBatch()
                end
            elseif tr.track_ptr then
                local group=G_RENDER_TARGETS[tr.type_id] or {}
                group[#group+1]=tr.track_ptr
                G_RENDER_TARGETS[tr.type_id]=group
            end
        end
        if not input.update or repair then
            Organize_Tracks_And_Routing(rows,repair)
            Make_Monster_Drums_32_Chan()
        end
        if not current() then error("Active project changed during setup") end
        local publish=plan and Render_Chart_Contents(render_stamp,plan)
        local changed=false
        for _,tr in ipairs(rows) do
            if tr.recipe_row and tr.track_ptr then
                local guid=r.GetTrackGUID(tr.track_ptr)
                if tr.type_id==4 or tr.type_id==5 or tr.type_id==6 or tr.type_id==7 or tr.type_id==15 then
                    gmem_export.UpdateGeneratedName(tr.track_ptr,tr[1])
                end
                if guid~=tr.recipe_row.bound_guid then
                    tr.recipe_row.bound_guid=guid
                    tr.recipe_row.request_new=nil
                    changed=true
                end
            end
        end
        if changed then config.SaveBuilderForProject(true) end
        if #rows>0 then r.SetProjExtState(project,"N2N","SetupCompleteV1","1") end
        if publish then
            publish()
            Export_Groove_To_GMEM()
            History.rememberRender(project,input)
            if N2N_Lifecycle.editTicket then N2N_Lifecycle.editPublished=true end
            local saved,why=pcall(N2N_Lifecycle.saveQueryLabels,project,input,plan)
            if not saved then render_feedback=(render_feedback or "").."API labels unavailable: "..tostring(why).."\n" end
            local okHarmony,harmonyMessage=pcall(config.directHarmony.send,project,plan.directHarmony,input.update)
            render_feedback=(render_feedback or "")..(okHarmony and harmonyMessage or ("Harmony skipped. "..tostring(harmonyMessage).."\n"))
            plan.directHarmony=nil
            gmem_export.invalidateGuides()
            r.UpdateArrange()
            if missing then
                render_feedback=render_feedback..(repair and "Regenerated" or "Skipped").." missing tracks\n"..reason.."\n"
            end
        end
    end,debug.traceback)
    if not open then
        if not success then error(err,0) end
        return
    end
    local action=input.buildOnly and "Build Tracks" or "Render Chart"
    finishBatch(success and action or "Interrupted Render")
    if slowest>0 and clock()-started>=0.65 then
        render_feedback=(render_feedback or "")..("Setup and render %.2f s. Slowest track %s (%.2f s).\n"):format(clock()-started,slowName,slowest)
    end
    if input.buildOnly and success then
        r.TrackList_AdjustWindows(false)
        r.UpdateArrange()
        render_feedback=(render_feedback or "").."Tracks ready. Add chords and press F8 to render, including Harmony if enabled.\n"
    end
    if not success then error(err,0) end
    if plan then
        -- A render can be the first action after reopening a linked project.
        local loaded,ok,why=pcall(function()
            local renderer=require("numbers2notes_chart")
            local success,detail,count=renderer.refresh(r,function()
                local song=N2N_PrintChartData(input.header,input.raw,false)
                song.sharedNotes=renderer.panelOption(r,"notes") and (notes_charting_area or "") or ""
                return song
            end)
            if count and count>0 then
                N2N_Lifecycle.chart_message="Webcast updated at "..os.date("%H:%M:%S")
                render_feedback=(render_feedback or "")..N2N_Lifecycle.chart_message.."\n"
            end
            return success,detail
        end)
        if not loaded or not ok then
            N2N_Lifecycle.chart_message="Chart page refresh failed. "..tostring(loaded and why or ok)
            render_feedback=(render_feedback or "")..N2N_Lifecycle.chart_message.."\n"
        end
    end
end

function Render_Chart_Contents(render_stamp,plan)
    Apply_Project_Settings(plan)
    local harmonyOK,harmonyJob=pcall(config.directHarmony.prepare,plan,real_song_key,musictheory,config.track_recipe)
    if harmonyOK then plan.directHarmony=harmonyJob else plan.directHarmony={error=tostring(harmonyJob)} end
    local pmd_tc, lead_id, chord_id, bass_id, chbass_id, grid_id, generated = place_TEXT_data(G_DYNAMIC_TABLE)

    -- Ensuring final_ppqpos_total maps globally to place_special

    local dummy_err, fppt, grid_take, lead_take, stepChanges, stepSections =
        place_MIDI_data(pmd_tc, lead_id, chord_id, bass_id, chbass_id, grid_id, G_DYNAMIC_TABLE, generated,plan.directHarmony and plan.directHarmony.grid)

    if dummy_err~="" then error(dummy_err) end
    for _,tr in ipairs(G_DYNAMIC_TABLE) do
        if tr.track_ptr and tr[4]==1 then
            assert(generated[tr.track_ptr] and #generated[tr.track_ptr]>0,"No output for "..tr[1])
        end
    end
    final_ppqpos_total = fppt
    Generate_Spectrums(grid_take,lead_take)
    chbass_id=config.guard.finishItems(G_DYNAMIC_TABLE,generated,chbass_id)

    for track,items in pairs(generated) do
        for _,item in ipairs(items) do
            if reaper.CountTakes(item)==0 then config.guard.stretchLabel(item) end
            local record=assert(config.guard.record(item),"Could not read generated chart item")
            assert(reaper.GetSetMediaItemInfo_String(item,"P_EXT:N2N:RenderV1",record,true))
        end
        reaper.GetSetMediaTrackInfo_String(track,"P_EXT:N2N:GeneratedV1","1",true)
    end
    Set_Back2Key_Transpositions(stepChanges)

    local r_tonic, m_center, frame = Export_To_GMEM(chbass_id)

    local abs_tonic = musictheory.key_table[real_song_key] or 0
    local modal_offset = (m_center - r_tonic) % 12
    local abs_m_center = (abs_tonic + modal_offset) % 12

    Set_Mood2Mode_Parameters(G_render_mode==0 and 0 or abs_tonic, G_render_mode==0 and modal_offset or abs_m_center,stepChanges)

    local spans=Generate_Arranger_Conductors(plan.regions)
    config.applyStepKeys(stepChanges,stepSections)
    PostRender_Cleanup()
    return function()
        SaveLastNumbers2NotesChart()
        config.guard.rememberTempo(0,plan)
        config.savePulseMeters(0,plan.measures)
        reaper.SetProjExtState(0,"Numbers2Notes","MeterLengthQN",tostring(plan.qn))
        if spans then
            spans=config.meterPublish(spans,true)
            gmem_export.SetTrackSongSpans(r.EnumProjects(-1,""),spans)
        end
        for _,row in ipairs(G_DYNAMIC_TABLE) do
            if row.overlap then
                render_feedback=render_feedback.."Separate MIDI may overlap on "..row[1]..".\n"
            end
        end
        if frame and spans and gmem_export.CapturePlayback then
            local ok,accepted=pcall(gmem_export.CapturePlayback,frame,spans,starting_swing,groove_data,render_stamp)
            plan.queryAccepted=ok and accepted
            if not ok or not accepted then
                reaper.ShowConsoleMsg("N2N playback snapshot unavailable. Verify playback before saving.\n")
            end
        end
    end
end

function import_onemotion()
    reaper.PreventUIRefresh(1)
    local omi_key = "G"
    local omi_conversion_table = {}
    local omi_beats = 0
    local omi_root = ""
    local omi_type = ""
    local omi_inmarker = false
    local omi_import_text = ""
    local omi_inchord = false
    local omi_chord = ""
    local omi_chord_table = {}
    local omi_parsed_table = {}
    local chord_count = 0
    onemotionimport = ""
    omi_import_text = reaper.CF_GetClipboard()

    if
        string.len(omi_import_text) == 0 or string.len(omi_import_text) == nil or
            musictheory.key_table[import_key] == nil
     then
        onemotionimport =
            'Make sure you have copied the "Edit All" data from Onemotion.com Chord \nPlayer and set the Import Key before attempting conversion.'
    else
        --omi_import_text = "<Intro> 2G5 2Gadd9 4Bsus4 4C 4Dadd9 <Verse 1> 4G5 4Gadd9 4Bsus4 4C 4Dadd9 1Ebm 1Rest 1Em 1C 2D 6Em 4Em 4C#m 4D 4Em 4Em 4C 4C 4C 4D"
        local swaptext = string.gsub(omi_import_text, "4onlyBass", "")
        omi_import_text = string.gsub(swaptext, "onlyBass", "")
        swaptext = string.gsub(omi_import_text, "4onlyChord", "")
        omi_import_text = string.gsub(swaptext, "onlyChord", "")
        swaptext = string.gsub(omi_import_text, "default", "")
        omi_import_text = swaptext

        --Show_To_Dev("start inport" .. string.char(10) .. omi_import_text .. string.char(10) )

        for i = 1, string.len(omi_import_text), 1 do
            -- USELESS SPACE
            if string.sub(omi_import_text, i, i) == " " and omi_inchord == false and omi_inmarker == false then
                -- SPACE THAT CAPS OFF A CHORD OR MARKER
            elseif string.sub(omi_import_text, i, i) == " " and omi_inchord == true and omi_inmarker == false then
                -- SPACE IN THE MIDDLE OF A MARKER
                chord_count = chord_count + 1
                table.insert(omi_chord_table, chord_count, omi_chord)
                --Show_To_Dev("omichord = " .. omi_chord .. string.char(10) )
                omi_inmarker = false
                omi_inchord = false
                omi_chord = ""
            elseif string.sub(omi_import_text, i, i) == " " and omi_inmarker == true and omi_inchord == false then
                -- "<" TRIGGERING START OF A MARKER
                omi_inchord = false
                omi_chord = omi_chord .. string.sub(omi_import_text, i, i)
            elseif string.sub(omi_import_text, i, i) == "<" then
                -- ">" TRIGGERING END OF A MARKER
                omi_inchord = false
                omi_inmarker = true
                omi_chord = omi_chord .. string.sub(omi_import_text, i, i)
            elseif string.sub(omi_import_text, i, i) == ">" then
                -- OTHER CHARACTERS IN THE MIDDLE OF A CHORD
                omi_inmarker = false
                omi_inchord = true
            else
                if omi_inmarker == false then
                    omi_inchord = true
                end
                omi_chord = omi_chord .. string.sub(omi_import_text, i, i)
            end
        end
        if omi_inchord == true then
            chord_count = chord_count + 1
            table.insert(omi_chord_table, chord_count, omi_chord)
            --Show_To_Dev("omichord = " .. omi_chord .. string.char(10) )
            omi_inchord = false
            omi_chord = ""
        end
        for i, v in pairs(omi_chord_table) do
            --Show_To_Dev(v .. string.char(10))
            onemotionimport = onemotionimport .. v .. string.char(10)
            local beatcountlen = 0
            alldone = false
            for j = 1, string.len(v), 1 do
                if tonumber(string.sub(v, j, j)) ~= nil and alldone == false then
                    beatcountlen = beatcountlen + 1
                else
                    alldone = true
                end
            end
            if beatcountlen > 0 then
                --Show_To_Dev("number of beats = " .. string.sub(v, 1, beatcountlen) .. " ")
                omi_beats = string.sub(v, 1, beatcountlen)
                if string.sub(v, beatcountlen + 1, string.len(v)) == "Rest" then
                    --Show_To_Dev("type = Rest" .. string.char(10) )
                    omi_root = "-"
                    final_omi_numeric_root = omi_root
                    omi_real_root = false
                    omi_type = ""
                elseif
                    string.sub(v, beatcountlen + 2, beatcountlen + 2) == "#" or
                        string.sub(v, beatcountlen + 2, beatcountlen + 2) == "b"
                 then
                    omi_root = string.sub(v, beatcountlen + 1, beatcountlen + 2)
                    omi_real_root = true
                    --Show_To_Dev("root = " .. string.sub(v, beatcountlen + 1, beatcountlen + 2) .. " " )

                    if beatcountlen + 3 > string.len(v) then
                        --Show_To_Dev("type = " .. string.char(10) )
                        omi_type = ""
                    else
                        --Show_To_Dev("type = " .. musictheory.from_onemotion_translation[string.sub(v, beatcountlen + 3, string.len(v))] .. string.char(10) )
                        omi_type =
                            musictheory.from_onemotion_translation[string.sub(v, beatcountlen + 3, string.len(v))]
                    end
                else
                    omi_root = string.sub(v, beatcountlen + 1, beatcountlen + 1)
                    omi_real_root = true
                    --Show_To_Dev("root = " .. string.sub(v, beatcountlen + 1, beatcountlen + 1) .. " " )
                    if beatcountlen + 2 > string.len(v) then
                        --Show_To_Dev("type = " .. string.char(10) )
                        omi_type = ""
                    else
                        --Show_To_Dev("type = " .. musictheory.from_onemotion_translation[string.sub(v, beatcountlen + 2, string.len(v))] .. string.char(10) )
                        omi_type =
                            musictheory.from_onemotion_translation[string.sub(v, beatcountlen + 2, string.len(v))]
                    end
                end
            elseif beatcountlen == 0 and string.sub(v, 1, 1) == "<" then
                --Show_To_Dev("something else = " .. '>"' .. string.sub(v, 2, -1) .. '"}' .. string.char(10) )
                omi_beats = 0
                omi_root = '{"' .. string.sub(v, 2, -1) .. '"}'
                final_omi_numeric_root = omi_root
                omi_type = "marker"
                omi_real_root = false
            end
            if omi_real_root == true then
                omi_key_is_flat = musictheory.is_it_flat_table[omi_root]
                omi_root_value = musictheory.key_table[omi_root]
                omi_root_shift = musictheory.key_table[import_key]
                omi_combo_shift = omi_root_value - omi_root_shift
                if omi_combo_shift > 24 then
                    omi_combo_shift = omi_combo_shift - 24
                elseif omi_combo_shift > 12 then
                    omi_combo_shift = omi_combo_shift - 12
                elseif omi_combo_shift < 0 then
                    omi_combo_shift = omi_combo_shift + 12
                end
                --Show_To_Dev("root = " .. omi_root_value .. " shift value = " .. omi_root_shift .. " combo = " .. omi_combo_shift .. string.char(10))

                final_omi_numeric_root = musictheory.reverse_root_table[omi_combo_shift]
            end

            table.insert(omi_parsed_table, i, {omi_beats, final_omi_numeric_root, omi_type})

            onemotionimport =
                swaptext ..
                string.char(10) ..
                    "________________________________________________________________" ..
                        string.char(10) ..
                            "Imported Onemotion.com Chord Player progression from clipboard..." ..
                                string.char(10) ..
                                    "________________________________________________________________" ..
                                        string.char(10)
            oim_in_measure = false
            oim_beats_thus_far = 0
            oim_measures_in_clump = 0
            oim_measures_per_line = 0
            for i, v in pairs(omi_parsed_table) do
                oim_current_beats = tonumber(v[1])
                if oim_current_beats == 0 then
                    onemotionimport = onemotionimport .. string.char(10) .. string.char(10) .. v[2] .. string.char(10)
                else
                    ::doagain::
                    if oim_beats_thus_far == 0 and oim_current_beats > 0 then
                        if oim_current_beats > 4 then
                            oim_measures_per_line = oim_measures_per_line + 1
                            if oim_measures_per_line < 4 then
                                onemotionimport = onemotionimport .. v[2] .. v[3] .. "\t\t\t\t"
                            else
                                onemotionimport = onemotionimport .. v[2] .. v[3] .. "\t\t\t\t" .. string.char(10)
                                oim_measures_per_line = 0
                            end
                            oim_current_beats = oim_current_beats - 4
                            goto doagain
                        elseif oim_current_beats == 4 then
                            oim_measures_per_line = oim_measures_per_line + 1
                            if oim_measures_per_line < 4 then
                                onemotionimport = onemotionimport .. v[2] .. v[3] .. "\t\t\t\t"
                            else
                                onemotionimport = onemotionimport .. v[2] .. v[3] .. "\t\t\t\t" .. string.char(10)
                                oim_measures_per_line = 0
                            end
                            oim_current_beats = 0
                        elseif oim_current_beats < 4 then
                            onemotionimport = onemotionimport .. "[" .. oim_current_beats .. "(" .. v[2] .. v[3] .. ") "
                            oim_beats_thus_far = oim_current_beats
                        end
                    elseif oim_beats_thus_far + oim_current_beats < 4 then
                        oim_beats_thus_far = oim_current_beats + oim_beats_thus_far
                        onemotionimport = onemotionimport .. oim_current_beats .. "(" .. v[2] .. v[3] .. ") "
                    elseif oim_beats_thus_far + oim_current_beats == 4 then
                        oim_beats_thus_far = 0
                        onemotionimport = onemotionimport .. oim_current_beats .. "(" .. v[2] .. v[3] .. ") "
                        oim_measures_per_line = oim_measures_per_line + 1
                        if oim_measures_per_line < 4 then
                            onemotionimport = onemotionimport .. "]\t\t\t"
                        else
                            onemotionimport = onemotionimport .. "]\t\t\t" .. string.char(10)
                            oim_measures_per_line = 0
                        end
                        oim_current_beats = 0
                    else
                        if oim_beats_thus_far + oim_current_beats > 4 then
                            needed_beats = 4 - oim_beats_thus_far
                            oim_measures_per_line = oim_measures_per_line + 1
                            if oim_measures_per_line < 4 then
                                onemotionimport = onemotionimport .. needed_beats .. "(" .. v[2] .. v[3] .. ")]\t\t"
                            else
                                onemotionimport =
                                    onemotionimport .. needed_beats .. "(" .. v[2] .. v[3] .. ")]" .. string.char(10)
                            end

                            oim_current_beats = oim_current_beats - needed_beats
                            oim_beats_thus_far = 0
                            goto doagain
                        end
                    end
                end
            end
        end
    end

    --reaper.ImGui_SetClipboardText(ctx, onemotionimport)
    reaper.PreventUIRefresh(-1)
end


do
    local pitch={}
    for _,pair in pairs(musictheory.full_letter_list_set) do pitch[pair[1]]=pair[2] end
    local function translate(text,key,letters)
        local shift=musictheory.key_table[key]
        if not shift then return text end
        local names=musictheory.is_it_flat_table[key] and musictheory.flats_table or musictheory.sharps_table
        local function root(token)
            local push,body=token:match("^([2tT]*<+%.?)(.*)$")
            if not push then push,body="",token end
            if letters then
                local note,suffix=body:match("^([A-G][#b]?[#b]?)(.*)$")
                local pc=pitch[note]
                if pc then return push..musictheory.reverse_root_table[(pc-shift)%12]..suffix end
            else
                local note,suffix=body:match("^([b#]?[1-7])(.*)$")
                local pc=musictheory.root_table[note]
                if pc then return push..names[(pc+shift)%12]..suffix end
            end
            return token
        end
        local function setKey(k)
            if musictheory.key_table[k] then
                shift=musictheory.key_table[k]
                names=musictheory.is_it_flat_table[k] and musictheory.flats_table or musictheory.sharps_table
            end
        end
        -- Keep directives intact, including a space after '=' and a slash in
        -- the meter. A trailing comma introduces another instruction.
        local out,i={},1
        while i<=#text do
            local c=text:sub(i,i)
            local last
            if c=="{" then
                last=text:find("}",i,true) or (text:find("[\r\n]",i) or #text+1)-1
                setKey(text:sub(i,last):match("^{[Kk]ey:%s*([A-G][#b]?)"))
            else
                local eq=c=="=" and i
                if c:match("%a") then
                    local field,pos=text:match("^(%a+[ \t]*%a*)[ \t]*()=",i)
                    if field and ({ts=true,time=true,timesignature=true,meter=true,metre=true})[field:lower():gsub("%s","")] then eq=pos end
                end
                if eq then
                    last=eq
                    repeat
                        local v,stop=text:match("^[ \t]*([^,%s%[%]%(%){%=}]+)()",last+1)
                        if not v then break end
                        setKey(v)
                        last=stop-1
                        if text:sub(stop,stop)~="," then break end
                        last=stop
                    until last>=#text
                end
            end
            if last then
                out[#out+1]=text:sub(i,last)
                i=last+1
            else
                local token=text:match("^[^%s%[%]%(%)%/{}=]+",i)
                if token then
                    i=i+#token
                    local after=text:sub(i,i)
                    local count=token:match("^%d+$") and (after=="(" or after=="[")
                    out[#out+1]=count and token or root(token)
                else
                    out[#out+1]=c
                    i=i+1
                end
            end
        end
        return table.concat(out)
    end
    function numbers_to_letters(key,text) return translate(text,key,false) end
    function letters_to_numbers(key,text)
        if not musictheory.key_table[key] then return text end
        local pair=N2N_Lifecycle.chartPair
        if pair and pair.key==key and pair.letters==text and pair.numbers==chord_charting_area and pair.project==r.EnumProjects(-1,"") then return pair.numbers end
        return translate(text,key,true)
    end
    function N2N_Lifecycle.swapChart(key,text,toLetters)
        local pair=N2N_Lifecycle.chartPair
        if pair and pair.key==key and pair.project==r.EnumProjects(-1,"") then
            if toLetters and pair.numbers==text then return pair.letters end
            if not toLetters and pair.letters==text then return pair.numbers end
        end
        local converted=translate(text,key,not toLetters)
        N2N_Lifecycle.chartPair={key=key,project=r.EnumProjects(-1,""),
            numbers=toLetters and text or converted,letters=toLetters and converted or text}
        return converted
    end
end

-- GLOBAL MIDI STATE (Guarantees no stuck notes!)
local audition_mute_time = nil
local audition_mute_delay_ms = 2000 -- TWEAK THIS: How long the reverb tail rings out (in milliseconds)

N2N_Playing_Notes = {}

-- TRANSPORT CACHING VARIABLES
local cached_header_area = nil
local cached_chord_content = nil
local cached_transport_sections = {}

function Kill_All_Audition_Notes()
    for _, pitch in ipairs(N2N_Playing_Notes) do
        reaper.StuffMIDIMessage(0, 128, pitch, 0)
    end
    N2N_Playing_Notes = {} 
end

function Start_Audition_Mute_Timer()
    Kill_All_Audition_Notes() -- Instantly send note-offs to start release phase
    audition_mute_time = reaper.time_precise() + (audition_mute_delay_ms / 1000.0)
end

function Begin_N2N_Audition()
    local track = Ensure_Audition_Track_Exists()
    audition_mute_time = nil
    reaper.SetMediaTrackInfo_Value(track, "B_MUTE", 0)
end

-- SMOOTH GLOW FUNCTION (Cycles Dark Gray to White)
function Get_Glowing_Border_Color()
    local time = reaper.time_precise()
    local cycle_speed = 3.0 -- Seconds per cycle

    -- Creates a smooth wave from 0.0 to 1.0
    local t = (math.sin(time * (math.pi * 2 / cycle_speed)) + 1) / 2

    local r1, g1, b1 = 0.2, 0.2, 0.2 -- Dark Gray
    local r2, g2, b2 = 1.0, 1.0, 1.0 -- Bright White

    local r = r1 + (r2 - r1) * t
    local g = g1 + (g2 - g1) * t
    local b = b1 + (b2 - b1) * t

    return reaper.ImGui_ColorConvertDouble4ToU32(r, g, b, 1.0)
end

function play_button_midi(v_in, play_root_in, do_glow)
    local btn_label = play_root_in .. v_in[2]
    local clean_name = v_in[2]:gsub("%s+", "")

    if do_glow then
        reaper.ImGui_PushStyleVar(ctx, reaper.ImGui_StyleVar_FrameBorderSize(), 3.0)
        reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Border(), Get_Glowing_Border_Color())
    end

    r.ImGui_PushFont(ctx,font)
    r.ImGui_Button(ctx, btn_label, wx, hx)
    r.ImGui_PopFont(ctx)

    if do_glow then
        reaper.ImGui_PopStyleColor(ctx, 1)
        reaper.ImGui_PopStyleVar(ctx, 1)
    end

    -- MOUSE DOWN
    if r.ImGui_IsItemActivated(ctx) then
        if reaper.ImGui_IsKeyDown(ctx, reaper.ImGui_Mod_Ctrl()) then
            insert_number_text(play_root_in .. clean_name .. "  ")
        end

        Kill_All_Audition_Notes()

        local this_type = (v_in[1] == "") and "z" or v_in[1]
        local tones = musictheory.type_table[this_type] or v_in[3]

        local root_val = musictheory.root_table[play_root_in] or 0
        local total_shift = (root_val + audition_key_shift) % 12

        Begin_N2N_Audition()

        for _, v in pairs(tones) do
            local pitch = (v + total_shift > 10) and (60 + total_shift + v - 12) or (60 + total_shift + v)
            reaper.StuffMIDIMessage(0, 144, pitch, 111)
            table.insert(N2N_Playing_Notes, pitch)

            if v == 0 then
                reaper.StuffMIDIMessage(0, 144, pitch - 12, 115)
                table.insert(N2N_Playing_Notes, pitch - 12)
                reaper.StuffMIDIMessage(0, 144, pitch - 24, 120)
                table.insert(N2N_Playing_Notes, pitch - 24)
            end
        end
    end

    -- MOUSE UP
    if r.ImGui_IsItemDeactivated(ctx) then
        Kill_All_Audition_Notes()
    end
end

function Export_OM()
    OM_ex_warning = ""
    reaper.PreventUIRefresh(1)
    the_last_ccc_bar_content = "" -- CLEAR OUT THE OLD AND SET UP THE SHELL FOR THE NEW DATA
    _, ckey_startso = string.find(header_area, "Key: ")
    ckey_endso, _ = string.find(header_area, "Swing:")
    _, cbpm_startso = string.find(header_area, "BPM: ")
    cbpm_endso = header_area:find("\n", cbpm_startso) and (header_area:find("\n", cbpm_startso)+1) or #header_area+2
    cbpmfound = string.sub(header_area, cbpm_startso + 1, cbpm_endso - 2):gsub("[%s\r\n]", "")
    ckeyfound = string.sub(header_area, ckey_startso + 1, ckey_endso - 2):gsub("[%s\r\n]", "")
    theresultofprocessOMbars = Process_OM_bars()
    --if cancel_OM_opperation == true then
    --  onemotionoutput = the_OM_fail
    --  else
    onemotionoutput = theresultofprocessOMbars
    --end
    reaper.PreventUIRefresh(-1)
end

-- ==============================================================================

---------------------------------------------------------Chordsheet Com Create SUB FOR PROCESSESSING ALL THE BARS
-- \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\

function Process_OM_bars()
    local processmore_OM_table = {}
    local insubdepth = 0
    local inmeasurenow = false -- !!!!!!!!!!!!!!!!   GET THE DATA READY TO BE PUT INTO TABLES ONE CHAR AT A TIME  !!!!!!
    cancel_OM_opperation = false
    the_OM_fail = ""
    OM_ex_warning = ""
    measurechord_count = 0
    OM_rebuild = ""
    local safe_header = Normalize_Form_Line(header_area)
    unfolded_OM_data, error_zone = form.process_the_form(safe_header, chord_charting_area)

    -- SWALLOW INLINE COMMANDS before OM sees them!
    unfolded_OM_data = unfolded_OM_data:gsub("=[%w#%%]+%s*", "")

    unfolded_OM_data = inital_swaps(unfolded_OM_data)

    --make chord list protected by swaping chord for &chord&
    OM_swaplist = {
        {"<<", "~"},
        {",", "  "},
        {";", "  "},
        {"%^%^", "~"},
        {"%^", " <"},
        {"%$", ""},
        {"\n", "  "},
        {"\t", "  "},
        {"  ", " "},
        {"%]%[", "] ["},
        {"%[ ", "["},
        {" %]", "]"},
        {" %- ", " $r$ "},
        {" R ", " $r$ "},
        {" r ", " $r$ "},
        {"%( ", "("},
        {"%)  ", ") "},
        {" %)", ")"},
        {"J", "majorJ"},
        {"majorJ", "j"},
        {"Maj", "major"},
        {"MAJ", "major"},
        {"major", "maj"},
        {"Sus", "sustained"},
        {"SUS", "sustained"},
        {"sustained", "sus"},
        {"Add", "Addition"},
        {"ADD", "Addition"},
        {"Addition", "add"},
        {"Aug", "Augmented"},
        {"AUG", "Augmented"},
        {"Augmented", "aug"},
        {"Dim", "diminished"},
        {"DIM", "diminished"},
        {"diminished", "dim"},
        {"Hdim", "hdim"},
        {"HDIM", "hdim"},
        {"M", "minor"},
        {"minor", "m"}
    }

    stuff_to_purge_from_chords = {
        ["A"] = 1,
        ["B"] = 1,
        ["C"] = 1,
        ["D"] = 1,
        ["E"] = 1,
        ["F"] = 1,
        ["G"] = 1,
        ["I"] = 1,
        ["K"] = 1,
        ["L"] = 1,
        ["M"] = 1,
        ["N"] = 1,
        ["O"] = 1,
        ["P"] = 1,
        ["Q"] = 1,
        ["R"] = 1,
        ["S"] = 1,
        ["T"] = 1,
        ["V"] = 1,
        ["W"] = 1,
        ["Y"] = 1,
        ["Z"] = 1,
        ["c"] = 1,
        ["e"] = 1,
        ["f"] = 1,
        ["k"] = 1,
        ["l"] = 1,
        ["p"] = 1,
        ["q"] = 1,
        ["t"] = 1,
        ["v"] = 1,
        ["w"] = 1,
        ["y"] = 1,
        ["z"] = 1,
        ["@"] = 1,
        ["&"] = 1,
        ["*"] = 1,
        ['"'] = 1,
        ["'"] = 1,
        ["`"] = 1
    }

    unfolded_OM_data = string.gsub(unfolded_OM_data, "%)", ") ")
    unfolded_OM_data = Swapout(unfolded_OM_data, OM_swaplist)

    for i = 1, string.len(unfolded_OM_data) do
        if cancel_OM_opperation == true then
            the_OM_fail = 'Subdivision close ")" found without first being opened with "(".\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "{" and inmarker == true then -- WARN WHEN THERE IS A {{ USER ERROR
            the_OM_fail = 'Don\'t use a "{" until you first close off the marker you are in.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "}" and inmarker == false then -- WARN WHEN THERE IS A LONE } USER ERROR
            the_OM_fail = 'Marker closer "}" found without a previous marker starter "{".\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "{" and inmeasurenow == true then -- WARN WHEN THERE IS A { in measure USER ERROR
            the_OM_fail = 'You should not use "{" in the middle of a measure.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "}" and inmeasurenow == true then -- WARN WHEN THERE IS A } in measure USER ERROR
            the_OM_fail = 'You should not use "}" in the middle of a measure.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "[" and inmeasurenow == true then -- WARN WHEN THERE IS A ]] USER ERROR
            the_OM_fail = 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "]" and inmeasurenow == false then -- WARN WHEN THERE IS A [[ USER ERROR
            the_OM_fail = 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "(" and inmeasurenow == false then -- WARN WHEN THERE IS A ( in a measure USER ERROR
            the_OM_fail = 'Subdivisions marked with "(" should only occur in measure markers "[  ]".\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == ")" and inmeasurenow == false then -- WARN WHEN THERE IS A ) in a measure USER ERROR
            the_OM_fail = 'Subdivisions closings marked with ")" should only occur in within measure markers "[  ]".\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == ")" and inmeasurenow == true and inmarker == false then
            OM_rebuild = OM_rebuild .. ")" -- CHANGE IN MEASURE SEPS TO COLON
            if insubdepth == 0 then
                the_OM_fail = 'Subdivision close ")" found without first being opened with "(".\n'
                cancel_OM_opperation = true
            else
                insubdepth = insubdepth - 1
            end
        elseif string.sub(unfolded_OM_data, i, i) == "(" and inmeasurenow == true and inmarker == false then
            OM_rebuild = OM_rebuild .. "(" -- CHANGE IN MEASURE SEPS TO COLON
            insubdepth = insubdepth + 1
        elseif insubdepth < 0 then -- WARN WHEN THERE IS A ]] USER ERROR
            the_OM_fail = the_OM_fail .. 'Incident of mismatched parentensis.  Make sure to use "(" and ")" in pairs.\n'
            cancel_OM_opperation = true
            break
        elseif string.sub(unfolded_OM_data, i, i) == "{" then
            inmarker = true
            OM_rebuild = OM_rebuild .. string.sub(unfolded_OM_data, i, i) -- OM_rebuild WITH IN BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_OM_data, i, i) == "}" then
            inmarker = false
            OM_rebuild = OM_rebuild .. string.sub(unfolded_OM_data, i, i) -- OM_rebuild WITH IN BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_OM_data, i, i) == "[" and inmeasurenow == false then
            inmeasurenow = true
            OM_rebuild = OM_rebuild .. string.sub(unfolded_OM_data, i, i) -- OM_rebuild WITH IN BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_OM_data, i, i) == "]" and inmeasurenow == true then
            inmeasurenow = false
            OM_rebuild = OM_rebuild .. string.sub(unfolded_OM_data, i, i) -- OM_rebuild WITH OUT BRACE AS IS (UNLESS...)
        elseif
            string.sub(unfolded_OM_data, i, i) == " " and inmeasurenow == false and inmarker == false and
                insubdepth == 0
         then
            OM_rebuild = OM_rebuild .. "," -- CHANGE MEASURE SEPARATORS TO COMMA
        elseif
            string.sub(unfolded_OM_data, i, i) == " " and inmeasurenow == true and inmarker == false and insubdepth > 0
         then
            OM_rebuild = OM_rebuild .. ";"
        elseif
            string.sub(unfolded_OM_data, i, i) == " " and inmeasurenow == true and inmarker == false and insubdepth == 0
         then
            OM_rebuild = OM_rebuild .. ":" -- CHANGE IN MEASURE SEPS TO COLON
        else
            OM_rebuild = OM_rebuild .. string.sub(unfolded_OM_data, i, i) -- PASS EVERYTHING ELSE AS IS
        end
    end

    inmarkernow = false
    OM_rebuild2 = ""
    for i = 1, string.len(OM_rebuild) do
        current_singleOMchar = string.sub(OM_rebuild, i, i)
        if current_singleOMchar == "{" then
            inmarkernow = true
            OM_rebuild2 = OM_rebuild2 .. current_singleOMchar
        elseif current_singleOMchar == "}" then
            inmarkernow = false
            OM_rebuild2 = OM_rebuild2 .. current_singleOMchar
        elseif stuff_to_purge_from_chords[current_singleOMchar] == nil then
            OM_rebuild2 = OM_rebuild2 .. current_singleOMchar -- PASS EVERYTHING ELSE AS IS
        elseif inmarkernow == true then
            OM_rebuild2 = OM_rebuild2 .. current_singleOMchar -- PASS EVERYTHING ELSE AS IS
        else
        end
    end

    --reaper.ShowConsoleMsg(unfolded_OM_data.. "\n")
    --reaper.ShowConsoleMsg(OM_rebuild.. "\n")
    --reaper.ShowConsoleMsg("THE FAIL: " .. the_OM_fail.. "\n")

    OM_main_bars_table = Split(OM_rebuild2, ",") -- PUT THE DATA INTO TABLE
    OM_rebuild = "" -- clear memory
    OM_rebuild2 = "" -- clear memory
    unfolded_OM_data = "" -- clear memory

    -----
    for iOM, vOM in pairs(OM_main_bars_table) do --  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!    DETERMINE IF MULTIBAR !!!!!!!!!!
        if vOM ~= nil and vOM ~= "" then
            if string.find(vOM, "%[") then
                processmore_OM_table[iOM] = {true, 1} -- TAG AS MULTIBAR IN this TABLE
            elseif string.find(vOM, "{") then
                processmore_OM_table[iOM] = {false, 0} -- A) SECTION HEADER - NOT A MEASURE
            else
                processmore_OM_table[iOM] = {false, 1}
                OM_main_bars_table[iOM] = OM_main_bars_table[iOM] -- TAG AS A SINGLE BAR
            end
        end
    end
    -----

    -----------------
    for iOMpm, vOMpm in pairs(processmore_OM_table) do
        OM_start_brace_pos, _ = string.find(OM_main_bars_table[iOMpm], "%[")
        if OM_start_brace_pos ~= nil and OM_start_brace_pos > 1 then
            should_be_multiple = string.sub(OM_main_bars_table[iOMpm], 1, OM_start_brace_pos - 1)
            if "number" == type(tonumber(should_be_multiple)) then
                --reaper.ShowConsoleMsg(tostring(should_be_multiple) .. "\n")
                processmore_OM_table[iOMpm][2] = tonumber(should_be_multiple)
            else
                processmore_OM_table[iOMpm][2] = 1
                the_OM_fail = the_OM_fail .. 'Only numbers should preceed the "[" symbol.'
            end
            OM_main_bars_table[iOMpm] =
                string.sub(OM_main_bars_table[iOMpm], OM_start_brace_pos + 1, string.len(OM_main_bars_table[iOMpm]) - 1)
        elseif OM_start_brace_pos ~= nil and OM_start_brace_pos == 1 then
            OM_main_bars_table[iOMpm] =
                string.sub(OM_main_bars_table[iOMpm], OM_start_brace_pos + 1, string.len(OM_main_bars_table[iOMpm]) - 1)
        end
        _, OM_bar_chord_count = string.gsub(OM_main_bars_table[iOMpm], ":", "")
        processmore_OM_table[iOMpm][3] = OM_bar_chord_count + 1
        processmore_OM_table[iOMpm][4] = Split(OM_main_bars_table[iOMpm], ":")
    end

    -----------------
    cyclecount = 0
    ::run_an_unfolding_cycle::

    nextlayer_table = {}
    nextlayer_table_elem_count = 0
    timesignature = 4
    OMfalsesofar = 0
    tablerecords = ""
    chordchunk = {}
    for i1, tablerecords in pairs(processmore_OM_table) do
        right_now_table = {}
        if tablerecords[1] == false and tablerecords[2] == 0 then -- NO MEASURE MARKER ONLY
            -- COULD DO THE SECTION SWAPOUTS RIGHT HERE
            nextlayer_table_elem_count = nextlayer_table_elem_count + 1
            nextlayer_table[nextlayer_table_elem_count] = {
                processmore_OM_table[i1][1],
                processmore_OM_table[i1][2],
                nextlayer_table_elem_count,
                processmore_OM_table[i1][4]
            }
        elseif tablerecords[1] == false and tablerecords[2] > 0 then -- SINGLE CHORD
            nextlayer_table_elem_count = nextlayer_table_elem_count + 1
            nextlayer_table[nextlayer_table_elem_count] = {
                processmore_OM_table[i1][1],
                processmore_OM_table[i1][2],
                nextlayer_table_elem_count,
                processmore_OM_table[i1][4]
            }
        elseif tablerecords[1] == true then
            divtotal = 0
            for i2, chordchunk in pairs(tablerecords[4]) do --  PROCESS EACH CHORD CHUNK
                --reaper.ShowConsoleMsg("chunk: " .. chordchunk .." -- \n")
                start_pos_OM_par, _ = string.find(chordchunk, "%(") -- LOOK IN THAT CHUNK FOR (
                if
                    start_pos_OM_par ~= nil and
                        type(tonumber(string.sub(chordchunk, 1, start_pos_OM_par - 1))) == "number"
                 then
                    --reaper.ShowConsoleMsg("start_pos_OM_par " .. start_pos_OM_par .." -- \n")   -- SHOW WHERE
                    divmult = tonumber(string.sub(chordchunk, 1, start_pos_OM_par - 1)) --  FOUND ANOTHER DIGIT
                elseif start_pos_OM_par ~= nil then -- FOUND DIVISION MULTI THAT ISN'T A NUMBER
                    --reaper.ShowConsoleMsg("USER ERROR DON'T PUT ANYTHING BUT NUMBERS " .. 'BY "("\n')
                    divmult = 1
                    local subdivOM = string.sub(chordchunk, 1, subdiv_numlength)
                else
                    --reaper.ShowConsoleMsg("THERE WAS NO MULTI\n")
                    divmult = 1
                end
                --reaper.ShowConsoleMsg("divmult = " .. divmult .. "\n")
                divtotal = divtotal + divmult
            end
            --reaper.ShowConsoleMsg("divtotal = " .. divtotal .. "\n")
            for i2, chordchunk in pairs(tablerecords[4]) do --  PROCESS EACH CHORD CHUNK
                start_pos_OM_par, _ = string.find(chordchunk, "%(") -- LOOK IN THAT CHUNK FOR (
                if
                    start_pos_OM_par ~= nil and
                        type(tonumber(string.sub(chordchunk, 1, start_pos_OM_par - 1))) == "number"
                 then
                    divmult = tonumber(string.sub(chordchunk, 1, start_pos_OM_par - 1)) --  FOUND ANOTHER DIGIT
                    nextlayer_table_elem_count = nextlayer_table_elem_count + 1
                    new_multi = (processmore_OM_table[i1][2] * divmult) / divtotal
                    revised_chunk = string.sub(chordchunk, start_pos_OM_par + 1, string.len(chordchunk) - 1)
                    start_pos_OM_inwardpar, _ = string.find(revised_chunk, "%(")
                    start_pos_OM_inwardsep, _ = string.find(revised_chunk, ";")
                    if start_pos_OM_inwardpar == nil and start_pos_OM_inwardsep == nil then
                        nextlayer_table[nextlayer_table_elem_count] = {
                            false,
                            new_multi,
                            nextlayer_table_elem_count,
                            {revised_chunk}
                        }
                    else
                        OMfalsesofar = OMfalsesofar + 1
                        revisedandcleaned = ""
                        local par_count_depth = 0
                        for iggie = 1, string.len(revised_chunk), 1 do
                            if par_count_depth < 0 then
                                --user error SEND MESSAGE !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
                            elseif string.sub(revised_chunk, iggie, iggie) == "(" then
                                newcharreplace = "("
                                par_count_depth = par_count_depth + 1
                            elseif string.sub(revised_chunk, iggie, iggie) == ")" then
                                newcharreplace = ")"
                                par_count_depth = par_count_depth - 1
                            elseif string.sub(revised_chunk, iggie, iggie) == ";" and par_count_depth == 0 then
                                newcharreplace = ","
                            else
                                newcharreplace = string.sub(revised_chunk, iggie, iggie)
                            end
                            revisedandcleaned = revisedandcleaned .. newcharreplace
                        end
                        table_of_div_chunks = Split(revisedandcleaned, ",")
                        nextlayer_table[nextlayer_table_elem_count] = {true, new_multi, nextlayer_table_elem_count, {}}
                        for idc, vdc in pairs(table_of_div_chunks) do
                            nextlayer_table[nextlayer_table_elem_count][4][idc] = vdc
                        end
                    end
                elseif start_pos_OM_par ~= nil then -- FOUND DIVISION MULTI THAT ISN'T A NUMBER
                    nextlayer_table_elem_count = nextlayer_table_elem_count + 1
                    new_multi = processmore_OM_table[i1][2] / divtotal
                    revised_chunk = string.sub(chordchunk, start_pos_OM_par + 1, string.len(chordchunk) - 1)
                    start_pos_OM_inwardpar, _ = string.find(revised_chunk, "%(")
                    start_pos_OM_inwardsep, _ = string.find(revised_chunk, ";")
                    if start_pos_OM_inwardpar == nil and start_pos_OM_inwardsep == nil then
                        nextlayer_table[nextlayer_table_elem_count] = {
                            false,
                            new_multi,
                            nextlayer_table_elem_count,
                            {revised_chunk}
                        }
                    else
                        -- ALERT USER THAT INPUT IS MESSED UP
                        OMfalsesofar = OMfalsesofar + 1
                        revisedandcleaned = ""
                        local par_count_depth = 0
                        for iggie = 1, string.len(revised_chunk), 1 do
                            if par_count_depth < 0 then
                                --user error SEND MESSAGE !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
                            elseif string.sub(revised_chunk, iggie, iggie) == "(" then
                                newcharreplace = "("
                                par_count_depth = par_count_depth + 1
                            elseif string.sub(revised_chunk, iggie, iggie) == ")" then
                                newcharreplace = ")"
                                par_count_depth = par_count_depth - 1
                            elseif string.sub(revised_chunk, iggie, iggie) == ";" and par_count_depth == 0 then
                                newcharreplace = ","
                            else
                                newcharreplace = string.sub(revised_chunk, iggie, iggie)
                            end
                            revisedandcleaned = revisedandcleaned .. newcharreplace
                        end
                        table_of_div_chunks = Split(revisedandcleaned, ",")
                        nextlayer_table[nextlayer_table_elem_count] = {true, new_multi, nextlayer_table_elem_count, {}}
                        for idc, vdc in pairs(table_of_div_chunks) do
                            nextlayer_table[nextlayer_table_elem_count][4][idc] = vdc
                        end
                    end
                else
                    nextlayer_table_elem_count = nextlayer_table_elem_count + 1
                    new_multi = processmore_OM_table[i1][2] / divtotal
                    nextlayer_table[nextlayer_table_elem_count] = {
                        false,
                        new_multi,
                        nextlayer_table_elem_count,
                        {processmore_OM_table[i1][4][i2]}
                    }
                end
            end
        end
        --reaper.ShowConsoleMsg(nextlayer_table_elem_count .. ' - ' .. tostring(nextlayer_table[nextlayer_table_elem_count][4]) .. "\n")
    end

    if OMfalsesofar > 0 then
        cyclecount = cyclecount + 1

        --reaper.ShowConsoleMsg("-------CYCLE COUNT = ------" .. cyclecount ..  "-------PM------\n")
        --table_printed_strings = Table_Print(processmore_OM_table)
        --reaper.ShowConsoleMsg(table_printed_strings)
        --reaper.ShowConsoleMsg("---------------------------NL----------\n")
        --table_printed_strings = Table_Print(nextlayer_table)
        --reaper.ShowConsoleMsg(table_printed_strings)

        processmore_OM_table = {}
        processmore_OM_table = nextlayer_table
        nextlayer_table = {}

        goto run_an_unfolding_cycle
    else
        borrow_time = 0

        for ice = nextlayer_table_elem_count, 1, -1 do
            if (nextlayer_table[ice][2] * 4) - borrow_time > 0 then
                nextlayer_table[ice][2] = (nextlayer_table[ice][2] * 4) - borrow_time
            else
                -- message to user about problem
            end
            if string.sub(nextlayer_table[ice][4][1], 1, 1) == "~" and nextlayer_table_elem_count > 1 then
                borrow_time = .5
                nextlayer_table[ice][2] = nextlayer_table[ice][2] + borrow_time
                nextlayer_table[ice][4][1] =
                    string.sub(nextlayer_table[ice][4][1], 2, string.len(nextlayer_table[ice][4][1]))
            elseif string.sub(nextlayer_table[ice][4][1], 1, 1) == "<" and nextlayer_table_elem_count > 1 then
                borrow_time = .25
                nextlayer_table[ice][2] = nextlayer_table[ice][2] + borrow_time
                nextlayer_table[ice][4][1] =
                    string.sub(nextlayer_table[ice][4][1], 2, string.len(nextlayer_table[ice][4][1]))
            elseif string.sub(nextlayer_table[ice][4][1], 1, 1) == "~" and nextlayer_table_elem_count == 1 then
                -- message to user about problem
            elseif string.sub(nextlayer_table[ice][4][1], 1, 1) == "<" and nextlayer_table_elem_count == 1 then
                -- message to user about problem
            else
                borrow_time = 0
            end
        end

        cyclecount = cyclecount + 1
        --reaper.ShowConsoleMsg("-----LAST CYCLE COUNT = ---" .. cyclecount ..  "------PM-------\n")
        --table_printed_strings = Table_Print(processmore_OM_table)
        --reaper.ShowConsoleMsg(table_printed_strings)
        --reaper.ShowConsoleMsg("-----------------------------NL--------\n")
        --table_printed_strings = Table_Print(nextlayer_table)
        --reaper.ShowConsoleMsg(table_printed_strings)

        theresultofprocessOMbars = ""
        OM_swaplist2 = {
            {"%$r%$", "rest"},
            {"{", " <"},
            {"}", "> "},
            {"> ", ">"},
            {" <", "<"}
        }

        if musictheory.key_table[ckeyfound] ~= nil then
            --reaper.ShowConsoleMsg("Keyshift = " .. keyshifter_OM .. " Is flat is " .. tostring(isitflat) .. "\n")
            keyshifter_OM = musictheory.key_table[ckeyfound]
            isitflat = musictheory.is_it_flat_table[ckeyfound]
        else
            -- message and cancel
            --reaper.ShowConsoleMsg("was nil\n")
        end
        for iome = 1, nextlayer_table_elem_count, 1 do
            the_itemOM = nextlayer_table[iome][4][1]
            the_itemOM = Swapout(the_itemOM, OM_swaplist2)
            if string.sub(the_itemOM, 1, 1) == "b" or string.sub(the_itemOM, 1, 1) == "#" then
                da_root = string.sub(the_itemOM, 1, 2)
                da_rest = string.sub(the_itemOM, 3, string.len(the_itemOM))
            else
                da_root = string.sub(the_itemOM, 1, 1)
                da_rest = string.sub(the_itemOM, 2, string.len(the_itemOM))
            end

            if musictheory.root_table[da_root] ~= nil then
                combo_shift = musictheory.root_table[da_root] + keyshifter_OM
                if combo_shift > 23 then
                    combo_shift = combo_shift - 24
                elseif combo_shift > 11 then
                    combo_shift = combo_shift - 12
                elseif combo_shift < 0 then
                    combo_shift = combo_shift + 12
                else
                end
                if isitflat then
                    letter_r_root = musictheory.flats_table[combo_shift]
                else
                    letter_r_root = musictheory.sharps_table[combo_shift]
                end

                cob_start, cob_end = string.find(da_rest, "/")
                if cob_start ~= nil then
                    da_bass = string.sub(da_rest, cob_start + 1, string.len(da_rest))

                    if string.sub(da_bass, 1, 1) == "b" then
                        --reaper.ShowConsoleMsg("flat = " .. da_real_bass .. "\n")
                        da_real_bass = string.sub(da_bass, 1, 2)
                        da_pre_bass = string.sub(da_rest, 1, cob_start)
                    elseif string.sub(da_bass, 1, 1) == "#" then
                        --reaper.ShowConsoleMsg("sharp = " .. da_real_bass .. "\n")
                        da_real_bass = string.sub(da_bass, 1, 2)
                        da_pre_bass = string.sub(da_rest, 1, cob_start)
                    else
                        da_real_bass = string.sub(da_bass, 1, 1)
                        da_pre_bass = string.sub(da_rest, 1, cob_start)
                    end

                    if musictheory.root_table[da_real_bass] ~= nil then
                        combo_shift = musictheory.root_table[da_real_bass] + keyshifter_OM
                        if combo_shift > 23 then
                            combo_shift = combo_shift - 24
                        elseif combo_shift > 11 then
                            combo_shift = combo_shift - 12
                        elseif combo_shift < 0 then
                            combo_shift = combo_shift + 12
                        else
                        end
                        if isitflat then
                            letter_bass = musictheory.flats_table[combo_shift]
                        else
                            letter_bass = musictheory.sharps_table[combo_shift]
                        end

                        the_itemOM = letter_r_root .. da_pre_bass .. letter_bass
                    end
                else
                    the_itemOM = letter_r_root .. da_rest
                end
            else
                -- warn missing root
            end

            if nextlayer_table[iome][2] > 0 then
                fraction = Provide_Fraction(nextlayer_table[iome][2], 1)
                added_element = " " .. tostring(fraction) .. the_itemOM
            else
                added_element = " " .. the_itemOM
            end

            --reaper.ShowConsoleMsg(added_element .. "\n")
            theresultofprocessOMbars = theresultofprocessOMbars .. added_element
        end
    end
    theresultofprocessOMbars = cbpmfound .. "BPM " .. theresultofprocessOMbars

    return theresultofprocessOMbars
end

function export_ccc()
    ccc_ex_warning = ""
    ccc_export_area = ""
    reaper.PreventUIRefresh(1)
    the_last_ccc_bar_content = "" -- CLEAR OUT THE OLD AND SET UP THE SHELL FOR THE NEW DATA
    _, ctitle_startso = string.find(header_area, "Title: ") -- GET THE PROJECT SETTINGS AND PLACE IN THE SHELL
    ctitle_endso, _ = string.find(header_area, "Writer:")
    _, cwriter_startso = string.find(header_area, "Writer: ")
    cwriter_endso, _ = string.find(header_area, "BPM:")
    _, ckey_startso = string.find(header_area, "Key: ")
    ckey_endso, _ = string.find(header_area, "Swing:")
    _, cbpm_startso = string.find(header_area, "BPM: ")
    cbpm_endso = header_area:find("\n", cbpm_startso) and (header_area:find("\n", cbpm_startso)+1) or #header_area+2
    ctitlefound = string.sub(header_area, ctitle_startso + 1, ctitle_endso - 2)
    cwriterfound = string.sub(header_area, cwriter_startso + 1, cwriter_endso - 2)
    cbpmfound = string.sub(header_area, cbpm_startso + 1, cbpm_endso - 2):gsub("[%s\r\n]", "")
    ckeyfound = string.sub(header_area, ckey_startso + 1, ckey_endso - 2):gsub("[%s\r\n]", "")

    -- https://www.chordsheet.com/song/populate-new?title=Your%20Title&artist=Your%20Artist&chords=A%20B%20C%20D%20%0AA%20B%20C%20D&key=Bbm&bpm=96

    ctitlefound = urlencode(ctitlefound)
    cwriterfound = urlencode(cwriterfound)
    unencoded_keyfound = ckeyfound
    ckeyfound = urlencode(ckeyfound)
    cbpmfound = urlencode(cbpmfound)

    cccchords = process_ccc_bars()
    cccchords = urlencode(cccchords)

    if cccchords ~= "Error..." then
        ulink =
            "https://www.chordsheet.com/song/populate-new?title=" ..
            ctitlefound ..
                "&artist=" ..
                    cwriterfound .. "&chords=" .. cccchords .. "&key=" .. ckeyfound .. "&bpm=" .. cbpmfound .. "&nns=1"

        ccclink = ulink

        --Your%20Title&artist=Your%20Artist&chords=A%20B%20C%20D%20%0AA%20B%20C%20D&key=Bbm&bpm=96"'

        --reaper.ShowConsoleMsg(ccclink..'\n\n')
        ccc_renderd = true
    end
end

char_to_hex = function(c)
    return string.format("%%%02X", string.byte(c))
end

function urlencode(theurl)
    if theurl == nil then
        return
    end
    theurl = theurl:gsub("\n", "\r\n")
    theurl = theurl:gsub("([^%w _%%%-%.~])", char_to_hex)
    theurl = theurl:gsub(" ", "+")
    return theurl

    -- https://gist.github.com/liukun/f9ce7d6d14fa45fe9b924a3eed5c3d99
    -- ref: https://gist.github.com/ignisdesign/4323051
    -- ref: http://stackoverflow.com/questions/20282054/how-to-urldecode-a-request-uri-string-in-lua
    -- to encode table as parameters, see https://github.com/stuartpb/tvtropes-lua/blob/master/urlencode.lua
end

ccc_ex_warning = ""
---------------------------------------------------------Chordsheet Com Create SUB FOR PROCESSESSING ALL THE BARS
function process_ccc_bars()
    thefail = ""
    chord_charting_area = inital_swaps(chord_charting_area)
    local safe_header = Normalize_Form_Line(header_area)

    unfolded_ccc_data, error_zone = form.process_the_form(safe_header, chord_charting_area)
    -- SWALLOW INLINE COMMANDS (=80, =Bb, =75%) before CCC sees them!
    unfolded_ccc_data = unfolded_ccc_data:gsub("=[%w#%%]+%s*", "")
    -- FORM     DEAL WITH UNFOLDING THE FORM
    unfolded_ccc_data = string.gsub(unfolded_ccc_data, "{", "=")
    unfolded_ccc_data = string.gsub(unfolded_ccc_data, "$}", "|")
    unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%$", "")
    --unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%%", "!Repeat!")
    -- CODE THE SIMPLEST AS A OR B SECTIONS DELETE THE REST

    --reaper.ShowConsoleMsg(unfolded_ccc_data.. "\n")

    ::striplabels:: -- REMOVE THE SECTION LABELS
    local in_num = string.len(unfolded_ccc_data)
    section_start, _ = string.find(unfolded_ccc_data, "=")
    _, section_end = string.find(unfolded_ccc_data, "|")
    if section_start ~= nil and section_end ~= nil and section_end > section_start then
    --reaper.ShowConsoleMsg("did find\n")
    --unfolded_ccc_data = string.gsub(unfolded_ccc_data, string.sub(unfolded_ccc_data,section_start,section_end) , "")
    --else
    --reaper.ShowConsoleMsg("didn't find\n")
    end
    if in_num ~= string.len(unfolded_ccc_data) then
        goto striplabels
    end

    -- CONVERT RETURNS TO SPACES

local old_len = 0

    -- CONVERT RETURNS TO SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\n", " ")
    end

    -- CONVERT TABS TO SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\t", " ")
    end

    -- TRIM DOWN TO SINGLE SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "  ", " ")
    end

    -- TRIM BACK RETURNS
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\n\n", "\n")
    end

    -- SEPARATE BRACED MEASURES BY A SPACE
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%]%[", "] [")
    end

    -- TRIM OUT SPACES FROM INSIDE IN BRACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%[ ", "[")
    end

    -- TRIM OUT SPACES FROM INSIDE OUT BRACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " %]", "]")
    end

    -- CONVERT ALL REST TO Chordsheet REST 1 (rr)
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " %- ", " rr ")
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " R ", " rr ")
    end

    -- CONVERT ALL REST TO Chordsheet REST 1 (r)
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " rr ", " r ")
    end

    local inmeasurenow = false -- !!!!!!!!!!!!!!!!   GET THE DATA READY TO BE PUT INTO TABLES ONE CHAR AT A TIME  !!!!!!
    measurechord_count = 0
    rebuild = ""
    for i = 1, string.len(unfolded_ccc_data) do
        if string.sub(unfolded_ccc_data, i, i) == "=" then
            rebuild = rebuild .. string.sub(unfolded_ccc_data, i, i) -- REBUILD WITH SECTION SWAP AS IS
            inmeasurenow = false
        elseif string.sub(unfolded_ccc_data, i, i) == "[" and inmeasurenow == false then
            inmeasurenow = true
            rebuild = rebuild .. string.sub(unfolded_ccc_data, i, i) -- REBUILD WITH IN BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_ccc_data, i, i) == "]" and inmeasurenow == true then
            inmeasurenow = false
            rebuild = rebuild .. string.sub(unfolded_ccc_data, i, i) -- REBUILD WITH OUT BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_ccc_data, i, i) == "]" and inmeasurenow == false then -- WARN WHEN THERE IS A [[ USER ERROR
            thefail = thefail .. 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
        elseif string.sub(unfolded_ccc_data, i, i) == "[" and inmeasurenow == true then -- WARN WHEN THERE IS A ]] USER ERROR
            thefail = thefail .. 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
        elseif string.sub(unfolded_ccc_data, i, i) == " " and inmeasurenow == false then
            rebuild = rebuild .. "," -- CHANGE MEASURE SEPARATORS TO COMMA
        elseif string.sub(unfolded_ccc_data, i, i) == " " and inmeasurenow == true then
            rebuild = rebuild .. ":" -- CHANGE IN MEASURE SEPS TO COLON
        else
            rebuild = rebuild .. string.sub(unfolded_ccc_data, i, i) -- PASS EVERYTHING ELSE AS IS
        end
    end
    ccc_main_bars_table = Split(rebuild, ",") -- PUT THE DATA INTO TABLE

    local warned = false -- PREPING VARIABLES
    local rewarned = false
    local newtablevalue = ""
    local processmore_table = {}
    local ccc_post_table_chord_data = ""

    for ib, vb in pairs(ccc_main_bars_table) do --  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!    DETERMINE IF MULTIBAR !!!!!!!!!!
        if string.find(vb, "%[") then
            processmore_table[ib] = {true, 1} -- TAG AS MULTIBAR IN this TABLE
        elseif string.find(vb, "=") then
            processmore_table[ib] = {false, 0} -- A) SECTION HEADER - NOT A MEASURE
        else
            processmore_table[ib] = {false, 1} -- TAG AS A SINGLE BAR
        end
        --reaper.ShowConsoleMsg(tostring(processmore_table[ib][1]).."\n")
    end

    for ipm, vpm in pairs(processmore_table) do -- !!!!!!!!!!!!!!!!!!!!!!!!!!!!!    DEAL WITH ALL THE MULTIBARS     !!!!!!!
        barmultiplier = 0
        if processmore_table[ipm][1] then
            if string.sub(ccc_main_bars_table[ipm], 1, 1) ~= "[" then --   CHECK TO SEE IF MULTIBAR
                if string.find(ccc_main_bars_table[ipm], ":") then
                    startsbrace, endbrace = string.find(ccc_main_bars_table[ipm], "%[", 1)
                    --reaper.ShowConsoleMsg(startsbrace.."\n")
                    barmultiplier = tonumber(string.sub(ccc_main_bars_table[ipm], 1, startsbrace - 1))
                    if barmultiplier ~= nil and barmultiplier ~= 1 then -- MULTIBAR WITH MULTI CHORDS = BAD
                        if warned == false then
                            ccc_ex_warning =
                                ccc_ex_warning ..
                                '- Multibars with more than one chord are not supported in Chordsheet.com export\nbecause they easily result in rhythms Chordsheet.com can not accept as input.\nThese measures have been rendered as "NC" which will help you find \nand adjust them.\n\n'
                            warned = true
                        end
                        newtablevalue = "NC "
                        for count = 1, barmultiplier - 1, 1 do
                            newtablevalue = newtablevalue .. "NC "
                        end
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = barmultiplier
                    elseif barmultiplier ~= nil and barmultiplier == 1 then
                        newtablevalue =
                            string.sub(ccc_main_bars_table[ipm], startsbrace, string.len(ccc_main_bars_table[ipm]))

                        processmore_table[ipm][1] = true
                        processmore_table[ipm][2] = 0
                    else -- LIKELY USER SCREW UP NON NUMBER MULTIBAR ie G[2m 5]
                        ccc_ex_warning =
                            ccc_ex_warning ..
                            '- Looks like your chord entry has formatting error.\nIt has been rendered as "NC" so you can find and manually adjust the error.'
                        newtablevalue = "NC "
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    end
                else -- ONLY ONE INTERNAL CHORD ALL GOOD
                    startsbrace, endbrace = string.find(ccc_main_bars_table[ipm], "%[", 1)
                    --reaper.ShowConsoleMsg(startsbrace.."\n")
                    barmultiplier = tonumber(string.sub(ccc_main_bars_table[ipm], 1, startsbrace - 1))
                    if barmultiplier ~= nil then ---!!!!!!!!!!!!!!!!!!! THIS WORKS BUT SHOULDN'T !!! WHY ???????????
                        newtablevalue_part =
                            string.sub(
                            ccc_main_bars_table[ipm],
                            startsbrace + 1,
                            string.len(ccc_main_bars_table[ipm]) - 1
                        )
                        for count = 1, barmultiplier, 1 do
                            newtablevalue = newtablevalue .. " " .. newtablevalue_part .. " "
                        end
                        processmore_table[ipm][2] = barmultiplier
                    else -- LIKELY USER ERROR - ONLY 1 INTERNAL CHORD, BUT BAD MULTI ie G[4]
                        ccc_ex_warning =
                            ccc_ex_warning ..
                            "- Looks like your chord entry has formatting error.\nIt has been rendered as " ..
                                string.sub(
                                    ccc_main_bars_table[ipm],
                                    startsbrace + 1,
                                    string.len(ccc_main_bars_table[ipm]) - 1
                                ) ..
                                    " so you can find and manually adjust the error.\n"
                        newtablevalue =
                            string.sub(
                            ccc_main_bars_table[ipm],
                            startsbrace + 1,
                            string.len(ccc_main_bars_table[ipm]) - 1
                        )
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    end
                end
                ccc_main_bars_table[ipm] = newtablevalue
            end
        --reaper.ShowConsoleMsg(tostring(processmore_table[ib][1]).."\n")
        end
    end
    ccc_measurecount_total = 0 -- LABEL ALL THE MEASURES ACCORDING TO THEIR MEASURE NUMBER
    for i, v in pairs(processmore_table) do
        ccc_measurecount_total = ccc_measurecount_total + processmore_table[i][2]
        processmore_table[i][3] = ccc_measurecount_total
    end

    in_item_table = {} --  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!! DEAL WITH BRACED MEASURE INTERNALS
    for i, v in pairs(processmore_table) do
        if processmore_table[i][1] then
            inmeasure_table = Split(string.sub(ccc_main_bars_table[i], 2, string.len(ccc_main_bars_table[i]) - 1), ":")
            --reaper.ShowConsoleMsg(string.sub(ccc_main_bars_table[i],2,string.len(ccc_main_bars_table[i])-1) .. "\n")
            buileroo = ""
            split_mult_total = 0
            chord_count_total = 0
            in_item_table = {}
            for ibt, vbt in pairs(inmeasure_table) do
                chord_count_total = chord_count_total + 1

                item_split_starter, item_split_ender = string.find(vbt, "%(", 1)
                if item_split_starter ~= nil then
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. " Cell: " .. in_item_table[ibt][2] .. "\n")
                    --reaper.ShowConsoleMsg("found it\n")
                    split_mult = tonumber(string.sub(vbt, 1, item_split_starter - 1))
                    split_mult_total = split_mult_total + split_mult
                    in_item_table[ibt] = {split_mult, string.sub(vbt, item_split_starter + 1, string.len(vbt) - 1)}
                else
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. " Cell: " .. in_item_table[ibt][2] .. "\n")
                    --reaper.ShowConsoleMsg("nope\n")
                    split_mult = 1
                    split_mult_total = split_mult_total + split_mult
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. ' string = ' .. string.sub(vbt,1,string.len(vbt)) .. "\n")
                    in_item_table[ibt] = {1, vbt}
                end
            end
            ----------------------------------------------------------------------------------------

            for ig, vg in pairs(in_item_table) do
                addstart = 1
                if string.sub(vg[2], 1, 1) == " " then
                    addstart = 2
                else
                end
                if string.sub(vg[2], addstart, addstart) == "^" then
                    if string.sub(vg[2], addstart + 1, addstart + 1) == "^" then
                        addstart = addstart + 2
                    else
                        addstart = addstart + 1
                    end
                else
                end
                if string.sub(vg[2], addstart, addstart) == "b" or string.sub(vg[2], addstart, addstart) == "#" then
                    addstart = addstart + 2
                else
                    addstart = addstart + 1
                end
                endtype, _ = string.find(vg[2], "/")
                if endtype ~= nil then
                    endtype = endtype - 1
                end
                if endtype == nil then
                    endtype, _ = string.find(string.sub(vg[2], 2, string.len(vg[2])), " ")
                end
                if endtype == nil then
                    endtype = string.len(vg[2])
                end
                replacetype = string.sub(vg[2], addstart, endtype)
                --reaper.ShowConsoleMsg(replacetype .. "\n")
                if musictheory.to_ccc_translation[replacetype] ~= nil then
                    in_item_table[ig][2] =
                        string.sub(vg[2], 1, addstart - 1) ..
                        musictheory.to_ccc_translation[replacetype] .. string.sub(vg[2], endtype + 1, string.len(vg[2]))
                end
            end

            ----------------------------------------------------------------------------------------
            if chord_count_total == 1 then
                buileroo = in_item_table[1][2] .. " "
            elseif chord_count_total == 2 and in_item_table[1][1] == in_item_table[2][1] then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and tonumber(in_item_table[1][1]) == 3 and tonumber(in_item_table[2][1]) == 1 then
                buileroo = in_item_table[1][2] .. "_/_/_" .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 3 then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_/_/ "
            elseif chord_count_total == 2 and in_item_table[1][1] > in_item_table[2][1] then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. ccc_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and in_item_table[1][1] < in_item_table[2][1] then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. ccc_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. " "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 2 and tonumber(in_item_table[2][1]) == 1 and
                    tonumber(in_item_table[3][1]) == 1
             then
                buileroo = in_item_table[1][2] .. "_/_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 1 and
                    tonumber(in_item_table[3][1]) == 2
             then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. "_/ "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 2 and
                    tonumber(in_item_table[3][1]) == 1
             then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_/_" .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) > tonumber(in_item_table[2][1]) and
                    tonumber(in_item_table[1][1]) > tonumber(in_item_table[3][1])
             then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. " "
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. ccc_main_bars_table[i] .. " may have been simplified.\n"
            elseif
                chord_count_total == 3 and tonumber(in_item_table[3][1]) > tonumber(in_item_table[1][1]) and
                    tonumber(in_item_table[3][1]) > tonumber(in_item_table[2][1])
             then
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. " "
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. ccc_main_bars_table[i] .. " may have been simplified.\n"
            elseif
                chord_count_total == 3 and tonumber(in_item_table[2][1]) > tonumber(in_item_table[1][1]) and
                    tonumber(in_item_table[2][1]) > tonumber(in_item_table[3][1])
             then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. ccc_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 4 and tonumber(in_item_table[1][1]) == tonumber(in_item_table[2][1]) and
                    tonumber(in_item_table[1][1]) == tonumber(in_item_table[3][1]) and
                    tonumber(in_item_table[1][1]) == tonumber(in_item_table[4][1])
             then
                buileroo =
                    in_item_table[1][2] ..
                    "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. "_" .. in_item_table[4][2] .. " "
            elseif chord_count_total == 4 and split_mult_total > 4 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] ..
                            " " ..
                                "\nthe rhythm of chords " ..
                                    ccc_main_bars_table[i] .. "\n was simplified due to Chord Sheet limititations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" .. in_item_table[2][2] .. "_" .. in_item_table[3][2] .. "_" .. in_item_table[4][2] .. " "
            elseif chord_count_total == 5 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. " rhythm could not be rendered due to Chord Sheet limitations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" ..
                        in_item_table[2][2] ..
                            "_" ..
                                in_item_table[3][2] .. "_" .. in_item_table[4][2] .. "_" .. in_item_table[5][2] .. " "
            elseif chord_count_total == 6 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. " rhythm could not be rendered due to Chord Sheet limitations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" ..
                        in_item_table[2][2] ..
                            "_" ..
                                in_item_table[3][2] ..
                                    "_" ..
                                        in_item_table[4][2] ..
                                            "_" .. in_item_table[5][2] .. "_" .. in_item_table[6][2] .. " "
            elseif chord_count_total == 7 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. " rhythm could not be rendered due to Chord Sheet limitations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" ..
                        in_item_table[2][2] ..
                            "_" ..
                                in_item_table[3][2] ..
                                    "_" ..
                                        in_item_table[4][2] ..
                                            "_" ..
                                                in_item_table[5][2] ..
                                                    "_" .. in_item_table[6][2] .. "_" .. in_item_table[7][2] .. " "
            elseif chord_count_total == 8 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. " rhythm could not be rendered due to Chord Sheet limitations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" ..
                        in_item_table[2][2] ..
                            "_" ..
                                in_item_table[3][2] ..
                                    "_" ..
                                        in_item_table[4][2] ..
                                            "_" ..
                                                in_item_table[5][2] ..
                                                    "_" ..
                                                        in_item_table[6][2] ..
                                                            "_" ..
                                                                in_item_table[7][2] .. "_" .. in_item_table[8][2] .. " "
            elseif chord_count_total > 8 then
                ccc_ex_warning =
                    ccc_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] ..
                            " " ..
                                ccc_main_bars_table[i] ..
                                    "\nonly the chords " ..
                                        in_item_table[1][2] ..
                                            " " ..
                                                in_item_table[2][2] ..
                                                    " " ..
                                                        in_item_table[3][2] ..
                                                            " " ..
                                                                in_item_table[4][2] ..
                                                                    " " ..
                                                                        in_item_table[5][2] ..
                                                                            " " ..
                                                                                in_item_table[6][2] ..
                                                                                    " " ..
                                                                                        in_item_table[7][2] ..
                                                                                            " " ..
                                                                                                in_item_table[8][2] ..
                                                                                                    "\n could be rendered due to Chord Sheet limit of 8 chords per bar.\n"
                buileroo =
                    in_item_table[1][2] ..
                    "_" ..
                        in_item_table[2][2] ..
                            "_" ..
                                in_item_table[3][2] ..
                                    "_" ..
                                        in_item_table[4][2] ..
                                            "_" ..
                                                in_item_table[5][2] ..
                                                    "_" ..
                                                        in_item_table[6][2] ..
                                                            "_" ..
                                                                in_item_table[7][2] .. "_" .. in_item_table[8][2] .. " "
            else
                buileroo = ccc_main_bars_table[i]
            end

            ccc_main_bars_table[i] = buileroo
        else
            this_single_chord = ccc_main_bars_table[i]
            addstart = 1
            if string.sub(this_single_chord, 1, 1) == " " then
                addstart = 2
            else
            end
            if string.sub(this_single_chord, addstart, addstart) == "<" then
                if string.sub(this_single_chord, addstart + 1, addstart + 1) == "<" then
                    addstart = addstart + 2
                else
                    addstart = addstart + 1
                end
            else
            end
            if
                string.sub(this_single_chord, addstart, addstart) == "b" or
                    string.sub(this_single_chord, addstart, addstart) == "#"
             then
                addstart = addstart + 2
            else
                addstart = addstart + 1
            end
            endtype, _ = string.find(this_single_chord, "/")
            if endtype ~= nil then
                endtype = endtype - 1
            end
            if endtype == nil then
                endtype, _ = string.find(string.sub(this_single_chord, 2, string.len(this_single_chord)), " ")
            end
            if endtype == nil then
                endtype = string.len(this_single_chord)
            end
            replacetype = string.sub(this_single_chord, addstart, endtype)
            --reaper.ShowConsoleMsg(replacetype .. "\n")
            if musictheory.to_ccc_translation[replacetype] ~= nil then
                ccc_main_bars_table[i] =
                    string.sub(this_single_chord, 1, addstart - 1) ..
                    musictheory.to_ccc_translation[replacetype] ..
                        string.sub(this_single_chord, endtype + 1, string.len(this_single_chord))
            end
        end
    end

    for i, v in pairs(ccc_main_bars_table) do --  DEAL WITH REPEATS ON THE WAY TO TEXT
        if v == "!Repeat!" then
            ccc_post_table_chord_data = ccc_post_table_chord_data .. "  " .. the_last_ccc_bar_content
        else
            ccc_post_table_chord_data = ccc_post_table_chord_data .. "  " .. v
            the_last_ccc_bar_content = v
        end
    end

    --ccc_post_table_chord_data = string.gsub(ccc_post_table_chord_data, "| Ã‚ |", "|A) ")    -- SWAP OUT FOR A)
    --ccc_post_table_chord_data = string.gsub(ccc_post_table_chord_data, "| Ã… |", "|B) ")      -- AND B) SECTION MARKS
    --ccc_post_table_chord_data = string.gsub(ccc_post_table_chord_data, "<<", "")      -- SWAP OUT FOR 16th
    --ccc_post_table_chord_data = string.gsub(ccc_post_table_chord_data, "<", "")          -- AND 8th PUSHES IN ccc FORMAT

    --reaper.ShowConsoleMsg("cf = "..unencoded_keyfound.. "\n")
    ccc_key_shift = musictheory.key_table[unencoded_keyfound]

    if ccc_key_shift ~= nil then
        --reaper.ShowConsoleMsg("cccf = "..tostring(ccc_flat).. "\n")
        --reaper.ShowConsoleMsg("cccks = "..ccc_key_shift.. "\n")

        ccc_flat = musictheory.is_it_flat_table[ckeyfound]
    else
        --reaper.ShowConsoleMsg("Check your key.\nNumbers2Notes, like many Nashville Number System users, does not use minor keys.\n Instead, use the relative major and write your charts with the focus on 6m rather than 1.\n")

        return "Error...", 0, "Check your key.\nNumbers2Notes, like many Nashville Number System users, does not use minor keys.\n Instead, use the relative major and write your charts with the focus on 6m rather than 1.\n"
    end

    for i, v in pairs(musictheory.cccroot_table) do
        if v + ccc_key_shift >= 12 then
            totalshift = v + ccc_key_shift - 12
        elseif v + ccc_key_shift < 0 then
            totalshift = v + ccc_key_shift + 12
        else
            totalshift = v + ccc_key_shift
        end
        --reaper.ShowConsoleMsg("ccctf = "..tostring(totalshift).. "\n")
        if ccc_flat then
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, " " .. i, musictheory.flats_table[totalshift])
        else
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, " " .. i, musictheory.sharps_table[totalshift])
        end
    end

    for i, v in pairs(musictheory.cccroot_table) do
        if v + ccc_key_shift >= 12 then
            totalshift = v + ccc_key_shift - 12
        elseif v + ccc_key_shift < 0 then
            totalshift = v + ccc_key_shift + 12
        else
            totalshift = v + ccc_key_shift
        end
        --reaper.ShowConsoleMsg("ccctf = "..tostring(totalshift).. "\n")
        if ccc_flat then
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, "/" .. i, "/" .. musictheory.flats_table[totalshift])
        else
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, "/" .. i, "/" .. musictheory.sharps_table[totalshift])
        end
    end

    for i, v in pairs(musictheory.cccroot_table) do
        if v + ccc_key_shift >= 12 then
            totalshift = v + ccc_key_shift - 12
        elseif v + ccc_key_shift < 0 then
            totalshift = v + ccc_key_shift + 12
        else
            totalshift = v + ccc_key_shift
        end
        --reaper.ShowConsoleMsg("ccctf = "..tostring(totalshift).. "\n")
        if ccc_flat then
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, "_" .. i, "_" .. musictheory.flats_table[totalshift])
        else
            ccc_post_table_chord_data =
                string.gsub(ccc_post_table_chord_data, "_" .. i, "_" .. musictheory.sharps_table[totalshift])
        end
    end

    ::doubleclean:: -- CONVERT RETURNS TO SPACES
    in_num = string.len(ccc_post_table_chord_data)
    ccc_post_table_chord_data = string.gsub(ccc_post_table_chord_data, "  ", " ")
    if in_num ~= string.len(ccc_post_table_chord_data) then
        goto doubleclean
    end

    last_ccc_rebuild_for_4bar_lines = ""
    spacecounter = 1
    for i = 1, string.len(ccc_post_table_chord_data), 1 do
        if string.sub(ccc_post_table_chord_data, i, i) == " " then
            if spacecounter == 4 then
                spacecounter = 1
                last_ccc_rebuild_for_4bar_lines = last_ccc_rebuild_for_4bar_lines .. "\n"
            else
                spacecounter = spacecounter + 1
                last_ccc_rebuild_for_4bar_lines =
                    last_ccc_rebuild_for_4bar_lines .. string.sub(ccc_post_table_chord_data, i, i)
            end
        elseif string.sub(ccc_post_table_chord_data, i, i) == "|" then
            last_ccc_rebuild_for_4bar_lines = last_ccc_rebuild_for_4bar_lines .. "\n"
            spacecounter = 0
        else
            last_ccc_rebuild_for_4bar_lines =
                last_ccc_rebuild_for_4bar_lines .. string.sub(ccc_post_table_chord_data, i, i)
        end
    end
    ccc_post_table_chord_data = last_ccc_rebuild_for_4bar_lines

    the_ccc_bar_count = 0
    --reaper.ShowConsoleMsg("\n-----------------------------------------\n")
    for i, v in pairs(processmore_table) do
        the_ccc_bar_count = the_ccc_bar_count + tonumber(processmore_table[i][2])
        --reaper.ShowConsoleMsg("COUNT = " .. tonumber(processmore_table[i][2]) .. "TOTAL = " .. the_ccc_bar_count .. "\n")
    end
    return ccc_post_table_chord_data, the_ccc_bar_count, thefail
end

the_last_BIAB_bar_content = ""
function export_biab()
    biab_ex_warning = ""
    biab_export_area = ""
    reaper.PreventUIRefresh(1)
    the_last_BIAB_bar_content = "" -- CLEAR OUT THE OLD AND SET UP THE SHELL FOR THE NEW DATA
    local headshell =
        [[
"[Song]
[Title !W! - !T!]
[Key !K!] 
[Tempo !B!]
[Form 1-!F!*1]
[.sty _!S!.sty]
[Chords]
[Fix]
!C!
[ChordsEnd]
[SongEnd]"]]
    to_biab_export_area = headshell
    _, title_startso = string.find(header_area, "Title: ") -- GET THE PROJECT SETTINGS AND PLACE IN THE SHELL
    title_endso, _ = string.find(header_area, "Writer:")
    _, writer_startso = string.find(header_area, "Writer: ")
    writer_endso, _ = string.find(header_area, "BPM:")
    _, key_startso = string.find(header_area, "Key: ")
    key_endso, _ = string.find(header_area, "Swing:")
    _, bpm_startso = string.find(header_area, "BPM: ")
    bpm_endso = header_area:find("\n", bpm_startso) and (header_area:find("\n", bpm_startso)+1) or #header_area+2
    titlefound = string.sub(header_area, title_startso + 1, title_endso - 2)
    writerfound = string.sub(header_area, writer_startso + 1, writer_endso - 2)
    bpmfound = string.sub(header_area, bpm_startso + 1, bpm_endso - 2)
    keyfound = string.sub(header_area, key_startso + 1, key_endso - 2)
    to_biab_export_area = string.gsub(to_biab_export_area, "!W!", writerfound)
    to_biab_export_area = string.gsub(to_biab_export_area, "!T!", titlefound)
    to_biab_export_area = string.gsub(to_biab_export_area, "!K!", keyfound)
    to_biab_export_area = string.gsub(to_biab_export_area, "!B!", bpmfound)
    to_biab_export_area = string.gsub(to_biab_export_area, "!S!", biab_style)
    biab_bars, biab_bar_count = process_biab_bars() -- MOST WORK IS HERE IN THIS SUB
    to_biab_export_area = string.gsub(to_biab_export_area, "!F!", biab_bar_count)
    to_biab_export_area = string.gsub(to_biab_export_area, "!C!", biab_bars)
    if string.len(biab_ex_warning) > 0 then
        biab_export_area = biab_ex_warning .. "_____________________________________\n\n" .. to_biab_export_area
    else
        biab_export_area = to_biab_export_area
    end
    reaper.PreventUIRefresh(-1)
end

biab_ex_warning = ""
---------------------------------------------------------BIAB SUB FOR PROCESSESSING ALL THE BARS
function process_biab_bars()
    thefail = ""
    chord_charting_area = inital_swaps(chord_charting_area)
    local safe_header = Normalize_Form_Line(header_area)
    unfolded_biab_data, error_zone = form.process_the_form(safe_header, chord_charting_area)

    -- SWALLOW INLINE COMMANDS before BIAB sees them!
    unfolded_biab_data = unfolded_biab_data:gsub("=[%w#%%]+%s*", "")

    -- FORM     DEAL WITH UNFOLDING THE FORM
    unfolded_biab_data = string.gsub(unfolded_biab_data, "{$Intro$}", "Ã‚")
    unfolded_biab_data = string.gsub(unfolded_biab_data, "{$Verse$}", "Ã‚")
    unfolded_biab_data = string.gsub(unfolded_biab_data, "{$Chorus$}", "Ã…")
    unfolded_biab_data = string.gsub(unfolded_biab_data, "{$Outro$}", "Ã…")
    unfolded_biab_data = string.gsub(unfolded_biab_data, "%%", "!Repeat!")
    -- CODE THE SIMPLEST AS A OR B SECTIONS DELETE THE REST

    ::striplabels:: -- REMOVE THE SECTION LABELS
    local in_num = string.len(unfolded_biab_data)
    section_start, _ = string.find(unfolded_biab_data, "{%$")
    _, section_end = string.find(unfolded_biab_data, "%$}")
    if section_start ~= nil and section_end ~= nil and section_end > section_start then
        --reaper.ShowConsoleMsg("did find\n")
        unfolded_biab_data =
            string.gsub(unfolded_biab_data, string.sub(unfolded_biab_data, section_start, section_end), "")
    --else
    --reaper.ShowConsoleMsg("didn't find\n")
    end
    if in_num ~= string.len(unfolded_biab_data) then
        goto striplabels
    end

    -- CONVERT RETURNS TO SPACES

    ::flaten:: -- CONVERT RETURNS TO SPACES
    in_num = string.len(unfolded_biab_data)
    unfolded_biab_data = string.gsub(unfolded_biab_data, "\n", " ")
    if in_num ~= string.len(unfolded_biab_data) then
        goto flaten
    end

local old_len = 0

    -- CONVERT RETURNS TO SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\n", " ")
    end

    -- CONVERT TABS TO SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\t", " ")
    end

    -- TRIM DOWN TO SINGLE SPACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "  ", " ")
    end

    -- TRIM BACK RETURNS
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "\n\n", "\n")
    end

    -- SEPARATE BRACED MEASURES BY A SPACE
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%]%[", "] [")
    end

    -- TRIM OUT SPACES FROM INSIDE IN BRACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, "%[ ", "[")
    end

    -- TRIM OUT SPACES FROM INSIDE OUT BRACES
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " %]", "]")
    end

    -- CONVERT ALL REST TO Chordsheet REST 1 (rr)
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " %- ", " rr ")
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " R ", " rr ")
    end

    -- CONVERT ALL REST TO Chordsheet REST 1 (r)
    old_len = 0
    while old_len ~= string.len(unfolded_ccc_data) do
        old_len = string.len(unfolded_ccc_data)
        unfolded_ccc_data = string.gsub(unfolded_ccc_data, " rr ", " r ")
    end

    local inmeasurenow = false -- !!!!!!!!!!!!!!!!   GET THE DATA READY TO BE PUT INTO TABLES ONE CHAR AT A TIME  !!!!!!
    measurechord_count = 0
    rebuild = ""
    for i = 1, string.len(unfolded_biab_data) do
        if string.sub(unfolded_biab_data, i, i) == "Ã‚" or string.sub(unfolded_biab_data, i, i) == "Ã…" then
            rebuild = rebuild .. string.sub(unfolded_biab_data, i, i) -- REBUILD WITH SECTION SWAP AS IS
            inmeasurenow = false
        elseif string.sub(unfolded_biab_data, i, i) == "[" and inmeasurenow == false then
            inmeasurenow = true
            rebuild = rebuild .. string.sub(unfolded_biab_data, i, i) -- REBUILD WITH IN BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_biab_data, i, i) == "]" and inmeasurenow == true then
            inmeasurenow = false
            rebuild = rebuild .. string.sub(unfolded_biab_data, i, i) -- REBUILD WITH OUT BRACE AS IS (UNLESS...)
        elseif string.sub(unfolded_biab_data, i, i) == "]" and inmeasurenow == false then -- WARN WHEN THERE IS A [[ USER ERROR
            thefail = thefail .. 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
        elseif string.sub(unfolded_biab_data, i, i) == "[" and inmeasurenow == true then -- WARN WHEN THERE IS A ]] USER ERROR
            thefail = thefail .. 'Incident of mismatched braces.  Make sure to use "[" and "]" in pairs.\n'
        elseif string.sub(unfolded_biab_data, i, i) == " " and inmeasurenow == false then
            rebuild = rebuild .. "," -- CHANGE MEASURE SEPARATORS TO COMMA
        elseif string.sub(unfolded_biab_data, i, i) == " " and inmeasurenow == true then
            rebuild = rebuild .. ":" -- CHANGE IN MEASURE SEPS TO COLON
        else
            rebuild = rebuild .. string.sub(unfolded_biab_data, i, i) -- PASS EVERYTHING ELSE AS IS
        end
    end
    BIAB_main_bars_table = Split(rebuild, ",") -- PUT THE DATA INTO TABLE

    local warned = false -- PREPING VARIABLES
    local rewarned = false
    local newtablevalue = ""
    local processmore_table = {}
    local BIAB_post_table_chord_data = ""

    for ib, vb in pairs(BIAB_main_bars_table) do --  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!    DETERMINE IF MULTIBAR !!!!!!!!!!
        if string.find(vb, "%[") then
            processmore_table[ib] = {true, 1} -- TAG AS MULTIBAR IN this TABLE
        elseif string.find(vb, "Ã‚") then
            processmore_table[ib] = {false, 0} -- A) SECTION HEADER - NOT A MEASURE
        elseif string.find(vb, "Ã…") then
            processmore_table[ib] = {false, 0} -- B) SECTION HEADER - NOT A MEASURE
        else
            processmore_table[ib] = {false, 1} -- TAG AS A SINGLE BAR
        end
        --reaper.ShowConsoleMsg(tostring(processmore_table[ib][1]).."\n")
    end

    for ipm, vpm in pairs(processmore_table) do -- !!!!!!!!!!!!!!!!!!!!!!!!!!!!!    DEAL WITH ALL THE MULTIBARS     !!!!!!!
        barmultiplier = 0
        if processmore_table[ipm][1] then
            if string.sub(BIAB_main_bars_table[ipm], 1, 1) ~= "[" then --   CHECK TO SEE IF MULTIBAR
                if string.find(BIAB_main_bars_table[ipm], ":") then
                    startsbrace, endbrace = string.find(BIAB_main_bars_table[ipm], "%[", 1)
                    --reaper.ShowConsoleMsg(startsbrace.."\n")
                    barmultiplier = tonumber(string.sub(BIAB_main_bars_table[ipm], 1, startsbrace - 1))
                    if barmultiplier ~= nil and barmultiplier ~= 1 then -- MULTIBAR WITH MULTI CHORDS = BAD
                        if warned == false then
                            biab_ex_warning =
                                biab_ex_warning ..
                                '- Multibars with more than one chord are not supported in BIAB export\nbecause they easily result in rhythms BIAB can not accept as input.\nThese measures have been rendered as "1.d" which will sound drums only\nallowing you to find and adjust them.\n\n'
                            warned = true
                        end
                        newtablevalue = "1.d"
                        for count = 1, barmultiplier - 1, 1 do
                            newtablevalue = newtablevalue .. " | "
                        end
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = barmultiplier
                    elseif barmultiplier ~= nil and barmultiplier == 1 then -- THERE IS A 1 MULTIBAR - JUST REMOVE MULTI
                        newtablevalue =
                            string.sub(
                            BIAB_main_bars_table[ipm],
                            startsbrace + 1,
                            string.len(BIAB_main_bars_table[ipm]) - 1
                        )
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    else -- LIKELY USER SCREW UP NON NUMBER MULTIBAR ie G[2m 5]
                        biab_ex_warning =
                            biab_ex_warning ..
                            '- Looks like your chord entry has formatting error.\nIt has been rendered as "1b.d" so you can find and manually adjust the error.'
                        newtablevalue = "1b.d"
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    end
                else -- ONLY ONE INTERNAL CHORD ALL GOOD
                    startsbrace, endbrace = string.find(BIAB_main_bars_table[ipm], "%[", 1)
                    --reaper.ShowConsoleMsg(startsbrace.."\n")
                    barmultiplier = tonumber(string.sub(BIAB_main_bars_table[ipm], 1, startsbrace - 1))
                    if barmultiplier ~= nil and barmultiplier == 1 then -- THERE IS A 1 MULTIBAR - JUST REMOVE MULTI
                        newtablevalue =
                            string.sub(
                            BIAB_main_bars_table[ipm],
                            startsbrace + 1,
                            string.len(BIAB_main_bars_table[ipm]) - 1
                        )
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    elseif barmultiplier ~= nil then ---!!!!!!!!!!!!!!!!!!! THIS WORKS BUT SHOULDN'T !!! WHY ???????????
                        newtablevalue =
                            string.sub(
                            BIAB_main_bars_table[ipm],
                            startsbrace,
                            string.len(BIAB_main_bars_table[ipm]) - 1
                        )
                        for count = 1, barmultiplier - 1, 1 do
                            newtablevalue = newtablevalue .. " | "
                        end
                        processmore_table[ipm][2] = barmultiplier
                    else -- LIKELY USER ERROR - ONLY 1 INTERNAL CHORD, BUT BAD MULTI ie G[4]
                        biab_ex_warning =
                            biab_ex_warning ..
                            "- Looks like your chord entry has formatting error.\nIt has been rendered as " ..
                                string.sub(
                                    BIAB_main_bars_table[ipm],
                                    startsbrace + 1,
                                    string.len(BIAB_main_bars_table[ipm]) - 1
                                ) ..
                                    " so you can find and manually adjust the error.\n"
                        newtablevalue =
                            string.sub(
                            BIAB_main_bars_table[ipm],
                            startsbrace + 1,
                            string.len(BIAB_main_bars_table[ipm]) - 1
                        )
                        processmore_table[ipm][1] = false
                        processmore_table[ipm][2] = 1
                    end
                end
                BIAB_main_bars_table[ipm] = newtablevalue
            end
        --reaper.ShowConsoleMsg(tostring(processmore_table[ib][1]).."\n")
        end
    end
    biab_measurecount_total = 0 -- LABEL ALL THE MEASURES ACCORDING TO THEIR MEASURE NUMBER
    for i, v in pairs(processmore_table) do
        biab_measurecount_total = biab_measurecount_total + processmore_table[i][2]
        processmore_table[i][3] = biab_measurecount_total
    end

    in_item_table = {} --  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!! DEAL WITH BRACED MEASURE INTERNALS
    for i, v in pairs(processmore_table) do
        if processmore_table[i][1] then
            inmeasure_table =
                Split(string.sub(BIAB_main_bars_table[i], 2, string.len(BIAB_main_bars_table[i]) - 1), ":")
            --reaper.ShowConsoleMsg(string.sub(BIAB_main_bars_table[i],2,string.len(BIAB_main_bars_table[i])-1) .. "\n")
            buileroo = ""
            split_mult_total = 0
            chord_count_total = 0
            in_item_table = {}
            for ibt, vbt in pairs(inmeasure_table) do
                chord_count_total = chord_count_total + 1

                item_split_starter, item_split_ender = string.find(vbt, "%(", 1)
                if item_split_starter ~= nil then
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. " Cell: " .. in_item_table[ibt][2] .. "\n")
                    --reaper.ShowConsoleMsg("found it\n")
                    split_mult = tonumber(string.sub(vbt, 1, item_split_starter - 1))
                    split_mult_total = split_mult_total + split_mult
                    in_item_table[ibt] = {split_mult, string.sub(vbt, item_split_starter + 1, string.len(vbt) - 1)}
                else
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. " Cell: " .. in_item_table[ibt][2] .. "\n")
                    --reaper.ShowConsoleMsg("nope\n")
                    split_mult = 1
                    split_mult_total = split_mult_total + split_mult
                    --reaper.ShowConsoleMsg("splitmult = ".. split_mult .. " SplitMult Total = " .. split_mult_total .. ' string = ' .. string.sub(vbt,1,string.len(vbt)) .. "\n")
                    in_item_table[ibt] = {1, vbt}
                end
            end
            ----------------------------------------------------------------------------------------

            for ig, vg in pairs(in_item_table) do
                addstart = 1
                if string.sub(vg[2], 1, 1) == " " then
                    addstart = 2
                else
                end
                if string.sub(vg[2], addstart, addstart) == "^" then
                    if string.sub(vg[2], addstart + 1, addstart + 1) == "^" then
                        addstart = addstart + 2
                    else
                        addstart = addstart + 1
                    end
                else
                end
                if string.sub(vg[2], addstart, addstart) == "b" or string.sub(vg[2], addstart, addstart) == "#" then
                    addstart = addstart + 2
                else
                    addstart = addstart + 1
                end
                endtype, _ = string.find(vg[2], "/")
                if endtype ~= nil then
                    endtype = endtype - 1
                end
                if endtype == nil then
                    endtype, _ = string.find(string.sub(vg[2], 2, string.len(vg[2])), " ")
                end
                if endtype == nil then
                    endtype = string.len(vg[2])
                end
                replacetype = string.sub(vg[2], addstart, endtype)
                --reaper.ShowConsoleMsg(replacetype .. "\n")
                if musictheory.to_biab_translation[replacetype] ~= nil then
                    in_item_table[ig][2] =
                        string.sub(vg[2], 1, addstart - 1) ..
                        musictheory.to_biab_translation[replacetype] ..
                            string.sub(vg[2], endtype + 1, string.len(vg[2]))
                end
            end

            ----------------------------------------------------------------------------------------
            if chord_count_total == 1 then
                buileroo = in_item_table[1][2] .. " "
            elseif chord_count_total == 2 and in_item_table[1][1] == in_item_table[2][1] then
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and tonumber(in_item_table[1][1]) == 3 and tonumber(in_item_table[2][1]) == 1 then
                buileroo = in_item_table[1][2] .. " / / " .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 3 then
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " / / "
            elseif chord_count_total == 2 and in_item_table[1][1] > in_item_table[2][1] then
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. BIAB_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. " / / " .. in_item_table[2][2] .. " "
            elseif chord_count_total == 2 and in_item_table[1][1] < in_item_table[2][1] then
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. BIAB_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " / / "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 2 and tonumber(in_item_table[2][1]) == 1 and
                    tonumber(in_item_table[3][1]) == 1
             then
                buileroo = in_item_table[1][2] .. " / " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 1 and
                    tonumber(in_item_table[3][1]) == 2
             then
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " / "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) == 1 and tonumber(in_item_table[2][1]) == 2 and
                    tonumber(in_item_table[3][1]) == 1
             then
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " / " .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 3 and tonumber(in_item_table[1][1]) > tonumber(in_item_table[2][1]) and
                    tonumber(in_item_table[1][1]) > tonumber(in_item_table[3][1])
             then
                buileroo = in_item_table[1][2] .. " / " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " "
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. BIAB_main_bars_table[i] .. " may have been simplified.\n"
            elseif
                chord_count_total == 3 and tonumber(in_item_table[3][1]) > tonumber(in_item_table[1][1]) and
                    tonumber(in_item_table[3][1]) > tonumber(in_item_table[2][1])
             then
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " / "
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. BIAB_main_bars_table[i] .. " may have been simplified.\n"
            elseif
                chord_count_total == 3 and tonumber(in_item_table[2][1]) > tonumber(in_item_table[1][1]) and
                    tonumber(in_item_table[2][1]) > tonumber(in_item_table[3][1])
             then
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] .. "\n" .. BIAB_main_bars_table[i] .. " may have been simplified.\n"
                buileroo = in_item_table[1][2] .. " " .. in_item_table[2][2] .. " / " .. in_item_table[3][2] .. " "
            elseif
                chord_count_total == 4 and tonumber(in_item_table[1][1]) == tonumber(in_item_table[2][1]) and
                    tonumber(in_item_table[1][1]) == tonumber(in_item_table[3][1]) and
                    tonumber(in_item_table[1][1]) == tonumber(in_item_table[4][1])
             then
                buileroo =
                    in_item_table[1][2] ..
                    " " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " " .. in_item_table[4][2] .. " "
            elseif chord_count_total == 4 and split_mult_total > 4 then
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] ..
                            " " ..
                                "\nthe rhythm of chords " ..
                                    BIAB_main_bars_table[i] .. "\n was simplified due to BIAB limititations.\n"
                buileroo =
                    in_item_table[1][2] ..
                    " " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " " .. in_item_table[4][2] .. " "
            elseif chord_count_total > 4 then
                biab_ex_warning =
                    biab_ex_warning ..
                    "- Around measure " ..
                        processmore_table[i][3] ..
                            " " ..
                                BIAB_main_bars_table[i] ..
                                    "\nonly the chords " ..
                                        in_item_table[1][2] ..
                                            " " ..
                                                in_item_table[2][2] ..
                                                    " " ..
                                                        in_item_table[3][2] ..
                                                            " " ..
                                                                in_item_table[4][2] ..
                                                                    "\n could be rendered due to BIAB limit of 4 chords per bar.\n"
                buileroo =
                    in_item_table[1][2] ..
                    " " .. in_item_table[2][2] .. " " .. in_item_table[3][2] .. " " .. in_item_table[4][2] .. " "
            else
                buileroo = BIAB_main_bars_table[i]
            end

            BIAB_main_bars_table[i] = buileroo
        else
            this_single_chord = BIAB_main_bars_table[i]
            addstart = 1
            if string.sub(this_single_chord, 1, 1) == " " then
                addstart = 2
            else
            end
            if string.sub(this_single_chord, addstart, addstart) == "^" then
                if string.sub(this_single_chord, addstart + 1, addstart + 1) == "^" then
                    addstart = addstart + 2
                else
                    addstart = addstart + 1
                end
            else
            end
            if
                string.sub(this_single_chord, addstart, addstart) == "b" or
                    string.sub(this_single_chord, addstart, addstart) == "#"
             then
                addstart = addstart + 2
            else
                addstart = addstart + 1
            end
            endtype, _ = string.find(this_single_chord, "/")
            if endtype ~= nil then
                endtype = endtype - 1
            end
            if endtype == nil then
                endtype, _ = string.find(string.sub(this_single_chord, 2, string.len(this_single_chord)), " ")
            end
            if endtype == nil then
                endtype = string.len(this_single_chord)
            end
            replacetype = string.sub(this_single_chord, addstart, endtype)
            --reaper.ShowConsoleMsg(replacetype .. "\n")
            if musictheory.to_biab_translation[replacetype] ~= nil then
                BIAB_main_bars_table[i] =
                    string.sub(this_single_chord, 1, addstart - 1) ..
                    musictheory.to_biab_translation[replacetype] ..
                        string.sub(this_single_chord, endtype + 1, string.len(this_single_chord))
            end
        end
    end

    for i, v in pairs(BIAB_main_bars_table) do --  DEAL WITH REPEATS ON THE WAY TO TEXT
        if v == "!Repeat!" then
            BIAB_post_table_chord_data = BIAB_post_table_chord_data .. " | " .. the_last_BIAB_bar_content
        else
            BIAB_post_table_chord_data = BIAB_post_table_chord_data .. " | " .. v
            the_last_BIAB_bar_content = v
        end
    end

    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "| Ã‚ |", "|A) ") -- SWAP OUT FOR A)
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "| Ã… |", "|B) ") -- AND B) SECTION MARKS
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "<<", "^^") -- SWAP OUT FOR 16th
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "<", "^") -- AND 8th PUSHES IN BIAB FORMAT

    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b1", " 1b") -- SWAP OUT ROOTS TO BIAB STYLE
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b2", " 2b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b3", " 3b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b4", " 4b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b5", " 5b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b6", " 6b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, " b7", " 7b")

    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b1", "/1b") -- SWAP OUT BASS TO BIAB STYLE
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b2", "/2b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b3", "/3b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b4", "/4b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b5", "/5b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b6", "/6b")
    BIAB_post_table_chord_data = string.gsub(BIAB_post_table_chord_data, "/b7", "/7b")

    the_BIAB_bar_count = 0
    --reaper.ShowConsoleMsg("\n-----------------------------------------\n")
    for i, v in pairs(processmore_table) do
        the_BIAB_bar_count = the_BIAB_bar_count + tonumber(processmore_table[i][2])
        --reaper.ShowConsoleMsg("COUNT = " .. tonumber(processmore_table[i][2]) .. "TOTAL = " .. the_BIAB_bar_count .. "\n")
    end
    return BIAB_post_table_chord_data, the_BIAB_bar_count, thefail
end

function Split(s, delimiter)
    result = {}
    for match in (s .. delimiter):gmatch("(.-)" .. delimiter) do
        table.insert(result, match)
    end
    return result
end

---------------------------------------------------------Swap out sets of unequal lenght items
-- \\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
function Swapout(haystack, needletable)
    for swap_i, swap_v in pairs(needletable) do
        ::keepswapping:: -- CONVERT TABS TO SPACES
        local current_text_length = string.len(haystack)
        haystack = string.gsub(haystack, swap_v[1], swap_v[2])
        if current_text_length ~= string.len(haystack) then
            goto keepswapping
        end
    end
    return haystack
end

--  Write to Console - Commented out for general user runtime - Turn on to Debug
function Show_To_User(to_user_message)
    --reaper.ShowConsoleMsg(to_user_message)
end

--  Write to Console - Commented out unless debugging
function Show_To_Dev(to_dev_message)
    reaper.ShowConsoleMsg(to_dev_message)
end

--  A function that returns every value of a table as text - NOT ORIGINAL WORK
function Table_Print(tbl, indent)
    if not indent then
        indent = 0
    end
    local toprint = string.rep(" ", indent) .. "{\r\n"
    indent = indent + 2
    for k, v in pairs(tbl) do
        toprint = toprint .. string.rep(" ", indent)
        if (type(k) == "number") then
            toprint = toprint .. "[" .. k .. "] = "
        elseif (type(k) == "string") then
            toprint = toprint .. k .. "= "
        end
        if (type(v) == "number") then
            toprint = toprint .. v .. ",\r\n"
        elseif (type(v) == "string") then
            toprint = toprint .. '"' .. v .. '",\r\n'
        elseif (type(v) == "table") then
            toprint = toprint .. Table_Print(v, indent + 2) .. ",\r\n"
        else
            toprint = toprint .. '"' .. tostring(v) .. '",\r\n'
        end
    end
    toprint = toprint .. string.rep(" ", indent - 2) .. "}"
    return toprint
end

--  A pair of functions that return convert decimals to fractions - NOT ORIGINAL WORK

function Provide_Fraction(numer, denom)
    fracttop, fractbottom = Convert_Decimal_To_Fraction(numer)
    if fractbottom == 1 then
        fractiontoreturn = fracttop
    else
        fractiontoreturn = string.format("%d/%d", fracttop, fractbottom)
    end
    return fractiontoreturn
end

function Convert_Decimal_To_Fraction(num)
    local W = math.floor(num)
    local F = num - W
    local pn, n, N = 0, 1
    local pd, d, D = 1, 0
    local x, err, q, Q
    repeat
        x = x and 1 / (x - q) or F
        q, Q = math.floor(x), math.floor(x + 0.5)
        pn, n, N = n, q * n + pn, Q * n + pn
        pd, d, D = d, q * d + pd, Q * d + pd
        err = F - N / D
    until math.abs(err) < 1e-15
    return N + D * W, D, err
end


-- _______________________________________________________________________ MAIN FUNCTION  ____________________
--Initialize_Track_Setup()
reaper.atexit(function()
    pcall(config.pulseGridClose)
    if N2N_Lifecycle.playback then pcall(N2N_Lifecycle.playback.close) end
    if N2N_Lifecycle.opened then History.capture() end
    pcall(config.SaveBuilderForProject)
    if N2N_Lifecycle.managed and N2N_Lifecycle.opened then pcall(History.writeChart,"draft") end
    reaper.DeleteExtState("N2N_EDITOR_WINDOWS","numbers2notes:heartbeat",false)
    reaper.DeleteExtState("N2N_EDITOR_WINDOWS","numbers2notes:focus",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"gui",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"protocol",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"command",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"topline_request",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"topline_project",false)
    reaper.DeleteExtState(N2N_Lifecycle.section,"topline_stamp",false)
end)
LoadLastNumbers2NotesChart()
if r.N2N_DraftContextV1 and r.N2N_ReadDraftV1 and r.N2N_WriteDraftV1 and
    r.GetExtState("N2N_CORE_REGISTRY_V2","capabilities"):find("draft-v1",1,true) then
    local ok,adapter=pcall(require,"numbers2notes_project_editor")
    local found,codec=pcall(require,"numbers2notes_project_state")
    if ok and found then
        N2N_Lifecycle.draft=adapter.new(r,History,codec,N2N_Lifecycle)
        if r.N2N_QueryContextV1 then
            N2N_Lifecycle.edit=require("numbers2notes_edit")
            N2N_Lifecycle.editCodec=codec
        end
    else r.ShowConsoleMsg("N2N draft modules unavailable. Project chart storage is off.\n") end
end
if gmem_export.StartDrumCatalog then gmem_export.StartDrumCatalog() end
-- Defer the read-only plug-in inventory until the GUI is requested.
IM_GUI_Loop()
