--!strict
-- The physical controls on a bike: ignition key, fuel tap, choke lever and kickstarter. Each one is a real
-- part that moves when it is used, and can be clicked from beside the bike. Clicks come back through
-- onFlip(player, action) so the runtime keeps one set of rules for keys and clicks.

local TweenService = game:GetService("TweenService")

local VehicleDetails = require(script.Parent.VehicleDetails)

local Switches = {}

local rgb = Color3.fromRGB
local chrome = rgb(200, 203, 200)
local black = rgb(30, 30, 29)
local rubber = rgb(24, 23, 22)
local red = rgb(170, 40, 34)
local metal = Enum.Material.Metal
local TWEEN = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- A small invisible hub the lever parts hang off, joined with a Weld so its C0 can be animated.
local function hinge(kit: VehicleDetails.Kit, parent: BasePart, name: string, position: Vector3): (Weld, BasePart)
	local hub = kit.part(parent, name, Vector3.new(0.03, 0.03, 0.03), CFrame.new(position), black, metal)
	hub.Transparency = 1
	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("WeldConstraint") and child.Part1 == hub then
			child:Destroy()
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = parent
	weld.Part1 = hub
	weld.C0 = parent.CFrame:ToObjectSpace(hub.CFrame)
	weld.Parent = parent
	return weld, hub
end

local function attachTo(kit: VehicleDetails.Kit, hub: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
	local part = kit.part(hub, name, size, offset, color, material, shape)
	return part
end

local function clickable(part: BasePart, action: string, name: string)
	part:SetAttribute("Switch", action)
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = 14
	detector.Parent = part
	part.Name = name
end

function Switches.attach(kit: VehicleDetails.Kit, model: Model, onFlip: (player: Player, action: string) -> ())
	local steering = kit.steering
	local root = kit.root
	-- The plain static versions from VehicleDetails give way to the working ones below.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant.Name == "FuelTap" or descendant.Name == "IgnitionKey" then
			descendant:Destroy()
		end
	end

	-- Ignition: a key in the headstock that turns a quarter turn.
	local keyWeld, keyHub = hinge(kit, steering, "KeyHub", Vector3.new(-0.14, 0.51, 0.1))
	local key = attachTo(kit, keyHub, "IgnitionKey", Vector3.new(0.04, 0.09, 0.03), CFrame.new(0, 0.045, 0), chrome, metal)
	local keyHead = attachTo(kit, keyHub, "IgnitionKeyHead", Vector3.new(0.07, 0.05, 0.03), CFrame.new(0, 0.1, 0), red, Enum.Material.SmoothPlastic)
	clickable(key, "ignition", "IgnitionSwitch")
	clickable(keyHead, "ignition", "IgnitionSwitch")
	local keyBase = keyWeld.C0

	-- Fuel tap: a lever across the tap body, along the fuel line when open.
	local tapWeld, tapHub = hinge(kit, root, "TapHub", Vector3.new(-0.18, 1.26, -0.25))
	local tapLever = attachTo(kit, tapHub, "FuelTapLever", Vector3.new(0.22, 0.04, 0.04), CFrame.new(-0.11, 0, 0), chrome, metal)
	attachTo(kit, tapHub, "FuelTapKnob", Vector3.new(0.07, 0.07, 0.07), CFrame.new(-0.22, 0, 0), red, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	clickable(tapLever, "fuel", "FuelTapSwitch")
	local tapBase = tapWeld.C0

	-- Choke: a knob on the carburettor that slides out of its housing.
	local chokeWeld, chokeHub = hinge(kit, root, "ChokeHub", Vector3.new(0.14, 0.84, -0.34))
	local chokeStem = attachTo(kit, chokeHub, "ChokeStem", Vector3.new(0.2, 0.025, 0.025), CFrame.new(0.1, 0, 0), chrome, metal, Enum.PartType.Cylinder)
	local chokeKnob = attachTo(kit, chokeHub, "ChokeKnob", Vector3.new(0.07, 0.09, 0.09), CFrame.new(0.22, 0, 0), red, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	clickable(chokeKnob, "choke", "ChokeSwitch")
	clickable(chokeStem, "choke", "ChokeSwitch")
	local chokeBase = chokeWeld.C0

	-- Kickstarter: the existing lever is replaced with one that swings down on the crankcase shaft.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant.Name == "KickStartArm" or descendant.Name == "KickStartPedal" then
			descendant:Destroy()
		end
	end
	local kickWeld, kickHub = hinge(kit, root, "KickHub", Vector3.new(-0.46, 0.52, -0.3))
	local kickArm = attachTo(kit, kickHub, "KickStartArm", Vector3.new(0.04, 0.5, 0.04), CFrame.new(-0.05, 0.25, -0.08) * CFrame.Angles(math.rad(-10), 0, math.rad(12)), chrome, metal)
	local kickPedal = attachTo(kit, kickHub, "KickStartPedal", Vector3.new(0.2, 0.06, 0.06), CFrame.new(-0.12, 0.52, -0.1), rubber, Enum.Material.Rubber)
	clickable(kickArm, "kick", "KickStarter")
	clickable(kickPedal, "kick", "KickStarter")
	local kickBase = kickWeld.C0

	local function tween(weld: Weld, goal: CFrame)
		TweenService:Create(weld, TWEEN, { C0 = goal }):Play()
	end

	local syncs: { [string]: () -> () } = {
		Ignition = function()
			tween(keyWeld, keyBase * CFrame.Angles(0, if model:GetAttribute("Ignition") == true then math.rad(-90) else 0, 0))
		end,
		FuelTap = function()
			local angle = if model:GetAttribute("FuelTap") ~= true then math.rad(90) elseif model:GetAttribute("FuelReserve") == true then math.rad(-40) else 0
			tween(tapWeld, tapBase * CFrame.Angles(0, angle, 0))
		end,
		FuelReserve = function()
			local angle = if model:GetAttribute("FuelTap") ~= true then math.rad(90) elseif model:GetAttribute("FuelReserve") == true then math.rad(-40) else 0
			tween(tapWeld, tapBase * CFrame.Angles(0, angle, 0))
		end,
		Choke = function()
			tween(chokeWeld, chokeBase * CFrame.new(if model:GetAttribute("Choke") == true then 0.1 else 0, 0, 0))
		end,
	}
	for attribute, sync in pairs(syncs) do
		model:GetAttributeChangedSignal(attribute):Connect(sync)
		sync()
	end

	-- The kick lever swings down and springs back each time the runtime sets KickCount.
	model:GetAttributeChangedSignal("KickCount"):Connect(function()
		TweenService:Create(kickWeld, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { C0 = kickBase * CFrame.Angles(math.rad(-65), 0, 0) }):Play()
		task.delay(0.22, function()
			if kickWeld.Parent then
				TweenService:Create(kickWeld, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { C0 = kickBase }):Play()
			end
		end)
	end)

	for _, descendant in ipairs(model:GetDescendants()) do
		local detector = descendant:FindFirstChildOfClass("ClickDetector")
		local action = descendant:GetAttribute("Switch")
		if detector and type(action) == "string" then
			detector.MouseClick:Connect(function(player)
				onFlip(player, action)
			end)
		end
	end
end

return table.freeze(Switches)
