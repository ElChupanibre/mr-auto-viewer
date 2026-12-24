import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

/* ------------------------------------------------------------------ */
/*  DOM helpers                                                        */
/* ------------------------------------------------------------------ */
const $ = (id) => document.getElementById(id);
const els = {
  canvas: $('scene'),
  viewport: $('viewport'),
  modelList: $('modelList'),
  swatches: $('swatches'),
  colorInput: $('colorInput'),
  paintReset: $('paintReset'),
  finishRow: $('finishRow'),
  paintNote: $('paintNote'),
  paintSection: document.querySelector('.paint-section'),
  modsSection: $('modsSection'),
  modsList: $('modsList'),
  modsNote: $('modsNote'),
  doorsSection: $('doorsSection'),
  doorToggle: $('doorToggle'),
  hoodToggle: $('hoodToggle'),
  trunkToggle: $('trunkToggle'),
  arDoorToggle: $('arDoorToggle'),
  arHoodToggle: $('arHoodToggle'),
  arTrunkToggle: $('arTrunkToggle'),
  scalePresets: $('scalePresets'),
  arSwatches: $('arSwatches'),
  arScales: $('arScales'),
  arPaintReset: $('arPaintReset'),
  arConfirm: $('arConfirm'),
  arButton: $('arButton'),
  xrStatus: $('xrStatus'),
  desktopHint: $('desktopHint'),
  errorBanner: $('errorBanner'),
  loading: $('loading'),
  loadingText: $('loadingText'),
  arOverlay: $('arOverlay'),
  arHint: $('arHint'),
  arExit: $('arExit'),
};

/* ------------------------------------------------------------------ */
/*  Constants                                                          */
/* ------------------------------------------------------------------ */
const SWATCHES = [
  { name: 'Бордовый', hex: '#6d0f16' },
  { name: 'Красный', hex: '#c1121f' },
  { name: 'Белый', hex: '#eef0f2' },
  { name: 'Чёрный', hex: '#0b0b0d' },
  { name: 'Серебристый', hex: '#a9adb4' },
  { name: 'Синий', hex: '#1446a0' },
  { name: 'Зелёный', hex: '#1d6b3a' },
  { name: 'Жёлтый', hex: '#e8b01e' },
  { name: 'Оранжевый', hex: '#d9621a' },
  { name: 'Фиолетовый', hex: '#4b2a7a' },
  { name: 'Сталь', hex: '#5a5f66' },
];

const FINISHES = {
  original: null,
  gloss: { metalness: 0.1, roughness: 0.16 },
  metallic: { metalness: 0.85, roughness: 0.3 },
  matte: { metalness: 0.0, roughness: 0.85 },
};

const PAINT_RE = /paint|body|кузов|exterior|primary/i;
const PAINT_EXCLUDE_RE =
  /glass|window|tire|tyre|wheel|rim|chrome|light|lamp|plate|interior|seat|dark|black|shadow|under|brake|caliper|mirror|grille|badge|emissive/i;

const SCALE_MIN = 0.35;
const SCALE_MAX = 3.0;
const SCALE_PRESETS = [
  { label: '1:18', factor: 1 / 18 },
  { label: '1:10', factor: 0.1 },
  { label: '1:5', factor: 0.2 },
  { label: '1:2', factor: 0.5 },
  { label: '1:1', factor: 1.0 },
];

// Local Y rotations that swing each door outward. The converted base models keep
// doors as separate nodes with their pivot at the door hinge.
const DOOR_ANGLES = {
  door_dside_f: -1.05,
  door_pside_f: 1.05,
  door_dside_r: -0.95,
  door_pside_r: 0.95,
};

// Local X rotations around the hinge. Positive raises the bonnet, negative
// raises the boot lid, matching the native viewer.
const PANEL_ANGLES = { bonnet: 1.10, boot: -1.00 };

/* ------------------------------------------------------------------ */
/*  State                                                              */
/* ------------------------------------------------------------------ */
const state = {
  catalog: [],
  currentEntry: null,
  currentModel: null,
  paintMaterials: [],
  color: null,
  finish: 'original',
  defaultColorHex: '#6d0f16',
  loading: false,
  insecureMessage: '',

  fitGroup: null,
  modsRoot: null,
  modParts: new Map(),
  modGroups: [],
  modManifest: null,
  modSelection: new Map(),
  baseParts: new Map(),
  modHideCandidates: new Set(),
  doorNodes: [],
  doorsOpen: false,
  hoodNodes: [],
  hoodOpen: false,
  trunkNodes: [],
  trunkOpen: false,
  scalePreset: 1.0,

  xrSupported: false,
  session: null,
  floorBased: true,
  refSpace: null,
  hitTestSource: null,
  usingHitTest: false,
  placed: false,
  sawHit: false,
  autoPlaceTimer: 0,

  controllers: [],
  buttonPrev: new Map(),
  grab: new Map(),
  twoHand: null,
  savedRoot: null,
  insecureWarning: false,
};

/* ------------------------------------------------------------------ */
/*  Renderer / scene / camera                                          */
/* ------------------------------------------------------------------ */
const renderer = new THREE.WebGLRenderer({
  canvas: els.canvas,
  antialias: true,
  alpha: true,
  powerPreference: 'high-performance',
});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
renderer.setSize(1, 1, false);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.xr.enabled = true;
renderer.setClearColor(0x000000, 0);

const scene = new THREE.Scene();

const camera = new THREE.PerspectiveCamera(40, 1, 0.05, 300);
camera.position.set(6.0, 2.7, 7.2);

const controls = new OrbitControls(camera, els.canvas);
controls.target.set(0, 0.7, 0);
controls.enableDamping = true;
controls.dampingFactor = 0.07;
controls.minDistance = 1.2;
controls.maxDistance = 22;
controls.maxPolarAngle = Math.PI / 2 - 0.02;
controls.update();

/* environment (PBR reflections without external HDR files) */
try {
  const pmrem = new THREE.PMREMGenerator(renderer);
  const room = new RoomEnvironment();
  scene.environment = pmrem.fromScene(room, 0.04).texture;
  scene.environmentIntensity = 0.9;
  if (room.dispose) room.dispose();
  pmrem.dispose();
} catch (e) {
  console.warn('Environment generation failed:', e);
}

/* lights */
scene.add(new THREE.HemisphereLight(0xdfe8ff, 0x101418, 0.55));

const keyLight = new THREE.DirectionalLight(0xffffff, 2.2);
keyLight.position.set(6, 10, 5);
keyLight.castShadow = true;
keyLight.shadow.mapSize.set(2048, 2048);
keyLight.shadow.camera.left = -6;
keyLight.shadow.camera.right = 6;
keyLight.shadow.camera.top = 6;
keyLight.shadow.camera.bottom = -6;
keyLight.shadow.camera.near = 1;
keyLight.shadow.camera.far = 25;
keyLight.shadow.bias = -0.0002;
keyLight.shadow.normalBias = 0.02;
scene.add(keyLight);
scene.add(keyLight.target);

const rimLight = new THREE.DirectionalLight(0x8fb4ff, 1.0);
rimLight.position.set(-6, 4, -6);
scene.add(rimLight);

/* ground + grid (desktop only) */
const ground = new THREE.Mesh(
  new THREE.CircleGeometry(40, 64),
  new THREE.MeshStandardMaterial({ color: 0x0f131b, roughness: 0.82, metalness: 0.1 })
);
ground.rotation.x = -Math.PI / 2;
ground.receiveShadow = true;
scene.add(ground);

const grid = new THREE.GridHelper(48, 48, 0x2a3345, 0x1a2130);
grid.position.y = 0.002;
grid.material.transparent = true;
grid.material.opacity = 0.32;
scene.add(grid);

/* car root */
const carRoot = new THREE.Group();
carRoot.name = 'CarRoot';
scene.add(carRoot);

/* soft contact shadow (works on desktop and in passthrough AR) */
function makeBlobShadow() {
  const size = 256;
  const c = document.createElement('canvas');
  c.width = c.height = size;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(size / 2, size / 2, size * 0.08, size / 2, size / 2, size * 0.5);
  g.addColorStop(0, 'rgba(0,0,0,0.62)');
  g.addColorStop(0.45, 'rgba(0,0,0,0.34)');
  g.addColorStop(0.75, 'rgba(0,0,0,0.11)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, size, size);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const mesh = new THREE.Mesh(
    new THREE.PlaneGeometry(6.2, 6.2),
    new THREE.MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false, toneMapped: false })
  );
  mesh.rotation.x = -Math.PI / 2;
  mesh.position.y = 0.012;
  mesh.renderOrder = -1;
  return mesh;
}
const blobShadow = makeBlobShadow();
carRoot.add(blobShadow);

/* XR reticle */
const reticle = new THREE.Mesh(
  new THREE.RingGeometry(0.16, 0.22, 48).rotateX(-Math.PI / 2),
  new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.85, depthWrite: false, toneMapped: false })
);
reticle.matrixAutoUpdate = true;
reticle.visible = false;
reticle.renderOrder = 10;
scene.add(reticle);

/* ------------------------------------------------------------------ */
/*  XR controllers                                                     */
/* ------------------------------------------------------------------ */
function makeLaser() {
  const geo = new THREE.BufferGeometry().setFromPoints([
    new THREE.Vector3(0, 0, 0),
    new THREE.Vector3(0, 0, -1.2),
  ]);
  const line = new THREE.Line(
    geo,
    new THREE.LineBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.5, toneMapped: false })
  );
  line.name = 'Laser';
  line.visible = false;
  return line;
}

function controllerWorldPos(c, target = new THREE.Vector3()) {
  return c.getWorldPosition(target);
}

function controllerWorldQuat(c, target = new THREE.Quaternion()) {
  return c.getWorldQuaternion(target);
}

// Frame describing the two hands in world space: X along the line between the
// hands, Y from the controllers' up axis (this supplies roll).  The full frame
// delta lets the user rotate a grabbed car in any plane, including upside down.
function makeTwoHandFrame(p0, p1, q0, q1) {
  const xAxis = new THREE.Vector3().subVectors(p1, p0);
  if (xAxis.lengthSq() < 1e-8) xAxis.set(1, 0, 0);
  xAxis.normalize();
  const up = new THREE.Vector3(0, 1, 0).applyQuaternion(q0)
    .add(new THREE.Vector3(0, 1, 0).applyQuaternion(q1));
  up.addScaledVector(xAxis, -up.dot(xAxis));
  if (up.lengthSq() < 1e-8) {
    const fallback = new THREE.Vector3(0, 0, 1).applyQuaternion(q0);
    fallback.addScaledVector(xAxis, -fallback.dot(xAxis));
    up.copy(fallback);
  }
  if (up.lengthSq() < 1e-8) {
    const fallback = Math.abs(xAxis.y) < 0.9
      ? new THREE.Vector3(0, 1, 0)
      : new THREE.Vector3(0, 0, 1);
    up.copy(fallback).addScaledVector(xAxis, -fallback.dot(xAxis));
  }
  up.normalize();
  const zAxis = new THREE.Vector3().crossVectors(xAxis, up).normalize();
  up.crossVectors(zAxis, xAxis).normalize();
  const frame = new THREE.Matrix4().makeBasis(xAxis, up, zAxis);
  frame.setPosition(p0.clone().add(p1).multiplyScalar(0.5));
  return frame;
}

function initControllers() {
  for (let i = 0; i < 2; i++) {
    const c = renderer.xr.getController(i);
    c.add(makeLaser());
    scene.add(c);
    c.addEventListener('squeezestart', () => onSqueezeStart(c));
    c.addEventListener('squeezeend', () => onSqueezeEnd(c));
    c.addEventListener('connected', (ev) => {
      c.userData.handedness = ev.data && ev.data.handedness;
      if (ev.data) c.userData.inputSource = ev.data;
    });
    c.addEventListener('disconnected', () => {
      c.userData.handedness = undefined;
    });
    state.controllers.push(c);
  }
}
initControllers();

function setLasersVisible(visible) {
  for (const c of state.controllers) {
    const laser = c.getObjectByName('Laser');
    if (laser) laser.visible = visible;
  }
}

/* ------------------------------------------------------------------ */
/*  Model loading                                                      */
/* ------------------------------------------------------------------ */
const loader = new GLTFLoader();

function showLoading(text) {
  els.loadingText.textContent = text || 'Загрузка модели…';
  els.loading.classList.remove('hidden');
}
function hideLoading() {
  els.loading.classList.add('hidden');
}

function showBanner(text, kind = 'error') {
  els.errorBanner.textContent = text;
  els.errorBanner.className = 'banner' + (kind === 'info' ? ' info' : '');
}
function hideBanner() {
  els.errorBanner.className = 'banner hidden';
}

function updateArButton() {
  const can = state.xrSupported && !!state.currentModel && !state.session && !state.loading;
  els.arButton.disabled = !can;
  if (!state.session) {
    els.arButton.textContent = state.xrSupported ? 'Войти в AR' : 'AR недоступно';
  }
}

function disposeMaterial(mat) {
  if (!mat) return;
  for (const key of Object.keys(mat)) {
    const value = mat[key];
    if (value && value.isTexture) {
      value.dispose();
    }
  }
  mat.dispose();
}

function disposeRoot(root) {
  const geometries = new Set();
  const materials = new Set();
  root.traverse((o) => {
    if (o.geometry) geometries.add(o.geometry);
    if (o.material) {
      const list = Array.isArray(o.material) ? o.material : [o.material];
      for (const m of list) if (m) materials.add(m);
    }
  });
  for (const g of geometries) g.dispose();
  for (const m of materials) disposeMaterial(m);
}

function disposeCurrentModel() {
  if (state.fitGroup) {
    carRoot.remove(state.fitGroup);
    disposeRoot(state.fitGroup);
  } else if (state.currentModel) {
    carRoot.remove(state.currentModel);
    disposeRoot(state.currentModel);
  }
  state.fitGroup = null;
  state.currentModel = null;
  state.modsRoot = null;
  state.modParts.clear();
  state.modGroups = [];
  state.modManifest = null;
  state.modSelection.clear();
  state.baseParts.clear();
  state.modHideCandidates.clear();
  state.doorNodes = [];
  state.doorsOpen = false;
  state.hoodNodes = [];
  state.hoodOpen = false;
  state.trunkNodes = [];
  state.trunkOpen = false;
  state.paintMaterials = [];
  state.color = null;
  state.finish = 'original';
  if (els.modsSection) els.modsSection.classList.add('hidden');
  if (els.modsList) els.modsList.innerHTML = '';
  if (els.modsNote) els.modsNote.classList.add('hidden');
  if (els.doorsSection) els.doorsSection.classList.add('hidden');
  if (els.arDoorToggle) els.arDoorToggle.hidden = true;
  if (els.arHoodToggle) els.arHoodToggle.hidden = true;
  if (els.arTrunkToggle) els.arTrunkToggle.hidden = true;
}

/* ------------------------------------------------------------------ */
/*  Doors                                                              */
/* ------------------------------------------------------------------ */
function updateDoorUI() {
  const hasDoors = state.doorNodes.length > 0;
  const hasHood = state.hoodNodes.length > 0;
  const hasTrunk = state.trunkNodes.length > 0;
  const available = hasDoors || hasHood || hasTrunk;
  if (els.doorsSection) els.doorsSection.classList.toggle('hidden', !available);
  if (els.doorToggle) {
    els.doorToggle.hidden = !hasDoors;
    els.doorToggle.textContent = state.doorsOpen ? 'Закрыть двери' : 'Открыть двери';
    els.doorToggle.disabled = !hasDoors;
    els.doorToggle.classList.toggle('active', state.doorsOpen);
    els.doorToggle.setAttribute('aria-pressed', state.doorsOpen ? 'true' : 'false');
  }
  if (els.hoodToggle) {
    els.hoodToggle.hidden = !hasHood;
    els.hoodToggle.textContent = state.hoodOpen ? 'Закрыть капот' : 'Открыть капот';
    els.hoodToggle.disabled = !hasHood;
    els.hoodToggle.classList.toggle('active', state.hoodOpen);
    els.hoodToggle.setAttribute('aria-pressed', state.hoodOpen ? 'true' : 'false');
  }
  if (els.trunkToggle) {
    els.trunkToggle.hidden = !hasTrunk;
    els.trunkToggle.textContent = state.trunkOpen ? 'Закрыть багажник' : 'Открыть багажник';
    els.trunkToggle.disabled = !hasTrunk;
    els.trunkToggle.classList.toggle('active', state.trunkOpen);
    els.trunkToggle.setAttribute('aria-pressed', state.trunkOpen ? 'true' : 'false');
  }
  if (els.arDoorToggle) {
    els.arDoorToggle.hidden = !hasDoors;
    els.arDoorToggle.classList.toggle('active', state.doorsOpen);
    els.arDoorToggle.setAttribute('aria-pressed', state.doorsOpen ? 'true' : 'false');
  }
  if (els.arHoodToggle) {
    els.arHoodToggle.hidden = !hasHood;
    els.arHoodToggle.classList.toggle('active', state.hoodOpen);
    els.arHoodToggle.setAttribute('aria-pressed', state.hoodOpen ? 'true' : 'false');
  }
  if (els.arTrunkToggle) {
    els.arTrunkToggle.hidden = !hasTrunk;
    els.arTrunkToggle.classList.toggle('active', state.trunkOpen);
    els.arTrunkToggle.setAttribute('aria-pressed', state.trunkOpen ? 'true' : 'false');
  }
}

function setDoors(open) {
  if (!state.doorNodes.length) return;
  state.doorsOpen = !!open;
  for (const door of state.doorNodes) {
    door.targetY = door.baseY + (state.doorsOpen ? door.angle : 0);
  }
  updateDoorUI();
}

function toggleDoors() {
  setDoors(!state.doorsOpen);
}

function updateDoors(dt) {
  for (const door of state.doorNodes) {
    door.node.rotation.y = THREE.MathUtils.damp(door.node.rotation.y, door.targetY, 9.0, dt);
  }
}

function setHood(open) {
  if (!state.hoodNodes.length) return;
  state.hoodOpen = !!open;
  for (const panel of state.hoodNodes) {
    panel.targetX = panel.baseX + (state.hoodOpen ? panel.angle : 0);
  }
  updateDoorUI();
}

function toggleHood() {
  setHood(!state.hoodOpen);
}

function setTrunk(open) {
  if (!state.trunkNodes.length) return;
  state.trunkOpen = !!open;
  for (const panel of state.trunkNodes) {
    panel.targetX = panel.baseX + (state.trunkOpen ? panel.angle : 0);
  }
  updateDoorUI();
}

function toggleTrunk() {
  setTrunk(!state.trunkOpen);
}

function updatePanels(dt) {
  for (const panel of state.hoodNodes) {
    panel.node.rotation.x = THREE.MathUtils.damp(panel.node.rotation.x, panel.targetX, 8.0, dt);
  }
  for (const panel of state.trunkNodes) {
    panel.node.rotation.x = THREE.MathUtils.damp(panel.node.rotation.x, panel.targetX, 8.0, dt);
  }
}

/* ------------------------------------------------------------------ */
/*  Tuning parts (loaded from a second GLB + manifest)                 */
/* ------------------------------------------------------------------ */
function updateModChips() {
  if (!els.modsList) return;
  for (const chip of els.modsList.querySelectorAll('.mod-chip')) {
    const gid = chip.dataset.group;
    const node = chip.dataset.node || null;
    const cur = state.modSelection.get(gid) || null;
    chip.classList.toggle('active', cur === node);
  }
}

function applyModSelection() {
  if (!state.modsRoot) return;
  const visibleParts = new Set();
  const hideBase = new Set();
  for (const group of state.modGroups) {
    const selected = state.modSelection.get(group.id) || null;
    if (!selected) continue;
    visibleParts.add(selected);
    const part = (group.parts || []).find((p) => p.node === selected);
    if (part) for (const h of part.hide || []) hideBase.add(h);
  }
  for (const [node, obj] of state.modParts) obj.visible = visibleParts.has(node);
  for (const name of state.modHideCandidates) {
    const obj = state.baseParts.get(name);
    if (obj) obj.visible = !hideBase.has(name);
  }
}

function buildModsUI() {
  if (!els.modsList) return;
  els.modsList.innerHTML = '';
  els.modsNote.classList.add('hidden');
  const groups = state.modGroups || [];
  els.modsSection.classList.toggle('hidden', groups.length === 0);

  for (const group of groups) {
    const wrap = document.createElement('div');
    wrap.className = 'mod-group';
    const title = document.createElement('p');
    title.className = 'mod-group-title';
    title.textContent = group.title || group.id;
    const chips = document.createElement('div');
    chips.className = 'mod-chips';

    const addChip = (label, node) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'mod-chip';
      b.textContent = label;
      b.dataset.group = group.id;
      b.dataset.node = node || '';
      b.addEventListener('click', () => {
        const target = node || null;
        const current = state.modSelection.get(group.id) || null;
        if (target !== null && current === target) state.modSelection.set(group.id, null);
        else state.modSelection.set(group.id, target);
        applyModSelection();
        updateModChips();
      });
      chips.appendChild(b);
    };

    addChip('Сток', null);
    for (const part of group.parts || []) addChip(part.label || part.node, part.node);
    wrap.append(title, chips);
    els.modsList.appendChild(wrap);
  }

  const defined = new Set();
  const missing = [];
  for (const group of groups) {
    for (const part of group.parts || []) {
      defined.add(part.node);
      if (!state.modParts.has(part.node)) missing.push(part.node);
    }
  }
  for (const [node, obj] of state.modParts) {
    if (!defined.has(node)) obj.visible = false;
  }
  if (missing.length) {
    els.modsNote.textContent = 'Не загружены детали: ' + missing.join(', ');
    els.modsNote.classList.remove('hidden');
  }
  updateModChips();
}

async function attachMods(entry, fit, baseModel) {
  const res = await fetch('./' + entry.modsManifest, { cache: 'no-store' });
  if (!res.ok) throw new Error('manifest HTTP ' + res.status);
  const manifest = await res.json();
  const groups = Array.isArray(manifest.groups) ? manifest.groups : [];
  const aliases = manifest.aliases || {};

  state.modManifest = manifest;
  state.modGroups = groups;
  state.modSelection = new Map(groups.map((g) => [g.id, null]));
  state.modParts = new Map();
  state.baseParts = new Map();
  baseModel.traverse((o) => {
    if (o.name) state.baseParts.set(o.name, o);
  });
  state.modHideCandidates = new Set();
  for (const group of groups) {
    for (const part of group.parts || []) {
      for (const h of part.hide || []) state.modHideCandidates.add(h);
    }
  }

  els.loadingText.textContent = 'Загрузка тюнинга…';
  const gltf = await loader.loadAsync(manifest.file, (ev) => {
    if (ev && ev.total) {
      els.loadingText.textContent = `Загрузка тюнинга… ${Math.round((ev.loaded / ev.total) * 100)}%`;
    }
  });
  const modsRoot = gltf.scene;
  modsRoot.name = 'ModsRoot';

  // Share the base car's materials (textures + recolourable paint) by stable material name.
  const baseMats = new Map();
  baseModel.traverse((o) => {
    if (!o.isMesh) return;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    for (const m of mats) {
      if (m && m.name) baseMats.set(m.name, m);
    }
  });
  let remapped = 0;
  let unmatched = 0;
  modsRoot.traverse((o) => {
    if (!o.isMesh) return;
    o.castShadow = true;
    o.receiveShadow = true;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    const out = mats.map((m) => {
      if (!m) return m;
      const baseMat = baseMats.get(m.name) || (aliases[m.name] ? baseMats.get(aliases[m.name]) : null);
      if (baseMat) {
        remapped++;
        return baseMat;
      }
      unmatched++;
      if (m.isMeshStandardMaterial) m.envMapIntensity = 1.1;
      return m;
    });
    o.material = Array.isArray(o.material) ? out : out[0];
  });

  // Each root node is one tuning part. Multi-material nodes are Groups with
  // child meshes in GLTFLoader, so keep only the root node itself in the map.
  for (const child of [...modsRoot.children]) {
    if (!child.name) continue;
    state.modParts.set(child.name, child);
    child.visible = false;
  }

  fit.add(modsRoot);
  state.modsRoot = modsRoot;
  buildModsUI();
  applyModSelection();
  console.log(
    `[mods] nodes=${state.modParts.size} groups=${groups.length} materials remapped=${remapped} unmatched=${unmatched}`
  );
}

function triangleCount(geometry) {
  if (!geometry) return 0;
  if (geometry.index) return geometry.index.count / 3;
  if (geometry.attributes && geometry.attributes.position) {
    return geometry.attributes.position.count / 3;
  }
  return 0;
}

/**
 * Finds the body-paint material(s) of a loaded model.
 * 1) by material name (paint / body / exterior / ...)
 * 2) fallback: the non-excluded material that covers the largest surface
 */
function findPaintMaterials(root) {
  const usage = new Map();
  root.traverse((o) => {
    if (!o.isMesh) return;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    const tris = triangleCount(o.geometry);
    for (const m of mats) {
      if (!m || !m.isMeshStandardMaterial) continue;
      if (!usage.has(m.uuid)) usage.set(m.uuid, { material: m, weight: 0 });
      usage.get(m.uuid).weight += tris;
    }
  });

  const all = [...usage.values()];
  const nameFor = (e) => (e.material.name || '').trim();

  let picked = all.filter((e) => PAINT_RE.test(nameFor(e)) && !PAINT_EXCLUDE_RE.test(nameFor(e)));
  let auto = false;
  if (!picked.length) {
    const candidates = all
      .filter((e) => !PAINT_EXCLUDE_RE.test(nameFor(e)))
      .sort((a, b) => b.weight - a.weight);
    if (candidates.length) {
      picked = [candidates[0]];
      auto = true;
    }
  }

  return picked.map((e) => ({
    material: e.material,
    weight: e.weight,
    auto,
    originalColor: e.material.color.clone(),
    originalMetalness: e.material.metalness,
    originalRoughness: e.material.roughness,
  }));
}

function updatePaintUI() {
  const has = state.paintMaterials.length > 0;
  els.paintSection.classList.toggle('disabled', !has);
  els.swatches.style.pointerEvents = has ? '' : 'none';
  if (!has) {
    els.paintNote.textContent = 'У этой модели не найден материал кузова — перекраска недоступна.';
    els.paintNote.classList.remove('hidden');
  } else if (state.paintMaterials.some((p) => p.auto)) {
    els.paintNote.textContent =
      'Материал кузова определён автоматически: ' + state.paintMaterials.map((p) => p.material.name || 'без имени').join(', ');
    els.paintNote.classList.remove('hidden');
  } else {
    els.paintNote.classList.add('hidden');
  }

  for (const b of els.swatches.querySelectorAll('.swatch')) {
    const hex = b.dataset.hex.toLowerCase();
    b.classList.toggle('active', !!state.color && state.color.toLowerCase() === hex);
  }
  for (const b of els.finishRow.querySelectorAll('button')) {
    b.classList.toggle('active', b.dataset.finish === state.finish);
  }
  if (els.arSwatches) {
    for (const b of els.arSwatches.querySelectorAll('.ar-swatch')) {
      const hex = b.dataset.hex.toLowerCase();
      b.classList.toggle('active', !!state.color && state.color.toLowerCase() === hex);
    }
  }
}

function applyPaint() {
  for (const p of state.paintMaterials) {
    const m = p.material;
    if (state.color) m.color.set(state.color);
    else m.color.copy(p.originalColor);

    const finish = FINISHES[state.finish];
    if (finish) {
      m.metalness = finish.metalness;
      m.roughness = finish.roughness;
    } else {
      m.metalness = p.originalMetalness;
      m.roughness = p.originalRoughness;
    }
    m.needsUpdate = true;
  }
}

function setColor(hex, updateInput = true) {
  if (!state.paintMaterials.length) return;
  state.color = hex;
  if (updateInput) els.colorInput.value = hex;
  applyPaint();
  updatePaintUI();
}

function resetPaint() {
  state.color = null;
  state.finish = 'original';
  els.colorInput.value = state.defaultColorHex;
  applyPaint();
  updatePaintUI();
}

function cycleColor() {
  if (!state.paintMaterials.length) return;
  const cur = (state.color || '').toLowerCase();
  let idx = SWATCHES.findIndex((s) => s.hex.toLowerCase() === cur);
  idx = (idx + 1) % SWATCHES.length;
  setColor(SWATCHES[idx].hex);
}

function buildSwatches() {
  for (const s of SWATCHES) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'swatch';
    b.dataset.hex = s.hex;
    b.style.background = s.hex;
    b.title = s.name;
    b.setAttribute('aria-label', 'Цвет: ' + s.name);
    b.addEventListener('click', () => setColor(s.hex));
    els.swatches.appendChild(b);
  }
}
buildSwatches();

function buildArPalette() {
  if (!els.arSwatches) return;
  els.arSwatches.innerHTML = '';
  for (const s of SWATCHES) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'ar-swatch';
    b.dataset.hex = s.hex;
    b.style.background = s.hex;
    b.title = s.name;
    b.setAttribute('aria-label', 'Цвет: ' + s.name);
    b.addEventListener('click', () => setColor(s.hex));
    els.arSwatches.appendChild(b);
  }
}
buildArPalette();

function updateScalePresetUI() {
  for (const container of [els.scalePresets, els.arScales]) {
    if (!container) continue;
    for (const b of container.querySelectorAll('button[data-factor]')) {
      b.classList.toggle('active', Math.abs(Number(b.dataset.factor) - state.scalePreset) < 1e-4);
    }
  }
}

function setScalePreset(factor) {
  state.scalePreset = factor;
  updateScalePresetUI();
  if (state.session && state.placed) {
    carRoot.scale.setScalar(factor);
    if (state.grab.size === 2) initTwoHand();
  }
}

function cycleScalePreset() {
  let idx = SCALE_PRESETS.findIndex((p) => Math.abs(p.factor - state.scalePreset) < 1e-4);
  idx = (idx + 1) % SCALE_PRESETS.length;
  setScalePreset(SCALE_PRESETS[idx].factor);
}

function scaleLimits() {
  const p = state.scalePreset || 1;
  return [Math.max(0.01, p / 3), Math.min(4, p * 3)];
}

function buildScalePresetButtons() {
  for (const [container, cls] of [[els.scalePresets, 'mod-chip'], [els.arScales, 'ar-chip']]) {
    if (!container) continue;
    container.innerHTML = '';
    for (const p of SCALE_PRESETS) {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = cls;
      b.dataset.factor = String(p.factor);
      b.textContent = p.label;
      b.title = 'Масштаб ' + p.label;
      b.addEventListener('click', () => setScalePreset(p.factor));
      container.appendChild(b);
    }
  }
  updateScalePresetUI();
}
buildScalePresetButtons();

function selectEntry(entry) {
  if (state.session) return;
  for (const card of els.modelList.querySelectorAll('.model-card')) {
    card.classList.toggle('active', card.dataset.id === entry.id);
  }
  loadModel(entry);
}

function buildModelList() {
  els.modelList.innerHTML = '';
  for (const entry of state.catalog) {
    const card = document.createElement('button');
    card.type = 'button';
    card.className = 'model-card';
    card.dataset.id = entry.id;
    card.setAttribute('role', 'listitem');

    const img = document.createElement('img');
    img.src = entry.thumbnail || '';
    img.alt = '';
    img.loading = 'lazy';

    const body = document.createElement('div');
    body.className = 'mc-body';
    const name = document.createElement('p');
    name.className = 'mc-name';
    name.textContent = entry.name || entry.id;
    const meta = document.createElement('p');
    meta.className = 'mc-meta';
    meta.textContent = entry.meta || '';
    body.append(name, meta);

    card.append(img, body);
    card.addEventListener('click', () => selectEntry(entry));
    els.modelList.appendChild(card);
  }
}

async function loadModel(entry) {
  if (state.loading) return;
  state.loading = true;
  updateArButton();
  if (state.insecureWarning && state.insecureMessage) showBanner(state.insecureMessage, 'info');
  else hideBanner();
  showLoading('Загрузка модели…');

  try {
    const gltf = await loader.loadAsync(entry.file, (ev) => {
      if (ev && ev.total) {
        const pct = Math.round((ev.loaded / ev.total) * 100);
        els.loadingText.textContent = `Загрузка модели… ${pct}%`;
      }
    });
    disposeCurrentModel();
    if (state.insecureWarning && state.insecureMessage) showBanner(state.insecureMessage, 'info');
    else hideBanner();

    const model = gltf.scene;
    model.name = entry.id || 'car';

    // Wrapper shared by the base car and its tuning parts. All normalisation
    // (yaw, scale, centre/ground offset) happens on the wrapper so mods stay aligned.
    const fit = new THREE.Group();
    fit.name = 'ModelFit';
    if (entry.scale && entry.scale !== 1) fit.scale.setScalar(entry.scale);
    if (entry.modelYaw) fit.rotation.y = THREE.MathUtils.degToRad(entry.modelYaw);
    fit.add(model);
    fit.updateMatrixWorld(true);

    let box = new THREE.Box3().setFromObject(fit);
    if (box.isEmpty()) {
      throw new Error('Модель пустая: в файле нет видимой геометрии.');
    }
    const center = box.getCenter(new THREE.Vector3());
    const size = box.getSize(new THREE.Vector3());

    const officialLength = entry.fitLength || (entry.official && entry.official.length) || 0;
    if (officialLength && size.x > 0.001) {
      fit.scale.multiplyScalar(officialLength / size.x);
      fit.updateMatrixWorld(true);
      box = new THREE.Box3().setFromObject(fit);
      box.getCenter(center);
      box.getSize(size);
    }

    // put the car on the floor, centred around the origin
    fit.position.set(-center.x, -box.min.y, -center.z);
    fit.updateMatrixWorld(true);

    model.traverse((o) => {
      if (!o.isMesh) return;
      o.castShadow = true;
      o.receiveShadow = true;
      const mats = Array.isArray(o.material) ? o.material : [o.material];
      for (const m of mats) {
        if (m && m.isMeshStandardMaterial) {
          m.envMapIntensity = 1.1;
        }
      }
    });

    state.doorNodes = [];
    state.doorsOpen = false;
    model.traverse((o) => {
      if (o.name && Object.prototype.hasOwnProperty.call(DOOR_ANGLES, o.name)) {
        state.doorNodes.push({
          node: o,
          baseY: o.rotation.y,
          targetY: o.rotation.y,
          angle: DOOR_ANGLES[o.name],
        });
      }
    });
    state.hoodNodes = [];
    state.hoodOpen = false;
    state.trunkNodes = [];
    state.trunkOpen = false;
    model.traverse((o) => {
      if (o.name !== 'bonnet' && o.name !== 'boot') return;
      const bucket = o.name === 'bonnet' ? state.hoodNodes : state.trunkNodes;
      bucket.push({
        node: o,
        baseX: o.rotation.x,
        targetX: o.rotation.x,
        angle: PANEL_ANGLES[o.name],
      });
    });
    updateDoorUI();

    state.paintMaterials = findPaintMaterials(model);
    state.color = null;
    state.finish = 'original';
    const first = state.paintMaterials[0];
    state.defaultColorHex = first ? '#' + first.originalColor.getHexString() : '#6d0f16';
    els.colorInput.value = state.defaultColorHex;
    updatePaintUI();
    applyPaint();

    state.fitGroup = fit;
    carRoot.add(fit);
    state.currentModel = model;
    state.currentEntry = entry;
    carRoot.visible = true;

    if (entry.modsManifest) {
      try {
        await attachMods(entry, fit, model);
      } catch (err) {
        console.error('Mods loading failed', err);
        els.modsSection.classList.remove('hidden');
        els.modsList.innerHTML = '';
        els.modsNote.textContent = 'Тюнинг не загрузился: ' + (err && err.message ? err.message : err);
        els.modsNote.classList.remove('hidden');
      }
    }

    /* frame the car for the desktop view */
    const maxDim = Math.max(size.x, size.z, 0.5);
    const dist = Math.max(maxDim * 2.05, 4.2);
    controls.target.set(0, size.y * 0.45, 0);
    camera.position.set(dist * 0.6, size.y * 1.25 + 0.9, dist * 0.78);
    camera.near = Math.max(0.03, maxDim / 400);
    camera.far = Math.max(200, maxDim * 40);
    camera.updateProjectionMatrix();
    controls.update();

    const dims = entry.official
      ? `${entry.official.length.toFixed(3)} × ${entry.official.width.toFixed(3)} × ${entry.official.height.toFixed(3)} м (офиц.)`
      : `${size.x.toFixed(2)} × ${size.z.toFixed(2)} × ${size.y.toFixed(2)} м`;
    els.desktopHint.textContent = `${entry.name || entry.id} · ${dims} · масштаб 1:1 · ЛКМ — вращать · колесо — масштаб · ПКМ — сдвиг`;
  } catch (err) {
    console.error(err);
    showBanner('Не удалось загрузить модель: ' + (err && err.message ? err.message : err));
  } finally {
    state.loading = false;
    hideLoading();
    updateArButton();
  }
}

async function loadCatalog() {
  try {
    const res = await fetch('./catalog.json', { cache: 'no-store' });
    if (!res.ok) throw new Error('HTTP ' + res.status);
    const data = await res.json();
    state.catalog = Array.isArray(data) ? data : data.models || [];
    buildModelList();
    if (state.catalog.length) {
      selectEntry(state.catalog[0]);
    } else {
      showBanner('Каталог моделей пуст — добавьте GLB в папку models и опишите его в catalog.json.', 'info');
    }
  } catch (err) {
    console.error(err);
    showBanner('Не удалось загрузить catalog.json: ' + (err && err.message ? err.message : err));
  }
}

/* ------------------------------------------------------------------ */
/*  WebXR                                                              */
/* ------------------------------------------------------------------ */
function setXrStatus(text, kind) {
  els.xrStatus.textContent = text;
  els.xrStatus.className = 'status ' + (kind ? 'status-' + kind : '');
}

async function initXR() {
  if (!('xr' in navigator)) {
    setXrStatus('WebXR не поддерживается', 'bad');
    if (!window.isSecureContext) {
      state.insecureWarning = true;
      state.insecureMessage =
        'Страница открыта по HTTP — WebXR доступен только в защищённом контексте (HTTPS). ' +
        'Откройте HTTPS-адрес сервера (порт 8443) или http://localhost:8000 через adb reverse.';
      showBanner(state.insecureMessage, 'info');
    }
    updateArButton();
    return;
  }

  if (!window.isSecureContext) {
    state.insecureWarning = true;
    state.insecureMessage =
      'Страница открыта по HTTP — WebXR заблокирован браузером. ' +
      'Откройте HTTPS-адрес сервера (порт 8443) или http://localhost:8000 через adb reverse.';
    setXrStatus('Нужен HTTPS', 'warn');
    showBanner(state.insecureMessage, 'info');
    updateArButton();
    return;
  }

  try {
    const ok = await navigator.xr.isSessionSupported('immersive-ar');
    state.xrSupported = !!ok;
    if (ok) setXrStatus('AR готов', 'ok');
    else setXrStatus('AR недоступен', '');
  } catch (err) {
    console.warn('isSessionSupported failed', err);
    state.xrSupported = false;
    setXrStatus('Ошибка WebXR', 'bad');
  }
  updateArButton();
}

async function requestARSession() {
  const base = {
    optionalFeatures: ['hit-test', 'dom-overlay', 'anchors'],
    domOverlay: { root: els.arOverlay },
  };
  try {
    const session = await navigator.xr.requestSession('immersive-ar', {
      ...base,
      requiredFeatures: ['local-floor'],
    });
    state.floorBased = true;
    return session;
  } catch (err) {
    if (err && err.name === 'NotSupportedError') {
      const session = await navigator.xr.requestSession('immersive-ar', {
        ...base,
        requiredFeatures: [],
      });
      state.floorBased = false;
      return session;
    }
    throw err;
  }
}

function updateArHint(mode) {
  if (mode === 'place') {
    els.arHint.textContent =
      'Наведите контроллер на пол и нажмите курок (Trigger) или кнопку «Поставить здесь», чтобы поставить автомобиль.';
  } else if (mode === 'placed') {
    els.arHint.textContent =
      'Grip — двигать · Grip двумя руками — 3D-вращение · Стик ↔ — поворот · A/X справа — цвет · A/X слева — масштаб · B/Y — выход';
  } else {
    els.arHint.textContent = '';
  }
  if (els.arConfirm) els.arConfirm.hidden = mode !== 'place';
}

function getHeadPosition(target = new THREE.Vector3()) {
  const cam = renderer.xr.isPresenting ? renderer.xr.getCamera() : camera;
  return cam.getWorldPosition(target);
}

function faceCamera() {
  const head = getHeadPosition(new THREE.Vector3());
  const dx = head.x - carRoot.position.x;
  const dz = head.z - carRoot.position.z;
  if (dx * dx + dz * dz > 1e-6) {
    // model forward is +X; turn it towards the viewer
    carRoot.rotation.set(0, Math.atan2(-dz, dx), 0);
  }
}

function placeAt(position) {
  carRoot.position.copy(position);
  carRoot.scale.setScalar(state.scalePreset);
  faceCamera();
  carRoot.visible = true;
  state.placed = true;
  reticle.visible = false;
  updateArHint('placed');
}

function placeInFront() {
  const head = getHeadPosition(new THREE.Vector3());
  const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(
    (renderer.xr.isPresenting ? renderer.xr.getCamera() : camera).getWorldQuaternion(new THREE.Quaternion())
  );
  dir.y = 0;
  if (dir.lengthSq() < 1e-5) dir.set(0, 0, -1);
  dir.normalize();
  const floorY = state.floorBased ? 0 : head.y - 1.5;
  placeAt(new THREE.Vector3(head.x + dir.x * 2.5, floorY, head.z + dir.z * 2.5));
}

function onSessionSelect() {
  if (!state.session || state.placed) return;
  if (state.usingHitTest && reticle.visible) {
    placeAt(reticle.position.clone());
  }
}

async function enterAR() {
  if (!state.currentModel || state.session) return;
  els.arButton.disabled = true;
  els.arButton.textContent = 'Запуск AR…';

  try {
    const session = await requestARSession();
    state.session = session;

    state.savedRoot = {
      position: carRoot.position.clone(),
      rotationY: carRoot.rotation.y,
      scale: carRoot.scale.x,
    };

    carRoot.position.set(0, 0, 0);
    carRoot.rotation.set(0, 0, 0);
    carRoot.scale.setScalar(1);
    carRoot.visible = false;

    state.placed = false;
    state.sawHit = false;
    state.usingHitTest = false;
    state.hitTestSource = null;
    state.refSpace = null;
    state.grab.clear();
    state.twoHand = null;
    state.buttonPrev.clear();
    reticle.visible = false;

    controls.enabled = false;
    ground.visible = false;
    grid.visible = false;
    keyLight.castShadow = false; // no real ground to receive it in passthrough
    els.desktopHint.style.opacity = '0';
    els.arOverlay.hidden = false;
    updateArHint('place');
    setLasersVisible(true);

    session.addEventListener('end', onSessionEnd);
    session.addEventListener('selectstart', onSessionSelect);

    renderer.xr.setReferenceSpaceType(state.floorBased ? 'local-floor' : 'local');
    await renderer.xr.setSession(session);

    const spaceType = state.floorBased ? 'local-floor' : 'local';
    state.refSpace = await session.requestReferenceSpace(spaceType).catch(() => null);

    const features = session.enabledFeatures ? [...session.enabledFeatures] : [];
    if (state.refSpace && features.includes('hit-test')) {
      try {
        const viewerSpace = await session.requestReferenceSpace('viewer');
        state.hitTestSource = await session.requestHitTestSource({ space: viewerSpace });
        state.usingHitTest = !!state.hitTestSource;
      } catch (err) {
        console.warn('Hit test unavailable', err);
        state.usingHitTest = false;
      }
    }

    if (state.usingHitTest) {
      state.autoPlaceTimer = window.setTimeout(() => {
        if (state.session && !state.placed && !state.sawHit) {
          placeInFront();
        }
      }, 6000);
    }
    els.arButton.textContent = 'В AR';
  } catch (err) {
    console.error('AR session failed', err);
    state.session = null;
    state.savedRoot = null;
    carRoot.visible = true;
    controls.enabled = true;
    ground.visible = true;
    grid.visible = true;
    keyLight.castShadow = true;
    els.desktopHint.style.opacity = '';
    els.arOverlay.hidden = true;
    if (els.arConfirm) els.arConfirm.hidden = true;
    setLasersVisible(false);
    const msg = err && err.message ? err.message : String(err);
    showBanner('Не удалось запустить AR: ' + msg + '. Убедитесь, что страница открыта в Quest Browser по HTTPS и активирован WebXR.', 'error');
    updateArButton();
  }
}

async function endSession() {
  if (state.session) {
    try {
      await state.session.end();
    } catch (err) {
      console.warn('session.end failed', err);
    }
  }
}

function onSessionEnd() {
  if (!state.session) return;
  window.clearTimeout(state.autoPlaceTimer);
  try {
    if (state.hitTestSource) state.hitTestSource.cancel();
  } catch (err) {
    /* ignore */
  }

  state.session = null;
  state.hitTestSource = null;
  state.refSpace = null;
  state.usingHitTest = false;
  state.placed = false;
  state.sawHit = false;
  state.grab.clear();
  state.twoHand = null;
  state.buttonPrev.clear();
  reticle.visible = false;

  els.arOverlay.hidden = true;
  if (els.arConfirm) els.arConfirm.hidden = true;
  ground.visible = true;
  grid.visible = true;
  keyLight.castShadow = true;
  els.desktopHint.style.opacity = '';
  controls.enabled = true;
  setLasersVisible(false);

  if (state.savedRoot) {
    carRoot.position.copy(state.savedRoot.position);
    carRoot.rotation.set(0, state.savedRoot.rotationY, 0);
    carRoot.scale.setScalar(state.savedRoot.scale);
    state.savedRoot = null;
  }
  carRoot.visible = true;

  updateArButton();
}

/* ---- grab / two-hand manipulation ---- */
function onSqueezeStart(controller) {
  if (!state.session || !state.placed) return;
  const p = controllerWorldPos(controller, new THREE.Vector3());
  state.grab.set(controller.uuid, {
    controller,
    offset: p.clone().sub(carRoot.position),
  });
  if (state.grab.size === 2) initTwoHand();
}

function onSqueezeEnd(controller) {
  state.grab.delete(controller.uuid);
  state.twoHand = null;
  if (state.grab.size === 1) {
    const g = [...state.grab.values()][0];
    g.offset.copy(controllerWorldPos(g.controller, new THREE.Vector3()).sub(carRoot.position));
  }
}

function orderedGrabEntries() {
  // Use a fixed left -> right order for the two-hand frame.  Without this the
  // frame's X axis would flip depending on which squeeze event happened first,
  // reversing pitch/roll while yaw stayed the same.
  const rank = (g) => {
    const h = g.controller.userData && g.controller.userData.handedness;
    return h === 'left' ? 0 : h === 'right' ? 1 : 2;
  };
  return [...state.grab.values()].sort((a, b) => rank(a) - rank(b));
}

function initTwoHand() {
  if (state.grab.size !== 2) {
    state.twoHand = null;
    return;
  }
  const [a, b] = orderedGrabEntries();
  const p0 = controllerWorldPos(a.controller, new THREE.Vector3());
  const p1 = controllerWorldPos(b.controller, new THREE.Vector3());
  const q0 = controllerWorldQuat(a.controller, new THREE.Quaternion());
  const q1 = controllerWorldQuat(b.controller, new THREE.Quaternion());
  state.twoHand = {
    frame: makeTwoHandFrame(p0, p1, q0, q1),
    position: carRoot.position.clone(),
    quaternion: carRoot.quaternion.clone(),
    scale: carRoot.scale.clone(),
  };
}

function updateGrab(dt) {
  if (!state.placed) return;
  if (state.grab.size === 2 && state.twoHand) {
    const [a, b] = orderedGrabEntries();
    const p0 = controllerWorldPos(a.controller, new THREE.Vector3());
    const p1 = controllerWorldPos(b.controller, new THREE.Vector3());
    const q0 = controllerWorldQuat(a.controller, new THREE.Quaternion());
    const q1 = controllerWorldQuat(b.controller, new THREE.Quaternion());
    const base = state.twoHand;
    const frame = makeTwoHandFrame(p0, p1, q0, q1);
    const delta = new THREE.Matrix4().multiplyMatrices(frame, base.frame.clone().invert());
    const baseMatrix = new THREE.Matrix4().compose(base.position, base.quaternion, base.scale);
    const result = new THREE.Matrix4().multiplyMatrices(delta, baseMatrix);
    const outPosition = new THREE.Vector3();
    const outQuaternion = new THREE.Quaternion();
    const outScale = new THREE.Vector3();
    result.decompose(outPosition, outQuaternion, outScale);
    carRoot.position.copy(outPosition);
    carRoot.quaternion.copy(outQuaternion);
    // Scale is only changed via presets; keep the grabbed scale intact.
    carRoot.scale.copy(base.scale);
  } else if (state.grab.size === 1) {
    const g = [...state.grab.values()][0];
    const p = controllerWorldPos(g.controller, new THREE.Vector3());
    carRoot.position.copy(p).sub(g.offset);
  }
}

function resetXRTransform() {
  if (!state.placed) return;
  carRoot.scale.setScalar(state.scalePreset);
  faceCamera();
  if (state.grab.size === 2) initTwoHand();
}

function updateXR(frame, dt, time) {
  /* placement reticle */
  if (state.usingHitTest && state.hitTestSource && state.refSpace && !state.placed) {
    const results = frame.getHitTestResults(state.hitTestSource);
    if (results.length > 0) {
      const pose = results[0].getPose(state.refSpace);
      if (pose) {
        state.sawHit = true;
        const m = new THREE.Matrix4().fromArray(pose.transform.matrix);
        reticle.position.setFromMatrixPosition(m);
        reticle.visible = true;
        const pulse = 1 + Math.sin(time * 0.004) * 0.07;
        reticle.scale.setScalar(pulse);
      }
    } else {
      reticle.visible = false;
    }
  }

  if (!state.usingHitTest && !state.placed) {
    placeInFront();
  }

  /* controls */
  for (const c of state.controllers) {
    const gp = c.gamepad;
    if (!gp) continue;

    /* thumbstick: rotate (scale is preset-only to avoid accidental zooming) */
    if (state.placed && gp.axes && gp.axes.length >= 4) {
      const ax = gp.axes[2] || 0;
      if (Math.abs(ax) > 0.15) carRoot.rotation.y -= ax * 1.8 * dt;
    }

    /* button edges: A/X colour, B/Y exit, stick click reset */
    const pressed = (i) => !!(gp.buttons && gp.buttons[i] && gp.buttons[i].pressed);
    const prev = state.buttonPrev.get(c.uuid) || {};
    const b3 = pressed(3);
    const b4 = pressed(4);
    const b5 = pressed(5);
    if (b4 && !prev[4]) {
      if (c.userData.handedness === 'left') cycleScalePreset();
      else cycleColor();
    }
    if (b5 && !prev[5]) endSession();
    if (b3 && !prev[3]) resetXRTransform();
    state.buttonPrev.set(c.uuid, { 3: b3, 4: b4, 5: b5 });
  }

  updateGrab(dt);
}

/* ------------------------------------------------------------------ */
/*  UI events                                                          */
/* ------------------------------------------------------------------ */
els.colorInput.addEventListener('input', () => setColor(els.colorInput.value, false));
els.paintReset.addEventListener('click', resetPaint);
els.finishRow.addEventListener('click', (ev) => {
  const btn = ev.target.closest('button[data-finish]');
  if (!btn) return;
  state.finish = btn.dataset.finish;
  applyPaint();
  updatePaintUI();
});
els.arButton.addEventListener('click', enterAR);
els.arExit.addEventListener('click', endSession);
if (els.doorToggle) els.doorToggle.addEventListener('click', toggleDoors);
if (els.hoodToggle) els.hoodToggle.addEventListener('click', toggleHood);
if (els.trunkToggle) els.trunkToggle.addEventListener('click', toggleTrunk);
if (els.arDoorToggle) els.arDoorToggle.addEventListener('click', toggleDoors);
if (els.arHoodToggle) els.arHoodToggle.addEventListener('click', toggleHood);
if (els.arTrunkToggle) els.arTrunkToggle.addEventListener('click', toggleTrunk);
if (els.arPaintReset) els.arPaintReset.addEventListener('click', resetPaint);
if (els.arConfirm) {
  els.arConfirm.addEventListener('click', () => {
    if (!state.session || state.placed) return;
    if (state.usingHitTest && reticle.visible) placeAt(reticle.position.clone());
    else placeInFront();
  });
}

window.addEventListener('keydown', (ev) => {
  if (ev.key === 'Escape' && state.session) endSession();
});

/* ------------------------------------------------------------------ */
/*  Resize + render loop                                               */
/* ------------------------------------------------------------------ */
function resize() {
  if (renderer.xr.isPresenting) return;
  const w = els.viewport.clientWidth;
  const h = els.viewport.clientHeight;
  if (!w || !h) return;
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
}
window.addEventListener('resize', resize);
if (typeof ResizeObserver !== 'undefined') {
  new ResizeObserver(resize).observe(els.viewport);
}
resize();

const clock = new THREE.Clock();

function onFrame(time, frame) {
  const dt = Math.min(clock.getDelta(), 0.05);
  if (renderer.xr.isPresenting) {
    if (frame) updateXR(frame, dt, time);
  } else {
    controls.update();
  }
  updateDoors(dt);
  updatePanels(dt);
  renderer.render(scene, camera);
}
renderer.setAnimationLoop(onFrame);

/* ------------------------------------------------------------------ */
/*  Boot                                                               */
/* ------------------------------------------------------------------ */
loadCatalog();
initXR();

/* debug handle (used by local automated tests) */
window.__mr = {
  state, scene, camera, renderer, carRoot, controls, loadModel, setColor,
  setDoors, setHood, setTrunk, toggleHood, toggleTrunk, makeTwoHandFrame,
  initTwoHand, updateGrab,
};
