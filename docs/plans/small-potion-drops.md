# Small potion drops

Implemented · 2026-12-25

Give each Melee Chaser (orc) and Goblin Archer an independent 10% chance to leave one small health potion on death. Ranged Casters and other enemies have no chance by default. Keep the Great Hall and Drowned Shrine potions unchanged.

## Balance

> **Tuning update, 2026-12-25:** the chance was raised from 10% to 25% because the game felt too hard. A full clear now yields 2.5 extra potions on average, and about 6% of full clears yield none. The figures below describe the original 10%.

The Undercroft has eight orcs and two goblins. Defeating all ten yields one extra potion on average. About 35% of full clears yield none, 39% yield one and 26% yield two or more. Each small vial restores up to 25% of maximum health. Track drops and actual healing separately during playtesting, since a vial may go unused.

## Implementation and checks

- Tune the chance on the existing EnemyData resources. Roll once when death is confirmed, regardless of damage type. Shattering a frozen statue gives no second roll.
- Reuse the small health potion scene. Place it on the floor at the death site, outside the dying enemy's node tree, and defer insertion until physics callbacks finish. Skip sites with no floor beneath them.
- Preserve existing pickup behavior. Only injured living players collect a vial. Uncollected drops disappear when the level unloads.
- Test deterministic rolls below and at the threshold, both eligible types, caster exclusion, and prevention of duplicate drops. Verify floor placement, pickup, HUD healing and restart in Godot. Run GUT and update the README.
