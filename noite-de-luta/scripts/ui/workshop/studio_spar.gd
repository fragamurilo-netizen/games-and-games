class_name StudioSpar
extends StudioStage
## O treino: o atleta com a criação da vez contra um parceiro. Em golpes, repete a arma, a combinação, a queda ou a
## finalização que o editor está mostrando; em movimento, só anda, finge e segura a guarda dele. Arrastar gira a
## câmera em volta dos dois, a roda do mouse aproxima.

const PAUSE := 0.42
const S := "solto"
## O que cada régua de golpes mostra: as sequências (com "@body" no corpo), ou uma situação pronta de `_tied`.
const SHOW := {"volume": [["jab", "direto", "jab", "gancho"], ["jab", "jab", "direto"]], "power": [["overhand"], ["gancho"]], "counter": [["~jab", "direto"], ["~direto", "gancho"]],
	"head_movement": [["~jab"], ["~direto"], ["~gancho"]], "blitz": [["superman", "gancho"], ["jab", "direto"]], "body": [["jab", "direto@body"], ["gancho@body", "gancho"]],
	"low_kicks": [["chute_baixo"], ["chute_panturrilha"]], "teep": [["chute_frontal"]], "spin": [["chute_rodado"], ["backfist"], ["cotovelada_giratoria"]],
	"elbows": [["cotovelada"], ["jab", "cotovelada"]], "tough": [["!direto", "direto", "gancho"]]}
const HOLD := {"plum": "nuca", "dirty": "soco", "cage": "grade", "chain": "emenda", "throws": "arremesso", "sprawl": "defende", "catch": "", "guillotine": "sub:guilhotina",
	"scramble": "levanta", "ride": "cima", "gnp": "bate", "guard": "sub:triangulo", "back": "sub:mata_leao", "legs": "sub:chave_calcanhar"}

var _bench := FightBench.new()
var _kind := ""
var _data := {}
var _group := ""
## O ajuste tocado por último, e a peça da lista a que ele pertence.
var _open := ""
var _item := -1
var _plays: Array = []
var _next := 0
var _rest := 0.3
var _shown := ""
var _stale := -1.0
var _angle := 0.46
var _zoom := 1.0
var _drag := false
var _front := Vector3.ZERO
var _aim := Vector3.INF
var _far := 0.0
var _words := Label.new()


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	scene = "m"


func cast(w: GameWorld, f: Fighter) -> void:
	super(w, f)
	scene = "ele"


func scenes() -> Array:
	return MODELS if _who == null else []


func _ready() -> void:
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.theme_type_variation = "H3"
	_words.add_theme_color_override(&"font_color", Color.WHITE)
	_words.add_theme_color_override(&"font_outline_color", Color(0.03, 0.03, 0.04, 0.9))
	_words.add_theme_constant_override(&"outline_size", 9)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	_frame_it()


func wear(kind: String, data: Dictionary) -> void:
	var same := kind == _kind and data == _data
	_kind = kind
	_data = data.duplicate(true)
	if same or _bench.stage == null:
		return
	if kind == "movimento":
		_restyle()
	else:
		_replay()


func turn_to(group: String) -> void:
	_group = group
	_open = ""
	_item = -1
	_replay()


func point(k: String, item: int) -> void:
	_open = k
	_item = item
	_replay()


func _base() -> Fighter:
	return Fighter.from_dict((_who if _who != null else sample(scene)).to_dict())


func _draft() -> Fighter:
	var f := _base()
	Workshop.put_on(_kind, f, _data)
	return f


func _mount() -> void:
	_shown = scene
	var him := _base()
	_bench.who.assign([him, partner(him)])
	_bench.dressing = func(f: Fighter, side: int) -> void:
		if side == 0:
			Workshop.put_on(_kind, f, _data)
	hush(_bench.mount.bind("trocacao"))
	_bench._beats = []
	_bench._plot = {"lead": 0.0, "beats": []}
	var v := _bench.view
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._quality.adaptive = true
	v._hud.visible = false
	_front = Vector3.ZERO
	_aim = Vector3.INF
	_rest = 0.3
	_next = 0
	_replay()


## A guarda e as manias trocam sem montar a cena de novo: a ficha 2D nova empresta o jeito à que está no palco.
func _restyle() -> void:
	var r: Rig2D = _bench.stage.rigs[0]
	var fresh := Rig2D.from_fighter(_bench.stage._wld, _draft(), r.dir)
	r.capture_style = fresh.capture_style
	r.manner = fresh.manner
	r.style_motion = fresh.style_motion


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree() or _kind == "":
		return
	if _shown != scene:
		var him := _base()
		if not _faces([him, partner(him)], delta):
			return
		_met = -1.0
		_mount()
	var dt := minf(delta, 0.05)
	hush(_bench.advance.bind(dt))
	if _kind == "golpes" and _bench.stage.idle():
		_rest -= dt
		if _rest <= 0.0:
			_play()
	_shoot(dt)


# --- Lances --------------------------------------------------------------------------------------

static func _zone(k: String, low := false) -> String:
	return "body" if low else String((FightEngine.STRIKES[k] as Dictionary)["zone"])


static func _reach(k: String) -> int:
	for d: int in [1, 0, 2]:
		if (FightEngine.POOL[d] as Dictionary).has(k):
			return d
	return 1


## "jab", "direto@body"; com "~" na frente é o parceiro que bate e ele escapa, com "!" ele toma.
static func _strike(words: String, n: int) -> Dictionary:
	var k := words.trim_prefix("~").trim_prefix("!").get_slice("@", 0)
	var foe := words[0] in ["~", "!"]
	var b := FightBench._b("golpe", 1 if foe else 0, S, {"k": k, "z": _zone(k, words.ends_with("@body")), "hit": words[0] != "~", "dmg": 0.06, "quality": 0.72, "dist": _reach(k)})
	if words[0] == "~":
		b["def"] = "slip"
	elif n > 0 and not foe:
		b["ci"] = n
	return b


static func _series(list: Array, after := "") -> Array:
	var out := []
	for n in list.size():
		out.append(_strike(list[n], n))
	match after:
		"clinch":
			out.append(FightBench._b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.79}))
			out.append(FightBench._b("solta", 0, S))
		"shot":
			out.append_array(_takedown("duas_pernas"))
	return out


static func _takedown(td: String, ground := "meia") -> Array:
	var out := []
	if String((Styles.doc()["takedowns"] as Dictionary).get(td, {}).get("from", S)) == "clinch":
		out.append(FightBench._b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.79}))
	if td == "puxar_guarda":
		out.append(FightBench._b("puxa_guarda", 0, "chao:guarda:1"))
		out.append(FightBench._b("levanta", 0, S))
		return out
	out.append(FightBench._b("queda", 0, "chao:%s:0" % ground, {"td": td, "ok": true, "pin": 0.6}))
	if ground != "fica":
		out.append(FightBench._b("levanta", 1, S))
	return out


static func _submission(sub: String) -> Array:
	var row: Dictionary = (Styles.doc()["subs"] as Dictionary).get(sub, {})
	var top: Array = row.get("top", [])
	var out := []
	if top.is_empty():
		out.append(FightBench._b("puxa_guarda", 0, "chao:guarda:1"))
		out.append(FightBench._b("fin", 0, "chao:%s:1" % String((row["bottom"] as Array)[0]), {"sub": sub, "lock": true}))
	else:
		var first := String(top[0])
		out.append(FightBench._b("queda", 0, "chao:%s:0" % (first if first in ["meia", "lateral", "guarda"] else "lateral"), {"td": "duas_pernas", "ok": true, "pin": 0.6}))
		if not first in ["meia", "lateral", "guarda"]:
			out.append(FightBench._b("passa", 0, "chao:%s:0" % first))
		out.append(FightBench._b("fin", 0, "chao:%s:0" % first, {"sub": sub, "lock": true}))
	out.append(FightBench._b("levanta", 1, S))
	return out


static func _tied(what: String) -> Array:
	var hold := FightBench._b("clinch", 0, "clinch", {"control": 0, "grip": "cintura", "tie": 0.79})
	var free := FightBench._b("solta", 0, S)
	if what.begins_with("sub:"):
		return _submission(what.substr(4))
	match what:
		"nuca":
			hold.merge({"grip": "nuca", "plum": true}, true)
			return [hold, FightBench._b("golpe", 0, "clinch", {"control": 0, "grip": "nuca", "k": "joelhada_curta", "z": "body", "hit": true, "dmg": 0.06}), free]
		"soco":
			return [hold, FightBench._b("golpe", 0, "clinch", {"control": 0, "grip": "cintura", "k": "soco_curto", "z": "head", "hit": true, "dmg": 0.06}), free]
		"grade":
			hold.merge({"cage": true, "grip": "grade"}, true)
			return [hold, free]
		"emenda":
			return [FightBench._b("queda", 0, S, {"td": "single", "ok": false, "how": "sprawl"})] + _takedown("duas_pernas")
		"arremesso":
			return _takedown("quadril", "lateral")
		"defende":
			return [FightBench._b("queda", 1, S, {"td": "duas_pernas", "ok": false, "how": "sprawl"})]
		"levanta":
			return [FightBench._b("queda", 1, "chao:meia:1", {"td": "duas_pernas", "ok": true}), FightBench._b("levanta", 0, S)]
		"cima":
			return [FightBench._b("queda", 0, "chao:meia:0", {"td": "duas_pernas", "ok": true}), FightBench._b("passa", 0, "chao:lateral:0"), FightBench._b("levanta", 1, S)]
		"bate":
			return [FightBench._b("queda", 0, "chao:meia:0", {"td": "duas_pernas", "ok": true}),
				FightBench._b("gnp", 0, "chao:meia:0", {"gk": "martelo", "hit": true, "dmg": 0.06, "z": "head"}), FightBench._b("levanta", 1, S)]
	return [FightBench._b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.06, "quality": 0.72})]


static func _said(k: String) -> String:
	return I18n.t(OwnStyle.strike_label(k)) if k != "" else ""


## O que se repete agora: [[nome, [lances]], ...]. O ajuste aberto manda; sem ele, a parte aberta do editor.
func _score() -> Array:
	var d := _data
	var out := []
	var combo := func(it: Dictionary) -> Array: return [StrikesDesign.combo_name(it), _series(StrikesDesign.steps(it), String(it.get("depois", "")))]
	var combos: Array = d.get("combos", [])
	if _item >= 0 and _item < combos.size():
		return [combo.call(combos[_item])]
	if _open.begins_with("arma") or _open.begins_with("evita"):
		var k := String(d.get(_open, ""))
		if k != "":
			return [[_said(k), [_strike(k, 0)]]]
	elif SHOW.has(_open):
		for list: Array in SHOW[_open]:
			out.append(["", _series(list)])
		return out
	elif HOLD.has(_open):
		var what := String(HOLD[_open])
		return [["", _tied(what) if what != "" else _series(["~chute_corpo", "direto"])]]
	var names := Styles.doc()
	var tds: Array = (d.get("quedas", []) as Array).map(func(t: String) -> Array: return [I18n.t(_cap(names["takedowns"][t])), _takedown(t)])
	var subs: Array = (d.get("subs", []) as Array).map(func(t: String) -> Array: return [I18n.t(_cap(names["subs"][t])), _submission(t)])
	if _open == "quedas" and not tds.is_empty():
		return tds
	if _open == "subs" and not subs.is_empty():
		return subs
	match _group:
		"Combinações":
			for it: Dictionary in combos:
				out.append(combo.call(it))
		"Jeito":
			out.append_array(tds + subs)
		"Agarrado":
			for what: String in ["nuca", "soco", "arremesso", "bate"]:
				out.append(["", _tied(what)])
			return out
	if out.is_empty() and _group != "Combinações":
		for n in StrikesDesign.ARMS:
			var k := String(d.get("arma%d" % (n + 1), ""))
			if k != "":
				out.append([_said(k), [_strike(k, 0)]])
	if out.is_empty():
		for it: Dictionary in combos:
			out.append(combo.call(it))
	if out.is_empty():
		# Nada escolhido ainda: as armas e as combinações que o atleta já tem.
		for k: String in (OwnStyle.card(_draft())["armas"] as Array):
			if FightEngine.STRIKES.has(k):
				out.append([_said(k), [_strike(k, 0)]])
	if out.is_empty():
		out.append([_said("jab"), _series(["jab", "direto"])])
	return out


static func _cap(raw: Variant) -> String:
	var words := String((raw as Dictionary).get("name", "") if raw is Dictionary else raw)
	return words.left(1).to_upper() + words.substr(1)


func _replay() -> void:
	_words.text = ""
	if _kind != "golpes":
		return
	_plays = _score()
	_next = 0
	_rest = minf(_rest, 0.12)


func _play() -> void:
	if _plays.is_empty():
		return
	var it: Array = _plays[_next % _plays.size()]
	_next += 1
	_rest = PAUSE
	_words.text = it[0]
	for b: Dictionary in it[1]:
		_bench.stage.add_beat(b.duplicate(true))


# --- Câmera --------------------------------------------------------------------------------------

func _shoot(dt: float) -> void:
	var v := _bench.view
	if v._figs.size() < 2:
		return
	if v._ref_fig != null:
		(v._ref_fig.root as Node3D).visible = false
	var him: Vector3 = v._figs[0].frame_hip
	var foe: Vector3 = v._figs[1].frame_hip
	var flat := Vector3(1, 0, 1)
	var line := (foe - him) * flat
	line = line.normalized() if line.length() > 0.5 else (_front if _front != Vector3.ZERO else Vector3.RIGHT)
	_front = line if _front == Vector3.ZERO else _front.slerp(line, 1.0 - exp(-dt * 2.2)).normalized()
	var down := clampf((3.0 - minf(him.y, foe.y)) / 1.6, 0.0, 1.0)
	# No movimento o quadro é dele; no golpe, dos dois.
	var middle := him.lerp(foe, 0.24 if _kind == "movimento" else 0.5) * flat
	var goal := middle + Vector3.UP * lerpf(4.35, 2.1, down)
	_aim = goal if _aim == Vector3.INF else _aim.lerp(goal, 1.0 - exp(-dt * 5.0))
	var wide := size.x / maxf(1.0, size.y)
	var tall := maxf(9.8 if _kind == "movimento" else 10.2, ((him - foe) * flat).length() * 0.5 + 6.6 if wide < 1.2 else 0.0) * maxf(1.0, 1.12 / wide)
	_far = tall if _far == 0.0 else lerpf(_far, tall, 1.0 - exp(-dt * 3.0))
	# A 0° a câmera olha de lado; o atleta está à esquerda, de peito aberto para ela.
	var away := _front.rotated(Vector3.UP, -PI * 0.5 + _angle)
	var fov := 42.0
	v._cam.fov = fov
	v._cam.look_at_from_position(_aim + (away + Vector3.UP * 0.10).normalized() * (_far * 0.5 / tan(deg_to_rad(fov) * 0.5) / _zoom), _aim)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom = clampf(_zoom * (1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.8, 2.2)
			accept_event()
	elif event is InputEventMagnifyGesture:
		_zoom = clampf(_zoom * event.factor, 0.8, 2.2)
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		_angle = wrapf(_angle - event.relative.x * TAU / maxf(360.0, size.x * 1.5), -PI, PI)
		accept_event()


func _exit_tree() -> void:
	_bench.clear()
	_shown = ""
