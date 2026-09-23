local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local remote = ReplicatedStorage:WaitForChild("CharacterControllerPlusReplication")

local targetAngles = {}
local UPDATE_RATE = 1 / 30
local timeSinceLastSend = 0
local LOCAL_SMOOTHNESS = 18 
local MAX_LOOK_ANGLE = math.rad(75)

local LEAN_AMOUNT = 0.01
local MAX_LEAN = math.rad(30)

-- Acceleration Configuration
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local ACCELERATION_TIME = MovementConfig.AccelerationTime -- Seconds to reach max speed
local MAX_WALKSPEED = MovementConfig.MaxWalkSpeed
local MIN_WALKSPEED = MovementConfig.MinWalkSpeed
local currentSpeedAlpha = 0

local smoothedVelocities = {}

local function getMotor6D(character, name)
	if character and character:FindFirstChild("UpperTorso") then
		return character.UpperTorso:FindFirstChild(name)
	elseif character and character:FindFirstChild("Torso") then
		return character.Torso:FindFirstChild(name)
	end
	return nil
end

local currentOffsets = {}
local lastAppliedOffsets = {}

local function initPlayerOffsets(p)
	if not currentOffsets[p] then
		currentOffsets[p] = { Neck = CFrame.identity, Waist = CFrame.identity }
		lastAppliedOffsets[p] = { Neck = CFrame.identity, Waist = CFrame.identity }
	end
end

local function cleanPlayerCache(playerToRemove)
	targetAngles[playerToRemove] = nil
	currentOffsets[playerToRemove] = nil
	lastAppliedOffsets[playerToRemove] = nil
	smoothedVelocities[playerToRemove] = nil
end

Players.PlayerRemoving:Connect(cleanPlayerCache)

remote.OnClientEvent:Connect(function(otherPlayer, pitch, yaw)
	if otherPlayer ~= player then
		targetAngles[otherPlayer] = { pitch = pitch, yaw = yaw }
	end
end)

local function clampAngle(angle, min, max)
	return math.clamp(angle, min, max)
end

-- 1. ERASURE (PreAnimation)
-- We mathematically erase the previous frame's offset before the Animator evaluates.
-- This prevents the "helicopter head" accumulation if no animations are playing.
RunService.PreAnimation:Connect(function()
	for p, offsets in pairs(lastAppliedOffsets) do
		if p.Character then
			local neck = getMotor6D(p.Character, "Neck")
			if neck then
				neck.Transform = offsets.Neck:Inverse() * neck.Transform
			end
			local waist = getMotor6D(p.Character, "Waist")
			if waist then
				waist.Transform = offsets.Waist:Inverse() * waist.Transform
			end
		end
	end
end)

-- 2. APPLICATION (Stepped / PreSimulation)
-- We MUST apply AnimationConstraint transforms here! If we apply it in RenderStepped, it completely fails to render because physical constraints are solved during the physics step.
RunService.Stepped:Connect(function(_, deltaTime)
	-- Local Player
	if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
		local hrp = player.Character.HumanoidRootPart
		local humanoid = player.Character:FindFirstChild("Humanoid")
		initPlayerOffsets(player)
		
		-- Parabolic Movement Acceleration
		if humanoid then
			if humanoid.MoveDirection.Magnitude > 0 then
				currentSpeedAlpha = math.clamp(currentSpeedAlpha + (deltaTime / ACCELERATION_TIME), 0, 1)
			else
				-- Quickly decelerate the alpha when letting go to avoid icy sliding
				currentSpeedAlpha = math.clamp(currentSpeedAlpha - (deltaTime / 0.15), 0, 1)
			end
			
			local parabolicAlpha = currentSpeedAlpha ^ 2
			humanoid.WalkSpeed = MIN_WALKSPEED + (MAX_WALKSPEED - MIN_WALKSPEED) * parabolicAlpha
		end
		
		local lookVector = camera.CFrame.LookVector
		local pitch = math.asin(lookVector.Y)
		
		local objectSpace = hrp.CFrame:VectorToObjectSpace(lookVector)
		local yaw = math.atan2(-objectSpace.X, -objectSpace.Z)
		
		pitch = clampAngle(pitch, -MAX_LOOK_ANGLE, MAX_LOOK_ANGLE)
		yaw = clampAngle(yaw, -MAX_LOOK_ANGLE, MAX_LOOK_ANGLE)
		
		local velocity = hrp.Velocity
		local relativeVelocity = hrp.CFrame:VectorToObjectSpace(velocity)
		local leanForward = clampAngle(relativeVelocity.Z * LEAN_AMOUNT, -MAX_LEAN, MAX_LEAN)
		local leanSide = clampAngle(-relativeVelocity.X * LEAN_AMOUNT, -MAX_LEAN, MAX_LEAN)
		
		local lookRoll = -yaw * 0.15 
		
		local targetNeck = CFrame.Angles(pitch * 0.6, yaw * 0.6, lookRoll * 0.6)
		local targetWaist = CFrame.Angles((pitch * 0.4) + leanForward, yaw * 0.4, (lookRoll * 0.4) + leanSide)
		
		currentOffsets[player].Neck = currentOffsets[player].Neck:Lerp(targetNeck, deltaTime * LOCAL_SMOOTHNESS)
		currentOffsets[player].Waist = currentOffsets[player].Waist:Lerp(targetWaist, deltaTime * LOCAL_SMOOTHNESS)
		
		local neck = getMotor6D(player.Character, "Neck")
		if neck then
			neck.Transform = currentOffsets[player].Neck * neck.Transform
			lastAppliedOffsets[player].Neck = currentOffsets[player].Neck
		end
		
		local waist = getMotor6D(player.Character, "Waist")
		if waist then
			waist.Transform = currentOffsets[player].Waist * waist.Transform
			lastAppliedOffsets[player].Waist = currentOffsets[player].Waist
		end
		
		timeSinceLastSend += deltaTime
		if timeSinceLastSend >= UPDATE_RATE then
			timeSinceLastSend = 0
			remote:FireServer(pitch, yaw)
		end
	end
	
	-- Other Players
	for otherPlayer, angles in pairs(targetAngles) do
		if otherPlayer.Character and otherPlayer.Character:FindFirstChild("HumanoidRootPart") then
			local hrp = otherPlayer.Character.HumanoidRootPart
			initPlayerOffsets(otherPlayer)
			
			local targetVelocity = hrp.Velocity
			local smoothVelocity = smoothedVelocities[otherPlayer] or targetVelocity
			smoothVelocity = smoothVelocity:Lerp(targetVelocity, deltaTime * 8)
			smoothedVelocities[otherPlayer] = smoothVelocity
			
			local relativeVelocity = hrp.CFrame:VectorToObjectSpace(smoothVelocity)
			local leanForward = clampAngle(relativeVelocity.Z * LEAN_AMOUNT, -MAX_LEAN, MAX_LEAN)
			local leanSide = clampAngle(-relativeVelocity.X * LEAN_AMOUNT, -MAX_LEAN, MAX_LEAN)
			
			local lookRoll = -angles.yaw * 0.15
			
			local targetNeck = CFrame.Angles(angles.pitch * 0.6, angles.yaw * 0.6, lookRoll * 0.6)
			local targetWaist = CFrame.Angles((angles.pitch * 0.4) + leanForward, angles.yaw * 0.4, (lookRoll * 0.4) + leanSide)
			
			currentOffsets[otherPlayer].Neck = currentOffsets[otherPlayer].Neck:Lerp(targetNeck, deltaTime * 8)
			currentOffsets[otherPlayer].Waist = currentOffsets[otherPlayer].Waist:Lerp(targetWaist, deltaTime * 8)
			
			local neck = getMotor6D(otherPlayer.Character, "Neck")
			if neck then
				neck.Transform = currentOffsets[otherPlayer].Neck * neck.Transform
				lastAppliedOffsets[otherPlayer].Neck = currentOffsets[otherPlayer].Neck
			end
			
			local waist = getMotor6D(otherPlayer.Character, "Waist")
			if waist then
				waist.Transform = currentOffsets[otherPlayer].Waist * waist.Transform
				lastAppliedOffsets[otherPlayer].Waist = currentOffsets[otherPlayer].Waist
			end
		end
	end
end)
