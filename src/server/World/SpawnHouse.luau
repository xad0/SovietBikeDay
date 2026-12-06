--!strict
-- The player's house beside the spawn pad: a small village cottage on a levelled foundation,
-- facing the road, with the garage yard in front of it.

local Workspace = game:GetService("Workspace")

local SpawnHouse = {}

local WIDTH = 20 -- along the road
local DEPTH = 14 -- away from the road
local WALL = 0.8
local HEIGHT = 9
local DOOR = 4
local DOOR_HEIGHT = 7
local ROOF_RISE = 4

local rgb = Color3.fromRGB
local plaster = rgb(214, 196, 150)
local timber = rgb(112, 78, 50)
local roofColor = rgb(138, 62, 44)
local stone = rgb(128, 124, 116)

local function groundAt(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 1000, z), Vector3.new(0, -2000, 0), params)
	return if hit then hit.Position.Y else nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- `center` is the middle of the house on the ground; `toRoad` is a flat unit vector pointing at the road.
-- Returns false when the site is not usable (no terrain, or the ground is too steep).
function SpawnHouse.build(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local frame = CFrame.lookAt(Vector3.new(center.X, 0, center.Z), Vector3.new(center.X, 0, center.Z) + toRoad)
	-- Local -Z is the front (road side), +X is to the right when facing the road.

	local lowest, highest = math.huge, -math.huge
	for _, dx in ipairs({ -WIDTH / 2, 0, WIDTH / 2 }) do
		for _, dz in ipairs({ -DEPTH / 2, 0, DEPTH / 2 }) do
			local p = frame * Vector3.new(dx, 0, dz)
			local y = groundAt(p.X, p.Z)
			if not y then
				warn("[SpawnHouse] No terrain under the house site; skipping the house.")
				return false
			end
			lowest = math.min(lowest, y)
			highest = math.max(highest, y)
		end
	end
	if highest - lowest > 14 then
		warn(string.format("[SpawnHouse] Site too steep (%.1f studs); skipping the house.", highest - lowest))
		return false
	end

	local floorY = highest + 0.3
	local model = Instance.new("Model")
	model.Name = "SpawnHouse"
	model.Parent = parent

	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, floorY + y, z)
	end

	-- Foundation reaching down to the lowest corner, so the house never hangs in the air.
	local foundationHeight = floorY - (lowest - 3)
	part(model, "Foundation", Vector3.new(WIDTH + 1.2, foundationHeight, DEPTH + 1.2),
		frame * CFrame.new(0, lowest - 3 + foundationHeight / 2, 0), stone, Enum.Material.Concrete)
	part(model, "Floor", Vector3.new(WIDTH, 0.2, DEPTH), at(0, 0.1, 0), rgb(150, 110, 72), Enum.Material.WoodPlanks)

	-- Walls. The front has a doorway; every wall gets a window pane set in a timber frame.
	local sideWidth = (WIDTH - DOOR) / 2
	part(model, "FrontLeft", Vector3.new(sideWidth, HEIGHT, WALL), at(-(DOOR / 2 + sideWidth / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "FrontRight", Vector3.new(sideWidth, HEIGHT, WALL), at(DOOR / 2 + sideWidth / 2, HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "Lintel", Vector3.new(DOOR, HEIGHT - DOOR_HEIGHT, WALL), at(0, DOOR_HEIGHT + (HEIGHT - DOOR_HEIGHT) / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "BackWall", Vector3.new(WIDTH, HEIGHT, WALL), at(0, HEIGHT / 2, DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "LeftWall", Vector3.new(WALL, HEIGHT, DEPTH), at(-WIDTH / 2, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
	part(model, "RightWall", Vector3.new(WALL, HEIGHT, DEPTH), at(WIDTH / 2, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
	-- Timber corner posts and a plinth
	for _, x in ipairs({ -WIDTH / 2, WIDTH / 2 }) do
		for _, z in ipairs({ -DEPTH / 2, DEPTH / 2 }) do
			part(model, "CornerPost", Vector3.new(1.2, HEIGHT, 1.2), at(x, HEIGHT / 2, z), timber, Enum.Material.Wood)
		end
	end

	local function window(x: number, z: number, onFront: boolean)
		local size = if onFront then Vector3.new(3.4, 3, 0.3) else Vector3.new(0.3, 3, 3.4)
		local frameSize = if onFront then Vector3.new(4.2, 3.8, 0.2) else Vector3.new(0.2, 3.8, 4.2)
		local outward = if onFront then -1 else (if x < 0 then -1 else 1)
		local ox = if onFront then 0 else outward * 0.45
		local oz = if onFront then outward * 0.45 else 0
		part(model, "WindowFrame", frameSize, at(x + ox, 5, z + oz), timber, Enum.Material.Wood, false)
		local glass = part(model, "WindowGlass", size, at(x + ox * 1.2, 5, z + oz * 1.2), rgb(190, 220, 232), Enum.Material.Glass, false)
		glass.Transparency = 0.45
	end
	window(-6.5, -DEPTH / 2, true)
	window(6.5, -DEPTH / 2, true)
	window(-WIDTH / 2, 0, false)
	window(WIDTH / 2, 0, false)

	-- Door left open, with a stone step and a name board above it.
	part(model, "Step", Vector3.new(DOOR + 2, 0.6, 2.4), at(0, 0.3 - 0.3, -DEPTH / 2 - 1.5), stone, Enum.Material.Concrete)
	local board = part(model, "NameBoard", Vector3.new(6, 1.4, 0.3), at(0, HEIGHT + 0.2 - 0.6, -DEPTH / 2 - 0.5), timber, Enum.Material.Wood, false)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "NAMAI"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = rgb(236, 226, 196)
	label.Parent = gui

	-- Gabled roof: two sloped panels along the ridge and a stepped gable fill at each end.
	local run = DEPTH / 2 + 1.2
	local slope = math.sqrt(run * run + ROOF_RISE * ROOF_RISE)
	local angle = math.atan2(ROOF_RISE, run)
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Roof", Vector3.new(WIDTH + 2.4, 0.6, slope + 0.4),
			at(0, HEIGHT + ROOF_RISE / 2 + 0.3, side * run / 2) * CFrame.Angles(side * angle, 0, 0), roofColor, Enum.Material.Slate, false)
	end
	part(model, "Ridge", Vector3.new(WIDTH + 2.6, 0.5, 0.8), at(0, HEIGHT + ROOF_RISE + 0.5, 0), timber, Enum.Material.Wood, false)
	for step = 0, 3 do
		local depth = DEPTH * (1 - step / 4.4)
		for _, x in ipairs({ -WIDTH / 2, WIDTH / 2 }) do
			part(model, "Gable", Vector3.new(WALL, 1, depth), at(x, HEIGHT + 0.5 + step, 0), plaster, Enum.Material.Plaster, false)
		end
	end
	part(model, "Ceiling", Vector3.new(WIDTH, 0.3, DEPTH), at(0, HEIGHT, 0), rgb(190, 170, 130), Enum.Material.WoodPlanks, false)

	-- Chimney
	part(model, "Chimney", Vector3.new(2.2, ROOF_RISE + 6, 2.2), at(6, HEIGHT + (ROOF_RISE + 6) / 2 - 1, 3), rgb(150, 82, 62), Enum.Material.Brick, false)

	-- A little furniture, so it reads as somewhere to live
	part(model, "Bed", Vector3.new(4, 1.4, 7), at(-7, 0.9, 3), rgb(120, 140, 120), Enum.Material.Fabric)
	part(model, "Pillow", Vector3.new(3, 0.6, 1.4), at(-7, 1.9, 5.8), rgb(230, 224, 210), Enum.Material.Fabric, false)
	part(model, "TableTop", Vector3.new(5, 0.4, 3), at(5, 3, 1), timber, Enum.Material.Wood)
	for _, x in ipairs({ 3, 7 }) do
		for _, z in ipairs({ 0, 2 }) do
			part(model, "TableLeg", Vector3.new(0.4, 2.8, 0.4), at(x, 1.5, z), timber, Enum.Material.Wood, false)
		end
	end
	local lampBulb = part(model, "Lamp", Vector3.new(1, 1, 1), at(0, HEIGHT - 1.2, 0), rgb(255, 224, 160), Enum.Material.Neon, false)
	lampBulb.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 1.2
	light.Color = lampBulb.Color
	light.Shadows = false
	light.Parent = lampBulb

	return true
end

return table.freeze(SpawnHouse)
