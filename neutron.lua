local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Stats = game:GetService("Stats")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local IMAGE_URL = "rbxassetid://138823883244540"

local SCALE = 1
local screenResText = "0x0"

local function getScale()
    local vp = Camera.ViewportSize
    local diag = math.sqrt(vp.X * vp.X + vp.Y * vp.Y)
    local scale = diag / (1920 * 1.4)
    if scale < 1 then scale = 1 end
    if scale > 3.5 then scale = 3.5 end
    screenResText = string.format("%dx%d", math.floor(vp.X), math.floor(vp.Y))
    return scale
end

SCALE = getScale()
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() SCALE = getScale() end)

local Config = {
    Aura = {
        Enabled = false,
        Smoothness = 5,
        TargetName = "",
        TargetPart = "Torso"
    },
    TargetLock = {
        Enabled = false,
        DelayMs = 10,
        TargetPart = "Torso"
    },
    Trigger = {
        Enabled = false,
        TargetPart = "Torso",
        Delay = 0.1,
        VisibleCheck = false
    },
    ESP = {
        Enabled = false, Box = false, VisibleCheck = false, MaxDistance = 1000
    }
}

local ESPObjects = {}
local Open = true
local CompletelyClosed = false
local lastClickTime = 0
local isSwiping = false
local touchStart = nil
local playerList = {"None"}

-- Слушатели свайпа для TriggerBot
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        touchStart = input.Position
    end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if touchStart and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local dist = (input.Position - touchStart).Magnitude
        if dist > 10 then isSwiping = true end
    end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        isSwiping = false
        touchStart = nil
    end
end)

local function resolveTargetPart(char, targetName)
    if not char then return nil end
    if targetName == "Head" then return char:FindFirstChild("Head") end
    if targetName == "Torso" then
        return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
            or char:FindFirstChild("LowerTorso") or char:FindFirstChild("HumanoidRootPart")
    end
    return char:FindFirstChild(targetName)
end

local function isVisible(tc)
    if not tc or not LocalPlayer.Character then return false end
    local mc = LocalPlayer.Character
    local mh = mc:FindFirstChild("Head") or mc:FindFirstChild("HumanoidRootPart")
    if not mh then return false end
    local origin = mh.Position
    local pts = {}
    for _, n in ipairs({"Head","UpperTorso","Torso","LowerTorso","HumanoidRootPart"}) do
        local p = tc:FindFirstChild(n)
        if p then table.insert(pts, p.Position) end
    end
    if #pts == 0 then return false end
    local il = {LocalPlayer.Character, Camera, tc}
    local rp = RaycastParams.new()
    rp.FilterDescendantsInstances = il
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.IgnoreWater = true
    for _, tp in ipairs(pts) do
        if Workspace:Raycast(origin, tp - origin, rp) == nil then return true end
    end
    return false
end

local function createESP(player)
    if player == LocalPlayer then return end
    if ESPObjects[player] then return end
    local d = {}
    d.Box = Drawing.new("Square")
    d.Box.Thickness = math.max(1, 1.5*SCALE)
    d.Box.Color = Color3.fromRGB(255,255,255)
    d.Box.Filled = false
    d.Box.Transparency = 1
    d.Box.Visible = false
    ESPObjects[player] = d
end

local function removeESP(player)
    local o = ESPObjects[player]
    if not o then return end
    for k, v in pairs(o) do pcall(function() v:Remove() end) end
    ESPObjects[player] = nil
end

local function getBodyFrame(char)
    local h = char:FindFirstChild("Head")
    local r = char:FindFirstChild("HumanoidRootPart")
    if not h or not r then return nil end
    local hp, hon = Camera:WorldToViewportPoint(h.Position)
    if not hon then return nil end
    local lowY = nil
    for _, n in ipairs({"LeftFoot","RightFoot","LeftLowerLeg","RightLowerLeg","LeftLeg","RightLeg","LowerTorso","Torso","HumanoidRootPart"}) do
        local p = char:FindFirstChild(n)
        if p then
            local sp, on = Camera:WorldToViewportPoint(p.Position)
            if on and (lowY == nil or sp.Y > lowY) then lowY = sp.Y end
        end
    end
    if not lowY then
        local sp, on = Camera:WorldToViewportPoint(r.Position)
        if on then lowY = sp.Y else return nil end
    end
    local hgt = math.abs(lowY - hp.Y)
    if hgt < 4 then hgt = 6*SCALE end
    local w = hgt * 0.55
    local cx = hp.X
    return {top = Vector2.new(cx - w/2, hp.Y), bottom = Vector2.new(cx + w/2, hp.Y + hgt)}
end

local function updateESP()
    for p, o in pairs(ESPObjects) do
        if not Config.ESP.Enabled or not o.Box then 
            if o.Box then o.Box.Visible = false end
            continue 
        end
        local c = p.Character
        if not c then if o.Box then o.Box.Visible = false end; continue end
        local r = c:FindFirstChild("HumanoidRootPart")
        local hum = c:FindFirstChildOfClass("Humanoid")
        if not r or not hum or hum.Health <= 0 then if o.Box then o.Box.Visible = false end; continue end
        local dist = (Camera.CFrame.Position - r.Position).Magnitude
        if dist > Config.ESP.MaxDistance then if o.Box then o.Box.Visible = false end; continue end
        
        local f = getBodyFrame(c)
        if f then
            if Config.ESP.VisibleCheck then
                o.Box.Color = isVisible(c) and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(255, 0, 0)
            else
                o.Box.Color = Color3.fromRGB(255, 255, 255)
            end
            if Config.ESP.Box then
                o.Box.Size = Vector2.new(f.bottom.X - f.top.X, f.bottom.Y - f.top.Y)
                o.Box.Position = f.top
                o.Box.Visible = true
            else o.Box.Visible = false end
        else o.Box.Visible = false end
    end
end

-- Trigger Bot Logic (через TakeDamage)
local function doTriggerBot()
    if not Config.Trigger.Enabled then return end
    if isSwiping then return end
    if os.clock() - lastClickTime < Config.Trigger.Delay then return end
    
    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    for _, p in pairs(Players:GetPlayers()) do
        if p == LocalPlayer then continue end
        local c = p.Character
        if not c then continue end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        
        local part = resolveTargetPart(c, Config.Trigger.TargetPart)
        if not part then continue end
        
        if Config.Trigger.VisibleCheck and not isVisible(c) then continue end
        
        local sp, on = Camera:WorldToViewportPoint(part.Position)
        if not on then continue end
        
        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
        if d <= 50 then 
            if hum.Health > 0 then
                hum:TakeDamage(5)
            end
            lastClickTime = os.clock()
            break
        end
    end
end

-- Aura Aim Logic
local function doAuraAim()
    if not Config.Aura.Enabled then return end
    if Config.Aura.TargetName == "" or Config.Aura.TargetName == "None" then return end
    
    local targetPlayer = Players:FindFirstChild(Config.Aura.TargetName)
    if not targetPlayer then return end
    
    local char = targetPlayer.Character
    if not char then return end
    
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    
    local targetPart = resolveTargetPart(char, Config.Aura.TargetPart)
    if not targetPart then return end
    
    local currentCF = Camera.CFrame
    local targetCF = CFrame.new(currentCF.Position, targetPart.Position)
    
    local la = math.clamp(1.0 - (Config.Aura.Smoothness * 0.1), 0.05, 1)
    Camera.CFrame = currentCF:Lerp(targetCF, la)
end

-- Target Lock Logic (3 стада)
local function doTargetLock()
    if not Config.TargetLock.Enabled then return end
    
    local myPos = Camera.CFrame.Position
    local closestPart = nil
    local closestDist = 0.84 -- 3 стада = 0.84 метра
    
    for _, p in pairs(Players:GetPlayers()) do
        if p == LocalPlayer then continue end
        local c = p.Character
        if not c then continue end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        
        local part = resolveTargetPart(c, Config.TargetLock.TargetPart)
        if not part then continue end
        
        local dist = (myPos - part.Position).Magnitude
        if dist <= 0.84 and dist < closestDist then
            closestDist = dist
            closestPart = part
        end
    end
    
    if closestPart then
        local currentCF = Camera.CFrame
        local targetCF = CFrame.new(currentCF.Position, closestPart.Position)
        
        -- Задержка (чем больше мс, тем меньше скорость наводки)
        local delay = math.clamp(Config.TargetLock.DelayMs, 5, 400)
        local lerpFactor = 1.0 / (delay / 10.0)
        lerpFactor = math.clamp(lerpFactor, 0.05, 1.0)
        
        Camera.CFrame = currentCF:Lerp(targetCF, lerpFactor)
    end
end

local function updatePlayerList()
    local tempList = {"None"}
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            table.insert(tempList, p.Name)
        end
    end
    playerList = tempList
end

-- Поток обновления списка игроков каждые 2 минуты
task.spawn(function()
    while not CompletelyClosed do
        updatePlayerList()
        task.wait(120) -- 2 минуты
    end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "Neutron"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")

local CLR_BG = Color3.fromRGB(15, 15, 15)
local CLR_TOP = Color3.fromRGB(25, 25, 25)
local CLR_TAB_BG = Color3.fromRGB(20, 20, 20)
local CLR_ELEM = Color3.fromRGB(30, 30, 30)
local CLR_TOGGLE_OFF = Color3.fromRGB(50, 50, 50)
local CLR_TOGGLE_ON = Color3.fromRGB(200, 200, 200)
local CLR_TEXT = Color3.fromRGB(230, 230, 230)
local CLR_TEXT_DARK = Color3.fromRGB(150, 150, 150)
local CLR_ACCENT = Color3.fromRGB(255, 255, 255)

local ToggleBtn = Instance.new("ImageButton")
ToggleBtn.Size = UDim2.new(0, 46, 0, 46)
ToggleBtn.Position = UDim2.new(0, 12, 0.4, 0)
ToggleBtn.BackgroundColor3 = CLR_BG
ToggleBtn.BorderSizePixel = 0
ToggleBtn.Image = IMAGE_URL
ToggleBtn.ScaleType = Enum.ScaleType.Fit
ToggleBtn.AutoButtonColor = false
ToggleBtn.Active = true
ToggleBtn.Parent = ScreenGui

local tbCorner = Instance.new("UICorner")
tbCorner.CornerRadius = UDim.new(1,0)
tbCorner.Parent = ToggleBtn
local tbStroke = Instance.new("UIStroke")
tbStroke.Color = CLR_ACCENT
tbStroke.Thickness = 1.5
tbStroke.Transparency = 0.5
tbStroke.Parent = ToggleBtn

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 260, 0, 360)
Main.Position = UDim2.new(0.5, -130, 0.5, -180)
Main.BackgroundColor3 = CLR_BG
Main.BorderSizePixel = 0
Main.Active = true
Main.ClipsDescendants = true
Main.Parent = ScreenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0,12)
mainCorner.Parent = Main
local mainStroke = Instance.new("UIStroke")
mainStroke.Color = CLR_ACCENT
mainStroke.Thickness = 1
mainStroke.Transparency = 0.7
mainStroke.Parent = Main

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 42)
TopBar.BackgroundColor3 = CLR_TOP
TopBar.BorderSizePixel = 0
TopBar.Active = true
TopBar.Parent = Main

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0,12)
topCorner.Parent = TopBar
local topFix = Instance.new("Frame")
topFix.Size = UDim2.new(1, 0, 0, 14)
topFix.Position = UDim2.new(0, 0, 1, -14)
topFix.BackgroundColor3 = CLR_TOP
topFix.BorderSizePixel = 0
topFix.Parent = TopBar

local TopIcon = Instance.new("ImageLabel")
TopIcon.Size = UDim2.new(0, 26, 0, 26)
TopIcon.Position = UDim2.new(0, 10, 0.5, -13)
TopIcon.BackgroundTransparency = 1
TopIcon.Image = IMAGE_URL
TopIcon.ScaleType = Enum.ScaleType.Fit
TopIcon.Parent = TopBar

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -160, 1, 0)
Title.Position = UDim2.new(0, 42, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "NEUTRON"
Title.TextColor3 = CLR_ACCENT
Title.TextSize = 15
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -36, 0.5, -15)
CloseBtn.BackgroundTransparency = 1
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255,90,90)
CloseBtn.TextSize = 24
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = TopBar

local MinimizeBtn = Instance.new("TextButton")
MinimizeBtn.Size = UDim2.new(0, 30, 0, 30)
MinimizeBtn.Position = UDim2.new(1, -84, 0.5, -15)
MinimizeBtn.BackgroundTransparency = 1
MinimizeBtn.BorderSizePixel = 0
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = CLR_TEXT_DARK
MinimizeBtn.TextSize = 24
MinimizeBtn.Font = Enum.Font.GothamBold
MinimizeBtn.AutoButtonColor = false
MinimizeBtn.Parent = TopBar

local TabsFrame = Instance.new("Frame")
TabsFrame.Size = UDim2.new(0, 72, 1, -50)
TabsFrame.Position = UDim2.new(0, 6, 0, 46)
TabsFrame.BackgroundColor3 = CLR_TAB_BG
TabsFrame.BorderSizePixel = 0
TabsFrame.Parent = Main

local tabsCorner = Instance.new("UICorner")
tabsCorner.CornerRadius = UDim.new(0,8)
tabsCorner.Parent = TabsFrame

local TabsList = Instance.new("UIListLayout")
TabsList.Padding = UDim.new(0, 4)
TabsList.SortOrder = Enum.SortOrder.LayoutOrder
TabsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabsList.Parent = TabsFrame

local TabsPad = Instance.new("UIPadding")
TabsPad.PaddingTop = UDim.new(0, 8)
TabsPad.Parent = TabsFrame

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -88, 1, -50)
Content.Position = UDim2.new(0, 82, 0, 46)
Content.BackgroundTransparency = 1
Content.ClipsDescendants = true
Content.Parent = Main

local btnDragging, btnDragStart, btnStartPos, btnMoved = false, nil, nil, false

local function btnUpdateDrag(input)
    local delta = input.Position - btnDragStart
    if math.abs(delta.X) > 5 or math.abs(delta.Y) > 5 then btnMoved = true end
    ToggleBtn.Position = UDim2.new(btnStartPos.X.Scale, btnStartPos.X.Offset + delta.X, btnStartPos.Y.Scale, btnStartPos.Y.Offset + delta.Y)
end

ToggleBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        btnDragging = true; btnMoved = false; btnDragStart = input.Position; btnStartPos = ToggleBtn.Position
    end
end)
ToggleBtn.InputChanged:Connect(function(input)
    if btnDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then btnUpdateDrag(input) end
end)
ToggleBtn.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then btnDragging = false end
end)
UserInputService.InputChanged:Connect(function(input)
    if btnDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then btnUpdateDrag(input) end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then btnDragging = false end
end)

local menuDragging, menuDragStart, menuStartPos = false, nil, nil

TopBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        menuDragging = true; menuDragStart = input.Position; menuStartPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if menuDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - menuDragStart
        Main.Position = UDim2.new(menuStartPos.X.Scale, menuStartPos.X.Offset + delta.X, menuStartPos.Y.Scale, menuStartPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then menuDragging = false end
end)

local function makeTab(name)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 34); btn.BackgroundColor3 = CLR_ELEM; btn.BorderSizePixel = 0
    btn.Text = name; btn.TextColor3 = CLR_TEXT_DARK; btn.TextSize = 13; btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false; btn.Parent = TabsFrame
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = btn
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0); page.BackgroundTransparency = 1; page.BorderSizePixel = 0
    page.ScrollBarThickness = 3; page.ScrollBarImageColor3 = CLR_ACCENT
    page.CanvasSize = UDim2.new(0, 0, 0, 0); page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false; page.Parent = Content
    local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 5); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = page
    local pd = Instance.new("UIPadding"); pd.PaddingTop = UDim.new(0, 4); pd.PaddingRight = UDim.new(0, 6); pd.PaddingBottom = UDim.new(0, 4); pd.Parent = page
    return {Button = btn, Page = page}
end

local Aura = makeTab("AURA")
local Visual = makeTab("ESP")
local Info = makeTab("INFO")
local allTabs = {Aura, Visual, Info}

local function selectTab(tab)
    for _, t in pairs(allTabs) do
        t.Page.Visible = false
        TweenService:Create(t.Button, TweenInfo.new(0.15), { BackgroundColor3 = CLR_ELEM, TextColor3 = CLR_TEXT_DARK }):Play()
    end
    tab.Page.Visible = true
    TweenService:Create(tab.Button, TweenInfo.new(0.15), { BackgroundColor3 = CLR_TOGGLE_ON, TextColor3 = CLR_BG }):Play()
end

Aura.Button.MouseButton1Click:Connect(function() selectTab(Aura) end)
Visual.Button.MouseButton1Click:Connect(function() selectTab(Visual) end)
Info.Button.MouseButton1Click:Connect(function() selectTab(Info) end)
selectTab(Aura)

local function addToggle(parent, text, default, callback)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 34); holder.BackgroundColor3 = CLR_ELEM; holder.BorderSizePixel = 0; holder.Parent = parent
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0,6); hc.Parent = holder
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0); lbl.Position = UDim2.new(0, 10, 0, 0); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = CLR_TEXT; lbl.TextSize = 12; lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = holder
    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.new(0, 40, 0, 20); toggle.Position = UDim2.new(1, -50, 0.5, -10)
    toggle.BackgroundColor3 = CLR_TOGGLE_OFF; toggle.BorderSizePixel = 0; toggle.Text = ""; toggle.AutoButtonColor = false; toggle.Parent = holder
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1,0); tc.Parent = toggle
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16); knob.Position = UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = CLR_TEXT; knob.BorderSizePixel = 0; knob.Parent = toggle
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1,0); kc.Parent = knob
    local state = default or false
    local function refresh()
        if state then
            TweenService:Create(toggle, TweenInfo.new(0.15), { BackgroundColor3 = CLR_TOGGLE_ON }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), { Position = UDim2.new(1, -18, 0.5, -8), BackgroundColor3 = CLR_BG }):Play()
        else
            TweenService:Create(toggle, TweenInfo.new(0.15), { BackgroundColor3 = CLR_TOGGLE_OFF }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), { Position = UDim2.new(0, 2, 0.5, -8), BackgroundColor3 = CLR_TEXT }):Play()
        end
    end
    refresh()
    toggle.MouseButton1Click:Connect(function()
        state = not state; refresh(); if callback then callback(state) end
    end)
end

local function addSlider(parent, text, max, min, default, step, callback)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 48); holder.BackgroundColor3 = CLR_ELEM; holder.BorderSizePixel = 0; holder.Parent = parent
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0,6); hc.Parent = holder
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 20); lbl.Position = UDim2.new(0, 10, 0, 4); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = CLR_TEXT; lbl.TextSize = 12; lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = holder
    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(0, 50, 0, 20); valLbl.Position = UDim2.new(1, -56, 0, 4); valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(default); valLbl.TextColor3 = CLR_ACCENT; valLbl.TextSize = 12; valLbl.Font = Enum.Font.GothamBold
    valLbl.TextXAlignment = Enum.TextXAlignment.Right; valLbl.Parent = holder
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -20, 0, 6); bar.Position = UDim2.new(0, 10, 0, 30)
    bar.BackgroundColor3 = CLR_TOGGLE_OFF; bar.BorderSizePixel = 0; bar.Parent = holder
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1,0); bc.Parent = bar
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0); fill.BackgroundColor3 = CLR_ACCENT; fill.BorderSizePixel = 0; fill.Parent = bar
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1,0); fc.Parent = fill
    local drag = false
    local function upd(input)
        local rel = math.clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local cur = math.floor((min + (max - min) * rel) / step + 0.5) * step
        valLbl.Text = tostring(cur); fill.Size = UDim2.new(rel, 0, 1, 0); if callback then callback(cur) end
    end
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then drag = true; upd(input) end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then upd(input) end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then drag = false end
    end)
end

local function addDropdown(parent, text, options, callback)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 34); holder.BackgroundColor3 = CLR_ELEM; holder.BorderSizePixel = 0; holder.ClipsDescendants = true; holder.Parent = parent
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0,6); hc.Parent = holder
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 34); btn.BackgroundTransparency = 1; btn.Text = text .. ": " .. options[1]
    btn.TextColor3 = CLR_TEXT; btn.TextSize = 12; btn.Font = Enum.Font.Gotham; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.Parent = holder
    local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 10); pad.Parent = btn
    local open = false
    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, -10, 0, 0); list.Position = UDim2.new(0, 5, 0, 34)
    list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 3
    list.CanvasSize = UDim2.new(0, 0, 0, #options * 26); list.Visible = false; list.Parent = holder
    
    local function rebuild(newOptions)
        list:ClearAllChildren()
        for i, opt in ipairs(newOptions) do
            local ob = Instance.new("TextButton")
            ob.Size = UDim2.new(1, 0, 0, 24); ob.Position = UDim2.new(0, 0, 0, (i - 1) * 26)
            ob.BackgroundColor3 = CLR_TOP; ob.BorderSizePixel = 0; ob.Text = opt; ob.TextColor3 = CLR_TEXT_DARK; ob.TextSize = 11; ob.Font = Enum.Font.Gotham; ob.Parent = list
            local oc = Instance.new("UICorner"); oc.CornerRadius = UDim.new(0,6); oc.Parent = ob
            ob.MouseButton1Click:Connect(function()
                btn.Text = text .. ": " .. opt; open = false; holder.Size = UDim2.new(1, 0, 0, 34); list.Visible = false
                if callback then callback(opt) end
            end)
        end
    end
    
    rebuild(options)
    
    btn.MouseButton1Click:Connect(function()
        open = not open
        holder.Size = open and UDim2.new(1, 0, 0, 34 + math.min(#options * 26, 150)) or UDim2.new(1, 0, 0, 34)
        list.Size = UDim2.new(1, -10, 0, math.min(#options * 26, 150))
        list.Visible = open
    end)
    
    return {Holder = holder, Button = btn, List = list, Rebuild = rebuild}
end

-- AURA (Aim + Lock)
addToggle(Aura.Page, "Aura Aim", false, function(s) Config.Aura.Enabled = s end)
addSlider(Aura.Page, "Aim Smoothness", 10, 1, 5, 1, function(v) Config.Aura.Smoothness = v end)
local auraDropdown = addDropdown(Aura.Page, "Aim Target Player", playerList, function(v) Config.Aura.TargetName = v end)
addDropdown(Aura.Page, "Aim Target Part", {"Torso", "Head"}, function(v) Config.Aura.TargetPart = v end)

addToggle(Aura.Page, "Target Lock (3 studs)", false, function(s) Config.TargetLock.Enabled = s end)
addSlider(Aura.Page, "Lock Delay (ms)", 400, 5, 10, 2, function(v) Config.TargetLock.DelayMs = v end)
addDropdown(Aura.Page, "Lock Target Part", {"Torso", "Head"}, function(v) Config.TargetLock.TargetPart = v end)

addToggle(Aura.Page, "Trigger Bot", false, function(s) Config.Trigger.Enabled = s end)
addToggle(Aura.Page, "Trigger Visible Check", false, function(s) Config.Trigger.VisibleCheck = s end)
addSlider(Aura.Page, "Trigger Delay (ms)", 500, 10, 100, 10, function(v) Config.Trigger.Delay = v / 1000 end)
addDropdown(Aura.Page, "Trigger Target Part", {"Torso", "Head"}, function(v) Config.Trigger.TargetPart = v end)

-- ESP
addToggle(Visual.Page, "ESP Enabled", false, function(s) Config.ESP.Enabled = s end)
addToggle(Visual.Page, "ESP Box", false, function(s) Config.ESP.Box = s end)
addToggle(Visual.Page, "ESP Visible Check", false, function(s) Config.ESP.VisibleCheck = s end)

-- INFO
local InfoHolder = Instance.new("Frame")
InfoHolder.Size = UDim2.new(1, 0, 0, 96); InfoHolder.BackgroundColor3 = CLR_ELEM; InfoHolder.BorderSizePixel = 0; InfoHolder.Parent = Info.Page
local ihc = Instance.new("UICorner"); ihc.CornerRadius = UDim.new(0,6); ihc.Parent = InfoHolder
local InfoTitle = Instance.new("TextLabel")
InfoTitle.Size = UDim2.new(1, -20, 0, 18); InfoTitle.Position = UDim2.new(0, 10, 0, 6); InfoTitle.BackgroundTransparency = 1
InfoTitle.Text = "Info:"; InfoTitle.TextColor3 = CLR_TEXT; InfoTitle.TextSize = 12; InfoTitle.Font = Enum.Font.Gotham; InfoTitle.TextXAlignment = Enum.TextXAlignment.Left; InfoTitle.Parent = InfoHolder
local ResLbl = Instance.new("TextLabel")
ResLbl.Size = UDim2.new(1, -20, 0, 20); ResLbl.Position = UDim2.new(0, 10, 0, 26); ResLbl.BackgroundTransparency = 1
ResLbl.Text = "Resolution:"; ResLbl.TextColor3 = CLR_TEXT_DARK; ResLbl.TextSize = 12; ResLbl.Font = Enum.Font.Gotham; ResLbl.TextXAlignment = Enum.TextXAlignment.Left; ResLbl.Parent = InfoHolder
local ResValue = Instance.new("TextLabel")
ResValue.Size = UDim2.new(0, 100, 0, 20); ResValue.Position = UDim2.new(1, -110, 0, 26); ResValue.BackgroundTransparency = 1
ResValue.Text = "0x0"; ResValue.TextColor3 = CLR_ACCENT; ResValue.TextSize = 12; ResValue.Font = Enum.Font.GothamBold; ResValue.TextXAlignment = Enum.TextXAlignment.Right; ResValue.Parent = InfoHolder
local FpsLbl = Instance.new("TextLabel")
FpsLbl.Size = UDim2.new(1, -20, 0, 20); FpsLbl.Position = UDim2.new(0, 10, 0, 46); FpsLbl.BackgroundTransparency = 1
FpsLbl.Text = "FPS:"; FpsLbl.TextColor3 = CLR_TEXT_DARK; FpsLbl.TextSize = 12; FpsLbl.Font = Enum.Font.Gotham; FpsLbl.TextXAlignment = Enum.TextXAlignment.Left; FpsLbl.Parent = InfoHolder
local FpsValue = Instance.new("TextLabel")
FpsValue.Size = UDim2.new(0, 100, 0, 20); FpsValue.Position = UDim2.new(1, -110, 0, 46); FpsValue.BackgroundTransparency = 1
FpsValue.Text = "0"; FpsValue.TextColor3 = CLR_ACCENT; FpsValue.TextSize = 12; FpsValue.Font = Enum.Font.GothamBold; FpsValue.TextXAlignment = Enum.TextXAlignment.Right; FpsValue.Parent = InfoHolder
local PingLbl = Instance.new("TextLabel")
PingLbl.Size = UDim2.new(1, -20, 0, 20); PingLbl.Position = UDim2.new(0, 10, 0, 66); PingLbl.BackgroundTransparency = 1
PingLbl.Text = "Ping:"; PingLbl.TextColor3 = CLR_TEXT_DARK; PingLbl.TextSize = 12; PingLbl.Font = Enum.Font.Gotham; PingLbl.TextXAlignment = Enum.TextXAlignment.Left; PingLbl.Parent = InfoHolder
local PingValue = Instance.new("TextLabel")
PingValue.Size = UDim2.new(0, 100, 0, 20); PingValue.Position = UDim2.new(1, -110, 0, 66); PingValue.BackgroundTransparency = 1
PingValue.Text = "0 ms"; PingValue.TextColor3 = CLR_ACCENT; PingValue.TextSize = 12; PingValue.Font = Enum.Font.GothamBold; PingValue.TextXAlignment = Enum.TextXAlignment.Right; PingValue.Parent = InfoHolder

local fpsFrames = 0
local fpsTime = os.clock()
local fpsCurrent = 0

RunService.RenderStepped:Connect(function()
    fpsFrames = fpsFrames + 1
    local now = os.clock()
    if now - fpsTime >= 1 then
        fpsCurrent = fpsFrames
        fpsFrames = 0
        fpsTime = now
    end
end)

local function getPing()
    local ok, ping = pcall(function() return LocalPlayer:GetNetworkPing() end)
    if ok and ping and ping > 0 then return math.floor(ping * 1000) end
    local ok2, val = pcall(function()
        local ss = Stats.Network.ServerStatsItem
        if ss and ss["Data Ping"] then return math.floor(ss["Data Ping"]:GetValue()) end
    end)
    if ok2 and type(val) == "number" then return val end
    return 0
end

task.spawn(function()
    while not CompletelyClosed do
        ResValue.Text = screenResText
        FpsValue.Text = tostring(fpsCurrent)
        local ping = getPing()
        if ping > 0 then PingValue.Text = tostring(ping) .. " ms" else PingValue.Text = "--" end
        task.wait(0.5)
    end
end)

local function setOpen(state)
    Open = state
    if state then
        Main.Visible = true
        Main.Size = UDim2.new(0, 0, 0, 0)
        TweenService:Create(Main, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 260, 0, 360) }):Play()
    else
        local t = TweenService:Create(Main, TweenInfo.new(0.15), { Size = UDim2.new(0, 0, 0, 0) })
        t:Play()
        t.Completed:Connect(function() Main.Visible = false end)
    end
end

local function fullyClose()
    CompletelyClosed = true
    Open = false
    local t = TweenService:Create(Main, TweenInfo.new(0.15), { Size = UDim2.new(0, 0, 0, 0) })
    t:Play()
    t.Completed:Connect(function()
        Main.Visible = false
        if ToggleBtn then ToggleBtn.Visible = false end
        Config.ESP.Enabled = false
        Config.Aura.Enabled = false
        Config.TargetLock.Enabled = false
        Config.Trigger.Enabled = false
        for _, obj in pairs(ESPObjects) do if obj.Box then obj.Box.Visible = false end end
    end)
end

setOpen(true)

ToggleBtn.MouseButton1Click:Connect(function()
    if CompletelyClosed then return end
    if not btnMoved then setOpen(not Open) end
end)
MinimizeBtn.MouseButton1Click:Connect(function()
    if CompletelyClosed then return end
    setOpen(false)
end)
MinimizeBtn.MouseEnter:Connect(function() MinimizeBtn.TextColor3 = CLR_ACCENT end)
MinimizeBtn.MouseLeave:Connect(function() MinimizeBtn.TextColor3 = CLR_TEXT_DARK end)
CloseBtn.MouseButton1Click:Connect(function() fullyClose() end)
CloseBtn.MouseEnter:Connect(function() CloseBtn.TextColor3 = Color3.fromRGB(255,30,30) end)
CloseBtn.MouseLeave:Connect(function() CloseBtn.TextColor3 = Color3.fromRGB(255,90,90) end)

for _, player in pairs(Players:GetPlayers()) do createESP(player) end
Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(removeESP)

RunService.RenderStepped:Connect(function()
    if CompletelyClosed then return end
    updateESP()
    doTriggerBot()
    doAuraAim()
    doTargetLock()
    if auraDropdown and auraDropdown.Rebuild and #playerList > 0 then
        -- Пересборка списка игроков в фоне (чтобы обновлялись ники)
        if auraDropdown.List:FindFirstChild("TextButton") == nil then
            auraDropdown.Rebuild(playerList)
        end
    end
end)

print("NEUTRON loaded!")
