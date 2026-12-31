-- @description Numbers2Notes - Track review
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Core issues a session-bound offer. Only the editor knows the chart key,
-- saved recipe and palette used to present a layout preview.
local M={}
local channel="N2N_CORE_TRACK_REVIEW_V1"
local function field(k) return reaper.GetExtState(channel,k) end
local function reply(key,action)
    reaper.SetExtState(channel,"answer",key.."|"..action,false)
    M.answered=key
end
local function tag(track,k)
    local _,value=reaper.GetSetMediaTrackInfo_String(track,k,"",false)
    return value or ""
end
local function color(rgb)
    return reaper.ColorToNative(table.unpack(rgb)) | 0x1000000
end
local function standard(actual,old,choice,id)
    local function equal(template)
        local prefix=template:match("^(.-)##$")
        if prefix then return actual:sub(1,#prefix)==prefix and actual:sub(#prefix+1):match("^%d+$") end
        return actual==template or (actual:sub(1,#template+1)==template.." " and actual:sub(#template+2):match("^%d+$"))
    end
    if not old:find("REPLACEFX",1,true) then return equal(old) end
    local names={choice and choice.selection_label or ""}
    if id=="31_1" then
        names[#names+1]="Monster Drums";names[#names+1]="MONSTER Drums"
    end
    for _,name in ipairs(names) do
        if name~="" and equal((old:gsub("REPLACEFX",function() return name end))) then return true end
    end
end

function M.plan(cfg,rows,project,song)
    local r=reaper
    local plan={project=project,legacy=0}
    local bound,free={},{}
    for _,row in ipairs(rows) do
        local id=row.type_id.."_"..row.mode_id
        local g=row.recipe_row and row.recipe_row.bound_guid
        if g then bound[g]=row
        else free[id]=free[id] or {};table.insert(free[id],row) end
    end
    for i=0,r.CountTracks(project)-1 do
        local t=r.GetTrack(project,i)
        local id=tag(t,"P_EXT:N2N:ID")
        local old=cfg.legacyTracks[id]
        if old then
            local guid=r.GetTrackGUID(t)
            local row=bound[guid] or (free[id] and table.remove(free[id],1))
            if row and row.type_id.."_"..row.mode_id~=id then row=nil end
            local kind,mode=id:match("^(%d+)_(%d+)$")
            kind,mode=tonumber(kind),tonumber(mode)
            local recipe=row and row.recipe_row
            local choice=recipe and (recipe.vsti_choice or recipe.vst_choice)
            local name=tag(t,"P_NAME")
            local current=r.GetTrackColor(t)
            local template=cfg.track_table[kind][mode]
            local label=row and row[1] or cfg.trackLabel(template,kind,mode,nil,song)
            if not row then
                if kind==4 or kind==30 or kind==99 then label=name end
                local suffix=name:match(" (%d+)$")
                if suffix and suffix~=" 1" and label~=name then label=label..suffix end
            end
            local generated=tag(t,"P_EXT:N2N:DEFAULT_NAME")
            local legacy=standard(name,old.name,choice,id)
            if legacy and name~=label then plan.legacy=plan.legacy+1 end
            plan[#plan+1]={track=t,id=id,guid=guid,name=name,label=label,normal=legacy or name==generated,
                oldColor=current,color=color((row or template)[8]),standardColor=current==color(old.color)}
        end
    end
    return plan
end
local function changes(row,q)
    return q.names and row.label~=row.name and (row.normal or q.custom),
           q.colors and row.color~=row.oldColor and (row.standardColor or q.custom)
end
function M.apply(plan,q)
    local r,p=reaper,plan.project
    if r.EnumProjects(-1,"")~=p or r.GetPlayStateEx(p)~=0 then return false end
    for _,v in ipairs(plan) do
        if not r.ValidatePtr2(p,v.track,"MediaTrack*") or r.GetTrackGUID(v.track)~=v.guid or
            tag(v.track,"P_EXT:N2N:ID")~=v.id or tag(v.track,"P_NAME")~=v.name or
            r.GetTrackColor(v.track)~=v.oldColor then return false end
    end
    r.Undo_BeginBlock2(p)
    for _,v in ipairs(plan) do
        local name,tint=changes(v,q)
        if name and r.GetSetMediaTrackInfo_String(v.track,"P_NAME",v.label,true) then
            r.GetSetMediaTrackInfo_String(v.track,"P_EXT:N2N:DEFAULT_NAME",v.label,true)
        end
        if tint then r.SetTrackColor(v.track,v.color) end
    end
    r.SetProjExtState(p,"N2N","LegacyAppearanceV1","updated")
    r.Undo_EndBlock2(p,"N2N: Update track names and colors",-1)
    r.TrackList_AdjustWindows(false)
    r.UpdateArrange()
    return true
end

function M.menu(ctx)
    local r=reaper
    if r.ImGui_MenuItem(ctx,"Track names and colors...") then M.manual=r.EnumProjects(-1,"") end
    local _,value=r.GetProjExtState(0,"N2N","DuplicateMidiV1")
    if value~="" and r.ImGui_MenuItem(ctx,"Ask again about MIDI on duplicated tracks") then
        r.SetProjExtState(0,"N2N","DuplicateMidiV1","")
    end
end
function M.check()
    local key=field("offer")
    if key~=M.answered then M.answered=nil end
    local warning=field("warning")
    if warning~="" then
        render_feedback=(render_feedback or "")..warning.."\n"
        reaper.DeleteExtState(channel,"warning",false)
    end
    return key~=M.answered and key:find("|midi|",1,true)~=nil
end
function M.draw(ctx,cfg,ui,busy)
    local r=reaper
    local key=field("offer")
    if busy and not M.open then return end
    if not M.open and not M.manual and (key=="" or key==M.answered) then return end
    if not r.N2N_DraftContextV1() then return end
    local stamp=r.GetExtState("N2N_CORE_DRAFT_V1","context")
    local project=r.EnumProjects(-1,"")
    if not M.open then
        if M.manual and M.manual~=project then M.manual=nil;return end
        local manual=M.manual~=nil
        M.manual=nil
        if not manual and key:match("^([^|]+)|")~=stamp then return end
        local q={project=project,key=key,stamp=stamp,manual=manual,remember=false,
            midi=not manual and key:find("|midi|",1,true),names=true,colors=true,custom=false}
        if not q.midi then
            cfg.LoadBuilderForProject()
            local indices=G_SOURCE_INDICES
            local rows=Compile_Dynamic_Track_Table(cfg.track_recipe)
            G_SOURCE_INDICES=indices
            q.plan=M.plan(cfg,rows,project,set_the_key(header_area or ""))
            if not manual and q.plan.legacy==0 then reply(key,"later");return end
        end
        M.open=q
    end
    local q=M.open
    local title=q.midi and "Connect duplicated track?" or "Track names and colors"
    local x,y=r.ImGui_GetWindowPos(ctx)
    local w,h=r.ImGui_GetWindowSize(ctx)
    ui.push_dialog_colors(ctx)
    r.ImGui_OpenPopup(ctx,title)
    r.ImGui_SetNextWindowPos(ctx,x+w/2,y+h/2,r.ImGui_Cond_Always(),.5,.5)
    r.ImGui_SetNextWindowSize(ctx,520,0,r.ImGui_Cond_Always())
    if r.ImGui_BeginPopupModal(ctx,title,nil,r.ImGui_WindowFlags_AlwaysAutoResize()) then
        local close=false
        if project~=q.project or stamp~=q.stamp or (not q.manual and key~=q.key) or busy then close=true
        elseif r.GetPlayStateEx(project)~=0 then
            r.ImGui_Text(ctx,"Stop playback to continue.")
            if r.ImGui_Button(ctx,"Close") then
                if q.midi then reply(q.key,"skip") elseif not q.manual then reply(q.key,"later") end
                close=true
            end
        elseif q.midi then
            r.ImGui_TextWrapped(ctx,"Connect "..field("name").." to the N2N MIDI source so it follows your chord chart?")
            local _,checked=r.ImGui_Checkbox(ctx,"Remember my choice for this project",q.remember)
            q.remember=checked
            if r.ImGui_Button(ctx,"Connect",150,28) then reply(key,checked and "always" or "connect");close=true end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx,"Leave Disconnected",200,28) then reply(key,checked and "never" or "skip");close=true end
        else
            if not q.manual then r.ImGui_TextWrapped(ctx,"This project uses earlier N2N track names. Update its appearance?") end
            local _
            _,q.names=r.ImGui_Checkbox(ctx,"Update standard N2N names",q.names)
            _,q.colors=r.ImGui_Checkbox(ctx,"Update standard N2N colors",q.colors)
            _,q.custom=r.ImGui_Checkbox(ctx,"Include my customized names and colors",q.custom)
            local n,c=0,0
            for _,row in ipairs(q.plan) do
                local a,b=changes(row,q)
                if a then n=n+1 end
                if b then c=c+1 end
            end
            r.ImGui_Text(ctx,("%d names and %d colors will change."):format(n,c))
            if n+c==0 then r.ImGui_BeginDisabled(ctx) end
            if r.ImGui_Button(ctx,"Update Selected",155,28) then
                if not M.apply(q.plan,q) then render_feedback=(render_feedback or "").."Tracks changed. Reopen Track names and colors in Preferences.\n" end
                if not q.manual then reply(key,"later") end
                close=true
            end
            if n+c==0 then r.ImGui_EndDisabled(ctx) end
            if not q.manual then
                r.ImGui_SameLine(ctx)
                if r.ImGui_Button(ctx,"Keep Existing",145,28) then
                    r.SetProjExtState(project,"N2N","LegacyAppearanceV1","keep")
                    reply(key,"later");close=true
                end
            end
            r.ImGui_SameLine(ctx)
            if r.ImGui_Button(ctx,q.manual and "Cancel" or "Ask Later",130,28) then
                if not q.manual then reply(key,"later") end
                close=true
            end
        end
        if close then M.open=nil;r.ImGui_CloseCurrentPopup(ctx) end
        r.ImGui_EndPopup(ctx)
    end
    r.ImGui_PopStyleColor(ctx,9)
end
return M
