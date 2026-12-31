local palettes={
  "FF0000842500FFA400945900FFE40000FF0000626D6491FF5514B5B80AFF80006DFF00D0",
  "FF5E5E802000FF9933714600FFFF3333FF33005C7188AEFF2D0080BC79FF750075FF53B1",
  "EB9292D67F62EEAE6DC59B52EDD77988CE9054AAB892B6ED9D85D6C39CEBC078BCEA8DBE",
  "FFADADF17B54FFC389DE9F3CFFEA95A2E5AC39BECEA7C7FFAB86FFDAB4FFE06EDBFFA6D7",
  "F5ABABFFAA8CFFC184F2C172F8E494A8E3AC7FD6E2B3CFFFC1A7FFDCB9FFEE9AE7FFB3D9",
}
local names={"Original N2N","MIDI map","A - Soft","B - Pastel","C - Light"}
local styles={"Color on dark","Black on color","White on color"}
local labels={"Diatonic brightness","Diatonic saturation","Chromatic brightness","Chromatic saturation","Hue rotation"}
local chrom={[2]=true,[4]=true,[7]=true,[9]=true,[11]=true}
local function shift(x,p)
  return x+(p<0 and x or 1-x)*p/100
end
local function adjust(hex,lift,sat,rotation,t)
  local n=tonumber(hex,16)
  local r,g,b=(n>>16)/255,((n>>8)&255)/255,(n&255)/255
  local a,z=math.max(r,g,b),math.min(r,g,b)
  local d,l,h,s=a-z,(a+z)/2,0,0
  if d>0 then
    s=d/(1-math.abs(2*l-1))
    h=a==r and (g-b)/d or a==g and (b-r)/d+2 or (r-g)/d+4
  end
  l,s,h=shift(l,lift),shift(s,sat),(h+rotation/60)%6
  l,s,h=shift(l,t[1]),shift(s,t[2]),(h+t[3]/60)%6
  local c=(1-math.abs(2*l-1))*s
  local function channel(i)
    local k=(h+i)%6
    return math.floor(255*(l+c*(math.max(0,math.min(k-1,5-k,1))-.5))+.5)
  end
  return ("%02X%02X%02X"):format(channel(3),channel(1),channel(5))
end
local degrees={"1","b2","2","b3","3","4","#4","5","b6","6","b7","7"}
local function empty()
  local t={}
  for i=1,12 do t[i]={0,0,0,0} end
  return t
end
local function generate(p,style,v,intensity,steps)
  intensity,steps=intensity or 100,steps or empty()
  local colors,levels,edits={},{},{}
  for i=1,12 do
    local j=chrom[i] and 3 or 1
    colors[i]=adjust(palettes[p]:sub(i*6-5,i*6),v[j],v[j+1],v[5],steps[i])
    local t=steps[i]
    levels[i]=("%03d"):format(math.max(0,math.min(500,intensity+t[4])))
    if t[1]~=0 or t[2]~=0 or t[3]~=0 or t[4]~=0 then
      edits[#edits+1]=("%s brightness %+d%%, saturation %+d%%, hue %+d deg, tint %+d points"):format(degrees[i],t[1],t[2],t[3],t[4])
    end
  end
  local lines={"N2N Harmony v2 | "..names[p].." | "..styles[style]}
  for i,label in ipairs(labels) do lines[#lines+1]=label.." "..v[i]..(i==5 and " deg" or "%") end
  lines[#lines+1]="Dark background tint "..intensity.."%"
  for _,edit in ipairs(edits) do lines[#lines+1]=edit end
  lines[#lines+1]="1 b2 2 b3 3 4 #4 5 b6 6 b7 7"
  lines[#lines+1]="#"..table.concat(colors," #")
  return ("%02d"):format((style-1)*5+p-1)..table.concat(colors)..table.concat(levels),table.concat(lines,"\n")
end
local function candidate(brighter)
  local t={
    {-4,9,0,0},{2,0,7,12},{-2,6,0,0},{7,5,0,12},
    {-30,-23,-4,0},{-30,-48,0,0},{2,2,0,0},{-15,15,0,0},
    {23,-39,-10,0},{-7,31,0,0},{7,-10,0,0},{-3,4,0,0}
  }
  if brighter then
    t[2][1],t[4][1],t[7][1],t[9][1],t[11][1]=22,17,6,50,28
  end
  return 2,1,{12,-8,-1,0,-7},133,t
end
local r=reaper
local title="N2N Harmony Compare"
if not r.ImGui_CreateContext or not r.N2N_HarmonyColorsV2 then
  r.ShowMessageBox("Requires ReaImGui and N2N Harmonic Ruler 0.21. Restart REAPER after installing.",title,0)
  return
end
local ctx=r.ImGui_CreateContext(title)
local p,style,v,intensity,steps=candidate(false)
local selected=9
local prev=r.GetExtState(title,"v2")
local values={}
for x in prev:gmatch("%-?%d+") do values[#values+1]=tonumber(x) end
if (#values==7 or #values==56) and names[values[1]] and styles[values[2]] then
  p,style=values[1],values[2]
  for i=1,5 do if math.abs(values[i+2])<=(i==5 and 180 or 100) then v[i]=values[i+2] end end
end
if #values==56 then
  intensity=math.max(0,math.min(500,values[8]))
  for i=1,12 do
    for j,limit in ipairs({100,100,180,500}) do
      steps[i][j]=math.max(-limit,math.min(limit,values[8+(i-1)*4+j]))
    end
  end
end
local function slider(label,x,lo,hi,fmt)
  r.ImGui_SetNextItemWidth(ctx,260)
  local _,n=r.ImGui_SliderInt(ctx,label,x,lo,hi,fmt)
  return math.max(lo,math.min(hi,n))
end
local last,copied,normal
local function apply(cmd)
  if last==cmd then return end
  local proj=r.EnumProjects(-1,"")
  if proj and r.N2N_HarmonyColorsV2(proj,cmd)>0 then last=cmd end
end
r.atexit(function() if normal then apply(normal) end end)
local function frame()
  local show,open=r.ImGui_Begin(ctx,title,true,r.ImGui_WindowFlags_AlwaysAutoResize())
  local compare=false
  if show then
    if r.ImGui_Button(ctx,"A - Original settings") then p,style,v,intensity,steps=candidate(false) end
    r.ImGui_SameLine(ctx)
    if r.ImGui_Button(ctx,"B - Brighter chromatics") then p,style,v,intensity,steps=candidate(true) end
    r.ImGui_SetNextItemWidth(ctx,260)
    local changed,index=r.ImGui_Combo(ctx,"Starting palette",p-1,table.concat(names,"\0").."\0")
    if changed then p=index+1 end
    for i,label in ipairs(styles) do
      if i>1 then r.ImGui_SameLine(ctx) end
      if r.ImGui_RadioButton(ctx,label,style==i) then style=i end
    end
    for i,label in ipairs(labels) do
      if i%2==1 then r.ImGui_Separator(ctx) end
      local lim=i==5 and 180 or 100
      r.ImGui_SetNextItemWidth(ctx,260)
      local _,x=r.ImGui_SliderInt(ctx,label,v[i],-lim,lim,i==5 and "%d deg" or "%d%%")
      v[i]=math.max(-lim,math.min(lim,x))
    end
    r.ImGui_Separator(ctx)
    if style==1 then
      intensity=slider("Background tint",intensity,0,500,"%d%%")
    end
    r.ImGui_Separator(ctx)
    r.ImGui_SetNextItemWidth(ctx,100)
    local pick,id=r.ImGui_Combo(ctx,"Scale step",selected-1,table.concat(degrees,"\0").."\0")
    if pick then selected=id+1 end
    r.ImGui_SameLine(ctx)
    if r.ImGui_Button(ctx,"Reset step") then steps[selected]={0,0,0,0} end
    local t=steps[selected]
    t[1]=slider("Step brightness",t[1],-100,100,"%d%%")
    t[2]=slider("Step saturation",t[2],-100,100,"%d%%")
    t[3]=slider("Step hue",t[3],-180,180,"%d deg")
    if style==1 then
      t[4]=slider("Step tint offset",t[4],-500,500,"%+d")
      r.ImGui_Text(ctx,("Tint for %s   %d%%"):format(degrees[selected],math.max(0,math.min(500,intensity+t[4]))))
    end
    r.ImGui_Separator(ctx)
    r.ImGui_Button(ctx,"Hold for unadjusted")
    compare=r.ImGui_IsItemActive(ctx)
    r.ImGui_SameLine(ctx)
    if r.ImGui_Button(ctx,"Reset sliders") then v,intensity,steps={0,0,0,0,0},100,empty() end
    r.ImGui_SameLine(ctx)
    local report
    normal,report=generate(p,style,v,intensity,steps)
    if r.ImGui_Button(ctx,"Copy settings") then
      r.ImGui_SetClipboardText(ctx,report)
      copied=report
    end
    if copied==report then r.ImGui_Text(ctx,"Copied settings and all 12 RGB colors.")
    else r.ImGui_Text(ctx,"Chromatic includes b2, b3, #4, b6 and b7.") end
    r.ImGui_End(ctx)
  end
  if normal then
    apply(compare and open and generate(p,style,{0,0,0,0,0}) or normal)
    local state=p..","..style..","..table.concat(v,",")..","..intensity
    for _,t in ipairs(steps) do state=state..","..table.concat(t,",") end
    if state~=prev then r.SetExtState(title,"v2",state,true) prev=state end
  end
  if open then r.defer(frame) end
end
frame()
