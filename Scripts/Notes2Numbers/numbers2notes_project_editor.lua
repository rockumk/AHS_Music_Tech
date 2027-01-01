-- @description Numbers2Notes - Project editor
-- @version 1.2.0
-- @author Rock Kennedy
-- @noindex
-- Visible editor boundary. No chart encoding while idle.
local M={}
local function capture(lifecycle,dest)
  dest=dest or {}
  local values=dest.values or {}
  for i=1,32 do values[i]=groove_data[i] or 0 end
  dest.header,dest.numbers=header_area or "",chord_charting_area or ""
  dest.letters,dest.mode=chord_charting_area_letters or "",last_charting_tab==7 and 7 or 1
  dest.lyrics,dest.notes=lyrics_charting_area or "",notes_charting_area or ""
  dest.chart_notes=lifecycle.chart_notes or ""
  dest.values=values
  return dest
end
local function unpackGroove(c)
  local values={}
  for v in c.groove:gmatch("([^,]+),") do
    local n=tonumber(v)
    if not n or n~=n or math.abs(n)==math.huge then return false end
    values[#values+1]=n
  end
  if #values~=32 or not c.groove:match(",$") or c.groove:find(",,",1,true) or c.groove:sub(1,1)=="," then return false end
  c.values=values
  return true
end
local function apply(c,lifecycle)
  lifecycle.chart_notes=c.chart_notes or ""
  lifecycle.include_project_notes=false
  lifecycle.chart_message=nil
  header_area,chord_charting_area,chord_charting_area_letters=c.header,c.numbers,c.letters
  lyrics_charting_area,notes_charting_area=c.lyrics,c.notes
  for i=1,32 do groove_data[i]=c.values[i] end
  last_charting_tab,charting_tab_mode=c.mode,c.mode
end
local function changed(c,lifecycle)
  if c.chart_notes~=(lifecycle.chart_notes or "") then return true end
  if c.header~=(header_area or "") or c.numbers~=(chord_charting_area or "") or
     c.letters~=(chord_charting_area_letters or "") or c.lyrics~=(lyrics_charting_area or "") or
     c.notes~=(notes_charting_area or "") then return true end
  for i=1,32 do if c.values[i]~=(groove_data[i] or 0) then return true end end
  return false
end
function M.new(r,history,codec,lifecycle)
  lifecycle=lifecycle or {}
  local state={epoch=0}
  local bound,submit,before,owner,rendering
  local scratch={}
  local initial=capture(lifecycle)
  local function fail(reason)
    if not state.blocked then
      state.blocked=true
      if bound then history.capture(owner) end
      r.ShowConsoleMsg("N2N draft paused: "..reason..". Project storage is not being updated. Check History for your previous draft. Restart the editor after resolving the issue.\n")
    end
  end
  -- Preflight is allowed to yield for a user decision. The Hub discards
  -- that coroutine before a tab switch, while no project edits are open.
  function state.cancelReview()
    if not render_co then rendering=false end
  end
  function state.begin()
    if state.blocked then return end
    if not r.N2N_DraftContextV1() then fail("context unavailable");return end
    local id=r.GetExtState("N2N_CORE_DRAFT_V1","context")
    if not id:match("^%d+/%d+$") then fail("missing session");return end
    if bound~=id then
      if render_co or rendering then fail("project changed during render");return end
      local p,path=r.EnumProjects(-1,"")
      local send,c=codec.bind(r,p)
      if not send then fail(c or "read rejected");return end
      if c and not unpackGroove(c) then fail("invalid groove");return end
      if bound and not history.capture(owner) then fail("History unavailable");return end
      local starter=false
      if not c and (path~="" or r.CountTracks(p)>0 or r.CountProjectMarkers(p)>0) then
        if bound then
          local last=capture(lifecycle)
          if (last.mode==7 and last.letters or last.numbers):find("%S") then c=last end
        end
        if not c and history.lastEditorChart then
          local disk=history.lastEditorChart()
          if disk and unpackGroove(disk) then c=disk end
        end
        starter=c~=nil
      end
      if not c then
        if path=="" and r.CountTracks(p)==0 and r.CountProjectMarkers(p)==0 then
          c=initial
        else
          c={mode=1,header="Title: \nWriter: \nBPM: \nKey: \nSwing: \nForm: ",numbers="",letters="",lyrics="",notes="",values={}}
          for i=1,32 do c.values[i]=0 end
        end
      end
      apply(c,lifecycle)
      bound,submit=id,send
      state.problem,state.retry=nil,nil
      state.epoch=state.epoch+1
      owner=history.attachDraft(c.mode,starter)
    end
    owner=history.draftOwner()
    before=capture(lifecycle,scratch)
    rendering=render_co~=nil
  end
  function state.commitChart(c)
    if not before or state.blocked or state.problem or state.retry or rendering or render_co
        or changed(before,lifecycle) then return false,"Editor is busy or has unsaved changes" end
    if not unpackGroove(c) then return false,"Invalid groove" end
    if not history.capture(owner) then return false,"Could not archive previous chart" end
    local previous=capture(lifecycle)
    local parts={}
    for i,v in ipairs(previous.values) do parts[i]=string.format("%.17g",v) end
    previous.groove=table.concat(parts,",")..","
    previous.values=nil
    local ok,reason=submit(c)
    if not ok then return false,reason end
    apply(c,lifecycle)
    owner=history.attachDraft(c.mode,false)
    before=capture(lifecycle,scratch)
    return true,previous
  end
  function state.finish()
    if not before or state.blocked then return end
    local prior=before;before=nil
    local skip=rendering or render_co~=nil
    rendering=render_co~=nil
    if skip or (not state.retry and not changed(prior,lifecycle)) then return end
    state.retry=nil
    local data=capture(lifecycle)
    local parts={}
    for i,v in ipairs(data.values) do parts[i]=string.format("%.17g",v) end
    data.groove=table.concat(parts,",")..","
    local ok,reason=submit(data)
    if ok then
      state.problem=nil
      history.starter=nil
    else
      -- Stay on the bound editor. The next edit or Retry uses the original
      -- revision guard. Never rebind across a conflict to force a save.
      if not state.problem then history.capture(owner) end
      state.problem=reason or "write failed"
    end
  end
  return state
end
return M
