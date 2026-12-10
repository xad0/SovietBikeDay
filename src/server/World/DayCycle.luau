--!strict
-- A slow day and night: a full day takes DAY_MINUTES of real time. Light, ambient colour and fog follow the sun,
-- with a cold blue night and a short warm dusk and dawn. Starts at the overcast morning the game always opened with.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DayCycle = {}

local DAY_MINUTES = 24
local START_HOUR = 10.5

local started = false

local function lerpColor(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

local function apply(clock: number, base: { [string]: any })
	-- 0 at night, 1 at midday
	local sun = math.sin((clock - 6) / 12 * math.pi)
	local daylight = math.clamp(sun * 1.5 + 0.1, 0, 1)
	-- A warm band for about an hour either side of sunrise and sunset
	local horizon = math.clamp(1 - math.abs(sun) * 3.2, 0, 1)

	Lighting.ClockTime = clock
	Lighting.Brightness = 0.12 + (base.Brightness - 0.12) * daylight
	Lighting.Ambient = lerpColor(Color3.fromRGB(22, 28, 44), base.Ambient, daylight):Lerp(Color3.fromRGB(150, 110, 86), horizon * 0.25)
	Lighting.OutdoorAmbient = lerpColor(Color3.fromRGB(34, 42, 64), base.OutdoorAmbient, daylight):Lerp(Color3.fromRGB(170, 124, 92), horizon * 0.25)
	Lighting.ColorShift_Top = lerpColor(Color3.fromRGB(70, 84, 130), base.ColorShift_Top, daylight):Lerp(Color3.fromRGB(230, 160, 110), horizon * 0.3)
	Lighting.FogColor = lerpColor(Color3.fromRGB(22, 26, 36), base.FogColor, daylight):Lerp(Color3.fromRGB(176, 136, 112), horizon * 0.3)
	Lighting.FogEnd = base.FogEnd * (0.55 + 0.45 * daylight)
	Workspace:SetAttribute("Night", daylight < 0.25)
end

function DayCycle.start()
	if started then
		return
	end
	started = true
	-- Whatever look WorldBootstrap set is the daytime look the cycle fades from.
	local base = {
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		FogColor = Lighting.FogColor,
		FogEnd = Lighting.FogEnd,
	}
	local clock = START_HOUR
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		clock = (clock + dt * 24 / (DAY_MINUTES * 60)) % 24
		elapsed += dt
		if elapsed >= 0.25 then
			elapsed = 0
			apply(clock, base)
		end
	end)
end

return table.freeze(DayCycle)
