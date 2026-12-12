--!strict
-- What can be upgraded, what it costs and what it does. Used by both the server and the garage menu.

export type Upgrade = {
	id: string,
	name: string,
	effect: string,
	prices: { number }, -- rubles for levels 1, 2, 3 on a motorcycle
	parts: { string }, -- what is actually fitted at levels 1, 2, 3
	stock: string, -- what the bike has at level 0
	-- Level n of this upgrade needs level n of each listed upgrade first.
	needs: { [string]: string }?, -- upgrade id -> reason shown to the player
}

export type Tuning = { [string]: number }

local Upgrades = {}

Upgrades.startingRubles = 300 -- enough for any moped, since every player has to buy their first bike
-- About half a ruble a second of normal riding: the first rank-up takes a quarter of an hour, not a minute or two.
Upgrades.studsPerRuble = 70

-- How much each upgrade does per level. The engine model, the bike physics and the shop text all read these,
-- so what the shop promises is exactly what you get.
Upgrades.effect = {
	engine = 0.15, -- power per cylinder size
	exhaust = 0.07, -- power per level
	exhaustRpm = 250, -- how much higher the engine pulls per level
	carb = 0.06, -- power per level
	cooling = 0.25, -- extra airflow per level
	gearing = 0.07, -- taller final gearing per level
	brakes = 0.25, -- stopping power per level
	tyresBrake = 0.08, -- braking grip per level
	tyresCorner = 0.10, -- cornering grip per level
	suspensionTravel = 0.15,
	suspensionDamping = 0.1,
}

Upgrades.list = {
	{ id = "cooling", name = "Cooling fins", effect = "+25% cooling airflow per level", prices = { 60, 130, 260 },
		stock = "Standard fins", parts = { "Finned head", "Deep-finned head", "Finned head and oil cooler" } },
	{ id = "carb", name = "Carburettor", effect = "+6% power per level", prices = { 70, 150, 280 },
		stock = "Stock carburettor", parts = { "16 mm carburettor", "19 mm carburettor", "24 mm racing carburettor" } },
	{
		id = "engine", name = "Cylinder kit", effect = "+15% power per size, runs hotter", prices = { 150, 320, 600 },
		stock = "Stock cylinder", parts = { "70 cc cylinder", "90 cc cylinder", "110 cc cylinder" },
		needs = { cooling = "A bigger bore needs cooling fins" },
	},
	{
		id = "exhaust", name = "Exhaust", effect = "+7% power, 250 rpm higher per level", prices = { 100, 220, 420 },
		stock = "Stock silencer", parts = { "Sport silencer", "Expansion chamber", "Racing megaphone" },
		needs = { carb = "A freer exhaust needs re-jetting" },
	},
	{ id = "gearing", name = "Rear sprocket", effect = "+7% taller gearing per level", prices = { 80, 180, 340 },
		stock = "Stock sprocket", parts = { "40 tooth sprocket", "44 tooth sprocket", "48 tooth sprocket" } },
	{ id = "brakes", name = "Brakes", effect = "+25% stopping power per level", prices = { 90, 190, 360 },
		stock = "Drum brake", parts = { "Front disc", "Large front disc", "Drilled disc and caliper" } },
	{ id = "suspension", name = "Shock absorbers", effect = "+15% travel, +10% damping per level", prices = { 90, 190, 360 },
		stock = "Stock shocks", parts = { "Sprung shocks", "Long sprung shocks", "Gas shocks" } },
	{ id = "tyres", name = "Tyres", effect = "+8% braking and +10% cornering grip per level", prices = { 70, 150, 300 },
		stock = "Road tyres", parts = { "Block tread tyres", "Deep tread tyres", "Knobbly tyres" } },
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

-- Cylinder sizes per bike: stock, then the three kits that fit it.
local CYLINDERS: { [string]: { number } } = {
	Moped_Delta_50cc = { 50, 60, 70, 80 },
	Ring_R13 = { 50, 60, 70, 80 },
	Ring_R22 = { 50, 60, 70, 80 },
	Vierh_V6 = { 50, 60, 70, 80 },
	Karp_K2 = { 50, 60, 70, 80 },
	Misk_M112 = { 125, 140, 150, 175 },
	Kolhoz_K3M = { 175, 200, 225, 250 },
	Pish_Planeta3 = { 350, 380, 410, 440 },
	Pish_Jupiter3 = { 350, 380, 410, 440 },
	Javo_634 = { 350, 380, 410, 440 },
	Yar_Y6736 = { 750, 800, 850, 900 },
	Dipper_D16 = { 650, 700, 750, 800 },
}

-- Size in cc of the cylinder at a level (0 is stock), or nil for a bike with no listed size.
function Upgrades.cylinderCc(vehicleId: string?, level: number): number?
	local sizes = if vehicleId then CYLINDERS[vehicleId] else nil
	return if sizes then sizes[math.floor(math.clamp(level, 0, 3)) + 1] else nil
end

-- The part fitted at a level, e.g. "90 cc cylinder". Pass the bike so cylinder kits get its real sizes.
function Upgrades.partName(upgrade: Upgrade, level: number, vehicleId: string?): string
	if upgrade.id == "engine" then
		local cc = Upgrades.cylinderCc(vehicleId, level)
		if cc then
			return if level <= 0 then `Stock {cc} cc cylinder` else `{cc} cc cylinder`
		end
	end
	return if level <= 0 then upgrade.stock else upgrade.parts[math.min(level, #upgrade.parts)]
end

-- Price of the next level, or nil when fully upgraded.
function Upgrades.price(upgrade: Upgrade, category: string, currentLevel: number): number?
	local base = upgrade.prices[currentLevel + 1]
	return if base then math.floor(base * (CATEGORY_PRICE[category] or 1) / 5 + 0.5) * 5 else nil
end

-- Rubles of upgrades fitted at these levels, priced as new.
function Upgrades.partsValue(tuning: Tuning?, category: string): number
	local total = 0
	if tuning then
		for _, upgrade in ipairs(Upgrades.list) do
			for level = 0, (tuning[upgrade.id] or 0) - 1 do
				total += Upgrades.price(upgrade, category, level) or 0
			end
		end
	end
	return total
end

-- Power relative to stock. The single source of truth for the engine model and the shop.
function Upgrades.powerMultiplier(tuning: Tuning?): number
	local function level(id: string): number
		return if tuning then tuning[id] or 0 else 0
	end
	local e = Upgrades.effect
	return (1 + e.engine * level("engine")) * (1 + e.exhaust * level("exhaust")) * (1 + e.carb * level("carb"))
end

local BRANDS: { [string]: { string } } = {
	cooling = { "FinCool", "AirStream", "Frostline" },
	carb = { "JetMaster", "FlowTune", "Venturi" },
	engine = { "BoreMax", "TorqueWorks", "Powerhead" },
	exhaust = { "QuietPipe", "ResoTune", "BlastWorks" },
	gearing = { "GearUp", "LongStride", "Overdrive" },
	brakes = { "StopTech", "DiscLock", "ClampForce" },
	suspension = { "SpringRide", "DampTech", "GasGlide" },
	tyres = { "GripLine", "TreadWorks", "KnobGrip" },
}

export type TierInfo = { brand: string, name: string, pros: { string }, cons: { string } }

-- A tier as a part of its own: maker, name, and what it helps and what it makes worse.
-- Every line here matches what the engine model really does with that level.
function Upgrades.tierInfo(upgrade: Upgrade, tier: number, vehicleId: string?): TierInfo
	local id = upgrade.id
	local pros: { string }, cons: { string } = {}, {}
	if id == "cooling" then
		pros = { `+{math.floor(Upgrades.effect.cooling * 100 + 0.5) * tier}% cooling airflow`, "Engine stays cooler when riding hard" }
	elseif id == "carb" then
		pros = { `+{math.floor(Upgrades.effect.carb * 100 + 0.5) * tier}% power` }
		cons = { "Burns hotter, so the engine heats faster" }
	elseif id == "engine" then
		pros = { `+{math.floor(Upgrades.effect.engine * 100 + 0.5) * tier}% power` }
		cons = { "Runs much hotter", `Needs tier {tier} cooling fins first` }
	elseif id == "exhaust" then
		pros = { `+{math.floor(Upgrades.effect.exhaust * 100 + 0.5) * tier}% power`, `Pulls {Upgrades.effect.exhaustRpm * tier} rpm higher before the limit` }
		cons = { "Adds heat", `Needs tier {tier} carburettor first` }
	elseif id == "gearing" then
		pros = { `+{math.floor(Upgrades.effect.gearing * 100 + 0.5) * tier}% taller gearing: more top speed` }
		cons = { "Slower pull away from a stop" }
	elseif id == "brakes" then
		pros = { `+{math.floor(Upgrades.effect.brakes * 100 + 0.5) * tier}% stopping power` }
	elseif id == "suspension" then
		pros = { `+{math.floor(Upgrades.effect.suspensionTravel * 100 + 0.5) * tier}% wheel travel`, "Settles faster after bumps" }
		cons = { "Firmer, stiffer damping" }
	elseif id == "tyres" then
		pros = { `+{math.floor(Upgrades.effect.tyresBrake * 100 + 0.5) * tier}% grip when braking`, `+{math.floor(Upgrades.effect.tyresCorner * 100 + 0.5) * tier}% tighter cornering` }
	end
	return { brand = BRANDS[id][tier], name = Upgrades.partName(upgrade, tier, vehicleId), pros = pros, cons = cons }
end

-- nil when the next level of this upgrade may be fitted, otherwise the reason it may not.
function Upgrades.blocked(upgrade: Upgrade, tuning: Tuning?, targetLevel: number?): string?
	local current = if tuning then tuning[upgrade.id] or 0 else 0
	local wanted = targetLevel or current + 1
	for needId, reason in pairs(upgrade.needs or {}) do
		local have = if tuning then tuning[needId] or 0 else 0
		if have < wanted then
			local other = Upgrades.find(needId)
			local name = if other then other.name else needId
			return `{reason}: {name} level {wanted} first`
		end
	end
	return nil
end

return table.freeze(Upgrades)
