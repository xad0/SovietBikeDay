--!strict

export type EngineState = {
    rpm: number,
}

export type StepInput = {
    rotationalInertiaKgM2: number,
    engineTorqueNm: number,
    frictionTorqueNm: number,
    drivetrainTorqueNm: number,
    deltaTimeSeconds: number,
}

export type StepResult = {
    state: EngineState,
    netTorqueNm: number,
    angularAccelerationRadPerSecondSquared: number,
}

local EngineDynamics = {}

local function isFinite(value: number): boolean
    return value == value
        and value ~= math.huge
        and value ~= -math.huge
end

function EngineDynamics.step(
    state: EngineState,
    input: StepInput
): StepResult
    assert(isFinite(state.rpm) and state.rpm >= 0, "Invalid engine RPM")
    assert(input.rotationalInertiaKgM2 > 0, "Invalid rotational inertia")
    assert(input.deltaTimeSeconds > 0, "Invalid delta time")

    assert(isFinite(input.engineTorqueNm), "Invalid engine torque")
    assert(isFinite(input.frictionTorqueNm) and input.frictionTorqueNm >= 0,
        "Invalid friction torque")
    assert(isFinite(input.drivetrainTorqueNm), "Invalid drivetrain torque")

    -- Positive drivetrain torque resists engine rotation.
    -- Negative drivetrain torque drives the crankshaft through the wheels.
    local netTorque =
        input.engineTorqueNm
        - input.frictionTorqueNm
        - input.drivetrainTorqueNm

    local angularAcceleration =
        netTorque / input.rotationalInertiaKgM2

    local currentSpeed = state.rpm * (2 * math.pi / 60)

    local nextSpeed = math.max(
        0,
        currentSpeed + angularAcceleration * input.deltaTimeSeconds
    )

    return {
        state = {
            rpm = nextSpeed * (60 / (2 * math.pi)),
        },
        netTorqueNm = netTorque,
        angularAccelerationRadPerSecondSquared = angularAcceleration,
    }
end

return table.freeze(EngineDynamics)