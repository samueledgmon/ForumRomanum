--!strict
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BookConfig = require(Shared:WaitForChild("BookConfig"))

local BookSystemClient = {}

local player = Players.LocalPlayer

-- =========================
-- Hover Logic Setup
-- =========================
local DEFAULT_ACTION = "Read"
local ACTION_VALUE_NAME = "ActionText"
local MAX_DISTANCE = 20
local BILLBOARD_OFFSET = Vector3.new(0, 3.25, 0)

local highlight: Highlight? = nil
local billboard: BillboardGui? = nil
local label: TextLabel? = nil
local lastHoverTarget: Instance? = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Blacklist
rayParams.IgnoreWater = true

local function findRootFromHit(hit: Instance): Instance?
	local current: Instance? = hit
	while current do
		if (current:IsA("Model") or current:IsA("BasePart")) and current:FindFirstChild(ACTION_VALUE_NAME) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function getDisplayPart(root: Instance): BasePart?
	if root:IsA("Model") then
		local m = root :: Model
		if m.PrimaryPart then return m.PrimaryPart end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				return d
			end
		end
		return nil
	end
	if root:IsA("BasePart") then
		return root :: BasePart
	end
	return nil
end

local function hasClickDetector(_root: Instance, displayPart: BasePart?): boolean
	if not displayPart then return false end
	return displayPart:FindFirstChildOfClass("ClickDetector") ~= nil
end

local function getActionText(root: Instance): string
	local sv = root:FindFirstChild(ACTION_VALUE_NAME)
	if sv and sv:IsA("StringValue") and sv.Value ~= "" then
		return sv.Value
	end
	return DEFAULT_ACTION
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
	local action = getActionText(root)
	label.Text = string.format("<b>%s</b> %s", action, root.Name)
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


-- =========================
-- Book UI Setup
-- =========================
local STYLE_TO_ROOT = {
	Parchment = "ParchmentRoot",
	Tablet = "StoneTabletRoot",
	Bronze = "BronzeTabletRoot",
}

local ANCHOR_POS = UDim2.fromScale(0.5, 0.52)
local CLOSED_SIZE = UDim2.fromScale(0.10, 0.06)
local OPEN_SIZE = UDim2.fromScale(0.62, 0.78)

local OPEN_TIME = 0.70
local CLOSE_TIME = 0.55
local FADE_TIME = 0.30

local OPEN_TWEENINFO = TweenInfo.new(OPEN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CLOSE_TWEENINFO = TweenInfo.new(CLOSE_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
local FADE_IN_INFO = TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_OUT_INFO = TweenInfo.new(FADE_TIME * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local BLUR_NAME = "BookReadingBlur"
local BLUR_OPEN = 8
local BLUR_TIME = 0.35
local BLUR_TWEENINFO = TweenInfo.new(BLUR_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Controls = {
	root: GuiObject,
	Title: TextLabel,
	ContentFrame: GuiObject,
	Content: TextLabel,
	Prev: TextButton,
	Next: TextButton,
	PageLabel: TextLabel,
	Close: ImageButton,
	Sound: Sound?,
	FlipSound: Sound?,
}

local controlsByRoot: {[Instance]: Controls} = {}
local boundRoot: {[Instance]: boolean} = {}

local pages: {string} = {}
local currentPage = 1
local isOpen = false
local isAnimating = false

local activeRoot: GuiObject? = nil
local ui: Controls? = nil

local blur: BlurEffect
local gui: ScreenGui
local dimmer: GuiObject
local vignette: GuiObject

local function tweenBlur(targetSize: number)
	TweenService:Create(blur, BLUR_TWEENINFO, { Size = targetSize }):Play()
end

local function hardenTransparency(c: Controls)
	(c.ContentFrame :: any).BackgroundTransparency = 1
	(c.ContentFrame :: any).BorderSizePixel = 0
	c.Content.BackgroundTransparency = 1
	c.Title.BackgroundTransparency = 1
	c.PageLabel.BackgroundTransparency = 1
end

local function hideElements(c: Controls)
	c.Title.TextTransparency = 1
	c.PageLabel.TextTransparency = 1
	c.Content.TextTransparency = 1
	c.Prev.TextTransparency = 1
	c.Prev.BackgroundTransparency = 1
	c.Prev.Active = false
	c.Next.TextTransparency = 1
	c.Next.BackgroundTransparency = 1
	c.Next.Active = false
	c.Close.ImageTransparency = 1
	c.Close.Active = false
end

local function fadeInElements(c: Controls)
	c.Prev.Active = true
	c.Next.Active = true
	c.Close.Active = true
	TweenService:Create(c.Title, FADE_IN_INFO, { TextTransparency = 0 }):Play()
	TweenService:Create(c.PageLabel, FADE_IN_INFO, { TextTransparency = 0 }):Play()
	TweenService:Create(c.Content, FADE_IN_INFO, { TextTransparency = 0 }):Play()
	TweenService:Create(c.Prev, FADE_IN_INFO, { TextTransparency = 0, BackgroundTransparency = 0 }):Play()
	TweenService:Create(c.Next, FADE_IN_INFO, { TextTransparency = 0, BackgroundTransparency = 0 }):Play()
	TweenService:Create(c.Close, FADE_IN_INFO, { ImageTransparency = 0 }):Play()
end

local function fadeOutElements(c: Controls)
	c.Prev.Active = false
	c.Next.Active = false
	c.Close.Active = false
	TweenService:Create(c.Title, FADE_OUT_INFO, { TextTransparency = 1 }):Play()
	TweenService:Create(c.PageLabel, FADE_OUT_INFO, { TextTransparency = 1 }):Play()
	TweenService:Create(c.Content, FADE_OUT_INFO, { TextTransparency = 1 }):Play()
	TweenService:Create(c.Prev, FADE_OUT_INFO, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	TweenService:Create(c.Next, FADE_OUT_INFO, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	TweenService:Create(c.Close, FADE_OUT_INFO, { ImageTransparency = 1 }):Play()
end

local function playSoundRandomized(sound: Sound?, config: any)
	if not sound then return end
	config = config or {}
	local pitchMin = config.PitchMin or 0.95
	local pitchMax = config.PitchMax or 1.05
	local volMin   = config.VolumeMin or sound.Volume
	local volMax   = config.VolumeMax or sound.Volume
	local offsetMax = config.OffsetMax or 0

	sound.PlaybackSpeed = math.random() * (pitchMax - pitchMin) + pitchMin
	sound.Volume = math.random() * (volMax - volMin) + volMin
	if offsetMax > 0 then
		sound.TimePosition = math.random() * offsetMax
	end
	sound:Play()
end

local function playFlip(c: Controls)
	playSoundRandomized(c.FlipSound, { PitchMin = 0.9, PitchMax = 1.15, VolumeMin = 0.4, VolumeMax = 0.65, OffsetMax = 0.04 })
end

local function clampScrolling(c: Controls)
	local sf = c.ContentFrame
	if not sf:IsA("ScrollingFrame") then return end
	task.defer(function()
		local textH = c.Content.TextBounds.Y
		local padding = 12
		local needed = math.floor(textH + padding)
		local windowH = sf.AbsoluteWindowSize.Y
		if needed <= windowH then
			sf.ScrollingEnabled = false
			sf.CanvasSize = UDim2.new(0, 0, 0, windowH)
			sf.CanvasPosition = Vector2.new(0, 0)
		else
			sf.ScrollingEnabled = true
			sf.CanvasSize = UDim2.new(0, 0, 0, needed)
			sf.CanvasPosition = Vector2.new(0, 0)
		end
	end)
end

local function updatePage(c: Controls)
	c.Content.Text = pages[currentPage] or ""
	c.PageLabel.Text = string.format("%d / %d", currentPage, math.max(#pages, 1))
	c.Prev.Visible = currentPage > 1
	c.Next.Visible = currentPage < #pages
	local sf = c.ContentFrame
	if sf:IsA("ScrollingFrame") then
		sf.CanvasPosition = Vector2.new(0, 0)
	end
	clampScrolling(c)
end

local function getRootForStyle(styleTag: string?): GuiObject
	local style = styleTag or "Parchment"
	local rootName = STYLE_TO_ROOT[style] or STYLE_TO_ROOT.Parchment
	return gui:WaitForChild(rootName) :: GuiObject
end

local function buildControls(root: GuiObject): Controls
	local c: Controls = {
		root = root,
		Title = root:WaitForChild("Title") :: TextLabel,
		ContentFrame = root:WaitForChild("ContentFrame") :: GuiObject,
		Content = (root:WaitForChild("ContentFrame") :: Instance):WaitForChild("Content") :: TextLabel,
		Prev = root:WaitForChild("Prev") :: TextButton,
		Next = root:WaitForChild("Next") :: TextButton,
		PageLabel = root:WaitForChild("PageLabel") :: TextLabel,
		Close = root:WaitForChild("Close") :: ImageButton,
		Sound = root:FindFirstChild("Sound") :: Sound?,
		FlipSound = root:FindFirstChild("FlipSound") :: Sound?
	}
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = ANCHOR_POS
	root.Size = CLOSED_SIZE
	hardenTransparency(c)
	return c
end

local function closeActive()
	if not isOpen or isAnimating or not activeRoot or not ui then return end
	isAnimating = true
	tweenBlur(0)
	fadeOutElements(ui)
	task.wait(FADE_OUT_INFO.Time)

	playSoundRandomized(ui.Sound, { PitchMin = 0.85, PitchMax = 1.0, VolumeMin = 0.5, VolumeMax = 0.75, OffsetMax = 0.06 })

	TweenService:Create(activeRoot, CLOSE_TWEENINFO, { Size = CLOSED_SIZE }):Play()
	task.wait(CLOSE_TIME)

	activeRoot.Visible = false
	dimmer.Visible = false
	vignette.Visible = false
	gui.Enabled = false

	activeRoot = nil
	ui = nil
	isOpen = false
	isAnimating = false
end

local function bindRootOnce(root: GuiObject)
	if boundRoot[root] then return end
	boundRoot[root] = true
	local c = controlsByRoot[root]
	if not c then
		c = buildControls(root)
		controlsByRoot[root] = c
	end

	c.Close.Activated:Connect(function()
		if activeRoot ~= root then return end
		closeActive()
	end)

	c.Prev.Activated:Connect(function()
		if activeRoot ~= root or isAnimating or not isOpen then return end
		if currentPage > 1 then
			currentPage -= 1
			updatePage(c)
			playFlip(c)
		end
	end)

	c.Next.Activated:Connect(function()
		if activeRoot ~= root or isAnimating or not isOpen then return end
		if currentPage < #pages then
			currentPage += 1
			updatePage(c)
			playFlip(c)
		end
	end)
end

local function openBook(bookTitle: string, bookPages: {string}, styleTag: string?)
	if isAnimating then return end
	isAnimating = true
	isOpen = true

	local root = getRootForStyle(styleTag)
	if activeRoot and activeRoot ~= root then
		activeRoot.Visible = false
	end

	if not controlsByRoot[root] then
		controlsByRoot[root] = buildControls(root)
	end
	bindRootOnce(root)

	activeRoot = root
	ui = controlsByRoot[root]
	hardenTransparency(ui)

	pages = bookPages or {}
	if #pages == 0 then
		pages = { "This book is empty." }
	end
	currentPage = 1

	gui.Enabled = true
	dimmer.Active = false
	dimmer.Selectable = false
	vignette.Active = false
	vignette.Selectable = false
	dimmer.Visible = true
	vignette.Visible = true

	root.Visible = true
	root.Position = ANCHOR_POS
	root.Size = CLOSED_SIZE

	ui.Title.Text = tostring(bookTitle or "")
	ui.Content.Text = ""
	ui.PageLabel.Text = ""

	hideElements(ui)
	tweenBlur(BLUR_OPEN)

	playSoundRandomized(ui.Sound, { PitchMin = 0.9, PitchMax = 1.1, VolumeMin = 0.6, VolumeMax = 0.85, OffsetMax = 0.08 })

	TweenService:Create(root, OPEN_TWEENINFO, { Size = OPEN_SIZE }):Play()
	task.wait(OPEN_TIME * 0.8)

	updatePage(ui)
	fadeInElements(ui)
	isAnimating = false
end

-- =========================
-- Public API
-- =========================
function BookSystemClient.Start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("BookGui") :: ScreenGui
	dimmer = gui:WaitForChild("Dimmer") :: GuiObject
	vignette = gui:WaitForChild("Vignette") :: GuiObject

	blur = Lighting:FindFirstChild(BLUR_NAME) :: BlurEffect
	if not blur then
		blur = Instance.new("BlurEffect")
		blur.Name = BLUR_NAME
		blur.Size = 0
		blur.Parent = Lighting
	else
		blur.Size = 0
	end

	gui.Enabled = false
	dimmer.Visible = false
	vignette.Visible = false

	for _, rootName in pairs(STYLE_TO_ROOT) do
		local r = gui:FindFirstChild(rootName)
		if r and r:IsA("GuiObject") then
			r.Visible = false
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.Position = ANCHOR_POS
			r.Size = CLOSED_SIZE
		end
	end

	BookConfig.ReadBookEvent.OnClientEvent:Connect(openBook)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			closeActive()
		end
	end)

	-- Hover loop
	RunService.RenderStepped:Connect(function()
		if isOpen then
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

		local adornee = getDisplayPart(root)
		if not adornee then
			clearHover()
			return
		end

		if not hasClickDetector(root, adornee) then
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

return BookSystemClient
