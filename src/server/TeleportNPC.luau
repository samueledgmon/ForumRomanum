local CollectionService = game:GetService("CollectionService")
local IdleNPC = require(script.Parent.IdleNPC)

local TeleportNPC = setmetatable({}, {__index = IdleNPC})
TeleportNPC.__index = TeleportNPC

function TeleportNPC.new(model, params)
	local self = IdleNPC.new(model, params)
	setmetatable(self, TeleportNPC)
	
	-- Add a tag so the client can identify this as a Teleport NPC and show the custom hover UI
	CollectionService:AddTag(self.Model, "Teleport")
	
	return self
end

function TeleportNPC:OnInteract(player)
	-- Teleport interaction logic
	print(`{player.Name} interacted with a Teleport NPC!`)
	-- TODO: Fire a RemoteEvent to the client to open the Teleport UI or handle teleport on server
end

return TeleportNPC

