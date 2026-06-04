# ADR-0005: Build on Godot 4.x with statically-typed GDScript

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

The project needs an engine and a primary scripting language. The team is one
experienced software engineer who is new to game development, building a 3D
retro shooter for a macOS MVP. Engine candidates include Godot, Unity, and
Unreal; within Godot the script language can be **GDScript** (with optional
static typing) or **C#**.

## Decision

We will use **Godot 4.x** as the engine and **statically-typed GDScript** as the
primary language. Static typing is applied everywhere: typed variables
(`var hp: int = 100`), typed function signatures and returns, and `class_name`
for reusable types.

## Alternatives considered

- **Unity / Unreal** — powerful and popular, but heavier, with licensing and
  larger learning curves; Godot is open-source, lightweight, and well-suited to
  a small retro 3D project.
- **C# in Godot** — familiar to many engineers, but GDScript is more tightly
  integrated with the editor and the dominant choice in Godot docs/community,
  easing the gamedev learning curve.
- **Untyped GDScript** — faster to scribble, but loses editor autocompletion,
  early error detection, and readability that matter for maintainability.

## Consequences

- Tight editor integration and abundant Godot/GDScript learning material.
- Static typing gives better tooling, earlier error detection, and
  self-documenting code, at the cost of slightly more verbose declarations.
- Some performance-critical or library-interop scenarios that C# would ease are
  out of easy reach; acceptable for this MVP's scope.
