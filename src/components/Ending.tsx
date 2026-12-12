import { useGame, game } from '../game/store';
import { endings } from '../game/dialogue';

export function Ending() {
  const endingId = useGame((s) => s.endingId);
  const aff = useGame((s) => s.aff);
  const data = endingId ? endings[endingId] : null;

  if (!data) {
    return (
      <div className="ending-screen">
        <p>پایان</p>
        <button className="btn primary" onClick={() => game.goTitle()}>
          منوی اصلی
        </button>
      </div>
    );
  }

  return (
    <div className="ending-screen">
      <p className="ending-label">پایان</p>
      <h2 className="ending-title">{data.title}</h2>
      <p className="ending-coda">{data.coda}</p>
      <p className="ending-aff">علاقه: {aff} / ۱۰</p>
      <button className="btn primary" onClick={() => game.goTitle()}>
        منوی اصلی
      </button>
    </div>
  );
}
