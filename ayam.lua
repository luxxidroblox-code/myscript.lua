local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name             = "Projectsion | Bus Explorer Indonesia",
    LoadingTitle     = "Bus Explorer Indonesia",
    LoadingSubtitle  = "by .projectsion",
    Theme            = "Default",
    ConfigurationSaving = {
        Enabled  = true,
        FileName = "VoidlineConfig"
    },
    KeySystem = false,
})

local VirtualUser       = game:GetService("VirtualUser")
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local HttpService       = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local LP                = Players.LocalPlayer
local Remotes           = ReplicatedStorage:WaitForChild("Remotes")
local StatsFolder       = LP:WaitForChild("PlayerData")
local OwnedCarsFolder   = StatsFolder:WaitForChild("OwnedCars")
local CarData           = Remotes.GetClientCustomizationData:InvokeServer()
local StartUang         = StatsFolder.Uang.Value
local StartTime         = os.time()

_G.AutoFull        = false
_G.AntiAFK         = true
_G.AutoRejoin      = false
_G.blackscreen     = false
_G.HideChar        = false
_G.SelectedBus     = ""
_G.WebhookURL      = ""
_G.TotalEarning    = 0
_G.CycleCount      = 0
_G.StartTime       = os.time()
_G.AutoKickEnabled = false
_G.WebhookEnabled  = false

local TWEEN_SPEED      = 100
local ARRIVE_DELAY     = 60
local INCOME_THRESHOLD = 30_000_000
local STAFF_GROUP_ID   = 269201883
local RAY_DOWN_DIST    = 500
local BUS_CLEARANCE    = 1.5
local FLINCH_SETTLE    = 0.08
local SETTLE_TICKS     = 12
local STEP_RAY_AHEAD   = 6

local isWaitingInZone      = false
local jobStarted           = false
local TargetUang           = 0
local lastMoney            = StatsFolder.Uang.Value
local SelectedBusToBuy     = ""
local CarListData          = {}
local pendingIncome        = 0
local SelectedAction       = "Dealership"
local SelectedTP           = "Dealership"
local isWebhookRunning     = false
local busOptions           = {}
local isCycleResetting     = false
local lockedRootPart       = nil

local lastCheckpointName   = ""
local lastCheckpointFolder = "Checkpoints"
local isRecovering         = false

local RouteData        = {}
local RouteSortedKeys  = {}
local SelectedRouteKey = ""
local LabelToKey       = {}

local StatusLabel, UangLabel, EarningLabel, TimeLabel, FPSLabel, PingLabel
local RouteRewardLabel

local BlackScreen        = Instance.new("ScreenGui")
BlackScreen.Name         = "ProjectsionBlackout"
BlackScreen.Parent       = game:GetService("CoreGui")
BlackScreen.DisplayOrder = -1
BlackScreen.Enabled      = false

local BSFrame            = Instance.new("Frame")
BSFrame.Parent           = BlackScreen
BSFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
BSFrame.Size             = UDim2.new(1.5, 0, 1.5, 0)
BSFrame.Position         = UDim2.new(-0.25, 0, -0.25, 0)
BSFrame.BorderSizePixel  = 0

task.spawn(function()
    while task.wait(0.5) do
        BlackScreen.Enabled = _G.blackscreen
    end
end)

local function UnHeartBeat()
    local signals = {
        RunService.Heartbeat,
        RunService.Stepped,
        RunService.RenderStepped,
    }
    local corePattern = "^CoreScript"
    for _, signal in ipairs(signals) do
        pcall(function()
            local conns = getconnections(signal)
            for _, conn in ipairs(conns) do
                pcall(function()
                    local info = debug.info(conn.Function, "s")
                    if info and not info:match(corePattern) then
                        local src = info:lower()
                        if src:find("playfab") or src:find("detect") or src:find("anticheat")
                           or src:find("cheat") or src:find("monitor") then
                            conn:Disable()
                        end
                    end
                end)
            end
        end)
    end
end

UnHeartBeat()

local function groundYAt(pos, ignoreList)
    local origin    = Vector3.new(pos.X, pos.Y + 20, pos.Z)
    local direction = Vector3.new(0, -RAY_DOWN_DIST, 0)
    local params    = RaycastParams.new()
    params.FilterType                     = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances     = ignoreList or {}
    local result = Workspace:Raycast(origin, direction, params)
    return result and result.Position.Y or pos.Y
end

local function busHalfHeight(bus)
    if not bus then return 3 end
    local pivot  = bus:GetPivot().Position
    local lowest = pivot.Y
    for _, p in ipairs(bus:GetDescendants()) do
        if p:IsA("BasePart") then
            local bottom = p.Position.Y - p.Size.Y * 0.5
            if bottom < lowest then lowest = bottom end
        end
    end
    return math.max(pivot.Y - lowest, 1)
end

local function anchorModel(model, state)
    if not model then return end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then
            p.Anchored                    = state
            p.AssemblyLinearVelocity      = Vector3.zero
            p.AssemblyAngularVelocity     = Vector3.zero
            if not state then
                p.CanCollide = true
            end
        end
    end
end

local function waitForBusGrounded(bus)
    if not bus then return end
    local root = bus:FindFirstChild("Body", true)
                or bus:FindFirstChildWhichIsA("BasePart")
    if not root then task.wait(0.8); return end
    local prevY  = root.Position.Y
    local stable = 0
    for _ = 1, SETTLE_TICKS do
        task.wait(FLINCH_SETTLE)
        local curY = root.Position.Y
        if math.abs(curY - prevY) < 0.05 then
            stable = stable + 1
            if stable >= 3 then break end
        else
            stable = 0
        end
        prevY = curY
    end
end

local function getCurrentBus()
    local spawnedFolder = Workspace:FindFirstChild("SpawnedVehicles")
    if not spawnedFolder then return nil end
    for _, veh in ipairs(spawnedFolder:GetChildren()) do
        local ownerAttr = veh:GetAttribute("Owner")
        local ownerVal  = veh:FindFirstChild("Owner")
        if (ownerAttr and tostring(ownerAttr) == LP.Name)
        or (ownerVal  and tostring(ownerVal.Value) == LP.Name)
        or veh.Name:find(LP.Name) then
            return veh
        end
    end
end

for _, c in getconnections(LP.Idled) do
    pcall(c.Disable, c)
    pcall(c.Disconnect, c)
end

LP.Idled:Connect(function()
    if _G.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.zero)
    end
end)

local kickedSelf     = true
local checkedPlayers = {}

local function isStaffMember(player)
    if checkedPlayers[player.UserId] ~= nil then
        return checkedPlayers[player.UserId]
    end
    local ok, result = pcall(function()
        return player:IsInGroup(STAFF_GROUP_ID)
    end)
    local inGroup = ok and result == true
    checkedPlayers[player.UserId] = inGroup
    return inGroup
end

local function kickSelfIfStaffPresent()
    if kickedSelf or not _G.AutoKickEnabled then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        if isStaffMember(p) then
            kickedSelf = true
            task.wait(0.2)
            LP:Kick(
                "\n[Projectsion]\nStaff member detected in server:\n"
                .. p.Name .. " (Group " .. STAFF_GROUP_ID .. ")\nExiting safely."
            )
            return
        end
    end
end

Players.PlayerAdded:Connect(function(p)
    if p == LP then return end
    task.delay(2, function()
        if not _G.AutoKickEnabled or kickedSelf then return end
        if isStaffMember(p) then
            kickedSelf = true
            task.wait(0.2)
            LP:Kick(
                "\n[Projectsion]\nStaff member detected: "
                .. p.Name .. "\nExiting safely."
            )
        end
    end)
end)

Players.PlayerRemoving:Connect(function(p)
    checkedPlayers[p.UserId] = nil
end)

task.spawn(function()
    while task.wait(8) do
        if kickedSelf then break end
        kickSelfIfStaffPresent()
    end
end)

local function formatRS(amount)
    local f = tostring(math.floor(amount))
    local k
    while true do
        f, k = string.gsub(f, "^(-?%d+)(%d%d%d)", '%1.%2')
        if k == 0 then break end
    end
    return f
end

local function formatRP(v) return "Rp " .. formatRS(v) end

local function getRunningTime()
    local diff = os.time() - _G.StartTime
    return string.format("%02d:%02d:%02d",
        math.floor(diff/3600), math.floor((diff%3600)/60), diff%60)
end

local function SetStatus(text)
    if StatusLabel then StatusLabel:Set("Status: " .. text) end
end

local function unlockVehicle()
    if lockedRootPart and lockedRootPart.Parent then
        lockedRootPart.Anchored               = false
        lockedRootPart.AssemblyLinearVelocity  = Vector3.zero
        lockedRootPart.AssemblyAngularVelocity = Vector3.zero
    end
    lockedRootPart = nil
end

for _, car in pairs(OwnedCarsFolder:GetChildren()) do
    local carID   = car.Name
    local carInfo = CarData and CarData.CarData_Cars and CarData.CarData_Cars[carID]
    if carInfo then table.insert(busOptions, carID) end
end
if #busOptions == 0 then table.insert(busOptions, "Jetbus_3_RM _SHD") end
_G.SelectedBus = busOptions[1]

local ClientData = Remotes.GetClientCustomizationData:InvokeServer()
if ClientData and ClientData.CarData_Cars then
    for carID in pairs(ClientData.CarData_Cars) do
        table.insert(CarListData, carID)
    end
    table.sort(CarListData)
end

local TP_Locations = {
    ["Dealership"]    = CFrame.new(19830.625,  266.913116,  -27910.4844,  0.999847949, 0,  0.017436387, 0, 1, 0, -0.017436387, 0,  0.999847949),
    ["Modifikasi"]    = CFrame.new(12035.499,  -21.3362789,  12740.0605, -0.573599219, 0,  0.81913656,  0, 1, 0, -0.81913656,  0, -0.573599219),
    ["Teleport City"] = CFrame.new(21795.2461, 292.439026,  -40055.918,   0.707134247, 0, -0.707079291, 0, 1, 0,  0.707079291, 0,  0.707134247),
}

local function buildLabelForKey(key)
    local info = RouteData[key]
    if not info then return key end
    return (info.DisplayName or key)
        .. "  |  " .. formatRP(info.Reward or 0)
        .. "  (" .. tostring(info.TotalCheckpoints or "?") .. " CP)"
end

local function fetchRoutes()
    RouteData       = {}
    RouteSortedKeys = {}
    LabelToKey      = {}
    local ok, result = pcall(function()
        return Remotes:WaitForChild("GetAvailableBusRoutes"):InvokeServer("Baranangsiang")
    end)
    if not ok or type(result) ~= "table" then return false end
    for key, info in pairs(result) do
        RouteData[key] = info
        table.insert(RouteSortedKeys, key)
    end
    table.sort(RouteSortedKeys, function(a, b)
        return (RouteData[a].Reward or 0) > (RouteData[b].Reward or 0)
    end)
    if SelectedRouteKey == "" and #RouteSortedKeys > 0 then
        SelectedRouteKey = RouteSortedKeys[1]
    end
    for _, key in ipairs(RouteSortedKeys) do
        LabelToKey[buildLabelForKey(key)] = key
    end
    return true
end

local function buildRouteOptions()
    local opts = {}
    for _, key in ipairs(RouteSortedKeys) do
        table.insert(opts, buildLabelForKey(key))
    end
    return opts
end

fetchRoutes()

local function prepareVehicle()
    local spawnedFolder = Workspace:FindFirstChild("SpawnedVehicles")

    local existing = getCurrentBus()
    if existing then
        existing:Destroy()
        task.wait(0.5)
    end

    Remotes.SpawnCar:FireServer(_G.SelectedBus)

    if not spawnedFolder then
        spawnedFolder = Workspace:WaitForChild("SpawnedVehicles", 6)
    end
    if not spawnedFolder then return end

    local bus     = nil
    local deadline = tick() + 10
    while tick() < deadline and not bus do
        task.wait(0.2)
        for _, veh in ipairs(spawnedFolder:GetChildren()) do
            local ownerAttr = veh:GetAttribute("Owner")
            local ownerVal  = veh:FindFirstChild("Owner")
            if (ownerAttr and tostring(ownerAttr) == LP.Name)
            or (ownerVal  and tostring(ownerVal.Value) == LP.Name)
            or veh.Name:find(LP.Name) then
                bus = veh; break
            end
        end
    end

    if not bus then
        local vehicles = spawnedFolder:GetChildren()
        bus = vehicles[#vehicles]
    end
    if not bus then return end

    waitForBusGrounded(bus)
    anchorModel(bus, true)

    local seat = bus:FindFirstChild("DriveSeat", true)
    if seat then
        local char = LP.Character or LP.CharacterAdded:Wait()
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
        end
        task.wait(0.2)
        seat.Anchored = false
        local prompt = seat:FindFirstChildWhichIsA("ProximityPrompt", true)
                    or bus:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and fireproximityprompt then
            fireproximityprompt(prompt)
        end
        task.wait(0.6)
        seat.Anchored = true
        seat.AssemblyLinearVelocity  = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
    end

    anchorModel(bus, true)
end

local function getPart(name, folderName)
    local folder = Workspace:WaitForChild(folderName, 5)
    if not folder then return nil end
    local part = folder:FindFirstChild(name, true)
    if not part then
        task.wait(0.3)
        part = folder:FindFirstChild(name, true)
    end
    return part
end

local function moveTo(targetPart)
    if not targetPart then return end
    unlockVehicle()

    local char = LP.Character or LP.CharacterAdded:Wait()
    local bus  = getCurrentBus()

    local rawPos   = targetPart.Position
    local ignoreSet = bus and {bus} or {}
    local surfaceY  = groundYAt(rawPos, ignoreSet)
    local halfH     = bus and busHalfHeight(bus) or 2
    local landY     = surfaceY + halfH + BUS_CLEARANCE
    local targetCF  = CFrame.new(rawPos.X, landY, rawPos.Z)
                    * (targetPart.CFrame - targetPart.CFrame.Position)

    if bus then
        anchorModel(bus, true)

        local startCF  = bus:GetPivot()
        local distance = (targetCF.Position - startCF.Position).Magnitude
        local duration = math.max(distance / TWEEN_SPEED, 0.1)
        local elapsed  = 0

        local noclipConn = RunService.Stepped:Connect(function()
            for _, p in ipairs(bus:GetDescendants()) do
                if p:IsA("BasePart") then
                    p.CanCollide              = false
                    p.AssemblyLinearVelocity  = Vector3.zero
                    p.AssemblyAngularVelocity = Vector3.zero
                end
            end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then
                    p.CanCollide              = false
                    p.AssemblyLinearVelocity  = Vector3.zero
                    p.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)

        while elapsed < duration do
            if not _G.AutoFull then break end
            local dt = RunService.Heartbeat:Wait()
            elapsed  = elapsed + dt
            local alpha   = math.min(elapsed / duration, 1)
            local lerpPos = startCF:Lerp(targetCF, alpha).Position

            local dir3D = (targetCF.Position - startCF.Position).Unit
            local probeOrigin = Vector3.new(
                lerpPos.X + dir3D.X * STEP_RAY_AHEAD,
                lerpPos.Y + 20,
                lerpPos.Z + dir3D.Z * STEP_RAY_AHEAD
            )
            local probeParams = RaycastParams.new()
            probeParams.FilterType                    = Enum.RaycastFilterType.Exclude
            probeParams.FilterDescendantsInstances    = {bus}
            local probe  = Workspace:Raycast(probeOrigin, Vector3.new(0, -RAY_DOWN_DIST, 0), probeParams)
            local probeY = probe and probe.Position.Y or lerpPos.Y
            local safeY  = math.max(lerpPos.Y, probeY + halfH + BUS_CLEARANCE)
            local stepCF = CFrame.new(lerpPos.X, safeY, lerpPos.Z)
                         * (startCF - startCF.Position)

            bus:PivotTo(stepCF)
            for _, p in ipairs(bus:GetDescendants()) do
                if p:IsA("BasePart") then
                    p.AssemblyLinearVelocity  = Vector3.zero
                    p.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end

        local finalSurfY = groundYAt(targetCF.Position, {bus})
        local finalY     = finalSurfY + halfH + BUS_CLEARANCE
        bus:PivotTo(CFrame.new(targetCF.Position.X, finalY, targetCF.Position.Z)
                  * (targetCF - targetCF.Position))

        noclipConn:Disconnect()

        for _, p in ipairs(bus:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanCollide              = true
                p.AssemblyLinearVelocity  = Vector3.zero
                p.AssemblyAngularVelocity = Vector3.zero
            end
        end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true end
        end

        task.wait(0.5)
        anchorModel(bus, true)

        local root = char:FindFirstChild("HumanoidRootPart")
        local seat = bus:FindFirstChild("DriveSeat", true)
        if root and seat then
            root.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
        end
    else
        local rootPart = char:FindFirstChild("HumanoidRootPart")
        if not rootPart then return end

        local surfY   = groundYAt(rawPos, {})
        local charCF  = CFrame.new(rawPos.X, surfY + 3, rawPos.Z)
        local startCF = rootPart.CFrame
        local distance = (charCF.Position - startCF.Position).Magnitude
        local duration = math.max(distance / TWEEN_SPEED, 0.1)
        local elapsed  = 0

        rootPart.Anchored = true

        local noclipConn = RunService.Stepped:Connect(function()
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then
                    p.CanCollide              = false
                    p.AssemblyLinearVelocity  = Vector3.zero
                    p.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)

        while elapsed < duration do
            if not _G.AutoFull then break end
            local dt = RunService.Heartbeat:Wait()
            elapsed  = elapsed + dt
            local alpha   = math.min(elapsed / duration, 1)
            local lerpPos = startCF:Lerp(charCF, alpha).Position

            local probeParams = RaycastParams.new()
            probeParams.FilterType                    = Enum.RaycastFilterType.Exclude
            probeParams.FilterDescendantsInstances    = {char}
            local probe  = Workspace:Raycast(
                Vector3.new(lerpPos.X, lerpPos.Y + 20, lerpPos.Z),
                Vector3.new(0, -RAY_DOWN_DIST, 0),
                probeParams
            )
            local safeY = probe and (probe.Position.Y + 3) or lerpPos.Y
            rootPart.CFrame = CFrame.new(lerpPos.X, math.max(lerpPos.Y, safeY), lerpPos.Z)
        end

        rootPart.CFrame = charCF
        noclipConn:Disconnect()

        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                p.CanCollide = true
            end
        end

        task.wait(0.8)
        rootPart.Anchored                = false
        rootPart.AssemblyLinearVelocity  = Vector3.zero
        rootPart.AssemblyAngularVelocity = Vector3.zero
        task.wait(0.25)
        rootPart.Anchored                = true
        rootPart.AssemblyLinearVelocity  = Vector3.zero
        rootPart.AssemblyAngularVelocity = Vector3.zero
        lockedRootPart = rootPart
    end
end

local function startJob()
    if jobStarted then return end
    if SelectedRouteKey == "" then SetStatus("No route selected."); return end
    SetStatus("Preparing vehicle...")
    prepareVehicle()
    task.wait(1)
    if not _G.AutoFull then return end
    UnHeartBeat()
    SetStatus("Invoke job: " .. SelectedRouteKey)
    local res = Remotes:WaitForChild("StartBusJob"):InvokeServer(SelectedRouteKey, nil)
    if type(res) == "table" and res.success and res.nextCheckpointPartName then
        jobStarted           = true
        lastCheckpointName   = res.nextCheckpointPartName
        lastCheckpointFolder = "Checkpoints"
        SetStatus("Job started — moving to first checkpoint...")
        local part = getPart(res.nextCheckpointPartName, "Checkpoints")
        if part then moveTo(part) end
    else
        SetStatus("Job invoke failed, retrying...")
        task.wait(2)
        if _G.AutoFull then startJob() end
    end
end

local function doCycleReset()
    if isCycleResetting then return end
    isCycleResetting   = true
    isWaitingInZone    = false
    jobStarted         = false
    lastCheckpointName = ""
    unlockVehicle()
    SetStatus("Income detected — waiting 3s...")
    task.wait(3)
    if not _G.AutoFull then isCycleResetting = false; return end
    SetStatus("Destroying bus...")
    local bus = getCurrentBus()
    if bus then bus:Destroy() end
    task.wait(0.5)
    if not _G.AutoFull then isCycleResetting = false; return end
    SetStatus("Resetting character...")
    local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 end
    LP.CharacterAdded:Wait()
    task.wait(1.5)
    if not _G.AutoFull then isCycleResetting = false; return end
    SetStatus("Starting next cycle...")
    isCycleResetting = false
    startJob()
end

StatsFolder.Uang:GetPropertyChangedSignal("Value"):Connect(function()
    local newMoney = StatsFolder.Uang.Value
    if newMoney > lastMoney then
        local income = newMoney - lastMoney
        pendingIncome = pendingIncome + income
        if _G.AutoFull and not isCycleResetting and income >= INCOME_THRESHOLD then
            task.spawn(doCycleReset)
        end
    end
    lastMoney = newMoney
end)

task.spawn(function()
    while task.wait(0.5) do
        if not _G.AutoFull or isRecovering or isCycleResetting then continue end
        if lastCheckpointName == "" then continue end
        local detected = false
        pcall(function()
            for _, sg in ipairs(LP.PlayerGui:GetChildren()) do
                for _, label in ipairs(sg:GetDescendants()) do
                    if label:IsA("TextLabel") or label:IsA("TextButton") then
                        if string.find(string.upper(label.Text), "RETURN TO THE CHECKPOINT") then
                            detected = true; break
                        end
                    end
                end
                if detected then break end
            end
        end)
        if detected then
            isRecovering = true
            SetStatus("Off-track — recovering to checkpoint...")
            local part = getPart(lastCheckpointName, lastCheckpointFolder)
            if part then moveTo(part) end
            task.wait(1)
            isRecovering = false
            SetStatus("Recovered — continuing...")
        end
    end
end)

Remotes:WaitForChild("BusJobUpdate").OnClientEvent:Connect(function(action, data)
    if not _G.AutoFull then return end
    if action == "StartCheckpointWait" then
        isWaitingInZone = true; SetStatus("Waiting in zone..."); return
    end
    if action == "JobSuccess" or action == "JobCancelled" then
        isWaitingInZone    = false
        jobStarted         = false
        lastCheckpointName = ""
        SetStatus(action == "JobSuccess" and "Job success! Restarting..." or "Cancelled. Restarting...")
        task.wait(1)
        if _G.AutoFull then startJob() end
        return
    end
    if type(data) ~= "table" then return end
    local isFinal    = (action == "FinalDestination" or data.isFinalDestination)
    local targetName = isFinal and data.endTriggerPartName
                    or (data.nextCheckpointPartName or data.checkpointPartName)
    local folder     = isFinal and "BusJobEndTriggers" or "Checkpoints"
    if targetName then
        lastCheckpointName   = targetName
        lastCheckpointFolder = folder
        task.spawn(function()
            isWaitingInZone = false
            if isFinal then
                local waitStart = os.clock()
                while _G.AutoFull do
                    local remaining = ARRIVE_DELAY - (os.clock() - waitStart)
                    if remaining <= 0 then break end
                    local secs = math.floor(remaining)
                    local ms   = math.floor((remaining - secs) * 1000)
                    SetStatus(string.format("Arrive in: %02d:%03d", secs, ms))
                    task.wait(0.05)
                end
                if not _G.AutoFull then return end
                SetStatus("Moving to final stop...")
                local part = getPart(targetName, folder)
                if part then moveTo(part) end
                task.wait(1.5)
                if _G.AutoFull and not isCycleResetting and not jobStarted then
                    isWaitingInZone    = false
                    jobStarted         = false
                    lastCheckpointName = ""
                    SetStatus("Cycle done — restarting...")
                    startJob()
                end
            else
                SetStatus("Moving to: " .. targetName)
                local part = getPart(targetName, folder)
                if part then moveTo(part) end
            end
        end)
    end
end)

task.spawn(function()
    while task.wait(1) do
        if UangLabel then
            pcall(function()
                local cur = StatsFolder.Uang.Value
                UangLabel:Set("Uang: Rp " .. formatRS(cur))
                EarningLabel:Set("Earning: Rp " .. formatRS(cur - StartUang))
                local diff = os.time() - StartTime
                TimeLabel:Set(string.format("Time: %02d:%02d:%02d",
                    math.floor(diff/3600), math.floor((diff%3600)/60), diff%60))
                local ping = tonumber(
                    game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
                        :GetValueString():split(" ")[1]) or 0
                PingLabel:Set("Ping: " .. math.floor(ping) .. " ms")
                FPSLabel:Set("FPS: " .. math.floor(1 / task.wait()))
            end)
        end
    end
end)

local MainTab = Window:CreateTab("Main Farm", "play")
MainTab:CreateSection("Autofarm Bus")

MainTab:CreateParagraph({
    Title   = "WARNING",
    Content = "USE JB5 ONLY. Auto-Kick detects group " .. STAFF_GROUP_ID .. " members.",
})

MainTab:CreateToggle({
    Name         = "On Autofarm",
    CurrentValue = false,
    Callback     = function(Value)
        _G.AutoFull = Value
        if Value then
            isWaitingInZone  = false
            jobStarted       = false
            isCycleResetting = false
            UnHeartBeat()
            task.spawn(startJob)
        else
            unlockVehicle()
            isWaitingInZone    = false
            jobStarted         = false
            isCycleResetting   = false
            lastCheckpointName = ""
            SetStatus("Idle")
        end
    end,
})

MainTab:CreateSlider({
    Name         = "Move Speed (studs/s)",
    Range        = { 50, 500 },
    Increment    = 10,
    CurrentValue = TWEEN_SPEED,
    Flag         = "TweenSpeed",
    Callback     = function(Value) TWEEN_SPEED = Value end,
})

MainTab:CreateSlider({
    Name         = "Arrive Delay (seconds)",
    Range        = { 5, 120 },
    Increment    = 5,
    CurrentValue = ARRIVE_DELAY,
    Flag         = "ArriveDelay",
    Callback     = function(Value) ARRIVE_DELAY = Value end,
})

MainTab:CreateToggle({
    Name         = "Black Screen",
    CurrentValue = false,
    Flag         = "BlackScreen",
    Callback     = function(Value) _G.blackscreen = Value end,
})

MainTab:CreateSection("Auto Stop Settings")

MainTab:CreateInput({
    Name                     = "Set Target Money",
    PlaceholderText          = "input your target",
    RemoveTextAfterFocusLost = false,
    Callback = function(Text)
        local cleanNumber = Text:gsub("%.", "")
        TargetUang = tonumber(cleanNumber) or 0
        Rayfield:Notify({ Title = "Target Set", Content = "Target: Rp " .. formatRS(TargetUang), Duration = 3 })
    end,
})

MainTab:CreateToggle({
    Name         = "Enable Auto-Kick on Target",
    CurrentValue = false,
    Flag         = "AutoKick",
    Callback     = function(Value)
        _G.AutoKickEnabled = Value
        if Value then
            task.spawn(function()
                while _G.AutoKickEnabled do
                    if TargetUang > 0 and StatsFolder.Uang.Value >= TargetUang then
                        LP:Kick("\n[Projectsion]\nTarget reached!\nTotal: Rp " .. formatRS(StatsFolder.Uang.Value))
                        break
                    end
                    task.wait(2)
                end
            end)
        end
    end,
})

local RouteTab = Window:CreateTab("Routes", "map-pin")
RouteTab:CreateSection("Select Bus Route")

RouteTab:CreateParagraph({
    Title   = "Route Info",
    Content = "Routes sorted by reward (highest first). Refresh to reload.",
})

local routeOpts    = buildRouteOptions()
local defaultLabel = routeOpts[1] or "No routes loaded"

local RouteDropdown = RouteTab:CreateDropdown({
    Name            = "Available Routes",
    Options         = routeOpts,
    CurrentOption   = { defaultLabel },
    MultipleOptions = false,
    Callback        = function(Option)
        local label = Option[1]
        local key   = LabelToKey[label]
        if key then
            SelectedRouteKey = key
            local info = RouteData[key]
            if RouteRewardLabel then
                RouteRewardLabel:Set(
                    "Selected: " .. (info.DisplayName or key)
                    .. "  |  Reward: " .. formatRP(info.Reward or 0)
                    .. "  |  " .. tostring(info.TotalCheckpoints or "?") .. " checkpoints"
                )
            end
            SetStatus("Route: " .. (info.DisplayName or key))
        end
    end,
})

RouteRewardLabel = RouteTab:CreateLabel(
    #RouteSortedKeys > 0
        and ("Selected: "
            .. (RouteData[SelectedRouteKey] and RouteData[SelectedRouteKey].DisplayName or SelectedRouteKey)
            .. "  |  Reward: " .. formatRP(RouteData[SelectedRouteKey] and RouteData[SelectedRouteKey].Reward or 0)
            .. "  |  " .. tostring(RouteData[SelectedRouteKey] and RouteData[SelectedRouteKey].TotalCheckpoints or "?") .. " checkpoints")
        or "No route loaded.",
    "coins"
)

RouteTab:CreateButton({
    Name     = "Refresh Route List",
    Callback = function()
        if fetchRoutes() then
            local newOpts = buildRouteOptions()
            RouteDropdown:Set(newOpts)
            Rayfield:Notify({ Title = "Routes Refreshed", Content = tostring(#RouteSortedKeys) .. " routes loaded.", Duration = 3, Image = "refresh-cw" })
        else
            Rayfield:Notify({ Title = "Fetch Failed", Content = "Could not reach GetAvailableBusRoutes.", Duration = 4, Image = "alert-triangle" })
        end
    end,
})

local ConfigTab = Window:CreateTab("Configuration", "settings")
ConfigTab:CreateSection("Select Vehicle")

local BusDropdown = ConfigTab:CreateDropdown({
    Name            = "Select Owned Bus",
    Options         = busOptions,
    CurrentOption   = { busOptions[1] },
    MultipleOptions = false,
    Callback        = function(Option)
        _G.SelectedBus = Option[1]
        SetStatus("Selected: " .. _G.SelectedBus)
    end,
})

ConfigTab:CreateButton({
    Name     = "Refresh Garage List",
    Callback = function()
        local newOptions = {}
        for _, car in pairs(OwnedCarsFolder:GetChildren()) do
            table.insert(newOptions, car.Name)
        end
        BusDropdown:Set(newOptions)
    end,
})

ConfigTab:CreateSection("Webhook")

ConfigTab:CreateInput({
    Name                     = "Discord Webhook URL",
    PlaceholderText          = "Paste URL Here",
    RemoveTextAfterFocusLost = false,
    Callback = function(Text)
        _G.WebhookURL = Text
        Rayfield:Notify({ Title = "Webhook Updated", Content = "URL saved.", Duration = 3, Image = "link" })
    end,
})

ConfigTab:CreateToggle({
    Name         = "Enable Webhook Report",
    CurrentValue = false,
    Callback     = function(Value)
        _G.WebhookEnabled = Value
        if Value and (_G.WebhookURL == "" or not _G.WebhookURL:find("discord.com")) then
            Rayfield:Notify({ Title = "Webhook Error", Content = "Enter a valid Discord Webhook URL first!", Duration = 5, Image = "alert-triangle" })
        end
    end,
})

local SafetyTab = Window:CreateTab("Safety", "shield")
SafetyTab:CreateSection("Staff Detection")

SafetyTab:CreateParagraph({
    Title   = "How It Works",
    Content = "Monitors all players for membership in group "
        .. STAFF_GROUP_ID
        .. ". When detected, kicks YOU out of the server safely.",
})

SafetyTab:CreateToggle({
    Name         = "Auto-Kick on Staff Detection",
    CurrentValue = true,
    Flag         = "StaffKick",
    Callback     = function(Value)
        _G.AutoKickEnabled = Value
        kickedSelf = false
        if Value then
            SetStatus("Staff detection: ACTIVE")
            task.spawn(kickSelfIfStaffPresent)
        else
            SetStatus("Staff detection: OFF")
        end
    end,
})

SafetyTab:CreateButton({
    Name     = "Scan Now",
    Callback = function()
        if not _G.AutoKickEnabled then
            Rayfield:Notify({ Title = "Detection Off", Content = "Enable the toggle first.", Duration = 3, Image = "alert-triangle" })
            return
        end
        kickSelfIfStaffPresent()
        Rayfield:Notify({ Title = "Scan Complete", Content = "No staff members found.", Duration = 3, Image = "shield" })
    end,
})

SafetyTab:CreateSection("Playfab Bypass")

SafetyTab:CreateButton({
    Name     = "Re-run UnHeartBeat",
    Callback = function()
        UnHeartBeat()
        Rayfield:Notify({ Title = "UnHeartBeat", Content = "Playfab detection heartbeats disconnected.", Duration = 3, Image = "shield" })
    end,
})

local StatsTab = Window:CreateTab("Stats", "trending-up")
StatsTab:CreateSection("Info Farm")
StatusLabel  = StatsTab:CreateLabel("Status: Waiting",                    "clock")
UangLabel    = StatsTab:CreateLabel("Uang: Rp " .. formatRS(StartUang),   "banknote")
EarningLabel = StatsTab:CreateLabel("Earning: Rp 0",                       "coins")
TimeLabel    = StatsTab:CreateLabel("Time: 00:00:00",                       "timer")

StatsTab:CreateSection("System Info")
FPSLabel  = StatsTab:CreateLabel("FPS: Scanning...",  "monitor")
PingLabel = StatsTab:CreateLabel("Ping: Scanning...", "wifi")

local MoreTab = Window:CreateTab("More Features", "plus-circle")
MoreTab:CreateSection("Important Features")

MoreTab:CreateToggle({
    Name         = "Anti-AFK System",
    CurrentValue = true,
    Flag         = "AntiAFK",
    Callback     = function(Value)
        _G.AntiAFK = Value
        SetStatus(_G.AntiAFK and "Anti-AFK Enabled" or "Anti-AFK Disabled")
    end,
})

MoreTab:CreateToggle({
    Name         = "Auto Rejoin",
    CurrentValue = false,
    Flag         = "AutoRejoin",
    Callback     = function(Value) _G.AutoRejoin = Value end,
})

MoreTab:CreateSection("Visual & Performance")

MoreTab:CreateButton({
    Name     = "Hide All Names",
    Callback = function()
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("BillboardGui") then v:Destroy() end
        end
        SetStatus("Names Hidden")
    end,
})

MoreTab:CreateToggle({
    Name         = "Hide Character",
    CurrentValue = false,
    Flag         = "HideChar",
    Callback     = function(Value)
        local char = LP.Character
        if char then
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") or part:IsA("Decal") then
                    part.Transparency = Value and 1 or 0
                end
            end
        end
    end,
})

MoreTab:CreateButton({
    Name     = "FPS Boost",
    Callback = function()
        for _, v in pairs(Workspace:GetDescendants()) do
            if v:IsA("Part") or v:IsA("UnionOperation") or v:IsA("MeshPart") then
                v.Material = Enum.Material.SmoothPlastic
            elseif v:IsA("Decal") or v:IsA("Texture") then
                v:Destroy()
            end
        end
        SetStatus("FPS Boosted")
    end,
})

MoreTab:CreateSection("Auto Buy Bus")

MoreTab:CreateDropdown({
    Name            = "Select Bus to Purchase",
    Options         = CarListData,
    CurrentOption   = { CarListData[1] or "None" },
    MultipleOptions = false,
    Callback        = function(Option) SelectedBusToBuy = Option[1] end,
})

MoreTab:CreateButton({
    Name     = "Purchase Selected Bus",
    Callback = function()
        if SelectedBusToBuy == "" or SelectedBusToBuy == "None" then
            Rayfield:Notify({ Title = "Error", Content = "Select a bus first!", Duration = 3 })
            return
        end
        local success, err = pcall(function()
            Remotes:WaitForChild("BuyCar"):FireServer(SelectedBusToBuy)
        end)
        SetStatus(success and ("Bought: " .. SelectedBusToBuy) or "Purchase Failed!")
        if not success then warn("Purchase error: " .. tostring(err)) end
    end,
})

MoreTab:CreateSection("World Teleport")

MoreTab:CreateDropdown({
    Name            = "Select TP Destination",
    Options         = { "Dealership", "Modifikasi", "Teleport City" },
    CurrentOption   = { "Dealership" },
    MultipleOptions = false,
    Callback        = function(Option) SelectedTP = Option[1] end,
})

MoreTab:CreateButton({
    Name     = "Teleport Now",
    Callback = function()
        local targetCF = TP_Locations[SelectedTP]
        if LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
            LP.Character:PivotTo(targetCF)
            SetStatus("Teleported to " .. SelectedTP)
        end
    end,
})

MoreTab:CreateSection("Open UI / Actions")

MoreTab:CreateDropdown({
    Name            = "Select Menu to Open",
    Options         = { "Dealership", "Modifikasi", "Teleport City" },
    CurrentOption   = { "Dealership" },
    MultipleOptions = false,
    Callback        = function(Option) SelectedAction = Option[1] end,
})

MoreTab:CreateButton({
    Name     = "Open Selected Menu",
    Callback = function()
        if SelectedAction == "Dealership" then
            local p = Workspace:FindFirstChild("BigBus_DealershipPart")
                   and Workspace.BigBus_DealershipPart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        elseif SelectedAction == "Modifikasi" then
            local p = Workspace.Modif.ModificationTriggerPart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        elseif SelectedAction == "Teleport City" then
            local p = Workspace:FindFirstChild("Telportpart")
                   and Workspace.Telportpart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        end
        SetStatus("Opening " .. SelectedAction)
    end,
})
