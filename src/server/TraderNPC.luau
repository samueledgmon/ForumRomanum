local CollectionService = game:GetService("CollectionService")
local IdleNPC = require(script.Parent.IdleNPC)

local TraderNPC = setmetatable({}, {__index = IdleNPC})
TraderNPC.__index = TraderNPC

function TraderNPC.new(model, params)
	local self = IdleNPC.new(model, params)
	setmetatable(self, TraderNPC)
	
	-- Add a tag so the client can identify this as a Trader and show the custom hover UI
	CollectionService:AddTag(self.Model, "Trader")
	
	return self
end

function TraderNPC:OnInteract(player)
	-- Open the Trading UI for the player
	print(`{player.Name} interacted with a Trader NPC!`)
	-- TODO: Fire a RemoteEvent to the client to open the Trader UI
end

return TraderNPC

