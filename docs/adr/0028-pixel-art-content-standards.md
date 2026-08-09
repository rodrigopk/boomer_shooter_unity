# ADR-0028: Pixel-art content standards — palette, resolution budget, import settings

- **Status:** Accepted
- **Date:** 2026-08-07

## Context

[ADR-0003](0003-retro-rendering-via-project-settings.md) established *how* the
retro look is produced — low base viewport, `viewport` stretch, `Nearest`
default filter, billboard `Sprite3D` enemies — but it predates any authored art.
It settled the rendering mechanism, not the content standard.

Authored art introduces failure modes that project settings do not cover:

- Art will come from **mixed origins** — hand-drawn and AI-generated. Without a
  shared colour discipline, assets read as if they came from different games.
- At a **640×360** viewport, an enemy is roughly 100px tall on screen. Source
  art authored at arbitrary sizes is either wasted detail or visible mush.
- Two project settings actively work *against* pixel art if left alone.
  `import_etc2_astc=true` applies lossy VRAM compression that blurs hard pixel
  edges, and `default_texture_filter=0` only covers **2D canvas items** — 3D
  materials carry their own filter, so untouched wall textures render smoothed.

These are cheap to specify now and expensive to retrofit once a body of art
exists.

Rationale and measurements are in
[`../tooling/pixel-art-tooling.md`](../tooling/pixel-art-tooling.md).

## Decision

We will adopt four content standards for all authored art.

**1. One forced palette.** Every asset — hand-drawn or AI-generated — is
force-quantized to a single palette file committed under `assets/palettes/`.
The starting palette is **DawnBringer 32**, which ships as an Aseprite preset.

The *rule* is the architectural decision; the specific 32 colours are content
tuning. Swapping the palette file does not require a new ADR. Abandoning the
single-forced-palette rule does.

**2. Resolution budget**, per asset type:

| Asset type | Source size |
|---|---|
| Enemy billboards | 128×128 |
| Wall / floor / ceiling tiles | 64×64 |
| Weapon viewmodel & HUD | native 640×360 scale, never upscaled from smaller |

**3. Constant texel density** on world surfaces: **32 texels/m** (a 64px tile
covering 2m). Uniform density is what keeps one wall from looking crisp next to
a blurry neighbour.

**4. Import settings**, applied to every pixel-art texture:

- **Compress → Mode = Lossless** — overrides the project's VRAM compression.
- 3D materials: `BaseMaterial3D.texture_filter` = **Nearest with Mipmaps**.
- `Sprite3D`: node `texture_filter` = **Nearest**.
- Mipmaps **on** for 3D textures, **off** for 2D (HUD, viewmodel).

## Alternatives considered

- **No standard; judge per asset** — fastest per asset, but mixed-origin art
  drifts immediately, and drift is only visible once enough assets exist to
  compare, by which point fixing it means reworking all of them.
- **Author at high resolution and downscale on import** — a common 3D-art habit,
  but pixel art is defined at its native resolution. Downscaling produces
  in-between colours and soft edges, defeating the look.
- **Leave VRAM compression at the project default** — smaller textures and less
  per-asset fiddling. Rejected: lossy block compression destroys exactly the
  hard edges the whole aesthetic depends on, and the memory saving is
  irrelevant at these sizes.
- **Lock the specific palette in this ADR** — stronger consistency guarantee,
  but ADR bodies are immutable once Accepted, so a palette change we have not
  yet earned the right to have an opinion about would need a superseding ADR.

## Consequences

- New assets have a spec to hit, and mixed-origin art reads as one game.
- The palette does **not** constrain the final frame. Godot's lighting and the
  fog from [ADR-0017](0017-retro-environment-and-fog-resource.md) blend colours
  at render time, so the framebuffer contains far more than 32 colours. This
  standard disciplines *source art* only. A literal N-colour screen would need a
  palette-quantising post-process pass — out of scope, and it would revisit
  ADR-0003's "project settings, not shaders" stance.
- Because lighting darkens textures, palettes must have long dark-to-light value
  ramps. A palette of flat unrelated colours crushes to mud in shadow. This
  constrains future palette swaps more than the colour count does.
- Import settings are **per-texture and manual**. Nothing enforces them, and a
  forgotten one shows up as a single blurry surface. This is the weakest part of
  the decision; a future import-preset or a check in the test suite would close
  it.
- Changing the resolution budget later invalidates existing art, so it is worth
  treating the numbers as firm rather than provisional.
