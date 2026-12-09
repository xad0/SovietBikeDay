--!strict
-- What each fitted part looks like. The same shapes go on the bike (server) and into the shop preview (client).
-- Positions are in unscaled vehicle space of the mount: "root" is the frame, "fork" the lower fork,
-- "swing" the swingarm and "wheel" each wheel. The bike faces +Z and the rider's right is -X.

export type Shape = {
	mount: "root" | "fork" | "swing" | "wheel",
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	text: string?, -- lettering printed on the +Z face
}

local rgb = Color3.fromRGB
local metal = Enum.Material.Metal
local smooth = Enum.Material.SmoothPlastic
local rubber = Enum.Material.Rubber

local PartModels = {}

-- Finish gets better with the size: raw alloy, black anodised, polished.
local alloy = { rgb(150, 155, 158), rgb(52, 56, 62), rgb(214, 216, 212) }
local pipe = { rgb(168, 170, 166), rgb(205, 207, 203), rgb(120, 118, 128) }

local BASE, TIP = Vector3.new(0, 0.74, 0.22), Vector3.new(0, 1.08, 0.4)
local AXIS = (TIP - BASE).Unit
local TILT = CFrame.Angles(math.atan2(AXIS.Z, AXIS.Y), 0, 0)
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0) -- a cylinder lying along the bike
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up

local builders: { [string]: (level: number, label: string?) -> { Shape } } = {}

builders.engine = function(level, label)
	local width = 0.3 + 0.07 * level
	local top = TIP + AXIS * 0.05
	return {
		{ mount = "root", name = "CylinderHead", size = Vector3.new(0.2 + 0.03 * level, width, width),
			cf = CFrame.new(top) * TILT * UPRIGHT, color = alloy[level], material = metal, shape = Enum.PartType.Cylinder },
		{ mount = "root", name = "CylinderPlate", size = Vector3.new(0.17, 0.09, 0.012),
			cf = CFrame.new(top.X, top.Y - 0.02, top.Z + width / 2 + 0.006), color = rgb(230, 224, 200), material = smooth, text = label or tostring(({ 70, 90, 110 })[level]) },
		{ mount = "root", name = "PlugCap", size = Vector3.new(0.06, 0.09, 0.09),
			cf = CFrame.new(top + AXIS * 0.12), color = rgb(30, 30, 29), material = smooth, shape = Enum.PartType.Cylinder },
	}
end

builders.cooling = function(level)
	local shapes: { Shape } = {}
	for fin = 1, 2 + level * 2 do
		local width = 0.72 + 0.05 * level
		shapes[#shapes + 1] = { mount = "root", name = "ExtraFin", size = Vector3.new(width, 0.018, 0.56 + 0.04 * level),
			cf = CFrame.new(BASE:Lerp(TIP, (fin - 0.5) / (2 + level * 2))) * TILT, color = alloy[level], material = metal }
	end
	if level >= 3 then
		shapes[#shapes + 1] = { mount = "root", name = "OilCooler", size = Vector3.new(0.34, 0.3, 0.05),
			cf = CFrame.new(0, 0.46, 0.7), color = rgb(40, 42, 44), material = metal }
		for row = 0, 3 do
			shapes[#shapes + 1] = { mount = "root", name = "OilCoolerFin", size = Vector3.new(0.36, 0.014, 0.07),
				cf = CFrame.new(0, 0.36 + row * 0.07, 0.7), color = alloy[1], material = metal }
		end
	end
	return shapes
end

builders.carb = function(level)
	local width = 0.1 + 0.035 * level
	local shapes: { Shape } = {
		{ mount = "root", name = "CarbBody", size = Vector3.new(0.2, width, width), cf = CFrame.new(0, 0.8, -0.4) * ALONG_Z,
			color = rgb(176, 138, 58), material = metal, shape = Enum.PartType.Cylinder },
		{ mount = "root", name = "CarbBowl", size = Vector3.new(0.06 + 0.02 * level, 0.12, 0.12), cf = CFrame.new(0, 0.7 - 0.02 * level, -0.4) * UPRIGHT,
			color = rgb(176, 138, 58), material = metal, shape = Enum.PartType.Cylinder },
	}
	if level >= 2 then
		shapes[#shapes + 1] = { mount = "root", name = "VelocityStack", size = Vector3.new(0.12, width + 0.06, width + 0.06),
			cf = CFrame.new(0, 0.8, -0.52) * ALONG_Z, color = alloy[3], material = metal, shape = Enum.PartType.Cylinder }
	end
	return shapes
end

builders.exhaust = function(level)
	local radius = 0.045 + 0.02 * level
	local shapes: { Shape } = {
		{ mount = "root", name = "ExhaustPipe", size = Vector3.new(2.0, radius * 2, radius * 2), cf = CFrame.new(0.56, 0.4, -0.85) * ALONG_Z,
			color = pipe[math.min(level, 3)], material = metal, shape = Enum.PartType.Cylinder },
	}
	if level >= 2 then
		shapes[#shapes + 1] = { mount = "root", name = "Chamber", size = Vector3.new(0.7, 0.24, 0.24), cf = CFrame.new(0.56, 0.4, -0.5) * ALONG_Z,
			color = pipe[2], material = metal, shape = Enum.PartType.Cylinder }
	end
	shapes[#shapes + 1] = { mount = "root", name = "ExhaustTip", size = Vector3.new(0.3 + 0.12 * (level - 1), 0.1 + 0.08 * level, 0.1 + 0.08 * level),
		cf = CFrame.new(0.56, 0.4, -1.95) * ALONG_Z, color = if level == 3 then rgb(60, 56, 70) else rgb(40, 40, 38), material = metal, shape = Enum.PartType.Cylinder }
	return shapes
end

builders.gearing = function(level)
	local size = 0.4 + 0.07 * level
	local shapes: { Shape } = {
		{ mount = "swing", name = "Sprocket", size = Vector3.new(0.03, size, size), cf = CFrame.new(0.3, -0.645, -1.25),
			color = alloy[2], material = metal, shape = Enum.PartType.Cylinder },
		{ mount = "swing", name = "SprocketHub", size = Vector3.new(0.05, 0.14, 0.14), cf = CFrame.new(0.3, -0.645, -1.25),
			color = alloy[3], material = metal, shape = Enum.PartType.Cylinder },
	}
	for tooth = 0, 5 + level * 2 do
		local angle = tooth * math.pi * 2 / (6 + level * 2)
		shapes[#shapes + 1] = { mount = "swing", name = "SprocketTooth", size = Vector3.new(0.03, 0.04, 0.06),
			cf = CFrame.new(0.3, -0.645, -1.25) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, size / 2, 0), color = alloy[2], material = metal }
	end
	return shapes
end

builders.brakes = function(level)
	local size = 0.4 + 0.07 * level
	local shapes: { Shape } = {
		{ mount = "fork", name = "BrakeDisc", size = Vector3.new(0.02, size, size), cf = CFrame.new(-0.2, -0.975, 0.3),
			color = rgb(150, 152, 150), material = metal, shape = Enum.PartType.Cylinder },
		{ mount = "fork", name = "Caliper", size = Vector3.new(0.09, 0.12, 0.2), cf = CFrame.new(-0.2, -0.975 + size / 2 - 0.05, 0.3 + 0.03),
			color = if level == 3 then rgb(170, 40, 34) else rgb(40, 40, 38), material = metal },
	}
	if level >= 3 then
		for hole = 0, 9 do
			local angle = hole * math.pi / 5
			shapes[#shapes + 1] = { mount = "fork", name = "DiscDrilling", size = Vector3.new(0.024, 0.04, 0.04),
				cf = CFrame.new(-0.2, -0.975, 0.3) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, size * 0.32, 0), color = rgb(20, 20, 20), material = smooth,
				shape = Enum.PartType.Cylinder }
		end
	end
	return shapes
end

builders.suspension = function(level)
	local colours = { rgb(180, 150, 40), rgb(170, 44, 36), rgb(40, 110, 160) }
	local shapes: { Shape } = {}
	for _, side in ipairs({ -1, 1 }) do
		local x = side * 0.4
		shapes[#shapes + 1] = { mount = "root", name = "ShockBody", size = Vector3.new(0.8 + 0.1 * level, 0.05, 0.05),
			cf = CFrame.new(x, 0.6 + 0.05 * level, -1.45) * UPRIGHT, color = rgb(30, 30, 29), material = metal, shape = Enum.PartType.Cylinder }
		for coil = 1, 5 + level do
			shapes[#shapes + 1] = { mount = "root", name = "SpringCoil", size = Vector3.new(0.025, 0.13, 0.13),
				cf = CFrame.new(x, 0.3 + coil * (0.7 + 0.1 * level) / (6 + level), -1.45) * UPRIGHT, color = colours[level], material = metal, shape = Enum.PartType.Cylinder }
		end
	end
	return shapes
end

builders.tyres = function(level)
	local shapes: { Shape } = {}
	for index = 0, 23 do
		local angle = index * math.pi * 2 / 24 + math.pi / 24
		shapes[#shapes + 1] = { mount = "wheel", name = "TyreKnob", size = Vector3.new(0.19, 0.06 + 0.035 * level, 0.1 + 0.02 * level),
			cf = CFrame.Angles(angle, 0, 0) * CFrame.new(if index % 2 == 0 then -0.03 else 0.03, 0.8 + 0.02 * level, 0),
			color = rgb(18, 18, 17), material = rubber }
	end
	return shapes
end

-- Shapes for a part at a level (1 to 3). Level 0 is the stock bike and adds nothing.
-- label is the text stamped on the part (the cylinder kit shows its size in cc).
function PartModels.shapes(upgradeId: string, level: number, label: string?): { Shape }
	local build = builders[upgradeId]
	if not build or level < 1 then
		return {}
	end
	return build(math.min(level, 3), label)
end

return table.freeze(PartModels)
