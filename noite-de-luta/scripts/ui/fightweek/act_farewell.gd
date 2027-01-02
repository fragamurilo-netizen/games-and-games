extends "res://scripts/ui/fightweek/week_act.gd"
## A última noite: o microfone, o que ele escolhe dizer, as luvas no meio da lona e a saída. Cada parte espera a anterior;
## segurar a tela apressa a fala.
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Set := preload("res://scripts/ui/fightweek/farewell_set.gd")
const GOLD := ChampBelt.GOLD

static var ROBOT := -1

var place: Set
var me: RefCounted
var coach: RefCounted
var host: RefCounted
var phase := "abre"
var _big := ""
var _small := ""
var _big_t := 99.0
var _hug := false


func begin() -> void:
	rng.seed = hash([w.seed, f.id, "adeus"])
	_enter()


func _enter() -> void:
	meter = false
	noise = 0.35
	stand(me, place.spots.eu, PI * 0.5 - 0.25)
	me.perform("calmo")
	me.tired = 0.55
	stand(coach, place.spots.tecnico, 0.2)
	coach.perform("calmo")
	stand(host, place.spots.host, PI - 0.4)
	host.perform("calmo")
	host.gaze = me.head
	me.gaze = Vector3.INF
	_wide(true)
	AudioManager.react("aplauso", -8.0)
	after(3.4, _intro)


# --- Câmera -----------------------------------------------------------------------------------

func _eye_on(spot: Vector3, span: Vector2, dir: Vector3, fov: float, area: Rect2, cut: bool, push := 0.0, sec := 6.0) -> void:
	frame(spot, span, dir, fov, area, cut, push, sec)
	# A lente não atravessa a grade: no quadro estreito ela para antes e abre o ângulo.
	var d := dir.normalized()
	var flat := Vector2(d.x, d.z)
	var at := Vector2(spot.x, spot.z)
	var b := at.dot(flat)
	var far := (-b + sqrt(maxf(0.0, b * b - flat.length_squared() * (at.length_squared() - 3.9 * 3.9)))) / flat.length_squared()
	_cam["stop"] = spot.z + maxf(0.05, d.z) * far
	_shoot(cut)


## Na saída a câmera fica no chão, atrás das luvas, e só levanta o olhar enquanto os dois vão embora.
func _eye(c: Dictionary) -> Array:
	if not c.has("rest"):
		return super._eye(c)
	var q := smoothstep(0.6, 4.2, float(c.t))
	var from := Vector3(Set.HEART.x + (1.75 if tall() else 1.45), 0.42, 0.10 if tall() else 0.36)
	return [from * M, Vector3(0.1, 0.34, 0.0).lerp(Vector3(-2.6, 0.58, 0.0), q) * M, 52.0 if tall() else 36.0]


func _wide(cut := false) -> void:
	_eye_on(Vector3(0, 1.25, 0), Vector2(3.0 if tall() else 6.4, 3.0), Vector3(0.22, 0.13, 1.0), 40.0, Rect2(0.0, 0.12, 1.0, 0.66) if tall() else Rect2(0.02, 0.04, 0.96, 0.82), cut, 0.10, 9.0)


func _close(c: RefCounted, cut := true, wide := 1.0) -> void:
	var p := Vector3(c.at.x / M, float(c.head.y) / M - 0.07, c.at.y / M)
	var way: Vector2 = c.facing()
	_eye_on(p, Vector2(1.0, 0.80) * wide, Vector3(way.x * 0.75, 0.0, maxf(0.55, way.y)), 27.0, Rect2(0.05, 0.14, 0.90, 0.42) if tall() else Rect2(0.44, 0.08, 0.50, 0.76), cut, 0.10, 7.0)


# --- O microfone ------------------------------------------------------------------------------

func _intro() -> void:
	phase = "fala"
	mic_for(host)
	_eye_on(Vector3(0.6, 1.35, -0.25), Vector2(2.5, 1.5), Vector3(0.12, 0.03, 1.0), 32.0, Rect2(0.03, 0.18, 0.94, 0.56) if tall() else Rect2(0.10, 0.05, 0.80, 0.74), true, 0.06, 8.0)
	host.perform("fala", {"blind": true})
	noise = 0.16
	var line := Turns.bill(w, f)
	after(say(host, I18n.t("Locutor"), line, 2, 40.0) + 1.5, func() -> void:
		hush()
		roar(0.9, "explode")
		_flash_rate = 2.4
		noise = 0.6
		_close(me)
		me.gaze = host.head
		after(2.2, func() -> void:
			_flash_rate = 0.4
			noise = 0.14
			phase = "escolhe"
			offer(Turns.farewells(w, f))))


func _tick(delta: float) -> void:
	_big_t += delta
	if ROBOT >= 0 and not options.is_empty() and chosen < 0 and options_t > 0.8:
		_take(mini(ROBOT, options.size() - 1))


func _chosen(what: String, _i: int) -> void:
	var line := String(options[_i].say)
	after(0.25, func() -> void:
		options = []
		phase = "diz"
		Turns.speak(w, f, what)
		if line == "":
			noise = 0.05
			me.perform("baixa", {})
			after(2.6, _kneel)
			return
		mic_for(me)
		me.perform("fala", {"blind": true})
		me.gaze = coach.head if what == "tecnico" else (view.cam.position if what == "familia" else Vector3.INF)
		if what == "tecnico":
			after(1.6, func() -> void:
				_close(coach)
				coach.gaze = me.head
				coach.perform("peito", {}))
		var long := say(me, f.short_name(), line, 0, 34.0)
		after(long + 1.8, func() -> void:
			hush()
			roar(0.85, "aplauso")
			_kneel()))


# --- As luvas ---------------------------------------------------------------------------------

func _kneel() -> void:
	phase = "luvas"
	hush()
	noise = 0.06
	stand(host, Vector2(3.1, -2.4), PI - 0.6)
	host.perform("calmo")
	# O microfone ficou com o locutor: as mãos dele precisam estar livres.
	for m: Node3D in _mics.duplicate():
		if m.get_meta(&"who") == me:
			_mics.erase(m)
			m.queue_free()
	stand(me, place.spots.eu, 0.0)
	me.gaze = Vector3.INF
	me.perform("ajoelha", {"reach": 0.0})
	_eye_on(Vector3(0.15, 0.72, 0.0), Vector2(1.9, 1.65), Vector3(0.62, 0.05, 1.0), 31.0, Rect2(0.04, 0.22, 0.92, 0.62) if tall() else Rect2(0.16, 0.06, 0.68, 0.84), true, 0.12, 9.0)
	after(1.7, func() -> void:
		me.perform("ajoelha", {"reach": 1.0}, true)
		after(1.5, func() -> void:
			place.lay_gloves(me)
			me.bare_hands()
			AudioManager.play("arrasto", -12.0)
			me.perform("ajoelha", {"reach": 0.0}, true)
			after(1.1, _tribute)))


func _tribute() -> void:
	phase = "aplauso"
	_big = f.record_text()
	_small = f.display_name()
	_big_t = 0.0
	roar(1.0, "explode")
	noise = 0.9
	_flash_rate = 5.0
	AudioManager.vibrate(60)
	_eye_on(Vector3(0.22, 0.66, 0.0), Vector2(1.75, 1.45), Vector3(0.9, 0.04, 1.0), 30.0, Rect2(0.04, 0.34, 0.92, 0.54) if tall() else Rect2(0.03, 0.08, 0.50, 0.84), true, -0.12, 6.0)
	after(3.5, func() -> void:
		me.perform("calmo")
		_wide(true)
		after(0.9, _embrace))


func _embrace() -> void:
	walk(coach, Vector2(-0.62, -0.02), 0.0, 1.5, func() -> void:
		stand(me, place.spots.eu, PI)
		me.gaze = coach.head
		coach.gaze = me.head
		me.perform("aperto", {"reach": 0.95, "met": 1.0})
		coach.perform("aperto", {"reach": 0.95, "met": 1.0})
		coach.smile = 0.7
		me.smile = 0.5
		_eye_on(Vector3(-0.3, 1.40, 0.0), Vector2(1.7, 1.1), Vector3(-0.05, 0.02, 1.0), 29.0, Rect2(0.04, 0.14, 0.92, 0.42) if tall() else Rect2(0.14, 0.06, 0.72, 0.72), true, 0.06, 7.0)
		_flash_rate = 1.2
		var t := People.one(w, "tecnico")
		after(0.8, func() -> void:
			after(say(coach, People.first(t) if not t.is_empty() else "", I18n.t(Turns.LAST_WORDS[absi(hash([w.seed, f.id, "canto"])) % Turns.LAST_WORDS.size()]), 2, 38.0) + 1.4, _leave)))


func _leave() -> void:
	phase = "sai"
	hush()
	noise = 0.45
	_flash_rate = 0.0
	me.smile = 0.0
	# As luvas ficam no primeiro plano; os dois vão embora lá atrás.
	frame(Vector3.ZERO, Vector2.ONE, Vector3(1.0, 0.1, 0.3))
	_cam["rest"] = true
	_shoot(true)
	var gate: Vector2 = place.spots.porta
	walk(me, gate + Vector2(0.0, 0.34), PI, 1.15)
	walk(coach, gate + Vector2(0.0, -0.40), PI, 1.15)
	after(6.0, func() -> void: close({"ok": true}))


func _paint(s: float) -> void:
	if _big == "" or _big_t > 3.4:
		return
	var a := smoothstep(0.1, 0.45, _big_t) * (1.0 - smoothstep(2.9, 3.4, _big_t))
	# No PC o cartel fica ao lado dele; no celular em pé, no escuro acima da plateia.
	var box := Rect2(0, size.y * 0.13, size.x, 0) if tall() else Rect2(size.x * 0.50, size.y * 0.16, size.x * 0.46, 0)
	var px := minf(box.size.x * 0.25, size.y * 0.30)
	PosterLabel.print_line(self, Rect2(box.position, Vector2(box.size.x, px)), _big, roundi(px), Color(1, 1, 1, a), 112.0, HORIZONTAL_ALIGNMENT_CENTER)
	PosterLabel.print_line(self, Rect2(box.position + Vector2(0, px), Vector2(box.size.x, 40.0 * s)), _small.to_upper(), roundi(32.0 * s), Color(GOLD, a) if f.titles_won > 0 else Color(1, 1, 1, a * 0.8), 96.0, HORIZONTAL_ALIGNMENT_CENTER)
