// Christmas Wonderland — three.js backdrop.
//
// One scene runs behind the whole Flutter app. Flutter drives it with
// `window.wonderland.setMode(<mode>)`, `burst()` and `setPaused(bool)`
// (WebView: runJavaScript, Web: iframe postMessage). The scene reports
// `ready` / `error` back through the `WonderlandBridge` JS channel (mobile)
// or `parent.postMessage` (web), so Flutter can fade it in or keep its
// painted fallback.

import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

const params = new URLSearchParams(location.search);
const REDUCED = params.get('reduced') === '1';
let lowQuality = params.get('quality') === 'low' || REDUCED;

function notify(type, detail) {
  try {
    if (window.WonderlandBridge && window.WonderlandBridge.postMessage) {
      window.WonderlandBridge.postMessage(JSON.stringify({ type, detail }));
    }
  } catch (_) { /* channel missing */ }
  try {
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ source: 'wonderland', type, detail }, '*');
    }
  } catch (_) { /* cross-origin parent */ }
}

// ---------------------------------------------------------------- helpers
const rand = (a, b) => a + Math.random() * (b - a);
const damp = (current, target, lambda, dt) =>
  current + (target - current) * (1 - Math.exp(-lambda * dt));

function glowTexture(inner = 'rgba(255,255,255,1)', outer = 'rgba(255,255,255,0)') {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const g = c.getContext('2d');
  const grd = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  grd.addColorStop(0, inner);
  grd.addColorStop(0.25, inner.replace(/[\d.]+\)$/, '0.55)'));
  grd.addColorStop(1, outer);
  g.fillStyle = grd;
  g.fillRect(0, 0, 128, 128);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function glowSprite(color, size, opacity = 1) {
  const mat = new THREE.SpriteMaterial({
    map: GLOW,
    color,
    transparent: true,
    opacity,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    fog: false,
  });
  const s = new THREE.Sprite(mat);
  s.scale.setScalar(size);
  return s;
}

// Gentle rolling hills, flattened around the village square.
function groundHeight(x, z) {
  const r = Math.sqrt(x * x + z * z);
  const flat = THREE.MathUtils.smoothstep(r, 10, 26);
  const h =
    Math.sin(x * 0.045) * 2.6 +
    Math.cos(z * 0.05 + 1.3) * 2.2 +
    Math.sin((x + z) * 0.11) * 0.8 +
    Math.cos(x * 0.21 - z * 0.17) * 0.35;
  return h * flat - 0.2;
}

// ---------------------------------------------------------------- renderer
let renderer;
try {
  renderer = new THREE.WebGLRenderer({
    antialias: !lowQuality,
    alpha: false,
    powerPreference: 'high-performance',
  });
} catch (e) {
  notify('error', 'webgl-unavailable');
  throw e;
}

const MAX_DPR = lowQuality ? 1 : 1.75;
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, MAX_DPR));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.0;
renderer.setClearColor(0x050b18, 1);
document.body.appendChild(renderer.domElement);

const scene = new THREE.Scene();
scene.fog = new THREE.FogExp2(0x0c1a30, 0.018);

const camera = new THREE.PerspectiveCamera(55, window.innerWidth / window.innerHeight, 0.1, 600);
camera.position.set(0, 6, 26);

const GLOW = glowTexture();
const timer = new THREE.Timer();
timer.connect(document);

// ---------------------------------------------------------------- sky
const sky = new THREE.Mesh(
  new THREE.SphereGeometry(300, 32, 16),
  new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: { uWarm: { value: 0 } },
    vertexShader: /* glsl */ `
      varying vec3 vPos;
      void main() {
        vPos = normalize(position);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }`,
    fragmentShader: /* glsl */ `
      uniform float uWarm;
      varying vec3 vPos;
      void main() {
        float h = clamp(vPos.y, -0.2, 1.0);
        vec3 zenith  = vec3(0.012, 0.025, 0.07);
        vec3 mid     = vec3(0.04, 0.08, 0.2);
        vec3 horizon = mix(vec3(0.13, 0.17, 0.33), vec3(0.32, 0.16, 0.22), uWarm);
        vec3 col = mix(horizon, mid, smoothstep(-0.05, 0.25, h));
        col = mix(col, zenith, smoothstep(0.25, 0.9, h));
        gl_FragColor = vec4(col, 1.0);
      }`,
  }),
);
scene.add(sky);

// Stars: twinkling points on the upper hemisphere.
const STAR_COUNT = lowQuality ? 700 : 1600;
const starGeo = new THREE.BufferGeometry();
{
  const pos = new Float32Array(STAR_COUNT * 3);
  const seed = new Float32Array(STAR_COUNT);
  for (let i = 0; i < STAR_COUNT; i++) {
    const theta = Math.random() * Math.PI * 2;
    const phi = Math.acos(rand(0.08, 1));
    const r = 260;
    pos[i * 3] = r * Math.sin(phi) * Math.cos(theta);
    pos[i * 3 + 1] = r * Math.cos(phi);
    pos[i * 3 + 2] = r * Math.sin(phi) * Math.sin(theta);
    seed[i] = Math.random();
  }
  starGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  starGeo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 1));
}
const starMat = new THREE.ShaderMaterial({
  transparent: true,
  depthWrite: false,
  fog: false,
  blending: THREE.AdditiveBlending,
  uniforms: { uTime: { value: 0 }, uPixelRatio: { value: renderer.getPixelRatio() } },
  vertexShader: /* glsl */ `
    attribute float aSeed;
    uniform float uTime;
    uniform float uPixelRatio;
    varying float vAlpha;
    void main() {
      vAlpha = 0.35 + 0.65 * (0.5 + 0.5 * sin(uTime * (0.8 + aSeed * 2.5) + aSeed * 40.0));
      gl_PointSize = (1.0 + aSeed * 2.4) * uPixelRatio;
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }`,
  fragmentShader: /* glsl */ `
    varying float vAlpha;
    void main() {
      float d = length(gl_PointCoord - 0.5);
      float a = smoothstep(0.5, 0.0, d) * vAlpha;
      gl_FragColor = vec4(vec3(0.95, 0.97, 1.0), a);
    }`,
});
scene.add(new THREE.Points(starGeo, starMat));

// Moon with halo.
const moon = new THREE.Group();
moon.add(new THREE.Mesh(
  new THREE.SphereGeometry(6, 32, 16),
  new THREE.MeshBasicMaterial({ color: 0xfdf6e3, fog: false }),
));
moon.add(glowSprite(0xbfd4ff, 46, 0.55));
moon.position.set(-90, 95, -170);
scene.add(moon);

// ---------------------------------------------------------------- aurora
const auroraUniforms = { uTime: { value: 0 }, uIntensity: { value: 0.7 } };
const aurora = new THREE.Group();
[
  { y: 40, z: -150, w: 260, h: 55, hue: 0.0, bend: 40 },
  { y: 50, z: -175, w: 300, h: 70, hue: 0.45, bend: 55 },
  { y: 34, z: -130, w: 220, h: 40, hue: 0.8, bend: 30 },
].forEach((cfg, idx) => {
  const geo = new THREE.PlaneGeometry(cfg.w, cfg.h, 160, 1);
  const p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i);
    p.setZ(i, -Math.cos((x / cfg.w) * Math.PI) * cfg.bend + Math.sin(x * 0.03) * 10);
  }
  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending,
    fog: false,
    uniforms: { ...auroraUniforms, uHue: { value: cfg.hue }, uSeed: { value: idx * 13.7 } },
    vertexShader: /* glsl */ `
      uniform float uTime;
      uniform float uSeed;
      varying vec2 vUv;
      void main() {
        vUv = uv;
        vec3 p = position;
        p.y += sin(p.x * 0.04 + uTime * 0.35 + uSeed) * 4.0;
        p.z += sin(p.x * 0.02 + uTime * 0.2 + uSeed) * 6.0;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0);
      }`,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform float uIntensity;
      uniform float uHue;
      uniform float uSeed;
      varying vec2 vUv;
      float hash(float n) { return fract(sin(n) * 43758.5453); }
      float noise(float x) {
        float i = floor(x); float f = fract(x);
        return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
      }
      void main() {
        float x = vUv.x * 60.0 + uSeed;
        float streak = noise(x + uTime * 0.6) * 0.6 + noise(x * 2.7 - uTime * 0.9) * 0.4;
        streak = pow(streak, 2.2);
        float vertical = smoothstep(0.0, 0.25, vUv.y) * (1.0 - smoothstep(0.35, 1.0, vUv.y));
        float edges = smoothstep(0.0, 0.12, vUv.x) * (1.0 - smoothstep(0.88, 1.0, vUv.x));
        vec3 green = vec3(0.15, 1.0, 0.55);
        vec3 teal  = vec3(0.1, 0.75, 0.95);
        vec3 pink  = vec3(0.85, 0.3, 0.9);
        vec3 col = mix(green, teal, uHue);
        col = mix(col, pink, smoothstep(0.55, 1.0, vUv.y) * 0.8);
        float a = streak * vertical * edges * uIntensity * 0.95;
        gl_FragColor = vec4(col * a, a);
      }`,
  });
  // Share time/intensity uniforms so one update drives all ribbons.
  mat.uniforms.uTime = auroraUniforms.uTime;
  mat.uniforms.uIntensity = auroraUniforms.uIntensity;
  const mesh = new THREE.Mesh(geo, mat);
  mesh.position.set(0, cfg.y, cfg.z);
  aurora.add(mesh);
});
scene.add(aurora);

// ---------------------------------------------------------------- lights
const hemi = new THREE.HemisphereLight(0x9fbcff, 0x1a2140, 0.9);
scene.add(hemi);
const moonLight = new THREE.DirectionalLight(0xb9ccff, 1.1);
moonLight.position.set(-40, 60, 20);
scene.add(moonLight);
const treeLight = new THREE.PointLight(0xffb347, 30, 30, 1.6);
treeLight.position.set(0, 5, 3);
scene.add(treeLight);

// ---------------------------------------------------------------- ground
{
  const seg = lowQuality ? 80 : 140;
  const geo = new THREE.PlaneGeometry(420, 420, seg, seg);
  geo.rotateX(-Math.PI / 2);
  const p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) {
    p.setY(i, groundHeight(p.getX(i), p.getZ(i)));
  }
  geo.computeVertexNormals();
  const ground = new THREE.Mesh(
    geo,
    new THREE.MeshStandardMaterial({ color: 0xdfe9ff, roughness: 0.92, metalness: 0 }),
  );
  scene.add(ground);

  // Frozen pond with a glossy surface.
  const pond = new THREE.Mesh(
    new THREE.CircleGeometry(5.5, 48),
    new THREE.MeshStandardMaterial({ color: 0x7fa8d9, roughness: 0.15, metalness: 0.4 }),
  );
  pond.rotation.x = -Math.PI / 2;
  pond.position.set(-12, -0.12, 8);
  scene.add(pond);
}

// ---------------------------------------------------------------- forest
{
  const tier = (r, h, y) => {
    const g = new THREE.ConeGeometry(r, h, 7);
    g.translate(0, y, 0);
    return g;
  };
  const trunk = new THREE.CylinderGeometry(0.18, 0.25, 0.9, 6);
  trunk.translate(0, 0.45, 0);
  const pine = mergeGeometries([tier(1.3, 2.0, 1.6), tier(1.0, 1.7, 2.5), tier(0.7, 1.4, 3.3)]);
  const caps = mergeGeometries([tier(0.75, 0.6, 2.95), tier(0.45, 0.5, 3.85)]);

  const count = lowQuality ? 110 : 220;
  const pineMesh = new THREE.InstancedMesh(
    pine,
    new THREE.MeshStandardMaterial({ color: 0x1d5a43, roughness: 0.8, flatShading: true }),
    count,
  );
  const capMesh = new THREE.InstancedMesh(
    caps,
    new THREE.MeshStandardMaterial({ color: 0xf4f8ff, roughness: 0.9, flatShading: true }),
    count,
  );
  const trunkMesh = new THREE.InstancedMesh(
    trunk,
    new THREE.MeshStandardMaterial({ color: 0x4a3326, roughness: 1 }),
    count,
  );
  const m = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const s = new THREE.Vector3();
  const v = new THREE.Vector3();
  const tint = new THREE.Color();
  let placed = 0;
  while (placed < count) {
    const angle = Math.random() * Math.PI * 2;
    const r = rand(17, 110);
    const x = Math.cos(angle) * r;
    const z = Math.sin(angle) * r;
    // Keep a clear view corridor toward the camera.
    if (z > 0 && Math.abs(x) < 14 && r < 45) continue;
    // ...and one behind the tree for the deck's view of the aurora.
    if (z < 0 && Math.abs(x) < 10 && r < 42) continue;
    const scale = rand(0.8, 2.2) * (r > 60 ? 1.4 : 1);
    v.set(x, groundHeight(x, z) - 0.1, z);
    q.setFromAxisAngle(new THREE.Vector3(0, 1, 0), Math.random() * Math.PI);
    s.setScalar(scale);
    m.compose(v, q, s);
    pineMesh.setMatrixAt(placed, m);
    capMesh.setMatrixAt(placed, m);
    trunkMesh.setMatrixAt(placed, m);
    pineMesh.setColorAt(placed, tint.setHSL(0.42 + rand(-0.03, 0.03), 0.5, rand(0.16, 0.26)));
    placed++;
  }
  scene.add(pineMesh, capMesh, trunkMesh);
}

// ---------------------------------------------------------------- cottages
const windowGlows = [];
function cottage(x, z, rotY, bodyColor, roofColor) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(
    new THREE.BoxGeometry(3, 2.2, 2.6),
    new THREE.MeshStandardMaterial({ color: bodyColor, roughness: 0.85 }),
  );
  body.position.y = 1.1;
  const roof = new THREE.Mesh(
    new THREE.ConeGeometry(2.6, 1.6, 4),
    new THREE.MeshStandardMaterial({ color: roofColor, roughness: 0.7, flatShading: true }),
  );
  roof.position.y = 3;
  roof.rotation.y = Math.PI / 4;
  roof.scale.set(1.15, 1, 1);
  const snowRoof = new THREE.Mesh(
    new THREE.ConeGeometry(2.7, 0.55, 4),
    new THREE.MeshStandardMaterial({ color: 0xf8fbff, roughness: 0.9, flatShading: true }),
  );
  snowRoof.position.y = 3.6;
  snowRoof.rotation.y = Math.PI / 4;
  snowRoof.scale.set(1.15, 1, 1);
  const chimney = new THREE.Mesh(
    new THREE.BoxGeometry(0.45, 1.1, 0.45),
    new THREE.MeshStandardMaterial({ color: 0x6b3a2a }),
  );
  chimney.position.set(0.8, 3.5, -0.4);
  const winMat = new THREE.MeshBasicMaterial({ color: 0xffc65c });
  const door = new THREE.Mesh(new THREE.PlaneGeometry(0.6, 1.0), new THREE.MeshBasicMaterial({ color: 0x5a2c1a }));
  door.position.set(0, 0.5, 1.31);
  g.add(body, roof, snowRoof, chimney, door);
  [-0.9, 0.9].forEach((wx) => {
    const w = new THREE.Mesh(new THREE.PlaneGeometry(0.55, 0.55), winMat);
    w.position.set(wx, 1.35, 1.31);
    g.add(w);
    const glow = glowSprite(0xffa940, 2.2, 0.55);
    glow.position.set(wx, 1.35, 1.5);
    g.add(glow);
    windowGlows.push({ sprite: glow, phase: Math.random() * 10 });
  });
  g.position.set(x, groundHeight(x, z), z);
  g.rotation.y = rotY;
  scene.add(g);
  return chimney.getWorldPosition(new THREE.Vector3()).add(new THREE.Vector3(0, 0.6, 0));
}
const chimneyTops = [
  cottage(-11, -6, 0.6, 0x8c3b2e, 0x3a1f1a),
  cottage(11, -7, -0.5, 0x2f5d50, 0x5b1d1d),
  cottage(-17, 3, 1.1, 0x7a5a3c, 0x23324a),
  cottage(17, 2, -1.2, 0x9e4a3a, 0x2a2a3a),
  cottage(-5, -17, 0.15, 0x56607a, 0x6b1f1f),
  cottage(6, -18, -0.2, 0x7b3f5c, 0x1f3a2e),
];

// Chimney smoke — soft rising puffs.
const smoke = [];
{
  const mat = new THREE.SpriteMaterial({
    map: GLOW, color: 0xb8c4d8, transparent: true, opacity: 0.0, depthWrite: false, fog: true,
  });
  chimneyTops.forEach((top) => {
    for (let i = 0; i < (lowQuality ? 3 : 6); i++) {
      const sp = new THREE.Sprite(mat.clone());
      scene.add(sp);
      smoke.push({ sprite: sp, base: top.clone(), t: Math.random() });
    }
  });
}

// ---------------------------------------------------------------- village tree
const tree = new THREE.Group();
const treeLights = [];
let starTop;
let starGlow;
{
  const green = new THREE.MeshStandardMaterial({ color: 0x17573f, roughness: 0.75, flatShading: true });
  const snow = new THREE.MeshStandardMaterial({ color: 0xf2f7ff, roughness: 0.9, flatShading: true });
  const tiers = [
    [3.6, 3.4, 2.4], [3.0, 3.0, 4.2], [2.4, 2.7, 5.8], [1.8, 2.3, 7.2], [1.15, 1.9, 8.4],
  ];
  tiers.forEach(([r, h, y]) => {
    const c = new THREE.Mesh(new THREE.ConeGeometry(r, h, 9), green);
    c.position.y = y;
    tree.add(c);
    const sc = new THREE.Mesh(new THREE.ConeGeometry(r * 0.55, h * 0.28, 9), snow);
    sc.position.y = y + h * 0.36;
    tree.add(sc);
  });
  const trunk = new THREE.Mesh(
    new THREE.CylinderGeometry(0.45, 0.6, 1.4, 8),
    new THREE.MeshStandardMaterial({ color: 0x4a3326 }),
  );
  trunk.position.y = 0.6;
  tree.add(trunk);

  // Spiral garland of instanced bulbs with per-instance twinkling colours.
  const BULBS = 150;
  const bulbMesh = new THREE.InstancedMesh(
    new THREE.SphereGeometry(0.12, 8, 6),
    new THREE.MeshBasicMaterial({ color: 0xffffff }),
    BULBS,
  );
  const palette = [0xff3b3b, 0xffd54f, 0x4cff8a, 0x5ab8ff, 0xff7ad9, 0xffffff].map((c) => new THREE.Color(c));
  const m = new THREE.Matrix4();
  for (let i = 0; i < BULBS; i++) {
    const t = i / BULBS;
    const y = 1.3 + t * 8.0;
    const radius = (1 - t) * 3.4 + 0.25;
    const a = t * Math.PI * 2 * 7;
    m.makeTranslation(Math.cos(a) * radius, y, Math.sin(a) * radius);
    bulbMesh.setMatrixAt(i, m);
    const base = palette[i % palette.length];
    bulbMesh.setColorAt(i, base);
    treeLights.push({ base, phase: Math.random() * Math.PI * 2, speed: rand(1.5, 4) });
  }
  tree.add(bulbMesh);
  tree.userData.bulbs = bulbMesh;

  // Baubles.
  const baubleColors = [0xc62828, 0xffd54f, 0x1e88e5, 0xe0e0e0, 0x8e24aa];
  for (let i = 0; i < 26; i++) {
    const t = Math.random() * 0.85;
    const y = 1.6 + t * 7.2;
    const radius = (1 - t) * 3.3 + 0.35;
    const a = Math.random() * Math.PI * 2;
    const b = new THREE.Mesh(
      new THREE.SphereGeometry(0.22, 16, 12),
      new THREE.MeshStandardMaterial({
        color: baubleColors[i % baubleColors.length], metalness: 0.75, roughness: 0.2,
      }),
    );
    b.position.set(Math.cos(a) * radius, y, Math.sin(a) * radius);
    tree.add(b);
  }

  // Five-pointed star topper.
  const shape = new THREE.Shape();
  for (let i = 0; i < 10; i++) {
    const r = i % 2 === 0 ? 0.85 : 0.36;
    const a = (i / 10) * Math.PI * 2 + Math.PI / 2;
    const px = Math.cos(a) * r;
    const py = Math.sin(a) * r;
    if (i === 0) shape.moveTo(px, py); else shape.lineTo(px, py);
  }
  shape.closePath();
  const starGeoTop = new THREE.ExtrudeGeometry(shape, { depth: 0.22, bevelEnabled: true, bevelSize: 0.05, bevelThickness: 0.05, bevelSegments: 1 });
  starGeoTop.center();
  starTop = new THREE.Mesh(
    starGeoTop,
    new THREE.MeshStandardMaterial({ color: 0xffd54f, emissive: 0xffb300, emissiveIntensity: 1.4, metalness: 0.6, roughness: 0.3 }),
  );
  starTop.position.y = 9.75;
  tree.add(starTop);
  starGlow = glowSprite(0xffd27a, 6, 0.9);
  starGlow.position.y = 9.75;
  tree.add(starGlow);
  const baseGlow = glowSprite(0xff9d3d, 16, 0.22);
  baseGlow.position.y = 3;
  tree.add(baseGlow);
}
tree.position.set(0, groundHeight(0, 0), 0);
scene.add(tree);

// Presents under the tree.
{
  const colors = [[0xc62828, 0xffd54f], [0x1b5e20, 0xffffff], [0x1565c0, 0xffd54f], [0xffd54f, 0xc62828], [0x6a1b9a, 0x80deea], [0xffffff, 0xc62828]];
  for (let i = 0; i < 9; i++) {
    const [bc, rc] = colors[i % colors.length];
    const w = rand(0.7, 1.3);
    const h = rand(0.5, 1.0);
    const g = new THREE.Group();
    g.add(new THREE.Mesh(new THREE.BoxGeometry(w, h, w), new THREE.MeshStandardMaterial({ color: bc, roughness: 0.5 })));
    const rib = new THREE.MeshStandardMaterial({ color: rc, roughness: 0.35, metalness: 0.3 });
    const r1 = new THREE.Mesh(new THREE.BoxGeometry(w * 1.02, h * 1.02, 0.12), rib);
    const r2 = new THREE.Mesh(new THREE.BoxGeometry(0.12, h * 1.02, w * 1.02), rib);
    const bow = new THREE.Mesh(new THREE.TorusGeometry(0.16, 0.05, 6, 12), rib);
    bow.position.y = h / 2 + 0.08;
    g.add(r1, r2, bow);
    const a = (i / 9) * Math.PI * 2 + rand(-0.2, 0.2);
    const r = rand(3.2, 4.6);
    g.position.set(Math.cos(a) * r, h / 2 - 0.15, Math.sin(a) * r);
    g.rotation.y = Math.random() * Math.PI;
    scene.add(g);
  }
}

// Floating glass ornaments orbiting the tree.
const floaters = [];
{
  const colors = [0xff5252, 0xffd54f, 0x69f0ae, 0x40c4ff, 0xea80fc, 0xffffff];
  for (let i = 0; i < 14; i++) {
    const g = new THREE.Group();
    const col = colors[i % colors.length];
    g.add(new THREE.Mesh(
      new THREE.SphereGeometry(0.42, 24, 16),
      new THREE.MeshStandardMaterial({ color: col, metalness: 0.65, roughness: 0.15, emissive: col, emissiveIntensity: 0.25 }),
    ));
    const cap = new THREE.Mesh(
      new THREE.CylinderGeometry(0.1, 0.12, 0.16, 10),
      new THREE.MeshStandardMaterial({ color: 0xd4af37, metalness: 0.9, roughness: 0.3 }),
    );
    cap.position.y = 0.46;
    g.add(cap);
    g.add(glowSprite(col, 2.2, 0.35));
    scene.add(g);
    floaters.push({
      group: g,
      angle: (i / 14) * Math.PI * 2,
      radius: rand(6.5, 10),
      height: rand(3, 10),
      speed: rand(0.08, 0.18) * (i % 2 ? 1 : -1),
      bob: Math.random() * 10,
    });
  }
}

// ---------------------------------------------------------------- snow
const SNOW_MAX = lowQuality ? 1400 : 3200;
const snowGeo = new THREE.BufferGeometry();
{
  const pos = new Float32Array(SNOW_MAX * 3);
  const seed = new Float32Array(SNOW_MAX);
  for (let i = 0; i < SNOW_MAX; i++) {
    pos[i * 3] = rand(-45, 45);
    pos[i * 3 + 1] = rand(0, 40);
    pos[i * 3 + 2] = rand(-45, 45);
    seed[i] = Math.random();
  }
  snowGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  snowGeo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 1));
}
const snowUniforms = {
  uTime: { value: 0 },
  uWind: { value: new THREE.Vector2(0.6, 0.15) },
  uSpeed: { value: 1 },
  uPixelRatio: { value: renderer.getPixelRatio() },
  uCenter: { value: new THREE.Vector3() },
};
const snow = new THREE.Points(
  snowGeo,
  new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: snowUniforms,
    vertexShader: /* glsl */ `
      attribute float aSeed;
      uniform float uTime;
      uniform vec2 uWind;
      uniform float uSpeed;
      uniform float uPixelRatio;
      uniform vec3 uCenter;
      varying float vAlpha;
      void main() {
        vec3 p = position;
        float fall = uTime * (1.2 + aSeed * 1.6) * uSpeed;
        p.y = mod(p.y - fall, 40.0) - 2.0;
        p.x += sin(uTime * (0.6 + aSeed) + aSeed * 30.0) * 0.8 + uWind.x * fall * 0.3;
        p.z += cos(uTime * (0.5 + aSeed) + aSeed * 20.0) * 0.6 + uWind.y * fall * 0.3;
        // Wrap the volume around the camera so snow never runs out.
        p.x = mod(p.x - uCenter.x + 45.0, 90.0) - 45.0 + uCenter.x;
        p.z = mod(p.z - uCenter.z + 45.0, 90.0) - 45.0 + uCenter.z;
        vec4 mv = modelViewMatrix * vec4(p, 1.0);
        gl_PointSize = (0.9 + aSeed * 1.8) * uPixelRatio * (60.0 / -mv.z);
        vAlpha = 0.5 + aSeed * 0.5;
        gl_Position = projectionMatrix * mv;
      }`,
    fragmentShader: /* glsl */ `
      varying float vAlpha;
      void main() {
        float d = length(gl_PointCoord - 0.5);
        float a = smoothstep(0.5, 0.1, d) * vAlpha;
        gl_FragColor = vec4(1.0, 1.0, 1.0, a);
      }`,
  }),
);
snow.frustumCulled = false;
scene.add(snow);

// ---------------------------------------------------------------- sleigh
const sleigh = new THREE.Group();
{
  const red = new THREE.MeshStandardMaterial({ color: 0xc62828, roughness: 0.4, metalness: 0.2 });
  const gold = new THREE.MeshStandardMaterial({ color: 0xd4af37, metalness: 0.9, roughness: 0.3 });
  const brown = new THREE.MeshStandardMaterial({ color: 0x7b5034, roughness: 0.8 });
  const body = new THREE.Mesh(new THREE.BoxGeometry(2.2, 0.9, 1.1), red);
  body.position.y = 0.6;
  const back = new THREE.Mesh(new THREE.BoxGeometry(0.3, 1.2, 1.1), red);
  back.position.set(-1.1, 1.0, 0);
  const runner = new THREE.Mesh(new THREE.BoxGeometry(2.8, 0.08, 0.08), gold);
  const r2 = runner.clone();
  runner.position.set(0.1, 0, 0.45);
  r2.position.set(0.1, 0, -0.45);
  const santa = new THREE.Mesh(new THREE.SphereGeometry(0.45, 16, 12), red);
  santa.position.set(-0.4, 1.35, 0);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.25, 16, 12), new THREE.MeshStandardMaterial({ color: 0xffd1b8 }));
  head.position.set(-0.35, 1.9, 0);
  const hat = new THREE.Mesh(new THREE.ConeGeometry(0.25, 0.5, 12), red);
  hat.position.set(-0.4, 2.2, 0);
  hat.rotation.z = 0.4;
  const sack = new THREE.Mesh(new THREE.SphereGeometry(0.5, 12, 10), new THREE.MeshStandardMaterial({ color: 0x8d6e63 }));
  sack.position.set(0.6, 1.2, 0);
  sleigh.add(body, back, runner, r2, santa, head, hat, sack);
  for (let i = 0; i < 4; i++) {
    const deer = new THREE.Group();
    const torso = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.45, 0.35), brown);
    const neck = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.5, 0.2), brown);
    neck.position.set(0.45, 0.35, 0);
    const dh = new THREE.Mesh(new THREE.BoxGeometry(0.35, 0.25, 0.25), brown);
    dh.position.set(0.6, 0.6, 0);
    deer.add(torso, neck, dh);
    if (i === 3) {
      const nose = new THREE.Mesh(new THREE.SphereGeometry(0.09, 8, 6), new THREE.MeshBasicMaterial({ color: 0xff2020 }));
      nose.position.set(0.8, 0.6, 0);
      deer.add(nose);
      const ng = glowSprite(0xff3030, 1.4, 0.9);
      ng.position.copy(nose.position);
      deer.add(ng);
    }
    deer.position.set(2.2 + i * 1.3, 0.9 + Math.sin(i) * 0.1, (i % 2 ? 0.35 : -0.35));
    deer.userData.phase = i * 0.8;
    sleigh.add(deer);
  }
  sleigh.scale.setScalar(1.3);
  scene.add(sleigh);
}

// Sparkle trail behind the sleigh (ring buffer of particles).
const TRAIL = lowQuality ? 120 : 260;
const trailGeo = new THREE.BufferGeometry();
const trailPos = new Float32Array(TRAIL * 3).fill(-9999);
const trailLife = new Float32Array(TRAIL);
trailGeo.setAttribute('position', new THREE.BufferAttribute(trailPos, 3));
trailGeo.setAttribute('aLife', new THREE.BufferAttribute(trailLife, 1));
const trail = new THREE.Points(trailGeo, new THREE.ShaderMaterial({
  transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false,
  uniforms: { uPixelRatio: { value: renderer.getPixelRatio() } },
  vertexShader: /* glsl */ `
    attribute float aLife;
    uniform float uPixelRatio;
    varying float vLife;
    void main() {
      vLife = aLife;
      vec4 mv = modelViewMatrix * vec4(position, 1.0);
      gl_PointSize = (2.0 + 5.0 * aLife) * uPixelRatio * (40.0 / -mv.z);
      gl_Position = projectionMatrix * mv;
    }`,
  fragmentShader: /* glsl */ `
    varying float vLife;
    void main() {
      float d = length(gl_PointCoord - 0.5);
      float a = smoothstep(0.5, 0.0, d) * vLife;
      gl_FragColor = vec4(mix(vec3(1.0, 0.75, 0.3), vec3(1.0), vLife) * a, a);
    }`,
}));
trail.frustumCulled = false;
scene.add(trail);
let trailHead = 0;

// ---------------------------------------------------------------- fireworks
const FW_PARTICLES = lowQuality ? 140 : 260;
const fireworks = [];
const FW_COLORS = [0xff5252, 0xffd54f, 0x69f0ae, 0x40c4ff, 0xea80fc, 0xffffff, 0xff9100];
function makeFirework() {
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(FW_PARTICLES * 3), 3));
  const mat = new THREE.PointsMaterial({
    size: 0.8, map: GLOW, transparent: true, depthWrite: false,
    blending: THREE.AdditiveBlending, fog: false, color: 0xffffff,
  });
  const pts = new THREE.Points(geo, mat);
  pts.visible = false;
  pts.frustumCulled = false;
  scene.add(pts);
  const fw = { pts, vel: new Float32Array(FW_PARTICLES * 3), age: 0, life: 2.4, active: false };
  fireworks.push(fw);
  return fw;
}
for (let i = 0; i < 6; i++) makeFirework();

function launchFirework(origin) {
  const fw = fireworks.find((f) => !f.active) || fireworks[0];
  const pos = fw.pts.geometry.attributes.position.array;
  const o = origin || new THREE.Vector3(rand(-22, 22), rand(16, 28), rand(-30, -8));
  const speed = rand(5, 9);
  for (let i = 0; i < FW_PARTICLES; i++) {
    const u = Math.random() * 2 - 1;
    const th = Math.random() * Math.PI * 2;
    const s = Math.sqrt(1 - u * u);
    const sp = speed * (0.75 + Math.random() * 0.25);
    fw.vel[i * 3] = s * Math.cos(th) * sp;
    fw.vel[i * 3 + 1] = u * sp;
    fw.vel[i * 3 + 2] = s * Math.sin(th) * sp;
    pos[i * 3] = o.x; pos[i * 3 + 1] = o.y; pos[i * 3 + 2] = o.z;
  }
  fw.pts.geometry.attributes.position.needsUpdate = true;
  fw.pts.material.color.setHex(FW_COLORS[Math.floor(Math.random() * FW_COLORS.length)]);
  fw.pts.material.opacity = 1;
  fw.pts.visible = true;
  fw.age = 0;
  fw.active = true;
  // Flash the sky warm for a moment.
  flash = Math.min(1, flash + 0.5);
}
let flash = 0;

function updateFireworks(dt) {
  for (const fw of fireworks) {
    if (!fw.active) continue;
    fw.age += dt;
    const pos = fw.pts.geometry.attributes.position.array;
    const drag = Math.exp(-1.6 * dt);
    for (let i = 0; i < FW_PARTICLES; i++) {
      fw.vel[i * 3] *= drag;
      fw.vel[i * 3 + 1] = fw.vel[i * 3 + 1] * drag - 3.2 * dt;
      fw.vel[i * 3 + 2] *= drag;
      pos[i * 3] += fw.vel[i * 3] * dt;
      pos[i * 3 + 1] += fw.vel[i * 3 + 1] * dt;
      pos[i * 3 + 2] += fw.vel[i * 3 + 2] * dt;
    }
    fw.pts.geometry.attributes.position.needsUpdate = true;
    const k = fw.age / fw.life;
    fw.pts.material.opacity = Math.max(0, 1 - k * k);
    fw.pts.material.size = 0.8 * (1 - k * 0.5);
    if (fw.age >= fw.life) {
      fw.active = false;
      fw.pts.visible = false;
    }
  }
}

// Shooting stars.
const shooting = [];
for (let i = 0; i < 2; i++) {
  const s = glowSprite(0xffffff, 2.2, 0);
  scene.add(s);
  shooting.push({ sprite: s, t: 1, from: new THREE.Vector3(), dir: new THREE.Vector3() });
}

// ---------------------------------------------------------------- modes
// Each mode is a camera rig + mood. Transitions are damped every frame.
const MODES = {
  login:     { radius: 17, height: 4.8, look: [0, 5.2, 0], orbit: 0.05, fov: 52, aurora: 0.9, exposure: 1.05, snow: 1.0, fireworks: 0 },
  village:   { radius: 25, height: 7.5, look: [0, 4.5, 0], orbit: 0.035, fov: 55, aurora: 0.75, exposure: 1.0, snow: 1.0, fireworks: 0 },
  // deck: stand behind the tree and look up past the cottages at the aurora.
  deck:      { pos: [0, 3.6, -5.8], radius: 0, height: 0, look: [0, 26, -150], orbit: 0.4, fov: 62, aurora: 1.5, exposure: 1.05, snow: 0.7, fireworks: 0 },
  calm:      { radius: 40, height: 15, look: [0, 6, 0], orbit: 0.015, fov: 50, aurora: 0.5, exposure: 0.75, snow: 0.6, fireworks: 0 },
  mail:      { radius: 20, height: 3.2, look: [-11, 2.5, -6], orbit: 0.012, fov: 50, aurora: 0.6, exposure: 0.85, snow: 0.8, fireworks: 0 },
  games:     { radius: 21, height: 9, look: [0, 9, 0], orbit: 0.06, fov: 58, aurora: 1.0, exposure: 1.0, snow: 1.1, fireworks: 0.05 },
  celebrate: { radius: 19, height: 6, look: [0, 9, 0], orbit: 0.08, fov: 58, aurora: 1.4, exposure: 1.15, snow: 1.3, fireworks: 1.3 },
  reveal:    { radius: 10.5, height: 2.6, look: [0, 7.5, 0], orbit: 0.03, fov: 50, aurora: 1.6, exposure: 1.1, snow: 0.8, fireworks: 0.25 },
};
let modeName = params.get('mode') && MODES[params.get('mode')] ? params.get('mode') : 'login';
let mode = MODES[modeName];
const rig = {
  angle: 0.35,
  radius: mode.pos ? MODES.village.radius : mode.radius,
  height: mode.pos ? MODES.village.height : mode.height,
  look: new THREE.Vector3(...mode.look),
  fov: mode.fov,
};
let fireworkTimer = 0;
let paused = false;

function setMode(name) {
  if (!MODES[name] || name === modeName) return;
  modeName = name;
  mode = MODES[name];
  if (name === 'celebrate') {
    for (let i = 0; i < 3; i++) setTimeout(() => launchFirework(), i * 260);
  }
}

function burst(count = 4) {
  for (let i = 0; i < count; i++) setTimeout(() => launchFirework(), i * 180);
}

// Parallax from pointer / device tilt.
const parallax = new THREE.Vector2();
const parallaxTarget = new THREE.Vector2();
window.addEventListener('pointermove', (e) => {
  parallaxTarget.set((e.clientX / window.innerWidth) * 2 - 1, (e.clientY / window.innerHeight) * 2 - 1);
});
window.addEventListener('deviceorientation', (e) => {
  if (e.gamma == null || e.beta == null) return;
  parallaxTarget.set(
    THREE.MathUtils.clamp(e.gamma / 30, -1, 1),
    THREE.MathUtils.clamp((e.beta - 45) / 40, -1, 1),
  );
});

// ---------------------------------------------------------------- loop
let frameAvg = 16;
let slowFor = 0;
function degradeQuality() {
  if (lowQuality) return;
  lowQuality = true;
  renderer.setPixelRatio(1);
  snowGeo.setDrawRange(0, Math.floor(SNOW_MAX * 0.45));
  const pr = renderer.getPixelRatio();
  snowUniforms.uPixelRatio.value = pr;
  starMat.uniforms.uPixelRatio.value = pr;
  notify('quality', 'low');
}

const tmpV = new THREE.Vector3();
const desired = new THREE.Vector3();
let firstFrame = true;
function tick() {
  requestAnimationFrame(tick);
  timer.update();
  if (paused || document.hidden) return;
  const dt = Math.min(timer.getDelta(), 0.05);
  const t = timer.getElapsed();

  // Adaptive quality: sustained slow frames → cheaper settings.
  frameAvg = frameAvg * 0.95 + dt * 1000 * 0.05;
  slowFor = frameAvg > 38 ? slowFor + dt : 0;
  if (slowFor > 3) degradeQuality();

  // Camera rig.
  rig.angle += mode.orbit * dt * (REDUCED ? 0.3 : 1);
  if (!mode.pos) {
    // Fixed-position modes leave the orbit untouched so returning never swoops through the tree.
    rig.radius = damp(rig.radius, mode.radius, 1.4, dt);
    rig.height = damp(rig.height, mode.height, 1.4, dt);
  }
  rig.look.x = damp(rig.look.x, mode.look[0], 1.4, dt);
  rig.look.y = damp(rig.look.y, mode.look[1], 1.4, dt);
  rig.look.z = damp(rig.look.z, mode.look[2], 1.4, dt);
  rig.fov = damp(rig.fov, mode.fov, 1.4, dt);
  parallax.x = damp(parallax.x, parallaxTarget.x, 2.5, dt);
  parallax.y = damp(parallax.y, parallaxTarget.y, 2.5, dt);
  const ang = rig.angle + parallax.x * 0.12;
  if (mode.pos) {
    // Fixed vantage point with a gentle sway instead of an orbit.
    desired.set(
      mode.pos[0] + Math.sin(t * mode.orbit) * 1.2 + parallax.x * 0.8,
      mode.pos[1] - parallax.y * 0.5,
      mode.pos[2],
    );
  } else {
    desired.set(
      Math.sin(ang) * rig.radius,
      rig.height - parallax.y * 0.8 + Math.sin(t * 0.3) * 0.25,
      Math.cos(ang) * rig.radius,
    );
  }
  if (firstFrame) {
    camera.position.copy(desired);
    firstFrame = false;
  }
  camera.position.x = damp(camera.position.x, desired.x, 1.3, dt);
  camera.position.y = damp(camera.position.y, desired.y, 1.3, dt);
  camera.position.z = damp(camera.position.z, desired.z, 1.3, dt);
  camera.lookAt(rig.look);
  if (Math.abs(camera.fov - rig.fov) > 0.01) {
    camera.fov = rig.fov;
    camera.updateProjectionMatrix();
  }

  // Mood.
  auroraUniforms.uTime.value = t;
  auroraUniforms.uIntensity.value = damp(auroraUniforms.uIntensity.value, mode.aurora, 1, dt);
  renderer.toneMappingExposure = damp(renderer.toneMappingExposure, mode.exposure + flash * 0.25, 2, dt);
  flash = damp(flash, 0, 2.5, dt);
  sky.material.uniforms.uWarm.value = flash;
  starMat.uniforms.uTime.value = t;
  snowUniforms.uTime.value = t;
  snowUniforms.uSpeed.value = damp(snowUniforms.uSpeed.value, mode.snow, 1, dt);
  snowUniforms.uCenter.value.copy(camera.position);
  snowUniforms.uWind.value.set(0.6 + Math.sin(t * 0.1) * 0.4, 0.15 + Math.cos(t * 0.13) * 0.2);

  // Tree lights twinkle.
  const bulbs = tree.userData.bulbs;
  const c = new THREE.Color();
  for (let i = 0; i < treeLights.length; i++) {
    const L = treeLights[i];
    const k = 0.35 + 0.65 * (0.5 + 0.5 * Math.sin(t * L.speed + L.phase));
    bulbs.setColorAt(i, c.copy(L.base).multiplyScalar(k * 1.6));
  }
  bulbs.instanceColor.needsUpdate = true;
  // Keep the star facing the camera, with a little wobble, so it never shows edge-on.
  starTop.rotation.y = Math.atan2(camera.position.x, camera.position.z) + Math.sin(t * 0.9) * 0.45;
  const pulse = 0.75 + 0.25 * Math.sin(t * 2.2);
  starGlow.material.opacity = pulse * (modeName === 'reveal' ? 1 : 0.85);
  starGlow.scale.setScalar(5.5 + pulse * (modeName === 'reveal' ? 4 : 1.5));
  treeLight.intensity = 26 + Math.sin(t * 3.1) * 4 + flash * 30;

  windowGlows.forEach((w) => {
    w.sprite.material.opacity = 0.45 + 0.15 * Math.sin(t * 1.7 + w.phase) + (Math.random() < 0.01 ? 0.1 : 0);
  });

  smoke.forEach((s) => {
    s.t += dt * 0.12;
    if (s.t > 1) s.t -= 1;
    s.sprite.position.set(s.base.x + Math.sin(s.t * 6 + s.base.x) * 0.4 + s.t * 1.5, s.base.y + s.t * 4.5, s.base.z);
    s.sprite.scale.setScalar(0.6 + s.t * 2.4);
    s.sprite.material.opacity = 0.35 * Math.sin(s.t * Math.PI);
  });

  // Floating ornaments — swirl harder on the deck & celebrations.
  const swirl = modeName === 'deck' || modeName === 'celebrate' ? 2.4 : 1;
  floaters.forEach((f, i) => {
    f.angle += f.speed * dt * swirl;
    const lift = modeName === 'deck' ? 4 : 0;
    f.group.position.set(
      Math.cos(f.angle) * f.radius,
      f.height + lift + Math.sin(t * 0.9 + f.bob) * 0.6,
      Math.sin(f.angle) * f.radius,
    );
    f.group.rotation.y = t * 0.5 + i;
  });

  // Sleigh: long elliptical loop high over the village.
  const sp = (t * 0.045) % 1;
  const sa = sp * Math.PI * 2;
  const prev = sleigh.position.clone();
  sleigh.position.set(Math.cos(sa) * 48, 22 + Math.sin(sa * 2) * 3, Math.sin(sa) * 30 - 18);
  tmpV.subVectors(sleigh.position, prev);
  if (tmpV.lengthSq() > 1e-6) sleigh.rotation.y = Math.atan2(-tmpV.z, tmpV.x);
  sleigh.children.forEach((ch) => {
    if (ch.userData.phase !== undefined) ch.position.y = 0.9 + Math.sin(t * 8 + ch.userData.phase) * 0.12;
  });
  // Emit trail sparkles.
  for (let e = 0; e < 3; e++) {
    const idx = trailHead;
    trailHead = (trailHead + 1) % TRAIL;
    trailPos[idx * 3] = sleigh.position.x + rand(-0.4, 0.4);
    trailPos[idx * 3 + 1] = sleigh.position.y + rand(-0.2, 0.5);
    trailPos[idx * 3 + 2] = sleigh.position.z + rand(-0.4, 0.4);
    trailLife[idx] = 1;
  }
  for (let i = 0; i < TRAIL; i++) {
    if (trailLife[i] > 0) {
      trailLife[i] = Math.max(0, trailLife[i] - dt * 0.55);
      trailPos[i * 3 + 1] -= dt * 0.6;
    }
  }
  trailGeo.attributes.position.needsUpdate = true;
  trailGeo.attributes.aLife.needsUpdate = true;

  // Shooting stars every few seconds.
  shooting.forEach((s) => {
    if (s.t >= 1) {
      if (Math.random() < dt * 0.12) {
        s.t = 0;
        s.from.set(rand(-120, 120), rand(70, 120), rand(-200, -120));
        s.dir.set(rand(-1, 1) * 80, -rand(25, 45), 0);
      }
      s.sprite.material.opacity = 0;
      return;
    }
    s.t += dt * 1.4;
    s.sprite.position.copy(s.from).addScaledVector(s.dir, s.t);
    s.sprite.material.opacity = Math.sin(Math.min(1, s.t) * Math.PI);
  });

  // Fireworks cadence per mode.
  if (mode.fireworks > 0) {
    fireworkTimer -= dt * mode.fireworks;
    if (fireworkTimer <= 0) {
      launchFirework();
      fireworkTimer = rand(0.6, 1.8);
    }
  }
  updateFireworks(dt);

  renderer.render(scene, camera);
}

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

renderer.domElement.addEventListener('webglcontextlost', (e) => {
  e.preventDefault();
  notify('error', 'context-lost');
});

// ---------------------------------------------------------------- bridge
function handleCommand(cmd) {
  if (!cmd || typeof cmd !== 'object') return;
  switch (cmd.type) {
    case 'mode': setMode(cmd.value); break;
    case 'burst': burst(cmd.value || 4); break;
    case 'paused': paused = Boolean(cmd.value); break;
    case 'quality': if (cmd.value === 'low') degradeQuality(); break;
    case 'pointer':
      // Web: the iframe ignores pointer events, so Flutter forwards them (-1..1).
      if (Array.isArray(cmd.value)) parallaxTarget.set(cmd.value[0], cmd.value[1]);
      break;
    default: break;
  }
}

window.wonderland = {
  setMode,
  burst,
  setPaused: (v) => { paused = Boolean(v); },
  command: handleCommand,
};

window.addEventListener('message', (e) => {
  const d = e.data;
  if (d && d.target === 'wonderland') handleCommand(d);
});

tick();
if (params.get('burst') === '1') burst(6);
// Let the first frames render before telling Flutter to fade us in.
setTimeout(() => notify('ready', modeName), 120);
