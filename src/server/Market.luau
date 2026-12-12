--!strict
-- The bike market. Two ways to sell a bike, both only at the market lot or the sell spot:
--   * to the dealer, who pays a fixed offer straight away;
--   * listed for other players, who can buy it for the price the seller sets.
-- A listed bike stays in the seller's garage (and cannot be ridden) until it sells or the listing is cancelled.
-- Listings live on this server and disappear when the seller leaves, so nothing can be lost.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VehicleRoster = require(ReplicatedStorage.Shared.VehicleDefinitions.VehicleRoster)
local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)
local Unlocks = require(ReplicatedStorage.Shared.Progression.Unlocks)
local Progression = require(script.Parent.Progression)

local Market = {}

type Listing = {
	id: number,
	seller: Player?, -- nil for the local sellers, who are not players
	sellerName: string,
	vehicleId: string,
	price: number,
	parts: number, -- fitted upgrade levels
	condition: number,
	tuning: { [string]: number }?, -- only kept for local sellers' bikes
}

local MIN_PRICE, MAX_PRICE = 10, 999999
local MAX_LISTINGS_PER_PLAYER = 12
local RANGE = 45
-- The market always has local sellers with a bike each. When one sells, another turns up a little later.
-- There is no fixed list: names and bikes are made up as they arrive, and the number is just this setting.
local LOCAL_SELLERS = 10
local RESTOCK_SECONDS = { 45, 150 }
local LOCAL_NAMES = {
	"Jonas", "Petras", "Antanas", "Vytautas", "Algis", "Rimas", "Stasys", "Kazys", "Romas", "Juozas", "Henrikas", "Bronius",
	"Albinas", "Zigmas", "Vladas", "Edmundas", "Gintaras", "Aloyzas", "Mindaugas", "Leonas", "Arvydas", "Vincas",
}
local random = Random.new()
local listings: { [number]: Listing } = {}
local nextId = 1
local lastCall: { [Player]: number } = {}

local function findSpec(id: any): VehicleRoster.VehicleSpec?
	for _, spec in ipairs(VehicleRoster) do
		if spec.id == id then
			return spec
		end
	end
	return nil
end

local function publish()
	local rows = {}
	for _, listing in pairs(listings) do
		table.insert(rows, {
			id = listing.id, seller = if listing.seller then listing.seller.UserId else 0, sellerName = listing.sellerName, vehicleId = listing.vehicleId,
			price = listing.price, parts = listing.parts, condition = listing.condition,
		})
	end
	table.sort(rows, function(a, b)
		return a.id < b.id
	end)
	Workspace:SetAttribute("MarketListings", HttpService:JSONEncode(rows))
end

local function listingOf(player: Player, vehicleId: string): Listing?
	for _, listing in pairs(listings) do
		if listing.seller == player and listing.vehicleId == vehicleId then
			return listing
		end
	end
	return nil
end

function Market.isListed(player: Player, vehicleId: string): boolean
	return listingOf(player, vehicleId) ~= nil
end

local function cheapestBike(): number
	local cheapest = math.huge
	for _, spec in ipairs(VehicleRoster) do
		cheapest = math.min(cheapest, Unlocks.price(spec))
	end
	return cheapest
end

local function addLocalSeller()
	local spec = VehicleRoster[random:NextInteger(1, #VehicleRoster)]
	local condition = random:NextInteger(45, 98)
	local tuning: { [string]: number } = {}
	local levels = 0
	for _, upgrade in ipairs(Upgrades.list) do
		-- Most used bikes are close to stock; a few have been worked on
		if random:NextNumber() < 0.3 then
			tuning[upgrade.id] = random:NextInteger(1, 2)
			levels += tuning[upgrade.id]
		end
	end
	local offer = Unlocks.dealerOffer(spec, condition, Upgrades.partsValue(tuning, spec.category))
	-- Local sellers ask more than the dealer pays, but less than a new bike costs
	local price = math.floor(offer * random:NextNumber(1.3, 1.9) / 5 + 0.5) * 5
	price = math.clamp(price, offer + 5, math.max(offer + 5, Unlocks.price(spec) - 5))
	listings[nextId] = {
		id = nextId, seller = nil, sellerName = LOCAL_NAMES[random:NextInteger(1, #LOCAL_NAMES)], vehicleId = spec.id,
		price = price, parts = levels, condition = condition, tuning = tuning,
	}
	nextId += 1
end

local function restockLater()
	task.delay(random:NextNumber(RESTOCK_SECONDS[1], RESTOCK_SECONDS[2]), function()
		local count = 0
		for _, listing in pairs(listings) do
			if not listing.seller then
				count += 1
			end
		end
		if count < LOCAL_SELLERS then
			addLocalSeller()
			publish()
		end
	end)
end

local function nearMarket(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, name in ipairs({ "MarketPosition", "SellSpotPosition" }) do
		local spot = Workspace:GetAttribute(name)
		if typeof(spot) == "Vector3" and (root.Position - spot).Magnitude <= RANGE then
			return true
		end
	end
	return false
end

-- deps.removeSpawned(player, vehicleId) puts away the player's bike in the world if it is that model.
function Market.start(remotes: Instance, deps: { removeSpawned: (Player, string) -> () })
	local remote = (remotes:FindFirstChild("Market") or Instance.new("RemoteEvent")) :: RemoteEvent
	remote.Name = "Market"
	remote.Parent = remotes
	for _ = 1, LOCAL_SELLERS do
		addLocalSeller()
	end
	publish()

	local function say(player: Player, ok: boolean, message: string)
		remote:FireClient(player, ok, message)
	end

	remote.OnServerEvent:Connect(function(player, action, a, b)
		if typeof(action) ~= "string" then
			return
		end
		-- One action every quarter second at most
		local now = os.clock()
		if now - (lastCall[player] or 0) < 0.25 then
			return
		end
		lastCall[player] = now
		if not nearMarket(player) then
			say(player, false, "Go to the bike market or the sell spot first.")
			return
		end
		local spec = if action == "buy" then nil else findSpec(a)

		if action == "list" then
			local price = b
			if not spec or typeof(price) ~= "number" or price ~= price then
				return
			end
			price = math.floor(price)
			if price < MIN_PRICE or price > MAX_PRICE then
				say(player, false, `Set a price between {MIN_PRICE} and {MAX_PRICE} rubles.`)
			elseif not Progression.owns(player, spec.id) then
				say(player, false, "You do not own that bike.")
			elseif listingOf(player, spec.id) then
				say(player, false, "It is already for sale.")
			else
				local count = 0
				for _, listing in pairs(listings) do
					if listing.seller == player then
						count += 1
					end
				end
				if count >= MAX_LISTINGS_PER_PLAYER then
					say(player, false, "You have too many bikes listed.")
					return
				end
				deps.removeSpawned(player, spec.id)
				listings[nextId] = {
					id = nextId, seller = player, sellerName = player.DisplayName, vehicleId = spec.id, price = price,
					parts = 0, condition = Progression.condition(player, spec.id),
				}
				local tuning = Progression.tuning(player, spec.id)
				local levels = 0
				for _, upgrade in ipairs(Upgrades.list) do
					levels += tuning[upgrade.id] or 0
				end
				listings[nextId].parts = levels
				nextId += 1
				publish()
				say(player, true, `{spec.name} is for sale at {price} rubles.`)
			end
		elseif action == "cancel" then
			local listing = if spec then listingOf(player, spec.id) else nil
			if listing and spec then
				listings[listing.id] = nil
				publish()
				say(player, true, `{spec.name} is off the market.`)
			end
		elseif action == "sell" then
			if not spec then
				return
			end
			local offer = Progression.dealerOffer(player, spec)
			if not offer then
				say(player, false, "You do not own that bike.")
			elseif listingOf(player, spec.id) then
				say(player, false, "Take it off the market first.")
			elseif Progression.ownedCount(player) <= 1 and Progression.rubles(player) + offer < cheapestBike() then
				say(player, false, "That is your only bike and the dealer's offer would not buy you another. List it for a better price instead.")
			else
				deps.removeSpawned(player, spec.id)
				if Progression.removeBike(player, spec.id) then
					Progression.pay(player, offer)
					Progression.saveNow(player)
					say(player, true, `Sold the {spec.name} to the dealer for {offer} rubles.`)
				end
			end
		elseif action == "buy" then
			local listing = if typeof(a) == "number" then listings[a] else nil
			local bikeSpec = if listing then findSpec(listing.vehicleId) else nil
			if not listing or not bikeSpec then
				say(player, false, "That bike is no longer for sale.")
			elseif listing.seller == player then
				say(player, false, "That is your own bike.")
			elseif Progression.owns(player, listing.vehicleId) then
				say(player, false, `You already own a {bikeSpec.name}.`)
			elseif not Progression.spend(player, listing.price) then
				say(player, false, "You cannot afford it.")
			else
				local seller = listing.seller
				local taken = if not seller then { tuning = listing.tuning or {}, condition = listing.condition }
					elseif seller.Parent == Players then Progression.removeBike(seller, listing.vehicleId) else nil
				if not taken then
					Progression.pay(player, listing.price) -- refund: the sale fell through
					listings[listing.id] = nil
					publish()
					say(player, false, "The seller no longer has it.")
					return
				end
				if not Progression.addBike(player, listing.vehicleId, taken) then
					-- The buyer's garage could not take it: put everything back
					Progression.pay(player, listing.price)
					if seller and seller.Parent == Players then
						Progression.addBike(seller, listing.vehicleId, taken)
					end
					say(player, false, "The sale fell through. You were not charged.")
					return
				end
				if seller then
					deps.removeSpawned(seller, listing.vehicleId)
				end
				listings[listing.id] = nil
				if seller then
					Progression.pay(seller, listing.price)
					say(seller, true, `Your {bikeSpec.name} sold for {listing.price} rubles.`)
				else
					restockLater()
				end
				publish()
				Progression.saveNow(player)
				if seller then
					Progression.saveNow(seller)
				end
				say(player, true, `The {bikeSpec.name} is yours! Pick it from the garage.`)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
		local changed = false
		for id, listing in pairs(listings) do
			if listing.seller == player then
				listings[id] = nil
				changed = true
			end
		end
		if changed then
			publish()
		end
	end)
end

return Market
