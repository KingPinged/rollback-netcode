--!strict
-- src/client/rollback/InputReader.luau
-- Reads keyboard input and produces a bitfield each frame.

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InputEncoder = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("rollback"):WaitForChild("InputEncoder"))
local FLAGS = InputEncoder.FLAGS

local InputReader = {}

local KEY_MAP = {
	[Enum.KeyCode.W] = FLAGS.UP,
	[Enum.KeyCode.S] = FLAGS.DOWN,
	[Enum.KeyCode.A] = FLAGS.LEFT,
	[Enum.KeyCode.D] = FLAGS.RIGHT,
	[Enum.KeyCode.J] = FLAGS.PUNCH,
	[Enum.KeyCode.K] = FLAGS.KICK,
	[Enum.KeyCode.L] = FLAGS.BLOCK,
	[Enum.KeyCode.I] = FLAGS.SPECIAL,
	[Enum.KeyCode.Space] = FLAGS.JUMP,
	[Enum.KeyCode.LeftShift] = FLAGS.DASH,
}

function InputReader.read(): number
	local bits = 0
	for keyCode, flag in KEY_MAP do
		if UserInputService:IsKeyDown(keyCode) then
			bits = bit32.bor(bits, flag)
		end
	end
	return bits
end

return InputReader
