--!strict
--------------------------------------------------------------------------------
-- GameManager (Script — ServerScriptService)
--
-- Core game loop for Color Run Survival.
-- Handles: lobby/intermission, round cycling, player elimination,
--          winner detection, and anti-exploit server-side validation.
--------------------------------------------------------------------------------

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService       = game:GetService("RunService")

--------------------------------------------------------------------------------
-- Require shared modules
--------------------------------------------------------------------------------

local GameConfig   = require(ReplicatedStorage:WaitForChild("GameConfig"))
local ArenaBuilder = require(ReplicatedStorage:WaitForChild("ArenaBuilder"))

--------------------------------------------------------------------------------
-- Create RemoteEvents
--------------------------------------------------------------------------------

local remoteEventsFolder = Instance.new("Folder")
remoteEventsFolder.Name = "RemoteEvents"
remoteEventsFolder.Parent = ReplicatedStorage

local function makeRemoteEvent(name: string): RemoteEvent
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = remoteEventsFolder
	return re
end

local RoundStarted      = makeRemoteEvent("RoundStarted")
local RoundEnded        = makeRemoteEvent("RoundEnded")
local GameOver          = makeRemoteEvent("GameOver")
local TimerUpdate       = makeRemoteEvent("TimerUpdate")
local PlayerEliminated  = makeRemoteEvent("PlayerEliminated")
local GameStatusUpdate  = makeRemoteEvent("GameStatusUpdate")

--------------------------------------------------------------------------------
-- Data Manager access via BindableFunctions
--------------------------------------------------------------------------------

local function getDataManager()
	return ServerScriptService:WaitForChild("DataManager")
end

local function addCoins(player: Player, amount: number)
	local dm = getDataManager()
	local bindable = dm:FindFirstChild("AddCoins") :: BindableFunction?
	if bindable then
		pcall(function()
			bindable:Invoke(player, amount)
		end)
	end
end

local function addWin(player: Player)
	local dm = getDataManager()
	local bindable = dm:FindFirstChild("AddWin") :: BindableFunction?
	if bindable then
		pcall(function()
			bindable:Invoke(player)
		end)
	end
end

--------------------------------------------------------------------------------
-- Sound helper
-- Plays a sound by name under SoundService. Wrapped in pcall for resilience.
--------------------------------------------------------------------------------

local SoundService = game:GetService("SoundService")

-- Create sounds programmatically (these use Roblox audio library IDs)
local function createSound(name: string, soundId: string, volume: number, looped: boolean): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Looped = looped
	sound.Parent = SoundService
	return sound
end

-- Sound assets (using commonly available Roblox audio library sounds)
local Sounds = {
	Countdown   = createSound("Countdown",   "rbxassetid://6042053626", 0.5, false),
	RoundStart  = createSound("RoundStart",  "rbxassetid://5765933765", 0.6, false),
	Elimination = createSound("Elimination", "rbxassetid://5743833930", 0.7, false),
	Victory     = createSound("Victory",     "rbxassetid://5765032795", 0.8, false),
	BGMusic     = createSound("BGMusic",     "rbxassetid://5765715282", 0.3, true),
}

-- Start background music
pcall(function()
	Sounds.BGMusic:Play()
end)

local function playSound(soundName: string)
	local sound = Sounds[soundName]
	if sound then
		pcall(function()
			sound:Play()
		end)
	end
end

--------------------------------------------------------------------------------
-- Lobby / Spawn setup
--------------------------------------------------------------------------------

-- Create lobby spawn
local function ensureLobbySpawn(): SpawnLocation
	local arena = workspace:FindFirstChild("Arena")
	if not arena then
		arena = Instance.new("Folder")
		arena.Name = "Arena"
		arena.Parent = workspace
	end

	local lobby = arena:FindFirstChild("LobbySpawn") :: SpawnLocation?
	if not lobby then
		lobby = Instance.new("SpawnLocation")
		lobby.Name = "LobbySpawn"
		lobby.Size = Vector3.new(20, 1, 20)
		lobby.Position = Vector3.new(0, 0.5, -60)
		lobby.Anchored = true
		lobby.Material = Enum.Material.SmoothPlastic
		lobby.Color = Color3.fromRGB(80, 80, 80)
		lobby.TopSurface = Enum.SurfaceType.Smooth
		lobby.BottomSurface = Enum.SurfaceType.Smooth
		lobby.Parent = arena
	end

	-- Add a decorative border
	local border = arena:FindFirstChild("LobbyBorder")
	if not border then
		border = Instance.new("Part")
		border.Name = "LobbyBorder"
		border.Size = Vector3.new(22, 0.2, 22)
		border.Position = Vector3.new(0, 0.1, -60)
		border.Anchored = true
		border.Material = Enum.Material.Neon
		border.Color = Color3.fromRGB(0, 170, 255)
		border.CanCollide = false
		border.Parent = arena
	end

	return lobby :: SpawnLocation
end

-- Create a kill-plane below the arena to respawn fallen players
local function ensureKillPlane()
	local arena = workspace:FindFirstChild("Arena")
	if not arena then return end

	local killPlane = arena:FindFirstChild("KillPlane")
	if not killPlane then
		killPlane = Instance.new("Part")
		killPlane.Name = "KillPlane"
		killPlane.Size = Vector3.new(500, 1, 500)
		killPlane.Position = Vector3.new(0, -20, 0)
		killPlane.Anchored = true
		killPlane.Transparency = 1
		killPlane.CanCollide = false
		killPlane.Parent = arena

		local killPart = killPlane :: Part
		killPart.Touched:Connect(function(hit)
			local character = hit.Parent
			if character then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					-- Teleport to lobby
					local lobbySpawn = ensureLobbySpawn()
					local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp then
						hrp.CFrame = lobbySpawn.CFrame + Vector3.new(0, 5, 0)
					end
				end
			end
		end)
	end
end

ensureLobbySpawn()
ensureKillPlane()

--------------------------------------------------------------------------------
-- Player management
--------------------------------------------------------------------------------

local alivePlayers: { Player } = {}
local gameInProgress = false

local function teleportPlayerToArena(player: Player)
	local character = player.Character
	if not character then return end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end

	local center = GameConfig.ARENA_CENTER
	local tileSize = GameConfig.TILE_SIZE
	local cols = GameConfig.ARENA_COLUMNS

	-- Spread players across the arena
	local totalWidth = cols * tileSize
	local randomX = center.X + math.random(-math.floor(totalWidth / 3), math.floor(totalWidth / 3))
	local randomZ = center.Z + math.random(-math.floor(totalWidth / 3), math.floor(totalWidth / 3))

	hrp.CFrame = CFrame.new(randomX, center.Y + 5, randomZ)
end

local function teleportPlayerToLobby(player: Player)
	local character = player.Character
	if not character then return end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end

	local lobby = ensureLobbySpawn()
	hrp.CFrame = lobby.CFrame + Vector3.new(math.random(-5, 5), 5, math.random(-5, 5))
end

local function isPlayerAlive(player: Player): boolean
	local character = player.Character
	if not character then return false end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return false end

	return true
end

local function removeFromAlive(player: Player)
	for i, p in alivePlayers do
		if p == player then
			table.remove(alivePlayers, i)
			break
		end
	end
end

--------------------------------------------------------------------------------
-- Anti-exploit: Server-side tile color check via raycast
--------------------------------------------------------------------------------

local function getPlayerTileColor(player: Player): string?
	local character = player.Character
	if not character then return nil end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return nil end

	-- Raycast downward from player's feet
	local rayOrigin = hrp.Position
	local rayDirection = Vector3.new(0, -10, 0)

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Include

	-- Only check tiles in the arena
	local tilesFolder = ArenaBuilder.GetTilesFolder()
	if not tilesFolder then return nil end

	raycastParams.FilterDescendantsInstances = { tilesFolder }

	local result = workspace:Raycast(rayOrigin, rayDirection, raycastParams)

	if result and result.Instance then
		local tileColor = result.Instance:GetAttribute("TileColor")
		if tileColor and typeof(tileColor) == "string" then
			return tileColor
		end
	end

	return nil
end

--------------------------------------------------------------------------------
-- Handle player disconnection during game
--------------------------------------------------------------------------------

Players.PlayerRemoving:Connect(function(player: Player)
	if gameInProgress then
		removeFromAlive(player)
	end
end)

-- Handle character death during game
Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			if gameInProgress then
				removeFromAlive(player)
			end
		end)
	end)
end)

--------------------------------------------------------------------------------
-- Main game loop
--------------------------------------------------------------------------------

local function getActivePlayers(): { Player }
	local active: { Player } = {}
	for _, player in Players:GetPlayers() do
		if isPlayerAlive(player) then
			table.insert(active, player)
		end
	end
	return active
end

local function runIntermission()
	ArenaBuilder.ClearArena()

	-- Teleport everyone to lobby
	for _, player in Players:GetPlayers() do
		teleportPlayerToLobby(player)
	end

	-- Wait for minimum players
	while #Players:GetPlayers() < GameConfig.MIN_PLAYERS do
		GameStatusUpdate:FireAllClients("Waiting", "Waiting for players... (" .. #Players:GetPlayers() .. "/" .. GameConfig.MIN_PLAYERS .. ")")
		task.wait(1)
	end

	-- Countdown intermission
	for i = GameConfig.INTERMISSION_TIME, 1, -1 do
		GameStatusUpdate:FireAllClients("Intermission", "Game starting in " .. i .. "s...")
		task.wait(1)

		-- Re-check player count
		if #Players:GetPlayers() < GameConfig.MIN_PLAYERS then
			return false -- Not enough players, restart intermission
		end
	end

	return true
end

local function runGame()
	gameInProgress = true

	-- Build the arena
	local colorMap = ArenaBuilder.BuildArena()

	-- Populate alive players list
	alivePlayers = {}
	for _, player in Players:GetPlayers() do
		if isPlayerAlive(player) then
			table.insert(alivePlayers, player)
			teleportPlayerToArena(player)
		end
	end

	-- Brief delay for players to load
	GameStatusUpdate:FireAllClients("Starting", "Get ready!")
	task.wait(2)

	local roundNumber = 0

	-- Round loop
	while #alivePlayers > 1 do
		roundNumber += 1

		-- Rebuild arena each round
		colorMap = ArenaBuilder.BuildArena()
		task.wait(0.5) -- Let tiles load

		-- Pick a random safe color
		local colorNames: { string } = {}
		for name, _ in colorMap do
			table.insert(colorNames, name)
		end

		if #colorNames == 0 then break end

		local safeColorName = colorNames[math.random(1, #colorNames)]

		-- Find the full color entry for UI
		local safeColorEntry: GameConfig.ColorEntry? = nil
		for _, entry in GameConfig.COLORS do
			if entry.Name == safeColorName then
				safeColorEntry = entry
				break
			end
		end

		if not safeColorEntry then break end

		-- Announce the safe color
		playSound("RoundStart")
		RoundStarted:FireAllClients({
			Round = roundNumber,
			ColorName = safeColorEntry.Name,
			ColorRGB = { safeColorEntry.Color.R, safeColorEntry.Color.G, safeColorEntry.Color.B },
			AliveCount = #alivePlayers,
		})

		-- Countdown
		for t = GameConfig.ROUND_TIME, 1, -1 do
			TimerUpdate:FireAllClients(t)

			if t <= 3 then
				playSound("Countdown")
			end

			task.wait(1)

			-- Clean up players who died/left during countdown
			local stillAlive: { Player } = {}
			for _, player in alivePlayers do
				if player.Parent and isPlayerAlive(player) then
					table.insert(stillAlive, player)
				end
			end
			alivePlayers = stillAlive

			if #alivePlayers <= 1 then break end
		end

		-- Time's up!
		TimerUpdate:FireAllClients(0)

		if #alivePlayers <= 1 then break end

		-- SERVER-SIDE VALIDATION: Check each alive player's tile color
		local survivors: { Player } = {}
		local eliminated: { Player } = {}

		for _, player in alivePlayers do
			if not player.Parent or not isPlayerAlive(player) then
				table.insert(eliminated, player)
				continue
			end

			local tileColor = getPlayerTileColor(player)

			if tileColor == safeColorName then
				table.insert(survivors, player)
				-- Award survival bonus
				addCoins(player, GameConfig.COINS_PER_ROUND)
			else
				table.insert(eliminated, player)
			end
		end

		-- Remove unsafe tiles with effects
		ArenaBuilder.RemoveUnsafeTiles(safeColorName)
		playSound("Elimination")

		-- Process eliminations
		for _, player in eliminated do
			PlayerEliminated:FireClient(player, {
				Reason = "Wrong color!",
				SafeColor = safeColorName,
			})
			-- Also notify everyone else
			PlayerEliminated:FireAllClients({
				PlayerName = player.Name,
				IsLocalElimination = false,
			})

			-- Teleport eliminated player to lobby
			task.delay(1, function()
				if player.Parent then
					teleportPlayerToLobby(player)
				end
			end)
		end

		alivePlayers = survivors

		-- Fire round end
		RoundEnded:FireAllClients({
			Round = roundNumber,
			SurvivorsCount = #alivePlayers,
			EliminatedNames = (function()
				local names: { string } = {}
				for _, p in eliminated do
					table.insert(names, p.Name)
				end
				return names
			end)(),
		})

		-- Pause between rounds
		if #alivePlayers > 1 then
			task.wait(GameConfig.POST_ROUND_PAUSE)
		end
	end

	-- Game over!
	local winner: Player? = alivePlayers[1]

	if winner and winner.Parent then
		-- Award win
		addWin(winner)

		playSound("Victory")
		GameOver:FireAllClients({
			WinnerName = winner.Name,
			WinnerUserId = winner.UserId,
		})

		print("[GameManager] Winner:", winner.Name)
	else
		-- No winner (everyone left/died)
		GameOver:FireAllClients({
			WinnerName = "Nobody",
			WinnerUserId = 0,
		})
	end

	-- Celebration pause
	task.wait(GameConfig.CELEBRATION_TIME)

	-- Clean up
	gameInProgress = false
	alivePlayers = {}
	ArenaBuilder.ClearArena()
end

--------------------------------------------------------------------------------
-- Main loop
--------------------------------------------------------------------------------

print("[GameManager] Color Run Survival initialized. Starting game loop...")

task.wait(3) -- Let everything load

while true do
	local ready = runIntermission()
	if ready then
		runGame()
	end
	task.wait(1) -- Safety delay
end
