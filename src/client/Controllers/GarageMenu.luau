--!strict
-- The spawn menu: pick any vehicle in the roster and the server brings it to you.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local VehicleRoster = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))

local GarageMenu = {}

local TABS = { "All", "Mopeds", "Motorcycles", "Sidecars" }
local TOP_SPEED_SCALE = 130
local PULL_SCALE = 26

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
		Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(300, 30), Text = "GARAGE",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 12), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)
	local putAway = Theme.button({ Position = UDim2.new(1, -200, 0, 12), Size = UDim2.fromOffset(138, 32), Text = "Put away mine", TextSize = 13 }, window)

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
		statBar(card, 80, "Pull", spec.acceleration[1] / PULL_SCALE, if spec.sidecar then "3 wheels" elseif spec.pedals then "pedals" else spec.engine)
		local ride = Theme.button({
			Position = UDim2.fromOffset(10, 116), Size = UDim2.fromOffset(186, 36),
			BackgroundColor3 = Theme.red, Text = "RIDE",
		}, card)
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
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadDown)

	local toastNumber = 0
	remote.OnClientEvent:Connect(function(ok: boolean, message: string)
		if ok then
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
