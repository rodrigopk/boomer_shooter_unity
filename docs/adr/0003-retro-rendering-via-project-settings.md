# ADR-0003: Achieve the retro look via project settings, not per-object shaders

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

The game targets a deliberately low-fidelity, software-rendered aesthetic
(chunky pixels, billboard sprites) reminiscent of 1990s shooters. There are two
broad ways to get there: apply retro effects **per object** (custom shaders /
materials on each mesh and sprite) or configure the **whole rendering pipeline**
once through project-level settings.

## Decision

We will produce the retro look primarily through **global project settings**:

- a **low base viewport resolution**,
- `viewport` **stretch mode** (the low-res image is scaled up to the window),
- `Nearest` as the **default texture filter** (no smoothing — preserves hard
  pixels), and
- **billboard `Sprite3D`** for enemies (flat sprites that always face the
  camera, as in Doom/Hexen).

Per-object shaders are reserved for genuinely local effects, not the base look.

## Alternatives considered

- **Per-object retro shaders** — flexible per material, but repetitive,
  error-prone to keep consistent, and easy to forget on new content.
- **Full-screen post-processing pass** — more capable but heavier and more
  complex than the MVP needs; project settings already deliver the core look.

## Consequences

- New content inherits the retro look automatically; consistency is the default.
- The look is tuned in one place, which suits the programmer-art MVP.
- Less per-object art control; any object needing to break from the global look
  requires an explicit exception.
