extends SceneTree
## Invariantes do choque e sua ligação com a luta, o modo CPU e a fita em disco.

var failures := 0
var fa: Fighter
var fb: Fighter


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			printerr("Falha: ", label)


func engine(seed_value: int = 23, live: bool = true) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, rng, {"narrate": live, "capture": live})
	return e


func conservation() -> void:
	for a: float in [2.0, 6.0, 42.0, 80.0]:
		for b: float in [5.0, 27.0, 79.0]:
			for v: float in [0.6, 3.0, 9.4]:
				for bounce: float in [0.0, 0.13, 0.34, 1.0]:
					var c := FightEngine._collision(a, b, v, bounce)
					var after := v - c.x / a
					check(is_equal_approx(a * v, a * after + b * c.z), "conservação do momento")
					var work := 0.5 * (a * after * after + b * c.z * c.z)
					check(is_equal_approx(0.5 * a * v * v, work + c.y) and c.y >= 0.0, "balanço de energia")
					var fast := FightEngine._collision(a, b, 2.0 * v, bounce)
					check(is_equal_approx(fast.x, 2.0 * c.x) and is_equal_approx(fast.y, 4.0 * c.y), "velocidade")
					var swap := FightEngine._collision(b, a, v, bounce)
					check(is_equal_approx(swap.x, c.x) and is_equal_approx(swap.y, c.y), "simetria")
	check(FightEngine._collision(4.0, 5.0, -1.0, 0.4) == Vector3.ZERO, "afastamento")
	check(FightEngine._collision(0.0, 5.0, 1.0, 0.4) == Vector3.ZERO, "massa nula")


func contacts() -> void:
	var e := engine()
	e.begin_round()
	var clean := e._impact(0, "direto", "head", 1.0, 1.0)
	var direct := e._contact
	e._beat("golpe", 0, {"hit": true, "k": "direto", "quality": 1.0, "dmg": clean})
	var saved: Array = JSON.parse_string(JSON.stringify(e.reel.pack()))
	var restored: Dictionary = FightEngine.Reel.unpack(saved[0])[0]
	check(restored.get("impact_kind") == "clean", "tipo na fita")
	for k: String in ["impulse", "recoil", "imbalance"]:
		check(absf(float(e.beats.back()[k]) - float(restored.get(k, -1.0))) < 0.00051, "JSON " + k)
	var shift := float(e._unstable[1])
	e._recover_effort(1, 3.0)
	check(shift > e._unstable[1] and e._unstable[1] > 0.0, "recuperação da base")
	e = engine()
	var partial := e._impact(0, "direto", "head", 1.0, 0.5)
	check(e._impact_kind == "damped", "amortecido")
	e = engine()
	var glance := e._impact(0, "direto", "head", 1.0, 0.1)
	check(e._impact_kind == "glance" and clean > partial and partial > glance and direct.x > e._contact.x, "raspão")
	e = engine()
	var guard := e._impact(0, "direto", "head", 1.0, 0.0, "block")
	check(guard == 0.0 and e._contact.y > direct.y and e._contact.z < direct.z, "a guarda devolve impulso")
	var miss := e._impact(0, "direto", "head", 1.0, 0.0, "slip")
	check(miss == 0.0 and e._contact == Vector3.ZERO, "esquiva sem contato")
	e = engine()
	e.s[0].legs = 1.0
	check(e._impact(0, "direto", "head", 1.0, 1.0) < clean, "apoio comprometido")
	e = engine()
	e.pos = "chao"
	e._impact(0, "soco", "head", 1.0, 1.0)
	check(e._contact.z < direct.z, "deslocamento limitado pelo chão")
	e = engine()
	e._body_contact(0, 1.5)
	var driven := e._contact
	e = engine()
	e._body_contact(0, 1.5, true)
	check(e._contact.y > driven.y and e._contact.z < driven.z, "entrada defendida")
	print("Direto / amortecido / raspão / guarda / esquiva: ", [clean, partial, glance, guard, miss])


func balance() -> void:
	var open := engine()
	var heavy := engine()
	var backed := engine()
	var tired := engine()
	heavy.night_mass[1] = 94.0
	backed.cage = true
	tired.s[1].legs = 0.8
	for e: FightEngine in [open, heavy, backed, tired]:
		e._impact(0, "direto", "body", 0.85, 0.88)
	check(heavy._contact.z < open._contact.z, "mais inércia do alvo")
	check(backed._contact.z < open._contact.z, "grade limita deslocamento")
	check(tired._contact.z > open._contact.z, "base comprometida de quem recebe")
	var fresh := engine()
	var counter := fresh._impact(1, "direto", "body", 0.85, 0.88)
	check(open._impact(1, "direto", "body", 0.85, 0.88) < counter, "resposta antes de refazer a base")
	open.begin_round()
	check(open._contact == Vector3.ZERO and open._unstable == [0.0, 0.0], "reinício sem impulso residual")
	fresh = engine()
	var neutral := fresh._transfer(0, "jab_encontro", false)
	fresh.movement = "cortar"
	fresh.mover = 1
	check(fresh._transfer(0, "jab_encontro", true) > neutral, "velocidade relativa na entrada")
	fresh.movement = "recuar"
	fresh.mover = 0
	check(fresh._transfer(0, "jab_encontro", false) < neutral, "deslocamento para trás")


func simulation() -> void:
	var counts := {}
	for n in 24:
		var live := engine(n)
		var silent := engine(n, false)
		check(live.run_all() == silent.run_all(), "resultado CPU " + str(n))
		check(live.round_stats == silent.round_stats and live.rng.state == silent.rng.state, "determinismo " + str(n))
		for b: Dictionary in live.beats:
			if b.type not in ["golpe", "gnp", "clinch", "queda", "mat_return", "balanca", "kd"]:
				continue
			for k: String in ["impulse", "recoil", "imbalance"]:
				var v := float(b.get(k, -1.0))
				check(v >= 0.0 and v <= 1.0, "limites " + k)
			if b.type in ["golpe", "gnp"]:
				check(b.hit == (b.impact_kind in ["clean", "glance", "damped"]), "classe de contato")
				check((b.impulse == 0.0) == (b.impact_kind == "miss"), "impulso só no contato")
				counts[b.impact_kind] = counts.get(b.impact_kind, 0) + 1
			else:
				check(b.impulse > 0.0, "impacto corporal " + b.type)
	check(counts.has_all(["clean", "glance", "damped", "block", "miss"]), "cobertura de contatos")
	print("24 lutas ao vivo × CPU: ", counts)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 116
	fa = FighterGenerator.make(w, "M70", 70.0)
	fb = FighterGenerator.make(w, "M70", 70.0)
	conservation()
	contacts()
	balance()
	simulation()
	print("Sonda de colisão: ", failures, " falhas")
	quit(1 if failures else 0)
