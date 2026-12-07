--!strict
-- Where the roads are, for anything that must not stand on one. A grid of samples along every
-- road centreline; clearance is the distance from a point to the nearest road EDGE (negative on it).

local RoadNetworkData = require(script.Parent.RoadNetworkData)

local RoadClearance = {}

local CELL = 64
local STEP = 4 -- studs between samples
-- Roads are carved this much wider than their surface, so keep clear of that too.
RoadClearance.CARVE_MARGIN = 4

type Sample = { x: number, z: number, half: number }
local cells: { [string]: { Sample } } = {}
local built = false
local widest = 0

local function key(i: number, j: number): string
	return `{i},{j}`
end

local function build()
	built = true
	table.clear(cells)
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		widest = math.max(widest, road.width / 2)
		for segment = 1, #road.points - 1 do
			local length = (road.points[segment + 1] - road.points[segment]).Magnitude
			local steps = math.max(1, math.ceil(length / STEP))
			for step = 0, steps do
				local point = RoadNetworkData.evaluateSegment(id, segment, step / steps)
				local k = key(math.floor(point.X / CELL), math.floor(point.Z / CELL))
				cells[k] = cells[k] or {}
				table.insert(cells[k], { x = point.X, z = point.Z, half = road.width / 2 })
			end
		end
	end
end

-- Distance from (x, z) to the nearest road edge within `search` studs, and the unit direction
-- pointing away from that road. Returns (math.huge, zero) when no road is that close.
function RoadClearance.nearest(x: number, z: number, search: number?): (number, Vector3)
	if not built then
		build()
	end
	local reach = search or 80
	local span = math.ceil((reach + widest) / CELL)
	local ci, cj = math.floor(x / CELL), math.floor(z / CELL)
	local best, bestAway = math.huge, Vector3.zero
	for i = ci - span, ci + span do
		for j = cj - span, cj + span do
			for _, sample in ipairs(cells[key(i, j)] or {}) do
				local dx, dz = x - sample.x, z - sample.z
				local distance = math.sqrt(dx * dx + dz * dz) - sample.half
				if distance < best then
					best = distance
					bestAway = if distance + sample.half > 0.01
						then Vector3.new(dx, 0, dz) / (distance + sample.half)
						else Vector3.xAxis
				end
			end
		end
	end
	return best, bestAway
end

function RoadClearance.clearance(x: number, z: number, search: number?): number
	return (RoadClearance.nearest(x, z, search))
end

return table.freeze(RoadClearance)
