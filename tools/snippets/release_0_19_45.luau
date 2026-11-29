-- 0.19.45 (whole release, run in each place). Run in a place (execute_luau, Edit). Idempotent.
-- (1) TIME PLAYED board showed "Player" instead of names: Roblox's name lookups (UserService batch and
--     Players:GetNameFromUserIdAsync) answered HTTP 429 Too Many Requests, and every row fell back to "Player".
--     Now the name is saved in the board key itself ("<id>:<name>", new stores GunshipTime_v2 /
--     GunshipTimeD2_<day> / GunshipTimeW2_<week>), so the board needs no lookups. The record in
--     GunshipPlayTime_v1 keeps the totals (unchanged) plus n = the name, so a renamed player's old row is removed.
--     Lookups are still there for old-style keys (players in this server, batch, then one at a time).
-- (2) Nothing from a test flight counts: no rank goal progress (Ranks bump), Tab shows your lifetime kills
--     (not the test kills) and the time on a test flight isn't added to TIME PLAYED. (Live test servers already
--     saved nothing; this also stops the HUD toasts and Studio's same-server test flights.)
local SES = game:GetService("ScriptEditorService")
local SSS = game:GetService("ServerScriptService")
local log = {}
local function patch(scr, list)
	local src = scr.Source
	local changed = false
	for _, p in ipairs(list) do
		if src:find(p[2], 1, true) then
			continue
		end
		local a, b = src:find(p[1], 1, true)
		assert(a, "anchor not found in " .. scr.Name .. ": " .. p[1]:sub(1, 80))
		assert(not src:find(p[1], b + 1, true), "anchor twice in " .. scr.Name .. ": " .. p[1]:sub(1, 80))
		src = src:sub(1, a - 1) .. p[2] .. src:sub(b + 1)
		changed = true
	end
	if changed then
		SES:UpdateSourceAsync(scr, function()
			return src
		end)
	end
	table.insert(log, scr.Name .. (if changed then " patched" else " ok"))
end

-- (1) + (2) PlayTime
patch(SSS.PlayTime, {
	{
		"local function flush(p: Player)\n",
		"-- (0.19.45) a test flight's time doesn't count (live test servers and Studio's same-server test flights)\nlocal testOn = Shared:GetAttribute(\"TestFlight\") == true\nlocal function flush(p: Player)\n",
	},
	{
		"\tif secs < 1 then\n\t\treturn\n\tend\n",
		"\tif secs < 1 then\n\t\treturn\n\tend\n\tif testOn then\n\t\tsince[p] = now -- (0.19.45: test flight time is dropped)\n\t\treturn\n\tend\n",
	},
	{
		"local function onJoin(p: Player)\n",
		"Shared:GetAttributeChangedSignal(\"TestFlight\"):Connect(function()\n\tlocal on = Shared:GetAttribute(\"TestFlight\") == true\n\tif on == testOn then\n\t\treturn\n\tend\n\tlocal now = os.clock()\n\tfor _, p in ipairs(Players:GetPlayers()) do\n\t\tif on then\n\t\t\ttask.spawn(flush, p) -- the time up to the test flight still counts (flush reads testOn before it yields)\n\t\telseif since[p] then\n\t\t\tsince[p] = now -- back from it: count from here\n\t\tend\n\tend\n\ttestOn = on\nend)\n\nlocal function onJoin(p: Player)\n",
	},
	{
		"\t\tlocal need = {}\n\t\tfor _, e in ipairs(page) do\n\t\t\tlocal id = tonumber(e.key)\n\t\t\tif id and not nameCache[id] then\n\t\t\t\ttable.insert(need, id)\n\t\t\tend\n\t\tend\n\t\tif #need > 0 then\n\t\t\tpcall(function()\n\t\t\t\tfor _, info in ipairs(game:GetService(\"UserService\"):GetUserInfosByUserIdsAsync(need)) do\n\t\t\t\t\tnameCache[info.Id] = info.Username\n\t\t\t\tend\n\t\t\tend)\n\t\tend\n",
		"\t\t-- (0.19.45) names: players in this server, then one batch, then one at a time (the batch can fail)\n\t\tlocal need = {}\n\t\tfor _, e in ipairs(page) do\n\t\t\tlocal id = tonumber(e.key)\n\t\t\tif id and not nameCache[id] then\n\t\t\t\tlocal inServer = Players:GetPlayerByUserId(id)\n\t\t\t\tif inServer then\n\t\t\t\t\tnameCache[id] = inServer.Name\n\t\t\t\telse\n\t\t\t\t\ttable.insert(need, id)\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\t\tif #need > 0 then\n\t\t\tpcall(function()\n\t\t\t\tfor _, info in ipairs(game:GetService(\"UserService\"):GetUserInfosByUserIdsAsync(need)) do\n\t\t\t\t\tif info.Username then\n\t\t\t\t\t\tnameCache[info.Id] = info.Username\n\t\t\t\t\tend\n\t\t\t\tend\n\t\t\tend)\n\t\t\tfor _, id in ipairs(need) do\n\t\t\t\tif not nameCache[id] then\n\t\t\t\t\tpcall(function()\n\t\t\t\t\t\tnameCache[id] = Players:GetNameFromUserIdAsync(id)\n\t\t\t\t\tend)\n\t\t\t\tend\n\t\t\tend\n\t\tend\n",
	},
	{
		"local function refresh()\n\ttask.spawn(fill, \"LB_Time\", allBoard, \"t\")\n\ttask.spawn(fill, \"LB_Time_D\", periodStore(\"GunshipTimeD\", dayId()), \"dt\")\n\ttask.spawn(fill, \"LB_Time_W\", periodStore(\"GunshipTimeW\", weekId()), \"wt\")\nend\n",
		"local function refresh()\n\t-- (0.19.45) one after another, so the later tabs reuse the names the first one looked up\n\tfill(\"LB_Time\", allBoard, \"t\")\n\tfill(\"LB_Time_D\", periodStore(\"GunshipTimeD\", dayId()), \"dt\")\n\tfill(\"LB_Time_W\", periodStore(\"GunshipTimeW\", weekId()), \"wt\")\nend\n",
	},
	-- the name rides in the board key ("<id>:<name>", v2 stores), so the board needs no name lookups at all
	-- (Roblox's name lookups were answering HTTP 429 Too Many Requests). Each player's row moves over to v2
	-- on their next save (the all-time total comes from GunshipPlayTime_v1, which is unchanged).
	{
		"\tallBoard = DataStoreService:GetOrderedDataStore(\"GunshipTime_v1\")\n",
		"\tallBoard = DataStoreService:GetOrderedDataStore(\"GunshipTime_v2\") -- (0.19.45) keys \"<id>:<name>\"\n",
	},
	{
		"\tlocal name = kind .. \"_\" .. id\n",
		"\tlocal name = kind .. \"2_\" .. id -- (0.19.45) v2: keys \"<id>:<name>\"\n",
	},
	{
		"\tlocal ok, rec = pcall(function()\n\t\treturn store:UpdateAsync(\"u\" .. p.UserId, function(old)\n\t\t\treturn add(if type(old) == \"table\" then old else {}, secs)\n\t\tend)\n\tend)\n",
		"\tlocal oldName -- (0.19.45) the name this record had, so a renamed player's old board row can go\n\tlocal ok, rec = pcall(function()\n\t\treturn store:UpdateAsync(\"u\" .. p.UserId, function(old)\n\t\t\told = if type(old) == \"table\" then old else {}\n\t\t\toldName = old.n\n\t\t\told.n = p.Name\n\t\t\treturn add(old, secs)\n\t\tend)\n\tend)\n",
	},
	{
		"\tlocal key = tostring(p.UserId)\n",
		"\tlocal key = p.UserId .. \":\" .. p.Name -- (0.19.45) the name rides in the key\n",
	},
	{
		"\t\t\t\te[1]:SetAsync(key, math.floor(e[2] / 60))\n\t\t\tend)\n\t\tend\n\tend\n",
		"\t\t\t\te[1]:SetAsync(key, math.floor(e[2] / 60))\n\t\t\tend)\n\t\tend\n\tend\n\tif oldName and oldName ~= p.Name then\n\t\t-- renamed: take the old \"<id>:<old name>\" rows off the boards\n\t\tfor _, s in ipairs({ allBoard, periodStore(\"GunshipTimeD\", rec.d), periodStore(\"GunshipTimeW\", rec.w) }) do\n\t\t\tif s then\n\t\t\t\tpcall(function()\n\t\t\t\t\ts:RemoveAsync(p.UserId .. \":\" .. oldName)\n\t\t\t\tend)\n\t\t\tend\n\t\tend\n\tend\n",
	},
	{
		"\t\tfor _, e in ipairs(page) do\n\t\t\tlocal id = tonumber(e.key)\n\t\t\ttable.insert(entries, { (id and nameCache[id]) or \"Player\", e.value })\n",
		"\t\tfor _, e in ipairs(page) do\n\t\t\tlocal id = tonumber(e.key)\n\t\t\tlocal keyName = string.match(e.key, \"^%d+:(.+)$\") -- (0.19.45) v2 keys carry the name\n\t\t\ttable.insert(entries, { keyName or (id and nameCache[id]) or \"Player\", e.value })\n",
	},
})

-- (2) Ranks: no rank goal progress on a test flight
patch(SSS.ConvoyServer.Ranks, {
	{
		"\tif not s or Shared:GetAttribute(\"Tutorial\") then\n",
		"\tif not s or Shared:GetAttribute(\"Tutorial\") or Shared:GetAttribute(\"TestFlight\") then -- (0.19.45: test flights don't count)\n",
	},
})

-- (2) Leaderstats: Tab shows lifetime kills on a test flight
patch(SSS.Leaderstats, {
	{
		"\tif Shared:GetAttribute(\"State\") == \"Running\" and p:GetAttribute(\"LiveKills\") ~= nil then\n",
		"\tif Shared:GetAttribute(\"State\") == \"Running\" and p:GetAttribute(\"LiveKills\") ~= nil and not Shared:GetAttribute(\"TestFlight\") then -- (0.19.45: a test flight shows lifetime kills)\n",
	},
	{
		"Shared:GetAttributeChangedSignal(\"State\"):Connect(function()\n",
		"for _, attr in ipairs({ \"State\", \"TestFlight\" }) do -- (0.19.45: TestFlight too)\nShared:GetAttributeChangedSignal(attr):Connect(function()\n",
	},
	{
		"end)\nPlayers.PlayerAdded:Connect(setup)\n",
		"end)\nend\nPlayers.PlayerAdded:Connect(setup)\n",
	},
})

game.ReplicatedStorage.Convoy:SetAttribute("GameVersion", "0.19.45")
return table.concat(log, ", ")
