-- CDID Christmas Quest Automation (Chapter 1 + Chapter 2 + Chapter 3 sampai tamat)
-- Chapter 1 : Santa, Witness, Gatekeeper, Snowball Traffic 20/20 (KeyTake 1/3),
--             Snowman build (twigs + roll + stack + decorate) + Affinity 100% (pecahan 2/3),
--             Thief chase 5x (mobil sendiri, bump dari belakang) + KeyTake 3/3, Final gate.
-- Chapter 2 : Masuk gerbang (dialog 2 pilihan "enter"), Elder dialog, Lantern puzzle (5 ronde),
--             Ice cracks 8/8, Spawn mobil + Race 3 lap, Crystal hunt 12/12 (anti-cheat aware),
--             Finale stage 8/9 (lock InsertKey + portal).
-- Chapter 3 : Boss Ondel-Ondel di stadion es (dodge slam/boulder/sweep, sembunyi di pilar saat storm,
--             parry Q buat reflect + stagger, pickup snowball + throw ke kepala saat stagger,
--             retry lobby kalau kalah) -> post-win reset character keluar otherworld ->
--             teleport ke Santa di kota -> dialog -> Scene ch3_gift (cutscene hadiah) -> tamat.
--
-- Catatan anti-cheat:
--   Toast "Kamu pindahnya kecepetan buat quest ini. Coba lagi N detik lagi."
--   -> listener global mencatat cooldownUntil = now + N + 1.5s.
--   -> selama cooldown TIDAK teleport / TIDAK aksi; tunggu sampai habis lalu ulangi aksi yang sama di tempat.
--
-- Catatan pemakaian:
--   Script bisa dijalankan dari awal quest maupun di-resume dari tengah (membaca HUD chapter/title/progress
--   + attribute BossDefeated/BossQuest/InBossFight/XmasOtherWorld). Misal mulai saat HUD Chapter 2 ->
--   otomatis selesaiin Chapter 2 -> lanjut Chapter 3 (boss) -> balikin hadiah ke Santa. Kalau Chapter 3
--   sudah tamat, script cuma mendeteksi selesai lalu berhenti tanpa aksi apa pun.
--   Semua stage memakai remote event yang sama seperti yang sudah diverifikasi live.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local NetworkEvents = ReplicatedStorage:WaitForChild("NetworkContainer"):WaitForChild("RemoteEvents")
local NpcDialogRemote = NetworkEvents:WaitForChild("NpcDialog")
local ChristmasQuestRemote = NetworkEvents:WaitForChild("ChristmasQuest")

local SnowballRemotes = ReplicatedStorage:WaitForChild("CDID_ChristmasEvent")
	:WaitForChild("SnowballSystem")
	:WaitForChild("Remotes")
local PickupRequest = SnowballRemotes:WaitForChild("PickupRequest")
local ThrowRequest = SnowballRemotes:WaitForChild("ThrowRequest")
local ChargeStart = SnowballRemotes:WaitForChild("ChargeStart")
local SnowballShared = require(ReplicatedStorage:WaitForChild("CDID_ChristmasEvent"):WaitForChild("SnowballSystem"):WaitForChild("Shared"))

-- Snowball "asli" = ada Tool ber-atribut SnowballTool di karakter (atau backpack,
-- lalu di-equip). Atribut Snowballs bisa basi (>0 tanpa Tool) setelah transisi/
-- reset chapter; server menolak ThrowRequest diam-diam saat Tool tidak ada.
-- Semua stage snowball harus cek Tool (bukan atribut) dan pickup ulang saat habis.
local function countSnowballToolsIn(container)
	local n = 0
	if container then
		for _, d in ipairs(container:GetChildren()) do
			if d:IsA("Tool") and d:GetAttribute("SnowballTool") == true then
				n = n + 1
			end
		end
	end
	return n
end

local function snowballToolCount()
	local char = LocalPlayer.Character
	local n = countSnowballToolsIn(char)
	if n == 0 then
		local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
		local tool = nil
		if bp then
			for _, d in ipairs(bp:GetChildren()) do
				if d:IsA("Tool") and d:GetAttribute("SnowballTool") == true then
					tool = d
					break
				end
			end
		end
		if tool then
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				pcall(function()
					hum:EquipTool(tool)
				end)
				n = countSnowballToolsIn(char)
			end
		end
	end
	return n
end

local SnowmanRemotes = ReplicatedStorage:WaitForChild("CDID_ChristmasEvent")
	:WaitForChild("SnowmanSystem")
	:WaitForChild("Remotes")
local SnowmanAction = SnowmanRemotes:WaitForChild("Action")

local TRAFFIC_ROADSIDE = Vector3.new(-10106, 1343.6999511719, -8176)
local CH1_GATE_POS = Vector3.new(-12005.370117188, 1342.1022949219, -8121.1108398438)
local SNOW_FIELD_FALLBACK = Vector3.new(-9700, 1343.800048828125, -9520)
local ELDER_FALLBACK = Vector3.new(-15000, 1347.8074951171875, -8432)
local THIEF_FALLBACK = Vector3.new(-9211.900390625, 1343.699951171875, -7968.89990234375)
local THIEF_START_POS = Vector3.new(-10584.3, 1382.5, -9982.4)

-- State global (juga disimpan di _G.ChristmasAuto supaya bisa diintip/debug dari executor lain)
local Q = {
	log = {},
	startedAt = os.clock(),
	cooldownUntil = 0,
	lastToast = "",
	ch2 = nil,            -- tabel Ch2 terakhir {chapter, pieces, stage, open}
	ch2Entered = false,
	lastScene = nil,
	lastSceneKey = nil,
	scenes = {},
	wpTargets = {},       -- name -> Vector3
	currentWpName = nil,
	currentWpTarget = nil,
	crystalCount = 0,
	crystalTotal = 12,
	ch1Pieces = 0,
	ch2Ended = false,
	ch3Gift = false,
	hudStep = nil,         -- dari event Hud({step=...}); 105 = Chapter 3 tamat
	hudData = nil,
	ch3 = nil,             -- state Chapter 3 {phase = "boss"|"santa"}
	done = false,
}
_G.ChristmasAuto = Q

local function log(msg)
	local line = string.format("%.1f %s", os.clock() - Q.startedAt, tostring(msg))
	Q.log[#Q.log + 1] = line
	if #Q.log > 400 then
		table.remove(Q.log, 1)
	end
	print("[Quest] " .. line)
end

local function shortInfo(kind, data)
	if type(data) == "table" then
		local parts = {}
		for k, v in pairs(data) do
			if type(v) ~= "table" and k ~= "exit" and k ~= "detail" and k ~= "route" and k ~= "texts" and k ~= "voices" then
				parts[#parts + 1] = tostring(k) .. "=" .. tostring(v)
			end
		end
		return tostring(kind) .. "{" .. table.concat(parts, ",") .. "}"
	elseif data ~= nil then
		return tostring(kind) .. ":" .. tostring(data):sub(1, 160)
	end
	return tostring(kind)
end

local function cooldownLeft()
	local left = Q.cooldownUntil - os.clock()
	if left > 0 then
		return left
	end
	return 0
end

local function waitCooldown(extra)
	local left = cooldownLeft()
	if left > 0 then
		local total = left + (extra or 0)
		log(string.format("menunggu anti-cheat cooldown %.0fs (diam di tempat)", total))
		local untilT = os.clock() + total
		while os.clock() < untilT do
			local remain = untilT - os.clock()
			if remain <= 0 then
				break
			end
			task.wait(math.min(0.5, math.max(0.05, remain)))
		end
	end
end

local function noteCooldown(msg)
	if type(msg) ~= "string" then
		return nil
	end
	local secs = msg:match("Coba lagi%s+(%d+)%s+detik")
	if secs then
		local n = tonumber(secs) or 0
		local newUntil = os.clock() + n + 1.5
		if newUntil > Q.cooldownUntil then
			Q.cooldownUntil = newUntil
		end
		log("anti-cheat cooldown " .. tostring(n) .. "s")
		return n
	end
	return nil
end

-- Listener global: mencatat cooldown, state Chapter 2, scene, waypoint, dan progress kristal.
local globalCqConn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
	if kind == "Toast" and type(data) == "string" then
		Q.lastToast = data
		noteCooldown(data)
		local n = data:match("Kristal es%s+(%d+)/(%d+)")
		if n then
			Q.crystalCount = tonumber(n)
		end
	elseif kind == "Ch2" and type(data) == "table" then
		local prev = Q.ch2
		Q.ch2 = data
		if type(data.chapter) == "number" and data.chapter >= 1 then
			Q.ch1Pieces = math.max(Q.ch1Pieces, tonumber(data.pieces) or 0)
		end
		if (not prev) or prev.stage ~= data.stage or prev.pieces ~= data.pieces or prev.chapter ~= data.chapter then
			log("Ch2 chapter=" .. tostring(data.chapter) .. " stage=" .. tostring(data.stage) .. " pieces=" .. tostring(data.pieces) .. " open=" .. tostring(data.open))
		end
	elseif kind == "Enter" then
		Q.ch2Entered = true
		log("Enter " .. shortInfo(kind, data))
	elseif kind == "Scene" and type(data) == "table" then
		Q.lastScene = data
		Q.lastSceneKey = tostring(data.key)
		if data.key then
			Q.scenes[data.key] = true
		end
		if data.key == "ch1_end" then
			Q.ch1Ended = true
		elseif data.key == "ch2_end" then
			Q.ch2Ended = true
		elseif data.key == "ch3_gift" then
			Q.ch3Gift = true
		end
		if data.key == "crystal_done" then
			Q.crystalDone = true
		end
		log("Scene " .. shortInfo(kind, data))
	elseif kind == "Waypoint" then
		if type(data) == "table" and typeof(data.target) == "Vector3" then
			Q.wpTargets[data.name or "?"] = data.target
			Q.currentWpName = data.name
			Q.currentWpTarget = data.target
			log("Waypoint " .. tostring(data.name) .. " @ " .. string.format("%.0f,%.0f,%.0f", data.target.X, data.target.Y, data.target.Z))
		elseif data == nil then
			Q.currentWpName = nil
			Q.currentWpTarget = nil
		end
	elseif kind == "CrystalTaken" then
		log("CrystalTaken " .. tostring(data))
	elseif kind == "Ending" then
		Q.ending = data or true
		log("Ending " .. shortInfo(kind, data))
	elseif kind == "Leave" then
		log("Leave " .. shortInfo(kind, data))
	elseif kind == "Hud" and type(data) == "table" then
		Q.hudData = data
		Q.hudStep = tonumber(data.step) or Q.hudStep
		log("Hud " .. shortInfo(kind, data))
	elseif kind == "NextSite" or kind == "Travel" or kind == "Arrived" then
		log(shortInfo(kind, data))
	end
end)

-- ============================================================================
-- Helper umum: karakter, HUD, teleport, dialog, cutscene
-- ============================================================================
local function getRoot()
	local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	return char:WaitForChild("HumanoidRootPart")
end

local function getHum()
	local char = LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid") or nil
end

local function textOf(inst)
	return inst and inst.Text or ""
end

local function getHud()
	local cq = PlayerGui:FindFirstChild("ChristmasQuest")
	local corner = cq and cq:FindFirstChild("Corner")
	local obj = corner and corner:FindFirstChild("Objective")
	local wp = cq and cq:FindFirstChild("Waypoint")
	local place = wp and wp:FindFirstChild("Place", true)
	-- Teks waypoint bisa basi walau frame Waypoint sudah disembunyikan (mis. setelah
	-- Chapter 3 tamat: Visible=false tapi Place masih "Santa"), jadi cek Visible dulu.
	local wpVisible = wp ~= nil and wp.Visible == true
	local wpText = ""
	if wpVisible and place then
		wpText = place.Text or ""
	end
	return {
		chapter = textOf(obj and obj:FindFirstChild("Chapter")),
		title = textOf(obj and obj:FindFirstChild("Title")),
		detail = textOf(obj and obj:FindFirstChild("Detail")),
		task = textOf(obj and obj:FindFirstChild("Task")),
		progress = textOf(obj and obj:FindFirstChild("Progress")),
		wp = wpText,
		wpVisible = wpVisible,
		-- Teks Place apa adanya walau frame Waypoint tersembunyi (dipakai untuk lookup
		-- target waypoint saat pemain sudah berdiri di dekat NPC/waypoint).
		wpRaw = place and place.Text or "",
	}
end

local function flatDist(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function getSnowGroundPos(originPos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local char = LocalPlayer.Character
	params.FilterDescendantsInstances = char and { char } or {}
	local res = workspace:Raycast(originPos + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), params)
	if res and SnowballShared.isSnowResult(res) then
		return res.Position
	end
	return originPos - Vector3.new(0, 3, 0)
end

local function getWaypointTarget(name, fallback)
	if name ~= nil and getgc then
		local ok, gc = pcall(getgc, true)
		if ok and type(gc) == "table" then
			for _, v in ipairs(gc) do
				if type(v) == "table" and rawget(v, "name") == name and typeof(rawget(v, "target")) == "Vector3" then
					return rawget(v, "target")
				end
			end
		end
	end
	return fallback
end

-- ============================================================================
-- FIX: gerak tween (pengganti teleport instan) + helper prompt "Ambil"
-- ============================================================================
local TWEEN_SPEED = 300 -- stud/detik. Kalau masih kena toast kecepetan, turunkan.

-- Tween linear manual per frame: velocity dinolkan supaya gravitasi tidak menumpuk,
-- dan berhenti diam selama anti-cheat cooldown.
local function glide(getCF, setCF, goal)
	local start = getCF()
	if not start then
		return false
	end
	local budget = (goal.Position - start.Position).Magnitude / TWEEN_SPEED * 2 + 5
	local deadline = os.clock() + budget
	while os.clock() < deadline do
		if cooldownLeft() > 0 then
			waitCooldown()
			deadline = os.clock() + budget
		end
		local dt = RunService.Heartbeat:Wait()
		local cur = getCF()
		if not cur then
			return false
		end
		local delta = goal.Position - cur.Position
		local step = TWEEN_SPEED * math.min(dt, 0.1)
		if delta.Magnitude <= step then
			setCF(goal)
			return true
		end
		setCF(goal.Rotation + (cur.Position + delta.Unit * step))
	end
	log("Tween timeout")
	return false
end

local function glideChar(goal)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	return glide(function()
		return hrp.Parent and hrp.CFrame or nil
	end, function(cf)
		hrp.CFrame = cf
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end, goal)
end

local function glideCar(car, goal)
	local parts = {}
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then
			parts[#parts + 1] = d
		end
	end
	return glide(function()
		return car.Parent and car:GetPivot() or nil
	end, function(cf)
		car:PivotTo(cf)
		for _, p in ipairs(parts) do
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
		end
	end, goal)
end

-- Turun dari kursi dengan lompat (Sit=false saja tidak selalu melepas SeatWeld,
-- akibatnya gerakan berikutnya ikut menyeret mobil).
local function leaveSeat()
	local hum = getHum()
	if not hum or not (hum.Sit or hum.SeatPart) then
		return
	end
	local untilT = os.clock() + 2
	while (hum.Sit or hum.SeatPart) and os.clock() < untilT do
		hum.Sit = false
		hum.Jump = true
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		task.wait(0.2)
	end
	task.wait(0.5)
end

local function teleportTo(target)
	local root = getRoot()
	leaveSeat()
	local goal = nil
	if typeof(target) == "CFrame" then
		goal = target
	elseif typeof(target) == "Vector3" then
		goal = CFrame.new(target)
	elseif typeof(target) == "Instance" then
		if target:IsA("Model") then
			goal = target:GetPivot() * CFrame.new(0, 0, -4)
		elseif target:IsA("BasePart") then
			goal = target.CFrame * CFrame.new(0, 0, -4)
		end
	end
	if goal and root then
		glideChar(goal)
	end
	task.wait(0.25)
end

-- Jalan asli beberapa stud lalu balik: prompt Ambil baru bisa dipakai setelah
-- karakter bergerak.
local function nudge()
	local hum = getHum()
	local root = getRoot()
	if not hum or not root then
		return
	end
	local home = root.Position
	hum:MoveTo(home + root.CFrame.RightVector * 4)
	task.wait(0.35)
	hum:MoveTo(home)
	task.wait(0.45)
end

local worldPrompts = {}
local function trackPrompt(d)
	if d:IsA("ProximityPrompt") then
		worldPrompts[d] = true
	end
end
for _, d in ipairs(workspace:GetDescendants()) do
	trackPrompt(d)
end
Q.promptConn = workspace.DescendantAdded:Connect(trackPrompt)

local function findAmbilPrompt(pos, radius)
	local best, bestDist, bestPos = nil, radius, nil
	for prompt in pairs(worldPrompts) do
		local holder = prompt.Parent
		if not holder then
			worldPrompts[prompt] = nil
		elseif prompt.Enabled and prompt.ActionText:lower():find("ambil", 1, true) then
			local at = nil
			if holder:IsA("Attachment") then
				at = holder.WorldPosition
			elseif holder:IsA("BasePart") then
				at = holder.Position
			elseif holder:IsA("Model") then
				at = holder:GetPivot().Position
			end
			local dist = at and (at - pos).Magnitude
			if dist and dist <= bestDist then
				best, bestDist, bestPos = prompt, dist, at
			end
		end
	end
	return best, bestPos
end

-- Tekan prompt seperti pemain (tahan sesuai HoldDuration); fireproximityprompt cadangan.
local function pressPrompt(prompt)
	local ok = pcall(function()
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.15)
		prompt:InputHoldEnd()
	end)
	task.wait(0.5)
	if (not ok or (prompt.Parent and prompt.Enabled)) and cooldownLeft() <= 0 and fireproximityprompt then
		pcall(fireproximityprompt, prompt)
	end
end

local function waitFor(pred, timeout, interval)
	local deadline = os.clock() + (timeout or 10)
	while os.clock() < deadline do
		local ok, res = pcall(pred)
		if ok and res then
			return true
		end
		task.wait(interval or 0.1)
	end
	local ok, res = pcall(pred)
	return ok and res and true or false
end

local function clickAdvance()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
	task.wait(0.05)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
end

local function clickButton(btn)
	if not btn then
		return
	end
	if firesignal then
		pcall(firesignal, btn.Activated)
		pcall(firesignal, btn.MouseButton1Click)
	end
end

-- ContinuePrompt ("Lanjut ke chapter berikutnya?" / "Mau lanjut?") muncul di
-- PlayerGui.ChristmasContinue.Screen (Content/Buttons/Yes|No). Klik Yes supaya
-- travel ke situs berikutnya jalan (dipakai saat resume / pindah chapter).
local function acceptContinuePrompt()
	local cc = PlayerGui:FindFirstChild("ChristmasContinue")
	local screen = cc and cc:FindFirstChild("Screen")
	if not (screen and screen.Visible) then
		return false
	end
	local content = screen:FindFirstChild("Content", true)
	local question = content and content:FindFirstChild("Question", true)
	if question and tostring(question.Text):lower():find("keluar") then
		return false
	end
	local buttons = content and content:FindFirstChild("Buttons", true)
	local yes = buttons and buttons:FindFirstChild("Yes")
	if yes and yes.Visible then
		clickButton(yes)
		return true
	end
	return false
end

local function isDialogOpen()
	if LocalPlayer:GetAttribute("NpcDialogOpen") then
		return true
	end
	local gui = PlayerGui:FindFirstChild("NpcDialog")
	local txt = gui and gui:FindFirstChild("Text")
	return txt ~= nil and txt.Visible
end

-- Menyelesaikan dialog. choiceAction dikirim eksplisit lewat NpcDialog Finish(id).
-- Kalau anti-cheat cooldown aktif di tengah dialog: berhenti menekan (return false).
local function finishDialog(choiceAction, maxSteps, stepWait)
	local waitStart = os.clock()
	while not isDialogOpen() and os.clock() - waitStart < 4 do
		task.wait(0.1)
	end

	local gui = PlayerGui:FindFirstChild("NpcDialog")
	local choices = gui and gui:FindFirstChild("Choices")
	local choice1 = choices and choices:FindFirstChild("Choice1")
	local sentChoice = false

	for _ = 1, (maxSteps or 30) do
		if cooldownLeft() > 0 then
			return false
		end
		if not isDialogOpen() then
			task.wait(0.5)
			if not isDialogOpen() then
				break
			end
		end
		if choices and choices.Visible and choice1 and choice1.Visible then
			clickButton(choice1)
			if choiceAction and not sentChoice then
				sentChoice = true
				NpcDialogRemote:FireServer("Finish", choiceAction)
			end
		else
			clickAdvance()
		end
		task.wait(stepWait or 0.4)
	end
	return cooldownLeft() <= 0
end

local function findSkipButton()
	local scene = PlayerGui:FindFirstChild("Chapter2Scene")
	if not scene then
		return nil
	end
	for _, d in ipairs(scene:GetDescendants()) do
		if d:IsA("TextButton") and d.Visible and d.Name:lower():find("skip") then
			return d
		end
	end
	if scene:FindFirstChild("Skip") and scene.Skip.Visible then
		return scene.Skip
	end
	return nil
end

local function clickSkipIfVisible()
	local b = findSkipButton()
	if b then
		clickButton(b)
		return true
	end
	return false
end

local function skipCutscene(timeout)
	local deadline = os.clock() + (timeout or 10)
	while os.clock() < deadline do
		if clickSkipIfVisible() then
			task.wait(0.3)
			return true
		end
		task.wait(0.15)
	end
	return false
end

-- ============================================================================
-- Helper NPC / prompt
-- ============================================================================
local function getChapter2Folder()
	local ev = workspace:FindFirstChild("Event")
	local xmas = ev and ev:FindFirstChild("Christmas")
	return xmas and xmas:FindFirstChild("Chapter2") or nil, xmas
end

local function findPromptInNpc(npc)
	if not npc then
		return nil
	end
	local head = npc:FindFirstChild("Head")
	local p = head and head:FindFirstChild("DialogPrompt")
	if p and p:IsA("ProximityPrompt") then
		return p
	end
	for _, d in ipairs(npc:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled then
			return d
		end
	end
	return nil
end

-- Cari NPC di Event.Christmas (termasuk di dalam folder Chapter2) secara rekursif.
local function findChristmasNpc(name)
	local ev = workspace:FindFirstChild("Event")
	local xmas = ev and ev:FindFirstChild("Christmas")
	if not xmas then
		return nil, nil
	end
	local npc = xmas:FindFirstChild(name, true)
	if not npc then
		local ch2 = xmas:FindFirstChild("Chapter2")
		npc = ch2 and ch2:FindFirstChild(name, true)
	end
	return npc, findPromptInNpc(npc)
end

local function waitForChristmasNpc(name, timeout)
	local deadline = os.clock() + (timeout or 15)
	while os.clock() < deadline do
		local npc, prompt = findChristmasNpc(name)
		if npc and prompt and prompt.Enabled then
			return npc, prompt
		end
		task.wait(0.2)
	end
	return nil, nil
end

-- Bicara ke NPC lalu selesaikan dialog. Anti-cheat cooldown ditangani global:
-- tunggu cooldown di tempat, lalu ulangi prompt yang sama.
local function promptAndFinishNpc(npcName, targetPos, choiceAction, maxDialogSteps)
	for attempt = 1, 6 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		if targetPos then
			teleportTo(targetPos)
		end
		local npc, prompt = waitForChristmasNpc(npcName, 15)
		if not npc or not prompt then
			log("NPC/prompt " .. tostring(npcName) .. " tidak ditemukan")
			break
		end
		if not targetPos then
			teleportTo(npc)
		end
		fireproximityprompt(prompt)

		local dialogStarted = false
		local checkEnd = os.clock() + 2.5
		while os.clock() < checkEnd do
			if isDialogOpen() then
				dialogStarted = true
				break
			end
			if cooldownLeft() > 0 then
				break
			end
			task.wait(0.1)
		end

		if dialogStarted then
			finishDialog(choiceAction, maxDialogSteps)
			task.wait(1.0)
		end

		if cooldownLeft() > 0 then
			log("cooldown setelah prompt " .. tostring(npcName) .. ", tunggu lalu ulang di tempat")
			waitCooldown()
		else
			if dialogStarted then
				return true
			end
			task.wait(1.0)
		end
	end
	return false
end

-- ============================================================================
-- CHAPTER 1 - Step 4: Snowball Traffic 20/20 + KeyTake (pecahan 1/3)
-- ============================================================================
-- Ambil kunci di drop: hanya FireServer("KeyTake") saat cooldown sudah habis.
-- Selama cooldown tetap diam di tempat drop, lalu retry KeyTake di tempat yang sama.
-- (KeyTake berulang saat cooldown dulu memperpanjang lock anti-cheat.)
local function takeKeyAtDrop(dropPos, isDone, timeout)
	local deadline = os.clock() + (timeout or 30)
	while os.clock() < deadline and not isDone() do
		local left = cooldownLeft()
		if left > 0 then
			task.wait(math.min(1.0, left))
		else
			-- FIX: turun dari mobil dulu, walau sudah dekat titik drop
			leaveSeat()
			local root = getRoot()
			local radius = dropPos and 30 or 150
			local _, promptPos = findAmbilPrompt(dropPos or root.Position, radius)
			local goalPos = promptPos or dropPos
			if goalPos and flatDist(root.Position, goalPos) > 3 then
				teleportTo(goalPos + Vector3.new(0, 3, 0))
				task.wait(0.4)
			end
			if cooldownLeft() <= 0 and not isDone() then
				-- FIX: gerak dulu, lalu tekan prompt Ambil; remote hanya cadangan
				nudge()
				local prompt = findAmbilPrompt(getRoot().Position, 14)
				if prompt then
					pressPrompt(prompt)
				else
					ChristmasQuestRemote:FireServer("KeyTake")
				end
				task.wait(0.9)
			end
		end
	end
	return isDone()
end

local function runSnowballTrafficQuest()
	log("Snowball Traffic mulai")
	local roadside = getWaypointTarget("Pinggir jalan", TRAFFIC_ROADSIDE)
	if cooldownLeft() > 0 then
		waitCooldown()
	end
	teleportTo(roadside + Vector3.new(0, 3, 0))

	local markedIds = {}
	local doneIds = {}
	local lastThrownAt = {}
	local prevPos = {}
	local carVel = {}
	local points, total = 0, 20
	local keyDropPos = nil
	local piece1Done = false
	local sawDropToast = false

	-- Resume: baca progress Poin n/20 dari HUD
	local hud0 = getHud()
	local p0, t0 = hud0.progress:match("Poin%s+(%d+)%s*/%s*(%d+)")
	if p0 and t0 then
		points = tonumber(p0) or 0
		total = tonumber(t0) or 20
	end
	if hud0.title:find("1/3") or hud0.title:find("2/3") or hud0.title:find("3/3") then
		log("Traffic sudah lewat (title=" .. hud0.title .. ")")
		return true
	end

	local conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "TrafficCar" and type(data) == "table" then
			if data.id ~= nil then
				local id = tostring(data.id)
				if data.marked and not data.hit then
					markedIds[id] = true
				else
					markedIds[id] = nil
					doneIds[id] = true
				end
			end
		elseif kind == "TrafficScore" and type(data) == "table" then
			if type(data.points) == "number" then
				points = data.points
			end
			if type(data.total) == "number" then
				total = data.total
			end
			if data.scored and data.car ~= nil then
				markedIds[tostring(data.car)] = nil
				doneIds[tostring(data.car)] = true
			elseif data.already and data.car ~= nil then
				doneIds[tostring(data.car)] = true
			end
		elseif kind == "TrafficStop" then
			points = total
		elseif kind == "KeyDrop" and type(data) == "table" and typeof(data.at) == "Vector3" then
			if tonumber(data.piece) == 1 or data.piece == nil then
				keyDropPos = data.at
				log("KeyDrop piece1 @ " .. string.format("%.0f,%.0f,%.0f", data.at.X, data.at.Y, data.at.Z))
			end
		elseif kind == "KeyGone" then
			sawDropToast = true
		elseif kind == "Scene" and type(data) == "table" then
			if (tonumber(data.pieces) or 0) >= 1 then
				piece1Done = true
			end
		elseif kind == "Ch2" and type(data) == "table" and (tonumber(data.pieces) or 0) >= 1 then
			piece1Done = true
		elseif kind == "Hud" and type(data) == "table" then
			local title = tostring(data.title or "")
			if title:find("1/3") or title:find("2/3") or title:find("3/3") then
				piece1Done = true
			end
			local p, t = tostring(data.progress or ""):match("Poin%s+(%d+)%s*/%s*(%d+)")
			if p and t then
				points = tonumber(p) or points
				total = tonumber(t) or total
			end
		end
	end)

	local function getSnowballs()
		-- Jumlah Tool Snowball aktif (atribut Snowballs bisa basi tanpa Tool).
		return snowballToolCount()
	end

	local function isCarMarked(carModel)
		local id = carModel.Name:match("^XmasCar_(.+)$")
		if id then
			if doneIds[id] then
				return false
			end
			if markedIds[id] then
				return true
			end
		end
		return carModel:FindFirstChildWhichIsA("BillboardGui", true) ~= nil
			or carModel:FindFirstChildWhichIsA("Highlight", true) ~= nil
	end

	local function updateVelocities(dt)
		local traffic = workspace:FindFirstChild("ChristmasTraffic")
		if not traffic or dt <= 0.001 then
			return
		end
		for _, car in ipairs(traffic:GetChildren()) do
			if car:IsA("Model") then
				local p = car:GetPivot().Position
				local old = prevPos[car]
				if old then
					local instVel = (p - old) / dt
					carVel[car] = carVel[car] and carVel[car]:Lerp(instVel, 0.5) or instVel
				end
				prevPos[car] = p
			end
		end
	end

	local function findClosestMarkedCar()
		local traffic = workspace:FindFirstChild("ChristmasTraffic")
		if not traffic then
			return nil, nil
		end
		local root = getRoot()
		local bestCar, bestDist = nil, 55
		local now = os.clock()
		for _, car in ipairs(traffic:GetChildren()) do
			if car:IsA("Model") and isCarMarked(car) then
				if now - (lastThrownAt[car.Name] or 0) >= 1.5 then
					local dist = (car:GetPivot().Position - root.Position).Magnitude
					if dist < bestDist then
						bestDist = dist
						bestCar = car
					end
				end
			end
		end
		return bestCar, bestDist
	end

	local lastPickup = 0
	local lastThrow = 0
	local lastTick = os.clock()
	local deadline = os.clock() + 600

	while points < total and not piece1Done and os.clock() < deadline do
		if cooldownLeft() > 0 then
			-- diam di tempat sampai cooldown habis, jangan lempar/apaper lagi
			task.wait(math.min(0.3, cooldownLeft()))
			lastTick = os.clock()
		else
			local now = os.clock()
			updateVelocities(now - lastTick)
			lastTick = now

			if getSnowballs() < 2 and now - lastPickup >= 1.05 then
				local snowPos = getSnowGroundPos(getRoot().Position) or TRAFFIC_ROADSIDE
				PickupRequest:FireServer(snowPos)
				lastPickup = now
				task.wait(0.1)
			end

			local targetCar, dist = findClosestMarkedCar()
			if targetCar and targetCar.Parent and getSnowballs() > 0 and now - lastThrow >= 0.65 then
				local pos = targetCar:GetPivot().Position
				local vel = carVel[targetCar] or Vector3.zero
				local travelTime = dist / 165
				local gravityDrop = 0.5 * 50 * travelTime * travelTime
				local aimPos = pos + vel * travelTime + Vector3.new(0, 1.0 + gravityDrop, 0)
				ThrowRequest:FireServer(aimPos, 1)
				lastThrownAt[targetCar.Name] = now
				lastThrow = now
			end
			task.wait(0.05)
		end
	end

	if not piece1Done then
		local dropWait = os.clock() + 6
		while not keyDropPos and not piece1Done and os.clock() < dropWait do
			task.wait(0.1)
		end
		-- Resume saat Poin sudah 20/20 tapi kunci belum diambil: event KeyDrop sudah lewat,
		-- jadi pakai waypoint HUD (menunjuk ke kunci) atau pinggir jalan sebagai posisi drop.
		if not keyDropPos and points >= total and Q.currentWpTarget then
			keyDropPos = Q.currentWpTarget
			log("Traffic resume 20/20: pakai waypoint " .. tostring(Q.currentWpName) .. " sebagai drop")
		end
		if keyDropPos or sawDropToast or points >= total then
			log("Traffic selesai " .. tostring(points) .. "/" .. tostring(total) .. ", ambil kunci di drop")
			if not keyDropPos then
				keyDropPos = roadside
			end
			piece1Done = takeKeyAtDrop(keyDropPos, function() return piece1Done end, 45)
		end
	end

	conn:Disconnect()
	log("Snowball Traffic selesai piece1=" .. tostring(piece1Done))
	return piece1Done
end

-- ============================================================================
-- CHAPTER 1 - Step 5: Snowman build + Affinity 100% (pecahan 2/3)
-- ============================================================================
local function findOwnSnowmanModel()
	local ce = workspace:FindFirstChild("CDID_ChristmasEvent")
	local containers = { ce and ce:FindFirstChild("Snowmen"), workspace:FindFirstChild("Snowmen"), workspace }
	for _, parent in ipairs(containers) do
		if parent then
			local byId = parent:FindFirstChild("Snowman_" .. tostring(LocalPlayer.UserId))
			if byId and byId:IsA("Model") then
				return byId
			end
			for _, obj in ipairs(parent:GetChildren()) do
				if obj:IsA("Model") and obj.Name:find("Snowman") then
					local owner = obj:GetAttribute("Owner") or obj:GetAttribute("UserId")
					if owner == LocalPlayer.UserId or owner == LocalPlayer.Name or obj.Name:find(LocalPlayer.Name) then
						return obj
					end
				end
			end
		end
	end
	return nil
end

-- Fase build: ambil ranting (SnowmanTwigs < 2), rolling (StartRoll -> SnowmanRollProgress),
-- PlaceBase / Stack, lalu Decorate sampai atribut SnowmanQuest == "built".
-- Roll: teleport hop radius 14 di sekitar lapangan; kalau progress macet > 4s,
-- fallback jalan kaki (Hum:MoveTo) ~3s.
local function runSnowmanBuild(snowFieldPos)
	if LocalPlayer:GetAttribute("SnowmanQuest") == "built" then
		return true
	end
	local step = LocalPlayer:GetAttribute("SnowmanStep")
	if step == nil or step == "Done" then
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		SnowmanAction:FireServer("Start")
		task.wait(0.5)
	end

	local deadline = os.clock() + 300
	local rollAngle = 0
	local lastRollProg = nil
	local lastRollChangeAt = os.clock()
	local lastRollTpAt = 0
	local lastTwigAt = 0
	local walkUntil = 0
	local lastDecorateAt = 0

	while LocalPlayer:GetAttribute("SnowmanQuest") ~= "built" and os.clock() < deadline do
		step = LocalPlayer:GetAttribute("SnowmanStep")
		if cooldownLeft() > 0 then
			task.wait(math.min(0.4, cooldownLeft()))
			lastRollChangeAt = os.clock()
			lastRollProg = LocalPlayer:GetAttribute("SnowmanRollProgress")
		else
			local now = os.clock()

			-- 1) ranting
			if (LocalPlayer:GetAttribute("SnowmanTwigs") or 0) < 2 and now - lastTwigAt >= 0.5 then
				local ce = workspace:FindFirstChild("CDID_ChristmasEvent")
				local twigsFolder = ce and ce:FindFirstChild("SnowmanTwigs") or workspace:FindFirstChild("SnowmanTwigs")
				if twigsFolder then
					local bestPrompt, bestPart, bestDist = nil, nil, math.huge
					for _, d in ipairs(twigsFolder:GetDescendants()) do
						if d:IsA("ProximityPrompt") and d.Enabled then
							local part = d.Parent
							if part and part:IsA("BasePart") then
								local dist = (part.Position - snowFieldPos).Magnitude
								if dist < bestDist then
									bestDist = dist
									bestPrompt = d
									bestPart = part
								end
							end
						end
					end
					if bestPrompt and bestPart then
						teleportTo(bestPart.Position + Vector3.new(0, 2, 0))
						task.wait(0.2)
						fireproximityprompt(bestPrompt)
						lastTwigAt = now
						task.wait(0.35)
					end
				end
			end

			-- 2) rolling / stacking
			if step == "RollBottom" or step == "RollMiddle" or step == "RollHead" then
				local rollProg = LocalPlayer:GetAttribute("SnowmanRollProgress")
				if rollProg == nil then
					SnowmanAction:FireServer("StartRoll")
					task.wait(0.4)
				elseif rollProg >= 1 then
					if step == "RollBottom" then
						SnowmanAction:FireServer("PlaceBase")
					else
						local sm = findOwnSnowmanModel()
						if sm then
							teleportTo(sm:GetPivot().Position + Vector3.new(3, 1, 0))
						else
							teleportTo(snowFieldPos + Vector3.new(0, 3, 0))
						end
						SnowmanAction:FireServer("Stack")
					end
					task.wait(0.5)
					lastRollProg = nil
					lastRollChangeAt = os.clock()
				else
					if lastRollProg ~= rollProg then
						lastRollProg = rollProg
						lastRollChangeAt = now
					end
					if now - lastRollChangeAt > 4.0 then
						-- progress macet: fallback jalan kaki sekitar 3 detik
						walkUntil = now + 3.0
						lastRollChangeAt = now
						log("Snowman roll macet, fallback jalan kaki 3s")
					end
					if now < walkUntil then
						rollAngle = rollAngle + 0.8
						local hum = getHum()
						if hum then
							hum:MoveTo(snowFieldPos + Vector3.new(math.cos(rollAngle) * 14, 0, math.sin(rollAngle) * 14))
						end
						task.wait(0.35)
					elseif now - lastRollTpAt >= 0.45 then
						rollAngle = rollAngle + 0.9
						local hum = getHum()
						if hum then
							hum:MoveTo(snowFieldPos)
						end
						local pos = snowFieldPos + Vector3.new(math.cos(rollAngle) * 14, 0, math.sin(rollAngle) * 14)
						teleportTo(pos + Vector3.new(0, 2.5, 0))
						lastRollTpAt = os.clock()
						task.wait(0.15)
					else
						task.wait(0.1)
					end
				end
			elseif step and step ~= "Done" then
				-- 3) decorate / tahap lain
				if now - lastDecorateAt >= 0.45 then
					local sm = findOwnSnowmanModel()
					if sm then
						local d = flatDist(getRoot().Position, sm:GetPivot().Position)
						if d > 10 then
							teleportTo(sm:GetPivot().Position + Vector3.new(3, 1, 0))
						end
					end
					SnowmanAction:FireServer("Decorate")
					lastDecorateAt = now
				end
				task.wait(0.2)
			else
				task.wait(0.3)
			end
		end
	end

	local ok = LocalPlayer:GetAttribute("SnowmanQuest") == "built"
	log("Snowman build selesai ok=" .. tostring(ok) .. " step=" .. tostring(LocalPlayer:GetAttribute("SnowmanStep")))
	return ok
end

-- Fase affinity: ikuti FriendWish.
--   pat   -> teleport dekat snowman lalu SnowmanAction PetPat(sm)
--   fight -> pickup snowball tiap 1.05s, throw ke sm.Head tiap 0.75s
--   hide  -> tunggu FriendNote "giggle" (index 1-based ke spots) -> tp ke spots[index] -> FriendCheck(index)
--   race  -> tunggu FriendNote "go" -> tp ke finish
--   lain  -> teleport dekat snowman lalu PetPlay(sm)
-- Selesai saat Scene ch1_friend pieces>=2 / HUD title 2/3 (tanpa KeyTake).
local function runSnowmanAffinity(snowFieldPos)
	local S = {
		running = true,
		started = os.clock(),
		wish = nil,
		hideIndex = nil,
		hideSpots = {},
		raceGo = false,
		raceFinish = nil,
		aff = nil,
		piece2 = false,
		dropPos = nil,
		title = nil,
		task = nil,
		progress = nil,
	}
	local ce = workspace:FindFirstChild("CDID_ChristmasEvent")
	local snowmen = ce and ce:FindFirstChild("Snowmen")

	local function findSnowman()
		if not snowmen then
			return nil
		end
		return snowmen:FindFirstChild("Snowman_" .. tostring(LocalPlayer.UserId)) or snowmen:FindFirstChildWhichIsA("Model")
	end

	local conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		local now = os.clock()
		if kind == "FriendWish" and type(data) == "table" then
			S.wish = { kind = tostring(data.kind), at = now, seconds = tonumber(data.seconds) or 60, data = data }
			S.hideIndex = nil
			S.hideSpots = {}
			if type(data.spots) == "table" then
				S.hideSpots = data.spots
			end
			S.raceGo = false
			S.raceFinish = typeof(data.finish) == "Vector3" and data.finish or nil
			log("FriendWish " .. S.wish.kind .. " sec=" .. tostring(data.seconds) .. ((typeof(data.finish) == "Vector3") and (" finish=" .. tostring(data.finish)) or ""))
		elseif kind == "FriendNote" and type(data) == "table" then
			local note = tostring(data.note)
			if note == "giggle" and S.wish and S.wish.kind == "hide" then
				S.hideIndex = data.index
				log("FriendNote giggle index=" .. tostring(data.index))
			elseif note == "go" then
				S.raceGo = true
				log("FriendNote go")
			end
		elseif kind == "FriendEnd" and type(data) == "table" then
			if S.wish and S.wish.kind == tostring(data.kind) then
				S.wish = nil
			end
			S.hideIndex = nil
			S.hideSpots = {}
			S.raceGo = false
			S.raceFinish = nil
			log("FriendEnd " .. tostring(data.kind) .. " result=" .. tostring(data.result))
		elseif kind == "FriendGain" and type(data) == "table" then
			S.aff = data.affinity
			log("FriendGain " .. tostring(data.change) .. " affinity=" .. tostring(data.affinity))
		elseif kind == "FriendStop" then
			log("FriendStop")
		elseif kind == "KeyDrop" and type(data) == "table" and tonumber(data.piece) == 2 and typeof(data.at) == "Vector3" then
			S.dropPos = data.at
			log("KeyDrop piece2")
		elseif kind == "Scene" and type(data) == "table" then
			if data.key == "ch1_friend" and (tonumber(data.pieces) or 0) >= 2 then
				S.piece2 = true
			end
		elseif kind == "Ch2" and type(data) == "table" then
			if (tonumber(data.pieces) or 0) >= 2 then
				S.piece2 = true
			end
		elseif kind == "Hud" and type(data) == "table" then
			S.title = data.title
			S.task = data.task
			S.progress = data.progress
			if type(data.title) == "string" and ((data.title:find("2/3")) or data.title:find("3/3") or data.title:find("gerbang")) then
				S.piece2 = true
			end
		end
	end)

	local function findPilePos(idx)
		if not idx then
			return nil
		end
		local sp = S.hideSpots and S.hideSpots[idx]
		if typeof(sp) == "Vector3" then
			return sp
		end
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("Model") and d.Name == "SnowPile_" .. tostring(idx) then
				return d:GetPivot().Position
			end
		end
		return nil
	end

	local lastAction, lastPickup, lastThrow, lastCheck, lastKeyTake, lastTp = 0, 0, 0, 0, 0, 0
	local syncedAttr = nil
	local deadline = os.clock() + 900

	while not S.piece2 and os.clock() < deadline do
		local now = os.clock()
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local sm = findSnowman()

		-- sinkronisasi wish dari atribut snowman (kalau script mulai di tengah wish)
		if sm then
			local a = sm:GetAttribute("FriendWish")
			if a == nil or a == "" then
				syncedAttr = nil
			elseif a ~= syncedAttr then
				syncedAttr = a
				if not S.wish then
					S.wish = { kind = tostring(a), at = now, seconds = 60, data = {}, fromAttr = true }
					log("attr wish sync " .. tostring(a))
				end
			end
		end

		local wish = S.wish
		if wish and (now - wish.at > (wish.seconds or 60) + 3) then
			log("wish stale clear " .. tostring(wish.kind))
			S.wish = nil
			wish = nil
		end

		if hrp and sm and char and cooldownLeft() <= 0 then
			local smPos = sm:GetPivot().Position
			local dist = flatDist(hrp.Position, smPos)

			if wish then
				if wish.kind == "pat" then
					if now - lastAction >= 0.9 then
						if dist > 10 then
							glideChar(CFrame.new(smPos + Vector3.new(2, 3, 0)))
						else
							SnowmanAction:FireServer("PetPat", sm)
						end
						lastAction = now
					end
				elseif wish.kind == "fight" then
					-- Cek Tool Snowball (atribut Snowballs bisa basi tanpa Tool).
					local tools = snowballToolCount()
					if tools < 2 and now - lastPickup >= 1.05 then
						PickupRequest:FireServer(getSnowGroundPos(hrp.Position))
						lastPickup = now
					elseif tools > 0 and now - lastThrow >= 0.75 then
						local head = sm:FindFirstChild("Head")
						local target = head and head.Position or (smPos + Vector3.new(0, 2.5, 0))
						ThrowRequest:FireServer(target, 1)
						lastThrow = now
					end
				elseif wish.kind == "hide" then
					if S.hideIndex then
						local pilePos = findPilePos(S.hideIndex)
						if pilePos then
							local pd = flatDist(hrp.Position, pilePos)
							if pd > 6 and now - lastTp >= 0.35 then
								if hum then
									hum.Sit = false
								end
								glideChar(CFrame.new(pilePos + Vector3.new(0, 3.5, 0)))
								lastCheck = os.clock() + 0.25
								lastTp = os.clock()
							elseif pd <= 6 and now - lastCheck >= 0.7 then
								ChristmasQuestRemote:FireServer("FriendCheck", S.hideIndex)
								lastCheck = now
							end
						end
					end
				elseif wish.kind == "race" then
					if S.raceGo and S.raceFinish and now - lastAction >= 0.25 then
						glideChar(CFrame.new(S.raceFinish + Vector3.new(0, 3, 0)))
						lastAction = now
					end
				elseif wish.kind == "dance" then
					if now - lastAction >= 1.0 then
						SnowmanAction:FireServer("PetPlay", sm)
						lastAction = now
					end
				else
					-- play / jenis lain: dekatkan diri lalu PetPlay
					if now - lastAction >= 1.0 then
						if dist > 8 then
							glideChar(CFrame.new(smPos + Vector3.new(2, 3, 0)))
						else
							SnowmanAction:FireServer("PetPlay", sm)
						end
						lastAction = now
					end
				end
			elseif not (S.dropPos and not S.piece2) then
				if dist > 25 and now - lastTp >= 1.0 then
					glideChar(CFrame.new(smPos + Vector3.new(3, 2, 0)))
					lastTp = now
				end
			end
		end

		-- KeyDrop piece2 (kalau ada): tunggu cooldown, tp ke drop hanya setelah cooldown habis, lalu KeyTake
		if S.dropPos and not S.piece2 then
			if cooldownLeft() > 0 then
				task.wait(math.min(0.2, cooldownLeft()))
			elseif hrp then
				if hum and hum.Sit then
					hum.Sit = false
				end
				local dp = S.dropPos
				local d2 = flatDist(hrp.Position, dp)
				if d2 > 3 then
					if now - lastTp >= 0.5 then
						glideChar(CFrame.new(dp + Vector3.new(0, 3, 0)))
						lastTp = os.clock()
						lastKeyTake = os.clock() + 0.4
						log("tp ke keydrop piece2")
					end
				elseif now - lastKeyTake >= 1.2 then
					ChristmasQuestRemote:FireServer("KeyTake")
					lastKeyTake = now
					log("KeyTake piece2 dikirim")
				end
			end
		end

		task.wait(0.08)
	end

	conn:Disconnect()
	S.running = false
	log("Snowman affinity selesai piece2=" .. tostring(S.piece2))
	return S.piece2
end

local function runSnowmanQuest()
	local hud0 = getHud()
	if hud0.title:find("2/3") or hud0.title:find("3/3") or hud0.title:find("gerbang") then
		log("Snowman sudah selesai (title=" .. hud0.title .. ")")
		return true
	end
	local snowFieldPos = getWaypointTarget("Lapangan salju", Q.wpTargets["Lapangan salju"] or SNOW_FIELD_FALLBACK)
	if cooldownLeft() > 0 then
		waitCooldown()
	end
	teleportTo(snowFieldPos + Vector3.new(0, 3, 0))

	local built = LocalPlayer:GetAttribute("SnowmanQuest") == "built"
	if not built then
		log("Snowman build mulai @ " .. string.format("%.0f,%.0f,%.0f", snowFieldPos.X, snowFieldPos.Y, snowFieldPos.Z))
		built = runSnowmanBuild(snowFieldPos)
	else
		log("Snowman sudah built, lanjut affinity")
	end
	if not built then
		log("Snowman build gagal/timeout")
		return false
	end
	log("Snowman affinity mulai")
	return runSnowmanAffinity(snowFieldPos)
end

-- ============================================================================
-- Helper mobil sendiri (spawn lewat Spawner UI + duduk di DriveSeat)
-- ============================================================================
local function findOwnCar()
	local vehicles = workspace:FindFirstChild("Vehicles")
	if not vehicles then
		return nil
	end
	local exact = vehicles:FindFirstChild(LocalPlayer.Name .. "sCar")
	if exact then
		return exact
	end
	for _, v in ipairs(vehicles:GetChildren()) do
		if v:IsA("Model") then
			local nm = v.Name
			if nm:sub(1, #LocalPlayer.Name) == LocalPlayer.Name and nm:lower():find("car", 1, true) then
				return v
			end
			local owner = v:GetAttribute("Owner") or v:GetAttribute("UserId") or v:GetAttribute("OwnerName")
			if owner == LocalPlayer.UserId or owner == LocalPlayer.Name then
				return v
			end
		end
	end
	return nil
end

local function fireGuiButton(btn)
	if not btn then
		return 0
	end
	local fired = 0
	for _, pair in ipairs({ { "Click", btn.MouseButton1Click }, { "Activated", btn.Activated } }) do
		local ok, cs = pcall(getconnections, pair[2])
		if ok and type(cs) == "table" then
			for _, c in ipairs(cs) do
				local ok2 = pcall(function() c:Fire() end)
				if ok2 then
					fired = fired + 1
				end
			end
		end
	end
	return fired
end

local function ensureOwnCar(timeout)
	local car = findOwnCar()
	if car then
		return car
	end
	if cooldownLeft() > 0 then
		waitCooldown()
	end
	local main = PlayerGui:FindFirstChild("Main")
	local container = main and main:FindFirstChild("Container")
	local sp = container and container:FindFirstChild("Spawner") or (main and main:FindFirstChild("Spawner", true))
	if not sp then
		log("Spawner UI tidak ditemukan")
		return nil
	end
	local sf = sp:FindFirstChild("ScrollingFrame")
	local entry = nil
	if sf then
		entry = sf:FindFirstChild("2021Avanza15CVT") or sf:FindFirstChildWhichIsA("GuiObject")
	end
	if entry then
		for _, d in ipairs(entry:GetDescendants()) do
			if d:IsA("GuiButton") then
				fireGuiButton(d)
			end
		end
		log("Spawner: pilih entry " .. entry.Name)
	end
	task.wait(0.5)
	local preview = sp:FindFirstChild("Preview")
	local btn = preview and preview:FindFirstChild("SpawnButton")
	local fired = fireGuiButton(btn)
	log("Spawner: fire SpawnButton conns=" .. tostring(fired))
	local deadline = os.clock() + (timeout or 8)
	while os.clock() < deadline do
		car = findOwnCar()
		if car then
			log("Mobil sendiri muncul: " .. car:GetFullName())
			return car
		end
		task.wait(0.2)
	end
	car = findOwnCar()
	if not car then
		log("Mobil sendiri tidak muncul setelah spawn")
	end
	return car
end

local function seatInCar(car)
	local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local hum = char:WaitForChild("Humanoid")
	local hrp = char:WaitForChild("HumanoidRootPart")
	local seat = car and car:FindFirstChild("DriveSeat", true)
	if not seat then
		return false, hum, hrp
	end
	if hum.SeatPart ~= seat then
		leaveSeat()
		glideChar(seat.CFrame + Vector3.new(0, 3, 0))
		task.wait(0.25)
		pcall(function() seat:Sit(hum) end)
		task.wait(0.3)
		if hum.SeatPart ~= seat then
			pcall(function()
				firetouchinterest(hrp, seat, 0)
				task.wait(0.05)
				firetouchinterest(hrp, seat, 1)
			end)
			task.wait(0.3)
		end
	end
	return hum.SeatPart == seat, hum, hrp
end

local function setCarVelocity(car, vel)
	if not car then
		return
	end
	for _, d in ipairs(car:GetDescendants()) do
		if d:IsA("BasePart") then
			pcall(function()
				d.AssemblyLinearVelocity = vel
				d.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
end

-- ============================================================================
-- CHAPTER 1 - Step 6: Mobil Pencuri (tabrak dari belakang 5x) + KeyTake (3/3)
-- ============================================================================
local function getThief()
	local ct = workspace:FindFirstChild("ChristmasThief")
	if not ct then
		return nil
	end
	return ct:FindFirstChild("Car7") or ct:FindFirstChildWhichIsA("Model")
end

-- Bawa mobil sendiri (dengan pemain duduk di DriveSeat) ke titik spawn pencuri
-- (Waypoint "Mobil pencuri"). Server men-spawn Workspace.ChristmasThief saat pemain
-- berada di titik itu. PivotTo pertama bisa gagal kalau mobil baru di-spawn dan
-- script A-Chassis belum selesai inisialisasi (mobil balik ke tempat spawn), jadi
-- posisi dicek ulang dan PivotTo diulang sampai mobil benar-benar dekat start.
local function parkCarAtThiefStart(car, seat, tries)
	local triesN = tries or 48
	for attempt = 1, triesN do
		if getThief() then
			return true
		end
		local hum = getHum()
		if hum and seat and hum.SeatPart ~= seat then
			seatInCar(car)
		end
		local cp = car:GetPivot().Position
		local root = getRoot()
		local carNear = flatDist(cp, THIEF_START_POS) < 25
		local plyNear = flatDist(root.Position, THIEF_START_POS) < 80
		if not carNear or not plyNear then
			glideCar(car, CFrame.new(THIEF_START_POS))
			setCarVelocity(car, Vector3.zero)
			task.wait(0.15)
			cp = car:GetPivot().Position
			if attempt <= 3 or attempt % 12 == 0 then
				log(string.format("Thief: park attempt %d car=%.0f,%.0f,%.0f thief=%s", attempt, cp.X, cp.Y, cp.Z, tostring(getThief() ~= nil)))
			end
		else
			setCarVelocity(car, Vector3.zero)
		end
		if getThief() then
			log("Thief: park ok attempt=" .. attempt)
			return true
		end
		task.wait(0.25)
	end
	log("Thief: park selesai thief=" .. tostring(getThief() ~= nil))
	return getThief() ~= nil
end

local function runThiefCarQuest()
	local hud0 = getHud()
	if hud0.chapter == "Chapter 2" or hud0.title:find("3/3") or hud0.title:find("Bawa kuncinya") or hud0.title:find("gerbang") then
		log("Thief quest sudah lewat (title=" .. hud0.title .. ")")
		return true
	end

	local S = { piece3 = false, dropPos = nil, hitCount = 0, stopped = false }
	local conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "ChaseHit" and type(data) == "table" then
			S.hitCount = tonumber(data.hits) or (S.hitCount + 1)
			log("ChaseHit " .. tostring(S.hitCount))
		elseif kind == "ChaseStop" then
			S.stopped = true
			log("ChaseStop")
		elseif kind == "ChaseWarn" then
			log("ChaseWarn " .. shortInfo(kind, data))
		elseif kind == "KeyDrop" and type(data) == "table" and typeof(data.at) == "Vector3" then
			if tonumber(data.piece) == 3 or data.piece == nil then
				S.dropPos = data.at
				log("KeyDrop piece3 @ " .. string.format("%.0f,%.0f,%.0f", data.at.X, data.at.Y, data.at.Z))
			end
		elseif kind == "Scene" and type(data) == "table" then
			if (tonumber(data.pieces) or 0) >= 3 then
				S.piece3 = true
			end
		elseif kind == "Ch2" and type(data) == "table" and (tonumber(data.pieces) or 0) >= 3 then
			S.piece3 = true
		elseif kind == "Hud" and type(data) == "table" then
			local title = tostring(data.title or "")
			if title:find("3/3") or title:find("Bawa kuncinya") then
				S.piece3 = true
			end
		end
	end)

	-- FIX: karung sudah jatuh (event KeyDrop bisa terlewat) -> langsung ambil
	local function sackDropped()
		local h = getHud()
		return (h.detail .. h.task .. h.progress):find("Karungnya jatuh") ~= nil
	end
	local function piece3Done()
		local t = getHud().title
		if t:find("3/3") or t:find("Bawa kuncinya") then
			S.piece3 = true
		end
		return S.piece3
	end
	if sackDropped() then
		local got = takeKeyAtDrop(nil, piece3Done, 60)
		conn:Disconnect()
		return got
	end

	log("Thief quest: siapkan mobil sendiri")
	local car = ensureOwnCar(8)
	if not car then
		conn:Disconnect()
		return false
	end
	local seated = seatInCar(car)
	local seat = car:FindFirstChild("DriveSeat", true)
	local hum = getHum()
	log("Thief quest: seated=" .. tostring(seated) .. " car=" .. car:GetFullName())

	-- Kalau pencuri belum muncul: taruh mobil di titik start chase (posisi yang sudah terbukti)
	if not getThief() then
		seated, hum = seatInCar(car)
		task.wait(0.4)
		log("Thief: mobil dipindah ke start chase, menunggu pencuri")
		parkCarAtThiefStart(car, seat, 48)
	end
	log("Thief: pencuri ada=" .. tostring(getThief() ~= nil))

	local lastPos, dir = nil, Vector3.new(0, 0, -1)
	local phase, phaseAt = "wait", os.clock()
	local cycles = 0
	local deadline = os.clock() + 420
	local lastParkAt = 0

	while os.clock() < deadline and not S.piece3 do
		if (S.dropPos or sackDropped()) and not S.piece3 then
			-- karung jatuh: turun dari mobil, tunggu cooldown (kalau ada), ambil kunci di drop
			setCarVelocity(car, Vector3.zero)
			takeKeyAtDrop(S.dropPos, piece3Done, 60)
		elseif cooldownLeft() > 0 then
			setCarVelocity(car, Vector3.zero)
			phase = "wait"
			lastPos = nil
			task.wait(math.min(0.3, cooldownLeft()))
		else
			local thief = getThief()
			if thief then
				hum = getHum()
				if hum and hum.SeatPart ~= seat then
					seatInCar(car)
				end
				local tp = thief:GetPivot().Position
				local now = os.clock()
				if lastPos then
					local delta = tp - lastPos
					local flat = Vector3.new(delta.X, 0, delta.Z)
					if flat.Magnitude > 0.04 then
						dir = flat.Unit
					end
				end
				lastPos = tp
				local cur = car:GetPivot().Position
				local toT = tp - cur
				local gapAlong = toT.X * dir.X + toT.Z * dir.Z
				local gapDist = toT.Magnitude

				if phase == "wait" then
					phase = "approach"
					phaseAt = now
					cycles = cycles + 1
					glideCar(car, CFrame.lookAt(tp - dir * 45 + Vector3.new(0, 1, 0), tp + dir * 5))
					phaseAt = os.clock()
					setCarVelocity(car, dir * 200)
					log(string.format("Thief cycle %d start gap=%.0f", cycles, gapDist))
				elseif phase == "approach" then
					local target = tp + dir * 1
					local flat = target - cur
					flat = Vector3.new(flat.X, 0, flat.Z)
					local sp = 210
					if gapAlong < 16 then
						sp = 110
					end
					if flat.Magnitude > 0.01 then
						setCarVelocity(car, flat.Unit * sp)
					end
					if gapDist <= 9 or gapAlong < 0 then
						phase = "contact"
						phaseAt = now
					end
					if now - phaseAt > 2.5 then
						phase = "wait"
					end
				elseif phase == "contact" then
					local flat = Vector3.new(tp.X - cur.X, 0, tp.Z - cur.Z)
					local vdir = flat.Magnitude > 0.01 and flat.Unit or dir
					setCarVelocity(car, vdir * 100)
					if gapAlong > 12 or now - phaseAt > 1.1 then
						phase = "wait"
					end
				end
			else
				-- Pencuri belum ada (mis. setelah ChaseStop / cooldown): kembalikan mobil
				-- ke titik start chase kalau sudah jauh, lalu tunggu spawn berikutnya.
				setCarVelocity(car, Vector3.zero)
				phase = "wait"
				lastPos = nil
				local now = os.clock()
				if now - lastParkAt > 0.6 and flatDist(car:GetPivot().Position, THIEF_START_POS) > 25 then
					lastParkAt = now
					parkCarAtThiefStart(car, seat, 2)
				end
			end
			task.wait(0.035)
		end
	end

	conn:Disconnect()
	log("Thief quest selesai piece3=" .. tostring(S.piece3) .. " hits=" .. tostring(S.hitCount))
	return S.piece3
end

-- ============================================================================
-- CHAPTER 1 -> CHAPTER 2: Final gate (dialog 1 + dialog 2 pilih "enter")
-- ============================================================================
local function runFinalGate()
	-- Dialog 1: gatekeeper menyatukan ketiga pecahan kunci -> Scene ch1_end, Ch2 stage 5
	local function ch2Stage()
		return Q.ch2 and tonumber(Q.ch2.stage) or 0
	end
	local function enteredChapter2()
		if Q.ch2Entered or ch2Stage() >= 6 then
			return true
		end
		local h = getHud()
		return h.title:find("Masuk gerbang lagi") or h.title:find("Temui warga desa") or h.title:find("Kunci penjara")
	end
	local function gateOpened()
		local h = getHud()
		return Q.lastSceneKey == "ch1_end" or Q.ch1Ended or ch2Stage() >= 5 or h.title:find("Gerbangnya kebuka") or enteredChapter2()
	end

	if not gateOpened() then
		log("Final gate: dialog 1")
		promptAndFinishNpc("XMAS_GATEKEEPER", CH1_GATE_POS, nil, 30)
		waitFor(gateOpened, 8)
		skipCutscene(3)
	end
	if enteredChapter2() then
		log("Chapter 2 sudah terbuka/termasuk")
		return true
	end

	-- Dialog 2: pilihan "enter". Kalau klik enter kena anti-cheat Toast:
	-- tunggu cooldown DI TEMPAT tanpa teleport, lalu fire ulang prompt yang sama dan pilih enter lagi.
	for attempt = 1, 7 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		local npc, prompt = waitForChristmasNpc("XMAS_GATEKEEPER", 10)
		if not prompt then
			log("Final gate: prompt gatekeeper tidak ditemukan (attempt " .. attempt .. ")")
			task.wait(0.5)
		else
			local root = getRoot()
			if flatDist(root.Position, CH1_GATE_POS) > 15 then
				teleportTo(CH1_GATE_POS)
			end
			fireproximityprompt(prompt)
			local opened = waitFor(isDialogOpen, 2.5, 0.1)
			if opened then
				finishDialog("enter", 14, 0.45)
				task.wait(0.8)
			end
		end
		if enteredChapter2() then
			log("Chapter 2 entry berhasil (attempt " .. attempt .. ")")
			waitFor(function()
				local h = getHud()
				return h.title:find("Masuk gerbang lagi") or h.title:find("Temui warga desa")
			end, 8)
			return true
		end
		if cooldownLeft() > 0 then
			log("Final gate: enter kena anti-cheat, tunggu cooldown lalu ulang di tempat")
			waitCooldown()
		else
			task.wait(0.8)
		end
	end
	return enteredChapter2()
end

-- ============================================================================
-- CHAPTER 2 - Step 1: Dialog XMAS_ELDER (warga desa MisterOtnas) -> stage 7
-- ============================================================================
local function runElderDialog()
	local hud0 = getHud()
	if hud0.title:find("Kunci penjara") or (Q.ch2 and tonumber(Q.ch2.stage or 0) >= 7) then
		log("Elder sudah selesai (title=" .. hud0.title .. ")")
		return true
	end
	skipCutscene(2)
	local target = getWaypointTarget("MisterOtnas", Q.wpTargets["MisterOtnas"] or ELDER_FALLBACK)
	log("Elder: menuju " .. string.format("%.0f,%.0f,%.0f", target.X, target.Y, target.Z) .. " (hud title=" .. hud0.title .. ")")

	local function elderDone()
		local h = getHud()
		if h.title:find("Kunci penjara") then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.stage or 0) >= 7 then
			return true
		end
		return false
	end

	for attempt = 1, 6 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		-- tunggu cutscene/travel selesai dulu
		skipCutscene(1)
		local root = getRoot()
		if flatDist(root.Position, target) > 10 then
			teleportTo(target + Vector3.new(0, 3, 0))
		end
		local npc, prompt = waitForChristmasNpc("XMAS_ELDER", 8)
		if not npc then
			local ch2 = getChapter2Folder()
			if ch2 then
				for _, m in ipairs(ch2:GetChildren()) do
					if m:IsA("Model") then
						local p = findPromptInNpc(m)
						if p then
							npc = m
							prompt = p
							log("Elder fallback npc=" .. m.Name)
							break
						end
					end
				end
			end
		end
		if npc and prompt then
			if flatDist(getRoot().Position, npc:GetPivot().Position) > 12 then
				teleportTo(npc:GetPivot().Position + Vector3.new(0, 3, 0))
			end
			fireproximityprompt(prompt)
			local opened = waitFor(isDialogOpen, 3, 0.1)
			if opened then
				log("Elder dialog terbuka, advance...")
				local sawOpen = false
				local closedAt = nil
				local t0 = os.clock()
				local lastPress = 0
				while os.clock() - t0 < 90 do
					if cooldownLeft() > 0 then
						break
					end
					if elderDone() then
						break
					end
					if isDialogOpen() then
						sawOpen = true
						closedAt = nil
						if os.clock() - lastPress >= 0.45 then
							clickAdvance()
							lastPress = os.clock()
						end
					elseif sawOpen then
						if closedAt == nil then
							closedAt = os.clock()
						end
						if os.clock() - closedAt > 2.5 then
							break
						end
					end
					task.wait(0.1)
				end
				task.wait(1.0)
			else
				log("Elder: dialog tidak terbuka (attempt " .. attempt .. ")")
			end
		else
			log("Elder: NPC belum ada (attempt " .. attempt .. ")")
		end
		if elderDone() then
			local h = getHud()
			log("Elder selesai -> title=" .. h.title)
			return true
		end
		if cooldownLeft() > 0 then
			log("Elder kena cooldown, tunggu lalu ulang di tempat")
			waitCooldown()
		end
		task.wait(0.5)
	end
	return elderDone()
end

-- ============================================================================
-- CHAPTER 2 - Step 3: Puzzle Lampion (5 ronde) -> pecahan 1/5
-- ============================================================================
-- Alur live yang terverifikasi:
--   * Prompt "Main lampion" ada di Chapter2.Lanterns.Stand (Chapter2Prompt) saat
--     sesi belum berjalan; fireproximityprompt -> sesi mulai (ronde 1).
--   * Server kirim LanternShow {sequence, step}; nyalakan lampion berurutan.
--     Setelah semua nyala (tunggu #seq*step + 0.35s), klik ClickDetector di
--     Lantern_<i>.Post sesuai urutan sequence, jeda 0.45s per klik.
--   * LanternPress {index, ok=false} -> salah, sesi reset ke ronde 1; token
--     lama dibatalkan dan menunggu LanternShow berikutnya.
--   * Selesai: Scene lantern_done / HUD "Kunci penjara 1/5" / progress "Retakan..."
-- Rounds: [4, 5, 6, 7, "DONOTOPEN"] (5 ronde).
local function runLanternQuest()
	local hud0 = getHud()
	if hud0.title:find("1/5") or hud0.title:find("2/5") or hud0.title:find("3/5") or hud0.title:find("4/5") or hud0.title:find("5/5")
		or hud0.progress:find("Retakan") or hud0.progress:find("Lap") or hud0.progress:find("Kristal") then
		log("Lantern sudah lewat (title=" .. hud0.title .. ", progress=" .. hud0.progress .. ")")
		return true
	end
	if Q.scenes["lantern_done"] then
		log("Lantern sudah selesai (scene lantern_done)")
		return true
	end

	local ch2 = getChapter2Folder()
	local lan = ch2 and ch2:FindFirstChild("Lanterns")
	local L = {
		token = 0,
		done = false,
		showCount = 0,
		clicks = 0,
		lastPressAt = 0,
		lastShowAt = 0,
		conn = nil,
	}
	Q.lantern = L

	local function cdOf(i)
		if not lan then
			return nil
		end
		local m = lan:FindFirstChild("Lantern_" .. tostring(i))
		local post = m and m:FindFirstChild("Post")
		return post and post:FindFirstChildOfClass("ClickDetector") or nil
	end

	local function lanternDoneByHud()
		local h = getHud()
		if h.title:find("1/5") or h.title:find("2/5") or h.title:find("3/5") or h.title:find("4/5") or h.title:find("5/5") then
			return true
		end
		if h.progress:find("Retakan") or h.progress:find("Lap") or h.progress:find("Kristal") then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and (tonumber(Q.ch2.pieces) or 0) >= 1 and tonumber(Q.ch2.stage or 0) >= 7 then
			return true
		end
		return false
	end

	local function pressSeq(seq, token)
		for idx, li in ipairs(seq) do
			if token ~= L.token then
				log("Lantern: urutan dibatalkan di langkah " .. tostring(idx))
				return
			end
			if cooldownLeft() > 0 then
				waitCooldown()
			end
			if token ~= L.token then
				return
			end
			local cd = cdOf(li)
			if cd and fireclickdetector then
				local ok = pcall(fireclickdetector, cd)
				if ok then
					L.clicks = L.clicks + 1
				end
				log(string.format("Lantern click %d: lampion %s ok=%s", idx, tostring(li), tostring(ok)))
			else
				log("Lantern: ClickDetector tidak ada untuk lampion " .. tostring(li))
			end
			task.wait(0.45)
		end
		log("Lantern: urutan selesai diklik (len=" .. tostring(#seq) .. ")")
	end

	L.conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "LanternShow" and type(data) == "table" and type(data.sequence) == "table" then
			local seq = {}
			for i, v in ipairs(data.sequence) do
				seq[i] = tonumber(v) or v
			end
			L.token = L.token + 1
			local token = L.token
			L.showCount = L.showCount + 1
			L.lastShowAt = os.clock()
			local step = tonumber(data.step) or 0.8
			local waitTime = #seq * step + 0.35
			log(string.format("LanternShow #%d seq=[%s] step=%.2f tunggu %.2fs", L.showCount, table.concat(seq, ","), step, waitTime))
			task.delay(waitTime, function()
				if token ~= L.token then
					return
				end
				pressSeq(seq, token)
			end)
		elseif kind == "LanternPress" and type(data) == "table" then
			L.lastPressAt = os.clock()
			log(string.format("LanternPress index=%s ok=%s", tostring(data.index), tostring(data.ok)))
			if data.ok == false then
				L.token = L.token + 1
				log("Lantern: salah tekan -> reset ke ronde 1, tunggu LanternShow berikutnya")
			end
		elseif kind == "LanternStart" then
			L.lastShowAt = os.clock()
			log("LanternStart")
		elseif kind == "LanternStop" then
			L.token = L.token + 1
			log("LanternStop")
		elseif kind == "Scene" and type(data) == "table" and data.key == "lantern_done" then
			L.token = L.token + 1
			L.done = true
			log("Scene lantern_done")
		elseif kind == "Ch2" and type(data) == "table" then
			if tonumber(data.chapter or 0) == 2 and ((tonumber(data.pieces) or 0) >= 1 and tonumber(data.stage or 0) >= 7 or tonumber(data.stage or 0) >= 8) then
				L.token = L.token + 1
				L.done = true
			elseif tonumber(data.stage or 0) ~= 7 then
				L.token = L.token + 1
			end
		elseif kind == "Hud" and type(data) == "table" then
			local prog = tostring(data.progress or "")
			local title = tostring(data.title or "")
			if prog:find("Retakan") or title:find("1/5") or title:find("2/5") or title:find("3/5") or title:find("4/5") or title:find("5/5") then
				L.token = L.token + 1
				L.done = true
			end
		elseif kind == "Toast" and type(data) == "string" and data:lower():find("lampion", 1, true) then
			log("Toast: " .. data:sub(1, 140))
		end
	end)

	local function showDone()
		return L.done or Q.scenes["lantern_done"] or lanternDoneByHud()
	end

	local standPos = nil
	local lastPromptTry = 0
	local tries = 0
	local deadline = os.clock() + 420

	log("Lantern mulai (title=" .. hud0.title .. ")")
	while not showDone() and os.clock() < deadline do
		if cooldownLeft() > 0 then
			waitCooldown()
		else
			local now = os.clock()
			local stand = lan and lan:FindFirstChild("Stand")
			local prompt = stand and stand:FindFirstChild("Chapter2Prompt")
			if prompt and prompt.Enabled and now - lastPromptTry >= 4 and now - L.lastShowAt >= 2 then
				if not standPos then
					local base = stand:IsA("BasePart") and stand or stand:FindFirstChildWhichIsA("BasePart", true)
					standPos = base and base.Position or Vector3.new(-15157, 1344, -5836)
				end
				local root = getRoot()
				if flatDist(root.Position, standPos) > 12 then
					teleportTo(standPos + Vector3.new(0, 3, 0))
					task.wait(0.3)
				end
				fireproximityprompt(prompt)
				lastPromptTry = now
				tries = tries + 1
				log("Lantern: fire prompt Stand utk mulai/ronde baru (try " .. tries .. ")")
			end
			task.wait(0.15)
		end
	end

	L.conn:Disconnect()
	local ok = showDone()
	log("Lantern selesai ok=" .. tostring(ok) .. " shows=" .. tostring(L.showCount) .. " clicks=" .. tostring(L.clicks))
	return ok
end

-- ============================================================================
-- CHAPTER 2 - Step 4: Retakan es (8/8) -> pecahan 2/5
-- ============================================================================
-- Alur live yang terverifikasi:
--   * Setelah lantern_done, client auto NextSite ke danau es; server kirim
--     IceStart {cracks, hits, need}; tiap retakan dihancurkan dengan lempar
--     snowball (PickupRequest/ThrowRequest) sebanyak `need` (4x).
--   * Berdiri di salju dekat retakan (cari titik salju via raycast), ambil
--     snowball (PickupRequest), lempar dengan aim: target + u*2.5, drop
--     25*t^2 (t = jarak/165), lalu IceHit {index, hits}.
--   * Retakan pecah -> IceCrack {index, position} utk retakan baru; IceStop /
--     Scene ice_done / HUD "Kunci penjara 2/5" / progress "Lap" = selesai.
--   * Anti-cheat Toast -> tunggu cooldown diam di tempat lalu lanjut.
local function runIceQuest()
	local hud0 = getHud()
	if hud0.title:find("2/5") or hud0.title:find("3/5") or hud0.title:find("4/5") or hud0.title:find("5/5")
		or hud0.progress:find("Lap") or hud0.progress:find("Kristal") then
		log("Ice puzzle sudah lewat (title=" .. hud0.title .. ", progress=" .. hud0.progress .. ")")
		return true
	end
	if Q.scenes["ice_done"] then
		log("Ice puzzle sudah selesai (scene ice_done)")
		return true
	end

	local I = {
		done = false,
		started = false,
		stopSeen = false,
		cracks = {},
		hits = {},
		need = 4,
		target = nil,
		lastPickup = -10,
		lastThrow = -10,
		placeTries = 0,
		teleports = 0,
		throws = 0,
		pickups = 0,
		conn = nil,
	}
	Q.ice = I

	local function r0(v)
		return string.format("%.0f,%.0f,%.0f", v.X, v.Y, v.Z)
	end

	local function sortedCrackKeys()
		local keys = {}
		for k, v in pairs(I.cracks) do
			if type(k) == "number" and typeof(v) == "Vector3" then
				keys[#keys + 1] = k
			end
		end
		table.sort(keys)
		return keys
	end

	local function nextUnbroken()
		for _, k in ipairs(sortedCrackKeys()) do
			if (I.hits[k] or 0) < I.need then
				return k
			end
		end
		return nil
	end

	local function iceDoneByHud()
		local h = getHud()
		if h.title:find("2/5") or h.title:find("3/5") or h.title:find("4/5") or h.title:find("5/5") then
			return true
		end
		if h.progress:find("Lap") or h.progress:find("Kristal") then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and tonumber(Q.ch2.stage or 0) >= 7 and (tonumber(Q.ch2.pieces) or 0) >= 2 then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and tonumber(Q.ch2.stage or 0) >= 8 then
			return true
		end
		return false
	end

	I.conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "IceStart" and type(data) == "table" and type(data.cracks) == "table" then
			I.cracks = {}
			I.hits = {}
			I.need = tonumber(data.need) or 4
			for k, v in pairs(data.cracks) do
				if type(k) == "number" and typeof(v) == "Vector3" then
					I.cracks[k] = v
				end
			end
			if type(data.hits) == "table" then
				for k, v in pairs(data.hits) do
					if type(k) == "number" then
						I.hits[k] = tonumber(v) or 0
					end
				end
			end
			I.started = true
			I.stopSeen = false
			I.target = nextUnbroken()
			log(string.format("IceStart cracks=%d need=%d target=%s", #sortedCrackKeys(), I.need, tostring(I.target)))
		elseif kind == "IceHit" and type(data) == "table" then
			local idx = tonumber(data.index)
			local h = tonumber(data.hits) or 0
			if idx then
				I.hits[idx] = h
				log(string.format("IceHit idx=%d hits=%d/%d", idx, h, I.need))
				if h >= I.need and I.target == idx then
					I.target = nextUnbroken()
					log("Ice: retakan " .. idx .. " pecah, target berikut=" .. tostring(I.target))
				end
			end
		elseif kind == "IceCrack" and type(data) == "table" and typeof(data.position) == "Vector3" then
			local idx = tonumber(data.index) or 1
			I.cracks[idx] = data.position
			I.hits[idx] = 0
			if I.target == nil or (I.hits[I.target] or 0) >= I.need then
				I.target = idx
			end
			log(string.format("IceCrack idx=%d pos=%s target=%s", idx, r0(data.position), tostring(I.target)))
		elseif kind == "IceStop" then
			I.stopSeen = true
			I.done = true
			log("IceStop")
		elseif kind == "Scene" and type(data) == "table" and data.key == "ice_done" then
			I.done = true
			log("Scene ice_done")
		elseif kind == "Ch2" and type(data) == "table" then
			if tonumber(data.chapter or 0) == 2 and tonumber(data.stage or 0) >= 7 and (tonumber(data.pieces) or 0) >= 2 then
				I.done = true
			end
		elseif kind == "Hud" and type(data) == "table" then
			local title = tostring(data.title or "")
			local prog = tostring(data.progress or "")
			if title:find("2/5") or title:find("3/5") or title:find("4/5") or title:find("5/5") or prog:find("Lap") or prog:find("Kristal") then
				I.done = true
			end
		end
	end)

	local function showDone()
		return I.done or Q.scenes["ice_done"] or iceDoneByHud()
	end

	local function tryRecoverCracksFromFolders()
		local c2l = workspace:FindFirstChild("Chapter2Local")
		if not c2l then
			return false
		end
		local keys = {}
		for _, c in ipairs(c2l:GetChildren()) do
			local n = c.Name:match("^Crack_(%d+)$")
			if n then
				keys[#keys + 1] = tonumber(n)
			end
		end
		if #keys == 0 then
			return false
		end
		table.sort(keys)
		for _, n in ipairs(keys) do
			local folder = c2l:FindFirstChild("Crack_" .. n)
			if folder and not I.cracks[n] then
				local sx, sy, sz, cnt = 0, 0, 0, 0
				for _, d in ipairs(folder:GetDescendants()) do
					if d:IsA("BasePart") then
						sx = sx + d.Position.X
						sy = sy + d.Position.Y
						sz = sz + d.Position.Z
						cnt = cnt + 1
					end
				end
				if cnt > 0 then
					I.cracks[n] = Vector3.new(sx / cnt, sy / cnt, sz / cnt)
				elseif folder:IsA("BasePart") then
					I.cracks[n] = folder.Position
				end
			end
			I.hits[n] = I.hits[n] or 0
		end
		if #sortedCrackKeys() > 0 then
			I.started = true
			if I.target == nil then
				I.target = nextUnbroken()
			end
			return true
		end
		return false
	end

	-- Tunggu IceStart / lokasi siap. Kalau event terlewat (script mulai di tengah
	-- stage), kirim Ready utk minta server resync, lalu fallback baca folder Crack_*.
	local waitStart = os.clock()
	local readySentAt = nil
	local logWait = 0
	while not showDone() and not I.started and os.clock() - waitStart < 60 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		local elapsed = os.clock() - waitStart
		if elapsed >= 8 and not readySentAt then
			readySentAt = elapsed
			log("Ice: belum ada IceStart, kirim Ready utk resync state")
			pcall(function()
				ChristmasQuestRemote:FireServer("Ready")
			end)
		end
		if readySentAt and elapsed >= 14 and tryRecoverCracksFromFolders() then
			log("Ice: IceStart terlewat, pakai fallback folder Crack_* jumlah=" .. tostring(#sortedCrackKeys()) .. " target=" .. tostring(I.target))
			break
		end
		if elapsed - logWait >= 10 then
			logWait = elapsed
			log(string.format("Ice: menunggu ice dimulai (%.0fs) title=%s", elapsed, getHud().title))
		end
		task.wait(0.15)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local function rayDown(pos, char)
		params.FilterDescendantsInstances = char and { char } or {}
		return workspace:Raycast(pos + Vector3.new(0, 70, 0), Vector3.new(0, -140, 0), params)
	end

	local function findStandSpot(target, backDir, attempt, char)
		local radii = { 24, 18, 12, 8 }
		local angles = { 0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, 2.8, -2.8, 3.14 }
		local n = #radii * #angles
		for k = 0, n - 1 do
			local idx = (attempt + k) % n
			local r = radii[math.floor(idx / #angles) + 1]
			local ang = angles[idx % #angles + 1]
			local d = CFrame.Angles(0, ang, 0) * backDir
			local candFlat = target + d * r
			local res = rayDown(Vector3.new(candFlat.X, target.Y + 6, candFlat.Z), char)
			if res and SnowballShared.isSnowResult(res) and math.abs(res.Position.Y - target.Y) < 8 then
				return res.Position, d, r, ang
			end
		end
		return nil
	end

	local iLogAt = 0
	local deadline = os.clock() + 600
	log("Ice: mulai loop (started=" .. tostring(I.started) .. ", target=" .. tostring(I.target) .. ", need=" .. tostring(I.need) .. ")")

	while not showDone() and os.clock() < deadline do
		if cooldownLeft() > 0 then
			task.wait(math.min(0.25, cooldownLeft()))
		else
			local ok, err = pcall(function()
				local char = LocalPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not (hum and hrp) or hrp.Parent == nil then
					task.wait(0.2)
					return
				end
				local now = os.clock()
				if not I.started then
					task.wait(0.15)
					return
				end
				if I.target == nil then
					I.target = nextUnbroken()
				end
				local idx = I.target
				local target = idx and I.cracks[idx] or nil
				if not target then
					if now - iLogAt >= 5 then
						iLogAt = now
						log("Ice: menunggu retakan berikutnya (target=nil)")
					end
					task.wait(0.1)
					return
				end
				local flatDelta = Vector3.new(target.X - hrp.Position.X, 0, target.Z - hrp.Position.Z)
				local flatDist = flatDelta.Magnitude
				-- FIX: tanpa filter ini ray bisa kena badan sendiri (groundOk=false palsu)
				params.FilterDescendantsInstances = { char }
				local under = workspace:Raycast(hrp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), params)
				local groundOk = under ~= nil and SnowballShared.isSnowResult(under)
				if flatDist > 42 or not groundOk then
					local backDir = Vector3.new(hrp.Position.X - target.X, 0, hrp.Position.Z - target.Z)
					if backDir.Magnitude < 1 then
						backDir = Vector3.new(0, 0, 1)
					end
					backDir = backDir.Unit
					local spos, d, r, ang = findStandSpot(target, backDir, I.placeTries, char)
					I.placeTries = I.placeTries + 1
					if not spos then
						spos = target + backDir * 8
						log("Ice: tidak ada titik salju, fallback " .. r0(spos))
					end
					if hum.Sit then
						hum.Sit = false
						task.wait(0.1)
					end
					local standPos = Vector3.new(spos.X, spos.Y + 3.2, spos.Z)
					glideChar(CFrame.new(standPos, Vector3.new(target.X, target.Y + 1, target.Z)))
					I.teleports = I.teleports + 1
					log(string.format("Ice tp #%d idx=%d target=%s stand=%s r=%.0f flatDist=%.0f groundOk=%s", I.teleports, idx, r0(target), r0(standPos), r or 8, flatDist, tostring(groundOk)))
					I.lastPickup = -10
					task.wait(0.5)
					return
				end
				-- Cek Tool Snowball (atribut Snowballs bisa basi setelah transisi/reset;
				-- server menolak ThrowRequest diam-diam kalau Tool tidak ada).
				local tools = snowballToolCount()
				local sb = LocalPlayer:GetAttribute("Snowballs") or 0
				if tools > 0 then
					I.staleSince = nil
				elseif sb > 0 and I.staleSince and now - I.staleSince > 6.5 and now - (I.lastRespawnAt or -100) > 20 then
					-- Atribut > 0 tapi Tool tak kunjung muncul (kemungkinan sudah MAX):
					-- reset karakter sekali utk bersihkan state snowball basi.
					I.lastRespawnAt = now
					I.staleSince = nil
					log(string.format("Ice: snowball basi (sb=%d tools=0) >6.5s, reset karakter", sb))
					pcall(function()
						local h = char and char:FindFirstChildOfClass("Humanoid")
						if h then
							h.Health = 0
						end
					end)
					task.wait(0.5)
					return
				end
				if tools < 3 and now - I.lastPickup >= 1.05 then
					if tools == 0 then
						I.staleSince = I.staleSince or now
					end
					PickupRequest:FireServer(under.Position)
					I.lastPickup = now
					I.pickups = I.pickups + 1
				elseif tools > 0 and now - I.lastThrow >= 0.85 then
					local u = Vector3.new(hrp.Position.X - target.X, 0, hrp.Position.Z - target.Z)
					u = u.Magnitude > 0.1 and u.Unit or Vector3.new(0, 0, 1)
					local aimPoint = target + u * 2.5
					local d2 = math.max(1, flatDist - 2.5)
					local t = d2 / 165
					local drop = 25 * t * t
					local aim = aimPoint + Vector3.new(0, 0.5 + drop, 0)
					ThrowRequest:FireServer(aim, 1)
					I.lastThrow = now
					I.throws = I.throws + 1
					log(string.format("Ice throw #%d idx=%d h=%d/%d aim=%s sb=%d tools=%d dist=%.0f", I.throws, idx, I.hits[idx] or 0, I.need, r0(aim), sb, tools, flatDist))
				end
			end)
			if not ok then
				log("Ice loop err: " .. tostring(err))
				task.wait(0.3)
			end
		end
		task.wait(0.05)
	end

	I.conn:Disconnect()
	local ok = showDone()
	log("Ice selesai ok=" .. tostring(ok) .. " teleports=" .. tostring(I.teleports) .. " throws=" .. tostring(I.throws) .. " pickups=" .. tostring(I.pickups))
	return ok
end

-- ============================================================================
-- CHAPTER 2 - Step 5: Balapan gerbang putih 3 lap -> pecahan 3/5
-- ============================================================================
-- Alur live yang terverifikasi:
--   * ice_done -> auto NextSite -> RaceStart {gates (9), radius} + RaceState
--     {lap=0, nextGate=1} -> HUD "Kunci penjara 2/5" + "Lap 0/3".
--   * Spawn mobil sendiri (Spawner UI) lalu dudukkan pemain di DriveSeat.
--   * Mobil dipindahkan (PivotTo) ke gerbang nextGate dgn offset +2.4Y, velocity
--     dinolkan; kalau state tidak berubah > 0.75s, coba offset lain.
--   * Lewat gate 1 (lap 0 -> lap 1) memulai race; tiap RaceState baru -> pindah
--     ke gerbang berikutnya. Selesai: RaceStop + Scene race_done (3/5).
local RACE_GATES_FALLBACK = {
	Vector3.new(-13290, 1343.699951171875, -6860),
	Vector3.new(-13480, 1343.699951171875, -6900),
	Vector3.new(-13510, 1343.699951171875, -7070),
	Vector3.new(-13450, 1343.699951171875, -7250),
	Vector3.new(-13290, 1343.699951171875, -7280),
	Vector3.new(-13190, 1343.699951171875, -7150),
	Vector3.new(-13080, 1343.699951171875, -7240),
	Vector3.new(-13070, 1343.699951171875, -7010),
	Vector3.new(-13140, 1343.699951171875, -6870),
}

local function runRaceQuest()
	local hud0 = getHud()
	if hud0.title:find("3/5") or hud0.title:find("4/5") or hud0.title:find("5/5") or hud0.progress:find("Kristal") then
		log("Race sudah lewat (title=" .. hud0.title .. ", progress=" .. hud0.progress .. ")")
		return true
	end
	if Q.scenes["race_done"] then
		log("Race sudah selesai (scene race_done)")
		return true
	end

	local R = {
		done = false,
		gates = {},
		radius = 22,
		laps = 3,
		lap = 0,
		nextGate = 1,
		deadline = 0,
		lastTpGate = 0,
		lastTpLap = 0,
		lastTpAt = 0,
		sameStateTries = 0,
		teleports = 0,
		sawStart = false,
		sawState = false,
		stopSeen = false,
		conn = nil,
	}
	Q.race = R

	local function r0(v)
		return string.format("%.0f,%.0f,%.0f", v.X, v.Y, v.Z)
	end

	local function raceDoneByHud()
		local h = getHud()
		if h.title:find("3/5") or h.title:find("4/5") or h.title:find("5/5") then
			return true
		end
		if h.progress:find("Kristal") then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and tonumber(Q.ch2.stage or 0) >= 7 and (tonumber(Q.ch2.pieces) or 0) >= 3 then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and tonumber(Q.ch2.stage or 0) >= 8 then
			return true
		end
		return false
	end

	R.conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "RaceStart" and type(data) == "table" then
			R.sawStart = true
			if type(data.gates) == "table" and #data.gates > 0 then
				local g = {}
				for i, v in ipairs(data.gates) do
					if typeof(v) == "Vector3" then
						g[i] = v
					end
				end
				if #g > 0 then
					R.gates = g
				end
			end
			if tonumber(data.radius) then
				R.radius = tonumber(data.radius)
			end
			log("RaceStart gates=" .. #R.gates .. " radius=" .. tostring(R.radius))
		elseif kind == "RaceState" and type(data) == "table" then
			R.sawState = true
			R.stopSeen = false
			local prevLap, prevGate = R.lap, R.nextGate
			R.laps = tonumber(data.laps) or R.laps
			R.lap = tonumber(data.lap) or R.lap
			R.nextGate = tonumber(data.nextGate) or R.nextGate
			R.deadline = tonumber(data.deadline) or R.deadline
			if prevLap ~= R.lap or prevGate ~= R.nextGate then
				R.sameStateTries = 0
			end
			log(string.format("RaceState lap=%d/%d nextGate=%d sisa=%s", R.lap, R.laps, R.nextGate, R.deadline > 0 and string.format("%.1fs", R.deadline - os.time()) or "-"))
		elseif kind == "RaceStop" then
			R.stopSeen = true
			log("RaceStop")
		elseif kind == "Scene" and type(data) == "table" and data.key == "race_done" then
			R.done = true
			log("Scene race_done")
		elseif kind == "Ch2" and type(data) == "table" then
			if tonumber(data.chapter or 0) == 2 and tonumber(data.stage or 0) >= 7 and (tonumber(data.pieces) or 0) >= 3 then
				R.done = true
			end
			if tonumber(data.chapter or 0) == 2 and tonumber(data.stage or 0) >= 8 then
				R.done = true
			end
		elseif kind == "Hud" and type(data) == "table" then
			local title = tostring(data.title or "")
			local prog = tostring(data.progress or "")
			if title:find("3/5") or title:find("4/5") or title:find("5/5") or prog:find("Kristal") then
				R.done = true
			end
		end
	end)

	local function showDone()
		return R.done or Q.scenes["race_done"] or raceDoneByHud()
	end

	local function readGatesFromWorld()
		local c2l = workspace:FindFirstChild("Chapter2Local")
		local folder = c2l and c2l:FindFirstChild("RaceGates")
		if not folder then
			return false
		end
		local g = {}
		for i = 1, 12 do
			local m = folder:FindFirstChild("Gate_" .. i)
			if m then
				local pos = m:GetPivot().Position
				g[i] = pos
			end
		end
		if #g == 0 then
			for _, m in ipairs(folder:GetChildren()) do
				local n = tonumber(tostring(m.Name):match("Gate_(%d+)"))
				if n then
					g[n] = m:GetPivot().Position
				end
			end
		end
		if #g > 0 then
			R.gates = g
			return true
		end
		return false
	end

	-- Tunggu race dimulai (RaceStart datang setelah auto-travel selesai)
	local waitStart = os.clock()
	local lastWaitLog = 0
	while not showDone() and #R.gates == 0 and os.clock() - waitStart < 60 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		local elapsed = os.clock() - waitStart
		if elapsed >= 12 and readGatesFromWorld() then
			log("Race: RaceStart terlewat, gates dibaca dari RaceGates (" .. #R.gates .. ")")
			break
		end
		if elapsed >= 24 and #R.gates == 0 then
			R.gates = RACE_GATES_FALLBACK
			log("Race: pakai gates fallback hardcoded")
			break
		end
		if elapsed - lastWaitLog >= 8 then
			lastWaitLog = elapsed
			log(string.format("Race: menunggu RaceStart (%.0fs) title=%s", elapsed, getHud().title))
		end
		task.wait(0.15)
	end

	if showDone() then
		R.conn:Disconnect()
		return true
	end

	log("Race: siapkan mobil sendiri")
	local car = ensureOwnCar(10)
	if not car then
		log("Race: mobil sendiri gagal di-spawn")
		R.conn:Disconnect()
		return false
	end
	local seat = car:FindFirstChild("DriveSeat", true)
	local seated = seatInCar(car)
	log("Race: seated=" .. tostring(seated) .. " car=" .. car:GetFullName())

	-- Kalau belum ada RaceState sama sekali, pakai hardcoded gates & mulai dari gate 1
	if #R.gates == 0 then
		R.gates = RACE_GATES_FALLBACK
	end

	local deadline = os.clock() + 300
	local lastLog = 0
	while not showDone() and os.clock() < deadline do
		if cooldownLeft() > 0 then
			setCarVelocity(car, Vector3.zero)
			task.wait(math.min(0.2, cooldownLeft()))
		else
			local ok, err = pcall(function()
				if showDone() then
					return
				end
				local now = os.clock()
				local char = LocalPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hum then
					task.wait(0.2)
					return
				end
				if hum.SeatPart ~= seat then
					car = findOwnCar() or car
					seat = car and car:FindFirstChild("DriveSeat", true) or seat
					if seat then
						seatInCar(car)
					end
					task.wait(0.2)
					return
				end
				local idx = R.nextGate
				local gp = R.gates[idx]
				if not gp then
					if now - lastLog >= 3 then
						lastLog = now
						log("Race: gerbang " .. tostring(idx) .. " tidak ada di tabel gates (#" .. #R.gates .. ")")
					end
					task.wait(0.1)
					return
				end
				local pivot = car:GetPivot()
				local cur = pivot.Position
				local flatD = Vector3.new(cur.X - gp.X, 0, cur.Z - gp.Z).Magnitude
				local dy = math.abs(cur.Y - (gp.Y + 2.4))
				local elapsed = now - R.lastTpAt
				local stateChanged = (R.lastTpGate ~= idx) or (R.lastTpLap ~= R.lap)
				if flatD > 4 or dy > 2.5 or (not stateChanged and elapsed > 0.75) then
					local tries = R.sameStateTries
					local offsets = { Vector3.new(0, 0, 0), Vector3.new(0, 0, 5), Vector3.new(0, 0, -5), Vector3.new(5, 0, 0), Vector3.new(-5, 0, 0), Vector3.new(3, 0, 3), Vector3.new(-3, 0, -3) }
					local off = offsets[(tries % #offsets) + 1]
					if stateChanged then
						off = offsets[1]
					end
					local target = CFrame.new(gp + off + Vector3.new(0, 2.4, 0)) * (pivot - pivot.Position)
					setCarVelocity(car, Vector3.zero)
					glideCar(car, target)
					R.teleports = R.teleports + 1
					if stateChanged then
						R.sameStateTries = 0
					else
						R.sameStateTries = R.sameStateTries + 1
					end
					R.lastTpGate = idx
					R.lastTpLap = R.lap
					R.lastTpAt = os.clock()
					log(string.format("Race tp #%d lap=%d gate=%d -> %s (was dist=%.0f, off=%d)", R.teleports, R.lap, idx, r0(gp + off), flatD, tries))
				end
			end)
			if not ok then
				log("Race loop err: " .. tostring(err))
				task.wait(0.25)
			end
			task.wait(0.05)
		end
	end

	R.conn:Disconnect()
	local ok = showDone()
	log("Race selesai ok=" .. tostring(ok) .. " teleports=" .. tostring(R.teleports))
	return ok
end

-- ============================================================================
-- CHAPTER 2 - Step 6: Crystal hunt 12/12 -> pecahan 4/5 (stage 8, lock)
-- ============================================================================
-- Alur live yang terverifikasi (walk-hunt probe, 100 studs/s):
--   * Setelah race_done -> auto NextSite -> Arrived -> CrystalStart; HUD
--     "Kunci penjara 3/5" + "Kristal n/12. Dingin/Hangat/Panas! ...".
--   * JANGAN teleport: teleport memicu anti-cheat lockout ~240 dtk
--     ("Kamu pindahnya kecepetan buat quest ini"). Jalan kaki dengan CFrame
--     inkremental 100 studs/s TERBUKTI aman (11 kristal berturut-turut tanpa
--     Toast, termasuk CrystalTake setelah CrystalShow + 18 dtk).
--   * Waypoint "Kristal es" menunjuk kristal terdekat saat Hangat; server
--     mengirim CrystalShow {id, position} saat dekat. Kristal boleh diambil
--     (CrystalTake id) setelah show + 18 dtk; tunggu DIAM di kristal sampai
--     readyAt lalu Fire; retry tiap 2.5 dtk bila belum ada CrystalTaken.
--   * Bila di waypoint tapi CrystalShow tak kunjung datang (mis. resume saat
--     kristal sudah ter-show sebelum script hidup), menjauh 55 stud lalu balik
--     untuk memicu CrystalShow ulang.
--   * Tanpa waypoint: cek kandidat terdekat (termasuk koordinat spawn tetap
--     yang teramati), lalu patroli grid serpentine 180 stud antar titik.
--   * Anti-cheat Toast -> tunggu DIAM total sampai cooldown habis lalu kirim
--     ulang CrystalTake id yang sama di tempat.
--   * Selesai: Scene crystal_done / HUD "Kunci penjara 4/5" / Ch2 pieces 4.
local CRYSTAL_HUNT_ANCHOR = Vector3.new(-14700, 1343.7, -6900)
local CRYSTAL_WALK_SPEED = 100
local CRYSTAL_SHOW_DELAY = 18.0
local CRYSTAL_TAKE_RETRY = 2.5
local CRYSTAL_WAYPOINT_STALE = 8.0
local CRYSTAL_AT_TARGET_RESYNC = 4.0
local CRYSTAL_CHECK_TTL = 150.0
local CRYSTAL_KNOWN_SPAWNS = {
	Vector3.new(-14607, 1343.7, -6540),
	Vector3.new(-14536, 1343.7, -7083),
	Vector3.new(-14692, 1343.7, -6739),
	Vector3.new(-14694, 1343.7, -7294),
	Vector3.new(-14759, 1343.7, -7106),
	Vector3.new(-14439, 1343.7, -6617),
	Vector3.new(-14236, 1343.7, -6919),
	Vector3.new(-14895, 1343.7, -6784),
	Vector3.new(-14523, 1343.7, -7297),
	Vector3.new(-14098, 1343.7, -6978),
	Vector3.new(-14163, 1343.7, -7123),
	Vector3.new(-15159, 1343.7, -7117),
	Vector3.new(-15058, 1343.7, -7261),
	Vector3.new(-15176, 1343.7, -7267),
	Vector3.new(-14940, 1343.7, -7438),
	Vector3.new(-15256, 1343.7, -6957),
}

local function runCrystalHuntQuest()
	local hud0 = getHud()
	if hud0.title:find("4/5") or hud0.title:find("5/5") then
		log("Crystal hunt sudah lewat (title=" .. hud0.title .. ")")
		return true
	end
	if Q.scenes["crystal_done"] or Q.crystalDone then
		log("Crystal hunt sudah selesai (scene crystal_done)")
		return true
	end
	if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and (tonumber(Q.ch2.stage or 0) >= 8 or (tonumber(Q.ch2.pieces) or 0) >= 4) then
		log("Crystal hunt sudah lewat (ch2 stage=" .. tostring(Q.ch2.stage) .. " pieces=" .. tostring(Q.ch2.pieces) .. ")")
		return true
	end

	local C = {
		active = true,
		done = false,
		stopped = false,
		huntActive = false,
		target = nil,
		shown = {},
		takeQueue = {},
		awaitingTake = nil,
		awaitAt = 0,
		count = 0,
		total = 12,
		lastProgress = "",
		hudStatus = "",
		cands = {},
		checked = {},
		goal = nil,
		goalKind = "",
		goalAt = 0,
		goalStartDist = 0,
		patrol = {},
		patrolIdx = 0,
		resync = nil,
		atTargetSince = 0,
		lastStep = os.clock(),
		lastLog = 0,
		lastCooldownLog = 0,
		takes = 0,
		retries = 0,
		teleports = 0,
		conn = nil,
	}
	Q.hunt = C

	local n0, t0 = hud0.progress:match("Kristal%s+(%d+)/(%d+)")
	if n0 then
		C.count = tonumber(n0) or 0
		C.total = tonumber(t0) or 12
	end
	if Q.crystalCount and Q.crystalCount > C.count then
		C.count = Q.crystalCount
	end
	if hud0.progress:find("Kristal") then
		C.huntActive = true
		local _, _, st = hud0.progress:match("Kristal%s+(%d+)/(%d+)%.%s*(.*)$")
		C.hudStatus = st or ""
	end

	local function r0(v)
		return string.format("%.0f,%.0f,%.0f", v.X, v.Y, v.Z)
	end

	local function keyOf(v)
		return string.format("%.0f,%.0f", v.X, v.Z)
	end

	local function currentPos()
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		return hrp and hrp.Position or nil
	end

	local function addCand(pos, fromEvent)
		if typeof(pos) ~= "Vector3" then
			return nil
		end
		local key = keyOf(pos)
		if fromEvent then
			C.checked[key] = nil
		end
		for _, c in ipairs(C.cands) do
			if flatDist(c.pos, pos) < 8 then
				return c
			end
		end
		local c = { pos = pos, addedAt = os.clock() }
		C.cands[#C.cands + 1] = c
		return c
	end

	local function isChecked(key, now)
		local t = C.checked[key]
		if t == nil then
			return false
		end
		if now - t > CRYSTAL_CHECK_TTL then
			C.checked[key] = nil
			return false
		end
		return true
	end

	local function removeCandNear(pos)
		for i = #C.cands, 1, -1 do
			if flatDist(C.cands[i].pos, pos) < 8 then
				table.remove(C.cands, i)
			end
		end
	end

	for _, p in ipairs(CRYSTAL_KNOWN_SPAWNS) do
		addCand(p, false)
	end

	local function setTarget(pos, fromEvent)
		local now = os.clock()
		if fromEvent then
			addCand(pos, true)
		end
		if C.target and flatDist(C.target.pos, pos) < 8 then
			C.target.pos = pos
			C.target.at = now
			C.target.cleared = false
			return
		end
		C.target = { pos = pos, at = now, firstAt = now, cleared = false }
		C.goal = nil
		C.goalKind = ""
		C.atTargetSince = 0
		C.resync = nil
		log("Hunt: target set @" .. r0(pos))
	end

	local function buildPatrol()
		C.patrol = {}
		local minX, maxX = -15450, -14010
		local minZ, maxZ = -7600, -6340
		local step = 180
		local rowNo = 0
		for z = minZ, maxZ, step do
			rowNo = rowNo + 1
			if rowNo % 2 == 1 then
				for x = minX, maxX, step do
					C.patrol[#C.patrol + 1] = Vector3.new(x, CRYSTAL_HUNT_ANCHOR.Y, z)
				end
			else
				for x = maxX, minX, -step do
					C.patrol[#C.patrol + 1] = Vector3.new(x, CRYSTAL_HUNT_ANCHOR.Y, z)
				end
			end
		end
		log("Hunt: grid patroli dibuat n=" .. tostring(#C.patrol))
	end

	local function nextPatrolPoint(now, fromPos)
		if #C.patrol == 0 then
			buildPatrol()
		end
		if C.patrolIdx < 1 or C.patrolIdx > #C.patrol then
			local bestI, bestD = 1, 1e9
			for i, p in ipairs(C.patrol) do
				local d = flatDist(fromPos, p)
				if d < bestD then
					bestI, bestD = i, d
				end
			end
			C.patrolIdx = bestI
			log("Hunt: patroli mulai titik " .. tostring(bestI) .. "/" .. tostring(#C.patrol))
		end
		for _ = 1, #C.patrol do
			local i = C.patrolIdx
			C.patrolIdx = (i % #C.patrol) + 1
			local p = C.patrol[i]
			if not isChecked(keyOf(p), now) then
				return p
			end
		end
		return nil
	end

	local function nearestCand(pos, now)
		local best, bestD = nil, 1e9
		for _, c in ipairs(C.cands) do
			if not isChecked(keyOf(c.pos), now) then
				local d = flatDist(pos, c.pos)
				if d < bestD then
					best, bestD = c, d
				end
			end
		end
		return best, bestD
	end

	-- FIX: ambil lewat prompt "Ambil" (sama seperti manual), remote cuma cadangan
	local function takeCrystal(id)
		local hrp = getRoot()
		local prompt = findAmbilPrompt(hrp.Position, 14)
		if prompt then
			nudge()
			pressPrompt(prompt)
		else
			ChristmasQuestRemote:FireServer("CrystalTake", id)
		end
		C.awaitAt = os.clock()
	end

	log("Hunt: mulai count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. " active=" .. tostring(C.huntActive)
		.. " speed=" .. tostring(CRYSTAL_WALK_SPEED) .. " kandidat=" .. tostring(#C.cands))

	local function huntDoneByHud()
		local h = getHud()
		if h.title:find("4/5") or h.title:find("5/5") then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 then
			if tonumber(Q.ch2.stage or 0) >= 8 then
				return true
			end
			if tonumber(Q.ch2.stage or 0) >= 7 and (tonumber(Q.ch2.pieces) or 0) >= 4 then
				return true
			end
		end
		return false
	end

	C.conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "Waypoint" then
			if type(data) == "table" and data.name == "Kristal es" and typeof(data.target) == "Vector3" then
				setTarget(data.target, true)
			elseif data == nil and C.target then
				if not C.target.cleared then
					C.target.cleared = true
					log("Hunt: Waypoint cleared (target tetap dikejar)")
				end
			end
		elseif kind == "CrystalShow" and type(data) == "table" and data.id ~= nil and typeof(data.position) == "Vector3" then
			local id = data.id
			addCand(data.position, true)
			C.goal = nil
			C.goalKind = ""
			C.resync = nil
			C.atTargetSince = 0
			if C.shown[id] == nil then
				local now = os.clock()
				C.shown[id] = { pos = data.position, at = now, readyAt = now + CRYSTAL_SHOW_DELAY }
				C.takeQueue[#C.takeQueue + 1] = id
				log(string.format("Hunt: CrystalShow id=%s @%s ready in %.0fs", tostring(id), r0(data.position), CRYSTAL_SHOW_DELAY))
			end
		elseif kind == "CrystalHide" then
			if C.shown[data] then
				C.shown[data] = nil
				for i = #C.takeQueue, 1, -1 do
					if C.takeQueue[i] == data then
						table.remove(C.takeQueue, i)
					end
				end
				if C.awaitingTake == data then
					C.awaitingTake = nil
				end
				log("Hunt: CrystalHide " .. tostring(data))
			end
		elseif kind == "CrystalTaken" then
			local info = C.shown[data]
			if info then
				removeCandNear(info.pos)
				if C.target and flatDist(C.target.pos, info.pos) < 8 then
					C.target = nil
					C.atTargetSince = 0
				end
				if C.goal and flatDist(C.goal, info.pos) < 8 then
					C.goal = nil
					C.goalKind = ""
				end
			end
			C.shown[data] = nil
			for i = #C.takeQueue, 1, -1 do
				if C.takeQueue[i] == data then
					table.remove(C.takeQueue, i)
				end
			end
			if C.awaitingTake == data then
				C.awaitingTake = nil
			end
			C.resync = nil
			C.atTargetSince = 0
			log("Hunt: CrystalTaken " .. tostring(data) .. " (count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. ")")
		elseif kind == "CrystalStart" then
			C.huntActive = true
			C.stopped = false
			log("Hunt: CrystalStart")
		elseif kind == "CrystalStop" then
			C.huntActive = false
			C.stopped = true
			C.target = nil
			C.takeQueue = {}
			C.shown = {}
			C.awaitingTake = nil
			C.goal = nil
			C.goalKind = ""
			C.resync = nil
			log("Hunt: CrystalStop (count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. ")")
		elseif kind == "Hud" and type(data) == "table" and data.progress ~= nil and data.progress ~= "" then
			local prog = tostring(data.progress)
			if prog ~= C.lastProgress then
				C.lastProgress = prog
				local n, total, st = prog:match("Kristal%s+(%d+)/(%d+)%.%s*(.*)$")
				if n then
					local newN = tonumber(n) or C.count
					local newT = tonumber(total) or C.total
					local newSt = st or ""
					if newN ~= C.count or newSt ~= C.hudStatus then
						C.count = newN
						C.total = newT
						log("Hunt: HUD " .. tostring(C.count) .. "/" .. tostring(C.total) .. " [" .. newSt .. "]")
					end
					C.count = newN
					C.total = newT
					C.hudStatus = newSt
				else
					log("Hunt: HUD progress=" .. prog)
				end
			end
		elseif kind == "Toast" and type(data) == "string" then
			local n = data:match("Kristal es%s+(%d+)/(%d+)")
			if n and tonumber(n) and tonumber(n) > C.count then
				C.count = tonumber(n)
				log("Hunt: Toast count -> " .. tostring(C.count))
			end
		elseif kind == "Scene" and type(data) == "table" and data.key == "crystal_done" then
			C.done = true
			log("Hunt: Scene crystal_done")
		elseif kind == "Ch2" and type(data) == "table" then
			if tonumber(data.chapter or 0) == 2 and (tonumber(data.pieces) or 0) >= 4 then
				C.done = true
			end
		elseif kind == "NextSite" or kind == "Arrived" or kind == "Travel" then
			log("Hunt: " .. shortInfo(kind, data))
		end
	end)

	local function showDone()
		return C.done or Q.scenes["crystal_done"] or Q.crystalDone or huntDoneByHud()
	end

	local function stepToward(hrp, char, goal, stopDist)
		local now = os.clock()
		local dt = math.min(0.15, math.max(0.01, now - C.lastStep))
		C.lastStep = now
		local cur = hrp.Position
		local flat = Vector3.new(goal.X - cur.X, 0, goal.Z - cur.Z)
		local d = flat.Magnitude
		local sd = stopDist or 2.0
		if d <= sd then
			return true, d
		end
		local dir = flat.Unit
		local mv = math.min(d - sd * 0.5, CRYSTAL_WALK_SPEED * dt)
		if mv < 0.05 then
			return false, d
		end
		local nx = cur.X + dir.X * mv
		local nz = cur.Z + dir.Z * mv
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local res = workspace:Raycast(Vector3.new(nx, cur.Y + 20, nz), Vector3.new(0, -80, 0), params)
		local gy = res and res.Position.Y or (cur.Y - 3.5)
		local ny = gy + 3.5
		hrp.CFrame = CFrame.lookAt(Vector3.new(nx, ny, nz), Vector3.new(nx + dir.X * 6, ny, nz + dir.Z * 6))
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
		return false, d
	end

	-- Tunggu hunt benar-benar mulai (CrystalStart / HUD sudah menampilkan Kristal).
	local waitStart = os.clock()
	local lastWaitLog = 0
	while not showDone() and not C.huntActive and os.clock() - waitStart < 45 do
		if cooldownLeft() > 0 then
			waitCooldown()
		else
			local elapsed = os.clock() - waitStart
			local h = getHud()
			local n, total = h.progress:match("Kristal%s+(%d+)/(%d+)")
			if n then
				C.count = math.max(C.count, tonumber(n) or 0)
				C.total = tonumber(total) or C.total
				C.huntActive = true
				break
			end
			if elapsed - lastWaitLog >= 8 then
				lastWaitLog = elapsed
				log(string.format("Hunt: menunggu hunt dimulai (%.0fs) title=%s", elapsed, h.title))
			end
			task.wait(0.2)
		end
	end
	if C.huntActive then
		C.stopped = false
	end

	-- Resume: seed target waypoint dari state global kalau HUD masih menunjuk Kristal es.
	if C.huntActive and not C.target then
		local initTarget = nil
		if hud0.wpVisible and hud0.wp:find("Kristal") and typeof(Q.wpTargets["Kristal es"]) == "Vector3" then
			initTarget = Q.wpTargets["Kristal es"]
		elseif Q.currentWpName == "Kristal es" and typeof(Q.currentWpTarget) == "Vector3" then
			initTarget = Q.currentWpTarget
		end
		if initTarget then
			setTarget(initTarget, true)
			log("Hunt: seed target dari waypoint @" .. r0(initTarget))
		end
	end

	local lastSummaryLog = 0
	local deadline = os.clock() + 2400
	log("Hunt: loop mulai (active=" .. tostring(C.huntActive) .. " count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. ")")

	while not showDone() and os.clock() < deadline do
		local ok, err = pcall(function()
			local now = os.clock()
			local cdLeft = cooldownLeft()
			if cdLeft > 0 then
				local char0 = LocalPlayer.Character
				local hrp0 = char0 and char0:FindFirstChild("HumanoidRootPart")
				if hrp0 then
					hrp0.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
					hrp0.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
				end
				C.lastStep = now
				if now - C.lastCooldownLog >= 15 then
					C.lastCooldownLog = now
					log(string.format("Hunt: menunggu cooldown %.0fs (diam di tempat, awaiting=%s)", cdLeft, tostring(C.awaitingTake)))
				end
				task.wait(math.min(0.2, cdLeft))
				return
			end

			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not (hum and hrp) or hrp.Parent == nil or hum.Health <= 0 then
				C.lastStep = now
				task.wait(0.15)
				return
			end
			if hum.Sit then
				hum.Sit = false
				task.wait(0.05)
			end
			if not C.huntActive then
				C.lastStep = now
				if now - C.lastLog >= 8 then
					C.lastLog = now
					log("Hunt: menunggu CrystalStart (count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. ")")
				end
				task.wait(0.2)
				return
			end
			if C.count >= C.total then
				C.lastStep = now
				if now - lastSummaryLog >= 5 then
					lastSummaryLog = now
					log("Hunt: semua kristal terambil (" .. tostring(C.count) .. "/" .. tostring(C.total) .. "), menunggu crystal_done")
				end
				task.wait(0.15)
				return
			end

			-- FIX: prompt Ambil ada di dekat kita tapi CrystalShow terlewat
			if #C.takeQueue == 0 then
				local prompt = findAmbilPrompt(hrp.Position, 14)
				if prompt and (C.promptTries or 0) < 5 then
					if C.promptRef ~= prompt then
						C.promptRef = prompt
						C.promptTries = 0
						C.promptReadyAt = now + CRYSTAL_SHOW_DELAY
						log(string.format("Hunt: prompt Ambil tanpa CrystalShow, tunggu %.0fs", CRYSTAL_SHOW_DELAY))
					end
					hrp.AssemblyLinearVelocity = Vector3.zero
					C.lastStep = now
					if now >= C.promptReadyAt then
						C.promptTries = C.promptTries + 1
						C.takes = C.takes + 1
						nudge()
						pressPrompt(prompt)
						C.promptReadyAt = os.clock() + CRYSTAL_TAKE_RETRY
					else
						task.wait(0.15)
					end
					return
				elseif prompt and C.promptRef ~= prompt then
					C.promptTries = 0
				end
			end

			-- 1) Kristal yang sudah show / antre diambil
			if #C.takeQueue > 0 then
				local id = C.takeQueue[1]
				local cinfo = C.shown[id]
				if cinfo == nil then
					table.remove(C.takeQueue, 1)
					return
				end
				local fd = flatDist(hrp.Position, cinfo.pos)
				if fd > 3.0 then
					C.resync = nil
					C.atTargetSince = 0
					C.phase = "walk-shown"
					stepToward(hrp, char, cinfo.pos, 2.0)
					if now - C.lastLog >= 2 then
						C.lastLog = now
						log(string.format("Hunt: jalan ke shown #%s @%s sisa=%.0f", tostring(id), r0(cinfo.pos), fd))
					end
					return
				end
				C.phase = "at-shown"
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
				C.lastStep = now
				if C.awaitingTake == id then
					if now - C.awaitAt > CRYSTAL_TAKE_RETRY then
						C.awaitAt = now
						C.retries = C.retries + 1
						takeCrystal(id)
						log("Hunt: retry CrystalTake " .. tostring(id) .. " (#" .. tostring(C.retries) .. ")")
						task.wait(0.25)
					end
				elseif now >= cinfo.readyAt then
					C.awaitingTake = id
					C.awaitAt = now
					C.takes = C.takes + 1
					takeCrystal(id)
					log(string.format("Hunt: Fire CrystalTake %s (dist=%.1f, sejakShow=%.1fs)", tostring(id), fd, now - cinfo.at))
					task.wait(0.25)
				else
					if now - C.lastLog >= 4 then
						C.lastLog = now
						log(string.format("Hunt: diam di shown #%s, tunggu %.0fs lagi", tostring(id), cinfo.readyAt - now))
					end
					task.wait(math.min(0.15, cinfo.readyAt - now))
				end
				return
			end

			-- 2) Waypoint target (kristal terdekat saat Hangat)
			if C.target then
				local tpPos = C.target.pos
				local tkey = keyOf(tpPos)
				local fd = flatDist(hrp.Position, tpPos)
				if C.resync and C.resync.key == tkey then
					local dAway = flatDist(hrp.Position, C.resync.awayPos)
					if dAway > 3.0 and now - C.resync.at < 1.5 then
						C.phase = "resync-away"
						stepToward(hrp, char, C.resync.awayPos, 2.5)
						if now - C.lastLog >= 1 then
							C.lastLog = now
							log("Hunt: resync menjauh dari target, sisa=" .. string.format("%.0f", dAway))
						end
						return
					end
					C.resync = nil
					C.atTargetSince = 0
					C.lastStep = now
					C.target.at = now
					log("Hunt: resync selesai, balik ke target @" .. r0(tpPos))
					return
				end
				if now - C.target.at > CRYSTAL_WAYPOINT_STALE then
					C.checked[tkey] = now
					C.target = nil
					C.atTargetSince = 0
					C.resync = nil
					log("Hunt: target stale @" .. r0(tpPos) .. ", cek kandidat lain")
					return
				end
				if fd > 2.5 then
					C.phase = "walk-wp"
					stepToward(hrp, char, tpPos, 1.8)
					if now - C.lastLog >= 2.5 then
						C.lastLog = now
						log(string.format("Hunt: jalan ke waypoint @%s sisa=%.0f hud=%s", r0(tpPos), fd, C.hudStatus))
					end
					return
				end
				C.phase = "at-wp"
				hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
				C.lastStep = now
				if C.atTargetSince == 0 then
					C.atTargetSince = now
				end
				if now - C.atTargetSince > CRYSTAL_AT_TARGET_RESYNC then
					if now - C.target.at <= 3.0 then
						local dx = hrp.Position.X - tpPos.X
						local dz = hrp.Position.Z - tpPos.Z
						local m = math.sqrt(dx * dx + dz * dz)
						if m < 1 then
							dx, dz, m = 1, 0, 1
						end
						local away = Vector3.new(tpPos.X + dx / m * 55, tpPos.Y + 3.5, tpPos.Z + dz / m * 55)
						C.resync = { key = tkey, awayPos = away, at = now }
						C.atTargetSince = 0
						C.target.at = now
						log("Hunt: di target @" .. r0(tpPos) .. " tapi belum ada CrystalShow; resync menjauh 55 stud lalu balik")
					elseif now - C.target.at > CRYSTAL_WAYPOINT_STALE then
						C.checked[tkey] = now
						C.target = nil
						C.atTargetSince = 0
						log("Hunt: target stale @" .. r0(tpPos) .. " (waypoint berhenti), cek kandidat lain")
					end
					return
				end
				if now - C.lastLog >= 4 then
					C.lastLog = now
					log(string.format("Hunt: di waypoint @%s nunggu CrystalShow hud=%s", r0(tpPos), C.hudStatus))
				end
				return
			end

			-- 3) Goal kandidat / patroli
			if C.goal then
				local key = keyOf(C.goal)
				local fd = flatDist(hrp.Position, C.goal)
				local stopD = C.goalKind == "patrol" and 3.0 or 2.0
				if fd <= stopD then
					C.checked[key] = now
					if C.goalKind == "cand" then
						log("Hunt: sampai di kandidat @" .. r0(C.goal) .. " tapi belum ada waypoint/show; cek kandidat lain")
					end
					C.goal = nil
					C.goalKind = ""
					C.lastStep = now
					return
				end
				local maxT = math.max(12, (C.goalStartDist or 0) / 50 + 8)
				if now - C.goalAt > maxT then
					C.checked[key] = now
					log("Hunt: " .. C.goalKind .. " @" .. r0(C.goal) .. " timeout; cek titik lain")
					C.goal = nil
					C.goalKind = ""
					return
				end
				C.phase = C.goalKind == "patrol" and "patrol" or "walk-cand"
				stepToward(hrp, char, C.goal, stopD)
				if now - C.lastLog >= 3 then
					C.lastLog = now
					log(string.format("Hunt: %s ke @%s sisa=%.0f hud=%s", C.phase, r0(C.goal), fd, C.hudStatus))
				end
				return
			end

			-- 4) Pilih kandidat terdekat unchecked, lalu patroli grid
			local best, bestD = nearestCand(hrp.Position, now)
			if best then
				C.goal = best.pos
				C.goalKind = "cand"
				C.goalAt = now
				C.goalStartDist = bestD
				C.phase = "walk-cand"
				log(string.format("Hunt: pilih kandidat terdekat @%s (dist=%.0f)", r0(best.pos), bestD))
				C.lastStep = now
				return
			end
			local p = nextPatrolPoint(now, hrp.Position)
			if p then
				C.goal = p
				C.goalKind = "patrol"
				C.goalAt = now
				C.goalStartDist = flatDist(hrp.Position, p)
				C.phase = "patrol"
				log(string.format("Hunt: mulai patroli @%s (dist=%.0f)", r0(p), C.goalStartDist))
				C.lastStep = now
				return
			end
			C.checked = {}
			log("Hunt: semua titik sudah dicek, ulang patroli")
			task.wait(0.3)
		end)
		if not ok then
			log("Hunt loop err: " .. tostring(err))
			task.wait(0.3)
		end
		task.wait(0.06)
	end

	C.conn:Disconnect()
	local done = showDone()
	C.active = false
	log("Hunt selesai done=" .. tostring(done) .. " count=" .. tostring(C.count) .. "/" .. tostring(C.total) .. " teleports=" .. tostring(C.teleports) .. " takes=" .. tostring(C.takes) .. " retries=" .. tostring(C.retries))
	return done
end

-- ============================================================================
-- CHAPTER 2 - Step 6b: Snowman hunt (PonT) -> pecahan 5/5 (stage 8 lock)
-- ============================================================================
-- Alur live yang terverifikasi (driver snowAuto, run lama sukses 7 check):
--   * Setelah crystal_done -> auto ke Lapangan snowman; HUD masih "Kunci
--     penjara 4/5" tapi task "PonT itu snowman yang gemeteran...".
--   * Tiap snowman (SnowmanA/SnowmanB di workspace.SeasonalSnow.SnowmanField)
--     punya ProximityPrompt "Chapter2Prompt" -> HuntCheck(child).
--   * Salah: Toast "Cuma snowman biasa..." + event Frozen(2) -> tunggu beku
--     habis, jarak antar cek >= 3.2 dtk.
--   * PonT pindah: Toast "Ada yang pindah di antara snowman." -> reset daftar
--     checked lalu cek ulang dari yang terdekat.
--   * HuntShiver menandai snowman yang gemeteran -> prioritas cek.
--   * Benar: HuntStop + Scene laras_found {pieces=5} + HUD "Buka gerbang
--     penjara" (Ch2 stage 8 pieces 5).
--   * Anti-cheat Toast "Coba lagi N detik" -> diam sampai cooldown habis lalu
--     ulangi HuntCheck pada snowman yang sama.
local function runSnowmanHuntQuest()
	local h0 = getHud()
	if Q.scenes["laras_found"] or Q.snowmanDone or h0.title:find("Buka gerbang") or h0.title:find("5/5")
		or h0.chapter:find("Chapter 3") then
		log("Snowman hunt sudah lewat (title=" .. h0.title .. ")")
		return true
	end
	if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and (tonumber(Q.ch2.pieces) or 0) >= 5 then
		log("Snowman hunt sudah lewat (ch2 pieces=" .. tostring(Q.ch2.pieces) .. ")")
		return true
	end

	local MIN_GAP = 3.2
	local A = {
		active = true,
		done = false,
		success = false,
		huntStopped = false,
		field = nil,
		total = 0,
		checks = 0,
		wrong = 0,
		unknown = 0,
		teleports = 0,
		pindahCount = 0,
		checked = {},
		checkedCount = 0,
		current = nil,
		result = nil,
		pendingRetry = nil,
		shiver = nil,
		frozenUntil = 0,
		startedAt = os.clock(),
		conn = nil,
	}
	Q.snowman = A

	local function addLog(s)
		if #A.log < 400 then
			A.log[#A.log + 1] = string.format("%.1f %s", os.clock() - A.startedAt, s)
		end
	end
	A.log = {}

	local function isSnowmanPart(c)
		return c ~= nil and typeof(c) == "Instance" and c:IsA("BasePart")
			and (c.Name == "SnowmanA" or c.Name == "SnowmanB")
	end

	local function getField()
		local ss = workspace:FindFirstChild("SeasonalSnow")
		return ss and ss:FindFirstChild("SnowmanField") or nil
	end

	local function resetChecked(reason)
		for k in pairs(A.checked) do
			A.checked[k] = nil
		end
		A.checkedCount = 0
		log("Snow: reset daftar checked (" .. tostring(reason) .. ")")
	end

	local function frozenLeft()
		local v = A.frozenUntil - os.clock()
		return v > 0 and v or 0
	end

	local function huntDoneByHud()
		local h = getHud()
		if h.title:find("Buka gerbang") or h.title:find("5/5") or h.chapter:find("Chapter 3") then
			return true
		end
		if Q.scenes["laras_found"] or Q.snowmanDone then
			return true
		end
		if Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and (tonumber(Q.ch2.pieces) or 0) >= 5 then
			return true
		end
		return false
	end

	A.conn = ChristmasQuestRemote.OnClientEvent:Connect(function(kind, data)
		if kind == "Toast" and type(data) == "string" then
			local secs = data:match("Coba lagi%s+(%d+)%s+detik")
			if secs then
				if A.current ~= nil and A.result == nil then
					A.result = "cooldown"
				end
			elseif data:find("Cuma snowman biasa", 1, true) then
				if A.current ~= nil and A.result == nil then
					A.result = "wrong"
				end
			elseif data:find("Ada yang pindah", 1, true) then
				A.pindahCount = A.pindahCount + 1
				log("Snow: Toast PonT pindah -> reset checked")
				resetChecked("pindah")
			elseif data:find("Pecahan kunci penjara 5/5", 1, true) then
				A.success = true
				A.done = true
				log("Snow: Toast pecahan 5/5")
			end
		elseif kind == "Frozen" then
			local sec = tonumber(data) or 2
			local untilT = os.clock() + sec + 0.25
			if untilT > A.frozenUntil then
				A.frozenUntil = untilT
			end
			if A.current ~= nil and A.result == nil then
				A.result = "wrong"
			end
		elseif kind == "HuntShiver" then
			if isSnowmanPart(data) then
				local now = os.clock()
				local same = A.shiver and A.shiver.part == data
				A.shiver = { part = data, lastT = now, count = (same and A.shiver.count or 0) + 1 }
				if not same or now - (A.lastShiverLog or 0) > 2.5 then
					A.lastShiverLog = now
					log("Snow: HuntShiver " .. tostring(data) .. " @" .. string.format("%.0f,%.0f,%.0f", data.Position.X, data.Position.Y, data.Position.Z))
				end
			end
		elseif kind == "HuntStart" then
			A.huntStopped = false
			log("Snow: HuntStart")
		elseif kind == "HuntStop" then
			A.huntStopped = true
			log("Snow: HuntStop")
		elseif kind == "Scene" and type(data) == "table" then
			if data.key == "laras_found" then
				A.success = true
				A.done = true
				if A.current ~= nil and A.result == nil then
					A.result = "success"
				end
				log("Snow: Scene laras_found pieces=" .. tostring(data.pieces) .. " target=" .. tostring(data.target))
			end
		elseif kind == "Ch2" and type(data) == "table" then
			if tonumber(data.chapter or 0) == 2 and (tonumber(data.pieces) or 0) >= 5 then
				A.success = true
				A.done = true
			end
		end
	end)

	local function waitField(timeout)
		local deadline = os.clock() + (timeout or 15)
		while os.clock() < deadline do
			local sf = getField()
			if sf then
				local count, prompts = 0, 0
				for _, c in ipairs(sf:GetChildren()) do
					if isSnowmanPart(c) then
						count = count + 1
						if c:FindFirstChild("Chapter2Prompt") then
							prompts = prompts + 1
						end
					end
				end
				if count > 0 and prompts > 0 then
					A.field = sf
					A.total = count
					return sf
				end
			end
			task.wait(0.25)
		end
		return nil
	end

	local sf0 = waitField(15)
	if not sf0 then
		A.conn:Disconnect()
		A.active = false
		log("Snow: SnowmanField/prompt tidak ditemukan (title=" .. getHud().title .. ")")
		return huntDoneByHud()
	end
	log("Snow: mulai total=" .. tostring(A.total) .. " pos=" .. string.format("%.0f,%.0f,%.0f", getRoot().Position.X, getRoot().Position.Y, getRoot().Position.Z))

	local function pickUnchecked()
		local hrp = getRoot()
		if not hrp then
			return nil
		end
		local pp = hrp.Position
		local best, bestD = nil, math.huge
		for _, c in ipairs(sf0:GetChildren()) do
			if isSnowmanPart(c) and not A.checked[c] and c:FindFirstChild("Chapter2Prompt") then
				local d = flatDist(c.Position, pp)
				if d < bestD then
					bestD = d
					best = c
				end
			end
		end
		return best, bestD
	end

	local function doCheck(part, why)
		local c = part
		local hrp = getRoot()
		if not hrp then
			return false
		end
		local pp = hrp.Position
		local dir = Vector3.new(pp.X - c.Position.X, 0, pp.Z - c.Position.Z)
		if dir.Magnitude < 0.01 then
			dir = Vector3.new(0, 0, -1)
		end
		dir = dir.Unit
		local D = c.Size.X / 2 + 6
		local baseY = c.Position.Y - c.Size.Y / 2
		local dest = Vector3.new(c.Position.X + dir.X * D, baseY + 3.2, c.Position.Z + dir.Z * D)
		if flatDist(pp, c.Position) > D + 3 then
			glideChar(CFrame.new(dest))
			A.teleports = A.teleports + 1
			task.wait(0.45)
			hrp = getRoot()
			if not hrp then
				return false
			end
			if flatDist(hrp.Position, c.Position) > D + 4 then
				glideChar(CFrame.new(dest))
				task.wait(0.2)
				hrp = getRoot()
				if not hrp then
					return false
				end
			end
		end
		local prompt = c:FindFirstChild("Chapter2Prompt")
		if not prompt then
			addLog("check batal: prompt hilang " .. tostring(c))
			return false
		end
		local okE, en = pcall(function()
			return prompt.Enabled
		end)
		if okE and en == false then
			addLog("check batal: prompt disabled " .. tostring(c))
			return false
		end
		local okD, maxd = pcall(function()
			return prompt.MaxActivationDistance
		end)
		local dist = (hrp.Position - c.Position).Magnitude
		if okD and type(maxd) == "number" and dist > maxd + 2 then
			addLog(string.format("check batal: di luar jangkauan dist=%.1f maxd=%.1f", dist, maxd))
			return false
		end
		A.current = c
		A.result = nil
		A.checks = A.checks + 1
		log(string.format("Snow: CHECK #%d %s dist=%.0f why=%s", A.checks, tostring(c), dist, why))
		local okF, errF = pcall(fireproximityprompt, prompt)
		if not okF then
			addLog("fireproximityprompt gagal: " .. tostring(errF))
			A.checked[c] = true
			A.checkedCount = A.checkedCount + 1
			A.unknown = A.unknown + 1
			A.current = nil
			return false
		end
		local t0 = os.clock()
		while A.result == nil and os.clock() - t0 < 1.2 and A.active do
			if huntDoneByHud() then
				A.result = "success"
				break
			end
			task.wait(0.05)
		end
		local res = A.result
		if res == "wrong" then
			A.checked[c] = true
			A.checkedCount = A.checkedCount + 1
			A.wrong = A.wrong + 1
			log(string.format("Snow: WRONG %s #%d (salah=%d)", tostring(c), A.checks, A.wrong))
		elseif res == "cooldown" then
			A.pendingRetry = c
			log("Snow: cooldown anti-cheat -> retry snowman sama setelah cooldown")
		elseif res == "success" then
			log("Snow: SUCCESS " .. tostring(c))
		else
			A.checked[c] = true
			A.checkedCount = A.checkedCount + 1
			A.unknown = A.unknown + 1
			addLog("NO RESULT (dianggap tercek) " .. tostring(c))
		end
		A.current = nil
		return true
	end

	local deadline = os.clock() + 900
	local lastFire = 0
	local lastWaitLog = 0
	while not huntDoneByHud() and not A.huntStopped and os.clock() < deadline do
		local ok, err = pcall(function()
			local now = os.clock()
			local cdLeft = cooldownLeft()
			if cdLeft > 0 then
				local hrp0 = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				if hrp0 then
					hrp0.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				end
				if now - lastWaitLog >= 15 then
					lastWaitLog = now
					log(string.format("Snow: menunggu anti-cheat cooldown %.0fs (diam)", cdLeft))
				end
				task.wait(math.min(0.25, cdLeft))
				return
			end
			local fr = frozenLeft()
			if fr > 0 then
				task.wait(math.min(0.2, fr))
				return
			end
			if A.huntStopped then
				task.wait(0.1)
				return
			end
			if now - A.startedAt > 900 then
				log("Snow: TIMEOUT 900s")
				return
			end
			local hrp = getRoot()
			if not hrp or not hrp.Parent then
				task.wait(0.2)
				return
			end
			local part, why, isRetry = nil, "brute", false
			local pindahAtSelect = A.pindahCount
			if A.pendingRetry and A.pendingRetry.Parent == sf0 and A.pendingRetry:FindFirstChild("Chapter2Prompt") then
				part = A.pendingRetry
				why = "retry"
				isRetry = true
				A.pendingRetry = nil
			else
				local sh = A.shiver
				if sh and sh.part and sh.part.Parent == sf0 and not A.checked[sh.part]
					and (now - sh.lastT) <= 2.6 and sh.part:FindFirstChild("Chapter2Prompt")
					and now - lastFire >= 0.9 then
					part = sh.part
					why = "shiver#" .. tostring(sh.count)
				end
			end
			if not part then
				if now - lastFire < MIN_GAP then
					task.wait(math.min(0.2, MIN_GAP - (now - lastFire)))
					return
				end
				local d
				part, d = pickUnchecked()
				if not part then
					log("Snow: semua snowman sudah dicek salah -> reset checked dalam 2s")
					task.wait(2.0)
					resetChecked("all-wrong")
					return
				end
			end
			if part then
				local now2 = os.clock()
				local reqGap = isRetry and 2.5 or ((why:find("shiver")) and 0.6 or MIN_GAP)
				if now2 - lastFire < reqGap then
					task.wait(reqGap - (now2 - lastFire))
				end
				if cooldownLeft() > 0 or frozenLeft() > 0 then
					if isRetry then
						A.pendingRetry = part
					end
				elseif A.success or A.huntStopped or huntDoneByHud() then
					-- selesai
				elseif not part.Parent or not part:FindFirstChild("Chapter2Prompt") then
					addLog("skip: part/prompt hilang " .. tostring(part))
				elseif (why:find("shiver")) and A.pindahCount ~= pindahAtSelect then
					addLog("skip: target shiver keburu pindah " .. tostring(part))
				elseif not A.checked[part] or isRetry then
					doCheck(part, why)
					lastFire = os.clock()
				else
					addLog("skip: part sudah checked " .. tostring(part))
				end
			end
		end)
		if not ok then
			log("Snow loop err: " .. tostring(err))
			task.wait(0.3)
		end
		task.wait(0.05)
	end

	A.conn:Disconnect()
	local done = huntDoneByHud() or A.success
	if A.active and A.huntStopped and not done then
		task.wait(1.0)
		done = huntDoneByHud() or A.success
	end
	A.active = false
	A.done = done
	log("Snow selesai done=" .. tostring(done) .. " checks=" .. tostring(A.checks) .. " wrong=" .. tostring(A.wrong) .. " teleports=" .. tostring(A.teleports) .. " pindah=" .. tostring(A.pindahCount))
	return done
end

-- ============================================================================
-- CHAPTER 2 - Step 7: Finale (stage 8: lock InsertKey -> laras/5/5 -> portal -> Ending)
-- ============================================================================
-- Fakta dari decomp Chapter2Client:
--   * Stage 8: KeyLock.Lock punya ProximityPrompt "Chapter2Prompt" (hold 0.3,
--     maxdist 12) -> FireServer("ChristmasQuest","InsertKey").
--     Prompt portal ada di Portal.Surface -> FireServer("ChristmasQuest","Portal").
--   * Event server "Ending" memutar cutscene ending + kartu ch2_end (5 dtk).
--   * Event "Enter"/"Leave"/"Scene" (laras_found, ch2_end) menandai transisi.
-- Alur live (diverifikasi saat stage 8 tercapai):
--   * Setelah crystal_done -> auto travel ke area lock; HUD "Kunci penjara 4/5".
--   * Fire prompt lock -> (dialog/Scene laras_found/cutscene) -> HUD 5/5.
--   * Fire prompt portal -> Ending -> kartu selesai.
-- Anti-cheat: Toast cooldown -> diam di tempat, tunggu habis, fire ulang prompt
-- yang sama DI TEMPAT (tanpa teleport ulang).
local function findChapter2PromptKind(kind)
	local ch2 = getChapter2Folder()
	if not ch2 then
		return nil
	end
	for _, d in ipairs(ch2:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled and d.Name == "Chapter2Prompt" then
			local full = tostring(d.Parent and d.Parent:GetFullName() or "")
			if kind == "lock" and full:find("KeyLock", 1, true) then
				return d
			end
			if kind == "portal" and full:find("Portal", 1, true) then
				return d
			end
		end
	end
	return nil
end

local function promptWorldPos(p)
	if not p then
		return nil
	end
	local parent = p.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	end
	if parent then
		local b = parent:FindFirstChildWhichIsA("BasePart", true)
		if b then
			return b.Position
		end
	end
	return nil
end

local function runChapter2Finale()
	local F = {
		phase = "lock",
		lockTries = 0,
		portalTries = 0,
		done = false,
		lastFireAt = -10,
		lastPortalFireAt = -10,
		lastDialogAdv = 0,
		lastDialogKey = "",
		lockFinishedAt = nil,
		endingAt = nil,
	}
	Q.finale = F

	local function stageNo()
		return Q.ch2 and tonumber(Q.ch2.stage or 0) or 0
	end

	local function chapterNo()
		return Q.ch2 and tonumber(Q.ch2.chapter or 0) or 0
	end

	local function lockFinished()
		if chapterNo() >= 3 or stageNo() >= 9 then
			return true
		end
		if Q.scenes["ch2_end"] or Q.ending ~= nil then
			return true
		end
		-- FIX: laras_found / HUD 5/5 sudah muncul dari snowman hunt (step 6b), jadi
		-- bukan tanda gembok sudah dibuka. Selama prompt gembok masih aktif: belum.
		if findChapter2PromptKind("lock") then
			return false
		end
		-- prompt gembok hilang: selesai kalau sudah kita fire, atau portal sudah aktif (resume)
		return F.lockTries > 0 or findChapter2PromptKind("portal") ~= nil
	end

	local function endingSignal()
		return Q.ending ~= nil or Q.scenes["ch2_end"]
	end

	local h0 = getHud()
	log("Finale mulai: chapter=" .. h0.chapter .. " title=" .. h0.title .. " stage=" .. tostring(stageNo()))
	local deadline = os.clock() + 700
	local lastLog = 0

	while not F.done and os.clock() < deadline do
		local now = os.clock()
		local h = getHud()

		if endingSignal() and not F.endingAt then
			F.endingAt = now
			log("Finale: event Ending/Scene selesai diterima; menunggu cutscene + kartu")
		end
		if endingSignal() and F.endingAt and now - F.endingAt >= 9 then
			F.done = true
			log("Finale: selesai (Ending + 9s)")
			break
		end
		if h.chapter:find("Chapter 3") then
			F.done = true
			log("Finale: HUD Chapter 3 -> selesai")
			break
		end

		if cooldownLeft() > 0 then
			-- diam di tempat, jangan aksi apa pun sampai cooldown habis
			task.wait(math.min(0.25, cooldownLeft()))
		elseif isDialogOpen() then
			local gui = PlayerGui:FindFirstChild("NpcDialog")
			local txt = gui and gui:FindFirstChild("Text")
			local choices = gui and gui:FindFirstChild("Choices")
			local c1 = choices and choices:FindFirstChild("Choice1")
			local key = tostring(txt and txt.Text or "") .. "|" .. tostring(choices and choices.Visible and c1 and c1.Visible and c1.Text or "")
			if key ~= F.lastDialogKey then
				F.lastDialogKey = key
				log("Finale dialog: " .. key:sub(1, 160))
			end
			if now - F.lastDialogAdv >= 0.45 then
				F.lastDialogAdv = now
				if choices and choices.Visible and c1 and c1.Visible then
					clickButton(c1)
				else
					clickAdvance()
				end
			end
			task.wait(0.05)
		else
			clickSkipIfVisible()
			if F.phase == "lock" then
				if lockFinished() then
					F.phase = "portal"
					F.lockFinishedAt = now
					log("Finale: lock selesai (title=" .. h.title .. ", stage=" .. tostring(stageNo()) .. ") -> phase portal")
				else
					local p = findChapter2PromptKind("lock")
					if p then
						if now - F.lastFireAt >= 2.5 then
							local pos = promptWorldPos(p)
							local root = getRoot()
							if pos and root then
								if flatDist(root.Position, pos) > 6 then
									teleportTo(pos + Vector3.new(0, 3, 0))
									p = findChapter2PromptKind("lock")
									pos = p and promptWorldPos(p) or pos
								end
								if p and pos then
									F.lockTries = F.lockTries + 1
									F.lastFireAt = os.clock()
									fireproximityprompt(p)
									log(string.format("Finale: fire InsertKey #%d @ %s", F.lockTries, string.format("%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z)))
								end
							end
						end
					elseif now - lastLog >= 4 then
						lastLog = now
						log("Finale: menunggu prompt lock (title=" .. h.title .. ", stage=" .. tostring(stageNo()) .. ")")
					end
				end
			elseif F.phase == "portal" then
				if not endingSignal() then
					local p = findChapter2PromptKind("portal")
					if p and F.lockFinishedAt and (now - F.lockFinishedAt > 1.0) and now - F.lastPortalFireAt >= 3.0 then
						local pos = promptWorldPos(p)
						local root = getRoot()
						if pos and root then
							if flatDist(root.Position, pos) > 6 then
								teleportTo(pos + Vector3.new(0, 3, 0))
								p = findChapter2PromptKind("portal")
								pos = p and promptWorldPos(p) or pos
							end
							if p and pos then
								F.portalTries = F.portalTries + 1
								F.lastPortalFireAt = os.clock()
								fireproximityprompt(p)
								log(string.format("Finale: fire Portal #%d @ %s", F.portalTries, string.format("%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z)))
							end
						end
					elseif now - lastLog >= 4 then
						lastLog = now
						log("Finale: menunggu portal prompt (title=" .. h.title .. ", prompt=" .. tostring(p ~= nil) .. ")")
					end
				end
			end
		end
		task.wait(0.05)
	end

	local ok = F.done
	log("Finale selesai ok=" .. tostring(ok) .. " lockTries=" .. tostring(F.lockTries) .. " portalTries=" .. tostring(F.portalTries))
	return ok
end

-- ============================================================================
-- CHAPTER 3 - Boss Ondel-Ondel + post-win balikin hadiah ke Santa
-- ============================================================================
-- Fakta live (diverifikasi saat quest Chapter 3 tamat):
--   * Masuk fight: klien resmi memanggil BossFight.Remotes.Lobby:FireServer("Ready") di
--     playBossOpening/playRescue (setelah masuk lobby). Script teleport ke lingkaran lobby
--     BossLobby.Zone (-16705,1345.2,-9922), beri kesempatan trigger natural ~2s, lalu
--     fire Lobby Ready berkala sambil poll InBossFight=true (75s attempt pertama / 45s berikutnya).
--     Server set XmasOtherWorld=true, pindah ke arena, InBossFight=true.
--   * Remote BossFight.Remotes.Event: Attack(kind,data), Stagger(untilT),
--     Phase(phase,time), Cancel(), Result(win), Rescued(), Parried, PlayerHit,
--     HelperHit, BossHit, Retry. State attr di BossFight.State.
--   * Serangan: slam (radius 15), boulder (radius 9), sweep (lari keluar radius ~80),
--     storm (sembunyi di balik pilar, cover 7), doom (pilar kosong -> downed -> Rescued).
--   * Parry: BossFight.Remotes.Parry:FireServer() ~0.24s sebelum impact (cooldown 0.9s)
--     -> reflect + stagger 8s. Stagger: ChargeStart + ThrowRequest(power 1.0) ke kepala boss
--     setelah jeda 0.62s (nilai driver live yang menang; CHARGE_TIME klien 1.1s).
--   * Menang: Result(true) -> +-4.5s BossDefeated=true, BossQuest=done, InBossFight=nil,
--     HUD title "Balikin hadiahnya ke Santa", waypoint Santa, XmasOtherWorld=true.
--   * Post-win: reset character (XmasOtherWorld jadi nil, respawn di kota), Santa muncul di
--     Workspace.Event.Christmas.XMAS_SANTA; fire DialogPrompt -> 3x Return -> Scene ch3_gift
--     + Hud step=105 + Ch2 stage=10 -> cutscene hadiah (bisa di-skip "Lewati") -> "Chapter 3 selesai".
-- ============================================================================
local BOSS_CENTER = Vector3.new(-16872.1, 0, -10064.7)
local BOSS_LOBBY_POS = Vector3.new(-16705, 1345.2, -9922)
local BOSS_ALT_HIGH = 1392
local BOSS_ALT_PARRY = 1346.4
local BOSS_ALT_STORM = 1347.3
local BOSS_ALT_SNOW = 1349.9
local BOSS_PICKUP_Y = 1346.8
local BOSS_CHARGE_WAIT = 0.62
local BOSS_FIGHT_BUDGET = 625
local SANTA_FALLBACK_POS = Vector3.new(2573.9, 3.1, -2491.9)
local BOSS_PILES = {
	{ x = -16893.2, z = -10114.4 },
	{ x = -16839.6, z = -10107.8 },
	{ x = -16818.5, z = -10058.1 },
	{ x = -16904.6, z = -10021.5 },
	{ x = -16851.0, z = -10015.0 },
	{ x = -16925.7, z = -10071.2 },
}

local function ch3Flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function ch3BossRemote()
	local cd = ReplicatedStorage:FindFirstChild("CDID_ChristmasEvent")
	local bf = cd and cd:FindFirstChild("BossFight")
	if not bf then
		return nil
	end
	local remotes = bf:FindFirstChild("Remotes")
	return {
		folder = bf,
		event = remotes and remotes:FindFirstChild("Event"),
		parry = remotes and remotes:FindFirstChild("Parry"),
		lobby = remotes and remotes:FindFirstChild("Lobby"),
		state = bf:FindFirstChild("State"),
	}
end

local function ch3ClampBox(x, z)
	return math.clamp(x, -16935, -16809), math.clamp(z, -10128, -10001)
end

-- Cari titik lantai di luar radius serangan (kotak arena, maks radius 66 dari center).
local function ch3BestCandidate(centerPos, minDist, cur)
	local best, bestScore = nil, math.huge
	for ri = 1, 6 do
		local rr = minDist + (ri - 1) * 4
		for ai = 0, 23 do
			local ang = ai * math.pi / 12
			local cx, cz = ch3ClampBox(centerPos.X + math.cos(ang) * rr, centerPos.Z + math.sin(ang) * rr)
			local cand = Vector3.new(cx, 0, cz)
			local d = (cand - ch3Flat(centerPos)).Magnitude
			if d >= minDist then
				local cr = (cand - BOSS_CENTER).Magnitude
				if cr <= 66 then
					local score = (cand - ch3Flat(cur)).Magnitude + cr * 0.3
					if score < bestScore then
						bestScore = score
						best = cand
					end
				end
			end
		end
	end
	if not best then
		local corners = {
			Vector3.new(-16935, 0, -10128),
			Vector3.new(-16809, 0, -10128),
			Vector3.new(-16935, 0, -10001),
			Vector3.new(-16809, 0, -10001),
		}
		local bd = -1
		for _, c in ipairs(corners) do
			local d = (c - ch3Flat(centerPos)).Magnitude
			if d > bd then
				bd = d
				best = c
			end
		end
	end
	return best
end

local function ch3NearestPile(pos)
	local best, bd = nil, math.huge
	for _, p in ipairs(BOSS_PILES) do
		local dx = p.x - pos.X
		local dz = p.z - pos.Z
		local d = dx * dx + dz * dz
		if d < bd then
			bd = d
			best = p
		end
	end
	return best
end

local function ch3BossHeadPos(bf)
	local model = workspace:FindFirstChild("BossFightModel")
	local head = model and model:FindFirstChild("Head", true)
	if head and head:IsA("Bone") then
		return head.TransformedWorldCFrame.Position + Vector3.new(0, 3, 0)
	end
	local st = bf and bf.state
	local p = st and (st:GetAttribute("P1") or st:GetAttribute("P0"))
	if typeof(p) == "Vector3" then
		return p + Vector3.new(0, 24.5, 0)
	end
	return nil
end

-- True kalau boss sudah dikalahkan (atau HUD sudah minta balikin hadiah ke Santa).
local function ch3BossDefeated()
	if LocalPlayer:GetAttribute("BossDefeated") == true then
		return true
	end
	if LocalPlayer:GetAttribute("BossQuest") == "done" and LocalPlayer:GetAttribute("InBossFight") ~= true then
		return true
	end
	local h = getHud()
	if h.title:find("Balikin hadiah") then
		return true
	end
	return false
end

-- True kalau seluruh quest Chapter 3 sudah tamat (sampai Santa + hadiah).
local function chapter3Completed()
	if Q.ch3Gift or Q.scenes["ch3_gift"] then
		return true
	end
	local step = tonumber(Q.hudStep)
	if step and step >= 105 then
		return true
	end
	-- FIX: setelah menang, HUD kosong sesaat bukan berarti tamat (Santa belum)
	if not Q.santaPending and LocalPlayer:GetAttribute("BossDefeated") == true and LocalPlayer:GetAttribute("BossQuest") == "done" then
		local h = getHud()
		if LocalPlayer:GetAttribute("InBossFight") ~= true and h.title == "" and (not h.wpVisible or h.wp == "") then
			return true
		end
	end
	if Q.ch2 and tonumber(Q.ch2.chapter or 0) >= 3 and tonumber(Q.ch2.stage or 0) >= 10 then
		if LocalPlayer:GetAttribute("BossDefeated") == true or Q.ch3Gift or (step and step >= 105) then
			return true
		end
	end
	return false
end

local function ch3LobbyPos()
	local snow = workspace:FindFirstChild("SeasonalSnow")
	local bp = snow and snow:FindFirstChild("BossPrison")
	local bl = bp and bp:FindFirstChild("BossLobby")
	local zone = bl and bl:FindFirstChild("Zone")
	if zone and zone:IsA("BasePart") then
		return Vector3.new(zone.Position.X, zone.Position.Y + 1.6, zone.Position.Z)
	end
	return BOSS_LOBBY_POS
end

local function ch3TeleportRaw(pos)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		local ok, root = pcall(getRoot)
		if ok then
			hrp = root
		end
	end
	if not hrp then
		return false
	end
	glideChar(CFrame.new(pos))
	hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	return true
end

-- Teleport ke lobby circle lalu tunggu server mulai fight (InBossFight=true).
-- lobbyRemote = BossFight.Remotes.Lobby (opsional). Klien resmi memanggil
-- Lobby:FireServer("Ready") di playBossOpening/playRescue buat minta server mulai/restart
-- fight; kalau trigger natural belum jalan dalam ~2s, script fire Ready berkala (tiap 2s)
-- sambil tetap di lobby. Tanpa remote: tetap poll seperti biasa.
local function ch3EnterBossFight(waitSeconds, lobbyRemote)
	local deadline = os.clock() + (waitSeconds or 75)
	local startedAt = os.clock()
	local lastTele = -10
	local lastReassert = -10
	local lastLog = -10
	local lastReady = nil
	local readyCount = 0
	while os.clock() < deadline and not Q.stopAll do
		if LocalPlayer:GetAttribute("InBossFight") == true then
			return true
		end
		if ch3BossDefeated() or chapter3Completed() then
			return false
		end
		if cooldownLeft() > 0 then
			task.wait(math.min(0.3, cooldownLeft()))
		end
		-- Skip cutscene yang masih jalan (ending Ch2 / ch3_open / ch3_rescue) supaya tidak menghalangi.
		clickSkipIfVisible()
		local lobby = ch3LobbyPos()
		local now = os.clock()
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local nearLobby = hrp and ch3Flat(hrp.Position - lobby).Magnitude <= 3
		if (not nearLobby) and now - lastTele >= 1.0 then
			lastTele = now
			lastReassert = now
			ch3TeleportRaw(lobby)
		elseif nearLobby and now - lastReassert >= 2.5 then
			-- re-assert berkala: jaga tetap di tengah lobby (jaga-jaga kesenggol/knockback)
			lastReassert = now
			ch3TeleportRaw(lobby)
		end
		if lobbyRemote and now - startedAt >= 2.0 and (not lastReady or now - lastReady >= 2.0) then
			local ok, err = pcall(function()
				lobbyRemote:FireServer("Ready")
			end)
			lastReady = now
			readyCount = readyCount + 1
			if not ok then
				log("Ch3: Lobby Ready gagal (" .. tostring(err) .. "); lanjut poll biasa")
				lobbyRemote = nil
			elseif readyCount <= 2 or readyCount % 5 == 0 then
				log("Ch3: kirim Lobby Ready #" .. tostring(readyCount) .. " (tunggu InBossFight)")
			end
		end
		if now - lastLog >= 10 then
			lastLog = now
			log(string.format("Ch3: tunggu boss fight mulai di lobby (%.0f,%.0f,%.0f) | XmasOtherWorld=%s InBossFight=%s BossQuest=%s | readySent=%d",
				lobby.X, lobby.Y, lobby.Z,
				tostring(LocalPlayer:GetAttribute("XmasOtherWorld")),
				tostring(LocalPlayer:GetAttribute("InBossFight")),
				tostring(LocalPlayer:GetAttribute("BossQuest")),
				readyCount))
		end
		task.wait(0.2)
	end
	return LocalPlayer:GetAttribute("InBossFight") == true
end

local function ch3StatsLine(st)
	if type(st) ~= "table" then
		return ""
	end
	return string.format("attacks=%d dodges=%d parryFire=%d parried=%d hit=%d throws=%d throwRejected=%d pickups=%d staggers=%d phases=%d rescued=%d helperHits=%d",
		st.attacks or 0, st.dodges or 0, st.parryFired or 0, st.parried or 0, st.playerHits or 0,
		st.throws or 0, st.throwRejected or 0, st.pickups or 0, st.staggers or 0, st.phases or 0,
		st.rescued or 0, st.helperHits or 0)
end

-- Satu percobaan fight penuh (sampai Result(true/false) atau timeout budget).
-- Gabungan driver live yang terbukti: hover RenderStepped, dodge/parry plan, snowball pickup/throw.
local function ch3RunFightAttempt(bf, budget)
	local S = {
		active = true,
		fightStartAt = os.clock(),
		hover = { on = true, pos = nil, orbit = nil },
		alt = BOSS_ALT_HIGH,
		piles = BOSS_PILES,
		pickupGap = 1.03,
		chargeWait = BOSS_CHARGE_WAIT,
		throwGap = 0.33,
		busyUntil = 0,
		staggerUntil = 0,
		nextPickupAt = 0,
		nextChargeAt = 0,
		charging = false,
		chargeAt = 0,
		pending = nil,
		plan = nil,
		attempts = 0,
		phase = 1,
		result = nil,
		resultAt = nil,
		throwDisabled = false,
		throwTrack = nil,
		stats = {
			attacks = 0, dodges = 0, slams = 0, boulders = 0, sweeps = 0, storms = 0, dooms = 0,
			parryFired = 0, parried = 0, playerHits = 0, charges = 0, throws = 0, throwRejected = 0,
			pickups = 0, staggers = 0, rescued = 0, helperHits = 0, phases = 0, bossHits = 0,
		},
		events = {},
	}
	Q.boss = S
	local hover = S.hover

	local function addEvent(s)
		S.events[#S.events + 1] = string.format("%.2f %s", os.clock() - S.fightStartAt, s)
		if #S.events > 240 then
			table.remove(S.events, 1)
		end
	end

	local function setHoverPos(p, alt)
		hover.orbit = nil
		hover.pos = Vector3.new(p.X, alt, p.Z)
		hover.on = true
	end

	local function curPos()
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		return hrp and hrp.Position or Vector3.new(-16860, 0, -10055)
	end

	local function handleAttack(kind, data)
		if type(data) ~= "table" then
			addEvent("ATTACK " .. tostring(kind) .. " tanpa data")
			return
		end
		local now = os.clock()
		local srv = workspace:GetServerTimeNow()
		local impact = data.impact or srv
		local tt = impact - srv
		S.stats.attacks = S.stats.attacks + 1
		local bu = now + math.max(0, tt) + 0.35
		if bu > S.busyUntil then
			S.busyUntil = bu
		end
		S.pending = nil
		S.charging = false

		local cur = curPos()
		local pos = data.position
		if kind == "boulder" or kind == "slam" then
			if typeof(pos) == "Vector3" then
				local rad = data.radius or 10
				local cand = ch3BestCandidate(pos, rad + 6, cur)
				setHoverPos(cand, BOSS_ALT_HIGH)
				if kind == "boulder" then
					S.stats.boulders = S.stats.boulders + 1
				else
					S.stats.slams = S.stats.slams + 1
				end
				S.stats.dodges = S.stats.dodges + 1
				addEvent(string.format("ATTACK %s pos=(%.1f,%.1f) rad=%.0f tt=%.2f -> dodge (%.1f,%.1f)", kind, pos.X, pos.Z, rad, tt, cand.X, cand.Z))
				if tt > 0.45 then
					S.attempts = S.attempts + 1
					S.plan = { id = S.attempts, kind = kind, pos = pos, impact = impact, radius = rad, moved = false, fired = false }
					addEvent(string.format("PARRY plan #%d %s impact_in=%.2fs", S.attempts, kind, tt))
				else
					S.plan = nil
				end
			else
				addEvent("ATTACK " .. kind .. " tanpa posisi")
			end
		elseif kind == "sweep" then
			S.plan = nil
			S.stats.sweeps = S.stats.sweeps + 1
			if typeof(pos) == "Vector3" then
				local cand = ch3BestCandidate(pos, 80, cur)
				setHoverPos(cand, BOSS_ALT_HIGH)
				S.stats.dodges = S.stats.dodges + 1
				addEvent(string.format("ATTACK sweep pos=(%.1f,%.1f) tt=%.2f -> dodge (%.1f,%.1f)", pos.X, pos.Z, tt, cand.X, cand.Z))
			end
		elseif kind == "storm" or kind == "doom" then
			S.plan = nil
			if kind == "doom" then
				S.stats.dooms = S.stats.dooms + 1
			else
				S.stats.storms = S.stats.storms + 1
			end
			local pillars = data.pillars or {}
			if #pillars > 0 then
				local bestP, bd = nil, math.huge
				for _, p in ipairs(pillars) do
					local d = (ch3Flat(p) - ch3Flat(cur)).Magnitude
					if d < bd then
						bd = d
						bestP = p
					end
				end
				local pillarFlat = Vector3.new(bestP.X, 0, bestP.Z)
				local centerFlat = ch3Flat(typeof(pos) == "Vector3" and pos or BOSS_CENTER)
				local outDir = pillarFlat - centerFlat
				if outDir.Magnitude < 1 then
					outDir = pillarFlat - BOSS_CENTER
				end
				outDir = outDir.Magnitude > 0.01 and outDir.Unit or Vector3.new(0, 0, 1)
				local cand = Vector3.new(bestP.X + outDir.X * 6.55, 0, bestP.Z + outDir.Z * 6.55)
				setHoverPos(cand, BOSS_ALT_STORM)
				S.stats.dodges = S.stats.dodges + 1
				addEvent(string.format("ATTACK %s tt=%.2f -> hide pilar (%.1f,%.1f) pos=(%.1f,%.1f)", kind, tt, bestP.X, bestP.Z, cand.X, cand.Z))
			else
				addEvent(string.format("ATTACK %s tt=%.2f -> tanpa pilar (doom, tidak bisa hide)", kind, tt))
			end
		else
			addEvent("ATTACK unknown " .. tostring(kind))
		end
	end

	local evConn = bf.event.OnClientEvent:Connect(function(kind, arg1, arg2)
		local ok, err = pcall(function()
			local now = os.clock()
			local srv = workspace:GetServerTimeNow()
			if kind == "Attack" then
				handleAttack(arg1, arg2)
			elseif kind == "Stagger" then
				local t = (type(arg1) == "number" and arg1) or (srv + 8)
				if t > S.staggerUntil then
					S.staggerUntil = t
				end
				S.busyUntil = 0
				S.charging = false
				S.pending = nil
				S.plan = nil
				S.nextChargeAt = 0
				S.stats.staggers = S.stats.staggers + 1
				addEvent(string.format("Stagger window %.2fs", t - srv))
			elseif kind == "Phase" then
				S.phase = arg1
				S.plan = nil
				S.charging = false
				S.pending = nil
				S.busyUntil = now + 2.6
				S.stats.phases = S.stats.phases + 1
				addEvent("Phase " .. tostring(arg1) .. " (roar 2.6s)")
			elseif kind == "Cancel" then
				S.plan = nil
				S.charging = false
				S.pending = nil
				addEvent("Cancel")
			elseif kind == "Result" then
				S.result = (arg1 == true) and "win" or "lose"
				S.resultAt = now
				S.plan = nil
				S.charging = false
				S.pending = nil
				addEvent("Result win=" .. tostring(arg1))
			elseif kind == "Parried" then
				S.stats.parried = S.stats.parried + 1
				addEvent("Parried " .. tostring(arg1))
			elseif kind == "PlayerHit" then
				S.stats.playerHits = S.stats.playerHits + 1
				addEvent("PlayerHit")
			elseif kind == "Rescued" then
				S.stats.rescued = S.stats.rescued + 1
				addEvent("Rescued")
			elseif kind == "HelperHit" then
				S.stats.helperHits = S.stats.helperHits + 1
			elseif kind == "BossHit" then
				S.stats.bossHits = S.stats.bossHits + 1
			elseif kind == "Retry" then
				addEvent("Retry")
			end
		end)
		if not ok then
			addEvent("ERR event " .. tostring(err))
		end
	end)

	local renderConn = RunService.RenderStepped:Connect(function(dt)
		if not S.active then
			return
		end
		local H = S.hover
		if not H.on or not H.pos then
			return
		end
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		-- FIX: dodge juga digeser maksimal TWEEN_SPEED, bukan snap
		local delta = H.pos - hrp.Position
		if delta.Magnitude > 0.05 then
			local step = TWEEN_SPEED * math.min(dt, 0.1)
			if delta.Magnitude > step then
				hrp.CFrame = CFrame.new(hrp.Position + delta.Unit * step)
			else
				hrp.CFrame = CFrame.new(H.pos)
			end
		end
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		hrp.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	end)

	local hbConn = RunService.Heartbeat:Connect(function()
		if not S.active then
			return
		end
		local now = os.clock()
		local srv = workspace:GetServerTimeNow()

		-- 1) Parry plan (move ke posisi aman dekat impact, fire Parry 0.24s sebelum impact)
		local plan = S.plan
		if plan then
			if not plan.moved and srv >= plan.impact - 0.55 then
				plan.moved = true
				local cur = curPos()
				local dir = Vector3.new(cur.X - plan.pos.X, 0, cur.Z - plan.pos.Z)
				if dir.Magnitude > 0.1 then
					dir = dir.Unit
				else
					dir = Vector3.new(0, 0, 1)
				end
				local off = math.min(4, plan.radius * 0.4)
				setHoverPos(Vector3.new(plan.pos.X + dir.X * off, 0, plan.pos.Z + dir.Z * off), BOSS_ALT_PARRY)
				addEvent(string.format("PARRY #%d MOVE (%.1f,%.1f,%.1f)", plan.id, hover.pos.X, hover.pos.Y, hover.pos.Z))
			end
			if plan.moved and not plan.fired and srv >= plan.impact - 0.24 then
				plan.fired = true
				local ok, err = pcall(function()
					bf.parry:FireServer()
				end)
				S.stats.parryFired = S.stats.parryFired + 1
				addEvent(string.format("PARRY #%d FIRE dt=%.3f ok=%s %s", plan.id, srv - plan.impact, tostring(ok), ok and "" or tostring(err)))
			end
			if plan.fired and srv >= plan.impact + 0.35 then
				S.plan = nil
			end
		end

		if S.result ~= nil then
			return
		end
		if LocalPlayer:GetAttribute("InBossFight") ~= true then
			return
		end

		-- 2) Deteksi ThrowRequest ditolak server (Snowballs & Tool tidak turun setelah ~0.8s)
		local track = S.throwTrack
		if track then
			if now - track.at >= 0.8 then
				local snowNow = LocalPlayer:GetAttribute("Snowballs") or 0
				local toolsNow = snowballToolCount()
				if snowNow >= track.snowBefore and toolsNow >= (track.toolsBefore or 0) then
					S.throwDisabled = true
					S.stats.throwRejected = S.stats.throwRejected + 1
					addEvent("THROW ditolak server (Snowballs tetap " .. tostring(snowNow) .. ", tools=" .. tostring(toolsNow) .. ") -> andalkan parry/helper")
				end
				S.throwTrack = nil
			end
		end

		-- Atribut Snowballs bisa basi tanpa Tool Snowball -> cek jumlah Tool.
		local snow = LocalPlayer:GetAttribute("Snowballs") or 0
		local tools = snowballToolCount()

		-- 3) Release charge saat stagger
		if S.charging then
			if now - S.chargeAt >= S.chargeWait then
				S.charging = false
				if srv < S.staggerUntil - 0.15 and tools > 0 and not S.throwDisabled then
					local target = ch3BossHeadPos(bf)
					if target then
						local ok, err = pcall(function()
							ThrowRequest:FireServer(target, 1.0)
						end)
						S.stats.throws = S.stats.throws + 1
						S.nextChargeAt = now + S.throwGap
						S.throwTrack = { throwNo = S.stats.throws, at = now, snowBefore = snow, toolsBefore = tools }
						addEvent(string.format("THROW #%d target=(%.1f,%.1f,%.1f) ok=%s %s", S.stats.throws, target.X, target.Y, target.Z, tostring(ok), ok and "" or tostring(err)))
					else
						S.nextChargeAt = now + 0.1
						addEvent("THROW skip: target kepala tidak ketemu")
					end
				else
					S.nextChargeAt = now + 0.1
					addEvent("CHARGE abort (stagger habis / snow habis / throwDisabled)")
				end
			end
			return
		end

		-- 4) Sedang ada serangan: jangan pickup
		if now < S.busyUntil then
			S.pending = nil
			return
		end

		-- 5) Stagger window: ChargeStart + ThrowRequest ke kepala boss
		if srv < S.staggerUntil - 0.45 then
			S.pending = nil
			if tools > 0 and not S.throwDisabled and now >= S.nextChargeAt then
				local ok, err = pcall(function()
					ChargeStart:FireServer()
				end)
				S.charging = true
				S.chargeAt = now
				S.stats.charges = S.stats.charges + 1
				if not ok then
					addEvent("CHARGE err " .. tostring(err))
				end
			end
			return
		end

		-- 6) Normal: pickup snowball di pile terdekat (cek jumlah Tool, atribut bisa basi)
		-- FIX: tunggu cek throwTrack selesai; pickup < 0.8s setelah throw bikin jumlah
		-- snowball naik lagi dan dikira "THROW ditolak" (throwDisabled permanen).
		if tools >= 5 or S.throwTrack then
			S.pending = nil
			return
		end
		if S.pending then
			local p = S.pending
			setHoverPos(Vector3.new(p.x, 0, p.z), BOSS_ALT_SNOW)
			if now >= p.readyAt and now >= S.nextPickupAt and (curPos() - hover.pos).Magnitude < 2 then
				local surface = Vector3.new(p.x, BOSS_PICKUP_Y, p.z)
				local ok, err = pcall(function()
					PickupRequest:FireServer(surface)
				end)
				S.pending = nil
				S.nextPickupAt = now + S.pickupGap
				S.stats.pickups = S.stats.pickups + 1
				if not ok then
					addEvent("PICKUP err " .. tostring(err))
				end
			end
			return
		end
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if now >= S.nextPickupAt and hrp then
			local p = ch3NearestPile(hrp.Position)
			S.pending = { x = p.x, z = p.z, readyAt = now + 0.09 }
			setHoverPos(Vector3.new(p.x, 0, p.z), BOSS_ALT_SNOW)
		end
	end)

	-- Loop utama attempt
	local deadline = S.fightStartAt + (budget or BOSS_FIGHT_BUDGET)
	local lastStatus = S.fightStartAt
	local sawInFightAt = nil
	while S.active and os.clock() < deadline and not Q.stopAll do
		local now = os.clock()
		-- Skip cutscene yang muncul saat fight (intro / rescue / outro) supaya tidak menghalangi.
		clickSkipIfVisible()
		if LocalPlayer:GetAttribute("InBossFight") == true then
			sawInFightAt = sawInFightAt or now
		end
		if S.result ~= nil then
			break
		end
		if sawInFightAt and (now - sawInFightAt) > 2.0 and LocalPlayer:GetAttribute("InBossFight") ~= true then
			addEvent("InBossFight hilang tanpa Result")
			break
		end
		if now - lastStatus >= 8 then
			lastStatus = now
			addEvent(string.format("STATUS t=%.0fs BossHP=%s snow=%s phase=%s result=%s",
				now - S.fightStartAt, tostring(LocalPlayer:GetAttribute("BossHP")),
				tostring(LocalPlayer:GetAttribute("Snowballs")), tostring(S.phase), tostring(S.result)))
		end
		task.wait(0.15)
	end

	S.active = false
	S.hover.on = false
	S.hover.pos = nil
	pcall(function() evConn:Disconnect() end)
	pcall(function() hbConn:Disconnect() end)
	pcall(function() renderConn:Disconnect() end)

	local outcome = S.result
	if outcome == nil then
		outcome = "timeout"
		addEvent("attempt selesai tanpa Result (timeout/menyimpang)")
	end
	addEvent("ATTEMPT selesai outcome=" .. tostring(outcome) .. " | " .. ch3StatsLine(S.stats))
	log("Boss attempt: outcome=" .. tostring(outcome) .. " " .. ch3StatsLine(S.stats))
	Q.lastBossStats = S.stats
	Q.lastBossEvents = S.events
	return outcome, S.events
end

local function runBossFightQuest()
	Q.ch3 = Q.ch3 or {}
	Q.ch3.phase = "boss"
	if chapter3Completed() then
		log("Ch3 Boss: quest sudah tamat")
		return true, "done"
	end
	if ch3BossDefeated() then
		log("Ch3 Boss: boss sudah dikalahkan (lanjut ke Santa)")
		return true, "defeated"
	end
	local bf = nil
	waitFor(function()
		bf = ch3BossRemote()
		return bf ~= nil and bf.event ~= nil and bf.parry ~= nil
	end, 15, 0.25)
	if not bf or not bf.event or not bf.parry then
		log("Ch3 Boss: remote BossFight (Event/Parry) tidak ditemukan; batal")
		return false, "error"
	end

	local MAX_ATTEMPTS = 5
	for attemptNo = 1, MAX_ATTEMPTS do
		if Q.stopAll then
			break
		end
		if chapter3Completed() then
			return true, "done"
		end
		if ch3BossDefeated() then
			return true, "defeated"
		end
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		if LocalPlayer:GetAttribute("InBossFight") ~= true then
			log(string.format("Ch3 Boss: masuk lobby (percobaan %d/%d)", attemptNo, MAX_ATTEMPTS))
			local entered = ch3EnterBossFight(attemptNo == 1 and 75 or 45, bf.lobby)
			if not entered then
				if chapter3Completed() or ch3BossDefeated() then
					return true, "done"
				end
				log("Ch3 Boss: lobby belum memicu fight (timeout); coba lagi")
			end
		end
		if LocalPlayer:GetAttribute("InBossFight") == true then
			log("Ch3 Boss: fight aktif (InBossFight=true) -> jalankan controller")
			local outcome = ch3RunFightAttempt(bf, BOSS_FIGHT_BUDGET)
			if outcome == "win" then
				Q.santaPending = true
				waitFor(function()
					return LocalPlayer:GetAttribute("BossDefeated") == true
						or LocalPlayer:GetAttribute("BossQuest") == "done"
						or getHud().title:find("Balikin hadiah") ~= nil
				end, 15, 0.25)
				if ch3BossDefeated() then
					log("Ch3 Boss: MENANG (BossDefeated=true)")
					return true, "defeated"
				end
				log("Ch3 Boss: Result(true) tapi BossDefeated belum terlihat; lanjut cek HUD")
			else
				log("Ch3 Boss: attempt gagal (" .. tostring(outcome) .. "); tunggu outro selesai")
				waitFor(function()
					return LocalPlayer:GetAttribute("InBossFight") ~= true
				end, 25, 0.25)
				if chapter3Completed() or ch3BossDefeated() then
					return true, "defeated"
				end
			end
		else
			task.wait(0.5)
		end
	end
	if chapter3Completed() or ch3BossDefeated() then
		return true, "defeated"
	end
	log("Ch3 Boss: semua attempt gagal")
	return false, "failed"
end

-- Reset character (mati -> respawn) buat keluar dari otherworld. True kalau XmasOtherWorld jadi nil.
local function ch3ResetCharacter()
	for try = 1, 3 do
		local lp = LocalPlayer
		local char = lp.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum then
			local ok, c = pcall(function()
				return lp.Character or lp.CharacterAdded:Wait()
			end)
			hum = ok and c and c:FindFirstChildOfClass("Humanoid") or nil
		end
		local added = false
		local conn = lp.CharacterAdded:Connect(function()
			added = true
		end)
		if hum then
			pcall(function()
				hum.PlatformStand = false
				hum.Sit = false
				hum.Health = 0
			end)
		end
		local t0 = os.clock()
		while not added and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		pcall(function() conn:Disconnect() end)
		if added then
			task.wait(2.5)
			if lp:GetAttribute("XmasOtherWorld") == nil then
				return true
			end
			waitFor(function()
				return lp:GetAttribute("XmasOtherWorld") == nil
			end, 3, 0.2)
			if lp:GetAttribute("XmasOtherWorld") == nil then
				return true
			end
		end
		log("Ch3 reset: percobaan " .. tostring(try) .. " belum keluar otherworld (respawned=" .. tostring(added) .. "); ulangi")
		task.wait(1.0)
	end
	return LocalPlayer:GetAttribute("XmasOtherWorld") ~= true
end

-- Teleport ke Santa di kota lalu selesaikan dialog (3x Return) sampai Scene ch3_gift masuk.
-- FIX: posisi Santa diambil dari waypoint game; koordinat hardcode cuma cadangan.
local function ch3SantaPos()
	if Q.currentWpName == "Santa" and typeof(Q.currentWpTarget) == "Vector3" then
		return Q.currentWpTarget
	end
	return getWaypointTarget("Santa", Q.wpTargets["Santa"] or SANTA_FALLBACK_POS)
end

local function ch3TalkToSanta()
	for attempt = 1, 4 do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		local npc, prompt = waitForChristmasNpc("XMAS_SANTA", 5)
		if not npc or not prompt then
			-- Mungkin belum ter-stream; dekati lokasi Santa di kota.
			log("Ch3 Santa: NPC belum terlihat, teleport ke lokasi Santa")
			local santaPos = ch3SantaPos()
			log(string.format("Ch3 Santa: menuju %.0f,%.0f,%.0f (jarak %.0f)", santaPos.X, santaPos.Y, santaPos.Z,
				(getRoot().Position - santaPos).Magnitude))
			teleportTo(santaPos + Vector3.new(0, 3, 4))
			npc, prompt = waitForChristmasNpc("XMAS_SANTA", 15)
		end
		if npc and prompt then
			local okp, sp = pcall(function()
				return npc:GetPivot().Position
			end)
			if okp and typeof(sp) == "Vector3" then
				teleportTo(sp + Vector3.new(0, 3, 4))
			else
				teleportTo(npc)
			end
			if cooldownLeft() > 0 then
				waitCooldown()
			end
			local _, freshPrompt = findChristmasNpc("XMAS_SANTA")
			prompt = freshPrompt or prompt
			local okFire, err = pcall(fireproximityprompt, prompt)
			if not okFire then
				log("Ch3 Santa: fire prompt gagal: " .. tostring(err))
			end
			local dialogStarted = false
			local checkEnd = os.clock() + 2.5
			while os.clock() < checkEnd do
				if isDialogOpen() then
					dialogStarted = true
					break
				end
				if cooldownLeft() > 0 then
					break
				end
				task.wait(0.1)
			end
			if dialogStarted then
				finishDialog(nil, 25, 0.5)
				task.wait(1.0)
				log("Ch3 Santa: dialog selesai (open=" .. tostring(isDialogOpen()) .. ")")
			end
			if Q.ch3Gift or Q.scenes["ch3_gift"] or chapter3Completed() then
				return true
			end
			if cooldownLeft() > 0 then
				waitCooldown()
			end
			task.wait(0.8)
		else
			log("Ch3 Santa: NPC/prompt tidak ditemukan")
		end
	end
	return Q.ch3Gift or Q.scenes["ch3_gift"] or chapter3Completed()
end

-- Post-win: reset character (kalau masih di otherworld) -> teleport ke Santa -> dialog -> cutscene hadiah.
local function runReturnToSanta()
	Q.ch3 = Q.ch3 or {}
	Q.ch3.phase = "santa"
	Q.santaPending = true
	-- Kalau cutscene (outro menang / hadiah) masih jalan saat script masuk, skip dulu.
	if findSkipButton() then
		log("Ch3 Santa: cutscene aktif -> skip dulu")
		skipCutscene(4)
		task.wait(0.5)
	end
	local h0 = getHud()
	log("Ch3 Santa: mulai (XmasOtherWorld=" .. tostring(LocalPlayer:GetAttribute("XmasOtherWorld"))
		.. ", title=" .. h0.title .. ", hudStep=" .. tostring(Q.hudStep) .. ")")
	if LocalPlayer:GetAttribute("XmasOtherWorld") == true then
		log("Ch3 Santa: reset character buat keluar dari otherworld")
		local ok = ch3ResetCharacter()
		if not ok then
			log("Ch3 Santa: reset pertama belum berhasil; coba sekali lagi")
			ok = ch3ResetCharacter()
		end
		if not ok then
			-- FIX: jangan berhenti di sini, tetap coba jalan ke waypoint Santa
			log("Ch3 Santa: GAGAL keluar otherworld, tetap lanjut ke Santa")
		end
		log("Ch3 Santa: respawn di kota ok")
	end
	task.wait(1.0)
	if not (Q.ch3Gift or Q.scenes["ch3_gift"] or (tonumber(Q.hudStep) or 0) >= 105) then
		local talked = ch3TalkToSanta()
		if not talked then
			task.wait(1.5)
			talked = ch3TalkToSanta()
		end
		log("Ch3 Santa: selesai bicara ok=" .. tostring(talked))
	end
	waitFor(function()
		return Q.ch3Gift or Q.scenes["ch3_gift"] or Q.lastSceneKey == "ch3_gift" or (tonumber(Q.hudStep) or 0) >= 105
	end, 10, 0.2)
	if Q.ch3Gift or Q.scenes["ch3_gift"] or Q.lastSceneKey == "ch3_gift" then
		log("Ch3 Santa: Scene ch3_gift diterima -> skip cutscene hadiah")
		skipCutscene(12)
		task.wait(0.5)
	end
	waitFor(chapter3Completed, 20, 0.3)
	local done = chapter3Completed()
	log("Ch3 Santa: selesai done=" .. tostring(done) .. " (hudStep=" .. tostring(Q.hudStep)
		.. ", ch3Gift=" .. tostring(Q.ch3Gift) .. ", ch2Stage=" .. tostring(Q.ch2 and Q.ch2.stage) .. ")")
	return done
end

-- Chapter 3 flow: boss (kalau belum kalah) -> balikin hadiah ke Santa (reset + dialog + cutscene).
local function runChapter3Flow()
	local h0 = getHud()
	Q.ch3 = Q.ch3 or {}
	log("=== CHAPTER 3 FLOW mulai (chapter=" .. h0.chapter .. ", title=" .. h0.title
		.. ", hudStep=" .. tostring(Q.hudStep)
		.. ", BossDefeated=" .. tostring(LocalPlayer:GetAttribute("BossDefeated"))
		.. ", BossQuest=" .. tostring(LocalPlayer:GetAttribute("BossQuest"))
		.. ", InBossFight=" .. tostring(LocalPlayer:GetAttribute("InBossFight"))
		.. ", XmasOtherWorld=" .. tostring(LocalPlayer:GetAttribute("XmasOtherWorld")) .. ") ===")

	if chapter3Completed() then
		log("Chapter 3: sudah tamat (tidak ada aksi)")
		return true
	end

	-- 1) Boss fight (kalau boss belum dikalahkan)
	if not ch3BossDefeated() then
		local okBoss, how = runBossFightQuest()
		log("Chapter 3: boss selesai ok=" .. tostring(okBoss) .. " how=" .. tostring(how))
		if not okBoss then
			return false
		end
	end

	-- 2) Post-win: reset character (kalau masih otherworld) -> teleport ke Santa -> dialog -> cutscene
	if chapter3Completed() then
		log("Chapter 3: quest sudah tamat setelah boss")
		return true
	end
	local okSanta = runReturnToSanta()
	return okSanta and chapter3Completed()
end

-- ============================================================================
-- CHAPTER FLOWS (Ch1 / Ch2) + deteksi chapter buat resume
-- ============================================================================
-- Semua stage membaca HUD (chapter/title/progress) + event global (Q.scenes/Q.ch2)
-- supaya aman dijalankan ulang dari tengah quest (setelah rejoin / script mati).
-- MAIN (dispatch Ch1 -> Ch2 -> Ch3 + resume) ada di bagian paling bawah file.
local CANDI_FALLBACK = Vector3.new(-8923.091796875, 1347.8223876953125, -9174.2880859375)
local TEH_WITNESS_FALLBACK = Vector3.new(-9680.61035, 1348.20093, -8211.05273)
local DIENG_FALLBACK = Vector3.new(-9845, 1344, -8146)
local CH1_SANTA_POS = Vector3.new(2573.9, 3.1, -2491.9)

-- True kalau sudah di wilayah Chapter 3 (termasuk saat boss / post-win), BUKAN berarti tamat.
-- Untuk cek tamat pakai chapter3Completed().
local function inChapter3()
	local h = getHud()
	if h.chapter:find("Chapter 3") then
		return true
	end
	if LocalPlayer:GetAttribute("BossDefeated") == true or LocalPlayer:GetAttribute("BossQuest") == "done" then
		return true
	end
	if Q.ch2 and tonumber(Q.ch2.chapter or 0) >= 3 then
		return true
	end
	if Q.scenes["ch2_end"] or Q.ending ~= nil then
		return true
	end
	if Q.ch3Gift or (tonumber(Q.hudStep) or 0) >= 105 then
		return true
	end
	return false
end

local function inChapter2Quest()
	if inChapter3() then
		return false
	end
	local h = getHud()
	if h.chapter:find("Chapter 2") then
		return true
	end
	if h.title:find("Gerbangnya kebuka") or h.title:find("Masuk gerbang lagi")
		or h.title:find("Temui warga desa") or h.title:find("Kunci penjara") then
		return true
	end
	if Q.ch2Entered or Q.scenes["ch1_end"] then
		return true
	end
	if Q.ch2 and tonumber(Q.ch2.chapter or 0) >= 2 and tonumber(Q.ch2.stage or 0) >= 5 then
		return true
	end
	return false
end

local function waitAfterStage(seconds)
	local deadline = os.clock() + (seconds or 1.5)
	while os.clock() < deadline do
		if cooldownLeft() > 0 then
			task.wait(math.min(0.25, cooldownLeft()))
		else
			task.wait(0.1)
		end
	end
end

local function runStage(name, fn, maxTries, between)
	local tries = maxTries or 3
	for attempt = 1, tries do
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		log("== Stage " .. name .. " (try " .. tostring(attempt) .. "/" .. tostring(tries) .. ")")
		local ok, res = pcall(fn)
		if not ok then
			log("Stage " .. name .. " error: " .. tostring(res))
		elseif res then
			log("== Stage " .. name .. " selesai")
			return true
		else
			log("== Stage " .. name .. " gagal (return false)")
		end
		if attempt < tries then
			if cooldownLeft() > 0 then
				waitCooldown()
			else
				waitAfterStage(between or 2)
			end
		end
	end
	return false
end

-- ----------------------------------------------------------------------------
-- Chapter 1: Santa, Witness, Gatekeeper (tiga langkah dialog awal)
-- ----------------------------------------------------------------------------
local function runSantaStep()
	local h = getHud()
	if h.title:find("Cari saksi") and h.wp == "" then
		-- beri waktu HUD waypoint ter-update dulu (hindari salah tebak)
		waitFor(function()
			local hh = getHud()
			return hh.wp ~= ""
		end, 2.5)
		h = getHud()
	end
	local wpLow = string.lower(h.wp)
	-- Santa dijalankan hanya kalau HUD/waypoint memang masih menunjuk Santa,
	-- atau HUD belum muncul sama sekali (fresh start). Title "Cari saksi" dengan
	-- waypoint tersembunyi (wp="") TIDAK boleh dianggap Santa: itu witness stage
	-- (waypoint hidden karena pemain sudah berdiri di dekat NPC witness).
	local nearSanta = false
	if h.title:find("Cari saksi") and h.wp == "" then
		local root = getRoot()
		nearSanta = flatDist(root.Position, CH1_SANTA_POS) < 300
	end
	local pending = wpLow:find("santa")
		or string.lower(h.title):find("butuh bantuan")
		or (h.chapter == "" and h.title == "")
		or nearSanta
	if not pending then
		log("Santa dilewati (title=" .. h.title .. ", wp=" .. h.wp .. ")")
		return true
	end
	log("Santa: dialog (title=" .. h.title .. ", wp=" .. h.wp .. ")")
	local beforeWp = h.wp
	local ok = promptAndFinishNpc("XMAS_SANTA", nil, "help", 25)
	if ok then
		skipCutscene(10)
		task.wait(1.0)
		waitFor(function()
			local hh = getHud()
			return hh.wp ~= "" and (hh.wp ~= beforeWp or not string.lower(hh.wp):find("santa"))
		end, 8)
	end
	return ok
end

-- Stage "Berangkat ke Dieng" (Chapter 1 stage 1 sesudah Santa, Chapter 2 awal setelah
-- rejoin/transition): server menunggu pemain sampai di waypoint Dieng (Gapura_Dieng,
-- sekitar -9845,1344,-8146), lalu mengirim HUD tahap berikutnya. Teleport ke target
-- (sedikit di atas tanah) + tunggu HUD berubah; kalau kena anti-cheat cooldown, tunggu
-- lalu ulangi di tempat yang sama.
local function diengPending()
	local h = getHud()
	local tl = string.lower(h.title)
	local wl = string.lower(h.wp)
	if tl:find("berangkat ke dieng") then
		return true
	end
	if wl:find("dieng") then
		local laterTitle = tl:find("cari saksi") or tl:find("ikutin") or tl:find("pecahan")
			or tl:find("bawa") or tl:find("gerbangnya")
		return laterTitle == nil
	end
	return false
end

local function witnessPending()
	local h = getHud()
	local wl = string.lower(h.wp)
	return h.title:find("Cari saksi") ~= nil or wl:find("ajem") ~= nil or wl:find("raul") ~= nil
end

local function runDiengStep()
	if not diengPending() then
		local h = getHud()
		log("Dieng dilewati (title=" .. h.title .. ", wp=" .. h.wp .. ")")
		return true
	end
	local h0 = getHud()
	log("Dieng: berangkat (title=" .. h0.title .. ", wp=" .. h0.wp .. ")")
	for attempt = 1, 4 do
		if not diengPending() then
			local hh = getHud()
			log("Dieng selesai: title=" .. hh.title .. ", wp=" .. hh.wp)
			return true
		end
		if cooldownLeft() > 0 then
			waitCooldown()
		end
		local target = Q.wpTargets["Dieng"] or getWaypointTarget("Dieng", DIENG_FALLBACK)
		log(string.format("Dieng: teleport ke %.0f,%.0f,%.0f (try %d/4)", target.X, target.Y, target.Z, attempt))
		teleportTo(target + Vector3.new(0, 4, 0))
		local changed = waitFor(function()
			if cooldownLeft() > 0 then
				return true
			end
			return not diengPending()
		end, 14, 0.25)
		if changed then
			if cooldownLeft() > 0 then
				log("Dieng: kena anti-cheat cooldown, tunggu lalu ulangi")
				waitCooldown()
				if not diengPending() then
					local hh = getHud()
					log("Dieng selesai setelah cooldown: title=" .. hh.title .. ", wp=" .. hh.wp)
					return true
				end
			else
				local hh = getHud()
				log("Dieng selesai: title=" .. hh.title .. ", wp=" .. hh.wp)
				return true
			end
		end
		local root = getRoot()
		local hh = getHud()
		log(string.format("Dieng belum berubah: title=%s, wp=%s, pos=%.0f,%.0f,%.0f",
			hh.title, hh.wp, root.Position.X, root.Position.Y, root.Position.Z))
	end
	local hEnd = getHud()
	log("Dieng gagal: title=" .. hEnd.title .. ", wp=" .. hEnd.wp)
	return false
end

-- Cari NPC witness yang sudah ke-load di sekitar target waypoint: Model ber-Humanoid
-- dengan ProximityPrompt DialogPrompt aktif (ObjectText cocok nama waypoint atau
-- ActionText "Bicara"), dalam radius 140 studs dari target.
local function findWitnessNear(targetPos, wpName)
	local lp = string.lower(wpName or "")
	local bestNpc, bestPrompt, bestDist = nil, nil, math.huge
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:FindFirstChildOfClass("Humanoid") then
			local prompt = d:FindFirstChild("DialogPrompt", true)
			if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
				local ok, cf = pcall(function() return d:GetPivot() end)
				if ok and cf then
					local dist = (cf.Position - targetPos).Magnitude
					local ot = string.lower(tostring(prompt.ObjectText))
					local at = string.lower(tostring(prompt.ActionText))
					local nameMatch = lp ~= "" and (ot:sub(1, #lp + 1) == lp .. " " or ot:find(lp, 1, true) ~= nil)
					local talkMatch = at == "bicara" or at == "talk"
					if (nameMatch or talkMatch) and dist < 140 and dist < bestDist then
						bestNpc, bestPrompt, bestDist = d, prompt, dist
					end
				end
			end
		end
	end
	return bestNpc, bestPrompt
end

local function runWitnessStep()
	local h = getHud()
	local wpLow = string.lower(h.wp)
	local witnessWp = wpLow:find("raul") or wpLow:find("ajem")
	if h.title ~= "" and not h.title:find("Cari saksi") and not witnessWp then
		log("Witness dilewati (title=" .. h.title .. ")")
		return true
	end
	local function witnessDoneByHud()
		local hh = getHud()
		return hh.title:find("Ikutin") or hh.title:find("Pecahan") or hh.title:find("Bawa")
			or string.lower(hh.title):find("gerbang")
	end

	if string.lower(h.wp):find("raul") then
		local candiPos = Q.wpTargets["Raul95"] or getWaypointTarget("Raul95", CANDI_FALLBACK)
		log("Witness Candi (Raul95) @ " .. string.format("%.0f,%.0f,%.0f", candiPos.X, candiPos.Y, candiPos.Z))
		local ok = promptAndFinishNpc("XMAS_WITNESS_CANDI", candiPos, nil, 30)
		if ok then
			waitFor(witnessDoneByHud, 8)
		end
		return ok
	elseif string.lower(h.wp):find("ajem") then
		local tehPos = Q.wpTargets["ajem"] or getWaypointTarget("ajem", TEH_WITNESS_FALLBACK)
		log("Witness Teh (ajem) @ " .. string.format("%.0f,%.0f,%.0f", tehPos.X, tehPos.Y, tehPos.Z))
		local ok = promptAndFinishNpc("XMAS_WITNESS_TEH", tehPos, nil, 30)
		if ok then
			waitFor(witnessDoneByHud, 8)
		end
		return ok
	else
		-- Witness dinamis (mis. "oo_baik - Pemilik Warung" = XMAS_WITNESS_WARUNG): server
		-- memilih NPC secara acak; karena StreamingEnabled NPC baru ke-load saat pemain
		-- dekat target waypoint. Teleport ke target, cari Model ber-Humanoid + DialogPrompt
		-- "Bicara" di sekitarnya, lalu prompt NPC itu tanpa hardcode nama model.
		local wpName = h.wp
		if wpName == "" then
			wpName = h.wpRaw or ""
		end
		local target = nil
		if wpName ~= "" then
			target = Q.wpTargets[wpName] or getWaypointTarget(wpName, nil)
		end
		if not target and Q.currentWpTarget and (wpName == "" or Q.currentWpName == wpName) then
			target = Q.currentWpTarget
		end
		if not target then
			-- Waypoint hidden & nama tidak ketemu di cache: coba NPC witness yang sudah
			-- ter-stream di sekitar posisi pemain sekarang.
			local root = getRoot()
			local nearNpc = findWitnessNear(root.Position, wpName)
			if nearNpc then
				local okP, cf = pcall(function() return nearNpc:GetPivot() end)
				if okP and cf then
					target = cf.Position
					log("Witness dinamis: target pakai NPC terdekat " .. nearNpc.Name)
				end
			end
		end
		if not target then
			log("Witness dinamis: target waypoint '" .. tostring(wpName) .. "' tidak diketahui")
			return false
		end
		log(string.format("Witness dinamis (%s) @ %.0f,%.0f,%.0f", wpName, target.X, target.Y, target.Z))
		for attempt = 1, 4 do
			if cooldownLeft() > 0 then
				waitCooldown()
			end
			teleportTo(target + Vector3.new(0, 4, 0))
			local npc, prompt = findWitnessNear(target, wpName)
			if not npc then
				waitFor(function()
					npc, prompt = findWitnessNear(target, wpName)
					return npc ~= nil
				end, 10, 0.3)
			end
			if npc and prompt then
				log("Witness dinamis NPC: " .. npc.Name .. " (" .. tostring(prompt.ObjectText) .. ")")
				local ok = promptAndFinishNpc(npc.Name, target, nil, 30)
				if ok then
					waitFor(witnessDoneByHud, 8)
					return true
				end
			else
				log("Witness dinamis: NPC tidak muncul di sekitar target (try " .. attempt .. "/4)")
			end
		end
		local hh = getHud()
		log("Witness dinamis gagal: title=" .. hh.title .. ", wp=" .. hh.wp)
		return false
	end
end

local function runGatekeeperStep()
	local h = getHud()
	if not h.title:find("Ikutin") then
		log("Gatekeeper dilewati (title=" .. h.title .. ")")
		return true
	end
	log("Gatekeeper: dialog (title=" .. h.title .. ")")
	local ok = promptAndFinishNpc("XMAS_GATEKEEPER", CH1_GATE_POS, nil, 30)
	if ok then
		waitFor(function()
			local hh = getHud()
			return hh.title:find("Pecahan") or hh.title:find("0/3") or string.lower(hh.title):find("gerbang")
		end, 8)
		skipCutscene(3)
	end
	return ok
end

local function runChapter1Flow()
	local h0 = getHud()
	log("=== CHAPTER 1 FLOW mulai (chapter=" .. h0.chapter .. ", title=" .. h0.title .. ", progress=" .. h0.progress .. ") ===")

	if inChapter2Quest() and not string.lower(h0.title):find("gerbang") then
		log("Sudah di Chapter 2, Chapter 1 dilewati")
		return true
	end

	local t = h0.title
	local tLow = string.lower(t)
	local wpLow0 = string.lower(h0.wp)
	-- 1) Santa (fresh start "Santa butuh bantuan" / wp Santa, atau HUD belum muncul).
	-- "Cari saksi" BUKAN Santa: itu stage witness (Santa sudah selesai).
	local freshStart = (h0.chapter:find("Chapter 1") or h0.chapter == "")
		and (wpLow0:find("santa") or tLow:find("butuh bantuan") or tLow:find("santa butuh"))
	local startAtSanta = t == "" or freshStart
	if startAtSanta then
		if not runStage("Ch1 Santa", runSantaStep, 2, 1.5) then
			return false
		end
		-- Tunggu HUD pindah dari Santa (biasanya "Berangkat ke Dieng" / wp Dieng)
		waitFor(function()
			local hh = getHud()
			return diengPending() or witnessPending() or hh.title:find("Ikutin") or hh.title:find("Pecahan")
				or hh.title:find("Bawa") or string.lower(hh.title):find("gerbang")
		end, 6, 0.2)
	end

	-- 1b) Berangkat ke Dieng (Chapter 1 stage 1 sesudah Santa)
	if diengPending() then
		if not runStage("Ch1 Dieng", runDiengStep, 2, 2.5) then
			return false
		end
		waitFor(function()
			return not diengPending() or witnessPending()
		end, 10, 0.2)
	end

	-- 1c) Witness (HUD "Cari saksi", wp ajem / Raul95)
	if witnessPending() then
		if not runStage("Ch1 Witness", runWitnessStep, 3, 2.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("Ikutin") or hh.title:find("Pecahan") or hh.title:find("Bawa")
				or string.lower(hh.title):find("gerbang") or hh.chapter:find("Chapter 2")
		end, 10)
	end

	t = getHud().title
	-- 2) Gatekeeper (HUD "Ikutin orang tinggi itu")
	if t:find("Ikutin") then
		if not runStage("Ch1 Gatekeeper", runGatekeeperStep, 3, 2.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("Pecahan") or hh.title:find("0/3") or hh.title:find("Bawa")
				or string.lower(hh.title):find("gerbang") or hh.chapter:find("Chapter 2")
		end, 10)
	end

	t = getHud().title
	-- 3) Traffic 20/20 (HUD "Pecahan kunci 0/3", progress "Poin n/20")
	if t:find("0/3") or (t:find("Pecahan kunci") and not (t:find("1/3") or t:find("2/3") or t:find("3/3"))) then
		if not runStage("Ch1 Traffic", runSnowballTrafficQuest, 2, 3.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("1/3") or hh.title:find("2/3") or hh.title:find("3/3")
		end, 8)
	end

	t = getHud().title
	-- 4) Snowman build + affinity (HUD "Pecahan kunci 1/3", progress "Affinity n%")
	if t:find("1/3") then
		if not runStage("Ch1 Snowman", runSnowmanQuest, 2, 3.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("2/3") or hh.title:find("3/3") or hh.title:find("Bawa")
				or string.lower(hh.title):find("gerbang")
		end, 8)
	end

	t = getHud().title
	-- 5) Thief chase 5x (HUD "Pecahan kunci 2/3")
	if t:find("2/3") then
		if not runStage("Ch1 Thief", runThiefCarQuest, 2, 3.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("3/3") or hh.title:find("Bawa") or string.lower(hh.title):find("gerbang")
				or hh.chapter:find("Chapter 2")
		end, 8)
	end

	-- 6) Bawa kunci ke gerbang + dialog enter
	t = getHud().title
	local tl = string.lower(t)
	local stage = Q.ch2 and tonumber(Q.ch2.stage or 0) or 0
	if t:find("Bawa") or tl:find("gerbang") or (not inChapter2Quest() and stage >= 4) then
		if not inChapter2Quest() or tl:find("gerbang") then
			if not runStage("Ch1 FinalGate", runFinalGate, 3, 2.5) then
				return false
			end
		end
	end

	local hEnd = getHud()
	log("=== CHAPTER 1 FLOW selesai (chapter=" .. hEnd.chapter .. ", title=" .. hEnd.title .. ") ===")
	return inChapter2Quest()
end

-- ----------------------------------------------------------------------------
-- Chapter 2 flow: EnterGate -> Elder -> Lantern -> Ice -> Race -> Crystal -> Finale
-- ----------------------------------------------------------------------------
local function runChapter2Flow()
	local h0 = getHud()
	log("=== CHAPTER 2 FLOW mulai (chapter=" .. h0.chapter .. ", title=" .. h0.title .. ", progress=" .. h0.progress .. ") ===")
	if inChapter3() then
		log("Sudah Chapter 3 / ending selesai")
		return true
	end

	-- 0a) Chapter 2 bisa dimulai dari "Berangkat ke Dieng" (setelah rejoin / travel chapter):
	-- ikuti waypoint Dieng dulu sampai HUD pindah ke "Gerbangnya kebuka" / tahap berikutnya.
	if diengPending() then
		if not runStage("Ch2 Dieng", runDiengStep, 2, 2.5) then
			return false
		end
		waitFor(function()
			return not diengPending()
		end, 10, 0.2)
	end

	local function titleIn(...)
		local hh = getHud()
		local list = { ... }
		for _, s in ipairs(list) do
			if hh.title:find(s) then
				return true
			end
		end
		return false
	end

	local function progressIn(...)
		local hh = getHud()
		local list = { ... }
		for _, s in ipairs(list) do
			if hh.progress:find(s) then
				return true
			end
		end
		return false
	end

	-- FIX: resume di depan gembok (HUD "Buka gerbang penjara"): stage sebelumnya
	-- tidak mengenali title ini, jadi langsung ke finale.
	if titleIn("Buka gerbang") then
		local okResume = runStage("Ch2 Finale", runChapter2Finale, 2, 3.0)
		waitFor(inChapter3, 10, 0.2)
		return okResume or inChapter3()
	end

	-- 0) Masuk gerbang (kalau masih "Gerbangnya kebuka" / belum Enter)
	local function enteredGate()
		local hh = getHud()
		if Q.ch2Entered or (Q.ch2 and tonumber(Q.ch2.chapter or 0) >= 2) then
			return true
		end
		return titleIn("Masuk gerbang", "Temui warga desa", "Kunci penjara")
	end
	if not enteredGate() then
		if not runStage("Ch2 EnterGate", runFinalGate, 2, 2.0) then
			return false
		end
		waitFor(function()
			return enteredGate() or titleIn("Masuk gerbang", "Temui warga desa", "Kunci penjara")
		end, 8)
	end
	log("Chapter 2: gerbang sudah dimasuki (title=" .. getHud().title .. ")")

	-- 1) Elder dialog -> stage 7 "Kunci penjara 0/5"
	if not runStage("Ch2 Elder", runElderDialog, 2, 2.0) then
		return false
	end
	waitFor(function()
		local hh = getHud()
		return hh.title:find("Kunci penjara") or hh.progress:find("Ronde") or hh.progress:find("Retakan")
			or hh.progress:find("Lap") or hh.progress:find("Kristal") or hh.chapter:find("Chapter 3")
	end, 10)
	skipCutscene(2)

	-- 2) Lantern 5 ronde -> 1/5 (ice)
	if not runStage("Ch2 Lantern", runLanternQuest, 2, 2.5) then
		return false
	end
	waitFor(function()
		return titleIn("1/5", "2/5", "3/5", "4/5", "5/5") or progressIn("Retakan", "Lap", "Kristal") or inChapter3()
	end, 12)

	-- 3) Ice 8/8 -> 2/5 (race)
	if not runStage("Ch2 Ice", runIceQuest, 2, 3.0) then
		return false
	end
	waitFor(function()
		return titleIn("2/5", "3/5", "4/5", "5/5") or progressIn("Lap", "Kristal") or inChapter3()
	end, 12)

	-- 4) Race 3 lap -> 3/5 (crystal hunt)
	if not runStage("Ch2 Race", runRaceQuest, 2, 3.0) then
		return false
	end
	waitFor(function()
		return titleIn("3/5", "4/5", "5/5") or progressIn("Kristal") or inChapter3()
	end, 12)

	-- 5) Crystal hunt 12/12 -> 4/5 (stage 7 pieces 4)
	if not runStage("Ch2 CrystalHunt", runCrystalHuntQuest, 2, 3.0) then
		return false
	end
	waitFor(function()
		return titleIn("4/5", "5/5") or inChapter3()
	end, 15)
	skipCutscene(2)

	-- 5b) Snowman hunt (PonT) -> pecahan 5/5 (HUD "Buka gerbang penjara", Ch2 stage 8 pieces 5)
	if not inChapter3() then
		if not runStage("Ch2 SnowmanHunt", runSnowmanHuntQuest, 2, 2.0) then
			return false
		end
		waitFor(function()
			local hh = getHud()
			return hh.title:find("Buka gerbang") or hh.title:find("5/5") or hh.chapter:find("Chapter 3")
				or (Q.ch2 and tonumber(Q.ch2.chapter or 0) == 2 and (tonumber(Q.ch2.pieces) or 0) >= 5)
		end, 15, 0.2)
		skipCutscene(2)
	end

	-- 6) Finale: lock -> portal -> Ending -> kartu ch2_end
	if inChapter3() then
		log("Chapter 3 sudah tercapai sebelum finale")
		return true
	end
	local okFin = runStage("Ch2 Finale", runChapter2Finale, 2, 3.0)
	waitFor(function()
		return inChapter3()
	end, 10)

	local hEnd = getHud()
	log("=== CHAPTER 2 FLOW selesai ok=" .. tostring(okFin) .. " (chapter=" .. hEnd.chapter .. ", title=" .. hEnd.title .. ") ===")
	return okFin or inChapter3()
end

-- ----------------------------------------------------------------------------
-- MAIN: dispatch resumable Chapter 1 -> Chapter 2 -> Chapter 3 (boss + Santa)
-- ----------------------------------------------------------------------------
local function main()
	Q.startedAt = os.clock()
	Q.stopAll = false
	log("Christmas Quest automation dimulai (Chapter 1 -> Chapter 2 -> Chapter 3)")

	local gotHud = waitFor(function()
		local h = getHud()
		return h.chapter ~= ""
	end, 15, 0.2)
	local h = getHud()
	log("HUD awal: chapter=" .. h.chapter .. " | title=" .. h.title .. " | progress=" .. h.progress .. " | wp=" .. h.wp
		.. " | wpVisible=" .. tostring(h.wpVisible) .. " | hudStep=" .. tostring(Q.hudStep)
		.. " | BossDefeated=" .. tostring(LocalPlayer:GetAttribute("BossDefeated"))
		.. " | BossQuest=" .. tostring(LocalPlayer:GetAttribute("BossQuest"))
		.. " | InBossFight=" .. tostring(LocalPlayer:GetAttribute("InBossFight"))
		.. " | XmasOtherWorld=" .. tostring(LocalPlayer:GetAttribute("XmasOtherWorld")))
	if not gotHud then
		log("HUD quest belum muncul; cek attribute / mulai dari dialog Santa")
	end

	-- Thread auto-accept ContinuePrompt ("Lanjut ke chapter berikutnya?" / resume).
	-- Kalau Chapter 3 sudah tamat, JANGAN klik Yes lagi (hindari "Teleport ke Chapter 3" / raid ulang).
	Q.continueAccepted = false
	Q.continueThread = task.spawn(function()
		while not Q.stopAll do
			if cooldownLeft() <= 0 and not chapter3Completed() then
				local okA, accepted = pcall(acceptContinuePrompt)
				if okA and accepted then
					Q.continueAccepted = true
					log("ContinuePrompt: klik Yes")
					task.wait(1.2)
				end
			end
			task.wait(0.5)
		end
	end)

	-- Resume / dispatch berdasarkan progress yang ada
	if chapter3Completed() then
		log("Quest sudah tamat (Chapter 3 selesai); tidak ada stage yang dijalankan")
		Q.done = true
		Q.stopAll = true
		return
	end

	if inChapter3() then
		log("Resume: sudah di Chapter 3 -> lanjut Chapter 3 Flow (boss / balikin hadiah ke Santa)")
		Q.ch3Finished = runChapter3Flow()
		Q.done = chapter3Completed()
	elseif inChapter2Quest() then
		log("Resume: sudah di Chapter 2 -> lanjut Chapter 2 Flow lalu Chapter 3")
		Q.ch2Finished = runChapter2Flow()
		Q.enteredCh2DuringRun = true
		if inChapter3() then
			waitFor(inChapter3, 10, 0.2)
			Q.ch3Finished = runChapter3Flow()
		end
		Q.done = chapter3Completed()
	else
		Q.ch1Finished = runChapter1Flow()
		if inChapter2Quest() or Q.ch1Finished then
			waitFor(inChapter2Quest, 15, 0.2)
			if inChapter2Quest() then
				log("Lanjut ke Chapter 2 Flow")
				Q.ch2Finished = runChapter2Flow()
			end
		end
		if inChapter3() then
			waitFor(inChapter3, 10, 0.2)
			Q.ch3Finished = runChapter3Flow()
		end
		Q.done = chapter3Completed()
	end

	-- Beri kesempatan ContinuePrompt chapter berikutnya muncul dan diklik otomatis
	if not Q.done then
		waitFor(function()
			return Q.continueAccepted == true
		end, 12, 0.25)
	end

	local hEnd = getHud()
	Q.done = Q.done or chapter3Completed()
	Q.stopAll = true
	log("Automation selesai. chapter=" .. hEnd.chapter .. " | title=" .. hEnd.title .. " | progress=" .. hEnd.progress
		.. " | hudStep=" .. tostring(Q.hudStep) .. " | done=" .. tostring(Q.done))
	print("[Quest] Automation selesai. done=" .. tostring(Q.done))
end

main()