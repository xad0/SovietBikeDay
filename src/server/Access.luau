--!strict
-- Who may spawn any vehicle: the place owner and the people they approve. Everyone else earns
-- vehicles through Progression. The owner approves people from the garage menu; the list is saved.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local STORE_NAME = "SovietBikeDayAccess_v1"
local KEY = "approved"
local MAX_APPROVED = 50

local Access = {}

-- approved[userId] = last known name
local approved: { [number]: string } = {}
local store: DataStore? = nil
local loaded = false

local function isOwner(player: Player): boolean
	-- An unpublished place has no creator yet: whoever tests it counts as the owner.
	if game.CreatorId == 0 then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(game.CreatorId)
	end)
	return ok and rank >= 255
end

function Access.isOwner(player: Player): boolean
	return player:GetAttribute("IsOwner") == true
end

function Access.isAdmin(player: Player): boolean
	return player:GetAttribute("IsOwner") == true or approved[player.UserId] ~= nil
end

local function names(): string
	local list = {}
	for _, name in pairs(approved) do
		table.insert(list, name)
	end
	table.sort(list)
	return table.concat(list, ", ")
end

local function refresh(player: Player)
	player:SetAttribute("IsOwner", isOwner(player))
	player:SetAttribute("CanSpawnAny", Access.isAdmin(player))
	if player:GetAttribute("IsOwner") == true then
		player:SetAttribute("ApprovedNames", names())
	end
end

local function refreshAll()
	for _, player in ipairs(Players:GetPlayers()) do
		refresh(player)
	end
end

local function persist()
	if not store or not loaded then
		return
	end
	local ids = {}
	for userId, name in pairs(approved) do
		ids[tostring(userId)] = name
	end
	for attempt = 1, 3 do
		local ok, failure = pcall(function()
			(store :: DataStore):SetAsync(KEY, ids)
		end)
		if ok then
			return
		end
		warn("[Access] Could not save the approved list: " .. tostring(failure))
		task.wait(attempt)
	end
end

local function lookUp(name: string): (number?, string?)
	local lowered = string.lower(name)
	for _, player in ipairs(Players:GetPlayers()) do
		if string.lower(player.Name) == lowered then
			return player.UserId, player.Name
		end
	end
	local ok, userId = pcall(function()
		return Players:GetUserIdFromNameAsync(name)
	end)
	if ok and type(userId) == "number" then
		return userId, name
	end
	return nil, nil
end

function Access.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = (remotes:FindFirstChild("Access") or Instance.new("RemoteEvent")) :: RemoteEvent
	remote.Name = "Access"
	remote.Parent = remotes

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		local readOk, saved = pcall(function()
			return (store :: DataStore):GetAsync(KEY)
		end)
		if readOk then
			-- Without a successful read nothing is ever written, so a bad load cannot wipe the list.
			loaded = true
			if type(saved) == "table" then
				for key, name in pairs(saved) do
					local userId = tonumber(key)
					if userId and type(name) == "string" then
						approved[userId] = name
					end
				end
			end
		else
			warn("[Access] Could not read the approved list: " .. tostring(saved))
		end
	end

	Players.PlayerAdded:Connect(refresh)
	refreshAll()

	local busy: { [Player]: boolean } = {}
	remote.OnServerEvent:Connect(function(player, action, name)
		if not Access.isOwner(player) or busy[player] then
			return
		end
		if (action ~= "approve" and action ~= "revoke") or type(name) ~= "string" then
			return
		end
		name = string.sub(name, 1, 40)
		if string.match(name, "^[%w_]+$") == nil then
			remote:FireClient(player, false, "Type a Roblox username.")
			return
		end
		busy[player] = true
		local userId, resolved = lookUp(name)
		busy[player] = nil
		if not userId or not resolved then
			remote:FireClient(player, false, `No Roblox user called {name}.`)
			return
		end
		if action == "approve" then
			local count = 0
			for _ in pairs(approved) do
				count += 1
			end
			if count >= MAX_APPROVED and not approved[userId] then
				remote:FireClient(player, false, "The approved list is full.")
				return
			end
			approved[userId] = resolved
		else
			approved[userId] = nil
		end
		task.spawn(persist)
		refreshAll()
		remote:FireClient(player, true, if action == "approve" then `{resolved} approved: can spawn any vehicle.` else `{resolved} removed from the approved list.`)
	end)
end

return table.freeze(Access)
