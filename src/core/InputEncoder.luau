--!strict
-- Compact binary serialization for input packets.
-- Each packet: frame (u32) + input bits (u16) = 6 bytes.
-- Fits easily within UnreliableRemoteEvent's 1000-byte limit.

local PACKET_SIZE = 6

local InputEncoder = {}

function InputEncoder.encode(frame: number, inputBits: number): buffer
	local buf = buffer.create(PACKET_SIZE)
	buffer.writeu32(buf, 0, frame)
	buffer.writeu16(buf, 4, inputBits)
	return buf
end

function InputEncoder.decode(buf: buffer): (number, number)
	return buffer.readu32(buf, 0), buffer.readu16(buf, 4)
end

function InputEncoder.encodeBatch(inputs: { { frame: number, bits: number } }): buffer
	local count = math.min(#inputs, 166) -- 166 * 6 = 996 < 1000 byte limit
	local buf = buffer.create(2 + count * PACKET_SIZE)
	buffer.writeu16(buf, 0, count)
	for i = 1, count do
		local offset = 2 + (i - 1) * PACKET_SIZE
		buffer.writeu32(buf, offset, inputs[i].frame)
		buffer.writeu16(buf, offset + 4, inputs[i].bits)
	end
	return buf
end

function InputEncoder.decodeBatch(buf: buffer): { { frame: number, bits: number } }
	local count = buffer.readu16(buf, 0)
	local results = table.create(count)
	for i = 1, count do
		local offset = 2 + (i - 1) * PACKET_SIZE
		results[i] = {
			frame = buffer.readu32(buf, offset),
			bits = buffer.readu16(buf, offset + 4),
		}
	end
	return results
end

function InputEncoder.hasFlag(bits: number, flag: number): boolean
	return bit32.band(bits, flag) ~= 0
end

return InputEncoder
