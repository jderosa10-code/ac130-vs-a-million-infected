-- 0.19.47 (whole release, run in each place). Run in a place (execute_luau, Edit). Idempotent.
-- The lobby spawn pad still had the "Go to SFX showcase" ProximityPrompt (LobbySpawn.SfxShowcasePrompt) from 0.19.44.
-- The showcase itself (Workspace._SfxShowcase) and the Script that removed the prompt on live servers were already
-- gone, so live players saw a prompt that did nothing. This removes the prompt (and the showcase, if a place still has it).
local removed = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if
		d.Name == "_SfxShowcase"
		or d.Name == "SfxShowcasePrompt"
		or (d:IsA("ProximityPrompt") and d.ActionText:lower():find("sfx showcase", 1, true))
	then
		table.insert(removed, d:GetFullName())
	end
end
for _, d in ipairs(workspace:GetDescendants()) do
	if table.find(removed, d:GetFullName()) then
		d:Destroy()
	end
end
game.ReplicatedStorage.Convoy:SetAttribute("GameVersion", "0.19.47")
return "removed: " .. (if #removed > 0 then table.concat(removed, ", ") else "nothing")
