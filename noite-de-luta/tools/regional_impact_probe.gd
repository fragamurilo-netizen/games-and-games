extends SceneTree
## godot --headless --path . --script res://tools/regional_impact_probe.gd
## Cada par usa os mesmos atletas e a mesma forma do dia. Só o estado
## local, o apoio ou o peso da noite muda entre as duas medições.

var failures := 0
var checks := 0
var defender := 0
var fa: Fighter
var fb: Fighter


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Falha no defensor ", defender, " · ", label)


func engine(weights: Array = [70.0, 70.0]) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = 711
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, rng, {"night_kg": weights, "narrate": false, "capture": false})
	e.begin_round()
	return e


func mobility(d: int) -> void:
	var e := engine()
	var st: Dictionary = e.s[d]
	var fresh := e._at(d, "movimentacao")
	var other := e._at(1 - d, "movimentacao")
	var hands := e._at(d, "maos")
	st.legs = 0.86
	var legs := e._at(d, "movimentacao")
	var kicks := e._at(d, "chutes")
	var speed := e._at(d, "velocidade")
	st.calf = 0.42
	var calf := e._at(d, "movimentacao")
	check(fresh > legs and legs > calf, "perda adicional de apoio com a panturrilha atingida")
	check(e._at(d, "chutes") == kicks and e._at(d, "velocidade") == speed, "sem penalidade dupla nos chutes e na velocidade")
	st.calf = 0.62
	var limit := e._at(d, "movimentacao")
	st.calf = 0.82
	check(calf > limit and is_equal_approx(limit, e._at(d, "movimentacao")), "saturação da penalidade na panturrilha")
	check(e._at(d, "maos") == hands and e._at(1 - d, "movimentacao") == other, "isolamento entre regiões e entre atletas")


func vision(d: int) -> void:
	var e := engine()
	var st: Dictionary = e.s[d]
	var healthy := e._at(d, "defesa")
	var other := e._at(1 - d, "defesa")
	st.marks[0] = 0.8
	check(e._at(d, "defesa") == healthy, "marca sem inchaço")
	st.swell = 0.74
	# Mesmo inchaço e intensidade, sem sangramento. Isola o efeito da órbita.
	var defense: Array[float] = []
	for site in 4:
		st.marks = [0.0, 0.0, 0.0, 0.0]
		st.marks[site] = 0.8
		defense.append(e._at(d, "defesa"))
	check(defense[0] < defense[1] and defense[1] < defense[3], "sobrancelha, maçã do rosto e lábio")
	check(defense[2] == healthy and defense[3] == healthy, "nariz e lábio fora da órbita")
	check(e._at(1 - d, "defesa") == other, "visão do oponente preservada")


func marks_from_contact(d: int) -> void:
	var eye := engine()
	var lip := engine()
	var shifted := engine()
	# O rosto já está inchado. O contato gera as marcas pelo caminho da luta.
	for e: FightEngine in [eye, lip, shifted]:
		e.s[d].swell = 0.38
	var before := eye._at(d, "defesa")
	lip.s[1 - d].total.head = 1
	shifted._unstable[d] = 1.0
	eye._absorb(d, 0.36, 0.53, "direto")
	shifted._absorb(d, 0.36, 0.53, "direto")
	lip._absorb(d, 0.36, 0.53, "uppercut")
	check(eye.s[d].marks[0] > 0.0 and lip.s[d].marks[3] > 0.0, "local da contusão gerada pelo motor")
	check(eye._at(d, "defesa") < before and lip._at(d, "defesa") == before, "efeito da contusão na leitura")
	for key: String in ["marks", "head", "edema", "swell"]:
		check(eye.s[d][key] == shifted.s[d][key], "apoio sem alterar o dano local em " + key)


func recovery(d: int) -> void:
	var e := engine()
	var st: Dictionary = e.s[d]
	var hands := e._at(d, "maos")
	var legs := e._at(d, "movimentacao")
	st.guard_load = 0.86
	var tired := e._at(d, "maos")
	check(tired < hands and e._at(d, "movimentacao") == legs, "cansaço localizado na guarda")
	st.shock = 0.55
	st.sting = 0.5
	st.legs = 0.4
	st.calf = 0.2
	st.edema = 0.58
	st.swell = 0.13
	st.marks[0] = 0.8
	var impaired := e._at(d, "movimentacao")
	var defense := e._at(d, "defesa")
	var steps := st.duplicate(true)
	e._recover_contact(st, 12.0)
	for second in 12:
		e._recover_contact(steps, 1.0)
	for key: String in ["shock", "sting", "guard_load", "edema", "swell"]:
		check(is_equal_approx(float(st[key]), float(steps[key])), "12 s contínuos ou fracionados em " + key)
	var rested := e._at(d, "maos")
	check(tired < rested and rested < hands, "retorno parcial das mãos em 12 s")
	check(float(st.shock) < 0.15 and float(st.shock) > 0.0 and float(st.guard_load) > 0.3, "choque dissipa antes da carga da guarda")
	check(impaired < e._at(d, "movimentacao") and e._at(d, "movimentacao") < legs, "retorno parcial da mobilidade")
	check(st.legs == 0.4 and st.calf == 0.2 and st.marks[0] == 0.8, "pausa preserva dano acumulado")
	check(e._at(d, "defesa") < defense and is_equal_approx(st.edema + st.swell, 0.71), "expansão gradual do edema")


func contact(d: int, quality: float, unstable: bool, weights: Array, ground: bool = false) -> float:
	var e := engine(weights)
	if ground:
		e.pos = "chao"
	e._unstable[d] = 1.0 if unstable else 0.0
	var state := e.rng.state
	var shock := e._absorb(d, 0.36, quality, "soco" if ground else "direto", ground)
	check(e.rng.state == state, "absorção sem novo sorteio")
	check(shock > 0.0 and is_equal_approx(float(e.s[d].shock), shock * 0.42), "choque transferido ao defensor")
	return shock


func absorption(d: int) -> void:
	var light := [70.0, 70.0]
	var heavy := [95.0, 102.0]
	var glance := contact(d, 0.18, false, light) / contact(d, 0.18, true, light)
	var partial := contact(d, 0.53, false, light) / contact(d, 0.53, true, light)
	var direct := contact(d, 0.96, false, light)
	check(glance < partial and partial < 1.0, "apoio firme dissipa mais em contato parcial")
	check(is_equal_approx(direct, contact(d, 0.96, true, light)), "apoio sem desconto em contato pleno")
	var middle := contact(d, 0.96, false, [84.0, 98.0])
	var large := contact(d, 0.96, false, heavy)
	check(direct > middle and middle > large and large > direct * 0.9, "moderação progressiva do choque entre pesados")
	for weights: Array in [[70.0, 105.0], [105.0, 70.0]]:
		check(is_equal_approx(direct, contact(d, 0.96, false, weights)), "sem desconto com um único peso pesado")
	var mat := contact(d, 0.96, false, light, true)
	check(is_equal_approx(mat, contact(d, 0.96, false, heavy, true)), "peso da dupla sem desconto extra no chão")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 116
	fa = FighterGenerator.make(w, "M77", 72.0)
	fb = FighterGenerator.make(w, "M77", 72.0)
	for d in 2:
		defender = d
		mobility(d)
		vision(d)
		marks_from_contact(d)
		recovery(d)
		absorption(d)
	print("Impacto regional · ", checks, " verificações · ", failures, " falhas")
	quit(1 if failures else 0)
