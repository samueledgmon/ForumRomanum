local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WindController = {}

-- CONFIGURATION
local TAG_NAMES = {"WindShake", "TreeShake", "treeshake"} -- The tags used on your parts
local WIND_MODULE_NAME = "WindShake" -- The name of the module in ReplicatedStorage

-- POWER MULTIPLIER
local WIND_STRENGTH_MULTIPLIER = 10

function WindController.Start()
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	-- Require the WindShake module
	local WindShake = require(Shared:WaitForChild(WIND_MODULE_NAME))

	-- Initialize the WindShake engine
	WindShake:Init({ MatchWorkspaceWind = false }) -- We'll manually sync it to apply the multiplier

	--------------------------------------------------------------------------------
	-- 1. SETUP WIND SYNC
	--------------------------------------------------------------------------------
	local function updateGlobalWind()
		local currentWind = Workspace.GlobalWind
		local windMagnitude = currentWind.Magnitude
		local windDirection = windMagnitude > 0 and currentWind.Unit or Vector3.new(1, 0, 0)
		local windSpeed, windPower = 0, 0
		
		if windMagnitude > 0 then
			-- Using the module's math but multiplying the final power
			windPower = (if windMagnitude > 1 then math.log10(windMagnitude) + 0.2 else 0.3) * WIND_STRENGTH_MULTIPLIER
			windSpeed = if windMagnitude < 100 then (windMagnitude * 1.2) + 5 else 125
		end
		
		WindShake:SetDefaultSettings({
			WindDirection = windDirection,
			WindSpeed = windSpeed,
			WindPower = windPower,
		})
	end

	-- Update immediately so it works on load
	updateGlobalWind()

	-- Listen for changes
	Workspace:GetPropertyChangedSignal("GlobalWind"):Connect(updateGlobalWind)

	--------------------------------------------------------------------------------
	-- 2. SETUP TAGGING LOGIC
	--------------------------------------------------------------------------------
	local function applyWindShake(instance)
		if instance:IsA("BasePart") or instance:IsA("Model") then
			WindShake:AddObjectShake(instance)
		end
	end

	local function removeWindShake(instance)
		WindShake:RemoveObjectShake(instance)
	end

	-- Apply to existing objects and listen for new ones
	for _, tag in ipairs(TAG_NAMES) do
		for _, object in ipairs(CollectionService:GetTagged(tag)) do
			applyWindShake(object)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(applyWindShake)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(removeWindShake)
	end

	print("WindShake synced with workspace.GlobalWind")
end

return WindController

