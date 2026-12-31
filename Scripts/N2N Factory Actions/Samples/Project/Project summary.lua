-- @description N2N sample - Project summary
-- @version 1.0.0
-- @author Rock Kennedy
-- @noindex
-- Read-only N2N Actions sample.
reaper.defer(function() end) -- Avoid an automatic undo point.
local name = reaper.GetProjectName(0, "")
if name == "" then name = "Untitled project" end
reaper.MB(("%s\n\nTracks: %d\nSelected tracks: %d\nMedia items: %d"):format(
  name, reaper.CountTracks(0), reaper.CountSelectedTracks(0), reaper.CountMediaItems(0)),
  "Project summary", 0)
