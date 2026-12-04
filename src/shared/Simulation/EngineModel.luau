--!strict

local EngineDynamics = require(script.Parent.EngineDynamics)
local TorqueCurve = require(script.Parent.TorqueCurve)

export type Specification = {
    closedThrottleTorqueCurve: {{ rpm: number, torqueNm: number }},
    fullLoadTorqueCurve: {{ rpm: number, torqueNm: number }},
    rotationalInertiaKgM2: number,
    frictionTorqueNm: number,
    stallRPM: number,
    startingRPM: number,
    idleRPM: number?,
    engineBrakingTorqueNm: number?,
    redlineRPM: number,
}

export type State = {
    rpm: number,
    running: boolean,
}

export type Input = {
    throttle: number,
    fuelAvailable: boolean,
    ignitionEnabled: boolean,
    starterTorqueNm: number,
    drivetrainTorqueNm: number,
    deltaTimeSeconds: number,
}

export type Result = {
    state: State,
    combustionTorqueNm: number,
    starterTorqueNm: number,
    engineTorqueNm: number,
    netTorqueNm: number,
    rpmLimiterActive: boolean,
    started: boolean,
    stalled: boolean,
}

local EngineModel = {}

local function isFinite(value: number): boolean
    return value == value
        and value ~= math.huge
        and value ~= -math.huge
end

function EngineModel.new(specification: Specification)
    assert(
        isFinite(specification.rotationalInertiaKgM2)
            and specification.rotationalInertiaKgM2 > 0,
        "Invalid engine inertia"
    )

    assert(
        isFinite(specification.frictionTorqueNm)
            and specification.frictionTorqueNm >= 0,
        "Invalid engine friction"
    )

    assert(specification.stallRPM >= 0, "Invalid stall RPM")
    assert(specification.startingRPM > specification.stallRPM,
        "Starting RPM must exceed stall RPM")
    local idleRPM = specification.idleRPM or specification.startingRPM
    local engineBrakingTorqueNm = specification.engineBrakingTorqueNm or 0
    assert(isFinite(idleRPM) and idleRPM >= specification.stallRPM,
        "Invalid idle RPM")
    assert(isFinite(engineBrakingTorqueNm) and engineBrakingTorqueNm >= 0,
        "Invalid engine braking torque")
    assert(specification.redlineRPM > specification.startingRPM,
        "Redline must exceed starting RPM")
    assert(specification.redlineRPM > idleRPM,
        "Redline must exceed idle RPM")

    TorqueCurve.validate(specification.closedThrottleTorqueCurve)
    TorqueCurve.validate(specification.fullLoadTorqueCurve)

    local function step(state: State, input: Input): Result
        assert(isFinite(state.rpm) and state.rpm >= 0, "Invalid engine state")
        assert(type(state.running) == "boolean", "Invalid running state")

        assert(isFinite(input.throttle)
            and input.throttle >= 0
            and input.throttle <= 1,
            "Throttle must be between 0 and 1")

        assert(isFinite(input.starterTorqueNm)
            and input.starterTorqueNm >= 0,
            "Starter torque must be non-negative")

        assert(isFinite(input.drivetrainTorqueNm),
            "Invalid drivetrain torque")

        assert(isFinite(input.deltaTimeSeconds)
            and input.deltaTimeSeconds > 0,
            "Invalid delta time")

        local combustionTorque = 0
        local starterTorque = 0

        local limiterActive = state.rpm >= specification.redlineRPM

        if state.running then
            if input.fuelAvailable
                and input.ignitionEnabled
                and not limiterActive then

                local closedTorque = TorqueCurve.evaluate(
                    specification.closedThrottleTorqueCurve,
                    state.rpm
                )

                local fullLoadTorque = TorqueCurve.evaluate(
                    specification.fullLoadTorqueCurve,
                    state.rpm
                )

                -- Initial approximation between closed-throttle
                -- and full-load torque curves.
                combustionTorque =
                    closedTorque
                    + (fullLoadTorque - closedTorque) * input.throttle
            end
        else
            starterTorque = input.starterTorqueNm
        end

        local engineTorque = combustionTorque + starterTorque

        local engineBrakingTorque = if state.running
            then engineBrakingTorqueNm
                * (1 - input.throttle)
                * math.clamp(
                    (state.rpm - idleRPM)
                        / (specification.redlineRPM - idleRPM),
                    0,
                    1
                )
            else 0
        local dynamics = EngineDynamics.step(
            { rpm = state.rpm },
            {
                rotationalInertiaKgM2 =
                    specification.rotationalInertiaKgM2,

                engineTorqueNm = engineTorque,
                frictionTorqueNm =
                    specification.frictionTorqueNm + engineBrakingTorque,
                drivetrainTorqueNm = input.drivetrainTorqueNm,
                deltaTimeSeconds = input.deltaTimeSeconds,
            }
        )
        local nextRPM = math.min(dynamics.state.rpm, specification.redlineRPM)

        local nextRunning = state.running
        local started = false
        local stalled = false

        if state.running then
            if nextRPM < specification.stallRPM then
                nextRunning = false
                stalled = true
            end
        elseif input.fuelAvailable
            and input.ignitionEnabled
            and nextRPM >= specification.startingRPM then

            nextRunning = true
            started = true
        end

        return {
            state = {
                rpm = nextRPM,
                running = nextRunning,
            },
            combustionTorqueNm = combustionTorque,
            starterTorqueNm = starterTorque,
            engineTorqueNm = engineTorque,
            netTorqueNm = dynamics.netTorqueNm,
            rpmLimiterActive = limiterActive,
            started = started,
            stalled = stalled,
        }
    end

    return table.freeze({
        step = step,
    })
end

return table.freeze(EngineModel)