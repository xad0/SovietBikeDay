--!nonstrict
-- Detailed procedural trees and undergrowth. Every tree is unique: tapered, bent trunks, real branches,
-- and crowns built from many differently shaded clumps. "full" trees go beside the roads where the rider sees
-- them close up; "light" trees keep the same look with fewer parts for the deep woods.
-- Heights are in studs: houses are about 20 high, so mature trees are 35 to 70.

local TreeModels = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local GRASS, WOOD, SLATE = Enum.Material.Grass, Enum.Material.Wood, Enum.Material.Slate

local function part(parent, name, size, cf, color, material, collide)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = collide == true or name ~= "Leaves"
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ball(parent, size, cf, color)
	local p = part(parent, "Leaves", size, cf, color, GRASS, false)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A cylinder from point a to point b.
local function limb(parent, a, b, diameter, color, material, collide)
	local length = (b - a).Magnitude
	local p = part(parent, "Limb", Vector3.new(length, diameter, diameter),
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0), color, material or WOOD, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function shade(color, rand, amount)
	local k = 1 + rand:NextNumber(-amount, amount)
	return Color3.new(math.clamp(color.R * k, 0, 1), math.clamp(color.G * k, 0, 1), math.clamp(color.B * k, 0, 1))
end

-- A clump of leaves made of overlapping lumps in slightly different greens.
local function crown(parent, rand, centre, radius, lumps, greens, flatten)
	for i = 1, lumps do
		local direction = Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(-0.5, 1), rand:NextNumber(-1, 1))
		direction = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
		local offset = direction * radius * rand:NextNumber(0.2, 0.75)
		local width = radius * rand:NextNumber(0.9, 1.5)
		local colour = shade(greens[rand:NextInteger(1, #greens)], rand, 0.08)
		ball(parent, Vector3.new(width, width * (flatten or 0.8), width), CFrame.new(centre + offset), colour)
	end
end

-- A trunk climbing through bent points, thinning as it goes. Returns the points along it.
local function trunk(parent, rand, height, base, top, color, bands, bandColor, light)
	local segments = if light then 2 else 4
	local points = { Vector3.zero }
	local bend = Vector3.new(rand:NextNumber(-1, 1), 0, rand:NextNumber(-1, 1)) * height * 0.05
	for i = 1, segments do
		local t = i / segments
		points[i + 1] = Vector3.new(0, height * t, 0) + bend * math.sin(t * math.pi) + Vector3.new(rand:NextNumber(-0.6, 0.6), 0, rand:NextNumber(-0.6, 0.6)) * t
	end
	for i = 1, segments do
		local d0 = base + (top - base) * (i - 1) / segments
		local d1 = base + (top - base) * i / segments
		-- A long cylinder of the average width; overlapping joints hide the steps.
		limb(parent, points[i] - Vector3.new(0, 0.3, 0), points[i + 1] + Vector3.new(0, 0.3, 0), (d0 + d1) / 2, color, WOOD, i == 1)
	end
	if bands then
		for i = 1, bands do
			local y = height * (0.06 + 0.8 * (i - 0.5) / bands)
			local at = Vector3.new(0, y, 0)
			for index = 1, segments do
				if y <= points[index + 1].Y then
					local t = (y - points[index].Y) / math.max(points[index + 1].Y - points[index].Y, 0.01)
					at = points[index]:Lerp(points[index + 1], t)
					break
				end
			end
			local d = base + (top - base) * y / height
			limb(parent, at - Vector3.new(0, 0.18, 0), at + Vector3.new(0, 0.18, 0), d * 1.06, bandColor, WOOD, false)
		end
	end
	return points
end

local function rootFlare(parent, rand, base, color, count)
	for i = 1, count do
		local angle = i * math.pi * 2 / count + rand:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		limb(parent, out * base * 0.25 + Vector3.new(0, base * 0.9, 0), out * base * 1.1 + Vector3.new(0, 0.1, 0), base * 0.42, color, WOOD, false)
	end
end

local BIRCH_GREENS = { rgb(118, 142, 70), rgb(138, 156, 76), rgb(100, 128, 62), rgb(160, 164, 82) }
local PINE_GREENS = { rgb(58, 86, 58), rgb(48, 74, 52), rgb(70, 94, 56) }
local SPRUCE_GREENS = { rgb(38, 66, 52), rgb(46, 76, 58), rgb(32, 58, 48) }
local OAK_GREENS = { rgb(86, 112, 56), rgb(100, 124, 60), rgb(74, 100, 52), rgb(120, 130, 60) }

local builders = {}

builders.Birch = function(parent, rand, full)
	local height = rand:NextNumber(38, 54)
	local base = height * 0.045
	local points = trunk(parent, rand, height, base, base * 0.45, rgb(220, 218, 206), if full then 7 else 0, rgb(46, 44, 40), not full)
	if full then
		rootFlare(parent, rand, base, rgb(200, 198, 186), 3)
	end
	local crownTop = points[#points]
	local limbs = if full then 6 else 3
	for i = 1, limbs do
		local t = 0.45 + 0.5 * i / limbs
		local from = Vector3.new(0, height * t, 0)
		local angle = i * 2.4 + rand:NextNumber(-0.4, 0.4)
		local reach = height * rand:NextNumber(0.12, 0.2) * (1.15 - t * 0.5)
		local to = from + Vector3.new(math.cos(angle) * reach, reach * 0.45, math.sin(angle) * reach)
		if full then
			limb(parent, from, to, base * 0.3, rgb(190, 186, 174), WOOD, false)
		end
		crown(parent, rand, to + Vector3.new(0, height * 0.03, 0), height * rand:NextNumber(0.13, 0.18), if full then 4 else 3, BIRCH_GREENS, 0.75)
	end
	crown(parent, rand, crownTop + Vector3.new(0, height * 0.04, 0), height * 0.17, if full then 5 else 3, BIRCH_GREENS, 0.8)
end

builders.Pine = function(parent, rand, full)
	local height = rand:NextNumber(50, 72)
	local base = height * 0.04
	local points = trunk(parent, rand, height, base, base * 0.4, rgb(104, 70, 48), 0, nil, not full)
	-- Scots pines: orange upper bark and a ragged crown of flat plates high on the trunk
	limb(parent, points[#points] * 0.6 + Vector3.new(0, height * 0.35, 0), points[#points], base * 0.5, rgb(176, 108, 66), WOOD, false)
	if full then
		rootFlare(parent, rand, base, rgb(92, 62, 44), 4)
	end
	local layers = if full then 5 else 3
	for i = 1, layers do
		local t = 0.62 + 0.36 * (i - 1) / layers
		local y = height * t
		local reach = height * (0.2 - 0.12 * (i - 1) / layers) * rand:NextNumber(0.85, 1.15)
		local angle = rand:NextNumber(0, math.pi * 2)
		local centre = Vector3.new(math.cos(angle) * reach * 0.3, y, math.sin(angle) * reach * 0.3)
		if full then
			limb(parent, Vector3.new(0, y - height * 0.03, 0), centre, base * 0.3, rgb(96, 66, 46), WOOD, false)
		end
		crown(parent, rand, centre, reach, if full then 4 else 2, PINE_GREENS, 0.38)
	end
	crown(parent, rand, points[#points] + Vector3.new(0, height * 0.015, 0), height * 0.09, 2, PINE_GREENS, 0.6)
end

builders.Spruce = function(parent, rand, full)
	local height = rand:NextNumber(46, 66)
	local base = height * 0.035
	trunk(parent, rand, height, base, base * 0.3, rgb(92, 66, 50), 0, nil, true)
	local tiers = if full then 11 else 7
	local width = height * 0.3
	for i = 1, tiers do
		local t = (i - 1) / (tiers - 1)
		local y = height * (0.12 + 0.82 * t)
		local radius = width * (1 - t) ^ 0.9 + 1.2
		local colour = SPRUCE_GREENS[(i - 1) % #SPRUCE_GREENS + 1]
		-- Drooping branch tips: a wide flat plate and, in full detail, four lobes pulling it out
		ball(parent, Vector3.new(radius * 2, height * 0.06, radius * 2), CFrame.new(0, y, 0) * CFrame.Angles(0, rand:NextNumber(0, 3), 0), shade(colour, rand, 0.06))
		if full and radius > 3 then
			for lobe = 1, 3 do
				local angle = lobe * 2.1 + i
				ball(parent, Vector3.new(radius * 0.9, height * 0.045, radius * 0.9),
					CFrame.new(math.cos(angle) * radius * 0.62, y - height * 0.025, math.sin(angle) * radius * 0.62), shade(colour, rand, 0.1))
			end
		end
	end
	ball(parent, Vector3.new(2, height * 0.1, 2), CFrame.new(0, height * 0.99, 0), SPRUCE_GREENS[1])
end

builders.Oak = function(parent, rand, full)
	local height = rand:NextNumber(32, 44)
	local base = height * 0.075
	local points = trunk(parent, rand, height * 0.5, base, base * 0.7, rgb(86, 66, 52), 0, nil, not full)
	if full then
		rootFlare(parent, rand, base, rgb(78, 60, 48), 5)
	end
	local limbs = if full then 5 else 3
	for i = 1, limbs do
		local angle = i * math.pi * 2 / limbs + rand:NextNumber(-0.3, 0.3)
		local from = points[#points] - Vector3.new(0, height * rand:NextNumber(0, 0.08), 0)
		local reach = height * rand:NextNumber(0.28, 0.4)
		local to = from + Vector3.new(math.cos(angle) * reach, height * rand:NextNumber(0.12, 0.26), math.sin(angle) * reach)
		limb(parent, from, to, base * 0.5, rgb(82, 63, 50), WOOD, false)
		crown(parent, rand, to + Vector3.new(0, height * 0.06, 0), height * rand:NextNumber(0.24, 0.32), if full then 5 else 3, OAK_GREENS, 0.72)
	end
	crown(parent, rand, points[#points] + Vector3.new(0, height * 0.2, 0), height * 0.32, if full then 5 else 3, OAK_GREENS, 0.72)
end

TreeModels.kinds = { "Birch", "Pine", "Spruce", "Oak" }

-- Builds a tree standing on position. full = the detailed version.
function TreeModels.build(folder, kind, position, rand, full)
	local builder = builders[kind] or builders.Pine
	local m = Instance.new("Model")
	m.Name = kind
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Tree", true)
	local holder = Instance.new("Model")
	builder(holder, rand, full)
	-- Build around the origin, then move the lot into place in one go.
	local turn = CFrame.new(position - Vector3.new(0, 0.4, 0)) * CFrame.Angles(rand:NextNumber(-0.03, 0.03), rand:NextNumber(0, math.pi * 2), rand:NextNumber(-0.03, 0.03))
	for _, child in ipairs(holder:GetChildren()) do
		child.CFrame = turn * child.CFrame
		child.Parent = m
	end
	holder:Destroy()
	m.Parent = folder
	return m
end

-- Small things for the forest floor: shrubs, stumps, fallen logs and mossy rocks.
function TreeModels.undergrowth(folder, position, rand)
	local roll = rand:NextNumber()
	local spin = CFrame.new(position) * CFrame.Angles(0, rand:NextNumber(0, math.pi * 2), 0)
	if roll < 0.5 then
		local greens = { rgb(72, 98, 54), rgb(84, 108, 56), rgb(62, 88, 50) }
		for i = 1, 4 do
			local size = rand:NextNumber(3, 5.5)
			ball(folder, Vector3.new(size, size * 0.7, size), spin * CFrame.new(rand:NextNumber(-2.5, 2.5), size * 0.3, rand:NextNumber(-2.5, 2.5)), shade(greens[i % 3 + 1], rand, 0.1))
		end
	elseif roll < 0.7 then
		local m = limb(folder, position, position + Vector3.new(0, rand:NextNumber(1.6, 3), 0), rand:NextNumber(1.8, 2.8), rgb(112, 84, 58), WOOD, true)
		m.Name = "Stump"
		local height = m.Size.X
		limb(folder, position + Vector3.new(0, height - 0.05, 0), position + Vector3.new(0, height + 0.05, 0), m.Size.Y * 0.85, rgb(196, 160, 112), WOOD, false)
	elseif roll < 0.88 then
		local length = rand:NextNumber(10, 18)
		local a = (spin * CFrame.new(-length / 2, 0.9, 0)).Position
		local b = (spin * CFrame.new(length / 2, 1.2, 0)).Position
		local log = limb(folder, a, b, rand:NextNumber(1.6, 2.4), rgb(98, 72, 52), WOOD, true)
		log.Name = "FallenLog"
	else
		local size = rand:NextNumber(3, 7)
		local rock = part(folder, "Boulder", Vector3.new(size, size * 0.65, size * 0.85), spin * CFrame.new(0, size * 0.2, 0) * CFrame.Angles(rand:NextNumber(-0.2, 0.2), 0, rand:NextNumber(-0.2, 0.2)), rgb(112, 112, 106), SLATE, true)
		local moss = ball(folder, Vector3.new(size * 0.9, size * 0.25, size * 0.8), spin * CFrame.new(0, size * 0.48, 0), rgb(84, 104, 58))
		moss.Name = "Moss"
	end
end

return table.freeze(TreeModels)
