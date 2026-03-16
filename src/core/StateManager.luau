--!strict
-- Ring buffer of game state snapshots.
-- Stores N frames of history so the controller can load any recent state for rollback.

local StateManager = {}
StateManager.__index = StateManager

function StateManager.new(size: number, copyFn: (any) -> any)
	local self = setmetatable({}, StateManager)
	self._states = table.create(size)
	self._size = size
	self._copyFn = copyFn
	return self
end

function StateManager:save(state: any)
	local idx = (state.frame % self._size) + 1
	self._states[idx] = self._copyFn(state)
end

function StateManager:load(frame: number): any
	local idx = (frame % self._size) + 1
	local state = self._states[idx]
	if state and state.frame == frame then
		return self._copyFn(state)
	end
	return nil
end

function StateManager:clear()
	table.clear(self._states)
end

return StateManager
