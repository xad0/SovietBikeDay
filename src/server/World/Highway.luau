--!nonstrict
-- Roadside furniture for the southern highway (R16): a concrete median barrier, steel guard rails with posts,
-- twin-arm street lamps along the median, and green overhead gantry signs. Built after the road has been
-- carved into the terrain, so it follows the road surface. Everything is anchored and collidable.

local Workspace = game:GetService("Workspace")
local RoadNetworkData = require(game:GetService("ReplicatedStorage").Shared.World.RoadNetworkData)

local Highway = {}

local ROAD_ID = "R16"
local STEP = 16 -- studs between samples
local LAMP_EVERY = 4 -- samples between lamps (64 studs)
local SLIP_JUNCTION = Vector3.new(200, 0, 4330) -- the slip road joins here: leave the rails open
local JUNCTION_GAP = 80
local rgb = Color3.fromRGB

local function part(folder, name, size, cf, color, material, collide)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.CanCollide = collide ~= false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function signBoard(folder, cf, width, lines)
	local board = part(folder, "SignBoard", Vector3.new(width, 6.5, 0.5), cf, rgb(24, 96, 62), Enum.Material.SmoothPlastic, false)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(width * 40, 260)
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = lines
		label.TextColor3 = rgb(246, 246, 238)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = gui
	end
end

function Highway.build()
	local road = RoadNetworkData.getRoad(ROAD_ID)
	if not road then
		return
	end
	local old = Workspace:FindFirstChild("PamiskeHighway")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "PamiskeHighway"
	folder.Parent = Workspace

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true

	-- Sample the road centre line and drop each sample onto the carved surface
	local samples = {}
	for segment = 1, #road.points - 1 do
		local length = (road.points[segment + 1] - road.points[segment]).Magnitude
		local steps = math.max(1, math.ceil(length / STEP))
		for step = (if segment == 1 then 0 else 1), steps do
			local position = RoadNetworkData.evaluateSegment(ROAD_ID, segment, step / steps)
			local hit = Workspace:Raycast(Vector3.new(position.X, 512, position.Z), Vector3.new(0, -1024, 0), params)
			table.insert(samples, Vector3.new(position.X, if hit then hit.Position.Y else position.Y, position.Z))
		end
		if segment % 2 == 0 then
			task.wait()
		end
	end

	local halfWidth = road.width / 2
	local railX = halfWidth + 4.5
	local built = 0
	for index = 1, #samples - 1 do
		local a, b = samples[index], samples[index + 1]
		local delta = b - a
		local length = delta.Magnitude
		if length > 0.5 then
			local look = delta.Unit
			local right = look:Cross(Vector3.yAxis).Unit
			local up = right:Cross(look).Unit
			local frame = CFrame.fromMatrix((a + b) / 2, right, up, -look)
			-- Concrete median barrier
			part(folder, "MedianBarrier", Vector3.new(1.8, 2.6, length + 0.3), frame * CFrame.new(0, 1.5, 0), rgb(168, 166, 158), Enum.Material.Concrete)
			local flat = Vector3.new(a.X - SLIP_JUNCTION.X, 0, a.Z - SLIP_JUNCTION.Z).Magnitude
			if flat > JUNCTION_GAP then
				for _, side in ipairs({ -1, 1 }) do
					-- Guard rail: a W-beam on posts
					part(folder, "GuardRail", Vector3.new(0.35, 0.9, length + 0.2), frame * CFrame.new(side * railX, 1.3, 0), rgb(176, 180, 178))
					if index % 2 == 0 then
						part(folder, "RailPost", Vector3.new(0.5, 1.9, 0.5), frame * CFrame.new(side * railX, 0.9, 0), rgb(90, 92, 90))
					end
				end
			end
			-- Twin-arm street lamps on the median
			if index % LAMP_EVERY == 0 then
				part(folder, "LampPole", Vector3.new(0.7, 18, 0.7), frame * CFrame.new(0, 10, 0), rgb(96, 98, 96))
				for _, side in ipairs({ -1, 1 }) do
					part(folder, "LampArm", Vector3.new(7, 0.4, 0.4), frame * CFrame.new(side * 3.5, 18.8, 0), rgb(96, 98, 96), Enum.Material.Metal, false)
					part(folder, "LampHead", Vector3.new(2.4, 0.5, 1.2), frame * CFrame.new(side * 7, 18.4, 0), rgb(255, 226, 160), Enum.Material.Neon, false)
				end
			end
			built += 1
		end
		if index % 60 == 0 then
			task.wait()
		end
	end

	-- Overhead gantry signs
	local signs = {
		{ 0.1, "VILNIUS 87  >>\nPAMISKE 12" },
		{ 0.42, "PAMISKE  >\nVILNIUS 87" },
		{ 0.75, "KAUNAS 130\nSLIP ROAD >" },
	}
	for _, sign in ipairs(signs) do
		local index = math.clamp(math.floor(#samples * sign[1]), 2, #samples - 1)
		local a, b = samples[index], samples[index + 1]
		local look = (b - a).Unit
		local right = look:Cross(Vector3.yAxis).Unit
		local up = right:Cross(look).Unit
		local frame = CFrame.fromMatrix(a, right, up, -look)
		for _, side in ipairs({ -1, 1 }) do
			part(folder, "GantryPost", Vector3.new(1.4, 24, 1.4), frame * CFrame.new(side * (halfWidth + 6), 12, 0), rgb(120, 124, 122))
		end
		part(folder, "GantryBeam", Vector3.new(road.width + 14, 1.6, 1.6), frame * CFrame.new(0, 24, 0), rgb(120, 124, 122))
		signBoard(folder, frame * CFrame.new(-halfWidth * 0.5, 20.5, 0.9), 18, sign[2])
		signBoard(folder, frame * CFrame.new(halfWidth * 0.5, 20.5, 0.9), 18, "HIGHWAY\nM-6")
	end
	print(string.format("[Highway] Built %d sections of barrier, rails and lamps.", built))
end

return table.freeze(Highway)
