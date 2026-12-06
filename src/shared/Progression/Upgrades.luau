--!strict
-- What can be upgraded, what it costs and what it does. Used by both the server and the garage menu.

export type Upgrade = {
	id: string,
	name: string,
	effect: string,
	prices: { number }, -- rubles for levels 1, 2, 3 on a motorcycle
	-- Level n of this upgrade needs level n of each listed upgrade first.
	needs: { [string]: string }?, -- upgrade id -> reason shown to the player
}

export type Tuning = { [string]: number }

local Upgrades = {}

Upgrades.startingRubles = 150
Upgrades.studsPerRuble = 12

Upgrades.list = {
	{ id = "cooling", name = "Cooling fins", effect = "Runs 14°C cooler", prices = { 60, 130, 260 } },
	{ id = "carb", name = "Carburettor jets", effect = "+3% power per level", prices = { 70, 150, 280 } },
	{
		id = "engine", name = "Engine rebore", effect = "+10% power, runs hotter", prices = { 150, 320, 600 },
		needs = { cooling = "A bigger bore needs cooling fins" },
	},
	{
		id = "exhaust", name = "Tuned exhaust", effect = "+4% power, more revs", prices = { 100, 220, 420 },
		needs = { carb = "A freer exhaust needs re-jetting" },
	},
	{ id = "gearing", name = "Big sprocket", effect = "+5% top gearing", prices = { 80, 180, 340 } },
	{ id = "brakes", name = "Brakes", effect = "+17% stopping power", prices = { 90, 190, 360 } },
	{ id = "suspension", name = "Suspension", effect = "More travel and damping", prices = { 90, 190, 360 } },
	{ id = "tyres", name = "Tyres", effect = "More grip", prices = { 70, 150, 300 } },
} :: { Upgrade }

local CATEGORY_PRICE: { [string]: number } = { Mopeds = 0.6, Motorcycles = 1, Sidecars = 1.3 }

function Upgrades.find(id: any): Upgrade?
	for _, upgrade in ipairs(Upgrades.list) do
		if upgrade.id == id then
			return upgrade
		end
	end
	return nil
end

-- Price of the next level, or nil when fully upgraded.
function Upgrades.price(upgrade: Upgrade, category: string, currentLevel: number): number?
	local base = upgrade.prices[currentLevel + 1]
	return if base then math.floor(base * (CATEGORY_PRICE[category] or 1) / 5 + 0.5) * 5 else nil
end

-- Power relative to stock. The single source of truth for the engine model and the shop.
function Upgrades.powerMultiplier(tuning: Tuning?): number
	local function level(id: string): number
		return if tuning then tuning[id] or 0 else 0
	end
	return (1 + 0.1 * level("engine")) * (1 + 0.04 * level("exhaust")) * (1 + 0.03 * level("carb"))
end

-- Extra engine heat (°C) from the power upgrades; cooling fins more than pay for it when the
-- prerequisites are met.
function Upgrades.extraHeat(tuning: Tuning?): number
	local function level(id: string): number
		return if tuning then tuning[id] or 0 else 0
	end
	return 6 * level("engine") + 3 * level("exhaust") + 2 * level("carb")
end

-- nil when the next level of this upgrade may be fitted, otherwise the reason it may not.
function Upgrades.blocked(upgrade: Upgrade, tuning: Tuning?): string?
	local current = if tuning then tuning[upgrade.id] or 0 else 0
	for needId, reason in pairs(upgrade.needs or {}) do
		local have = if tuning then tuning[needId] or 0 else 0
		if have < current + 1 then
			local other = Upgrades.find(needId)
			local name = if other then other.name else needId
			return `{reason}: {name} level {current + 1} first`
		end
	end
	return nil
end

return table.freeze(Upgrades)
