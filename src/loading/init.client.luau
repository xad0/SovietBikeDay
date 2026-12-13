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
local MAX_SECONDS = 60 -- never trap anyone behind this screen

local TIPS = {
	"Walk up to your bike and hold F to get back on it.",
	"Starting a bike: ignition (I), fuel tap (T), choke when cold (C), then kick it over with F.",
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
	"Open settings with the SETTINGS button for volume, field of view and speed units.",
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
	text.ZIndex = 5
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
band.ZIndex = 2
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

-- Scenery: clouds, hills and pines slide past at different speeds while a little bike rides the road.
local function box(parent: Instance, size: UDim2, position: UDim2, color: Color3, radius: number?, anchor: Vector2?): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor or Vector2.zero
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	if radius then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(radius, 0)
		corner.Parent = frame
	end
	frame.Parent = parent
	return frame
end

local ROAD = 90
local scenery = Instance.new("Frame")
scenery.Size = UDim2.fromScale(1, 1)
scenery.BackgroundTransparency = 1
scenery.ZIndex = 1
scenery.Parent = root

-- A layer is a long strip repeating every `period` pixels, so it can scroll forever by wrapping.
local function layer(period: number): Frame
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(period * 2 + 3600, 600)
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.new(0, 0, 1, -ROAD)
	strip.Parent = scenery
	return strip
end

local clouds = layer(1500)
clouds.AnchorPoint = Vector2.zero
clouds.Position = UDim2.fromOffset(0, 70)
for index = 0, 9 do
	local x = index * 500
	local y = ({ 0, 40, 15 })[index % 3 + 1]
	box(clouds, UDim2.fromOffset(150, 34), UDim2.fromOffset(x, y), Color3.fromRGB(62, 54, 50), 0.5)
	box(clouds, UDim2.fromOffset(90, 30), UDim2.fromOffset(x + 30, y - 16), Color3.fromRGB(62, 54, 50), 0.5)
end
local hills = layer(1680)
for index = 0, 13 do
	local height = ({ 170, 120, 200, 140 })[index % 4 + 1]
	box(hills, UDim2.fromOffset(560, height * 2), UDim2.new(0, index * 420, 1, height - 10), Color3.fromRGB(40, 36, 33), 0.5, Vector2.new(0, 1))
end
local pines = layer(550)
for index = 0, 36 do
	local x = index * 110 + ({ 0, 14, 6, 22, 10 })[index % 5 + 1]
	local scale = ({ 1, 1.3, 0.8, 1.15, 0.95 })[index % 5 + 1]
	local green = Color3.fromRGB(26 + (index % 5) * 2, 40 + (index % 5) * 2, 32)
	box(pines, UDim2.fromOffset(7 * scale, 16 * scale), UDim2.new(0, x + 16 * scale, 1, 0), Color3.fromRGB(40, 30, 24), nil, Vector2.new(0, 1))
	for tier = 0, 2 do
		local width = (46 - tier * 13) * scale
		box(pines, UDim2.fromOffset(width, 22 * scale), UDim2.new(0, x + 19 * scale - width / 2, 1, -(12 + tier * 17) * scale), green, 0.35, Vector2.new(0, 1))
	end
end

-- The road
local road = Instance.new("Frame")
road.AnchorPoint = Vector2.new(0, 1)
road.Position = UDim2.fromScale(0, 1)
road.Size = UDim2.new(1, 0, 0, ROAD)
road.BackgroundColor3 = Color3.fromRGB(40, 38, 36)
road.BorderSizePixel = 0
road.ClipsDescendants = true
road.ZIndex = 3
road.Parent = root
local DASH, GAP = 60, 50
local dashes = Instance.new("Frame")
dashes.BackgroundTransparency = 1
dashes.Size = UDim2.new(1, DASH + GAP, 0, 6)
dashes.Position = UDim2.new(0, 0, 0.5, -3)
dashes.Parent = road
for index = 0, 40 do
	box(dashes, UDim2.fromOffset(DASH, 6), UDim2.fromOffset(index * (DASH + GAP), 0), Color3.fromRGB(230, 200, 90))
end

-- The bike, drawn from frames. It stands on the road's top edge, so it sits in the scenery layer above the road line.
local bike = Instance.new("Frame")
bike.Size = UDim2.fromOffset(170, 100)
bike.AnchorPoint = Vector2.new(0, 1)
bike.Position = UDim2.new(0.16, 0, 1, -ROAD + 4)
bike.BackgroundTransparency = 1
bike.ZIndex = 1
bike.Parent = scenery
local paint, chrome = Color3.fromRGB(176, 44, 34), Color3.fromRGB(190, 192, 190)
local function wheel(x: number): Frame
	local rim = box(bike, UDim2.fromOffset(42, 42), UDim2.fromOffset(x, 58), Color3.fromRGB(20, 18, 18), 0.5)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(70, 66, 62)
	stroke.Parent = rim
	box(rim, UDim2.fromOffset(3, 34), UDim2.fromScale(0.5, 0.5), chrome, nil, Vector2.new(0.5, 0.5))
	box(rim, UDim2.fromOffset(34, 3), UDim2.fromScale(0.5, 0.5), chrome, nil, Vector2.new(0.5, 0.5))
	box(rim, UDim2.fromOffset(8, 8), UDim2.fromScale(0.5, 0.5), chrome, 0.5, Vector2.new(0.5, 0.5))
	return rim
end
local rearWheel, frontWheel = wheel(8), wheel(120)
box(bike, UDim2.fromOffset(104, 7), UDim2.fromOffset(28, 66), paint, 0.3) -- lower frame
box(bike, UDim2.fromOffset(40, 18), UDim2.fromOffset(52, 48), paint, 0.35) -- tank
box(bike, UDim2.fromOffset(42, 8), UDim2.fromOffset(18, 46), Color3.fromRGB(40, 34, 30), 0.5) -- seat
local fork = box(bike, UDim2.fromOffset(6, 52), UDim2.fromOffset(124, 40), chrome, nil, Vector2.new(0.5, 0.5))
fork.Rotation = 22
box(bike, UDim2.fromOffset(22, 5), UDim2.fromOffset(112, 34), chrome, 0.5) -- handlebar
box(bike, UDim2.fromOffset(12, 12), UDim2.fromOffset(136, 48), Color3.fromRGB(255, 226, 150), 0.5) -- headlight
box(bike, UDim2.fromOffset(60, 7), UDim2.fromOffset(-8, 76), Color3.fromRGB(110, 108, 104), 0.5) -- exhaust
-- The rider, leaning forward
local torso = box(bike, UDim2.fromOffset(20, 32), UDim2.fromOffset(46, 22), Color3.fromRGB(86, 98, 82), 0.2, Vector2.new(0.5, 0.5))
torso.Rotation = 24
box(bike, UDim2.fromOffset(17, 17), UDim2.fromOffset(60, 0), Color3.fromRGB(236, 190, 150), 0.5) -- head
box(bike, UDim2.fromOffset(24, 9), UDim2.fromOffset(56, -2), Color3.fromRGB(96, 82, 70), 0.4) -- ushanka
local arm = box(bike, UDim2.fromOffset(8, 28), UDim2.fromOffset(82, 28), Color3.fromRGB(86, 98, 82), 0.4, Vector2.new(0.5, 0.5))
arm.Rotation = -62
local leg = box(bike, UDim2.fromOffset(10, 30), UDim2.fromOffset(52, 54), Color3.fromRGB(52, 52, 58), 0.3, Vector2.new(0.5, 0.5))
leg.Rotation = 18

-- Exhaust puffs that drift back and fade
local PUFFS, PUFF_LIFE = 7, 1.4
local puffs: { Frame } = {}
for index = 1, PUFFS do
	local puff = box(scenery, UDim2.fromOffset(8, 8), UDim2.new(0.16, 0, 1, -ROAD), Color3.fromRGB(150, 146, 140), 0.5, Vector2.new(0.5, 0.5))
	puff.BackgroundTransparency = 1
	puffs[index] = puff
end

-- Progress bar and tips
local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0.5)
barBack.Position = UDim2.fromScale(0.5, 0.64)
barBack.Size = UDim2.new(0.5, 0, 0, 10)
barBack.BackgroundColor3 = Color3.fromRGB(58, 52, 48)
barBack.BorderSizePixel = 0
barBack.ZIndex = 5
barBack.Parent = root
local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(235, 170, 50)
barFill.BorderSizePixel = 0
barFill.ZIndex = 6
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
local statusBase = "Starting up"
local function setProgress(value: number, message: string?)
	progress = math.max(progress, value)
	if message then
		statusBase = (message:gsub("%.+$", ""))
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
local clock = 0
local offsets = { clouds = 0, hills = 0, pines = 0 }
local connection = RunService.RenderStepped:Connect(function(deltaTime)
	clock += deltaTime
	-- Everything speeds up a little as loading gets closer to done
	local pace = 0.7 + 0.6 * shown
	scroll = (scroll + deltaTime * 300 * pace) % (DASH + GAP)
	dashes.Position = UDim2.new(0, -scroll, 0.5, -3)
	offsets.clouds = (offsets.clouds + deltaTime * 14 * pace) % 1500
	offsets.hills = (offsets.hills + deltaTime * 32 * pace) % 1680
	offsets.pines = (offsets.pines + deltaTime * 130 * pace) % 550
	clouds.Position = UDim2.fromOffset(-offsets.clouds, 70)
	hills.Position = UDim2.new(0, -offsets.hills, 1, -ROAD)
	pines.Position = UDim2.new(0, -offsets.pines, 1, -ROAD)
	-- The bike bounces on the bumps and its wheels turn with the road
	local bob = math.sin(clock * 15) * 1.6 + math.sin(clock * 6.3) * 1.2
	bike.Position = UDim2.new(0.16, 0, 1, -ROAD + 4 + bob)
	local spin = clock * 640 * pace
	rearWheel.Rotation = spin
	frontWheel.Rotation = spin
	for index, puff in ipairs(puffs) do
		local age = (clock + index * PUFF_LIFE / PUFFS) % PUFF_LIFE
		local t = age / PUFF_LIFE
		local size = 8 + 22 * t
		puff.Size = UDim2.fromOffset(size, size)
		puff.Position = UDim2.new(0.16, -14 - age * 110 * pace, 1, -ROAD - 14 - age * 16 + bob)
		puff.BackgroundTransparency = 0.45 + 0.55 * t
	end
	-- The title band breathes, and the status line gets trailing dots
	band.BackgroundColor3 = Color3.fromRGB(168, 36, 28):Lerp(Color3.fromRGB(196, 56, 40), (math.sin(clock * 2) + 1) / 2)
	status.Text = statusBase .. string.rep(".", math.floor(clock * 2.5) % 4)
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
		local built = Workspace:GetAttribute("WorldProgress")
		if typeof(built) == "number" then
			setProgress(0.25 + 0.45 * built) -- the server's real progress
		else
			setProgress(math.min(0.65, progress + 0.004))
		end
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
