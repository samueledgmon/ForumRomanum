local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local NPC = require(script.Parent.NPC)

-- Setup collision groups
pcall(function()
	PhysicsService:RegisterCollisionGroup("NPCs")
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:CollisionGroupSetCollidable("NPCs", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("NPCs", "NPCs", false)
end)

local NPCManager = {}
NPCManager._npcs = {}
NPCManager.POIs = {}

-- Load POIs into memory for optimized access
function NPCManager.InitPOIs()
	local folder = workspace:FindFirstChild("POINodes")
	if folder then
		for _, node in ipairs(folder:GetChildren()) do
			local actionName = node:GetAttribute("Action") or node.Name
			if node:IsA("BasePart") then
				table.insert(NPCManager.POIs, {
					CFrame = node.CFrame,
					Action = actionName
				})
			elseif node:IsA("Attachment") then
				table.insert(NPCManager.POIs, {
					CFrame = node.WorldCFrame,
					Action = actionName
				})
			end
		end
	end
end

--[[
	Spawn an NPC using an existing AERO15 core model.
	
	@param model The AERO15 Model (must have Humanoid, HumanoidRootPart, Head)
	@param params Dictionary containing configuration:
		- States: {Idle=true, Walking=true, Fleeing=true, NoticingPlayer=true}
		- WalkRadius: number (default 30)
		- FleeWalkSpeed: number (default 24)
]]
function NPCManager.SpawnNPC(model, params)
	params = params or {}
	-- Ensure model has required components
	if not model:FindFirstChild("Humanoid") or not model:FindFirstChild("HumanoidRootPart") or not model:FindFirstChild("Head") then
		warn("Failed to spawn NPC: Model is missing Humanoid, HumanoidRootPart, or Head.")
		return nil
	end
	
	local classType = params.Class or "NPC"
	local classModule
	
	if classType == "NPC" then
		classModule = NPC
	elseif classType == "NameChanger" then
		classModule = require(script.Parent.NameChangerNPC)
	elseif classType == "Trader" then
		classModule = require(script.Parent.TraderNPC)
	elseif classType == "Teleport" then
		classModule = require(script.Parent.TeleportNPC)
	else
		warn(`Unknown NPC class: {classType}, defaulting to regular NPC.`)
		classModule = NPC
	end
	
	local newNPC = classModule.new(model, params)
	table.insert(NPCManager._npcs, newNPC)
	return newNPC
end

function NPCManager.RemoveNPC(npcToRemove)
	for i, npc in ipairs(NPCManager._npcs) do
		if npc == npcToRemove then
			table.remove(NPCManager._npcs, i)
			npc:Destroy()
			break
		end
	end
end

-- Initialize the manager loop
function NPCManager.Init()
	NPCManager.InitPOIs()
	
	RunService.Heartbeat:Connect(function(dt)
		for i = #NPCManager._npcs, 1, -1 do
			local npc = NPCManager._npcs[i]
			if npc.Model and npc.Model.Parent then
				npc:Update(dt)
			else
				-- NPC model was destroyed, cleanup from manager
				table.remove(NPCManager._npcs, i)
				npc:Destroy()
			end
		end
	end)
end

-- Start the manager automatically
NPCManager.Init()

return NPCManager

