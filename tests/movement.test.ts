import { describe, expect, it } from 'vitest';
import { getPlanarVelocity, moveWithCollisions } from '../src/game/movement';

const bounds = { minX: -10, maxX: 10, minZ: -10, maxZ: 10 };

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

  it('preserves partial analog input without exceeding configured speed', () => {
    const velocity = getPlanarVelocity({ x: 0.3, y: 0.4 }, 0, 5);
    expect(Math.hypot(velocity.x, velocity.z)).toBeCloseTo(2.5);
  });

  it('does not allow negative speed to reverse the controls', () => {
    expect(getPlanarVelocity({ x: 0, y: 1 }, 0, -4)).toEqual({ x: 0, z: 0 });
  });
});

describe('moveWithCollisions', () => {
  it('clamps the player to the playable world bounds', () => {
    const next = moveWithCollisions({ x: 9.5, z: 0 }, { x: 8, z: 0 }, 0.05, bounds);
    expect(next.x).toBeCloseTo(9.62);
  });

  it('blocks movement into a building footprint', () => {
    const next = moveWithCollisions(
      { x: 0, z: 0 },
      { x: 10, z: 0 },
      0.05,
      bounds,
      [{ minX: 0.4, maxX: 2, minZ: -2, maxZ: 2 }],
      0.38,
    );
    expect(next.x).toBe(0);
  });

  it('allows the player to slide along a wall', () => {
    const next = moveWithCollisions(
      { x: 0, z: 0 },
      { x: 10, z: 4 },
      0.05,
      bounds,
      [{ minX: 0.4, maxX: 2, minZ: -2, maxZ: 2 }],
      0.38,
    );
    expect(next.x).toBe(0);
    expect(next.z).toBeCloseTo(0.2);
  });

  it('ignores negative frame time', () => {
    const next = moveWithCollisions({ x: 0, z: 0 }, { x: 10, z: 10 }, -1, bounds);
    expect(next).toEqual({ x: 0, z: 0 });
  });
});
