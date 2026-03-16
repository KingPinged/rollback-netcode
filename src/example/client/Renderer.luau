--!strict
-- src/client/rollback/Renderer.luau
-- Drives Roblox Instances from game state tables.
-- Creates simple visual representations of the fighters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("rollback"):WaitForChild("Config"))

local Renderer = {}
Renderer.__index = Renderer

local STATE_COLORS_P1: { [string]: Color3 } = {
	idle = Color3.fromRGB(70, 130, 180),
	walk = Color3.fromRGB(100, 160, 210),
	jump = Color3.fromRGB(135, 206, 250),
	punch = Color3.fromRGB(255, 100, 100),
	kick = Color3.fromRGB(255, 150, 50),
	special = Color3.fromRGB(180, 50, 255),
	block = Color3.fromRGB(100, 200, 100),
	hitstun = Color3.fromRGB(255, 255, 0),
	knockdown = Color3.fromRGB(150, 50, 50),
}

local STATE_COLORS_P2: { [string]: Color3 } = {
	idle = Color3.fromRGB(200, 70, 70),
	walk = Color3.fromRGB(220, 100, 100),
	jump = Color3.fromRGB(250, 135, 135),
	punch = Color3.fromRGB(255, 100, 100),
	kick = Color3.fromRGB(255, 150, 50),
	special = Color3.fromRGB(180, 50, 255),
	block = Color3.fromRGB(100, 200, 100),
	hitstun = Color3.fromRGB(255, 255, 0),
	knockdown = Color3.fromRGB(150, 50, 50),
}

function Renderer.new()
	local self = setmetatable({}, Renderer)

	-- Create world folder
	self._folder = Instance.new("Folder")
	self._folder.Name = "RollbackVisuals"
	self._folder.Parent = workspace

	-- Create player bodies
	self._p1Body = Renderer._createBody("Player1", Color3.fromRGB(70, 130, 180))
	self._p1Body.Parent = self._folder
	self._p2Body = Renderer._createBody("Player2", Color3.fromRGB(200, 70, 70))
	self._p2Body.Parent = self._folder

	-- Stage floor
	local floor = Instance.new("Part")
	floor.Name = "StageFloor"
	floor.Size = Vector3.new(Config.STAGE_WIDTH, 1, 20)
	floor.Position = Vector3.new(0, -0.5, 0)
	floor.Anchored = true
	floor.Material = Enum.Material.SmoothPlastic
	floor.Color = Color3.fromRGB(60, 60, 60)
	floor.Parent = self._folder

	-- Stage walls
	for _, side in { -1, 1 } do
		local wall = Instance.new("Part")
		wall.Name = "Wall"
		wall.Size = Vector3.new(1, 10, 20)
		wall.Position = Vector3.new(side * Config.STAGE_WIDTH / 2, 5, 0)
		wall.Anchored = true
		wall.Transparency = 0.8
		wall.Material = Enum.Material.ForceField
		wall.Parent = self._folder
	end

	-- HUD
	self._gui = Renderer._createHUD()
	self._gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return self
end

function Renderer._createBody(name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(Config.PLAYER_WIDTH * 2, Config.PLAYER_HEIGHT, 2)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.CastShadow = true
	return part
end

function Renderer._createHUD(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "RollbackHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100

	-- Health bars container (non-blocking — clicks pass through)
	local barsFrame = Instance.new("Frame")
	barsFrame.Name = "HealthBars"
	barsFrame.Size = UDim2.new(1, 0, 0, 40)
	barsFrame.Position = UDim2.new(0, 0, 0, 10)
	barsFrame.BackgroundTransparency = 1
	barsFrame.Active = false
	barsFrame.Parent = gui

	-- P1 health bar
	local p1BG = Instance.new("Frame")
	p1BG.Name = "P1HealthBG"
	p1BG.Size = UDim2.new(0.42, 0, 0, 30)
	p1BG.Position = UDim2.new(0.02, 0, 0, 5)
	p1BG.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	p1BG.BorderSizePixel = 0
	p1BG.Parent = barsFrame
	Instance.new("UICorner", p1BG).CornerRadius = UDim.new(0, 4)

	local p1Bar = Instance.new("Frame")
	p1Bar.Name = "P1Health"
	p1Bar.Size = UDim2.new(1, 0, 1, 0)
	p1Bar.BackgroundColor3 = Color3.fromRGB(70, 130, 180)
	p1Bar.BorderSizePixel = 0
	p1Bar.Parent = p1BG
	Instance.new("UICorner", p1Bar).CornerRadius = UDim.new(0, 4)

	-- P2 health bar
	local p2BG = Instance.new("Frame")
	p2BG.Name = "P2HealthBG"
	p2BG.Size = UDim2.new(0.42, 0, 0, 30)
	p2BG.Position = UDim2.new(0.56, 0, 0, 5)
	p2BG.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	p2BG.BorderSizePixel = 0
	p2BG.Parent = barsFrame
	Instance.new("UICorner", p2BG).CornerRadius = UDim.new(0, 4)

	local p2Bar = Instance.new("Frame")
	p2Bar.Name = "P2Health"
	p2Bar.Size = UDim2.new(1, 0, 1, 0)
	p2Bar.BackgroundColor3 = Color3.fromRGB(200, 70, 70)
	p2Bar.BorderSizePixel = 0
	p2Bar.Parent = p2BG
	Instance.new("UICorner", p2Bar).CornerRadius = UDim.new(0, 4)

	-- Timer (truly centered between the two health bars)
	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "Timer"
	timerLabel.Size = UDim2.new(0.12, 0, 0, 40)
	timerLabel.AnchorPoint = Vector2.new(0.5, 0)
	timerLabel.Position = UDim2.new(0.5, 0, 0, 2)
	timerLabel.BackgroundTransparency = 1
	timerLabel.TextColor3 = Color3.new(1, 1, 1)
	timerLabel.TextSize = 28
	timerLabel.Font = Enum.Font.GothamBold
	timerLabel.Text = "99"
	timerLabel.Parent = barsFrame

	-- Stats label (centered below health bars)
	local statsLabel = Instance.new("TextLabel")
	statsLabel.Name = "Stats"
	statsLabel.Size = UDim2.new(0.5, 0, 0, 18)
	statsLabel.AnchorPoint = Vector2.new(0.5, 0)
	statsLabel.Position = UDim2.new(0.5, 0, 0, 48)
	statsLabel.BackgroundTransparency = 1
	statsLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	statsLabel.TextSize = 12
	statsLabel.Font = Enum.Font.RobotoMono
	statsLabel.Text = "Frame: 0 | Rollbacks: 0"
	statsLabel.Parent = gui

	return gui
end

function Renderer:update(state: any, stats: any?)
	local p1 = state.player1
	local p2 = state.player2

	-- Update positions
	self._p1Body.CFrame = CFrame.new(p1.x, p1.y + Config.PLAYER_HEIGHT / 2, 0)
	self._p2Body.CFrame = CFrame.new(p2.x, p2.y + Config.PLAYER_HEIGHT / 2, 0)

	-- Color by state
	self._p1Body.Color = STATE_COLORS_P1[p1.state] or Color3.fromRGB(70, 130, 180)
	self._p2Body.Color = STATE_COLORS_P2[p2.state] or Color3.fromRGB(200, 70, 70)

	-- Health bars
	local p1Bar = self._gui:FindFirstChild("HealthBars") and self._gui.HealthBars:FindFirstChild("P1HealthBG") and self._gui.HealthBars.P1HealthBG:FindFirstChild("P1Health")
	local p2Bar = self._gui:FindFirstChild("HealthBars") and self._gui.HealthBars:FindFirstChild("P2HealthBG") and self._gui.HealthBars.P2HealthBG:FindFirstChild("P2Health")

	if p1Bar then
		p1Bar.Size = UDim2.new(math.clamp(p1.health / p1.maxHealth, 0, 1), 0, 1, 0)
	end
	if p2Bar then
		p2Bar.Size = UDim2.new(math.clamp(p2.health / p2.maxHealth, 0, 1), 0, 1, 0)
	end

	-- Timer
	local timerLabel = self._gui:FindFirstChild("HealthBars") and self._gui.HealthBars:FindFirstChild("Timer")
	if timerLabel then
		(timerLabel :: TextLabel).Text = tostring(math.ceil(state.roundTimer / Config.TICK_RATE))
	end

	-- Stats
	if stats then
		local statsLabel = self._gui:FindFirstChild("Stats")
		if statsLabel then
			(statsLabel :: TextLabel).Text = string.format(
				"F:%d | RB:%d | Depth:%d | Resim:%d | Acc:%.0f%%",
				state.frame, stats.rollbackCount, stats.maxRollbackDepth,
				stats.totalResimFrames, stats.predictionAccuracy * 100
			)
		end
	end
end

function Renderer:destroy()
	self._folder:Destroy()
	self._gui:Destroy()
end

return Renderer
