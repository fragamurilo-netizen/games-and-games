class_name Rivalry
extends RefCounted
## Rivalidades e revanches. Uma rivalidade é um par de lutadores com "calor" de 0 a 100 e o
## motivo que mais pesou (`GameWorld.rivalries`). Ela nasce de luta apertada (decisão dividida,
## empate), de disputa de cinturão, de zebra, de quem não bateu o peso, de provocação pública e de
## briga na coletiva; esfria sozinha com o tempo e quando um dos dois abre dois de vantagem.
##
## Para que serve:
## - vende a luta (entra no termômetro, `Hype`);
## - libera a revanche imediata, que sem isso ninguém aceita (`rematch_ok`);
## - mexe com a moral: ganhar do rival vale mais, perder dói mais;
## - as equipes aceitam mais fácil uma luta contra o rival.
## Só guarda rivalidade de quem importa (ranqueado até o 40º, da equipe do jogador ou seguido),
## para o save não inchar.

## Calor a partir do qual a revanche imediata sai.
const REMATCH_HEAT := 34.0
## Calor a partir do qual vira notícia e aparece como "Rivalidade".
const NAMED := 38.0
const LEVELS := [[70.0, "Guerra declarada"], [38.0, "Rivalidade"], [20.0, "Tem história"], [0.0, "Faísca"]]
const CALLOUTS := [
	"%s provoca %s: \"Ele sabe onde me encontrar. Assina logo.\"",
	"%s não perdoa %s: \"Está fugindo de mim há meses.\"",
	"%s manda recado para %s: \"Esse lugar no ranking é emprestado.\"",
	"%s chama %s para a luta: \"Um de nós dois está sobrando nessa categoria.\"",
	"%s debocha de %s nas redes: \"Ganhou de quem até hoje?\"",
]
const CALLOUTS_F := [
	"%s provoca %s: \"Ela sabe onde me encontrar. Assina logo.\"",
	"%s não perdoa %s: \"Está fugindo de mim há meses.\"",
	"%s manda recado para %s: \"Esse lugar no ranking é emprestado.\"",
	"%s chama %s para a luta: \"Uma de nós duas está sobrando nessa categoria.\"",
	"%s debocha de %s nas redes: \"Ganhou de quem até hoje?\"",
]


static func key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


static func entry(w: GameWorld, a: int, b: int) -> Dictionary:
	return w.rivalries.get(key(a, b), {})


static func heat(w: GameWorld, fa: Fighter, fb: Fighter) -> float:
	if fa == null or fb == null:
		return 0.0
	return float(entry(w, fa.id, fb.id).get("heat", 0.0))


## Quanto a rivalidade aproxima os dois no casamento de lutas (em posições de ranking): pouco na
## faísca, muito na guerra declarada.
static func pull(w: GameWorld, fa: Fighter, fb: Fighter) -> float:
	var h := heat(w, fa, fb)
	return h * (0.06 if h < 20.0 else 0.2)


static func label(h: float) -> String:
	for lv: Array in LEVELS:
		if h >= float(lv[0]):
			return String(lv[1])
	return "Faísca"


## Vale guardar? Só quando um dos dois é nome do ranking, da equipe do jogador ou seguido.
static func _matters(w: GameWorld, fa: Fighter, fb: Fighter) -> bool:
	for f: Fighter in [fa, fb]:
		if w.is_user_fighter(f) or w.is_followed(f):
			return true
		var r := w.rank_of(f)
		if r >= 0 and r <= 40:
			return true
	return false


## Esquenta (ou cria) a rivalidade. `why` vira o motivo quando é o maior empurrão até aqui.
## Devolve true quando ela passa a ter nome (cruzou `NAMED`).
static func add(w: GameWorld, fa: Fighter, fb: Fighter, amount: float, why: String, end_why: String = "", story: String = "") -> bool:
	if fa == null or fb == null or fa.id == fb.id or amount == 0.0:
		return false
	var k := key(fa.id, fb.id)
	var e: Dictionary = w.rivalries.get(k, {})
	if e.is_empty():
		if amount < 8.0 or not _matters(w, fa, fb):
			return false
		e = {"heat": 0.0, "why": why, "since": w.week, "last": w.week, "top": 0.0}
	var before := float(e["heat"])
	# Quanto mais quente, mais difícil esquentar: ninguém vive no 100.
	if amount > 0.0:
		amount *= clampf(1.0 - before / 125.0, 0.3, 1.0)
	e["heat"] = clampf(before + amount, 0.0, 100.0)
	e["last"] = w.week
	e["pk"] = maxf(float(e.get("pk", 0.0)), float(e["heat"]))
	if amount >= float(e.get("top", 0.0)) and why != "":
		e["why"] = why
		e["top"] = amount
	# 1.68: cada empurrão vira um capítulo da história dos dois (a página da rivalidade conta).
	chapter(w, e, story if story != "" else (_cap(why) if amount > 0.0 else ""))
	if float(e["heat"]) < 4.0:
		w.rivalries.erase(k)
		archive(w, fa, fb, e, end_why if end_why != "" else "esfriou")
		return false
	w.rivalries[k] = e
	return before < NAMED and float(e["heat"]) >= NAMED


## Capítulos guardados por rivalidade (os mais recentes).
const LOG_MAX := 8


## Escreve um capítulo na história dos dois ([semana, texto]); o mesmo assunto repetido na mesma
## quinzena não vira outro capítulo.
static func chapter(w: GameWorld, e: Dictionary, text: String) -> void:
	if text == "":
		return
	var lg: Array = e.get("log", [])
	if not lg.is_empty():
		var last: Array = lg.back()
		if String(last[1]) == text and w.week - int(last[0]) <= 2:
			return
	lg.append([w.week, text])
	if lg.size() > LOG_MAX:
		lg = lg.slice(lg.size() - LOG_MAX)
	e["log"] = lg


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else ""


## A história dos dois, do mais recente para o mais antigo: [[semana, texto], ...]. Vale para a
## rivalidade viva e, se ela acabou, para o que ficou no arquivo de `fa`.
static func chapters(w: GameWorld, fa: Fighter, fb: Fighter) -> Array:
	var lg: Array = entry(w, fa.id, fb.id).get("log", [])
	if lg.is_empty():
		lg = archived(fa, fb.id).get("log", [])
	var out := lg.duplicate()
	out.reverse()
	return out


## O que ficou no arquivo de `f` sobre o rival `oid` ({} se nada).
static func archived(f: Fighter, oid: int) -> Dictionary:
	for it: Dictionary in f.rivals_past:
		if int(it.get("o", -1)) == oid:
			return it
	return {}


## As rivalidades vivas do mundo, da mais quente para a mais fria: [[Fighter, Fighter, entrada], ...].
static func hottest(w: GameWorld, min_heat: float = 20.0) -> Array:
	var out: Array = []
	for k: String in w.rivalries:
		var e: Dictionary = w.rivalries[k]
		if float(e.get("heat", 0.0)) < min_heat:
			continue
		var parts := k.split(":")
		var fa := w.fighter(int(parts[0]))
		var fb := w.fighter(int(parts[1]))
		if fa != null and fb != null:
			out.append([fa, fb, e])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]["heat"]) > float(y[2]["heat"]))
	return out


# --- O jogador mexe na rivalidade (1.68) ------------------------------------------------------

## Semanas entre um movimento do jogador e o próximo na mesma rivalidade.
const ACT_WEEKS := 4
## Quanto custa o vídeo de lançamento da rivalidade (presidente).
const PROMO_COST := 40000.0
const STOKE_LINES := [
	"Pode marcar o dia, %s. Vou terminar o que a gente começou.",
	"%s fala muito para quem nunca me encarou de verdade.",
	"Cada entrevista que %s dá é mais um motivo para eu treinar dobrado.",
	"Ninguém nessa categoria me tira do sério como %s. E isso vai custar caro para alguém.",
]


## Semanas que faltam para o jogador poder mexer de novo nesta rivalidade (0: pode agora).
static func act_wait(w: GameWorld, fa: Fighter, fb: Fighter) -> int:
	var e := entry(w, fa.id, fb.id)
	if e.is_empty() or not e.has("act"):
		return 0
	return maxi(0, int(e["act"]) + ACT_WEEKS - w.week)


static func _mark_act(w: GameWorld, fa: Fighter, fb: Fighter) -> void:
	var e := entry(w, fa.id, fb.id)
	if not e.is_empty():
		e["act"] = w.week


## Empresário: o atleta da casa bota lenha (provoca nas redes). Esquenta, dá fama e vende a luta;
## na noite, rivalidade quente tira o sangue-frio dos dois.
static func stoke(w: GameWorld, me: Fighter, o: Fighter) -> void:
	var line := String(STOKE_LINES[absi(hash([me.id, o.id, w.week, "lenha"])) % STOKE_LINES.size()]) % o.short_name()
	if add(w, me, o, 12.0, "provocação de %s" % me.short_name(), "", "%s botou lenha: \"%s\"" % [me.short_name(), line]):
		_announce(w, me, o, "provocação de %s" % me.short_name())
	Fame.add(w, me, 1.0)
	Social.callout(w, me, o, "%s provoca %s: \"%s\"" % [me.display_name(), o.display_name(), line])
	_mark_act(w, me, o)


## Empresário: o atleta baixa o tom. A rivalidade esfria (pode acabar em paz).
static func cool(w: GameWorld, me: Fighter, o: Fighter) -> void:
	_mark_act(w, me, o)
	add(w, me, o, -14.0, "", "paz", "%s baixou o tom e elogiou %s em entrevista" % [me.short_name(), o.short_name()])


## Presidente: o vídeo da rivalidade antes da luta marcada. Custa, esquenta e vende.
static func promo(w: GameWorld, fa: Fighter, fb: Fighter) -> void:
	var t := w.user_team()
	if t != null:
		t.add_money(w.week, "Vídeo da rivalidade (%s vs %s)" % [fa.short_name(), fb.short_name()], -PROMO_COST)
	add(w, fa, fb, 10.0, "", "", "%s lançou o vídeo da rivalidade: as farpas dos dois rodaram o mundo" % w.league_name())
	_mark_act(w, fa, fb)


## A luta marcada entre os dois, se houver.
static func booked(w: GameWorld, fa: Fighter, fb: Fighter) -> Bout:
	if fa.bout_id < 0 or fa.bout_id != fb.bout_id:
		return null
	var b := w.bout(fa.bout_id)
	return b if b != null and b.status == "marcada" else null


## Rivais de `f`, do mais quente para o mais frio: [[Fighter, entrada], ...].
static func of(w: GameWorld, f: Fighter, min_heat: float = 12.0) -> Array:
	var out: Array = []
	var me := str(f.id)
	for k: String in w.rivalries:
		var parts := k.split(":")
		if parts[0] != me and parts[1] != me:
			continue
		var e: Dictionary = w.rivalries[k]
		if float(e.get("heat", 0.0)) < min_heat:
			continue
		var o := w.fighter(int(parts[1] if parts[0] == me else parts[0]))
		if o != null:
			out.append([o, e])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]["heat"]) > float(y[1]["heat"]))
	return out


## Lutas no jogo entre os dois, do ponto de vista de `f`: [vitórias, derrotas, empates].
static func h2h(f: Fighter, opp_id: int) -> Array:
	var r := [0, 0, 0]
	for h: Dictionary in f.history:
		if int(h.get("opp", -1)) != opp_id:
			continue
		var res := String(h.get("res", ""))
		if res == "V":
			r[0] += 1
		elif res == "D":
			r[1] += 1
		elif res == "E":
			r[2] += 1
	return r


static func meetings(f: Fighter, opp_id: int) -> int:
	var r := h2h(f, opp_id)
	return int(r[0]) + int(r[1]) + int(r[2])


## "2 a 1" (vitórias de `f` primeiro), com empate quando houve.
static func h2h_text(f: Fighter, opp_id: int) -> String:
	var r := h2h(f, opp_id)
	if int(r[0]) + int(r[1]) + int(r[2]) == 0:
		return ""
	var t := "%d a %d" % [int(r[0]), int(r[1])]
	if int(r[2]) > 0:
		t += " e %s" % Fmt.plural(int(r[2]), "empate", "empates")
	return t


## Como se chama o próximo encontro: "" (primeira vez), "Revanche", "Trilogia", "Quarta luta".
static func rematch_kind(fa: Fighter, fb: Fighter) -> String:
	var n := meetings(fa, fb.id)
	if n <= 0:
		return ""
	if n == 1:
		return "Revanche"
	if n == 2:
		return "Trilogia"
	return "%s luta" % ["Quarta", "Quinta", "Sexta"][mini(n - 3, 2)]


static func _last_between(fa: Fighter, fb: Fighter) -> Dictionary:
	for i in range(fa.history.size() - 1, -1, -1):
		var h: Dictionary = fa.history[i]
		if int(h.get("opp", -1)) == fb.id:
			return h
	return {}


## A última luta entre os dois foi apertada? (empate, decisão dividida ou majoritária)
static func last_was_close(fa: Fighter, fb: Fighter) -> bool:
	var h := _last_between(fa, fb)
	if h.is_empty():
		return false
	if String(h.get("res", "")) == "E":
		return true
	var d := String(h.get("detail", ""))
	return d.contains("dividida") or d.contains("majorit")


## Revanche imediata: só sai quando há motivo (luta apertada, rivalidade quente, ou o cinturão
## trocou de mão e o ex-campeão tinha defesas).
static func rematch_ok(w: GameWorld, fa: Fighter, fb: Fighter) -> bool:
	# Depois da trilogia o assunto está encerrado: só outra luta apertada pede a quarta, e a
	# quinta em seguida ninguém compra.
	var n := meetings(fa, fb.id)
	if n >= 4:
		return false
	if n >= 3:
		return last_was_close(fa, fb)
	if last_was_close(fa, fb) or heat(w, fa, fb) >= REMATCH_HEAT:
		return true
	var h := _last_between(fa, fb)
	return not h.is_empty() and bool(h.get("title", false)) and bool(h.get("dethroned", false))


## Depois da luta (chamado em Career.resolve, com o histórico já escrito).
static func after_fight(w: GameWorld, b: Bout, winner_id: int, champ_before: int, ra: int, rb: int) -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if fa == null or fb == null:
		return
	var method := String(b.result.get("method", "DEC"))
	var n := meetings(fa, fb.id)
	var gain := 0.0
	var why := ""
	var close := last_was_close(fa, fb)
	if winner_id < 0:
		gain += 22.0
		why = "empate que não resolveu nada"
	elif close:
		gain += 26.0
		why = "decisão apertada que um dos lados não engoliu"
	if b.title or b.interim:
		gain += 12.0
		if why == "":
			why = "disputa de cinturão"
	if winner_id >= 0 and champ_before >= 0 and champ_before != winner_id and b.title:
		gain += 8.0
		why = "o cinturão trocou de mão entre os dois"
	var rw := ra if winner_id == b.a else rb
	var rl := rb if winner_id == b.a else ra
	if winner_id >= 0 and rl >= 1 and rl <= 15 and (rw < 0 or rw - rl >= 8):
		gain += 10.0
		if why == "":
			why = "zebra que o favorito quer apagar"
	if not (b.weigh.get("missed", []) as Array).is_empty():
		gain += 10.0
		if why == "":
			why = "um deles não bateu o peso"
	if Persona.hothead(fa) or Persona.hothead(fb):
		gain += 6.0
	if n >= 2:
		gain += 12.0
		if why == "":
			why = "já se enfrentaram %d vezes" % n
	gain = minf(gain, 34.0)
	# Quem abre dois de vantagem encerra o assunto, e a trilogia decidida também.
	var r := h2h(fa, fb.id)
	var end_why := ""
	if absi(int(r[0]) - int(r[1])) >= 2:
		gain = -30.0
		why = ""
		end_why = "abriu dois de vantagem"
	elif n >= 3 and winner_id >= 0 and not close:
		gain = -22.0
		why = ""
		end_why = "a trilogia decidiu"
	elif gain == 0.0 and not entry(w, fa.id, fb.id).is_empty():
		gain = 6.0 if method == "DEC" else -8.0
	# 1.68: a luta entra na história dos dois. E rivalidade com nome às vezes acaba em abraço:
	# depois de uma guerra (ou de um nocaute), quem não é esquentado reconhece o outro.
	var story := _fight_story(w, b, winner_id)
	var respect := false
	var hb := heat(w, fa, fb)
	var hots := int(Persona.hothead(fa)) + int(Persona.hothead(fb))
	if winner_id >= 0 and hb >= 30.0 and hots < 2:
		var chance := 22 + (18 if method != "DEC" or close else 0) + (15 if Persona.has(fa, "humilde") or Persona.has(fb, "humilde") else 0) - 12 * hots
		if absi(hash([b.id, "abraço"])) % 100 < chance:
			respect = true
			chapter(w, entry(w, fa.id, fb.id), story)
			story = "Depois da luta, o abraço: %s e %s encerraram a briga com respeito" % [fa.short_name(), fb.short_name()]
			gain = -hb
			why = ""
			end_why = "respeito"
	# Outras fontes: ex-companheiros de academia, a lesão que um deixou no outro e a provocação
	# de quem ganhou.
	if gain >= 0.0 and Alumni.were_teammates(w, fa, fb):
		gain += 14.0
		if why == "":
			why = "ex-companheiros de academia"
	if gain >= 0.0 and winner_id >= 0:
		var loser := fb if winner_id == fa.id else fa
		var winner := fa if winner_id == fa.id else fb
		var inj: Dictionary = loser.injury
		if not inj.is_empty() and int(inj.get("w0", -1)) == w.week and Health.severity(inj) >= 1:
			gain += 8.0
			if why == "":
				why = "a lesão da última luta"
		if method != "DEC" and (Persona.has(winner, "falastrao") or Persona.has(winner, "showman")) and absi(hash([b.id, "festa"])) % 100 < 45:
			gain += 9.0
			if why == "":
				why = "a comemoração em cima de quem caiu"
	if gain == 0.0:
		return
	if add(w, fa, fb, gain, why, end_why, story):
		_announce(w, fa, fb, why)
	if respect:
		var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
		var ra2 := w.rank_of(fa)
		var rb2 := w.rank_of(fb)
		if mine or (ra2 >= 0 and ra2 <= 15) or (rb2 >= 0 and rb2 <= 15):
			w.add_news("rivalidade", "Depois da guerra, o abraço: %s e %s encerram a rivalidade com respeito no octógono." % [fa.display_name(), fb.display_name()], [fa.id, fb.id], mine)


## "Fulano venceu Sicrano por nocaute, 2º round, no UFC 245" (o capítulo da luta).
static func _fight_story(w: GameWorld, b: Bout, winner_id: int) -> String:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ev := w.event(b.event_id)
	var where := " no %s" % ev.name if ev != null else ""
	if b.title or b.interim:
		where = " valendo o cinturão" + where
	if winner_id < 0:
		return "%s e %s empataram%s" % [fa.short_name(), fb.short_name(), where]
	var wf := fa if winner_id == fa.id else fb
	var lf := fb if winner_id == fa.id else fa
	var method := String(b.result.get("method", "DEC"))
	var how := String(b.result.get("detail", ""))
	if how == "":
		how = {"KO": "nocaute", "TKO": "nocaute técnico", "FIN": "finalização"}.get(method, "decisão")
	if not method in ["DEC", "EMP"]:
		how += ", %dº round" % int(b.result.get("round", 1))
	return "%s venceu %s por %s%s" % [wf.short_name(), lf.short_name(), how.substr(0, 1).to_lower() + how.substr(1), where]


static func _announce(w: GameWorld, fa: Fighter, fb: Fighter, why: String) -> void:
	if why == "":
		# Uma luta que só esquentou o que já existia: o motivo é o que a rivalidade guarda.
		why = String(entry(w, fa.id, fb.id).get("why", ""))
		if why == "":
			why = "eles se encontraram de novo"
	var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	if not mine and not ((ra >= 0 and ra <= 15) or (rb >= 0 and rb <= 15)):
		return
	w.add_news("rivalidade", "Nasce uma rivalidade nos %s: %s e %s. O motivo: %s." % [Matchmaker.division_name(fa.division, true), fa.display_name(), fb.display_name(), why], [fa.id, fb.id], mine)


## Semana a semana: as rivalidades esfriam devagar, somem quando alguém se aposenta ou muda de
## categoria, e de vez em quando um falastrão provoca alguém acima dele.
static func week(w: GameWorld) -> void:
	if w.week % 4 == 0:
		for k: String in w.rivalries.keys():
			var e: Dictionary = w.rivalries[k]
			var parts := k.split(":")
			var fa := w.fighter(int(parts[0]))
			var fb := w.fighter(int(parts[1]))
			if fa == null or fb == null or fa.retired or fb.retired or fa.division != fb.division:
				w.rivalries.erase(k)
				if fa != null and fb != null:
					archive(w, fa, fb, e, "aposentadoria" if fa.retired or fb.retired else "mudou de categoria")
				continue
			# Com luta marcada entre os dois não esfria.
			if fa.bout_id >= 0 and fa.bout_id == fb.bout_id:
				continue
			e["heat"] = float(e["heat"]) - (1.0 if w.week - int(e.get("last", 0)) > 16 else 0.4)
			if float(e["heat"]) < 4.0:
				w.rivalries.erase(k)
				archive(w, fa, fb, e, "esfriou")
	_callouts(w)


static func _callouts(w: GameWorld) -> void:
	for d: Dictionary in DataDB.divisions():
		if w.rng.randf() >= 0.07:
			continue
		var div := String(d["id"])
		var lst: Array = w.rankings.get(div, [])
		var loud: Fighter = null
		for i in mini(20, lst.size()):
			var f := w.fighter(int(lst[i]))
			if f != null and Persona.hothead(f) and f.bout_id < 0 and f.injury.is_empty() and w.rng.randf() < 0.5:
				loud = f
				break
		if loud == null:
			continue
		var r := w.rank_of(loud)
		var target: Fighter = null
		if r <= 3 and w.rng.randf() < 0.5:
			target = w.fighter(int(w.champions.get(div, -1)))
		if target == null:
			var lo := maxi(0, r - 6)
			var opts: Array = []
			for i in range(lo, r - 1):
				var o := w.fighter(int(lst[i]))
				if o != null and Matchmaker.can_face(w, loud, o):
					opts.append(o)
			if opts.is_empty():
				continue
			target = opts[w.rng.randi_range(0, opts.size() - 1)]
		if target == null or target.id == loud.id:
			continue
		var named := add(w, loud, target, 16.0 + w.rng.randf_range(0.0, 8.0), "provocação pública")
		Fame.add(w, loud, 1.0)
		var lines: Array = CALLOUTS_F if loud.is_female() else CALLOUTS
		var mine := w.is_user_fighter(loud) or w.is_user_fighter(target)
		var said := String(lines[w.rng.randi_range(0, lines.size() - 1)]) % [loud.display_name(), target.display_name()]
		w.add_news("rivalidade", said, [loud.id, target.id], mine)
		# A provocação sai nas redes, e o provocado pode responder (Social).
		Social.callout(w, loud, target, said)
		if named:
			_announce(w, loud, target, "provocação pública")


# --- Arquivo -----------------------------------------------------------------------------------

## Quantas rivalidades encerradas cada lutador guarda (as mais quentes ficam).
const ARCHIVE_MAX := 10
## Abaixo disso a rivalidade não deixou história: não vai para o arquivo.
const ARCHIVE_MIN := 20.0
## Capítulos que o arquivo guarda de cada rivalidade encerrada.
const ARCHIVE_LOG := 5
const END_TEXT := {
	"esfriou": "esfriou com o tempo",
	"aposentadoria": "um dos dois se aposentou",
	"mudou de categoria": "um dos dois mudou de categoria",
	"abriu dois de vantagem": "um abriu dois de vantagem",
	"a trilogia decidiu": "a trilogia decidiu",
	"respeito": "terminou em respeito, com abraço no octógono",
	"paz": "os dois fizeram as pazes",
}


## Guarda a rivalidade na ficha dos dois: {o, n, h (pico), why, s (início), e (fim), end}.
static func archive(w: GameWorld, fa: Fighter, fb: Fighter, e: Dictionary, end_why: String) -> void:
	var peak := maxf(float(e.get("pk", 0.0)), float(e.get("heat", 0.0)))
	if fa == null or fb == null or peak < ARCHIVE_MIN:
		return
	_archive_one(w, fa, fb, e, peak, end_why)
	_archive_one(w, fb, fa, e, peak, end_why)


static func _archive_one(w: GameWorld, f: Fighter, o: Fighter, e: Dictionary, peak: float, end_why: String) -> void:
	var item := {"o": o.id, "n": o.display_name(), "h": snappedf(peak, 0.1), "why": String(e.get("why", "")), "s": int(e.get("since", w.week)), "e": w.week, "end": end_why}
	var lg: Array = e.get("log", [])
	if not lg.is_empty():
		item["log"] = lg.slice(maxi(0, lg.size() - ARCHIVE_LOG))
	for i in f.rivals_past.size():
		var old: Dictionary = f.rivals_past[i]
		if int(old.get("o", -1)) == o.id:
			item["s"] = mini(int(old.get("s", w.week)), int(item["s"]))
			item["h"] = maxf(float(old.get("h", 0.0)), peak)
			if String(item["why"]) == "":
				item["why"] = String(old.get("why", ""))
			var both: Array = (old.get("log", []) as Array) + (item.get("log", []) as Array)
			if not both.is_empty():
				item["log"] = both.slice(maxi(0, both.size() - ARCHIVE_LOG))
			f.rivals_past[i] = item
			return
	f.rivals_past.append(item)
	if f.rivals_past.size() > ARCHIVE_MAX:
		f.rivals_past.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.get("h", 0.0)) > float(y.get("h", 0.0)))
		f.rivals_past.resize(ARCHIVE_MAX)


## Antes de mudar de categoria: as rivalidades vivas de `f` vão para o arquivo.
static func archive_all(w: GameWorld, f: Fighter, end_why: String) -> void:
	var me := str(f.id)
	for k: String in w.rivalries.keys():
		var parts := k.split(":")
		if parts[0] != me and parts[1] != me:
			continue
		var o := w.fighter(int(parts[1] if parts[0] == me else parts[0]))
		archive(w, f, o, w.rivalries[k], end_why)
		w.rivalries.erase(k)


## Arquivo de `f`, da mais recente para a mais antiga.
static func past(f: Fighter) -> Array:
	var out: Array = f.rivals_past.duplicate()
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("e", 0)) > int(y.get("e", 0)))
	return out


static func end_text(key: String) -> String:
	return String(END_TEXT.get(key, key))
