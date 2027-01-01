extends SceneTree
## godot --headless --path . --script res://tools/impacto_luta_probe.gd -- [--lutas=4] [--semente=11] [--rounds=3] [--secs=0] [--pares=boxe:muay_thai,...] [--lista=20]
## Mede, em lutas inteiras do motor na vista 3D, a conexão dos golpes que acertam em pé:
##   folga    distância em cm entre o que bate (luva, canela, pé, joelho, cotovelo) e o alvo (cabeça, tronco, perna)
##            na pose que foi para a tela, a menor entre dois quadros antes e dois depois do contato do palco.
##            Positiva é golpe que acerta no ar; muito negativa é golpe que atravessa o corpo.
##   resposta quanto a cabeça (ou a bacia, no golpe no corpo e na perna) de quem levou andou nos 0,15 s seguintes.
##   juntos   quantos quadros seguidos, de 1/60 s, o que bateu continua encostado no alvo depois do contato.
## Só mede. Usa a pose já firmada (`steady_3d.gd`) e com os corpos afastados (`apart_3d.gd`).

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0
const CM := 21.5
const DEFAULT_PAIRS := ["boxe:muay_thai", "wrestling:karate", "jiu_jitsu:kickboxing", "judo:boxe"]
## Quadros antes e depois do contato em que se procura a menor folga.
const WINDOW := 2
## Quadros depois do contato em que se mede a resposta de quem levou.
const AFTER := 9

var _rows: Array = []
var _hist: Array = []
var _open: Array = []
var _real := 0.0
var _total := 0.0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var fights := int(_arg("lutas", "4"))
	var seed_v := int(_arg("semente", "11"))
	var rounds := int(_arg("rounds", "3"))
	var secs := float(_arg("secs", "0"))
	var pairs: PackedStringArray = _arg("pares", ",".join(DEFAULT_PAIRS)).split(",")
	for n in fights:
		var pair := pairs[n % pairs.size()].split(":")
		await _fight(pair[0], pair[1], seed_v + n * 7, rounds, secs)
	_report(int(_arg("lista", "20")))
	quit(0)


static func _seg(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	# Menor distância entre os segmentos ab e cd, por amostragem: basta para centímetros.
	var best := INF
	for i in 9:
		var p := a.lerp(b, i / 8.0)
		var q := Geometry3D.get_closest_point_to_segment(p, c, d)
		best = minf(best, p.distance_to(q))
	for i in 9:
		var p := c.lerp(d, i / 8.0)
		var q := Geometry3D.get_closest_point_to_segment(p, a, b)
		best = minf(best, p.distance_to(q))
	return best


## Folga em U entre a ferramenta do golpe e a zona atingida. `tool`: a braço, l perna, k joelho, e cotovelo.
static func gap(hit: PackedVector3Array, got: PackedVector3Array, u: float, v: float, tool: String, zone: String) -> float:
	var targets: Array = []
	match zone:
		"head":
			targets = [[got[HEAD], got[HEAD], 0.44 * v]]
		"body":
			targets = [[got[HIP], got[NECK], 0.58 * v]]
		_:
			targets = [[got[HP], got[KN], 0.34 * v], [got[KN], got[AN], 0.22 * v], [got[HP + 1], got[KN + 1], 0.34 * v], [got[KN + 1], got[AN + 1], 0.22 * v]]
	var tools: Array = []
	for s in 2:
		match tool:
			"a":
				var fist := hit[WR + s] + hit[EL + s].direction_to(hit[WR + s]) * 0.32 * u
				tools.append([hit[WR + s], fist, 0.24 * u])
			"k":
				tools.append([hit[KN + s], hit[KN + s], 0.24 * u])
			"e":
				tools.append([hit[EL + s], hit[EL + s], 0.18 * u])
			_:
				tools.append([hit[KN + s], hit[AN + s], 0.19 * u])
				tools.append([hit[AN + s], hit[TO + s], 0.14 * u])
	var best := INF
	for t: Array in tools:
		for g: Array in targets:
			best = minf(best, _seg(t[0], t[1], g[0], g[1]) - float(t[2]) - float(g[2]))
	return best


func _fight(ba: String, bb: String, seed_v: int, rounds: int, secs: float) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, rounds, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var fresh: Array = []
	st.impact_shown.connect(func(b: Dictionary, blocked: bool) -> void:
		if not blocked and not st.in_replay() and String(b.get("type", "")) == "golpe" and String(st.st.get("pos", "")) in ["solto", "clinch"]:
			fresh.append(b))
	_hist.clear()
	_open.clear()
	_real = 0.0
	var bi := 0
	while not e.is_over() and (secs <= 0.0 or _real < secs):
		e.begin_round()
		var clock := 0.0
		var tail := 0.0
		while secs <= 0.0 or _real < secs:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st._process(DT)
			view._process(DT)
			_real += DT
			_total += DT
			var now: Array = []
			var whole := true
			for i in 2:
				var fig: Dictionary = view._figs[i]
				var p: PackedVector3Array = PackedVector3Array() if bool(fig.walking) else Steady.points(fig)
				if p.size() < 17 or not (fig.root as Node3D).visible:
					whole = false
				now.append(p)
			now.append([float(view._figs[0].joints.U), float(view._figs[1].joints.U)])
			if not whole or st.in_replay():
				_hist.clear()
				_open.clear()
				fresh.clear()
			else:
				_hist.append(now)
				if _hist.size() > WINDOW + 1:
					_hist.pop_front()
				for b: Dictionary in fresh:
					_begin(b, st, seed_v, e.round_no, clock)
				fresh.clear()
				_follow(now)
			if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
				tail += DT
				if st.idle() or tail > 40.0:
					break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	view.queue_free()
	st.queue_free()
	await process_frame


func _begin(b: Dictionary, st: FightStage2D, seed_v: int, round_no: int, clock: float) -> void:
	var k := String(b.get("k", ""))
	var limb := String((FightStage2D.CONTACT.get(k, ["Ra"]) as Array)[0])
	var tool := limb.substr(1, 1)
	var side := clampi(int(b.get("side", 0)), 0, 1)
	var zone := String(b.get("z", "head"))
	var row := {"k": k, "tool": tool, "zone": zone, "side": side, "dmg": float(b.get("dmg", 0.0)), "seed": seed_v, "r": round_no, "t": clock, "real": _real,
		"pos": String(st.st.get("pos", "")), "gap": INF, "frames": 0, "from": PackedVector3Array(), "move": 0.0, "stay": 0, "loose": false}
	for frame: Array in _hist:
		_measure(row, frame)
	var last: Array = _hist[-1]
	row.from = last[1 - side]
	_open.append(row)


func _measure(row: Dictionary, frame: Array) -> void:
	var side := int(row.side)
	var us: Array = frame[2]
	row.gap = minf(float(row.gap), gap(frame[side], frame[1 - side], float(us[side]), float(us[1 - side]), String(row.tool), String(row.zone)))


func _follow(now: Array) -> void:
	var keep: Array = []
	for row: Dictionary in _open:
		row.frames = int(row.frames) + 1
		if int(row.frames) > 1 and int(row.frames) <= WINDOW + 1:
			_measure(row, now)
		if not bool(row.loose):
			var us: Array = now[2]
			var side := int(row.side)
			if gap(now[side], now[1 - side], float(us[side]), float(us[1 - side]), String(row.tool), String(row.zone)) * CM < 1.5:
				row.stay = int(row.stay) + 1
			elif int(row.frames) > 2:
				row.loose = true
		var got: PackedVector3Array = now[1 - int(row.side)]
		var from: PackedVector3Array = row.from
		var point := HEAD if String(row.zone) == "head" else HIP
		row.move = maxf(float(row.move), got[point].distance_to(from[point]))
		if String(row.zone) not in ["head", "body"]:
			# Na perna o que cede primeiro é o joelho.
			row.move = maxf(float(row.move), maxf(got[KN].distance_to(from[KN]), got[KN + 1].distance_to(from[KN + 1])))
		if int(row.frames) > AFTER:
			row.erase("from")
			_rows.append(row)
		else:
			keep.append(row)
	_open = keep


static func _pct(values: Array, q: float) -> float:
	if values.is_empty():
		return 0.0
	values.sort()
	return float(values[clampi(int(round(q * (values.size() - 1))), 0, values.size() - 1)])


func _report(list: int) -> void:
	print("\nConexão dos golpes em pé · %d golpes que acertaram em %.1f min de luta" % [_rows.size(), _total / 60.0])
	print("  %-10s %-6s %6s %9s %9s %9s %8s %8s %10s %7s" % ["o que bate", "alvo", "n", "folga med", "folga p90", "no ar >6", "fura <-12", "resp med", "resp fraca", "juntos"])
	var names := {"a": "soco", "l": "chute", "k": "joelhada", "e": "cotovelada"}
	var groups := {}
	for row: Dictionary in _rows:
		var key := "%s|%s" % [String(row.tool), String(row.zone)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(row)
	var keys := groups.keys()
	keys.sort()
	for key: String in keys:
		var rows: Array = groups[key]
		var gaps: Array = []
		var moves: Array = []
		var stays: Array = []
		var air := 0
		var through := 0
		var weak := 0
		for row: Dictionary in rows:
			var g := float(row.gap) * CM
			gaps.append(g)
			stays.append(float(row.stay))
			moves.append(float(row.move) * CM)
			if g > 6.0:
				air += 1
			if g < -12.0:
				through += 1
			if float(row.dmg) >= 0.5 and float(row.move) * CM < 3.0:
				weak += 1
		var part := key.split("|")
		print("  %-10s %-6s %6d %9.1f %9.1f %8.0f%% %7.0f%% %8.1f %10d %7.1f" % [String(names.get(part[0], part[0])), part[1], rows.size(), _pct(gaps, 0.5), _pct(gaps, 0.9),
			100.0 * air / rows.size(), 100.0 * through / rows.size(), _pct(moves, 0.5), weak, _pct(stays, 0.5)])
	var worst := _rows.duplicate()
	worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.gap) > float(b.gap))
	print("\nOs que mais acertam no ar:")
	for n in mini(list, worst.size()):
		var row: Dictionary = worst[n]
		print("  %6.1f cm  s%d r%d %6.2f tela %7.2f  lado %d  %s na %s (%s) dano %.2f resposta %.1f cm, %d quadros juntos" % [float(row.gap) * CM, int(row.seed), int(row.r), float(row.t), float(row.real),
			int(row.side), String(row.k), String(row.zone), String(row.pos), float(row.dmg), float(row.move) * CM, int(row.stay)])
	worst.reverse()
	print("\nOs que mais atravessam:")
	for n in mini(list / 2, worst.size()):
		var row: Dictionary = worst[n]
		print("  %6.1f cm  s%d r%d %6.2f tela %7.2f  lado %d  %s na %s (%s) dano %.2f" % [float(row.gap) * CM, int(row.seed), int(row.r), float(row.t), float(row.real), int(row.side),
			String(row.k), String(row.zone), String(row.pos), float(row.dmg)])
