-- Luau | ayam.lua | Roblox executor (Arceus X / Delta)
-- *firesignal is an executor-specific global outside standard Roblox Luau; guarded at runtime.*

local function safeLoadRayfield()
	local ok, source = pcall(function()
		return game:HttpGet("https://sirius.menu/gen2")
	end)
	if not ok or type(source) ~= "string" or source == "" then
		warn("[Projectsion] Rayfield fetch failed: " .. tostring(source))
		return nil
	end
	local loader = loadstring(source)
	if type(loader) ~= "function" then
		warn("[Projectsion] Rayfield compile failed")
		return nil
	end
	local loadedOk, uiLib = pcall(loader)
	if not loadedOk or not uiLib then
		warn("[Projectsion] Rayfield init failed: " .. tostring(uiLib))
		return nil
	end
	return uiLib
end

local Rayfield = safeLoadRayfield()
if not Rayfield then
	return
end

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local CoreGui           = game:GetService("CoreGui")
local GuiService        = game:GetService("GuiService")

local DEFAULT_GRAVITY = 196.2

local function setWorkspaceGravity(value)
	pcall(function()
		Workspace.Gravity = value
	end)
end

local CoreGui = game:GetService("CoreGui")
local pauseGui = CoreGui:FindFirstChild("RobloxNetworkPauseNotification")
if pauseGui and pauseGui:IsA("ScreenGui") then
	pauseGui.Enabled = false
end

local player = Players.LocalPlayer
if not player then
	return
end

player.Idled:Connect(function()
	local ok, virtualUser = pcall(function()
		return game:GetService("VirtualUser")
	end)
	if ok and virtualUser then
		pcall(function()
			virtualUser:CaptureController()
			virtualUser:ClickButton2(Vector2.new())
		end)
	end
end)

local character = player.Character or player.CharacterAdded:Wait()
local hrp = character:WaitForChild("HumanoidRootPart")

player.CharacterAdded:Connect(function(newCharacter)
	character = newCharacter
	hrp = newCharacter:WaitForChild("HumanoidRootPart")
end)

local autofarmActive    = false
local selectedVehicle = "2019HijetTruckBoxCourier"
local teleportTime    = 21

local initialMoney      = 0
local farmStartTime     = 0
local countdownTime     = 0
local lastEarned        = 0
local currentHourlyRate = 0

local vehicleList = {
	"2024ElfEV",
	"2024ElfDiesel",
	"2014AD150Courier",
	"2014HiaceDX4WDCourier",
	"2008HiaceDXCourier",
	"2016ProboxCourier",
	"2017HijetCargoCourier",
	"2020EveryPACourier",
	"2019HijetTruckBoxCourier",
}

local courierLocations = {
	["TriggerJob"] = {
		Position = Vector3.new(-482.514832, 8.28940201, -220.797409),
		CFrame   = CFrame.new(-482.514832, 8.28940201, -220.797409, 0, 0, 1, 0, 1, -0, -1, 0, 0),
	},
	["Spawner"] = {
		Position = Vector3.new(-522.376709, 6.39453697, -158.395432),
		CFrame   = CFrame.new(-522.376709, 6.39453697, -158.395432, 0.484826028, 0, 0.874610603, 0, 1, 0, -0.874610603, 0, 0.484826028),
	},
	["Sakura Hills Apartment"] = {
		Position = Vector3.new(-328.697723, 5.89059401, -698.436829),
		CFrame   = CFrame.new(-328.697723, 5.89059401, -698.436829, -0.499959469, 0, -0.866048813, 0, 1, 0, 0.866048813, 0, -0.499959469),
	},
	["Rafuuna's Warehouse"] = {
		Position = Vector3.new(-1572.11963, 5.12375069, -87.1921387),
		CFrame   = CFrame.new(-1572.11963, 5.12375069, -87.1921387, 0.996191859, -0, -0.0871884301, 0, 1, -0, 0.0871884301, 0, 0.996191859),
	},
	["Kogane's Storage"] = {
		Position = Vector3.new(363.579895, 5.12027216, 120.865082),
		CFrame   = CFrame.new(363.579895, 5.12027216, 120.865082, -1, 0, 0, 0, 1, 0, 0, 0, -1),
	},
	["Akebono Market"] = {
		Position = Vector3.new(233.844345, 5.07027197, 453.023499),
		CFrame   = CFrame.new(233.844345, 5.07027197, 453.023499, 0.939700544, -0, -0.341998369, 0, 1, -0, 0.341998369, 0, 0.939700544),
	},
	["Densu Dealership"] = {
		Position = Vector3.new(-8013.87109, 6.4607296, 598.06543),
		CFrame   = CFrame.new(-8013.87109, 6.4607296, 598.06543, -0.996191859, 0, -0.0871884301, 0, 1, 0, 0.871884301, 0, -0.996191859),
	},
	["Shizuka Terrace"] = {
		Position = Vector3.new(-2897.11548, -40.1908607, 9563.4043),
		CFrame   = CFrame.new(-2897.11548, -40.1908607, 9563.4043, 0.866007268, 0, 0.500031412, 0, 1, 0, -0.500031412, 0, 0.866007268),
	},
	["Eizōya Select"] = {
		Position = Vector3.new(990.303528, 5.11927795, -1307.03931),
		CFrame   = CFrame.new(990.303528, 5.11927795, -1307.03931, -0.0523990393, 0, 0.998626292, 0, 1, 0, -0.998626292, 0, -0.0523990393),
	},
	["Be Backwards Dealership"] = {
		Position = Vector3.new(2022.57397, 5.05900002, -5128.46582),
		CFrame   = CFrame.new(2025.32, 3.07, -5132.90) * CFrame.Angles(0.0000, -0.2547, -0.0000),
	},
	["Courier Storage 2"] = {
		Position = Vector3.new(4021.11841, 5.03000927, -7485.104),
		CFrame   = CFrame.new(4021.11841, 5.03000927, -7485.104, 1, 0, 0, 0, 1, 0, 0, 0, 1),
	},
	["Himawari Wellness Clinic"] = {
		Position = Vector3.new(5029.77441, 5.17267847, -9796.75391),
		CFrame   = CFrame.new(5029.77441, 5.17267847, -9796.75391, -0.939700961, 0, 0.341998369, 0, 1, 0, -0.341998369, 0, -0.939700961),
	},
	["Fire Department"] = {
		Position = Vector3.new(6091.86328, 5.17267847, -12092.9844),
		CFrame   = CFrame.new(6091.86328, 5.17267847, -12092.9844, -0.342042685, 0, -0.939684391, 0, 1, 0, 0.939684391, 0, -0.342042685),
	},
	["Tsukiichi Market"] = {
		Position = Vector3.new(6038.05859, 5.17267847, -10316.4775),
		CFrame   = CFrame.new(6038.05859, 5.17267847, -10316.4775, 0.548200727, 0, 0.836346805, 0, 1, 0, -0.836346805, 0, 0.548200727),
	},
}

local function resolvePath(root, segments)
	local current = root
	for _, segment in ipairs(segments) do
		if not current then
			return nil
		end
		current = current:FindFirstChild(segment)
	end
	return current
end

local function safeFirePrompt(prompt)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Enabled = true
	if type(fireproximityprompt) == "function" then
		pcall(fireproximityprompt, prompt)
	end
end

local function getPlayerMoney()
	local ok, amount = pcall(function()
		local playerData = player:FindFirstChild("PlayerData")
		local yen = playerData and playerData:FindFirstChild("Yen")
		return yen and (tonumber(yen.Value) or 0) or 0
	end)
	return ok and amount or 0
end

local currentState         = nil
local latestDetectedCFrame = nil
local latestDetectedName   = nil

local function findLocationByPosition(pos, tolerance)
	tolerance = tolerance or 5
	local closestName, closestData, closestDist = nil, nil, math.huge
	for name, data in pairs(courierLocations) do
		local dist = (data.Position - pos).Magnitude
		if dist < closestDist then
			closestName, closestData, closestDist = name, data, dist
		end
	end
	if closestData and closestDist <= tolerance then
		return closestName, closestData, closestDist
	end
	return nil, nil, closestDist
end

local moveArrow = resolvePath(ReplicatedStorage, { "General", "MoveArrow" })
if moveArrow and moveArrow:IsA("RemoteEvent") then
	moveArrow.OnClientEvent:Connect(function(pos)
		if typeof(pos) ~= "Vector3" then
			return
		end
		if currentState == nil then
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				root.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
			end
		elseif currentState == "Spawn" then
			local name, data = findLocationByPosition(pos)
			if data then
				latestDetectedName   = name
				latestDetectedCFrame = data.CFrame
			else
				latestDetectedName   = nil
				latestDetectedCFrame = CFrame.new(pos)
			end
		end
	end)
end

local function teleportToJob()
	local setJobRemote = resolvePath(ReplicatedStorage, { "Job", "General", "Remotes", "Client", "SetJob" })
	if setJobRemote and setJobRemote:IsA("RemoteFunction") then
		pcall(function()
			setJobRemote:InvokeServer("CourierDriver")
		end)
	end

	local driverFolder = resolvePath(Workspace, { "Job", "CourierDriver" })
	local startNode    = driverFolder and driverFolder:FindFirstChild("Start")
	local root         = character and character:FindFirstChild("HumanoidRootPart")

	if not startNode and root then
		root.CFrame = CFrame.new(-482.514832, 8.28940201, -220.797409, 0, 0, 1, 0, 1, -0, -1, 0, 0)
	end

	task.wait(1)
	currentState = "Spawn"

	local startPrompt = resolvePath(Workspace, { "Job", "CourierDriver", "Start", "Start", "ProximityPrompt" })
	safeFirePrompt(startPrompt)

	task.wait(2)
	local spawnPromptPart = resolvePath(Workspace, { "Job", "CourierDriver", "CarSpawns", "Prompt1" })
	root = character and character:FindFirstChild("HumanoidRootPart")
	if spawnPromptPart and spawnPromptPart:IsA("BasePart") and root then
		root.CFrame = CFrame.new(spawnPromptPart.Position)
	end

	task.wait(1)
	local spawnPrompt = spawnPromptPart and spawnPromptPart:FindFirstChild("ProximityPrompt")
	safeFirePrompt(spawnPrompt)
end

local function getVehicle(ownerName)
	local playerCars = Workspace:FindFirstChild("PlayerCars")
	if not playerCars then
		return nil
	end
	local targetName = ownerName .. "sCar"
	for _, car in ipairs(playerCars:GetChildren()) do
		if car:IsA("Model") and car.Name == targetName then
			local seat = car:FindFirstChild("DriveSeat", true)
			if seat and seat:IsA("BasePart") then
				car.PrimaryPart = seat
				return car
			end
		end
	end
	return nil
end

local function resetModelVelocity(model)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.AssemblyLinearVelocity  = Vector3.zero
			descendant.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function runCourierAutofarm()
	local availableCars = resolvePath(player, { "PlayerGui", "JobGui", "Canvas", "JobInterfaces", "CarSpawner", "AvailableCars" })
	local spawnCarRemote = resolvePath(ReplicatedStorage, { "Job", "General", "Remotes", "Client", "SpawnCar" })

	local function trySpawnVehicle(vehicleName)
		if not availableCars or not spawnCarRemote or not spawnCarRemote:IsA("RemoteEvent") then
			return nil
		end
		local frame = availableCars:FindFirstChild(vehicleName)
		if not frame then
			return nil
		end
		local locked = frame:FindFirstChild("Locked")
		if locked and locked:IsA("GuiObject") and not locked.Visible then
			spawnCarRemote:FireServer(vehicleName)
			local deadline = os.clock() + 5
			while os.clock() < deadline and autofarmActive do
				local spawnedCar = getVehicle(player.Name)
				if spawnedCar then
					return spawnedCar
				end
				task.wait(0.1)
			end
		end
		return nil
	end

	local function spawnSelectedVehicle()
		local primary = trySpawnVehicle(selectedVehicle)
		if primary then
			return primary
		end
		for _, candidate in ipairs(vehicleList) do
			if not autofarmActive then
				return nil
			end
			local fallback = trySpawnVehicle(candidate)
			if fallback then
				return fallback
			end
		end
		return nil
	end

	local function seatInVehicle()
		local deadline = os.clock() + 10
		local vehicleModel = nil
		repeat
			vehicleModel = getVehicle(player.Name)
			task.wait(0.1)
		until vehicleModel or os.clock() >= deadline or not autofarmActive

		if not vehicleModel or not autofarmActive then
			return false
		end

		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return false
		end

		task.wait(1)
		local driveSeat = vehicleModel:FindFirstChild("DriveSeat", true)
		local drivePrompt = driveSeat and driveSeat:FindFirstChild("DrivePrompt")
		if not drivePrompt then
			return false
		end

		safeFirePrompt(drivePrompt)
		task.wait(3)

		local seatDeadline = os.clock() + 10
		repeat
			task.wait(0.1)
			humanoid = character and character:FindFirstChildOfClass("Humanoid")
		until (humanoid and humanoid.SeatPart) or os.clock() >= seatDeadline or not autofarmActive

		return (humanoid and humanoid.SeatPart) ~= nil
	end

	local function tweenVehicle(model, targetCFrame, duration)
		local pivot = model:GetPivot()
		if duration <= 0 then
			model:PivotTo(targetCFrame)
			resetModelVelocity(model)
			return
		end

		local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
		local cfValue = Instance.new("CFrameValue")
		cfValue.Value = pivot

		local conn = cfValue.Changed:Connect(function(nextCf)
			model:PivotTo(nextCf)
			resetModelVelocity(model)
		end)

		local tween = TweenService:Create(cfValue, tweenInfo, { Value = targetCFrame })
		countdownTime = duration
		local countdownTask = task.spawn(function()
			while countdownTime > 0 and autofarmActive do
				task.wait(1)
				countdownTime = math.max(0, countdownTime - 1)
			end
		end)

		tween:Play()
		tween.Completed:Wait()
		task.cancel(countdownTask)
		countdownTime = 0
		conn:Disconnect()
		cfValue:Destroy()
		resetModelVelocity(model)
	end

	local function farmLoop()
		local lastWaypointCFrame = nil
		local beBackwardsPos = Vector3.new(2022.57397, 5.05900002, -5128.46582)

		while autofarmActive do
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local seatPart = humanoid and humanoid.SeatPart
			local vehicleModel = seatPart and seatPart.Parent
			if not vehicleModel or not vehicleModel:IsA("Model") then
				break
			end
			if seatPart:IsA("BasePart") then
				vehicleModel.PrimaryPart = seatPart
			end

			local waypoint = resolvePath(Workspace, { "General", "Waypoint" })
			if not waypoint or not waypoint:IsA("BasePart") then
				task.wait(0.5)
			else
				local rawCFrame = waypoint.CFrame
				local isBeBackwards = (rawCFrame.Position - beBackwardsPos).Magnitude < 100

				local baseCFrame
				if isBeBackwards then
					baseCFrame = CFrame.new(2025.32, 3.07, -5132.90) * CFrame.Angles(0, -0.2547, 0)
				else
					local _, ry, _ = rawCFrame:ToOrientation()
					baseCFrame = CFrame.new(rawCFrame.Position) * CFrame.Angles(0, ry, 0)
				end

				local lowerSelected = string.lower(selectedVehicle)
				local lowerModel    = string.lower(vehicleModel.Name)
				local isElfOrTruck  = string.find(lowerSelected, "elf", 1, true)
					or string.find(lowerSelected, "truck", 1, true)
					or string.find(lowerModel, "elf", 1, true)
					or string.find(lowerModel, "truck", 1, true)

				local forwardOffset = isElfOrTruck and 5.5 or 2.0
				local waypointCFrame = isBeBackwards
					and baseCFrame
					or (baseCFrame + (baseCFrame.LookVector * forwardOffset) - Vector3.new(0, 1.2, 0))

				if lastWaypointCFrame ~= nil and waypointCFrame == lastWaypointCFrame then
					task.wait(0.5)
				else
					setWorkspaceGravity(0)
					resetModelVelocity(vehicleModel)
					local currentPivot = vehicleModel:GetPivot()
					tweenVehicle(vehicleModel, currentPivot + Vector3.new(0, 1000, 0), 0)
					tweenVehicle(vehicleModel, waypointCFrame + Vector3.new(0, 1000, 0), 0)
					tweenVehicle(vehicleModel, waypointCFrame, teleportTime)
					setWorkspaceGravity(DEFAULT_GRAVITY)
					resetModelVelocity(vehicleModel)
					task.wait(1.2)
					lastWaypointCFrame = waypointCFrame
				end
			end
		end

		setWorkspaceGravity(DEFAULT_GRAVITY)
		countdownTime = 0
	end

	teleportToJob()
	task.wait(1)
	if not autofarmActive then
		return
	end

	local spawned = spawnSelectedVehicle()
	if not spawned or not autofarmActive then
		return
	end

	if seatInVehicle() and autofarmActive then
		farmLoop()
	end
end

local raceRunning = false
local raceTpTime  = 12

local raceCheckpoints = {
	CFrame.new(306.730, 150.496, 2481.263, 0.937, 0.005, -0.350, -0.002, 1.000, 0.009, 0.350, -0.008, 0.937),
	CFrame.new(326.823, 147.392, 2262.260, 0.966, -0.010, -0.257, -0.024, 0.992, -0.126, 0.256, 0.128, 0.958),
	CFrame.new(627.335, 102.014, 1744.822, 0.557, -0.225, -0.799, 0.055, 0.970, -0.235, 0.829, 0.087, 0.553),
	CFrame.new(563.848, 73.359, 1043.875, 0.624, 0.132, 0.771, -0.006, 0.986, -0.164, -0.782, 0.098, 0.616),
	CFrame.new(203.609, 61.644, 508.836, 0.058, 0.219, 0.974, -0.012, 0.976, -0.219, -0.998, 0.001, 0.060),
	CFrame.new(-53.878, 31.175, 115.163, 0.999, 0.019, 0.045, -0.009, 0.974, -0.227, -0.048, 0.226, 0.973),
	CFrame.new(-926.268, 25.998, 6.413, 0.043, 0.193, 0.980, 0.006, 0.981, -0.193, -0.999, 0.014, 0.041),
	CFrame.new(-1459.487, 2.760, 669.708, 0.991, 0.031, 0.129, -0.001, 0.974, -0.226, -0.133, 0.223, 0.966) * CFrame.new(0, 0, 5),
	CFrame.new(-1839.563, 12.334, 43.834, 0.735, 0.148, 0.662, -0.000, 0.976, -0.218, -0.678, 0.160, 0.717) * CFrame.new(0, 0, 5),
	CFrame.new(-2625.543, 12.284, -759.915, -0.041, 0.228, 0.973, 0.000, 0.974, -0.228, -0.999, -0.009, -0.040),
	CFrame.new(-3326.966, -9.079, -941.116, 0.329, 0.212, 0.920, -0.000, 0.974, -0.225, -0.944, 0.074, 0.321),
	CFrame.new(-3614.975, -29.626, -1396.650, 0.904, 0.099, 0.416, -0.000, 0.973, -0.232, -0.427, 0.210, 0.879),
	CFrame.new(-4154.276, -26.309, -1671.829, 0.302, 0.219, 0.928, 0.005, 0.973, -0.231, -0.953, 0.074, 0.293),
	CFrame.new(-4722.355, -65.885, -1519.478, -0.735, 0.028, 0.677, 0.008, 0.999, -0.033, -0.678, -0.018, -0.735),
	CFrame.new(-5130.196, -74.003, -891.922, -0.761, 0.152, 0.630, 0.007, 0.974, -0.227, -0.648, -0.169, -0.743),
	CFrame.new(-5263.064, -73.693, -443.458, -1.000, 0.004, -0.016, 0.008, 0.974, -0.224, 0.015, -0.225, -0.974),
	CFrame.new(-5835.653, -115.926, 132.166, -0.344, 0.164, 0.924, 0.066, 0.986, -0.151, -0.937, 0.009, -0.350),
	CFrame.new(-6094.300, -165.720, 383.025, -0.841, 0.032, 0.540, -0.010, 0.997, -0.074, -0.541, -0.068, -0.839),
	CFrame.new(-6328.751, -211.052, 673.646, -0.902, 0.061, 0.427, 0.000, 0.990, -0.141, -0.432, -0.127, -0.893),
	CFrame.new(-6587.236, -227.868, 941.343, -0.661, 0.166, 0.732, -0.000, 0.975, -0.221, -0.751, -0.146, -0.644),
	CFrame.new(-6854.230, -227.864, 1107.610, -0.607, 0.177, 0.775, 0.000, 0.975, -0.222, -0.795, -0.135, -0.592),
	CFrame.new(-7109.637, -227.903, 1282.685, -0.634, 0.173, 0.754, -0.000, 0.975, -0.224, -0.774, -0.142, -0.618),
	CFrame.new(-7262.330, -227.894, 1405.334, -0.611, 0.179, 0.771, 0.000, 0.974, -0.227, -0.791, -0.138, -0.595),
	CFrame.new(-7624.308, -227.886, 1632.237, -0.471, 0.199, 0.859, 0.001, 0.974, -0.225, -0.882, -0.106, -0.459),
	CFrame.new(-8153.211, -227.887, 1846.007, -0.335, 0.213, 0.918, 0.001, 0.974, -0.225, -0.942, -0.075, -0.327),
	CFrame.new(-9049.890, -227.825, 2334.867, -0.511, 0.170, 0.843, -0.000, 0.980, -0.198, -0.860, -0.101, -0.501),
}

local function getRaceVehicle()
	local currentChar = player.Character
	local humanoid = currentChar and currentChar:FindFirstChildOfClass("Humanoid")
	local seatPart = humanoid and humanoid.SeatPart
	if seatPart and seatPart.Parent and seatPart.Parent:IsA("Model") then
		return seatPart.Parent
	end
	return nil
end

local function raceTweenTo(model, targetCFrame, duration)
	local currentChar = player.Character
	local humanoid = currentChar and currentChar:FindFirstChildOfClass("Humanoid")
	local seatPart = humanoid and humanoid.SeatPart
	if not seatPart or not seatPart:IsA("BasePart") then
		return
	end
	model.PrimaryPart = seatPart

	local collisionSnapshot = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			collisionSnapshot[part] = part.CanCollide
			part.CanCollide = false
		end
	end

	local noclipConn = RunService.Stepped:Connect(function()
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end)

	local cfValue = Instance.new("CFrameValue")
	cfValue.Value = model:GetPivot()

	local changedConn = cfValue.Changed:Connect(function(nextCf)
		model:PivotTo(nextCf)
		resetModelVelocity(model)
	end)

	setWorkspaceGravity(0)
	resetModelVelocity(model)

	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut)
	local tween = TweenService:Create(cfValue, tweenInfo, { Value = targetCFrame })
	tween:Play()
	tween.Completed:Wait()

	changedConn:Disconnect()
	cfValue:Destroy()
	setWorkspaceGravity(DEFAULT_GRAVITY)
	resetModelVelocity(model)
	noclipConn:Disconnect()

	for part, canCollide in pairs(collisionSnapshot) do
		if part and part.Parent then
			part.CanCollide = canCollide
		end
	end
end

local function raceInstantTo(model, targetCFrame)
	local currentChar = player.Character
	local humanoid = currentChar and currentChar:FindFirstChildOfClass("Humanoid")
	local seatPart = humanoid and humanoid.SeatPart
	if not seatPart or not seatPart:IsA("BasePart") then
		return
	end
	model.PrimaryPart = seatPart
	setWorkspaceGravity(0)
	model:PivotTo(targetCFrame)
	resetModelVelocity(model)
	setWorkspaceGravity(DEFAULT_GRAVITY)
end

local function runRaceLoop()
	local showRaceTrack = resolvePath(ReplicatedStorage, { "Race", "Remotes", "ShowRaceTrack" })
	if not showRaceTrack or not showRaceTrack:IsA("RemoteEvent") then
		warn("[AutoRace] ShowRaceTrack remote missing")
		raceRunning = false
		return
	end

	while raceRunning do
		local currentChar = player.Character or player.CharacterAdded:Wait()
		local vehicle = getRaceVehicle()

		if vehicle then
			raceInstantTo(vehicle, raceCheckpoints[1])
		else
			currentChar:PivotTo(raceCheckpoints[1])
		end

		local raceStarted = false
		local conn = showRaceTrack.OnClientEvent:Connect(function(state)
			if state == true then
				raceStarted = true
			end
		end)

		local elapsed = 0
		while not raceStarted and elapsed < 60 and raceRunning do
			task.wait(0.5)
			elapsed += 0.5
		end
		conn:Disconnect()

		if not raceRunning then
			break
		end

		if not raceStarted then
			warn("[AutoRace] ShowRaceTrack timeout")
			task.wait(3)
			continue
		end

		task.wait(12)

		for index = 2, #raceCheckpoints do
			if not raceRunning then
				break
			end
			currentChar = player.Character or player.CharacterAdded:Wait()
			vehicle = getRaceVehicle()
			if vehicle then
				raceTweenTo(vehicle, raceCheckpoints[index], raceTpTime)
			else
				currentChar:PivotTo(raceCheckpoints[index])
			end
			task.wait(1)
		end

		task.wait(2)
	end
end

local window = Rayfield:CreateWindow({
	name     = "Projectsion",
	subtitle = "Driving Experience: Japan",
	theme    = "cobalt",
})

local autoJobTab = window:CreateTab({ name = "AutoFarm" })

autoJobTab:CreateDropdown({
	name            = "Select Vehicle",
	options         = vehicleList,
	currentOption   = { selectedVehicle },
	multipleOptions = false,
	callback        = function(option)
		selectedVehicle = type(option) == "table" and option[1] or option
	end,
})

autoJobTab:CreateSlider({
	name      = "Teleport Delay",
	range     = { 1, 60 },
	increment = 1,
	value     = teleportTime,
	suffix    = " Seconds",
	callback  = function(value)
		teleportTime = value
	end,
})

local autoFarmToggle = autoJobTab:CreateToggle({
	name     = "Start AutoFarm",
	callback = function(value)
		autofarmActive = value
		if autofarmActive then
			initialMoney      = getPlayerMoney()
			farmStartTime     = os.clock()
			lastEarned        = 0
			currentHourlyRate = 0
			task.spawn(runCourierAutofarm)
		else
			countdownTime     = 0
			setWorkspaceGravity(DEFAULT_GRAVITY)
			lastEarned        = 0
			currentHourlyRate = 0
		end
	end,
})

local autoRaceTab = window:CreateTab({ name = "Auto Race" })

autoRaceTab:CreateSlider({
	name      = "Teleport Time",
	range     = { 1, 20 },
	increment = 1,
	value     = raceTpTime,
	suffix    = " Seconds",
	callback  = function(value)
		raceTpTime = value
	end,
})

local autoRaceToggle
autoRaceToggle = autoRaceTab:CreateToggle({
	name     = "Start Auto Race",
	callback = function(state)
		if state then
			local vehicle = getRaceVehicle()
			if not vehicle then
				Rayfield:Notify({
					title    = "Auto Race",
					content  = "Spawn your car first before starting the auto race.",
					duration = 5,
				})
				raceRunning = false
				if autoRaceToggle and type(autoRaceToggle.Set) == "function" then
					autoRaceToggle:Set(false)
				end
				return
			end
			raceRunning = true
			task.spawn(runRaceLoop)
		else
			raceRunning = false
		end
	end,
})

local statsTab = window:CreateTab({ name = "Stats" })

local nextTeleportStat = statsTab:CreateStat({
	name   = "Next Teleport In",
	suffix = "s",
	value  = 0,
})

local earnedMoneyStat = statsTab:CreateStat({
	name   = "Total Earned Money",
	prefix = "¥",
	value  = 0,
})

local hourlyRateStat = statsTab:CreateStat({
	name   = "Income per Hour",
	prefix = "¥",
	suffix = " / Hour",
	value  = 0,
})

task.spawn(function()
	while task.wait(0.5) do
		if autofarmActive then
			nextTeleportStat:Set(math.ceil(countdownTime))
			local currentMoney = getPlayerMoney()
			if initialMoney == 0 and currentMoney > 0 then
				initialMoney = currentMoney
			end
			local earned = math.max(0, currentMoney - initialMoney)
			earnedMoneyStat:Set(earned)
			if earned > lastEarned then
				local elapsedTime = math.max(1, os.clock() - farmStartTime)
				local newRate = math.floor((earned / elapsedTime) * 3600)
				if newRate > currentHourlyRate then
					currentHourlyRate = newRate
					hourlyRateStat:Set(currentHourlyRate)
				end
				lastEarned = earned
			end
		else
			nextTeleportStat:Set(0)
			lastEarned        = 0
			currentHourlyRate = 0
		end
	end
end)

local miscTab = window:CreateTab({ name = "Misc" })

miscTab:CreateButton({
	name     = "Reset Character",
	callback = function()
		if player.Character then
			player.Character:BreakJoints()
		end
	end,
})

miscTab:CreateButton({
	name     = "Open Basic Box (instant)",
	callback = function()
		task.spawn(function()
			local rollRemote = resolvePath(ReplicatedStorage, { "Box", "Remotes", "Client", "RollBox" })
			if not rollRemote or not rollRemote:IsA("RemoteEvent") then
				return
			end
			for _ = 1, 50 do
				task.wait(0.05)
				rollRemote:FireServer("BasicBox")
			end
		end)
	end,
})

local spinEvent     = resolvePath(ReplicatedStorage, { "Gashapon", "Events", "Spin" })
local notifEvent    = resolvePath(ReplicatedStorage, { "General", "NotificatePlayer" })
local showInterface = resolvePath(ReplicatedStorage, { "Gashapon", "Events", "ShowInterface" })

local gashaponConfig = {
	IsRunning = false,
	ItemType  = "Basic A",
	TotalSpin = 150,
	DelayAnim = 5,
	SpinCount = 0,
}

local killConn = nil

miscTab:CreateSection({ name = "Gashapon Auto Spin" })

miscTab:CreateDropdown({
	name            = "Item Type",
	options         = { "Basic A", "Basic B", "Basic C", "Basic D", "Basic E", "Basic F" },
	currentOption   = { "Basic A" },
	multipleOptions = false,
	callback        = function(option)
		gashaponConfig.ItemType = type(option) == "table" and option[1] or option
	end,
})

miscTab:CreateSlider({
	name      = "Total Spins",
	range     = { 1, 10000 },
	increment = 1,
	value     = 150,
	suffix    = "x",
	callback  = function(value)
		gashaponConfig.TotalSpin = value
	end,
})

miscTab:CreateSlider({
	name      = "Spin Delay",
	range     = { 1, 15 },
	increment = 0.5,
	value     = 5,
	suffix    = "s",
	callback  = function(value)
		gashaponConfig.DelayAnim = value
	end,
})

if showInterface and showInterface:IsA("RemoteEvent") then
	showInterface.OnClientEvent:Connect(function(itemType, priceStr, colors)
		if not gashaponConfig.IsRunning then
			return
		end
		local colorInfo = ""
		if type(colors) == "table" and typeof(colors[1]) == "Color3" then
			local c = colors[1]
			colorInfo = string.format(" | Color: R=%.2f G=%.2f B=%.2f", c.R, c.G, c.B)
		end
		print(string.format("[Gashapon] #%d -> %s | %s%s", gashaponConfig.SpinCount, tostring(itemType), tostring(priceStr), colorInfo))
	end)
end

miscTab:CreateToggle({
	name     = "Auto Spin Gashapon",
	callback = function(state)
		gashaponConfig.IsRunning = state

		if killConn then
			killConn:Disconnect()
			killConn = nil
		end

		if not state then
			print("[Gashapon] Stopped manually at spin " .. gashaponConfig.SpinCount)
			return
		end

		gashaponConfig.SpinCount = 0
		if notifEvent and notifEvent:IsA("RemoteEvent") then
			killConn = notifEvent.OnClientEvent:Connect(function(...)
				for _, msg in ipairs({ ... }) do
					if type(msg) == "string" and string.find(msg, "Not enough currency", 1, true) then
						gashaponConfig.IsRunning = false
						if killConn then
							killConn:Disconnect()
							killConn = nil
						end
					end
				end
			end)
		end

		task.spawn(function()
			print("[Gashapon] Starting " .. gashaponConfig.TotalSpin .. "x on [" .. gashaponConfig.ItemType .. "]")
			for i = 1, gashaponConfig.TotalSpin do
				if not gashaponConfig.IsRunning then
					break
				end
				gashaponConfig.SpinCount = i
				print("[Gashapon] Spin " .. i .. "/" .. gashaponConfig.TotalSpin)

				if spinEvent and spinEvent:IsA("RemoteEvent") then
					spinEvent:FireServer(gashaponConfig.ItemType)
				end

				task.wait(0.5)

				if showInterface and type(firesignal) == "function" then
					pcall(firesignal, showInterface.OnClientEvent, gashaponConfig.ItemType, "\xC2\xA53.000.000", {
						Color3.new(0.86666697263718, 0.86666697263718, 0.86666697263718),
					})
				end

				task.wait(gashaponConfig.DelayAnim + math.random() * 0.5)
			end

			if gashaponConfig.IsRunning then
				print("[Gashapon] Done. " .. gashaponConfig.TotalSpin .. "x completed.")
			else
				print("[Gashapon] Stopped at spin " .. gashaponConfig.SpinCount .. "/" .. gashaponConfig.TotalSpin)
			end

			gashaponConfig.IsRunning = false
			if killConn then
				killConn:Disconnect()
				killConn = nil
			end
		end)
	end,
})

GuiService.ErrorMessageChanged:Connect(function(errMsg)
	if errMsg and errMsg ~= "" then
		print("[Projectsion] Disconnected: " .. errMsg)
	end
end)
