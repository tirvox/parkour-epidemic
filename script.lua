-- Parkour Epidemic | Obsidian GUI v11
local repo = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/"
local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local Options = Library.Options
local Toggles = Library.Toggles
local loops = {}
local disabledConns = {}

local function getChar() return LocalPlayer.Character end
local function getHum() local c = getChar() return c and c:FindFirstChildOfClass("Humanoid") end
local function getRoot() local c = getChar() return c and c:FindFirstChild("HumanoidRootPart") end

local function fireRemote(name, ...)
    local r = ReplicatedStorage:FindFirstChild(name)
    if r and r:IsA("RemoteEvent") then r:FireServer(...) end
end

local function fireSignal(name, ...)
    local r = ReplicatedStorage:FindFirstChild(name)
    if r and r:IsA("RemoteEvent") then firesignal(r.OnClientEvent, ...) end
end

local function disableRemote(name)
    local r = ReplicatedStorage:FindFirstChild(name)
    if r and r:IsA("RemoteEvent") and not disabledConns[name] then
        disabledConns[name] = {}
        for _, c in ipairs(getconnections(r.OnClientEvent)) do
            table.insert(disabledConns[name], c)
            c:Disable()
        end
    end
end

local function enableRemote(name)
    if disabledConns[name] then
        for _, c in ipairs(disabledConns[name]) do c:Enable() end
        disabledConns[name] = nil
    end
end

local function killLoop(name)
    if loops[name] and type(loops[name]) == "thread" then pcall(task.cancel, loops[name]) end
    loops[name] = nil
end

local function getMoveDir()
    local r = getRoot()
    local h = getHum()
    if not r or not h then return Vector3.new(0, 0, -1) end
    local md = h.MoveDirection
    if md.Magnitude > 0.1 then return md end
    return r.CFrame.LookVector
end

local function applyDashBurst(power)
    local r = getRoot()
    if not r then return end
    local dir = getMoveDir()
    for _, v in ipairs(r:GetChildren()) do
        if v.Name == "VEDash" then v:Destroy() end
    end
    local bv = Instance.new("BodyVelocity")
    bv.Name = "VEDash"
    bv.MaxForce = Vector3.new(math.huge, 0, math.huge)
    bv.Velocity = Vector3.new(dir.X * power, r.Velocity.Y, dir.Z * power)
    bv.Parent = r
    task.delay(0.25, function() if bv and bv.Parent then bv:Destroy() end end)
    fireRemote("PlayerVFX", "dash", 1)
    fireRemote("QuestDashUsed")
end

local function applyWallboostBurst(power)
    local r = getRoot()
    if not r then return end
    local dir = getMoveDir()
    for _, v in ipairs(r:GetChildren()) do
        if v.Name == "VEWallboost" then v:Destroy() end
    end
    local bv = Instance.new("BodyVelocity")
    bv.Name = "VEWallboost"
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.Velocity = Vector3.new(dir.X * power, power * 0.8, dir.Z * power)
    bv.Parent = r
    task.delay(0.35, function() if bv and bv.Parent then bv:Destroy() end end)
    fireRemote("PlayerVFX", "wallboost", r.Position, dir)
    fireRemote("QuestWallClimb")
end

-- ===== NAMECALL HOOK (Stable, no crashes) =====
local slideActive = false
local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
    local method = getnamecallmethod()
    local args = {...}
    
    if method == "FireServer" and self and self.Parent == ReplicatedStorage then
        if self.Name == "SlideStateChanged" and type(args[1]) == "boolean" then
            slideActive = args[1]
            if args[1] == false and Toggles.InfSlide and Toggles.InfSlide.Value then
                return -- Block slide from ending
            end
        end
    end
    
    return oldNamecall(self, ...)
end)

-- ===== WINDOW =====
local Window = Library:CreateWindow({
    Title = "Parkour Epidemic",
    Footer = "v11.0 | VEIL",
    Icon = 95816097006870,
    NotifySide = "Right",
    ShowCustomCursor = true,
})

local Tabs = {
    Movement = Window:AddTab("Movement", "footprints"),
    Abilities = Window:AddTab("Abilities", "zap"),
    Quests = Window:AddTab("Quests", "list-checks"),
    Misc = Window:AddTab("Misc", "settings"),
    ["UI Settings"] = Window:AddTab("UI Settings", "settings"),
}

-- MOVEMENT
local MoveGroup = Tabs.Movement:AddLeftGroupbox("Speed & Jump", "footprints")
MoveGroup:AddToggle("SpeedToggle", { Text = "Enable Walk Speed", Default = false })
MoveGroup:AddSlider("WalkSpeed", { Text = "Walk Speed", Default = 16, Min = 16, Max = 200, Rounding = 0 })
MoveGroup:AddToggle("JumpToggle", { Text = "Enable Jump Power", Default = false })
MoveGroup:AddSlider("JumpPower", { Text = "Jump Power", Default = 50, Min = 50, Max = 500, Rounding = 0 })
MoveGroup:AddButton({
    Text = "Reset Speed & Jump",
    Func = function()
        Toggles.SpeedToggle:SetValue(false)
        Toggles.JumpToggle:SetValue(false)
        local h = getHum()
        if h then h.WalkSpeed = 16 h.JumpPower = 50 end
    end,
})
MoveGroup:AddDivider()

-- SLIDE
MoveGroup:AddToggle("SlideSpeedToggle", { Text = "Slide Speed Boost", Default = false })
MoveGroup:AddSlider("SlideSpeed", { Text = "Slide Multiplier", Default = 2, Min = 1, Max = 10, Rounding = 1, Suffix = "x" })
MoveGroup:AddToggle("InfSlide", { Text = "Infinite Slide", Default = false })

local MoveGroup2 = Tabs.Movement:AddRightGroupbox("Dash & Wallboost", "zap")
MoveGroup2:AddToggle("InfDash", { Text = "Infinite Dash (No CD)", Default = false, Tooltip = "Press Q to dash" })
MoveGroup2:AddSlider("DashPower", { Text = "Dash Power", Default = 150, Min = 50, Max = 500, Rounding = 0 })
MoveGroup2:AddDivider()
MoveGroup2:AddToggle("AutoDash", { Text = "Auto Dash Spammer", Default = false })
MoveGroup2:AddSlider("AutoDashDelay", { Text = "Dash Delay", Default = 0.4, Min = 0.1, Max = 3, Rounding = 1, Suffix = "s" })
MoveGroup2:AddDivider()
MoveGroup2:AddToggle("InfWallboost", { Text = "Infinite Wallboost (Hold Space)", Default = false })
MoveGroup2:AddSlider("WallboostPower", { Text = "Wallboost Power", Default = 120, Min = 50, Max = 500, Rounding = 0 })
MoveGroup2:AddDivider()
MoveGroup2:AddToggle("InfDoubleJump", { Text = "Infinite Double Jump", Default = false })

local MoveGroup3 = Tabs.Movement:AddRightGroupbox("Utilities", "wrench")
MoveGroup3:AddToggle("Fly", { Text = "Fly", Default = false })
MoveGroup3:AddSlider("FlySpeed", { Text = "Fly Speed", Default = 50, Min = 10, Max = 300, Rounding = 0 })
MoveGroup3:AddToggle("Noclip", { Text = "Noclip", Default = false })
MoveGroup3:AddToggle("GodMode", { Text = "God Mode", Default = false })
MoveGroup3:AddToggle("VelocityBoost", { Text = "Velocity Speed", Default = false })
MoveGroup3:AddSlider("VelocityVal", { Text = "Velocity Speed", Default = 50, Min = 16, Max = 300, Rounding = 0 })
MoveGroup3:AddDivider()
MoveGroup3:AddButton({
    Text = "Reset Everything",
    Func = function()
        for name, _ in pairs(loops) do killLoop(name) end
        for _, t in pairs(Toggles) do
            if type(t.SetValue) == "function" then pcall(t.SetValue, t, false) end
        end
        local h = getHum()
        if h then h.WalkSpeed = 16 h.JumpPower = 50 h.PlatformStand = false end
        local r = getRoot()
        if r then
            for _, v in ipairs(r:GetChildren()) do
                if v.Name == "VEDash" or v.Name == "VEWallboost" or v.Name == "VEFly" then v:Destroy() end
            end
        end
    end,
})

-- LOGIC
Toggles.SpeedToggle:OnChanged(function(val)
    local h = getHum()
    if h then h.WalkSpeed = val and Options.WalkSpeed.Value or 16 end
end)
Options.WalkSpeed:OnChanged(function()
    if Toggles.SpeedToggle.Value then local h = getHum() if h then h.WalkSpeed = Options.WalkSpeed.Value end end
end)

Toggles.JumpToggle:OnChanged(function(val)
    local h = getHum()
    if h then h.JumpPower = val and Options.JumpPower.Value or 50 end
end)
Options.JumpPower:OnChanged(function()
    if Toggles.JumpToggle.Value then local h = getHum() if h then h.JumpPower = Options.JumpPower.Value end end
end)

RunService.Heartbeat:Connect(function()
    local h = getHum()
    if not h then return end
    if Toggles.SpeedToggle and Toggles.SpeedToggle.Value and h.WalkSpeed ~= Options.WalkSpeed.Value then
        h.WalkSpeed = Options.WalkSpeed.Value
    end
    if Toggles.JumpToggle and Toggles.JumpToggle.Value and h.JumpPower ~= Options.JumpPower.Value then
        h.JumpPower = Options.JumpPower.Value
    end
end)

-- SLIDE BOOST + INF SLIDE
RunService.Heartbeat:Connect(function()
    local r = getRoot()
    if not r then return end
    
    -- Slide speed boost
    if slideActive and Toggles.SlideSpeedToggle and Toggles.SlideSpeedToggle.Value then
        local v = r.Velocity
        local horiz = Vector3.new(v.X, 0, v.Z)
        local mult = Options.SlideSpeed.Value
        if horiz.Magnitude > 1 then
            r.Velocity = Vector3.new(v.X * mult, v.Y, v.Z * mult)
        end
    end
    
    -- Inf Slide: force state true via RemoteEvent object
    if Toggles.InfSlide and Toggles.InfSlide.Value then
        local slideRemote = ReplicatedStorage:FindFirstChild("SlideStateChanged")
        if slideRemote then
            slideRemote:FireServer(true)
            slideActive = true
        end
    end
end)

-- Inf Slide: disable OnClientEvent when toggled
Toggles.InfSlide:OnChanged(function(val)
    if val then
        disableRemote("SlideStateChanged")
    else
        enableRemote("SlideStateChanged")
    end
end)

local lastJump = 0
UserInputService.JumpRequest:Connect(function()
    if not (Toggles.InfDoubleJump and Toggles.InfDoubleJump.Value) then return end
    local h = getHum()
    if not h then return end
    local now = tick()
    if now - lastJump > 0.15 then
        lastJump = now
        h:ChangeState(Enum.HumanoidStateType.Jumping)
        fireRemote("PlayerVFX", "doublejump")
        fireRemote("QuestDoubleJump")
    end
end)

local lastDash = 0
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.Q and Toggles.InfDash and Toggles.InfDash.Value then
        local now = tick()
        if now - lastDash > 0.3 then
            lastDash = now
            applyDashBurst(Options.DashPower.Value)
        end
    end
end)

Toggles.AutoDash:OnChanged(function(val)
    killLoop("autoDash")
    if val then
        loops.autoDash = task.spawn(function()
            while Toggles.AutoDash.Value do
                applyDashBurst(Options.DashPower.Value)
                task.wait(Options.AutoDashDelay.Value)
            end
        end)
    end
end)

local lastWallboost = 0
RunService.Heartbeat:Connect(function()
    if not (Toggles.InfWallboost and Toggles.InfWallboost.Value) then return end
    if not UserInputService:IsKeyDown(Enum.KeyCode.Space) then return end
    local now = tick()
    if now - lastWallboost > 0.4 then
        lastWallboost = now
        applyWallboostBurst(Options.WallboostPower.Value)
    end
end)

local flyBV, flyConn
Toggles.Fly:OnChanged(function(val)
    if flyConn then flyConn:Disconnect() flyConn = nil end
    if flyBV then flyBV:Destroy() flyBV = nil end
    local h = getHum()
    if h then h.PlatformStand = false end
    if val then
        local root = getRoot()
        local hum = getHum()
        if not root or not hum then return end
        hum.PlatformStand = true
        flyBV = Instance.new("BodyVelocity")
        flyBV.Name = "VEFly"
        flyBV.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        flyBV.Velocity = Vector3.new(0, 0, 0)
        flyBV.Parent = root
        flyConn = RunService.Heartbeat:Connect(function()
            if not Toggles.Fly.Value or not flyBV or not flyBV.Parent then return end
            local cam = Workspace.CurrentCamera
            local dir = Vector3.new(0, 0, 0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - Vector3.new(0, 1, 0) end
            if dir.Magnitude > 0 then
                flyBV.Velocity = dir.Unit * Options.FlySpeed.Value
            else
                flyBV.Velocity = Vector3.new(0, 0, 0)
            end
        end)
    end
end)

local noclipConn
Toggles.Noclip:OnChanged(function(val)
    if noclipConn then noclipConn:Disconnect() noclipConn = nil end
    if val then
        noclipConn = RunService.Stepped:Connect(function()
            local char = getChar()
            if char then
                for _, p in ipairs(char:GetDescendants()) do
                    if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
                end
            end
        end)
    end
end)

Toggles.GodMode:OnChanged(function(val)
    killLoop("godMode")
    if val then
        loops.godMode = task.spawn(function()
            while Toggles.GodMode.Value do
                local h = getHum()
                if h then h.Health = h.MaxHealth end
                task.wait(0.3)
            end
        end)
    end
end)

Toggles.VelocityBoost:OnChanged(function(val)
    killLoop("velBoost")
    if val then
        loops.velBoost = task.spawn(function()
            while Toggles.VelocityBoost.Value do
                local r = getRoot()
                local h = getHum()
                if r and h then
                    local md = h.MoveDirection
                    if md.Magnitude > 0 then
                        r.Velocity = Vector3.new(md.X * Options.VelocityVal.Value, r.Velocity.Y, md.Z * Options.VelocityVal.Value)
                    end
                end
                task.wait(0.03)
            end
        end)
    end
end)

-- ABILITIES
local AbilityGroup = Tabs.Abilities:AddLeftGroupbox("Gear & Abilities", "zap")
AbilityGroup:AddToggle("ForceGears", { Text = "Force All Gears (Client)", Default = false })
AbilityGroup:AddToggle("HighSpeed", { Text = "High Speed Mode (1.5x)", Default = false })
AbilityGroup:AddToggle("InfVitality", { Text = "Infinite Vitality (Visual)", Default = false })
AbilityGroup:AddToggle("InfFusion", { Text = "Infinite Fusion Tank (Visual)", Default = false })
AbilityGroup:AddToggle("AntiAirBlast", { Text = "Block AirBlast VFX", Default = false })
AbilityGroup:AddDivider()
AbilityGroup:AddButton({
    Text = "Force Unlock All Gears (Once)",
    Func = function()
        fireSignal("GearSyncEvent", {
            FusionGear = true, BoostGear = true, GliderGear = true,
            VitalityGear = true, PowerGear = true, SpeedGear = true,
        })
    end,
})

Toggles.ForceGears:OnChanged(function(val)
    killLoop("forceGears")
    if val then
        loops.forceGears = task.spawn(function()
            while Toggles.ForceGears.Value do
                fireSignal("GearSyncEvent", {
                    FusionGear = true, BoostGear = true, GliderGear = true,
                    VitalityGear = true, PowerGear = true, SpeedGear = true,
                })
                task.wait(3)
            end
        end)
    end
end)

Toggles.HighSpeed:OnChanged(function(val)
    if val then
        fireSignal("HighSpeedMode", true, 1.5)
    else
        fireSignal("HighSpeedMode", false, 1)
    end
end)

Toggles.InfVitality:OnChanged(function(val)
    killLoop("infVit")
    if val then
        loops.infVit = task.spawn(function()
            while Toggles.InfVitality.Value do
                fireSignal("VitalityHealEvent", "reset")
                task.wait(2)
            end
        end)
    end
end)

Toggles.InfFusion:OnChanged(function(val)
    killLoop("infFus")
    if val then
        loops.infFus = task.spawn(function()
            while Toggles.InfFusion.Value do
                fireSignal("FusionTankEvent", 60, 1)
                task.wait(3)
            end
        end)
    end
end)

Toggles.AntiAirBlast:OnChanged(function(val)
    if val then
        disableRemote("AirBlastVFXEvent")
        disableRemote("AirBlastChargedEvent")
    else
        enableRemote("AirBlastVFXEvent")
        enableRemote("AirBlastChargedEvent")
    end
end)

-- QUESTS
local QuestGroup = Tabs.Quests:AddLeftGroupbox("Quest Automation", "list-checks")
QuestGroup:AddToggle("AutoQuest", { Text = "Auto Quest Spam", Default = false })
QuestGroup:AddSlider("QuestSpamSpeed", { Text = "Spam Interval", Default = 0.5, Min = 0.1, Max = 5, Rounding = 1, Suffix = "s" })
QuestGroup:AddToggle("AutoGearSpecialist", { Text = "Auto Talk to Gear Specialist", Default = false })
QuestGroup:AddDivider()
QuestGroup:AddButton({
    Text = "Spam Quest 1 (Dash/Jump/Slide)",
    Func = function()
        for i = 1, 10 do
            fireRemote("QuestSlideUsed")
            fireRemote("QuestDashUsed")
            fireRemote("QuestDoubleJump")
            task.wait(0.1)
        end
        fireRemote("QuestRequestData")
    end,
})
QuestGroup:AddButton({
    Text = "Spam Quest 2 (Wallboost)",
    Func = function()
        for i = 1, 10 do
            fireRemote("QuestWallClimb")
            task.wait(0.1)
        end
        fireRemote("QuestRequestData")
    end,
})
QuestGroup:AddButton({ Text = "Request Quest Data", Func = function() fireRemote("QuestRequestData") end })
QuestGroup:AddButton({ Text = "Backfill Achievements", Func = function() fireRemote("BackfillAchievements") end })

Toggles.AutoQuest:OnChanged(function(val)
    killLoop("autoQuest")
    if val then
        loops.autoQuest = task.spawn(function()
            while Toggles.AutoQuest.Value do
                fireRemote("QuestSlideUsed")
                fireRemote("QuestDashUsed")
                fireRemote("QuestDoubleJump")
                fireRemote("QuestWallClimb")
                fireRemote("QuestRequestData")
                task.wait(Options.QuestSpamSpeed.Value)
            end
        end)
    end
end)

Toggles.AutoGearSpecialist:OnChanged(function(val)
    killLoop("gearSpec")
    if val then
        loops.gearSpec = task.spawn(function()
            while Toggles.AutoGearSpecialist.Value do
                fireRemote("QuestTalkGearSpecialist")
                task.wait(2)
            end
        end)
    end
end)

-- MISC
local MiscGroup = Tabs.Misc:AddLeftGroupbox("General", "settings")
MiscGroup:AddButton({ Text = "Claim Daily Reward", Func = function() fireRemote("RequestDailyRewardState") task.wait(0.5) fireRemote("ClaimDailyReward", 3) end })
MiscGroup:AddButton({ Text = "Request Spawn", Func = function() fireRemote("RequestSpawn") end })
MiscGroup:AddButton({ Text = "Skip Welcome", Func = function() fireRemote("WelcomeDone") fireRemote("BackfillAchievements") end })
MiscGroup:AddButton({ Text = "Complete Spin UI", Func = function() fireRemote("SpinUIComplete") end })
MiscGroup:AddButton({ Text = "Open Title Menu + Request Titles", Func = function() fireRemote("OpenTitleMenu") fireRemote("RequestAllTitles") end })
MiscGroup:AddDivider()
MiscGroup:AddToggle("AntiShake", { Text = "Anti Screen Shake", Default = false })
MiscGroup:AddToggle("AntiScreenFX", { Text = "Anti Screen Effects", Default = false })
MiscGroup:AddToggle("AntiCRFlash", { Text = "Anti CR Flash Bar", Default = false })
MiscGroup:AddToggle("FPSBoost", { Text = "FPS Boost", Default = false })

Toggles.AntiShake:OnChanged(function(val)
    if val then disableRemote("ShakeAllClients") else enableRemote("ShakeAllClients") end
end)
Toggles.AntiScreenFX:OnChanged(function(val)
    if val then
        disableRemote("EmberScreenEffect")
        disableRemote("TransitionEvent")
    else
        enableRemote("EmberScreenEffect")
        enableRemote("TransitionEvent")
    end
end)
Toggles.AntiCRFlash:OnChanged(function(val)
    if val then disableRemote("CR_FlashBar") else enableRemote("CR_FlashBar") end
end)

local fpsApplied = false
Toggles.FPSBoost:OnChanged(function(val)
    if val and not fpsApplied then
        fpsApplied = true
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") or v:IsA("BlurEffect") or v:IsA("SunRaysEffect") or v:IsA("Atmosphere") or v:IsA("BloomEffect") or v:IsA("ColorCorrectionEffect") or v:IsA("DepthOfFieldEffect") then
                v.Enabled = false
            end
        end
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
                v.Enabled = false
            elseif v:IsA("Smoke") or v:IsA("Fire") then
                v.Enabled = false
            end
        end
    elseif not val and fpsApplied then
        fpsApplied = false
        settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
        Lighting.GlobalShadows = true
    end
end)

-- UI SETTINGS
local MenuGroup = Tabs["UI Settings"]:AddLeftGroupbox("Menu", "wrench")
MenuGroup:AddToggle("KeybindMenuOpen", { Default = Library.KeybindFrame.Visible, Text = "Open Keybind Menu", Callback = function(v) Library.KeybindFrame.Visible = v end })
MenuGroup:AddToggle("ShowCustomCursor", { Text = "Custom Cursor", Default = Library.ShowCustomCursor, Callback = function(v) Library.ShowCustomCursor = v end })
MenuGroup:AddDropdown("NotificationSide", { Values = { "Left", "Right" }, Default = "Right", Text = "Notification Side", Callback = function(v) Library:SetNotifySide(v) end })
MenuGroup:AddDropdown("DPIDropdown", {
    Values = { "50%", "75%", "100%", "125%", "150%", "175%", "200%" },
    Default = "100%", Text = "DPI Scale",
    Callback = function(v) 
        local num = tonumber(string.match(v, "%d+"))
        if num then Library:SetDPIScale(num) end
    end,
})
MenuGroup:AddSlider("UICornerSlider", { Text = "Corner Radius", Default = Library.CornerRadius, Min = 0, Max = 20, Rounding = 0, Callback = function(v) Window:SetCornerRadius(v) end })
MenuGroup:AddDivider()
MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
MenuGroup:AddButton("Unload", function()
    for name, _ in pairs(loops) do killLoop(name) end
    local h = getHum()
    if h then h.WalkSpeed = 16 h.JumpPower = 50 h.PlatformStand = false end
    local r = getRoot()
    if r then
        for _, v in ipairs(r:GetChildren()) do
            if v.Name == "VEDash" or v.Name == "VEWallboost" or v.Name == "VEFly" then v:Destroy() end
        end
    end
    if flyConn then flyConn:Disconnect() end
    if noclipConn then noclipConn:Disconnect() end
    Library:Unload()
end)

Library.ToggleKeybind = Options.MenuKeybind
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("ParkourEpidemic")
SaveManager:SetFolder("ParkourEpidemic/game")
SaveManager:BuildConfigSection(Tabs["UI Settings"])
ThemeManager:ApplyToTab(Tabs["UI Settings"])
SaveManager:LoadAutoloadConfig()

Library:Notify({ Title = "Parkour Epidemic", Description = "v11 loaded. Crashes fixed.", Time = 5 })
