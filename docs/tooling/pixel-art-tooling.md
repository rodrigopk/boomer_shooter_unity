# Tooling: Pixel Art & Textures

Research into tools for authoring the game's sprites and textures, ranked by
**community adoption**, **learning curve**, and **compatibility with this project**.

Status: **decided.** The outcome is recorded in
[ADR-0027](../adr/0027-aseprite-as-art-source-and-importer.md) and
[ADR-0028](../adr/0028-pixel-art-content-standards.md) — see
[Decisions this forced](#decisions-this-forced). This document stays as the sourced
reasoning behind them, plus the palette guidance, import gotchas and glossary.

New to the terms used here? See the [Glossary](#glossary) at the bottom.

## Constraints this is optimising for

From the repo and the brief:

| Constraint | Source | Consequence |
|---|---|---|
| 640×360 viewport, `integer` scale mode | `project.godot` | Assets are **small**. An enemy is ~100px tall on screen, not 1024. |
| Billboard `Sprite3D` enemies | [ADR-0003](../adr/0003-retro-rendering-via-project-settings.md), `scenes/enemies/enemy.tscn` | Enemies are flat textures, already wired — a texture swap is the entry point. |
| `gl_compatibility` renderer, `import_etc2_astc=true` | `project.godot` | **VRAM compression will destroy pixel art** unless overridden per-texture. |
| Human owns the Godot editor; agent owns text | `CLAUDE.md` | Prefer tools with a text-file or CLI import path the agent can script. |
| Weeks 3–4 are assemble-and-tune, no new mechanics | [MVP_TIMELINE](../MVP_TIMELINE.md) | A multi-week art pipeline is out of scope for MVP. Pick the cheap path now. |
| Method: AI-generate then hand-clean | brief | The AI tool must plug into the editor you clean up in, or you'll live in export/import hell. |
| Budget: small one-off purchases | brief | Favours one-time licences over subscriptions. |
| Must work on **macOS and Debian** | brief | See [OS compatibility](#os-compatibility) — this rules one option down. |

## Recommendation

```
Aseprite ($19.99, one-time)          ← the hub: draw, clean, force palette, tiled preview
  └── Godot Aseprite Wizard (free)   ← .aseprite → SpriteFrames/AnimatedSprite3D
  └── AI layer: TRIAL BEFORE BUYING  ← see below; the obvious buy has a sunset warning
```

Buy Aseprite. It is the only part of this with no real counter-argument.

**Where to buy — official links only:**

- **Direct from the vendor (recommended): <https://www.aseprite.org/buy/>** — $19.99. Per
  the vendor's FAQ this gets you the Windows, macOS and Ubuntu builds *plus a Steam key*,
  so it strictly dominates buying on Steam. Updates are manual, via your account.
- **Steam: <https://store.steampowered.com/app/431730/Aseprite/>** — same $19.99, same
  software, automatic updates through the Steam client, but no separate direct download.

Either way the program is **DRM-free** and runs standalone. Aseprite is also sold via
Humble, Gumroad and itch.io; legitimate, but they offer nothing the direct purchase
doesn't. The source is on [GitHub](https://github.com/aseprite/aseprite) and can be
compiled for personal use at no cost — the sanctioned free route, and the one the vendor
points Linux users to when the packaged build misbehaves.

**Do not buy an AI extension yet.** Retro Diffusion's Aseprite extension — the option that
best fit your stated budget — carries a phase-out notice (below). Spend nothing until
you've used Retro Diffusion's 50 free web credits and PixelLab's free trial on a real
asset from this game.

Try **Pixelorama** (free) for an evening first if you want to find out whether you enjoy
pixel art before spending anything. It is genuinely good now. But the AI extensions and
the Godot importer all target Aseprite, so Pixelorama is an evaluation tool here, not a
destination.

## OS compatibility

Your machine is an **Apple Silicon M4 Pro / 48 GB**, and you also want Debian.

| Tool | macOS | Debian / Linux | Notes |
|---|---|---|---|
| **Aseprite** | ✅ Universal binary, native on Apple Silicon | ⚠️ Official `.deb` targets **Ubuntu 20.04+**. The FAQ says those packages "can be uncompressed and executed in other distributions too". Debian works in practice; it isn't officially certified. Compiling from source is supported and documented. | Also on Steam for Linux. DRM-free either way. |
| **Pixelorama** | ✅ itch.io + GitHub Releases | ✅ Flathub, Steam, GitHub Releases | Also runs **in a browser** — zero-install fallback on any machine. |
| **Godot Aseprite Wizard** | ✅ | ✅ | Pure GDScript; runs wherever Godot runs. Needs the Aseprite binary path configured — on macOS it lives *inside* the `.app` bundle, a common setup snag. |
| **Retro Diffusion** (Aseprite ext.) | ✅ Apple Silicon supported. Dev-tested on M1 Pro/64 GB (26s per 64×64) and M2 Air/16 GB (50s). **Your 48 GB M4 Pro is comfortably above the 16 GB floor.** | ⚠️ Needs NVIDIA CUDA (GTX 1050 Ti+) or a recent AMD card (7000-series, plus 6700/6800). Runs on CPU, but very slowly. | Generation is **local**, not cloud — hence the hardware floor. |
| **Retro Diffusion** (web) | ✅ | ✅ | Browser-based, credits. Runs the *newer, larger* models — better quality than the local extension. |
| **PixelLab** | ✅ | ✅ | Runs on **cloud GPUs**, so no local hardware requirement at all. Most portable of the AI options. |

## Editors

Adoption figures are GitHub stars and last-push dates, pulled 2026-08-07. I weighted
these over the "best of 2026" listicles, most of which are SEO content published by the
AI-tool vendors they recommend.

| Tool | Adoption | Learning curve | Fit for this project |
|---|---|---|---|
| **Aseprite** ($19.99) | 38.6k ★, pushed today. The de-facto standard; every tutorial assumes it. | Moderate. Animation timeline + tags + onion skinning are learnable in an afternoon. | **Best.** Tiled Mode for seamless walls, palette forcing, tags → Godot animations, and the AI tools plug in as extensions. |
| **Pixelorama** (free) | 10.1k ★, v1.2 (2026-07-29), pushed today. Built *in Godot 4.6*. | Gentlest. Familiar UI if you've been in the Godot editor. | Good editor, weak pipeline. No Aseprite-Wizard path, no AI extensions. Tilemap + 3D-layer features are nice extras. |
| **LibreSprite** (free) | 8.2k ★, pushed 2026-06-15. | Same as Aseprite (it's a 2016 GPL fork). | Missing everything added since the fork: tilemaps, slices, reference images. Its CLI *may* substitute for Aseprite's in the Wizard, but that's an unsupported path. Skip. |
| **Krita / GIMP** (free) | Huge, but general-purpose. | Steep, and none of it is pixel-art-specific. | Wrong tool. No animation tags, no palette discipline, no per-pixel workflow. |

## AI generation layer

| | **Retro Diffusion** | **PixelLab** |
|---|---|---|
| Model | Purpose-trained pixel-art diffusion (Astropulse). Best raw pixel fidelity — grid-aligned, correct palettes. | Purpose-trained, plus structural tooling on top. |
| Where it runs | Aseprite extension generates **locally on your GPU**. Website runs bigger, better models on credits. | **Cloud GPUs.** No local hardware requirement. |
| Pricing | Extension **$65** one-time, or **Lite $20**. Website: credits, 50 free on signup. | Subscription — tiers *Apprentice / Artisan / Architect*, reported ~**$12/mo**. Free trial, no card. |
| Killer feature | Cleanest output; least cleanup. Texture-map and tiling generation. | **4- and 8-directional rotations** + skeleton animation + tileset generation. Ships an **MCP server** — I could drive generation directly from this session. |
| Weakness | Poor consistency across poses. The local extension runs *smaller* models than the website, so it is **not** where the best quality lives. Animation in the extension still goes through the API and still costs credits. | Output needs more cleanup than Retro Diffusion. Recurring cost. |

> [!WARNING]
> **The Retro Diffusion itch.io product page states the Aseprite extension "is in the
> process of being phased out for Retro Diffusion's own native pixel art editor,"**
> expected within the year for existing owners. I could not corroborate this from a
> devlog or the official docs — treat it as a single-source claim, but *verify it before
> spending $65*, because it undercuts the entire reason to prefer an in-Aseprite AI tool.

**What to actually do:** trial both for free on a real asset from this game — one wall
texture and one enemy frame. Retro Diffusion gives you 50 web credits; PixelLab has a
free trial. Then decide. If Retro Diffusion wins and the phase-out is real, **Lite at $20
is the lower-regret buy** than the full $65.

Honest caveat: at 640×360, an enemy sprite is ~100px tall. AI artifacts that vanish at
1024px are glaring at 128px. Budget real cleanup time; the AI gives you a base and a
palette, not a finished frame.

## Per asset type

### Enemy billboards — the one genuinely hard problem

Hexen/Doom enemies are *N animation frames × 8 rotations*. That's 40+ hand-authored
frames per enemy. Three routes:

1. **Front-facing only (recommended for MVP).** One rotation, Y-billboarded. Plenty of
   retro-likes ship this. `enemy.tscn` already has a `Sprite3D` pointed at `icon.svg` —
   swap the texture, upgrade to `AnimatedSprite3D` when you want walk/attack/death cycles.
   Cost: a handful of frames per enemy.
2. **PixelLab 8-directional rotation.** Purpose-built for exactly this. Costs a
   subscription and locks the enemy look to what the model gives you.
3. **Blender → 8-direction batch render.** How the original Doom did it and how most
   modern retro FPS still do. Free, and the most control. But: the well-known addon
   (`DirectionalSpriteBatchRender`) is **stale — last pushed 2021, 26 ★**, so you'd be
   writing your own render script. And it means learning Blender, low-poly modelling and
   rigging. That's weeks, not days.

Given the timeline says weeks 3–4 are assemble-and-tune: **do (1) now.** Revisit (2) or
(3) post-MVP if the flat look bothers you.

**Author size:** 128×128 canvas. At 75° vertical FOV on a 360px-tall viewport, a 1.8m
enemy is ~105px tall at 4m and ~210px at 2m, so 128 gives headroom without waste.

**How enemy art is wired (since the orc chaser, [plan](../plans/orc-chaser-sprite.md)):**

- Draw on the 128×128 canvas with the figure's **feet on row 126**. A 1.8 m figure is
  ~115 px tall.
- All enemy types share `enemy.tscn`, so each type's art goes in its `EnemyData` resource's
  `sprite_texture`; `Enemy._ready` applies it. A type without one keeps the `icon.svg`
  placeholder.
- The shared `Sprite3D` uses `pixel_size = 0.0157` m/px and `offset = (0, 5)`. That puts
  row 126 at the collision capsule's base (−0.9 m) and one scale across every enemy, so
  a taller creature is simply drawn taller on the canvas.
- Import: Lossless, mipmaps on (ADR-0028). The `Sprite3D` already filters with Nearest.
- The orc is generated by `tools/art/orc_chaser.py` (shapes → shading → outline →
  PNG), then converted to an indexed `.aseprite` source. Its docstring has the
  regenerate commands.

### Wall / floor / ceiling textures

**Aseprite's Tiled Mode** (`View → Tiled Mode → Both Axes`) is the entire answer. You
draw with the canvas wrapping live, so seams are impossible to miss. For 64–128px
Doom-style walls you need nothing else.

Explicitly **not** recommended:

- **Material Maker** (free, 5.8k ★, v1.7, Godot-based, actively developed) — an excellent
  Substance Designer alternative, and the wrong shape for this. It produces high-res PBR
  material sets; you want 64px indexed-palette bitmaps. Optional use: generate base
  grunge/noise, then downscale and palette-quantize in Aseprite.
- **Laigter** (normal-map generator, 1.3k ★, active) — the game has no normal-mapped
  lighting at this fidelity.

**Author size:** 64×64 per wall tile, and hold **texel density constant** across every
surface (e.g. 64px per 2m = 32 texels/m). Inconsistent density is the single most
common thing that makes a retro FPS look amateur — one wall crisp, the next mushy.

### Weapon viewmodel & VFX

The viewmodel is currently drawn procedurally as a 2D screen-space overlay
([ADR-0022](../adr/0022-weapon-viewmodel-procedural-2d-overlay.md)). Replacing it with
sprite frames is a straight swap to `AnimatedSprite2D` — Aseprite tags map onto it
directly via the Wizard. Author at native 640×360 scale (a viewmodel occupying the lower
third is ~200–250px tall), never scaled up from smaller.

## Palettes

### What Lospec is

[Lospec](https://lospec.com/) is the pixel-art community's shared resource site, running
since 2017. Two parts matter here:

- **[Palette List](https://lospec.com/palette-list)** — a searchable database of colour
  palettes, both historical hardware palettes (NES, Game Boy, CGA) and palettes designed
  by pixel artists. Each one downloads as `.gpl` (GIMP), `.ase` (Aseprite/Photoshop),
  `.pal`, `.hex` or `.png` — so it drops straight into Aseprite.
- **500+ tutorials**, many specifically on colour ramps and hue-shifting.

It is free, donation-funded, and the standard answer to "where do I get a palette".

### How to pick one

**1. Pick a size.** 16 colours forces maximum cohesion but is genuinely hard mode. 64 is
loose enough that you lose the discipline. **32 is the right call here.**

**2. Understand what the palette actually buys you in 3D.** This matters and is
counter-intuitive: Godot's lighting and the fog from
[ADR-0017](../adr/0017-retro-environment-and-fog-resource.md) blend colours *at render
time*, so the final frame will contain thousands of colours no matter what palette you
author in. The palette disciplines your **source art** — that's what makes a hand-drawn
wall and an AI-generated enemy look like they belong in the same game. If you ever want a
literal N-colour screen, that's a palette-quantising post-process shader, and it's a
post-MVP idea.

**3. Because 3D lighting darkens textures, prioritise long value ramps** — several steps
from dark to light within each hue family. A palette of 32 flat, unrelated colours will
crush to mud the moment a surface falls into shadow.

**4. Reserve 3–4 slots for "things that glow."** Hexen's look is desaturated stone, earth
and rust with a few high-saturation accents. Keep those accents *only* for magic,
projectiles and pickups, and readability in a dark dungeon comes for free.

**5. Concrete recommendation: [DawnBringer 32](https://lospec.com/palette-list/dawnbringer-32).**
32 colours, from 2012, the single most-documented palette in pixel art — it ships as a
default preset in Aseprite, so there is nothing to install. Excellent ramps, muted earth
tones with saturated accents, which is exactly the Hexen brief. Alternatives worth a look:
[AAP-64](https://lospec.com/palette-list/aap-64) (more room, very smooth ramps),
[Resurrect 64](https://lospec.com/palette-list/resurrect-64),
[Endesga 32](https://lospec.com/palette-list/endesga-32) (warmer and more saturated than DB32).

**6. Commit to it for a week before customising.** Palette-fiddling is the most seductive
form of procrastination in pixel art. Add colours only when you hit a wall you can name.

## Godot integration, and the gotchas that will bite

**Godot Aseprite Wizard** (free, 1.3k ★, v9.8.0-4 for Godot 4, released 2026-03-03) is
an editor addon that imports `.aseprite` files into `SpriteFrames`, `AnimatedSprite2D/3D`
and `AnimationPlayer`. It converts Aseprite frame durations to Godot FPS, splits each
Aseprite tag into a named animation, and honours forward/reverse/ping-pong. It's
development-only — remove it later and imported animations keep working.

It shells out to the **Aseprite CLI binary**, so it hard-requires an Aseprite install.
That is the practical lock-in behind the recommendation above.

Eight things that will look broken if you skip them:

1. **VRAM compression.** `import_etc2_astc=true` is set project-wide. ETC2/ASTC blur hard
   pixel edges into mush. Set every pixel-art texture's import **Compress → Mode =
   Lossless**, or the whole exercise is wasted.
2. **3D texture filtering is per-material, not the project setting.**
   `default_texture_filter=0` only covers 2D canvas items. For CSG walls set
   `BaseMaterial3D.texture_filter` to **Nearest with Mipmaps** — nearest for the crunch,
   mipmaps to stop distant walls shimmering. For `Sprite3D`, set the node's own
   `texture_filter` to Nearest.
3. **Mipmaps: on for 3D, off for 2D.** Wall textures need them (see above). HUD and
   viewmodel sprites must not have them.
4. **One shared palette, forced.** Use Aseprite's palette-forcing on *every* asset,
   AI-generated or hand-drawn. This is the single highest-leverage trick for making
   mixed-origin art read as one game.
5. **`CSGBox3D` UVs are per-face `(0,0)`–`(1,1)`, never world-unit.** Measured empirically
   (headless script reading `surface_get_arrays()` on a `(2,3,0.3)` box): every face —
   regardless of its physical size — normalizes to a flat 0–1 UV range. Two consequences:
   a texture **never tiles on its own**, so a tileable wall/floor surface needs
   `uv1_scale` set explicitly (`face_size_in_metres / texture_size_in_metres`) to repeat a
   tile across it; and a texture **always stretches to fill whatever aspect ratio the face
   has**, so a non-square prop (like a door) must be authored at the face's own aspect
   ratio or it distorts. `CSGBox3D.material` is also a single material for all six faces —
   a texture sized for the main face will stretch at the wrong aspect onto thin edge faces
   too, which is usually fine since those are rarely seen edge-on.
6. **`uv1_scale`'s X/Y axes don't consistently mean "width"/"height" across
   differently-oriented `CSGBox3D` walls.** Measured on a scaled `(20, 5, 0.5)` box (world
   size driven by transform *scale*, not `size` — doesn't change the UV mechanism above):
   on a **Z-normal face** (thin along Z, wide along X — e.g. a wall running east–west)
   `UV.x` follows local X (width) and `UV.y` follows local Y (height); on an **X-normal
   face** (thin along X, wide along Z — e.g. a wall running north–south) `UV.x` follows
   local Y (height!) and `UV.y` follows local Z (width). U and V are **swapped** between
   the two orientations. Compute each wall's `uv1_scale` from its own local-axis mapping,
   not a single `(width/2, height/2, 1)` formula applied uniformly, or half the walls end
   up at double the intended texel density and half at half — a subtle inconsistency, not
   an obvious break, which is exactly what makes it worth checking rather than assuming.
7. **A Y-normal face (a floor's top, or a ceiling's underside) maps `uv1_scale` to yet a
   third combination — neither wall convention above.** Measured on a scaled
   `(20, 0.5, 12)` box (the real `StartFloor` footprint): on the **top face** (normal
   `+Y`), `UV.x` follows local **Z** and `UV.y` follows local **X** — i.e. `uv1_scale.x`
   should be derived from the room's Z-depth and `uv1_scale.y` from its X-width, the
   opposite pairing from a Z-normal wall. The **bottom face** (normal `-Y`, what a ceiling
   shows) follows the same X/Z axis pairing, just V-mirrored — the physical tiling density
   is unaffected, so a floor and its matching ceiling can share one `uv1_scale` and one
   material. Don't carry over a wall's `(width/2, height/2, 1)` formula for a floor/ceiling
   without re-deriving which physical dimension maps to which slot.
8. **Two `Sprite3D` billboards meant to overlay as one object get no automatic
   registration.** The HUD's body/ember split (`weapon_view.gd`) draws both textures from
   one `_draw()` call at one origin, so they're always aligned. A world-space equivalent —
   e.g. the dropped-wand pickup's `BodySprite` + `EmberSprite` — is two independent
   `Sprite3D` nodes, each billboarding to face the camera on its own. If their transforms
   (position, scale, `pixel_size`) don't match exactly, the layers drift apart as the
   camera moves around them. Duplicating the first sprite node to create the second
   (rather than adding a fresh node and re-entering the transform by hand) is the reliable
   way to guarantee the match.

## Suggested order

1. Pick a palette (DawnBringer 32 unless you have a reason). Commit the `.gpl` to the repo.
2. Install Pixelorama (free), spend an evening. Decide if you like this.
3. Buy Aseprite. Redraw one wall texture in Tiled Mode and one enemy frame by hand — you
   need the manual baseline before AI output is judgeable.
4. Trial Retro Diffusion (50 free web credits) and PixelLab (free trial) on that same wall
   and enemy. Only then decide whether to buy anything.
5. Adopt the Aseprite Wizard addon (**ADR first**) and wire one animated enemy end-to-end.
6. Fix the four import settings above *before* judging how any of it looks.

## Decisions this forced

Both were raised per `CLAUDE.md` and written up:

- [**ADR-0027**](../adr/0027-aseprite-as-art-source-and-importer.md) — Aseprite as the
  art source format, imported via Aseprite Wizard. Adding a third-party Godot addon, and
  making the Aseprite CLI a required dev dependency.
- [**ADR-0028**](../adr/0028-pixel-art-content-standards.md) — palette rule, resolution
  budget, texel density and import settings. This complements
  [ADR-0003](../adr/0003-retro-rendering-via-project-settings.md) rather than amending it:
  an Accepted ADR body is immutable, so extending the retro-look approach means a new
  record.

The per-texture import settings are folded into ADR-0028 rather than left as untracked
configuration, because nothing in the engine enforces them.

## Glossary

Terms used above, in rough order of how much they'll bite you.

| Term | What it means |
|---|---|
| **Palette** | The fixed set of colours an image is allowed to use. Pixel art is defined as much by palette restriction as by resolution. |
| **Indexed colour** | Storing each pixel as an *index into a palette* rather than as an RGB value. Changing the palette recolours the whole sprite instantly. |
| **Palette forcing** | Snapping every pixel of an image to the nearest colour in your chosen palette. How you make AI-generated art match hand-drawn art. |
| **Value ramp** | An ordered run of colours from dark to light within one hue family — e.g. four browns. Ramps are what let you shade; a palette without them can't be shaded convincingly. |
| **Hue shifting** | Nudging the hue as you move along a ramp (shadows toward blue, highlights toward yellow) rather than just darkening. The main thing separating good pixel art from flat pixel art. |
| **Dithering** | Alternating two colours in a checker pattern to fake a third. Gets you gradients out of a tiny palette. |
| **Sprite** | A 2D image drawn into the scene. Here, the flat images used for enemies, projectiles and the weapon. |
| **Sprite sheet** | Many animation frames packed into one image file, so the engine loads one texture instead of forty. |
| **Frame / animation tag** | A frame is one image in an animation. In Aseprite, a *tag* names a frame range ("walk", "attack") — the Wizard turns each tag into a named Godot animation. |
| **Onion skinning** | Ghosting the previous/next frames faintly behind the current one while you draw, so motion stays consistent. |
| **Billboard** | A flat sprite that always turns to face the camera, faking a 3D object. *Y-billboard* rotates only around the vertical axis, so enemies don't tilt when you look up — the Doom/Hexen look. |
| **Texture** | An image mapped onto 3D geometry — your walls, floors and ceilings. |
| **Tiling / seamless** | A texture whose edges match up when repeated, so a long wall shows no visible joins. Aseprite's *Tiled Mode* previews this live while you draw. |
| **Texel** | A pixel of a texture (as opposed to a pixel of the screen). |
| **Texel density** | How many texture pixels cover a metre of in-game surface. Keep it constant or some walls look crisp and others blurry. |
| **Texture filtering** | How the GPU samples a texture when it doesn't line up 1:1 with screen pixels. **Nearest** = hard blocky edges (what you want). **Linear** = smooth blur (what kills pixel art). |
| **Mipmaps** | Pre-shrunk copies of a texture used at distance. Without them, distant detailed walls shimmer and crawl as you move. With them on a 2D HUD sprite, you get unwanted blur. |
| **VRAM** | Video memory — RAM on the GPU. Textures live here while the game runs. |
| **VRAM compression (ETC2 / ASTC / S3TC)** | Formats that shrink textures so more fit in VRAM. They're *lossy* and blur hard edges, which is fatal for pixel art — hence "set Compress Mode to Lossless". |
| **Normal map** | An extra texture encoding surface bumpiness so lighting looks 3D on a flat surface. Irrelevant at this fidelity — hence skipping Laigter. |
| **PBR** | Physically Based Rendering — the modern realistic material model (albedo/roughness/metallic/normal maps). The opposite of what this project is going for; why Material Maker is the wrong tool. |
| **CSG** | Constructive Solid Geometry — Godot's boolean-shape modelling, what the level blockout is built from. |
| **CLI** | Command-line interface. The Aseprite Wizard drives Aseprite's CLI to export sheets without opening the GUI. |
| **MCP** | Model Context Protocol — the standard that lets an AI assistant call external tools. PixelLab ships one, which would let me generate assets directly from a session like this. |

## Sources

Primary data (GitHub API, 2026-08-07): star counts, last-push dates and release tags for
`aseprite/aseprite`, `Orama-Interactive/Pixelorama`, `LibreSprite/LibreSprite`,
`viniciusgerevini/godot-aseprite-wizard`, `RodZill4/material-maker`, `azagaya/laigter`,
`chronicleroflegends/DirectionalSpriteBatchRender`.

- [Aseprite](https://www.aseprite.org/) · [FAQ (platforms)](https://www.aseprite.org/faq/) · [on Steam](https://store.steampowered.com/app/431730/Aseprite/)
- [Pixelorama](https://github.com/Orama-Interactive/Pixelorama)
- [Godot Aseprite Wizard](https://github.com/viniciusgerevini/godot-aseprite-wizard) · [docs](https://thisisvini.com/aseprite-wizard/en/9.x-4/introduction/index.html)
- [Retro Diffusion](https://retrodiffusion.ai/) · [Aseprite extension on itch.io](https://astropulse.itch.io/retrodiffusion) · [system compatibility](https://astropulse.gitbook.io/retro-diffusion/aseprite-extension/retro-diffusion-for-aseprite/system-compatibility)
- [PixelLab](https://www.pixellab.ai/) · [ways to use / MCP](https://www.pixellab.ai/docs/ways-to-use-pixellab)
- [Lospec](https://lospec.com/) · [Palette List](https://lospec.com/palette-list) · [DawnBringer 32](https://lospec.com/palette-list/dawnbringer-32)
- [Material Maker 1.7 release coverage](https://www.cgchannel.com/2026/07/open-source-material-authoring-software-material-maker-1-7-is-out/)
- [DirectionalSpriteBatchRender (Blender, stale)](https://github.com/chronicleroflegends/DirectionalSpriteBatchRender)
- [Doomworld: 3D model to enemy sprite workflow](https://www.doomworld.com/forum/topic/153592-general-workflowshading-tutorial-3d-model-to-enemy-sprite/)

**Not verified from primary sources.** PixelLab's ~$12/mo comes from secondary reporting;
its pricing page is JavaScript-rendered and could not be fetched. The Retro Diffusion
extension phase-out notice appears on its itch.io product page but is not corroborated by
any devlog. Aseprite's $19.99 and Retro Diffusion's $65 / $20 Lite are confirmed on the
vendors' own pages.
