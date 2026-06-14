# ADR-0017: Retro environment & fog via a committed `Environment` resource

- **Status:** Accepted
- **Date:** 2026-06-12

## Context

Week 4's brief includes "retro polish (fog, palette feel)". GAME_DESIGN.md calls for a
"limited-palette feel, optional fog for depth and atmosphere." Today the level's only
lighting is three `OmniLight3D` nodes; there is **no `WorldEnvironment`, no `Environment`
resource, and no fog** anywhere, and `project.godot` has no `[environment]` section.

ADR-0003 is the binding constraint: the retro look is achieved through **global
project / environment settings, not per-object shaders**, and the base render is a
640×360 viewport upscaled with **integer scaling** (ADR-0009). Any atmospheric effect
must therefore be a global, scene-level setting and must not introduce post-processing
that blurs or dithers the deliberately chunky pixels.

## Decision

We will add a single committed **`Environment` resource**
(`resources/environment/retro_environment.tres`) and have the human attach it to a
**`WorldEnvironment`** node in `main.tscn` (global for the gameplay scene). The resource:

- **Fog enabled at a subtle density** — a depth cue and atmosphere, tuned so the Ranged
  Caster remains visible at its detection range.
- **Muted ambient light** (low-saturation grey) at moderate energy, to soften the harsh
  contrast of the point lights and give the "limited-palette feel."
- **No pixel-breaking post-processing** — tonemapping left at the default/linear, and
  bloom, depth-of-field, glow, and color-adjustment effects all disabled.

The agent authors the `.tres` (text-editable) with conservative defaults; the human
tunes fog density / ambient energy in the editor and wires the `WorldEnvironment`
(`docs/tutorials/add-world-environment-and-fog.html`). A `DirectionalLight3D` may be
added in the editor for overall scene fill. No GDScript changes are required.

## Alternatives considered

- **A post-process color-grade / palette-quantize shader.** Could give a stronger
  "limited palette" look, but it is a per-screen shader that risks blurring pixels and
  directly contradicts ADR-0003's "project settings, not shaders" rule. Rejected.
- **Per-mesh fog or per-material overrides.** Scatters the look across many CSG nodes,
  contradicts the global-settings principle, and is harder to tune coherently. Rejected.
- **Fog configured in `project.godot` `[environment]` (default environment).** Viable,
  but a committed `.tres` attached to a `WorldEnvironment` is more discoverable, easier
  to tune in the inspector, and scoped to the gameplay scene (the title screen need not
  inherit dungeon fog). Rejected in favor of the explicit resource.

## Consequences

- **Benefit:** Atmosphere and palette feel arrive as a single, inspectable, tunable
  resource that extends ADR-0003's global approach without per-object shaders.
- **Benefit:** The retro pixel integrity is preserved — no post-FX, integer scaling
  untouched.
- **Downside / accepted cost:** Fog density is a tuning knob that can over- or
  under-occlude; mis-tuning could hide enemies. Mitigated by a conservative default and
  an explicit playtest check ("enemies visible at range, pixels stay sharp").
- **Downside:** Pure rendering, so it is verified by manual visual inspection, not unit
  tests.
- **Future impact:** Additional levels can share `retro_environment.tres` or derive
  per-level variants; the `WorldEnvironment` + resource pattern is the reuse point.
