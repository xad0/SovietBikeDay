--!nonstrict
-- Ambient traffic: Soviet-era cars and lorries, and villagers on mopeds, driving back and forth along the roads
-- on the right-hand lane. They are scenery: no collision, no scripts per vehicle. Each is one anchored root part
-- with the rest welded to it, so only one part per vehicle changes position (cheap to replicate). One server
-- loop moves them at 20 Hz.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RoadNetworkData = require(game:GetService("ReplicatedStorage").Shared.World.RoadNetworkData)

local Traffic = {}

local rgb = Color3.fromRGB
local METERS_PER_STUD = 0.28
local STEP_SECONDS = 0.05
local CAR_COUNT, TRUCK_COUNT, RIDER_COUNT = 7, 2, 7
local MIN_ROAD_STUDS = 320

local CAR_COLOURS = { rgb(216, 204, 164), rgb(96, 128, 150), rgb(140, 70, 52), rgb(102, 126, 92), rgb(176, 60, 48), rgb(70, 70, 76), rgb(210, 178, 70) }
local GLASS = rgb(110, 134, 146)
local BLACK = rgb(28, 28, 28)

local function kmhToStuds(kmh)
	return kmh / 3.6 / METERS_PER_STUD
end

-- A vehicle part in local space: front is -Z, ground is y = 0.
local function part(model, name, size, offset, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = offset
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

local function wheel(model, x, y, z, diameter, width)
	-- A cylinder's axis is its X axis, which is exactly across the vehicle
	part(model, "Wheel", Vector3.new(width, diameter, diameter), CFrame.new(x, y, z), BLACK, Enum.Material.Rubber, Enum.PartType.Cylinder)
end

-- Welds everything to `root`, which stays anchored: moving the root moves the whole vehicle.
local function bind(model, root)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant ~= root then
			descendant.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = root
		end
	end
	root.Anchored = true
	model.PrimaryPart = root
end

local function buildCar(random)
	local model = Instance.new("Model")
	model.Name = "TrafficCar"
	local colour = CAR_COLOURS[random:NextInteger(1, #CAR_COLOURS)]
	local root = part(model, "Body", Vector3.new(6, 2.6, 15), CFrame.new(0, 2.5, 0), colour)
	part(model, "Cabin", Vector3.new(5.4, 2.2, 7.4), CFrame.new(0, 4.9, 1.2), colour)
	part(model, "Roof", Vector3.new(5.5, 0.3, 7.5), CFrame.new(0, 6.1, 1.2), colour:Lerp(rgb(255, 255, 255), 0.15))
	part(model, "Windscreen", Vector3.new(5, 1.4, 0.15), CFrame.new(0, 5, -2.55), GLASS, Enum.Material.Glass)
	part(model, "RearWindow", Vector3.new(5, 1.4, 0.15), CFrame.new(0, 5, 4.95), GLASS, Enum.Material.Glass)
	for _, side in ipairs({ -1, 1 }) do
		part(model, "SideWindow", Vector3.new(0.15, 1.4, 6.2), CFrame.new(side * 2.75, 5, 1.2), GLASS, Enum.Material.Glass)
		part(model, "Headlamp", Vector3.new(1.1, 0.8, 0.3), CFrame.new(side * 2.1, 2.9, -7.6), rgb(240, 232, 196), Enum.Material.Glass)
		part(model, "TailLamp", Vector3.new(1.1, 0.7, 0.3), CFrame.new(side * 2.1, 2.9, 7.6), rgb(170, 36, 30), Enum.Material.Glass)
		for _, z in ipairs({ -4.6, 4.6 }) do
			wheel(model, side * 3, 1.6, z, 3.2, 1.2)
		end
	end
	part(model, "Bumper", Vector3.new(6.2, 0.7, 0.6), CFrame.new(0, 1.7, -7.7), rgb(150, 150, 146))
	part(model, "RearBumper", Vector3.new(6.2, 0.7, 0.6), CFrame.new(0, 1.7, 7.7), rgb(150, 150, 146))
	bind(model, root)
	return model, 1.2
end

local function buildTruck(random)
	local model = Instance.new("Model")
	model.Name = "TrafficLorry"
	local cab = CAR_COLOURS[random:NextInteger(1, #CAR_COLOURS)]
	local root = part(model, "Chassis", Vector3.new(5.6, 1.2, 17), CFrame.new(0, 3.2, 0), rgb(48, 52, 50))
	part(model, "Cab", Vector3.new(5.8, 4.6, 5), CFrame.new(0, 6, -5.6), cab)
	part(model, "CabWindow", Vector3.new(5, 1.8, 0.15), CFrame.new(0, 6.8, -8.15), GLASS, Enum.Material.Glass)
	part(model, "Bonnet", Vector3.new(5.4, 1.2, 2.6), CFrame.new(0, 4.4, -9), cab)
	part(model, "Floor", Vector3.new(6, 0.5, 9.5), CFrame.new(0, 4.1, 3.6), rgb(112, 86, 58), Enum.Material.WoodPlanks)
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Board", Vector3.new(0.3, 1.8, 9.5), CFrame.new(side * 2.9, 5.2, 3.6), rgb(122, 94, 62), Enum.Material.WoodPlanks)
		for _, z in ipairs({ -5.4, 5.4 }) do
			wheel(model, side * 2.9, 2, z, 4, 1.4)
		end
		part(model, "Headlamp", Vector3.new(1, 0.8, 0.3), CFrame.new(side * 2, 4.6, -10.4), rgb(240, 232, 196), Enum.Material.Glass)
	end
	part(model, "Tailboard", Vector3.new(6, 1.8, 0.3), CFrame.new(0, 5.2, 8.5), rgb(122, 94, 62), Enum.Material.WoodPlanks)
	part(model, "Sacks", Vector3.new(4, 1.4, 4), CFrame.new(0, 5.1, 3), rgb(176, 160, 118), Enum.Material.Fabric)
	bind(model, root)
	return model, 0.6
end

local function buildRider(random)
	local model = Instance.new("Model")
	model.Name = "TrafficRider"
	local paint = CAR_COLOURS[random:NextInteger(1, #CAR_COLOURS)]
	local root = part(model, "Frame", Vector3.new(0.8, 1.3, 4.6), CFrame.new(0, 2.5, 0.1), paint)
	part(model, "Tank", Vector3.new(1.2, 0.9, 1.8), CFrame.new(0, 3.4, -0.6), paint:Lerp(rgb(255, 255, 255), 0.1))
	part(model, "Seat", Vector3.new(1.1, 0.4, 2.2), CFrame.new(0, 3.3, 1.2), rgb(36, 30, 28), Enum.Material.Leather)
	part(model, "Fork", Vector3.new(0.3, 2.6, 0.3), CFrame.new(0, 2.5, -2.3) * CFrame.Angles(math.rad(-20), 0, 0), rgb(160, 164, 162))
	part(model, "Handlebar", Vector3.new(2.6, 0.25, 0.25), CFrame.new(0, 4.2, -2.7), rgb(160, 164, 162))
	part(model, "Lamp", Vector3.new(0.7, 0.7, 0.5), CFrame.new(0, 3.9, -3), rgb(240, 232, 196), Enum.Material.Glass)
	wheel(model, 0, 1.5, 2.5, 3, 0.8)
	wheel(model, 0, 1.5, -2.8, 3, 0.8)
	-- The rider sits astride, facing forward
	local ok, PeopleModels = pcall(function()
		return require(script.Parent.PeopleModels)
	end)
	if ok then
		pcall(function()
			PeopleModels.person(model, CFrame.new(0, 0.55, 1.1), { random = random, pose = "hold", hat = if random:NextNumber() < 0.5 then "ushanka" else "cap" })
		end)
	end
	bind(model, root)
	return model, 0.4
end

-- Smooth sampled polyline of a road with cumulative length, shared by every vehicle on it.
local function polyline(roadId)
	local road = RoadNetworkData.getRoad(roadId)
	if not road then
		return nil
	end
	local points, lengths, total = {}, {}, 0
	for segment = 1, #road.points - 1 do
		local length = (road.points[segment + 1] - road.points[segment]).Magnitude
		local steps = math.max(1, math.ceil(length / 10))
		for step = (if segment == 1 then 0 else 1), steps do
			local position = RoadNetworkData.evaluateSegment(roadId, segment, step / steps)
			if #points > 0 then
				total += (position - points[#points]).Magnitude
			end
			table.insert(points, position)
			table.insert(lengths, total)
		end
	end
	return { id = roadId, points = points, lengths = lengths, total = total, width = road.width }
end

local function sample(line, s)
	s = math.clamp(s, 0, line.total)
	local lo, hi = 1, #line.lengths
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if line.lengths[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local span = line.lengths[hi] - line.lengths[lo]
	local t = if span > 0 then (s - line.lengths[lo]) / span else 0
	return line.points[lo]:Lerp(line.points[hi], t)
end

function Traffic.start()
	local random = Random.new(2026)
	local folder = Workspace:FindFirstChild("TrafficNPCs")
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "TrafficNPCs"
	folder.Parent = Workspace

	local lines = {}
	for id in pairs(RoadNetworkData.getAllRoads()) do
		local line = polyline(id)
		if line and line.total >= MIN_ROAD_STUDS then
			table.insert(lines, line)
		end
	end
	table.sort(lines, function(a, b)
		return a.total > b.total
	end)
	if #lines == 0 then
		return
	end

	local vehicles = {}
	local function add(build, kmhLow, kmhHigh)
		local line = lines[(#vehicles % #lines) + 1]
		local model, lift = build(random)
		local dir = if random:NextNumber() < 0.5 then 1 else -1
		model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		model.Parent = folder
		-- On a dual carriageway the outer lane is for the faster traffic; on a normal road there is one lane
		local lane = if line.width >= 30 then (if random:NextNumber() < 0.5 then 0.16 else 0.39) else 0.22
		table.insert(vehicles, {
			model = model, root = model.PrimaryPart, line = line, lift = lift, dir = dir, lane = lane,
			s = random:NextNumber(0, line.total), speed = kmhToStuds(random:NextNumber(kmhLow, kmhHigh) * (if lane > 0.3 then 1.45 elseif lane < 0.2 then 1.25 else 1)),
		})
	end
	for _ = 1, CAR_COUNT do add(buildCar, 40, 65) end
	for _ = 1, TRUCK_COUNT do add(buildTruck, 28, 45) end
	for _ = 1, RIDER_COUNT do add(buildRider, 22, 38) end

	task.spawn(function()
		while true do
			task.wait(STEP_SECONDS)
			-- Nobody on the server means nobody to see them
			if #Players:GetPlayers() == 0 then
				continue
			end
			for _, v in ipairs(vehicles) do
				v.s += v.dir * v.speed * STEP_SECONDS
				if v.s <= 0 or v.s >= v.line.total then
					v.dir = -v.dir
					v.s = math.clamp(v.s, 0, v.line.total)
				end
				local here = sample(v.line, v.s)
				local ahead = sample(v.line, v.s + v.dir * 6)
				local flat = Vector3.new(ahead.X - here.X, 0, ahead.Z - here.Z)
				if flat.Magnitude > 0.01 then
					local forward = flat.Unit
					-- Right-hand traffic: the lane on the driver's right
					local right = forward:Cross(Vector3.yAxis)
					local position = here + right * (v.line.width * v.lane) + Vector3.new(0, v.lift, 0)
					v.root.CFrame = CFrame.lookAt(position, position + forward)
				end
			end
		end
	end)
	print(string.format("[Traffic] %d vehicles on %d roads.", #vehicles, #lines))
end

return table.freeze(Traffic)
