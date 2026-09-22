# NPC Teleport System Creation Log

## Log 1 - Initial Implementation
**Date:** September 21, 2026

**The Setup:**
The goal was to create an interactive NPC teleportation system in `ForumRomanum`. This feature required:
1. Reusing the raycast hover interaction (highlighting and floating billboard text) from `BookSystemClient.lua`.
2. Replicating the distinct UI styling used in `RomeHub` (`UIBuilder.luau`).
3. Reading metadata from the NPC to dictate the teleportation destination.

Instead of statically inserting a UI into `StarterGui` or hardcoding values, the system dynamically constructs the `ScreenGui` and handles hover and click events entirely from code. 
- We utilized `CollectionService` to tag NPCs with `Teleport` so the client script can automatically bind functionality on the fly.
- Custom Attributes (`PlaceId` as a Number, `GameName` as a String) on the tagged instances define destination parameters.
- ScreenInsets were disabled (`IgnoreGuiInset = true` and `ScreenInsets = Enum.ScreenInsets.None`) to ensure the teleport UI fully covers the screen, just like in `RomeHub`.

**Status:**
Initial implementation dynamically spawned the UI and connected the hover successfully. However, when explicitly placing the `ClickDetector` on the `PrimaryPart` (`HumanoidRootPart`), the mouse interaction failed to trigger because `HumanoidRootPart` is completely transparent (`Transparency = 1`), and `ClickDetectors` natively ignore clicks on fully transparent parts.

---

## Log 2 - Fixing ClickDetector Targeting and UI Positioning
**Date:** September 21, 2026

**The Setup:**
To resolve the `ClickDetector` ignoring clicks on invisible parts and improve the UX of the hover element, we adjusted the script's targeting strategy.
1. **Overhead UI:** The `BillboardGui` (`Adornee`) target was updated to specifically search for a `"Head"` part inside the model, falling back to the `PrimaryPart` if not found. This ensured the "Travel to" UI floated neatly above the NPC's head rather than its waist/root.
2. **Interaction Target:** The `ClickDetector` logic (`getClickPart`) was modified to attach the detector directly to the `Model` itself instead of `PrimaryPart`.

**Status:**
Successful. By parenting the `ClickDetector` directly to the `Model`, Roblox automatically handles raycasting against all visible descendant parts of the model. Players can now click anywhere on the NPC's visible body, seamlessly triggering the `TeleportPromptGui`, which cleanly prompts them to travel using `TeleportService`.

