--!strict
-- Loading screen. Covers the game until the world is built, your character has spawned and the ground
-- around you has streamed in, so you never start riding into an empty map.
-- Lives in ReplicatedFirst so it appears before anything else loads.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local MIN_SECONDS = 3
local MAX_SECONDS = 90 -- never trap anyone behind this screen

local TIPS = {
	"Starting a bike: ignition (I), fuel tap (T), choke when cold (C), then the starter (F) or kick it (K).",
	"Pull the clutch (Shift) before you stop. Stalling in gear wears the engine.",
	"Braking in gear with the clutch out wears the engine too. Clutch in first.",
	"A cold engine needs the choke. Push it back in once it warms up, or it runs rich and loses power.",
	"Shut fuel tap, no fire. The engine cranks but never starts.",
	"Rain makes the road slippery. Brake early and lean gently.",
	"Buy parts at the parts shop and fit them at the workbench in your garage.",
	"Every part has real sizes: a 90 cc cylinder pulls harder than a 70, but wants a bigger carburettor.",
	"Sell a bike you have outgrown at the bike market, to the dealer or to other players.",
	"The bike market always has local sellers. Filter by model, condition and price.",
	"Open the map with N. Roads lead to villages, forests and the odd hay stack.",
	"The sun goes down. Your headlight comes on by itself at night.",
	"Worn out? Repair a bike in the garage before the engine gives up.",
	"Open settings with P for volume, field of view and speed units.",
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.Parent = playerGui

local root = Instance.new("CanvasGroup")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(24, 20, 18)
root.BorderSizePixel = 0
root.Active = true -- blocks clicks into the game behind it
root.Parent = gui

local function label(properties: { [string]: any }): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(240, 228, 206)
	text.Font = Enum.Font.GothamBlack
	text.TextWrapped = true
	for key, value in pairs(properties) do
		(text :: any)[key] = value
	end
	text.Parent = root
	return text
end

-- A red band across the screen, like a banner
local band = Instance.new("Frame")
band.AnchorPoint = Vector2.new(0, 0.5)
band.Position = UDim2.fromScale(0, 0.4)
band.Size = UDim2.new(1, 0, 0, 150)
band.BackgroundColor3 = Color3.fromRGB(168, 36, 28)
band.BorderSizePixel = 0
band.Parent = root

label({
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.new(0.9, 0, 0, 80),
	Text = "SOVIET BIKE DAY", TextSize = 64, TextScaled = false,
})
label({
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.4, 56), Size = UDim2.new(0.9, 0, 0, 24),
	Text = "a long day on a short-tempered engine", TextSize = 16, Font = Enum.Font.GothamMedium,
	TextColor3 = Color3.fromRGB(245, 210, 190),
})

-- Road at the bottom with scrolling dashes
local road = Instance.new("Frame")
road.AnchorPoint = Vector2.new(0, 1)
road.Position = UDim2.fromScale(0, 1)
road.Size = UDim2.new(1, 0, 0, 90)
road.BackgroundColor3 = Color3.fromRGB(40, 38, 36)
road.BorderSizePixel = 0
road.ClipsDescendants = true
road.Parent = root
local DASH, GAP = 60, 50
local dashes = Instance.new("Frame")
dashes.BackgroundTransparency = 1
dashes.Size = UDim2.new(1, DASH + GAP, 0, 6)
dashes.Position = UDim2.new(0, 0, 0.5, -3)
dashes.Parent = road
for index = 0, 40 do
	local dash = Instance.new("Frame")
	dash.Size = UDim2.fromOffset(DASH, 6)
	dash.Position = UDim2.fromOffset(index * (DASH + GAP), 0)
	dash.BackgroundColor3 = Color3.fromRGB(230, 200, 90)
	dash.BorderSizePixel = 0
	dash.Parent = dashes
end

-- Progress bar and tips
local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0.5)
barBack.Position = UDim2.fromScale(0.5, 0.64)
barBack.Size = UDim2.new(0.5, 0, 0, 10)
barBack.BackgroundColor3 = Color3.fromRGB(58, 52, 48)
barBack.BorderSizePixel = 0
barBack.Parent = root
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(235, 170, 50)
barFill.BorderSizePixel = 0
barFill.Parent = barBack
local status = label({
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.64, 16), Size = UDim2.new(0.5, 0, 0, 20),
	Text = "Starting up...", TextSize = 13, Font = Enum.Font.GothamMedium, TextColor3 = Color3.fromRGB(180, 168, 150),
})
local tipLabel = label({
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.new(0.6, 0, 0, 60),
	Text = "", TextSize = 18, Font = Enum.Font.GothamMedium, TextTransparency = 1,
})

local progress = 0
local shown = 0
local function setProgress(value: number, message: string?)
	progress = math.max(progress, value)
	if message then
		status.Text = message
	end
end

local random = Random.new()
local order: { number } = {}
for index = 1, #TIPS do
	order[index] = index
end
for index = #order, 2, -1 do
	local swap = random:NextInteger(1, index)
	order[index], order[swap] = order[swap], order[index]
end

local running = true
task.spawn(function()
	local index = 0
	while running do
		index = index % #order + 1
		tipLabel.Text = "TIP  -  " .. TIPS[order[index]]
		TweenService:Create(tipLabel, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
		task.wait(5)
		TweenService:Create(tipLabel, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		task.wait(0.45)
	end
end)

local scroll = 0
local connection = RunService.RenderStepped:Connect(function(deltaTime)
	scroll = (scroll + deltaTime * 260) % (DASH + GAP)
	dashes.Position = UDim2.new(0, -scroll, 0.5, -3)
	-- Ease the bar towards the real progress so it never jumps
	shown += (progress - shown) * math.min(1, deltaTime * 4)
	barFill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)
end)

local started = os.clock()

-- 1. The game itself
if not game:IsLoaded() then
	setProgress(0.05, "Loading the game...")
	game.Loaded:Wait()
end
setProgress(0.25, "Building the countryside...")

-- 2. The world: the server builds roads, villages and forests, and says when it is done.
-- While waiting, creep forward so the bar looks alive without lying about being finished.
task.spawn(function()
	while running and Workspace:GetAttribute("WorldReady") ~= true do
		setProgress(math.min(0.65, progress + 0.004))
		task.wait(0.2)
	end
end)
while Workspace:GetAttribute("WorldReady") ~= true and os.clock() - started < MAX_SECONDS do
	task.wait(0.2)
end
setProgress(0.7, "Waiting for your character...")

-- 3. Your character
local deadline = started + MAX_SECONDS
local character = player.Character
while (not character or not character:FindFirstChild("HumanoidRootPart")) and os.clock() < deadline do
	task.wait(0.2)
	character = player.Character
end
setProgress(0.85, "Loading the ground around you...")

-- 4. The ground around you (the map streams in as you get near)
local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
if rootPart and rootPart:IsA("BasePart") then
	pcall(function()
		Workspace:RequestStreamAroundAsync(rootPart.Position, 12)
	end)
end
setProgress(0.97, "Ready")

while os.clock() - started < MIN_SECONDS do
	task.wait(0.1)
end
setProgress(1)
task.wait(0.4)

running = false
local fade = TweenService:Create(root, TweenInfo.new(0.7), { GroupTransparency = 1 })
fade:Play()
fade.Completed:Wait()
connection:Disconnect()
gui:Destroy()
