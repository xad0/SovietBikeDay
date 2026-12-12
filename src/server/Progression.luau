--!strict
-- Rubles and upgrades per player, saved between visits. Only the server changes them.
-- The client reads the "Rubles" and "Upgrades" (JSON) attributes on its Player.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)
local Unlocks = require(ReplicatedStorage.Shared.Progression.Unlocks)
local Access = require(script.Parent.Access)

export type Tuning = { [string]: number }
type Profile = {
	rubles: number,
	earned: number, -- lifetime rubles earned by riding; sets the rank
	vehicles: { [string]: Tuning },
	owned: { [string]: boolean }, -- vehicles bought with rubles
	condition: { [string]: number }, -- engine health per vehicle, 0-100
	stock: { [string]: { [string]: number } }, -- parts bought but not yet fitted: vehicle id -> upgrade id -> count
	version: number,
	loaded: boolean,
	dirty: boolean,
}

local STORE_NAME = "SovietBikeDayProgress_v1"
local AUTOSAVE_SECONDS = 120

local Progression = {}

local profiles: { [Player]: Profile } = {}
local distance: { [Player]: number } = {}
local store: DataStore? = nil

local function publish(player: Player, profile: Profile)
	player:SetAttribute("Rubles", profile.rubles)
	player:SetAttribute("Upgrades", HttpService:JSONEncode(profile.vehicles))
	player:SetAttribute("Owned", HttpService:JSONEncode(profile.owned))
	player:SetAttribute("Condition", HttpService:JSONEncode(profile.condition))
	player:SetAttribute("Stock", HttpService:JSONEncode(profile.stock))
	player:SetAttribute("Earned", profile.earned)
	player:SetAttribute("Rank", Unlocks.rank(profile.earned))
end

-- Income shared by riding and bonuses: counts towards the rank as well as the balance.
local function earn(player: Player, profile: Profile, rubles: number)
	profile.rubles += rubles
	profile.earned += rubles
	profile.dirty = true
	player:SetAttribute("Rubles", profile.rubles)
	player:SetAttribute("Earned", profile.earned)
	local rank = Unlocks.rank(profile.earned)
	if player:GetAttribute("Rank") ~= rank then
		player:SetAttribute("Rank", rank)
	end
end

local function retry(action: () -> ()): boolean
	for attempt = 1, 3 do
		local ok, failure = pcall(action)
		if ok then
			return true
		end
		warn("[Progression] DataStore request failed: " .. tostring(failure))
		task.wait(attempt)
	end
	return false
end

local function load(player: Player)
	local profile: Profile = {
		rubles = Upgrades.startingRubles, earned = 0, vehicles = {}, owned = {}, condition = {}, stock = {}, version = 2, loaded = false, dirty = false,
	}
	local saved: any = nil
	local ok = store ~= nil and retry(function()
		saved = (store :: DataStore):GetAsync(tostring(player.UserId))
	end)
	if player.Parent ~= Players then
		return
	end
	if ok then
		-- Without a successful read nothing is ever written, so a bad load cannot wipe a save.
		profile.loaded = true
		if type(saved) == "table" then
			profile.rubles = tonumber(saved.rubles) or profile.rubles
			profile.vehicles = if type(saved.vehicles) == "table" then saved.vehicles else {}
			profile.earned = tonumber(saved.earned) or 0
			profile.owned = if type(saved.owned) == "table" then saved.owned else {}
			profile.condition = if type(saved.condition) == "table" then saved.condition else {}
			profile.stock = if type(saved.stock) == "table" then saved.stock else {}
			-- Saves from before bikes had to be bought: the starter was free, so keep it for those players.
			if saved.version ~= 2 then
				profile.owned[Unlocks.starterId] = true
				profile.dirty = true
			end
		end
	end
	profiles[player] = profile
	publish(player, profile)
end

local function save(player: Player)
	local profile = profiles[player]
	if not store or not profile or not profile.loaded or not profile.dirty then
		return
	end
	profile.dirty = false
	local ok = retry(function()
		(store :: DataStore):UpdateAsync(tostring(player.UserId), function()
			return {
				rubles = profile.rubles, earned = profile.earned, vehicles = profile.vehicles,
				owned = profile.owned, condition = profile.condition, stock = profile.stock, version = 2,
			}
		end)
	end)
	if not ok then
		profile.dirty = true
	end
end

-- Saves now instead of waiting for the next autosave: used after trades so a crash cannot undo a sale.
function Progression.saveNow(player: Player)
	task.spawn(save, player)
end

function Progression.ownedCount(player: Player): number
	local profile = profiles[player]
	local count = 0
	if profile then
		for _, owned in pairs(profile.owned) do
			if owned == true then
				count += 1
			end
		end
	end
	return count
end

function Progression.rubles(player: Player): number
	local profile = profiles[player]
	return if profile then profile.rubles else 0
end

function Progression.tuning(player: Player, vehicleId: string): Tuning
	local profile = profiles[player]
	return if profile then table.clone(profile.vehicles[vehicleId] or {}) else {}
end

-- Called while a player rides; distance is in studs.
function Progression.addDistance(player: Player, studs: number)
	local profile = profiles[player]
	if not profile then
		return
	end
	local total = (distance[player] or 0) + studs
	local earned = math.floor(total / Upgrades.studsPerRuble)
	distance[player] = total - earned * Upgrades.studsPerRuble
	if earned > 0 then
		earn(player, profile, earned)
	end
end

-- Bonus rubles, such as air time. Only server code calls this; the cap guards against a bad amount.
local MAX_AWARD = 100
function Progression.award(player: Player, rubles: number): boolean
	local profile = profiles[player]
	if not profile or rubles ~= rubles then
		return false
	end
	local amount = math.floor(math.clamp(rubles, 0, MAX_AWARD))
	if amount < 1 then
		return false
	end
	earn(player, profile, amount)
	return true
end

-- Owner/approved-player money menu. Only AdminMenu calls these, and each re-checks the permission.
local MAX_BALANCE = 999999999
local infinite: { [Player]: boolean } = {}

local function topUp(player: Player)
	local profile = profiles[player]
	if profile and infinite[player] and profile.rubles < MAX_BALANCE then
		profile.rubles = MAX_BALANCE
		profile.dirty = true
		player:SetAttribute("Rubles", profile.rubles)
	end
end

function Progression.adminGrant(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not Access.isAdmin(player) or not profile or amount ~= amount then
		return false
	end
	-- Granted money is a balance only: it does not count towards the rank.
	profile.rubles = math.min(MAX_BALANCE, profile.rubles + math.floor(math.clamp(amount, 0, MAX_BALANCE)))
	profile.dirty = true
	player:SetAttribute("Rubles", profile.rubles)
	return true
end

function Progression.setInfinite(player: Player, on: boolean): boolean
	if not Access.isAdmin(player) or not profiles[player] then
		return false
	end
	infinite[player] = if on then true else nil
	topUp(player)
	return true
end

function Progression.isInfinite(player: Player): boolean
	return infinite[player] == true
end

-- Anything bought, or anything at all for the owner and approved players. Nobody starts with a bike.
function Progression.canUse(player: Player, vehicleId: string): boolean
	if Access.isAdmin(player) then
		return true
	end
	local profile = profiles[player]
	return profile ~= nil and profile.owned[vehicleId] == true
end

-- Rubles worth of upgrades fitted to a bike (what they cost new).
function Progression.partsValue(player: Player, vehicleId: string, category: string): number
	local profile = profiles[player]
	return Upgrades.partsValue(if profile then profile.vehicles[vehicleId] else nil, category)
end

-- True when the player has bought this model (approval does not count: only what is in the garage can be sold).
function Progression.owns(player: Player, vehicleId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.owned[vehicleId] == true
end

-- What the dealer would pay for this bike now, or nil if the player does not own it.
function Progression.dealerOffer(player: Player, spec: Unlocks.Spec): number?
	local profile = profiles[player]
	if not profile or profile.owned[spec.id] ~= true then
		return nil
	end
	return Unlocks.dealerOffer(spec, profile.condition[spec.id] or 100, Progression.partsValue(player, spec.id, spec.category))
end

-- Takes a bike out of the garage, with its fitted parts and wear. Returns what it was (for a buyer) or nil.
function Progression.removeBike(player: Player, vehicleId: string): ({ tuning: Tuning, condition: number }?)
	local profile = profiles[player]
	if not profile or profile.owned[vehicleId] ~= true then
		return nil
	end
	local taken = { tuning = table.clone(profile.vehicles[vehicleId] or {}), condition = profile.condition[vehicleId] or 100 }
	profile.owned[vehicleId] = nil
	profile.vehicles[vehicleId] = nil
	profile.condition[vehicleId] = nil
	profile.dirty = true
	publish(player, profile)
	return taken
end

-- Puts a bike in the garage as bought, keeping the parts and wear it had. False if the model is already owned.
function Progression.addBike(player: Player, vehicleId: string, bike: { tuning: Tuning, condition: number }?): boolean
	local profile = profiles[player]
	if not profile or profile.owned[vehicleId] == true then
		return false
	end
	profile.owned[vehicleId] = true
	if bike then
		profile.vehicles[vehicleId] = if next(bike.tuning) then bike.tuning else nil
		profile.condition[vehicleId] = if bike.condition >= 100 then nil else bike.condition
	end
	profile.dirty = true
	publish(player, profile)
	return true
end

-- Pays rubles that do not count towards rank (sales are not income from riding).
function Progression.pay(player: Player, amount: number)
	local profile = profiles[player]
	if not profile or amount ~= amount then
		return
	end
	profile.rubles = math.min(MAX_BALANCE, profile.rubles + math.floor(math.clamp(amount, 0, MAX_BALANCE)))
	profile.dirty = true
	player:SetAttribute("Rubles", profile.rubles)
end

function Progression.unlock(player: Player, spec: Unlocks.Spec, name: string): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "Your garage is still loading."
	end
	if Progression.canUse(player, spec.id) then
		return false, "You already have this one."
	end
	local needed = Unlocks.tier(spec)
	local rank = Unlocks.rank(profile.earned)
	if rank < needed then
		return false, `Needs rank {Unlocks.rankNames[needed]}. Keep riding to rank up.`
	end
	local price = Unlocks.price(spec)
	if profile.rubles < price then
		return false, `You need {price - profile.rubles} more rubles for the {name}.`
	end
	profile.rubles -= price
	profile.owned[spec.id] = true
	profile.dirty = true
	publish(player, profile)
	return true, `{name} is yours! Pick it from the garage.`
end

-- Pays for fuel and servicing. Fails (and takes nothing) when the player cannot afford it.
function Progression.spend(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or amount ~= amount or amount < 0 then
		return false
	end
	amount = math.ceil(amount)
	if profile.rubles < amount then
		return false
	end
	profile.rubles -= amount
	profile.dirty = true
	player:SetAttribute("Rubles", profile.rubles)
	return true
end

function Progression.condition(player: Player, vehicleId: string): number
	local profile = profiles[player]
	return if profile then profile.condition[vehicleId] or 100 else 100
end

function Progression.setCondition(player: Player, vehicleId: string, health: number)
	local profile = profiles[player]
	if not profile or health ~= health then
		return
	end
	health = math.clamp(math.floor(health), 0, 100)
	if (profile.condition[vehicleId] or 100) == health then
		return
	end
	profile.condition[vehicleId] = if health >= 100 then nil else health
	profile.dirty = true
	player:SetAttribute("Condition", HttpService:JSONEncode(profile.condition))
end

function Progression.repair(player: Player, vehicleId: string, category: string): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "Your garage is still loading."
	end
	local health = profile.condition[vehicleId] or 100
	if health >= 100 then
		return false, "The engine is already sound."
	end
	local price = Unlocks.repairPrice(health, category)
	if profile.rubles < price then
		return false, `You need {price - profile.rubles} more rubles for an engine rebuild.`
	end
	profile.rubles -= price
	profile.condition[vehicleId] = nil
	profile.dirty = true
	publish(player, profile)
	return true, `Engine rebuilt for {price} rubles.`
end

-- Levels of an upgrade the player has paid for: fitted plus waiting in the bag.
local function bagged(profile: Profile, vehicleId: string, upgradeId: string): number
	local stock = profile.stock[vehicleId]
	return if stock then stock[upgradeId] or 0 else 0
end

-- Fitted levels plus bagged ones, so the next purchase is priced and gated on what is already paid for.
local function paidLevels(profile: Profile, vehicleId: string): Tuning
	local levels = table.clone(profile.vehicles[vehicleId] or {})
	for upgradeId, count in pairs(profile.stock[vehicleId] or {}) do
		levels[upgradeId] = (levels[upgradeId] or 0) + count
	end
	return levels
end

-- Buying puts the part in the bag; it only works on the bike once it is fitted at the workbench.
-- A higher tier can be bought straight away: only that tier is paid for, the lower ones are skipped.
function Progression.buy(player: Player, vehicleId: string, category: string, upgradeId: any, tier: any): (boolean, string)
	local profile = profiles[player]
	local upgrade = Upgrades.find(upgradeId)
	if not profile or not upgrade then
		return false, "Your garage is still loading."
	end
	if not Progression.canUse(player, vehicleId) then
		return false, "Unlock this vehicle first."
	end
	local levels = paidLevels(profile, vehicleId)
	local current = levels[upgrade.id] or 0
	local target = if type(tier) == "number" and tier == math.floor(tier) then tier else current + 1
	if target > #upgrade.prices or target <= current then
		return false, if current >= #upgrade.prices then "Already fully upgraded." else "You already have that tier or better."
	end
	local price = Upgrades.price(upgrade, category, target - 1)
	if not price then
		return false, "Already fully upgraded."
	end
	local blocked = Upgrades.blocked(upgrade, levels, target)
	if blocked then
		return false, blocked
	end
	if profile.rubles < price then
		return false, `You need {price - profile.rubles} more rubles. Go for a ride!`
	end
	profile.rubles -= price
	local stock = profile.stock[vehicleId] or {}
	-- The bag counts levels above what is fitted, so a jump of two adds two and fits in one go.
	stock[upgrade.id] = (stock[upgrade.id] or 0) + (target - current)
	profile.stock[vehicleId] = stock
	profile.dirty = true
	publish(player, profile)
	return true, `{upgrade.name} level {target} bought. Fit it at the workbench in your garage.`
end

-- Fits one bagged part. The caller checks that the player is at the workbench.
function Progression.install(player: Player, vehicleId: string, upgradeId: any): (boolean, string)
	local profile = profiles[player]
	local upgrade = Upgrades.find(upgradeId)
	if not profile or not upgrade then
		return false, "Your garage is still loading."
	end
	if not Progression.canUse(player, vehicleId) then
		return false, "Unlock this vehicle first."
	end
	if bagged(profile, vehicleId, upgrade.id) < 1 then
		return false, `You have no {upgrade.name} to fit. Buy one at the parts shop.`
	end
	local tuning = profile.vehicles[vehicleId] or {}
	local stock = profile.stock[vehicleId] :: { [string]: number }
	-- Everything in the bag for this part goes on together, so a skipped tier is never fitted.
	local level = math.min((tuning[upgrade.id] or 0) + stock[upgrade.id], #upgrade.prices)
	local blocked = Upgrades.blocked(upgrade, tuning, level)
	if blocked then
		return false, blocked
	end
	stock[upgrade.id] = nil
	if next(stock) == nil then
		profile.stock[vehicleId] = nil
	end
	tuning[upgrade.id] = level
	profile.vehicles[vehicleId] = tuning
	profile.dirty = true
	publish(player, profile)
	return true, `{upgrade.name} level {level} fitted.`
end

function Progression.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Progression] Saving is unavailable; publish the place and enable API access to keep progress.")
	end
	Players.PlayerAdded:Connect(load)
	-- Keeps an "infinite rubles" balance full after every purchase.
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("Rubles"):Connect(function()
			topUp(player)
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		distance[player] = nil
		infinite[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in pairs(profiles) do
				task.spawn(save, player)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

return table.freeze(Progression)
