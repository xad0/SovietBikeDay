--!strict
-- Rubles and upgrades per player, saved between visits. Only the server changes them.
-- The client reads the "Rubles" and "Upgrades" (JSON) attributes on its Player.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)

export type Tuning = { [string]: number }
type Profile = { rubles: number, vehicles: { [string]: Tuning }, loaded: boolean, dirty: boolean }

local STORE_NAME = "SovietBikeDayProgress_v1"
local AUTOSAVE_SECONDS = 120

local Progression = {}

local profiles: { [Player]: Profile } = {}
local distance: { [Player]: number } = {}
local store: DataStore? = nil

local function publish(player: Player, profile: Profile)
	player:SetAttribute("Rubles", profile.rubles)
	player:SetAttribute("Upgrades", HttpService:JSONEncode(profile.vehicles))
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
	local profile: Profile = { rubles = Upgrades.startingRubles, vehicles = {}, loaded = false, dirty = false }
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
			return { rubles = profile.rubles, vehicles = profile.vehicles }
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
		profile.rubles += earned
		profile.dirty = true
		player:SetAttribute("Rubles", profile.rubles)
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
	profile.rubles += amount
	profile.dirty = true
	player:SetAttribute("Rubles", profile.rubles)
	return true
end

function Progression.buy(player: Player, vehicleId: string, category: string, upgradeId: any): (boolean, string)
	local profile = profiles[player]
	local upgrade = Upgrades.find(upgradeId)
	if not profile or not upgrade then
		return false, "Your garage is still loading."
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
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		distance[player] = nil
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
