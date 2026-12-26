// Converte os clipes CC0 do Mesh2Motion para os 19 ossos do corpo do jogo.
//
//   mkdir /tmp/mov && cd /tmp/mov && npm init -y && npm i @gltf-transform/core@4 @gltf-transform/extensions@4 meshoptimizer
//   git clone --depth 1 https://github.com/scottpetrovic/mesh2motion-app
//   cp <jogo>/tools/content/movimentos.mjs . && node movimentos.mjs <mesh2motion-app> <jogo>
//
// Lê a lista em data/movimentos.json ("clipes") e grava assets/animation/movimentos.tres. Cada
// quadro tem 19 quatérnios locais (o esqueleto do jogo descansa sem giro), o quadril (em pernas),
// a altura da sola mais baixa (em pernas) e o quanto cada mão está fechada, tudo em int16.
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';

const [src, game] = process.argv.slice(2);
const FPS = 24;
const STRIDE = 19 * 4 + 3 + 1 + 2;
const spec = JSON.parse(readFileSync(`${game}/data/movimentos.json`, 'utf8')).clipes;

// na ordem de scripts/actors/body/bones.gd
const BONES = ['pelvis', 'spine_02', 'spine_03', 'neck_01', 'head', 'clavicle_l', 'upperarm_l', 'lowerarm_l', 'hand_l',
	'clavicle_r', 'upperarm_r', 'lowerarm_r', 'hand_r', 'thigh_l', 'calf_l', 'foot_l', 'thigh_r', 'calf_r', 'foot_r'];
const PARENT = [-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 0, 16, 17];
// Direção de cada osso no repouso do jogo (lado esquerdo; o direito espelha x) e o osso seguinte
// na origem. O braço do jogo descansa pendido, o do Mesh2Motion aberto em T.
const AIM = {
	upperarm: [[0.02, -0.184, -0.006], 'lowerarm'], lowerarm: [[0.012, -0.145, 0.012], 'hand'],
	hand: [[0.005, -0.057, 0.005], 'middle_01'], thigh: [[-0.005, -0.242, 0.004], 'calf'], calf: [[-0.001, -0.245, -0.008], 'foot'],
};

const qmul = (a, b) => [
	a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
	a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const qinv = q => [-q[0], -q[1], -q[2], q[3]];
const qnorm = q => { const l = Math.hypot(...q); return q.map(x => x / l); };
const qrot = (q, v) => qmul(qmul(q, [...v, 0]), qinv(q)).slice(0, 3);
const add = (a, b) => a.map((x, i) => x + b[i]);
const sub = (a, b) => a.map((x, i) => x - b[i]);
const mul = (a, s) => a.map(x => x * s);
const dot = (a, b) => a.reduce((s, x, i) => s + x * b[i], 0);
const unit = v => mul(v, 1 / Math.hypot(...v));
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const between = (a, b) => { a = unit(a); b = unit(b); return qnorm([...cross(a, b), 1 + dot(a, b)]); };
function slerp(a, b, t) {
	let d = dot(a, b);
	if (d < 0) { b = mul(b, -1); d = -d; }
	if (d > 0.9995) return qnorm(a.map((x, i) => x + (b[i] - x) * t));
	const w = Math.acos(d);
	return add(mul(a, Math.sin((1 - t) * w) / Math.sin(w)), mul(b, Math.sin(t * w) / Math.sin(w)));
}

await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const read = f => io.read(`${src}/static/assets/human/animations/${f}.glb`);

function rig(doc) {
	const byName = {};
	const order = [];
	const visit = (n, parent) => {
		const o = { name: n.getName(), parent, t: n.getTranslation(), r: n.getRotation() };
		byName[o.name] = o;
		order.push(o);
		for (const c of n.listChildren()) visit(c, o);
	};
	for (const n of doc.getRoot().listScenes()[0].listChildren()) visit(n, null);
	return { byName, order };
}

function world(r, pose) {
	const out = {};
	for (const o of r.order) {
		const t = pose[o.name]?.translation ?? o.t;
		const q = pose[o.name]?.rotation ?? o.r;
		const p = o.parent && out[o.parent.name];
		out[o.name] = p ? { p: add(p.p, qrot(p.q, t)), q: qnorm(qmul(p.q, q)) } : { p: t, q };
	}
	return out;
}

const restRig = rig(await read('rest-pose'));
const rest = world(restRig, {});
const REACH = rest.thigh_l.p[1] - rest.foot_l.p[1];
const ANKLE = rest.foot_l.p[1];
const HM = 1.75;          // altura do boneco de origem
const mid = w => mul(add(w.thigh_l.p, w.thigh_r.p), 0.5);
const align = BONES.map(b => {
	const [base, s] = b.split('_').length === 2 && /_[lr]$/.test(b) ? [b.slice(0, -2), b.slice(-1)] : [b, ''];
	if (!AIM[base]) return [0, 0, 0, 1];
	const [d, next] = AIM[base];
	return between(s === 'l' ? d : [-d[0], d[1], d[2]], sub(rest[`${next}_${s}`].p, rest[b].p));
});

const curl = (w, s) => {       // 0 = mão aberta, 1 = punho fechado (média de indicador e médio)
	let a = 0;
	for (const f of ['index', 'middle']) {
		const d0 = qmul(qinv(rest[`hand_${s}`].q), rest[`${f}_03_${s}`].q);
		const d1 = qmul(qinv(w[`hand_${s}`].q), w[`${f}_03_${s}`].q);
		a += 2 * Math.acos(Math.min(1, Math.abs(dot(d0, d1)))) * 90 / Math.PI;
	}
	return Math.min(1, Math.max(0, (a - 25) / 165));
};

function frameOf(w) {
	const g = BONES.map((b, i) => qmul(qmul(w[b].q, qinv(rest[b].q)), align[i]));
	const local = g.map((q, i) => qnorm(PARENT[i] < 0 ? q : qmul(qinv(g[PARENT[i]]), q)));
	// a raiz do jogo fica 0,02 H acima do meio das coxas
	const c = [0, -0.02 / 0.487, 0];
	const root = add(mul(sub(mid(w), mid(rest)), 1 / REACH), sub(c, qrot(g[0], c)));
	let sole = Infinity;
	for (const [i, f] of [[15, 'foot_l'], [18, 'foot_r']])
		for (const z of [-0.029 * HM, 0.11 * HM])
			sole = Math.min(sole, w[f].p[1] + qrot(g[i], [0, -ANKLE, z])[1]);
	return { q: local, root, sole: sole / REACH, grip: [curl(w, 'l'), curl(w, 'r')] };
}

function mixFrame(a, b, t) {
	return { q: a.q.map((q, i) => slerp(q, b.q[i], t)), root: a.root.map((x, i) => x + (b.root[i] - x) * t),
		sole: a.sole + (b.sole - a.sole) * t, grip: a.grip.map((x, i) => x + (b.grip[i] - x) * t) };
}

const lines = ['[gd_resource type="Resource" format=4]', '', '[resource]'];
let total = 0;
for (const name of Object.keys(spec).sort()) {
	const s = spec[name];
	const doc = await read(s.fonte);
	const r = rig(doc);
	const tracks = doc.getRoot().listAnimations()[0].listChannels().map(c => {
		const sm = c.getSampler();
		const n = sm.getInput().getCount();
		return { node: c.getTargetNode().getName(), path: c.getTargetPath(), step: sm.getInterpolation() === 'STEP',
			t: Array.from({ length: n }, (_, i) => sm.getInput().getElement(i, [])[0]), v: Array.from({ length: n }, (_, i) => sm.getOutput().getElement(i, [])) };
	}).filter(c => c.path !== 'scale');
	const end = Math.max(...tracks.map(c => c.t.at(-1)));
	const at = time => {
		const pose = {};
		for (const c of tracks) {
			let i = c.t.findIndex(x => x > time) - 1;
			if (i === -2) i = c.t.length - 1;
			i = Math.max(i, 0);
			const k = Math.min(i + 1, c.t.length - 1);
			const f = k === i || c.step ? 0 : Math.max(0, (time - c.t[i]) / (c.t[k] - c.t[i]));
			(pose[c.node] ??= {})[c.path] = c.path === 'rotation' ? slerp(c.v[i], c.v[k], f) : c.v[i].map((x, n) => x + (c.v[k][n] - x) * f);
		}
		return frameOf(world(r, pose));
	};
	const [t0, t1] = s.trecho ?? [0, end];
	const loop = s.laco ?? true;
	const angle = (a, b) => Math.max(...a.q.map((q, i) => 2 * Math.acos(Math.min(1, Math.abs(dot(q, b.q[i])))) * 180 / Math.PI));
	// muitos clipes param um quadro antes de fechar a volta: a diferença é a de um passo normal
	const gap = loop ? angle(at(t1), at(t0)) : 0;
	const pace = Math.max(angle(at(t0), at(t0 + 1 / FPS)), angle(at(t1 - 1 / FPS), at(t1)));
	const whole = loop && gap > 2 && gap < pace * 1.8 && !s.trecho;
	const n = Math.max(2, Math.round((t1 - t0) * FPS) + (loop && !whole ? 0 : 1));
	const step = (t1 - t0) / (loop && !whole ? n : n - 1);
	let frames = Array.from({ length: n }, (_, i) => at(t0 + i * step));
	// emenda de quem não fecha o laço: o fim se mistura com o que viria antes do começo
	if (loop && !whole && gap > 4) {
		const m = Math.min(Math.round(FPS * 0.4), n >> 1);
		for (let i = 0; i < m; i++) frames[n - m + i] = mixFrame(frames[n - m + i], frames[0], (i + 1) / (m + 1));
		console.log(`${name}: laço aberto (${gap.toFixed(0)}°), emendado`);
	}
	// passo: o quadro 0 fica no instante em que a perna esquerda está mais à frente no ciclo do jogo
	// (primeiro harmônico da distância entre os pés, comparado ao de HumanAnimator._foot_path)
	if (s.passo) {
		const z = f => qrot(f.q[0], qrot(f.q[13], [0, -0.5, 0]).map((x, i) => x + qrot(f.q[13], qrot(f.q[14], [0, -0.5, 0]))[i]))[2]
			- qrot(f.q[0], qrot(f.q[16], [0, -0.5, 0]).map((x, i) => x + qrot(f.q[16], qrot(f.q[17], [0, -0.5, 0]))[i]))[2];
		const phaseOf = v => {
			let c = 0, d = 0;
			v.forEach((x, i) => { const a = 2 * Math.PI * i / v.length; c += x * Math.cos(a); d += x * Math.sin(a); });
			return Math.atan2(d, c) / (2 * Math.PI);
		};
		const stance = s.passo === 'correr' ? 0.31 : 0.565;
		const path = p => {
			const u = Math.max(p - stance, 0) / (1 - stance), k = u * (1 - u);
			return -p + u * u * (3 - 2 * u) + 1.8 * k * k * (1 - 2 * u);
		};
		const want = phaseOf(Array.from({ length: 200 }, (_, i) => path(i / 200)));
		const off = Math.round((phaseOf(frames.map(z)) - want) * n);
		frames = frames.map((_, i) => frames[((i + off) % n + n) % n]);
	}
	// o quadril fica centrado no corpo: quem anda é o jogo
	const cx = loop ? frames.reduce((x, f) => x + f.root[0], 0) / n : frames[0].root[0];
	const cz = loop ? frames.reduce((x, f) => x + f.root[2], 0) / n : frames[0].root[2];
	const buf = new Int16Array(n * STRIDE);
	const put = (i, x, k) => { buf[i] = Math.max(-32767, Math.min(32767, Math.round(x * k))); };
	frames.forEach((f, fi) => {
		let o = fi * STRIDE;
		f.q.forEach((q, b) => {
			const p = fi ? frames[fi - 1].q[b] : [0, 0, 0, 1];
			if (dot(p, q) < 0) f.q[b] = q = mul(q, -1);
			for (const x of q) put(o++, x, 32767);
		});
		[f.root[0] - cx, f.root[1], f.root[2] - cz, f.sole].forEach(x => put(o++, x, 8192));
		f.grip.forEach(x => put(o++, x, 32767));
	});
	total += buf.byteLength;
	lines.push(`metadata/${name} = PackedByteArray("${Buffer.from(buf.buffer).toString('base64')}")`);
}
mkdirSync(`${game}/assets/animation`, { recursive: true });
writeFileSync(`${game}/assets/animation/movimentos.tres`, lines.join('\n') + '\n');
console.log(`${Object.keys(spec).length} clipes, ${(total / 1024).toFixed(0)} KB`);
