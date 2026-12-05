--!strict
-- What can be upgraded, what it costs and what it does. Used by both the server and the garage menu.

export type Upgrade = {
	id: string,
	name: string,
	effect: string,
	prices: { number }, -- rubles for levels 1, 2, 3 on a motorcycle
}

local Upgrades = {}

Upgrades.startingRubles = 150
Upgrades.studsPerRuble = 12

Upgrades.list = {
	{ id = "engine", name = "Engine rebore", effect = "+10% power", prices = { 150, 320, 600 } },
	{ id = "exhaust", name = "Tuned exhaust", effect = "+4% power, more revs", prices = { 100, 220, 420 } },
	{ id = "gearing", name = "Big sprocket", effect = "+5% top gearing", prices = { 80, 180, 340 } },
	{ id = "brakes", name = "Brakes", effect = "+17% stopping power", prices = { 90, 190, 360 } },
	{ id = "suspension", name = "Suspension", effect = "More travel and damping", prices = { 90, 190, 360 } },
	{ id = "tyres", name = "Tyres", effect = "More grip", prices = { 70, 150, 300 } },
	{ id = "cooling", name = "Cooling", effect = "Runs 14°C cooler", prices = { 60, 130, 260 } },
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

return table.freeze(Upgrades)
