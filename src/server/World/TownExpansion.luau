--!nonstrict
-- More town: civic buildings, industry, streets full of houses, and the clutter around them.
-- CountrysideScenery supplies the building helpers and keeps track of which ground is taken.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))
local HouseModels = require(script.Parent.HouseModels)

local TownExpansion = {}

local rgb = Color3.fromRGB
local CONCRETE = rgb(163, 160, 150)
local WHITE = rgb(204, 200, 188)
local RED = rgb(140, 84, 66)
local YELLOW = rgb(196, 166, 104)
local ROOF = rgb(112, 114, 112)
local WOOD = rgb(118, 90, 62)
local DARK = rgb(72, 56, 42)
local RUST = rgb(128, 76, 48)
local STEEL = rgb(104, 108, 106)
local GREEN = rgb(78, 112, 82)
local BLUE = rgb(74, 108, 146)
local GLASS = rgb(74, 90, 100)
local BLACK = rgb(32, 32, 30)
local M = Enum.Material

local random = Random.new(1993)
local kit -- helpers from CountrysideScenery

-- ---------------------------------------------------------------- shared pieces

local function box(m, name, size, cf, color, material, collide)
	return kit.part(m, name, size, cf, color, material, collide)
end

local function detail(m, name, size, cf, color, material)
	local p = kit.part(m, name, size, cf, color, material, false)
	p.CastShadow = false
	return p
end

local function signBoard(m, cf, width, text, background, textColor)
	local board = detail(m, "Sign", Vector3.new(width, 2.4, 0.3), cf, background, M.Metal)
	kit.sign(board, text, textColor)
end

-- A complete brick or plaster building with its front on -Z.
local function hall(folder, cf, spec)
	local m = kit.model(folder, spec.name)
	local w, d, floors = spec.width, spec.depth, spec.floors or 1
	local h = floors * 10 + 2
	kit.foundation(m, cf, w + 1, d + 1)
	box(m, "Body", Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), spec.color, spec.material or M.Brick)
	box(m, "Plinth", Vector3.new(w + 0.4, 1.6, d + 0.4), cf * CFrame.new(0, 0.8, 0), STEEL, M.Concrete)
	detail(m, "Cornice", Vector3.new(w + 0.8, 0.6, d + 0.8), cf * CFrame.new(0, h - 0.3, 0), WHITE, M.Concrete)
	if spec.flat then
		box(m, "Roof", Vector3.new(w + 1, 0.8, d + 1), cf * CFrame.new(0, h + 0.4, 0), rgb(66, 66, 64), M.Slate)
		for x = -w / 2 + 6, w / 2 - 6, 14 do
			box(m, "Vent", Vector3.new(2, 2.4, 2), cf * CFrame.new(x, h + 2, 3), CONCRETE, M.Concrete)
		end
	else
		kit.gable(m, w + 2, d + 3, spec.rise or 7, cf * CFrame.new(0, h, 0), spec.roof or ROOF, M.CorrodedMetal)
		box(m, "Chimney", Vector3.new(2, 6, 2), cf * CFrame.new(w * 0.3, h + 5, 0), RED, M.Brick)
	end
	kit.windows(m, cf, w, d, floors, math.max(2, math.floor(w / 9)), 10)
	box(m, "Door", Vector3.new(5, 8, 0.9), cf * CFrame.new(0, 4, -d / 2 - 0.2), spec.door or DARK, M.WoodPlanks, false)
	box(m, "Canopy", Vector3.new(10, 0.6, 4.5), cf * CFrame.new(0, 8.8, -d / 2 - 2.2), CONCRETE, M.Concrete)
	box(m, "Step", Vector3.new(11, 0.8, 5), cf * CFrame.new(0, 0.4, -d / 2 - 2.6), CONCRETE, M.Concrete)
	for _, x in ipairs({ -w / 2 + 0.6, w / 2 - 0.6 }) do
		detail(m, "Drainpipe", Vector3.new(0.4, h, 0.4), cf * CFrame.new(x, h / 2, -d / 2 - 0.3), STEEL, M.Metal)
	end
	if spec.title then
		signBoard(m, cf * CFrame.new(0, 10.4, -d / 2 - 0.45), math.min(w * 0.7, 30), spec.title, spec.signColor or rgb(140, 42, 36), rgb(242, 234, 208))
	end
	return m
end

local function fireStation(folder, cf)
	local m = hall(folder, cf, { name = "FireStation", width = 46, depth = 24, color = RED, title = "FIRE STATION", flat = true })
	for _, x in ipairs({ -15, 15 }) do
		box(m, "EngineDoor", Vector3.new(12, 9, 0.5), cf * CFrame.new(x, 4.5, -12.5), rgb(168, 44, 36), M.Metal, false)
		for y = 2, 8, 2 do
			detail(m, "Slat", Vector3.new(12, 0.2, 0.6), cf * CFrame.new(x, y, -12.6), BLACK, M.Metal)
		end
	end
	box(m, "HoseTower", Vector3.new(8, 36, 8), cf * CFrame.new(27, 18, 6), RED, M.Brick)
	box(m, "TowerRoof", Vector3.new(10, 1, 10), cf * CFrame.new(27, 36.5, 6), ROOF, M.CorrodedMetal)
	for y = 18, 32, 7 do
		detail(m, "TowerWindow", Vector3.new(2.4, 3.4, 0.3), cf * CFrame.new(27, y, 1.9), GLASS, M.Glass)
	end
end

local function waterTankAndSilos(folder, cf)
	local m = kit.model(folder, "GrainElevator")
	kit.foundation(m, cf, 52, 26)
	for index = 0, 2 do
		local x = -16 + index * 15
		kit.post(m, "Silo", 38, 13, cf * CFrame.new(x, 19, 0), rgb(178, 180, 172), M.Metal)
		for y = 4, 36, 6 do
			kit.post(m, "Band", 0.5, 13.5, cf * CFrame.new(x, y, 0), STEEL, M.CorrodedMetal, false)
		end
		kit.post(m, "Cone", 2, 9, cf * CFrame.new(x, 39, 0), STEEL, M.CorrodedMetal)
	end
	box(m, "Conveyor", Vector3.new(36, 1.6, 2.4), cf * CFrame.new(-1, 41, 0), RUST, M.CorrodedMetal)
	box(m, "LiftTower", Vector3.new(6, 48, 7), cf * CFrame.new(24, 24, 0), YELLOW, M.CorrodedMetal)
	for y = 1, 46, 1.6 do
		detail(m, "Rung", Vector3.new(1.8, 0.2, 0.2), cf * CFrame.new(24, y, -3.8), STEEL, M.Metal)
	end
end

local function logStack(folder, cf, length)
	local m = kit.model(folder, "LogStack")
	for row = 0, 3 do
		for index = 0, 5 - row do
			local log = box(m, "Log", Vector3.new(length, 1.8, 1.8), cf * CFrame.new(0, 0.9 + row * 1.55, -4.5 + index * 1.8 + row * 0.9), rgb(124 + random:NextInteger(-14, 14), 90, 60), M.Wood)
			log.Shape = Enum.PartType.Cylinder
		end
	end
	for _, x in ipairs({ -length / 2 + 1, length / 2 - 1 }) do
		for _, z in ipairs({ -5.8, 5.8 }) do
			box(m, "Stake", Vector3.new(0.6, 6, 0.6), cf * CFrame.new(x, 3, z), DARK, M.Wood)
		end
	end
end

local function sawmill(folder, cf)
	local m = kit.model(folder, "Sawmill")
	kit.foundation(m, cf, 56, 30)
	for x = -26, 26, 13 do
		for _, z in ipairs({ -12, 12 }) do
			box(m, "Post", Vector3.new(1, 12, 1), cf * CFrame.new(x, 6, z), DARK, M.Wood)
		end
	end
	kit.gable(m, 58, 32, 8, cf * CFrame.new(0, 12, 0), RUST, M.CorrodedMetal)
	box(m, "SawBed", Vector3.new(30, 2.4, 4), cf * CFrame.new(0, 1.2, 0), STEEL, M.Metal)
	local blade = box(m, "SawBlade", Vector3.new(0.3, 7, 7), cf * CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(170, 172, 170), M.Metal)
	blade.Shape = Enum.PartType.Cylinder
	for index = 0, 3 do
		box(m, "Planks", Vector3.new(12, 0.7, 5), cf * CFrame.new(18, 0.5 + index * 0.85, 8), rgb(182, 146, 96), M.WoodPlanks)
	end
	logStack(folder, cf * CFrame.new(-14, 0, 24), 16)
	logStack(folder, cf * CFrame.new(10, 0, 24), 16)
end

local function factory(folder, cf)
	local m = kit.model(folder, "BrickWorks")
	kit.foundation(m, cf, 70, 36)
	box(m, "Hall", Vector3.new(68, 18, 34), cf * CFrame.new(0, 9, 0), RED, M.Brick)
	for index = 0, 3 do
		local x = -25.5 + index * 17
		kit.part(m, "SawRoof", Vector3.new(34, 6, 17), cf * CFrame.new(x, 21, 0) * CFrame.Angles(0, math.pi / 2, 0), ROOF, M.CorrodedMetal, true, "WedgePart")
		detail(m, "RoofGlass", Vector3.new(0.3, 4.6, 30), cf * CFrame.new(x + 8.6, 21, 0), GLASS, M.Glass)
	end
	kit.windows(m, cf, 68, 34, 1, 8, 10)
	box(m, "Gate", Vector3.new(11, 11, 0.8), cf * CFrame.new(0, 5.5, -17.3), GREEN, M.CorrodedMetal, false)
	signBoard(m, cf * CFrame.new(0, 14.5, -17.5), 34, "BRICK WORKS No. 3", WHITE, rgb(140, 42, 36))
	for _, x in ipairs({ -26, 26 }) do
		kit.post(m, "Stack", 52, 5, cf * CFrame.new(x, 26, 22), RED, M.Brick)
		kit.post(m, "StackLip", 2, 6, cf * CFrame.new(x, 53, 22), BLACK, M.Brick)
	end
end

local function greenhouse(folder, cf)
	local m = kit.model(folder, "Greenhouse")
	kit.foundation(m, cf, 30, 14)
	for _, z in ipairs({ -6.5, 6.5 }) do
		box(m, "Wall", Vector3.new(30, 5, 0.3), cf * CFrame.new(0, 2.5, z), rgb(186, 214, 210), M.Glass).Transparency = 0.55
	end
	for _, x in ipairs({ -15, 15 }) do
		box(m, "End", Vector3.new(0.3, 5, 13), cf * CFrame.new(x, 2.5, 0), rgb(186, 214, 210), M.Glass).Transparency = 0.55
	end
	for x = -15, 15, 5 do
		for _, side in ipairs({ -1, 1 }) do
			detail(m, "Rib", Vector3.new(0.3, 0.3, 7.8), cf * CFrame.new(x, 6.8, side * 3.3) * CFrame.Angles(side * math.rad(31), 0, 0), WHITE, M.Metal)
		end
		detail(m, "Upright", Vector3.new(0.35, 5, 0.35), cf * CFrame.new(x, 2.5, -6.7), WHITE, M.Metal)
	end
	detail(m, "Ridge", Vector3.new(30.4, 0.4, 0.4), cf * CFrame.new(0, 8.8, 0), WHITE, M.Metal)
	for x = -12, 12, 4 do
		kit.ball(m, "Tomatoes", Vector3.new(2.4, 3, 2.4), cf * CFrame.new(x, 1.5, 3), GREEN, M.Grass, false)
		kit.ball(m, "Tomato", Vector3.new(0.5, 0.5, 0.5), cf * CFrame.new(x + 0.6, 1.8, 2), rgb(190, 50, 36), nil, false)
	end
end

local function playground(folder, cf)
	local m = kit.model(folder, "Playground")
	box(m, "SandBox", Vector3.new(10, 0.6, 10), cf * CFrame.new(-10, 0.3, 0), rgb(206, 182, 128), M.Sand)
	for _, x in ipairs({ 2, 14 }) do
		for _, z in ipairs({ -3, 3 }) do
			box(m, "SwingLeg", Vector3.new(0.5, 11, 0.5), cf * CFrame.new(x, 5, z * 0.7) * CFrame.Angles(math.rad(-z * 5), 0, 0), BLUE, M.Metal)
		end
	end
	box(m, "SwingBar", Vector3.new(13, 0.5, 0.5), cf * CFrame.new(8, 10.4, 0), BLUE, M.Metal)
	for _, x in ipairs({ 5, 11 }) do
		for _, dx in ipairs({ -1, 1 }) do
			detail(m, "Chain", Vector3.new(0.15, 8, 0.15), cf * CFrame.new(x + dx, 6.4, 0), STEEL, M.Metal)
		end
		box(m, "SwingSeat", Vector3.new(2.6, 0.3, 1.2), cf * CFrame.new(x, 2.4, 0), rgb(190, 58, 44), M.Wood)
	end
	box(m, "SlideDeck", Vector3.new(4, 0.5, 4), cf * CFrame.new(-1, 6, 9), RUST, M.Metal)
	box(m, "Slide", Vector3.new(11, 0.4, 3), cf * CFrame.new(5.8, 3.3, 9) * CFrame.Angles(0, 0, math.rad(-30)), rgb(180, 184, 182), M.Metal)
	for y = 1, 5, 1 do
		box(m, "Rung", Vector3.new(0.4, 0.3, 3), cf * CFrame.new(-3.6 - (5 - y) * 0.35, y, 9), STEEL, M.Metal)
	end
	for index = 0, 5 do
		local angle = index / 6 * math.pi * 2
		local tyre = kit.post(m, "PaintedTyre", 1.2, 2.6, cf * CFrame.new(-10 + math.cos(angle) * 9, 0.5, math.sin(angle) * 9), ({ YELLOW, BLUE, RED })[index % 3 + 1], M.Rubber)
		tyre.CanCollide = true
	end
end

local function monument(folder, cf)
	local m = kit.model(folder, "TownSquare")
	kit.foundation(m, cf, 34, 34)
	box(m, "Paving", Vector3.new(34, 0.4, 34), cf * CFrame.new(0, 0.4, 0), rgb(134, 130, 120), M.Cobblestone)
	for index, size in ipairs({ 12, 9, 6 }) do
		box(m, "Plinth", Vector3.new(size, 1.4, size), cf * CFrame.new(0, index * 1.4 - 0.1, 0), CONCRETE, M.Granite)
	end
	box(m, "Column", Vector3.new(2.6, 22, 2.6), cf * CFrame.new(0, 15, 0), rgb(150, 146, 140), M.Granite)
	-- A great bronze motorcycle wheel
	for index = 0, 23 do
		local angle = index / 24 * math.pi * 2
		box(m, "Rim", Vector3.new(1.8, 0.8, 0.8), cf * CFrame.new(math.cos(angle) * 6, 32 + math.sin(angle) * 6, 0) * CFrame.Angles(0, 0, angle + math.pi / 2), rgb(150, 110, 60), M.Metal)
		if index % 3 == 0 then
			detail(m, "Spoke", Vector3.new(11.6, 0.25, 0.25), cf * CFrame.new(0, 32, 0) * CFrame.Angles(0, 0, angle), rgb(170, 134, 80), M.Metal)
		end
	end
	for _, x in ipairs({ -13, 13 }) do
		for _, z in ipairs({ -13, 13 }) do
			box(m, "Planter", Vector3.new(5, 1.6, 5), cf * CFrame.new(x, 1.2, z), CONCRETE, M.Concrete)
			kit.ball(m, "Flowers", Vector3.new(4, 2, 4), cf * CFrame.new(x, 2.6, z), rgb(180, 58, 66), M.Grass, false)
		end
	end
end

-- ---------------------------------------------------------------- clutter

local clutter = {}

function clutter.barrels(m, cf)
	for index = 0, 3 do
		local color = ({ RUST, BLUE, GREEN, RUST })[index + 1]
		local x, z = (index % 2) * 2.2, math.floor(index / 2) * 2.2
		kit.post(m, "Barrel", 3.2, 2, cf * CFrame.new(x, 1.6, z), color, M.CorrodedMetal)
		for _, y in ipairs({ 0.8, 2.4 }) do
			kit.post(m, "Hoop", 0.18, 2.1, cf * CFrame.new(x, y, z), BLACK, M.Metal, false)
		end
	end
end

function clutter.crates(m, cf)
	for index, spot in ipairs({ { 0, 1.2, 0 }, { 2.7, 1.2, 0.3 }, { 1.2, 3.6, 0.1 }, { -0.4, 1, 2.8 } }) do
		local turned = cf * CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, index * 0.17, 0)
		box(m, "Crate", Vector3.new(2.4, 2.4, 2.4), turned, WOOD, M.WoodPlanks)
		detail(m, "CrateBand", Vector3.new(2.5, 0.3, 2.5), turned, DARK, M.Wood)
	end
end

function clutter.tyres(m, cf)
	for stack = 0, 2 do
		for level = 0, 2 - stack % 2 do
			kit.post(m, "OldTyre", 0.8, 2.6, cf * CFrame.new(stack * 2.9 + random:NextNumber(-0.2, 0.2), 0.4 + level * 0.82, 0), BLACK, M.Rubber)
		end
	end
end

function clutter.bench(m, cf)
	box(m, "Seat", Vector3.new(7, 0.4, 1.8), cf * CFrame.new(0, 1.6, 0), GREEN, M.WoodPlanks)
	box(m, "Backrest", Vector3.new(7, 1.4, 0.3), cf * CFrame.new(0, 3, 1) * CFrame.Angles(math.rad(10), 0, 0), GREEN, M.WoodPlanks)
	for _, x in ipairs({ -3, 3 }) do
		box(m, "Leg", Vector3.new(0.5, 3, 1.8), cf * CFrame.new(x, 0.8, 0.2), CONCRETE, M.Concrete)
	end
	kit.post(m, "Bin", 2.4, 1.6, cf * CFrame.new(5.5, 1.2, 0), STEEL, M.CorrodedMetal)
end

function clutter.phoneBooth(m, cf)
	box(m, "Base", Vector3.new(4.4, 0.5, 4.4), cf * CFrame.new(0, 0.25, 0), CONCRETE, M.Concrete)
	for _, x in ipairs({ -1.9, 1.9 }) do
		for _, z in ipairs({ -1.9, 1.9 }) do
			box(m, "Frame", Vector3.new(0.3, 9, 0.3), cf * CFrame.new(x, 5, z), rgb(168, 50, 40), M.Metal)
		end
		box(m, "Pane", Vector3.new(0.15, 7, 3.6), cf * CFrame.new(x, 5, 0), GLASS, M.Glass).Transparency = 0.5
	end
	box(m, "Back", Vector3.new(3.6, 7, 0.15), cf * CFrame.new(0, 5, 1.9), rgb(168, 50, 40), M.Metal)
	local top = box(m, "Roof", Vector3.new(4.6, 1.2, 4.6), cf * CFrame.new(0, 10, 0), rgb(168, 50, 40), M.Metal)
	kit.sign(top, "TELEPHONE", rgb(245, 240, 220))
	box(m, "Phone", Vector3.new(1.2, 1.8, 0.7), cf * CFrame.new(0, 5.4, 1.4), BLACK, M.Metal, false)
end

function clutter.kvassTank(m, cf)
	local tank = box(m, "Tank", Vector3.new(8, 4.6, 4.6), cf * CFrame.new(0, 4, 0), YELLOW, M.Metal)
	tank.Shape = Enum.PartType.Cylinder
	kit.sign(box(m, "Label", Vector3.new(4, 1.4, 0.2), cf * CFrame.new(0, 4, -2.4), YELLOW, M.Metal, false), "KVASS", rgb(110, 50, 30))
	for _, z in ipairs({ -2.4, 2.4 }) do
		local wheel = box(m, "Wheel", Vector3.new(0.8, 2.6, 2.6), cf * CFrame.new(1, 1.3, z) * CFrame.Angles(0, math.pi / 2, 0), BLACK, M.Rubber)
		wheel.Shape = Enum.PartType.Cylinder
	end
	box(m, "Drawbar", Vector3.new(5, 0.4, 0.4), cf * CFrame.new(-6, 1.8, 0), STEEL, M.Metal)
	box(m, "Tap", Vector3.new(0.4, 0.4, 0.8), cf * CFrame.new(4.2, 3, 0), STEEL, M.Metal, false)
end

function clutter.well(m, cf)
	kit.post(m, "WellRing", 3, 5, cf * CFrame.new(0, 1.5, 0), CONCRETE, M.Cobblestone)
	kit.post(m, "WellWater", 0.2, 3.8, cf * CFrame.new(0, 3.05, 0), rgb(40, 60, 70), M.Glass, false)
	for _, x in ipairs({ -2.4, 2.4 }) do
		box(m, "WellPost", Vector3.new(0.5, 7, 0.5), cf * CFrame.new(x, 3.5, 0), DARK, M.Wood)
	end
	local axle = box(m, "Winch", Vector3.new(4.8, 0.8, 0.8), cf * CFrame.new(0, 5.6, 0), WOOD, M.Wood)
	axle.Shape = Enum.PartType.Cylinder
	kit.gable(m, 6.4, 5, 2, cf * CFrame.new(0, 7, 0), DARK, M.WoodPlanks)
	kit.post(m, "Bucket", 1.2, 1.1, cf * CFrame.new(0.8, 3.8, 0), STEEL, M.CorrodedMetal, false)
end

function clutter.woodpile(m, cf)
	for row = 0, 3 do
		for index = 0, 9 - row do
			local log = box(m, "Firewood", Vector3.new(3, 0.9, 0.9), cf * CFrame.new(index * 0.9 + row * 0.45, 0.45 + row * 0.78, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(158, 118, 78), M.Wood)
			log.Shape = Enum.PartType.Cylinder
		end
	end
	box(m, "Cover", Vector3.new(10, 0.25, 3.6), cf * CFrame.new(4.2, 3.9, 0) * CFrame.Angles(math.rad(7), 0, 0), RUST, M.CorrodedMetal)
end

function clutter.laundry(m, cf)
	for _, x in ipairs({ -6, 6 }) do
		box(m, "Pole", Vector3.new(0.4, 7, 0.4), cf * CFrame.new(x, 3.5, 0), STEEL, M.Metal)
		box(m, "Bar", Vector3.new(0.3, 0.3, 4), cf * CFrame.new(x, 6.9, 0), STEEL, M.Metal)
	end
	for _, z in ipairs({ -1.6, 1.6 }) do
		detail(m, "Line", Vector3.new(12, 0.1, 0.1), cf * CFrame.new(0, 6.9, z), WHITE, M.Fabric)
		for x = -4, 4, 2.8 do
			detail(m, "Cloth", Vector3.new(1.8, 2.4, 0.1), cf * CFrame.new(x, 5.6, z), ({ WHITE, BLUE, rgb(176, 90, 96), YELLOW })[random:NextInteger(1, 4)], M.Fabric)
		end
	end
end

function clutter.billboard(m, cf)
	for _, x in ipairs({ -7, 7 }) do
		box(m, "Leg", Vector3.new(0.8, 10, 0.8), cf * CFrame.new(x, 5, 0), STEEL, M.Metal)
	end
	local board = box(m, "Board", Vector3.new(18, 7, 0.5), cf * CFrame.new(0, 11, 0), rgb(150, 44, 36), M.Metal)
	local slogans = { "GLORY TO LABOUR!", "RIDE SAFELY!", "SAVE FUEL\nSAVE THE COUNTRY", "A GOOD HARVEST\nIS OUR GOAL", "SPORT FOR EVERYONE!" }
	kit.sign(board, slogans[random:NextInteger(1, #slogans)], rgb(246, 236, 200))
end

function clutter.mailbox(m, cf)
	box(m, "Post", Vector3.new(0.4, 3.4, 0.4), cf * CFrame.new(0, 1.7, 0), DARK, M.Wood)
	box(m, "Box", Vector3.new(1.8, 1.4, 1.1), cf * CFrame.new(0, 3.8, 0), BLUE, M.Metal)
	detail(m, "Slot", Vector3.new(1.1, 0.15, 0.1), cf * CFrame.new(0, 4.1, -0.57), BLACK, M.Metal)
end

function clutter.haybales(m, cf)
	for index = 0, 4 do
		local bale = box(m, "Bale", Vector3.new(4, 4, 4), cf * CFrame.new(index * 4.4, 2, random:NextNumber(-1, 1)), rgb(188, 162, 92), M.Grass)
		bale.Shape = Enum.PartType.Cylinder
	end
end

local VILLAGE_CLUTTER = { "bench", "mailbox", "woodpile", "well", "laundry", "barrels", "crates", "tyres" }

-- ---------------------------------------------------------------- placement

-- Quietly claims a spot beside a road. The frame's front (-Z) faces the road.
local function spotBeside(roadId, segment, t, side, offset, radius)
	local road = RoadNetworkData.getRoad(roadId)
	if not road or segment < 1 or segment >= #road.points then
		return nil
	end
	local position, tangent = RoadNetworkData.evaluateSegment(roadId, segment, t)
	local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
	local across = Vector3.new(-flat.Z, 0, flat.X) * side
	local spot = position + across * (road.width / 2 + offset)
	if not kit.isClear(spot.X, spot.Z, radius) then
		return nil
	end
	local y = kit.groundAt(spot.X, spot.Z)
	if not y then
		return nil
	end
	for _, corner in ipairs({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }) do
		local cy = kit.groundAt(spot.X + corner.X * radius * 0.6, spot.Z + corner.Y * radius * 0.6)
		if not cy or math.abs(cy - y) > 5 then
			return nil
		end
	end
	kit.claim(spot.X, spot.Z, radius)
	local origin = Vector3.new(spot.X, y, spot.Z)
	return CFrame.lookAt(origin, origin - across)
end

-- Walks along the preferred roads until the building fits somewhere.
local function findPlace(roads, offset, radius, builder)
	for _, roadId in ipairs(roads) do
		local road = RoadNetworkData.getRoad(roadId)
		if road then
			for segment = 1, #road.points - 1 do
				for _, t in ipairs({ 0.3, 0.55, 0.8 }) do
					for _, side in ipairs({ 1, -1 }) do
						local cf = spotBeside(roadId, segment, t, side, offset, radius)
						if cf then
							builder(cf)
							task.wait()
							return true
						end
					end
				end
			end
		end
	end
	warn("[TownExpansion] No room for a building near " .. roads[1])
	return false
end

local function landmarks(folder)
	local function civic(roads, offset, radius, spec)
		findPlace(roads, offset, radius, function(cf)
			hall(folder, cf, spec)
		end)
	end
	findPlace({ "R2" }, 34, 24, function(cf) monument(folder, cf) end)
	findPlace({ "R2", "R11" }, 36, 32, function(cf) fireStation(folder, cf) end)
	civic({ "R2", "R11" }, 28, 28, { name = "Clinic", width = 40, depth = 22, floors = 2, color = WHITE, title = "CLINIC", signColor = rgb(60, 110, 90) })
	civic({ "R2", "R11" }, 28, 30, { name = "Canteen", width = 44, depth = 22, color = YELLOW, title = "CANTEEN No. 1" })
	civic({ "R11", "R2" }, 26, 24, { name = "Library", width = 32, depth = 20, floors = 2, color = RED, title = "LIBRARY", door = GREEN })
	civic({ "R11", "R7" }, 28, 32, { name = "Kindergarten", width = 48, depth = 22, floors = 2, color = rgb(206, 178, 150), title = "KINDERGARTEN", signColor = BLUE })
	civic({ "R2", "R14" }, 22, 18, { name = "Bakery", width = 26, depth = 18, color = RED, title = "BREAD" })
	civic({ "R3", "R2" }, 24, 22, { name = "MotoShop", width = 32, depth = 20, color = BLUE, flat = true, title = "MOTORCYCLE PARTS" })
	civic({ "R2", "R11" }, 40, 38, { name = "Hotel", width = 56, depth = 24, floors = 4, color = rgb(172, 168, 156), material = M.Concrete, flat = true, title = "HOTEL DRUZHBA" })
	civic({ "R1", "R3" }, 30, 34, { name = "BusDepot", width = 52, depth = 24, color = CONCRETE, material = M.Concrete, flat = true, title = "BUS DEPOT" })
	for _, roads in ipairs({ { "R12" }, { "R4", "R12" } }) do
		findPlace(roads, 46, 38, function(cf) sawmill(folder, cf) end)
	end
	findPlace({ "R3", "R12" }, 52, 46, function(cf) factory(folder, cf) end)
	for _, roads in ipairs({ { "R5", "R10" }, { "R10", "R8" }, { "R13", "R8" } }) do
		findPlace(roads, 40, 32, function(cf) waterTankAndSilos(folder, cf) end)
	end
	for _, roads in ipairs({ { "R2" }, { "R11" }, { "R3", "R2" }, { "R7" } }) do
		findPlace(roads, 24, 18, function(cf) playground(folder, cf) end)
	end
	for index = 1, 8 do
		findPlace({ ({ "R5", "R11", "R14", "R10", "R8", "R15", "R7", "R13" })[index] }, 22, 18, function(cf) greenhouse(folder, cf) end)
	end
end

-- Houses packed along the village streets and strung out along the lanes.
local function streets(folder)
	local houses = 0
	local plans = {
		{ "R2", 62, 90 }, { "R11", 66, 90 }, { "R14", 110, 90 }, { "R7", 150, 90 },
		{ "R5", 190, 90 }, { "R10", 190, 90 }, { "R15", 200, 90 }, { "R6", 170, 90 },
		{ "R9", 240, 90 }, { "R13", 220, 90 }, { "R8", 220, 90 },
	}
	for _, plan in ipairs(plans) do
		local roadId, spacing, limit = plan[1], plan[2], plan[3]
		local road = RoadNetworkData.getRoad(roadId)
		for segment = 1, #road.points - 1 do
			local count = math.floor((road.points[segment + 1] - road.points[segment]).Magnitude / spacing)
			for index = 1, count do
				for _, side in ipairs({ -1, 1 }) do
					if houses < limit and random:NextNumber() < 0.7 then
						local cf = spotBeside(roadId, segment, (index - 0.5) / count, side, 36, 27)
						if cf then
							houses += 1
							local m = kit.model(folder, "StreetHouse")
							local home = if houses % 3 == 0 then HouseModels.brick(houses) else HouseModels.timber(houses)
							home:PivotTo(cf * CFrame.new(0, 1, 2) * home:GetPivot())
							home.Parent = m
							for x = -20, 20, 2.5 do
								if math.abs(x) > 5 then
									detail(m, "Picket", Vector3.new(0.5, 3, 0.25), cf * CFrame.new(x, 1.4, -24), WOOD, M.WoodPlanks)
								end
							end
							for _, x in ipairs({ -12.5, 12.5 }) do
								box(m, "Rail", Vector3.new(16, 0.3, 0.3), cf * CFrame.new(x, 2, -23.8), WOOD, M.Wood)
							end
							local extra = VILLAGE_CLUTTER[random:NextInteger(1, #VILLAGE_CLUTTER)]
							clutter[extra](m, cf * CFrame.new(if random:NextNumber() < 0.5 then -19 else 15, 0, -9))
							if houses % 4 == 0 then
								task.wait()
							end
						end
					end
				end
			end
		end
	end
	return houses
end

local function streetClutter(folder)
	local m = kit.model(folder, "StreetClutter")
	local kinds = {
		{ "bench", { "R2", "R11" }, 12 }, { "phoneBooth", { "R2", "R11", "R3" }, 6 },
		{ "kvassTank", { "R2" }, 3 }, { "billboard", { "R1", "R2", "R12", "R5" }, 14 },
		{ "barrels", { "R3", "R12", "R6", "R4" }, 18 }, { "crates", { "R3", "R12", "R2" }, 16 },
		{ "tyres", { "R3", "R6", "R1" }, 14 }, { "haybales", { "R5", "R8", "R10", "R13" }, 20 },
		{ "woodpile", { "R7", "R9", "R14", "R15" }, 20 }, { "mailbox", { "R7", "R10", "R14", "R11" }, 18 },
		{ "well", { "R7", "R15", "R9" }, 8 },
	}
	for _, entry in ipairs(kinds) do
		local name, roads, wanted = entry[1], entry[2], entry[3]
		local placed = 0
		for _ = 1, wanted * 6 do
			if placed >= wanted then
				break
			end
			local roadId = roads[random:NextInteger(1, #roads)]
			local road = RoadNetworkData.getRoad(roadId)
			local cf = spotBeside(roadId, random:NextInteger(1, #road.points - 1), random:NextNumber(0.05, 0.95),
				if random:NextNumber() < 0.5 then -1 else 1, random:NextNumber(11, 18), 8)
			if cf then
				clutter[name](m, cf)
				placed += 1
			end
		end
		task.wait()
	end
end

function TownExpansion.build(folder, helpers)
	kit = helpers
	landmarks(folder)
	local houses = streets(folder)
	streetClutter(folder)
	print(string.format("[TownExpansion] Added the town buildings, %d street houses and roadside clutter.", houses))
end

return table.freeze(TownExpansion)
