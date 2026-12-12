import { game } from '../game/store';

export function Ending() {
  return (
    <div className="title-screen">
      <div className="title-content">
        <p className="title-kicker">END OF DEMO</p>
        <h2 className="title-main">پایان نسخه‌ی آزمایشی</h2>
        <button className="btn primary" onClick={() => game.goTitle()}>منوی اصلی</button>
      </div>
    </div>
  );
}
