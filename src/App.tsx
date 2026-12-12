import { useGame } from './game/store';
import { Title } from './components/Title';
import { NameInput } from './components/NameInput';
import { Scene } from './components/Scene';
import { Dialogue } from './components/Dialogue';
import { Ending } from './components/Ending';
import { HUD } from './components/HUD';

export default function App() {
  const screen = useGame((s) => s.screen);

  if (screen === 'title') return <Title />;
  if (screen === 'name') return <NameInput />;
  if (screen === 'ending') return <Ending />;

  return (
    <div className="game-shell" dir="rtl">
      <Scene />
      <HUD />
      <Dialogue />
    </div>
  );
}
