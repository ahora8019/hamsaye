import { useGame, game } from '../game/store';

export function HUD() {
  const aff = useGame((s) => s.aff);
  const dialogueId = useGame((s) => s.dialogueId);

  if (dialogueId) return null;

  const petals = Math.round(aff / 2);

  return (
    <div className="hud">
      <div className="hud-top">
        <button className="btn-icon" onClick={() => game.goTitle()} title="منو">
          ☰
        </button>
        <div className="aff-meter" title={`علاقه: ${aff}`}>
          {Array.from({ length: 5 }).map((_, i) => (
            <span key={i} className={i < petals ? 'petal on' : 'petal'}>
              ❀
            </span>
          ))}
        </div>
      </div>
      <div className="hud-hint">روی نقاط بزن تا حرکت کنی یا حرف بزنی</div>
    </div>
  );
}
