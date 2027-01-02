class_name CageInterview
extends RefCounted
## Entrevista no octógono (1.73), logo depois do anúncio: o repórter da casa vem do fundo com o
## microfone, faz as perguntas e quem venceu responde do jeito dele (Signature.night: a voz e a
## frase de sempre). Se o lutador é do jogador, a fala escolhida no cartão da entrevista sai da
## boca dele no palco; se o do jogador perdeu e escolhe falar, o repórter vai até ele.
## Só exibição: nada aqui mexe no mundo nem nos sorteios da luta (o repórter tem rosto e nome
## fixos por organização, num sorteio próprio).

## Em `_ann` (segundos desde o anúncio): quando a entrevista começa (a placa do resultado já saiu).
const T0 := 7.2
## Quanto o repórter leva do fundo do octógono até o lado de quem fala.
const WALK_S := 1.9
## Distância do repórter até quem fala (U; um passo largo, os dois de frente um para o outro).
const GAP := 3.7
## Quem não está com o microfone volta para o canto dele (U a partir do meio do anúncio), nesse tempo.
const LEAVE_X := 10.0
const LEAVE_S := 3.4

## Repórteres da casa (nomes inventados; cada organização tem o seu).
const NAMES := ["Marcos Teixeira", "Rafael Duarte", "André Siqueira", "Paulo Rezende", "Diego Monteiro", "Caio Fontana",
	"Renato Albuquerque", "Fábio Cardoso"]

## Perguntas (as chaves {x|y} concordam com quem responde; o adversário é do mesmo gênero).
const Q_KO := ["Que nocaute! Você viu a abertura ou foi instinto?",
	"O ginásio veio abaixo! O que passou pela sua cabeça quando {ele|ela} caiu?",
	"Que mão pesada! Era esse o plano para hoje?"]
const Q_TKO := ["O árbitro teve que entrar. Você sentiu que {ele|ela} estava indo embora?",
	"Pressão do começo ao fim. Era esse o plano?",
	"Você não deixou {ele|ela} respirar. Como foi lá dentro?"]
const Q_FIN := ["Que finalização! Quando você sentiu que estava encaixad{o|a}?",
	"Você foi buscar no chão e conseguiu. Treinou muito essa posição?",
	"{Ele|Ela} resistiu, mas você não soltou. O que passou pela sua cabeça?"]
const Q_DEC := ["Foram %s rounds duros. Você sabia que tinha vencido?",
	"Luta dura, decisão dos juízes. Como você avalia?",
	"Você teve que trabalhar cada minuto hoje. Como está o corpo?"]
const Q_SPLIT := ["Decisão dividida. Deu frio na barriga na hora dos cartões?",
	"Os juízes não concordaram entre si. Você achou que tinha vencido?"]
## No ringue de boxe: a contagem, o gancho no fígado e a distância inteira.
const Q_KO_BOX := ["Dez na contagem e {ele|ela} não levantou! Você sentiu a mão entrar?",
	"Que nocaute! Foi a mão que você treinou para hoje?",
	"O ginásio veio abaixo! O que passou pela sua cabeça quando o árbitro abriu a contagem?"]
const Q_TKO_BOX := ["O árbitro abraçou {ele|ela} e acabou. Você sentiu que {ele|ela} não voltava mais?",
	"Você encurralou nas cordas e não parou de bater. Era esse o plano?",
	"O córner d{ele|ela} já estava preocupado. Quando você viu que a luta era sua?"]
const Q_DEC_BOX := ["Foram %s rounds de boxe. Você sabia que estava na frente nos cartões?",
	"Luta na distância inteira. Em que round você sentiu que tinha virado para o seu lado?",
	"Você trabalhou o jab a noite toda. Como estão as mãos?"]
const Q_MED := ["O médico parou a luta. Não é o jeito que você queria vencer, né?"]
const Q_FAST := ["Nem deu tempo de sentar! Você esperava acabar tão cedo?", "Foi rápido demais! Deu tempo de suar?"]
const Q_NEW := ["{O|A} nov{o|a} campe{ão|ã}! Como é ouvir isso?", "Você acabou de ganhar o cinturão. O que passa pela sua cabeça agora?"]
const Q_KEEP := ["E ainda campe{ão|ã}! Qual foi o segredo dessa defesa?", "Mais uma defesa de cinturão. Até quando ele fica com você?"]
const Q_UNIFY := ["Dois campeões entraram, um saiu com os cinturões. Qual é a sensação de unificar?",
	"Campe{ão|ã} unificad{o|a}! Falta algum cinturão nessa categoria para você?"]
const Q_ALL := ["Os quatro cinturões são seus. Como é ser {o|a} campe{ão|ã} indiscutível?",
	"Não sobrou cinturão para mais ninguém. Você imaginava chegar aqui?"]
const Q_INTERIM := ["Campe{ão|ã} interin{o|a}! Esse cinturão é só o começo?"]
const Q_DEBUT := ["Estreia com vitória! O que você diz para quem está te conhecendo agora?"]

const ROUND_WORDS := {3: "três", 4: "quatro", 5: "cinco", 6: "seis", 8: "oito", 10: "dez", 12: "doze"}

const Q2 := ["E agora, o que vem pela frente?", "Quer mandar um recado para alguém?", "O que vem depois dessa vitória?"]
const Q2_CHAMP := ["Quem vem agora para tentar tirar esse cinturão de você?"]
const Q2_STREAK := ["São %d vitórias seguidas. Até onde vai essa sequência?"]
const Q2_DEBUT := ["O que a torcida pode esperar de você daqui para a frente?"]
## Quem perdeu e quis falar; e a fala a mais depois que a entrevista já tinha passado da hora.
const Q_LOSER := ["%s, uma palavra depois dessa?", "%s, o que você tem a dizer para a torcida?"]
const Q_MORE := ["Mais alguma coisa?", "Quer deixar um recado?"]

## Primeira resposta, pelo jeito de falar: depois de nocaute ou finalização ("fin"), de decisão
## ("dec") e com cinturão ("belt"). %s = o nome curto do adversário.
const A1 := {
	"provocador": {
		"fin": ["Eu avisei a semana inteira e ninguém acreditou. Agora acredita?", "Isso não foi sorte. Foi recado para a categoria inteira.",
			"Eu treino para isso. Encostou, acabou.", "Falei que não chegava no fim. Falei ou não falei?"],
		"dec": ["Fácil. Podia ter acabado antes, mas eu quis dar um show.", "Ganhei todos os rounds. Os juízes só confirmaram.",
			"{Ele|Ela} correu a luta inteira. Mesmo assim eu ganhei."],
		"belt": ["Esse cinturão tem dono agora. Podem fazer fila.", "Eu disse que ia sair daqui com ele. Taí."],
		"keep": ["Podem trazer outro. O cinturão não sai daqui.", "Mais um que tentou. Mais um que voltou para casa sem nada."]},
	"humilde": {
		"fin": ["Primeiro, parabéns para %s. Hoje deu certo para mim.", "Foi o que a gente treinou. Mérito da equipe, eu só executei.",
			"Respeito total por %s. Lutou com coração."],
		"dec": ["Luta dura. %s é muito bo{m|a}, me fez trabalhar cada segundo.", "Não foi bonito, mas foi o que a gente planejou."],
		"belt": ["Ainda não caiu a ficha. Esse cinturão é de todo mundo que acreditou em mim."],
		"keep": ["Cada defesa é mais difícil que a anterior. Obrigad{o|a} a quem veio hoje.", "%s me levou ao limite. O cinturão fica, mas o respeito é todo d{ele|ela}."]},
	"seco": {
		"fin": ["Vi a abertura. Entrei.", "Plano funcionou.", "Treinei para isso."],
		"dec": ["Ganhei os rounds. Próxima pergunta.", "Era o plano. Deu certo."],
		"belt": ["Sempre foi meu. Agora está escrito."],
		"keep": ["Enquanto eu estiver treinando.", "Continua comigo. É isso."]},
	"emotivo": {
		"fin": ["Desculpa... Muita gente ficou do meu lado quando ninguém acreditava.", "Minha família está ali. Essa é para eles."],
		"dec": ["Eu saí de muito longe para estar aqui. Não dá para segurar o choro.", "Foram meses longe de casa. Valeu cada dia."],
		"belt": ["Eu sonhava com isso desde criança. Mãe, a gente conseguiu!"],
		"keep": ["Toda vez eu acho que vou perder ele. Toda vez a minha equipe me segura de pé.", "Eu olho para esse cinturão e lembro de tudo que passei para chegar aqui."]},
	"religioso": {
		"fin": ["Primeiro, agradecer a Deus. Ele me deu força nessa hora.", "Deus preparou esse momento. Eu só fiz a minha parte."],
		"dec": ["Foi duro, mas Deus me sustentou até o fim.", "Agradeço a Deus por mais uma vitória e pela saúde de nós dois."],
		"belt": ["Esse cinturão é de Deus. Ele me trouxe até aqui."],
		"keep": ["Enquanto Deus permitir, ele fica comigo.", "Deus me deu o cinturão e me deu força para guardar mais uma noite."]},
	"brincalhao": {
		"fin": ["Nem eu acreditei! Achei que ia ter que trabalhar mais um pouco.", "Agora posso comer? Faz três semanas que eu só vejo frango."],
		"dec": ["Lutar esse tempo todo cansa! Alguém me arruma uma cadeira?", "Cansei só de lembrar. Alguém tem água aí?"],
		"belt": ["Ele é mais pesado do que parece! Vou dormir abraçad{o|a} com ele."],
		"keep": ["Ele já tem lugar na estante. Não ia deixar levarem agora!", "Fica comigo até eu enjoar. E eu não enjoo fácil."]},
}
## Segunda resposta (o que vem agora). Na do provocador, %s = quem ele chama.
const A2 := {
	"provocador": ["%s, eu sei que você está assistindo. Assina o contrato.", "%s, para de se esconder. Você é o próximo."],
	"provocador_": ["Pode mandar quem quiser. Eu passo por cima.", "Quem quiser, é só assinar. Eu estou aqui."],
	"humilde": ["Agora é descansar, voltar para a academia e esperar o que a organização decidir.", "Quem eles mandarem. Eu só quero continuar evoluindo."],
	"seco": ["Descansar. Depois, quem mandarem.", "O próximo da lista."],
	"emotivo": ["Agora é ir para casa abraçar a minha família. O resto a gente vê depois.", "Quero ver a minha família. Faz dois meses que eu estou fora."],
	"religioso": ["O que Deus reservar. Eu vou estar pront{o|a}.", "Agora é agradecer e voltar ao trabalho. O resto está nas mãos de Deus."],
	"brincalhao": ["Agora é churrasco com a equipe. A conta fica com o treinador!", "Férias! Depois, quem quiser, é só marcar."],
}

var st: FightStage2D
var rep: Rig2D
var rep_name := ""
## Quem está com o microfone (0 ou 1).
var side := -1
## Falas na fila: {who: "r" ou "f", text, dur, kind ("", "q2", "a2", "fecho"), cheer}.
var queue: Array = []
var cur: Dictionary = {}
## Tempo da fala atual, da entrevista e desde a última troca de quem fala.
var lt := 0.0
var t := 0.0
var since := 0.0
## Onde o repórter estava ao sair andando e para onde vai.
var x_from := 0.0
var x_to := 0.0
## Profundidade: 0 no fundo do octógono, 1 no plano dos lutadores.
var depth := 0.0
var _from := [0.0, 0.0]
var _sw := 1.0
var _rng := RandomNumberGenerator.new()
var _picked := {}
var _a2_said := {}
var _entered := false


func _init(stage: FightStage2D, who: int) -> void:
	st = stage
	var fa: Fighter = st._fgt[0]
	var fb: Fighter = st._fgt[1]
	_rng.seed = hash([fa.id, fb.id, "entrevista"])
	_sw = signf(float(st._ann_from[st._winner]) - float(st._ann_from[1 - st._winner]))
	if _sw == 0.0:
		_sw = 1.0 if st._winner == 1 else -1.0
	_build_reporter()
	_from = [(st.rigs[0] as Rig2D).px, (st.rigs[1] as Rig2D).px]
	rep.px = st._ann_c - _sw * 6.5
	depth = 0.0
	_go_to(who, true)
	_lines_for_winner()
	# O jogador já tinha escolhido a fala antes de o repórter chegar.
	for i: int in st._iv_pick:
		user_said(i, String(st._iv_pick[i]))


## Repórter da casa: rosto, nome e terno fixos por organização (sorteio próprio, sem w.rng).
func _build_reporter() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([st._org_key if st._org_key != "" else st.logo, "reporter"])
	rep_name = String(NAMES[r.randi() % NAMES.size()])
	var eth: int = [FaceGen.E_LAT, FaceGen.E_LAT, FaceGen.E_EUR, FaceGen.E_MED, FaceGen.E_MIX, FaceGen.E_AFR][r.randi() % 6]
	var hs: int = [115, 116, 113, 2, 12, 11][r.randi() % 6]
	var bd: int = [FaceGen.B_NONE, FaceGen.B_NONE, FaceGen.B_STUBBLE, FaceGen.B_SHORT][r.randi() % 4]
	var g := Rig2D.referee(r)
	g.face = FaceGen.features(r.randi(), eth, r.randi_range(34, 52), {"hs": hs, "bd": bd})
	g.skin = g.face["skin"]
	g.hair = g.face.get("hair", Color("#2A1D16"))
	g.beard = g.face.get("beard_col", g.hair)
	g._read_face()
	g.dress_staff("reporter")
	g.kit_stripe = false
	var suits := [Color("#1D2742"), Color("#2A2D34"), Color("#3A3F4A"), Color("#232B3A")]
	g.shirt = suits[r.randi() % suits.size()]
	g.shorts = g.shirt.darkened(0.18)
	g.trim = st._org
	g.plant = true
	g.dir = _sw
	g.pose = st._relaxed(g)
	rep = g


func _pick(lst: Array) -> String:
	return String(lst[_rng.randi() % lst.size()])


func _fighter(i: int) -> Fighter:
	return st._fgt[i]


## Texto com %s e as concordâncias de quem responde.
func _fmt(line: String, i: int, who: String = "") -> String:
	return Press._say(line, _fighter(i), who)


## Quanto tempo uma fala fica na tela (pela leitura).
static func _dur(text: String) -> float:
	return clampf(1.1 + float(text.length()) * 0.05, 2.0, 4.6)


func _push(who: String, text: String, kind: String = "", cheer: String = "") -> void:
	queue.append({"who": who, "text": text, "dur": _dur(text), "kind": kind, "cheer": cheer})


## As falas de quem venceu: a pergunta da luta, a resposta do jeito dele, o que vem agora e a frase.
func _lines_for_winner() -> void:
	var i := side
	var f := _fighter(i)
	var opp := _fighter(1 - i)
	var night := Signature.night(f)
	var voice := String(night["voice"])
	var m := String(st._method)
	var info: Dictionary = st.result_info
	var cap := String(st._ann_caption)
	var rec: Dictionary = f.record
	var fights := int(rec.get("w", 0)) + int(rec.get("l", 0)) + int(rec.get("d", 0))
	var q1 := ""
	var ctx := "dec" if m == "DEC" else "fin"
	if cap.contains("INTERIN"):
		q1 = _pick(Q_INTERIM)
		ctx = "belt"
	elif cap.contains("INDISCUT"):
		q1 = _pick(Q_ALL)
		ctx = "belt"
	elif cap.contains("UNIFICAD"):
		q1 = _pick(Q_UNIFY)
		ctx = "belt"
	elif cap.contains("AINDA"):
		q1 = _pick(Q_KEEP)
		ctx = "keep"
	elif cap.contains("NOV"):
		q1 = _pick(Q_NEW)
		ctx = "belt"
	elif fights == 1:
		q1 = _pick(Q_DEBUT)
	elif m == "medical":
		q1 = _pick(Q_MED)
	elif m in ["KO", "TKO", "FIN"] and int(info.get("round", 2)) == 1 and float(info.get("secs", 999.0)) < 75.0:
		q1 = _pick(Q_FAST)
	elif m == "KO":
		q1 = _pick(Q_KO_BOX if st.boxed() else Q_KO)
	elif m == "TKO":
		q1 = _pick(Q_TKO_BOX if st.boxed() else Q_TKO)
	elif m == "FIN":
		q1 = _pick(Q_FIN)
	elif _split():
		q1 = _pick(Q_SPLIT)
	else:
		q1 = _pick(Q_DEC_BOX if st.boxed() else Q_DEC)
		if q1.contains("%s"):
			q1 = q1 % String(ROUND_WORDS.get(int(info.get("rounds", 3)), "cinco" if int(info.get("rounds", 3)) >= 5 else "três"))
	_push("r", _fmt(q1, i))
	var a1s: Dictionary = A1.get(voice, A1["humilde"])
	_push("f", _fmt(_pick(a1s.get(ctx, a1s["fin"])), i, opp.short_name()), "", "aplauso")
	var q2 := _pick(Q2)
	if ctx in ["belt", "keep"]:
		q2 = _pick(Q2_CHAMP)
	elif fights == 1:
		q2 = _pick(Q2_DEBUT)
	elif f.streak >= 3:
		q2 = _pick(Q2_STREAK) % f.streak
	_push("r", _fmt(q2, i), "q2")
	var a2 := ""
	var cheer := "aplauso"
	if voice == "provocador":
		var tgt := _callout(f, opp)
		a2 = _fmt(_pick(A2["provocador"]), i, tgt) if tgt != "" else _pick(A2["provocador_"])
		cheer = "uuuh"
	else:
		a2 = _fmt(_pick(A2.get(voice, A2["humilde"])), i)
	_push("f", a2, "a2", cheer)
	_push("f", "%s" % String(night["phrase"]), "fecho", "grito")


## Decisão dividida: algum juiz deu a luta para quem perdeu.
func _split() -> bool:
	var cards: Array = st.result_info.get("cards", [])
	var w := st._winner
	for c: Array in cards:
		if c.size() >= 3 and int(c[1 + (1 - w)]) > int(c[1 + w]):
			return true
	return false


## Quem o provocador chama no microfone: o campeão (estando entre os cinco) ou o de cima no ranking.
func _callout(f: Fighter, opp: Fighter) -> String:
	var w: GameWorld = st._wld
	if w == null:
		return ""
	var r := w.rank_of(f)
	if r == 0:
		return ""
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ != null and champ.id != opp.id and champ.id != f.id and r >= 1 and r <= 5:
		return champ.short_name()
	var lst: Array = w.rankings.get(f.division, [])
	if r >= 2 and r - 2 < lst.size():
		var up := w.fighter(int(lst[r - 2]))
		if up != null and up.id != opp.id:
			return up.short_name()
	return ""


## O jogador escolheu a fala do lutador dele no cartão da entrevista.
func user_said(i: int, text: String) -> void:
	if text == "" or _picked.has(i):
		return
	_picked[i] = text
	if i == side:
		# Ainda não respondeu a segunda pergunta: a escolha vira a resposta.
		for it: Dictionary in queue:
			if String(it["kind"]) == "a2":
				it["text"] = text
				it["dur"] = _dur(text)
				it["cheer"] = "uuuh" if text.contains("!") or text.contains("?") else "aplauso"
				return
		if String(cur.get("kind", "")) == "a2" or _a2_said.has(i):
			# Já passou: o repórter pergunta de novo e ele fala.
			_push("r", _fmt(_pick(Q_MORE), i), "extra")
			_push("f", text, "extra", "aplauso")
		return
	# Quem perdeu quis falar: o repórter vai até ele quando quem venceu terminar.
	queue.append({"who": "go", "side": i, "text": "", "dur": WALK_S + 0.2, "kind": "go", "cheer": ""})
	_push("r", _fmt(_pick(Q_LOSER), i, _fighter(i).short_name()), "loser")
	_push("f", text, "loser", "aplauso")


## Troca quem está com o microfone: quem fala fica, o outro volta para o canto dele.
func _go_to(i: int, first: bool = false) -> void:
	side = i
	since = 0.0
	_from = [(st.rigs[0] as Rig2D).px, (st.rigs[1] as Rig2D).px]
	x_from = rep.px
	x_to = clampf(_spot(i) + _facing(i) * GAP, -st.bounds + 1.0, st.bounds - 1.0)
	if not first:
		st._iv_cut = true


## Onde fica quem fala (o vencedor onde foi anunciado; quem perdeu, no canto dele).
func _spot(i: int) -> float:
	var c: float = st._ann_c
	if i == st._winner:
		return clampf(c + _sw * 1.9, -st.bounds + 1.2, st.bounds - 1.2)
	return clampf(c - _sw * LEAVE_X, -st.bounds + 3.6, st.bounds - 3.6)


## Para onde quem fala olha (para o repórter, que fica do lado de dentro).
func _facing(i: int) -> float:
	return -_sw if i == st._winner else _sw


func active() -> bool:
	return side >= 0


## A última fala já saiu do ar (o repórter segue no quadro até a tela trocar).
func over() -> bool:
	return side >= 0 and _entered and cur.is_empty() and queue.is_empty()


## Avança a entrevista: o repórter chega, cada fala espera a dela e a torcida responde.
func tick(dt: float) -> void:
	t += dt
	since += dt
	var walking := since < WALK_S
	if not walking:
		_entered = true
	if not cur.is_empty():
		lt += dt
		if lt >= float(cur["dur"]):
			cur = {}
	if cur.is_empty() and not walking and not queue.is_empty():
		cur = queue.pop_front()
		lt = 0.0
		var who := String(cur["who"])
		if who == "go":
			_go_to(int(cur["side"]))
			return
		var text := String(cur["text"])
		if text != "":
			var nm := rep_name.get_slice(" ", rep_name.get_slice_count(" ") - 1) if who == "r" else _fighter(side).short_name()
			st._say("%s: “%s”" % [nm, text], float(cur["dur"]))
		if String(cur["kind"]) == "a2":
			_a2_said[side] = true
		var ch := String(cur.get("cheer", ""))
		if ch != "":
			st._crowd_react(ch, -7.0 if ch != "grito" else -5.0)


## Os dois lutadores na entrevista: quem fala fica de frente para o repórter (fala com as mãos e
## solta a frase com o punho no alto); o outro volta para o canto dele.
func adjust(poses: Array, pxs: Array, dirs: Array) -> void:
	for i in 2:
		var p: Dictionary = poses[i]
		var r: Rig2D = st.rigs[i]
		if i == side:
			var k := smoothstep(0.0, LEAVE_S, since)
			pxs[i] = lerpf(float(_from[i]), _spot(i), k) if i != st._winner else _spot(i)
			dirs[i] = _facing(i)
			var q := st._relaxed(r)
			var talking := not cur.is_empty() and String(cur["who"]) == "f"
			if talking and String(cur["kind"]) == "fecho":
				var up := smoothstep(0.0, 0.25, lt)
				q.merge({"na_s": lerpf(20.0, 168.0, up), "na_e": 14.0, "head": -16.0 * up, "torso": -4.0 * up}, true)
			elif talking:
				q.merge({"na_s": 26.0 + 22.0 * absf(sin(lt * 2.6)), "na_e": 72.0 + 26.0 * sin(lt * 3.1), "head": -3.0 + 3.0 * sin(lt * 7.0),
					"torso": 2.0}, true)
			else:
				q.merge({"head": 3.0 + 1.5 * sin(t * 1.3), "torso": 3.0}, true)
			# Os dois de frente um para o outro, o peito meio aberto para a câmera, como na TV.
			q["tw"] = -14.0
			poses[i] = Rig2D.blend(p, q, smoothstep(0.0, 0.6, t))
		else:
			var home := -_sw if i != st._winner else _sw
			var tx := clampf(float(st._ann_c) + home * LEAVE_X * (1.0 if i != st._winner else 1.25), -st.bounds + 1.2, st.bounds - 1.2)
			var k2 := smoothstep(0.0, LEAVE_S, since)
			pxs[i] = lerpf(float(_from[i]), tx, k2)
			var moving := k2 > 0.0 and k2 < 0.999
			dirs[i] = home if moving else -home
			var q2 := st._relaxed(r)
			q2.merge({"head": 14.0 if i != st._winner else -2.0, "torso": 6.0, "na_s": 10.0 + 12.0 * sin(r.px * 2.2) * float(moving),
				"fa_s": -6.0 - 12.0 * sin(r.px * 2.2) * float(moving)}, true)
			poses[i] = Rig2D.blend(p, q2, smoothstep(0.0, 0.5, since))


## O repórter: anda do fundo até o lado de quem fala e segura o microfone (na boca quando pergunta,
## esticado para o lutador quando ele responde).
func animate(dt: float) -> void:
	var k := smoothstep(0.0, WALK_S, since)
	var was := rep.px
	rep.px = lerpf(x_from, x_to, k)
	depth = 1.0 if _entered else k
	var moving := absf(rep.px - was) > 0.0004
	var want := signf(rep.px - was) if moving else _facing(side) * -1.0
	if want != 0.0 and not is_equal_approx(want, rep.dir):
		rep.dir = want
		rep.pose = Rig2D.swap_sides(rep.pose)
		rep.reset_feet()
	var p := st._relaxed(rep)
	p["tw"] = -14.0
	var who := String(cur.get("who", ""))
	if moving:
		var sw := sin(rep.px * 2.3)
		p.merge({"torso": 6.0, "na_s": 10.0 + 14.0 * sw, "na_e": 20.0, "fa_s": 30.0, "fa_e": 70.0}, true)
	elif who == "r":
		p.merge({"fa_s": 76.0, "fa_e": 125.0, "na_s": 24.0 + 16.0 * absf(sin(lt * 2.4)), "na_e": 60.0 + 20.0 * sin(lt * 3.0), "torso": 2.0,
			"head": -2.0}, true)
	elif who == "f":
		# O braço aponta o microfone para a boca de quem fala (mais alto ou mais baixo que ele).
		p.merge({"fa_s": _aim_deg(), "fa_e": 22.0, "na_s": 8.0, "na_e": 18.0, "torso": 6.0, "head": 4.0}, true)
	else:
		p.merge({"fa_s": 40.0, "fa_e": 80.0, "torso": 3.0}, true)
	rep.pose = Rig2D.blend(rep.pose, p, 1.0 - exp(-10.0 * dt))
	rep.step_feet(dt)
	rep.blink = st._blink_at(rep)
	rep.talk = 0.84 * absf(sin(lt * 10.7)) if who == "r" and not moving else 0.0
	if not moving and who in ["r", "f"]:
		# A mão acompanha o interlocutor. O microfone se projeta além do punho.
		var listening := who == "f"
		var speaker: Rig2D = st.rigs[side] if listening else rep
		var offset := 1.12 if listening else 0.76
		var down := 0.52 if listening else 0.68
		SubScenes.apply_grab({"R":rep, "S":speaker}, ["R", "fa", "S", "head", offset, -down, -1.0],
			speaker.dir, smoothstep(0.0, 0.32, lt))


## Desenha o repórter (menor e mais alto enquanto vem do fundo) e o microfone com o cubo da casa.
func paint(ci: CanvasItem, ox: float, U: float, ground: float, xf: Transform2D) -> void:
	var d := smoothstep(0.0, 1.0, depth)
	var ur := U * lerpf(0.84, 0.97, d)
	var gy := ground - U * lerpf(0.62, 0.06, d)
	rep.view = xf
	rep.rim_light = Color(0, 0, 0, 0)
	var o := ox + rep.px * (U - ur)
	rep.draw(ci, o, gy, ur)
	var j := rep.joints(o, gy, ur)
	var wr: Vector2 = j["fa_wr"]
	var aim := Vector2(0.15 * rep.dir, -1.0).normalized()
	if String(cur.get("who", "")) == "r" and since >= WALK_S:
		aim = (Vector2(j.head) + Vector2(rep.dir * 0.32, 0.22) * ur - wr).normalized()
	if String(cur.get("who", "")) == "f" and since >= WALK_S:
		var fr: Rig2D = st.rigs[side]
		var fj := fr.joints(ox, ground, U)
		var mouth: Vector2 = (fj["head"] as Vector2) + Vector2(fr.dir * U * 0.22, U * 0.22)
		aim = (mouth - wr).normalized()
	microphone(ci, wr, aim, ur, st._org)


static func microphone(ci: CanvasItem, wr: Vector2, aim: Vector2, ur: float, accent: Color) -> void:
	var a := wr - aim * ur * 0.09
	var b := wr + aim * ur * 0.34
	ci.draw_line(a, b, Color("#3F424B"), maxf(2.0, ur * 0.085))
	# Cubo com a cor da casa e a cabeça do microfone (a grade clara em cima).
	var side_v := Vector2(-aim.y, aim.x) * ur * 0.085
	ci.draw_line(a + side_v * 0.26, b + side_v * 0.26, Color("#8B929F"), maxf(0.8, ur * 0.019))
	var c0 := wr + aim * ur * 0.17
	var c1 := wr + aim * ur * 0.3
	ci.draw_colored_polygon(PackedVector2Array([c0 - side_v, c0 + side_v, c1 + side_v, c1 - side_v]), accent)
	ci.draw_line(c0 + side_v * 0.2, c1 + side_v * 0.2, Color(1, 1, 1, 0.5), maxf(1.0, ur * 0.025))
	var head := wr + aim * ur * 0.4
	ci.draw_circle(head, ur * 0.1, Color("#15161B"))
	ci.draw_circle(head - Vector2(ur * 0.03, ur * 0.03), ur * 0.04, Color(1, 1, 1, 0.22))


## Ângulo do ombro do repórter para o microfone chegar na altura da boca de quem fala.
func _aim_deg() -> float:
	var rj := rep.joints(0.0, 0.0, 1.0)
	var fr: Rig2D = st.rigs[side]
	var fj := fr.joints(0.0, 0.0, 1.0)
	var sh: Vector2 = rj["sh"]
	var mouth: Vector2 = (fj["head"] as Vector2) + Vector2(fr.dir * 0.22, 0.22)
	var dx := maxf(0.5, absf(mouth.x - sh.x))
	return clampf(90.0 + rad_to_deg(atan2(sh.y - mouth.y, dx)), 55.0, 115.0)


## O que a câmera enquadra: quem fala e o repórter já no lugar (x mínimo, x máximo, topo em U,
## pela cabeça mais alta dos dois).
func frame() -> Array:
	var top := 0.0
	for r: Rig2D in [st.rigs[side], rep]:
		var j := r.joints(0.0, 0.0, 1.0)
		top = maxf(top, -(j["head"] as Vector2).y + 0.5 * float(j["U"]) + 0.4)
	var x := _spot(side)
	return [minf(x, x_to) - 0.6, maxf(x, x_to) + 0.6, top]


## Nome de quem está com o microfone (placa da entrevista).
func plate_name() -> String:
	return _fighter(side).display_name()
