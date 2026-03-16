--!strict
-- src/shared/rollback/Collision.luau
-- Pure AABB collision detection — no Roblox physics dependency.

local Collision = {}

export type AABB = {
	x: number,      -- center X
	y: number,      -- bottom Y
	halfW: number,  -- half width
	height: number, -- full height
}

function Collision.overlaps(a: AABB, b: AABB): boolean
	-- X axis overlap
	if math.abs(a.x - b.x) >= (a.halfW + b.halfW) then
		return false
	end
	-- Y axis overlap (y is bottom, top is y + height)
	local aTop = a.y + a.height
	local bTop = b.y + b.height
	if a.y >= bTop or b.y >= aTop then
		return false
	end
	return true
end

-- Push two AABBs apart horizontally (returns corrected x positions)
function Collision.pushApart(a: AABB, b: AABB): (number, number)
	local overlap = (a.halfW + b.halfW) - math.abs(a.x - b.x)
	if overlap <= 0 then
		return a.x, b.x
	end
	local push = overlap / 2
	if a.x < b.x then
		return a.x - push, b.x + push
	else
		return a.x + push, b.x - push
	end
end

-- Clamp position within stage bounds
function Collision.clampToStage(x: number, halfW: number, stageWidth: number): number
	local halfStage = stageWidth / 2
	return math.clamp(x, -halfStage + halfW, halfStage - halfW)
end

-- Generate attack hitbox relative to player position and facing
function Collision.getAttackHitbox(playerX: number, playerY: number, facingRight: boolean, reach: number, hitboxHeight: number): AABB
	local offsetX = if facingRight then reach / 2 + 1 else -(reach / 2 + 1)
	return {
		x = playerX + offsetX,
		y = playerY + 1, -- chest height
		halfW = reach / 2,
		height = hitboxHeight,
	}
end

return Collision
