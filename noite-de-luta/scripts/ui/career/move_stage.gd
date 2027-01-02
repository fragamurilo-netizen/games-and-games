extends StudioSpar
## O golpe na jaula: ele e um colega da academia repetem o golpe escolhido, e a hora do contato passa devagar. A câmera
## troca de lugar a cada volta, até alguém girar com o dedo ou com o mouse.
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
## [giro em volta dos dois, aproximação] de cada volta.
const ANGLES := [[0.46, 1.0], [-0.70, 1.16], [1.16, 1.08]]
const GROUND := [[0.46, 1.0], [-0.55, 1.10]]

var move := ""
var _foe: Fighter
var _turns := 0
var _held_by_hand := false
## O golpe de antes ainda está acabando: ele termina depressa, para o novo entrar.
var _old := false


func cast(w: GameWorld, f: Fighter) -> void:
	_world = w
	_who = Workshop.double_of(f)
	_foe = null
	var best := INF
	for m: Fighter in Day.mates(w, f, 6):
		var far := absf(m.natural_kg - f.natural_kg)
		if far < best:
			best = far
			_foe = m
	_foe = Workshop.double_of(_foe) if _foe != null else partner(_who)
	scene = "ele"
	_words.visible = false
	_zoom = 1.0


func show_move(k: String) -> void:
	if k == move:
		return
	move = k
	_kind = "golpes"
	_old = _bench.stage != null and not _bench.stage.idle()
	_turns = 0
	if _bench.stage != null:
		_replay()


func _score() -> Array:
	if not Arms.exists(move):
		return []
	if Arms.is_strike(move):
		return [["", [_strike(move, 0)]]]
	return [["", _takedown(move) if Arms.is_takedown(move) else _submission(move)]]


func _mount() -> void:
	_shown = scene
	_bench.who.assign([_who, _foe])
	_bench.dressing = Callable()
	hush(_bench.mount.bind("trocacao"))
	_bench._beats = []
	_bench._plot = {"lead": 0.0, "beats": []}
	var v := _bench.view
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._quality.adaptive = true
	v._hud.visible = false
	_front = Vector3.ZERO
	_aim = Vector3.INF
	_rest = 0.35
	_replay()


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree() or move == "":
		return
	if _shown != scene:
		if not _faces([_who, _foe], delta):
			return
		_met = -1.0
		_mount()
		return
	var dt := minf(delta, 0.05)
	# A tomada do aperto só existe no chão: quem levanta dela volta para a aberta.
	if not FightView3D.LIVE.has(_bench.view._shot) and String(_bench.stage.st.get("pos", "")) != "chao":
		_bench.view._shot = "aberto"
	if _old:
		for i in 5:
			hush(_bench.advance.bind(0.045))
			if _bench.stage.idle():
				_old = false
				_rest = 0.15
				_aim = Vector3.INF
				_far = 0.0
				break
	else:
		hush(_bench.advance.bind(dt * _tempo()))
	if _bench.stage.idle():
		_rest -= dt
		if _rest <= 0.0:
			_play()
	_shoot(dt)


func _play() -> void:
	super._play()
	_rest = 0.55
	var list: Array = ANGLES if Arms.is_strike(move) else GROUND
	if _turns > 0 and not _held_by_hand and not AppSettings.reduce_motion:
		var at: Array = list[_turns % list.size()]
		_angle = float(at[0])
		_zoom = float(at[1])
		_aim = Vector3.INF
		_far = 0.0
	_turns += 1


## Perto do contato o tempo estica: dá para ver o quadril, o pé de apoio e o impacto.
func _tempo() -> float:
	if AppSettings.reduce_motion:
		return 1.0
	var act: Dictionary = _bench.stage._act
	if act.is_empty() or String(act.get("type", "")) != "golpe":
		return 1.0
	var gap := float(act.get("p", 0.0)) - _bench.stage._contact_time(move)
	return lerpf(0.24, 1.0, smoothstep(0.03, 0.20, absf(gap - 0.02)))


## O quadro é dos dois corpos inteiros, sem sobra de arquibancada em cima. No chão a câmera desce e chega perto.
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
	var goal := him.lerp(foe, 0.5) * flat + Vector3.UP * lerpf(3.62, 1.55, down)
	_aim = goal if _aim == Vector3.INF else _aim.lerp(goal, 1.0 - exp(-dt * 5.0))
	var wide := size.x / maxf(1.0, size.y)
	var apart := ((him - foe) * flat).length()
	var tall := maxf(lerpf(8.5, 6.4, down), (apart + 4.6) / wide)
	_far = tall if _far == 0.0 else lerpf(_far, tall, 1.0 - exp(-dt * 3.0))
	var away := _front.rotated(Vector3.UP, -PI * 0.5 + _angle)
	var fov := 34.0
	v._cam.fov = fov
	v._cam.look_at_from_position(_aim + (away + Vector3.UP * lerpf(0.05, 0.34, down)).normalized() * (_far * 0.5 / tan(deg_to_rad(fov) * 0.5) / _zoom), _aim)


func _gui_input(event: InputEvent) -> void:
	super._gui_input(event)
	if _drag and event is InputEventMouseMotion:
		_held_by_hand = true
