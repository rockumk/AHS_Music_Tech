-- @description N2N SoundGrid - Load Directory (background companion)
-- @version 1.1.0-dev.1
-- @author Rock Kennedy
-- Loads absolute-path directory manifests into SoundGrid's private directory
-- request mailbox. Does not write drum maps, patterns, or audio.
local r = reaper
local BASE, MAGIC, REG, TYPE_REPORT = 5100000, 0x53473232, 8000000, 8100000
local PAYLOAD, MAX_ROWS, MAX_PATH, KIND = BASE+2048, 128, 1024, 5
local allowed = {wav=true, wave=true, aif=true, aiff=true, flac=true, ogg=true, mp3=true}
r.gmem_attach("N2N_Ecosystem_RSKennedy")
local function get(n) return r.gmem_read(BASE+n) end
local function set(n,v) r.gmem_write(BASE+n,v) end
local function now() return r.time_precise() end
local function message(s) r.MB(s,"N2N SoundGrid",0) end
-- Avoid two concurrent listeners; restarting immediately after termination is safe
-- when the previous process completed its atexit handler.
if get(12)~=0 and (math.abs(now()-get(4))<3 or (get(0)==3 and get(7)==MAGIC and now()-get(10)<300)) then
  message("The SoundGrid directory companion is already running.")
  return
end
local owner=math.floor(now()*1000000)
set(12,owner);set(4,now())
local _,_,section,action=r.get_action_context()
if action and action>0 then
  r.SetToggleCommandState(section,action,1)
  r.RefreshToolbar2(section,action)
end
r.atexit(function()
  if get(12)==owner then
    if get(0)==3 and get(7)==MAGIC then set(0,0) end
    set(4,0);set(12,0)
  end
  if action and action>0 then
    r.SetToggleCommandState(section,action,0)
    r.RefreshToolbar2(section,action)
  end
end)
local function same_request(slot,key,nonce,state)
  return get(12)==owner and get(0)==state and get(7)==MAGIC
    and get(1)==slot and get(2)==key and get(9)==nonce
end
local function valid_request(slot,key,nonce,state)
  return same_request(slot,key,nonce,state)
    and slot>=1 and slot<=512 and slot==math.floor(slot) and key>0
    and r.gmem_read(REG+slot)==key and r.gmem_read(TYPE_REPORT+slot-1)==KIND
end
local function absolute(p)
  return p:sub(1,1)=="/" or p:sub(1,1)=="\\" or p:match("^%a:[/\\]")~=nil
end
local function manifest(directory,cap)
  local sep = package.config:sub(1,1)
  local prefix=directory
  if not prefix:match("[/\\]$") then prefix=prefix..sep end
  local found,skipped={},0
  r.EnumerateFiles(directory,-1) -- refresh directory enumeration cache
  local i=0
  while true do
    local name=r.EnumerateFiles(directory,i)
    if not name then break end
    i=i+1
    local ext=name:match("%.([^%.]+)$")
    if ext and allowed[ext:lower()] then
      local path=prefix..name
      if #path<=MAX_PATH and absolute(path) then
        found[#found+1]=path
      else
        skipped=skipped+1
      end
    end
  end
  table.sort(found,function(a,b)
    local aa,bb=a:lower(),b:lower()
    if aa==bb then return a<b end
    return aa<bb
  end)
  local excess=math.max(0,#found-cap)
  for n=#found,cap+1,-1 do found[n]=nil end
  return found,excess,skipped
end
local function choose_folder()
  local previous=r.GetExtState("N2N_SoundGrid","last_directory")
  if previous=="" then previous=r.GetProjectPath("") end
  if r.APIExists("JS_Dialog_BrowseForFolder") then
    local ok,path=r.JS_Dialog_BrowseForFolder("SoundGrid: choose sample folder",previous)
    if (ok==1 or ok==true) and path and path~="" then return path end
  else
    local ok,path=r.GetUserInputs("SoundGrid: sample folder",1,"Absolute folder path,extrawidth=320",previous)
    if ok and path~="" then return path end
  end
end
local function process()
  if get(0)~=1 or get(7)~=MAGIC then return end
  local slot,key,nonce=get(1),get(2),get(9)
  if not valid_request(slot,key,nonce,1) then
    if same_request(slot,key,nonce,1) and
      (slot<1 or slot>512 or slot~=math.floor(slot) or key<=0 or r.gmem_read(REG+slot)~=key) then
      set(0,0)
    end
    return
  end
  local row=math.max(0,math.min(MAX_ROWS-1,math.floor(get(3))))
  set(0,3)
  set(10,now())
  local ok,err=xpcall(function()
    local directory=choose_folder()
    if not valid_request(slot,key,nonce,3) then return end
    if not directory then return end
    if not absolute(directory) then
      message("Enter an absolute folder path, not a relative path.")
      return
    end
    local paths,excess,skipped=manifest(directory,MAX_ROWS-row)
    if #paths==0 then
      message("No supported audio files were found in this folder. Existing samples were not changed.")
      return
    end
    if excess>0 or skipped>0 then
      local answer=r.MB(string.format(
        "Load the first %d sorted audio files?\n%d exceed available rows; %d exceed the path limit.",
        #paths,excess,skipped),"N2N SoundGrid",4)
      if answer~=6 then return end
    end
    if not valid_request(slot,key,nonce,3) then return end
    local pos=PAYLOAD
    for _,path in ipairs(paths) do
      r.gmem_write(pos,#path);pos=pos+1
      for i=1,#path do r.gmem_write(pos,path:byte(i));pos=pos+1 end
    end
    if not valid_request(slot,key,nonce,3) then return end
    set(5,#paths)
    r.SetExtState("N2N_SoundGrid","last_directory",directory,true)
    set(10,now())
    set(0,2) -- commit only after all bytes are published
  end,debug.traceback)
  if same_request(slot,key,nonce,3) then set(0,0) end
  if not ok then message("Folder selection failed:\n"..tostring(err)) end
end
local last=0
local function tick()
  if get(12)~=owner then return end
  local t=now()
  if t-last>=0.12 then
    last=t;set(4,t)
    process()
    if get(12)~=owner then return end
    set(4,now())
  end
  r.defer(tick)
end
tick()
