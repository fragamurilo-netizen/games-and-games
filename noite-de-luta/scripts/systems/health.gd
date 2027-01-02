class_name Health
extends RefCounted
## Saúde dos atletas: lesões com parte do corpo e tratamento, sequelas, recaída, protocolo de
## concussão, suspensão médica da comissão e o descanso depois de cada luta.
##
## - **Lesão** (`Fighter.injury`): {name, weeks, part, key, tr (tratamento), rel, seq, w0}. As
##   pequenas (corte, nariz, tornozelo torcido, distensão) só esperam o tempo. As sérias pedem um
##   tratamento: cirurgia (fica mais tempo fora, quase não volta a doer), tratamento conservador
##   (o meio-termo) ou infiltração e volta rápida (volta logo, mas recai e deixa sequela mais
##   vezes). Na equipe do jogador isso vira uma decisão com prazo (ver Decisions); as academias
##   da CPU escolhem pelo jeito do lutador.
## - **Sequela** (`Fighter.sequelae`): o que a lesão deixou para sempre (atributos que caem um
##   pouco). Sorteada quando a lesão sara, pela chance do tratamento, pela idade e pelo
##   fisioterapeuta.
## - **Recaída** (`Fighter.relapse`): seis meses depois de voltar, a mesma parte pode doer de novo.
## - **Concussão** (`Fighter.ko_log`): cada nocaute sofrido entra na conta. Dois em um ano e meio:
##   o médico pede para parar mais do que a comissão manda (decisão). Três: a comissão afasta por
##   seis meses. Nocaute sofrido com o risco em aberto deixa sequela no queixo.
## - **Descanso** (`Fighter.rest_until`): depois de cada luta, a semana a partir da qual ele pode
##   lutar de novo. Sai da luta que ele fez: tempo no octógono, dano, cinco rounds, idade e a
##   estrutura de recuperação. Vitória rápida e limpa volta em quatro semanas; guerra de cinco
##   rounds, em quatro meses. A suspensão médica da comissão (`Fighter.suspension`) vale por cima.
##
## Sorteios: tudo aqui usa geradores próprios (semente do mundo, semana e lutador), para não mexer
## no sorteio do resto do mundo.

## Partes do corpo: o que a sequela tira (atributo → pontos) e como ela é contada.
const PARTS := {
	"rosto": {"name": "Rosto", "seq": {"queixo": -1.0, "defesa": -1.0}, "seq_t": "o rosto abre mais fácil"},
	"mao": {"name": "Mão", "seq": {"potencia": -3.0, "maos": -1.0}, "seq_t": "a mão não aguenta bater como antes"},
	"costela": {"name": "Costela", "seq": {"cardio": -2.0, "clinch": -1.0}, "seq_t": "o fôlego no clinch caiu"},
	"ombro": {"name": "Ombro", "seq": {"queda": -2.0, "clinch": -2.0, "forca": -1.0}, "seq_t": "perdeu força nas quedas e no clinch"},
	"joelho": {"name": "Joelho", "seq": {"velocidade": -2.0, "movimentacao": -3.0, "chutes": -1.0}, "seq_t": "perdeu explosão e mobilidade"},
	"tornozelo": {"name": "Tornozelo", "seq": {"movimentacao": -2.0, "chutes": -2.0}, "seq_t": "a base ficou menos firme"},
	"coluna": {"name": "Coluna", "seq": {"forca": -2.0, "queda": -1.0, "por_baixo": -1.0}, "seq_t": "as costas cobram nas quedas e no chão"},
	"musculo": {"name": "Músculo", "seq": {"velocidade": -1.0}, "seq_t": "a perna não explode como antes"},
	"cabeca": {"name": "Concussões", "seq": {"queixo": -3.0}, "seq_t": "o queixo ficou mais fraco"},
}
## Lesões: [nome, parte, semanas mín., semanas máx., gravidade]. Gravidade 0 só espera o tempo;
## 1 pede tratamento (três opções); 2 é de cirurgia (a outra opção é conservador, com risco alto).
const INJURIES := {
	"corte": ["Corte no supercílio", "rosto", 2, 4, 0],
	"nariz": ["Nariz quebrado", "rosto", 3, 6, 0],
	"orbita": ["Fratura na órbita", "rosto", 8, 12, 1],
	"mao": ["Mão fraturada", "mao", 6, 10, 1],
	"mao_leve": ["Mão machucada", "mao", 2, 5, 0],
	"joelho_leve": ["Joelho torcido", "joelho", 3, 7, 0],
	"costela": ["Costela trincada", "costela", 4, 8, 1],
	"ombro": ["Lesão no ombro", "ombro", 6, 14, 1],
	"joelho": ["Lesão no joelho", "joelho", 8, 20, 1],
	"lca": ["Ligamento do joelho rompido", "joelho", 30, 40, 2],
	"tornozelo": ["Tornozelo torcido", "tornozelo", 2, 5, 0],
	"distensao": ["Distensão muscular", "musculo", 1, 3, 0],
	"hernia": ["Hérnia de disco", "coluna", 8, 16, 1],
	"desidratacao": ["Desidratação", "musculo", 1, 2, 0],
	"infeccao": ["Infecção de pele", "musculo", 2, 4, 0],
}
## Tratamentos: semanas (fator sobre a previsão), chance de recaída e de sequela, custo e moral.
const TREATS := {
	"cirurgia": {"name": "Cirurgia", "k": 1.7, "rel": 0.05, "seq": 0.08, "cost": 18000.0, "mor": -2.0},
	"conservador": {"name": "Tratamento conservador", "k": 1.0, "rel": 0.18, "seq": 0.14, "cost": 3000.0, "mor": 0.0},
	"infiltracao": {"name": "Infiltração e volta rápida", "k": 0.45, "rel": 0.4, "seq": 0.26, "cost": 2500.0, "mor": 2.0},
}
## Janela da recaída depois de voltar (semanas).
const RELAPSE_WEEKS := 26
## Janela da conta de nocautes (semanas) e quanto tempo o risco de sequela fica em aberto.
const KO_WINDOW := 78
const CONC_RISK_WEEKS := 52
## Afastamentos do protocolo de concussão (semanas).
const DOCTOR_BREAK := 17
const COMMISSION_BREAK := 26
## O que cada luta gasta do queixo, vezes o dano que a cabeça levou: o mesmo passo da estrada que o atleta já traz quando o
## mundo começa (0,05 por luta). Em 9.698 lutas do UFC a quilometragem sozinha não deixa ninguém mais fácil de nocautear;
## o que pesa é a idade e cada nocaute sofrido (docs/COMPORTAMENTO_REAL.md).
const WEAR_FIGHT := 0.05
const WEAR_KO := 0.3
## Quanto de queixo vale cada nocaute sofrido acima do comum para o tanto de lutas dele (um em cada oito), e cada ano depois
## dos 30. Sai da mesma conta: quem já caiu cinco vezes perde por nocaute em 34 de cada 100 lutas; quem nunca caiu, em 9.
const ROAD_KO := 7.4
const ROAD_SHARE := 0.12
const ROAD_YEAR := 0.45
const ROAD_MAX := 20.0


static func _rng(w: GameWorld, f: Fighter, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, f.id, salt])
	return r


static func part_name(part: String) -> String:
	return String((PARTS.get(part, {}) as Dictionary).get("name", part))


static func treat_name(key: String) -> String:
	return String((TREATS.get(key, {}) as Dictionary).get("name", key))


## A lesão pelo nome antigo (saves e chamadas de antes): devolve a chave do catálogo.
static func key_of(name: String) -> String:
	for k: String in INJURIES:
		if String((INJURIES[k] as Array)[0]) == name:
			return k
	return "distensao"


## Gravidade da lesão atual (0 leve, 1 séria, 2 grave).
static func severity(inj: Dictionary) -> int:
	if inj.is_empty():
		return -1
	var k := String(inj.get("key", key_of(String(inj.get("name", "")))))
	return int((INJURIES.get(k, INJURIES["distensao"]) as Array)[4])


static func weeks_text(n: int) -> String:
	return Fmt.plural(maxi(1, n), "semana", "semanas")


# --- Lesões -----------------------------------------------------------------------------------

## Machuca o lutador. `weeks` < 0 sorteia pela tabela. Cancela a luta marcada que não dá tempo
## (ou abre o imprevisto da noite no papel de presidente), avisa e, na equipe do jogador, pede o
## tratamento quando a lesão é séria.
static func injure(w: GameWorld, f: Fighter, key: String, where: String, weeks: int = -1, relapse: bool = false) -> void:
	if f == null or f.retired:
		return
	var inj: Array = INJURIES.get(key, INJURIES["distensao"])
	var r := _rng(w, f, "lesao:" + key)
	var wk := weeks if weeks > 0 else r.randi_range(int(inj[2]), int(inj[3]))
	var sev := int(inj[4])
	f.injury = {"name": String(inj[0]), "weeks": wk, "part": String(inj[1]), "key": key, "w0": w.week}
	f.condition = minf(f.condition, 70.0)
	_log_injury(f, w.week, String(inj[0]), wk)
	Morale.bump(w, f, -4.0 if not relapse else -6.0, "Lesão %s" % where)
	var b := w.bout(f.bout_id)
	var ev := w.event(b.event_id) if b != null else null
	var lost_bout := b != null and b.status == "marcada" and b.week - w.week < wk + 1
	if lost_bout and w.is_president() and ev != null and ev.tier == 2 and not ev.closed:
		if not FightWeek.has_incident(w, b.id):
			FightWeek.injury(w, b, f, String(inj[0]), where)
	elif lost_bout:
		Career.cancel_bout(w, b, "%s se machucou %s (%s)" % [f.display_name(), where, String(inj[0]).to_lower()], f.id)
	elif w.is_user_fighter(f) and relapse:
		w.add_news("equipe", "Recaída: %s volta a se machucar (%s)." % [f.display_name(), String(inj[0]).to_lower()], [f.id], true)
	elif w.is_user_fighter(f):
		w.add_news("equipe", "%s se machucou %s: %s, %s fora." % [f.display_name(), where, String(inj[0]).to_lower(), weeks_text(wk)], [f.id], true)
	if sev <= 0:
		f.injury["tr"] = "conservador"
		f.injury["rel"] = 0.04
		f.injury["seq"] = 0.0 if String(inj[1]) != "rosto" else 0.03
		return
	if w.is_user_fighter(f) and not w.is_president():
		_ask_treatment(w, f, relapse)
	else:
		_set_treatment(w, f, _cpu_treatment(w, f), false)


## Opções de tratamento da lesão em curso: [[chave, semanas, recaída, sequela, custo], ...].
static func options(w: GameWorld, f: Fighter) -> Array:
	var inj := f.injury
	if inj.is_empty():
		return []
	var key := String(inj.get("key", key_of(String(inj.get("name", "")))))
	var sev := int((INJURIES.get(key, [0, 0, 0, 0, 1]) as Array)[4])
	var base := int(inj.get("base", inj.get("weeks", 4)))
	var keys: Array = ["cirurgia", "conservador"] if sev >= 2 else ["cirurgia", "conservador", "infiltracao"]
	var age := w.age_of(f)
	var out: Array = []
	for k: String in keys:
		var t: Dictionary = TREATS[k]
		var kw := float(t["k"])
		var rel := float(t["rel"])
		var seq := float(t["seq"])
		if sev >= 2:
			# Ligamento rompido: a previsão já é a da cirurgia; sem operar volta antes, mas mal.
			kw = 1.0 if k == "cirurgia" else 0.6
			rel = 0.06 if k == "cirurgia" else 0.45
			seq = 0.15 if k == "cirurgia" else 0.4
		seq *= 1.0 + maxf(0.0, age - 30.0) * 0.06
		var weeks := maxi(1, int(round(base * kw)))
		out.append([k, weeks, snappedf(clampf(rel, 0.0, 0.9), 0.01), snappedf(clampf(seq, 0.0, 0.9), 0.01), float(t["cost"])])
	return out


static func _ask_treatment(w: GameWorld, f: Fighter, relapse: bool) -> void:
	f.injury["base"] = int(f.injury["weeks"])
	var opts: Array = []
	var def := 1
	var i := 0
	for o: Array in options(w, f):
		var detail := "Volta em cerca de %s. Risco de sequela ~%d%%, de recaída ~%d%%." % [weeks_text(int(o[1])), int(round(float(o[3]) * 100.0)), int(round(float(o[2]) * 100.0))]
		var cost := _cost_for(w, f, float(o[4]))
		if cost > 0.0:
			detail += " " + "Custa %s." % Fmt.money(cost)
		else:
			detail += " " + "O seguro da organização paga."
		opts.append([treat_name(String(o[0])), detail, String(o[0])])
		if String(o[0]) == "cirurgia" and int((INJURIES.get(String(f.injury.get("key", "")), [0, 0, 0, 0, 1]) as Array)[4]) >= 2:
			def = i
		i += 1
	var text := "%s: %s, previsão de %s fora. O tratamento decide quanto tempo fica parado e o que fica para depois." % [f.short_name(), String(f.injury["name"]).to_lower(), weeks_text(int(f.injury["weeks"]))]
	if relapse:
		text = "%s %s" % ["Recaída: %s volta a se machucar (%s)." % [f.short_name(), String(f.injury["name"]).to_lower()], text]
	Decisions.add(w, "trat", f.id, "Tratamento de %s" % f.short_name(), text, opts, def, w.week + 1, {"base": int(f.injury["weeks"])})
	# Até a resposta, conta a previsão do tratamento padrão.
	f.injury["tr"] = ""


## O que o tratamento custa para a academia (o seguro da organização de contrato cobre).
static func _cost_for(w: GameWorld, f: Fighter, cost: float) -> float:
	if PromoDeal.insured(w, f):
		return 0.0
	return cost


static func apply_treatment(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null or f.injury.is_empty():
		return ""
	var opts: Array = d.get("o", [])
	var key := String((opts[i] as Array)[2]) if i < opts.size() and (opts[i] as Array).size() > 2 else "conservador"
	return _set_treatment(w, f, key, true)


static func _set_treatment(w: GameWorld, f: Fighter, key: String, announce: bool) -> String:
	if not f.injury.has("base"):
		f.injury["base"] = int(f.injury.get("weeks", 4))
	var chosen: Array = []
	for o: Array in options(w, f):
		if String(o[0]) == key:
			chosen = o
	if chosen.is_empty():
		return ""
	var elapsed := maxi(0, w.week - int(f.injury.get("w0", w.week)))
	var weeks := maxi(1, int(chosen[1]) - elapsed)
	var physio := 30.0
	var team := w.team(f.team_id)
	if team != null:
		physio = team.staff_quality("fisio")
	f.injury["weeks"] = weeks
	f.injury["tr"] = key
	f.injury["rel"] = float(chosen[2]) * (1.15 - physio / 250.0)
	f.injury["seq"] = float(chosen[3]) * (1.15 - physio / 250.0)
	var t: Dictionary = TREATS[key]
	if float(t["mor"]) != 0.0:
		Morale.bump(w, f, float(t["mor"]), "Tratamento da lesão")
	var cost := _cost_for(w, f, float(chosen[4]))
	if team != null and team.is_user and cost > 0.0:
		team.add_money(w.week, "Tratamento de %s" % f.short_name(), -cost)
	var txt := ""
	if key == "cirurgia":
		txt = "%s passa por cirurgia (%s) e fica fora por %s." % [f.display_name(), String(f.injury["name"]).to_lower(), weeks_text(weeks)]
	else:
		txt = "%s faz %s (%s) e fica fora por %s." % [f.display_name(), treat_name(key).to_lower(), String(f.injury["name"]).to_lower(), weeks_text(weeks)]
	if announce and (w.is_user_fighter(f) or w.is_followed(f)):
		w.add_news("equipe", txt, [f.id], w.is_user_fighter(f))
	# O livro de lesões guarda o tratamento escolhido.
	if not f.inj_log.is_empty():
		var last: Array = f.inj_log.back()
		if last.size() >= 3 and String(last[1]) == String(f.injury["name"]):
			if last.size() < 4:
				last.append(key)
			else:
				last[3] = key
			last[2] = weeks + elapsed
	# O campeão que vai ficar muito tempo fora abre o interino (ver Titles).
	return txt


## Academia da CPU: o atleta jovem e ousado arrisca a volta rápida; o veterano opera.
static func _cpu_treatment(w: GameWorld, f: Fighter) -> String:
	var key := String(f.injury.get("key", ""))
	var sev := int((INJURIES.get(key, [0, 0, 0, 0, 1]) as Array)[4])
	if sev >= 2:
		return "cirurgia"
	var r := _rng(w, f, "tratamento")
	var bold := float(Persona.profile(f).get("boldness", 0.5))
	var age := w.age_of(f)
	var b := w.bout(f.bout_id)
	var soon := b != null and b.status == "marcada"
	if (soon or bold > 0.62) and r.randf() < 0.45:
		return "infiltracao"
	if age >= 31 and r.randf() < 0.5:
		return "cirurgia"
	return "conservador"


static func _log_injury(f: Fighter, week: int, name: String, weeks: int) -> void:
	f.inj_log.append([week, name, weeks])
	if f.inj_log.size() > 14:
		f.inj_log = f.inj_log.slice(f.inj_log.size() - 14)


## Semana a semana (no lugar da recuperação antiga): a lesão anda, sara (com a sequela, se
## sair), a janela de recaída corre e a suspensão médica desconta.
static func recover(w: GameWorld, f: Fighter, team: Team) -> void:
	if f.suspension > 0:
		f.suspension -= 1
	if not f.injury.is_empty():
		var physio := team.staff_quality("fisio") if team != null else 30.0
		var wk := int(f.injury["weeks"]) - 1
		# Antes de escolher o tratamento a contagem não anda (a equipe espera o médico).
		if String(f.injury.get("tr", "x")) == "":
			wk += 1
		elif _rng(w, f, "fisio").randf() < physio / 250.0 + Facilities.heal_chance(team):
			wk -= 1
		if wk <= 0:
			_healed(w, f, team)
		else:
			f.injury["weeks"] = wk
		return
	if not f.relapse.is_empty():
		if w.week > int(f.relapse.get("until", 0)):
			f.relapse = {}
		else:
			# Recaída: a mesma parte volta a doer, mais no treino pesado e logo depois de voltar.
			var intensity := int(f.training.get("intensity", 1)) if w.is_user_fighter(f) else 1
			var p: float = float(f.relapse.get("p", 0.1)) / float(RELAPSE_WEEKS) * float([0.5, 1.0, 1.7][clampi(intensity, 0, 2)])
			if _rng(w, f, "recaida").randf() < p:
				var part := String(f.relapse.get("part", ""))
				f.relapse = {}
				injure(w, f, _key_for_part(part), "de novo, na volta", -1, true)


static func _key_for_part(part: String) -> String:
	for k: String in INJURIES:
		if String((INJURIES[k] as Array)[1]) == part and int((INJURIES[k] as Array)[4]) >= 1:
			return k
	for k: String in INJURIES:
		if String((INJURIES[k] as Array)[1]) == part:
			return k
	return "distensao"


static func _healed(w: GameWorld, f: Fighter, team: Team) -> void:
	var inj := f.injury
	f.injury = {}
	var part := String(inj.get("part", ""))
	if part == "":
		part = String((INJURIES[key_of(String(inj.get("name", "")))] as Array)[1])
	var r := _rng(w, f, "sequela")
	var seq := float(inj.get("seq", 0.0))
	if seq > 0.0 and r.randf() < seq:
		add_sequel(w, f, part)
	elif w.is_user_fighter(f):
		w.add_news("equipe", "%s já se recuperou." % f.display_name(), [f.id])
	var rel := float(inj.get("rel", 0.0))
	if rel > 0.02:
		f.relapse = {"part": part, "until": w.week + RELAPSE_WEEKS, "p": snappedf(rel, 0.01)}


## A sequela: os atributos da parte caem um pouco, para sempre (o treino recupera devagar).
static func add_sequel(w: GameWorld, f: Fighter, part: String) -> void:
	var info: Dictionary = PARTS.get(part, PARTS["musculo"])
	for k: String in (info.get("seq", {}) as Dictionary):
		var before := f.a(k)
		f.attrs[k] = maxf(10.0, before + float(info["seq"][k]))
		Evolution.note(w, f, k, f.a(k) - before, "sequela")
	f.sequelae.append({"p": part, "w": w.week})
	if f.sequelae.size() > 8:
		f.sequelae = f.sequelae.slice(f.sequelae.size() - 8)
	if w.is_user_fighter(f) or w.is_followed(f) or f.level() >= 72:
		w.add_news("equipe", "%s carrega uma sequela (%s): %s." % [f.display_name(), part_name(part).to_lower(), String(info["seq_t"])], [f.id], w.is_user_fighter(f))


## Recaída em aberto? ("" = não) → o texto curto para a ficha.
static func relapse_text(w: GameWorld, f: Fighter) -> String:
	if f.relapse.is_empty() or w.week > int(f.relapse.get("until", 0)):
		return ""
	return "risco de recaída até %s" % GameWorld.week_short(int(f.relapse["until"]))


# --- Luta -------------------------------------------------------------------------------------

## Depois da luta (no lugar do pós-luta antigo): condição, desgaste, suspensão médica, protocolo
## de concussão, lesão da luta e o descanso até a próxima.
static func after_fight(w: GameWorld, f: Fighter, b: Bout, st: Dictionary, res_code: String, method: String, rounds_done: int, last_time: float) -> void:
	var head := float(st.get("head", 0.5))
	var body := float(st.get("body", 0.2))
	var legs := float(st.get("legs", 0.2))
	var cut := float(st.get("cut", 0.0))
	var dmg := head + body * 0.6 + legs * 0.5
	var r := _rng(w, f, "posluta:%d" % b.id)
	f.condition = clampf(f.condition - 18.0 - dmg * 14.0, 20.0, 100.0)
	var ko_loss := res_code == "D" and method in ["KO", "TKO"]
	f.wear += head * WEAR_FIGHT + (WEAR_KO if ko_loss else 0.0)
	# Suspensão médica da comissão: nocaute pede de dois a três meses sem contato; luta dura e
	# corte feio também tiram de combate por umas semanas.
	if ko_loss:
		# Só o golpe que apaga ou o árbitro que salva conta para o protocolo de concussão. Corte,
		# lesão e toalha param antes disso (é o que a toalha protege).
		var how := String(b.result.get("detail", ""))
		var strikes := method == "KO" or not (how.contains("médic") or how == "desistência no corner")
		f.suspension = maxi(f.suspension, r.randi_range(9, 13) if method == "KO" else (r.randi_range(6, 9) if strikes else r.randi_range(4, 6)))
		if strikes:
			_concussion(w, f, r)
	elif dmg > 1.6:
		f.suspension = maxi(f.suspension, r.randi_range(4, 6))
	# Finalização em que não bateu: apagou no estrangulamento (a comissão suspende como um
	# nocaute leve) ou teve a articulação estourada (lesão certa: joelho na chave de perna, ombro
	# e cotovelo nas de braço).
	var det := String(b.result.get("detail", ""))
	var sub_injury := ""
	if res_code == "D" and method == "FIN":
		if det.begins_with("finalização técnica"):
			f.suspension = maxi(f.suspension, r.randi_range(4, 6))
		elif det.contains("lesão"):
			sub_injury = "joelho" if (det.contains("calcanhar") or det.contains("joelho") or det.contains("botinha")) else "ombro"
	if cut > 0.6:
		f.suspension = maxi(f.suspension, r.randi_range(3, 5))
	# O que aconteceu lá dentro (FightIncidents) é a lesão de depois.
	var side := 0 if b.a == f.id else 1
	var hurts: Array = b.result.get("hurts", [[], []])
	var seen := ""
	var grade := 0
	for h: Array in hurts[side]:
		if int(h[1]) > grade:
			grade = int(h[1])
			seen = String(h[0])
	if seen != "" and sub_injury == "":
		f.relapse = {}
		var key0 := "lca" if seen == "joelho" and grade >= 3 else seen
		if grade < 2 and INJURIES.has(seen + "_leve"):
			key0 = seen + "_leve"
		var span: Array = INJURIES[key0]
		injure(w, f, key0, "na luta", clampi(r.randi_range(int(span[2]), int(span[3])) + (2 if grade >= 2 else 0), 1, 40))
		f.rest_until = w.week + rest_weeks(w, f, b, dmg, res_code, method, rounds_done, last_time)
		return
	# Lesão da luta: pelo dano que levou (corte feio abre o supercílio).
	var p := clampf(dmg * 0.092 + (0.3 if cut > 0.6 else 0.0), 0.0, 0.6)
	if not f.relapse.is_empty():
		p += float(f.relapse.get("p", 0.0)) * 0.35
	if sub_injury == "" and r.randf() < p:
		var pool: Array = ["corte", "nariz", "costela", "mao", "tornozelo"] if cut <= 0.6 else ["corte", "corte", "nariz"]
		if cut <= 0.6 and r.randf() < 0.24:
			pool = ["ombro", "joelho", "orbita", "mao", "lca"] if r.randf() < 0.25 else ["ombro", "joelho"]
		if not f.relapse.is_empty() and r.randf() < 0.5:
			pool = [_key_for_part(String(f.relapse.get("part", "")))]
		var key := String(pool[r.randi_range(0, pool.size() - 1)])
		f.relapse = {}
		injure(w, f, key, "na luta")
	elif sub_injury != "":
		injure(w, f, sub_injury, "na luta")
	f.rest_until = w.week + rest_weeks(w, f, b, dmg, res_code, method, rounds_done, last_time)


## Semanas de descanso depois da luta (sem contar a suspensão médica, que vale por cima).
static func rest_weeks(w: GameWorld, f: Fighter, b: Bout, dmg: float, res_code: String, method: String, rounds_done: int, last_time: float) -> int:
	var minutes := float(maxi(0, rounds_done - 1)) * 5.0 + clampf(last_time, 0.0, 300.0) / 60.0
	var rest := 2.5 + minutes * 0.26 + dmg * 3.0
	# O gongo de hoje não entra na carga das lutas anteriores. Duas guerras
	# em sequência podem exigir até duas semanas a mais antes do próximo camp.
	var history := FightJourney.recent(f, w.week)
	rest += 2.0 * smoothstep(16.0, 40.0, float(history.load)) * smoothstep(1.0, 12.0, minutes)
	if b.rounds >= 5:
		rest += 2.0
	if res_code == "V" and minutes < 6.0 and dmg < 0.45:
		rest = minf(rest, 4.0)
	var age := w.age_of(f)
	if age > 31:
		rest += float(age - 31) * 0.35
	var team := w.team(f.team_id)
	if team != null:
		rest *= 1.05 - team.staff_quality("fisio") / 500.0 - team.staff_quality("fisico") / 1000.0
		rest -= Facilities.recovery_bonus(team) * 0.15
	# Campeão que defendeu: camp inteiro e agenda de cinturão (duas ou três defesas por ano).
	if (b.title or b.interim) and res_code == "V":
		rest = maxf(rest, 14.0)
	if res_code == "D" and method in ["KO", "TKO"]:
		rest = maxf(rest, float(f.suspension) + 2.0)
	return clampi(int(round(rest)), 3, 20)


## Pontos de queixo que a estrada tira na noite da luta (negativo: o veterano que nunca caiu aguenta mais).
static func road(f: Fighter, age: int) -> float:
	var over := minf(6.0, float(f.record.get("ko_l", 0))) - ROAD_SHARE * f.fights()
	return clampf(ROAD_KO * over + ROAD_YEAR * (age - 30), -ROAD_MAX, ROAD_MAX)


## Carreira salva antes da 4.63: cada luta gastava dez vezes mais queixo. Uma vez só, o desgaste volta para a régua de hoje.
static func old_wear(w: GameWorld) -> void:
	if w.event_counters.has("_desgaste"):
		return
	w.event_counters["_desgaste"] = w.week
	for f: Fighter in w.fighters.values():
		f.wear = minf(f.wear, 0.3 + f.fights() * 0.06 + float(f.record.get("ko_l", 0)) * (WEAR_KO + 0.12))


## Nocaute sofrido: entra na conta, e a conta decide o protocolo.
static func _concussion(w: GameWorld, f: Fighter, r: RandomNumberGenerator) -> void:
	# Nocaute com o risco em aberto (seguiu o prazo da comissão depois do segundo): sequela.
	var risky := f.conc_until >= w.week
	f.ko_log.append(w.week)
	f.ko_log = f.ko_log.filter(func(x: Variant) -> bool: return int(x) >= w.week - KO_WINDOW)
	var n := f.ko_log.size()
	if risky or n >= 3:
		add_sequel(w, f, "cabeca")
		f.wear += 0.6
		f.conc_until = -999
	if n >= 3:
		f.suspension = maxi(f.suspension, COMMISSION_BREAK)
		w.add_news("equipe" if w.is_user_fighter(f) else "resultado", "A comissão afasta %s por seis meses: %d nocautes sofridos em um ano e meio." % [f.display_name(), n], [f.id], w.is_user_fighter(f))
		return
	if n == 2:
		if w.is_user_fighter(f) and not w.is_president():
			var com := weeks_text(f.suspension)
			Decisions.add(w, "conc", f.id, "Protocolo de concussão: %s" % f.short_name(),
				"Segundo nocaute de %s em um ano e meio. O médico recomenda parar mais do que o prazo da comissão (%s)." % [f.short_name(), com],
				[["Afastar por quatro meses", "Sem risco extra. Perde ritmo e a moral cai um pouco."], ["Seguir o prazo da comissão", "Volta antes, mas outro nocaute pode deixar sequela."]],
				0, w.week + 1)
		elif r.randf() < 0.55 - (float(Persona.profile(f).get("boldness", 0.5)) - 0.5):
			f.suspension = maxi(f.suspension, DOCTOR_BREAK)
		else:
			f.conc_until = w.week + CONC_RISK_WEEKS


static func apply_concussion(w: GameWorld, f: Fighter, _d: Dictionary, i: int) -> String:
	if i == 0:
		f.suspension = maxi(f.suspension, DOCTOR_BREAK)
		f.rest_until = maxi(f.rest_until, w.week + DOCTOR_BREAK + 1)
		Morale.bump(w, f, -3.0, "Afastado pelo médico")
		var t := "%s fica quatro meses fora para se recuperar." % f.display_name()
		w.add_news("equipe", t, [f.id])
		return t
	f.conc_until = w.week + CONC_RISK_WEEKS
	var t2 := "%s segue o prazo da comissão." % f.display_name()
	w.add_news("equipe", t2, [f.id])
	return t2


## Nocautes sofridos na janela do protocolo.
static func recent_kos(w: GameWorld, f: Fighter) -> int:
	return f.ko_log.filter(func(x: Variant) -> bool: return int(x) >= w.week - KO_WINDOW).size()


# --- Treino -----------------------------------------------------------------------------------

## Risco de uma semana de treino regular. A prévia da academia lê a mesma
## chance da simulação sem consumir a rolagem semanal.
static func training_risk(w: GameWorld, f: Fighter, team: Team, intensity: int) -> float:
	var physio := team.staff_quality("fisio") if team != null else 30.0
	var risk: float = [0.0015, 0.004, 0.011][clampi(intensity, 0, 2)] * (1.2 - physio / 150.0) * Facilities.injury_k(team)
	# Quem treina pesado demais com a dieta apertada e a moral baixa se machuca mais.
	risk *= WeightPlan.injury_k(f) * Crew.injury_k(w, f) * Persona.injury_k(f)
	if w.role == "atleta" and w.is_user_fighter(f):
		risk *= load("res://scripts/systems/athlete_camp.gd").risk_k(w, f)
	return risk


## Lesão de treino (no lugar da antiga): quase sempre coisa pequena; uma em seis é séria.
static func training_injury(w: GameWorld, f: Fighter, team: Team, intensity: int) -> void:
	var risk := training_risk(w, f, team, intensity)
	if w.rng.randf() >= risk:
		return
	var serious := w.rng.randf() < 0.16
	var pool: Array = ["ombro", "joelho", "hernia", "lca"] if serious else ["tornozelo", "distensao", "corte", "costela", "mao"]
	if serious and w.rng.randf() < 0.7:
		pool = ["ombro", "joelho"]
	injure(w, f, String(pool[w.rng.randi_range(0, pool.size() - 1)]), "no treino")


# --- Pronto para lutar --------------------------------------------------------------------

## Avisa quando um lutador da equipe termina o descanso e já pode marcar luta (uma vez por luta).
static func notify_free(w: GameWorld) -> void:
	if w.is_president():
		return
	for f: Fighter in w.user_fighters():
		if f.bout_id >= 0 or f.free_note == f.last_fight_week:
			continue
		if not Matchmaker.bookable(w, f):
			continue
		f.free_note = f.last_fight_week
		if f.last_fight_week < 0:
			continue
		var from := Matchmaker.free_from(w, f)
		if from <= w.week + 1:
			w.add_news("equipe", "%s já pode marcar a próxima luta." % f.display_name(), [f.id], true)
		else:
			w.add_news("equipe", "%s já pode marcar a próxima luta: está livre para lutar a partir de %s." % [f.display_name(), GameWorld.week_short(from)], [f.id], true)
