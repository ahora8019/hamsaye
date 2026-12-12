import { useGame, game } from '../game/store';

export function Title() {
  const hasSave = useGame((s) => !!s.playerName && s.screen === 'title');

  return (
    <div className="title-screen">
      <div className="title-bg" />
      <div className="title-content">
        <p className="title-jp">隣の子</p>
        <h1 className="title-main">همسایه</h1>
        <p className="title-sub">یه داستان دبیرستانی</p>

        <div className="title-actions">
          <button className="btn primary" onClick={() => game.setNameScreen()}>
            بازی جدید
          </button>
          {hasSave && (
            <button className="btn" onClick={() => game.continue()}>
              ادامه
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
