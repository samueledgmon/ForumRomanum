# UI Design Rules & Style Guidelines

This document outlines the standard UI conventions and styling trends that must be followed for all interface elements within the ForumRomanum and RomeHub systems.

## Universal ScreenGui Rule
For **every** UI element created in the future, you must explicitly set `ScreenInsets` to `None`.
```lua
ScreenGui.ScreenInsets = Enum.ScreenInsets.None
```
**Why?** Setting this to `None` ensures that the UI extends across the entire screen, completely ignoring the default device safe areas (like the top bar padding on mobile devices). This creates a more immersive, fullscreen experience and prevents awkward floating gaps at the edges of the screen.

## RomeHub Style Aesthetic
When creating new thematic UI panels (such as menus, prompts, or data displays), the following styling rules generally apply to match the established "Hub" aesthetic:

- **Primary Backgrounds**: Deep, dark reds/browns. The standard color is `Color3.new(0.54, 0.26, 0.17)`.
- **Typography**: 
  - Font: `Guru` (Bold for headers, Regular for body text).
  - Text Colors: Predominantly White (`1,1,1`), with light grays for unselected/subtext.
- **Borders & Trim**:
  - Elements should have rounded corners using `UICorner` (typically `UDim.new(0, 8)`).
  - Borders should utilize `UIStroke` with gradients (often rotated 45 or 90 degrees) or solid White rims.
- **Buttons**:
  - Accept/Submit buttons generally use a muted green: `Color3.new(0.305, 0.772, 0.203)`.
  - Secondary/List buttons usually feature a darker hue of the background color.

*Always review existing elements like the NameChanger or the HUD to ensure consistency before building new UI.*

