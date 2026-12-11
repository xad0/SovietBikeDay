--!strict
-- Vehicle progression for ordinary players: earn rubles, rise in rank, buy the next machine.
-- The owner and the people they approve can spawn anything and skip all of this (see Access).

local Unlocks = {}

export type Spec = { id: string, category: string, powerHp: number }

Unlocks.starterId = "Ring_R13"

-- Lifetime rubles earned for ranks 1, 2, 3, 4.
local RANK_AT = { 0, 400, 1500, 4000 }
Unlocks.rankNames = { "Novice", "Rider", "Courier", "Master" }
Unlocks.maxRank = #RANK_AT

-- Rank needed to buy a vehicle of each class.
local TIER: { [string]: number } = { Mopeds = 1, Motorcycles = 2, Sidecars = 3 }

-- Whether a player may use a vehicle: approved players use anything, everyone else only what they
-- bought. Nobody starts with a bike. `owned` is the decoded "Owned" attribute.
function Unlocks.canUse(vehicleId: string, canSpawnAny: boolean, owned: { [string]: boolean }): boolean
	return canSpawnAny or owned[vehicleId] == true
end

function Unlocks.rank(earned: number): number
	local rank = 1
	for index, needed in ipairs(RANK_AT) do
		if earned >= needed then
			rank = index
		end
	end
	return rank
end

-- Lifetime earnings for the next rank, or nil at the top.
function Unlocks.nextRankAt(rank: number): number?
	return RANK_AT[rank + 1]
end

function Unlocks.tier(spec: Spec): number
	return TIER[spec.category] or 1
end

function Unlocks.price(spec: Spec): number
	local base = if spec.category == "Mopeds" then 100 + spec.powerHp * 40
		elseif spec.category == "Motorcycles" then 250 + spec.powerHp * 30
		else 500 + spec.powerHp * 30
	return math.floor(base / 10 + 0.5) * 10
end

-- What the dealer pays for a bike: half the new price, less for a worn engine, plus a share of the fitted parts.
function Unlocks.dealerOffer(spec: Spec, health: number, partsValue: number): number
	local wear = 0.5 + 0.5 * math.clamp(health, 0, 100) / 100
	return math.max(10, math.floor((Unlocks.price(spec) * 0.5 * wear + partsValue * 0.4) / 5 + 0.5) * 5)
end

local REPAIR_PER_POINT: { [string]: number } = { Mopeds = 0.5, Motorcycles = 0.9, Sidecars = 1.2 }

-- Rubles to rebuild an engine that is down to `health` (0-100).
function Unlocks.repairPrice(health: number, category: string): number
	return math.max(5, math.ceil((100 - health) * (REPAIR_PER_POINT[category] or 1) / 5) * 5)
end

return table.freeze(Unlocks)
