--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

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

local gui = Instance.new("ScreenGui")
gui.Name = "DeltaRideHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Dashboard"
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -24, 1, -24)
panel.Size = UDim2.fromOffset(300, 112)
panel.BackgroundColor3 = Color3.fromRGB(25, 28, 25)
panel.BackgroundTransparency = 0.12
panel.Visible = false
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel
local label = Instance.new("TextLabel")
label.Name = "Readout"
label.BackgroundTransparency = 1
label.Position = UDim2.fromOffset(12, 7)
label.Size = UDim2.new(1, -24, 1, -14)
label.Font = Enum.Font.GothamMedium
label.TextColor3 = Color3.fromRGB(232, 225, 202)
label.TextSize = 15
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Center
label.TextWrapped = true
label.Parent = panel

local touchActionBar = Instance.new("Frame")
touchActionBar.Name = "TouchActions"
touchActionBar.AnchorPoint = Vector2.new(1, 0)
touchActionBar.Position = UDim2.new(1, -16, 0, 12)
touchActionBar.Size = UDim2.fromOffset(268, 46)
touchActionBar.BackgroundTransparency = 1
touchActionBar.Visible = false
touchActionBar.Parent = gui

local touchActionLayout = Instance.new("UIListLayout")
touchActionLayout.FillDirection = Enum.FillDirection.Horizontal
touchActionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
touchActionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
touchActionLayout.Padding = UDim.new(0, 8)
touchActionLayout.Parent = touchActionBar

local function makeTouchAction(name: string, title: string, action: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(84, 44)
	button.BackgroundColor3 = Color3.fromRGB(38, 43, 39)
	button.BackgroundTransparency = 0.08
	button.Text = title
	button.TextColor3 = Color3.fromRGB(245, 238, 216)
	button.TextSize = 14
	button.Font = Enum.Font.GothamMedium
	button.AutoButtonColor = true
	button.Parent = touchActionBar
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 8)
	buttonCorner.Parent = button
	button.Activated:Connect(function()
		if currentSeat then
			controlRemote:FireServer(action)
		end
	end)
	return button
end

makeTouchAction("EngineButton", "Engine", "engine")
makeTouchAction("DismountButton", "Exit", "dismount")
makeTouchAction("AutoButton", "Auto", "auto")

local function updateTouchLayout()
	local touchEnabled = UserInputService.TouchEnabled
	touchActionBar.Visible = touchEnabled and currentSeat ~= nil
	if touchEnabled then
		panel.AnchorPoint = Vector2.new(0, 0)
		panel.Position = UDim2.new(0, 16, 0, 12)
		panel.Size = UDim2.fromOffset(230, 96)
		label.TextSize = 12
		local camera = Workspace.CurrentCamera
		local narrowScreen = camera ~= nil and camera.ViewportSize.X < 520
		touchActionBar.Position = if narrowScreen
			then UDim2.new(1, -16, 0, 116)
			else UDim2.new(1, -16, 0, 12)
	else
		panel.AnchorPoint = Vector2.new(1, 1)
		panel.Position = UDim2.new(1, -24, 1, -24)
		panel.Size = UDim2.fromOffset(300, 112)
		label.TextSize = 15
	end
end

local viewportConnection: RBXScriptConnection? = nil
local function bindCameraViewport()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateTouchLayout)
	end
	updateTouchLayout()
end

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
bindCameraViewport()

local function getControlHints(): string
	if UserInputService.TouchEnabled
		and UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		return "Engine / Exit: top buttons\nThrottle · Reverse / Brake · Left / Right\nHold Clutch · Gear − / +"
	end
	return "F/Start Engine · Shift/L1 Clutch\nW/S or RT/LT · A/D or D-pad\nQ/X Down · E/Y Up · G Auto · Space/B Exit"
end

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
	panel.Visible = currentSeat ~= nil
	updateTouchLayout()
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
		local model = currentSeat:FindFirstAncestorOfClass("Model")
		label.Text = (if model then model.Name else "") .. "\n" .. getControlHints()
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
	panel.Visible = false
	touchActionBar.Visible = false
	unbindControls()
end)

RunService.RenderStepped:Connect(function()
	if not currentSeat then return end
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
		local model = currentSeat:FindFirstAncestorOfClass("Model")
		local running = model and model:GetAttribute("EngineRunning")
		local speed = model and model:GetAttribute("SpeedKmh") or 0
		local rpm = model and model:GetAttribute("EngineRPM") or 0
		local gear = model and model:GetAttribute("Gear") or 0
		local gearLabel = if gear == 0 then "N" else tostring(gear)
		if model and model:GetAttribute("AutoGears") then
			gearLabel ..= " AUTO"
		end
		label.Text = string.format(
			"%s  ·  GEAR %s\n%s  ·  %d km/h  ·  %d rpm\n%s",
			if model then model.Name else "",
			gearLabel,
			if running then "RUNNING" else "ENGINE OFF",
			speed :: number,
			rpm :: number,
			getControlHints()
		)
	end
end)
