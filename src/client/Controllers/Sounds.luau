--!strict
-- All game audio, on this screen only (attributes the server already replicates drive everything):
--   engines   one looping sound per bike, pitched by its real RPM; starter chug, stall wind-down, limiter
--   one-shots gear changes, ignition / fuel tap / choke clicks, crashes, jump landings
--   workshop  workbench ratchet, bike lift clunk, parts shop, purchases
--   ambience  countryside birds
-- Every bike in range is heard, not only your own.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VehicleRoster = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleDefinitions"):WaitForChild("VehicleRoster"))
local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("SoundBank"))

type Entry = SoundBank.Entry

type VehicleAudio = {
	model: Model,
	seat: BasePart,
	engine: Sound,
	tone: EqualizerSoundEffect,
	brightness: number,
	pitchScale: number,
	seed: number,
	speed: number,
	volume: number,
	lastGear: number,
	connections: { RBXScriptConnection },
}

local Sounds = {}

local ENGINE_RANGE = 320 -- engines further than this are paused
local ONE_SHOT_RANGE = 260
local tracked: { [Model]: VehicleAudio } = {}
local groups: { [string]: SoundGroup } = {}
local started = false
local levels: { [string]: number } = { Master = 1, Engines = 1, Effects = 1, Ambience = 1 }

local function applyLevels()
	for name, group in pairs(groups) do
		if group then
			group.Volume = levels.Master * (levels[name] or 1)
		end
	end
end

local function makeGroup(name: string, volume: number): SoundGroup
	local created = Instance.new("SoundGroup")
	created.Name = name
	created.Volume = volume
	created.Parent = SoundService
	return created
end

local function number(value: any, fallback: number): number
	return if type(value) == "number" then value else fallback
end

-- ---------------------------------------------------------------- one-shots

-- A sound with no position (menus, purchases, the countryside).
local function playFlat(entry: Entry, speed: number?, volume: number?)
	local sound = SoundBank.create(entry, groups.Effects)
	if speed then
		sound.PlaybackSpeed = speed
	end
	if volume then
		sound.Volume = volume
	end
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	Debris:AddItem(sound, 15)
end

-- A sound that comes from a place in the world.
local function playAt(parent: Instance, entry: Entry, speed: number?, volume: number?)
	local sound = SoundBank.create(entry, groups.Effects)
	if speed then
		sound.PlaybackSpeed = speed
	end
	if volume then
		sound.Volume = volume
	end
	sound.Parent = parent
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	Debris:AddItem(sound, 15)
end

local function nearCamera(position: Vector3, range: number): boolean
	local camera = Workspace.CurrentCamera
	return camera == nil or (camera.CFrame.Position - position).Magnitude <= range
end

-- ---------------------------------------------------------------- bike engines

local function removeVehicle(model: Model)
	local audio = tracked[model]
	if not audio then
		return
	end
	tracked[model] = nil
	for _, connection in ipairs(audio.connections) do
		connection:Disconnect()
	end
	audio.engine:Destroy()
end

local function attachVehicle(seat: Instance)
	if not seat:IsA("VehicleSeat") or seat.Name ~= "RiderSeat" then
		return
	end
	local model = seat:FindFirstAncestorOfClass("Model")
	if not model or tracked[model] then
		return
	end

	local engine = SoundBank.create(SoundBank.engineLoop, groups.Engines)
	engine.Volume = 0
	engine.Parent = seat
	-- A muffled tone at low revs that opens up as the engine winds out, so idle is not as tinny.
	local tone = Instance.new("EqualizerSoundEffect")
	tone.Name = "EngineTone"
	tone.HighGain = -14
	tone.MidGain = 0
	tone.LowGain = 2
	tone.Parent = engine

	-- Each model sounds a touch different, so a row of identical bikes does not drone in unison.
	local name = tostring(model:GetAttribute("VehicleId") or model.Name)
	local hash = 0
	for index = 1, #name do
		hash = (hash * 31 + string.byte(name, index)) % 997
	end

	-- Mopeds buzz high and thin, motorcycles sit lower, and the big boxer twins are the deepest.
	local voice = 1
	local brightness = 0
	for _, spec in ipairs(VehicleRoster) do
		if spec.id == model:GetAttribute("VehicleId") then
			voice = if spec.category == "Mopeds" then 1.3 elseif spec.category == "Sidecars" then 0.72 else 0.95
			brightness = if spec.category == "Mopeds" then 3 elseif spec.category == "Sidecars" then -5 else 0
			break
		end
	end
	tone:SetAttribute("Brightness", brightness)

	local audio: VehicleAudio = {
		model = model,
		seat = seat,
		tone = tone,
		brightness = brightness,
		engine = engine,
		pitchScale = (0.9 + (hash % 21) / 100) * voice,
		seed = hash,
		speed = 0.2,
		volume = 0,
		lastGear = number(model:GetAttribute("Gear"), 0),
		connections = {},
	}
	tracked[model] = audio

	local function click()
		if nearCamera(seat.Position, ONE_SHOT_RANGE) then
			playAt(seat, SoundBank.switchClick, 2.2 + math.random() * 0.3)
		end
	end
	table.insert(audio.connections, model:GetAttributeChangedSignal("KickCount"):Connect(function()
		if nearCamera(seat.Position, ONE_SHOT_RANGE) then
			-- One soft leg-stroke on the lever: low and rounded, with the harsh top end filtered off.
			local sound = SoundBank.create(SoundBank.thump, groups.Effects)
			sound.PlaybackSpeed = 0.75
			sound.Volume = 0.22
			local soften = Instance.new("EqualizerSoundEffect")
			soften.HighGain = -16
			soften.MidGain = -4
			soften.Parent = sound
			sound.Parent = seat
			sound.Ended:Once(function()
				sound:Destroy()
			end)
			sound:Play()
			Debris:AddItem(sound, 6)
		end
	end))
	for _, switchName in ipairs({ "Ignition", "FuelTap", "Choke" }) do
		table.insert(audio.connections, model:GetAttributeChangedSignal(switchName):Connect(click))
	end

	table.insert(audio.connections, model:GetAttributeChangedSignal("Gear"):Connect(function()
		local gear = number(model:GetAttribute("Gear"), 0)
		if gear ~= audio.lastGear then
			audio.lastGear = gear
			if nearCamera(seat.Position, ONE_SHOT_RANGE) then
				playAt(seat, SoundBank.gearShift, 1.9 + gear * 0.06)
			end
		end
	end))

	-- Crashes and jump landings arrive as the dashboard's short messages.
	table.insert(audio.connections, model:GetAttributeChangedSignal("NoticeId"):Connect(function()
		local text = string.lower(tostring(model:GetAttribute("Notice") or ""))
		if not nearCamera(seat.Position, ONE_SHOT_RANGE) then
			return
		end
		if string.find(text, "crash", 1, true) or string.find(text, "thrown off", 1, true) then
			-- The whole recording is 4.6 s of wreckage; keep the impact and fade the tail.
			local crashSound = SoundBank.create(SoundBank.crash, groups.Effects)
			crashSound.Parent = seat
			crashSound:Play()
			task.delay(1.2, function()
				TweenService:Create(crashSound, TweenInfo.new(0.6), { Volume = 0 }):Play()
			end)
			Debris:AddItem(crashSound, 2)
		elseif string.find(text, "air time", 1, true) then
			playAt(seat, SoundBank.thump, 0.9)
		end
	end))

	table.insert(audio.connections, model.Destroying:Connect(function()
		removeVehicle(model)
	end))
end

local function updateEngine(audio: VehicleAudio, deltaTime: number, focus: Vector3?)
	local engine, model = audio.engine, audio.model
	if focus and (focus - audio.seat.Position).Magnitude > ENGINE_RANGE then
		if engine.Playing then
			engine:Pause()
		end
		audio.volume = 0
		return
	end

	local running = model:GetAttribute("EngineRunning") == true
	local cranking = model:GetAttribute("Cranking") == true
	local rpm = number(model:GetAttribute("EngineRPM"), 0)
	local redline = math.max(number(model:GetAttribute("Redline"), 6200), 1000)
	local health = number(model:GetAttribute("EngineHealth"), 100)
	local fraction = math.clamp(rpm / redline, 0, 1)
	local now = os.clock()

	local targetSpeed: number, targetVolume: number, rate: number
	if running then
		targetSpeed = (0.8 + 0.75 * fraction ^ 0.9) * audio.pitchScale
		targetVolume = 0.35 + 0.45 * fraction
		rate = 12
		-- Rev limiter: the engine cuts in and out at the redline.
		if rpm >= redline * 0.985 and math.floor(now * 30) % 2 == 0 then
			targetVolume *= 0.55
		end
		-- A worn engine runs rough.
		if health <= 25 then
			targetVolume *= 0.8 + 0.4 * (math.noise(now * 9, audio.seed) + 0.5)
		end
	elseif cranking then
		-- The engine turning over under the kick: slow, soft chugging, no sudden jumps in volume.
		targetSpeed = (0.4 + 0.03 * math.sin(now * 12)) * audio.pitchScale
		targetVolume = 0.14 + 0.1 * (0.5 + 0.5 * math.sin(now * 9))
		rate = 9
	else
		-- Off, or just stalled: it winds down and dies away.
		targetSpeed = 0.2
		targetVolume = 0
		rate = 7
	end

	local blend = 1 - math.exp(-rate * deltaTime)
	audio.speed += (targetSpeed - audio.speed) * blend
	audio.volume += (targetVolume - audio.volume) * blend
	engine.PlaybackSpeed = math.max(audio.speed, 0.1)
	engine.Volume = audio.volume
	local gain = -14 + audio.brightness + 12 * math.clamp((audio.speed - 0.7) / 0.9, 0, 1)
	if math.abs(audio.tone.HighGain - gain) > 0.1 then
		audio.tone.HighGain = gain
	end

	if targetVolume == 0 and audio.volume < 0.01 then
		if engine.Playing then
			engine:Pause()
		end
	elseif not engine.Playing then
		engine:Play()
	end
end

local function startVehicles()
	Workspace.DescendantAdded:Connect(attachVehicle)
	Workspace.DescendantRemoving:Connect(function(instance)
		if instance:IsA("VehicleSeat") then
			local model = instance:FindFirstAncestorOfClass("Model")
			if model then
				removeVehicle(model)
			end
		end
	end)
	task.spawn(function()
		for index, instance in ipairs(Workspace:GetDescendants()) do
			attachVehicle(instance)
			if index % 4000 == 0 then
				task.wait()
			end
		end
	end)

	RunService.Heartbeat:Connect(function(deltaTime)
		local camera = Workspace.CurrentCamera
		local focus = if camera then camera.CFrame.Position else nil
		for model, audio in pairs(tracked) do
			if not audio.seat.Parent or not model:IsDescendantOf(Workspace) then
				removeVehicle(model)
			else
				updateEngine(audio, deltaTime, focus)
			end
		end
	end)
end

-- ---------------------------------------------------------------- garage, workbench, shop

local function startWorkshop()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local anchor = prompt.Parent
		local place: Instance = if anchor and anchor:IsA("BasePart") then anchor else SoundService
		local function play(entry: Entry, speed: number?)
			if place == SoundService then
				playFlat(entry, speed)
			else
				playAt(place, entry, speed)
			end
		end
		if prompt.Name == "WorkbenchPrompt" then
			play(SoundBank.ratchet)
		elseif prompt.Name == "LiftPrompt" then
			play(SoundBank.liftClunk)
			task.delay(0.35, function()
				play(SoundBank.ratchetLong, 0.85)
			end)
		elseif prompt.Name == "PartsShopPrompt" then
			play(SoundBank.switchClick, 1.2)
		end
	end)

	-- Results of buying, fitting, rebuilding and so on come back on the garage remote.
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		local garage = remotes and remotes:WaitForChild("Garage", 30)
		if not garage or not garage:IsA("RemoteEvent") then
			return
		end
		garage.OnClientEvent:Connect(function(ok: any, message: any)
			local text = string.lower(tostring(message or ""))
			if ok ~= true then
				playFlat(SoundBank.thump, 1.5, 0.3)
			elseif string.find(text, "fitted", 1, true) then
				playFlat(SoundBank.ratchet)
			elseif string.find(text, "bought", 1, true) or string.find(text, "is yours", 1, true)
				or string.find(text, "rebuilt", 1, true) then
				playFlat(SoundBank.coins)
			end
		end)
	end)
end

-- ---------------------------------------------------------------- start

-- Loads every sound up front. Anything that fails is named in the output, so a dead id is easy to spot.
local function preload()
	task.spawn(function()
		local ids = SoundBank.ids()
		ContentProvider:PreloadAsync(ids, function(contentId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				warn(`[Sounds] {contentId} did not load ({status.Name}); that sound will be silent. Change its id in SoundBank.luau.`)
			end
		end)
	end)
end

-- Volume from 0 to 1 for "Master", "Engines", "Effects" or "Ambience". Safe to call before start.
function Sounds.setVolume(name: string, value: number)
	if levels[name] then
		levels[name] = math.clamp(value, 0, 1)
		applyLevels()
	end
end

function Sounds.start()
	if started then
		return
	end
	started = true
	groups.Engines = makeGroup("Engines", 1)
	groups.Effects = makeGroup("Effects", 1)
	groups.Ambience = makeGroup("Ambience", 1)

	applyLevels()
	preload()
	startVehicles()
	startWorkshop()

	local ambience = SoundBank.create(SoundBank.countryside, groups.Ambience)
	ambience.Parent = SoundService
	ambience:Play()

	-- Rain fades in and out with the weather and darkens the birdsong.
	local rain = SoundBank.create(SoundBank.rain, groups.Ambience)
	rain.Volume = 0
	rain.Parent = SoundService
	local birdsVolume = ambience.Volume
	local lastWetness = -1
	RunService.Heartbeat:Connect(function()
		local wetness = (Workspace:GetAttribute("Wetness") :: number?) or 0
		if wetness == lastWetness then
			return
		end
		lastWetness = wetness
		rain.Volume = SoundBank.rain.volume * wetness
		ambience.Volume = birdsVolume * (1 - 0.8 * wetness)
		if wetness > 0.02 and not rain.IsPlaying then
			rain:Play()
		elseif wetness <= 0.02 and rain.IsPlaying then
			rain:Stop()
		end
	end)
end

return table.freeze(Sounds)
