local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local uiGenerated = false
local currentPlaceId = nil

local ScreenGui
local Background
local Container
local Title
local ConfirmButton
local CancelButton

local function createUI()
	if uiGenerated then return end
	uiGenerated = true

	ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "TeleportGui"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ScreenInsets = Enum.ScreenInsets.None
	ScreenGui.Enabled = false
	ScreenGui.Parent = playerGui

	-- Dark semi-transparent background
	Background = Instance.new("Frame")
	Background.Size = UDim2.new(1, 0, 1, 0)
	Background.BackgroundColor3 = Color3.new(0, 0, 0)
	Background.BackgroundTransparency = 0.5
	Background.Parent = ScreenGui

	-- Main Container matching Hub style
	Container = Instance.new("Frame")
	Container.AnchorPoint = Vector2.new(0.5, 0.5)
	Container.Position = UDim2.new(0.5, 0, 0.5, 0)
	Container.Size = UDim2.new(0, 300, 0, 200)
	Container.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	Container.Parent = Background

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = Container

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.337, 0.517, 0.592)
	stroke.Thickness = 4.4
	stroke.Parent = Container

	-- Title
	Title = Instance.new("TextLabel")
	Title.Size = UDim2.new(1, -20, 0, 80)
	Title.Position = UDim2.new(0, 10, 0, 10)
	Title.BackgroundTransparency = 1
	Title.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	Title.Text = "Travel to Destination?"
	Title.TextColor3 = Color3.new(1, 1, 1)
	Title.TextSize = 22
	Title.TextWrapped = true
	Title.Parent = Container

	-- Confirm Button
	ConfirmButton = Instance.new("TextButton")
	ConfirmButton.Size = UDim2.new(0.4, 0, 0, 50)
	ConfirmButton.AnchorPoint = Vector2.new(0, 1)
	ConfirmButton.Position = UDim2.new(0.05, 0, 0.9, 0)
	ConfirmButton.BackgroundColor3 = Color3.new(0.305, 0.772, 0.203)
	ConfirmButton.Text = "Yes"
	ConfirmButton.TextColor3 = Color3.new(1, 1, 1)
	ConfirmButton.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	ConfirmButton.TextSize = 22
	ConfirmButton.Parent = Container

	local confirmCorner = Instance.new("UICorner")
	confirmCorner.CornerRadius = UDim.new(0, 8)
	confirmCorner.Parent = ConfirmButton

	-- Cancel Button
	CancelButton = Instance.new("TextButton")
	CancelButton.Size = UDim2.new(0.4, 0, 0, 50)
	CancelButton.AnchorPoint = Vector2.new(1, 1)
	CancelButton.Position = UDim2.new(0.95, 0, 0.9, 0)
	CancelButton.BackgroundColor3 = Color3.new(0.772, 0.2, 0.2)
	CancelButton.Text = "No"
	CancelButton.TextColor3 = Color3.new(1, 1, 1)
	CancelButton.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	CancelButton.TextSize = 22
	CancelButton.Parent = Container

	local cancelCorner = Instance.new("UICorner")
	cancelCorner.CornerRadius = UDim.new(0, 8)
	cancelCorner.Parent = CancelButton

	ConfirmButton.MouseButton1Click:Connect(function()
		if currentPlaceId then
			ConfirmButton.Text = "Loading..."
			TeleportService:Teleport(currentPlaceId, player)
		end
	end)
	
	CancelButton.MouseButton1Click:Connect(function()
		ScreenGui.Enabled = false
	end)
end

local function toggleUI(visible: boolean, destName: string?, placeId: number?)
	if not uiGenerated then
		createUI()
	end
	
	if visible then
		currentPlaceId = placeId
		Title.Text = `Travel to {destName or "Unknown Destination"}?`
		ConfirmButton.Text = "Yes"
	end
	
	ScreenGui.Enabled = visible
end

_G.ToggleTeleport = toggleUI

