--!nonstrict
-- The Militsiya: patrol cars parked beside the roads, each with an officer. If one sees you doing a wheelie
-- within sight of it, its beacons start flashing. The first time you get a warning; after that, fines that grow
-- with every offence. Strikes are forgotten after a few quiet minutes. Cars are scenery; the watching is one
-- server loop (every half second), so it costs almost nothing.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Militsiya = {}

local rgb = Color3.fromRGB
local SIGHT_STUDS = 170 -- how far an officer can see a wheelie
local WATCH_SECONDS = 1.2 -- a wheelie must last this long before it is noticed
local COOLDOWN_SECONDS = 25 -- no second ticket straight away
local FORGIVE_SECONDS = 300 -- quiet time that clears your record
local FLASH_SECONDS = 9
local FINE_FIRST, FINE_STEP, FINE_MAX = 15, 10, 70

local patrols = {} -- { model, blue, red, position, flashUntil, lights }

local function part(parent, name, size, cf, color, material, collide, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.CanCollide = collide ~= false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- A UAZ-style canary-yellow patrol car with a blue stripe and a beacon. `cf` is on the ground, car along X.
function Militsiya.patrol(folder, cf)
	local car = Instance.new("Model")
	car.Name = "MilitsiyaPatrol"
	local yellow, blue, glass, black = rgb(222, 184, 62), rgb(44, 82, 160), rgb(70, 90, 100), rgb(30, 30, 30)
	part(car, "Body", Vector3.new(14, 3.4, 6.4), cf * CFrame.new(0, 3.1, 0), yellow)
	part(car, "Cabin", Vector3.new(8, 2.6, 6), cf * CFrame.new(-0.6, 5.9, 0), yellow)
	part(car, "Bonnet", Vector3.new(3.4, 0.5, 6.2), cf * CFrame.new(5.4, 4.95, 0), yellow)
	part(car, "Stripe", Vector3.new(14.1, 0.9, 6.5), cf * CFrame.new(0, 3.1, 0), blue, Enum.Material.Metal, false)
	part(car, "Roof", Vector3.new(8.2, 0.3, 6.2), cf * CFrame.new(-0.6, 7.3, 0), rgb(200, 164, 52))
	for _, z in ipairs({ -3.05, 3.05 }) do
		part(car, "Window", Vector3.new(6.4, 1.7, 0.15), cf * CFrame.new(-0.6, 6, z), glass, Enum.Material.Glass, false)
	end
	part(car, "Windscreen", Vector3.new(0.15, 1.9, 5.6), cf * CFrame.new(3.4, 6, 0), glass, Enum.Material.Glass, false)
	part(car, "RearWindow", Vector3.new(0.15, 1.7, 5.6), cf * CFrame.new(-4.6, 6, 0), glass, Enum.Material.Glass, false)
	part(car, "Bumper", Vector3.new(0.6, 0.7, 6.6), cf * CFrame.new(7, 2.1, 0), rgb(150, 150, 146))
	part(car, "RearBumper", Vector3.new(0.6, 0.7, 6.6), cf * CFrame.new(-7, 2.1, 0), rgb(150, 150, 146))
	part(car, "Grille", Vector3.new(0.2, 1.2, 3.6), cf * CFrame.new(7.05, 3.3, 0), black, Enum.Material.Metal, false)
	for _, z in ipairs({ -2.4, 2.4 }) do
		part(car, "Headlamp", Vector3.new(0.3, 0.9, 0.9), cf * CFrame.new(7.05, 3.6, z), rgb(240, 236, 200), Enum.Material.Glass, false)
	end
	for _, x in ipairs({ -4.4, 4.6 }) do
		for _, z in ipairs({ -3.1, 3.1 }) do
			-- A cylinder's axis is its X axis, so turn it a quarter so the axle runs across the car (along Z)
			part(car, "Wheel", Vector3.new(1.2, 3.2, 3.2), cf * CFrame.new(x, 1.6, z) * CFrame.Angles(0, math.pi / 2, 0), black, Enum.Material.Rubber, true, Enum.PartType.Cylinder)
		end
	end
	-- Roof beacon bar
	part(car, "BeaconBase", Vector3.new(1.4, 0.4, 4.4), cf * CFrame.new(-0.6, 7.65, 0), rgb(60, 60, 60))
	local blueLamp = part(car, "BeaconBlue", Vector3.new(1.2, 0.8, 1.8), cf * CFrame.new(-0.6, 8.2, -1.2), rgb(40, 60, 120), Enum.Material.SmoothPlastic, false)
	local redLamp = part(car, "BeaconRed", Vector3.new(1.2, 0.8, 1.8), cf * CFrame.new(-0.6, 8.2, 1.2), rgb(120, 40, 36), Enum.Material.SmoothPlastic, false)
	local blueLight = Instance.new("PointLight")
	blueLight.Color = rgb(60, 110, 255)
	blueLight.Range = 28
	blueLight.Brightness = 3
	blueLight.Enabled = false
	blueLight.Parent = blueLamp
	local redLight = Instance.new("PointLight")
	redLight.Color = rgb(255, 60, 50)
	redLight.Range = 28
	redLight.Brightness = 3
	redLight.Enabled = false
	redLight.Parent = redLamp
	-- Door lettering
	for _, side in ipairs({ { 3.27, Enum.NormalId.Back }, { -3.27, Enum.NormalId.Front } }) do
		local door = part(car, "DoorBoard", Vector3.new(4.2, 1.1, 0.1), cf * CFrame.new(-0.6, 3.1, side[1]), blue, Enum.Material.SmoothPlastic, false)
		local gui = Instance.new("SurfaceGui")
		gui.Face = side[2]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(420, 110)
		gui.Parent = door
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "MILITSIYA"
		label.TextColor3 = rgb(240, 240, 230)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = gui
	end
	car.Parent = folder

	-- The officer stands by the car with a baton hand raised, in a peaked cap
	local ok, PeopleModels = pcall(function()
		return require(script.Parent.PeopleModels)
	end)
	if ok then
		pcall(function()
			PeopleModels.person(car, cf * CFrame.new(2, 0, 6.5), { name = "Officer", pose = "hold", hat = "cap" })
		end)
	end

	table.insert(patrols, {
		model = car, blue = blueLamp, red = redLamp, blueLight = blueLight, redLight = redLight,
		position = cf.Position, flashUntil = 0,
	})
end

local function flashing(patrol, now)
	local on = now < patrol.flashUntil
	if on then
		local phase = math.floor(now * 4) % 2 == 0
		patrol.blue.Material = if phase then Enum.Material.Neon else Enum.Material.SmoothPlastic
		patrol.blue.Color = if phase then rgb(60, 110, 255) else rgb(40, 60, 120)
		patrol.red.Material = if phase then Enum.Material.SmoothPlastic else Enum.Material.Neon
		patrol.red.Color = if phase then rgb(120, 40, 36) else rgb(255, 60, 50)
		patrol.blueLight.Enabled = phase
		patrol.redLight.Enabled = not phase
	elseif patrol.lit then
		patrol.blue.Material, patrol.red.Material = Enum.Material.SmoothPlastic, Enum.Material.SmoothPlastic
		patrol.blue.Color, patrol.red.Color = rgb(40, 60, 120), rgb(120, 40, 36)
		patrol.blueLight.Enabled, patrol.redLight.Enabled = false, false
	end
	patrol.lit = on
end

-- The model that carries the bike's attributes (the seat may sit in a sub-model).
local function bikeOf(seat)
	local node = seat
	for _ = 1, 5 do
		node = node and node.Parent
		if node and node:IsA("Model") and node:GetAttribute("Wheelie") ~= nil then
			return node
		end
	end
	return nil
end

local function tell(bike, text)
	bike:SetAttribute("Notice", text)
	bike:SetAttribute("NoticeId", ((bike:GetAttribute("NoticeId") or 0) :: number) + 1)
end

function Militsiya.start()
	local Progression = require(script.Parent.Parent.Progression)
	local state = {} -- per player: { since, strikes, nextAt, lastOffence }
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, patrol in ipairs(patrols) do
				flashing(patrol, now)
			end
			if #patrols == 0 then
				continue
			end
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local seat = humanoid and humanoid.SeatPart
				local bike = seat and bikeOf(seat)
				local record = state[player]
				if not record then
					record = { since = nil, strikes = 0, nextAt = 0, lastOffence = 0 }
					state[player] = record
				end
				if record.strikes > 0 and now - record.lastOffence > FORGIVE_SECONDS then
					record.strikes = 0
				end
				local nearest, nearestDistance = nil, SIGHT_STUDS
				if bike and bike:GetAttribute("Wheelie") == true and seat then
					for _, patrol in ipairs(patrols) do
						local distance = (patrol.position - seat.Position).Magnitude
						if distance < nearestDistance then
							nearest, nearestDistance = patrol, distance
						end
					end
				end
				if not nearest then
					record.since = nil
				else
					record.since = record.since or now
					if now - record.since >= WATCH_SECONDS and now >= record.nextAt then
						record.strikes += 1
						record.nextAt = now + COOLDOWN_SECONDS
						record.lastOffence = now
						record.since = nil
						nearest.flashUntil = now + FLASH_SECONDS
						if record.strikes == 1 then
							tell(bike, "Militsiya: \"Citizen! No stunts on the public road. This is a warning.\"")
						else
							local fine = math.min(FINE_FIRST + FINE_STEP * (record.strikes - 2), FINE_MAX)
							local paid = math.min(fine, Progression.rubles(player))
							if paid > 0 and Progression.spend(player, paid) then
								tell(bike, string.format("Militsiya: fined %d rubles for a wheelie on the public road (offence %d).", paid, record.strikes))
							else
								tell(bike, "Militsiya: wheelie on the public road! You have no money to fine, so this is a final warning.")
							end
						end
					end
				end
			end
		end
	end)
end

return table.freeze(Militsiya)
