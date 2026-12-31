local base="Scripts/Notes2Numbers/"
local config=dofile(base.."numbers2notes_config.lua")
local maps={"MONSTER Drums - [POP] 10 Teffy's Kit.txt","MONSTER Drums - [POP] 01 Test.txt","Drumtastic - Beat Maker.txt","Drum8 - 01 Start Kit.txt","N2N Step - Nashville Numbers - C.txt"}
if arg[1] then
 maps={}
 for name in io.lines(arg[2]) do maps[#maps+1]=name end
end
local root=arg[1] or "."
local dir=root.."/Data/AHS_Music_Tech/DrumArranger/MIDINoteNames"
local function noop() end
reaper={GetResourcePath=function() return root end,GetExtState=function() return "" end,
 GetPlayState=function() return 0 end,RecursiveCreateDirectory=noop,time_precise=os.clock,
 EnumerateFiles=function(path,i) if path==dir then return maps[i+1] end end,
 EnumInstalledFX=function(i)
    if i==0 then return true,"VSTi: MONSTER Drums v3","MONSTER Drums v3.dll" end
    if i==1 then return true,"VST3i: Drum8","Drum8.vst3" end
    if i==2 then return true,"VST3i: MONSTER Drums v3 (AgusHardiman.TV)","MONSTER Drums v3.vst3" end
    return false
 end,ShowConsoleMsg=error}
local m=dofile(base.."numbers2notes_gmem.lua")
local open=io.open
io.open=function(path,mode)
 if mode~="rb" or path:find("DrumLibraryCache",1,true) then return nil end
 return open(path,mode)
end
m.ImportStepNoteNames=noop
m.StartDrumCatalog()
local instruments,rev,busy,ready,lists
repeat
 m.ServiceDrumCatalog()
 instruments,rev,busy,ready,lists=m.RefreshDrumChoices()
until not busy
io.open=open
assert(ready)
config.setDrumCatalog(instruments,lists)
local byName={}
for _,o in ipairs(instruments) do if o.family then byName[o.family]=o end end
local monster=assert(byName["MONSTER Drums"])
assert(monster.search:match("^VST3i:"))
local _,kit=m.FilterDrumChoices(monster,nil)
assert(kit.map==config.default_drum.map)
assert(byName.Drumtastic and byName.Drumtastic.search=="" and byName.Drum8.search~="")
for _,k in ipairs(config.drum_preset_options) do assert(not k.map:match("^N2N Step")) end
local f=assert(open(base.."Numbers2Notes.lua"))
local src=f:read("a");f:close()
local compile=assert(src:match("(local function DeepCopy.-function Compile_Dynamic_Track_Table.-\nend)"))
local key="Ab"
local env=setmetatable({config=config,advanced_user_setup={},gmem_export=m,set_the_key=function() return key end},{__index=_G})
assert(load(compile,"defaults","t",env))()
for _,tr in ipairs(config.track_recipe) do
 if tr.type==31 then assert(tr.preset_choice.map==kit.map) end
 if tr.type==6 or tr.type==5 or tr.type==4 or tr.type==7 or tr.type==15 then tr.active=true end
end
local function labels()
 local names={}
 for _,row in ipairs(env.Compile_Dynamic_Track_Table(config.track_recipe)) do
  names[row.type_id.."_"..row.mode_id]=row[1]
  if row.type_id==42 then assert(table.concat(row[8],",")=="160,198,207") end
 end
 return names
end
local n=labels()
assert(n["1_1"]=="#♫ Numbers" and n["6_1"]=="#♫ A♭ Letters" and n["7_1"]=="#♫ A♭ BG Grid")
assert(n["17_0"]=="#♫ MIDI" and n["17_1"]=="#♫ Split Arp · MONSTER Grand")
assert(n["31_1"]=="#♫ Drums · MONSTER Drums")
key="C"
assert(labels()["5_1"]=="#♫ C Rel Letters")
print("PASS catalog and layout",#config.drum_preset_options,"maps",#instruments-1,"groups")
local track={P_NAME="#♫ C Letters",["P_EXT:N2N:DEFAULT_NAME"]="#♫ C Letters"}
reaper.GetSetMediaTrackInfo_String=function(t,k,v,write) if write then t[k]=v end;return true,t[k] end
m.UpdateGeneratedName(track,"#♫ F Letters")
assert(track.P_NAME=="#♫ F Letters")
track.P_NAME="Personal"
m.UpdateGeneratedName(track,"#♫ D Letters")
assert(track.P_NAME=="Personal")
local function copy(x)
 if type(x)~="table" then return x end
 local t={};for k,v in pairs(x) do t[k]=copy(v) end;return t
end
config.addDelayReturn(config.track_recipe,copy)
local fx={}
for _,r in ipairs(config.track_recipe) do if r.type==30 then fx[#fx+1]=r end end
assert(#fx==2 and fx[1].active and fx[2].active)
local found={}
for _,row in ipairs(env.Compile_Dynamic_Track_Table(config.track_recipe)) do
 if row.type_id==30 then
  assert(row[5][2][1]=="JS:ReEQ")
  found[row[5][1][1]]=row
 end
end
local reverb,delay=found["JS: Red Lexikan S2"],found["JS: Matrix Delay S2"]
assert(reverb[1]:find("#♫ Reverb",1,true) and table.concat(reverb[8],",")=="173,174,212")
assert(delay.initial_send_level==0 and reverb.initial_send_level==10^(-12/20))
assert(delay[1]:find("#♫ Delay",1,true) and table.concat(delay[8],",")=="134,181,175")
local names={"-Dry Mix %","Mix Dry LEFT","-Mix Dry RIGHT","Input"}
local values={}
local host={TrackFX_GetNumParams=function() return #names end,
 TrackFX_GetParamName=function(_,_,i) return true,names[i+1] end,
 TrackFX_SetParam=function(_,_,i,v) values[i]=v;return true end,
 TrackFX_GetParam=function(_,_,i) return values[i] end}
assert(config.initializeReturn(host,{},0,reverb[5][1][1]))
assert(values[0]==0 and not values[1])
assert(config.initializeReturn(host,{},0,delay[5][1][1]))
assert(values[1]==-60 and values[2]==-60 and not values[3])
names[3]="Other"
assert(not config.initializeReturn(host,{},0,delay[5][1][1]))
print("PASS return chains, EQ, colors and guarded dry controls")

local init=assert(load(assert(src:match("(local function Initialize_Drum_Arranger.-\nend)")).."\nreturn Initialize_Drum_Arranger","kit","t",env))()
local presetOK,label,calls=true,config.default_drum.map,{}
reaper.TrackFX_SetPreset=function(_,fx,name)
 assert(fx==2 and name==config.default_drum.preset)
 calls[#calls+1]="preset";return presetOK
end
reaper.TrackFX_GetFormattedParamValue=function(_,fx,param)
 assert(fx==2 and param==9);return true,label
end
m.SelectDrumMap=function(_,fx,map)
 assert(fx==2 and map==config.default_drum.map);calls[#calls+1]="map";return true
end
local function setup(expect)
 calls={}
 assert(init({},2,config.default_drum.preset,config.default_drum.map))
 assert(table.concat(calls,",")==expect)
end
setup("preset")
label="other.txt";setup("preset,map")
presetOK=false;setup("preset,map")
print("PASS Arranger preset before map, missing or mismatched map fallback")
