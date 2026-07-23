# Common Mistakes — Sheep Defense

## 1. Tower Collision Not Registered
New tower types MUST call `add_to_group("obstacle")` on their collision body, or wolves will walk through them.

## 2. Wolf Not Removed from GameManager
Always call `GameManager.unregister_wolf(self)` in `die()`. Forgetting this causes targeting to break and sheep release to fail.

## 3. Upgrade Path Lock Not Checked
Once `upgrade_path` is set, no other path can be chosen. `upgrade_attribute()` and `upgrade_element()` both enforce this — don't bypass it.

## 4. Sheep Reset After Reparent
When a wolf carrying the sheep dies, `release_sheep()` calls `sheep.reset_position()` which reparents back to the scene. The wolf must clear `_grabbed_sheep = false` BEFORE the reparent, or the sheep gets stuck.

## 5. Projectile Leak
Projectiles that fly off-screen without hitting anything must self-destruct. Always include a lifetime timer or check `is_instance_valid(target)` in `_physics_process`.
