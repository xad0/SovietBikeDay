--!nonstrict
-- The used bike market screen. Left: the bikes for sale. Right: look the bike over, pay to inspect its
-- hidden parts, haggle with a timing minigame, then buy. All prices, floors and results live on the
-- server; this screen only shows them and reports how well the timing bar was hit.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleRoster = require(Shared:WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))

local MarketMenu = {}

local INSPECT_ORDER = { "engine", "clutch", "chain", "papers" }
local TACTICS = {
	{ id = "lowball", label = "LOWBALL", hint = "Big cut, hard to land" },
	{ id = "fair", label = "FAIR OFFER", hint = "Modest cut, easier" },
	{ id = "flaw", label = "POINT OUT A FLAW", hint = "Needs a defect you have found" },
	{ id = "charm", label = "SMALL TALK", hint = "Small cut, builds rapport" },
	{ id = "walk", label = "WALK AWAY", hint = "A bluff: they may call you back" },
}

local function specFor(vehicleId: string)
	for _, spec in ipairs(VehicleRoster) do
		if spec.id == vehicleId then
			return spec
		end
	end
	return nil
end

function MarketMenu.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Market") :: RemoteEvent
	local gui = Theme.screen("UsedMarket", 7)
	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(960, 620), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 1000, 660)

	Theme.text({
		Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(300, 30), Text = "USED BIKE MARKET",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local wallet = Theme.text({
		Position = UDim2.fromOffset(330, 12), Size = UDim2.fromOffset(240, 28), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local timer = Theme.text({
		Position = UDim2.fromOffset(580, 14), Size = UDim2.fromOffset(280, 24), TextColor3 = Theme.muted, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)

	local list = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 52), Size = UDim2.fromOffset(250, 556), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, window)
	Theme.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	local detail = Theme.panelFrame({
		Position = UDim2.fromOffset(276, 52), Size = UDim2.fromOffset(670, 556), BackgroundColor3 = Theme.raised,
	}, window)
	local title = Theme.text({
		Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(640, 30), Font = Enum.Font.GothamBlack, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local sellerLine = Theme.text({
		Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(640, 18), TextSize = 12, TextColor3 = Theme.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local priceLine = Theme.text({
		Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(420, 30), Font = Enum.Font.GothamBold, TextSize = 20,
		TextColor3 = Theme.amber, TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local patienceLine = Theme.text({
		Position = UDim2.fromOffset(440, 68), Size = UDim2.fromOffset(214, 22), TextSize = 12, TextColor3 = Theme.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, detail)

	Theme.text({
		Position = UDim2.fromOffset(16, 100), Size = UDim2.fromOffset(300, 16), Text = "WHAT YOU CAN SEE", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local seenText = Theme.text({
		Position = UDim2.fromOffset(16, 118), Size = UDim2.fromOffset(300, 150), TextSize = 12, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, detail)
	Theme.text({
		Position = UDim2.fromOffset(340, 100), Size = UDim2.fromOffset(300, 16), Text = "INSPECT (costs rubles)", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local inspectButtons = {}
	for index, kind in ipairs(INSPECT_ORDER) do
		inspectButtons[kind] = Theme.button({
			Position = UDim2.fromOffset(340 + ((index - 1) % 2) * 160, 120 + math.floor((index - 1) / 2) * 38),
			Size = UDim2.fromOffset(150, 32), TextSize = 12,
		}, detail)
	end
	local foundText = Theme.text({
		Position = UDim2.fromOffset(340, 200), Size = UDim2.fromOffset(310, 80), TextSize = 12, TextWrapped = true,
		TextColor3 = Theme.amber, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, detail)

	Theme.text({
		Position = UDim2.fromOffset(16, 290), Size = UDim2.fromOffset(300, 16), Text = "HAGGLE", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, detail)
	local tacticButtons = {}
	for index, tactic in ipairs(TACTICS) do
		tacticButtons[tactic.id] = Theme.button({
			Position = UDim2.fromOffset(16 + (index - 1) * 128, 310), Size = UDim2.fromOffset(122, 40), TextSize = 11,
			Text = tactic.label, TextWrapped = true,
		}, detail)
	end
	local hintText = Theme.text({
		Position = UDim2.fromOffset(16, 354), Size = UDim2.fromOffset(640, 16), TextSize = 11, TextColor3 = Theme.muted,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "Pick a tactic, then stop the marker inside the green zone.",
	}, detail)
	local replyText = Theme.text({
		Position = UDim2.fromOffset(16, 378), Size = UDim2.fromOffset(640, 56), TextSize = 15, TextWrapped = true,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
	}, detail)

	-- Timing minigame: stop the sliding marker inside the green zone.
	local game = Theme.panelFrame({
		Position = UDim2.fromOffset(16, 440), Size = UDim2.fromOffset(640, 100), BackgroundColor3 = Theme.panel, Visible = false,
	}, detail)
	local bar = Theme.make("Frame", {
		Position = UDim2.fromOffset(20, 18), Size = UDim2.fromOffset(600, 30), BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
	}, game)
	Theme.round(bar, 6)
	local zone = Theme.make("Frame", { BackgroundColor3 = Theme.green, BorderSizePixel = 0, Size = UDim2.fromScale(0.2, 1) }, bar)
	Theme.round(zone, 6)
	local marker = Theme.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Theme.cream, BorderSizePixel = 0, Size = UDim2.new(0, 5, 1, 8),
		Position = UDim2.new(0, 0, 0, -4),
	}, bar)
	local stopButton = Theme.button({
		Position = UDim2.fromOffset(20, 58), Size = UDim2.fromOffset(600, 32), Text = "NOW!  (click or press Space)",
		BackgroundColor3 = Theme.amber, TextColor3 = Color3.fromRGB(30, 28, 24),
	}, game)

	local buyButton = Theme.button({
		Position = UDim2.fromOffset(16, 506), Size = UDim2.fromOffset(300, 38), TextSize = 16, BackgroundColor3 = Theme.green,
		TextColor3 = Color3.fromRGB(24, 28, 22),
	}, detail)
	local leaveNote = Theme.text({
		Position = UDim2.fromOffset(330, 512), Size = UDim2.fromOffset(326, 28), TextSize = 11, TextColor3 = Theme.muted,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "New bikes arrive every ten minutes. Hidden faults only show up if you inspect that part.",
	}, detail)

	local data = nil
	local selected = nil
	local playing = false
	local cards = {}
	local readyAt = 0

	local function listing(key)
		if data then
			for _, entry in ipairs(data.listings) do
				if entry.key == key then
					return entry
				end
			end
		end
		return nil
	end

	local function say(text, good)
		replyText.Text = text or ""
		replyText.TextColor3 = if good then Theme.green else Theme.cream
	end

	local function render()
		if not data then
			return
		end
		wallet.Text = `Rubles: {player:GetAttribute("Rubles") or 0}`
		for _, card in pairs(cards) do
			card:Destroy()
		end
		table.clear(cards)
		for index, entry in ipairs(data.listings) do
			local spec = specFor(entry.vehicleId)
			local card = Theme.button({
				LayoutOrder = index, Size = UDim2.new(1, -8, 0, 64), TextSize = 12, TextWrapped = true,
				BackgroundColor3 = if entry.key == selected then Theme.green else Theme.raised,
				TextColor3 = if entry.key == selected then Color3.fromRGB(24, 28, 22) else Theme.cream,
				Text = `{if spec then spec.name else entry.vehicleId}\n{entry.price} rubles   ·   {if entry.status == "sold" then "SOLD" elseif entry.status == "locked" then "seller gone" else entry.sellerKind}`,
			}, list)
			card.MouseButton1Click:Connect(function()
				selected = entry.key
				say("", false)
				render()
			end)
			cards[entry.key] = card
		end
		local entry = listing(selected)
		detail.Visible = entry ~= nil
		if not entry then
			return
		end
		local spec = specFor(entry.vehicleId)
		title.Text = if spec then `{spec.name}  ({spec.category})` else entry.vehicleId
		sellerLine.Text = `Seller: {entry.sellerName}, {entry.sellerKind}`
		priceLine.Text = if entry.price < entry.asking then `Now {entry.price} rubles   (asked {entry.asking})` else `Asking {entry.asking} rubles`
		local dots = ""
		for i = 1, entry.maxPatience do
			dots ..= if i <= entry.patience then "● " else "○ "
		end
		patienceLine.Text = `Seller's patience  {dots}`
		seenText.Text = if #entry.seen == 0 then "Nothing obviously wrong from the outside." else "• " .. table.concat(entry.seen, "\n• ")
		for kind, button in pairs(inspectButtons) do
			local info = data.inspections[kind]
			local done = entry.checked[kind] == true
			button.Text = if done then `✓ {info.label}` else `{info.label}  ({info.price}₽)`
			button.BackgroundColor3 = if done then Theme.panel else Theme.raised
			button.Active = not done
		end
		foundText.Text = if #entry.found == 0 then "No hidden faults found yet." else "Found by inspection:\n• " .. table.concat(entry.found, "\n• ")
		local open = entry.status == "open"
		for id, button in pairs(tacticButtons) do
			local usable = open and not playing and not (id == "flaw" and not entry.flawReady)
			button.BackgroundColor3 = if usable then Theme.raised else Theme.panel
			button.TextColor3 = if usable then Theme.cream else Theme.muted
		end
		buyButton.Text = if entry.status == "sold" then "SOLD" elseif entry.status == "locked" then "Seller walked off" else `BUY FOR {entry.price} RUBLES`
		buyButton.BackgroundColor3 = if open then Theme.green else Theme.panel
	end

	local function runMinigame(zoneWidth, onDone)
		playing = true
		game.Visible = true
		local center = 0.18 + math.random() * 0.64
		zone.Position = UDim2.fromScale(center - zoneWidth / 2, 0)
		zone.Size = UDim2.fromScale(zoneWidth, 1)
		local speed = 0.8 + math.random() * 0.5
		local started = os.clock()
		local position = 0
		local connection, inputConnection
		local function finish()
			if connection then
				connection:Disconnect()
				inputConnection:Disconnect()
				connection = nil
			else
				return
			end
			game.Visible = false
			playing = false
			local distance = math.abs(position - center)
			onDone(math.clamp(1 - distance / (zoneWidth / 2), 0, 1))
		end
		connection = RunService.RenderStepped:Connect(function()
			local phase = ((os.clock() - started) * speed) % 2
			position = if phase < 1 then phase else 2 - phase
			marker.Position = UDim2.new(position, 0, 0, -4)
		end)
		inputConnection = UserInputService.InputBegan:Connect(function(input, processed)
			if input.KeyCode == Enum.KeyCode.Space then
				finish()
			end
		end)
		stopButton.MouseButton1Click:Once(finish)
	end

	for _, kind in ipairs(INSPECT_ORDER) do
		inspectButtons[kind].MouseButton1Click:Connect(function()
			local entry = listing(selected)
			if entry and not entry.checked[kind] and entry.status ~= "sold" then
				remote:FireServer("inspect", entry.key, kind)
			end
		end)
	end
	for _, tactic in ipairs(TACTICS) do
		tacticButtons[tactic.id].MouseEnter:Connect(function()
			hintText.Text = tactic.hint
		end)
		tacticButtons[tactic.id].MouseButton1Click:Connect(function()
			local entry = listing(selected)
			if not entry or playing or entry.status ~= "open" then
				return
			end
			if tactic.id == "flaw" and not entry.flawReady then
				say("You have no flaw to point out. Inspect the bike first.", false)
				return
			end
			if tactic.id == "walk" then
				remote:FireServer("haggle", entry.key, "walk", 0)
				return
			end
			local zoneWidth = data.tactics[tactic.id].zone + 0.04 * entry.rapport
			runMinigame(zoneWidth, function(accuracy)
				remote:FireServer("haggle", entry.key, tactic.id, accuracy)
			end)
		end)
	end
	buyButton.MouseButton1Click:Connect(function()
		local entry = listing(selected)
		if entry and entry.status == "open" and os.clock() > readyAt then
			readyAt = os.clock() + 0.6
			remote:FireServer("buy", entry.key)
		end
	end)

	local function hide()
		window.Visible = false
		remote:FireServer("close")
	end
	close.MouseButton1Click:Connect(hide)

	remote.OnClientEvent:Connect(function(kind, payload, reply)
		if kind == "reply" then
			say(payload and payload.text, payload and payload.good)
			return
		end
		if kind ~= "state" then
			return
		end
		data = payload
		if not selected or not listing(selected) then
			selected = payload.listings[1] and payload.listings[1].key or nil
		end
		if reply then
			say(reply.text, reply.good)
		end
		render()
	end)

	player:GetAttributeChangedSignal("Rubles"):Connect(function()
		if window.Visible then
			wallet.Text = `Rubles: {player:GetAttribute("Rubles") or 0}`
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if window.Visible and data then
				data.secondsLeft = math.max(0, data.secondsLeft - 1)
				timer.Text = `New bikes in {math.floor(data.secondsLeft / 60)}:{string.format("%02d", data.secondsLeft % 60)}`
			end
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player and prompt.Name == "MarketPrompt" then
			window.Visible = true
			say("Walk the yard. Look the bikes over, then talk price.", false)
			remote:FireServer("open")
		end
	end)
end

return table.freeze(MarketMenu)
