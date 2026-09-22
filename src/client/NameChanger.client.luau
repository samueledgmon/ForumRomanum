local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Names = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Names"))
local EventsFolder = ReplicatedStorage:WaitForChild("NameChangerEvents")
local ShowUIEvent = EventsFolder:WaitForChild("ShowUI")
local SubmitNameEvent = EventsFolder:WaitForChild("SubmitName")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local uiGenerated = false
local selectedName = nil

-- UI References
local ScreenGui
local Background
local Container
local NameListContainer
local SelectedLabel
local SubmitButton

local function createUI()
	if uiGenerated then return end
	uiGenerated = true

	ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "NameChangerGui"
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
	Container.Size = UDim2.new(0, 400, 0, 500)
	Container.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	Container.Parent = Background

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = Container

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.337, 0.517, 0.592)
	stroke.Thickness = 4.4
	stroke.Parent = Container

	local strokeGradient = Instance.new("UIGradient")
	strokeGradient.Rotation = 45
	strokeGradient.Parent = stroke

	-- Title
	local Title = Instance.new("TextLabel")
	Title.Size = UDim2.new(1, 0, 0, 50)
	Title.Position = UDim2.new(0, 0, 0, 10)
	Title.BackgroundTransparency = 1
	Title.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	Title.Text = "SELECT YOUR PRAENOMEN"
	Title.TextColor3 = Color3.new(1, 1, 1)
	Title.TextSize = 24
	Title.Parent = Container

	-- Selected Name Display
	SelectedLabel = Instance.new("TextLabel")
	SelectedLabel.Size = UDim2.new(1, 0, 0, 30)
	SelectedLabel.Position = UDim2.new(0, 0, 0, 60)
	SelectedLabel.BackgroundTransparency = 1
	SelectedLabel.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular)
	SelectedLabel.Text = "Selected: None"
	SelectedLabel.TextColor3 = Color3.new(0.8, 0.8, 0.8)
	SelectedLabel.TextSize = 18
	SelectedLabel.Parent = Container

	-- Lists Container
	NameListContainer = Instance.new("Frame")
	NameListContainer.Size = UDim2.new(0.9, 0, 0.6, 0)
	NameListContainer.Position = UDim2.new(0.05, 0, 0.2, 0)
	NameListContainer.BackgroundTransparency = 1
	NameListContainer.Parent = Container

	local function createList(titleText, namesList, xPosition)
		local ListWrapper = Instance.new("Frame")
		ListWrapper.Size = UDim2.new(0.48, 0, 1, 0)
		ListWrapper.Position = UDim2.new(xPosition, 0, 0, 0)
		ListWrapper.BackgroundTransparency = 1
		ListWrapper.Parent = NameListContainer

		local ListTitle = Instance.new("TextLabel")
		ListTitle.Size = UDim2.new(1, 0, 0, 20)
		ListTitle.Position = UDim2.new(0, 0, 0, 0)
		ListTitle.BackgroundTransparency = 1
		ListTitle.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
		ListTitle.Text = titleText
		ListTitle.TextColor3 = Color3.new(0.8, 0.8, 0.8)
		ListTitle.TextSize = 18
		ListTitle.Parent = ListWrapper

		local ScrollFrame = Instance.new("ScrollingFrame")
		ScrollFrame.Size = UDim2.new(1, 0, 1, -25)
		ScrollFrame.Position = UDim2.new(0, 0, 0, 25)
		ScrollFrame.BackgroundTransparency = 1
		ScrollFrame.ScrollBarThickness = 6
		ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
		ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		ScrollFrame.Parent = ListWrapper

		local listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 5)
		listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		listLayout.Parent = ScrollFrame

		for _, nameString in ipairs(namesList) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0.9, 0, 0, 30)
			btn.BackgroundColor3 = Color3.new(0.3, 0.15, 0.1)
			btn.Text = nameString
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular)
			btn.TextSize = 18
			btn.Parent = ScrollFrame

			local btnCorner = Instance.new("UICorner")
			btnCorner.CornerRadius = UDim.new(0, 4)
			btnCorner.Parent = btn

			btn.MouseButton1Click:Connect(function()
				selectedName = nameString
				SelectedLabel.Text = "Selected: " .. selectedName
				SelectedLabel.TextColor3 = Color3.new(1, 1, 1)
			end)
		end
	end

	createList("Masculine", Names.MaleList, 0)
	createList("Feminine", Names.FemaleList, 0.52)

	-- Submit Button
	SubmitButton = Instance.new("TextButton")
	SubmitButton.Size = UDim2.new(0.6, 0, 0, 50)
	SubmitButton.AnchorPoint = Vector2.new(0.5, 0)
	SubmitButton.Position = UDim2.new(0.5, 0, 0.85, 0)
	SubmitButton.BackgroundColor3 = Color3.new(0.305, 0.772, 0.203)
	SubmitButton.Text = "Change Name"
	SubmitButton.TextColor3 = Color3.new(1, 1, 1)
	SubmitButton.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	SubmitButton.TextSize = 22
	SubmitButton.Parent = Container

	local submitCorner = Instance.new("UICorner")
	submitCorner.CornerRadius = UDim.new(0, 8)
	submitCorner.Parent = SubmitButton

	SubmitButton.MouseButton1Click:Connect(function()
		if selectedName then
			SubmitButton.Text = "Submitting..."
			SubmitNameEvent:FireServer(selectedName)
		else
			SelectedLabel.TextColor3 = Color3.new(1, 0.3, 0.3)
			SelectedLabel.Text = "Please select a name first!"
		end
	end)
end

-- Toggling functionality
local function toggleUI(visible: boolean)
	if not uiGenerated then
		createUI()
	end
	
	ScreenGui.Enabled = visible
	
	if visible then
		selectedName = nil
		if SelectedLabel then
			SelectedLabel.Text = "Selected: None"
			SelectedLabel.TextColor3 = Color3.new(0.8, 0.8, 0.8)
		end
		if SubmitButton then
			SubmitButton.Text = "Change Name"
		end
	end
end

-- Hook up Events
ShowUIEvent.OnClientEvent:Connect(function()
	toggleUI(true)
end)

SubmitNameEvent.OnClientEvent:Connect(function(success)
	if success then
		toggleUI(false)
	else
		SubmitButton.Text = "Change Name"
		SelectedLabel.TextColor3 = Color3.new(1, 0.3, 0.3)
		SelectedLabel.Text = "Error: Invalid Name. Try again."
	end
end)

-- Optional: Expose global function for future systems to toggle UI
_G.ToggleNameChanger = toggleUI

