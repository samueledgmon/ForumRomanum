# UI Design Standards (Forum Romanum)

Based on the existing UI modules (HUD, NameChanger, TeleportUI), all new UI should follow these conventions:

## Fonts
- **Primary Font:** Guru (`rbxasset://fonts/families/Guru.json`)
- **Font Weight:** `Enum.FontWeight.Bold` for Titles/Headers, `Enum.FontWeight.Regular` for body text and buttons.

## Colors
- **Main Backgrounds:** Black (`Color3.new(0, 0, 0)`) or Dark Brown (`Color3.new(0.54, 0.26, 0.17)`).
- **Text:** White (`Color3.new(1, 1, 1)`) for titles. Light gray (`Color3.new(0.8, 0.8, 0.8)`) for secondary text.
- **Currency (Denarii):** Gold (`Color3.new(1, 0.8, 0.2)`).
- **Generic Buttons:** Dark Brown (`Color3.new(0.3, 0.15, 0.1)`).
- **Action/Submit Buttons:** Green (`Color3.new(0.305, 0.772, 0.203)`).
- **Error/Invalid Text:** Red (`Color3.new(1, 0.3, 0.3)`).

## Borders & Corners
- **CornerRadius:** `UDim.new(0, 8)` for main container frames and large action buttons. `UDim.new(0, 4)` for smaller list items/buttons.
- **UIStroke (Rim):** Often used on main containers. White (`Color3.new(1, 1, 1)`) or Steel Blue (`Color3.new(0.337, 0.517, 0.592)`).

## Layout & Architecture
- Do not use Roact/Fusion unless explicitly asked. Stick to Vanilla Lua instantiation (`Instance.new`) inside `.client.luau` files.
- Always use `ScreenGui.ResetOnSpawn = false` for persistent menus.

