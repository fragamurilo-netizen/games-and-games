extends RefCounted
## Luta de chão em volume. A transmissão diz a posição, quem está por cima e o lance; daqui saem os dois
## corpos encaixados (`mat_positions.gd`), que trocam de postura e de pegada o tempo todo, se empurram,
## respiram, batem com o peso do tronco e finalizam (`mat_fins.gd`). Queda e levantada seguem os caminhos
## delas: a passagem entre um e outro é misturada em `over`.
## Só mexe na malha mostrada. Devolve os pontos do corpo solto, que a gravação guarda e a reprise repete.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Positions := preload("res://scripts/ui/fight2d/mat_positions.gd")
const Fins := preload("res://scripts/ui/fight2d/mat_fins.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
const Apart := preload("res://scripts/ui/fight2d/apart_3d.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")

const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
## Nestes lances quem manda é a queda, a levantada ou o fim da luta.
const YIELD: Array[String] = ["levanta", "kd", "fim", "solta"]
const HOLDS: Array[String] = ["fin", "aperta", "pega_pescoco"]
const LANDING: Array[String] = ["queda", "puxa_guarda", "mat_return"]
## Mais depressa que isto (U por segundo) só a mão que bate; a dobra do cotovelo e do joelho gira até tantos radianos por segundo.
const REACH_V := 34.0
const BLOW_V := 62.0
const BEND_V := 11.0
const TRUNK_V := 8.0
## Quanto a rótula sai da frente do corpo, em radianos: para dentro e para fora.
const KNEE_IN := 0.75
const KNEE_OUT := 1.45
## Grossura da coxa e da canela, em U, e quantas vezes a separação se repete por quadro.
const THIGH_R := 0.25
const SHIN_R := 0.16
const UNTANGLE := 5
const HOOK_A := Vector3(1.09, 1.02, -0.47)
const HOOK_K := Vector3(0.55, 0.75, 0.3)
const HOOK_B := Vector3(0.85, 0.40, 0.0)
const HOOK_L := Vector3(0.45, 0.30, 0.85)
const SHIFTS: Array[String] = ["passa", "raspa", "repoe"]
const CURL := 0.12 ## maior dobra da lombar de quem troca de posição no chão, em radianos
## As posturas de cada variação que o motor conhece (`ground_holds.gd`). A chave vazia é a posição comum. As da grade
## (`wall`) valem em qualquer uma. Postura de bater da variação: a primeira da lista que tiver `hit`.
const HOLD_AT := {
	"guarda": {"": [0, 1, 3], "aberta": [2, 1], "borboleta": [6, 1], "em_pe": [7, 8]},
	"meia": {"": [0, 1, 2]},
	"lateral": {"": [0, 1, 2, 3], "norte_sul": [4], "joelho": [5]},
	"montada": {"": [0, 1, 2, 3], "alta": [4]},
	"costas": {"": [0, 1, 2], "tartaruga": [3], "brucos": [4]},
}


## Um corpo no espaço: tronco, cabeça e o que cada mão e cada pé procura.
class Stance extends RefCounted:
	var hip := Vector3.ZERO
	var pel := Quaternion.IDENTITY
	var che := Quaternion.IDENTITY
	var head := Quaternion.IDENTITY
	var hand := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var elbow := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var foot := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var knee := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var toe := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var kneel := Vector2.ZERO
	var open := PackedFloat32Array([0.4, 0.4])

	## A bacia sai primeiro, o peito vem junto, e mãos e pés trocam um de cada vez.
	func toward(to: Stance, u: float, unit: float) -> Stance:
		var out := Stance.new()
		var w := smoothstep(0.0, 1.0, u)
		out.hip = hip.lerp(to.hip, w)
		out.pel = pel.slerp(to.pel, w)
		out.che = che.slerp(to.che, smoothstep(0.04, 1.0, u))
		out.head = head.slerp(to.head, smoothstep(0.0, 0.8, u))
		for s in 2:
			var late := 0.16 * float(s)
			var h := smoothstep(0.04 + late, 0.76 + late, u)
			var gap := hand[s].distance_to(to.hand[s])
			out.hand[s] = hand[s].lerp(to.hand[s], h) + Vector3.UP * sin(PI * h) * minf(0.30 * unit, gap * 0.22)
			out.elbow[s] = elbow[s].lerp(to.elbow[s], h)
			out.open[s] = lerpf(open[s], to.open[s], h) + 0.35 * sin(PI * h) * clampf(gap / unit, 0.0, 1.0)
			late = 0.18 * float(1 - s)
			var f := smoothstep(0.02 + late, 0.74 + late, u)
			var stride := foot[s].distance_to(to.foot[s])
			out.foot[s] = foot[s].lerp(to.foot[s], f) + Vector3.UP * sin(PI * f) * minf(0.35 * unit, stride * 0.16)
			out.kneel[s] = lerpf(kneel[s], to.kneel[s], f)
			out.knee[s] = knee[s].lerp(to.knee[s], f)
			out.toe[s] = toe[s].lerp(to.toe[s], f)
		return out


	## A entrada nas pernas: primeiro o corpo desce de nível com o peito à frente e as mãos baixas, aí o pé da frente pisa longe,
	## entre os pés do outro, e a perna de trás empurra e vem depois.
	func lunge(to: Stance, u: float, unit: float) -> Stance:
		var out := Stance.new()
		var low := smoothstep(0.0, 0.52, u)
		var go := smoothstep(0.06, 1.0, u)
		out.hip = hip.lerp(to.hip, go)
		out.hip.y = lerpf(hip.y, to.hip.y, low)
		out.pel = pel.slerp(to.pel, low)
		out.che = che.slerp(to.che, smoothstep(0.0, 0.60, u))
		out.head = head.slerp(to.head, smoothstep(0.0, 0.80, u))
		var way := (to.hip - hip) * Vector3(1, 0, 1)
		var first := 0 if (foot[0] - foot[1]).dot(way) > 0.0 else 1
		for s in 2:
			var h := smoothstep(0.02, 0.66, u)
			out.hand[s] = hand[s].lerp(to.hand[s], h)
			out.elbow[s] = elbow[s].lerp(to.elbow[s], h)
			out.open[s] = lerpf(open[s], to.open[s], h) + 0.35 * sin(PI * h)
			var f := smoothstep(0.02, 0.60, u) if s == first else smoothstep(0.36, 1.0, u)
			var stride := foot[s].distance_to(to.foot[s])
			out.foot[s] = foot[s].lerp(to.foot[s], f) + Vector3.UP * sin(PI * f) * minf(0.42 * unit, stride * (0.14 if s == first else 0.07))
			out.kneel[s] = lerpf(kneel[s], to.kneel[s], f)
			out.knee[s] = knee[s].lerp(to.knee[s], f)
			out.toe[s] = toe[s].lerp(to.toe[s], f)
		return out


	## Mistura simples, sem levantar mão nem pé.
	func mixed(to: Stance, w: float) -> Stance:
		var out := Stance.new()
		out.hip = hip.lerp(to.hip, w)
		out.pel = pel.slerp(to.pel, w)
		out.che = che.slerp(to.che, w)
		out.head = head.slerp(to.head, w)
		out.kneel = kneel.lerp(to.kneel, w)
		for s in 2:
			out.hand[s] = hand[s].lerp(to.hand[s], w)
			out.elbow[s] = elbow[s].normalized().lerp(to.elbow[s].normalized(), w)
			out.open[s] = lerpf(open[s], to.open[s], w)
			out.foot[s] = foot[s].lerp(to.foot[s], w)
			out.knee[s] = knee[s].normalized().lerp(to.knee[s].normalized(), w)
			out.toe[s] = toe[s].normalized().lerp(to.toe[s].normalized(), w)
		return out


## Medidas de cada um: tronco, pescoço, braço, antebraço, coxa, canela, meia bacia e ombro.
class Build extends RefCounted:
	var u := 1.0
	var trunk := 2.35
	var stalk := 0.64
	var arm := PackedFloat32Array([1.45, 1.30])
	var leg := PackedFloat32Array([1.73, 1.77])
	var hips := 0.48
	var kneecap := Rig2D.KNEE_R
	var shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var skin: Human3D = null


## Quanto a pose em volume vale agora (0 a 1) e os pontos de cada um.
var weight := 0.0
## A imagem cortou: a pose da lona entra inteira no quadro seguinte.
var cut := false
var live := false
## Verdadeiro da entrada da queda até a última mistura da saída.
var busy := false
var shown: Array = [PackedVector3Array(), PackedVector3Array()]
var gaze: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
var spine: Array = [[Vector3.UP, Vector3.UP], [Vector3.UP, Vector3.UP]]
var open: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## Só para conferir uma postura de cada vez (`tools/mat_sheet.gd`).
var pinned := -1

var _build: Array[Build] = [Build.new(), Build.new()]
var _now: Array = [null, null]
var _from: Array = [null, null]
var _g := ""
var _top := 0
## Nome da variação do motor em que a dupla está ("" na posição comum).
var _hold_name := ""
var _pick := 0
var _u := 1.0
var _rolling := false
var _long := 0.0
## Da finalização de volta para a posição.
var _leaving := false
## Quanto cada joelho e cada tornozelo está desviado das pernas do outro (dois joelhos e dois tornozelos de cada).
var _apart := PackedVector3Array()
var _solid := Solid.new()
## Os pontos já freados do quadro anterior, antes de separar os corpos.
var _calm: Array = [PackedVector3Array(), PackedVector3Array()]
var _span := 0.7
var _hold := 1.0
var _clock := -1.0
var _breath := Vector2.ZERO
var _strain := Vector2.ZERO
var _beat := 0
var _act_n := -1
var _yaw := 0.0
var _at := Vector3.ZERO
var _flat := Vector3.ZERO
## Na grade, com as costas de quem está por baixo viradas para a tela.
var _walled := false
var _flat_yaw := 0.0
var _flip := false
var _salt := 0
var _last: Array = [null, null]
var _ease: Array = [null, null]
## Quem está por baixo e vem apanhando não volta a oferecer o rosto entre um soco e outro: os braços
## ficam fechados e o queixo foge, e isso só passa com uns segundos sem levar. Um soco limpo fecha
## pouco, a sequência fecha tudo.
var _shell := Vector2.ZERO
var _shell_act := -1
var _lift: Array[Stance] = []
var _lift_n := -1
var _ease_age := 1.0
var _eased := -1
var _quick := Vector2i(-1, -1)
const EASE_S := 0.16
## A distância entre os dois troncos para um passar pelo outro, em U.
const CLEAR := 1.2
## A finalização em curso: a cena, a ficha dela, em que etapa está e quanto aperta (0 a 1).
var _key := ""
var _fin := {}
var _prey := 0
var _stage := "lock"
var _taut := 0.0
var _limp := 0.0
var _tap := -1.0:
	set(at):
		_tap = at
		_tap_on = smoothstep(0.0, 0.12, at) if at >= 0.0 else 0.0
## A mão que bate volta devagar para a pegada quando o árbitro chega.
var _tap_on := 0.0


## Onde cada mão deste corpo encosta no outro (`solid_bodies_3d.gd`).
func touch(i: int) -> PackedVector3Array:
	return _solid.touch[i]


func clear() -> void:
	_breath = Vector2.ZERO
	_strain = Vector2.ZERO
	_lift.clear()
	weight = 0.0
	live = false
	_g = ""
	_now = [null, null]
	_from = [null, null]
	_rolling = false
	_leaving = false
	_apart.clear()
	_solid.clear()
	_elbows = [[0.0, 0.0], [0.0, 0.0]]
	_sweep = [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
	_calm = [PackedVector3Array(), PackedVector3Array()]
	_last = [null, null]
	_ease = [null, null]
	_key = ""
	_fin = {}
	_taut = 0.0
	_limp = 0.0
	_tap = -1.0


## A cena da finalização que está na lona agora, ou vazio. Quem não encaixa larga antes do fim do lance;
## depois da batida a pegada fica até o árbitro separar.
func _held(brain: FightStage2D, type: String, p: float) -> String:
	if brain._sub.is_empty() or not Fins.V.has(String(brain._sub.key)) and String(brain._sub.key) not in ["darce_s", "anaconda"]:
		return ""
	if brain._ended:
		if brain._method != "FIN" or brain.fin_clock() > (1.7 if brain._fin_how == "sleep" else 1.0):
			return ""
	elif type not in HOLDS or type == "fin" and not bool(brain._sub.lock) and p > 0.66:
		return ""
	return "frontal" if bool(brain._sub.sprawl) and int(brain._sub.a) == int(brain._sub.s.top) else String(brain._sub.key)


## Acerta os dois corpos deste quadro. `figs` são os atletas da vista.
func step(brain: FightStage2D, figs: Array) -> void:
	var state := brain.st
	var act := brain._act
	var type := String(act.get("type", ""))
	var p := float(act.get("p", 0.0))
	var t := brain._time
	var dt := clampf(t - _clock, 0.0, 0.1) if _clock >= 0.0 else 0.0
	_clock = t
	var ground := String(state.get("pos", "solto")) == "chao" and int(state.get("top", -1)) in [0, 1]
	var held := _held(brain, type, p) if ground else ""
	var want := held != "" or ground and not brain._ended and not brain._between and type not in YIELD and not brain.boxing
	# A posição lateral do palco não tem um eixo para o joelho passar
	# pelo lado de fora da bacia. Assumir a descida com os dois corpos
	# em volume, partindo do último quadro da pegada em pé.
	var landing := type == "queda" and ground and bool(act.get("b",{}).get("ok",false)) and String(state.g) in ["lateral","meia","guarda","montada"]
	if type in LANDING and p < (0.49 if landing else 0.74):
		want = false
	_quick = Vector2i(-1, -1)
	if type == "gnp":
		var kind := String(act.get("gk", "soco"))
		var arm := 0 if String(act.get("arm", "na")) == "na" else 1
		_quick = Vector2i(int(act.get("side", -1)), {"cotovelada": FREE + arm, "joelhada": FREE + 2 + (1 if _mirror() < 0.0 else 0)}.get(kind, arm))
	# A queda que vai para o chão também passa pelo freio, antes de o encaixe assumir.
	busy = not AppSettings.reduce_motion and not brain.boxing and (ground and not brain._ended or held != "" or weight > 0.0)
	if AppSettings.reduce_motion or brain.boxing or (not ground and weight <= 0.0):
		clear()
		return
	if ground:
		_flat = Vector3(brain._ground_x0(state), 0.0, 0.0)
		_flat_yaw = PI if brain._ground_e(state) > 0.0 else 0.0
		_walled = _at_wall(brain, state)
		if _walled and _leaning():
			# Sentado na tela: o quadril para onde as costas encostam.
			_flat.x = cos(_flat_yaw) * (brain.bounds + 0.5 - Positions.WALL * _build[1 - clampi(int(state.top), 0, 1)].u)
		elif _leaning():
			# A dupla saiu da grade: ninguém fica sentado no ar.
			_hold = 0.0
	for i in 2:
		_measure(i, figs[i])
	# A queda gravada (`mat_flow_3d.gd`) leva os dois desde a pose em pé, sem esperar a descida da transmissão.
	var flow := ground and not brain._ended and not brain._between and _takes_over(brain, figs, type, p)
	if flow:
		want = true
		landing = false
	if landing and not brain.ring:
		# Escolher a marca da bacia antes da rotação do tronco. A
		# referência lateral ainda é a pegada em pé neste instante.
		var bottom := _build[1 - clampi(int(state.top),0,1)]
		var side := -brain._ground_e(state)
		var room := bottom.trunk + bottom.stalk + 0.39*bottom.u
		_flat.x = side*minf(side*_flat.x, brain.bounds+0.5-room)
	if not landing or brain._act_n != _lift_n:
		_lift.clear()
	if want and landing and _lift.is_empty() and p < 0.55:
		_lift_n = brain._act_n
		for i in 2:
			var last: Array = figs[i].get("spots", [])
			if last.size() != 3:
				_lift.clear()
				break
			_lift.append(_carried(last[0]))
	if want and not flow and (_g == "" or weight <= 0.0 and not live):
		_begin(brain, state)
		for i in 2:
			var seen: Array = figs[i].get("spots", [])
			_left[i] = seen[0] if seen.size() == 3 and weight <= 0.0 else PackedVector3Array()
	if want or weight > 0.0:
		_grip(brain, held, type, p, dt)
		if held == "":
			_change(brain, state, type, act)
		_drift(dt, type)
		_solve(brain, act, type, p, t, dt)
	live = want
	if want and (flow or cut or not _lift.is_empty()):
		weight = 1.0
	cut = false
	if not want or weight >= 1.0:
		_left = [PackedVector3Array(), PackedVector3Array()]
	weight = move_toward(weight, 1.0 if want else 0.0, dt / (0.42 if want else (0.85 if brain._ended else 0.36) + 0.2 * absf(_twist())))
	if weight <= 0.0 and not ground:
		clear()


## Quem herda desta classe pode tomar a queda desde o começo, pedir a pose a outra fonte e dizer que ela já vem pronta.
func _takes_over(_brain: FightStage2D, _figs: Array, _type: String, _p: float) -> bool:
	return false


func _aim(sheet: Dictionary, nudge: Array) -> Array:
	return _place(sheet, nudge)


## A postura de onde a finalização sai quando os dois estão longe dela.
func _base_of(spec: Dictionary) -> int:
	return int(spec.get("near", 0))


func flowing() -> bool:
	return false


func playing() -> bool:
	return false


## A pose da transmissão já no lugar e na direção em que os dois estão na lona, misturada com a do chão.
func over(i: int, goal: PackedVector3Array) -> PackedVector3Array:
	if _g == "":
		return goal
	if live and weight < 1.0 and (_left[i] as PackedVector3Array).size() == LooseBody.COUNT and not (shown[i] as PackedVector3Array).is_empty():
		# Quem chega à lona depois de um knockdown sai da pose em que está. A da transmissão, no mesmo quadro, já é outra: os dois
		# pulavam para ela e vinham tremendo até a posição.
		return LooseBody.blend(_left[i], shown[i], smoothstep(0.0, 1.0, weight))
	var body := goal
	var turn := _twist()
	if absf(turn) > 0.001 or _flat.distance_squared_to(_at) > 0.0001:
		# Fora do chão o desvio some junto com a pose.
		var k := 1.0 if live or _keeps else smoothstep(0.0, 1.0, weight)
		var spin := Basis(Vector3.UP, turn * k)
		var shift := (_at - _flat) * k
		body = goal.duplicate()
		for n in body.size():
			body[n] = _flat + shift + spin * (goal[n] - _flat)
	if weight <= 0.0 or (shown[i] as PackedVector3Array).is_empty():
		return body
	return LooseBody.blend(body, shown[i], smoothstep(0.0, 1.0, weight))


var _keeps := false
## A pose que estava na tela quando o chão assumiu, enquanto ele ainda entra.
var _left := [PackedVector3Array(), PackedVector3Array()]


## Nenhuma mão nem pé troca de lugar num quadro, e o cotovelo não vira para o outro lado de repente.
## `was` são os pontos do quadro anterior e `quick` a mão que está batendo (-1 sem golpe).
static func brake(was: PackedVector3Array, now: PackedVector3Array, dt: float, u: float, quick: int) -> PackedVector3Array:
	if was.size() != now.size() or dt <= 0.0 or was[HIP].distance_to(now[HIP]) > 1.2 * u:
		return now
	now = now.duplicate()
	# O tronco também não troca de inclinação num quadro.
	var line := now[NECK] - now[HIP]
	var before := was[NECK] - was[HIP]
	var lean := before.angle_to(line)
	if lean > TRUNK_V * dt and lean < PI - 0.01:
		var held := before.normalized().slerp(line.normalized(), TRUNK_V * dt / lean) * line.length() - line
		for n: int in [NECK, HEAD, SH, SH + 1, EL, EL + 1, WR, WR + 1]:
			now[n] += held
	var out := now.duplicate()
	for limb in 4:
		if limb == quick - FREE:
			continue
		var s := limb % 2
		var leg := limb > 1
		var a := (HP if leg else SH) + s
		var m := (KN if leg else EL) + s
		var e := (AN if leg else WR) + s
		var reach := (BLOW_V if limb == quick else REACH_V) * u * dt
		# O limite acompanha o corpo: só conta o que a mão anda além do ombro.
		var from := was[e] + (now[a] - was[a])
		var tip := from + (now[e] - from).limit_length(reach)
		var ray := (tip - now[a]).normalized()
		var pole := (now[m] - now[a]).slide((now[e] - now[a]).normalized())
		var old := (was[m] - was[a]).slide((was[e] - was[a]).normalized())
		var one := now[a].distance_to(now[m])
		var two := now[m].distance_to(now[e])
		pole = pole.slide(ray)
		old = old.slide(ray)
		if pole.length() < 0.04 * u and old.length() >= 0.04 * u:
			pole = old
		elif old.length() >= 0.04 * u:
			pole = pole.normalized()
			old = old.normalized()
			var turn := old.angle_to(pole)
			var most := BEND_V * dt * (1.8 if limb == quick else 1.0)
			if turn > most:
				var axis := old.cross(pole)
				axis = ray if axis.length() < 0.001 else axis.normalized()
				pole = old.rotated(axis, most)
		# Frear a rotação sobre o eixo pode levar a articulação presa
		# abaixo da lona, mesmo quando os dois quadros têm apoio válido.
		var floor_y := minf(LooseBody.RADIUS[e]*u,maxf(0.0,now[e].y))
		tip.y = maxf(tip.y,floor_y)
		var got := Motion.solve(now[a], now[m], tip, pole, one, two, 0.1, 1.0)
		var min_y := minf(LooseBody.RADIUS[m]*u,maxf(0.0,now[m].y))
		if got[0].y < min_y:
			# A dobradiça descreve uma circunferência em torno do eixo
			# ombro-pulso (ou bacia-tornozelo). Girar até o primeiro
			# contato, mantendo os dois comprimentos e o alvo.
			var hinge: Vector3 = got[0]
			var center := now[a]+ray*(hinge-now[a]).dot(ray)
			var radius := hinge.distance_to(center)
			var up := Vector3.UP.slide(ray)
			if radius>0.0001 and up.length_squared()>0.00001:
				var rise := clampf((min_y-center.y)/(radius*up.length()),-1.0,1.0)
				var side := ray.cross(up).normalized()
				if (hinge-center).dot(side)<0.0:
					side = -side
				got[0] = center + radius*(up.normalized()*rise+side*sqrt(maxf(0.0,1.0-rise*rise)))
			if got[0].y < min_y-0.0001:
				got[0] = _on_mat(now[a],got[0],one,min_y)
				got[1] = _on_mat(got[0],got[1],two,got[1].y)
		out[m] = got[0]
		out[e] = got[1]
		if leg:
			var toe := (now[TO + s] - now[e]).normalized()
			var last := (was[TO + s] - was[e]).normalized()
			var swing := last.angle_to(toe)
			if swing > BEND_V * dt and swing < PI - 0.01:
				toe = last.slerp(toe, BEND_V * dt / swing)
			var length := now[e].distance_to(now[TO+s])
			out[TO+s] = out[e]+toe*length
			if out[TO+s].y < 0.0:
				out[TO+s] = _on_mat(out[e],out[TO+s],length,0.0)
	return out


func quick(i: int) -> int:
	return _quick.y if _quick.x == i else -1


## Somado ao membro que bate com o cotovelo ou o joelho: esse segue o próprio arco, sem freio.
const FREE := 8


func _twist() -> float:
	return wrapf(_yaw - _flat_yaw, -PI, PI)


func _measure(i: int, fig: Dictionary) -> void:
	var r: Rig2D = fig.rig
	var body: Human3D = fig.body
	var b := _build[i]
	b.u = float(r.joints(0.0, 0.0, 1.0).U)
	b.trunk = r.torso_length * b.u
	b.stalk = 0.65 * b.u
	b.arm = PackedFloat32Array([r.upper_arm * r.reach_k * b.u, r.forearm * r.reach_k * b.u])
	b.leg = PackedFloat32Array([r.thigh_length * b.u, r.shin_length * b.u])
	b.hips = body.hw
	# Raio até a face anterior da rótula em dm da malha, com folga
	# para a pele na flexão profunda e a mistura dos ossos.
	b.kneecap = (0.568 + 0.055*smoothstep(1.03,1.16,r.inertia)) * body.unit
	b.shoulder = [body.shoulder_offset(0, b.u), body.shoulder_offset(1, b.u)]
	if b.skin != body:
		b.skin = body
		var vol := Apart.volumes_of(fig)
		var wide := {}
		for blob: Array in vol.blobs:
			wide[blob[0]] = maxf(float(wide.get(blob[0], 0.0)), (blob[2] as Vector3).x / b.u)
		_solid.fit(i, wide.get(Human3D.B_WAIST, 0.424), wide.get(Body3D.B_PELVIS, 0.463), vol.arm[3] / b.u, vol.leg[3] / b.u,
				(r.face.regua as Dictionary).get("alvo", {}) if r.face.has("regua") else {})


func _begin(brain: FightStage2D, state: Dictionary) -> void:
	_g = String(state.g)
	_hold_name = String(state.get("hold", ""))
	_top = clampi(int(state.top), 0, 1)
	_yaw = _flat_yaw
	_at = _flat
	_salt = brain._act_n
	# Quem está de lado fica quase sempre do outro lado do corpo, com o rosto para a câmera.
	_flip = (cos(_yaw) < 0.0) != (brain._hash01(_salt, 5) < 0.2)
	# Toda queda termina com o peso em cima: a primeira postura de cada posição é a de peito com peito. As outras vêm
	# depois, quando quem está por cima já se ajeitou.
	_pick = _choose(brain, 0) if pinned >= 0 or _walled or _hold_name != "" else 0
	_u = 1.0
	_hold = 0.9
	_now = [null, null]
	_act_n = brain._act_n


func _entry(type: String) -> String:
	return "pre" if _fin.has("pre") and type == "fin" else "lock"


## Entra na finalização, passa de uma etapa para a outra, aperta e, na defesa, volta para a posição.
func _grip(brain: FightStage2D, held: String, type: String, p: float, dt: float) -> void:
	if held == "":
		_taut = 0.0
		_tap = -1.0
		if _key != "":
			var legs := _key in LEG_LOCKS
			_key = ""
			_fin = {}
			_leaving = true
			if not brain._ended:
				# Quem escapou é quem se mexe primeiro.
				_go(_choose(brain, -1 if int(brain._act.get("side", _top)) == _top else 1, true), 0.88 if legs else 0.78, brain)
				_from_leg = legs
		return
	var span := float(brain._act.get("dur", 1.2)) / maxf(brain.time_scale, 0.2)
	if held != _key:
		_key = held
		_fin = Fins.sheet(held, _g)
		_prey = 1 - int(brain._sub.a)
		_stage = _entry(type)
		var spec: Dictionary = Positions.V[_g][_pick % (Positions.V[_g] as Array).size()]
		if (spec.has("near") or flowing()) and not brain._ended:
			# Em pé na guarda, no norte-sul ou de bruços o encaixe fica do outro lado do corpo: antes de atacar os
			# dois voltam para a postura mais próxima da posição, senão a canela cortava caminho por dentro do peito.
			_fin = _fin.duplicate()
			_fin.base = Positions.V[_g][_base_of(spec)]
			_stage = "base"
			_go(_pick, clampf(span * 0.34, 0.38, 0.6), brain)
		else:
			_go(_pick, clampf(span * (0.42 if _stage == "pre" else 0.58), 0.35, 0.95), brain)
	elif _stage == "base" and _u >= 0.94:
		_stage = _entry(type)
		_go(_pick, clampf(span * 0.38, 0.35, 0.8), brain)
	elif _stage == "pre" and _u >= 0.94:
		_stage = "lock"
		_go(_pick, clampf(span * 0.44, 0.35, 0.8), brain)
	_act_n = brain._act_n
	_tighten(brain, type, p, dt, _stage == "lock" and _u >= 1.0)


## O quanto a finalização aperta, se quem está preso já apagou e a mão que bate pedindo para parar.
func _tighten(brain: FightStage2D, type: String, p: float, dt: float, locked: bool) -> void:
	var goal := 0.0
	if brain._ended:
		goal = 1.0 if brain.fin_clock() < 0.55 or brain._fin_how == "sleep" and brain.fin_clock() < 1.1 else 0.0
	elif type == "aperta":
		# Cada etapa aperta um pouco mais, com o esforço subindo e cedendo dentro dela.
		goal = clampf((float(brain._sub.get("peak", 0.62)) - 0.62) / 0.2, 0.0, 1.0) * 0.72 + 0.28 * sin(PI * p)
	elif locked:
		goal = 0.22
	_taut = move_toward(_taut, goal, dt * 2.6)
	var slept := brain._ended and brain._fin_how == "sleep"
	_limp = smoothstep(0.1, 0.8, brain._end_t) if slept else 0.0
	_tap = brain._end_t if brain._ended and brain._fin_how in ["", "tap"] and brain.fin_clock() < 0.7 else -1.0
	# A mão chega à batida e sai dela aos poucos.
	if _tap >= 0.0:
		_tap_on *= 1.0 - smoothstep(0.52, 0.70, brain.fin_clock())


## A ficha com o aperto somado e, na hora de bater, com a mão de quem está preso no lugar da batida.
func _tight(sheet: Dictionary) -> Dictionary:
	var out := {}
	var pull: Dictionary = _fin.pull if _stage == "lock" else {}
	var loser := "T" if _prey == _top else "B"
	for who: String in ["T", "B"]:
		var body := (sheet[who] as Dictionary).duplicate()
		var more: Dictionary = pull.get(who, {})
		body.hip += (more.get("hip", Vector3.ZERO) as Vector3) * _taut
		for part: String in ["pel", "che"]:
			var lean := float(more.get(part, 0.0)) * _taut
			if lean != 0.0:
				var f: Vector3 = body[part][0]
				var up: Vector3 = body[part][1]
				var axis := f.cross(up).normalized()
				body[part] = [f.rotated(axis, lean), up.rotated(axis, lean)]
				if part == "che":
					body.head = (body.head as Vector3).rotated(axis, lean)
		for limb: String in ["arm", "leg"]:
			var list: Array = (body[limb] as Array).duplicate()
			for n in 2:
				var add: Vector3 = (more.get(limb + str(n), Vector3.ZERO) as Vector3) * _taut
				if add != Vector3.ZERO:
					list[n] = [_plus(list[n][0], add), list[n][1], list[n][2]]
			if limb == "arm" and who == loser and _tap >= 0.0:
				var tap: Array = _fin.tap
				list[int(tap[0])] = [_plus(tap[1], Vector3.UP * FightStage2D._tap_distance(_tap) * 2.0), tap[2], 0.9] + (list[int(tap[0])] as Array).slice(0, 3)
			body[limb] = list
		out[who] = body
	return out


static func _plus(at: Variant, add: Vector3) -> Variant:
	return (at as Vector3) + add if at is Vector3 else [at[0], (at[1] as Vector3) + add]


## Quem repõe, passa ou raspa empurra com o quadril: a bacia alinha com o tronco em vez de ficar encolhida embaixo dele.
func _flatten(bodies: Array, moving: bool, dt: float) -> void:
	_long = move_toward(_long, 1.0 if moving else 0.0, dt * (9.0 if moving else 2.2))
	if _long <= 0.0:
		return
	for i in 2:
		var b: Stance = bodies[i]
		# A lona e os ombros mudam a linha do tronco: vale a que sai no corpo, não a da ficha.
		for n in 2:
			var pel := Basis(b.pel)
			var up := b.hip.direction_to(_trunk(i, b)[NECK])
			var fold := atan2(up.dot(pel.x), up.dot(pel.y))
			if fold > CURL:
				b.pel = (Basis(pel.z, -(fold - CURL) * smoothstep(0.0, 1.0, _long)) * pel).get_rotation_quaternion()


## Troca de posição, de postura ou de quem manda.
func _change(brain: FightStage2D, state: Dictionary, type: String, act: Dictionary) -> void:
	var g := String(state.get("g", ""))
	var fresh := brain._act_n != _act_n
	_hold_name = String(state.get("hold", ""))
	if String(state.get("pos", "")) == "chao" and (g != _g or int(state.top) != _top) and Positions.V.has(g):
		var swapped := int(state.top) != _top
		_g = g
		_top = clampi(int(state.top), 0, 1)
		if swapped and _now[1 - _top] != null:
			# Quem estava por cima agora está deitado: o quadro do par passa para o quadril dele.
			_at = (_now[1 - _top] as Stance).hip * Vector3(1, 0, 1)
		var wait := float(act.get("dur", 0.75)) / maxf(brain.time_scale, 0.2) * 0.96 if type in SHIFTS else 0.7
		_go(0 if type in SHIFTS else _choose(brain, 0), clampf(wait, 0.45, 1.5), brain)
		_rolling = swapped and type == "raspa"
	elif fresh and type == "gnp" and int(act.get("side", -1)) == _top:
		var ready := _striking()
		if ready != _pick:
			_go(ready, 0.42, brain)
		_hold = maxf(_hold, 0.9)
	elif fresh and type == "disputa":
		# A ficha da disputa sempre identifica o de baixo. A tentativa
		# de ganhar postura, porém, começa nos joelhos do adversário.
		var b: Dictionary = act.get("b", {})
		var action := String(b.get("attempt",""))
		var pick := _choose(brain, -1)
		if pinned < 0:
			if action == "sobe" and b.get("wall", false) and _walled:
				# Para chegar à tela, primeiro senta a bacia e põe uma mão na lona.
				for n in (Positions.V[_g] as Array).size():
					if bool((Positions.V[_g][n] as Dictionary).get("wall", false)):
						pick = n
						break
			elif action == "troca":
				# O motor mudou de variação: o corpo vai para a postura dela, sem pressa de golpe.
				pick = _choose(brain, 0) if _hold_name == "" else int(HOLD_AT[_g][_hold_name][0])
			elif (action == "postura" and b.get("ok",true)) or (action == "prender" and not b.get("partial",false)):
				pick = _striking()
			elif action in ["prender","postura"] and _hold_name == "":
				pick = 1 if _g in ["montada","costas"] else 0
			elif action == "ponte" and _g in ["montada","lateral"] and _hold_name == "":
				pick = 2 if _g == "montada" else 1
		var span := float(act.get("dur",0.75)) / maxf(brain.time_scale,0.2)
		_go(pick, clampf(span * 0.94, 0.6, 1.1) if action == "troca" else clampf(span*0.58,0.32,0.76), brain)
	elif _u >= 1.0 and _hold <= 0.0 and type in ["", "pausa", "estudo", "move"]:
		var edge := brain._pin_edge
		var who := 1 if brain._hash01(_beat, 71) < 0.5 + 0.32 * edge else -1
		var tired := _tired(brain, _top if who == 1 else 1 - _top)
		_go(_choose(brain, who), lerpf(0.62, 1.0, brain._hash01(_beat, 23)) * (1.0 + 0.5 * tired), brain)
	_act_n = brain._act_n


## A dupla está na grade e a cabeça de quem está por baixo aponta para a tela.
func _at_wall(brain: FightStage2D, state: Dictionary) -> bool:
	if brain.ring or not bool(state.get("cage", false)) or String(state.get("g", "")) not in ["guarda", "meia"]:
		return false
	var way := cos(_flat_yaw)
	return _flat.x * way > brain.bounds - 7.0


## A postura de agora é uma das que usam a tela.
func _leaning() -> bool:
	return _key == "" and Positions.V.has(_g) and bool((Positions.V[_g][_pick % (Positions.V[_g] as Array).size()] as Dictionary).get("wall", false))


func _tired(brain: FightStage2D, i: int) -> float:
	return clampf(1.0 - float(brain.stamina[i]), 0.0, 1.0)


func _go(pick: int, span: float, brain: FightStage2D) -> void:
	_beat += 1
	_rolling = false
	_from_leg = false
	_from_afar = false
	_pick = pick
	if _now[0] != null:
		_from = _now.duplicate()
		_u = 0.0
	_span = span
	_hold = lerpf(0.35, 1.7, brain._hash01(_beat + _salt, 37)) * (1.0 + 0.6 * _tired(brain, _top))
	if _leaning():
		# Na tela ninguém tem pressa: quem está sentado espera a hora de subir.
		_hold += lerpf(2.0, 4.5, brain._hash01(_beat + _salt, 41))
	_hold = minf(_hold, float((Positions.V[_g][_pick] as Dictionary).get("hold", 9.0)))


## A postura `n` serve para a variação em que a luta está.
func _fits(n: int, strikes := false) -> bool:
	var table: Dictionary = HOLD_AT.get(_g, {})
	var own: Array = table.get(_hold_name, table.get("", []))
	if bool((Positions.V[_g][n] as Dictionary).get("wall", false)):
		return true
	# A segunda da lista de uma variação é só para bater: fora do golpe o corpo volta para a primeira.
	return n in own and (strikes or _hold_name == "" or n == own[0])


func _striking() -> int:
	var list: Array = Positions.V[_g]
	if pinned >= 0:
		return pinned % list.size()
	# Quem já está numa postura de bater bate dali, sem trocar de base antes.
	var now: Dictionary = list[_pick % list.size()]
	if bool(now.get("hit", false)) and _fits(_pick % list.size(), true) and (_walled or not now.get("wall", false)):
		return _pick % list.size()
	for wall: bool in ([true, false] if _walled and now.get("wall", false) else [false]):
		var able: Array[int] = []
		for n in list.size():
			var spec: Dictionary = list[n]
			if bool(spec.get("hit", false)) and bool(spec.get("wall", false)) == wall and _fits(n, true):
				able.append(n)
		if not able.is_empty():
			# Montada baixa ou alta, cem quilos ou joelho na barriga: cada sequência abre de um lugar.
			return able[posmod(_beat * 7 + _salt, able.size())]
	return int((HOLD_AT[_g] as Dictionary).get(_hold_name, [0])[0])


## Uma postura diferente da atual. `who` é quem toma a iniciativa: 1 por cima, -1 por baixo. `close`: só as que ficam
## perto do encaixe das finalizações (sem `near`), para quem acabou de escapar de uma.
func _choose(brain: FightStage2D, who: int, close := false) -> int:
	var list: Array = Positions.V[_g]
	if pinned >= 0:
		return pinned % list.size()
	var able: Array[int] = []
	# Na grade o de baixo procura sentar na tela, e quem está por cima às vezes o arrasta de volta.
	var lean := _walled and brain._hash01(_beat + _salt, 53) < (0.45 if who == 1 and _leaning() else 0.78)
	for n in list.size():
		var spec: Dictionary = list[n]
		var by := int(spec.get("by", 0))
		if bool(spec.get("wall", false)) != lean or close and spec.has("near") or not lean and not _fits(n):
			continue
		if n != _pick and (lean or who == 0 or by == 0 or by == who):
			able.append(n)
	if able.is_empty():
		for n in list.size():
			if n != _pick and (_walled or not (list[n] as Dictionary).get("wall", false)) and not (close and (list[n] as Dictionary).has("near")) and _fits(n):
				able.append(n)
	if able.is_empty() and _hold_name != "" and not close:
		return int((HOLD_AT[_g] as Dictionary).get(_hold_name, [0])[0])
	return able[int(brain._hash01(_beat + _salt, 13) * able.size()) % able.size()] if not able.is_empty() else 0


## O par gira e desliza devagar na lona e volta, sem pressa, para onde a transmissão o espera.
func _drift(dt: float, type: String) -> void:
	_u = minf(1.0, _u + dt / _span)
	if _u >= 1.0:
		_hold -= dt
	var rate := 0.9 if type in SHIFTS else (0.45 if _u < 1.0 else 0.10)
	_yaw = _yaw - clampf(_twist(), -rate * dt, rate * dt)
	_at = _at.move_toward(_flat, dt * (3.4 if _walled else (1.6 if _u < 1.0 else 0.5)))


static func _wave(t: float, seed_v: float) -> float:
	return 0.55 * sin(t * 1.9 + seed_v) + 0.30 * sin(t * 3.37 + seed_v * 2.3) + 0.15 * sin(t * 6.1 + seed_v * 4.1)


## Empurrão curto de quem tenta sair ou segurar: sobe depressa e cede.
static func _shove(t: float, period: float, seed_v: float) -> float:
	var c := t / period + seed_v
	var k := floorf(c)
	var u := (c - k) * period
	var luck := fposmod(sin(k * 12.99 + seed_v * 78.2) * 43758.5453, 1.0)
	return smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.22, 0.75, u)) * (0.45 + 0.55 * luck) if luck > 0.25 else 0.0


## Conservar os apoios e os planos reais de flexão ao soltar a pegada.
static func _carried(points: PackedVector3Array) -> Stance:
	var pose := Stance.new()
	pose.hip = points[HIP]
	pose.che = LooseBody.chest_of(points).get_rotation_quaternion()
	pose.pel = LooseBody.pelvis_of(points).get_rotation_quaternion()
	pose.head = Quaternion(Basis(pose.che).y, points[NECK].direction_to(points[HEAD])) * pose.che
	for side in 2:
		var a := points[SH + side]
		var h := points[HP + side]
		pose.hand[side] = points[WR + side]
		pose.foot[side] = points[AN + side]
		pose.toe[side] = points[TO + side] - pose.foot[side]
		pose.elbow[side] = (points[EL + side] - a).slide(a.direction_to(pose.hand[side]))
		pose.knee[side] = (points[KN + side] - h).slide(h.direction_to(pose.foot[side]))
	return pose


## A bacia acelera até o impacto do roteiro, o tronco roda antes e as
## pernas do defensor guardam a velocidade por mais alguns quadros.
func _descend(i: int, target: Stance, p: float, td: String = "") -> Stance:
	var origin := _lift[i]
	var above := i == _top
	var u := _build[i].u
	var t := clampf((p - 0.49) / 0.18, 0.0, 1.0)
	var roll := smoothstep(0.49, 0.684, p)
	var pose := origin.mixed(target, roll)
	var loaded := clampf((p - 0.67)*1.75, 0.0, 0.19)
	var recoil := sin(loaded*PI/0.19)*exp(-loaded*8.0)
	pose.hip.y = lerpf(origin.hip.y,target.hip.y,t*t) + u*recoil*(0.087 if above else 0.16)
	# A projeção descarrega um ombro antes do outro. Uma entrada
	# simples recolhe a perna capturada e deixa a outra varrer a lona.
	var arc := sin(t*PI)
	var thrown := td in ["seoi","harai","uchi_mata","quadril","suplex","levantamento","pegada_cinto"]
	var caught := td in ["ankle_pick","single","single_baixa","trip"]
	var lane := Basis(Vector3.UP,_yaw).z*_mirror()
	var sweep := arc*(0.44 if thrown else (0.24 if caught else 0.13))
	var tilt := Quaternion(lane.cross(Vector3.UP),sweep*(0.63 if above else 0.96))
	pose.hip += lane * u * sweep * (0.23 if above else 0.55)
	pose.che = tilt*pose.che
	pose.pel = Quaternion.IDENTITY.slerp(tilt,0.54)*pose.pel
	pose.head = Quaternion.IDENTITY.slerp(tilt,0.74)*pose.head
	var raised := 0 if origin.foot[0].y > origin.foot[1].y else 1
	for side in 2:
		var axis := Basis(pose.pel).z * (1.0 if side==0 else -1.0)
		var landing := smoothstep(0.515 + 0.018*side,0.71 + 0.016*side,p)
		var stride := roll if above else landing
		pose.foot[side] = origin.foot[side].lerp(target.foot[side],stride)
		pose.foot[side] += (Vector3.UP*(0.14 if above else 0.32)+axis*0.34)*u*sin(PI*stride)
		if not above and caught:
			pose.foot[side] += (lane*0.22 + Vector3.UP*(0.32 if side == raised else -0.25))*u*arc
		elif thrown:
			pose.foot[side] -= lane*sweep*u*0.49
		pose.knee[side] += axis*arc*(0.92 if above else 0.50)
		# O joelho que entrou entre as pernas pousa antes de o tronco
		# tombar. O outro abre, formando o terceiro apoio com a mão.
		var first := origin.foot[side].y < origin.foot[1-side].y if absf(origin.foot[0].y-origin.foot[1].y)>0.04*u else side==0
		var plant := smoothstep(0.501,0.594,p) if first else smoothstep(0.589,0.697,p)
		pose.kneel[side] = target.kneel[side] * (plant if above else smoothstep(0.615,0.704,p))
		# A mão de apoio larga primeiro, o outro antebraço acompanha o peito.
		var release := smoothstep(0.492+0.028*side,0.679+0.034*side,p)
		pose.hand[side] = origin.hand[side].lerp(target.hand[side],release)
		pose.hand[side] += (axis*0.37+Vector3.UP*0.42)*u*sin(PI*release)
		# Soltar uma mão e amortecer o choque junto ao flanco. A outra
		# acompanha o quadril até o defensor fechar a guarda.
		if above and not first:
			var load := smoothstep(0.510,0.630,p)*(1.0-smoothstep(0.682,0.789,p))
			_post(i,pose,side,load)
		elif not above and side != raised:
			# O defensor amortece o giro com a mão livre, cotovelo
			# flexionado. A outra continua enquadrando o ombro.
			var brace := smoothstep(0.56,0.646,p)*(1.0-smoothstep(0.684,0.785,p))
			var trunk := _trunk(i,pose)
			var contact := trunk[SH+side]+(axis*1.08-Basis(pose.che).y*0.85)*u
			contact.y = 0.21*u
			_reach(i,pose,trunk,side,contact,brace,0.92)
	return pose


## Base triangular: para a palma chegar ao solo o peito precisa dobrar
## sobre o quadril. Girar o conjunto antes de resolver a IK evita um braço
## esticado apontando para o vazio quando o atleta começou de postura alta.
func _post(i: int, b: Stance, s: int, load: float) -> void:
	if load <= 0.001:
		return
	var m := _build[i]
	var basis := Basis(b.che)
	var out := basis.z*(1.0 if s==0 else -1.0)
	var height := _trunk(i,b)[SH+s].y
	var reach := (m.arm[0]+m.arm[1])*0.968
	var angle := clampf((height-0.86*reach)/m.trunk,0.0,0.67)*load
	var forward := (basis.x*0.86+out*0.43).slide(Vector3.UP)
	if angle>0.001 and forward.length_squared()>0.01:
		var turn := Quaternion(Vector3.UP.cross(forward).normalized(),angle)
		b.che = turn*b.che
		b.pel = turn*b.pel
		b.head = turn*b.head
		b.hip.y = maxf(0.4*m.u,b.hip.y - angle*0.32*m.u)
	var trunk := _trunk(i,b)
	var socket := trunk[SH+s]
	var rise := socket.y - 0.225*m.u
	var reach_xz := sqrt(maxf(0.0,reach*reach-rise*rise))
	var slip := (out*0.72 + basis.y*0.12).slide(Vector3.UP)*m.u
	var palm := socket + slip.limit_length(reach_xz) - Vector3.UP*rise
	_reach(i,b,trunk,s,palm,load,0.97)


func _solve(brain: FightStage2D, act: Dictionary, type: String, p: float, t: float, dt: float) -> void:
	var list: Array = Positions.V[_g]
	var sheet: Dictionary = list[_pick % list.size()] if _key == "" else _tight(_fin[_stage])
	var ride := _key == "" and _g == "costas" and _pick == 2 and not flowing()
	if ride:
		sheet = Fins.V.mata_leao.lock
	var nudge := _struggle(brain, t, dt)
	if _key != "" and type == "aperta":
		# Aplicar a reação de quem está preso antes da solução das
		# quatro pegadas. O atacante segue o lado da ponte sem largar.
		var force := FightStage2D.sub_response(act.get("b",{}),p)
		if not force.is_zero_approx():
			var arch := force.x*(1.0 if _prey!=_top else 0.46)
			var side := _mirror()
			var owner := 1-_prey
			nudge[_prey][0] += Vector3(-0.12*force.y,0.26*arch,0.27*side*force.y)*_build[_prey].u
			nudge[_prey][1] += Vector3(side*(0.23*arch+0.22*force.y),0.07*side*force.y,0.094*arch)
			nudge[_prey][2] += Vector3(0.0,-0.16*side*force.y,0.13*force.z)
			nudge[owner][0] += Vector3(-0.039*force.y,0.176*arch,0.14*side*force.y)*_build[owner].u
			nudge[owner][1] += Vector3(side*(0.093*arch+0.12*force.y),0.0,-0.11*force.z)
			nudge[owner][2].z -= 0.12*force.z
			nudge[owner][3] *= 1.0-clampf(force.z,0.0,1.0)
	var blow := _blow(brain, act, type, p)
	var cue := brain.motion_cue() if _key == "" and type == "" and (brain.direct_side() >= 0 or brain.in_replay()) else {}
	var support: Vector2 = cue.get("ground_brace", Vector2.ZERO)
	if not support.is_zero_approx():
		# Transferir o peso antes de calcular os pontos de apoio. Assim
		# mãos, joelhos e pés ainda encontram o outro corpo no novo eixo.
		var bot := 1 - _top
		var u := _build[bot].u
		var give := smoothstep(0.2, 1.0, support.y)
		nudge[_top][0] += Vector3(0.045, -0.08, 0.0) * u * support.x + Vector3.UP * u * 0.12 * give
		nudge[_top][1] += Vector3(0.0, 0.0, -0.14 * support.x + 0.11 * give)
		nudge[bot][1] += Vector3(0.12, 0.0, 0.045) * support.y
		nudge[bot][3] *= 1.0 - support.y
		nudge[_top][3] *= 1.0 - support.x
	# A troca de base move primeiro a bacia. Os alvos relativos à
	# bacia, ao peito e à nuca são resolvidos só depois desse impulso.
	var work := Vector4.ZERO
	var action := ""
	if _key == "" and (type == "disputa" or type in SHIFTS):
		var b: Dictionary = act.get("b", {})
		action = String(b.get("attempt","")) if type == "disputa" else type
		work = _contest(nudge, action, p, b)
		if action == "postura" and not b.get("ok", true):
			action = "prender"
	elif _key == "" and type == "" and brain.direct_side() >= 0 and not brain.in_replay() and brain._queue.is_empty():
		var state := brain._direct
		if state.get("pos") == "chao" and int(state.get("top", -1)) == _top and state.get("gpos") == _g:
			# A intenção vem do relógio do motor antes do sorteio. Só
			# carregar o apoio, sem entregar o resultado nem virar o par.
			var prep := String(state.get("preparing", ""))
			match prep:
				"levantar": action = "sobe" if brain.direct_side() == _top else "postura"
				"prender", "postura", "ponte": action = prep
				"raspar", "muda_tartaruga", "muda_borboleta": action = "ponte"
				"repor", "muda_aberta": action = "repoe"
				"passar", "pegar_costas", "montar", "muda_joelho", "muda_alta", "muda_norte_sul": action = "passa"
				"dominar", "muda_base", "muda_ganchos", "muda_brucos": action = "trava"
				"finalizar": action = "prender" if brain.direct_side() == _top else "trava"
				"bater", "soco", "martelo", "cotovelada", "muda_em_pe": action = "postura"
			if action != "":
				var take := 1.0 - smoothstep(0.02, 0.56, float(state.get("winds", 0.0)))
				work = _contest(nudge, action, 0.32 * take, {})
	var aim := _aim(sheet, nudge)
	var hugged := _key == "mata_leao" and not flowing()
	if hugged:
		# As pernas do defensor se mexem antes da colocação dos ganchos.
		_suffer(aim,t)
	if ride or hugged:
		_back_control(aim, ride, t)
	var bodies: Array = [aim[0], aim[1]]
	if _u < 1.0 and _from[0] != null:
		for i in 2:
			bodies[i] = (_from[i] as Stance).toward(aim[i], _u, _build[i].u)
		if _rolling:
			_roll_through(bodies, aim, _u)
		else:
			_go_round(bodies, aim)
			_limbs_round(bodies, aim)
			if _from_leg:
				_break_off(bodies)
			if _from_afar:
				_make_room(bodies)
	if _key == "" and _g != "costas" and not playing():
		if not flowing():
			_rest_head(bodies)
		if action != "":
			_exchange(bodies, action, work)
	_flatten(bodies, type in SHIFTS, dt)
	_now = [bodies[0], bodies[1]]
	if _key != "" and not hugged:
		_suffer(bodies, t)
	if _u >= 1.0:
		_leaving = false
	_untangle(bodies, not flowing() and (_leaving or _key != "" and (_key != "mata_leao" or _u < 1.0)), dt)
	_cower(brain, blow, action, bodies, dt)
	if not blow.is_empty():
		bodies = _strike(blow, bodies)
	elif not cue.is_empty():
		var cover := float(cue.get("ground_cover", 0.0))
		if support.y > 0.0 and _g != "costas":
			var bot := 1 - _top
			var bottom := (bodies[bot] as Stance).mixed(bodies[bot], 1.0)
			var above: Stance = bodies[_top]
			var shoulders := _trunk(bot, bottom)
			var chest := _trunk(_top, above)[NECK]
			for s in 2:
				var target := (chest if s == 0 else above.hip)
				target += target.direction_to(shoulders[SH + s]) * 0.48 * _build[_top].u
				bottom.hand[s] = _around(shoulders[SH + s], bottom.hand[s], target, support.y)
				bottom.elbow[s] = bottom.elbow[s].lerp(-Basis(bottom.che).y + Vector3.UP * 0.25, support.y)
				bottom.open[s] = lerpf(bottom.open[s], 0.83, support.y)
			bodies[bot] = bottom
		if cover > 0.0:
			var i := 1 - _top
			var defender := (bodies[i] as Stance).mixed(bodies[i], 1.0)
			_cover(defender, _trunk(i, defender), _build[i].u, cover)
			bodies[i] = defender
	# Um golpe emenda no outro antes de a mão voltar: o corpo parte de onde estava.
	if brain._act_n != _eased:
		_eased = brain._act_n
		_ease = _last.duplicate()
		_ease_age = 0.0
	_ease_age += dt
	if _ease[0] != null and _ease_age < EASE_S:
		for i in 2:
			bodies[i] = (_ease[i] as Stance).mixed(bodies[i], smoothstep(0.0, 1.0, _ease_age / EASE_S))
	if _key == "" and type in SHIFTS and not playing():
		# A cabeça acompanha primeiro a rotação do peito. No meio da
		# raspagem, quem troca de lado ainda não está inteiramente por cima.
		var upper: Stance = bodies[_top]
		var high := _trunk(_top,upper)
		var low := _trunk(1 - _top,bodies[1 - _top])
		var apart := high[HEAD] - low[HEAD]
		var need := 0.45 * (_build[0].u + _build[1].u) - apart.length()
		if need > 0.0 and not apart.is_zero_approx():
			var trunk := high[NECK] - high[HIP]
			var target := trunk + apart.normalized() * minf(need,0.23 * _build[_top].u)
			var tilt := Quaternion(trunk.normalized(),target.normalized())
			upper.che = tilt * upper.che
			upper.pel = tilt * upper.pel
			upper.head = tilt * upper.head
	if not _lift.is_empty() and type == "queda" and p < 0.79:
		var td := String(act.get("b",{}).get("td",""))
		for i in 2:
			bodies[i] = _descend(i, bodies[i], p, td)
	_last = [bodies[0], bodies[1]]
	for i in 2:
		var pts := _bones(i, bodies[i], blow if int(blow.get("side", -1)) == i else {})
		shown[i] = pts
		var b: Stance = bodies[i]
		gaze[i] = Basis(b.head).x
		spine[i] = [Basis(b.pel).y, Basis(b.che).y]
		open[i] = Vector2(b.open[0], b.open[1])
	if _key == "" and _g == "guarda" and not playing():
		var close := smoothstep(0.54,0.657,p) if type == "queda" else 1.0
		_guard_shell(bodies,close)
	if _key == "" and (type in SHIFTS or not _lift.is_empty()):
		_clear_heads()
	# O freio vem antes da separação: freada depois, a perna cortava caminho por dentro do outro.
	for i in 2:
		_calm[i] = brake(_calm[i], shown[i], dt, _build[i].u, quick(i))
		shown[i] = (_calm[i] as PackedVector3Array).duplicate()
	_solid.pinned = 0.6 if flowing() else Solid.PINNED
	_solid.brisk = move_toward(_solid.brisk, 2.2 if playing() else 1.0, dt * 6.0)
	_solid.yielding = move_toward(_solid.yielding, 2.5 if flowing() else 1.0, dt * 6.0)
	_solid.choke = Vector2i(_top, 0 if _mirror() > 0.0 else 1) if hugged else _choking()
	_solid.grab = 1 - _top if ride or hugged else -1
	_solid.hauled = type == "queda" and not _lift.is_empty()
	_solid.part(shown, PackedFloat32Array([_build[0].u, _build[1].u]), gaze, spine, [(bodies[0] as Stance).kneel, (bodies[1] as Stance).kneel], dt, Vector2i(_quick.x, _quick.y % 2))
	if not _lift.is_empty() and type == "queda":
		_brace_landing(bodies[_top], p)
	_replant(bodies)
	if ride or hugged:
		_hold_hooks(smoothstep(0.74, 1.0, _u))
	_shoulders(dt)
	if not brain.ring:
		_fit_panels(brain.bounds+0.50,24 if brain._circle else brain.cage_sides)


## O que já estava apoiado na lona antes de um corpo abrir espaço para o outro volta a encostar nela.
func _replant(_bodies: Array) -> void:
	pass


## A separação dos quadris pode tirar da lona os dois joelhos de
## quem concluiu a queda. Repor o apoio após o choque, preservando os
## comprimentos da coxa, canela e pé e a abertura lateral do encaixe.
func _brace_landing(pose: Stance, p: float) -> void:
	var load := smoothstep(0.60, 0.695, p) * (1.0 - smoothstep(0.77, 0.955, p))
	if load <= 0.0:
		return
	var pts: PackedVector3Array = shown[_top]
	var m := _build[_top]
	for s in 2:
		var contact := load * pose.kneel[s]
		var knee := pts[KN+s]
		if contact < 0.01 or knee.y <= m.kneecap:
			continue
		var at := lerpf(knee.y, m.kneecap, contact)
		pts[KN+s] = _on_mat(pts[HP+s], knee, m.leg[0], at)
		pts[AN+s] = _on_mat(pts[KN+s], pts[AN+s], m.leg[1], pts[AN+s].y)
		pts[TO+s] = _on_mat(pts[AN+s], pts[TO+s], 0.55 * m.u, pts[TO+s].y)


## Quanto cada cotovelo já girou em volta da linha do ombro ao punho para a junta caber, em radianos.
var _elbows := [[0.0, 0.0], [0.0, 0.0]]
const ELBOW_V := 6.0
## Para onde cada cotovelo apontava no quadro anterior, visto da linha do ombro ao punho, e o mais que ele roda em volta
## dela em um segundo. Sem isso a troca de postura virava o cotovelo para o outro lado do braço de um quadro para o outro.
var _sweep := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
const SWEEP_V := 15.0
## O último pedido e a resposta de `_shoulders`, para os dois corpos.
var _bent := []


## O ombro e o cotovelo só vão até onde a junta deixa. Aqui os dois corpos estão entrelaçados: o cotovelo procura uma
## volta que sirva para a junta sem entrar no outro atleta, e fica onde está quando não há nenhuma. As mãos não saem da
## pegada.
func _shoulders(dt: float) -> void:
	if not Biomech.on:
		return
	# O mesmo instante pedido de novo devolve a mesma pose.
	if dt <= 0.0 and _bent.size() == 4 and Solid._same(_bent[0], shown[0]) and Solid._same(_bent[1], shown[1]):
		shown = [(_bent[2] as PackedVector3Array).duplicate(), (_bent[3] as PackedVector3Array).duplicate()]
		return
	_bent = [(shown[0] as PackedVector3Array).duplicate(), (shown[1] as PackedVector3Array).duplicate()]
	var full: Array = [null, null]
	for i in 2:
		var p: PackedVector3Array = shown[i]
		var u := _build[i].u
		var inv := LooseBody._basis(spine[i][1], p[SH] - p[SH + 1]).transposed()
		for s in 2:
			var side := 1.0 if s == 0 else -1.0
			var line := p[SH + s].direction_to(p[WR + s])
			var way := (p[EL + s] - p[SH + s]).slide(line)
			var high := way.length()
			var goal := 0.0
			# No mata-leão o braço que estrangula e as mãos que o seguram têm encaixe próprio: girar o cotovelo soltaria a
			# pegada. No controle das costas quem está preso só acompanha o antebraço que ele segura (`_follow`).
			var busy_arm := _quick.x == i and _quick.y % FREE == s or _solid.grab >= 0 and (_key != "" or i == _solid.grab)
			var over := Biomech.strain(inv, p[SH + s], p[EL + s], p[WR + s], side)
			if high > 0.08 * u and over > 0.04 and not busy_arm:
				if full[1 - i] == null:
					full[1 - i] = Solid._full(shown[1 - i], _build[1 - i].u, gaze[1 - i], spine[1 - i])
				var foe: PackedVector3Array = full[1 - i]
				var mid := p[EL + s] - way
				var uf := _build[1 - i].u
				# A carne cede um pouco: só o que passa disso pesa contra a volta do cotovelo.
				var held := maxf(0.12 * u, _sunk(p[SH + s], p[EL + s], p[WR + s], foe, u, uf, _solid.girth[1 - i]))
				var best := over * 6.0
				for n in range(-10, 11):
					if n == 0:
						continue
					var angle := float(n) * PI / 11.0
					var el := mid + way.rotated(line, angle)
					var cost := Biomech.strain(inv, p[SH + s], el, p[WR + s], side) * 6.0 + absf(angle) * 0.45 + absf(wrapf(angle - float(_elbows[i][s]), -PI, PI)) * 0.30
					if cost >= best or el.y < minf(p[EL + s].y, 0.17 * u):
						continue
					cost += maxf(0.0, _sunk(p[SH + s], el, p[WR + s], foe, u, uf, _solid.girth[1 - i]) - held) / u * 60.0
					if cost < best:
						best = cost
						goal = angle
			# Uma volta boa no destino pode torcer o ombro durante a troca.
			# Avaliar também o próximo passo do cotovelo, mantendo a pegada
			# e a velocidade de retorno quando é melhor soltar a correção.
			# Junta muito torcida se solta mais depressa.
			var step := ELBOW_V * maxf(2.0 if not _lift.is_empty() else 1.0, 1.0 + smoothstep(0.9, 1.6, over)) * dt
			if goal == 0.0:
				_elbows[i][s] = wrapf(float(_elbows[i][s]), -PI, PI)
			elif absf(goal - float(_elbows[i][s])) > 1.2:
				# De uma volta boa para outra há dois caminhos: vai pelo que não torce o ombro no meio.
				var here := float(_elbows[i][s])
				var round_by := here + signf(goal - here) * TAU
				var costs: Array[float] = [0.0, 0.0]
				for n in 2:
					for part: float in [0.25, 0.5, 0.75]:
						var el := p[EL + s] - way + way.rotated(line, lerpf(here if n == 0 else round_by, goal, part))
						costs[n] = maxf(costs[n], Biomech.strain(inv, p[SH + s], el, p[WR + s], side) + maxf(0.0, 0.17 * u - el.y) / u * 3.0)
				if costs[0] > costs[1] + 0.60 and costs[1] < 0.60:
					_elbows[i][s] = round_by
			var angle_now := move_toward(float(_elbows[i][s]), goal, step)
			if goal != 0.0 and not is_equal_approx(angle_now, goal):
				var trial := p[EL + s] - way + way.rotated(line, angle_now)
				# Presa num lugar ruim, ela pode piorar um instante no caminho do bom.
				if Biomech.strain(inv, p[SH + s], trial, p[WR + s], side) > maxf(over + 0.04, 1.5 * smoothstep(0.5, 0.8, over)):
					angle_now = move_toward(float(_elbows[i][s]), 0.0, step)
			_elbows[i][s] = angle_now
			if absf(float(_elbows[i][s])) > 0.002 and high > 0.02 * u:
				p[EL + s] = p[EL + s] - way + way.rotated(line, _elbows[i][s])
				way = way.rotated(line, _elbows[i][s])
			var last: Vector3 = (_sweep[i][s] as Vector3).slide(line)
			if high > 0.05 * u and last.length_squared() > 0.04 and dt > 0.0:
				last = last.normalized()
				var most := SWEEP_V * dt * (1.6 if busy_arm else 1.0)
				var turn := last.signed_angle_to(way / high, line)
				if absf(turn) > most:
					var slow := last.rotated(line, clampf(turn, -most, most)) * high
					var low := p[EL + s].y - way.y + slow.y
					# Rodando devagar o cotovelo não pode varrer por dentro da lona: ali ele vai pelo lado de cima.
					if low < 0.17 * u and p[EL + s].y >= 0.17 * u:
						slow = last.rotated(line, clampf(-signf(turn) * (TAU - absf(turn)), -most, most)) * high
					p[EL + s] += slow - way
					way = slow
			var least := minf(LooseBody.RADIUS[EL] * u, (_bent[i] as PackedVector3Array)[EL + s].y)
			if p[EL + s].y < least:
				# Rodando, o cotovelo passou por baixo da lona: fica no ponto do arco que encosta nela.
				var got := _bend(p[SH + s], p[WR + s], way, p[SH + s].distance_to(p[EL + s]), p[EL + s].distance_to(p[WR + s]), least)
				p[EL + s] = got[0]
				way = (p[EL + s] - p[SH + s]).slide(line)
				high = way.length()
			_sweep[i][s] = way / high if high > 0.05 * u else last
		shown[i] = p
	if _solid.grab >= 0 and _key == "":
		_follow(_bent[1 - _solid.grab], shown[1 - _solid.grab], _solid.grab)
	for i in 2:
		_bent.append((shown[i] as PackedVector3Array).duplicate())


## As mãos do atleta `i` vão junto com o braço que seguram, que girou de `was` para `now`.
func _follow(was: PackedVector3Array, now: PackedVector3Array, i: int) -> void:
	var p: PackedVector3Array = shown[i]
	var m := _build[i]
	for s in 2:
		var best := 0.62 * m.u
		var move := Vector3.ZERO
		var palm := p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.24 * m.u
		for k in 2:
			var near := Geometry3D.get_closest_point_to_segment(palm, was[EL + k], was[WR + k])
			if near.distance_to(palm) < best:
				best = near.distance_to(palm)
				var by := was[EL + k].distance_to(near) / maxf(was[EL + k].distance_to(was[WR + k]), 0.001)
				move = now[EL + k].lerp(now[WR + k], by) - near
		if move.length_squared() < 0.000001:
			continue
		var tip := p[WR + s] + move
		tip.y = maxf(tip.y, minf(p[WR + s].y, LooseBody.RADIUS[WR] * m.u))
		var got := _bend(p[SH + s], tip, p[EL + s] - p[SH + s].lerp(p[WR + s], 0.5), m.arm[0], m.arm[1], LooseBody.RADIUS[EL] * m.u)
		p[EL + s] = got[0]
		p[WR + s] = got[1]
	shown[i] = p


## Quanto o braço e a mão entram no corpo do outro, no ponto mais fundo.
static func _sunk(sh: Vector3, el: Vector3, wr: Vector3, foe: PackedVector3Array, u: float, uf: float, skin: Array[Vector2]) -> float:
	var deep := -INF
	for bone in 3:
		var a: Vector3 = [sh.lerp(el, 0.45), el, wr][bone]
		var b: Vector3 = [el, el.lerp(wr, 0.8), wr + el.direction_to(wr) * 0.26 * u][bone]
		for n in Solid.PARTS:
			var c := Solid.CAPS[n]
			if a.distance_squared_to(foe[c.x]) > 12.0 * u * u:
				continue
			var near := Geometry3D.get_closest_points_between_segments(a, b, foe[c.x], foe[c.y])
			deep = maxf(deep, lerpf(skin[n].x, skin[n].y, Solid._along(near[1], foe[c.x], foe[c.y])) * uf + 0.18 * u - near[0].distance_to(near[1]))
	return deep


## A panturrilha precisa contornar a lombar inteira. Testar só o
## tornozelo deixava a canela atravessar o calção ao fechar a guarda.
## Recalcular a perna pelo alvo do calcanhar conserva os comprimentos.
func _guard_shell(bodies: Array, close: float) -> void:
	if close <= 0.001:
		return
	var i := 1-_top
	var top: PackedVector3Array = shown[_top]
	var bot: PackedVector3Array = shown[i]
	var build := _build[i]
	var u := _build[_top].u
	var stance: Stance = bodies[i]
	var lateral := Basis(stance.pel).z
	var spine := top[HIP].direction_to(top[NECK])
	var back := -Basis((bodies[_top] as Stance).pel).x.slide(spine).normalized()
	var shell := 0.60*u+0.222*build.u
	for side in 2:
		var out := lateral*(1.0 if side==0 else -1.0)
		var knee := bot[KN+side]
		var ankle := bot[AN+side]
		var toe := bot[TO+side]-ankle
		var forward := (ankle-top[HIP]).dot(back)
		# Na guarda aberta a sola empurra o quadril pela frente.
		var wrap := smoothstep(-0.23*u,0.22*u,forward)
		var bias := out*0.38+back*wrap
		var pole := stance.knee[side].normalized()+out*0.34*wrap*close
		var h := bot[HP+side]
		for step in 3:
			var pair := Geometry3D.get_closest_points_between_segments(knee,ankle,top[HIP],top[NECK])
			var away := pair[0]-pair[1]
			var need := shell-away.length()
			if need<=0.0001:
				break
			var normal := (away.normalized()+bias).normalized()
			ankle += normal*need*1.22*close
			ankle.y = maxf(ankle.y,0.14*build.u)
			var got := _bend(h,ankle,pole,build.leg[0],build.leg[1],0.23*build.u)
			knee = got[0]
			ankle = got[1]
		bot[KN+side] = knee
		bot[AN+side] = ankle
		# Os tornozelos cruzam atrás do cós. As pontas continuam
		# visíveis de fora, sem dobrar o pé de volta para o corpo.
		var under := (ankle-top[HIP]).dot(back)
		var lift := maxf(0.0,0.75*u-under-toe.dot(back))*wrap*close
		toe = (toe+back*lift).normalized() * toe.length()
		bot[TO+side] = ankle+toe


## Testar os mesmos planos dos painéis que a câmera mostra. Um limite
## radial deixava a nuca passar pelo meio da tela e afastava os ombros
## perto do poste. O deslocamento é comum aos dois corpos, nunca corrigir
## o crânio isolado nem arrastar os joelhos para longe das pegadas.
func _fit_panels(apothem: float, segments: int) -> void:
	var shift := Vector3.ZERO
	var broad := 6.4*maxf(_build[0].u,_build[1].u)
	var a: Vector3 = shown[0][HIP]
	var b: Vector3 = shown[1][HIP]
	if maxf(a.length_squared(),b.length_squared()) < (apothem-broad)*(apothem-broad):
		return
	for k in segments:
		var angle := TAU*k/segments
		var n := Vector3(sin(angle),0,cos(angle))
		if maxf(a.dot(n),b.dot(n)) < apothem-broad:
			continue
		var overhang := 0.0
		for i in 2:
			var points: PackedVector3Array = shown[i]
			var u := _build[i].u
			for j in LooseBody.COUNT:
				var skin := LooseBody.RADIUS[j]
				if j==HEAD:
					skin = 0.532
				elif j==WR or j==WR+1:
					skin = 0.315
				overhang = maxf(overhang,(points[j]+shift).dot(n)+skin*u-apothem)
		shift -= n*overhang
	if shift.length_squared() > 0.0000001:
		for i in 2:
			var points: PackedVector3Array = shown[i]
			for j in points.size():
				points[j] += shift


## Na troca de controle, os dois podem passar pela mesma altura
## mesmo com o ombro apoiado fora do rosto. Dividir a correção no
## plano tangente de cada pescoço, preservando comprimento e apoios.
func _clear_heads() -> void:
	var first: PackedVector3Array = shown[0]
	var second: PackedVector3Array = shown[1]
	var delta := first[HEAD] - second[HEAD]
	var gap := LooseBody.RADIUS[HEAD] * (_build[0].u + _build[1].u) - delta.length()
	if gap <= 0.0 or delta.is_zero_approx():
		return
	var normal := delta.normalized()
	var a := first[HEAD] - first[NECK]
	var b := second[HEAD] - second[NECK]
	if a.is_zero_approx() or b.is_zero_approx():
		return
	var slide_a := normal.slide(a.normalized())
	var slide_b := -normal.slide(b.normalized())
	var amount := gap / maxf(0.25, slide_a.length_squared() + slide_b.length_squared())
	for i in 2:
		var joints: PackedVector3Array = shown[i]
		var neck := a if i == 0 else b
		var move := (slide_a if i == 0 else slide_b) * amount
		var new_dir := (neck + move.limit_length(0.31 * neck.length())).normalized()
		var next := joints[NECK] + new_dir * neck.length()
		if next.y >= LooseBody.RADIUS[HEAD] * _build[i].u:
			joints[HEAD] = next
			gaze[i] = Quaternion(neck.normalized(), new_dir) * gaze[i]


## Controle lateral das costas. A mão do defensor segue o antebraço
## efetivamente posado, inclusive com braços de comprimentos diferentes.
func _back_control(pair: Array, ride: bool, t: float) -> void:
	var lower := 1 - _top
	var top: Stance = pair[_top]
	var bot: Stance = pair[lower]
	var u := 0.5*(_build[lower].u+_build[_top].u)
	var arm := 0 if _mirror() > 0.0 else 1
	var front := Basis(bot.che).x
	var up := Basis(bot.che).y
	var across := Basis(bot.che).z*_mirror()
	var pb := _trunk(lower,bot)
	var pt := _trunk(_top,top)
	var gap := pb[HIP].lerp(pb[NECK],0.70)-pt[HIP].lerp(pt[NECK],0.70)
	var depth := (0.93 if ride else 0.879)-0.034*_taut
	top.hip += front*clampf(gap.dot(front)-depth*u,-0.26*u,0.26*u)
	# No controle prévio, o braço cruza o peito. Quando a tentativa
	# começa, o cotovelo desliza para cima sem trocar o lado de apoio.
	if ride:
		top.hand[arm] -= up*0.38*u
		top.hand[1-arm] = pb[NECK]+(front*0.39-up*0.71-across*0.18)*u
	pt = _trunk(_top,top)
	# O antebraço deve tocar a superfície, não o centro da nuca.
	# Compensar a envergadura sem esticar o braço nem torcer o ombro.
	var contact := pb[NECK]-up*(0.38 if ride else 0.0)*u
	for n in 3:
		pt = _arm(_top,arm,top,pt)
		var near := Geometry3D.get_closest_point_to_segment(contact,pt[EL+arm],pt[WR+arm])
		var margin := (0.54 if ride else 0.411)*u - front.dot(near-contact)
		if absf(margin)<0.024*u or n==2:
			break
		# Com pouca envergadura, avançar só a mão estica o cotovelo e
		# corta por dentro da nuca. Encurtar a pegada libera a dobra.
		var reach := _build[_top].arm[0] + _build[_top].arm[1]
		var taut := smoothstep(.85, .995, pt[SH+arm].distance_to(top.hand[arm])/reach)
		top.hand[arm] += front*clampf(1.46*margin,-0.29*u,0.29*u)
		top.hand[arm] += across*taut*clampf(1.64*margin,0.,.29*u)
	for side in 2:
		var high := side == arm
		if _tap_on < 1.0 or high:
			var slide := (0.216 if high else 0.675)+0.047*sin(t*4.1+side*2.6)
			var grip := pt[EL+arm].lerp(pt[WR+arm],slide)
			var resting := bot.hand[side]
			var palm := grip+front*0.259*u
			bot.hand[side] = palm-up*0.24*u
			pb = _arm(lower,side,bot,pb)
			# Encostar o centro da luva, descontando a distância ao punho.
			var along := pb[EL+side].direction_to(pb[WR+side])
			bot.hand[side] = (palm-along*0.24*u).lerp(resting,_limp if high else maxf(_limp, _tap_on))
		pb = _leg(lower,side,bot,pb)
	_hooks(top,bot,pt,pb,arm,across,u)


## Os pontos do tronco e das pernas, sem os braços.
func _legs(i: int, b: Stance) -> PackedVector3Array:
	return _leg(i, 1, b, _leg(i, 0, b, _trunk(i, b)))


## Separa as pernas de um das pernas do outro. As fichas dizem onde cada pé vai para a medida média; com
## outra envergadura, na ponte de quem está preso ou no meio da troca de posição, coxa e canela
## ocupavam o mesmo lugar. Cada par divide o que falta e os ossos guardam o comprimento. Eixos que
## quase se tocam não são empurrados: ali o lado certo ainda não está decidido e a perna saltaria.
func _untangle(bodies: Array, on: bool, dt: float) -> void:
	if not on and _apart.is_empty():
		return
	var raw: Array[PackedVector3Array] = [_legs(0, bodies[0]), _legs(1, bodies[1])]
	var a := raw[0].duplicate()
	var b := raw[1].duplicate()
	var u := (_build[0].u + _build[1].u) * 0.5
	for turn in UNTANGLE if on else 0:
		var clear := true
		for m in 4:
			for n in 4:
				# 0 e 1 são as coxas, 2 e 3 as canelas.
				var ma := HP + m if m < 2 else KN + m - 2
				var nb := HP + n if n < 2 else KN + n - 2
				var need := ((THIGH_R if m < 2 else SHIN_R) + (THIGH_R if n < 2 else SHIN_R)) * u
				var near := Geometry3D.get_closest_points_between_segments(a[ma], a[ma + 2], b[nb], b[nb + 2])
				var away := near[0] - near[1]
				var gap := away.length()
				if gap >= need or gap < 0.0001:
					continue
				clear = false
				var push := away / gap * (need - gap) * smoothstep(0.0, 0.12 * u, gap)
				var fa := 1.0 - (bodies[0] as Stance).kneel[m % 2]
				var fb := 1.0 - (bodies[1] as Stance).kneel[n % 2]
				var all := maxf(fa + fb, 0.001)
				a = _nudge_leg(0, m, a, near[0], push * fa / all)
				b = _nudge_leg(1, n, b, near[1], -push * fb / all)
		if clear:
			break
	# O desvio entra e sai aos poucos: no meio da troca o lado de passar muda de um quadro para o outro.
	if _apart.is_empty():
		_apart.resize(8)
	var most := 0.0
	var ease := 1.0 - exp(-dt * 9.0)
	for i in 2:
		var to := a if i == 0 else b
		for k in 4:
			_apart[i * 4 + k] = _apart[i * 4 + k].lerp(to[KN + k] - raw[i][KN + k], ease)
			most = maxf(most, _apart[i * 4 + k].length())
	if not on and most < 0.004 * u:
		_apart.clear()
		return
	for i in 2:
		_shifted(i, bodies[i], raw[i])


## A perna com o desvio de agora, já escrita na postura.
func _shifted(i: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	if _apart.is_empty():
		return p
	for s in 2:
		var knee := _apart[i * 4 + s]
		var ankle := _apart[i * 4 + 2 + s]
		if knee.length_squared() + ankle.length_squared() < 0.000001:
			continue
		p[KN + s] += knee
		p[AN + s] += ankle
		p = _sized(i, s, p)
		b.foot[s] = p[AN + s]
		var bend := (p[KN + s] - p[HP + s]).slide(p[HP + s].direction_to(p[AN + s]))
		if bend.length_squared() > 0.0025 * _build[i].u * _build[i].u:
			b.knee[s] = bend
		p = _leg(i, s, b, p)
	return p


## Empurra um pedaço da perna no ponto tocado, com a bacia no lugar.
func _nudge_leg(i: int, part: int, p: PackedVector3Array, at: Vector3, by: Vector3) -> PackedVector3Array:
	var s := part % 2
	var m := _build[i]
	if part < 2:
		var t := maxf(p[HP + s].distance_to(at) / m.leg[0], 0.35)
		p[KN + s] += by / t
		p[AN + s] += by / t * 0.5
	else:
		var t := clampf(p[KN + s].distance_to(at) / m.leg[1], 0.0, 1.0)
		var w := 1.0 / ((1.0 - t) * (1.0 - t) + t * t)
		p[KN + s] += by * (1.0 - t) * w
		p[AN + s] += by * t * w
	return _sized(i, s, p)


## Coxa e canela de volta ao comprimento delas, fora da lona.
func _sized(i: int, s: int, p: PackedVector3Array) -> PackedVector3Array:
	var m := _build[i]
	p[KN + s].y = maxf(p[KN + s].y, LooseBody.RADIUS[KN] * m.u)
	p[KN + s] = p[HP + s] + p[HP + s].direction_to(p[KN + s]) * m.leg[0]
	p[AN + s].y = maxf(p[AN + s].y, LooseBody.RADIUS[AN] * m.u)
	p[AN + s] = p[KN + s] + p[KN + s].direction_to(p[AN + s]) * m.leg[1]
	return p


## Os ganchos de quem está nas costas. A perna de cima passa por cima do quadril do rival e a canela
## deita na coxa dele, com o calcanhar atrás do joelho. A de baixo entra por trás, no vão entre as duas
## coxas, e o pé prende a canela de baixo. Nas duas o joelho vai na frente e a canela volta: o pé na
## frente do joelho dobrava a perna ao contrário e a canela atravessava a coxa.
func _hooks(top: Stance, bot: Stance, pt: PackedVector3Array, pb: PackedVector3Array, high: int, across: Vector3, u: float) -> void:
	var low := 1-high
	var spine := Basis(bot.pel).y
	var face := Basis(bot.pel).x
	var thigh := pb[HP+high].direction_to(pb[KN+high])
	var behind := across.cross(thigh).normalized()
	if behind.dot(spine) > 0.0:
		behind = -behind
	top.foot[high] = pb[HP+high]+(thigh*HOOK_A.x+behind*HOOK_A.y+across*HOOK_A.z)*u
	top.knee[high] = spine*HOOK_K.x+across*HOOK_K.y+face*HOOK_K.z
	top.toe[high] = -across*0.5+face*0.6-spine*0.35
	var shin := pb[KN+low].lerp(pb[AN+low],HOOK_B.x)
	top.foot[low] = shin+(across*HOOK_B.y-face*HOOK_B.z)*u
	top.knee[low] = spine*HOOK_L.x+across*HOOK_L.y+face*HOOK_L.z
	top.toe[low] = face*0.8-spine*0.4-across*0.3


## A separação dos corpos pode abrir a pegada que foi pedida em _hooks.
## O gancho de baixo acompanha a canela do rival. O de cima cede quando
## comprime demais a coxa. Corrigir pelas duas articulações da perna,
## respeitando o comprimento dos ossos e a altura da lona.
func _hold_hooks(weight: float) -> void:
	if weight <= 0.0:
		return
	var top: PackedVector3Array = shown[_top]
	var bot: PackedVector3Array = shown[1 - _top]
	var scale := _build[_top].u
	var u := 0.5 * (_build[0].u + _build[1].u)
	var high := 0 if _mirror() > 0.0 else 1
	for s in 2:
		var target := (HP if s == high else KN) + s
		for n in 3:
			var knee := top[KN + s]
			var ankle := top[AN + s]
			var near := Geometry3D.get_closest_points_between_segments(knee, ankle, bot[target], bot[target + 2])
			var gap := near[0].distance_to(near[1])
			var load := minf(0.0, gap - 0.48 * u) + maxf(0.0, gap - 0.70 * u) if s == high else maxf(0.0, gap - 0.50 * u)
			if absf(load) < 0.001 * u or gap > 1.05 * u:
				break
			var push := near[0].direction_to(near[1]) * load * weight
			var thigh := knee - top[HP + s]
			var shin := ankle - knee
			var t := Solid._along(near[0], knee, ankle)
			var step := push.slide(thigh.normalized())
			var turn := push.slide(shin.normalized()) * t
			var gain := minf(1.0, 0.90 * push.length_squared() / maxf(0.000001, push.dot(step + t * turn)))
			var bent := (thigh + step * gain).normalized() * thigh.length()
			var tail := (shin + turn * gain).normalized() * shin.length()
			var toe := top[TO + s]
			top[KN + s] = Solid._above(top[HP + s], top[HP + s] + bent, minf(knee.y, LooseBody.RADIUS[KN] * scale))
			top[AN + s] = Solid._above(top[KN + s], top[KN + s] + tail, minf(ankle.y, LooseBody.RADIUS[AN] * scale))
			top[TO + s] = Solid._above(top[AN + s], top[AN + s] + (toe - ankle), minf(toe.y, LooseBody.RADIUS[TO] * scale))
	shown[_top] = top


## Um mesmo impulso liga os corpos. O quadril começa, o ombro
## responde com atraso e a mão posta antes da volta do peso.
func _contest(nudge: Array, action: String, p: float, beat: Dictionary) -> Vector4:
	var preload_k := smoothstep(0.0,0.15,p) * (1.0-smoothstep(0.19,0.39,p))
	var push := smoothstep(0.11,0.43,p) * (1.0-smoothstep(0.51,0.91,p))
	var post := smoothstep(0.24,0.53,p) * (1.0-smoothstep(0.64,0.97,p))
	var settle := smoothstep(0.49,0.75,p) * (1.0-smoothstep(0.78,1.0,p))
	var lower := 1 - _top
	var side := _mirror()
	var bottom: Array = nudge[lower]
	var upper: Array = nudge[_top]
	var u := 0.5 * (_build[0].u + _build[1].u)
	var lock := 1.0 if beat.get("partial",true) else 0.51
	var pressure := 0.0
	var bridge := 0.0
	var shift := 0.0
	match action:
		"postura":
			var rise := 1.0 if beat.get("ok",true) else 0.44
			pressure = 0.24 * preload_k - 0.92 * rise * push + (1.0-rise)*settle
			shift = -0.43 * push * rise
			bottom[2] += Vector3(0.14*side, 0.0, 0.18) * post
		"prender":
			pressure = lock * post - (1.0-lock)*settle
			bridge = push*0.48
			shift = push*0.53
		"ponte","raspa":
			bridge = push * lock
			shift = post
		"sobe","repoe":
			bridge = 0.48 * push
			shift = -push
			bottom[1] += Vector3(0.0,0.0,0.28)*push
			pressure = 0.65*post
		"trava","passa":
			shift = -0.91*push
			pressure = 0.74*push + 0.3*settle
			bridge = 0.52*post
	if _g == "costas":
		shift *= 0.44
		pressure *= 0.28
		bridge *= 0.42
	bottom[0] += Vector3(-0.18*absf(shift), 0.255*bridge, side*0.273*shift) * u
	bottom[1] += Vector3(0.29*side*shift, 0.0, 0.10*bridge)
	bottom[2] += Vector3(-0.23*side*shift, 0.0, 0.16*preload_k)
	upper[0] += Vector3(0.184*pressure, 0.19*bridge-0.096*pressure, side*0.148*shift) * u
	upper[1] += Vector3(-0.236*shift*side, -side*0.094*post, -0.204*pressure)
	upper[2] += Vector3(0.206*side*shift, 0.0, -0.19*pressure)
	for row: Array in nudge:
		row[3] *= 1.0 - maxf(push,post)
	return Vector4(preload_k,push,post,settle)


## A testa de cima repousa na clavícula ao ter a postura quebrada.
## Deslocar o eixo inteiro do tronco mantém o comprimento do pescoço.
func _rest_head(bodies: Array) -> void:
	var low := 1 - _top
	var upper: Stance = bodies[_top]
	var above := _trunk(_top,upper)
	var under := _trunk(low,bodies[low])
	var u := 0.5 * (_build[low].u+_build[_top].u)
	var face := above[HEAD]
	var chest := Geometry3D.get_closest_point_to_segment(face,under[NECK],under[HIP])
	var distance := minf(face.distance_to(chest),face.distance_to(under[HEAD]))
	var overlap := 0.944*u - distance
	if overlap <= 0.0:
		return
	var trunk := above[NECK]-above[HIP]
	var along := Basis(upper.che).z*_mirror()
	var lift := (Vector3.UP + along*0.33)*minf(overlap,0.59*u)
	var tilt := Quaternion(trunk.normalized(),(trunk+lift).normalized())
	upper.che = tilt*upper.che
	upper.pel = tilt*upper.pel
	upper.head = tilt*upper.head


## Abrir o cotovelo na direção do apoio. O alvo do pulso permanece
## no corpo do outro ou na lona mesmo quando o peito muda de eixo.
func _reach(i: int, stance: Stance, trunk: PackedVector3Array, side: int, goal: Vector3, weight_k: float, palm: float) -> void:
	var outward := Basis(stance.che).z * (1.0 if side == 0 else -1.0)
	var shoulder := trunk[SH+side]
	var u := _build[i].u
	var reach := (_build[i].arm[0]+_build[i].arm[1])*0.985
	var wrist := shoulder+(goal-shoulder).limit_length(reach)
	wrist.y = maxf(wrist.y, 0.224*u)
	stance.hand[side] = _around(shoulder, stance.hand[side], wrist, weight_k)
	var bend := (outward*0.71 - Basis(stance.che).y*0.66 + Vector3.UP*0.29).normalized()
	stance.elbow[side] = stance.elbow[side].normalized().lerp(bend,weight_k)
	stance.open[side] = lerpf(stance.open[side],palm,weight_k)


## Trocar de lado na lona é dar a volta no outro. A mistura das duas posturas é uma reta, e nela um tronco
## passava por dentro do outro: aqui o tronco de um contorna o do outro, por cima quando os lados são opostos.
func _go_round(bodies: Array, aim: Array) -> void:
	var gap := func(pair: Array) -> Vector3:
		var a := _trunk(0, pair[0])
		var b := _trunk(1, pair[1])
		return (a[HIP] + a[NECK] - b[HIP] - b[NECK]) * 0.5
	var start: Vector3 = gap.call(_from)
	var end: Vector3 = gap.call(aim)
	if start.length_squared() < 0.0001 or end.length_squared() < 0.0001:
		return
	var angle := start.angle_to(end)
	var need := smoothstep(0.7, 1.5, angle)
	if need <= 0.0:
		return
	var w := smoothstep(0.0, 1.0, _u)
	var one := start.normalized()
	var two := end.normalized()
	var over := (one + two).lerp(Vector3.UP * 1.4, smoothstep(1.4, 2.6, angle))
	if over.length_squared() < 0.01:
		over = Vector3.UP
	over = over.normalized()
	var way := one.slerp(over, w).slerp(over.slerp(two, w), w)
	var arc := pow(sin(PI * w), 0.6)
	var u := 0.5 * (_build[0].u + _build[1].u)
	var reach := lerpf(start.length(), end.length(), w)
	var off: Vector3 = (way * lerpf(reach, maxf(reach, CLEAR * u), arc) - gap.call(bodies)) * need * minf(1.0, arc * 2.0)
	for i in 2:
		var own := off if i == 0 else -off
		# Quem passa por cima sobe; o de baixo só abre espaço para o lado.
		var by := Vector3(own.x * 0.5, maxf(0.0, own.y), own.z * 0.5)
		var b: Stance = (bodies[i] as Stance).mixed(bodies[i], 1.0)
		b.hip += by
		for s in 2:
			b.foot[s] += by * Vector3(0.6, 0.25, 0.6)
			b.hand[s] += by * Vector3(0.6, 0.35, 0.6)
		bodies[i] = b


## Largando uma chave de perna, quem está por cima recua antes de voltar para a posição e quem está por baixo tira os pés do
## caminho. Sem esse espaço as pernas, que na chave estão do lado de fora uma da outra, trocavam de lado por dentro da coxa.
const BACK_OFF := 1.7
const FEET_UP := 0.7


func _break_off(bodies: Array) -> void:
	var arc := sin(PI * smoothstep(0.0, 1.0, _u))
	var low := 1 - _top
	var top: Stance = (bodies[_top] as Stance).mixed(bodies[_top], 1.0)
	var bot: Stance = (bodies[low] as Stance).mixed(bodies[low], 1.0)
	var away := (top.hip - bot.hip).slide(Vector3.UP)
	if arc <= 0.001 or away.length() < 0.05:
		return
	var by := away.normalized() * BACK_OFF * _build[_top].u * arc
	top.hip += by
	for s in 2:
		top.foot[s] += by
		top.hand[s] += by * 0.7
		bot.foot[s] += Vector3.UP * FEET_UP * _build[low].u * arc
	bodies[_top] = top
	bodies[low] = bot


## Chegando a uma ficha a partir de uma pose que não é ficha nenhuma, os dois abrem um palmo no meio do caminho para braços e
## pernas acharem o lugar deles.
const ROOM := 0.5
var _from_afar := false


func _make_room(bodies: Array) -> void:
	var arc := sin(PI * smoothstep(0.0, 1.0, _u))
	var top: Stance = (bodies[_top] as Stance).mixed(bodies[_top], 1.0)
	var bot: Stance = bodies[1 - _top]
	var a := _trunk(_top, top)
	var b := _trunk(1 - _top, bot)
	var away := (a[HIP] + a[NECK] - b[HIP] - b[NECK]) * 0.5 + Vector3.UP * 0.35 * _build[_top].u
	if arc <= 0.001 or away.length() < 0.05:
		return
	var by := away.normalized() * ROOM * _build[_top].u * arc
	by.y = maxf(by.y, 0.0)
	top.hip += by
	for s in 2:
		top.hand[s] += by * 0.6
		top.foot[s] += by * Vector3(0.4, 0.2, 0.4)
	bodies[_top] = top


## Trocando de postura, a mão ou o pé que passa de um lado para o outro do tronco do rival dá a volta por fora dele. Em linha
## reta ela atravessava o peito: na saída do mata-leão, o braço ia do pescoço para baixo da axila por dentro das costelas.
func _limbs_round(bodies: Array, aim: Array) -> void:
	for i in 2:
		var foe := 1 - i
		var u := _build[foe].u
		var was := _barrel(foe, _from[foe])
		var next := _barrel(foe, aim[foe])
		var now := _barrel(foe, bodies[foe])
		var b: Stance = bodies[i]
		var own: Stance = b.mixed(b, 1.0)
		for s in (2 if _from_leg or _key in LEG_LOCKS else 4):
			var leg := s > 1
			var side := s % 2
			var late := 0.18 * float(1 - side) if leg else 0.16 * float(side)
			var h := smoothstep(0.02 + late, 0.74 + late, _u) if leg else smoothstep(0.04 + late, 0.76 + late, _u)
			var one := was.affine_inverse() * ((_from[i] as Stance).foot[side] if leg else (_from[i] as Stance).hand[side])
			var two := next.affine_inverse() * ((aim[i] as Stance).foot[side] if leg else (aim[i] as Stance).hand[side])
			var at := now.affine_inverse() * (b.foot[side] if leg else b.hand[side])
			var r0 := Vector2(one.x, one.z)
			var r1 := Vector2(two.x, two.z)
			var here := Vector2(at.x, at.z)
			var turn := r0.angle_to(r1)
			var far := lerpf(r0.length(), r1.length(), h)
			# Só conta quem está junto do tronco e muda de lado.
			var need := smoothstep(0.6, 1.2, absf(turn)) * (1.0 - smoothstep(1.8 * u, 2.6 * u, far)) * sin(PI * h)
			var along := clampf(at.y, -0.2 * u, _build[foe].trunk + 0.3 * u)
			if need <= 0.0 or absf(along - at.y) > 0.6 * u:
				continue
			far = maxf(far, ROUND * u)
			var arc := r0.normalized().rotated(turn * h) * far
			var miss := smoothstep(0.0, 0.35 * u, far - here.length())
			at.x = lerpf(at.x, arc.x, need * miss)
			at.z = lerpf(at.z, arc.y, need * miss)
			if leg:
				own.foot[side] = now * at
			else:
				own.hand[side] = now * at
		bodies[i] = own


## Entrando numa chave de perna ou saindo dela, as pernas de um estão presas nas pernas do outro, e não em volta do tronco dele: a volta por
## fora do tronco passava uma canela por dentro da coxa.
var _from_leg := false
const LEG_LOCKS: Array[String] = ["heel_t", "heel_b", "knee_t", "knee_b", "foot_t", "foot_b"]


## A que distância do eixo do tronco do rival a mão e o pé dão a volta, em U.
const ROUND := 0.92


## O tronco como um cilindro: origem na bacia, Y até o pescoço e X para a frente do peito.
func _barrel(i: int, b: Stance) -> Transform3D:
	var trunk := _trunk(i, b)
	return Transform3D(_frame(Basis(b.che).x, trunk[NECK] - trunk[HIP]), trunk[HIP])


## Raspagem. Os dois rolam juntos, presos um no outro, em volta da linha da cabeça ao quadril: o de baixo sai das costas
## para o lado, passa por cima e o outro cai de lado e depois de costas. A postura de saída roda para a frente e a de
## chegada roda para trás, e o corpo passa de uma para a outra no meio do giro, quando as duas estão de lado. Quem decide a
## altura é a lona: o ponto mais baixo dos dois troncos encosta nela o giro todo, então ninguém voa.
func _roll_through(bodies: Array, aim: Array, phase: float) -> void:
	var under := 1 - _top
	var start: Array = [_from[0], _from[1]]
	var line := Basis((_from[_top] as Stance).pel).y.slide(Vector3.UP)
	if line.length_squared() < 0.04:
		line = Basis(Vector3.UP, _yaw).x
	line = line.normalized()
	# O lado do giro é o da guarda, que não muda com a câmera.
	var lateral := Basis(Vector3.UP, _yaw).z * _mirror()
	var gap: Vector3 = _from[_top].hip - _from[under].hip
	if gap.dot(lateral) < -0.04 * _build[_top].u:
		lateral = -lateral
	var way := signf(line.dot(Vector3.UP.cross(lateral)))
	var angle := PI * (0.1 * smoothstep(0.0, 0.3, phase) + 0.9 * smoothstep(0.1, 0.82, phase))
	var w := smoothstep(0.24, 0.92, phase)
	var arc := smoothstep(0.0, 0.16, phase) * (1.0 - smoothstep(0.78, 1.0, phase))
	# Quem estava ereto primeiro perde a postura: o peito desce em cima do outro, e só então os dois viram. Girar com o
	# tronco em pé punha a cabeça para baixo e o quadril no ar.
	var fold: Stance = start[under]
	var spine := Basis(fold.che).y
	var flat := (spine.slide(Vector3.UP).normalized() + line).normalized()
	flat = (flat + Vector3.UP * 0.22).normalized()
	if spine.y > flat.y:
		var tip := Quaternion.IDENTITY.slerp(Quaternion(spine, flat), smoothstep(0.0, 0.34, phase))
		var pivot := fold.hip
		fold = fold.mixed(fold, 1.0)
		fold.pel = Quaternion.IDENTITY.slerp(tip, 0.7) * fold.pel
		fold.che = tip * fold.che
		fold.head = tip * fold.head
		for s in 2:
			fold.hand[s] = tip * (fold.hand[s] - pivot) + pivot
		start[under] = fold
	var one := _middle([_from[0], _from[1]]).lerp(_middle(start), smoothstep(0.0, 0.34, phase))
	var two := _middle(aim)
	var at := one.lerp(two, smoothstep(0.08, 0.86, phase))
	var ahead := Quaternion(line, angle * way)
	var back := Quaternion(line, (angle - PI) * way)
	for i in 2:
		var a := _turned(start[i], ahead, one, at)
		bodies[i] = a.mixed(_turned(aim[i], back, two, at), w)
	# As duas bacias trocam de lado passando uma por fora da outra, nunca por dentro.
	var apart: Vector3 = bodies[1].hip - bodies[0].hip
	var room := 1.04 * maxf(_build[0].u, _build[1].u)
	if apart.length() < room and apart.length_squared() > 0.0001:
		var push := apart.normalized() * (room - apart.length()) * 0.5 * arc
		for i in 2:
			var b: Stance = bodies[i]
			var side := push if i == 1 else -push
			b.hip += side
			for s in 2:
				b.hand[s] += side
				b.foot[s] += side
	# O tronco pousa na lona: sobe quando entraria nela, desce quando sobraria ar embaixo.
	var low := INF
	for i in 2:
		var b: Stance = bodies[i]
		var u := _build[i].u
		var pts := _trunk(i, b)
		var wide := Basis(b.pel).z * 0.3 * u
		for n: Array in [[pts[HIP] + wide, 0.32], [pts[HIP] - wide, 0.32], [pts[SH], 0.26], [pts[SH + 1], 0.26], [pts[HEAD], 0.36]]:
			low = minf(low, (n[0] as Vector3).y - float(n[1]) * u)
	var drop := -low if low < 0.0 else -low * arc
	for i in 2:
		var b: Stance = bodies[i]
		var u := _build[i].u
		b.hip.y += drop
		b.kneel[0] *= 1.0 - arc
		b.kneel[1] *= 1.0 - arc
		for s in 2:
			b.hand[s].y = maxf(b.hand[s].y + drop, 0.12 * u)
			b.foot[s].y = maxf(b.foot[s].y + drop, 0.2 * u)
	# No fim quem subiu abre a mão e o joelho para não passar direto.
	_post(_top, bodies[_top], 0 if lateral.dot(Basis(bodies[_top].che).z) > 0.0 else 1, smoothstep(0.55, 0.72, phase) * (1.0 - smoothstep(0.8, 1.0, phase)))


## O meio dos dois troncos.
func _middle(pair: Array) -> Vector3:
	var a := _trunk(0, pair[0])
	var b := _trunk(1, pair[1])
	return (a[HIP] + a[NECK] + b[HIP] + b[NECK]) * 0.25


## O corpo inteiro girado em volta de `from` e levado para `to`.
func _turned(b: Stance, by: Quaternion, from: Vector3, to: Vector3) -> Stance:
	var out := b.mixed(b, 1.0)
	out.hip = by * (b.hip - from) + to
	out.pel = by * b.pel
	out.che = by * b.che
	out.head = by * b.head
	for s in 2:
		out.hand[s] = by * (b.hand[s] - from) + to
		out.foot[s] = by * (b.foot[s] - from) + to
		out.elbow[s] = by * b.elbow[s]
		out.knee[s] = by * b.knee[s]
		out.toe[s] = by * b.toe[s]
	return out


func _exchange(bodies: Array, action: String, work: Vector4) -> void:
	var low := 1 - _top
	var top: Stance = bodies[_top]
	var bot: Stance = bodies[low]
	var s := 0 if _mirror() > 0.0 else 1
	if action in ["ponte","raspa","prender"] and not (_rolling and _u < 1.0):
		_post(_top,top,s,work.z)
	var pt := _trunk(_top,top)
	var pb := _trunk(low,bot)
	var u := _build[_top].u
	var side := Basis(top.che).z * _mirror()
	var post := pt[SH+s] + side*0.64*u
	post.y = u*0.235
	var support := post
	match action:
		"postura":
			var hip := pb[HIP] + (Vector3.UP*0.47 + side*0.31)*u
			_reach(_top,top,pt,s,hip,work.y,0.83)
			_reach(low,bot,pb,1-s,top.hand[s]+Vector3.UP*0.24*u,work.z,0.32)
			var temple := pt[HEAD] - side*0.61*u + Basis(top.che).x*0.28*u
			_reach(_top,top,pt,1-s,temple,work.z,0.19)
		"prender":
			var nape := pt[HEAD] - Basis(top.head).x*0.45*u + side*0.14*u
			_reach(low,bot,pb,1-s,nape,work.y,0.29)
			_reach(low,bot,pb,s,pt[SH+1-s],work.z*0.87,0.42)
		"ponte","raspa":
			# Um antebraço trava a clavícula e a outra mão segura o
			# pulso. Não largar os dois braços para fazer a ponte.
			var brace := pt[NECK].lerp(top.hip,0.22) - side*0.36*u
			brace += brace.direction_to(pb[SH+1-s])*0.46*u
			_reach(low,bot,pb,1-s,brace,work.y*0.91,0.74)
			_reach(low,bot,pb,s,top.hand[1-s],work.y*0.74,0.27)
		"sobe","repoe":
			support = pb[SH+s] + Basis(bot.che).z*_mirror()*0.64*u
			support.y = 0.23*u
			_reach(low,bot,pb,s,support,work.y,0.94)
			_reach(_top,top,pt,s,pb[NECK]+Vector3.UP*0.41*u,work.z*0.84,0.72)
		"passa","trava":
			_reach(low,bot,pb,1-s,pt[HIP]+side*0.46*u,work.z,0.82)
			_reach(_top,top,pt,s,post,work.y*0.78,0.93)
	# A base abre para o lado do braço que segura o peso. A outra
	# perna conserva a posição tomada na ficha, inclusive na meia.
	var balance := work.z if action in ["prender","ponte","raspa"] else work.y*0.55
	if top.foot[s].y < u*0.51:
		top.knee[s] += side*balance*0.43
		top.foot[s] += (side*0.24*balance + Vector3.UP*0.115*work.x)*u
		top.toe[s] += Vector3.DOWN*0.37*balance
	bot.knee[1-s] += (Vector3.UP*0.22-side*0.24)*work.y


## Quem está estrangulando e com qual braço, quando a pose não vem das fichas.
func _choking() -> Vector2i:
	return Vector2i(-1, -1)


## Quem está preso esperneia enquanto tem força, e quem apagou larga tudo.
func _suffer(bodies: Array, t: float) -> void:
	var i := _prey
	var b := (bodies[i] as Stance).mixed(bodies[i], 1.0)
	var u := _build[i].u
	var legs: Array = _fin[_stage]["T" if i == _top else "B"].leg
	var kick := (0.35 + 0.65 * _taut) * (1.0 - _limp) * lerpf(1.0, 0.4, _tap_on)
	for s in 2:
		var n := (1 - s) if _mirror() < 0.0 else s
		# Nas chaves de perna a âncora F.an0 está nas mãos de quem
		# finaliza. A perna oposta empurra a lona sem arrastar o pé preso.
		if n == 0 and _key in LEG_LOCKS:
			continue
		if legs[n][0] is Vector3:
			var lift := pow(maxf(0.0, sin(t * 5.3 + 2.6 * float(s))), 2.0)
			b.foot[s] += Vector3(_wave(t * 1.7, 3.0 + s) * 0.24, 0.42 * lift, _wave(t * 1.4, 7.0 + s) * 0.12) * u * kick
	if _limp > 0.0:
		var p := _trunk(i, b)
		var che := Basis(b.che)
		for s in 2:
			var rest := p[SH + s] + (che.z * (1.0 if s == 0 else -1.0) * 0.8 - che.y * 1.5) * u
			rest.y = LooseBody.RADIUS[WR] * u
			b.hand[s] = b.hand[s].lerp(rest, _limp)
			b.open[s] = lerpf(b.open[s], 0.65, _limp)
	bodies[i] = b


## Integrar a frequência, em vez de multiplicar o tempo total pelo cansaço
## do último lance. Um golpe aos quatro minutos não deve saltar um ciclo.
func _breathe(i: int, fatigue: float, dt: float) -> Vector2:
	var w := lerpf(_strain[i],clampf(fatigue,0.,1.),1.-exp(-5.*dt))
	_breath[i] = fposmod(_breath[i] + dt * (2.50 + .085*i + 1.9*.5*(w+_strain[i])), TAU)
	_strain[i] = w
	var angle := _breath[i] + 1.9*i
	var lift := .014 + .029*w
	# A nuca acompanha o tórax com um atraso curto. Inspiração mais
	# rápida que a expiração na disputa de espaço.
	return Vector2((sin(angle) + .14*sin(2.*angle))*lift,sin(angle-.39)*lift)


## O que nunca para: respiração, peso que muda de lado e empurrões. [deslocamento do quadril, giro do peito, giro da cabeça, mãos que largam].
func _struggle(brain: FightStage2D, t: float, dt: float) -> Array:
	var out := [[], []]
	var bot := 1 - _top
	var edge := brain._pin_edge
	for i in 2:
		var u := _build[i].u
		var s := 2.1 * float(i) + 0.7
		var fresh := 1.0 - 0.45 * _tired(brain, i)
		var winded := float((brain.rigs[i] as Rig2D).winded)
		var heave := _breathe(i,winded,dt)
		var hip := Vector3(_wave(t, s), 0.35 * _wave(t * 0.8, s + 5.0), _wave(t * 0.9, s + 9.0)) * 0.055 * u * fresh
		var chest := Vector3(_wave(t * 0.9, s + 3.0), _wave(t * 0.7, s + 6.0), _wave(t, s + 8.0)) * 0.055 * fresh
		chest.z += heave.x * 1.6
		var head := Vector3(_wave(t * 1.1, s + 1.0), _wave(t * 0.8, s + 2.0), _wave(t * 1.2, s + 4.0)) * 0.10
		head.z += .78 * (heave.y - heave.x)
		# As mãos largam e pegam de novo, uma de cada vez.
		var regrip := Vector2(_shove(t, 1.9, s), _shove(t, 2.6, s + 0.41)) * fresh
		out[i] = [hip, chest, head, regrip]
	# Por baixo ele empurra o quadril; por cima o outro acompanha e devolve o peso.
	# Manter o mesmo lado até o fim da ponte. A fase é a da própria
	# impulsão, inclusive no primeiro movimento depois da queda.
	var offset := 0.37 + 0.11 * float(_salt % 7)
	var drive := (1.0 - 0.5 * _tired(brain, bot)) * (1.0 - 0.4 * maxf(0.0, edge))
	var push := _shove(t, 2.3, offset) * drive
	# A ponte levanta a bacia imediatamente. O ombro de cima reage
	# depois e o peso volta ao joelho com mais atraso sob fadiga.
	var react := .085 + .075*_tired(brain,_top)
	var follow := _shove(t-react,2.3,offset)*drive
	var settle := _shove(t-react-.21,2.3,offset)*drive
	var press := _shove(t, 2.9, 0.81) * (1.0 - 0.5 * _tired(brain, _top)) * (1.0 + 0.4 * maxf(0.0, edge))
	var side := 1.0 if fposmod(floorf(t / 2.3 + offset), 2.0) < 1.0 else -1.0
	var u := _build[bot].u
	out[bot][0] += Vector3(-0.05, 0.16, 0.12 * side) * push * u
	out[bot][1] += Vector3(0.14 * side, 0.0, 0.06) * push
	out[_top][0] += Vector3(.024*follow,.115*push+.04*follow-.057*settle,side*(.087*follow-.046*settle))*u + Vector3(0.07, -0.05, 0.0) * press * u
	out[_top][1] += Vector3(.12*side,.072*side,-.087)*follow + Vector3(-.055*side,-.05*side,.058)*settle + Vector3(0.0, 0.0, -0.07) * press
	out[_top][2] += Vector3(.048*side*(push-follow),-.083*side*follow,-.10*press+.065*settle)
	if _key == "" and _g in ["guarda","meia","montada","lateral"]:
		# Quem precisa postar para resistir à ponte conserva a pegada
		# do lado carregado. Junto à grade a fuga usa mais ponte e menos
		# deslocamento lateral, sem deslocar o par para fora da lona.
		var brace := maxf(push,follow) * (1.0 - 0.33 * _tired(brain, _top))
		var support := 0 if side > 0.0 else 1
		out[_top][3][support] *= 1.0 - brace
		if brain.st.cage:
			out[bot][0] += Vector3(0.0, 0.036, -0.079 * side) * u * push
			out[_top][0] += Vector3(0.0, 0.027, -0.051 * side) * u * push
		# Descarregar uma mão de cada vez. A bacia passa para o outro
		# joelho antes da troca. O ombro acompanha e a mão livre procura
		# uma nova pegada. A perna oposta resiste à ponte.
		var grip: Vector2 = out[_top][3]
		grip.y *= 1.0 - smoothstep(0., .34, grip.x)
		out[_top][3] = grip
		var lead := 2.1 * float(_top) + 0.7
		var first := _shove(t+0.105, 1.9, lead)
		var other := _shove(t+0.105, 2.6, lead+0.41) * (1.0 - smoothstep(0., .34, first))
		var shift := 1.0 if _g == "guarda" else (0.65 if _g == "meia" else 0.46)
		var change := (other-first) * shift * (1.0 - 0.45 * _tired(brain, _top))
		out[_top][0] += Vector3(0.054*press, -0.065*absf(change), 0.15*change) * _build[_top].u
		out[_top][1] += Vector3(0.106*change, 0.108*(grip.y-grip.x), -0.041*press)
		out[bot][0] += Vector3(-0.086*push,0.,-0.11*change)*u
		out[bot][1] += Vector3(-0.064*change, 0., -0.047*press)
	return out


## Põe os dois corpos da ficha no mundo, com as pegadas resolvidas no corpo do outro.
func _place(sheet: Dictionary, nudge: Array) -> Array:
	var turn := Basis(Vector3.UP, _yaw)
	var z := _mirror()
	var k := (_build[0].u + _build[1].u) * 0.5
	var out: Array = [Stance.new(), Stance.new()]
	var pts: Array = [PackedVector3Array(), PackedVector3Array()]
	var specs: Array = [{}, {}]
	specs[_top] = sheet.T
	specs[1 - _top] = sheet.B
	var way := func(v: Vector3) -> Vector3: return turn * Vector3(v.x, v.y, v.z * z)
	for i in 2:
		var spec: Dictionary = specs[i]
		var b: Stance = out[i]
		var n: Array = nudge[i]
		if i == _top and _g == "guarda" and _key == "":
			b.kneel = Vector2.ONE
		elif spec.has("lay"):
			# Quem não pisa de sola segue as regras da perna no chão, de joelho ou esticada.
			var down: Vector2 = spec.get("kneel", Vector2.ZERO)
			b.kneel = (down if z > 0.0 else Vector2(down.y, down.x)).max(Vector2.ONE * 0.002)
		b.hip = _at + way.call((spec.hip as Vector3) * k) + turn * (n[0] as Vector3)
		b.hip.y = maxf(b.hip.y, LooseBody.RADIUS[HIP] * k)
		var pel := _frame(way.call(spec.pel[0]), way.call(spec.pel[1]))
		var che := _frame(way.call(spec.che[0]), way.call(spec.che[1]))
		var sway := n[1] as Vector3
		che = Basis(che.y, sway.x) * Basis(che.x, sway.y) * Basis(che.z, sway.z) * che
		pel = Basis(pel.y, sway.x * 0.5) * Basis(pel.z, sway.z * 0.4) * pel
		b.pel = pel.get_rotation_quaternion()
		b.che = che.get_rotation_quaternion()
		b.head = _frame(che.x, way.call(spec.head)).get_rotation_quaternion()
		pts[i] = PackedVector3Array()
		(pts[i] as PackedVector3Array).resize(LooseBody.COUNT)
		pts[i] = _trunk(i, b)
	for i in 2:
		# O olhar procura o rosto do outro, menos quando a cabeça está colada no corpo dele.
		var spec: Dictionary = specs[i]
		var b: Stance = out[i]
		var sway := nudge[i][2] as Vector3
		var crown := Basis(b.head).y
		var look: Vector3 = way.call(spec.look) if spec.has("look") else (pts[1 - i][HEAD] - pts[i][HEAD]).normalized()
		look = (look + way.call(spec.che[0]) * 0.35).normalized()
		var set_to := _frame(look, crown)
		b.head = (Basis(set_to.y, sway.x) * Basis(set_to.z, sway.z) * set_to).get_rotation_quaternion()
		pts[i] = _trunk(i, b)
	for pass_n in 2:
		for i in 2:
			for s in 2:
				var n := (1 - s) if z < 0.0 else s
				var ask: Array = specs[i].leg[n]
				var late := ask[0] is Array and String(ask[0][0]).substr(2, 2) in ["kn", "an"]
				if late != (pass_n == 1):
					continue
				var b: Stance = out[i]
				b.foot[s] = _anchor(ask[0], i, pts, out, way, k)
				b.knee[s] = way.call(ask[1])
				b.toe[s] = way.call(ask[2])
				pts[i] = _leg(i, s, b, pts[i])
	if _key != "" and _key != "mata_leao":
		# Antes das mãos: quem segura o pé procura o tornozelo já no lugar.
		for i in 2:
			pts[i] = _shifted(i, out[i], pts[i])
	# Americana e kimura encadeiam até três pulsos. Primeiro o
	# defensor, depois a mão que o prende e por fim o próprio punho.
	# Na guarda espelhada a ordem do vetor de braços se inverte.
	# Esperar o alvo real evita ler Vector3.ZERO no centro da arena.
	var ready := 0
	for pass_n in 4:
		if ready == 15:
			break
		for i in 2:
			for s in 2:
				var n := (1 - s) if z < 0.0 else s
				var bit := 1 << (2*i+n)
				if ready & bit:
					continue
				var ask: Array = specs[i].arm[n]
				if pass_n < 3 and (_waits(ask[0], i, ready) or ask.size() > 3 and _waits(ask[3], i, ready)):
					continue
				ready |= bit
				var b: Stance = out[i]
				b.hand[s] = _anchor(ask[0], i, pts, out, way, k)
				b.elbow[s] = way.call(ask[1])
				b.open[s] = float(ask[2])
				if ask.size() > 3:
					b.hand[s] = _anchor(ask[3], i, pts, out, way, k).lerp(b.hand[s], _tap_on)
					b.elbow[s] = (way.call(ask[4]) as Vector3).lerp(b.elbow[s], _tap_on)
					b.open[s] = lerpf(float(ask[5]), b.open[s], _tap_on)
				var off := float(nudge[i][3][s])
				# Não reabrir uma pegada fechada nem levantar a mão da
				# batida durante a troca de apoio da posição de origem.
				if _key != "":
					off = 0.0 if _stage == "lock" or _tap >= 0.0 else off*0.21
				if off > 0.0:
					b.hand[s] += (Vector3.UP * 0.26 + Basis(b.che) * Vector3(0.0, -0.12, 0.10 if s == 0 else -0.10)) * off * _build[i].u
					b.open[s] = lerpf(b.open[s], 0.8, off * 0.7)
				pts[i] = _arm(i, s, b, pts[i])
	return out


## A mão procura um pulso ou um cotovelo que ainda não foi posto no lugar.
static func _waits(goal: Variant, i: int, ready: int) -> bool:
	if not goal is Array:
		return false
	var target := String(goal[0])
	if target.substr(2, 2) not in ["wr", "el"]:
		return false
	var owner := 1 - i if target.begins_with("F.") else i
	return not (ready & (1 << (2 * owner + int(target.right(1)))))


## A ficha da meia-guarda foi escrita com o quadril de quem passa do outro lado: a passagem para o cem
## quilos sai do lado em que ele já está.
func _mirror() -> float:
	return -1.0 if _flip != (_g == "meia" and _key == "") else 1.0


func _anchor(at: Variant, i: int, pts: Array, bodies: Array, way: Callable, k: float) -> Vector3:
	if at is Vector3:
		return _at + way.call((at as Vector3) * k)
	var name := String(at[0])
	var who := 1 - i if name.begins_with("F") else i
	var part := name.substr(2)
	var off: Vector3 = at[1]
	var u := _build[who].u
	var b: Stance = bodies[who]
	var p: PackedVector3Array = pts[who]
	var side := _mirror()
	match part:
		"che":
			return p[NECK] + Basis(b.che) * (off * Vector3(1, 1, side)) * u
		"pel":
			return p[HIP] + Basis(b.pel) * (off * Vector3(1, 1, side)) * u
		"head":
			return p[HEAD] + Basis(b.head) * (off * Vector3(1, 1, side)) * u
	var s := int(part.substr(2))
	if side < 0.0:
		s = 1 - s
	return p[int({"sh": SH, "el": EL, "wr": WR, "kn": KN, "an": AN}[part.left(2)]) + s] + way.call(off) * u


static func _frame(f: Vector3, up: Vector3) -> Basis:
	var y := up.normalized()
	var x := (f - y * y.dot(f)).normalized()
	return Basis(x, y, x.cross(y))


func _trunk(i: int, b: Stance) -> PackedVector3Array:
	var m := _build[i]
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	var pel := Basis(b.pel)
	var che := Basis(b.che)
	out[HIP] = b.hip
	out[NECK] = b.hip + (pel.y + che.y).normalized() * m.trunk
	out[NECK].y = maxf(out[NECK].y, LooseBody.RADIUS[NECK] * m.u)
	# O ombro de baixo não entra na lona: o peito sobe o que faltar.
	var low := minf((che * m.shoulder[0]).y, (che * m.shoulder[1]).y) + out[NECK].y
	out[NECK].y += maxf(0.0, 0.24 * m.u - low)
	out[HEAD] = out[NECK] + Basis(b.head).y * m.stalk
	out[HEAD].y = maxf(out[HEAD].y, LooseBody.RADIUS[HEAD] * m.u)
	for s in 2:
		out[SH + s] = out[NECK] + che * m.shoulder[s]
		out[HP + s] = b.hip + pel.z * m.hips * (1.0 if s == 0 else -1.0)
	return out


## Dobra de dois ossos com a articulação do meio fora da lona.
static func _bend(o: Vector3, tip: Vector3, hint: Vector3, a: float, b: float, least: float) -> Array:
	if o.distance_squared_to(tip) < 0.00001:
		tip = o + Vector3.UP * (a + b) * 0.18
	var got := Motion.solve(o, o, tip, hint.normalized(), a, b, 0.18, 1.0)
	var joint: Vector3 = got[0]
	if joint.y >= least:
		return got
	# O cotovelo (ou joelho) descreve uma circunferência no plano
	# perpendicular ao eixo entre os extremos. Interseção exata com
	# o piso, sem encurtar os ossos ou descolar a mão da pegada.
	var end: Vector3 = got[1]
	var axis := o.direction_to(end)
	var center := o + axis * (joint-o).dot(axis)
	var radius := center.distance_to(joint)
	var up := Vector3.UP.slide(axis)
	var height := radius * up.length()
	if height > 0.00001 and least <= center.y + height:
		up = up.normalized()
		var across := axis.cross(up)
		if (joint-center).dot(across) < 0.0:
			across = -across
		var cos_a := clampf((least-center.y)/height,-1.0,1.0)
		got[0] = center + (up*cos_a + across*sqrt(1.0-cos_a*cos_a))*radius
	else:
		# Mesmo no alto do arco a articulação entraria na lona.
		# Trazer o extremo para dentro do alcance restante.
		got[0] = _on_mat(o,joint,a,least)
		got[1] = _on_mat(got[0],end,b,end.y)
	return got


## No chão, a altura da rótula limita o alcance horizontal da coxa.
## O peito do pé recua o necessário para a canela também conservar o
## comprimento. A mistura acompanha a troca de base de cada perna.
static func _on_mat(origin: Vector3, target: Vector3, length: float, height: float) -> Vector3:
	var along := (target - origin).slide(Vector3.UP)
	if along.is_zero_approx():
		along = Vector3.RIGHT
	var rise := clampf(height - origin.y, -length, length)
	return origin + along.normalized()*sqrt(maxf(0., length*length - rise*rise)) + Vector3.UP*rise


## Para que lado o joelho pode ir. Com o pé no lugar pedido, a rótula gira em torno da linha do quadril
## ao tornozelo. Passando de um quarto de volta da frente do corpo, o quadril não gira tanto e a perna
## aparece dobrada ao contrário. Aí o joelho para no limite, de preferência aberto para fora.
static func _knee_way(b: Stance, s: int, line: Vector3) -> Vector3:
	var pel := Basis(b.pel)
	var dir := line.normalized()
	var hint := b.knee[s].slide(dir)
	var hinge := pel.z.slide(dir)
	if hint.length_squared() < 0.0001 or hinge.length_squared() < 0.04:
		return b.knee[s]
	hinge = hinge.normalized()
	# A coxa dobra em torno do eixo entre os dois quadris: erguida à frente, a frente dela olha para cima.
	var front := hinge.cross(dir)
	var out := hinge * (1.0 if s == 0 else -1.0)
	var off := atan2(hint.dot(out), hint.dot(front))
	if off >= -KNEE_IN and off <= KNEE_OUT:
		return b.knee[s]
	# Passou para dentro: perto do limite ele para ali, e bem além dele volta aberto para fora. A troca é gradual.
	var over := wrapf(-KNEE_IN - off, 0.0, TAU)
	off = lerpf(-KNEE_IN, KNEE_OUT, smoothstep(0.15, 1.25, over))
	return front * cos(off) + out * sin(off)


func _leg(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	var m := _build[i]
	var tip := b.foot[s]
	tip.y = maxf(tip.y, LooseBody.RADIUS[AN] * m.u)
	var load := b.kneel[s]
	var hip := p[HP + s]
	var got: Array
	if load < 1.:
		got = _bend(hip, tip, _knee_way(b, s, tip - hip), m.leg[0], m.leg[1], LooseBody.RADIUS[KN] * m.u)
	if load > 0.:
		var knee := _on_mat(hip, hip + b.knee[s], m.leg[0], m.kneecap)
		# De joelho o peito do pé deita na lona; quem ainda empurra dobra os dedos e o calcanhar fica no alto.
		var toe := b.toe[s].normalized()
		var tuck := smoothstep(0.15, 0.5, toe.dot((knee - tip).slide(Vector3.UP).normalized())) * smoothstep(0.35, 0.65, -toe.y)
		var ankle := _on_mat(knee, tip, m.leg[1], lerpf(0.105, 0.42, tuck) * m.u)
		if load < 1.:
			var old_knee: Vector3 = got[0]
			var old_ankle: Vector3 = got[1]
			knee = _on_mat(hip, old_knee.lerp(knee, load), m.leg[0], lerpf(old_knee.y, knee.y, load))
			ankle = _on_mat(knee, old_ankle.lerp(ankle, load), m.leg[1], lerpf(old_ankle.y, ankle.y, load))
		got = [knee, ankle]
	p[KN + s] = got[0]
	p[AN + s] = got[1]
	p[TO + s] = got[1] + b.toe[s].normalized() * 0.55 * m.u
	if p[TO + s].y < LooseBody.RADIUS[TO] * m.u:
		p[TO + s] = _on_mat(got[1],p[TO + s],0.55*m.u,LooseBody.RADIUS[TO]*m.u)
	return p


## A perna de quem está em pé: a sola pousa inteira (`low` é a altura do tornozelo, em U) e, quando a perna não alcança, o
## calcanhar sobe e o apoio fica na bola do pé.
func _stand_leg(i: int, s: int, b: Stance, p: PackedVector3Array, low: float) -> PackedVector3Array:
	var m := _build[i]
	var tip := b.foot[s]
	tip.y = maxf(tip.y, low * m.u)
	var hip := p[HP + s]
	var span := (m.leg[0] + m.leg[1]) * 0.985
	var way := b.toe[s].normalized()
	if hip.distance_to(tip) > span and tip.y < 0.5 * m.u:
		# O pé que empurra de longe apoia na bola: o calcanhar sobe até a perna alcançar.
		var toe := tip + Vector3(way.x, 0.0, way.z).normalized() * 0.55 * m.u
		var flat := Vector3(way.x, 0.0, way.z).normalized()
		for n in 8:
			var angle := deg_to_rad(8.0) * float(n + 1)
			tip = toe - (flat * cos(angle) - Vector3.UP * sin(angle)) * 0.55 * m.u
			if hip.distance_to(tip) <= span:
				break
		way = tip.direction_to(toe)
	var got := _bend(hip, tip, _knee_way(b, s, tip - hip), m.leg[0], m.leg[1], 0.0)
	p[KN + s] = got[0]
	p[AN + s] = got[1]
	p[TO + s] = got[1] + way * 0.55 * m.u
	if p[TO + s].y < 0.0:
		p[TO + s] = _on_mat(got[1], p[TO + s], 0.55 * m.u, 0.0)
	return p


func _arm(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	var m := _build[i]
	var tip := b.hand[s]
	tip.y = maxf(tip.y, LooseBody.RADIUS[WR] * m.u)
	var got := _bend(p[SH + s], tip, b.elbow[s], m.arm[0], m.arm[1], LooseBody.RADIUS[EL] * m.u)
	p[EL + s] = got[0]
	p[WR + s] = got[1]
	return p


func _bones(i: int, b: Stance, blow: Dictionary) -> PackedVector3Array:
	var p := _trunk(i, b)
	for s in 2:
		p = _leg(i, s, b, p)
		p = _arm(i, s, b, p)
	if blow.has("bend"):
		# Cotovelo e joelho batem com a ponta: é a articulação que chega no alvo.
		var w := float(blow.bend_w)
		var s := int(blow.limb)
		var m := _build[i]
		var leg := bool(blow.leg)
		var o := p[(HP if leg else SH) + s]
		var size := m.leg if leg else m.arm
		var mid := (KN if leg else EL) + s
		var tip := (AN if leg else WR) + s
		var joint: Vector3 = o + ((blow.bend as Vector3) - o).normalized() * size[0]
		p[mid] = o + (p[mid].lerp(joint, w) - o).normalized() * size[0]
		var trail: Vector3 = p[mid] + (blow.trail as Vector3).normalized() * size[1]
		p[tip] = p[mid] + (p[tip].lerp(trail, w) - p[mid]).normalized() * size[1]
		if leg:
			p[TO + s] = p[tip] + (p[tip] - p[mid]).normalized() * 0.55 * m.u
	return p


## O golpe do chão: arma, desce com o tronco e volta. Vazio fora do golpe.
func _blow(brain: FightStage2D, act: Dictionary, type: String, p: float) -> Dictionary:
	if type != "gnp" or not int(act.get("side", -1)) in [0, 1]:
		return {}
	var b: Dictionary = act.b
	var side := int(act.side)
	var limb := 0 if String(act.get("arm", "na")) == "na" else 1
	var kind := String(act.get("gk", b.get("gk", "soco")))
	var out := {"side": side, "p": p, "at": FightStage2D._contact_time(String(b.get("k", ""))), "kind": kind, "leg": kind == "joelhada",
		"hit": bool(b.get("hit", true)), "body": String(b.get("z", "head")) == "body", "dmg": clampf(float(b.get("dmg", 0.5)), 0.0, 1.2), "limb": limb}
	out.posture = clampf(float(b.get("posture",0.5)),0.0,1.0)
	out.frame = clampf(float(b.get("frame",0.0)),0.0,1.0)
	out.pin = clampf(float(b.get("pin",0.0)),-1.0,1.0)
	if out.leg:
		# O joelho que bate é o do lado do quadril de quem está embaixo.
		out.limb = 1 if _mirror() < 0.0 else 0
	return out


## De `a` até `b` girando em volta do ombro `o`: a mão não corta caminho por dentro da própria axila.
static func _around(o: Vector3, a: Vector3, b: Vector3, w: float) -> Vector3:
	var x := a - o
	var y := b - o
	if x.length() < 0.05 or y.length() < 0.05 or x.angle_to(y) > PI - 0.05:
		return a.lerp(b, w)
	return o + x.normalized().slerp(y.normalized(), w) * lerpf(x.length(), y.length(), w)


func _strike(blow: Dictionary, bodies: Array) -> Array:
	var a := int(blow.side)
	var d := 1 - a
	var me := (bodies[a] as Stance)
	var foe := (bodies[d] as Stance)
	var ma := _build[a]
	var md := _build[d]
	var p := float(blow.p)
	var at := float(blow.at)
	var s := int(blow.limb)
	var zl := 1.0 if s == 0 else -1.0
	var load := smoothstep(0.0, 0.25, p) * (1.0 - smoothstep(0.25, at, p))
	var drop := pow(clampf((p - 0.25) / (at - 0.25), 0.0, 1.0), 1.75) * (1.0 - smoothstep(at + 0.05, 0.86, p))
	var back := smoothstep(at + 0.05, 0.90, p)
	me = me.mixed(me, 1.0)
	foe = foe.mixed(foe, 1.0)
	# O peito abre para armar e gira junto com o golpe.
	var che := Basis(me.che)
	var heavy: bool = blow.kind in ["martelo", "cotovelada"]
	var posture := float(blow.get("posture",0.5))
	var freedom := 0.53 + posture*0.87
	var swing := zl * (-0.42 * load * freedom + 0.46 * drop)
	che = Basis(che.y, swing) * Basis(che.z, (0.22 if heavy else 0.15) * freedom * load - 0.20 * drop) * che
	if a == _top and not blow.leg:
		me.hip += Vector3.UP * (0.14*load*freedom - 0.061*drop)*ma.u
		if _g == "guarda":
			# A bacia carrega o lado da mão de apoio antes do giro. No
			# impacto o peso avança, sem levar a base junto com o punho.
			var across := Basis(me.pel).z.slide(Vector3.UP).normalized()
			var ahead := Vector3.UP.cross(across)
			me.hip += (ahead*(0.122*drop-0.062*load)-across*zl*(0.12*load+0.052*drop))*ma.u
		me.hip.y = maxf(LooseBody.RADIUS[HIP]*ma.u, me.hip.y)
		# Transferência em três tempos. A base abre antes do soco,
		# o ombro desce e o peito permanece baixo durante a retirada
		# da mão. A defesa e a fadiga postural limitam o mergulho.
		var carry := smoothstep(at-0.19,at+0.053,p)*(1.0-smoothstep(at+0.123,0.958,p))
		carry *= (0.42+0.58*posture)*(1.0-0.49*float(blow.frame))
		me.knee[1-s] -= che.z*zl*(0.20*drop+0.23*load+0.19*carry)
		if _g != "costas":
			# Quem tem espaço ergue o peito para armar e cai inteiro atrás da mão: o ombro
			# passa por cima do punho e o quadril acompanha.
			var heft := posture*(1.0-0.55*float(blow.frame))*(1.0 if blow.hit else 0.72)
			var drive := (Basis(me.pel).x + che.x).slide(Vector3.UP).normalized()
			var approach := Vector3.UP.cross(drive)
			if approach.length_squared()>0.01:
				che = Basis(approach.normalized(),(0.181+0.24*heft)*carry-0.16*heft*load)*che
				me.hip += (drive*(0.089+0.10*heft) + Vector3.DOWN*0.063)*ma.u*carry
				me.hip.y = maxf(LooseBody.RADIUS[HIP]*ma.u,me.hip.y)
	me.che = che.get_rotation_quaternion()
	me.pel = (Basis(Basis(me.pel).y, swing * 0.35) * Basis(me.pel)).get_rotation_quaternion()
	var mine := _trunk(a, me)
	var theirs := _trunk(d, foe)
	# O alvo: a cabeça ou as costelas. O golpe que não entra passa ao lado e morre na lona.
	var spot: Vector3 = theirs[HEAD] if not blow.body else theirs[NECK].lerp(theirs[HIP], 0.46)
	var girth := (0.40 if not blow.body else 0.52) * md.u
	var o := mine[(HP if blow.leg else SH) + s]
	var line := (spot - o).normalized()
	if not blow.hit:
		var miss := line.cross(Vector3.UP).normalized() * zl
		spot += miss * 0.62 * md.u - Vector3.UP * 0.12 * md.u
		line = (spot - o).normalized()
	var bent: bool = blow.kind in ["cotovelada", "joelhada"]
	var tool := (0.12 if bent else 0.36) * ma.u
	var goal := spot - line * (girth + tool)
	# Falta braço: o tronco desce até o golpe chegar.
	var span := (ma.leg[0] if blow.leg else ma.arm[0]) if bent else ma.arm[0] + ma.arm[1]
	var short := maxf(0.0, o.distance_to(goal) - span * 0.96)
	if short > 0.0 and drop > 0.0 and not blow.leg:
		var from := mine[NECK] - mine[HIP]
		var to := (from + line * short * 1.15).normalized() * from.length()
		var tip := Quaternion(from.normalized(), to.normalized())
		tip = Quaternion.IDENTITY.slerp(tip, drop)
		me.che = tip * me.che
		me.pel = tip * me.pel
		me.head = Quaternion.IDENTITY.slerp(tip, 0.4) * me.head
		me.hip += (line * Vector3(1, 0.2, 1)) * short * 0.35 * drop
		mine = _trunk(a, me)
		o = mine[(HP if blow.leg else SH) + s]
	che = Basis(me.che)
	if bent:
		var cock: Vector3
		if blow.leg:
			# A coxa abre para fora e para cima, e entra de lado nas costelas.
			cock = o + (Basis(me.pel).z * zl * 0.75 + Vector3.UP * 0.30 - line * 0.10) * ma.u
			blow.trail = -line * Vector3(1, 0, 1) + Vector3.UP * 0.10
		else:
			cock = o + che * Vector3(-0.15, 0.75, 0.55 * zl) * ma.u + Vector3.UP * 0.35 * ma.u
			blow.trail = (che * Vector3(0.25, 0.30, -0.85 * zl)) + Vector3.UP * 0.35
		# A ponta gira em volta do ombro ou do quadril, sem atalho por dentro do corpo.
		blow.bend = o + (cock - o).normalized().slerp((goal - o).normalized(), drop) if p < at else goal
		blow.bend_w = maxf(load, maxf(drop, smoothstep(0.0, 0.25, p) * (1.0 - back)))
	else:
		var cock: Vector3 = o + che * (Vector3(-0.30, 0.65, 0.35 * zl) if blow.kind == "martelo" else Vector3(-0.10, 0.60, 0.50 * zl)) * ma.u + Vector3.UP * (1.45 if blow.kind == "martelo" else 0.40) * ma.u
		var home := me.hand[s]
		var way: Vector3
		if p < 0.25:
			way = _around(o, home, cock, smoothstep(0.0, 0.25, p))
		elif p < at:
			# Desce em arco por fora, não em linha reta.
			var e := pow((p - 0.25) / (at - 0.25), 1.75)
			var bow := cock.lerp(goal, 0.5) + che * Vector3(0.0, 0.25, 0.45 * zl) * ma.u
			way = cock.lerp(bow, e).lerp(bow.lerp(goal, e), e)
		else:
			way = _around(o, goal, home, back)
		me.hand[s] = way
		var loose := smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.8, 1.0, p))
		me.elbow[s] = me.elbow[s].normalized().lerp(che * Vector3(-0.60, 0.0, 0.80 * zl), loose)
		me.open[s] = lerpf(me.open[s], 0.02, loose)
	# Ao armar, a outra palma sustenta o peso. A mão pousa no
	# peito ou perto do ombro antes do primeiro contato do golpe.
	if a == _top and not blow.leg and _g != "costas":
		var brace := smoothstep(0.0,0.27,p) * (1.0-smoothstep(0.69,0.98,p))
		var shoulder := theirs[NECK].lerp(theirs[HIP],0.31) + Vector3.UP*0.49*md.u
		# O apoio pertence ao tórax de baixo. Girar os ombros de cima
		# não arrasta a luva sobre o peito do defensor.
		if _g == "guarda":
			shoulder += Basis(foe.che).z * zl * 0.41 * md.u
			_reach(a,me,mine,1-s,shoulder,brace,0.83)
		else:
			shoulder -= che.z * zl * 0.41 * ma.u
			_reach(a,me,mine,1-s,shoulder,brace*0.84,0.79)
	# Quem apanha cobre o rosto; o golpe que entra passa antes da mão chegar.
	var cover := smoothstep(0.02, 0.26, p) * (1.0 - smoothstep(0.66, 1.0, p)) * (0.42 if blow.hit else 0.9)
	var skull := Basis(foe.head)
	var knock := smoothstep(at - 0.012, at + 0.10, p) * (1.0 - smoothstep(at + 0.12, 0.94, p)) * (0.35 + 0.65 * float(blow.dmg))
	if not blow.hit:
		knock *= 0.12
	if blow.body:
		# Costela: o corpo encolhe para o lado do golpe.
		foe.che = (Basis(Basis(foe.che).z, -0.30 * knock) * Basis(foe.che)).get_rotation_quaternion()
		cover *= 0.4
	else:
		var axis := skull.y.cross(line)
		if axis.length() > 0.05:
			skull = Basis(axis.normalized(), 0.42 * knock) * Basis(skull.y, -zl * 0.65 * knock) * skull
			foe.head = skull.get_rotation_quaternion()
	var recoil := smoothstep(at,at+0.15,p)*(1.0-smoothstep(at+0.17,0.95,p))
	var guard := (0.89 if not blow.hit else float(blow.get("frame",0.0))*0.68)
	guard *= 1.0 - 0.32*float(blow.get("pin",0.0))
	var twist := (0.21*knock - 0.27*guard*cover)*zl
	foe.che = (Basis(Basis(foe.che).y,twist)*Basis(foe.che)).get_rotation_quaternion()
	foe.knee[s] += (Vector3.UP*0.45 - che.z*zl*0.27)*recoil
	if blow.hit:
		# A pancada atravessa o corpo de baixo: o peito afunda, escorrega um palmo na lona e a
		# outra perna salta um instante depois.
		var jolt := smoothstep(at-0.01,at+0.07,p)*(1.0-smoothstep(at+0.10,at+0.40,p))*(0.45+0.55*float(blow.dmg))
		var late := smoothstep(at+0.05,at+0.17,p)*(1.0-smoothstep(at+0.18,0.96,p))*(0.45+0.55*float(blow.dmg))
		foe.hip += (line*Vector3(1,0,1))*0.12*md.u*jolt
		foe.knee[1-s] += (Vector3.UP*0.34 + che.z*zl*0.20)*late
	var brace_down := Vector3.ZERO
	if a==_top and not blow.leg and _g in ["guarda","meia","montada","lateral"]:
		brace_down = FightStage2D._floor_response(p,at,blow.hit,blow.pin,blow.frame)
		# O defensor cria espaço com a palma na clavícula distante.
		# O quadril sobe a seguir e a carga vai ao joelho contrário.
		var side_axis := Basis(foe.pel).z.slide(Vector3.UP).normalized()*zl
		foe.hip += (Vector3.UP*0.231-side_axis*0.171)*md.u*brace_down.y
		foe.che = (Basis(Basis(foe.che).y,zl*0.236*brace_down.y)*Basis(foe.che)).get_rotation_quaternion()
		me.hip += (Vector3.UP*0.158-side_axis*0.122)*ma.u*brace_down.y
		me.knee[1-s] -= side_axis*0.32*ma.u*brace_down.y
		me.che = (Basis(che.z,0.158*brace_down.x)*Basis(me.che)).get_rotation_quaternion()
		mine = _trunk(a,me)
	theirs = _trunk(d,foe)
	_cover(foe, theirs, md.u, cover)
	if guard > 0.0 and not blow.leg:
		var arm := 1-s
		var block := theirs[HEAD] + (Vector3.UP*0.49+che.z*zl*0.32)*md.u
		if blow.body:
			block = theirs[NECK].lerp(theirs[HIP],0.36)+Vector3.UP*0.54*md.u
		_reach(d,foe,theirs,arm,block,minf(1.0,guard*cover),0.42)
	if not brace_down.is_zero_approx():
		var post := mine[SH+s].lerp(mine[NECK],0.24)-line*0.166*ma.u
		_reach(d,foe,theirs,1-s,post,brace_down.x,0.86)
		var guard_goal := theirs[HEAD]+skull*Vector3(0.45,0.12,zl*0.463)*md.u
		if blow.body:
			guard_goal = theirs[NECK].lerp(theirs[HIP],0.29)+Vector3.UP*0.63*md.u
		_reach(d,foe,theirs,s,guard_goal,brace_down.z,0.21)
	if a == _top:
		# Quem bate de cima olha para onde está batendo: o queixo baixa junto com o soco, sem
		# passar do que o pescoço alcança.
		var gaze_now := Basis(me.head).x
		var eye := mine[HEAD].direction_to(theirs[HEAD] if not blow.body else spot)
		var turn := gaze_now.angle_to(eye)
		var axis := gaze_now.cross(eye)
		if turn > 0.02 and axis.length() > 0.02:
			var busy := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.84, 1.0, p))
			me.head = (Basis(axis.normalized(), minf(turn, 0.62) * busy) * Basis(me.head)).get_rotation_quaternion()
	var out: Array = [null, null]
	out[a] = me
	out[d] = foe
	return out


## O casulo de quem apanha por baixo, entre os golpes e por baixo deles. Abre no instante em que o
## soco limpo entra, para a luva de cima chegar ao rosto e não à mão.
func _cower(brain: FightStage2D, blow: Dictionary, action: String, bodies: Array, dt: float) -> void:
	_shell = _shell.move_toward(Vector2.ZERO, dt * 0.24)
	var i := 1 - _top
	_shell[_top] = move_toward(_shell[_top], 0.0, dt * 1.5)
	var open_up := 0.0
	if not blow.is_empty() and int(blow.side) == _top:
		var p := float(blow.p)
		var at := float(blow.at)
		if p >= at and _shell_act != brain._act_n:
			_shell_act = brain._act_n
			if not blow.body:
				_shell[i] = minf(1.0, _shell[i] + (0.30 + 0.45 * float(blow.dmg) if blow.hit else 0.16))
		if blow.hit:
			open_up = smoothstep(0.10, at, p) * (1.0 - smoothstep(at + 0.06, 0.80, p))
	if _shell[i] < 0.01 or _key != "" or _g == "costas" or action != "":
		return
	# Cada um se fecha de um jeito e a guarda respira: o aperto nunca fica parado.
	var k := smoothstep(0.0, 0.75, _shell[i]) * (1.0 - 0.72 * open_up)
	var foe := (bodies[i] as Stance).mixed(bodies[i], 1.0)
	var over := _trunk(_top, bodies[_top])[NECK]
	var che := Basis(foe.che)
	var side := signf((over - _trunk(i, foe)[HEAD]).dot(che.z))
	var skull := Basis(foe.head)
	# O queixo encolhe contra o peito e o rosto vira para longe de quem bate.
	skull = Basis(che.y, 0.34 * side * k) * Basis(che.z, 0.16 * k) * skull
	foe.head = skull.get_rotation_quaternion()
	foe.che = (Basis(che.y, -0.10 * side * k) * che).get_rotation_quaternion()
	_cover(foe, _trunk(i, foe), _build[i].u, 0.86 * k)
	bodies[i] = foe


## A mesma defesa cobre o rosto no impacto e ao segurar a guarda por baixo.
func _cover(foe: Stance, theirs: PackedVector3Array, u: float, cover: float) -> void:
	var skull := Basis(foe.head)
	for k in 2:
		var kz := 1.0 if k == 0 else -1.0
		var guard := theirs[HEAD] + skull * Vector3(0.52, 0.05, 0.38 * kz) * u
		foe.hand[k] = _around(theirs[SH + k], foe.hand[k], guard, cover)
		foe.elbow[k] = foe.elbow[k].normalized().lerp(Basis(foe.che) * Vector3(0.5, -0.8, 0.45 * kz), cover)
		foe.open[k] = lerpf(foe.open[k], 0.25, cover)
