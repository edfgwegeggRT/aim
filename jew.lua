--[[
	Full ESP + Hard Lock Aimbot + Triggerbot + Noclip + Speed + Menu
	HP = Green | Shield = Blue
	Everything toggable | Custom keybinds
]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local LocalPlayer      = Players.LocalPlayer
local Camera           = workspace.CurrentCamera
local Mouse            = LocalPlayer:GetMouse()

local Running = true
local HoldingAimBind = false
local OUTLINE_COLOR = Color3.fromRGB(255, 70, 70)
local SKELETON_COLOR = Color3.fromRGB(255, 255, 255)

local Settings = {
	ESPEnabled = true,
	AimbotEnabled = true,
	TriggerbotEnabled = false,
	NoclipEnabled = false,
	SpeedEnabled = false,
	HardLock = true,          -- true = instant lock, false = smooth
	HumanizeLevel = 0.2,
	AimSmoothness = 0.35,
	TriggerDelay = 0.06,
	AimPriority = "Head",
	ExcludeText = "",
	FOVRadius = 500,
	ShowFOV = true,          -- FOV circle on screen
	WalkSpeed = 50,           -- when SpeedEnabled
	-- Keybinds (Enum.KeyCode name as string)
	AimBind = "MouseButton1", -- left click aim hold (or E, Q, etc.)
	TriggerBind = "Q",        -- hold to triggerbot (or leave empty to use FOV auto)
	MenuBind = "RightShift",
	KillBind = "End",
	NoclipBind = "V",
	SpeedBind = "F",
}

local UIVisible = false
local SettingsFile = "full_cheat_settings.json"
local PermanentExcludes = { ["beenbeams"] = true }
local ExcludedUsernames = {}
local SkeletonLines = {}
local Highlights = {}
local NameLabels = {}
local HealthBars = {}
local HealthTexts = {}
local Beam, Att0, Att1 = nil, nil, nil
local originalWalkSpeed = 16
local noclipConn = nil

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
	if writefile then
		pcall(function()
			writefile(SettingsFile, HttpService:JSONEncode(Settings))
		end)
	end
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

local function keyFromName(name)
	if not name or name == "" then return nil end
	local ok, key = pcall(function()
		return Enum.KeyCode[name]
	end)
	return ok and key or nil
end

-- Accept keyboard KeyCodes AND mouse buttons
local function isValidBind(name)
	if not name or name == "" then return true end -- empty ok for optional binds
	local n = string.gsub(name, "%s+", "")
	local lower = string.lower(n)
	if lower == "mousebutton1" or lower == "leftclick" or n == "MouseButton1" then return true end
	if lower == "mousebutton2" or lower == "rightclick" or n == "MouseButton2" then return true end
	if lower == "mousebutton3" or lower == "middleclick" or n == "MouseButton3" then return true end
	return keyFromName(n) ~= nil
end

local function normalizeBind(name)
	if not name then return "" end
	local n = string.gsub(name, "%s+", "")
	local lower = string.lower(n)
	if lower == "mousebutton1" or lower == "leftclick" then return "MouseButton1" end
	if lower == "mousebutton2" or lower == "rightclick" then return "MouseButton2" end
	if lower == "mousebutton3" or lower == "middleclick" then return "MouseButton3" end
	return n
end

local function getGuiParent()
	local ok, result = pcall(function()
		if gethui then return gethui() end
		return game:GetService("CoreGui")
	end)
	return (ok and result) or LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FullCheat_" .. math.random(1000, 9999)
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Parent = getGuiParent()

local connections = {}
local function disconnectAll()
	for _, c in pairs(connections) do
		pcall(function() c:Disconnect() end)
	end
	connections = {}
end

local function killswitch()
	Running = false
	disconnectAll()
	if noclipConn then pcall(function() noclipConn:Disconnect() end) noclipConn = nil end
	if Beam then pcall(function() Beam:Destroy() Att0:Destroy() Att1:Destroy() end) end
	for _, hl in pairs(Highlights) do pcall(function() hl:Destroy() end) end
	-- restore speed
	pcall(function()
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = originalWalkSpeed end
	end)
	if screenGui then screenGui:Destroy() end
	print("[FullCheat] Killed")
end

-- ===================== NOCLIP =====================
local function setNoclip(on)
	Settings.NoclipEnabled = on
	if noclipConn then
		pcall(function() noclipConn:Disconnect() end)
		noclipConn = nil
	end
	if on then
		noclipConn = RunService.Stepped:Connect(function()
			if not Running or not Settings.NoclipEnabled then return end
			local char = LocalPlayer.Character
			if not char then return end
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end)
	else
		-- re-enable collision on next character parts
		local char = LocalPlayer.Character
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					-- leave as engine default; simple restore
					pcall(function() part.CanCollide = true end)
				end
			end
		end
	end
	saveSettings()
end

-- ===================== SPEED =====================
local function setSpeed(on)
	Settings.SpeedEnabled = on
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		if on then
			originalWalkSpeed = hum.WalkSpeed > 0 and hum.WalkSpeed or 16
			hum.WalkSpeed = Settings.WalkSpeed
		else
			hum.WalkSpeed = originalWalkSpeed
		end
	end
	saveSettings()
end

-- keep speed applied if character respawns
table.insert(connections, LocalPlayer.CharacterAdded:Connect(function(char)
	task.wait(0.3)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and Settings.SpeedEnabled then
		originalWalkSpeed = 16
		hum.WalkSpeed = Settings.WalkSpeed
	end
	if Settings.NoclipEnabled then
		setNoclip(true)
	end
end))

-- ===================== MENU UI =====================
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.new(0, 300, 0, 620)
uiFrame.Position = UDim2.new(0.5, -150, 0.5, -310)
uiFrame.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
uiFrame.Visible = false
uiFrame.Active = true
uiFrame.Draggable = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 28)
title.BackgroundTransparency = 1
title.Text = "Full Cheat Menu"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.Parent = uiFrame

local yCursor = 32
local function nextY(h)
	local y = yCursor
	yCursor = yCursor + (h or 30)
	return y
end

local function createToggle(name, key, getExtra, setExtra)
	local y = nextY(30)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9, 0, 0, 26)
	btn.Position = UDim2.new(0.05, 0, 0, y)
	btn.BackgroundColor3 = Settings[key] and Color3.fromRGB(45, 150, 75) or Color3.fromRGB(50, 50, 55)
	btn.Text = name .. ": " .. (Settings[key] and "ON" or "OFF")
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 13
	btn.Parent = uiFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
	btn.MouseButton1Click:Connect(function()
		Settings[key] = not Settings[key]
		btn.BackgroundColor3 = Settings[key] and Color3.fromRGB(45, 150, 75) or Color3.fromRGB(50, 50, 55)
		btn.Text = name .. ": " .. (Settings[key] and "ON" or "OFF")
		if setExtra then setExtra(Settings[key]) end
		saveSettings()
	end)
	return btn
end

createToggle("ESP", "ESPEnabled")
createToggle("Show FOV Circle", "ShowFOV")
createToggle("Aimbot (Hard Lock)", "AimbotEnabled")
createToggle("Hard Lock Mode", "HardLock")
createToggle("Triggerbot", "TriggerbotEnabled")
createToggle("Noclip", "NoclipEnabled", nil, function(on) setNoclip(on) end)
createToggle("Speed", "SpeedEnabled", nil, function(on) setSpeed(on) end)

-- Aim priority
local pLabel = Instance.new("TextLabel")
pLabel.Size = UDim2.new(1, 0, 0, 16)
pLabel.Position = UDim2.new(0, 0, 0, nextY(18))
pLabel.BackgroundTransparency = 1
pLabel.Text = "Aim Priority:"
pLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
pLabel.Font = Enum.Font.Code
pLabel.TextSize = 12
pLabel.Parent = uiFrame

local priorityButtons = {}
local function createPriorityBtn(text, x)
	local y = yCursor
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 62, 0, 22)
	btn.Position = UDim2.new(0, x, 0, y)
	btn.BackgroundColor3 = Settings.AimPriority == text and Color3.fromRGB(45, 150, 75) or Color3.fromRGB(40, 40, 45)
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 12
	btn.Parent = uiFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)
	btn.MouseButton1Click:Connect(function()
		Settings.AimPriority = text
		for _, b in pairs(priorityButtons) do b.BackgroundColor3 = Color3.fromRGB(40, 40, 45) end
		btn.BackgroundColor3 = Color3.fromRGB(45, 150, 75)
		saveSettings()
	end)
	table.insert(priorityButtons, btn)
end
createPriorityBtn("Head", 15)
createPriorityBtn("Neck", 82)
createPriorityBtn("Torso", 149)
createPriorityBtn("Legs", 216)
nextY(26)

-- Keybind boxes
local function createBindBox(label, settingKey)
	local y = nextY(22)
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.new(0.4, 0, 0, 20)
	lab.Position = UDim2.new(0.05, 0, 0, y)
	lab.BackgroundTransparency = 1
	lab.Text = label
	lab.TextColor3 = Color3.fromRGB(180, 180, 180)
	lab.Font = Enum.Font.Code
	lab.TextSize = 12
	lab.TextXAlignment = Enum.TextXAlignment.Left
	lab.Parent = uiFrame

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.45, 0, 0, 20)
	box.Position = UDim2.new(0.5, 0, 0, y)
	box.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Text = tostring(Settings[settingKey] or "")
	box.Font = Enum.Font.Code
	box.TextSize = 12
	box.ClearTextOnFocus = false
	box.Parent = uiFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
	box.FocusLost:Connect(function()
		local t = normalizeBind(box.Text)
		if isValidBind(t) then
			Settings[settingKey] = t
			box.Text = t
			saveSettings()
			print("[FullCheat] Bind saved:", settingKey, "=", t)
		else
			box.Text = tostring(Settings[settingKey] or "")
			print("[FullCheat] Invalid bind, reverted")
		end
	end)
end

createBindBox("Aim Hold Key:", "AimBind")
createBindBox("Trigger Hold Key:", "TriggerBind")
createBindBox("Noclip Toggle:", "NoclipBind")
createBindBox("Speed Toggle:", "SpeedBind")

-- Speed value
do
	local y = nextY(22)
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.new(0.4, 0, 0, 20)
	lab.Position = UDim2.new(0.05, 0, 0, y)
	lab.BackgroundTransparency = 1
	lab.Text = "WalkSpeed:"
	lab.TextColor3 = Color3.fromRGB(180, 180, 180)
	lab.Font = Enum.Font.Code
	lab.TextSize = 12
	lab.TextXAlignment = Enum.TextXAlignment.Left
	lab.Parent = uiFrame
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.45, 0, 0, 20)
	box.Position = UDim2.new(0.5, 0, 0, y)
	box.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Text = tostring(Settings.WalkSpeed)
	box.Font = Enum.Font.Code
	box.TextSize = 12
	box.ClearTextOnFocus = false
	box.Parent = uiFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n and n > 0 and n < 500 then
			Settings.WalkSpeed = n
			if Settings.SpeedEnabled then setSpeed(true) end
			saveSettings()
		else
			box.Text = tostring(Settings.WalkSpeed)
		end
	end)
end

-- FOV / smooth / humanize simple labels + bars
local function makeSlider(labelFmt, key, minV, maxV, isInt)
	local y = nextY(16)
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.new(1, 0, 0, 14)
	lab.Position = UDim2.new(0, 0, 0, y)
	lab.BackgroundTransparency = 1
	lab.TextColor3 = Color3.fromRGB(180, 180, 180)
	lab.Font = Enum.Font.Code
	lab.TextSize = 11
	lab.Parent = uiFrame
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(0.9, 0, 0, 12)
	bg.Position = UDim2.new(0.05, 0, 0, nextY(16))
	bg.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	bg.Parent = uiFrame
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 4)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(80, 140, 220)
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.Parent = bg
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 4)

	local function refresh()
		local t = (Settings[key] - minV) / (maxV - minV)
		fill.Size = UDim2.new(math.clamp(t, 0, 1), 0, 1, 0)
		if isInt then
			lab.Text = string.format(labelFmt, math.floor(Settings[key]))
		else
			lab.Text = string.format(labelFmt, math.floor(Settings[key] * 100))
		end
	end
	refresh()

	local dragging = false
	bg.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
			dragging = false
			saveSettings()
		end
	end)
	table.insert(connections, RunService.RenderStepped:Connect(function()
		if not dragging or not UIVisible then return end
		local px = bg.AbsolutePosition.X
		local sx = bg.AbsoluteSize.X
		if sx <= 0 then return end
		local t = math.clamp((Mouse.X - px) / sx, 0, 1)
		Settings[key] = minV + t * (maxV - minV)
		refresh()
	end))
end

makeSlider("FOV: %d", "FOVRadius", 50, 800, true)
makeSlider("Smooth (if not hard lock): %d%%", "AimSmoothness", 0, 1, false)
makeSlider("Humanize: %d%%", "HumanizeLevel", 0, 1, false)

local excludeBox = Instance.new("TextBox")
excludeBox.Size = UDim2.new(0.9, 0, 0, 22)
excludeBox.Position = UDim2.new(0.05, 0, 0, nextY(26))
excludeBox.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
excludeBox.TextColor3 = Color3.new(1, 1, 1)
excludeBox.PlaceholderText = "exclude: user1, user2"
excludeBox.Text = Settings.ExcludeText
excludeBox.Font = Enum.Font.Code
excludeBox.TextSize = 12
excludeBox.ClearTextOnFocus = false
excludeBox.Parent = uiFrame
Instance.new("UICorner", excludeBox).CornerRadius = UDim.new(0, 4)
excludeBox.FocusLost:Connect(function()
	Settings.ExcludeText = excludeBox.Text
	rebuildExcludes(Settings.ExcludeText)
	saveSettings()
end)

local killBtn = Instance.new("TextButton")
killBtn.Size = UDim2.new(0.9, 0, 0, 28)
killBtn.Position = UDim2.new(0.05, 0, 0, nextY(34))
killBtn.BackgroundColor3 = Color3.fromRGB(170, 40, 40)
killBtn.Text = "KILL SWITCH"
killBtn.TextColor3 = Color3.new(1, 1, 1)
killBtn.Font = Enum.Font.GothamBold
killBtn.TextSize = 13
killBtn.Parent = uiFrame
Instance.new("UICorner", killBtn).CornerRadius = UDim.new(0, 6)
killBtn.MouseButton1Click:Connect(killswitch)

-- ===================== ESP HELPERS =====================
local function getShield(char)
	return char:GetAttribute("Shield") or 0
end

local function createLine()
	local l = Instance.new("Frame")
	l.BorderSizePixel = 0
	l.BackgroundColor3 = SKELETON_COLOR
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Visible = false
	l.ZIndex = 10
	l.Parent = screenGui
	return l
end

local function createNameLabel()
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.TextColor3 = Color3.new(1, 1, 1)
	n.Font = Enum.Font.Code
	n.TextSize = 14
	n.TextStrokeTransparency = 0.1
	n.TextStrokeColor3 = Color3.new(0, 0, 0)
	n.Visible = false
	n.ZIndex = 15
	n.Parent = screenGui
	return n
end

local function createHealthBar()
	local o = Instance.new("Frame")
	o.BackgroundColor3 = Color3.new(0, 0, 0)
	o.ZIndex = 12
	o.Visible = false
	o.Parent = screenGui
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
	f.Parent = o
	return { Outline = o, Fill = f }
end

local function createHealthText()
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Code
	t.TextSize = 13
	t.TextStrokeTransparency = 0.2
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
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
	bar.Fill.Position = UDim2.new(0, 0, 1 - percent, 0)
	bar.Fill.BackgroundColor3 = Color3.fromRGB(255 * (1 - percent), 255 * percent, 0)
	text.Text = string.format(
		'<font color="#00FF00">%d/%d HP</font>  <font color="#4A90E2">%d/100 SH</font>',
		math.floor(hp), math.floor(maxHp), math.floor(shield)
	)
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

local SkeletonConnections = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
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
	if dist < 1 or dist > 400 then
		line.Visible = false
		return
	end
	local mid = (from + to) / 2
	line.Position = UDim2.new(0, mid.X, 0, mid.Y)
	line.Size = UDim2.new(0, math.clamp(dist, 1, 400), 0, 2)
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
			if v1 and v2 and s1.Z > 0 and s2.Z > 0 then
				updateLine(line, Vector2.new(s1.X, s1.Y), Vector2.new(s2.X, s2.Y))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

local FOVCircle = Instance.new("Frame")
FOVCircle.BackgroundTransparency = 1
FOVCircle.ZIndex = 5
FOVCircle.Parent = screenGui
Instance.new("UICorner", FOVCircle).CornerRadius = UDim.new(1, 0)
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = OUTLINE_COLOR
fovStroke.Thickness = 2
fovStroke.Transparency = 0.4
fovStroke.Parent = FOVCircle

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Blacklist

local function hasClearLOS(from, to, ignore)
	local r = workspace:Raycast(from, to - from, rayParams)
	if not r then return true end
	return ignore and r.Instance:IsDescendantOf(ignore)
end

local function getAimPosition(char, head)
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if Settings.AimPriority == "Head" then
		return head.Position
	elseif Settings.AimPriority == "Neck" then
		return head.Position - Vector3.new(0, head.Size.Y * 0.5, 0)
	elseif Settings.AimPriority == "Torso" then
		return (torso or root or head).Position
	else
		local leg = char:FindFirstChild("LeftUpperLeg") or char:FindFirstChild("Left Leg") or head
		return leg.Position
	end
end

local lastAimTime, currentOffset, nextReaction = 0, Vector3.new(), 0
local function getHumanizedAim(base)
	if Settings.HardLock and Settings.HumanizeLevel < 0.05 then
		return base -- pure lock
	end
	local h = {
		reactionMin = 0.01 + Settings.HumanizeLevel * 0.2,
		reactionMax = 0.04 + Settings.HumanizeLevel * 0.4,
		offsetMin = 0.02 + Settings.HumanizeLevel * 0.3,
		offsetMax = 0.08 + Settings.HumanizeLevel * 1.0,
		inconsistency = 0.03 + Settings.HumanizeLevel * 0.4,
	}
	local now = tick()
	if now - lastAimTime > nextReaction then
		local mag = math.random() * (h.offsetMax - h.offsetMin) + h.offsetMin
		currentOffset = Vector3.new((math.random() - 0.5) * mag, (math.random() - 0.5) * mag * 0.3, (math.random() - 0.5) * mag)
		nextReaction = math.random() * (h.reactionMax - h.reactionMin) + h.reactionMin
		lastAimTime = now
	end
	return base + (math.random() < h.inconsistency and currentOffset * 1.5 or currentOffset)
end

local lastTrigger = 0
local function fireTrigger()
	if tick() - lastTrigger < Settings.TriggerDelay then return end
	lastTrigger = tick()
	pcall(function()
		if mouse1press then
			mouse1press()
			task.wait(0.012)
			mouse1release()
		else
			Mouse.Button1Down:Fire()
			task.wait(0.012)
			Mouse.Button1Up:Fire()
		end
	end)
end

-- HARD LOCK: snap camera straight to target every frame
local function hardLockCamera(targetPos)
	local origin = Camera.CFrame.Position
	Camera.CFrame = CFrame.lookAt(origin, targetPos)
end

-- Soft lock (optional)
local function smoothAimCamera(targetPos, dt)
	local origin = Camera.CFrame.Position
	local currentLook = Camera.CFrame.LookVector
	local toTarget = targetPos - origin
	if toTarget.Magnitude < 0.01 then return end
	local desiredLook = toTarget.Unit
	local speed = 10 + (1 - Settings.AimSmoothness) * 28
	local alpha = 1 - math.exp(-speed * math.clamp(dt, 0, 0.1))
	local newLook = currentLook:Lerp(desiredLook, alpha)
	if newLook.Magnitude < 0.001 then return end
	Camera.CFrame = CFrame.lookAt(origin, origin + newLook.Unit)
end

-- ===================== INPUT =====================
local HoldingTriggerBind = false

local function isTypingInUI()
	return UserInputService:GetFocusedTextBox() ~= nil
end

local function openMenu()
	UIVisible = true
	uiFrame.Visible = true
end

local function closeMenu()
	UIVisible = false
	uiFrame.Visible = false
	-- drop focus so Enter doesn't stick
	local box = UserInputService:GetFocusedTextBox()
	if box then
		pcall(function() box:ReleaseFocus() end)
	end
end

local function toggleMenu()
	if UIVisible then
		closeMenu()
	else
		openMenu()
	end
end

-- Mouse + key bind matching
local function matchBind(bind, input)
	bind = tostring(bind or "")
	if bind == "" then return false end
	if bind == "MouseButton1" or bind == "LeftClick" then
		return input.UserInputType == Enum.UserInputType.MouseButton1
	elseif bind == "MouseButton2" or bind == "RightClick" then
		return input.UserInputType == Enum.UserInputType.MouseButton2
	elseif bind == "MouseButton3" or bind == "MiddleClick" then
		return input.UserInputType == Enum.UserInputType.MouseButton3
	end
	local key = keyFromName(bind)
	return key ~= nil and input.KeyCode == key
end

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gp)
	-- Never act on Enter / Return (TextBox confirm)
	if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
		return
	end

	local typing = isTypingInUI()

	-- While menu is open OR typing: only allow menu toggle key (to close), nothing else
	if UIVisible or typing then
		local menuKey = keyFromName(Settings.MenuBind) or Enum.KeyCode.RightShift
		if (not typing) and input.KeyCode == menuKey then
			toggleMenu()
		end
		-- Do NOT touch aim/trigger/noclip/speed/kill while menu open or typing
		return
	end

	if gp then return end

	-- Aim hold
	if matchBind(Settings.AimBind, input) then
		HoldingAimBind = true
	end
	-- Trigger hold
	if matchBind(Settings.TriggerBind, input) then
		HoldingTriggerBind = true
	end

	local menuKey = keyFromName(Settings.MenuBind) or Enum.KeyCode.RightShift
	local killKey = keyFromName(Settings.KillBind) or Enum.KeyCode.End
	local noclipKey = keyFromName(Settings.NoclipBind)
	local speedKey = keyFromName(Settings.SpeedBind)

	if input.KeyCode == menuKey then
		toggleMenu()
	elseif input.KeyCode == killKey then
		killswitch()
	elseif noclipKey and input.KeyCode == noclipKey then
		setNoclip(not Settings.NoclipEnabled)
	elseif speedKey and input.KeyCode == speedKey then
		setSpeed(not Settings.SpeedEnabled)
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if matchBind(Settings.AimBind, input) then
		HoldingAimBind = false
	end
	if matchBind(Settings.TriggerBind, input) then
		HoldingTriggerBind = false
	end
end))

-- ===================== MAIN LOOP =====================
table.insert(connections, RunService.RenderStepped:Connect(function(dt)
	if not Running then return end
	pcall(function()
		Camera = workspace.CurrentCamera
		local vs = Camera.ViewportSize
		local center = Vector2.new(vs.X / 2, vs.Y / 2)
		local mousePos = Vector2.new(Mouse.X, Mouse.Y)
		local camPos = Camera.CFrame.Position
		if LocalPlayer.Character then
			rayParams.FilterDescendantsInstances = { LocalPlayer.Character }
		end

		local radius = Settings.FOVRadius or 500
		FOVCircle.Visible = Settings.ShowFOV == true
		if FOVCircle.Visible then
			FOVCircle.Size = UDim2.new(0, radius * 2, 0, radius * 2)
			FOVCircle.Position = UDim2.new(0, center.X - radius, 0, center.Y - radius)
		end

		-- Speed keep-alive
		if Settings.SpeedEnabled then
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.WalkSpeed ~= Settings.WalkSpeed then
				hum.WalkSpeed = Settings.WalkSpeed
			end
		end

		local closestPos, closestDist = nil, radius
		local triggerTarget = false

		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LocalPlayer or not plr.Character then continue end
			local char = plr.Character
			local key = plr
			local lname = string.lower(plr.Name)
			if ExcludedUsernames[lname] then
				hideHighlight(key)
				hideHealth(key)
				if SkeletonLines[key] then for _, l in pairs(SkeletonLines[key]) do l.Visible = false end end
				if NameLabels[key] then NameLabels[key].Visible = false end
				continue
			end

			local hum = char:FindFirstChildOfClass("Humanoid")
			local head = char:FindFirstChild("Head")
			if not hum or not head or hum.Health <= 0 then
				hideHighlight(key)
				hideHealth(key)
				if NameLabels[key] then NameLabels[key].Visible = false end
				continue
			end

			local screen, onScreen = Camera:WorldToViewportPoint(head.Position)
			if not onScreen or screen.Z <= 0 then
				hideHighlight(key)
				hideHealth(key)
				if NameLabels[key] then NameLabels[key].Visible = false end
				continue
			end

			local aimPos = getAimPosition(char, head)
			-- Hard lock mode ignores LOS walls for aim selection (still prefers closer to crosshair)
			local dist = (Vector2.new(screen.X, screen.Y) - center).Magnitude
			local los = Settings.HardLock or hasClearLOS(camPos, aimPos, char)
			if los and dist < closestDist then
				closestDist = dist
				closestPos = aimPos
			end
			if dist < 45 then triggerTarget = true end

			if Settings.ESPEnabled then
				ensureHighlight(key, char)
				initSkeleton(key)
				updateSkeleton(key, char)
				updateHealth(key, char, screen)
				if not NameLabels[key] then NameLabels[key] = createNameLabel() end
				NameLabels[key].Text = plr.DisplayName or plr.Name
				NameLabels[key].Position = UDim2.new(0, screen.X, 0, screen.Y - 25)
				NameLabels[key].Visible = true
			else
				hideHighlight(key)
				hideHealth(key)
				if SkeletonLines[key] then for _, l in pairs(SkeletonLines[key]) do l.Visible = false end end
				if NameLabels[key] then NameLabels[key].Visible = false end
			end
		end

		-- AIMBOT: hold AimBind key
		if Settings.AimbotEnabled and HoldingAimBind and closestPos and not UIVisible then
			local aim = getHumanizedAim(closestPos)
			if Settings.HardLock then
				hardLockCamera(aim)
			else
				smoothAimCamera(aim, dt)
			end
			if not Beam then
				Beam = Instance.new("Beam")
				Att0 = Instance.new("Attachment", workspace.Terrain)
				Att1 = Instance.new("Attachment", workspace.Terrain)
				Beam.Attachment0 = Att0
				Beam.Attachment1 = Att1
				Beam.Color = ColorSequence.new(OUTLINE_COLOR)
				Beam.Width0 = 0.12
				Beam.Width1 = 0.12
				Beam.FaceCamera = true
				Beam.Transparency = NumberSequence.new(0.45)
				Beam.Parent = workspace.Terrain
			end
			Att0.WorldPosition = Camera.CFrame.Position
			Att1.WorldPosition = aim
		elseif Beam then
			pcall(function()
				Beam:Destroy()
				Att0:Destroy()
				Att1:Destroy()
			end)
			Beam, Att0, Att1 = nil, nil, nil
		end

		-- TRIGGERBOT: hold TriggerBind (or if TriggerBind empty, fire when target in FOV center)
		if Settings.TriggerbotEnabled then
			local trigKey = keyFromName(Settings.TriggerBind)
			local shouldFire = false
			if trigKey then
				shouldFire = HoldingTriggerBind and triggerTarget
			else
				shouldFire = triggerTarget -- auto when no bind set
			end
			if shouldFire then
				fireTrigger()
			end
		end
	end)
end))

-- init noclip/speed if saved on
if Settings.NoclipEnabled then setNoclip(true) end
if Settings.SpeedEnabled then setSpeed(true) end

print("[FullCheat] Loaded")
print("  Aim hold: " .. tostring(Settings.AimBind) .. " | Trigger hold: " .. tostring(Settings.TriggerBind))
print("  Noclip toggle: " .. tostring(Settings.NoclipBind) .. " | Speed toggle: " .. tostring(Settings.SpeedBind))
print("  Menu: RightShift | Kill: End")
print("  Hard Lock ON by default — camera snaps to target while Aim key held")
