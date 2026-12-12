import { lazy, Suspense } from 'react';
import { useGame } from './game/store';
import { Title } from './components/Title';
import { NameInput } from './components/NameInput';
import { HUD } from './components/HUD';

const Scene = lazy(async () => {
  const module = await import('./components/Scene');
  return { default: module.Scene };
});

export default function App() {
  const screen = useGame((state) => state.screen);

  if (screen === 'title') return <Title />;
  if (screen === 'name') return <NameInput />;

  return (
    <div className="game-shell" dir="rtl">
      <Suspense fallback={<div className="scene-loading">در حال آماده‌سازی محله…</div>}>
        <Scene />
      </Suspense>
      <HUD />
    </div>
  );
}
