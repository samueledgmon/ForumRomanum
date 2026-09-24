local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BaseMatch = require(script.Parent.Parent.BaseMatch)

local Ludus = setmetatable({}, {__index = BaseMatch})
Ludus.__index = Ludus

function Ludus.new(p1: Player, p2: Player, gameTable: Model?)
	local self = setmetatable(BaseMatch.new(p1, p2, "Ludus", gameTable), Ludus)
	
	self.Pieces = {} -- [squareIndex 1-64] = 1 (White) or 2 (Black)
	self.CurrentTurn = 1 -- 1 = p1 (White), 2 = p2 (Black)
	self.P1Turns = 0
	self.P2Turns = 0
	
	self.Winner = nil
	self.Draw = false
	
	-- Setup Remotes
	local remotesFolder = self.StateChangedEvent.Parent
	
	self.RequestMove = Instance.new("RemoteFunction")
	self.RequestMove.Name = "RequestMove"
	self.RequestMove.Parent = remotesFolder
	
	self.UpdateBoard = Instance.new("RemoteEvent")
	self.UpdateBoard.Name = "UpdateBoard"
	self.UpdateBoard.Parent = remotesFolder
	
	self.CaptureEvent = Instance.new("RemoteEvent")
	self.CaptureEvent.Name = "CaptureEvent"
	self.CaptureEvent.Parent = remotesFolder

	self.MatchEndEvent = Instance.new("RemoteEvent")
	self.MatchEndEvent.Name = "MatchEndEvent"
	self.MatchEndEvent.Parent = remotesFolder

	self.RequestMove.OnServerInvoke = function(plr, fromSq, toSq)
		return self:HandleMoveRequest(plr, fromSq, toSq)
	end
	
	return self
end

function Ludus:OnStart()
	if not self.GameTable then
		warn("[Ludus] Could not locate GameTable for match!")
		self:SetState("Finished")
		return
	end
	
	-- Setup Board
	local Boards = ReplicatedStorage:FindFirstChild("Boards")
	local boardTemplate = Boards and Boards:FindFirstChild("Ludus")
	if not boardTemplate then
		warn("[Ludus] Board template not found! Please make sure your Boards folder is directly under ReplicatedStorage (not inside Shared!).")
		self:SetState("Finished")
		return
	end
	
	self.BoardModel = boardTemplate:Clone()
	self.BoardModel.Parent = workspace
	self._maid:GiveTask(self.BoardModel)
	
	-- Pivot to table's top center pivot
	self.BoardModel:PivotTo(self.GameTable:GetPivot())
	
	-- Auto-correct square numbering based on physical local positions relative to Seat1!
	-- This completely guarantees that Row 1 is closest to Player 1, Row 8 is closest to Player 2, and columns go Left-to-Right.
	local squares = {}
	for _, child in ipairs(self.BoardModel:GetChildren()) do
		if tonumber(child.Name) then
			table.insert(squares, child)
		end
	end
	
	if #squares == 64 then
		local seat1 = self.GameTable:FindFirstChild("Seat1")
		local refCFrame = seat1 and seat1.CFrame or self.BoardModel:GetPivot()
		
		table.sort(squares, function(a, b)
			local posA = refCFrame:PointToObjectSpace(a.Position)
			local posB = refCFrame:PointToObjectSpace(b.Position)
			
			-- LookVector is -Z. So closest squares to Seat1 have the least negative Z (e.g. -5 is closer than -15)
			-- We want Row 1 to be the closest, so we sort by Z descending (posA.Z > posB.Z)
			if math.abs(posA.Z - posB.Z) > 0.1 then
				return posA.Z > posB.Z
			else
				-- From Seat1's POV, Left is -X and Right is +X. We want cols Left-to-Right.
				return posA.X < posB.X
			end
		end)
		for i, sq in ipairs(squares) do
			sq.Name = tostring(i)
		end
	end
	
	local pieceTemplate = self.BoardModel:FindFirstChild("Piece")
	if not pieceTemplate then
		warn("[Ludus] Piece template not found in Ludus model!")
		return
	end
	
	-- Spawn initial pieces
	-- Squares 1-16 are in front of Seat1, so they belong to P1 (White)
	-- Squares 49-64 are in front of Seat2, so they belong to P2 (Black)
	for i = 1, 64 do
		if i <= 16 then
			self:SpawnPiece(i, 1, pieceTemplate) -- P1 (White)
		elseif i >= 49 then
			self:SpawnPiece(i, 2, pieceTemplate) -- P2 (Black)
		else
			self.Pieces[i] = 0 -- Explicitly mark empty squares as 0
		end
	end
	
	pieceTemplate:Destroy()
	
	-- Position first, then Parent to GameTable so it appears entirely colored and positioned
	self.BoardModel:PivotTo(self.GameTable:GetPivot())
	self.BoardModel.Parent = self.GameTable
	self._maid:GiveTask(self.BoardModel)
	
	-- Sync initial state to clients
	task.wait(1) -- Let clients load
	self:SyncState()
end

function Ludus:SpawnPiece(squareIndex: number, owner: number, template: BasePart)
	local targetSquare = self.BoardModel:FindFirstChild(tostring(squareIndex))
	if not targetSquare then return end
	
	local newPiece = template:Clone()
	newPiece.Name = "Piece_" .. squareIndex
	newPiece.Color = owner == 1 and Color3.new(1, 1, 1) or Color3.new(0.2, 0.2, 0.2)
	
	-- Parent to the square for easy client reference
	newPiece.Parent = targetSquare
	newPiece:PivotTo(targetSquare:GetPivot())
	
	self.Pieces[squareIndex] = owner
end

function Ludus:SyncState()
	self.UpdateBoard:FireClient(self.Player1, self.Pieces, self.CurrentTurn, self.BoardModel, 1, self.P1Turns, self.P2Turns)
	self.UpdateBoard:FireClient(self.Player2, self.Pieces, self.CurrentTurn, self.BoardModel, 2, self.P1Turns, self.P2Turns)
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

function Ludus:IsValidMove(owner: number, fromSq: number, toSq: number)
	if (self.Pieces[fromSq] or 0) ~= owner then return false end
	if (self.Pieces[toSq] or 0) ~= 0 then return false end -- Destination occupied
	
	local r1, c1 = getRowCol(fromSq)
	local r2, c2 = getRowCol(toSq)
	
	if r1 ~= r2 and c1 ~= c2 then return false end -- Must be straight line
	
	-- Check path clear
	local rowDir = r2 > r1 and 1 or (r2 < r1 and -1 or 0)
	local colDir = c2 > c1 and 1 or (c2 < c1 and -1 or 0)
	
	local r, c = r1 + rowDir, c1 + colDir
	while r ~= r2 or c ~= c2 do
		if (self.Pieces[getIndex(r, c)] or 0) ~= 0 then
			return false -- Path blocked
		end
		r += rowDir
		c += colDir
	end
	
	return true
end

function Ludus:CheckCaptures(toSq: number, owner: number)
	local r, c = getRowCol(toSq)
	local enemy = owner == 1 and 2 or 1
	local captures = {}
	
	local directions = { {1,0}, {-1,0}, {0,1}, {0,-1} }
	for _, dir in ipairs(directions) do
		local adjR, adjC = r + dir[1], c + dir[2]
		local farR, farC = r + (dir[1]*2), c + (dir[2]*2)
		
		local adjIdx = getIndex(adjR, adjC)
		local farIdx = getIndex(farR, farC)
		
		-- Sandwiched!
		if adjIdx and farIdx then
			if self.Pieces[adjIdx] == enemy and self.Pieces[farIdx] == owner then
				table.insert(captures, adjIdx)
			end
		end
	end
	
	return captures
end

function Ludus:CheckSuicide(toSq: number, owner: number)
	local r, c = getRowCol(toSq)
	local enemy = owner == 1 and 2 or 1
	
	local up = getIndex(r-1, c)
	local down = getIndex(r+1, c)
	if up and down and self.Pieces[up] == enemy and self.Pieces[down] == enemy then
		return true
	end
	
	local left = getIndex(r, c-1)
	local right = getIndex(r, c+1)
	if left and right and self.Pieces[left] == enemy and self.Pieces[right] == enemy then
		return true
	end
	
	return false
end

function Ludus:HandleMoveRequest(plr: Player, fromSq: number, toSq: number)
	if self.State ~= "Playing" then return false end
	if self.MoveLock then return false end -- Prevent race conditions during animation yields!
	
	local expectedPlayer = self.CurrentTurn == 1 and self.Player1 or self.Player2
	if plr ~= expectedPlayer then return false end
	
	if not self:IsValidMove(self.CurrentTurn, fromSq, toSq) then return false end
	
	self.MoveLock = true
	
	-- Execute Move
	local owner = self.CurrentTurn
	self.Pieces[toSq] = owner
	self.Pieces[fromSq] = 0
	
	if owner == 1 then
		self.P1Turns += 1
	else
		self.P2Turns += 1
	end
	
	local targetSquare = self.BoardModel:FindFirstChild(tostring(toSq))
	local fromSquare = self.BoardModel:FindFirstChild(tostring(fromSq))
	
	if targetSquare and fromSquare then
		local piece = fromSquare:FindFirstChild("Piece_" .. fromSq)
		if piece then
			piece.Name = "Piece_" .. toSq
			piece.Parent = targetSquare
			-- Client handles tweening visuals
		end
	end
	
	-- Sync IMMEDIATELY so the client can start animating the piece moving!
	self:SyncState()
	
	-- Wait for the piece to actually travel on the client before analyzing/destroying captures
	task.wait(0.6)
	
	local captures = self:CheckCaptures(toSq, owner)
	local suicide = self:CheckSuicide(toSq, owner)
	
	if suicide then
		table.insert(captures, toSq)
	end
	
	if #captures > 0 then
		for _, capIdx in ipairs(captures) do
			self.Pieces[capIdx] = 0
			local sq = self.BoardModel:FindFirstChild(tostring(capIdx))
			if sq then
				local capPiece = sq:FindFirstChild("Piece_" .. capIdx)
				if capPiece then
					-- Delay destruction by 1.5s to let the client animate it fading out
					game:GetService("Debris"):AddItem(capPiece, 1.5)
				end
			end
		end
		-- Fire capture event so clients can animate
		self.CaptureEvent:FireClient(self.Player1, captures)
		self.CaptureEvent:FireClient(self.Player2, captures)
		
		-- Wait for animations before continuing
		task.wait(2)
		
		-- If they suicided, they probably shouldn't get an extra turn, but if they captured AND suicided simultaneously...
		-- Standard logic: if it's a capture, they get another turn. But if they only suicided, they lose their turn.
		if #captures == 1 and suicide then
			self.CurrentTurn = self.CurrentTurn == 1 and 2 or 1
		end
	else
		-- Swap turns
		self.CurrentTurn = self.CurrentTurn == 1 and 2 or 1
	end
	
	self:SyncState()
	self.MoveLock = false
	return true
end

function Ludus:HasValidMoves(playerNum: number)
	for sqIdx, owner in pairs(self.Pieces) do
		if owner == playerNum then
			local r, c = getRowCol(sqIdx)
			local directions = { {1,0}, {-1,0}, {0,1}, {0,-1} }
			for _, dir in ipairs(directions) do
				local adjR, adjC = r + dir[1], c + dir[2]
				local adjIdx = getIndex(adjR, adjC)
				if adjIdx and (self.Pieces[adjIdx] or 0) == 0 then
					return true
				end
			end
		end
	end
	return false
end

function Ludus:EvaluateState()
	local p1Count, p2Count = 0, 0
	for _, owner in pairs(self.Pieces) do
		if owner == 1 then p1Count += 1 end
		if owner == 2 then p2Count += 1 end
	end
	
	local p1CanMove = self:HasValidMoves(1)
	local p2CanMove = self:HasValidMoves(2)
	
	if p1Count == 0 or not p1CanMove then
		self.Winner = self.Player2
	elseif p2Count == 0 or not p2CanMove then
		self.Winner = self.Player1
	end
	
	if self.Winner then
		self.MatchEndEvent:FireClient(self.Player1, self.Winner.Name)
		self.MatchEndEvent:FireClient(self.Player2, self.Winner.Name)
		return {Winner = self.Winner, Payout = 1} -- 1 Denarii per instructions
	end
	
	return nil
end

function Ludus:OnCleanup()
	print("[Ludus] Match cleaned up.")
end

return Ludus
