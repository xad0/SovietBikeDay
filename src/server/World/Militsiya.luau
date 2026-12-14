--!nonstrict
-- The Militsiya: patrol cars parked beside the roads, each with an officer. If one sees you doing a wheelie
-- within sight of it, its beacons start flashing and it gives chase at CAR_KMH.
--   * Caught (it stays on your tail): a fine that grows with every offence.
--   * Escaped (you outrun it): you are not stopped, but it has your plate, and the fine for fleeing is double.
--   * No plate (taken off with L while stopped): a patrol that sees you riding without one chases too. It cannot
--     read a plate it does not have, so outrunning it is free, but being caught costs half as much again.
-- Strikes are forgotten after a few quiet minutes. Parked cars are scenery; the watching is one server loop
-- (every half second) and only a car that is chasing runs per-frame code.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Militsiya = {}

local rgb = Color3.fromRGB
local SIGHT_STUDS = 170 -- how far an officer can see a wheelie
local PLATE_SIGHT_STUDS = 70 -- a missing number plate is only noticed this close
local WATCH_SECONDS = 1.2 -- a wheelie must last this long before it is noticed
local COOLDOWN_SECONDS = 20 -- after a chase ends, no new one for this long
local FORGIVE_SECONDS = 300 -- quiet time that clears your record
local CAR_KMH = 85 -- the patrol car's top speed: a bike faster than this cannot be caught
local CAR_ACCEL = 22 -- studs/s^2
local CAR_TURN = 2.4 -- radians per second
local CATCH_STUDS, CATCH_SECONDS = 15, 0.8 -- on your tail this long and you are pulled over
local ESCAPE_STUDS = 300 -- this far ahead and you have got away
local CHASE_MAX_SECONDS = 50
local FINE_FIRST, FINE_STEP, FINE_MAX = 25, 15, 120 -- caught; fleeing costs FLEE_FACTOR times this
local FLEE_FACTOR = 2
local NO_PLATE_FINE = 40 -- flat extra when you are caught without a plate
local METERS_PER_STUD = 0.28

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
	local officer = nil
	local ok, PeopleModels = pcall(function()
		return require(script.Parent.PeopleModels)
	end)
	if ok then
		pcall(function()
			officer = PeopleModels.person(car, cf * CFrame.new(2, 0, 6.5), { name = "Officer", pose = "hold", hat = "cap" })
		end)
	end

	car.PrimaryPart = car:FindFirstChild("Body")
	-- Remember which parts are solid: a moving anchored car would throw a bike around, so while it drives it
	-- is made non-solid and given back its collision when it is parked again.
	local solid = {}
	for _, descendant in ipairs(car:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			table.insert(solid, descendant)
		end
	end
	table.insert(patrols, {
		cf = cf, officer = officer, busy = false, solid = solid,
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

local function groundHeight(origin, params)
	local hit = Workspace:Raycast(origin + Vector3.new(0, 80, 0), Vector3.new(0, -240, 0), params)
	return hit and hit.Position.Y or nil
end

-- Puts a patrol car back at its kerb: solid again, officer out, lights off, free for the next chase.
local function park(patrol)
	patrol.model:PivotTo(patrol.cf * CFrame.new(0, 3.1, 0))
	for _, solid in ipairs(patrol.solid) do
		solid.CanCollide = true
	end
	if patrol.officer then
		patrol.officer.Parent = patrol.model
	end
	patrol.flashUntil = 0
	patrol.busy = false
end

-- One patrol car chases one player. Returns "caught", "escaped" or "gone".
local function chase(patrol, player)
	patrol.busy = true
	patrol.flashUntil = math.huge
	if patrol.officer then
		patrol.officer.Parent = nil -- the officer gets in
	end
	local filter = { Workspace.Terrain }
	local roads = Workspace:FindFirstChild("PamiskeRoads")
	if roads then
		table.insert(filter, roads)
	end
	local params = RaycastParams.new() -- one set of parameters for the whole chase
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = filter
	for _, solid in ipairs(patrol.solid) do
		solid.CanCollide = false
	end
	local position = patrol.cf.Position
	-- The car's own front is +X in its model, so its heading is the yaw of its +X axis
	local heading = math.atan2(-patrol.cf.XVector.Z, patrol.cf.XVector.X)
	local speed = 0
	local carTop = CAR_KMH / 3.6 / METERS_PER_STUD
	local startedAt, closeFor = os.clock(), 0
	local result = "gone"
	while true do
		local dt = RunService.Heartbeat:Wait()
		local character = player.Parent and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			break
		end
		local target = root.Position
		local flat = Vector3.new(target.X - position.X, 0, target.Z - position.Z)
		local distance = flat.Magnitude
		if distance < CATCH_STUDS then
			closeFor += dt
			if closeFor >= CATCH_SECONDS then
				result = "caught"
				break
			end
		else
			closeFor = 0
		end
		if distance > ESCAPE_STUDS then
			result = "escaped"
			break
		end
		if os.clock() - startedAt > CHASE_MAX_SECONDS then
			result = if distance > 120 then "escaped" else "caught"
			break
		end
		-- Steer towards the target (heading is the yaw of the car's +X axis), slow for tight turns
		local want = math.atan2(-flat.Z, flat.X)
		local delta = (want - heading + math.pi) % (2 * math.pi) - math.pi
		heading += math.clamp(delta, -CAR_TURN * dt, CAR_TURN * dt)
		local turning = math.clamp(math.abs(delta) / 1.2, 0, 1)
		speed = math.clamp(speed + CAR_ACCEL * dt, 0, carTop * (1 - 0.55 * turning))
		-- Slow down as the officer closes in so the car stops beside the rider
		if distance < 40 then
			speed = math.min(speed, math.max(distance - CATCH_STUDS, 0) * 2 + 8)
		end
		position += Vector3.new(math.cos(heading), 0, -math.sin(heading)) * speed * dt
		local y = groundHeight(position, params)
		if y then
			position = Vector3.new(position.X, y, position.Z)
		end
		patrol.model:PivotTo(CFrame.new(position) * CFrame.Angles(0, heading, 0) * CFrame.new(0, 3.1, 0))
	end
	-- Back to the kerb after a pause
	task.delay(6, park, patrol)
	patrol.flashUntil = os.clock() + 6
	return result
end

function Militsiya.start()
	local Progression = require(script.Parent.Parent.Progression)
	local state = {} -- per player: { since, strikes, nextAt, lastOffence, chased }
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)

	local function sentence(player, record, bike, outcome, reason)
		local caught = outcome == "caught"
		local plateless = bike ~= nil and bike.Parent ~= nil and bike:GetAttribute("PlateOn") == false
		local offence = if reason == "plate" then "riding without a number plate" else "a wheelie on the public road"
		local fine = math.min(FINE_FIRST + FINE_STEP * (record.strikes - 1), FINE_MAX)
		local surcharge = 0
		if caught and plateless then
			fine = math.floor(fine * 1.5)
			surcharge = NO_PLATE_FINE
			fine += surcharge
		elseif not caught then
			fine = if plateless then 0 else math.floor(fine * FLEE_FACTOR)
		end
		if fine == 0 then
			if bike and bike.Parent then
				tell(bike, "Militsiya: you got away, and with no plate on the bike they could not read it. No fine this time.")
			end
			return
		end
		local paid = math.min(fine, Progression.rubles(player))
		local charged = paid > 0 and Progression.spend(player, paid)
		local text
		if caught then
			text = if charged then string.format("Militsiya: pulled over! Fined %d rubles for %s (offence %d)%s.", paid, offence, record.strikes,
					if surcharge > 0 then string.format(", including %d for the missing number plate", surcharge) else "")
				else string.format("Militsiya: pulled over for %s, but you have no money to fine. Final warning!", offence)
		else
			text = if charged then string.format("Militsiya: you got away, but they took your plate: fined %d rubles for fleeing (offence %d).", paid, record.strikes)
				else "Militsiya: you got away, but they took your plate. You had no money to fine, so it goes on your record."
		end
		if bike and bike.Parent then
			tell(bike, text)
		end
	end

	-- The beacons alternate four times a second, so they need a faster loop than the half-second watch
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, patrol in ipairs(patrols) do
				if patrol.lit or patrol.flashUntil > now then
					flashing(patrol, now)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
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
					record = { since = nil, strikes = 0, nextAt = 0, lastOffence = 0, chased = false }
					state[player] = record
				end
				if record.strikes > 0 and not record.chased and now - record.lastOffence > FORGIVE_SECONDS then
					record.strikes = 0
				end
				local reason = nil
				if bike and not record.chased then
					if bike:GetAttribute("Wheelie") == true then
						reason = "wheelie"
					elseif bike:GetAttribute("PlateOn") == false and ((bike:GetAttribute("SpeedKmh") or 0) :: number) > 8 then
						reason = "plate"
					end
				end
				local nearest, nearestDistance = nil, if reason == "plate" then PLATE_SIGHT_STUDS else SIGHT_STUDS
				if reason and seat then
					for _, patrol in ipairs(patrols) do
						local distance = (patrol.position - seat.Position).Magnitude
						if not patrol.busy and distance < nearestDistance then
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
						record.lastOffence = now
						record.since = nil
						record.chased = true
						bike:SetAttribute("Pursuit", true)
						tell(bike, if reason == "plate" then "Militsiya: \"Where is your number plate? Pull over!\" The patrol car is after you."
							else "Militsiya: \"Stop! Pull over!\" The patrol car is after you. Outrun it, or take the fine.")
						task.spawn(function()
							local ok, outcome = pcall(chase, nearest, player)
							record.chased = false
							if bike.Parent then
								bike:SetAttribute("Pursuit", false)
							end
							record.nextAt = os.clock() + COOLDOWN_SECONDS
							record.lastOffence = os.clock()
							if not ok then
								warn("[Militsiya] chase failed: " .. tostring(outcome))
								park(nearest)
							elseif outcome ~= "gone" then
								sentence(player, record, bike, outcome, reason)
							end
						end)
					end
				end
			end
		end
	end)
end

return table.freeze(Militsiya)
