import { useState } from 'react';
import { game } from '../game/store';

export function NameInput() {
  const [name, setName] = useState('');

  function start() {
    game.newGame(name.trim() || 'یوتو');
  }

  return (
    <div className="title-screen">
      <div className="title-bg" />
      <div className="title-content">
        <h2 className="title-main" style={{ fontSize: '1.6rem' }}>
          اسمت چیه؟
        </h2>
        <input
          className="name-input"
          value={name}
          onChange={(e) => setName(e.target.value)}
          placeholder="یوتو"
          maxLength={12}
          dir="rtl"
          autoFocus
          onKeyDown={(e) => e.key === 'Enter' && start()}
        />
        <div className="title-actions">
          <button className="btn primary" onClick={start}>
            شروع
          </button>
          <button className="btn" onClick={() => game.goTitle()}>
            برگشت
          </button>
        </div>
      </div>
    </div>
  );
}
