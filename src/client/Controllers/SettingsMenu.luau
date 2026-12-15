--!strict
-- Basic settings: volume sliders, field of view and a controls reminder.
-- Opens with the SETTINGS button (bottom left) or the P key. Settings last for the session.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local Sounds = require(script.Parent.Sounds)

local SettingsMenu = {}

local CONTROLS = {
	"W / S  throttle and brake       A / D  steer",
	"I  ignition     T  fuel tap     C  choke (cold engine)",
	"F  kickstart    Shift  clutch",
	"E / Q  shift up and down        G  automatic (where fitted)",
	"Space  get off      M  garage menu      R  bike lift",
	"P  this menu",
}

local function slider(parent: Instance, y: number, title: string, start: number, min: number, max: number, format: (number) -> string, onChange: (number) -> ())
	Theme.text({
		Position = UDim2.fromOffset(18, y), Size = UDim2.fromOffset(130, 24), Text = title, TextSize = 14,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	local track = Theme.panelFrame({
		Position = UDim2.fromOffset(150, y + 8), Size = UDim2.fromOffset(190, 8), BackgroundColor3 = Theme.raised, Active = true,
	}, parent)
	local fill = Theme.make("Frame", { BackgroundColor3 = Theme.amber, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)
	Theme.round(fill, 4)
	local value = Theme.text({
		Position = UDim2.fromOffset(352, y), Size = UDim2.fromOffset(60, 24), TextSize = 13, TextColor3 = Theme.amber,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, parent)

	local function set(amount: number)
		local fraction = math.clamp((amount - min) / (max - min), 0, 1)
		fill.Size = UDim2.fromScale(fraction, 1)
		value.Text = format(amount)
	end
	set(start)

	local dragging = false
	local function drag(positionX: number)
		local width = track.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local fraction = math.clamp((positionX - track.AbsolutePosition.X) / width, 0, 1)
		local amount = min + (max - min) * fraction
		set(amount)
		onChange(amount)
	end
	track.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			drag(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			drag(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

function SettingsMenu.start()
	local gui = Theme.screen("Settings", 7)
	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(430, 420), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 470, 460)

	Theme.text({
		Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(250, 30), Text = "SETTINGS",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -52, 0, 10), Size = UDim2.fromOffset(38, 32), Text = "X" }, window)

	local function percent(value: number): string
		return `{math.floor(value * 100 + 0.5)}%`
	end
	Theme.text({
		Position = UDim2.fromOffset(18, 52), Size = UDim2.fromOffset(200, 16), Text = "SOUND", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	slider(window, 72, "Master", 1, 0, 1, percent, function(v) Sounds.setVolume("Master", v) end)
	slider(window, 104, "Engines", 1, 0, 1, percent, function(v) Sounds.setVolume("Engines", v) end)
	slider(window, 136, "Effects", 1, 0, 1, percent, function(v) Sounds.setVolume("Effects", v) end)
	slider(window, 168, "Ambience", 1, 0, 1, percent, function(v) Sounds.setVolume("Ambience", v) end)

	Theme.text({
		Position = UDim2.fromOffset(18, 208), Size = UDim2.fromOffset(200, 16), Text = "CAMERA", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local camera = workspace.CurrentCamera
	local fov = 70
	slider(window, 228, "Field of view", 70, 60, 100, function(v) return `{math.floor(v + 0.5)}°` end, function(v)
		fov = math.floor(v + 0.5)
		local current = workspace.CurrentCamera
		if current then
			current.FieldOfView = fov
		end
	end)
	-- A new camera (after respawn) starts at the default, so keep applying the chosen value.
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		camera = workspace.CurrentCamera
		if camera then
			camera.FieldOfView = fov
		end
	end)

	local units = Theme.button({ Position = UDim2.fromOffset(250, 206), Size = UDim2.fromOffset(160, 24), Text = "SPEED: KM/H", TextSize = 11 }, window)
	units.Activated:Connect(function()
		local player = Players.LocalPlayer
		local mph = player:GetAttribute("UseMph") ~= true
		player:SetAttribute("UseMph", mph)
		units.Text = if mph then "SPEED: MPH" else "SPEED: KM/H"
	end)

	local sharp = true
	local textures = Theme.button({ Position = UDim2.fromOffset(250, 252), Size = UDim2.fromOffset(160, 20), Text = "TEXTURES: SHARP", TextSize = 11 }, window)
	textures.Activated:Connect(function()
		local ok, failure = pcall(function()
			local ReplicatedStorage = game:GetService("ReplicatedStorage")
			require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Visuals"):WaitForChild("MaterialDetail")).apply(not sharp)
		end)
		if ok then
			sharp = not sharp
			textures.Text = if sharp then "TEXTURES: SHARP" else "TEXTURES: DEFAULT"
		else
			warn("[Settings] Textures: " .. tostring(failure))
		end
	end)

	Theme.text({
		Position = UDim2.fromOffset(18, 274), Size = UDim2.fromOffset(200, 16), Text = "CONTROLS", TextSize = 11,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	Theme.text({
		Position = UDim2.fromOffset(18, 292), Size = UDim2.fromOffset(394, 112), Text = table.concat(CONTROLS, "\n"), TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Theme.cream,
	}, window)

	local function toggle()
		window.Visible = not window.Visible
	end
	close.Activated:Connect(function()
		window.Visible = false
	end)

	local opener = Theme.button({
		Position = if UserInputService.TouchEnabled then UDim2.new(1, -108, 0, 12) else UDim2.new(0, 12, 1, -44), Size = UDim2.fromOffset(96, 30), Text = "SETTINGS  (P)", TextSize = 11,
		BackgroundColor3 = Theme.panel,
	}, gui)
	opener.Activated:Connect(toggle)
	ContextActionService:BindAction("ToggleSettings", function(_, state)
		if state == Enum.UserInputState.Begin then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.P)
end

return table.freeze(SettingsMenu)
