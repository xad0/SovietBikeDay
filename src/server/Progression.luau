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
		rubles = Upgrades.startingRubles, earned = 0, vehicles = {}, owned = {}, condition = {}, loaded = false, dirty = false,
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
				owned = profile.owned, condition = profile.condition,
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

function Progression.buy(player: Player, vehicleId: string, category: string, upgradeId: any): (boolean, string)
	local profile = profiles[player]
	local upgrade = Upgrades.find(upgradeId)
	if not profile or not upgrade then
		return false, "Your garage is still loading."
	end
	if not Progression.canUse(player, vehicleId) then
		return false, "Unlock this vehicle first."
	end
	local tuning = profile.vehicles[vehicleId] or {}
	local current = tuning[upgrade.id] or 0
	local price = Upgrades.price(upgrade, category, current)
	if not price then
		return false, "Already fully upgraded."
	end
	local blocked = Upgrades.blocked(upgrade, tuning)
	if blocked then
		return false, blocked
	end
	if profile.rubles < price then
		return false, `You need {price - profile.rubles} more rubles. Go for a ride!`
	end
	profile.rubles -= price
	tuning[upgrade.id] = current + 1
	profile.vehicles[vehicleId] = tuning
	profile.dirty = true
	publish(player, profile)
	return true, `{upgrade.name} level {current + 1} fitted.`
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
