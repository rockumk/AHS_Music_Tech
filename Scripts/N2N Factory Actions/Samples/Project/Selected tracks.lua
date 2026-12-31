-- @description N2N sample - Selected tracks
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Read-only N2N Actions sample.
reaper.defer(function() end) -- Avoid an automatic undo point.
local count = reaper.CountSelectedTracks(0)
local lines = {}
for i = 0, math.min(count, 20) - 1 do
  local track = reaper.GetSelectedTrack(0, i)
  local _, name = reaper.GetTrackName(track)
  lines[#lines + 1] = name
end
if count == 0 then lines[1] = "No tracks selected." end
if count > 20 then lines[#lines + 1] = ("... and %d more"):format(count - 20) end
reaper.MB(table.concat(lines, "\n"), "Selected tracks", 0)
