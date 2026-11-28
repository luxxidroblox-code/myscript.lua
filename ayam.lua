local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name             = "Projectsion | Bus Explorer Indonesia",
    LoadingTitle     = "Bus Explorer Indonesia",
    LoadingSubtitle  = "by .projectsion",
    Theme            = "Default",
    ConfigurationSaving = { Enabled = true, FileName = "VoidlineConfig" },
    KeySystem = false,
})

-- ── services ───────────────────────────────────────────────────────────────
local VirtualUser     = game:GetService("VirtualUser")
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local HttpService     = game:GetService("HttpService")

local LP              = Players.LocalPlayer
local Remotes         = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local StatsFolder     = LP:WaitForChild("PlayerData")
local OwnedCarsFolder = StatsFolder:WaitForChild("OwnedCars")
local CarData         = Remotes.GetClientCustomizationData:InvokeServer()
local StartUang       = StatsFolder.Uang.Value
local StartTime       = os.time()

-- ── globals ────────────────────────────────────────────────────────────────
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

-- ── tunables ───────────────────────────────────────────────────────────────
local TWEEN_SPEED      = 100
local ARRIVE_DELAY     = 60
local INCOME_THRESHOLD = 30_000_000
local STAFF_GROUP_ID   = 269201883

-- ── state ──────────────────────────────────────────────────────────────────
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

-- ── recovery state ─────────────────────────────────────────────────────────
local lastCheckpointName   = ""
local lastCheckpointFolder = "Checkpoints"
local isRecovering         = false

-- ── route state ────────────────────────────────────────────────────────────
local RouteData        = {}
local RouteSortedKeys  = {}
local SelectedRouteKey = ""
local LabelToKey       = {}

local StatusLabel, UangLabel, EarningLabel, TimeLabel, FPSLabel, PingLabel
local RouteRewardLabel

-- ── blackscreen ────────────────────────────────────────────────────────────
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
    while task.wait(0.5) do BlackScreen.Enabled = _G.blackscreen end
end)

-- ── anti-afk ──────────────────────────────────────────────────────────────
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

-- ══════════════════════════════════════════════════════════════════════════
-- UNHEARTBEAT — PLAYFAIR BYPASS
--   Runs at identity 2; kills detection hooks on Heartbeat/Stepped/Rendered,
--   then sweeps GC for residual Playfair functions and neutralizes them.
-- ══════════════════════════════════════════════════════════════════════════
local function UnHeartBeat()
    setthreadidentity(2)
    local signals = { RunService.Heartbeat, RunService.Stepped }
    pcall(function() table.insert(signals, RunService.RenderStepped) end)
    for _, signal in ipairs(signals) do
        pcall(function()
            for _, conn in ipairs(getconnections(signal)) do
                pcall(function()
                    local fn = conn.Function
                    if not fn then return end
                    local ok, src = pcall(debug.info, fn, "s")
                    if not ok or not src then return end
                    local lsrc = src:lower()
                    if lsrc:find("playfair")  or lsrc:find("fairplay")
                    or lsrc:find("anticheat") or lsrc:find("anti_cheat")
                    or lsrc:find("cheating")  or lsrc:find("detection") then
                        if conn.Disable    then conn:Disable()
                        elseif conn.Disconnect then conn:Disconnect() end
                    end
                end)
            end
        end)
    end
    if getgc and hookfunction and newcclosure then
        for _, v in pairs(getgc(true)) do
            if type(v) == "function" then
                pcall(function()
                    local ok, src = pcall(debug.info, v, "s")
                    if ok and src then
                        local lsrc = src:lower()
                        if lsrc:find("playfair") or lsrc:find("fairplay") then
                            hookfunction(v, newcclosure(function(...) return end))
                        end
                    end
                end)
            end
        end
    end
    setthreadidentity(7)
end

task.delay(2,  UnHeartBeat)
task.delay(10, UnHeartBeat)
task.delay(30, UnHeartBeat)

-- ══════════════════════════════════════════════════════════════════════════
-- STAFF GROUP KICK
-- ══════════════════════════════════════════════════════════════════════════
local kickedSelf     = true
local checkedPlayers = {}

local function isStaffMember(player)
    if checkedPlayers[player.UserId] ~= nil then return checkedPlayers[player.UserId] end
    local ok, result = pcall(function() return player:IsInGroup(STAFF_GROUP_ID) end)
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
            LP:Kick("\n[Projectsion]\nStaff member detected in server:\n"
                .. p.Name .. " (Group " .. STAFF_GROUP_ID .. ")\nExiting safely.")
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
            LP:Kick("\n[Projectsion]\nStaff member detected: " .. p.Name .. "\nExiting safely.")
        end
    end)
end)

Players.PlayerRemoving:Connect(function(p) checkedPlayers[p.UserId] = nil end)

task.spawn(function()
    while task.wait(8) do
        if kickedSelf then break end
        kickSelfIfStaffPresent()
    end
end)

-- ── format helpers ─────────────────────────────────────────────────────────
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

-- ── unlock helper ──────────────────────────────────────────────────────────
local function unlockVehicle()
    if lockedRootPart and lockedRootPart.Parent then
        lockedRootPart.Anchored               = false
        lockedRootPart.AssemblyLinearVelocity  = Vector3.zero
        lockedRootPart.AssemblyAngularVelocity = Vector3.zero
    end
    lockedRootPart = nil
end

-- ── get owned bus from workspace ───────────────────────────────────────────
local function GetMyBus()
    local spawnedFolder = workspace:FindFirstChild("SpawnedVehicles")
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
    return nil
end

-- ══════════════════════════════════════════════════════════════════════════
-- FLIGHT ENGINE (ported from RideGO — avoidant flight + ground landing)
--   BUS_HOVER      : studs above detected ground during flight
--   BUS_LAND       : studs above ground on final snap
--   BUS_VOID_*     : void-crossing step/step-count/margin/wait
--   BUS_SCAN_*     : lookahead scan step + interval
--   BUS_BRAKE_D/P/J: deceleration ceiling, proportion, jerk
-- ══════════════════════════════════════════════════════════════════════════
local BUS_MAX_SPEED   = 450
local BUS_HOVER       = 8
local BUS_LAND        = 2
local BUS_VOID_STEP   = 300
local BUS_VOID_STEPS  = 40
local BUS_VOID_WAIT   = 0.1
local BUS_VOID_MARGIN = 150
local BUS_SCAN_STEP   = 50
local BUS_SCAN_IVTL   = 0.12
local BUS_RAY_ABOVE   = 1000
local BUS_RAY_LEN     = 5000
local BUS_ACCEL       = 150
local BUS_BRAKE_D     = 100
local BUS_BRAKE_P     = 0.75
local BUS_BRAKE_J     = 120
local BUS_ARRIVE      = 6
local BUS_TURN        = 0.18

local BUS_DOWN    = Vector3.new(0, -1000, 0)
local BUS_OFFSETS = {
    Vector3.new(0,  0,  0),
    Vector3.new(0,  0,  12), Vector3.new(0,  0, -12),
    Vector3.new(12, 0,  0),  Vector3.new(-12, 0,  0),
}

local busRayParams      = RaycastParams.new()
busRayParams.FilterType = Enum.RaycastFilterType.Exclude
local busLastRayBuild   = 0

local function busBuildBlacklist()
    local bl = {}
    local char = LP.Character
    if char then table.insert(bl, char) end
    local bus = GetMyBus()
    if bus then table.insert(bl, bus) end
    return bl
end

local function busRefreshRay(force)
    local now = os.clock()
    if not force and now - busLastRayBuild < 0.5 then return end
    busLastRayBuild = now
    busRayParams.FilterDescendantsInstances = busBuildBlacklist()
end

local function busFindGroundY(origin)
    busRefreshRay(false)
    local highest = nil
    for _, off in ipairs(BUS_OFFSETS) do
        local r = workspace:Raycast(origin + off, BUS_DOWN, busRayParams)
        if r and (not highest or r.Position.Y > highest) then highest = r.Position.Y end
    end
    return highest
end

local function busFindLandingY(origin)
    busRefreshRay(false)
    local start = Vector3.new(origin.X, origin.Y + BUS_RAY_ABOVE, origin.Z)
    local r = workspace:Raycast(start, Vector3.new(0, -BUS_RAY_LEN, 0), busRayParams)
    return r and r.Position.Y or nil
end

local function busHasGroundAt(origin)
    busRefreshRay(false)
    for _, off in ipairs(BUS_OFFSETS) do
        if workspace:Raycast(origin + off, BUS_DOWN, busRayParams) then return true end
    end
    return false
end

local function busBrakeSpeedCap(d)
    if d <= 0 then return 0 end
    local a  = BUS_BRAKE_D * BUS_BRAKE_P
    local r  = BUS_BRAKE_D / BUS_BRAKE_J
    local ar = a * r
    return math.max((-ar + math.sqrt(ar * ar + 8 * a * d)) / 2, 0)
end

local function busGetMovers(primary)
    if not primary then return nil, nil end
    local bv = primary:FindFirstChild("BUS_BV")
    if not bv then
        bv          = Instance.new("BodyVelocity")
        bv.Name     = "BUS_BV"
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.Velocity = Vector3.zero
        bv.Parent   = primary
    end
    local bg = primary:FindFirstChild("BUS_BG")
    if not bg then
        bg           = Instance.new("BodyGyro")
        bg.Name      = "BUS_BG"
        bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        bg.P         = 3000
        bg.D         = 500
        bg.CFrame    = primary.CFrame
        bg.Parent    = primary
    end
    return bv, bg
end

-- ── flyToCheckpoint ────────────────────────────────────────────────────────
--   Straight-line BodyVelocity flight with void scanning + ground tracking.
--   Skips flight entirely when already within BUS_ARRIVE studs of target.
--   Lands on detected ground at arrival; destroys movers after.
local function flyToCheckpoint(targetPos)
    local char = LP.Character or LP.CharacterAdded:Wait()
    local hum  = char:FindFirstChildOfClass("Humanoid")

    local targetModel = char
    local primary     = char:FindFirstChild("HumanoidRootPart")

    if hum and hum.SeatPart then
        local veh = hum.SeatPart:FindFirstAncestorOfClass("Model")
        if veh then
            targetModel = veh
            primary     = veh.PrimaryPart or veh:FindFirstChildWhichIsA("BasePart")
        end
    end
    if not primary then return false end

    local flatTarget = Vector3.new(targetPos.X, 0, targetPos.Z)
    local flatNow    = Vector3.new(primary.Position.X, 0, primary.Position.Z)

    -- Already on top of target — snap and exit, no flight overhead
    if (flatNow - flatTarget).Magnitude <= BUS_ARRIVE then
        targetModel:PivotTo(CFrame.new(targetPos))
        primary.AssemblyLinearVelocity  = Vector3.zero
        primary.AssemblyAngularVelocity = Vector3.zero
        return true
    end

    -- Live noclip during flight: CanCollide only, velocity left to BV
    local noclipConn = RunService.Heartbeat:Connect(function()
        pcall(function()
            for _, p in ipairs(targetModel:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end)
    end)

    pcall(function()
        if targetModel.SetNetworkOwner then targetModel:SetNetworkOwner(LP) end
    end)

    busRefreshRay(true)
    local bv, bg = busGetMovers(primary)
    bv.MaxForce  = Vector3.new(1e9, 1e9, 1e9)
    bv.Velocity  = Vector3.zero
    primary.AssemblyLinearVelocity  = Vector3.zero
    primary.AssemblyAngularVelocity = Vector3.zero
    bg.CFrame    = primary.CFrame

    local curSpeed       = 0
    local curDecel       = 0
    local moveDir        = Vector3.zero
    local smoothedLook   = primary.CFrame
    local nextVoidScanAt = 0
    local minDist        = math.huge
    local reached        = false
    local maxSpd         = math.min(TWEEN_SPEED, BUS_MAX_SPEED)

    local function crossVoid(startPos, dir, voidStartDist)
        -- Brake to full stop before the gap
        local guard = 0
        while curSpeed > 1 and guard < 400 do
            guard += 1
            if not bv.Parent then break end
            local stepDt = math.clamp(RunService.Heartbeat:Wait(), 0.005, 0.1)
            curDecel = math.min(curDecel + BUS_BRAKE_J * stepDt, BUS_BRAKE_D)
            curSpeed = math.max(curSpeed - curDecel * stepDt, 0)
            bv.Velocity = Vector3.new(dir.X * curSpeed, 0, dir.Z * curSpeed)
        end
        curSpeed = 0; curDecel = 0
        if bv.Parent then bv.Velocity = Vector3.zero end
        primary.AssemblyLinearVelocity  = Vector3.zero
        primary.AssemblyAngularVelocity = Vector3.zero
        task.wait(0.3)
        if not _G.AutoFull then return false end

        -- Step back from void edge and begin stepping across
        local safePos = startPos + dir * math.max(0, voidStartDist - 20)
        local safeY   = busFindGroundY(safePos) or startPos.Y
        targetModel:PivotTo(CFrame.new(safePos.X, safeY + BUS_HOVER, safePos.Z))
        primary.AssemblyLinearVelocity  = Vector3.zero
        primary.AssemblyAngularVelocity = Vector3.zero
        smoothedLook = primary.CFrame; bg.CFrame = smoothedLook
        task.wait(0.2)

        local stepPos = Vector3.new(safePos.X, safeY + BUS_HOVER, safePos.Z)
        local landed  = false
        local dFlat   = (Vector3.new(stepPos.X, 0, stepPos.Z) - flatTarget).Magnitude

        for _ = 1, BUS_VOID_STEPS do
            if not _G.AutoFull then return false end
            local stepDist = math.min(BUS_VOID_STEP, dFlat)
            if stepDist < 5 then break end
            local nextPos  = stepPos + dir * stepDist
            local groundYN = busFindLandingY(nextPos)
            local landPos
            if groundYN then
                landPos = Vector3.new(nextPos.X, groundYN + BUS_HOVER, nextPos.Z)
                landed  = true
            else
                landPos = Vector3.new(nextPos.X, stepPos.Y, nextPos.Z)
            end
            targetModel:PivotTo(CFrame.new(landPos))
            primary.AssemblyLinearVelocity  = Vector3.zero
            primary.AssemblyAngularVelocity = Vector3.zero
            smoothedLook = primary.CFrame; bg.CFrame = smoothedLook
            task.wait(BUS_VOID_WAIT)
            stepPos = landPos
            dFlat   = (Vector3.new(stepPos.X, 0, stepPos.Z) - flatTarget).Magnitude
            if landed then break end
        end

        if not landed then
            -- Failed to find ground mid-void — teleport to target Y and continue
            local safeY2 = (busFindLandingY(targetPos) or targetPos.Y) + BUS_HOVER
            targetModel:PivotTo(CFrame.new(targetPos.X, safeY2, targetPos.Z))
            primary.AssemblyLinearVelocity  = Vector3.zero
            primary.AssemblyAngularVelocity = Vector3.zero
            smoothedLook = primary.CFrame; bg.CFrame = smoothedLook
            task.wait(BUS_VOID_WAIT)
        end
        task.wait(0.2)
        return true
    end

    -- Main flight loop: straight line to target, ground-tracked hover
    while _G.AutoFull do
        local dt       = math.clamp(RunService.Heartbeat:Wait(), 0.005, 0.1)
        local nowClock = os.clock()
        if not bv.Parent or not bg.Parent then break end

        local pos      = primary.Position
        local flatPos  = Vector3.new(pos.X, 0, pos.Z)
        local toTarget = flatTarget - flatPos
        local flatDist = toTarget.Magnitude

        if flatDist < minDist then minDist = flatDist end
        local passed = (minDist < BUS_ARRIVE) and (flatDist > minDist + 3)
        if flatDist <= BUS_ARRIVE or passed then reached = true; break end

        local dirTo = toTarget / flatDist

        -- Void lookahead scan every BUS_SCAN_IVTL seconds
        if nowClock >= nextVoidScanAt then
            nextVoidScanAt = nowClock + BUS_SCAN_IVTL
            local ramp      = BUS_BRAKE_D / BUS_BRAKE_J
            local stopDist  = (curSpeed * curSpeed) / (2 * BUS_BRAKE_D) + curSpeed * ramp * 0.5
            local lookAhead = math.min(math.max(150, stopDist + BUS_VOID_MARGIN), 1000, flatDist)
            local voidAt    = nil
            for dv = BUS_SCAN_STEP, lookAhead, BUS_SCAN_STEP do
                if not busHasGroundAt(pos + dirTo * dv) then voidAt = dv; break end
            end
            if voidAt then
                if not crossVoid(pos, dirTo, voidAt) then break end
                curSpeed = 0; curDecel = 0; minDist = math.huge
                nextVoidScanAt = os.clock() + 0.3
                continue
            end
        end

        -- Speed: accelerate to cruise, brake as target closes
        local cap     = math.max(busBrakeSpeedCap(flatDist - 1), 4)
        local desired = math.min(maxSpd, cap)
        if desired >= curSpeed then
            curDecel = 0
            curSpeed = math.min(curSpeed + BUS_ACCEL * dt, desired)
        else
            curDecel = math.min(curDecel + BUS_BRAKE_J * dt, BUS_BRAKE_D)
            curSpeed = math.max(curSpeed - curDecel * dt, desired)
        end

        moveDir     = dirTo
        local velH  = moveDir * curSpeed
        local gY    = busFindGroundY(pos)
        local hoverY= gY and (gY + BUS_HOVER) or pos.Y
        local yVel  = math.clamp((hoverY - pos.Y) * 4, -30, 30)
        bv.Velocity = Vector3.new(velH.X, yVel, velH.Z)

        if curSpeed > 1 then
            local wantLook = CFrame.lookAt(pos, pos + Vector3.new(velH.X, 0, velH.Z))
            smoothedLook   = smoothedLook:Lerp(wantLook, BUS_TURN)
            bg.CFrame      = smoothedLook
        end
    end

    -- Stop all movers
    noclipConn:Disconnect()
    if bv.Parent then bv.Velocity = Vector3.zero end
    primary.AssemblyLinearVelocity  = Vector3.zero
    primary.AssemblyAngularVelocity = Vector3.zero

    -- Ground-land at target: raycast actual surface, sit BUS_LAND studs above it
    if reached then
        local gY    = busFindGroundY(targetPos)
        local snapY = gY and (gY + BUS_LAND) or targetPos.Y
        targetModel:PivotTo(CFrame.new(targetPos.X, snapY, targetPos.Z))
        primary.AssemblyLinearVelocity  = Vector3.zero
        primary.AssemblyAngularVelocity = Vector3.zero
    end

    local cleanBV = primary:FindFirstChild("BUS_BV")
    local cleanBG = primary:FindFirstChild("BUS_BG")
    if cleanBV then cleanBV:Destroy() end
    if cleanBG then cleanBG:Destroy() end

    return reached
end

-- ── continuous building noclip while AutoFull ──────────────────────────────
--   Runs independent of flyToCheckpoint; keeps bus + char non-colliding
--   against world geometry at all times during autofarm.
RunService.Heartbeat:Connect(function()
    if not _G.AutoFull then return end
    pcall(function()
        local char = LP.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
        local bus = GetMyBus()
        if bus then
            for _, p in ipairs(bus:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
    end)
end)

-- ── moveTo: fly straight → ground land → hard snap to checkpoint CFrame ───
local function moveTo(targetPart)
    if not targetPart then return end
    unlockVehicle()

    -- Flight: straight line, void-aware, ground-tracked
    local targetPos = targetPart.Position + Vector3.new(0, 3, 0)
    flyToCheckpoint(targetPos)

    if not _G.AutoFull then return end

    -- Resolve vehicle model after flight (character may have reloaded)
    local char = LP.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local targetModel = char
    if hum and hum.SeatPart then
        local veh = hum.SeatPart:FindFirstAncestorOfClass("Model")
        if veh then targetModel = veh end
    end
    local rootPart = targetModel and (targetModel.PrimaryPart or targetModel:FindFirstChildWhichIsA("BasePart"))
    if not rootPart then return end

    -- Hard snap to checkpoint CFrame (skipped while zone-dwell is active)
    if not isWaitingInZone then
        targetModel:PivotTo(targetPart.CFrame + Vector3.new(0, 3, 0))
        task.wait(0.1)
    end

    rootPart.Anchored               = true
    rootPart.AssemblyLinearVelocity  = Vector3.zero
    rootPart.AssemblyAngularVelocity = Vector3.zero
    lockedRootPart = rootPart
end

-- ── bus list ───────────────────────────────────────────────────────────────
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

-- ── TP locations ───────────────────────────────────────────────────────────
local TP_Locations = {
    ["Dealership"]    = CFrame.new(19830.625,  266.913116,  -27910.4844,
                         0.999847949, 0, 0.017436387, 0, 1, 0, -0.017436387, 0, 0.999847949),
    ["Modifikasi"]    = CFrame.new(12035.499,  -21.3362789,  12740.0605,
                        -0.573599219, 0, 0.81913656,  0, 1, 0, -0.81913656,  0, -0.573599219),
    ["Teleport City"] = CFrame.new(21795.2461, 292.439026,  -40055.918,
                         0.707134247, 0, -0.707079291, 0, 1, 0, 0.707079291, 0, 0.707134247),
}

-- ══════════════════════════════════════════════════════════════════════════
-- ROUTE FETCH + SORT
-- ══════════════════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════════════════
-- PREPARE VEHICLE
-- ══════════════════════════════════════════════════════════════════════════
local function prepareVehicle()
    Remotes.SpawnCar:FireServer(_G.SelectedBus)
    task.wait(2)
    local spawnedFolder = workspace:FindFirstChild("SpawnedVehicles")
    if not spawnedFolder then return end
    local bus = nil
    for _, veh in ipairs(spawnedFolder:GetChildren()) do
        local ownerAttr = veh:GetAttribute("Owner")
        local ownerVal  = veh:FindFirstChild("Owner")
        if (ownerAttr and tostring(ownerAttr) == LP.Name)
        or (ownerVal  and tostring(ownerVal.Value) == LP.Name)
        or veh.Name:find(LP.Name) then
            bus = veh; break
        end
    end
    if not bus then
        local vehicles = spawnedFolder:GetChildren()
        bus = vehicles[#vehicles]
    end
    if not bus then return end
    local seat = bus:FindFirstChild("DriveSeat", true)
    if seat then
        local char = LP.Character or LP.CharacterAdded:Wait()
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then root.CFrame = seat.CFrame + Vector3.new(0, 2, 0) end
        task.wait(0.3)
        local prompt = seat:FindFirstChildWhichIsA("ProximityPrompt", true)
                    or bus:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and fireproximityprompt then fireproximityprompt(prompt) end
    end
end

-- ── getPart helper ─────────────────────────────────────────────────────────
local function getPart(name, folderName)
    local folder = workspace:WaitForChild(folderName, 5)
    if not folder then return nil end
    local part = folder:FindFirstChild(name, true)
    if not part then
        task.wait(0.3)
        part = folder:FindFirstChild(name, true)
    end
    return part
end

-- ══════════════════════════════════════════════════════════════════════════
-- START JOB
-- ══════════════════════════════════════════════════════════════════════════
local function startJob()
    if jobStarted then return end
    if SelectedRouteKey == "" then SetStatus("No route selected."); return end
    SetStatus("Preparing vehicle...")
    prepareVehicle()
    task.wait(2)
    if not _G.AutoFull then return end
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

-- ══════════════════════════════════════════════════════════════════════════
-- CYCLE RESET
-- ══════════════════════════════════════════════════════════════════════════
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
    local bus = GetMyBus()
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

-- ── detect income → trigger cycle reset ───────────────────────────────────
StatsFolder.Uang:GetPropertyChangedSignal("Value"):Connect(function()
    local newMoney = StatsFolder.Uang.Value
    if newMoney > lastMoney then
        local income = newMoney - lastMoney
        pendingIncome = pendingIncome + income
        if not isWebhookRunning and _G.WebhookURL ~= "" and _G.WebhookEnabled then
            isWebhookRunning = true
            task.spawn(function()
                while isWebhookRunning do
                    task.wait(65)
                    if pendingIncome > 0 and _G.WebhookURL ~= "" and _G.WebhookEnabled then
                        pendingIncome = 0
                    end
                    if not _G.AutoFull then isWebhookRunning = false end
                end
            end)
        end
        if _G.AutoFull and not isCycleResetting and income >= INCOME_THRESHOLD then
            task.spawn(doCycleReset)
        end
    end
    lastMoney = newMoney
end)

-- ══════════════════════════════════════════════════════════════════════════
-- CHECKPOINT RECOVERY MONITOR
-- ══════════════════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════════════════
-- BusJobUpdate handler
-- ══════════════════════════════════════════════════════════════════════════
Remotes:WaitForChild("BusJobUpdate").OnClientEvent:Connect(function(action, data)
    if not _G.AutoFull then return end

    if action == "StartCheckpointWait" then
        isWaitingInZone = true
        SetStatus("Waiting in zone...")
        return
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

-- ══════════════════════════════════════════════════════════════════════════
-- WEBHOOK
-- ══════════════════════════════════════════════════════════════════════════
local function getAvatar()
    return "https://www.roblox.com/headshot-thumbnail/image?userId="
        .. LP.UserId .. "&width=420&height=420&format=png"
end

local function sendWebhook(income)
    if _G.WebhookURL == "" or not _G.WebhookURL:find("discord.com") then return end
    _G.CycleCount   = _G.CycleCount + 1
    _G.TotalEarning = _G.TotalEarning + income
    local http_request = request or http_request
        or (syn and syn.request) or (fluxus and fluxus.request)
    local routeDisplay = (RouteData[SelectedRouteKey] and RouteData[SelectedRouteKey].DisplayName)
                      or SelectedRouteKey
    local embed = {
        ["author"] = { ["name"] = "Projectsion Webhook", ["icon_url"] = getAvatar() },
        ["title"]  = "Bus Route Completed",
        ["color"]  = 0xFFFFFF,
        ["fields"] = {
            { ["name"] = "Player",        ["value"] = LP.Name,                          ["inline"] = false },
            { ["name"] = "Cycle Income",  ["value"] = formatRP(income),                 ["inline"] = false },
            { ["name"] = "Route",         ["value"] = routeDisplay,                     ["inline"] = false },
            { ["name"] = "Current Money", ["value"] = formatRP(StatsFolder.Uang.Value), ["inline"] = false },
            { ["name"] = "Total Earning", ["value"] = formatRP(_G.TotalEarning),        ["inline"] = false },
            { ["name"] = "Cycle Count",   ["value"] = tostring(_G.CycleCount),          ["inline"] = false },
            { ["name"] = "Running Time",  ["value"] = getRunningTime(),                 ["inline"] = false },
        },
        ["footer"] = { ["text"] = "Made By Projectsion | " .. os.date("%m/%d/%Y %I:%M %p") }
    }
    local payload = HttpService:JSONEncode({ ["username"] = "Projectsion Reports", ["embeds"] = { embed } })
    if http_request then
        pcall(function()
            http_request({ Url = _G.WebhookURL, Method = "POST",
                Headers = { ["Content-Type"] = "application/json" }, Body = payload })
        end)
    end
end

-- ══════════════════════════════════════════════════════════════════════════
-- STATS LOOP
-- ══════════════════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════════════════
-- UI — MAIN TAB
-- ══════════════════════════════════════════════════════════════════════════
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
                        LP:Kick("\n[Projectsion]\nTarget reached!\nTotal: Rp "
                            .. formatRS(StatsFolder.Uang.Value))
                        break
                    end
                    task.wait(2)
                end
            end)
        end
    end,
})

-- ══════════════════════════════════════════════════════════════════════════
-- UI — ROUTE TAB
-- ══════════════════════════════════════════════════════════════════════════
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
            Rayfield:Notify({
                Title    = "Route Selected",
                Content  = (info.DisplayName or key)
                        .. "\nReward: " .. formatRP(info.Reward or 0)
                        .. "\nCheckpoints: " .. tostring(info.TotalCheckpoints or "?"),
                Duration = 4,
                Image    = "map-pin",
            })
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
            if RouteRewardLabel and SelectedRouteKey ~= "" and RouteData[SelectedRouteKey] then
                local info = RouteData[SelectedRouteKey]
                RouteRewardLabel:Set(
                    "Selected: " .. (info.DisplayName or SelectedRouteKey)
                    .. "  |  Reward: " .. formatRP(info.Reward or 0)
                    .. "  |  " .. tostring(info.TotalCheckpoints or "?") .. " checkpoints"
                )
            end
            Rayfield:Notify({ Title = "Routes Refreshed",
                Content = tostring(#RouteSortedKeys) .. " routes loaded.", Duration = 3, Image = "refresh-cw" })
        else
            Rayfield:Notify({ Title = "Fetch Failed",
                Content = "Could not reach GetAvailableBusRoutes.", Duration = 4, Image = "alert-triangle" })
        end
    end,
})

-- ══════════════════════════════════════════════════════════════════════════
-- UI — CONFIGURATION TAB
-- ══════════════════════════════════════════════════════════════════════════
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
            Rayfield:Notify({ Title = "Webhook Error",
                Content = "Enter a valid Discord Webhook URL first!", Duration = 5, Image = "alert-triangle" })
        end
    end,
})

-- ══════════════════════════════════════════════════════════════════════════
-- UI — SAFETY TAB
-- ══════════════════════════════════════════════════════════════════════════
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
            Rayfield:Notify({ Title = "Detection Off",
                Content = "Enable the toggle first.", Duration = 3, Image = "alert-triangle" })
            return
        end
        kickSelfIfStaffPresent()
        Rayfield:Notify({ Title = "Scan Complete",
            Content = "No staff members found.", Duration = 3, Image = "shield" })
    end,
})

-- ══════════════════════════════════════════════════════════════════════════
-- UI — STATS TAB
-- ══════════════════════════════════════════════════════════════════════════
local StatsTab = Window:CreateTab("Stats", "trending-up")
StatsTab:CreateSection("Info Farm")
StatusLabel  = StatsTab:CreateLabel("Status: Waiting",                   "clock")
UangLabel    = StatsTab:CreateLabel("Uang: Rp " .. formatRS(StartUang),  "banknote")
EarningLabel = StatsTab:CreateLabel("Earning: Rp 0",                     "coins")
TimeLabel    = StatsTab:CreateLabel("Time: 00:00:00",                     "timer")
StatsTab:CreateSection("System Info")
FPSLabel  = StatsTab:CreateLabel("FPS: Scanning...",  "monitor")
PingLabel = StatsTab:CreateLabel("Ping: Scanning...", "wifi")

-- ══════════════════════════════════════════════════════════════════════════
-- UI — MORE FEATURES TAB
-- ══════════════════════════════════════════════════════════════════════════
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
        for _, v in pairs(workspace:GetDescendants()) do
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
        for _, v in pairs(workspace:GetDescendants()) do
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
            local p = workspace:FindFirstChild("BigBus_DealershipPart")
                   and workspace.BigBus_DealershipPart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        elseif SelectedAction == "Modifikasi" then
            local p = workspace.Modif.ModificationTriggerPart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        elseif SelectedAction == "Teleport City" then
            local p = workspace:FindFirstChild("Telportpart")
                   and workspace.Telportpart:FindFirstChild("ProximityPrompt")
            if p then fireproximityprompt(p) end
        end
        SetStatus("Opening " .. SelectedAction)
    end,
})