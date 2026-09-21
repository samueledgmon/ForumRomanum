--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BookConfig = {}

-- Trello Config
BookConfig.BOARD_ID = "696f63d2507abe835c9ba5d4"
BookConfig.POLL_SECONDS = 30

-- Book Generation Config
BookConfig.SPAWN_FOLDER_NAME = "BookSpawnGroups"
BookConfig.TEMPLATES_FOLDER_NAME = "BookTemplates"
BookConfig.SPAWN_PART_NAME = "Point"
BookConfig.GROUP_LISTS_VALUE_NAME = "AvailableLists"
BookConfig.GROUP_ENFORCE_BOOL_NAME = "EnforceMinimumSpawn"
BookConfig.GROUP_STYLE_VALUE_NAME = "BookStyle"
BookConfig.GROUP_ACTION_VALUE_NAME = "ActionText"
BookConfig.INITIAL_FILL_CHANCE = 0.45
BookConfig.NEW_CARD_SPAWN_CHANCE = 0.35
BookConfig.CHARS_PER_PAGE = 1500
BookConfig.DEFAULT_STYLE = "Parchment"

-- Network
local function getOrCreateRemoteEvent(name: string): RemoteEvent
	local remote = ReplicatedStorage:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = ReplicatedStorage
	end
	return remote :: RemoteEvent
end

-- If this is accessed on the client, it will wait for the RemoteEvent if not present,
-- but typically the server initializes this first.
if game:GetService("RunService"):IsServer() then
	BookConfig.ReadBookEvent = getOrCreateRemoteEvent("ReadBook")
else
	BookConfig.ReadBookEvent = ReplicatedStorage:WaitForChild("ReadBook") :: RemoteEvent
end

return BookConfig

