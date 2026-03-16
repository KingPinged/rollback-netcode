--!strict
-- Default rollback configuration. Override by passing a partial config table.

local Config = {}

Config.DEFAULTS = {
	tickRate = 60,
	inputDelay = 3,
	maxRollbackFrames = 8,
	stateBufferSize = 120,
	inputBufferSize = 120,
}

function Config.merge(overrides: { [string]: any }?): any
	local config = {}
	for k, v in Config.DEFAULTS do
		config[k] = v
	end
	if overrides then
		for k, v in overrides do
			config[k] = v
		end
	end
	config.tickInterval = 1 / config.tickRate
	return config
end

return Config
