local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local matchFolder = nil
local connections = {}
local clickDetectors = {}
local activeHighlights = {}

local currentBoardState = {}
local myPlayerNum = 1
local isMyTurn = false
local selectedPieceSq = nil

local function cleanupInteractions()
	for _, cd in ipairs(clickDetectors) do
		cd:Destroy()
	end
	clickDetectors = {}
	
	for _, hl in ipairs(activeHighlights) do
		hl:Destroy()
	end
	activeHighlights = {}
end

local function getRowCol(index)
	local row = math.ceil(index / 8)
	local col = ((index - 1) % 8) + 1
	return row, col
end

local function getIndex(row, col)
	if row < 1 or row > 8 or col < 1 or col > 8 then return nil end
	return (row - 1) * 8 + col
end

local function getValidMoves(fromSq)
	local valid = {}
	local r1, c1 = getRowCol(fromSq)
	
	local directions = { {1,0}, {-1,0}, {0,1}, {0,-1} }
	for _, dir in ipairs(directions) do
		local r, c = r1 + dir[1], c1 + dir[2]
		while true do
			local idx = getIndex(r, c)
			if not idx then break end
			if currentBoardState[idx] then break end -- Blocked by a piece
			
			table.insert(valid, idx)
			r += dir[1]
			c += dir[2]
		end
	end
	return valid
end

local function createEndScreen(winnerName)
	local sg = Instance.new("ScreenGui")
	sg.Name = "LudusEndScreen"
	sg.ResetOnSpawn = false
	
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 400, 0, 200)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	frame.Parent = sg
	
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke", frame)
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2
	
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Text = (winnerName == Player.Name and "Victory!" or "Defeat...") .. "\n" .. winnerName .. " won."
	title.TextColor3 = winnerName == Player.Name and Color3.new(1, 0.8, 0.2) or Color3.new(1, 1, 1)
	title.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
	title.TextSize = 40
	title.Parent = frame
	
	sg.Parent = PlayerGui
	task.delay(4, function()
		sg:Destroy()
	end)
end

-- matchUI removed and migrated to GameTableClient.client.luau

local function hookMatch(folder)
	matchFolder = folder
	
	local RequestMove = folder:WaitForChild("RequestMove")
	local UpdateBoard = folder:WaitForChild("UpdateBoard")
	local CaptureEvent = folder:WaitForChild("CaptureEvent")
	local MatchEndEvent = folder:WaitForChild("MatchEndEvent")
	
	-- The server will now explicitly tell us if we are player 1 or 2 when UpdateBoard fires.
	
	local localBoardModel = nil
	
	local function getRowCol(index)
		local row = math.ceil(index / 8)
		local col = ((index - 1) % 8) + 1
		return row, col
	end
	
	local function getIndex(row, col)
		return (row - 1) * 8 + col
	end
	
	local function getValidMoves(fromSq)
		local moves = {}
		local startRow, startCol = getRowCol(fromSq)
		
		-- Up
		for r = startRow - 1, 1, -1 do
			local idx = getIndex(r, startCol)
			if (currentBoardState[idx] or 0) == 0 then table.insert(moves, idx) else break end
		end
		-- Down
		for r = startRow + 1, 8 do
			local idx = getIndex(r, startCol)
			if (currentBoardState[idx] or 0) == 0 then table.insert(moves, idx) else break end
		end
		-- Left
		for c = startCol - 1, 1, -1 do
			local idx = getIndex(startRow, c)
			if (currentBoardState[idx] or 0) == 0 then table.insert(moves, idx) else break end
		end
		-- Right
		for c = startCol + 1, 8 do
			local idx = getIndex(startRow, c)
			if (currentBoardState[idx] or 0) == 0 then table.insert(moves, idx) else break end
		end
		
		return moves
	end
	
	local function renderTurn()
		cleanupInteractions()
		
		if not isMyTurn then return end
		if not localBoardModel then return end
		
		print("[LudusClient] Rendering turn. Selected piece:", selectedPieceSq)
		
		-- Always allow clicking ANY of my pieces to select/re-select them
		for sqIdx, owner in pairs(currentBoardState) do
			if owner == myPlayerNum then
				local sq = localBoardModel:WaitForChild(tostring(sqIdx), 5)
				local piece = sq and sq:WaitForChild("Piece_" .. sqIdx, 2)
				if piece then
					local cd = Instance.new("ClickDetector", piece)
					table.insert(clickDetectors, cd)
					
					local hl = Instance.new("Highlight", piece)
					if selectedPieceSq == sqIdx then
						hl.FillColor = Color3.new(1, 1, 0)
						hl.OutlineColor = Color3.new(1, 1, 0)
					else
						hl.FillColor = Color3.new(0.3, 1, 0.3)
						hl.OutlineColor = Color3.new(0, 1, 0)
					end
					table.insert(activeHighlights, hl)
					
					cd.MouseClick:Connect(function()
						if selectedPieceSq == sqIdx then
							selectedPieceSq = nil -- Deselect
						else
							selectedPieceSq = sqIdx -- Select new piece
						end
						renderTurn()
					end)
				else
					warn("[LudusClient] Could not find Piece for square:", sqIdx)
				end
			end
		end
		
		-- If a piece is selected, also add click detectors to valid destination squares
		if selectedPieceSq then
			local validMoves = getValidMoves(selectedPieceSq)
			print("[LudusClient] Valid moves for piece:", #validMoves)
			
			local pieceSq = localBoardModel:WaitForChild(tostring(selectedPieceSq), 5)
			local piece = pieceSq and pieceSq:WaitForChild("Piece_" .. selectedPieceSq, 2)
			
			for _, destSqIdx in ipairs(validMoves) do
				local sq = localBoardModel:WaitForChild(tostring(destSqIdx), 5)
				if sq then
					local cd = Instance.new("ClickDetector", sq)
					table.insert(clickDetectors, cd)
					
					local hl = Instance.new("Highlight", sq)
					hl.FillColor = Color3.new(0.3, 0.3, 1)
					hl.OutlineColor = Color3.new(0, 0, 1)
					table.insert(activeHighlights, hl)
					
					cd.MouseClick:Connect(function()
						local from = selectedPieceSq
						selectedPieceSq = nil
						cleanupInteractions()
						
						if piece then
							local tween = TweenService:Create(piece, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {CFrame = sq:GetPivot()})
							tween:Play()
						end
						
						RequestMove:InvokeServer(from, destSqIdx)
					end)
				end
			end
		end
	end
	
	local turnUI = Instance.new("ScreenGui")
	turnUI.Name = "LudusTurnUI"
	turnUI.ResetOnSpawn = false
	turnUI.Enabled = false
	
	local turnLabel = Instance.new("TextLabel")
	turnLabel.Size = UDim2.new(0, 300, 0, 50)
	turnLabel.Position = UDim2.new(0.5, 0, 0, 20)
	turnLabel.AnchorPoint = Vector2.new(0.5, 0)
	turnLabel.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	turnLabel.TextColor3 = Color3.new(1, 1, 1)
	turnLabel.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Regular)
	turnLabel.TextSize = 28
	Instance.new("UICorner", turnLabel).CornerRadius = UDim.new(0, 8)
	Instance.new("UIStroke", turnLabel).Color = Color3.new(1, 1, 1)
	turnLabel.Parent = turnUI
	
	local myTurnsLabel = Instance.new("TextLabel")
	myTurnsLabel.Size = UDim2.new(0, 145, 0, 30)
	myTurnsLabel.Position = UDim2.new(0.5, -150, 0, 80)
	myTurnsLabel.AnchorPoint = Vector2.new(0, 0)
	myTurnsLabel.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	myTurnsLabel.TextColor3 = Color3.new(1, 1, 1)
	myTurnsLabel.TextSize = 20
	Instance.new("UICorner", myTurnsLabel).CornerRadius = UDim.new(0, 8)
	myTurnsLabel.Parent = turnUI
	
	local oppTurnsLabel = Instance.new("TextLabel")
	oppTurnsLabel.Size = UDim2.new(0, 145, 0, 30)
	oppTurnsLabel.Position = UDim2.new(0.5, 5, 0, 80)
	oppTurnsLabel.AnchorPoint = Vector2.new(0, 0)
	oppTurnsLabel.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17)
	oppTurnsLabel.TextColor3 = Color3.new(1, 1, 1)
	oppTurnsLabel.TextSize = 20
	Instance.new("UICorner", oppTurnsLabel).CornerRadius = UDim.new(0, 8)
	oppTurnsLabel.Parent = turnUI
	
	turnUI.Parent = PlayerGui
	
	table.insert(connections, UpdateBoard.OnClientEvent:Connect(function(boardState, currentTurn, passedBoardModel, myNum, p1Turns, p2Turns)
		print("[LudusClient] UpdateBoard received! Turn:", currentTurn, "Assigned Player Num:", myNum)
		
		myPlayerNum = myNum
		
		if passedBoardModel then
			localBoardModel = passedBoardModel
			print("[LudusClient] Received board model from remote!")
		end
		
		if not localBoardModel then
			local gameTable = Player.Character and Player.Character.Humanoid.SeatPart and Player.Character.Humanoid.SeatPart.Parent
			if gameTable then
				print("[LudusClient] Attempting to find Ludus in GameTable...")
				localBoardModel = gameTable:WaitForChild("Ludus", 2)
			end
		end
		
		-- Final fallback: search workspace
		if not localBoardModel then
			print("[LudusClient] Falling back to Workspace search...")
			for _, child in ipairs(workspace:GetDescendants()) do
				if child.Name == "Ludus" and child:IsA("Model") then
					localBoardModel = child
					print("[LudusClient] Found Ludus in Workspace!")
					break
				end
			end
		end
		
		if not localBoardModel then
			warn("[LudusClient] CRITICAL: Could not find localBoardModel anywhere!")
			return
		end
		
		-- Sync piece positions
		for sqIdxStr, owner in pairs(boardState) do
			if owner ~= 0 then
				local sqIdx = tonumber(sqIdxStr)
				local sq = localBoardModel:WaitForChild(tostring(sqIdx), 5)
				if sq then
					local piece = sq:WaitForChild("Piece_" .. sqIdx, 2)
					if piece and (piece:GetPivot().Position - sq:GetPivot().Position).Magnitude > 0.1 then
						TweenService:Create(piece, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {CFrame = sq:GetPivot()}):Play()
					end
				end
			end
		end
		
		-- Convert keys back to numbers
		local fixedBoardState = {}
		for k, v in pairs(boardState) do fixedBoardState[tonumber(k)] = v end
		
		currentBoardState = fixedBoardState
		isMyTurn = (currentTurn == myPlayerNum)
		
		print("[LudusClient] isMyTurn:", isMyTurn, "myPlayerNum:", myPlayerNum)
		
		if isMyTurn then
			turnLabel.Text = "Your Turn!"
			turnLabel.BackgroundColor3 = Color3.new(0.305, 0.772, 0.203) -- Green
		else
			turnLabel.Text = "Other Player's Turn"
			turnLabel.BackgroundColor3 = Color3.new(0.54, 0.26, 0.17) -- Brown
			selectedPieceSq = nil -- Clear selection so it doesn't persist to their next turn
		end
		
		local myTurns = (myPlayerNum == 1) and p1Turns or p2Turns
		local oppTurns = (myPlayerNum == 1) and p2Turns or p1Turns
		myTurnsLabel.Text = "Your Turns: " .. tostring(myTurns or 0)
		oppTurnsLabel.Text = "Opponent: " .. tostring(oppTurns or 0)
		
		turnUI.Enabled = true
		
		selectedPieceSq = nil
		renderTurn()
	end))
	
	table.insert(connections, CaptureEvent.OnClientEvent:Connect(function(capturedSquares)
		if not localBoardModel then return end
		
		for _, sqIdx in ipairs(capturedSquares) do
			local sq = localBoardModel:FindFirstChild(tostring(sqIdx))
			if sq then
				local piece = sq:FindFirstChildWhichIsA("BasePart")
				if piece and piece.Name:match("Piece") then
					-- Flash Square Red
					local hl = Instance.new("Highlight", sq)
					hl.FillColor = Color3.new(1, 0, 0)
					hl.OutlineColor = Color3.new(1, 0, 0)
					
					-- Tween Piece Transparency
					local tween = TweenService:Create(piece, TweenInfo.new(1), {Transparency = 1})
					tween:Play()
					
					task.delay(1.5, function()
						if hl then hl:Destroy() end
						if piece then piece:Destroy() end
					end)
				end
			end
		end
	end))
	
	local PlayerBackedOut = folder:WaitForChild("PlayerBackedOut")
	-- Match UI is now handled globally by GameTableClient
	
	table.insert(connections, MatchEndEvent.OnClientEvent:Connect(function(winnerName)
		cleanupInteractions()
		if turnUI then turnUI:Destroy() end
		createEndScreen(winnerName)
	end))
	
	-- Also listen for match cancellation or arbitrary state changes that might end it
	local StateChanged = folder:WaitForChild("StateChanged")
	table.insert(connections, StateChanged.OnClientEvent:Connect(function(newState, reason)
		if newState == "Finished" or newState == "Cancelled" then
			cleanupInteractions()
			if turnUI then turnUI:Destroy() end
		end
	end))
end

-- Detect when a Match folder is created for us
ReplicatedStorage.ChildAdded:Connect(function(child)
	if child:IsA("Folder") and string.find(child.Name, "Match_", 1, true) and string.find(child.Name, tostring(Player.UserId), 1, true) and string.find(child.Name, "Ludus", 1, true) then
		hookMatch(child)
	end
end)

-- Check if one already exists (if we joined late)
for _, child in ipairs(ReplicatedStorage:GetChildren()) do
	if child:IsA("Folder") and string.find(child.Name, "Match_", 1, true) and string.find(child.Name, tostring(Player.UserId), 1, true) and string.find(child.Name, "Ludus", 1, true) then
		hookMatch(child)
	end
end

