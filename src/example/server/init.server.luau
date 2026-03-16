--!strict
-- src/server/rollback/init.server.luau
-- Server entry: matchmakes 2 players and starts a rollback match.

local Players = game:GetService("Players")
local MatchServer = require(script.MatchServer)

local waitingPlayer: Player? = nil
local activeMatch: any = nil

Players.PlayerAdded:Connect(function(player: Player)
	if waitingPlayer == nil then
		waitingPlayer = player
		print("[Rollback Server] Player", player.Name, "waiting for opponent...")
	else
		local p1 = waitingPlayer :: Player
		local p2 = player
		waitingPlayer = nil

		print("[Rollback Server] Starting match:", p1.Name, "vs", p2.Name)
		activeMatch = MatchServer.new(p1, p2)
		activeMatch:start()
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	if waitingPlayer == player then
		waitingPlayer = nil
	end
	if activeMatch then
		activeMatch:destroy()
		activeMatch = nil
		-- Put remaining player back in waiting
		for _, remainingPlayer in Players:GetPlayers() do
			if remainingPlayer ~= player then
				waitingPlayer = remainingPlayer
				print("[Rollback Server] Player", remainingPlayer.Name, "waiting for new opponent...")
				break
			end
		end
	end
end)

print("[Rollback Server] Ready. Waiting for 2 players...")
