--!strict
-- Shared look of the interface: dark enamel panels, cream lettering and red accents.

local Theme = {}

Theme.panel = Color3.fromRGB(28, 31, 27)
Theme.raised = Color3.fromRGB(48, 53, 45)
Theme.cream = Color3.fromRGB(236, 226, 196)
Theme.muted = Color3.fromRGB(156, 154, 136)
Theme.red = Color3.fromRGB(178, 52, 40)
Theme.amber = Color3.fromRGB(224, 164, 58)
Theme.green = Color3.fromRGB(112, 160, 88)

function Theme.make(class: string, properties: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class)
	for key, value in pairs(properties) do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

function Theme.round(target: Instance, radius: number)
	Theme.make("UICorner", { CornerRadius = UDim.new(0, radius) }, target)
end

function Theme.outline(target: Instance, color: Color3, thickness: number)
	Theme.make("UIStroke", {
		Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, target)
end

function Theme.panelFrame(properties: { [string]: any }, parent: Instance): Frame
	properties.BackgroundColor3 = properties.BackgroundColor3 or Theme.panel
	properties.BorderSizePixel = 0
	local frame = Theme.make("Frame", properties, parent)
	Theme.round(frame, 10)
	Theme.outline(frame, Theme.raised, 2)
	return frame
end

function Theme.text(properties: { [string]: any }, parent: Instance): TextLabel
	properties.BackgroundTransparency = 1
	properties.Font = properties.Font or Enum.Font.GothamMedium
	properties.TextColor3 = properties.TextColor3 or Theme.cream
	properties.TextSize = properties.TextSize or 14
	return Theme.make("TextLabel", properties, parent)
end

function Theme.button(properties: { [string]: any }, parent: Instance): TextButton
	properties.BackgroundColor3 = properties.BackgroundColor3 or Theme.raised
	properties.BorderSizePixel = 0
	properties.Font = properties.Font or Enum.Font.GothamBold
	properties.TextColor3 = properties.TextColor3 or Theme.cream
	properties.TextSize = properties.TextSize or 14
	local button = Theme.make("TextButton", properties, parent)
	Theme.round(button, 8)
	return button
end

-- A ScreenGui that shrinks on small screens so nothing runs off the edge.
function Theme.screen(name: string, order: number): ScreenGui
	local player = game:GetService("Players").LocalPlayer
	return Theme.make("ScreenGui", {
		Name = name, ResetOnSpawn = false, DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
end

function Theme.fitScale(target: GuiObject, designWidth: number, designHeight: number)
	local scale = Theme.make("UIScale", {}, target) :: UIScale
	local function update()
		local camera = workspace.CurrentCamera
		if camera then
			local view = camera.ViewportSize
			scale.Scale = math.clamp(math.min(view.X / designWidth, view.Y / designHeight), 0.45, 1.25)
		end
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
	update()
end

return table.freeze(Theme)
