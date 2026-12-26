# Plan: Traps in the Undercroft

- **Status:** Implemented
- **Date:** 2026-12-25
- **Deliverable:** one spike trap and one swinging blade in Level 1, each with its pressure plate.
- **Uses:** [Pressure-Plate Traps](floor-plate-traps.md) as built. No new mechanic, art or ADR.

Rodrigo asked for one of each trap, not too close to the beginning, with the spikes placed so they
can be used against enemies. The exact spots are the agent's proposal.

## Where they go

| | Spikes | Swinging blade |
|---|---|---|
| Place | Great Hall, at the foot of the Library steps | Ossuary Crypt, entry corridor |
| Before it | Gatehouse, Long Gallery, most of the Hall | Also the Library, Lever 1 and the Cistern |
| Job | A weapon for the player | A hazard to spot |
| Trap centre (x, y, z) | (47, 0, 23.4) | pivot (67.3, 3, 55.15), turned 90° |
| Plate centre | (46.55, 1.24, 18.7), near the top of the steps, tilted 20.6° to lie flush | (63.7, −1, 56) |

The spikes come first, in a bright open room where the player can see what they do. The blade comes
later, in the darkest part of the level, once the player knows what a plate means.

### Spikes: the Library steps

The steps are a 2 m wide ramp from the Hall up to the Library. Everything that chases the player
between the two rooms has to squeeze through, and the spikes fill the bottom of it.

- **Going up:** the player runs up the steps, treads on the plate, and the spikes come up behind
  them as the Hall's enemies follow.
- **Coming down:** the player treads on the plate at the top and keeps running. They clear the spikes
  as they drop, and the Library's orc behind them runs into the next thrust.
- **Avoiding it:** the plate is on the west side of the steps. There is 0.95 m free beside it, just
  enough to walk past, or the player can jump it.

A hit costs 35. That kills a Goblin Archer (30 HP) and leaves an orc (55 HP) with 20.

### Blade: the Crypt entry

The corridor is 6.7 m wide and 4 m high, close to the 6 m debug lane the blade was made for. It
fits without changes to its arm or swing. Everyone going from the Cistern to Lever 2 comes through.

- The plate is on the straight line in, 1.7 m from the doorway. The caster in the Bone Chapel is in
  view beyond, which pulls the eye away from the floor.
- The blade drops from the ceiling 3.6 m ahead, 0.75 s after the click. A player who keeps running
  straight meets it. One who stops, or sees the plate, is fine.
- Slits are cut in the ceiling and the north niche wall, as in the debug scene.

## What was tested

Both spots were tried in a scratch copy of the level, with real enemies and a scripted player that
moves at walking speed.

| Spikes at | Enemies hit when the player retreats | Runs that hit at least one |
|---|---|---|
| **Library steps, going up** | the archer and one or both Hall orcs | 8 of 8 |
| **Library steps, coming down** | the Library orc and a Hall orc | 8 of 8 |
| Gallery entrance to the Hall | one or two, usually an orc | 8 of 8 |
| Warden's Court, south door | one, usually the orc | 8 of 8 |

- The player was never hit on the steps while running, up or down. Stopping on the spikes, or
  crossing them out of time, still costs 35.
- The plate's position matters. At first it was 1.1 m lower, and the player was hit in 6 of 8 runs
  coming down, because the orc trod on it just as they crossed the spikes.
- Squeezing past the plate is safe. The orc then usually follows the same line and misses it too, so
  using the trap is the player's choice.
- The blade hit a player running straight through once. Players hugging either wall got through.
- The blade clears the north wall by 0.12 m. On the south side it stops 0.8 m short.
- No enemy's patrol route crosses either plate, so they won't go off by themselves.

## Other spots considered

- **Gallery entrance to the Hall:** a natural place to retreat, but closer to the start. In a
  corridor 2.5 m wide the spikes can't be walked around, and it catches fewer enemies.
- **Warden's Court:** only one orc there, so the spikes would rarely get used.
- **Long Gallery for the blade:** too close to the start and only 3 m wide.
- **Great Hall for the blade:** 6 m ceiling and 20 m wide, so it is easy to walk around.

## Steps

1. **Tests first,** in `test_undercroft_level.gd`: one of each trap exists, each plate is linked to
   its trap, neither is in the Tower Foot, Gatehouse or Long Gallery, and no patrol crosses a plate.
2. **Builder:** add traps, plates and blade slits to `tools/levels/build_undercroft.gd` as layout
   data (ADR-0033), then regenerate the level. The current level still matches its builder, so no
   hand edits are lost. A rebuild also refreshes some inherited HUD settings, so check that diff.
3. **Bot route:** it runs over both plates. Move it around them, so bot matches still measure the
   same thing.
4. **Bot matches:** compare average and skilled win rates before and after.
5. **Playtest:** lure enemies both ways on the steps, cross the Crypt with and without the plate,
   and play title → play → win/lose → restart. Share screenshots.
6. **Docs:** `README.md` (it says no real level has traps), `docs/GAME_DESIGN.md`, the level map
   plan and `docs/INDEX.md`.

## Risks

- **Spikes make the Hall easier.** One good retreat can take 35 HP off three enemies. The trap then
  needs 90 s to rearm after its 30 s run, so it is roughly once per fight.
- **The runs were scripted.** The player moved at a constant 5 m/s along fixed lines. A real player
  hesitates and dodges, so the playtest has to confirm it feels fair.
- **The plate sits on a slope,** which no plate has done before. It triggered in every test and
  looks right, but its sinking needs a look during the playtest.

## Delegation

Approving this plan delegates regenerating `undercroft.tscn` to the agent.

## Decisions

Rodrigo approved the plan as proposed on 2026-12-25: spikes at the Library steps, the blade in the
Crypt entry, and a blade that catches a player who runs straight in.

## Results

Bot win rates over 20 matches per cell, same seeds:

| Bot | Before traps | Traps, bot ignores them | Traps, bot avoids them |
|---|---|---|---|
| Average | 50% | 5% | 55% |
| Skilled | 85% | 40% | 95% |

- The bot had no notion of traps, and its fights pushed it over the plates. In the middle column
  the blade landed 30 hits and the spikes 24 across 40 matches, and traps dealt 16 of the 27
  killing blows. That is the cost to a player who never notices a trap.
- `BotPilot` now steers around raised plates and running traps, and took no trap hits in 40
  matches. The small gains over "before" are within the noise of 20 matches.
- The avoiding bot never uses the spikes as a weapon, so these numbers don't measure that.
  In the playtest, luring worked both ways: two orcs hit going up, two going down, and the
  spikes never hit the player.
- In the playtest the blade hit a straight runner once for 45, and missed a player who stopped
  on the plate or walked around it. Title, play, death, title, play, win, title ran cleanly.
