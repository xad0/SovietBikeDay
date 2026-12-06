--!strict
-- Riding dashboard: speedometer dial, rev bar, gear box and engine lamps.

local Theme = require(script.Parent.Theme)

local Hud = {}

local DIAL_MAX = 140
local SWEEP = 240 -- degrees from zero to full scale
local SEGMENTS = 20

function Hud.create()
		local gui = Theme.screen("RideHud", 2)
	local panel = Theme.panelFrame({
		Name = "Dashboard", Visible = false, Size = UDim2.fromOffset(380, 190),
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18),
		BackgroundTransparency = 0.08,
	}, gui)
	Theme.fitScale(panel, 900, 560)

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

	local tempText = Theme.text({
		Position = UDim2.fromOffset(190, 100), Size = UDim2.fromOffset(178, 12), TextSize = 10,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Right,
	}, panel)
	local keys = { { "F", "engine" }, { "W S", "drive" }, { "A D", "steer" }, { "G", "auto" }, { "Q E", "gear" }, { "SPACE", "off" } }
	for index, entry in ipairs(keys) do
		local x, y = 190 + ((index - 1) % 3) * 61, 138 + (if index > 3 then 22 else 0)
		local chip = Theme.panelFrame({ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(57, 19), BackgroundColor3 = Theme.raised }, panel)
		Theme.text({ Size = UDim2.fromScale(1, 1), TextSize = 9, Text = entry[1] .. " " .. entry[2] }, chip)
	end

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

	local vehicle: Model? = nil
	local shown = 0
	local self = {}

	function self.setVehicle(model: Model?)
		vehicle = model
		shown = 0
		panel.Visible = model ~= nil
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
		speedText.Text = tostring(speed)
		gearText.Text = if gear == 0 then "N" else tostring(gear)
		gearText.TextColor3 = if gear == 0 then Theme.green else Theme.cream
		local stalled = model:GetAttribute("Stalled") == true
		if stalled then
			engineLamp.Text = "STALLED"
			engineLamp.BackgroundColor3 = if math.floor(os.clock() * 4) % 2 == 0 then Theme.red else Theme.amber
		else
			engineLamp.Text = if running then "ENGINE ON" else "ENGINE OFF"
			engineLamp.BackgroundColor3 = if running then Theme.green else Theme.red
		end
		local noticeId = (model:GetAttribute("NoticeId") or 0) :: number
		if noticeId ~= lastNoticeId then
			lastNoticeId = noticeId
			noticeText.Text = tostring(model:GetAttribute("Notice") or "")
			noticeUntil = os.clock() + 4
		end
		notice.Visible = os.clock() < noticeUntil
		gearLamp.Text = if automatic then "AUTO GEARS" else "MANUAL"
		gearLamp.BackgroundColor3 = if automatic then Theme.amber else Theme.raised
		local redline = (model:GetAttribute("Redline") or 6200) :: number
		local temperature = (model:GetAttribute("EngineTemp") or 20) :: number
		local engineBraking = model:GetAttribute("EngineBraking") == true
		local heat = if temperature > 145 then `HOT {temperature}°C` else `Heat {temperature}°C`
		local health = (model:GetAttribute("EngineHealth") or 100) :: number
		local wear = `Eng {health}%`
		local line = if engineBraking then `BRAKE · {wear} · {heat}` else `{wear} · {heat}`
		tempText.Text = line
		tempText.TextColor3 = if temperature > 145 or health <= 25 then Theme.red
			elseif engineBraking or health <= 50 then Theme.amber
			else Theme.muted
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
