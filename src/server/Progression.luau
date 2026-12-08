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
	stock: { [string]: { [string]: number } }, -- parts bought but not yet fitted: vehicle id -> "slot:part number" -> 1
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

-- Older saves counted upgrade levels. Parts are now named by slot and number, so convert:
-- "engine" became the cylinder slot, and each bagged level becomes the part of that number.
local function migrate(profile: Profile)
	for _, tuning in pairs(profile.vehicles) do
		if tuning.engine ~= nil then
			tuning.cylinder = tuning.engine
			tuning.engine = nil
		end
	end
	for vehicleId, bag in pairs(profile.stock) do
		local converted: { [string]: number } = {}
		for key, count in pairs(bag) do
			if string.find(key, ":", 1, true) then
				converted[key] = 1
			else
				local slotId = if key == "engine" then "cylinder" else key
				local fitted = (profile.vehicles[vehicleId] or {})[slotId] or 0
				for offset = 1, math.max(1, math.floor(tonumber(count) or 1)) do
					if Upgrades.find(slotId) and fitted + offset <= 3 then
						converted[Upgrades.bagKey(slotId, fitted + offset)] = 1
					end
				end
			end
		end
		profile.stock[vehicleId] = if next(converted) then converted else nil
	end
end

local function load(player: Player)
	local profile: Profile = {
		rubles = Upgrades.startingRubles, earned = 0, vehicles = {}, owned = {}, condition = {}, stock = {}, loaded = false, dirty = false,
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
			migrate(profile)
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
				owned = profile.owned, condition = profile.condition, stock = profile.stock,
			}
		end)
	end)
	if not ok then
		profile.dirty = true
	end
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

-- Starter machine, anything bought, or anything at all for the owner and approved players.
function Progression.canUse(player: Player, vehicleId: string): boolean
	if Access.isAdmin(player) or vehicleId == Unlocks.starterId then
		return true
	end
	local profile = profiles[player]
	return profile ~= nil and profile.owned[vehicleId] == true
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

-- Highest part number of each slot the player has paid for: fitted or waiting in the bag.
local function paidLevels(profile: Profile, vehicleId: string): Tuning
	local levels = table.clone(profile.vehicles[vehicleId] or {})
	for key in pairs(profile.stock[vehicleId] or {}) do
		local slotId, tier = Upgrades.parseBagKey(key)
		if slotId and tier and tier > (levels[slotId] or 0) then
			levels[slotId] = tier
		end
	end
	return levels
end

local function validTier(slot: Upgrades.Slot, tier: any): number?
	local number = tonumber(tier)
	if not number or number ~= number or number % 1 ~= 0 or number < 1 or number > Upgrades.maxTier(slot) then
		return nil
	end
	return number
end

-- Buying puts the part in the bag; it only works on the bike once it is fitted at the workbench.
-- Any part better than the fitted one may be bought straight away.
function Progression.buy(player: Player, vehicleId: string, category: string, slotId: any, tierValue: any): (boolean, string)
	local profile = profiles[player]
	local slot = Upgrades.find(slotId)
	if not profile or not slot then
		return false, "Your garage is still loading."
	end
	local tier = validTier(slot, tierValue)
	if not tier then
		return false, "There is no such part."
	end
	if not Progression.canUse(player, vehicleId) then
		return false, "Unlock this vehicle first."
	end
	local fitted = (profile.vehicles[vehicleId] or {})[slot.id] or 0
	if tier <= fitted then
		return false, "Your bike already has a part this good or better."
	end
	local key = Upgrades.bagKey(slot.id, tier)
	local bag = profile.stock[vehicleId] or {}
	if bag[key] then
		return false, "That part is already in your bag. Fit it at the workbench."
	end
	local price = Upgrades.price(slot, category, tier)
	if not price then
		return false, "There is no such part."
	end
	local blocked = Upgrades.blocked(slot, tier, paidLevels(profile, vehicleId))
	if blocked then
		return false, blocked
	end
	if profile.rubles < price then
		return false, `You need {price - profile.rubles} more rubles. Go for a ride!`
	end
	profile.rubles -= price
	bag[key] = 1
	profile.stock[vehicleId] = bag
	profile.dirty = true
	publish(player, profile)
	return true, "Part bought. Fit it at the workbench in your garage."
end

-- Fits one bagged part, replacing the one on the bike (which is sold back for a little).
-- The caller checks that the player is at the workbench.
function Progression.install(player: Player, vehicleId: string, category: string, slotId: any, tierValue: any): (boolean, string)
	local profile = profiles[player]
	local slot = Upgrades.find(slotId)
	if not profile or not slot then
		return false, "Your garage is still loading."
	end
	local tier = validTier(slot, tierValue)
	if not tier then
		return false, "There is no such part."
	end
	if not Progression.canUse(player, vehicleId) then
		return false, "Unlock this vehicle first."
	end
	local key = Upgrades.bagKey(slot.id, tier)
	local stock = profile.stock[vehicleId]
	if not stock or not stock[key] then
		return false, "You do not have that part. Buy it at the parts shop."
	end
	local tuning = profile.vehicles[vehicleId] or {}
	local old = tuning[slot.id] or 0
	if tier <= old then
		return false, "Your bike already has a part this good or better."
	end
	local blocked = Upgrades.blocked(slot, tier, tuning)
	if blocked then
		return false, blocked
	end
	stock[key] = nil
	if next(stock) == nil then
		profile.stock[vehicleId] = nil
	end
	tuning[slot.id] = tier
	profile.vehicles[vehicleId] = tuning
	local refund = if old > 0 then Upgrades.sellBack(slot, category, old) else 0
	if refund > 0 then
		profile.rubles += refund
	end
	profile.dirty = true
	publish(player, profile)
	return true, if refund > 0 then `Part fitted. The old one sold for {refund} rubles.` else "Part fitted."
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
