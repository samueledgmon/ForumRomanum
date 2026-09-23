local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Require the shared config from ReplicatedStorage
local CuriaDoorConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CuriaDoorConfig"))
local WHITELISTED_USERNAMES = CuriaDoorConfig.WHITELISTED_USERNAMES

-- Configuration
local TWEEN_INFO = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local OPEN_ANGLE = 90 -- Degrees to open the doors
local DOOR_NAME = "CuriaDoors"

local function setupServerDoor()
	local curiaDoor = Workspace:WaitForChild(DOOR_NAME)
	local leftDoor = curiaDoor:WaitForChild("Left")
	local rightDoor = curiaDoor:WaitForChild("Right")

	local toggleEvent = Instance.new("RemoteEvent")
	toggleEvent.Name = "ToggleCuriaDoor"
	toggleEvent.Parent = curiaDoor

	local isOpen = false
	local isAnimating = false

	local leftOriginalPivot = leftDoor:GetPivot()
	local rightOriginalPivot = rightDoor:GetPivot()

	local leftOpenPivot = leftOriginalPivot * CFrame.Angles(0, math.rad(OPEN_ANGLE), 0)
	local rightOpenPivot = rightOriginalPivot * CFrame.Angles(0, math.rad(-OPEN_ANGLE), 0)

	local leftCFrameValue = Instance.new("CFrameValue")
	leftCFrameValue.Value = leftOriginalPivot
	leftCFrameValue.Parent = leftDoor

	local rightCFrameValue = Instance.new("CFrameValue")
	rightCFrameValue.Value = rightOriginalPivot
	rightCFrameValue.Parent = rightDoor

	leftCFrameValue.Changed:Connect(function(newCFrame)
		leftDoor:PivotTo(newCFrame)
	end)

	rightCFrameValue.Changed:Connect(function(newCFrame)
		rightDoor:PivotTo(newCFrame)
	end)

	toggleEvent.OnServerEvent:Connect(function(player)
		if not table.find(WHITELISTED_USERNAMES, player.Name) then
			return -- Ignore if not whitelisted
		end

		if isAnimating then return end
		isAnimating = true

		isOpen = not isOpen

		local leftTarget = isOpen and leftOpenPivot or leftOriginalPivot
		local rightTarget = isOpen and rightOpenPivot or rightOriginalPivot

		local leftTween = TweenService:Create(leftCFrameValue, TWEEN_INFO, {Value = leftTarget})
		local rightTween = TweenService:Create(rightCFrameValue, TWEEN_INFO, {Value = rightTarget})

		leftTween:Play()
		rightTween:Play()

		leftTween.Completed:Wait()
		isAnimating = false
	end)
end

task.spawn(setupServerDoor)

