class_name Apelido
extends RefCounted
## Apelidos como na vida real: além da lista de apelidos de ringue (FighterGenerator.nickname),
## muita gente é chamada pelo diminutivo do nome (Dudu, Zé, Chuy, Lupita), pelo aumentativo
## quando é grandão (Marcão, Paulão, "Big Mike"), pela terra (Baiano, Mineiro, El Tapatío) ou pelo
## jeito de vencer, que a torcida e a imprensa batizam depois de algumas vitórias (Mão Pesada,
## Estrangulador, Canela de Aço). Dados em `data/world/mma.json › nick_ctx`. Sorteio próprio de
## cada lutador (hash): não mexe no `w.rng`. Nenhum apelido se repete no mundo.


static func _ctx() -> Dictionary:
	return DataDB.mma().get("nick_ctx", {})


static func _lang(f: Fighter) -> String:
	return String((DataDB.mma().get("nick_lang", {}) as Dictionary).get(NameGenerator.base_culture(String(f.look.get("cu", ""))), "en"))


## Diminutivos do nome (os de `names.json` para o Brasil e os de `nick_ctx`).
static func _dims(f: Fighter, lang: String) -> Array:
	var out: Array = []
	var key := "dim_f" if f.is_female() else "dim"
	var tab: Dictionary = (_ctx().get(key, {}) as Dictionary).get(lang, {})
	out.append_array(tab.get(f.first, []))
	if lang == "pt" and not f.is_female():
		var cu := NameGenerator.base_culture(String(f.look.get("cu", "")))
		var dn: Dictionary = (((DataDB.names().get("cultures", {}) as Dictionary).get("br", {}) as Dictionary).get("diminutives", {}))
		if cu in ["br", "rio"]:
			for d: String in dn.get(f.first, []):
				if not out.has(d):
					out.append(d)
	return out


## Candidatos pelo nome, pelo tamanho e pela terra, com peso.
static func _candidates(f: Fighter, wt: float, age: int) -> Dictionary:
	var lang := _lang(f)
	var c := _ctx()
	var fem := f.is_female()
	var out := {}
	for d: String in _dims(f, lang):
		out[d] = 1.0
	# Grandão: aumentativo em português, "Big" + diminutivo em inglês.
	if wt >= 0.62 and not fem:
		var aug := String(((c.get("aug", {}) as Dictionary).get(lang, {}) as Dictionary).get(f.first, ""))
		if aug != "":
			out[aug] = 1.4
		if lang == "en":
			for d: String in _dims(f, lang):
				out["Big " + d] = 1.2
	# A terra: gentílico da cidade (no masculino ou no feminino).
	var city: Dictionary = (c.get("city", {}) as Dictionary).get(lang, {})
	if city.has(f.city):
		var g: Array = city[f.city]
		out[String(g[1] if fem and g.size() > 1 else g[0])] = 0.55
	if age <= 22:
		var young: Array = ((c.get("young_f" if fem else "young", {}) as Dictionary).get(lang, []))
		for y: String in young:
			out[y] = 0.25
	return out


## Na geração: às vezes troca o apelido da lista por um apelido de verdade pelo nome ou pela
## terra. `current`: o que a lista deu ("" = não ia ter apelido).
static func contextual(w: GameWorld, f: Fighter, wt: float, age: int, current: String) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.root_name()[0], f.root_name()[1], "apelido"])
	var cand := _candidates(f, wt, age)
	if cand.is_empty():
		return current
	# Quem já tinha apelido de lista troca às vezes; quem não tinha ganha um de vez em quando
	# (no Brasil quase todo mundo é chamado por algum).
	var p := 0.38 if current != "" else (0.22 if _lang(f) == "pt" else 0.1)
	if r.randf() >= p:
		return current
	var used := FighterGenerator._nick_used(w)
	for k: String in cand.keys():
		if used.has(k):
			cand.erase(k)
	if cand.is_empty():
		return current
	var pick := String(RngUtil.weighted_key(r, cand))
	if current != "":
		used.erase(current)
	used[pick] = true
	return pick


## Depois de uma vitória: quem ainda não tem apelido pode ganhar um da torcida e da imprensa,
## pelo jeito de vencer (nocaute, finalização, wrestling, chute) ou pela casca grossa.
static func after_win(w: GameWorld, f: Fighter, method: String) -> void:
	if f.nickname != "" or not f.is_pro():
		return
	var wins := int(f.record.get("w", 0))
	if wins < 2:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, w.week, wins, "apelido-ganho"])
	var lang := _lang(f)
	var rate := FighterGenerator.nick_rate(String(f.look.get("cu", "")))
	var p := 0.07 * rate * (1.7 if method != "DEC" else 1.0) * (1.0 + f.popularity / 80.0)
	if r.randf() >= p:
		return
	var theme := "heart"
	if method in ["KO", "TKO"]:
		theme = "kick" if f.a("chutes") > f.a("maos") + 6.0 and r.randf() < 0.6 else "ko"
	elif method == "FIN":
		theme = "sub"
	elif f.a("queda") + f.a("por_cima") > f.a("maos") + f.a("chutes") + 6.0:
		theme = "wr"
	var pool := {}
	var th: Dictionary = (_ctx().get("theme", {}) as Dictionary).get(theme, {})
	var by_lang: Dictionary = th.get("f" if f.is_female() else "m", {})
	for n: String in by_lang.get(lang, by_lang.get("en", [])):
		pool[n] = 1.0
	# Também pelo nome ou pela terra, como na geração.
	for k: String in _candidates(f, float(DataDB.division(f.division).get("wt", 0.5)), w.age_of(f)):
		pool[k] = 0.8
	var used := FighterGenerator._nick_used(w)
	for k: String in pool.keys():
		if used.has(k):
			pool.erase(k)
	if pool.is_empty():
		return
	var pick := String(RngUtil.weighted_key(r, pool))
	used[pick] = true
	f.nickname = pick
	if w.is_user_fighter(f) or w.is_followed(f) or w.rank_of(f) <= 10:
		w.add_news("perfil", "Depois de mais uma vitória, a torcida já chama %s de \"%s\"." % [f.display_name(), pick], [f.id], w.is_user_fighter(f))
