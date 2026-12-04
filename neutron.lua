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

local Open = true
local CompletelyClosed = false

-- === НАСТРОЙКИ ЧИТА ===
local HeartPerKillEnabled = false
local HeartsPerKill = 1
local MaxHealthCap = 99999

-- ESP
local ESP = {
    Enabled = false,
    Box = false,
    VisibleCheck = false
}
local ESPObjects = {}

-- Функция добавления сердца
local function AddHeart()
    if not HeartPerKillEnabled then return end
    local char = LocalPlayer.Character
    if char and char:FindFirstChildOfClass("Humanoid") then
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid.Health > 0 and humanoid.MaxHealth < MaxHealthCap then
            humanoid.MaxHealth = humanoid.MaxHealth + HeartsPerKill
            humanoid.Health = humanoid.Health + HeartsPerKill
        end
    end
end

-- Отслеживание убийств
local function SetupCharacter(char)
    local rootPart = char:WaitForChild("HumanoidRootPart")
    
    local function checkKill(victimChar)
        local victimHum = victimChar:FindFirstChildOfClass("Humanoid")
        local victimRoot = victimChar:FindFirstChild("HumanoidRootPart")
        
        if victimHum and victimRoot then
            victimHum.Died:Connect(function()
                if rootPart and (rootPart.Position - victimRoot.Position).Magnitude < 50 then
                    task.wait(0.1)
                    AddHeart()
                end
            end)
        end
    end

    for _, otherPlr in pairs(Players:GetPlayers()) do
        if otherPlr ~= LocalPlayer then
            otherPlr.CharacterAdded:Connect(checkKill)
            if otherPlr.Character then checkKill(otherPlr.Character) end
        end
    end
    
    Players.PlayerAdded:Connect(function(plr)
        plr.CharacterAdded:Connect(checkKill)
    end)
    
    for _, v in pairs(Workspace:GetChildren()) do
        if v:FindFirstChild("Humanoid") and v:FindFirstChild("HumanoidRootPart") and v ~= char then
            local botHum = v:FindFirstChild("Humanoid")
            local botRoot = v:FindFirstChild("HumanoidRootPart")
            botHum.Died:Connect(function()
                if rootPart and (rootPart.Position - botRoot.Position).Magnitude < 50 then
                    AddHeart()
                end
            end)
        end
    end
end

if LocalPlayer.Character then SetupCharacter(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(SetupCharacter)


-- === ФУНКЦИИ ESP ===
local function createESP(player)
    if player == LocalPlayer then return end
    if ESPObjects[player] then return end
    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Filled = false
    box.Visible = false
    ESPObjects[player] = {Box = box}
end

local function removeESP(player)
    local o = ESPObjects[player]
    if o and o.Box then
        pcall(function() o.Box:Remove() end)
    end
    ESPObjects[player] = nil
end

local function isVisible(targetChar)
    if not targetChar or not LocalPlayer.Character then return false end
    local myHead = LocalPlayer.Character:FindFirstChild("Head")
    if not myHead then return false end
    
    local parts = {"Head", "UpperTorso", "Torso", "LowerTorso", "HumanoidRootPart"}
    local ignore = {LocalPlayer.Character, targetChar, Camera}
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = ignore
    params.FilterType = Enum.RaycastFilterType.Exclude
    
    for _, name in ipairs(parts) do
        local p = targetChar:FindFirstChild(name)
        if p then
            local res = Workspace:Raycast(myHead.Position, p.Position - myHead.Position, params)
            if not res then return true end
        end
    end
    return false
end

local function getBodyFrame(char)
    local head = char:FindFirstChild("Head")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not head or not root then return nil end
    
    local hp, hon = Camera:WorldToViewportPoint(head.Position)
    if not hon then return nil end
    
    local lowY = nil
    for _, n in ipairs({"LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "HumanoidRootPart"}) do
        local p = char:FindFirstChild(n)
        if p then
            local sp, on = Camera:WorldToViewportPoint(p.Position)
            if on and (not lowY or sp.Y > lowY) then lowY = sp.Y end
        end
    end
    
    if not lowY then
        local sp, on = Camera:WorldToViewportPoint(root.Position)
        if on then lowY = sp.Y else return nil end
    end
    
    local height = math.abs(lowY - hp.Y)
    if height < 4 then height = 6 end
    local width = height * 0.55
    return {top = Vector2.new(hp.X - width/2, hp.Y), bottom = Vector2.new(hp.X + width/2, hp.Y + height)}
end

local function updateESP()
    for p, o in pairs(ESPObjects) do
        if not ESP.Enabled or not ESP.Box then
            o.Box.Visible = false
            continue
        end
        local c = p.Character
        if not c then o.Box.Visible = false; continue end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then o.Box.Visible = false; continue end
        
        local f = getBodyFrame(c)
        if f then
            o.Box.Size = Vector2.new(f.bottom.X - f.top.X, f.bottom.Y - f.top.Y)
            o.Box.Position = f.top
            
            if ESP.VisibleCheck then
                if isVisible(c) then
                    o.Box.Color = Color3.fromRGB(0, 255, 0) -- Зеленый (видно)
                else
                    o.Box.Color = Color3.fromRGB(255, 0, 0) -- Красный (за стеной)
                end
            else
                o.Box.Color = Color3.fromRGB(255, 255, 255) -- Белый
            end
            o.Box.Visible = true
        else
            o.Box.Visible = false
        end
    end
end

for _, plr in pairs(Players:GetPlayers()) do createESP(plr) end
Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(removeESP)


-- Цвета
local CLR_BG = Color3.fromRGB(15, 15, 15)
local CLR_TOP = Color3.fromRGB(25, 25, 25)
local CLR_TAB_BG = Color3.fromRGB(20, 20, 20)
local CLR_ELEM = Color3.fromRGB(30, 30, 30)
local CLR_TOGGLE_ON = Color3.fromRGB(200, 200, 200)
local CLR_TEXT = Color3.fromRGB(230, 230, 230)
local CLR_TEXT_DARK = Color3.fromRGB(150, 150, 150)
local CLR_ACCENT = Color3.fromRGB(255, 255, 255)

-- Главный ScreenGui
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "Neutron"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")

-- Кнопка-иконка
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

-- Главное окно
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

-- Верхняя панель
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
Title.Text = "NEUTRON HEART PER KILL"
Title.TextColor3 = CLR_ACCENT
Title.TextSize = 12
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

-- Кнопки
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

-- Контент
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

-- Логика перетаскивания кнопки
local btnDragging = false
local btnDragStart = nil
local btnStartPos = nil
local btnMoved = false

local function btnUpdateDrag(input)
    local delta = input.Position - btnDragStart
    if math.abs(delta.X) > 5 or math.abs(delta.Y) > 5 then btnMoved = true end
    ToggleBtn.Position = UDim2.new(
        btnStartPos.X.Scale, btnStartPos.X.Offset + delta.X,
        btnStartPos.Y.Scale, btnStartPos.Y.Offset + delta.Y
    )
end

ToggleBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        btnDragging = true; btnMoved = false
        btnDragStart = input.Position; btnStartPos = ToggleBtn.Position
    end
end)
ToggleBtn.InputChanged:Connect(function(input)
    if btnDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then btnUpdateDrag(input) end
end)
ToggleBtn.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then btnDragging = false end
end)
UserInputService.InputChanged:Connect(function(input)
    if btnDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then btnUpdateDrag(input) end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then btnDragging = false end
end)

-- Логика перетаскивания меню
local menuDragging = false
local menuDragStart = nil
local menuStartPos = nil

TopBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        menuDragging = true
        menuDragStart = input.Position
        menuStartPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if menuDragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - menuDragStart
        Main.Position = UDim2.new(
            menuStartPos.X.Scale, menuStartPos.X.Offset + delta.X,
            menuStartPos.Y.Scale, menuStartPos.Y.Offset + delta.Y
        )
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then menuDragging = false end
end)

-- Создание вкладки
local function makeTab(name)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 34)
    btn.BackgroundColor3 = CLR_ELEM
    btn.BorderSizePixel = 0
    btn.Text = name
    btn.TextColor3 = CLR_TEXT_DARK
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false
    btn.Parent = TabsFrame
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0,6)
    c.Parent = btn
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = CLR_ACCENT
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.Parent = Content
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, 5)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = page
    local pd = Instance.new("UIPadding")
    pd.PaddingTop = UDim.new(0, 4)
    pd.PaddingRight = UDim.new(0, 6)
    pd.PaddingBottom = UDim.new(0, 4)
    pd.Parent = page
    return {Button = btn, Page = page}
end

-- Функция создания галочки
local function addToggle(parent, text, default, callback)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, 0, 0, 34)
    holder.BackgroundColor3 = CLR_ELEM
    holder.BorderSizePixel = 0
    holder.Parent = parent
    local hc = Instance.new("UICorner")
    hc.CornerRadius = UDim.new(0,6)
    hc.Parent = holder
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = CLR_TEXT
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = holder
    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.new(0, 40, 0, 20)
    toggle.Position = UDim2.new(1, -50, 0.5, -10)
    toggle.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
    toggle.BorderSizePixel = 0
    toggle.Text = ""
    toggle.AutoButtonColor = false
    toggle.Parent = holder
    local tc = Instance.new("UICorner")
    tc.CornerRadius = UDim.new(1,0)
    tc.Parent = toggle
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = CLR_TEXT
    knob.BorderSizePixel = 0
    knob.Parent = toggle
    local kc = Instance.new("UICorner")
    kc.CornerRadius = UDim.new(1,0)
    kc.Parent = knob
    local state = default or false
    
    local function refresh()
        if state then
            TweenService:Create(toggle, TweenInfo.new(0.15), { BackgroundColor3 = CLR_TOGGLE_ON }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), {
                Position = UDim2.new(1, -18, 0.5, -8),
                BackgroundColor3 = CLR_BG,
            }):Play()
        else
            TweenService:Create(toggle, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(50, 50, 50) }):Play()
            TweenService:Create(knob, TweenInfo.new(0.15), {
                Position = UDim2.new(0, 2, 0.5, -8),
                BackgroundColor3 = CLR_TEXT,
            }):Play()
        end
    end
    refresh()
    toggle.MouseButton1Click:Connect(function()
        state = not state
        refresh()
        if callback then callback(state) end
    end)
end

-- Вкладки
local Aura = makeTab("Aura")
local Misc = makeTab("Info")
local allTabs = {Aura, Misc}

local function selectTab(tab)
    for _, t in pairs(allTabs) do
        t.Page.Visible = false
        TweenService:Create(t.Button, TweenInfo.new(0.15), {
            BackgroundColor3 = CLR_ELEM,
            TextColor3 = CLR_TEXT_DARK,
        }):Play()
    end
    tab.Page.Visible = true
    TweenService:Create(tab.Button, TweenInfo.new(0.15), {
        BackgroundColor3 = CLR_TOGGLE_ON,
        TextColor3 = CLR_BG,
    }):Play()
end

Aura.Button.MouseButton1Click:Connect(function() selectTab(Aura) end)
Misc.Button.MouseButton1Click:Connect(function() selectTab(Misc) end)
selectTab(Aura)

-- === ВКЛАДКА AURA ===
addToggle(Aura.Page, "Heart Per Kill", HeartPerKillEnabled, function(s) HeartPerKillEnabled = s end)
addToggle(Aura.Page, "ESP Enabled", ESP.Enabled, function(s) 
    ESP.Enabled = s 
    if not s then
        for _, o in pairs(ESPObjects) do o.Box.Visible = false end
    end
end)
addToggle(Aura.Page, "ESP Box", ESP.Box, function(s) 
    ESP.Box = s
    if not s then
        for _, o in pairs(ESPObjects) do o.Box.Visible = false end
    end
end)
addToggle(Aura.Page, "ESP Visible Check", ESP.VisibleCheck, function(s) ESP.VisibleCheck = s end)

-- === ВКЛАДКА ИНФО ===
local InfoHolder = Instance.new("Frame")
InfoHolder.Size = UDim2.new(1, 0, 0, 96)
InfoHolder.BackgroundColor3 = CLR_ELEM
InfoHolder.BorderSizePixel = 0
InfoHolder.Parent = Misc.Page

local ihc = Instance.new("UICorner")
ihc.CornerRadius = UDim.new(0,6)
ihc.Parent = InfoHolder

local InfoTitle = Instance.new("TextLabel")
InfoTitle.Size = UDim2.new(1, -20, 0, 18)
InfoTitle.Position = UDim2.new(0, 10, 0, 6)
InfoTitle.BackgroundTransparency = 1
InfoTitle.Text = "Info:"
InfoTitle.TextColor3 = CLR_TEXT
InfoTitle.TextSize = 12
InfoTitle.Font = Enum.Font.Gotham
InfoTitle.TextXAlignment = Enum.TextXAlignment.Left
InfoTitle.Parent = InfoHolder

local ResLbl = Instance.new("TextLabel")
ResLbl.Size = UDim2.new(1, -20, 0, 20)
ResLbl.Position = UDim2.new(0, 10, 0, 26)
ResLbl.BackgroundTransparency = 1
ResLbl.Text = "Resolution:"
ResLbl.TextColor3 = CLR_TEXT_DARK
ResLbl.TextSize = 12
ResLbl.Font = Enum.Font.Gotham
ResLbl.TextXAlignment = Enum.TextXAlignment.Left
ResLbl.Parent = InfoHolder

local ResValue = Instance.new("TextLabel")
ResValue.Size = UDim2.new(0, 100, 0, 20)
ResValue.Position = UDim2.new(1, -110, 0, 26)
ResValue.BackgroundTransparency = 1
ResValue.Text = "0x0"
ResValue.TextColor3 = CLR_ACCENT
ResValue.TextSize = 12
ResValue.Font = Enum.Font.GothamBold
ResValue.TextXAlignment = Enum.TextXAlignment.Right
ResValue.Parent = InfoHolder

local FpsLbl = Instance.new("TextLabel")
FpsLbl.Size = UDim2.new(1, -20, 0, 20)
FpsLbl.Position = UDim2.new(0, 10, 0, 46)
FpsLbl.BackgroundTransparency = 1
FpsLbl.Text = "FPS:"
FpsLbl.TextColor3 = CLR_TEXT_DARK
FpsLbl.TextSize = 12
FpsLbl.Font = Enum.Font.Gotham
FpsLbl.TextXAlignment = Enum.TextXAlignment.Left
FpsLbl.Parent = InfoHolder

local FpsValue = Instance.new("TextLabel")
FpsValue.Size = UDim2.new(0, 100, 0, 20)
FpsValue.Position = UDim2.new(1, -110, 0, 46)
FpsValue.BackgroundTransparency = 1
FpsValue.Text = "0"
FpsValue.TextColor3 = CLR_ACCENT
FpsValue.TextSize = 12
FpsValue.Font = Enum.Font.GothamBold
FpsValue.TextXAlignment = Enum.TextXAlignment.Right
FpsValue.Parent = InfoHolder

local PingLbl = Instance.new("TextLabel")
PingLbl.Size = UDim2.new(1, -20, 0, 20)
PingLbl.Position = UDim2.new(0, 10, 0, 66)
PingLbl.BackgroundTransparency = 1
PingLbl.Text = "Ping:"
PingLbl.TextColor3 = CLR_TEXT_DARK
PingLbl.TextSize = 12
PingLbl.Font = Enum.Font.Gotham
PingLbl.TextXAlignment = Enum.TextXAlignment.Left
PingLbl.Parent = InfoHolder

local PingValue = Instance.new("TextLabel")
PingValue.Size = UDim2.new(0, 100, 0, 20)
PingValue.Position = UDim2.new(1, -110, 0, 66)
PingValue.BackgroundTransparency = 1
PingValue.Text = "0 ms"
PingValue.TextColor3 = CLR_ACCENT
PingValue.TextSize = 12
PingValue.Font = Enum.Font.GothamBold
PingValue.TextXAlignment = Enum.TextXAlignment.Right
PingValue.Parent = InfoHolder

-- FPS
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

-- Ping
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
        if ping > 0 then
            PingValue.Text = tostring(ping) .. " ms"
        else
            PingValue.Text = "--"
        end
        task.wait(0.5)
    end
end)

-- Рендер ESP каждый кадр
RunService.RenderStepped:Connect(function()
    updateESP()
end)

-- Открытие/Закрытие
local function setOpen(state)
    Open = state
    if state then
        Main.Visible = true
        Main.Size = UDim2.new(0, 0, 0, 0)
        TweenService:Create(Main, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Size = UDim2.new(0, 260, 0, 360)
        }):Play()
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

print("NEUTRON HEART PER KILL loaded!")
