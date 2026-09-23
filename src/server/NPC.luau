local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local NPCAssets = require(game:GetService("ReplicatedStorage").Shared.NPCAssets)
local MovementConfig = require(game:GetService("ReplicatedStorage").Shared.MovementConfig)

local POIActions = {
	Praying = {
		Sequence = {
			Enter = "rbxassetid://102295956441397",
			Exit = "rbxassetid://77845980967645"
		},
		DurationRange = {10, 20}
	},
	Market = {
		Animations = {"rbxassetid://507770239", "rbxassetid://507766388"}, -- User can replace these later
		DurationRange = {10, 15}
	}
}

local IdleVariations = {
	"rbxassetid://120280422631551", -- idle
	"rbxassetid://87827539872856", -- looking around
	"rbxassetid://113933428641771", -- looking down
	"rbxassetid://99775625036235", -- scratching idle
	"rbxassetid://128799436105243", -- looking around idle
	"rbxassetid://95683688778762", -- lookingaroundscratchhead
	"rbxassetid://77079759196748"  -- look down
}

local NPC = {}
NPC.__index = NPC

-- Constants
-- (Look constants removed)

function NPC.new(model, params)
	local self = setmetatable({}, NPC)
	self.Model = model
	self.Humanoid = model:WaitForChild("Humanoid")
	self.RootPart = model:WaitForChild("HumanoidRootPart")
	self.Head = model:WaitForChild("Head")
	
	self.StatesEnabled = {
		Idle = true,
		Walking = true,
		Fleeing = true,
		Interacting = true
	}
	
	if params.States then
		if params.States.Idle ~= nil then self.StatesEnabled.Idle = params.States.Idle end
		if params.States.Walking ~= nil then self.StatesEnabled.Walking = params.States.Walking end
		if params.States.Fleeing ~= nil then self.StatesEnabled.Fleeing = params.States.Fleeing end
		if params.States.Interacting ~= nil then self.StatesEnabled.Interacting = params.States.Interacting end
	end
	
	self.CurrentState = "Idle"
	self.WalkRadius = params.WalkRadius or 30
	self.BaseWalkSpeed = MovementConfig.MaxWalkSpeed
	self.FleeWalkSpeed = params.FleeWalkSpeed or MovementConfig.FleeWalkSpeed
	
	self.CurrentSpeedAlpha = 0
	self.POISequence = {}
	
	self.Connections = {}
	self.DangerPosition = nil
	self.SpawnPosition = self.RootPart.Position
	self.CurrentVariationTrack = nil
	
	self.Neck = self:GetMotor6D("Neck")
	self.Waist = self:GetMotor6D("Waist")
	
	-- Paths
	self.CurrentPath = nil
	self.CurrentWaypointIndex = 0
	
	self:ApplyRandomAppearance()
	self:LoadAnimations()
	self:SetupConnections()
	
	return self
end

function NPC:GetMotor6D(name)
	if self.Model:FindFirstChild("UpperTorso") then
		return self.Model.UpperTorso:FindFirstChild(name)
	elseif self.Model:FindFirstChild("Torso") then
		return self.Model.Torso:FindFirstChild(name)
	end
	return nil
end

function NPC:ApplyRandomAppearance()
	local description = Instance.new("HumanoidDescription")
	self.Gender = (math.random() > 0.5) and "Male" or "Female"
	
	-- AERO15 scaling logic
	description.HeightScale = 1
	description.WidthScale = 1
	description.DepthScale = 1
	description.HeadScale = 1
	description.BodyTypeScale = 0
	description.ProportionScale = 0.5 
	
	-- Apply random clothing outfit pair
	local outfits = NPCAssets.Clothing[self.Gender]
	if outfits and #outfits > 0 then
		local chosenOutfit = outfits[math.random(1, #outfits)]
		description.Shirt = chosenOutfit.Shirt
		description.Pants = chosenOutfit.Pants
	end
	
	-- Apply random hair accessory
	local hairs = NPCAssets.Hairs[self.Gender]
	if hairs and #hairs > 0 then
		description.HairAccessory = hairs[math.random(1, #hairs)]
	end
	
	local skinTone = NPCAssets.SkinTones[math.random(1, #NPCAssets.SkinTones)]
	description.HeadColor = skinTone
	description.LeftArmColor = skinTone
	description.RightArmColor = skinTone
	description.LeftLegColor = skinTone
	description.RightLegColor = skinTone
	description.TorsoColor = skinTone
	
	if NPCAssets.Faces and #NPCAssets.Faces > 0 then
		description.Head = NPCAssets.Faces[math.random(1, #NPCAssets.Faces)]
	end

	pcall(function()
		self.Humanoid:ApplyDescription(description)
	end)
	
	-- Setup Physics and Networking
	for _, part in ipairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = "NPCs"
			if part.Name == "HumanoidRootPart" and part:CanSetNetworkOwnership() then
				part:SetNetworkOwner(nil)
			end
		end
	end
	
	table.insert(self.Connections, self.Model.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "NPCs"
		end
	end))
	
	-- Setup Nametag
	local NamesModule = require(game:GetService("ReplicatedStorage").Shared.Names)
	local nameList = (self.Gender == "Male") and NamesModule.MaleList or NamesModule.FemaleList
	self.RoleplayName = nameList[math.random(1, #nameList)]
	
	local ranks = {"Socius", "Plebs", "Traveler"}
	self.Rank = ranks[math.random(1, #ranks)]
	
	local nameTagTemplate = game:GetService("ReplicatedStorage"):FindFirstChild("NameTag")
	if nameTagTemplate and self.Head then
		local tag = nameTagTemplate:Clone()
		tag.Parent = self.Head
		
		if self.Rank == "Traveler" then
			tag.GroupRank.Text = ""
		else
			tag.GroupRank.Text = "ROMA"
			tag.GroupRank.TextColor3 = Color3.fromRGB(196, 40, 28)
		end
		
		tag.UserName.Text = self.RoleplayName .. " | " .. self.Rank
	end
end

function NPC:LoadAnimations()
	self.Animator = self.Humanoid:WaitForChild("Animator", 5) or Instance.new("Animator", self.Humanoid)
	
	local idleAnim = Instance.new("Animation")
	idleAnim.AnimationId = IdleVariations[1]
	self.IdleTrack = self.Animator:LoadAnimation(idleAnim)
	self.IdleTrack.Looped = true
	
	local walkAnim = Instance.new("Animation")
	walkAnim.AnimationId = "rbxassetid://507777826"
	self.WalkTrack = self.Animator:LoadAnimation(walkAnim)
	self.WalkTrack.Looped = true
	
	local runAnim = Instance.new("Animation")
	runAnim.AnimationId = "rbxassetid://507767714"
	self.RunTrack = self.Animator:LoadAnimation(runAnim)
	self.RunTrack.Looped = true
	
	self.IdleTrack:Play()
	
	table.insert(self.Connections, self.Humanoid.Running:Connect(function(speed)
		-- Pathfinding slightly drops speed when turning at waypoints. 
		-- We use a small threshold to prevent the animation from stopping and starting constantly.
		if speed > 0.5 then
			self.IsMoving = true
			if not self.WalkTrack.IsPlaying and not self.RunTrack.IsPlaying then
				self.IdleTrack:Stop()
				if self.CurrentVariationTrack then
					self.CurrentVariationTrack:Stop()
					self.CurrentVariationTrack = nil
				end
				
				if speed > 16 then
					self.RunTrack:Play()
				else
					self.WalkTrack:Play()
				end
			end
			
			-- Smooth the animation speed so it doesn't dramatically stutter on sharp turns
			local targetAnimSpeed = math.max(0.5, speed / 16)
			if self.WalkTrack.IsPlaying then
				self.WalkTrack:AdjustSpeed(targetAnimSpeed)
			elseif self.RunTrack.IsPlaying then
				self.RunTrack:AdjustSpeed(targetAnimSpeed)
			end
		else
			self.IsMoving = false
			-- Wait a tiny fraction of a second to confirm they actually stopped and didn't just hit a waypoint
			task.delay(0.1, function()
				if not self.IsMoving and not self.IdleTrack.IsPlaying then
					self.WalkTrack:Stop()
					self.RunTrack:Stop()
					self.IdleTrack:Play()
				end
			end)
		end
	end))
end

function NPC:SetupConnections()
	local lastHealth = self.Humanoid.Health
	table.insert(self.Connections, self.Humanoid.HealthChanged:Connect(function(health)
		if health <= 0 then return end
		-- Detect damage
		if health < lastHealth then
			self:TakeDamage()
		end
		lastHealth = health
	end))
	
	table.insert(self.Connections, self.Humanoid.Died:Connect(function()
		self:Destroy()
	end))
	
	table.insert(self.Connections, self.Humanoid.MoveToFinished:Connect(function(reached)
		if self.CurrentState == "Walking" or self.CurrentState == "Fleeing" then
			if reached and self.CurrentPath and self.CurrentWaypointIndex < #self.CurrentPath:GetWaypoints() then
				self.CurrentWaypointIndex += 1
				local nextPoint = self.CurrentPath:GetWaypoints()[self.CurrentWaypointIndex]
				
				-- Handle Jump
				if nextPoint.Action == Enum.PathWaypointAction.Jump then
					self.Humanoid.Jump = true
				end
				
				self.Humanoid:MoveTo(nextPoint.Position)
			else
				-- Reached end of path or failed
				if self.CurrentState == "Walking" then
					self:HandlePOIArrival()
				end
			end
		end
	end))
end

function NPC:HandlePOIArrival()
	if not self.CurrentPOI then
		self:SetState("Idle")
		return
	end
	
	local poi = self.CurrentPOI
	local actionConfig = POIActions[poi.Action]
	
	-- Determine if we need to align orientation
	local isFinalPOI = (#self.POISequence == 0)
	local needsAlign = isFinalPOI or (actionConfig ~= nil)
	
	if needsAlign then
		local align = Instance.new("AlignOrientation")
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.Attachment0 = self.RootPart:FindFirstChild("RootRigAttachment") or self.RootPart:FindFirstChild("RootAttachment")
		align.CFrame = CFrame.new(Vector3.zero, poi.CFrame.LookVector)
		align.MaxTorque = 100000
		align.MaxAngularVelocity = 15
		align.Responsiveness = 30
		align.Parent = self.RootPart
		
		task.delay(1, function()
			if align then align:Destroy() end
		end)
	end
	
	-- Handle specialized interaction
	if actionConfig and self.StatesEnabled.Interacting then
		self:SetState("Interacting")
		
		task.spawn(function()
			if actionConfig.Sequence then
				-- Play initial or enter animation
				local anim = Instance.new("Animation")
				anim.AnimationId = actionConfig.Sequence.Enter
				self.InteractTrack = self.Animator:LoadAnimation(anim)
				self.InteractTrack:Play()
				
				-- Freeze the enter animation at its final frame so they hold the praying pose!
				repeat task.wait() until self.InteractTrack.Length > 0
				task.wait(self.InteractTrack.Length - 0.05)
				
				if self.InteractTrack and self.InteractTrack.IsPlaying then
					self.InteractTrack:AdjustSpeed(0)
					self.InteractTrack.TimePosition = self.InteractTrack.Length - 0.01
				end
				
				-- Wait duration (this is how long they hold the praying pose)
				local duration = actionConfig.DurationRange and math.random(actionConfig.DurationRange[1], actionConfig.DurationRange[2]) or 10
				task.wait(duration)
				
				if self.InteractTrack then
					self.InteractTrack:Stop()
					self.InteractTrack = nil
				end
				
				if self.CurrentState == "Interacting" then
					-- Play exit sequence if it exists
					if actionConfig.Sequence.Exit then
						local exitAnim = Instance.new("Animation")
						exitAnim.AnimationId = actionConfig.Sequence.Exit
						local exitTrack = self.Animator:LoadAnimation(exitAnim)
						exitTrack:Play()
						exitTrack.Stopped:Wait() -- Yield until the stand-up animation is completely finished
					end
				end
			else
				-- Standard looping idle animations (e.g. Market)
				local animId = actionConfig.Animations[math.random(1, #actionConfig.Animations)]
				local anim = Instance.new("Animation")
				anim.AnimationId = animId
				self.InteractTrack = self.Animator:LoadAnimation(anim)
				self.InteractTrack.Looped = true
				self.InteractTrack:Play()
				
				local duration = actionConfig.DurationRange and math.random(actionConfig.DurationRange[1], actionConfig.DurationRange[2]) or 10
				task.wait(duration)
				
				if self.InteractTrack then
					self.InteractTrack:Stop()
					self.InteractTrack = nil
				end
			end
			
			if self.CurrentState == "Interacting" then
				-- Continue pathfinding or go idle
				if isFinalPOI then
					self:SetState("Idle")
				else
					self:SetState("Walking")
				end
			end
		end)
		
	else
		-- Standard brief pause before next POI, or idle if final
		self:SetState("Idle")
		
		if not isFinalPOI then
			task.delay(0.5, function()
				if self.CurrentState == "Idle" then
					self:SetState("Walking")
				end
			end)
		end
	end
	
	self.CurrentPOI = nil
end

function NPC:TakeDamage()
	if not self.StatesEnabled.Fleeing then return end
	self.DangerPosition = self.RootPart.Position
	self:SetState("Fleeing")
end

function NPC:SetState(newState)
	if not self.StatesEnabled[newState] and newState ~= "Idle" then return end
	if self.CurrentState == newState then return end
	
	self.CurrentState = newState
	
	-- Stop any playing idle variation when changing state
	if self.CurrentVariationTrack then
		self.CurrentVariationTrack:Stop()
		self.CurrentVariationTrack = nil
	end
	
	if newState == "Idle" then
		self.Humanoid.WalkSpeed = self.BaseWalkSpeed
		self.Humanoid:MoveTo(self.RootPart.Position) -- Stop moving
	elseif newState == "Fleeing" then
		self.Humanoid.WalkSpeed = self.FleeWalkSpeed
		self:FleeFromDanger()
	elseif newState == "Walking" then
		self.Humanoid.WalkSpeed = self.BaseWalkSpeed
		self:WalkToPOI()
	elseif newState == "Interacting" then
		self.Humanoid.WalkSpeed = 0
		self.Humanoid:MoveTo(self.RootPart.Position) -- Stop moving
	end
end

function NPC:PathfindTo(targetPos)
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 8, -- Reduces the density of mini-nodes to smooth out straight paths
		Costs = {
			Road = 0.1,         -- Invisible parts with a PathfindingModifier labeled "Road"
			Snow = 0.1,
			Ice = 1,
			Cobblestone = 1,  -- Natively prefers Terrain Cobblestone
			Pavement = 0.1,     -- Natively prefers Terrain Pavement
			Grass = 5.0,        -- Actively tries to avoid walking on Terrain Grass
			Water = math.huge   -- Completely refuses to walk in Water
		}
	})
	
	local success, err = pcall(function()
		path:ComputeAsync(self.RootPart.Position, targetPos)
	end)
	
	if success and path.Status == Enum.PathStatus.Success then
		self.CurrentPath = path
		self.CurrentWaypointIndex = 1
		self.Humanoid:MoveTo(path:GetWaypoints()[self.CurrentWaypointIndex].Position)
	else
		-- fallback or stuck
		if self.CurrentState == "Fleeing" then
			self.Humanoid:MoveTo(targetPos)
		else
			self:SetState("Idle")
		end
	end
end

function NPC:FleeFromDanger()
	if not self.DangerPosition then return end
	local direction = (self.RootPart.Position - self.DangerPosition).Unit
	if direction.Magnitude == 0 or direction ~= direction then
		direction = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
	end
	
	-- Flee far away
	local fleePoint = self.RootPart.Position + (direction * 60)
	self:PathfindTo(fleePoint)
end

function NPC:WalkToPOI()
	local NPCManager = require(script.Parent.NPCManager)
	local pois = NPCManager.POIs
	
	if not pois or #pois == 0 then
		-- Fallback to random wander if no POIs exist
		local offset = Vector3.new(math.random(-self.WalkRadius, self.WalkRadius), 0, math.random(-self.WalkRadius, self.WalkRadius))
		self:PathfindTo(self.SpawnPosition + offset)
		return
	end
	
	-- Generate sequence if empty
	if #self.POISequence == 0 then
		local seqLength = math.random(1, 2)
		for i = 1, seqLength do
			table.insert(self.POISequence, pois[math.random(1, #pois)])
		end
	end
	
	self.CurrentPOI = table.remove(self.POISequence, 1)
	self:PathfindTo(self.CurrentPOI.CFrame.Position)
end

function NPC:Update(dt)
	if not self.Model or not self.Model.Parent then return end
	
	-- Fleeing logic distance check
	if self.CurrentState == "Fleeing" and self.DangerPosition then
		local dist = (self.RootPart.Position - self.DangerPosition).Magnitude
		if dist > 50 then
			self:SetState("Idle")
		end
	end
	
	-- State transitions and behaviors for Idle
	if self.CurrentState == "Idle" then
		if self.StatesEnabled.Walking and math.random() < (dt * 0.2) then -- Small chance to walk per tick
			self:SetState("Walking")
		else
			-- Occasional Idle Variations
			if not self.CurrentVariationTrack and math.random() < (dt * 0.1) then
				local variationId = IdleVariations[math.random(2, #IdleVariations)]
				local anim = Instance.new("Animation")
				anim.AnimationId = variationId
				local track = self.Animator:LoadAnimation(anim)
				self.CurrentVariationTrack = track
				track:Play()
				
				-- Clean up when finished
				track.Stopped:Connect(function()
					if self.CurrentVariationTrack == track then
						self.CurrentVariationTrack = nil
					end
					track:Destroy()
				end)
			end
		end
	end
	
	-- (Look logic removed from Server. Will be handled smoothly by the client!)
end

function NPC:Destroy()
	for _, conn in pairs(self.Connections) do
		conn:Disconnect()
	end
	if self.Model then
		self.Model:Destroy()
	end
	self.Model = nil
end

return NPC

