--!strict
-- Rain: streaks that fall around the camera while the server says it is raining, fading in and out with Wetness.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WeatherFX = {}

function WeatherFX.start()
	local emitterPart = Instance.new("Part")
	emitterPart.Name = "RainEmitter"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(90, 1, 90)
	emitterPart.Parent = Workspace

	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.Enabled = false
	rain.Rate = 0
	rain.Lifetime = NumberRange.new(0.7, 0.9)
	rain.Speed = NumberRange.new(130, 150)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.SpreadAngle = Vector2.new(4, 4)
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Size = NumberSequence.new(0.18)
	rain.Squash = NumberSequence.new(-5)
	rain.Transparency = NumberSequence.new(0.55)
	rain.Color = ColorSequence.new(Color3.fromRGB(190, 200, 210))
	rain.LightEmission = 0.1
	rain.Acceleration = Vector3.new(-6, 0, 2)
	rain.Parent = emitterPart

	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		local wetness = (Workspace:GetAttribute("Wetness") :: number?) or 0
		if not camera then
			return
		end
		if wetness <= 0.05 then
			if rain.Enabled then
				rain.Enabled = false
			end
			return
		end
		emitterPart.Position = camera.CFrame.Position + Vector3.new(0, 45, 0)
		if not rain.Enabled then
			rain.Enabled = true
		end
		rain.Rate = 520 * wetness
	end)
end

return table.freeze(WeatherFX)
