--!strict
-- The workbench in the garage: pick one of your vehicles and fit the parts you bought at the shop.
-- Opens from the workbench prompt. The server checks that you are at the bench and own the part.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleRoster = require(Shared:WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))
local Upgrades = require(Shared:WaitForChild("Progression"):WaitForChild("Upgrades"))
local Unlocks = require(Shared:WaitForChild("Progression"):WaitForChild("Unlocks"))

local WorkbenchMenu = {}

local function decode(value: any): { [string]: any }
	return if type(value) == "string" then HttpService:JSONDecode(value) else {}
end

-- openShop opens the parts shop for a vehicle.
function WorkbenchMenu.start(openShop: (any?) -> ())
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Garage") :: RemoteEvent
	local gui = Theme.screen("Workbench", 6)
	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(720, 500), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 760, 540)

	Theme.text({
		Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(220, 30), Text = "WORKBENCH",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	Theme.text({
		Position = UDim2.fromOffset(230, 14), Size = UDim2.fromOffset(330, 24), TextSize = 12, TextColor3 = Theme.muted,
		Text = "Fit the parts you bought at the spare parts shop.", TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)

	Theme.text({
		Position = UDim2.fromOffset(18, 52), Size = UDim2.fromOffset(180, 16), Text = "YOUR VEHICLES", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local list = Theme.make("ScrollingFrame", {
		Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(190, 372), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, window)
	Theme.make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	local title = Theme.text({
		Position = UDim2.fromOffset(216, 52), Size = UDim2.fromOffset(300, 22), Font = Enum.Font.GothamBlack,
		TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local shopButton = Theme.button({
		Position = UDim2.fromOffset(556, 50), Size = UDim2.fromOffset(150, 28), TextSize = 12, Text = "OPEN PARTS SHOP",
	}, window)

	local state: { selected: any } = { selected = nil }
	-- One row per part type: what is on the bike now, and the best part waiting in your bag.
	local rows: { { slot: any, fitted: TextLabel, info: TextLabel, fit: TextButton, tier: number } } = {}
	for index, slot in ipairs(Upgrades.list) do
		local row = Theme.panelFrame({
			Position = UDim2.fromOffset(216, 86 + (index - 1) * 35), Size = UDim2.fromOffset(490, 32),
			BackgroundColor3 = Theme.raised,
		}, window)
		Theme.text({
			Position = UDim2.fromOffset(10, 2), Size = UDim2.fromOffset(110, 14), Text = slot.name, TextSize = 12,
			Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
		}, row)
		local fitted = Theme.text({
			Position = UDim2.fromOffset(10, 16), Size = UDim2.fromOffset(180, 13), TextSize = 10, TextColor3 = Theme.muted,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local info = Theme.text({
			Position = UDim2.fromOffset(196, 2), Size = UDim2.fromOffset(170, 28), TextSize = 10, TextColor3 = Theme.muted,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local fit = Theme.button({
			Position = UDim2.new(1, -116, 0, 3), Size = UDim2.fromOffset(110, 26), TextSize = 11, Text = "",
		}, row)
		local entry = { slot = slot, fitted = fitted, info = info, fit = fit, tier = 0 }
		fit.Activated:Connect(function()
			if state.selected and entry.tier > 0 then
				remote:FireServer("install", state.selected.id, slot.id, entry.tier)
			end
		end)
		rows[index] = entry
	end

	local status = Theme.text({
		Position = UDim2.fromOffset(216, 474), Size = UDim2.fromOffset(490, 20), TextSize = 12,
		TextColor3 = Theme.cream, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	local liftNote = Theme.text({
		Position = UDim2.fromOffset(216, 440), Size = UDim2.fromOffset(490, 30), TextSize = 12, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, window)
	local vehicleButtons: { { spec: any, button: TextButton } } = {}
	local refresh: () -> ()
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

	function refresh()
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
		title.Text = spec.name
		-- Parts can only be fitted with the bike up on the lift (when this map has one).
		local needsLift = workspace:GetAttribute("LiftPosition") ~= nil
		local onLift = not needsLift or player:GetAttribute("BikeOnLift") == spec.id
		if onLift then
			liftNote.Text = "Bike is on the lift. Ready to fit parts."
			liftNote.TextColor3 = Theme.green
		else
			liftNote.Text = "Put this bike on the lift first: ride it into the garage, get off, switch the engine off, then use the lift (R)."
			liftNote.TextColor3 = Theme.amber
		end
		local tuning = decode(player:GetAttribute("Upgrades"))[spec.id] or {}
		local bag = decode(player:GetAttribute("Stock"))[spec.id] or {}
		for _, row in ipairs(rows) do
			local parts = Upgrades.parts(row.slot, spec.id, spec.category, spec.displacementCc)
			local fittedTier = (tuning[row.slot.id] or 0) :: number
			row.fitted.Text = if fittedTier > 0 then parts[fittedTier].name else "Factory part"
			local waiting = 0
			for key in pairs(bag) do
				local slotId, tier = Upgrades.parseBagKey(key)
				if slotId == row.slot.id and tier and tier > waiting then
					waiting = tier
				end
			end
			row.tier = if waiting > fittedTier then waiting else 0
			if row.tier == 0 then
				row.info.Text = "Nothing in your bag for this."
				row.info.TextColor3 = Theme.muted
				row.fit.Text = "NO PART"
				row.fit.BackgroundColor3 = Theme.panel
			else
				local blocked = Upgrades.blocked(row.slot, row.tier, tuning)
				row.info.Text = blocked or parts[row.tier].name
				row.info.TextColor3 = if blocked then Theme.amber else Theme.cream
				row.fit.Text = if blocked then "LOCKED" elseif not onLift then "NEEDS LIFT" else "FIT PART"
				row.fit.BackgroundColor3 = if blocked or not onLift then Theme.panel else Theme.red
			end
		end
	end

	for _, attribute in ipairs({ "Upgrades", "Stock", "Owned", "CanSpawnAny", "BikeOnLift" }) do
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

	close.Activated:Connect(function()
		window.Visible = false
	end)
	shopButton.Activated:Connect(function()
		window.Visible = false
		openShop(state.selected)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player and prompt.Name == "WorkbenchPrompt" then
			window.Visible = true
			refresh()
		end
	end)
end

return table.freeze(WorkbenchMenu)
