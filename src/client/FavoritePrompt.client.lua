local AvatarEditorService = game:GetService("AvatarEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataEvents = ReplicatedStorage:WaitForChild("DataEvents")
local PromptFavoriteEvent = DataEvents:WaitForChild("PromptFavorite")

local function promptFavorite()
	local waitTime = math.random(60, 250)
	task.wait(waitTime)
	pcall(function()
		AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
	end)
end

-- Wait for the server to tell us it's our 10th join to prompt them to favorite
PromptFavoriteEvent.OnClientEvent:Connect(function()
	task.spawn(promptFavorite)
end)

