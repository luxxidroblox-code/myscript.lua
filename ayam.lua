-- Fisch: Auto cast / Auto shake / Auto minigame
-- Rayfield (2022)
local Players = game:GetService("Players")
local VirtualUser = game:GetService("VirtualUser")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "Fisch Auto Fish",
	LoadingTitle = "Fisch Auto Fish",
	LoadingSubtitle = "by Forge",
	ConfigurationSaving = { Enabled = false },
	KeySystem = false,
})

local Tab = Window:CreateTab("Fishing", 4483362458)
local Section = Tab:CreateSection("Auto")

local on = { cast = false, shake = false, minigame = false }

-- ADJUST: rod tool name. This matches anything with "rod" in it.
local function getRod()
	local char = LP.Character
	if not char then return nil end
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and t.Name:lower():find("rod") then
			return t
		end
	end
	return nil
end

local function wait(sec)
	task.wait(sec + math.random() * 0.15) -- small jitter, anti-cheat watches timing
end

local function cast()
	local r = getRod()
	if not r then return false end
	r:Activate()
	return true
end

-- ADJUST: shake prompt. Looks for a visible button with "shake" in the name.
local function findShake()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return nil end
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextButton") or d:IsA("ImageButton") then
			if d.Visible and d.Name:lower():find("shake") then
				return d
			end
		end
	end
	return nil
end

local function pressShake()
	local b = findShake()
	if not b then return false end
	local pos = b.AbsolutePosition + b.AbsoluteSize / 2
	VirtualUser:ClickButton1(pos)
	return true
end

-- ADJUST: minigame bar. Finds the bar frame and the moving marker by name.
local function findMinigame()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return nil end
	local bar, marker, zone
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("Frame") and d.Visible then
			local n = d.Name:lower()
			if not bar and n:find("bar") then bar = d end
			if not marker and (n:find("marker") or n:find("indicator") or n:find("slider")) then marker = d end
			if not zone and (n:find("zone") or n:find("target") or n:find("hit")) then zone = d end
		end
	end
	if bar and marker and zone then
		return bar, marker, zone
	end
	return nil
end

local holding = false
local function setHold(down)
	if down == holding then return end
	holding = down
	if down then
		VirtualUser:Button1Down(Vector2.new(0, 0))
	else
		VirtualUser:Button1Up(Vector2.new(0, 0))
	end
end

local function inZone(bar, marker, zone)
	local bx = bar.AbsolutePosition.X
	local bw = bar.AbsoluteSize.X
	local mx = (marker.AbsolutePosition.X - bx) / bw
	local zx = (zone.AbsolutePosition.X - bx) / bw
	local zw = zone.AbsoluteSize.X / bw
	return mx >= zx and mx <= zx + zw
end

-- main loop
RunService.Heartbeat:Connect(function()
	if on.minigame then
		local bar, marker, zone = findMinigame()
		if bar then
			setHold(inZone(bar, marker, zone))
		else
			setHold(false)
		end
	end

	if on.shake then
		pressShake()
	end
end)

-- cast loop: cast, wait for the shake, then the minigame
local casting = false
local function castLoop()
	while on.cast do
		if not casting then
			casting = true
			if cast() then
				wait(1.5)
				-- wait for the shake prompt to appear
				local t = 0
				while on.cast and t < 12 do
					if findShake() then break end
					task.wait(0.1)
					t = t + 0.1
				end
				wait(0.4)
				-- wait for the minigame to finish
				t = 0
				while on.cast and t < 25 do
					if not findMinigame() and not findShake() then break end
					task.wait(0.2)
					t = t + 0.2
				end
				wait(1)
			end
			casting = false
		end
		task.wait(0.2)
	end
end

Section:CreateToggle({
	Name = "Auto cast",
	CurrentValue = false,
	Flag = "autocast",
	Callback = function(v)
		on.cast = v
		if v then task.spawn(castLoop) end
	end,
})

Section:CreateToggle({
	Name = "Auto shake",
	CurrentValue = false,
	Flag = "autoshake",
	Callback = function(v) on.shake = v end,
})

Section:CreateToggle({
	Name = "Auto minigame",
	CurrentValue = false,
	Flag = "autominigame",
	Callback = function(v)
		on.minigame = v
		if not v then setHold(false) end
	end,
})