local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Maid = require(script.Parent.Maid)

local DataManager = nil
if RunService:IsServer() then
	DataManager = require(ServerScriptService.Server.DataManager)
end

-- Generic States
export type MatchState = "Waiting" | "Starting" | "Playing" | "Resolving" | "Finished" | "Cancelled"

local BaseMatch = {}
BaseMatch.__index = BaseMatch

-- Static Events
BaseMatch.MatchCompleted = Instance.new("BindableEvent") -- Fired when match finishes/cancels, so the manager can clean it up.

function BaseMatch.new(player1: Player, player2: Player, gameName: string, gameTable: Model?)
	local self = setmetatable({}, BaseMatch)
	
	self.Player1 = player1
	self.Player2 = player2
	self.GameName = gameName or "GenericMatch"
	self.GameTable = gameTable
	self.State = "Waiting" :: MatchState
	
	self._maid = Maid.new()
	
	-- Setup networking folder for this match
	local remotesFolder = Instance.new("Folder")
	remotesFolder.Name = `Match_{player1.UserId}_{player2.UserId}_{self.GameName}`
	remotesFolder.Parent = ReplicatedStorage
	self._maid:GiveTask(remotesFolder)
	
	-- Setup standard remote events
	self.StateChangedEvent = Instance.new("RemoteEvent")
	self.StateChangedEvent.Name = "StateChanged"
	self.StateChangedEvent.Parent = remotesFolder
	
	self.PlayerBackedOutEvent = Instance.new("RemoteEvent")
	self.PlayerBackedOutEvent.Name = "PlayerBackedOut"
	self.PlayerBackedOutEvent.Parent = remotesFolder
	
	-- Listen for voluntary backouts
	self._maid:GiveTask(self.PlayerBackedOutEvent.OnServerEvent:Connect(function(plr)
		if plr == self.Player1 or plr == self.Player2 then
			self:CancelMatch(`{plr.Name} backed out.`)
		end
	end))
	
	-- Ensure players don't die during matchmaking (God mode)
	self:_godPlayer(self.Player1)
	self:_godPlayer(self.Player2)
	
	return self
end

-- Safely apply a state transition
function BaseMatch:SetState(newState: MatchState)
	if self.State == "Finished" or self.State == "Cancelled" then
		return -- Don't allow state changes after termination
	end
	
	self.State = newState
	self.StateChangedEvent:FireClient(self.Player1, newState)
	self.StateChangedEvent:FireClient(self.Player2, newState)
	
	-- Call subclass hook
	if self.OnStateChanged then
		self:OnStateChanged(newState)
	end
	
	-- Handle built-in state logic
	if newState == "Finished" then
		self:FinishMatch()
	elseif newState == "Cancelled" then
		self:CancelMatch("Cancelled unexpectedly.")
	end
end

-- Core Game Loop & Evaluation
function BaseMatch:Start()
	-- Run this match in a separate thread
	local gameLoop = task.spawn(function()
		-- Give subclass a chance to setup
		if self.OnStart then
			self:OnStart()
		else
			error(`[BaseMatch] {self.GameName} missing OnStart() override!`)
		end
		
		-- Simple evaluation loop
		while self.State == "Playing" do
			task.wait(1)
			if self.EvaluateState then
				local result = self:EvaluateState()
				if result then
					self.MatchResult = result
					self:SetState("Resolving")
					task.wait(3) -- Give time for Resolving animations
					self:SetState("Finished")
					break
				end
			else
				error(`[BaseMatch] {self.GameName} missing EvaluateState() override!`)
			end
		end
	end)
	
	self._maid:GiveTask(function()
		pcall(task.cancel, gameLoop)
	end)
end

-- Handles legitimate game endings and Denarii payouts
function BaseMatch:FinishMatch()
	if not self.MatchResult then
		warn("[BaseMatch] FinishMatch called with no MatchResult.")
		return
	end
	
	local payoutInfo = self.MatchResult
	
	-- Payout both players if it's a draw
	if payoutInfo.Draw then
		self:_safePayout(self.Player1, payoutInfo.Payout)
		self:_safePayout(self.Player2, payoutInfo.Payout)
	elseif payoutInfo.Winner then
		self:_safePayout(payoutInfo.Winner, payoutInfo.Payout)
	end
	
	self:Destroy()
end

-- Cancels the match without payouts
function BaseMatch:CancelMatch(reason: string)
	if self.State == "Cancelled" or self.State == "Finished" then return end
	
	print(`[BaseMatch] Match cancelled: {reason}`)
	self.State = "Cancelled"
	
	self.StateChangedEvent:FireClient(self.Player1, "Cancelled", reason)
	self.StateChangedEvent:FireClient(self.Player2, "Cancelled", reason)
	
	self:Destroy()
end

-- Robust wrapper for applying Denarii with a basic retry on failure
function BaseMatch:_safePayout(player: Player, amount: number)
	if not amount or amount <= 0 then return end
	
	local success, err = pcall(function()
		DataManager.Increment(player, "Denarii", amount)
	end)
	
	if not success then
		warn(`[BaseMatch] Failed to payout {amount} Denarii to {player.Name}. Retrying once... Error: {err}`)
		task.wait(2)
		pcall(function()
			DataManager.Increment(player, "Denarii", amount)
		end)
	end
end

function BaseMatch:_godPlayer(player: Player)
	local char = player.Character
	if char then
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if humanoid then
			-- Using maxhealth as a simple godmode. Subclasses can expand on this.
			humanoid.MaxHealth = math.huge
			humanoid.Health = math.huge
		end
	end
end

function BaseMatch:_ungodPlayer(player: Player)
	if not player or not player.Parent then return end
	local char = player.Character
	if char then
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.MaxHealth == math.huge then
			humanoid.MaxHealth = 100
			humanoid.Health = 100
		end
	end
end

function BaseMatch:Destroy()
	self:_ungodPlayer(self.Player1)
	self:_ungodPlayer(self.Player2)
	
	if self.OnCleanup then
		self:OnCleanup()
	end
	
	self._maid:DoCleaning()
	BaseMatch.MatchCompleted:Fire(self)
end

return BaseMatch

