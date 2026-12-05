--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

require(script:WaitForChild("Controllers"):WaitForChild("RiderPose")).start()

local player = Players.LocalPlayer
local controlRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DeltaControl") :: RemoteEvent
local currentSeat: VehicleSeat? = nil
local throttle = 0
local steer = 0
local clutch = false
local nextSend = 0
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
local hud = Hud.create(function(action: string)
	if currentSeat then
		controlRemote:FireServer(action)
	end
end)
require(Controllers:WaitForChild("GarageMenu")).start()
require(Controllers:WaitForChild("MiniMap")).start()

local function handleAction(actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if not currentSeat or inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if actionName == "DeltaAuto" then
		controlRemote:FireServer("auto")
	elseif actionName == "DeltaEngine" then
		controlRemote:FireServer("engine")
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
		"DeltaThrottle", "DeltaBrake", "DeltaSteerLeft", "DeltaSteerRight", "DeltaClutch",
	}) do
		ContextActionService:UnbindAction(actionName)
	end
	table.clear(heldActions)
	clutch = false
end

local function updateSeat()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	currentSeat = if seat and seat:IsA("VehicleSeat") and seat.Name == "RiderSeat" then seat else nil
	local seatedModel = currentSeat and currentSeat:FindFirstAncestorOfClass("Model")
	hud.setVehicle(seatedModel)
	unbindControls()
	if currentSeat then
		-- Seven is the documented maximum number of ContextActionService touch buttons.
		-- Engine and exit use the custom touch bar above so all driving controls remain available.
		ContextActionService:BindAction("DeltaAuto", handleAction, false, Enum.KeyCode.G, Enum.KeyCode.DPadUp)
		ContextActionService:BindAction("DeltaEngine", handleAction, false, Enum.KeyCode.F, Enum.KeyCode.ButtonStart)
		ContextActionService:BindAction("DeltaDismount", handleAction, false, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)
		ContextActionService:BindAction("DeltaShiftUp", handleAction, true, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
		ContextActionService:BindAction("DeltaShiftDown", handleAction, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
		ContextActionService:BindAction("DeltaThrottle", handleDriveAction, true, Enum.KeyCode.W, Enum.KeyCode.ButtonR2)
		ContextActionService:BindAction("DeltaBrake", handleDriveAction, true, Enum.KeyCode.S, Enum.KeyCode.ButtonL2)
		ContextActionService:BindAction("DeltaSteerLeft", handleDriveAction, true, Enum.KeyCode.A, Enum.KeyCode.DPadLeft)
		ContextActionService:BindAction("DeltaSteerRight", handleDriveAction, true, Enum.KeyCode.D, Enum.KeyCode.DPadRight)
		ContextActionService:BindAction("DeltaClutch", handleClutchAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL1)
		ContextActionService:SetTitle("DeltaThrottle", "Throttle")
		ContextActionService:SetTitle("DeltaBrake", "Reverse / Brake")
		ContextActionService:SetTitle("DeltaSteerLeft", "Left")
		ContextActionService:SetTitle("DeltaSteerRight", "Right")
		ContextActionService:SetTitle("DeltaClutch", "Clutch")
		ContextActionService:SetTitle("DeltaEngine", "Engine")
		ContextActionService:SetTitle("DeltaDismount", "Dismount")
		ContextActionService:SetTitle("DeltaShiftUp", "Gear +")
		ContextActionService:SetTitle("DeltaShiftDown", "Gear −")
		ContextActionService:SetDescription("DeltaThrottle", "Hold to accelerate")
		ContextActionService:SetDescription("DeltaBrake", "Hold to brake or reverse")
		ContextActionService:SetDescription("DeltaSteerLeft", "Hold to steer left")
		ContextActionService:SetDescription("DeltaSteerRight", "Hold to steer right")
		ContextActionService:SetDescription("DeltaClutch", "Hold while changing gear")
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

RunService.RenderStepped:Connect(function()
	if not currentSeat then return end
	hud.update()
	throttle = (if heldActions.DeltaThrottle then 1 else 0)
		- (if heldActions.DeltaBrake then 1 else 0)
	steer = (if heldActions.DeltaSteerRight then 1 else 0)
		- (if heldActions.DeltaSteerLeft then 1 else 0)
	if os.clock() >= nextSend then
		nextSend = os.clock() + 0.05
		controlRemote:FireServer("input", {
			throttle = throttle,
			steer = steer,
			clutch = clutch,
		})
	end
end)
