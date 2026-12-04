--!strict

export type Point = {
    rpm: number,
    torqueNm: number,
}

local TorqueCurve = {}

local function isFinite(value: number): boolean
    return value == value
        and value ~= math.huge
        and value ~= -math.huge
end

function TorqueCurve.validate(points: {Point})
    assert(#points >= 2, "Torque curve requires at least two points")

    local previousRPM = -math.huge

    for _, point in ipairs(points) do
        assert(isFinite(point.rpm) and point.rpm >= 0,
            "Invalid curve RPM")

        assert(isFinite(point.torqueNm) and point.torqueNm >= 0,
            "Invalid combustion torque")

        assert(point.rpm > previousRPM,
            "Curve RPM points must be strictly increasing")

        previousRPM = point.rpm
    end
end

function TorqueCurve.evaluate(points: {Point}, rpm: number): number
    assert(isFinite(rpm) and rpm >= 0, "Invalid requested RPM")

    if rpm < points[1].rpm or rpm > points[#points].rpm then
        return 0
    end

    for i = 1, #points - 1 do
        local lower = points[i]
        local upper = points[i + 1]

        if rpm <= upper.rpm then
            local t = (rpm - lower.rpm) / (upper.rpm - lower.rpm)

            return lower.torqueNm
                + (upper.torqueNm - lower.torqueNm) * t
        end
    end

    return points[#points].torqueNm
end

return table.freeze(TorqueCurve)