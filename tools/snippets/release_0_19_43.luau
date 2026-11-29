-- 0.19.43 (whole release, run in each place). (4) dev-only live player count, (5) debrief SEASON XP strip moved,
-- (6) TIME PLAYED leaderboard: see their sections further down.
-- (1) a small "X REPAIRED THE BUNKER" / "X USED NUKE ALL" line under the wave / NEXT BOSS bar when anyone
-- in the crew uses REPAIR or NUKE ALL (cash), and on phones also the Robux FORTIFY / INSTANT NUKE (PC already gets
-- BattleOffers' big toast for those). Real label in StarterGui (HUD.Top.BuyAlert), LocalScript BuyAlert fills it.
-- (2) boss intro: no cut to the gunner in the cabin any more (Jacob). (3) Roblox's built-in player list (Tab) shows
-- Kills: lifetime kills in the hangar, this run's kills during a run (new Script ServerScriptService.Leaderstats).
-- Run in a place (execute_luau, Edit). Idempotent.
local SES = game:GetService("ScriptEditorService")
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
local function ensureScript(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
		table.insert(log, name .. " created")
	end
	if s.Source ~= source then
		SES:UpdateSourceAsync(s, function()
			return source
		end)
		table.insert(log, name .. " source set")
	else
		table.insert(log, name .. " ok")
	end
end

-- (1a) the label: a copy of ZOMBIES LEFT's text style, smaller, no plate, hidden until something happens
local top = game.StarterGui.GunshipUI_Template.HUD.Top
local lbl = top:FindFirstChild("BuyAlert")
if not lbl then
	lbl = top.Remaining:Clone()
	lbl.Name = "BuyAlert"
	lbl.Parent = top
	table.insert(log, "HUD.Top.BuyAlert created")
end
lbl.Text = ""
lbl.Visible = false
lbl.BackgroundTransparency = 1
lbl.AnchorPoint = Vector2.new(0.5, 0)
lbl.Position = UDim2.fromOffset(450, 150)
lbl.Size = UDim2.fromOffset(620, 26)
lbl.TextSize = 22
lbl.TextScaled = false
lbl.TextWrapped = false
lbl.TextTruncate = Enum.TextTruncate.AtEnd
lbl.TextColor3 = Color3.fromRGB(236, 232, 214)
for _, c in ipairs(lbl:GetChildren()) do
	-- keep only the text outline (the Border-mode "Edge" stroke drew a box round the whole label)
	if not c:IsA("UIStroke") or c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
		c:Destroy()
	else
		c.Thickness = 1.5
	end
end

-- (1b) the server says who used what (cash REPAIR / NUKE ALL)
patch(game.ServerScriptService.ConvoyServer.Mission, {
	{ "\tabilityLog[name] = (abilityLog[name] or 0) + 1\nend\n", [[	abilityLog[name] = (abilityLog[name] or 0) + 1
	if name == "Repair" or name == "Nuke" then -- (0.19.43) the small "X REPAIRED THE BUNKER" line (BuyAlert)
		setAttr("BuyAlert", who.DisplayName .. "|" .. name .. "|" .. tostring(os.clock()))
	end
end
]] },
})

-- (1c) the client line
ensureScript(game.StarterPlayer.StarterPlayerScripts, "LocalScript", "BuyAlert", [[
-- (0.19.43) A small line under the wave / NEXT BOSS bar: "PIGEON REPAIRED THE BUNKER", "PIGEON USED NUKE ALL".
-- Cash REPAIR / NUKE ALL come from Mission (Convoy BuyAlert "name|Repair|t"); the Robux FORTIFY / INSTANT NUKE come
-- from Convoy Purchase and only show here on phones (PC gets BattleOffers' big toast for those).
-- The label is a real instance: StarterGui.GunshipUI_Template.HUD.Top.BuyAlert.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Convoy")
local Aim = require(Shared:WaitForChild("Aim"))

local gui = player:WaitForChild("PlayerGui"):WaitForChild("GunshipUI")
local top = gui:WaitForChild("HUD"):WaitForChild("Top")
local label = top:WaitForChild("BuyAlert")

local SHOW_FOR = 3.5
local LIME = Color3.fromRGB(150, 192, 76)
local AMBER = Color3.fromRGB(255, 176, 0)
local TEXT = {
	Repair = { "REPAIRED THE BUNKER", LIME },
	Nuke = { "USED NUKE ALL", AMBER },
	Fortify = { "BOUGHT A FORTIFY", LIME },
	InstantNuke = { "CALLED IN AN INSTANT NUKE", AMBER },
}

local token = 0
local function show(who: string, kind: string)
	local t = TEXT[kind]
	if not t or Shared:GetAttribute("Tutorial") or Shared:GetAttribute("State") ~= "Running" then
		return
	end
	-- right under whatever is lowest of ZOMBIES LEFT / NEXT BOSS (phones move them)
	local y = 0
	for _, n in ipairs({ "Wave", "Remaining", "Boss" }) do
		local o = top:FindFirstChild(n)
		if o and o:IsA("GuiObject") and o.Visible then
			y = math.max(y, o.Position.Y.Offset + o.Size.Y.Offset)
		end
	end
	label.Position = UDim2.new(label.Position.X.Scale, label.Position.X.Offset, 0, y + 6)
	local name = if who == player.DisplayName then "YOU" else string.upper(who)
	label.Text = name .. " " .. t[1]
	label.TextColor3 = t[2]
	label.TextTransparency = 0
	label.Visible = true
	token += 1
	local mine = token
	task.delay(SHOW_FOR, function()
		if token == mine then
			label.Visible = false
		end
	end)
end

Shared:GetAttributeChangedSignal("BuyAlert"):Connect(function()
	local who, kind = string.match(Shared:GetAttribute("BuyAlert") or "", "^(.-)|(.-)|")
	if who then
		show(who, kind)
	end
end)
Shared:GetAttributeChangedSignal("Purchase"):Connect(function()
	local who, key = string.match(Shared:GetAttribute("Purchase") or "", "^(.-)|(.-)|")
	local phone = Aim.touch() and camera.ViewportSize.Y < 900
	if who and phone then
		show(who, if key == "Repair" then "Fortify" elseif key == "Nuke" then "InstantNuke" else "")
	end
end)
Shared:GetAttributeChangedSignal("State"):Connect(function()
	if Shared:GetAttribute("State") ~= "Running" then
		label.Visible = false
	end
end)
]])

-- (2) boss intro without the cut to the gunner in the cabin (Jacob)
patch(game.StarterPlayer.StarterPlayerScripts.GunshipClient, {
	{ "\t\tcabinShot(1.2), -- alarm in the cabin first\n", "\t\t-- (0.19.43: no cut to the gunner in the cabin here any more, Jacob)\n" },
})

-- (3) Roblox's player list (Tab): Kills
ensureScript(game.ServerScriptService, "Script", "Leaderstats", [[
-- (0.19.43) Roblox's built-in player list (Tab, top right) shows each player's Kills: their lifetime kills
-- (TotalKills) in the hangar, and this run's kills (LiveKills, set by Mission as they shoot) during a run.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Convoy")

local function value(p: Player): number
	if Shared:GetAttribute("State") == "Running" and p:GetAttribute("LiveKills") ~= nil then
		return p:GetAttribute("LiveKills") or 0
	end
	return p:GetAttribute("TotalKills") or 0
end

local function setup(p: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Parent = stats
	stats.Parent = p
	local function refresh()
		kills.Value = value(p)
	end
	p:GetAttributeChangedSignal("LiveKills"):Connect(refresh)
	p:GetAttributeChangedSignal("TotalKills"):Connect(refresh)
	refresh()
end

Shared:GetAttributeChangedSignal("State"):Connect(function()
	for _, p in ipairs(Players:GetPlayers()) do
		local s = p:FindFirstChild("leaderstats")
		local k = s and s:FindFirstChild("Kills")
		if k then
			k.Value = value(p)
		end
	end
end)
Players.PlayerAdded:Connect(setup)
for _, p in ipairs(Players:GetPlayers()) do
	setup(p)
end
]])

-- (4) DEV ONLY: live player count across every server of every place (pigeon + Jacob)
do
	local SS = game:GetService("ServerStorage")
	local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	local PLATE, LINE, TXT, INK = Color3.fromRGB(27, 30, 22), Color3.fromRGB(74, 78, 58), Color3.fromRGB(236, 232, 214), Color3.fromRGB(19, 24, 22)
	local GREY, Y, GREEN = Color3.fromRGB(150, 150, 128), Color3.fromRGB(245, 197, 24), Color3.fromRGB(120, 200, 70)
	local function new(class, props, parent)
		local o = Instance.new(class)
		for k, v in pairs(props) do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function plate(o)
		o.BackgroundColor3, o.BackgroundTransparency, o.BorderSizePixel = PLATE, 0.12, 0
		new("UIStroke", { Name = "Edge", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = LINE, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter }, o)
	end
	local function label(name, parent, props)
		local l = new("TextLabel", {
			Name = name, BackgroundTransparency = 1, FontFace = OSWALD, TextScaled = true, TextColor3 = TXT,
			Text = "", Size = UDim2.fromScale(1, 1),
		}, parent)
		for k, v in pairs(props or {}) do
			l[k] = v
		end
		new("UIStroke", { Color = INK, Thickness = 1.5 }, l)
		return l
	end
	local ui = SS:FindFirstChild("DevLiveUI")
	if not ui then
		ui = new("ScreenGui", { Name = "DevLiveUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = true }, SS)
		-- the top bar button (TopbarPlus, next to CODES) opens this: where everyone is
		local panel = new("Frame", {
			Name = "Panel", Visible = false, AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.fromScale(0.006, 0.065), Size = UDim2.fromScale(0.5, 0.22),
		}, ui)
		plate(panel)
		panel.BackgroundTransparency = 0
		new("UIAspectRatioConstraint", { AspectRatio = 1.45, DominantAxis = Enum.DominantAxis.Height }, panel)
		new("UISizeConstraint", { MinSize = Vector2.new(203, 140) }, panel)
		new("Frame", { Name = "Lip", Size = UDim2.fromScale(1, 0.025), BackgroundColor3 = Y, BorderSizePixel = 0 }, panel)
		local body = new("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0, 0.025), Size = UDim2.fromScale(1, 0.975) }, panel)
		new("UIPadding", { PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.04, 0), PaddingBottom = UDim.new(0.04, 0) }, body)
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0.012, 0) }, body)
		local rows = {
			{ "Title", 0.11, GREY, "DEVS ONLY  //  PLAYING RIGHT NOW" },
			{ "Total", 0.21, Y, "..." },
			{ "Hangar", 0.12, TXT, "HANGAR" },
			{ "Tutorial", 0.12, TXT, "TUTORIAL" },
			{ "Runs", 0.12, TXT, "IN RUNS" },
			{ "Maps", 0.1, GREY, "" },
			{ "Foot", 0.1, GREY, "" },
		}
		for i, r in ipairs(rows) do
			label(r[1], body, { LayoutOrder = i, Size = UDim2.fromScale(1, r[2]), TextColor3 = r[3], Text = r[4], TextXAlignment = Enum.TextXAlignment.Left })
		end
		table.insert(log, "DevLiveUI built")
	end
	local oldPill = ui:FindFirstChild("Pill") -- (first build had its own button, over the gem bar)
	if oldPill then
		oldPill:Destroy()
		ui.Panel.AnchorPoint = Vector2.new(0, 0)
		ui.Panel.Position = UDim2.fromScale(0.006, 0.065)
		table.insert(log, "DevLiveUI pill removed")
	end
	ensureScript(ui, "LocalScript", "Client", [==[
-- (0.19.43) DEV ONLY (only pigeon + Jacob get this ScreenGui: DevLiveCount clones it into their PlayerGui). A
-- "12 LIVE" button on Roblox's top bar (TopbarPlus, like CODES) opens the panel with where everyone is. The server
-- puts the live numbers on this ScreenGui's attributes every 5 s.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Icon = require(ReplicatedStorage:WaitForChild("TopbarPlus"):WaitForChild("Icon"))
local gui = script.Parent
local panel = gui:WaitForChild("Panel")
local body = panel:WaitForChild("Body")
local AMBER = Color3.fromRGB(255, 176, 0)
local YELLOW = Color3.fromRGB(245, 197, 24)

local icon = Icon.new()
icon:setName("DevLive")
icon:setLabel("... LIVE")
icon:oneClick(true)
icon.selected:Connect(function()
	panel.Visible = not panel.Visible
end)

local function comma(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function n(k: string): number
	return tonumber(gui:GetAttribute(k)) or 0
end
local function draw()
	local at = gui:GetAttribute("At")
	if not at then
		icon:setLabel("... LIVE")
		return
	end
	local total = n("Total")
	local age = math.max(0, math.floor(workspace:GetServerTimeNow() - at))
	local stale = age > 15 or gui:GetAttribute("Error") == true
	icon:setLabel(comma(total) .. (if stale then " LIVE?" else " LIVE"))
	body.Total.Text = comma(total) .. (if total == 1 then " PLAYER" else " PLAYERS")
	body.Total.TextColor3 = if stale then AMBER else YELLOW
	body.Hangar.Text = "HANGAR  " .. comma(n("Hangar"))
	body.Tutorial.Text = "TUTORIAL  " .. comma(n("Tutorial"))
	body.Runs.Text = "IN RUNS  " .. comma(n("Runs"))
	body.Maps.Text = gui:GetAttribute("Maps") or ""
	local studio = n("Studio")
	body.Foot.Text = comma(n("Servers")) .. " SERVERS  //  " .. age .. "S AGO" .. (if studio > 0 then "  //  +" .. studio .. " IN STUDIO" else "")
end
gui.AttributeChanged:Connect(draw)

-- phones: top right like CODES, and the panel opens under it there
local side = nil
local function place()
	local vp = workspace.CurrentCamera.ViewportSize
	local want = if UIS.TouchEnabled and vp.Y > 200 and vp.Y < 600 then "Right" else "Left"
	if want ~= side then
		side = want
		icon:align(want)
		panel.AnchorPoint = Vector2.new(if want == "Right" then 1 else 0, 0)
		panel.Position = UDim2.fromScale(if want == "Right" then 0.994 else 0.006, 0.065)
	end
end
place()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)

while true do
	draw()
	task.wait(1)
end
]==])
	ensureScript(game.ServerScriptService, "Script", "DevLiveCount", [==[
-- (0.19.43) DEV ONLY: how many people are in the game right now, over every server of every place (hangar,
-- tutorial, runs on each map). Roblox's own number lags by minutes; this one is about 5 s behind.
-- Every server writes its player count to the MemoryStore sorted map "LiveCount" (key = JobId, 25 s expiry,
-- every 5 s), so a server that shuts down drops out by itself. A server with a dev in it reads them all and puts the
-- totals on that dev's own copy of ServerStorage.DevLiveUI (attributes on a ScreenGui in their PlayerGui, which only
-- they can see). Nobody else ever gets the GUI or the numbers.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Convoy")
local Places = require(Shared:WaitForChild("Places"))

local DEVS = {
	[89199750] = true, -- bmasterdevil (pigeon)
	[4263620304] = true, -- BING_CHILLING2525 (Jacob, the group owner)
}
local EVERY, TTL = 5, 25
local template = ServerStorage:WaitForChild("DevLiveUI")
local live = MemoryStoreService:GetSortedMap("LiveCount")
local studio = RunService:IsStudio()
local key = if studio or game.JobId == "" then "studio-" .. HttpService:GenerateGUID(false) else game.JobId

local myMap = nil
for name, id in pairs(Places.MAPS) do
	if id == game.PlaceId then
		myMap = (Places.INFO[name] and Places.INFO[name].title) or string.upper(name)
	end
end
local function kind(): string
	if studio then
		return "studio"
	elseif Shared:GetAttribute("ServerRole") == "Lobby" then
		return "hangar"
	elseif Shared:GetAttribute("Tutorial") then
		return "tutorial"
	end
	return "run"
end

local function write()
	pcall(function()
		live:SetAsync(key, { n = #Players:GetPlayers(), k = kind(), m = myMap }, TTL)
	end)
end
local function readAll()
	local all, bound = {}, nil
	for _ = 1, 50 do
		local ok, page = pcall(function()
			return live:GetRangeAsync(Enum.SortDirection.Ascending, 200, bound)
		end)
		if not ok then
			return nil
		end
		for _, e in ipairs(page) do
			table.insert(all, e)
		end
		if #page < 200 then
			break
		end
		bound = page[#page].key
	end
	return all
end

local function devGuis()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local g = DEVS[p.UserId] and p:FindFirstChild("PlayerGui") and p.PlayerGui:FindFirstChild("DevLiveUI")
		if g then
			table.insert(list, g)
		end
	end
	return list
end
local function push(guis)
	local list = readAll()
	if not list then
		for _, g in ipairs(guis) do
			g:SetAttribute("Error", true)
		end
		return
	end
	local t = { total = 0, hangar = 0, tutorial = 0, run = 0, studio = 0, servers = 0 }
	local maps = {}
	for _, e in ipairs(list) do
		local v = e.value
		local c = type(v) == "table" and tonumber(v.n) or 0
		if c > 0 then
			if v.k == "studio" then
				t.studio += c
			else
				t.total += c
				t.servers += 1
				t[v.k] = (t[v.k] or 0) + c
				if v.k == "run" and v.m then
					maps[v.m] = (maps[v.m] or 0) + c
				end
			end
		end
	end
	local mapText = {}
	for name, c in pairs(maps) do
		table.insert(mapText, name .. " " .. c)
	end
	table.sort(mapText)
	for _, g in ipairs(guis) do
		g:SetAttribute("Error", nil)
		g:SetAttribute("Total", t.total)
		g:SetAttribute("Hangar", t.hangar)
		g:SetAttribute("Tutorial", t.tutorial)
		g:SetAttribute("Runs", t.run)
		g:SetAttribute("Studio", t.studio)
		g:SetAttribute("Servers", t.servers)
		g:SetAttribute("Maps", table.concat(mapText, "  //  "))
		g:SetAttribute("At", workspace:GetServerTimeNow())
	end
end

local function onPlayer(p: Player)
	if DEVS[p.UserId] then
		local g = template:Clone()
		g.Parent = p:WaitForChild("PlayerGui")
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayer, p)
end
game:BindToClose(function()
	pcall(function()
		live:RemoveAsync(key)
	end)
end)

while true do
	write()
	local guis = devGuis()
	if #guis > 0 then
		push(guis)
	end
	task.wait(EVERY)
end
]==])
end

-- (5) the debrief's SEASON XP strip: smaller, and beside the 2X GEMS offer instead of over it and the results row
patch(game.StarterPlayer.StarterPlayerScripts.SeasonUI, {
	{ "\tstrip.AnchorPoint = Vector2.new(0.5, 1)\n\tstrip.Position = UDim2.new(0.5, 0, 1, -234)\n\tstrip.Size = UDim2.fromOffset(760, 84)\n",
		"\t-- (0.19.43) in the results row now, at its right end, level with the 2X GEMS offer over the GEMS card (it\n\t-- covered that offer and the cards' tops before). The row's AutoScale sizes it.\n\tstrip.AnchorPoint = Vector2.new(1, 0)\n\tstrip.Position = UDim2.fromOffset(1416, -96)\n\tstrip.Size = UDim2.fromOffset(560, 70)\n" },
	{ "\ttxt(strip, \"Label\", UDim2.fromOffset(22, 8), UDim2.fromOffset(200, 22), 18, Color3.fromRGB(150, 150, 128), Enum.TextXAlignment.Left).Text = \"SEASON XP\"\n\tlocal gain = txt(strip, \"Gain\", UDim2.fromOffset(22, 28), UDim2.fromOffset(200, 48), 44, Y, Enum.TextXAlignment.Left)\n\tlocal tierL = txt(strip, \"Tier\", UDim2.fromOffset(230, 10), UDim2.fromOffset(250, 26), 22, TXT, Enum.TextXAlignment.Left)\n\tlocal xpL = txt(strip, \"XP\", UDim2.fromOffset(480, 12), UDim2.fromOffset(258, 24), 18, TXT, Enum.TextXAlignment.Right)\n\tlocal _, fill = makeBar(strip, UDim2.fromOffset(230, 44), UDim2.fromOffset(508, 24))\n",
		"\ttxt(strip, \"Label\", UDim2.fromOffset(20, 6), UDim2.fromOffset(150, 18), 16, Color3.fromRGB(150, 150, 128), Enum.TextXAlignment.Left).Text = \"SEASON XP\"\n\tlocal gain = txt(strip, \"Gain\", UDim2.fromOffset(20, 24), UDim2.fromOffset(150, 40), 36, Y, Enum.TextXAlignment.Left)\n\tlocal tierL = txt(strip, \"Tier\", UDim2.fromOffset(170, 8), UDim2.fromOffset(200, 24), 20, TXT, Enum.TextXAlignment.Left)\n\tlocal xpL = txt(strip, \"XP\", UDim2.fromOffset(330, 10), UDim2.fromOffset(212, 22), 16, TXT, Enum.TextXAlignment.Right)\n\tlocal _, fill = makeBar(strip, UDim2.fromOffset(170, 38), UDim2.fromOffset(372, 20))\n" },
	{ "\tstrip.ZIndex = 30\n\tstrip.Parent = debrief\n", "\tstrip.ZIndex = 30\n\tstrip.Parent = row or debrief\n" },
	{ "\t\tlocal rs = row and row:FindFirstChild(\"AutoScale\")\n\t\tsc.Scale = if rs then rs.Scale else 1\n",
		"\t\tsc.Scale = if row then 1 else 0.8 -- (inside the row, whose AutoScale already applies)\n" },
})

-- (6) TIME PLAYED: a third hangar leaderboard, a copy of HIGHEST WAVE in blue
do
	local BLUE = Color3.fromRGB(70, 180, 255)
	local hangar = workspace:FindFirstChild("DMZ") and workspace.DMZ:FindFirstChild("Hangar")
	local wall = hangar and hangar:FindFirstChild("LeaderWall")
	if wall and wall:FindFirstChild("Board_Wave") and not wall:FindFirstChild("Board_Time") then
		local wave = wall.Board_Wave
		local amber = wave:GetAttribute("Glow")
		local b = wave:Clone()
		b.Name = "Board_Time"
		b:PivotTo(CFrame.new(-23.6, 0, 0) * wave:GetPivot()) -- the free spot left of HIGHEST WAVE (world -X)
		for _, d in ipairs(b:GetDescendants()) do
			if d:IsA("BasePart") and d.Color == amber then
				d.Color = BLUE
			elseif d:IsA("Light") then
				d.Color = BLUE
			elseif d:IsA("TextLabel") then
				d.Text = "TIME PLAYED"
				d.TextColor3 = BLUE
			end
		end
		b:SetAttribute("Glow", BLUE)
		b:SetAttribute("Stat", "Time")
		b:SetAttribute("Title", "TIME PLAYED")
		b.Parent = wall
		table.insert(log, "Board_Time built")
	end
end
patch(game.StarterPlayer.StarterPlayerScripts.LeaderWall, {
	{ "-- LeaderWall: the two glowing leaderboards in the hangar (HIGHEST WAVE / MOST KILLS), each with",
		"-- LeaderWall: the glowing leaderboards in the hangar (TIME PLAYED / HIGHEST WAVE / MOST KILLS), each with" },
	{ "\treturn (out:gsub(\"^,\", \"\"))\nend\n",
		"\treturn (out:gsub(\"^,\", \"\"))\nend\n-- (0.19.43) TIME PLAYED is in minutes: 45M, 12H 30M, 1,204H\nlocal function playTime(m: number): string\n\tm = math.floor(m)\n\tif m < 60 then\n\t\treturn m .. \"M\"\n\tend\n\tlocal h = math.floor(m / 60)\n\treturn if h < 100 then h .. \"H \" .. m % 60 .. \"M\" else comma(h) .. \"H\"\nend\n" },
	{ "\t\t\tlocal name = txt(f, \"---\", UDim2.fromOffset(68, 10), UDim2.new(1, -196, 1, -20), TAN, nil, 54)\n",
		"\t\t\tlocal VW = if b.stat == \"Time\" then 200 else 116 -- (\"12H 30M\" needs the room)\n\t\t\tlocal name = txt(f, \"---\", UDim2.fromOffset(68, 10), UDim2.new(1, -80 - VW, 1, -20), TAN, nil, 54)\n" },
	{ "\t\t\tlocal val = txt(f, \"\", UDim2.new(1, -124, 0, 0), UDim2.new(0, 116, 1, 0), glow, Enum.TextXAlignment.Right, 60)\n",
		"\t\t\tlocal val = txt(f, \"\", UDim2.new(1, -VW - 8, 0, 0), UDim2.new(0, VW, 1, 0), glow, Enum.TextXAlignment.Right, 60)\n" },
	{ "\t\t\t\trow.name.Text = if e then tostring(e[1]) elseif r == 1 then \"NO RUNS YET\" else \"---\"\n\t\t\t\trow.val.Text = if e then comma(tonumber(e[2]) or 0) else \"\"\n",
		"\t\t\t\trow.name.Text = if e then tostring(e[1]) elseif r == 1 then (if b.stat == \"Time\" then \"NOBODY YET\" else \"NO RUNS YET\") else \"---\"\n\t\t\t\trow.val.Text = if not e then \"\" elseif b.stat == \"Time\" then playTime(tonumber(e[2]) or 0) else comma(tonumber(e[2]) or 0)\n" },
})
ensureScript(game.ServerScriptService, "Script", "PlayTime", [==[
-- (0.19.43) TIME PLAYED: minutes in the game (hangar, tutorial and runs, in every place) for the hangar's third
-- leaderboard (LeaderWall draws Board_Time). Its own stores, so the profile save is untouched:
--   GunshipPlayTime_v1  key "u<id>" = { t = all-time seconds, d = day id, dt = that day's, w = week id, wt = that week's }
--   GunshipTime_v1, GunshipTimeD_<day>, GunshipTimeW_<week>: ordered stores in minutes, for the board's tabs.
-- Each server adds only the time it saw (UpdateAsync), so teleporting between places never loses or doubles time.
-- Hangar servers fill Convoy LB_Time / LB_Time_W / LB_Time_D (the same JSON as the other boards).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Convoy")

local SAVE_EVERY = 180
local function dayId(): number
	return math.floor(os.time() / 86400)
end
local function weekId(): number
	return math.floor((os.time() / 86400 + 3) / 7)
end
local store, allBoard
pcall(function()
	store = DataStoreService:GetDataStore("GunshipPlayTime_v1")
	allBoard = DataStoreService:GetOrderedDataStore("GunshipTime_v1")
end)
local periodStores = {}
local function periodStore(kind: string, id: number)
	local name = kind .. "_" .. id
	if periodStores[name] == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		periodStores[name] = if ok then s else false
	end
	return periodStores[name] or nil
end
local function noSave(): boolean
	return Shared:GetAttribute("DebugNoSave") == true and RunService:IsStudio()
end

local since = {} -- [player] = os.clock() up to which their time is counted
local known = {} -- [player] = { t, dt, wt } seconds: the stored numbers + what this server added
local function add(rec, secs: number)
	local d, w = dayId(), weekId()
	rec.t = (rec.t or 0) + secs
	if rec.d ~= d then
		rec.d, rec.dt = d, 0
	end
	rec.dt = (rec.dt or 0) + secs
	if rec.w ~= w then
		rec.w, rec.wt = w, 0
	end
	rec.wt = (rec.wt or 0) + secs
	return rec
end
local function flush(p: Player)
	local t0 = since[p]
	if not t0 then
		return
	end
	local now = os.clock()
	local secs = now - t0
	if secs < 1 then
		return
	end
	if noSave() or not store then
		since[p] = now
		known[p] = add(known[p] or {}, secs)
		return
	end
	local ok, rec = pcall(function()
		return store:UpdateAsync("u" .. p.UserId, function(old)
			return add(if type(old) == "table" then old else {}, secs)
		end)
	end)
	if not ok or type(rec) ~= "table" then
		return -- try again next time: since[p] stays, so no time is lost
	end
	since[p] = now
	known[p] = rec
	local key = tostring(p.UserId)
	for _, e in ipairs({
		{ allBoard, rec.t },
		{ periodStore("GunshipTimeD", rec.d), rec.dt },
		{ periodStore("GunshipTimeW", rec.w), rec.wt },
	}) do
		if e[1] then
			pcall(function()
				e[1]:SetAsync(key, math.floor(e[2] / 60))
			end)
		end
	end
end

local function onJoin(p: Player)
	since[p] = os.clock()
	if store then
		local ok, rec = pcall(function()
			return store:GetAsync("u" .. p.UserId)
		end)
		if ok and type(rec) == "table" and not known[p] then
			known[p] = rec
		end
	end
end
Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onJoin, p)
end
Players.PlayerRemoving:Connect(function(p)
	flush(p)
	since[p], known[p] = nil, nil
end)
game:BindToClose(function()
	local left = 0
	for _, p in ipairs(Players:GetPlayers()) do
		left += 1
		task.spawn(function()
			flush(p)
			left -= 1
		end)
	end
	local t = os.clock()
	while left > 0 and os.clock() - t < 20 do
		task.wait(0.2)
	end
end)
task.spawn(function()
	while true do
		task.wait(SAVE_EVERY)
		for _, p in ipairs(Players:GetPlayers()) do
			task.spawn(flush, p)
		end
	end
end)

---------------------------------------------------------------- the board (hangar servers only)
local function role()
	while not Shared:GetAttribute("ServerRole") do
		task.wait(0.5)
	end
	return Shared:GetAttribute("ServerRole")
end
if role() == "Mission" then
	return
end
local nameCache = {}
-- this server's players right now (the board when the stores can't be read, e.g. Studio)
local function here(field: string)
	local list = {}
	local d, w = dayId(), weekId()
	for _, p in ipairs(Players:GetPlayers()) do
		local rec = table.clone(known[p] or {})
		if since[p] then
			add(rec, os.clock() - since[p])
		end
		local v = rec[field] or 0
		if (field == "dt" and rec.d ~= d) or (field == "wt" and rec.w ~= w) then
			v = 0
		end
		table.insert(list, { p.Name, math.floor(v / 60) })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	return list
end
local function fill(attr: string, ordered, field: string)
	local entries = {}
	local ok = ordered and not RunService:IsStudio() and pcall(function()
		local page = ordered:GetSortedAsync(false, 100):GetCurrentPage()
		local need = {}
		for _, e in ipairs(page) do
			local id = tonumber(e.key)
			if id and not nameCache[id] then
				table.insert(need, id)
			end
		end
		if #need > 0 then
			pcall(function()
				for _, info in ipairs(game:GetService("UserService"):GetUserInfosByUserIdsAsync(need)) do
					nameCache[info.Id] = info.Username
				end
			end)
		end
		for _, e in ipairs(page) do
			local id = tonumber(e.key)
			table.insert(entries, { (id and nameCache[id]) or "Player", e.value })
		end
	end)
	if not ok or #entries == 0 then
		entries = here(field)
	end
	Shared:SetAttribute(attr, HttpService:JSONEncode(entries))
end
local function refresh()
	task.spawn(fill, "LB_Time", allBoard, "t")
	task.spawn(fill, "LB_Time_D", periodStore("GunshipTimeD", dayId()), "dt")
	task.spawn(fill, "LB_Time_W", periodStore("GunshipTimeW", weekId()), "wt")
end
task.wait(5)
while true do
	refresh()
	task.wait(if RunService:IsStudio() then 20 else 120)
end
]==])

return table.concat(log, ", ")
