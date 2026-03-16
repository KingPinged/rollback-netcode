--!strict
-- GGPO-style rollback controller.
-- Generic — works with any game as long as you provide a SimulationAdapter.
--
-- Usage:
--   local controller = RollbackController.new(adapter, localPlayerIndex, config?)
--   controller:addLocalInput(frame, bits)
--   controller:addRemoteInput(frame, bits)
--   local state = controller:advance()

local Config = require(script.Parent.Config)
local StateManager = require(script.Parent.StateManager)
local InputBuffer = require(script.Parent.InputBuffer)

local RollbackController = {}
RollbackController.__index = RollbackController

function RollbackController.new(adapter: any, localPlayerIndex: number, configOverrides: { [string]: any }?)
	local self = setmetatable({}, RollbackController)

	local config = Config.merge(configOverrides)
	self._config = config
	self._adapter = adapter
	self.localPlayerIndex = localPlayerIndex
	self.remotePlayerIndex = if localPlayerIndex == 1 then 2 else 1

	self.stateManager = StateManager.new(config.stateBufferSize, adapter.copyState)
	self.localInputs = InputBuffer.new(config.inputBufferSize)
	self.remoteInputs = InputBuffer.new(config.inputBufferSize)

	self.currentState = adapter.createInitialState()
	self.syncFrame = 0

	self.stats = {
		rollbackCount = 0,
		maxRollbackDepth = 0,
		totalResimFrames = 0,
		predictionAccuracy = 1.0,
	}
	self._predictions = 0
	self._correctPredictions = 0

	return self
end

function RollbackController:addRemoteInput(frame: number, bits: number)
	local predictedBits, wasConfirmed = self.remoteInputs:getInput(frame)
	if not wasConfirmed then
		self._predictions += 1
		if predictedBits == bits then
			self._correctPredictions += 1
		end
	end
	self.remoteInputs:addConfirmed(frame, bits)
end

function RollbackController:addLocalInput(frame: number, bits: number)
	self.localInputs:addConfirmed(frame, bits)
end

function RollbackController:_updateSyncFrame()
	local frame = self.syncFrame
	while frame < self.currentState.frame do
		frame += 1
		if not self.localInputs:isConfirmed(frame) or not self.remoteInputs:isConfirmed(frame) then
			frame -= 1
			break
		end
	end
	self.syncFrame = frame
end

function RollbackController:_getInputForPlayer(playerIndex: number, frame: number): number
	local buf = if playerIndex == self.localPlayerIndex then self.localInputs else self.remoteInputs
	local bits, _confirmed = buf:getInput(frame)
	return bits
end

function RollbackController:advance(): any
	local currentFrame = self.currentState.frame
	self:_updateSyncFrame()

	local rollbackTo = -1
	for f = self.syncFrame + 1, currentFrame do
		if self.remoteInputs:isConfirmed(f) then
			rollbackTo = f - 1
			break
		end
	end

	if rollbackTo >= 0 and rollbackTo < currentFrame then
		local depth = currentFrame - rollbackTo
		if depth > self._config.maxRollbackFrames then
			depth = self._config.maxRollbackFrames
			rollbackTo = currentFrame - depth
		end

		local oldState = self.stateManager:load(rollbackTo)
		if oldState then
			self.stats.rollbackCount += 1
			self.stats.maxRollbackDepth = math.max(self.stats.maxRollbackDepth, depth)

			local state = oldState
			for f = rollbackTo + 1, currentFrame do
				local p1Input = self:_getInputForPlayer(1, f)
				local p2Input = self:_getInputForPlayer(2, f)
				state = self._adapter.simulate(state, p1Input, p2Input)
				self.stateManager:save(state)
				self.stats.totalResimFrames += 1
			end
			self.currentState = state
		end
		self:_updateSyncFrame()
	end

	local nextFrame = self.currentState.frame + 1
	local p1Input = self:_getInputForPlayer(1, nextFrame)
	local p2Input = self:_getInputForPlayer(2, nextFrame)

	self.currentState = self._adapter.simulate(self.currentState, p1Input, p2Input)
	self.stateManager:save(self.currentState)

	if self._predictions > 0 then
		self.stats.predictionAccuracy = self._correctPredictions / self._predictions
	end

	return self.currentState
end

function RollbackController:getCurrentState(): any
	return self.currentState
end

function RollbackController:getConfig(): any
	return self._config
end

function RollbackController:getStats(): any
	return self.stats
end

function RollbackController:destroy()
	self.stateManager:clear()
	self.localInputs:clear()
	self.remoteInputs:clear()
end

return RollbackController
