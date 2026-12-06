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
local steel = rgb(78, 80, 78)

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

type Site = { model: Model, frame: CFrame, floorY: number, at: (number, number, number) -> CFrame }

-- Levels a foundation under a building of the given size. `center` is the middle of the building
-- on the ground; `toRoad` is a flat unit vector pointing at the road. Local -Z is the front.
-- Returns nil when the site is not usable (no terrain, or the ground is too steep).
local function prepareSite(parent: Instance, name: string, center: Vector3, toRoad: Vector3, width: number, depth: number): Site?
	local frame = CFrame.lookAt(Vector3.new(center.X, 0, center.Z), Vector3.new(center.X, 0, center.Z) + toRoad)
	local lowest, highest = math.huge, -math.huge
	for _, dx in ipairs({ -width / 2, 0, width / 2 }) do
		for _, dz in ipairs({ -depth / 2, 0, depth / 2 }) do
			local p = frame * Vector3.new(dx, 0, dz)
			local y = groundAt(p.X, p.Z)
			if not y then
				warn(`[SpawnHouse] No terrain under {name}; skipping it.`)
				return nil
			end
			lowest = math.min(lowest, y)
			highest = math.max(highest, y)
		end
	end
	if highest - lowest > 14 then
		warn(string.format("[SpawnHouse] Site of %s too steep (%.1f studs); skipping it.", name, highest - lowest))
		return nil
	end
	local floorY = highest + 0.3
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, floorY + y, z)
	end
	local foundationHeight = floorY - (lowest - 3)
	part(model, "Foundation", Vector3.new(width + 1.2, foundationHeight, depth + 1.2),
		frame * CFrame.new(0, lowest - 3 + foundationHeight / 2, 0), stone, Enum.Material.Concrete)
	return { model = model, frame = frame, floorY = floorY, at = at }
end

function SpawnHouse.build(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local site = prepareSite(parent, "SpawnHouse", center, toRoad, WIDTH, DEPTH)
	if not site then
		return false
	end
	local model, frame, floorY, at = site.model, site.frame, site.floorY, site.at
	part(model, "Floor", Vector3.new(WIDTH, 0.2, DEPTH), at(0, 0.1, 0), rgb(150, 110, 72), Enum.Material.WoodPlanks)

	-- Walls. The front has a doorway; every wall gets a window pane set in a timber frame.
	local sideWidth = (WIDTH - DOOR) / 2
	part(model, "FrontLeft", Vector3.new(sideWidth, HEIGHT, WALL), at(-(DOOR / 2 + sideWidth / 2), HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "FrontRight", Vector3.new(sideWidth, HEIGHT, WALL), at(DOOR / 2 + sideWidth / 2, HEIGHT / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "Lintel", Vector3.new(DOOR, HEIGHT - DOOR_HEIGHT, WALL), at(0, DOOR_HEIGHT + (HEIGHT - DOOR_HEIGHT) / 2, -DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "BackWall", Vector3.new(WIDTH, HEIGHT, WALL), at(0, HEIGHT / 2, DEPTH / 2), plaster, Enum.Material.Plaster)
	part(model, "LeftWall", Vector3.new(WALL, HEIGHT, DEPTH), at(-WIDTH / 2, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
	part(model, "RightWall", Vector3.new(WALL, HEIGHT, DEPTH), at(WIDTH / 2, HEIGHT / 2, 0), plaster, Enum.Material.Plaster)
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


	-- ===== Yard: picket fence with a gate gap, lamp post, mailbox, flower beds and a lean-to =====
	local function onGround(x: number, z: number): Vector3
		local world = frame * Vector3.new(x, 0, z)
		return Vector3.new(world.X, groundAt(world.X, world.Z) or floorY, world.Z)
	end
	local function yardPart(name: string, size: Vector3, x: number, z: number, lift: number, color: Color3, material: Enum.Material, collide: boolean?): Part
		local base = onGround(x, z)
		return part(model, name, size, CFrame.new(base + Vector3.new(0, lift + size.Y / 2, 0)) * frame.Rotation, color, material, collide)
	end
	local YARD_X, YARD_FRONT, YARD_BACK = WIDTH / 2 + 14, -31, DEPTH / 2 + 8
	local function fence(ax: number, az: number, bx: number, bz: number)
		local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local count = math.max(1, math.floor(length / 3))
		for step = 0, count do
			local t = step / count
			yardPart("FencePost", Vector3.new(0.5, 3.4, 0.5), ax + (bx - ax) * t, az + (bz - az) * t, 0, timber, Enum.Material.Wood, false)
		end
		local mid = onGround((ax + bx) / 2, (az + bz) / 2)
		local direction = frame:VectorToWorldSpace(Vector3.new(bx - ax, 0, bz - az))
		for _, lift in ipairs({ 1.0, 2.3 }) do
			part(model, "FenceRail", Vector3.new(0.25, 0.4, length),
				CFrame.lookAt(mid + Vector3.new(0, lift + 0.2, 0), mid + Vector3.new(0, lift + 0.2, 0) + direction), rgb(176, 138, 92), Enum.Material.Wood, false)
		end
	end
	local gate = 7 -- half-width of the opening in the front fence
	fence(-YARD_X, YARD_FRONT, -gate, YARD_FRONT)
	fence(gate, YARD_FRONT, YARD_X, YARD_FRONT)
	fence(-YARD_X, YARD_FRONT, -YARD_X, YARD_BACK)
	fence(YARD_X, YARD_FRONT, YARD_X, YARD_BACK)
	fence(-YARD_X, YARD_BACK, YARD_X, YARD_BACK)

	-- Lamp post at the gate
	yardPart("LampPost", Vector3.new(0.5, 11, 0.5), gate + 1.5, YARD_FRONT, 0, steel, Enum.Material.Metal)
	local lampHead = yardPart("LampHead", Vector3.new(1.4, 1.4, 1.4), gate + 1.5, YARD_FRONT, 11, rgb(255, 224, 160), Enum.Material.Neon, false)
	local lampLight = Instance.new("PointLight")
	lampLight.Range = 36
	lampLight.Brightness = 1.4
	lampLight.Color = lampHead.Color
	lampLight.Shadows = false
	lampLight.Parent = lampHead

	-- Mailbox
	yardPart("MailboxPost", Vector3.new(0.4, 3.2, 0.4), -gate - 2, YARD_FRONT, 0, timber, Enum.Material.Wood, false)
	yardPart("Mailbox", Vector3.new(1.6, 1, 1), -gate - 2, YARD_FRONT, 3.2, rgb(52, 92, 140), Enum.Material.Metal, false)

	-- Flower beds either side of the door, and a stone path from the gate to the step
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (DOOR / 2 + 5)
		yardPart("FlowerBed", Vector3.new(7, 0.8, 2.4), x, -DEPTH / 2 - 2.4, 0, rgb(86, 58, 40), Enum.Material.Ground, false)
		for index = -2, 2 do
			local bloom = yardPart("Flower", Vector3.new(0.7, 0.7, 0.7), x + index * 1.3, -DEPTH / 2 - 2.4, 0.8,
				if (index + side) % 2 == 0 then rgb(214, 70, 70) else rgb(238, 200, 70), Enum.Material.SmoothPlastic, false)
			bloom.Shape = Enum.PartType.Ball
		end
	end
	for step = 0, 4 do
		yardPart("PathStone", Vector3.new(3.4, 0.25, 3), 0, -DEPTH / 2 - 3.5 - step * 3.6, 0, stone, Enum.Material.Cobblestone, false)
	end

	-- Lean-to garage for bikes against the left wall: posts, a sloped roof and a workbench
	local leanX = -WIDTH / 2 - 5
	for _, z in ipairs({ -DEPTH / 2 + 1, DEPTH / 2 - 1 }) do
		part(model, "LeanToPost", Vector3.new(0.7, 8, 0.7), at(leanX - 4, 4, z), timber, Enum.Material.Wood)
	end
	part(model, "LeanToRoof", Vector3.new(9.5, 0.5, DEPTH), at(leanX, 8.4, 0) * CFrame.Angles(0, 0, math.rad(-8)), roofColor, Enum.Material.Slate, false)
	part(model, "LeanToFloor", Vector3.new(8, 0.2, DEPTH - 1), at(leanX, 0.1, 0), rgb(120, 118, 110), Enum.Material.Concrete)
	part(model, "Workbench", Vector3.new(2, 0.4, 6), at(leanX - 3, 3, 0), timber, Enum.Material.Wood)
	part(model, "ToolBoard", Vector3.new(0.3, 3.4, 6), at(-WIDTH / 2 - 0.5, 5.5, 0), rgb(96, 70, 48), Enum.Material.Wood, false)

	-- Porch lamp over the door
	local porch = part(model, "PorchLamp", Vector3.new(0.8, 0.8, 0.8), at(DOOR / 2 + 1.2, DOOR_HEIGHT, -DEPTH / 2 - 0.6), rgb(255, 224, 160), Enum.Material.Neon, false)
	local porchLight = Instance.new("PointLight")
	porchLight.Range = 20
	porchLight.Brightness = 1.1
	porchLight.Color = porch.Color
	porchLight.Shadows = false
	porchLight.Parent = porch

	-- Where the map marks "home"
	Workspace:SetAttribute("HomePosition", Vector3.new(center.X, floorY, center.Z))
	return true
end


-- The spare parts shop: a small brick kiosk with a serving counter. Walking up to the counter shows
-- a prompt; the client opens the Parts Shop screen when it is used.
function SpawnHouse.buildShop(parent: Instance, center: Vector3, toRoad: Vector3): boolean
	local W, D, H = 16, 10, 8.5
	local site = prepareSite(parent, "PartsShopBuilding", center, toRoad, W, D)
	if not site then
		return false
	end
	local model, floorY, at = site.model, site.floorY, site.at
	local brick = rgb(150, 82, 62)
	part(model, "Floor", Vector3.new(W, 0.2, D), at(0, 0.1, 0), rgb(110, 108, 100), Enum.Material.Concrete)

	-- Walls; the front has a wide serving window with the counter in it.
	local window, sill = 9, 3.5
	local frontSide = (W - window) / 2
	part(model, "FrontLeft", Vector3.new(frontSide, H, WALL), at(-(window / 2 + frontSide / 2), H / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontRight", Vector3.new(frontSide, H, WALL), at(window / 2 + frontSide / 2, H / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontBelow", Vector3.new(window, sill, WALL), at(0, sill / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "FrontAbove", Vector3.new(window, H - 7, WALL), at(0, 7 + (H - 7) / 2, -D / 2), brick, Enum.Material.Brick)
	part(model, "BackWall", Vector3.new(W, H, WALL), at(0, H / 2, D / 2), brick, Enum.Material.Brick)
	part(model, "LeftWall", Vector3.new(WALL, H, D), at(-W / 2, H / 2, 0), brick, Enum.Material.Brick)
	part(model, "RightWall", Vector3.new(WALL, H, D), at(W / 2, H / 2, 0), brick, Enum.Material.Brick)
	part(model, "Roof", Vector3.new(W + 2.4, 0.7, D + 4.4), at(0, H + 0.35, -1), rgb(80, 82, 80), Enum.Material.Metal, false)

	-- Counter, shelves and stock
	part(model, "Counter", Vector3.new(window + 1, 0.5, 2), at(0, sill + 0.25, -D / 2 - 0.9), rgb(112, 78, 50), Enum.Material.Wood)
	for _, height in ipairs({ 2, 4.5, 7 }) do
		part(model, "Shelf", Vector3.new(W - 2, 0.3, 1.6), at(0, height, D / 2 - 1.2), rgb(112, 78, 50), Enum.Material.Wood)
		for index = -3, 3 do
			local crate = part(model, "Stock", Vector3.new(1.6, 1.3, 1.1), at(index * 2.1, height + 0.8, D / 2 - 1.2),
				if (index + height) % 2 == 0 then rgb(176, 138, 92) else rgb(70, 96, 128), Enum.Material.Wood, false)
			crate.CanQuery = false
		end
	end
	-- A wheel and a cylinder head on the counter, so the place reads as a parts shop
	local wheel = part(model, "DisplayWheel", Vector3.new(0.7, 3, 3), at(-3, sill + 2, -D / 2 - 1), rgb(30, 30, 30), Enum.Material.Rubber, false)
	wheel.Shape = Enum.PartType.Cylinder
	wheel.CFrame = wheel.CFrame * CFrame.Angles(0, math.rad(90), 0)
	part(model, "DisplayCylinder", Vector3.new(1.6, 1.2, 1.6), at(3, sill + 1.1, -D / 2 - 1), rgb(160, 164, 160), Enum.Material.Metal, false)

	-- Awning and signboard
	part(model, "Awning", Vector3.new(W, 0.3, 4), at(0, 7.6, -D / 2 - 2.4) * CFrame.Angles(math.rad(14), 0, 0), rgb(178, 52, 40), Enum.Material.Fabric, false)
	local board = part(model, "SignBoard", Vector3.new(W - 2, 2.2, 0.4), at(0, H + 2, -D / 2 - 0.3), rgb(32, 44, 34), Enum.Material.Wood, false)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "SPARE PARTS"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = rgb(236, 226, 196)
	label.Parent = gui
	local lampGlow = part(model, "Lamp", Vector3.new(1, 1, 1), at(0, 5.5, 0), rgb(255, 224, 160), Enum.Material.Neon, false)
	local light = Instance.new("PointLight")
	light.Range = 24
	light.Brightness = 1.2
	light.Color = lampGlow.Color
	light.Shadows = false
	light.Parent = lampGlow

	-- The counter prompt; the Parts Shop screen opens on the client when it is used.
	local anchor = part(model, "ShopPromptAnchor", Vector3.new(1, 1, 1), at(0, sill + 2, -D / 2 - 1.5), rgb(255, 255, 255), Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	anchor.CanQuery = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PartsShopPrompt"
	prompt.ActionText = "Open parts shop"
	prompt.ObjectText = "Spare parts"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	Workspace:SetAttribute("ShopPosition", Vector3.new(center.X, floorY, center.Z))
	return true
end

return table.freeze(SpawnHouse)
