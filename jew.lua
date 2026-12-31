--[[
	WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
-- Minimal ESP + Aimbot (no killswitch)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

local HoldingRMB = false
local FOV_RADIUS = 400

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

local loadLabel = Instance.new("TextLabel")
loadLabel.Size = UDim2.new(0, 180, 0, 25)
loadLabel.Position = UDim2.new(0, 10, 0, 10)
loadLabel.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
loadLabel.TextColor3 = Color3.new(1,1,1)
loadLabel.Text = "ESP ACTIVE"
loadLabel.Font = Enum.Font.GothamBold
loadLabel.TextSize = 12
loadLabel.Parent = screenGui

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
	Highlights[key].Enabled = true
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

		ensureHL(plr, char)
		initSkel(plr)
		updateSkel(plr, char)
		if not NameLabels[plr] then NameLabels[plr] = createName() end
		NameLabels[plr].Text = plr.DisplayName or plr.Name
		NameLabels[plr].Position = UDim2.new(0, hs.X, 0, hs.Y - 22)
		NameLabels[plr].Visible = true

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

			ensureHL(obj, obj)
			initSkel(obj)
			updateSkel(obj, obj)
			if not NameLabels[obj] then NameLabels[obj] = createName() end
			local n = obj.Name
			if n:sub(1,4) == "Bot_" then n = n:sub(5) end
			NameLabels[obj].Text = n
			NameLabels[obj].Position = UDim2.new(0, hs.X, 0, hs.Y - 22)
			NameLabels[obj].Visible = true

			local dist = (Vector2.new(hs.X, hs.Y) - mousePos).Magnitude
			if dist < closestDist then
				closestDist = dist
				closest = getAimPos(obj, head)
			end
		end
	end

	if HoldingRMB and closest then
		local cf = CFrame.new(Camera.CFrame.Position, closest)
		Camera.CFrame = Camera.CFrame:Lerp(cf, 0.45)
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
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

print("ESP LOADED (no killswitch)")
