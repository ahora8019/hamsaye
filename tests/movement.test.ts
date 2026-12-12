import { describe, expect, it } from 'vitest';
import { getPlanarVelocity } from '../src/game/movement';

describe('getPlanarVelocity', () => {
  it('returns zero velocity when there is no directional input', () => {
    expect(getPlanarVelocity({ x: 0, y: 0 }, 0, 4.5)).toEqual({ x: 0, z: 0 });
  });

  it('normalizes diagonal input so diagonal movement is not faster', () => {
    const velocity = getPlanarVelocity({ x: 1, y: 1 }, 0, 4.5);
    expect(Math.hypot(velocity.x, velocity.z)).toBeCloseTo(4.5);
  });

  it('moves forward relative to the camera yaw', () => {
    const velocity = getPlanarVelocity({ x: 0, y: 1 }, Math.PI / 2, 4);
    expect(velocity.x).toBeCloseTo(4);
    expect(velocity.z).toBeCloseTo(0);
  });

  it('supports partial analog input without exceeding the configured speed', () => {
    const velocity = getPlanarVelocity({ x: 0.3, y: 0.4 }, 0, 5);
    expect(Math.hypot(velocity.x, velocity.z)).toBeCloseTo(2.5);
  });
});
