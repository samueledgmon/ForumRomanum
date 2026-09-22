# DataManager Documentation

The `DataManager` module (`src/server/DataManager.luau`) serves as a server-side wrapper for **ProfileStore** (the modern successor to ProfileService). It provides a robust, fail-safe environment for player data management, handling everything from auto-saving and session locking to schema updates.

## Data Model (Schema)
When a player joins for the first time, their data is initialized with the following structure:
```lua
local ProfileTemplate = {
	RoleplayName = "",
	Denarii = 0,
	Gens = "",
}
```
*Note: ProfileStore automatically handles "Reconciliation". If you add new keys to this template in the future, they will automatically be injected into veteran players' data profiles without overriding their existing progress.*

## API Reference

To use the DataManager in any server script, simply require it:
```lua
local DataManager = require(game.ServerScriptService.Server.DataManager)
```

### `DataManager.Get(player: Player, key: string)`
Retrieves a specific value from the player's saved data.
```lua
local name = DataManager.Get(player, "RoleplayName")
```

### `DataManager.GetAllData(player: Player)`
Returns the entire data dictionary for the player. Useful if you need to read multiple values at once.
```lua
local data = DataManager.GetAllData(player)
print(data.Denarii)
```

### `DataManager.Set(player: Player, key: string, value: any)`
Directly sets a specific key in the player's data to a new value.
```lua
DataManager.Set(player, "RoleplayName", "Julius Caesar")
```

### `DataManager.Increment(player: Player, key: string, amount: number)`
Convenience function to add or subtract from a numerical value (like currency).
```lua
DataManager.Increment(player, "Denarii", 50) -- Adds 50
DataManager.Increment(player, "Denarii", -10) -- Subtracts 10
```

## Validation & UI Prompts

The system includes a validation hook (`DataManager.ValidateData`) that runs immediately after a player's profile loads. This checks if the player is missing crucial setup information. 

Currently, it checks if `RoleplayName` or `Gens` are empty strings `""`. If so, it fires the `OnMissingDataEvent`.

### `DataManager.OnMissingDataEvent`
A server-side event that is triggered when a player joins but requires UI intervention to fill out missing information.

**Example Usage:**
```lua
local DataManager = require(game.ServerScriptService.Server.DataManager)

DataManager.OnMissingDataEvent:Connect(function(player, data)
	-- The player is missing setup data!
	-- Fire a RemoteEvent to prompt the client UI to ask for their Roleplay Name/Gens
	-- SetupUIEvent:FireClient(player)
end)
```

## Lifecycle Management
- **Autosaving:** Handled entirely in the background by ProfileStore.
- **Session Locking:** If a player tries to join another server quickly, ProfileStore will hold their data lock until the old server finishes saving, completely preventing item duplication and data loss.
- **On Leave:** Data is automatically saved and the session lock is released when the player leaves or when the server shuts down.

