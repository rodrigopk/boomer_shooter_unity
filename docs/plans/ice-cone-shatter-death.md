# Ice Cone death and contact shatter

**Status:** Implemented

## Player experience

A lethal Ice Cone tick replaces the enemy with a 128×128 DawnBringer 32
billboard. A featureless humanoid with raised arms appears fully encased in ice.
The frozen frame stays until the player or a living enemy approaches. The ice
starts cracking just before the actor reaches it. Shards scatter, settle
briefly, and disappear.

If the player or another living enemy is already within range when the statue
appears, show the frozen pose briefly and then shatter. Each statue shatters
once, including when several actors reach it together.

## Implementation

1. Author an intact frozen pose and a one-shot shatter sequence in one
   editable Aseprite source. Keep the floor anchor consistent and verify that
   every visible pixel in the export uses the project palette.
2. Assign the animations through Ice Cone's existing spell resource. An
   optional `shatter` animation enables contact detection for that death
   visual. The frozen pose uses the existing `death` animation slot.
3. Give the ice visual a level-owned `Area3D` that detects bodies on the
   existing player and enemy collision layers. Extend the upright trigger a
   short distance beyond the visible ice. Ignore dead actors and remember
   qualifying contact during the opening pose. Start shattering once and release the visual when the
   animation finishes. The enemy leaves combat immediately on lethal damage.

## Verification

- Exercise actual Ice Cone damage, then trigger the statue independently with
  the player and an enemy. Cover simultaneous and already-overlapping actors.
- Check that the statue holds without contact, projectiles pass without
  triggering it, and the final shatter frame is followed by cleanup.
- Verify that Firebolt and Lightning still leave their ash piles and that all
  GUT tests pass. Open a Godot preview of the freeze and shatter sequence.
