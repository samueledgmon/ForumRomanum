local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DataEvents = ReplicatedStorage:WaitForChild("DataEvents")
local UpdateHUDEvent = DataEvents:WaitForChild("UpdateHUD")

-- Create the UI
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PlayerHUD"
ScreenGui.ResetOnSpawn = false
ScreenGui.ScreenInsets = Enum.ScreenInsets.None
ScreenGui.Parent = playerGui

local Container = Instance.new("Frame")
Container.Name = "InfoContainer"
Container.Size = UDim2.new(0, 250, 0, 80)
Container.Position = UDim2.new(0, 20, 1, -100) -- Bottom left corner with some padding
Container.BackgroundColor3 = Color3.new(0, 0, 0)
Container.BackgroundTransparency = 0.5
Container.Parent = ScreenGui

local UICorner = Instance.new("UICorner")
UICorner.CornerRadius = UDim.new(0, 8)
UICorner.Parent = Container

local UIStroke = Instance.new("UIStroke")
UIStroke.Color = Color3.new(1, 1, 1) -- White rim
UIStroke.Thickness = 2
UIStroke.Parent = Container

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 5)
UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
UIListLayout.Parent = Container

local NameLabel = Instance.new("TextLabel")
NameLabel.Name = "NameLabel"
NameLabel.Size = UDim2.new(1, -20, 0, 30)
NameLabel.BackgroundTransparency = 1
NameLabel.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
NameLabel.Text = "Name: Not Initialized"
NameLabel.TextColor3 = Color3.new(1, 1, 1)
NameLabel.TextSize = 20
NameLabel.TextXAlignment = Enum.TextXAlignment.Left
NameLabel.Parent = Container

local DenariiLabel = Instance.new("TextLabel")
DenariiLabel.Name = "DenariiLabel"
DenariiLabel.Size = UDim2.new(1, -20, 0, 30)
DenariiLabel.BackgroundTransparency = 1
DenariiLabel.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular)
DenariiLabel.Text = "Denarii: Not Initialized"
DenariiLabel.TextColor3 = Color3.new(1, 0.8, 0.2) -- Gold text
DenariiLabel.TextSize = 18
DenariiLabel.TextXAlignment = Enum.TextXAlignment.Left
DenariiLabel.Parent = Container

-- Listen for updates
UpdateHUDEvent.OnClientEvent:Connect(function(data)
	print("[Client Datastore Update]:")
	for key, value in pairs(data) do
		print(`  {key}: {value}`)
	end
	
	if data.RoleplayName and data.RoleplayName ~= "" then
		NameLabel.Text = "Name: " .. data.RoleplayName
	else
		NameLabel.Text = "Name: Not Initialized"
	end
	
	if data.Denarii ~= nil then
		DenariiLabel.Text = "Denarii: " .. tostring(data.Denarii)
	else
		DenariiLabel.Text = "Denarii: Not Initialized"
	end
end)

