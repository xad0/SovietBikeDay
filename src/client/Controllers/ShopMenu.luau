--!strict
-- The parts shop: pick one of your vehicles, pick a part type, then pick the exact part to buy.
-- Opens from the shop building (walk up and press the prompt key) or from the garage's UPGRADE button.
-- Parts bought here go into your bag; fit them at the workbench in your garage.
-- The server checks prices, prerequisites and ownership; this screen only shows and asks.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleRoster = require(Shared:WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))
local Upgrades = require(Shared:WaitForChild("Progression"):WaitForChild("Upgrades"))
local Unlocks = require(Shared:WaitForChild("Progression"):WaitForChild("Unlocks"))

local ShopMenu = {}

local function decode(value: any): { [string]: any }
	return if type(value) == "string" then HttpService:JSONDecode(value) else {}
end

function ShopMenu.start(): { open: (any?) -> () }
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Garage") :: RemoteEvent
	local gui = Theme.screen("PartsShop", 6)
	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(720, 500), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 760, 540)

	Theme.text({
		Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(200, 30), Text = "PARTS SHOP",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local wallet = Theme.text({
		Position = UDim2.fromOffset(230, 12), Size = UDim2.fromOffset(300, 28), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)

	-- Your vehicles, down the left side.
	Theme.text({
		Position = UDim2.fromOffset(18, 52), Size = UDim2.fromOffset(180, 16), Text = "YOUR VEHICLES", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local list = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(190, 372), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, window)
	Theme.make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	-- Right side: the engine card on top.
	local card = Theme.panelFrame({
		Position = UDim2.fromOffset(216, 52), Size = UDim2.fromOffset(490, 84), BackgroundColor3 = Theme.raised,
	}, window)
	local vehicleName = Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(300, 22), Font = Enum.Font.GothamBlack,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local engineLine = Theme.text({
		Position = UDim2.fromOffset(14, 32), Size = UDim2.fromOffset(310, 18), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local coolingLine = Theme.text({
		Position = UDim2.fromOffset(14, 52), Size = UDim2.fromOffset(310, 18), TextSize = 12,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local healthText = Theme.text({
		Position = UDim2.fromOffset(330, 8), Size = UDim2.fromOffset(146, 16), TextSize = 11,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local healthTrack = Theme.make("Frame", {
		Position = UDim2.fromOffset(330, 28), Size = UDim2.fromOffset(146, 7), BackgroundColor3 = Theme.panel, BorderSizePixel = 0,
	}, card)
	Theme.round(healthTrack, 4)
	local healthFill = Theme.make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, healthTrack)
	Theme.round(healthFill, 4)
	local rebuild = Theme.button({
		Position = UDim2.fromOffset(330, 44), Size = UDim2.fromOffset(146, 30), TextSize = 11, BackgroundColor3 = Theme.panel, Text = "",
	}, card)

	-- Part types, in the middle column.
	Theme.text({
		Position = UDim2.fromOffset(216, 142), Size = UDim2.fromOffset(130, 14), Text = "PART TYPE", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local slotList = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(212, 160), Size = UDim2.fromOffset(150, 308), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, window)
	Theme.make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, slotList)

	local state: { selected: any, slot: any } = { selected = nil, slot = Upgrades.list[1] }

	-- The three parts of the chosen type, on the right.
	local slotTitle = Theme.text({
		Position = UDim2.fromOffset(372, 142), Size = UDim2.fromOffset(334, 16), TextSize = 12,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local partCards: { { frame: Frame, name: TextLabel, detail: TextLabel, note: TextLabel, buy: TextButton } } = {}
	for index = 1, 3 do
		local frame = Theme.panelFrame({
			Position = UDim2.fromOffset(372, 162 + (index - 1) * 102), Size = UDim2.fromOffset(334, 96),
			BackgroundColor3 = Theme.raised,
		}, window)
		local name = Theme.text({
			Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(310, 20), Font = Enum.Font.GothamBold, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, frame)
		local detail = Theme.text({
			Position = UDim2.fromOffset(12, 30), Size = UDim2.fromOffset(310, 16), TextSize = 11, TextColor3 = Theme.cream,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, frame)
		local note = Theme.text({
			Position = UDim2.fromOffset(12, 48), Size = UDim2.fromOffset(310, 14), TextSize = 10, TextColor3 = Theme.muted,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, frame)
		local buy = Theme.button({
			Position = UDim2.fromOffset(12, 64), Size = UDim2.fromOffset(310, 26), TextSize = 12, Text = "",
		}, frame)
		buy.Activated:Connect(function()
			if state.selected and state.slot then
				remote:FireServer("buy", state.selected.id, state.slot.id, index)
			end
		end)
		partCards[index] = { frame = frame, name = name, detail = detail, note = note, buy = buy }
	end

	local status = Theme.text({
		Position = UDim2.fromOffset(216, 474), Size = UDim2.fromOffset(490, 20), TextSize = 12,
		TextColor3 = Theme.cream, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	local slotButtons: { { slot: any, button: TextButton, fitted: TextLabel } } = {}
	local vehicleButtons: { { spec: any, button: TextButton } } = {}
	local refresh: () -> ()

	for index, slot in ipairs(Upgrades.list) do
		local button = Theme.button({
			Size = UDim2.fromOffset(146, 40), LayoutOrder = index, Text = "",
		}, slotList)
		Theme.text({
			Position = UDim2.fromOffset(8, 3), Size = UDim2.fromOffset(132, 16), Text = slot.name, TextSize = 12,
			Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
		}, button)
		local fitted = Theme.text({
			Position = UDim2.fromOffset(8, 21), Size = UDim2.fromOffset(132, 14), TextSize = 9, TextColor3 = Theme.muted,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, button)
		button.Activated:Connect(function()
			state.slot = slot
			refresh()
		end)
		slotButtons[index] = { slot = slot, button = button, fitted = fitted }
	end

	for index, spec in ipairs(VehicleRoster) do
		local button = Theme.button({
			Size = UDim2.fromOffset(180, 32), LayoutOrder = index, TextSize = 12, Text = spec.name,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, list)
		button.Activated:Connect(function()
			state.selected = spec
			refresh()
		end)
		table.insert(vehicleButtons, { spec = spec, button = button })
	end

	rebuild.Activated:Connect(function()
		if state.selected then
			remote:FireServer("repair", state.selected.id)
		end
	end)

	function refresh()
		local rubles = (player:GetAttribute("Rubles") or 0) :: number
		wallet.Text = `{rubles} rubles`
		local ownedIds = decode(player:GetAttribute("Owned"))
		local canSpawnAny = player:GetAttribute("CanSpawnAny") == true
		local firstUsable: any = nil
		for _, entry in ipairs(vehicleButtons) do
			local usable = Unlocks.canUse(entry.spec.id, canSpawnAny, ownedIds)
			entry.button.Visible = usable
			if usable and not firstUsable then
				firstUsable = entry.spec
			end
		end
		if state.selected and not Unlocks.canUse(state.selected.id, canSpawnAny, ownedIds) then
			state.selected = nil
		end
		if not state.selected then
			state.selected = firstUsable
		end
		for _, entry in ipairs(vehicleButtons) do
			entry.button.BackgroundColor3 = if state.selected and state.selected.id == entry.spec.id then Theme.red else Theme.raised
		end
		local spec = state.selected
		if not spec then
			return
		end
		local tuning = decode(player:GetAttribute("Upgrades"))[spec.id] or {}
		local bag = decode(player:GetAttribute("Stock"))[spec.id] or {}
		-- Highest part of each type already paid for: fitted, or waiting in the bag.
		local paid: { [string]: number } = table.clone(tuning)
		for key in pairs(bag) do
			local slotId, tier = Upgrades.parseBagKey(key)
			if slotId and tier and tier > (paid[slotId] or 0) then
				paid[slotId] = tier
			end
		end
		local health = (decode(player:GetAttribute("Condition"))[spec.id] or 100) :: number
		local kits = Upgrades.kitSizes(spec.id, spec.category, spec.displacementCc)

		vehicleName.Text = spec.name
		engineLine.Text = string.format(
			"%dcc  ·  %.1f hp  (stock %dcc, %g hp)",
			Upgrades.cylinderCc(kits, spec.displacementCc, tuning.cylinder or 0),
			spec.powerHp * Upgrades.powerMultiplier(tuning, kits, spec.displacementCc),
			spec.displacementCc, spec.powerHp
		)
		local cooling = (tuning.cooling or 0) :: number
		coolingLine.Text = `Cooling airflow +{18 * cooling}%  ·  faster riding cools the engine`
		healthText.Text = `ENGINE HEALTH  {health}%`
		healthFill.Size = UDim2.fromScale(math.clamp(health / 100, 0, 1), 1)
		healthFill.BackgroundColor3 = if health <= 25 then Theme.red elseif health <= 50 then Theme.amber else Theme.green
		if health >= 100 then
			rebuild.Text = "ENGINE SOUND"
			rebuild.BackgroundColor3 = Theme.panel
		else
			local cost = Unlocks.repairPrice(health, spec.category)
			rebuild.Text = `REBUILD  {cost} rub`
			rebuild.BackgroundColor3 = if rubles >= cost then Theme.red else Theme.panel
		end

		for _, entry in ipairs(slotButtons) do
			local fittedTier = (tuning[entry.slot.id] or 0) :: number
			local parts = Upgrades.parts(entry.slot, spec.id, spec.category, spec.displacementCc)
			entry.fitted.Text = if fittedTier > 0 then parts[fittedTier].name else "Factory part"
			entry.button.BackgroundColor3 = if state.slot and state.slot.id == entry.slot.id then Theme.red else Theme.raised
		end

		local slot = state.slot
		slotTitle.Text = `{string.upper(slot.name)}  ·  {slot.summary}`
		local parts = Upgrades.parts(slot, spec.id, spec.category, spec.displacementCc)
		local fittedTier = (tuning[slot.id] or 0) :: number
		for index, partCard in ipairs(partCards) do
			local part = parts[index]
			partCard.name.Text = part.name
			partCard.detail.Text = part.detail
			local price = Upgrades.price(slot, spec.category, index) or 0
			local blocked = Upgrades.blocked(slot, index, paid)
			partCard.note.TextColor3 = Theme.muted
			partCard.note.Text = ""
			if fittedTier == index then
				partCard.buy.Text = "ON YOUR BIKE"
				partCard.buy.BackgroundColor3 = Theme.green
			elseif fittedTier > index then
				partCard.buy.Text = "YOU HAVE A BETTER ONE"
				partCard.buy.BackgroundColor3 = Theme.panel
			elseif bag[Upgrades.bagKey(slot.id, index)] then
				partCard.buy.Text = "IN YOUR BAG: FIT IT AT THE WORKBENCH"
				partCard.buy.BackgroundColor3 = Theme.amber
			elseif blocked then
				partCard.buy.Text = "LOCKED"
				partCard.buy.BackgroundColor3 = Theme.panel
				partCard.note.Text = blocked
				partCard.note.TextColor3 = Theme.amber
			else
				partCard.buy.Text = `BUY  {price} rub`
				partCard.buy.BackgroundColor3 = if rubles >= price then Theme.red else Theme.panel
				if fittedTier > 0 then
					partCard.note.Text = `Your {parts[fittedTier].name} sells back for {Upgrades.sellBack(slot, spec.category, fittedTier)} rub when you fit this`
				end
			end
		end
	end

	for _, attribute in ipairs({ "Rubles", "Upgrades", "Condition", "Owned", "CanSpawnAny", "Stock" }) do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if window.Visible then
				refresh()
			end
		end)
	end

	local statusNumber = 0
	remote.OnClientEvent:Connect(function(ok: boolean, message: string)
		if not window.Visible then
			return
		end
		statusNumber += 1
		local number = statusNumber
		status.Text = message
		status.TextColor3 = if ok then Theme.green else Theme.amber
		task.delay(4, function()
			if number == statusNumber then
				status.Text = ""
			end
		end)
	end)

	local function open(spec: any?)
		if spec then
			state.selected = spec
		end
		window.Visible = true
		refresh()
	end
	close.Activated:Connect(function()
		window.Visible = false
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player and prompt.Name == "PartsShopPrompt" then
			open(nil)
		end
	end)
	return { open = open }
end

return table.freeze(ShopMenu)
