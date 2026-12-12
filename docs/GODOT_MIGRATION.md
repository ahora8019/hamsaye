# Hamsaye — Godot 4 Migration Plan

**Status:** Migration started  
**Target branch:** `development`  
**Engine target:** Godot 4  
**Initial renderer:** GL Compatibility  
**Primary scripting language:** GDScript

## Migration policy

Godot 4 is now the active engine target. The previous React/Three.js prototype is legacy reference material, not the active game runtime.

Do not delete the old prototype until the Godot project has a verified playable foundation and any genuinely reusable gameplay behavior has been identified. Do not port UI or web-specific architecture just to preserve it.

The stable `main` branch must not be changed as part of this migration. All work stays on `development`.

## Phase 1 — Engine foundation

- [x] Add a root `project.godot`.
- [x] Add a main 3D scene and a basic school blockout.
- [x] Add a CharacterBody3D player scene.
- [x] Add camera-relative keyboard movement and a third-person camera rig.
- [x] Add a headless scene smoke test.
- [x] Add a Godot CI validation workflow.
- [x] Confirm the workflow passes on GitHub Actions.
- [ ] Run the project in the Godot editor and verify the scene visually.

The checked boxes describe files authored in the repository, not successful runtime verification. The final two checks require an actual Godot run.

## Phase 2 — Playable foundation

- Improve collision layout and world boundaries.
- Add touch controls and camera gestures for mobile.
- Add input remapping and accessibility settings.
- Add player animation state integration.
- Build a small school courtyard blockout with clear scale references.
- Verify frame time and memory use on low-end Android hardware.

## Phase 3 — Simulation integration

- [x] Implement the first deterministic clock, schedule agent, and world coordinator as engine-independent GDScript.
- [x] Add headless tests for clock behaviour, schedule resolution, stable event ordering, and multi-minute schedule transitions.
- [x] Add an in-memory authoritative world-event log with validation, duplicate rejection, sequence numbers, and defensive reads.
- [x] Add explicit per-NPC memory projection with witnessed/told/inferred/public provenance and individual confidence.
- [ ] Implement automatic perception and observation filtering (distance, visibility, hearing, and access to public information).
- [ ] Implement deterministic replay and save/restore equivalence.
- Implement the remaining deterministic Simulation Core as engine-independent logic where practical.
- Add a Godot adapter that translates world state into scene movement and animation.
- Keep world time, event ordering, memory provenance, and save data authoritative in the simulation layer.
- Test deterministic replay and save/restore independently from rendering.
- Do not add paid AI dependencies to basic NPC schedules or world simulation.

## Phase 4 — NPCs and social world

- Add NPC scene composition and navigation.
- Connect flexible schedules to navigation and activity animation.
- Add NPC-to-NPC interaction opportunities and event validation.
- Project observed events into individual NPC memories.
- Add free-form dialogue only after deterministic NPC state and knowledge rules are reliable.

## Phase 5 — Content and production quality

- Create original character models, materials, and animation sets.
- Build the school and surrounding town.
- Add lighting, atmosphere, audio, and cinematic events.
- Profile and optimize on target devices before producing release builds.

## Acceptance gates

A phase is not complete merely because source files exist.

1. **Project gate:** Godot opens the project and imports resources without errors.
2. **Scene gate:** Main scene runs; player moves, collides, jumps, and camera behaves as expected.
3. **Mobile gate:** Touch input and camera gestures work on a real Android device.
4. **Simulation gate:** Automated tests prove deterministic outcomes and save/restore equivalence.
5. **Quality gate:** Visual quality, animation, performance, and device compatibility are checked before release builds.

No APK or iOS export should be described as ready before the relevant gates pass.
