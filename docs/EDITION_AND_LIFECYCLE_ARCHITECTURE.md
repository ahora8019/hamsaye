# Hamsaye — Editions and Character Lifecycle Architecture

**Status:** Product direction approved; implementation not started  
**Target branch:** `development`  
**Engine:** Godot 4  
**Decision date:** 2026-12-12

## 1. Product direction

Hamsaye is planned as two editions built on one shared game core:

- **Public Edition:** the release-oriented edition, with the official story, world, characters, social simulation, romance, and age-appropriate presentation.
- **Private Edition:** a personal edition for the Product Owner, with developer tools, experimental story controls, and separately packaged mature-content features restricted to adult characters.

These are product/build configurations, not two independently developed games. Shared gameplay systems, world data contracts, NPC simulation, save compatibility rules, and ordinary content should remain common wherever practical.

This is an approved direction, not a claim that either edition or its mature-content systems already exist.

## 2. Shared core and edition-specific layers

The architecture should separate:

1. **Shared Game Core**
   - World clock and deterministic simulation.
   - Character identity, chronology, schedules, memories, relationships, and life events.
   - World locations, navigation, persistence, and save migration.
   - Common story and gameplay systems.

2. **Public Content Profile**
   - Official public story and content manifest.
   - Public presentation and rating constraints.
   - No private-only mature assets or scenes included in the public package.

3. **Private Content Profile**
   - Owner-only developer and narrative tools.
   - Experimental/private story content.
   - Mature content may only be available to characters whose canonical age state confirms adulthood.
   - Private assets and scenes must be excluded from public exports, not merely hidden behind a UI toggle.

The edition profile must be selected by the build/package configuration. Runtime UI flags alone are not a security or packaging boundary.

## 3. Character lifecycle

The simulation should support long-running character lives rather than ending at the school romance milestone.

A character may progress through life stages such as:

- Adolescence: school, friendships, family life, first relationships, and non-explicit romance.
- Young adulthood: graduation, further education or work, independence, and adult relationships.
- Adulthood: work and personal life, long-term partnership, marriage if chosen, shared living, and family or other life paths.

The exact age ranges, calendar duration, time-skip rules, and life-stage content remain design decisions. Do not hard-code adulthood based only on a relationship label or marriage state.

## 4. Age and content eligibility invariants

- A character's canonical age/chronology is authoritative and persisted with the save.
- Marriage, engagement, relationship status, player choice, or a scene flag must never substitute for verified adult age.
- Mature-content eligibility requires the character's canonical age to meet the project's adult threshold and the active edition profile to permit that content.
- If age data is missing, invalid, contradictory, or cannot be verified after save migration, mature content remains unavailable.
- No explicit sexual content is authored for characters while they are minors.
- Public Edition must not ship private mature-content assets, scripts, prompts, or scene resources.
- These checks must be enforced by authoritative game systems, not only by presentation/UI.

## 5. Relationships and long-term continuity

Relationships remain emergent rather than a universal score or a forced quest reward. Long-term outcomes may include friendship, romance, separation, reconciliation, partnership, marriage, or remaining independent.

Marriage is one possible life event, not an automatic ending and not a shortcut to content eligibility. The world should continue simulating each character's routines, goals, memories, responsibilities, and relationships after major milestones.

The save model should preserve:
- Stable character IDs and chronology.
- Relationship history and meaningful events.
- Individual memories and knowledge provenance.
- Household/partner links where applicable.
- Life-stage transitions and event history.

## 6. Build and save compatibility strategy

- Maintain one canonical source tree and shared core.
- Use explicit edition manifests/profiles to decide which content is included in each build.
- Keep private-only assets in a clearly isolated content directory or package that the public export pipeline excludes.
- Add automated packaging checks before public release to fail if private-only files are included.
- Keep save data edition-aware and versioned. Public saves must not silently activate private content when opened by another build.
- Any future save conversion must be explicit, validated, and non-destructive.

## 7. Implementation order

1. Finalize the game's calendar and character-age model.
2. Add deterministic life-stage transitions and tests.
3. Add long-term relationship and household event contracts.
4. Define public/private content manifests and export exclusions.
5. Add save compatibility and packaging tests.
6. Only later, implement edition-specific content and presentation.

No separate private branch or duplicate game core is required at this stage. No mature-content implementation is authorized by this design document alone.
