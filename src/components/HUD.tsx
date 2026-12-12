import { useGame, game } from '../game/store';

export function HUD() {
  const playerName = useGame((state) => state.playerName);

  return (
    <header className="game-hud" dir="rtl">
      <div className="hud-identity">
        <span className="hud-mark">ハ</span>
        <div>
          <strong>همسایه</strong>
          <small>{playerName || 'گشت‌وگذار آزاد'}</small>
        </div>
      </div>
      <button className="hud-menu-button" onClick={() => game.goTitle()} aria-label="بازگشت به منوی اصلی">
        <span>☰</span>
        <small>منو</small>
      </button>
    </header>
  );
}
