import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import {
  getPlanarVelocity,
  moveWithCollisions,
  type CollisionBox,
  type MovementInput,
} from '../game/movement';

const WORLD_BOUNDS = { minX: -23, maxX: 23, minZ: -27, maxZ: 27 };
const BUILDING_COLLISIONS: CollisionBox[] = [
  { minX: -15, maxX: -7.5, minZ: -16, maxZ: -8 },
  { minX: 7.5, maxX: 15, minZ: -16, maxZ: -8 },
  { minX: -15, maxX: -7.5, minZ: -4, maxZ: 4 },
  { minX: 7.5, maxX: 15, minZ: -4, maxZ: 4 },
  { minX: -15, maxX: -7.5, minZ: 8, maxZ: 16 },
  { minX: 7.5, maxX: 15, minZ: 8, maxZ: 16 },
];

function addBox(
  parent: THREE.Group,
  size: [number, number, number],
  position: [number, number, number],
  color: string,
  roughness = 0.9,
) {
  const mesh = new THREE.Mesh(
    new THREE.BoxGeometry(...size),
    new THREE.MeshStandardMaterial({ color, roughness }),
  );
  mesh.position.set(...position);
  mesh.castShadow = true;
  mesh.receiveShadow = true;
  parent.add(mesh);
  return mesh;
}

function addBuilding(
  scene: THREE.Scene,
  x: number,
  z: number,
  color: string,
  height: number,
) {
  const building = new THREE.Group();
  const width = 7.2;
  const depth = 7.2;
  addBox(building, [width, height, depth], [0, height / 2, 0], color);
  addBox(building, [width + 0.25, 0.28, depth + 0.25], [0, height + 0.12, 0], '#555b68');

  const windowMaterial = new THREE.MeshStandardMaterial({
    color: '#b8dce2',
    emissive: '#233f4a',
    emissiveIntensity: 0.16,
    roughness: 0.35,
  });

  for (const side of [-1, 1]) {
    for (let floor = 0; floor < Math.floor(height / 1.65); floor += 1) {
      for (let column = 0; column < 2; column += 1) {
        const windowMesh = new THREE.Mesh(
          new THREE.BoxGeometry(1.05, 0.9, 0.09),
          windowMaterial,
        );
        windowMesh.position.set(
          side * (column === 0 ? 1.75 : 0.1),
          1.25 + floor * 1.55,
          side * (depth / 2 + 0.055),
        );
        building.add(windowMesh);
      }
    }
  }

  building.position.set(x, 0, z);
  scene.add(building);
}

function addTree(scene: THREE.Scene, x: number, z: number, scale = 1) {
  const tree = new THREE.Group();
  const trunk = new THREE.Mesh(
    new THREE.CylinderGeometry(0.16 * scale, 0.23 * scale, 1.5 * scale, 7),
    new THREE.MeshStandardMaterial({ color: '#80614d' }),
  );
  trunk.position.y = 0.75 * scale;
  trunk.castShadow = true;
  tree.add(trunk);

  const leaves = new THREE.Mesh(
    new THREE.IcosahedronGeometry(0.95 * scale, 1),
    new THREE.MeshStandardMaterial({ color: '#729b78', roughness: 1 }),
  );
  leaves.position.y = 1.85 * scale;
  leaves.castShadow = true;
  tree.add(leaves);
  tree.position.set(x, 0, z);
  scene.add(tree);
}

function createPerson(shirtColor: string, hairColor: string) {
  const person = new THREE.Group();
  const shirt = new THREE.Mesh(
    new THREE.CapsuleGeometry(0.29, 0.72, 4, 8),
    new THREE.MeshStandardMaterial({ color: shirtColor, roughness: 0.8 }),
  );
  shirt.position.y = 0.86;
  shirt.castShadow = true;
  person.add(shirt);

  const head = new THREE.Mesh(
    new THREE.SphereGeometry(0.27, 16, 12),
    new THREE.MeshStandardMaterial({ color: '#f0c6a9', roughness: 0.9 }),
  );
  head.position.y = 1.55;
  head.castShadow = true;
  person.add(head);

  const hair = new THREE.Mesh(
    new THREE.SphereGeometry(0.285, 16, 10, 0, Math.PI * 2, 0, Math.PI * 0.58),
    new THREE.MeshStandardMaterial({ color: hairColor, roughness: 1 }),
  );
  hair.position.y = 1.67;
  hair.castShadow = true;
  person.add(hair);

  const shadow = new THREE.Mesh(
    new THREE.CircleGeometry(0.43, 20),
    new THREE.MeshBasicMaterial({ color: '#26313b', transparent: true, opacity: 0.15 }),
  );
  shadow.rotation.x = -Math.PI / 2;
  shadow.position.y = 0.015;
  person.add(shadow);
  return person;
}

function createWorld(scene: THREE.Scene) {
  const world = new THREE.Group();
  scene.add(world);

  const grass = new THREE.Mesh(
    new THREE.PlaneGeometry(90, 100),
    new THREE.MeshStandardMaterial({ color: '#9eae91', roughness: 1 }),
  );
  grass.rotation.x = -Math.PI / 2;
  grass.position.y = -0.08;
  grass.receiveShadow = true;
  world.add(grass);

  addBox(world, [9.2, 0.12, 100], [0, 0, 0], '#555c68');
  addBox(world, [1.8, 0.16, 100], [-5.5, 0.02, 0], '#c9c4b8');
  addBox(world, [1.8, 0.16, 100], [5.5, 0.02, 0], '#c9c4b8');

  for (let z = -45; z <= 45; z += 7) {
    addBox(world, [0.12, 0.025, 3.2], [0, 0.085, z], '#e7e1c8');
  }

  const palettes = ['#d7c6b7', '#c4d2d0', '#e3d3bd', '#c7c7d7', '#d6c6ce'];
  for (const z of [-12, 0, 12]) {
    addBuilding(scene, -11.2, z, palettes[(z + 12) / 12], 4.4 + (z === 0 ? 1.2 : 0));
    addBuilding(scene, 11.2, z, palettes[(z + 12) / 12 + 2], 4.8);
  }

  for (const z of [-18, -8, 3, 14, 23]) {
    addTree(scene, -6.8, z, z === 3 ? 1.15 : 0.9);
    addTree(scene, 6.8, z - 2, 0.9);
  }

  for (let i = 0; i < 4; i += 1) {
    addBox(world, [0.16, 0.16, 0.16], [-5.5, 0.22, -9 + i * 0.48], '#f0e2bd');
    addBox(world, [0.16, 0.16, 0.16], [5.5, 0.22, -9 + i * 0.48], '#f0e2bd');
  }

  const bench = new THREE.Group();
  addBox(bench, [1.8, 0.14, 0.55], [0, 0.62, 0], '#98765c');
  addBox(bench, [1.8, 0.65, 0.14], [0, 1, -0.22], '#98765c');
  addBox(bench, [0.12, 0.62, 0.5], [-0.68, 0.31, 0], '#515b61');
  addBox(bench, [0.12, 0.62, 0.5], [0.68, 0.31, 0], '#515b61');
  bench.position.set(-4.2, 0, 2.2);
  world.add(bench);

  return world;
}

export function Scene() {
  const mountRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<MovementInput>({ x: 0, y: 0 });
  const nearNpcRef = useRef(false);
  const [nearNpc, setNearNpc] = useState(false);
  const [interactionOpen, setInteractionOpen] = useState(false);
  const [error, setError] = useState('');
  const [stick, setStick] = useState({ x: 0, y: 0 });
  const joystickRef = useRef<HTMLDivElement>(null);
  const pointerIdRef = useRef<number | null>(null);

  useEffect(() => {
    const mount = mountRef.current;
    if (!mount) return;

    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({ antialias: true, alpha: false, powerPreference: 'high-performance' });
    } catch {
      setError('مرورگر یا دستگاه شما امکان اجرای گرافیک سه‌بعدی را فراهم نکرد.');
      return;
    }

    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
    renderer.setSize(mount.clientWidth, mount.clientHeight);
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.08;
    renderer.domElement.className = 'world-canvas';
    renderer.domElement.setAttribute('aria-label', 'محیط سه‌بعدی بازی همسایه');
    mount.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#c7d9df');
    scene.fog = new THREE.Fog('#c7d9df', 28, 76);

    const camera = new THREE.PerspectiveCamera(52, mount.clientWidth / mount.clientHeight, 0.1, 120);
    camera.position.set(0, 5.2, -8);

    scene.add(new THREE.HemisphereLight('#eaf5ff', '#7b806e', 2.1));
    const sunlight = new THREE.DirectionalLight('#fff0d6', 2.6);
    sunlight.position.set(-9, 17, -4);
    sunlight.castShadow = true;
    sunlight.shadow.mapSize.set(768, 768);
    sunlight.shadow.camera.left = -25;
    sunlight.shadow.camera.right = 25;
    sunlight.shadow.camera.top = 25;
    sunlight.shadow.camera.bottom = -25;
    scene.add(sunlight);

    createWorld(scene);

    const player = createPerson('#d98f9a', '#493e4a');
    player.position.set(0, 0, 7);
    scene.add(player);

    const neighbor = createPerson('#8198b8', '#393b4a');
    neighbor.position.set(2.4, 0, 1.6);
    neighbor.rotation.y = Math.PI;
    scene.add(neighbor);

    const clock = new THREE.Clock();
    const cameraTarget = new THREE.Vector3();
    const cameraPosition = new THREE.Vector3();
    const movement = new THREE.Vector3();
    const pressed = new Set<string>();
    let frame = 0;
    let disposed = false;

    const onKeyDown = (event: KeyboardEvent) => {
      const key = event.key.toLowerCase();
      if (['w', 'a', 's', 'd', 'arrowup', 'arrowleft', 'arrowdown', 'arrowright', ' '].includes(key)) {
        event.preventDefault();
      }
      pressed.add(key);
      if (key === 'e' && nearNpcRef.current) setInteractionOpen(true);
      if (key === 'escape') setInteractionOpen(false);
    };
    const onKeyUp = (event: KeyboardEvent) => pressed.delete(event.key.toLowerCase());
    const onBlur = () => {
      pressed.clear();
      inputRef.current = { x: 0, y: 0 };
      setStick({ x: 0, y: 0 });
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    window.addEventListener('blur', onBlur);

    const resizeObserver = new ResizeObserver(() => {
      if (!mount.clientWidth || !mount.clientHeight) return;
      camera.aspect = mount.clientWidth / mount.clientHeight;
      camera.updateProjectionMatrix();
      renderer.setSize(mount.clientWidth, mount.clientHeight);
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
    });
    resizeObserver.observe(mount);

    const animate = () => {
      if (disposed) return;
      frame = window.requestAnimationFrame(animate);
      const delta = Math.min(clock.getDelta(), 0.05);

      const keyboardInput = {
        x: Number(pressed.has('d') || pressed.has('arrowright')) - Number(pressed.has('a') || pressed.has('arrowleft')),
        y: Number(pressed.has('w') || pressed.has('arrowup')) - Number(pressed.has('s') || pressed.has('arrowdown')),
      };
      const touchInput = inputRef.current;
      const input = Math.hypot(touchInput.x, touchInput.y) > 0.08 ? touchInput : keyboardInput;
      const velocity = getPlanarVelocity(input, 0, 4.25);
      const next = moveWithCollisions(
        { x: player.position.x, z: player.position.z },
        velocity,
        delta,
        WORLD_BOUNDS,
        BUILDING_COLLISIONS,
      );
      player.position.x = next.x;
      player.position.z = next.z;

      movement.set(velocity.x, 0, velocity.z);
      if (movement.lengthSq() > 0.01) {
        player.rotation.y = Math.atan2(velocity.x, velocity.z);
      }

      const distanceToNeighbor = Math.hypot(
        player.position.x - neighbor.position.x,
        player.position.z - neighbor.position.z,
      );
      const canTalk = distanceToNeighbor < 2.45;
      if (canTalk !== nearNpcRef.current) {
        nearNpcRef.current = canTalk;
        setNearNpc(canTalk);
        if (!canTalk) setInteractionOpen(false);
      }

      cameraTarget.set(player.position.x, 1.05, player.position.z);
      cameraPosition.set(player.position.x, 5.5, player.position.z - 8.2);
      camera.position.lerp(cameraPosition, 1 - Math.exp(-5 * delta));
      camera.lookAt(cameraTarget);

      renderer.render(scene, camera);
    };

    animate();

    return () => {
      disposed = true;
      window.cancelAnimationFrame(frame);
      resizeObserver.disconnect();
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('blur', onBlur);
      scene.traverse((object) => {
        if (object instanceof THREE.Mesh) {
          object.geometry.dispose();
          const materials = Array.isArray(object.material) ? object.material : [object.material];
          materials.forEach((material) => material.dispose());
        }
      });
      renderer.dispose();
      renderer.domElement.remove();
    };
  }, []);

  const updateJoystick = (event: React.PointerEvent<HTMLDivElement>) => {
    const element = joystickRef.current;
    if (!element) return;
    const rect = element.getBoundingClientRect();
    const max = rect.width * 0.34;
    const dx = event.clientX - (rect.left + rect.width / 2);
    const dy = event.clientY - (rect.top + rect.height / 2);
    const length = Math.hypot(dx, dy);
    const scale = length > max ? max / length : 1;
    const x = (dx * scale) / max;
    const y = (-dy * scale) / max;
    inputRef.current = { x, y };
    setStick({ x: x * max, y: -y * max });
  };

  const endJoystick = (event: React.PointerEvent<HTMLDivElement>) => {
    if (pointerIdRef.current !== event.pointerId) return;
    pointerIdRef.current = null;
    inputRef.current = { x: 0, y: 0 };
    setStick({ x: 0, y: 0 });
  };

  return (
    <main className="scene-root">
      <div className="scene-mount" ref={mountRef} />
      {error && <div className="scene-error">{error}</div>}

      <div className="scene-location">
        <span className="location-dot" />
        <span>محله‌ی همسایه</span>
        <span className="location-divider">•</span>
        <span>روز اول · صبح</span>
      </div>

      <div className="scene-controls-hint">
        <kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd> حرکت
        <span>·</span>
        <kbd>E</kbd> تعامل
      </div>

      <div
        className="virtual-joystick"
        ref={joystickRef}
        onPointerDown={(event) => {
          pointerIdRef.current = event.pointerId;
          event.currentTarget.setPointerCapture(event.pointerId);
          updateJoystick(event);
        }}
        onPointerMove={(event) => {
          if (pointerIdRef.current === event.pointerId) updateJoystick(event);
        }}
        onPointerUp={endJoystick}
        onPointerCancel={endJoystick}
        aria-label="دسته‌ی حرکت"
      >
        <span className="joystick-ring" />
        <span className="joystick-stick" style={{ transform: `translate(calc(-50% + ${stick.x}px), calc(-50% + ${stick.y}px))` }} />
      </div>

      {nearNpc && (
        <button className="interact-button" onClick={() => setInteractionOpen(true)}>
          گفتگو <span>↗</span>
        </button>
      )}

      {interactionOpen && (
        <div className="interaction-card" role="dialog" aria-modal="true">
          <div className="interaction-card-top">
            <span className="interaction-avatar">☺</span>
            <div>
              <strong>همسایه</strong>
              <small>یکی از اهالی محله</small>
            </div>
            <button className="interaction-close" onClick={() => setInteractionOpen(false)} aria-label="بستن">×</button>
          </div>
          <p>سلام! خوش اومدی. محله رو بگرد؛ هنوز کلی چیز برای کشف‌کردن داریم.</p>
          <button className="interaction-dismiss" onClick={() => setInteractionOpen(false)}>ادامه‌ی گشت‌وگذار</button>
        </div>
      )}
    </main>
  );
}
