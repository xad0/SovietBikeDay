--!strict
-- The money menu for the owner and approved players: add rubles or switch on an endless balance.
-- The client only asks; the server checks the permission, the amounts and how often it is asked.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Access = require(script.Parent.Access)
local Progression = require(script.Parent.Progression)

local AdminMenu = {}

local MAX_GRANT = 100000000
local COOLDOWN = 0.2

function AdminMenu.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = (remotes:FindFirstChild("AdminRubles") or Instance.new("RemoteEvent")) :: RemoteEvent
	remote.Name = "AdminRubles"
	remote.Parent = remotes

	local lastCall: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)

	remote.OnServerEvent:Connect(function(player, action, amount)
		local now = os.clock()
		if now - (lastCall[player] or 0) < COOLDOWN then
			return
		end
		lastCall[player] = now
		if not Access.isAdmin(player) then
			return
		end
		if action == "add" then
			if type(amount) ~= "number" or amount ~= amount or amount < 1 or amount > MAX_GRANT or amount ~= math.floor(amount) then
				remote:FireClient(player, false, "Enter a whole number from 1 to 100,000,000.")
				return
			end
			if Progression.adminGrant(player, amount) then
				remote:FireClient(player, true, `Added {amount} rubles.`)
			else
				remote:FireClient(player, false, "Your save has not loaded yet. Try again in a moment.")
			end
		elseif action == "infinite" then
			local on = not Progression.isInfinite(player)
			if Progression.setInfinite(player, on) then
				remote:FireClient(player, true, if on then "Infinite rubles ON." else "Infinite rubles OFF.", on)
			else
				remote:FireClient(player, false, "Your save has not loaded yet. Try again in a moment.")
			end
		end
	end)
end

return table.freeze(AdminMenu)
