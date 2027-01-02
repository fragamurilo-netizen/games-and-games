class_name FightStudy
extends RefCounted
## Leitura do vídeo pelo que foi medido de fato. Acervo fictício sem estatísticas,
## lutas anuladas e lutas da semana em curso não ensinam um padrão ao técnico.

const DefenseRead := preload("res://scripts/systems/defense_read.gd")
## Na luta jogada o canto avisa quando o rival já leu o atleta (`rival_mind.gd`).
const READ_TIP := {"jab": "Ele já espera o seu jab. Comece com outra coisa.", "reta": "Ele já espera a sua mão reta. Mude a primeira mão.",
	"curva": "Ele vê o seu gancho armar. Entre com o jab antes.", "perna": "Ele já espera o chute na perna. Mostre a mão primeiro.",
	"chute": "Ele já espera o seu chute. Esconda atrás do jab.", "derruba": "Ele já espera a queda. Entre atrás de um golpe.",
	"recua": "Você sai sempre para trás e ele já percebeu. Saia pelo lado.", "cobre": "Ele leu a sua guarda e está indo no corpo. Mexa a cabeça e devolva."}


static func tape(w: GameWorld, subject: Fighter, rival := -1) -> Dictionary:
	var sample := {"n":0, "seconds":0, "attempts":0, "landed":0, "shots":0, "td":0, "sub":0,
		"ctrl":0, "taken":0, "rematch":"", "style":""}
	if w == null:
		return sample
	for idx in range(subject.history.size() - 1, -1, -1):
		var h: Dictionary = subject.history[idx]
		var age := w.week - int(h.get("week", -999))
		if age > 104 or sample.n >= 4:
			break
		var row: Variant = h.get("st")
		if age <= 0 or h.get("res") == "SR" or h.get("method") == "SR" or not row is Array or row.size() < 8:
			continue
		var elapsed := 300 * maxi(0, int(h.get("round", 1)) - 1) + clampi(roundi(float(h.get("time", 0))), 0, 300)
		if elapsed <= 0:
			continue
		sample.n += 1
		sample.seconds += elapsed
		sample.landed += int(row[0])
		sample.attempts += int(row[1])
		sample.td += int(row[2])
		sample.shots += int(row[3])
		sample.sub += int(row[4])
		sample.ctrl += int(row[6])
		sample.taken += int(row[7])
		if rival >= 0 and int(h.get("opp", -1)) == rival and sample.rematch == "":
			sample.rematch = String(h.get("res", ""))
	if sample.seconds < 240 or (sample.n < 2 and sample.rematch == ""):
		return sample
	var minutes: float = sample.seconds / 60.0
	if sample.sub >= 3 and sample.sub / minutes >= 0.16:
		sample.style = "guarda"
	elif sample.td >= 2 and sample.ctrl / float(sample.seconds) >= 0.24:
		sample.style = "dominio"
	elif sample.shots >= 5 and sample.shots / minutes >= 0.42:
		sample.style = "entradas"
	elif sample.attempts >= 30 and sample.attempts / minutes >= 7.5:
		sample.style = "volume"
	elif sample.landed >= 14 and sample.landed >= sample.attempts * 0.48:
		sample.style = "precisao"
	elif sample.taken >= 24 and sample.taken > sample.landed * 1.25:
		sample.style = "exposto"
	return sample


## Onde os adversários conseguiram acertar o atleta em lutas já concluídas.
## O acervo guarda acertos por região, sem tentativas por região. Portanto
## não inferir taxa de defesa nem inventar os dados de uma luta antiga.
static func targets(w: GameWorld, subject: Fighter) -> Dictionary:
	var hits := Vector3i.ZERO
	var count := 0
	var seen := {}
	for idx in range(subject.history.size() - 1, -1, -1):
		var record: Dictionary = subject.history[idx]
		var age := w.week - int(record.get("week", -999))
		if age > 104 or count >= 4:
			break
		if age <= 0 or record.get("res") == "SR" or record.get("method") == "SR":
			continue
		var bout := w.bout(int(record.get("bout", -1)))
		if bout == null or seen.has(bout.id) or bout.status != "feita" or not bout.has(subject.id):
			continue
		if bout.week >= w.week or bout.result.get("method") == "SR" or bout.other(subject.id) != int(record.get("opp", -1)):
			continue
		var rows: Variant = bout.result.get("stats")
		if not rows is Array or rows.size() != 2:
			continue
		var offense: Variant = rows[1 if bout.a == subject.id else 0]
		if not offense is Dictionary or not offense.has_all(["head","body","legs"]):
			continue
		hits += Vector3i(int(offense.head), int(offense.body), int(offense.legs))
		seen[bout.id] = true
		count += 1
	var total := hits.x + hits.y + hits.z
	return {"hits":hits, "n":count, "total":total} if total > 0 else {}


static func summary(tape_data: Dictionary) -> String:
	var d := tape_data
	if d.n == 0:
		return ""
	var heading := I18n.t("Últimas %d lutas") % d.n if d.n > 1 else I18n.t("Última luta")
	if d.rematch == "V":
		heading = I18n.t("Venceu o confronto anterior") + " · " + heading.to_lower()
	elif d.rematch == "D":
		heading = I18n.t("Perdeu o confronto anterior") + " · " + heading.to_lower()
	var line: String
	match d.style:
		"guarda":
			line = I18n.t("%d tentativas de finalização") % d.sub
		"dominio":
			line = I18n.t("%d quedas e %d%% do tempo em controle") % [d.td, roundi(d.ctrl * 100.0 / d.seconds)]
		"entradas":
			line = I18n.t("%d quedas em %d tentativas") % [d.td, d.shots]
		"volume":
			line = I18n.t("%.1f golpes tentados por minuto") % (d.attempts * 60.0 / d.seconds)
		"precisao":
			line = I18n.t("acertou %d%% dos golpes") % roundi(d.landed * 100.0 / d.attempts)
		_:
			line = I18n.t("%d golpes acertados e %d sofridos") % [d.landed, d.taken]
	return heading + " · " + line.replace(".", ",")


## Um ajuste de comportamento, sem alterar os atributos. O lutador adapta
## o caminho à própria escola. Um especialista não troca de arte por causa da fita.
static func prepare(p: Dictionary, me: Fighter, report: Dictionary) -> void:
	var style := Styles.profile(me)
	var wrestler := Styles.mark(style, "chain") >= 0.6 or Styles.mark(style, "ride") >= 0.7
	var inside := Styles.mark(style, "plum") >= 0.6 or Styles.mark(style, "throws") >= 0.65
	match report.style:
		"guarda":
			p.por_cima = 2 if wrestler or me.a("por_cima") >= 70 else 3
			if not wrestler and me.a("maos") > me.a("queda"):
				p.jogo = 0
		"dominio", "entradas":
			p.combinacoes = mini(1, int(p.combinacoes))
			p.distancia = 2 if inside else (1 if wrestler else 0)
			if not inside and not wrestler:
				p.contra = 1
		"volume":
			if inside:
				p.distancia = 2
			elif wrestler:
				p.jogo = 2
			else:
				p.contra = 1
				p.alvo = 2
		"precisao":
			p.postura = 1
			p.combinacoes = 1
		"exposto":
			if me.a("cardio") >= 58 and p.jogo != 2:
				p.ritmo = 2


## A cada assalto o córner estima o resultado sem receber a papeleta. Rounds
## apertados admitem duas leituras. O técnico pode superestimar o próprio volume.
static func margin(a: Dictionary, b: Dictionary, quality: float) -> float:
	var volume: float = (a.sig_land - b.sig_land) * (0.15 - quality * 0.11)
	var attack: float = float(a.dmg - b.dmg) + 3.8 * (a.kd - b.kd) + 0.62 * (a.hurt - b.hurt)
	attack += 2.75 * (a.sub_lock - b.sub_lock) + 0.58 * (a.adv + a.rev - b.adv - b.rev)
	var control := clampf((a.ctrl - b.ctrl) * 0.009, -1.1, 1.1)
	var bias := (1.0 - quality) * minf(1.8, 0.065 * a.sig_att)
	return attack + volume + control * (1.2 - quality) + bias


## Lido apenas depois do sino. O mesmo conselho alimenta a simulação completa,
## a luta assistida e o botão opcional do jogador no intervalo.
static func review(e: FightEngine, i: int) -> Dictionary:
	var me: Fighter = e.f[i]
	var a: Dictionary = e.round_stats.back()[i]
	var b: Dictionary = e.round_stats.back()[1 - i]
	var st := float(e.s[i].st)
	var balance := int(e.corner_balance[i])
	var left := e.rounds - e.round_no
	var chase := left == 1 and balance > 0
	var p := FightPlan.adjust(e.plans[i], me, balance, st, left)
	var game: Dictionary = e.prof[i].traits
	var clincher := maxf(game.get("throws", 0.0), game.get("plum", 0.0)) >= 0.65
	var grappler := maxf(game.get("ride", 0.0), game.get("chain", 0.0)) > 0.55
	var response := ""
	var evidence := ""
	var habits: DefenseRead = null if e.weapons.is_empty() else e.weapons[i].habits
	if habits != null:
		habits.refresh(e.t)
	if st < 0.39 and not chase:
		evidence = "stamina"
		response = I18n.t("O ritmo cobrou. Encurte as séries e recupere o fôlego.")
		p.ritmo = 0
		p.combinacoes = 0
	elif b.ctrl >= 54 or b.td >= 2:
		evidence = "floor"
		if float(game.get("guard", 0.0)) >= 0.65 and me.a("finalizacao") >= 60 and b.sub_lock == 0:
			response = I18n.t("Ele passa tempo por cima. Trabalhe as finalizações da guarda.")
			p.por_baixo = 2
		else:
			response = I18n.t("Ele está controlando o chão. Corte as séries e priorize levantar.")
			p.por_baixo = 0
			p.combinacoes = 1
			p.distancia = 1 if clincher or grappler else 0
	elif a.td_att >= 3 and a.td == 0:
		evidence = "stuffed"
		if grappler or clincher:
			response = I18n.t("As entradas de longe travaram. Mude para o clinch.")
			p.distancia = 2
			p.jogo = 2
		else:
			response = I18n.t("Nenhuma queda entrou. Volte às mãos e varie os alvos.")
			p.jogo = 0
			p.distancia = 1
			p.alvo = 0
	elif e.minds[1 - i] != null and READ_TIP.has(e.minds[1 - i].obvious()):
		evidence = "read"
		response = I18n.t(READ_TIP[e.minds[1 - i].obvious()])
	elif habits != null and not habits.key.is_empty() and b.counters < 3 and not (chase and habits.key in ["shell","slip"]):
		evidence = habits.key
		response = "%s · %d/%d. %s" % [I18n.t(DefenseRead.LABEL[evidence]), habits.matches, habits.attempts, I18n.t(DefenseRead.TIP[evidence])]
		p.alvo = DefenseRead.TARGET[evidence]
		p.combinacoes = 1
		if evidence in ["check","slip"] and p.distancia == 0:
			p.distancia = 1
	elif b.counters >= 3 or (a.sig_att >= 15 and a.sig_land * 4 < a.sig_att):
		evidence = "counter" if b.counters >= 3 else "miss"
		response = I18n.t("Ele lê as sequências. Encurte a combinação e espere a resposta.")
		p.combinacoes = 1
		p.contra = 1
		p.postura = 1
	elif b.legs >= 4 and b.legs > a.legs:
		evidence = "legs"
		response = I18n.t("Os chutes baixos estão entrando. Diminua a distância.")
		p.distancia = 2 if clincher or grappler else 1
		p.combinacoes = 1
	elif a.ctrl > 65 and a.sub_lock == 0 and a.dmg <= b.dmg:
		evidence = "control"
		response = I18n.t("Só segurar não está rendendo. Produza mais por cima.")
		p.por_cima = 1 if me.a("finalizacao") > me.a("maos") else 0
	elif b.sig_land >= a.sig_land + 5 and (grappler or clincher):
		evidence = "trade"
		response = I18n.t("A troca favorece o rival. Leve a luta para perto.")
		p.distancia = 2
		p.jogo = 2 if grappler else 1
	elif a.body >= 4 and e.s[1 - i].st < 0.65:
		evidence = "body"
		response = I18n.t("Ele perdeu ritmo depois dos golpes no corpo. Insista nesse alvo.")
		p.alvo = 2
	elif chase:
		response = I18n.t("Precisamos buscar o resultado no último round.")
	elif st >= 0.65 and absf(e.corner_margin[i]) < 1.4:
		response = I18n.t("Round apertado. Aumente o volume sem se expor demais.")
		p.ritmo = 2
	if chase:
		p.ritmo = 2 if st > 0.42 else 1
		if a.ctrl >= 50 and grappler:
			p.por_cima = 1 if me.a("finalizacao") > me.a("maos") else 0
	var call := I18n.t("Luta aberta")
	if balance > 0:
		call = I18n.t("O corner vê desvantagem")
	elif balance < 0:
		call = I18n.t("O corner vê vantagem")
	return {"plan":p, "read":call, "tip":response, "evidence":evidence}


## O trecho vem do mesmo sinal que disparou a recomendação. Uma estimativa
## de placar, por exemplo, não vira um golpe inventado para explicar o plano.
static func examples(e: FightEngine, side: int, signal_key: String) -> Array[int]:
	var out: Array[int] = []
	if signal_key.is_empty():
		return out
	var samples := 0
	for j in range(e.beats.size()-1, -1, -1):
		var d: Dictionary = e.beats[j]
		if int(d.r) != e.round_no:
			break
		if d.side < 0:
			continue
		var mine := int(d.side) == side
		var strike: bool = d.type in ["golpe", "gnp"]
		var hit := bool(d.get("hit", false))
		var found := false
		if DefenseRead.LINE.has(signal_key):
			if not mine or d.type != "golpe" or d.pos != "solto" or d.get("ctr", false):
				continue
			samples += 1
			if samples > DefenseRead.WINDOW or e.t - float(d.t) > DefenseRead.AGE:
				break
			found = DefenseRead.response(d.get("z", ""), d.get("def", "")) == signal_key
		match signal_key:
			"floor": found = d.pos == "chao" and int(d.top) != side
			"stuffed": found = mine and d.type == "queda" and not d.get("ok", false)
			"counter": found = not mine and strike and hit and d.get("ctr", false)
			"miss": found = mine and strike and not hit
			"legs": found = not mine and hit and d.get("z") == "legs"
			"body": found = mine and hit and d.get("z") == "body"
			"control": found = d.pos == "chao" and int(d.top) == side
			"trade": found = not mine and hit and strike
			"stamina": found = mine and float(d.stamina[side]) < 0.4
		if found:
			if not out.is_empty() and absf(float(e.beats[out.back()].t)-float(d.t)) < 3.0:
				continue
			out.append(j)
			if out.size() == 3:
				break
	return out
