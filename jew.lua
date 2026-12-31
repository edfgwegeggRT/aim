--[[
	Full ESP + Aimbot + Triggerbot + Menu
	HP = Green | Shield = Blue
]]
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local LocalPlayer      = Players.LocalPlayer
local Camera           = workspace.CurrentCamera
local Mouse            = LocalPlayer:GetMouse()

local HoldingRMB = false
local Beam, Att0, Att1 = nil, nil, nil
local Running = true
local OUTLINE_COLOR = Color3.fromRGB(255, 70, 70)
local SKELETON_COLOR = Color3.fromRGB(255, 255, 255)

local Settings = {
	ESPEnabled = true,
	AimbotEnabled = true,
	TriggerbotEnabled = false,
	HumanizeLevel = 0.45,
	AimSmoothness = 0.55,
	TriggerDelay = 0.08,
	AimPriority = "Neck",
	ExcludeText = "",
	FOVRadius = 350,
}

local UIVisible = false
local SettingsFile = "aimbot_settings.json"
local PermanentExcludes = { ["beenbeams"] = true }
local ExcludedUsernames = {}

local SkeletonLines = {}
local Highlights = {}
local NameLabels = {}
local HealthBars = {}
local HealthTexts = {}

local function rebuildExcludes(text)
	ExcludedUsernames = {}
	for name in pairs(PermanentExcludes) do
		ExcludedUsernames[name] = true
	end
	if text and text ~= "" then
		for name in string.gmatch(text, "[^,]+") do
			name = string.lower(string.gsub(name, "%s+", ""))
			if name ~= "" then ExcludedUsernames[name] = true end
		end
	end
end

local function saveSettings()
	if writefile then pcall(function() writefile(SettingsFile, HttpService:JSONEncode(Settings)) end) end
end

local function loadSettings()
	if readfile and isfile and isfile(SettingsFile) then
		pcall(function()
			local data = HttpService:JSONDecode(readfile(SettingsFile))
			for k, v in pairs(data) do
				if Settings[k] ~= nil then Settings[k] = v end
			end
		end)
	end
	rebuildExcludes(Settings.ExcludeText)
end
loadSettings()

local function getHumanizeValues()
	return {
		reactionMin = 0.015 + Settings.HumanizeLevel * 0.25,
		reactionMax = 0.05 + Settings.HumanizeLevel * 0.45,
		offsetMin = 0.04 + Settings.HumanizeLevel * 0.45,
		offsetMax = 0.12 + Settings.HumanizeLevel * 1.4,
		inconsistency = 0.05 + Settings.HumanizeLevel * 0.55,
	}
end

local function getGuiParent()
	local ok, result = pcall(function()
		if gethui then return gethui() end
		return game:GetService("CoreGui")
	end)
	return (ok and result) or LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ESPGui_" .. math.random(1000,9999)
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Parent = getGuiParent()

local connections = {}

local function killswitch()
	Running = false
	for _, c in pairs(connections) do pcall(function() c:Disconnect() end) end
	if Beam then pcall(function() Beam:Destroy() Att0:Destroy() Att1:Destroy() end) end
	for _, hl in pairs(Highlights) do pcall(function() hl:Destroy() end) end
	if screenGui then screenGui:Destroy() end
	print("Killed")
end

-- Menu UI (same layout as before)
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.new(0, 280, 0, 560)
uiFrame.Position = UDim2.new(0.5, -140, 0.5, -280)
uiFrame.BackgroundColor3 = Color3.fromRGB(15,15,15)
uiFrame.Visible = false
uiFrame.Active = true
uiFrame.Draggable = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0,8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,0,0,30)
title.BackgroundTransparency = 1
title.Text = "Cheat Menu"
title.TextColor3 = Color3.new(1,1,1)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.Parent = uiFrame

local function createToggle(name, y, key)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9,0,0,28)
	btn.Position = UDim2.new(0.05,0,0,y)
	btn.BackgroundColor3 = Settings[key] and Color3.fromRGB(50,160,80) or Color3.fromRGB(60,60,60)
	btn.Text = name..": "..(Settings[key] and "ON" or "OFF")
	btn.TextColor3 = Color3.new(1,1,1)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 14
	btn.Parent = uiFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0,6)
	btn.MouseButton1Click:Connect(function()
		Settings[key] = not Settings[key]
		btn.BackgroundColor3 = Settings[key] and Color3.fromRGB(50,160,80) or Color3.fromRGB(60,60,60)
		btn.Text = name..": "..(Settings[key] and "ON" or "OFF")
		saveSettings()
	end)
end
createToggle("ESP", 40, "ESPEnabled")
createToggle("Aimbot", 75, "AimbotEnabled")
createToggle("Triggerbot", 110, "TriggerbotEnabled")

local priorityLabel = Instance.new("TextLabel")
priorityLabel.Size = UDim2.new(1,0,0,16)
priorityLabel.Position = UDim2.new(0,0,0,145)
priorityLabel.BackgroundTransparency = 1
priorityLabel.Text = "Aim Priority:"
priorityLabel.TextColor3 = Color3.fromRGB(200,200,200)
priorityLabel.Font = Enum.Font.Code
priorityLabel.TextSize = 12
priorityLabel.Parent = uiFrame

local priorityButtons = {}
local function createPriorityBtn(text, x)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0,60,0,22)
	btn.Position = UDim2.new(0,x,0,162)
	btn.BackgroundColor3 = Settings.AimPriority==text and Color3.fromRGB(50,160,80) or Color3.fromRGB(50,50,50)
	btn.Text = text
	btn.TextColor3 = Color3.new(1,1,1)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 12
	btn.Parent = uiFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0,4)
	btn.MouseButton1Click:Connect(function()
		Settings.AimPriority = text
		for _,b in pairs(priorityButtons) do b.BackgroundColor3 = Color3.fromRGB(50,50,50) end
		btn.BackgroundColor3 = Color3.fromRGB(50,160,80)
		saveSettings()
	end)
	table.insert(priorityButtons, btn)
end
createPriorityBtn("Head",15) createPriorityBtn("Neck",80) createPriorityBtn("Torso",145) createPriorityBtn("Legs",210)

local triggerDelayBox = Instance.new("TextBox")
triggerDelayBox.Size = UDim2.new(0.9,0,0,22)
triggerDelayBox.Position = UDim2.new(0.05,0,0,212)
triggerDelayBox.BackgroundColor3 = Color3.fromRGB(30,30,30)
triggerDelayBox.TextColor3 = Color3.new(1,1,1)
triggerDelayBox.Text = tostring(Settings.TriggerDelay)
triggerDelayBox.Font = Enum.Font.Code
triggerDelayBox.TextSize = 13
triggerDelayBox.Parent = uiFrame
Instance.new("UICorner", triggerDelayBox).CornerRadius = UDim.new(0,4)
triggerDelayBox.FocusLost:Connect(function()
	local n = tonumber(triggerDelayBox.Text)
	if n and n>0 then Settings.TriggerDelay=n saveSettings() else triggerDelayBox.Text=tostring(Settings.TriggerDelay) end
end)

local excludeBox = Instance.new("TextBox")
excludeBox.Size = UDim2.new(0.9,0,0,24)
excludeBox.Position = UDim2.new(0.05,0,0,257)
excludeBox.BackgroundColor3 = Color3.fromRGB(30,30,30)
excludeBox.TextColor3 = Color3.new(1,1,1)
excludeBox.PlaceholderText = "user1, user2"
excludeBox.Text = Settings.ExcludeText
excludeBox.Font = Enum.Font.Code
excludeBox.TextSize = 13
excludeBox.Parent = uiFrame
Instance.new("UICorner", excludeBox).CornerRadius = UDim.new(0,4)
excludeBox.FocusLost:Connect(function()
	Settings.ExcludeText = excludeBox.Text
	rebuildExcludes(Settings.ExcludeText)
	saveSettings()
end)

-- Sliders
local smoothLabel = Instance.new("TextLabel")
smoothLabel.Size = UDim2.new(1,0,0,16)
smoothLabel.Position = UDim2.new(0,0,0,290)
smoothLabel.BackgroundTransparency = 1
smoothLabel.TextColor3 = Color3.fromRGB(200,200,200)
smoothLabel.Font = Enum.Font.Code
smoothLabel.TextSize = 12
smoothLabel.Parent = uiFrame
local smoothBarBG = Instance.new("Frame")
smoothBarBG.Size = UDim2.new(0.9,0,0,16)
smoothBarBG.Position = UDim2.new(0.05,0,0,308)
smoothBarBG.BackgroundColor3 = Color3.fromRGB(35,35,35)
smoothBarBG.Parent = uiFrame
Instance.new("UICorner", smoothBarBG).CornerRadius = UDim.new(0,6)
local smoothFill = Instance.new("Frame")
smoothFill.BackgroundColor3 = Color3.fromRGB(80,140,220)
smoothFill.Parent = smoothBarBG
Instance.new("UICorner", smoothFill).CornerRadius = UDim.new(0,6)

local humanLabel = Instance.new("TextLabel")
humanLabel.Size = UDim2.new(1,0,0,16)
humanLabel.Position = UDim2.new(0,0,0,335)
humanLabel.BackgroundTransparency = 1
humanLabel.TextColor3 = Color3.fromRGB(200,200,200)
humanLabel.Font = Enum.Font.Code
humanLabel.TextSize = 12
humanLabel.Parent = uiFrame
local humanBarBG = Instance.new("Frame")
humanBarBG.Size = UDim2.new(0.9,0,0,16)
humanBarBG.Position = UDim2.new(0.05,0,0,353)
humanBarBG.BackgroundColor3 = Color3.fromRGB(35,35,35)
humanBarBG.Parent = uiFrame
Instance.new("UICorner", humanBarBG).CornerRadius = UDim.new(0,6)
local humanFill = Instance.new("Frame")
humanFill.BackgroundColor3 = Color3.fromRGB(70,190,110)
humanFill.Parent = humanBarBG
Instance.new("UICorner", humanFill).CornerRadius = UDim.new(0,6)

local fovLabel = Instance.new("TextLabel")
fovLabel.Size = UDim2.new(1,0,0,16)
fovLabel.Position = UDim2.new(0,0,0,380)
fovLabel.BackgroundTransparency = 1
fovLabel.TextColor3 = Color3.fromRGB(200,200,200)
fovLabel.Font = Enum.Font.Code
fovLabel.TextSize = 12
fovLabel.Parent = uiFrame
local fovBarBG = Instance.new("Frame")
fovBarBG.Size = UDim2.new(0.9,0,0,16)
fovBarBG.Position = UDim2.new(0.05,0,0,398)
fovBarBG.BackgroundColor3 = Color3.fromRGB(35,35,35)
fovBarBG.Parent = uiFrame
Instance.new("UICorner", fovBarBG).CornerRadius = UDim.new(0,6)
local fovFill = Instance.new("Frame")
fovFill.BackgroundColor3 = Color3.fromRGB(220,140,80)
fovFill.Parent = fovBarBG
Instance.new("UICorner", fovFill).CornerRadius = UDim.new(0,6)

local killBtn = Instance.new("TextButton")
killBtn.Size = UDim2.new(0.9,0,0,28)
killBtn.Position = UDim2.new(0.05,0,0,430)
killBtn.BackgroundColor3 = Color3.fromRGB(180,40,40)
killBtn.Text = "KILL SWITCH (End)"
killBtn.TextColor3 = Color3.new(1,1,1)
killBtn.Font = Enum.Font.GothamBold
killBtn.TextSize = 13
killBtn.Parent = uiFrame
Instance.new("UICorner", killBtn).CornerRadius = UDim.new(0,6)
killBtn.MouseButton1Click:Connect(killswitch)

local function updateUI()
	smoothLabel.Text = string.format("Aim Smoothness: %d%%", math.floor(Settings.AimSmoothness*100))
	smoothFill.Size = UDim2.new(Settings.AimSmoothness,0,1,0)
	humanLabel.Text = string.format("Humanize: %d%%", math.floor(Settings.HumanizeLevel*100))
	humanFill.Size = UDim2.new(Settings.HumanizeLevel,0,1,0)
	fovLabel.Text = string.format("FOV: %d", math.floor(Settings.FOVRadius or 350))
	fovFill.Size = UDim2.new(math.clamp((Settings.FOVRadius or 350)/800,0,1),0,1,0)
end
updateUI()

local dragging = {smooth=false, human=false, fov=false}
smoothBarBG.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging.smooth=true end end)
humanBarBG.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging.human=true end end)
fovBarBG.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging.fov=true end end)
UserInputService.InputEnded:Connect(function(i)
	if i.UserInputType==Enum.UserInputType.MouseButton1 then
		dragging.smooth=false dragging.human=false dragging.fov=false
		saveSettings()
	end
end)

table.insert(connections, RunService.RenderStepped:Connect(function()
	if not Running or not UIVisible then return end
	local mx = Mouse.X
	if dragging.smooth then
		local p,s = smoothBarBG.AbsolutePosition.X, smoothBarBG.AbsoluteSize.X
		if s>0 then Settings.AimSmoothness = math.clamp((mx-p)/s,0,1) updateUI() end
	end
	if dragging.human then
		local p,s = humanBarBG.AbsolutePosition.X, humanBarBG.AbsoluteSize.X
		if s>0 then Settings.HumanizeLevel = math.clamp((mx-p)/s,0,1) updateUI() end
	end
	if dragging.fov then
		local p,s = fovBarBG.AbsolutePosition.X, fovBarBG.AbsoluteSize.X
		if s>0 then Settings.FOVRadius = math.clamp(math.clamp((mx-p)/s,0,1)*800,50,800) updateUI() end
	end
end))

table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.RightShift then
		UIVisible = not UIVisible
		uiFrame.Visible = UIVisible
	elseif input.KeyCode == Enum.KeyCode.End then
		killswitch()
	end
end))

-- ===================== ESP HELPERS =====================
local function getShield(char)
	return char:GetAttribute("Shield") or 0
end

local function createLine()
	local l = Instance.new("Frame")
	l.BorderSizePixel = 0
	l.BackgroundColor3 = SKELETON_COLOR
	l.AnchorPoint = Vector2.new(0.5,0.5)
	l.Visible = false
	l.ZIndex = 10
	l.Parent = screenGui
	return l
end

local function createNameLabel()
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.TextColor3 = Color3.new(1,1,1)
	n.Font = Enum.Font.Code
	n.TextSize = 14
	n.TextStrokeTransparency = 0.1
	n.TextStrokeColor3 = Color3.new(0,0,0)
	n.Visible = false
	n.ZIndex = 15
	n.Parent = screenGui
	return n
end

local function createHealthBar()
	local o = Instance.new("Frame")
	o.BackgroundColor3 = Color3.new(0,0,0)
	o.ZIndex = 12
	o.Visible = false
	o.Parent = screenGui
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(0,255,0)
	f.Parent = o
	return {Outline=o, Fill=f}
end

local function createHealthText()
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Code
	t.TextSize = 13
	t.TextStrokeTransparency = 0.2
	t.TextStrokeColor3 = Color3.new(0,0,0)
	t.RichText = true
	t.Visible = false
	t.ZIndex = 15
	t.Parent = screenGui
	return t
end

local function updateHealth(key, char, headScreen)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local hp, maxHp = hum.Health, hum.MaxHealth
	local shield = getShield(char)
	local percent = math.clamp(hp / maxHp, 0, 1)

	if not HealthBars[key] then HealthBars[key] = createHealthBar() end
	if not HealthTexts[key] then HealthTexts[key] = createHealthText() end

	local bar, text = HealthBars[key], HealthTexts[key]
	local barX, barY = headScreen.X - 35, headScreen.Y - 5

	bar.Outline.Position = UDim2.new(0, barX, 0, barY)
	bar.Outline.Size = UDim2.new(0, 5, 0, 45)
	bar.Outline.Visible = true
	bar.Fill.Size = UDim2.new(1, 0, percent, 0)
	bar.Fill.Position = UDim2.new(0, 0, 1-percent, 0)
	bar.Fill.BackgroundColor3 = Color3.fromRGB(255*(1-percent), 255*percent, 0)

	text.Text = string.format('<font color="#00FF00">%d/%d HP</font>  <font color="#4A90E2">%d/100 SH</font>',
		math.floor(hp), math.floor(maxHp), math.floor(shield))
	text.Position = UDim2.new(0, barX - 95, 0, barY + 12)
	text.Visible = true
end

local function hideHealth(key)
	if HealthBars[key] then HealthBars[key].Outline.Visible = false end
	if HealthTexts[key] then HealthTexts[key].Visible = false end
end

local function ensureHighlight(key, char)
	if not Highlights[key] then
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 0.7
		hl.OutlineTransparency = 0
		hl.OutlineColor = OUTLINE_COLOR
		hl.FillColor = OUTLINE_COLOR
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char
		Highlights[key] = hl
	end
	Highlights[key].Adornee = char
	Highlights[key].Enabled = true
end

local function hideHighlight(key)
	if Highlights[key] then Highlights[key].Enabled = false end
end

-- Skeleton
local SkeletonConnections = {
	{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
	{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
	{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
	{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
	{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"}
}

local function getBonePositions(char)
	if not char then return nil end
	local b = {
		Head = char:FindFirstChild("Head"),
		UpperTorso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"),
		LowerTorso = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso"),
		LeftUpperArm = char:FindFirstChild("LeftUpperArm") or char:FindFirstChild("Left Arm"),
		LeftLowerArm = char:FindFirstChild("LeftLowerArm") or char:FindFirstChild("Left Arm"),
		LeftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
		RightUpperArm = char:FindFirstChild("RightUpperArm") or char:FindFirstChild("Right Arm"),
		RightLowerArm = char:FindFirstChild("RightLowerArm") or char:FindFirstChild("Right Arm"),
		RightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
		LeftUpperLeg = char:FindFirstChild("LeftUpperLeg") or char:FindFirstChild("Left Leg"),
		LeftLowerLeg = char:FindFirstChild("LeftLowerLeg") or char:FindFirstChild("Left Leg"),
		LeftFoot = char:FindFirstChild("LeftFoot") or char:FindFirstChild("Left Leg"),
		RightUpperLeg = char:FindFirstChild("RightUpperLeg") or char:FindFirstChild("Right Leg"),
		RightLowerLeg = char:FindFirstChild("RightLowerLeg") or char:FindFirstChild("Right Leg"),
		RightFoot = char:FindFirstChild("RightFoot") or char:FindFirstChild("Right Leg"),
	}
	return (b.Head and b.UpperTorso) and b or nil
end

local function initSkeleton(key)
	if SkeletonLines[key] then return end
	SkeletonLines[key] = {}
	for i = 1, #SkeletonConnections do
		SkeletonLines[key][i] = createLine()
	end
end

local function updateLine(line, from, to)
	local d = to - from
	local dist = d.Magnitude
	if dist < 1 or dist > 400 then line.Visible = false return end
	local mid = (from + to) / 2
	line.Position = UDim2.new(0, mid.X, 0, mid.Y)
	line.Size = UDim2.new(0, math.clamp(dist,1,400), 0, 2)
	line.Rotation = math.deg(math.atan2(d.Y, d.X))
	line.Visible = true
end

local function updateSkeleton(key, char)
	local lines = SkeletonLines[key]
	if not lines then return end
	local bones = getBonePositions(char)
	if not bones then
		for _, l in pairs(lines) do l.Visible = false end
		return
	end
	local vs = Camera.ViewportSize
	for i, conn in ipairs(SkeletonConnections) do
		local line = lines[i]
		local p1, p2 = bones[conn[1]], bones[conn[2]]
		if p1 and p2 then
			local s1, v1 = Camera:WorldToViewportPoint(p1.Position)
			local s2, v2 = Camera:WorldToViewportPoint(p2.Position)
			if v1 and v2 and s1.Z>0 and s2.Z>0 and
			   s1.X>-50 and s1.X<vs.X+50 and s1.Y>-50 and s1.Y<vs.Y+50 and
			   s2.X>-50 and s2.X<vs.X+50 and s2.Y>-50 and s2.Y<vs.Y+50 then
				updateLine(line, Vector2.new(s1.X,s1.Y), Vector2.new(s2.X,s2.Y))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

-- FOV Circle
local FOVCircle = Instance.new("Frame")
FOVCircle.BackgroundTransparency = 1
FOVCircle.ZIndex = 5
FOVCircle.Parent = screenGui
Instance.new("UICorner", FOVCircle).CornerRadius = UDim.new(1,0)
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = OUTLINE_COLOR
fovStroke.Thickness = 2
fovStroke.Transparency = 0.4
fovStroke.Parent = FOVCircle

-- Aim helpers
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Blacklist

local function hasClearLOS(from, to, ignore)
	local r = workspace:Raycast(from, to-from, rayParams)
	if not r then return true end
	return ignore and r.Instance:IsDescendantOf(ignore)
end

local function getAimPosition(char, head)
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if Settings.AimPriority == "Head" then return head.Position
	elseif Settings.AimPriority == "Neck" then return head.Position - Vector3.new(0, head.Size.Y*0.5, 0)
	elseif Settings.AimPriority == "Torso" then return (torso or root or head).Position
	else return head.Position end
end

local lastAimTime, currentOffset, nextReaction = 0, Vector3.new(), 0
local function getHumanizedAim(base)
	local h = getHumanizeValues()
	local now = tick()
	if now - lastAimTime > nextReaction then
		local mag = math.random()*(h.offsetMax-h.offsetMin)+h.offsetMin
		currentOffset = Vector3.new((math.random()-0.5)*mag, (math.random()-0.5)*mag*0.35, (math.random()-0.5)*mag)
		nextReaction = math.random()*(h.reactionMax-h.reactionMin)+h.reactionMin
		lastAimTime = now
	end
	return base + (math.random() < h.inconsistency and currentOffset*1.6 or currentOffset)
end

local lastTrigger = 0
local function fireTrigger()
	if tick() - lastTrigger < Settings.TriggerDelay then return end
	lastTrigger = tick()
	pcall(function()
		if mouse1press then mouse1press() task.wait(0.015) mouse1release()
		else Mouse.Button1Down:Fire() task.wait(0.015) Mouse.Button1Up:Fire() end
	end)
end

-- Main loop
table.insert(connections, RunService.RenderStepped:Connect(function()
	if not Running then return end
	pcall(function()
		local vs = Camera.ViewportSize
		local center = Vector2.new(vs.X/2, vs.Y/2)
		local mousePos = Vector2.new(Mouse.X, Mouse.Y)
		local camPos = Camera.CFrame.Position
		if LocalPlayer.Character then rayParams.FilterDescendantsInstances = {LocalPlayer.Character} end

		local radius = Settings.FOVRadius or 350
		FOVCircle.Visible = Settings.ESPEnabled
		if Settings.ESPEnabled then
			FOVCircle.Size = UDim2.new(0, radius*2, 0, radius*2)
			FOVCircle.Position = UDim2.new(0, center.X-radius, 0, center.Y-radius)
		end

		local closestPos, closestDist = nil, radius
		local triggerTarget = false

		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LocalPlayer or not plr.Character then continue end
			local char = plr.Character
			local key = plr
			local lname = string.lower(plr.Name)
			if ExcludedUsernames[lname] then
				hideHighlight(key) hideHealth(key)
				if SkeletonLines[key] then for _,l in pairs(SkeletonLines[key]) do l.Visible=false end end
				if NameLabels[key] then NameLabels[key].Visible=false end
				continue
			end

			local hum = char:FindFirstChildOfClass("Humanoid")
			local head = char:FindFirstChild("Head")
			if not hum or not head or hum.Health <= 0 then
				hideHighlight(key) hideHealth(key)
				if NameLabels[key] then NameLabels[key].Visible=false end
				continue
			end

			local screen, onScreen = Camera:WorldToViewportPoint(head.Position)
			if not onScreen or screen.Z <= 0 then
				hideHighlight(key) hideHealth(key)
				if NameLabels[key] then NameLabels[key].Visible=false end
				continue
			end

			local aimPos = getAimPosition(char, head)
			if hasClearLOS(camPos, aimPos, char) then
				local dist = (Vector2.new(screen.X, screen.Y) - mousePos).Magnitude
				if dist < closestDist then
					closestDist = dist
					closestPos = aimPos
				end
				if dist < 40 then triggerTarget = true end
			end

			if Settings.ESPEnabled then
				ensureHighlight(key, char)
				initSkeleton(key)
				updateSkeleton(key, char)
				updateHealth(key, char, screen)
				if not NameLabels[key] then NameLabels[key] = createNameLabel() end
				NameLabels[key].Text = plr.DisplayName or plr.Name
				NameLabels[key].Position = UDim2.new(0, screen.X, 0, screen.Y-25)
				NameLabels[key].Visible = true
			else
				hideHighlight(key)
				hideHealth(key)
				if SkeletonLines[key] then for _,l in pairs(SkeletonLines[key]) do l.Visible=false end end
				if NameLabels[key] then NameLabels[key].Visible=false end
			end
		end

		-- Aimbot
		if Settings.AimbotEnabled and HoldingRMB and closestPos then
			local aim = getHumanizedAim(closestPos)
			local targetCF = CFrame.new(Camera.CFrame.Position, aim)
			Camera.CFrame = Camera.CFrame:Lerp(targetCF, math.clamp(1 - Settings.AimSmoothness*0.85, 0.08, 1))
			if not Beam then
				Beam = Instance.new("Beam")
				Att0 = Instance.new("Attachment", workspace.Terrain)
				Att1 = Instance.new("Attachment", workspace.Terrain)
				Beam.Attachment0 = Att0
				Beam.Attachment1 = Att1
				Beam.Color = ColorSequence.new(OUTLINE_COLOR)
				Beam.Width0 = 0.15
				Beam.Width1 = 0.15
				Beam.FaceCamera = true
				Beam.Transparency = NumberSequence.new(0.4)
				Beam.Parent = workspace.Terrain
			end
			Att0.WorldPosition = Camera.CFrame.Position
			Att1.WorldPosition = aim
		elseif Beam then
			Beam:Destroy() Att0:Destroy() Att1:Destroy()
			Beam, Att0, Att1 = nil, nil, nil
		end

		if Settings.TriggerbotEnabled and triggerTarget then
			fireTrigger()
		end
	end)
end))

table.insert(connections, UserInputService.InputBegan:Connect(function(i,gp)
	if gp then return end
	if i.UserInputType == Enum.UserInputType.MouseButton2 then HoldingRMB = true end
end))
table.insert(connections, UserInputService.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton2 then HoldingRMB = false end
end))

print("Full ESP Loaded | Green HP | Blue Shield")
print("Right Shift = Menu | End = Kill")
