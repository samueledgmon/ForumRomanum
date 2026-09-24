local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local TableEvents = ReplicatedStorage:WaitForChild("GameTableEvents")
local OpenGameMenu = TableEvents:WaitForChild("OpenGameMenu")
local JoinGameTable = TableEvents:WaitForChild("JoinGameTable")

local hoverHighlight: Highlight? = nil
local hoverGui: BillboardGui? = nil

local function cleanupHover()
	if hoverHighlight then
		hoverHighlight:Destroy()
		hoverHighlight = nil
	end
	if hoverGui then
		hoverGui:Destroy()
		hoverGui = nil
	end
end

local function applyHoverVisuals(targetModel: Model)
	cleanupHover()
	
	hoverHighlight = Instance.new("Highlight")
	hoverHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
	hoverHighlight.OutlineTransparency = 0
	hoverHighlight.FillTransparency = 1
	hoverHighlight.Adornee = targetModel
	hoverHighlight.Parent = targetModel
	
	hoverGui = Instance.new("BillboardGui")
	hoverGui.Name = "GameTablePrompt"
	hoverGui.Adornee = targetModel.PrimaryPart or targetModel:FindFirstChild("Table")
	hoverGui.Size = UDim2.new(0, 150, 0, 40)
	hoverGui.StudsOffset = Vector3.new(0, 3, 0)
	hoverGui.AlwaysOnTop = true
	
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	
	local selected = targetModel:GetAttribute("SelectedGame")
	label.Text = selected and ("Join " .. selected) or "Play a Game"
	
	label.TextColor3 = Color3.new(1, 1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 2
	stroke.Parent = label
	
	label.Parent = hoverGui
	hoverGui.Parent = PlayerGui
end

local tableClickDetectors = {}

local function setTablesClickable(isClickable)
	for _, cd in ipairs(tableClickDetectors) do
		cd.MaxActivationDistance = isClickable and 15 or 0
	end
end

local matchUI = nil
local function destroyMatchUI()
	if matchUI then matchUI:Destroy() matchUI = nil end
end

local function createMatchUI()
	destroyMatchUI()
	matchUI = Instance.new("ScreenGui")
	matchUI.Name = "GameTableMatchUI"
	matchUI.ResetOnSpawn = false
	
	local xBtn = Instance.new("TextButton")
	xBtn.Size = UDim2.new(0, 50, 0, 50)
	xBtn.Position = UDim2.new(0.5, -25, 1, -150)
	xBtn.BackgroundColor3 = Color3.new(1, 0.3, 0.3)
	xBtn.Text = "X"
	xBtn.TextColor3 = Color3.new(1, 1, 1)
	xBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	xBtn.TextSize = 30
	Instance.new("UICorner", xBtn).CornerRadius = UDim.new(1, 0)
	xBtn.Parent = matchUI
	
	local confirmFrame = Instance.new("Frame")
	confirmFrame.Size = UDim2.new(0, 400, 0, 150)
	confirmFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	confirmFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	confirmFrame.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	confirmFrame.Visible = false
	Instance.new("UICorner", confirmFrame).CornerRadius = UDim.new(0, 8)
	Instance.new("UIStroke", confirmFrame).Color = Color3.new(1, 1, 1)
	confirmFrame.Parent = matchUI
	
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 0, 80)
	label.Position = UDim2.new(0, 10, 0, 10)
	label.BackgroundTransparency = 1
	label.Text = "Are you sure you want to back out? If a match is active, you will forfeit."
	label.TextColor3 = Color3.new(1, 1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.Parent = confirmFrame
	
	local yesBtn = Instance.new("TextButton")
	yesBtn.Size = UDim2.new(0, 100, 0, 40)
	yesBtn.Position = UDim2.new(0.25, 0, 1, -20)
	yesBtn.AnchorPoint = Vector2.new(0.5, 1)
	yesBtn.BackgroundColor3 = Color3.new(0.305, 0.772, 0.203)
	yesBtn.Text = "Yes"
	yesBtn.TextColor3 = Color3.new(1, 1, 1)
	yesBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	yesBtn.TextSize = 24
	Instance.new("UICorner", yesBtn).CornerRadius = UDim.new(0, 4)
	yesBtn.Parent = confirmFrame
	
	local noBtn = Instance.new("TextButton")
	noBtn.Size = UDim2.new(0, 100, 0, 40)
	noBtn.Position = UDim2.new(0.75, 0, 1, -20)
	noBtn.AnchorPoint = Vector2.new(0.5, 1)
	noBtn.BackgroundColor3 = Color3.new(1, 0.3, 0.3)
	noBtn.Text = "No"
	noBtn.TextColor3 = Color3.new(1, 1, 1)
	noBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	noBtn.TextSize = 24
	Instance.new("UICorner", noBtn).CornerRadius = UDim.new(0, 4)
	noBtn.Parent = confirmFrame
	
	xBtn.MouseButton1Click:Connect(function()
		confirmFrame.Visible = true
	end)
	
	noBtn.MouseButton1Click:Connect(function()
		confirmFrame.Visible = false
	end)
	
	yesBtn.MouseButton1Click:Connect(function()
		confirmFrame.Visible = false
		xBtn.Visible = false
		
		local TableEvents = ReplicatedStorage:WaitForChild("GameTableEvents")
		local LeaveGameTable = TableEvents:WaitForChild("LeaveGameTable")
		LeaveGameTable:FireServer()
	end)
	
	matchUI.Parent = PlayerGui
end

local function bindSittingLogic(char)
	local humanoid = char:WaitForChild("Humanoid")
	humanoid:GetPropertyChangedSignal("Sit"):Connect(function()
		if humanoid.Sit and humanoid.SeatPart and humanoid.SeatPart.Parent and humanoid.SeatPart.Parent.Name == "GameTable" then
			cleanupHover()
			setTablesClickable(false)
			createMatchUI()
		else
			setTablesClickable(true)
			destroyMatchUI()
		end
	end)
end

if Player.Character then
	task.spawn(bindSittingLogic, Player.Character)
end
Player.CharacterAdded:Connect(bindSittingLogic)

local function setupHoverLogic()
	local GameTables = Workspace:WaitForChild("GameTables")
	for _, gameTable in ipairs(GameTables:GetChildren()) do
		if gameTable:IsA("Model") and gameTable.Name == "GameTable" then
			local tablePart = gameTable.PrimaryPart or gameTable:FindFirstChild("Table")
			if not tablePart then
				tablePart = gameTable:WaitForChild("Table", 5)
			end
			
			local cd = if tablePart then tablePart:WaitForChild("ClickDetector", 5) else nil
			
			if cd then
				table.insert(tableClickDetectors, cd)
				
				cd.MouseHoverEnter:Connect(function()
					-- Double check sit state just in case
					local char = Player.Character
					if char then
						local hum = char:FindFirstChildOfClass("Humanoid")
						if hum and hum.Sit then return end
					end
					
					applyHoverVisuals(gameTable)
				end)
				
				cd.MouseHoverLeave:Connect(function()
					cleanupHover()
				end)
			end
		end
	end
end

-- =====================================
-- UI CREATION (Vanilla instances based on ui_rules.md)
-- =====================================
local function createGameMenu(gameTable: Model, games: {string})
	local sg = Instance.new("ScreenGui")
	sg.Name = "GameTableMenu"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	
	-- Dark overlay
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.new(0, 0, 0)
	bg.BackgroundTransparency = 0.5
	bg.Parent = sg
	
	-- Main Container (Dark Brown)
	local container = Instance.new("Frame")
	container.Size = UDim2.new(0, 300, 0, 400)
	container.Position = UDim2.new(0.5, 0, 0.5, 0)
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	container.Parent = sg
	
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, 8)
	uiCorner.Parent = container
	
	local uiStroke = Instance.new("UIStroke")
	uiStroke.Color = Color3.new(1, 1, 1)
	uiStroke.Thickness = 2
	uiStroke.Parent = container
	
	-- Title
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 50)
	title.BackgroundTransparency = 1
	title.Text = "Select a Game"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	title.TextSize = 30
	title.Parent = container
	
	-- Scrolling List
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -20, 1, -120)
	scroll.Position = UDim2.new(0, 10, 0, 60)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 6
	scroll.Parent = container
	
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll
	
	-- Close Button
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 100, 0, 35)
	closeBtn.Position = UDim2.new(0.5, 0, 1, -10)
	closeBtn.AnchorPoint = Vector2.new(0.5, 1)
	closeBtn.BackgroundColor3 = Color3.new(1, 0.3, 0.3) -- Red
	closeBtn.Text = "Cancel"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	closeBtn.TextSize = 20
	closeBtn.Parent = container
	
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 4)
	closeCorner.Parent = closeBtn
	
	closeBtn.MouseButton1Click:Connect(function()
		sg:Destroy()
	end)
	
	-- Generate Game Buttons
	for i, gameName in ipairs(games) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -20, 0, 40)
		btn.BackgroundColor3 = Color3.new(0.3, 0.15, 0.1) -- Dark Brown button
		btn.Text = gameName
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular)
		btn.TextSize = 22
		btn.Parent = scroll
		
		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 4)
		btnCorner.Parent = btn
		
		btn.MouseButton1Click:Connect(function()
			sg:Destroy()
			local success = JoinGameTable:InvokeServer(gameTable, gameName)
			if not success then
				warn("[GameTable] Failed to join game (Seat might be taken).")
			end
		end)
	end
	
	-- Adjust scroll canvas size
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		scroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y)
	end)
	
	sg.Parent = PlayerGui
end

OpenGameMenu.OnClientEvent:Connect(function(gameTable, games)
	createGameMenu(gameTable, games)
end)

setupHoverLogic()

