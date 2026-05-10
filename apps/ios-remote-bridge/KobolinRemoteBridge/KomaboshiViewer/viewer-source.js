import * as THREE from './three.module.min.js';
import { GLTFLoader } from './GLTFLoader.js';

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(25, 1, 0.1, 100);
camera.position.set(0, 0.54, 8.55);
camera.lookAt(0, 0.16, 0);

const renderer = new THREE.WebGLRenderer({
  alpha: true,
  antialias: true,
  powerPreference: 'high-performance',
  premultipliedAlpha: false
});
renderer.setClearColor(0x000000, 0);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
document.body.appendChild(renderer.domElement);

const basePivotY = -1.16;
const pivot = new THREE.Group();
pivot.position.y = basePivotY;
scene.add(pivot);

const ambient = new THREE.HemisphereLight(0xffffff, 0xd9c0aa, 2.1);
scene.add(ambient);

const key = new THREE.DirectionalLight(0xffffff, 2.4);
key.position.set(2.4, 4.2, 4.6);
scene.add(key);

const fill = new THREE.DirectionalLight(0xffdcc8, 1.15);
fill.position.set(-3.2, 1.8, 2.0);
scene.add(fill);

let leanX = 0;
let leanZ = 0;
let velocityX = 0;
let velocityZ = 0;
let lastTime = performance.now();
let loaded = false;
let impulseIndex = 0;
let shakePulseAge = 1;
let shakePulseDuration = 0.36;
let shakePulseStrength = 0;
let shakePulseDirectionX = 0;
let shakePulseDirectionZ = 1;
let rapidTapCharge = 0;
let lastShakeAt = 0;
let flyawayAge = 99;
let flyawayDuration = 2.65;
let flyawayDirection = 1;

const clamp = (value, min, max) => Math.min(max, Math.max(min, value));
const easeOutCubic = (value) => 1 - Math.pow(1 - clamp(value, 0, 1), 3);
const softLimitForce = (value, limit, stiffness) => {
  const excess = Math.abs(value) - limit;
  if (excess <= 0) return 0;
  return -Math.sign(value) * excess * stiffness;
};
const swingDirection = (lean, velocity, fallback) => {
  if (Math.abs(velocity) > 0.18) return Math.sign(velocity);
  if (Math.abs(lean) > 0.04) return -Math.sign(lean);
  return fallback;
};
const triggerFlyaway = () => {
  flyawayAge = 0;
  flyawayDirection = Math.sign(velocityZ || leanZ || 1);
  rapidTapCharge = 0;
  shakePulseAge = shakePulseDuration;
  shakePulseStrength = 0;
  velocityX *= 0.25;
  velocityZ *= 0.25;
};

function resize() {
  const width = Math.max(1, window.innerWidth);
  const height = Math.max(1, window.innerHeight);
  camera.aspect = width / height;
  camera.updateProjectionMatrix();
  renderer.setSize(width, height, false);
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
}

window.addEventListener('resize', resize);
resize();

window.applyShake = function applyShake(strength = 1) {
  if (flyawayAge < flyawayDuration) return;

  const safeStrength = clamp(Number(strength) || 1, 0.35, 2.4);
  const now = performance.now();
  const interval = lastShakeAt > 0 ? now - lastShakeAt : 999;
  const angle = impulseIndex * 2.18 + 0.58;
  const fallbackZ = Math.cos(angle) >= 0 ? 1 : -1;
  const fallbackX = Math.sin(angle) >= 0 ? 1 : -1;
  const remainingPulse = Math.max(0, 1 - shakePulseAge / shakePulseDuration);
  const currentMomentum =
    Math.abs(velocityZ)
    + Math.abs(velocityX) * 0.75
    + Math.abs(leanZ) * 8.5
    + Math.abs(leanX) * 6.0;

  rapidTapCharge = Math.max(0, rapidTapCharge - interval / 280);
  rapidTapCharge += interval < 230 ? 1.05 + (230 - interval) / 230 * 0.8 : 0.28;
  lastShakeAt = now;

  shakePulseDirectionZ = swingDirection(leanZ, velocityZ, fallbackZ);
  shakePulseDirectionX = swingDirection(leanX, velocityX, fallbackX) * 0.46;
  shakePulseStrength = clamp(shakePulseStrength * remainingPulse + safeStrength * 1.35, 0.55, 2.7);
  shakePulseDuration = 0.30 + Math.min(safeStrength, 1.8) * 0.055;
  shakePulseAge = 0;

  if (rapidTapCharge > 6.7 && currentMomentum > 5.2) {
    triggerFlyaway();
  }

  impulseIndex += 1;
};

new GLTFLoader().load(
  './komaboshi.glb',
  (gltf) => {
    const model = gltf.scene;
    const box = new THREE.Box3().setFromObject(model);
    const size = new THREE.Vector3();
    const center = new THREE.Vector3();
    box.getSize(size);
    box.getCenter(center);

    model.position.set(-center.x, -box.min.y, -center.z);

    const modelRoot = new THREE.Group();
    modelRoot.scale.setScalar(1.48 / Math.max(size.y, 0.001));
    modelRoot.rotation.y = -1.57;
    modelRoot.add(model);
    pivot.add(modelRoot);

    model.traverse((node) => {
      if (!node.isMesh) return;
      node.frustumCulled = false;
      if (node.material) {
        node.material.side = THREE.DoubleSide;
        node.material.needsUpdate = true;
      }
    });

    leanZ = -0.11;
    leanX = 0.045;
    velocityZ = 1.45;
    velocityX = -0.55;
    loaded = true;
  },
  undefined,
  () => {
    loaded = false;
  }
);

function step(now) {
  const dt = Math.min((now - lastTime) / 1000, 0.032);
  lastTime = now;

  if (loaded) {
    let driveZ = 0;
    let driveX = 0;
    const gravityOverLength = 10.8;
    const damping = 0.72;
    const isFlyingAway = flyawayAge < flyawayDuration;

    rapidTapCharge = Math.max(0, rapidTapCharge - dt * 1.25);

    if (!isFlyingAway && shakePulseAge < shakePulseDuration) {
      const t = shakePulseAge / shakePulseDuration;
      const envelope = Math.sin(Math.PI * t) * Math.pow(1 - t, 0.22);
      driveZ = shakePulseDirectionZ * shakePulseStrength * 13.0 * envelope;
      driveX = shakePulseDirectionX * shakePulseStrength * 6.4 * envelope;
      shakePulseAge += dt;
    } else {
      shakePulseStrength = 0;
    }

    const accelerationZ =
      -gravityOverLength * Math.sin(leanZ)
      - damping * velocityZ
      - 0.78 * leanZ * Math.abs(leanZ)
      - 0.075 * velocityZ * Math.abs(velocityZ)
      + softLimitForce(leanZ, 0.34, 36)
      + driveZ;
    const accelerationX =
      -gravityOverLength * Math.sin(leanX)
      - damping * velocityX
      - 0.66 * leanX * Math.abs(leanX)
      - 0.055 * velocityX * Math.abs(velocityX)
      + softLimitForce(leanX, 0.24, 32)
      + driveX;

    velocityZ += accelerationZ * dt;
    velocityX += accelerationX * dt;
    leanZ += velocityZ * dt;
    leanX += velocityX * dt;

    pivot.rotation.x = leanX;
    pivot.rotation.z = leanZ;
    pivot.rotation.y = -leanX * leanZ * 0.65;

    if (isFlyingAway) {
      const t = clamp(flyawayAge / flyawayDuration, 0, 1);
      const outgoing = t < 0.52;
      const phase = outgoing ? easeOutCubic(t / 0.52) : easeOutCubic((t - 0.52) / 0.48);
      const away = outgoing ? phase : 1 - phase;
      const lift = outgoing ? Math.sin(Math.PI * phase) * 1.05 : Math.sin(Math.PI * phase) * 0.16;

      pivot.position.x = flyawayDirection * Math.sin(Math.PI * away) * 0.34;
      pivot.position.y = basePivotY + lift;
      pivot.position.z = -6.4 * away;
      pivot.scale.setScalar(1 - 0.42 * away);
      pivot.rotation.x += flyawayDirection * away * 1.25;
      pivot.rotation.y += flyawayDirection * (outgoing ? phase : 1 - phase) * Math.PI * 2.2;
      pivot.rotation.z += flyawayDirection * away * 0.55;

      flyawayAge += dt;
    } else {
      pivot.position.set(0, basePivotY, 0);
      pivot.scale.setScalar(1);
    }
  }

  renderer.render(scene, camera);
  requestAnimationFrame(step);
}

requestAnimationFrame(step);
