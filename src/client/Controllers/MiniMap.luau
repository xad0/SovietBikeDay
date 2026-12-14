--!strict
-- North-up road map. Press N (or tap it) to switch between nearby roads and the whole district.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local RoadNetworkData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("RoadNetworkData"))

local MiniMap = {}

local WORLD_SIZE = 10240
local SMALL = { size = 180, studs = 1400 }
local LARGE = { size = 460, studs = WORLD_SIZE }

function MiniMap.start()
	local player = Players.LocalPlayer
	local touch = UserInputService.TouchEnabled
	local gui = Theme.screen("MiniMap", 3)
	local border = Theme.panelFrame({}, gui)
	local view = Theme.make("CanvasGroup", {
		Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10),
		BackgroundColor3 = Color3.fromRGB(70, 82, 56), BorderSizePixel = 0,
	}, border)
	Theme.round(view, 7)
	local sheet = Theme.make("Frame", { BackgroundTransparency = 1 }, view)
	local arrow = Theme.text({
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), Text = "▲",
		TextSize = 18, TextColor3 = Theme.red, TextStrokeTransparency = 0, TextStrokeColor3 = Theme.cream, ZIndex = 3,
	}, view)
	Theme.text({
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(20, 16), Text = "N", Font = Enum.Font.GothamBlack, ZIndex = 4,
	}, view)
	local toggle = Theme.make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 }, border)

	local large = false
	local pixelsPerStud = 0

	-- World (x, z) as a position on the sheet; north (-Z) is up.
	local function toSheet(x: number, z: number): UDim2
		return UDim2.fromScale(0.5 + x / WORLD_SIZE, 0.5 + z / WORLD_SIZE)
	end

	-- Faint kilometre grid, so distances can be judged on the large map.
	for step = -4, 4 do
		local at = step * 1000
		Theme.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0), Position = toSheet(at, -WORLD_SIZE / 2), Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = Color3.fromRGB(96, 110, 78), BorderSizePixel = 0,
		}, sheet)
		Theme.make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = toSheet(-WORLD_SIZE / 2, at), Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(96, 110, 78), BorderSizePixel = 0,
		}, sheet)
	end

	-- Landmarks the server announces with workspace attributes: your home and the parts shop.
	local function landmark(attribute: string, letter: string, color: Color3)
		local marker = Theme.text({
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), Text = letter, TextSize = 11,
			Font = Enum.Font.GothamBlack, TextColor3 = Theme.panel, Visible = false, ZIndex = 2,
		}, sheet)
		marker.BackgroundTransparency = 0
		marker.BackgroundColor3 = color
		Theme.round(marker, 8)
		local function place()
			local value = workspace:GetAttribute(attribute)
			if typeof(value) == "Vector3" then
				marker.Position = toSheet(value.X, value.Z)
				marker.Visible = true
			end
		end
		workspace:GetAttributeChangedSignal(attribute):Connect(place)
		place()
	end
	landmark("HomePosition", "H", Theme.amber)
	landmark("ShopPosition", "S", Theme.green)
	landmark("MarketPosition", "M", Theme.red)
	landmark("SellSpotPosition", "$", Color3.fromRGB(120, 170, 220))
	local title = Theme.text({
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -4), Size = UDim2.fromOffset(220, 14), TextSize = 10,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, ZIndex = 4,
		Text = "H home · S parts shop · M bike market · $ sell spot · N to close",
	}, view)

	local roads: { { frame: Frame, studs: number, width: number } } = {}
	for id, road in pairs(RoadNetworkData.getAllRoads()) do
		for segment = 1, #road.points - 1 do
			local previous = RoadNetworkData.evaluateSegment(id, segment, 0)
			for step = 1, 4 do
				local point = RoadNetworkData.evaluateSegment(id, segment, step / 4)
				local delta = point - previous
				local middle = (point + previous) / 2
				local frame = Theme.make("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = toSheet(middle.X, middle.Z),
					Rotation = math.deg(math.atan2(delta.Z, delta.X)), BorderSizePixel = 0,
					BackgroundColor3 = if road.class == "gravel" or road.class == "dirt_track" then Color3.fromRGB(190, 170, 128) else Theme.cream,
				}, sheet)
				table.insert(roads, { frame = frame, studs = Vector2.new(delta.X, delta.Z).Magnitude, width = road.width })
				previous = point
			end
		end
	end

	local function layout()
		local mode = if large then LARGE else SMALL
		title.Visible = large
		local size = if touch and not large then mode.size * 0.7 else mode.size
		border.Size = UDim2.fromOffset(size, size)
		if large then
			border.AnchorPoint = Vector2.new(0.5, 0.5)
			border.Position = UDim2.fromScale(0.5, 0.5)
		else
			-- Top right, clear of the controls card (bottom left) and the dashboard (bottom right).
			border.AnchorPoint = Vector2.new(1, 0)
			border.Position = UDim2.new(1, -14, 0, if touch then 150 else 14)
		end
		pixelsPerStud = (size - 10) / mode.studs
		sheet.Size = UDim2.fromOffset(WORLD_SIZE * pixelsPerStud, WORLD_SIZE * pixelsPerStud)
		for _, road in ipairs(roads) do
			road.frame.Size = UDim2.fromOffset(road.studs * pixelsPerStud + 1.5, math.max(2, road.width * pixelsPerStud))
		end
	end
	layout()

	local function flip()
		large = not large
		layout()
	end
	toggle.Activated:Connect(flip)
	ContextActionService:BindAction("ToggleMap", function(_, state)
		if state == Enum.UserInputState.Begin then
			flip()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.N)

	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local position = root.Position
		local look = root.CFrame.LookVector
		-- A rider faces the front of the vehicle, so the character heading is the travel heading.
		arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		local half = (border.Size.X.Offset - 10) / 2
		local x, y = position.X * pixelsPerStud, position.Z * pixelsPerStud
		local full = WORLD_SIZE * pixelsPerStud / 2
		if large then
			sheet.Position = UDim2.fromOffset(half - full, half - full)
			arrow.Position = UDim2.fromOffset(half + x, half + y)
		else
			sheet.Position = UDim2.fromOffset(half - full - x, half - full - y)
			arrow.Position = UDim2.fromOffset(half, half)
		end
	end)
end

return table.freeze(MiniMap)
