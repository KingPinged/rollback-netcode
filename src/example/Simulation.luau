--!strict
-- src/shared/rollback/Simulation.luau
-- Pure deterministic game simulation. No Roblox API dependencies.
-- simulate(state, p1Input, p2Input) -> newState

local Config = require(script.Parent.Config)
local Collision = require(script.Parent.Collision)
local InputEncoder = require(script.Parent.InputEncoder)
local FLAGS = InputEncoder.FLAGS

local Simulation = {}

local DT = Config.TICK_INTERVAL -- seconds per frame

type PlayerState = {
	x: number,
	y: number,
	velX: number,
	velY: number,
	facingRight: boolean,
	health: number,
	maxHealth: number,
	state: string,
	stateFrame: number,
	grounded: boolean,
	hitstunFrames: number,
	blockstunFrames: number,
	comboCount: number,
}

type GameState = {
	frame: number,
	player1: PlayerState,
	player2: PlayerState,
	stageWidth: number,
	stageFloorY: number,
	roundTimer: number,
	hitEvents: { { attacker: number, defender: number, damage: number, frame: number } },
}

local function createDefaultPlayerState(x: number, facingRight: boolean): PlayerState
	return {
		x = x,
		y = Config.STAGE_FLOOR_Y,
		velX = 0,
		velY = 0,
		facingRight = facingRight,
		health = Config.STARTING_HEALTH,
		maxHealth = Config.STARTING_HEALTH,
		state = "idle",
		stateFrame = 0,
		grounded = true,
		hitstunFrames = 0,
		blockstunFrames = 0,
		comboCount = 0,
	}
end

function Simulation.createInitialState(): GameState
	return {
		frame = 0,
		player1 = createDefaultPlayerState(-5, true),
		player2 = createDefaultPlayerState(5, false),
		stageWidth = Config.STAGE_WIDTH,
		stageFloorY = Config.STAGE_FLOOR_Y,
		roundTimer = Config.ROUND_DURATION_SECONDS * Config.TICK_RATE,
		hitEvents = {},
	}
end

local function deepCopyPlayer(p: PlayerState): PlayerState
	return {
		x = p.x,
		y = p.y,
		velX = p.velX,
		velY = p.velY,
		facingRight = p.facingRight,
		health = p.health,
		maxHealth = p.maxHealth,
		state = p.state,
		stateFrame = p.stateFrame,
		grounded = p.grounded,
		hitstunFrames = p.hitstunFrames,
		blockstunFrames = p.blockstunFrames,
		comboCount = p.comboCount,
	}
end

function Simulation.copyState(s: GameState): GameState
	return {
		frame = s.frame,
		player1 = deepCopyPlayer(s.player1),
		player2 = deepCopyPlayer(s.player2),
		stageWidth = s.stageWidth,
		stageFloorY = s.stageFloorY,
		roundTimer = s.roundTimer,
		hitEvents = {},
	}
end

-- Compute a simple checksum for desync detection
function Simulation.checksum(s: GameState): number
	local p1 = s.player1
	local p2 = s.player2
	local h = s.frame * 31
	h = h + math.floor(p1.x * 100) * 37
	h = h + math.floor(p1.y * 100) * 41
	h = h + p1.health * 43
	h = h + math.floor(p2.x * 100) * 47
	h = h + math.floor(p2.y * 100) * 53
	h = h + p2.health * 59
	return h % 0xFFFFFF -- 24-bit checksum
end

-- Attack frame data: { startup, active, recovery, damage }
local ATTACK_DATA: { [string]: { number } } = {
	punch = { Config.PUNCH_STARTUP, Config.PUNCH_ACTIVE, Config.PUNCH_RECOVERY, Config.PUNCH_DAMAGE },
	kick = { Config.KICK_STARTUP, Config.KICK_ACTIVE, Config.KICK_RECOVERY, Config.KICK_DAMAGE },
	special = { 8, 5, 10, Config.SPECIAL_DAMAGE },
}

local function isAttackState(state: string): boolean
	return ATTACK_DATA[state] ~= nil
end

local function updatePlayer(player: PlayerState, input: number, opponent: PlayerState): ()
	local has = InputEncoder.hasFlag

	-- Decrement stun timers
	if player.hitstunFrames > 0 then
		player.hitstunFrames -= 1
		player.stateFrame += 1
		if player.hitstunFrames == 0 then
			player.state = "idle"
			player.stateFrame = 0
			player.comboCount = 0
		end
		return
	end

	if player.blockstunFrames > 0 then
		player.blockstunFrames -= 1
		player.stateFrame += 1
		if player.blockstunFrames == 0 then
			player.state = "idle"
			player.stateFrame = 0
		end
		return
	end

	-- Handle attack states (can't cancel)
	if isAttackState(player.state) then
		player.stateFrame += 1
		local data = ATTACK_DATA[player.state]
		local totalFrames = data[1] + data[2] + data[3]
		if player.stateFrame >= totalFrames then
			player.state = "idle"
			player.stateFrame = 0
		end
		return
	end

	-- Face opponent
	player.facingRight = player.x < opponent.x

	-- Blocking
	if has(input, FLAGS.BLOCK) and player.grounded then
		player.state = "block"
		player.stateFrame = 0
		player.velX = 0
		return
	end

	-- Start attacks (grounded only)
	if player.grounded then
		if has(input, FLAGS.PUNCH) then
			player.state = "punch"
			player.stateFrame = 0
			player.velX = 0
			return
		elseif has(input, FLAGS.KICK) then
			player.state = "kick"
			player.stateFrame = 0
			player.velX = 0
			return
		elseif has(input, FLAGS.SPECIAL) then
			player.state = "special"
			player.stateFrame = 0
			player.velX = 0
			return
		end
	end

	-- Jump
	if has(input, FLAGS.JUMP) and player.grounded then
		player.velY = Config.JUMP_VELOCITY
		player.grounded = false
		player.state = "jump"
		player.stateFrame = 0
	end

	-- Horizontal movement
	local moveX = 0
	if has(input, FLAGS.LEFT) then moveX -= 1 end
	if has(input, FLAGS.RIGHT) then moveX += 1 end

	local speed = Config.WALK_SPEED
	if has(input, FLAGS.DASH) then speed *= 1.8 end

	player.velX = moveX * speed

	if player.grounded and moveX ~= 0 then
		player.state = "walk"
	elseif player.grounded and moveX == 0 and player.state ~= "jump" then
		player.state = "idle"
	end

	player.stateFrame += 1
end

local function applyPhysics(player: PlayerState, floorY: number): ()
	player.x += player.velX * DT
	player.y += player.velY * DT

	if not player.grounded then
		player.velY -= Config.GRAVITY * DT
	end

	if player.y <= floorY then
		player.y = floorY
		player.velY = 0
		if not player.grounded then
			player.grounded = true
			if player.state == "jump" then
				player.state = "idle"
				player.stateFrame = 0
			end
		end
	end
end

local function checkHit(
	attacker: PlayerState,
	defender: PlayerState,
	defenderInput: number,
	hitEvents: { { attacker: number, defender: number, damage: number, frame: number } },
	attackerIdx: number,
	gameFrame: number
): ()
	if not isAttackState(attacker.state) then
		return
	end

	local data = ATTACK_DATA[attacker.state]
	local startup = data[1]
	local damage = data[4]

	-- Only check on the first active frame to prevent multi-hit
	if attacker.stateFrame ~= startup + 1 then
		return
	end

	local hitbox = Collision.getAttackHitbox(attacker.x, attacker.y, attacker.facingRight, 3, 3)
	local defenderBox: Collision.AABB = {
		x = defender.x,
		y = defender.y,
		halfW = Config.PLAYER_WIDTH,
		height = Config.PLAYER_HEIGHT,
	}

	if not Collision.overlaps(hitbox, defenderBox) then
		return
	end

	local isBlocking = InputEncoder.hasFlag(defenderInput, FLAGS.BLOCK) and defender.grounded
	local defenderIdx = if attackerIdx == 1 then 2 else 1

	if isBlocking then
		local chipDamage = math.floor(damage * Config.BLOCK_DAMAGE_MULTIPLIER)
		defender.health = math.max(0, defender.health - chipDamage)
		defender.blockstunFrames = Config.BLOCKSTUN_FRAMES
		defender.state = "block"
		defender.stateFrame = 0
		table.insert(hitEvents, { attacker = attackerIdx, defender = defenderIdx, damage = chipDamage, frame = gameFrame })
	else
		defender.health = math.max(0, defender.health - damage)
		defender.hitstunFrames = Config.HITSTUN_FRAMES
		defender.state = "hitstun"
		defender.stateFrame = 0
		defender.comboCount += 1
		local knockDir = if attacker.facingRight then 1 else -1
		defender.velX = knockDir * 8
		defender.velY = 3
		defender.grounded = false
		table.insert(hitEvents, { attacker = attackerIdx, defender = defenderIdx, damage = damage, frame = gameFrame })
	end
end

function Simulation.simulate(state: GameState, p1Input: number, p2Input: number): GameState
	local next = Simulation.copyState(state)
	next.frame += 1
	next.roundTimer = math.max(0, next.roundTimer - 1)

	-- Update players
	updatePlayer(next.player1, p1Input, next.player2)
	updatePlayer(next.player2, p2Input, next.player1)

	-- Apply physics
	applyPhysics(next.player1, next.stageFloorY)
	applyPhysics(next.player2, next.stageFloorY)

	-- Check hits (after movement)
	checkHit(next.player1, next.player2, p2Input, next.hitEvents, 1, next.frame)
	checkHit(next.player2, next.player1, p1Input, next.hitEvents, 2, next.frame)

	-- Player-to-player push-out
	local box1: Collision.AABB = { x = next.player1.x, y = next.player1.y, halfW = Config.PLAYER_WIDTH, height = Config.PLAYER_HEIGHT }
	local box2: Collision.AABB = { x = next.player2.x, y = next.player2.y, halfW = Config.PLAYER_WIDTH, height = Config.PLAYER_HEIGHT }
	if Collision.overlaps(box1, box2) then
		next.player1.x, next.player2.x = Collision.pushApart(box1, box2)
	end

	-- Stage bounds
	next.player1.x = Collision.clampToStage(next.player1.x, Config.PLAYER_WIDTH, next.stageWidth)
	next.player2.x = Collision.clampToStage(next.player2.x, Config.PLAYER_WIDTH, next.stageWidth)

	return next
end

return Simulation
