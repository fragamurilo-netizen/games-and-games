extends RefCounted
## O empresário do atleta. Ninguém começa com um: quem luta sozinho negocia sozinho. Cada tipo abre portas de um jeito,
## cobra uma parte e some (ou não) quando a fase é ruim. Ele melhora a bolsa das propostas, procura luta no rumo pedido,
## traz marcas e, se for torto, um dia a conta não fecha.
##
## A linha dele em People ("empresario") guarda: tipo, cut (comissão), rede (contatos), mesa (negociação), marcas, leal.
## `w.athlete.rumo` = o que foi pedido a ele: "" | "subir" | "grana" | "ritmo" | "calma".
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const KINDS := {
	"amigo": {"role": "Amigo que virou empresário", "cut": 0.05, "rede": 18.0, "mesa": 20.0, "marcas": 16.0, "leal": 96.0,
		"bom": ["Quase não cobra", "Nunca vai te deixar na mão"], "ruim": ["Ainda não conhece ninguém"],
		"fala": "Não sei negociar contrato. Mas sei quando estão te enrolando, e eu grito alto."},
	"veterano": {"role": "Ex-lutador", "cut": 0.10, "rede": 48.0, "mesa": 44.0, "marcas": 30.0, "leal": 84.0,
		"bom": ["Já esteve do seu lado da grade", "Diz não para luta ruim"], "ruim": ["Marca nenhuma atende"],
		"fala": "Assinei três contratos sem ler. Você não vai assinar nenhum."},
	"advogado": {"role": "Advogado do esporte", "role_f": "Advogada do esporte", "cut": 0.14, "rede": 46.0, "mesa": 84.0, "marcas": 44.0, "leal": 74.0,
		"bom": ["Arranca bolsa maior", "Conta certa, sempre"], "ruim": ["Demora para trazer luta"],
		"fala": "Eu cobro por linha de contrato que eu riscar. Costumo riscar muitas."},
	"tubarao": {"role": "Empresário da moda", "role_f": "Empresária da moda", "cut": 0.20, "rede": 80.0, "mesa": 86.0, "marcas": 62.0, "leal": 34.0,
		"bom": ["Telefone que toca o dia inteiro", "Bolsa no teto"], "ruim": ["Cobra caro", "Some quando a fase aperta"],
		"fala": "Em dois anos você vai precisar de um contador só para contar o dinheiro. Eu conto primeiro."},
	"agencia": {"role": "Grande agência", "cut": 0.18, "rede": 92.0, "mesa": 70.0, "marcas": 92.0, "leal": 50.0,
		"bom": ["Marca grande na porta", "Luta em qualquer país"], "ruim": ["Você é {mais um|mais uma} na lista"],
		"fala": "Temos cento e doze atletas. Queremos que você seja {o|a} que todo mundo conhece."},
}
const RUMOS := {
	"subir": ["Quero quem está acima de mim", "Vou atrás dos nomes de cima. Vai doer, mas é por ali."],
	"grana": ["Agora eu quero dinheiro", "Então a gente escolhe por bolsa. Deixa a conversa comigo."],
	"ritmo": ["Quero lutar logo", "Vou ligar para todo mundo hoje. Mantém a mala pronta."],
	"calma": ["Segura as propostas. Só luta boa", "Combinado. Só te ligo quando valer a pena."],
}
const PITCH := {
	"": ["Chegou: #opp, no #cid.", "Tenho uma para você: #opp, no #cid.", "Ofereceram #opp. É no #cid."],
	"degrau": ["#opp, no #cid. É um degrau acima, e é por isso que eu gostei.", "Essa muda a sua vida ou o seu humor: #opp."],
	"segura": ["#opp. Luta para pegar ritmo, no #cid.", "#opp, no #cid. Não assusta ninguém, mas paga."],
	"grande": ["Senta: #opp, no #cid. Todo mundo vai ver.", "#opp. O card é grande. O telefone vai tocar por causa dessa."],
	"revanche": ["Consegui: #opp, de novo. No #cid, e pagando mais do que da outra vez.", "#opp assinou primeiro. Agora é com você, no #cid."],
	"cinturao": ["É a luta. #opp, valendo cinturão.", "Chegou a sua vez: #opp, cinturão na mesa."],
}
## O convite do Contender Series. Depois dele vem o motivo que os casamenteiros deram (`ContenderSeries.why`).
const SERIES := ["Senta. O #serie ligou. Querem você contra #opp, numa terça, em Las Vegas.", "Para tudo: #serie. Você e #opp, Las Vegas, cinco lutas na noite.", "É aquela ligação. #serie, contra #opp. Uma noite para mudar tudo."]
const SERIES_LATE := ["Corre: alguém saiu do #serie e sobrou a vaga contra #opp. Você topa sem camp inteiro?", "O #serie precisa de alguém para enfrentar #opp, e precisa agora."]
const SERIES_TERM := ["Ninguém entra com contrato. Ganhar não garante; ganhar bonito quase sempre resolve.", "A bolsa é a de tabela. O que vale está no fim da noite: o presidente diz quem fica.", "Lembra: ele contrata quem procura o fim da luta."]
const PROMOTER := ["Proposta: #opp, no #cid. Responde até o fim do prazo.", "Temos uma vaga contra #opp no #cid.", "#opp topou. Falta você. É no #cid."]
const SALES := {
	"quente": ["Vendendo sozinha. Não estraga falando demais.", "Abriram mais um setor. Por sua causa.", "Meu primo me pediu ingresso. Eu nem sabia que tinha primo."],
	"morna": ["Anda. Uma provocação sua enchia mais dois setores.", "Vende para quem gosta de luta. Falta vender para quem gosta de briga.", "Metade da casa. A outra metade está esperando um motivo."],
	"fria": ["Fria. Ninguém sabe que vocês vão lutar.", "Vendi quatro ingressos. Três para a sua família.", "O cartaz está pronto. Falta alguém olhar para ele."],
}
const BILL := ["Entrou #val da luta. A minha parte é #com. Está tudo na planilha.", "Fechei a conta da noite: #val para você, #com para mim.", "Caiu: #val. Já tirei os meus #com."]


static func of(w: GameWorld) -> Dictionary:
	return People.one(w, "empresario") if w != null and w.role == "atleta" else {}


static func role_label(p: Dictionary) -> String:
	var k: Dictionary = KINDS.get(String(p.get("tipo", "")), {})
	return String(k.get("role_f", k.role)) if not k.is_empty() and int(p.get("fem", 0)) == 1 else String(k.get("role", "Empresário"))


static func cut(w: GameWorld) -> float:
	return float(of(w).get("cut", 0.0))


# --- Quem dá para contratar --------------------------------------------------------------------

## Quem aceitaria trabalhar com ele hoje. A lista é a mesma por um trimestre.
static func candidates(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var now := of(w)
	var pal := People.one(w, "amigo")
	if not pal.is_empty() and float(pal.bond) >= 52.0 and String(now.get("tipo", "")) != "amigo" and not People.real(w, f):
		out.append(_card(w, f, "amigo", pal))
	var kinds := ["veterano"]
	if f.is_pro():
		kinds.append("advogado")
	if f.popularity >= 18.0 or f.streak >= 3 or w.rank_of(f) >= 0:
		kinds.append("tubarao")
	if f.popularity >= 42.0 or (w.rank_of(f) >= 0 and w.rank_of(f) <= 15):
		kinds.append("agencia")
	for k: String in kinds:
		if k != String(now.get("tipo", "")):
			out.append(_card(w, f, k))
	return out


static func _card(w: GameWorld, f: Fighter, kind: String, known := {}) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, kind, floori(w.week / 13.0), "empresario"])
	var c := {"tipo": kind, "cut": float(k.cut)}
	for a: String in ["rede", "mesa", "marcas", "leal"]:
		c[a] = clampf(float(k[a]) + r.randf_range(-7.0, 7.0), 5.0, 98.0)
	if not known.is_empty():
		c.merge({"name": known.name, "first": known.first, "last": known.get("last", ""), "fem": known.fem, "age": People.age(w, known), "eth": known.get("eth", 0), "face": known.get("face", 0), "nation": known.get("nation", f.nation), "amigo": int(known.id)})
		return c
	var fem := r.randf() < 0.42
	var nm := People._named(r, f, fem, "", w.year() - 48)
	c.merge({"name": nm.name, "first": nm.first, "last": nm.last, "fem": 1 if fem else 0, "age": r.randi_range(36, 61), "eth": f.eth, "face": r.randi() & 0x7fffffff, "nation": f.nation})
	return c


static func hire(w: GameWorld, f: Fighter, c: Dictionary) -> Dictionary:
	var old := of(w)
	if not old.is_empty():
		fire(w, f, false)
	var data := c.duplicate()
	data["bond"] = 58.0 if not c.has("amigo") else 78.0
	data["job"] = ""
	var p := People.arrive(w, f, "empresario", data)
	Story.say(w, f, p, String(KINDS[String(c.tipo)].fala))
	w.add_news("equipe", "%s fecha com um novo empresário: %s." % [f.display_name(), String(c.name)], [f.id], false)
	if c.has("amigo"):
		People.feel(w, People.by_id(w, int(c.amigo)), 8.0, I18n.t("Virou empresário"))
	return p


## Quem já conversava com ele vira o empresário: a mesma conversa continua, com a comissão combinada nela.
static func promote(w: GameWorld, f: Fighter, p: Dictionary, kind: String, part: float) -> void:
	if not of(w).is_empty():
		fire(w, f, false)
	var c := _card(w, f, kind)
	for k: String in ["tipo", "rede", "mesa", "marcas", "leal"]:
		p[k] = c[k]
	p["cut"] = part
	p["k"] = "empresario"
	p.erase("papel")
	p["since"] = w.week
	p["bond"] = maxf(float(p.bond), 60.0)
	Story.say(w, f, p, String(KINDS[kind].fala))
	w.add_news("equipe", "%s fecha com um novo empresário: %s." % [f.display_name(), String(p.name)], [f.id], false)


static func fire(w: GameWorld, f: Fighter, cold: bool) -> void:
	var p := of(w)
	if p.is_empty():
		return
	if p.has("amigo"):
		People.feel(w, People.by_id(w, int(p.amigo)), -26.0 if cold else -12.0, I18n.t("Perdeu o emprego com você"))
	People.leave(w, p, I18n.t("Fim do contrato"))
	w.athlete.erase("rumo")
	Repute.add(w, f, 0.0, 0.5 if cold else -0.5, "Empresário")


# --- A semana ----------------------------------------------------------------------------------

## Depois das propostas da semana: ele melhora a bolsa, avisa o que chegou e corre atrás do que falta.
static func week(w: GameWorld, f: Fighter) -> void:
	if f == null or f.retired:
		return
	var p := of(w)
	var rumo := String(w.athlete.get("rumo", ""))
	var again := Turns.rematch(w, f)
	if not again.is_empty():
		w.offers.append(again)
	if not p.is_empty() and f.bout_id < 0 and Matchmaker.bookable(w, f) and not Leagues.signed(f):
		var open := w.offers.filter(func(o: Dictionary) -> bool: return int(o.fighter) == f.id)
		var hunger := float(p.rede) / 100.0 * ({"ritmo": 0.85, "grana": 0.4, "calma": 0.18, "subir": 0.5}.get(rumo, 0.5) as float)
		if f.streak <= -2:
			hunger *= float(p.leal) / 90.0
		if open.size() < 2 and Story._roll(w, "telefone") < hunger:
			for o: Dictionary in _hunt(w, f, rumo):
				w.offers.append(o)
	for o: Dictionary in w.offers:
		if int(o.fighter) != f.id or bool(o.get("avisou", false)):
			continue
		o["avisou"] = true
		var ev := w.event(int(o.event))
		var opp := w.fighter(int(o.opp))
		if ev == null or opp == null:
			continue
		var args := {"opp": opp.short_name(), "cid": Story.place_of(w, ev)}
		if bool(o.get("dwcs", false)):
			# Bolsa de tabela, sem o que negociar: o que ele tem para dizer é quem chamou, por que e o que está em jogo.
			var who := voice(w, f)
			var late := bool(o.get("substituto", false))
			args["serie"] = ContenderSeries.nome()
			Story.say(w, f, who, Story.one(w, "serie" + str(late), SERIES_LATE if late else SERIES), false, args)
			if not late:
				Story.say(w, f, who, I18n.t("O que eles disseram de você: %s") % ContenderSeries.why(w, f))
			Story.say(w, f, who, Story.one(w, "serie_termo", SERIES_TERM), false, {}, {"o": int(o.id)})
			continue
		if p.is_empty():
			Story.say(w, f, Story.contact(w, f, "promotor"), Story.one(w, "prop", PROMOTER), false, args, {"o": int(o.id)})
			continue
		var k := 1.0 + float(p.mesa) * 0.0021 * (0.55 + 0.45 * float(p.bond) / 70.0) * (1.25 if rumo == "grana" else 1.0)
		o["show"] = snappedf(float(o.show) * k, 50.0)
		o["win"] = snappedf(float(o.win) * k, 50.0)
		var path := "cinturao" if bool(o.get("title", false)) or bool(o.get("interim", false)) else ("revanche" if bool(o.get("revanche", false)) else String(o.get("path", "")))
		Story.say(w, f, p, Story.one(w, "prop_" + path, PITCH.get(path, PITCH[""])), false, args, {"o": int(o.id)})
	_account(w, f, p)


static func _hunt(w: GameWorld, f: Fighter, rumo: String) -> Array:
	# Com a estreia combinada não há o que caçar: a noite já tem data.
	if Matchmaker.debut_week(w, f) >= 0:
		return []
	var got: Array = Matchmaker._offer_set(w, f)
	if got.is_empty():
		return []
	var want: String = {"subir": "degrau", "grana": "grande", "ritmo": "segura"}.get(rumo, "")
	if want != "":
		var pick := got.filter(func(o: Dictionary) -> bool: return String(o.get("path", "")) == want)
		if not pick.is_empty():
			got = pick
	if rumo == "ritmo":
		got.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week))
	return got.slice(0, 1)


## A luta da semana passada: a parte dele e a planilha.
static func _account(w: GameWorld, f: Fighter, p: Dictionary) -> void:
	var due: Dictionary = w.athlete.get("conta", {})
	if due.is_empty():
		return
	w.athlete.erase("conta")
	if p.is_empty():
		return
	Story.say(w, f, p, Story.one(w, "conta", BILL), false, {"val": float(due.val), "com": float(due.com)})


## Na hora do pagamento (athlete_money.on_bout): a comissão sai do bolso.
static func on_bout(w: GameWorld, b: Bout, f: Fighter) -> void:
	var deal := b.purse_of(f.id)
	var total := float(deal["show"]) + (float(deal["win"]) if int(b.result.get("winner_id", -1)) == f.id else 0.0)
	w.athlete["bolsa"] = total
	var p := of(w)
	if p.is_empty() or total <= 0.0:
		return
	var part := snappedf(total * float(p.cut), 10.0)
	Fortuna.spend(f, part)
	w.athlete["conta"] = {"val": snappedf(total - part, 10.0), "com": part}
	People.feel(w, p, 2.0 if int(b.result.get("winner_id", -1)) == f.id else (-4.0 if float(p.leal) < 55.0 else 0.0))


## Peso dele na negociação de cada proposta (Negotiation.leverage): [texto, valor] ou vazio.
static func table(w: GameWorld) -> Array:
	var p := of(w)
	if p.is_empty():
		return []
	var v := (float(p.mesa) - 30.0) / 380.0 * (0.6 + 0.4 * float(p.bond) / 70.0)
	return [I18n.t("%s está na mesa por você") % People.first(p), v] if v >= 0.02 else []


# --- A proposta na conversa ---------------------------------------------------------------------

## O pedido na voz do atleta (as chaves são as de Negotiation.ASKS).
const ASK_WORDS := {
	"bolsa15": "Pede 15% a mais.", "bolsa30": "Pede 30% a mais.", "bolsa50": "Quero 50% a mais, ou nada feito.",
	"garantia": "Prefiro mais garantido e menos bônus.", "aposta": "Troca o fixo por um bônus maior. Eu vou ganhar.",
	"data": "Consegue uma data mais para a frente?", "card": "Quero um lugar melhor no card.",
}
const SIGNED := [["Fechado. Já mandei o contrato assinado.", "Assinado. Agora é com você.", "Feito. Avisa o seu técnico, que eu aviso a imprensa."],
	["Fechado. Passagem e hotel por nossa conta.", "Assinado. Não some até lá.", "Ótimo. O cartaz sai esta semana."]]
const PASSED := [["Tudo bem. Tem mais peixe nesse mar.", "Recusei com educação. Ou quase.", "Certo. Não era a nossa."],
	["Anotado. A fila anda.", "Tudo bem. Vou ligar para outro.", "Você sabe que eu lembro dessas coisas."]]


## Quem fala pela proposta: o empresário ou, sem ele, o casamenteiro da organização.
static func voice(w: GameWorld, f: Fighter) -> Dictionary:
	var p := of(w)
	return p if not p.is_empty() else Story.contact(w, f, "promotor")


## Marca a linha da conversa que trouxe a proposta ("sim", "nao" ou "fim").
static func _close_row(p: Dictionary, o: Dictionary, how: String) -> void:
	for row: Dictionary in p.get("chat", []):
		if int(row.get("o", -1)) == int(o.id):
			row["of"] = how


static func signed(w: GameWorld, f: Fighter, p: Dictionary, o: Dictionary) -> void:
	_close_row(p, o, "sim")
	Story.say(w, f, p, "Pode assinar.", true)
	Story.say(w, f, p, Story.one(w, "assina", SIGNED[0 if String(p.k) == "empresario" else 1]))
	People.feel(w, p, 2.0)
	p["new"] = 0


static func refuse(w: GameWorld, f: Fighter, p: Dictionary, o: Dictionary) -> void:
	w.offers.erase(o)
	_close_row(p, o, "nao")
	Story.say(w, f, p, "Essa, não.", true)
	Story.say(w, f, p, Story.one(w, "recusa", PASSED[0 if String(p.k) == "empresario" else 1]))
	p["new"] = 0


static func bargain(w: GameWorld, f: Fighter, p: Dictionary, o: Dictionary, key: String) -> Dictionary:
	Story.say(w, f, p, String(ASK_WORDS[key]), true)
	var out := preload("res://scripts/systems/athlete_program.gd").negotiate(w, o, key)
	if bool(out.get("gone", false)):
		_close_row(p, o, "fim")
	Story.say(w, f, p, String(out.text))
	p["new"] = 0
	return out


# --- Luta em cima da hora ------------------------------------------------------------------------

## Uma vaga de verdade nas próximas três semanas: {"ev","opp"} ou vazio.
static func short_slot(w: GameWorld, f: Fighter) -> Dictionary:
	if f.bout_id >= 0 or Leagues.signed(f) or not f.injury.is_empty() or w.rank_of(f) == 0:
		return {}
	var tier := Rankings.tier_of(w, f) if f.is_pro() else 0
	for ev: FightEvent in Calendar.open_events(w, tier, w.week + 1, w.week + 3):
		if ev.closed or ev.kind != "" or not Matchmaker.can_fight_on(w, f, ev.week) or not Houses.event_ok(w, ev, f):
			continue
		var best: Fighter = null
		var near := INF
		for o: Fighter in w.in_division(f.division):
			if absi(o.level() - f.level()) > 9 or w.is_user_fighter(o) or o.is_pro() != f.is_pro() or w.rank_of(o) == 0:
				continue
			if Promotions.ready(w) and (ev.tier == 2) != Promotions.on_roster(w, o):
				continue
			if Matchmaker.slot_reason(w, ev, f, o) != "":
				continue
			var d := absf(float(o.level() - f.level()) - 2.0)
			if d < near:
				near = d
				best = o
		if best != null:
			return {"ev": ev, "opp": best}
	return {}


static func short_notice(w: GameWorld, f: Fighter) -> bool:
	var slot := short_slot(w, f)
	if slot.is_empty():
		return false
	var o := Matchmaker._offer_dict(w, f, slot.opp, slot.ev)
	o["show"] = snappedf(float(o.show) * 1.7, 50.0)
	o["win"] = snappedf(float(o.win) * 1.5, 50.0)
	o["expires"] = w.week
	o["avisou"] = true
	w.offers.append(o)
	if Matchmaker.accept_offer(w, o) != "":
		w.offers.erase(o)
		return false
	var b := w.bout(f.bout_id)
	if b != null:
		b.short_notice = f.id
	Camp.ensure(w, f)
	return true


# --- Conversa com ele ------------------------------------------------------------------------------

static func topics(w: GameWorld, f: Fighter, p: Dictionary) -> Array:
	var out: Array = []
	if int(p.get("pedido", -1)) != w.week and not f.retired:
		var rumo := String(w.athlete.get("rumo", ""))
		if f.bout_id < 0:
			for k: String in RUMOS:
				if k != rumo:
					out.append({"k": "rumo:" + k, "t": I18n.t(String(RUMOS[k][0]))})
		else:
			out.append({"k": "como", "t": I18n.t("Como está a venda da luta?")})
	if w.week - int(p.get("revisao", -60)) >= 40 and w.week - int(p.since) >= 20 and float(p.cut) > 0.06:
		out.append({"k": "comissao", "t": I18n.t("Vamos rever a sua comissão")})
	out.append({"k": "fim", "t": I18n.t("Acabou. Vou seguir sem você")})
	return out


static func talk(w: GameWorld, f: Fighter, p: Dictionary, k: String) -> void:
	if k.begins_with("rumo:"):
		var r := k.substr(5)
		w.athlete["rumo"] = r
		p["pedido"] = w.week
		Story.say(w, f, p, String(RUMOS[r][0]), true)
		Story.say(w, f, p, String(RUMOS[r][1]))
		People.feel(w, p, 1.0)
		return
	match k:
		"como":
			p["pedido"] = w.week
			Story.say(w, f, p, "Como está a venda da luta?", true)
			var b := Camp.bout_of(w, f)
			var hype := float(Hype.bout(w, b).get("value", 40.0)) if b != null else 40.0
			var mood := "quente" if hype >= 62.0 else ("morna" if hype >= 40.0 else "fria")
			Story.say(w, f, p, Story.one(w, "venda_" + mood, SALES[mood]))
			People.feel(w, p, 1.0)
		"comissao":
			p["revisao"] = w.week
			Story.say(w, f, p, "Vamos rever a sua comissão", true)
			var odds := 0.25 + float(p.bond) / 220.0 + f.streak * 0.06 + (0.15 if f.popularity >= 45.0 else 0.0)
			if Story._roll(w, "comissao") < odds:
				p["cut"] = maxf(0.05, float(p.cut) - 0.03)
				Story.say(w, f, p, "Três pontos a menos. Você mereceu, e eu não quero perder você.")
				People.feel(w, p, -3.0)
			else:
				Story.say(w, f, p, "Hoje, não. Ganha mais duas e a gente senta de novo.")
				People.feel(w, p, -5.0)
		"fim":
			Story.say(w, f, p, "Acabou. Vou seguir sem você", true)
			Story.say(w, f, p, "Entendi. Boa sorte com os contratos. Lê tudo antes de assinar." if float(p.leal) >= 55.0 else "Você vai me ligar antes do Natal.")
			fire(w, f, false)


## O que gente do nível dele ganha de verdade.
static func market_report(w: GameWorld, f: Fighter, p: Dictionary) -> void:
	var tier := Rankings.tier_of(w, f) if f.is_pro() else 0
	var ref := Matchmaker.purse(w, f, tier, false)
	Story.say(w, f, p, "Gente do seu nível sobe por #val, fora o bônus de vitória. Compara com o seu último contrato.", false, {"val": snappedf(float(ref["show"]) * 1.22, 50.0)})
