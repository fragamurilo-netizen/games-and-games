extends RefCounted
## Socorro no octógono depois do nocaute: o médico entra correndo pelo lado da cabeça de quem caiu, ajoelha, segura a
## cabeça e confere os olhos. Quem apagou volta aos poucos: mexe as pernas, leva a mão ao rosto, senta com a mão do médico
## nas costas e levanta quando o anúncio chega. Só imagem: nada aqui muda o resultado nem gasta sorteio da luta.

const RUN := 7.6
## Segundos entre o árbitro parar a luta e o médico passar pelo portão.
const CALL := 0.55
## Segundos ajoelhado antes de o atleta responder.
const CHECK := 1.0
const KNEEL := {"crouch": 0.0, "torso": 34.0, "head": 20.0, "nl_h": 84.0, "nl_k": 88.0, "fl_h": -6.0, "fl_k": 100.0,
	"na_s": 62.0, "na_e": 34.0, "fa_s": 46.0, "fa_e": 40.0, "sit": 0.0, "rot": 0.0}

var on := false
## 0 a 1: o quanto quem apagou já voltou a si, e o quanto já se senta.
var wake := 0.0
var rise := 0.0
var kneel := 0.0
var _speed := 0.0
var _there := 0.0
var _side := 1.0
var _told := 0


func reset() -> void:
	on = false
	wake = 0.0
	rise = 0.0
	kneel = 0.0
	_speed = 0.0
	_there = 0.0
	_told = 0


## Só o apagão chama o médico para dentro: cair de cara, de costas, duro ou largado na grade, e o estrangulamento até o fim.
static func called(method: String, kind: int, how: String) -> bool:
	return method == "KO" and kind != 4 or method == "FIN" and how in ["sleep", "break"]


func tick(st: FightStage2D, dt: float) -> void:
	if not st._ended or st._winner < 0 or st.boxed() or AppSettings.reduce_motion or not called(st._method, st._ko_kind, st._fin_how):
		if on:
			reset()
		return
	if st.tv_scenes():
		_cut_to(st, dt)
		return
	var doc: Rig2D = st.doctor
	var hurt: Rig2D = st.rigs[1 - st._winner]
	var since := st._end_t - st._stop_time() - CALL
	if since <= 0.0 or doc == null:
		return
	var j := hurt.joints(0.0, 0.0, 1.0)
	var head: Vector2 = j.head
	var hip: Vector2 = j.hip
	if not on:
		on = true
		_side = signf(head.x - hip.x) if absf(head.x - hip.x) > 0.7 else signf(hurt.px - (st.rigs[st._winner] as Rig2D).px + 0.001)
		doc.px = clampf(head.x + _side * 13.0, -st.bounds - 2.4, st.bounds + 2.4)
		if absf(doc.px - head.x) < 6.0:
			# Caiu junto da grade desse lado: ele vem por trás da cabeça, do outro portão.
			_side = -_side
			doc.px = _side * (st.bounds + 2.4)
		doc.dir = -_side
		doc.pose = st._relaxed(doc)
		doc.plant = true
		doc.reset_feet()
	var leaving := smoothstep(3.3, 3.9, st._ann)
	var spot := head.x + _side * lerpf(1.25, 1.7, rise)
	if leaving > 0.0:
		spot = _side * (st.bounds + 3.0)
	var gap := spot - doc.px
	var top := 3.2 if leaving > 0.0 else RUN
	var want := signf(gap) * minf(top, sqrt(2.0 * 26.0 * absf(gap)) * 0.86) if absf(gap) > 0.05 else 0.0
	_speed = move_toward(_speed, want, 34.0 * dt)
	var moved := clampf(_speed * dt, -absf(gap), absf(gap))
	var on_feet := kneel < 0.3
	if on_feet:
		doc.px += moved
	elif absf(gap) > 0.6:
		# Ajoelhado ele só acompanha a cabeça de perto; se o corpo rolou para longe, levanta e chega de novo.
		_there = 0.0
	else:
		doc.px += gap * (1.0 - exp(-3.0 * dt))
	if absf(gap) < 0.5 and leaving <= 0.0:
		_there += dt
	kneel = move_toward(kneel, 1.0 if _there > 0.05 and st._ann < 1.35 else 0.0, dt * 2.6)
	var asleep := 1.0 - smoothstep(1.2, 2.2, _there - CHECK)
	wake = maxf(wake, 1.0 - asleep) if _there > CHECK else wake
	rise = maxf(rise, smoothstep(3.4, 5.0, _there - CHECK))
	var face := -_side if leaving <= 0.0 else signf(spot - doc.px + 0.001 * _side)
	if not is_equal_approx(face, doc.dir):
		doc.dir = face
		doc.pose = Rig2D.swap_sides(doc.pose)
		doc.reset_feet()
	_pose(st, doc, hurt, dt, leaving)
	if on_feet and absf(_speed) > 2.6:
		doc.run_feet(_speed, dt)
	else:
		doc.step_feet(dt)
	if doc.plant != on_feet:
		doc.plant = on_feet
		if on_feet:
			doc.reset_feet()
	if _told == 0 and _there > 0.0:
		_told = 1
		st.event_shown.emit({"type": "socorro", "side": 1 - st._winner, "up": false})
	elif _told == 1 and (rise > 0.6 or st._ann > 1.8):
		_told = 2
		st.event_shown.emit({"type": "socorro", "side": 1 - st._winner, "up": true})


## Na transmissão com cortes ninguém entra correndo: a câmera corta e o médico já está ajoelhado (`tv_finish_3d.gd` põe
## os corpos). Ele sai de cena quando os dois se cumprimentam.
func _cut_to(st: FightStage2D, dt: float) -> void:
	if _told == 2 or not on and not st.tv_aid_on():
		return
	var doc: Rig2D = st.doctor
	var hurt: Rig2D = st.rigs[1 - st._winner]
	if doc == null:
		return
	if not on:
		on = true
		kneel = 1.0
		_told = 1
		_side = signf(hurt.px - (st.rigs[st._winner] as Rig2D).px + 0.001)
		doc.dir = -_side
		doc.plant = false
		st.event_shown.emit({"type": "socorro", "side": 1 - st._winner, "up": false})
	_there += dt
	doc.px = hurt.px + _side * 1.6
	doc.pose = KNEEL.duplicate()
	doc.blink = st._blink_at(doc)
	if st._after > 0.2 or st._ann >= 0.0:
		# De pé outra vez.
		on = false
		kneel = 0.0
		_told = 2
		hurt.ko = false
		doc.plant = true
		doc.reset_feet()
		st.event_shown.emit({"type": "socorro", "side": 1 - st._winner, "up": true})


func _pose(st: FightStage2D, doc: Rig2D, hurt: Rig2D, dt: float, leaving: float) -> void:
	var run := clampf(absf(_speed) / RUN, 0.0, 1.0) * (1.0 - kneel)
	var pace := cos(TAU * doc.run_phase)
	var p: Dictionary = st._relaxed(doc)
	p.merge({"torso": 6.0 + 18.0 * run, "head": -2.0 - 8.0 * run, "crouch": 0.06 + 0.1 * run,
		"na_s": 8.0 - 36.0 * pace * run, "na_e": lerpf(20.0, 80.0, run), "fa_s": 6.0 + 36.0 * pace * run, "fa_e": lerpf(20.0, 78.0, run)}, true)
	var k := smoothstep(0.0, 1.0, kneel)
	var look := sin(st._rt * 2.6)
	p = Rig2D.blend(p, KNEEL.merged({"head": 20.0 + 5.0 * look, "torso": 34.0 + 3.0 * look - 12.0 * rise}, true), k)
	doc.pose = Rig2D.blend(doc.pose, p, 1.0 - exp(-10.0 * dt))
	doc.blink = st._blink_at(doc)
	doc.gesture = 0.8 * k
	doc.talk = k * 0.5 * absf(sin(st._rt * 8.0)) * smoothstep(0.4, 1.0, _there)
	if leaving > 0.0:
		return
	var hold := smoothstep(0.55, 1.0, kneel)
	var who := {"T": doc, "B": hurt}
	# Uma mão firma o queixo e a outra abre a pálpebra; quando ele senta, uma delas vai para as costas.
	SubScenes.apply_grab(who, ["T", "fa", "B", "chin", 0.0, 0.0, 1.0], 1.0, hold * (1.0 - 0.6 * rise), 0.1)
	SubScenes.apply_grab(who, ["T", "na", "B", "head" if rise < 0.4 else "neck", 0.0, 0.16, 1.0], 1.0, hold, 0.1)


## A pose de quem está no chão, enquanto volta a si.
func stir(pose: Dictionary, t: float) -> void:
	if not on or wake <= 0.0:
		return
	var sway := sin(t * 1.9)
	var face := smoothstep(0.35, 1.0, wake) * (1.0 - 0.7 * rise)
	for key: String in {"nl_h": 0, "nl_k": 0, "fl_h": 0, "fl_k": 0, "na_s": 0, "na_e": 0, "fa_s": 0, "fa_e": 0, "head": 0}:
		var goal: float = {"nl_h": 52.0 + 5.0 * sway, "nl_k": 92.0 + 6.0 * sway, "fl_h": 16.0, "fl_k": 34.0 - 8.0 * sway, "na_s": 112.0, "na_e": 128.0,
			"fa_s": 14.0, "fa_e": 46.0, "head": 12.0 + 4.0 * sway}[key]
		var amount := wake * 0.9
		if key.begins_with("na"):
			amount = face
		pose[key] = lerpf(float(pose.get(key, 0.0)), goal, amount)
	if rise > 0.0:
		# Sentado, tronco apoiado no braço de trás, cabeça baixa.
		var seated := {"sit": 1.0, "rot": 16.0, "torso": 22.0, "head": 24.0, "na_s": 48.0, "na_e": 58.0, "fa_s": -30.0, "fa_e": 16.0,
			"nl_h": 104.0, "nl_k": 92.0, "fl_h": 88.0, "fl_k": 40.0}
		for key: String in seated:
			pose[key] = lerpf(float(pose.get(key, 0.0)), float(seated[key]), smoothstep(0.0, 1.0, rise))
