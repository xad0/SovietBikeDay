--!nonstrict
-- Detailed procedural trees and undergrowth. Every tree is unique: tapered, bent trunks, real branches,
-- and crowns built from many differently shaded clumps. "full" trees go beside the roads where the rider sees
-- them close up; "light" trees keep the same look with fewer parts for the deep woods.
-- Heights are in studs: houses are about 20 high, so mature trees are 35 to 70.

local TreeModels = {}

local TreeMeshes = require(script.Parent.TreeMeshes)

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

-- One leaf card: a thin flat plate. Many of these at random tilts read as real foliage from the road,
-- where a plain sphere reads as a green balloon.
local function leaf(parent, cf, width, length, color)
	local p = part(parent, "Leaves", Vector3.new(width, 0.08, length), cf, color, GRASS, false)
	p.CastShadow = false
	return p
end

-- A clump of foliage: a dark, shaded core for depth, then leaf cards scattered over a flattened shell
-- and tilted every which way, each in a slightly different green.
local function crown(parent, rand, centre, radius, lumps, greens, flatten, leafSize)
	flatten = flatten or 0.8
	leafSize = leafSize or 1
	-- Dark inner mass so gaps between the cards are not see-through
	local core = shade(greens[1], rand, 0.05)
	core = Color3.new(core.R * 0.62, core.G * 0.62, core.B * 0.62)
	ball(parent, Vector3.new(radius * 1.3, radius * 1.3 * flatten, radius * 1.3), CFrame.new(centre), core)
	local cards = lumps * 5
	for _ = 1, cards do
		local direction = Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(-0.45, 1), rand:NextNumber(-1, 1))
		direction = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
		local offset = Vector3.new(direction.X, direction.Y * flatten, direction.Z) * radius * rand:NextNumber(0.55, 1.0)
		local colour = shade(greens[rand:NextInteger(1, #greens)], rand, 0.1)
		-- Upper cards catch more light
		local lift = 1 + 0.12 * math.max(direction.Y, 0)
		colour = Color3.new(math.min(colour.R * lift, 1), math.min(colour.G * lift, 1), math.min(colour.B * lift, 1))
		local frame = CFrame.new(centre + offset) * CFrame.Angles(rand:NextNumber(-1.2, 1.2), rand:NextNumber(0, math.pi * 2), rand:NextNumber(-1.2, 1.2))
		leaf(parent, frame, rand:NextNumber(1.4, 2.3) * leafSize, rand:NextNumber(1.8, 3) * leafSize, colour)
	end
end

-- A branch that forks into twigs, each ending near the point where a foliage clump will sit.
local function twigs(parent, rand, from, to, diameter, color, count)
	limb(parent, from, to, diameter, color, WOOD, false)
	for _ = 1, count do
		local t = rand:NextNumber(0.45, 0.95)
		local start = from:Lerp(to, t)
		local spread = Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(0.1, 0.8), rand:NextNumber(-1, 1)) * (to - from).Magnitude * 0.35
		limb(parent, start, start + spread, diameter * 0.45, color, WOOD, false)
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
			twigs(parent, rand, from, to, base * 0.3, rgb(190, 186, 174), 3)
		end
		crown(parent, rand, to + Vector3.new(0, height * 0.03, 0), height * rand:NextNumber(0.13, 0.18), if full then 3 else 2, BIRCH_GREENS, 0.75, 0.9)
	end
	crown(parent, rand, crownTop + Vector3.new(0, height * 0.04, 0), height * 0.17, if full then 3 else 2, BIRCH_GREENS, 0.8, 0.9)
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
		crown(parent, rand, centre, reach, if full then 3 else 2, PINE_GREENS, 0.38, 0.8)
	end
	crown(parent, rand, points[#points] + Vector3.new(0, height * 0.015, 0), height * 0.09, 1, PINE_GREENS, 0.6, 0.8)
end

builders.Spruce = function(parent, rand, full)
	local height = rand:NextNumber(46, 66)
	local base = height * 0.035
	trunk(parent, rand, height, base, base * 0.3, rgb(92, 66, 50), 0, nil, true)
	local tiers = if full then 15 else 9
	local width = height * 0.125
	for i = 1, tiers do
		local t = (i - 1) / (tiers - 1)
		local y = height * (0.12 + 0.82 * t)
		local radius = width * (1 - t) ^ 0.95 + 0.8
		local colour = SPRUCE_GREENS[(i - 1) % #SPRUCE_GREENS + 1]
		-- A dark disc for the whorl, then sprigs fanning outward and drooping at the tips
		ball(parent, Vector3.new(radius * 1.2, height * 0.04, radius * 1.2), CFrame.new(0, y, 0), shade(colour, rand, 0.05))
		local sprigs = if full then 7 else 4
		for k = 1, sprigs do
			local angle = (k / sprigs) * math.pi * 2 + rand:NextNumber(-0.3, 0.3) + i
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local tip = out * radius + Vector3.new(0, -height * 0.035, 0)
			if full and radius > 2.5 then
				limb(parent, Vector3.new(0, y, 0), tip, math.max(0.12, radius * 0.05), rgb(80, 58, 44), WOOD, false)
			end
			local frame = CFrame.lookAt(Vector3.new(0, y, 0) + out * radius * 0.55 + Vector3.new(0, -height * 0.015, 0), tip) * CFrame.Angles(0, 0, rand:NextNumber(-0.3, 0.3))
			leaf(parent, frame * CFrame.new(0, 0, -radius * 0.3), radius * 0.75 + 0.8, radius * 0.9 + 1.2, shade(colour, rand, 0.1))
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
		twigs(parent, rand, from, to, base * 0.5, rgb(82, 63, 50), if full then 4 else 2)
		crown(parent, rand, to + Vector3.new(0, height * 0.06, 0), height * rand:NextNumber(0.24, 0.32), if full then 4 else 2, OAK_GREENS, 0.72, 1.25)
	end
	crown(parent, rand, points[#points] + Vector3.new(0, height * 0.2, 0), height * 0.32, if full then 4 else 2, OAK_GREENS, 0.72, 1.25)
end

-- Orchard tree: short, wide and gnarled, with red apples hanging in the foliage.
builders.Apple = function(parent, rand, full)
	local height = rand:NextNumber(12, 16)
	local base = height * 0.09
	local points = trunk(parent, rand, height * 0.55, base, base * 0.7, rgb(88, 68, 54), 0, nil, not full)
	local APPLE_GREENS = { rgb(96, 124, 62), rgb(110, 134, 66), rgb(84, 110, 56) }
	for i = 1, 4 do
		local angle = i * math.pi / 2 + rand:NextNumber(-0.4, 0.4)
		local from = points[#points] - Vector3.new(0, height * 0.1, 0)
		local to = from + Vector3.new(math.cos(angle) * height * 0.3, height * 0.18, math.sin(angle) * height * 0.3)
		twigs(parent, rand, from, to, base * 0.45, rgb(84, 64, 50), 2)
		crown(parent, rand, to + Vector3.new(0, height * 0.06, 0), height * 0.26, 2, APPLE_GREENS, 0.75, 0.7)
	end
	crown(parent, rand, points[#points] + Vector3.new(0, height * 0.18, 0), height * 0.28, 2, APPLE_GREENS, 0.75, 0.7)
	if full then
		for _ = 1, 7 do
			local direction = Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(-0.2, 0.6), rand:NextNumber(-1, 1)).Unit
			ball(parent, Vector3.new(0.75, 0.75, 0.75), CFrame.new(points[#points] + Vector3.new(0, height * 0.2, 0) + direction * height * 0.3), rgb(186, 56, 44))
		end
	end
end

TreeModels.kinds = { "Birch", "Pine", "Spruce", "Oak" }

-- A bush of leaf cards on a few thin stems, for verges and the forest floor.
function TreeModels.shrub(folder, position, rand, scale)
	scale = scale or 1
	local holder = Instance.new("Model")
	local greens = { rgb(72, 98, 54), rgb(84, 108, 56), rgb(62, 88, 50), rgb(96, 118, 60) }
	for _ = 1, 3 do
		local top = Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(1.4, 2.4), rand:NextNumber(-1, 1)) * scale
		limb(holder, Vector3.zero, top, 0.2 * scale, rgb(84, 66, 50), WOOD, false)
	end
	crown(holder, rand, Vector3.new(0, 1.6 * scale, 0), 2.1 * scale, 2, greens, 0.7, 0.65)
	local turn = CFrame.new(position - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rand:NextNumber(0, math.pi * 2), 0)
	local m = Instance.new("Model")
	m.Name = "Shrub"
	for _, child in ipairs(holder:GetChildren()) do
		child.CFrame = turn * child.CFrame
		child.Parent = m
	end
	holder:Destroy()
	m.Parent = folder
	return m
end

-- Builds a tree standing on position. full = the detailed version.
function TreeModels.build(folder, kind, position, rand, full)
	-- Detailed trees use the high-resolution meshes when the mesh API is available (see TreeMeshes).
	if full and kind ~= "Apple" and TreeMeshes.isReady() then
		local ok, meshTree = pcall(TreeMeshes.place, folder, kind, position, rand)
		if ok and meshTree then
			return meshTree
		end
	end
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
		TreeModels.shrub(folder, position, rand, rand:NextNumber(0.9, 1.5))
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

-- Trees are scenery: if one ever errors, skip that tree (and say so once) instead of stopping the whole world build.
local warned = false
for _, name in ipairs({ "build", "shrub", "undergrowth" }) do
	local original = TreeModels[name]
	TreeModels[name] = function(...)
		local ok, result = pcall(original, ...)
		if not ok then
			if not warned then
				warned = true
				warn("[TreeModels] " .. name .. " failed: " .. tostring(result))
			end
			return nil
		end
		return result
	end
end

return table.freeze(TreeModels)
