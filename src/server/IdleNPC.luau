local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local NPC = require(script.Parent.NPC)

local IdleNPC = setmetatable({}, {__index = NPC})
IdleNPC.__index = IdleNPC

function IdleNPC.new(model, params)
	-- Force states for idle NPCs so they do not move or flee
	params = params or {}
	if not params.States then
		params.States = {}
	end
	params.States.Walking = false
	params.States.Fleeing = false
	params.States.Interacting = false -- Interactions in standard NPC means praying/animations at POIs
	
	local self = NPC.new(model, params)
	setmetatable(self, IdleNPC)
	
	self:SetupInteraction()
	
	return self
end

function IdleNPC:SetupInteraction()
	-- Adds a click detector to the model or root part if one doesn't exist
	local cd = self.Model:FindFirstChildOfClass("ClickDetector")
	if not cd then
		cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = 20
		cd.Parent = self.Model
	end
	
	self.ClickDetector = cd
	
	table.insert(self.Connections, cd.MouseClick:Connect(function(player)
		self:OnInteract(player)
	end))
end

function IdleNPC:OnInteract(player)
	-- Override this in subclasses
end

return IdleNPC

