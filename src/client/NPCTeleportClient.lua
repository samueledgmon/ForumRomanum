--!strict
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")

local player = Players.LocalPlayer

local NPCTeleportClient = {}

local TAG_NAME = "Teleport"
local MAX_DISTANCE = 20
local BILLBOARD_OFFSET = Vector3.new(0, 3.25, 0)

local highlight: Highlight? = nil
local billboard: BillboardGui? = nil
local label: TextLabel? = nil
local lastHoverTarget: Instance? = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Blacklist
rayParams.IgnoreWater = true

local activeUI: ScreenGui? = nil
local boundNPCs: {[Instance]: boolean} = {}

local function findRootFromHit(hit: Instance): Instance?
	local current: Instance? = hit
	while current do
		if CollectionService:HasTag(current, TAG_NAME) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function getAdorneePart(root: Instance): BasePart?
	if root:IsA("Model") then
		local head = root:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head :: BasePart
		end
		return root.PrimaryPart or root:FindFirstChildWhichIsA("BasePart") :: BasePart
	elseif root:IsA("BasePart") then
		return root :: BasePart
	end
	return nil
end

local function getClickPart(root: Instance): Instance?
	return root
end

local function getTargetDetails(root: Instance): (number, string)
	local placeId = root:GetAttribute("PlaceId") or 0
	local gameName = root:GetAttribute("GameName") or "Unknown Region"
	return placeId :: number, gameName :: string
end

local function ensureHoverUI()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then return end

	if not highlight or highlight.Parent ~= pg then
		if highlight then highlight:Destroy() end
		highlight = Instance.new("Highlight")
		highlight.Enabled = false
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.OutlineTransparency = 0
		highlight.FillTransparency = 1
		highlight.Parent = pg
	end

	if not billboard or billboard.Parent ~= pg then
		if billboard then billboard:Destroy() end
		billboard = Instance.new("BillboardGui")
		billboard.Enabled = false
		billboard.AlwaysOnTop = true
		billboard.Size = UDim2.fromOffset(280, 60)
		billboard.StudsOffsetWorldSpace = BILLBOARD_OFFSET
		billboard.MaxDistance = MAX_DISTANCE
		billboard.Parent = pg

		label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Fondamento
		label.TextColor3 = Color3.fromRGB(235, 220, 180)
		label.TextScaled = true
		label.TextWrapped = true
		label.RichText = true
		label.TextStrokeTransparency = 0.55
		label.Parent = billboard
	end
end

local function clearHover()
	if highlight then
		highlight.Enabled = false
		highlight.Adornee = nil
	end
	if billboard then
		billboard.Enabled = false
		billboard.Adornee = nil
	end
	if label then
		label.Text = ""
	end
end

local function setHover(root: Instance, adornee: BasePart)
	if not (highlight and billboard and label) then return end
	local _, gameName = getTargetDetails(root)
	label.Text = string.format("<b>Travel</b> %s", gameName)
	highlight.Adornee = root
	highlight.Enabled = true
	billboard.Adornee = adornee
	billboard.Enabled = true
end

local function getHoverTarget(): Instance?
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local mousePos = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
	local char = player.Character
	if char then
		rayParams.FilterDescendantsInstances = { char }
	else
		rayParams.FilterDescendantsInstances = {}
	end
	local result = workspace:Raycast(ray.Origin, ray.Direction * 500, rayParams)
	return result and result.Instance or nil
end

local function closeUI()
	if activeUI then
		local frame = activeUI:FindFirstChild("MainFrame")
		if frame then
			local t = TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = UDim2.fromOffset(0, 0)})
			t:Play()
			t.Completed:Wait()
		end
		activeUI:Destroy()
		activeUI = nil
	end
end

local function createTeleportUI(placeId: number, gameName: string)
	closeUI()

	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then return end

	local sg = Instance.new("ScreenGui")
	sg.Name = "TeleportPromptGui"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None
	sg.Parent = pg
	activeUI = sg

	local dimmer = Instance.new("Frame")
	dimmer.Name = "Dimmer"
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.BackgroundColor3 = Color3.new(0, 0, 0)
	dimmer.BackgroundTransparency = 1
	dimmer.Parent = sg

	TweenService:Create(dimmer, TweenInfo.new(0.3), {BackgroundTransparency = 0.5}):Play()

	local main = Instance.new("Frame")
	main.Name = "MainFrame"
	main.AnchorPoint = Vector2.new(0.5, 0.5)
	main.Position = UDim2.fromScale(0.5, 0.5)
	main.Size = UDim2.fromOffset(0, 0)
	main.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	main.ClipsDescendants = true
	main.Parent = sg

	local targetSize = UDim2.fromOffset(400, 220)
	TweenService:Create(main, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = targetSize}):Play()

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = main

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.59, 0.47, 0.33)
	stroke.Thickness = 3.1
	stroke.Parent = main

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.9, 0.2)
	title.Position = UDim2.fromScale(0.05, 0.1)
	title.BackgroundTransparency = 1
	title.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	title.Text = "Travel to " .. gameName .. "?"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextScaled = true
	title.Parent = main

	local desc = Instance.new("TextLabel")
	desc.Name = "Desc"
	desc.Size = UDim2.fromScale(0.9, 0.2)
	desc.Position = UDim2.fromScale(0.05, 0.4)
	desc.BackgroundTransparency = 1
	desc.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	desc.Text = "Do you wish to travel to this destination?"
	desc.TextColor3 = Color3.new(0.8, 0.8, 0.8)
	desc.TextScaled = true
	desc.TextWrapped = true
	desc.Parent = main

	-- Travel Button
	local travelBtn = Instance.new("TextButton")
	travelBtn.Name = "TravelButton"
	travelBtn.Size = UDim2.fromScale(0.35, 0.2)
	travelBtn.Position = UDim2.fromScale(0.1, 0.7)
	travelBtn.BackgroundColor3 = Color3.new(0.30, 0.77, 0.20)
	travelBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	travelBtn.Text = "Travel"
	travelBtn.TextColor3 = Color3.new(1, 1, 1)
	travelBtn.TextScaled = true
	travelBtn.Parent = main

	local travelCorner = Instance.new("UICorner")
	travelCorner.CornerRadius = UDim.new(0, 8)
	travelCorner.Parent = travelBtn

	local travelStroke = Instance.new("UIStroke")
	travelStroke.Color = Color3.new(0, 0, 0)
	travelStroke.Thickness = 1.3
	travelStroke.Transparency = 0.68
	travelStroke.Parent = travelBtn

	local travelGradient = Instance.new("UIGradient")
	travelGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), 
		ColorSequenceKeypoint.new(0.27, Color3.new(0.95, 0.95, 0.95)), 
		ColorSequenceKeypoint.new(0.5, Color3.new(0.73, 0.73, 0.73)), 
		ColorSequenceKeypoint.new(0.76, Color3.new(0.99, 0.99, 0.99)), 
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
	})
	travelGradient.Rotation = 90
	travelGradient.Parent = travelBtn

	-- Cancel Button
	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Name = "CancelButton"
	cancelBtn.Size = UDim2.fromScale(0.35, 0.2)
	cancelBtn.Position = UDim2.fromScale(0.55, 0.7)
	cancelBtn.BackgroundColor3 = Color3.new(0.66, 0.10, 0.10)
	cancelBtn.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	cancelBtn.Text = "Cancel"
	cancelBtn.TextColor3 = Color3.new(1, 1, 1)
	cancelBtn.TextScaled = true
	cancelBtn.Parent = main

	local cancelCorner = Instance.new("UICorner")
	cancelCorner.CornerRadius = UDim.new(0, 8)
	cancelCorner.Parent = cancelBtn

	local cancelStroke = Instance.new("UIStroke")
	cancelStroke.Color = Color3.new(0, 0, 0)
	cancelStroke.Thickness = 1.3
	cancelStroke.Transparency = 0.68
	cancelStroke.Parent = cancelBtn

	local cancelGradient = Instance.new("UIGradient")
	cancelGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), 
		ColorSequenceKeypoint.new(0.27, Color3.new(0.95, 0.95, 0.95)), 
		ColorSequenceKeypoint.new(0.5, Color3.new(0.73, 0.73, 0.73)), 
		ColorSequenceKeypoint.new(0.76, Color3.new(0.99, 0.99, 0.99)), 
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
	})
	cancelGradient.Rotation = 90
	cancelGradient.Parent = cancelBtn

	-- Events
	cancelBtn.MouseButton1Click:Connect(closeUI)
	
	travelBtn.MouseButton1Click:Connect(function()
		travelBtn.Text = "Traveling..."
		travelBtn.Active = false
		cancelBtn.Active = false
		if placeId > 0 then
			TeleportService:Teleport(placeId, player)
		else
			warn("Invalid PlaceId for Teleport")
			task.delay(1, closeUI)
		end
	end)
end

local function onNPCClicked(npc: Instance)
	if activeUI then return end
	local placeId, gameName = getTargetDetails(npc)
	createTeleportUI(placeId, gameName)
end

local function bindNPC(npc: Instance)
	if boundNPCs[npc] then return end
	
	local clickTarget = getClickPart(npc)
	if not clickTarget then return end

	local cd = clickTarget:FindFirstChildOfClass("ClickDetector")
	if not cd then
		cd = Instance.new("ClickDetector")
		cd.MaxActivationDistance = MAX_DISTANCE
		cd.Parent = clickTarget
	end

	boundNPCs[npc] = true
	cd.MouseClick:Connect(function(plyr)
		if plyr == player then
			onNPCClicked(npc)
		end
	end)
end

function NPCTeleportClient.Start()
	-- Bind existing
	for _, npc in ipairs(CollectionService:GetTagged(TAG_NAME)) do
		bindNPC(npc)
	end

	-- Bind future
	CollectionService:GetInstanceAddedSignal(TAG_NAME):Connect(bindNPC)
	CollectionService:GetInstanceRemovedSignal(TAG_NAME):Connect(function(npc)
		boundNPCs[npc] = nil
	end)

	-- Hover loop
	RunService.RenderStepped:Connect(function()
		if activeUI then
			clearHover()
			return
		end

		ensureHoverUI()

		local target = getHoverTarget()
		if target == lastHoverTarget then return end
		lastHoverTarget = target

		if not target then
			clearHover()
			return
		end

		local root = findRootFromHit(target)
		if not root then
			clearHover()
			return
		end

		local adornee = getAdorneePart(root)
		if not adornee then
			clearHover()
			return
		end

		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - adornee.Position).Magnitude > MAX_DISTANCE then
			clearHover()
			return
		end

		setHover(root, adornee)
	end)

	player.CharacterAdded:Connect(function()
		lastHoverTarget = nil
		clearHover()
		closeUI()
	end)
end

return NPCTeleportClient

