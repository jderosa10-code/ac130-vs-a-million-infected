-- 0.19.46 (whole release, run in each place). Run in a place (execute_luau, Edit). Idempotent.
-- PLAY / SKIP TUTORIAL choice: when the tutorial starts, a card asks first: PLAY TUTORIAL (recommended, ~3 min)
-- or SKIP TUTORIAL (straight to the hangar, counts as done, logged as TutorialSkipped with detail "Started").
-- The tutorial world holds (no radio, no zombies) until they pick, up to 25 s; then it plays by itself.
-- The small SKIP TUTORIAL button on the top bar (0.19.42) stays for later.
--   StarterGui.TutorialChoiceUI (new real ScreenGui: Dim + Panel, buttons cloned from CrateUI so they look the same)
--   StarterPlayerScripts.TutorialChoice (new LocalScript: shows it on Convoy TutChoice, fits it to the screen)
--   Mission: holds on TutChoice at the start of runTutorial; Action "TutorialPlay".
local SES = game:GetService("ScriptEditorService")
local SSS = game:GetService("ServerScriptService")
local SG = game:GetService("StarterGui")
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
	end
	if s.Source ~= source then
		SES:UpdateSourceAsync(s, function()
			return source
		end)
		table.insert(log, name .. " written")
	else
		table.insert(log, name .. " ok")
	end
	return s
end

-- (1) the GUI (real instances in StarterGui; rebuilt each run so every place gets the same one)
do
	local crate = SG:FindFirstChild("CrateUI")
	assert(crate and crate:FindFirstChild("Panel"), "CrateUI missing (its buttons are the template)")
	local cp = crate.Panel
	local old = SG:FindFirstChild("TutorialChoiceUI")
	if old then
		old:Destroy()
	end
	local OSWALD = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	local CREAM = Color3.new(0.92549, 0.909804, 0.839216)
	local YELLOW = Color3.new(0.960784, 0.772549, 0.0941176)
	local INK = Color3.new(0.0862745, 0.0862745, 0.0627451)
	local function text(parent, name, t, size, color, pos, sz, xa)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.FontFace = OSWALD
		l.Text = t
		l.TextSize = size
		l.TextColor3 = color
		l.Position = pos
		l.Size = sz
		l.TextXAlignment = xa or Enum.TextXAlignment.Center
		l.TextWrapped = true
		l.ZIndex = 3
		l.Parent = parent
		return l
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialChoiceUI"
	gui.DisplayOrder = 12 -- over the HUD (GunshipUI 5) and the crate (9)
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Active = true -- (clicks on the dim don't reach the gun)
	dim.Parent = gui

	local W, H = 820, 420
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(W, H)
	panel.BackgroundColor3 = cp.BackgroundColor3
	panel.BackgroundTransparency = cp.BackgroundTransparency
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.Parent = gui
	cp.Hazard:Clone().Parent = panel
	cp.Edge:Clone().Parent = panel
	local fit = Instance.new("UIScale")
	fit.Name = "FitScale" -- TutorialChoice sets it to fit the screen (phone, tablet, PC, console)
	fit.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 76)
	header.BackgroundColor3 = cp.Header.BackgroundColor3
	header.BorderSizePixel = 0
	header.Parent = panel
	cp.Header.Line:Clone().Parent = header
	text(header, "Title", "WELCOME, GUNNER", 42, CREAM, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 48))
	text(header, "Sub", "F I R S T   M I S S I O N", 16, YELLOW, UDim2.fromOffset(0, 48), UDim2.new(1, 0, 0, 22))

	text(panel, "Body", "Garmin teaches you to fire, upgrade your guns, repair the bunker\nand drop a nuke. About 3 minutes.", 26, CREAM, UDim2.fromOffset(40, 94), UDim2.new(1, -80, 0, 80))

	local function button(src, name, x, label, labelColor, sub, subColor)
		local b = src:Clone()
		b.Name = name
		b.Position = UDim2.fromOffset(x, 196)
		b.Size = UDim2.fromOffset(372, 120)
		local l = b:FindFirstChild("Label")
		l.Text = label
		l.TextSize = 40
		l.TextColor3 = labelColor
		l.Position = UDim2.fromOffset(0, 14)
		l.Size = UDim2.new(1, 0, 0, 56)
		text(b, "Sub", sub, 18, subColor, UDim2.fromOffset(0, 72), UDim2.new(1, 0, 0, 26))
		b.Parent = panel
		return b
	end
	button(cp.Spin, "Play", 30, "PLAY TUTORIAL", INK, "RECOMMENDED  -  3 MIN", INK)
	button(cp.Buy5, "Skip", W - 30 - 372, "SKIP TUTORIAL", YELLOW, "STRAIGHT TO THE HANGAR", CREAM)
	panel.Play.NextSelectionRight = panel.Skip
	panel.Skip.NextSelectionLeft = panel.Play

	text(panel, "Timer", "", 22, cp.Odds.TextColor3, UDim2.fromOffset(0, H - 76), UDim2.new(1, 0, 0, 30))
	text(panel, "Later", "YOU CAN STILL SKIP LATER: SKIP TUTORIAL AT THE TOP OF THE SCREEN", 19, cp.Odds.TextColor3, UDim2.fromOffset(0, H - 44), UDim2.new(1, 0, 0, 26))

	gui.Parent = SG
	table.insert(log, "TutorialChoiceUI built")
end

-- (2) the client
ensureScript(game.StarterPlayer.StarterPlayerScripts, "LocalScript", "TutorialChoice", [==[
-- TutorialChoice (0.19.46): the PLAY / SKIP TUTORIAL card (StarterGui.TutorialChoiceUI) when the tutorial starts.
-- Mission sets Convoy TutChoice while it waits for the pick (up to 25 s, then the tutorial plays by itself).
-- PLAY -> Action "TutorialPlay"; SKIP -> Action "SkipTutorial" (same as the top-bar button: counts as done,
-- sends you to the hangar). The panel is fitted to the screen like the crate (phones, tablets, PC, console).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Convoy")
local Action = Shared:WaitForChild("Remotes"):WaitForChild("Action")
local gui = player:WaitForChild("PlayerGui"):WaitForChild("TutorialChoiceUI", 60)
if not gui then
	return
end
local panel = gui:WaitForChild("Panel")
local fit = panel:WaitForChild("FitScale")
local play, skip, timer = panel:WaitForChild("Play"), panel:WaitForChild("Skip"), panel:WaitForChild("Timer")
local WAIT = 25 -- (Mission holds this long)

local function fitPanel(pop: boolean)
	local vp = workspace.CurrentCamera.ViewportSize
	local ok, r = pcall(function()
		return GuiService.TopbarInset
	end)
	local gap = if ok and r then r.Max.Y else 0 -- kept below Roblox's top bar
	panel.Position = UDim2.new(0.5, 0, 0.5, gap / 2)
	local k = math.min(vp.X / (panel.Size.X.Offset + 60), (vp.Y - gap - 16) / (panel.Size.Y.Offset + 40), 1.25)
	if pop then
		fit.Scale = k * 0.85
		TweenService:Create(fit, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = k }):Play()
	else
		fit.Scale = k
	end
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	if gui.Enabled then
		fitPanel(false)
	end
end)

local shownAt, picked = 0, false
local function show()
	local on = Shared:GetAttribute("TutChoice") == true and Shared:GetAttribute("Tutorial") == true
	if on == gui.Enabled then
		return
	end
	gui.Enabled = on
	if on then
		picked = false
		shownAt = os.clock()
		fitPanel(true)
		if UIS.GamepadEnabled then
			GuiService.SelectedObject = play
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end
Shared:GetAttributeChangedSignal("TutChoice"):Connect(show)
Shared:GetAttributeChangedSignal("Tutorial"):Connect(show)
show()

task.spawn(function()
	while true do
		if gui.Enabled then
			local ends = Shared:GetAttribute("TutChoiceEnd") -- (Mission's clock, so the number matches when it starts)
			local left = math.max(0, math.ceil(if ends then ends - workspace:GetServerTimeNow() else WAIT - (os.clock() - shownAt)))
			timer.Text = if picked then "" else "THE TUTORIAL STARTS BY ITSELF IN " .. left
		end
		task.wait(0.25)
	end
end)

local function pressy(b: GuiButton)
	local sc = b:FindFirstChild("Press")
	if not sc then
		return
	end
	b.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.1), { Scale = 1.05 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.1), { Scale = 1 }):Play() end)
	b.MouseButton1Down:Connect(function() TweenService:Create(sc, TweenInfo.new(0.06), { Scale = 0.94 }):Play() end)
	b.MouseButton1Up:Connect(function() TweenService:Create(sc, TweenInfo.new(0.1), { Scale = 1.05 }):Play() end)
end
pressy(play)
pressy(skip)
local function pick(kind: string, b: GuiButton)
	if picked or not gui.Enabled then
		return
	end
	picked = true
	local l = b:FindFirstChild("Label")
	if l and kind == "SkipTutorial" then
		l.Text = "SKIPPING..."
	end
	Action:FireServer(kind)
	if kind == "TutorialPlay" then
		gui.Enabled = false -- (the server clears TutChoice right after)
	end
end
play.Activated:Connect(function()
	pick("TutorialPlay", play)
end)
skip.Activated:Connect(function()
	pick("SkipTutorial", skip)
end)
]==])

-- (3) Mission: hold at the start of the tutorial until they pick
patch(SSS.ConvoyServer.Mission, {
	{
		"local tutQuit = false -- Settings > LEAVE TUTORIAL: wrap the tutorial up now\n",
		"local tutQuit = false -- Settings > LEAVE TUTORIAL: wrap the tutorial up now\nlocal tutChose = false -- (0.19.46) PLAY TUTORIAL picked on the choice card (TutorialChoice)\n",
	},
	{
		"\t\t-- 1) cold open: you are already on station\n\t\tif not hold(1.5) then return false end\n",
		"\t\t-- (0.19.46) PLAY / SKIP card first (StarterGui.TutorialChoiceUI): the world holds until they pick, 25 s at most,\n\t\t-- then it plays. SKIP sends Action \"SkipTutorial\" (tutQuit = \"skip\", so here() ends the tutorial).\n\t\ttutChose = false\n\t\tsetAttr(\"TutChoiceEnd\", workspace:GetServerTimeNow() + 25) -- (the card's countdown)\n\t\tsetAttr(\"TutChoice\", true)\n\t\thold(25, function()\n\t\t\treturn tutChose\n\t\tend)\n\t\tsetAttr(\"TutChoice\", false)\n\t\t-- 1) cold open: you are already on station\n\t\tif not hold(1.5) then return false end\n",
	},
	{
		"\telseif kind == \"LeaveTutorial\" or kind == \"SkipTutorial\" then\n",
		"\telseif kind == \"TutorialPlay\" then\n\t\tif Shared:GetAttribute(\"Tutorial\") and running and player == pilot then\n\t\t\ttutChose = true -- (0.19.46) PLAY TUTORIAL on the choice card\n\t\tend\n\telseif kind == \"LeaveTutorial\" or kind == \"SkipTutorial\" then\n",
	},
})

game.ReplicatedStorage.Convoy:SetAttribute("GameVersion", "0.19.46")
return table.concat(log, ", ")
