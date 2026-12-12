# Hamsaye — NPC Data Contracts

**Status:** Design contract with partial runtime implementation  
**Target branch:** `development`  
**Related architecture:** `docs/NPC_SOCIAL_ARCHITECTURE.md`  
**Implementation status:** Most contracts remain specification-only. The GDScript world-event log and per-NPC memory agent implement an initial subset of sections 6–7; automatic perception, knowledge resolution, social state, and persistence remain future work.

This document defines the information exchanged between NPC simulation systems. The goal is to make autonomy, memory, social behaviour, and emergent narrative testable without binding the game to a particular engine, database, or AI provider.

---

## 1. Contract principles

1. **Separate identity from momentary state.** Stable character definition must not be overwritten by a temporary mood or activity.
2. **Separate facts from beliefs.** A verified world event is not the same thing as an NPC's interpretation of it.
3. **Record provenance.** The system must know how an NPC learned something.
4. **No relationship score fields.** Do not add `relationshipLevel`, `affectionScore`, `friendshipPoints`, `romanceProgress`, or equivalent scalar progression fields.
5. **Use event records for history.** Current state is a projection; important past events remain auditable.
6. **AI output is a proposal.** Model-generated effects are untrusted until validated and committed by game systems.
7. **Use stable IDs.** Names and display text can change; entity identifiers must not.
8. **Version persisted contracts.** Saves must be migratable when schemas evolve.

## 2. Shared primitives

Conceptual definitions:

```ts
type EntityId = string;
type EventId = string;
type MemoryId = string;
type GoalId = string;
type WorldTime = number; // Simulation time, not wall-clock time.
type SchemaVersion = number;

type TimeRange = {
  start: WorldTime;
  end?: WorldTime;
};

type Vec3 = {
  x: number;
  y: number;
  z: number;
};

type KnowledgeSource =
  | { kind: "witnessed"; eventId: EventId }
  | { kind: "direct_statement"; eventId: EventId; speakerId: EntityId }
  | { kind: "inferred"; supportingMemoryIds: MemoryId[] }
  | { kind: "public_source"; sourceId: string; eventId?: EventId };

type Confidence = "uncertain" | "plausible" | "strong" | "verified";
```

Use simulation time for schedules and event ordering. Wall-clock timestamps may be stored separately for diagnostics, but must not control in-world chronology.

## 3. Stable NPC profile

The profile describes who the character generally is. It should change only through explicit authored updates or carefully validated long-term development—not because a dialogue model improvised a new trait.

```ts
type NPCProfile = {
  schemaVersion: SchemaVersion;
  id: EntityId;
  displayName: string;
  ageYears: number;
  background: {
    summary: string;
    formativeExperiences: string[];
  };
  personality: {
    traits: Array<{
      trait: string;
      description: string;
      expressionContexts: string[];
    }>;
    conversationStyle: {
      directness: string;
      verbosity: string;
      humour: string;
      conflictStyle: string;
    };
  };
  values: string[];
  interests: string[];
  dislikes: string[];
  boundaries: string[];
  skills: string[];
  knowledgeDomains: string[];
  longTermAspirations: string[];
  defaultRoutineId: string;
};
```

**Rules**
- Do not use personality traits as deterministic dialogue macros.
- A trait describes tendencies, not guaranteed behaviour.
- Character age and safety constraints are authoritative profile data.
- Avoid storing sensitive real-world personal data about the player.

## 4. Runtime state

Runtime state is the latest operational snapshot. It can change frequently and should be reconstructible from the event stream where practical.

```ts
type NPCRuntimeState = {
  schemaVersion: SchemaVersion;
  npcId: EntityId;
  updatedAt: WorldTime;
  location: {
    areaId: string;
    position?: Vec3;
  };
  activity: {
    activityId: string;
    startedAt: WorldTime;
    expectedEndAt?: WorldTime;
    interruptibility: "low" | "medium" | "high";
  };
  emotionalState: Array<{
    emotion: string;
    intensity: "subtle" | "noticeable" | "strong";
    causeEventIds: EventId[];
    beganAt: WorldTime;
  }>;
  needs: Array<{
    need: string;
    urgency: "low" | "medium" | "high";
    context?: string;
  }>;
  activeGoals: GoalId[];
  currentIntentions: string[];
  availability: "available" | "busy" | "avoiding_interaction" | "unavailable";
};
```

Do not expose internal state as player-facing meters. UI may communicate availability naturally through animation, body language, timing, or dialogue.

## 5. Goals, plans, and schedules

A goal is a reason for action, not a quest assigned to the player.

```ts
type NPCGoal = {
  schemaVersion: SchemaVersion;
  id: GoalId;
  ownerNpcId: EntityId;
  description: string;
  category: "routine" | "social" | "personal" | "academic" | "club" | "event";
  createdAt: WorldTime;
  desiredBy?: WorldTime;
  status: "active" | "paused" | "completed" | "abandoned";
  priority: "low" | "normal" | "high";
  motivation: string;
  constraints: string[];
  relatedEntityIds: EntityId[];
};

type ScheduleBlock = {
  id: string;
  activityId: string;
  preferredWindow: TimeRange;
  locationId: string;
  flexibility: "fixed" | "flexible" | "opportunistic";
  priority: "low" | "normal" | "high";
};
```

The planner may revise a schedule when a meaningful interruption occurs. A schedule is a preference and plan, not proof that an event happened.

## 6. World events: verified occurrences

The world event log stores what the simulation confirms happened.

```ts
type WorldEvent = {
  schemaVersion: SchemaVersion;
  id: EventId;
  type: string;
  occurredAt: WorldTime;
  locationId?: string;
  participantIds: EntityId[];
  witnesses: EntityId[];
  payload: Record<string, unknown>;
  source: "simulation" | "player_action" | "authored_event" | "validated_ai_proposal";
};
```

Examples of event types:
- `conversation.completed`
- `promise.made`
- `promise.kept`
- `promise.broken`
- `npc.activity.started`
- `npc.activity.interrupted`
- `social.conflict.occurred`
- `social.invitation.accepted`
- `social.invitation.declined`
- `rumour.shared`
- `class.attended`
- `club.activity.completed`

Event type names should be registered in a central catalogue before implementation. Unknown event types must be rejected or quarantined, not silently applied.

## 7. Memory records: what a character remembers

A memory belongs to one NPC. The same world event can create different memories for different witnesses.

```ts
type NPCMemory = {
  schemaVersion: SchemaVersion;
  id: MemoryId;
  ownerNpcId: EntityId;
  category: "episodic" | "semantic" | "social" | "personal";
  createdAt: WorldTime;
  sourceEventIds: EventId[];
  peopleInvolved: EntityId[];
  summary: string;
  details?: string;
  knowledgeSource: KnowledgeSource;
  confidence: Confidence;
  personalInterpretation?: string;
  emotionalAssociations: string[];
  relevanceTags: string[];
  lastRecalledAt?: WorldTime;
  supersedesMemoryId?: MemoryId;
};
```

### Memory rules

- A memory is not automatically objective truth.
- A direct quote should retain the original speaker and wording when the exact wording matters.
- Hearsay must remain marked as hearsay.
- Inference must retain supporting evidence and uncertainty.
- Contradictory memories are allowed; do not silently overwrite them.
- A later correction may supersede an earlier belief while preserving the history of the correction.
- Memory decay may reduce retrieval priority, but must not erase a major event merely because time passed.
- NPCs should retrieve a small, relevant subset of memories for each decision.

## 8. Social context without relationship meters

Social context is a collection of evidence and interpretations, not a score.

```ts
type SocialContext = {
  schemaVersion: SchemaVersion;
  ownerNpcId: EntityId;
  otherEntityId: EntityId;
  sharedEventIds: EventId[];
  relevantMemoryIds: MemoryId[];
  currentInterpretations: Array<{
    belief: string;
    confidence: Confidence;
    supportingMemoryIds: MemoryId[];
    formedAt: WorldTime;
  }>;
  unresolvedTopics: string[];
  boundariesLearned: string[];
  commitments: Array<{
    eventId: EventId;
    description: string;
    status: "open" | "fulfilled" | "broken" | "unclear";
  }>;
  lastMeaningfulInteractionAt?: WorldTime;
};
```

Important:
- This record is directional: NPC A's view of NPC B can differ from NPC B's view of NPC A.
- Mixed feelings and contradictions are valid.
- Do not derive a hidden aggregate score from these fields.
- The system may query evidence relevant to a decision, but it must not calculate a universal relationship rank.
- Social context can change because of NPC-to-NPC events even when the player is absent.

## 9. Conversation contracts

The player utterance must be preserved exactly as submitted. Any normalized representation used for language processing must be stored separately and must never replace the original.

```ts
type ConversationTurn = {
  id: string;
  conversationId: string;
  occurredAt: WorldTime;
  speakerId: EntityId;
  targetNpcId: EntityId;
  originalText: string;
  language?: string;
  delivery?: "text" | "voice_transcription";
};

type DialogueContext = {
  conversationId: string;
  npcId: EntityId;
  playerTurn: ConversationTurn;
  currentWorldTime: WorldTime;
  locationId: string;
  npcProfile: NPCProfile;
  npcState: NPCRuntimeState;
  relevantMemories: NPCMemory[];
  relevantSocialContext: SocialContext[];
  knownWorldFacts: WorldEvent[];
};
```

The context builder must apply relevance and knowledge filters before any context is sent to a model. Do not send every memory or the entire save file.

## 10. AI response and proposed effects

The reasoning provider returns a candidate response. It does not commit game state.

```ts
type DialogueProposal = {
  schemaVersion: SchemaVersion;
  npcId: EntityId;
  conversationId: string;
  responseText: string;
  proposedMemories: Array<{
    category: NPCMemory["category"];
    summary: string;
    sourceEventIds: EventId[];
    confidence: Confidence;
  }>;
  proposedEvents: Array<{
    type: string;
    participantIds: EntityId[];
    payload: Record<string, unknown>;
  }>;
  proposedIntentions: string[];
  refusalOrUncertainty?: {
    kind: "refusal" | "uncertain" | "misunderstanding" | "no_response";
    reason: string;
  };
};
```

### Validation requirements

Before any proposal is committed:
1. Validate schema and size limits.
2. Confirm all referenced entities and events exist.
3. Confirm the NPC could know the referenced facts.
4. Reject events that claim unobserved actions occurred.
5. Reject unauthorized inventory, money, teleportation, quest, or world-state changes.
6. Apply age-rating and content constraints.
7. Deduplicate repeated memories and events.
8. Persist the accepted response and resulting events atomically where possible.

A model may propose “the NPC felt hurt by the remark” as an interpretation. It cannot independently declare “the player broke a promise” unless a corresponding promise and relevant verified event exist.

## 11. Persistence boundaries

Recommended logical storage groups:

- `npc_profiles`: stable character definitions.
- `npc_runtime_states`: current operational snapshots.
- `npc_goals`: active and historical goals.
- `world_events`: authoritative event log.
- `npc_memories`: character-specific memories.
- `npc_social_context`: directional social evidence and interpretations.
- `conversation_turns`: original player utterances and NPC responses.
- `save_metadata`: schema versions, simulation clock, and migration state.

These are conceptual groups, not a decision to use a specific SQL database or file format. The first prototype may use local serialized files behind repository interfaces.

## 12. Example: one event, different memories

A student tells NPC A, “I might join the photography club.” NPC A hears this directly. Later, NPC A tells NPC B, “I think they are considering photography club.”

Expected result:
- The original statement is stored as a conversation turn.
- NPC A may store a semantic memory with source `direct_statement`.
- NPC B may store a separate memory with source `direct_statement` from NPC A, not from the player.
- NPC B's confidence should reflect that the information is second-hand.
- Neither NPC may claim the player has definitely joined the club.
- If the player later joins, a verified world event can update what each NPC knows only through an appropriate knowledge-distribution mechanism.

## 13. Example: missed event

NPC A and NPC B agree to meet after school. The meeting is recorded as a commitment. NPC A arrives; NPC B does not.

Expected result:
- The simulation records the actual attendance and missed meeting.
- NPC A forms a memory of waiting and may interpret the absence.
- NPC B may have a separate reason and memory, if one exists in the simulation.
- NPC A's interpretation is not automatically the objective truth.
- The player may discover the disagreement later through dialogue or observation.
- No relationship score changes because no relationship score exists.

## 14. First prototype fixture

Use three fictional NPCs with deliberately different profiles:
- **NPC A:** outgoing, spontaneous, interested in music; tends to initiate plans.
- **NPC B:** reserved, observant, interested in photography; needs time before sharing personal thoughts.
- **NPC C:** organised, competitive, committed to a club activity; dislikes last-minute changes.

Give them at least one pre-existing connection and one independent goal each. These are test fixtures, not final story characters.

The fixture should generate and validate:
1. A routine activity for each NPC.
2. One NPC-to-NPC conversation.
3. A verified shared event.
4. Different memories of the same event.
5. A schedule interruption.
6. A later decision based on a relevant memory.
7. A free-form player conversation.
8. A valid and an invalid AI effect proposal.

## 15. Contract acceptance checklist

- [ ] Stable profile and runtime state are separate.
- [ ] Every persisted record has a schema version.
- [ ] Events distinguish verified occurrences from beliefs and proposals.
- [ ] Memories have owner, provenance, confidence, and source event references.
- [ ] Social context is directional and contains no aggregate relationship score.
- [ ] Original player text is preserved unchanged.
- [ ] Model proposals cannot mutate authoritative state directly.
- [ ] NPC knowledge is filtered by provenance.
- [ ] Save migration and invalid-record handling are defined before production persistence.
- [ ] Three-NPC fixture can be simulated without requiring an AI model.

---

**Decision:** Implement future NPC systems against these contracts. If a contract must change, update this document and its tests together; do not introduce hidden relationship meters or model-owned game-state mutation as shortcuts.
