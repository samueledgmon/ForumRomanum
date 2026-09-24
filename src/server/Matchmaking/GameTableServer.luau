local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local MatchmakingManager = require(script.Parent.MatchmakingManager)

-- We need a way to get all available game modules dynamically.
local GamesFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Matchmaking"):WaitForChild("Games")

local GameTableServer = {}
local TableSessions = {} -- [Model] = { Player1 = plr, Player2 = plr, SelectedGame = string? }

-- Remotes setup
local TableEvents = Instance.new("Folder")
TableEvents.Name = "GameTableEvents"
TableEvents.Parent = ReplicatedStorage

local OpenGameMenu = Instance.new("RemoteEvent")
OpenGameMenu.Name = "OpenGameMenu"
OpenGameMenu.Parent = TableEvents

local JoinGameTable = Instance.new("RemoteFunction")
JoinGameTable.Name = "JoinGameTable"
JoinGameTable.Parent = TableEvents

local LeaveGameTable = Instance.new("RemoteEvent")
LeaveGameTable.Name = "LeaveGameTable"
LeaveGameTable.Parent = TableEvents

local function getAvailableGames()
	local list = {}
	for _, module in ipairs(GamesFolder:GetChildren()) do
		if module:IsA("ModuleScript") then
			table.insert(list, module.Name)
		end
	end
	return list
end

local function toggleOverheadName(char: Model, visible: boolean)
	if not char then return end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = visible and Enum.HumanoidDisplayDistanceType.Viewer or Enum.HumanoidDisplayDistanceType.None
	end
	
	for _, partName in ipairs({"Head", "HumanoidRootPart"}) do
		local part = char:FindFirstChild(partName)
		if part then
			for _, child in ipairs(part:GetChildren()) do
				if child:IsA("BillboardGui") then
					child.Enabled = visible
				end
			end
		end
	end
end

local function sitPlayer(player: Player, seat: Seat, session: table)
	local char = player.Character
	if char then
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if humanoid then
			seat.Disabled = false
			-- Yield slightly to let the disabled=false replicate before sitting
			task.wait(0.1)
			if humanoid and humanoid.Health > 0 then
				seat:Sit(humanoid)
				toggleOverheadName(char, false)
			end
			
			humanoid.JumpPower = 0
			humanoid.JumpHeight = 0
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
			
			-- Force them to stay seated if they glitch or exploit out
			local conn = humanoid:GetPropertyChangedSignal("Sit"):Connect(function()
				if humanoid and humanoid.Parent and humanoid.Health > 0 and not humanoid.Sit then
					seat:Sit(humanoid)
				end
			end)
			table.insert(session.Connections, conn)
		end
	end
end

local function unsitPlayer(player: Player)
	local char = player.Character
	if char then
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Sit = false
			humanoid.JumpPower = 50 -- default Roblox jump power
			humanoid.JumpHeight = 7.2 -- default Roblox jump height
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			toggleOverheadName(char, true)
		end
	end
end

local function handleTableClick(player: Player, gameTable: Model)
	local session = TableSessions[gameTable]
	
	-- If table is full
	if session.Player1 and session.Player2 then
		return
	end
	
	-- Check if player is already in ANY table session
	for _, otherSession in pairs(TableSessions) do
		if otherSession.Player1 == player or otherSession.Player2 == player then
			return
		end
	end
	
	-- If table is completely empty, player becomes Player1 and needs to pick a game
	if not session.Player1 then
		local games = getAvailableGames()
		OpenGameMenu:FireClient(player, gameTable, games)
		
	-- If player 1 is already waiting, player 2 auto-joins their game
	elseif session.Player1 and not session.Player2 then
		session.Player2 = player
		
		local seat2 = gameTable:FindFirstChild("Seat2")
		if seat2 and seat2:IsA("Seat") then
			sitPlayer(player, seat2, session)
		end
		
		-- Bypass queue and force start match
		-- We need to ensure MatchmakingManager can take a specific game
		MatchmakingManager.StartMatch(session.Player1, session.Player2, session.SelectedGame, gameTable)
	end
end

-- Invoked by client after they pick a game from the UI
JoinGameTable.OnServerInvoke = function(player: Player, gameTable: Model, selectedGame: string)
	local session = TableSessions[gameTable]
	if not session then return false end
	
	-- Double check table is empty
	if session.Player1 then return false end
	
	-- Check if player is already in ANY table session (prevent UI spamming)
	for _, otherSession in pairs(TableSessions) do
		if otherSession.Player1 == player or otherSession.Player2 == player then
			return false
		end
	end
	
	session.Player1 = player
	session.SelectedGame = selectedGame
	gameTable:SetAttribute("SelectedGame", selectedGame)
	
	local seat1 = gameTable:FindFirstChild("Seat1")
	if seat1 and seat1:IsA("Seat") then
		sitPlayer(player, seat1, session)
	end
	
	return true
end

LeaveGameTable.OnServerEvent:Connect(function(player: Player)
	for tableModel, session in pairs(TableSessions) do
		if session.Player1 == player or session.Player2 == player then
			local activeMatch = MatchmakingManager.ActivePlayers[player]
			if activeMatch then
				activeMatch:CancelMatch(`{player.Name} backed out.`)
			else
				for _, conn in ipairs(session.Connections) do
					conn:Disconnect()
				end
				session.Connections = {}
				
				if session.Player1 == player then session.Player1 = nil end
				if session.Player2 == player then session.Player2 = nil end
				session.SelectedGame = nil
				tableModel:SetAttribute("SelectedGame", nil)
				local seat1 = tableModel:FindFirstChild("Seat1")
				local seat2 = tableModel:FindFirstChild("Seat2")
				if seat1 and seat1:IsA("Seat") then seat1.Disabled = true end
				if seat2 and seat2:IsA("Seat") then seat2.Disabled = true end
				
				unsitPlayer(player)
			end
			break
		end
	end
end)

function GameTableServer.Init()
	local GameTables = Workspace:FindFirstChild("GameTables")
	if not GameTables then
		warn("[GameTableServer] Could not find workspace.GameTables folder.")
		return
	end
	
	-- Setup tables
	for _, gameTable in ipairs(GameTables:GetChildren()) do
		if gameTable:IsA("Model") and gameTable.Name == "GameTable" then
			TableSessions[gameTable] = { Player1 = nil, Player2 = nil, SelectedGame = nil, Connections = {} }
			
			local seat1 = gameTable:FindFirstChild("Seat1")
			local seat2 = gameTable:FindFirstChild("Seat2")
			if seat1 and seat1:IsA("Seat") then seat1.Disabled = true end
			if seat2 and seat2:IsA("Seat") then seat2.Disabled = true end
			
			local tableMesh = gameTable.PrimaryPart or gameTable:FindFirstChild("Table")
			if tableMesh and tableMesh:IsA("BasePart") then
				local cd = Instance.new("ClickDetector")
				cd.MaxActivationDistance = 15
				cd.Parent = tableMesh
				
				cd.MouseClick:Connect(function(player)
					handleTableClick(player, gameTable)
				end)
			end
		end
	end
	
	-- Listen for match completions/cancellations to free up the seats
	local BaseMatch = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Matchmaking"):WaitForChild("BaseMatch"))
	BaseMatch.MatchCompleted.Event:Connect(function(matchInstance)
		-- Find which table they were sitting at
		for tableModel, session in pairs(TableSessions) do
			if session.Player1 == matchInstance.Player1 or session.Player2 == matchInstance.Player2 then
				
				for _, conn in ipairs(session.Connections) do
					conn:Disconnect()
				end
				session.Connections = {}
				
				-- Re-disable seats FIRST so they don't instantly sit back down
				local seat1 = tableModel:FindFirstChild("Seat1")
				local seat2 = tableModel:FindFirstChild("Seat2")
				if seat1 and seat1:IsA("Seat") then seat1.Disabled = true end
				if seat2 and seat2:IsA("Seat") then seat2.Disabled = true end
				
				-- Free the players
				if session.Player1 then unsitPlayer(session.Player1) end
				if session.Player2 then unsitPlayer(session.Player2) end
				
				-- Reset table session
				session.Player1 = nil
				session.Player2 = nil
				session.SelectedGame = nil
				tableModel:SetAttribute("SelectedGame", nil)
				break
			end
		end
	end)
end

GameTableServer.Init()

return GameTableServer

