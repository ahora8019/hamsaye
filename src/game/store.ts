import { useSyncExternalStore } from 'react';
import type { GameState } from './types';

const SAVE_KEY = 'hamsaye-save';

const initialState: GameState = {
  screen: 'title',
  playerName: '',
};

function readSave(): GameState {
  if (typeof window === 'undefined') return initialState;

  try {
    const raw = window.localStorage.getItem(SAVE_KEY);
    if (!raw) return initialState;

    const parsed: unknown = JSON.parse(raw);
    if (
      typeof parsed === 'object' &&
      parsed !== null &&
      'playerName' in parsed &&
      typeof parsed.playerName === 'string'
    ) {
      return { screen: 'title', playerName: parsed.playerName };
    }
  } catch {
    // A corrupt or unavailable save should never prevent the game from starting.
  }

  return initialState;
}

let state: GameState = readSave();
const listeners = new Set<() => void>();

function publish(next: GameState) {
  state = next;
  try {
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(SAVE_KEY, JSON.stringify({ playerName: state.playerName }));
    }
  } catch {
    // Storage can be unavailable in private browsing or restricted web views.
  }
  listeners.forEach((listener) => listener());
}

export const game = {
  get: () => state,

  subscribe(listener: () => void) {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },

  newGame(name: string) {
    publish({ screen: 'play', playerName: name.trim().slice(0, 16) || 'بازیکن' });
  },

  continue() {
    if (state.playerName) publish({ ...state, screen: 'play' });
  },

  goTitle() {
    publish({ ...state, screen: 'title' });
  },

  setNameScreen() {
    publish({ ...state, screen: 'name' });
  },
};

export function useGame<T>(selector: (value: GameState) => T): T {
  return useSyncExternalStore(
    game.subscribe,
    () => selector(game.get()),
    () => selector(game.get()),
  );
}
