import { useState } from 'react';
import { game } from '../game/store';

export function NameInput() {
  const [name, setName] = useState('');

  function start() {
    game.newGame(name);
  }

  return (
    <div className="title-screen">
      <div className="title-atmosphere" />
      <div className="title-content name-content">
        <p className="title-kicker">BEFORE WE BEGIN</p>
        <h2 className="title-main name-title">اسمت چیه؟</h2>
        <p className="title-sub">برای شروع گشت‌وگذار، اسمت رو وارد کن.</p>
        <input
          className="name-input"
          value={name}
          onChange={(event) => setName(event.target.value)}
          onKeyDown={(event) => event.key === 'Enter' && start()}
          placeholder="نام بازیکن"
          maxLength={16}
          dir="rtl"
          autoFocus
        />
        <div className="title-actions">
          <button className="btn primary" onClick={start}>ورود به محله</button>
          <button className="btn" onClick={() => game.goTitle()}>برگشت</button>
        </div>
      </div>
    </div>
  );
}
