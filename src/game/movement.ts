export interface MovementInput {
  /** Horizontal input: -1 is left, +1 is right. */
  x: number;
  /** Forward input: -1 is backward, +1 is forward. */
  y: number;
}

export interface PlanarPosition {
  x: number;
  z: number;
}

export interface WorldBounds {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

export interface CollisionBox {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

const clamp = (value: number, min: number, max: number) =>
  Math.max(min, Math.min(max, value));

/**
 * Converts camera-relative input into a world-space velocity.
 * Analog input is preserved, while full diagonal input is normalized.
 */
export function getPlanarVelocity(
  input: MovementInput,
  cameraYaw: number,
  speed: number,
): PlanarPosition {
  const magnitude = Math.hypot(input.x, input.y);
  if (magnitude < 1e-6 || speed <= 0) return { x: 0, z: 0 };

  const scale = (Math.min(1, magnitude) / magnitude) * speed;
  const strafe = input.x * scale;
  const forward = input.y * scale;
  const sin = Math.sin(cameraYaw);
  const cos = Math.cos(cameraYaw);

  return {
    x: strafe * cos + forward * sin,
    z: forward * cos - strafe * sin,
  };
}

function overlapsBox(
  x: number,
  z: number,
  radius: number,
  box: CollisionBox,
): boolean {
  const nearestX = clamp(x, box.minX, box.maxX);
  const nearestZ = clamp(z, box.minZ, box.maxZ);
  const dx = x - nearestX;
  const dz = z - nearestZ;
  return dx * dx + dz * dz < radius * radius;
}

/**
 * Applies frame movement with axis-separated AABB collision and world bounds.
 * Axis separation lets the player slide along walls instead of sticking.
 */
export function moveWithCollisions(
  position: PlanarPosition,
  velocity: PlanarPosition,
  deltaSeconds: number,
  bounds: WorldBounds,
  obstacles: CollisionBox[] = [],
  radius = 0.38,
): PlanarPosition {
  const delta = clamp(deltaSeconds, 0, 0.05);
  const nextX = clamp(
    position.x + velocity.x * delta,
    bounds.minX + radius,
    bounds.maxX - radius,
  );
  const x = obstacles.some((box) => overlapsBox(nextX, position.z, radius, box))
    ? position.x
    : nextX;

  const nextZ = clamp(
    position.z + velocity.z * delta,
    bounds.minZ + radius,
    bounds.maxZ - radius,
  );
  const z = obstacles.some((box) => overlapsBox(x, nextZ, radius, box))
    ? position.z
    : nextZ;

  return { x, z };
}
