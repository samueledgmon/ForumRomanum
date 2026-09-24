local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local CameraToggle = {}

function CameraToggle.Start()
	local player = Players.LocalPlayer

	local states = {
		Vector3.new(2, 1, 1),  -- State 1: 2 studs right, 1 up, 1 back
		Vector3.new(-2, 1, 1), -- State 2: 2 studs left, 1 up, 1 back
		Vector3.new(0, 2.5, 1),  -- State 3: 1 up (from original 2 up), 1 back
		Vector3.new(0, 0, 0),    -- State 4: First Person
		Vector3.new(0, 3, 0),    -- State 5: High overhead view (Board view)
	}

	local currentStateIndex = 1

	local function enforceCameraSettings()
		if currentStateIndex == 4 then
			-- Force first person
			player.CameraMinZoomDistance = 0.5
			player.CameraMaxZoomDistance = 0.5
			
			-- NOTE for future work: Hiding the mouse icon when in first person mode
			UserInputService.MouseIconEnabled = false
		elseif currentStateIndex == 5 then
			-- Lock zoom for board view
			player.CameraMinZoomDistance = 0.5
			player.CameraMaxZoomDistance = 0.5
			
			UserInputService.MouseIconEnabled = true
		else
			-- Third person
			player.CameraMinZoomDistance = 2 -- Prevents snapping into first person
			player.CameraMaxZoomDistance = 30
			
			UserInputService.MouseIconEnabled = true
		end

		if workspace.CurrentCamera then
			workspace.CurrentCamera.CameraType = Enum.CameraType.Follow
		end
	end

	-- Enforce the camera settings initially
	enforceCameraSettings()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		enforceCameraSettings()
	end)

	local function updateCameraOffset(instant)
		enforceCameraSettings()
		
		local character = player.Character
		if not character then return end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end

		local targetOffset = states[currentStateIndex]

		if instant then
			humanoid.CameraOffset = targetOffset
		else
			local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			local tween = TweenService:Create(humanoid, tweenInfo, {CameraOffset = targetOffset})
			tween:Play()
		end
	end

	-- Update when character loads
	player.CharacterAdded:Connect(function(character)
		-- Re-apply camera zoom distances and type just in case
		enforceCameraSettings()
		
		-- Wait for humanoid
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid then
			updateCameraOffset(true)
		end
	end)

	-- Initial update if character already exists
	if player.Character then
		task.spawn(function()
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				humanoid = player.Character:WaitForChild("Humanoid", 5)
			end
			if humanoid then
				updateCameraOffset(true)
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
		if gameProcessedEvent then return end -- Ignore when typing in chat/textboxes

		if input.KeyCode == Enum.KeyCode.V then
			-- Toggle iteratively through all states
			currentStateIndex = currentStateIndex + 1
			
			-- Check if we are trying to enter State 5 (Board View)
			if currentStateIndex == 5 then
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				local isPlaying = humanoid and humanoid.Sit and humanoid.SeatPart and humanoid.SeatPart.Parent and humanoid.SeatPart.Parent.Name == "GameTable"
				if not isPlaying then
					currentStateIndex = 1 -- Skip to state 1 if not playing a game
				end
			elseif currentStateIndex > #states then
				currentStateIndex = 1
			end
			
			updateCameraOffset(false)
		end
	end)
end

return CameraToggle

