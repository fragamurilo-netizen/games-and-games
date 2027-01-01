extends "res://tools/biomecanica_probe.gd"
## godot --headless --path . --script res://tools/espaco_probe.gd -- [--par=boxe:muay_thai] [--semente=11] [--secs=100] [--div=M77] [--solto] [--grade]
## Mede o uso do espaço em pé, no corpo que vai para a tela: quanto cada um fica preso na grade, para que lado vão os
## passos, se as pernas se cruzam, se um corpo entra na tela e se os dois caminham um para dentro do outro.

## Medida -> limite. Os de `MIN` só podem subir; os de `MAX`, descer.
const MAX := {"grade_cm": 3.0, "preso_s": 12.0, "cruza": 2.0, "colado": 1.0}
const MIN := {"avanco": 8.0, "recuo": 8.0, "lateral": 8.0, "diagonal": 8.0, "giro": 30.0}
const KINDS: Array[String] = ["avanco", "recuo", "lateral", "diagonal"]

var _n := 0
var _wall_cm := -INF
var _wall_note := ""
var _stuck := [0.0, 0.0]
var _stuck_most := 0.0
var _stuck_note := ""
var _near := 0
var _cross := 0
var _tight := 0
var _step := {"avanco": 0, "recuo": 0, "lateral": 0, "diagonal": 0, "curto": 0, "longo": 0}
var _from := [[Vector3.INF, Vector3.INF], [Vector3.INF, Vector3.INF]]
var _down := [[true, true], [true, true]]
var _axis := 0.0
var _axis_seen := false
var _turned := 0.0
var _path := [0.0, 0.0]
var _last := [Vector3.INF, Vector3.INF]
var _area := Rect2()
var _fail := 0


## `--grade` prende o segundo atleta na tela nos primeiros 25 s de cada round e depois solta, para medir a saída.
func _place(e: FightEngine) -> void:
	if "--grade" in OS.get_cmdline_user_args() and e.t < 25.0 and e.pos == "solto":
		e.space = 0.95


func _measure(st: FightStage2D, view: FightView3D, i: int, ctx: String, p: PackedVector3Array, q: PackedVector3Array, _hist: Array, real: float) -> void:
	if ctx not in ["guarda", "bate", "recebe"]:
		_stuck[i] = 0.0
		_last[i] = Vector3.INF
		_from[i] = [Vector3.INF, Vector3.INF]
		return
	_n += 1
	var u := float((view._figs[i] as Dictionary).joints.U)
	var act := String(st._act.get("type", "-")) + "/" + String((st._act.get("b", {}) as Dictionary).get("k", ""))
	# A tela da grade: quanto a junta mais funda passou dela, e a folga da bacia.
	var side := 24 if st._circle else int(st.cage_sides)
	var edge: float = st.bounds + 0.50
	var room := INF
	for k in side:
		var a := TAU * k / side
		var n := Vector3(sin(a), 0.0, cos(a))
		room = minf(room, edge - p[HIP].dot(n))
		for j in 17:
			var over := (p[j].dot(n) + LooseBody.RADIUS[j] * u - edge) * 21.5
			if over > _wall_cm:
				_wall_cm = over
				_wall_note = "%.1fs %s junta %d (%s)" % [real, "AB"[i], j, act]
	if room < 2.6 * u:
		_near += 1
		_stuck[i] = float(_stuck[i]) + DT
		if float(_stuck[i]) > _stuck_most:
			_stuck_most = _stuck[i]
			_stuck_note = "%s até %.1fs (%s, %s)" % ["AB"[i], real, String(st.st.get("move", "")), act]
	else:
		_stuck[i] = 0.0
	var flat := Vector3(1, 0, 1)
	var fwd := ((q[HIP] - p[HIP]) * flat).normalized()
	var out := fwd.cross(Vector3.UP)
	# Pernas cruzadas: o pé direito passou para a esquerda do esquerdo, visto de quem olha o rival.
	var wide := (p[AN + 1] - p[AN]).dot(out) * (1.0 if (p[HP + 1] - p[HP]).dot(out) > 0.0 else -1.0)
	if wide < -0.12 * u and ctx == "guarda":
		_cross += 1
	if ((q[HIP] - p[HIP]) * flat).length() < 1.9 * u and ctx == "guarda":
		_tight += 1
	for s in 2:
		var down := p[TO + s].y < 0.10 * u or p[AN + s].y < 0.50 * u
		if down and not _down[i][s] and _from[i][s] != Vector3.INF:
			var move: Vector3 = (p[AN + s] - _from[i][s]) * flat
			var cm := move.length() * 21.5
			if cm > 4.0:
				var ahead := move.normalized().dot(fwd)
				var kind := "avanco" if ahead > 0.86 else ("recuo" if ahead < -0.86 else ("lateral" if absf(ahead) < 0.5 else "diagonal"))
				_step[kind] = int(_step[kind]) + 1
				_step["longo" if cm > 22.0 else "curto"] = int(_step["longo" if cm > 22.0 else "curto"]) + 1
		if down:
			_from[i][s] = p[AN + s]
		_down[i][s] = down
	if _last[i] != Vector3.INF:
		_path[i] = float(_path[i]) + ((p[HIP] - _last[i]) * flat).length() * 0.215
	_last[i] = p[HIP]
	var spot := Vector2(p[HIP].x, p[HIP].z) * 0.215
	_area = Rect2(spot, Vector2.ZERO) if _n == 1 else _area.expand(spot)
	if i == 0:
		var line := atan2(fwd.z, fwd.x)
		if _axis_seen:
			_turned += absf(rad_to_deg(wrapf(line - _axis, -PI, PI)))
		_axis = line
		_axis_seen = true


func _report() -> void:
	var total := 0
	for k in KINDS:
		total += int(_step[k])
	var secs := _n * 0.5 * DT
	var got := {
		"grade_cm": _wall_cm, "preso_s": _stuck_most, "cruza": 100.0 * _cross / maxi(1, _n), "colado": 100.0 * _tight / maxi(1, _n),
		"giro": 60.0 * _turned / maxf(1.0, secs),
	}
	for k in KINDS:
		got[k] = 100.0 * int(_step[k]) / maxi(1, total)
	print("ESPAÇO em pé, %.0f s" % secs)
	print("  passos %d (%.1f por segundo por atleta), curtos %d, longos %d" % [total, total / maxf(1.0, secs) * 0.5, _step.curto, _step.longo])
	print("  caminho %.0f e %.0f m, área usada %.1f x %.1f m, perto da grade %.0f%% do tempo" % [_path[0], _path[1], _area.size.x, _area.size.y, 100.0 * _near / maxi(1, _n)])
	print("  grade: %s; preso: %s" % [_wall_note, _stuck_note])
	for k: String in MAX:
		_line(k, got[k], MAX[k], true)
	for k: String in MIN:
		_line(k, got[k], MIN[k], false)
	print("espaço: %d falhas" % _fail)


func _line(k: String, v: float, limit: float, top: bool) -> void:
	var ok := v <= limit if top else v >= limit
	print("  %-9s %6.1f  (%s %.1f)%s" % [k, v, "até" if top else "ao menos", limit, "" if ok else "  <-- FORA"])
	if not ok and "--solto" not in OS.get_cmdline_user_args():
		_fail += 1
