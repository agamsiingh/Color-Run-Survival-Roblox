--!strict
--------------------------------------------------------------------------------
-- ArenaBuilder (ModuleScript)
-- ReplicatedStorage/ArenaBuilder
--
-- Generates, destroys, and resets the colored-tile arena.
-- Only the server should call mutating functions.
--------------------------------------------------------------------------------

local TweenService = game:GetService("TweenService")
local GameConfig   = require(script.Parent:WaitForChild("GameConfig"))

local ArenaBuilder = {}

-- Reference to the Tiles folder in Workspace.Arena
local tilesFolder: Folder? = nil

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

--- Ensure the Arena and Tiles folders exist in Workspace
local function ensureFolders(): Folder
	local arena = workspace:FindFirstChild("Arena")
	if not arena then
		arena = Instance.new("Folder")
		arena.Name = "Arena"
		arena.Parent = workspace
	end

	local tiles = arena:FindFirstChild("Tiles")
	if not tiles then
		tiles = Instance.new("Folder")
		tiles.Name = "Tiles"
		tiles.Parent = arena
	end

	tilesFolder = tiles :: Folder
	return tiles :: Folder
end

--- Shuffle an array in-place (Fisher-Yates)
local function shuffle<T>(t: { T })
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
end

--- Build a balanced color assignment list for all tiles
local function buildColorAssignments(): { GameConfig.ColorEntry }
	local totalTiles = GameConfig.ARENA_COLUMNS * GameConfig.ARENA_ROWS
	local colors = GameConfig.COLORS
	local numColors = #colors

	local assignments: { GameConfig.ColorEntry } = {}

	-- Fill evenly
	local tilesPerColor = math.floor(totalTiles / numColors)
	for _, entry in colors do
		for _ = 1, tilesPerColor do
			table.insert(assignments, entry)
		end
	end

	-- Fill remainder randomly
	while #assignments < totalTiles do
		table.insert(assignments, colors[math.random(1, numColors)])
	end

	shuffle(assignments)
	return assignments
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

--- Build a fresh arena of colored tiles.
--- Returns a table mapping color name → list of tile Parts.
function ArenaBuilder.BuildArena(): { [string]: { Part } }
	local folder = ensureFolders()

	-- Clear any existing tiles
	folder:ClearAllChildren()

	local assignments = buildColorAssignments()
	local tileSize = GameConfig.TILE_SIZE
	local tileHeight = GameConfig.TILE_HEIGHT
	local gap = GameConfig.TILE_GAP
	local cols = GameConfig.ARENA_COLUMNS
	local rows = GameConfig.ARENA_ROWS
	local center = GameConfig.ARENA_CENTER

	-- Calculate offsets so arena is centered on ARENA_CENTER
	local totalWidth = cols * tileSize + (cols - 1) * gap
	local totalDepth = rows * tileSize + (rows - 1) * gap
	local startX = center.X - totalWidth / 2 + tileSize / 2
	local startZ = center.Z - totalDepth / 2 + tileSize / 2

	local colorMap: { [string]: { Part } } = {}

	local index = 0
	for row = 0, rows - 1 do
		for col = 0, cols - 1 do
			index += 1
			local entry = assignments[index]

			local tile = Instance.new("Part")
			tile.Name = "Tile_" .. entry.Name .. "_" .. tostring(index)
			tile.Size = Vector3.new(tileSize, tileHeight, tileSize)
			tile.Position = Vector3.new(
				startX + col * (tileSize + gap),
				center.Y,
				startZ + row * (tileSize + gap)
			)
			tile.Anchored = true
			tile.BrickColor = BrickColor.new("Medium stone grey") -- overridden below
			tile.Color = entry.Color
			tile.Material = Enum.Material.SmoothPlastic
			tile.TopSurface = Enum.SurfaceType.Smooth
			tile.BottomSurface = Enum.SurfaceType.Smooth

			-- Tag tile with its color name for easy lookup
			tile:SetAttribute("TileColor", entry.Name)

			-- Subtle top surface label
			local surfaceGui = Instance.new("SurfaceGui")
			surfaceGui.Name = "Label"
			surfaceGui.Face = Enum.NormalId.Top
			surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			surfaceGui.PixelsPerStud = 16
			surfaceGui.Parent = tile

			local label = Instance.new("TextLabel")
			label.Name = "ColorName"
			label.Size = UDim2.new(1, 0, 1, 0)
			label.BackgroundTransparency = 1
			label.Text = entry.Name
			label.TextColor3 = entry.TextColor
			label.TextScaled = true
			label.Font = Enum.Font.GothamBold
			label.TextTransparency = 0.5
			label.Rotation = 0
			label.Parent = surfaceGui

			tile.Parent = folder

			-- Track in color map
			if not colorMap[entry.Name] then
				colorMap[entry.Name] = {}
			end
			table.insert(colorMap[entry.Name], tile)
		end
	end

	return colorMap
end

--- Remove all tiles that are NOT the safe color.
--- Tiles tween downward and fade out before being destroyed.
--- @param safeColorName string — the color name to keep
function ArenaBuilder.RemoveUnsafeTiles(safeColorName: string)
	local folder = tilesFolder
	if not folder then return end

	local tweenInfo = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	for _, tile in folder:GetChildren() do
		if tile:IsA("BasePart") and tile:GetAttribute("TileColor") ~= safeColorName then
			-- Tween tile downward and make transparent
			local targetPos = tile.Position - Vector3.new(0, 15, 0)
			local tween = TweenService:Create(tile, tweenInfo, {
				Position = targetPos,
				Transparency = 1,
			})
			tween:Play()

			-- Turn off collision immediately so players fall
			tile.CanCollide = false

			-- Destroy after tween
			task.delay(0.7, function()
				if tile and tile.Parent then
					tile:Destroy()
				end
			end)
		end
	end
end

--- Completely clear all tiles from the arena.
function ArenaBuilder.ClearArena()
	local folder = tilesFolder
	if not folder then return end
	folder:ClearAllChildren()
end

--- Get the current tiles folder (may be nil if arena not built yet).
function ArenaBuilder.GetTilesFolder(): Folder?
	return tilesFolder
end

return ArenaBuilder
