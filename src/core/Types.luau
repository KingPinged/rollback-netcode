--!strict
-- Core type definitions for the rollback netcode system.
-- GameState and input types are generic — you define what they contain.

export type InputBits = number -- u16 bitfield representing player input

export type GameState = {
	frame: number,
	[string]: any, -- your game-specific state fields
}

-- Interface that users implement for their game simulation
export type SimulationAdapter = {
	-- Create the initial game state
	createInitialState: () -> GameState,
	-- Deep copy a game state (must be a true clone, no shared references)
	copyState: (state: GameState) -> GameState,
	-- Advance the simulation by one frame. MUST be deterministic.
	-- Same inputs + same state = same output, always.
	simulate: (state: GameState, p1Input: InputBits, p2Input: InputBits) -> GameState,
	-- Optional: compute a checksum for desync detection
	checksum: ((state: GameState) -> number)?,
}

export type RollbackConfig = {
	tickRate: number,         -- simulation Hz (default 60)
	inputDelay: number,       -- frames of input delay (default 3)
	maxRollbackFrames: number, -- max rollback depth (default 8)
	stateBufferSize: number,  -- frames of history to keep (default 120)
	inputBufferSize: number,  -- input history size (default 120)
}

export type RollbackStats = {
	rollbackCount: number,
	maxRollbackDepth: number,
	totalResimFrames: number,
	predictionAccuracy: number,
}

return nil
