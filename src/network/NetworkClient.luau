--!strict
-- Client-side networking. Sends local inputs and receives remote inputs.
-- Works with MatchServer's relay pattern.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InputEncoder = require(ReplicatedStorage:WaitForChild("RobloxRollback"):WaitForChild("core"):WaitForChild("InputEncoder"))

local NetworkClient = {}
NetworkClient.__index = NetworkClient

function NetworkClient.new(
	onMatchStart: (data: any) -> (),
	onMatchEnd: () -> (),
	onRemoteInput: (frame: number, bits: number) -> (),
	folderName: string?
)
	local self = setmetatable({}, NetworkClient)
	self._connections = {} :: { RBXScriptConnection }
	self._recentInputs = {} :: { { frame: number, bits: number } }
	self._redundancy = 3 -- send last N frames per packet

	local folder = ReplicatedStorage:WaitForChild(folderName or "RollbackMatch", 30)
	if not folder then
		warn("[RollbackNetcode] No match folder found")
		return self
	end

	self._inputEvent = folder:WaitForChild("InputEvent") :: UnreliableRemoteEvent
	self._matchEvent = folder:WaitForChild("MatchEvent") :: RemoteEvent

	table.insert(self._connections, self._inputEvent.OnClientEvent:Connect(function(inputBuf: buffer, _senderIndex: number)
		for _, input in InputEncoder.decodeBatch(inputBuf) do
			onRemoteInput(input.frame, input.bits)
		end
	end))

	table.insert(self._connections, self._matchEvent.OnClientEvent:Connect(function(eventType: string, data: any)
		if eventType == "start" then
			onMatchStart(data)
		elseif eventType == "end" then
			onMatchEnd()
		end
	end))

	return self
end

function NetworkClient:sendInput(frame: number, bits: number)
	table.insert(self._recentInputs, { frame = frame, bits = bits })
	while #self._recentInputs > self._redundancy do
		table.remove(self._recentInputs, 1)
	end
	if self._inputEvent then
		self._inputEvent:FireServer(InputEncoder.encodeBatch(self._recentInputs))
	end
end

function NetworkClient:destroy()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
end

return NetworkClient
