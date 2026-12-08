--!strict
-- The parts catalogue: every slot on a bike, the real parts that can go in it and what they cost.
-- A slot holds one part at a time. Parts are listed from mild to wild; buying a better one replaces the old one.
-- Used by the server (prices, fitting, power) and by the shop and workbench menus.

export type Part = { name: string, detail: string }

export type Slot = {
	id: string,
	name: string,
	group: string, -- menu section: Engine, Intake and exhaust, Chassis
	summary: string, -- what the slot does, in one line
	prices: { number }, -- rubles for each part on a motorcycle, mild to wild
	-- Fitting part n of this slot needs part n (or better) of each listed slot first.
	needs: { [string]: string }?, -- slot id -> reason shown to the player
}

export type Tuning = { [string]: number } -- slot id -> number of the fitted part (0 = factory part)

local Upgrades = {}

Upgrades.startingRubles = 150
Upgrades.studsPerRuble = 12
Upgrades.sellBackShare = 0.3 -- of the price of the part you take off

Upgrades.groups = { "Engine", "Intake and exhaust", "Chassis" }

Upgrades.list = {
	{
		id = "cylinder", name = "Cylinder kit", group = "Engine", summary = "Bigger bore and piston: more power, more heat",
		prices = { 150, 320, 600 },
		needs = { cooling = "A bigger cylinder needs better cooling" },
	},
	{
		id = "cooling", name = "Cooling fins", group = "Engine", summary = "Sheds heat so the engine can work harder",
		prices = { 60, 130, 260 },
	},
	{
		id = "ignition", name = "Ignition", group = "Engine", summary = "Stronger spark: more power, easier kick starts",
		prices = { 70, 150, 290 },
	},
	{
		id = "carb", name = "Carburettor", group = "Intake and exhaust", summary = "Bigger bore lets in more mixture",
		prices = { 70, 150, 280 },
	},
	{
		id = "airfilter", name = "Air filter", group = "Intake and exhaust", summary = "Lets the engine breathe",
		prices = { 40, 90, 170 },
		needs = { carb = "A freer air filter needs re-jetting" },
	},
	{
		id = "exhaust", name = "Exhaust", group = "Intake and exhaust", summary = "Less back pressure: more power, more revs",
		prices = { 100, 220, 420 },
		needs = { carb = "A freer exhaust needs re-jetting" },
	},
	{ id = "gearing", name = "Sprockets", group = "Chassis", summary = "Taller gearing for a higher top speed", prices = { 80, 180, 340 } },
	{ id = "brakes", name = "Brakes", group = "Chassis", summary = "Shorter stopping distance", prices = { 90, 190, 360 } },
	{ id = "suspension", name = "Suspension", group = "Chassis", summary = "More travel and damping", prices = { 90, 190, 360 } },
	{ id = "tyres", name = "Tyres", group = "Chassis", summary = "More grip in corners and under power", prices = { 70, 150, 300 } },
} :: { Slot }

local CATEGORY_PRICE: { [string]: number } = { Mopeds = 0.6, Motorcycles = 1, Sidecars = 1.3 }

-- Cylinder kit sizes in cc for each machine: what a rider could really fit to that engine.
local KIT_SIZES: { [string]: { number } } = {
	Moped_Delta_50cc = { 60, 70, 85 },
	Ring_R13 = { 60, 65, 70 }, -- a little pedal moped has little to give
	Ring_R22 = { 60, 70, 75 },
	Vierh_V6 = { 60, 70, 80 },
	Karp_K2 = { 60, 70, 85 },
	Misk_M112 = { 140, 150, 175 },
	Kolhoz_K3M = { 190, 200, 225 },
	Pish_Planeta3 = { 365, 400, 440 },
	Pish_Jupiter3 = { 365, 400, 440 },
	Javo_634 = { 365, 390, 420 },
	Yar_Y6736 = { 700, 745, 800 },
	Dipper_D16 = { 700, 745, 800 },
}
-- Anything not listed gets kits at these multiples of the factory size.
local FALLBACK_FACTORS: { [string]: { number } } = {
	Mopeds = { 1.2, 1.4, 1.6 },
	Motorcycles = { 1.1, 1.2, 1.35 },
	Sidecars = { 1.1, 1.2, 1.3 },
}
local CYLINDER_POWER_EXPONENT = 0.6

local function roundTo(value: number, step: number): number
	return math.floor(value / step + 0.5) * step
end

function Upgrades.find(id: any): Slot?
	for _, slot in ipairs(Upgrades.list) do
		if slot.id == id then
			return slot
		end
	end
	return nil
end

function Upgrades.maxTier(slot: Slot): number
	return #slot.prices
end

-- The three kit sizes (cc) for a machine.
function Upgrades.kitSizes(vehicleId: string, category: string, stockCc: number): { number }
	local listed = KIT_SIZES[vehicleId]
	if listed then
		return listed
	end
	local list: { number } = {}
	for index, factor in ipairs(FALLBACK_FACTORS[category] or FALLBACK_FACTORS.Motorcycles) do
		list[index] = roundTo(stockCc * factor, 5)
	end
	return list
end

-- Size in cc of the cylinder with this part number (0 gives the factory size).
function Upgrades.cylinderCc(kits: { number }, stockCc: number, tier: number): number
	return if tier <= 0 then stockCc else (kits[math.min(tier, #kits)] or stockCc)
end

-- Price of a part, or nil when there is no such part.
function Upgrades.price(slot: Slot, category: string, tier: number): number?
	local base = slot.prices[tier]
	return if base then math.floor(base * (CATEGORY_PRICE[category] or 1) / 5 + 0.5) * 5 else nil
end

-- Rubles paid for taking off a part you are replacing.
function Upgrades.sellBack(slot: Slot, category: string, tier: number): number
	local price = Upgrades.price(slot, category, tier)
	return if price then math.floor(price * Upgrades.sellBackShare / 5) * 5 else 0
end

local CARBS: { [string]: { string } } = {
	Mopeds = { "Re-jetted stock carburettor", "16 mm sport carburettor", "19 mm racing carburettor" },
	Motorcycles = { "Re-jetted stock carburettor", "28 mm sport carburettor", "32 mm racing carburettor" },
}
local TYRES = { "Sport tread tyres", "Soft compound tyres", "Road racing tyres" }

-- The three parts of a slot, with the numbers they change. stockCc is the factory engine size.
function Upgrades.parts(slot: Slot, vehicleId: string, category: string, stockCc: number): { Part }
	local id = slot.id
	if id == "cylinder" then
		local list: { Part } = {}
		for tier = 1, 3 do
			local size = Upgrades.cylinderCc(Upgrades.kitSizes(vehicleId, category, stockCc), stockCc, tier)
			local power = (size / stockCc) ^ CYLINDER_POWER_EXPONENT
			list[tier] = {
				name = `{size}cc cylinder kit`,
				detail = string.format("%dcc from %dcc: +%d%% power, runs hotter", size, stockCc, math.floor((power - 1) * 100 + 0.5)),
			}
		end
		return list
	elseif id == "cooling" then
		return {
			{ name = "Finned cylinder head", detail = "+18% cooling airflow" },
			{ name = "Finned head and barrel", detail = "+36% cooling airflow" },
			{ name = "Full cooling kit with shroud", detail = "+54% cooling airflow" },
		}
	elseif id == "ignition" then
		return {
			{ name = "Electronic ignition", detail = "+2% power, kick starts catch more often" },
			{ name = "Sport coil and plug cap", detail = "+4% power, kick starts catch more often" },
			{ name = "Racing CDI unit", detail = "+6% power, kick starts catch almost every time" },
		}
	elseif id == "carb" then
		local names = CARBS[category] or CARBS.Motorcycles
		return {
			{ name = names[1], detail = "+3% power" },
			{ name = names[2], detail = "+6% power" },
			{ name = names[3], detail = "+9% power" },
		}
	elseif id == "airfilter" then
		return {
			{ name = "Foam sock filter", detail = "+2.5% power" },
			{ name = "Cone filter", detail = "+5% power" },
			{ name = "Velocity stack and cone filter", detail = "+7.5% power" },
		}
	elseif id == "exhaust" then
		return {
			{ name = "Sport silencer", detail = "+4% power, revs 150 rpm higher" },
			{ name = "Expansion chamber", detail = "+8% power, revs 300 rpm higher" },
			{ name = "Racing expansion pipe", detail = "+12% power, revs 450 rpm higher" },
		}
	elseif id == "gearing" then
		return {
			{ name = "Front sprocket +1 tooth", detail = "+5% top gearing" },
			{ name = "Front sprocket +2 teeth", detail = "+10% top gearing" },
			{ name = "Front sprocket +3 teeth", detail = "+15% top gearing" },
		}
	elseif id == "brakes" then
		return {
			{ name = "Sintered brake shoes", detail = "+17% stopping power" },
			{ name = "Drilled drum and braided cable", detail = "+34% stopping power" },
			{ name = "Twin-shoe racing brake", detail = "+51% stopping power" },
		}
	elseif id == "suspension" then
		return {
			{ name = "Stiffer fork springs", detail = "10% more travel, firmer damping" },
			{ name = "Uprated shock absorbers", detail = "20% more travel, firmer damping" },
			{ name = "Adjustable shock absorbers", detail = "30% more travel, firmest damping" },
		}
	end
	return {
		{ name = TYRES[1], detail = "+8% grip" },
		{ name = TYRES[2], detail = "+16% grip" },
		{ name = TYRES[3], detail = "+24% grip" },
	}
end

-- Power relative to stock. The single source of truth for the engine model and the shop.
-- The cylinder kit scales with its size, so the machine's kit sizes and factory size are needed.
function Upgrades.powerMultiplier(tuning: Tuning?, kits: { number }?, stockCc: number?): number
	local function tier(id: string): number
		return if tuning then tuning[id] or 0 else 0
	end
	local cylinder = 1
	if tier("cylinder") > 0 and kits and stockCc then
		cylinder = (Upgrades.cylinderCc(kits, stockCc, tier("cylinder")) / stockCc) ^ CYLINDER_POWER_EXPONENT
	end
	return cylinder
		* (1 + 0.04 * tier("exhaust"))
		* (1 + 0.03 * tier("carb"))
		* (1 + 0.025 * tier("airfilter"))
		* (1 + 0.02 * tier("ignition"))
end

-- Chance that one kick on the pedal catches, before the engine's own condition is counted.
function Upgrades.kickChance(tuning: Tuning?): number
	local ignition = if tuning then tuning.ignition or 0 else 0
	return math.min(0.97, 0.7 + 0.1 * ignition)
end

-- Key of a part waiting in the bag.
function Upgrades.bagKey(slotId: string, tier: number): string
	return `{slotId}:{tier}`
end

function Upgrades.parseBagKey(key: string): (string?, number?)
	local slotId, tier = string.match(key, "^(%a+):(%d+)$")
	return slotId, tonumber(tier)
end

-- nil when part `tier` of this slot may be fitted, otherwise the reason it may not.
-- `levels` holds the part numbers already fitted (or already paid for, when buying).
function Upgrades.blocked(slot: Slot, tier: number, levels: Tuning?): string?
	for needId, reason in pairs(slot.needs or {}) do
		local have = if levels then levels[needId] or 0 else 0
		if have < tier then
			local other = Upgrades.find(needId)
			local name = if other then other.name else needId
			return `{reason}: fit {name} part {tier} (or better) first`
		end
	end
	return nil
end

return table.freeze(Upgrades)
