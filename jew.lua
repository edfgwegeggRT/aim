--[[
	WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
-- ESP + Aimbot with reliable menu
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

local HoldingRMB = false
local FOV_RADIUS = 400
local MenuOpen = false

local Settings = {
	ESP = true,
	Aimbot = true,
}

local function getGuiParent()
	local ok, result = pcall(function()
		if gethui then return gethui() end
		return game:GetService("CoreGui")
	end)
	return (ok and result) or LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ESPGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.Enabled = true
screenGui.Parent = getGuiParent()

-- Menu
local menu = Instance.new("Frame")
menu.Size = UDim2.new(0, 200, 0, 120)
menu.Position = UDim2.new(0.5, -100, 0.5, -60)
menu.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
menu.BorderSizePixel = 0
menu.Visible = false
menu.Active = true
menu.Draggable = true
menu.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = menu

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 25)
title.BackgroundTransparency = 1
title.Text = "Menu (Right Shift)"
title.TextColor3 = Color3.new(1,1,1)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = menu

local espBtn = Instance.new("TextButton")
espBtn.Size = UDim2.new(0.9, 0, 0, 28)
espBtn.Position = UDim2.new(0.05, 0, 0, 35)
espBtn.BackgroundColor3 = Color3.fromRGB(50, 160, 80)
espBtn.Text = "ESP: ON"
espBtn.TextColor3 = Color3.new(1,1,1)
espBtn.Font = Enum.Font.Gotham
espBtn.TextSize = 13
espBtn.Parent = menu
Instance.new("UICorner", espBtn).CornerRadius = UDim.new(0, 6)

local aimBtn = Instance.new("TextButton")
aimBtn.Size = UDim2.new(0.9, 0, 0, 28)
aimBtn.Position = UDim2.new(0.05, 0, 0, 70)
aimBtn.BackgroundColor3 = Color3.fromRGB(50, 160, 80)
aimBtn.Text = "Aimbot: ON"
aimBtn.TextColor3 = Color3.new(1,1,1)
aimBtn.Font = Enum.Font.Gotham
aimBtn.TextSize = 13
aimBtn.Parent = menu
Instance.new("UICorner", aimBtn).CornerRadius = UDim.new(0, 6)

espBtn.MouseButton1Click:Connect(function()
	Settings.ESP = not Settings.ESP
	espBtn.Text = "ESP: " .. (Settings.ESP and "ON" or "OFF")
	espBtn.BackgroundColor3 = Settings.ESP and Color3.fromRGB(50, 160, 80) or Color3.fromRGB(80, 80, 80)
end)

aimBtn.MouseButton1Click:Connect(function()
	Settings.Aimbot = not Settings.Aimbot
	aimBtn.Text = "Aimbot: " .. (Settings.Aimbot and "ON" or "OFF")
	aimBtn.BackgroundColor3 = Settings.Aimbot and Color3.fromRGB(50, 160, 80) or Color3.fromRGB(80, 80, 80)
end)

local SkeletonLines = {}
local Highlights = {}
local NameLabels = {}

local function createLine()
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(1,1,1)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5,0.5)
	f.Visible = false
	f.ZIndex = 10
	f.Parent = screenGui
	return f
end

local function createName()
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.TextColor3 = Color3.new(1,1,1)
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.new(0,0,0)
	t.Font = Enum.Font.Code
	t.TextSize = 14
	t.Visible = false
	t.ZIndex = 15
	t.Parent = screenGui
	return t
end

local function getBones(char)
	return {
		Head = char:FindFirstChild("Head"),
		Torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"),
		Lower = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso"),
		LUA = char:FindFirstChild("LeftUpperArm") or char:FindFirstChild("Left Arm"),
		LLA = char:FindFirstChild("LeftLowerArm") or char:FindFirstChild("Left Arm"),
		RUA = char:FindFirstChild("RightUpperArm") or char:FindFirstChild("Right Arm"),
		RLA = char:FindFirstChild("RightLowerArm") or char:FindFirstChild("Right Arm"),
		LUL = char:FindFirstChild("LeftUpperLeg") or char:FindFirstChild("Left Leg"),
		LLL = char:FindFirstChild("LeftLowerLeg") or char:FindFirstChild("Left Leg"),
		RUL = char:FindFirstChild("RightUpperLeg") or char:FindFirstChild("Right Leg"),
		RLL = char:FindFirstChild("RightLowerLeg") or char:FindFirstChild("Right Leg"),
	}
end

local conns = {
	{"Head","Torso"}, {"Torso","Lower"},
	{"Torso","LUA"}, {"LUA","LLA"},
	{"Torso","RUA"}, {"RUA","RLA"},
	{"Lower","LUL"}, {"LUL","LLL"},
	{"Lower","RUL"}, {"RUL","RLL"},
}

local function initSkel(key)
	if SkeletonLines[key] then return end
	SkeletonLines[key] = {}
	for i = 1, #conns do
		SkeletonLines[key][i] = createLine()
	end
end

local function drawLine(line, a, b)
	local d = (b - a).Magnitude
	if d < 1 or d > 600 then line.Visible = false return end
	local mid = (a + b) / 2
	line.Position = UDim2.new(0, mid.X, 0, mid.Y)
	line.Size = UDim2.new(0, d, 0, 2)
	line.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
	line.Visible = true
end

local function updateSkel(key, char)
	local lines = SkeletonLines[key]
	if not lines then return end
	local bones = getBones(char)
	for i, c in ipairs(conns) do
		local p1, p2 = bones[c[1]], bones[c[2]]
		local line = lines[i]
		if p1 and p2 then
			local s1, v1 = Camera:WorldToViewportPoint(p1.Position)
			local s2, v2 = Camera:WorldToViewportPoint(p2.Position)
			if v1 and v2 and s1.Z > 0 and s2.Z > 0 then
				drawLine(line, Vector2.new(s1.X, s1.Y), Vector2.new(s2.X, s2.Y))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

local function ensureHL(key, char)
	if not Highlights[key] then
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 0.5
		hl.OutlineTransparency = 0
		hl.OutlineColor = Color3.fromRGB(255, 60, 60)
		hl.FillColor = Color3.fromRGB(255, 60, 60)
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char
		Highlights[key] = hl
	end
	Highlights[key].Enabled = Settings.ESP
	Highlights[key].Adornee = char
end

local function getAimPos(char, head)
	return head.Position - Vector3.new(0, head.Size.Y * 0.45, 0)
end

RunService.RenderStepped:Connect(function()
	local mousePos = Vector2.new(Mouse.X, Mouse.Y)
	local closest = nil
	local closestDist = FOV_RADIUS

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer or not plr.Character then continue end
		local char = plr.Character
		local head = char:FindFirstChild("Head")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not head or not hum or hum.Health <= 0 then continue end

		local hs, vis = Camera:WorldToViewportPoint(head.Position)
		if not vis or hs.Z <= 0 then continue end

		if Settings.ESP then
			ensureHL(plr, char)
			initSkel(plr)
			updateSkel(plr, char)
			if not NameLabels[plr] then NameLabels[plr] = createName() end
			NameLabels[plr].Text = plr.DisplayName or plr.Name
			NameLabels[plr].Position = UDim2.new(0, hs.X, 0, hs.Y - 22)
			NameLabels[plr].Visible = true
		else
			if Highlights[plr] then Highlights[plr].Enabled = false end
			for _, l in pairs(SkeletonLines[plr] or {}) do l.Visible = false end
			if NameLabels[plr] then NameLabels[plr].Visible = false end
		end

		local dist = (Vector2.new(hs.X, hs.Y) - mousePos).Magnitude
		if dist < closestDist then
			closestDist = dist
			closest = getAimPos(char, head)
		end
	end

	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("Model") and obj:FindFirstChild("Head") and obj:FindFirstChildOfClass("Humanoid") then
			local isPlr = false
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Character == obj then isPlr = true break end
			end
			if isPlr then continue end
			local head = obj.Head
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum.Health <= 0 then continue end
			local hs, vis = Camera:WorldToViewportPoint(head.Position)
			if not vis or hs.Z <= 0 then continue end

			if Settings.ESP then
				ensureHL(obj, obj)
				initSkel(obj)
				updateSkel(obj, obj)
				if not NameLabels[obj] then NameLabels[obj] = createName() end
				local n = obj.Name
				if n:sub(1,4) == "Bot_" then n = n:sub(5) end
				NameLabels[obj].Text = n
				NameLabels[obj].Position = UDim2.new(0, hs.X, 0, hs.Y - 22)
				NameLabels[obj].Visible = true
			else
				if Highlights[obj] then Highlights[obj].Enabled = false end
				for _, l in pairs(SkeletonLines[obj] or {}) do l.Visible = false end
				if NameLabels[obj] then NameLabels[obj].Visible = false end
			end

			local dist = (Vector2.new(hs.X, hs.Y) - mousePos).Magnitude
			if dist < closestDist then
				closestDist = dist
				closest = getAimPos(obj, head)
			end
		end
	end

	if Settings.Aimbot and HoldingRMB and closest then
		local cf = CFrame.new(Camera.CFrame.Position, closest)
		Camera.CFrame = Camera.CFrame:Lerp(cf, 0.45)
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if input.KeyCode == Enum.KeyCode.RightShift then
		MenuOpen = not MenuOpen
		menu.Visible = MenuOpen
	end
	if gp then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		HoldingRMB = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		HoldingRMB = false
	end
end)

print("ESP LOADED - Press Right Shift to open menu")
