--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

Players.CharacterAutoLoads = false

local Simulation = ReplicatedStorage
    :WaitForChild("Shared")
    :WaitForChild("Simulation")

local EngineDynamics = require(Simulation.EngineDynamics)
local ClutchModel = require(Simulation.ClutchModel)
local TorqueCurve = require(Simulation.TorqueCurve)
local EngineModel = require(Simulation.EngineModel)

-- 1. Rotational dynamics
local dynamics = EngineDynamics.step(
    { rpm = 1000 },
    {
        rotationalInertiaKgM2 = 0.1,
        engineTorqueNm = 10,
        frictionTorqueNm = 1,
        drivetrainTorqueNm = 4,
        deltaTimeSeconds = 0.01,
    }
)

assert(math.abs(dynamics.netTorqueNm - 5) < 0.000001)

-- 2. Clutch
local clutch = ClutchModel.calculate(
    {
        frictionCoefficient = 0.3,
        clampForceN = 1000,
        meanFrictionRadiusM = 0.04,
        frictionInterfaces = 2,
    },
    {
        engagement = 0.5,
        conditionFactor = 1,
        requestedTorqueNm = 20,
        engineRPM = 3000,
        gearboxInputRPM = 2500,
    }
)

assert(math.abs(clutch.capacityNm - 12) < 0.000001)
assert(clutch.torqueLimited)

-- 3. Torque curve interpolation
local testCurve = {
    { rpm = 1000, torqueNm = 3 },
    { rpm = 2000, torqueNm = 5 },
    { rpm = 3000, torqueNm = 4 },
    { rpm = 4000, torqueNm = 0 },
}

TorqueCurve.validate(testCurve)

assert(math.abs(TorqueCurve.evaluate(testCurve, 1500) - 4) < 0.000001)
assert(math.abs(TorqueCurve.evaluate(testCurve, 3500) - 2) < 0.000001)
assert(TorqueCurve.evaluate(testCurve, 500) == 0)

-- 4. Integrated synthetic engine
local engine = EngineModel.new({
    closedThrottleTorqueCurve = {
        { rpm = 400, torqueNm = 0.1 },
        { rpm = 600, torqueNm = 0.35 },
        { rpm = 800, torqueNm = 0.35 },
        { rpm = 1000, torqueNm = 0.2 },
        { rpm = 1200, torqueNm = 0.1 },
        { rpm = 1400, torqueNm = 0 },
        { rpm = 4000, torqueNm = 0 },
    },

    fullLoadTorqueCurve = {
        { rpm = 500, torqueNm = 0.25 },
        { rpm = 1000, torqueNm = 3 },
        { rpm = 2000, torqueNm = 5 },
        { rpm = 3000, torqueNm = 4 },
        { rpm = 4000, torqueNm = 0 },
    },

    rotationalInertiaKgM2 = 0.008,
    frictionTorqueNm = 0.2,
    stallRPM = 400,
    startingRPM = 650,
    idleRPM = 1000,
    engineBrakingTorqueNm = 2,
    redlineRPM = 3800,
})

-- 5. Starter test
local starterState = {
    rpm = 0,
    running = false,
}

local starterStarted = false

for _ = 1, 60 do
    local result = engine.step(starterState, {
        throttle = 0,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 8,
        drivetrainTorqueNm = 0,
        deltaTimeSeconds = 1 / 60,
    })

    starterState = result.state
    starterStarted = starterStarted or result.started
end

assert(starterStarted, "Engine failed to start with starter torque")
assert(starterState.running, "Engine did not remain running")

-- 6. Push-start test: wheels drive the crankshaft.
local pushState = {
    rpm = 0,
    running = false,
}

local pushStarted = false

for _ = 1, 60 do
    local result = engine.step(pushState, {
        throttle = 0,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = -8,
        deltaTimeSeconds = 1 / 60,
    })

    pushState = result.state
    pushStarted = pushStarted or result.started
end

assert(pushStarted, "Engine failed to push-start")

-- 7. Throttle response
local throttleResult = engine.step(
    { rpm = 2000, running = true },
    {
        throttle = 0.5,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = 1,
        deltaTimeSeconds = 0.01,
    }
)

assert(throttleResult.combustionTorqueNm > 0)
assert(throttleResult.state.rpm > 2000)

-- 8. RPM limiter
local limiterResult = engine.step(
    { rpm = 3900, running = true },
    {
        throttle = 1,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = 0,
        deltaTimeSeconds = 0.01,
    }
)

assert(limiterResult.rpmLimiterActive)
assert(limiterResult.combustionTorqueNm == 0)

local overspeedState = { rpm = 3790, running = true }
for _ = 1, 120 do
    overspeedState = engine.step(overspeedState, {
        throttle = 1,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = 0,
        deltaTimeSeconds = 1 / 20,
    }).state
    assert(overspeedState.rpm <= 3800, "Engine exceeded its redline")
end

local releasedThrottleState = { rpm = 2500, running = true }
for _ = 1, 120 do
    releasedThrottleState = engine.step(releasedThrottleState, {
        throttle = 0,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = 0,
        deltaTimeSeconds = 1 / 60,
    }).state
end
assert(releasedThrottleState.running, "Engine stalled after throttle release")
assert(releasedThrottleState.rpm < 1500, "Engine failed to return toward idle")

local idleState = { rpm = 2500, running = true }
for _ = 1, 600 do
	idleState = engine.step(idleState, {
		throttle = 0,
		fuelAvailable = true,
		ignitionEnabled = true,
		starterTorqueNm = 0,
		drivetrainTorqueNm = 0,
		deltaTimeSeconds = 1 / 60,
	}).state
	assert(idleState.running, "Engine stalled while returning to idle")
end
assert(
	math.abs(idleState.rpm - 1000) < 20,
	"Engine did not maintain 1000 RPM after throttle release"
)

-- 9. Engine stall
local stallResult = engine.step(
    { rpm = 410, running = true },
    {
        throttle = 0,
        fuelAvailable = true,
        ignitionEnabled = true,
        starterTorqueNm = 0,
        drivetrainTorqueNm = 5,
        deltaTimeSeconds = 0.02,
    }
)

assert(stallResult.stalled)
assert(not stallResult.state.running)

print("[SovietBikeDay] Engine dynamics test passed.")
print("[SovietBikeDay] Clutch model test passed.")
print("[SovietBikeDay] Torque curve test passed.")
print("[SovietBikeDay] Starter test passed.")
print("[SovietBikeDay] Push-start test passed.")
print("[SovietBikeDay] Throttle response test passed.")
print("[SovietBikeDay] RPM limiter test passed.")
print("[SovietBikeDay] Engine stall test passed.")

local WorldBootstrap = require(script.World.WorldBootstrap)
WorldBootstrap.start()

require(script.Access).start()
require(script.Progression).start()
require(script.AdminMenu).start()

local DeltaRuntime = require(script.Vehicles.DeltaRuntime)
DeltaRuntime.start()
require(script.Market).start(DeltaRuntime.applyUsedState)
