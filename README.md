# rollback-netcode

Rollback netcode for Roblox. GGPO-style input prediction and resimulation that works with any game type — fighting games, platformers, sports, whatever needs low-latency multiplayer.

You supply a deterministic `simulate(state, p1Input, p2Input)` function. The library handles everything else: input buffering, prediction, snapshot management, rollback detection, and resimulation.

## How it works

```
Client A presses punch on frame 10
  → Input sent to server via UnreliableRemoteEvent (6 bytes)
  → Server relays to Client B
  → Client B was already on frame 12, simulated frames 10-12 with a PREDICTED input
  → Real input arrives, doesn't match prediction
  → Client B loads saved state from frame 9
  → Resimulates frames 10, 11, 12 with the REAL input
  → Player sees no lag, game state is corrected
```

Both players experience zero input delay. Rollbacks are invisible — the game just snaps to the correct state.

## Install

**Wally:**
```toml
[dependencies]
RollbackNetcode = "kingpinged/rollback-netcode@1.0.0"
```

**Manual:** Drop the `src/core` and `src/network` folders into `ReplicatedStorage`.

## Usage

### 1. Write your simulation adapter

The only thing you need to implement. Must be **deterministic** — same inputs + same state = same output.

```lua
local MyGame = {}

function MyGame.createInitialState()
    return {
        frame = 0,
        p1 = { x = -5, y = 0, hp = 100 },
        p2 = { x = 5, y = 0, hp = 100 },
    }
end

function MyGame.copyState(s)
    return {
        frame = s.frame,
        p1 = { x = s.p1.x, y = s.p1.y, hp = s.p1.hp },
        p2 = { x = s.p2.x, y = s.p2.y, hp = s.p2.hp },
    }
end

function MyGame.simulate(state, p1Input, p2Input)
    local next = MyGame.copyState(state)
    next.frame += 1
    -- Move players based on input bits
    local InputEncoder = require(path.to.InputEncoder)
    if InputEncoder.hasFlag(p1Input, 0x0004) then next.p1.x -= 0.2 end -- LEFT
    if InputEncoder.hasFlag(p1Input, 0x0008) then next.p1.x += 0.2 end -- RIGHT
    if InputEncoder.hasFlag(p2Input, 0x0004) then next.p2.x -= 0.2 end
    if InputEncoder.hasFlag(p2Input, 0x0008) then next.p2.x += 0.2 end
    return next
end

return MyGame
```

### 2. Server — relay inputs between players

```lua
-- ServerScriptService
local MatchServer = require(ReplicatedStorage.RobloxRollback.network.MatchServer)

-- When two players are matched:
local match = MatchServer.new(player1, player2)
match:start()

-- When match ends:
match:stop()
```

### 3. Client — run the game loop

```lua
-- LocalScript
local RollbackController = require(ReplicatedStorage.RobloxRollback.core.RollbackController)
local NetworkClient = require(ReplicatedStorage.RobloxRollback.network.NetworkClient)
local MyGame = require(path.to.MyGame) -- your simulation adapter

local controller
local network

network = NetworkClient.new(
    function(data) -- onMatchStart
        controller = RollbackController.new(MyGame, data.playerIndex)
    end,
    function() -- onMatchEnd
        controller:destroy()
    end,
    function(frame, bits) -- onRemoteInput
        controller:addRemoteInput(frame, bits)
    end
)

RunService.Heartbeat:Connect(function(dt)
    if not controller then return end

    accumulator += dt
    while accumulator >= 1/60 do
        accumulator -= 1/60

        local inputBits = readInput() -- your input reading logic
        local targetFrame = controller:getCurrentState().frame + 1 + 3 -- 3 frame delay

        controller:addLocalInput(targetFrame, inputBits)
        network:sendInput(targetFrame, inputBits)
        controller:advance()
    end

    local state = controller:getCurrentState()
    updateVisuals(state) -- your rendering logic
end)
```

## Input encoding

Inputs are a `u16` bitfield. Define your own flags:

```lua
local LEFT    = 0x0004
local RIGHT   = 0x0008
local JUMP    = 0x0100
local ATTACK  = 0x0010
```

Use `InputEncoder.hasFlag(bits, flag)` to check. Each network packet is 6 bytes (4-byte frame + 2-byte input). Packets include the last 3 frames for redundancy against packet loss.

## Config

Pass overrides to `RollbackController.new`:

```lua
local controller = RollbackController.new(MyGame, playerIndex, {
    tickRate = 60,           -- simulation Hz
    inputDelay = 3,          -- frames of delay (higher = fewer rollbacks)
    maxRollbackFrames = 8,   -- max rollback depth
    stateBufferSize = 120,   -- frames of state history (2 sec at 60hz)
})
```

## Stats

```lua
local stats = controller:getStats()
-- stats.rollbackCount      -- total rollbacks this session
-- stats.maxRollbackDepth   -- deepest rollback (frames)
-- stats.totalResimFrames   -- total frames resimulated
-- stats.predictionAccuracy -- 0-1, how often predictions were correct
```

## Architecture

```
src/
  core/           -- the rollback engine (game-agnostic)
    RollbackController.luau   -- orchestrates prediction + rollback + resim
    StateManager.luau         -- ring buffer of state snapshots
    InputBuffer.luau          -- per-player input history with prediction
    InputEncoder.luau         -- buffer-based binary serialization
    Config.luau               -- default config with merge
    Types.luau                -- type definitions
  network/        -- Roblox networking layer
    MatchServer.luau          -- server-side input relay
    NetworkClient.luau        -- client-side send/receive
  example/        -- working fighting game demo
    Simulation.luau           -- deterministic fighting game simulation
    Collision.luau            -- AABB collision
    client/                   -- client entry + renderer + input reader
    server/                   -- server entry + matchmaking
```

## Rules for deterministic simulation

Your `simulate` function must follow these rules or clients will desync:

1. **No random numbers.** Use a seeded PRNG in your state if you need randomness.
2. **No Roblox API calls** in simulate. No `workspace`, no `Instance`, no services. Pure math on tables.
3. **No floating point order dependence.** Process players in a fixed order (p1 then p2).
4. **Deep copy everything.** `copyState` must return a completely independent clone.
5. **Fixed timestep.** The controller handles this — your simulate always advances exactly one tick.

## License

MIT
