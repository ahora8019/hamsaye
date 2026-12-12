export type GameScreen = 'title' | 'name' | 'play';

export interface GameState {
  screen: GameScreen;
  playerName: string;
}
