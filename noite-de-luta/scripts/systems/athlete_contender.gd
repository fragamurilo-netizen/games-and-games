extends RefCounted
## O Contender Series vivido pelo atleta da pessoa: a espera nos bastidores enquanto as outras lutas correm, o que ele faz com
## esse tempo e o que fica da resposta do presidente. Quem decide o contrato é `ContenderSeries`; aqui só entra o que é dele.
##
## Guarda em `w.athlete.cs`: {"ev": última noite já resolvida, "did": [o que fez na espera]}
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Day := preload("res://scripts/systems/gym_day.gd")

## O técnico lê a luta antes do presidente: a chave é o que mais pesou.
const COACH := {
	"fim": ["Você acabou a luta. Quem acaba a luta sai daqui com emprego.", "Não deixou na mão de juiz nenhum. Agora respira."],
	"bem": ["Ganhou bem. Se ele viu o que eu vi, você assina.", "Foi a sua luta do começo ao fim. Agora é com ele."],
	"controle": ["Você segurou muito. Ganhou, mas ele gosta de quem procura o fim.", "A vitória é sua. O contrato eu já não sei."],
	"morna": ["Ganhou, e isso ninguém tira. Mas faltou pressa.", "Dava para ter apertado mais no último round. Vamos ver."],
	"parelha": ["Foi apertada. Teve juiz que viu o outro.", "Ganhou na conta. Ele pode ter contado diferente."],
	"balanca": ["Lutou bem, mas o peso ele não esquece. Prepara a cabeça.", "Na balança a gente já começou devendo."],
	"falta": ["O ponto descontado vai aparecer nessa conversa.", "Sem aquela falta eu estaria tranquilo."],
	"guerra": ["Perdeu a luta e ninguém piscou. Já vi gente sair daqui com contrato assim.", "Não vai embora. Depois do que vocês fizeram, tudo pode acontecer."],
	"perdeu": ["Hoje não deu. Fica aqui comigo e escuta até o fim.", "Perdeu a luta, não perdeu a carreira. Amanhã a gente vê a fita."],
}
const KIN_WON := ["Eu gritei tanto que o vizinho bateu na porta.", "Com papel ou sem papel, hoje você ganhou.", "Está todo mundo aqui na sala esperando com você."]
const KIN_LOST := ["Você está inteir{o|a}? Então está tudo certo.", "Volta para casa. O resto a gente resolve.", "Eu vi você levantar. Foi isso que eu vi."]
const KIN_COLD := ["Vi um pedaço. Parabéns, eu acho.", "Me liga quando souber. Estou no trabalho."]
const PEER := ["Assisti à sua daqui. Agora é com ele.", "Não consigo nem sentar. Você consegue?", "Cinco lutas, e ele ainda não sorriu para ninguém.", "Se chamar os dois, a janta é por minha conta."]
const PEER_BACK := ["Já estive nesta sala uma vez e fui embora sem nada. Hoje eu fico até o fim."]
const SEEN := {
	"ko": ["Nocaute. Esse já pode comprar a passagem.", "Apagou. Menos uma vaga para dividir."],
	"fin": ["Finalização. Ele adora isso.", "Bateu. Esse assina."],
	"dec": ["Foi para os juízes. Esse vai sofrer igual a você.", "Decisão. Esse está no mesmo barco."],
}
const ALONE := ["Toalha na cabeça. O barulho fica lá fora.", "Você fecha os olhos e conta a respiração até dez."]
const OPEN := ["Conversei com os meus casamenteiros. Está decidido.", "Cinco lutas, e ninguém veio passear. Vamos aos nomes.", "Eu já sei o que eu quero. Vamos direto."]
const HELLO := ["Bem-vind{o|a}. Agora começa de verdade.", "O emprego é seu. Não me faz passar vergonha."]


static func state(w: GameWorld) -> Dictionary:
	var s: Dictionary = w.athlete.get("cs", {})
	if s.is_empty():
		s = {"ev": -1, "did": []}
		w.athlete["cs"] = s
	return s


## A noite em que ele lutou e cuja resposta ele ainda não ouviu, ou null.
static func pending(w: GameWorld, f: Fighter) -> FightEvent:
	if w == null or f == null or w.role != "atleta" or f.retired:
		return null
	var mark: Dictionary = f.vida.get("dwcs", {})
	if mark.is_empty() or w.week - int(mark.get("w", -9)) > 1 or int(mark.get("w", -9)) > w.week:
		return null
	for ev: FightEvent in Calendar.events_in_week(w, int(mark.w)):
		if ev.kind == "dwcs" and ev.id != int(state(w).ev) and ContenderSeries.fechada(w, ev) and bout_of(w, ev, f) != null:
			return ev
	return null


static func bout_of(w: GameWorld, ev: FightEvent, f: Fighter) -> Bout:
	for b: Bout in Card.bouts(w, ev):
		if b.has(f.id) and b.status == "feita":
			return b
	return null


## As lutas na ordem em que aconteceram.
static func night(w: GameWorld, ev: FightEvent) -> Array:
	var out := Card.bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "feita" and w.fighter(b.a) != null and w.fighter(b.b) != null)
	out.reverse()
	return out


static func won(b: Bout, f: Fighter) -> bool:
	return int(b.result.get("winner_id", -1)) == f.id


static func _one(w: GameWorld, key: String, rows: Array) -> String:
	return String(rows[absi(hash([w.seed, w.week, key])) % rows.size()])


static func words(f: Fighter, raw: String) -> String:
	return Pedidos.gender(f, I18n.t(raw))


# --- A espera ----------------------------------------------------------------------------------

## Quem atende o telefone de casa: o mais próximo.
static func home(w: GameWorld) -> Dictionary:
	var rows := People.kin(w)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.bond) > float(b.bond))
	return rows[0] if not rows.is_empty() else {}


## O que dá para fazer enquanto a próxima luta corre. Cada coisa só uma vez; a televisão está sempre ligada.
static func choices(w: GameWorld, f: Fighter, peer: Fighter) -> Array:
	var did: Array = state(w).did
	var out: Array = [{"k": "tv", "t": I18n.t("Ver a luta na televisão")}]
	if "tecnico" not in did:
		out.append({"k": "tecnico", "t": I18n.t("“Foi o bastante?”")})
	if "casa" not in did and not home(w).is_empty():
		out.append({"k": "casa", "t": I18n.t("Ligar para %s") % People.first(home(w))})
	if "colega" not in did and peer != null:
		out.append({"k": "colega", "t": I18n.t("Falar com %s") % peer.short_name()})
	if "toalha" not in did and out.size() < 4:
		out.append({"k": "toalha", "t": I18n.t("Ficar quieto, com a toalha na cabeça") if not f.is_female() else I18n.t("Ficar quieta, com a toalha na cabeça")})
	return out


## Faz e devolve {"who": quem fala, "name", "t"}. `b`: a luta que está no ar.
static func spend(w: GameWorld, f: Fighter, mine: Bout, b: Bout, k: String, peer: Fighter) -> Dictionary:
	(state(w).did as Array).append(k)
	match k:
		"tecnico":
			var c := Day.coach(w)
			People.feel(w, People.one(w, "tecnico"), 1.0)
			return {"who": "coach", "name": String(c.name), "t": words(f, _one(w, k, COACH[reading(mine, f)]))}
		"casa":
			var p := home(w)
			var cold := float(p.bond) < 45.0
			var pool: Array = KIN_COLD if cold else (KIN_WON if won(mine, f) else KIN_LOST)
			People.feel(w, p, 3.0)
			return {"who": "casa", "name": People.first(p), "t": words(f, _one(w, k, pool))}
		"colega":
			var back := int((peer.vida.get("dwcs", {}) as Dictionary).get("v", 0)) > 1
			Morale.bump(w, f, 1.0, "Boa conversa nos bastidores")
			return {"who": "colega", "name": peer.short_name(), "t": words(peer, _one(w, k, PEER_BACK if back else PEER))}
		"toalha":
			Morale.bump(w, f, 1.5, "Cabeça no lugar")
			return {"who": "", "name": "", "t": words(f, _one(w, k, ALONE))}
	var m := String(b.result.get("method", "DEC"))
	return {"who": "coach", "name": String(Day.coach(w).name), "t": words(w.fighter(int(b.result.get("winner_id", b.a))) if int(b.result.get("winner_id", -1)) >= 0 else f, _one(w, "tv%d" % b.id, SEEN["ko" if m in ["KO", "TKO"] else ("fin" if m == "FIN" else "dec")]))}


## O que o técnico viu, sem saber a resposta.
static func reading(b: Bout, f: Fighter) -> String:
	var note := ContenderSeries.nota_de(b, f.id)
	var like := float(note.get("like", 0.4))
	if not won(b, f):
		return "guerra" if like >= 0.42 else "perdeu"
	if String(b.result.get("method", "DEC")) in ["KO", "TKO", "FIN"]:
		return "fim"
	var why := String(note.get("why", ""))
	if why in ["controle", "parelha", "balanca", "falta", "morna"]:
		return why
	return "bem" if like >= 0.5 else "morna"


# --- A resposta --------------------------------------------------------------------------------

## O que ele faz quando ouve o nome: [{"k", "t", "tag"}]. A etiqueta diz quem repara.
static func reactions(w: GameWorld, f: Fighter, b: Bout) -> Array:
	if bool(ContenderSeries.nota_de(b, f.id).get("ok", false)):
		var out: Array = [{"k": "grito", "t": I18n.t("Gritar para a câmera"), "tag": I18n.t("Fãs")}, {"k": "tecnico", "t": I18n.t("Abraçar quem treinou você"), "tag": I18n.t("Técnico")}]
		if not People.kin(w).is_empty():
			out.append({"k": "familia", "t": I18n.t("Mandar um recado para casa"), "tag": I18n.t("Família")})
		return out
	var rows: Array = [{"k": "volto", "t": I18n.t("“Eu volto.”"), "tag": I18n.t("Cabeça")}, {"k": "obrigado", "t": words(f, "“Obrigad{o|a} pela chance.”"), "tag": I18n.t("Presidente")}]
	if won(b, f):
		rows.append({"k": "discordo", "t": I18n.t("“Eu ganhei a luta.”"), "tag": I18n.t("Fãs")})
	return rows


## O efeito de verdade de cada reação. Devolve o que o presidente ou o técnico respondem, ou "".
static func react(w: GameWorld, f: Fighter, _b: Bout, k: String) -> String:
	match k:
		"grito":
			f.popularity = minf(100.0, f.popularity + 1.5)
		"tecnico":
			People.feel(w, People.one(w, "tecnico"), 6.0)
		"familia":
			for p: Dictionary in People.kin(w):
				People.feel(w, p, 3.0)
		"volto":
			Morale.bump(w, f, 4.0, "Saiu do Contender decidido a voltar")
			return words(f, "Então volta melhor.")
		"obrigado":
			(f.vida.dwcs as Dictionary)["back"] = true
			return words(f, "Ganha lá fora e eu atendo o telefone.")
		"discordo":
			f.popularity = minf(100.0, f.popularity + 1.5)
			Morale.bump(w, f, -2.0, "Ficou sem o contrato que achava seu")
			return words(f, "Ganhou. Só que eu não procuro só vitória.")
	return ""


## Assina e avisa quem precisa saber. Devolve {"week", "city"} da estreia.
static func accept(w: GameWorld, f: Fighter, ev: FightEvent) -> Dictionary:
	var at := ContenderSeries.sign(w, f)
	done(w, ev)
	var boss := People.one(w, "empresario")
	var c := People.one(w, "tecnico")
	if not at.is_empty() and not boss.is_empty():
		Story.say(w, f, boss, "Contrato registrado. A estreia é em #cid, daqui a #n semanas. Até lá, sem aventura.", false, {"cid": String(at.city), "n": str(int(at.week) - w.week)})
	elif not boss.is_empty():
		Story.say(w, f, boss, "Contrato registrado. Agora eu brigo pela data.")
	if not c.is_empty():
		Story.say(w, f, c, "Quatro lutas no papel. Segunda-feira eu quero você no tatame às oito.")
	var p := home(w)
	if not p.is_empty() and float(p.bond) >= 45.0:
		Story.say(w, f, p, "Eu vi o homem dizer o seu nome. Eu vi!")
	return at


static func refuse(w: GameWorld, f: Fighter, ev: FightEvent) -> void:
	ContenderSeries.refuse(w, f)
	done(w, ev)


static func done(w: GameWorld, ev: FightEvent) -> void:
	w.athlete["cs"] = {"ev": ev.id, "did": []}
	ev.report["cs_v"] = 1


## A semana virou sem ele ouvir a resposta (carreira corrida no automático): o sim vale como assinado.
static func week(w: GameWorld, f: Fighter) -> void:
	var ev := pending(w, f)
	if ev == null or ev.week >= w.week:
		return
	if bool(ContenderSeries.nota_de(bout_of(w, ev, f), f.id).get("ok", false)):
		accept(w, f, ev)
	else:
		done(w, ev)
