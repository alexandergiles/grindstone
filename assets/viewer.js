import * as THREE from 'three';
import { OrbitControls } from './OrbitControls.js';

const LAYERS = {
  shell: ['Exterior walls', 0xd9d2c0, true], roof: ['Roof', 0x7c8797, true], framing: ['Framing', 0xd8b77c, true],
  floors1: ['First floor', 0xc9a873, true], walls1: ['First floor walls', 0xf1f2f5, true], fixtures1: ['First floor fixtures', 0xffffff, true],
  floors2: ['Second floor', 0xc9a873, true], walls2: ['Second floor walls', 0xf1f2f5, true], fixtures2: ['Second floor fixtures', 0xffffff, true], stair: ['Stair', 0xb9854c, true],
  plumbing: ['Drains and vents', 0x0b7a53, true], water: ['Water supply', 0x1f5fa8, true],
  electrical: ['Electrical devices', 0xd9650a, true], wiring: ['Wiring', 0xe39a1f, true], foundation: ['Foundation', 0xa9aeb7, true]
};
const VIEWS = {
  outside: { on: Object.keys(LAYERS), pos: [-420, -400, 210] },
  first: { on: ['floors1', 'walls1', 'fixtures1', 'stair', 'foundation'], pos: [-300, -190, 560] },
  second: { on: ['floors2', 'walls2', 'fixtures2'], pos: [-300, -190, 560] },
  structure: { on: ['framing', 'foundation', 'floors1', 'floors2', 'stair'], pos: [-420, -400, 210] },
  plumbing: { on: ['plumbing', 'water', 'fixtures1', 'fixtures2'], pos: [-420, 330, 170] },
  electrical: { on: ['electrical', 'wiring', 'floors1', 'walls1'], pos: [330, -300, 420] }
};
const box = document.getElementById('viewer');
const msg = document.getElementById('viewer-msg');
const layersEl = document.getElementById('layers');
const groups = {};

function shape(part) {
  const p = part.p, v = part.v;
  if (part.r) {
    const a = new THREE.Vector3(...p[0]), d = new THREE.Vector3(...v);
    const g = new THREE.CylinderGeometry(part.r, part.r, d.length(), 16);
    g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.clone().normalize()));
    const c = a.clone().addScaledVector(d, 0.5);
    return g.translate(c.x, c.y, c.z);
  }
  const drop = Math.abs(v[2]) > 1e-6 ? 2 : 1;
  const ax = drop === 2 ? [0, 1] : [0, 2];
  let ring = p.map(q => new THREE.Vector2(q[ax[0]], q[ax[1]]));
  let pts = p;
  if (THREE.ShapeUtils.isClockWise(ring)) { ring = ring.slice().reverse(); pts = p.slice().reverse(); }
  const tri = THREE.ShapeUtils.triangulateShape(ring, []);
  const out = [], add = (...q) => q.forEach(c => out.push(c[0], c[1], c[2]));
  const top = pts.map(q => [q[0] + v[0], q[1] + v[1], q[2] + v[2]]);
  tri.forEach(([a, b, c]) => { add(pts[a], pts[b], pts[c]); add(top[a], top[c], top[b]); });
  pts.forEach((q, i) => { const j = (i + 1) % pts.length; add(q, pts[j], top[j]); add(q, top[j], top[i]); });
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(out, 3));
  g.computeVertexNormals();
  return g;
}

function merge(list) {
  let n = 0; const flat = list.map(g => (g.index ? g.toNonIndexed() : g)); flat.forEach(g => { n += g.attributes.position.count; });
  const pos = new Float32Array(n * 3), nor = new Float32Array(n * 3); let o = 0;
  flat.forEach(g => { pos.set(g.attributes.position.array, o); nor.set(g.attributes.normal.array, o); o += g.attributes.position.array.length; });
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
  return g;
}

async function start() {
  const parts = await (await fetch('assets/model.json')).json();
  const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  box.appendChild(renderer.domElement);
  const scene = new THREE.Scene();
  const cam = new THREE.PerspectiveCamera(38, 1, 5, 6000); cam.up.set(0, 0, 1);
  const ctl = new OrbitControls(cam, renderer.domElement);
  ctl.enableZoom = false; ctl.maxPolarAngle = Math.PI * 0.62;
  scene.add(new THREE.HemisphereLight(0xffffff, 0x8894a8, 2.1));
  const sun = new THREE.DirectionalLight(0xffffff, 1.9); sun.position.set(-500, -300, 800); scene.add(sun);
  const root = new THREE.Group(); root.position.set(-121.875, -204, -105);
  scene.add(root);
  for (const [key, [, color]] of Object.entries(LAYERS)) {
    const list = parts.filter(p => p.l === key).map(shape);
    if (!list.length) continue;
    const m = new THREE.Mesh(merge(list), new THREE.MeshStandardMaterial({ color, roughness: 0.85, side: THREE.DoubleSide }));
    const g = new THREE.Group(); g.add(m);
    g.add(new THREE.LineSegments(new THREE.EdgesGeometry(m.geometry, 25), new THREE.LineBasicMaterial({ color: 0x14213d, transparent: true, opacity: 0.28 })));
    groups[key] = g; root.add(g);
  }
  const draw = () => renderer.render(scene, cam);
  const size = () => { const w = box.clientWidth, h = box.clientHeight; renderer.setSize(w, h); cam.aspect = w / h; cam.updateProjectionMatrix(); draw(); };
  const show = name => {
    const v = VIEWS[name];
    for (const k in groups) { groups[k].visible = v.on.includes(k); const c = document.getElementById('l-' + k); if (c) c.checked = groups[k].visible; }
    const far = box.clientWidth < 600 ? 2.1 : 1.45;
    cam.position.set(...v.pos.map(q => q * far)); ctl.target.set(0, 0, 0); ctl.update(); draw();
    document.querySelectorAll('[data-view]').forEach(b => b.setAttribute('aria-pressed', b.dataset.view === name));
  };
  for (const key in groups) {
    const l = document.createElement('label'); const c = document.createElement('input');
    c.type = 'checkbox'; c.id = 'l-' + key; c.checked = true;
    c.addEventListener('change', () => { groups[key].visible = c.checked; draw(); });
    const s = document.createElement('span'); s.className = 'sw'; s.style.background = '#' + LAYERS[key][1].toString(16).padStart(6, '0');
    l.append(c, s, LAYERS[key][0]); layersEl.append(l);
  }
  document.querySelectorAll('[data-view]').forEach(b => b.addEventListener('click', () => show(b.dataset.view)));
  const zoom = f => { cam.position.sub(ctl.target).multiplyScalar(f).add(ctl.target); ctl.update(); draw(); };
  document.getElementById('zin').addEventListener('click', () => zoom(0.8));
  document.getElementById('zout').addEventListener('click', () => zoom(1.25));
  ctl.addEventListener('change', draw);
  new ResizeObserver(size).observe(box);
  size(); show('outside'); msg.remove();
}
start().catch(e => { msg.textContent = 'The 3D view needs WebGL, which is not available here. The drawings below show the same design.'; console.error(e); });
