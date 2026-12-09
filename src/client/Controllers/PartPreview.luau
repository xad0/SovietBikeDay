--!strict
-- A small spinning picture of a part, drawn from the same shapes that go onto the bike.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local PartModels = require(Progression:WaitForChild("PartModels"))
local Upgrades = require(Progression:WaitForChild("Upgrades"))

local PartPreview = {}

export type Preview = { frame: ViewportFrame, set: (upgradeId: string, level: number, vehicleId: string?) -> () }

function PartPreview.new(parent: Instance, size: UDim2, position: UDim2): Preview
	local frame = Instance.new("ViewportFrame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = Color3.fromRGB(34, 34, 33)
	frame.BorderSizePixel = 0
	frame.Ambient = Color3.fromRGB(150, 150, 150)
	frame.LightColor = Color3.fromRGB(255, 244, 220)
	frame.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	frame.CurrentCamera = camera
	camera.Parent = frame

	local model: Model? = nil
	local shown = ""
	local radius = 1
	local centre = Vector3.zero
	local angle = 0

	local function aim()
		local look = CFrame.Angles(0, angle, 0)
		camera.CFrame = CFrame.lookAt(centre + look:VectorToWorldSpace(Vector3.new(0.7, 0.45, 1)).Unit * radius * 2.6, centre)
	end

	local connection = RunService.RenderStepped:Connect(function(dt)
		local gui = if model then frame:FindFirstAncestorWhichIsA("ScreenGui") else nil
		local shownOnScreen = gui ~= nil and gui.Enabled and frame.AbsoluteSize.X > 0
		local parent = frame.Parent
		while shownOnScreen and parent and parent:IsA("GuiObject") do
			shownOnScreen = (parent :: GuiObject).Visible
			parent = parent.Parent
		end
		if model and shownOnScreen then
			angle += dt * 0.9
			aim()
		end
	end)
	frame.Destroying:Connect(function()
		connection:Disconnect()
	end)

	local function set(upgradeId: string, level: number, vehicleId: string?)
		local key = `{upgradeId}:{level}:{vehicleId or ""}`
		if key == shown then
			return
		end
		shown = key
		if model then
			model:Destroy()
			model = nil
		end
		local cc = if upgradeId == "engine" then Upgrades.cylinderCc(vehicleId, level) else nil
		local shapes = PartModels.shapes(upgradeId, level, if cc then tostring(cc) else nil)
		if #shapes == 0 then
			return
		end
		local built = Instance.new("Model")
		local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, shape in ipairs(shapes) do
			local part = Instance.new("Part")
			part.Name = shape.name
			part.Anchored = true
			part.Size = shape.size
			part.CFrame = shape.cf
			part.Color = shape.color
			part.Material = shape.material
			if shape.shape then
				part.Shape = shape.shape
			end
			part.Parent = built
			local position = shape.cf.Position
			low = low:Min(position - shape.size / 2)
			high = high:Max(position + shape.size / 2)
		end
		built.Parent = world
		model = built
		centre = (low + high) / 2
		radius = math.max(0.35, (high - low).Magnitude / 2 + 0.15)
		aim()
	end

	return { frame = frame, set = set }
end

return PartPreview
