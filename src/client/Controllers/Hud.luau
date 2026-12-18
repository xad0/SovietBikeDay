--!strict
local Players = game:GetService("Players")
-- Riding interface, in three separate pieces:
--   speedometer (bottom right): speed, gear, gearbox mode, clutch and a rev bar
--   engine panel (beside it): what the engine is doing, its health and its temperature
--   controls card (bottom left): the keys, hidden or shown with H
-- plus a banner at the top for short messages from the vehicle.

local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)

local Hud = {}

local DIAL_MAX = 140
local SWEEP = 240 -- degrees from zero to full scale
local SEGMENTS = 20

local function caption(parent: Instance, text: string, x: number, y: number, width: number): TextLabel
	return Theme.text({
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 14), Text = text, TextSize = 10,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

-- A labelled horizontal meter. Returns functions to set its fill (0-1), colour and value text.
local function meter(parent: Instance, title: string, y: number): (number, Color3, string) -> ()
	caption(parent, title, 14, y, 120)
	local value = Theme.text({
		Position = UDim2.fromOffset(134, y), Size = UDim2.fromOffset(132, 14), TextSize = 11,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Right,
	}, parent)
	local track = Theme.make("Frame", {
		Position = UDim2.fromOffset(14, y + 18), Size = UDim2.fromOffset(252, 8),
		BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
	}, parent)
	Theme.round(track, 4)
	local fill = Theme.make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
	Theme.round(fill, 4)
	return function(fraction: number, color: Color3, text: string)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		fill.BackgroundColor3 = color
		value.Text = text
		value.TextColor3 = color
	end
end

local function lamp(parent: Instance, x: number, y: number, width: number, height: number, size: number): TextLabel
	local label = Theme.text({
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height),
		Font = Enum.Font.GothamBold, TextSize = size,
	}, parent)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = Theme.raised
	Theme.round(label, 6)
	return label
end

function Hud.create()
	local gui = Theme.screen("RideHud", 2)

	-- Speedometer and engine panel sit in one frame that scales together on small screens.
	local cluster = Theme.make("Frame", {
		Name = "Dashboard", Visible = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(600, 230),
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
	}, gui)
	Theme.fitScale(cluster, 900, 560)

	-- ===== Speedometer =====
	local speedo = Theme.panelFrame({
		Name = "Speedometer", Position = UDim2.fromOffset(300, 0), Size = UDim2.fromOffset(300, 230),
		BackgroundTransparency = 0.08,
	}, cluster)
	local dial = Theme.make("Frame", {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 176),
		BackgroundColor3 = Color3.fromRGB(14, 16, 14), BorderSizePixel = 0,
	}, speedo)
	Theme.round(dial, 88)
	Theme.outline(dial, Theme.muted, 3)

	-- Places a child on the dial at a speed value, turned to point outward.
	local function onDial(value: number, radius: number): (UDim2, number)
		local degrees = -SWEEP / 2 + SWEEP * value / DIAL_MAX
		local radians = math.rad(degrees)
		return UDim2.new(0.5, math.sin(radians) * radius, 0.5, -math.cos(radians) * radius), degrees
	end
	for value = 0, DIAL_MAX, 10 do
		local major = value % 20 == 0
		local position, degrees = onDial(value, 79)
		Theme.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Rotation = degrees,
			Size = UDim2.fromOffset(if major then 3 else 1, if major then 10 else 6),
			BackgroundColor3 = if value >= 100 then Theme.red else Theme.cream, BorderSizePixel = 0,
		}, dial)
		if major then
			Theme.text({
				AnchorPoint = Vector2.new(0.5, 0.5), Position = (onDial(value, 62)),
				Size = UDim2.fromOffset(28, 14), Text = tostring(value), TextSize = 10,
			}, dial)
		end
	end
	local needle = Theme.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, 136), BackgroundTransparency = 1,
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
	local unitText = Theme.text({
		Position = UDim2.new(0, 0, 0.78, 0), Size = UDim2.new(1, 0, 0, 14),
		TextSize = 10, TextColor3 = Theme.muted, Text = "km/h",
	}, dial)

	-- Gear box with its label, then gearbox mode and clutch lamps.
	local gearBox = Theme.panelFrame({
		Position = UDim2.fromOffset(200, 12), Size = UDim2.fromOffset(88, 88), BackgroundColor3 = Theme.raised,
	}, speedo)
	Theme.text({
		Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 12), Text = "GEAR", TextSize = 10, TextColor3 = Theme.muted,
	}, gearBox)
	local gearText = Theme.text({
		Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 1, -22),
		Font = Enum.Font.GothamBlack, TextSize = 50, Text = "N",
	}, gearBox)
	local modeLamp = lamp(speedo, 200, 110, 88, 28, 12)
	local clutchLamp = lamp(speedo, 200, 144, 88, 28, 12)

	local revBars: { Frame } = {}
	for index = 1, SEGMENTS do
		revBars[index] = Theme.make("Frame", {
			Position = UDim2.fromOffset(12 + (index - 1) * 14, 198), Size = UDim2.fromOffset(11, 20),
			BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
		}, speedo)
	end

	-- ===== Engine panel =====
	local enginePanel = Theme.panelFrame({
		Name = "Engine", Position = UDim2.fromOffset(0, 30), Size = UDim2.fromOffset(280, 282),
		BackgroundTransparency = 0.08,
	}, cluster)
	local nameText = Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(252, 20),
		Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, enginePanel)
	local engineLamp = lamp(enginePanel, 14, 32, 252, 34, 15)
	local setHealth = meter(enginePanel, "ENGINE HEALTH", 74)
	local setTemperature = meter(enginePanel, "TEMPERATURE", 112)
	-- Starting switches: ignition, fuel tap and choke.
	local switchLamps: { TextLabel } = {}
	for index = 1, 3 do
		switchLamps[index] = lamp(enginePanel, 14 + (index - 1) * 86, 142, 80, 22, 11)
	end
	local setFuel = meter(enginePanel, "FUEL", 170)
	local wearText = Theme.text({
		Position = UDim2.fromOffset(14, 208), Size = UDim2.fromOffset(252, 16), TextSize = 11,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, enginePanel)
	local wearText2 = Theme.text({
		Position = UDim2.fromOffset(14, 226), Size = UDim2.fromOffset(252, 16), TextSize = 11,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, enginePanel)
	local brakeTag = Theme.text({
		Position = UDim2.fromOffset(14, 246), Size = UDim2.fromOffset(252, 28), TextSize = 10, TextWrapped = true,
		Font = Enum.Font.GothamBold, TextColor3 = Theme.amber, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, enginePanel)

	-- ===== Controls card (H to hide or show) =====
	local keys = Theme.panelFrame({
		Name = "Controls", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.fromOffset(212, 360), BackgroundTransparency = 0.08, Visible = false,
	}, gui)
	Theme.fitScale(keys, 900, 560)
	Theme.text({
		Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(184, 18), Text = "CONTROLS  (H to hide)",
		TextSize = 11, TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, keys)
	local lines = {
		{ "I", "Ignition on / off" }, { "T", "Fuel tap open / shut" }, { "R", "Fuel tap: reserve / main" }, { "C", "Choke (cold starts)" },
		{ "F", "Kickstart / stop engine" }, { "W  S", "Throttle / brake" }, { "A  D", "Steer" },
		{ "Shift", "Clutch (hold)" }, { "E  Q", "Gear up / down (with clutch)" },
		{ "G", "Automatic gears" }, { "X", "Wheelie (hold, with throttle)" }, { "B", "Kickstand" }, { "P", "Clean spark plug (engine off)" }, { "L", "Number plate off / on (stopped)" }, { "Space", "Get off" },
	}
	for index, entry in ipairs(lines) do
		local y = 30 + (index - 1) * 22
		local chip = Theme.panelFrame({ Position = UDim2.fromOffset(14, y), Size = UDim2.fromOffset(52, 18), BackgroundColor3 = Theme.raised }, keys)
		Theme.text({ Size = UDim2.fromScale(1, 1), TextSize = 10, Font = Enum.Font.GothamBold, Text = entry[1] }, chip)
		Theme.text({
			Position = UDim2.fromOffset(74, y), Size = UDim2.fromOffset(130, 18), TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left, Text = entry[2],
		}, keys)
	end

	-- Wheelie balance gauge: appears while the nose is up. Keep the marker in the green band; the amber band is
	-- falling back (ease the throttle or dab the rear brake) and the red band is past the point of no return.
	local GAUGE_HEIGHT, GAUGE_MAX = 150, 1.15
	local gauge = Theme.panelFrame({
		Name = "WheelieGauge", Visible = false, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 24, 0.5, 0),
		Size = UDim2.fromOffset(44, GAUGE_HEIGHT + 34), BackgroundTransparency = 0.15,
	}, gui)
	Theme.text({ Position = UDim2.fromOffset(0, 4), Size = UDim2.fromOffset(44, 14), TextSize = 10, Font = Enum.Font.GothamBold, Text = "WHEELIE" }, gauge)
	local track = Theme.make("Frame", {
		Position = UDim2.fromOffset(14, 24), Size = UDim2.fromOffset(16, GAUGE_HEIGHT), BackgroundColor3 = Theme.raised, BorderSizePixel = 0,
	}, gauge)
	for _, zone in ipairs({
		{ 0.30, 0.57, Theme.green }, { 0.57, 0.72, Theme.amber }, { 0.72, GAUGE_MAX, Theme.red },
	}) do
		Theme.make("Frame", {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1 - zone[1] / GAUGE_MAX),
			Size = UDim2.fromScale(1, (zone[2] - zone[1]) / GAUGE_MAX), BackgroundColor3 = zone[3], BackgroundTransparency = 0.45, BorderSizePixel = 0,
		}, track)
	end
	local marker = Theme.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 10, 0, 4),
		BackgroundColor3 = Color3.fromRGB(245, 245, 235), BorderSizePixel = 0, ZIndex = 3,
	}, track)

	-- Short messages from the vehicle: stalls, bump starts, air time bonuses.
	local notice = Theme.panelFrame({
		Name = "Notice", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(560, 40), BackgroundTransparency = 0.1,
	}, gui)
	local noticeText = Theme.text({
		Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true,
	}, notice)
	local lastNoticeId = 0
	local noticeUntil = 0

	-- A flashing banner while a Militsiya car is after you
	local pursuit = Theme.panelFrame({
		Name = "Pursuit", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(300, 30), BackgroundColor3 = Color3.fromRGB(40, 60, 120),
	}, gui)
	local pursuitText = Theme.text({
		Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold, TextSize = 14, Text = "MILITSIYA PURSUIT - OUTRUN THEM",
	}, pursuit)

	local vehicle: Model? = nil
	local shown = 0
	local keysWanted = true
	local self = {}

	local function showKeys()
		keys.Visible = vehicle ~= nil and keysWanted
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.H and vehicle then
			keysWanted = not keysWanted
			showKeys()
		end
	end)

	function self.setVehicle(model: Model?)
		vehicle = model
		shown = 0
		cluster.Visible = model ~= nil
		gauge.Visible = false
		pursuit.Visible = false
		showKeys()
		nameText.Text = if model then model.Name else ""
		-- Messages from before this ride are not replayed.
		lastNoticeId = if model then ((model:GetAttribute("NoticeId") or 0) :: number) else 0
		noticeUntil = 0
		notice.Visible = false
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
		local mph = Players.LocalPlayer:GetAttribute("UseMph") == true
		speedText.Text = tostring(if mph then math.floor(speed * 0.621371 + 0.5) else speed)
		unitText.Text = if mph then "mph" else "km/h"
		gearText.Text = if gear == 0 then "N" else tostring(gear)
		gearText.TextColor3 = if gear == 0 then Theme.green else Theme.cream
		modeLamp.Text = if automatic then "AUTO" else "MANUAL"
		modeLamp.BackgroundColor3 = if automatic then Theme.amber else Theme.raised
		local engaged = model:GetAttribute("ClutchEngaged") == true
		clutchLamp.Text = if gear == 0 then "NEUTRAL" elseif engaged then "CLUTCH OUT" else "CLUTCH IN"
		clutchLamp.BackgroundColor3 = if gear ~= 0 and not engaged then Theme.amber else Theme.raised

		-- Engine state, most urgent first.
		local health = (model:GetAttribute("EngineHealth") or 100) :: number
		local temperature = (model:GetAttribute("EngineTemp") or 20) :: number
		local flash = math.floor(os.clock() * 4) % 2 == 0
		if model:GetAttribute("Cranking") == true then
			engineLamp.Text = "STARTING..."
			engineLamp.BackgroundColor3 = Theme.amber
		elseif model:GetAttribute("Stalled") == true and not running then
			engineLamp.Text = "STALLED"
			engineLamp.BackgroundColor3 = if flash then Theme.red else Theme.amber
		elseif running and model:GetAttribute("Lugging") == true then
			engineLamp.Text = "LUGGING: slip the clutch"
			engineLamp.BackgroundColor3 = if flash then Theme.amber else Theme.raised
		elseif running then
			engineLamp.Text = "ENGINE ON"
			engineLamp.BackgroundColor3 = Theme.green
		else
			engineLamp.Text = if health <= 0 then "ENGINE WRECKED" else "ENGINE OFF"
			engineLamp.BackgroundColor3 = Theme.red
		end

		setHealth(
			health / 100,
			if health <= 25 then Theme.red elseif health <= 50 then Theme.amber else Theme.green,
			`{health}%`
		)
		setTemperature(
			(temperature - 20) / 200,
			if temperature > 145 then Theme.red elseif temperature > 120 then Theme.amber else Theme.green,
			if temperature > 145 then `HOT  {temperature}°C` else `{temperature}°C`
		)
		local fuelLeft = (model:GetAttribute("Fuel") or 0) :: number
		local fuelCapacity = math.max((model:GetAttribute("FuelCapacity") or 1) :: number, 1)
		setFuel(
			fuelLeft / fuelCapacity,
			if fuelLeft / fuelCapacity <= 0.12 then Theme.red elseif fuelLeft / fuelCapacity <= 0.25 then Theme.amber else Theme.green,
			string.format("%.1f / %d L", fuelLeft, fuelCapacity)
		)
		local plugFouling = (model:GetAttribute("PlugFouling") or 0) :: number
		local clutchWear = (model:GetAttribute("ClutchWear") or 0) :: number
		wearText.Text = `PLUG {if plugFouling >= 60 then "FOULED (P)" elseif plugFouling >= 30 then "dirty" else "ok"}   CLUTCH {100 - clutchWear}%`
		wearText.TextColor3 = if plugFouling >= 60 or clutchWear >= 85 then Theme.red elseif plugFouling >= 30 or clutchWear >= 60 then Theme.amber else Theme.muted
		local battery = (model:GetAttribute("Battery") or 0) :: number
		local chainSlack = (model:GetAttribute("ChainSlack") or 0) :: number
		local tyrePressure = (model:GetAttribute("TyrePressure") or 100) :: number
		local hasBattery = model:GetAttribute("HasBattery") == true
		local powerText = if hasBattery then "BATTERY " .. battery .. "%" else "MAGNETO"
		local tyreText = if tyrePressure < 100 then "FLAT " .. tyrePressure .. "%" else "ok"
		wearText2.Text = `{powerText}   CHAIN {100 - chainSlack}%   TYRE {tyreText}`
		wearText2.TextColor3 = if (hasBattery and battery < 12) or chainSlack >= 80 or tyrePressure < 50 then Theme.red elseif (hasBattery and battery < 30) or chainSlack >= 60 or tyrePressure < 100 then Theme.amber else Theme.muted
		local ignition = model:GetAttribute("Ignition") == true
		local fuelTap = model:GetAttribute("FuelTap") == true
		local choke = model:GetAttribute("Choke") == true
		switchLamps[1].Text = if ignition then "IGN ON" else "IGN OFF"
		switchLamps[1].BackgroundColor3 = if ignition then Theme.green else Theme.raised
		local reserveOn = model:GetAttribute("FuelReserve") == true
		switchLamps[2].Text = if not fuelTap then "FUEL SHUT" elseif reserveOn then "FUEL RES" else "FUEL OPEN"
		switchLamps[2].BackgroundColor3 = if not fuelTap then Theme.red elseif reserveOn then Theme.amber else Theme.green
		switchLamps[3].Text = if choke then "CHOKE OUT" else "CHOKE IN"
		switchLamps[3].BackgroundColor3 = if choke then Theme.amber else Theme.raised
		if model:GetAttribute("EngineBraking") == true then
			brakeTag.Text = "ENGINE BRAKING: wears the engine"
		elseif not running and health > 0 then
			brakeTag.Text = "START: I ignition, T fuel, C choke (cold only), neutral or clutch in, then F to kickstart. P cleans the plug."
		else
			brakeTag.Text = ""
		end

		local noticeId = (model:GetAttribute("NoticeId") or 0) :: number
		if noticeId ~= lastNoticeId then
			lastNoticeId = noticeId
			noticeText.Text = tostring(model:GetAttribute("Notice") or "")
			noticeUntil = os.clock() + 4
		end
		notice.Visible = os.clock() < noticeUntil

		local chased = model:GetAttribute("Pursuit") == true
		pursuit.Visible = chased
		if chased then
			local phase = math.floor(os.clock() * 4) % 2 == 0
			pursuit.BackgroundColor3 = if phase then Color3.fromRGB(40, 60, 130) else Color3.fromRGB(150, 40, 36)
			pursuitText.Text = if model:GetAttribute("PlateOn") == false then "MILITSIYA PURSUIT - NO PLATE, OUTRUN THEM" else "MILITSIYA PURSUIT - OUTRUN THEM"
		end

		local wheelieAngle = (model:GetAttribute("WheelieAngle") or 0) :: number
		gauge.Visible = wheelieAngle > 0.03
		if gauge.Visible then
			marker.Position = UDim2.fromScale(0.5, 1 - math.clamp(wheelieAngle / GAUGE_MAX, 0, 1))
		end

		local redline = (model:GetAttribute("Redline") or 6200) :: number
		local lit = math.floor(rpm / redline * SEGMENTS + 0.5)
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
