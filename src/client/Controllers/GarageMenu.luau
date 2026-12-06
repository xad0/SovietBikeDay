--!strict
-- The spawn menu: pick any vehicle in the roster and the server brings it to you.

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local VehicleRoster = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))

local Upgrades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Upgrades"))
local Unlocks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Unlocks"))

local GarageMenu = {}

local TABS = { "All", "Mopeds", "Motorcycles", "Sidecars" }
local TOP_SPEED_SCALE = 130
local POWER_SCALE = 40

function GarageMenu.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Garage") :: RemoteEvent
	local gui = Theme.screen("Garage", 5)

	local openButton = Theme.button({
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.42, 0),
		Size = UDim2.fromOffset(104, 48), BackgroundColor3 = Theme.red, Text = "GARAGE  [M]",
	}, gui)
	Theme.outline(openButton, Theme.cream, 2)

	local accessRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Access") :: RemoteEvent
	local toast = Theme.text({
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -230),
		Size = UDim2.fromOffset(360, 38), Visible = false, TextWrapped = true,
	}, gui)
	toast.BackgroundTransparency = 0.1
	toast.BackgroundColor3 = Theme.panel
	Theme.round(toast, 8)

	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(680, 460), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 700, 480)
	Theme.text({
		Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(150, 30), Text = "GARAGE",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 12), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)
	local putAway = Theme.button({ Position = UDim2.new(1, -200, 0, 12), Size = UDim2.fromOffset(138, 32), Text = "Put away mine", TextSize = 13 }, window)

	local player = Players.LocalPlayer
	local wallet = Theme.text({
		Position = UDim2.fromOffset(150, 14), Size = UDim2.fromOffset(240, 28), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	-- Upgrade shop for one vehicle, laid over the vehicle list.
	local shopVehicle: any = nil
	local shop = Theme.panelFrame({
		Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 1, -70),
		Visible = false, Active = true, ZIndex = 5,
	}, window)
	local shopTitle = Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -330, 0, 28), Font = Enum.Font.GothamBlack,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, shop)
	local back = Theme.button({ Position = UDim2.new(1, -92, 0, 8), Size = UDim2.fromOffset(80, 28), Text = "Back" }, shop)
	local repair = Theme.button({
		Position = UDim2.new(1, -302, 0, 8), Size = UDim2.fromOffset(200, 28), TextSize = 11, Text = "", BackgroundColor3 = Theme.panel,
	}, shop)
	repair.Activated:Connect(function()
		if shopVehicle then
			remote:FireServer("repair", shopVehicle.id)
		end
	end)
	local rows: { { upgrade: any, info: TextLabel, buy: TextButton } } = {}
	for index, upgrade in ipairs(Upgrades.list) do
		local row = Theme.panelFrame({
			Position = UDim2.fromOffset(12, 42 + (index - 1) * 40), Size = UDim2.new(1, -24, 0, 36),
			BackgroundColor3 = Theme.raised,
		}, shop)
		local info = Theme.text({
			Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -170, 1, 0), TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local buy = Theme.button({
			Position = UDim2.new(1, -148, 0, 3), Size = UDim2.fromOffset(138, 30), BackgroundColor3 = Theme.red, Text = "",
		}, row)
		buy.Activated:Connect(function()
			if shopVehicle then
				remote:FireServer("buy", shopVehicle.id, upgrade.id)
			end
		end)
		rows[index] = { upgrade = upgrade, info = info, buy = buy }
	end

	local function refreshShop()
		local rubles = (player:GetAttribute("Rubles") or 0) :: number
		local earned = (player:GetAttribute("Earned") or 0) :: number
		local rank = Unlocks.rank(earned)
		local nextAt = Unlocks.nextRankAt(rank)
		wallet.Text = `{rubles} rub · {Unlocks.rankNames[rank]}` .. (if nextAt then ` ({earned}/{nextAt})` else " (top rank)")
		local spec = shopVehicle
		if not spec then
			return
		end
		local encoded = player:GetAttribute("Upgrades")
		local owned = if type(encoded) == "string" then HttpService:JSONDecode(encoded) else {}
		local tuning = owned[spec.id] or {}
		local conditionEncoded = player:GetAttribute("Condition")
		local conditions = if type(conditionEncoded) == "string" then HttpService:JSONDecode(conditionEncoded) else {}
		local health = conditions[spec.id] or 100
		if health >= 100 then
			repair.Text = "ENGINE 100% · SOUND"
			repair.BackgroundColor3 = Theme.panel
		else
			local cost = Unlocks.repairPrice(health, spec.category)
			repair.Text = `ENGINE {health}% · REBUILD {cost} rub`
			repair.BackgroundColor3 = if rubles >= cost then Theme.red else Theme.panel
		end
		shopTitle.Text = `UPGRADES · {spec.name} · {string.format("%.1f", spec.powerHp * Upgrades.powerMultiplier(tuning))} hp`
		for _, row in ipairs(rows) do
			local level = tuning[row.upgrade.id] or 0
			local price = Upgrades.price(row.upgrade, spec.category, level)
			local blocked = if price then Upgrades.blocked(row.upgrade, tuning) else nil
			row.info.Text = `{row.upgrade.name}  [{level}/{#row.upgrade.prices}]  ·  {blocked or row.upgrade.effect}`
			row.info.TextColor3 = if blocked then Theme.amber else Theme.cream
			row.buy.Text = if not price then "MAXED" elseif blocked then "LOCKED" else `BUY  {price} rub`
			row.buy.BackgroundColor3 = if price and not blocked and rubles >= price then Theme.red else Theme.panel
		end
	end
	player:GetAttributeChangedSignal("Rubles"):Connect(refreshShop)
	player:GetAttributeChangedSignal("Upgrades"):Connect(refreshShop)
	back.Activated:Connect(function()
		shop.Visible = false
		shopVehicle = nil
	end)
	refreshShop()

	local list = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 100), Size = UDim2.new(1, -32, 1, -116),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, window)
	Theme.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(206, 162), CellPadding = UDim2.fromOffset(9, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	Theme.make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3) }, list)

	local function setOpen(open: boolean)
		window.Visible = open
	end

	local function statBar(card: Instance, y: number, title: string, fraction: number, caption: string)
		Theme.text({
			Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(186, 14), TextSize = 11,
			TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, Text = title,
		}, card)
		Theme.text({
			Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(186, 14), TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Right, Text = caption,
		}, card)
		local track = Theme.make("Frame", {
			Position = UDim2.fromOffset(10, y + 17), Size = UDim2.fromOffset(186, 5),
			BackgroundColor3 = Theme.panel, BorderSizePixel = 0,
		}, card)
		Theme.make("Frame", {
			Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1), BackgroundColor3 = Theme.amber, BorderSizePixel = 0,
		}, track)
	end

	local function usable(spec: any): boolean
		if player:GetAttribute("CanSpawnAny") == true or spec.id == Unlocks.starterId then
			return true
		end
		local encoded = player:GetAttribute("Owned")
		local ownedIds = if type(encoded) == "string" then HttpService:JSONDecode(encoded) else {}
		return ownedIds[spec.id] == true
	end

	local cards: { { frame: Frame, category: string, spec: any, ride: TextButton, tune: TextButton } } = {}
	for index, spec in ipairs(VehicleRoster) do
		local card = Theme.panelFrame({ LayoutOrder = index, BackgroundColor3 = Theme.raised }, list)
		local stripe = Theme.make("Frame", {
			Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(186, 8),
			BackgroundColor3 = spec.paint, BorderSizePixel = 0,
		}, card)
		Theme.round(stripe, 4)
		Theme.text({
			Position = UDim2.fromOffset(10, 24), Size = UDim2.fromOffset(186, 20), Text = spec.name,
			Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		local top = spec.topSpeeds[#spec.topSpeeds]
		statBar(card, 50, "Top speed", top / TOP_SPEED_SCALE, string.format("%d km/h · %d gears", top, #spec.topSpeeds))
		statBar(card, 80, "Power", spec.powerHp / POWER_SCALE, string.format("%g hp · %d kg", spec.powerHp, spec.massKg))
		local ride = Theme.button({
			Position = UDim2.fromOffset(10, 116), Size = UDim2.fromOffset(100, 36),
			BackgroundColor3 = Theme.red, Text = "RIDE",
		}, card)
		local tune = Theme.button({
			Position = UDim2.fromOffset(116, 116), Size = UDim2.fromOffset(80, 36),
			BackgroundColor3 = Theme.panel, Text = "UPGRADE", TextSize = 11,
		}, card)
		tune.Activated:Connect(function()
			if not usable(spec) then
				return
			end
			shopVehicle = spec
			shop.Visible = true
			refreshShop()
		end)
		ride.Activated:Connect(function()
			remote:FireServer(if usable(spec) then "spawn" else "unlock", spec.id)
		end)
		table.insert(cards, { frame = card, category = spec.category, spec = spec, ride = ride, tune = tune })
	end

	-- Locked vehicles offer an unlock instead of a ride; the server decides, this only shows it.
	local function refreshCards()
		local rank = Unlocks.rank((player:GetAttribute("Earned") or 0) :: number)
		local rubles = (player:GetAttribute("Rubles") or 0) :: number
		for _, card in ipairs(cards) do
			local spec = card.spec
			if usable(spec) then
				card.ride.Text = "RIDE"
				card.ride.BackgroundColor3 = Theme.red
				card.tune.Text = "UPGRADE"
				card.tune.TextTransparency = 0
			else
				local tier = Unlocks.tier(spec)
				local price = Unlocks.price(spec)
				if rank < tier then
					card.ride.Text = `RANK: {Unlocks.rankNames[tier]}`
					card.ride.BackgroundColor3 = Theme.panel
				else
					card.ride.Text = `UNLOCK {price}`
					card.ride.BackgroundColor3 = if rubles >= price then Theme.green else Theme.panel
				end
				card.tune.Text = "LOCKED"
				card.tune.TextTransparency = 0.5
			end
		end
	end
	for _, attribute in ipairs({ "Rubles", "Earned", "Owned", "CanSpawnAny" }) do
		player:GetAttributeChangedSignal(attribute):Connect(refreshCards)
	end
	refreshCards()

	-- Owner only: approve the people who may spawn any vehicle.
	local peopleButton = Theme.button({
		Position = UDim2.new(1, -290, 0, 12), Size = UDim2.fromOffset(82, 32), Text = "PEOPLE", TextSize = 13, Visible = false,
	}, window)
	local people = Theme.panelFrame({
		Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 1, -70), Visible = false, Active = true, ZIndex = 5,
	}, window)
	Theme.text({
		Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -120, 0, 28), Text = "APPROVED PLAYERS",
		Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
	}, people)
	local peopleBack = Theme.button({ Position = UDim2.new(1, -92, 0, 10), Size = UDim2.fromOffset(80, 28), Text = "Back" }, people)
	Theme.text({
		Position = UDim2.fromOffset(14, 46), Size = UDim2.new(1, -28, 0, 36), TextSize = 13, TextWrapped = true,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = "Approved players can spawn any vehicle. Everyone else unlocks vehicles by riding and earning rubles.",
	}, people)
	local nameBox = Theme.make("TextBox", {
		Position = UDim2.fromOffset(14, 92), Size = UDim2.fromOffset(260, 34), PlaceholderText = "Roblox username",
		Text = "", ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 14, TextColor3 = Theme.cream,
		BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
	}, people)
	Theme.round(nameBox, 6)
	local approve = Theme.button({
		Position = UDim2.fromOffset(284, 92), Size = UDim2.fromOffset(100, 34), BackgroundColor3 = Theme.green, Text = "APPROVE",
	}, people)
	local revoke = Theme.button({
		Position = UDim2.fromOffset(392, 92), Size = UDim2.fromOffset(100, 34), BackgroundColor3 = Theme.red, Text = "REMOVE",
	}, people)
	local approvedList = Theme.text({
		Position = UDim2.fromOffset(14, 140), Size = UDim2.new(1, -28, 1, -154), TextSize = 14, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, people)
	local function refreshPeople()
		peopleButton.Visible = player:GetAttribute("IsOwner") == true
		local names = player:GetAttribute("ApprovedNames")
		approvedList.Text = if type(names) == "string" and names ~= "" then `Approved: {names}` else "Nobody approved yet."
	end
	player:GetAttributeChangedSignal("IsOwner"):Connect(refreshPeople)
	player:GetAttributeChangedSignal("ApprovedNames"):Connect(refreshPeople)
	refreshPeople()
	peopleButton.Activated:Connect(function()
		people.Visible = true
	end)
	peopleBack.Activated:Connect(function()
		people.Visible = false
	end)
	approve.Activated:Connect(function()
		accessRemote:FireServer("approve", nameBox.Text)
	end)
	revoke.Activated:Connect(function()
		accessRemote:FireServer("revoke", nameBox.Text)
	end)

	local tabButtons: { TextButton } = {}
	local function selectTab(name: string)
		for index, button in ipairs(tabButtons) do
			button.BackgroundColor3 = if TABS[index] == name then Theme.red else Theme.raised
		end
		for _, card in ipairs(cards) do
			card.frame.Visible = name == "All" or card.category == name
		end
		list.CanvasPosition = Vector2.zero
	end
	for index, name in ipairs(TABS) do
		local button = Theme.button({
			Position = UDim2.fromOffset(20 + (index - 1) * 128, 54), Size = UDim2.fromOffset(120, 34), Text = name,
		}, window)
		button.Activated:Connect(function()
			selectTab(name)
		end)
		tabButtons[index] = button
	end
	selectTab("All")

	openButton.Activated:Connect(function()
		setOpen(not window.Visible)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	putAway.Activated:Connect(function()
		remote:FireServer("remove")
	end)
	ContextActionService:BindAction("ToggleGarage", function(_, state)
		if state == Enum.UserInputState.Begin then
			setOpen(not window.Visible)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M)

	local toastNumber = 0
	local function showToast(ok: boolean, message: string)
		toastNumber += 1
		local number = toastNumber
		toast.Text = message
		toast.TextColor3 = if ok then Theme.cream else Theme.amber
		toast.Visible = true
		task.delay(3.5, function()
			if number == toastNumber then
				toast.Visible = false
			end
		end)
	end
	remote.OnClientEvent:Connect(function(ok: boolean, message: string, keepOpen: boolean?)
		if ok and not keepOpen then
			setOpen(false)
		end
		showToast(ok, message)
	end)
	accessRemote.OnClientEvent:Connect(showToast)
end

return table.freeze(GarageMenu)
