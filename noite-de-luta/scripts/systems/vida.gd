class_name Vida
extends RefCounted
## Vida fora do octógono (1.24.0, "mundo mais vivo e mais parecido com a vida real").
##
## Todo mês, cada profissional em atividade pode ter um acontecimento da vida: casamento, filho,
## faixa preta, luto, problema com a polícia, polêmica ou vídeo viral nas redes, projeto social,
## infecção pega no tatame, temporada de treino fora, patrocínio grande, luta de boxe, greve por
## bolsa, academia própria, faculdade. Cada um mexe em alguma coisa de verdade (moral, fama,
## imagem, atributo, luta marcada, caixa do empresário) e entra na história do lutador.
##
## Depois de parar, cada um segue um rumo (técnico, comentarista, dono de academia, negócios) e,
## como na vida real, alguns voltam. O calendário segue o do UFC (Las Vegas como casa, Semana
## Internacional da Luta em julho, Abu Dhabi em outubro, Nova York em novembro, Noche em
## setembro, recesso no fim do ano) e quem é muçulmano praticante não luta no Ramadã.
##
## Sorteio próprio (semente + semana + lutador): não gasta o sorteio do mundo.
##
## Fighter.vida = {"log": [[semana, tipo, título, texto, tom]], "wed": semana, "kids": n,
##   "bb": semana, "gym": nome, "path": rumo, "back": semana da volta, "box": {wk, opp, purse}}
## w.site["life"] = [[id, tipo, texto]] da semana (o Combate lê e limpa).

## Chance de um acontecimento por mês para cada profissional.
const MONTH_P := 0.05
const LOG_KEEP := 24
const HOLD_MIN := 10
const HOLD_MAX := 20

const DECISION := "vida"
## Notas de vida pessoal por semana.
const LIFE_NEWS := 6


static func _rng(w: GameWorld, f_id: int, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "vida", f_id, salt])
	return r


static func _pick(r: RandomNumberGenerator, a: Array) -> String:
	return String(a[r.randi_range(0, a.size() - 1)])


static func _ela(f: Fighter, m: String, fem: String) -> String:
	return fem if f.is_female() else m


static func notable(w: GameWorld, f: Fighter) -> bool:
	return f.is_pro() and (w.rank_of(f) >= 0 or f.popularity >= 28.0 or w.is_user_fighter(f) or w.is_followed(f) or f.titles_won > 0)


# --- Registro --------------------------------------------------------------------------------

static func log_of(f: Fighter) -> Array:
	return f.vida.get("log", [])


## Guarda o acontecimento na história do lutador, avisa a equipe e manda para o Combate.
static func record(w: GameWorld, f: Fighter, kind: String, title: String, text: String, tone: String = "", important: bool = false) -> void:
	var lg: Array = f.vida.get("log", [])
	lg.append([w.week, kind, title, text, tone])
	if lg.size() > LOG_KEEP:
		lg = lg.slice(lg.size() - LOG_KEEP)
	f.vida["log"] = lg
	Fase.life(w, f, kind)
	var line := told(f, text)
	if w.is_user_fighter(f):
		w.add_news("equipe", line, [f.id], true)
	elif notable(w, f):
		# Só quem tem nome vira nota, e poucas por semana: a vida de todo mundo enchia o jornal.
		var rk := w.rank_of(f)
		var known := important or w.is_followed(f) or f.titles_won > 0 or f.popularity >= 45.0 or (rk >= 0 and rk <= 15)
		if known and (important or w.is_followed(f) or w.news.filter(func(n: Dictionary) -> bool: return int(n.week) == w.week and String(n.kind) == "vida").size() < LIFE_NEWS):
			w.add_news("vida", line, [f.id], important)
		var lst: Array = w.site.get("life", [])
		lst.append([f.id, kind, text])
		w.site["life"] = lst.slice(maxi(0, lst.size() - 30))


## "Casou em Recife." vira "Fulana casou em Recife."; o que não começa por verbo ("Um vídeo do treino...")
## vem depois de dois-pontos.
static func told(f: Fighter, text: String) -> String:
	var low := Pauta.local(text.substr(0, 1).to_lower() + text.substr(1))
	var verb := low.get_slice(" ", 0)
	var joins := verb in ["foi", "fez", "diz", "deu", "pôs"] or ((verb.ends_with("ou") or verb.ends_with("eu") or verb.ends_with("iu")) and verb != "nasceu")
	if not I18n.is_pt():
		var there := I18n.t(Pauta.local(text))
		low = there.substr(0, 1).to_lower() + there.substr(1) if joins else there
	return ("%s %s" if joins else "%s: %s") % [f.display_name(), low]


# --- O mês ------------------------------------------------------------------------------------

## Chamado no fim do mês (depois do mercado de staff): a vida de quem luta, o rumo de quem parou
## e a volta de quem não aguentou ficar parado.
static func month(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	var ids: Array = w.fighters.keys()
	ids.sort()
	for fid: int in ids:
		var f: Fighter = w.fighters[fid]
		if f.retired:
			_after(w, f, y, m)
			continue
		if not f.is_pro():
			continue
		if f.vida.has("back_n"):
			_after_return(w, f, y, m)
			if f.retired:
				continue
		var r := _rng(w, f.id, "mes")
		if r.randf() >= MONTH_P * (1.4 if notable(w, f) else 1.0):
			continue
		_event(w, f, r, f.age(y, m))
	_coaches(w)


static func _weights(w: GameWorld, f: Fighter, age: int) -> Dictionary:
	var out := {}
	var wed := f.vida.has("wed")
	if not wed and age >= 23 and age <= 40:
		out["casamento"] = 1.0
	if age >= 22 and age <= 42:
		out["filho"] = 0.6 + (0.8 if wed else 0.0)
	var grap := maxf(f.a("finalizacao"), f.a("por_baixo"))
	if not f.vida.has("bb") and age >= 21 and (f.base in ["bjj", "nogi", "luta_livre", "judo", "karate", "kyokushin", "taekwondo"] or grap >= 66.0):
		out["faixa"] = 0.7
	out["luto"] = 0.22
	var bad := Persona.has(f, "encrenqueiro") or Persona.hothead(f)
	out["policia"] = 0.5 if bad else 0.03
	out["polemica"] = 0.9 if (Persona.has(f, "falastrao") or Persona.has(f, "showman") or Persona.has(f, "encrenqueiro")) else 0.15
	if f.popularity >= 12.0:
		out["viral"] = 0.45 + (0.5 if Persona.has(f, "showman") else 0.0)
	out["social"] = 0.7 if (Persona.has(f, "humilde") or Persona.has(f, "disciplinado")) else 0.25
	out["infeccao"] = 0.15
	if f.level() >= 58 and f.bout_id < 0:
		out["fora"] = 0.55
	if f.popularity >= 42.0:
		out["patrocinio"] = 0.55
	var champ := int(w.champions.get(f.division, -1)) == f.id
	if f.popularity >= 66.0 and not champ and age <= 38 and f.bout_id < 0 and not f.vida.has("box") and not f.is_female():
		out["boxe"] = 0.3 * (2.0 if (Persona.has(f, "showman") or Persona.has(f, "mercenario")) else 1.0)
	var rk := w.rank_of(f)
	if (champ or (rk >= 1 and rk <= 5)) and f.popularity >= 52.0 and not w.is_user_fighter(f) and f.bout_id < 0:
		out["greve"] = 0.9 if Persona.has(f, "mercenario") else 0.12
	if not f.vida.has("gym") and age >= 31 and f.popularity >= 32.0:
		out["academia"] = 0.35
	if age >= 20 and age <= 31 and not f.vida.has("grad"):
		out["faculdade"] = 0.12 + (0.2 if Persona.has(f, "disciplinado") else 0.0)
	return out


static func _event(w: GameWorld, f: Fighter, r: RandomNumberGenerator, age: int) -> void:
	var ws := _weights(w, f, age)
	var total := 0.0
	for k: String in ws:
		total += float(ws[k])
	if total <= 0.0:
		return
	var x := r.randf() * total
	var kind := ""
	var keys: Array = ws.keys()
	keys.sort()
	for k: String in keys:
		x -= float(ws[k])
		if x <= 0.0:
			kind = k
			break
	if kind == "":
		kind = String(keys.back())
	match kind:
		"casamento":
			_wedding(w, f, r)
		"filho":
			_child(w, f, r)
		"faixa":
			_belt(w, f, r)
		"luto":
			_grief(w, f, r)
		"policia":
			_police(w, f, r)
		"polemica":
			_controversy(w, f, r)
		"viral":
			_viral(w, f, r)
		"social":
			_charity(w, f, r)
		"infeccao":
			_infection(w, f, r)
		"fora":
			_abroad(w, f, r)
		"patrocinio":
			_sponsor(w, f, r)
		"boxe":
			_boxing_offer(w, f, r)
		"greve":
			_holdout(w, f, r)
		"academia":
			_own_gym(w, f, r)
		"faculdade":
			_college(w, f, r)


static func _bout_soon(w: GameWorld, f: Fighter, weeks: int) -> Bout:
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and b.week - w.week <= weeks and b.week >= w.week:
		return b
	return null


# --- Os acontecimentos ------------------------------------------------------------------------

static func _wedding(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	f.vida["wed"] = w.week
	Morale.bump(w, f, 8.0, "Casamento")
	var where := f.city if f.city != "" else Bio.hometown(f)
	var t := _pick(r, ["Casou em %s, numa festa para a família e a equipe." % where, "Subiu ao altar em %s. A equipe inteira foi." % where,
		"Casou no civil e prometeu a festa para depois da próxima luta."])
	record(w, f, "casamento", "Casamento", t, "good")


static func _child(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var n := int(f.vida.get("kids", 0)) + 1
	f.vida["kids"] = n
	Morale.bump(w, f, 6.0, "Nasceu %s" % ("o primeiro filho" if n == 1 else "mais um filho"))
	var who := _pick(r, ["uma menina", "um menino"])
	var t := ("Nasceu o primeiro filho: %s." % who) if n == 1 else ("Nasceu %s, o %dº filho." % [who, n])
	record(w, f, "filho", "Pai" if not f.is_female() else "Mãe", t, "good")
	var b := _bout_soon(w, f, 2)
	if b == null:
		return
	if w.is_user_fighter(f):
		Decisions.add(w, DECISION, f.id, "%s: o filho nasce na semana da luta" % f.short_name(),
			"O bebê chegou e a luta é daqui a poucos dias.",
			[["Fica com a família", "A luta cai e %s volta com a cabeça boa." % f.short_name()], ["Luta assim mesmo", "Viaja para a luta e perde os primeiros dias."]],
			1, w.week, {"t": "filho", "b": b.id})
	elif r.randf() < 0.25:
		Career.cancel_bout(w, b, "%s saiu da luta para acompanhar o nascimento do filho" % f.display_name(), f.id)


static func _belt(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	f.vida["bb"] = w.week
	var art := "jiu-jitsu"
	var keys := ["finalizacao", "por_baixo"]
	match f.base:
		"judo":
			art = "judô"
			keys = ["queda", "clinch"]
		"karate", "kyokushin":
			art = "caratê"
			keys = ["chutes", "movimentacao"]
		"taekwondo":
			art = "taekwondo"
			keys = ["chutes", "velocidade"]
	for k: String in keys:
		f.attrs[k] = minf(f.a(k) + 1.0, maxf(f.a(k), Development.skill_ceiling(f, k)))
	Fame.add(w, f, 1.5)
	Morale.bump(w, f, 5.0, "Faixa preta")
	var t := _pick(r, ["Recebeu a faixa preta de %s das mãos do professor, depois de anos de tatame." % art,
		"Faixa preta de %s: a graduação saiu num treino surpresa, com a academia lotada." % art])
	record(w, f, "faixa", "Faixa preta", t, "gold")


static func _grief(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	Morale.bump(w, f, -12.0, "Luto na família")
	var who := _pick(r, ["o avô", "a avó", "o pai", "um tio", "o primeiro treinador"])
	record(w, f, "luto", "Luto", "Perdeu %s. A academia decretou três dias sem treino." % who, "bad")
	var b := _bout_soon(w, f, 3)
	if b == null:
		return
	if w.is_user_fighter(f):
		Decisions.add(w, DECISION, f.id, "%s está de luto" % f.short_name(),
			"A luta está marcada e a cabeça está em casa.",
			[["Tira da luta", "A luta cai; a moral volta mais rápido."], ["Luta em homenagem", "Mantém a luta, com a moral lá embaixo."]],
			0, w.week, {"t": "luto", "b": b.id})
	elif r.randf() < 0.45:
		Career.cancel_bout(w, b, "%s saiu da luta por luto na família" % f.display_name(), f.id)


static func _police(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var fight := r.randf() < 0.55
	var t := ""
	if fight:
		t = _pick(r, ["Foi detido depois de uma briga na saída de uma boate. Pagou fiança e foi liberado.",
			"Discutiu com um segurança, a confusão foi parar na delegacia e o vídeo vazou.",
			"Acabou na delegacia depois de uma briga de trânsito. A comissão vai analisar o caso."])
	else:
		t = _pick(r, ["Foi parado em alta velocidade e perdeu a carteira de motorista.",
			"Foi multado por dirigir sem habilitação. O caso virou piada nas redes."])
	if f.is_female():
		t = t.replace("detido", "detida").replace("liberado", "liberada").replace("multado", "multada").replace("parado", "parada")
	Repute.add(w, f, -9.0 if fight else -4.0, -3.0 if fight else -1.0, "polícia")
	if fight:
		record(w, f, "policia", "Na delegacia", t, "bad", true)
	else:
		record(w, f, "transito", "No trânsito", t, "bad")
	if not fight:
		return
	var weeks := r.randi_range(4, 9)
	if w.is_user_fighter(f):
		Decisions.add(w, DECISION, f.id, "%s na delegacia" % f.short_name(),
			"A comissão abriu processo e pode suspender. Um bom advogado ajuda.",
			[["Pagar o advogado", "Custa 15 mil; a suspensão cai pela metade."], ["Deixar correr", "Sem gasto; a comissão decide sozinha."]],
			1, w.week + 1, {"t": "policia", "s": weeks})
	else:
		_suspend(w, f, weeks)


static func _suspend(w: GameWorld, f: Fighter, weeks: int) -> void:
	if weeks <= 0:
		return
	f.suspension = maxi(f.suspension, weeks)
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and b.week - w.week < weeks:
		Career.cancel_bout(w, b, "%s foi suspens%s pela comissão" % [f.display_name(), _ela(f, "o", "a")], f.id)


## A polêmica nas redes (1.56.0: tipos, consequências e a crise da equipe do jogador em Social).
static func _controversy(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	Social.controversy(w, f, r)


static func _viral(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	Fame.add(w, f, 4.0)
	Repute.add(w, f, 2.0, 0.0, "viral")
	var t := _pick(r, ["Um vídeo do treino viralizou: milhões de visualizações em dois dias.",
		"A entrevista de rua %s virou meme e o número de seguidores dobrou." % _ela(f, "dele", "dela"),
		"Um vídeo dançando no vestiário rodou o mundo."])
	record(w, f, "viral", "Viralizou", t, "good")
	Social.bump(f, 1.35)


static func _charity(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	Repute.add(w, f, 6.0, 2.0, "projeto social")
	Fame.add(w, f, 1.0)
	var home := f.city if f.city != "" else Bio.hometown(f)
	var t := _pick(r, ["Abriu um projeto social de luta para crianças em %s." % home,
		"Leiloou as luvas da última luta e doou tudo para um hospital de %s." % home,
		"Passou o fim de semana dando aula de graça na periferia de %s." % home])
	record(w, f, "social", "Projeto social", t, "good")


static func _infection(w: GameWorld, f: Fighter, _r: RandomNumberGenerator) -> void:
	record(w, f, "infeccao", "Infecção", "Pegou uma infecção de pele no tatame e teve de parar o treino.", "bad")
	Health.injure(w, f, "infeccao", "no tatame")


const ABROAD := {
	"striking": [["na Tailândia", ["chutes", "clinch"]], ["na Holanda", ["chutes", "potencia"]], ["num ginásio de boxe de Las Vegas", ["maos", "defesa"]]],
	"grappling": [["no Daguestão", ["queda", "por_cima"]], ["numa equipe de wrestling dos Estados Unidos", ["queda", "def_queda"]], ["no Rio de Janeiro, entre faixas pretas", ["finalizacao", "por_baixo"]]],
}


static func _abroad(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var st := f.avg(["maos", "chutes", "potencia", "clinch"])
	var gr := f.avg(["queda", "por_cima", "finalizacao", "por_baixo"])
	# Vai buscar o que falta.
	var opts: Array = ABROAD["grappling"] if st >= gr else ABROAD["striking"]
	var pick: Array = opts[r.randi_range(0, opts.size() - 1)]
	for k: String in pick[1]:
		f.attrs[k] = minf(f.a(k) + 1.0, maxf(f.a(k), Development.skill_ceiling(f, k)))
	record(w, f, "fora", "Temporada fora", "Passou um mês treinando %s para fechar o buraco do jogo." % String(pick[0]), "good")


static func _sponsor(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var brand := _pick(r, ["material esportivo", "bebida energética", "suplementos", "relógios", "aplicativo de apostas", "tênis", "carros"])
	Fame.add(w, f, 2.0)
	Morale.bump(w, f, 4.0, "Patrocínio novo")
	var t := "Fechou patrocínio com uma marca de %s." % brand
	if w.is_user_fighter(f):
		var amount := snappedf(Career.sponsor_of(f) * 10.0, 100.0)
		var cut := float(f.contract.get("cut", 0.2))
		var ut := w.user_team()
		if ut != null and amount * cut >= 100.0:
			ut.add_money(w.week, "Comissão: patrocínio de %s" % f.short_name(), amount * cut)
			t += " Sua comissão: %s." % Fmt.money(amount * cut)
	record(w, f, "patrocinio", "Patrocínio", t, "good")


# --- Luta de boxe -----------------------------------------------------------------------------

static func _boxing_offer(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var nm := NameGenerator.generate(r, _pick(r, ["us", "mx", "en", "us", "latam"]), {}, false)
	var opp := "%s %s" % [String(nm["first"]), String(nm["last"])]
	var purse := snappedf(pow(f.popularity / 10.0, 2.0) * 22000.0, 10000.0)
	if w.is_user_fighter(f):
		Decisions.add(w, DECISION, f.id, "Proposta de luta de boxe para %s" % f.short_name(),
			"Uma promotora de boxe quer %s contra o boxeador %s, daqui a três meses." % [f.short_name(), opp],
			[["Aceitar", "Bolsa de %s (sua comissão entra no caixa), cinco meses longe do MMA." % Fmt.money(purse)], ["Recusar", "Segue no MMA; quem gosta de dinheiro fica chateado."]],
			1, w.week + 2, {"t": "boxe", "opp": opp, "p": purse})
		return
	_boxing_book(w, f, opp, purse)


static func _boxing_book(w: GameWorld, f: Fighter, opp: String, purse: float) -> void:
	var wk := w.week + 12
	f.vida["box"] = {"wk": wk, "opp": opp, "p": purse}
	f.rest_until = maxi(f.rest_until, wk + 6)
	Fame.add(w, f, 3.0)
	record(w, f, "boxe", "Luta de boxe", "Vai trocar o octógono pelo ringue: luta de boxe contra %s em %s." % [opp, GameWorld.week_short(wk)], "gold", true)


## A luta de boxe acontece na semana marcada.
static func week(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.promo.has("legend_fee") and w.plays_ufc() and int(f.promo.get("legend_alert", 0)) != int(f.promo.n):
			if Matchmaker.ready_to_book(w, f, Matchmaker.BOOK_AHEAD):
				f.promo["legend_alert"] = int(f.promo.n)
				w.add_news("retorno", I18n.t("Já dá para marcar a luta de %s. Escolha um card a partir de %s na ficha do atleta.") % [f.display_name(), GameWorld.week_short(Matchmaker.free_from(w, f))], [f.id], true)
		var bx: Dictionary = f.vida.get("box", {})
		if bx.is_empty() or int(bx.get("wk", -1)) != w.week or bx.has("res") or f.retired:
			continue
		var r := _rng(w, f.id, "boxe")
		var p := clampf(0.25 + (f.a("maos") - 60.0) / 60.0 + (f.a("queixo") - 60.0) / 120.0, 0.12, 0.75)
		var won := r.randf() < p
		var ko := r.randf() < (0.35 if won else 0.3)
		bx["res"] = "V" if won else "D"
		f.vida["box"] = bx
		var purse := float(bx.get("p", 0.0))
		var t := ""
		if won:
			t = ("Nocauteou %s na luta de boxe e saiu do ringue chamando o próximo." if ko else "Venceu %s na decisão, na luta de boxe.") % String(bx["opp"])
			Fame.add(w, f, 6.0)
			Morale.bump(w, f, 8.0, "Venceu no boxe")
		else:
			t = ("Foi nocautead%s por %s na luta de boxe." % [_ela(f, "o", "a"), String(bx["opp"])]) if ko else ("Perdeu para %s na decisão, na luta de boxe, mas levou a bolsa." % String(bx["opp"]))
			Fame.add(w, f, 2.0)
			Morale.bump(w, f, -6.0, "Perdeu no boxe")
			if ko:
				f.rest_until = maxi(f.rest_until, w.week + 10)
		if w.is_user_fighter(f):
			var ut := w.user_team()
			var cut := float(f.contract.get("cut", 0.2))
			if ut != null and purse > 0.0:
				ut.add_money(w.week, "Comissão: luta de boxe de %s" % f.short_name(), purse * cut)
				t += " Sua comissão: %s." % Fmt.money(purse * cut)
		record(w, f, "boxe_res", "No ringue de boxe", t, "gold" if won else "bad", true)


# --- Greve, academia, faculdade ---------------------------------------------------------------

static func _holdout(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var weeks := r.randi_range(HOLD_MIN, HOLD_MAX)
	f.rest_until = maxi(f.rest_until, w.week + weeks)
	Repute.add(w, f, -2.0, 0.0, "greve")
	var t := _pick(r, ["Diz que só volta a lutar quando a organização melhorar a bolsa. A negociação está parada.",
		"Recusou a próxima luta e cobra contrato novo: \"Eu vendo os eventos, quero a minha parte\"."])
	record(w, f, "greve", "Greve por bolsa", t, "bad", true)


static func _own_gym(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var name := _pick(r, ["%s Fight Team", "Academia %s", "%s MMA", "Team %s"]) % f.last
	f.vida["gym"] = name
	record(w, f, "academia", "Academia própria", "Abriu a %s em %s. Por enquanto, continua lutando." % [name, f.city if f.city != "" else Bio.hometown(f)], "good")


static func _college(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	f.vida["grad"] = w.week
	Morale.bump(w, f, 3.0, "Formatura")
	var course := _pick(r, ["educação física", "fisioterapia", "direito", "administração", "nutrição", "engenharia"])
	record(w, f, "faculdade", "Formatura", "Formou-se em %s, entre um camp e outro." % course, "good")


# --- Decisões da equipe do jogador ------------------------------------------------------------

static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	var a: Dictionary = d.get("a", {})
	match String(a.get("t", "")):
		"filho":
			var b := w.bout(int(a.get("b", -1)))
			if i == 0:
				Morale.bump(w, f, 6.0, "Ficou com a família")
				if b != null and b.status == "marcada":
					Career.cancel_bout(w, b, "%s ficou em casa com o filho recém-nascido" % f.display_name(), f.id)
				return "%s fica com a família. A luta caiu." % f.short_name()
			Morale.bump(w, f, -4.0, "Longe do filho recém-nascido")
			return "%s viaja para a luta." % f.short_name()
		"luto":
			var b2 := w.bout(int(a.get("b", -1)))
			if i == 0:
				Morale.bump(w, f, 5.0, "Tempo para o luto")
				if b2 != null and b2.status == "marcada":
					Career.cancel_bout(w, b2, "%s saiu da luta por luto na família" % f.display_name(), f.id)
				return "%s sai da luta para ficar com a família." % f.short_name()
			Morale.bump(w, f, -4.0, "Luta de luto")
			return "%s mantém a luta, em homenagem." % f.short_name()
		"policia":
			var s := int(a.get("s", 6))
			if i == 0:
				var ut := w.user_team()
				if ut != null:
					ut.add_money(w.week, "Advogado de %s" % f.short_name(), -15000.0)
				_suspend(w, f, int(ceil(s / 2.0)))
				return "O advogado conseguiu reduzir: %d semanas de suspensão." % int(ceil(s / 2.0))
			_suspend(w, f, s)
			return "A comissão suspendeu %s por %d semanas." % [f.short_name(), s]
		"boxe":
			if i == 0:
				if f.bout_id >= 0:
					return "%s tem luta marcada; a proposta caiu." % f.short_name()
				_boxing_book(w, f, String(a.get("opp", "")), float(a.get("p", 0.0)))
				return "Fechado: %s vai lutar boxe." % f.short_name()
			if Persona.has(f, "mercenario"):
				Morale.bump(w, f, -6.0, "Perdeu a bolsa do boxe")
			return "Proposta recusada."
		"volta":
			if i == 0:
				_comeback(w, f)
				return "%s volta a treinar com a equipe." % f.short_name()
			f.vida["noback"] = w.week
			f.vida.erase("back_ask")
			f.retired = true
			return "%s fica aposentad%s." % [f.short_name(), _ela(f, "o", "a")]
	return ""


# --- Depois da carreira -----------------------------------------------------------------------

const PATHS := {"tecnico": "Técnico", "comentarista": "Comentarista", "academia": "Dono de academia", "negocios": "Empresário"}


static func path_name(f: Fighter) -> String:
	var p := String(f.vida.get("path", ""))
	if p == "comentarista" and f.is_female():
		return "Comentarista"
	if p == "academia" and f.is_female():
		return "Dona de academia"
	if p == "negocios" and f.is_female():
		return "Empresária"
	if p == "tecnico" and f.is_female():
		return "Técnica"
	return String(PATHS.get(p, ""))


## No dia em que para: o rumo que vai seguir.
static func on_retire(w: GameWorld, f: Fighter) -> void:
	if not f.is_pro():
		return
	var r := _rng(w, f.id, "rumo")
	var p := "negocios"
	var talk := f.popularity >= 45.0 or f.titles_won > 0
	if f.vida.has("gym") or r.randf() < 0.22:
		p = "academia"
	elif talk and r.randf() < 0.55:
		p = "comentarista"
	elif f.a("qi") >= 58.0 or f.level() >= 62:
		p = "tecnico"
	f.vida["path"] = p
	f.vida["path_wk"] = w.week
	if not f.vida.has("gym") and p == "academia":
		f.vida["gym"] = "%s %s" % [f.last, _pick(r, ["Fight Team", "MMA", "Academy"])]
	var t := ""
	match p:
		"comentarista":
			t = "Parou de lutar e vira comentarista das transmissões."
		"academia":
			t = "Parou de lutar e agora toca a %s." % String(f.vida["gym"])
		"tecnico":
			t = "Parou de lutar e quer ser técnic%s. Já está no mercado." % _ela(f, "o", "a")
		_:
			t = "Parou de lutar e foi cuidar dos negócios fora do esporte."
	var lg: Array = f.vida.get("log", [])
	lg.append([w.week, "rumo", path_name(f), t, ""])
	f.vida["log"] = lg


## Aposentadoria de verdade (Mundo real), pela ficha da lenda ou do elenco: "aposentou" [ano, mês]
## põe a parada na semana do anúncio e deixa a volta possível, como fora do jogo; "definitiva"
## fecha a porta (anúncio firme, saúde, cargo fixo fora do octógono). Sem a data, quem parou antes
## do jogo não volta (o comportamento de antes).
static func real_retirement(f: Fighter, d: Dictionary) -> void:
	if bool(d.get("definitiva", false)):
		f.vida["noback"] = -1
		return
	var ap: Variant = d.get("aposentou")
	if not (ap is Array) or (ap as Array).size() < 2:
		return
	f.retired_week = mini(-2, maxi(f.retired_week, History.week_of(ap)))
	f.vida["volta_real"] = 1


## Quem parou há algum tempo: o rumo de quem não tinha (saves antigos) e a volta.
static func _after(w: GameWorld, f: Fighter, y: int, m: int) -> void:
	# No novo recorte, aposentados documentados não retornam por sorteio.
	# O retorno deliberado do jogador continua em _comeback. Falecidos nunca retornam.
	if f.vida.get("catalogo_status", "") in ["aposentado_mma", "falecido", "inativo_na_promocao"] or preload("res://scripts/systems/real_catalog.gd").memorial_block(w,f):
		return
	if not f.is_pro() or (f.retired_week < 0 and not f.vida.has("volta_real")):
		return
	if not f.vida.has("path") and w.week - f.retired_week < 8:
		on_retire(w, f)
	var gone := w.week - f.retired_week
	if gone < 40 or gone > 170 or f.vida.has("back") or f.vida.has("noback"):
		return
	var age := f.age(y, m)
	if age > 41 or (f.popularity < 34.0 and f.titles_won == 0):
		return
	var r := _rng(w, f.id, "volta")
	var p := 0.006 + (0.006 if Persona.has(f, "guerreiro") or Persona.has(f, "mercenario") else 0.0)
	if f.vida.has("volta_real"):
		# Quem anunciou a parada sem fechar a porta volta mais (bolsa grande, luta de despedida).
		p += 0.012
	if r.randf() >= p:
		return
	if w.is_user_fighter(f):
		Decisions.add(w, DECISION, f.id, "%s quer voltar a lutar" % f.short_name(),
			"Já faz %s que parou. Diz que a vontade voltou." % Fmt.plural(int(gone / 4.33), "mês", "meses"),
			[["Topar a volta", "Volta para a equipe e treina para a primeira luta."], ["Não", "Fica aposentad%s." % _ela(f, "o", "a")]], 1, w.week + 2, {"t": "volta"})
		f.retired = false
		f.rest_until = maxi(f.rest_until, w.week + 10)
		f.vida["back_ask"] = w.week
		return
	_comeback(w, f)


static func _comeback(w: GameWorld, f: Fighter) -> void:
	if preload("res://scripts/systems/real_catalog.gd").memorial_block(w,f):
		return
	f.retired = false
	f.vida["back"] = w.week
	if f.vida.has("volta_real") and not w.is_user_fighter(f):
		# Volta de verdade costuma ser curta: umas lutas e a decisão de novo (_after_return).
		f.vida["back_n"] = _rng(w, f.id, "volta_n").randi_range(1, 3)
		f.vida["back_f"] = f.fights()
	f.vida.erase("back_ask")
	f.rest_until = maxi(f.rest_until, w.week + 10)
	f.condition = minf(f.condition, 70.0)
	Fame.add(w, f, 5.0)
	record(w, f, "volta", "A volta", "Anuncia a volta depois de %s parad%s: \"Ainda tenho lenha para queimar\"." % [Fmt.plural(int((w.week - f.retired_week) / 4.33), "mês", "meses"), _ela(f, "o", "a")], "gold", true)


## Fim do retorno combinado: quem ganhou a maioria e ainda tem idade assina de novo e segue;
## quem não, para de vez (a porta fecha).
static func _after_return(w: GameWorld, f: Fighter, y: int, m: int) -> void:
	var done := f.fights() - int(f.vida.get("back_f", f.fights()))
	if done < int(f.vida["back_n"]) or f.bout_id >= 0:
		return
	var wins := 0
	for i in range(maxi(0, f.history.size() - done), f.history.size()):
		if String((f.history[i] as Dictionary).get("res", "")) == "V":
			wins += 1
	f.vida.erase("back_n")
	f.vida.erase("back_f")
	if wins * 2 > done and f.age(y, m) <= 39:
		record(w, f, "volta", "Fica de vez", "Gostou da volta e assina por mais lutas.", "gold", false)
		return
	f.vida["noback"] = w.week
	Development.retire(w, f)


## Volta pedida e recusada pela padrão: devolve à aposentadoria (a decisão pôs `retired` falso
## para a decisão não sumir).
static func clear_ask(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.vida.has("back_ask") and Decisions.find(w, DECISION, f.id).is_empty() and not f.vida.has("back"):
			f.vida.erase("back_ask")
			f.retired = true


## Ex-lutadores que viraram técnicos entram no mercado de staff (modo empresário).
static func _coaches(w: GameWorld) -> void:
	if w.is_president() or w.user_team() == null:
		return
	var hired := {}
	for s: Dictionary in w.user_team().staff:
		if s.has("ex"):
			hired[int(s["ex"])] = true
	var y := w.year()
	var m := w.month()
	var added := 0
	for f: Fighter in w.fighters.values():
		if added >= 2:
			break
		if not f.retired or String(f.vida.get("path", "")) != "tecnico" or hired.has(f.id):
			continue
		if w.week - f.retired_week > 260 or f.level() < 55:
			continue
		var role := _role_for(f)
		var q := clampf(f.level() * 0.8 + f.a("qi") * 0.15 + f.titles_won * 3.0, 30.0, 86.0)
		var r := _rng(w, f.id, "tecnico")
		var s := StaffMarket.make(w, role, q, r)
		s["name"] = f.display_name()
		s["nation"] = f.nation
		s["fem"] = f.is_female()
		s["age"] = f.age(y, m)
		s["ex"] = f.id
		s["face"] = f.face_seed
		s["eth"] = f.eth
		w.staff_market.append(s)
		added += 1


static func _role_for(f: Fighter) -> String:
	var st := f.avg(["maos", "chutes", "potencia", "clinch"])
	var wr := f.avg(["queda", "def_queda", "por_cima"])
	var jj := f.avg(["finalizacao", "por_baixo", "def_finalizacao"])
	if f.base == "boxe":
		return "boxe"
	if f.base == "muay_thai":
		return "muaythai"
	if jj >= wr and jj >= st:
		return "jiujitsu"
	if wr >= st:
		return "wrestling"
	return "striking"


## Um dos comentaristas mais conhecidos (a bancada reveza nas prévias do Combate).
static func pundit(w: GameWorld) -> Fighter:
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.retired and String(f.vida.get("path", "")) == "comentarista")
	if lst.is_empty():
		return null
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity or (a.popularity == b.popularity and a.id < b.id))
	lst = lst.slice(0, 4)
	return lst[absi(hash([w.seed, w.week, "bancada"])) % lst.size()]


# --- Calendário de verdade --------------------------------------------------------------------

## Ramadã: começa em 8 fev 2027 e anda um ano lunar (354,37 dias) por vez; dura 30 dias.
const RAMADAN_2027 := {"year": 2027, "month": 2, "day": 8, "hour": 12, "minute": 0, "second": 0}
const LUNAR_YEAR := 354.367
const RAMADAN_CULT := {"dag": 0.9, "chech": 0.9, "afg": 0.7, "af": 0.7, "persian": 0.5, "tj": 0.7, "maghreb": 0.6, "arab": 0.6, "gulf": 0.7,
	"dz": 0.6, "eg": 0.6, "ma": 0.6, "tn": 0.5, "sn": 0.5, "ml": 0.5, "uz": 0.5, "kz": 0.3, "tatar": 0.35, "alb": 0.25, "ba": 0.3, "tr": 0.35}


static func in_ramadan(wk: int) -> bool:
	var day := float(GameWorld._unix_of(wk, 5) - int(Time.get_unix_time_from_datetime_dict(RAMADAN_2027))) / 86400.0
	return fposmod(day, LUNAR_YEAR) < 30.0


static func observes(f: Fighter) -> bool:
	if f.vida.has("ram"):
		return bool(f.vida["ram"])
	var p := float(RAMADAN_CULT.get(Bio.culture(f), 0.0))
	var fam := Bio.family_culture(f)
	if fam != "":
		p = maxf(p, float(RAMADAN_CULT.get(fam, 0.0)) * 0.8)
	if p <= 0.0:
		return false
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "ramada"])
	return r.randf() < p


## Não marca luta no Ramadã para quem jejua.
static func blocked(f: Fighter, wk: int) -> bool:
	return in_ramadan(wk) and observes(f)


## As datas fixas do UFC: [mês, primeiro dia, último dia, cidade, país, tag, pay-per-view].
const FIXED := [
	[7, 4, 17, "Las Vegas", "USA", "ifw", true],
	[9, 8, 21, "Cidade do México", "MEX", "noche", false],
	[10, 18, 31, "Abu Dhabi", "UAE", "abu", true],
	[11, 1, 14, "Nova York", "USA", "nyc", true],
]
const TAGS := {"ifw": "Semana Internacional da Luta", "noche": "a Noche, a festa da independência mexicana", "abu": "a temporada anual de Abu Dhabi", "nyc": "a noite do Madison Square Garden"}


## O sábado da semana cai no recesso de fim de ano (sem UFC)?
static func holiday(wk: int) -> bool:
	var d := GameWorld.date_of(wk, 5)
	var mo := int(d["month"])
	var dy := int(d["day"])
	return (mo == 12 and dy >= 21) or (mo == 1 and dy <= 3)


## A data fixa da semana (ou []).
static func fixed_of(wk: int) -> Array:
	var d := GameWorld.date_of(wk, 5)
	for it: Array in FIXED:
		if int(d["month"]) == int(it[0]) and int(d["day"]) >= int(it[1]) and int(d["day"]) <= int(it[2]):
			return it
	return []


## A frase da data especial de um evento ("" se não tem).
static func event_tag(ev: FightEvent) -> String:
	if ev == null or ev.tier != 2:
		return ""
	var fx := fixed_of(ev.week)
	if fx.is_empty() or String(fx[3]) != ev.city:
		return ""
	return String(TAGS.get(String(fx[5]), ""))


## Cidade de uma noite do UFC: data fixa, ou a casa em Las Vegas em quase metade das Fight Nights.
## Devolve [cidade, país] ou [] para manter a sorteada.
static func ufc_city(w: GameWorld, wk: int, ppv: bool) -> Array:
	var fx := fixed_of(wk)
	if not fx.is_empty():
		return [String(fx[3]), String(fx[4])]
	if ppv:
		return []
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, wk, "sede"])
	return ["Las Vegas", "USA"] if r.randf() < 0.45 else []


## Linhas para os bastidores do Combate: Ramadã e o que a vida aprontou.
static func gossip_lines(w: GameWorld) -> Array:
	var out: Array = []
	if in_ramadan(w.week) and not in_ramadan(w.week - 1):
		var who: Array = []
		for f: Fighter in w.fighters.values():
			if not f.retired and f.is_pro() and w.rank_of(f) >= 0 and w.rank_of(f) <= 10 and observes(f):
				who.append(f)
		who.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
		if who.size() >= 2:
			out.append({"k": "fato", "t": "Começa o Ramadã: %s e %s só voltam a lutar depois do Eid." % [(who[0] as Fighter).display_name(), (who[1] as Fighter).display_name()], "f": [(who[0] as Fighter).id, (who[1] as Fighter).id]})
		elif who.size() == 1:
			out.append({"k": "fato", "t": "Começa o Ramadã: %s só volta a lutar depois do Eid." % (who[0] as Fighter).display_name(), "f": [(who[0] as Fighter).id]})
	return out


# --- Laços entre lutadores --------------------------------------------------------------------
# Irmãos (o mais novo herda sobrenome, cidade e equipe), o treinador principal de cada equipe, os
# grupos de origem (quem é do Daguestão e da Chechênia não aceita lutar entre si, como na vida
# real) e a equipe que cobra a derrota de um companheiro.

## Chance de um lutador novo da safra ser irmão de alguém que já luta.
const SIBLING_P := 0.05
## Grupos de origem que não se enfrentam (fora de disputa de cinturão).
const CLAN := ["dag", "chech"]


static func siblings(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for id: Variant in f.vida.get("sib", []):
		var s := w.fighter(int(id))
		if s != null:
			out.append(s)
	return out


static func are_siblings(fa: Fighter, fb: Fighter) -> bool:
	return (fa.vida.get("sib", []) as Array).has(fb.id)


static func same_clan(fa: Fighter, fb: Fighter) -> bool:
	var ca := Bio.culture(fa)
	return ca in CLAN and ca == Bio.culture(fb)


## Faz de `young` o irmão (ou irmã) mais novo de `old`.
static func make_siblings(w: GameWorld, old: Fighter, young: Fighter) -> void:
	young.last = old.last
	young.family_first = old.family_first
	young.city = old.city
	young.look["cu"] = old.look.get("cu", young.look.get("cu", ""))
	var a: Array = old.vida.get("sib", [])
	if not a.has(young.id):
		a.append(young.id)
	old.vida["sib"] = a
	var b: Array = young.vida.get("sib", [])
	if not b.has(old.id):
		b.append(old.id)
	young.vida["sib"] = b
	if old.team_id >= 0 and not w.is_user_fighter(old) and not w.is_user_fighter(young) and young.team_id != old.team_id:
		young.team_id = old.team_id
		Alumni.joined(w, young)


## Quem pode ser o irmão mais velho do novato: mesmo sexo, mesmo país e mesma origem, mais velho.
static func _older_for(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> Fighter:
	var y := w.year()
	var m := w.month()
	var pool: Array = []
	for o: Fighter in w.fighters.values():
		if o.id == f.id or o.retired or o.sex != f.sex or o.nation != f.nation or o.eth != f.eth:
			continue
		if not (o.vida.get("sib", []) as Array).is_empty() or RealWorld.is_real_fighter(o):
			continue
		var gap := o.age(y, m) - f.age(y, m)
		if gap >= 2 and gap <= 12 and o.is_pro():
			pool.append(o)
	if pool.is_empty():
		return null
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	return pool[r.randi_range(0, pool.size() - 1)]


## Novato da safra: às vezes é o irmão de alguém que já luta.
static func on_new_fighter(w: GameWorld, f: Fighter) -> void:
	var r := _rng(w, f.id, "irmao")
	if r.randf() >= SIBLING_P:
		return
	var o := _older_for(w, f, r)
	if o == null:
		return
	make_siblings(w, o, f)
	var who := "irmã" if f.is_female() else "irmão"
	var t := "%s, %s mais nov%s de %s, começa a carreira%s." % [f.display_name(), who, "a" if f.is_female() else "o", o.display_name(),
		(" na mesma equipe" if f.team_id >= 0 and f.team_id == o.team_id else "")]
	if w.is_user_fighter(o):
		w.add_news("equipe", t + " Está no mercado.", [f.id, o.id], true)
	elif notable(w, o):
		w.add_news("vida", t, [f.id, o.id])
		var lg: Array = o.vida.get("log", [])
		lg.append([w.week, "irmao", "Família no MMA", "%s, %s mais nov%s, começou a lutar." % [f.display_name(), who, "a" if f.is_female() else "o"], "good"])
		o.vida["log"] = lg


## Mundo novo: algumas famílias de lutadores desde o começo.
static func seed_families(w: GameWorld) -> void:
	var ids: Array = w.fighters.keys()
	ids.sort()
	var made := 0
	# As lendas feitas à mão não trocam de nome.
	var lore: Array = (w.lore.get("ids", {}) as Dictionary).values()
	for fid: int in ids:
		var f: Fighter = w.fighters[fid]
		if f.retired or not (f.vida.get("sib", []) as Array).is_empty() or lore.has(fid) or RealWorld.is_real_fighter(f):
			continue
		var r := _rng(w, f.id, "familia")
		if r.randf() >= 0.025:
			continue
		var o := _older_for(w, f, r)
		if o == null:
			continue
		make_siblings(w, o, f)
		made += 1


## O treinador principal de uma equipe (o da academia do jogador é o técnico de striking ou de
## wrestling contratado). Nome fixo por equipe, sem gastar sorteio.
static func head_coach(w: GameWorld, t: Team) -> String:
	if t == null:
		return ""
	if t.is_user:
		for role: String in ["striking", "wrestling", "jiujitsu", "boxe", "muaythai"]:
			var s := t.staff_of(role)
			if not s.is_empty():
				return String(s["name"])
		return ""
	if t.has_meta("coach"):
		return String(t.get_meta("coach"))
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, t.id, t.name, "treinador"])
	var origin := NameGenerator.pick_origin(r, t.nation)
	var nm := NameGenerator.generate(r, String(origin["c"]), {}, false, null, t.nation, NameGenerator.recall(w, {"eth": origin.eth, "city": t.city, "born": 1974}))
	var full := (String(nm["last"]) + " " + String(nm["first"])) if bool(nm.get("family_first", false)) else (String(nm["first"]) + " " + String(nm["last"]))
	t.set_meta("coach", full)
	return full


## Os companheiros de equipe em atividade, do mais conhecido para o menos.
static func teammates(w: GameWorld, f: Fighter) -> Array:
	if f.team_id < 0:
		return []
	var out: Array = w.team_fighters(f.team_id).filter(func(o: Fighter) -> bool: return o.id != f.id and not o.retired and o.is_pro())
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	return out


## Conterrâneos de destaque (mesma região, senão a mesma cidade), fora da equipe.
static func countrymen(w: GameWorld, f: Fighter, n: int = 3) -> Array:
	var reg := Bio.region(f)
	var out: Array = []
	for o: Fighter in w.fighters.values():
		if o.id == f.id or o.retired or not o.is_pro() or o.nation != f.nation or (f.team_id >= 0 and o.team_id == f.team_id):
			continue
		if (reg != "" and Bio.region(o) == reg) or (reg == "" and o.city != "" and o.city == f.city):
			if o.popularity >= 25.0 or w.rank_of(o) >= 0:
				out.append(o)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	return out.slice(0, n)


## Depois de cada luta: a equipe de quem perdeu cobra a derrota, e o cinturão de um levanta a
## academia inteira.
static func after_fight(w: GameWorld, b: Bout, winner_id: int, champ_before: int) -> void:
	if winner_id < 0:
		return
	var wf := w.fighter(winner_id)
	var lf := w.fighter(b.other(winner_id))
	if wf == null or lf == null or not lf.is_pro():
		return
	var ev := w.event(b.event_id)
	if ev == null or ev.tier < 1:
		return
	# O companheiro de equipe da mesma categoria quer a revanche pela equipe.
	for o: Fighter in teammates(w, lf):
		if o.division == wf.division and o.id != wf.id and w.rank_of(o) >= 0 and (wf.team_id < 0 or o.team_id != wf.team_id):
			Rivalry.add(w, o, wf, 10.0 if same_clan(o, lf) or are_siblings(o, lf) else 6.0, "derrota do companheiro de equipe")
			break
	# Cinturão novo: a academia inteira comemora.
	if b.title and champ_before != winner_id:
		for o: Fighter in teammates(w, wf):
			Morale.bump(w, o, 3.0, "Companheiro de equipe campeão")
	# Irmão que perde: o outro sente.
	for s: Fighter in siblings(w, lf):
		if not s.retired:
			Morale.bump(w, s, -3.0, "Derrota do irmão")


## Uma frase para as matérias: quem estava no córner.
static func corner_line(w: GameWorld, f: Fighter) -> String:
	for s: Fighter in siblings(w, f):
		if not s.retired and s.is_pro():
			return "No córner, %s, %s." % [s.display_name(), "irmã e companheira de treino" if s.is_female() else "irmão e companheiro de treino"]
	var mates := teammates(w, f)
	var coach := head_coach(w, w.team(f.team_id))
	if not mates.is_empty() and (mates[0] as Fighter).popularity >= 40.0:
		return "No córner, o treinador %s e %s, %s de equipe." % [coach, (mates[0] as Fighter).display_name(), "companheira" if (mates[0] as Fighter).is_female() else "companheiro"] if coach != "" else "No córner, %s, %s de equipe." % [(mates[0] as Fighter).display_name(), "companheira" if (mates[0] as Fighter).is_female() else "companheiro"]
	if coach != "":
		return "No córner, o treinador %s." % coach
	return ""
