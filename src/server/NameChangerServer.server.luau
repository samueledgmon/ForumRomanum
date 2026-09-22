local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DataManager = require(ServerScriptService.Server.DataManager)
local Names = require(ReplicatedStorage.Shared.Names)

-- Setup Remote Events
local nameChangerEvents = ReplicatedStorage:FindFirstChild("NameChangerEvents")
if not nameChangerEvents then
	nameChangerEvents = Instance.new("Folder")
	nameChangerEvents.Name = "NameChangerEvents"
	nameChangerEvents.Parent = ReplicatedStorage
	
	local showUI = Instance.new("RemoteEvent")
	showUI.Name = "ShowUI"
	showUI.Parent = nameChangerEvents
	
	local submitName = Instance.new("RemoteEvent")
	submitName.Name = "SubmitName"
	submitName.Parent = nameChangerEvents
end

local ShowUI = nameChangerEvents:WaitForChild("ShowUI")
local SubmitName = nameChangerEvents:WaitForChild("SubmitName")

-- Listen to DataManager for players joining with missing names
DataManager.OnMissingDataEvent:Connect(function(player, data)
	if data.RoleplayName == "" then
		-- Small delay to ensure client is ready
		task.delay(1, function()
			if player.Parent then
				ShowUI:FireClient(player)
			end
		end)
	end
end)

-- Handle player submitting a name
SubmitName.OnServerEvent:Connect(function(player, chosenName)
	if type(chosenName) ~= "string" then return end
	
	-- Validate that the name is from our accepted list
	if Names.IsValid(chosenName) then
		-- Check if they already have a name (optional safeguard)
		-- For now, we allow overwriting, but later we could add checks here
		
		DataManager.Set(player, "RoleplayName", chosenName)
		print(`{player.Name} set their RoleplayName to: {chosenName}`)
		
		-- Fire back to client to indicate success (so it closes)
		SubmitName:FireClient(player, true)
	else
		warn(`{player.Name} attempted to set an invalid RoleplayName: {chosenName}`)
		-- Fire back false to indicate failure
		SubmitName:FireClient(player, false)
	end
end)

