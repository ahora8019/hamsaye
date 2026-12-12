export type LocationId =
  | 'gate'
  | 'hallway'
  | 'classroom'
  | 'rooftop'
  | 'street'
  | 'home';

export type TimeOfDay = 'morning' | 'noon' | 'afternoon' | 'evening';

export interface Hotspot {
  id: string;
  label: string;
  x: number;
  y: number;
  type: 'move' | 'talk' | 'look' | 'exit';
  target?: LocationId;
  dialogueId?: string;
  requireFlag?: string;
  hideIfFlag?: string;
}

export interface Location {
  id: LocationId;
  name: string;
  description: string;
  sky: string;
  ground: string;
  accent: string;
  hotspots: Hotspot[];
}

export interface DialogueLine {
  speaker: 'mio' | 'player' | 'narrator';
  text: string;
  expression?: 'neutral' | 'smile' | 'tease' | 'shy' | 'serious';
}

export interface Choice {
  text: string;
  next: string;
  aff?: number;
  setFlag?: string;
}

export interface DialogueNode {
  id: string;
  lines: DialogueLine[];
  choices?: Choice[];
  next?: string;
  setFlag?: string;
  aff?: number;
  end?: boolean;
  endingId?: string;
}

export interface GameFlags {
  metMio: boolean;
  sharedUmbrella: boolean;
  lunchTogether: boolean;
  rooftopTalk: boolean;
  noteReceived: boolean;
  confessed: boolean;
  [key: string]: boolean;
}

export interface GameState {
  screen: 'title' | 'name' | 'play' | 'ending';
  playerName: string;
  location: LocationId;
  time: TimeOfDay;
  day: number;
  aff: number;
  flags: GameFlags;
  dialogueId: string | null;
  dialogueIndex: number;
  endingId: string | null;
  log: string[];
}
