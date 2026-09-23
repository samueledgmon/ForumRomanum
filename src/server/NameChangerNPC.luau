local CollectionService = game:GetService("CollectionService")
local IdleNPC = require(script.Parent.IdleNPC)

local NameChangerNPC = setmetatable({}, {__index = IdleNPC})
NameChangerNPC.__index = NameChangerNPC

function NameChangerNPC.new(model, params)
	local self = IdleNPC.new(model, params)
	setmetatable(self, NameChangerNPC)
	
	-- The client script NPCNameChangerClient.lua relies on the "NameChanger" tag
	CollectionService:AddTag(self.Model, "NameChanger")
	
	return self
end

function NameChangerNPC:OnInteract(player)
	-- Interaction is currently handled fully by the client script (NPCNameChangerClient.lua)
	-- which listens for clicks on the ClickDetector of any model tagged with "NameChanger".
	-- We can leave this empty or add server-side validation/logging if needed.
end

return NameChangerNPC

