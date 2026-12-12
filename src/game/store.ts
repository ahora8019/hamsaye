import { useSyncExternalStore } from 'react';
import type { GameState, LocationId, GameFlags } from './types';
import { dialogues } from './dialogue';

const defaultFlags: GameFlags = {
  metMio: false,
  sharedUmbrella: false,
  lunchTogether: false,
  rooftopTalk: false,
  noteReceived: false,
  confessed: false,
};

const initial: GameState = {
  screen: 'title',
  playerName: '',
  location: 'gate',
  time: 'morning',
  day: 1,
  aff: 0,
  flags: { ...defaultFlags },
  dialogueId: null,
  dialogueIndex: 0,
  endingId: null,
  log: [],
};

let state: GameState = load() ?? { ...initial, flags: { ...defaultFlags } };
const listeners = new Set<() => void>();

function load(): GameState | null {
  try {
    const raw = localStorage.getItem('hamsaye-save');
    if (!raw) return null;
    return JSON.parse(raw) as GameState;
  } catch {
    return null;
  }
}

function save() {
  try {
    localStorage.setItem('hamsaye-save', JSON.stringify(state));
  } catch {
    /* ignore */
  }
}

function emit() {
  save();
  listeners.forEach((l) => l());
}

function set(partial: Partial<GameState>) {
  state = { ...state, ...partial };
  emit();
}

function clampAff(n: number) {
  return Math.max(0, Math.min(10, n));
}

export const game = {
  get: () => state,
  subscribe: (fn: () => void) => {
    listeners.add(fn);
    return () => listeners.delete(fn);
  },

  newGame(name: string) {
    state = {
      ...initial,
      screen: 'play',
      playerName: name || 'یوتو',
      flags: { ...defaultFlags },
      log: [],
    };
    emit();
  },

  continue() {
    if (state.screen === 'title' && state.playerName) {
      set({ screen: 'play' });
    }
  },

  goTitle() {
    set({ screen: 'title', dialogueId: null, endingId: null });
  },

  setNameScreen() {
    set({ screen: 'name' });
  },

  moveTo(loc: LocationId) {
    set({ location: loc, dialogueId: null, dialogueIndex: 0 });
  },

  startDialogue(id: string) {
    if (!dialogues[id]) return;
    set({ dialogueId: id, dialogueIndex: 0 });
  },

  advanceDialogue() {
    const id = state.dialogueId;
    if (!id) return;
    const node = dialogues[id];
    if (!node) return;

    const nextIndex = state.dialogueIndex + 1;
    if (nextIndex < node.lines.length) {
      set({ dialogueIndex: nextIndex });
      return;
    }

    if (node.choices && node.choices.length > 0) {
      return;
    }

    if (node.aff) {
      state = { ...state, aff: clampAff(state.aff + node.aff) };
    }
    if (node.setFlag) {
      state = {
        ...state,
        flags: { ...state.flags, [node.setFlag]: true },
      };
    }

    if (node.end && node.endingId) {
      set({
        screen: 'ending',
        endingId: node.endingId,
        dialogueId: null,
        dialogueIndex: 0,
      });
      return;
    }

    if (node.next) {
      set({ dialogueId: node.next, dialogueIndex: 0 });
      return;
    }

    set({ dialogueId: null, dialogueIndex: 0 });
  },

  choose(choiceIndex: number) {
    const id = state.dialogueId;
    if (!id) return;
    const node = dialogues[id];
    if (!node?.choices) return;
    const choice = node.choices[choiceIndex];
    if (!choice) return;

    let nextAff = state.aff;
    if (choice.aff) nextAff = clampAff(nextAff + choice.aff);
    if (node.aff) nextAff = clampAff(nextAff + node.aff);

    const nextFlags = { ...state.flags };
    if (choice.setFlag) nextFlags[choice.setFlag] = true;
    if (node.setFlag) nextFlags[node.setFlag] = true;

    const nextNode = dialogues[choice.next];
    if (nextNode?.end && nextNode.endingId) {
      if (nextNode.aff) nextAff = clampAff(nextAff + nextNode.aff);
      set({
        aff: nextAff,
        flags: nextFlags,
        screen: 'ending',
        endingId: nextNode.endingId,
        dialogueId: null,
        dialogueIndex: 0,
      });
      return;
    }

    set({
      aff: nextAff,
      flags: nextFlags,
      dialogueId: choice.next,
      dialogueIndex: 0,
    });
  },

  closeDialogue() {
    set({ dialogueId: null, dialogueIndex: 0 });
  },
};

export function useGame<T>(selector: (s: GameState) => T): T {
  return useSyncExternalStore(
    game.subscribe,
    () => selector(game.get()),
    () => selector(game.get()),
  );
}
