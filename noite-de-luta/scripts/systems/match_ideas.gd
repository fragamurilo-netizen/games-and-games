class_name MatchIdeas
extends RefCounted
## O matchmaker do presidente (3.20.0). Antes as sugestões só olhavam a distância no ranking e o
## "Completar" sorteava a categoria e o lutador. Agora cada dupla ganha uma nota de casamento,
## como um matchmaker de verdade pensa uma luta:
## - o que ela vende (`Hype.pair`, com cinturão, rivalidade, revanche e torcida da cidade);
## - se é parelha (chance de vitória pelo Elo dos dois: luta de 50% vale mais que massacre);
## - o que está em jogo no ranking (eliminatória pelo cinturão, vaga no top 5);
## - a história: choque de estilos, prospecto contra veterano, dois embalados, invicto em jogo,
##   quem volta depois de muito tempo parado, quem luta em casa;
## - o que atrapalha: desnível no ranking e favorito claro demais.
## `board` monta as "Lutas que o público quer" de uma noite (sem repetir lutador), `auto_fill`
## de Org usa a mesma lista para completar o card variando as categorias, e `Org.suggestions`
## ordena os adversários pela mesma nota.
##
## Nada aqui sorteia: a nota é a mesma para o mesmo mundo, então abrir a tela não muda o jogo.

## Tipos de etiqueta (cor na tela): cinturão, história, esporte, alerta.
const BELT := "belt"
const STORY := "story"
const SPORT := "sport"
const RISK := "risk"

## Quantos vizinhos de ranking cada lutador testa no quadro (o resto quase nunca vence a nota).
const NEIGHBORS := 6


## Chance de `fa` vencer `fb` pelo Elo (0–1).
static func odds(fa: Fighter, fb: Fighter) -> float:
	return 1.0 / (1.0 + pow(10.0, (fb.rating - fa.rating) / 400.0))


## Jogo do lutador lido dos atributos: "trocador", "grappler" ou "completo".
static func game(f: Fighter) -> String:
	var st := (f.a("maos") + f.a("chutes") + f.a("potencia") + f.a("movimentacao")) / 4.0
	var gr := (f.a("queda") + f.a("por_cima") + f.a("finalizacao") + f.a("por_baixo")) / 4.0
	if st - gr >= 7.0:
		return "trocador"
	if gr - st >= 7.0:
		return "grappler"
	return "completo"


static func _idle(w: GameWorld, f: Fighter) -> int:
	if f.last_fight_week <= -900:
		return 0
	return maxi(0, w.week - f.last_fight_week)


static func _num(r: int) -> int:
	return 60 if r < 0 else r


## Pode valer cinturão (com o campeão no octógono ou cinturão vago entre dois do top 10)?
static func title_ok(w: GameWorld, fa: Fighter, fb: Fighter) -> bool:
	# O caminho curto antes da regra inteira (que olha eliminatórias e o interino).
	var champ := int(w.champions.get(fa.division, -1))
	if champ >= 0 and fa.id != champ and fb.id != champ and Titles.interim_of(w, fa.division) == null:
		return false
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	if champ < 0 and (ra < 1 or ra > 10 or rb < 1 or rb > 10):
		return false
	if Org.title_reason(w, fa, fb) != "":
		return false
	return w.rank_of(fa) == 0 or w.rank_of(fb) == 0 or int(w.champions.get(fa.division, -1)) < 0


## Nota de casamento da dupla numa noite. {score, hype, p (chance do corner vermelho), bal (0–1,
## 1 = parelha), title, tags: [[texto, tipo], ...] do mais forte para o mais fraco}.
static func rate(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, allow_title := true) -> Dictionary:
	var title := allow_title and title_ok(w, fa, fb)
	var nation := ev.nation if ev != null else ""
	var hype := float(Hype.pair(w, fa, fb, title, false, nation)["value"])
	var p := odds(fa, fb)
	var bal := 1.0 - absf(p - 0.5) * 2.0
	var s := hype * 0.6 + bal * 22.0
	var tags: Array = []
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	var na := _num(ra)
	var nb := _num(rb)
	var top := mini(na, nb)
	var low := maxi(na, nb)
	# O que está em jogo.
	if title:
		var unify := Titles.interim_of(w, fa.division) != null and int(w.champions.get(fa.division, -1)) >= 0
		tags.append(["Unificação" if unify else ("Cinturão vago" if int(w.champions.get(fa.division, -1)) < 0 else "Vale o cinturão"), BELT, 30.0])
		s += 16.0
	elif top >= 1 and low <= 5:
		var promised := Org.Eliminators.bout(w, fa.division)
		var official := promised != null and promised.has(fa.id) and promised.has(fb.id)
		tags.append(["Eliminatória oficial" if official else "Duelo do top 5", BELT if official else SPORT, 20.0])
		s += 9.0
	elif top >= 1 and top <= 5 and low <= 15:
		tags.append(["Briga pelo top 5", SPORT, 8.0])
		s += 3.0
	elif top <= 15 and low > 15 and low < 60:
		tags.append(["Chance de entrar no top 15", SPORT, 5.0])
		s += 1.5
	# A história.
	var heat := Rivalry.heat(w, fa, fb)
	if heat >= 20.0:
		tags.append([Rivalry.label(heat), STORY, 18.0 + heat * 0.1])
		s += heat * 0.12
	var kind := Rivalry.rematch_kind(fa, fb)
	if kind != "":
		var close := Rivalry.last_was_close(fa, fb)
		tags.append(["%s: a última foi apertada" % kind if close else kind, STORY, 16.0 if close else 9.0])
		s += 5.0 if close else 1.5
	var ga := game(fa)
	var gb := game(fb)
	if ga != gb and "completo" not in [ga, gb]:
		tags.append(["Trocador × grappler", SPORT, 10.0])
		s += 3.5
	var home := 0
	for f: Fighter in [fa, fb]:
		if nation != "" and f.nation == nation:
			home += 1
	if home == 2:
		tags.append(["Duelo da casa", STORY, 11.0])
		s += 4.0
	elif home == 1:
		var hf := fa if fa.nation == nation else fb
		tags.append(["%s luta em casa" % hf.short_name(), STORY, 10.0])
		s += 3.0
	var yr := w.year()
	var mo := w.month()
	var age_a := fa.age(yr, mo)
	var age_b := fb.age(yr, mo)
	if (age_a <= 25 and age_b >= 33) or (age_b <= 25 and age_a >= 33):
		var young := fa if age_a <= 25 else fb
		var prospect := int(young.record.get("w", 0)) >= 3 and young.streak >= 2
		tags.append(["Prospecto × veterano" if prospect else "Gerações diferentes", STORY, 9.0])
		s += 3.0
	if fa.streak >= 3 and fb.streak >= 3:
		tags.append(["Dois embalados", SPORT, 9.0])
		s += 3.0
	else:
		# O adversário (corner azul) primeiro: na lista de adversários é dele que se fala.
		for f: Fighter in [fb, fa]:
			if f.streak >= 4:
				tags.append(["%s: %d vitórias seguidas" % [f.short_name(), f.streak], SPORT, 6.0])
				s += 1.5
				break
	for f: Fighter in [fa, fb]:
		if int(f.record.get("l", 0)) == 0 and int(f.record.get("w", 0)) >= 6:
			tags.append(["Invencibilidade em jogo", SPORT, 8.0])
			s += 2.0
			break
	for f: Fighter in [fa, fb]:
		var idle := _idle(w, f)
		if idle >= 40 and f.popularity >= 45.0:
			tags.append(["A volta de %s" % f.short_name(), STORY, 7.0])
			s += 2.0
			break
	# Quem está parado há muito tempo precisa de luta: o matchmaker cuida do elenco.
	var need := 0.0
	for f: Fighter in [fa, fb]:
		need += clampf((_idle(w, f) - 16.0) / 4.0, 0.0, 4.0)
		# Quem ainda quer descansar costuma dizer não, e o assistente avisa (Ritmo).
		var early := Ritmo.volta(w, f) - ev.week
		if not title and early > 2:
			need -= clampf((early - 2) * 0.5, 0.0, 9.0)
			if early > 6:
				tags.append([I18n.t("%s só quer voltar %s") % [f.short_name(), Ritmo.quando(w, Ritmo.volta(w, f))], RISK, 11.0])
	s += need
	# O que atrapalha.
	if not title:
		var gap := absi(na - nb)
		var lim := 5 if top <= 5 else (8 if top <= 15 else 14)
		if top <= 30 and gap > lim:
			tags.append(["Desnível no ranking", RISK, 12.0])
			s -= float(gap - lim) * 2.2
		if ra == 0 or rb == 0:
			s -= 25.0
	if bal < 0.3:
		var fav := fa if p >= 0.5 else fb
		tags.append(["%s é muito favorit%s" % [fav.short_name(), "a" if fav.is_female() else "o"], RISK, 6.0])
		s -= (0.3 - bal) * 30.0
	if hype >= 70.0:
		tags.append(["Alto apelo para o público", STORY, 7.0])
	if bal >= 0.75 and not title:
		tags.append(["Previsão equilibrada", SPORT, 6.0])
	tags.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) > float(y[2]))
	return {"score": s, "hype": hype, "p": p, "bal": bal, "title": title, "tags": tags.map(func(t: Array) -> Array: return [t[0], t[1]])}


## Cor de cada tipo de etiqueta.
static func tag_color(kind: String) -> Color:
	match kind:
		BELT:
			return UIColors.GOLD
		STORY:
			return UIColors.RED
		RISK:
			return UIColors.ORANGE
	return UIColors.BLUE


## Conta rápida para separar as candidatas (fama dos dois, se é parelha, o ranking e a
## rivalidade), sem a nota inteira.
static func quick(w: GameWorld, fa: Fighter, fb: Fighter, ra := -99, rb := -99) -> float:
	var hi := maxf(fa.popularity, fb.popularity)
	var lo := minf(fa.popularity, fb.popularity)
	var bal := 1.0 - absf(odds(fa, fb) - 0.5) * 2.0
	var na := _num(w.rank_of(fa) if ra == -99 else ra)
	var nb := _num(w.rank_of(fb) if rb == -99 else rb)
	var s := (Hype.fame_pull(hi) * 0.3 + Hype.fame_pull(lo) * 0.22) * 0.6 + bal * 22.0
	s += maxf(0.0, 16.0 - float(mini(na, nb))) * 0.6
	s -= absi(na - nb) * 1.2
	s += Rivalry.heat(w, fa, fb) * 0.3
	s += clampf((w.week - mini(fa.last_fight_week, fb.last_fight_week) - 16.0) / 4.0, 0.0, 4.0) if mini(fa.last_fight_week, fb.last_fight_week) > -900 else 0.0
	return s


## Disponível para entrar no card desta noite (sem olhar o adversário).
static func free_for(w: GameWorld, ev: FightEvent, f: Fighter, reserve: int = -1) -> bool:
	if f == null or f.id == reserve or f.retired or Leagues.signed(f) or Rival.signed(f) or Reality.busy(f) or not f.injury.is_empty():
		return false
	if f.bout_id >= 0:
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada":
			return false
	var ahead := ev.week - w.week
	if f.suspension > ahead:
		return false
	return Matchmaker.ready_to_book(w, f, ahead)


## Cache local à consulta: ler o ranking e saber se já existe luta de
## cinturão uma vez por categoria, não varrer a temporada para cada par.
static func _board_pair_ok(w: GameWorld, a: Fighter, b: Fighter, ra: int, rb: int, title_open: bool, interim_id: int) -> bool:
	# Só as sugestões de título podem reunir colegas. O preenchimento automático
	# e os pares comuns continuam fora dessa exceção.
	var belt := title_open and Matchmaker.teammates(a, b) and title_ok(w, a, b)
	if Matchmaker.face_reason(w, a, b, belt) != "":
		return false
	if ra != 0 and rb != 0:
		return true
	if not title_open:
		return false
	if interim_id >= 0:
		return interim_id in [a.id, b.id]
	var contender := rb if ra == 0 else ra
	return contender >= 1 and contender <= 15 and Org.Eliminators.blocking(w, a, b) == ""


## Critérios compartilhados pelas sugestões e pela escolha de cada corner.
static func fits(w: GameWorld, ev: FightEvent, f: Fighter, focus: String) -> bool:
	match focus:
		"local": return ev.nation != "" and f.nation == ev.nation
		"idle": return _idle(w, f) >= 26
		"hot": return f.streak >= 3
		"young": return w.age_of(f) <= 25 and f.streak >= 1
		"ranked": return 0 <= w.rank_of(f) and w.rank_of(f) <= 15
		"follow": return w.is_followed(f)
	return true


## Filtrar antes do corte das melhores duplas. O bônus vale só para a busca
## do promotor e não muda a probabilidade de vitória ou o aceite da oferta.
static func focus_score(w: GameWorld, ev: FightEvent, a: Fighter, b: Fighter, focus: String) -> float:
	if focus == "balanced":
		var diff := absf(odds(a, b) - 0.5)
		return (0.15 - diff) * 120.0 if diff <= 0.15 else -1.0
	if focus == "fresh":
		return 0.0 if Rivalry.meetings(a, b.id) == 0 else -1.0
	var first := fits(w, ev, a, focus)
	var second := fits(w, ev, b, focus)
	if not (first or second):
		return -1.0
	if focus == "idle":
		return minf(80, maxi(_idle(w, a), _idle(w, b))) * 0.4
	if focus == "ranked" and not (first and second):
		return -1.0
	return 8.0 if first and second and focus != "" else 0.0


static func promoter_score(w: GameWorld, a: Fighter, b: Fighter, r: Dictionary) -> float:
	var score := float(r.score)
	if Rivalry.meetings(a, b.id) > 0 and not Rivalry.rematch_ok(w, a, b):
		score -= 10.0
	if not r.title:
		# Comparar experiência com favoritismo. Um veterano parelho é bom
		# teste para um estreante, um favorito absoluto fica no fim da fila.
		var rookie := a if a.fights() < b.fights() else b
		var p := float(r.p) if rookie == a else 1.0 - float(r.p)
		if rookie.fights() <= 6 and maxi(a.fights(), b.fights()) >= 15 and p < 0.4:
			score -= 60.0 * (0.4 - p)
		if r.bal >= 0.7:
			score += 5.0 if mini(a.streak, b.streak) >= 2 else 0.0
			score += 4.0 if maxi(_idle(w, a), _idle(w, b)) >= 26 else 0.0
		elif r.bal < 0.5:
			score -= (0.5 - float(r.bal)) * 40.0
	return score


## As lutas que o público quer nesta noite, da melhor para a pior, sem repetir lutador:
## [{a, b, div, rate}]. `div` limita a uma categoria; `champs` falso deixa os campeões de fora
## (o "Completar" não marca cinturão sozinho); `ufc` segue a regra de distância do UFC.
static func board(w: GameWorld, ev: FightEvent, limit: int = 10, div: String = "", champs: bool = true, ufc: bool = false, focus := "") -> Array:
	var all: Array = []
	var cands: Array = []
	if ev == null or ev != w.event(ev.id) or ev.closed or ev.done or ev.week < w.week 			or ev.tier != 2 or ev.kind != "" or ev.report.has("sales") or Org.event_bouts(w, ev).size() >= ev.slots:
		return all
	var belts := (2 if ev.ppv else 1) - Card.bouts(w, ev).filter(func(b: Bout) -> bool: return b.title or b.interim).size()
	var allows_title := champs and belts > 0
	for d: Dictionary in Promotions.divisions(w):
		var dv := String(d["id"])
		if div != "" and dv != div:
			continue
		var reserve := Org.Eliminators.priority(w, dv) if w.support.has(Org.Eliminators.KEY) else -1
		var interim := Titles.interim_of(w, dv)
		var interim_id := interim.id if interim != null else -1
		var title_open := allows_title and Titles.booked(w, dv) == null
		var ranks := {}
		var pool: Array = []
		for f: Fighter in Org.roster(w, dv):
			var r := w.rank_of(f)
			if not champs and r == 0:
				continue
			if Org.eligible(w, f) and free_for(w, ev, f, reserve):
				ranks[f.id] = r
				pool.append(f)
		for i in pool.size():
			var fa: Fighter = pool[i]
			var ra := int(ranks[fa.id])
			for j in range(i + 1, mini(pool.size(), i + 1 + NEIGHBORS)):
				var fb: Fighter = pool[j]
				var rb := int(ranks[fb.id])
				if ufc and not Matchmaker.ufc_pair(ra, rb):
					continue
				if not _board_pair_ok(w, fa, fb, ra, rb, title_open, interim_id):
					continue
				cands.append([quick(w, fa, fb, ra, rb), fa, fb, dv])
			# O campeão também olha o fim da fila do cinturão (top 15), não só os vizinhos.
			if ra == 0 and title_open:
				for j in range(i + 1 + NEIGHBORS, pool.size()):
					var fc: Fighter = pool[j]
					var rc := int(ranks[fc.id])
					if rc > 0 and rc <= 15 and _board_pair_ok(w, fa, fc, ra, rc, title_open, interim_id):
						cands.append([quick(w, fa, fc, ra, rc) + 20.0, fa, fc, dv])
	if focus != "":
		var selected := []
		for pair: Array in cands:
			var bonus := focus_score(w, ev, pair[1], pair[2], focus)
			if bonus >= 0.0:
				pair[0] += bonus
				pair.append(bonus)
				selected.append(pair)
		cands = selected
	# A nota inteira só para as melhores pela conta rápida (é ela que custa).
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for c: Array in cands.slice(0, maxi(40, limit * 6)):
		if Org.book_reason(w, ev, c[1], c[2], allows_title and Matchmaker.teammates(c[1], c[2])) != "":
			continue
		var full := rate(w, ev, c[1], c[2], allows_title)
		if (w.rank_of(c[1]) == 0 or w.rank_of(c[2]) == 0) and not bool(full.title):
			continue
		if focus != "":
			full.score = promoter_score(w, c[1], c[2], full) + float(c[4])
		all.append({"a": c[1], "b": c[2], "div": c[3], "rate": full})
	all.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["rate"]["score"]) > float(y["rate"]["score"]))
	var used := {}
	var per_div := {}
	var out: Array = []
	var cap := 99 if div != "" else 2
	# Cinturão: uma disputa por noite, ou duas no evento numerado.
	for pass_i in 2:
		for idea: Dictionary in all:
			if out.size() >= limit:
				break
			var fa: Fighter = idea["a"]
			var fb: Fighter = idea["b"]
			if used.has(fa.id) or used.has(fb.id):
				continue
			if pass_i == 0 and int(per_div.get(idea["div"], 0)) >= cap:
				continue
			if bool(idea["rate"]["title"]) and belts <= 0:
				continue
			if bool(idea["rate"]["title"]):
				belts -= 1
			used[fa.id] = true
			used[fb.id] = true
			per_div[idea["div"]] = int(per_div.get(idea["div"], 0)) + 1
			out.append(idea)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["rate"]["score"]) > float(y["rate"]["score"]))
	return out


## Uma linha curta sobre o momento do lutador (para escolher quem entra no card): [texto, cor].
static func moment(w: GameWorld, f: Fighter) -> Array:
	var idle := _idle(w, f)
	if Ritmo.pausa(w, f) != "":
		return [I18n.t("Só volta %s") % Ritmo.quando(w, Ritmo.volta(w, f)), UIColors.ORANGE]
	if f.streak >= 3:
		return ["%d vitórias seguidas" % f.streak, UIColors.GREEN]
	if idle >= 30:
		return ["Parad%s há %d semanas" % ["a" if f.is_female() else "o", idle], UIColors.ORANGE]
	if f.streak <= -2:
		return ["%d derrotas seguidas" % -f.streak, UIColors.RED]
	if Rivalry.of(w, f, 34.0).size() > 0:
		return ["Tem rival", UIColors.RED]
	if f.fights() > 0 and int(f.record.get("l", 0)) == 0 and int(f.record.get("w", 0)) >= 5:
		return ["Invict%s" % ("a" if f.is_female() else "o"), UIColors.GOLD]
	return ["", Color(0, 0, 0, 0)]
