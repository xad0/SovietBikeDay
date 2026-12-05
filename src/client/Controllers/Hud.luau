--!strict
-- Riding dashboard: speedometer dial, rev bar, gear box and engine lamps.

local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)

local Hud = {}

local DIAL_MAX = 140
local SWEEP = 240 -- degrees from zero to full scale
local REDLINE = 5600
local SEGMENTS = 20

function Hud.create(onAction: (string) -> ())
	local touch = UserInputService.TouchEnabled
	local gui = Theme.screen("RideHud", 2)
	local panel = Theme.panelFrame({
		Name = "Dashboard", Visible = false, Size = UDim2.fromOffset(380, 190),
		AnchorPoint = if touch then Vector2.new(0.5, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(0.5, 0, 0, 8) else UDim2.new(1, -18, 1, -18),
		BackgroundTransparency = 0.08,
	}, gui)
	Theme.fitScale(panel, if touch then 760 else 900, if touch then 520 else 560)

	local dial = Theme.make("Frame", {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(166, 166),
		BackgroundColor3 = Color3.fromRGB(14, 16, 14), BorderSizePixel = 0,
	}, panel)
	Theme.round(dial, 83)
	Theme.outline(dial, Theme.muted, 3)

	-- Places a child on the dial at a speed value, turned to point outward.
	local function onDial(value: number, radius: number): (UDim2, number)
		local degrees = -SWEEP / 2 + SWEEP * value / DIAL_MAX
		local radians = math.rad(degrees)
		return UDim2.new(0.5, math.sin(radians) * radius, 0.5, -math.cos(radians) * radius), degrees
	end
	for value = 0, DIAL_MAX, 10 do
		local major = value % 20 == 0
		local position, degrees = onDial(value, 74)
		Theme.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Rotation = degrees,
			Size = UDim2.fromOffset(if major then 3 else 1, if major then 10 else 6),
			BackgroundColor3 = if value >= 100 then Theme.red else Theme.cream, BorderSizePixel = 0,
		}, dial)
		if major then
			Theme.text({
				AnchorPoint = Vector2.new(0.5, 0.5), Position = (onDial(value, 58)),
				Size = UDim2.fromOffset(28, 14), Text = tostring(value), TextSize = 10,
			}, dial)
		end
	end
	local needle = Theme.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, 128), BackgroundTransparency = 1,
	}, dial)
	Theme.make("Frame", { Size = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = Theme.red, BorderSizePixel = 0 }, needle)
	local hub = Theme.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Theme.cream, BorderSizePixel = 0,
	}, dial)
	Theme.round(hub, 7)
	local speedText = Theme.text({
		Position = UDim2.new(0, 0, 0.6, 0), Size = UDim2.new(1, 0, 0, 30),
		Font = Enum.Font.GothamBlack, TextSize = 28, Text = "0",
	}, dial)
	Theme.text({
		Position = UDim2.new(0, 0, 0.78, 0), Size = UDim2.new(1, 0, 0, 14),
		TextSize = 10, TextColor3 = Theme.muted, Text = "km/h",
	}, dial)

	local nameText = Theme.text({
		Position = UDim2.fromOffset(190, 12), Size = UDim2.fromOffset(178, 22),
		Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, panel)
	local gearBox = Theme.panelFrame({
		Position = UDim2.fromOffset(190, 40), Size = UDim2.fromOffset(62, 62), BackgroundColor3 = Theme.raised,
	}, panel)
	local gearText = Theme.text({ Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, TextSize = 34, Text = "N" }, gearBox)
	local function lamp(y: number): TextLabel
		local label = Theme.text({
			Position = UDim2.fromOffset(262, y), Size = UDim2.fromOffset(106, 28),
			Font = Enum.Font.GothamBold, TextSize = 12,
		}, panel)
		label.BackgroundTransparency = 0
		label.BackgroundColor3 = Theme.raised
		Theme.round(label, 6)
		return label
	end
	local engineLamp = lamp(40)
	local gearLamp = lamp(74)

	local revBars: { Frame } = {}
	for index = 1, SEGMENTS do
		revBars[index] = Theme.make("Frame", {
			Position = UDim2.fromOffset(190 + (index - 1) * 9, 112), Size = UDim2.fromOffset(7, 18),
			BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
		}, panel)
	end

	if touch then
		for index, entry in ipairs({ { "Engine", "engine" }, { "Auto", "auto" }, { "Exit", "dismount" } }) do
			local button = Theme.button({
				Position = UDim2.fromOffset(190 + (index - 1) * 61, 138), Size = UDim2.fromOffset(56, 40), Text = entry[1], TextSize = 12,
			}, panel)
			button.Activated:Connect(function()
				onAction(entry[2])
			end)
		end
	else
		Theme.text({
			Position = UDim2.fromOffset(190, 136), Size = UDim2.fromOffset(178, 44),
			TextSize = 10, TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
			Text = "F engine · W/S drive · A/D steer\nShift clutch + Q/E gear · G auto\nSpace get off · M garage · N map",
		}, panel)
	end

	local vehicle: Model? = nil
	local shown = 0
	local self = {}

	function self.setVehicle(model: Model?)
		vehicle = model
		shown = 0
		panel.Visible = model ~= nil
		nameText.Text = if model then model.Name else ""
	end

	function self.update()
		local model = vehicle
		if not model then
			return
		end
		local speed = (model:GetAttribute("SpeedKmh") or 0) :: number
		local rpm = (model:GetAttribute("EngineRPM") or 0) :: number
		local gear = (model:GetAttribute("Gear") or 0) :: number
		local running = model:GetAttribute("EngineRunning") == true
		local automatic = model:GetAttribute("AutoGears") == true
		shown += (speed - shown) * 0.2
		needle.Rotation = -SWEEP / 2 + SWEEP * math.clamp(shown / DIAL_MAX, 0, 1)
		speedText.Text = tostring(speed)
		gearText.Text = if gear == 0 then "N" else tostring(gear)
		gearText.TextColor3 = if gear == 0 then Theme.green else Theme.cream
		engineLamp.Text = if running then "ENGINE ON" else "ENGINE OFF"
		engineLamp.BackgroundColor3 = if running then Theme.green else Theme.red
		gearLamp.Text = if automatic then "AUTO GEARS" else "MANUAL"
		gearLamp.BackgroundColor3 = if automatic then Theme.amber else Theme.raised
		local lit = math.floor(rpm / REDLINE * SEGMENTS + 0.5)
		for index, bar in ipairs(revBars) do
			bar.BackgroundColor3 = if index > lit then Theme.raised
				elseif index > SEGMENTS - 3 then Theme.red
				elseif index > SEGMENTS - 8 then Theme.amber
				else Theme.green
		end
	end

	return self
end

return table.freeze(Hud)
