--!strict
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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
	
	local destName = root:GetAttribute("DestinationName")
	if destName and destName ~= "" then
		label.Text = `<b>Travel to</b> {destName}`
	else
		label.Text = "<b>Travel!</b>"
	end
	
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

local function onNPCClicked(npc: Instance)
	local destName = npc:GetAttribute("DestinationName") or "Unknown Destination"
	local placeId = npc:GetAttribute("PlaceId")
	
	if not placeId then
		warn("No PlaceId attribute set on Teleport NPC!")
		return
	end
	
	if type(_G.ToggleTeleport) == "function" then
		_G.ToggleTeleport(true, destName, placeId)
	else
		warn("ToggleTeleport global function not found!")
	end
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
		-- We can check if the Teleport UI is open, if so, clear hover
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local gui = pg and pg:FindFirstChild("TeleportGui")
		if gui and gui.Enabled then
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
	end)
end

return NPCTeleportClient

