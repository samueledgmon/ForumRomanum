local Players = game:GetService("Players")

local ProfileStore = require(script.Parent.ProfileStore)

local ProfileTemplate = {
	RoleplayName = "",
	Denarii = 0,
	Gens = "",
	Favorited = 0,
}

local PlayerProfileStore = ProfileStore.New("PlayerDataStore", ProfileTemplate)

local DataManager = {}
DataManager.Profiles = {} -- Stores loaded profiles: [Player] = Profile

-- Networking for HUD updates
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataEvents = ReplicatedStorage:FindFirstChild("DataEvents")
if not DataEvents then
	DataEvents = Instance.new("Folder")
	DataEvents.Name = "DataEvents"
	DataEvents.Parent = ReplicatedStorage
	
	local updateHUD = Instance.new("RemoteEvent")
	updateHUD.Name = "UpdateHUD"
	updateHUD.Parent = DataEvents
	
	local promptFav = Instance.new("RemoteEvent")
	promptFav.Name = "PromptFavorite"
	promptFav.Parent = DataEvents
end
local UpdateHUDEvent = DataEvents:WaitForChild("UpdateHUD")
local PromptFavoriteEvent = DataEvents:WaitForChild("PromptFavorite")

-- Event fired when a player joins but is missing crucial information (like a name or gens)
DataManager.OnMissingData = Instance.new("BindableEvent") 
DataManager.OnMissingDataEvent = DataManager.OnMissingData.Event

-- Event fired on the server whenever a player's data is loaded or changed
DataManager.OnDataUpdated = Instance.new("BindableEvent")
DataManager.OnDataUpdatedEvent = DataManager.OnDataUpdated.Event

-- Helper to replicate data to client
local function replicateDataToClient(player)
	local profile = DataManager.Profiles[player]
	if profile then
		UpdateHUDEvent:FireClient(player, profile.Data)
		DataManager.OnDataUpdated:Fire(player, profile.Data)
	end
end

-- Validation hook
function DataManager.ValidateData(player, data)
	local needsInfo = false
	
	-- Check if data is not an acceptable value (e.g. empty string)
	if data.RoleplayName == "" then
		needsInfo = true
	end
	
	if needsInfo then
		-- A separate server script can listen to this event and fire a RemoteEvent to the client's UI
		DataManager.OnMissingData:Fire(player, data)
	end
end

function DataManager.PlayerAdded(player)
	local profile = PlayerProfileStore:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile ~= nil then
		profile:AddUserId(player.UserId)
		
		-- Handle session being claimed by another server (or general session end)
		profile.OnSessionEnd:Connect(function()
			DataManager.Profiles[player] = nil
			player:Kick("Profile session ended - data saved. (Perhaps you joined another server too quickly)")
		end)

		if player.Parent == Players then
			DataManager.Profiles[player] = profile
			
			-- Automatically reconcile new keys from the template to old player data
			profile.Data.Favorited = (profile.Data.Favorited or 0) + 1
			
			print(`[DataManager] Successfully loaded profile for {player.Name}:`)
			print(profile.Data)
			
			if profile.Data.Favorited >= 10 then
				profile.Data.Favorited = 0
				PromptFavoriteEvent:FireClient(player)
			end
			
			-- Send initial data to the client's HUD
			replicateDataToClient(player)
			
			-- Validate the data for any missing fields to trigger UI
			DataManager.ValidateData(player, profile.Data)
		else
			-- Player left before profile finished loading
			profile:EndSession()
		end
	else
		-- Profile failed to load (Roblox datastore outage)
		player:Kick("Profile load failed - Please rejoin.")
	end
end

-- === Easy API ===

-- Get a single value from the datastore
function DataManager.Get(player: Player, key: string)
	local profile = DataManager.Profiles[player]
	if profile then
		return profile.Data[key]
	end
	return nil
end

-- Get the entire data table
function DataManager.GetAllData(player: Player)
	local profile = DataManager.Profiles[player]
	if profile then
		return profile.Data
	end
	return nil
end

-- Set a value directly
function DataManager.Set(player: Player, key: string, value: any)
	local profile = DataManager.Profiles[player]
	if profile then
		profile.Data[key] = value
		replicateDataToClient(player)
	end
end

-- Easily increment numbers (like Denarii)
function DataManager.Increment(player: Player, key: string, amount: number)
	local profile = DataManager.Profiles[player]
	if profile then
		if type(profile.Data[key]) == "number" then
			profile.Data[key] += amount
			replicateDataToClient(player)
		else
			warn(`DataManager: Cannot increment key {key} because it is not a number.`)
		end
	end
end

-- Initialize listeners
function DataManager.Init()
	-- Handle players already in the server
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(DataManager.PlayerAdded, player)
	end

	-- Listen for new players
	Players.PlayerAdded:Connect(DataManager.PlayerAdded)

	-- Save & cleanup on leave
	Players.PlayerRemoving:Connect(function(player)
		local profile = DataManager.Profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

return DataManager

