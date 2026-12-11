--!strict
-- Ruble balance in the top-left corner, with a floating "+N" whenever money comes in or goes out.
-- The balance itself lives on the server; this only reads the player's "Rubles" attribute.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Wallet = {}

local POP_DELAY = 1 -- gathers the steady trickle of riding income into one pop-up

function Wallet.start()
	local player = Players.LocalPlayer
	local gui = Theme.screen("WalletHud", 2)
	local panel = Theme.panelFrame({
		Name = "Wallet", Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(176, 40),
		BackgroundTransparency = 0.08,
	}, gui)
	Theme.text({
		Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(66, 40), Text = "RUBLES",
		TextSize = 11, TextColor3 = Theme.muted, TextXAlignment = Enum.TextXAlignment.Left,
	}, panel)
	local amount = Theme.text({
		Position = UDim2.new(0, 78, 0, 0), Size = UDim2.new(1, -90, 1, 0),
		Font = Enum.Font.GothamBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Right, Text = "0",
	}, panel)

	-- The time of day, next to the balance
	local Lighting = game:GetService("Lighting")
	local clockPanel = Theme.panelFrame({
		Name = "Clock", Position = UDim2.fromOffset(198, 14), Size = UDim2.fromOffset(92, 40), BackgroundTransparency = 0.08,
	}, gui)
	local clockText = Theme.text({
		Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, TextSize = 20, Text = "--:--",
	}, clockPanel)
	local function showClock()
		local time = Lighting.ClockTime
		local hours = math.floor(time) % 24
		local minutes = math.floor((time - math.floor(time)) * 60)
		clockText.Text = string.format("%02d:%02d", hours, minutes)
	end
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(showClock)
	showClock()

	local function pop(change: number)
		local gain = change > 0
		local label = Theme.text({
			Position = UDim2.fromOffset(100, 58), Size = UDim2.fromOffset(88, 22),
			Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if gain then Theme.green else Theme.red,
			Text = if gain then `+{change}` else tostring(change),
			TextStrokeTransparency = 0.5,
		}, gui)
		local tween = TweenService:Create(label, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(100, 80), TextTransparency = 1, TextStrokeTransparency = 1,
		})
		tween.Completed:Once(function()
			label:Destroy()
		end)
		tween:Play()
	end

	local known: number? = nil
	local pending = 0
	local flushing = false

	local function flush()
		flushing = false
		local change = pending
		pending = 0
		if change ~= 0 then
			pop(change)
		end
	end

	local function refresh()
		local value = player:GetAttribute("Rubles")
		if type(value) ~= "number" then
			return
		end
		amount.Text = tostring(value)
		local before = known
		known = value
		-- The first value is the loaded save, not income.
		if before == nil or value == before then
			return
		end
		pending += value - before
		if not flushing then
			flushing = true
			task.delay(POP_DELAY, flush)
		end
	end

	player:GetAttributeChangedSignal("Rubles"):Connect(refresh)
	refresh()
end

return table.freeze(Wallet)
