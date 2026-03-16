--!strict
-- Per-player input ring buffer with prediction.
-- Stores confirmed inputs and predicts unknown frames by repeating the last known input.

local InputBuffer = {}
InputBuffer.__index = InputBuffer

function InputBuffer.new(size: number)
	local self = setmetatable({}, InputBuffer)
	self._inputs = table.create(size, 0)
	self._confirmed = table.create(size, false)
	self._size = size
	self._lastConfirmedFrame = -1
	return self
end

function InputBuffer:addConfirmed(frame: number, bits: number)
	local idx = (frame % self._size) + 1
	self._inputs[idx] = bits
	self._confirmed[idx] = true
	if frame > self._lastConfirmedFrame then
		self._lastConfirmedFrame = frame
	end
end

function InputBuffer:getInput(frame: number): (number, boolean)
	local idx = (frame % self._size) + 1
	if self._confirmed[idx] then
		return self._inputs[idx] or 0, true
	end
	if self._lastConfirmedFrame >= 0 then
		local lastIdx = (self._lastConfirmedFrame % self._size) + 1
		return self._inputs[lastIdx] or 0, false
	end
	return 0, false
end

function InputBuffer:isConfirmed(frame: number): boolean
	local idx = (frame % self._size) + 1
	return self._confirmed[idx] == true
end

function InputBuffer:getLastConfirmedFrame(): number
	return self._lastConfirmedFrame
end

function InputBuffer:clear()
	table.clear(self._inputs)
	table.clear(self._confirmed)
	self._lastConfirmedFrame = -1
end

return InputBuffer
