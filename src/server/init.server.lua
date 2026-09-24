local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")

local assets = script:WaitForChild("BookSystemAssets")

-- Extract and move BookTemplates
local templatesAsset = assets:WaitForChild("BookTemplates")
local actualTemplatesFolder = templatesAsset:FindFirstChild("BookTemplates") or templatesAsset
actualTemplatesFolder.Name = "BookTemplates"
actualTemplatesFolder.Parent = ServerStorage

-- Extract and move BookGui
local guiAsset = assets:WaitForChild("BookGui")
-- If the rbxmx contains the ScreenGui directly as its only child or it IS the ScreenGui
local actualGui = guiAsset:IsA("ScreenGui") and guiAsset or guiAsset:FindFirstChildWhichIsA("ScreenGui")
if actualGui then
	actualGui.Name = "BookGui"
	actualGui.Parent = StarterGui
else
	guiAsset.Parent = StarterGui
end

local BookSystemServer = require(script:WaitForChild("BookSystemServer"))
local PlayerSetupServer = require(script:WaitForChild("PlayerSetupServer"))
local DataManager = require(script:WaitForChild("DataManager"))

BookSystemServer.Start()
PlayerSetupServer.Start()
DataManager.Init()

local MatchmakingManager = require(script:WaitForChild("Matchmaking"):WaitForChild("MatchmakingManager"))
MatchmakingManager.Init()

-- Note: GameTableServer's script already calls GameTableServer.Init() at the bottom of its file,
-- but we should require it here so the file actually executes.
require(script.Matchmaking:WaitForChild("GameTableServer"))
