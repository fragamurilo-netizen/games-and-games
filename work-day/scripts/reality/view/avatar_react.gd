extends RefCounted
## Reações curtas por cima de qualquer pose: susto, boca aberta, riso que escapa, revirar de olhos, negação,
## recuo, suspiro, mão na testa, desvio do olhar, encolher de ombros. Cada uma tem ataque, sustentação e volta,
## entra com o atraso de quem percebe e mexe primeiro os olhos, depois a cabeça, depois o tronco.
##
## start(id, força, atraso) enfileira; apply() roda dentro do animador; face() devolve o que somar no rosto.

const B = preload("res://scripts/actors/human_builder.gd")
const Poses = preload("res://scripts/reality/view/avatar_poses.gd")

## id: [duração, ataque, volta, mãos livres exigidas, rosto {chave: valor}]
const KIND := {
	"susto": [1.5, 0.07, 0.7, false, {"sobrancelha": 0.75, "palpebra": -9.0, "boca_abre": 3.2, "sorriso": -0.1, "tremor": 0.5, "franze": -0.2}],
	"boca_aberta": [2.6, 0.16, 0.8, true, {"sobrancelha": 0.7, "palpebra": -7.0, "boca_abre": 4.2, "inclina_sob": 3.0}],
	"espanto": [1.9, 0.14, 0.7, false, {"sobrancelha": 0.6, "palpebra": -5.0, "boca_abre": 2.0}],
	"riso": [2.3, 0.18, 0.8, false, {"sorriso": 0.85, "palpebra": 6.0, "boca_abre": 2.2, "boca_larga": 0.35, "sobrancelha": 0.15}],
	"riso_preso": [2.4, 0.22, 0.8, true, {"sorriso": 0.5, "palpebra": 7.0, "boca_larga": -0.25, "olhar_baixo": 6.0}],
	"sorriso": [2.8, 0.45, 1.1, false, {"sorriso": 0.6, "palpebra": 3.0, "sobrancelha": 0.1}],
	"sorriso_torto": [2.2, 0.35, 0.9, false, {"sorriso": 0.28, "palpebra": 5.0, "inclina_sob": -4.0, "boca_larga": 0.1}],
	"revira_olhos": [1.7, 0.16, 0.6, false, {"palpebra": 4.0, "sobrancelha": 0.35, "sorriso": -0.25, "boca_larga": -0.15}],
	"nega": [1.9, 0.18, 0.5, false, {"franze": 0.35, "sorriso": -0.25, "inclina_sob": -2.0}],
	"concorda": [1.6, 0.16, 0.5, false, {"sobrancelha": 0.15}],
	"duvida": [2.2, 0.3, 0.8, false, {"franze": 0.35, "sobrancelha": 0.25, "palpebra": 5.0, "sorriso": -0.15, "boca_larga": -0.2}],
	"suspira": [2.6, 0.5, 1.0, false, {"palpebra": 9.0, "boca_abre": 1.6, "ombros": -4.0}],
	"bufa": [1.6, 0.18, 0.6, false, {"franze": 0.6, "palpebra": 4.0, "boca_larga": -0.3, "sorriso": -0.4}],
	"testa": [2.8, 0.35, 0.9, true, {"palpebra": 16.0, "sorriso": -0.2, "franze": 0.3}],
	"recua": [1.8, 0.16, 0.8, false, {"sobrancelha": 0.45, "palpebra": -4.0, "sorriso": -0.3, "franze": 0.15}],
	"encolhe": [1.7, 0.25, 0.6, true, {"sobrancelha": 0.45, "sorriso": -0.1, "boca_larga": -0.15}],
	"desvia": [2.4, 0.3, 0.9, false, {"olhar_baixo": 11.0, "palpebra": 6.0, "sorriso": -0.05}],
	"cora": [3.4, 0.5, 1.3, false, {"olhar_baixo": 8.0, "sorriso": 0.42, "palpebra": 6.0, "inclina": 6.0}],
	"engole": [1.5, 0.2, 0.5, false, {"palpebra": 3.0, "boca_larga": -0.35, "sorriso": -0.2}],
	"trinca": [2.6, 0.25, 0.9, false, {"franze": 0.75, "palpebra": 6.0, "boca_larga": -0.3, "sorriso": -0.45, "inclina_sob": -6.0}],
	"abana": [1.5, 0.2, 0.5, true, {"sorriso": -0.2, "palpebra": 4.0, "sobrancelha": 0.1}],
	"mao_peito": [2.4, 0.3, 0.8, true, {"inclina_sob": 7.0, "sobrancelha": 0.25, "sorriso": 0.12}],
	"olhos_molhados": [4.0, 0.8, 1.6, false, {"inclina_sob": 9.0, "palpebra": 6.0, "sorriso": -0.3, "boca_larga": -0.2, "olhar_baixo": 4.0}],
	"coca_nuca": [2.4, 0.3, 0.8, true, {"sorriso": 0.2, "olhar_baixo": 5.0, "inclina": 5.0}],
	"cruza": [5.0, 0.5, 1.2, true, {"franze": 0.3, "sorriso": -0.25, "palpebra": 3.0}],
	"palmas": [2.2, 0.2, 0.5, true, {"sorriso": 0.8, "boca_abre": 2.0, "sobrancelha": 0.3}],
	"gargalhada": [3.4, 0.22, 1.0, true, {"sorriso": 1.0, "palpebra": 10.0, "boca_abre": 4.0, "boca_larga": 0.4, "sobrancelha": 0.2}],
	"cobre_rosto": [3.2, 0.35, 1.0, true, {"palpebra": 14.0, "sorriso": -0.2, "inclina_sob": 5.0}],
	"esfrega_braco": [3.6, 0.5, 1.0, true, {"inclina_sob": 5.0, "olhar_baixo": 5.0, "sorriso": -0.12, "boca_larga": -0.15}],
	"chega_perto": [2.8, 0.4, 0.9, false, {"sobrancelha": 0.3, "palpebra": -3.0, "boca_abre": 0.6}],
	"mao_queixo": [3.4, 0.4, 0.9, true, {"franze": 0.25, "palpebra": 4.0, "boca_larga": -0.15}],
}

## O que costuma vir depois, quando a primeira onda passa: id -> [[reação, peso], ...]; o que falta para 1 é não vir nada.
const DEPOIS := {
	"susto": [["mao_peito", 0.3], ["riso", 0.2], ["suspira", 0.25]],
	"boca_aberta": [["nega", 0.25], ["riso_preso", 0.2]],
	"gargalhada": [["suspira", 0.35], ["sorriso", 0.45]],
	"riso": [["sorriso", 0.5]],
	"bufa": [["cruza", 0.25], ["revira_olhos", 0.15]],
	"trinca": [["bufa", 0.3], ["cruza", 0.2]],
	"cora": [["sorriso", 0.35], ["coca_nuca", 0.2]],
	"olhos_molhados": [["cobre_rosto", 0.25], ["suspira", 0.3]],
	"recua": [["esfrega_braco", 0.25], ["cruza", 0.15]],
	"cobre_rosto": [["suspira", 0.5]],
	"chega_perto": [["concorda", 0.3], ["espanto", 0.15]],
}

var id := ""
var k := 0.0                 # força
var t := 0.0
var side := 1.0
var rate := 1.0              # pressa desta vez: a mesma pessoa nunca repete o gesto igual
var hand := 0                # mão usada desta vez; 0 = a mão boa
var _queue: Array = []       # [id, força, atraso]
var _face: Dictionary = {}


func start(kind: String, force := 1.0, delay := 0.0) -> void:
	if not KIND.has(kind) or _queue.size() > 2:
		return
	# reação mais fraca não interrompe uma forte que acabou de começar
	if id != "" and t < float(KIND[id][0]) * 0.5 and force < k * 0.8:
		return
	_queue.append([kind, clampf(force, 0.15, 1.2), delay])


func update(dt: float) -> void:
	for q: Array in _queue:
		q[2] -= dt
	if not _queue.is_empty() and float(_queue[0][2]) <= 0.0:
		var q: Array = _queue.pop_front()
		id = q[0]
		k = q[1]
		t = 0.0
		side = 1.0 if randf() < 0.5 else -1.0
		rate = randf_range(0.86, 1.16)
		k *= randf_range(0.85, 1.08)
		hand = -1 if randf() < 0.22 else 1
	elif id != "":
		t += dt * rate
		if t >= float(KIND[id][0]):
			_after()
			id = ""


func _after() -> void:
	if k < 0.45 or not _queue.is_empty():
		return
	var x := randf()
	for o: Array in DEPOIS.get(id, []):
		x -= float(o[1])
		if x <= 0.0:
			_queue.append([o[0], k * 0.8, randf_range(0.05, 0.5)])
			return


func env(lag := 0.0) -> float:
	## Curva da reação; lag atrasa o tronco em relação aos olhos.
	if id == "":
		return 0.0
	var d: Array = KIND[id]
	var u := t - lag
	return smoothstep(0.0, d[1], u) * (1.0 - smoothstep(float(d[0]) - float(d[2]), float(d[0]), t)) * k


func face() -> Dictionary:
	_face.clear()
	if id == "":
		return _face
	var e := env()
	var f: Dictionary = KIND[id][4]
	for key: String in f:
		_face[key] = float(f[key]) * e
	return _face


func apply(a: Object, r: Array, root: Vector3, p: String, hands: bool) -> Vector3:
	if id == "":
		return root
	var e := env(0.05)
	var b := env(0.14)
	var s := side
	var H: float = a.H
	var good := int(a.style.get("mao", -1)) * (hand if hand != 0 else 1)
	var sit: bool = a.seated(p)
	match id:
		"susto":
			var jolt := e * exp(-t * 2.2) * 2.2
			r[B.COLUNA] *= a.qx(-8.0 * minf(jolt, 1.0))
			r[B.PEITO] *= a.qx(-5.0 * minf(jolt, 1.0))
			r[B.OMBRO_E] *= a.qz(9.0 * minf(jolt, 1.0))
			r[B.OMBRO_D] *= a.qz(-9.0 * minf(jolt, 1.0))
			r[B.CABECA] *= a.qx(-5.0 * e)
			if hands:
				for sd: int in [1, -1]:
					Poses.put(a, r, root, sd, Poses.G["pare"], 0.55 * minf(jolt, 1.0))
			if not sit:
				root.z -= 0.035 * minf(jolt, 1.0)
		"boca_aberta":
			r[B.CABECA] *= a.qx(-4.0 * e) * a.qy(3.0 * s * e)
			r[B.PEITO] *= a.qx(-3.0 * b)
			if hands:
				var m: Vector3 = a.mouth_at(r, root)
				a.reach(r, root, good, m + Vector3(0.012 * good, -0.004, 0.030), Vector3(-0.75 * good, 0.62, -0.12), Vector3(-0.1 * good, 0, -1), Vector3(0.8 * good, -1.0, 0.1), b)
		"espanto":
			r[B.CABECA] *= a.qx(-6.0 * e)
			r[B.PEITO] *= a.qx(-3.0 * b)
		"riso":
			var ha := sin(t * 15.0) * e
			r[B.COLUNA] *= a.qx(5.0 * b + 1.5 * ha)
			r[B.CABECA] *= a.qx(-9.0 * e + 3.0 * ha) * a.qz(4.0 * s * e)
			r[B.OMBRO_E] *= a.qz(2.5 * ha)
			r[B.OMBRO_D] *= a.qz(-2.5 * ha)
			a.jaw_open = maxf(a.jaw_open, (6.0 + 4.0 * ha) * e)
			a.eyes_shut = maxf(a.eyes_shut, 0.35 * e)
		"riso_preso":
			var ha := sin(t * 17.0) * e
			r[B.PEITO] *= a.qx(4.0 * b + 1.8 * ha)
			r[B.CABECA] *= a.qx(8.0 * e) * a.qy(14.0 * s * e)
			if hands:
				var m: Vector3 = a.mouth_at(r, root)
				a.reach(r, root, good, m + Vector3(0.006 * good, -0.006, 0.026), Vector3(-0.85 * good, 0.4, -0.1), Vector3(0, 0, -1), Vector3(0.8 * good, -1.0, 0.1), b * 0.95)
				if good == 1: a.curl.x = lerpf(a.curl.x, 0.62, b)
				else: a.curl.y = lerpf(a.curl.y, 0.62, b)
		"sorriso", "sorriso_torto":
			r[B.CABECA] *= a.qz(4.0 * s * e) * a.qx(-2.0 * e)
		"revira_olhos":
			var roll := t * 5.2
			a._eye_lead = Vector2(12.0 * cos(roll) * s, 12.0 * absf(sin(roll * 0.6))) * e
			r[B.CABECA] *= a.qy(11.0 * s * e) * a.qx(-5.0 * e) * a.qz(-4.0 * s * e)
			r[B.PEITO] *= a.qy(4.0 * s * b)
		"nega":
			r[B.CABECA] *= a.qy(11.0 * sin(t * 9.0) * e) * a.qx(4.0 * e)
		"concorda":
			r[B.CABECA] *= a.qx(8.0 * maxf(0.0, sin(t * 8.5)) * e)
		"duvida":
			r[B.CABECA] *= a.qz(9.0 * s * e) * a.qy(-6.0 * s * e) * a.qx(2.0 * e)
			r[B.PEITO] *= a.qx(-2.5 * b)
		"suspira":
			var up := smoothstep(0.0, 0.9, t) * (1.0 - smoothstep(0.9, 1.7, t))
			r[B.PEITO] *= a.qx((-6.0 * up + 5.0 * (b - up * 0.5)) * k)
			r[B.OMBRO_E] *= a.qz(6.0 * up * k)
			r[B.OMBRO_D] *= a.qz(-6.0 * up * k)
			r[B.CABECA] *= a.qx((-4.0 * up + 6.0 * smoothstep(0.9, 1.6, t)) * e)
		"bufa":
			r[B.PEITO] *= a.qx(-5.0 * e * (1.0 - smoothstep(0.3, 0.7, t)))
			r[B.CABECA] *= a.qy(16.0 * s * smoothstep(0.35, 0.7, t) * e) * a.qx(-3.0 * e)
		"testa":
			r[B.CABECA] *= a.qx(15.0 * e)
			r[B.PESCOCO] *= a.qx(5.0 * b)
			if hands:
				var hd: Transform3D = a.fk(r, root, B.CABECA)
				var at := hd * Vector3(0.022 * good, 0.068, 0.092)
				a.reach(r, root, good, at, hd.basis * Vector3(-0.85 * good, 0.45, -0.15), hd.basis * Vector3(0, -0.1, -1), Vector3(0.8 * good, -1.0, 0.2), b)
			a.eyes_shut = maxf(a.eyes_shut, 0.9 * e)
		"recua":
			r[B.COLUNA] *= a.qx(-9.0 * b)
			r[B.PEITO] *= a.qx(-4.0 * b)
			r[B.CABECA] *= a.qx(5.0 * e) * a.qy(7.0 * s * e)
			if not sit:
				root.z -= 0.055 * b
		"encolhe":
			var up := e * (1.0 - smoothstep(0.7, 1.2, t))
			r[B.OMBRO_E] *= a.qz(15.0 * up)
			r[B.OMBRO_D] *= a.qz(-15.0 * up)
			r[B.CABECA] *= a.qz(7.0 * s * e) * a.qx(2.0 * e)
			if hands:
				for sd: int in [1, -1]:
					Poses.put(a, r, root, sd, Poses.G["aberta"], 0.8 * up)
		"desvia", "cora":
			r[B.CABECA] *= a.qy(24.0 * s * e) * a.qx(9.0 * e) * a.qz(3.0 * s * e)
			r[B.PEITO] *= a.qy(6.0 * s * b)
			a._eye_lead = Vector2(9.0 * s, -7.0) * e
		"engole":
			var gulp := exp(-pow((t - 0.5) / 0.12, 2.0))
			r[B.PESCOCO] *= a.qx(-3.0 * gulp * k)
			r[B.CABECA] *= a.qx(3.0 * gulp * k + 2.0 * e)
		"trinca":
			r[B.PEITO] *= a.qx(-3.0 * b)
			r[B.CABECA] *= a.qx(5.0 * e)
			a.curl = (a.curl as Vector2).lerp(Vector2(0.95, 0.95), b)
		"abana":
			r[B.CABECA] *= a.qy(13.0 * s * e) * a.qx(-3.0 * e)
			if hands:
				Poses.put(a, r, root, good, Poses.G["pare"], b, Vector3(0.05 * sin(t * 11.0), -0.05, 0.0) * H)
		"mao_peito":
			r[B.CABECA] *= a.qz(6.0 * s * e) * a.qx(3.0 * e)
			if hands:
				Poses.put(a, r, root, good, Poses.G["peito"], b)
		"olhos_molhados":
			r[B.CABECA] *= a.qx(6.0 * e) * a.qy(8.0 * s * sin(t * 0.9) * e)
			r[B.PEITO] *= a.qx(3.0 * b + 1.6 * maxf(0.0, sin(t * 6.5)) * e)
			a.eyes_shut = maxf(a.eyes_shut, 0.35 * e * maxf(0.0, sin(t * 2.1)))
		"coca_nuca":
			r[B.CABECA] *= a.qx(8.0 * e) * a.qz(-6.0 * good * e)
			if hands:
				var hd: Transform3D = a.fk(r, root, B.CABECA)
				a.reach(r, root, good, hd * Vector3(0.030 * good, -0.005 + 0.012 * sin(t * 9.0), -0.088), Vector3(-0.7 * good, 0.25, -0.5), hd.basis * Vector3(0, 0, 1), Vector3(good, 0.25, 0.2), b)
		"cruza":
			if hands:
				Poses._crossed(a, r, root, b)
			r[B.PEITO] *= a.qx(-3.0 * b)
			r[B.CABECA] *= a.qx(2.0 * e) * a.qz(4.0 * s * e)
		"palmas":
			if hands:
				var c := absf(sin(t * 12.0)) * 0.075
				for sd: int in [1, -1]:
					a.reach(r, root, sd, Vector3((0.012 + c) * sd, 0.735 * H, 0.27), Vector3(-0.15 * sd, 0.75, 0.6), Vector3(-sd, 0, 0.1), Vector3(sd, -0.8, -0.3), b)
			r[B.CABECA] *= a.qx(-3.0 * e)
		"gargalhada":
			# dobra o corpo, a mão vai na barriga, e o ar volta com a cabeça para trás
			var ha := sin(t * 14.0) * e * (0.65 + 0.35 * sin(t * 2.3))
			var bend := b * (0.65 + 0.35 * sin(t * 2.1 - 0.6))
			r[B.COLUNA] *= a.qx(15.0 * bend + 1.6 * ha)
			r[B.PEITO] *= a.qx(8.0 * bend + 1.6 * ha) * a.qy(5.0 * s * b)
			r[B.CABECA] *= a.qx(-12.0 * e + 7.0 * bend + 2.5 * ha) * a.qz(5.0 * s * e)
			r[B.OMBRO_E] *= a.qz(3.0 * ha)
			r[B.OMBRO_D] *= a.qz(-3.0 * ha)
			if hands:
				Poses.put(a, r, root, good, Poses.G["barriga"], b)
			a.jaw_open = maxf(a.jaw_open, (8.0 + 4.0 * ha) * e)
			a.eyes_shut = maxf(a.eyes_shut, 0.7 * e)
		"cobre_rosto":
			r[B.CABECA] *= a.qx(17.0 * e)
			r[B.PESCOCO] *= a.qx(5.0 * b)
			r[B.PEITO] *= a.qx(5.0 * b)
			if hands:
				var hd: Transform3D = a.fk(r, root, B.CABECA)
				for sd: int in [1, -1]:
					a.reach(r, root, sd, hd * Vector3(0.036 * sd, 0.030, 0.098), hd.basis * Vector3(-0.25 * sd, 0.95, -0.1), hd.basis * Vector3(-0.15 * sd, 0, -1), Vector3(0.6 * sd, -1.0, 0.25), b)
			a.eyes_shut = maxf(a.eyes_shut, e)
		"esfrega_braco":
			# se abraça de um lado só e passa a mão no outro braço
			r[B.CABECA] *= a.qx(6.0 * e) * a.qy(10.0 * s * e)
			r[B.PEITO] *= a.qx(3.0 * b)
			if hands:
				Poses.put(a, r, root, good, Poses.G["ombro_opp"], b, Vector3(0.0, -0.045 + 0.016 * sin(t * 5.0), 0.0) * H)
		"chega_perto":
			r[B.COLUNA] *= a.qx(8.0 * b)
			r[B.PEITO] *= a.qx(4.0 * b)
			r[B.CABECA] *= a.qx(-6.0 * e) * a.qz(6.0 * s * e) * a.qy(7.0 * s * e)
		"mao_queixo":
			r[B.CABECA] *= a.qz(5.0 * s * e) * a.qx(3.0 * e)
			if hands:
				Poses.put(a, r, root, good, Poses.G["queixo"], b)
	return root
