--!strict
-- The vehicles of the first update. Names are the in-game fictional ones.
-- topSpeeds: km/h reached in each gear. acceleration: studs/s² in each gear.
-- category: the garage menu tab.

export type VehicleSpec = {
	id: string,
	name: string,
	scale: number,
	category: "Mopeds" | "Motorcycles" | "Sidecars",
	paint: Color3,
	trim: Color3,
	topSpeeds: { number },
	acceleration: { number },
	engine: "single" | "twin" | "boxer",
	exhausts: number,
	tank: Vector3,
	squareLamp: boolean,
	pedals: boolean,
	chromeFenders: boolean,
	sidecar: boolean,
}

local rgb = Color3.fromRGB
local mopedTank = Vector3.new(0.7, 0.4, 1.3)
local lightTank = Vector3.new(0.92, 0.46, 1.52)
local heavyTank = Vector3.new(1.08, 0.58, 1.65)

local mopedPull = { 13, 9 }
local lightPull = { 20, 15, 11, 8.5 }
local middlePull = { 24, 18, 13, 10 }

local function vehicle(
	id: string, name: string, scale: number, category: string, paint: Color3, trim: Color3,
	topSpeeds: { number }, acceleration: { number }, tank: Vector3, extra: { [string]: any }?
): VehicleSpec
	local spec: { [string]: any } = {
		id = id, name = name, scale = scale, category = category, paint = paint, trim = trim,
		topSpeeds = topSpeeds, acceleration = acceleration, tank = tank,
		engine = "single", exhausts = 1, squareLamp = false, pedals = false,
		chromeFenders = false, sidecar = false,
	}
	for key, value in pairs(extra or {}) do
		spec[key] = value
	end
	return (spec :: any) :: VehicleSpec
end

local VehicleRoster: { VehicleSpec } = {
	vehicle("Moped_Delta_50cc", "Delta RMR 24", 1.4, "Mopeds", rgb(132, 47, 42), rgb(91, 35, 33),
		{ 29, 49, 62 }, { 14, 10, 7.5 }, lightTank),
	vehicle("Ring_R13", "Ring R-13", 1.28, "Mopeds", rgb(170, 52, 40), rgb(225, 214, 180),
		{ 24, 40 }, mopedPull, mopedTank, { pedals = true }),
	vehicle("Ring_R22", "Ring R-22", 1.32, "Mopeds", rgb(58, 112, 104), rgb(220, 207, 169),
		{ 25, 42 }, mopedPull, mopedTank, { pedals = true }),
	vehicle("Vierh_V6", "Vierh V-6", 1.38, "Mopeds", rgb(72, 108, 62), rgb(190, 184, 160),
		{ 27, 50 }, mopedPull, mopedTank, { pedals = true, squareLamp = true }),
	vehicle("Karp_K2", "Karp K-2", 1.4, "Mopeds", rgb(196, 112, 34), rgb(214, 175, 48),
		{ 28, 52 }, mopedPull, lightTank),
	vehicle("Misk_M112", "Misk M-112", 1.52, "Motorcycles", rgb(48, 86, 138), rgb(34, 60, 98),
		{ 35, 55, 75, 92 }, lightPull, lightTank),
	vehicle("Kolhoz_K3M", "Kolhoz K-3M", 1.56, "Motorcycles", rgb(204, 160, 42), rgb(44, 74, 128),
		{ 36, 58, 80, 100 }, lightPull, lightTank),
	vehicle("Pish_Planeta3", "Pish Planeta-3", 1.66, "Motorcycles", rgb(44, 68, 116), rgb(28, 40, 70),
		{ 40, 64, 88, 108 }, middlePull, heavyTank),
	vehicle("Pish_Jupiter3", "Pish Jupiter-3", 1.66, "Motorcycles", rgb(70, 118, 160), rgb(40, 66, 98),
		{ 42, 68, 94, 118 }, middlePull, heavyTank, { engine = "twin", exhausts = 2 }),
	vehicle("Javo_634", "Javo 350 Type 634", 1.65, "Motorcycles", rgb(112, 24, 30), rgb(190, 192, 190),
		{ 43, 70, 97, 122 }, middlePull, heavyTank, { engine = "twin", exhausts = 2, chromeFenders = true }),
	vehicle("Yar_Y6736", "Yar Y-67/36", 1.72, "Sidecars", rgb(70, 86, 56), rgb(48, 60, 40),
		{ 32, 52, 74, 95 }, lightPull, heavyTank, { engine = "boxer", exhausts = 2, sidecar = true }),
	vehicle("Dipper_D16", "Dipper D-16", 1.72, "Sidecars", rgb(98, 96, 58), rgb(64, 62, 38),
		{ 34, 55, 78, 100 }, lightPull, heavyTank, { engine = "boxer", exhausts = 2, sidecar = true }),
}

return table.freeze(VehicleRoster)
