class_name Development
extends RefCounted
## A semana de cada lutador fora do octógono: treino (foco e intensidade, staff), envelhecimento,
## condição física, lesões, aposentadoria e a nova safra de prospectos.

const Coaching := preload("res://scripts/systems/coaching.gd")
const FOCUS := {
	"equilibrado": {"name": "Equilibrado", "help": "Um pouco de tudo.", "w": {"st": 1.0, "wr": 1.0, "jj": 1.0, "ph": 1.0}},
	"em_pe": {"name": "Em pé", "help": "Mãos, chutes, clinch e defesa.", "w": {"st": 2.3, "wr": 0.4, "jj": 0.4, "ph": 0.7}},
	"wrestling": {"name": "Wrestling", "help": "Quedas, defesa de queda e jogo por cima.", "w": {"st": 0.4, "wr": 2.3, "jj": 0.6, "ph": 0.8}},
	"jiujitsu": {"name": "Jiu-jitsu", "help": "Jogo por baixo e finalizações.", "w": {"st": 0.4, "wr": 0.6, "jj": 2.3, "ph": 0.6}},
	"fisico": {"name": "Físico", "help": "Força, velocidade e cardio.", "w": {"st": 0.5, "wr": 0.5, "jj": 0.5, "ph": 2.4}},
}
const INTENSITY := ["Leve", "Normal", "Pesado"]
const GROUP_OF := {"maos": "st", "chutes": "st", "potencia": "st", "clinch": "st", "movimentacao": "st", "defesa": "st",
	"queda": "wr", "def_queda": "wr", "por_cima": "wr", "por_baixo": "jj", "finalizacao": "jj", "def_finalizacao": "jj",
	"forca": "ph", "velocidade": "ph", "cardio": "ph", "queixo": "ph", "coracao": "ph", "qi": "ph"}
const COACH_OF := {"st": "striking", "wr": "wrestling", "jj": "jiujitsu", "ph": "fisico"}
const INJURIES := [["Corte no supercílio", 2, 4], ["Nariz quebrado", 3, 6], ["Mão fraturada", 6, 10], ["Costela trincada", 4, 8],
	["Lesão no ombro", 6, 14], ["Lesão no joelho", 8, 24], ["Tornozelo torcido", 2, 5], ["Distensão muscular", 1, 3]]


static func week(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		if w.week % 4 == 0 or not f.vida.has("ovr26"):
			preload("res://scripts/systems/form_watch.gd").sample(w, f)
		var team := w.team(f.team_id)
		_recover(w, f, team)
		var bout := w.bout(f.bout_id)
		var fight_week := bout != null and bout.week == w.week
		var mine := w.is_user_fighter(f)
		if mine:
			Camp.week(w, f, team)
		elif not f.camp.is_empty():
			f.camp = {}
		# A idade sai uma vez por lutador (treino, envelhecimento e corpo pediam três vezes).
		var age := f.age(y, m)
		if f.injury.is_empty() and not fight_week and int(f.training.get("off", -1)) != w.week:
			_train(w, f, team, age, 0.75 if mine and Camp.in_window(w, f) else 1.0)
		elif not f.injury.is_empty():
			AttrModel.idle_week(w, f)
		Morale.week(w, f)
		if mine:
			WeightPlan.week(w, f)
		Repute.week(w, f)
		_age(w, f, age)
		_physical_week(f, age)
		if w.week - f.last_fight_week > 26:
			f.popularity = maxf(1.0, f.popularity - 0.15)
		Fame.week(w, f)
	Coaching.week(w)


static func _recover(w: GameWorld, f: Fighter, team: Team) -> void:
	var physio := team.staff_quality("fisio") if team != null else 30.0
	var fisico := team.staff_quality("fisico") if team != null else 30.0
	var gain := 7.0 + (physio + fisico) / 40.0 + Facilities.recovery_bonus(team)
	var cap := 100.0 if f.injury.is_empty() else 80.0
	f.condition = minf(cap, f.condition + gain)
	# Lesão, sequela, recaída e suspensão médica (ver Health).
	Health.recover(w, f, team)


## Potencial por habilidade. Técnica, velocidade e força não caminham todas até o mesmo teto.
## O teto nunca rebaixa atributos de um save; só limita os próximos ganhos no treino.
static func skill_ceiling(f: Fighter, skill: String) -> float:
	return float(skill_caps(f).get(skill, f.potential))


## Os tetos de todos os atributos de uma vez (o treino pede um por atributo, mil lutadores por
## semana: a chave sai uma vez por lutador, não uma por atributo).
static func skill_caps(f: Fighter) -> Dictionary:
	var potential := snappedf(f.potential,0.01)
	var key := hash([potential,f.base,f.base2])
	if not f.has_meta(&"skill_caps") or f.get_meta(&"skill_caps_key",0)!=key:
		var r := RandomNumberGenerator.new()
		r.seed = hash([f.id,f.root_name()[0],f.root_name()[1],"aptitude-v1"])
		var bias := Styles.attr_bias(f.base,f.base2)
		var caps := {}
		for attr: String in Fighter.ATTRS:
			caps[attr] = clampf(potential+float(bias.get(attr,0))*0.35+r.randfn(0,4.0),25,99)
		f.set_meta(&"skill_caps_key",key)
		f.set_meta(&"skill_caps",caps)
	return f.get_meta(&"skill_caps")


## Ritmo de evolução pela idade (3.65). Até a 3.60 o atleta dava um salto de 5 a 15 pontos por ano até
## os 25 e parava aos 28. No MMA de verdade o pico de resultados vem entre os 27 e os 32: a subida
## agora é mais lenta no começo e segue, cada vez menor, até perto dos 34.
const GROWTH := [[20, 1.30], [23, 1.22], [26, 1.12], [28, 1.05], [30, 0.9], [32, 0.62], [34, 0.34], [36, 0.14], [38, 0.05]]


static func growth_k(age: int) -> float:
	for i in GROWTH.size():
		if age <= int(GROWTH[i][0]):
			if i == 0:
				return float(GROWTH[0][1])
			var t := float(age - int(GROWTH[i - 1][0])) / float(int(GROWTH[i][0]) - int(GROWTH[i - 1][0]))
			return lerpf(float(GROWTH[i - 1][1]), float(GROWTH[i][1]), t)
	return 0.05


static func _train(w: GameWorld, f: Fighter, team: Team, age: int, camp_k: float = 1.0) -> void:
	var intensity := Camp.intensity_for(f) if w.is_user_fighter(f) else 1
	var focus: Dictionary = (FOCUS.get(String(f.training.get("focus", "equilibrado")), FOCUS["equilibrado"]) as Dictionary)["w"]
	# 3.65: quem está longe do teto não dispara mais. O caminho dos 20 aos 29 leva os nove anos.
	# Os últimos pontos até o teto mantêm o passo antigo: sem isso a elite envelhecia sem reposição.
	var left := f.potential - f.level()
	var gap := clampf(maxf(left / 14.0, minf(left / 8.0, 0.4)), 0.0, 1.5)
	var base: float = 0.13 * growth_k(age) * gap * [0.6, 1.0, 1.4][intensity] * camp_k * Morale.train_k(w, f) * Fase.train_k(f)
	# O ritmo de aprendizado varia com a experiência no cage. Evita disparar
	# a nota de um novato sem competir ou após um longo afastamento.
	var idle := w.week - f.last_fight_week
	if f.is_pro():
		var rhythm := 1.0 - 0.28 * smoothstep(26.0, 65.0, float(idle))
		if age <= 25:
			var tested := smoothstep(1.0, 9.0, float(f.fights()))
			rhythm *= lerpf(0.83, 1.08, tested)
			if f.streak >= 3 and idle <= 20:
				rhythm *= 1.06
		base *= rhythm
	# O que não muda de um atributo para o outro sai do laço (são mil lutadores por semana).
	var persona_k := Persona.train_k(f) * WeightPlan.train_k(f) * Crew.train_k(w, f) * Persona.team_k(w, f)
	# Estrutura da academia do jogador: ringue para o técnico, preparação física para o físico.
	var fac_k := {}
	if team != null and team.is_user:
		for g0: String in ["st", "wr", "jj", "ph"]:
			fac_k[g0] = Facilities.train_k(team, g0)
	var coach_of := {}
	var caps := skill_caps(f)
	# Mil lutadores por semana: o que dá para tirar de chamada sai (a conta e a ordem do sorteio
	# são as mesmas de AttrModel.train_k, AttrModel.innate_cap e Crew.coach_for).
	var user_team := team != null and team.is_user
	var lesson := Coaching.session(w, f, team) if user_team else {}
	var extra := 0.0
	var attrs := f.attrs
	var prog := f.progress
	# Os últimos pontos rendem cada vez menos. No talento raro (teto de 80 para cima) o freio entra mais tarde:
	# com oito pontos para todos, quem nascia para campeão parava uns quatro abaixo do teto e o top 5 do
	# mundo caía mais de três pontos em dez anos (`decade_gate`).
	var last_mile := lerpf(8.0, 3.0, smoothstep(78.0, 88.0, f.potential))
	for k: String in Fighter.ATTRS:
		if k == "queixo" or k == "coracao":
			continue # não se treina queixo
		var g := String(GROUP_OF[k])
		if not coach_of.has(g):
			coach_of[g] = team.staff_quality(String(COACH_OF[g])) if team != null else 20.0
		var cap := float(caps.get(k, f.potential))
		var ceiling := AttrModel.innate_cap(f, k, cap) if k == "velocidade" or k == "potencia" else cap
		var cur := float(attrs.get(k, 40.0))
		var room := maxf(0.0,ceiling-cur)
		# Quem já está no teto (ou acima do potencial) não ganha nada neste atributo: a semana só
		# segura o progresso guardado e não gasta sorteio (um em cada quatro atributos do mundo).
		if room <= 0.0 or base <= 0.0:
			prog[k] = minf(float(prog.get(k,0.0)),0.99)
			continue
		var coach: float = Crew.coach_for(team, k, float(coach_of[g])) if user_team else float(coach_of[g])
		var amount := base * float(focus[g]) * (0.6 + coach / 100.0) * float(fac_k.get(g, 1.0)) * w.rng.randf_range(0.4, 1.6) * persona_k
		# Técnica se aprende; velocidade e potência são quase de nascença (ver AttrModel).
		amount *= AttrModel.train_k(k, age)
		amount *= smoothstep(0.0,last_mile,room)
		var p := minf(float(prog.get(k,0.0)),0.99)+amount
		if user_team and not lesson.is_empty() and k == lesson.skill:
			# A semana converte no máximo um ponto e carrega mais 0,99. O relatório
			# só inclui o bônus que realmente coube na habilidade e no progresso.
			extra = minf(amount * float(lesson.k), maxf(0.0, minf(1.99, floorf(room)) - p))
			p += extra
		if p >= 1.0 and cur+1.0 <= ceiling:
			attrs[k] = cur + 1.0
			p -= 1.0
			Evolution.note(w, f, k, 1.0, "camp" if camp_k < 1.0 else "treino")
		prog[k] = minf(p,0.99) if room<1.0 else p
	var coach_avg := 40.0
	if not coach_of.is_empty():
		coach_avg = 0.0
		for g1: String in coach_of:
			coach_avg += float(coach_of[g1])
		coach_avg /= float(coach_of.size())
	if not lesson.is_empty():
		Coaching.finish(w, f, lesson, extra)
	_grind(w, f, age, intensity, coach_avg, camp_k)
	if intensity == 2:
		f.condition = maxf(55.0, f.condition - 3.0)
	# Lesão de treino (ver Health).
	Health.training_injury(w, f, team, intensity)


## Treino duro também rende, não só o talento. Quem já encostou no próprio teto e é disciplinado
## às vezes passa um pouco dele: o teto sobe meio ponto a um ponto (um bom técnico e a carga alta
## ajudam). Na média, um atleta muito disciplinado ganha por volta de um ponto por ano enquanto é
## jovem; o preguiçoso que já chegou lá às vezes perde um pouco (o talento desperdiçado).
## Sorteio próprio (semente do lutador e da semana): não mexe no `w.rng` do mundo.
static func _grind(w: GameWorld, f: Fighter, age: int, intensity: int, coach: float, camp_k: float) -> void:
	if age >= 33 or age < 17 or not f.injury.is_empty():
		return
	var lvl := float(f.level())
	if lvl < f.potential - 3.0:
		return
	var disc := float(Persona.profile(f).discipline)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, w.week, "grind-v1"])
	var roll := r.randf()
	var youth := 1.35 if age < 24 else (1.0 if age < 28 else (0.8 if age < 31 else 0.4))
	var chance: float = 0.024 * smoothstep(0.35, 0.85, disc) * [0.6, 1.0, 1.45][clampi(intensity, 0, 2)] * (0.55 + coach / 100.0) * youth
	if camp_k < 1.0:
		chance *= 1.2
	if roll < chance and f.potential < 96.0:
		var up := r.randf_range(0.5, 1.2)
		f.potential = minf(96.0, f.potential + up)
		if w.is_user_fighter(f) and r.randf() < 0.35:
			w.add_news("equipe", "O treino duro está pagando: %s rende mais do que se esperava dele." % f.display_name(), [f.id])
	elif disc < 0.3 and age >= 22 and roll > 1.0 - 0.006 * (0.3 - disc) / 0.3:
		f.potential = maxf(lvl, f.potential - 0.5)


## Cada atributo envelhece no seu tempo, como na vida real: a velocidade e as pernas vão primeiro
## (dois anos antes do auge acabar), fôlego, força e queixo no fim do auge, a potência por último
## (o veterano ainda derruba). A leitura de luta (QI) cresce com as lutas até perto dos 37.
const AGE_DROP := {"velocidade": -2, "movimentacao": -2, "cardio": 0, "forca": 0, "queixo": 1, "potencia": 2}


static func _age(w: GameWorld, f: Fighter, age: int) -> void:
	if age >= 25 and age <= 37 and f.fights() >= 6 and f.a("qi") < 92.0 and w.rng.randf() < 0.002:
		var q0 := f.a("qi")
		f.attrs["qi"] = q0 + 1.0
		Evolution.note(w, f, "qi", 1.0, "experiência")
	# O leve perde a velocidade antes; o pesado aguenta mais (3.65).
	var over := age - f.peak_age - 1 - roundi((float(DataDB.division(f.division).get("wt", 0.5)) - 0.5) * 2.0)
	if over <= -2:
		return
	# O declínio físico é mais sensível ao desgaste do que a técnica.
	var mileage := clampf((f.fights() - 24.0) / 32.0, 0.0, 1.0)
	var wear := 0.9 + mileage * 0.3 + mini(2, Health.recent_kos(w, f)) * 0.12 + mini(5, f.ko_log.size()) * 0.04
	# Depois dos 35 a queda acelera: é quando o retrospecto de verdade despenca.
	if age >= 35:
		wear *= 1.1 + mini(5, age - 35) * 0.05
	# O renascido segura o tempo; o desgastado paga mais depressa (ver Fase).
	wear *= Fase.age_k(f)
	for k: String in AGE_DROP:
		var o2 := over - int(AGE_DROP[k])
		if o2 > 0 and w.rng.randf() < minf(0.2, o2 * 0.013 * wear):
			var b0 := f.a(k)
			f.attrs[k] = maxf(minf(15.0, b0), b0 - 1.0)
			Evolution.note(w, f, k, f.a(k) - b0, "idade")
	if over > 2:
		for k: String in ["maos", "chutes", "defesa", "def_queda", "queda"]:
			if w.rng.randf() < (over - 2) * 0.006 * wear:
				var b1 := f.a(k)
				f.attrs[k] = maxf(minf(15.0, b1), b1 - 1.0)
				Evolution.note(w, f, k, f.a(k) - b1, "idade")


static func injure(w: GameWorld, f: Fighter, name: String, weeks: int, where: String) -> void:
	# A lesão pelo nome de antes: quem cuida agora é a Saúde (parte do corpo e tratamento).
	Health.injure(w, f, Health.key_of(name), where, weeks)


## Mensal: aposentadorias, troca de categoria e a nova safra de amadores.
static func month(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	var active := {}
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		# Respeitar a preparação e o acordo curto, sem prender quem ficou sem luta.
		if f.bout_id >= 0 or (f.promo.has("legend_fee") and w.week - int(f.promo.s) < 52):
			active[f.division] = int(active.get(f.division, 0)) + 1
			continue
		var age := f.age(y, m)
		var idle := w.week - f.last_fight_week
		var p := 0.0
		if age >= 33:
			p = (age - 33) * 0.018 + (0.04 if f.streak <= -3 else 0.0) + (0.03 if f.level() < 55 else 0.0)
			# Quem ainda está no topo e ganhando segue mais tempo (o top 15 do UFC tem 32 anos de média).
			var rk0 := w.rank_of(f)
			if rk0 >= 0 and rk0 <= 15 and f.streak >= 0:
				# Quem ainda briga pelo cinturão (top 5) segura mais: é a elite que vende o evento.
				p *= 0.3 if rk0 <= 5 else 0.5
			# No elenco completo, o contrato e a boa fase dão fôlego a quem ainda
			# luta regularmente. Desgaste, inatividade e o limite de idade continuam abaixo.
			if Promotions.expanded(w) and Promotions.on_roster(w, f) and idle <= 52 and age < 42:
				p *= 0.22 if f.streak > 0 else (0.38 if f.streak >= -1 else 0.60)
				# 3.19: no UFC de verdade, uns 30 a 40 por ano se aposentam saindo do elenco; os
				# veteranos que perdem são mais dispensados do que aposentados.
				p *= 0.4
			elif Houses.active(w) and f.vida.has("casa") and idle <= 52 and age < 42:
				# Com contrato e lutando, o veterano das outras casas também segue; o campeão, mais ainda.
				p *= 0.2 if Houses.champion(w, String(f.vida.liga_real), f.division) == f else (0.4 if f.streak > 0 else 0.55)
			elif Leagues.signed(f) and idle <= 52 and age < 42:
				p *= 0.4 if f.streak > 0 else 0.55
		# 1.56.0: quem não chega ao topo larga antes (cartel negativo, derrotas seguidas, cabeça
		# cansada de nocaute), como no MMA de verdade, onde a maioria para antes dos 30. Dinheiro
		# pesa: quem fez fortuna para mais cedo, quem está quebrado segue lutando.
		if f.is_pro() and age >= 25:
			var rk := w.rank_of(f)
			# Quem está em alta não larga a luta do nada: top 15, dono de cinturão de liga ou quatro vitórias seguidas.
			var elite := (rk >= 0 and rk <= 15) or f.streak >= 4 or Promotions._holds_cont_belt(w, f)
			if not elite:
				var losing := int(f.record.get("l", 0)) > int(f.record.get("w", 0))
				p += 0.002 + (0.006 if losing else 0.0) + (0.006 if f.streak <= -2 else 0.0) + (0.004 if f.level() < 52 and age >= 28 else 0.0)
			if f.ko_log.size() >= 4 and age >= 29:
				p += 0.012
			if f.earn.has("c"):
				# Quem fez fortuna pensa em parar, mas quem ainda briga pelo cinturão (top 5) segue.
				if Fortuna.rich(f) and age >= 33 and not (rk >= 0 and rk <= 5):
					p += 0.006
				elif Fortuna.broke(f):
					p *= 0.6
		if Promotions.expanded(w) and Promotions.on_roster(w, f) and idle <= 52:
			# Com contrato e lutando, dinheiro e nocautes pesam menos: a maioria só para depois de sair.
			p *= 0.5
		if age >= 42:
			# Quem ainda tem contrato e luta todo ano (Jim Miller aos 44) segue um pouco mais. Depois dos 40, um em cada três para
			# quando perde.
			p = (0.05 if f.streak >= -1 else 0.14) if Promotions.expanded(w) and Promotions.on_roster(w, f) and idle <= 52 else 0.6
		elif age >= 36 and idle <= 4 and f.streak > 0 and Promotions.expanded(w) and Promotions.on_roster(w, f) and w.rank_of(f) != 0:
			# Parar por cima: no UFC, um em cada quinze veteranos sai depois de uma vitória.
			p += 0.035 + 0.01 * (age - 36)
		# Quem parou de lutar e não tem academia acaba largando.
		if f.is_pro() and idle > 78 and f.team_id < 0 and age >= 26:
			p = maxf(p, 0.12)
		elif not f.is_pro() and f.team_id < 0 and age >= 25:
			# Amador sem equipe depois dos 25 quase sempre larga. Não vira promessa aos 28.
			p = maxf(p, 0.05 if age < 27 else 0.10)
		if p > 0.0 and w.rng.randf() < p:
			# No modo atleta quem decide parar é ele: o sorteio vira conversa (athlete_turns.gd).
			if w.role == "atleta" and w.is_user_fighter(f) and preload("res://scripts/systems/athlete_turns.gd").knock(w, f):
				active[f.division] = int(active.get(f.division, 0)) + 1
				continue
			retire(w, f)
			continue
		_maybe_change_division(w, f, age)
		active[f.division] = int(active.get(f.division, 0)) + 1
	# Quem só estava no mercado por ser da terra da academia do jogador (a cena local) e passou da
	# idade sem ninguém contratar larga o MMA: a cena local enche o mercado do jogador, não o mundo.
	for f2: Fighter in w.fighters.values():
		if not f2.retired and not f2.is_pro() and f2.team_id < 0 and f2.vida.has("cena") and f2.age(y, m) >= 23 and w.rng.randf() < 0.15:
			f2.retired = true
			f2.retired_week = w.week
			active[f2.division] = int(active.get(f2.division, 1)) - 1
	# Safra nova: cada categoria repõe o que perdeu (o mundo não incha nem esvazia).
	var home := local_nation(w)
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var target := int(d.get("count", 60)) + maxi(4, int(int(d.get("count", 60)) * 0.14))
		if w.event_counters.has("_ufc_full"):
			target = int(w.event_counters.get("_pool_" + div, target))
		var gap := float(target - int(active.get(div, 0)))
		var n := clampi(int(round(gap * 0.2 + w.rng.randf_range(-0.3, 1.0))), 0, 5)
		for _i in n:
			# Metade vai direto para uma academia rival (a da terra dele); a outra fica no mercado.
			# A cena local (1.56.0): só entre os que ficam no mercado boa parte é da terra da
			# academia do jogador; os que vão para as rivais saem do mundo todo, e o mundo não vira
			# um país só com os anos.
			var to_team := w.rng.randf() < 0.5
			var nat := home if home != "" and not to_team and w.rng.randf() < LOCAL_SHARE else Publico.berco(w)
			# Idade de quem aparece: perto da estreia de verdade (média de 23 anos no MMA).
			# Quem aparece mais velho já treinou mais: chega um pouco mais pronto (senão a elite
			# do mundo empobrece com os anos, sem os anos de crescimento rápido dos 18 aos 21).
			# Os estreantes mais velhos trazem experiência das lutas amadoras.
			# A partir de 27 anos o bônus para de crescer. Mesmo o mais experiente
			# chega abaixo da média de um atleta do top 5.
			var age0 := clampi(int(round(w.rng.randfn(21.8, 2.3))), 18, 29)
			var experience := clampf(float(age0 - 20) * 2.0, 0.0, 14.0)
			# Uma pequena parte da safra já vem de um circuito amador forte.
			var lv0 := w.rng.randf_range(37.0, 60.0) + experience
			# Um em cada doze já vem com nome feito num circuito menor (FighterGenerator.do_interior).
			var known := Promotions.expanded(w) and w.rng.randf() < 0.08
			if known:
				age0 = clampi(roundi(w.rng.randfn(23.8, 1.8)), 20, 27)
				lv0 = clampf(w.rng.randfn(61.0, 3.6), 54.0, 69.0)
			# Aos 25 ninguém chega ao circuito ainda no amador: já traz as lutas da idade.
			var f := FighterGenerator.make(w, div, lv0, age0, age0 < 25 and not known, nat)
			if known:
				FighterGenerator.do_interior(f, age0)
			w.fighters[f.id] = f
			if nat != "":
				f.vida["cena"] = 1
			if to_team:
				var t := WorldGenerator.team_for(w, f, w.rng)
				if t != null:
					f.team_id = t.id
					Alumni.joined(w, f)
					f.contract = {"cut": 0.2, "fights": 4}
			Vida.on_new_fighter(w, f)


## Um invicto que o mundo ainda não conhecia: os olheiros do Contender Series acham num circuito menor e ele estreia direto lá.
static func achado(w: GameWorld, div: String, level: float) -> Fighter:
	var age := clampi(roundi(w.rng.randfn(25.6, 2.0)), 20, 30)
	var f := FighterGenerator.make(w, div, clampf(level, 57.0, 72.0), age, false, "")
	FighterGenerator.do_interior(f, age, true)
	f.last_fight_week = w.week - w.rng.randi_range(9, 24)
	w.fighters[f.id] = f
	var t := WorldGenerator.team_for(w, f, w.rng)
	if t != null:
		f.team_id = t.id
		Alumni.joined(w, f)
		f.contract = {"cut": 0.2, "fights": 4}
	Vida.on_new_fighter(w, f)
	return f


## Parte da safra nova que nasce no país da academia do jogador (o resto vem do mundo todo).
const LOCAL_SHARE := 0.4
## No começo da carreira, a fatia de conterrâneos entre os amadores do mercado.
const LOCAL_START := 0.32


## O país da academia do jogador, quando ele forma lutadores ("" no modo presidente).
static func local_nation(w: GameWorld) -> String:
	var t := w.user_team()
	if t == null or w.is_president() or not DataDB.fight_nations().has(t.nation):
		return ""
	return t.nation


## Cena local: quem abre academia no Brasil encontra mais brasileiros no mercado, quem abre em
## Portugal encontra mais portugueses. Completa os amadores sem equipe até `LOCAL_START` serem
## da terra, espalhados pelas categorias como o resto do mundo.
static func seed_local_scene(w: GameWorld) -> void:
	var home := local_nation(w)
	if home == "":
		return
	var total := 0
	var mine := 0
	for f: Fighter in w.fighters.values():
		if f.retired or f.team_id >= 0 or f.is_pro():
			continue
		total += 1
		mine += 1 if f.nation == home else 0
	var n := clampi(int(ceil((LOCAL_START * total - mine) / (1.0 - LOCAL_START))), 0, 30)
	var divs: Array = DataDB.divisions()
	var ws: Array = []
	for d: Dictionary in divs:
		ws.append(float(d.get("count", 60)) * (0.6 if String(d.get("sex", "m")) == "f" else 1.0))
	for _i in n:
		var div := String((divs[maxi(0, RngUtil.weighted_index(w.rng, ws))] as Dictionary)["id"])
		var f := FighterGenerator.make(w, div, w.rng.randf_range(36.0, 54.0), 0, true, home)
		w.fighters[f.id] = f


## Troca de categoria: quem perde corte de peso desce, quem cresceu sobe. Campeão não troca.
static func _maybe_change_division(w: GameWorld, f: Fighter, age: int) -> void:
	if int(w.champions.get(f.division, -1)) == f.id or not f.is_pro() or f.injury.size() > 0:
		return
	# O corpo cresce até perto dos 30 e pesa mais depois.
	if w.month() == 1 and w.week % 4 == 0:
		f.natural_kg = snappedf(f.natural_kg * (1.0 + (0.006 if age < 30 else 0.003)), 0.1)
	var divs := DataDB.divisions().filter(func(d: Dictionary) -> bool: return String(d.get("sex", "m")) == f.sex)
	var idx := -1
	for i in divs.size():
		if String(divs[i]["id"]) == f.division:
			idx = i
	if idx < 0:
		return
	var limit := float(divs[idx].get("limit_kg", 70.0))
	var recent: Array = f.history.slice(maxi(0, f.history.size() - 3))
	var losses := recent.filter(func(h: Dictionary) -> bool: return String(h["res"]) == "D").size()
	var to := -1
	var why := ""
	# 3.31: os motivos de verdade para trocar de peso. O corpo cresceu; o companheiro de equipe é o
	# campeão; duas derrotas para o mesmo campeão fecham o caminho; e a idade pesa no corte.
	var rank := w.rank_of(f)
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	var cut_here := WeightPlan.cut_for(f, f.division)
	var up_ok := idx < divs.size() - 1 and Promotions.has_division(w, String(divs[idx + 1]["id"]))
	var down_ok := idx > 0 and Promotions.has_division(w, String(divs[idx - 1]["id"])) and WeightPlan.cut_for(f, String(divs[idx - 1]["id"])) < WeightPlan.DANGER
	var lost_to_champ := 0
	if champ != null:
		for h: Dictionary in f.history:
			if int(h.get("opp", -1)) == champ.id and String(h.get("res", "")) == "D" and bool(h.get("title", false)):
				lost_to_champ += 1
	if idx < divs.size() - 1 and f.natural_kg > limit * 1.2 and w.rng.randf() < 0.12:
		to = idx + 1
		why = "não consegue mais bater o peso"
	elif champ != null and champ.team_id >= 0 and champ.team_id == f.team_id and rank >= 1 and rank <= 6 and (up_ok or down_ok) and w.rng.randf() < 0.15:
		to = idx - 1 if down_ok and cut_here < WeightPlan.SAFE else (idx + 1 if up_ok else idx - 1)
		why = "não luta com %s, companheiro de equipe e campeão da categoria" % champ.display_name()
	elif lost_to_champ >= 2 and rank >= 1 and rank <= 6 and age < 34 and (up_ok or down_ok) and w.rng.randf() < 0.1:
		to = idx - 1 if down_ok and cut_here < WeightPlan.SAFE else (idx + 1 if up_ok else idx - 1)
		why = "perdeu duas vezes para o campeão %s e vai buscar o cinturão em outra categoria" % champ.display_name()
	elif up_ok and age >= 32 and cut_here >= 0.11 and w.rng.randf() < 0.012:
		to = idx + 1
		why = "aos %d anos, o corte de %d%% pesa demais" % [age, int(round(cut_here * 100.0))]
	elif idx > 0 and losses >= 2 and f.natural_kg < float(divs[idx - 1].get("limit_kg", 0.0)) * 1.17 and age < 33 and w.rng.randf() < 0.1:
		to = idx - 1
		why = "depois de %d derrotas, tenta a sorte numa categoria abaixo" % losses
	elif idx < divs.size() - 1 and losses >= 2 and age >= 30 and w.rng.randf() < 0.05:
		to = idx + 1
		why = "%s de cortar peso depois de %d derrotas" % ["cansada" if f.is_female() else "cansado", losses]
	elif idx < divs.size() - 1 and f.title_defenses >= 3 and f.streak >= 4 and w.rng.randf() < 0.04:
		to = idx + 1
		why = "ex-campeão, vai buscar o cinturão da categoria de cima"
	elif idx > 0 and not Promotions.has_division(w, f.division) and f.streak >= 2 and age < 34 \
			and f.natural_kg < float(divs[idx - 1].get("limit_kg", 0.0)) * 1.22 and w.rng.randf() < 0.08:
		# Mundo real: o UFC fechou o peso-pena feminino; quem vence desce para os galos para entrar.
		to = idx - 1
		why = "desce de categoria para lutar no %s" % Promotions.top_short()
	if to < 0:
		var pick := _peso_depois_da_luta(w, f, age, idx, divs)
		if pick.is_empty():
			return
		to = int(pick[0])
		why = String(pick[1])
		# Quem troca de categoria troca o corpo: desce mais seco, sobe mais cheio.
		var limit_to := float(divs[to].get("limit_kg", 70.0))
		f.natural_kg = snappedf(maxf(f.natural_kg * 0.93, minf(f.natural_kg, limit_to * 1.13)) if to < idx else minf(f.natural_kg * 1.05, maxf(f.natural_kg, limit_to * 1.07)), 0.1)
	WeightPlan.change(w, f, String((divs[to] as Dictionary)["id"]), why)


const DESCE_MAX := 0.18


## A conversa da semana seguinte. No UFC, 13% mudam de peso depois de perder e 6% depois de vencer, metade para cima e metade
## para baixo, mais ainda na primeira luta; três em cada dez estão voltando para a categoria de antes. Uma vez por luta, com
## sorteio próprio. Devolve [posição da categoria, motivo] ou [].
static func _peso_depois_da_luta(w: GameWorld, f: Fighter, age: int, idx: int, divs: Array) -> Array:
	if w.is_user_fighter(f) or not Promotions.on_roster(w, f) or f.history.is_empty() or w.week - f.last_fight_week > 20 or w.is_interim(f) or f.bout_id >= 0:
		return []
	var cats: Array = f.vida.get("cats", [])
	if not cats.is_empty() and int((cats.back() as Array)[0]) >= f.last_fight_week:
		return [] # Já trocou depois desta luta.
	var up_ok := idx < divs.size() - 1 and Promotions.has_division(w, String(divs[idx + 1]["id"]))
	# Para descer, ele seca antes: cabe quem anda até uns 22% acima do limite de baixo.
	var down_ok := idx > 0 and Promotions.has_division(w, String(divs[idx - 1]["id"])) and WeightPlan.cut_for(f, String(divs[idx - 1]["id"])) < DESCE_MAX
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, f.last_fight_week, "peso"])
	var lost := f.streak < 0
	var p := (0.115 if lost else 0.055) * (1.5 if Ritmo.experiencia(w, f) <= 1 else 1.0)
	# A vaga no ranking prende: no UFC, 5 em cada 100 atletas do top 15 trocam de peso em um ano.
	var rank := w.rank_of(f)
	if rank >= 1 and rank <= 15:
		p *= 0.35
	if r.randf() >= p:
		return []
	if not cats.is_empty() and r.randf() < 0.8:
		for i in [idx - 1, idx + 1]:
			if i >= 0 and i < divs.size() and String((divs[i] as Dictionary)["id"]) == String((cats.back() as Array)[1]) and (up_ok if i > idx else down_ok):
				return [i, I18n.t("volta para a categoria onde rendia mais") if lost else I18n.t("volta para a categoria de antes")]
	var cut := WeightPlan.cut_for(f, f.division)
	# Quem corta muito sobe, quem corta pouco desce; no meio, os dois caminhos existem.
	var up := clampf(0.2 + (cut - 0.088) * 14.0 + (0.12 if age >= 32 else 0.0), 0.05, 0.95)
	if not down_ok:
		up = 1.0
	if not up_ok:
		up = 0.0
	if not up_ok and not down_ok:
		return []
	if r.randf() < up:
		var a: Array = [I18n.t("cansou de brigar com a balança"), I18n.t("quer lutar mais forte e cortar menos peso")] if lost else [I18n.t("quer testar o tamanho na categoria de cima"), I18n.t("quer subir enquanto vem ganhando")]
		return [idx + 1, a[r.randi_range(0, 1)]]
	var d: Array = [I18n.t("quer ser o maior da categoria"), I18n.t("tenta um recomeço na categoria de baixo")] if lost else [I18n.t("vê o caminho mais curto na categoria de baixo"), I18n.t("acertou o peso com o nutricionista e vai descer")]
	return [idx - 1, d[r.randi_range(0, 1)]]


## Uma vez por ano: o visual muda (penteado, barba, careca assumida) e o corpo acompanha a idade
## (o veterano engorda um pouco, o aposentado bem mais, e perde músculo).
static func yearly_look(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	var rng := w.rng
	for f: Fighter in w.fighters.values():
		var age := f.age(y, m)
		var bf := float(f.look.get("bf", 0.15))
		var ms := float(f.look.get("ms", 0.5))
		if f.retired:
			bf += rng.randf_range(0.02, 0.07)
			ms -= rng.randf_range(0.02, 0.06)
		elif age >= 31:
			bf += rng.randf_range(0.0, 0.025)
			if age >= 35:
				ms -= rng.randf_range(0.0, 0.03)
		f.look["bf"] = snappedf(clampf(bf, 0.04, 0.7), 0.01)
		f.look["ms"] = snappedf(clampf(ms, 0.1, 1.0), 0.01)
		if f.is_female():
			continue # o penteado delas já muda por fase no gerador de rostos
		if f.look.has("ed"):
			continue # visual escolhido no editor: cabelo e barba ficam como o jogador deixou
		# Quem tem foto própria conserva o corte e a barba dela. Os sorteios continuam,
		# para o resto do ano do mundo não mudar.
		var photo: Dictionary = f.look.duplicate() if f.look.has("gente") else {}
		var note := ""
		# Careca assumida: quem está perdendo cabelo raspa de vez.
		if f.look.has("hs") and int(f.look["hs"]) not in [FaceGen.H_BALD, FaceGen.H_BUZZ] and age >= 29:
			var free := f.look.duplicate()
			free.erase("hs")
			var ff := FaceGen.features(f.face_seed, f.eth, age, free)
			if float(ff.get("crown", 0.0)) > 0.3 or int(ff.get("style", 0)) == FaceGen.H_BALD:
				if rng.randf() < 0.5:
					f.look["hs"] = FaceGen.H_BALD if rng.randf() < 0.55 else FaceGen.H_BUZZ
					note = "raspou a cabeça"
		if note == "" and rng.randf() < (0.1 if f.retired else 0.18):
			var t := FighterGenerator.grooming_table(rng, String(f.look.get("cu", _culture_guess(f))))
			var hw: Dictionary = t.get("hair", {})
			if not hw.is_empty() and rng.randf() < float(t.get("hair_p", 0.4)):
				var hs := int(RngUtil.weighted_key(rng, hw))
				if hs != int(f.look.get("hs", -1)):
					f.look["hs"] = hs
					note = "mudou o cabelo"
			elif f.look.has("hs"):
				f.look.erase("hs")
				note = "deixou o cabelo crescer"
		if rng.randf() < (0.08 if f.retired else 0.14):
			var t2 := FighterGenerator.grooming_table(rng, String(f.look.get("cu", _culture_guess(f))))
			var bw: Dictionary = t2.get("beard", {})
			if not bw.is_empty() and rng.randf() < float(t2.get("beard_p", 0.3)) + 0.2:
				var bd := int(RngUtil.weighted_key(rng, bw))
				if bd != int(f.look.get("bd", -1)):
					f.look["bd"] = bd
					note = "mudou a barba" if note == "" else note + " e a barba"
			elif f.look.has("bd"):
				f.look.erase("bd")
				note = "mudou a barba" if note == "" else note + " e a barba"
		if not photo.is_empty():
			f.look = photo
			continue
		if note != "" and not f.retired and (w.is_user_fighter(f) or w.is_followed(f)):
			w.add_news("visual", "Visual novo: %s %s." % [f.display_name(), note], [f.id])
		if note != "" and not f.retired:
			Combate.visual(w, f, "ambos" if note.contains(" e ") else ("barba" if note.contains("barba") else "cabelo"))


static func _culture_guess(f: Fighter) -> String:
	return {"DAG": "dag", "CHE": "chech", "THA": "th", "JPN": "jp", "KOR": "kr", "CHN": "cn", "KAZ": "kz", "UZB": "uz",
		"KGZ": "kg", "TJK": "tj", "AZE": "az", "ARM": "am", "GEO": "ge", "IRN": "persian", "AFG": "afg", "RUS": "ru",
		"UKR": "ua", "PHI": "ph", "MAR": "maghreb", "ALG": "maghreb"}.get(f.nation, "*")


static func retire(w: GameWorld, f: Fighter) -> void:
	Promotions.exit_record(w, f, "Aposentadoria")
	if Houses.active(w):
		Houses.leave(w, f, "", "aposentou")
	f.retired = true
	f.retired_week = w.week
	Vida.on_retire(w, f)
	var was_champ := int(w.champions.get(f.division, -1)) == f.id
	if was_champ:
		Org.record_vacate(w, f.division, f, "se aposentou campeão")
		w.champions[f.division] = -1
	var mine := w.is_user_fighter(f)
	if f.level() >= 70 or mine or was_champ:
		w.add_news("aposentadoria", "%s se aposenta aos %d anos, com cartel de %s%s." % [f.display_name(), w.age_of(f), f.record_text(), " e deixa o cinturão vago" if was_champ else ""], [f.id], mine or was_champ)


## Adaptação gradual ao treino e à inatividade, sem gastar o RNG do mundo.
static func _physical_week(f: Fighter, age: int) -> void:
	var muscle := float(f.look.get("ms", 0.5))
	var fat := float(f.look.get("bf", 0.16))
	var injured := not f.injury.is_empty()
	var focus := String(f.training.get("focus", "equilibrado"))
	var muscle_target := clampf(0.25 + (f.a("forca") - 40.0) / 65.0 + (0.08 if focus == "fisico" else 0.0) - maxf(0, age - 36) * 0.004, 0.12, 0.95)
	if injured:
		muscle = maxf(0.1, muscle - 0.0015)
		fat = minf(0.65, fat + 0.001)
	else:
		muscle = move_toward(muscle, muscle_target, 0.001)
		if focus == "fisico":
			fat = maxf(0.07 if not f.is_female() else 0.14, fat - 0.001)
	f.look["ms"] = snappedf(muscle, 0.001)
	f.look["bf"] = snappedf(fat, 0.001)
	VisualIdentity.sync(f)
