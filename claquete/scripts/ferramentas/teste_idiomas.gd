extends RefCounted
## Inglês e espanhol: catálogos sãos, motor de tradução, números, datas e títulos. --tool=teste --so=idiomas [--mostra]

const FRASES := {
	"en": {"Começar": "Start", "COMEÇAR": "START", "12 semanas": "12 weeks", "1 estreia": "1 release", "US$ 2,5 mi": "US$ 2.5M", "US$ 816 mil": "US$ 816K", "12 de março de 1999": "March 12, 1999",
		"28 abr": "Apr 28", "28 abr 2030": "Apr 28, 2030", "1,62 m": "1.62 m", "Versão 1.8.0": "Version 1.8.0", "Suécia (228)": "Sweden (228)", "The Ship, de Peter Berg, com Melissa McCarthy": "The Ship, by Peter Berg, with Melissa McCarthy",
		"Um linguista convocado às pressas recebe a memória de outra pessoa e precisa voltar ao minuto em que tudo mudou.": "A linguist called in a hurry receives someone else's memory and needs to return to the minute when everything changed.", "Suécia (9,6 mil)": "Sweden (9.6K)", "Terror e suspense.": "Horror and thriller."},
	"es": {"Começar": "Empezar", "3 estreias": "3 estrenos", "US$ 2,5 mi": "US$ 2,5 M", "12 de março de 1999": "12 de marzo de 1999", "28 abr": "28 abr", "Suécia (228)": "Suecia (228)", "Terror e suspense.": "Terror y suspenso."}}


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	ok.call(Fala.t("Começar") == "Começar", "em português nada muda")
	for l in FRASES:
		var ini := Time.get_ticks_msec()
		Fala.inicia(l)
		Fala.filmes(Banco.F)
		Nomes.esquece()
		print("%s aberto em %d ms" % [l, Time.get_ticks_msec() - ini])
		for k in FRASES[l]: ok.call(Fala.t(k) == FRASES[l][k], "%s: %s virou %s" % [l, k, Fala.t(k)])
		ok.call(Fala.t("O Nascimento de uma Nação") == "The Birth of a Nation", l + ": filme real com título original")
		_titulos(ok, l)
	Fala.inicia("pt")
	Nomes.esquece()


static func _titulos(ok: Callable, l: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := []
	for g in Banco.generos:
		if String(g).begins_with("_"): continue
		var r := {"genero": g, "pais": "US", "papeis": [], "epoca": "atual", "loc": ""}
		for e in Nomes.ESTILOS: v.append(Nomes.titulo(rng, r, 2020, {"estilo": e[0]}))
		for i in 6: v.append(Nomes.titulo(rng, r, 2020, {"palavra": "Moon" if l == "en" else "Luna"}))
	if "--mostra" in OS.get_cmdline_user_args(): print(" | ".join(PackedStringArray(v)))
	var pt := RegEx.create_from_string("(?i)\\b(o|os|do|dos|das|uma|não|em|com|da)\\b|ção|ã|õ" if l == "es" else "(?i)\\b(o|os|do|dos|das|uma|não|em|com|de|da)\\b|ção|ã|õ")
	var ruins := v.filter(func(x): return pt.search(x) != null or "@" in x or "{" in x or ";" in x)
	ok.call(ruins.size() <= v.size() / 40, "%s: título com sobra de português: %s" % [l, ruins.slice(0, 12)])
