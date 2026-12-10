--!strict
-- Smooth ring meshes (tyres, rims) generated in code with EditableMesh, so the bikes need no uploaded
-- assets. Each shape is built once and cloned. If EditableMesh is unavailable, callers get nil and keep
-- using their plain-part fallback.

local AssetService = game:GetService("AssetService")

local TorusMesh = {}

local templates: { [string]: MeshPart } = {}

-- A ring around the X axis: major radius `radius`, tube half-width `halfWidth` (along X) and
-- `halfDepth` (radial).
local function build(radius: number, halfWidth: number, halfDepth: number, ringSteps: number, tubeSteps: number): MeshPart?
	local mesh = AssetService:CreateEditableMesh()
	local vertexIds: { { number } } = {}
	local normalIds: { { number } } = {}
	for i = 0, ringSteps - 1 do
		local a = i * math.pi * 2 / ringSteps
		local ca, sa = math.cos(a), math.sin(a)
		vertexIds[i] = {}
		normalIds[i] = {}
		for j = 0, tubeSteps - 1 do
			local b = j * math.pi * 2 / tubeSteps
			local radial = radius + halfDepth * math.cos(b)
			vertexIds[i][j] = mesh:AddVertex(Vector3.new(halfWidth * math.sin(b), radial * ca, radial * sa))
			local nx, nr = math.sin(b) / halfWidth, math.cos(b) / halfDepth
			local length = math.sqrt(nx * nx + nr * nr)
			nx, nr = nx / length, nr / length
			normalIds[i][j] = mesh:AddNormal(Vector3.new(nx, nr * ca, nr * sa))
		end
	end
	for i = 0, ringSteps - 1 do
		local i2 = (i + 1) % ringSteps
		for j = 0, tubeSteps - 1 do
			local j2 = (j + 1) % tubeSteps
			local face1 = mesh:AddTriangle(vertexIds[i][j], vertexIds[i2][j], vertexIds[i2][j2])
			local face2 = mesh:AddTriangle(vertexIds[i][j], vertexIds[i2][j2], vertexIds[i][j2])
			mesh:SetFaceNormals(face1, { normalIds[i][j], normalIds[i2][j], normalIds[i2][j2] })
			mesh:SetFaceNormals(face2, { normalIds[i][j], normalIds[i2][j2], normalIds[i][j2] })
		end
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	return part
end

-- Builds and caches a ring. Yields on first use, so call it from a task at start-up.
function TorusMesh.prepare(key: string, radius: number, halfWidth: number, halfDepth: number, ringSteps: number, tubeSteps: number)
	if templates[key] then
		return
	end
	local ok, part = pcall(build, radius, halfWidth, halfDepth, ringSteps, tubeSteps)
	if ok and part then
		templates[key] = part
	else
		warn("TorusMesh: EditableMesh unavailable, using plain parts (" .. tostring(part) .. ")")
	end
end

-- A copy of a prepared ring, or nil if it is not ready or could not be built.
function TorusMesh.clone(key: string): MeshPart?
	local template = templates[key]
	return if template then template:Clone() else nil
end

return TorusMesh
