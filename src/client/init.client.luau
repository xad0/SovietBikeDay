--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

require(script:WaitForChild("Controllers"):WaitForChild("RiderPose")).start()

-- Hide Roblox's own hotbar, health bar and player list; the game draws its own interface.
local StarterGui = game:GetService("StarterGui")
for _, kind in ipairs({ Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu }) do
	StarterGui:SetCoreGuiEnabled(kind, false)
end

local player = Players.LocalPlayer
local controlRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DeltaControl") :: RemoteEvent
local currentSeat: VehicleSeat? = nil
local throttle = 0
local steer = 0
local clutch = false
local nextSend = 0
local lastSentAt = 0
local sentThrottle, sentSteer, sentClutch, sentWheelie = 0, 0, false, false
local wheelie = false
-- The handlebars follow the keys at once on this screen, ahead of the server's copy arriving.
local visualSteer = 0
local steeringJoint: Motor6D? = nil
local steeringBase = CFrame.identity
local MAX_STEER_DEGREES = 28
local heldActions: { [string]: boolean } = {}
local seatChangedConnection: RBXScriptConnection? = nil

local function handleDriveAction(actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		heldActions[actionName] = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		heldActions[actionName] = false
	end
	return if currentSeat then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function handleWheelieAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		wheelie = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		wheelie = false
	end
	return if currentSeat then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local function handleClutchAction(_actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		clutch = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		clutch = false
	end
	return if currentSeat then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
end

local Controllers = script:WaitForChild("Controllers")
local Hud = require(Controllers:WaitForChild("Hud"))
local hud = Hud.create()
-- Optional controllers start one by one, so an error in one (say, sounds) cannot stop the others from loading.
local function startSafely(name: string)
	local ok, failure = pcall(function()
		require(Controllers:WaitForChild(name)).start()
	end)
	if not ok then
		warn(`[Client] {name} failed to start: {failure}`)
	end
end
local shop = require(Controllers:WaitForChild("ShopMenu")).start()
require(Controllers:WaitForChild("GarageMenu")).start(shop.open)
require(Controllers:WaitForChild("WorkbenchMenu")).start(shop.open)
startSafely("Wallet")
-- The market menu waits for the server's remote; run it on its own so a slow or failed market can never hold up the rest of the client.
task.spawn(function()
	local ok, failure = pcall(function()
		require(Controllers:WaitForChild("MarketMenu")).start()
	end)
	if not ok then
		warn("[Client] Market menu failed: " .. tostring(failure))
	end
end)
startSafely("AdminMenu")
startSafely("MiniMap")
startSafely("Sounds")
startSafely("SettingsMenu")
startSafely("WeatherFX")
startSafely("Villagers")
-- Sharper material textures (they can be switched off in the settings menu)
task.spawn(function()
	local ok, failure = pcall(function()
		local detail = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Visuals"):WaitForChild("MaterialDetail")
		require(detail).apply(true)
	end)
	if not ok then
		warn("[Client] Sharper textures failed: " .. tostring(failure))
	end
end)

local function handleAction(actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if not currentSeat or inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if actionName == "DeltaAuto" then
		controlRemote:FireServer("auto")
	elseif actionName == "DeltaEngine" then
		controlRemote:FireServer("engine")
	elseif actionName == "DeltaIgnition" then
		controlRemote:FireServer("ignition")
	elseif actionName == "DeltaFuel" then
		controlRemote:FireServer("fuel")
	elseif actionName == "DeltaReserve" then
		controlRemote:FireServer("reserve")
	elseif actionName == "DeltaChoke" then
		controlRemote:FireServer("choke")
	elseif actionName == "DeltaStand" then
		controlRemote:FireServer("stand")
	elseif actionName == "DeltaPlate" then
		controlRemote:FireServer("plate")
	elseif actionName == "DeltaPlug" then
		controlRemote:FireServer("plug")
	elseif actionName == "DeltaDismount" then
		controlRemote:FireServer("dismount")
	elseif actionName == "DeltaShiftUp" then
		controlRemote:FireServer("shift", {
			direction = 1,
			clutch = clutch,
		})
	elseif actionName == "DeltaShiftDown" then
		controlRemote:FireServer("shift", {
			direction = -1,
			clutch = clutch,
		})
	end
	return Enum.ContextActionResult.Sink
end

local function unbindControls()
	for _, actionName in ipairs({
		"DeltaAuto", "DeltaEngine", "DeltaDismount", "DeltaShiftUp", "DeltaShiftDown",
		"DeltaThrottle", "DeltaBrake", "DeltaSteerLeft", "DeltaSteerRight", "DeltaClutch", "DeltaWheelie",
		"DeltaIgnition", "DeltaFuel", "DeltaReserve", "DeltaChoke", "DeltaStand", "DeltaPlug", "DeltaPlate",
	}) do
		ContextActionService:UnbindAction(actionName)
	end
	table.clear(heldActions)
	clutch = false
	wheelie = false
end

local function updateSeat()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	currentSeat = if seat and seat:IsA("VehicleSeat") and seat.Name == "RiderSeat" then seat else nil
	local seatedModel = currentSeat and currentSeat:FindFirstAncestorOfClass("Model")
	hud.setVehicle(seatedModel)
	unbindControls()
	steeringJoint = if seatedModel then seatedModel:FindFirstChild("SteeringJoint", true) :: Motor6D? else nil
	if steeringJoint then
		steeringBase = (steeringJoint :: Motor6D).C0
	end
	visualSteer = 0
	if currentSeat then
		ContextActionService:BindAction("DeltaAuto", handleAction, false, Enum.KeyCode.G)
		ContextActionService:BindAction("DeltaEngine", handleAction, false, Enum.KeyCode.F)
		ContextActionService:BindAction("DeltaIgnition", handleAction, false, Enum.KeyCode.I)
		ContextActionService:BindAction("DeltaFuel", handleAction, false, Enum.KeyCode.T)
		ContextActionService:BindAction("DeltaReserve", handleAction, false, Enum.KeyCode.R)
		ContextActionService:BindAction("DeltaChoke", handleAction, false, Enum.KeyCode.C)
		ContextActionService:BindAction("DeltaStand", handleAction, false, Enum.KeyCode.B)
		ContextActionService:BindAction("DeltaPlug", handleAction, false, Enum.KeyCode.P)
		ContextActionService:BindAction("DeltaPlate", handleAction, false, Enum.KeyCode.L)
		ContextActionService:BindAction("DeltaDismount", handleAction, false, Enum.KeyCode.Space)
		ContextActionService:BindAction("DeltaShiftUp", handleAction, false, Enum.KeyCode.E)
		ContextActionService:BindAction("DeltaShiftDown", handleAction, false, Enum.KeyCode.Q)
		ContextActionService:BindAction("DeltaThrottle", handleDriveAction, false, Enum.KeyCode.W)
		ContextActionService:BindAction("DeltaBrake", handleDriveAction, false, Enum.KeyCode.S)
		ContextActionService:BindAction("DeltaSteerLeft", handleDriveAction, false, Enum.KeyCode.A)
		ContextActionService:BindAction("DeltaSteerRight", handleDriveAction, false, Enum.KeyCode.D)
		ContextActionService:BindAction("DeltaClutch", handleClutchAction, false, Enum.KeyCode.LeftShift)
		ContextActionService:BindAction("DeltaWheelie", handleWheelieAction, false, Enum.KeyCode.X)
	end
end

local function bindCharacter(character: Model)
	if seatChangedConnection then
		seatChangedConnection:Disconnect()
		seatChangedConnection = nil
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	seatChangedConnection = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(updateSeat)
	updateSeat()
end

if player.Character then bindCharacter(player.Character) end
player.CharacterAdded:Connect(bindCharacter)
player.CharacterRemoving:Connect(function()
	if seatChangedConnection then
		seatChangedConnection:Disconnect()
		seatChangedConnection = nil
	end
	currentSeat = nil
	hud.setVehicle(nil)
	unbindControls()
end)

RunService.RenderStepped:Connect(function(deltaTime)
	if not currentSeat then return end
	hud.update()
	throttle = (if heldActions.DeltaThrottle then 1 else 0)
		- (if heldActions.DeltaBrake then 1 else 0)
	-- Keys give full lock, a gamepad stick gives exactly as much as you push.
	local seatSpeed = math.abs(currentSeat.AssemblyLinearVelocity:Dot(currentSeat.CFrame.LookVector))
	local target = (if heldActions.DeltaSteerRight then 1 else 0) - (if heldActions.DeltaSteerLeft then 1 else 0)
	if target == 0 then
		for _, state in ipairs(game:GetService("UserInputService"):GetGamepadState(Enum.UserInputType.Gamepad1)) do
			if state.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(state.Position.X) > 0.12 then
				target = math.clamp((math.abs(state.Position.X) - 0.12) / 0.88, 0, 1) * math.sign(state.Position.X)
			end
		end
	end
	-- The bars move towards the target instead of jumping to it: a short tap is a small correction,
	-- holding the key is full lock in about a tenth of a second, and it is slower to turn in at speed.
	local ramp = 45
	local stepSize = ramp * deltaTime
	steer = if steer < target then math.min(steer + stepSize, target) else math.max(steer - stepSize, target)
	steer = math.floor(steer * 40 + 0.5) / 40 -- 40 steps each way keeps the network traffic small
	local joint = steeringJoint
	if joint and joint.Parent then
		-- Same speed fade as the server, so the prediction and the real handlebars agree.
		local lock = 1 - 0.4 * math.clamp(seatSpeed / 70, 0, 1)
		local wanted = steer * lock
		local rate = 45
		visualSteer += (wanted - visualSteer) * (1 - math.exp(-rate * deltaTime))
		joint.C0 = steeringBase * CFrame.Angles(0, -math.rad(visualSteer * MAX_STEER_DEGREES), 0)
	end
	-- Send the moment a control changes (no waiting for the next tick, which felt like steering lag),
	-- and repeat every 0.1 s so the server knows the keys are still held.
	local now = os.clock()
	if throttle ~= sentThrottle or steer ~= sentSteer or clutch ~= sentClutch or wheelie ~= sentWheelie or now >= nextSend then
		if now - lastSentAt >= 1 / 90 then
			lastSentAt = now
			nextSend = now + 0.1
			sentThrottle, sentSteer, sentClutch, sentWheelie = throttle, steer, clutch, wheelie
			controlRemote:FireServer("input", {
				throttle = throttle,
				steer = steer,
				clutch = clutch,
				wheelie = wheelie,
			})
		end
	end
end)
