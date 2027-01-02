extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A abertura da luta como a TV mostra (4.63): a casa inteira e o locutor no centro, cada um no canto dele até ser chamado
## pelo nome, o campeão com o cinturão, o árbitro que chama os dois, a caminhada até o meio, a encarada rosto a rosto, as
## luvas, a placa do round 1 e o sinal de começar. O andamento, as vozes e as placas são do palco (`tv_opening.gd` diz
## quantos segundos cada trecho tem); aqui moram o corpo, o lugar de cada um e a câmera.
const Clock := preload("res://scripts/ui/fight2d/tv_opening.gd")
const Placa := preload("res://scripts/ui/fight2d/tv_card_3d.gd")
const GloveTouch := preload("res://scripts/ui/fight2d/glove_touch.gd")

## Os planos de cada trecho sem fala: [de que fração em diante, nome]. Os do locutor e dos cantos vêm do roteiro, em segundos.
const SHOTS := {
	"ficha": [[0.0, "casa"]],
	"juiz": [[0.0, "juiz"]],
	"centro": [[0.0, "passada"], [0.46, "chegada"]],
	"encarada": [[0.0, "olho_0"], [0.27, "olho_1"], [0.54, "perfil"]],
	"luvas": [[0.0, "luvas"]],
	"placa": [[0.0, "placa"]],
	"sinal": [[0.0, "sinal"]],
}
## Quem o público chama no canto sem ritual próprio, pelo jeito do atleta: [tomada, de onde, rosto].
const CALLED := {
	"show": ["festa_plateia", 0.3, "GLAD"], "guerra": ["festa_bracos", 4.7, "ROAR"], "humilde": ["aceno", 0.35, "GLAD"],
	"frio": ["espera_b", 0.4, "COLD"], "": ["festa_bracos", 0.35, "FOCUS"],
}
## Distância entre as duas cabeças na encarada, em alturas de cabeça do palco.
const NEAR := {"testa": 1.02, "olhar": 1.58, "fala": 1.74, "respeito": 2.10}
const HOST_AT := Vector3(0, 0, -0.5)

var _now := ""
var _t := 0.0
var _span := 1.0
var _shot := ""
var _last := ""
## Tempo desde o começo do plano no ar, e quanto ele dura.
var _in := 0.0
var _out := 1.0
var _side := 1.0
var _stare := "olhar"
## Quem fala na encarada, ou quem encosta a testa primeiro.
var _loud := 0
var _card: Placa
var _card_rig: Rig2D
var _eyes := Vector3.ZERO


func begin() -> void:
	var st := v.brain
	var key := hash([st._fgt[0].id, st._fgt[1].id, String(st.bout_info.get("event", ""))])
	_side = 1.0 if key % 2 == 0 else -1.0
	_last = ""
	_stare = _mode(key)
	_loud = 0 if float((st._temper[0] as Vector3).y) >= float((st._temper[1] as Vector3).y) else 1


## O clima entre os dois: rixa encosta a testa, ousado fala, dois frios se respeitam, o resto só olha.
func _mode(key: int) -> String:
	var st := v.brain
	if st.heated:
		return "testa"
	var bold := maxf((st._temper[0] as Vector3).y, (st._temper[1] as Vector3).y)
	var calm := minf((st._temper[0] as Vector3).z, (st._temper[1] as Vector3).z)
	if bold > 0.62 and key % 3 != 0:
		return "fala"
	if calm > 0.58 and bold < 0.55 or posmod(key, 7) == 0:
		return "respeito"
	return "olhar"


## Na placa e na grua a câmera está do lado de fora: o arame entre ela e a jaula fica.
func keeps_fence() -> bool:
	return _shot == "placa"


func full() -> bool:
	return bool(v.brain._act.get("full", true))


func _read() -> void:
	var st := v.brain
	var script: Dictionary = st._act.tv
	if st._loc_on():
		if st._loc_t < 0.0:
			_now = "ficha"
			_t = st._loc_t + Clock.CARD
			_span = Clock.CARD
		else:
			_now = "locutor"
			_t = st._loc_t
			_span = float(script.host)
		clock = st._loc_t + Clock.CARD
	else:
		var at := Clock.where(st._intro_p(), script.spans)
		_now = at.name
		_t = at.t
		_span = at.span
		clock = Clock.CARD + float(script.host) + float(at.since)
	var said: bool = script.shots.has(_now)
	var list: Array = script.shots[_now] if said else SHOTS[_now]
	var unit := 1.0 if said else _span
	var from := 0.0
	_out = _span
	for e: Array in list:
		if _t >= float(e[0]) * unit:
			_shot = e[1]
			from = float(e[0]) * unit
		else:
			_out = minf(_out, float(e[0]) * unit)
	_in = _t - from
	_out -= from
	if _now == "encarada" and not full():
		# Na luta do meio da noite são dois planos: o rosto de quem está por cima na história e os dois de perfil.
		_shot = "perfil" if k_of() >= 0.42 else "olho_%d" % (0 if _side > 0.0 else 1)
		_in = _t - (0.42 * _span if k_of() >= 0.42 else 0.0)
		_out = (0.58 if k_of() >= 0.42 else 0.42) * _span
	if _now == "placa" and (not full() or st.ring):
		_shot = "abre"


func k_of() -> float:
	return _t / maxf(0.01, _span)


## Quem está sendo apresentado.
func _star() -> int:
	return 1 if _now == "azul" else 0


# --- Gente ----------------------------------------------------------------------------------

func cue() -> String:
	return _now + _shot


func play() -> void:
	_read()
	for fig: Dictionary in v._figs:
		fig.root.visible = false
	if not v._ref_fig.is_empty():
		v._ref_fig.root.visible = false
	match _shot:
		"casa", "mestre", "grito":
			for i in 2:
				_warm(i)
			_ref_waits()
		"rosto", "corpo", "cinta", "gesto":
			_called(_star())
		"nome":
			_ref_waits()
		"juiz":
			_ref_calls()
		"passada", "chegada":
			for fig: Dictionary in v._figs:
				fig.root.visible = true
			_ref_between()
		"olho_0", "olho_1":
			_face_off()
		"perfil", "luvas":
			_face_off()
			_ref_between()
		"abre", "sinal":
			for fig: Dictionary in v._figs:
				fig.root.visible = true
			if _shot == "sinal":
				_ref_signals()
			elif not v._ref_fig.is_empty():
				v._ref_fig.root.visible = true


func cast() -> void:
	v._scene = "cena"
	var st := v.brain
	var host: Dictionary = {}
	if st.announcer != null:
		host = v._guest(st.announcer, 0.0)
		host.root.visible = false
	match _shot:
		"casa", "mestre", "grito", "nome":
			if not host.is_empty():
				_host(host)
			v._subjects = [host] if not host.is_empty() else [v._figs[0], v._figs[1]]
			for i in 2:
				_crew(i)
			if _shot == "casa":
				v._subjects = [v._figs[0], v._figs[1]]
				v.cues.celebrate(clampf(_in / 1.2, 0.0, 1.0), HOST_AT + Vector3.UP * 5.0, 0.8)
			elif not host.is_empty():
				v.cues.focus(clampf(clock / 2.0, 0.0, 1.0), HOST_AT + Vector3.UP * 4.0)
		"rosto", "corpo", "cinta", "gesto":
			var i := _star()
			v._subjects = [v._figs[i]]
			_crew(i)
			var at := head_of(v._figs[i]) - Vector3.UP * 2.0
			if _shot in ["gesto", "cinta"] and _champ(i):
				v.cues.belt(clampf(_in / maxf(0.5, _out), 0.0, 1.0), at + Vector3.UP * (2.6 if _shot == "gesto" else 0.6))
			else:
				v.cues.focus(clampf(_t / maxf(0.5, _span), 0.0, 1.0), at)
		"juiz":
			v._subjects = [v._ref_fig]
		"passada":
			v._subjects = [v._figs[_walker()]]
		"chegada", "abre", "sinal":
			v._subjects = [v._figs[0], v._ref_fig, v._figs[1]]
		"olho_0":
			v._subjects = [v._figs[0], v._figs[1]]
		"olho_1":
			v._subjects = [v._figs[1], v._figs[0]]
		"perfil", "luvas":
			v._subjects = [v._figs[0], v._ref_fig, v._figs[1]]
		"placa":
			_girl()


func _spot(i: int) -> Dictionary:
	return v._tv.corner.corner(i)


## Onde o atleta fica no canto dele, a um passo da grade.
func _post(i: int) -> Vector3:
	var c := _spot(i)
	return c.seat + c.ahead * 2.1 * float((v._figs[i].rig as Rig2D).height_k)


func _entry(i: int) -> String:
	return String(Signature.night(v.brain._fgt[i]).entrance)


## Aquecendo no canto enquanto o locutor fala. `calm`: o aquecimento leve, de quem só solta o pescoço e os ombros.
func _warm(i: int, calm := false) -> Look:
	var fig: Dictionary = v._figs[i]
	fig.root.visible = true
	var r: Rig2D = fig.rig
	var pair: Array = Cena3D.WARM.get(_entry(i), Cena3D.WARM.equipe)
	var clip := String(pair[0 if calm and pair[0] != "aquece_corre" else 1]) if not calm or pair[0] != "aquece_corre" else "aquece_ombros"
	var k := Take.new(clip, 0.0, 0.0, Tape.length(clip))
	lay(k, r, _post(i), float(_spot(i).yaw), true)
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, fmod(clock * 0.95 + 1.7 * i, maxf(0.5, k.span)))
	look.palms = Vector2(0.12, 0.12)
	look.mood = face_of(FOCUS, 0.12 + 0.10 * sin(clock * 4.6 + i), wink(i * 1.3))
	if not calm:
		wear(fig, look)
	return look


## O técnico e o auxiliar por fora da grade, atrás do atleta deles, com a mão no arame.
func _crew(i: int) -> void:
	var st := v.brain
	var c := _spot(i)
	var ahead: Vector3 = c.ahead
	var right: Vector3 = c.right
	var rim: Vector3 = -ahead * ((c.seat as Vector3).length() + 2.0)
	var spots := [1.9 * _side, -2.7 * _side]
	if i == _star() and _shot in ["rosto", "corpo", "cinta", "gesto"]:
		# Fora da linha entre a lente e a cabeça dele: a câmera contorna o rosto por um lado e filma o gesto pelo outro.
		spots = [1.9 * _flank(i), 3.3 * _flank(i)] if _shot in ["rosto", "cinta"] else [-0.7 * _flank(i), 4.1 * _flank(i)]
	for n in 2:
		var rig: Rig2D = st.coaches[i] if n == 0 and i < st.coaches.size() else v._tv.extra(i)
		if rig == null:
			continue
		var fig: Dictionary = v._guest(rig, -2.0)
		var r: Rig2D = fig.rig
		var flank := signf(float(spots[n]))
		var at := rim - ahead * 1.25 * r.height_k + right * float(spots[n]) * r.height_k
		var look := stand(fig, at, c.seat, "fala_solta" if n == 0 else "fala_outro", i * 1.7 + n, 0.45)
		var s := 0 if flank < 0.0 else 1
		var z := 1.0 if s == 0 else -1.0
		Actor.reach(look.p, r, s, at + ahead * 0.98 * r.height_k - right * flank * 0.2 + Vector3.UP * 5.9 * r.height_k, P.chest_of(look.p).z * z - Vector3.UP * 0.6)
		watch(look, _post(i) + Vector3.UP * 6.0, 0.9)
		look.mood = face_of(URGE, chatter(i * 2.0 + n) * (1.0 if n == 0 else 0.3))
		wear(fig, look)


## De que lado do atleta a câmera fica quando filma o rosto dele.
func _flank(i: int) -> float:
	return _side if i == 0 else -_side


# --- Locutor --------------------------------------------------------------------------------

func _host(fig: Dictionary) -> void:
	var st := v.brain
	fig.root.visible = true
	var jaw := st.ring_voice.jaw(st._rt)
	if _shot == "nome":
		var i := _star()
		var to := Actor.yaw_of((_post(i) - HOST_AT) * FLAT)
		# Abre o braço para o canto na hora do nome.
		var heat := smoothstep(0.15, 0.55, _in) * (1.0 - smoothstep(_out - 0.2, _out + 0.1, _in) * 0.4)
		# Sem o nome gravado, a boca diz assim mesmo o que está na placa.
		var said := st.ring_voice.talking(st._rt)
		announce(fig, HOST_AT, rad_to_deg(to), clock, "fala_solta", heat, jaw if said or _in < 0.25 or _in > 1.2 else chatter(0.3) * 1.1)
		return
	var shout := float(st._act.tv.shout)
	var heat := smoothstep(shout - 0.1, shout + 0.45, st._loc_t) * (1.0 - smoothstep(shout + 1.9, shout + 2.5, st._loc_t))
	announce(fig, HOST_AT, 90.0 - 8.0 * _side, maxf(0.0, clock), "fala_calma", heat, jaw)


# --- Apresentação de cada um ----------------------------------------------------------------

func _champ(i: int) -> bool:
	var st := v.brain
	return bool((st._info[i] as Dictionary).get("champ", false)) and v._figs[i].has("strap")


## De perto ele só respira e espera. Chamado pelo nome, faz o gesto dele.
func _called(i: int) -> void:
	var fig: Dictionary = v._figs[i]
	var r: Rig2D = fig.rig
	fig.root.visible = true
	if _shot in ["rosto", "corpo", "cinta"]:
		var look := _warm(i, true)
		var c := _spot(i)
		# Os olhos saem da lona e acham o outro lado da jaula.
		var up := smoothstep(0.7, 1.3, _in) if _shot == "rosto" else 1.0
		var far: Vector3 = _post(1 - i) + Vector3.UP * 6.2
		var low: Vector3 = look.p[P.HEAD] + c.ahead * 6.0 - Vector3.UP * 3.4
		watch(look, low.lerp(far, up), 0.85)
		look.mood = face_of(FOCUS, 0.08 + 0.06 * sin(clock * 3.1), maxf(wink(0.9), (1.0 - smoothstep(0.25, 0.6, _in)) * 0.9 * float(_shot == "rosto")))
		if _champ(i):
			_belt_up(fig, look, 0.0)
		else:
			wear(fig, look)
		return
	if _champ(i):
		var look := _warm(i, true)
		look.mood = face_of(ROAR, 0.55 + 0.35 * sin(_in * 3.0), 0.0)
		look.eyes = turn(look.eyes, (_spot(i).ahead + Vector3.UP * 0.35).normalized(), 0.8)
		_belt_up(fig, look, smoothstep(0.15, 0.75, _in))
		return
	wear(fig, _deed(i, fig, r, _in))


## O cinturão do ombro para o alto, aberto entre as duas mãos.
func _belt_up(fig: Dictionary, look: Look, k: float) -> void:
	var r: Rig2D = fig.rig
	var u := r.height_k
	var c := P.chest_of(look.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# Com ele no ombro esquerdo, a mão esquerda segura a ponta da frente e a direita fica solta.
		var rest := look.p[P.NECK] + (c.x * 0.95 - c.y * 1.25 - c.z * 0.50) * u if s == 1 else look.p[P.WR + s]
		var high := look.p[P.NECK] + (Vector3.UP * (2.95 + 0.07 * sin(clock * 5.0 + s)) + c.z * z * 1.12 + c.x * 0.30) * u
		Actor.reach(look.p, r, s, rest.lerp(high, k), (c.z * z * 0.9 - Vector3.UP * 0.35).lerp(c.z * z * 0.8 + c.x * 0.25, k))
	look.palms = Vector2(0.15, 0.15)
	wear(fig, look)
	var prop: BeltProp = v.belt_of(fig)
	if prop == null:
		return
	var body: Human3D = fig.body
	var worn := prop.shoulder(body, 1)
	if k <= 0.0:
		prop.put(worn)
		return
	var open := prop.hands(BeltProp.palm(body, 0), BeltProp.palm(body, 1), Vector3.UP, c.x)
	prop.put(prop.mix(worn, open, k))


## O gesto do atleta quando o nome sai: o ritual da ficha dele, ou o jeito de quem não tem um.
func _deed(i: int, fig: Dictionary, r: Rig2D, t: float) -> Look:
	var kind := String((v.brain._info[i] as Dictionary).get("ritual", ""))
	var body: Human3D = fig.body
	var at := _post(i)
	var yaw := float(_spot(i).yaw)
	if kind == "ajoelha":
		return pray(r, body, at, yaw, t + 0.35)
	if kind not in ["sinal_da_cruz", "aponta_ceu", "reverencia", "wai_kru", "tapa", "grito", "pulos"]:
		var way_of: Array = CALLED.get(String(r.manner.get("cele", "")), CALLED[""])
		var k := Take.new(way_of[0], 0.0, float(way_of[1]), Tape.length(way_of[0]))
		lay(k, r, at, yaw, true)
		var one: Array[Take] = [k]
		var free := pose(r, body, one, fmod(t, maxf(0.5, k.span)))
		var base: Array = {"GLAD": GLAD, "ROAR": ROAR, "COLD": COLD, "FOCUS": FOCUS}[way_of[2]]
		free.palms = Vector2(0.75, 0.75) if way_of[0] in ["festa_plateia", "aceno"] else Vector2(0.10, 0.10)
		free.mood = face_of(base, -1.0 if way_of[2] != "FOCUS" else 0.15, wink(0.3))
		if way_of[2] == "COLD":
			watch(free, at + _spot(i).ahead * 12.0 + Vector3.UP * 5.8, 0.9)
		return free
	var k := Take.new("aquece_ombros", 0.0, 0.0, Tape.length("aquece_ombros"))
	lay(k, r, at, yaw, true)
	var list: Array[Take] = [k]
	var look := pose(r, body, list, fmod(clock * 0.6, maxf(0.5, k.span)))
	rite(look, r, kind, t)
	return look


# --- Encarada -------------------------------------------------------------------------------

func _walker() -> int:
	return 0 if _side > 0.0 else 1


## Frente a frente. O corpo é de gente esperando; o clima diz a distância, a cabeça, a boca e as mãos.
func _face_off() -> void:
	var st := v.brain
	st._greet._decide(st)
	var looks: Array[Look] = []
	var mode := _stare
	var since := _t if _now == "encarada" else _t + 5.0
	for i in 2:
		var fig: Dictionary = v._figs[i]
		fig.root.visible = true
		var r: Rig2D = fig.rig
		var sgn := -1.0 if i == 0 else 1.0
		var look := idle(fig, Vector3(sgn * 1.45 * r.height_k, 0, 0), 0.0 if i == 0 else 180.0, Cena3D.WAITS[posmod(i * 2 + int(_side), 4)], clock + i * 1.9, 0.55, 0.10, false)
		var right := Vector3(-sgn, 0, 0).cross(Vector3.UP)
		var press := 0.17 if mode == "testa" else 0.055
		lean(look.p, right, -(press + 0.012 * sin(clock * 2.1 + i * 1.4)))
		# O peso troca de pé, a cabeça não sai da frente da do outro.
		settle_head(look.p, Vector3.BACK, 0.05 * sin(clock * 0.9 + i * 2.0))
		looks.append(look)
	# As duas cabeças param na distância do clima, sem ninguém dentro de ninguém.
	# Para tocar as luvas eles abrem um passo.
	var want: float = NEAR[mode] if _now != "luvas" else (2.55 if st._greet.mode != GloveTouch.COLD else NEAR[mode] + 0.3)
	var gap := (looks[1].p[P.HEAD] - looks[0].p[P.HEAD]).x
	var u0: float = v._figs[0].rig.height_k
	var into := smoothstep(0.0, 1.6, since) if mode == "testa" else 1.0
	for i in 2:
		move(looks[i].p, Vector3((1.0 if i == 0 else -1.0) * (gap - lerpf(want + 0.35, want, into) * u0) * 0.5, 0, 0))
	for i in 2:
		_stare_as(i, looks, mode, since)
	if _now == "luvas":
		_greet(looks)
	for i in 2:
		wear(v._figs[i], looks[i])
	_eyes = (looks[0].p[P.HEAD] + looks[1].p[P.HEAD]) * 0.5


func _stare_as(i: int, looks: Array[Look], mode: String, t: float) -> void:
	var look := looks[i]
	var r: Rig2D = v._figs[i].rig
	var u := r.height_k
	var foe := looks[1 - i].p[P.HEAD]
	var ahead := Vector3(1.0 if i == 0 else -1.0, 0, 0)
	watch(look, foe, 1.0)
	look.palms = Vector2(0.08, 0.08)
	look.mood = face_of(FOCUS, 0.03, wink(i * 1.55 + 0.4))
	match mode:
		"testa":
			# Queixo para dentro, olhando por baixo da sobrancelha, um empurrando o outro.
			look.crown = (Vector3.UP + ahead * 0.42).normalized()
			look.eyes = (ahead + Vector3.UP * 0.02).normalized()
			look.mood = face_of(COLD, 0.05 if i != _loud else chatter(0.7) * 0.9, 0.0)
		"fala":
			if i == _loud:
				look.mood = face_of([0.05, 0.0, 0.0, 0.10, 0.25, 0.45], chatter(0.2))
				look.crown = (Vector3.UP + ahead.cross(Vector3.UP) * 0.16 * sin(t * 1.7)).normalized()
				# O dedo no peito do outro, e depois o polegar no próprio.
				var point := smoothstep(0.5, 0.85, t) * (1.0 - smoothstep(2.4, 2.8, t))
				var c := P.chest_of(look.p)
				var s := 1 if i == 0 else 0
				var z := 1.0 if s == 0 else -1.0
				var goal := look.p[P.SH + s] + (ahead * 1.05 - Vector3.UP * (0.55 - 0.12 * sin(t * 7.0)) - c.z * z * 0.25) * u
				Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, point), c.z * z * 0.8 - Vector3.UP)
			else:
				look.mood = face_of([0.05, 0.02, 0.05, 0.25, 0.35, 0.12], 0.02, wink(0.8))
		"respeito":
			var nod := sin(PI * smoothstep(1.2 + 0.7 * i, 2.0 + 0.7 * i, t))
			look.eyes = turn(look.eyes, (ahead - Vector3.UP * 0.55).normalized(), nod * 0.75)
			look.mood = face_of([0.03, 0.03, 0.0, 0.12, 0.12, 0.22], 0.03, maxf(wink(i * 1.2), nod * 0.6))
		"olhar":
			if i == _loud:
				look.crown = (Vector3.UP + ahead.cross(Vector3.UP) * 0.20 * smoothstep(1.0, 2.4, t)).normalized()
			look.mood = face_of([0.04, 0.03, 0.08, 0.40, 0.42, 0.0], 0.03, wink(i * 1.55 + 0.4))


## As luvas. Quem não quer conversa deixa a mão do outro no ar.
func _greet(looks: Array[Look]) -> void:
	var st := v.brain
	var p := st._intro_p()
	var mode := st._greet.mode
	var offer := GloveTouch._offer(p)
	for i in 2:
		var r: Rig2D = v._figs[i].rig
		var u := r.height_k
		var look := looks[i]
		var ahead := Vector3(1.0 if i == 0 else -1.0, 0, 0)
		var gives := mode == GloveTouch.TOUCH or mode == GloveTouch.RUSH and i != st._greet.rusher
		if gives:
			for s in 2:
				if mode == GloveTouch.RUSH and s == (1 if i == 0 else 0):
					continue
				var z := 1.0 if s == 0 else -1.0
				var across := ahead.cross(Vector3.UP) * z
				# Os punhos se encontram no meio dos dois, na altura do peito. Sem resposta, a mão fica estendida.
				var goal := Vector3(-ahead.x * (0.56 if mode == GloveTouch.TOUCH else 0.10) * u, (4.85 if mode == GloveTouch.TOUCH else 5.15) * u, 0) + across * 0.40 * u
				Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, offer), across * 0.7 - Vector3.UP)
			look.eyes = turn(look.eyes, (ahead - Vector3.UP * 0.5).normalized(), offer * 0.5)
			look.palms = Vector2(0.0, 0.0)
		elif mode != GloveTouch.TOUCH:
			# Baixa os olhos para a mão, volta para o rosto do outro e recusa com a cabeça.
			var sees := smoothstep(0.800, 0.812, p) * (1.0 - smoothstep(0.820, 0.832, p))
			var no := smoothstep(0.826, 0.834, p) * (1.0 - smoothstep(0.852, 0.862, p))
			look.mood = face_of(COLD, 0.03)
			look.crown = (Vector3.UP + ahead * 0.25).normalized()
			look.eyes = turn(look.eyes, (ahead - Vector3.UP * 0.62).normalized(), sees * 0.8)
			look.eyes = turn(look.eyes, (ahead + ahead.cross(Vector3.UP) * 0.5 * sin(_t * 13.0)).normalized(), no * 0.8)
		var away := smoothstep(0.838, 0.86, p) * 0.9
		move(look.p, -ahead * away * u)


# --- Árbitro --------------------------------------------------------------------------------

func _ref_ready() -> Dictionary:
	var fig := v._ref_fig
	if fig.is_empty():
		return {}
	v._pose_fighter(fig, -v._ref_back)
	fig.root.visible = true
	return fig


## Enquanto o locutor fala, ele espera perto da grade, de mãos à frente.
func _ref_waits() -> void:
	var fig := _ref_ready()
	if not fig.is_empty():
		wear(fig, stand(fig, Vector3(2.0, 0, -(v._bowl.apothem - 3.4)), Vector3.ZERO, "fala_calma", 1.5))


## Olha para um canto, olha para o outro e chama os dois com as mãos.
func _ref_calls() -> void:
	var fig := _ref_ready()
	if fig.is_empty():
		return
	var r: Rig2D = fig.rig
	var u := r.height_k
	var look := idle(fig, Vector3(0, 0, -2.4), 90.0, "fala_calma", clock, 0.7, 0.3, false)
	var c := P.chest_of(look.p)
	var first := smoothstep(0.15, 0.45, _in) * (1.0 - smoothstep(0.95, 1.2, _in))
	var second := smoothstep(0.95, 1.25, _in) * (1.0 - smoothstep(1.75, 2.0, _in))
	var both := smoothstep(1.7, 2.05, _in)
	# De frente para a câmera, a mão direita dele aponta para o canto vermelho.
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var k := maxf(first if s == 0 else second, both)
		var pull := 0.5 + 0.5 * sin(_in * 9.0)
		var out := look.p[P.SH + s] + (c.z * z * lerpf(1.75, 1.20, both * pull) + c.x * 0.75 - Vector3.UP * (0.15 - 0.30 * both * pull)) * u
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(out, k), c.z * z * 0.2 - Vector3.UP)
	look.palms = Vector2(0.9, 0.9)
	watch(look, look.p[P.HEAD] + Vector3((second - first) * 9.0, 0.0, 6.0), 0.9)
	look.mood = face_of([0.0, 0.0, 0.0, 0.15, 0.0, 0.0], chatter() * 0.8, wink(0.2))
	wear(fig, look)


## No meio dos dois, um passo atrás: fala com um, fala com o outro e, no fim, manda tocar as luvas.
func _ref_between() -> void:
	var fig := _ref_ready()
	if fig.is_empty():
		return
	var r: Rig2D = fig.rig
	var u := r.height_k
	var talking := _now in ["encarada", "luvas"]
	var back := 3.5 if _stare != "testa" else 2.7
	# Na linha de quem filma: a cabeça dele aparece no vão entre as duas.
	var from := PI * 0.5 + (0.02 if _now == "encarada" else -0.12 if _now == "luvas" else 0.18) * _side
	var post := -eye(from, 0.0) * back * u
	var look := idle(fig, post, 90.0, "fala_solta", clock, 0.8, 0.75 if talking else 0.35, false)
	settle_head(look.p, Vector3.RIGHT, post.x)
	var c := P.chest_of(look.p)
	if talking:
		var turn_to := clampf(sin(clock * 1.35) * 1.6, -1.0, 1.0)
		watch(look, Vector3(turn_to * 1.6, look.p[P.HEAD].y - 0.1, 0.6), 0.9)
		look.mood = face_of([0.0, 0.0, 0.0, 0.18, 0.0, 0.0], chatter(0.4), wink(0.6))
		var part := smoothstep(0.55, 0.75, k_of()) if _now == "encarada" and _stare == "testa" else (smoothstep(0.55, 0.9, k_of()) if _now == "luvas" else 0.0)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			# As duas mãos na altura do peito, palma para cada um: pronto para separar.
			var guard := look.p[P.NECK] + (c.x * lerpf(1.10, 1.80, part) - c.y * lerpf(1.45, 0.95, part) + c.z * z * lerpf(0.55, 1.15, part)) * u
			Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(guard, maxf(0.65, part)), c.z * z * 0.8 - Vector3.UP)
		look.palms = Vector2(0.85, 0.85)
	else:
		var closer: Vector3 = seen(v._figs[_walker()]).p[P.HEAD]
		watch(look, closer, 0.85)
	wear(fig, look)


## Pronto? Pronto? E o braço desce.
func _ref_signals() -> void:
	var fig := _ref_ready()
	if fig.is_empty():
		return
	var r: Rig2D = fig.rig
	var u := r.height_k
	var k := k_of()
	var look := idle(fig, Vector3(0, 0, -2.9), 90.0, "fala_calma", clock, 0.8, 0.15, false)
	var c := P.chest_of(look.p)
	var red := smoothstep(0.05, 0.16, k) * (1.0 - smoothstep(0.30, 0.38, k))
	var blue := smoothstep(0.36, 0.47, k) * (1.0 - smoothstep(0.60, 0.68, k))
	var up := smoothstep(0.66, 0.80, k)
	var down := smoothstep(0.88, 0.97, k)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var point := red if s == 0 else blue
		var goal := look.p[P.SH + s] + (c.z * z * 1.95 + c.x * 0.45 + Vector3.UP * 0.05) * u
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, point), c.z * z * 0.15 - Vector3.UP)
		if s == 0 and up > 0.0:
			var high := look.p[P.SH] + (Vector3.UP * 2.15 + c.x * 0.35 + c.z * 0.25) * u
			var low := look.p[P.SH] + (c.x * 1.55 - Vector3.UP * 0.75) * u
			Actor.reach(look.p, r, 0, look.p[P.WR].lerp(high.lerp(low, down), up), c.z * 0.9 - Vector3.UP * 0.3)
	if down > 0.0:
		lean(look.p, c.z, -0.20 * down)
	look.palms = Vector2(0.55, 0.45)
	watch(look, look.p[P.HEAD] + Vector3((blue - red) * 9.0, -0.4, 5.0), 0.9)
	var says := red * absf(sin(k * 30.0)) + blue * absf(sin(k * 30.0)) + up * (1.0 - smoothstep(0.97, 1.0, k))
	look.mood = face_of([0.0, 0.0, 0.0, 0.25, 0.0, 0.0], clampf(says * 0.85, 0.0, 1.0), 0.0)
	wear(fig, look)


# --- Placa do round 1 -----------------------------------------------------------------------

func _girl() -> void:
	if _card == null:
		_card = Placa.new(v)
		_card.number = 1
	if _card_rig == null:
		_card_rig = v.brain.card_girl(1)
		v.brain.tint_card_girl(_card_rig, 1)
	_card.who = _card_rig
	# Já vem andando quando o plano abre; o aceno fecha.
	_card.since = 1.35 + _in
	_card.cast()


# --- Câmera ---------------------------------------------------------------------------------

func lens(dt: float, cut: bool) -> void:
	if _shot != _last:
		_last = _shot
		cut = true
	var narrow := aspect() < 0.8
	match _shot:
		"casa":
			# A grua: a jaula acesa, os dois nos cantos e a casa em volta.
			v._cam.fov = 41.0 if not narrow else 58.0
			var a := PI * 0.5 - (0.62 - 0.035 * _in) * _side
			var far := 33.0 - 1.2 * _in
			place(Vector3(cos(a) * far, 14.5 - 0.5 * _in, sin(a) * far), Vector3(0, 3.4, 0), 6.0, dt, cut)
		"mestre", "grito", "nome":
			_lens_host(dt, cut, narrow)
		"rosto", "corpo", "cinta", "gesto":
			_lens_star(dt, cut, narrow)
		"juiz":
			var p := seen(v._ref_fig).p
			var u: float = v._ref_fig.rig.height_k
			var head := p[P.HEAD]
			_yaw = PI * 0.5 + (0.24 - 0.05 * _in) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.75 * u, p[P.HIP] + Vector3.UP * 0.2 * u, p[P.EL], p[P.EL + 1]])
			if not narrow:
				list.append_array(PackedVector3Array([p[P.WR], p[P.WR + 1]]))
			frame_in(list, p[P.HIP] + Vector3.UP * 1.75 * u, eye(_yaw, 0.02), 0.35 * u, 27.0, 13.5)
			shoot(list, p[P.HIP] + Vector3.UP * 1.75 * u, eye(_yaw, 0.02), 0.35 * u, 4.0, dt, cut, 8.5)
		"passada":
			var fig: Dictionary = v._figs[_walker()]
			var p := seen(fig).p
			var u: float = fig.rig.height_k
			var head := p[P.HEAD]
			var goes := 0.0 if _walker() == 0 else PI
			_yaw = goes + (0.52 - 0.14 * _in) * (1.0 if _walker() == 0 else -1.0)
			v._cam.fov = 28.0
			var list := PackedVector3Array([head + Vector3.UP * 0.85 * u, p[P.HIP] - Vector3.UP * 0.2 * u, p[P.EL], p[P.EL + 1]])
			shoot(list, p[P.HIP] * FLAT + Vector3.UP * 4.9 * u, eye(_yaw, 0.0), 0.45 * u, 13.0, dt, cut, 8.5, 1.4)
		"chegada":
			_lens_pair(dt, cut, 29.0, 0.20 - 0.04 * _in, 0.02, 2.5, 0.85)
		"olho_0", "olho_1":
			_lens_eyes(0 if _shot == "olho_0" else 1, dt, cut, narrow)
		"perfil":
			var push := smoothstep(0.0, maxf(1.0, _span * 0.5), _in)
			v._cam.fov = 17.0
			var u: float = maxf(v._figs[0].rig.height_k, v._figs[1].rig.height_k)
			var half := lerpf(1.75, 1.35, push) * u if not narrow else 1.25 * u
			var aim := _eyes - Vector3.UP * lerpf(0.42, 0.26, push) * u
			var list := PackedVector3Array([aim + Vector3(half, 0.95 * u, 0), aim + Vector3(-half, -1.0 * u, 0)])
			shoot(list, aim, eye(PI * 0.5 + lerpf(0.10, -0.06, push) * _side, -0.03), 0.1 * u, 3.0, dt, cut, 7.0, 0.7)
		"luvas":
			_lens_pair(dt, cut, 25.0, -0.16 + 0.05 * _in, 0.015, 3.2, 0.75)
		"abre":
			v._cam.fov = 38.0 if not narrow else 56.0
			place(Vector3(5.0 * _side, 10.5 - 1.5 * _in, 24.0), Vector3(0, 3.0, 0), 5.0, dt, cut)
		"placa":
			_card.lens(dt, cut)
		"sinal":
			_lens_signal(dt, cut, narrow)


func _lens_host(dt: float, cut: bool, narrow: bool) -> void:
	var host: Dictionary = v._subjects[0]
	var p := seen(host).p
	if p.size() != P.COUNT:
		return
	var u: float = host.rig.height_k
	var head := p[P.HEAD]
	var mid := p[P.HIP] * FLAT
	match _shot:
		"mestre":
			_yaw = PI * 0.5 - (0.34 - 0.07 * _in) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.9 * u, mid + Vector3.UP * 2.7 * u, p[P.EL], p[P.EL + 1]])
			frame_in(list, mid + Vector3.UP * 5.0 * u, eye(_yaw, -0.01), 0.5 * u, 26.0, 13.0)
			shoot(list, mid + Vector3.UP * 5.0 * u, eye(_yaw, -0.01), 0.5 * u, 4.0, dt, cut, 9.0)
		"grito":
			# De baixo, no grito: a boca, o microfone e as luzes atrás.
			_yaw = PI * 0.5 + (0.46 - 0.05 * _in) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.85 * u, p[P.NECK] - Vector3.UP * 1.25 * u, head + Vector3(1.15 if not narrow else 0.8, 0, 0) * u, head - Vector3(1.15 if not narrow else 0.8, 0, 0) * u])
			frame_in(list, head - Vector3.UP * 0.45 * u, eye(_yaw, -0.12), 0.15 * u, 22.0, 12.0)
			shoot(list, head - Vector3.UP * 0.45 * u, eye(_yaw, -0.12), 0.15 * u, 4.0, dt, cut, 7.0)
		"nome":
			var i := _star()
			_yaw = Actor.yaw_of((_post(i) - HOST_AT) * FLAT) + (0.58 - 0.10 * _in) * (1.0 if i == 0 else -1.0)
			var list := PackedVector3Array([head + Vector3.UP * 0.95 * u, mid + Vector3.UP * 3.0 * u, p[P.EL], p[P.EL + 1]])
			if not narrow:
				list.append(p[P.WR])
			frame_in(list, mid + Vector3.UP * 5.1 * u, eye(_yaw, -0.03), 0.4 * u, 26.0, 12.5)
			shoot(list, mid + Vector3.UP * 5.1 * u, eye(_yaw, -0.03), 0.4 * u, 4.5, dt, cut, 8.5)


func _lens_star(dt: float, cut: bool, narrow: bool) -> void:
	var i := _star()
	var fig: Dictionary = v._figs[i]
	var p := seen(fig).p
	var u: float = fig.rig.height_k
	var head := p[P.HEAD]
	var c := _spot(i)
	var lean_to := _flank(i)
	if _shot == "rosto":
		# O operador contorna o rosto, de três quartos até quase de frente.
		_yaw = float(c.yaw) + lerpf(0.72, 0.24, smoothstep(0.0, _out, _in)) * lean_to
		var low := 1.75 if _champ(i) else 1.05
		var half := (1.25 if _champ(i) else 1.0) if not narrow else 0.8
		var list := PackedVector3Array([head + Vector3.UP * 0.72 * u, p[P.NECK] - Vector3.UP * low * u, head + c.right * half * u, head - c.right * half * u])
		var aim := (head + Vector3.UP * 0.72 * u + p[P.NECK] - Vector3.UP * low * u) * 0.5
		frame_in(list, aim, eye(_yaw, -0.03), 0.12 * u, 20.0, 11.5)
		shoot(list, aim, eye(_yaw, -0.03), 0.12 * u, 6.0, dt, cut, 6.5, 0.8)
		return
	if _shot == "corpo":
		# Inteiro, de baixo, enquanto o locutor lê o cartel.
		_yaw = float(c.yaw) + (-0.52 + 0.06 * _in) * lean_to
		var all := PackedVector3Array([head + Vector3.UP * 0.9 * u, p[P.HIP] * FLAT + Vector3.UP * (1.15 if not narrow else 1.5) * u, p[P.EL], p[P.EL + 1], p[P.WR], p[P.WR + 1]])
		var middle := p[P.HIP] * FLAT + Vector3.UP * 4.2 * u
		frame_in(all, middle, eye(_yaw, -0.13), 0.4 * u, 28.0, 14.5)
		shoot(all, middle, eye(_yaw, -0.13), 0.4 * u, 4.5, dt, cut, 9.0)
		return
	if _shot == "cinta":
		# Da placa do cinturão no ombro para o rosto de quem defende o título.
		var rise := smoothstep(_out * 0.38, _out * 0.80, _in)
		_yaw = float(c.yaw) + lerpf(-0.30, -0.12, rise)
		var gold: Vector3 = p[P.NECK] - c.right * 0.62 * u - Vector3.UP * 0.62 * u + c.ahead * 0.35 * u
		var aim := gold.lerp(head - Vector3.UP * 0.35 * u, rise)
		var wide := lerpf(0.95, 1.15, rise) * u
		v._cam.fov = 15.0
		var list := PackedVector3Array([aim + Vector3.UP * wide * 0.8, aim - Vector3.UP * wide * 0.8, aim + c.right * wide * (1.0 if not narrow else 0.6), aim - c.right * wide * (1.0 if not narrow else 0.6)])
		shoot(list, aim, eye(_yaw, -0.02), 0.1 * u, 9.0, dt, cut, 6.5, 0.6)
		return
	_yaw = float(c.yaw) + (-0.34 + 0.07 * _in) * lean_to
	var low_one := head.y < 5.2 * u
	var list := PackedVector3Array([head + Vector3.UP * 0.85 * u, p[P.EL], p[P.EL + 1], p[P.WR], p[P.WR + 1], p[P.HIP] * FLAT + Vector3.UP * (0.15 if low_one else 2.6) * u])
	if _champ(i):
		list.append(p[P.NECK] + Vector3.UP * 4.1 * u)
	var aim := p[P.HIP] * FLAT + Vector3.UP * ((3.3 if low_one else 5.2) + (0.7 if _champ(i) else 0.0)) * u
	frame_in(list, aim, eye(_yaw, -0.06), 0.45 * u, 27.0, 14.5)
	shoot(list, aim, eye(_yaw, -0.06), 0.45 * u, 4.5, dt, cut, 9.0)


## Por cima do ombro de um, o rosto do outro.
func _lens_eyes(i: int, dt: float, cut: bool, narrow: bool) -> void:
	var p := seen(v._figs[i]).p
	var u: float = v._figs[i].rig.height_k
	var head := p[P.HEAD]
	var flank := 1.0 if i == 0 else -1.0
	# O ombro e a nuca do outro ocupam a beirada do quadro e o rosto fica livre, qualquer que seja a distância entre eles.
	var near := (seen(v._figs[1 - i]).p[P.HEAD] - head) * FLAT
	var part := asin(clampf(lerpf(1.12, 1.0, smoothstep(0.0, 1.6, _in)) * u / maxf(0.4, near.length()), 0.0, 0.94))
	_yaw = Actor.yaw_of(near) + part * flank
	v._cam.fov = 17.0
	var half := 1.15 if not narrow else 0.75
	var across := eye(_yaw, 0.0).cross(Vector3.UP)
	var aim := head - Vector3.UP * 0.16 * u - across * flank * (0.30 if not narrow else 0.05) * u
	var list := PackedVector3Array([head + Vector3.UP * 0.72 * u, head - Vector3.UP * 1.05 * u, aim + across * half * u, aim - across * half * u])
	shoot(list, aim, eye(_yaw, 0.0), 0.1 * u, 5.0, dt, cut, 7.2, 0.8)


## Os dois e o árbitro, de lado.
func _lens_pair(dt: float, cut: bool, fov: float, turn_by: float, pitch: float, low: float, top: float) -> void:
	var a := seen(v._figs[0]).p
	var b := seen(v._figs[1]).p
	var u: float = maxf(v._figs[0].rig.height_k, v._figs[1].rig.height_k)
	var list := PackedVector3Array([a[P.HEAD] + Vector3.UP * top * u, b[P.HEAD] + Vector3.UP * top * u])
	for p: PackedVector3Array in [a, b]:
		list.append(p[P.HIP] * FLAT + Vector3.UP * low * u)
		list.append(p[P.EL])
		list.append(p[P.EL + 1])
	var aim := (a[P.HIP] + b[P.HIP]) * 0.5 * FLAT + Vector3.UP * (maxf(a[P.HEAD].y, b[P.HEAD].y) + top * u + low * u) * 0.5
	_yaw = PI * 0.5 + turn_by * _side
	frame_in(list, aim, eye(_yaw, pitch), 0.35 * u, fov, 14.6)
	shoot(list, aim, eye(_yaw, pitch), 0.35 * u, 4.5, dt, cut, 9.0)


## O árbitro no meio e os dois nas pontas do quadro, prontos.
func _lens_signal(dt: float, cut: bool, narrow: bool) -> void:
	var u: float = v._ref_fig.rig.height_k
	var list := PackedVector3Array([seen(v._ref_fig).p[P.HEAD] + Vector3.UP * 1.3 * u])
	for fig: Dictionary in v._figs:
		var p := seen(fig).p
		if narrow:
			# Em pé não cabem os três de corpo inteiro: fica o árbitro, com a frente de cada um entrando no quadro.
			list.append(Vector3(signf(p[P.HIP].x) * 3.4, 2.6 * u, p[P.HIP].z))
		else:
			list.append(Vector3(p[P.HIP].x + signf(p[P.HIP].x) * 0.4, 0.2, p[P.HIP].z))
	var aim := Vector3(0, (3.4 if not narrow else 4.2) * u, -1.2)
	var from := eye(PI * 0.5 + (0.12 - 0.04 * _in) * _side, 0.03)
	frame_in(list, aim, from, 0.2 * u, 33.0, 14.8)
	shoot(list, aim, from, 0.2 * u, 4.0, dt, cut, 11.0)
