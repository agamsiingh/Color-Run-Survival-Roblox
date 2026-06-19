--!strict
--------------------------------------------------------------------------------
-- DataManager (Script — ServerScriptService)
--
-- Handles player data persistence via DataStoreService.
-- Creates leaderstats folders for the in-game leaderboard.
--------------------------------------------------------------------------------

local Players          = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService       = game:GetService("RunService")

local playerDataStore = DataStoreService:GetDataStore("ColorRunSurvival_PlayerData_v1")

--------------------------------------------------------------------------------
-- Types
--------------------------------------------------------------------------------

export type PlayerData = {
	Coins: number,
	Wins: number,
}

--------------------------------------------------------------------------------
-- Internal state
--------------------------------------------------------------------------------

-- In-memory cache: Player → data
local dataCache: { [Player]: PlayerData } = {}

-- Track whether data has been modified and needs saving
local dirtyFlags: { [Player]: boolean } = {}

local DEFAULT_DATA: PlayerData = {
	Coins = 0,
	Wins = 0,
}

--------------------------------------------------------------------------------
-- Data loading & saving
--------------------------------------------------------------------------------

local function loadPlayerData(player: Player): PlayerData
	local success, result = pcall(function()
		return playerDataStore:GetAsync("Player_" .. tostring(player.UserId))
	end)

	if success and result then
		-- Merge with defaults in case new fields are added later
		local data: PlayerData = {
			Coins = result.Coins or DEFAULT_DATA.Coins,
			Wins = result.Wins or DEFAULT_DATA.Wins,
		}
		return data
	else
		if not success then
			warn("[DataManager] Failed to load data for", player.Name, ":", result)
		end
		-- Return a copy of defaults
		return table.clone(DEFAULT_DATA)
	end
end

local function savePlayerData(player: Player)
	local data = dataCache[player]
	if not data then return end

	local success, err = pcall(function()
		playerDataStore:SetAsync("Player_" .. tostring(player.UserId), data)
	end)

	if success then
		dirtyFlags[player] = false
	else
		warn("[DataManager] Failed to save data for", player.Name, ":", err)
	end
end

--------------------------------------------------------------------------------
-- Leaderstats setup
--------------------------------------------------------------------------------

local function setupLeaderstats(player: Player, data: PlayerData)
	-- Remove existing if any (e.g. on rejoin edge case)
	local existing = player:FindFirstChild("leaderstats")
	if existing then existing:Destroy() end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = data.Wins
	wins.Parent = leaderstats
end

local function updateLeaderstats(player: Player, data: PlayerData)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return end

	local coins = leaderstats:FindFirstChild("Coins") :: IntValue?
	if coins then coins.Value = data.Coins end

	local wins = leaderstats:FindFirstChild("Wins") :: IntValue?
	if wins then wins.Value = data.Wins end
end

--------------------------------------------------------------------------------
-- Player connections
--------------------------------------------------------------------------------

Players.PlayerAdded:Connect(function(player: Player)
	local data = loadPlayerData(player)
	dataCache[player] = data
	dirtyFlags[player] = false
	setupLeaderstats(player, data)
	print("[DataManager] Loaded data for", player.Name, "— Coins:", data.Coins, "Wins:", data.Wins)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	if dataCache[player] then
		savePlayerData(player)
		dataCache[player] = nil
		dirtyFlags[player] = nil
	end
end)

--------------------------------------------------------------------------------
-- Auto-save every 60 seconds
--------------------------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(60)
		for player, isDirty in dirtyFlags do
			if isDirty and dataCache[player] then
				task.spawn(savePlayerData, player)
			end
		end
	end
end)

--------------------------------------------------------------------------------
-- Safe shutdown — save all players on server close
--------------------------------------------------------------------------------

game:BindToClose(function()
	-- In Studio, BindToClose has a very short window, so we save in parallel
	local threads: { thread } = {}
	for player, data in dataCache do
		if data then
			local t = task.spawn(savePlayerData, player)
			if t then
				table.insert(threads, t)
			end
		end
	end
	-- Small wait to let saves complete
	task.wait(2)
end)

--------------------------------------------------------------------------------
-- Public API (accessed via require from other server scripts)
-- Since this is a Script (not ModuleScript), we expose via a BindableFunction
-- or a shared module. Here we use _G for simplicity within server context.
-- In production, make this a ModuleScript in ServerStorage instead.
--------------------------------------------------------------------------------

-- We use a shared table pattern via a ModuleScript-like approach.
-- Other server scripts will access data through the RemoteFunction.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Ensure RemoteFunctions folder exists
local remoteFunctionsFolder = ReplicatedStorage:FindFirstChild("RemoteFunctions")
if not remoteFunctionsFolder then
	remoteFunctionsFolder = Instance.new("Folder")
	remoteFunctionsFolder.Name = "RemoteFunctions"
	remoteFunctionsFolder.Parent = ReplicatedStorage
end

local getPlayerDataRemote = Instance.new("RemoteFunction")
getPlayerDataRemote.Name = "GetPlayerData"
getPlayerDataRemote.Parent = remoteFunctionsFolder

getPlayerDataRemote.OnServerInvoke = function(player: Player)
	local data = dataCache[player]
	if data then
		return { Coins = data.Coins, Wins = data.Wins }
	end
	return { Coins = 0, Wins = 0 }
end

--------------------------------------------------------------------------------
-- Shared data access for other server scripts via BindableFunction
--------------------------------------------------------------------------------

local addCoinsBindable = Instance.new("BindableFunction")
addCoinsBindable.Name = "AddCoins"
addCoinsBindable.Parent = script

addCoinsBindable.OnInvoke = function(player: Player, amount: number)
	local data = dataCache[player]
	if data then
		data.Coins += amount
		dirtyFlags[player] = true
		updateLeaderstats(player, data)
	end
end

local addWinBindable = Instance.new("BindableFunction")
addWinBindable.Name = "AddWin"
addWinBindable.Parent = script

addWinBindable.OnInvoke = function(player: Player)
	local data = dataCache[player]
	if data then
		data.Wins += 1
		data.Coins += (require(game:GetService("ReplicatedStorage"):WaitForChild("GameConfig")) :: any).COINS_PER_WIN
		dirtyFlags[player] = true
		updateLeaderstats(player, data)
	end
end

local getDataBindable = Instance.new("BindableFunction")
getDataBindable.Name = "GetData"
getDataBindable.Parent = script

getDataBindable.OnInvoke = function(player: Player): PlayerData?
	return dataCache[player]
end

print("[DataManager] Initialized successfully.")
