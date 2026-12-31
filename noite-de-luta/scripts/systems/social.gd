class_name Social
extends RefCounted
## As redes sociais dos atletas (1.56.0). O lutador de hoje vive nas redes: é lá que provoca o
## rival, responde ao desafio, mostra o treino, faz publicidade e se mete em polêmica. Aqui:
##
## - **Seguidores** (`followers`): saem da fama (popularidade) e do jeito de cada um (o falastrão
##   e o showman juntam mais gente, o humilde menos), vezes um multiplicador próprio que sobe com
##   vídeo que viraliza, nocaute bonito e polêmica e volta devagar (`Fighter.social.m`).
## - **Feed** (`w.site["feed"]`): o que os atletas postaram na semana: vitória, derrota, semana de
##   luta, treino, publicidade, provocação e a resposta do provocado. A provocação esquenta a
##   rivalidade (Rivalry.add), e rivalidade quente puxa a luta no matchmaker: é a IA ouvindo as redes.
## - **Publis** (`publi`): o dinheiro das redes por semana; o empresário leva a comissão.
## - **Polêmicas** (`controversy`): post ofensivo, briga em hotel, aposta em luta, ataque à bolsa da
##   organização, vídeo de balada na semana da luta, entrevista infeliz. Cada uma mexe em imagem,
##   fama, seguidores, patrocínio, bolso e às vezes em suspensão; na equipe do jogador vira uma crise
##   para decidir (pedir desculpas, defender ou ficar em silêncio).
##
## Sorteios próprios (hash da semana e do lutador): nada aqui gasta `w.rng`.

const FEED_MAX := 160
const POSTS_WEEK := 12
const KIND_NAMES := {"vitoria": "Vitória", "derrota": "Derrota", "semana": "Semana de luta", "treino": "Treino", "publi": "Publi",
	"provoca": "Provocação", "resposta": "Resposta", "polemica": "Polêmica", "vida": "Vida", "liga": "Contrato",
	"coletiva": "Coletiva", "pesagem": "Pesagem", "entrevista": "Entrevista", "empate": "Empate", "desafio": "Desafio",
	"analise": "Análise", "perfil": "Bastidores", "torcida": "Torcida", "equipe": "Equipe", "promessa": "Promessa", "ranking": "Ranking", "anuncio": "Luta marcada"}


static func _r(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, salt])
	return r


## Os últimos modelos usados: o feed de uma semana não repete a mesma frase em dois atletas.
static var _recent: Array = []


static func _pick(r: RandomNumberGenerator, a: Array) -> String:
	var x := String(a[r.randi_range(0, a.size() - 1)])
	for _i in 4:
		if not _recent.has(x):
			break
		x = String(a[r.randi_range(0, a.size() - 1)])
	_recent.append(x)
	if _recent.size() > 10:
		_recent.pop_front()
	return x


# --- Seguidores ------------------------------------------------------------------------------

## Multiplicador fixo de cada um (o jeito de usar as redes), sem sorteio do mundo.
static func _own_k(f: Fighter) -> float:
	var k := 0.6 + float(absi(hash([f.id, f.face_seed, "redes"])) % 100) / 100.0 * 0.9
	if Persona.has(f, "falastrao"):
		k *= 2.2
	if Persona.has(f, "showman"):
		k *= 1.8
	if Persona.has(f, "festeiro"):
		k *= 1.3
	if Persona.has(f, "humilde") or Persona.has(f, "cauteloso"):
		k *= 0.7
	if f.nation in ["BRA", "MEX", "PHI", "IDN"]:
		k *= 1.35 # torcidas que vivem nas redes
	return k


static func followers(f: Fighter) -> int:
	if f == null:
		return 0
	var pop := clampf(f.popularity, 0.0, 100.0)
	var base := pow(10.0, 2.4 + pop * 0.04)
	var m := float(f.social.get("m", 1.0))
	if f.retired:
		m *= 0.6
	return int(round(base * _own_k(f) * m / 10.0)) * 10


## "1,2 mi", "86 mil", "940".
static func followers_text(f: Fighter) -> String:
	var n := followers(f)
	if n >= 1000 and I18n.lang == "en":
		return "%sM" % String.num(snappedf(float(n) / 1000000.0, 0.1)) if n >= 1000000 else "%dK" % int(round(float(n) / 1000.0))
	if n >= 1000000:
		return "%s mi" % String.num(snappedf(float(n) / 1000000.0, 0.1)).replace(".", ",")
	if n >= 1000:
		return "%d mil" % int(round(float(n) / 1000.0))
	return str(n)


static func bump(f: Fighter, k: float) -> void:
	f.social["m"] = snappedf(clampf(float(f.social.get("m", 1.0)) * k, 0.4, 4.0), 0.001)


## "@joaosilva" (sem acento, sem espaço): pelo apelido se ele usa.
static func handle(f: Fighter) -> String:
	var base := (f.first + f.last) if f.nickname == "" or absi(hash([f.id, "arroba"])) % 3 > 0 else f.nickname.replace(" ", "") + f.last.substr(0, 1)
	var out := ""
	var from := "áÁàÀâÂãÃäÄåÅąĄāĀéÉèÈêÊëËęĘěĚēĒíÍìÌîÎïÏıIóÓòÒôÔõÕöÖøØőŐōŌúÚùÙûÛüÜűŰůŮūŪçÇćĆčČñÑńŃňŇśŚšŠşŞźŹżŻžŽłŁřŘďĎťŤýÝÿŸğĞæÆß'-. "
	var to: Array[String] = ["a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "a", "e", "e", "e", "e", "e", "e", "e", "e", "e", "e", "e", "e", "e", "e", "i", "i", "i", "i", "i", "i", "i", "i", "i", "i", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "o", "u", "u", "u", "u", "u", "u", "u", "u", "u", "u", "u", "u", "u", "u", "c", "c", "c", "c", "c", "c", "n", "n", "n", "n", "n", "n", "s", "s", "s", "s", "s", "s", "z", "z", "z", "z", "z", "z", "l", "l", "r", "r", "d", "d", "t", "t", "y", "y", "y", "y", "g", "g", "ae", "ae", "ss"]
	for ch: String in base:
		var i := from.find(ch)
		if i >= 0:
			if i < to.size():
				out += to[i]
		elif ch.unicode_at(0) < 128:
			out += ch
	if out == "":
		out = "fighter%d" % f.id
	return "@" + out.to_lower().substr(0, 18)


## Publicidade nas redes por semana: só quem tem público (a partir de 20 mil seguidores).
static func publi(f: Fighter) -> float:
	if f == null or f.retired or not f.is_pro():
		return 0.0
	var n := float(followers(f))
	if n < 20000.0:
		return 0.0
	return snappedf(n * 0.0035 * Repute.sponsor_k(f) * float(f.social.get("sp", 1.0)), 10.0)


# --- Feed ------------------------------------------------------------------------------------

static func feed(w: GameWorld) -> Array:
	return w.site.get("feed", [])


static func post(w: GameWorld, f: Fighter, kind: String, text: String, target: Fighter = null, likes_k: float = 1.0) -> Dictionary:
	if f == null or text == "":
		return {}
	var r := _r(w, [w.week, f.id, kind, text.length()])
	var lk := int(float(followers(f)) * r.randf_range(0.012, 0.05) * likes_k)
	var p := {"wk": w.week, "f": f.id, "k": kind, "t": text, "lk": lk}
	if target != null:
		p["o"] = target.id
	var lst: Array = feed(w)
	lst.append(p)
	if lst.size() > FEED_MAX:
		lst = lst.slice(lst.size() - FEED_MAX)
	w.site["feed"] = lst
	return p


## Fala publicada e, quando há interlocutor, uma réplica no mesmo cartão.
## O autor do evento aplica as consequências. Abrir a tela não gera sorteios.
static func reaction(w: GameWorld, f: Fighter, target: Fighter, text: String, kind: String, bout_id: int) -> Dictionary:
	if f == null or text.strip_edges().is_empty():
		return {}
	var b := w.bout(bout_id)
	var reach := 1.0
	if b != null:
		reach += 0.8 if b.title or b.interim else (0.35 if b.main_event else 0.0)
	if target != null:
		reach += minf(0.8, Rivalry.heat(w, f, target) * 0.01)
	var entry := post(w, f, kind, text, target, reach)
	if bout_id >= 0:
		entry["b"] = bout_id
	if target != null and target != f and not target.retired and not w.is_user_fighter(target):
		var reply := _response(w, f, target, kind, b)
		if reply != "":
			entry["reply"] = reply
			entry["lk"] = roundi(float(entry.lk) * 1.16)
	return entry


static func _response(w: GameWorld, speaker: Fighter, other: Fighter, kind: String, b: Bout) -> String:
	var stance := Persona.voice(other)
	var tag := handle(speaker)
	var hot := stance == "provoca" or Rivalry.heat(w, speaker, other) >= Rivalry.NAMED
	var cue := String(b.press.get("t" if kind == "entrevista" else "k", "")) if b != null else ""
	if kind == "entrevista":
		if cue == "juizes":
			return I18n.t("%s Quer discutir os cartões? Assiste de novo comigo.") % tag if hot else I18n.t("Respeito sua opinião, %s. Eu também quero rever os rounds.") % tag
		if cue == "revanche":
			return I18n.t("%s De novo? Então põe a data na mesa.") % tag if hot else I18n.t("Primeiro vou conversar com a equipe. Depois a gente fala da revanche, %s.") % tag
		if cue not in ["chamar", "cinturao"]:
			return ""
		var signed := w.bout(other.bout_id)
		if signed != null and signed.status == "marcada":
			return I18n.t("Vi o desafio, %s. Já tenho compromisso. A gente conversa depois da minha luta.") % tag
		if other.suspension > 0 or not other.injury.is_empty():
			return I18n.t("Tenho que esperar a liberação para voltar. O recado chegou, %s.") % tag
		if cue == "cinturao" and w.rank_of(speaker) > 1:
			return I18n.t("%s Quer passar na frente de quem está em primeiro?") % tag
	elif kind == "coletiva":
		if cue == "prometer":
			return I18n.t("Guardei o vídeo, %s. Quero ver o que vai dizer depois da luta.") % tag
		if cue == "respeito":
			return I18n.t("O respeito é recíproco, %s. Até a luta.") % tag
	elif kind == "pesagem":
		if b != null and (b.weigh.get("missed", []) as Array).has(speaker.id):
			return I18n.t("Agora quero ouvir o que a comissão vai decidir, %s.") % tag
		var mic: Dictionary = b.weigh.get("mic", {}) if b != null else {}
		match String(mic.get("key", "")):
			"equipe": return I18n.t("Meu corner também veio em peso, %s. Boa luta.") % tag
			"plano": return I18n.t("Vi sua análise, %s. Quero ver esse plano depois do primeiro round.") % tag
			"negocio": return I18n.t("Deixa a bolsa para depois, %s. Primeiro tem luta.") % tag
		if stance == "reserva":
			return ""
	elif kind == "anuncio":
		if stance == "grupo":
			return I18n.t("Obrigado à minha equipe por fechar essa luta. Nos vemos lá, %s.") % tag
		if not hot:
			return I18n.t("Assinei também, %s. Hoje a preparação ganhou uma data.") % tag
	elif kind != "desafio":
		return ""
	if hot:
		return I18n.t("%s Falou meu nome, agora não vale mudar de ideia.") % tag
	match stance:
		"grupo": return I18n.t("A equipe viu, %s. Vamos conversar no treino.") % tag
		"bolsa": return I18n.t("%s Os empresários têm meu telefone. Quero ver a proposta.") % tag
		"torcida": return I18n.t("Quero ouvir a torcida de %s quando a porta fechar.") % tag
		"tecnica": return I18n.t("%s Já revi suas últimas lutas. Sei o que esperar.") % tag
		"desafio": return I18n.t("%s Se depender de mim, a gente resolve isso no cage.") % tag
	return I18n.t("Vi o recado, %s. Vou responder na hora certa.") % tag


## Fala do pós-luta. Nunca atribui uma técnica específica sem registro na súmula.
static func result_voice(w: GameWorld, b: Bout, f: Fighter) -> String:
	var o := w.fighter(b.other(f.id))
	if o == null:
		return ""
	var method := String(b.result.get("method", ""))
	if method in ["SR", "NC"]:
		return ""
	var wid := int(b.result.get("winner_id", -1))
	var won := wid == f.id
	var tone := Persona.voice(f)
	var rnd := int(b.result.get("round", b.rounds))
	var who := o.short_name()
	if wid < 0:
		return I18n.t("Empate. Tenho a sensação de que a luta com %s ficou pela metade. Vamos de novo?") % who
	if not won:
		if method == "DEC" and FightWeek._split(b):
			return I18n.t("Um juiz viu minha vitória. Quero a revanche, %s.") % who if tone == "provoca" else I18n.t("Decisão dividida. Vou rever cada round com o corner antes de falar sobre os cartões.")
		if tone == "grupo":
			return I18n.t("A equipe me deu tudo. Hoje %s levou a melhor. Obrigado a quem ficou até o fim.") % who
		if tone in ["desafio", "provoca"]:
			return I18n.t("%s levou essa. Se marcarem outra eu topo na hora.") % who
		if f.streak <= -2:
			return I18n.t("São %d derrotas seguidas. Preciso mudar a rotina antes de pensar em nova data.") % absi(f.streak)
		return I18n.t("Hoje deu %s. Vou desligar o celular e assistir à luta com a equipe.") % who
	if b.title and w.rank_of(f) == 0:
		return I18n.t("Mais uma defesa! O cinturão volta comigo. Quem vem agora?") if int(b.result.get("ra" if f.id == b.a else "rb", -1)) == 0 else I18n.t("Ainda não acredito. Vou levar o cinturão para a academia e tirar uma foto com cada pessoa que me ajudou.")
	if b.short_notice == f.id:
		return I18n.t("Quase não tive tempo de preparar essa luta. Aceitei de última hora e deu certo contra %s.") % who
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	var side := 0 if f.id == b.a else 1
	if stats.size() == 2 and stats[side] is Dictionary:
		var st: Dictionary = stats[side]
		if stats[1 - side] is Dictionary and int(stats[1 - side].get("kd", 0)) > 0:
			return I18n.t("Fui ao chão, ouvi meu corner e consegui virar contra %s. Ainda estou tentando entender essa noite.") % who
		if tone == "tecnica" and int(st.get("td", 0)) > 1:
			return I18n.t("Foram %d quedas. A equipe estudou as saídas de %s a semana inteira.") % [int(st.td), who]
		if tone == "tecnica" and int(st.get("counters", 0)) > 2:
			return I18n.t("Contei %d contragolpes no relatório. Acertamos o tempo de %s.") % [int(st.counters), who]
	if tone == "grupo":
		var team := w.team(f.team_id)
		return I18n.t("Divido a vitória sobre %s com todo mundo da %s. Amanhã a foto vai para a parede.") % [who, team.name] if team != null else I18n.t("Obrigado a quem acreditou até o fim da luta com %s.") % who
	if tone == "bolsa":
		return I18n.t("Depois de vencer %s, quero uma conversa sobre o próximo contrato.") % who
	if f.streak >= 3:
		return I18n.t("Depois de vencer %s, cheguei a %d vitórias seguidas. Quem vocês querem ver comigo agora?") % [who, f.streak]
	if method in ["KO", "TKO", "FIN"]:
		var finish := I18n.t("Finalização") if method == "FIN" else (I18n.t("Nocaute técnico") if method == "TKO" else I18n.t("Nocaute"))
		return I18n.t("%s no %dº round contra %s. Quero ver o vídeo da reação de vocês!") % [finish, rnd, who] if tone in ["torcida", "provoca"] else I18n.t("%s no %dº round. Obrigado pela luta, %s.") % [finish, rnd, who]
	if FightWeek._split(b):
		return I18n.t("Dois votos a um. Prendi a respiração na leitura do último cartão. Respeito, %s.") % who
	return I18n.t("Fui até o fim com %s. Depois de %d rounds, volto com a vitória.") % [who, rnd]


## Pauta voluntária da assessoria. Uma publicação da equipe por semana, com
## quatro semanas entre campanhas de um mesmo atleta. Um post espontâneo,
## uma entrevista ou uma crise têm o próprio fluxo e não gastam essa vez.
const CAMPAIGN_GAP := 4


static func can_publish(w: GameWorld, f: Fighter) -> bool:
	return not w.is_president() and w.is_user_fighter(f) and not f.retired and f.is_pro() \
		and int(w.site.get("team_post", -1)) < w.week and w.week - int(f.social.get("campaign", -999)) >= CAMPAIGN_GAP \
		and Decisions.find(w, "crise", f.id).is_empty()


## Alvo defensável: luta já assinada ou o próximo da fila. Não vende como
## confronto iminente um duelo fora da categoria ou com alguém indisponível.
static func _pitch_target(w: GameWorld, f: Fighter) -> Fighter:
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and b.has(f.id):
		var signed := w.fighter(b.other(f.id))
		if signed != null and not signed.retired and not w.is_user_fighter(signed):
			return signed
		return null
	if f.suspension > 0 or not f.injury.is_empty() or f.rest_until > w.week:
		return null
	var rank := w.rank_of(f)
	var pool: Array = w.rankings.get(f.division, [])
	var i := (0 if rank == 0 else rank - 2) if rank >= 0 else mini(14, pool.size() - 1)
	var id := int(w.champions.get(f.division, -1)) if rank == 1 else (int(pool[i]) if i >= 0 and i < pool.size() else -1)
	var o := w.fighter(id)
	if o == null or o == f or w.is_user_fighter(o) or o.retired or o.division != f.division or o.bout_id >= 0 or o.suspension > 0 or not o.injury.is_empty():
		return null
	return o


static func pitches(w: GameWorld, f: Fighter) -> Array:
	if not can_publish(w, f):
		return []
	var t := w.team(f.team_id)
	if w.role == "atleta":
		var current := int(w.athlete.get("home",-1))
		for teacher: Dictionary in w.user_team().staff:
			if teacher.has("gym"):
				current = int(teacher.gym)
				break
		t = w.team(current)
	var group := t.name if t != null else I18n.t("minha equipe")
	var city := f.city if f.city != "" else I18n.t("minha cidade")
	var together := I18n.t("Eu entro no cage, mas a vitória começa com quem abre a porta da %s todo dia. Obrigado, equipe.") % group
	var fans := I18n.t("Quem acompanha minhas lutas de perto? Quero ver as fotos de quem torce lá em %s!") % city
	if f.streak < 0:
		together = I18n.t("A derrota dói. Na %s tem gente que já estava do meu lado antes da primeira vitória. É com essa turma que volto.") % group
		fans = I18n.t("Li as mensagens depois da derrota. Quem segue comigo na volta? Mandem um salve de %s.") % city
	elif f.suspension > 0 or not f.injury.is_empty():
		together = I18n.t("Voltar com calma também faz parte do trabalho. A %s está comigo nessa fase.") % group
	var out := [
		{"k": "equipe", "title": I18n.t("Mostrar os bastidores"), "quote": together, "tag": I18n.t("Melhora a imagem e o respeito")},
		{"k": "torcida", "title": I18n.t("Chamar a torcida"), "quote": fans, "tag": I18n.t("Aumenta o alcance nas redes")},
	]
	if not f.history.is_empty():
		var last := w.bout(int(f.history.back().get("bout", -1)))
		if last != null and last.status == "feita" and last.has(f.id) and w.week - last.week <= 6 and not last.result.get("method", "") in ["NC", "SR"] and last.press.get("t", "") != "analise":
			var review := Press._review(last, f)
			if review != "":
				out.append({"k": "analise", "title": I18n.t("Comentar a última luta"), "quote": review, "bout": last.id,
					"tag": I18n.t("Ganha respeito entre os atletas")})
	var o := _pitch_target(w, f)
	if o != null and Rivalry.act_wait(w, f, o) == 0:
		var signed := f.bout_id >= 0
		var quote := I18n.t("%s A data está marcada. Quero ver se o discurso se sustenta na luta.") % handle(o) if signed else I18n.t("%s A categoria inteira quer ver essa luta. Se você topar, meu empresário atende hoje.") % handle(o)
		out.append({"k": "desafio", "title": I18n.t("Provocar %s") % o.short_name(), "quote": quote, "target": o.id,
			"tag": I18n.t("Mais rivalidade e seguidores. Risco para a imagem.")})
	for p: Dictionary in out:
		var fit := Persona.mic_fit(f, "provocar" if p.k == "desafio" else String(p.k))
		p["fit"] = fit
		if fit != 0:
			p["tag"] += I18n.t(" A moral sobe.") if fit > 0 else I18n.t(" A moral cai.")
	return out


## Revalida autor, alvo, prazos e texto. Um segundo toque não paga de novo.
static func publish(w: GameWorld, f: Fighter, key: String, target_id: int = -1) -> Dictionary:
	for p: Dictionary in pitches(w, f):
		if p.k != key or int(p.get("target", -1)) != target_id:
			continue
		var target := w.fighter(target_id)
		w.site["team_post"] = w.week
		f.social["campaign"] = w.week
		var before := followers(f)
		match key:
			"equipe":
				Repute.add(w, f, 2.0, 1.0, "equipe")
			"analise":
				Repute.add(w, f, 0.0, 2.0, "análise")
			"torcida":
				bump(f, 1.075 if Persona.voice(f) == "torcida" else 1.045)
			"desafio":
				var why := I18n.t("desafio nas redes")
				if Rivalry.add(w, f, target, 10.0, why):
					Rivalry._announce(w, f, target, why)
				Rivalry._mark_act(w, f, target)
				Repute.add(w, f, -1.5, 0.0, "desafio")
				bump(f, 1.055)
				w.add_news("rivalidade", I18n.t("%s provoca %s antes do confronto.") % [f.display_name(), target.display_name()] if f.bout_id >= 0 else I18n.t("%s desafia %s nas redes. Ainda não há luta marcada.") % [f.display_name(), target.display_name()], [f.id, target.id])
		if int(p.fit) != 0:
			Morale.bump(w, f, float(p.fit) * 2.0, I18n.t("Publicação da equipe"))
		var entry := reaction(w, f, target, String(p.quote), key, f.bout_id if target != null else int(p.get("bout", -1)))
		entry["team"] = true
		entry["gain"] = followers(f) - before
		return entry
	return {}


## Canais de leitura do feed. O filtro é aplicado antes do limite de tela.
static func timeline(w: GameWorld, mode: String, bout_id: int = -1) -> Array:
	var posts := feed(w)
	var rows := []
	for i in range(posts.size() - 1, -1, -1):
		var p: Dictionary = posts[i]
		var f := w.fighter(int(p.get("f", -1)))
		if f == null or (bout_id >= 0 and int(p.get("b", -1)) != bout_id):
			continue
		if mode == "seguindo":
			var o := w.fighter(int(p.get("o", -1)))
			if not (w.is_followed(f) or w.is_followed(o) or w.is_user_fighter(f) or w.is_user_fighter(o)):
				continue
		if mode == "alta" and w.week - int(p.get("wk", 0)) > 2:
			continue
		rows.append(p)
	if mode == "alta":
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ax := float(a.get("lk", 0)) / (1.0 + float(w.week - int(a.wk)))
			var bx := float(b.get("lk", 0)) / (1.0 + float(w.week - int(b.wk)))
			return ax > bx if ax != bx else int(a.f) < int(b.f))
	return rows


## Dá prioridade a uma luta importante que ficou de fora dos doze posts
## correntes. A estreia do card regional não precisa silenciar o evento maior.
static func _headline_reactions(w: GameWorld) -> void:
	var candidates: Array = []
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "feita" or String(b.result.get("method", "")) in ["SR", "NC"]:
				continue
			var a := w.fighter(b.a)
			var o := w.fighter(b.b)
			if a == null or o == null:
				continue
			var home := w.is_user_fighter(a) or w.is_user_fighter(o)
			var watched := w.is_followed(a) or w.is_followed(o)
			if not (home or watched or b.title or (b.main_event and ev.tier >= 1)):
				continue
			var score := (15 if home else 0) + (8 if watched else 0) + (5 if b.title else 0) + ev.tier
			candidates.append([score, b])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1].id < b[1].id)
	var spoken := {}
	for p: Dictionary in feed(w):
		if p.has("b") and p.k in ["entrevista", "promessa", "vitoria", "empate", "derrota"]:
			spoken[[int(p.b), int(p.f)]] = true
	var n := 0
	for pair: Array in candidates:
		var b: Bout = pair[1]
		var win := int(b.result.get("winner_id", -1))
		var first := win if win >= 0 else b.a
		for id: int in [first, b.other(first)]:
			var f := w.fighter(id)
			if f == null or f.retired or spoken.has([b.id, id]):
				continue
			var line := result_voice(w, b, f)
			if line == "":
				continue
			var k := "empate" if win < 0 else ("vitoria" if win == id else "derrota")
			reaction(w, f, w.fighter(b.other(id)), line, k, b.id)
			n += 1
			if n >= 3:
				return


## Quem posta de forma que o mundo vê: tem nome, é da equipe do jogador ou é seguido.
static func _visible(w: GameWorld, f: Fighter) -> bool:
	return f != null and not f.retired and f.is_pro() and (f.popularity >= 22.0 or w.is_user_fighter(f) or w.is_followed(f))


const FIGHT_WEEK := ["Sábado tem guerra. %s, te vejo no octógono.", "Semana de luta. Cabeça no lugar.",
	"Último treino feito. Agora é com Deus e com as mãos. %s, prepara.", "Camp fechado. Falta encarar %s."]
const FIGHT_WEEK_HOT := ["%s, aproveita a última semana de cara inteira.", "Depois da luta ninguém vai lembrar seu nome, %s."]
const TRAINING := ["Duas sessões hoje. O corpo reclama, a cabeça agradece.", "Sparring pesado. Ninguém aqui está de brincadeira.",
	"Domingo de cardio. Quem quer ser campeão não descansa.", "Um ano atrás eu nem sonhava com isso. Obrigado, equipe.",
	"Treino de wrestling às 6h. Bom dia para quem é bom dia.", "Uma sessão a menos, um passo a mais."]
const PUBLI := ["Recuperação em dia com o meu suplemento de confiança. Link na bio.", "Novo calção da marca que me acompanha desde o começo. Cupom no perfil.",
	"Parceria fechada! Quem me acompanha sabe que eu só indico o que uso.", "Lançamento da minha linha de luvas. Corre que é limitado."]
const FAMILY := ["O melhor cinturão que eu tenho está em casa.", "Folga com a família. Recarregando.", "Visitei a escola onde comecei. Foi lá que tudo começou."]
const REPLY_HOT := ["%s? Quem? Vai subir no ranking antes de falar meu nome.", "Manda o contrato, %s. Assino sem ler.",
	"%s quer fama nas minhas costas. Vou dar o que ele pediu."]
const REPLY_COOL := ["Respeito o %s, mas não escolho adversário. Quem a organização mandar.", "Sigo focado no meu caminho. Se for o %s, que seja."]
const REPLY_F := ["%s? Quem? Vai subir no ranking antes de falar meu nome.", "Manda o contrato, %s. Assino sem ler.",
	"%s quer fama nas minhas costas. Vou dar o que ela pediu."]


## Toda semana (depois das lutas e do ranking): o que os atletas postaram.
static func week(w: GameWorld) -> void:
	var r := _r(w, [w.week, "feed"])
	var n := 0
	# Resultados da semana que passou.
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 1):
		for bid: int in ev.bouts:
			if n >= POSTS_WEEK:
				break
			var b := w.bout(bid)
			if b == null or b.status != "feita":
				continue
			var win := w.fighter(int(b.result.get("winner_id", -1)))
			if win == null:
				continue
			var lose := w.fighter(b.other(win.id))
			if lose == null or String(b.result.get("method", "")) in ["SR", "NC"]:
				continue
			var speaker := int(b.press.get("fid", -1)) if b.press.has("t") or b.press.has("followup") else -1
			if _visible(w, win) and r.randf() < (0.95 if w.is_user_fighter(win) else 0.45 + win.popularity / 200.0):
				if String(b.result.get("method", "DEC")) in ["KO", "TKO"]:
					bump(win, 1.04 if not Persona.has(win, "showman") else 1.08)
				if speaker != win.id:
					var p := post(w, win, "vitoria", result_voice(w, b, win), lose, 1.6 if ev.tier == 2 else 1.0)
					p["b"] = b.id
					n += 1
			if lose.id != speaker and _visible(w, lose) and r.randf() < 0.3:
				reaction(w, lose, win, result_voice(w, b, lose), "derrota", b.id)
				n += 1
	# Semana de luta (as lutas desta semana e da próxima).
	for ev2: FightEvent in Calendar.events_in_week(w, w.week):
		if n >= POSTS_WEEK:
			break
		for bid2: int in ev2.bouts:
			var b2 := w.bout(bid2)
			if b2 == null or b2.status != "marcada" or n >= POSTS_WEEK:
				continue
			for side in 2:
				var f := w.fighter(b2.a if side == 0 else b2.b)
				var o := w.fighter(b2.b if side == 0 else b2.a)
				if o == null or not _visible(w, f) or r.randf() > (0.5 if w.is_user_fighter(f) else 0.18 + f.popularity / 300.0):
					continue
				var hot := Persona.hothead(f) or Persona.has(f, "falastrao") or Rivalry.heat(w, f, o) >= 30.0
				var x5 := _pick(r, FIGHT_WEEK_HOT if hot else FIGHT_WEEK)
				var teaser := x5 % o.short_name() if x5.contains("%s") else x5
				if b2.short_notice == f.id:
					teaser = I18n.t("O telefone tocou. Vou enfrentar %s no %s com pouco tempo de preparação.") % [o.short_name(), ev2.name]
				elif Rivalry.meetings(f, o.id) > 0:
					teaser = I18n.t("Outra vez frente a frente com %s. Desta vez em %s.") % [o.short_name(), ev2.city]
				elif ev2.nation == f.nation:
					teaser = I18n.t("Lutar em casa muda tudo. Quero ouvir %s quando eu entrar para enfrentar %s!") % [ev2.city, o.short_name()]
				reaction(w, f, o, teaser, "semana", b2.id)
				n += 1
				break
	# O dia a dia de quem tem nome: treino, família e publicidade.
	var stars: Array = []
	for f2: Fighter in w.fighters.values():
		if _visible(w, f2) and f2.popularity >= 30.0:
			stars.append(f2)
	stars.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var guard := 0
	while n < POSTS_WEEK and not stars.is_empty() and guard < 8:
		guard += 1
		var f3: Fighter = stars[r.randi_range(0, stars.size() - 1)]
		var roll := r.randf()
		if roll < 0.35 and publi(f3) > 0.0:
			post(w, f3, "publi", _pick(r, PUBLI), null, 0.6)
		elif not f3.injury.is_empty() or f3.suspension > 0:
			post(w, f3, "vida", I18n.t("Hoje é dia de cuidar do corpo. Obrigado pelas mensagens. Quando tiver data para voltar, aviso aqui."))
		elif roll < 0.8:
			post(w, f3, "treino", _pick(r, TRAINING))
		else:
			post(w, f3, "vida", _pick(r, FAMILY), null, 1.3)
		n += 1
	_headline_reactions(w)


## A provocação saiu (Rivalry._callouts ou a coletiva): vira post, e o provocado às vezes responde.
static func callout(w: GameWorld, loud: Fighter, target: Fighter, text: String) -> void:
	var t := text
	var q := text.find("\"")
	if q >= 0:
		t = text.substr(q + 1).trim_suffix("\"")
	post(w, loud, "provoca", "%s %s" % [handle(target), t], target, 1.4)
	bump(loud, 1.02)
	var r := _r(w, [w.week, loud.id, target.id, "resposta"])
	# Provocação a um atleta do jogador (empresário) chega como decisão: responder, pedir a luta
	# ou deixar passar. Só quando quem provoca tem nome (senão é só barulho).
	if not w.is_president() and w.is_user_fighter(target) and target.is_pro() and (loud.popularity >= 30.0 or w.rank_of(loud) > 0) \
			and Decisions.find(w, "crise", target.id).is_empty():
		var opts := [["Responder à altura", "Mais seguidores e mais barulho; a rivalidade esquenta."],
			["Pedir a luta", "Desafia %s. A luta fica mais perto e vende mais." % loud.short_name()],
			["Deixar passar", "Nada muda; a imagem de quem não cai em provocação melhora um pouco."]]
		Decisions.add(w, "crise", target.id, "%s provocou %s nas redes" % [loud.short_name(), target.short_name()],
			"%s marcou %s: \"%s\". A imprensa já repercute." % [loud.display_name(), handle(target), t], opts, 2, w.week + 2, {"kind": "farpa", "o": loud.id})
		return
	if r.randf() < (0.75 if Persona.hothead(target) or Persona.has(target, "falastrao") else 0.3):
		var hot := Persona.hothead(target) or Persona.has(target, "falastrao")
		var lst: Array = (REPLY_F if target.is_female() else REPLY_HOT) if hot else REPLY_COOL
		post(w, target, "resposta", _pick(r, lst) % loud.short_name(), loud, 1.2)
		Rivalry.add(w, loud, target, 8.0 if hot else 2.0, "troca de farpas nas redes")


# --- Polêmicas -------------------------------------------------------------------------------

const KINDS := {
	"post": "Post ofensivo",
	"briga": "Briga fora do octógono",
	"aposta": "Apostas em lutas",
	"bolsa": "Ataque à organização",
	"balada": "Balada na semana da luta",
	"entrevista": "Entrevista infeliz",
}


static func _kind_weights(w: GameWorld, f: Fighter) -> Dictionary:
	var out := {"post": 1.0, "entrevista": 0.6}
	if Persona.hothead(f) or Persona.has(f, "encrenqueiro"):
		out["briga"] = 0.9
	if Persona.has(f, "festeiro"):
		out["balada"] = 1.2
	elif f.bout_id >= 0:
		out["balada"] = 0.2
	if Persona.has(f, "mercenario") or (Promotions.on_roster(w, f) and f.popularity >= 45.0):
		out["bolsa"] = 0.8
	out["aposta"] = 0.08
	return out


## Uma polêmica (Vida, uma vez ou outra por ano para os falastrões). Mexe em imagem, fama,
## seguidores, patrocínio e bolso; a da equipe do jogador vira crise com prazo.
static func controversy(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	var ws := _kind_weights(w, f)
	var keys: Array = ws.keys()
	keys.sort()
	var tot := 0.0
	for k: String in keys:
		tot += float(ws[k])
	var x := r.randf() * tot
	var kind := String(keys.back())
	for k: String in keys:
		x -= float(ws[k])
		if x <= 0.0:
			kind = k
			break
	var o := Combate._target(w, f)
	var t := ""
	var fine := 0.0
	var susp := 0
	match kind:
		"post":
			t = ("Postou um vídeo zombando de %s. Choveram críticas e o vídeo passou de um milhão de visualizações." % o.display_name()) if o != null and r.randf() < 0.6 else \
				_pick(r, ["Um post ofensivo rendeu críticas, pedido de desculpas e muita audiência.", "Discutiu com fãs nas redes e apagou os posts no dia seguinte. O print ficou."])
			Repute.add(w, f, -6.0, -1.0, "redes")
			Fame.add(w, f, 2.5)
			bump(f, 1.25)
			if o != null and t.contains(o.display_name()):
				Rivalry.add(w, f, o, 10.0, "provocação nas redes")
		"briga":
			t = ("Saiu no braço com %s no saguão do hotel do evento. A segurança separou; a organização multou os dois." % o.display_name()) if o != null else \
				"Brigou com um fã na saída de um restaurante. O vídeo correu as redes."
			fine = 15000.0 + f.popularity * 400.0
			Repute.add(w, f, -5.0, -3.0, "briga")
			Fame.add(w, f, 3.0)
			bump(f, 1.2)
			if o != null:
				Rivalry.add(w, f, o, 20.0, "briga no hotel")
				Fortuna.spend(o, fine * 0.5)
		"aposta":
			t = "A comissão abriu investigação: apostou em lutas da própria organização por meio de um amigo. Suspensão e multa."
			fine = 25000.0 + f.popularity * 600.0
			susp = 16 + r.randi_range(0, 14)
			Repute.add(w, f, -9.0, -10.0, "apostas")
			bump(f, 1.1)
		"bolsa":
			t = _pick(r, ["Criticou em público o que a organização paga aos atletas: \"A gente sangra e eles ficam com tudo.\" Os fãs aplaudiram, a cúpula não.",
				"Postou o contracheque da última luta e perguntou se aquilo é salário de quem enche arena."])
			Repute.add(w, f, 4.0, 1.0, "bolsa")
			Fame.add(w, f, 2.0)
			bump(f, 1.15)
			f.social["atrito"] = w.week
		"balada":
			t = "Um vídeo numa balada às três da manhã, a dez dias da luta, rodou as redes. A equipe jura que era aniversário de um amigo."
			Repute.add(w, f, -3.0, -2.0, "balada")
			Morale.bump(w, f, -4.0, "Exposição nas redes")
			bump(f, 1.12)
		_:
			t = _pick(r, ["Numa entrevista disse que \"metade da categoria é fraude\". Os colegas não gostaram.",
				"Falou demais num podcast e passou a semana se explicando."])
			Repute.add(w, f, -4.0, -2.0, "entrevista")
			Fame.add(w, f, 1.5)
			bump(f, 1.08)
	# Patrocinador sai quando a imagem afunda.
	if f.image <= -35.0 and r.randf() < 0.5:
		f.social["sp"] = snappedf(float(f.social.get("sp", 1.0)) * 0.7, 0.01)
		t += " Um patrocinador rompeu o contrato."
	if fine > 0.0:
		Fortuna.spend(f, fine)
	Vida.record(w, f, "polemica", String(KINDS[kind]), t, "bad")
	post(w, f, "polemica", t, o, 2.0)
	if w.is_user_fighter(f):
		_crisis(w, f, kind, susp)
	elif susp > 0:
		Vida._suspend(w, f, susp)


static func _crisis(w: GameWorld, f: Fighter, kind: String, susp: int) -> void:
	var text := "A polêmica de %s tomou conta das redes. A assessoria pede uma linha antes que a história cresça." % f.short_name()
	var opts: Array = []
	if kind == "aposta":
		text = "A comissão quer suspender %s por %d semanas por apostas. Dá para recorrer, com advogado." % [f.short_name(), susp]
		opts = [["Aceitar a suspensão", "%d semanas parado, a imagem se recupera aos poucos." % susp], ["Recorrer", "Advogado de %s; a suspensão pode cair pela metade, ou não." % Fmt.money(20000.0)]]
		Decisions.add(w, "crise", f.id, "Investigação por apostas", text, opts, 0, w.week + 2, {"kind": kind, "susp": susp})
		return
	opts = [["Pedir desculpas", "A imagem se recupera; ele fica contrariado e a história morre."],
		["Defender o atleta", "Mais barulho e mais seguidores; a imagem cai mais e ele agradece."],
		["Ficar em silêncio", "A história esfria sozinha em algumas semanas."]]
	Decisions.add(w, "crise", f.id, "Crise nas redes: %s" % String(KINDS.get(kind, "Polêmica")).to_lower(), text, opts, 2, w.week + 2, {"kind": kind})


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null:
		return ""
	var a: Dictionary = d.get("a", {})
	if String(a.get("kind", "")) == "farpa":
		var loud := w.fighter(int(a.get("o", -1)))
		if loud == null or loud.retired:
			return ""
		match i:
			0:
				var hot := Persona.hothead(f) or Persona.has(f, "falastrao")
				var lst: Array = (REPLY_F if f.is_female() else REPLY_HOT) if hot else REPLY_COOL
				post(w, f, "resposta", _pick(_r(w, [w.week, f.id, "farpa"]), lst) % loud.short_name(), loud, 1.4)
				bump(f, 1.08)
				Rivalry.add(w, loud, f, 10.0, "troca de farpas nas redes")
				return "%s respondeu. Os seguidores gostaram." % f.short_name()
			1:
				post(w, f, "provoca", "%s Para de falar e assina o contrato. Da minha parte, está fechado." % handle(loud), loud, 1.8)
				bump(f, 1.12)
				Fame.add(w, f, 1.0)
				Rivalry.add(w, loud, f, 22.0, "pediu a luta nas redes")
				return "%s pediu a luta. Os promotores estão de olho." % f.short_name()
		Repute.add(w, f, 2.0, 0.0, "ignorou provocação")
		return "%s deixou passar." % f.short_name()
	if String(a.get("kind", "")) == "aposta":
		var susp := int(a.get("susp", 16))
		if i == 1:
			var t := w.user_team()
			if t != null:
				t.add_money(w.week, "Advogado: %s" % f.short_name(), -20000.0)
			if _r(w, [w.week, f.id, "recurso"]).randf() < 0.55:
				susp = int(susp / 2.0)
				Vida._suspend(w, f, susp)
				return "O recurso funcionou: %d semanas de suspensão." % susp
			Vida._suspend(w, f, susp)
			return "O recurso não colou: %d semanas de suspensão." % susp
		Vida._suspend(w, f, susp)
		Repute.add(w, f, 2.0, 1.0, "aceitou")
		return "%s cumpre %d semanas de suspensão." % [f.short_name(), susp]
	match i:
		0:
			Repute.add(w, f, 5.0, 1.0, "desculpas")
			Morale.bump(w, f, -3.0, "Pediu desculpas em público")
			post(w, f, "polemica", "Errei e peço desculpas a quem se sentiu ofendido. Sigo aprendendo.", null, 1.5)
			return "%s pediu desculpas. A história morreu." % f.short_name()
		1:
			Repute.add(w, f, -3.0, -1.0, "defendeu")
			Fame.add(w, f, 2.0)
			bump(f, 1.15)
			Morale.bump(w, f, 5.0, "A equipe ficou do lado dele")
			post(w, f, "polemica", "Não vou pedir desculpas por ser quem eu sou. Quem é de verdade está comigo.", null, 2.0)
			return "A academia defendeu %s. Mais barulho, mais seguidores." % f.short_name()
	Repute.add(w, f, -1.0, 0.0, "silencio")
	return "Silêncio. A história esfria em algumas semanas."


## Mensal: o multiplicador de seguidores volta devagar para o normal e as publis pagam.
static func month(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if f.social.has("m"):
			var m := float(f.social["m"])
			f.social["m"] = snappedf(m + (1.0 - m) * 0.06, 0.001)
		var p := publi(f) * 4.0
		if p > 0.0:
			Fortuna.earn(w, f, p * (1.0 - (float(f.contract.get("cut", 0.2)) if w.is_user_fighter(f) else 0.0)))
