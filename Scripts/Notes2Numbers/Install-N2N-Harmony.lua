local function patch(s,body)
    assert(not s:find("N2N_DIRECT_HARMONY_",1,true),"Harmony integration already present.")
    local nl=s:find("\r\n",1,true) and "\r\n" or "\n"
    local function after(anchor,code)
        local a,b=s:find(anchor,1,true)
        assert(a and not s:find(anchor,b+1,true),"Unexpected script version near "..anchor)
        s=s:sub(1,b)..nl..code:gsub("\n",nl)..s:sub(b+1)
    end
    after('config.guard = require("numbers2notes_protection")',body)
    after('N2N_Lifecycle.draw_font_menu(ctx)','                config.directHarmony.menu(ctx)')
    after('    Apply_Project_Settings(plan)',[=[    local harmonyOK,harmonyJob=pcall(config.directHarmony.prepare,plan,real_song_key,musictheory,config.track_recipe)
    if harmonyOK then plan.directHarmony=harmonyJob else plan.directHarmony={error=tostring(harmonyJob)} end]=])
    after('History.rememberRender(project,input)',[=[            local okHarmony,harmonyMessage=pcall(config.directHarmony.send,project,plan.directHarmony)
            render_feedback=(render_feedback or "")..(okHarmony and harmonyMessage or ("Harmony skipped. "..tostring(harmonyMessage).."\n"))
            plan.directHarmony=nil]=])
    return s
end
local body=[==[
-- N2N_DIRECT_HARMONY_011
do
    local H,r={},reaper
    config.directHarmony=H
    local function enabled(p)
        return select(2,r.GetProjExtState(p,"N2N","DirectHarmonyV1"))=="1"
    end
    function H.menu(ctx)
        local p=r.EnumProjects(-1,"")
        local active=enabled(p)
        if r.ImGui_MenuItem(ctx,"Build #♫ Harmony on F7 / F8",nil,active) then
            r.SetProjExtState(p,"N2N","DirectHarmonyV1",active and "0" or "1")
            if r.MarkProjectDirty then r.MarkProjectDirty(p) end
        end
    end
    function H.encode(events,initial,theory,recipe)
        local keys=theory.key_table
        local origin=assert(keys[initial],"Unknown song key")
        local tonic,flat=origin,theory.is_it_flat_table[initial]
        local pref,prefFlat=origin,flat
        for _,row in ipairs(recipe or {}) do
            if row.type==4 then
                local choice=row.vst_choice or row.vsti_choice
                if choice and choice.transpose then
                    pref,prefFlat=choice.transpose,choice.flat
                    break
                end
            end
        end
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
        local ticks,rows=0,{"N2N1\n"}
        for _,entry in ipairs(events) do
            local token,duration=entry[4],entry[3]
            local stop=ticks+duration
            local prefix=token:sub(1,1)
            if prefix=="{" or prefix=="=" then
                local key=prefix=="=" and token:sub(2) or token:match("[Kk]ey:%s*([A-G][#b]?)")
                if key and keys[key] then tonic,flat=keys[key],theory.is_it_flat_table[key] end
            elseif duration>0 then
                if prefix=="-" then token="Rest" end
                assert(not token:find("[%c]"),"Invalid chord token")
                local labels={token,spell(token,0,false),spell(token,tonic,flat),
                    spell(token,(pref+tonic-origin)%12,prefFlat)}
                for _,label in ipairs(labels) do assert(#label<48,"Chord label exceeds 47 bytes") end
                rows[#rows+1]=("%.15g\t%.15g\t"):format(ticks,stop):gsub(",",".")..table.concat(labels,"\t").."\n"
            end
            ticks=stop
        end
        assert(#rows>1 and #rows<=8193,"Expected 1 to 8192 Harmony entries")
        return table.concat(rows)
    end
    function H.prepare(plan,key,theory,recipe)
        local p=r.EnumProjects(-1,"")
        if not enabled(p) then return end
        if not r.N2N_HarmonyBuildV1 then return {error="Install the 0.11 Harmony extension and restart REAPER."} end
        local ok,body=pcall(H.encode,plan.events,key,theory,recipe)
        if not ok then return {error=tostring(body)} end
        return {project=p,data=body}
    end
    local reason={
        [-1]="The project changed before publication.",
        [-2]="Multiple ruler tracks found. No ruler was replaced.",
        [-3]="Check the chart timing and label lengths.",
        [-4]="An earlier demo or snapshot exists. Test in a copy without that ruler.",
        [-5]="Existing Harmony item was changed, moved or locked. Preserved.",
        [-6]="REAPER could not create or update the ruler.",
        [4]="Add N2N Ruler Display to the Harmony track.",
        [5]="Choose Show embedded UI in TCP for N2N Ruler Display."
    }
    function H.send(p,job)
        if not job then return "" end
        local msg=job.error
        if not msg then
            if job.project~=p or p~=r.EnumProjects(-1,"") then return "Harmony skipped after tab change.\n" end
            local ok,result=pcall(r.N2N_HarmonyBuildV1,p,job.data)
            if ok and (result==1 or result==2 or result==3) then return "" end
            msg=reason[result] or tostring(result)
        end
        return "Harmony • "..msg.."\n"
    end
end
]==]
local r=reaper
local title="N2N Harmony 0.11"
local function install()
    local ok,path=r.GetUserFileNameForRead(r.GetResourcePath().."/Scripts/AHS_Music_Tech/Scripts/Notes2Numbers/Numbers2Notes.lua","Select your test copy of Numbers2Notes.lua","lua")
    if not ok then return end
    assert(path:match("[/\\]Numbers2Notes%.lua$"),"Choose Numbers2Notes.lua.")
    local function read(p)
        local f=io.open(p,"rb");if not f then return end
        local text=f:read("*a");f:close();return text
    end
    local original=assert(read(path),"Cannot read the script.")
    local updated=patch(original,body)
    assert(load(updated,"@Numbers2Notes.lua","t",{}))
    local backup=path..".pre-harmony-011.bak"
    local temp=path..".harmony-011.tmp"
    assert(not read(backup) and not read(temp),"A previous backup or temporary file exists. No change.")
    if r.MB("Patch this script and keep a backup beside it?\n\n"..path.."\n\nClose Numbers2Notes before continuing.",title,4)~=6 then return end
    local function write(p,data)
        local f=assert(io.open(p,"wb"));assert(f:write(data));assert(f:close());assert(read(p)==data)
    end
    assert(original==read(path),"Script changed. Stopping.")
    write(backup,original)
    write(temp,updated)
    assert(original==read(path),"Script changed. Backup retained.")
    assert(os.rename(temp,path))
    r.MB("Installed. Restart REAPER, then enable Build #♫ Harmony on F7 / F8 under Numbers2Notes Preferences.\n\nBackup saved beside the original.",title,0)
end
local ok,err=pcall(install)
if not ok then r.MB(tostring(err),title,0) end
