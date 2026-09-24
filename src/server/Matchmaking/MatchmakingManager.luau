local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedMatchmaking = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Matchmaking")

local BaseMatch = require(SharedMatchmaking:WaitForChild("BaseMatch"))
-- Example Game import (we will create this next)
local ExampleGame = require(SharedMatchmaking:WaitForChild("Games"):WaitForChild("ExampleGame"))

local MatchmakingManager = {}
MatchmakingManager.Queue = {} -- Array of Players waiting
MatchmakingManager.ActivePlayers = {} -- {[Player] = BaseMatch} (Tracks who is in a match)

-- Tries to match players in the FCFS queue
function MatchmakingManager.ProcessQueue()
	if #MatchmakingManager.Queue >= 2 then
		local p1 = table.remove(MatchmakingManager.Queue, 1)
		local p2 = table.remove(MatchmakingManager.Queue, 1)
		
		-- Ensure they are still in the game
		if p1.Parent and p2.Parent then
			MatchmakingManager.StartMatch(p1, p2)
		else
			-- If someone left, put the valid one back in the queue and try again
			if p1.Parent then table.insert(MatchmakingManager.Queue, 1, p1) end
			if p2.Parent then table.insert(MatchmakingManager.Queue, 1, p2) end
			MatchmakingManager.ProcessQueue()
		end
	end
end

function MatchmakingManager.JoinQueue(player: Player)
	if MatchmakingManager.ActivePlayers[player] then
		warn(`[Matchmaking] {player.Name} is already in a match or queue!`)
		return
	end
	
	if table.find(MatchmakingManager.Queue, player) then
		return -- Already in queue
	end
	
	table.insert(MatchmakingManager.Queue, player)
	print(`[Matchmaking] {player.Name} joined queue. Position: {#MatchmakingManager.Queue}`)
	MatchmakingManager.ProcessQueue()
end

function MatchmakingManager.StartMatch(p1: Player, p2: Player, gameName: string?, gameTable: Model?)
	print(`[Matchmaking] Starting match between {p1.Name} and {p2.Name}`)
	
	gameName = gameName or "ExampleGame"
	
	local GameClass = require(SharedMatchmaking.Games:FindFirstChild(gameName) or SharedMatchmaking.Games.ExampleGame)
	local matchInstance = GameClass.new(p1, p2, gameTable)
	
	MatchmakingManager.ActivePlayers[p1] = matchInstance
	MatchmakingManager.ActivePlayers[p2] = matchInstance
	
	matchInstance:SetState("Starting")
	task.wait(3) -- Wait for countdown/intro
	matchInstance:SetState("Playing")
	matchInstance:Start()
end

function MatchmakingManager.Init()
	-- Cleanup matches when they finish natively or cancel
	BaseMatch.MatchCompleted.Event:Connect(function(matchInstance)
		MatchmakingManager.ActivePlayers[matchInstance.Player1] = nil
		MatchmakingManager.ActivePlayers[matchInstance.Player2] = nil
	end)
	
	-- Handle unexpected disconnects
	Players.PlayerRemoving:Connect(function(player)
		-- Remove from queue if they were waiting
		local queueIndex = table.find(MatchmakingManager.Queue, player)
		if queueIndex then
			table.remove(MatchmakingManager.Queue, queueIndex)
		end
		
		-- Cancel active match if they were in one
		local activeMatch = MatchmakingManager.ActivePlayers[player]
		if activeMatch then
			activeMatch:CancelMatch(`{player.Name} disconnected.`)
		end
	end)
	
	-- Server shutdown: cancel all matches immediately so no data corruption happens
	game:BindToClose(function()
		for player, activeMatch in pairs(MatchmakingManager.ActivePlayers) do
			activeMatch:CancelMatch("Server Shutting Down.")
		end
	end)
end

return MatchmakingManager

