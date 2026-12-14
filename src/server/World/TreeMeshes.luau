--!nonstrict
-- High-resolution trees built as real meshes with EditableMesh: bark with bumps and root flare, branches that
-- taper, and canopies of lumpy, noise-displaced foliage, all in ONE mesh per tree (vertex colours for bark and leaves).
-- A few variants of each kind are built once, then cloned for every tree, so the cost is paid at start-up only.
--
-- This needs "Allow Mesh / Image APIs" switched on (Studio: Game Settings > Security; published game: Creator
-- Dashboard > Settings). If it is off, or anything here fails, prepare() returns false and the parts-built trees
-- in TreeModels are used instead, so the game never ends up without trees.

local AssetService = game:GetService("AssetService")

local TreeMeshes = {}

local VARIANTS = 3
local prototypes = {} -- kind -> { { part = MeshPart, centre = Vector3, size = Vector3 } }
local ready = false

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Palette per kind: bark, then two or three leaf greens
local KINDS = {
	Birch = { bark = rgb(226, 222, 208), leaves = { rgb(118, 146, 58), rgb(98, 130, 52), rgb(140, 160, 66) } },
	Oak = { bark = rgb(84, 66, 48), leaves = { rgb(62, 98, 44), rgb(78, 112, 50), rgb(52, 86, 40) } },
	Pine = { bark = rgb(138, 92, 58), leaves = { rgb(52, 86, 48), rgb(64, 98, 54) } },
	Spruce = { bark = rgb(78, 60, 46), leaves = { rgb(30, 68, 46), rgb(38, 78, 52), rgb(26, 58, 42) } },
}

---------------------------------------------------------------------------------------------------- builder

local Builder = {}
Builder.__index = Builder

local function newBuilder()
	return setmetatable({
		mesh = AssetService:CreateEditableMesh(),
		position = {}, normal = {}, colour = {},
		lo = Vector3.new(math.huge, math.huge, math.huge), hi = Vector3.new(-math.huge, -math.huge, -math.huge),
	}, Builder)
end

function Builder:vertex(p, color)
	local id = self.mesh:AddVertex(p)
	self.position[id] = p
	self.normal[id] = self.mesh:AddNormal() -- worked out automatically from the faces that share the vertex
	self.colour[id] = self.mesh:AddColor(color, 1)
	self.lo = Vector3.new(math.min(self.lo.X, p.X), math.min(self.lo.Y, p.Y), math.min(self.lo.Z, p.Z))
	self.hi = Vector3.new(math.max(self.hi.X, p.X), math.max(self.hi.Y, p.Y), math.max(self.hi.Z, p.Z))
	return id
end

-- A triangle whose front faces away from `inside`. Roblox draws a face when its corners run counter-clockwise.
function Builder:tri(a, b, c, inside)
	local pa, pb, pc = self.position[a], self.position[b], self.position[c]
	local n = (pb - pa):Cross(pc - pa)
	if n.Magnitude < 1e-6 then
		return
	end
	local centroid = (pa + pb + pc) / 3
	if typeof(inside) == "Vector3" and n:Dot(centroid - inside) < 0 then
		b, c = c, b
	elseif inside == "up" and n.Y < 0 then
		b, c = c, b
	elseif inside == "down" and n.Y > 0 then
		b, c = c, b
	end
	local face = self.mesh:AddTriangle(a, b, c)
	self.mesh:SetFaceNormals(face, { self.normal[a], self.normal[b], self.normal[c] })
	self.mesh:SetFaceColors(face, { self.colour[a], self.colour[b], self.colour[c] })
end

---------------------------------------------------------------------------------------------------- shapes

local function shade(color, k)
	return Color3.new(math.clamp(color.R * k, 0, 1), math.clamp(color.G * k, 0, 1), math.clamp(color.B * k, 0, 1))
end

-- A tapering tube through `points` (Vector3 list) with a radius at each point; returns the rings.
local function tube(b, points, radii, sides, color, rough, seed, darkBase)
	local rings = {}
	for i, p in ipairs(points) do
		local tangent = (points[math.min(i + 1, #points)] - points[math.max(i - 1, 1)]).Unit
		local ref = if math.abs(tangent.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		local right = tangent:Cross(ref).Unit
		local up = right:Cross(tangent).Unit
		local ring = {}
		for s = 1, sides do
			local angle = (s - 1) / sides * math.pi * 2
			local bump = 1 + rough * math.noise(math.cos(angle) * 1.3 + seed, math.sin(angle) * 1.3, i * 0.45)
			local tint = if darkBase and i <= 2 then 0.78 else 1
			ring[s] = b:vertex(p + (right * math.cos(angle) + up * math.sin(angle)) * radii[i] * bump, shade(color, tint * (0.94 + 0.12 * math.noise(s * 0.7, i * 0.3, seed))))
		end
		rings[i] = ring
	end
	for i = 1, #rings - 1 do
		for s = 1, sides do
			local s2 = s % sides + 1
			local centre = (points[i] + points[i + 1]) / 2
			b:tri(rings[i][s], rings[i + 1][s], rings[i + 1][s2], centre)
			b:tri(rings[i][s], rings[i + 1][s2], rings[i][s2], centre)
		end
	end
	return rings
end

-- A lumpy blob: an icosphere pushed in and out by noise, squashed to the given size.
local ICO = nil
local function icosphere()
	if ICO then
		return ICO
	end
	local t = (1 + math.sqrt(5)) / 2
	local v = {
		Vector3.new(-1, t, 0), Vector3.new(1, t, 0), Vector3.new(-1, -t, 0), Vector3.new(1, -t, 0),
		Vector3.new(0, -1, t), Vector3.new(0, 1, t), Vector3.new(0, -1, -t), Vector3.new(0, 1, -t),
		Vector3.new(t, 0, -1), Vector3.new(t, 0, 1), Vector3.new(-t, 0, -1), Vector3.new(-t, 0, 1),
	}
	for i, p in ipairs(v) do
		v[i] = p.Unit
	end
	local f = {
		{ 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 }, { 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 },
		{ 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 }, { 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 },
	}
	-- Two rounds of subdivision: 162 vertices, 320 faces, so the foliage clumps are properly round
	local faces = f
	for _ = 1, 2 do
		local cache, nextFaces = {}, {}
		local function mid(a, c)
			local key = math.min(a, c) .. ":" .. math.max(a, c)
			if not cache[key] then
				table.insert(v, ((v[a] + v[c]) / 2).Unit)
				cache[key] = #v
			end
			return cache[key]
		end
		for _, tri in ipairs(faces) do
			local a, c, d = tri[1], tri[2], tri[3]
			local ab, cd, da = mid(a, c), mid(c, d), mid(d, a)
			table.insert(nextFaces, { a, ab, da }); table.insert(nextFaces, { c, cd, ab })
			table.insert(nextFaces, { d, da, cd }); table.insert(nextFaces, { ab, cd, da })
		end
		faces = nextFaces
	end
	ICO = { verts = v, faces = faces }
	return ICO
end

local function blob(b, centre, radii, color, seed, bumpiness)
	local ico = icosphere()
	local ids = {}
	for i, dir in ipairs(ico.verts) do
		local n = math.noise(dir.X * 1.7 + seed, dir.Y * 1.7, dir.Z * 1.7 + seed * 0.5)
		local k = 1 + bumpiness * n
		local lift = 0.9 + 0.2 * math.clamp(dir.Y * 0.5 + 0.5, 0, 1) -- tops catch more light
		ids[i] = b:vertex(centre + Vector3.new(dir.X * radii.X, dir.Y * radii.Y, dir.Z * radii.Z) * k, shade(color, lift * (0.92 + 0.16 * math.noise(i * 0.31, seed, 0.2))))
	end
	for _, face in ipairs(ico.faces) do
		b:tri(ids[face[1]], ids[face[2]], ids[face[3]], centre)
	end
end

-- A drooping skirt of foliage, like one tier of a spruce: jagged edge, solid top and a dark underside.
local function tier(b, y, radius, height, color, sides, seed)
	local apex = b:vertex(Vector3.new(0, y + height, 0), shade(color, 1.15))
	local under = b:vertex(Vector3.new(0, y + height * 0.12, 0), shade(color, 0.5))
	local top, bottom = {}, {}
	for s = 1, sides do
		local angle = (s - 1) / sides * math.pi * 2
		local jag = (if s % 2 == 0 then 1 else 0.7) * (0.9 + 0.2 * math.noise(s * 0.6, seed, 0.3))
		local p = Vector3.new(math.cos(angle) * radius * jag, y - height * 0.08 * (1 - jag), math.sin(angle) * radius * jag)
		top[s] = b:vertex(p, shade(color, 0.95))
		bottom[s] = b:vertex(p, shade(color, 0.55))
	end
	for s = 1, sides do
		local s2 = s % sides + 1
		b:tri(apex, top[s], top[s2], "up")
		b:tri(under, bottom[s], bottom[s2], "down")
	end
end

---------------------------------------------------------------------------------------------------- trees

local function bentPath(rand, height, points)
	local path = {}
	local lean = Vector3.new(rand:NextNumber(-1, 1), 0, rand:NextNumber(-1, 1)) * height * 0.05
	for i = 0, points - 1 do
		local t = i / (points - 1)
		path[i + 1] = Vector3.new(0, height * t, 0) + lean * math.sin(t * math.pi) + Vector3.new(rand:NextNumber(-0.5, 0.5), 0, rand:NextNumber(-0.5, 0.5)) * t
	end
	return path
end

local function radiiFor(path, base, top)
	local radii = {}
	for i = 1, #path do
		local t = (i - 1) / (#path - 1)
		-- Root flare: the first rings are wide, then the trunk settles to a steady taper
		radii[i] = (base + (top - base) * t) * (1 + 0.7 * math.exp(-t * 14))
	end
	return radii
end

local function branch(b, rand, from, direction, length, radius, color, depth)
	local points, radii = {}, {}
	local steps = 4
	local dir = direction
	for i = 0, steps do
		local t = i / steps
		points[i + 1] = from + dir * length * t + Vector3.new(0, math.sin(t * 2.4) * length * 0.1, 0)
		radii[i + 1] = math.max(radius * (1 - 0.8 * t), 0.12)
	end
	tube(b, points, radii, 5, color, 0.1, rand:NextNumber(0, 50), false)
	if depth > 0 then
		for _ = 1, 2 do
			local at = from + dir * length * rand:NextNumber(0.45, 0.8)
			local sub = (dir + Vector3.new(rand:NextNumber(-0.8, 0.8), rand:NextNumber(0, 0.5), rand:NextNumber(-0.8, 0.8))).Unit
			branch(b, rand, at, sub, length * 0.55, radius * 0.5, color, depth - 1)
		end
	end
	return points[#points]
end

local builders = {}

-- Broadleaf trees: a forking trunk and a canopy of many lumpy clumps
local function broadleaf(kind, spec)
	return function(b, rand, palette)
		local height = rand:NextNumber(spec.height[1], spec.height[2])
		local path = bentPath(rand, height * spec.trunk, 9)
		tube(b, path, radiiFor(path, spec.base, spec.top), 14, palette.bark, 0.11, rand:NextNumber(0, 40), true)
		local seed = rand:NextNumber(0, 100)
		local clumps = 0
		local crownY = height * spec.trunk
		for i = 1, spec.limbs do
			local angle = i / spec.limbs * math.pi * 2 + rand:NextNumber(-0.4, 0.4)
			local out = Vector3.new(math.cos(angle), rand:NextNumber(0.35, 0.9), math.sin(angle)).Unit
			local from = path[#path]:Lerp(path[math.max(#path - 3, 1)], rand:NextNumber(0, 1))
			local tip = branch(b, rand, from, out, height * spec.reach * rand:NextNumber(0.7, 1.1), spec.top * 0.8, palette.bark, 1)
			for _ = 1, spec.clumpsPerLimb do
				clumps += 1
				local at = tip + Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(-0.4, 0.9), rand:NextNumber(-1, 1)) * spec.clump * 0.8
				local colour = palette.leaves[rand:NextInteger(1, #palette.leaves)]
				blob(b, at, Vector3.new(spec.clump, spec.clump * spec.flatten, spec.clump) * rand:NextNumber(0.8, 1.2), colour, seed + clumps, 0.32)
			end
		end
		-- A few clumps on top to close the crown
		for _ = 1, 4 do
			local at = path[#path] + Vector3.new(rand:NextNumber(-1, 1), rand:NextNumber(0.1, 1), rand:NextNumber(-1, 1)) * spec.clump
			blob(b, at, Vector3.new(spec.clump, spec.clump * spec.flatten, spec.clump), palette.leaves[1], seed + 90, 0.3)
		end
	end
end

builders.Birch = broadleaf("Birch", { height = { 40, 56 }, trunk = 0.62, base = 1.0, top = 0.45, limbs = 6, reach = 0.2, clump = 5.2, clumpsPerLimb = 2, flatten = 0.8 })
builders.Oak = broadleaf("Oak", { height = { 42, 60 }, trunk = 0.45, base = 2.2, top = 1.1, limbs = 7, reach = 0.32, clump = 7.2, clumpsPerLimb = 3, flatten = 0.7 })

-- Spruce: a straight trunk hidden by many drooping tiers
builders.Spruce = function(b, rand, palette)
	local height = rand:NextNumber(48, 68)
	local path = bentPath(rand, height * 0.95, 6)
	tube(b, path, radiiFor(path, 1.4, 0.2), 12, palette.bark, 0.08, rand:NextNumber(0, 40), true)
	-- A narrow cone, about a quarter as wide as it is tall, built from many close, overlapping tiers
	local tiers = rand:NextInteger(14, 16)
	for i = 1, tiers do
		local t = (i - 1) / (tiers - 1)
		local radius = (1 - t) ^ 0.95 * height * 0.115 + 0.7
		local y = 4 + t * (height - 14)
		tier(b, y, radius, 6.5 + (1 - t) * 3, palette.leaves[(i % #palette.leaves) + 1], 18, i * 3.3 + rand:NextNumber(0, 9))
	end
	tier(b, height - 9, 1.5, 9.5, palette.leaves[1], 10, 1.1)
end

-- Scots pine: a tall bare trunk with a small, ragged crown
builders.Pine = function(b, rand, palette)
	local height = rand:NextNumber(46, 66)
	local path = bentPath(rand, height * 0.92, 9)
	tube(b, path, radiiFor(path, 1.5, 0.45), 14, palette.bark, 0.14, rand:NextNumber(0, 40), true)
	local seed = rand:NextNumber(0, 100)
	for i = 1, 5 do
		local angle = i / 5 * math.pi * 2 + rand:NextNumber(-0.5, 0.5)
		local out = Vector3.new(math.cos(angle), rand:NextNumber(0.1, 0.5), math.sin(angle)).Unit
		local from = path[#path - rand:NextInteger(0, 3)]
		local tip = branch(b, rand, from, out, rand:NextNumber(6, 11), 0.5, palette.bark, 0)
		blob(b, tip + Vector3.new(0, 0.6, 0), Vector3.new(5.2, 2.6, 5.2) * rand:NextNumber(0.85, 1.2), palette.leaves[i % #palette.leaves + 1], seed + i, 0.3)
	end
	blob(b, path[#path] + Vector3.new(0, 1.2, 0), Vector3.new(6, 3.2, 6), palette.leaves[1], seed + 40, 0.28)
end

---------------------------------------------------------------------------------------------------- api

local function make(kind, variant)
	local builder = builders[kind]
	local palette = KINDS[kind]
	local rand = Random.new(kind:byte(1) * 1000 + variant * 77)
	local b = newBuilder()
	builder(b, rand, palette)
	-- Precise render fidelity keeps the full detail at a distance, so the trees never turn into blobs
	local meshOk, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(b.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	end)
	if not meshOk then
		part = AssetService:CreateMeshPartAsync(Content.fromObject(b.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end
	part.Name = "Tree"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = true
	part.Material = Enum.Material.Fabric
	part.Color = Color3.new(1, 1, 1)
	-- A real trunk to ride into: a thin collision stick is made in place() instead of using the mesh.
	return { part = part, centre = (b.lo + b.hi) / 2, size = b.hi - b.lo }
end

-- Builds the prototypes. Returns true if meshes can be used.
function TreeMeshes.prepare(): boolean
	if ready then
		return true
	end
	-- Every prototype builds on its own thread (each ends in a yielding CreateMeshPartAsync), so the twelve
	-- meshes are made side by side instead of one after another.
	local ok, failure = true, nil
	local pending = 0
	for kind in pairs(KINDS) do
		prototypes[kind] = {}
		for variant = 1, VARIANTS do
			pending += 1
			task.spawn(function()
				local built, result = pcall(make, kind, variant)
				if built then
					table.insert(prototypes[kind], result)
				elseif ok then
					ok, failure = false, result
				end
				pending -= 1
			end)
		end
	end
	local deadline = os.clock() + 30
	while pending > 0 and os.clock() < deadline do
		task.wait()
	end
	if pending > 0 and ok then
		ok, failure = false, "timed out building the meshes"
	end
	if not ok then
		warn("[TreeMeshes] Mesh trees are off (" .. tostring(failure) .. "). Enable 'Allow Mesh / Image APIs' in Game Settings > Security. Using parts-built trees.")
		table.clear(prototypes)
		return false
	end
	ready = true
	return true
end

function TreeMeshes.isReady(): boolean
	return ready
end

-- Puts a mesh tree standing on `position`. Returns the model, or nil if meshes are not available.
function TreeMeshes.place(folder, kind, position, rand)
	local set = prototypes[kind]
	if not ready or not set then
		return nil
	end
	local proto = set[rand:NextInteger(1, #set)]
	local scale = rand:NextNumber(0.85, 1.25)
	local model = Instance.new("Model")
	model.Name = kind
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Tree", true)
	local turn = CFrame.new(position - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, rand:NextNumber(0, math.pi * 2), 0)
	local mesh = proto.part:Clone()
	mesh.Size = proto.size * scale
	-- A mesh part sits with its middle at its CFrame, so shift it by the middle of the tree's bounds.
	mesh.CFrame = turn * CFrame.new(proto.centre * scale)
	local tint = rand:NextNumber(0.9, 1.08)
	mesh.Color = Color3.new(tint, tint, tint)
	mesh.Parent = model
	-- The trunk blocks the way like the parts-built trees did
	local stick = Instance.new("Part")
	stick.Name = "Trunk"
	stick.Anchored = true
	stick.Transparency = 1
	stick.CanQuery = false
	stick.CanTouch = false
	stick.Size = Vector3.new(2.4 * scale, 12, 2.4 * scale)
	stick.CFrame = turn * CFrame.new(0, 6, 0)
	stick.Parent = model
	model.Parent = folder
	return model
end

return TreeMeshes
