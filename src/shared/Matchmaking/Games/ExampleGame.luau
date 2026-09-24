local BaseMatch = require(script.Parent.Parent.BaseMatch)

local ExampleGame = setmetatable({}, {__index = BaseMatch})
ExampleGame.__index = ExampleGame

function ExampleGame.new(p1: Player, p2: Player)
	-- Call the super constructor
	local self = setmetatable(BaseMatch.new(p1, p2, "ExampleGame"), ExampleGame)
	
	-- Subclass specific properties
	self.GameDuration = 10 -- Game lasts for 10 seconds for testing
	self.StartTime = 0
	self.Winner = nil
	self.Draw = false
	
	return self
end

-- [REQUIRED OVERRIDE] Called right before the state enters "Playing" loop
function ExampleGame:OnStart()
	print(`[ExampleGame] Match started between {self.Player1.Name} and {self.Player2.Name}!`)
	self.StartTime = os.time()
	
	-- You can use self._maid to manage game-specific instances/events
	-- Example: Spawn a part and clean it up automatically
	local centerPart = Instance.new("Part")
	centerPart.Name = "ArenaCenter"
	centerPart.Anchored = true
	centerPart.Parent = workspace
	self._maid:GiveTask(centerPart)
end

-- [OPTIONAL OVERRIDE] Triggered whenever SetState is called
function ExampleGame:OnStateChanged(newState: string)
	-- E.g. trigger client UI updates or camera tweens here
end

-- [REQUIRED OVERRIDE] Evaluates if the game is over. Returns a table or nil.
function ExampleGame:EvaluateState()
	-- For this example, we just wait for 10 seconds then force a draw
	if os.time() - self.StartTime >= self.GameDuration then
		self.Draw = true
	end
	
	-- Return results if the game ended
	if self.Draw then
		return {Draw = true, Payout = 50} -- Both get 50 Denarii
	elseif self.Winner then
		return {Winner = self.Winner, Payout = 100}
	end
	
	-- Return nil to keep playing
	return nil
end

-- [OPTIONAL OVERRIDE] Clean up any subclass-specific memory not handled by Maid
function ExampleGame:OnCleanup()
	print("[ExampleGame] Subclass cleanup finished.")
end

return ExampleGame

