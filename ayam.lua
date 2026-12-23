if not game:IsLoaded() then game.Loaded:Wait() end

local RS         = game:GetService("ReplicatedStorage")
local Players    = game:GetService("Players")
local VIM        = game:GetService("VirtualInputManager")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local remotes   = RS:WaitForChild("NetworkContainer", 30):WaitForChild("RemoteEvents", 30)
local JobRemote = remotes:WaitForChild("Job", 30)
local NpcDialog = remotes:WaitForChild("NpcDialog", 30)
local lp        = Players.LocalPlayer
local PlayerGui = lp:WaitForChild("PlayerGui")

if not NpcDialog then
    warn("[auto] RemoteEvents.NpcDialog tidak ada - script berhenti")
    return nil
end

local TAKE      = { ["Tanya Pesanan"] = true, ["Ask for order"] = true }
local FAST_WALK = 60
local SETTLE    = 0.45

local WAIT_CF      = CFrame.new(-2.068, 23.345, 8425.705, 0.638, 0, -0.770, 0, 1, 0, 0.770, 0, 0.638)
local WAIT_TRIES   = 3
local COUNTER_WAIT = 90
local FLOOR_Y      = WAIT_CF.Position.Y
local MAX_RISE     = 9
local MAX_DROP     = 5

local NOCLIP       = false
local USE_NOCLIP   = true
local _noclipConn  = nil
local safeCF       = WAIT_CF
local savedCollide = setmetatable({}, { __mode = "k" })

local function onFloorLevel(y)
    return y <= FLOOR_Y + MAX_RISE and y >= FLOOR_Y - MAX_DROP
end

local function floorPos(pos)
    return Vector3.new(pos.X, FLOOR_Y, pos.Z)
end

local function resetVelocity(root)
    pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function insideGeometry(root)
    local ex = { lp.Character }
    local cust = workspace:FindFirstChild("BaristaCustomers")
    if cust then ex[#ex + 1] = cust end
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ex
    local ok, parts = pcall(function()
        return workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(2, 4, 1.5), params)
    end)
    if not ok or not parts then return false end
    for _, p in ipairs(parts) do
        if p.CanCollide and not p:IsA("Terrain") then return true end
    end
    return false
end

local function disableCollision(c)
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("BasePart") and d.CanCollide then
            savedCollide[d] = true
            d.CanCollide = false
        end
    end
end

local function setNoclip(on)
    NOCLIP = on and true or false
    local c    = lp.Character
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if NOCLIP then
        if c then disableCollision(c) end
    else
        if c and root and (insideGeometry(root) or not onFloorLevel(root.Position.Y)) then
            c:PivotTo(safeCF)
            resetVelocity(root)
        end
        for d in pairs(savedCollide) do
            if d.Parent and d.Name ~= "HumanoidRootPart" then d.CanCollide = true end
            savedCollide[d] = nil
        end
    end
    if NOCLIP and not _noclipConn then
        _noclipConn = RunService.Stepped:Connect(function()
            if NOCLIP and lp.Character then disableCollision(lp.Character) end
        end)
    elseif not NOCLIP and _noclipConn then
        _noclipConn:Disconnect()
        _noclipConn = nil
    end
end

local B = {
    running = false, cup = nil, cupN = 0, lastOrder = nil, newOrderAt = nil,
    served = 0, log = {}, takeAt = {},
    seenAt = setmetatable({}, { __mode = "k" }),
}

local oldB = _G.__baristaAuto
if oldB and type(oldB) == "table" and oldB.stop then
    pcall(function() oldB.stop() end)
end
_G.__baristaAuto = B

local pending = {}
local Barista  = nil
local lastTarget, tooFarAt = nil, nil

local _totalEarned   = 0
local _activeSeconds = 0
local _farmTickStart = nil
local _lastNotifText = ""

local statTimer, statRPH, statTotal, statBalance = nil, nil, nil, nil

local function formatRP(v)
    local s         = string.format("%.0f", v)
    local formatted = s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
    return "RP. " .. formatted
end

local function formatTime(secs)
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    local s = math.floor(secs % 60)
    return string.format("%02d:%02d:%02d", h, m, s)
end

local function getActiveSeconds()
    if _farmTickStart then return _activeSeconds + (tick() - _farmTickStart) end
    return _activeSeconds
end

local function computeRPH()
    local secs = getActiveSeconds()
    if secs < 60 then return "—" end
    return formatRP((_totalEarned / secs) * 3600) .. "/h"
end

local function syncFarmTimer()
    if B.running and not _farmTickStart then
        _farmTickStart = tick()
    elseif not B.running and _farmTickStart then
        _activeSeconds = _activeSeconds + (tick() - _farmTickStart)
        _farmTickStart = nil
    end
end

local function pushStats()
    pcall(function() statTotal:SetDesc(formatRP(_totalEarned)) end)
    pcall(function() statRPH:SetDesc(computeRPH()) end)
end

task.spawn(function()
    local ok, NOTIF = pcall(function()
        return lp:WaitForChild("PlayerGui", 30)
            :WaitForChild("MainUI", 30)
            :WaitForChild("Frame4", 30)
            :WaitForChild("NOTIF", 30)
    end)
    if not ok or not NOTIF then return end
    NOTIF:GetPropertyChangedSignal("Text"):Connect(function()
        local text = NOTIF.Text
        if text == "" or text == _lastNotifText then return end
        _lastNotifText = text
        if text:lower():find("terlalu jauh", 1, true) then tooFarAt = os.clock() end
        if text:find("NC_SHIFT_LIMIT")
            or text:lower():find("shift limit")
            or text:lower():find("shift kurir") then return end
        local digits = text:gsub("[^%d]", "")
        if digits ~= "" then
            local amount = tonumber(digits) or 0
            if amount > 0 and B.running then
                _totalEarned = _totalEarned + amount
                pushStats()
            end
        end
    end)
end)

PlayerGui.DescendantAdded:Connect(function(inst)
    if not inst:IsA("TextLabel") then return end
    local function check()
        local t = inst.Text
        if type(t) == "string" and t ~= "" and t:lower():find("terlalu jauh", 1, true) then
            tooFarAt = os.clock()
        end
    end
    check()
    inst:GetPropertyChangedSignal("Text"):Connect(check)
end)

local function log(fmt, ...)
    local s = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    B.log[#B.log + 1] = s
    if #B.log > 80 then table.remove(B.log, 1) end
    print("[auto] " .. s)
end

local function character()
    local c = lp.Character or lp.CharacterAdded:Wait()
    return c, c:FindFirstChild("HumanoidRootPart")
end

local function controls(enable)
    pcall(function()
        local cs = require(lp.PlayerScripts:WaitForChild("PlayerModule")):GetControls()
        if enable then cs:Enable() else cs:Disable() end
    end)
end

local function hideBrewUI()
    for _, nm in ipairs({ "BrewMinigame", "BrewHoldArea" }) do
        local job = PlayerGui:FindFirstChild("Job")
        local f   = job and job:FindFirstChild(nm)
        if f then f.Visible = false end
    end
end

local function hidePicker()
    local job    = PlayerGui:FindFirstChild("Job")
    local picker = job and job:FindFirstChild("ChoicePicker")
    if picker and picker.Visible then picker.Visible = false end
end

local function setupUi()
    if _G.__axiumBaristaUi then return end
    _G.__axiumBaristaUi = true

    local function muteSounds(root)
        local job    = root:FindFirstChild("Job")
        local bar    = job and job:FindFirstChild("Barista")
        local sounds = bar and bar:FindFirstChild("Sounds")
        if not sounds then return end
        for _, s in ipairs(sounds:GetChildren()) do
            if s:IsA("Sound") then
                if s.Volume ~= 0 then s.Volume = 0 end
                if s.IsPlaying then pcall(function() s:Stop() end) end
            end
        end
    end

    RunService.Heartbeat:Connect(hidePicker)

    task.spawn(function()
        while true do
            muteSounds(PlayerGui)
            muteSounds(StarterGui)
            task.wait(0.5)
        end
    end)

    log("ChoicePicker dimatikan, sound Barista di-mute")
end

local function advanceDialog(maxPresses)
    if lp:GetAttribute("NpcDialogOpen") == nil then return true end
    for _ = 1, (maxPresses or 14) do
        if lp:GetAttribute("NpcDialogOpen") == nil then return true end
        pcall(function()
            VIM:SendKeyEvent(true,  Enum.KeyCode.Space, false, game)
            task.wait(0.06)
            VIM:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
        end)
        task.wait(0.3)
    end
    return lp:GetAttribute("NpcDialogOpen") == nil
end

local function stationPart(name)
    local st = workspace:FindFirstChild("Barista")
    st = st and st:FindFirstChild("Stations")
    local s = st and st:FindFirstChild(name)
    if not s then return nil end
    if s:IsA("BasePart") then return s end
    return s.PrimaryPart or s:FindFirstChildWhichIsA("BasePart", true)
end

local function pivotTo(pos)
    local c, root = character()
    if not root then return false end
    c:PivotTo(CFrame.new(floorPos(pos) + Vector3.new(0, 0, 2)) * root.CFrame.Rotation)
    resetVelocity(root)
    task.wait(SETTLE)
    return true
end

local WALK_TIMEOUT = 12
local WALK_ARRIVE  = 5

local function flatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function near(pos, dist)
    local _, root = character()
    if not root then return false end
    return flatDist(root.Position, pos) <= (dist or 9) and onFloorLevel(root.Position.Y)
end

local function walkTo(pos)
    local c, root = character()
    if not root then return false end
    local target = floorPos(pos)

    local function arrived()
        local p = root.Position
        return flatDist(p, target) <= WALK_ARRIVE and onFloorLevel(p.Y)
    end

    if not onFloorLevel(root.Position.Y) then
        c:PivotTo(safeCF)
        resetVelocity(root)
        task.wait(SETTLE)
    end

    if arrived() then return true end

    local hum = c:FindFirstChildWhichIsA("Humanoid")
    if not hum then return false end

    local finished = false
    local conn     = hum.MoveToFinished:Connect(function()
        finished = true
    end)
    hum:MoveTo(target)

    local deadline    = tick() + WALK_TIMEOUT
    local lastReissue = tick()
    while not arrived() and not finished and tick() < deadline do
        if tick() - lastReissue >= 4 then
            hum:MoveTo(target)
            lastReissue = tick()
        end
        task.wait(0.1)
    end
    conn:Disconnect()

    if not arrived() then
        log("jalan gagal - snap ke target")
        pivotTo(pos)
        c, root = character()
        return arrived()
    end

    task.wait(SETTLE)
    return true
end

local function onShift()
    return workspace:FindFirstChild("BaristaCustomers") ~= nil
end

local function hookBarista(remote)
    if not remote or remote == Barista then return end
    Barista = remote
    remote.OnClientEvent:Connect(function(action, a1, a2, a3)
        if action == "CupState" then
            B.cup  = a1
            B.cupN = B.cupN + 1
        elseif action == "NewOrder" then
            B.newOrderAt = os.clock()
            log("ev NewOrder")
        elseif action == "OrderTaken" then
            B.lastOrder  = { id = a1, menu = a2, flavour = a3 }
            B.newOrderAt = nil
            log("ev OrderTaken id=%s menu=%s flavour=%s", tostring(a1), tostring(a2), tostring(a3))
        elseif action == "BrewStart" then
            pending.brew = { duration = a1, t = os.clock() }
        elseif action == "PickPrompt" then
            pending.pick = { kind = a1, options = a2, t = os.clock() }
        end
    end)
end

local function ensureBarista(timeout)
    local cur = remotes:FindFirstChild("Barista")
    if not cur and timeout then
        cur = remotes:WaitForChild("Barista", timeout)
    end
    if cur and cur ~= Barista then hookBarista(cur) end
    return cur
end

local function barista(action, ...)
    local r = remotes:FindFirstChild("Barista") or ensureBarista(5)
    if not r then return false end
    r:FireServer(action, ...)
    return true
end

local function waitFor(fn, timeout)
    local t0 = os.clock()
    while os.clock() - t0 < (timeout or 5) do
        if fn() then return true end
        task.wait(0.1)
    end
    return false
end

local function counter()
    local folder = workspace:FindFirstChild("BaristaCustomers")
    if not folder then return nil end
    for _, m in ipairs(folder:GetChildren()) do
        local hrp = m:FindFirstChild("HumanoidRootPart")
        local p   = hrp and hrp:FindFirstChild("BaristaServePrompt")
        if p then
            local id = tonumber(string.match(p.ObjectText or "", "#(%d+)"))
            if id then
                local _, root = character()
                B.seenAt[m]  = B.seenAt[m] or os.clock()
                return {
                    id      = id,
                    model   = m.Name,
                    action  = p.ActionText,
                    enabled = p.Enabled,
                    seenAt  = B.seenAt[m],
                    pos     = hrp and hrp.Position,
                    dist    = (root and hrp) and (root.Position - hrp.Position).Magnitude or -1,
                }
            end
        end
    end
end

local function doStation(name)
    local part = stationPart(name)
    if not part then return nil, "station " .. tostring(name) .. " tidak ada" end
    lastTarget = part.Position
    if not walkTo(part.Position) then return nil, "gagal mendekat ke " .. tostring(name) end
    pending.pick, pending.brew = nil, nil
    local before = B.cupN
    barista("Station", name)
    local ok = waitFor(function() return pending.pick ~= nil or pending.brew ~= nil or B.cupN > before end, 3)
    return ok
end

local function pickFlavour(flavour)
    local p = pending.pick
    pending.pick = nil
    if not p or p.kind ~= "Flavour" then return nil, "tidak ada PickPrompt Flavour" end
    local choice, valid = flavour, false
    for _, o in ipairs(p.options or {}) do if o == choice then valid = true end end
    if not valid then
        barista("Pick", "Flavour", nil)
        return nil, { err = "flavour tidak valid", options = p.options }
    end
    barista("Pick", "Flavour", choice)
    log("flavour %s", choice)
    return true
end

local function doBrew()
    local b = pending.brew
    pending.brew = nil
    if b then
        local dur    = tonumber(b.duration) or 0
        local target = (b.t or os.clock()) + dur + 0.3
        local now    = os.clock()
        if target > now then task.wait(target - now) end
    end
    hideBrewUI()
    controls(true)
    barista("BrewResult", 1)
    task.wait(0.3)
    log("BrewResult(1)")
    return true
end

local function serve()
    local c = counter()
    if not c then return nil, "tidak ada pelanggan untuk serve" end
    if c.pos then
        lastTarget = c.pos
        if not near(c.pos, 8) and not walkTo(c.pos) then return nil, "gagal mendekat ke pelanggan" end
    end
    barista("Serve", c.id)
    log("Serve(%d)", c.id)
    B.served = B.served + 1
    return true
end

local function speedUpCustomers()
    local folder = workspace:FindFirstChild("BaristaCustomers")
    if not folder then return end
    for _, m in ipairs(folder:GetChildren()) do
        local h = m:FindFirstChildWhichIsA("Humanoid")
        if h and h.WalkSpeed < FAST_WALK then h.WalkSpeed = FAST_WALK end
    end
end

local function customerAtCounter()
    local c = counter()
    if not c or not TAKE[c.action] then return false end
    local arrived = B.newOrderAt or c.seenAt
    return arrived ~= nil and (os.clock() - arrived) >= 3.8
end

local function goToWaitSpot()
    ensureBarista(20)

    local reached = false
    for i = 1, WAIT_TRIES do
        if walkTo(WAIT_CF.Position) then
            reached = true
            break
        end
        log("waypoint belum sampai (%d/%d)", i, WAIT_TRIES)
    end

    local c, root = character()
    if not reached and root then
        c:PivotTo(WAIT_CF)
        resetVelocity(root)
        task.wait(SETTLE)
        reached = true
        log("teleport ke waypoint")
    end

    if reached then
        c, root = character()
        if root then c:PivotTo(CFrame.new(root.Position) * WAIT_CF.Rotation) end
        safeCF = WAIT_CF
        log("sampai di waypoint")
    end

    local ready = waitFor(function()
        return not B.running or customerAtCounter()
    end, COUNTER_WAIT)
    log(ready and "pelanggan di kasir" or "timeout nunggu kasir")
end

local function guardLoop()
    while B.running do
        task.wait(0.1)
        if onShift() then
            local c    = lp.Character
            local root = c and c:FindFirstChild("HumanoidRootPart")
            local hum  = c and c:FindFirstChildWhichIsA("Humanoid")
            if root and hum then
                local y = root.Position.Y
                if not onFloorLevel(y) then
                    log("posisi keluar jalur (y=%.1f) - balik ke posisi aman", y)
                    c:PivotTo(safeCF)
                    resetVelocity(root)
                    task.wait(SETTLE)
                elseif hum.FloorMaterial ~= Enum.Material.Air and math.abs(y - FLOOR_Y) <= 2 then
                    safeCF = root.CFrame
                end
            end
        end
    end
end

function B.startJob()
    if onShift() then return true end
    local bar    = workspace:FindFirstChild("Barista")
    if not bar then bar = workspace:WaitForChild("Barista", 15) end
    local mgr    = bar and bar:FindFirstChild("NPC_BARISTA_MANAGER")
    local prompt = mgr and mgr:FindFirstChild("DialogPrompt", true)
    if not prompt then return nil, "prompt manager tidak ada" end

    local c0, root = character()
    local hrp      = mgr:FindFirstChild("HumanoidRootPart") or mgr:FindFirstChildWhichIsA("BasePart", true)
    if root and hrp and (root.Position - hrp.Position).Magnitude > 10 then
        c0:PivotTo(CFrame.new(hrp.Position + Vector3.new(0, 0, 3)))
        resetVelocity(root)
        task.wait(SETTLE)
    end

    local opened = false
    local c = NpcDialog.OnClientEvent:Connect(function(a) if a == "Start" then opened = true end end)
    pcall(function() prompt:InputHoldBegin() end)
    task.wait(0.2)
    pcall(function() prompt:InputHoldEnd() end)
    waitFor(function() return opened end, 5)
    c:Disconnect()
    if not opened then return nil, "dialog tidak terbuka" end

    advanceDialog(12)
    if not waitFor(onShift, 5) then return nil, "job tidak aktif" end
    B.cup, B.lastOrder, pending.pick, pending.brew = nil, nil, nil, nil
    log("job aktif")
    goToWaitSpot()
    return true
end

function B.restartShift()
    log("state tidak sinkron - restart shift")
    pcall(function() JobRemote:FireServer("Unemployee") end)
    task.wait(2.5)
    B.cup, B.lastOrder = nil, nil
    pending.pick, pending.brew = nil, nil
    return B.startJob()
end

function B.takeOrder()
    local c = counter()
    if not c then return nil, "belum ada pelanggan" end
    if not TAKE[c.action] then return nil, ("aksi: %s"):format(c.action) end
    local arrived = B.newOrderAt or c.seenAt
    if arrived and (os.clock() - arrived) < 3.8 then
        return nil, "belum sampai kasir (server)"
    end
    local last = B.takeAt[c.id]
    if last and (os.clock() - last) < 1.2 then return nil, "cooldown" end
    B.takeAt[c.id] = os.clock()
    if c.pos then
        lastTarget = c.pos
        if not near(c.pos, 8) and not walkTo(c.pos) then return nil, "gagal mendekat ke pelanggan" end
    end
    barista("TakeOrder", c.id)
    log("TakeOrder(%d)", c.id)
    return c.id
end

function B.takeCup(menu)
    if B.cup and not B.cup.ruined then return nil, "sudah pegang gelas" end
    local part = stationPart("CupRack")
    if part then lastTarget = part.Position end
    if part and not walkTo(part.Position) then return nil, "gagal mendekat ke CupRack" end
    pending.pick = nil
    barista("Station", "CupRack")
    if not waitFor(function() return pending.pick ~= nil end, 4) then return nil, "PickPrompt tidak datang" end
    local pick = pending.pick
    if pick.kind ~= "Menu" or type(pick.options) ~= "table" then
        barista("Pick", pick.kind, nil)
        return nil, "PickPrompt menu kosong"
    end
    local choice, valid = menu, false
    for _, o in ipairs(pick.options) do if o == choice then valid = true end end
    if not valid then
        barista("Pick", "Menu", nil)
        return nil, { err = "menu tidak valid", options = pick.options }
    end
    barista("Pick", "Menu", choice)
    local ok = waitFor(function() return B.cup and B.cup.menuId == choice end, 4)
    if not ok then return nil, "CupState tidak datang" end
    log("gelas %s", choice)
    return B.cup
end

function B.status()
    local bar  = PlayerGui:FindFirstChild("Job")
    bar        = bar and bar:FindFirstChild("Barista")
    local hint = bar and bar:FindFirstChild("Hint")
    return {
        onShift   = onShift(),
        cup       = B.cup,
        lastOrder = B.lastOrder,
        hint      = hint and hint.Text or nil,
        counter   = counter(),
        served    = B.served,
        running   = B.running,
        noclip    = NOCLIP,
    }
end

function B.run()
    if B.running then return end
    B.running = true
    setNoclip(USE_NOCLIP)
    syncFarmTimer()
    task.spawn(guardLoop)
    task.spawn(function()
        if lp:GetAttribute("NpcDialogOpen") ~= nil then advanceDialog(8) end

        while B.running do
            if tooFarAt and os.clock() - tooFarAt < 5 then
                tooFarAt = nil
                if lastTarget then
                    log("server: terlalu jauh - snap ke target")
                    pivotTo(lastTarget)
                end
            end

            if onShift() then
                ensureBarista(5)
                speedUpCustomers()
            end

            if not onShift() then
                local ok = B.startJob()
                if ok then
                    ensureBarista(20)
                    log("remote Barista siap")
                end

            elseif not B.cup then
                advanceDialog(10)
                local c = counter()
                if c and not TAKE[c.action] and c.enabled then
                    local _, err = serve()
                    if not err then
                        task.wait(0.8)
                        advanceDialog(8)
                        B.cup, B.lastOrder = nil, nil
                    end
                elseif c and not TAKE[c.action] and not c.enabled and not B.lastOrder then
                    log("desync: action=%s enabled=%s last=%s", tostring(c.action), tostring(c.enabled), tostring(B.lastOrder ~= nil))
                    B.restartShift()
                elseif not B.lastOrder then
                    B.takeOrder()
                else
                    local _, err = B.takeCup(B.lastOrder.menu)
                    if err then
                        if type(err) == "table" then log("cup: %s", tostring(err.err)) end
                    end
                end

            elseif B.cup.ruined then
                local trashPart = stationPart("Trash")
                if trashPart then
                    lastTarget = trashPart.Position
                    walkTo(trashPart.Position)
                end
                if not trashPart or near(trashPart.Position, 11) then
                    barista("Station", "Trash")
                    task.wait(1)
                    B.cup = nil
                    log("gelas dibuang")
                else
                    pivotTo(trashPart.Position)
                end

            elseif B.cup.nextStep == nil then
                local _, err = serve()
                if not err then
                    task.wait(0.8)
                    advanceDialog(8)
                    B.cup       = nil
                    B.lastOrder = nil
                end

            elseif B.cup.nextStep == "Brew" then
                if pending.brew then doBrew() end

            elseif B.cup.nextStation then
                local name = B.cup.nextStation
                local okw  = doStation(name)
                if okw then
                    if pending.pick then
                        pickFlavour(B.lastOrder and B.lastOrder.flavour)
                    elseif pending.brew then
                        doBrew()
                    end
                end
            end

            task.wait(0.25)
        end
        syncFarmTimer()
    end)
    log("loop jalan")
end

function B.stop()
    B.running = false
    setNoclip(false)
    syncFarmTimer()
    log("loop berhenti")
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
        warn("[auto] custom UI failed to load, using WindUI: " .. lastErr)
        Wind = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"))()
    end
end

local Window = Wind:CreateWindow({
    Title      = "AutoBarista Jakarta",
    SubTitle   = "Autofarm",
    TabWidth   = 160,
    Size       = UDim2.fromOffset(580, 460),
    Theme      = "Dark",
    OpenButton = {
        Enabled   = true,
        Title     = "AutoBarista",
        Draggable = true,
    },
})

local FarmTab = Window:Tab({ Title = "Autofarm", Icon = "coffee" })

FarmTab:Toggle({
    Title    = "Auto Barista",
    Default  = false,
    Callback = function(state)
        if state then
            setupUi()
            B.run()
        else
            B.stop()
        end
    end,
})

local servedLabel = FarmTab:Paragraph({ Title = "Served", Desc = "0" })
task.spawn(function()
    while true do
        task.wait(1)
        pcall(function() servedLabel:SetDesc(tostring(B.served)) end)
    end
end)

FarmTab:Button({
    Title    = "Print Status ke Console",
    Callback = function()
        local s = B.status()
        print("[auto] onShift:", s.onShift)
        print("[auto] served:",  s.served)
        print("[auto] running:", s.running)
        print("[auto] noclip:",  s.noclip)
        print("[auto] cup:",     s.cup and s.cup.nextStation or "nil")
        print("[auto] order:",   s.lastOrder and s.lastOrder.menu or "nil")
    end,
})

local SettingsTab = Window:Tab({ Title = "Settings", Icon = "settings" })

SettingsTab:Toggle({
    Title    = "Noclip",
    Default  = true,
    Callback = function(v)
        USE_NOCLIP = v
        if B.running then setNoclip(v) end
    end,
})

SettingsTab:Slider({
    Title     = "Customer Walk Speed",
    Value     = { Min = 16, Max = 200, Default = 60 },
    Increment = 1,
    Callback  = function(v) FAST_WALK = v end,
})

SettingsTab:Slider({
    Title     = "Settle Delay (ms)",
    Value     = { Min = 100, Max = 1000, Default = 450 },
    Increment = 10,
    Callback  = function(v) SETTLE = v / 1000 end,
})

SettingsTab:Button({
    Title    = "Keluar Job (Unemployee)",
    Callback = function()
        B.stop()
        pcall(function() JobRemote:FireServer("Unemployee") end)
        B.cup, B.lastOrder = nil, nil
        pending.pick, pending.brew = nil, nil
        print("[auto] keluar job")
    end,
})

local StatsTab = Window:Tab({ Title = "Stats", Icon = "bar-chart-2" })

statTimer   = StatsTab:Paragraph({ Title = "Session Timer",  Desc = "00:00:00" })
statRPH     = StatsTab:Paragraph({ Title = "Earning / Hour", Desc = "—" })
statTotal   = StatsTab:Paragraph({ Title = "Total Earned",   Desc = "RP. 0" })
statBalance = StatsTab:Paragraph({ Title = "Money Balance",  Desc = "RP. 0" })

task.spawn(function()
    while true do
        task.wait(1)
        pcall(function() statTimer:SetDesc(formatTime(getActiveSeconds())) end)
        pcall(function() statRPH:SetDesc(computeRPH()) end)
        local PlayerData = lp:FindFirstChild("PlayerData") or lp:FindFirstChild("leaderstats")
        local rpVal      = PlayerData and (PlayerData:FindFirstChild("RPValue") or PlayerData:FindFirstChild("RP") or PlayerData:FindFirstChild("Money"))
        pcall(function()
            statBalance:SetDesc(rpVal and formatRP(rpVal.Value) or "—")
        end)
    end
end)

local MiscTab = Window:Tab({ Title = "Misc", Icon = "play" })

MiscTab:Button({
    Title    = "▶  Launch YouTube Music Player",
    Callback = function()
        task.spawn(function()
            local ok, err = pcall(function()
                loadstring(game:HttpGet(
                    "https://raw.githubusercontent.com/Dan41/Roblox-Scripts/refs/heads/main/Youtube%20Music%20Player/YoutubeMusicPlayer.lua",
                    true
                ))()
            end)
            if not ok then warn("[YMP] gagal launch:", err) end
        end)
    end,
})

MiscTab:Button({
    Title    = "Clear Log",
    Callback = function()
        B.log = {}
        print("[auto] log dikosongkan")
    end,
})

MiscTab:Button({
    Title    = "Dump Log ke Console",
    Callback = function()
        for i, line in ipairs(B.log) do
            print(string.format("[log %d] %s", i, line))
        end
    end,
})

pcall(function() Window:SelectTab(1) end)
pcall(function()
    if _G.__ProjectsionUIError then
        Wind:Notify({ Title = "Custom UI failed to load", Content = tostring(_G.__ProjectsionUIError), Duration = 25 })
    end
end)

setupUi()
print("[auto] UI siap — aktifkan Auto Barista di tab Autofarm")
print("[auto] B.stop() | B.status() | B.run() tersedia di console")

return B
