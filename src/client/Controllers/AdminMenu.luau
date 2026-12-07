--!strict
-- Money menu for the owner and the people they approve. Opens with K or the button under the garage.
-- Everything here is a request: the server decides whether it is allowed.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local AdminMenu = {}

local AMOUNTS = { 1000, 10000, 100000, 1000000 }

local function format(value: number): string
	local text = tostring(math.floor(value))
	local grouped = string.gsub(string.reverse(text), "(%d%d%d)", "%1,")
	local formatted = string.reverse(grouped)
	return (string.gsub(formatted, "^,", ""))
end

function AdminMenu.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AdminRubles") :: RemoteEvent
	local gui = Theme.screen("AdminMenu", 6)

	local openButton = Theme.button({
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.42, 58),
		Size = UDim2.fromOffset(104, 40), BackgroundColor3 = Theme.raised, Text = "MONEY  [K]", Visible = false,
	}, gui)
	Theme.outline(openButton, Theme.amber, 2)

	local window = Theme.panelFrame({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 330), Visible = false, Active = true,
	}, gui)
	Theme.fitScale(window, 380, 380)
	Theme.text({
		Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(200, 28), Text = "MONEY",
		Font = Enum.Font.GothamBlack, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = Theme.button({ Position = UDim2.new(1, -50, 0, 12), Size = UDim2.fromOffset(36, 30), Text = "X" }, window)
	local balance = Theme.text({
		Position = UDim2.fromOffset(18, 46), Size = UDim2.new(1, -36, 0, 24), TextColor3 = Theme.amber,
		Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)

	local status = Theme.text({
		Position = UDim2.new(0, 18, 1, -34), Size = UDim2.new(1, -36, 0, 22), TextSize = 12,
		TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left, Text = "Owner and approved players only.",
	}, window)

	for index, amount in ipairs(AMOUNTS) do
		local column = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local button = Theme.button({
			Position = UDim2.fromOffset(18 + column * 154, 82 + row * 46), Size = UDim2.fromOffset(146, 38),
			Text = "+" .. format(amount), BackgroundColor3 = Theme.raised, TextSize = 15,
		}, window)
		button.Activated:Connect(function()
			remote:FireServer("add", amount)
		end)
	end

	local box = Theme.make("TextBox", {
		Position = UDim2.fromOffset(18, 180), Size = UDim2.fromOffset(200, 36), BackgroundColor3 = Theme.raised,
		BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = Theme.cream,
		PlaceholderText = "Custom amount", PlaceholderColor3 = Theme.muted, Text = "", ClearTextOnFocus = false,
	}, window)
	Theme.round(box, 8)
	local give = Theme.button({
		Position = UDim2.fromOffset(226, 180), Size = UDim2.fromOffset(96, 36), Text = "Add", BackgroundColor3 = Theme.green, TextSize = 15,
	}, window)
	give.Activated:Connect(function()
		local value = tonumber((string.gsub(box.Text, "[,%s]", "")))
		if not value then
			status.Text = "Type a number first."
			return
		end
		remote:FireServer("add", value)
	end)

	local infinite = Theme.button({
		Position = UDim2.fromOffset(18, 228), Size = UDim2.new(1, -36, 0, 44), Text = "INFINITE RUBLES: OFF",
		BackgroundColor3 = Theme.red, TextSize = 16,
	}, window)
	infinite.Activated:Connect(function()
		remote:FireServer("infinite")
	end)

	remote.OnClientEvent:Connect(function(ok: boolean, message: string, infiniteOn: boolean?)
		status.Text = message
		status.TextColor3 = if ok then Theme.green else Theme.red
		if infiniteOn ~= nil then
			infinite.Text = if infiniteOn then "INFINITE RUBLES: ON" else "INFINITE RUBLES: OFF"
			infinite.BackgroundColor3 = if infiniteOn then Theme.green else Theme.red
		end
	end)

	local function refreshBalance()
		balance.Text = "Balance: " .. format((player:GetAttribute("Rubles") or 0) :: number) .. " rubles"
	end
	player:GetAttributeChangedSignal("Rubles"):Connect(refreshBalance)
	refreshBalance()

	local openTween: Tween? = nil
	local function setOpen(open: boolean)
		if open and player:GetAttribute("CanSpawnAny") ~= true then
			return
		end
		if openTween then
			openTween:Cancel()
		end
		if open then
			refreshBalance()
			window.Visible = true
			local scale = window:FindFirstChildOfClass("UIScale")
			if scale then
				local target = scale.Scale
				scale.Scale = target * 0.9
				openTween = TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target })
				openTween:Play()
			end
		else
			window.Visible = false
		end
	end

	local function toggle()
		setOpen(not window.Visible)
	end
	openButton.Activated:Connect(toggle)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	ContextActionService:BindAction("AdminMenuToggle", function(_name, state)
		if state == Enum.UserInputState.Begin and not box:IsFocused() then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.K)

	local function refreshAccess()
		local allowed = player:GetAttribute("CanSpawnAny") == true
		openButton.Visible = allowed
		if not allowed then
			window.Visible = false
		end
	end
	player:GetAttributeChangedSignal("CanSpawnAny"):Connect(refreshAccess)
	refreshAccess()
end

return table.freeze(AdminMenu)
