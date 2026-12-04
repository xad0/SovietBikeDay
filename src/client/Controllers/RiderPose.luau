--!nonstrict
-- Puts whoever sits on the Delta into a riding pose: leaning in, hands forward, knees bent.
-- Runs on every client after animations, so each player sees every rider posed.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RiderPose = {}

-- Degrees. Positive X swings a hanging limb forward.
local POSE = {
	Waist = { -18, 0, 0 },
	Neck = { 14, 0, 0 },
	LeftShoulder = { 76, 0, -5 },
	RightShoulder = { 76, 0, 5 },
	LeftElbow = { 10, 0, 0 },
	RightElbow = { 10, 0, 0 },
	LeftHip = { 76, 0, -9 },
	RightHip = { 76, 0, 9 },
	LeftKnee = { -72, 0, 0 },
	RightKnee = { -72, 0, 0 },
	LeftAnkle = { -4, 0, 0 },
	RightAnkle = { -4, 0, 0 },
}

function RiderPose.start()
	RunService.Stepped:Connect(function()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.SeatPart
			if seat and seat.Name == "RiderSeat" and humanoid.RigType == Enum.HumanoidRigType.R15 then
				for name, angles in pairs(POSE) do
					local joint = character:FindFirstChild(name, true)
					if joint and (joint:IsA("Motor6D") or joint.ClassName == "AnimationConstraint") then
						joint.Transform = CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
					end
				end
			end
		end
	end)
end

return table.freeze(RiderPose)
