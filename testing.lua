if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(5)

if not getgenv() then return end
if getgenv().__LUXXID_ADONIS_BYPASSED then return end
getgenv().__LUXXID_ADONIS_BYPASSED = true

local DEBUG = false

local hadIdentity = type(
setthreadidentity) == "function"
if hadIdentity then pcall(setthreadidentity, 2) end

local hookedDetect = false
local hookedKill   = false
local detectFnRef  = nil

pcall(function()
    for _, v in next, getgc(true) do
        if type(v) == "table" then
            local det  = rawget(v, "Detected")
            local kill = rawget(v, "Kill")

            if not hookedDetect and type(det) == "function" then
                detectFnRef = det
                local ok = pcall(function()
                    hookfunction(det, function(Action, Info, NoCrash)
                        if DEBUG then
                            warn("Adonis Detected bypassed: " .. tostring(Action))
                        end
                        return true
                    end)
                end)
                hookedDetect = ok
            end

            if not hookedKill and type(kill) == "function" then
                local ok = pcall(function()
                    hookfunction(kill, function(Info)
                        if DEBUG then
                            warn("Adonis Kill bypassed: " .. tostring(Info))
                        end
                    end)
                end)
                hookedKill = ok
            end
        end
    end
end)

local renv = getrenv and getrenv() or nil
local realDebugInfo = (renv and renv.debug and renv.debug.info)
                     or debug.info

if type(realDebugInfo) == "function" then
    pcall(function()
        local wrapped = newcclosure(function(fnOrLevel, what)
            if fnOrLevel == detectFnRef then
                return {
                    source  = "=[C]",
                    short_src = "[C]",
                    what    = "C",
                    linedefined = -1,
                    lastlinedefined = -1,
                    currentline = -1,
                    namewhat = "",
                    name = "",
                    nups = 0,
                    nparams = 0,
                    isvararg = false,
                }
            end
            return realDebugInfo(fnOrLevel, what)
        end)
        hookfunction(realDebugInfo, wrapped)
    end)
end

if hadIdentity then pcall(setthreadidentity, 7) end

pcall(function()
    local networkPause = game:GetService('CoreGui').RobloxGui:FindFirstChild('CoreScripts/NetworkPause')
    if networkPause then networkPause:Destroy() end
end)

local HttpService       = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local Players           = game:GetService("Players")
local LP                = Players.LocalPlayer
local RunService        = game:GetService("RunService")
local PlayerData        = LP:WaitForChild("PlayerData")
local UserInputService  = game:GetService("UserInputService")
local Workspace         = game:GetService("Workspace")
local TeleportService   = game:GetService("TeleportService")
local GuiService        = game:GetService("GuiService")
local VIM               = game:GetService("VirtualInputManager")

local AUTOEXEC_URL = "https://raw.githubusercontent.com/luxxidroblox-code/myscript.lua/refs/heads/main/testing.lua"

local queueTeleport = queue_on_teleport
    or (syn and syn.queue_on_teleport)
    or (fluxus and fluxus.queue_on_teleport)

local queuedOnce = false

local function queueSelf()
    if queuedOnce then return true end
    if not queueTeleport or AUTOEXEC_URL == "" then return false end
    local payload = 'if not game:IsLoaded() then game.Loaded:Wait() end\n'
        .. 'loadstring(game:HttpGet("' .. AUTOEXEC_URL .. '"))()'
    local ok = pcall(queueTeleport, payload)
    if ok then queuedOnce = true end
    return ok
end

getgenv().__PROJECTSION_AUTOEXEC = getgenv().__PROJECTSION_AUTOEXEC == nil and true or getgenv().__PROJECTSION_AUTOEXEC

if getgenv().__PROJECTSION_AUTOEXEC then queueSelf() end

Players.LocalPlayer.OnTeleport:Connect(function()
    if getgenv().__PROJECTSION_AUTOEXEC then queueSelf() end
end)

local CourierSettings = require(ReplicatedStorage:WaitForChild("Delivery System"):WaitForChild("Settings"))
local MachinePrompt   = workspace.BaristaJob.Interactions.MachinePart.MachinePart.MachinePrompt
local RegisterPrompt  = workspace.BaristaJob.Interactions.RegisterPart.RegisterPart.RegisterPrompt
local SupplyPrompt    = workspace.BaristaJob.Interactions.SupplyPart.SupplyPart.SupplyPrompt
local JobPrompt       = workspace.BaristaJob.Interactions.StartPart.StartPart.JobPrompt

local SupplyCF        = CFrame.new(-5116.78418, 5.78931046, -670.858887)
local MachineCF       = CFrame.new(-4997.1665, 1.58353043, -795.047607)
local RegisterCF      = CFrame.new(-4994.06934, 1.30402756, -760.247437)
local StartJobCF      = CFrame.new(-4989.80078, 5.30382967, -715.013062)
local TAKE_BOX_CFRAME = CFrame.new(-5105.61182, 4.48948574, -3758.98267)
local TAKE_PROMPT     = workspace:WaitForChild("Livrason"):WaitForChild("Take1"):WaitForChild("Take"):WaitForChild("ProximityPrompt")

_G.AutofarmCourier      = false
_G.CourierSpeedMin      = 150
_G.CourierSpeedMax      = 330
_G.CourierSitDelay      = 1
_G.CourierWalkDelay     = 2
_G.AutoFarmBarista      = false
_G.BaristaSpeedMin      = 200
_G.BaristaSpeedMax      = 380
_G.AutoPoliceEnabled    = false
_G.blackscreen          = false
_G.RejoinTriggered      = false

_G.AutoWebhook  = false
_G.WebhookURL   = ""
_G.TotalEarning = 0
_G.CycleCount   = 0

_G.CourierEarned    = 0
_G.BaristaEarned    = 0
_G.PoliceEarned     = 0
_G.AutoDriveEarned  = 0
_G.RideGOEarned     = 0

local LastActivity    = tick()
local lastMoney       = PlayerData.RPValue.Value
local pendingIncome   = 0
local isRunning       = false
local WaktuKosong     = nil

local AutoPoliceConfig = {
    TeleportSpeed    = {min = 200, max = 300},
    PostTeleportWait = {min = 2,   max = 4},
    WalkTimeout      = 10,
    TargetOffset     = 15,
    LoopDelay        = 1
}

local ActiveConnections = {}
local NeedJobRefresh, RequestingJob = false, false
local TeleportActive    = false
local missionsCompleted = 0
local AnchoredPartsList = {}
local ActiveMissions    = Workspace:WaitForChild("ActiveMissions", 10)

local function rngSpeed(minSpd, maxSpd)
    local a = minSpd + math.random() * (maxSpd - minSpd)
    local b = minSpd + math.random() * (maxSpd - minSpd)
    return (a + b) / 2
end

local _activeSeconds = 0
local _farmTickStart = nil

local function _syncFarmTimer()
    local anyActive = _G.AutofarmCourier or _G.AutoFarmBarista
        or _G.AutoPoliceEnabled or _G.AutoDriveActive or _G.RideGOEnabled
    if anyActive and not _farmTickStart then
        _farmTickStart = tick()
    elseif not anyActive and _farmTickStart then
        _activeSeconds = _activeSeconds + (tick() - _farmTickStart)
        _farmTickStart = nil
    end
end

local function getActiveSeconds()
    if _farmTickStart then return _activeSeconds + (tick() - _farmTickStart) end
    return _activeSeconds
end

local function formatTime(secs)
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    local s = math.floor(secs % 60)
    return string.format("%02d:%02d:%02d", h, m, s)
end

local function formatRP(v)
    local s         = string.format("%.0f", v)
    local formatted = s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
    return "RP. " .. formatted
end

local function computeRPH()
    local secs = getActiveSeconds()
    if secs < 60 then return "—" end
    return formatRP((_G.TotalEarning / secs) * 3600) .. "/h"
end

local function generateRandomName()
    local chars  = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local length = math.random(12, 24)
    local result = ""
    for i = 1, length do
        result = result .. string.sub(chars, math.random(1, #chars), math.random(1, #chars))
    end
    return result
end

local function getRunningTimeWall()
    if not _G._wallStart then return "00:00:00" end
    local diff = os.time() - _G._wallStart
    return string.format("%02d:%02d:%02d",
        math.floor(diff / 3600), math.floor((diff % 3600) / 60), diff % 60)
end

local function sendWebhook(income, target)
    if _G.WebhookURL == "" or not _G.WebhookURL:find("discord.com") then return end
    _G.CycleCount = _G.CycleCount + 1
    local currentMoney = PlayerData.RPValue.Value
    local http_request  = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
    local embed = {
        ["author"] = {["name"] = "Projectsion Webhook"},
        ["title"]  = "Cycle Completed",
        ["color"]  = 0xFFFFFF,
        ["fields"] = {
            {["name"] = "Username",      ["value"] = LP.Name,                               ["inline"] = false},
            {["name"] = "Cycle Income",  ["value"] = formatRP(income),                      ["inline"] = false},
            {["name"] = "Target",        ["value"] = formatRP(target),                      ["inline"] = false},
            {["name"] = "Current Money", ["value"] = formatRP(currentMoney) .. " (Est)",    ["inline"] = false},
            {["name"] = "Total Earning", ["value"] = formatRP(_G.TotalEarning) .. " (Est)", ["inline"] = false},
            {["name"] = "Running Time",  ["value"] = getRunningTimeWall(),                  ["inline"] = false},
        },
        ["footer"] = {["text"] = "Made By Projectsion | " .. os.date("%m/%d/%Y %I:%M %p")}
    }
    local payload = HttpService:JSONEncode({["username"] = "Projectsion Reports", ["embeds"] = {embed}})
    if http_request then
        pcall(function()
            http_request({
                Url     = _G.WebhookURL,
                Method  = "POST",
                Headers = {["Content-Type"] = "application/json"},
                Body    = payload
            })
        end)
    end
end

local BlackScreen = Instance.new("ScreenGui")
local Frame       = Instance.new("Frame")
if gethui then
    BlackScreen.Parent = gethui()
else
    BlackScreen.Parent = game:GetService("CoreGui") or LP.PlayerGui
end
BlackScreen.Name         = generateRandomName()
Frame.Name               = generateRandomName()
BlackScreen.DisplayOrder = -1
BlackScreen.Enabled      = false
Frame.Parent             = BlackScreen
Frame.BackgroundColor3   = Color3.fromRGB(0, 0, 0)
Frame.Size               = UDim2.new(1.5, 0, 1.5, 0)
Frame.Position           = UDim2.new(-0.25, 0, -0.25, 0)
Frame.BorderSizePixel    = 0

local function updateBlackScreen()
    _syncFarmTimer()
    BlackScreen.Enabled = false
end

local statTimer   = nil
local statRPH     = nil
local statTotal   = nil
local statBalance = nil
local statBreak   = nil

local function pushEarningStats()
    pcall(function() statTotal:SetDesc(formatRP(_G.TotalEarning)) end)
    pcall(function() statRPH:SetDesc(computeRPH()) end)
    pcall(function()
        statBreak:SetDesc(string.format(
            "Courier: %s\nBarista: %s\nPolice: %s\nRideGO: %s",
            formatRP(_G.CourierEarned),
            formatRP(_G.BaristaEarned),
            formatRP(_G.PoliceEarned),
            formatRP(_G.RideGOEarned)
        ))
    end)
end

local _lastNotifText = ""

task.spawn(function()
    local ok, NOTIF = pcall(function()
        return LP:WaitForChild("PlayerGui", 30)
            :WaitForChild("MainUI", 30)
            :WaitForChild("Frame4", 30)
            :WaitForChild("NOTIF", 30)
    end)
    if not ok or not NOTIF then return end

    NOTIF:GetPropertyChangedSignal("Text"):Connect(function()
        local text = NOTIF.Text
        if text == "" then
            _lastNotifText = ""
            return
        end
        if text == _lastNotifText then return end
        _lastNotifText = text

        if text:find("NC_SHIFT_LIMIT")
            or text:lower():find("shift limit")
            or text:lower():find("shift kurir") then
            return
        end

        local digits = text:gsub("[^%d]", "")
        if digits ~= "" then
            local amount = tonumber(digits) or 0
            if amount > 0 then
                _G.TotalEarning = _G.TotalEarning + amount
                if _G.AutofarmCourier       then _G.CourierEarned   = _G.CourierEarned   + amount
                elseif _G.AutoFarmBarista   then _G.BaristaEarned   = _G.BaristaEarned   + amount
                elseif _G.AutoPoliceEnabled then _G.PoliceEarned    = _G.PoliceEarned    + amount
                elseif _G.AutoDriveActive   then _G.AutoDriveEarned = _G.AutoDriveEarned + amount
                elseif _G.RideGOEnabled     then _G.RideGOEarned    = _G.RideGOEarned    + amount
                end
                pushEarningStats()
            end
        end
    end)
end)

PlayerData.RPValue.Changed:Connect(function(newMoney)
    if newMoney > lastMoney then
        local gained = newMoney - lastMoney
        pendingIncome = pendingIncome + gained
        if not isRunning then
            isRunning = true
            task.spawn(function()
                while isRunning do
                    task.wait(60)
                    if pendingIncome > 0 and _G.WebhookURL ~= "" then
                        sendWebhook(pendingIncome, 0)
                        pendingIncome = 0
                    end
                    if not _G.AutofarmCourier and not _G.AutoFarmBarista
                    and not _G.AutoPoliceEnabled and not _G.AutoDriveActive
                    and not _G.RideGOEnabled then isRunning = false end
                end
            end)
        end
    end
    lastMoney = newMoney
end)

task.spawn(function()
    local VirtualUser = game:GetService("VirtualUser")
    game:GetService("Players").LocalPlayer.Idled:Connect(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

pcall(function()
    local getconnections = getconnections or get_signal_cons
    if getconnections then
        for _, conn in ipairs(getconnections(LP.Idled)) do
            if conn.Disable then conn:Disable() elseif conn.Disconnect then conn:Disconnect() end
        end
    end
end)

local idledConn = LP.Idled:Connect(function()
    pcall(function()
        local VirtualUser = game:GetService("VirtualUser")
        VirtualUser:CaptureController()
        VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
        task.wait(0.2)
        VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
    end)
end)
table.insert(ActiveConnections, idledConn)

local function SwitchToCourier()
    local TeamRemote = ReplicatedStorage:FindFirstChild("TeamChangeRequest", true)
    if TeamRemote then
        if not LP.Team or LP.Team.Name ~= "Courier" then
            TeamRemote:FireServer("Courier", 11378976, 0, 0, "Detector")
            task.wait(1.5)
        end
    end
end

local function Tween(targetCFrame, keepSit)
    local Char = LP.Character
    local Root = Char and Char:FindFirstChild("HumanoidRootPart")
    local Hum  = Char and Char:FindFirstChild("Humanoid")
    if not Root or not Hum then return end
    pcall(function()
        local seat = Hum.SeatPart
        if seat then
            local weld = seat:FindFirstChild("SeatWeld")
            if weld then weld:Destroy() end
        end
        Hum.Sit = false
        Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
        local attempts = 0
        while not Hum.Sit and _G.AutofarmCourier and attempts < 3 do
            Hum.Sit = true
            task.wait(0.2)
            attempts = attempts + 1
        end
        task.wait(0.2)
        local sitDelay = tonumber(_G.CourierSitDelay) or 0
        if sitDelay > 0 and _G.AutofarmCourier then task.wait(sitDelay) end
    end)
    if Char then
        for _, part in ipairs(Char:GetDescendants()) do
            if part:IsA("BasePart") then pcall(function() part.Anchored = false end) end
        end
    end
    local currentPos = Root.Position
    local targetPos  = targetCFrame.Position
    local distance   = (targetPos - currentPos).Magnitude
    local minSpd     = tonumber(_G.CourierSpeedMin) or 150
    local maxSpd     = tonumber(_G.CourierSpeedMax) or 330
    if minSpd > maxSpd then minSpd, maxSpd = maxSpd, minSpd end
    local speed      = minSpd + math.random() * (maxSpd - minSpd)
    local duration   = distance / math.max(speed, 1)
    if duration > 0 then
        local gyro     = Instance.new("BodyGyro")
        gyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
        gyro.P         = 1e5
        gyro.D         = 500
        gyro.CFrame    = targetCFrame
        gyro.Parent    = Root
        Root.Anchored  = false
        local startTime = os.clock()
        while os.clock() - startTime < duration do
            if not _G.AutofarmCourier then break end
            local alpha = math.clamp((os.clock() - startTime) / duration, 0, 1)
            pcall(function()
                Root.Velocity    = Vector3.new(0, 0, 0)
                Root.RotVelocity = Vector3.new(0, 0, 0)
                Root.CFrame      = CFrame.new(currentPos:Lerp(targetPos, alpha)) * targetCFrame.Rotation
                gyro.CFrame      = targetCFrame
            end)
            RunService.Heartbeat:Wait()
        end
        pcall(function() Root.CFrame = targetCFrame end)
        gyro:Destroy()
    else
        Char:PivotTo(targetCFrame)
    end
    pcall(function()
        Root.Velocity    = Vector3.new(0, 0, 0)
        Root.RotVelocity = Vector3.new(0, 0, 0)
    end)
    if not keepSit then
        Hum.Sit = false
        Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
        task.wait(0.15)
        Hum.Jump = true
        task.wait(0.1)
    end
end

local function AutoEquipBox()
    local Char = LP.Character
    if not Char or not Char:FindFirstChild("Humanoid") then return false end
    local held = Char:FindFirstChildOfClass("Tool")
    if held and held.Name:lower() == "box" then return true end
    local bp = LP:FindFirstChild("Backpack")
    if bp then
        for _, item in pairs(bp:GetChildren()) do
            if item:IsA("Tool") and item.Name:lower() == "box" then
                Char.Humanoid:EquipTool(item)
                return true
            end
        end
    end
    return false
end

local function GetActivePoint()
    for _, folder in ipairs(CourierSettings.Folder.Location:GetChildren()) do
        local block  = folder:FindFirstChild("Block")
        local prompt = block and block:FindFirstChildOfClass("ProximityPrompt")
        if prompt and (prompt.Enabled or folder:FindFirstChild("POINT").billboardgui.Enabled) then
            return block, prompt
        end
    end
    return nil, nil
end

local LastDeliveredBlock = nil
local LastDeliveredAt    = 0

local function GetActivePointEx()
    local block, prompt = GetActivePoint()
    if block and block == LastDeliveredBlock and (os.clock() - LastDeliveredAt) < 4 then
        return nil, nil
    end
    return block, prompt
end

local function CourierSit()
    local Char = LP.Character
    local Hum  = Char and Char:FindFirstChildOfClass("Humanoid")
    if not Hum or Hum.Health <= 0 then return false end
    Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
    local attempts = 0
    while not Hum.Sit and _G.AutofarmCourier and attempts < 5 do
        Hum.Sit = true
        task.wait(0.2)
        attempts = attempts + 1
    end
    return Hum.Sit
end

local function CourierStand()
    local Char = LP.Character
    local Hum  = Char and Char:FindFirstChildOfClass("Humanoid")
    local Root = Char and Char:FindFirstChild("HumanoidRootPart")
    if not Hum or not Root then return end
    pcall(function()
        local seat = Hum.SeatPart
        if seat then
            local weld = seat:FindFirstChild("SeatWeld")
            if weld then weld:Destroy() end
        end
        Hum.Sit = false
        Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
    end)
    pcall(function()
        Root.Velocity    = Vector3.new(0, 0, 0)
        Root.RotVelocity = Vector3.new(0, 0, 0)
    end)
    task.wait(0.15)
end

local function CourierWalkTo(targetPos)
    local flatTarget = Vector3.new(targetPos.X, 0, targetPos.Z)
    local startTime  = os.clock()
    while _G.AutofarmCourier and os.clock() - startTime < 12 do
        local Char = LP.Character
        local Hum  = Char and Char:FindFirstChildOfClass("Humanoid")
        local Root = Char and Char:FindFirstChild("HumanoidRootPart")
        if not Hum or not Root or Hum.Health <= 0 then return false end
        if Hum.SeatPart or Hum.Sit then CourierStand() end
        local flatDist = (flatTarget - Vector3.new(Root.Position.X, 0, Root.Position.Z)).Magnitude
        if flatDist <= 4 then break end
        Hum:MoveTo(Vector3.new(targetPos.X, Root.Position.Y, targetPos.Z))
        task.wait(0.1)
    end
    pcall(function()
        local Char = LP.Character
        local Hum  = Char and Char:FindFirstChildOfClass("Humanoid")
        local Root = Char and Char:FindFirstChild("HumanoidRootPart")
        if not Hum or not Root then return end
        Hum:MoveTo(Root.Position)
        local flatDist = (flatTarget - Vector3.new(Root.Position.X, 0, Root.Position.Z)).Magnitude
        if flatDist > 8 then
            Root.CFrame      = CFrame.new(Vector3.new(targetPos.X, Root.Position.Y, targetPos.Z))
            Root.Velocity    = Vector3.new(0, 0, 0)
            Root.RotVelocity = Vector3.new(0, 0, 0)
        end
    end)
    task.wait(0.15)
    return true
end

local function CourierArrivalCFrame(blockCFrame)
    local Char = LP.Character
    local Root = Char and Char:FindFirstChild("HumanoidRootPart")
    local targetPos = blockCFrame.Position
    if not Root then return blockCFrame * CFrame.new(0, 2, 0) end
    local flatDir = Vector3.new(Root.Position.X - targetPos.X, 0, Root.Position.Z - targetPos.Z)
    if flatDir.Magnitude < 0.5 then flatDir = Vector3.new(0, 0, 1) end
    flatDir = flatDir.Unit
    local standPos = targetPos + flatDir * 8 + Vector3.new(0, 2, 0)
    return CFrame.lookAt(standPos, Vector3.new(targetPos.X, standPos.Y, targetPos.Z))
end

local function CourierWaitForNextDestination(maxWait)
    CourierSit()
    local startTime = os.clock()
    local lastSitAt = os.clock()
    while _G.AutofarmCourier do
        local block, prompt = GetActivePointEx()
        if block and prompt then return block, prompt end
        if (os.clock() - lastSitAt) > 2 then
            local Char = LP.Character
            local Hum  = Char and Char:FindFirstChildOfClass("Humanoid")
            if Hum and Hum.Health > 0 and not Hum.Sit then CourierSit() end
            lastSitAt = os.clock()
        end
        if maxWait and (os.clock() - startTime) >= maxWait then break end
        task.wait(0.5)
    end
    return nil, nil
end

task.spawn(function()
    while true do
        task.wait(1)
        if _G.AutofarmCourier then
            SwitchToCourier()
            local Char = LP.Character or LP.CharacterAdded:Wait()
            local Hum  = Char:WaitForChild("Humanoid")
            local Root = Char:WaitForChild("HumanoidRootPart")
            if not (Hum and Root and Hum.Health > 0) then continue end
            local BoxTempatAmbil = workspace:FindFirstChild("Livrason")
                                   and workspace.Livrason:FindFirstChild("Take1")
            local TargetBlock, TargetPrompt = GetActivePointEx()
            local hasBox = AutoEquipBox()
            if not BoxTempatAmbil or (hasBox and not TargetBlock) then
                if hasBox and _G.AutofarmCourier then CourierWaitForNextDestination(5) end
                task.wait(1)
                continue
            end
            if not AutoEquipBox() then
                if not WaktuKosong then WaktuKosong = os.clock() end
                if (os.clock() - WaktuKosong) >= 240 then
                    game:GetService("ReplicatedStorage")
                        :WaitForChild("JobEvents")
                        :WaitForChild("TeamChangeRequest")
                        :FireServer("Civilian", 0, 0, 0, "Detector")
                    WaktuKosong = nil
                    repeat task.wait(1)
                    until (LP.Team and LP.Team.Name == "Civilian") or not _G.AutofarmCourier
                    task.wait(15)
                    continue
                end
                Tween(TAKE_BOX_CFRAME, false)
                task.wait(0.4)
                if _G.AutofarmCourier and TAKE_PROMPT.Enabled then
                    fireproximityprompt(TAKE_PROMPT)
                    task.wait(1.5)
                end
            else
                WaktuKosong = nil
                if TargetBlock and TargetPrompt then
                    task.wait(math.random(0, 1))
                    Tween(CourierArrivalCFrame(TargetBlock.CFrame), false)
                    local walkDelay = tonumber(_G.CourierWalkDelay) or 0
                    if walkDelay > 0 and _G.AutofarmCourier then task.wait(walkDelay) end
                    if _G.AutofarmCourier then
                        CourierWalkTo(TargetBlock.Position)
                        AutoEquipBox()
                        task.wait(0.2)
                        if TargetPrompt.Enabled then
                            fireproximityprompt(TargetPrompt)
                            task.wait(0.6)
                        end
                        LastDeliveredBlock = TargetBlock
                        LastDeliveredAt    = os.clock()
                        CourierSit()
                        CourierWaitForNextDestination(6)
                        task.wait(1)
                    end
                end
            end
        else
            WaktuKosong = nil
        end
    end
end)

local function GetBaristaElements()
    local Gui = LP.PlayerGui:FindFirstChild("BaristaGUI")
    if Gui then
        local OrderText = Gui:FindFirstChild("StatusFrame") and Gui.StatusFrame:FindFirstChild("OrderText")
        local Minigame  = Gui:FindFirstChild("MinigameFrame")
        return Gui, OrderText, Minigame
    end
    return nil, nil, nil
end

local function GetRemote(name)
    for _, v in pairs(game:GetDescendants()) do
        if v:IsA("RemoteEvent") and v.Name == name then return v end
    end
    return nil
end

local function BypassTP(targetCF)
    local Char = LP.Character or LP.CharacterAdded:Wait()
    local Hum  = Char:WaitForChild("Humanoid")
    local Root = Char:WaitForChild("HumanoidRootPart")
    if Hum and Root then
        local distance  = (Root.Position - targetCF.Position).Magnitude
        local tripSpeed = rngSpeed(_G.BaristaSpeedMin, _G.BaristaSpeedMax)
        local duration  = distance / tripSpeed
        Hum.Sit = true
        task.wait(0.5)
        local info  = TweenInfo.new(duration, Enum.EasingStyle.Linear)
        local tween = TweenService:Create(Root, info, {CFrame = targetCF})
        tween:Play()
        tween.Completed:Wait()
        task.wait(0.3)
        Hum.Sit = false
    end
end

local function ExecuteStartSequence()
    local tr = GetRemote("TeamChangeRequest")
    if LP.Team and LP.Team.Name ~= "Barista" and tr then
        tr:FireServer("Barista", 11378976, 0, 0, "Detector")
        task.wait(2.5)
    end
    BypassTP(StartJobCF)
    task.wait(0.8)
    if JobPrompt and JobPrompt.Enabled then
        fireproximityprompt(JobPrompt)
    end
    LastActivity = tick()
end

task.spawn(function()
    while task.wait(0.6) do
        if _G.AutoFarmBarista then
            local _, OrderTextLabel, MinigameFrame = GetBaristaElements()
            if tick() - LastActivity >= 240 then ExecuteStartSequence() end
            if OrderTextLabel then
                local txt      = OrderTextLabel.Text:lower()
                local isBroken = (OrderTextLabel.TextColor3.R > 0.8 and (txt:find("break") or txt:find("down")))
                if isBroken then
                    BypassTP(SupplyCF)
                    task.wait(0.5)
                    fireproximityprompt(SupplyPrompt)
                    LastActivity = tick()
                    task.wait(0.5)
                    BypassTP(MachineCF)
                    fireproximityprompt(MachinePrompt)
                elseif MachinePrompt.Enabled and not (MinigameFrame and MinigameFrame.Visible) then
                    BypassTP(MachineCF)
                    fireproximityprompt(MachinePrompt)
                    LastActivity = tick()
                    repeat task.wait(0.5) LastActivity = tick()
                    until not (MinigameFrame and MinigameFrame.Visible) or not _G.AutoFarmBarista
                elseif RegisterPrompt.Enabled and not (MinigameFrame and MinigameFrame.Visible) then
                    task.wait(0.5)
                    BypassTP(RegisterCF)
                    task.wait(0.5)
                    fireproximityprompt(RegisterPrompt)
                    LastActivity = tick()
                end
            end
        end
    end
end)

RunService.Heartbeat:Connect(function()
    local _, _, MinigameFrame = GetBaristaElements()
    if _G.AutoFarmBarista and MinigameFrame and MinigameFrame.Visible then
        local tz = MinigameFrame:FindFirstChild("TargetZone", true)
        if tz then tz.Size = UDim2.new(1, 0, 1, 0); tz.Position = UDim2.new(0, 0, 0, 0) end
    end
end)

local function getPoliceUI()
    local pGui = LP:FindFirstChild("PlayerGui")
    return pGui and pGui:FindFirstChild("PoliceUI")
end

local function GetLocationLabelText()
    local ui    = getPoliceUI()
    local label = ui and ui:FindFirstChild("LocationLabel", true)
    return label and label.Text
end

local function WaitUntilAssigned()
    while _G.AutoPoliceEnabled and GetLocationLabelText() == "Awaiting assignment..." do task.wait(0.5) end
end

local function GetObjectiveProgress()
    local ui    = getPoliceUI()
    local label = ui and ui:FindFirstChild("ObjectiveLabel", true)
    if label and label.Text then
        local text = label.Text:gsub("%s+", "")
        if text == "" then return "empty", nil end
        local current, target = label.Text:match("(%d+)/(%d+)")
        if current and target then return tonumber(current), tonumber(target) end
    end
    return nil, nil
end

local function GetObjectiveDetailedProgress()
    local ui    = getPoliceUI()
    local label = ui and ui:FindFirstChild("ObjectiveLabel", true)
    if label and label.Text then
        local text = label.Text:lower()
        if text:gsub("%s+", "") == "" then return nil, nil, nil, nil end
        local currentLines, targetLines = text:match("(%d+)/(%d+)%s+police%s+line")
        local currentCones, targetCones = text:match("(%d+)/(%d+)%s+cone")
        if not currentLines and not currentCones then
            local cur, tar = text:match("(%d+)/(%d+)")
            if cur and tar then
                if text:find("cone") then currentCones, targetCones = cur, tar else currentLines, targetLines = cur, tar end
            end
        end
        return tonumber(currentLines), tonumber(targetLines), tonumber(currentCones), tonumber(targetCones)
    end
    return nil, nil, nil, nil
end

local function UnanchorAll()
    for _, part in ipairs(AnchoredPartsList) do
        if part and part.Parent then pcall(function() part.Anchored = false end) end
    end
    table.clear(AnchoredPartsList)
    local Character = LP.Character
    if Character then
        for _, part in ipairs(Character:GetDescendants()) do
            if part:IsA("BasePart") then pcall(function() part.Anchored = false end) end
        end
    end
    local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
    if Humanoid then
        pcall(function()
            local seat = Humanoid.SeatPart
            if seat then local weld = seat:FindFirstChild("SeatWeld") if weld then weld:Destroy() end end
            Humanoid.Sit = false
            Humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
            task.wait(0.15)
            Humanoid.Jump = true
            local HRP = Character:FindFirstChild("HumanoidRootPart")
            if HRP then HRP.CFrame = HRP.CFrame + Vector3.new(0, 0.5, 0) end
        end)
    end
end

local function SafePoliceTeleport(targetCFrame, bypassChecks, preventUnsit, skipSit)
    if not bypassChecks and not _G.AutoPoliceEnabled then return end
    local Character = LP.Character
    local Humanoid  = Character and Character:FindFirstChildOfClass("Humanoid")
    local HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
    if not Humanoid or not HRP then return end
    TeleportActive = true
    pcall(function()
        local isDriving  = (Humanoid.SeatPart ~= nil and Humanoid.SeatPart:IsA("VehicleSeat"))
        local destCFrame = targetCFrame + (isDriving and Vector3.new(0, 10, 0) or Vector3.new(0, 1.5, 0))
        local mainPart, vehicle = HRP, nil
        if isDriving then
            local seat = Humanoid.SeatPart
            vehicle    = seat:FindFirstAncestorOfClass("Model")
            mainPart   = (vehicle and vehicle.PrimaryPart) or seat
        else
            local distance = (destCFrame.Position - HRP.Position).Magnitude
            if distance > 80 then skipSit = false end
            if Humanoid.SeatPart then
                pcall(function()
                    local seat = Humanoid.SeatPart
                    local weld = seat:FindFirstChild("SeatWeld")
                    if weld then weld:Destroy() end
                    Humanoid.Sit = false
                    task.wait(0.1)
                end)
            end
            if not skipSit then
                Humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
                if not Humanoid.Sit then
                    local attempts = 0
                    while not Humanoid.Sit and _G.AutoPoliceEnabled and attempts < 3 do
                        Humanoid.Sit = true
                        task.wait(0.2)
                        attempts = attempts + 1
                    end
                    task.wait(0.2)
                end
            end
        end
        if Character then
            for _, part in ipairs(Character:GetDescendants()) do
                if part:IsA("BasePart") then pcall(function() part.Anchored = false end) end
            end
        end
        local currentPos = mainPart.Position
        local targetPos  = destCFrame.Position
        local distance   = (targetPos - currentPos).Magnitude
        local speedConf  = AutoPoliceConfig.TeleportSpeed
        local speed      = speedConf.min + math.random() * (speedConf.max - speedConf.min)
        local duration   = distance / speed
        if duration > 0 then
            if isDriving then
                if vehicle then
                    for _, p in ipairs(vehicle:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = false end end
                end
                mainPart.Velocity, mainPart.RotVelocity = Vector3.new(0,0,0), Vector3.new(0,0,0)
                local tween = TweenService:Create(mainPart, TweenInfo.new(duration, Enum.EasingStyle.Linear), {CFrame = destCFrame})
                local connection; connection = RunService.Stepped:Connect(function()
                    if tween.PlaybackState == Enum.PlaybackState.Playing then
                        pcall(function()
                            mainPart.Velocity, mainPart.RotVelocity = Vector3.new(0,0,0), Vector3.new(0,0,0)
                            if vehicle and vehicle.PrimaryPart then
                                vehicle.PrimaryPart.Velocity = Vector3.new(0,0,0)
                                vehicle.PrimaryPart.RotVelocity = Vector3.new(0,0,0)
                            end
                        end)
                    else if connection then connection:Disconnect() end end
                end)
                tween:Play()
                tween.Completed:Wait()
                if connection then connection:Disconnect() end
            else
                local gyro        = Instance.new("BodyGyro")
                gyro.MaxTorque    = Vector3.new(1e6, 1e6, 1e6)
                gyro.P            = 1e5
                gyro.D            = 500
                gyro.CFrame       = destCFrame
                gyro.Parent       = HRP
                HRP.Anchored = false
                local startTime = os.clock()
                while os.clock() - startTime < duration do
                    if not _G.AutoPoliceEnabled then break end
                    local alpha = math.clamp((os.clock() - startTime) / duration, 0, 1)
                    pcall(function()
                        HRP.Velocity, HRP.RotVelocity = Vector3.new(0,0,0), Vector3.new(0,0,0)
                        HRP.CFrame  = CFrame.new(currentPos:Lerp(targetPos, alpha)) * destCFrame.Rotation
                        gyro.CFrame = destCFrame
                    end)
                    RunService.Heartbeat:Wait()
                end
                pcall(function() HRP.CFrame = destCFrame end)
                gyro:Destroy()
            end
            mainPart.Velocity, mainPart.RotVelocity = Vector3.new(0,0,0), Vector3.new(0,0,0)
        else
            if isDriving then
                if vehicle then vehicle:PivotTo(destCFrame) else mainPart.CFrame = destCFrame end
            else
                Character:PivotTo(destCFrame)
            end
        end
        if not preventUnsit then
            if not isDriving and Humanoid then
                Humanoid.Sit = false
                Humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
            end
            UnanchorAll()
        end
        local postWait = AutoPoliceConfig.PostTeleportWait
        if postWait and not skipSit then task.wait(math.random(postWait.min, postWait.max)) end
    end)
    TeleportActive = false
end

local function FindMissionPart(missionModel)
    local part = missionModel:FindFirstChild("Part")
    if not part then
        for _, desc in ipairs(missionModel:GetDescendants()) do
            if desc:IsA("BasePart") and desc.Name ~= "Batas" then part = desc break end
        end
    end
    return part
end

local function GetPrompt(missionModel, targetPart)
    local prompt = targetPart and (targetPart:FindFirstChildOfClass("ProximityPrompt") or targetPart:FindFirstChild("ProximityPrompt", true))
    return prompt or missionModel:FindFirstChildOfClass("ProximityPrompt") or missionModel:FindFirstChild("ProximityPrompt", true)
end

local function DisableToolScripts(tool)
    if not tool then return end
    pcall(function()
        local handler = tool:FindFirstChild("PlacementHandler")
        if handler then handler.Disabled = true; handler:Destroy() end
    end)
end

local function EquipToolByName(toolName)
    local Character = LP.Character
    local Humanoid  = Character and Character:FindFirstChildOfClass("Humanoid")
    if not Humanoid then return false end
    if Humanoid.Sit or Humanoid.SeatPart then
        pcall(function()
            local seat = Humanoid.SeatPart
            if seat then local weld = seat:FindFirstChild("SeatWeld") if weld then weld:Destroy() end end
            Humanoid.Sit = false
            Humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
            task.wait(0.15)
            Humanoid.Jump = true
        end)
        task.wait(0.8)
    end
    local equippedTool = Character:FindFirstChild(toolName)
    if equippedTool then DisableToolScripts(equippedTool) return true end
    local tool = LP.Backpack:FindFirstChild(toolName)
    if tool then
        DisableToolScripts(tool)
        pcall(function() tool.Parent = Character end)
        task.wait(0.5)
        return true
    end
    return false
end

local function FirePrompt(prompt, targetPart)
    if not prompt or not prompt.Enabled then return false end
    pcall(function()
        prompt.RequiresLineOfSight = false
        if prompt.MaxActivationDistance < 100 then prompt.MaxActivationDistance = 100 end
    end)
    local Character = LP.Character
    local HRP    = Character and Character:FindFirstChild("HumanoidRootPart")
    local target = targetPart or prompt.Parent
    for attempt = 1, 3 do
        if not _G.AutoPoliceEnabled then break end
        if not prompt or not prompt.Parent or not prompt.Enabled then return true end
        if HRP and target and target:IsA("BasePart") then
            pcall(function()
                HRP.CFrame = CFrame.new(HRP.Position, Vector3.new(target.Position.X, HRP.Position.Y, target.Position.Z))
                local cam  = Workspace.CurrentCamera
                if cam then cam.CFrame = CFrame.new(cam.CFrame.Position, target.Position) end
            end)
            task.wait(0.2)
        end
        local triggered = false
        if fireproximityprompt then
            local success = pcall(function() fireproximityprompt(prompt) end)
            if success then
                task.wait(0.5)
                if not prompt or not prompt.Parent or not prompt.Enabled then triggered = true; break end
            end
        end
        if not triggered and prompt and prompt.Parent and prompt.Enabled then
            pcall(function()
                prompt:InputHoldBegin()
                task.wait(prompt.HoldDuration + 0.3)
                prompt:InputHoldEnd()
            end)
            task.wait(0.5)
            if not prompt or not prompt.Parent or not prompt.Enabled then triggered = true; break end
        end
    end
    return not (prompt and prompt.Parent and prompt.Enabled)
end

local function RequestPoliceJob()
    local ui        = getPoliceUI()
    local container = ui and ui:FindFirstChild("Container")
    if container and container.Visible then return end
    RequestingJob = true
    pcall(function()
        local isAlreadyPolice = (LP.Team and LP.Team.Name == "Police")
        if not isAlreadyPolice then
            local JobEvents = ReplicatedStorage:WaitForChild("JobEvents", 10)
            local Event     = JobEvents and JobEvents:WaitForChild("TeamChangeRequest", 10)
            if Event then Event:FireServer("Police", 0, 0, 1428858969, "Detector") task.wait(2) end
        end
        local Character = LP.Character
        while not Character or not Character.Parent or not Character:FindFirstChildOfClass("Humanoid")
            or Character:FindFirstChildOfClass("Humanoid").Health <= 0 do
            if not _G.AutoPoliceEnabled then break end
            task.wait(0.25)
            Character = LP.Character
        end
        NeedJobRefresh = false
        if Character then
            local HRP = Character:WaitForChild("HumanoidRootPart", 10)
            if HRP then
                SafePoliceTeleport(CFrame.new(2839.58398, 3.48455882, -838.377747, 0.999973476, -2.63135558e-08, 0.00728388596, 2.71063172e-08, 1, -1.08738945e-07, -0.00728388596, 1.08933499e-07, 0.999973476))
                UnanchorAll()
                task.wait(1.5)
                local PoliceJob = Workspace:WaitForChild("PoliceJob", 10)
                local Start     = PoliceJob and PoliceJob:WaitForChild("Start", 10)
                local TOMBOL    = Start and Start:WaitForChild("ProximityPrompt", 10)
                if TOMBOL then
                    task.wait(1)
                    if fireproximityprompt then
                        pcall(function() fireproximityprompt(TOMBOL) end)
                    else
                        pcall(function()
                            TOMBOL:InputHoldBegin()
                            task.wait(TOMBOL.HoldDuration + 0.1)
                            TOMBOL:InputHoldEnd()
                        end)
                    end
                    task.wait(1)
                end
            end
        end
    end)
    RequestingJob = false
end

local function GetRandomPointInPart(part)
    local size = part.Size
    return part.Position + Vector3.new(
        (math.random() - 0.5) * (size.X * 0.8),
        size.Y / 2,
        (math.random() - 0.5) * (size.Z * 0.8)
    )
end

local function GetConePlacementZones(missionModel)
    local zones = {}
    for _, desc in ipairs(missionModel:GetDescendants()) do
        if desc:IsA("BasePart") and desc.Name:find("ConePlacementZone") then table.insert(zones, desc) end
    end
    return zones
end

local function PlaceConeAtZone(zonePart)
    local Character = LP.Character
    local HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
    if not HRP then return false end
    local targetPos = GetRandomPointInPart(zonePart)
    SafePoliceTeleport(CFrame.new(targetPos + Vector3.new(0, 1.5, 0)), nil, false, true)
    if not _G.AutoPoliceEnabled then return false end
    local tool = LP.Backpack:FindFirstChild("TrafficCone") or Character:FindFirstChild("TrafficCone")
    if tool then
        DisableToolScripts(tool)
        local initialCount = GetObjectiveProgress() or 0
        EquipToolByName("TrafficCone")
        pcall(function()
            HRP.CFrame = CFrame.new(HRP.Position, Vector3.new(zonePart.Position.X, zonePart.Position.Y, zonePart.Position.Z))
            local cam  = Workspace.CurrentCamera
            if cam then cam.CFrame = CFrame.new(cam.CFrame.Position, zonePart.Position) end
        end)
        task.wait(0.2)
        local remote = tool:FindFirstChild("PlaceConeEvent") or tool:FindFirstChildOfClass("RemoteEvent")
        if remote then pcall(function() remote:FireServer(targetPos, HRP.CFrame) end) end
        task.wait(0.3)
        local startPlaceTime, success = os.clock(), false
        while os.clock() - startPlaceTime < 3 do
            local currentCount, targetCount = GetObjectiveProgress()
            if currentCount == "empty" or (tonumber(currentCount) or 0) > initialCount then success = true break end
            task.wait(0.15)
        end
        if not success then
            pcall(function() tool:Activate() end)
            task.wait(1)
            if (GetObjectiveProgress() or 0) > initialCount then success = true end
        end
        return success or (GetObjectiveProgress() and true or false)
    end
    return false
end

local function GetLinePlacementZones(missionModel)
    local zones = {}
    for _, desc in ipairs(missionModel:GetDescendants()) do
        if desc:IsA("BasePart") and desc.Name:find("LinePlacementZone") then table.insert(zones, desc) end
    end
    return zones
end

local function PlaceLineAtZone(zonePart)
    local Character = LP.Character
    local HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
    if not HRP then return false end
    local targetPos = GetRandomPointInPart(zonePart)
    SafePoliceTeleport(CFrame.new(targetPos + Vector3.new(0, 1.5, 0)), nil, false, true)
    if not _G.AutoPoliceEnabled then return false end
    local tool = LP.Backpack:FindFirstChild("PoliceLine") or Character:FindFirstChild("PoliceLine")
    if tool then
        DisableToolScripts(tool)
        local initialLines = GetObjectiveDetailedProgress()
        local initialCount = initialLines or 0
        EquipToolByName("PoliceLine")
        pcall(function()
            HRP.CFrame = CFrame.new(HRP.Position, Vector3.new(zonePart.Position.X, zonePart.Position.Y, zonePart.Position.Z))
            local cam  = Workspace.CurrentCamera
            if cam then cam.CFrame = CFrame.new(cam.CFrame.Position, zonePart.Position) end
        end)
        task.wait(0.2)
        local remote = tool:FindFirstChildOfClass("RemoteEvent")
        if remote then pcall(function() remote:FireServer(targetPos, HRP.CFrame) end) end
        task.wait(0.3)
        local startPlaceTime, success = os.clock(), false
        while os.clock() - startPlaceTime < 3 do
            local currentLines = GetObjectiveDetailedProgress()
            if not currentLines or currentLines > initialCount then success = true break end
            task.wait(0.15)
        end
        if not success then
            pcall(function() tool:Activate() end)
            task.wait(1)
            local finalLines = GetObjectiveDetailedProgress()
            if finalLines and finalLines > initialCount then success = true end
        end
        return success
    end
    return false
end

local function GetSuspectHP()
    local ui    = getPoliceUI()
    local label = ui and ui:FindFirstChild("ObjectiveLabel", true)
    if label and label.Text then
        local text = label.Text:lower()
        local currentHP, maxHP = text:match("suspect%s*%(%s*(%d+)%s*/%s*(%d+)%s*hp%)")
        if currentHP and maxHP then return tonumber(currentHP), tonumber(maxHP) end
    end
    return nil, nil
end

local function NeutralizeSuspect(missionModel, suspect)
    local Character = LP.Character
    local HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
    if not HRP then return end
    local suspectHRP = suspect:FindFirstChild("HumanoidRootPart") or suspect.PrimaryPart or suspect:FindFirstChild("Head") or suspect:FindFirstChildOfClass("Part")
    EquipToolByName("Baton")
    local lastHitTime   = 0
    local lastEquipTime = 0
    while _G.AutoPoliceEnabled and missionModel.Parent and suspect.Parent do
        local curHP, maxHP = GetSuspectHP()
        Character = LP.Character
        HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
        if not HRP then task.wait(0.5) continue end
        local tool = Character:FindFirstChild("Baton")
        if not tool then
            if os.clock() - lastEquipTime > 2 then EquipToolByName("Baton") lastEquipTime = os.clock() end
            tool = Character:FindFirstChild("Baton") or LP.Backpack:FindFirstChild("Baton")
        end
        local suspectPos  = suspectHRP.Position
        local suspectLook = suspectHRP.CFrame.LookVector
        local targetPos   = suspectPos + suspectLook * 2.5
        pcall(function()
            HRP.Velocity = Vector3.new(0, 0, 0)
            HRP.CFrame   = CFrame.new(targetPos, suspectPos)
        end)
        if tool and tool.Parent == Character then
            if os.clock() - lastHitTime > 0.2 then
                pcall(function() tool:Activate() end)
                lastHitTime = os.clock()
            end
        end
        task.wait(0.05)
    end
    pcall(function()
        local Character = LP.Character
        local Humanoid  = Character and Character:FindFirstChildOfClass("Humanoid")
        if Humanoid then Humanoid:UnequipTools() end
    end)
end

local function setupCharacterDied(char)
    if not char then return end
    local humanoid = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
    if humanoid then
        local diedConn; diedConn = humanoid.Died:Connect(function()
            NeedJobRefresh = true
            if diedConn then diedConn:Disconnect() end
        end)
        table.insert(ActiveConnections, diedConn)
    end
end

if LP.Character then setupCharacterDied(LP.Character) end
table.insert(ActiveConnections, LP.CharacterAdded:Connect(function(char)
    setupCharacterDied(char)
    if _G.AutoPoliceEnabled and NeedJobRefresh and not RequestingJob then
        NeedJobRefresh = false
        task.wait(3)
        RequestPoliceJob()
    end
end))

task.spawn(function()
    while true do
        if _G.AutoPoliceEnabled then
            if RequestingJob or NeedJobRefresh then task.wait(0.5) continue end
            local Character = LP.Character
            local Humanoid  = Character and Character:FindFirstChildOfClass("Humanoid")
            local HRP       = Character and Character:FindFirstChild("HumanoidRootPart")
            if not Character or not Humanoid or not HRP or Humanoid.Health <= 0 then
                task.wait(0.5) continue
            end
            local missionModel = nil
            for _, child in ipairs(ActiveMissions:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder") then missionModel = child break end
            end
            if missionModel then
                task.wait(2.5)
                if _G.AutoPoliceEnabled and missionModel.Parent then
                    pcall(function()
                        for _, desc in ipairs(missionModel:GetDescendants()) do
                            if desc:IsA("MeshPart") then desc.CanCollide = false end
                        end
                    end)
                    local targetPart = FindMissionPart(missionModel)
                    local prompt     = GetPrompt(missionModel, targetPart)
                    if prompt then
                        if targetPart then
                            SafePoliceTeleport(CFrame.new(targetPart.Position + Vector3.new(0, 1.5, 0)), nil, false)
                            if not _G.AutoPoliceEnabled then break end
                            task.wait(0.5)
                            EquipToolByName("BukuTilang")
                            FirePrompt(prompt, targetPart)
                            local startWait = os.clock()
                            while prompt and prompt.Parent and prompt.Enabled
                                and missionModel.Parent == ActiveMissions
                                and _G.AutoPoliceEnabled do
                                if os.clock() - startWait > 10 then break end
                                task.wait(0.25)
                            end
                        end
                    else
                        local lineZones = GetLinePlacementZones(missionModel)
                        local coneZones = GetConePlacementZones(missionModel)
                        if #lineZones > 0 or #coneZones > 0 then
                            local emptyStreak = 0
                            while _G.AutoPoliceEnabled do
                                if not missionModel or not missionModel.Parent then break end
                                local currentLines, targetLines, currentCones, targetCones = GetObjectiveDetailedProgress()
                                local linesNeeded = targetLines and (currentLines < targetLines)
                                local conesNeeded = targetCones and (currentCones < targetCones)
                                local label = getPoliceUI() and getPoliceUI():FindFirstChild("ObjectiveLabel", true)
                                if not label or (label.Text or ""):gsub("%s+", "") == "" then break end
                                if not targetLines and not targetCones then
                                    local cur, tar = GetObjectiveProgress()
                                    if cur == "empty" then break
                                    elseif cur and tar then
                                        if cur >= tar then break end
                                        if #coneZones > 0 then conesNeeded = true else linesNeeded = true end
                                    else
                                        emptyStreak = emptyStreak + 1
                                        if emptyStreak > 5 then
                                            if #coneZones > 0 then conesNeeded = true else linesNeeded = true end
                                        else task.wait(1) continue end
                                    end
                                end
                                emptyStreak = 0
                                if not linesNeeded and not conesNeeded then break end
                                local success = false
                                if linesNeeded and #lineZones > 0 then
                                    local zonePart = lineZones[math.random(1, #lineZones)]
                                    if zonePart and zonePart.Parent and zonePart:IsDescendantOf(Workspace) then
                                        success = PlaceLineAtZone(zonePart)
                                    end
                                elseif conesNeeded and #coneZones > 0 then
                                    local zonePart = coneZones[math.random(1, #coneZones)]
                                    if zonePart and zonePart.Parent and zonePart:IsDescendantOf(Workspace) then
                                        success = PlaceConeAtZone(zonePart)
                                    end
                                else
                                    task.wait(1) success = true
                                end
                                if not success then task.wait(1) end
                            end
                            pcall(function()
                                local Character = LP.Character
                                local Humanoid  = Character and Character:FindFirstChildOfClass("Humanoid")
                                if Humanoid then Humanoid:UnequipTools() end
                            end)
                        end
                        local suspect = missionModel:FindFirstChild("Penjahat") or missionModel:WaitForChild("Penjahat", 2)
                        if suspect and _G.AutoPoliceEnabled then NeutralizeSuspect(missionModel, suspect) end
                        task.wait(math.random(3.5, 6))
                    end
                    while missionModel and missionModel.Parent == ActiveMissions and _G.AutoPoliceEnabled do task.wait(0.25) end
                    if _G.AutoPoliceEnabled then missionsCompleted = missionsCompleted + 1 task.wait(2) end
                    WaitUntilAssigned()
                end
            end
        end
        task.wait(AutoPoliceConfig.LoopDelay)
    end
end)

_G.RideGOEnabled = false

local rgState = {
    IsActive          = false,
    IsOnline          = false,
    Phase             = "idle",
    Token             = nil,
    TargetPos         = nil,
    TripCount         = 0,
    Earnings          = 0,
    CurrentCycleTrips = 0,
    NextBikeCycle     = math.random(3, 7),
    LastSeat          = nil,
    SelectedCar       = nil,
    OwnedVehicles     = {},
    MinSpeed          = 70,
    MaxSpeed          = 95,
    StartedAt         = nil,
}

local rgChar = {
    Character = LP.Character,
    Humanoid  = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid"),
    Root      = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart"),
}
LP.CharacterAdded:Connect(function(char)
    task.wait(0.3)
    rgChar.Character = char
    rgChar.Humanoid  = char:WaitForChild("Humanoid", 5)
    rgChar.Root      = char:WaitForChild("HumanoidRootPart", 5)
    if rgState.IsActive then
        for _, st in ipairs({
            Enum.HumanoidStateType.FallingDown,
            Enum.HumanoidStateType.Ragdoll,
            Enum.HumanoidStateType.GettingUp,
        }) do pcall(function() rgChar.Humanoid:SetStateEnabled(st, false) end) end
    end
end)

RunService.Heartbeat:Connect(function()
    local hum = rgChar.Humanoid
    if hum and hum.SeatPart then rgState.LastSeat = hum.SeatPart end
end)

local function rgSetRagdollStates(enabled)
    local hum = rgChar.Humanoid
    if not hum then return end
    for _, st in ipairs({
        Enum.HumanoidStateType.FallingDown,
        Enum.HumanoidStateType.Ragdoll,
        Enum.HumanoidStateType.GettingUp,
    }) do pcall(function() hum:SetStateEnabled(st, enabled) end) end
end

local function rgZeroVelocity(part)
    if not part then return end
    pcall(function()
        part.AssemblyLinearVelocity  = Vector3.zero
        part.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function rgPivotKeepYaw(bike, position)
    local _, yaw, _ = bike:GetPivot():ToOrientation()
    bike:PivotTo(CFrame.new(position) * CFrame.Angles(0, yaw, 0))
end

local function rgParseVehicleCandidate(item, outMap)
    if not item then return end
    if type(item) == "string" and #item > 1 then
        local low = item:lower()
        if not low:find("slot") and not low:find("frame")
           and not low:find("button") and not low:find("package") then
            outMap[item] = true
        end
    elseif type(item) == "table" then
        local n = item.Name or item.Car or item.CarName or item.Vehicle or item.Model
        if n and type(n) == "string" and #n > 1 then
            local low = n:lower()
            if not low:find("slot") and not low:find("frame") then outMap[n] = true end
        end
    end
end

local rgVeh = { Log = nil, Busy = false }

function rgVeh.Invoke(remote, timeout, ...)
    local args   = table.pack(...)
    local done   = false
    local result = nil
    task.spawn(function()
        local ok, res = pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, args.n))
        end)
        if ok then result = res end
        done = true
    end)
    local startedAt = os.clock()
    while not done and os.clock() - startedAt < timeout do task.wait(0.05) end
    return result
end

function rgVeh.Count(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    return n
end

local function rgFetchOwnedVehicles()
    local foundMap = {}
    local Dealer   = ReplicatedStorage:FindFirstChild("DealershipEvents")
    if Dealer then
        local initFn = Dealer:FindFirstChild("InitializeCarData")
        if initFn then
            local res = rgVeh.Invoke(initFn, 5)
            if type(res) == "table" then
                for _, e in pairs(res) do rgParseVehicleCandidate(e, foundMap) end
            end
        end
        local slotFn = Dealer:FindFirstChild("GetInfoCarSlot")
        if slotFn then
            local res = rgVeh.Invoke(slotFn, 5)
            if type(res) == "table" then
                for _, e in pairs(res) do rgParseVehicleCandidate(e, foundMap) end
            end
            local idleSlots = 0
            for i = 1, 30 do
                local before = rgVeh.Count(foundMap)
                local r = rgVeh.Invoke(slotFn, 3, i)
                if type(r) == "table" then rgParseVehicleCandidate(r, foundMap) end
                if rgVeh.Count(foundMap) == before then idleSlots = idleSlots + 1 else idleSlots = 0 end
                if idleSlots >= 10 then break end
            end
        end
    end
    pcall(function()
        for _, fName in ipairs({"Data", "Cars", "Garage", "Vehicles", "OwnedCars"}) do
            local folder = LP:FindFirstChild(fName)
            if folder then
                for _, child in ipairs(folder:GetChildren()) do
                    if child:IsA("StringValue") and #child.Value > 1 then
                        foundMap[child.Value] = true
                    elseif not child:IsA("Folder") then
                        foundMap[child.Name] = true
                    end
                end
            end
        end
    end)
    if rgVeh.Count(foundMap) == 0 then
        pcall(function()
            if not getgc then return end
            local scanned = 0
            for _, tbl in pairs(getgc(true)) do
                scanned = scanned + 1
                if scanned % 4000 == 0 then task.wait() end
                if type(tbl) == "table" and rawget(tbl, 1) and type(rawget(tbl, 1)) == "table" then
                    local first = rawget(tbl, 1)
                    if rawget(first, "Horsepower") and rawget(first, "Name") and rawget(first, "FinalDrive") then
                        for _, cd in ipairs(tbl) do
                            if type(cd) == "table" and cd.Name then foundMap[cd.Name] = true end
                        end
                    end
                end
            end
        end)
    end
    local unique = {}
    for carName, _ in pairs(foundMap) do
        if type(carName) == "string" and #carName > 1
           and carName ~= "None" and carName ~= "Empty" then
            table.insert(unique, carName)
        end
    end
    table.sort(unique)
    if #unique > 0 then
        rgState.OwnedVehicles = unique
        local found = false
        for _, n in ipairs(unique) do if n == rgState.SelectedCar then found = true; break end end
        if not found then rgState.SelectedCar = unique[1] end
    else
        rgState.OwnedVehicles = {}
        rgState.SelectedCar   = nil
    end
    if rgVeh.Log then rgVeh.Log("vehicle fetch finished: " .. #unique .. " found") end
    return rgState.OwnedVehicles
end

local function rgIsVehicleMine(v)
    if not (v and v:IsA("Model")) then return false end
    local myName = LP.Name
    local vName  = v.Name
    local ownerAttr = v:GetAttribute("Owner") or v:GetAttribute("Player") or v:GetAttribute("Creator")
    if ownerAttr and (tostring(ownerAttr) == myName or tostring(ownerAttr) == tostring(LP.UserId)) then return true end
    local ownerVal = v:FindFirstChild("Owner") or v:FindFirstChild("Player")
    if ownerVal and (ownerVal:IsA("StringValue") or ownerVal:IsA("ObjectValue")) then
        if tostring(ownerVal.Value) == myName or ownerVal.Value == LP then return true end
    end
    local seat = v:FindFirstChildOfClass("VehicleSeat") or v:FindFirstChild("DriveSeat", true)
    if seat and seat.Occupant and rgChar.Humanoid and seat.Occupant == rgChar.Humanoid then return true end
    if vName:find(myName, 1, true) then return true end
    if rgState.SelectedCar and vName:find(rgState.SelectedCar, 1, true) then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and vName:find(plr.Name, 1, true) then return false end
        end
        return true
    end
    return false
end

local function rgGetBikeModel()
    local hum = rgChar.Humanoid
    if hum and hum.SeatPart then return hum.SeatPart:FindFirstAncestorOfClass("Model") end
    if rgState.IsActive and rgState.LastSeat and rgState.LastSeat.Parent then
        return rgState.LastSeat:FindFirstAncestorOfClass("Model")
    end
    return nil
end

local function rgGetPrimary(bike)
    if not bike then return nil end
    return bike.PrimaryPart
        or bike:FindFirstChild("VehicleSeat")
        or bike:FindFirstChildOfClass("BasePart")
end

local function rgGetMovers(primary)
    if not primary then return nil, nil end
    local bv = primary:FindFirstChild("RG_BV")
    if not bv then
        bv          = Instance.new("BodyVelocity")
        bv.Name     = "RG_BV"
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.Velocity = Vector3.zero
        bv.Parent   = primary
    end
    local bg = primary:FindFirstChild("RG_BG")
    if not bg then
        bg           = Instance.new("BodyGyro")
        bg.Name      = "RG_BG"
        bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        bg.P         = 3000
        bg.D         = 500
        bg.CFrame    = primary.CFrame
        bg.Parent    = primary
    end
    return bv, bg
end

local function rgFindMyMotor()
    for _, v in pairs(Workspace:GetChildren()) do
        if rgIsVehicleMine(v) and (v:FindFirstChildOfClass("VehicleSeat") or v:FindFirstChild("DriveSeat", true)) then
            return v
        end
    end
    local vFolder = Workspace:FindFirstChild("Cars") or Workspace:FindFirstChild("Vehicles")
    if vFolder then
        for _, v in pairs(vFolder:GetChildren()) do if rgIsVehicleMine(v) then return v end end
    end
    return nil
end

local rgDealerEvents = ReplicatedStorage:WaitForChild("DealershipEvents", 10)
local rgSpawnEvents  = ReplicatedStorage:WaitForChild("SpawnCarEvents", 10)

local function rgSpawnAndMountBike()
    if not rgState.SelectedCar then rgFetchOwnedVehicles() end
    if not rgState.SelectedCar or not rgSpawnEvents then return rgGetBikeModel() end
    pcall(function()
        if rgSpawnEvents:FindFirstChild("DespawnCar") then
            rgSpawnEvents.DespawnCar:FireServer()
        elseif rgSpawnEvents:FindFirstChild("RemoveCar") then
            rgSpawnEvents.RemoveCar:FireServer()
        end
    end)
    task.wait(0.8)
    pcall(function()
        if rgDealerEvents then
            if rgDealerEvents:FindFirstChild("InitializeCarData") then rgDealerEvents.InitializeCarData:InvokeServer() end
            if rgDealerEvents:FindFirstChild("GetInfoCarSlot") then rgDealerEvents.GetInfoCarSlot:InvokeServer() end
        end
        if rgSpawnEvents:FindFirstChild("SpawnCar") then rgSpawnEvents.SpawnCar:FireServer(rgState.SelectedCar) end
    end)
    local seatFound = nil
    local timeout   = tick() + 8
    while tick() < timeout and not seatFound do
        task.wait(0.2)
        if rgChar.Root then
            for _, model in ipairs(Workspace:GetChildren()) do
                if model:IsA("Model") and rgIsVehicleMine(model) then
                    local seat = model:FindFirstChildOfClass("VehicleSeat") or model:FindFirstChild("DriveSeat", true)
                    if seat and (not seat.Occupant or seat.Occupant == rgChar.Humanoid) then
                        if (seat.Position - rgChar.Root.Position).Magnitude < 100 then
                            seatFound = seat; break
                        end
                    end
                end
            end
        end
    end
    if seatFound and rgChar.Humanoid and rgChar.Root then
        rgZeroVelocity(rgChar.Root)
        rgChar.Root.CFrame = seatFound.CFrame
        task.wait(0.1)
        seatFound:Sit(rgChar.Humanoid)
        task.wait(0.5)
        if rgChar.Humanoid.SeatPart ~= seatFound then
            rgChar.Root.CFrame = seatFound.CFrame
            task.wait(0.1)
            seatFound:Sit(rgChar.Humanoid)
            task.wait(0.5)
        end
        local primary = seatFound.Parent.PrimaryPart or seatFound
        rgGetMovers(primary)
        return seatFound.Parent
    end
    return rgGetBikeModel()
end

local function rgEnsureBike()
    if not rgState.SelectedCar then
        rgFetchOwnedVehicles()
        if not rgState.SelectedCar then return nil end
    end
    local bike = rgGetBikeModel()
    if bike and rgIsVehicleMine(bike) and rgChar.Humanoid and rgChar.Humanoid.SeatPart then
        local primary = rgGetPrimary(bike)
        if primary then rgGetMovers(primary) end
        return bike
    end
    local existing = rgFindMyMotor()
    if existing and rgChar.Root and rgChar.Humanoid then
        local seat = existing:FindFirstChildOfClass("VehicleSeat") or existing:FindFirstChild("DriveSeat", true)
        if seat and (not seat.Occupant or seat.Occupant == rgChar.Humanoid) then
            if (seat.Position - rgChar.Root.Position).Magnitude < 100 then
                rgZeroVelocity(rgChar.Root)
                rgChar.Root.CFrame = seat.CFrame
                task.wait(0.1)
                seat:Sit(rgChar.Humanoid)
                task.wait(0.5)
                local primary = existing.PrimaryPart or seat
                rgGetMovers(primary)
                return existing
            end
        end
    end
    return rgSpawnAndMountBike()
end

local function rgSafeDismount()
    local char = LP.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local bike = rgGetBikeModel()
    if bike then
        local primary = rgGetPrimary(bike)
        if primary then
            rgZeroVelocity(primary)
            local bv = primary:FindFirstChild("RG_BV")
            if bv then bv.Velocity = Vector3.zero end
        end
    end
    if root then rgZeroVelocity(root) end
    if hum then
        hum.Sit  = false
        hum.Jump = true
        task.wait(0.1)
        if hum.SeatPart then
            char:PivotTo(char:GetPivot() * CFrame.new(0, 2.5, 0))
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
    task.wait(0.2)
    if root then rgZeroVelocity(root) end
end

local function rgStripModel(model)
    if not model then return end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end

RunService.Heartbeat:Connect(function()
    if not rgState.IsActive then return end
    pcall(function()
        rgStripModel(rgChar.Character)
        local bike = rgGetBikeModel() or rgFindMyMotor()
        if bike then
            for _, p in ipairs(bike:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
            for _, seat in ipairs(bike:GetDescendants()) do
                if seat:IsA("VehicleSeat") and seat.Occupant then
                    rgStripModel(seat.Occupant.Parent)
                end
            end
        end
        local am = Workspace:FindFirstChild("ActiveMissions")
        if am then
            local pax = am:FindFirstChild("RideGO_Passenger")
            if pax then rgStripModel(pax) end
            for _, inst in ipairs(am:GetDescendants()) do
                if inst:IsA("BasePart") and inst.Name == "Batas" then
                    inst.CanCollide = false; inst.CanQuery = false
                end
            end
        end
        if bike then
            local primary = rgGetPrimary(bike)
            if primary then
                local playerChars = {}
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr.Character then playerChars[plr.Character] = true end
                end
                for _, obj in ipairs(Workspace:GetChildren()) do
                    if obj:IsA("Model") and not playerChars[obj]
                       and obj:FindFirstChildOfClass("Humanoid") then
                        local root = obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
                        if root and (root.Position - primary.Position).Magnitude <= 25 then
                            rgStripModel(obj)
                        end
                    end
                end
            end
        end
    end)
end)

task.spawn(function()
    while true do
        task.wait(0.5)
        if not rgState.IsActive then continue end
        local onDuty = rgState.Phase ~= "idle" and rgState.Phase ~= "cycling"
        if not onDuty then continue end
        local hum  = rgChar.Humanoid
        local root = rgChar.Root
        local seat = rgState.LastSeat
        if hum and hum.Health > 0 and not hum.SeatPart
           and seat and seat.Parent and root then
            rgZeroVelocity(root)
            root.CFrame = seat.CFrame * CFrame.new(0, 2, 0)
            local ok = pcall(function() seat:Sit(hum) end)
            if not ok then pcall(function() hum.Sit = true end) end
            task.wait(1)
        end
    end
end)

local RG_MAX_SPEED  = 230
local RG_HOVER      = 12
local RG_LAND       = 3
local RG_VOID_STEP  = 300
local RG_VOID_STEPS = 40
local RG_VOID_WAIT  = 0.1
local RG_VOID_MARGIN= 150
local RG_SCAN_STEP  = 50
local RG_SCAN_IVTL  = 0.12
local RG_RAY_ABOVE  = 1000
local RG_RAY_LEN    = 5000
local RG_ACCEL      = 90
local RG_BRAKE_D    = 60
local RG_BRAKE_P    = 0.75
local RG_BRAKE_J    = 80
local RG_BRAKE_S    = 1.12
local RG_CRAWL      = 6
local RG_ARRIVE     = 5
local RG_SNAP       = 3
local RG_PASS_DIST  = 25
local RG_PASS_MARGIN= 3
local RG_TURN       = 0.12

local RG_DOWN    = Vector3.new(0, -1000, 0)
local RG_OFFSETS = {
    Vector3.new(0, 0, 0),
    Vector3.new(0, 0,  10), Vector3.new(0, 0, -10),
    Vector3.new(10, 0, 0),  Vector3.new(-10, 0, 0),
}

local rgRayParams      = RaycastParams.new()
rgRayParams.FilterType = Enum.RaycastFilterType.Exclude
local rgLastRayBuild   = 0

local function rgBuildBlacklist()
    local bl = {}
    if LP.Character then table.insert(bl, LP.Character) end
    local bike = rgGetBikeModel()
    if bike then
        table.insert(bl, bike)
        for _, seat in ipairs(bike:GetDescendants()) do
            if seat:IsA("VehicleSeat") and seat.Occupant then
                table.insert(bl, seat.Occupant.Parent)
            end
        end
    end
    local am = Workspace:FindFirstChild("ActiveMissions")
    if am then table.insert(bl, am) end
    return bl
end

local function rgRefreshRay(force)
    local now = os.clock()
    if not force and now - rgLastRayBuild < 0.5 then return end
    rgLastRayBuild = now
    rgRayParams.FilterDescendantsInstances = rgBuildBlacklist()
end

local function rgFindGroundY(origin)
    rgRefreshRay(false)
    local highest = nil
    for i = 1, #RG_OFFSETS do
        local r = Workspace:Raycast(origin + RG_OFFSETS[i], RG_DOWN, rgRayParams)
        if r then if not highest or r.Position.Y > highest then highest = r.Position.Y end end
    end
    return highest
end

local function rgFindLandingY(origin)
    rgRefreshRay(false)
    local start = Vector3.new(origin.X, origin.Y + RG_RAY_ABOVE, origin.Z)
    local r     = Workspace:Raycast(start, Vector3.new(0, -RG_RAY_LEN, 0), rgRayParams)
    return r and r.Position.Y or nil
end

local function rgHasGroundAt(origin)
    rgRefreshRay(false)
    for i = 1, #RG_OFFSETS do
        if Workspace:Raycast(origin + RG_OFFSETS[i], RG_DOWN, rgRayParams) then return true end
    end
    return false
end

local function rgBrakeSpeedCap(distToStop)
    if distToStop <= 0 then return 0 end
    local a  = RG_BRAKE_D * RG_BRAKE_P
    local r  = RG_BRAKE_D / RG_BRAKE_J
    local ar = a * r
    local v  = (-ar + math.sqrt(ar * ar + 8 * a * distToStop)) / 2
    return math.max(v, 0)
end

local function rgFlyToTarget(targetPos)
    local bike = rgEnsureBike() or rgGetBikeModel()
    if not bike then return false end
    local primary = rgGetPrimary(bike)
    if not primary then return false end
    pcall(function() bike:SetNetworkOwner(LP) end)
    rgSetRagdollStates(false)
    rgRefreshRay(true)
    local bv, bg = rgGetMovers(primary)
    bv.MaxForce  = Vector3.new(1e9, 1e9, 1e9)
    bv.Velocity  = Vector3.zero
    rgZeroVelocity(primary)
    bg.CFrame    = bike:GetPivot()

    local reached    = false
    local flatTarget = Vector3.new(targetPos.X, 0, targetPos.Z)
    local minSpd     = tonumber(rgState.MinSpeed) or 70
    local maxSpd     = tonumber(rgState.MaxSpeed) or 95
    if minSpd > maxSpd then minSpd, maxSpd = maxSpd, minSpd end

    local baseSpeed      = math.random(math.floor(minSpd), math.floor(maxSpd))
    local curSpeed       = 0
    local moveDir        = Vector3.zero
    local smoothedLook   = bike:GetPivot()
    local curDecel       = 0
    local jitterMul      = 1
    local nextJitterAt   = 0
    local nextVoidScanAt = 0
    local minDist        = math.huge

    local function crossVoid(startPos, dir, voidStartDist)
        local guard  = 0
        local vDecel = curDecel
        while curSpeed > 1 and guard < 400 do
            guard += 1
            if not bv.Parent then break end
            local stepDt = math.clamp(RunService.Heartbeat:Wait(), 0.005, 0.1)
            vDecel   = math.min(vDecel + RG_BRAKE_J * stepDt, RG_BRAKE_D)
            curSpeed = math.max(curSpeed - vDecel * stepDt, 0)
            bv.Velocity = Vector3.new(dir.X * curSpeed, 0, dir.Z * curSpeed)
        end
        curSpeed = 0; curDecel = 0
        if bv.Parent then bv.Velocity = Vector3.zero end
        rgZeroVelocity(primary)
        task.wait(0.3)
        if not rgState.IsActive then return false end
        local safePos = startPos + dir * math.max(0, voidStartDist - 20)
        local safeY   = rgFindGroundY(safePos) or startPos.Y
        rgPivotKeepYaw(bike, Vector3.new(safePos.X, safeY + RG_HOVER, safePos.Z))
        rgZeroVelocity(primary)
        if rgChar.Root then rgZeroVelocity(rgChar.Root) end
        smoothedLook = bike:GetPivot(); bg.CFrame = smoothedLook
        task.wait(0.2)
        local stepPos = Vector3.new(safePos.X, safeY + RG_HOVER, safePos.Z)
        local landed  = false
        local dFlat   = (Vector3.new(stepPos.X, 0, stepPos.Z) - flatTarget).Magnitude
        for step = 1, RG_VOID_STEPS do
            if not rgState.IsActive then return false end
            local stepDist = math.min(RG_VOID_STEP, dFlat)
            if stepDist < 5 then break end
            local nextPos  = stepPos + dir * stepDist
            local groundYN = rgFindLandingY(nextPos)
            local landPos
            if groundYN then
                landPos = Vector3.new(nextPos.X, groundYN + RG_HOVER, nextPos.Z)
                landed  = true
            else
                landPos = Vector3.new(nextPos.X, stepPos.Y, nextPos.Z)
            end
            rgPivotKeepYaw(bike, landPos)
            rgZeroVelocity(primary)
            if rgChar.Root then rgZeroVelocity(rgChar.Root) end
            smoothedLook = bike:GetPivot(); bg.CFrame = smoothedLook
            task.wait(RG_VOID_WAIT)
            stepPos = landPos
            dFlat   = (Vector3.new(stepPos.X, 0, stepPos.Z) - flatTarget).Magnitude
            if landed then break end
        end
        if not landed then
            local safeY2 = (rgFindLandingY(targetPos) or targetPos.Y) + RG_HOVER
            rgPivotKeepYaw(bike, Vector3.new(targetPos.X, safeY2, targetPos.Z))
            rgZeroVelocity(primary)
            if rgChar.Root then rgZeroVelocity(rgChar.Root) end
            smoothedLook = bike:GetPivot(); bg.CFrame = smoothedLook
            task.wait(RG_VOID_WAIT)
        end
        task.wait(0.2)
        return true
    end

    while rgState.IsActive do
        local dt       = math.clamp(RunService.Heartbeat:Wait(), 0.005, 0.1)
        local nowClock = os.clock()
        if not bv.Parent or not bg.Parent or rgGetPrimary(rgGetBikeModel()) ~= primary then break end
        if rgChar.Humanoid and not rgChar.Humanoid.SeatPart then
            local b2 = rgEnsureBike()
            if b2 then
                primary = rgGetPrimary(b2)
                if primary then bv, bg = rgGetMovers(primary) end
            end
        end
        local pos      = primary.Position
        local flatPos  = Vector3.new(pos.X, 0, pos.Z)
        local toTarget = flatTarget - flatPos
        local flatDist = toTarget.Magnitude
        if flatDist < minDist then minDist = flatDist end
        local passed = (minDist < RG_PASS_DIST) and (flatDist > minDist + RG_PASS_MARGIN)
        if flatDist <= RG_ARRIVE or passed then reached = true; break end
        local dirTo = toTarget / flatDist
        if nowClock >= nextVoidScanAt then
            nextVoidScanAt = nowClock + RG_SCAN_IVTL
            local ramp      = RG_BRAKE_D / RG_BRAKE_J
            local stopDist  = (curSpeed * curSpeed) / (2 * RG_BRAKE_D) + curSpeed * ramp * 0.5
            local lookAhead = math.min(math.max(150, stopDist + RG_VOID_MARGIN), 1000, flatDist)
            local voidAt    = nil
            for dv = RG_SCAN_STEP, lookAhead, RG_SCAN_STEP do
                if not rgHasGroundAt(pos + dirTo * dv) then voidAt = dv; break end
            end
            if voidAt then
                if not crossVoid(pos, dirTo, voidAt) then return false end
                curSpeed = 0; curDecel = 0; minDist = math.huge
                nextVoidScanAt = os.clock() + 0.3
                continue
            end
        end
        if nowClock >= nextJitterAt then
            jitterMul    = 1 + (math.random(-5, 5) / 100)
            nextJitterAt = nowClock + 1.5
        end
        local cruise  = math.min(baseSpeed * jitterMul, RG_MAX_SPEED)
        local cap     = math.max(rgBrakeSpeedCap(flatDist - 1), RG_CRAWL)
        local desired = math.min(cruise, cap)
        if desired >= curSpeed then
            curDecel = 0
            curSpeed = math.min(curSpeed + RG_ACCEL * dt, desired)
        else
            curDecel = math.min(curDecel + RG_BRAKE_J * dt, RG_BRAKE_D)
            curSpeed = math.max(curSpeed - curDecel * dt, desired)
            local hardCap = cap * RG_BRAKE_S
            if curSpeed > hardCap then curSpeed = hardCap end
        end
        moveDir = dirTo
        local velH   = moveDir * curSpeed
        local gY     = rgFindGroundY(pos)
        local hoverY = gY and (gY + RG_HOVER) or pos.Y
        local yVel   = math.clamp((hoverY - pos.Y) * 4, -25, 25)
        bv.Velocity = Vector3.new(velH.X, yVel, velH.Z)
        if curSpeed > 1 then
            local wantLook = CFrame.lookAt(pos, pos + Vector3.new(velH.X, 0, velH.Z))
            smoothedLook   = smoothedLook:Lerp(wantLook, RG_TURN)
            bg.CFrame      = smoothedLook
        end
    end

    if not reached then
        if bv.Parent then bv.Velocity = Vector3.zero end
        return false
    end
    local lastVel = moveDir * curSpeed
    for i = 1, 20 do
        if not bv.Parent then break end
        local k = 1 - i / 20
        bv.Velocity = Vector3.new(lastVel.X * k, 0, lastVel.Z * k)
        task.wait(0.025)
    end
    if bv.Parent then bv.Velocity = Vector3.zero end
    rgZeroVelocity(primary)
    local pNow    = primary.Position
    local distNow = (Vector3.new(pNow.X, 0, pNow.Z) - flatTarget).Magnitude
    if distNow > RG_SNAP then
        rgPivotKeepYaw(bike, Vector3.new(targetPos.X, pNow.Y, targetPos.Z))
        rgZeroVelocity(primary)
        if rgChar.Root then rgZeroVelocity(rgChar.Root) end
        smoothedLook = bike:GetPivot(); bg.CFrame = smoothedLook
        task.wait(0.1)
    end
    local gY = rgFindGroundY(primary.Position)
    if gY then
        local targetLandY = gY + RG_LAND
        local dGuard = 0
        while bv.Parent and primary.Position.Y > targetLandY + 0.5 and dGuard < 100 do
            if not rgState.IsActive then break end
            dGuard += 1
            bv.Velocity = Vector3.new(0, -8, 0)
            task.wait(0.1)
        end
    end
    if bv.Parent then bv.Velocity = Vector3.zero end
    rgZeroVelocity(primary)
    task.wait(1)
    return true
end

local TaxiEventRG = nil
task.spawn(function()
    local assets = ReplicatedStorage:WaitForChild("TaxiAssets", 15)
    local evts   = assets and assets:WaitForChild("Events", 15)
    local tevt   = evts and evts:WaitForChild("TaxiEvent", 15)
    TaxiEventRG  = tevt
    if not TaxiEventRG then return end

    TaxiEventRG.OnClientEvent:Connect(function(action, data)
        if not rgState.IsActive then return end
        local d = data or {}
        if action == "DutyStarted" then
            rgState.IsOnline = true; rgState.Phase = "idle"
            rgEnsureBike()
        elseif action == "DutyEnded" then
            rgState.IsOnline = false; rgState.Phase = "idle"; rgState.TargetPos = nil
        elseif action == "OrderOffer" and rgState.Phase == "idle" then
            rgState.Token = d.Token; rgState.Phase = "offered"
            rgEnsureBike()
            TaxiEventRG:FireServer("AcceptOrder", rgState.Token)
        elseif action == "OrderAccepted" and rgState.Token == d.Token then
            rgState.TargetPos = d.PickupPos; rgState.Phase = "goingPickup"
        elseif action == "PassengerBoarding"
            and (rgState.Phase == "goingPickup" or rgState.Phase == "atPickup") then
            rgState.Phase = "waitingBoard"; task.wait(3)
        elseif action == "TripStarted" and rgState.Phase == "waitingBoard" then
            rgState.TargetPos = d.DropPos; rgState.Phase = "goingDrop"
        elseif action == "OrderCompleted" then
            rgState.TripCount = (rgState.TripCount or 0) + 1
            local earned      = tonumber(d.Earned or d.FareEarned) or 0
            rgState.Earnings  = (rgState.Earnings or 0) + earned
            task.delay(1, function() TaxiEventRG:FireServer("AckTripComplete") end)
            rgState.Token = nil; rgState.TargetPos = nil
            rgState.CurrentCycleTrips = (rgState.CurrentCycleTrips or 0) + 1
            if rgState.CurrentCycleTrips >= (rgState.NextBikeCycle or 5) then
                rgState.Phase = "cycling"
                task.spawn(function()
                    pcall(function() TaxiEventRG:FireServer("GoOffline") end)
                    task.wait(0.5)
                    rgSafeDismount()
                    task.wait(math.random(40, 80) / 10)
                    rgSpawnAndMountBike()
                    task.wait(math.random(15, 25) / 10)
                    pcall(function() TaxiEventRG:FireServer("GoOnline") end)
                    rgState.CurrentCycleTrips = 0
                    rgState.NextBikeCycle     = math.random(3, 7)
                    rgState.Phase             = "idle"
                end)
            else
                rgState.Phase = "idle"
            end
        elseif action == "OrderExpired" or action == "OrderDeclined" or action == "OrderCancelled" then
            rgState.Token = nil; rgState.TargetPos = nil
            if rgState.Phase ~= "cycling" then rgState.Phase = "idle" end
        end
    end)
end)

task.spawn(function()
    while true do
        task.wait(0.4)
        if not rgState.IsActive or not rgState.TargetPos then continue end
        if rgState.Phase == "goingPickup" then
            local ok = rgFlyToTarget(rgState.TargetPos)
            if ok and rgState.Phase == "goingPickup" then rgState.Phase = "atPickup" end
        elseif rgState.Phase == "goingDrop" then
            local ok = rgFlyToTarget(rgState.TargetPos)
            if ok and rgState.Phase == "goingDrop" then
                rgState.Phase = "waitingDropOff"
                local arrivedAt = tick()
                while rgState.IsActive and rgState.Phase == "waitingDropOff"
                    and (tick() - arrivedAt < 8) do
                    task.wait(0.5)
                end
                if rgState.Phase == "waitingDropOff" then
                    pcall(function()
                        if TaxiEventRG then
                            TaxiEventRG:FireServer("CancelOrder")
                            if rgState.Token then TaxiEventRG:FireServer("DeclineOrder", rgState.Token) end
                        end
                    end)
                    rgSafeDismount()
                    task.wait(0.5)
                    rgSpawnAndMountBike()
                    rgState.Token = nil; rgState.TargetPos = nil; rgState.Phase = "idle"
                end
            end
        end
    end
end)

LP:GetPropertyChangedSignal("Team"):Connect(function()
    if rgState.IsActive and LP.Team and LP.Team.Name ~= "RideGO Driver" then
        rgState.IsActive = false
        _G.RideGOEnabled = false
        _syncFarmTimer()
        if TaxiEventRG then pcall(function() TaxiEventRG:FireServer("GoOffline") end) end
    end
end)

function StartRideGO()
    if rgState.IsActive then return end
    if not TaxiEventRG then return end
    if not rgState.SelectedCar then rgFetchOwnedVehicles() end
    if not rgState.SelectedCar then return end
    rgState.IsActive          = true
    rgState.StartedAt         = os.clock()
    rgState.TripCount         = 0
    rgState.Earnings          = 0
    rgState.CurrentCycleTrips = 0
    rgState.NextBikeCycle     = math.random(3, 7)
    _G.RideGOEnabled          = true
    _syncFarmTimer()
    rgSetRagdollStates(false)
    rgEnsureBike()
    if not rgState.IsOnline then
        pcall(function() TaxiEventRG:FireServer("GoOnline") end)
    end
end

function StopRideGO()
    if not rgState.IsActive then return end
    rgState.IsActive  = false
    rgState.StartedAt = nil
    _G.RideGOEnabled  = false
    rgState.TargetPos = nil
    _syncFarmTimer()
    if rgState.IsOnline and TaxiEventRG then
        pcall(function() TaxiEventRG:FireServer("GoOffline") end)
    end
    local bike = rgGetBikeModel() or rgFindMyMotor()
    if bike then
        local primary = rgGetPrimary(bike)
        if primary then
            local bv = primary:FindFirstChild("RG_BV")
            local bg = primary:FindFirstChild("RG_BG")
            if bv then bv:Destroy() end
            if bg then bg:Destroy() end
            rgZeroVelocity(primary)
        end
    end
    rgSetRagdollStates(true)
end

local Wind
do
    local UI_URL = "https://raw.githubusercontent.com/luxxidroblox-code/myscript.lua/refs/heads/main/projectsionloader.lua"
    local lastErr = "unknown error"
    _G.__ProjectsionUIError = nil
    for attempt = 1, 3 do
        local ok, res = pcall(function()
            local src = game:HttpGet(UI_URL .. "?v=" .. tostring(os.time()) .. attempt)
            if type(src) ~= "string" or #src < 2000 then
                error("download failed or too small: " .. tostring(src):sub(1, 60), 0)
            end
            if not src:find("function Library:CreateWindow", 1, true) then
                error("that link is not ProjectsionUI.lua (check file name and upload): " .. src:sub(1, 40), 0)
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
        warn("[PROJECTSION] custom UI failed to load, using WindUI: " .. lastErr)
        Wind = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
    end
end

_G._wallStart = os.time()

local CONFIG_NAME   = "Projectsion_" .. tostring(game.PlaceId)
local ConfigLog     = {}
local Config        = nil
local ConfigReady   = false
local ConfigDirty   = false

local function cfgLog(msg)
    local line = string.format("[%s] %s", os.date("%H:%M:%S"), msg)
    ConfigLog[#ConfigLog + 1] = line
    if #ConfigLog > 40 then table.remove(ConfigLog, 1) end
    warn("[PROJECTSION][CONFIG] " .. line)
    pcall(function() if _G.__cfgLogParagraph then _G.__cfgLogParagraph:SetDesc(table.concat(ConfigLog, "\n", math.max(1, #ConfigLog - 7))) end end)
end

local Window = Wind:CreateWindow({
    Title    = "Projectsion",
    SubTitle = "Drag Drive Simulator",
    Folder   = "Projectsion",
    TabWidth = 160,
    Size     = UDim2.fromOffset(580, 460),
    Theme    = "Dark",
    ToggleKey  = Enum.KeyCode.RightShift,
    OpenButton = {
        Enabled   = true,
        Title     = "Projectsion",
        Draggable = true,
    },
})

pcall(function()
    Config = Window.ConfigManager:CreateConfig(CONFIG_NAME)
end)

local function reg(flag, element)
    if Config and element then
        local ok, err = pcall(function() Config:Register(flag, element) end)
        if not ok then cfgLog("register failed: " .. flag .. " | " .. tostring(err)) end
    end
    return element
end

local function markDirty() if ConfigReady then ConfigDirty = true end end

local RejoinCfg = {
    Enabled       = true,
    OnDisconnect  = true,
    CourierTarget = 75000000,
    PoliceTarget  = 500000000,
    RideMinutes   = 20,
}

local RJ_MAX_ATTEMPTS    = 20
local RJ_RETRY_DELAY     = 20
local RJ_FAIL_DELAY      = 4
local RJ_DISCONNECT_WAIT = 3

local RejoinBusy     = false
local TeleportFailed = false
local RejoinBase     = { Courier = 0, Police = 0 }

local function saveConfigNow()
    if not Config then
        cfgLog("config manager unavailable, nothing saved before rejoin")
        return false
    end
    local ok, err = pcall(function() Config:Save() end)
    cfgLog(ok and "config saved before rejoin" or ("config save before rejoin failed: " .. tostring(err)))
    return ok
end

local function notifyRejoin(content)
    pcall(function()
        Wind:Notify({ Title = "Auto Rejoin", Content = content, Duration = 10 })
    end)
end

pcall(function()
    TeleportService.TeleportInitFailed:Connect(function(player, result, message)
        if player ~= LP then return end
        TeleportFailed = true
        cfgLog("teleport failed: " .. tostring(result) .. " | " .. tostring(message))
    end)
end)

local function rejoinTeleport(attempt, fromDisconnect)
    local isPrivate = game.PrivateServerId ~= ""
    local alone     = #Players:GetPlayers() <= 1
    if isPrivate or not alone then
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    else
        if attempt == 1 and not fromDisconnect then
            pcall(function() LP:Kick("\nRejoining...") end)
            task.wait(0.3)
        end
        TeleportService:Teleport(game.PlaceId, LP)
    end
end

local function RejoinServer(reason, fromDisconnect)
    if RejoinBusy then return end
    RejoinBusy = true
    _G.RejoinTriggered = true
    cfgLog("rejoin: " .. tostring(reason))

    local snap = {
        Courier = _G.AutofarmCourier,
        Barista = _G.AutoFarmBarista,
        Police  = _G.AutoPoliceEnabled,
        Ride    = rgState.IsActive,
    }

    if not fromDisconnect then
        _G.AutofarmCourier   = false
        _G.AutoFarmBarista   = false
        _G.AutoPoliceEnabled = false
        _G.AutoDriveActive   = false
        pcall(StopRideGO)
        pcall(_syncFarmTimer)
    end

    task.spawn(function()
        if fromDisconnect then task.wait(RJ_DISCONNECT_WAIT) end
        saveConfigNow()
        queueSelf()
        task.wait(0.5)

        for attempt = 1, RJ_MAX_ATTEMPTS do
            TeleportFailed = false
            local ok, err = pcall(rejoinTeleport, attempt, fromDisconnect)
            if not ok then
                TeleportFailed = true
                cfgLog("rejoin attempt " .. attempt .. " error: " .. tostring(err))
            end
            local waited = 0
            while waited < RJ_RETRY_DELAY and not TeleportFailed do
                task.wait(0.5)
                waited = waited + 0.5
            end
            if TeleportFailed then task.wait(RJ_FAIL_DELAY) end
        end

        cfgLog("rejoin gave up after " .. RJ_MAX_ATTEMPTS .. " attempts")
        notifyRejoin("Rejoin failed after " .. RJ_MAX_ATTEMPTS .. " attempts. Join the server manually.")

        if not fromDisconnect then
            _G.AutofarmCourier   = snap.Courier
            _G.AutoFarmBarista   = snap.Barista
            _G.AutoPoliceEnabled = snap.Police
            if snap.Ride then pcall(StartRideGO) end
            pcall(_syncFarmTimer)
        end

        RejoinBase.Courier = _G.CourierEarned
        RejoinBase.Police  = _G.PoliceEarned
        if rgState.IsActive then rgState.StartedAt = os.clock() end
        _G.RejoinTriggered = false
        RejoinBusy         = false
    end)
end

task.spawn(function()
    task.wait(10)
    while task.wait(2) do
        if RejoinBusy or not RejoinCfg.Enabled then continue end
        local reason = nil
        if _G.AutofarmCourier
            and (_G.CourierEarned - RejoinBase.Courier) >= RejoinCfg.CourierTarget then
            reason = "courier earned target reached"
        elseif _G.AutoPoliceEnabled
            and (_G.PoliceEarned - RejoinBase.Police) >= RejoinCfg.PoliceTarget then
            reason = "police earned target reached"
        elseif rgState.IsActive and rgState.StartedAt
            and (os.clock() - rgState.StartedAt) >= (RejoinCfg.RideMinutes * 60) then
            reason = "ridego timer reached"
        end
        if reason then RejoinServer(reason, false) end
    end
end)

local function onDisconnected(source)
    if RejoinBusy or not RejoinCfg.OnDisconnect then return end
    cfgLog("disconnect detected: " .. tostring(source))
    RejoinServer("disconnect (" .. tostring(source) .. ")", true)
end

task.spawn(function()
    local ok, overlay = pcall(function()
        return game:GetService("CoreGui")
            :WaitForChild("RobloxPromptGui", 30)
            :WaitForChild("promptOverlay", 30)
    end)
    if not ok or not overlay then
        cfgLog("error prompt hook unavailable")
        return
    end
    overlay.ChildAdded:Connect(function(child)
        if child.Name ~= "ErrorPrompt" then return end
        task.wait(1)
        if child.Parent then onDisconnected("error prompt") end
    end)
end)

pcall(function()
    GuiService.ErrorMessageChanged:Connect(function(message)
        if not message or message == "" then return end
        task.wait(1)
        onDisconnected("error message")
    end)
end)

local CourierTab = Window:Tab({ Title = "Courier", Icon = "package" })

reg("CourierToggle", CourierTab:Toggle({
    Title   = "Auto Courier",
    Default = false,
    Callback = function(state)
        _G.AutofarmCourier = state
        updateBlackScreen()
        markDirty()
    end,
}))

reg("CourierMin", CourierTab:Slider({
    Title     = "Min Speed",
    Value     = { Min = 50, Max = 500, Default = 150 },
    Increment = 1,
    Callback  = function(v) _G.CourierSpeedMin = v markDirty() end,
}))

reg("CourierMax", CourierTab:Slider({
    Title     = "Max Speed",
    Value     = { Min = 50, Max = 500, Default = 330 },
    Increment = 1,
    Callback  = function(v) _G.CourierSpeedMax = v markDirty() end,
}))

reg("CourierSit", CourierTab:Slider({
    Title     = "Sit Delay",
    Value     = { Min = 0, Max = 10, Default = 1 },
    Increment = 1,
    Callback  = function(v) _G.CourierSitDelay = v markDirty() end,
}))

reg("CourierWalk", CourierTab:Slider({
    Title     = "Walk Delay",
    Value     = { Min = 0, Max = 10, Default = 2 },
    Increment = 1,
    Callback  = function(v) _G.CourierWalkDelay = v markDirty() end,
}))

local BaristaTab = Window:Tab({ Title = "Barista", Icon = "coffee" })

reg("BaristaToggle", BaristaTab:Toggle({
    Title   = "Auto Barista",
    Default = false,
    Callback = function(state)
        _G.AutoFarmBarista = state
        updateBlackScreen()
        markDirty()
    end,
}))

reg("BaristaMin", BaristaTab:Slider({
    Title     = "Min Speed",
    Value     = { Min = 50, Max = 500, Default = 200 },
    Increment = 1,
    Callback  = function(v) _G.BaristaSpeedMin = v markDirty() end,
}))

reg("BaristaMax", BaristaTab:Slider({
    Title     = "Max Speed",
    Value     = { Min = 50, Max = 500, Default = 380 },
    Increment = 1,
    Callback  = function(v) _G.BaristaSpeedMax = v markDirty() end,
}))

local PoliceTab = Window:Tab({ Title = "Police", Icon = "shield" })

reg("PoliceToggle", PoliceTab:Toggle({
    Title   = "Auto Police",
    Default = false,
    Callback = function(state)
        _G.AutoPoliceEnabled = state
        updateBlackScreen()
        if state and not RequestingJob then
            task.spawn(RequestPoliceJob)
        end
        markDirty()
    end,
}))

reg("PoliceMin", PoliceTab:Slider({
    Title     = "Teleport Speed Min",
    Value     = { Min = 50, Max = 600, Default = 200 },
    Increment = 1,
    Callback  = function(v) AutoPoliceConfig.TeleportSpeed.min = v markDirty() end,
}))

reg("PoliceMax", PoliceTab:Slider({
    Title     = "Teleport Speed Max",
    Value     = { Min = 50, Max = 600, Default = 300 },
    Increment = 1,
    Callback  = function(v) AutoPoliceConfig.TeleportSpeed.max = v markDirty() end,
}))

local RideTab = Window:Tab({ Title = "RideGO", Icon = "car" })

local rideWanted = false

reg("RideToggle", RideTab:Toggle({
    Title   = "RideGO",
    Default = false,
    Callback = function(state)
        rideWanted = state
        if state then
            task.spawn(function()
                local waitStart = os.clock()
                while rideWanted and not TaxiEventRG and os.clock() - waitStart < 40 do
                    task.wait(0.5)
                end
                if rideWanted then StartRideGO() end
            end)
        else
            StopRideGO()
        end
        markDirty()
    end,
}))

reg("RideMin", RideTab:Slider({
    Title     = "Min Speed",
    Value     = { Min = 30, Max = 230, Default = 70 },
    Increment = 1,
    Callback  = function(v) rgState.MinSpeed = v markDirty() end,
}))

reg("RideMax", RideTab:Slider({
    Title     = "Max Speed",
    Value     = { Min = 30, Max = 230, Default = 95 },
    Increment = 1,
    Callback  = function(v) rgState.MaxSpeed = v markDirty() end,
}))

local vehicleDropdown = RideTab:Dropdown({
    Title    = "Vehicle",
    Values   = { "Fetching..." },
    Default  = "Fetching...",
    Callback = function(v)
        if v and v ~= "Fetching..." and v ~= "No vehicles found" then rgState.SelectedCar = v end
    end,
})

rgVeh.Log = cfgLog

function rgVeh.Apply(values, selected)
    if not vehicleDropdown then return false end
    local applied = false
    local ok1, err1 = pcall(function() vehicleDropdown:Refresh(values, selected) end)
    if ok1 then
        applied = true
    else
        rgVeh.Log("dropdown Refresh(values, selected) failed: " .. tostring(err1))
        local ok2, err2 = pcall(function() vehicleDropdown:Refresh(values) end)
        if ok2 then
            applied = true
        else
            rgVeh.Log("dropdown Refresh(values) failed: " .. tostring(err2))
        end
    end
    if applied and selected then
        pcall(function()
            if type(vehicleDropdown.Select) == "function" then vehicleDropdown:Select(selected) end
        end)
    end
    return applied
end

function rgVeh.Refresh()
    if rgVeh.Busy then return nil end
    rgVeh.Busy = true
    local ok, vehicles = pcall(rgFetchOwnedVehicles)
    rgVeh.Busy = false
    if not ok then
        rgVeh.Log("vehicle fetch error: " .. tostring(vehicles))
        return false
    end
    if type(vehicles) == "table" and #vehicles > 0 then
        rgVeh.Apply(vehicles, rgState.SelectedCar)
        rgVeh.Log("vehicle list loaded: " .. #vehicles)
        return true
    end
    return false
end

RideTab:Button({
    Title    = "Refresh Vehicles",
    Callback = function()
        task.spawn(function()
            if rgVeh.Refresh() == false then
                rgVeh.Apply({ "No vehicles found" }, "No vehicles found")
            end
        end)
    end,
})

task.spawn(function()
    task.wait(1.5)
    for attempt = 1, 12 do
        if rgVeh.Refresh() then return end
        task.wait(5)
    end
    rgVeh.Apply({ "No vehicles found" }, "No vehicles found")
    rgVeh.Log("no owned vehicles found after retries, press Refresh Vehicles")
end)

local WebhookTab = Window:Tab({ Title = "Webhook", Icon = "link" })

reg("WebhookToggle", WebhookTab:Toggle({
    Title   = "Auto Webhook",
    Default = false,
    Callback = function(state) _G.AutoWebhook = state markDirty() end,
}))

reg("WebhookURL", WebhookTab:Input({
    Title       = "Webhook URL",
    Placeholder = "https://discord.com/api/webhooks/...",
    Callback    = function(v) _G.WebhookURL = v markDirty() end,
}))

local RejoinTab = Window:Tab({ Title = "Rejoin", Icon = "refresh-cw" })

reg("RejoinEnabled", RejoinTab:Toggle({
    Title   = "Auto Rejoin",
    Default = true,
    Callback = function(state)
        RejoinCfg.Enabled = state
        markDirty()
    end,
}))

reg("RejoinDisconnect", RejoinTab:Toggle({
    Title   = "Rejoin On Disconnect",
    Default = true,
    Callback = function(state)
        RejoinCfg.OnDisconnect = state
        markDirty()
    end,
}))

reg("RejoinCourierM", RejoinTab:Slider({
    Title     = "Courier Target (Million RP)",
    Value     = { Min = 1, Max = 1000, Default = 75 },
    Increment = 1,
    Callback  = function(v)
        RejoinCfg.CourierTarget = (tonumber(v) or 75) * 1000000
        markDirty()
    end,
}))

reg("RejoinPoliceM", RejoinTab:Slider({
    Title     = "Police Target (Million RP)",
    Value     = { Min = 1, Max = 1000, Default = 500 },
    Increment = 1,
    Callback  = function(v)
        RejoinCfg.PoliceTarget = (tonumber(v) or 500) * 1000000
        markDirty()
    end,
}))

reg("RejoinRideMin", RejoinTab:Slider({
    Title     = "RideGO Timer (Minutes)",
    Value     = { Min = 1, Max = 120, Default = 20 },
    Increment = 1,
    Callback  = function(v)
        RejoinCfg.RideMinutes = tonumber(v) or 20
        markDirty()
    end,
}))

RejoinTab:Button({
    Title    = "Rejoin Now",
    Callback = function() RejoinServer("manual", false) end,
})

local MiscTab = Window:Tab({ Title = "Misc", Icon = "settings" })

MiscTab:Button({
    Title    = "Rejoin Server",
    Callback = function() RejoinServer("manual", false) end,
})

MiscTab:Button({
    Title    = "Toggle Blackscreen",
    Callback = function()
        BlackScreen.Enabled = not BlackScreen.Enabled
    end,
})

reg("AutoExecute", MiscTab:Toggle({
    Title   = "Auto Execute",
    Default = getgenv().__PROJECTSION_AUTOEXEC == true,
    Callback = function(state)
        getgenv().__PROJECTSION_AUTOEXEC = state
        if state then
            local ok = queueSelf()
            cfgLog("auto execute on | queued: " .. tostring(ok))
        else
            cfgLog("auto execute off")
        end
        markDirty()
    end,
}))

reg("UITransparency", MiscTab:Slider({
    Title     = "UI Transparency",
    Value     = { Min = 0, Max = 70, Default = 22 },
    Increment = 1,
    Callback  = function(v)
        pcall(function() Window:SetTransparency(v / 100) end)
        markDirty()
    end,
}))

if Window.Censor then reg("CensorProfile", Window.Censor) end

local ConfigTab = Window:Tab({ Title = "Config", Icon = "save" })

_G.__cfgLogParagraph = ConfigTab:Paragraph({ Title = "Config Log", Desc = "waiting..." })

ConfigTab:Button({
    Title    = "Save Config",
    Callback = function()
        if not Config then cfgLog("save failed: config manager unavailable") return end
        local ok, err = pcall(function() Config:Save() end)
        cfgLog(ok and ("saved: " .. CONFIG_NAME) or ("save failed: " .. tostring(err)))
    end,
})

ConfigTab:Button({
    Title    = "Load Config",
    Callback = function()
        if not Config then cfgLog("load failed: config manager unavailable") return end
        local ok, err = pcall(function() Config:Load() end)
        cfgLog(ok and ("loaded: " .. CONFIG_NAME) or ("load failed: " .. tostring(err)))
    end,
})

local StatsTab = Window:Tab({ Title = "Stats", Icon = "bar-chart-2" })

do
    local rateChart = nil
    if type(StatsTab.Chart) == "function" then
        local okChart, chart = pcall(function()
            return StatsTab:Chart({
                Title     = "Earning per hour (live)",
                Height    = 150,
                MaxPoints = 36,
                Format    = function(v) return formatRP(math.floor(v + 0.5)) .. "/h" end,
            })
        end)
        if okChart then rateChart = chart end
    end
    if rateChart then
        task.spawn(function()
            local samples = {}
            while true do
                task.wait(5)
                local now = os.clock()
                samples[#samples + 1] = { t = now, e = _G.TotalEarning or 0 }
                while #samples > 1 and now - samples[1].t > 120 do table.remove(samples, 1) end
                local first = samples[1]
                local span = now - first.t
                local rate = 0
                if span >= 5 then rate = math.max(0, ((_G.TotalEarning or 0) - first.e) / span * 3600) end
                local active = getActiveSeconds()
                pcall(function() rateChart:Push(rate) end)
                pcall(function()
                    rateChart:SetReference(active >= 60 and ((_G.TotalEarning or 0) / active * 3600) or nil)
                end)
            end
        end)
    end
end

statTimer   = StatsTab:Paragraph({ Title = "Session Timer",  Desc = "00:00:00" })
statRPH     = StatsTab:Paragraph({ Title = "Earning / Hour", Desc = "—" })
statTotal   = StatsTab:Paragraph({ Title = "Total Earned",   Desc = "RP. 0" })
statBalance = StatsTab:Paragraph({ Title = "Money Balance",  Desc = formatRP(PlayerData.RPValue.Value) })
statBreak   = StatsTab:Paragraph({ Title = "By Job", Desc = "Courier: RP. 0\nBarista: RP. 0\nPolice: RP. 0\nRideGO: RP. 0" })

task.spawn(function()
    while true do
        task.wait(1)
        pcall(function() statTimer:SetDesc(formatTime(getActiveSeconds())) end)
        pcall(function() statBalance:SetDesc(formatRP(PlayerData.RPValue.Value)) end)
    end
end)

task.spawn(function()
    task.wait(3)
    if Config then
        local exists = false
        pcall(function()
            local all = Window.ConfigManager:AllConfigs()
            for _, n in ipairs(all) do if n == CONFIG_NAME then exists = true end end
        end)
        if exists then
            local ok, err = pcall(function() Config:Load() end)
            cfgLog(ok and ("auto loaded: " .. CONFIG_NAME) or ("auto load failed: " .. tostring(err)))
        else
            cfgLog("no saved config, using defaults")
        end
    else
        cfgLog("config manager unavailable in this WindUI build")
    end
    ConfigReady = true
    while true do
        task.wait(5)
        if ConfigDirty and Config then
            ConfigDirty = false
            local ok, err = pcall(function() Config:Save() end)
            cfgLog(ok and "auto saved" or ("auto save failed: " .. tostring(err)))
        end
    end
end)

pcall(function() Window:SelectTab(1) end)
pcall(function()
    if _G.__ProjectsionUIError then
        Wind:Notify({ Title = "Custom UI failed to load", Content = tostring(_G.__ProjectsionUIError), Duration = 25 })
    else
        Wind:Notify({ Title = "Projectsion", Content = "Loaded. Config auto-loads in a few seconds.", Type = "success", Duration = 4 })
    end
end)

warn("[PROJECTSION] Loaded.")