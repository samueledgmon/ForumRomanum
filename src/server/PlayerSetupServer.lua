local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PlayerSetupServer = {}

-- Config
local ROME_GROUP_ID = 33154360
local ROME_MAIN_GROUP_ID = 32324400
local LICTORS_GROUP_ID = 33206721

function PlayerSetupServer.Start()
	local function onCharacterAdded(player: Player, character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid

		---------------------------------------------------------
		-- 1. AERO15 Core Setup
		---------------------------------------------------------
		local humanoidDescription = Players:GetHumanoidDescriptionFromUserId(player.UserId)
		
		humanoidDescription.HeightScale     = 1
		humanoidDescription.WidthScale      = 1
		humanoidDescription.DepthScale      = 1
		humanoidDescription.HeadScale       = 1
		humanoidDescription.BodyTypeScale   = 0
		humanoidDescription.ProportionScale = 0.5 

		-- Optionally force blocky (can be controlled via an attribute on this module if needed)
		-- humanoidDescription.Head = 0 
		-- ...

		hum:ApplyDescription(humanoidDescription)

		if game:GetService("StarterPlayer").CharacterUseJumpPower then
			hum.JumpPower = game:GetService("StarterPlayer").CharacterJumpPower
		else
			hum.JumpHeight = game:GetService("StarterPlayer").CharacterJumpHeight
		end
		
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CollisionGroup = "Players"
			end
		end
		
		character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("BasePart") then
				descendant.CollisionGroup = "Players"
			end
		end)

		---------------------------------------------------------
		-- 2. NameTags Setup
		---------------------------------------------------------
		local nameTagTemplate = ReplicatedStorage:FindFirstChild("NameTag")
		if nameTagTemplate then
			local tag = nameTagTemplate:Clone()
			tag.Parent = character:WaitForChild("Head")
			
			local DataManager = require(game.ServerScriptService.Server.DataManager)
			
			local function updateTag()
				local isInGroup = player:IsInGroup(ROME_GROUP_ID)
				local role = isInGroup and player:GetRoleInGroup(ROME_GROUP_ID) or "Traveler"
				
				local currentData = DataManager.GetAllData(player)
				local roleplayName = (currentData and currentData.RoleplayName ~= "") and currentData.RoleplayName or player.Name
				
				if isInGroup then
					tag.GroupRank.Text = "ROMA"
					tag.GroupRank.TextColor3 = Color3.fromRGB(196, 40, 28)
					tag.UserName.Text = roleplayName .. " | " .. role
				else
					tag.GroupRank.Text = ""
					tag.UserName.Text = roleplayName .. " | Traveler"
				end
			end
			
			-- Update dynamically when data changes (e.g. they finish NameChanger UI or it loads late)
			local conn
			conn = DataManager.OnDataUpdatedEvent:Connect(function(updatedPlayer)
				if updatedPlayer == player then
					if character and character.Parent then
						task.spawn(updateTag)
					else
						-- Character died/despawned, disconnect
						if conn then conn:Disconnect() end
					end
				end
			end)
			
			-- Initial setup (spawned to avoid holding up other character setup during group API yielding)
			task.spawn(updateTag)
		end

		---------------------------------------------------------
		-- 3. Group Rank Tools Setup
		---------------------------------------------------------
		if player:GetRankInGroup(LICTORS_GROUP_ID) >= 25 then 
			local cuffs = ServerStorage:FindFirstChild("Cuffs [Drag]")
			local fasces = ServerStorage:FindFirstChild("Fasces")
			if cuffs then cuffs:Clone().Parent = player.Backpack end
			if fasces then fasces:Clone().Parent = player.Backpack end
		end

		if player:GetRankInGroup(ROME_MAIN_GROUP_ID) >= 40 then 
			local green = ServerStorage:FindFirstChild("Green Umbraculum")
			local orange = ServerStorage:FindFirstChild("Orange Umbraculum")
			local blue = ServerStorage:FindFirstChild("Fortnite Glider")
			if green then green:Clone().Parent = player.Backpack end
			if orange then orange:Clone().Parent = player.Backpack end
			if blue then blue:Clone().Parent = player.Backpack end
		end
	end

	-- Handle players joining
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
	end)

	-- Catch players who might already be in the game (Studio testing)
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
	end
end

return PlayerSetupServer

