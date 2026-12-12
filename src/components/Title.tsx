import { useGame, game } from '../game/store';

export function Title() {
  const hasSave = useGame((state) => Boolean(state.playerName));

  return (
    <div className="title-screen">
      <div className="title-atmosphere" />
      <div className="title-content">
        <p className="title-kicker">A LITTLE WORLD NEXT DOOR</p>
        <h1 className="title-main">همسایه</h1>
        <p className="title-sub">یک محله‌ی کوچک، پر از اتفاق‌های پیش‌بینی‌نشده</p>
        <div className="title-actions">
          <button className="btn primary" onClick={() => game.setNameScreen()}>
            شروع تازه
          </button>
          {hasSave && (
            <button className="btn" onClick={() => game.continue()}>
              ادامه‌ی بازی
            </button>
          )}
        </div>
        <span className="title-footnote">نسخه‌ی آزمایشی · در حال توسعه</span>
      </div>
    </div>
  );
}
