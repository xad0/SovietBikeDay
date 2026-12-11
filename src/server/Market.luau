--!nonstrict
-- The second-hand bike market. A yard of private sellers offers a few used machines, renewed every ten
-- minutes. Each bike has defects: some you can see at a glance, others only come out if you pay to
-- inspect the right part. Sellers ask a price that ignores what they are hiding; haggling (a timing
-- minigame on the client) can bring it down towards the seller's secret floor price.
-- The server owns every number: listings, floors, patience, prices and the purchase. The client only
-- reports how well the timing bar was hit, and that can never push a price below the seller's floor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleRoster = require(Shared:WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))
local Unlocks = require(Shared:WaitForChild("Progression"):WaitForChild("Unlocks"))
local Progression = require(script.Parent.Progression)

local Market = {}

local WINDOW_SECONDS = 600 -- how long a batch of listings lasts
local LISTINGS = 5
local LOCK_SECONDS = 300 -- a seller you angered will not talk to you for this long
local USED_DISCOUNT = 0.8 -- a used bike lists at this share of the new price before defects
local MAX_REACH = 60 -- studs from the market yard

-- ---------------------------------------------------------------- catalogue

-- cut: share of the bike's used value this defect takes off. kind: which inspection finds it.
-- cosmetic defects are always visible; the others may be hidden depending on the seller.
local DEFECTS = {
	{ key = "rust", label = "Rusty tank and mudguards", kind = "frame", cut = 0.06, cosmetic = true },
	{ key = "seat", label = "Torn seat, taped up", kind = "frame", cut = 0.03, cosmetic = true },
	{ key = "mirror", label = "Cracked mirror, no indicators", kind = "frame", cut = 0.03, cosmetic = true },
	{ key = "engine_worn", label = "Worn cylinder: low compression", kind = "engine", cut = 0.18, health = { 40, 65 } },
	{ key = "engine_scored", label = "Scored piston: will seize when hot", kind = "engine", cut = 0.28, health = { 22, 38 } },
	{ key = "plug", label = "Oily, fouled spark plug", kind = "engine", cut = 0.02, plug = { 70, 90 } },
	{ key = "clutch", label = "Clutch plates worn thin, it slips", kind = "clutch", cut = 0.08, clutch = { 55, 85 }, notMoped = true },
	{ key = "chain", label = "Chain stretched, sprockets hooked", kind = "chain", cut = 0.05, chain = { 50, 80 } },
	{ key = "tyre", label = "Rear tyre bald and leaking", kind = "chain", cut = 0.04, tyre = { 50, 75 } },
	{ key = "odometer", label = "Odometer wound back: far more wear than it shows", kind = "papers", cut = 0.1, healthPenalty = { 8, 16 } },
}

local INSPECTIONS = {
	engine = { label = "Engine and compression", price = 8 },
	clutch = { label = "Clutch", price = 6 },
	chain = { label = "Chain and tyres", price = 5 },
	papers = { label = "Papers and odometer", price = 5 },
}

-- patience: bargaining rounds before they lose interest. floor: how low (as a share of the bike's true
-- value) they will actually go. hides: chance a mechanical fault is not visible. charm: how much small talk helps.
local SELLERS = {
	{ kind = "Retired mechanic", names = { "Old Jonas", "Uncle Petras", "Viktoras" }, patience = 4, floor = 0.86, hides = 0.45, charm = 1 },
	{ kind = "Kolkhoz driver", names = { "Algis", "Romas", "Stasys" }, patience = 3, floor = 0.82, hides = 0.6, charm = 1 },
	{ kind = "Fast-talking dealer", names = { "Slick Vytas", "Kazys", "Boris" }, patience = 5, floor = 0.95, hides = 0.85, charm = 0.5 },
	{ kind = "Widow selling her husband's bike", names = { "Mrs Onute", "Mrs Birute" }, patience = 3, floor = 0.8, hides = 0.2, charm = 2 },
	{ kind = "Student in a hurry", names = { "Tomas", "Mantas", "Lukas" }, patience = 2, floor = 0.78, hides = 0.5, charm = 1 },
}

-- Tactic: base share of the current price it can take off, how well the timing bar must be hit, and
-- how wide the target zone is (a fraction of the bar).
local TACTICS = {
	lowball = { cut = 0.12, need = 0.6, zone = 0.14 },
	fair = { cut = 0.06, need = 0.4, zone = 0.24 },
	flaw = { cut = 0, need = 0.25, zone = 0.32 },
	charm = { cut = 0.03, need = 0.3, zone = 0.3 },
}

local REPLIES = {
	win = { "Hm. All right, a little off, but not a kopek more.", "You drive a hard bargain. Fine.", "Ach... take it, I need the room in the garage.", "Since you ask nicely." },
	lose = { "No. That is what it is worth.", "You are insulting the bike.", "Go and look at the others then.", "I have had better offers from the scrap yard." },
	floor = { "That is my last price. I will not go lower.", "Not one ruble less. Take it or leave it." },
	flaw = { "Yes, yes... so it has a fault. Fine, I knock something off.", "Ach, you noticed. Alright." },
	gone = { "I am done talking. Come back later.", "Enough! I am not selling to you today." },
	bluffWin = { "Wait! Wait, come back. Let us say this much.", "Alright, alright. Do not leave." },
	bluffLose = { "Suit yourself. Goodbye.", "Door is that way." },
}

-- ---------------------------------------------------------------- generation

local function round5(value: number): number
	return math.max(5, math.floor(value / 5 + 0.5) * 5)
end

local function pick(rand: Random, list: { any }): any
	return list[rand:NextInteger(1, #list)]
end

local function between(rand: Random, range: { number }): number
	return rand:NextInteger(range[1], range[2])
end

-- Listings for one ten-minute window: the same for everyone, so people can compare notes.
local function generate(window: number): { any }
	local rand = Random.new(window * 7919 + 13)
	local pool = {}
	for _, spec in ipairs(VehicleRoster) do
		if spec.id ~= Unlocks.starterId then
			table.insert(pool, spec)
		end
	end
	for index = #pool, 2, -1 do
		local swap = rand:NextInteger(1, index)
		pool[index], pool[swap] = pool[swap], pool[index]
	end
	local list = {}
	for index = 1, math.min(LISTINGS, #pool) do
		local spec = pool[index]
		local seller = pick(rand, SELLERS)
		local moped = spec.category == "Mopeds"
		local candidates = {}
		for _, defect in ipairs(DEFECTS) do
			if not (defect.notMoped and moped) then
				table.insert(candidates, defect)
			end
		end
		local defects = {}
		local wanted = rand:NextInteger(if seller.hides <= 0.25 then 0 else 1, 4)
		for _ = 1, wanted do
			if #candidates == 0 then
				break
			end
			local chosen = table.remove(candidates, rand:NextInteger(1, #candidates))
			-- An honest engine fault is rarely left for the buyer to find alone.
			local visible = chosen.cosmetic == true or rand:NextNumber() > seller.hides
			table.insert(defects, { def = chosen, visible = visible })
		end

		-- What the bike is really worth, what the seller asks, and the lowest they will take.
		local usedBase = Unlocks.price(spec) * USED_DISCOUNT
		local totalCut, visibleCut = 0, 0
		local state = { health = rand:NextInteger(86, 99), clutch = rand:NextInteger(2, 14), chain = rand:NextInteger(2, 16), tyre = 100, plug = rand:NextInteger(0, 8) }
		for _, entry in ipairs(defects) do
			local def = entry.def
			totalCut += def.cut
			if entry.visible then
				visibleCut += def.cut
			end
			if def.health then
				state.health = math.min(state.health, between(rand, def.health))
			end
			if def.healthPenalty then
				state.health = math.max(10, state.health - between(rand, def.healthPenalty))
			end
			if def.clutch then
				state.clutch = between(rand, def.clutch)
			end
			if def.chain then
				state.chain = between(rand, def.chain)
			end
			if def.tyre then
				state.tyre = between(rand, def.tyre)
			end
			if def.plug then
				state.plug = between(rand, def.plug)
			end
		end
		totalCut = math.min(totalCut, 0.6)
		local value = round5(usedBase * (1 - totalCut))
		local asking = round5(usedBase * (1 - visibleCut * 0.7) * (0.97 + rand:NextNumber() * 0.18))
		local floor = round5(math.clamp(value * seller.floor, asking * 0.62, asking * 0.97))
		table.insert(list, {
			key = `{window}-{index}`,
			vehicleId = spec.id,
			sellerName = pick(rand, seller.names),
			seller = seller,
			defects = defects,
			state = state,
			value = value,
			asking = asking,
			floor = floor,
			fuelFraction = rand:NextNumber(0.1, 0.45),
		})
	end
	return list
end

-- ---------------------------------------------------------------- per-player sessions

local current = { window = -1, list = {} }
local sessions = {}

local function refreshWindow()
	local window = math.floor(os.time() / WINDOW_SECONDS)
	if window ~= current.window then
		current.window = window
		current.list = generate(window)
		table.clear(sessions)
	end
end

local function sessionFor(player: Player)
	refreshWindow()
	local session = sessions[player]
	if not session then
		session = { talks = {}, checked = {}, bought = {}, locked = {}, calls = { 0, 0 } }
		sessions[player] = session
	end
	return session
end

local function findListing(key: any)
	for _, listing in ipairs(current.list) do
		if listing.key == key then
			return listing
		end
	end
	return nil
end

local function talkFor(session, listing)
	local talk = session.talks[listing.key]
	if not talk then
		talk = { price = listing.asking, patience = listing.seller.patience, rapport = 0, usedFlaws = {}, final = false }
		session.talks[listing.key] = talk
	end
	return talk
end

local function isKnown(session, listing, entry): boolean
	return entry.visible or (session.checked[listing.key] ~= nil and session.checked[listing.key][entry.def.kind] == true)
end

-- What the client may see about one listing: never the floor, never an unchecked hidden defect.
local function view(player: Player, session, listing)
	local talk = talkFor(session, listing)
	local seen, found = {}, {}
	local flawReady = false
	for _, entry in ipairs(listing.defects) do
		if entry.visible then
			table.insert(seen, entry.def.label)
		elseif isKnown(session, listing, entry) then
			table.insert(found, entry.def.label)
		end
		if isKnown(session, listing, entry) and not talk.usedFlaws[entry.def.key] and entry.def.cut >= 0.03 then
			flawReady = true
		end
	end
	local checked = {}
	for kind in pairs(session.checked[listing.key] or {}) do
		checked[kind] = true
	end
	local status = "open"
	if session.bought[listing.key] then
		status = "sold"
	elseif (session.locked[listing.key] or 0) > os.clock() then
		status = "locked"
	end
	return {
		key = listing.key,
		vehicleId = listing.vehicleId,
		sellerName = listing.sellerName,
		sellerKind = listing.seller.kind,
		asking = listing.asking,
		price = talk.price,
		patience = talk.patience,
		maxPatience = listing.seller.patience,
		rapport = talk.rapport,
		final = talk.final,
		seen = seen,
		found = found,
		checked = checked,
		flawReady = flawReady,
		status = status,
	}
end

local function push(player: Player, remote: RemoteEvent, reply: { text: string, good: boolean }?)
	local session = sessionFor(player)
	local views = {}
	for _, listing in ipairs(current.list) do
		table.insert(views, view(player, session, listing))
	end
	local left = WINDOW_SECONDS - (os.time() % WINDOW_SECONDS)
	remote:FireClient(player, "state", { listings = views, secondsLeft = left, inspections = INSPECTIONS, tactics = TACTICS }, reply)
end

local function near(player: Player): boolean
	local at = Workspace:GetAttribute("MarketPosition")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return typeof(at) == "Vector3" and root ~= nil and (root.Position - at).Magnitude <= MAX_REACH
end

-- ---------------------------------------------------------------- the haggle

local function bestFlaw(session, listing, talk)
	local best = nil
	for _, entry in ipairs(listing.defects) do
		if isKnown(session, listing, entry) and not talk.usedFlaws[entry.def.key] and entry.def.cut >= 0.03 then
			if not best or entry.def.cut > best.def.cut then
				best = entry
			end
		end
	end
	return best
end

local function haggle(player: Player, listing, tactic: string, accuracy: number): { text: string, good: boolean }
	local session = sessionFor(player)
	local talk = talkFor(session, listing)
	local rand = Random.new()
	local seller = listing.seller
	local spec
	for _, candidate in ipairs(VehicleRoster) do
		if candidate.id == listing.vehicleId then
			spec = candidate
		end
	end
	local usedBase = Unlocks.price(spec) * USED_DISCOUNT

	if tactic == "walk" then
		-- Turning for the gate: a gamble. The better the rapport, the likelier they call you back.
		if talk.price <= listing.floor then
			return { text = pick(rand, REPLIES.floor), good = false }
		end
		local chance = 0.35 + 0.15 * talk.rapport + (if talk.price > listing.asking * 0.85 then 0.1 else 0)
		if rand:NextNumber() < chance then
			talk.price = round5(listing.floor + (talk.price - listing.floor) * 0.4)
			return { text = pick(rand, REPLIES.bluffWin) .. ` {talk.price} rubles.`, good = true }
		end
		talk.patience -= 2
		if talk.patience <= 0 then
			session.locked[listing.key] = os.clock() + LOCK_SECONDS
			return { text = pick(rand, REPLIES.bluffLose) .. " (They will not talk to you for a while.)", good = false }
		end
		return { text = pick(rand, REPLIES.bluffLose), good = false }
	end

	local rules = TACTICS[tactic]
	if not rules then
		return { text = "Unknown tactic.", good = false }
	end
	accuracy = math.clamp(tonumber(accuracy) or 0, 0, 1)
	if talk.final and talk.price <= listing.floor then
		return { text = pick(rand, REPLIES.floor), good = false }
	end

	local flawEntry
	if tactic == "flaw" then
		flawEntry = bestFlaw(session, listing, talk)
		if not flawEntry then
			return { text = "You have no flaw to point out. Inspect the bike first.", good = false }
		end
	end
	local need = rules.need - 0.12 * talk.rapport
	if accuracy < need then
		talk.patience -= 1
		if talk.patience <= 0 then
			session.locked[listing.key] = os.clock() + LOCK_SECONDS
			return { text = pick(rand, REPLIES.gone), good = false }
		end
		return { text = pick(rand, REPLIES.lose), good = false }
	end

	local quality = 0.6 + 0.4 * accuracy
	local cutRatio
	if tactic == "flaw" then
		talk.usedFlaws[flawEntry.def.key] = true
		cutRatio = flawEntry.def.cut * usedBase * 0.8 / talk.price
	elseif tactic == "charm" then
		talk.rapport = math.min(3, talk.rapport + seller.charm)
		cutRatio = rules.cut
	else
		cutRatio = rules.cut
	end
	local newPrice = round5(math.max(listing.floor, talk.price * (1 - cutRatio * quality)))
	if newPrice >= talk.price then
		newPrice = math.max(listing.floor, talk.price - 5)
	end
	local saved = talk.price - newPrice
	talk.price = newPrice
	if talk.price <= listing.floor then
		talk.final = true
		return { text = pick(rand, REPLIES.floor) .. ` {talk.price} rubles.`, good = true }
	end
	local line = pick(rand, if tactic == "flaw" then REPLIES.flaw else REPLIES.win)
	return { text = line .. ` {talk.price} rubles (-{saved}).`, good = true }
end

-- ---------------------------------------------------------------- purchase

local function purchase(player: Player, listing, applyUsedState): { text: string, good: boolean }
	local session = sessionFor(player)
	if session.bought[listing.key] then
		return { text = "You already bought that one.", good = false }
	end
	if (session.locked[listing.key] or 0) > os.clock() then
		return { text = "The seller is not talking to you right now.", good = false }
	end
	local spec
	for _, candidate in ipairs(VehicleRoster) do
		if candidate.id == listing.vehicleId then
			spec = candidate
		end
	end
	if not spec or Progression.canUse(player, spec.id) then
		return { text = "You already have this one.", good = false }
	end
	local rank = (player:GetAttribute("Rank") :: number?) or 1
	if Unlocks.tier(spec) > rank + 1 then
		return { text = `Too much machine for you yet. Needs rank {Unlocks.rankNames[math.min(Unlocks.tier(spec) - 1, Unlocks.maxRank)]}.`, good = false }
	end
	local talk = talkFor(session, listing)
	local price = talk.price
	if not Progression.spend(player, price) then
		return { text = `You need {price} rubles for this one.`, good = false }
	end
	if not Progression.grantOwned(player, spec.id) then
		return { text = "Something went wrong. Try again.", good = false }
	end
	session.bought[listing.key] = true
	Progression.setCondition(player, spec.id, listing.state.health)
	applyUsedState(player, spec.id, {
		clutch = listing.state.clutch, chain = listing.state.chain, tyre = listing.state.tyre,
		plug = listing.state.plug, fuelFraction = listing.fuelFraction,
	})
	return { text = `Sold! The {spec.name} is yours for {price} rubles. It is in your garage (M). Check it over: it may need work.`, good = true }
end

-- ---------------------------------------------------------------- remote

function Market.start(applyUsedState: (Player, string, { [string]: number }) -> ())
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = (remotes:FindFirstChild("Market") or Instance.new("RemoteEvent")) :: RemoteEvent
	remote.Name = "Market"
	remote.Parent = remotes

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)

	remote.OnServerEvent:Connect(function(player, action, key, extra, accuracy)
		if typeof(action) ~= "string" then
			return
		end
		local session = sessionFor(player)
		-- A few calls a second is plenty for a menu.
		local now = os.clock()
		if now - session.calls[1] > 1 then
			session.calls[1], session.calls[2] = now, 0
		end
		session.calls[2] += 1
		if session.calls[2] > 8 then
			return
		end
		if action == "close" then
			return
		end
		if not near(player) then
			remote:FireClient(player, "reply", { text = "Walk up to the market stall first.", good = false })
			return
		end
		if action == "open" then
			push(player, remote, nil)
			return
		end
		local listing = findListing(key)
		if not listing then
			push(player, remote, { text = "That one has been sold. New bikes have arrived.", good = false })
			return
		end
		if session.bought[listing.key] then
			push(player, remote, { text = "You already bought that one.", good = false })
			return
		end

		local reply
		if action == "inspect" then
			local inspection = INSPECTIONS[extra]
			local checked = session.checked[listing.key] or {}
			if not inspection then
				return
			elseif checked[extra] then
				reply = { text = "You already looked at that.", good = false }
			elseif not Progression.spend(player, inspection.price) then
				reply = { text = `The mechanic wants {inspection.price} rubles for that.`, good = false }
			else
				checked[extra] = true
				session.checked[listing.key] = checked
				local names = {}
				for _, entry in ipairs(listing.defects) do
					if entry.def.kind == extra and not entry.visible then
						table.insert(names, entry.def.label)
					end
				end
				reply = if #names == 0
					then { text = `{inspection.label}: nothing wrong that you can find.`, good = true }
					else { text = `{inspection.label}: {table.concat(names, "; ")}.`, good = false }
			end
		elseif action == "haggle" then
			if (session.locked[listing.key] or 0) > os.clock() then
				reply = { text = "The seller is not talking to you right now.", good = false }
			else
				reply = haggle(player, listing, tostring(extra), accuracy)
			end
		elseif action == "buy" then
			reply = purchase(player, listing, applyUsedState)
		else
			return
		end
		push(player, remote, reply)
	end)
end

return table.freeze(Market)
