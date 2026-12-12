--!strict
-- Gives the market's villagers a little life: they breathe, shift their weight and glance around.
-- This runs only on this screen (nothing is sent to the server) and only for people near the camera.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Villagers = {}

local TAG = "Villager"
local NEAR = 90 -- studs from the camera

type Person = { base: CFrame, phase: number }

function Villagers.start()
	local people: { [Model]: Person } = {}

	local function add(instance: Instance)
		if instance:IsA("Model") then
			people[instance] = { base = instance:GetPivot(), phase = (instance:GetAttribute("Phase") :: number?) or 0 }
		end
	end
	local function remove(instance: Instance)
		if instance:IsA("Model") then
			people[instance] = nil
		end
	end
	for _, instance in ipairs(CollectionService:GetTagged(TAG)) do
		add(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)

	local elapsed = 0
	local lastModel: { [Model]: boolean } = {}
	RunService.Heartbeat:Connect(function(deltaTime)
		elapsed += deltaTime
		local camera = Workspace.CurrentCamera
		if not camera or next(people) == nil then
			return
		end
		local origin = camera.CFrame.Position
		for model, person in pairs(people) do
			if model.Parent == nil then
				people[model] = nil
			elseif (person.base.Position - origin).Magnitude < NEAR then
				local t = elapsed + person.phase
				local bob = math.sin(t * 1.7) * 0.07
				local sway = math.sin(t * 0.9) * 0.02
				local look = math.sin(t * 0.35) * 0.32 + math.sin(t * 0.83) * 0.12
				model:PivotTo(person.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, look, sway))
				lastModel[model] = true
			elseif lastModel[model] then
				-- Back to the resting pose once out of range, so it does not freeze mid-turn
				model:PivotTo(person.base)
				lastModel[model] = nil
			end
		end
	end)
end

return table.freeze(Villagers)
