--!strict

local Units = {} :: {
    RPM_TO_RAD_PER_SECOND: number,
    RAD_PER_SECOND_TO_RPM: number,
    rpmToRadiansPerSecond: (number) -> number,
    radiansPerSecondToRPM: (number) -> number,
}

local TAU = 2 * math.pi

Units.RPM_TO_RAD_PER_SECOND = TAU / 60
Units.RAD_PER_SECOND_TO_RPM = 60 / TAU

function Units.rpmToRadiansPerSecond(rpm: number): number
    return rpm * Units.RPM_TO_RAD_PER_SECOND
end

function Units.radiansPerSecondToRPM(radPerSecond: number): number
    return radPerSecond * Units.RAD_PER_SECOND_TO_RPM
end

return table.freeze(Units)
