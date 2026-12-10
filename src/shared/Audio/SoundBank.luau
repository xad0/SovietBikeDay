--!strict
-- Every sound the game plays, in one place. All of them are free Roblox Creator Store sound effects
-- (the "Pro Sound Effects" library plus one community moped recording), so no uploads or permissions
-- are needed. To swap one, change its id here and nothing else.
--
-- Pitch is part of the sound: the engine loop is one recording that Sounds.luau speeds up and slows
-- down with the real engine RPM, so a short loop is all it takes.

export type Entry = {
	name: string,
	id: string,
	volume: number,
	speed: number?,
	looped: boolean?,
	minDistance: number?,
	maxDistance: number?,
}

local function asset(id: number): string
	return `rbxassetid://{id}`
end

local SoundBank = {}

-- ===== Vehicles (3D, heard from the bike) =====
-- "Moped Engine", 4 s, by Zephyred.
SoundBank.engineLoop = {
	name = "EngineLoop", id = asset(262302046), volume = 0.4, looped = true, minDistance = 14, maxDistance = 280,
} :: Entry
-- Short metal click (the ratchet recording, played fast), for gear changes.
SoundBank.gearShift = { name = "GearShift", id = asset(9118046636), volume = 0.22, minDistance = 10, maxDistance = 120 } :: Entry
-- The same click, higher and quieter, for ignition, fuel tap and choke.
SoundBank.switchClick = { name = "SwitchClick", id = asset(9118046636), volume = 0.15, minDistance = 8, maxDistance = 70 } :: Entry
-- "Metal Crash 3", 4.6 s.
SoundBank.crash = { name = "Crash", id = asset(9116546358), volume = 0.45, minDistance = 20, maxDistance = 320 } :: Entry
-- "Metal Impacts 5", 2 s; a landing after a jump, or a refused action.
SoundBank.thump = { name = "Thump", id = asset(9116684884), volume = 0.28, minDistance = 14, maxDistance = 160 } :: Entry

-- ===== Garage, workbench and shop (3D at the prompt, or 2D) =====
-- "Ratchet Wrench Gear Winding 5", 0.8 s.
SoundBank.ratchet = { name = "Ratchet", id = asset(9118046636), volume = 0.4, minDistance = 10, maxDistance = 90 } :: Entry
-- "Ratchet Wrench Gear Winding 3", 1.9 s.
SoundBank.ratchetLong = { name = "RatchetLong", id = asset(9118047781), volume = 0.4, minDistance = 10, maxDistance = 90 } :: Entry
-- "2007 Dodge Charger Gear Shifter 1", 1.4 s; the bike lift clunking.
SoundBank.liftClunk = { name = "LiftClunk", id = asset(9113017777), volume = 0.45, minDistance = 10, maxDistance = 90 } :: Entry
-- "Slot Machine 15", 3.8 s of coins; a purchase.
SoundBank.coins = { name = "Coins", id = asset(9119218550), volume = 0.25 } :: Entry

-- ===== World =====
-- "Neighborhood Birds 2", 64 s loop: morning birds and a distant rumble.
SoundBank.countryside = { name = "Countryside", id = asset(9112835068), volume = 0.18, looped = true } :: Entry

-- "Light-Rain-Loop (actually loops)", 23 s: steady rain on the ground.
SoundBank.rain = { name = "Rain", id = asset(7127218501), volume = 0.5, looped = true } :: Entry

function SoundBank.create(entry: Entry, group: SoundGroup?): Sound
	local sound = Instance.new("Sound")
	sound.Name = entry.name
	sound.SoundId = entry.id
	sound.Volume = entry.volume
	sound.PlaybackSpeed = entry.speed or 1
	sound.Looped = entry.looped == true
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = entry.minDistance or 12
	sound.RollOffMaxDistance = entry.maxDistance or 200
	if group then
		sound.SoundGroup = group
	end
	return sound
end

-- Every id, so the client can load them all up front and report any that fail.
function SoundBank.ids(): { string }
	local ids: { string } = {}
	for _, value in SoundBank :: any do
		if type(value) == "table" and type((value :: any).id) == "string" then
			table.insert(ids, (value :: any).id)
		end
	end
	return ids
end

return SoundBank
