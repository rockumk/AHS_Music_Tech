-- @noindex
local f=assert(io.open('Scripts/N2N Topline.lua'))
local src=f:read("a")
local test=assert(src:match("(state%.split_note_width = 20.-)\nlocal function find_manual_harmony_at"))
state={px_per_qn=1}
function qn_to_screen_x(x) return x*state.px_per_qn end
function pitch_center_screen_y() return 50 end
function get_note_visual_h() return 16 end
assert(load(test))()
for _,w in ipairs{4,8,19,20,21,80,100} do
 state.notes={{pitch=64,start_qn=0,end_qn=w}}
 for _,y in ipairs{43,50,57} do
  local function zone(x,expected)
   local n,edge=state.find_note_edit_at(x,y)
   assert(n and edge==expected,table.concat({w,x,y,expected,tostring(edge)},','))
  end
  zone(w/2,(w<20 and y>=50) and "none" or "body")
  zone(1,w<20 and y<50 and "body" or "left")
  zone(w-1,w<20 and y<50 and "body" or "right")
  if w>=20 then zone(6,"body");zone(w-6,"body") end
  table.insert(state.notes,{pitch=64,start_qn=w,end_qn=2*w})
  zone(w,w<20 and y<50 and "body" or "division")
  table.remove(state.notes)
 end
end
print("PASS narrow/wide move, resize and shared boundary hit tests")

local draw=assert(src:match("(function state%.draw_note_edit_hover.-)\n%-%- Capture collision"))
assert(load(draw))()
local triangle
function set_col() end
gfx={rect=function() end,triangle=function(...) triangle={...} end}
for _,w in ipairs{4,19,20,80} do
  local n={pitch=64,start_qn=20,end_qn=20+w}
  for _,dir in ipairs{-1,1} do
    state.note_edit_hover={note=n,edge=dir<0 and "left" or "right"}
    triangle=nil
    state.draw_note_edit_hover(0,120,0,100,qn_to_screen_x,pitch_center_screen_y)
    local x,y,bottom_x,bottom_y,tip,mid=table.unpack(triangle)
    assert(x==bottom_x and x==(dir<0 and 20 or 19+w))
    assert((tip-x)*dir>0 and mid==(y+bottom_y)/2 and mid>50)
    triangle=nil
    state.draw_note_edit_hover(20,20+w,0,100,qn_to_screen_x,pitch_center_screen_y)
    assert(not triangle)
  end
end
print("PASS outward lower corners and grid clipping")
