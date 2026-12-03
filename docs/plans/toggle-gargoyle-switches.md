# Toggleable gargoyle switches

**Status:** Implemented

## Player behavior

- Press E near an inactive gargoyle to open its door and play `pull_down` once.
- Press E again after the pull finishes to close its door and play `retract` once.
- Each animation takes two seconds and holds its final pose. Additional interact presses during playback are ignored so the chain cannot jump between poses.
- A level exit is armed while its objective switch is active. The Torch Keep's inner gate stays independent of the vault switch.

## Implementation

1. Add an explicit deactivate path alongside the existing idempotent activate path. Have player interaction select the next state. Use the existing editable `SpriteFrames` asset for both animation directions.
2. Extend the existing objective event pattern with a deactivation event. Restore door visibility and collision on close, and disarm the level exit when its objective is deactivated. Wire the debug inner lever to close only its assigned gate and keep it independent of the final objective.
3. Cover both transitions, rapid repeat input, door collision, and exit state in GUT. Playtest all four switches through activation, deactivation, and reactivation, including the two gates in Torch Keep.
