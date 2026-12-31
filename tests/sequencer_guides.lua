-- @noindex
-- Run with Lua 5.4 from the repository root. No project or audio device is opened.
local mem,rev,items={},1,{}
local chart={id="1_1",items=items}
local a,b,c={},{},{}
local note={ch=15,pitch=60,ppq=0}
local cc={ch=15,pc=32,ppq=0}
c.items={{note=note,cc=cc}}
c.parent=a
local tracks={a,b,c,chart}
local scans=0
reaper={
 GetExtState=function()return "123/1" end,GetProjectStateChangeCount=function()return rev end,
 EnumProjects=function()return "p" end,CountTracks=function()return #tracks end,
 GetTrack=function(_,i)return tracks[i+1]end,GetParentTrack=function(t)return t.parent end,
 GetSetMediaTrackInfo_String=function(t)return true,t.id or "" end, GetTrackName=function()return true,"x" end,
 CountTrackMediaItems=function(t) scans=scans+1 return #(t.items or {}) end,
 GetTrackMediaItem=function(t,i)return t.items[i+1]end,
 GetSetMediaItemInfo_String=function(t)return true,t.text end,
 GetMediaTrackInfo_Value=function(t,p) if p=="B_MAINSEND" then return t.main or 1 end return t.mute or 0 end,
 GetMediaItemInfo_Value=function(t,p) return t[p] or 0 end,
 TimeMap2_timeToQN=function(_,s)return s end,GetActiveTake=function(item)return item end,
 TakeIsMIDI=function()return true end,MIDI_GetPPQPosFromProjTime=function(_,x)return x*960 end,
 MIDI_CountEvts=function()return true,1,1 end,
 MIDI_GetNote=function(t)local n=t.note return true,false,n.muted,n.ppq,1,n.ch,n.pitch,100 end,
 MIDI_GetCC=function(t)local n=t.cc return true,false,n.muted,n.ppq,192,n.ch,n.pc end,
 GetTrackNumSends=function(t)return t.send and 1 or 0 end,
 GetTrackSendInfo_Value=function(t,_,i,p)return t.send[p] end,
 gmem_read=function(i)return mem[i] or 0 end,gmem_write=function(i,v)mem[i]=v end,
 GetMediaItemTake_Source=function()end,GetMediaSourceLength=function()return 1,true end,
 GetMediaItemTakeInfo_Value=function()return 1 end,MIDI_GetPPQPosFromProjQN=function(_,q)return q*960 end
}
local export=dofile("Scripts/Notes2Numbers/numbers2notes_gmem.lua")
for _,name in ipairs({"T","Turn","{Turnaround}"}) do
 local id,variants=export.SectionSlot(name)
 assert(id==80 and variants)
end
local clients={{track=a,id=1,number=1,kind="ARP",fx=0},{track=b,id=2,number=2,kind="STEP",fx=2}}
local function update()
 export.PublishSequencerGuides("p",clients,{111,222},"a",10)
 assert(not export.GuideError,export.GuideError)
end
local function change()rev=rev+1 update()end
local function label(x,dur,name) items[#items+1]={D_POSITION=x,D_LENGTH=dur,text=name} end
c.items[1].D_LENGTH=2
label(0,1,"1") label(1,1,"1") label(2,1,"1") label(3,1,"1")
label(4,2,"5-7/3") label(6,1,"Rest") label(7,1,"#4dim7/b3")
update()
assert(mem[6020003]==6)
for i=0,3 do assert(mem[6025000+6*i]==i and mem[6025001+6*i]==i+1) end
assert(mem[6025026]==7 and mem[6025027]==4 and mem[6025029]==4)
assert(mem[6025032]==6 and mem[6025033]==3 and mem[6025035]==6)
local before=scans update() assert(scans==before)
assert(mem[6020014]==1 and mem[6020013]==4 and mem[6020022]==0)
note.muted=true change() assert(mem[6020014]==0)
note.muted=false c.main=0 b.send={P_SRCTRACK=c,I_MIDIFLAGS=0,B_MUTE=0} change()
assert(mem[6020014]==0 and mem[6020022]==1)
b.send.B_MUTE=1 change() assert(mem[6020022]==0)
b.send.B_MUTE=0 note.ch=0 change() assert(mem[6020022]==0)
b.send.I_MIDIFLAGS=513 change() assert(mem[6020022]==1 and mem[6020021]==0)
c.items[1].D_POSITION=4 change() assert(mem[6020022]==0)
c.items[1].B_LOOPSRC=1 change() assert(mem[6020022]==1)
c.items[1].B_MUTE=1 change() assert(mem[6020022]==0)
label(1,1,"1") change() assert(mem[6020003]==6)
label(1,1,"5") change()
assert(mem[6020003]==5 and mem[6025001]==1 and mem[6025006]==2)
print("PASS chart splits, qualities, slash, rests, cache, channel/PC/note, folder, send, mute, remap, trim, loop")
