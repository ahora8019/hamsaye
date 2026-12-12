import { useGame } from './game/store';
import { Title } from './components/Title';
import { NameInput } from './components/NameInput';
import { Scene } from './components/Scene';
import { HUD } from './components/HUD';

export default function App() {
  const screen = useGame((state) => state.screen);

  if (screen === 'title') return <Title />;
  if (screen === 'name') return <NameInput />;

  return (
    <div className="game-shell" dir="rtl">
      <Scene />
      <HUD />
    </div>
  );
}
