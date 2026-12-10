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
	"provoca": "Provocação", "resposta": "Resposta", "polemica": "Polêmica", "vida": "Vida", "liga": "Contrato"}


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


static func post(w: GameWorld, f: Fighter, kind: String, text: String, target: Fighter = null, likes_k: float = 1.0) -> void:
	if f == null or text == "":
		return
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


## Quem posta de forma que o mundo vê: tem nome, é da equipe do jogador ou é seguido.
static func _visible(w: GameWorld, f: Fighter) -> bool:
	return f != null and not f.retired and f.is_pro() and (f.popularity >= 22.0 or w.is_user_fighter(f) or w.is_followed(f))


const WIN_KO := ["Falei que não passava do %d. Obrigado, %s. Quem é o próximo?", "Boa noite, %s. Round %d e casa.",
	"Treino duro, mão pesada. Round %d. Obrigado a todos que acreditaram."]
const WIN_SUB := ["Pegou no pescoço, acabou. Respeito ao %s. Bora pra próxima.", "Faixa preta não é enfeite. Obrigado, %s, pela luta.",
	"Jiu-jitsu é para quem treina. Agradeço a equipe toda."]
const WIN_DEC := ["Quinze minutos de guerra e o braço levantado. Respeito ao %s.", "Não foi bonito, foi vitória. Volto para a academia amanhã.",
	"Os juízes viram o que todo mundo viu. Próximo degrau."]
const LOSS := ["Hoje não foi meu dia. Parabéns ao %s. Volto mais forte.", "Dói, mas faz parte. Obrigado pelas mensagens.",
	"Sem desculpas. Ele foi melhor hoje. A gente se vê de novo.", "Perdi uma luta, não a fome. Já estou pensando na volta."]
const LOSS_ANGRY := ["Roubaram minha luta. Todo mundo viu.", "Os juízes precisam ser investigados. Revanche já."]
const FIGHT_WEEK := ["Sábado tem guerra. %s, te vejo no octógono.", "Semana de luta. Peso no lugar, cabeça no lugar.",
	"Último treino feito. Agora é com Deus e com as mãos. %s, prepara.", "Camp fechado. Só falta pegar o %s."]
const FIGHT_WEEK_HOT := ["%s, aproveita a última semana de cara inteira.", "Depois de sábado ninguém mais lembra o nome do %s."]
const TRAINING := ["Duas sessões hoje. O corpo reclama, a cabeça agradece.", "Sparring pesado. Ninguém aqui está de brincadeira.",
	"Domingo de cardio. Quem quer ser campeão não descansa.", "Um ano atrás eu nem sonhava com isso. Obrigado, equipe.",
	"Treino de wrestling às 6h. Bom dia para quem é bom dia.", "Dia de corte de peso começou. Paciência."]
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
			if _visible(w, win) and r.randf() < (0.95 if w.is_user_fighter(win) else 0.45 + win.popularity / 200.0):
				var m := String(b.result.get("method", "DEC"))
				var t := ""
				if m in ["KO", "TKO"]:
					var x := _pick(r, WIN_KO)
					t = x % [int(b.result.get("round", 1)), lose.short_name()] if x.begins_with("Falei") else (x % [lose.short_name(), int(b.result.get("round", 1))] if x.begins_with("Boa") else x % int(b.result.get("round", 1)))
					bump(win, 1.04 if not Persona.has(win, "showman") else 1.08)
				elif m == "FIN":
					var x2 := _pick(r, WIN_SUB)
					t = x2 % lose.short_name() if x2.contains("%s") else x2
				else:
					var x3 := _pick(r, WIN_DEC)
					t = x3 % lose.short_name() if x3.contains("%s") else x3
				post(w, win, "vitoria", t, lose, 1.6 if ev.tier == 2 else 1.0)
				n += 1
			if lose != null and _visible(w, lose) and r.randf() < 0.3:
				var angry := m_dec(b) and (Persona.hothead(lose) or Persona.has(lose, "falastrao"))
				var x4 := _pick(r, LOSS_ANGRY if angry else LOSS)
				post(w, lose, "derrota", x4 % win.short_name() if x4.contains("%s") else x4, win, 0.8)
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
				if not _visible(w, f) or r.randf() > (0.5 if w.is_user_fighter(f) else 0.18 + f.popularity / 300.0):
					continue
				var hot := Persona.hothead(f) or Persona.has(f, "falastrao") or Rivalry.heat(w, f, o) >= 30.0
				var x5 := _pick(r, FIGHT_WEEK_HOT if hot else FIGHT_WEEK)
				post(w, f, "semana", x5 % o.short_name() if x5.contains("%s") else x5, o)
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
		elif roll < 0.8:
			post(w, f3, "treino", _pick(r, TRAINING))
		else:
			post(w, f3, "vida", _pick(r, FAMILY), null, 1.3)
		n += 1


static func m_dec(b: Bout) -> bool:
	return String(b.result.get("method", "DEC")) == "DEC"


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
			["Pedir a luta", "Ele chama %s para a briga; a luta fica mais perto e vende mais." % loud.short_name()],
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
		f.suspension = maxi(f.suspension, susp)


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
				post(w, f, "provoca", "%s Para de falar e assina o contrato. Eu estou pronto." % handle(loud), loud, 1.8)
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
				f.suspension = maxi(f.suspension, susp)
				return "O recurso funcionou: %d semanas de suspensão." % susp
			f.suspension = maxi(f.suspension, susp)
			return "O recurso não colou: %d semanas de suspensão." % susp
		f.suspension = maxi(f.suspension, susp)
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
