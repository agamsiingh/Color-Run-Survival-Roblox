--!strict
--------------------------------------------------------------------------------
-- GameClient (LocalScript — StarterPlayerScripts)
--
-- Client-side UI rendering and effects for Color Run Survival.
-- Listens to server RemoteEvents and updates the HUD.
-- Builds all UI programmatically — no manual ScreenGui setup needed.
--------------------------------------------------------------------------------

local Players          = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService     = game:GetService("TweenService")
local StarterGui       = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------------------
-- Wait for remote events
--------------------------------------------------------------------------------

local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")
local RoundStarted     = remoteEvents:WaitForChild("RoundStarted") :: RemoteEvent
local RoundEnded       = remoteEvents:WaitForChild("RoundEnded") :: RemoteEvent
local GameOver         = remoteEvents:WaitForChild("GameOver") :: RemoteEvent
local TimerUpdate      = remoteEvents:WaitForChild("TimerUpdate") :: RemoteEvent
local PlayerEliminated = remoteEvents:WaitForChild("PlayerEliminated") :: RemoteEvent
local GameStatusUpdate = remoteEvents:WaitForChild("GameStatusUpdate") :: RemoteEvent

--------------------------------------------------------------------------------
-- Disable default Roblox UI elements for a cleaner look
--------------------------------------------------------------------------------

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

--------------------------------------------------------------------------------
-- UI Construction
--------------------------------------------------------------------------------

-- Main ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ColorRunGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

--- Helper: create rounded corners
local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

--- Helper: create UI stroke
local function addStroke(parent: GuiObject, color: Color3, thickness: number, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.Parent = parent
end

--- Helper: create drop shadow (uses ImageLabel with shadow 9-slice)
local function addShadow(parent: GuiObject)
	-- Simple approach: use a slightly larger frame behind
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Size = UDim2.new(1, 8, 1, 8)
	shadow.Position = UDim2.new(0, -4, 0, -4)
	shadow.AnchorPoint = Vector2.new(0, 0)
	shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shadow.BackgroundTransparency = 0.7
	shadow.ZIndex = parent.ZIndex - 1
	shadow.BorderSizePixel = 0
	addCorner(shadow, 16)
	shadow.Parent = parent
end

--------------------------------------------------------------------------------
-- Top Status Bar
--------------------------------------------------------------------------------

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 50)
topBar.Position = UDim2.new(0, 0, 0, 40)
topBar.BackgroundTransparency = 1
topBar.Parent = screenGui

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(0, 500, 0, 40)
statusLabel.Position = UDim2.new(0.5, 0, 0, 0)
statusLabel.AnchorPoint = Vector2.new(0.5, 0)
statusLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
statusLabel.BackgroundTransparency = 0.3
statusLabel.Text = "Waiting for game..."
statusLabel.TextColor3 = Color3.fromRGB(220, 220, 240)
statusLabel.TextScaled = true
statusLabel.Font = Enum.Font.GothamBold
statusLabel.BorderSizePixel = 0
addCorner(statusLabel, 12)
addStroke(statusLabel, Color3.fromRGB(60, 60, 100), 1.5, 0.5)
statusLabel.Parent = topBar

--------------------------------------------------------------------------------
-- Center Color Display
--------------------------------------------------------------------------------

local colorFrame = Instance.new("Frame")
colorFrame.Name = "ColorFrame"
colorFrame.Size = UDim2.new(0, 340, 0, 160)
colorFrame.Position = UDim2.new(0.5, 0, 0.35, 0)
colorFrame.AnchorPoint = Vector2.new(0.5, 0.5)
colorFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
colorFrame.BackgroundTransparency = 0.15
colorFrame.BorderSizePixel = 0
colorFrame.Visible = false
addCorner(colorFrame, 20)
addStroke(colorFrame, Color3.fromRGB(100, 100, 160), 2, 0.3)
colorFrame.Parent = screenGui

local colorTitle = Instance.new("TextLabel")
colorTitle.Name = "ColorTitle"
colorTitle.Size = UDim2.new(1, 0, 0, 36)
colorTitle.Position = UDim2.new(0, 0, 0, 12)
colorTitle.BackgroundTransparency = 1
colorTitle.Text = "STAND ON"
colorTitle.TextColor3 = Color3.fromRGB(180, 180, 200)
colorTitle.TextScaled = true
colorTitle.Font = Enum.Font.GothamBold
colorTitle.Parent = colorFrame

local colorNameLabel = Instance.new("TextLabel")
colorNameLabel.Name = "ColorNameLabel"
colorNameLabel.Size = UDim2.new(0.85, 0, 0, 72)
colorNameLabel.Position = UDim2.new(0.5, 0, 0.5, 6)
colorNameLabel.AnchorPoint = Vector2.new(0.5, 0.5)
colorNameLabel.BackgroundColor3 = Color3.fromRGB(255, 0, 0) -- will be overridden
colorNameLabel.BackgroundTransparency = 0.1
colorNameLabel.Text = "RED"
colorNameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
colorNameLabel.TextScaled = true
colorNameLabel.Font = Enum.Font.GothamBlack
colorNameLabel.BorderSizePixel = 0
addCorner(colorNameLabel, 14)
colorNameLabel.Parent = colorFrame

local aliveBadge = Instance.new("TextLabel")
aliveBadge.Name = "AliveBadge"
aliveBadge.Size = UDim2.new(0.6, 0, 0, 22)
aliveBadge.Position = UDim2.new(0.5, 0, 1, -28)
aliveBadge.AnchorPoint = Vector2.new(0.5, 0)
aliveBadge.BackgroundTransparency = 1
aliveBadge.Text = "Players alive: ?"
aliveBadge.TextColor3 = Color3.fromRGB(150, 150, 170)
aliveBadge.TextScaled = true
aliveBadge.Font = Enum.Font.GothamMedium
aliveBadge.Parent = colorFrame

--------------------------------------------------------------------------------
-- Timer Display
--------------------------------------------------------------------------------

local timerFrame = Instance.new("Frame")
timerFrame.Name = "TimerFrame"
timerFrame.Size = UDim2.new(0, 120, 0, 120)
timerFrame.Position = UDim2.new(0.5, 0, 0.58, 0)
timerFrame.AnchorPoint = Vector2.new(0.5, 0)
timerFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
timerFrame.BackgroundTransparency = 0.2
timerFrame.BorderSizePixel = 0
timerFrame.Visible = false
addCorner(timerFrame, 60) -- circular
addStroke(timerFrame, Color3.fromRGB(80, 80, 140), 3, 0.3)
timerFrame.Parent = screenGui

local timerLabel = Instance.new("TextLabel")
timerLabel.Name = "TimerLabel"
timerLabel.Size = UDim2.new(1, 0, 1, 0)
timerLabel.BackgroundTransparency = 1
timerLabel.Text = "5"
timerLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
timerLabel.TextScaled = true
timerLabel.Font = Enum.Font.GothamBlack
timerLabel.Parent = timerFrame

--------------------------------------------------------------------------------
-- Eliminated Overlay
--------------------------------------------------------------------------------

local eliminatedFrame = Instance.new("Frame")
eliminatedFrame.Name = "EliminatedFrame"
eliminatedFrame.Size = UDim2.new(1, 0, 1, 0)
eliminatedFrame.BackgroundColor3 = Color3.fromRGB(180, 30, 30)
eliminatedFrame.BackgroundTransparency = 0.5
eliminatedFrame.BorderSizePixel = 0
eliminatedFrame.Visible = false
eliminatedFrame.ZIndex = 10
eliminatedFrame.Parent = screenGui

local eliminatedLabel = Instance.new("TextLabel")
eliminatedLabel.Name = "EliminatedLabel"
eliminatedLabel.Size = UDim2.new(0.8, 0, 0, 80)
eliminatedLabel.Position = UDim2.new(0.5, 0, 0.38, 0)
eliminatedLabel.AnchorPoint = Vector2.new(0.5, 0.5)
eliminatedLabel.BackgroundTransparency = 1
eliminatedLabel.Text = "ELIMINATED!"
eliminatedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
eliminatedLabel.TextScaled = true
eliminatedLabel.Font = Enum.Font.GothamBlack
eliminatedLabel.ZIndex = 11
eliminatedLabel.Parent = eliminatedFrame

local eliminatedSubtitle = Instance.new("TextLabel")
eliminatedSubtitle.Name = "EliminatedSubtitle"
eliminatedSubtitle.Size = UDim2.new(0.6, 0, 0, 36)
eliminatedSubtitle.Position = UDim2.new(0.5, 0, 0.5, 0)
eliminatedSubtitle.AnchorPoint = Vector2.new(0.5, 0.5)
eliminatedSubtitle.BackgroundTransparency = 1
eliminatedSubtitle.Text = "The safe color was: RED"
eliminatedSubtitle.TextColor3 = Color3.fromRGB(255, 200, 200)
eliminatedSubtitle.TextScaled = true
eliminatedSubtitle.Font = Enum.Font.GothamMedium
eliminatedSubtitle.ZIndex = 11
eliminatedSubtitle.Parent = eliminatedFrame

--------------------------------------------------------------------------------
-- Winner Overlay
--------------------------------------------------------------------------------

local winnerFrame = Instance.new("Frame")
winnerFrame.Name = "WinnerFrame"
winnerFrame.Size = UDim2.new(1, 0, 1, 0)
winnerFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 40)
winnerFrame.BackgroundTransparency = 0.35
winnerFrame.BorderSizePixel = 0
winnerFrame.Visible = false
winnerFrame.ZIndex = 10
winnerFrame.Parent = screenGui

local winnerTitle = Instance.new("TextLabel")
winnerTitle.Name = "WinnerTitle"
winnerTitle.Size = UDim2.new(0.8, 0, 0, 50)
winnerTitle.Position = UDim2.new(0.5, 0, 0.3, 0)
winnerTitle.AnchorPoint = Vector2.new(0.5, 0.5)
winnerTitle.BackgroundTransparency = 1
winnerTitle.Text = "🏆 WINNER 🏆"
winnerTitle.TextColor3 = Color3.fromRGB(255, 215, 0)
winnerTitle.TextScaled = true
winnerTitle.Font = Enum.Font.GothamBlack
winnerTitle.ZIndex = 11
winnerTitle.Parent = winnerFrame

local winnerNameLabel = Instance.new("TextLabel")
winnerNameLabel.Name = "WinnerNameLabel"
winnerNameLabel.Size = UDim2.new(0.7, 0, 0, 80)
winnerNameLabel.Position = UDim2.new(0.5, 0, 0.45, 0)
winnerNameLabel.AnchorPoint = Vector2.new(0.5, 0.5)
winnerNameLabel.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
winnerNameLabel.BackgroundTransparency = 0.15
winnerNameLabel.Text = "PlayerName"
winnerNameLabel.TextColor3 = Color3.fromRGB(40, 20, 0)
winnerNameLabel.TextScaled = true
winnerNameLabel.Font = Enum.Font.GothamBlack
winnerNameLabel.BorderSizePixel = 0
winnerNameLabel.ZIndex = 11
addCorner(winnerNameLabel, 16)
winnerNameLabel.Parent = winnerFrame

local winnerSubtitle = Instance.new("TextLabel")
winnerSubtitle.Name = "WinnerSubtitle"
winnerSubtitle.Size = UDim2.new(0.5, 0, 0, 30)
winnerSubtitle.Position = UDim2.new(0.5, 0, 0.58, 0)
winnerSubtitle.AnchorPoint = Vector2.new(0.5, 0.5)
winnerSubtitle.BackgroundTransparency = 1
winnerSubtitle.Text = "is the last one standing!"
winnerSubtitle.TextColor3 = Color3.fromRGB(200, 200, 220)
winnerSubtitle.TextScaled = true
winnerSubtitle.Font = Enum.Font.GothamMedium
winnerSubtitle.ZIndex = 11
winnerSubtitle.Parent = winnerFrame

--------------------------------------------------------------------------------
-- Animation helpers
--------------------------------------------------------------------------------

local function tweenProperty(obj: GuiObject, props: { [string]: any }, duration: number, style: Enum.EasingStyle?)
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(obj, info, props)
	tween:Play()
	return tween
end

local function pulseScale(obj: GuiObject, duration: number)
	-- Scale up then back
	local originalSize = obj.Size
	local bigSize = UDim2.new(
		originalSize.X.Scale * 1.15, originalSize.X.Offset,
		originalSize.Y.Scale * 1.15, originalSize.Y.Offset
	)

	tweenProperty(obj, { Size = bigSize }, duration / 2, Enum.EasingStyle.Back)
	task.delay(duration / 2, function()
		tweenProperty(obj, { Size = originalSize }, duration / 2, Enum.EasingStyle.Quad)
	end)
end

local function shakeCamera(intensity: number, duration: number)
	local camera = workspace.CurrentCamera
	if not camera then return end

	local originalCFrame = camera.CFrame
	local startTime = tick()

	local connection: RBXScriptConnection
	connection = game:GetService("RunService").RenderStepped:Connect(function()
		local elapsed = tick() - startTime
		if elapsed >= duration then
			connection:Disconnect()
			return
		end

		local progress = elapsed / duration
		local currentIntensity = intensity * (1 - progress) -- fade out

		local offsetX = (math.random() - 0.5) * 2 * currentIntensity
		local offsetY = (math.random() - 0.5) * 2 * currentIntensity

		camera.CFrame = camera.CFrame * CFrame.new(offsetX, offsetY, 0)
	end)
end

--------------------------------------------------------------------------------
-- State tracking
--------------------------------------------------------------------------------

local isEliminated = false

local function hideAllOverlays()
	colorFrame.Visible = false
	timerFrame.Visible = false
	eliminatedFrame.Visible = false
	winnerFrame.Visible = false
	isEliminated = false
end

--------------------------------------------------------------------------------
-- Event handlers
--------------------------------------------------------------------------------

GameStatusUpdate.OnClientEvent:Connect(function(statusType: string, message: string)
	statusLabel.Text = message

	if statusType == "Waiting" then
		statusLabel.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		hideAllOverlays()
	elseif statusType == "Intermission" then
		statusLabel.BackgroundColor3 = Color3.fromRGB(20, 60, 100)
		hideAllOverlays()
	elseif statusType == "Starting" then
		statusLabel.BackgroundColor3 = Color3.fromRGB(40, 120, 40)
	end
end)

RoundStarted.OnClientEvent:Connect(function(data)
	if isEliminated then return end

	local colorName: string = data.ColorName
	local colorRGB = data.ColorRGB
	local aliveCount: number = data.AliveCount
	local roundNumber: number = data.Round

	local color = Color3.new(colorRGB[1], colorRGB[2], colorRGB[3])

	-- Update status
	statusLabel.Text = "Round " .. roundNumber .. " — " .. aliveCount .. " players alive"
	statusLabel.BackgroundColor3 = Color3.fromRGB(80, 40, 120)

	-- Show color frame
	colorNameLabel.Text = string.upper(colorName)
	colorNameLabel.BackgroundColor3 = color
	aliveBadge.Text = "Players alive: " .. aliveCount

	-- Determine text color based on luminance
	local luminance = 0.299 * colorRGB[1] + 0.587 * colorRGB[2] + 0.114 * colorRGB[3]
	colorNameLabel.TextColor3 = if luminance > 0.5
		then Color3.fromRGB(30, 30, 30)
		else Color3.fromRGB(255, 255, 255)

	colorFrame.Visible = true
	timerFrame.Visible = true

	-- Entrance animation
	colorFrame.Size = UDim2.new(0, 0, 0, 0)
	tweenProperty(colorFrame, { Size = UDim2.new(0, 340, 0, 160) }, 0.35, Enum.EasingStyle.Back)

	-- Update stroke color to match
	local stroke = colorFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
	end
end)

TimerUpdate.OnClientEvent:Connect(function(timeLeft: number)
	if isEliminated then return end

	timerLabel.Text = tostring(timeLeft)

	-- Color coding: green → yellow → red
	if timeLeft > 3 then
		timerLabel.TextColor3 = Color3.fromRGB(100, 255, 100)
		local stroke = timerFrame:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = Color3.fromRGB(60, 180, 60) end
	elseif timeLeft > 1 then
		timerLabel.TextColor3 = Color3.fromRGB(255, 220, 50)
		local stroke = timerFrame:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = Color3.fromRGB(200, 180, 30) end
		pulseScale(timerFrame, 0.4)
	else
		timerLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
		local stroke = timerFrame:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = Color3.fromRGB(200, 40, 40) end
		pulseScale(timerFrame, 0.3)
	end

	if timeLeft == 0 then
		-- Hide color and timer after reveal
		task.delay(0.5, function()
			colorFrame.Visible = false
			timerFrame.Visible = false
		end)
	end
end)

RoundEnded.OnClientEvent:Connect(function(data)
	local survivorCount: number = data.SurvivorsCount
	local eliminatedNames = data.EliminatedNames or {}

	if not isEliminated then
		statusLabel.Text = survivorCount .. " survivors — Next round starting..."
		statusLabel.BackgroundColor3 = Color3.fromRGB(40, 100, 40)
	end
end)

PlayerEliminated.OnClientEvent:Connect(function(data)
	-- Check if this is the local player's elimination
	if data.Reason then
		-- This is the personal elimination message
		isEliminated = true

		eliminatedSubtitle.Text = "The safe color was: " .. (data.SafeColor or "???")
		eliminatedFrame.Visible = true

		-- Effects
		shakeCamera(0.8, 0.5)

		-- Fade in
		eliminatedFrame.BackgroundTransparency = 1
		tweenProperty(eliminatedFrame, { BackgroundTransparency = 0.5 }, 0.4)

		-- Scale in the text
		eliminatedLabel.TextTransparency = 1
		tweenProperty(eliminatedLabel, { TextTransparency = 0 }, 0.3)

		statusLabel.Text = "You were eliminated! Spectating..."
		statusLabel.BackgroundColor3 = Color3.fromRGB(120, 30, 30)

		-- Auto-hide after a few seconds
		task.delay(3, function()
			tweenProperty(eliminatedFrame, { BackgroundTransparency = 1 }, 0.5)
			task.wait(0.5)
			eliminatedFrame.Visible = false
		end)
	end
end)

GameOver.OnClientEvent:Connect(function(data)
	local winnerName: string = data.WinnerName

	-- Update winner display
	winnerNameLabel.Text = winnerName
	winnerFrame.Visible = true

	-- Check if local player won
	if winnerName == player.Name then
		winnerTitle.Text = "🏆 YOU WIN! 🏆"
		winnerTitle.TextColor3 = Color3.fromRGB(255, 215, 0)
		winnerSubtitle.Text = "Congratulations, Champion!"

		-- Extra celebration effects
		shakeCamera(0.3, 0.8)
	else
		winnerTitle.Text = "🏆 WINNER 🏆"
		winnerTitle.TextColor3 = Color3.fromRGB(255, 215, 0)
		winnerSubtitle.Text = "is the last one standing!"
	end

	-- Entrance animation
	winnerFrame.BackgroundTransparency = 1
	tweenProperty(winnerFrame, { BackgroundTransparency = 0.35 }, 0.5)

	winnerNameLabel.Size = UDim2.new(0, 0, 0, 0)
	tweenProperty(winnerNameLabel, { Size = UDim2.new(0.7, 0, 0, 80) }, 0.5, Enum.EasingStyle.Back)

	statusLabel.Text = winnerName .. " wins! New game starting soon..."
	statusLabel.BackgroundColor3 = Color3.fromRGB(180, 140, 0)

	-- Hide after celebration
	task.delay(5, function()
		tweenProperty(winnerFrame, { BackgroundTransparency = 1 }, 0.5)
		task.wait(0.6)
		hideAllOverlays()
	end)
end)

--------------------------------------------------------------------------------
-- Initialization
--------------------------------------------------------------------------------

print("[GameClient] Color Run Survival UI initialized.")
statusLabel.Text = "Loading Color Run Survival..."
