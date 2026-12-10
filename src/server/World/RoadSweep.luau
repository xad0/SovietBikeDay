--!strict
-- Final safety pass over the built world: anything standing on a road or its carved bed is moved
-- sideways off it (or removed, when it is only a small prop that has nowhere sensible to go).
-- Placement code already avoids roads; this catches anything that slips through, such as props
-- placed at fixed coordinates, or a road moved after its neighbours were laid out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RoadClearance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadClearance"))

local RoadSweep = {}

-- Folders of placed props. Roads, terrain, spawn pad, vehicles and the spawn house are left alone.
local FOLDERS = {
	"PamiskeSettlementBuildings", "PamiskeSettlementEnvironment", "PamiskeScenery", "PamiskeVegetation",
}
local MARGIN = 3 -- extra studs of grass between the road bed and a prop
local SMALL = 40 -- footprints no wider than this are simply removed if they cannot be moved clear

-- The shorter side, so a long wall or fence is not mistaken for a huge round object. Power lines
-- are not swept: their poles are placed clear of every road and their wires have to cross some.
local function footprintRadius(size: Vector3): number
	return math.max(2, math.min(size.X, size.Z) / 2)
end

local function sweepModel(model: Model): string?
	local ok, boxCFrame, size = pcall(function()
		local cf, sz = model:GetBoundingBox()
		return cf, sz
	end)
	if not ok then
		return nil
	end
	local radius = footprintRadius(size)
	local position = boxCFrame.Position
	-- A big building is checked at its centre against its half-size; a long prop is judged by radius too.
	local need = radius + RoadClearance.CARVE_MARGIN + MARGIN
	local distance, away = RoadClearance.nearest(position.X, position.Z, need + 40)
	if distance >= need then
		return nil
	end
	-- Walk the prop out along the direction away from the road, in steps, until it fits.
	local push = need - distance
	for _ = 1, 4 do
		local moved = position + away * push
		local newDistance = RoadClearance.nearest(moved.X, moved.Z, need + 40)
		if newDistance >= need - 0.5 then
			model:PivotTo(model:GetPivot() + away * push)
			return "moved"
		end
		push += 6
	end
	if math.max(size.X, size.Z) <= SMALL then
		model:Destroy()
		return "removed"
	end
	return "stuck"
end

local function sweepFolder(folder: Instance, counts: { [string]: number })
	local visited = 0
	for _, child in ipairs(folder:GetChildren()) do
		visited += 1
		if visited % 150 == 0 then
			task.wait()
		end
		if child:GetAttribute("Tree") == true then
			continue -- trees are planted clear of roads already
		end
		if child:IsA("Model") then
			-- Plot folders hold several models; a Model that is itself a whole prop is judged as one.
			local result = sweepModel(child)
			if result then
				counts[result] = (counts[result] or 0) + 1
			end
		elseif child:IsA("Folder") then
			sweepFolder(child, counts)
		elseif child:IsA("BasePart") and child.Name ~= "Terrain" then
			local radius = footprintRadius(child.Size)
			local need = radius + RoadClearance.CARVE_MARGIN + MARGIN
			local distance, away = RoadClearance.nearest(child.Position.X, child.Position.Z, need + 40)
			if distance < need and math.max(child.Size.X, child.Size.Z) <= SMALL then
				-- Fences, driveways and similar loose parts: driveways meet the road on purpose.
				if child.Name ~= "Driveway" then
					child.Position += away * (need - distance)
					counts.moved = (counts.moved or 0) + 1
				end
			end
		end
	end
end

-- Trees are planted before the scenery and town buildings exist, so some stand inside them.
-- Anything built after the forest wins; the tree goes.
local TREE_MARGIN = 6
local function clearTreesFromBuildings(): number
	local vegetation = Workspace:FindFirstChild("PamiskeVegetation")
	if not vegetation then
		return 0
	end
	local boxes: { { cframe: CFrame, half: Vector3 } } = {}
	for _, name in ipairs({ "PamiskeSettlementBuildings", "PamiskeScenery" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Model") then
					local ok, cf, size = pcall(function()
						local boxCFrame, boxSize = child:GetBoundingBox()
						return boxCFrame, boxSize
					end)
					if ok and math.max(size.X, size.Z) >= 6 then
						table.insert(boxes, { cframe = cf, half = size / 2 + Vector3.new(TREE_MARGIN, 0, TREE_MARGIN) })
					end
				end
			end
		end
	end
	local removed = 0
	for index, tree in ipairs(vegetation:GetChildren()) do
		if tree:IsA("Model") then
			local position = tree:GetPivot().Position
			for _, box in ipairs(boxes) do
				local local3 = box.cframe:PointToObjectSpace(position)
				if math.abs(local3.X) <= box.half.X and math.abs(local3.Z) <= box.half.Z then
					tree:Destroy()
					removed += 1
					break
				end
			end
		end
		if index % 200 == 0 then
			task.wait()
		end
	end
	return removed
end

function RoadSweep.run()
	local counts: { [string]: number } = {}
	for _, name in ipairs(FOLDERS) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			sweepFolder(folder, counts)
			task.wait()
		end
	end
	counts.trees = clearTreesFromBuildings()
	print(`[RoadSweep] moved {counts.moved or 0}, removed {counts.removed or 0}, trees cleared {counts.trees or 0}, could not clear {counts.stuck or 0}`)
end

return table.freeze(RoadSweep)
