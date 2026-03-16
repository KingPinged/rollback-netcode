--!strict
-- Server-side match manager. Receives inputs from both players and relays them.
-- The server is a relay — it does not run the simulation.
-- Plug this into your existing matchmaking system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InputEncoder = require(ReplicatedStorage:WaitForChild("RobloxRollback"):WaitForChild("core"):WaitForChild("InputEncoder"))

local MatchServer = {}
MatchServer.__index = MatchServer

function MatchServer.new(player1: Player, player2: Player, parentFolder: Instance?)
	local self = setmetatable({}, MatchServer)

	self.player1 = player1
	self.player2 = player2
	self.started = false

	local folder = Instance.new("Folder")
	folder.Name = "RollbackMatch"
	folder.Parent = parentFolder or ReplicatedStorage

	self.inputEvent = Instance.new("UnreliableRemoteEvent")
	self.inputEvent.Name = "InputEvent"
	self.inputEvent.Parent = folder

	self.matchEvent = Instance.new("RemoteEvent")
	self.matchEvent.Name = "MatchEvent"
	self.matchEvent.Parent = folder

	self._folder = folder
	self._connections = {} :: { RBXScriptConnection }

	return self
end

function MatchServer:start()
	self.matchEvent:FireClient(self.player1, "start", {
		playerIndex = 1,
		opponentName = self.player2.Name,
		startTime = workspace:GetServerTimeNow(),
	})
	self.matchEvent:FireClient(self.player2, "start", {
		playerIndex = 2,
		opponentName = self.player1.Name,
		startTime = workspace:GetServerTimeNow(),
	})

	local conn = self.inputEvent.OnServerEvent:Connect(function(player: Player, inputBuf: buffer)
		if player == self.player1 then
			self.inputEvent:FireClient(self.player2, inputBuf, 1)
		elseif player == self.player2 then
			self.inputEvent:FireClient(self.player1, inputBuf, 2)
		end
	end)
	table.insert(self._connections, conn)

	self.started = true
end

function MatchServer:stop()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	pcall(function() self.matchEvent:FireClient(self.player1, "end", {}) end)
	pcall(function() self.matchEvent:FireClient(self.player2, "end", {}) end)
	self._folder:Destroy()
	self.started = false
end

function MatchServer:destroy()
	if self.started then self:stop() end
end

return MatchServer
