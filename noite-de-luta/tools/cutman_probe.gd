extends SceneTree
## O minuto do canto (4.63, `scripts/systems/cutman.gd`): a técnica certa rende, a errada piora, o resultado não depende
## do aparelho e o cuidado chega às feridas da luta do circuito.
## Uso: godot --headless --path . --script res://tools/cutman_probe.gd [-- --tabela]
const Cutman := preload("res://scripts/systems/cutman.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")
## Rostos de verdade do circuito: inchaço, roxo, cortes, sangue, fôlego e corpo.
const FACES := {
	"leve": [0.16, [0.20, 0.30, 0.1, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], 0.82, 0.1],
	"olho": [0.66, [0.35, 0.70, 0.2, 0.1], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], 0.60, 0.3],
	"corte": [0.38, [0.60, 0.30, 0.2, 0.1], [0.32, 0.0, 0.0, 0.0], [0.42, 0.0, 0.0, 0.0], 0.55, 0.3],
	"feio": [0.92, [0.70, 0.80, 0.5, 0.3], [0.40, 0.25, 0.18, 0.0], [0.40, 0.22, 0.20, 0.0], 0.38, 0.5],
}
var _n := 0
var _bad := 0


func _check(ok: bool, what: String) -> void:
	_n += 1
	if not ok:
		_bad += 1
		print("FALHOU: ", what)


func _make(face: String) -> Cutman:
	var f: Array = FACES[face]
	var c := Cutman.new()
	c.setup(f[0], f[1], f[2], f[3], f[4], f[5])
	return c


func _hold(c: Cutman, seconds: float, at: Vector2, force: float, fps := 60.0) -> Array:
	var seen := []
	for i in roundi(seconds * fps):
		c.work(1.0 / fps, at, force)
		seen.append_array(c.events.map(func(e: Array) -> String: return String(e[0])))
	return seen


func _initialize() -> void:
	_iron()
	_swab()
	_grease()
	_water()
	_record()
	_hands()
	await _crew()
	print("Canto · %d verificações · %d falhas" % [_n, _bad])
	quit(int(_bad > 0))


## Ninguém some nem aparece no canto enquanto a mão trabalha, e o auxiliar atende do lado de fora das cordas.
func _crew() -> void:
	var Ring := load("res://scripts/ui/fight2d/corner_ring.gd")
	var w := GameWorld.new()
	for n in 3:
		w.rng.seed = 5 + n
		var fa := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
		var fb := FighterGenerator.make(w, "M77", 70.0, 0, false, "USA")
		var side := n % 2
		var ring: Control = Ring.new()
		root.add_child(ring)
		ring.size = Vector2(960, 540)
		ring.setup(w, fa, fb, "ranked", 3, side)
		await process_frame
		ring.stage.set_process(false)
		ring.view.set_process(false)
		ring.hurt(side, {"cut": 0.5, "swelling": 0.5, "bruise": 0.5})
		var tv: RefCounted = ring.view._tv.corner
		ring.view.corner_open(side)
		var was := {}
		var pops := 0
		var seen := 0
		for k in 30 * 16:
			var t := k / 30.0
			ring.view.corner_tool(["ferro", "cotonete", "vaselina", "agua"][int(t / 4.0)])
			ring.view.corner_aim(Vector2(sin(t * 1.1), cos(t * 0.7)) * 0.7, 0.5 + 0.5 * sin(t * 3.0))
			tv.lean_in = 1.0 - 0.15 * clampf(sin(t * 0.9), 0.0, 1.0)
			ring.stage._process(1.0 / 30.0)
			ring.view._process(1.0 / 30.0)
			if k < 3:
				continue
			for rig: Variant in ring.view._cast:
				var on: bool = ring.view._cast[rig].root.visible
				if was.has(rig) and was[rig] != on:
					pops += 1
				was[rig] = on
			var aide: Variant = ring.view._tv.finish.aide(side)
			seen += int(was.get(aide, false))
			if k == 90 and was.has(aide):
				# As cordas saem do poste a 45 graus: fora delas, o passo atrás do poste é menor que o passo para o lado.
				var c: Dictionary = tv.corner(side)
				var f: Dictionary = ring.view._cast[aide]
				var hip: Vector3 = f.root.transform * f.body._world[Body3D.B_PELVIS].origin - (c.seat - c.ahead * 2.1)
				_check(hip.dot(c.ahead) < absf(hip.dot(c.right)) - 0.5, "canto %d: o auxiliar está dentro das cordas" % n)
		_check(pops == 0, "canto %d: alguém sumiu ou apareceu %d vezes com a câmera parada no rosto" % [n, pops])
		_check(seen > 30 * 15, "canto %d: o auxiliar não fica no quadro (%d de 480)" % [n, seen])
		ring.queue_free()
		await process_frame


func _iron() -> void:
	var c := _make("olho")
	_check(c.first() == "ferro", "o olho inchado chama o ferro")
	c.take("ferro")
	var spot: Vector2 = c.spots[1]
	_hold(c, 3.0, spot, 0.68)
	var once := c.ice[1]
	_check(once > 0.45 and once < 0.9, "três segundos no ponto fazem metade do serviço (%.2f)" % once)
	_check(c.cold < 0.55, "o metal esquenta no rosto (%.2f)" % c.cold)
	var seen := _hold(c, 0.8, spot, 0.0)
	_check("gela" in seen and c.cold >= 1.0, "levantar devolve ao gelo")
	seen = _hold(c, 3.5, spot, 0.68)
	_check(c.ice[1] >= 1.0 and "fecha" in seen, "a segunda volta termina (%.2f)" % c.ice[1])
	# Sem levantar, o ferro morno quase não faz nada.
	var lazy := _make("olho")
	lazy.take("ferro")
	_hold(lazy, 7.0, spot, 0.68)
	_check(lazy.ice[1] < c.ice[1], "ferro morno rende menos que o regelado (%.2f)" % lazy.ice[1])
	# Esfregar.
	var rub := _make("olho")
	rub.take("ferro")
	seen = []
	for i in 180:
		rub.work(1.0 / 60.0, spot + Vector2(0.16 * sin(i * 0.25), 0.0), 0.68)
		for e: Array in rub.events:
			seen.append(e[0])
	_check(rub.ice[1] < 0.12 and "esfrega" in seen, "esfregar não baixa o inchaço (%.2f)" % rub.ice[1])
	# Fora do ponto e mão leve demais.
	var miss := _make("olho")
	miss.take("ferro")
	_hold(miss, 3.0, spot + Vector2(0.5, 0.0), 0.68)
	_check(miss.ice[1] == 0.0, "fora do inchaço não adianta")
	_hold(miss, 3.0, spot, 0.12)
	_check(miss.ice[1] == 0.0, "sem apertar não adianta")


func _swab() -> void:
	var c := _make("corte")
	_check(c.first() == "cotonete", "o sangue vem antes do inchaço")
	c.take("cotonete")
	var spot: Vector2 = c.spots[0]
	var need := c.clot_s(0)
	_hold(c, need * 0.6, spot, 0.68)
	var half := c.clot[0]
	var seen := _hold(c, 0.2, spot + Vector2(0.4, 0), 0.68)
	_check(c.clot[0] == half and not "solta" in seen, "um escorregão curto passa")
	seen = _hold(c, 0.3, spot + Vector2(0.4, 0), 0.68)
	_check(c.clot[0] < half * 0.5 and "solta" in seen, "tirar antes da hora solta o sangue (%.2f)" % c.clot[0])
	seen = _hold(c, need, spot, 0.68)
	_check(c.clot[0] >= 1.0 and "fecha" in seen, "pressão constante fecha")
	_hold(c, 1.0, spot + Vector2(0.5, 0), 0.0)
	_check(c.clot[0] >= 1.0, "fechado continua fechado")
	var hard := _make("corte")
	hard.take("cotonete")
	seen = _hold(hard, need, spot, 1.0)
	_check(hard.clot[0] < 0.6 and "dor" in seen, "forte demais dói e não fecha (%.2f)" % hard.clot[0])


func _grease() -> void:
	var c := _make("corte")
	c.take("vaselina")
	var spot: Vector2 = c.spots[0]
	for i in 240:
		c.work(1.0 / 60.0, spot + Vector2(0.12 * sin(i * 0.12), 0.0), 0.5)
	_check(c.gel[0] <= Cutman.WET_GEL + 0.001, "a vaselina não gruda no corte que corre (%.2f)" % c.gel[0])
	c.clot[0] = 1.0
	for i in 240:
		c.work(1.0 / 60.0, spot + Vector2(0.12 * sin(i * 0.12), 0.0), 0.5)
	_check(c.gel[0] >= 1.0, "no corte seco ela fica (%.2f)" % c.gel[0])
	var still := _make("corte")
	still.take("vaselina")
	_hold(still, 3.0, still.spots[1], 0.5)
	_check(still.gel[1] < 0.05, "dedo parado não passa nada")


func _water() -> void:
	var c := _make("feio")
	c.take("agua")
	var seen := []
	for i in 60 * 9:
		c.work(1.0 / 60.0, Vector2.ZERO, 0.68 if c.breathing() == "espera" else 0.0)
		for e: Array in c.events:
			seen.append(e[0])
	_check(c.air >= 1.0 and seen.count("gole") == Cutman.SIPS, "três goles nas pausas enchem o fôlego")
	var rude := _make("feio")
	rude.take("agua")
	seen = _hold(rude, 9.0, Vector2.ZERO, 0.68)
	_check("tosse" in seen and rude.air < 0.6, "garrafa esquecida na boca engasga (%.2f)" % rude.air)
	_check(_make("feio").breath_s() < _make("leve").breath_s(), "cansado respira mais depressa")


func _record() -> void:
	var c := _make("feio")
	_check(Cutman.valid(c.care()) and c.care().size() == Cutman.SIZE and not c.worked, "registro vazio vale")
	for bad: Variant in [null, [], [1.0], ["a", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1.5], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, NAN]]:
		_check(not Cutman.valid(bad), "registro quebrado recusado: %s" % str(bad))
	var w := GameWorld.new()
	w.rng.seed = 11
	var fa := FighterGenerator.make(w, "M70", 70.0)
	var fb := FighterGenerator.make(w, "M70", 70.0)
	var full := [1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]
	var bare := _boxer(fa)
	var kept := _boxer(fa)
	bare.corner(["equilibrado", "movel", "regular", "folego"], 2, 180.0)
	kept.corner(["equilibrado", "movel", "regular", "folego"], 2, 180.0)
	kept.tend(full)
	_check(kept.swell < bare.swell * 0.7, "ferro nos dois pontos baixa o inchaço")
	_check(kept.flows[0] < bare.flows[0] * 0.2 and is_equal_approx(kept.flows[1], bare.flows[1]), "só o corte tratado para de correr")
	_check(kept.sites[0] < bare.sites[0] and is_equal_approx(kept.sites[1], bare.sites[1]), "a vaselina protege onde passou")
	_check(kept.active < bare.active and kept.active > 0.0, "o sangue que sobra é o do outro corte")
	_check(kept.stamina > bare.stamina and kept.stamina <= 1.0, "a água ajuda o fôlego")
	# Cuidado nenhum não pode mexer em nada.
	var none := _boxer(fa)
	none.corner(["equilibrado", "movel", "regular", "folego"], 2, 180.0)
	none.tend(Cutman.new().care())
	_check(is_equal_approx(none.swell, bare.swell) and is_equal_approx(none.active, bare.active) and is_equal_approx(none.stamina, bare.stamina), "sem trabalho, o mesmo de antes")
	# A luta guardada com o cuidado dá sempre o mesmo resultado.
	var ends := []
	for k in 2:
		var m := Match.new()
		m.setup(fa, fb, 6, 909, {"corner": true, "pro": true, "played": [{}, {"care": full}, {}, {"care": full}]})
		while m.result.is_empty():
			m.run_round("", "")
		ends.append([m.result, m.cards])
	_check(str(ends[0]) == str(ends[1]), "a mesma luta tratada termina igual")


func _boxer(f: Fighter) -> Match.Boxer:
	var b := Match.Boxer.new(f)
	b.stats = b.new_stats()
	b.stamina = 0.55
	b.body = 0.3
	b.swell = 0.7
	b.cut = 0.5
	b.bleed = 0.6
	b.marked = [0.5, 0.6, 0.2, 0.1]
	b.sites = [0.35, 0.22, 0.0, 0.0]
	b.flows = [0.4, 0.2, 0.0, 0.0]
	b.active = 0.6
	return b


# --- Gente no canto -----------------------------------------------------------------------

## Mãos de níveis diferentes no mesmo minuto: quem conhece o serviço, quem faz pela primeira vez e quem só esfrega.
const HANDS := {
	"cutman": {"speed": 1.5, "wait": 0.12, "aim": 0.015, "rub": 0.0, "lift": 0.30},
	"comum": {"speed": 1.1, "wait": 0.42, "aim": 0.06, "rub": 0.05, "lift": 0.12},
	"afoito": {"speed": 2.0, "wait": 0.10, "aim": 0.10, "rub": 0.45, "lift": 0.0},
}


func _hands() -> void:
	var table := "--tabela" in OS.get_cmdline_user_args()
	for face: String in FACES:
		var got := {}
		for hand: String in HANDS:
			var c := _minute(face, hand, 60.0)
			got[hand] = c.grade()
			if table:
				print("%-6s %-7s nota %.2f · ferro %.2f cotonete %.2f vaselina %.2f água %.2f" % [face, hand, c.grade(), c.job("ferro"), c.job("cotonete"), c.job("vaselina"), c.job("agua")])
		_check(got.cutman > 0.62, "%s: quem sabe deixa o rosto em ordem (%.2f)" % [face, got.cutman])
		_check(got.cutman > got.comum + 0.05 and got.comum > got.afoito, "%s: a técnica aparece na nota (%.2f, %.2f, %.2f)" % [face, got.cutman, got.comum, got.afoito])
	var busy := _minute("feio", "cutman", 60.0)
	_check(busy.grade() < 0.97, "num rosto feio o minuto não dá para tudo (%.2f)" % busy.grade())
	for fps: float in [30.0, 120.0]:
		var other := _minute("corte", "cutman", fps)
		_check(absf(other.grade() - _minute("corte", "cutman", 60.0).grade()) < 0.06, "%d quadros por segundo dão a mesma nota" % int(fps))


func _minute(face: String, hand: String, fps: float) -> Cutman:
	var h: Dictionary = HANDS[hand]
	var c := _make(face)
	var at := Vector2(0.1, -0.1)
	var wait := 0.5
	var goal := -1
	var dt := 1.0 / fps
	var t := 0.0
	var lifted := 0.0
	while c.left > 0.0:
		t += dt
		if goal < 0 or c.tool != "agua" and c.done(c.tool, goal) >= 1.0 or c.tool == "agua" and c.air >= 1.0:
			var best := 0.0
			var what := ""
			for tool: String in ["cotonete", "ferro", "vaselina"]:
				for i in 4:
					var w := c.weight(tool, i) * (1.0 - c.done(tool, i))
					if tool == "vaselina" and c.bleeding(i) > 0.06:
						continue
					if w > best:
						best = w
						what = tool
						goal = i
			if (0.10 + 0.45 * (1.0 - c.gas)) * (1.0 - c.air) > best or what == "":
				what = "agua"
				goal = 0
			if what != c.tool:
				wait = float(h.wait) + 0.25
			c.take(what)
		var target: Vector2 = c.spots[goal] + Vector2(sin(t * 1.7), cos(t * 2.3)) * float(h.aim)
		var force := 0.68
		var here := at.distance_to(target) < 0.09
		match c.tool:
			"ferro":
				target += Vector2(sin(t * 15.0), 0.0) * float(h.rub) * 0.35
				if here and c.cold < float(h.lift):
					lifted = 0.62
				lifted = maxf(0.0, lifted - dt)
				if lifted > 0.0:
					force = 0.0
			"vaselina":
				target += Vector2(sin(t * 9.0), cos(t * 7.0) * 0.5) * 0.15
				force = 0.45
			"agua":
				target = Vector2(0.0, -0.6)
				force = 0.68 if c.breathing() == "espera" or hand == "afoito" else 0.0
		wait = maxf(0.0, wait - dt)
		if wait > 0.0:
			force = 0.0
		else:
			at = at.move_toward(target, float(h.speed) * dt)
		if at.distance_to(target) > 0.22:
			force = 0.0
		c.work(dt, at, force)
	return c
