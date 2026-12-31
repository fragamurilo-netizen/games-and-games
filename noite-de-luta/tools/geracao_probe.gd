extends SceneTree
## Gera a mesma série de sementes em cada versão. Cada sorteio tem mundo
## próprio para uma mudança no primeiro cartel não alterar toda a amostra.
## godot --headless --path . --script res://tools/geracao_probe.gd
const Profile := preload("res://scripts/generation/generated_profile.gd")
## Médias, desvios e correlação dos CSVs originais, sem suavizar F66.
const OBS := {
	"M57":  [168.518, 4.056, 172.386, 5.695, 0.604, 29.231],
	"M61":  [171.503, 4.076, 175.971, 5.571, 0.571, 30.485],
	"M66":  [174.723, 4.599, 179.596, 5.544, 0.638, 30.723],
	"M70":  [177.554, 4.644, 182.101, 5.606, 0.588, 30.688],
	"M77":  [182.322, 4.758, 187.503, 6.615, 0.586, 31.998],
	"M84":  [185.029, 5.120, 191.417, 6.215, 0.503, 31.218],
	"M93":  [188.882, 4.188, 194.086, 6.272, 0.665, 31.779],
	"M120": [190.157, 5.402, 197.072, 7.258, 0.724, 32.783],
	"F52":  [161.493, 4.441, 162.192, 6.431, 0.644, 30.679],
	"F57":  [166.116, 4.386, 167.453, 6.476, 0.730, 30.265],
	"F61":  [170.102, 3.609, 171.627, 5.020, 0.495, 31.777],
	"F66":  [170.895, 5.934, 174.158, 5.210, 0.719, 31.100],
}
const COUNT := 240
const LEVELS := [73.0, 85.0, 73.0, 58.0]
var failures := 0
var pairs := {}
var styles := {}
var levels := 0.0
var upper := 0
var capped := 0
var simulations := 0
var athletic := {}
var state_check := 0
var stages := 0
var international := 0
var errors := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		if failures <= 10:
			printerr("Falha em ", message)


class Series:
	var n := 0
	var x := 0.0
	var y := 0.0
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0

	func add(a: float, b: float) -> void:
		n += 1
		x += a
		y += b
		xx += a * a
		yy += b * b
		xy += a * b

	func sx() -> float:
		return sqrt(maxf(0.0, (xx - x * x / n) / (n - 1)))

	func sy() -> float:
		return sqrt(maxf(0.0, (yy - y * y / n) / (n - 1)))

	func r() -> float:
		return (xy - x * y / n) / maxf(0.00001, sx() * sy() * (n - 1))


func _measure(f: Fighter, level: float, d: Dictionary) -> void:
	simulations += 1
	var g := VisualIdentity.resolve(f.face_seed, f.look)
	var grade := float(f.level())
	athletic.forearms.add(f.avg(["clinch", "queda", "por_cima"]) - grade, g.forearms)
	athletic.quads.add(f.a("chutes") - grade, g.quads)
	athletic.triceps.add(f.a("maos") - grade, g.triceps)
	athletic.cuts.add(f.look.bf, g.cuts)
	athletic.waist.add(f.look.bf, g.waist)
	athletic.neck_width.add(f.look.tr, g.neck_width)
	athletic.lats.add(f.avg(["queda", "por_cima"]) - grade, g.lats)
	check(f.attrs.size() == Fighter.ATTRS.size(), "atributos incompletos")
	for k: String in Fighter.ATTRS:
		check(f.a(k) >= 18 and f.a(k) <= 99, k)
	levels += absf(f.level() - level)
	check(f.height_cm >= 145 and f.height_cm <= 215, "altura")
	check(f.reach_cm >= f.height_cm - 15 and f.reach_cm <= f.height_cm + 25, "alcance")
	var limit := float(d.limit_kg)
	check(f.natural_kg >= limit * (0.78 if f.division == "M120" else 0.87) and f.natural_kg <= limit * 1.2 + 0.0001, "peso")
	if f.height_cm > f.reach_cm:
		upper += 1
	if float(f.look.ms) >= 1.0:
		capped += 1
	for pair: String in pairs:
		var keys := pair.split("/")
		pairs[pair].add(f.a(keys[0]) - level, f.a(keys[1]) - level)
	if styles.has(f.base):
		var attr: String = styles[f.base][0]
		styles[f.base][1].add(f.a(attr) - level, f.level() - level)


## A linha do tempo sem os objetos, para comparar duas fichas iguais.
func _told(w: GameWorld, f: Fighter) -> Array:
	return CareerTimeline.items(w, f).map(func(e: Dictionary) -> Array: return [e.week, e.title, e.text])


func _timeline(w: GameWorld, f: Fighter) -> void:
	var state := w.rng.state
	var events := CareerTimeline.items(w, f)
	var amateur := false
	var past := PastFights.of(w, f)
	for event: Dictionary in events:
		if String(event.title).begins_with("MMA amador"):
			stages += 1
			amateur = true
			check(String(event.text).contains("%d-%d" % [f.amateur.w, f.amateur.l]), "cartel do amador")
			check(String(event.title).contains(Bio.hometown(f)), "cidade natal")
			check(past.is_empty() or int(event.week) < int(past[0].week), "amador antes da estreia")
		if event.title == "Vitória no circuito internacional":
			international += 1
			var valid := false
			for bout: Dictionary in past:
				if int(bout.week) == int(event.week) and bout.res == "V" and int(bout.tier) >= 1 and bout.opp_nation != f.nation:
					valid = String(event.text).contains(bout.opp_name)
			check(valid, "marco sem resultado confirmado")
	check(amateur == (int(f.amateur.w) + int(f.amateur.l) > 0), "circuito amador")
	check(state == w.rng.state, "biografia alterou os sorteios")


func _group(d: Dictionary, start: int) -> void:
	var heights := Series.new()
	var ages := Series.new()
	var elite := Series.new()
	for i in COUNT:
		var w := GameWorld.new()
		w.rng.seed = 270000 + start + i
		var level: float = LEVELS[i % LEVELS.size()]
		var f := FighterGenerator.make(w, d.id, level)
		_measure(f, level, d)
		state_check = hash([state_check, w.rng.state, f.first, f.base, f.base2, f.city, f.amateur, f.attrs, f.record, f.rating])
		if i < 20:
			_timeline(w, f)
		var age := w.age_of(f)
		check(age >= 20 and age <= 41, "idade")
		heights.add(f.height_cm, f.reach_cm)
		if level == 73:
			ages.add(age, f.fights())
		elif level == 85:
			elite.add(age, f.fights())
	var observed := [heights.x / heights.n, heights.sx(), heights.y / heights.n, heights.sy(), heights.r(), ages.x / ages.n]
	var target: Array = OBS[d.id]
	print("%-4s  %6.2f ± %.2f  %6.2f ± %.2f  %5.3f   %5.2f   %5.2f" % ([d.id] + observed + [elite.x / elite.n]))
	for j in observed.size():
		errors[j] += absf(observed[j] - target[j])
	check(elite.x / elite.n > ages.x / ages.n, "idade de elite " + String(d.id))


func _controls() -> void:
	# O mesmo corpo e treino com outra nacionalidade, dado o mesmo estilo
	# e as mesmas condições. O gerador de nomes usa sorteios próprios.
	for d: Dictionary in DataDB.divisions():
		var ref := []
		for country in ["USA", "BRA", "JPN", "NGA"]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 25087
			var f := Fighter.new()
			f.id = 17
			f.base = "mma"
			f.nation = country
			f.sex = d.sex
			f.division = d.id
			Profile.body(f, rng, d)
			FighterGenerator._make_attrs(f, rng, 70.0, 27, d, true)
			Profile.physique(f, rng, d, 27)
			Profile.training_build(f, 0)
			var body := [f.height_cm, f.reach_cm, f.natural_kg, f.attrs, f.look]
			check(ref.is_empty() or ref == body, "efeito de nacionalidade no modelo físico")
			ref = body
		var w := GameWorld.new()
		w.rng.seed = 56011
		w.week = 523
		for i in 8:
			var age := 29 if i == 0 else 0
			var a := FighterGenerator.make(w, d.id, 45.0, age, true)
			var b := Fighter.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
			var profile := VisualIdentity.resolve(a.face_seed, a.look)
			var loaded := VisualIdentity.resolve(b.face_seed, b.look)
			for axis: String in athletic:
				check(is_equal_approx(profile[axis], loaded[axis]), "porte após carregar")
				b.look["an_" + axis] = 0.75
				check(VisualIdentity.resolve(b.face_seed, b.look)[axis] == 0.75, "controle " + axis)
			check(_told(w, a) == _told(w, b), "marcos após carregar")
			b.vida.erase("circuito")
			check(CareerTimeline.items(w, b).is_empty(), "amador de save anterior")
			b.vida["circuito"] = 0
			b.vida["real"] = 1
			check(CareerTimeline.items(w, b).is_empty(), "amador do elenco real")
			check(w.age_of(a) == age if age > 0 else w.age_of(a) >= 18 and w.age_of(a) <= 24, "idade de amador")
			check(a.fights() == 0 and not a.amateur.is_empty(), "estreante")
			check(a.height_cm == b.height_cm and a.reach_cm == b.reach_cm and is_equal_approx(a.natural_kg, b.natural_kg), "medidas após carregar")
			check(a.attrs == b.attrs and a.level() == b.level(), "atributos após carregar")
	for k: String in Profile.TRAINING:
		var weights: Vector4 = Profile.TRAINING[k]
		check(weights.length_squared() < 1.0 and k in Fighter.ATTRS, "fatores de " + k)


func _initialize() -> void:
	for key in ["forearms", "quads", "triceps", "cuts", "waist", "neck_width", "lats"]:
		athletic[key] = Series.new()
	for pair in ["queda/por_cima", "por_cima/finalizacao", "finalizacao/por_baixo", "movimentacao/defesa", "maos/chutes"]:
		pairs[pair] = Series.new()
	styles = {"boxe": ["maos",Series.new()], "wrestling": ["queda",Series.new()], "bjj": ["finalizacao",Series.new()], "muay_thai": ["clinch",Series.new()]}
	print("Div.  altura em cm    alcance em cm      r     anos 73  anos 85")
	var n := 0
	for d: Dictionary in DataDB.divisions():
		_group(d, n * COUNT)
		n += 1
	for j in errors.size():
		errors[j] /= n
	print("Erro médio absoluto por divisão (mesma ordem até anos 73) %.3f %.3f %.3f %.3f %.3f %.3f" % errors)
	for pair: String in pairs:
		print("r(%s) = %.3f" % [pair,pairs[pair].r()])
	for art: String in styles:
		var a: Series = styles[art][1]
		print("%s (%d) %s menos nível-alvo = %.2f" % [art, a.n, styles[art][0], a.x / a.n])
	print("%d profissionais, envergadura menor %.2f%%, musculatura no teto %.2f%%, erro médio de nível %.3f" % [
		simulations, upper * 100.0 / simulations, capped * 100.0 / simulations, levels / simulations])
	check(simulations == 12 * COUNT and levels / simulations < 1.0, "níveis")
	# Margens sobre a amostra fixa, em cm, anos ou correlação de Pearson.
	check(errors[0] < 0.6 and errors[1] < 0.51, "distribuição de altura")
	check(errors[2] < 0.6 and errors[3] < 0.51, "distribuição de envergadura")
	check(errors[4] < 0.085 and errors[5] < 0.58, "relação de medidas e idade por divisão")
	check(capped < simulations * 0.075, "musculatura saturada")
	for key in ["queda/por_cima", "movimentacao/defesa", "finalizacao/por_baixo"]:
		check(pairs[key].r() > 0.45 and pairs[key].r() < 0.91, "associação sem duplicar " + key)
	print("Ficha esportiva e sorteios ", state_check)
	for key: String in athletic:
		var measure: Series = athletic[key]
		print("r(%s) = %.3f, dispersão = %.3f" % [key, measure.r(), measure.sy()])
		var direction := -1.0 if key == "cuts" else 1.0
		check(measure.r() * direction > 0.2 and absf(measure.r()) < 0.80, "associação visual " + key)
		check(measure.sy() > 0.22, "variação de " + key)
	print("240 fichas, %d etapas amadoras e %d vitórias internacionais destacadas" % [stages, international])
	check(stages > 0 and international > 0, "marcos da carreira")
	_controls()
	print("Falhas ", failures)
	quit(int(failures > 0))
