extends "res://scripts/ui/fight2d/mat_3d.gd"
## Clinch em volume. O mesmo encaixe da luta de chão (`mat_3d.gd`), de pé: a transmissão diz quem manda, a pegada, a
## grade e o golpe; daqui saem os dois corpos com peito no peito, a cabeça de cada um do lado certo da do outro, cada
## mão na pele de quem ela segura e os pés de quem empurra atrás do peso.
## As pegadas: esgrima dividida (um braço por dentro e um por fora), cinturada, nuca com as duas mãos (thai), colar
## simples com controle do braço, cabeça e braço, e as duas prensas da grade. Quem manda troca de uma para outra na
## disputa, uma mão de cada vez. Joelhada, cotovelada e soco curto saem da pegada: a mão que bate larga, a outra puxa.
## Só mexe na pose mostrada; os pontos vão na fita e a reprise os repete.

const Steps := preload("res://scripts/ui/fight2d/clinch_steps_3d.gd")
const Sheets := preload("res://scripts/ui/fight2d/clinch_positions.gd")
const Stuff := preload("res://scripts/ui/fight2d/stuff_positions.gd")
## A defesa de queda começa quando quem entra já alcança o outro, e larga a tempo de os dois voltarem para a base.
const SHOT_IN := 0.13
const SHOT_OUT := 0.88
## Lances em que os dois continuam agarrados.
const TIED: Array[String] = ["", "clinch", "golpe", "pausa", "move", "estudo", "finta"]
const IN_S := 0.34
const OUT_S := 0.24
## Quanto a dupla gira devagar no centro do octógono, em radianos.
const WANDER := 0.30
const ARMS_LENGTH := 3.3
## Altura do tornozelo com a sola na lona e o quanto a dupla aprende por segundo onde os dois corpos cabem.
const ANKLE := Sheets.ANKLE
const FIT := 3.2
## Do centro do joelho até a ponta que bate, e o quanto os dois se aproximam, em U, para a joelhada chegar.
const KNEE := 0.20
const KNEE_STEP := 0.85
const HIPS_IN := 0.80

var _steps: Array[Steps] = [Steps.new(), Steps.new()]
var _nape := -1
var _name := ""
## A defesa de queda em curso, vazia na pegada comum.
var _shot := ""
## Para fotos e testes: prende a pegada com este nome.
var pin := ""
var _cage := 0.0
## O espaço que os dois corpos pedem além da ficha: cada um tem a sua grossura, e as mãos só fecham se o tronco já
## estiver no lugar em que vai ficar.
var _wrap: Array = [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
var _room: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func clear() -> void:
	super()
	for sole in _steps:
		sole.clear()
	_room = [Vector3.ZERO, Vector3.ZERO]
	_name = ""
	_nape = -1
	_shot = ""
	_cage = 0.0


func _mirror() -> float:
	return -1.0 if _flip else 1.0


## Em pé a sola pousa inteira: a altura mínima é a da lona, e não a do pé deitado.
func _leg(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	if b.kneel[s] > 0.0:
		return super(i, s, b, p)
	return _stand_leg(i, s, b, p, ANKLE)


## De pé a pose da transmissão já está no lugar e na direção certos: só mistura.
func over(i: int, goal: PackedVector3Array) -> PackedVector3Array:
	if weight <= 0.0 or (shown[i] as PackedVector3Array).is_empty():
		return goal
	var out := LooseBody.blend(goal, shown[i], smoothstep(0.0, 1.0, weight))
	if _shot != "":
		_kneel_down(i, out)
	return out


## Entre a transmissão e a defesa de queda, o joelho que desce para na lona e o calcanhar fica acima dos dedos. Ele já sobe
## com o joelho a um palmo da lona: a separação dos corpos, que vem depois, pode pousar o joelho neste mesmo quadro.
func _kneel_down(i: int, p: PackedVector3Array) -> void:
	var m := _build[i]
	for s in 2:
		var down := 1.0 - smoothstep(0.44, 0.75, p[KN + s].y / m.u)
		if down <= 0.0:
			continue
		p[KN + s].y = maxf(p[KN + s].y, 0.30 * m.u)
		var way := p[AN + s].direction_to(p[TO + s])
		if way.slide(Vector3.UP).normalized().dot((p[KN + s] - p[AN + s]).slide(Vector3.UP).normalized()) < 0.2 or p[AN + s].y >= 0.38 * m.u:
			continue
		var tip := lerpf(p[TO + s].y, 0.04 * m.u, down)
		p[AN + s] = _on_mat(p[KN + s], p[AN + s], m.leg[1], lerpf(p[AN + s].y, 0.38 * m.u, down))
		p[TO + s] = _on_mat(p[AN + s], p[AN + s] + way, 0.55 * m.u, tip)


## A ficha da pegada ou da defesa de queda em curso.
func _page() -> Dictionary:
	var t := _legs_of(_top)
	var b := _legs_of(1 - _top)
	return Stuff.sheet(_name, t, b) if _shot != "" else Sheets.sheet(_name, t, b)


## O eixo da ficha aponta de quem conduz para quem defende. Quando
## trocam de função, o eixo vira na hora para cada corpo ficar do seu
## lado. A pressão antiga da grade não pode puxá-los ao painel oposto.
func _lead_by(i: int) -> void:
	if _top != i and _now[0] != null:
		_yaw = wrapf(_yaw + PI, -PI, PI)
		_flat_yaw = wrapf(_flat_yaw + PI, -PI, PI)
		_cage = 0.0
	_top = i


## A queda que não entra, passo a passo: a entrada, a defesa e a saída.
func _stuffed(brain: FightStage2D, act: Dictionary, p: float) -> void:
	var data: Dictionary = act.get("b", {})
	var a := int(act.side)
	var fence := _cage > 0.0 or bool(brain.st.get("cage", false)) and not brain.ring
	if _shot == "" or brain._act_n != _act_n:
		_shot = Stuff.plan(String(data.get("how", "")), String(FightStage2D.TD_KIND.get(String(data.get("td", "")), "")), fence and (brain._cage_side > 0.0) == (a == 0))
		if _name == "":
			# A perna atacada é a da frente de quem defende.
			_flip = (brain.rigs[1 - a] as Rig2D).southpaw
			_g = "clinch"
			_salt = brain._act_n
			_u = 1.0
			_now = [null, null]
		_lead_by(a)
		if _now[0] == null:
			_yaw = _way_to(brain)
			_flat_yaw = _yaw
	_act_n = brain._act_n
	var next: Array = Stuff.PLAN[_shot][0]
	for row: Array in Stuff.PLAN[_shot]:
		if p >= float(row[0]):
			next = row
	if String(next[1]) != _name:
		_name = String(next[1])
		if _now[0] != null:
			_from = _now.duplicate()
			_u = 0.0
		_span = float(next[2]) * lerpf(1.0, 1.25, _tired(brain, a))
	_hold = 0.6


## Um quadro. Devolve sem fazer nada quando os dois não estão agarrados em pé.
func step(brain: FightStage2D, figs: Array) -> void:
	var state := brain.st
	var act := brain._act
	var type := String(act.get("type", ""))
	var p := float(act.get("p", 0.0))
	var t := brain._time
	var dt := clampf(t - _clock, 0.0, 0.1) if _clock >= 0.0 else 0.0
	_clock = t
	_quick = Vector2i(-1, -1)
	var tied := String(state.get("pos", "solto")) == "clinch"
	var want := tied and type in TIED and not brain._ended and not brain._between and not brain.boxing and not AppSettings.reduce_motion
	var shot := type == "queda" and not bool((act.get("b", {}) as Dictionary).get("ok", false)) and int(act.get("side", -1)) in [0, 1]
	if shot and not brain._ended and not brain._between and not brain.boxing and not AppSettings.reduce_motion:
		# Vinda da pegada a defesa emenda; de longe ela espera o passo de entrada fechar a distância.
		want = p < SHOT_OUT and (_name != "" or p > SHOT_IN)
	elif _shot != "" and not (tied and want):
		want = false
	if want and not shot and _name == "" and pin == "" and type in ["clinch", ""]:
		# A entrada: primeiro os passos da transmissão, que fecham a distância; a pegada começa quando os braços alcançam.
		var apart: float = absf((brain.rigs[0] as Rig2D).px - (brain.rigs[1] as Rig2D).px)
		want = apart < ARMS_LENGTH * (float((brain.rigs[0] as Rig2D).height_k) + float((brain.rigs[1] as Rig2D).height_k)) * 0.5 or type == "clinch" and p > 0.62
	if AppSettings.reduce_motion or brain.boxing or not want and weight <= 0.0:
		if _name != "":
			clear()
		weight = 0.0
		live = false
		busy = false
		return
	busy = true
	for i in 2:
		_measure(i, figs[i])
	var owner := brain._plum if brain._plum >= 0 else brain._tie_owner
	if owner not in [0, 1]:
		owner = 0 if brain._forearms[0] <= brain._forearms[1] else 1
	var grip := "nuca" if brain._plum >= 0 else String(brain._grip)
	var beat: Dictionary = act.get("b", {})
	if grip != "nuca" or shot:
		_nape = -1
	elif beat.has("plum_side"):
		_nape = int(beat.plum_side)
	var foe: Rig2D = brain.rigs[1 - owner]
	var me: Rig2D = brain.rigs[owner]
	# Na grade quem está de costas para a tela é o preso, mande quem mandar.
	var wall := 0.0
	if shot:
		me = brain.rigs[int(act.side)]
		foe = brain.rigs[1 - int(act.side)]
		if bool(state.get("cage", false)) and not brain.ring and (brain._cage_side > 0.0) == (int(act.side) == 0):
			wall = brain._wall_load(foe)
	elif bool(state.get("cage", false)) and not brain.ring:
		var pinned_side := 1 if brain._cage_side > 0.0 else 0
		wall = brain._wall_load(brain.rigs[pinned_side])
		if wall > 0.35 and pinned_side == owner:
			owner = 1 - owner
			me = brain.rigs[owner]
			foe = brain.rigs[1 - owner]
	_cage = move_toward(_cage, 1.0 if wall > 0.35 else 0.0, dt * 2.2)
	if want and shot:
		_stuffed(brain, act, p)
	elif want:
		_hold_on(brain, owner, grip, wall > 0.35, type)
	_place_pair(brain, me, foe, t, dt)
	_u = minf(1.0, _u + dt / maxf(0.01, _span))
	if _u >= 1.0:
		_hold -= dt
	_wrestle(brain, act, type, p, t, dt)
	live = want
	weight = move_toward(weight, 1.0 if want else 0.0, dt / (IN_S if want else OUT_S))


## Que pegada mostrar agora, e quando trocar.
func _hold_on(brain: FightStage2D, owner: int, grip: String, wall: bool, type: String) -> void:
	var fresh := brain._act_n != _act_n
	_shot = ""
	var rig: Rig2D = brain.rigs[owner]
	var list: Array = Sheets.options(grip, wall, rig.family(), (brain.rigs[1 - owner] as Rig2D).family())
	if type == "clinch" and bool((brain._act.get("b", {}) as Dictionary).get("head_inside", false)):
		list = ["grade_cabeca" if wall else "cintura"]
	# As duas mãos na nuca foram conquistadas pelo jogador. Conservar o
	# encaixe até a mecânica soltar, inclusive quando a grade está atrás.
	if _nape == owner:
		list = ["nuca"]
	elif grip == "esgrima":
		list = ["grade_dupla" if wall else "dividida"]
	elif type == "golpe" and wall:
		# Com as mãos trancadas atrás das coxas não se bate: ele sobe para a prensa antes.
		list.erase("grade_perna")
	if pin != "":
		list = [pin]
	if _name == "":
		_top = owner
		_g = "clinch"
		_salt = brain._act_n
		_flip = brain._hash01(_salt, 5) < 0.5
		_name = list[int(brain._hash01(_salt, 13) * list.size()) % list.size()]
		_yaw = _way_to(brain)
		_flat_yaw = _yaw
		_u = 1.0
		_hold = 2.2
		_now = [null, null]
	elif owner != _top or _name not in list or fresh and type == "clinch" or _hold <= 0.0 and type in ["", "pausa", "move", "estudo"]:
		var next := _name
		if _name not in list or list.size() > 1:
			var able := list.filter(func(n: String) -> bool: return n != _name)
			next = able[int(brain._hash01(_beat + _salt, 13) * able.size()) % able.size()]
		if owner != _top or next != _name or fresh and type == "clinch":
			_beat += 1
			_lead_by(owner)
			if next == _name:
				# Mesma pegada: os braços trocam de lado, o de fora entra.
				_flip = not _flip
			_name = next
			if _now[0] != null:
				_from = _now.duplicate()
				_u = 0.0
			_span = lerpf(0.42, 0.72, brain._hash01(_beat + _salt, 23)) * (1.0 + 0.4 * _tired(brain, owner))
		_hold = lerpf(1.7, 4.2, brain._hash01(_beat + _salt, 37))
	_act_n = brain._act_n


func _way_to(brain: FightStage2D) -> float:
	return 0.0 if (brain.rigs[1 - _top] as Rig2D).px >= (brain.rigs[_top] as Rig2D).px else PI


## Onde a dupla está na lona e para que lado: no centro ela roda devagar; na grade as costas do preso ficam na tela.
func _place_pair(brain: FightStage2D, me: Rig2D, foe: Rig2D, t: float, dt: float) -> void:
	var goal := _way_to(brain)
	var wander := WANDER * (0.6 * sin(t * 0.31 + float(_salt)) + 0.4 * sin(t * 0.73 + 1.7)) * (1.0 - _cage)
	# O atleta gira a dupla com o braço por dentro. O sinal vem do comando
	# registrado na fita. Na grade a amplitude é menor para respeitar a tela.
	var beat: Dictionary = brain._act.get("b", {})
	var pivot := clampf(float(beat.get("tie_turn", 0.0)), -1.0, 1.0)
	var phase := float(brain._act.get("p", 0.0))
	var twist := pivot * sin(PI * phase) ** 2 * lerpf(0.54, 0.27, _cage)
	_flat_yaw = goal + wander + twist
	var turn := wrapf(_flat_yaw - _yaw, -PI, PI)
	_yaw = wrapf(_yaw + clampf(turn, -2.6 * dt, 2.6 * dt), -PI, PI)
	var z := 0.0
	for r: Rig2D in [me, foe]:
		z += (float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0))) * 0.5
	var spot := Vector3((me.px + foe.px) * 0.5, 0.0, z)
	if _cage > 0.0:
		# A lombar de quem está preso encosta na tela.
		var out := signf(cos(goal))
		var back := brain.bounds + 0.5 - 0.66 * _build[1 - _top].u
		var sheet := _page()
		spot.x = lerpf(spot.x, out * back - out * float(sheet.B.hip.x) * _mean(), smoothstep(0.0, 1.0, _cage))
	if weight <= 0.0 or _now[0] == null:
		_at = spot
	_at = _at.lerp(spot, 1.0 - exp(-dt * 9.0)) if weight > 0.0 else spot


func _mean() -> float:
	return (_build[0].u + _build[1].u) * 0.5


## Comprimento da perna e do tronco de um atleta, nas unidades da ficha.
func _legs_of(i: int) -> Vector2:
	var k := _mean()
	return Vector2((_build[i].leg[0] + _build[i].leg[1]) / k, _build[i].trunk / k)


## O que nunca para na pegada: o peso que vai e volta, o puxão de quem manda e a resposta do outro.
func _work(brain: FightStage2D, t: float, dt: float) -> Array:
	var out := [[], []]
	var grip := "nuca" if _name in ["nuca", "colar"] else ("grade" if _name.begins_with("grade") else "cintura")
	var turn := Basis(Vector3.UP, _yaw)
	for i in 2:
		var u := _build[i].u
		var above := i == _top
		var s := 2.1 * float(i) + 0.7
		var spent := float(brain._forearms[i])
		var fresh := 1.0 - 0.45 * _tired(brain, i)
		var heave := _breathe(i, float((brain.rigs[i] as Rig2D).winded), dt)
		var wave := FightStage2D._tie_cycle(t, grip, not above, spent)
		var ahead := 1.0 if above else -1.0
		var edge := brain._tie_edge if above else -brain._tie_edge
		# Quem manda avança com a perna de trás e quem resiste devolve o quadril, com atraso.
		var push := (wave.x * 0.10 + wave.y * 0.16) * ahead * (0.8 + 0.4 * edge)
		var hip := Vector3(push + _wave(t * 0.7, s) * 0.05 * fresh, 0.05 * _wave(t * 0.8, s + 5.0) - 0.07 * wave.x, _wave(t * 0.5, s + 9.0) * 0.09 * fresh) * u
		var sway := Vector3((wave.z * 0.13 + _wave(t * 0.6, s + 3.0) * 0.07) * (1.0 if above else -0.8) * _mirror(), _wave(t * 0.7, s + 6.0) * 0.045, _wave(t * 0.9, s + 8.0) * 0.04 + heave.x * 1.6)
		if above and grip == "nuca":
			sway.z += 0.10 * wave.y
		elif not above and grip == "nuca":
			# O puxão na nuca quebra a postura de quem está preso.
			sway.z -= 0.17 * wave.y
			hip.y -= 0.10 * u * wave.y
		if grip == "grade":
			# A prensa vem em ondas: de tempos em tempos ele firma o pé de trás e entra com tudo, e as costas do
			# outro batem na tela um instante depois.
			var surge := _shove(t - (0.0 if above else 0.07), 4.7, 0.2) * fresh
			hip += Vector3(0.15 if above else 0.05, -0.10 if above else 0.03, 0.0) * u * surge
			sway.z += (0.10 if above else -0.09) * surge
		var head := Vector3(_wave(t * 1.1, s + 1.0) * 0.09, 0.0, _wave(t * 1.2, s + 4.0) * 0.07 + 0.78 * (heave.y - heave.x))
		# A mão solta e pega de novo de vez em quando, nunca as duas juntas.
		var regrip := Vector2(_shove(t, 3.1, s), _shove(t, 4.3, s + 0.41)) * fresh * (0.55 if above else 0.85)
		# O rival começa pelo apoio e pela testa. A mão vem por dentro
		# antes de saber se o jogador vai defender ou se a queda entra.
		if brain.direct_side() == 1 - i and brain._direct.get("pos") == "clinch" and brain._act.is_empty() and brain._queue.is_empty() and not brain.in_replay():
			var intent := String(brain._direct.get("preparing", ""))
			var load := 1.0 - smoothstep(0.04, 0.52, float(brain._direct.get("winds", 0.0)))
			if intent in ["trip", "queda", "corpo"]:
				hip += Vector3(ahead * 0.09, -0.29, 0.08 * _mirror()) * u * load
				sway.z -= 0.12 * load
			elif intent in ["esgrima", "dominar", "nuca"]:
				head.x += _mirror() * 0.21 * load
				sway.x += _mirror() * 0.12 * load
				regrip.x = maxf(regrip.x, load)
			elif intent == "soltar":
				hip.x -= ahead * 0.17 * u * load
				sway.z += 0.08 * load
		if _shot.is_empty() and _nape < 0:
			var pull := brain._inside_arm(i)
			var resist := brain._inside_arm(1 - i)
			# A pressão do braço nasce na base e volta pelo peito do outro.
			var twist := _mirror() * (0.13 * pull.x - 0.16 * pull.y - 0.11 * pull.z + 0.11 * resist.z)
			hip.x += ahead * u * (0.10 * pull.y - 0.09 * pull.x + 0.09 * resist.z)
			hip.y -= u * (0.11 * pull.x + 0.07 * resist.z)
			sway.x += twist
			sway.z += 0.07 * pull.y - 0.08 * resist.z
			head.x -= 0.64 * twist
		regrip.y *= 1.0 - smoothstep(0.0, 0.3, regrip.x)
		out[i] = [hip + turn.transposed() * _room[i], sway, head, regrip]
	return out


func _wrestle(brain: FightStage2D, act: Dictionary, type: String, p: float, t: float, dt: float) -> void:
	var sheet := _page()
	var nudge := _work(brain, t, dt)
	var blow := _short(brain, act, type, p)
	if not blow.is_empty():
		for row: Array in nudge:
			row[3] *= 0.0
	var aim := _place(sheet, nudge)
	var bodies: Array = [aim[0], aim[1]]
	if _u < 1.0 and _from[0] != null:
		for i in 2:
			bodies[i] = (_from[i] as Stance).toward(aim[i], _u, _build[i].u)
		if _name == "colar" and brain._grip == "grade" and not brain.ring and bool(brain.st.get("cage", false)):
			# Na ida à grade, a mão que sobe à nuca contorna a frente
			# do ombro antes de fechar o colar. As duas pegadas ficam iguais.
			var hand := 1 if _flip else 0
			var lead: Stance = bodies[_top]
			var arc := sin(PI * _u)
			lead.hand[hand] -= Basis(Vector3.UP, _yaw).x * (0.28 * _build[_top].u * arc * arc)
	if _shot.is_empty():
		_work_hands(brain, bodies)
	_now = [bodies[0], bodies[1]]
	_hugs(sheet, bodies, dt)
	if not blow.is_empty():
		bodies = _hit_short(blow, bodies)
	if brain._act_n != _eased:
		_eased = brain._act_n
		_ease = _last.duplicate()
		_ease_age = 0.0
	_ease_age += dt
	if _ease[0] != null and _ease_age < EASE_S:
		for i in 2:
			bodies[i] = (_ease[i] as Stance).mixed(bodies[i], smoothstep(0.0, 1.0, _ease_age / EASE_S))
	_last = [bodies[0], bodies[1]]
	for i in 2:
		shown[i] = _bones(i, bodies[i], blow if int(blow.get("side", -1)) == i else {})
		var b: Stance = bodies[i]
		gaze[i] = Basis(b.head).x
		if _shot.is_empty():
			# Manter o queixo baixo. A inclinação do tronco de quem
			# puxa a nuca não deve levar o olhar para o teto.
			var look := gaze[i]
			var level := -0.16 if _name != "nuca" else -0.28
			var hold := 1.0 if blow.is_empty() or int(blow.side) == i else 0.34
			look.y = lerpf(look.y, minf(level, look.y), hold)
			gaze[i] = look.normalized()
		spine[i] = [Basis(b.pel).y, Basis(b.che).y]
		open[i] = Vector2(b.open[0], b.open[1])
	for i in 2:
		_calm[i] = brake(_calm[i], shown[i], dt, _build[i].u, quick(i))
		shown[i] = (_calm[i] as PackedVector3Array).duplicate()
	_solid.hauled = not _shot.is_empty()
	_solid.knee = Vector2i(int(blow.get("side", -1)), int(blow.get("limb", 0)))
	_solid.knee_in = float(blow.get("bend_w", 0.0)) if bool(blow.get("leg", false)) and bool(blow.get("hit", false)) else 0.0
	_solid.part(shown, PackedFloat32Array([_build[0].u, _build[1].u]), gaze, spine, [Vector2.ZERO, Vector2.ZERO], dt, Vector2i(_quick.x, _quick.y % 2))
	if _solid.knee_in > 0.0:
		_hips_in(blow)
	_shoulders(dt)
	# Primeiro acertar a distância das costas à tela. A correção de
	# pressão da dupla não pode arrastar as duas solas pela lona.
	if not brain.ring and _shot.is_empty() and weight > .40:
		_fit_panels(brain.bounds + .50, 24 if brain._circle else brain.cage_sides)
	for i in 2:
		var p_now: PackedVector3Array = shown[i]
		if _shot.is_empty() and weight > 0.40:
			var lifting := bool(blow.get("leg", false)) and i == int(blow.side) and float(blow.bend_w) > 0.001
			_steps[i].plant(p_now, _build[i].leg, _build[i].u, dt, int(blow.limb) if lifting else -1)
		else:
			_steps[i].clear()
			for s in 2:
				if p_now[TO + s].y < 0.16 * _build[i].u:
					p_now[TO + s].y = 0.0
		_room[i] = (_room[i] + _solid._shift[i].slide(Vector3.UP) * minf(1.0, FIT * dt)).limit_length(0.35 * _build[i].u)
	if not brain.ring:
		_fit_panels(brain.bounds + 0.50, 24 if brain._circle else brain.cage_sides)
	# Quem segura alguém não trava o cotovelo: no fim do alcance a mão cede meio dedo.
	for i in 2:
		var p_now: PackedVector3Array = shown[i]
		for s in 2:
			var upper := p_now[SH + s].distance_to(p_now[EL + s])
			var fore := p_now[EL + s].distance_to(p_now[WR + s])
			var far := p_now[WR + s] - p_now[SH + s]
			var ratio := far.length() / maxf(0.001, upper + fore)
			if ratio > 0.95 and not (i == int(blow.get("side", -1)) and s == int(blow.get("limb", -1)) % 2 and not bool(blow.get("leg", false))):
				var got := _bend(p_now[SH + s], p_now[SH + s] + far * (0.95 + 0.025 * (1.0 - exp((0.95 - ratio) / 0.025))) / ratio, p_now[EL + s] - p_now[SH + s], upper, fore, minf(LooseBody.RADIUS[EL] * _build[i].u, p_now[EL + s].y))
				p_now[EL + s] = got[0]
				p_now[WR + s] = got[1]


## O outro braço conserva o contato. Retira o cotovelo, passa a palma
## sob o bíceps, ganha a axila e recolhe junto às próprias costelas.
func _work_hands(brain: FightStage2D, bodies: Array) -> void:
	if _nape in [0, 1]:
		if _nape != _top:
			# Quem está prensado ainda pode puxar a nuca. Conservar a
			# posição de costas para a tela até a inversão de fato.
			var pinned: Stance = bodies[_nape]
			var rival: Stance = bodies[_top]
			var grip := smoothstep(0.0, 0.70, _u)
			rival.che = (Basis(Basis(rival.che).z, -0.18 * grip) * Basis(rival.che)).get_rotation_quaternion()
			_nape_hold(pinned, rival, _top, grip)
		return
	for i in 2:
		var phase := brain._inside_arm(i)
		if phase.length_squared() < 0.0001:
			continue
		var me: Stance = bodies[i]
		var foe: Stance = bodies[1 - i]
		var s := 1 if _flip else 0
		var u := _build[i].u
		var chest := Basis(me.che)
		var out := chest.z * _mirror()
		var theirs := _trunk(1 - i, foe)
		var seam := theirs[SH + 1 - s]
		var dip := me.hand[s] - (chest.x * 0.65 + Vector3.UP * 0.38) * u
		var thread := seam + (out * 0.06 - Vector3.UP * 0.65 - chest.x * 0.20) * u
		var draw := seam + (chest.x * 0.32 - Vector3.UP * 0.34 - out * 0.16) * u
		var work := clampf(phase.x + phase.y + phase.z, 0.0, 1.0)
		me.hand[s] = me.hand[s].lerp(dip, phase.x).lerp(thread, phase.y).lerp(draw, phase.z)
		me.elbow[s] = me.elbow[s].lerp(out * (0.5 + phase.x) + Vector3.DOWN * 0.82, work)
		me.open[s] = lerpf(me.open[s], 0.78 - phase.z * 0.46, work)


func _nape_hold(me: Stance, foe: Stance, d: int, w: float) -> void:
	var target := _trunk(d, foe)[HEAD]
	var head := Basis(foe.head)
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var hook := Vector3(-0.23, -0.25 - side * 0.09, -0.48 * side)
		me.hand[s] = me.hand[s].lerp(target + head * hook * _build[d].u, w)
		me.elbow[s] = me.elbow[s].lerp(Vector3.DOWN + Basis(me.che).z * side * 0.22, w)
		me.open[s] = lerpf(me.open[s], 0.32, w)


## O que a separação dos troncos devolveu, a bacia de quem dá a joelhada desconta: ela entra por baixo, o peito fica e a
## perna de apoio estende. Sem isso o joelho parava a um palmo do corpo.
func _hips_in(blow: Dictionary) -> void:
	var a := int(blow.side)
	var d := 1 - a
	var s := int(blow.limb)
	var m := _build[a]
	var u := m.u
	var p: PackedVector3Array = shown[a]
	var foe: PackedVector3Array = shown[d]
	var zone := String(blow.zone)
	var spot := Geometry3D.get_closest_point_to_segment(p[KN + s], foe[HIP], foe[NECK])
	var girth := 0.55 * _build[d].u
	if zone == "head" and p[KN + s].distance_to(foe[HEAD]) < 1.3 * u:
		spot = foe[HEAD]
		girth = 0.42 * _build[d].u
	elif zone in ["leg", "legs"]:
		girth = 0.30 * _build[d].u
		var one := Geometry3D.get_closest_point_to_segment(p[KN + s], foe[HP], foe[KN])
		var two := Geometry3D.get_closest_point_to_segment(p[KN + s], foe[HP + 1], foe[KN + 1])
		spot = one if one.distance_squared_to(p[KN + s]) < two.distance_squared_to(p[KN + s]) else two
	var at := float(blow.at)
	var now := float(blow.p)
	var k := smoothstep(at * 0.55, at, now) * (1.0 - smoothstep(at + 0.05, at + 0.34, now))
	var off := spot - p[KN + s]
	var lack := off.length() - girth - (KNEE - 0.02) * u
	if k <= 0.0 or lack <= 0.0:
		return
	var step := (off.normalized() * Vector3(1.0, 0.4, 1.0)) * minf(lack, HIPS_IN * u) * k
	var brace := 1 - s
	var trunk := p[HIP].distance_to(p[NECK])
	for n: int in [HIP, HP, HP + 1, KN + s, AN + s, TO + s]:
		p[n] += step
	var neck := p[HIP] + p[HIP].direction_to(p[NECK]) * trunk
	var drop := neck - p[NECK]
	for n: int in [NECK, HEAD, SH, SH + 1]:
		p[n] += drop
	for n in 2:
		var bent := _bend(p[SH + n], p[WR + n], p[EL + n] - p[SH + n].lerp(p[WR + n], 0.5), m.arm[0], m.arm[1], 0.0)
		p[EL + n] = bent[0]
		p[WR + n] = bent[1]
	var leg := _bend(p[HP + brace], p[AN + brace], p[KN + brace] - p[HP + brace].lerp(p[AN + brace], 0.5), m.leg[0], m.leg[1], 0.0)
	var slid: Vector3 = (leg[1] as Vector3) - p[AN + brace]
	p[KN + brace] = leg[0]
	p[AN + brace] = leg[1]
	p[TO + brace] += slid
	shown[a] = p
	spine[a] = [(spine[a][0] as Vector3).slerp(p[HIP].direction_to(p[NECK]), 0.6 * k), spine[a][1]]


## O golpe curto: de que lado, com que arma e onde pega. Vazio fora do golpe.
func _short(brain: FightStage2D, act: Dictionary, type: String, p: float) -> Dictionary:
	var side := int(act.get("side", -1))
	if type != "golpe" or side not in [0, 1]:
		return {}
	var b: Dictionary = act.get("b", {})
	var k := String(b.get("k", ""))
	if not FightStage2D.CONTACT.has(k):
		return {}
	var code := String(FightStage2D.CONTACT[k][0])
	var r: Rig2D = brain.rigs[side]
	var near := (r.rear() if code.begins_with("R") else r.lead()) == "n"
	var ahead := signf(cos(_yaw)) * (1.0 if side == _top else -1.0)
	var limb := 0 if near == (ahead > 0.0) else 1
	var tool := code.right(1)
	var knee := tool in ["k", "l"]
	_quick = Vector2i(side, (FREE + limb + (2 if knee else 0)) if tool != "a" else limb)
	return {"side": side, "p": p, "at": FightStage2D._contact_time(k), "k": k, "leg": knee, "limb": limb, "elbow": tool == "e", "hit": bool(b.get("hit", true)),
		"block": not bool(b.get("hit", true)) and String(b.get("def", "")) in ["block", "cover", "parry"],
		"inside": bool(b.get("inside", false)), "plum": _nape == side,
		"zone": String(b.get("z", "head")), "dmg": clampf(float(b.get("dmg", 0.5)), 0.0, 1.2), "rise": k.begins_with("uppercut") or k in ["cotovelada_ascendente", "cotovelada_subida"],
		"wide": k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand") or k in ["joelhada_curva", "joelhada_lateral", "joelhada_diagonal"],
		"drop": k in ["cotovelada_corte", "cotovelada_diagonal", "cotovelada_recuo"]}


## A mão que passa para as costas ou para a nuca do outro dobra o punho e deita a palma ali, em vez de seguir reta
## para fora do corpo dele.
func touch(i: int) -> PackedVector3Array:
	var out := _solid.touch[i].duplicate()
	for s in 2:
		var way: Vector3 = _wrap[i][s]
		var w := out[s].length()
		if w > 0.02 and way.length() > 0.05:
			out[s] = out[s].normalized().lerp(way.normalized(), 0.75 * minf(1.0, way.length())).normalized() * w
	return out


## Para onde sai a pele das costas em cada mão que abraça; zero nas outras.
func _hugs(sheet: Dictionary, bodies: Array, dt: float) -> void:
	for i in 2:
		var spec: Dictionary = sheet.T if i == _top else sheet.B
		var foe: Stance = bodies[1 - i]
		for s in 2:
			var ask: Array = spec.arm[(1 - s) if _mirror() < 0.0 else s]
			var to := Vector3.ZERO
			if ask[0] is Array and String(ask[0][0]) in ["F.che", "F.pel", "F.head"]:
				var off: Vector3 = ask[0][1]
				var head := String(ask[0][0]) == "F.head"
				if off.x < (0.0 if head else -0.2):
					to = Basis(foe.head if head else foe.che) * Vector3(-1.0, 0.0, off.z * (0.9 if head else 0.5) * _mirror()).normalized()
			_wrap[i][s] = (_wrap[i][s] as Vector3).lerp(to, 1.0 - exp(-dt * 8.0))


## A joelhada, a cotovelada e o soco curto. O pé de apoio empurra, o quadril entra, a mão que segura puxa o alvo contra
## o golpe e tudo volta para a pegada.
func _hit_short(blow: Dictionary, bodies: Array) -> Array:
	var a := int(blow.side)
	var d := 1 - a
	var me := (bodies[a] as Stance).mixed(bodies[a], 1.0)
	var foe := (bodies[d] as Stance).mixed(bodies[d], 1.0)
	var ma := _build[a]
	var md := _build[d]
	var p := float(blow.p)
	var at := float(blow.at)
	var s := int(blow.limb)
	var zl := 1.0 if s == 0 else -1.0
	var hurt := lerpf(0.68, 1.25, float(blow.dmg))
	# Armar, descarregar e recolher.
	var load := smoothstep(0.0, at * 0.46, p) * (1.0 - smoothstep(at * 0.50, at, p))
	var drive := smoothstep(at * 0.40, at, p) * (1.0 - smoothstep(at + 0.07, minf(0.96, at + 0.42), p))
	var back := smoothstep(at + 0.05, 0.97, p)
	var ahead := Basis(me.pel).x.slide(Vector3.UP).normalized()
	var out := ahead.cross(Vector3.UP) * zl
	var che := Basis(me.che)
	if blow.leg:
		# O quadril sai para trás para abrir caminho e volta com a coxa; o tronco deita um pouco para trás no impacto.
		me.hip += (-ahead * 0.30 * load + ahead * 0.34 * drive + Vector3.UP * 0.10 * drive - out * 0.13 * (load + drive)) * ma.u
		che = Basis(che.z, 0.10 * drive - 0.10 * load) * Basis(Vector3.UP, zl * (0.30 * drive - 0.16 * load)) * che
		me.pel = (Basis(Basis(me.pel).z, 0.24 * drive) * Basis(Vector3.UP, zl * 0.36 * drive) * Basis(me.pel)).get_rotation_quaternion()
		# A pegada puxa o alvo para o joelho.
		var bow := (0.10 * load + 0.17 * drive) * (1.0 if _top == a else 0.5)
		if blow.plum:
			# O antebraço puxa primeiro. O crânio acompanha o tronco
			# e as duas mãos seguem a nuca durante a subida do joelho.
			var tug := 0.7 * load + drive
			bow += 0.12 * tug
			foe.hip.y -= md.u * 0.14 * tug
			foe.head = (Basis(Basis(foe.head).z, -0.13 * tug) * Basis(foe.head)).get_rotation_quaternion()
		foe.che = (Basis(Basis(foe.che).z, -bow) * Basis(foe.che)).get_rotation_quaternion()
		foe.pel = (Basis(Basis(foe.pel).z, -bow * 0.5) * Basis(foe.pel)).get_rotation_quaternion()
	else:
		# O soco e o cotovelo nascem do pé do mesmo lado: o quadril gira antes do ombro.
		var swing := zl * (-0.38 * load + 0.62 * drive)
		che = Basis(Vector3.UP, swing) * Basis(che.z, 0.10 * load - 0.07 * drive) * che
		if blow.rise:
			che = Basis(che.z, -0.16 * load + 0.22 * drive) * che
			me.hip.y += (-0.24 * load + 0.10 * drive) * ma.u
		me.pel = (Basis(Vector3.UP, zl * (-0.14 * load + 0.40 * drive)) * Basis(me.pel)).get_rotation_quaternion()
		me.hip += (ahead * 0.10 * drive - out * 0.10 * load) * ma.u
	me.che = che.get_rotation_quaternion()
	var mine := _trunk(a, me)
	var theirs := _trunk(d, foe)
	if blow.plum and blow.leg:
		_nape_hold(me, foe, d, clampf(load + drive, 0.0, 1.0))
	elif blow.inside and not blow.leg:
		# O braço que não bate prende o bíceps oposto e puxa por
		# baixo da axila. Libera primeiro o ombro da mão de ataque.
		var lock := clampf(load + drive, 0.0, 1.0)
		var trap := theirs[SH + s] - (out * 0.12 + Vector3.UP * 0.47) * md.u
		me.hand[1 - s] = me.hand[1 - s].lerp(trap, lock)
		me.open[1 - s] = lerpf(me.open[1 - s], 0.37, lock)
		foe.elbow[s] = foe.elbow[s].lerp(-out * 0.94 + Vector3.UP * 0.30, 0.63 * lock)
	var spot := theirs[HEAD]
	var girth := 0.42 * md.u
	if blow.zone == "body":
		spot = theirs[NECK].lerp(theirs[HIP], 0.62 if blow.leg else 0.55)
		girth = 0.55 * md.u
	elif blow.zone in ["legs", "leg"] or blow.leg and String(blow.k).begins_with("joelhada_coxa"):
		var near := 0
		var hip := mine[HP + s]
		var one := _legs(d, foe)
		if hip.distance_squared_to(one[KN + 1]) < hip.distance_squared_to(one[KN]):
			near = 1
		spot = one[HP + near].lerp(one[KN + near], 0.62)
		girth = 0.34 * md.u
	elif blow.leg:
		# Joelho na cabeça só com ela baixa: a pegada puxa, e o que faltar vira peito.
		spot = theirs[HEAD] - Vector3.UP * 0.10 * md.u
	var o := mine[(HP if blow.leg else SH) + s]
	var line := (spot - o).normalized()
	if blow.leg and blow.hit:
		# A coxa tem o comprimento dela: o que falta até o alvo sai do quadril de quem bate, que entra, e do puxão no outro.
		var lack := clampf(o.distance_to(spot) - girth - (KNEE - 0.05) * ma.u - ma.leg[0], 0.0, KNEE_STEP * ma.u) * maxf(drive, smoothstep(at * 0.72, at, p) if p < at else 0.0)
		var enter := line.slide(Vector3.UP).normalized() * lack
		me.hip += enter * 0.62
		foe.hip -= enter * 0.38
		if blow.plum:
			for hand in 2:
				me.hand[hand] -= enter * 0.38
		o += enter * 0.62
		spot -= enter * 0.38
		line = (spot - o).normalized()
	if blow.block:
		# O escudo é o antebraço do mesmo lado do impacto. Sobe à
		# têmpora ou fecha a costela e amortece a pancada na guarda.
		var cover := smoothstep(at * 0.03, at * 0.64, p) * (1.0 - smoothstep(at + 0.14, 0.98, p))
		var give := smoothstep(at - 0.02, at + 0.07, p) * (1.0 - smoothstep(at + 0.07, 0.91, p))
		var guard := 1 - s
		var body: bool = blow.zone == "body"
		var shield := spot + (out * (0.30 if body else 0.40) - ahead * (0.58 if body else 0.47) + Vector3.UP * (0.36 if body else 0.02)) * md.u
		shield += ahead * 0.13 * give * md.u
		foe.hand[guard] = foe.hand[guard].lerp(shield, cover)
		foe.elbow[guard] = foe.elbow[guard].lerp(Vector3.DOWN + out * 0.12, cover)
		foe.open[guard] = lerpf(foe.open[guard], 0.05, cover)
		spot = shield - Vector3.UP * (0.38 if body else 0.12) * md.u
		girth = md.u * (0.19 if body else 0.25)
		line = (spot - o).normalized()
	elif not blow.hit:
		spot += (out * 0.50 + Vector3.UP * 0.12) * md.u
		line = (spot - o).normalized()
	if blow.leg:
		var goal := spot - line * (girth + KNEE * ma.u)
		# A coxa sobe de trás para a frente; nos golpes de fora ela abre antes e entra de lado.
		var rest := mine[HP + s] + (Vector3.DOWN * 1.0 - ahead * 0.62 + out * (0.30 if blow.wide else 0.05)).normalized() * ma.leg[0]
		var high := mine[HP + s] + ((goal - o).normalized() + (out * 0.55 if blow.wide else Vector3.ZERO) * (1.0 - drive)).normalized() * ma.leg[0]
		blow.bend = o + (rest - o).normalized().slerp((high - o).normalized(), smoothstep(0.0, 1.0, clampf((p - at * 0.34) / (at * 0.66), 0.0, 1.0))) * ma.leg[0] if p < at else high
		blow.bend_w = smoothstep(at * 0.10, at * 0.42, p) * (1.0 - smoothstep(at + 0.10, 0.90, p))
		# A canela dobra colada na coxa e só desce depois do impacto.
		blow.trail = (Vector3.DOWN * 0.90 - ahead * lerpf(0.80, 0.30, drive) + out * (0.55 * (1.0 - drive) if blow.wide else 0.05)).normalized()
		# O pé de apoio sobe na bola e fica embaixo do quadril.
		var brace := 1 - s
		me.toe[brace] = (me.toe[brace].normalized() + Vector3.DOWN * 0.42 * drive + out * -0.25 * drive).normalized()
		me.foot[brace] += Vector3.UP * 0.20 * drive * ma.u
	elif blow.elbow:
		var goal := spot - line * (girth + 0.10 * ma.u)
		var cock := o + (out * 0.85 + Vector3.UP * (0.42 if not blow.rise else -0.55) - ahead * 0.25).normalized() * ma.arm[0]
		if blow.drop:
			cock = o + (Vector3.UP * 0.95 + out * 0.42).normalized() * ma.arm[0]
		var swing_to := o + (goal - o).normalized() * ma.arm[0]
		blow.bend = o + (cock - o).normalized().slerp((swing_to - o).normalized(), smoothstep(0.0, 1.0, clampf((p - at * 0.42) / (at * 0.58), 0.0, 1.0))) * ma.arm[0] if p < at else swing_to
		blow.bend_w = smoothstep(0.02, at * 0.42, p) * (1.0 - smoothstep(at + 0.10, 0.92, p))
		# O antebraço fica dobrado, com o punho perto do próprio peito.
		blow.trail = (-out * 0.55 + Vector3.UP * (0.55 if blow.rise else 0.10) - ahead * 0.90).normalized()
		me.open[s] = lerpf(me.open[s], 0.06, float(blow.bend_w))
	else:
		var goal := spot - line * (girth + 0.36 * ma.u)
		var home := me.hand[s]
		var cock := o + (out * 0.45 + ahead * 0.35 + Vector3.DOWN * (1.10 if blow.rise else 0.30)).normalized() * 0.95 * ma.u
		var bow := cock.lerp(goal, 0.5) + (Vector3.DOWN * 0.35 if blow.rise else out * (0.80 if blow.wide else 0.30)) * ma.u
		var way: Vector3
		if p < at * 0.48:
			way = _around(o, home, cock, smoothstep(0.0, at * 0.48, p))
		elif p < at:
			var e := pow((p - at * 0.48) / (at * 0.52), 1.5)
			way = cock.lerp(bow, e).lerp(bow.lerp(goal, e), e)
		else:
			way = _around(o, goal, home, back)
		me.hand[s] = way
		var free := smoothstep(0.0, at * 0.35, p) * (1.0 - smoothstep(0.80, 1.0, p))
		me.elbow[s] = me.elbow[s].normalized().lerp((out * (0.95 if blow.wide else 0.45) + Vector3.DOWN * (0.25 if blow.wide else 0.9)).normalized(), free)
		me.open[s] = lerpf(me.open[s], 0.02, free)
	# --- Quem recebe. O golpe na cabeça a leva junto com o ombro; no corpo o tronco dobra em cima dele; na coxa o joelho cede.
	var knock := smoothstep(at - 0.012, at + 0.09, p) * (1.0 - smoothstep(at + 0.13, 0.95, p)) * hurt
	if not blow.hit:
		knock *= 0.10
	if blow.zone == "body":
		# A bacia foge para trás, a joelhada ainda levanta o corpo um instante, o peito fecha por cima e o rosto cai junto.
		var lift := sin(PI * clampf((p - at) / 0.16, 0.0, 1.0)) * hurt if blow.leg and blow.hit else 0.0
		foe.hip -= Basis(foe.pel).x.slide(Vector3.UP).normalized() * 0.50 * knock * md.u
		foe.hip.y += (0.13 * lift - 0.10 * knock) * md.u
		foe.che = (Basis(Basis(foe.che).z, -0.46 * knock) * Basis(Vector3.UP, -zl * 0.20 * knock) * Basis(foe.che)).get_rotation_quaternion()
		foe.head = (Basis(Basis(foe.head).z, -0.26 * knock) * Basis(foe.head)).get_rotation_quaternion()
	elif blow.zone == "head":
		var skull := Basis(foe.head)
		var axis := skull.y.cross(line)
		if axis.length() > 0.05:
			skull = Basis(axis.normalized(), 0.62 * knock) * Basis(skull.y, -zl * 0.66 * knock) * skull
			foe.head = skull.get_rotation_quaternion()
		# O pescoço puxa o ombro e o tronco cede para trás sobre a bacia: a pancada passa da cabeça para o corpo.
		var after := smoothstep(at + 0.02, at + 0.13, p) * (1.0 - smoothstep(at + 0.16, 0.97, p)) * hurt * (1.0 if blow.hit else 0.1)
		foe.che = (Basis(Basis(foe.che).z, 0.20 * after) * Basis(Vector3.UP, -zl * 0.26 * after) * Basis(foe.che)).get_rotation_quaternion()
		foe.hip -= Basis(foe.pel).x.slide(Vector3.UP).normalized() * 0.10 * after * md.u
		foe.hip.y -= 0.07 * after * md.u
	else:
		foe.hip += Vector3.DOWN * 0.26 * knock * md.u
		foe.che = (Basis(Basis(foe.che).z, -0.14 * knock) * Basis(foe.che)).get_rotation_quaternion()
	var result: Array = [null, null]
	result[a] = me
	result[d] = foe
	return result
