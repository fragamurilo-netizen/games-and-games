class_name Pedidos
extends RefCounted
## Os atletas falam. Quem está parado cobra luta, quem emendou vitórias quer ficar com uma parte maior
## da bolsa, quem perdeu nos cartões quer a revanche, quem apanha no treino reclama do colega, quem
## está infeliz pede para sair. Cada pedido nasce de alguma coisa que aconteceu de verdade no mundo,
## sai na voz de quem pede (Persona.voice) e a resposta fica: promessa tem prazo e é cobrada em público.
##
## - Empresário: a equipe dele. Presidente: os nomes do elenco da liga. No papel de atleta não há pedido.
## - O pedido é uma decisão com prazo (`Decisions`, tipo "pedido"); sem resposta, vale a opção padrão.
## - Fora do alcance do jogador, os outros atletas do UFC também reclamam (`world`), a organização
##   responde semanas depois e o Combate conta os dois capítulos.
##
## f.vida["ped"] = {"w": semana do último pedido, "no": recusas seguidas, "p": {"k": promessa, "until", ...},
##                  "log": [[semana, tipo, desfecho]]}
## w.site["queixas"] = [{"wk", "f", "k", "o", "due", "st"}] · w.site["ped_w"] = semana do último pedido
##
## Sorteio próprio: nada aqui toca no `w.rng` (menos o desafio aceito pelo jogador, que já usava).

const GAP := 16
## O mesmo atleta não volta com o mesmo assunto antes disso (semanas).
const SAME := 52
const TITLES := {"luta": "%s quer lutar", "comissao": "%s quer rever a sua parte", "adversario": "%s já escolheu {o próximo|a próxima} rival",
	"revanche": "%s quer a revanche", "camp": "%s quer treinar fora", "treinador": "%s reclama da comissão técnica",
	"categoria": "%s não quer mais esse corte", "folga": "%s pede um tempo", "adiantamento": "%s pede dinheiro adiantado",
	"colega": "%s reclama de um colega", "disputa": "%s cobra o cinturão", "saida": "%s quer sair", "juiz": "%s contesta os juízes",
	"bolsa": "%s quer um contrato melhor", "card": "%s não quer mais as preliminares", "casa": "%s quer lutar em casa",
	"liberacao": "%s pede para sair da liga"}

## A fala por jeito de ser. {o|a} segue o gênero de quem fala; %s é o nome em questão, quando há.
const QUOTES := {
	"luta": {"provoca": "Eu assinei para lutar, não para fazer sombra no espelho. Me arruma alguém.", "bolsa": "Atleta parado não recebe. As contas não estão paradas.",
		"grupo": "O pessoal está afiado e eu também. Só falta a data.", "torcida": "A torcida já me pergunta na rua se eu parei. Não parei.",
		"desafio": "Qualquer um, em qualquer cidade. Só não me deixa aqui.", "": "Estou inteir{o|a}, treinando e sem luta. Preciso de uma data."},
	"comissao": {"provoca": "Quem toma soco na cara sou eu. Quero uma fatia maior.", "bolsa": "Fiz as contas das últimas lutas. A minha parte está pequena.",
		"grupo": "Não quero brigar com ninguém daqui. Só acho que já dá para rever isso.", "": "Quando assinei eu não tinha essas vitórias. Vamos rever a porcentagem."},
	"adversario": {"provoca": "{O|A} %s fala demais. Marca comigo que o assunto acaba.", "bolsa": "Luta com %s vende. É boa para mim e é boa para você.",
		"tecnica": "Vi as lutas de %s a semana inteira. Tem um buraco ali e eu sei entrar.", "": "Quero %s. É a luta que faz sentido agora."},
	"revanche": {"provoca": "{O|A} %s sabe que não ganhou aquilo com folga. Quero de novo.", "grupo": "Não dormi direito desde aquela noite. Preciso corrigir isso contra %s.",
		"tecnica": "Já sei onde perdi. Com um camp inteiro para %s, a história muda.", "": "Quero %s de novo. Não consigo pensar em outra luta."},
	"camp": {"provoca": "Aqui eu já bati em todo mundo. Preciso de gente que me bata.", "tecnica": "Faço os mesmos treinos com as mesmas pessoas. Preciso de outro olhar.",
		"grupo": "Gosto daqui, mas parei de crescer. Queria umas semanas fora e volto.", "": "Meu jogo parou. Quero fazer um camp em outra academia."},
	"treinador": {"provoca": "Quem está me ensinando %s aqui? Eu estou ensinando os outros.", "tecnica": "Falta alguém de %s que enxergue o detalhe. Hoje eu treino isso no escuro.",
		"": "Não dá para subir sem um treinador de %s de verdade."},
	"categoria": {"provoca": "Ninguém aqui passa a semana sem água no meu lugar. Vou subir.", "tecnica": "Entro na luta gastando no primeiro round o que eu perdi na sauna.",
		"": "Esse peso está acabando comigo. Quero subir de categoria."},
	"folga": {"grupo": "Minha família me vê por chamada de vídeo. Preciso de uns dias em casa.", "provoca": "Se eu olhar para mais uma manopla esta semana, eu mordo.",
		"torcida": "Preciso de praia, de música e de ninguém gritando 'mais um round'.", "": "Preciso parar um pouco. O corpo e a cabeça pediram junto."},
	"adiantamento": {"bolsa": "Deu errado um investimento. Desconta da próxima bolsa.", "grupo": "Tenho vergonha de pedir, mas é para a minha família.",
		"": "Estou apertad{o|a}. Dá para adiantar um pedaço da próxima bolsa?"},
	"colega": {"provoca": "%s treina como se valesse cinturão. Da próxima vez eu respondo igual.", "tecnica": "Sparring com %s vira briga. Eu não aprendo nada e saio machucad{o|a}.",
		"": "Não quero mais fazer sparring com %s. Uma hora alguém se machuca."},
	"disputa": {"provoca": "Quantos mais eu preciso derrubar? {O campeão|A campeã} está fugindo de mim.", "bolsa": "O cinturão muda a vida de quem ganha. Já fiz por merecer.",
		"grupo": "Respeito a fila. Só que a fila sou eu.", "tecnica": "Já bati quem tinha para bater. O próximo passo é o cinturão.", "": "Eu fiz a minha parte. Quero disputar o cinturão."},
	"saida": {"provoca": "Aqui não dá mais. Me libera e cada um segue a vida.", "bolsa": "Recebi conversa melhor. Prefiro sair sem briga.",
		"grupo": "Tentei, você sabe que eu tentei. Não estou feliz aqui.", "": "Quero sair. Não quero cumprir contrato de cara fechada."},
	"juiz": {"provoca": "Os juízes viram a luta de costas. Todo mundo sabe quem ganhou.", "tecnica": "Revi round por round. Dois são meus. Alguém precisa explicar esse cartão.",
		"grupo": "Não vou atacar o adversário. Mas aquele resultado está errado.", "": "Eu ganhei aquela luta. Quero que alguém reveja os cartões."},
	"bolsa": {"provoca": "Eu encho a arena e recebo troco. Ou melhora ou arruma outr{o|a} para vender ingresso.", "bolsa": "Eu sei quanto entra de bilheteria quando o meu nome está no cartaz.",
		"grupo": "Tenho uma equipe inteira para pagar. O valor de hoje não cobre.", "torcida": "A torcida vem me ver. Só quero que o contrato reconheça isso.", "": "O contrato é de antes dessas vitórias. Quero rever a bolsa."},
	"card": {"provoca": "Preliminar é para quem está chegando. Eu já cheguei.", "torcida": "Lutei com metade da arena vazia. Meu público merece ver no horário bom.",
		"": "Com o que eu já fiz, meu lugar é no card principal."},
	"casa": {"grupo": "Minha mãe nunca me viu lutar ao vivo. Me põe nesse card.", "torcida": "Você não imagina o barulho que vai ser. Me põe nesse card.", "": "É a minha cidade, a minha gente. Quero estar nesse card."},
	"liberacao": {"provoca": "Não me querem lutando? Então me soltem.", "bolsa": "Tem liga pagando melhor. Prefiro sair pela porta da frente.", "": "Quero o fim do contrato. Aqui eu não ando mais."},
}


static func _rng(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "pedidos", salt])
	return r


static func _data(f: Fighter) -> Dictionary:
	if not f.vida.has("ped"):
		f.vida["ped"] = {"w": -999, "no": 0, "log": []}
	return f.vida["ped"]


## "{o|a}" pelo gênero de quem fala ou de quem se fala.
static func gender(f: Fighter, text: String) -> String:
	var out := text
	var i := out.find("{")
	while i >= 0:
		var j := out.find("}", i)
		if j < 0:
			break
		var parts := out.substr(i + 1, j - i - 1).split("|")
		out = out.substr(0, i) + (parts[1] if f.is_female() and parts.size() > 1 else parts[0]) + out.substr(j + 1)
		i = out.find("{")
	return out


static func quote(f: Fighter, kind: String, name: String = "") -> String:
	var table: Dictionary = QUOTES.get(kind, {})
	var t := gender(f, I18n.t(String(table.get(Persona.voice(f), table.get("", "")))))
	if name != "" and t.contains("%s"):
		# "O Fulano" vira "A Fulana" quando se fala de uma mulher: as categorias não se misturam.
		if f.is_female():
			t = t.replace("O %s", "A %s")
		t = t % name
	return t


# --- A semana ---------------------------------------------------------------------------------

static func week(w: GameWorld) -> void:
	if w.role == "atleta":
		_world(w)
		return
	_promises(w)
	if w.is_president():
		_ask_president(w)
	else:
		_ask_manager(w)
		_world(w)


static func _can_ask(w: GameWorld, f: Fighter) -> bool:
	return f.is_pro() and not f.retired and w.week - int((f.vida.get("ped", {}) as Dictionary).get("w", -999)) >= GAP \
		and Decisions.of_fighter(w, f.id).is_empty() and not (f.vida.get("ped", {}) as Dictionary).has("p")


static func _again(w: GameWorld, f: Fighter, kind: String) -> bool:
	return ((f.vida.get("ped", {}) as Dictionary).get("log", []) as Array).any(func(e: Array) -> bool: return String(e[1]) == kind and w.week - int(e[0]) < SAME)


static func _open(w: GameWorld) -> int:
	return w.decisions.filter(func(d: Dictionary) -> bool: return String(d["k"]) == "pedido").size()


static func _ask_manager(w: GameWorld) -> void:
	var team := w.user_fighters()
	var gap := 5 if team.size() <= 4 else (4 if team.size() <= 8 else 3)
	if w.week - int(w.site.get("ped_w", -99)) < gap or _open(w) >= 2:
		return
	var best: Array = []
	var top := 0.0
	for f: Fighter in team:
		if not _can_ask(w, f):
			continue
		var r := _rng(w, f.id)
		for c: Array in manager_cases(w, f):
			if _again(w, f, String(c[1])):
				continue
			var s := float(c[0]) * r.randf_range(0.5, 1.3) * lerpf(0.8, 1.2, float(Persona.profile(f).boldness))
			if s > top:
				top = s
				best = [f, c]
	# Nem toda vontade vira conversa: só o que incomoda de verdade.
	if best.is_empty() or top < 0.62:
		return
	open(w, best[0], String(best[1][1]), best[1][2])


static func _ask_president(w: GameWorld) -> void:
	if w.week - int(w.site.get("ped_w", -99)) < 3 or _open(w) >= 3 or Rival.raid_fighter(w) != null:
		return
	var best: Array = []
	var top := 0.0
	for f: Fighter in _names(w):
		if not _can_ask(w, f):
			continue
		var r := _rng(w, f.id)
		for c: Array in president_cases(w, f):
			if _again(w, f, String(c[1])):
				continue
			var s := float(c[0]) * r.randf_range(0.5, 1.3) * lerpf(0.8, 1.2, float(Persona.profile(f).ambition)) * (0.8 + f.popularity / 250.0)
			if s > top:
				top = s
				best = [f, c]
	if best.is_empty() or top < 0.7:
		return
	open(w, best[0], String(best[1][1]), best[1][2])


## Quem tem nome na liga: campeões, top 15 e as estrelas do elenco.
static func _names(w: GameWorld) -> Array:
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if w.is_president() and not Org.eligible(w, f):
			continue
		if not w.is_president() and (not FormHome.home(w, f) or w.is_user_fighter(f)):
			continue
		var rk := w.rank_of(f)
		if (rk >= 0 and rk <= 15) or f.popularity >= 45.0:
			out.append(f)
	return out


const FormHome := preload("res://scripts/systems/form_watch.gd")


# --- O que cada um tem para pedir --------------------------------------------------------------

static func _idle(w: GameWorld, f: Fighter) -> int:
	return w.week - f.last_fight_week


static func _fit(w: GameWorld, f: Fighter) -> bool:
	return f.injury.is_empty() and f.suspension <= 0 and f.bout_id < 0 and f.rest_until <= w.week


static func _last(f: Fighter) -> Dictionary:
	return f.history.back() if not f.history.is_empty() else {}


static func _split_loss(w: GameWorld, f: Fighter) -> Bout:
	var h := _last(f)
	if String(h.get("res", "")) != "D" or String(h.get("method", "")) != "DEC" or _idle(w, f) > 4:
		return null
	var b := w.bout(int(h.get("bout", -1)))
	return b if b != null and FightWeek._split(b) else null


static func _wanted(w: GameWorld, f: Fighter) -> Fighter:
	var best: Fighter = null
	var top := 0.0
	var mine := w.rank_of(f)
	for row: Array in Rivalry.of(w, f, 24.0):
		var o: Fighter = row[0] if row[0] is Fighter else w.fighter(int(row[0]))
		if o != null and not o.retired and o.division == f.division and o.bout_id < 0:
			var s := Rivalry.heat(w, f, o)
			if s > top:
				top = s
				best = o
	if best != null or mine < 2:
		return best
	var lst: Array = w.rankings.get(f.division, [])
	for i in range(maxi(0, mine - 5), mine - 1):
		var o := w.fighter(int(lst[i])) if i < lst.size() else null
		if o != null and o.bout_id < 0 and o.injury.is_empty() and not w.is_user_fighter(o) and o.popularity > top:
			top = o.popularity
			best = o
	return best


static func manager_cases(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var p := Persona.profile(f)
	var idle := _idle(w, f)
	var t := w.user_team()
	var cut := float(f.contract.get("cut", 0.0))
	var phase := Fase.kind(f)
	var offers := w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id)
	if _fit(w, f) and offers.is_empty() and idle >= 18 and idle < 400 and f.promise.is_empty():
		out.append([0.7 + (idle - 18) * 0.03, "luta", {"n": idle}])
	if f.streak >= 3 and cut >= 0.15 and int(f.contract.get("fights", 0)) >= 1:
		out.append([0.35 + f.streak * 0.07 + float(p.ambition) * 0.45, "comissao", {"cut": cut}])
	var lost := _last(f)
	if _fit(w, f) and String(lost.get("res", "")) == "D" and idle <= 14:
		var o := w.fighter(int(lost.get("opp", -1)))
		if o != null and not o.retired and Rivalry.last_was_close(f, o) and Matchmaker.face_reason(w, f, o) == "":
			out.append([0.75 + Rivalry.heat(w, f, o) * 0.006, "revanche", {"o": o.id}])
	if _fit(w, f) and f.streak >= 2 and offers.is_empty() and idle >= 6:
		var o2 := _wanted(w, f)
		if o2 != null and Matchmaker.challenge_block_reason(w, f, o2, false) == "":
			out.append([0.55 + Rivalry.heat(w, f, o2) * 0.007 + float(p.boldness) * 0.2, "adversario", {"o": o2.id}])
	if f.bout_id < 0 and f.injury.is_empty() and (phase in ["estagnou", "ma_fase"] or f.streak <= -2):
		out.append([0.85, "camp", {}])
	var weak := _weak_role(t, f)
	if weak != "" and f.level() >= 52:
		out.append([0.55 + (45.0 - t.staff_quality(weak)) * 0.008 + float(p.ambition) * 0.2, "treinador", {"r": weak}])
	var up := WeightPlan.neighbor(f, 1)
	if up != "" and f.division != "M93" and WeightPlan.cut_for(f, f.division) >= 0.1 and WeightPlan.block_reason(w, f) == "" and idle <= 20:
		var over := WeightPlan.cut_for(f, f.division)
		if not (Promotions.on_roster(w, f) and not Promotions.has_division(w, up)):
			out.append([0.6 + (over - 0.1) * 8.0, "categoria", {"to": up}])
	var busy := f.history.filter(func(h: Dictionary) -> bool: return int(h.get("week", -999)) >= w.week - 40).size()
	if f.bout_id < 0 and (busy >= 4 or (idle <= 3 and w.age_of(f) >= 34 and String(lost.get("res", "")) == "D") or phase == "cabeca"):
		out.append([0.8 if phase != "cabeca" else 1.0, "folga", {}])
	if Fortuna.broke(f) and t.balance > 40000.0 and not f.vida.has("deve"):
		out.append([0.8, "adiantamento", {"v": 10000}])
	var mate := _rough_mate(w, f)
	if mate != null:
		out.append([0.5 + (0.3 if not f.injury.is_empty() else 0.0) + float(Persona.profile(mate).boldness) * 0.2, "colega", {"o": mate.id}])
	var rk := w.rank_of(f)
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if rk >= 1 and rk <= 3 and f.streak >= 3 and champ != null and not w.is_user_fighter(champ) and f.bout_id < 0:
		out.append([0.85 + f.streak * 0.04, "disputa", {"o": champ.id}])
	if f.morale < 30.0 and f.bout_id < 0 and int(f.contract.get("fights", 0)) >= 1:
		out.append([1.1 + (30.0 - f.morale) * 0.02, "saida", {}])
	var sb := _split_loss(w, f)
	if sb != null:
		out.append([0.8, "juiz", {"b": sb.id, "o": sb.other(f.id)}])
	return out


static func president_cases(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var p := Persona.profile(f)
	var idle := _idle(w, f)
	var rk := w.rank_of(f)
	var champ_id := int(w.champions.get(f.division, -1))
	var k := float(f.promo.get("k", 1.0))
	if k < 1.9 and (f.streak >= 3 or f.popularity >= 55.0 or rk == 0) and f.bout_id < 0:
		out.append([0.45 + float(p.ambition) * 0.5 + f.popularity * 0.004 - (k - 1.0) * 0.5, "bolsa", {"k": k}])
	if rk >= 1 and rk <= 3 and f.streak >= 2 and champ_id >= 0 and champ_id != f.id and f.bout_id < 0:
		out.append([0.75 + f.streak * 0.05, "disputa", {"o": champ_id}])
	if _fit(w, f) and idle >= 24 and idle < 200:
		out.append([0.7 + (idle - 24) * 0.02, "luta", {"n": idle}])
	var h := _last(f)
	var lb := w.bout(int(h.get("bout", -1)))
	if lb != null and idle <= 5 and Card.slot_of(w, lb) == "prelim" and (f.popularity >= 42.0 or (rk >= 0 and rk <= 8)):
		out.append([0.75, "card", {}])
	if _fit(w, f) and String(h.get("res", "")) == "D" and idle <= 10:
		var o := w.fighter(int(h.get("opp", -1)))
		if o != null and not o.retired and Rivalry.last_was_close(f, o) and (bool(h.get("title", false)) or Rivalry.heat(w, f, o) >= 25.0):
			out.append([0.9, "revanche", {"o": o.id}])
	var sb := _split_loss(w, f)
	if sb != null:
		out.append([0.7, "juiz", {"b": sb.id, "o": sb.other(f.id)}])
	if f.bout_id < 0 and f.injury.is_empty():
		for ev: FightEvent in Org.upcoming_events(w):
			var left := ev.week - w.week
			if ev.nation == f.nation and f.nation != "USA" and left >= 5 and left <= 14 and Org.event_bouts(w, ev).size() < ev.slots:
				out.append([0.95, "casa", {"ev": ev.id}])
				break
	if f.morale < 32.0 and f.bout_id < 0 and rk != 0:
		out.append([0.9 + (32.0 - f.morale) * 0.02, "liberacao", {}])
	return out


const ROLE_NAMES := {"striking": "trocação", "wrestling": "wrestling", "jiujitsu": "jiu-jitsu", "fisico": "preparação física"}


## O setor mais fraco da comissão no que ele mais usa.
static func _weak_role(t: Team, f: Fighter) -> String:
	var best := ""
	var low := 42.0
	for role: String in ROLE_NAMES:
		var q := t.staff_quality(role)
		var uses := 1.0
		if role == "striking":
			uses = f.avg(["maos", "chutes"]) / 60.0
		elif role == "wrestling":
			uses = f.avg(["queda", "def_queda"]) / 60.0
		elif role == "jiujitsu":
			uses = f.avg(["finalizacao", "por_baixo"]) / 60.0
		if q / maxf(0.6, uses) < low:
			low = q / maxf(0.6, uses)
			best = role
	return best


static func _rough_mate(w: GameWorld, f: Fighter) -> Fighter:
	var best: Fighter = null
	var top := 0.62
	for o: Fighter in w.user_fighters():
		if o == f or o.is_female() != f.is_female() or absf(o.natural_kg - f.natural_kg) > 14.0:
			continue
		var s := float(Persona.profile(o).boldness) + (0.2 if Persona.has(o, "encrenqueiro") else 0.0)
		if s > top:
			top = s
			best = o
	return best


# --- Abrir ------------------------------------------------------------------------------------

static func open(w: GameWorld, f: Fighter, kind: String, data: Dictionary = {}) -> Dictionary:
	var c := _content(w, f, kind, data)
	if c.is_empty():
		return {}
	var d := _data(f)
	d["w"] = w.week
	w.site["ped_w"] = w.week
	var a := data.duplicate()
	a["t"] = kind
	a["q"] = c.q
	return Decisions.add(w, "pedido", f.id, gender(f, I18n.t(String(TITLES[kind]))) % f.short_name(), String(c.x), c.o, int(c.d), w.week + 2, a)


static func _money(v: float) -> String:
	return Fmt.money(v)


static func camp_cost(f: Fighter) -> float:
	return snappedf(4000.0 + maxf(0.0, f.level() - 50.0) * 500.0, 500.0)


static func _content(w: GameWorld, f: Fighter, kind: String, a: Dictionary) -> Dictionary:
	var nm := f.short_name()
	var o := w.fighter(int(a.get("o", -1)))
	var on := o.short_name() if o != null else ""
	var pres := w.is_president()
	var q := quote(f, kind, on)
	var x := ""
	var opts: Array = []
	var def := 1
	match kind:
		"luta":
			x = I18n.t("%s sem entrar no octógono, sem lesão e sem luta marcada.") % Fmt.plural(int(a.n), "semana", "semanas")
			opts = [["Prometer luta em %d semanas" % (10 if pres else 8), "O ânimo volta agora. Se a data não sair, a cobrança vem a público."],
				["Explicar a espera", "Cabeça fria entende. Cabeça quente, não."]]
			if pres:
				opts.append(["Pagar pela espera", "%s de compensação. Compra paciência por uns meses." % _money(_retainer(w, f))])
			else:
				opts.append(["Mandar para um camp fora", "%s do caixa. Ocupa a cabeça e pode abrir o jogo." % _money(camp_cost(f))])
		"comissao":
			var cut := int(round(float(a.cut) * 100.0))
			x = I18n.t("Vem de %s e a academia fica com %d%% de cada bolsa.") % [Fmt.plural(f.streak, "vitória seguida", "vitórias seguidas"), cut]
			opts = [["Baixar para %d%%" % maxi(5, cut - 5), "Menos dinheiro por luta e um atleta satisfeito."],
				["Oferecer %d%%" % maxi(5, cut - 2), "O meio-termo. Quem é ambicioso acha pouco."],
				["Manter os %d%%" % cut, "O contrato é esse. O humor cai e a renovação fica mais difícil."]]
		"adversario", "revanche":
			var rk := w.rank_of(o)
			var who := (I18n.t("campe{ão|ã} da categoria") if rk == 0 else (I18n.t("%d{º|ª} do ranking") % rk if rk > 0 else o.record_text()))
			if kind == "revanche":
				x = I18n.t("Perdeu para %s, em luta apertada, %s.") % [o.display_name(), w.weeks_from_now(f.last_fight_week)]
			else:
				x = I18n.t("O nome é %s, %s.") % [o.display_name(), gender(o, who)]
			if pres:
				opts = [["Prometer a revanche", "Os dois na mesma jaula em até seis meses."], ["Pedir uma vitória antes", "A porta fica aberta, sem data."],
					["Virar a página", "A categoria anda. A mágoa fica."]]
			else:
				opts = [["Pedir a luta agora", "A equipe de %s responde na hora." % on], ["Mais uma luta antes", "Adia sem dizer não."],
					["Tirar isso da cabeça", "Encerra o assunto. O humor paga."]]
		"camp":
			var cost := camp_cost(f)
			x = Fase.why(w, f) if Fase.tone(f) < 0 else I18n.t("São %s e o treino de sempre não está resolvendo.") % Fmt.plural(maxi(2, -f.streak), "derrota seguida", "derrotas seguidas")
			opts = [["Pagar o camp fora", "%s. É a melhor chance de destravar o jogo." % _money(cost)],
				["Trazer sparrings para cá", "%s. Ajuda, sem sair de casa." % _money(cost * 0.5)],
				["Resolver com quem está aqui", "Não custa nada e não agrada."]]
			def = 2
		"treinador":
			var role := String(ROLE_NAMES[a.r])
			q = quote(f, kind, role)
			x = I18n.t("Hoje a academia não tem ninguém forte em %s.") % role if w.user_team().staff_quality(String(a.r)) < 10.0 else I18n.t("O treinador de %s da academia não acompanha o nível de %s.") % [role, nm]
			opts = [["Prometer um treinador melhor", "Doze semanas para contratar. Sem isso, a cobrança volta pior."],
				["Pagar aulas particulares", "%s por um mês com alguém de fora." % _money(_lesson(f))],
				["Trabalhar com o que temos", "O humor cai."]]
			def = 2
		"categoria":
			var div := String(a.to)
			x = I18n.t("O corte para os %s já passa de %d%% do peso.") % [Matchmaker.division_name(f.division, true), int(WeightPlan.cut_for(f, f.division) * 100.0)]
			opts = [["Subir para os %s" % Matchmaker.division_name(div, true), "Entra pesando o que pesa. Os rivais são maiores e o ranking recomeça."],
				["Só mais uma luta neste peso", "Segura a posição e o corpo cobra."],
				["Negar", "Segue no corte, de cara fechada."]]
		"folga":
			x = Fase.why(w, f) if Fase.kind(f) == "cabeca" else I18n.t("O ano foi cheio e a última luta foi há %s.") % Fmt.plural(maxi(1, _idle(w, f)), "semana", "semanas")
			opts = [["Um mês em casa", "Volta inteir%s. Nada de proposta nesse tempo." % ("a" if f.is_female() else "o")],
				["Uma semana", "O corpo agradece, a cabeça quase."], ["Agora não", "Continua no treino e contrariad%s." % ("a" if f.is_female() else "o")]]
		"adiantamento":
			x = I18n.t("A conta de %s está no vermelho.") % nm
			opts = [["Adiantar %s" % _money(float(a.v)), "Volta para o caixa na próxima bolsa."], ["Adiantar a metade", "Resolve o mês. A dívida volta na próxima bolsa."],
				["Não misturar as coisas", "O caixa fica como está. A relação, não."]]
			def = 2
		"colega":
			x = I18n.t("Os sparrings com %s passaram do ponto mais de uma vez.") % on
			opts = [["Separar os dois", "Acaba o risco. Os dois perdem um bom parceiro de treino."],
				["Sentar os dois para conversar", "Pode resolver de vez ou piorar."],
				["Treino é treino", "%s entende o recado; %s também." % [on, nm]]]
		"disputa":
			var c := o.display_name()
			x = gender(f, I18n.t("%d{º|ª} do ranking, %s. O cinturão é de %s.")) % [w.rank_of(f), Fmt.plural(f.streak, "vitória seguida", "vitórias seguidas"), c]
			if pres:
				opts = [["Garantir a próxima disputa", "Promessa pública. Quebrar custa caro."], ["Pedir mais uma vitória", "Se vencer, a cobrança volta mais forte."],
					["A fila é outra", "%s ouve e não esquece." % nm]]
			else:
				opts = [["Cobrar em público", "Mais barulho, mais perto da luta. A liga não gosta de pressão."], ["Cobrar por telefone", "Sem alarde. Pode funcionar."],
					["Esperar a vez", "Mantém a paz com a liga e deixa %s inquiet%s." % [nm, "a" if f.is_female() else "o"]]]
		"saida":
			x = I18n.t("Ainda há %s no contrato. A relação chegou no fundo.") % Fmt.plural(int(f.contract.get("fights", 1)), "luta", "lutas")
			opts = [["Liberar", "Sai agora, sem briga e sem dinheiro."],
				["Refazer o acordo", "Comissão 5 pontos menor e luta em oito semanas. Recomeça do zero."],
				["Contrato é contrato", "Fica, sem vontade de treinar."]]
			def = 2
		"juiz":
			x = I18n.t("Derrota por decisão dividida contra %s%s.") % [o.display_name(), _cards_text(w, int(a.b))]
			if pres:
				opts = [["Pedir revisão à comissão", "O resultado quase nunca muda. O gesto fica."], ["Defender os juízes", "A liga fica com a comissão. O atleta, sozinh%s." % ("a" if f.is_female() else "o")],
					["Prometer a revanche", "Os dois na mesma jaula em até seis meses."]]
			else:
				opts = [["Recorrer à comissão", "%s de advogado. Quase nunca muda, mas mostra de que lado você está." % _money(2500.0)],
					["Reclamar na imprensa", "Barulho e simpatia da torcida. Os juízes leem jornal."], ["Virar a página", "Doeu, acabou. Bola para a frente."]]
				def = 2
		"bolsa":
			x = I18n.t("%s, %s. A bolsa atual é de %s mais %s por vitória.") % [_status(w, f), f.record_text(), _money(float(Org.table_purse(w, f, false).show)), _money(float(Org.table_purse(w, f, false).win))]
			opts = [["Contrato novo com 30% a mais", "Todas as próximas bolsas sobem."],
				["Bônus único de %s" % _money(_retainer(w, f) * 1.5), "Resolve agora. O assunto volta."],
				["Recusar", "Pode aceitar calad%s ou cruzar os braços." % ("a" if f.is_female() else "o")]]
			def = 2
		"card":
			x = I18n.t("%s abriu a noite nas preliminares na última luta.") % _status(w, f)
			opts = [["Prometer o card principal", "A próxima luta é em horário nobre."], ["Vitória bonita resolve isso", "Joga a conversa para o octógono."]]
		"casa":
			var ev := w.event(int(a.ev))
			x = I18n.t("%s passa por %s em %s e ainda há vaga no card.") % [ev.name, ev.city, GameWorld.week_short(ev.week)]
			opts = [["Prometer a vaga", "Falta casar a luta. A torcida local compra ingresso."], ["O card já está desenhado", "Fica para a próxima visita."]]
		"liberacao":
			x = I18n.t("%s, %s. O contrato ainda tem %s.") % [_status(w, f), f.record_text(), Fmt.plural(maxi(1, int(f.promo.get("n", 1))), "luta", "lutas")]
			opts = [["Rescindir", "Sai livre para assinar com outra liga."],
				["Pagar para ficar", "%s na conta e um recomeço." % _money(_retainer(w, f) * 1.5)],
				["Cumprir o contrato", "Fica, contrariad%s, e a imprensa vai saber." % ("a" if f.is_female() else "o")]]
			def = 2
	if opts.is_empty():
		return {}
	return {"q": q, "x": x, "o": opts, "d": def}


static func _status(w: GameWorld, f: Fighter) -> String:
	var rk := w.rank_of(f)
	if rk == 0:
		return I18n.t("Campeã") if f.is_female() else I18n.t("Campeão")
	return gender(f, I18n.t("%d{º|ª} do ranking")) % rk if rk > 0 else I18n.t("Fora do ranking")


static func _retainer(w: GameWorld, f: Fighter) -> float:
	return snappedf(maxf(10000.0, float(Org.table_purse(w, f, false).show) * 0.5), 5000.0)


static func _lesson(f: Fighter) -> float:
	return snappedf(2000.0 + maxf(0.0, f.level() - 50.0) * 200.0, 500.0)


static func _cards_text(w: GameWorld, bid: int) -> String:
	var b := w.bout(bid)
	var cards := Combate._cards(b) if b != null else ""
	return " (%s)" % cards if cards != "" else ""


# --- A resposta -------------------------------------------------------------------------------

static func _note(w: GameWorld, f: Fighter, kind: String, out: String) -> void:
	var d := _data(f)
	var lg: Array = d.get("log", [])
	lg.append([w.week, kind, out])
	d["log"] = lg.slice(maxi(0, lg.size() - 6))
	d["no"] = 0 if out != "nao" else int(d.get("no", 0)) + 1


static func _promise(w: GameWorld, f: Fighter, kind: String, weeks: int, extra: Dictionary = {}) -> void:
	var p := {"k": kind, "until": w.week + weeks, "s": w.week}
	p.merge(extra)
	_data(f)["p"] = p


static func _public(w: GameWorld, f: Fighter, text: String, image: float = -1.0) -> void:
	Social.post(w, f, "queixa", text, null, 1.8)
	Repute.add(w, f, image, 0.0, "queixa")
	Fame.add(w, f, 1.0)


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	var a: Dictionary = d.get("a", {})
	var kind := String(a.get("t", ""))
	var nm := f.short_name()
	var p := Persona.profile(f)
	var r := _rng(w, [f.id, kind, i])
	var o := w.fighter(int(a.get("o", -1)))
	var t := w.user_team()
	var pres := w.is_president()
	# Silêncio pesa a metade de um não: quem não passou na caixa não ofendeu ninguém.
	var mute := bool(d.get("auto", false))
	var bump := func(v: float, why: String) -> void: Morale.bump(w, f, v * (0.5 if mute and v < 0.0 else 1.0), why)
	var pay := func(v: float, what: String) -> bool:
		if t.balance < v:
			return false
		t.add_money(w.week, I18n.t(what) % nm, -v)
		return true
	const BROKE := "O caixa não cobre. %s ouviu a promessa e viu o extrato."
	match kind:
		"luta":
			if i == 0:
				_note(w, f, kind, "sim")
				bump.call(6.0, "Pediu luta e ganhou uma data")
				_promise(w, f, "luta", 10 if pres else 8)
				return I18n.t("%s saiu da sala fazendo sombra. Agora é marcar.") % nm
			if i == 1:
				var v := lerpf(-8.0, 1.5, float(p.composure))
				_note(w, f, kind, "talvez" if v > -3.0 else "nao")
				bump.call(v, "Pediu luta e ficou na espera")
				return I18n.t("%s ouviu, assentiu e voltou ao treino.") % nm if v > -3.0 else I18n.t("%s saiu sem se despedir.") % nm
			if pres:
				var ret := _retainer(w, f)
				if not pay.call(ret, "Compensação de %s"):
					bump.call(-5.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				Fortuna.earn(w, f, ret)
				bump.call(4.0, "Compensação pela espera")
				_note(w, f, kind, "sim")
				return I18n.t("%s aceitou. A paciência tem prazo.") % nm
			return _camp_away(w, f, r, camp_cost(f), 0.16, kind)
		"comissao":
			var cut := float(f.contract.get("cut", 0.2))
			if i == 0:
				f.contract["cut"] = maxf(0.05, cut - 0.05)
				bump.call(9.0, "Comissão menor")
				_note(w, f, kind, "sim")
				return I18n.t("%s apertou a sua mão duas vezes.") % nm
			if i == 1:
				f.contract["cut"] = maxf(0.05, cut - 0.02)
				var v := lerpf(4.0, -4.0, float(p.ambition))
				bump.call(v, "Comissão um pouco menor")
				_note(w, f, kind, "sim" if v >= 0.0 else "talvez")
				return (I18n.t("%s topou.") if v >= 0.0 else I18n.t("%s aceitou, mas achou pouco.")) % nm
			f.contract["unhappy"] = w.week
			bump.call(-9.0, "Comissão mantida")
			_note(w, f, kind, "nao")
			return I18n.t("%s não discutiu. A renovação vai ser outra conversa.") % nm
		"adversario", "revanche":
			if o == null or o.retired:
				return I18n.t("O assunto morreu: o rival não está mais na categoria.")
			if pres:
				if i == 0:
					_promise(w, f, "revanche", 26, {"o": o.id})
					bump.call(7.0, "Revanche prometida")
					_note(w, f, kind, "sim")
					w.add_news("organizacao", I18n.t("A liga confirma: %s e %s vão se enfrentar de novo.") % [f.display_name(), o.display_name()], [f.id, o.id], true)
					return I18n.t("%s já pediu os vídeos da primeira luta.") % nm
				bump.call(-2.0 if i == 1 else -7.0, "Revanche adiada" if i == 1 else "Revanche negada")
				_note(w, f, kind, "talvez" if i == 1 else "nao")
				return (I18n.t("%s vai atrás da vitória que falta.") if i == 1 else I18n.t("%s desligou antes de você terminar.")) % nm
			if i == 0:
				var res := Matchmaker.challenge(w, f, o)
				if bool(res.get("ok", false)):
					bump.call(8.0, "Ganhou a luta que pediu")
					_note(w, f, kind, "sim")
				else:
					bump.call(2.0, "Você tentou a luta que ele pediu" if not f.is_female() else "Você tentou a luta que ela pediu")
					_note(w, f, kind, "talvez")
				return String(res.get("text", ""))
			if i == 1:
				bump.call(-2.0, "Luta pedida ficou para depois")
				_note(w, f, kind, "talvez")
				return I18n.t("%s aceitou esperar. O nome de %s continua na parede da academia.") % [nm, o.short_name()]
			bump.call(lerpf(-8.0, -3.0, float(p.composure)), "Luta pedida foi negada")
			_note(w, f, kind, "nao")
			return I18n.t("%s guardou o nome de %s para outra hora.") % [nm, o.short_name()]
		"camp":
			if i == 0:
				return _camp_away(w, f, r, camp_cost(f), 0.5, kind)
			if i == 1:
				return _camp_away(w, f, r, camp_cost(f) * 0.5, 0.26, kind)
			bump.call(-5.0, "Camp fora negado")
			_note(w, f, kind, "nao")
			if r.randf() < 0.12:
				Fase.finish(w, f)
			return I18n.t("%s voltou para o mesmo tatame de sempre.") % nm
		"treinador":
			var role := String(a.r)
			if i == 0:
				_promise(w, f, "treinador", 12, {"r": role, "q": t.staff_quality(role)})
				bump.call(5.0, "Treinador prometido")
				_note(w, f, kind, "sim")
				return I18n.t("%s vai cobrar. Procure no mercado da comissão técnica.") % nm
			if i == 1:
				if not pay.call(_lesson(f), "Aulas particulares de %s"):
					bump.call(-5.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				_lesson_gain(w, f, role, r)
				bump.call(4.0, "Aulas particulares")
				_note(w, f, kind, "sim")
				return I18n.t("%s voltou da primeira aula com um caderno cheio.") % nm
			bump.call(-6.0, "Reclamou da comissão técnica e ouviu não")
			_note(w, f, kind, "nao")
			return I18n.t("%s vai treinar com vídeo na internet.") % nm
		"categoria":
			if i == 0:
				if String(a.to) == f.division:
					return I18n.t("%s já luta na categoria que queria.") % nm
				if WeightPlan.block_reason(w, f) != "":
					return WeightPlan.block_reason(w, f)
				bump.call(7.0, "Subiu de categoria, como queria")
				_note(w, f, kind, "sim")
				return WeightPlan.change(w, f, String(a.to), "cansou do corte de peso")
			bump.call(-2.0 if i == 1 else -7.0, "Mais uma luta no corte pesado" if i == 1 else "Troca de categoria negada")
			_note(w, f, kind, "talvez" if i == 1 else "nao")
			return (I18n.t("%s topou a última balança.") if i == 1 else I18n.t("%s já está contando os quilos que vai perder.")) % nm
		"folga":
			if i == 0:
				f.rest_until = maxi(f.rest_until, w.week + 4)
				f.training["off"] = w.week
				f.condition = minf(100.0, f.condition + 25.0)
				bump.call(9.0, "Um mês em casa")
				if Fase.kind(f) in ["cabeca", "ma_fase"] and r.randf() < 0.65:
					Fase.finish(w, f)
				_note(w, f, kind, "sim")
				return I18n.t("%s já estava com a mala no carro.") % nm
			if i == 1:
				f.training["off"] = w.week
				f.condition = minf(100.0, f.condition + 12.0)
				bump.call(3.0, "Semana de folga")
				_note(w, f, kind, "sim")
				return I18n.t("%s volta na segunda-feira.") % nm
			bump.call(-7.0, "Folga negada")
			_note(w, f, kind, "nao")
			return I18n.t("%s apareceu no treino. Só o corpo.") % nm
		"adiantamento":
			if i <= 1:
				var v := float(a.v) * (1.0 if i == 0 else 0.5)
				if not pay.call(v, "Adiantamento de %s"):
					bump.call(-5.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				f.vida["deve"] = v
				# O dinheiro cobre a conta e não conta como ganho de carreira.
				Fortuna.spend(f, -v)
				bump.call(8.0 if i == 0 else 4.0, "Dinheiro adiantado")
				_note(w, f, kind, "sim")
				return I18n.t("%s respirou. O valor volta na próxima bolsa.") % nm
			bump.call(-6.0, "Adiantamento negado")
			_note(w, f, kind, "nao")
			return I18n.t("%s disse que entende. Não entende.") % nm
		"colega":
			if o == null:
				return ""
			if i == 0:
				bump.call(3.0, "Fim dos sparrings com %s" % o.short_name())
				Morale.bump(w, o, -2.0, "Perdeu um parceiro de treino")
				_note(w, f, kind, "sim")
				return I18n.t("%s e %s agora treinam em horários diferentes.") % [nm, o.short_name()]
			if i == 1:
				var good := 0.35 + float(p.coachability) * 0.25 + float(Persona.profile(o).coachability) * 0.25
				_note(w, f, kind, "sim")
				if r.randf() < good:
					bump.call(5.0, "Conversa com %s" % o.short_name())
					Morale.bump(w, o, 4.0, "Conversa com %s" % nm)
					return I18n.t("Os dois saíram da sala rindo. O próximo sparring foi o melhor do mês.")
				bump.call(-4.0, "Discussão com %s" % o.short_name())
				Morale.bump(w, o, -4.0, "Discussão com %s" % nm)
				return I18n.t("A conversa virou bate-boca. O resto da academia ouviu tudo.")
			bump.call(-6.0, "Queixa ignorada")
			Morale.bump(w, o, 1.0, "Seguiu treinando do jeito dele")
			_note(w, f, kind, "nao")
			return I18n.t("%s vai se defender do próprio jeito.") % nm
		"disputa":
			if pres:
				if i == 0:
					_promise(w, f, "disputa", 30)
					bump.call(9.0, "Disputa de cinturão prometida")
					_note(w, f, kind, "sim")
					w.add_news("organizacao", I18n.t("A liga avisa: a próxima chance pelo cinturão dos %s é de %s.") % [Matchmaker.division_name(f.division, true), f.display_name()], [f.id], true)
					return I18n.t("%s mandou fazer uma camisa com a data em branco.") % nm
				bump.call(-3.0 if i == 1 else -9.0, "Mais uma vitória para disputar" if i == 1 else "Disputa de cinturão negada")
				_note(w, f, kind, "talvez" if i == 1 else "nao")
				if i == 2 and Persona.voice(f) in ["provoca", "bolsa", "torcida"]:
					_public(w, f, I18n.t("Me disseram que a fila é outra. Que fila? Eu bati a fila inteira."))
				return (I18n.t("%s aceitou o desafio.") if i == 1 else I18n.t("%s agradeceu com um 'tá bom' que não era.")) % nm
			if o == null:
				return ""
			if i == 0:
				Fame.add(w, f, 3.0)
				Repute.add(w, f, 0.0, -2.0, "cobrança")
				Rivalry.add(w, f, o, 16.0, I18n.t("cobrou a disputa em público"))
				bump.call(6.0, "Você cobrou o cinturão em público")
				_public(w, f, quote(f, "disputa"), 0.0)
				w.add_news("cinturao", I18n.t("%s cobra em público a disputa contra %s.") % [f.display_name(), o.display_name()], [f.id, o.id])
				_note(w, f, kind, "sim")
				return I18n.t("O vídeo correu o mundo. %s já respondeu.") % o.short_name()
			if i == 1:
				_note(w, f, kind, "talvez")
				if r.randf() < 0.45:
					Rivalry.add(w, f, o, 9.0, I18n.t("negociação pela disputa"))
					bump.call(4.0, "A liga ouviu o pedido pelo cinturão")
					return I18n.t("A liga anotou. %s está na conversa.") % nm
				bump.call(-1.0, "A liga desconversou sobre o cinturão")
				return I18n.t("A liga prometeu retornar. Ainda não retornou.")
			bump.call(lerpf(-7.0, -2.0, float(p.composure)), "Esperando a vez pelo cinturão")
			_note(w, f, kind, "nao")
			return I18n.t("%s vai esperar olhando para o telefone.") % nm
		"saida":
			if i == 0:
				var name := f.display_name()
				Signing.release(w, f, false, "infeliz")
				f.morale = 50.0
				w.add_news("equipe", I18n.t("%s deixa a equipe em acordo com a academia.") % name, [f.id], true)
				return I18n.t("%s agradeceu e levou as luvas. A porta ficou aberta.") % nm
			if i == 1:
				f.contract["cut"] = maxf(0.05, float(f.contract.get("cut", 0.2)) - 0.05)
				bump.call(22.0, "Acordo refeito")
				_promise(w, f, "luta", 8)
				_note(w, f, kind, "sim")
				return I18n.t("%s ficou. Agora é cumprir.") % nm
			bump.call(-6.0, "Pediu para sair e não saiu")
			if Fase.kind(f) == "":
				Fase.start(w, f, "cabeca", "contrato", -1, r)
			_note(w, f, kind, "nao")
			return I18n.t("%s vai cumprir o contrato olhando para o relógio.") % nm
		"juiz":
			if pres and i == 2:
				if o == null or o.retired:
					return ""
				_promise(w, f, "revanche", 26, {"o": o.id})
				bump.call(8.0, "Revanche prometida")
				_note(w, f, kind, "sim")
				return I18n.t("%s esqueceu os juízes na mesma hora.") % nm
			if i == 0:
				if not pres and not pay.call(2500.0, "Recurso de %s"):
					bump.call(-3.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				bump.call(5.0, "Você contestou os cartões")
				_note(w, f, kind, "sim")
				w.add_news("cinturao" if bool(_last(f).get("title", false)) else "resultado", I18n.t("A comissão recebeu o pedido de revisão da luta entre %s e %s e manteve a decisão dividida.") % [f.display_name(), o.display_name() if o != null else ""], [f.id])
				return I18n.t("A comissão manteve o resultado. %s viu quem brigou por ele.") % nm if not f.is_female() else I18n.t("A comissão manteve o resultado. %s viu quem brigou por ela.") % nm
			if i == 1 and not pres:
				bump.call(4.0, "Você defendeu na imprensa")
				_public(w, f, quote(f, "juiz"), 1.0)
				Repute.add(w, f, 0.0, -1.5, "juízes")
				_note(w, f, kind, "sim")
				return I18n.t("A torcida comprou a briga. A comissão, não.")
			bump.call(lerpf(-6.0, 0.0, float(p.coachability)), "Derrota nos cartões sem recurso")
			_note(w, f, kind, "nao")
			return I18n.t("%s apagou o vídeo da luta do celular.") % nm
		"bolsa":
			if i == 0:
				f.promo["k"] = snappedf(float(f.promo.get("k", 1.0)) * 1.3, 0.01)
				bump.call(11.0, "Contrato melhor")
				_note(w, f, kind, "sim")
				w.add_news("contrato", I18n.t("%s renegocia o contrato e passa a ganhar 30%% a mais por luta.") % f.display_name(), [f.id])
				return I18n.t("%s assinou sem ler a última página.") % nm
			if i == 1:
				var v := _retainer(w, f) * 1.5
				if not pay.call(v, "Bônus de %s"):
					bump.call(-5.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				Fortuna.earn(w, f, v)
				bump.call(5.0, "Bônus fora do contrato")
				_note(w, f, kind, "sim")
				return I18n.t("%s aceitou. O contrato continua na gaveta.") % nm
			bump.call(-9.0, "Pedido de bolsa recusado")
			_note(w, f, kind, "nao")
			if r.randf() < 0.12 + float(p.ambition) * 0.4 + (0.15 if Persona.has(f, "mercenario") else 0.0):
				f.rest_until = maxi(f.rest_until, w.week + r.randi_range(8, 16))
				Vida.record(w, f, "greve", "Greve por bolsa", I18n.t("Recusou lutar pelo valor atual e parou de atender a liga: \"%s\"") % quote(f, "bolsa"), "bad", true)
				return I18n.t("%s cruzou os braços. Só volta a lutar com outra conversa.") % nm
			return I18n.t("%s segue no contrato. Os empresários das outras ligas têm o telefone.") % nm
		"card":
			if i == 0:
				_promise(w, f, "principal", 30)
				bump.call(6.0, "Card principal prometido")
				_note(w, f, kind, "sim")
				return I18n.t("%s já avisou a família do novo horário.") % nm
			bump.call(-5.0, "Continua nas preliminares")
			_note(w, f, kind, "nao")
			return I18n.t("%s vai responder no octógono.") % nm
		"casa":
			if i == 0:
				_promise(w, f, "evento", maxi(1, w.event(int(a.ev)).week - w.week), {"ev": int(a.ev)})
				bump.call(8.0, "Vaga em casa prometida")
				_note(w, f, kind, "sim")
				return I18n.t("%s já pediu quarenta ingressos. Falta casar a luta.") % nm
			bump.call(-4.0, "Ficou fora do card de casa")
			_note(w, f, kind, "nao")
			return I18n.t("%s vai assistir da arquibancada.") % nm
		"liberacao":
			if i == 0:
				var name2 := f.display_name()
				Promotions.release(w, f, I18n.t("pediu para sair"))
				f.morale = 52.0
				return I18n.t("%s está livre no mercado.") % name2
			if i == 1:
				var v2 := _retainer(w, f) * 1.5
				if not pay.call(v2, "Acordo com %s"):
					bump.call(-5.0, "Promessa sem dinheiro")
					return I18n.t(BROKE) % nm
				Fortuna.earn(w, f, v2)
				bump.call(18.0, "Acordo para ficar")
				_note(w, f, kind, "sim")
				return I18n.t("%s guardou a carta de rescisão na mala.") % nm
			bump.call(-7.0, "Pediu para sair e não saiu")
			_public(w, f, quote(f, "liberacao"))
			_note(w, f, kind, "nao")
			return I18n.t("%s levou o assunto para as redes.") % nm
	return ""


static func _camp_away(w: GameWorld, f: Fighter, r: RandomNumberGenerator, cost: float, odds: float, kind: String) -> String:
	var t := w.user_team()
	var nm := f.short_name()
	if t.balance < cost:
		Morale.bump(w, f, -5.0, "Promessa sem dinheiro")
		return I18n.t("O caixa não cobre. %s ouviu a promessa e viu o extrato.") % nm
	t.add_money(w.week, I18n.t("Camp fora de %s") % nm, -cost)
	Morale.bump(w, f, 6.0, "Camp fora")
	_note(w, f, kind, "sim")
	var open_mind := float(Persona.profile(f).coachability) - 0.5
	if r.randf() < odds + open_mind * 0.25:
		if Fase.tone(f) < 0 and Fase.kind(f) != "desgaste":
			Fase.finish(w, f)
		if Fase.kind(f) == "" and w.age_of(f) <= 33:
			Fase.start(w, f, "salto", "camp", -1, r)
		return I18n.t("%s ligou no terceiro dia: aprendeu mais do que no último ano.") % nm
	return I18n.t("%s treinou com gente boa e volta com histórias. O jogo ainda é o mesmo.") % nm


static func _lesson_gain(w: GameWorld, f: Fighter, role: String, r: RandomNumberGenerator) -> void:
	var group := {"striking": ["maos", "chutes", "defesa"], "wrestling": ["queda", "def_queda", "por_cima"], "jiujitsu": ["finalizacao", "por_baixo", "def_finalizacao"],
		"fisico": ["cardio", "forca"]}
	var keys: Array = group.get(role, ["maos"])
	var k := String(keys[r.randi_range(0, keys.size() - 1)])
	var before := f.a(k)
	f.attrs[k] = minf(maxf(before, Development.skill_ceiling(f, k)), before + 1.0)
	Evolution.note(w, f, k, f.a(k) - before, "camp")


# --- Promessas --------------------------------------------------------------------------------

## A promessa que está de pé com este atleta, ou {}.
static func promise_of(f: Fighter) -> Dictionary:
	return (f.vida.get("ped", {}) as Dictionary).get("p", {})


static func promise_text(w: GameWorld, f: Fighter) -> String:
	var p := promise_of(f)
	if p.is_empty():
		return ""
	var left := Fmt.plural(maxi(0, int(p.until) - w.week), "semana", "semanas")
	match String(p.k):
		"luta":
			return I18n.t("Você prometeu uma luta. Restam %s.") % left
		"disputa":
			return I18n.t("Você prometeu a disputa do cinturão. Restam %s.") % left
		"revanche":
			var o := w.fighter(int(p.get("o", -1)))
			return I18n.t("Você prometeu a revanche contra %s. Restam %s.") % [o.short_name() if o != null else "", left]
		"principal":
			return I18n.t("Você prometeu o card principal. Restam %s.") % left
		"evento":
			var ev := w.event(int(p.get("ev", -1)))
			return I18n.t("Você prometeu uma vaga no %s. Restam %s.") % [ev.name if ev != null else "card", left]
		"treinador":
			return I18n.t("Você prometeu um treinador de %s. Restam %s.") % [String(ROLE_NAMES.get(p.get("r", ""), "")), left]
	return ""


## 1 cumprida, 0 em aberto, -1 perdeu o sentido (o rival parou, o evento caiu).
static func _kept(w: GameWorld, f: Fighter, p: Dictionary) -> int:
	var b := w.bout(f.bout_id)
	var on := b != null and b.status == "marcada"
	match String(p.k):
		"luta":
			return int(on)
		"disputa":
			if int(w.champions.get(f.division, -1)) == f.id:
				return 1
			if f.streak < 0:
				return -1
			return int(on and (b.title or b.interim))
		"revanche":
			var o := w.fighter(int(p.get("o", -1)))
			if o == null or o.retired or o.division != f.division:
				return -1
			return int(on and b.has(o.id))
		"principal":
			return int(on and b.week <= w.week + 1 and Card.slot_of(w, b) != "prelim")
		"evento":
			var ev := w.event(int(p.get("ev", -1)))
			if ev == null:
				return -1
			return int(on and b.event_id == ev.id)
		"treinador":
			return int(w.user_team().staff_quality(String(p.get("r", ""))) >= minf(80.0, float(p.get("q", 0.0)) + 12.0))
	return -1


static func _promises(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if not f.vida.has("ped") or not (f.vida["ped"] as Dictionary).has("p"):
			continue
		var d: Dictionary = f.vida["ped"]
		var p: Dictionary = d["p"]
		var mine := Org.eligible(w, f) if w.is_president() else w.is_user_fighter(f)
		if f.retired or not mine:
			d.erase("p")
			continue
		var st := _kept(w, f, p)
		if st == 0 and w.week <= int(p.until):
			continue
		d.erase("p")
		if st == 1:
			Morale.bump(w, f, 5.0, "Promessa cumprida")
			d["kept"] = int(d.get("kept", 0)) + 1
		elif st == 0:
			_broken(w, f, String(p.k))


static func _broken(w: GameWorld, f: Fighter, kind: String) -> void:
	var d := _data(f)
	d["no"] = int(d.get("no", 0)) + 1
	Morale.bump(w, f, -14.0, "Promessa não cumprida")
	var line: String = {"luta": "Me prometeram uma luta. Estou esperando até agora.", "disputa": "O cinturão era a próxima. Palavra deles, não minha.",
		"revanche": "Prometeram a revanche. Eu continuo aqui.", "principal": "Horário nobre, disseram. Lutei para as cadeiras de novo.",
		"evento": "Lutaram na minha cidade sem mim. Eu tinha a palavra deles.", "treinador": "Disseram que vinha treinador novo. Veio desculpa."}[kind]
	_public(w, f, I18n.t(line), 1.0)
	w.add_news("queixa", I18n.t("%s cobra em público o que foi prometido: “%s”") % [f.display_name(), I18n.t(line)], [f.id], true)
	if w.is_president():
		w.user_team().reputation = maxf(1.0, w.user_team().reputation - 0.6)
	else:
		w.user_team().reputation = maxf(1.0, w.user_team().reputation - 0.4)


## Depois da luta: a dívida do adiantamento volta para o caixa.
static func after_fight(w: GameWorld, f: Fighter, gross: float) -> void:
	if not f.vida.has("deve"):
		return
	var v := float(f.vida["deve"])
	f.vida.erase("deve")
	if not w.is_user_fighter(f):
		return
	var back := minf(v, gross * 0.6)
	Fortuna.spend(f, back)
	w.user_team().add_money(w.week, I18n.t("Acerto do adiantamento de %s") % f.short_name(), back)


# --- O resto do mundo --------------------------------------------------------------------------

## Uma queixa pública de vez em quando entre os nomes do UFC, com desfecho semanas depois. Os dois
## capítulos viram matéria (`Combate._complaint`).
static func _world(w: GameWorld) -> void:
	var lst: Array = w.site.get("queixas", [])
	for q: Dictionary in lst:
		if String(q.st) == "aberta" and w.week >= int(q.due):
			_settle(w, q)
	lst = lst.filter(func(q: Dictionary) -> bool: return w.week - int(q.wk) <= 40)
	w.site["queixas"] = lst
	var r := _rng(w, "mundo")
	var open_n := lst.filter(func(q: Dictionary) -> bool: return String(q.st) == "aberta").size()
	if open_n >= 3 or r.randf() > 0.30:
		return
	var best: Array = []
	var top := 0.75
	for f: Fighter in _names(w):
		if w.week - int((f.vida.get("ped", {}) as Dictionary).get("w", -999)) < 40:
			continue
		for c: Array in _world_cases(w, f):
			var s := float(c[0]) * r.randf_range(0.6, 1.4) * lerpf(0.75, 1.25, float(Persona.profile(f).boldness)) * (0.8 + f.popularity / 200.0)
			if s > top:
				top = s
				best = [f, c]
	if best.is_empty():
		return
	var f: Fighter = best[0]
	var kind := String(best[1][1])
	var data: Dictionary = best[1][2]
	_data(f)["w"] = w.week
	var o := w.fighter(int(data.get("o", -1)))
	var said := quote(f, kind, o.short_name() if o != null else "")
	var q := {"wk": w.week, "f": f.id, "k": kind, "o": int(data.get("o", -1)), "q": said, "due": w.week + r.randi_range(3, 8), "st": "aberta"}
	lst.append(q)
	w.site["queixas"] = lst
	_public(w, f, said, -0.5)
	Morale.bump(w, f, -3.0, "Reclamou em público")


static func _world_cases(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var p := Persona.profile(f)
	var rk := w.rank_of(f)
	var idle := _idle(w, f)
	var champ := int(w.champions.get(f.division, -1))
	if f.bout_id < 0 and (f.streak >= 3 or rk == 0 or f.popularity >= 60.0) and float(f.promo.get("k", 1.0)) < 1.8:
		out.append([0.35 + float(p.ambition) * 0.6 + (0.25 if Persona.has(f, "mercenario") else 0.0), "bolsa", {}])
	if f.bout_id < 0 and rk >= 1 and rk <= 3 and f.streak >= 3 and champ >= 0 and champ != f.id:
		out.append([0.8 + f.streak * 0.04, "disputa", {"o": champ}])
	if _fit(w, f) and idle >= 28 and idle < 120:
		out.append([0.6 + (idle - 28) * 0.015, "luta", {}])
	var sb := _split_loss(w, f)
	if sb != null:
		out.append([0.95, "juiz", {"o": sb.other(f.id)}])
	var h := _last(f)
	if _fit(w, f) and String(h.get("res", "")) == "D" and idle <= 6 and bool(h.get("title", false)):
		var o := w.fighter(int(h.get("opp", -1)))
		if o != null and Rivalry.last_was_close(f, o):
			out.append([0.95, "revanche", {"o": o.id}])
	var lb := w.bout(int(h.get("bout", -1)))
	if lb != null and idle <= 4 and (f.popularity >= 45.0 or (rk >= 0 and rk <= 8)) and Card.slot_of(w, lb) == "prelim":
		out.append([0.7, "card", {}])
	if f.morale < 28.0 and f.bout_id < 0 and rk != 0:
		out.append([0.9, "liberacao", {}])
	return out


static func _settle(w: GameWorld, q: Dictionary) -> void:
	var f := w.fighter(int(q.f))
	q["end"] = w.week
	if f == null or f.retired or not FormHome.home(w, f):
		q["st"] = "morreu"
		return
	var r := _rng(w, ["desfecho", f.id])
	var good := 0.35 + f.popularity / 220.0 + (0.15 if w.rank_of(f) >= 0 and w.rank_of(f) <= 5 else 0.0)
	var ok := r.randf() < good
	var on := f.bout_id >= 0
	match String(q.k):
		"bolsa":
			if ok:
				f.promo["k"] = snappedf(float(f.promo.get("k", 1.0)) * 1.2, 0.01)
				Morale.bump(w, f, 9.0, "Contrato melhor")
			elif r.randf() < 0.25 and not on:
				f.rest_until = maxi(f.rest_until, w.week + r.randi_range(6, 14))
				q["x"] = "greve"
		"disputa", "revanche":
			var o := w.fighter(int(q.o))
			ok = on or ok
			if o != null and not o.retired and ok:
				Rivalry.add(w, f, o, 10.0, I18n.t("cobrou a luta em público"))
			Morale.bump(w, f, 5.0 if ok else -4.0, "Resposta da liga")
		"luta":
			ok = on
			Morale.bump(w, f, 4.0 if ok else -5.0, "Resposta da liga")
		"liberacao":
			ok = ok and w.rank_of(f) > 8 and not on
			Morale.bump(w, f, 14.0, "Conversa com a liga")
			if ok:
				Promotions.release(w, f, I18n.t("pediu para sair"))
		_:
			ok = false if String(q.k) == "juiz" else ok
			Morale.bump(w, f, 3.0, "O assunto esfriou")
	q["st"] = "sim" if ok else "nao"
