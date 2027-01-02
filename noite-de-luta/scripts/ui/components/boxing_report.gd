extends RefCounted
## Caderno do córner. A leitura durante a luta recebe só a produção dos dois
## atletas. As notas oficiais entram em cena depois do último gongo.
const BoxUI := preload("res://scripts/ui/screens/boxing_screen.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")
const TINT := [BoxUI.RED, BoxUI.BLUE]


static func line(c: VBoxContainer, left: String, title: String, right: String) -> void:
	var row := UIKit.hbox(8)
	row.add_child(BoxUI._text(left,"Small",BoxUI.RED))
	row.add_child(UIKit.colored(I18n.t(title),BoxUI.MUTED,"Meta"))
	row.add_child(BoxUI._text(right,"Small",BoxUI.BLUE,HORIZONTAL_ALIGNMENT_RIGHT))
	c.add_child(row)


static func accuracy(stats: Dictionary) -> String:
	return "%d%%" % roundi(100.0 * stats.landed / stats.thrown) if stats.thrown else "—"


## A próxima troca pode demorar. Conte os golpes até o sinal de recebimento
## e não atribua ao grito uma combinação que já estava em andamento.
static func instructions(data: Dictionary) -> Array:
	var notes := ["",""]
	for i in 2:
		var shout := Match.call_info(data.plans[i])
		if shout.is_empty():
			continue
		var hit := 0
		var tried := 0
		var heard := false
		for beat in data.beats:
			for voice in beat.get("calls",[]):
				if voice.side == i:
					heard = true
			if heard:
				break
			if beat.type == "golpe" and beat.side == i:
				tried += 1
				hit += int(beat.hit)
		var stats: Dictionary = data.stats[i]
		notes[i] = "%s • %s. " % [Fmt.elapsed(shout.at),I18n.t(shout.label)]
		if heard:
			notes[i] += I18n.t("Antes de ouvir, acertou %d/%d. Depois, %d/%d.") % [hit,tried,stats.landed-hit,stats.thrown-tried]
		else:
			notes[i] += I18n.t("O round terminou antes de uma nova troca.")
	return notes


## A mesma margem de três do técnico separa as vantagens das parciais
## indefinidas. Uma queda e um desconto em sentidos opostos se anulam.
static func edge(stats: Array) -> int:
	var a: Dictionary = stats[0]
	var b: Dictionary = stats[1]
	var balance := int(a.landed - b.landed) + int(a.clean - b.clean)
	var swing := int(a.kd - b.kd) + int(b.get("deductions",0)) - int(a.get("deductions",0))
	return swing + (signi(balance) if absi(balance) >= 3 else 0)


static func reading(c: VBoxContainer, history: Array, names: Array) -> void:
	var ahead := [0,0]
	var uncertain := 0
	for r in history:
		var value := edge(r.stats)
		if not value:
			uncertain += 1
		else:
			ahead[0 if value > 0 else 1] += 1
	BoxUI.ribbon(c,I18n.t("Leitura do canto"),I18n.t("Indefinidos   %d") % uncertain)
	line(c,"%s   %d" % [names[0],ahead[0]],"Rounds em vantagem","%d   %s" % [ahead[1],names[1]])
	var strip := UIKit.hbox(4)
	for r in history:
		var value := edge(r.stats)
		var color: Color = BoxUI.MUTED if not value else TINT[0 if value > 0 else 1]
		var col := UIKit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var round_label := BoxUI._text("R%d" % r.round,"Meta",color,HORIZONTAL_ALIGNMENT_CENTER)
		round_label.accessibility_name = "R%d  %s" % [r.round,I18n.t("Indefinido") if not value else names[0 if value > 0 else 1]]
		col.add_child(round_label)
		var mark := ColorRect.new()
		mark.color = color
		mark.custom_minimum_size.y = 5
		col.add_child(mark)
		strip.add_child(col)
	c.add_child(strip)


static func overview(c: VBoxContainer, data: Dictionary) -> void:
	var a: Dictionary = data.stats[0]
	var b: Dictionary = data.stats[1]
	line(c,"%d / %d" % [a.landed,a.thrown],"Socos certos","%d / %d" % [b.landed,b.thrown])
	line(c,accuracy(a),"Precisão",accuracy(b))
	line(c,str(a.clean),"Golpes limpos",str(b.clean))
	line(c,"%d / %d" % [a.jab_landed,a.jabs],"Jabs","%d / %d" % [b.jab_landed,b.jabs])
	line(c,str(a.body),"Tronco",str(b.body))
	line(c,str(a.kd),"Knockdowns",str(b.kd))


static func detail(c: VBoxContainer, data: Dictionary, panel: String, select: Callable) -> void:
	var a: Dictionary = data.stats[0]
	var b: Dictionary = data.stats[1]
	var pro := a.has("power_att")
	var rows := [["landed","Acertos","thrown"], ["jab_landed","Jabs","jabs"],
		["body","Tronco","body_thrown"], ["clean","Golpes limpos"], ["counters","Contragolpes"],
		["blocked","Na guarda"], ["kd","Knockdowns"]]
	if pro:
		c.add_child(UIKit.segment([["attack","Ataque"],["defense","Defesa"],["ring","Movimento"]],panel,select))
		match panel:
			"attack":
				rows = [["landed","Acertos","thrown"],["jab_hit","Jabs","jab_att"],
					["power_hit","Demais socos","power_att"],["body","Tronco","body_att"],
					["counter_hit","Contragolpes","counter_att"],["clean","Limpos"],["kd","Knockdowns"]]
			"defense":
				rows = [["block","Bloqueios"],["parry","Aparos"],["slip","Esquivas"],
					["clinches","Clinches"],["warnings","Advertências"],["deductions","Pontos perdidos"]]
			"ring":
				rows = [["lead_hit","Aberturas certas"],["bait","Fintas eficazes","feints"],
					["pivots","Pivôs"],["traps","Cercos"],["ropes","Nas cordas (s)"],["rush","Reações ao plano"]]
	for row in rows:
		var key: String = row[0]
		var left := str(a[key])
		var right := str(b[key])
		if row.size() == 3:
			left += " / " + str(a[row[2]])
			right += " / " + str(b[row[2]])
		line(c,left,row[1],right)
		var bars := UIKit.hbox(6)
		var top := maxf(1, maxf(a[key], b[key]))
		for side in 2:
			var meter := UIKit.bar(data.stats[side][key],top,TINT[side],5)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if side == 0:
				meter.fill_mode = ProgressBar.FILL_END_TO_BEGIN
			bars.add_child(meter)
		c.add_child(bars)
	if panel == "attack":
		line(c,accuracy(a),"Precisão",accuracy(b))
	if panel == "ring":
		line(c,"%.1f%%" % (a.gas_cost / 10.0),"Gasto nas ações","%.1f%%" % (b.gas_cost / 10.0))
		BoxUI._note(c,I18n.t("O tempo nas cordas é aproximado. Reações contam trocas em que o atleta seguiu a condição escolhida."))
	if not pro:
		for key in ["warnings","deductions"]:
			if a.get(key,0) or b.get(key,0):
				line(c,str(a[key]),"Advertências" if key == "warnings" else "Pontos perdidos",str(b[key]))
	line(c,"%.0f%%" % (data.stamina[0]*100),"Fôlego","%.0f%%" % (data.stamina[1]*100))
	line(c,"%.0f%%" % (data.damage[0]*100),"Desgaste","%.0f%%" % (data.damage[1]*100))


static func _votes(cards: Array) -> Array:
	var votes := [0,0,0]
	for pair in cards:
		votes[2 if pair[0] == pair[1] else (0 if pair[0] > pair[1] else 1)] += 1
	return votes


static func outcome(result: Dictionary, beats: Array, names: Array) -> String:
	if result.method == "KO":
		for beat in beats:
			if beat.type == "fim" and beat.has("k"):
				var punch := String(FightEngine.STRIKE_NAMES.get(beat.k,I18n.t("um soco")))
				return I18n.t("%s derrubou %s com %s. A contagem chegou a dez.") % [names[result.winner],names[1-result.winner],punch]
		return I18n.t("O adversário não se levantou antes da contagem de dez.")
	if result.method == "TKO":
		if result.get("medical",false):
			for beat in beats:
				if beat.type == "medico" and beat.get("stop",false):
					if beat.get("kind","") == "cabeca":
						return I18n.t("O médico interrompeu porque os olhos não acompanhavam a luz.")
					return I18n.t("O médico interrompeu por inchaço no olho.") if beat.get("eye",false) else I18n.t("O médico interrompeu por sangramento.")
			return I18n.t("O médico pediu a interrupção.")
		return I18n.t("%s acertou uma série sem resposta. O árbitro interrompeu a luta.") % names[result.winner]
	var votes := _votes(result.cards)
	if votes[2] == 3:
		return I18n.t("Os três jurados viram empate.")
	if result.winner < 0:
		if votes[2] == 2:
			return I18n.t("Dois jurados viram empate e um deu a vitória a %s.") % names[0 if votes[0] else 1]
		return I18n.t("Cada atleta recebeu um voto. O terceiro jurado viu empate.")
	if votes[result.winner] == 3:
		return I18n.t("Os três jurados deram a vitória a %s.") % names[result.winner]
	if votes[2]:
		return I18n.t("Dois jurados escolheram %s e um viu empate.") % names[result.winner]
	return I18n.t("Dois jurados escolheram %s e um escolheu %s.") % [names[result.winner], names[1-result.winner]]


## Compara os períodos pelos fatos observáveis. A leitura também serve para
## uma luta interrompida, na qual a última parcial não recebe pontuação.
static func story(history: Array, names: Array) -> String:
	var most := -1
	var pivot: Dictionary
	var last := 0
	var turn := 0
	var side := 0
	var drop: Dictionary = {}
	for r in history:
		var a: Dictionary = r.stats[0]
		var b: Dictionary = r.stats[1]
		var volume := int(a.landed - b.landed)
		var diff := absi(volume)
		if a.kd != b.kd:
			drop = r
		if diff > most:
			pivot = r
			most = diff
		var leader := signi(edge(r.stats))
		if leader and last and leader != last:
			turn = r.round
			side = 0 if leader > 0 else 1
		if leader:
			last = leader
	if not drop.is_empty():
		var i := 0 if drop.stats[0].kd > drop.stats[1].kd else 1
		if drop.cards[0] == [0,0]:
			return I18n.t("R%d • %s mandou %s à lona no round da interrupção.") % [drop.round,names[i],names[1-i]]
		var votes := _votes(drop.cards)
		var note := I18n.t("R%d • %s levou a melhor nas quedas (%d a %d).") % [drop.round,names[i],drop.stats[i].kd,drop.stats[1-i].kd]
		if votes[i] == 3:
			note += " " + I18n.t("Os três jurados deram o round a %s.") % names[i]
		return note
	if turn:
		var row: Dictionary = history[turn-1]
		return I18n.t("A leitura do canto mudou de lado no R%d. %s conectou %d golpes, %d deles limpos.") % [turn,names[side],row.stats[side].landed,row.stats[side].clean]
	var s: Dictionary = pivot.stats[0]
	var d: Dictionary = pivot.stats[1]
	if s.landed == d.landed:
		return I18n.t("Os dois igualaram o número de acertos em cada round.")
	return I18n.t("Maior diferença no R%d. %s acertou %d golpes contra %d.") % [pivot.round,names[0 if s.landed > d.landed else 1],maxi(s.landed,d.landed),mini(s.landed,d.landed)]


static func _cell(title: String, tint := BoxUI.MUTED, style := "Meta") -> Label:
	return BoxUI._text(title,style,tint,HORIZONTAL_ALIGNMENT_CENTER)


static func _head(c: VBoxContainer, titles: Array) -> void:
	var row := UIKit.hbox(4)
	for title in titles:
		row.add_child(_cell(I18n.t(title).to_upper()))
	c.add_child(row)
	c.add_child(UIKit.separator())


static func evolution(c: VBoxContainer, history: Array, names: Array) -> void:
	BoxUI._note(c,story(history,names),Color.WHITE)
	line(c,names[0],"Por round",names[1])
	_head(c,["Round","Acertos","Limpos","Quedas","Fôlego"])
	for r in history:
		var row := UIKit.hbox(4)
		row.add_child(_cell("R%d" % r.round,BoxUI.GOLD))
		for key in ["landed","clean","kd","stamina"]:
			var a := roundi(100 * r.stamina[0]) if key == "stamina" else int(r.stats[0][key])
			var b := roundi(100 * r.stamina[1]) if key == "stamina" else int(r.stats[1][key])
			var color: Color = Color.WHITE if a == b else TINT[0 if a > b else 1]
			var value := "%d–%d" % [a,b] if key != "stamina" else "%d–%d%%" % [a,b]
			row.add_child(_cell(value,color,"Small"))
		c.add_child(row)


## Recomenda um exercício do camp pela ação observada, sem alterar o
## treinamento da próxima luta nem presumir quem será o adversário.
static func training(c: VBoxContainer, result: Dictionary) -> void:
	var a: Dictionary = result.stats[0]
	var b: Dictionary = result.stats[1]
	var drill := "jab"
	var note := I18n.t("Você acertou %d de %d jabs. Dobre o primeiro golpe e saia em pivô antes da resposta.") % [a.jab_landed,a.jabs]
	if b.kd > 0:
		drill = "counter"
		note = I18n.t("O rival levou você à lona. Treine a guarda alta e o passo lateral para interromper as séries.")
	elif b.counters >= 3 and b.counters*4 >= b.landed:
		drill = "counter"
		note = I18n.t("O rival acertou %d contragolpes. Ensaie a defesa depois da primeira mão.") % b.counters
	elif a.get("ropes",0) >= result.round * 20:
		note = I18n.t("Você passou cerca de %d s nas cordas. Faça o jab abrir espaço e gire para o centro.") % a.ropes
	elif b.body >= 4 and b.body * 3 >= b.landed:
		drill = "inside"
		note = I18n.t("Dos %d golpes que entraram, %d foram no corpo. Feche os cotovelos e devolva por cima na curta.") % [b.landed,b.body]
	elif a.body >= 4 and a.body * 3 >= a.landed:
		drill = "inside"
		note = I18n.t("Você acertou %d golpes no tronco. Aproveite a abertura para alternar corpo e cabeça.") % a.body
	elif a.counters > b.counters and a.counters >= 4:
		drill = "counter"
		note = I18n.t("Você venceu nos contragolpes por %d a %d. Treine a finta de entrada para provocar outra reação.") % [a.counters,b.counters]
	BoxUI.ribbon(c,I18n.t("Próximo treino"),I18n.t(Camp.DRILLS[drill]))
	BoxUI._note(c,note)


static func scorecards(c: VBoxContainer, history: Array, result: Dictionary, judges: Array, ref_name: String) -> void:
	var scored := 0
	var split := PackedStringArray()
	var margins := PackedStringArray()
	for r in history:
		if r.cards[0] == [0,0]:
			continue
		scored += 1
		if _votes(r.cards).max() < 3:
			split.append("R%d" % r.round)
		elif r.cards[0] != r.cards[1] or r.cards[1] != r.cards[2]:
			margins.append("R%d" % r.round)
	if scored == 0:
		BoxUI._note(c,I18n.t("A luta foi interrompida no primeiro round. Nenhum round foi pontuado."))
		return
	if scored < history.size():
		BoxUI._note(c,I18n.t("Placar parcial. O round da interrupção ficou sem nota."),BoxUI.GOLD)
	if not split.is_empty():
		BoxUI._note(c,I18n.t("Sem consenso entre os jurados em %s.") % ", ".join(split),BoxUI.GOLD)
	else:
		BoxUI._note(c,I18n.t("Os jurados concordaram sobre o vencedor de cada round pontuado."))
	_head(c,["Round","Jurado 1","Jurado 2","Jurado 3"])
	for n in scored + 1:
		var total := n == scored
		if total:
			c.add_child(UIKit.separator())
		var row := UIKit.hbox(4)
		row.add_child(_cell(I18n.t("TOTAL") if total else "R%d" % (n+1),BoxUI.GOLD))
		var cards: Array = result.cards if total else history[n].cards
		for pair in cards:
			var color: Color = Color.WHITE if pair[0] == pair[1] else TINT[0 if pair[0] > pair[1] else 1]
			row.add_child(_cell("%d–%d" % pair,color,"Small"))
		c.add_child(row)
	for i in judges.size():
		BoxUI.ribbon(c,I18n.t("Jurado %d") % (i+1),I18n.t(judges[i]))
	if not ref_name.is_empty():
		BoxUI.ribbon(c,I18n.t("Árbitro"),I18n.t(ref_name))
	if not margins.is_empty():
		BoxUI._note(c,I18n.t("Os jurados concordaram sobre quem venceu, mas deram margens diferentes em %s.") % ", ".join(margins))
