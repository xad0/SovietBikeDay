--!strict
-- The spawn menu: pick any vehicle in the roster and the server brings it to you.

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local VehicleRoster = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))

local Upgrades = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Upgrades"))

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
		Position = UDim2.fromOffset(180, 14), Size = UDim2.fromOffset(280, 28), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	-- Upgrade shop for one vehicle, laid over the vehicle list.
	local shop = Theme.panelFrame({
		Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 1, -70),
		Visible = false, Active = true, ZIndex = 5,
	}, window)
	local shopTitle = Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -120, 0, 28), Font = Enum.Font.GothamBlack,
		TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
	}, shop)
	local back = Theme.button({ Position = UDim2.new(1, -92, 0, 8), Size = UDim2.fromOffset(80, 28), Text = "Back" }, shop)
	local shopVehicle: any = nil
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
		wallet.Text = `{rubles} rubles · ride to earn more`
		local spec = shopVehicle
		if not spec then
			return
		end
		local encoded = player:GetAttribute("Upgrades")
		local owned = if type(encoded) == "string" then HttpService:JSONDecode(encoded) else {}
		local tuning = owned[spec.id] or {}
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

	local cards: { { frame: Frame, category: string } } = {}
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
			shopVehicle = spec
			shop.Visible = true
			refreshShop()
		end)
		ride.Activated:Connect(function()
			remote:FireServer("spawn", spec.id)
		end)
		table.insert(cards, { frame = card, category = spec.category })
	end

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
	remote.OnClientEvent:Connect(function(ok: boolean, message: string, keepOpen: boolean?)
		if ok and not keepOpen then
			setOpen(false)
		end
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
	end)
end

return table.freeze(GarageMenu)
