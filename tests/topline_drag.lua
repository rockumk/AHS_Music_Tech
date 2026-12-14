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
