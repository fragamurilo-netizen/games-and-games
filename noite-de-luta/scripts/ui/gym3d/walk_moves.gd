extends RefCounted
## Poses de quem treina e vive fora da luta, no mesmo formato da caminhada (`Gait.solve`). O que existe gravado sai da
## captura; levantar peso, sentar e cair no sprawl são montados por cima do esqueleto, com os pés no lugar.
## `n` é o lado direito (+Z) e `f` o esquerdo; quem é canhoto recebe o espelho.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const ANKLES := [Capture.HIP, Capture.R_ANKLE, Capture.L_ANKLE]
## Base da guarda: onde pisam o pé da frente (esquerdo) e o de trás, em pernas.
const LEAD := Vector3(0.33, 0.0, -0.13)
const REAR := Vector3(-0.33, 0.0, 0.15)
## Golpe do treino: trecho gravado, mão que bate (0 direita, 1 esquerda, -1 perna), altura e lado do alvo no saco, peso
## do impacto, quadros de preparo e segundos até o contato (os mesmos tempos da luta). `lift` é a altura do pé no
## contato, em pernas; `flip` bate com a perna da frente, na troca de base; `bend` transforma o gesto em cotovelo ou joelho.
const STRIKES := {
	"jab": {"clip": "jab", "hand": 1, "y": 0.0, "z": -0.10, "power": 0.55, "lead_in": 13.0, "t": 0.15},
	"jab_corpo": {"clip": "jab_corpo", "hand": 1, "y": -1.35, "z": -0.10, "power": 0.55, "lead_in": 14.0, "t": 0.18},
	"direto": {"clip": "direto", "hand": 0, "y": -0.05, "z": 0.12, "power": 0.9, "lead_in": 15.0, "t": 0.19},
	"direto_corpo": {"clip": "direto_corpo", "hand": 0, "y": -1.40, "z": 0.12, "power": 0.85, "lead_in": 15.0, "t": 0.21},
	"gancho": {"clip": "gancho", "hand": 1, "y": 0.0, "z": -0.62, "power": 0.95, "lead_in": 15.0, "t": 0.21},
	"gancho_tras": {"clip": "gancho_tras", "hand": 0, "y": 0.0, "z": 0.62, "power": 1.0, "lead_in": 15.0, "t": 0.22},
	"overhand": {"clip": "overhand", "hand": 0, "y": 0.10, "z": 0.34, "power": 1.15, "lead_in": 17.0, "t": 0.25},
	"upper": {"clip": "uppercut_tras", "hand": 0, "y": -0.72, "z": 0.10, "power": 0.9, "lead_in": 14.0, "t": 0.21},
	"upper_frente": {"clip": "uppercut", "hand": 1, "y": -0.70, "z": -0.12, "power": 0.8, "lead_in": 14.0, "t": 0.20},
	"corpo": {"clip": "gancho_corpo", "hand": 1, "y": -1.55, "z": -0.55, "power": 0.95, "lead_in": 15.0, "t": 0.22},
	"corpo_tras": {"clip": "gancho_corpo_tras", "hand": 0, "y": -1.55, "z": 0.55, "power": 1.0, "lead_in": 15.0, "t": 0.23},
	"cotovelo": {"clip": "gancho_tras", "hand": 0, "y": 0.05, "z": 0.42, "power": 0.95, "lead_in": 15.0, "t": 0.22, "bend": "cotovelo"},
	"cotovelo_frente": {"clip": "gancho", "hand": 1, "y": 0.05, "z": -0.42, "power": 0.85, "lead_in": 15.0, "t": 0.21, "bend": "cotovelo"},
	"chute": {"clip": "circular", "hand": -1, "y": -1.5, "z": 0.3, "power": 1.5, "lead_in": 20.0, "t": 0.30, "lift": 1.24},
	"chute_alto": {"clip": "circular", "hand": -1, "y": -0.2, "z": 0.3, "power": 1.5, "lead_in": 21.0, "t": 0.33, "lift": 1.62},
	"chute_baixo": {"clip": "circular", "hand": -1, "y": -3.0, "z": 0.3, "power": 1.25, "lead_in": 18.0, "t": 0.25, "lift": 0.62},
	"chute_frente": {"clip": "circular", "hand": -1, "y": -1.5, "z": 0.3, "power": 1.2, "lead_in": 20.0, "t": 0.30, "lift": 1.24, "flip": true},
	"alto_frente": {"clip": "circular", "hand": -1, "y": -0.2, "z": 0.3, "power": 1.2, "lead_in": 21.0, "t": 0.33, "lift": 1.62, "flip": true},
	"baixo_frente": {"clip": "circular", "hand": -1, "y": -3.0, "z": 0.3, "power": 1.0, "lead_in": 18.0, "t": 0.25, "lift": 0.62, "flip": true},
	"frontal": {"clip": "frontal", "hand": -1, "y": -1.6, "z": 0.0, "power": 1.3, "lead_in": 19.0, "t": 0.28},
	"frontal_frente": {"clip": "frontal", "hand": -1, "y": -1.6, "z": 0.0, "power": 1.1, "lead_in": 19.0, "t": 0.26, "flip": true},
	"lateral": {"clip": "lateral", "hand": -1, "y": -1.3, "z": 0.0, "power": 1.3, "lead_in": 20.0, "t": 0.31, "flip": true},
	"joelho": {"clip": "frontal", "hand": -1, "y": -1.5, "z": 0.1, "power": 1.2, "lead_in": 16.0, "t": 0.24, "bend": "joelho"},
}
const GUARDS := ["boxe_a", "boxe_c", "solto_b", "boxe_b"]


static func seconds_to_hit(name: String) -> float:
	return float((STRIKES[name] as Dictionary).t)


static func pose(w: RefCounted) -> Dictionary:
	var r: Rig2D = w.rig
	var u: float = w.u
	var d: Dictionary = w.act_data
	var t: float = w.act_t
	match String(w.act):
		"guarda":
			return _flip(_guard(r, u, w.clock), r)
		"golpe":
			return _flip(_strike(w, r, u, String(d.k), t, d), r)
		"esquiva":
			return _flip(_slip(r, u, w.clock, t, float(d.get("side", 1.0))), r)
		"sombra":
			return Cena3D.pose(r, u, String(d.get("clip", "sombra_a")), w.clock)
		"aquece":
			return Cena3D.pose(r, u, String(d.get("clip", "aquece_ombros")), w.clock)
		"corre":
			return _run(r, u, w.clock, float(d.get("rate", 1.5)))
		"corda":
			return _rope(r, u, w.clock, d)
		"manopla":
			return _pads(r, u, w.clock, d)
		"segura":
			return _hug(w, r, u, w.clock, d)
		"pera":
			return _roll(w, r, u, w.clock, d)
		"ajoelha":
			return _kneel(r, u, w.clock, t, d)
		"agacha":
			return _squat(r, u, float(d.get("k", 0.0)), float(d.get("effort", 0.0)))
		"rosca":
			return _curl(r, u, w.clock, float(d.get("k", 0.5 - 0.5 * cos(w.clock * 2.4))))
		"supino":
			return _bench(r, u, float(d.get("k", 0.0)), d)
		"senta":
			return _sit(r, u, w.clock, d)
		"sprawl":
			return _sprawl(r, u, float(d.get("k", 0.0)), w.clock)
		"cruza":
			return _folded(r, u, w.clock, w.wait)
		"cintura":
			return _akimbo(r, u, w.clock, w.wait)
		"fala":
			return _speech(r, u, w.clock, w.wait, float(w.talk))
		"celular":
			return _phone(r, u, w.clock, w.wait)
		"encara":
			return _stare(r, u, w.clock, t, d)
		"muque":
			return _flex(r, u, w.clock, t, d)
		"plateia":
			return _raise(r, u, w.clock, t)
		"orelha":
			return _listen(r, u, w.clock, t)
		"aponta":
			return _point(r, u, w.clock, t, d)
		"quieto":
			return _hush(r, u, w.clock, t, d)
		"aperto":
			return _shake(r, u, w.clock, t, d)
		"empurra":
			return _shove(r, u, w.clock, t)
		"cambaleia":
			return _reel(r, u, w.clock, t)
		"mesa":
			return _table(r, u, w.clock, t, d, float(w.talk))
		"banho":
			return _bath(r, u, w.clock, d)
		"toalha":
			return _towel(r, u, w.clock, d)
		"anota":
			return _watch(r, u, w.clock, w.wait)
		"separa":
			return _part(r, u, w.clock, t, d)
		"peito":
			return _heart(r, u, w.clock, t)
		"baixa":
			return _bowed(r, u, w.clock, t)
		"foto":
			return _shutter(r, u, w.clock, w.wait)
		"calmo":
			return _easy(r, u, w.clock, w.wait, float(w.talk))
		"deita":
			return _lie(r, u, w.clock, d)
		"come":
			return _eat(r, u, w.clock, w.wait, d)
		"entrega":
			return _award(r, u, w.clock, t, d)
		"morde":
			return _bite(r, u, w.clock, t)
		"ergue":
			return _show(r, u, w.clock, t)
	return Cena3D.stand(r, u, w.clock, w.wait)


# --- Andar ------------------------------------------------------------------------------------

## Passada gravada de cada jeito de andar. `apressado` é o passo largo de quem atravessa o salão.
const GAITS := {"passeio": "confiante", "apressado": "largo", "equipe": "comum_firme", "concentrado": "confiante", "calmo": "calmo_firme"}


static func pace(r: Rig2D, u: float, entry: String) -> float:
	var c := Capture.clip(String(GAITS.get(entry, "comum_firme")))
	return Gait.legs(r, u) * float(c.stride) * 60.0 / float(c.n)


## Corpo inteiro depois de `moved` unidades andadas. O avanço da bacia é o da gravação: o pé de apoio não escorrega
## em nenhuma velocidade. `still` leva a pose para a espera quando ele para.
static func walk(r: Rig2D, u: float, entry: String, moved: float, still: float, clock: float, wait: int) -> Dictionary:
	var name := String(GAITS.get(entry, "comum_firme"))
	var c := Capture.clip(name)
	var leg := Gait.legs(r, u)
	var stride := float(c.stride) * leg
	var cycle := fposmod(moved / stride + float(r.manner.get("phase", 0.0)) * 0.61, 1.0)
	var t := cycle * float(c.n)
	var f := Capture.read(c, t, true, 20)
	var lead := Capture.advance(c, t) * leg - stride * cycle
	var sole := 0.12 * u
	var root := Vector3(lead, 0, 0)
	var out := Cena3D._body(f, r)
	var calm := float(Gait.SWAY.get(name, 0.22))
	out.pelvis = Capture.frame(f[Capture.HIP_F].lerp(Vector3.RIGHT, calm), f[Capture.HIP_U].lerp(Vector3.UP, calm))
	out.look = f[Capture.HEAD_F].lerp(Vector3.RIGHT, 0.45).normalized()
	out.crown = f[Capture.HEAD_U].lerp(Vector3.UP, 0.5).normalized()
	out.hip = root + Vector3(0, sole + (f[Capture.HIP].y - 0.165) * leg, f[Capture.HIP].z * leg * 0.8)
	var centre := root - Vector3(f[Capture.HIP].x * leg, 0, 0)
	for near: bool in [true, false]:
		var ank := f[Capture.R_ANKLE if near else Capture.L_ANKLE]
		var spot := centre + Vector3(ank.x * leg, sole + maxf(0.0, ank.y - 0.052) * leg, ank.z * leg + (0.10 if near else -0.10) * u)
		var tip := spot + f[Capture.R_FOOT if near else Capture.L_FOOT].normalized() * 0.55 * u
		tip.y = maxf(tip.y, 0.02 * u)
		out["nl" if near else "fl"] = [f[Capture.R_THIGH if near else Capture.L_THIGH].normalized(), spot, tip]
	if still > 0.0:
		return Cena3D.step(out, Cena3D.stand(r, u, clock, wait), still, u)
	return out


# --- Ferramentas -----------------------------------------------------------------------------

static func _mix(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.0005:
		return a
	var out := PackedVector3Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = a[i].lerp(b[i], w) if i in ANKLES else Capture._toward(a[i], b[i], w)
	return out


## Da gravação para a pose, com a bacia e os pés no palco. `shift` anda com o corpo todo (em pernas).
static func _from_fields(f: PackedVector3Array, r: Rig2D, u: float, shift := Vector3.ZERO, heel := 0.11) -> Dictionary:
	var leg := Gait.legs(r, u)
	var sole := 0.12 * u
	var out := Cena3D._body(f, r)
	out.hip = Vector3((f[Capture.HIP].x + shift.x) * leg, sole + (f[Capture.HIP].y - 0.185) * leg, (f[Capture.HIP].z + shift.z) * leg)
	for near: bool in [true, false]:
		var ank := f[Capture.R_ANKLE if near else Capture.L_ANKLE]
		var spot := Vector3((ank.x + shift.x) * leg, sole + maxf(0.0, ank.y - heel) * leg, (ank.z + shift.z) * leg)
		var tip := spot + f[Capture.R_FOOT if near else Capture.L_FOOT].normalized() * 0.55 * u
		tip.y = maxf(tip.y, 0.02 * u)
		out["nl" if near else "fl"] = [f[Capture.R_THIGH if near else Capture.L_THIGH].normalized(), spot, tip]
	return out


## Canhoto: a mesma cena no espelho.
static func _flip(p: Dictionary, r: Rig2D) -> Dictionary:
	if r.lead() == "f":
		return p
	return mirror(p)


static func mirror(p: Dictionary) -> Dictionary:
	var v := func(a: Vector3) -> Vector3: return Vector3(a.x, a.y, -a.z)
	var out := p.duplicate()
	for key: String in ["hip", "spine", "look", "crown"]:
		out[key] = v.call(p[key])
	for key: String in ["chest", "pelvis"]:
		var b: Basis = p[key]
		out[key] = Capture.frame(v.call(b.x), v.call(b.y))
	for pair: Array in [["nl", "fl"], ["fl", "nl"], ["na", "fa"], ["fa", "na"]]:
		var bones: Array = []
		for one: Vector3 in p[pair[1]]:
			bones.append(v.call(one))
		out[pair[0]] = bones
	if p.has("aims"):
		var aims: Array = [null, null]
		for s in 2:
			var mark: Variant = p.aims[1 - s]
			if mark != null:
				var copy: Array = (mark as Array).duplicate()
				copy[0] = v.call(copy[0])
				if copy.size() > 2:
					copy[2] = v.call(copy[2])
				aims[s] = copy
		out.aims = aims
	if p.has("open"):
		out.open = [p.open[1], p.open[0]]
	if p.has("dorsal"):
		var grip: Array = [null, null]
		for s in 2:
			if p.dorsal[1 - s] != null:
				grip[s] = v.call(p.dorsal[1 - s])
		out.dorsal = grip
	return out


## Uma pose parada montada na mão: bacia, inclinação e pés. Os braços entram por `aims`.
static func _base(r: Rig2D, u: float, hip: Vector3, lean: float, feet: Array, turn := 0.0) -> Dictionary:
	var tilt := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, -lean)
	var legs := {}
	for s in 2:
		var spot: Vector3 = feet[s]
		var flank := 1.0 if s == 0 else -1.0
		var out := 0.20 * flank
		var aim := (spot - hip).normalized()
		legs["n" if s == 0 else "f"] = [(aim + Vector3(0.55, 0.0, 0.12 * flank)).normalized(), spot, spot + Vector3(0.53, -0.10, out) * u]
	return {"hip": hip, "spine": tilt.y, "chest": tilt, "pelvis": Basis(Vector3.UP, turn * 0.6) * Basis(Vector3.BACK, -lean * 0.55),
		"look": Vector3.RIGHT, "crown": Vector3.UP.lerp(tilt.y, 0.5), "nl": legs.n, "fl": legs.f,
		"na": [Vector3(0.15, -1.0, 0.12).normalized(), Vector3(0.45, -0.9, 0.0).normalized()],
		"fa": [Vector3(0.15, -1.0, -0.12).normalized(), Vector3(0.45, -0.9, 0.0).normalized()], "open": [0.2, 0.2]}


static func _stand_feet(r: Rig2D, u: float, wide := 0.20, ahead := 0.0) -> Array:
	var leg := Gait.legs(r, u)
	return [Vector3(ahead * leg, 0.12 * u, wide * leg), Vector3(-ahead * leg, 0.12 * u, -wide * leg)]


# --- Em pé, socos e chutes -------------------------------------------------------------------

static func _guard_fields(r: Rig2D, clock: float) -> PackedVector3Array:
	var own := float(r.manner.get("phase", 0.0))
	var name: String = GUARDS[absi(int(own * 10.0)) % GUARDS.size()]
	var c := Capture.clip(name)
	var f := Capture._level(c, Capture.read(c, clock * 60.0 + own * 37.0, true, 20))
	# O pé fica onde pisou: a gravação dá só o vaivém do calcanhar e o balanço do corpo por cima.
	var mid := (f[Capture.R_ANKLE] + f[Capture.L_ANKLE]) * 0.5
	f[Capture.HIP] = Vector3((f[Capture.HIP].x - mid.x) * 0.45, lerpf(f[Capture.HIP].y, 1.09, 0.4), (f[Capture.HIP].z - mid.z) * 0.45)
	f[Capture.R_ANKLE] = REAR + Vector3(0, lerpf(0.15, f[Capture.R_ANKLE].y, 0.45), 0)
	f[Capture.L_ANKLE] = LEAD + Vector3(0, lerpf(0.11, f[Capture.L_ANKLE].y, 0.25), 0)
	f[Capture.R_FOOT] = Vector3(0.66, -0.52, 0.50).normalized()
	f[Capture.L_FOOT] = Vector3(0.93, -0.24, 0.10).normalized()
	return f


static func _guard(r: Rig2D, u: float, clock: float) -> Dictionary:
	var out := _from_fields(_guard_fields(r, clock), r, u)
	out.open = [0.02, 0.02]
	return out


static func _strike(w: RefCounted, r: Rig2D, u: float, k: String, t: float, d: Dictionary) -> Dictionary:
	var s: Dictionary = STRIKES[k]
	var c := Capture.clip(String(s.clip), int(d.get("pick", 0)))
	var base := _guard_fields(r, w.clock)
	var hit := float(c.hit)
	var lead_in := float(s.lead_in)
	var wait := float(s.t)
	var past := t - wait
	# Até o contato a gravação corre no tempo do golpe; depois dele, no tempo do corpo.
	var frame := hit - lead_in * (1.0 - t / wait) if past < 0.0 else hit + past * 60.0
	var kick := int(s.hand) < 0
	# A luva para no saco: a gravação é de golpe no ar, então depois do contato ela volta mais devagar.
	if past > 0.0 and not kick:
		frame = hit + past * 60.0 * 0.72
	var out_at := 0.42 if kick else 0.20
	var weight := smoothstep(0.0, wait * 0.55, t) * (1.0 - smoothstep(out_at * 0.35, out_at + 0.16, past))
	var f := Capture.read(c, frame, false, 20)
	var mixed: PackedVector3Array
	if kick:
		if s.has("lift"):
			# A gravação é alta; o mesmo giro de quadril serve à coxa e à costela com o pé mais baixo.
			var k_up := (float(s.lift) - 0.13) / 1.47
			f[Capture.R_ANKLE].y = 0.13 + (f[Capture.R_ANKLE].y - 0.13) * k_up
			f[Capture.R_THIGH].y *= lerpf(0.45, 1.0, clampf(k_up, 0.0, 1.0))
		if String(s.get("bend", "")) == "joelho":
			var fold := smoothstep(0.15, 0.9, t / wait) * (1.0 - smoothstep(0.04, 0.26, past))
			var knee := f[Capture.HIP] + (f[Capture.R_THIGH] * Vector3(1.0, 1.0, 0.5) + Vector3(0.1, 0.35, 0.0)).normalized() * 0.5
			f[Capture.R_ANKLE] = f[Capture.R_ANKLE].lerp(knee + Vector3(-0.20, -0.44, 0.02), fold)
			f[Capture.R_THIGH] = f[Capture.R_THIGH].lerp((knee - f[Capture.HIP]).normalized(), fold)
			f[Capture.R_FOOT] = f[Capture.R_FOOT].lerp(Vector3(0.25, -0.95, 0.0), fold)
		# O pé de apoio é a âncora: o corpo passa por cima dele.
		var drift := LEAD - Vector3(f[Capture.L_ANKLE].x, 0, f[Capture.L_ANKLE].z)
		for n: int in [Capture.HIP, Capture.R_ANKLE, Capture.L_ANKLE]:
			f[n] += drift
		mixed = _mix(base, f, weight)
	else:
		var feet := [base[Capture.R_ANKLE], base[Capture.L_ANKLE], base[Capture.R_FOOT], base[Capture.L_FOOT]]
		var mid := (f[Capture.R_ANKLE] + f[Capture.L_ANKLE]) * 0.5
		f[Capture.HIP] = Vector3((f[Capture.HIP].x - mid.x) * 0.9 + 0.05, lerpf(f[Capture.HIP].y, 1.08, 0.5), (f[Capture.HIP].z - mid.z) * 0.8)
		mixed = _mix(base, f, weight)
		mixed[Capture.R_ANKLE] = feet[0]
		mixed[Capture.L_ANKLE] = feet[1]
		mixed[Capture.R_FOOT] = feet[2]
		mixed[Capture.L_FOOT] = feet[3]
		if int(s.hand) == 0:
			# O pé de trás gira na ponta com a mão de trás.
			mixed[Capture.R_ANKLE].y += 0.085 * weight
			mixed[Capture.R_FOOT] = Capture._toward(mixed[Capture.R_FOOT], Vector3(0.72, -0.68, 0.05), weight)
	var out := _from_fields(mixed, r, u)
	out.open = [0.0, 0.0]
	out.strain = weight * 0.55
	var elbow := String(s.get("bend", "")) == "cotovelo"
	if elbow:
		# Cotovelo: o braço sobe como no gancho, a mão volta ao peito e o corpo entra junto.
		out.hip = (out.hip as Vector3) + Vector3(0.42, 0.0, 0.0) * u * weight
		var key := "na" if int(s.hand) == 0 else "fa"
		var flank := 1.0 if int(s.hand) == 0 else -1.0
		var bones: Array = out[key]
		var upper := Capture._toward((bones[0] as Vector3).normalized(), Vector3(0.93, 0.18, 0.30 * flank).normalized(), weight)
		out[key] = [upper, Capture._toward((bones[1] as Vector3).normalized(), Vector3(-0.50, 0.10, -0.86 * flank).normalized(), weight)]
	if bool(s.get("flip", false)):
		# Perna da frente: troca de base no ar, que é o corpo no espelho durante o golpe.
		out = Cena3D.step(_from_fields(base, r, u), mirror(out), smoothstep(0.0, 1.0, weight), u) if weight < 0.995 else mirror(out)
		out.strain = weight * 0.55
		out.open = [0.0, 0.0]
	if d.has("target") and not kick and not elbow:
		# O alvo vem no mundo; o canhoto resolve no espelho.
		var local: Vector3 = (w.root as Node3D).global_transform.affine_inverse() * (d.target as Vector3)
		if r.lead() != "f":
			local.z = -local.z
		var press := smoothstep(-0.10, 0.0, past) * (1.0 - smoothstep(0.03, 0.16, past))
		var aims: Array = [null, null]
		aims[int(s.hand)] = [local, press]
		out.aims = aims
	return out


## Sai da linha do golpe: dobra os joelhos, a cabeça passa por fora e volta com a guarda alta.
static func _slip(r: Rig2D, u: float, clock: float, t: float, side: float) -> Dictionary:
	var p := _guard(r, u, clock)
	var w := smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.26, 0.52, t))
	var lean := Basis(Vector3.RIGHT, 0.52 * side * w) * Basis(Vector3.BACK, -0.24 * w)
	p.hip = (p.hip as Vector3) + Vector3(-0.05, -0.34, -0.20 * side) * u * w
	p.spine = (lean * (p.spine as Vector3)).normalized()
	p.chest = lean * (p.chest as Basis)
	p.look = (p.look as Vector3).lerp(Vector3.RIGHT, w).normalized()
	p.crown = (p.crown as Vector3).lerp((lean * Vector3.UP).lerp(Vector3.UP, 0.4), w).normalized()
	for key: String in ["na", "fa"]:
		var bones: Array = p[key]
		p[key] = [(lean * (bones[0] as Vector3)).normalized(), (lean * (bones[1] as Vector3)).normalized()]
	return p


static func _run(r: Rig2D, u: float, clock: float, rate: float) -> Dictionary:
	return Cena3D.pose(r, u, "aquece_corre", clock * rate)


## Pulando corda: pulinho curto, mãos na cintura girando. `turn`: voltas da corda (no inteiro ela está embaixo do pé);
## `rest` 1 segura a corda parada, esperando começar.
static func _rope(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var turn := float(d.get("turn", clock * 2.15))
	var rest := float(d.get("rest", 0.0))
	var phase := turn - roundf(turn)
	var hop := maxf(0.0, cos(phase * PI * 2.0) - 0.12) * 0.34 * u * (1.0 - rest)
	var leg := Gait.legs(r, u)
	var give := (1.0 - clampf(hop / (0.30 * u), 0.0, 1.0)) * 0.035 * leg
	var hip := Vector3(0.05 * u, 0.12 * u + leg * 0.965 - give + hop, 0)
	var feet := _stand_feet(r, u, 0.085)
	for s in 2:
		feet[s].y += hop + 0.10 * u * (1.0 - rest)
	var p := _base(r, u, hip, 0.05, feet)
	for key: String in ["nl", "fl"]:
		var step: Array = p[key]
		step[2] = (step[1] as Vector3) + Vector3(0.45, lerpf(-0.28, -0.10, rest), 0.04) * u
		step[2].y = maxf(step[2].y, 0.02 * u + hop)
	var spin := -turn * TAU - PI * 0.5
	p.aims = [[hip + Vector3(0.42 + 0.10 * cos(spin), 0.72 + 0.10 * sin(spin), 1.62) * u, 1.0], [hip + Vector3(0.42 + 0.10 * cos(spin), 0.72 + 0.10 * sin(spin), -1.62) * u, 1.0]]
	p.open = [0.05, 0.05]
	return p


## Segurando as manoplas: joelhos soltos, palmas para quem bate. `aims_at` [direita, esquerda] no mundo desloca cada uma.
static func _pads(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var sway := sin(clock * 2.1) * 0.05
	var feet := _stand_feet(r, u, 0.17, -0.20)
	var give := float(d.get("give", 0.0))
	var hip := Vector3((-0.05 - 0.20 * give) * u, 0.12 * u + leg * 0.935, sway * u)
	var p := _base(r, u, hip, 0.03 - 0.16 * give, feet)
	var neck := hip + (p.spine as Vector3) * r.torso_length * u
	var rest := [Vector3(1.55, -0.10, 0.62), Vector3(1.55, -0.10, -0.62)]
	var marks: Array = d.get("marks", [null, null])
	var aims: Array = [null, null]
	for s in 2:
		var spot: Vector3 = neck + (marks[s] if marks[s] != null else rest[s]) * u
		spot.x -= 0.35 * give * u
		aims[s] = [spot, 1.0]
	p.aims = aims
	p.open = [0.8, 0.8]
	p.dorsal = [Vector3.LEFT, Vector3.LEFT]
	return p


## Batendo pera: cotovelos altos, punhos girando em círculo curto na frente da boca. `beats` [direita, esquerda] conta
## os compassos desde o último soco de cada mão; em zero o punho está no couro. `ball`: a pera no mundo.
static func _roll(w: RefCounted, r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var feet := _stand_feet(r, u, 0.17, -0.10)
	var bob := sin(clock * 5.2) * 0.025
	var hip := Vector3(0.02 * u, 0.12 * u + leg * (0.962 + 0.006 * bob), bob * u)
	var beats: Array = d.get("beats", [9.0, 9.0])
	var lead := 0.0
	for s in 2:
		lead += (1.0 if s == 0 else -1.0) * exp(-4.0 * float(beats[s]))
	var p := _base(r, u, hip, 0.07, feet, 0.16 * lead)
	var neck := hip + (p.spine as Vector3) * r.torso_length * u
	var mark := neck + Vector3(1.9, 0.55, 0.0) * u
	if d.get("ball") is Vector3:
		mark = (w.root as Node3D).global_transform.affine_inverse() * (d.ball as Vector3)
	p.aims = []
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var t := float(beats[s])
		# Um soco leva quase um compasso e meio para voltar ao ponto: o punho desce, recua e sobe.
		var turn := minf(t / 1.5, 1.0)
		var a := TAU * turn
		var ring := Vector3(-0.34 * (1.0 - cos(a)) * 0.5, -0.24 * sin(a), 0.0)
		var wait := Vector3(-0.30 + 0.03 * sin(clock * 6.0 + s * PI), 0.02, 0.0)
		var at := mark + (ring.lerp(wait, smoothstep(0.75, 1.0, turn)) + Vector3(-0.55, 0.0, 0.15 * flank)) * u
		p.aims.append([at, 1.0, Vector3(-0.15, -0.35, 1.0 * flank)])
	p.open = [0.0, 0.0]
	p.look = (mark - (neck + Vector3.UP * 0.9 * u)).normalized()
	return p


## Segurando o saco por trás: ombro colado, braços em volta, uma perna lá atrás para aguentar.
static func _hug(w: RefCounted, r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var give := 0.0
	var mid := Vector3(1.6 * u, 0.0, 0.0)
	if d.get("bag") is Node3D:
		give = float(d.bag.dent)
		mid = (w.root as Node3D).global_transform.affine_inverse() * (d.bag.middle() as Vector3)
	var feet := [Vector3(-0.50 * leg, 0.12 * u, 0.20 * leg), Vector3(0.10 * leg, 0.12 * u, -0.16 * leg)]
	var hip := Vector3((-0.10 - 0.10 * give) * u, 0.12 * u + leg * 0.915, 0.04 * sin(clock * 2.0) * u)
	var p := _base(r, u, hip, 0.20 - 0.10 * give, feet)
	var neck := hip + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[Vector3(mid.x + 0.20 * u, neck.y - 0.75 * u, mid.z + 0.86 * u), 1.0, Vector3(0.1, -0.5, 1.0)], [Vector3(mid.x + 0.20 * u, neck.y - 1.15 * u, mid.z - 0.86 * u), 1.0, Vector3(0.1, -0.5, -1.0)]]
	p.open = [0.55, 0.55]
	p.look = Vector3(1.0, 0.02, 0.42).normalized()
	p.strain = 0.35 + 0.4 * give
	return p


# --- Força ------------------------------------------------------------------------------------

## Agachamento com a barra nas costas. `k` 0 em pé, 1 lá embaixo.
static func _squat(r: Rig2D, u: float, k: float, effort: float) -> Dictionary:
	var leg := Gait.legs(r, u)
	var feet := _stand_feet(r, u, 0.21)
	var hip := Vector3(lerpf(0.0, -0.95, k) * u, 0.12 * u + leg * lerpf(0.985, 0.53, k), 0)
	var p := _base(r, u, hip, lerpf(0.06, 0.58, k), feet)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var key := "nl" if s == 0 else "fl"
		p[key] = [Vector3(lerpf(0.10, 1.0, k), lerpf(-1.0, -0.22, k), 0.30 * flank * k).normalized(), feet[s], (feet[s] as Vector3) + Vector3(0.50, -0.10, 0.24 * flank) * u]
	var neck := hip + (p.spine as Vector3) * r.torso_length * u
	var bar := neck + (p.chest as Basis) * Vector3(-0.42, 0.02, 0.0) * u
	p.bar = bar
	p.aims = [[bar + Vector3(0.10, 0.02, 1.95) * u, 1.0, Vector3(-0.5, -0.9, 0.35)], [bar + Vector3(0.10, 0.02, -1.95) * u, 1.0, Vector3(-0.5, -0.9, -0.35)]]
	p.open = [0.02, 0.02]
	p.look = Vector3(1.0, 0.10, 0.0).normalized()
	p.crown = Vector3.UP
	p.strain = effort
	return p


## Um joelho no chão. `reach` de 0 a 1: as duas mãos descem até a lona na frente do pé.
static func _kneel(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var down := smoothstep(0.0, 0.9, t)
	d["deep"] = lerpf(float(d.get("deep", 0.0)), float(d.get("reach", 0.0)), 0.06)
	var deep := smoothstep(0.0, 1.0, float(d.deep))
	var hip := Vector3(-0.10 * leg * down, 0.12 * u + leg * (lerpf(0.985, 0.52, down) - 0.05 * deep) + 0.012 * u * sin(clock * 1.7), 0.0)
	var feet := [Vector3(0.40 * leg * down, 0.12 * u, 0.14 * leg), Vector3(-0.60 * leg * down, lerpf(0.12, 0.30, down) * u, -0.13 * leg)]
	var p := _base(r, u, hip, lerpf(0.04, 0.16 + 0.72 * deep, down), feet)
	p.nl = [Vector3(1.0, 0.35, 0.14).normalized(), feet[0], (feet[0] as Vector3) + Vector3(0.54, -0.10, 0.10) * u]
	p.fl = [Vector3(0.55, -1.0, -0.05).lerp(Vector3(0.55, 0.0, -0.12), 1.0 - down).normalized(), feet[1], (feet[1] as Vector3) + Vector3(0.10, -0.26 * down, -0.02) * u]
	var knee := (hip + (feet[0] as Vector3)) * 0.5 + Vector3(0.34 * leg, 0.10 * leg, 0.0)
	var floor_ := Vector3(1.02 * leg, 0.20 * u, 0.0)
	var aims: Array = []
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		aims.append([(knee + Vector3(-0.05 * s, 0.12, 0.10 * flank) * u).lerp(floor_ + Vector3(0.0, 0.0, 0.34 * flank) * u, deep), down, Vector3(-0.2, -0.6, 0.9 * flank)])
	p.aims = aims
	p.look = Vector3(1.0, lerpf(-0.9, -1.5, deep) * down, 0.0).normalized()
	p.open = [0.25, 0.25]
	return p


static func _curl(r: Rig2D, u: float, clock: float, k: float) -> Dictionary:
	var leg := Gait.legs(r, u)
	var hip := Vector3(0, 0.12 * u + leg * 0.97, 0)
	var p := _base(r, u, hip, -0.03 + 0.03 * k, _stand_feet(r, u, 0.13))
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		var own := k if s == 0 else 1.0 - k
		p["na" if s == 0 else "fa"] = [Vector3(0.10 + 0.12 * own, -1.0, 0.13 * flank).normalized(), Vector3(lerpf(0.30, 0.55, own), lerpf(-0.95, 0.85, own), 0.05 * flank).normalized()]
	p.open = [0.02, 0.02]
	p.strain = 0.35
	return p


## Supino: deitado no banco, cabeça para trás. `k` 0 braço esticado, 1 barra no peito.
static func _bench(r: Rig2D, u: float, k: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var tall := float(d.get("bench", 1.95)) * u
	var hip := Vector3(0.55 * u, tall + 0.42 * u, 0)
	var flat := Capture.frame(Vector3(0.12, 1.0, 0), Vector3(-1.0, 0.10, 0))
	var feet := [Vector3(1.95 * u, 0.12 * u, 0.30 * leg), Vector3(1.95 * u, 0.12 * u, -0.30 * leg)]
	var p := {"hip": hip, "spine": Vector3(-1.0, 0.06, 0).normalized(), "chest": flat, "pelvis": flat, "look": Vector3(-0.1, 1.0, 0), "crown": Vector3(-1, 0.1, 0)}
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p["nl" if s == 0 else "fl"] = [Vector3(0.9, 0.05, 0.45 * flank).normalized(), feet[s], (feet[s] as Vector3) + Vector3(0.52, -0.10, 0.12 * flank) * u]
		p["na" if s == 0 else "fa"] = [Vector3(0.1, 0.2, flank).normalized(), Vector3(0, 1, 0)]
	var neck: Vector3 = hip + (p.spine as Vector3) * r.torso_length * u
	var bar := neck + Vector3(0.50, lerpf(2.62, 0.78, k), 0.0) * u
	p.bar = bar
	p.aims = [[bar + Vector3(0, 0, 1.55) * u, 1.0, Vector3(0.25, -0.5, 1.0)], [bar + Vector3(0, 0, -1.55) * u, 1.0, Vector3(0.25, -0.5, -1.0)]]
	p.open = [0.02, 0.02]
	p.strain = float(d.get("effort", 0.0))
	p.flat = true
	return p


# --- Conversa e descanso ----------------------------------------------------------------------

static func _sit(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var seat := float(d.get("seat", 1.85)) * u
	var breath := sin(clock * 1.7) * 0.02
	var hip := Vector3(0, seat + 0.38 * u, 0)
	var ahead := r.thigh_length * u * 0.96
	var feet := [Vector3(ahead + 0.10 * u, 0.12 * u, 0.15 * leg), Vector3(ahead - 0.14 * u, 0.12 * u, -0.15 * leg)]
	var lean := float(d.get("lean", 0.12)) + breath
	var p := _base(r, u, hip, lean, feet)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p["nl" if s == 0 else "fl"] = [Vector3(1.0, 0.02, 0.16 * flank).normalized(), feet[s], (feet[s] as Vector3) + Vector3(0.53, -0.10, 0.10 * flank) * u]
	var lap := [Vector3(ahead * 0.72, seat + 0.66 * u, 0.62 * u), Vector3(ahead * 0.72, seat + 0.66 * u, -0.62 * u)]
	if d.get("phone", false):
		lap[0] = Vector3(ahead * 0.62, seat + 1.72 * u, 0.18 * u)
		p.look = Vector3(1.0, -0.55, 0.05).normalized()
	p.aims = [[lap[0], 1.0], [lap[1], 1.0]]
	p.open = [0.45, 0.5]
	return p


static func _sprawl(r: Rig2D, u: float, k: float, clock: float) -> Dictionary:
	# k: 0 guarda, 0,5 mãos no chão e pernas lançadas, 1 de volta em pé.
	var leg := Gait.legs(r, u)
	var up := _flip(_guard(r, u, clock), r)
	var d := smoothstep(0.0, 0.34, k) * (1.0 - smoothstep(0.62, 1.0, k))
	if d <= 0.001:
		return up
	var hip := Vector3(-1.05 * u, 0.62 * u, 0)
	var spine := Vector3(1.0, 0.42, 0).normalized()
	var chest := Capture.frame(Vector3(0.42, -1.0, 0), spine)
	var feet := [Vector3(-1.05 * u - leg * 0.93, 0.30 * u, 0.20 * leg), Vector3(-1.05 * u - leg * 0.93, 0.30 * u, -0.20 * leg)]
	var low := {"hip": hip, "spine": spine, "chest": chest, "pelvis": Capture.frame(Vector3(0.15, -1.0, 0), Vector3(1.0, 0.15, 0)), "look": Vector3(1.0, 0.25, 0).normalized(), "crown": Vector3(0.15, 1.0, 0).normalized()}
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		low["nl" if s == 0 else "fl"] = [Vector3(-1.0, -0.08, 0.16 * flank).normalized(), feet[s], (feet[s] as Vector3) + Vector3(-0.10, -0.26, 0.05 * flank) * u]
		low["na" if s == 0 else "fa"] = [Vector3(0.35, -1.0, 0.45 * flank).normalized(), Vector3(0.25, -1.0, 0.05 * flank).normalized()]
	var p := Cena3D.step(up, low, d, u)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[Vector3(neck.x + 0.55 * u, 0.20 * u, 0.95 * u), smoothstep(0.45, 0.9, d)], [Vector3(neck.x + 0.55 * u, 0.20 * u, -0.95 * u), smoothstep(0.45, 0.9, d)]]
	p.open = [lerpf(0.05, 0.9, d), lerpf(0.05, 0.9, d)]
	p.strain = d * 0.6
	return p


## Espera com os pés no lugar: o balanço do corpo é o gravado, sem o passinho de quem troca de perna.
static func _planted(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := Cena3D.stand(r, u, clock, pick)
	var leg := Gait.legs(r, u)
	var mid := ((p.nl[1] as Vector3) + (p.fl[1] as Vector3)) * 0.5
	var off := (p.hip as Vector3) - mid
	var hip := Vector3(clampf(off.x * 0.3, -0.14 * u, 0.14 * u), 0.12 * u + leg * 0.972, clampf(off.z * 0.5, -0.16 * u, 0.16 * u))
	var q := _base(r, u, hip, 0.0, _stand_feet(r, u, 0.155, 0.05 if pick % 2 == 0 else -0.05))
	p.hip = hip
	p.nl = q.nl
	p.fl = q.fl
	return p


static func _folded(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var b: Basis = p.chest
	# Um antebraço por cima do outro, cada mão no braço oposto.
	p.aims = [[neck + b * (Vector3(0.86, -1.10, -0.70) * u), 1.0, Vector3(0.2, -0.75, 0.9)], [neck + b * (Vector3(0.74, -1.20, 0.72) * u), 1.0, Vector3(0.2, -0.75, -0.9)]]
	p.dorsal = [b * Vector3(1.0, 0.35, -0.2), b * Vector3(1.0, 0.2, 0.2)]
	p.open = [0.45, 0.30]
	return p


static func _akimbo(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var hip: Vector3 = p.hip
	var b: Basis = p.pelvis
	p.aims = [[hip + b * (Vector3(0.34, 0.62, 0.98) * u), 1.0, Vector3(-0.35, 0.1, 1.0)], [hip + b * (Vector3(0.34, 0.62, -0.98) * u), 1.0, Vector3(-0.35, 0.1, -1.0)]]
	p.open = [0.4, 0.4]
	return p


## De pé, ouvindo: os braços soltos ao lado do corpo e o peso mudando devagar de um pé para o outro.
static func _easy(r: Rig2D, u: float, clock: float, pick: int, talk: float) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var b: Basis = p.chest
	var sway := 0.04 * sin(clock * 0.9)
	var lift := 0.30 * talk * smoothstep(0.1, 0.8, sin(clock * 1.3))
	p.na = [(b * Vector3(0.05 + sway, -1.0, 0.17)).normalized(), (b * Vector3(0.30 + lift * 2.0, -0.95 + lift, -0.02)).normalized()]
	p.fa = [(b * Vector3(0.05 - sway, -1.0, -0.17)).normalized(), (b * Vector3(0.30, -0.95, 0.02)).normalized()]
	p.open = [0.34, 0.30]
	return p


static func _speech(r: Rig2D, u: float, clock: float, _pick: int, talk: float) -> Dictionary:
	# Os braços partem soltos ao lado do corpo: saindo de uma espera gravada, a mão ficaria parada no meio do peito.
	var p := _easy(r, u, clock, 3, 0.0)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var b: Basis = p.chest
	var wave := smoothstep(-0.2, 0.7, sin(clock * 1.15)) * talk
	var beat := sin(clock * 5.1) * 0.10 * talk
	p.aims = [[neck + b * (Vector3(1.38, -1.35 + 0.42 * wave + beat, 0.55 + 0.18 * sin(clock * 2.3)) * u), 0.9 * wave, Vector3(-0.35, -0.9, 0.35)],
		[neck + b * (Vector3(1.15, -1.55 + beat, -0.62) * u), 0.55 * wave, Vector3(-0.35, -0.9, -0.35)]]
	p.open = [lerpf(0.5, 0.78, wave), 0.55]
	return p


static func _phone(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var b: Basis = p.chest
	p.aims = [[neck + b * (Vector3(1.22, -0.92, 0.10) * u), 1.0], null]
	p.look = (b.x + Vector3(0, -0.85, 0)).normalized()
	p.open = [0.30, 0.5]
	return p


# --- Palco, mesa e balança --------------------------------------------------------------------

## Leva um braço da posição em que está para ombro e antebraço novos.
static func _swing(p: Dictionary, s: int, upper: Vector3, fore: Vector3, w: float) -> void:
	var key := "na" if s == 0 else "fa"
	var bones: Array = p[key]
	p[key] = [Capture._toward((bones[0] as Vector3).normalized(), upper.normalized(), w), Capture._toward((bones[1] as Vector3).normalized(), fore.normalized(), w)]


## Em pé para ser visto: peito aberto, um pé meio passo à frente, braços soltos ao lado do corpo.
static func _proud(r: Rig2D, u: float, clock: float, lean := 0.0, ahead := 0.05, wide := 0.14) -> Dictionary:
	var leg := Gait.legs(r, u)
	var breath := sin(clock * 1.7 + float(r.manner.get("phase", 0.0)) * 6.0)
	var hip := Vector3((0.02 + 0.5 * lean) * u, 0.12 * u + leg * 0.976, 0.05 * sin(clock * 0.8) * u)
	var p := _base(r, u, hip, lean + 0.010 * breath, _stand_feet(r, u, wide, ahead))
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p["na" if s == 0 else "fa"] = [Vector3(0.03, -1.0, 0.30 * flank).normalized(), Vector3(0.36, -0.93, 0.02 * flank).normalized()]
	p.open = [0.14, 0.14]
	p.shrug = 0.025 * breath
	return p


## Nariz com nariz. `lean`: quanto o corpo entra no espaço do outro; `fists`: mãos fechadas subindo.
static func _stare(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var lean := float(d.get("lean", 0.05))
	var p := _proud(r, u, clock, lean, 0.09)
	var up := float(d.get("fists", 0.0)) * smoothstep(0.0, 0.4, t)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		_swing(p, s, Vector3(0.25, -0.95, 0.34 * flank), Vector3(0.80, 0.42, -0.10 * flank), up)
	p.open = [0.10, 0.10] if up < 0.3 else [0.0, 0.0]
	p.look = Vector3(1.0, -0.04, 0.0).normalized()
	p.crown = Vector3.UP
	return p


## Muque. `kind`: 0 os dois braços, 1 fechado para a frente, 2 punho no alto.
static func _flex(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var kind := int(d.get("kind", 0))
	var w := smoothstep(0.0, 0.34, t) * (1.0 - float(d.get("drop", 0.0)))
	var p := _proud(r, u, clock, [-0.05, 0.20, -0.03][kind] * w, 0.07, 0.17)
	var shake := 0.012 * sin(clock * 31.0) * w
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		match kind:
			0:
				_swing(p, s, Vector3(0.14, 0.24 + shake, 1.0 * flank), Vector3(0.20, 0.92, -0.46 * flank), w)
			1:
				_swing(p, s, Vector3(0.46, -0.70 + shake, 0.66 * flank), Vector3(0.52, -0.34, -0.78 * flank), w)
			2:
				if s == 0:
					_swing(p, s, Vector3(0.10, 1.0, 0.24), Vector3(0.10, 1.0, 0.02 + shake), w)
				else:
					_swing(p, s, Vector3(-0.25, -0.72, -0.72), Vector3(0.60, -0.45, 0.62), w)
	p.open = [0.0, 0.0]
	p.strain = 0.75 * w if kind != 2 else 0.35 * w
	p.shrug = (0.10 if kind == 1 else 0.02) * w
	return p


## Pede barulho: as duas mãos sobem de palma para cima.
static func _raise(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var p := _proud(r, u, clock, -0.03, 0.06, 0.17)
	var w := smoothstep(0.0, 0.25, t)
	var c := 0.5 - 0.5 * cos(t * 5.2)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		_swing(p, s, Vector3(0.34, -0.50, 0.80 * flank).lerp(Vector3(0.16, 0.46, 0.92 * flank), c), Vector3(0.62, 0.30, 0.62 * flank).lerp(Vector3(0.14, 0.95, 0.34 * flank), c), w)
	p.open = [0.95, 0.95]
	p.dorsal = [Vector3(0.2, -1.0, 0.0).normalized(), Vector3(0.2, -1.0, 0.0).normalized()] if c < 0.6 else [null, null]
	return p


## Mão em concha no ouvido: cadê o barulho?
static func _listen(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var p := _proud(r, u, clock, 0.07, 0.06, 0.16)
	var w := smoothstep(0.0, 0.30, t)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[neck + Vector3(0.20, 0.44, 0.84) * u, w, Vector3(0.2, -0.9, 1.0)], null]
	_swing(p, 1, Vector3(-0.25, -0.72, -0.72), Vector3(0.60, -0.45, 0.62), w)
	p.look = Vector3(1.0, 0.05, -0.42 * w).normalized()
	p.open = [0.75, 0.25]
	p.dorsal = [Vector3(-0.5, 0.1, 1.0).normalized(), null]
	return p


## Braço esticado para a frente. `up` levanta a mira.
static func _point(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var p := _proud(r, u, clock, 0.06, 0.10)
	var w := smoothstep(0.0, 0.22, t)
	var jab := 0.10 * maxf(0.0, sin(t * 8.0)) * (1.0 - smoothstep(0.9, 1.5, t))
	# `side`: para que lado o dedo vai (radianos, positivo para a direita dele).
	var way := Basis(Vector3.UP, -float(d.get("side", 0.0)))
	_swing(p, 0, way * Vector3(1.0, -0.02 + float(d.get("up", 0.0)) - jab, -0.06), way * Vector3(1.0, 0.06 + float(d.get("up", 0.0)), -0.12), w)
	p.open = [0.16, 0.12]
	return p


## Dedo na boca: silêncio.
static func _hush(r: Rig2D, u: float, clock: float, t: float, d := {}) -> Dictionary:
	var p := _proud(r, u, clock, 0.03, 0.06)
	var w := smoothstep(0.0, 0.32, t)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	# `low`: com microfone, a mão fica abaixo da boca e a cápsula chega aos lábios sem tapar o rosto.
	p.aims = [[neck + Vector3(0.96, -0.10 - float(d.get("low", 0.0)), 0.10) * u, w, Vector3(0.45, -1.0, 0.7)], null]
	p.open = [0.18, 0.14]
	p.dorsal = [Vector3(0.9, 0.0, 0.45).normalized(), null]
	return p


## Mão aberta no peito: gratidão sem discurso.
static func _heart(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var p := _proud(r, u, clock, 0.0, 0.05)
	var w := smoothstep(0.0, 0.34, t)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[neck + Vector3(0.74, -1.02, 0.34) * u, w, Vector3(0.15, -0.75, 1.0)], null]
	p.open = [0.55, 0.14]
	p.dorsal = [Vector3(1.0, 0.1, 0.1).normalized(), null]
	return p


## Cabeça baixa e punho fechado: quem já está dentro da luta.
static func _bowed(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var w := smoothstep(0.0, 0.36, t)
	var p := _proud(r, u, clock, 0.05 * w, 0.05)
	p.look = Vector3(1.0, -1.75 * w, 0.0)
	p.open = [0.0, 0.0]
	p.shrug = 0.07 * w
	p.strain = 0.25 * w
	return p


## Câmera no olho, cotovelos fechados.
static func _shutter(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[neck + Vector3(0.92, 0.34, 0.44) * u, 1.0, Vector3(0.35, -1.0, 0.55)], [neck + Vector3(1.10, 0.20, -0.30) * u, 1.0, Vector3(0.35, -1.0, -0.45)]]
	p.open = [0.30, 0.30]
	p.look = Vector3.RIGHT
	p.crown = Vector3.UP
	return p


## Mão direita oferecida. `met`: o outro aceitou e as mãos sobem e descem juntas.
static func _shake(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var p := _proud(r, u, clock, 0.07, 0.08)
	var w := smoothstep(0.0, 0.42, t) * (1.0 - float(d.get("drop", 0.0)))
	var pump := 0.10 * sin(t * 9.0) * float(d.get("met", 0.0))
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[neck + Vector3(float(d.get("reach", 1.55)), -1.18 + pump, 0.02) * u, w], null]
	p.open = [0.55, 0.14]
	p.dorsal = [Vector3(0.1, 0.25, 1.0).normalized(), null]
	return p


## Empurrão de duas mãos no peito.
static func _shove(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var ext := smoothstep(0.02, 0.16, t) * (1.0 - smoothstep(0.30, 0.75, t))
	var p := _proud(r, u, clock, 0.06 + 0.24 * ext, 0.14)
	var w := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.55, 0.95, t))
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = []
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p.aims.append([neck + Vector3(0.80, -0.55, 0.52 * flank).lerp(Vector3(1.92, -0.50, 0.40 * flank), ext) * u, w, Vector3(0.1, -0.8, 0.9 * flank)])
	p.open = [0.85, 0.85]
	p.strain = 0.6 * ext
	return p


## Quem foi empurrado: o tronco vai para trás e os braços abrem para achar o equilíbrio.
static func _reel(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var k := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.30, 1.0, t))
	var p := _proud(r, u, clock, -0.30 * k, -0.10 * k + 0.05, 0.16)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		_swing(p, s, Vector3(0.50, -0.35, 0.85 * flank), Vector3(0.90, 0.35, 0.25 * flank), k)
	p.open = [0.8, 0.8]
	return p


## Sentado à mesa da coletiva: antebraços no tampo, microfone na mão direita quando fala. `slam`: segundos desde o tapa na
## mesa. `rise`: 0 sentado, 1 de pé com as mãos na mesa.
static func _table(r: Rig2D, u: float, clock: float, t: float, d: Dictionary, talk: float) -> Dictionary:
	var up := float(d.get("rise", 0.0))
	var mic := float(d.get("mic", 0.0))
	var top := float(d.get("top", 3.08)) * u
	var seat := _sit(r, u, clock, {"seat": float(d.get("seat", 1.86)), "lean": 0.14 + 0.10 * mic + 0.03 * sin(clock * 0.9)})
	var ahead := r.thigh_length * u
	var p := seat
	if up > 0.0:
		var stand := _proud(r, u, clock, 0.42)
		stand.hip = (stand.hip as Vector3) + Vector3(ahead * 0.55, 0, 0)
		for key: String in ["nl", "fl"]:
			var step: Array = stand[key]
			step[1] = (step[1] as Vector3) + Vector3(ahead * 0.55, 0, 0)
			step[2] = (step[2] as Vector3) + Vector3(ahead * 0.55, 0, 0)
		p = Cena3D.step(seat, stand, smoothstep(0.0, 1.0, up), u) if up < 1.0 else stand
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var slam := float(d.get("slam", 9.0))
	var lift := smoothstep(0.0, 0.10, slam) * (1.0 - smoothstep(0.10, 0.17, slam)) if slam < 0.3 else 0.0
	var beat := talk * (0.5 + 0.5 * sin(clock * 3.1)) * smoothstep(-0.3, 0.5, sin(clock * 0.9))
	var edge := ahead * lerpf(1.0, 1.35, up)
	var right := Vector3(edge + 0.55 * u, top + 0.16 * u, 0.62 * u)
	var left := Vector3(edge + (0.45 + 0.35 * beat) * u, top + (0.16 + 0.95 * beat + 1.5 * lift) * u, (-0.66 - 0.25 * beat) * u)
	var mouth := neck + Vector3(0.94, -0.34, 0.20) * u
	p.aims = [[right.lerp(mouth, smoothstep(0.0, 1.0, mic)), 1.0, Vector3(0.1, -1.0, 0.9).lerp(Vector3(0.3, -1.0, 0.8), mic)], [left, 1.0, Vector3(0.0, -0.8, -1.0)]]
	p.open = [lerpf(0.30, 0.06, mic), lerpf(0.30, 0.85, maxf(beat, lift))]
	p.look = Vector3(1.0, 0.0, 0.0)
	return p


## Na banheira: costas no encosto, pernas esticadas, braços na borda. `dip` afunda até o queixo; `limp` é quem está apagando.
static func _bath(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var dip := float(d.get("dip", 0.0))
	var limp := float(d.get("limp", 0.0))
	var deep := float(d.get("floor", 0.55)) * u
	var heave := sin(clock * lerpf(2.0, 5.0, dip)) * 0.022
	# Afundar é escorregar: o quadril vai para a frente, as costas deitam e os joelhos sobem para fora da água.
	var hip := Vector3(lerpf(0.10, 1.55, dip) * u, deep + 0.42 * u, 0)
	var heel := leg * 0.92
	var feet := [Vector3(heel, deep + 0.40 * u, 0.11 * leg), Vector3(heel - 0.20 * u, deep + 0.40 * u, -0.11 * leg)]
	var p := _base(r, u, hip, lerpf(-0.50, -1.12, dip) + heave, feet)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p["nl" if s == 0 else "fl"] = [Vector3(1.0, 0.42 + 0.10 * s, 0.14 * flank).normalized(), feet[s], (feet[s] as Vector3) + Vector3(0.14, 0.52, 0.08 * flank) * u]
	p.pelvis = Basis(Vector3.BACK, lerpf(0.75, 1.15, dip))
	var neck: Vector3 = hip + (p.spine as Vector3) * r.torso_length * u
	var rim := float(d.get("rim", 2.38)) * u
	p.aims = []
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p.aims.append([Vector3(neck.x + 2.05 * u, rim + 0.14 * u, 1.40 * flank * u).lerp(Vector3(neck.x + 1.6 * u, deep + 0.8 * u, 0.62 * flank * u), limp), 1.0, Vector3(-0.2, -0.3, 1.0 * flank)])
	p.open = [lerpf(0.55, 0.15, dip), lerpf(0.55, 0.15, dip)]
	p.dorsal = [Vector3.UP, Vector3.UP] if limp < 0.5 else [null, null]
	p.look = Vector3(1.0, lerpf(0.05, 0.62, dip), 0.0).lerp(Vector3(0.7, -0.55, 0.45), limp).normalized()
	p.crown = Vector3.UP.lerp(p.spine, 0.55)
	p.strain = 0.55 * dip * (1.0 - limp)
	return p


## Sentado, toalha na nuca e cotovelos nos joelhos: a espera de quem ainda precisa suar.
static func _towel(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var p := _sit(r, u, clock, {"seat": float(d.get("seat", 1.86)), "lean": 0.62 + 0.03 * sin(clock * 1.4)})
	var ahead := r.thigh_length * u
	var hip: Vector3 = p.hip
	p.aims = [[Vector3(ahead * 1.18, hip.y + 0.42 * u, 0.16 * u), 1.0, Vector3(0.1, -0.6, 0.9)], [Vector3(ahead * 1.18, hip.y + 0.42 * u, -0.16 * u), 1.0, Vector3(0.1, -0.6, -0.9)]]
	p.look = Vector3(0.8, -0.8, 0.0).normalized()
	p.open = [0.3, 0.3]
	return p


## Quem fica no meio dos dois: um braço para cada peito. `push`: 0 só marcando a distância, 1 empurrando de verdade.
static func _part(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var push := float(d.get("push", 0.0))
	var p := _proud(r, u, clock, 0.05 + 0.10 * push, 0.10, 0.20)
	var w := smoothstep(0.0, 0.35, t)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var jolt := push * 0.10 * sin(clock * 11.0)
	p.aims = []
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p.aims.append([neck + Vector3(1.50 + jolt * flank, -0.95, (0.66 + 0.30 * push) * flank) * u, w, Vector3(0.0, -1.0, 0.6 * flank)])
	p.open = [0.80, 0.80]
	p.look = Vector3(1.0, -0.10, 0.35 * sin(clock * 1.6)).normalized()
	return p


## Prancheta ou cronômetro na mão esquerda, olhando de tempos em tempos.
static func _watch(r: Rig2D, u: float, clock: float, pick: int) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var b: Basis = p.chest
	p.aims = [[neck + b * (Vector3(0.95, -1.30, 0.22) * u), 1.0], [neck + b * (Vector3(1.10, -1.42, -0.34) * u), 1.0]]
	p.look = (b.x + Vector3(0, -0.75 * smoothstep(-0.2, 0.4, sin(clock * 0.8)), 0)).normalized()
	p.open = [0.2, 0.35]
	return p


# --- Dia de campeonato ------------------------------------------------------------------------

## Deitado de costas no colchonete: um joelho dobrado, as mãos na barriga, o peito subindo e descendo.
## `bed`: altura do colchão; `rate`: quanto ele ofega.
static func _lie(r: Rig2D, u: float, clock: float, d: Dictionary) -> Dictionary:
	var leg := Gait.legs(r, u)
	var tall := float(d.get("bed", 0.16)) * u
	var breath := 0.5 + 0.5 * sin(clock * float(d.get("rate", 2.2)))
	var hip := Vector3(0.0, tall + 0.44 * u, 0)
	var flat := Capture.frame(Vector3(0.03 + 0.03 * breath, 1.0, 0), Vector3(-1.0, 0.03, 0))
	var p := {"hip": hip, "spine": Vector3(-1.0, 0.03, 0).normalized(), "chest": flat, "pelvis": flat, "look": Vector3(0.12, 1.0, 0).normalized(), "crown": Vector3(-1, 0.12, 0)}
	var feet := [Vector3(leg * 0.58, tall + 0.14 * u, 0.24 * leg), Vector3(leg * 0.985, tall + 0.24 * u, -0.17 * leg)]
	p["nl"] = [Vector3(0.62, 0.78, 0.10).normalized(), feet[0], (feet[0] as Vector3) + Vector3(0.53, -0.10, 0.06) * u]
	p["fl"] = [Vector3(1.0, 0.05, -0.16).normalized(), feet[1], (feet[1] as Vector3) + Vector3(0.18, 0.46, -0.22) * u]
	var neck: Vector3 = hip + (p.spine as Vector3) * r.torso_length * u
	var belly := neck.lerp(hip, 0.62) + Vector3(0, (0.66 + 0.06 * breath) * u, 0)
	for s in 2:
		var flank := 1.0 if s == 0 else -1.0
		p["na" if s == 0 else "fa"] = [Vector3(0.75, -0.10, 0.62 * flank).normalized(), Vector3(0.45, 0.35, -0.80 * flank).normalized()]
	p.aims = [[belly + Vector3(0.10, 0.02, 0.24) * u, 1.0, Vector3(0.2, -0.2, 1.0)], [belly + Vector3(-0.16, 0, -0.22) * u, 1.0, Vector3(0.2, -0.2, -1.0)]]
	p.open = [0.55, 0.55]
	p.flat = true
	return p


## Comendo em pé: a mão direita vai do pote à boca, sem pressa.
static func _eat(r: Rig2D, u: float, clock: float, pick: int, d: Dictionary) -> Dictionary:
	var p := _planted(r, u, clock, pick)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var b: Basis = p.chest
	var c := fposmod(float(d.get("t", clock)) * 0.52, 1.0)
	var up := smoothstep(0.18, 0.40, c) * (1.0 - smoothstep(0.58, 0.80, c))
	var bowl := Vector3(0.98, -1.06, 0.34)
	var lips := Vector3(1.00, -0.04, 0.14)
	p.aims = [[neck + b * (bowl.lerp(lips, up) * u), 1.0, Vector3(0.1, -0.9, 0.8)], [neck + b * (Vector3(0.96, -1.20, -0.30) * u), 1.0, Vector3(0.1, -0.9, -0.8)]]
	p.look = (b.x + Vector3(0, lerpf(-0.55, -0.12, up), 0)).normalized()
	p.open = [0.22, 0.55]
	return p


## Põe a medalha no pescoço de quem está na frente: as duas mãos sobem com a fita, passam pela cabeça e descem.
## `up`: quanto mais alto o outro está (no degrau).
static func _award(r: Rig2D, u: float, clock: float, t: float, d: Dictionary) -> Dictionary:
	var p := _planted(r, u, clock, 1)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	var lift := float(d.get("up", 0.9))
	# `hold` para o gesto no segundo pedido: as mãos ficam onde estão.
	t = float(d.get("hold", t))
	var hold := Vector3(1.05, -0.95, 0.30)
	var over := Vector3(1.75, 0.55 + lift, 0.40)
	var rest := Vector3(1.70, lift - 0.35, 0.34)
	var at := hold.lerp(over, smoothstep(0.15, 0.85, t)).lerp(rest, smoothstep(0.95, 1.45, t)).lerp(Vector3(0.50, -1.9, 0.60), smoothstep(1.7, 2.2, t))
	p.aims = [[neck + at * u, 1.0], [neck + Vector3(at.x, at.y, -at.z) * u, 1.0]]
	p.look = Vector3(1.0, 0.16 * lift * smoothstep(0.2, 0.9, t), 0).normalized()
	p.open = [0.30, 0.30]
	return p


## Medalha entre os dentes: a foto que todo campeão já fez.
static func _bite(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var p := _proud(r, u, clock, 0.0, 0.05)
	var w := smoothstep(0.0, 0.34, t)
	var neck: Vector3 = (p.hip as Vector3) + (p.spine as Vector3) * r.torso_length * u
	p.aims = [[neck + Vector3(1.02, -0.08, 0.16) * u, w, Vector3(0.35, -0.8, 0.9)], null]
	_swing(p, 1, Vector3(-0.25, -0.72, -0.72), Vector3(0.60, -0.45, 0.62), w)
	p.open = [0.16, 0.25]
	return p


## Medalha mostrada para a frente, na altura do rosto.
static func _show(r: Rig2D, u: float, clock: float, t: float) -> Dictionary:
	var p := _proud(r, u, clock, 0.03, 0.08)
	var w := smoothstep(0.0, 0.34, t)
	# Na altura do queixo e um palmo à frente: a fita desce do pescoço até a mão sem passar pelo rosto.
	_swing(p, 0, Vector3(0.62, -0.34, 0.62), Vector3(0.86, 0.62, -0.02), w)
	p.open = [0.14, 0.14]
	return p
