local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- Require the shared config from ReplicatedStorage
local CuriaDoorConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CuriaDoorConfig"))
local WHITELISTED_USERNAMES = CuriaDoorConfig.WHITELISTED_USERNAMES

local DOOR_NAME = "CuriaDoors"

local function setupDoor()
	local curiaDoor = Workspace:WaitForChild(DOOR_NAME)

	-- If the player is not whitelisted, we just return and don't create any interactions
	if not table.find(WHITELISTED_USERNAMES, LocalPlayer.Name) then
		return
	end

	-- Wait for the RemoteEvent created by the server
	local toggleEvent = curiaDoor:WaitForChild("ToggleCuriaDoor")

	-- Create ClickDetector locally
	local clickDetector = Instance.new("ClickDetector")
	clickDetector.MaxActivationDistance = 20
	clickDetector.CursorIcon = "" -- No special cursor, or leave as default
	clickDetector.Parent = curiaDoor

	-- Highlight setup
	local highlight = Instance.new("Highlight")
	highlight.Adornee = curiaDoor
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.Enabled = false
	highlight.Parent = curiaDoor

	-- Hover effects for the Highlight
	clickDetector.MouseHoverEnter:Connect(function()
		highlight.Enabled = true
	end)

	clickDetector.MouseHoverLeave:Connect(function()
		highlight.Enabled = false
	end)

	clickDetector.MouseClick:Connect(function()
		-- Tell the server to toggle the door
		toggleEvent:FireServer()
	end)
end

-- Run setup in a separate thread so it doesn't yield other scripts if the door hasn't loaded yet
task.spawn(setupDoor)

