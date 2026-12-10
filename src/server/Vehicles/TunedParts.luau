--!strict
-- Puts the fitted upgrade parts on the bike, so a 110 cc cylinder or a bigger disc can actually be seen.
-- Follows the "Tuning" attribute: fitting a part at the workbench changes it and the models update.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Upgrades = require(ReplicatedStorage.Shared.Progression.Upgrades)
local PartModels = require(ReplicatedStorage.Shared.Progression.PartModels)
local VehicleDetails = require(script.Parent.VehicleDetails)

local TunedParts = {}

local function addLettering(part: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 200
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(30, 30, 29)
	label.TextScaled = true
	label.Font = Enum.Font.Oswald
	label.Parent = gui
	gui.Parent = part
end

function TunedParts.attach(kit: VehicleDetails.Kit, model: Model)
	local folder = Instance.new("Folder")
	folder.Name = "TunedParts"
	folder.Parent = model

	local function apply()
		folder:ClearAllChildren()
		local encoded = model:GetAttribute("Tuning")
		local tuning: { [string]: number } = if type(encoded) == "string" then (select(2, pcall(HttpService.JSONDecode, HttpService, encoded)) or {}) else {}
		for _, upgrade in ipairs(Upgrades.list) do
			local level = tuning[upgrade.id] or 0
			local cc = if upgrade.id == "engine" then Upgrades.cylinderCc(model:GetAttribute("VehicleId") :: string?, level) else nil
			for _, shape in ipairs(PartModels.shapes(upgrade.id, level, if cc then tostring(cc) else nil)) do
				local mounts: { BasePart } = {}
				if shape.mount == "root" then
					mounts = { kit.root }
				elseif shape.mount == "fork" then
					mounts = { kit.forkLower }
				elseif shape.mount == "swing" then
					mounts = { kit.swingarm }
				else
					for _, child in ipairs(model:GetChildren()) do
						if child:IsA("BasePart") and child.Name == "Wheel" then
							table.insert(mounts, child)
						end
					end
				end
				for _, mount in ipairs(mounts) do
					local part = kit.part(mount, shape.name, shape.size, shape.cf, shape.color, shape.material, shape.shape)
					part.Parent = folder
					for _, child in ipairs(mount:GetChildren()) do
						if child:IsA("WeldConstraint") and child.Part1 == part then
							child.Parent = folder
						end
					end
					if shape.text then
						addLettering(part, shape.text)
					end
				end
			end
		end
	end

	model:GetAttributeChangedSignal("Tuning"):Connect(apply)
	apply()
end

return TunedParts
