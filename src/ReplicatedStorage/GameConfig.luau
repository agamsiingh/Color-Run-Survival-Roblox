--!strict
--------------------------------------------------------------------------------
-- GameConfig (ModuleScript)
-- ReplicatedStorage/GameConfig
--
-- Shared constants for Color Run Survival.
-- Both server and client require this module.
--------------------------------------------------------------------------------

export type ColorEntry = {
	Name: string,
	Color: Color3,
	-- A lighter variant used for UI text contrast
	TextColor: Color3,
}

local GameConfig = {}

--------------------------------------------------------------------------------
-- Color palette — 8 distinct, high-contrast colors
--------------------------------------------------------------------------------
GameConfig.COLORS: { ColorEntry } = {
	{
		Name = "Red",
		Color = Color3.fromRGB(231, 76, 60),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Blue",
		Color = Color3.fromRGB(52, 152, 219),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Green",
		Color = Color3.fromRGB(46, 204, 113),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Yellow",
		Color = Color3.fromRGB(241, 196, 15),
		TextColor = Color3.fromRGB(40, 40, 40),
	},
	{
		Name = "Purple",
		Color = Color3.fromRGB(155, 89, 182),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Orange",
		Color = Color3.fromRGB(243, 156, 18),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Pink",
		Color = Color3.fromRGB(232, 67, 147),
		TextColor = Color3.fromRGB(255, 255, 255),
	},
	{
		Name = "Cyan",
		Color = Color3.fromRGB(0, 206, 209),
		TextColor = Color3.fromRGB(40, 40, 40),
	},
}

--------------------------------------------------------------------------------
-- Timing (seconds)
--------------------------------------------------------------------------------
GameConfig.ROUND_TIME        = 5    -- seconds to reach the safe color
GameConfig.INTERMISSION_TIME = 8    -- seconds between games
GameConfig.POST_ROUND_PAUSE  = 2.5  -- pause after tiles collapse
GameConfig.CELEBRATION_TIME  = 5    -- winner celebration duration

--------------------------------------------------------------------------------
-- Arena dimensions
--------------------------------------------------------------------------------
GameConfig.TILE_SIZE     = 8       -- studs (square tile width/depth)
GameConfig.TILE_HEIGHT   = 1       -- studs
GameConfig.TILE_GAP      = 0.4     -- gap between tiles
GameConfig.ARENA_COLUMNS = 10      -- tiles across X
GameConfig.ARENA_ROWS    = 10      -- tiles across Z

--------------------------------------------------------------------------------
-- Gameplay
--------------------------------------------------------------------------------
GameConfig.MIN_PLAYERS     = 2     -- minimum to start a game
GameConfig.COINS_PER_WIN   = 50
GameConfig.COINS_PER_ROUND = 5     -- survival bonus each round
GameConfig.ARENA_CENTER    = Vector3.new(0, 5, 0) -- world position of arena center

--------------------------------------------------------------------------------
-- Anti-exploit
--------------------------------------------------------------------------------
GameConfig.MAX_SPEED_STUDS_PER_SEC = 60 -- flag if exceeded

return GameConfig
