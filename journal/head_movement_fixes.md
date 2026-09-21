# Procedural Head Movement & Animation Troubleshooting Log

## Log 1 - The Split-Loop Architecture (Current Setup)
**Date:** September 21, 2026

**The Setup:**
To bypass the read-only restriction on `Motor6D.C0` (caused by Roblox's `AvatarJointUpgrade` / dynamic constraint conversions), the script directly manipulates the `CFrame` of `WaistRigAttachment` and `NeckRigAttachment`.

To prevent the engine from heavily throttling the core walk/jump animations (`Animator`) on other players, the execution loop is split based on network ownership:
1. **Local Player:** Applied in `RunService.RenderStepped` to sync perfectly with the `Camera.CFrame` and prevent 1-frame jitter.
2. **Other Players:** Applied in `RunService.Stepped` (PreSimulation). Modifying structural attachments before the physics step allows the engine to absorb the rig changes naturally, preventing out-of-band spanning-tree invalidations that trigger the "8-bit" animation throttle.

**Status:**
Failed. The `Attachment.CFrame` fallback still caused the engine to flag the rig as structurally "dirty," forcing a throttle on the Animator for other players.

---

## Log 2 - PreSimulation Transform Pipeline (Current Setup)
**Date:** September 21, 2026

**The Setup:**
We discovered that `AvatarJointUpgrade` dynamically replaces `Motor6D`s with `AnimationConstraint`s at runtime. Unlike visual `Motor6D`s, `AnimationConstraint`s are literal physics constraints. Modifying their `.Transform` property in `RenderStepped` misses the physics simulation step entirely, which is why Log 5 (our previous `Transform` attempt) "completely didn't work".

To correctly procedurally animate an `AnimationConstraint` without breaking rig caches:
1. **PreAnimation:** We mathematically erase our previous frame's offset (`offset:Inverse() * Transform`) so the Animator evaluates from a pristine state.
2. **Stepped (PreSimulation):** We calculate and apply the Left-Multiplication offset (`offset * Transform`) for *both* local and other players. Because this happens exactly when the physics engine expects constraints to update, the pose is solved perfectly without any spanning-tree throttles.

**Status:**
Successful. Moving the `Transform` manipulation to the PreSimulation phase flawlessly layered the procedural offsets over the active animations. Because no structural attachments were touched, the rig cache remained intact, allowing the engine to run all core `Animator` tracks on other players at a perfectly smooth 60 FPS.

