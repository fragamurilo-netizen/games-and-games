extends "res://scripts/ui/promo/film_base.gd"
## A encarada vista da plateia: o dirigente chama, os dois vêm de lados opostos e param nariz com nariz. Cada um faz o que é dele
## (`SemanaLuta`): fica frio, estende a mão, fala, sorri ou cola a testa. Depois viram para os fotógrafos. Tocar passa adiante.
const TAUNTS := ["Olha para mim quando eu falo.", "Já vi medo antes. É igualzinho.", "Sábado a gente conversa de novo.", "Guarda essa cara para depois.", "Você não devia ter assinado."]

var _style := ["frio", "frio"]
var _phase := "abre"


func _enter() -> void:
	meter = false
	_style = [_way(f), _way(o)]
	var host: RefCounted = cast.host
	stand(cast.me, stage.spots.entrada_a, 0.0)
	stand(cast.op, stage.spots.entrada_b, PI)
	stand(host, stage.spots.dirigente, FRONT)
	host.settle()
	mic_for(host)
	host.perform("quieto", {"low": 0.52})
	host.gaze = Vector3(0, 1.5, 9) * M
	if cast.has("oficial"):
		stand(cast.oficial, stage.spots.fica_b + Vector2(1.7, -0.9), PI - 0.6)
		cast.oficial.perform("cruza", {})
	noise = 0.40
	_flash_rate = [0.4, 1.0, 1.6, 2.4][n]
	frame(Vector3(0, 1.30, 0.2), Vector2(6.4 if not tall() else 3.4, 3.0), Vector3(0.14, 0.10, 1.0), 32.0, Rect2(0, 0, 1, 1), true, 0.14, 6.0, true)
	after(1.0, func() -> void:
		say(host, host.label, I18n.t("Senhoras e senhores, a luta principal da noite. Frente a frente!") if b.main_event else I18n.t("Frente a frente!"), 2)
		roar(0.7, "grito"))
	after(3.8 if b.main_event else 2.4, _come.bind(0))


func _way(x: Fighter) -> String:
	for e: Dictionary in SemanaLuta.estado(w, b).feitos:
		if int(e.fid) == x.id and String(e.passo) == "encarada":
			return String(e.k)
	return SemanaLuta.jeito(w, b, x, "encarada")


func _line(x: Fighter) -> String:
	var place := w.rank_of(x)
	var out := x.record_text()
	if b.title and place == 0:
		return "%s   %s" % [out, I18n.t("Campeã" if x.is_female() else "Campeão")]
	return "%s   #%d" % [out, place] if place > 0 else out


## Um de cada vez: o corredor de luz, a tarja e a marca no meio do palco.
func _come(i: int) -> void:
	hush()
	_go("entra")
	var who: RefCounted = [cast.me, cast.op][i]
	var x: Fighter = [f, o][i]
	var side := -1.0 if i == 0 else 1.0
	if i == 0:
		cast.host.perform("cruza", {})
	cast.host.gaze = eyes_of(who)
	who.gaze = Vector3.INF
	frame(Vector3(side * 2.3, 1.12, -0.35), Vector2(3.3 if not tall() else 2.0, 2.1), Vector3(-side * 0.50, 0.05, 1.0), 32.0, clear_area(), true, 0.14, 4.0)
	tag(x.display_name(), _line(x), i, 3.0)
	roar(0.75, "grito" if i == 0 or not Persona.hothead(x) else "vaia")
	walk(who, stage.spots.encarada_a if i == 0 else stage.spots.encarada_b, 0.0 if i == 0 else PI, 1.15, func() -> void:
		if i == 1:
			_lock())
	after(3.7, func() -> void:
		if i == 0:
			_come(1))
	if i == 1:
		after(3.4, func() -> void: _profile(1.9))


func _go(phase: String) -> void:
	_phase = phase


func _profile(wide := 1.0, cut := true, push := 0.14) -> void:
	var a: RefCounted = cast.me
	var z: RefCounted = cast.op
	var mid := (stage.spots.encarada_a + stage.spots.encarada_b) * 0.5 as Vector2
	var high: float = (1.66 * a.root.scale.y + 1.66 * z.root.scale.y) * 0.5
	frame(Vector3(mid.x, high - 0.14 * wide, mid.y), Vector2(1.34, 0.96) * wide, Vector3(0.05, 0.03, 1.0), 26.0, clear_area(), cut, push, 7.0)


func _lock() -> void:
	if _phase == "olho":
		return
	_go("olho")
	var a: RefCounted = cast.me
	var z: RefCounted = cast.op
	untag()
	for i in 2:
		var who: RefCounted = [a, z][i]
		who.perform("encara", {"lean": 0.05, "fists": 1.0 if _style[i] == "testa" else 0.0})
	a.gaze = z.head
	z.gaze = a.head
	cast.host.perform("separa", {"push": 0.0})
	roar(0.8, "uuuh")
	noise = 0.20
	_flash_rate = 3.0
	_profile(1.0)
	# Cada rosto por cima do ombro do outro.
	after(3.4, _shoulder.bind(0))
	after(6.2, _shoulder.bind(1))
	after(9.0, func() -> void:
		_profile(1.25)
		_deed())


func _shoulder(i: int) -> void:
	var who: RefCounted = [cast.me, cast.op][i]
	var side := 1.0 if i == 0 else -1.0
	frame(Vector3(who.head.x, who.head.y - 0.10 * M, who.head.z) / M, Vector2(0.62, 0.56), Vector3(side * 0.85, 0.02, 1.0), 24.0, clear_area(), true, 0.10, 4.0)


## O que fica na foto é do mais quente dos dois; o outro responde do jeito dele.
func _deed() -> void:
	_go("gesto")
	var heat := {"frio": 0, "cumprimentar": 1, "sorrir": 2, "falar": 3, "testa": 4}
	var lead := 0 if int(heat.get(_style[0], 0)) >= int(heat.get(_style[1], 0)) else 1
	var who: RefCounted = [cast.me, cast.op][lead]
	var other: RefCounted = [cast.op, cast.me][lead]
	var x: Fighter = [f, o][lead]
	noise = 0.5
	var long := 3.2
	match String(_style[lead]):
		"cumprimentar":
			who.perform("aperto", {"reach": 1.42, "met": 0.0})
			after(0.9, func() -> void:
				other.perform("aperto", {"reach": 1.42, "met": 1.0})
				who.act_data["met"] = 1.0
				roar(0.8, "aplauso"))
		"falar":
			who.perform("encara", {"lean": 0.09})
			say(who, x.short_name(), I18n.t(String(TAUNTS[rng.randi() % TAUNTS.size()])), lead, 26.0)
			other.smile = 0.8 if Persona.hothead([o, f][lead]) else 0.0
			after(0.9, func() -> void: roar(0.85, "uuuh"))
			long = 4.0
		"sorrir":
			who.smile = 1.0
			after(0.5, func() -> void: roar(0.7, "grito"))
		"testa":
			who.perform("encara", {"lean": 0.20, "fists": 0.0})
			other.perform("encara", {"lean": 0.18, "fists": 0.0})
			after(0.30, func() -> void:
				roar(1.0, "explode")
				AudioManager.play("resvala", -8.0)
				view.kick_camera(0.4))
			after(1.7, func() -> void:
				cast.host.act_data["push"] = 1.0
				who.perform("encara", {"lean": 0.03})
				other.perform("encara", {"lean": 0.02}))
		_:
			noise = 0.25
	after(long, _photo)


## Os dois de frente, lado a lado, com o dirigente no meio.
func _photo() -> void:
	hush()
	_go("foto")
	_flash_rate = 8.0
	noise = 0.5
	var a: RefCounted = cast.me
	var z: RefCounted = cast.op
	cast.host.perform("calmo")
	frame(Vector3(0, 1.05, 0.9), Vector2(3.2 if not tall() else 2.1, 2.05), Vector3(-0.06, 0.03, 1.0), 32.0, clear_area(), true, 0.08, 6.0)
	for i in 2:
		var who: RefCounted = [a, z][i]
		who.smile = 0.0
		who.gaze = Vector3.INF
		who.perform("calmo")
		var to: Vector2 = stage.spots.encarada_a if i == 0 else stage.spots.encarada_b
		walk(who, to + Vector2(-0.42 if i == 0 else 0.42, 0.05), FRONT, 0.8, func() -> void:
			who.perform(["muque", "cruza", "cintura"][0 if _style[i] in ["testa", "sorrir"] else (1 if _style[i] in ["frio", "falar"] else 2)], {"kind": 1}))
	tag("%s × %s" % [f.short_name(), o.short_name()], RealOrgs.title_of(w, ev, false), 2, 4.6)
	roar(0.7, "aplauso")
	after(6.0, func() -> void: close({}))


func _tap() -> void:
	match _phase:
		"abre":
			clear_queue()
			_come(0)
		"entra":
			clear_queue()
			stand(cast.me, stage.spots.encarada_a, 0.0)
			stand(cast.op, stage.spots.encarada_b, PI)
			_lock()
		"olho":
			clear_queue()
			_profile(1.25)
			_deed()
		"gesto":
			clear_queue()
			_photo()
		"foto":
			close({})
