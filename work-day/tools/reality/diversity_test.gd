extends Node


const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
var errors := 0
var seen := {}
var stats := {}


func check(ok: bool, message: String) -> void:
	if ok: return
	errors += 1
	if errors < 8: print("FALHA ", message)


func tally(k: String, value: Variant) -> void:
	if not stats.has(k): stats[k] = {}
	stats[k][value] = int(stats[k].get(value, 0)) + 1


func examine(p: RefCounted) -> void:
	var v: Dictionary = p.looks
	check(p.idade >= 22 and p.idade <= 82 and p.idade == v.idade, "idade")
	check(v.corpo.gordura == v.peso and v.corpo.musculo == v.musculo, "mesma composição no corpo")
	check(v.peso >= 0 and v.peso <= 1 and v.musculo >= 0 and v.musculo <= 1, "proporções")
	check(v.condicionamento >= 0.1 and v.condicionamento <= 0.97, "condicionamento")
	var key := [p.sexo, v.biotipo, v.cabelo, v.textura, v.barba, roundi(v.melanina * 8), roundi(v.altura * 10)]
	for gene: String in v.rosto:
		if typeof(v.rosto[gene]) not in [TYPE_FLOAT, TYPE_INT]: continue
		var x: float = v.rosto[gene]
		check(is_finite(x) and absf(x) <= 1.001, "gene " + gene)
		key.append(roundi(x * 2.0))
	seen[str(key)] = true
	tally("faixas", "22–29" if p.idade < 30 else "30–44" if p.idade < 45 else "45–59" if p.idade < 60 else "60–69" if p.idade < 70 else "70–82")
	tally("silhuetas", v.biotipo)
	tally("ritmos", p.bio.treino)
	tally("estilos", v.estilo)
	tally("profissões", p.profissao)
	tally("cortes", v.cabelo)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22082110
	var gen := CastGen.new()
	for theme: String in D.db().elenco.temas:
		var styles := {}
		var bands := {}
		var bodies := {}
		for p: RefCounted in gen.make(12, theme, rng):
			bands[0 if p.idade < 30 else 1 if p.idade < 45 else 2 if p.idade < 60 else 3] = true
			bodies[p.looks.biotipo] = true
			styles[p.looks.get("proposta", "") + p.sexo] = true
			if theme == "sessenta": check(p.idade >= 60, "60+")
			if theme == "veteranos": check(p.idade > 45, "veteranos")
		if not theme in ["sessenta", "veteranos"]: check(bands.size() >= 4, "faixas " + theme)
		check(bodies.size() == 12, "silhuetas " + theme)
		for style: String in ["passarela", "autoral", "cotidiano"]:
			check(styles.has(style + "f") and styles.has(style + "m"), "perfis " + style + " " + theme)
	var cards := gen.make(20, "anonimos", rng).map(func(p: RefCounted) -> Dictionary: return CastGen.card(p))
	var frozen: Array = cards.duplicate(true)
	var same := gen.make(20, "anonimos", rng, cards)
	for i in 20:
		check(cards[i].looks == frozen[i].looks, "originais preservados")
		check(same[i].looks == gen.from_card(frozen[i]).looks, "fichas externas preservadas")
	const TOTAL := 10200
	for i in int(TOTAL / 20.0):
		for p: RefCounted in gen.make(20, "anonimos", rng): examine(p)
	check(seen.size() >= 10000, "menos de 10 mil assinaturas")
	for k: String in stats:
		print(k, "  ", stats[k].size() if stats[k].size() > 16 else stats[k])
	print("Fichas %d, assinaturas visuais distintas %d, falhas %d" % [TOTAL, seen.size(), errors])
	get_tree().quit(1 if errors > 0 else 0)
