# Hamsaye — NPC Social & Emergent Narrative Architecture

**Status:** Proposed architecture  
**Target branch:** `development`  
**Scope:** NPC autonomy, social simulation, memory, free-form dialogue, and emergent relationships  
**Implementation status:** Design only; this document does not claim these systems are implemented.

---

## 1. Design intent

Hamsaye's NPCs are autonomous inhabitants of the game world, not dialogue terminals or quest dispensers. They have their own routines, needs, goals, opinions, memories, relationships, and boundaries.

The player enters an already-running social world. NPCs continue living when the player is absent, events can happen without the player's involvement, and the player may learn about those events only indirectly—or never.

**Core principle:** Relationships and stories are outcomes of lived interactions, not progress bars or scripted rewards.

## 2. Non-negotiable experience rules

1. **No visible relationship scores.** Do not show Love, Trust, Friendship, Affection, or similar numeric meters, ranks, percentages, hearts, or relationship grades.
2. **No relationship leveling.** There are no thresholds such as “reach 70 affection to unlock romance,” and no mandatory sequence of dialogue choices to earn a character.
3. **No guaranteed romance.** An NPC may become close to the player, remain a friend, lose interest, reject them, misunderstand them, or never develop romantic feelings.
4. **No forced agreement.** NPCs can disagree, refuse, change the subject, misunderstand, be distracted, or choose not to talk.
5. **No player puppeteering.** When free-form dialogue is used, the player's submitted text is the player's actual utterance. The system must not silently rewrite it into a different opinion or intention.
6. **No protagonist-centred world simulation.** NPCs have relationships and events that do not depend on the player witnessing or triggering them.
7. **No omniscient NPCs.** A character can only react to information they witnessed, were told, inferred plausibly, or learned through an explicitly modelled source.
8. **No copied canon characters or storylines.** All final characters and narrative arcs must be original to Hamsaye.

## 3. NPC cognitive model

Each NPC is represented by a persistent character profile and a changing runtime state.

### 3.1 Stable character profile

- Identity and background
- Temperament and personality traits
- Values, beliefs, preferences, interests, and dislikes
- Personal boundaries and conversation style
- Skills, knowledge, and knowledge limitations
- Long-term aspirations and personal concerns
- Important people and existing social connections

Stable traits should influence behaviour without making it mechanically predictable. A shy character can still initiate a conversation when something matters to them.

### 3.2 Dynamic internal state

- Current emotional condition and its causes
- Current activity, location, and availability
- Short-term needs and priorities
- Active intentions and plans
- Recent experiences and unresolved concerns
- Current interpretation of relevant people and events

Emotions are contextual and change over time. They are not a disguised relationship score.

### 3.3 Goals and intentions

NPCs can maintain multiple goals at once, such as attending class, meeting a friend, practising a club activity, avoiding an uncomfortable situation, or resolving a personal problem.

Goals have context, priority, prerequisites, and possible conflicts. NPCs should sometimes choose personal goals over interacting with the player.

## 4. Autonomous daily life and world simulation

NPCs use schedules as flexible routines, not rigid scripts.

- A schedule provides likely activities and time windows.
- Needs, current emotions, social opportunities, interruptions, and world events can alter the plan.
- NPCs can initiate, continue, postpone, or abandon activities.
- NPCs can meet and interact with each other without the player.
- Social events can create consequences that persist after the event ends.
- The simulation must support off-screen progression without requiring every NPC to run expensive full reasoning every frame.

Use a layered simulation:
1. **High-frequency game simulation:** movement, navigation, proximity, animation, and immediate interaction.
2. **Low-frequency social simulation:** schedules, intentions, social opportunities, and relationship-relevant events.
3. **Event-driven reasoning:** deeper decisions only when meaningful triggers occur, such as a conflict, an important conversation, a broken promise, or a major world event.

## 5. Memory architecture

Memory records experiences, not just a summary label about the player.

Recommended memory categories:

- **Episodic memory:** specific events, conversations, promises, disagreements, and shared experiences.
- **Semantic memory:** facts the NPC has learned, such as a person's stated interests.
- **Social memory:** the NPC's own history with people, including uncertainty and changing interpretations.
- **Personal memory:** experiences relevant to the NPC's own goals, concerns, and identity.

Each memory should include provenance and context where possible:
- What happened or was said
- When and where it happened
- Who was present
- Whether the NPC witnessed it directly or heard it from someone
- Confidence / uncertainty
- Emotional significance to that NPC
- Whether the memory is still relevant

Memory retrieval must be selective. A character should not recite their entire history in every conversation. Memories may be incomplete, misremembered, or corrected by later evidence. The system must distinguish an NPC's belief from an objectively verified game-world fact.

## 6. Relationships without meters

Relationships are represented as evolving social context, not a single scalar value.

The internal model may retain evidence such as:
- Shared experiences
- Repeated patterns of behaviour
- Reliability and broken or kept promises
- Mutual understanding and misunderstandings
- Personal boundaries and moments of respect
- Conflicts, apologies, and unresolved tension
- Each character's own interpretation of the other

Do not collapse these into one universal “relationship score.” Two people can trust each other in one situation while disagreeing strongly in another. Feelings may be mixed, uncertain, asymmetric, or contradictory.

Most importantly:
- The player never sees a numeric relationship readout.
- NPC dialogue must not expose internal variables as game statistics.
- Internal evidence informs character reasoning; it does not automatically dictate a fixed outcome.
- The same action can affect different NPCs differently because they have different histories, values, and interpretations.
- A relationship can change through ordinary time and shared events, not only direct player interaction.

## 7. Free-form conversation

The player can write what they actually want to say instead of choosing from a mandatory list of authored responses.

Conversation flow:

`Player text → Speaker/target validation → Context assembly → NPC reasoning → Character response → Event and memory proposals → Validation → Persisted world changes`

The context builder may provide:
- NPC profile and current state
- Relevant memories and their provenance
- Current location, time, activity, and nearby events
- The NPC's knowledge boundaries
- Relevant social history
- The player's exact submitted message

The NPC response should reflect the character's own voice and point of view. The NPC must not be forced to agree, reward, or flatter the player.

Optional suggested prompts, if ever added for accessibility, must remain optional and must never replace free text.

## 8. Narrative emergence

Stories emerge from the interaction of:
- NPC goals and decisions
- Relationships between NPCs
- Player behaviour
- Shared and private events
- Environmental circumstances
- Coincidence and conflicting plans

The narrative system should not require every meaningful event to be a quest or a main-story milestone. Small events can become important because of the people involved and what they remember.

Examples:
- Two NPCs have a disagreement while the player is elsewhere.
- A character changes their usual routine after a difficult day.
- A rumour spreads, but different NPCs hear different versions.
- A missed meeting creates disappointment or a misunderstanding.
- A character independently decides to invite someone to an event.
- The player notices a change in behaviour but is not immediately told why.

Authored story events may exist, but they must coexist with simulation and must not erase or contradict established character history without an explicit narrative reason.

## 9. Authority, validation, and AI boundaries

An AI model may propose dialogue, interpretations, intentions, and candidate social events. It must not directly mutate authoritative game state.

Use a controlled pipeline:
1. Game systems provide verified world facts and permissions.
2. The reasoning layer receives only relevant, permitted context.
3. The model returns a response plus structured candidate effects.
4. A deterministic validator checks schema, allowed event types, factual constraints, character knowledge, and safety rules.
5. Authoritative game systems apply accepted effects.
6. Memory and event logs record what actually happened.

The model must not invent that the player said something they did not say, claim an event occurred when it did not, grant items, teleport characters, or change persistent state outside approved actions.

Dialogue and narrative generation must respect the game's age rating and character ages. For school-aged characters, romance may include emotional intimacy and non-explicit affection, but sexual content involving minors is prohibited.

## 10. Runtime and platform strategy

The architecture must not require a paid cloud model or a permanent internet connection for basic gameplay.

Keep the reasoning provider replaceable:
- Cloud inference can provide richer dialogue when available and explicitly enabled.
- Local inference may be used where device capability allows.
- A deterministic fallback should preserve basic schedules, reactions, and interaction when inference is unavailable.
- Cache stable context and retrieve only relevant memories to reduce latency and token cost.
- Run deeper reasoning on meaningful events, not every frame.
- Keep gameplay simulation, memory storage, and model integration behind separate interfaces.

Target platforms remain Android and PC, with iOS as a possible target. Performance tiers must allow lower-end devices to simulate fewer off-screen details without making NPCs feel frozen or player-centred.

## 11. Suggested system boundaries

Keep these as separate modules with explicit interfaces:

- **NPC Profile Store:** stable character definitions.
- **NPC Runtime State:** current activity, needs, emotions, and intentions.
- **Schedule & Activity Planner:** routine planning and interruption handling.
- **World Event Bus:** verified events and subscriptions.
- **Memory Service:** recording, indexing, retrieval, and forgetting/decay policies.
- **Social Context Engine:** evidence-based interpersonal context without visible scores.
- **Dialogue Orchestrator:** free-form conversation context and turn lifecycle.
- **Character Reasoning Provider:** replaceable local/cloud model interface.
- **Action Validator:** validates proposed state changes.
- **Narrative Emergence Coordinator:** detects and coordinates meaningful event chains.
- **Save/Load Layer:** persistence and versioned data migration.

These are logical boundaries; they do not prescribe a premature implementation language or force one process per module.

## 12. First validation scenario

Before expanding the system to the whole school, validate it with three NPCs who have distinct personalities, goals, schedules, and pre-existing connections.

Run a simulated school day in which:
1. NPCs follow their own routines.
2. At least two NPCs interact without the player.
3. An event changes one NPC's plans.
4. The player can enter a free-form conversation.
5. The NPC responds according to its own knowledge, mood, and history—not by agreeing automatically.
6. A later conversation can naturally reference a relevant past event.
7. The player can miss an event and discover its consequences later.
8. No relationship meter or hidden threshold is needed to explain the resulting behaviour.

### Acceptance criteria

- NPCs continue meaningful activity when the player is absent.
- NPC-to-NPC interactions can create persistent memories and consequences.
- Characters do not know facts they could not have learned.
- Free-form player text is preserved as the player's utterance.
- NPCs can disagree, refuse, misunderstand, or disengage consistently with their character.
- Relationship behaviour is explainable through memories and context, not a visible or universal score.
- Model failure or lack of connectivity does not stop core movement, schedules, or basic NPC behaviour.
- No feature is described as implemented until it has been built and tested.

---

## 13. Implementation order

1. Define data contracts for NPC profiles, runtime state, world events, and memories.
2. Build deterministic schedule and activity simulation.
3. Build NPC-to-NPC interactions and event recording.
4. Build memory storage and retrieval with provenance.
5. Build implicit social-context representation without relationship meters.
6. Add free-form dialogue behind a provider interface.
7. Add structured action proposals and deterministic validation.
8. Add emergent narrative coordination.
9. Test the three-NPC school-day scenario and profile performance on target devices.

**Architecture decision:** Hamsaye prioritizes autonomous characters and emergent social life over conventional relationship progression systems. The world must feel as though it exists independently of the player.
