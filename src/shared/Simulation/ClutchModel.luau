--!strict

local Units = require(script.Parent.Units)

export type Specification = {
    frictionCoefficient: number,
    clampForceN: number,
    meanFrictionRadiusM: number,
    frictionInterfaces: number,
}

export type OperatingPoint = {
    engagement: number,
    conditionFactor: number,
    requestedTorqueNm: number,
    engineRPM: number,
    gearboxInputRPM: number,
}

export type Result = {
    capacityNm: number,
    transmittedTorqueNm: number,
    torqueLimited: boolean,
    relativeSpeedRPM: number,
    slipPowerW: number,
}

local ClutchModel = {}

local function assertFinite(value: number, name: string)
    assert(
        value == value and value ~= math.huge and value ~= -math.huge,
        name .. " must be finite"
    )
end

function ClutchModel.calculate(
    specification: Specification,
    operatingPoint: OperatingPoint
): Result
    local mu = specification.frictionCoefficient
    local force = specification.clampForceN
    local radius = specification.meanFrictionRadiusM
    local interfaces = specification.frictionInterfaces

    assertFinite(mu, "Friction coefficient")
    assertFinite(force, "Clamp force")
    assertFinite(radius, "Mean friction radius")
    assertFinite(interfaces, "Friction interfaces")

    assert(mu >= 0, "Friction coefficient cannot be negative")
    assert(force >= 0, "Clamp force cannot be negative")
    assert(radius > 0, "Mean friction radius must be positive")
    assert(interfaces >= 1 and interfaces == math.floor(interfaces),
        "Friction interfaces must be a positive integer")

    local engagement = operatingPoint.engagement
    local condition = operatingPoint.conditionFactor
    local requested = operatingPoint.requestedTorqueNm
    local engineRPM = operatingPoint.engineRPM
    local gearboxRPM = operatingPoint.gearboxInputRPM

    assertFinite(engagement, "Engagement")
    assertFinite(condition, "Condition factor")
    assertFinite(requested, "Requested torque")
    assertFinite(engineRPM, "Engine RPM")
    assertFinite(gearboxRPM, "Gearbox input RPM")

    assert(engagement >= 0 and engagement <= 1,
        "Engagement must be between 0 and 1")
    assert(condition >= 0 and condition <= 1,
        "Condition factor must be between 0 and 1")

    -- Simplified multi-surface friction clutch torque capacity.
    local capacity =
        mu * force * radius * interfaces * engagement * condition

    local transmitted = math.clamp(requested, -capacity, capacity)

    local relativeRPM = engineRPM - gearboxRPM
    local relativeAngularSpeed =
        relativeRPM * Units.RPM_TO_RAD_PER_SECOND

    -- Instantaneous mechanical power dissipated by clutch slip.
    local slipPower = math.abs(transmitted * relativeAngularSpeed)

    return {
        capacityNm = capacity,
        transmittedTorqueNm = transmitted,
        torqueLimited = math.abs(requested) > capacity,
        relativeSpeedRPM = relativeRPM,
        slipPowerW = slipPower,
    }
end

return table.freeze(ClutchModel)