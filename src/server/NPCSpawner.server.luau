local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NPCManager = require(script.Parent.NPCManager)

-- Give the game a brief moment to initialize the workspace fully
task.wait(1)

local npcSpawnsFolder = workspace:FindFirstChild("NPCSpawns")
local StarterPlayer = game:GetService("StarterPlayer")
local aeroCore = StarterPlayer:FindFirstChild("StarterCharacter")

if not aeroCore then
	warn("[NPC Spawner] Could not find 'StarterCharacter' in StarterPlayer.")
end

if npcSpawnsFolder and aeroCore then
	for _, spawnPoint in ipairs(npcSpawnsFolder:GetChildren()) do
		task.wait(3)
		local spawnCFrame
		
		if spawnPoint:IsA("BasePart") then
			spawnCFrame = spawnPoint.CFrame
		elseif spawnPoint:IsA("Attachment") then
			spawnCFrame = spawnPoint.WorldCFrame
		end
		
		if spawnCFrame then
			local newNPC = aeroCore:Clone()
			
			-- Position the NPC at the spawn point's CFrame, shifted slightly up
			newNPC:PivotTo(spawnCFrame + Vector3.new(0, 3, 0))
			newNPC.Parent = workspace
			
			-- Copy any attributes from the spawn point to the NPC model (useful for Teleport data!)
			for attrName, attrValue in pairs(spawnPoint:GetAttributes()) do
				newNPC:SetAttribute(attrName, attrValue)
			end
			
			local npcClass = "NPC"
			local spawnName = spawnPoint.Name
			local attrClass = spawnPoint:GetAttribute("Class") or spawnPoint:GetAttribute("NPCType")
			
			if attrClass then
				npcClass = attrClass
			elseif spawnName == "Trader" or spawnName == "NameChanger" or spawnName == "Teleport" then
				npcClass = spawnName
			end
			
			-- Initialize the NPC behavior
			NPCManager.SpawnNPC(newNPC, {
				Class = npcClass,
				States = {
					Idle = true,
					Walking = true,
					Fleeing = true,
					NoticingPlayer = true,
					Interacting = true
				},
				WalkRadius = 40,
				FleeWalkSpeed = 24
			})
		end
	end
	
	-- Clean up the spawn parts folder as requested
	npcSpawnsFolder:Destroy()
else
	if not npcSpawnsFolder then
		warn("[NPC Spawner] 'NPCSpawns' folder not found in the workspace.")
	end
	if not aeroCore then
		warn("[NPC Spawner] 'StarterCharacter' model not found. Cannot spawn NPCs.")
	end
end
