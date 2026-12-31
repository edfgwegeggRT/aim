--[[
    WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
--[[
    SKELETON + FULL MODEL OUTLINE + AIMBOT + TRIGGERBOT + HUMANIZE MENU
    → Fixed ESP visibility (CoreGui fallback + reliable drawing)
    → Better skeleton ESP
    → HP bar + number
    → Killswitch (End key)
    → Saves settings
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
local FOV_RADIUS = 350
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
}
local UIVisible = false
local SettingsFile = "aimbot_settings.json"
local PermanentExcludes = {
    ["beenbeams"] = true,
}
local ExcludedUsernames = {}
local function rebuildExcludes(text)
    ExcludedUsernames = {}
    for name, _ in pairs(PermanentExcludes) do
        ExcludedUsernames[name] = true
    end
    if text and text ~= "" then
        for name in string.gmatch(text, "[^,]+") do
            name = string.lower(string.gsub(name, "%s+", ""))
            if name ~= "" then
                ExcludedUsernames[name] = true
            end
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
                if Settings[k] ~= nil then
                    Settings[k] = v
                end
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
        smoothness = 0.15 + Settings.HumanizeLevel * 0.55,
    }
end
-- Reliable GUI parent
local function getGuiParent()
    local success, result = pcall(function()
        if gethui then
            return gethui()
        end
        return game:GetService("CoreGui")
    end)
    if success and result then
        return result
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ESPGui_" .. tostring(math.random(1000,9999))
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Enabled = true
screenGui.Parent = getGuiParent()
local connections = {}
local function killswitch()
    Running = false
    for _, conn in pairs(connections) do
        pcall(function() conn:Disconnect() end)
    end
    if Beam then
        pcall(function()
            Beam:Destroy()
            if Att0 then Att0:Destroy() end
            if Att1 then Att1:Destroy() end
        end)
    end
    for _, hl in pairs(Highlights or {}) do
        pcall(function() hl:Destroy() end)
    end
    if screenGui then
        screenGui:Destroy()
    end
    print("Killswitch activated - script closed")
end
-- Menu
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.new(0, 280, 0, 490)
uiFrame.Position = UDim2.new(0.5, -140, 0.5, -245)
uiFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
uiFrame.BorderSizePixel = 0
uiFrame.Visible = false
uiFrame.Active = true
uiFrame.Draggable = true
uiFrame.Parent = screenGui
local uiCorner = Instance.new("UICorner")
uiCorner.CornerRadius = UDim.new(0, 8)
uiCorner.Parent = uiFrame
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "Cheat Menu"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.Parent = uiFrame
local function createToggle(name, yPos, key)
    local default = Settings[key]
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.9, 0, 0, 28)
    btn.Position = UDim2.new(0.05, 0, 0, yPos)
    btn.BackgroundColor3 = default and Color3.fromRGB(50, 160, 80) or Color3.fromRGB(60, 60, 60)
    btn.Text = name .. ": " .. (default and "ON" or "OFF")
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 14
    btn.Parent = uiFrame
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    btn.MouseButton1Click:Connect(function()
        Settings[key] = not Settings[key]
        btn.BackgroundColor3 = Settings[key] and Color3.fromRGB(50, 160, 80) or Color3.fromRGB(60, 60, 60)
        btn.Text = name .. ": " .. (Settings[key] and "ON" or "OFF")
        saveSettings()
    end)
    return btn
end
createToggle("ESP", 40, "ESPEnabled")
createToggle("Aimbot", 75, "AimbotEnabled")
createToggle("Triggerbot", 110, "TriggerbotEnabled")
local priorityLabel = Instance.new("TextLabel")
priorityLabel.Size = UDim2.new(1, 0, 0, 16)
priorityLabel.Position = UDim2.new(0, 0, 0, 145)
priorityLabel.BackgroundTransparency = 1
priorityLabel.Text = "Aim Priority:"
priorityLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
priorityLabel.Font = Enum.Font.Code
priorityLabel.TextSize = 12
priorityLabel.Parent = uiFrame
local priorityButtons = {}
local function createPriorityBtn(text, xPos)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 60, 0, 22)
    btn.Position = UDim2.new(0, xPos, 0, 162)
    btn.BackgroundColor3 = (Settings.AimPriority == text) and Color3.fromRGB(50, 160, 80) or Color3.fromRGB(50, 50, 50)
    btn.Text = text
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 12
    btn.Parent = uiFrame
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 4)
    corner.Parent = btn
    btn.MouseButton1Click:Connect(function()
        Settings.AimPriority = text
        for _, b in pairs(priorityButtons) do
            b.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        end
        btn.BackgroundColor3 = Color3.fromRGB(50, 160, 80)
        saveSettings()
    end)
    table.insert(priorityButtons, btn)
    return btn
end
createPriorityBtn("Head", 15)
createPriorityBtn("Neck", 80)
createPriorityBtn("Torso", 145)
createPriorityBtn("Legs", 210)
local delayTriggerLabel = Instance.new("TextLabel")
delayTriggerLabel.Size = UDim2.new(1, 0, 0, 16)
delayTriggerLabel.Position = UDim2.new(0, 0, 0, 195)
delayTriggerLabel.BackgroundTransparency = 1
delayTriggerLabel.Text = "Trigger Delay (s):"
delayTriggerLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
delayTriggerLabel.Font = Enum.Font.Code
delayTriggerLabel.TextSize = 12
delayTriggerLabel.Parent = uiFrame
local triggerDelayBox = Instance.new("TextBox")
triggerDelayBox.Size = UDim2.new(0.9, 0, 0, 22)
triggerDelayBox.Position = UDim2.new(0.05, 0, 0, 212)
triggerDelayBox.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
triggerDelayBox.TextColor3 = Color3.new(1, 1, 1)
triggerDelayBox.Text = tostring(Settings.TriggerDelay)
triggerDelayBox.Font = Enum.Font.Code
triggerDelayBox.TextSize = 13
triggerDelayBox.ClearTextOnFocus = false
triggerDelayBox.Parent = uiFrame
local tdCorner = Instance.new("UICorner")
tdCorner.CornerRadius = UDim.new(0, 4)
tdCorner.Parent = triggerDelayBox
triggerDelayBox.FocusLost:Connect(function()
    local num = tonumber(triggerDelayBox.Text)
    if num and num > 0 then
        Settings.TriggerDelay = num
        saveSettings()
    else
        triggerDelayBox.Text = tostring(Settings.TriggerDelay)
    end
end)
local excludeLabel = Instance.new("TextLabel")
excludeLabel.Size = UDim2.new(1, 0, 0, 16)
excludeLabel.Position = UDim2.new(0, 0, 0, 240)
excludeLabel.BackgroundTransparency = 1
excludeLabel.Text = "Exclude (comma separated):"
excludeLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
excludeLabel.Font = Enum.Font.Code
excludeLabel.TextSize = 12
excludeLabel.Parent = uiFrame
local excludeBox = Instance.new("TextBox")
excludeBox.Size = UDim2.new(0.9, 0, 0, 24)
excludeBox.Position = UDim2.new(0.05, 0, 0, 257)
excludeBox.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
excludeBox.TextColor3 = Color3.new(1, 1, 1)
excludeBox.PlaceholderText = "user1, user2, user3"
excludeBox.Text = Settings.ExcludeText
excludeBox.Font = Enum.Font.Code
excludeBox.TextSize = 13
excludeBox.ClearTextOnFocus = false
excludeBox.Parent = uiFrame
local boxCorner = Instance.new("UICorner")
boxCorner.CornerRadius = UDim.new(0, 4)
boxCorner.Parent = excludeBox
excludeBox.FocusLost:Connect(function()
    Settings.ExcludeText = excludeBox.Text
    rebuildExcludes(Settings.ExcludeText)
    saveSettings()
end)
local smoothLabel = Instance.new("TextLabel")
smoothLabel.Size = UDim2.new(1, 0, 0, 16)
smoothLabel.Position = UDim2.new(0, 0, 0, 290)
smoothLabel.BackgroundTransparency = 1
smoothLabel.Text = "Aim Smoothness: 55%"
smoothLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
smoothLabel.Font = Enum.Font.Code
smoothLabel.TextSize = 12
smoothLabel.Parent = uiFrame
local smoothBarBG = Instance.new("Frame")
smoothBarBG.Size = UDim2.new(0.9, 0, 0, 16)
smoothBarBG.Position = UDim2.new(0.05, 0, 0, 308)
smoothBarBG.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
smoothBarBG.BorderSizePixel = 0
smoothBarBG.Parent = uiFrame
local smoothCorner = Instance.new("UICorner")
smoothCorner.CornerRadius = UDim.new(0, 6)
smoothCorner.Parent = smoothBarBG
local smoothFill = Instance.new("Frame")
smoothFill.Size = UDim2.new(Settings.AimSmoothness, 0, 1, 0)
smoothFill.BackgroundColor3 = Color3.fromRGB(80, 140, 220)
smoothFill.BorderSizePixel = 0
smoothFill.Parent = smoothBarBG
local smoothFillCorner = Instance.new("UICorner")
smoothFillCorner.CornerRadius = UDim.new(0, 6)
smoothFillCorner.Parent = smoothFill
local delayLabel = Instance.new("TextLabel")
delayLabel.Size = UDim2.new(1, 0, 0, 16)
delayLabel.Position = UDim2.new(0, 0, 0, 335)
delayLabel.BackgroundTransparency = 1
delayLabel.Text = "Humanize: 45%"
delayLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
delayLabel.Font = Enum.Font.Code
delayLabel.TextSize = 12
delayLabel.Parent = uiFrame
local barBG = Instance.new("Frame")
barBG.Size = UDim2.new(0.9, 0, 0, 16)
barBG.Position = UDim2.new(0.05, 0, 0, 353)
barBG.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
barBG.BorderSizePixel = 0
barBG.Parent = uiFrame
local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(0, 6)
barCorner.Parent = barBG
local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(Settings.HumanizeLevel, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(70, 190, 110)
barFill.BorderSizePixel = 0
barFill.Parent = barBG
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0, 6)
fillCorner.Parent = barFill
local killBtn = Instance.new("TextButton")
killBtn.Size = UDim2.new(0.9, 0, 0, 28)
killBtn.Position = UDim2.new(0.05, 0, 0, 385)
killBtn.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
killBtn.Text = "KILL SWITCH (or press End)"
killBtn.TextColor3 = Color3.new(1, 1, 1)
killBtn.Font = Enum.Font.GothamBold
killBtn.TextSize = 13
killBtn.Parent = uiFrame
local killCorner = Instance.new("UICorner")
killCorner.CornerRadius = UDim.new(0, 6)
killCorner.Parent = killBtn
killBtn.MouseButton1Click:Connect(killswitch)
local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, 0, 0, 16)
hint.Position = UDim2.new(0, 0, 1, -20)
hint.BackgroundTransparency = 1
hint.Text = "Drag bars | Right Shift to close | End = kill"
hint.TextColor3 = Color3.fromRGB(120, 120, 120)
hint.Font = Enum.Font.Code
hint.TextSize = 11
hint.Parent = uiFrame
local function updateSmoothUI()
    smoothLabel.Text = string.format("Aim Smoothness: %d%%", math.floor(Settings.AimSmoothness * 100))
    smoothFill.Size = UDim2.new(Settings.AimSmoothness, 0, 1, 0)
end
local function updateHumanizeUI()
    delayLabel.Text = string.format("Humanize: %d%%", math.floor(Settings.HumanizeLevel * 100))
    barFill.Size = UDim2.new(Settings.HumanizeLevel, 0, 1, 0)
    local g = 1 - Settings.HumanizeLevel
    barFill.BackgroundColor3 = Color3.fromRGB(255 * g, 180 * (1 - g) + 60, 70)
end
updateSmoothUI()
updateHumanizeUI()
local draggingSmooth = false
local draggingHuman = false
smoothBarBG.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSmooth = true
    end
end)
barBG.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingHuman = true
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSmooth = false
        draggingHuman = false
        saveSettings()
    end
end)
table.insert(connections, RunService.RenderStepped:Connect(function()
    if not Running then return end
    if UIVisible then
        local mouseX = Mouse.X
        if draggingSmooth then
            local barPos = smoothBarBG.AbsolutePosition.X
            local barSize = smoothBarBG.AbsoluteSize.X
            local percent = math.clamp((mouseX - barPos) / barSize, 0, 1)
            Settings.AimSmoothness = percent
            updateSmoothUI()
        end
        if draggingHuman then
            local barPos = barBG.AbsolutePosition.X
            local barSize = barBG.AbsoluteSize.X
            local percent = math.clamp((mouseX - barPos) / barSize, 0, 1)
            Settings.HumanizeLevel = percent
            updateHumanizeUI()
        end
    end
end))
table.insert(connections, UserInputService.InputBegan:Connect(function(input, gp)
    if input.KeyCode == Enum.KeyCode.RightShift then
        UIVisible = not UIVisible
        uiFrame.Visible = UIVisible
    elseif input.KeyCode == Enum.KeyCode.End then
        killswitch()
    end
end))
local function getDisplayName(plrOrName, isPlayer)
    if isPlayer and typeof(plrOrName) == "Instance" then
        return plrOrName.DisplayName or plrOrName.Name
    end
    local name = typeof(plrOrName) == "string" and plrOrName or plrOrName.Name
    if string.sub(name, 1, 4) == "Bot_" then
        return string.sub(name, 5)
    end
    return name
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Blacklist
local function hasClearLOS(fromPos, toPos, ignoreChar)
    local direction = toPos - fromPos
    local result = workspace:Raycast(fromPos, direction, rayParams)
    if not result then return true end
    if ignoreChar and result.Instance:IsDescendantOf(ignoreChar) then
        return true
    end
    return false
end
local function getAimPosition(char, head)
    local root = char:FindFirstChild("HumanoidRootPart")
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    local leftLeg = char:FindFirstChild("LeftUpperLeg") or char:FindFirstChild("Left Leg")
    local rightLeg = char:FindFirstChild("RightUpperLeg") or char:FindFirstChild("Right Leg")
    if Settings.AimPriority == "Head" then
        return head.Position
    elseif Settings.AimPriority == "Neck" then
        return head.Position - Vector3.new(0, head.Size.Y * 0.5, 0)
    elseif Settings.AimPriority == "Torso" then
        if torso then return torso.Position end
        if root then return root.Position end
    elseif Settings.AimPriority == "Legs" then
        if leftLeg and rightLeg then
            return (leftLeg.Position + rightLeg.Position) / 2
        elseif leftLeg then
            return leftLeg.Position
        elseif rightLeg then
            return rightLeg.Position
        end
        if root then return root.Position - Vector3.new(0, 2, 0) end
    end
    return head.Position
end
local SkeletonLines = {}
local Highlights = {}
local NameLabels = {}
local HealthBars = {}
local HealthTexts = {}
local function createLine()
    local line = Instance.new("Frame")
    line.BorderSizePixel = 0
    line.BackgroundColor3 = SKELETON_COLOR
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.Visible = false
    line.ZIndex = 10
    line.Parent = screenGui
    return line
end
local function createNameLabel()
    local name = Instance.new("TextLabel")
    name.BackgroundTransparency = 1
    name.TextColor3 = Color3.new(1, 1, 1)
    name.Font = Enum.Font.Code
    name.TextSize = 14
    name.TextStrokeTransparency = 0.1
    name.TextStrokeColor3 = Color3.new(0, 0, 0)
    name.Visible = false
    name.ZIndex = 15
    name.Parent = screenGui
    return name
end
local function createHealthBar()
    local outline = Instance.new("Frame")
    outline.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    outline.BorderSizePixel = 0
    outline.Visible = false
    outline.ZIndex = 12
    outline.Parent = screenGui
    local fill = Instance.new("Frame")
    fill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    fill.BorderSizePixel = 0
    fill.Parent = outline
    return {Outline = outline, Fill = fill}
end
local function createHealthText()
    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.TextColor3 = Color3.new(1, 1, 1)
    text.Font = Enum.Font.Code
    text.TextSize = 13
    text.TextStrokeTransparency = 0.2
    text.TextStrokeColor3 = Color3.new(0, 0, 0)
    text.Visible = false
    text.ZIndex = 15
    text.Parent = screenGui
    return text
end
-- Simple FOV circle using a Frame
local function createFOVCircle()
    local circle = Instance.new("Frame")
    circle.Size = UDim2.new(0, FOV_RADIUS * 2, 0, FOV_RADIUS * 2)
    circle.BackgroundTransparency = 1
    circle.BorderSizePixel = 0
    circle.Visible = true
    circle.ZIndex = 5
    circle.Parent = screenGui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = circle
    local stroke = Instance.new("UIStroke")
    stroke.Color = OUTLINE_COLOR
    stroke.Thickness = 2
    stroke.Transparency = 0.4
    stroke.Parent = circle
    return circle
end
local FOVCircle = createFOVCircle()
local function getBonePositions(character)
    if not character then return nil end
    
    local bones = {
        Head = character:FindFirstChild("Head"),
        UpperTorso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"),
        LowerTorso = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso"),
        RootPart = character:FindFirstChild("HumanoidRootPart"),
        
        LeftUpperArm = character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm"),
        LeftLowerArm = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm"),
        LeftHand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm"),
        
        RightUpperArm = character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm"),
        RightLowerArm = character:FindFirstChild("RightLowerArm") or character:FindFirstChild("Right Arm"),
        RightHand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"),
        
        LeftUpperLeg = character:FindFirstChild("LeftUpperLeg") or character:FindFirstChild("Left Leg"),
        LeftLowerLeg = character:FindFirstChild("LeftLowerLeg") or character:FindFirstChild("Left Leg"),
        LeftFoot = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg"),
        
        RightUpperLeg = character:FindFirstChild("RightUpperLeg") or character:FindFirstChild("Right Leg"),
        RightLowerLeg = character:FindFirstChild("RightLowerLeg") or character:FindFirstChild("Right Leg"),
        RightFoot = character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")
    }
    
    if not (bones.Head and bones.UpperTorso) then return nil end
    return bones
end
local SkeletonConnections = {
    {"Head", "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"UpperTorso", "LeftUpperArm"},
    {"LeftUpperArm", "LeftLowerArm"},
    {"LeftLowerArm", "LeftHand"},
    {"UpperTorso", "RightUpperArm"},
    {"RightUpperArm", "RightLowerArm"},
    {"RightLowerArm", "RightHand"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LeftUpperLeg", "LeftLowerLeg"},
    {"LeftLowerLeg", "LeftFoot"},
    {"LowerTorso", "RightUpperLeg"},
    {"RightUpperLeg", "RightLowerLeg"},
    {"RightLowerLeg", "RightFoot"}
}
local function initSkeleton(key)
    if SkeletonLines[key] then return end
    SkeletonLines[key] = {}
    for i = 1, #SkeletonConnections do
        SkeletonLines[key][i] = createLine()
    end
end
local function updateLine(line, from, to, color, thickness)
    local delta = to - from
    local distance = delta.Magnitude
    if distance < 1 or distance > 400 then
        line.Visible = false
        return
    end
    local midpoint = (from + to) / 2
    line.Position = UDim2.new(0, midpoint.X, 0, midpoint.Y)
    line.Size = UDim2.new(0, math.clamp(distance, 1, 400), 0, thickness or 2)
    line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
    line.BackgroundColor3 = color
    line.Visible = true
end
local function updateSkeleton(key, char)
    local lines = SkeletonLines[key]
    if not lines then return end
    if not char or not char.Parent then
        for _, line in pairs(lines) do line.Visible = false end
        return
    end
    local bones = getBonePositions(char)
    if not bones then
        for _, line in pairs(lines) do line.Visible = false end
        return
    end
    local screenBounds = Camera.ViewportSize
    for i, conn in ipairs(SkeletonConnections) do
        local line = lines[i]
        local p1 = bones[conn[1]]
        local p2 = bones[conn[2]]
        if p1 and p2 then
            local fromPos = p1.Position
            local toPos = p2.Position
            local s1, vis1 = Camera:WorldToViewportPoint(fromPos)
            local s2, vis2 = Camera:WorldToViewportPoint(toPos)
            
            if vis1 and vis2 and s1.Z > 0 and s2.Z > 0 then
                if s1.X >= -50 and s1.X <= screenBounds.X + 50 and s1.Y >= -50 and s1.Y <= screenBounds.Y + 50 and
                   s2.X >= -50 and s2.X <= screenBounds.X + 50 and s2.Y >= -50 and s2.Y <= screenBounds.Y + 50 then
                    updateLine(line, Vector2.new(s1.X, s1.Y), Vector2.new(s2.X, s2.Y), SKELETON_COLOR, 2)
                else
                    line.Visible = false
                end
            else
                line.Visible = false
            end
        else
            line.Visible = false
        end
    end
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
    if Highlights[key] then
        Highlights[key].Enabled = false
    end
end
local function updateHealth(key, char, headScreen)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local health = hum.Health
    local maxHealth = hum.MaxHealth
    local percent = math.clamp(health / maxHealth, 0, 1)
    if not HealthBars[key] then
        HealthBars[key] = createHealthBar()
    end
    if not HealthTexts[key] then
        HealthTexts[key] = createHealthText()
    end
    local bar = HealthBars[key]
    local text = HealthTexts[key]
    local barHeight = 45
    local barWidth = 5
    local barX = headScreen.X - 35
    local barY = headScreen.Y - 5
    bar.Outline.Position = UDim2.new(0, barX, 0, barY)
    bar.Outline.Size = UDim2.new(0, barWidth, 0, barHeight)
    bar.Outline.Visible = true
    bar.Fill.Size = UDim2.new(1, 0, percent, 0)
    bar.Fill.Position = UDim2.new(0, 0, 1 - percent, 0)
    bar.Fill.BackgroundColor3 = Color3.fromRGB(255 * (1 - percent), 255 * percent, 0)
    text.Text = math.floor(health) .. " HP"
    text.Position = UDim2.new(0, barX - 40, 0, barY + 12)
    text.Visible = true
end
local function hideHealth(key)
    if HealthBars[key] then
        HealthBars[key].Outline.Visible = false
    end
    if HealthTexts[key] then
        HealthTexts[key].Visible = false
    end
end
local lastAimTime = 0
local currentOffset = Vector3.new()
local nextReaction = 0
local function getHumanizedAim(basePos)
    local h = getHumanizeValues()
    local now = tick()
    if now - lastAimTime > nextReaction then
        local mag = math.random() * (h.offsetMax - h.offsetMin) + h.offsetMin
        currentOffset = Vector3.new(
            (math.random() - 0.5) * mag,
            (math.random() - 0.5) * mag * 0.35,
            (math.random() - 0.5) * mag
        )
        nextReaction = math.random() * (h.reactionMax - h.reactionMin) + h.reactionMin
        lastAimTime = now
    end
    if math.random() < h.inconsistency then
        return basePos + currentOffset * 1.6
    end
    return basePos + currentOffset
end
local lastTrigger = 0
local function fireTrigger()
    local now = tick()
    if now - lastTrigger < Settings.TriggerDelay then return end
    lastTrigger = now
    pcall(function()
        if mouse1press then
            mouse1press()
            task.wait(0.015)
            mouse1release()
        else
            Mouse.Button1Down:Fire()
            task.wait(0.015)
            Mouse.Button1Up:Fire()
        end
    end)
end
table.insert(connections, RunService.RenderStepped:Connect(function()
    if not Running then return end
    local ok, err = pcall(function()
        local viewportSize = Camera.ViewportSize
        local center = Vector2.new(viewportSize.X / 2, viewportSize.Y / 2)
        local mousePos = Vector2.new(Mouse.X, Mouse.Y)
        local camPos = Camera.CFrame.Position
        if LocalPlayer.Character then
            rayParams.FilterDescendantsInstances = {LocalPlayer.Character}
        end
        FOVCircle.Visible = Settings.ESPEnabled
        if Settings.ESPEnabled then
            FOVCircle.Position = UDim2.new(0, center.X - FOV_RADIUS, 0, center.Y - FOV_RADIUS)
        end
        local closestAimPos = nil
        local closestDist = FOV_RADIUS
        local triggerTarget = false
        local targets = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                table.insert(targets, {char = plr.Character, name = plr.Name, display = plr.DisplayName, key = plr, isPlayer = true})
            end
        end
        for _, obj in ipairs(workspace:GetChildren()) do
            if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") and obj:FindFirstChild("Head") and obj:FindFirstChild("HumanoidRootPart") then
                local isPlayer = false
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr.Character == obj then isPlayer = true break end
                end
                if not isPlayer then
                    table.insert(targets, {char = obj, name = obj.Name, display = obj.Name, key = obj, isPlayer = false})
                end
            end
        end
        for _, target in ipairs(targets) do
            local char = target.char
            local rawName = target.name
            local key = target.key
            if ExcludedUsernames[string.lower(rawName)] then
                hideHighlight(key)
                for _, line in pairs(SkeletonLines[key] or {}) do line.Visible = false end
                if NameLabels[key] then NameLabels[key].Visible = false end
                hideHealth(key)
                continue
            end
            local hum = char:FindFirstChildOfClass("Humanoid")
            local head = char:FindFirstChild("Head")
            if not (hum and head and hum.Health > 0) then
                hideHighlight(key)
                if Settings.ESPEnabled then updateSkeleton(key, char) end
                if NameLabels[key] then NameLabels[key].Visible = false end
                hideHealth(key)
                continue
            end
            local headScreen, headVisible = Camera:WorldToViewportPoint(head.Position)
            if not headVisible or headScreen.Z <= 0 then
                hideHighlight(key)
                if Settings.ESPEnabled then updateSkeleton(key, char) end
                if NameLabels[key] then NameLabels[key].Visible = false end
                hideHealth(key)
                continue
            end
            local aimPos = getAimPosition(char, head)
            local aimClear = hasClearLOS(camPos, aimPos, char)
            if aimClear then
                local distToMouse = (Vector2.new(headScreen.X, headScreen.Y) - mousePos).Magnitude
                if distToMouse < closestDist then
                    closestDist = distToMouse
                    closestAimPos = aimPos
                end
                if distToMouse < 40 then
                    triggerTarget = true
                end
            end
            if Settings.ESPEnabled then
                ensureHighlight(key, char)
                initSkeleton(key)
                updateSkeleton(key, char)
                updateHealth(key, char, headScreen)
                if not NameLabels[key] then
                    NameLabels[key] = createNameLabel()
                end
                local nameLabel = NameLabels[key]
                nameLabel.Text = getDisplayName(target.isPlayer and target.key or rawName, target.isPlayer)
                nameLabel.Position = UDim2.new(0, headScreen.X, 0, headScreen.Y - 25)
                nameLabel.Visible = true
            else
                hideHighlight(key)
                for _, line in pairs(SkeletonLines[key] or {}) do line.Visible = false end
                if NameLabels[key] then NameLabels[key].Visible = false end
                hideHealth(key)
            end
        end
        if Settings.AimbotEnabled and HoldingRMB and closestAimPos then
            local humanAim = getHumanizedAim(closestAimPos)
            local targetCF = CFrame.new(Camera.CFrame.Position, humanAim)
            local lerpAmount = math.clamp(1 - Settings.AimSmoothness * 0.85, 0.08, 1)
            Camera.CFrame = Camera.CFrame:Lerp(targetCF, lerpAmount)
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
                Beam.LightEmission = 1
                Beam.Parent = workspace.Terrain
            end
            Att0.WorldPosition = Camera.CFrame.Position
            Att1.WorldPosition = humanAim
        else
            if Beam then
                Beam:Destroy()
                Att0:Destroy()
                Att1:Destroy()
                Beam, Att0, Att1 = nil, nil, nil
            end
        end
        if Settings.TriggerbotEnabled and triggerTarget then
            fireTrigger()
        end
    end)
    if not ok then
        warn("ESP loop error: " .. tostring(err))
    end
end))
table.insert(connections, UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        HoldingRMB = true
    end
end))
table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        HoldingRMB = false
    end
end))
print("🚀 ESP FIXED + LOADED")
print("Press Right Shift to open/close the menu")
print("Press End to fully close")
print("GUI parented to: " .. tostring(screenGui.Parent))
