-- @noindex
-- Read-only host comparison. Refreshes only Core's session inventory.
local r = reaper
local function check()
  if not r.APIExists("N2N_RegistryV2") then return "SKIP  Core V2 unavailable" end
  local function get(key) return r.GetExtState("N2N_CORE_REGISTRY_V2", key) end
  local project = r.EnumProjects(-1, "")
  assert(r.N2N_RefreshRegistryNow() and r.N2N_RegistryV2(), "No active inventory")
  local data = get("snapshot")
  local token, activation, generation, change = data:match("^V2\t(%d+)\t(%d+)\t(%d+)\t([%-0-9]+)\n")
  assert(token and token ~= "0" and generation == get("generation") and data:sub(-4) == "END\n", "Incomplete inventory")
  assert(tonumber(change) == r.GetProjectStateChangeCount(project), "Project changed during scan")
  local tracks, effects, found = {}, {}, {}
  for line in data:gmatch("[^\n]+") do
    local row = {}
    for v in (line.."\t"):gmatch("([^\t]*)\t") do row[#row+1] = v end
    local i, f = tonumber(row[2]), tonumber(row[3])
    if row[1] == "T" then
      local tr = r.GetTrack(project, i-1)
      assert(tr and not tracks[i] and r.GetTrackGUID(tr):upper() == row[3]:upper(), line)
      tracks[i] = tr
    elseif row[1] == "F" then
      local tr, key = tracks[i], i.."/"..f
      assert(tr and not effects[key] and #row == 8 and f >= 0 and f < r.TrackFX_GetCount(tr), line)
      assert(r.TrackFX_GetFXGUID(tr,f):upper() == row[4]:upper(), line)
      assert(math.floor(r.TrackFX_GetParam(tr,f,4)+0.5) == tonumber(row[5]), line)
      effects[key] = true
    else
      assert(row[1] == "V2" or line == "END", line)
    end
  end
  local names = {"n2n arp", "n2n drum arranger", "n2n step"}
  for i=1,r.CountTracks(project) do
    local tr = assert(tracks[i], "Missing track "..i)
    for f=0,r.TrackFX_GetCount(tr)-1 do
      local ok, file = r.TrackFX_GetNamedConfigParm(tr,f,"fx_ident")
      local name = ok and file:lower():gsub("\\","/"):match("([^/]+)$")
      for _, expected in ipairs(names) do
        if name == expected..".jsfx" or name == expected then
          assert(effects[i.."/"..f], "Missing "..expected.." on track "..i)
          found[expected] = true
        end
      end
    end
  end
  assert(project == r.EnumProjects(-1,""), "Active tab changed")
  local out = {"PASS  Inventory for session "..token.." activation "..activation, get("capabilities")}
  for _,name in ipairs(names) do out[#out+1] = (found[name] and "PASS  " or "SKIP  No fixture for ")..name end
  return table.concat(out,"\n")
end
local ok, result = pcall(check)
reaper.ShowConsoleMsg((ok and result or "FAIL  "..tostring(result)).."\n")
