--!strict
-- Spring-damper maths for the bike's suspension. No Roblox instances, so it can be tested alone.

export type Setup = {
	frequency: number, -- natural frequency of the sprung body, Hz
	damping: number, -- damping ratio: 1 never overshoots
	bumpTravel: number, -- wheel travel upwards, per unit of vehicle scale
	droopTravel: number, -- wheel travel downwards, per unit of vehicle scale
	divePerAcceleration: number, -- radians of nose dive per stud/s² of braking
}

local Suspension = {}

local SUBSTEP = 1 / 240

Suspension.setups = table.freeze({
	Mopeds = table.freeze({ frequency = 2.5, damping = 0.38, bumpTravel = 0.2, droopTravel = 0.16, divePerAcceleration = 0.0042 }),
	Motorcycles = table.freeze({ frequency = 2.15, damping = 0.45, bumpTravel = 0.25, droopTravel = 0.2, divePerAcceleration = 0.0034 }),
	Sidecars = table.freeze({ frequency = 1.9, damping = 0.52, bumpTravel = 0.23, droopTravel = 0.18, divePerAcceleration = 0.0018 }),
}) :: { [string]: Setup }

-- Moves a damped spring towards its target. targetVelocity is how fast the target itself moves.
function Suspension.step(
	position: number, velocity: number, target: number, targetVelocity: number,
	frequency: number, damping: number, deltaTime: number
): (number, number)
	local omega = 2 * math.pi * frequency
	local remaining = deltaTime
	while remaining > 1e-9 do
		local h = math.min(remaining, SUBSTEP)
		local acceleration = omega * omega * (target - position) - 2 * damping * omega * (velocity - targetVelocity)
		velocity += acceleration * h
		position += velocity * h
		target += targetVelocity * h
		remaining -= h
	end
	return position, velocity
end

return table.freeze(Suspension)
