--!nonstrict
-- Fills the gaps between the big landmarks: wayside shrines, kilometre posts, orchards,
-- allotment gardens, a scrapyard or two, field fences, bus shelters and fruit stalls.
-- Uses the same helpers as TownExpansion (see CountrysideScenery.build) and respects what is already placed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))

local RoadsideLife = {}

local rgb = Color3.fromRGB
local M = Enum.Material
local CONCRETE = rgb(163, 160, 150)
local WOOD = rgb(112, 86, 60)
local DARK_WOOD = rgb(76, 58, 42)
local RUST = rgb(128, 74, 46)
local METAL = rgb(92, 96, 94)
local SOIL = rgb(70, 58, 46)
local LEAF = rgb(92, 118, 64)
local APPLE = rgb(150, 70, 48)

local random = Random.new(2718)
local kit
local roadIds = {}

-- ---------------------------------------------------------------- finding room

-- A free, dry, reasonably level spot beside any road. Returns a frame whose front (-Z) faces the road.
local function findSpot(offset, radius, maxSlope, preferred)
	local pool = preferred or roadIds
	for _ = 1, 40 do
		local roadId = pool[random:NextInteger(1, #pool)]
		local road = RoadNetworkData.getRoad(roadId)
		if road and #road.points >= 2 then
			local segment = random:NextInteger(1, #road.points - 1)
			local position, tangent = RoadNetworkData.evaluateSegment(roadId, segment, random:NextNumber(0.12, 0.88))
			local flat = Vector3.new(tangent.X, 0, tangent.Z)
			if flat.Magnitude > 0.01 then
				flat = flat.Unit
				local side = if random:NextNumber() < 0.5 then 1 else -1
				local across = Vector3.new(-flat.Z, 0, flat.X) * side
				local spot = position + across * (road.width / 2 + offset + radius * 0.5)
				if kit.isClear(spot.X, spot.Z, radius) then
					local y = kit.groundAt(spot.X, spot.Z)
					if y then
						local level = true
						for _, corner in ipairs({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }) do
							local cy = kit.groundAt(spot.X + corner.X * radius * 0.6, spot.Z + corner.Y * radius * 0.6)
							if not cy or math.abs(cy - y) > maxSlope then
								level = false
								break
							end
						end
						if level then
							kit.claim(spot.X, spot.Z, radius)
							local origin = Vector3.new(spot.X, y, spot.Z)
							return CFrame.lookAt(origin, origin - across), road
						end
					end
				end
			end
		end
	end
	return nil
end

-- The frame moved sideways/forwards on the ground, keeping the heading.
local function onGround(cf, x, z)
	local world = (cf * CFrame.new(x, 0, z)).Position
	local y = kit.groundAt(world.X, world.Z)
	if not y then
		return nil
	end
	return CFrame.new(world.X, y, world.Z) * cf.Rotation
end

-- ---------------------------------------------------------------- pieces

-- A Lithuanian wayside shrine: a carved wooden pole with a small roofed chapel on top.
local function shrine(folder, cf)
	local m = kit.model(folder, "WaysideShrine")
	kit.post(m, "Pole", 8, 0.9, cf * CFrame.new(0, 4, 0), WOOD, M.Wood, false)
	kit.part(m, "Chapel", Vector3.new(2.4, 2.4, 1.8), cf * CFrame.new(0, 9.2, 0), DARK_WOOD, M.Wood, false)
	kit.gable(m, 3.2, 2.6, 1.4, cf * CFrame.new(0, 10.4, 0), rgb(96, 70, 48), M.WoodPlanks)
	kit.part(m, "Cross", Vector3.new(0.3, 1.6, 0.3), cf * CFrame.new(0, 12.6, 0), rgb(190, 184, 170), M.Wood, false)
	kit.part(m, "CrossArm", Vector3.new(1.0, 0.3, 0.3), cf * CFrame.new(0, 12.9, 0), rgb(190, 184, 170), M.Wood, false)
	kit.part(m, "Candle", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(0, 8.2, -1), rgb(200, 150, 70), M.Neon, false)
	for index = 1, 5 do
		local angle = index * 1.25
		kit.ball(m, "Flowers", Vector3.new(0.8, 0.6, 0.8), cf * CFrame.new(math.cos(angle) * 1.4, 0.3, math.sin(angle) * 1.4),
			if index % 2 == 0 then rgb(184, 150, 60) else rgb(170, 90, 90), M.Grass, false)
	end
	kit.part(m, "Stone", Vector3.new(3, 0.5, 3), cf * CFrame.new(0, 0.2, 0), rgb(120, 120, 114), M.Slate, false)
end

-- Concrete kilometre post with a painted number.
local function kilometrePost(folder, cf)
	local m = kit.model(folder, "KilometrePost")
	kit.part(m, "Post", Vector3.new(0.9, 3.4, 0.6), cf * CFrame.new(0, 1.7, 0), rgb(205, 202, 190), M.Concrete, false)
	kit.part(m, "Cap", Vector3.new(1, 0.8, 0.7), cf * CFrame.new(0, 3.3, 0), rgb(160, 60, 50), M.Concrete, false)
	local face = kit.part(m, "Face", Vector3.new(0.8, 1.2, 0.1), cf * CFrame.new(0, 2, -0.35), rgb(222, 218, 204), M.SmoothPlastic, false)
	kit.sign(face, tostring(random:NextInteger(3, 96)), rgb(40, 40, 38))
end

local function appleTree(m, cf)
	local scale = random:NextNumber(0.8, 1.1)
	kit.post(m, "Trunk", 5 * scale, 0.8, cf * CFrame.new(0, 2.5 * scale, 0), DARK_WOOD, M.Wood, false)
	kit.ball(m, "Crown", Vector3.new(7, 5.4, 7) * scale, cf * CFrame.new(0, 6.4 * scale, 0), LEAF, M.Grass, false)
	for index = 1, 3 do
		local angle = index * 2.1 + random:NextNumber()
		kit.ball(m, "Apple", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(math.cos(angle) * 2.6 * scale, 5.6 * scale, math.sin(angle) * 2.6 * scale), APPLE, M.SmoothPlastic, false)
	end
end

-- A small orchard: rows of apple trees behind a low wire fence.
local function orchard(folder, cf)
	local m = kit.model(folder, "Orchard")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for row = -1, 1 do
		for column = -2, 2 do
			local spot = onGround(cf, column * 9, 16 + row * 9)
			if spot then
				appleTree(m, spot * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0))
			end
		end
	end
end

-- Post and rail fence along a stretch of field.
local function fence(folder, cf, length)
	local m = kit.model(folder, "FieldFence")
	local step = 6
	local previous
	for x = -length / 2, length / 2, step do
		local spot = onGround(cf, x, 6)
		if spot then
			kit.part(m, "FencePost", Vector3.new(0.5, 3.4, 0.5), spot * CFrame.new(0, 1.5, 0), WOOD, M.Wood, false)
			if previous then
				for _, height in ipairs({ 1.2, 2.4 }) do
					local a = previous.Position + Vector3.new(0, height, 0)
					local b = spot.Position + Vector3.new(0, height, 0)
					local span = (b - a).Magnitude
					kit.part(m, "Rail", Vector3.new(0.25, 0.3, span), CFrame.lookAt((a + b) / 2, b), rgb(130, 100, 70), M.WoodPlanks, false)
				end
			end
			previous = spot
		end
	end
end

-- Allotment gardens: small plots with a tool shed each.
local function allotments(folder, cf)
	local m = kit.model(folder, "Allotments")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for index = -1, 1 do
		local plot = onGround(cf, index * 17, 14)
		if plot then
			kit.part(m, "Soil", Vector3.new(14, 0.4, 16), plot * CFrame.new(0, 0.2, 0), SOIL, M.Ground, false)
			for rowIndex = -2, 2 do
				kit.part(m, "CropRow", Vector3.new(11, 1, 1.2), plot * CFrame.new(0, 0.8, rowIndex * 2.6 + 1), rgb(84, 112, 62), M.Grass, false)
			end
			local shed = plot * CFrame.new(5, 0, 6.5)
			kit.part(m, "Shed", Vector3.new(4.2, 4, 3.6), shed * CFrame.new(0, 2, 0), rgb(120, 100, 76), M.WoodPlanks, true)
			kit.gable(m, 5, 4.4, 1.3, shed * CFrame.new(0, 4, 0), RUST, M.CorrodedMetal)
			for _, corner in ipairs({ Vector3.new(-7, 0, -8), Vector3.new(7, 0, -8), Vector3.new(-7, 0, 8), Vector3.new(7, 0, 8) }) do
				kit.part(m, "PlotPost", Vector3.new(0.4, 2.4, 0.4), plot * CFrame.new(corner + Vector3.new(0, 1.2, 0)), WOOD, M.Wood, false)
			end
		end
	end
end

-- A fenced scrapyard with stripped wrecks, tyre stacks and a shipping container.
local function scrapyard(folder, cf)
	local m = kit.model(folder, "Scrapyard")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local paints = { rgb(120, 60, 50), rgb(86, 100, 110), rgb(150, 140, 110), RUST }
	for index = 0, 4 do
		local wreck = onGround(cf, -18 + index * 9, 20 + (index % 2) * 7)
		if wreck then
			wreck = wreck * CFrame.Angles(0, random:NextNumber(-0.6, 0.6), 0)
			kit.part(m, "WreckBody", Vector3.new(4, 1.8, 8.5), wreck * CFrame.new(0, 1.3, 0), paints[index % #paints + 1], M.CorrodedMetal, true)
			kit.part(m, "WreckCab", Vector3.new(3.4, 1.4, 4), wreck * CFrame.new(0, 2.9, 0.4), paints[(index + 1) % #paints + 1], M.CorrodedMetal, true)
		end
	end
	local container = onGround(cf, 20, 28)
	if container then
		kit.part(m, "Container", Vector3.new(6, 5, 14), container * CFrame.new(0, 2.5, 0), rgb(70, 92, 96), M.CorrodedMetal, true)
	end
	for index = 0, 2 do
		local stack = onGround(cf, -24 + index * 3, 34)
		if stack then
			for level = 0, 2 do
				kit.post(m, "Tyre", 1.4, 3, stack * CFrame.new(0, 0.7 + level * 1.4, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(34, 34, 32), M.Rubber, false)
			end
		end
	end
	for x = -26, 26, 4 do
		for _, z in ipairs({ 12, 42 }) do
			local spot = onGround(cf, x, z)
			if spot then
				kit.part(m, "FencePanel", Vector3.new(4, 4, 0.3), spot * CFrame.new(0, 2, 0), rgb(110, 106, 98), M.CorrodedMetal, true)
			end
		end
	end
	local gate = onGround(cf, 0, 12)
	if gate then
		local board = kit.part(m, "Sign", Vector3.new(12, 2.4, 0.3), gate * CFrame.new(0, 6, 0), rgb(150, 60, 40), M.Metal, false)
		kit.sign(board, "SCRAP METAL", rgb(238, 230, 206))
	end
end

-- Concrete bus shelter with a bench, the kind found on every Soviet-era country road.
local function busShelter(folder, cf)
	local m = kit.model(folder, "BusShelter")
	kit.part(m, "Slab", Vector3.new(7, 0.4, 3.2), cf * CFrame.new(0, 0.2, 0), CONCRETE, M.Concrete, false)
	kit.part(m, "Roof", Vector3.new(7.4, 0.5, 3.6), cf * CFrame.new(0, 4.4, 0), rgb(120, 122, 118), M.Concrete, false)
	kit.part(m, "BackWall", Vector3.new(7, 4, 0.4), cf * CFrame.new(0, 2.2, 1.4), rgb(188, 184, 172), M.Concrete, true)
	kit.part(m, "SideWall", Vector3.new(0.4, 4, 3), cf * CFrame.new(-3.3, 2.2, 0), rgb(188, 184, 172), M.Concrete, true)
	kit.part(m, "Bench", Vector3.new(4.4, 0.4, 1.1), cf * CFrame.new(0.4, 1.4, 0.7), WOOD, M.WoodPlanks, false)
	kit.part(m, "Pole", Vector3.new(0.3, 7, 0.3), cf * CFrame.new(4.2, 3.5, -2), METAL, M.Metal, false)
	local board = kit.part(m, "Sign", Vector3.new(1.6, 1.2, 0.2), cf * CFrame.new(4.2, 7, -2), rgb(210, 180, 40), M.Metal, false)
	kit.sign(board, "BUS", rgb(30, 30, 30))
end

-- A roadside fruit and vegetable stall under a striped awning.
local function stall(folder, cf)
	local m = kit.model(folder, "FruitStall")
	kit.part(m, "Table", Vector3.new(5, 0.4, 2), cf * CFrame.new(0, 2.4, 0), WOOD, M.WoodPlanks, true)
	for _, x in ipairs({ -2.3, 2.3 }) do
		for _, z in ipairs({ -0.9, 0.9 }) do
			kit.part(m, "Leg", Vector3.new(0.3, 2.4, 0.3), cf * CFrame.new(x, 1.2, z), DARK_WOOD, M.Wood, false)
		end
	end
	for index, colour in ipairs({ APPLE, rgb(200, 170, 70), rgb(96, 128, 70), rgb(150, 100, 60) }) do
		kit.part(m, "Crate", Vector3.new(1.0, 0.6, 1.2), cf * CFrame.new(-1.8 + (index - 1) * 1.2, 2.9, 0), colour, M.SmoothPlastic, false)
	end
	for index = 0, 4 do
		kit.part(m, "Awning", Vector3.new(1.2, 0.2, 3), cf * CFrame.new(-2.4 + index * 1.2, 5.6, 0) * CFrame.Angles(0.12, 0, 0),
			if index % 2 == 0 then rgb(176, 70, 58) else rgb(214, 208, 190), M.Fabric, false)
	end
	for _, x in ipairs({ -2.6, 2.6 }) do
		kit.part(m, "AwningPole", Vector3.new(0.25, 5.4, 0.25), cf * CFrame.new(x, 2.7, 1.4), DARK_WOOD, M.Wood, false)
	end
	local board = kit.part(m, "Sign", Vector3.new(3, 0.9, 0.15), cf * CFrame.new(0, 4.6, -1.5), rgb(226, 220, 200), M.WoodPlanks, false)
	kit.sign(board, "APPLES", rgb(130, 40, 34))
end

-- Stacked firewood and a split-log pile beside a farm track.
local function firewood(folder, cf)
	local m = kit.model(folder, "FirewoodShed")
	kit.part(m, "Back", Vector3.new(7, 3.4, 0.3), cf * CFrame.new(0, 1.9, 1.5), DARK_WOOD, M.WoodPlanks, false)
	kit.part(m, "Roof", Vector3.new(7.6, 0.3, 3.6), cf * CFrame.new(0, 3.8, 0) * CFrame.Angles(-0.12, 0, 0), RUST, M.CorrodedMetal, false)
	for _, x in ipairs({ -3.4, 3.4 }) do
		kit.part(m, "Post", Vector3.new(0.4, 3.8, 0.4), cf * CFrame.new(x, 1.9, -1.5), WOOD, M.Wood, false)
	end
	kit.part(m, "Logs", Vector3.new(6.4, 2.6, 2.2), cf * CFrame.new(0, 1.5, 0.3), rgb(150, 112, 74), M.Wood, true)
end

-- ---------------------------------------------------------------- placement

local function scatter(count, offset, radius, slope, builder, preferred)
	local placed = 0
	for _ = 1, count do
		local cf, road = findSpot(offset, radius, slope, preferred)
		if cf then
			builder(cf, road)
			placed += 1
		end
		task.wait()
	end
	return placed
end

function RoadsideLife.build(folder, helpers)
	kit = helpers
	table.clear(roadIds)
	for id in pairs(RoadNetworkData.getAllRoads()) do
		table.insert(roadIds, id)
	end
	table.sort(roadIds)
	local life = Instance.new("Folder")
	life.Name = "RoadsideLife"
	life.Parent = folder

	local counts = {
		shrines = scatter(12, 7, 5, 4, function(cf) shrine(life, cf) end),
		posts = scatter(26, 3, 3, 5, function(cf) kilometrePost(life, cf) end),
		shelters = scatter(9, 5, 7, 3, function(cf) busShelter(life, cf) end),
		stalls = scatter(7, 5, 6, 3, function(cf) stall(life, cf) end),
		orchards = scatter(9, 14, 34, 4, function(cf) orchard(life, cf) end),
		allotments = scatter(6, 18, 30, 3, function(cf) allotments(life, cf) end),
		scrap = scatter(2, 22, 38, 3, function(cf) scrapyard(life, cf) end),
		fences = scatter(34, 6, 16, 5, function(cf) fence(life, cf, 36) end),
		wood = scatter(8, 10, 6, 4, function(cf) firewood(life, cf) end),
	}
	print(string.format(
		"[RoadsideLife] Added %d shrines, %d km posts, %d shelters, %d stalls, %d orchards, %d allotments, %d scrapyards, %d fences, %d wood sheds.",
		counts.shrines, counts.posts, counts.shelters, counts.stalls, counts.orchards, counts.allotments, counts.scrap, counts.fences, counts.wood
	))
end

return table.freeze(RoadsideLife)
