# Health potions

Implemented · 2026-12-25

Place two single-use red potions in the Undercroft. Keep enemy counts unchanged so the first playtest isolates the effect of healing.

| Vial | Healing | Placement |
|---|---|---|
| Small | 25% of maximum HP | Great Hall, beside a pillar on the Library side, off the direct path |
| Medium | 50% of maximum HP | Drowned Shrine, visible from the doorway to reward the optional detour |

Use two distinct vial silhouettes with red liquid and bright glass highlights in the DawnBringer 32 palette. Show them as camera-facing pixel sprites.

A living player collects a vial by touching it while injured. Leave it in place at full health. Round healing to the nearest whole HP and use the existing Health.heal method to cap HP and update the HUD. Enemies cannot collect vials. Restore both on level restart.

## Implementation and checks

- Test both sizes with a nonstandard maximum HP, near-full health, full health, dead players, enemies and repeated contact.
- Use a Godot Area3D to detect contact. Add both placements to the Undercroft builder and regenerate the playable scene.
- Inspect both approaches in game, verify collection, HUD changes and restart, run GUT and update the README.
