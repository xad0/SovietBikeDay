--!strict
-- The whole powertrain of one vehicle: engine, slipping clutch, gearbox, tyres, drag, hills and heat.
-- Works in SI units (m/s, N, Nm) and has no Roblox instances, so it can be tested alone.

local ClutchModel = require(script.Parent.ClutchModel)
local EngineModel = require(script.Parent.EngineModel)
local Units = require(script.Parent.Units)
local Upgrades = require(script.Parent.Parent.Progression.Upgrades)

export type Machine = {
	powerHp: number,
	massKg: number,
	strokes: number,
	wheelRadiusM: number,
	topSpeeds: { number }, -- km/h in each gear, as the factory built it
	pedals: boolean?,
	centrifugal: boolean?, -- moped style clutch that lets go on its own below about 2000 rpm
}

export type Tuning = { [string]: number } -- upgrade id -> level

export type Input = {
	throttle: number, -- 0 to 1
	clutchPulled: boolean,
	gear: number,
	speed: number, -- m/s, forwards is positive
	slope: number, -- radians, uphill is positive
	braking: boolean,
	occupied: boolean,
	condition: number?, -- engine health, 0 (wrecked) to 1 (sound); a worn engine loses power
	assist: boolean?, -- automatic mode: the clutch is pulled for the rider, so the engine cannot stall
	gripFactor: number?, -- tyre grip, 1 for a sound tyre, lower when it is going flat
	chainCondition: number?, -- 1 for a tight chain, lower as it stretches and wastes power
	clutchCondition: number?, -- 1 for fresh plates down to 0.3 for worn ones, which slip under load
	deltaTime: number,
}

export type Output = {
	speed: number,
	rpm: number,
	running: boolean,
	engagement: number,
	temperature: number,
	stalled: boolean,
	seized: boolean,
	engineBraking: boolean, -- the engine is slowing the bike down with the throttle closed
	clutchSlipJoules: number, -- heat dumped into the clutch plates during this step; wears them
}

local GRAVITY = 9.81
local RIDER_KG = 75
local ROLLING = 0.018
local AIR = 0.6 -- half the density of air
local EFFICIENCY = 0.86
local SUBSTEP = 1 / 240
-- An air-cooled engine that stays this hot seizes, and only runs again after cooling down.
local SEIZE_TEMPERATURE = 200
local SEIZE_RECOVERED = 110
-- A centrifugal clutch is open at idle and fully closed by here.
local CENTRIFUGAL_OPEN_RPM = 1900
local CENTRIFUGAL_CLOSED_RPM = 2800

-- Engine heat model: degrees Celsius and seconds.
local AMBIENT = 20
local HEAT_IDLE = 75 -- rise above ambient at idle with no airflow
local HEAT_LOAD = 220 -- extra rise at full throttle and revs with no airflow
local AIRFLOW_BASE = 1.4 -- cooling at a standstill (fan-less, but the fins still shed heat)
local AIRFLOW_PER_MPS = 0.07 -- cooling gained per m/s of speed
local HEAT_CAPACITY = 40 -- thermal mass: time constant in seconds at airflow 1

local Drivetrain = {}

function Drivetrain.new(machine: Machine, tuning: Tuning?)
	local function level(id: string): number
		return if tuning then tuning[id] or 0 else 0
	end

	-- More power burns more fuel and makes more heat; fins carry it away.
	local heatScale = Upgrades.powerMultiplier(tuning)
	local finFactor = 1 + Upgrades.effect.cooling * level("cooling")
	local twoStroke = machine.strokes == 2
	local basePowerRPM = if twoStroke then 5200 else 5000
	local powerRPM = basePowerRPM + Upgrades.effect.exhaustRpm * level("exhaust")
	local redline = (if twoStroke then 6200 else 6100) + (Upgrades.effect.exhaustRpm * 1.2) * level("exhaust")
	local idle = 1100

	local basePower = machine.powerHp * 735.5
	local power = basePower * Upgrades.powerMultiplier(tuning)
	local torqueAtPower = power / (powerRPM * Units.RPM_TO_RAD_PER_SECOND)
	local peakTorque = torqueAtPower * (if twoStroke then 1.18 else 1.14)
	local friction = peakTorque * 0.05
	local peakTorqueRPM = powerRPM * (if twoStroke then 0.78 else 0.62)
	local inertia = 0.005 + peakTorque * 0.0006

	local engine = EngineModel.new({
		closedThrottleTorqueCurve = {
			{ rpm = 400, torqueNm = friction * 0.7 }, { rpm = 700, torqueNm = friction * 2.2 },
			{ rpm = 900, torqueNm = friction * 1.8 }, { rpm = idle, torqueNm = friction },
			{ rpm = 1300, torqueNm = friction * 0.4 }, { rpm = 1500, torqueNm = 0 },
			{ rpm = redline, torqueNm = 0 },
		},
		fullLoadTorqueCurve = {
			{ rpm = 400, torqueNm = peakTorque * 0.15 }, { rpm = 700, torqueNm = peakTorque * 0.3 },
			{ rpm = idle, torqueNm = peakTorque * (if twoStroke then 0.44 else 0.68) },
			{ rpm = 2200, torqueNm = peakTorque * (if twoStroke then 0.6 else 0.88) },
			-- A two-stroke with an expansion chamber "comes on the pipe": torque climbs steeply into the peak.
			if twoStroke then { rpm = 3200, torqueNm = peakTorque * 0.82 } else { rpm = 2600, torqueNm = peakTorque * 0.95 },
			{ rpm = peakTorqueRPM, torqueNm = peakTorque + friction },
			{ rpm = powerRPM, torqueNm = torqueAtPower + friction },
			{ rpm = redline, torqueNm = torqueAtPower * 0.55 },
		},
		rotationalInertiaKgM2 = inertia,
		frictionTorqueNm = friction,
		stallRPM = 450,
		startingRPM = 700,
		idleRPM = idle,
		engineBrakingTorqueNm = peakTorque * (if twoStroke then 0.2 else 0.34),
		redlineRPM = redline,
	})

	local mass = machine.massKg + RIDER_KG
	local radius = machine.wheelRadiusM
	local count = #machine.topSpeeds
	local ratios: { number } = {}
	for gear, kmh in ipairs(machine.topSpeeds) do
		local wheelRPM = kmh / 3.6 / radius * Units.RAD_PER_SECOND_TO_RPM
		local engineRPM = if gear == count then basePowerRPM else 5700
		ratios[gear] = engineRPM / wheelRPM / (1 + Upgrades.effect.gearing * level("gearing"))
	end

	-- Drag is chosen so the factory machine tops out at its listed speed.
	local top = machine.topSpeeds[count] / 3.6
	local dragArea = math.max(0.3, (basePower * EFFICIENCY / top - ROLLING * mass * GRAVITY) / (AIR * top * top))
	local grip = 0.92 + Upgrades.effect.tyresBrake * level("tyres")
	local brakeDeceleration = math.min(5.8 * (1 + Upgrades.effect.brakes * level("brakes")), grip * GRAVITY)

	local state: EngineModel.State = { rpm = 0, running = false }
	local ignition = false
	local leverRelease = 0 -- how far the clutch lever has been let out
	local temperature = 20
	local seized = false
	local lastTorque = 0 -- clutch torque of the latest substep; negative when the wheel drives the engine

	local self = {}
	self.redline = redline
	self.powerRPM = powerRPM
	self.peakTorqueRPM = peakTorqueRPM
	self.idle = idle
	self.ratios = ratios

	function self.gearboxRPM(speed: number, gear: number): number
		local ratio = ratios[gear]
		return if ratio then math.abs(speed) / radius * Units.RAD_PER_SECOND_TO_RPM * ratio else 0
	end

	-- Kick the engine over. The gearbox must be disconnected by the caller.
	function self.start(): boolean
		if seized then
			return false
		end
		ignition = true
		state = { rpm = 0, running = false }
		for _ = 1, 240 do
			state = engine.step(state, {
				throttle = 0, fuelAvailable = true, ignitionEnabled = true,
				starterTorqueNm = friction * 6 + 1, drivetrainTorqueNm = 0, deltaTimeSeconds = SUBSTEP,
			}).state
			if state.running then
				state = { rpm = idle, running = true }
				return true
			end
		end
		state = { rpm = 0, running = false }
		return false
	end

	-- Ignition off.
	function self.stop()
		ignition = false
		state = { rpm = 0, running = false }
	end

	function self.isRunning(): boolean
		return state.running
	end

	function self.isSeized(): boolean
		return seized
	end

	function self.step(input: Input): Output
		local speed = input.speed
		local stalled = false
		local engagement = 0
		local slipJoules = 0
		local remaining = input.deltaTime
		while remaining > 1e-9 do
			local h = math.min(remaining, SUBSTEP)
			remaining -= h

			local ratio = ratios[input.gear]
			if not ratio or input.clutchPulled or not input.occupied or speed < -1.5 then
				leverRelease = 0
			else
				leverRelease = math.min(1, leverRelease + h * 3.2)
			end
			engagement = leverRelease
			local gearbox = self.gearboxRPM(speed, input.gear)
			if state.running and engagement > 0 then
				if machine.centrifugal then
					-- Open at idle, so a moped never creeps or stalls at a stop; it bites as the revs climb.
					engagement *= math.clamp(
						(state.rpm - CENTRIFUGAL_OPEN_RPM) / (CENTRIFUGAL_CLOSED_RPM - CENTRIFUGAL_OPEN_RPM), 0, 1
					)
				elseif (input.throttle < 0.05 or input.braking) and gearbox < idle * 1.2 and input.assist then
					engagement = 0 -- automatic mode squeezes the clutch for the rider; in manual the engine stalls
				elseif input.gear <= 2 and gearbox < peakTorqueRPM * 0.7 and (input.throttle >= 0.05 or input.assist) then
					-- Feathering the clutch in a low gear keeps the revs up while pulling away.
					local launch = idle + input.throttle * (peakTorqueRPM * 0.75 - idle)
					local biting = math.max(idle * 0.8, launch - 700)
					engagement *= math.clamp((state.rpm - biting) / math.max(250, launch - biting), 0, 1)
				end
			end

			local torque = 0
			if ratio and engagement > 0 then
				local slip = (state.rpm - gearbox) * Units.RPM_TO_RAD_PER_SECOND
				local clutch = ClutchModel.calculate(
					{ frictionCoefficient = 0.3, clampForceN = peakTorque * 1.8 / (0.3 * 0.05 * 4), meanFrictionRadiusM = 0.05, frictionInterfaces = 4 },
					{ engagement = engagement, conditionFactor = math.clamp(input.clutchCondition or 1, 0.3, 1), requestedTorqueNm = slip * inertia * 90, engineRPM = state.rpm, gearboxInputRPM = gearbox }
				)
				torque = clutch.transmittedTorqueNm
				slipJoules += math.max(0, clutch.slipPowerW) * h
			end

			local fade = 1 - math.clamp((temperature - 145) / 80, 0, 0.45)
			local condition = math.clamp(input.condition or 1, 0, 1)
			-- A cold engine has thick oil and tight clearances: more internal drag and a weaker, lumpier burn.
			-- A worn one drags too (scored bore, loose rings). Both fade as the engine warms up.
			local coldness = math.clamp((85 - temperature) / 65, 0, 1)
			local internalDrag = friction * (0.5 * coldness + 0.8 * (1 - condition))
			local warmup = 1 - 0.16 * coldness
			local result = engine.step(state, {
				throttle = if input.braking then 0 else input.throttle * fade * warmup * (0.55 + 0.45 * condition),
				fuelAvailable = true, ignitionEnabled = ignition and not seized and condition > 0, starterTorqueNm = 0,
				drivetrainTorqueNm = torque + (if state.running then internalDrag else 0), deltaTimeSeconds = h,
			})
			state = result.state
			stalled = stalled or result.stalled
			lastTorque = torque

			local drive = 0
			if ratio then
				drive = torque * ratio / radius * (if torque > 0 then EFFICIENCY * (0.88 + 0.12 * math.clamp(input.chainCondition or 1, 0, 1)) else 1 / EFFICIENCY)
				local limit = grip * (input.gripFactor or 1) * mass * GRAVITY * 0.65 -- wheelspin and wheelie limit
				drive = math.clamp(drive, -limit, limit)
			end
			-- Moped riders can help with their feet on the pedals when pulling away.
			if machine.pedals and input.occupied and input.throttle > 0.05 and not input.braking and speed < 2.5 then
				drive += 90
			end
			speed += (drive / mass - GRAVITY * math.sin(input.slope)) * h
			local resistance = ROLLING * GRAVITY + AIR * dragArea * speed * speed / mass
			if input.braking then
				resistance += brakeDeceleration * (input.gripFactor or 1)
			end
			speed = if speed > 0 then math.max(0, speed - resistance * h) else math.min(0, speed + resistance * h)
			-- A rider with feet down holds a standing bike on a slope, and never lets it run backwards.
			if speed < -0.4 then
				speed = -0.4
			end
			if not input.occupied or (input.throttle < 0.05 and math.abs(speed) < 0.25) then
				speed = 0
			end

			-- Heat balance of an air-cooled engine. Heat made grows with the throttle and revs; heat lost
			-- grows with the airflow past the fins, so riding fast cools the engine and idling in the
			-- sun does not. Steady state: ambient + heat / airflow.
			local load = if state.running then input.throttle * state.rpm / redline else 0
			local heatMade = if state.running then (HEAT_IDLE + HEAT_LOAD * load) * heatScale else 0
			local airflow = (AIRFLOW_BASE + AIRFLOW_PER_MPS * math.abs(speed)) * finFactor
			temperature += (heatMade - airflow * (temperature - AMBIENT)) * h / HEAT_CAPACITY
			if state.running and temperature > SEIZE_TEMPERATURE then
				-- Cooked: the piston seizes and the engine dies until it has cooled down.
				seized = true
				state = { rpm = 0, running = false }
				stalled = true
			elseif seized and temperature < SEIZE_RECOVERED then
				seized = false
			end
		end
		return {
			speed = speed, rpm = state.rpm, running = state.running,
			engagement = engagement, temperature = temperature, stalled = stalled,
			seized = seized,
			engineBraking = state.running and input.throttle < 0.05 and engagement > 0.5 and lastTorque < -0.3,
			clutchSlipJoules = slipJoules,
		}
	end

	return self
end

return table.freeze(Drivetrain)
