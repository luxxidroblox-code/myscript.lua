if not game:IsLoaded() then game.Loaded:Wait() end
local env = getgenv and getgenv() or _G
if env.ScriptStop then pcall(env.ScriptStop) end

local ref = cloneref or function(o) return o end
local function service(name) return ref(game:GetService(name)) end
local Players = service("Players")
local RS = service("ReplicatedStorage")
local UIS = service("UserInputService")
local VIM = service("VirtualInputManager")
local GuiService = service("GuiService")
local RunService = service("RunService")
local Lighting = service("Lighting")
local HttpService = service("HttpService")
local TeleportService = service("TeleportService")
local VirtualUser = service("VirtualUser")
local CollectionService = service("CollectionService")
local Stats = service("Stats")
local player = Players.LocalPlayer

local running = true
local connections = {}
local settings = {
	autoCast = false,
	autoShake = false,
	autoReel = false,
	castMode = "Legit",
	shakeMode = "Enter",
	castPower = 100,
	noclip = false,
	sellHand = false,
	removeGauges = false,
	forceDay = false,
	antiAfk = true,
	method = "Projectsion",
}
local switches = {}

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end

local Rayfield

local function notify(title, text)
	if Rayfield then
		pcall(function()
			Rayfield:Notify({ Title = title, Content = text, Duration = 4 })
		end)
	end
end

local function character()
	return player.Character
end

local function root()
	local char = character()
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function humanoid()
	local char = character()
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function events(name)
	local folder = RS:FindFirstChild("events")
	return folder and folder:FindFirstChild(name)
end

local function net(name)
	local packages = RS:FindFirstChild("packages")
	local n = packages and packages:FindFirstChild("Net")
	return n and n:FindFirstChild(name)
end

local function toolEvent(tool, name)
	local folder = tool and tool:FindFirstChild("events")
	return folder and folder:FindFirstChild(name)
end

local function isRod(t)
	return t:IsA("Tool") and (t:FindFirstChild("values") ~= nil or toolEvent(t, "cast") ~= nil or t.Name:find("Rod$") ~= nil)
end

local function currentRod()
	local char = character()
	if not char then return nil end
	for _, t in ipairs(char:GetChildren()) do
		if isRod(t) then return t end
	end
	return nil
end

local function rodState()
	local rod = currentRod()
	local v = rod and rod:FindFirstChild("values")
	local s = v and v:FindFirstChild("state")
	return s and s.Value or nil
end

local function equipRod()
	local h = humanoid()
	local backpack = player:FindFirstChild("Backpack")
	if not h or not backpack then return end
	for _, t in ipairs(backpack:GetChildren()) do
		if isRod(t) then
			h:EquipTool(t)
			return
		end
	end
end

local function ensureRod()
	if currentRod() then return true end
	equipRod()
	local started = os.clock()
	while running and not currentRod() and os.clock() - started < 2 do
		task.wait(0.1)
	end
	return currentRod() ~= nil
end

local holder = nil
local holdTouch = false
local holdPoint = Vector2.new()

local function sendHold(down)
	if holdTouch then
		VIM:SendTouchEvent(1, down and 0 or 2, holdPoint.X, holdPoint.Y)
	else
		VIM:SendMouseButtonEvent(holdPoint.X, holdPoint.Y, 0, down, game, 0)
	end
end

local function press(owner)
	if holder then return end
	local size = workspace.CurrentCamera.ViewportSize
	holdPoint = Vector2.new(size.X * 0.7, size.Y * 0.4)
	holdTouch = UIS.TouchEnabled and not UIS.MouseEnabled
	holder = owner
	sendHold(true)
end

local function release(owner)
	if holder ~= owner then return end
	holder = nil
	sendHold(false)
end

local function playerGuiChild(name)
	local playerGui = player:FindFirstChild("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild(name)
	if not gui or (gui:IsA("ScreenGui") and not gui.Enabled) then return nil end
	return gui
end

local function shakeButton()
	local gui = playerGuiChild("shakeui")
	local safezone = gui and gui:FindFirstChild("safezone")
	local button = safezone and safezone:FindFirstChild("button")
	if not button or not button:IsA("GuiObject") or not button.Visible then return nil end
	return button, gui
end

local function powerBar()
	local hrp = root()
	local power = hrp and hrp:FindFirstChild("power")
	local frame = power and power:FindFirstChild("powerbar")
	return frame and frame:FindFirstChild("bar")
end

local function canCast(rod)
	if not rod or rod:FindFirstChild("bobber") then return false end
	if playerGuiChild("reel") or shakeButton() then return false end
	local state = rodState()
	return state == nil or state == 3 or state == 9
end

local lastCast = 0
task.spawn(function()
	while running do
		local ok, err = pcall(function()
			if not settings.autoCast or settings.method ~= "Projectsion" or settings.totemBusy then return end
			if not currentRod() then
				equipRod()
				return
			end
			local rod = currentRod()
			local gap = settings.castMode == "Fast" and 0.3 or 2
			if not canCast(rod) or os.clock() - lastCast < gap then return end
			lastCast = os.clock()
			if settings.castMode == "Legit" then
				press("cast")
				local started = os.clock()
				while running and settings.autoCast and os.clock() - started < 4 do
					local bar = powerBar()
					if bar and math.min(bar.Size.X.Scale, bar.Size.Y.Scale) >= settings.castPower / 100 - 0.01 then break end
					task.wait()
				end
				release("cast")
				lastCast = os.clock()
				return
			end
			local old = toolEvent(rod, "cast")
			if old then
				old:FireServer(settings.castPower, 1)
			else
				local cast = net("RF/FishingRod/Cast")
				if cast then cast:InvokeServer(settings.castPower, true) end
			end
		end)
		if not ok then
			release("cast")
			warn("cast: " .. tostring(err))
		end
		task.wait(0.1)
	end
	pcall(release, "cast")
end)

local function shakeEnter(button)
	GuiService.SelectedObject = button
	if GuiService.SelectedObject == button then
		VIM:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
		VIM:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
	end
	task.wait()
	GuiService.SelectedObject = nil
end

local function shakeClick(button, gui)
	local position = button.AbsolutePosition + button.AbsoluteSize / 2
	if not gui.IgnoreGuiInset then
		position = position + GuiService:GetGuiInset()
	end
	VIM:SendMouseButtonEvent(position.X, position.Y, 0, true, game, 0)
	VIM:SendMouseButtonEvent(position.X, position.Y, 0, false, game, 0)
end

task.spawn(function()
	local shakingSince = nil
	while running do
		local pause = 0.05
		local ok, err = pcall(function()
			if not settings.autoShake or settings.method ~= "Projectsion" then return end
			if settings.shakeMode == "Remote" then
				if rodState() ~= 6 then
					shakingSince = nil
					return
				end
				shakingSince = shakingSince or os.clock()
				local remote = net("RE/LureShake/Shake")
				if remote and os.clock() - shakingSince > 1 then
					remote:FireServer()
					pause = 0.25
				end
				return
			end
			local button, gui = shakeButton()
			if not button then return end
			if settings.shakeMode == "Enter" then
				shakeEnter(button)
			else
				shakeClick(button, gui)
			end
			pause = 0.15
		end)
		if not ok then warn("shake: " .. tostring(err)) end
		task.wait(pause)
	end
end)

do
	if not game:IsLoaded() then game.Loaded:Wait() end
	local env = getgenv and getgenv() or _G
	if env.ReelStop then pcall(env.ReelStop) end

	local ref = cloneref or function(o) return o end
	local function service(name) return ref(game:GetService(name)) end
	local Players = service("Players")
	local RS = service("ReplicatedStorage")
	local player = Players.LocalPlayer

	local running = true

	local function character()
		return player.Character
	end

	local function net(name)
		local packages = RS:FindFirstChild("packages")
		local n = packages and packages:FindFirstChild("Net")
		return n and n:FindFirstChild(name)
	end

	local function isRod(t)
		return t:IsA("Tool") and t:FindFirstChild("values") ~= nil
	end

	local function currentRod()
		local char = character()
		if not char then return nil end
		for _, t in ipairs(char:GetChildren()) do
			if isRod(t) then return t end
		end
		return nil
	end

	local function rodState()
		local rod = currentRod()
		local v = rod and rod:FindFirstChild("values")
		local s = v and v:FindFirstChild("state")
		return s and s.Value or nil
	end

	local function closeReelBar()
		local controllers = RS:FindFirstChild("client")
		controllers = controllers and controllers:FindFirstChild("legacyControllers")
		local rc = controllers and controllers:FindFirstChild("ReelController")
		if not rc then return end
		local ok, mod = pcall(require, rc)
		if not ok or type(mod) ~= "table" then return end
		local reel = mod.ActiveReel
		if not reel then return end
		pcall(function() reel:Destroy() end)
		local playerGui = player:FindFirstChild("PlayerGui")
		local hud = playerGui and playerGui:FindFirstChild("hud")
		if hud then
			hud.Enabled = true
			local inset = hud:FindFirstChild("deviceinset")
			if inset then inset.Enabled = true end
		end
		local backpack = playerGui and playerGui:FindFirstChild("backpack")
		if backpack then backpack.Enabled = true end
		local char = character()
		if char then char:SetAttribute("ReelActive", nil) end
		local ppc = controllers:FindFirstChild("ProximityPromptController")
		if ppc then
			local ok2, prompts = pcall(require, ppc)
			if ok2 and type(prompts) == "table" and prompts.SetEnabled then
				pcall(function() prompts:SetEnabled("reel", true) end)
			end
		end
		local events = RS:FindFirstChild("events")
		local finished = events and events:FindFirstChild("bindable_reel_finished")
		if finished then pcall(function() finished:Fire(true) end) end
	end

	local lastFinish = 0
	local reelPending = false
	task.spawn(function()
		while running do
			local ok, err = pcall(function()
				if not settings.autoReel or settings.method ~= "Projectsion" then
					reelPending = false
					return
				end
				local s = rodState()
				if s == 8 then
					if os.clock() - lastFinish < 0.4 then return end
					lastFinish = os.clock()
					reelPending = true
					local finish = net("RE/Reel/Finish")
					if finish then
						finish:FireServer({ e = 100, p = true, l = {}, d = {} })
					end
				elseif reelPending and s ~= nil then
					reelPending = false
					closeReelBar()
					settings.reelDone = true
				end
			end)
			if not ok then warn("reel: " .. tostring(err)) end
			task.wait(0.1)
		end
	end)

	env.ReelStop = function()
		running = false
		env.ReelStop = nil
	end
end

local function teleport(cf)
	local hrp = root()
	if hrp then
		hrp.CFrame = cf
	else
		notify("Teleport", "Character not ready.")
	end
end

local function sellAll()
	local hrp = root()
	local remote = events("SellAll")
	if not hrp or not remote then
		notify("Sell all", "SellAll remote not found.")
		return
	end
	local back = hrp.CFrame
	hrp.CFrame = CFrame.new(464, 151, 232)
	task.wait(0.5)
	local ok = pcall(function() remote:InvokeServer() end)
	task.wait(1)
	teleport(back)
	notify("Sell all", ok and "Done" or "Failed")
end

task.spawn(function()
	while running do
		pcall(function()
			local char = character()
			local tool = char and char:FindFirstChildOfClass("Tool")
			local remote = events("Sell")
			if settings.sellHand and remote and tool and not isRod(tool) then
				remote:InvokeServer(tool)
			end
			if settings.removeGauges and char then
				for _, name in ipairs({ "oxygen", "oxygen(peaks)", "temperature" }) do
					local item = char:FindFirstChild(name)
					if item then item:Destroy() end
				end
			end
		end)
		task.wait(0.2)
	end
end)

local collisionParts = {}
connect(RunService.Stepped, function()
	local char = character()
	if not settings.noclip or not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			collisionParts[part] = true
			part.CanCollide = false
		end
	end
end)

local function setNoclip(on)
	settings.noclip = on
	if not on then
		for part in pairs(collisionParts) do
			if part.Parent then part.CanCollide = true end
		end
		collisionParts = {}
	end
	notify("Noclip", on and "On" or "Off")
end

local noclipKey = Enum.KeyCode.N
connect(UIS.InputBegan, function(input, processed)
	if not processed and input.KeyCode == noclipKey then
		setNoclip(not settings.noclip)
	end
end)

connect(RunService.Heartbeat, function()
	if settings.forceDay then Lighting.TimeOfDay = "12:00:00" end
end)

connect(player.Idled, function()
	if settings.antiAfk then
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end
end)

local function setWaterWalk(on)
	local zones = workspace:FindFirstChild("zones")
	local fishing = zones and zones:FindFirstChild("fishing")
	if not fishing then
		notify("Walk on water", "Fishing zones not found.")
		return
	end
	for _, zone in ipairs(fishing:GetChildren()) do
		if zone:IsA("BasePart") and (zone.Name == "Ocean" or zone.Name == "Desolate Deep" or zone.Name == "The Depths") then
			zone.CanCollide = on
		end
	end
end

local function setFog(removed)
	local bloom = Lighting:FindFirstChild("bloom")
	if not bloom then return end
	local from = removed and Lighting or bloom
	local to = removed and bloom or Lighting
	local sky = from:FindFirstChild("Sky")
	if sky then sky.Parent = to end
end

local statsGui = nil
local function setStats(on)
	if statsGui then
		statsGui:Destroy()
		statsGui = nil
	end
	if not on then return end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ProjectsionStats"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0, 130, 0, 28)
	label.Position = UDim2.new(0, 10, 1, -40)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.5
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Parent = gui
	statsGui = gui
	task.spawn(function()
		local frames = 0
		local counter = RunService.RenderStepped:Connect(function() frames = frames + 1 end)
		while running and statsGui == gui do
			task.wait(1)
			local ok, ping = pcall(function()
				return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
			end)
			label.Text = "FPS " .. frames .. " | " .. (ok and ping or "?") .. " ms"
			frames = 0
		end
		counter:Disconnect()
	end)
end

local function serverHop()
	local http = request or http_request or (syn and syn.request)
	if not http then
		notify("Server hop", "Executor has no request function.")
		return
	end
	local ok, data = pcall(function()
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true"
		return HttpService:JSONDecode(http({ Url = url }).Body)
	end)
	local ids = {}
	if ok and data and data.data then
		for _, server in ipairs(data.data) do
			if server.id ~= game.JobId and tonumber(server.playing) then
				table.insert(ids, server.id)
				if #ids >= 10 then break end
			end
		end
	end
	if #ids == 0 then
		notify("Server hop", "No server found.")
		return
	end
	TeleportService:TeleportToPlaceInstance(game.PlaceId, ids[math.random(#ids)], player)
end

local merlin = CFrame.new(-930.627136, 223.783569, -988.325378, 0.950611174, 7.35006767e-9, -0.310384303, -2.37664355e-9, 1, 1.64016143e-8, 0.310384303, -1.48538852e-8, 0.950611174)

local function merlinBuy(name, times)
	teleport(merlin)
	task.wait(2)
	local ok = pcall(function()
		local npc = workspace.world.npcs.Merlin.Merlin
		for _ = 1, times do
			npc[name]:InvokeServer()
			task.wait(0.5)
		end
	end)
	notify("Merlin", ok and "Purchase sent" or "Merlin not found")
end

local function repairMaps()
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return end
	for _, map in ipairs(backpack:GetChildren()) do
		if map.Name == "Treasure Map" and map:IsA("Tool") then
			pcall(function()
				humanoid():EquipTool(map)
				task.wait(0.1)
				workspace.world.npcs["Jack Marrow"].treasure.repairmap:InvokeServer()
				task.wait(0.5)
			end)
		end
	end
	notify("Maps", "Repair finished")
end

local function collectTreasure()
	local ok = pcall(function()
		for _, chest in ipairs(workspace.world.chests:GetDescendants()) do
			if chest:IsA("BasePart") and chest:FindFirstChild("ChestSetup") then
				teleport(chest.CFrame)
				task.wait(0.5)
				for _, prompt in ipairs(chest:GetDescendants()) do
					if prompt:IsA("ProximityPrompt") then
						prompt.HoldDuration = 0
						fireproximityprompt(prompt)
					end
				end
				task.wait(1)
			end
		end
	end)
	notify("Treasure", ok and "Finished" or "Chests not found")
end

local islands = {
	{ "Keepers Altar", CFrame.new(1296.320068359375, -798.5519409179688, -298.93817138671875) },
	{ "Arch", CFrame.new(998.966796875, 136.6849365234375, -1237.1434326171875) },
	{ "Birch Cay", CFrame.new(1742.3203125, 148.25787353515625, -2502.23779296875) },
	{ "Brine Pool", CFrame.new(-1794.10596, -135.849701, -3302.92358) },
	{ "Desolate Deep", CFrame.new(-1510.88672, -227.695053, -2852.90674) },
	{ "Desolate Shop", CFrame.new(-979.196411, -237.910156, -2699.87207) },
	{ "Moderator House", CFrame.new(-30.205902099609375, -244.40594482421875, 204.0529022216797) },
	{ "Moosewood", CFrame.new(383.10113525390625, 141.2406005859375, 243.93385314941406) },
	{ "Mushgrove Swamp", CFrame.new(2501.48583984375, 137.7583236694336, -720.699462890625) },
	{ "Roslit Bay", CFrame.new(-1476.511474609375, 140.16842651367188, 671.685302734375) },
	{ "Snowcap", CFrame.new(2648.67578125, 149.06605529785156, 2521.29736328125) },
	{ "Harvesters Spike", CFrame.new(-1254.800537109375, 143.88555908203125, 1554.2021484375) },
	{ "Statue of Sovereignty", CFrame.new(72.8836669921875, 148.6964874267578, -1028.4193115234375) },
	{ "Sunstone", CFrame.new(-933.259705, 138.143951, -1119.52063) },
	{ "Terrapin", CFrame.new(-143.875244140625, 151.1676025390625, 1909.6070556640625) },
	{ "Vertigo", CFrame.new(-112.007278, -482.901093, 1040.32788) },
	{ "Roslit Volcano", CFrame.new(-1888.52319, 173.847565, 329.238281) },
	{ "Brine", CFrame.new(-1797, -133, -3442) },
	{ "Ancient Isle", CFrame.new(6058, 205, 281) },
	{ "Rod Crafting", CFrame.new(-3160, -737, 1701) },
	{ "The Depths", CFrame.new(568, -694, 1231) },
	{ "Forsaken Shores", CFrame.new(-2498, 147, 1625) },
	{ "Wilson", CFrame.new(2939, 291, 2567) },
	{ "Merlin", CFrame.new(-932, 225, -987) },
	{ "Spike", CFrame.new(-1255, 148, 1554) },
	{ "Expedition Inner Fishing", CFrame.new(20028, 903, 5641) },
	{ "North Expedition", CFrame.new(19537, 152, 5308) },
	{ "Kraken Puzzle 1", CFrame.new(-4307, -608, 2682) },
	{ "Kraken Puzzle 2", CFrame.new(-3794, -545, 1831) },
	{ "Kraken Puzzle 3", CFrame.new(-4287, -668, 1114) },
	{ "Kraken Puzzle 4", CFrame.new(-4955, -564, 1863) },
	{ "Kraken Puzzle 5", CFrame.new(-4291, -951, 1864) },
	{ "Kraken Door", CFrame.new(-4300, -836, 1822) },
	{ "Atlantis", CFrame.new(-4150, -573, 1815) },
	{ "Grand Reef", CFrame.new(-3564, 170, 534) },
}

local items = {
	{ "GPS", CFrame.new(515, 151, 285) },
	{ "Fish Radar", CFrame.new(365, 136, 275) },
	{ "Diving Gear", CFrame.new(370, 136, 250) },
	{ "Bait Crate", CFrame.new(384, 137, 334) },
	{ "Quality Bait Crate", CFrame.new(-174, 144, 1932) },
	{ "Crab Cage", CFrame.new(476, 151, 231) },
	{ "Tidebreaker", CFrame.new(-1640, -214, -2851) },
	{ "Coral Geode", CFrame.new(-1640, -214, -2851) },
	{ "Flippers", CFrame.new(-1640, -214, -2851) },
	{ "Glider", CFrame.new(-1640, -214, -2851) },
	{ "Conception Conch", CFrame.new(-1632, -214, -2862) },
}

local totems = {
	{ "Aurora Totem", CFrame.new(-1811, -137, -3282) },
	{ "Sundial Totem", CFrame.new(-1148, 135, -1075) },
	{ "Windset Totem", CFrame.new(2849, 178, 2702) },
	{ "Smokescreen Totem", CFrame.new(2789, 140, -625) },
	{ "Tempest Totem", CFrame.new(35, 133, 1943) },
	{ "Avalanche Totem", CFrame.new(19710, 487, 6054) },
}

local fragments = {
	{ "Ancient Fragment", CFrame.new(6071.91406, 443.94577, 682.345703) },
	{ "Deep Sea Fragment", CFrame.new(5839.47461, 79.3256454, 384.392517) },
	{ "Solar Fragment", CFrame.new(5802.97705, 135.301514, 404.60788) },
	{ "Earth Fragment", CFrame.new(5968.96582, 272.507874, 848.696899) },
}

local rods = {
	{ "Training Rod", CFrame.new(457.693848, 148.357529, 230.414307, 1, 0, 0, 0, 0.975410998, 0.220393807, 0, -0.220393807, 0.975410998) },
	{ "Plastic Rod", CFrame.new(454.425385, 148.169739, 229.172424, 0.951755166, 0.0709736273, -0.298537821, -3.42726707e-7, 0.972884834, 0.231290117, 0.306858391, -0.220131472, 0.925948203) },
	{ "Lucky Rod", CFrame.new(446.085999, 148.253006, 222.160004, 0.974526405, -0.22305499, 0.0233404674, 0.196993902, 0.901088715, 0.386306256, -0.107199371, -0.371867687, 0.922075212) },
	{ "Kings Rod", CFrame.new(1375.57642, -810.201721, -303.509247, -0.7490201, 0.662445903, -0.0116144121, -0.0837960541, -0.0773290396, 0.993478119, 0.657227278, 0.745108068, 0.113431036) },
	{ "Flimsy Rod", CFrame.new(471.107697, 148.36171, 229.642441, 0.841614008, 0.0774728209, -0.534493923, 0.00678436086, 0.988063335, 0.153898612, 0.540036798, -0.13314943, 0.831042409) },
	{ "Nocturnal Rod", CFrame.new(-141.874237, -515.313538, 1139.04529, 0.161644459, -0.98684907, 0.0000187754631, 0.0000187754631, 0.0000221133232, 1, -0.98684907, -0.161644459, 0.0000221133232) },
	{ "Fast Rod", CFrame.new(447.183563, 148.225739, 220.187454, 0.981104493, 0.0000126492232, 0.193478703, -0.0522461236, 0.962867677, 0.264870107, -0.186291039, -0.269973755, 0.944674432) },
	{ "Carbon Rod", CFrame.new(454.083618, 150.590073, 225.328827, 0.985374212, -0.170404434, 1.41561031e-7, 1.41561031e-7, 1.7285347e-6, 1, -0.170404434, -0.985374212, 1.7285347e-6) },
	{ "Long Rod", CFrame.new(485.695038, 171.656326, 145.746109, -0.630167365, -0.776459217, -5.33461571e-6, 5.33461571e-6, -0.0000112056732, 1, -0.776459217, 0.630167365, 0.0000112056732) },
	{ "Mythical Rod", CFrame.new(389.716705, 132.588821, 314.042847, 0, 1, 0, 0, 0, -1, -1, 0, 0) },
	{ "Midas Rod", CFrame.new(401.981659, 133.258316, 326.325745, 0.16456604, 0.986365497, 0.00103566051, 0.00017541647, 0.00102066994, -0.999999464, -0.986366034, 0.1645661, -5.00679016e-6) },
	{ "Trident Rod", CFrame.new(-1484.34192, -222.325562, -2194.77002, -0.466092706, -0.536795318, 0.703284025, -0.319611132, 0.843386114, 0.43191275, -0.824988723, -0.0234660208, -0.56466186) },
	{ "Rod Of The Depths", CFrame.new(1704, -903, 1439) },
	{ "Phoenix Rod", CFrame.new(5968.96582, 272.507874, 848.696899) },
}

Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
local Window = Rayfield:CreateWindow({
	Name = "Projectsion - Fisch",
	LoadingTitle = "Fisch Auto",
	LoadingSubtitle = "by Projectsion",
	ConfigurationSaving = { Enabled = true, FolderName = "Projectsion", FileName = "fisch" },
})

local function tab(title, icon)
	return Window:CreateTab(title, icon)
end

local function toggle(page, title, fn, default, flag)
	return page:CreateToggle({ Name = title, CurrentValue = default or false, Flag = flag, Callback = fn })
end

local function dropdown(page, title, values, default, fn, flag)
	return page:CreateDropdown({ Name = title, Options = values, CurrentOption = default and { default } or {}, MultipleOptions = false, Flag = flag,
		Callback = function(option)
			local value = type(option) == "table" and option[1] or option
			if value then fn(value) end
		end })
end

local function button(page, title, fn)
	page:CreateButton({ Name = title, Callback = fn })
end

local function slider(page, title, min, max, default, fn, flag)
	page:CreateSlider({ Name = title, Range = { min, max }, Increment = 1, CurrentValue = default, Flag = flag, Callback = fn })
end

local function placeList(page, title, list)
	local names, lookup = {}, {}
	for _, entry in ipairs(list) do
		table.insert(names, entry[1])
		lookup[entry[1]] = entry[2]
	end
	dropdown(page, title, names, nil, function(name)
		if lookup[name] then teleport(lookup[name]) end
	end)
end

local function farm(page, title, key)
	local switch
	switch = toggle(page, title, function(on)
		if not on then
			settings[key] = false
		elseif ensureRod() then
			settings[key] = true
			notify(title, "Started")
		else
			settings[key] = false
			notify("No rod", "Put a rod in your inventory first. " .. title .. " is off.")
			switch:Set(false)
		end
	end, false, key)
	switches[key] = switch
end

local fishing = tab("Fishing", "fish")
farm(fishing, "Auto cast", "autoCast")
dropdown(fishing, "Cast mode", { "Legit", "Remote", "Fast" }, "Legit", function(v) settings.castMode = v end, "castMode")
slider(fishing, "Cast power", 10, 100, 100, function(v) settings.castPower = v end, "castPower")
farm(fishing, "Auto shake", "autoShake")
dropdown(fishing, "Shake mode", { "Enter", "Click", "Remote" }, "Enter", function(v) settings.shakeMode = v end, "shakeMode")
farm(fishing, "Auto reel", "autoReel")
button(fishing, "Sell all (remote)", sellAll)
toggle(fishing, "Sell item in hand", function(on) settings.sellHand = on end, false, "sellHand")

local me = tab("Player", "user")
toggle(me, "Noclip", setNoclip)
me:CreateInput({ Name = "Noclip key", PlaceholderText = "N", RemoveTextAfterFocusLost = false, Callback = function(text)
	local ok, key = pcall(function() return Enum.KeyCode[string.upper(text)] end)
	if ok and key then noclipKey = key end
end })
toggle(me, "Freeze", function(on)
	local hrp = root()
	if hrp then hrp.Anchored = on end
end)
toggle(me, "Walk on water", setWaterWalk)
toggle(me, "Remove oxygen and temperature", function(on) settings.removeGauges = on end)
toggle(me, "Anti AFK", function(on)
	settings.antiAfk = on
	local afk = events("afk")
	if on and afk then afk:Destroy() end
end, true, "antiAfk")
button(me, "Force reset", function()
	local drown = events("drown")
	if drown then drown:FireServer(0) end
end)
button(me, "Hop to a small server", serverHop)

local visuals = tab("Visuals", "eye")
toggle(visuals, "FPS and ping", setStats)
toggle(visuals, "Fish radar", function(on)
	for _, gui in ipairs(CollectionService:GetTagged("radarTag")) do
		if gui:IsA("BillboardGui") or gui:IsA("SurfaceGui") then gui.Enabled = on end
	end
end)
toggle(visuals, "Remove fog", setFog)
toggle(visuals, "Always day", function(on) settings.forceDay = on end)

local places = tab("Teleports", "map-pin")
placeList(places, "Islands", islands)
placeList(places, "Items", items)
placeList(places, "Totems", totems)
placeList(places, "Fragments", fragments)
placeList(places, "Rods", rods)
button(places, "Jack Marrow", function()
	teleport(CFrame.new(-2825.10229, 214.454575, 1517.53162, -0.411731094, -6.56982877e-8, 0.911305368, -7.25599421e-8, 1, 3.93096613e-8, -0.911305368, -4.99392563e-8, -0.411731094))
end)

local shop = tab("Shop", "shopping-cart")
local luck = { ["10 min - 5k"] = 1, ["20 min - 10k"] = 2, ["30 min - 15k"] = 3, ["1 hour - 30k"] = 6, ["2 hours - 60k"] = 12, ["3 hours - 90k"] = 18 }
dropdown(shop, "Buy luck", { "10 min - 5k", "20 min - 10k", "30 min - 15k", "1 hour - 30k", "2 hours - 60k", "3 hours - 90k" }, nil, function(v)
	if luck[v] then merlinBuy("luck", luck[v]) end
end)
local relics = 1
slider(shop, "Relics (11k each)", 1, 30, 1, function(v) relics = math.floor(v) end)
button(shop, "Buy relics", function() merlinBuy("power", relics) end)
button(shop, "Repair treasure maps", repairMaps)
button(shop, "Collect treasure", collectTreasure)

local ZONES = {
	{"2hollis Concert", 2056, -638, 2184},
	{"Abaia's Chamber", 3366, 1578, 940},
	{"Above the Clouds", 1496, 2623, -1726},
	{"Abyssal Zenith", -12932, -11004, 109},
	{"Abyssal Zenith - Astral Cavern", -13810, -11546, 108},
	{"Advent Event", 374, 177, 389},
	{"Aether", -97, -650, 964},
	{"Ancient Archives", -3137, -781, 1853},
	{"Ancient Isle", 5943, 328, 339},
	{"Anglerfish Abyss", -10672, -9318, 262},
	{"Apollo's Song of Light", -8786, -2727, 741},
	{"Ashbrook Town", -5159, 194, -1451},
	{"Atlantean Storm", -3497, 268, 314},
	{"Atlantis", -4006, -694, 1013},
	{"Bellona's Frenzy of War", -8794, -2161, 668},
	{"Birch Cay", 1741, 152, -2419},
	{"Blue Moon - First Sea", 2717, 118, 2539},
	{"Boreal Hollow", 902, -2598, 1580},
	{"Boreal Pines", 21606, 478, 3996},
	{"Boreal Pines - Astral Cavern", 21872, -128, 4285},
	{"Brine Pool", -1788, -119, -3384},
	{"Calm Zone", -4302, -11167, 3915},
	{"Carrot Garden", 3709, -1080, -1094},
	{"Castaway Cliffs", 460, 236, -1939},
	{"Challenger's Deep", -619, -3396, -785},
	{"Collapsed Ruins", 3143, -1052, 1625},
	{"Coral Bastion", 2494, -1032, 843},
	{"Crimson Cavern", -995, -281, -4940},
	{"Crowned Ruins", 3123, -1052, 2084},
	{"Cryogenic Canal", 19842, 622, 5647},
	{"Cryogenic Canal - Astral Cavern", -1850, -254, 3986},
	{"Cryoshock Cellar", 15015, -723, -23824},
	{"Crystal Cove", 1371, -587, 2398},
	{"Crystal Fissure", 21713, 123, 4000},
	{"Cultist Lair", 4346, -2035, -4675},
	{"Cultist Lair - Entrance", 50, -281, 1892},
	{"Desolate Deep", -1362, -287, -3114},
	{"Desolate Deep Buoy", -790, 60, -3102},
	{"Desolate Race", -6250, -2524, -5764},
	{"Detonator's Rest", -1404, -844, -3482},
	{"Dr. It Fish's Lair", -863, -225, -2690},
	{"Drylands", -6304, 581, -1202},
	{"Dunehaven", -6544, 240, -1832},
	{"Earmark Island", 1233, 204, 535},
	{"Enchanted Crevice", 780, -656, -436},
	{"Ethereal Abyss", -3725, -598, 1825},
	{"Ethereal Trial", -3803, -664, 1831},
	{"Everturn Forest", 2475, 267, -2515},
	{"Everturn Forest (Night)", 2484, -134, -2493},
	{"Everturn Forest - Astral Cavern", 2522, -118, -2476},
	{"Executive Headquarters", -33, -238, 211},
	{"Forgotten Temple", -5107, -1710, -9860},
	{"Forsaken Shores", -3016, 395, 1627},
	{"Forsaken Shores Ocean", -3371, 465, 1553},
	{"Freezing Waters", 15395, 338, -23872},
	{"Frigid Cavern", 19903, 479, 5356},
	{"Frozen Furnace", 19927, 124, 5483},
	{"Ghosts Tavern", 339, 842, -6894},
	{"Gift Chute", 17269, -740, -14794},
	{"Gingerbread Town", 14614, 294, -14096},
	{"Glacial Grotto", 20016, 945, 5638},
	{"Glacial Ridge", 15495, 174, -23866},
	{"Gloomy Crevice", -82, -2631, -11797},
	{"Glorp's Hideout", -1718, 160, 488},
	{"Grand Reef", -3618, 268, 502},
	{"Haddock Rock", -555, 152, -459},
	{"Hades' Underworld of Indefinite", -8587, -4029, 405},
	{"Hall of Whispers", 4313, -2245, -4683},
	{"Harvesters Spike", -1304, 152, 1570},
	{"Haunted Cemetery", -7192, 17781, -14699},
	{"Hawaii", -1362, 17, -39998},
	{"Heaven", 1467, 9000, -1687},
	{"Igloo", 14618, -1228, -23756},
	{"Inner Tidefall Castle", 4537, -1091, 924},
	{"Keepers Altar", 1264, -766, -69},
	{"Kraken Lair", -4291, -949, 2076},
	{"Living Garden", -2405, -254, -2953},
	{"Lost Jungle", -2760, 165, -2109},
	{"Lower Deep", 1259, -2567, -11581},
	{"Luminescent Cavern", -1009, -318, -4374},
	{"Mariana's Veil", -5693, -7313, 590},
	{"Merlins Hut", -931, 226, -992},
	{"Mermaid Cove", -3964, -1279, 529},
	{"Merrylight Meadow", 14624, -8, -11696},
	{"Mineshaft", -477, -808, -138},
	{"Monty's Lab", -10260, -476, 994},
	{"Moosewood", 517, 165, 274},
	{"Moosewood Village", 468, 193, 257},
	{"Mossjaw Rest", -4849, -1784, -10171},
	{"Mushgrove", 2661, 152, -748},
	{"Mushgrove Alligator", 2689, 122, -694},
	{"Mushgrove Fallen Tower", 2643, 132, -816},
	{"Mushgrove Tower", 2519, 159, -892},
	{"Mysterious Crack", -1109, -295, -3279},
	{"Mysterious River", -1021, -300, -3749},
	{"Nate's Cave", -440, -821, -1323},
	{"Nearby Ancient Isle", 4648, -41, -1417},
	{"Nectar Den", -2024, -250, -3197},
	{"Nevermoor", 20232, 11, 6122},
	{"North Pole", 17232, 1126, -14361},
	{"Northern Summit", 19824, 138, 5292},
	{"Northstar Castle", 14997, 251, -23600},
	{"Northstar Station", 15930, 174, -24026},
	{"Northstar Village", 14920, 230, -23628},
	{"Obsidian Pocket", 109, -6423, 105},
	{"Obsidian Trench", -1664, -12354, -99},
	{"Olympian Fissure", -8828, -4273, -555},
	{"Oscar's Locker", 122, -439, 3786},
	{"Outer Deep", 519, -2022, -13212},
	{"Outside Ancient Archives", -3137, -686, 2221},
	{"Overgrowth Caves", 19903, 324, 5292},
	{"Passage of Oaths", 4313, -2463, -4683},
	{"Phantasmal Zone", 45837, -343, -3014},
	{"Poseidon Temple", -4026, -538, 899},
	{"Poseidon Trial", -3754, -561, 1083},
	{"Poseidon's Storm of Floods", -8844, -3131, 700},
	{"Roslit", -1684, 339, 440},
	{"Roslit Bay", -1511, -467, 534},
	{"Roslit Bay Volcano", -1988, 404, 246},
	{"Roslit Hamlet", -1460, 149, 702},
	{"Roslit Pond", -1781, 179, 623},
	{"Roslit Volcano", -1967, 226, 263},
	{"Scoria Mines", -4698, -687, -2011},
	{"Scoria Reach", -5219, 392, -1520},
	{"Scoria Volcano", -5467, 159, -1563},
	{"Shark Sanctuary", -4012, -1845, -907},
	{"Skycrest", 3144, 1717, 950},
	{"Snowburrow", 2790, 128, 2574},
	{"Snowcap", 2834, -112, 2663},
	{"Snowcap Cave", 2860, 157, 2627},
	{"Snowcap Island - Astral Cavern", 2646, -391, 2461},
	{"Snowfall Village", 17407, 260, -14240},
	{"Sovereignty Mines", 8, 73, -1100},
	{"Statue Of Sovereignty", -32, 204, -1135},
	{"Stranger's Home", 14614, -58, -16870},
	{"Sunken Depths", -4961, -772, 1824},
	{"Sunken Reliquary", 2947, -1091, 79},
	{"Sunken Trial", -4934, -588, 1844},
	{"Sunstone", -1048, 232, -1165},
	{"Sunstone Rift", -947, -566, -1318},
	{"Terrapin", 58, 150, 1940},
	{"Terrapin Island Cave", 49, 161, 2014},
	{"Thalassar's Secret", 2879, -549, 1263},
	{"The Arch", 1083, 204, -1293},
	{"The Bunker", 1823, -338, -2400},
	{"The Deep", 7313, -4124, -18028},
	{"The Depths", 999, -748, 1308},
	{"The Depths - Maze", 1163, -812, 1319},
	{"The Keeper's Secret", 2233, -806, 1036},
	{"The Laboratory", -1944, 303, -512},
	{"The Sanctum", 4442, -2680, -4680},
	{"The Shady Bazaar", -2921, -970, 6038},
	{"The Void", -32103, 10006, -23310},
	{"Tidefall", 3692, -1091, 951},
	{"Tidefall Castle", 3972, -1091, 942},
	{"Tinsel Timberlands", 14614, 294, -16009},
	{"Toxic Cave", -2988, 122, -2091},
	{"Toxic Grove", -2624, -274, -2443},
	{"Toy Factory", 14518, 228, -23733},
	{"Treasure Island", 8385, 154, -17250},
	{"Trident", -1482, -213, -2218},
	{"Trident Entrance", -1480, -206, -2300},
	{"Trident Vault", -1771, -399, -2138},
	{"Underground Music Venue", 2048, -632, 2472},
	{"Underwater Cave", 3225, -476, 925},
	{"Underwater Opening", 3225, 204, 925},
	{"Upper Snowcap", 2797, 460, 2579},
	{"Veil Research Platform", -1950, 124, -330},
	{"Veil of the Forsaken", -2256, -11375, 6873},
	{"Verdant Pocket", -2171, -314, -3048},
	{"Vertigo", -45, -717, 1403},
	{"Vertigo Dip", 115, -748, 1226},
	{"Volcanic Vents", -3066, -2339, 1996},
	{"Winter Village", 22749, 174, -24251},
	{"Zero Pocket", 20304, -4, 6197},
	{"Zeus Trial", -4239, -934, 2655},
	{"Zeus's Sanctuary", -4308, -621, 2717},
	{"Zeus's Thunder of Chaos", -8844, -3432, 700},
}

local NPCS = {
	{"Appraiser", 453, 151, 207},
	{"Daily Challenger", 625, 164, 212},
	{"Daily Shopkeeper", 224, 139, 16},
	{"Inn Keeper", 487, 151, 231},
	{"Lantern Keeper", 716, 168, 336},
	{"Marc Merchant", 466, 151, 224},
	{"Moosewood Angler", 480, 151, 302},
	{"Moosewood Shipwright", 358, 134, 258},
	{"Moosewood Skin Merchant", 416, 135, 189},
	{"Phineas", 470, 151, 278},
	{"Pierre", 391, 135, 197},
}

local SHOP_ITEMS = {
	{"Basic Diving Gear", 369, 133, 250},
	{"Carbon Rod", 454, 151, 225},
	{"Clearcast Totem", 701, 251, 304},
	{"Crew Bobber", 614, 164, 217},
	{"Crew Lantern", 609, 170, 203},
	{"Crew Rod", 618, 162, 237},
	{"Fast Rod", 447, 148, 220},
	{"Fish Radar", 366, 135, 274},
	{"Flimsy Rod", 471, 148, 230},
	{"GPS", 518, 149, 285},
	{"Long Rod", 486, 172, 146},
	{"Lucky Rod", 446, 148, 222},
	{"Plastic Rod", 454, 148, 229},
	{"Training Rod", 458, 148, 230},
}
local extraCleanup = (function()
local S = settings
local LP = player
local ReplicatedStorage = RS
local UserInputService = UIS
local Camera = workspace.CurrentCamera
local getChar, getHum, getRoot = character, humanoid, root
local baseNotify = notify
local function notify(message) baseNotify("Projectsion", tostring(message)) end
local Config = {}
local catches = 0
local espParent = (gethui and gethui()) or player:WaitForChild("PlayerGui")

for key, value in pairs({
	snapReel = true, perfect = true, castDelay = 1, stuckReset = true, stuckTime = 60, freeze = false,
	autoEquip = false, autoSell = false, sellMinutes = 10, walkOn = false, walkValue = 40, jumpOn = false, jumpValue = 90,
	infJump = false, fly = false, flySpeed = 80, waterWalk = false, espPlayers = false, espNpc = false, espZones = false,
	fullbright = false, noFog = false, tpPlatform = true, hookUrl = "", hookCatch = false, hookStats = false, hookMinutes = 10,
	fpsBoost = false, instantReel = false, instantDelay = 1, legitCast = false, quickRecast = false, shakeMs = 50, shakeClick = false,
	lockSpot = false, autoZone = false, zoneName = "", stopAt = 0, sellAt = 0, stopBase = 0, safeTp = true,
	oxygen = false, autoTotem = false, totemName = "", totemMinutes = 15, autoClaim = false, totemBusy = false, reelDone = false,
}) do
	S[key] = value
end

local function new(class, props)
	local object = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do object[k] = v end
	object.Parent = parent
	return object
end

local offScripts = {}
local function restoreOxygen()
	for d in pairs(offScripts) do
		if d.Parent then d.Disabled = false end
	end
	table.clear(offScripts)
end
local off = offScripts

local function hubRod(tool)
	return tool:IsA("Tool") and tool:FindFirstChild("values") ~= nil and tool:FindFirstChild("events") ~= nil
		and (tool.values:FindFirstChild("casted") ~= nil)
end

local function equippedRod()
	local c = getChar()
	if not c then return nil end
	for _, t in ipairs(c:GetChildren()) do
		if hubRod(t) then return t end
	end
end

local function playerStat(name)
	local ok, v = pcall(function()
		return workspace.PlayerStats[LP.Name].T[LP.Name].Stats[name].Value
	end)
	return ok and v or nil
end

local function hubEquip()
	if equippedRod() then return true end
	local hum, bp = getHum(), LP:FindFirstChildOfClass("Backpack")
	if not hum or not bp then return false end
	local wanted, pick = playerStat("rod"), nil
	for _, t in ipairs(bp:GetChildren()) do
		if hubRod(t) then
			pick = pick or t
			if t.Name == wanted then pick = t break end
		end
	end
	if pick then
		hum:EquipTool(pick)
		return true
	end
	return false
end
local biteStates
pcall(function()
	biteStates = require(ReplicatedStorage.shared.modules.fishing.BiteTypes).RodState
end)

local remoteCache = {}
local function netRemote(kind, name)
	local key = kind .. "/" .. name
	if remoteCache[key] and remoteCache[key].Parent then return remoteCache[key] end
	local r
	pcall(function()
		r = ReplicatedStorage.packages.Net:FindFirstChild(key)
	end)
	if not r then
		pcall(function()
			local Net = require(ReplicatedStorage.packages.Net)
			if kind == "RF" then
				r = Net:RemoteFunction(name, -1)
			else
				r = Net:RemoteEvent(name, -1)
			end
		end)
	end
	remoteCache[key] = r
	return r
end

local function reelGui()
	local pg = LP:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("reel")
	if g and g.Enabled then return g end
end

local function shakeGui()
	local pg = LP:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("shakeui")
	if g and g.Enabled then return g end
end
local function isFishing(rod)
	local casted = rod.values:FindFirstChild("casted")
	return (casted and casted.Value == true) or rod:FindFirstChild("bobber") ~= nil
end

local function resetRod()
	local r = netRemote("RE", "FishingRod/Reset")
	if r then r:FireServer() return true end
	return false
end

local casting, lastCast, lastActivity, castWarned = false, 0, tick(), false
local reelModule, reelTried

local function castOnce()
	local rod, hum = equippedRod(), getHum()
	if casting or not rod or not hum or hum.Health <= 0 then return end
	if hum:GetState() == Enum.HumanoidStateType.Swimming then return end
	if LP:GetAttribute("BlockCast") or LP:GetAttribute("RodEquipInProgress") or rod:GetAttribute("BlockCast") then return end
	if isFishing(rod) or reelGui() or shakeGui() or (reelModule and reelModule.ActiveReel) then return end
	local state = rod.values:FindFirstChild("state")
	if state and biteStates and biteStates.Casting and state.Value >= biteStates.Casting then return end

	local rf = netRemote("RF", "FishingRod/Cast")
	if not rf then
		if not castWarned then
			castWarned = true
			notify("FishingRod/Cast remote not found")
		end
		return
	end

	casting = true
	lastCast, lastActivity = tick(), tick()
	task.spawn(function()
		local ok, res = pcall(function()
			return rf:InvokeServer(S.castPower, S.perfect)
		end)
		if not ok or not res then
			lastCast = tick() + 2
		end
		casting = false
	end)
end
local lastShake = 0
local function doShake()
	local g = shakeGui()
	local zone = g and g:FindFirstChild("safezone")
	local button = zone and zone:FindFirstChild("button")
	if not button then
		if GuiService.SelectedObject and GuiService.SelectedObject.Name == "button" then
			GuiService.SelectedObject = nil
		end
		return
	end
	lastActivity = tick()
	if tick() - lastShake < S.shakeMs / 1000 then return end
	lastShake = tick()
	if S.shakeClick and firesignal then
		pcall(firesignal, button.MouseButton1Click)
		return
	end
	local ok = pcall(function()
		button.Selectable = true
		GuiService.SelectedObject = button
		VIM:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
		VIM:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
	end)
	if not ok and firesignal then
		pcall(firesignal, button.MouseButton1Click)
	end
end

local holding, lastBarX = false, nil
local function setHold(down)
	if holding == down or not VIM then return end
	holding = down
	local vp = Camera.ViewportSize
	pcall(function()
		VIM:SendMouseButtonEvent(vp.X * 0.88, vp.Y * 0.25, 0, down, game, 0)
	end)
end

local wasReeling, legitHolding = false, false

local gcList, lastGc = {}, 0
local reelEngine = "Waiting"

local function gcReel()
	if not getgc or not reelGui() then
		table.clear(gcList)
		return nil
	end
	if #gcList == 0 and tick() - lastGc > 0.5 then
		lastGc = tick()
		for _, v in ipairs(getgc(true)) do
			if type(v) == "table" and rawget(v, "fishPosition") ~= nil and rawget(v, "barPosition") ~= nil then
				table.insert(gcList, {reel = v, first = v.fishPosition})
			end
		end
	end
	if #gcList == 1 then return gcList[1].reel end
	for _, c in ipairs(gcList) do
		if c.reel.fishPosition ~= c.first then return c.reel end
	end
end

local function getReel()
	if S.method ~= "NoirHub" then return nil end
	if not reelTried then
		reelTried = true
		pcall(function()
			reelModule = require(ReplicatedStorage.client.legacyControllers.ReelController)
		end)
	end
	if type(reelModule) == "table" and type(reelModule.ActiveReel) == "table" then
		return reelModule.ActiveReel, "Controller"
	end
	local r = gcReel()
	if r then return r, "Memory" end
end

local function lockReel(r)
	pcall(function()
		local target = r.fishPosition
		if target == nil then return end
		r.barPosition = target
		r.onbar = true
		for k, v in pairs(r) do
			if type(k) == "string" then
				local key = k:lower()
				if type(v) == "number" and key:find("bar") and key:find("vel") then
					r[k] = 0
				elseif type(v) == "boolean" and (key == "perfect" or key == "isperfect") then
					r[k] = true
				end
			end
		end
	end)
end

local reelSeen = setmetatable({}, {__mode = "k"})
local reelEnded = setmetatable({}, {__mode = "k"})
local reelInfo = "No reel object seen yet"

local function describeReel(r)
	local out = {}
	pcall(function()
		for k, v in pairs(r) do
			table.insert(out, tostring(k) .. " : " .. type(v) .. " = " .. tostring(v))
		end
		local meta = getmetatable(r)
		local index = meta and rawget(meta, "__index")
		if type(index) == "table" then
			for k, v in pairs(index) do
				table.insert(out, "method " .. tostring(k) .. " : " .. type(v))
			end
		end
	end)
	table.sort(out)
	return table.concat(out, "\n")
end

local function reelObjectStep()
	if S.method ~= "NoirHub" or not (S.autoReel or S.instantReel) then return false end
	local r, engine = getReel()
	if not r then return false end
	wasReeling, lastActivity, reelEngine = true, tick(), engine
	if not reelSeen[r] then
		reelSeen[r] = tick()
		reelInfo = describeReel(r)
	end
	if reelEnded[r] then return true end
	lockReel(r)
	if S.instantReel and r.ready ~= false and tick() - reelSeen[r] >= S.instantDelay then
		reelEnded[r] = true
		local ok, err = pcall(function() r:EndMinigame(true) end)
		if not ok then
			reelEnded[r] = nil
			S.instantReel = false
			if switches.instant then switches.instant:Set(false) end
			notify("Instant Reel does not work on this game version")
			warn("[Projectsion] EndMinigame", err)
		end
	end
	return true
end
local function doReel(dt)
	if S.method ~= "NoirHub" then
		if not legitHolding then setHold(false) end
		return
	end
	if reelObjectStep() then
		if not legitHolding then setHold(false) end
		return
	end
	local g = S.autoReel and reelGui()
	local bar = g and g:FindFirstChild("bar")
	local fish = bar and bar:FindFirstChild("fish")
	local pbar = bar and bar:FindFirstChild("playerbar")
	if not fish or not pbar then
		if not legitHolding then setHold(false) end
		lastBarX = nil
		return
	end
	wasReeling, lastActivity, reelEngine = true, tick(), "GUI backup"
	local barX = pbar.AbsolutePosition.X + pbar.AbsoluteSize.X / 2
	local fishX = fish.AbsolutePosition.X + fish.AbsoluteSize.X / 2
	local vel = (lastBarX and dt > 0) and (barX - lastBarX) / dt or 0
	lastBarX = barX
	setHold(fishX - (barX + vel * 0.12) > 0)
	if S.snapReel then
		pbar.Position = UDim2.new(fish.Position.X.Scale, fish.Position.X.Offset, pbar.Position.Y.Scale, pbar.Position.Y.Offset)
	end
end

local function legitCast()
	local rod, root = equippedRod(), getRoot()
	if casting or not rod or not root or isFishing(rod) or reelGui() or shakeGui() then return end
	casting, legitHolding = true, true
	lastCast, lastActivity = tick(), tick()
	task.spawn(function()
		pcall(function()
			setHold(true)
			local start = tick()
			local goal = math.min(S.castPower / 100, 0.95)
			while running and tick() - start < 6 do
				task.wait()
				if root:FindFirstChild("thunderpower") and tick() - start > 0.4 then break end
				local gauge = root:FindFirstChild("power")
				local powerbar = gauge and gauge:FindFirstChild("powerbar")
				local bar = powerbar and powerbar:FindFirstChild("bar")
				if bar and tick() - start > 0.15 and bar.Size.Y.Scale >= goal then break end
			end
		end)
		setHold(false)
		legitHolding, casting = false, false
		lastCast = tick()
	end)
end
local spotCF
local platform, savedCF

local function removePlatform()
	if platform then platform:Destroy() platform = nil end
end

function Config.guard(back, pad, dest)
	Config.tpToken = (Config.tpToken or 0) + 1
	local token, hum = Config.tpToken, getHum()
	if not S.safeTp or not hum then return end
	local best = hum.Health
	task.spawn(function()
		while running and S.safeTp and token == Config.tpToken do
			task.wait(0.1)
			local root = getRoot()
			if not root or getHum() ~= hum or hum.Health <= 0 then return end
			best = math.max(best, hum.Health)
			local hurt = best - hum.Health >= hum.MaxHealth * 0.2
			if (root.Position - dest).Magnitude > 150 then
				if root.AssemblyLinearVelocity.Y > -60 then return end
				hurt = true
			end
			if hurt then
				removePlatform()
				root.AssemblyLinearVelocity = Vector3.new()
				root.CFrame = back
				if pad then
					platform = new("Part", {
						Parent = workspace, Name = "ProjectsionPlatform", Anchored = true,
						Size = Vector3.new(14, 1, 14), Transparency = 0.6,
						Color = Color3.fromRGB(130, 100, 235), CFrame = pad,
					})
				end
				if S.lockSpot then spotCF = back end
				notify("Unsafe spot, returned you")
				return
			end
		end
	end)
end

local function hubTeleport(pos, name, noPlatform)
	local root = getRoot()
	if not root then notify("Character not ready") return end
	local back, pad = root.CFrame, platform and platform.CFrame
	Config.tpToken = (Config.tpToken or 0) + 1
	removePlatform()
	task.spawn(function()
		pcall(function() LP:RequestStreamAroundAsync(pos, 5) end)
		root = getRoot()
		if not root then return end
		root.AssemblyLinearVelocity = Vector3.new()
		root.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
		if S.lockSpot then spotCF = root.CFrame end
		if S.tpPlatform and not noPlatform then
			platform = new("Part", {
				Parent = workspace, Name = "ProjectsionPlatform", Anchored = true,
				Size = Vector3.new(14, 1, 14), Transparency = 0.6,
				Color = Color3.fromRGB(130, 100, 235),
				CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)),
			})
		end
		notify("Moved to " .. (name or "position") .. "")
		Config.guard(back, pad, pos)
	end)
end
local function fireGui(btn)
	if not btn then return false end
	if getconnections then
		for _, sig in ipairs({btn.MouseButton1Click, btn.Activated}) do
			local list = getconnections(sig)
			if #list > 0 then
				for _, c in ipairs(list) do
					if c.Fire then c:Fire() elseif c.Function then task.spawn(c.Function) end
				end
				return true
			end
		end
	end
	if firesignal then
		firesignal(btn.MouseButton1Click)
		return true
	end
	return false
end

local function inventory()
	local pg = LP:FindFirstChild("PlayerGui")
	local bp = pg and pg:FindFirstChild("backpack")
	return bp and bp:FindFirstChild("inventory")
end

local function hubSellAll()
	local inv = inventory()
	local top = inv and inv:FindFirstChild("TopButtons")
	local sell = top and top:FindFirstChild("Sell")
	if not sell then notify("Sell All button not found") return end
	if not fireGui(sell) then notify("Executor lacks firesignal/getconnections") return end
	task.spawn(function()
		local conf = inv:FindFirstChild("Confirmation")
		local t = tick()
		while conf and not conf.Visible and tick() - t < 2 do task.wait(0.05) end
		if conf and conf.Visible then
			task.wait(0.15)
			fireGui(conf:FindFirstChild("Confirm"))
			notify("Sale confirmed")
		else
			notify("No confirmation window (may need a gamepass)")
		end
	end)
end

local function appraise()
	local inv = inventory()
	local top = inv and inv:FindFirstChild("TopButtons")
	if not fireGui(top and top:FindFirstChild("Appraise")) then
		notify("Could not press Appraise")
	else
		notify("Appraise pressed")
	end
end

local function firePromptNear(pos, radius)
	if not fireproximityprompt then notify("Executor lacks fireproximityprompt") return end
	task.delay(0.8, function()
		local folder = workspace:FindFirstChild("world")
		folder = folder and folder:FindFirstChild("interactables")
		if not folder then return end
		local best, dist = nil, radius
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Parent then
				local p = d.Parent
				local at = p:IsA("BasePart") and p.Position or (p:IsA("Model") and p:GetPivot().Position)
				if at and (at - pos).Magnitude < dist then
					best, dist = d, (at - pos).Magnitude
				end
			end
		end
		if best then fireproximityprompt(best) else notify("Shop prompt not found, press it yourself") end
	end)
end
local waterPad
local flyBV, flyBG
local noclipParts = {}
local defaultSpeed, defaultJump

local function stopFly()
	if flyBV then flyBV:Destroy() flyBV = nil end
	if flyBG then flyBG:Destroy() flyBG = nil end
	local hum = getHum()
	if hum then hum.PlatformStand = false end
end

local function flyStep()
	local root, hum = getRoot(), getHum()
	if not root or not hum then return end
	if not flyBV or flyBV.Parent ~= root then
		stopFly()
		flyBV = new("BodyVelocity", {Parent = root, MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.new()})
		flyBG = new("BodyGyro", {Parent = root, MaxTorque = Vector3.new(1e9, 1e9, 1e9), P = 3e4, CFrame = root.CFrame})
	end
	hum.PlatformStand = true
	local cf = Camera.CFrame
	local dir = Vector3.new()
	local md = hum.MoveDirection
	if md.Magnitude > 0 then
		local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if flat.Magnitude > 0 then
			flat = flat.Unit
			dir = cf.LookVector * md:Dot(flat) + cf.RightVector * md:Dot(Vector3.new(-flat.Z, 0, flat.X))
		end
	end
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
	end
	flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * S.flySpeed or Vector3.new()
	flyBG.CFrame = cf
end

local function waterSurface(pos)
	local best
	for _, w in ipairs(CollectionService:GetTagged("PartWater")) do
		if w:IsA("BasePart") then
			local lp = w.CFrame:PointToObjectSpace(pos)
			if math.abs(lp.X) <= w.Size.X / 2 and math.abs(lp.Z) <= w.Size.Z / 2 then
				local top = w.Position.Y + w.Size.Y / 2
				if pos.Y > top - 2 and (not best or top > best) then best = top end
			end
		end
	end
	if not best then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = {workspace.Terrain}
		rp.IgnoreWater = false
		local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), rp)
		if hit and hit.Material == Enum.Material.Water then best = hit.Position.Y end
	end
	return best
end

local function waterStep()
	local root = getRoot()
	local top = root and waterSurface(root.Position)
	if not top then
		if waterPad then waterPad:Destroy() waterPad = nil end
		return
	end
	if not waterPad then
		waterPad = new("Part", {Parent = workspace, Name = "ProjectsionWaterPad", Anchored = true, Transparency = 1, Size = Vector3.new(16, 1, 16)})
	end
	waterPad.CFrame = CFrame.new(root.Position.X, top - 0.4, root.Position.Z)
end
local espFolder = new("Folder", {Parent = espParent, Name = "ProjectsionESP"})
local espItems = {players = {}, npc = {}, zones = {}}

local function dropEsp(kind, key)
	local e = espItems[kind][key]
	if not e then return end
	for _, o in ipairs(e.objs) do o:Destroy() end
	espItems[kind][key] = nil
end

local function clearEsp(kind)
	for key in pairs(espItems[kind]) do dropEsp(kind, key) end
end

local function upsertEsp(kind, key, text, color, make)
	local e = espItems[kind][key]
	if e then
		for _, o in ipairs(e.objs) do
			if not o.Parent then
				dropEsp(kind, key)
				e = nil
				break
			end
		end
	end
	if not e then
		local adornee, objs = make()
		local b = new("BillboardGui", {
			Parent = espFolder, Adornee = adornee, AlwaysOnTop = true,
			Size = UDim2.fromOffset(220, 30), MaxDistance = 1e6,
		})
		local l = new("TextLabel", {
			Parent = b, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = color,
			TextStrokeTransparency = 0.2, Text = text,
		})
		table.insert(objs, b)
		e = {label = l, objs = objs}
		espItems[kind][key] = e
	end
	e.label.Text = text
end

local function refreshEsp()
	local root = getRoot()
	local function dist(p)
		return root and math.floor((p - root.Position).Magnitude) or 0
	end
	local seen = {players = {}, npc = {}, zones = {}}
	if S.espPlayers then
		for _, plr in ipairs(Players:GetPlayers()) do
			local c = plr ~= LP and plr.Character
			local hrp = c and c:FindFirstChild("HumanoidRootPart")
			if hrp then
				seen.players[hrp] = true
				upsertEsp("players", hrp, plr.DisplayName .. " [" .. dist(hrp.Position) .. "]", C.Accent, function()
					local h = new("Highlight", {Parent = c, Adornee = c, FillTransparency = 0.7, FillColor = C.Accent2, OutlineColor = C.Accent})
					return hrp, {h}
				end)
			end
		end
	end
	if S.espNpc then
		for _, n in ipairs(NPCS) do
			local p = Vector3.new(n[2], n[3], n[4])
			seen.npc[n[1]] = true
			upsertEsp("npc", n[1], n[1] .. " [" .. dist(p) .. "]", Color3.fromRGB(255, 210, 120), function()
				local a = new("Attachment", {Parent = workspace.Terrain, Position = p + Vector3.new(0, 3, 0)})
				return a, {a}
			end)
		end
	end
	if S.espZones then
		local z = workspace:FindFirstChild("zones")
		z = z and z:FindFirstChild("fishing")
		for _, part in ipairs(z and z:GetChildren() or {}) do
			if part:IsA("BasePart") then
				seen.zones[part] = true
				upsertEsp("zones", part, part.Name .. " [" .. dist(part.Position) .. "]", Color3.fromRGB(120, 230, 255), function()
					return part, {}
				end)
			end
		end
	end
	for kind, list in pairs(espItems) do
		for key in pairs(list) do
			if not seen[kind][key] then dropEsp(kind, key) end
		end
	end
end

local lightBackup, fogBackup = {}, {}
local function setFullbright(on)
	S.fullbright = on
	if on then
		for _, k in ipairs({"Ambient", "OutdoorAmbient", "Brightness", "ClockTime"}) do lightBackup[k] = Lighting[k] end
	else
		for k, v in pairs(lightBackup) do Lighting[k] = v end
		table.clear(lightBackup)
	end
end

local function setNoFog(on)
	S.noFog = on
	if not on then
		for inst, v in pairs(fogBackup) do
			if inst.Parent then inst[v[1]] = v[2] end
		end
		table.clear(fogBackup)
	end
end

local function lightingStep()
	if S.fullbright then
		Lighting.Ambient = Color3.fromRGB(190, 190, 190)
		Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
	end
	if S.noFog then
		if not fogBackup[Lighting] then fogBackup[Lighting] = {"FogEnd", Lighting.FogEnd} end
		Lighting.FogEnd = 1e9
		for _, a in ipairs(Lighting:GetChildren()) do
			if a:IsA("Atmosphere") and a.Density > 0 then
				fogBackup[a] = fogBackup[a] or {"Density", a.Density}
				a.Density = 0
			end
		end
	end
end

local effectsBackup = {}
local function setFpsBoost(on)
	S.fpsBoost = on
	if on then
		for i, d in ipairs(workspace:GetDescendants()) do
			if (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")) and d.Enabled then
				d.Enabled = false
				effectsBackup[d] = true
			end
			if i % 4000 == 0 then task.wait() end
		end
	else
		for d in pairs(effectsBackup) do
			if d.Parent then d.Enabled = true end
		end
		table.clear(effectsBackup)
	end
end
local httpRequest = (syn and syn.request) or http_request or request

local function sendHook(title, desc)
	if S.hookUrl == "" then notify("Enter a webhook URL first") return end
	if not httpRequest then notify("Executor lacks request()") return end
	task.spawn(function()
		local ok, res = pcall(httpRequest, {
			Url = S.hookUrl,
			Method = "POST",
			Headers = {["Content-Type"] = "application/json"},
			Body = HttpService:JSONEncode({username = "Projectsion", embeds = {{title = title, description = desc, color = 0x8264EB}}}),
		})
		local code = ok and res and (res.StatusCode or res.status_code)
		if not code or code >= 300 then notify("Webhook failed " .. tostring(code or "")) end
	end)
end

local function statsText()
	return ("Coins: %s\nLevel: %s\nRod: %s\nBait: %s\nReels this session: %d"):format(
		tostring(playerStat("coins") or "?"), tostring(playerStat("level") or "?"),
		tostring(playerStat("rod") or "?"), tostring(playerStat("bait") or "?"), catches)
end

local seenTools = setmetatable({}, {__mode = "k"})
local function watchBackpack(bp)
	for _, t in ipairs(bp:GetChildren()) do seenTools[t] = true end
	connect(bp.ChildAdded, function(t)
		if seenTools[t] then return end
		seenTools[t] = true
		if S.hookCatch and t:IsA("Tool") and not isRod(t) then
			sendHook("New item", "**" .. t.Name .. "**\n" .. statsText())
		end
	end)
end
do
	local bp = LP:FindFirstChildOfClass("Backpack")
	if bp then watchBackpack(bp) end
	connect(LP.ChildAdded, function(c)
		if c:IsA("Backpack") then task.defer(watchBackpack, c) end
	end)
	connect(LP.CharacterAdded, function(c)
		for _, t in ipairs(c:GetChildren()) do seenTools[t] = true end
		connect(c.ChildAdded, function(t) if t:IsA("Tool") then seenTools[t] = true end end)
	end)
	if LP.Character then
		for _, t in ipairs(LP.Character:GetChildren()) do seenTools[t] = true end
		connect(LP.Character.ChildAdded, function(t) if t:IsA("Tool") then seenTools[t] = true end end)
	end
end
local function probeReport()
	local out = {"PROJECTSION PROBE " .. tostring(game.PlaceId)}
	local function tree(inst, depth)
		if depth > 4 or #out > 600 then return end
		local extra = ""
		if inst:IsA("ValueBase") then extra = " = " .. tostring(inst.Value) end
		table.insert(out, string.rep("  ", depth) .. inst.ClassName .. " " .. inst.Name .. extra)
		for _, ch in ipairs(inst:GetChildren()) do tree(ch, depth + 1) end
	end
	local pg = LP:FindFirstChild("PlayerGui")
	for _, n in ipairs({"reel", "shakeui"}) do
		local g = pg and pg:FindFirstChild(n)
		if g then tree(g, 0) else table.insert(out, "no " .. n) end
	end
	local rod = equippedRod()
	if rod then tree(rod.values, 0) tree(rod.events, 0) end
	pcall(function()
		for _, r in ipairs(ReplicatedStorage.packages.Net:GetChildren()) do
			if r.Name:find("Fish") or r.Name:find("Reel") or r.Name:find("Sell") or r.Name:find("Appraise") then
				table.insert(out, "NET " .. r.ClassName .. " " .. r.Name)
			end
		end
	end)
	table.insert(out, "--- REEL OBJECT ---")
	table.insert(out, reelInfo)
	table.insert(out, "--- OXYGEN / TOTEM / QUEST ---")
	for _, d in ipairs(getChar() and getChar():GetDescendants() or {}) do
		if d:IsA("LuaSourceContainer") then table.insert(out, "SCRIPT " .. d.Name) end
	end
	local bp = LP:FindFirstChildOfClass("Backpack")
	for _, t in ipairs(bp and bp:GetChildren() or {}) do
		if t.Name:lower():find("totem", 1, true) then table.insert(out, "TOTEM " .. t.Name) end
	end
	local count = 0
	for _, d in ipairs(pg and pg:GetDescendants() or {}) do
		if count < 150 and (d:IsA("GuiButton") or d:IsA("TextLabel")) and d:GetFullName():lower():find("quest", 1, true) then
			count += 1
			table.insert(out, "QUEST " .. d:GetFullName() .. (d:IsA("TextLabel") and (" = " .. d.Text) or ""))
		end
	end
	local text = table.concat(out, "\n")
	if writefile then pcall(writefile, "projectsion_probe.txt", text) end
	if setclipboard then pcall(setclipboard, text) end
	notify(setclipboard and "Debug info copied" or (writefile and "Saved to projectsion_probe.txt" or "Executor cannot copy"))
end
local visitedZones = setmetatable({}, {__mode = "k"})

local function zoneStep()
	local want = S.zoneName:lower()
	if not S.autoZone or want == "" or reelGui() then return end
	local z = workspace:FindFirstChild("zones")
	z = z and z:FindFirstChild("fishing")
	for _, part in ipairs(z and z:GetChildren() or {}) do
		if part:IsA("BasePart") and part.Name:lower():find(want, 1, true) then
			if not visitedZones[part] then
				visitedZones[part] = true
				local rod = equippedRod()
				if rod and isFishing(rod) then resetRod() end
				hubTeleport(part.Position, part.Name)
			end
			return
		end
	end
end
	local function oxygenStep()
		local c = getChar()
		for _, d in ipairs(c and c:GetDescendants() or {}) do
			if d:IsA("LocalScript") and not d.Disabled and d.Name:lower():find("oxygen", 1, true) then
				d.Disabled = true
				off[d] = true
			end
		end
	end

	local function findTotem()
		local want = S.totemName:lower()
		if want == "" then return nil end
		for _, holder_ in ipairs({getChar(), LP:FindFirstChildOfClass("Backpack")}) do
			for _, t in ipairs(holder_:GetChildren()) do
				local n = t.Name:lower()
				if t:IsA("Tool") and n:find("totem", 1, true) and n:find(want, 1, true) then return t end
			end
		end
	end

	local function useTotem()
		local hum = getHum()
		if not hum or hum.Health <= 0 or reelGui() or shakeGui() then return false end
		local totem = findTotem()
		if not totem then
			notify(S.totemName == "" and "Enter a totem name first" or "Totem not found in backpack")
			return true
		end
		S.totemBusy = true
		local ok, err = pcall(function()
			local rod = equippedRod()
			if rod and isFishing(rod) then resetRod() task.wait(0.5) end
			hum:EquipTool(totem)
			task.wait(0.6)
			if totem.Parent == getChar() then totem:Activate() end
			task.wait(1.5)
			hum:UnequipTools()
			hubEquip()
		end)
		S.totemBusy = false
		if ok then notify("Totem used") else warn("[Projectsion] totem", err) end
		return true
	end

	local function claimStep()
		local pg = LP:FindFirstChild("PlayerGui")
		for _, d in ipairs(pg and pg:GetDescendants() or {}) do
			if d:IsA("GuiButton") and d.Visible and d.Name:lower():find("claim", 1, true)
				and d:GetFullName():lower():find("quest", 1, true) then
				fireGui(d)
			end
		end
	end

local sessionStart, soldAtCatch = tick(), 0
local basePerfect = playerStat("tracker_perfectcatches")

local function stopFishing()
	for _, key in ipairs({ "autoCast", "autoShake", "autoReel" }) do
		if switches[key] then switches[key]:Set(false) end
	end
	if switches.instant then switches.instant:Set(false) end
	if switches.full then switches.full:Set(false) end
end

connect(RunService.RenderStepped, function(dt)
	doReel(dt)
	if S.method == "NoirHub" and S.autoShake then doShake() end
	if S.fly then flyStep() end
end)

connect(RunService.Stepped, function()
	reelObjectStep()
end)

local frozenRoot
connect(RunService.Heartbeat, function()
	reelObjectStep()
	local hum = getHum()
	if hum then
		if S.walkOn then hum.WalkSpeed = S.walkValue end
		if S.jumpOn then
			hum.UseJumpPower = true
			hum.JumpPower = S.jumpValue
		end
	end
	if S.waterWalk then waterStep() end
	local hrp, rod = getRoot(), equippedRod()
	local want = S.freeze and rod ~= nil and isFishing(rod)
	if want and hrp and not frozenRoot then
		frozenRoot = hrp
		hrp.Anchored = true
	elseif not want and frozenRoot then
		if frozenRoot.Parent then frozenRoot.Anchored = false end
		frozenRoot = nil
	end
end)

connect(UIS.JumpRequest, function()
	local hum = getHum()
	if S.infJump and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

task.spawn(function()
	local lastSell, lastHook, lastEsp = tick(), tick(), 0
	while running do
		task.wait(0.25)
		local ok, err = pcall(function()
			if S.reelDone or (wasReeling and not reelGui() and not getReel()) then
				S.reelDone, wasReeling, reelEngine = false, false, "Waiting"
				catches = catches + 1
				lastCast = S.quickRecast and 0 or tick()
				if S.stopAt > 0 and catches - S.stopBase >= S.stopAt then
					stopFishing()
					notify("Reached " .. S.stopAt .. " reels, farm stopped")
					if S.hookStats then sendHook("Farm finished", statsText()) end
				end
				if S.sellAt > 0 and catches - soldAtCatch >= S.sellAt then
					soldAtCatch = catches
					hubSellAll()
				end
			end
			zoneStep()
			if S.lockSpot and spotCF then
				local hrp = getRoot()
				if hrp and (hrp.Position - spotCF.Position).Magnitude > 6 then hrp.CFrame = spotCF end
			end
			local rod = equippedRod()
			if not rod or not isFishing(rod) or reelGui() or shakeGui() then lastActivity = tick() end
			if S.totemBusy then return end
			if S.autoEquip and (S.autoCast or S.autoReel or S.autoShake or S.instantReel) then hubEquip() end
			rod = equippedRod()
			if S.autoCast and rod then
				if isFishing(rod) then
					if S.stuckReset and tick() - lastActivity > S.stuckTime then
						lastActivity = tick()
						if resetRod() then notify("Rod was stuck, reset") end
					end
				elseif S.method == "NoirHub" and tick() - lastCast > (S.quickRecast and 0.2 or S.castDelay) then
					if S.legitCast then legitCast() else castOnce() end
				end
			end
			if S.autoSell and tick() - lastSell > S.sellMinutes * 60 and not reelGui() then
				lastSell = tick()
				hubSellAll()
			end
			if S.hookStats and tick() - lastHook > S.hookMinutes * 60 then
				lastHook = tick()
				sendHook("Status", statsText())
			end
			if tick() - lastEsp > 1.5 and (S.espPlayers or S.espNpc or S.espZones) then
				lastEsp = tick()
				refreshEsp()
			end
			lightingStep()
		end)
		if not ok then warn("[Projectsion]", err) end
	end
end)

local function flag(key, after)
	return function(v)
		S[key] = v
		if after then after(v) end
	end
end

fishing:CreateSection("Full auto")
switches.full = toggle(fishing, "Full auto fish", function(on)
	for _, key in ipairs({ "autoCast", "autoShake", "autoReel" }) do
		if switches[key] then switches[key]:Set(on) end
	end
end)
dropdown(fishing, "Fishing method", { "Projectsion", "NoirHub" }, "Projectsion", function(v) S.method = v end, "method")
toggle(fishing, "Auto equip rod", flag("autoEquip"), false, "autoEquip")

fishing:CreateSection("NoirHub method")
switches.instant = toggle(fishing, "Instant reel", function(on)
	S.instantReel = on
	if on and S.method ~= "NoirHub" then notify("Instant reel needs the NoirHub method") end
end, false, "instantReel")
slider(fishing, "Instant delay (s)", 0, 10, 1, flag("instantDelay"), "instantDelay")
toggle(fishing, "GUI snap backup", flag("snapReel"), true, "snapReel")
toggle(fishing, "Perfect cast", flag("perfect"), true, "perfect")
toggle(fishing, "Hold cast", flag("legitCast"), false, "legitCast")
slider(fishing, "Recast delay (s)", 1, 10, 1, flag("castDelay"), "castDelay")
toggle(fishing, "Quick recast", flag("quickRecast"), false, "quickRecast")
slider(fishing, "Shake interval (ms)", 10, 500, 50, flag("shakeMs"), "shakeMs")
toggle(fishing, "Shake by click", flag("shakeClick"), false, "shakeClick")

fishing:CreateSection("Spot and limits")
toggle(fishing, "Auto unstuck", flag("stuckReset"), true, "stuckReset")
slider(fishing, "Unstuck after (s)", 20, 180, 60, flag("stuckTime"), "stuckTime")
toggle(fishing, "Freeze while fishing", flag("freeze"), false, "freeze")
toggle(fishing, "Lock fishing spot", function(on)
	S.lockSpot = on
	local hrp = getRoot()
	spotCF = on and hrp and hrp.CFrame or nil
end)
fishing:CreateInput({ Name = "Target zone", PlaceholderText = "Isonade", RemoveTextAfterFocusLost = false, Flag = "zoneName", Callback = function(text)
	S.zoneName = text
	table.clear(visitedZones)
end })
toggle(fishing, "Auto go to zone", function(on)
	S.autoZone = on
	table.clear(visitedZones)
end, false, "autoZone")
slider(fishing, "Stop after reels (0 = off)", 0, 500, 0, flag("stopAt"), "stopAt")
slider(fishing, "Sell every reels (0 = off)", 0, 200, 0, flag("sellAt"), "sellAt")
button(fishing, "Cast once", function()
	if not equippedRod() then hubEquip() task.wait(0.4) end
	if S.legitCast then legitCast() else castOnce() end
end)
button(fishing, "Reset rod", function()
	notify(resetRod() and "Rod reset" or "Reset remote not found")
end)

fishing:CreateSection("Session")
local sessionInfo = fishing:CreateParagraph({ Title = "Session", Content = "..." })
button(fishing, "Reset session stats", function()
	catches, soldAtCatch, sessionStart = 0, 0, tick()
	S.stopBase = 0
	basePerfect = playerStat("tracker_perfectcatches")
end)

shop:CreateSection("Selling")
button(shop, "Sell all (game button)", hubSellAll)
toggle(shop, "Auto sell", flag("autoSell"), false, "autoSell")
slider(shop, "Sell every (min)", 1, 60, 10, flag("sellMinutes"), "sellMinutes")
button(shop, "Appraise held fish", appraise)

local function namedList(page, title, list, action)
	local names, lookup = {}, {}
	for _, entry in ipairs(list) do
		table.insert(names, entry[1])
		lookup[entry[1]] = Vector3.new(entry[2], entry[3], entry[4])
	end
	dropdown(page, title, names, nil, function(name)
		if lookup[name] then action(lookup[name], name) end
	end)
end

shop:CreateSection("Buy")
namedList(shop, "Go to shop item", SHOP_ITEMS, function(position, name)
	hubTeleport(position, name, true)
	firePromptNear(position, 14)
end)

places:CreateSection("NoirHub teleports")
toggle(places, "Safe teleport", flag("safeTp"), true, "safeTp")
toggle(places, "Safe platform", flag("tpPlatform"), true, "tpPlatform")
namedList(places, "All locations", ZONES, function(position, name) hubTeleport(position, name) end)
namedList(places, "NPCs", NPCS, function(position, name) hubTeleport(position, name, true) end)
places:CreateInput({ Name = "Search location", PlaceholderText = "Type a name", RemoveTextAfterFocusLost = false, Callback = function(text)
	local query = text:lower()
	if query == "" then return end
	for _, list in ipairs({ ZONES, NPCS }) do
		for _, entry in ipairs(list) do
			if entry[1]:lower():find(query, 1, true) then
				hubTeleport(Vector3.new(entry[2], entry[3], entry[4]), entry[1])
				return
			end
		end
	end
	notify("No location matches")
end })
button(places, "Remove platform", removePlatform)
button(places, "Save position", function()
	local hrp = getRoot()
	if hrp then
		savedCF = hrp.CFrame
		notify("Position saved")
	end
end)
button(places, "Return to saved", function()
	local hrp = getRoot()
	if hrp and savedCF then
		removePlatform()
		hrp.CFrame = savedCF
		if S.lockSpot then spotCF = savedCF end
	else
		notify("No saved position")
	end
end)

local liveZones = {}
local zonePicker = dropdown(places, "Event zones", {}, nil, function(name)
	local part = liveZones[name]
	if part and part.Parent then hubTeleport(part.Position, name) end
end)
button(places, "Scan event zones", function()
	local zones = workspace:FindFirstChild("zones")
	zones = zones and zones:FindFirstChild("fishing")
	local names = {}
	liveZones = {}
	for _, part in ipairs(zones and zones:GetChildren() or {}) do
		if part:IsA("BasePart") and not liveZones[part.Name] then
			liveZones[part.Name] = part
			table.insert(names, part.Name)
		end
	end
	zonePicker:Refresh(names)
	notify("Found " .. #names .. " zones")
end)

local targets = {}
local playerPicker = dropdown(places, "Players", {}, nil, function(name)
	local target = targets[name]
	local hrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if hrp then hubTeleport(hrp.Position, name, true) else notify("Player not loaded") end
end)
button(places, "Refresh players", function()
	local names = {}
	targets = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= LP then
			targets[other.Name] = other
			table.insert(names, other.Name)
		end
	end
	playerPicker:Refresh(names)
end)

local defaultFov = Camera.FieldOfView

me:CreateSection("Movement")
toggle(me, "Custom walk speed", flag("walkOn", function(on)
	local hum = getHum()
	if not hum then return end
	if on then defaultSpeed = defaultSpeed or hum.WalkSpeed elseif defaultSpeed then hum.WalkSpeed = defaultSpeed end
end), false, "walkOn")
slider(me, "Speed", 16, 250, 40, flag("walkValue"), "walkValue")
toggle(me, "Custom jump power", flag("jumpOn", function(on)
	local hum = getHum()
	if not hum then return end
	if on then defaultJump = defaultJump or hum.JumpPower elseif defaultJump then hum.JumpPower = defaultJump end
end), false, "jumpOn")
slider(me, "Jump", 50, 300, 90, flag("jumpValue"), "jumpValue")
toggle(me, "Infinite jump", flag("infJump"), false, "infJump")
toggle(me, "Fly (Space up, Ctrl down)", flag("fly", function(on) if not on then stopFly() end end))
slider(me, "Fly speed", 20, 300, 80, flag("flySpeed"), "flySpeed")
toggle(me, "Walk on any water", flag("waterWalk", function(on)
	if not on and waterPad then waterPad:Destroy() waterPad = nil end
end), false, "waterWalk")
slider(me, "Field of view", 50, 120, math.floor(defaultFov + 0.5), function(v) Camera.FieldOfView = v end)
button(me, "Reset camera", function() Camera.FieldOfView = defaultFov end)

visuals:CreateSection("ESP and world")
toggle(visuals, "Player ESP", flag("espPlayers", refreshEsp), false, "espPlayers")
toggle(visuals, "NPC ESP", flag("espNpc", refreshEsp), false, "espNpc")
toggle(visuals, "Fishing zone ESP", flag("espZones", refreshEsp), false, "espZones")
toggle(visuals, "Fullbright", setFullbright, false, "fullbright")
toggle(visuals, "No fog (atmosphere)", setNoFog, false, "noFog")

local auto = tab("Automation", "repeat")
local nextTotem = 0
toggle(auto, "Infinite oxygen", function(on)
	S.oxygen = on
	if not on then restoreOxygen() end
end, false, "oxygen")
auto:CreateInput({ Name = "Totem name", PlaceholderText = "Sundial", RemoveTextAfterFocusLost = false, Flag = "totemName", Callback = function(text)
	S.totemName = text
	nextTotem = 0
end })
slider(auto, "Totem every (min)", 1, 60, 15, flag("totemMinutes"), "totemMinutes")
toggle(auto, "Auto totem", function(on)
	S.autoTotem = on
	nextTotem = 0
end)
toggle(auto, "Auto claim quest", flag("autoClaim"), false, "autoClaim")

task.spawn(function()
	local nextClaim = 0
	while running do
		task.wait(1)
		local ok, err = pcall(function()
			if S.oxygen then oxygenStep() end
			if S.autoTotem and tick() >= nextTotem and useTotem() then
				nextTotem = tick() + S.totemMinutes * 60
			end
			if S.autoClaim and tick() >= nextClaim then
				nextClaim = tick() + 30
				claimStep()
			end
		end)
		if not ok then warn("[Projectsion]", err) end
	end
end)

local webhook = tab("Webhook", "send")
webhook:CreateInput({ Name = "Webhook URL", PlaceholderText = "https://discord.com/api/webhooks/...", RemoveTextAfterFocusLost = false, Flag = "hookUrl", Callback = function(text)
	S.hookUrl = (text:match("^https://[%w%.]*discord%.com/api/webhooks/") or text:match("^https://discordapp%.com/api/webhooks/")) and text or ""
	if text ~= "" and S.hookUrl == "" then notify("Not a Discord webhook link") end
end })
toggle(webhook, "Notify new item", flag("hookCatch"), false, "hookCatch")
toggle(webhook, "Periodic stats", flag("hookStats"), false, "hookStats")
slider(webhook, "Send every (min)", 1, 60, 10, flag("hookMinutes"), "hookMinutes")
button(webhook, "Test webhook", function() sendHook("Projectsion", "Test OK\n" .. statsText()) end)

local performance = tab("Performance", "gauge")
local perfInfo = performance:CreateParagraph({ Title = "Statistics", Content = "..." })
local shadows = Lighting.GlobalShadows
toggle(performance, "Disable shadows", function(on) Lighting.GlobalShadows = not on and shadows end, false, "shadows")
toggle(performance, "FPS boost", flag("fpsBoost", function(on) task.spawn(setFpsBoost, on) end), false, "fpsBoost")
toggle(performance, "AFK black screen", function(on) RunService:Set3dRenderingEnabled(not on) end)
button(performance, "Copy debug info", function()
	notify("Collecting in 3 seconds")
	task.delay(3, probeReport)
end)

local frames = 0
connect(RunService.RenderStepped, function() frames = frames + 1 end)

task.spawn(function()
	while running do
		task.wait(1)
		local fps = frames
		frames = 0
		pcall(function()
			local now = tonumber(playerStat("tracker_perfectcatches"))
			basePerfect = tonumber(basePerfect) or now
			sessionInfo:Set({ Title = "Session", Content = string.format(
				"Reels: %d | Perfect: %s | Per hour: %d\nEngine: %s\nRod: %s | Bait: %s\nCoins: %s | Level: %s",
				catches, now and tostring(now - basePerfect) or "?", math.floor(catches / math.max(tick() - sessionStart, 60) * 3600),
				S.method == "NoirHub" and reelEngine or "Projectsion",
				tostring(playerStat("rod") or "-"), tostring(playerStat("bait") or "-"),
				tostring(playerStat("coins") or "-"), tostring(playerStat("level") or "-")) })
			local ok, ping = pcall(function() return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			perfInfo:Set({ Title = "Statistics", Content = "FPS: " .. fps .. " | Ping: " .. (ok and ping or "?") .. " ms | Memory: " .. math.floor(Stats:GetTotalMemoryUsageMb()) .. " MB" })
		end)
	end
end)

return function()
	restoreOxygen()
	setHold(false)
	stopFly()
	setFullbright(false)
	setNoFog(false)
	setFpsBoost(false)
	removePlatform()
	if waterPad then waterPad:Destroy() waterPad = nil end
	if frozenRoot then frozenRoot.Anchored = false frozenRoot = nil end
	clearEsp("players")
	clearEsp("npc")
	clearEsp("zones")
	espFolder:Destroy()
	Lighting.GlobalShadows = shadows
	Camera.FieldOfView = defaultFov
	RunService:Set3dRenderingEnabled(true)
	local hum = getHum()
	if hum then
		if defaultSpeed then hum.WalkSpeed = defaultSpeed end
		if defaultJump then hum.JumpPower = defaultJump end
	end
end
end)()

local about = tab("Credits", "info")
about:CreateParagraph({ Title = "Projectsion", Content = "Features adapted from EternalHub by Vixx77 and NOIR HUB by NOIR" })
button(about, "Copy NOIR HUB Discord", function()
	local copy = setclipboard or toclipboard
	if copy then copy("https://discord.gg/FZ6jSKGuY5") end
end)

env.ScriptStop = function()
	running = false
	pcall(env.ReelStop)
	pcall(extraCleanup)
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	connections = {}
	pcall(release, holder)
	pcall(setNoclip, false)
	pcall(setStats, false)
	pcall(setFog, false)
	pcall(function() root().Anchored = false end)
	pcall(function() Rayfield:Destroy() end)
	env.ScriptStop = nil
end

button(about, "Unload", function() env.ScriptStop() end)

Rayfield:LoadConfiguration()
notify("Projectsion", "Loaded. Teleports and auto reel can get you banned.")
