--!nonstrict
-- Blocky villagers for the bike market: vendors behind their stalls and shoppers in the lot.
-- Pure decoration (no collision, no scripts). `cf` is where the feet are; the person faces its -Z.

local PeopleModels = {}

local rgb = Color3.fromRGB

local COATS = { rgb(86, 98, 82), rgb(110, 84, 62), rgb(70, 84, 108), rgb(120, 70, 62), rgb(92, 92, 96), rgb(140, 122, 80) }
local TROUSERS = { rgb(52, 52, 58), rgb(70, 60, 50), rgb(46, 58, 74), rgb(84, 84, 80) }
local SKIN = { rgb(236, 190, 150), rgb(222, 170, 130), rgb(198, 146, 108), rgb(244, 206, 172) }
local HAIR = { rgb(60, 44, 32), rgb(110, 80, 50), rgb(150, 140, 120), rgb(30, 28, 28) }
local SCARVES = { rgb(176, 52, 44), rgb(60, 100, 140), rgb(200, 170, 70), rgb(90, 130, 90) }

local function block(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- opts: random, name (shows above the head), pose ("stand" | "wave" | "hold" | "lean"),
-- hat ("ushanka" | "cap" | "scarf" | "hair"), apron (vendor), bag (shopper), female
function PeopleModels.person(parent, cf, opts)
	opts = opts or {}
	local random = opts.random or Random.new()
	local function pick(list)
		return list[random:NextInteger(1, #list)]
	end
	local coat, trousers, skin = pick(COATS), pick(TROUSERS), pick(SKIN)
	local pose = opts.pose or "stand"
	local model = Instance.new("Model")
	model.Name = opts.name or "Villager"

	for _, side in ipairs({ -1, 1 }) do
		block(model, "Leg", Vector3.new(0.95, 2.3, 1), cf * CFrame.new(side * 0.5, 1.15, 0), trousers, Enum.Material.Fabric)
		block(model, "Boot", Vector3.new(1, 0.5, 1.3), cf * CFrame.new(side * 0.5, 0.25, -0.12), rgb(36, 30, 26), Enum.Material.Leather)
	end
	block(model, "Torso", Vector3.new(2.1, 2.2, 1.1), cf * CFrame.new(0, 3.4, 0), coat, Enum.Material.Fabric)
	if opts.female then
		block(model, "Skirt", Vector3.new(2.3, 1.4, 1.3), cf * CFrame.new(0, 2.2, 0), coat, Enum.Material.Fabric)
	else
		block(model, "CoatSkirt", Vector3.new(2.2, 0.9, 1.2), cf * CFrame.new(0, 2.4, 0), coat, Enum.Material.Fabric)
	end
	block(model, "Belt", Vector3.new(2.15, 0.25, 1.15), cf * CFrame.new(0, 2.9, 0), rgb(44, 34, 28), Enum.Material.Leather)

	-- Arms hang from the shoulder and are posed by rotating about it
	local shoulderY = 4.4
	local function arm(side, rotation)
		local base = cf * CFrame.new(side * 1.5, shoulderY, 0) * rotation
		block(model, "Arm", Vector3.new(0.9, 2.1, 0.95), base * CFrame.new(0, -1, 0), coat, Enum.Material.Fabric)
		block(model, "Hand", Vector3.new(0.8, 0.7, 0.8), base * CFrame.new(0, -2.15, 0), skin)
		return base
	end
	local none = CFrame.new()
	if pose == "wave" then
		arm(-1, none)
		arm(1, CFrame.Angles(0, 0, math.rad(150)))
	elseif pose == "hold" then
		arm(-1, CFrame.Angles(math.rad(70), 0, 0))
		arm(1, CFrame.Angles(math.rad(70), 0, 0))
	elseif pose == "lean" then
		arm(-1, none)
		arm(1, CFrame.Angles(math.rad(55), 0, math.rad(-10)))
	else
		arm(-1, CFrame.Angles(0, 0, math.rad(4)))
		local right = arm(1, CFrame.Angles(0, 0, math.rad(-4)))
		if opts.bag then
			block(model, "Bag", Vector3.new(1.4, 1.5, 0.7), right * CFrame.new(0.3, -2.7, 0), rgb(112, 84, 52), Enum.Material.Fabric)
			block(model, "BagStrap", Vector3.new(0.2, 0.2, 0.2), right * CFrame.new(0.3, -1.9, 0), rgb(60, 44, 30), Enum.Material.Leather)
		end
	end

	-- Head and face
	block(model, "Head", Vector3.new(1.4, 1.4, 1.4), cf * CFrame.new(0, 5.6, 0), skin)
	for _, side in ipairs({ -1, 1 }) do
		block(model, "Eye", Vector3.new(0.2, 0.22, 0.1), cf * CFrame.new(side * 0.32, 5.72, -0.72), rgb(30, 30, 34))
	end
	block(model, "Mouth", Vector3.new(0.5, 0.1, 0.1), cf * CFrame.new(0, 5.32, -0.72), rgb(150, 80, 70))
	block(model, "Nose", Vector3.new(0.22, 0.3, 0.2), cf * CFrame.new(0, 5.55, -0.78), skin:Lerp(rgb(200, 120, 100), 0.25))

	local hat = opts.hat or pick({ "ushanka", "cap", "hair" })
	if hat == "ushanka" then
		local fur = rgb(96, 82, 70)
		block(model, "Ushanka", Vector3.new(1.65, 0.7, 1.65), cf * CFrame.new(0, 6.4, 0), fur, Enum.Material.Fabric)
		for _, side in ipairs({ -1, 1 }) do
			block(model, "EarFlap", Vector3.new(0.25, 0.8, 0.6), cf * CFrame.new(side * 0.85, 5.95, 0.1), fur, Enum.Material.Fabric)
		end
	elseif hat == "cap" then
		local cloth = pick({ rgb(76, 80, 72), rgb(60, 66, 84), rgb(110, 92, 70) })
		block(model, "Cap", Vector3.new(1.6, 0.45, 1.6), cf * CFrame.new(0, 6.35, 0), cloth, Enum.Material.Fabric)
		block(model, "Visor", Vector3.new(1.3, 0.12, 0.6), cf * CFrame.new(0, 6.15, -0.95), cloth, Enum.Material.Fabric)
	elseif hat == "scarf" then
		local cloth = pick(SCARVES)
		block(model, "Headscarf", Vector3.new(1.6, 0.8, 1.6), cf * CFrame.new(0, 6.25, 0.05), cloth, Enum.Material.Fabric)
		block(model, "ScarfTail", Vector3.new(1.0, 0.9, 0.3), cf * CFrame.new(0, 5.55, 0.8), cloth, Enum.Material.Fabric)
	else
		block(model, "Hair", Vector3.new(1.5, 0.5, 1.5), cf * CFrame.new(0, 6.3, 0.05), pick(HAIR), Enum.Material.Fabric)
		block(model, "HairBack", Vector3.new(1.5, 1.0, 0.4), cf * CFrame.new(0, 5.8, 0.65), pick(HAIR), Enum.Material.Fabric)
	end

	if opts.apron then
		block(model, "Apron", Vector3.new(1.8, 2.1, 0.12), cf * CFrame.new(0, 3.0, -0.6), rgb(212, 204, 184), Enum.Material.Fabric)
	end

	if opts.name then
		local anchor = model:FindFirstChild("Head")
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(110, 22)
		gui.StudsOffset = Vector3.new(0, 2.4, 0)
		gui.MaxDistance = 55
		gui.Adornee = anchor
		gui.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = opts.name
		label.Font = Enum.Font.GothamBold
		label.TextSize = 14
		label.TextColor3 = rgb(244, 234, 210)
		label.TextStrokeTransparency = 0.4
		label.Parent = gui
	end

	-- Streams in whole (so the client can animate it as one piece) and is tagged for the client's idle animation
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Phase", random:NextNumber(0, 6.28))
	game:GetService("CollectionService"):AddTag(model, "Villager")
	model.Parent = parent
	return model
end

return table.freeze(PeopleModels)
