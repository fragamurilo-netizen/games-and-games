extends SceneTree
## O que as lutas do UFC ensinaram aos atletas e não pode sumir numa junção (docs/COMPORTAMENTO_REAL.md): os hábitos de cada um, a
## semana da luta, quando ele quer voltar e o que a idade e os nocautes sofridos tiram dele. Oito semanas do Mundo real, uns 30 s.
## godot --headless --path . --script res://tools/atletas_vivos_probe.gd

const SEMANAS := 8

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FALHA: " + what)


func _initialize() -> void:
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	_habitos(w)
	_idade(w)
	_desgaste(w)
	for n in SEMANAS:
		Career.advance_week(w, true)
	_semana(w)
	_volta(w)
	print("Atletas vivos · falhas %d" % fails)
	quit(1 if fails > 0 else 0)


static func _roster(w: GameWorld) -> Array:
	return w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and f.is_pro() and Promotions.on_roster(w, f))


## Cada atleta medido luta pelos números dele, dentro dos limites, e dois do mesmo tipo não são iguais.
func _habitos(w: GameWorld) -> void:
	var seen := {}
	var measured := 0
	var volume: Array = []
	for f: Fighter in _roster(w):
		var c := Conduta.luta(f)
		for k: String in Conduta.LIMITES:
			if c.has(k):
				var lim: Vector2 = Conduta.LIMITES[k]
				check(float(c[k]) >= lim.x - 0.001 and float(c[k]) <= lim.y + 0.001, "%s fora da régua em %s: %.3f" % [f.display_name(), k, float(c[k])])
		if RealRep.measured(f):
			measured += 1
			volume.append(float(c["volume"]))
			seen[JSON.stringify([snappedf(float(c["volume"]), 0.1), snappedf(float(c["quedas"]), 0.1), snappedf(float(c["perna"]), 0.01)])] = true
	volume.sort()
	var spread := float(volume[int(volume.size() * 0.9)]) / maxf(0.1, float(volume[int(volume.size() * 0.1)])) if volume.size() > 10 else 0.0
	print("hábitos: %d atletas medidos, %d combinações, o mais ativo solta %.1f vezes os golpes do mais quieto" % [measured, seen.size(), spread])
	check(measured >= 400, "os hábitos medidos não chegaram ao elenco")
	check(seen.size() >= measured * 0.9 and spread >= 1.5, "os atletas ficaram iguais")


## A conta da idade e do queixo, e a cotação que o jogador lê.
func _idade(w: GameWorld) -> void:
	check(Ritmo.anos(27) == 0.0 and Ritmo.anos(32) == 0.0 and Ritmo.anos(37) == 1.0, "a idade cobra antes da hora ou não cobra")
	var cast := _roster(w)
	var young: Fighter = null
	var old: Fighter = null
	for f: Fighter in cast:
		if young == null and w.age_of(f) <= 29:
			young = f
		if old == null and w.age_of(f) >= 38:
			old = f
	check(young != null and old != null, "elenco sem novo ou sem veterano")
	if young == null or old == null:
		return
	var b := Bout.new()
	b.a = young.id
	b.b = old.id
	b.week = maxi(young.last_fight_week, old.last_fight_week) + 12
	var mods := Ritmo.mods(w, b)
	check(float(mods[0].get("velocidade", 0.0)) > float(mods[1].get("velocidade", 0.0)) + 5.0, "o veterano não perdeu o passo")
	var gap := Combate.odds(young, old, w) - Combate.odds(young, old)
	check(gap > 0.02 and gap < 0.16, "a cotação não conhece a idade: %.3f" % gap)
	var keep: Dictionary = old.record.duplicate()
	old.record = {"w": 20, "l": 5, "d": 0, "nc": 0, "ko_l": 0}
	var iron := Health.road(old, 33)
	old.record = {"w": 20, "l": 5, "d": 0, "nc": 0, "ko_l": 5}
	var glass := Health.road(old, 33)
	old.record = keep
	print("queixo na noite da luta, 25 lutas: nunca caiu %+.0f, caiu cinco vezes %+.0f" % [-iron, -glass])
	check(iron < -8.0 and glass > 8.0, "o queixo não lembra dos nocautes")


## A carreira de antes da 4.63 volta uma vez só para a régua do queixo.
func _desgaste(w: GameWorld) -> void:
	var f: Fighter = _roster(w)[0]
	var was := f.wear
	var flag: Variant = w.event_counters.get("_desgaste")
	w.event_counters.erase("_desgaste")
	f.wear = 11.0
	Health.old_wear(w)
	check(f.wear < 6.0, "o desgaste antigo ficou: %.1f" % f.wear)
	f.wear = 11.0
	Health.old_wear(w)
	check(f.wear == 11.0, "o desgaste antigo foi corrigido duas vezes")
	f.wear = was
	w.event_counters.erase("_desgaste")
	if flag != null:
		w.event_counters["_desgaste"] = flag


## Do anúncio à encarada: cada luta grande tem história, com texto inteiro e peso pequeno na noite.
func _semana(w: GameWorld) -> void:
	var bouts := 0
	var acts := 0
	var ways := {}
	for b: Bout in w.bouts.values():
		if (b.promo.get("p", []) as Array).is_empty():
			continue
		bouts += 1
		var st := SemanaLuta.estado(w, b)
		check(float(st["hype"]) <= SemanaLuta.HYPE_MAX + 0.01, "hype demais: %.1f" % float(st["hype"]))
		for head: Variant in st["cabeca"]:
			check(absf(float(head)) <= SemanaLuta.CABECA_MAX + 0.001, "cabeça fora do limite")
		for act: Dictionary in st["feitos"]:
			acts += 1
			ways["%s:%s" % [act["passo"], act["k"]]] = true
			var text := String(act["texto"])
			check(text.length() > 8 and not text.contains("{") and not text.contains("%"), "cena sem texto: %s %s \"%s\"" % [act["passo"], act["k"], text])
	print("semana da luta: %d lutas, %d cenas, %d jeitos diferentes" % [bouts, acts, ways.size()])
	check(bouts >= 20 and acts >= bouts * 2 and ways.size() >= 14, "a semana da luta sumiu do mundo")


## Ninguém volta na semana seguinte nem some por um ano sem motivo, e quem para por uma temporada diz por quê.
func _volta(w: GameWorld) -> void:
	var wait := {"V": [0.0, 0], "D": [0.0, 0]}
	var away := 0
	var said := 0
	for f: Fighter in _roster(w):
		if f.last_fight_week <= -900 or w.rank_of(f) == 0 or f.streak == 0:
			continue
		var side: Array = wait["V" if f.streak > 0 else "D"]
		side[0] += Ritmo.volta(w, f) - f.last_fight_week
		side[1] += 1
		var k := Ritmo.pausa(w, f)
		if k != "":
			away += 1
			said += int(Ritmo.frase(w, f).length() > 12)
	var won: float = wait["V"][0] / maxf(1.0, wait["V"][1])
	var lost: float = wait["D"][0] / maxf(1.0, wait["D"][1])
	print("volta: %.0f semanas depois de vencer, %.0f depois de perder; %d parados por uma temporada" % [won, lost, away])
	check(won >= 15.0 and won <= 34.0 and lost >= 15.0 and lost <= 34.0, "o tempo de volta saiu da medida do UFC")
	check(away >= 3 and said == away, "ninguém para, ou para sem dizer por quê")
