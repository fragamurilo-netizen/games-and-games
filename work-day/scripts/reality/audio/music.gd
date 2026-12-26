extends RefCounted
## Compositor: músicas de festa e trilhas originais, escritas por regra (compasso, harmonia, motivo e variação) e
## tocadas pelos instrumentos do synth.gd. Todas em laço perfeito. make(id, stop) roda em thread.

const Synth := preload("res://scripts/reality/audio/synth.gd")

const PARTY := ["funk", "samba", "forro", "sertanejo", "eletronica", "pop", "axe"]
const SCORE := ["tensao", "emocao", "comedia", "vitoria", "estrategia", "romance"]
const BPM := {"funk": 130.0, "samba": 104.0, "forro": 116.0, "sertanejo": 92.0, "eletronica": 126.0, "pop": 112.0, "axe": 132.0,
	"tensao": 84.0, "emocao": 72.0, "comedia": 116.0, "vitoria": 120.0, "estrategia": 96.0, "romance": 80.0}
const BARS := {"funk": 16, "samba": 16, "forro": 16, "sertanejo": 12, "eletronica": 16, "pop": 16, "axe": 16,
	"tensao": 8, "emocao": 8, "comedia": 8, "vitoria": 8, "estrategia": 8, "romance": 8}

const TONE := {"funk": 0.5, "eletronica": 0.48, "tensao": 0.6, "emocao": 0.6, "romance": 0.6, "samba": 0.45}

const MAJ := [0, 2, 4, 5, 7, 9, 11]
const MIN := [0, 2, 3, 5, 7, 8, 10]
const MIX := [0, 2, 4, 5, 7, 9, 10]

var s: Synth
var id := ""
var bpm := 120.0
var bars := 16
var st := 0.125          # duração de uma semicolcheia
var swing := 0.0
var human := 0.004


static func ids() -> Array:
	return PARTY + SCORE


static func make(mid: String, stop := {"v": false}) -> AudioStreamWAV:
	if not BPM.has(mid):
		return null
	var m: RefCounted = load("res://scripts/reality/audio/music.gd").new()
	return m._make(mid, stop)


func _make(mid: String, stop: Dictionary) -> AudioStreamWAV:
	id = mid
	bpm = BPM[mid]
	bars = BARS[mid]
	st = 15.0 / bpm
	s = Synth.new()
	s.stop = stop
	s.open(32000, bars * 16 * st, true, hash(mid))
	call("_" + mid)
	if stop.v:
		return null
	s.tone(TONE.get(mid, 0.42), 1.7)
	return s.bake(0.82, true)


func at(bar: int, step: float) -> float:
	var x := (bar * 16 + step) * st
	if int(step) % 2 == 1:
		x += swing * st
	return x


## Padrão de bateria: 'X' forte, 'x' normal, '.' fraco, '-' silêncio. 16 letras por compasso (repete se menor).
func pat(b: PackedFloat32Array, p: String, bar: int, g: float, pan := 0.0) -> void:
	for i in 16:
		var c := p[i % p.length()]
		if c == "-":
			continue
		var v := g * (1.25 if c == "X" else (0.9 if c == "x" else 0.45))
		s.add(b, at(bar, i) + s.rng.randf_range(0, human), v * s.rng.randf_range(0.92, 1.06), pan)


## Grau da escala -> nota midi (graus podem passar de 7 ou ser negativos).
func deg(root: int, sc: Array, d: int) -> int:
	return root + sc[posmod(d, 7)] + 12 * floori(d / 7.0)


## Melodia por motivo: ritmo de 2 compassos, contorno que persegue notas do acorde, resposta variada.
## Devolve [[bar, step, grau, passos]].
func motif(prog: Array, rhythm: Array, lo: int, hi: int, semente: int, from: int, to: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var cell: Array = []
	var d := lo + (hi - lo) / 2
	for q: Array in rhythm:       # contorno-base em saltos relativos
		cell.append([-1, 1, 1, -1, 2, -2, 0, 1][r.randi() % 8])
	var out: Array = []
	for b in range(from, to, 2):
		var alt := (b / 2) % 2 == 1
		for i in rhythm.size():
			var q: Array = rhythm[i]
			var bar: int = b + int(q[0]) / 16
			var stp: int = int(q[0]) % 16
			if bar >= to:
				continue
			d += cell[i] * (-1 if alt and i >= rhythm.size() / 2 else 1)
			d = clampi(d, lo, hi)
			var ch: int = prog[bar % prog.size()]
			if stp % 8 == 0 or q[1] >= 4:      # tempo forte e nota longa caem no acorde
				var best := d
				var bd := 99
				for k in range(lo, hi + 1):
					if posmod(k - ch, 7) in [0, 2, 4] and absi(k - d) < bd:
						bd = absi(k - d)
						best = k
				d = best
			out.append([bar, stp, d, q[1]])
	return out


func chord(root: int, sc: Array, d: int, top := 3) -> Array:
	var out := []
	for k in top:
		out.append(deg(root, sc, d + k * 2))
	return out


func _funk() -> void:
	var root := 45
	var prog := [0, 0, 5, 4]
	var kick := s.drum(170, 44, 0.035, 0.16, 0.45, 2.6, 0.3)
	var tomh := s.drum(300, 190, 0.03, 0.09, 0.25, 1.6, 0.15)
	var toml := s.drum(210, 125, 0.03, 0.11, 0.3, 1.6, 0.15)
	var clap := s.hit(900, 6500, 0.05, 0.22)
	var hat := s.hit(6500, 14000, 0.018, 0.06)
	var stab := {"kind": "pulse", "a": 0.01, "s": 0.5, "d": 0.08, "r": 0.06, "cut0": 2600.0, "cut1": 900.0, "ctau": 0.08, "bend": -4.0}
	var lead := {"kind": "sqr", "a": 0.004, "d": 0.1, "s": 0.35, "r": 0.06, "cut0": 4200.0, "cut1": 1500.0}
	for b in bars:
		var full := b >= 4 and b != 11
		pat(kick, "X--x--x---x-x---" if b % 2 == 0 else "X--x--x---xx--x-", b, 0.85)
		pat(clap, "---x--x-----x---" if b % 4 != 3 else "---x--x-----x-xx", b, 0.5, 0.05)
		pat(tomh, "--x--x---x---x-x", b, 0.32, 0.35)
		pat(toml, "x---x--x--x-x---", b, 0.30, -0.35)
		if full: pat(hat, ".-x-.-x-.-x-.-x-", b, 0.22, 0.25)
		var d: int = prog[(b / 2) % 4] if b >= 8 else prog[b % 4]
		for q in [[0, 3], [3, 3], [6, 4], [10, 2], [12, 3]]:
			s.add(s.note(deg(root - 12, MIN, d), q[1] * st * 0.9, {"kind": "tri", "a": 0.004, "s": 0.9, "r": 0.04, "bend": 5.0}), at(b, q[0]), 0.62)
		if full:
			for q in [3, 6, 11, 14]:
				for m: int in chord(root + 12, MIN, d): s.add(s.note(m, 0.09, stab), at(b, q), 0.13, 0.3)
		if b % 4 == 3:
			for i in 4: s.add(tomh if i % 2 else toml, at(b, 12 + i), 0.45)
	for q: Array in motif([0, 0, 5, 4], [[0, 2], [3, 1], [6, 2], [8, 1], [11, 2], [14, 2], [16, 2], [19, 1], [22, 3], [27, 1], [28, 4]], 0, 7, 71, 4, 16):
		if q[0] == 11: continue
		s.add(s.note(deg(root + 24, MIN, q[2]), q[3] * st * 0.8, lead), at(q[0], q[1]), 0.22, -0.15)
	s.echo(st * 3, 0.4, 0.13)


func _samba() -> void:
	swing = 0.10
	var root := 48
	var prog := [0, 5, 1, 4, 2, 5, 1, 4]
	var surdo := s.drum(95, 56, 0.05, 0.26, 0.7, 1.5, 0.05)
	var surdo2 := s.drum(120, 74, 0.04, 0.14, 0.4, 1.5, 0.05)
	var tamb := s.drum(760, 610, 0.01, 0.028, 0.1, 1.4, 0.5)
	var pand := s.hit(4500, 12000, 0.028, 0.09)
	var ganza := s.hit(6500, 14000, 0.02, 0.06, 0.008)
	var ago := [s.fm(82, 0.25, 1.48, 1.2, 0.06, 0.04), s.fm(77, 0.25, 1.48, 1.2, 0.06, 0.04)]
	for b in bars:
		s.add(surdo2, at(b, 0), 0.5)
		s.add(surdo, at(b, 4), 0.95)
		s.add(surdo2, at(b, 8), 0.5)
		s.add(surdo, at(b, 12), 0.95)
		if b % 4 == 3: s.add(surdo2, at(b, 14), 0.5)
		if b >= 2:
			pat(tamb, "x-x-xx-x-x-xx-x-" if b % 2 == 0 else "x-x-xx-x-x-x-xx-", b, 0.30, 0.4)
		pat(pand, "X..xX..xX..xX..x", b, 0.22, -0.3)
		pat(ganza, "x.X.x.X.x.X.x.X.", b, 0.13, 0.15)
		if b >= 8:
			for q in [[0, 0], [3, 1], [6, 0], [8, 1], [10, 1], [13, 0]]: s.add(ago[q[1]], at(b, q[0]), 0.15, 0.6)
		var d: int = prog[b % 8]
		# cavaquinho na síncope e violão de sete cordas
		var ch := chord(root + 24, MAJ, d, 4)
		for q in [0, 3, 6, 7, 10, 12, 15]:
			for k in 4:
				s.add(s.pluck(ch[k], 0.22, 0.9, 0.985), at(b, q) + k * 0.004, 0.15 * (1.2 if q in [3, 6, 10] else 0.8), -0.35)
		var bass := [d, d + 2, d + 4, d + 1]
		for k in 4:
			s.add(s.pluck(deg(root - 12, MAJ, bass[k]), 0.55, 0.45, 0.997), at(b, k * 4 - (1 if k % 2 else 0)), 0.55, 0.1)
		if b % 4 == 3:
			for k in 4: s.add(s.pluck(deg(root - 12, MAJ, d + 5 - k), 0.3, 0.5, 0.996), at(b, 12 + k), 0.4, 0.15)
	for q: Array in motif(prog, [[2, 2], [4, 3], [7, 3], [10, 2], [12, 6], [19, 1], [20, 2], [23, 3], [26, 6]], 2, 10, 9, 4, 16):
		s.add(s.note(deg(root + 12, MAJ, q[2]), q[3] * st * 0.92, {"kind": "flute", "a": 0.03, "s": 0.85, "r": 0.08, "vib": 2.5}), at(q[0], q[1]), 0.30, 0.2)
	s.room(0.7, 0.18)


func _forro() -> void:
	swing = 0.08
	var root := 50
	var prog := [0, 0, 6, 0, 3, 0, 4, 0]
	var zab := s.drum(120, 58, 0.03, 0.15, 0.45, 1.8, 0.1)
	var bac := s.hit(1400, 6000, 0.02, 0.09)
	var tri_c := s.fm(98, 0.12, 1.47, 1.4, 0.018, 0.02)
	var tri_a := s.fm(98, 0.4, 1.47, 1.4, 0.11, 0.08)
	var acc := {"kind": "reed", "voices": 2, "det": 9.0, "a": 0.02, "s": 0.85, "r": 0.05, "cut0": 3800.0}
	for b in bars:
		pat(zab, "X--x----X--x----", b, 0.95)
		pat(bac, "------x---x---x-" if b % 2 else "------x-------x-", b, 0.4, 0.1)
		for i in 16:
			s.add(tri_a if i % 4 == 2 else tri_c, at(b, i), 0.13 if i % 4 == 2 else 0.09, 0.45)
		var d: int = prog[b % 8]
		for q in [[0, 3], [3, 4], [8, 3], [11, 4]]:
			s.add(s.pluck(deg(root - 12, MIX, d + (4 if q[0] in [3, 11] else 0)), 0.5, 0.4, 0.997), at(b, q[0]), 0.6)
		for q in [2, 6, 10, 14]:
			for m: int in chord(root + 12, MIX, d): s.add(s.note(m, st * 1.3, acc), at(b, q), 0.12, -0.3)
	var rh := [[0, 2], [2, 1], [3, 2], [6, 2], [8, 2], [10, 1], [11, 3], [14, 2], [16, 2], [18, 1], [19, 2], [22, 2], [24, 4], [28, 3]]
	for q: Array in motif(prog, rh, 0, 9, 33, 0, 16):
		if q[0] in [6, 7]: continue
		s.add(s.note(deg(root + 12, MIX, q[2]), q[3] * st * 0.9, acc), at(q[0], q[1]), 0.30, 0.1)
		if q[0] >= 8: s.add(s.note(deg(root + 12, MIX, q[2] + 2), q[3] * st * 0.9, acc), at(q[0], q[1]), 0.16, 0.25)
	s.room(0.7, 0.15)


func _sertanejo() -> void:
	var root := 43
	var prog := [0, 4, 5, 3]
	var kick := s.drum(130, 50, 0.03, 0.14, 0.4, 1.8, 0.15)
	var sn := s.hit(700, 8000, 0.08, 0.32)
	var hat := s.hit(6000, 14000, 0.025, 0.08)
	var conga := s.drum(290, 215, 0.02, 0.07, 0.2, 1.3, 0.08)
	var acc := {"kind": "reed", "voices": 2, "det": 8.0, "a": 0.04, "s": 0.85, "r": 0.1, "cut0": 3200.0, "vib": 1.5}
	for b in bars:
		var d: int = prog[b % 4]
		var full := b >= 4
		if full:
			pat(kick, "X-----x-x-----x-" if b % 2 else "X-----x-x---x---", b, 0.8)
			pat(sn, "----x-------x---", b, 0.42)
			pat(hat, "x-.-x-.-x-.-x-.-", b, 0.17, 0.3)
		pat(conga, "--x---xx--x---x-", b, 0.22, -0.4)
		var ch := [deg(root, MAJ, d), deg(root, MAJ, d + 4), deg(root + 12, MAJ, d), deg(root + 12, MAJ, d + 2), deg(root + 12, MAJ, d + 4)]
		for q in [0, 3, 6, 8, 10, 12, 14]:      # batida de violão, dobrada nos dois lados
			var up: bool = q in [3, 10, 14]
			for k in 5:
				var o: float = (4 - k if up else k) * 0.009
				s.add(s.pluck(ch[k] + 12, 0.75, 0.75, 0.994), at(b, q) + o, 0.13 if up else 0.17, -0.5 if k % 2 else 0.5)
		for q in [[0, 6], [6, 2], [8, 6], [14, 2]]:
			s.add(s.note(deg(root - 12, MAJ, d + (4 if q[0] == 14 else 0)), q[1] * st * 0.85, {"kind": "tri", "a": 0.008, "s": 0.8, "r": 0.06}), at(b, q[0]), 0.5)
		if full:
			for m: int in chord(root + 24, MAJ, d): s.add(s.note(m, 15 * st, {"kind": "str", "voices": 3, "det": 9.0, "a": 0.25, "s": 0.9, "r": 0.3, "cut0": 1900.0}), at(b, 0), 0.06, 0.3)
	for q: Array in motif(prog, [[0, 3], [3, 1], [4, 4], [8, 2], [10, 2], [12, 4], [18, 2], [20, 3], [23, 1], [24, 7]], 2, 9, 57, 0, 12):
		s.add(s.note(deg(root + 24, MAJ, q[2]), q[3] * st * 0.95, acc), at(q[0], q[1]), 0.24 if q[0] < 8 else 0.17, 0.05)
		if q[0] >= 8: s.add(s.note(deg(root + 24, MAJ, q[2] + 2), q[3] * st * 0.95, acc), at(q[0], q[1]), 0.15, 0.2)
	s.room(0.9, 0.18)


func _eletronica() -> void:
	human = 0.0
	var root := 45
	var prog := [0, 5, 2, 6]
	var kick := s.drum(190, 46, 0.03, 0.17, 0.42, 2.8, 0.35)
	var clap := s.hit(900, 7500, 0.07, 0.3)
	var hat := s.hit(7000, 15000, 0.035, 0.12)
	var tick := s.hit(8000, 15000, 0.01, 0.03)
	var brk := func(b: int) -> bool: return b in [6, 7]
	# camadas sustentadas primeiro; a bateria entra depois do "respiro" (compressão lateral)
	for b in bars:
		var d: int = prog[(b / 2) % 4]
		var full := b >= 8
		for m: int in chord(root + 12, MIN, d, 4):
			s.add(s.note(m, 15.6 * st, {"kind": "saw", "voices": 5 if full else 3, "det": 16.0, "a": 0.01, "s": 0.95, "r": 0.1, "cut0": 700.0 if not full else 5200.0, "cut1": 3000.0 if brk.call(b) else (900.0 if not full else 3600.0), "ctau": 0.9}), at(b, 0), 0.12, (m % 5 - 2) * 0.2)
	for i in s.n:
		if s.stop.v: return
		var t := float(i) / s.sr
		var bar := int(t / (16 * st))
		if bar == 6 or bar == 7:
			continue
		var ph := fmod(t, 4 * st) / (4 * st)
		var g := 0.22 + 0.78 * smoothstep(0.05, 0.62, ph)
		s.L[i] *= g
		s.R[i] *= g
	for b in bars:
		var d: int = prog[(b / 2) % 4]
		var full := b >= 8
		if not brk.call(b):
			pat(kick, "X---x---x---x---", b, 0.95)
			if b >= 2: pat(hat, "--x---x---x---x-", b, 0.26, 0.15)
			if b >= 4: pat(clap, "----x-------x---", b, 0.42)
			for q in [2, 3, 6, 7, 10, 11, 14, 15]:
				s.add(s.note(deg(root - 12, MIN, d), st * 0.85, {"kind": "saw", "a": 0.003, "d": 0.08, "s": 0.5, "r": 0.03, "cut0": 1800.0, "cut1": 320.0, "ctau": 0.06}), at(b, q), 0.46)
		else:
			for i in 16:
				if b == 6 and i % 2: continue
				s.add(clap, at(b, i), 0.08 + 0.018 * (i + 16 * (b - 6)))
		if full: pat(tick, "x.x.x.x.x.x.x.x.", b, 0.14, -0.4)
		for i in 16:       # arpejo
			var k: int = [0, 2, 4, 7, 4, 2, 7, 9, 0, 4, 7, 9, 11, 9, 7, 4][i]
			if b >= 2: s.add(s.note(deg(root + 24, MIN, d + k), st * 0.6, {"kind": "sqr", "a": 0.002, "d": 0.05, "s": 0.2, "r": 0.05, "cut0": 1200.0 + 260.0 * b, "cut1": 700.0}), at(b, i), 0.09, -0.6 if i % 2 else 0.6)
	s.add(s.hit(1200, 14000, 4.0, 32 * st - 0.02, 32 * st - 0.1), at(6, 0), 0.2)
	s.add(s.drum(140, 34, 0.08, 0.7, 1.8, 2.0, 0.4), at(8, 0), 0.7)
	s.add(s.hit(4000, 14000, 0.6, 2.0, 0.0005, "crash"), at(8, 0), 0.25)
	for q: Array in motif([0, 0, 5, 5, 2, 2, 6, 6], [[0, 3], [3, 3], [6, 4], [12, 2], [14, 2], [16, 3], [19, 3], [22, 6]], 4, 11, 12, 8, 16):
		s.add(s.note(deg(root + 24, MIN, q[2]), q[3] * st * 0.9, {"kind": "saw", "voices": 3, "det": 12.0, "a": 0.005, "s": 0.8, "r": 0.1, "cut0": 6500.0, "cut1": 3800.0}), at(q[0], q[1]), 0.20)
	s.echo(st * 3, 0.45, 0.12)


func _pop() -> void:
	var root := 41
	var prog := [0, 5, 3, 4]
	var kick := s.drum(150, 48, 0.03, 0.14, 0.38, 2.2, 0.25)
	var sn := s.hit(600, 9000, 0.09, 0.3)
	var body := s.drum(230, 165, 0.02, 0.06, 0.2)
	var hat := s.hit(7000, 15000, 0.02, 0.07)
	for b in bars:
		var d: int = prog[b % 4]
		var chorus := b >= 8
		pat(kick, "X-----x-X-x-----" if not chorus else "X---x---x---x-x-", b, 0.85)
		if b >= 2:
			pat(sn, "----x-------x---" if b % 8 != 7 else "----x-------x-xx", b, 0.40)
			pat(body, "----x-------x---", b, 0.35)
		pat(hat, "x.x.x.x.x.x.x.x." if chorus else "x-x-x-x-x-x-x-x-", b, 0.17, 0.25)
		for i in 8:
			s.add(s.note(deg(root - 12, MAJ, d) + (12 if i % 4 == 3 else 0), st * 1.6, {"kind": "saw", "a": 0.004, "d": 0.12, "s": 0.55, "r": 0.04, "cut0": 1500.0, "cut1": 420.0, "ctau": 0.08}), at(b, i * 2), 0.42)
		var ch := chord(root + 12, MAJ, d, 4)
		for q in [0, 3, 6, 10, 12]:
			for k in 4: s.add(s.fm(ch[k] + 12, 0.7, 1.0, 1.2, 0.28, 0.12), at(b, q), 0.12, (k - 1.5) * 0.3)
		if chorus:
			for m: int in ch: s.add(s.note(m + 12, 15.5 * st, {"kind": "saw", "voices": 4, "det": 13.0, "a": 0.04, "s": 0.9, "r": 0.15, "cut0": 2600.0}), at(b, 0), 0.07, (m % 3 - 1) * 0.5)
		if chorus and b % 2 == 0:
			for k in 4: s.add(s.fm(deg(root + 36, MAJ, d + [4, 7, 9, 11][k]), 0.6, 3.5, 0.8, 0.2, 0.06), at(b, 8 + k * 2), 0.10, 0.5 - k * 0.3)
	for q: Array in motif(prog, [[0, 2], [2, 2], [4, 3], [7, 3], [10, 2], [12, 3], [16, 2], [18, 2], [20, 3], [23, 5], [28, 2], [30, 2]], 3, 10, 24, 0, 16):
		if q[0] < 8 and q[0] % 4 >= 2: continue
		s.add(s.note(deg(root + 24, MAJ, q[2]), q[3] * st * 0.85, {"kind": "pulse", "voices": 2, "det": 7.0, "a": 0.008, "s": 0.7, "r": 0.08, "cut0": 5000.0, "cut1": 2600.0, "vib": 1.0}), at(q[0], q[1]), 0.24, 0.0)
	s.echo(st * 3, 0.4, 0.12)


func _axe() -> void:
	swing = 0.06
	var root := 45
	var prog := [0, 3, 4, 3]
	var s1 := s.drum(100, 58, 0.04, 0.22, 0.6, 1.8, 0.08)
	var s2 := s.drum(135, 84, 0.04, 0.15, 0.45, 1.8, 0.08)
	var rep := s.drum(420, 330, 0.012, 0.035, 0.12, 1.5, 0.4)
	var sn := s.hit(900, 9000, 0.05, 0.2)
	var shk := s.hit(6500, 14000, 0.02, 0.06, 0.006)
	var br := {"kind": "brass", "voices": 3, "det": 9.0, "a": 0.012, "d": 0.12, "s": 0.7, "r": 0.07, "cut0": 6000.0, "cut1": 2600.0}
	for b in bars:
		pat(s1, "X-------x-----x-", b, 0.8, -0.2)
		pat(s2, "----X-------X-x-", b, 0.7, 0.2)
		pat(rep, "x--x--x---x-x---" if b % 2 == 0 else "x--x--x---x-xxxx", b, 0.34, 0.45)
		pat(sn, "..x..x..x..x..x." if b >= 2 else "------x-------x-", b, 0.25, -0.35)
		pat(shk, "x.x.x.x.x.x.x.x.", b, 0.16, 0.1)
		var d: int = prog[b % 4]
		for q in [[0, 3], [3, 3], [6, 2], [8, 3], [11, 3], [14, 2]]:
			s.add(s.pluck(deg(root - 12, MAJ, d + (4 if q[0] in [6, 14] else 0)), 0.4, 0.55, 0.996), at(b, q[0]), 0.6)
		var ch := chord(root + 24, MAJ, d)
		for q in [2, 5, 6, 10, 13, 14]:
			for k in 3: s.add(s.pluck(ch[k], 0.16, 0.95, 0.98), at(b, q) + k * 0.004, 0.2, -0.45)
		if b >= 4 and b % 2 == 1:
			for q in [8, 11, 14]:
				for k in 3: s.add(s.note(ch[k] - 12, st * 1.6, br), at(b, q), 0.13, 0.35)
	for q: Array in motif(prog, [[0, 2], [3, 1], [4, 2], [6, 2], [8, 3], [12, 3], [18, 2], [20, 2], [22, 2], [24, 6]], 2, 9, 88, 4, 16):
		s.add(s.note(deg(root + 24, MAJ, q[2]), q[3] * st * 0.9, br if q[0] >= 12 else {"kind": "flute", "a": 0.02, "s": 0.9, "r": 0.06, "vib": 1.5}), at(q[0], q[1]), 0.24, 0.1)
	s.room(0.8, 0.16)


# --- trilhas ----------------------------------------------------------------

func _tensao() -> void:
	var root := 38
	var low := {"kind": "saw", "voices": 2, "det": 10.0, "a": 0.004, "d": 0.12, "s": 0.35, "r": 0.06, "cut0": 900.0, "cut1": 240.0, "ctau": 0.09}
	for b in bars:
		for i in 16:
			var m: int = [0, 0, 12, 0, 0, 1, 0, 0, 12, 0, 0, 0, 3, 0, 1, 0][i]
			s.add(s.note(root + m - (2 if b % 4 == 3 else 0), st * 0.8, low), at(b, i), 0.34 * (1.3 if i % 4 == 0 else 0.85), 0.25 if i % 2 else -0.25)
		s.add(s.drum(75, 40, 0.04, 0.2, 0.7, 1.8), at(b, 0), 0.8)
		s.add(s.drum(75, 40, 0.04, 0.2, 0.7, 1.8), at(b, 3), 0.45)
		pat(s.hit(5000, 12000, 0.006, 0.03), "x---x---x---x---", b, 0.12, 0.5)
		var c: Array = [[50, 57, 63], [50, 57, 62], [49, 58, 63], [48, 55, 61]][b % 4]
		for m: int in c:
			s.add(s.note(m, 15 * st, {"kind": "str", "voices": 3, "det": 13.0, "a": 1.1, "s": 1.0, "r": 0.8, "cut0": 500.0, "cut1": 2300.0, "ctau": 1.2}), at(b, 0), 0.15, (m - 56) * 0.07)
		if b % 2 == 1: s.add(s.fm(86 - b % 4, 2.0, 1.41, 1.0, 0.6, 0.2), at(b, 10), 0.09, 0.6)
	s.room(1.7, 0.3)


func _emocao() -> void:
	var root := 48
	var prog := [0, 4, 5, 3, 0, 4, 3, 4]
	for b in bars:
		var d: int = prog[b]
		var ar := [0, 4, 7, 9, 11, 9, 7, 4]
		for i in 8:
			s.add(s.fm(deg(root, MAJ, d + ar[i]), 2.2, 1.0, 0.9, 0.75, 0.25, 0.004), at(b, i * 2) + s.rng.randf() * 0.012, 0.24 * (1.2 if i == 0 else 0.85), -0.2 + i * 0.05)
		s.add(s.fm(deg(root - 12, MAJ, d), 3.0, 1.0, 0.8, 1.2, 0.3), at(b, 0), 0.38)
		for m: int in chord(root + 12, MAJ, d):
			s.add(s.note(m, 15.5 * st, {"kind": "str", "voices": 3, "det": 9.0, "a": 0.8, "s": 1.0, "r": 0.9, "cut0": 1500.0, "vib": 1.0}), at(b, 0), 0.09, (m - 66) * 0.06)
	for q: Array in motif(prog, [[0, 6], [6, 2], [8, 6], [14, 2], [16, 4], [20, 4], [24, 8]], 7, 14, 15, 0, 8):
		s.add(s.note(deg(root, MAJ, q[2]), q[3] * st * 0.98, {"kind": "flute", "a": 0.07, "s": 0.9, "r": 0.25, "vib": 2.5}), at(q[0], q[1]), 0.19, 0.15)
		s.add(s.fm(deg(root, MAJ, q[2]), 1.6, 1.0, 0.7, 0.7, 0.2), at(q[0], q[1]), 0.16, 0.05)
	s.room(1.9, 0.38)


func _comedia() -> void:
	swing = 0.22
	var root := 48
	var prog := [0, 0, 3, 4, 0, 5, 1, 4]
	var wood := s.fm(84, 0.15, 1.7, 1.6, 0.022, 0.015)
	var wood2 := s.fm(79, 0.15, 1.7, 1.6, 0.022, 0.015)
	for b in bars:
		var d: int = prog[b]
		for q in [[0, 0], [8, 4]]:
			s.add(s.note(deg(root - 12, MAJ, d + q[1]), st * 2.0, {"kind": "brass", "a": 0.02, "d": 0.1, "s": 0.6, "r": 0.06, "cut0": 900.0}), at(b, q[0]), 0.5)
		for q in [4, 12]:
			for m: int in chord(root + 12, MAJ, d): s.add(s.pluck(m, 0.2, 0.5, 0.97), at(b, q), 0.28, -0.3)
		pat(wood, "--x---x---x---xx", b, 0.25, 0.4)
		pat(wood2, "x-------x-------", b, 0.2, 0.4)
	for q: Array in motif(prog, [[0, 1], [2, 1], [3, 1], [4, 2], [8, 1], [10, 1], [12, 2], [15, 1], [16, 1], [18, 1], [20, 1], [22, 1], [24, 3]], 3, 11, 41, 0, 8):
		s.add(s.pluck(deg(root + 12, MAJ, q[2]), 0.25, 0.6, 0.975), at(q[0], q[1]), 0.5, 0.1)
		s.add(s.note(deg(root + 12, MAJ, q[2]), st * 0.7, {"kind": "reed", "a": 0.01, "s": 0.6, "r": 0.04, "cut0": 1500.0, "bend": -1.5}), at(q[0], q[1]), 0.15, 0.1)
	s.add(s.note(60, 0.5, {"kind": "reed", "a": 0.02, "s": 0.8, "r": 0.1, "bend": 9.0, "cut0": 2200.0}), at(7, 12), 0.2)
	s.room(0.6, 0.2)


func _vitoria() -> void:
	var root := 48
	var prog := [0, 3, 5, 4, 0, 3, 4, 4]
	var br := {"kind": "brass", "voices": 3, "det": 9.0, "a": 0.02, "d": 0.2, "s": 0.8, "r": 0.12, "cut0": 6000.0, "cut1": 3000.0, "vib": 1.0}
	var kick := s.drum(140, 48, 0.03, 0.16, 0.45, 2.0, 0.2)
	var sn := s.hit(700, 9000, 0.07, 0.28)
	for b in bars:
		var d: int = prog[b]
		pat(kick, "X---x---x---x---", b, 0.75)
		pat(sn, "----x-------x-.." if b % 4 != 3 else "----x---x-x-xxxx", b, 0.4)
		pat(s.hit(6500, 14000, 0.02, 0.07), "x.x.x.x.x.x.x.x.", b, 0.15, 0.2)
		if b % 4 == 0: s.add(s.hit(4000, 14000, 0.7, 2.2, 0.0005, "c"), at(b, 0), 0.25)
		for i in 8: s.add(s.note(deg(root - 12, MAJ, d), st * 1.5, {"kind": "saw", "a": 0.005, "s": 0.6, "r": 0.04, "cut0": 1100.0, "cut1": 500.0}), at(b, i * 2), 0.32)
		for m: int in chord(root + 12, MAJ, d):
			for q in [[0, 3], [3, 3], [6, 9]]: s.add(s.note(m, q[1] * st * 0.9, br), at(b, q[0]), 0.13, (m - 66) * 0.05)
	for q: Array in motif(prog, [[0, 3], [3, 1], [4, 4], [8, 2], [10, 2], [12, 4], [16, 3], [19, 1], [20, 4], [24, 7]], 7, 14, 5, 0, 8):
		s.add(s.note(deg(root + 12, MAJ, q[2]), q[3] * st * 0.92, br), at(q[0], q[1]), 0.30)
		s.add(s.fm(deg(root + 24, MAJ, q[2]), 0.7, 3.5, 0.8, 0.25, 0.07), at(q[0], q[1]), 0.10, 0.4)
	s.room(1.2, 0.25)


func _estrategia() -> void:
	swing = 0.12
	var root := 40
	var walk := [0, 2, 4, 3, 5, 4, 2, 1]
	for b in bars:
		for i in 8:
			var d: int = walk[i] + (3 if b % 4 == 2 else (4 if b % 4 == 3 else 0))
			s.add(s.pluck(deg(root, MIN, d), 0.4, 0.4, 0.993), at(b, i * 2), 0.65)
		pat(s.hit(5000, 13000, 0.02, 0.07), "--x---x---x---x-", b, 0.2, 0.3)
		pat(s.hit(1500, 7000, 0.015, 0.06), "----x-------x---", b, 0.25, -0.2)
		pat(s.drum(110, 55, 0.03, 0.1, 0.3, 1.5), "X-----x---------", b, 0.6)
		for q in [3, 11]:
			for m: int in chord(root + 24, MIN, [0, 0, 3, 4][b % 4], 4): s.add(s.fm(m, 0.5, 1.0, 1.4, 0.16, 0.08), at(b, q), 0.10, 0.25)
	for q: Array in motif([0, 0, 3, 4], [[2, 2], [4, 1], [6, 3], [11, 1], [12, 4], [20, 1], [22, 2], [26, 5]], 3, 10, 62, 0, 8):
		s.add(s.fm(deg(root + 24, MIN, q[2]), 0.9, 4.0, 1.1, 0.25, 0.07), at(q[0], q[1]), 0.2, -0.2)
	s.echo(st * 3, 0.4, 0.18)
	s.room(1.0, 0.2)


func _romance() -> void:
	var root := 45
	var prog := [0, 5, 3, 4, 0, 2, 3, 4]
	for b in bars:
		var d: int = prog[b]
		var ar := [0, 4, 7, 9, 7, 4, 9, 7]
		for i in 8: s.add(s.pluck(deg(root, MAJ, d + ar[i]), 1.4, 0.55, 0.997), at(b, i * 2) + s.rng.randf() * 0.01, 0.32, -0.25 + 0.06 * i)
		s.add(s.pluck(deg(root - 12, MAJ, d), 2.2, 0.35, 0.998), at(b, 0), 0.55)
		for m: int in chord(root + 12, MAJ, d): s.add(s.note(m, 15.5 * st, {"kind": "str", "voices": 3, "det": 8.0, "a": 0.7, "s": 1.0, "r": 0.8, "cut0": 1200.0}), at(b, 0), 0.07, (m - 62) * 0.06)
		pat(s.hit(5000, 11000, 0.03, 0.1, 0.02), "x---.---x---.---", b, 0.08, 0.3)
	for q: Array in motif(prog, [[0, 4], [4, 2], [6, 6], [12, 4], [18, 2], [20, 4], [24, 7]], 7, 14, 29, 0, 8):
		s.add(s.pluck(deg(root + 12, MAJ, q[2]), 1.2, 0.7, 0.997), at(q[0], q[1]), 0.36, 0.15)
		s.add(s.note(deg(root + 12, MAJ, q[2]), q[3] * st, {"kind": "flute", "a": 0.06, "s": 0.8, "r": 0.2, "vib": 2.0}), at(q[0], q[1]), 0.10, 0.15)
	s.room(1.5, 0.3)
