--!strict
-- src/client/rollback/init.client.luau
-- Client-side game loop: reads input, runs rollback simulation, renders.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("rollback"):WaitForChild("Config"))
local RollbackController = require(ReplicatedStorage.Shared.rollback.RollbackController)
local InputReader = require(script.InputReader)
local NetworkClient = require(script.NetworkClient)
local Renderer = require(script.Renderer)

local StarterGui = game:GetService("StarterGui")
local localPlayer = Players.LocalPlayer

-- State
local controller: any = nil
local renderer: any = nil
local network: any = nil
local matchActive = false
local accumulator = 0

local function hideCharacter()
	local char = localPlayer.Character
	if not char then return end
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			part.CastShadow = false
		elseif part:IsA("Decal") or part:IsA("Texture") then
			part.Transparency = 1
		end
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = 0
	end
end

local function setupCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.new(0, 8, 30) * CFrame.Angles(math.rad(-10), 0, 0)
		camera.FieldOfView = 50
	end
end

local function hideDefaultUI()
	-- Hide all default Roblox GUIs
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
	-- Hide any existing ScreenGuis from other scripts (like PickaxeMenu)
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		for _, gui in playerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Name ~= "RollbackHUD" then
				gui.Enabled = false
			end
		end
	end
end

local function onMatchStart(data: any)
	print("[Rollback] Match starting! You are Player", data.playerIndex, "vs", data.opponentName)

	controller = RollbackController.new(data.playerIndex)
	renderer = Renderer.new()
	matchActive = true
	accumulator = 0

	-- Hide player character, other UI, and fix camera
	hideCharacter()
	hideDefaultUI()
	setupCamera()

	-- Also hide character on respawn
	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.1)
		hideCharacter()
	end)
end

local function onMatchEnd()
	print("[Rollback] Match ended!")
	matchActive = false
	if controller then
		controller:destroy()
		controller = nil
	end
	if renderer then
		renderer:destroy()
		renderer = nil
	end
end

local function onRemoteInput(frame: number, bits: number)
	if controller then
		controller:addRemoteInput(frame, bits)
	end
end

-- Initialize network
network = NetworkClient.new(onMatchStart, onMatchEnd, onRemoteInput)

-- Fixed-timestep game loop
RunService.Heartbeat:Connect(function(dt: number)
	if not matchActive or not controller then
		return
	end

	accumulator += dt

	while accumulator >= Config.TICK_INTERVAL do
		accumulator -= Config.TICK_INTERVAL

		-- Read local input
		local inputBits = InputReader.read()
		local targetFrame = controller:getCurrentState().frame + 1 + Config.INPUT_DELAY

		-- Record local input
		controller:addLocalInput(targetFrame, inputBits)

		-- Send to server (with redundancy)
		network:sendInput(targetFrame, inputBits)

		-- Advance simulation (handles rollback internally)
		controller:advance()
	end

	-- Render current state
	local state = controller:getCurrentState()
	local stats = controller:getStats()
	renderer:update(state, stats)

	-- Keep camera locked on the action
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		local midX = (state.player1.x + state.player2.x) / 2
		camera.CFrame = CFrame.new(midX, 8, 30) * CFrame.Angles(math.rad(-10), 0, 0)
	end
end)

print("[Rollback] Client ready. Waiting for match...")
