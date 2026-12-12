--!strict
-- The bike market menu. BUY: pick a seller on the left (players and local sellers), see their bikes on the right.
-- SELL: sell a bike to the dealer or list it for other players at your own price.
-- Opens from the market booth (BUY) or the sell spot (SELL). The server checks everything; this only asks.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleRoster = require(Shared:WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))
local Upgrades = require(Shared:WaitForChild("Progression"):WaitForChild("Upgrades"))
local Unlocks = require(Shared:WaitForChild("Progression"):WaitForChild("Unlocks"))

local MarketMenu = {}

local function decode(value: any): any
	if type(value) ~= "string" then
		return {}
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, value)
	return if ok and type(result) == "table" then result else {}
end

local function specOf(id: string): any
	for _, spec in ipairs(VehicleRoster) do
		if spec.id == id then
			return spec
		end
	end
	return nil
end

function MarketMenu.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Market") :: RemoteEvent
	local gui = Theme.screen("BikeMarket", 6)
	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 580), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 940, 620)

	Theme.text({
		Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(220, 30), Text = "BIKE MARKET",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local wallet = Theme.text({
		Position = UDim2.fromOffset(240, 12), Size = UDim2.fromOffset(220, 28), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local buyTab = Theme.button({ Position = UDim2.fromOffset(470, 10), Size = UDim2.fromOffset(110, 32), Text = "BUY" }, window)
	local sellTab = Theme.button({ Position = UDim2.fromOffset(590, 10), Size = UDim2.fromOffset(110, 32), Text = "SELL" }, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)
	local toast = Theme.text({
		Position = UDim2.new(0, 18, 1, -34), Size = UDim2.new(1, -36, 0, 24), TextSize = 13, TextColor3 = Theme.cream,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	}, window)

	local function scroller(position: UDim2, size: UDim2): ScrollingFrame
		local frame = Theme.make("ScrollingFrame", {
			Position = position, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, window)
		Theme.make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		return frame
	end
	local sellers = scroller(UDim2.fromOffset(14, 74), UDim2.fromOffset(230, 466))
	local rows = scroller(UDim2.fromOffset(256, 74), UDim2.fromOffset(630, 466))
	local sellersLabel = Theme.text({
		Position = UDim2.fromOffset(18, 52), Size = UDim2.fromOffset(200, 16), Text = "SELLERS", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	-- Filters for the BUY tab
	local CONDITIONS = { 0, 50, 70, 90 }
	local modelFilter: string = "ANY"
	local conditionIndex = 1
	local maxPrice: number? = nil
	local cheapestFirst = true
	local filterBar = Instance.new("Frame")
	filterBar.BackgroundTransparency = 1
	filterBar.Position = UDim2.fromOffset(256, 70)
	filterBar.Size = UDim2.fromOffset(630, 34)
	filterBar.Parent = window
	local modelButton = Theme.button({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(200, 32), TextSize = 12 }, filterBar)
	local conditionButton = Theme.button({ Position = UDim2.fromOffset(208, 0), Size = UDim2.fromOffset(150, 32), TextSize = 12 }, filterBar)
	local priceBox = Theme.make("TextBox", {
		Position = UDim2.fromOffset(366, 0), Size = UDim2.fromOffset(130, 32), BackgroundColor3 = Theme.raised,
		TextColor3 = Theme.cream, PlaceholderText = "max price", PlaceholderColor3 = Theme.muted,
		Font = Enum.Font.GothamBold, TextSize = 12, ClearTextOnFocus = false, Text = "",
	}, filterBar)
	Theme.round(priceBox, 6)
	local sortButton = Theme.button({ Position = UDim2.fromOffset(504, 0), Size = UDim2.fromOffset(126, 32), TextSize = 12 }, filterBar)

	local tab = "buy"
	local selectedSeller: string = "ALL"
	local priceText: { [string]: string } = {}

	local function listings(): { any }
		local list = decode(Workspace:GetAttribute("MarketListings"))
		table.sort(list, function(a, b)
			if cheapestFirst then
				return a.price < b.price
			end
			return a.price > b.price
		end)
		return list
	end

	local function say(ok: boolean, message: string)
		toast.Text = message
		toast.TextColor3 = if ok then Theme.green else Theme.red
	end

	local function clear(frame: ScrollingFrame)
		for _, child in ipairs(frame:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function row(parent: ScrollingFrame, order: number, height: number): Frame
		local frame = Theme.panelFrame({ Size = UDim2.new(1, -8, 0, height), BackgroundColor3 = Theme.raised, LayoutOrder = order }, parent)
		return frame
	end

	local rebuild: () -> ()
	rebuild = function()
		wallet.Text = `{tostring(player:GetAttribute("Rubles") or 0)} rubles`
		sellersLabel.Visible = tab == "buy"
		sellers.Visible = tab == "buy"
		filterBar.Visible = tab == "buy"
		rows.Position = if tab == "buy" then UDim2.fromOffset(256, 112) else UDim2.fromOffset(14, 74)
		rows.Size = if tab == "buy" then UDim2.fromOffset(630, 428) else UDim2.fromOffset(872, 466)
		modelButton.Text = `MODEL: {modelFilter}`
		conditionButton.Text = if CONDITIONS[conditionIndex] == 0 then "CONDITION: ANY" else `CONDITION: {CONDITIONS[conditionIndex]}%+`
		sortButton.Text = if cheapestFirst then "CHEAPEST FIRST" else "PRICIEST FIRST"
		clear(sellers)
		clear(rows)
		local all = listings()

		if tab == "buy" then
			-- Left: everyone with a bike listed. Players first, then the local sellers.
			local names: { string } = {}
			local counts: { [string]: number } = {}
			local isPlayer: { [string]: boolean } = {}
			local display: { [string]: string } = {}
			for _, item in ipairs(all) do
				-- Players are told apart by user id, so two people with the same display name stay separate
				local key = if (item.seller :: number) ~= 0 then tostring(item.seller) else "local:" .. (item.sellerName :: string)
				if not counts[key] then
					table.insert(names, key)
					counts[key] = 0
					display[key] = item.sellerName :: string
				end
				counts[key] += 1
				isPlayer[key] = (item.seller :: number) ~= 0
			end
			table.sort(names, function(a, b)
				if isPlayer[a] ~= isPlayer[b] then
					return isPlayer[a]
				end
				return display[a] < display[b]
			end)
			if selectedSeller ~= "ALL" and not counts[selectedSeller] then
				selectedSeller = "ALL"
			end
			local function sellerButton(key: string, label: string, order: number)
				local button = Theme.button({
					Size = UDim2.new(1, -8, 0, 36), Text = label, LayoutOrder = order, TextSize = 13,
					BackgroundColor3 = if selectedSeller == key then Theme.amber else Theme.raised,
					TextColor3 = if selectedSeller == key then Color3.new(0, 0, 0) else Theme.cream,
				}, sellers)
				button.Activated:Connect(function()
					selectedSeller = key
					rebuild()
				end)
			end
			sellerButton("ALL", `EVERYONE  ({#all})`, 0)
			for index, key in ipairs(names) do
				sellerButton(key, `{display[key]}{if isPlayer[key] then "" else "  (local)"}  -  {counts[key]}`, index)
			end

			local shown = 0
			for _, item in ipairs(all) do
				local itemSpec = specOf(item.vehicleId)
				local itemName = if itemSpec then itemSpec.name else item.vehicleId
				local itemKey = if (item.seller :: number) ~= 0 then tostring(item.seller) else "local:" .. (item.sellerName :: string)
				if (selectedSeller == "ALL" or itemKey == selectedSeller)
					and (modelFilter == "ANY" or itemName == modelFilter)
					and item.condition >= CONDITIONS[conditionIndex]
					and (not maxPrice or item.price <= maxPrice) then
					shown += 1
					local spec = specOf(item.vehicleId)
					local mine = item.seller == player.UserId
					local fitted = if item.parts > 0 then tostring(item.parts) .. " upgrade levels fitted" else "stock engine"
					local card = row(rows, shown, 62)
					Theme.text({
						Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(380, 22), Font = Enum.Font.GothamBlack,
						TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = if spec then spec.name else item.vehicleId,
					}, card)
					Theme.text({
						Position = UDim2.fromOffset(12, 32), Size = UDim2.fromOffset(420, 20), TextSize = 12, TextColor3 = Theme.muted,
						TextXAlignment = Enum.TextXAlignment.Left,
						Text = `{item.sellerName}  -  condition {item.condition}%  -  {fitted}`,
					}, card)
					Theme.text({
						Position = UDim2.fromOffset(440, 18), Size = UDim2.fromOffset(90, 24), Text = `{item.price}`,
						TextColor3 = Theme.amber, Font = Enum.Font.GothamBold, TextSize = 17,
					}, card)
					local buy = Theme.button({
						Position = UDim2.fromOffset(540, 14), Size = UDim2.fromOffset(78, 34), TextSize = 13,
						Text = if mine then "YOURS" else "BUY",
					}, card)
					buy.Activated:Connect(function()
						if not mine then
							remote:FireServer("buy", item.id)
						end
					end)
				end
			end
			if shown == 0 then
				Theme.text({ Size = UDim2.new(1, 0, 0, 40), Text = "No bikes match. Change the filters or pick another seller.", TextColor3 = Theme.muted }, rows)
			end
		else
			-- Sell tab: your own bikes.
			local owned = decode(player:GetAttribute("Owned"))
			local tuned = decode(player:GetAttribute("Upgrades"))
			local condition = decode(player:GetAttribute("Condition"))
			local order = 0
			for _, spec in ipairs(VehicleRoster) do
				if owned[spec.id] == true then
					order += 1
					local health = (condition[spec.id] or 100) :: number
					local offer = Unlocks.dealerOffer(spec, health, Upgrades.partsValue(tuned[spec.id], spec.category))
					local listed: any = nil
					for _, item in ipairs(all) do
						if item.seller == player.UserId and item.vehicleId == spec.id then
							listed = item
						end
					end
					local card = row(rows, order, 62)
					Theme.text({
						Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(260, 22), Font = Enum.Font.GothamBlack,
						TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Text = spec.name,
					}, card)
					Theme.text({
						Position = UDim2.fromOffset(12, 32), Size = UDim2.fromOffset(300, 20), TextSize = 12, TextColor3 = Theme.muted,
						TextXAlignment = Enum.TextXAlignment.Left,
						Text = if listed then `Listed for {listed.price} rubles` else `condition {math.floor(health)}%  -  dealer pays {offer}`,
					}, card)
					if listed then
						local cancel = Theme.button({
							Position = UDim2.fromOffset(650, 14), Size = UDim2.fromOffset(200, 34), Text = "TAKE OFF THE MARKET", TextSize = 12,
						}, card)
						cancel.Activated:Connect(function()
							remote:FireServer("cancel", spec.id)
						end)
					else
						local box = Theme.make("TextBox", {
							Position = UDim2.fromOffset(330, 14), Size = UDim2.fromOffset(110, 34), BackgroundColor3 = Theme.panel,
							TextColor3 = Theme.cream, PlaceholderText = "price", PlaceholderColor3 = Theme.muted,
							Font = Enum.Font.GothamBold, TextSize = 14, ClearTextOnFocus = false,
							Text = priceText[spec.id] or tostring(math.floor(offer * 1.5 / 5 + 0.5) * 5),
						}, card)
						Theme.round(box, 6)
						box.FocusLost:Connect(function()
							priceText[spec.id] = box.Text
						end)
						local list = Theme.button({
							Position = UDim2.fromOffset(450, 14), Size = UDim2.fromOffset(100, 34), Text = "LIST FOR SALE", TextSize = 12,
						}, card)
						list.Activated:Connect(function()
							local price = tonumber((box.Text:gsub("[^%d]", "")))
							if price then
								priceText[spec.id] = nil
								remote:FireServer("list", spec.id, price)
							else
								say(false, "Type a price in rubles first.")
							end
						end)
						local sell = Theme.button({
							Position = UDim2.fromOffset(560, 14), Size = UDim2.fromOffset(150, 34), Text = `SELL TO DEALER  {offer}`, TextSize = 12,
						}, card)
						sell.Activated:Connect(function()
							remote:FireServer("sell", spec.id)
						end)
					end
				end
			end
			if order == 0 then
				Theme.text({ Size = UDim2.new(1, 0, 0, 40), Text = "You have no bikes to sell.", TextColor3 = Theme.muted }, rows)
			end
		end
	end

	local function open(which: string)
		tab = which
		toast.Text = ""
		window.Visible = true
		rebuild()
	end

	modelButton.Activated:Connect(function()
		-- Cycle through the models that are actually for sale
		local names: { string } = {}
		local seen: { [string]: boolean } = {}
		for _, item in ipairs(listings()) do
			local spec = specOf(item.vehicleId)
			local name = if spec then spec.name else item.vehicleId
			if not seen[name] then
				seen[name] = true
				table.insert(names, name)
			end
		end
		table.sort(names)
		table.insert(names, 1, "ANY")
		local index = table.find(names, modelFilter) or 0
		modelFilter = names[index % #names + 1]
		rebuild()
	end)
	conditionButton.Activated:Connect(function()
		conditionIndex = conditionIndex % #CONDITIONS + 1
		rebuild()
	end)
	sortButton.Activated:Connect(function()
		cheapestFirst = not cheapestFirst
		rebuild()
	end)
	priceBox.FocusLost:Connect(function()
		maxPrice = tonumber((priceBox.Text:gsub("[^%d]", "")))
		rebuild()
	end)
	buyTab.Activated:Connect(function()
		open("buy")
	end)
	sellTab.Activated:Connect(function()
		open("sell")
	end)
	close.Activated:Connect(function()
		window.Visible = false
	end)
	remote.OnClientEvent:Connect(function(ok: boolean, message: string)
		say(ok, message)
		if window.Visible then
			rebuild()
		end
	end)
	local function refresh()
		-- Do not rebuild under someone who is typing a price
		if window.Visible and not UserInputService:GetFocusedTextBox() then
			rebuild()
		end
	end
	Workspace:GetAttributeChangedSignal("MarketListings"):Connect(refresh)
	for _, name in ipairs({ "Rubles", "Owned", "Condition", "Upgrades" }) do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= player then
			return
		end
		if prompt.Name == "MarketPrompt" then
			open("buy")
		elseif prompt.Name == "SellSpotPrompt" then
			open("sell")
		end
	end)
	-- Walking away from the market closes it, so a stale menu never sits on screen.
	task.spawn(function()
		while true do
			task.wait(1)
			if window.Visible then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local near = false
				for _, name in ipairs({ "MarketPosition", "SellSpotPosition" }) do
					local position = Workspace:GetAttribute(name)
					if root and root:IsA("BasePart") and typeof(position) == "Vector3" and (root.Position - position).Magnitude < 60 then
						near = true
					end
				end
				if not near then
					window.Visible = false
				end
			end
		end
	end)
end

return table.freeze(MarketMenu)
