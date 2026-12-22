local path="Scripts/Notes2Numbers/"
local M=dofile(path.."numbers2notes_presets.lua")
local cfg=dofile(path.."numbers2notes_config.lua")
local step=cfg.track_recipe[#cfg.track_recipe]
assert(step.type==42 and step.active and step.vsti_choice.preset=="N2N Step")
local surge,vital="CLAP: Surge XT","VST3i: Vital"
local fx={fx_name="CLAPi: Surge XT (Surge Synth Team)",fx_type="CLAP",fx_ident="surge",clap_chunk="YWJjZGVm"}
local writes,native=0,0
local root=arg[1]
reaper={
    GetResourcePath=function() return root or "." end,
    TrackFX_GetNamedConfigParm=function(t,i,k) return fx[k]~=nil,fx[k] end,
    TrackFX_SetNamedConfigParm=function(t,i,k,v)
        writes=writes+1
        if fx.reject then return false end
        fx[k]=v
        return true
    end,
    TrackFX_SetPreset=function() native=native+1;return true end,
}
if root then
    local seen={}
    for _,list in ipairs({cfg.vsti_synth_options,cfg.vsti_bass_options}) do
        for _,o in ipairs(list) do
            if (o.search==surge or o.search==vital) and not seen[o.preset] then
                local isV=o.search==vital
                local key=isV and "vst_chunk" or "clap_chunk"
                fx.fx_name=isV and "VST3i: Vital (Matt Tytel)" or "CLAPi: Surge XT (Surge Synth Team)"
                fx.fx_type=isV and "VST3" or "CLAP"
                fx[key]="previous"
                assert(M.apply(0,0,o.search,o.preset))
                assert(#fx[key]>1000 and native==0,o.preset)
                seen[o.preset]=true
            end
        end
    end
    assert(writes==15)
    print("All 15 local snapshots applied to mock FX")
    return
end
local data,filename=M.capture(0,0,surge,"N2N Step")
assert(data and filename:find("N2N Step.json",1,true))
local open=io.open
io.open=function() return {read=function() return data end,close=function() end} end
fx.fx_name="clap:  SURGE XT (Surge Synth Team)"
fx.clap_chunk="previous"
assert(M.apply(0,0,surge,"N2N Step") and fx.clap_chunk=="YWJjZGVm")
fx.fx_type="VST3"
assert(not M.apply(0,0,surge,"N2N Step"))
fx.fx_type="CLAP"
fx.fx_ident="surge2"
assert(not M.apply(0,0,surge,"N2N Step"))
fx.fx_ident="surge"
fx.clap_chunk="previous"
local original=data
for _,bad in ipairs({original:gsub("clap_chunk","vst_chunk"),original:gsub("Surge XT","Surge XT 2"),
    original:gsub("YWJjZGVm","invalid!"),original:sub(1,-2),'{"mode":"params"}'}) do
    data=bad
    assert(not M.apply(0,0,surge,"N2N Step"))
end
assert(writes==1 and native==0)
data=original
fx.reject=true
assert(not M.apply(0,0,surge,"N2N Step") and native==0)
fx.reject=false
fx.fx_name="VST3i: Vital (Matt Tytel)"
fx.fx_type="VST3"
fx.vst_chunk="previous"
data='{"fx_name":"VST3i: Vital (Matt Tytel)","vst_chunk":"YWJjZGVm"}'
assert(M.apply(0,0,vital,"N2N Vital Default") and fx.vst_chunk=="YWJjZGVm")
io.open=open
assert(M.apply(0,0,"Keyzone Classic","N2N Default") and native==1)
