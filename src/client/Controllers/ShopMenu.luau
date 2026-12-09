--!strict
-- The parts shop: pick one of your vehicles, see what its engine is doing and buy parts for it.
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
local PartPreview = require(script.Parent:WaitForChild("PartPreview"))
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
		Size = UDim2.fromOffset(980, 640), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 1020, 680)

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
		Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(190, 520), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, window)
	Theme.make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	-- Right side: the engine card, then the parts.
	local card = Theme.panelFrame({
		Position = UDim2.fromOffset(216, 52), Size = UDim2.fromOffset(750, 84), BackgroundColor3 = Theme.raised,
	}, window)
	local vehicleName = Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(300, 22), Font = Enum.Font.GothamBlack,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local engineLine = Theme.text({
		Position = UDim2.fromOffset(14, 32), Size = UDim2.fromOffset(300, 18), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local coolingLine = Theme.text({
		Position = UDim2.fromOffset(14, 52), Size = UDim2.fromOffset(300, 18), TextSize = 12,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local healthText = Theme.text({
		Position = UDim2.fromOffset(590, 8), Size = UDim2.fromOffset(146, 16), TextSize = 11,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local healthTrack = Theme.make("Frame", {
		Position = UDim2.fromOffset(590, 28), Size = UDim2.fromOffset(146, 7), BackgroundColor3 = Theme.panel, BorderSizePixel = 0,
	}, card)
	Theme.round(healthTrack, 4)
	local healthFill = Theme.make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, healthTrack)
	Theme.round(healthFill, 4)
	local rebuild = Theme.button({
		Position = UDim2.fromOffset(590, 44), Size = UDim2.fromOffset(146, 30), TextSize = 11, BackgroundColor3 = Theme.panel, Text = "",
	}, card)

	local state: { selected: any } = { selected = nil }
	local grid = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(216, 146), Size = UDim2.fromOffset(750, 450), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, window)
	Theme.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(238, 196), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	Theme.make("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }, grid)

	local rows: { { upgrade: any, preview: PartPreview.Preview, pips: TextLabel, info: TextLabel, tiers: { TextButton } } } = {}
	for index, upgrade in ipairs(Upgrades.list) do
		local row = Theme.panelFrame({ LayoutOrder = index, BackgroundColor3 = Theme.raised }, grid)
		local preview = PartPreview.new(row, UDim2.fromOffset(64, 64), UDim2.fromOffset(8, 8))
		Theme.text({
			Position = UDim2.fromOffset(80, 8), Size = UDim2.fromOffset(150, 20), Text = upgrade.name, TextSize = 15,
			Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local pips = Theme.text({
			Position = UDim2.fromOffset(80, 30), Size = UDim2.fromOffset(150, 40), TextSize = 12, TextWrapped = true,
			TextColor3 = Theme.amber, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, row)
		local info = Theme.text({
			Position = UDim2.fromOffset(8, 76), Size = UDim2.fromOffset(222, 44), TextSize = 11, TextWrapped = true,
			TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, row)
		local tiers: { TextButton } = {}
		for tier = 1, #upgrade.prices do
			local button = Theme.button({
				Position = UDim2.fromOffset(8 + (tier - 1) * 74, 126), Size = UDim2.fromOffset(70, 60), TextSize = 12,
				TextWrapped = true, Text = "",
			}, row)
			button.Activated:Connect(function()
				if state.selected then
					remote:FireServer("buy", state.selected.id, upgrade.id, tier)
				end
			end)
			tiers[tier] = button
		end
		rows[index] = { upgrade = upgrade, preview = preview, pips = pips, info = info, tiers = tiers }
	end

	local status = Theme.text({
		Position = UDim2.fromOffset(216, 606), Size = UDim2.fromOffset(750, 22), TextSize = 12,
		TextColor3 = Theme.cream, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	local vehicleButtons: { { spec: any, button: TextButton } } = {}
	local refresh: () -> ()

	local function select(spec: any)
		state.selected = spec
		refresh()
	end

	for index, spec in ipairs(VehicleRoster) do
		local button = Theme.button({
			Size = UDim2.fromOffset(180, 36), LayoutOrder = index, TextSize = 13, Text = spec.name,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, list)
		button.Activated:Connect(function()
			select(spec)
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
			entry.button.BackgroundColor3 = if state.selected and state.selected.id == entry.spec.id then Theme.red else Theme.raised
			if usable and not firstUsable then
				firstUsable = entry.spec
			end
		end
		if state.selected and not Unlocks.canUse(state.selected.id, canSpawnAny, ownedIds) then
			state.selected = nil
		end
		if not state.selected and firstUsable then
			state.selected = firstUsable
			for _, entry in ipairs(vehicleButtons) do
				if entry.spec.id == firstUsable.id then
					entry.button.BackgroundColor3 = Theme.red
				end
			end
		end
		local spec = state.selected
		if not spec then
			return
		end
		local tuning = decode(player:GetAttribute("Upgrades"))[spec.id] or {}
		local bag = decode(player:GetAttribute("Stock"))[spec.id] or {}
		-- Paid-for levels: fitted plus waiting in the bag. Buying is priced and gated on these.
		local paid: { [string]: number } = table.clone(tuning)
		for upgradeId, count in pairs(bag) do
			paid[upgradeId] = (paid[upgradeId] or 0) + count
		end
		local health = (decode(player:GetAttribute("Condition"))[spec.id] or 100) :: number

		vehicleName.Text = spec.name
		engineLine.Text = string.format("Power %.1f hp  (stock %g)", spec.powerHp * Upgrades.powerMultiplier(tuning), spec.powerHp)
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

		for _, row in ipairs(rows) do
			local level = (paid[row.upgrade.id] or 0) :: number
			local waiting = (bag[row.upgrade.id] or 0) :: number
			local max = #row.upgrade.prices
			row.preview.set(row.upgrade.id, math.min(level + 1, max), spec.id)
			row.pips.Text = Upgrades.partName(row.upgrade, level, spec.id)
			row.info.Text = if waiting > 0 then `{waiting} in your bag: fit it at the garage workbench. {row.upgrade.effect}` else row.upgrade.effect
			for tier, button in ipairs(row.tiers) do
				local price = Upgrades.price(row.upgrade, spec.category, tier - 1)
				if tier <= level then
					button.Text = `TIER {tier}\nOWNED`
					button.BackgroundColor3 = Theme.green
				elseif not price or Upgrades.blocked(row.upgrade, paid, tier) then
					button.Text = `TIER {tier}\nLOCKED`
					button.BackgroundColor3 = Theme.panel
				else
					button.Text = `TIER {tier}\n{price} rub`
					button.BackgroundColor3 = if rubles >= price then Theme.red else Theme.panel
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
