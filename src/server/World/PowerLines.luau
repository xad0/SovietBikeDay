--!strict
-- Roadside power lines: tapered concrete poles with steel crossarms, porcelain insulators,
-- braces, number plates, street lamps in the villages, pole transformers and sagging wires.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))

local PowerLines = {}

local SPACING = 78
local ROADS = { "R1", "R2", "R3", "R5", "R7", "R11", "R12" }
local LIT_ROADS: { [string]: boolean } = { R2 = true, R3 = true, R11 = true }
local WIRE_SEGMENTS = 4
-- A pole stands this far beyond the edge of its own road...
local POLE_OFFSET = 10
-- ...and never closer than this to the edge of any road. The roads are cut 4 studs wider than they
-- are drawn, so anything under 4 would stand in the carved bed. Checked offline by
-- scripts/verify_pole_clearance.py, which reads these two numbers.
local KEEP_CLEAR = 8

local rgb = Color3.fromRGB
local concrete = rgb(168, 164, 153)
local darkConcrete = rgb(122, 119, 110)
local steel = rgb(78, 80, 78)
local porcelain = rgb(222, 228, 224)
local wireColor = rgb(32, 32, 34)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 2
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function upright(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function strut(parent: Instance, name: string, from: Vector3, to: Vector3, thickness: number, color: Color3, material: Enum.Material): Part
	return part(parent, name, Vector3.new(thickness, thickness, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), color, material)
end

local CELL = 32
local function roadSamples(): (Vector3) -> boolean
	local cells: { [string]: { { x: number, z: number, limit: number } } } = {}
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		for segment = 1, #road.points - 1 do
			local steps = math.ceil((road.points[segment + 1] - road.points[segment]).Magnitude / 4)
			for step = 0, steps do
				local point = RoadNetworkData.evaluateSegment(id, segment, step / steps)
				local key = `{math.floor(point.X / CELL)},{math.floor(point.Z / CELL)}`
				cells[key] = cells[key] or {}
				table.insert(cells[key], { x = point.X, z = point.Z, limit = road.width / 2 + KEEP_CLEAR })
			end
		end
	end
	return function(spot: Vector3): boolean
		local cx, cz = math.floor(spot.X / CELL), math.floor(spot.Z / CELL)
		for i = cx - 1, cx + 1 do
			for j = cz - 1, cz + 1 do
				for _, s in ipairs(cells[`{i},{j}`] or {}) do
					if (s.x - spot.X) ^ 2 + (s.z - spot.Z) ^ 2 < s.limit ^ 2 then
						return false
					end
				end
			end
		end
		return true
	end
end

local function ground(spot: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(spot.X, 1000, spot.Z), Vector3.new(0, -2000, 0), params)
	return if hit then hit.Position.Y else spot.Y
end

-- Builds one pole. Its frame has X across the line (+X away from the road). Returns wire anchors.
local function pole(parent: Instance, frame: CFrame, number: number, lamp: boolean, transformer: boolean): { Vector3 }
	local model = Instance.new("Model")
	model.Name = `PowerPole_{number}`
	model.Parent = parent

	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end

	part(model, "Footing", Vector3.new(2.4, 1.2, 2.4), at(0, 0.1, 0), darkConcrete, Enum.Material.Concrete, true)
	-- Square reinforced concrete shaft, tapering in steps
	for index, section in ipairs({ { 0, 10, 1.3 }, { 10, 19, 1.1 }, { 19, 28, 0.9 } }) do
		local from, to, width = section[1], section[2], section[3]
		part(model, "Shaft", Vector3.new(width, to - from, width * 0.85), at(0, (from + to) / 2, 0), concrete, Enum.Material.Concrete, index == 1)
	end
	part(model, "Cap", Vector3.new(1.05, 0.25, 0.95), at(0, 28.1, 0), darkConcrete, Enum.Material.Concrete)

	local anchors: { Vector3 } = {}
	for _, arm in ipairs({ { 27.2, 3.1 }, { 24.8, 2.2 } }) do
		local height, reach = arm[1], arm[2]
		part(model, "Crossarm", Vector3.new(reach * 2 + 0.6, 0.3, 0.3), at(0, height, 0.6), steel, Enum.Material.CorrodedMetal)
		part(model, "ArmClamp", Vector3.new(1.35, 0.45, 1.25), at(0, height, 0), steel, Enum.Material.Metal)
		for _, side in ipairs({ -1, 1 }) do
			strut(model, "Brace", at(side * reach * 0.7, height - 0.1, 0.6).Position, at(side * 0.45, height - 1.6, 0.5).Position, 0.16, steel, Enum.Material.Metal)
			local x = side * reach
			upright(model, "Pin", 0.5, 0.14, at(x, height + 0.38, 0.6), steel, Enum.Material.Metal)
			upright(model, "Insulator", 0.28, 0.46, at(x, height + 0.68, 0.6), porcelain, Enum.Material.Glass)
			upright(model, "InsulatorTop", 0.22, 0.3, at(x, height + 0.92, 0.6), porcelain, Enum.Material.Glass)
			table.insert(anchors, at(x, height + 0.82, 0.6).Position)
		end
	end

	local plate = part(model, "NumberPlate", Vector3.new(0.8, 1, 0.08), at(0, 7, -0.6), rgb(224, 190, 60), Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(80, 100)
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.Oswald
	text.TextScaled = true
	text.TextColor3 = rgb(25, 25, 25)
	text.Text = `10 kV\n{number}`
	text.Parent = gui
	gui.Parent = plate

	if lamp then
		-- The lamp reaches back over the road, towards -X.
		strut(model, "LampArm", at(-0.4, 22, 0).Position, at(-3.2, 23, 0).Position, 0.24, steel, Enum.Material.Metal)
		strut(model, "LampArmEnd", at(-3.2, 23, 0).Position, at(-4.6, 23, 0).Position, 0.24, steel, Enum.Material.Metal)
		part(model, "LampHead", Vector3.new(2, 0.55, 0.95), at(-5.2, 22.9, 0), rgb(150, 156, 150), Enum.Material.Metal)
		local glass = part(model, "LampGlass", Vector3.new(1.4, 0.25, 0.7), at(-5.3, 22.52, 0), rgb(255, 224, 160), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 125
		light.Range = 36
		light.Brightness = 1.4
		light.Color = glass.Color
		light.Shadows = false
		light.Parent = glass
	end

	if transformer then
		part(model, "Platform", Vector3.new(3.4, 0.3, 2.6), at(1.8, 17.6, 0), steel, Enum.Material.CorrodedMetal)
		part(model, "TransformerTank", Vector3.new(2.4, 2.8, 1.9), at(2, 19.2, 0), rgb(104, 118, 108), Enum.Material.Metal, true)
		for index = -2, 2 do
			part(model, "CoolingRib", Vector3.new(0.14, 2.3, 2.3), at(2 + index * 0.45, 19.1, 0), rgb(86, 100, 92), Enum.Material.Metal)
		end
		for _, x in ipairs({ 1.3, 2, 2.7 }) do
			upright(model, "Bushing", 0.8, 0.3, at(x, 21, 0), porcelain, Enum.Material.Glass)
			strut(model, "Dropper", at(x, 21.4, 0).Position, at(x * 0.8, 25.6, 0.6).Position, 0.08, wireColor, Enum.Material.Metal)
		end
		strut(model, "PlatformBrace", at(3.2, 17.5, 0).Position, at(0.5, 14.5, 0).Position, 0.22, steel, Enum.Material.Metal)
		part(model, "FuseBox", Vector3.new(0.9, 1.4, 0.5), at(0, 10, -0.75), rgb(96, 100, 96), Enum.Material.CorrodedMetal)
	end
	return anchors
end

local function wire(parent: Instance, a: Vector3, b: Vector3)
	local sag = (b - a).Magnitude * 0.018
	local previous = a
	for index = 1, WIRE_SEGMENTS do
		local t = index / WIRE_SEGMENTS
		local point = a:Lerp(b, t) - Vector3.new(0, 4 * sag * t * (1 - t), 0)
		strut(parent, "Wire", previous, point, 0.09, wireColor, Enum.Material.Metal).CanQuery = false
		previous = point
	end
end

function PowerLines.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "PowerLines"
	folder.Parent = parent
	local isOffRoads = roadSamples()
	local number = 0
	for _, roadId in ipairs(ROADS) do
		local road = RoadNetworkData.getRoad(roadId)
		if not road then
			continue
		end
		local previous: { Vector3 }? = nil
		local travelled = SPACING
		local last: Vector3? = nil
		for segment = 1, #road.points - 1 do
			local steps = math.ceil((road.points[segment + 1] - road.points[segment]).Magnitude / 6)
			for step = 0, steps - 1 do
				local point, tangent = RoadNetworkData.evaluateSegment(roadId, segment, step / steps)
				if last then
					travelled += (point - last).Magnitude
				end
				last = point
				if travelled < SPACING then
					continue
				end
				local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
				local away = Vector3.new(-flat.Z, 0, flat.X)
				local spot = point + away * (road.width / 2 + POLE_OFFSET)
				if not isOffRoads(spot) then
					continue -- a junction: try again a few studs further on
				end
				travelled = 0
				number += 1
				local base = Vector3.new(spot.X, ground(spot), spot.Z)
				local frame = CFrame.fromMatrix(base, away, Vector3.yAxis)
				local anchors = pole(folder, frame, number, LIT_ROADS[roadId] == true, number % 11 == 4)
				if previous and (previous[1] - anchors[1]).Magnitude < SPACING * 2 then
					for index, anchor in ipairs(anchors) do
						wire(folder, previous[index], anchor)
					end
				end
				previous = anchors
				if number % 25 == 0 then
					task.wait()
				end
			end
		end
	end
	print(string.format("[PowerLines] Built %d poles.", number))
end

return table.freeze(PowerLines)
