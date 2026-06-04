# MVP Timeline (4 weeks)

The plan below is reproduced verbatim from the project brief (Section 7). Each week ends
with a concrete **"Done when"** acceptance criterion.

- **Week 1 — Foundation.** Project setup, retro render pipeline (low-res viewport +
  nearest filter), FPS controller (WASD + mouse look + gravity/jump), one grey test
  room. **Get a macOS export building this week** so packaging is never a late surprise.
  - *Done when:* I can walk and look around a test room in a low-res retro window, and a
    Mac build runs.
- **Week 2 — Combat core.** `projectile.tscn` + `health.gd` component, one working spell,
  one enemy that chases and dies when hit.
  - *Done when:* casting a projectile at an enemy damages and kills it, and the enemy can
    damage me.
- **Week 3 — Level + systems.** Build the actual mini-level blockout (CSG boxes in
  editor), add a key/door or switch objective, a second spell, a second enemy type, a
  mana resource, and the HUD.
  - *Done when:* the level is traversable end-to-end with the objective gating progress,
    and HUD shows health + mana.
- **Week 4 — Close the loop + polish.** Win/lose states, level entry/exit, sound stubs,
  retro polish (fog, palette feel), playtest and fix, package the Mac build.
  - *Done when:* a full playthrough from start to win/lose works in a packaged macOS
    build.

**Scope discipline:** no new mechanics after Week 2. Weeks 3–4 are for assembling and
tuning what already works.
