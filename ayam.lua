if not game:IsLoaded() then game.Loaded:Wait() end

local Players           = game:GetService("Players")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting          = game:GetService("Lighting")
local VirtualUser       = game:GetService("VirtualUser")

local localplayer = Players.LocalPlayer

local prev = _G.__ghostDriver
if type(prev) == "table" and prev.stop then
    pcall(prev.stop)
end
local GD = { alive = true }
_G.__ghostDriver = GD

local cfg = {
    AutoFarm       = false,
    Speed          = 110,
    SelectedCar    = "Weinchen V20",
    SelectedMode   = "Normal",
    PoliceStars    = 3,
    ZeroLag        = true,
    AntiIdle       = true,
    TotalOvertakes = 0,
    StartCash      = 0,
    LaneWidth      = 13.5,
    LookAheadDist  = 220,
    WeaveLerpSpeed = 8.5,
}

local idleConn
local function patchIdle()
    if getconnections then
        for _, c in getconnections(localplayer.Idled) do
            pcall(function() c:Disable() end)
            pcall(function() c:Disconnect() end)
        end
    end
    if idleConn then idleConn:Disconnect() end
    idleConn = localplayer.Idled:Connect(function()
        if not cfg.AntiIdle then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
        pcall(function()
            local vim = Instance.new("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true,  game, 0)
            vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
            vim:Destroy()
        end)
    end)
end
patchIdle()

local trafficFolder     = Workspace:WaitForChild("TrafficFolder", 15)
local remotes           = ReplicatedStorage:WaitForChild("Remotes", 10)
local updateSpeedBridge = ReplicatedStorage:FindFirstChild("UpdateSpeedBridge")
local spawnCarEvent     = remotes and remotes:FindFirstChild("SpawnCarEvent")

local maxCash = 70000
pcall(function()
    local m = require(ReplicatedStorage
        :WaitForChild("Controllers", 10)
        :WaitForChild("PoliceBustedController", 10)
        :WaitForChild("PoliceConfig", 10))
    if m and tonumber(m.MaxCashPerRun) then
        maxCash = tonumber(m.MaxCashPerRun)
    end
end)

local inputHB, inputHB2, inputHBModule
pcall(function()
    local r = ReplicatedStorage:FindFirstChild("AC6Shared")
    r = r and r:FindFirstChild("Remotes")
    inputHB = r and r:FindFirstChild("InputHeartbeat")
end)
pcall(function()
    local m = require(ReplicatedStorage.Packages.Remotes)
    inputHB2 = m and m.InputHeartbeat
end)
task.delay(3.5, function()
    if inputHBModule or not getgc or not GD.alive then return end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table"
            and type(rawget(v, "pending")) == "boolean"
            and (rawget(v, "Start") ~= nil
                 or rawget(v, "fire") ~= nil
                 or rawget(v, "FireHeartbeat") ~= nil)
        then
            inputHBModule = v
            return
        end
    end
end)

local function fireHeartbeat()
    pcall(function()
        if inputHB       then inputHB:FireServer() end
        if inputHB2      then inputHB2:FireServer() end
        if inputHBModule then inputHBModule.pending = true end
    end)
end
pcall(function() localplayer.Idled:Connect(fireHeartbeat) end)

local _nextHB   = os.clock()
local _hbBase   = 3.3
local _hbJitter = 1.15
local function _schedHB()
    _nextHB = os.clock() + _hbBase + (math.random() * 2 - 1) * _hbJitter
end
_schedHB()
task.spawn(function()
    while GD.alive do
        task.wait(0.4 + math.random() * 0.2)
        if os.clock() >= _nextHB then
            fireHeartbeat()
            _schedHB()
        end
    end
end)

local _lvPool = {}
local function _getLV(part)
    if _lvPool[part] and _lvPool[part].Parent == part then return _lvPool[part] end
    local ex = part:FindFirstChild("__gdlv")
    if ex and ex:IsA("LinearVelocity") then _lvPool[part] = ex; return ex end
    local att = part:FindFirstChildOfClass("Attachment")
    if not att then
        att = Instance.new("Attachment")
        att.Name = "__gdatt"
        att.CFrame = CFrame.new()
        att.Parent = part
    end
    local lv = Instance.new("LinearVelocity")
    lv.Name                   = "__gdlv"
    lv.Attachment0            = att
    lv.MaxForce               = 8e5
    lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
    lv.RelativeTo             = Enum.ActuatorRelativeTo.World
    lv.Parent                 = part
    _lvPool[part] = lv
    return lv
end

local _vNoise = 0.13
local function setVel(seat, vel)
    pcall(function() _getLV(seat).VectorVelocity = vel end)
    seat.AssemblyLinearVelocity = vel + Vector3.new(
        (math.random() - 0.5) * _vNoise,
        (math.random() - 0.5) * (_vNoise * 0.25),
        (math.random() - 0.5) * _vNoise
    )
end

local _pNoise = 0.08
local function pivotNoisy(vehicle, cf)
    vehicle:PivotTo(cf * CFrame.new(
        (math.random() - 0.5) * _pNoise,
        0,
        (math.random() - 0.5) * _pNoise
    ))
end

local function waitJitter()
    task.wait(0.02 + (math.random() - 0.5) * 0.005)
end

local strippedSet = {}
local function stripModel(model)
    if not model or strippedSet[model] then return end
    strippedSet[model] = true
    pcall(function()
        for _, v in ipairs(model:GetDescendants()) do
            if v:IsA("BasePart") then
                v.CanCollide = false
                v.CanTouch   = false
                v.CastShadow = false
            elseif v:IsA("ParticleEmitter") or v:IsA("Trail")
                or v:IsA("Smoke") or v:IsA("Fire") or v:IsA("Sparkles")
                or v:IsA("Light") then
                v.Enabled = false
            end
        end
    end)
end
local function unregisterModel(model) strippedSet[model] = nil end

if trafficFolder then
    trafficFolder.ChildAdded:Connect(function(c)
        task.defer(function() stripModel(c) end)
    end)
    trafficFolder.ChildRemoved:Connect(unregisterModel)
    for _, v in ipairs(trafficFolder:GetChildren()) do stripModel(v) end
end

local policeSet = {}
local function trackPolice(model)
    if not (model and model:IsA("Model")) then return end
    if CollectionService:HasTag(model, "PoliceAI")
        or model:GetAttribute("IsPoliceAI")
        or model.Name:lower():find("police") then
        policeSet[model] = true
        stripModel(model)
    end
end

local function watchHelicopters(folder)
    folder.ChildAdded:Connect(function(h) task.defer(function() stripModel(h) end) end)
    for _, h in ipairs(folder:GetChildren()) do stripModel(h) end
end

CollectionService:GetInstanceAddedSignal("PoliceAI"):Connect(trackPolice)
CollectionService:GetInstanceRemovedSignal("PoliceAI"):Connect(function(m)
    policeSet[m] = nil
    unregisterModel(m)
end)
Workspace.ChildAdded:Connect(function(c)
    task.defer(function()
        trackPolice(c)
        if c.Name == "PoliceHelicopters" then watchHelicopters(c) end
    end)
end)
Workspace.ChildRemoved:Connect(function(c)
    policeSet[c] = nil
    unregisterModel(c)
end)
for _, v in ipairs(CollectionService:GetTagged("PoliceAI")) do trackPolice(v) end
for _, v in ipairs(Workspace:GetChildren()) do trackPolice(v) end
local policeHeli = Workspace:FindFirstChild("PoliceHelicopters")
if policeHeli then watchHelicopters(policeHeli) end

local lastZeroLag = 0
local function applyZeroLag(force)
    if not force and os.clock() - lastZeroLag < 10 then return end
    lastZeroLag = os.clock()
    pcall(function()
        localplayer:SetAttribute("MobilePerfMode", false)
        localplayer:SetAttribute("LowGraphicsMode", true)
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("DepthOfFieldEffect") or v:IsA("SunRaysEffect") or v:IsA("BloomEffect") then
                v.Enabled = false
            end
        end
        if settings and settings().Rendering then
            settings().Rendering.QualityLevel = 1
        end
        local ugs = UserSettings():GetService("UserGameSettings")
        if ugs then ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1 end
    end)
end

pcall(function()
    local ls = localplayer:WaitForChild("leaderstats", 5)
    if ls and ls:FindFirstChild("Cash") then
        cfg.StartCash = ls.Cash.Value
    end
end)
pcall(function()
    local swerve = ReplicatedStorage:FindFirstChild("SwerveUIBridge")
    if swerve then
        swerve.Event:Connect(function()
            cfg.TotalOvertakes = cfg.TotalOvertakes + 1
        end)
    end
end)

local function getVehicle()
    local char = localplayer.Character
    if not char then return nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or not hum.SeatPart or not hum.SeatPart:IsA("VehicleSeat") then
        return nil, nil
    end
    local seat  = hum.SeatPart
    local model = seat:FindFirstAncestorOfClass("Model")
    if model and model.Name == "Body" then model = model.Parent end
    return model, seat
end

local defaultCars = { "Weinchen V20", "Wulfbrecht RZ7", "Kitsuni LX", "Sorg Varkis", "StarterCar" }

local function getCarList()
    local list, fromServer = {}, false
    pcall(function()
        local rf = remotes and remotes:FindFirstChild("RequestGarageData")
        if rf and rf:IsA("RemoteFunction") then
            local data = rf:InvokeServer()
            if type(data) == "table" then
                for k in pairs(data) do table.insert(list, tostring(k)) end
                if #list > 0 then fromServer = true end
            end
        end
    end)
    if not fromServer then
        return table.clone(defaultCars), false
    end
    table.sort(list)
    return list, true
end

local function formatCash(n)
    if not n or n ~= n then return "0" end
    local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if s:sub(1, 1) == "," then s = s:sub(2) end
    return s
end

local function getWaypoints()
    local wp
    pcall(function()
        local getCacheFunc = ReplicatedStorage:FindFirstChild("GetMapCacheFunc", true)
        if getCacheFunc and getCacheFunc:IsA("RemoteFunction") then
            local data = getCacheFunc:InvokeServer()
            if data and type(data) == "table" then
                if data.Lane2 and data.Lane2.Waypoints then
                    wp = data.Lane2.Waypoints
                else
                    for _, v in pairs(data) do
                        if type(v) == "table" and v.Waypoints and #v.Waypoints > 50 then
                            wp = v.Waypoints
                            break
                        end
                    end
                end
            end
        end
    end)
    if not wp and getgc then
        pcall(function()
            local best = math.huge
            for _, v in ipairs(getgc(true)) do
                if type(v) == "table" and type(rawget(v, "Waypoints")) == "table" then
                    local total = rawget(v, "TotalLength")
                    if type(total) == "number" then
                        local d = math.abs(total - 95465)
                        if d < best then best = d; wp = v.Waypoints end
                    end
                end
            end
        end)
    end
    if not wp then return nil end
    local cap = #wp == 412 and 411 or #wp
    local out = {}
    for i = 1, cap do
        local a, b = wp[i], wp[i % cap + 1]
        table.insert(out, a)
        local mag = (b - a).Magnitude
        if mag > 350 then
            local steps = math.floor(mag / 220)
            for s = 1, steps do
                table.insert(out, a:Lerp(b, s / (steps + 1)))
            end
        end
    end
    return out
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastRayVehicle, lastRayChar
local function groundY(pos, vehicle)
    local char = localplayer.Character
    if vehicle ~= lastRayVehicle or char ~= lastRayChar then
        lastRayVehicle = vehicle
        lastRayChar    = char
        rayParams.FilterDescendantsInstances = { vehicle, char }
    end
    local hit = Workspace:Raycast(pos + Vector3.new(0, 15, 0), Vector3.new(0, -35, 0), rayParams)
    if hit then
        local n = hit.Instance.Name:lower()
        if not n:find("fence") and not n:find("wall") and not n:find("shield") then
            return hit.Position.Y + 1.15
        end
    end
    return pos.Y
end

local function closestOnSegment(pt, a, b)
    local ab   = b - a
    local len2 = ab:Dot(ab)
    if len2 < 0.0001 then return a, 0 end
    local t = math.clamp((pt - a):Dot(ab) / len2, 0, 1)
    return a + ab * t, t
end

local function driveAlong(vehicle, seat, pts, spd)
    for i = 1, #pts - 1 do
        local a, b = pts[i], pts[i + 1]
        local mag  = (b - a).Magnitude
        if mag >= 1 then
            local dur = mag / spd
            local t0  = os.clock()
            local dir = (b - a).Unit
            while os.clock() - t0 < dur do
                if not cfg.AutoFarm or not GD.alive then return false end
                local frac = math.clamp((os.clock() - t0) / dur, 0, 1)
                local p    = a:Lerp(b, frac)
                local wp   = Vector3.new(p.X, groundY(p, vehicle), p.Z)
                pivotNoisy(vehicle, CFrame.lookAt(wp, wp + dir))
                setVel(seat, dir * spd)
                waitJitter()
            end
        end
    end
    return true
end

local exitDownPts = {
    Vector3.new(-3541.03, 138,   -150),
    Vector3.new(-3541.03, 120,   -500),
    Vector3.new(-3541.03, 90,    -1000),
    Vector3.new(-3541.03, 63.5,  -1490),
    Vector3.new(-3499.6,  63.3,  -1580),
}

local function teleportDown(vehicle, seat)
    local startPos = seat.Position
    if startPos.Y < 80 and (startPos.X < -3800 or startPos.Z < -850) then return true end
    local pts = { startPos }
    for _, p in ipairs(exitDownPts) do table.insert(pts, p) end
    if not driveAlong(vehicle, seat, pts, 135) then return false end
    task.wait(0.2)
    return true
end

local exitUpPts = {
    Vector3.new(-3498, 63.3,  1600),
    Vector3.new(-3520, 63.3,  1500),
    Vector3.new(-3541, 63.3,  1350),
    Vector3.new(-3541, 70,    1150),
    Vector3.new(-3541, 95,    900),
    Vector3.new(-3541, 120,   650),
    Vector3.new(-3541, 137.5, 400),
    Vector3.new(-3541, 138,   100),
    Vector3.new(-3541, 138,   -150),
}

local function teleportUp(vehicle, seat)
    return driveAlong(vehicle, seat, exitUpPts, 135)
end

local function isInCombo()
    local gui    = localplayer:FindFirstChild("PlayerGui")
    local hud    = gui and gui:FindFirstChild("InGameHUD")
    local combo  = hud and hud:FindFirstChild("ComboUI")
    local streak = combo and combo:FindFirstChild("Streak")
    if not streak or not streak.Visible then return false end
    local msg = streak:FindFirstChild("Message")
    if msg and (msg.Text:find("0X") or msg.Text:find("LOST") or msg.Text:find("CRASHED")) then
        return false
    end
    return true
end

local function pressButton(btn)
    if btn and btn:IsA("GuiButton") and firesignal then
        pcall(function() firesignal(btn.Activated) end)
    end
end

local function difficultyVisible()
    local visible = false
    pcall(function()
        local pg  = localplayer.PlayerGui
        local gui = pg:FindFirstChild("CopChaseDifficulty")
        if gui then
            for _, f in ipairs(gui:GetChildren()) do
                if f:IsA("Frame") and f.Visible then visible = true; break end
            end
            if not visible and gui:IsA("ScreenGui") and gui.Enabled then
                visible = true
            end
        end
        if not visible then
            local mm = pg:FindFirstChild("MainGameMenu")
            local cd = mm and mm:FindFirstChild("CopChaseDifficulty")
            if cd and cd.Visible then visible = true end
        end
    end)
    return visible
end

local function doPolicePad(vehicle, seat)
    local wanted = tonumber(localplayer:GetAttribute("Wanted")) or 0
    if wanted > 0 then return true end

    local padPos    = Vector3.new(-3639.55, 137.83, -188.56)
    local polSys    = Workspace:FindFirstChild("PoliceSystem")
    local polPad    = polSys and polSys:FindFirstChild("PolicePad")
    local targetPos = padPos
    if polPad then
        if polPad:IsA("BasePart") then
            targetPos = polPad.Position
        elseif polPad:IsA("Model") then
            targetPos = polPad:GetPivot().Position
        end
    end

    if not driveAlong(vehicle, seat, { seat.Position, Vector3.new(-3639.55, 138, -188.56) }, 80) then
        return false
    end
    vehicle:PivotTo(CFrame.new(targetPos + Vector3.new(0, 2, 0)))
    setVel(seat, Vector3.zero)
    task.wait(1)

    local t0 = os.clock()
    while os.clock() - t0 < 8 do
        if not cfg.AutoFarm or not GD.alive then return false end
        setVel(seat, Vector3.zero)
        vehicle:PivotTo(CFrame.new(targetPos + Vector3.new(0, 2, 0)))
        if difficultyVisible() then break end
        task.wait(0.25)
    end
    task.wait(0.3)

    local stars = tonumber(cfg.PoliceStars) or 3

    pcall(function()
        local ctrl = ReplicatedStorage:FindFirstChild("Controllers")
        ctrl = ctrl and ctrl:FindFirstChild("PoliceDifficultyController")
        if ctrl then
            local m = require(ctrl)
            if m then
                m.selected = stars
                pcall(function() m:Paint() end)
            end
        end
    end)
    pcall(function()
        local gui    = localplayer.PlayerGui:FindFirstChild("CopChaseDifficulty")
        local target = gui and (gui:FindFirstChild("CopChaseDifficulty") or gui)
        if target then
            pressButton(target:FindFirstChild("Star" .. tostring(stars)))
            pressButton(target:FindFirstChild("Buy"))
        end
    end)
    pcall(function()
        local pr = ReplicatedStorage:FindFirstChild("Controllers")
        pr = pr and pr:FindFirstChild("PoliceRemotes")
        if pr then
            local m = require(pr)
            if m and m.PoliceDifficultyPick then
                m.PoliceDifficultyPick:FireServer(stars)
            end
        end
    end)
    pcall(function()
        local ctrl = ReplicatedStorage:FindFirstChild("Controllers")
        ctrl = ctrl and ctrl:FindFirstChild("PoliceDifficultyController")
        if ctrl then
            local m = require(ctrl)
            if m and m.Hide then m:Hide() end
        end
    end)

    local t1 = os.clock()
    while os.clock() - t1 < 10 do
        if not cfg.AutoFarm or not GD.alive then return false end
        if (tonumber(localplayer:GetAttribute("Wanted")) or 0) > 0 then
            task.wait(0.5)
            return true
        end
        task.wait(0.25)
    end
    return false
end

local Wind
do
    local UI_URL  = "https://raw.githubusercontent.com/luxxidroblox-code/myscript.lua/refs/heads/main/projectsionloader.lua"
    local lastErr = "unknown error"
    _G.__ProjectsionUIError = nil
    for attempt = 1, 3 do
        local ok, res = pcall(function()
            local src = game:HttpGet(UI_URL .. "?v=" .. tostring(os.time()) .. attempt)
            if type(src) ~= "string" or #src < 2000 then
                error("download failed or too small: " .. tostring(src):sub(1, 60), 0)
            end
            if not src:find("function Library:CreateWindow", 1, true) then
                error("that link is not the UI library (check file name and upload): " .. src:sub(1, 40), 0)
            end
            local fn, cerr = loadstring(src)
            if not fn then error("compile error: " .. tostring(cerr), 0) end
            return fn()
        end)
        if ok and type(res) == "table" then
            Wind = res
            break
        end
        lastErr = tostring(res)
        task.wait(1)
    end
    if not Wind then
        _G.__ProjectsionUIError = lastErr
        warn("[GhostDriver] custom UI failed to load, using WindUI: " .. lastErr)
        Wind = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
    end
end

local function setDesc(p, text)
    if p then pcall(function() p:SetDesc(text) end) end
end

local function addToggle(tab, title, default, cb)
    return tab:Toggle({
        Title    = title,
        Default  = default,
        Value    = default,
        Callback = cb,
    })
end

local function addDropdown(tab, title, values, default, cb)
    local ok, obj = pcall(function()
        return tab:Dropdown({
            Title    = title,
            Values   = values,
            Options  = values,
            Value    = default,
            Default  = default,
            Multi    = false,
            Callback = function(v)
                if type(v) == "table" then v = v[1] end
                if v ~= nil then cb(v) end
            end,
        })
    end)
    if not ok then
        warn("[GhostDriver] dropdown '" .. title .. "' failed: " .. tostring(obj))
        return nil
    end
    return obj
end

local function addSection(tab, title)
    pcall(function()
        if tab.Section then tab:Section({ Title = title }) end
    end)
end

local Window = Wind:CreateWindow({
    Title      = "Ghost Driver",
    SubTitle   = "Projectsion",
    TabWidth   = 160,
    Size       = UDim2.fromOffset(580, 460),
    Theme      = "Dark",
    OpenButton = {
        Enabled   = true,
        Title     = "GhostDriver",
        Draggable = true,
    },
})

local FarmTab = Window:Tab({ Title = "Farming", Icon = "car" })

addSection(FarmTab, "Auto Farming")

addToggle(FarmTab, "Start Farming", false, function(state)
    cfg.AutoFarm = state and true or false
    if cfg.AutoFarm and cfg.ZeroLag then applyZeroLag(true) end
end)

addSection(FarmTab, "Vehicle")

local speedEl = FarmTab:Slider({
    Title     = "Speed (MPH)",
    Value     = { Min = 60, Max = 250, Default = 110 },
    Increment = 5,
    Callback  = function(v) cfg.Speed = v end,
})

local carList = getCarList()
local carKey  = table.concat(carList, "|")
local carDropdown = addDropdown(FarmTab, "Select Car", carList, cfg.SelectedCar, function(v)
    cfg.SelectedCar = v
end)

local function refreshCarList()
    local newList, fromServer = getCarList()
    if not fromServer then return end
    local key = table.concat(newList, "|")
    if key == carKey then return end
    carKey = key
    if not table.find(newList, cfg.SelectedCar) then
        cfg.SelectedCar = newList[1]
    end
    if carDropdown then
        pcall(function() carDropdown:Refresh(newList, cfg.SelectedCar) end)
    end
end
task.defer(refreshCarList)

pcall(function()
    for _, nm in ipairs({ "AddCar", "RemoveCar" }) do
        local r = remotes and remotes:FindFirstChild(nm)
        if r and r:IsA("RemoteEvent") then
            r.OnClientEvent:Connect(function()
                task.wait(0.5)
                pcall(refreshCarList)
            end)
        end
    end
end)
task.spawn(function()
    while GD.alive do
        task.wait(20)
        pcall(refreshCarList)
    end
end)

addSection(FarmTab, "Mode")

local modeEl = addDropdown(FarmTab, "Select Mode", { "Normal", "Police Chase" }, cfg.SelectedMode, function(v)
    cfg.SelectedMode = v
end)

local starsEl = addDropdown(FarmTab, "Police Stars", { "1", "2", "3", "4", "5" }, tostring(cfg.PoliceStars), function(v)
    cfg.PoliceStars = tonumber(v) or 3
end)

local StatsTab = Window:Tab({ Title = "Stats", Icon = "bar-chart-2" })

local earningText  = StatsTab:Paragraph({ Title = "Total Earning",  Desc = "$0" })
local pointText    = StatsTab:Paragraph({ Title = "Total Points",   Desc = "0 PTS" })
local rankText     = StatsTab:Paragraph({ Title = "Current Rank",   Desc = "-" })
local levelText    = StatsTab:Paragraph({ Title = "Current Level",  Desc = "0" })
local xpText       = StatsTab:Paragraph({ Title = "Current XP",     Desc = "0 / 0" })
local overtakeText = StatsTab:Paragraph({ Title = "Total Overtake", Desc = "0" })

local earnChart
local lastChartPush = 0
pcall(function()
    if StatsTab.Chart then
        earnChart = StatsTab:Chart({ Title = "Earned this session", Height = 130, MaxPoints = 36 })
    end
end)

local SettingsTab = Window:Tab({ Title = "Settings", Icon = "settings" })

addSection(SettingsTab, "General")

local lagEl = addToggle(SettingsTab, "Zero Lag Mode", true, function(v)
    cfg.ZeroLag = v and true or false
    if cfg.ZeroLag then applyZeroLag(true) end
end)

local idleEl = addToggle(SettingsTab, "Anti Idle", true, function(v)
    cfg.AntiIdle = v and true or false
end)

SettingsTab:Button({
    Title    = "Reset Session Stats",
    Callback = function()
        cfg.TotalOvertakes = 0
        pcall(function()
            local ls = localplayer:FindFirstChild("leaderstats")
            local c  = ls and ls:FindFirstChild("Cash")
            if c then cfg.StartCash = c.Value end
        end)
    end,
})

SettingsTab:Button({
    Title    = "Stop Script",
    Callback = function()
        GD.stop()
    end,
})

pcall(function()
    local cm = Window.ConfigManager
    if not (cm and cm.CreateConfig) then return end

    addSection(SettingsTab, "Config")

    local configName = "default"
    SettingsTab:Input({
        Title       = "Config Name",
        Default     = configName,
        Placeholder = "config name",
        Callback    = function(v)
            if v and v ~= "" then configName = v end
        end,
    })

    local function build()
        local c = cm:CreateConfig(configName)
        local flags = {
            Speed       = speedEl,
            SelectedCar = carDropdown,
            Mode        = modeEl,
            PoliceStars = starsEl,
            ZeroLag     = lagEl,
            AntiIdle    = idleEl,
        }
        for flag, el in pairs(flags) do
            if el then c:Register(flag, el) end
        end
        return c
    end

    local function notify(ok, okText, err)
        pcall(function()
            Wind:Notify({
                Title    = "Config",
                Content  = ok and okText or tostring(err),
                Type     = ok and "success" or "error",
                Duration = 3,
            })
        end)
    end

    SettingsTab:Button({
        Title    = "Save Config",
        Icon     = "save",
        Callback = function()
            local ok, err = pcall(function() build():Save() end)
            notify(ok, "Saved '" .. configName .. "'", err)
        end,
    })

    SettingsTab:Button({
        Title    = "Load Config",
        Icon     = "play",
        Callback = function()
            local ok, err = pcall(function() build():Load() end)
            notify(ok, "Loaded '" .. configName .. "'", err)
        end,
    })
end)

pcall(function() Window:SelectTab(1) end)
pcall(function()
    if _G.__ProjectsionUIError then
        Wind:Notify({ Title = "Custom UI failed to load", Content = tostring(_G.__ProjectsionUIError), Duration = 25 })
    end
end)

task.defer(function() if cfg.ZeroLag then applyZeroLag(true) end end)

task.spawn(function()
    while GD.alive do
        task.wait(0.5)
        pcall(function()
            local ls    = localplayer:FindFirstChild("leaderstats")
            local cashO = ls and ls:FindFirstChild("Cash")
            local rankO = ls and ls:FindFirstChild("Rank")
            local lvlO  = ls and ls:FindFirstChild("Level")
            local xpO   = localplayer:FindFirstChild("XP")
            local maxO  = localplayer:FindFirstChild("MaxXP")
            local cash  = cashO and cashO.Value or 0
            local rank  = rankO and rankO.Value or "-"
            local level = lvlO and lvlO.Value or 0
            local xp    = xpO and xpO.Value or 0
            local maxXP = maxO and maxO.Value or 0
            local pts   = localplayer:GetAttribute("TrafficRunPoints") or 0
            local combo = localplayer:GetAttribute("DrivingCombo") or 0
            local chase = localplayer:GetAttribute("PoliceChaseCash") or 0
            local earned = math.max(0, cash - cfg.StartCash)

            if cfg.SelectedMode == "Police Chase" and chase > 0 then
                setDesc(earningText, "+$" .. formatCash(earned) .. " (Chase: $" .. formatCash(chase) .. ")")
            else
                setDesc(earningText, "+$" .. formatCash(earned) .. " (Total: $" .. formatCash(cash) .. ")")
            end
            setDesc(pointText, formatCash(pts) .. " PTS (" .. tostring(combo) .. "X Combo)")
            setDesc(rankText, tostring(rank))
            setDesc(levelText, "Level " .. tostring(level))
            setDesc(xpText, formatCash(xp) .. " / " .. formatCash(maxXP))
            setDesc(overtakeText, tostring(cfg.TotalOvertakes))
            if earnChart and os.clock() - lastChartPush >= 5 then
                lastChartPush = os.clock()
                pcall(function() earnChart:Push(earned) end)
            end
        end)
    end
end)

task.spawn(function()
    local waypoints
    local retries = 0
    while not waypoints and retries < 25 and GD.alive do
        task.wait(0.5)
        waypoints = getWaypoints()
        retries += 1
    end
    if not waypoints then
        warn("[GhostDriver] waypoints not found")
        pcall(function()
            Wind:Notify({ Title = "Ghost Driver", Content = "Waypoints not found, farming disabled", Duration = 10 })
        end)
        return
    end

    local function nearestWpIdx(pos)
        local best, idx = math.huge, 1
        for i = 1, #waypoints do
            local a = waypoints[i]
            local b = waypoints[i % #waypoints + 1]
            local closest = closestOnSegment(pos, a, b)
            local d = (pos - closest).Magnitude
            if d < best then best = d; idx = i end
        end
        return idx
    end

    local function nearestPolice(pos)
        local best, closest = math.huge, nil
        for k in pairs(policeSet) do
            if k.Parent then
                local pp = k.PrimaryPart or k:FindFirstChild("CollisionShell") or k:FindFirstChild("DriveSeat")
                if pp then
                    local d = (pp.Position - pos).Magnitude
                    if d < best then best = d; closest = k end
                end
            else
                policeSet[k] = nil
                unregisterModel(k)
            end
        end
        return closest, best
    end

    local function policeRoot(m)
        return m.PrimaryPart or m:FindFirstChild("CollisionShell") or m:FindFirstChild("DriveSeat")
    end

    local function getAChassisValues(vehicle)
        local at = vehicle and vehicle:FindFirstChild("A-Chassis Tune")
        at = at and at:FindFirstChild("A-Chassis Interface")
        return at and at:FindFirstChild("Values")
    end

    local function setPedals(seat, vehicle, throttle, brake)
        pcall(function()
            seat.Throttle      = throttle
            seat.ThrottleFloat = throttle
            local av = getAChassisValues(vehicle)
            if av then
                local t = av:FindFirstChild("Throttle")
                local b = av:FindFirstChild("Brake")
                if t then t.Value = throttle end
                if b and brake then b.Value = brake end
            end
        end)
    end

    local function dismissBusted()
        pcall(function()
            local gui = localplayer.PlayerGui:FindFirstChild("PoliceBustedUI")
            if gui and gui.Enabled then
                local skip = gui:FindFirstChild("Skip", true)
                if skip and skip:IsA("GuiButton") and skip.Visible then pressButton(skip) end
                local close = gui:FindFirstChild("Close", true)
                if close and close:IsA("GuiButton") and close.Visible then pressButton(close) end
            end
        end)
    end

    local wpIdx         = 1
    local laneOff       = 0
    local laneTarget    = 0
    local laneDir       = 1
    local velSmooth     = 0
    local idle          = "IDLE"
    local chaseCashPeak = 0
    local chaseCashTime = 0
    local policeTime    = 0
    local lastT         = os.clock()
    local mph2studs     = 1.76

    local function step()
        if not cfg.AutoFarm then task.wait(0.4) return end

        local vehicle, seat = getVehicle()
        if not vehicle or not seat then
            if spawnCarEvent then
                spawnCarEvent:FireServer(cfg.SelectedCar)
                task.wait(2)
                vehicle, seat = getVehicle()
            end
            if not vehicle or not seat then task.wait(0.5) return end
        end

        if seat.Position.Y > 80 and seat.Position.X > -3800 then
            while isInCombo() and cfg.AutoFarm and GD.alive do
                setVel(seat, Vector3.zero)
                velSmooth = 0
                task.wait(0.5)
            end
            if cfg.SelectedMode == "Police Chase" then
                if not doPolicePad(vehicle, seat) then task.wait(0.5) return end
                task.wait(1)
                vehicle, seat = getVehicle()
                if not vehicle or not seat then task.wait(0.5) return end
                idle          = "WAITING_POLICE"
                policeTime    = os.clock()
                chaseCashPeak = 0
                chaseCashTime = os.clock()
                velSmooth     = 0
            end
            if not teleportDown(vehicle, seat) then task.wait(0.5) return end
            wpIdx = nearestWpIdx(seat.Position)
        end

        if cfg.SelectedMode == "Police Chase" then
            local status = localplayer:GetAttribute("PoliceStatus")
            local wanted = tonumber(localplayer:GetAttribute("Wanted")) or 0
            if status ~= "CHASE" and wanted == 0 and seat.Position.Y < 80 then
                idle      = "IDLE"
                velSmooth = 0
                setVel(seat, Vector3.zero)
                dismissBusted()
                if localplayer:GetAttribute("PoliceBustedScreenActive") then
                    local bt = os.clock()
                    while localplayer:GetAttribute("PoliceBustedScreenActive") and os.clock() - bt < 6 do
                        if not cfg.AutoFarm or not GD.alive then break end
                        dismissBusted()
                        task.wait(0.5)
                    end
                    task.wait(1.5)
                end
                while isInCombo() and cfg.AutoFarm and GD.alive do
                    setVel(seat, Vector3.zero)
                    task.wait(0.5)
                end
                teleportUp(vehicle, seat)
                task.wait(1)
                return
            end
        end

        local pos   = seat.Position
        local atLap = cfg.SelectedMode ~= "Police Chase"
            and wpIdx > 500
            and pos.Z <= 1650 and pos.Z >= 1350
            and pos.X > -3530 and pos.X < -3470

        if atLap then
            teleportUp(vehicle, seat)
            if teleportDown(vehicle, seat) then
                wpIdx = nearestWpIdx(seat.Position)
            else
                task.wait(0.5)
            end
            return
        end

        local now = os.clock()
        local dt  = math.clamp(now - lastT, 0.005, 0.1)
        lastT = now

        local targetSpd = cfg.Speed
        local closestPolice, policeDist = nil, math.huge

        if cfg.SelectedMode == "Police Chase" then
            if cfg.ZeroLag then applyZeroLag() end
            closestPolice, policeDist = nearestPolice(seat.Position)
            if idle == "WAITING_POLICE" then
                targetSpd = 18
                local busted = tonumber(localplayer:GetAttribute("Busted")) or 0
                if busted > 0.01 or policeDist < 85 or os.clock() - policeTime > 8 then
                    idle = "CHASING"
                end
            elseif idle == "CHASING" or idle == "ESCAPING" then
                local cc = tonumber(localplayer:GetAttribute("PoliceChaseCash")) or 0
                if cc > chaseCashPeak then chaseCashPeak = cc; chaseCashTime = os.clock() end
                local cashDone = cc >= maxCash or cc >= 70000
                    or (cc >= 4000 and os.clock() - chaseCashTime > 6)
                if idle == "ESCAPING" or cashDone then
                    idle      = "ESCAPING"
                    targetSpd = 250
                else
                    local busted = tonumber(localplayer:GetAttribute("Busted")) or 0
                    local evade  = tonumber(localplayer:GetAttribute("PoliceEvadeProgress")) or 0
                    local clamp  = math.clamp(cfg.Speed, 75, 105)
                    if evade > 0.03 then
                        targetSpd = evade > 0.4 and 35 or evade > 0.2 and 50 or evade > 0.08 and 65 or 75
                    elseif busted > 0.03 then
                        targetSpd = busted > 0.4 and 160 or busted > 0.2 and 135 or busted > 0.08 and 115 or 100
                    else
                        targetSpd = clamp
                        if policeDist < 45 then
                            targetSpd = clamp + 12
                        elseif policeDist > 160 and policeDist < math.huge then
                            targetSpd = clamp - 12
                        end
                    end
                end
            end
        end

        local wA = waypoints[wpIdx]
        local wB = waypoints[wpIdx % #waypoints + 1]
        local proj, t = closestOnSegment(pos, wA, wB)
        if (pos - proj).Magnitude > 45 then
            wpIdx = nearestWpIdx(pos)
            wA = waypoints[wpIdx]
            wB = waypoints[wpIdx % #waypoints + 1]
            proj, t = closestOnSegment(pos, wA, wB)
        end

        local seg    = wB - wA
        local segMag = seg.Magnitude
        if segMag < 0.001 then
            wpIdx = wpIdx % #waypoints + 1
            waitJitter()
            return
        end
        local dir   = seg.Unit
        local right = Vector3.new(-dir.Z, 0, dir.X).Unit
        local accelRate, brakeRate = 50, 80

        if velSmooth < targetSpd then
            velSmooth = math.min(targetSpd, velSmooth + accelRate * dt)
            setPedals(seat, vehicle, 1, 0)
        elseif velSmooth > targetSpd then
            velSmooth = math.max(targetSpd, velSmooth - brakeRate * dt)
            setPedals(seat, vehicle, 0, 0.4)
        else
            setPedals(seat, vehicle, 0.7, nil)
        end

        local ahead     = (t * segMag) + velSmooth * mph2studs * dt
        local remainSeg = segMag
        local curA, curB = wA, wB
        local curDir = dir
        local guard  = 0

        while ahead >= remainSeg and remainSeg > 0.01 and guard < 50 do
            guard += 1
            wpIdx   = wpIdx % #waypoints + 1
            curA    = waypoints[wpIdx]
            curB    = waypoints[wpIdx % #waypoints + 1]
            local s = curB - curA
            if s.Magnitude < 0.001 then break end
            curDir    = s.Unit
            ahead     = ahead - remainSeg
            remainSeg = s.Magnitude
        end
        local targetPt = curA + curDir * math.clamp(ahead, 0, remainSeg)

        if cfg.SelectedMode == "Police Chase" then
            local cc       = tonumber(localplayer:GetAttribute("PoliceChaseCash")) or 0
            local cashDone = cc >= maxCash or cc >= 70000
                or (cc >= 4000 and os.clock() - chaseCashTime > 6)
            if idle == "ESCAPING" or cashDone then
                pcall(function()
                    local away = CFrame.new(seat.Position - dir * 3500)
                    local done = {}
                    for _, pai in ipairs(CollectionService:GetTagged("PoliceAI")) do
                        if pai:IsA("Model") then
                            done[pai] = true
                            pai:PivotTo(away)
                            local pp = policeRoot(pai)
                            if pp then pp.AssemblyLinearVelocity = Vector3.zero end
                        end
                    end
                    for k in pairs(policeSet) do
                        if not done[k] and k.Parent and k:IsA("Model") then
                            k:PivotTo(away)
                            local pp = policeRoot(k)
                            if pp then pp.AssemblyLinearVelocity = Vector3.zero end
                        end
                    end
                end)
            elseif idle == "CHASING" and closestPolice then
                if not strippedSet[closestPolice] then stripModel(closestPolice) end
                pcall(function()
                    local behindPt = seat.Position - dir * 45
                    local bp = Vector3.new(behindPt.X, seat.Position.Y, behindPt.Z)
                    closestPolice:PivotTo(CFrame.lookAt(bp, bp + dir))
                    local pp = policeRoot(closestPolice)
                    if pp and pp:IsA("BasePart") then
                        pp.AssemblyLinearVelocity = seat.AssemblyLinearVelocity
                    end
                end)
            end
        end

        local near_L, near_C, near_R   = math.huge, math.huge, math.huge
        local block_L, block_C, block_R = false, false, false
        if trafficFolder then
            for _, car in ipairs(trafficFolder:GetChildren()) do
                if not strippedSet[car] then stripModel(car) end
                local hb = car:FindFirstChild("CoreHitbox") or car.PrimaryPart
                if hb then
                    local rel = hb.Position - pos
                    local fwd = rel:Dot(dir)
                    if fwd >= -30 and fwd <= cfg.LookAheadDist then
                        local side = (hb.Position - targetPt):Dot(right)
                        if side < -6.5 then
                            if fwd > 0 then near_L = math.min(near_L, fwd) end
                            if fwd >= -28 and fwd <= 30 then block_L = true end
                        elseif side > 6.5 then
                            if fwd > 0 then near_R = math.min(near_R, fwd) end
                            if fwd >= -28 and fwd <= 30 then block_R = true end
                        else
                            if fwd > 0 then near_C = math.min(near_C, fwd) end
                            if fwd >= -28 and fwd <= 30 then block_C = true end
                        end
                    end
                end
            end
        end

        local free_L = not block_L and near_L > 30
        local free_C = not block_C and near_C > 30
        local free_R = not block_R and near_R > 30
        local lw         = cfg.LaneWidth
        local minClear   = math.clamp(velSmooth * 0.45, 52, 75)
        local mergeClear = minClear + 18

        if laneTarget > 6.5 then
            if near_R < minClear then
                if free_C then
                    laneTarget = 0
                elseif free_L and near_L > near_C then
                    laneTarget = -lw
                    laneDir = -1
                end
            elseif free_C and near_C > mergeClear and near_R > mergeClear then
                laneTarget = 0
            end
        elseif laneTarget < -6.5 then
            if near_L < minClear then
                if free_C then
                    laneTarget = 0
                elseif free_R and near_R > near_C then
                    laneTarget = lw
                    laneDir = 1
                end
            elseif free_C and near_C > mergeClear and near_L > mergeClear then
                laneTarget = 0
            end
        elseif near_C < minClear then
            if free_L and free_R then
                if near_L > minClear and near_R > minClear then
                    laneDir = -laneDir
                    laneTarget = laneDir * lw
                elseif near_L > near_R then
                    laneTarget = -lw
                    laneDir = -1
                elseif near_R > near_L then
                    laneTarget = lw
                    laneDir = 1
                else
                    laneDir = -laneDir
                    laneTarget = laneDir * lw
                end
            elseif free_L then
                laneTarget = -lw
                laneDir = -1
            elseif free_R then
                laneTarget = lw
                laneDir = 1
            end
        else
            laneTarget = 0
        end

        laneOff = laneOff + (laneTarget - laneOff) * math.clamp(dt * cfg.WeaveLerpSpeed, 0, 1)

        local finalPt = targetPt + right * laneOff
        local gp      = Vector3.new(finalPt.X, groundY(finalPt, vehicle), finalPt.Z)
        pivotNoisy(vehicle, CFrame.lookAt(gp, gp + curDir))
        setVel(seat, curDir * (velSmooth * mph2studs))

        if updateSpeedBridge then
            updateSpeedBridge:Fire(math.floor(velSmooth))
        end
        waitJitter()
    end

    while GD.alive do
        local ok, err = pcall(step)
        if not ok then
            warn("[GhostDriver] " .. tostring(err))
            task.wait(1)
        end
    end
end)

function GD.stop()
    GD.alive     = false
    cfg.AutoFarm = false
    if idleConn then idleConn:Disconnect(); idleConn = nil end
    for part, lv in pairs(_lvPool) do
        pcall(function() lv:Destroy() end)
        _lvPool[part] = nil
    end
    pcall(function()
        if Window and Window.Destroy then Window:Destroy() end
    end)
    pcall(function()
        if Wind and Wind.Destroy then Wind:Destroy() end
    end)
end

print("[GhostDriver] loaded - enable Start Farming in the Farming tab")

return GD
