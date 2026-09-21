local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Create the UnreliableRemoteEvent if it doesn't exist.
-- UnreliableRemoteEvent is perfect for fast, continuous data where dropped packets don't matter.
local remoteName = "CharacterControllerPlusReplication"
local remote = ReplicatedStorage:FindFirstChild(remoteName)

if not remote then
	remote = Instance.new("UnreliableRemoteEvent")
	remote.Name = remoteName
	remote.Parent = ReplicatedStorage
end

-- Server acts purely as a relay. No heavy math happens here.
remote.OnServerEvent:Connect(function(player, pitch, yaw)
	-- Basic sanity checks to prevent exploiters from sending bad data
	if type(pitch) ~= "number" or type(yaw) ~= "number" then return end
	
	-- Clamp to prevent impossible/broken rotations
	pitch = math.clamp(pitch, -math.pi/2, math.pi/2)
	yaw = math.clamp(yaw, -math.pi/2, math.pi/2)
	
	-- Relay to all other clients EXCEPT the one who sent it
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player then
			remote:FireClient(otherPlayer, player, pitch, yaw)
		end
	end
end)

