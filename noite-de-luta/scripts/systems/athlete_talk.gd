extends RefCounted
## Conversa cara a cara com quem está no lugar. Cada fala parte de um fato da carreira: a última luta, quem vem aí, o
## corpo, quanto tempo sumiu, como anda a amizade. Devolve cenas prontas para a caixa de conversa e aplica a escolha.
## Ninguém repete a mesma frase enquanto houver outra que sirva.
const Day := preload("res://scripts/systems/gym_day.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Program := preload("res://scripts/systems/athlete_program.gd")
const Corner := preload("res://scripts/systems/athlete_corner.gd")
const Read := preload("res://scripts/systems/athlete_read.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const TEACH_GAP := 5

const COACH := {
	"luta": ["Falta pouco. Nada de novo agora: peso, descanso e cabeça no lugar.", "O camp acabou. O que você sabe, você já sabe.", "Hoje a gente só solta o corpo. Guarda a raiva para a noite da luta."],
	"ko_d": ["Primeiro a cabeça, depois o treino. Nocaute não se apressa.", "Revi o golpe. A mão desceu um segundo antes. A gente conserta isso.", "Doeu em mim também. Bora entender o que aconteceu."],
	"sub_d": ["Você entregou o pescoço na saída. Quero você no tatame esta semana.", "Finalização se conserta. Não foi falta de força, foi pressa.", "Bateu na hora certa. Inteir{o|a} a gente volta mais rápido."],
	"dec_d": ["Perdemos no detalhe. Os rounds estavam ali para a gente.", "Não gostei do volume. Você esperou demais.", "Juiz não lê pensamento. Da próxima vez, não deixa dúvida."],
	"ko_v": ["Viu que não precisou de força? Foi o tempo.", "Aproveita hoje. Amanhã já tem gente estudando esse golpe.", "Aquele golpe saiu do treino de terça. Eu lembro."],
	"sub_v": ["Você esperou o erro e fechou. É isso que eu quero ver.", "No chão você pensou mais do que brigou. Gostei.", "Saiu do jeito que a gente ensaiou. Até a cara de quem bateu."],
	"dec_v": ["Vitória é vitória, mas dava para terminar antes.", "Você ganhou os rounds com a cabeça. Gostei.", "Foi no cartão, e foi merecido. Agora vamos atrás do que faltou."],
	"camp_a": ["Camp aberto. Até aqui é base: volume e paciência.", "Temos tempo. Quero o motor pronto antes de falar de estratégia.", "Primeiras semanas são chatas mesmo. Campeão gosta de coisa chata."],
	"camp_b": ["É agora que o camp pesa. Se está fácil, tem alguma coisa errada.", "Semana de sparring. Quero ver o plano funcionando com gente batendo de volta.", "Daqui a pouco a gente diminui. Hoje ainda não."],
	"camp_c": ["Daqui para a frente é afiar. Quem chega cansado já perdeu.", "Menos é mais agora. Rápido, limpo e para casa.", "O trabalho pesado ficou para trás. Confia nele."],
	"lesao": ["Com contato, só depois da liberação médica. Dá para treinar muita coisa sem encostar em ninguém.", "Machucad{o|a} também se treina. Só muda o treino.", "Volta antes da hora e perde o ano. Vamos com calma."],
	"cansaco": ["Você está arrastando a perna. Dormiu?", "Treinar em cima do cansaço só ensina a errar.", "Seu corpo está pedindo água. Escuta."],
	"sumiu": ["Olha quem lembrou o caminho.", "Achei que você tinha trocado de esporte.", "O saco perguntou por você."],
	"perto": ["Chegou cedo de novo. Gosto disso.", "Já falei para o pessoal novo: olhem como {ele|ela} treina.", "Você podia dar essa aula sozinh{o|a}, sabia?"],
	"frio": ["Fala.", "O saco está livre.", "Diz logo que a turma das nove já chegou."],
	"": ["Enrola a mão e vem.", "Chegou na hora. O que vai ser?", "Hoje o salão está bom. Aproveita os parceiros.", "Bora. Conversa não cansa ninguém.", "Trouxe a mão boa hoje?"],
}
## Por que aquele treino. A fala muda quando há adversário marcado.
const TIPS := {
	"saco": ["Saco. Quero mão pesada, sem empurrar o couro.", "Saco. Conta as vezes que você repete a mesma sequência. Depois muda."],
	"manopla": ["Manopla comigo. Sua defesa anda atrasada.", "Manopla. Quero ver essa mão voltando para o rosto."],
	"forca": ["Barra. Estão te levando na força e eu não gosto.", "Barra, pouca repetição, costas retas."],
	"corrida": ["Esteira. Tiro curto: luta não é maratona.", "Esteira. Seu terceiro round está curto."],
	"sprawl": ["Sprawl. Ninguém te derruba de graça.", "Sprawl no apito até a perna reclamar."],
	"chutes": ["Aparador. Quero ouvir o estalo lá da rua.", "Aparador de chute. Sua perna anda de férias."],
	"sparring": ["Sparring. Preciso te ver em movimento.", "Sparring. Leve na mão, sério na cabeça."],
	"chao": ["Tatame. Quero você saindo de baixo.", "Rola um pouco. Você anda fugindo do chão."],
	"queda": ["Queda. Entra e termina, sem parar no meio.", "Queda. Quero a cabeça colada no peito."],
}
const TIPS_OPP := {
	"sprawl": "Sprawl. %s vai atrás da sua perna a noite inteira.",
	"chao": "Tatame. Se %s cair por cima, eu quero você levantando.",
	"manopla": "Manopla. Vou te mostrar a mão que %s mais usa.",
	"sparring": "Sparring. Arrumei alguém que luta parecido com %s.",
	"video": "Vídeo. Você ainda não sabe o que %s faz quando cansa.",
	"corrida": "Esteira. Contra %s a luta pode ir longe.",
	"saco": "Saco. Contra %s eu quero volume.",
}
## A vida do técnico, contada aos poucos: cada capítulo pede mais confiança que o anterior.
const PAST := [
	[40, "Lutei onze vezes. Ganhei sete. Na época a gente enrolava a mão com pano."],
	[52, "Minha última luta foi num ginásio sem teto. Choveu no terceiro round e ninguém parou."],
	[64, "Parei porque a vista embaçou de um lado. Escondi por um ano. Por isso eu te mando para o médico."],
	[75, "Tive um aluno melhor que você. Largou tudo na véspera do cinturão. Até hoje não sei se a culpa foi minha."],
	[86, "Quando você entra na jaula, eu entro junto. Não é jeito de falar. Eu não durmo três dias antes."],
]
const PAST_ASK := ["E você, lutou?", "Como foi a sua última luta?", "Por que você parou?", "Já perdeu algum aluno?", "Você fica nervoso no córner?"]

const MATE := {
	"marcada": ["Luto em %s. Estou contando os dias.", "Minha luta é em %s. Já sonho com a balança."],
	"venceu": ["Viu a minha luta? Ainda estou sem voz.", "Ganhei e ainda não caiu a ficha."],
	"perdeu": ["Voltei ontem. Ainda dói ouvir o resultado.", "Perdi. Melhor coisa é estar aqui."],
	"sua": ["Sua luta com %s está chegando. Me chama para o sparring.", "Já treinei com gente do tipo de %s. Cola em mim."],
	"voce_v": ["Que luta, hein? Paga o açaí.", "A academia inteira gritou. O vizinho chamou a polícia."],
	"voce_d": ["Acontece com todo mundo daqui. Bora voltar.", "Sem cara feia. Quem nunca?"],
	"peso": ["Uma hora vão querer casar a gente, hein?", "Nós dois no mesmo peso. Isso ainda vai dar assunto."],
	"amigo": ["Guardei a tua vaga.", "Se você não vem, o treino fica chato."],
	"": ["Bora?", "E aí, tudo certo?", "Hoje eu estou com a mão pesada.", "Empresta a fita?", "Salão quente, né?"],
}
## O conselho de quem é bom naquilo.
const LESSONS := {
	"maos": "Solta o jab e volta a mão pelo mesmo caminho. Só isso, cem vezes.",
	"chutes": "Vira o pé de apoio antes. O chute vem de graça.",
	"potencia": "Não aperta o punho no caminho. Fecha só na chegada.",
	"defesa": "Olha para o peito, não para a luva. A luva mente.",
	"velocidade": "Respira curto e solta o ombro. Tensão é freio.",
	"movimentacao": "Nunca sai reto. Entra por uma porta, sai por outra.",
	"clinch": "Cabeça embaixo do queixo. Quem manda na cabeça manda no corpo.",
	"queda": "Não olha para a perna. Olha para o peito e entra.",
	"def_queda": "O quadril desce antes da cabeça. Sempre.",
	"por_cima": "Peso no peito, não no joelho. Deixa a pessoa carregar você.",
	"por_baixo": "Primeiro o quadril sai, depois você pensa.",
	"finalizacao": "Aperta devagar. Pressa abre espaço.",
	"def_finalizacao": "Cotovelo colado. O braço só fica longe do corpo se você deixar.",
	"forca": "Empurra o chão. A força vem de baixo.",
	"cardio": "Corre quando ninguém está vendo. É lá que se ganha o quarto round.",
	"qi": "No primeiro minuto eu só olho. O resto fica fácil.",
}
## Como anda o golpe que ele está aprendendo: cru, pegando forma e quase lá.
const STUDY := [["Ainda está cru. Repetição, sem pressa.", "Por enquanto você pensa antes de soltar. Quando parar de pensar, aprendeu.", "Está duro. Solta o ombro e repete."],
	["Já tem cara de golpe. Agora é fazer com a pessoa se mexendo na sua frente.", "A entrada está boa. Falta voltar para a guarda.", "Metade do caminho. É aqui que quase todo mundo larga."],
	["Falta pouco. Mais um treino bom e é seu.", "Hoje mesmo eu vi sair sozinho. Está quase.", "Está na beira. Não me some agora."]]
const AFTER_GOOD := ["É isso. Guarda essa sensação.", "Hoje você treinou como quem quer.", "Gostei. Repete na quinta."]
const AFTER_MID := ["Dá para tirar mais daí.", "Foi. Amanhã a gente aperta.", "Está no caminho. Falta capricho."]
const AFTER_BAD := ["Dia ruim também conta. Água e casa.", "Sua cabeça não veio hoje.", "Esquece esse. O próximo é melhor."]


# --- Ferramentas -----------------------------------------------------------------------------

## Uma frase da lista que ainda não foi usada. Quando acabam, começa de novo sem repetir a última.
static func line(w: GameWorld, key: String, rows: Array) -> String:
	var used: Dictionary = w.athlete.get("falas", {})
	var mem: Array = (used.get(key, []) as Array).duplicate()
	var free: Array = range(rows.size()).filter(func(i: int) -> bool: return not mem.has(i))
	if free.is_empty():
		mem = mem.slice(mem.size() - 1)
		free = range(rows.size()).filter(func(i: int) -> bool: return not mem.has(i))
	if free.is_empty():
		free = [0]
	var n: int = free[absi(hash([w.seed, w.week, key, mem.size()])) % free.size()]
	mem.append(n)
	used[key] = mem
	w.athlete["falas"] = used
	return I18n.t(String(rows[n]))


static func _g(f: Fighter, text: String) -> String:
	return Pedidos.gender(f, text)


static func _last(f: Fighter) -> Dictionary:
	return f.history.back() if not f.history.is_empty() else {}


static func _opp(w: GameWorld, f: Fighter) -> Fighter:
	var b := Camp.bout_of(w, f)
	return w.fighter(b.other(f.id)) if b != null else null


## Vínculo com um colega: a linha nasce na primeira conversa. Fica quem foi visto por último.
static func mate_row(w: GameWorld, m: Fighter) -> Dictionary:
	for p: Dictionary in People.all(w):
		if String(p.k) == "colega" and int(p.get("fid", -1)) == m.id:
			return p
	var rows := People.all(w).filter(func(p: Dictionary) -> bool: return String(p.k) == "colega")
	if rows.size() >= 12:
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.seen) < int(b.seen))
		People.all(w).erase(rows[0])
	return People._add(w, {"k": "colega", "first": m.first, "last": m.last, "name": m.display_name(), "fem": 1 if m.is_female() else 0, "age": w.age_of(m),
		"eth": m.eth, "face": m.face_seed, "fid": m.id, "nation": m.nation, "bond": 44.0 + float(absi(hash([w.seed, m.id])) % 14)})


# --- O que a tela pergunta -------------------------------------------------------------------

## Alguém tem assunto novo hoje?
static func news(w: GameWorld, f: Fighter, role: String) -> bool:
	if role != "tecnico":
		return false
	var p := People.one(w, "tecnico")
	if p.is_empty() or People.met(w, p):
		return false
	var h := _last(f)
	return (not h.is_empty() and w.week - int(h.week) <= 3) or _opp(w, f) != null or _past_ready(w, p) >= 0


static func unread(w: GameWorld, _f: Fighter) -> int:
	var n := 0
	for p: Dictionary in People.all(w):
		n += int(p.get("new", 0))
	return n


## Comentário do técnico depois do treino. Às vezes ele só olha.
static func after_session(w: GameWorld, f: Fighter, id: String, score: float) -> String:
	var tip: Dictionary = Day.state(w).get("tip", {})
	if String(tip.get("id", "")) == id and int(tip.get("week", -1)) == w.week and score >= 0.5:
		return _g(f, line(w, "pos_dica", ["Era isso que eu queria ver.", "Foi o que eu pedi. Obrigado por escutar.", "Viu? Não era birra minha."]))
	if absi(hash([w.seed, w.week, id])) % 3 == 0:
		return ""
	return _g(f, line(w, "pos_bom" if score >= 0.72 else ("pos_medio" if score >= 0.42 else "pos_ruim"), AFTER_GOOD if score >= 0.72 else (AFTER_MID if score >= 0.42 else AFTER_BAD)))


static func open(w: GameWorld, f: Fighter, who: Dictionary) -> Dictionary:
	People.ensure(w, f)
	match String(who.role):
		"tecnico":
			return _coach(w, f)
		"colega":
			var m := w.fighter(int(who.fid))
			if m != null:
				return _mate(w, f, m)
	return {"name": String(who.get("name", "")), "role": "", "lines": [I18n.t("E aí, tudo certo?")], "options": []}


static func pick(w: GameWorld, f: Fighter, who: Dictionary, k: String) -> Dictionary:
	match String(who.role):
		"tecnico":
			return _coach_pick(w, f, k)
		"colega":
			var m := w.fighter(int(who.fid))
			if m != null:
				return _mate_pick(w, f, m, k)
	return {}


# --- Treinador -------------------------------------------------------------------------------

static func _mood(w: GameWorld, f: Fighter, p: Dictionary) -> String:
	var b := Camp.bout_of(w, f)
	if b != null and b.week - w.week <= 0:
		return "luta"
	var h := _last(f)
	if not h.is_empty() and w.week - int(h.week) <= 3 and String(h.res) in ["V", "D"]:
		var how := "ko" if String(h.method) in ["KO", "TKO"] else ("sub" if String(h.method) == "FIN" else "dec")
		return how + ("_v" if String(h.res) == "V" else "_d")
	if not f.injury.is_empty() or not Camp.contact_ok(f):
		return "lesao"
	if f.condition < 45.0:
		return "cansaco"
	var log: Array = Day.state(w).get("log", [])
	var away := w.week - int((log.back() as Array)[0]) if not log.is_empty() else 0
	if away >= 5:
		return "sumiu"
	if b != null:
		var left := b.week - w.week
		return "camp_c" if left <= 2 else ("camp_b" if left <= 4 else "camp_a")
	if float(p.bond) >= 72.0 and absi(hash([w.seed, w.week])) % 2 == 0:
		return "perto"
	if float(p.bond) <= 30.0:
		return "frio"
	return ""


static func _past_ready(w: GameWorld, p: Dictionary) -> int:
	var at := int(p.get("past", 0))
	if at >= PAST.size() or float(p.get("bond", 0.0)) < float(PAST[at][0]) or w.week < int(p.get("past_w", 0)):
		return -1
	return at


static func _coach(w: GameWorld, f: Fighter) -> Dictionary:
	var p := People.one(w, "tecnico")
	var mood := _mood(w, f, p)
	var said := _g(f, line(w, "tec_" + mood, COACH[mood]))
	if not People.met(w, p):
		People.feel(w, p, 1.0)
		People.mark(w, p)
	return _coach_menu(w, f, [said])


static func _coach_menu(w: GameWorld, f: Fighter, lines: Array) -> Dictionary:
	var p := People.one(w, "tecnico")
	var opts: Array = []
	var opp := _opp(w, f)
	if Day.left(w, f) > 0 and int((Day.state(w).get("tip", {}) as Dictionary).get("week", -1)) != w.week:
		opts.append({"k": "dica", "t": I18n.t("O que eu treino hoje?")})
	if opp != null:
		opts.append({"k": "opp", "t": I18n.t("Como eu ganho de %s?") % opp.short_name()})
		opts.append({"k": "camp", "t": I18n.t("Vamos ver o camp")})
	else:
		opts.append({"k": "eu", "t": I18n.t("Onde eu estou mal?")})
		if not f.retired:
			opts.append({"k": "quem", "t": I18n.t("Quem eu enfrento agora?")})
	if Arms.on(w, f) and not f.retired:
		opts.append({"k": "arte", "t": I18n.t("Quero aprender um golpe") if Arms.studying(w, f).is_empty() else I18n.t("Como está o golpe novo?")})
	var at := _past_ready(w, p)
	if at >= 0:
		opts.append({"k": "antes", "t": I18n.t(String(PAST_ASK[at]))})
	opts.append({"k": "", "t": I18n.t("Valeu")})
	return {"name": String(p.name), "role": People.role_name(p), "lines": lines, "options": opts}


## O técnico mostra um golpe, ou conta como anda o que ele já está ensinando.
static func _art(w: GameWorld, f: Fighter) -> Dictionary:
	var p := People.one(w, "tecnico")
	var now := Arms.studying(w, f)
	var scene := {"name": String(p.name), "role": People.role_name(p), "lines": [], "options": []}
	if not now.is_empty():
		var n := 0 if float(now.x) < 34.0 else (1 if float(now.x) < 74.0 else 2)
		scene.lines = [_g(f, line(w, "golpe_%d" % n, STUDY[n])), "%s: %s." % [I18n.t(Arms.label(String(now.k), f)), _lower(Arms.where(String(now.k)))]]
		scene.options = [{"k": "golpes", "t": I18n.t("Ver meus golpes")}, {"k": "", "t": I18n.t("Valeu")}]
		return scene
	for row: Dictionary in Arms.offers(w, f):
		if String(row.r) in ["tecnico", "derrota"] and String(row.get("shut", "")) == "":
			scene.lines = [Arms.pitch(f, row), "%s. %s" % [I18n.t(Arms.label(String(row.k), f)), I18n.t(Arms.use(String(row.k)))]]
			scene.options = [{"k": "arte_sim:" + String(row.k), "t": I18n.t("Vamos nesse")}, {"k": "golpes", "t": I18n.t("Quero ver os outros")}, {"k": "", "t": I18n.t("Agora não")}]
			return scene
	return {"open": "golpes"}


static func _take(w: GameWorld, f: Fighter, k: String) -> void:
	for row: Dictionary in Arms.offers(w, f):
		if String(row.k) == k:
			Arms.take(w, f, row)
			return


static func _coach_pick(w: GameWorld, f: Fighter, k: String) -> Dictionary:
	var p := People.one(w, "tecnico")
	if k.begins_with("arte_sim:"):
		_take(w, f, k.trim_prefix("arte_sim:"))
		return _coach_menu(w, f, [_g(f, line(w, "golpe_sim", ["Então vem. Devagar primeiro, depois rápido.", "Gostei. Enrola a mão que a gente começa hoje.", "Fechado. Toda vez que eu chamar, é esse que eu quero ver."]))])
	match k:
		"arte":
			return _art(w, f)
		"golpes":
			return {"open": "golpes"}
		"dica":
			var id := suggest(w, f)
			Day.state(w)["tip"] = {"id": id, "week": w.week}
			var opp := _opp(w, f)
			var text := ""
			if opp != null and TIPS_OPP.has(id):
				text = I18n.t(String(TIPS_OPP[id])) % opp.short_name()
			else:
				text = line(w, "dica_" + id, TIPS.get(id, TIPS.saco))
			return _coach_menu(w, f, [text])
		"opp":
			var opp := _opp(w, f)
			if opp == null:
				return {}
			var read := Read.versus(w, f, opp, Camp.bout_of(w, f))
			var lines: Array = []
			if not (read.pros as Array).is_empty():
				lines.append(I18n.t("Nosso caminho: %s.") % _lower(String(read.pros[0].text)))
			if not (read.cons as Array).is_empty():
				lines.append(I18n.t("O perigo: %s.") % _lower(String(read.cons[0].text)))
			if lines.is_empty():
				lines.append(I18n.t("É uma luta parelha. Vai ganhar quem errar menos."))
			return _coach_menu(w, f, lines)
		"eu":
			var read := Read.full(w, f)
			var lines: Array = []
			if not (read.cons as Array).is_empty():
				lines.append(_g(f, line(w, "fraco", ["Sem rodeio: %s.", "Todo mundo já viu isto: %s.", "O que me tira o sono: %s."])) % _lower(String(read.cons[0].text)))
			if not (read.pros as Array).is_empty():
				lines.append(I18n.t("Em compensação: %s.") % _lower(String(read.pros[0].text)))
			if lines.is_empty():
				lines.append(I18n.t("Ainda é cedo para dizer. Luta mais e a gente conversa."))
			return _coach_menu(w, f, lines)
		"quem":
			return _advise(w, f)
		"antes":
			var at := _past_ready(w, p)
			if at < 0:
				return {}
			p["past"] = at + 1
			p["past_w"] = w.week + 6
			People.feel(w, p, 2.5, I18n.t("Conversa sobre a carreira dele"))
			return _coach_menu(w, f, [I18n.t(String(PAST[at][1]))])
		"camp":
			return {"open": "camp"}
		"propostas":
			return {"open": "propostas"}
	return {}


static func _lower(t: String) -> String:
	# Nome próprio no começo ("Silva pode nocautear") continua com maiúscula.
	var head := t.get_slice(" ", 0)
	return t if I18n.lang == "de" or head.length() > 1 and head == head.to_upper() else t.substr(0, 1).to_lower() + t.substr(1)


## Conselho sobre as propostas de agora: a mais parelha em que ele chega inteiro.
static func _advise(w: GameWorld, f: Fighter) -> Dictionary:
	var rows: Array = preload("res://scripts/systems/athlete_career.gd").offers(w, f)
	if rows.is_empty():
		var wait := I18n.t("Ninguém ligou ainda. Treina, que o telefone toca.")
		if not f.injury.is_empty():
			wait = I18n.t("Ninguém. Primeiro você sara.")
		return _coach_menu(w, f, [wait])
	var best: Dictionary = {}
	var most := -INF
	for o: Dictionary in rows:
		var foe := w.fighter(int(o.opp))
		if foe == null:
			continue
		var gap := float(foe.level() - f.level())
		var weeks := int(o.get("week", w.week + 6)) - w.week
		var v := -absf(gap - 1.5) - maxf(0.0, 5.0 - weeks) * 1.4 - maxf(0.0, 70.0 - f.condition) * 0.05
		if v > most:
			most = v
			best = o
	if best.is_empty():
		return {}
	var foe := w.fighter(int(best.opp))
	var gap := foe.level() - f.level()
	var say := I18n.t("Eu aceitava %s. Luta boa, na medida.") % foe.short_name()
	if gap >= 5:
		say = I18n.t("%s é um degrau acima. Se ganhar, muda tudo. Se perder, a gente sobrevive.") % foe.short_name()
	elif gap <= -6:
		say = I18n.t("%s você bate. Serve para pegar ritmo, não para subir.") % foe.short_name()
	var scene := _coach_menu(w, f, [say])
	(scene.options as Array).insert(0, {"k": "propostas", "t": I18n.t("Ver as propostas")})
	return scene


## O treino da vez: o vídeo que falta, a resposta para o adversário ou o que está mais atrás no jogo dele.
static func suggest(w: GameWorld, f: Fighter) -> String:
	var opp := _opp(w, f)
	var b := Camp.bout_of(w, f)
	var open := func(id: String) -> bool: return Day.blocked(w, f, id) == "" and not Day.done_this_week(w, id)
	if opp != null and b.week - w.week <= Camp.WEEKS:
		if int(f.camp.get("studied", -1)) != opp.id and open.call("video"):
			return "video"
		var answer: String = {"def_queda": "sprawl", "def_finalizacao": "chao", "defesa": "manopla"}.get(Camp.counter_attr(opp), "manopla")
		var left := b.week - w.week
		var order: Array = [answer, "sparring", "manopla", "corrida", "saco"] if left <= 5 else ["corrida", answer, "forca", "saco", "sparring"]
		for id: String in order:
			if bool(open.call(id)):
				return id
		return "manopla"
	var need := {}
	for id: String in TIPS:
		if not bool(open.call(id)):
			continue
		var gain: Dictionary = Day.STATIONS[id].gain
		var v := 0.0
		for a: String in gain:
			v += (float(f.level()) - f.a(a)) * float(gain[a])
		need[id] = v + float(absi(hash([w.seed, w.week, id])) % 100) * 0.03
	var out := "saco"
	for id: String in need:
		if not need.has(out) or float(need[id]) > float(need[out]):
			out = id
	return out


# --- Colegas ---------------------------------------------------------------------------------

static func _mate(w: GameWorld, f: Fighter, m: Fighter) -> Dictionary:
	var p := mate_row(w, m)
	var b := Camp.bout_of(w, m)
	var h := _last(m)
	var mine := _last(f)
	var opp := _opp(w, f)
	var mood := ""
	var arg := ""
	if b != null and b.week - w.week <= 9:
		mood = "marcada"
		arg = Fmt.plural(maxi(1, b.week - w.week), "semana", "semanas")
	elif not h.is_empty() and w.week - int(h.week) <= 4 and String(h.res) == "V":
		mood = "venceu"
	elif not h.is_empty() and w.week - int(h.week) <= 6 and String(h.res) == "D":
		mood = "perdeu"
	elif opp != null and opp.id != m.id:
		mood = "sua"
		arg = opp.short_name()
	elif not mine.is_empty() and w.week - int(mine.week) <= 3 and String(mine.res) in ["V", "D"]:
		mood = "voce_v" if String(mine.res) == "V" else "voce_d"
	elif m.division == f.division and absi(m.level() - f.level()) <= 5 and absi(hash([w.week, m.id])) % 3 == 0:
		mood = "peso"
	elif float(p.bond) >= 68.0:
		mood = "amigo"
	var said := _g(m, line(w, "col_" + mood, MATE[mood]))
	if arg != "":
		said = said % arg
	if not People.met(w, p):
		People.feel(w, p, 1.5)
		People.mark(w, p)
	return _mate_menu(w, f, m, [said])


static func _mate_menu(w: GameWorld, f: Fighter, m: Fighter, lines: Array) -> Dictionary:
	var p := mate_row(w, m)
	var opts: Array = [{"k": "sparring", "t": I18n.t("Bora fazer um sparring?")}]
	var row := _art_of(w, f, m)
	if not row.is_empty():
		opts.append({"k": "arte", "t": I18n.t("Me ensina aquele golpe?")})
	elif lesson_of(w, f, m) != "":
		opts.append({"k": "ensina", "t": I18n.t("Me ensina alguma coisa")})
	var b := Camp.bout_of(w, m)
	if b != null and b.week - w.week <= 3 and int(p.get("sorte", -1)) != b.id:
		opts.append({"k": "sorte", "t": I18n.t("Boa sorte na luta")})
	opts.append({"k": "", "t": I18n.t("Valeu")})
	return {"name": m.display_name(), "role": Matchmaker.division_short(m.division), "lines": lines, "options": opts}


## O golpe que este colega se ofereceu para ensinar, ou {}.
static func _art_of(w: GameWorld, f: Fighter, m: Fighter) -> Dictionary:
	if not Arms.on(w, f) or f.retired or not Arms.studying(w, f).is_empty():
		return {}
	for row: Dictionary in Arms.offers(w, f):
		if String(row.r) == "colega" and int(row.id) == m.id:
			return row
	return {}


static func _mate_pick(w: GameWorld, f: Fighter, m: Fighter, k: String) -> Dictionary:
	var p := mate_row(w, m)
	match k:
		"arte":
			var row := _art_of(w, f, m)
			if row.is_empty():
				return {}
			return {"name": m.display_name(), "role": Matchmaker.division_short(m.division), "lines": [Arms.pitch(f, row), "%s. %s" % [I18n.t(Arms.label(String(row.k), f)), I18n.t(Arms.use(String(row.k)))]],
				"options": [{"k": "arte_sim", "t": I18n.t("Quero")}, {"k": "", "t": I18n.t("Agora não")}]}
		"arte_sim":
			var row := _art_of(w, f, m)
			if row.is_empty():
				return {}
			Arms.take(w, f, row)
			People.feel(w, p, 4.0, I18n.t("Ensinando um golpe no tatame"))
			return _mate_menu(w, f, m, [_g(m, line(w, "col_golpe", ["Fechou. Começa devagar e me chama quando sair certo.", "Boa. Primeiro o pé, depois o resto.", "Combinado. Só não usa em mim."]))])
		"sparring":
			return {"open": "sparring"}
		"sorte":
			p["sorte"] = Camp.bout_of(w, m).id
			People.feel(w, p, 4.0, I18n.t("Desejou boa sorte antes da luta"))
			Morale.bump(w, m, 2.0, "Apoio da academia")
			return _mate_menu(w, f, m, [_g(m, line(w, "col_sorte", ["Valeu de verdade. Me procura depois.", "Obrigad{o|a}. Vou lembrar disso lá dentro."]))])
		"ensina":
			var a := lesson_of(w, f, m)
			if a == "":
				return {}
			p["aula"] = w.week
			Day.teach(w, f, a, 0.10)
			People.feel(w, p, 2.0, I18n.t("Ensinou um detalhe no tatame"))
			return _mate_menu(w, f, m, [I18n.t(String(LESSONS[a]))])
	return {}


## O que este colega sabe bem melhor que você. Uma dica por vez, com intervalo entre elas.
static func lesson_of(w: GameWorld, f: Fighter, m: Fighter) -> String:
	var p := mate_row(w, m)
	if float(p.bond) < 42.0 or w.week - int(p.get("aula", -99)) < TEACH_GAP:
		return ""
	var best := ""
	var most := 3.0
	for a: String in LESSONS:
		var gap := m.a(a) - f.a(a)
		if gap > most and Coach.can_gain(f, a):
			most = gap
			best = a
	return best
