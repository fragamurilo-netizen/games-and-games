class_name Ritmo
extends RefCounted
## O que o atleta decide entre uma luta e outra: quando volta, se para por um tempo, se aceita o adversário e quando quer
## lutar em casa. A organização tem as datas; quem diz que está pronto é ele.
##
## Depois de cada luta ele marca uma data na cabeça (`volta`). Quem vence volta antes, quem perde espera mais, quem caiu por
## nocaute espera mais ainda, e cada um tem o próprio passo (Conduta.espera). Uma parte para por quase um ano ou mais
## (`pausa`), com motivo e com volta, e volta sem ritmo (`mods`). O casamento das lutas (Matchmaker), o aceite no papel de
## presidente (Org.acceptance) e a nota das lutas (MatchIdeas) perguntam aqui.
##
## Réguas do UFC de 2018 a 2026 (tools/ritmo_real.json, docs/COMPORTAMENTO_REAL.md): meio do caminho em 168 dias depois de
## vencer, 196 depois de perder e 204 depois de cair; 11% das voltas passam de um ano; quem volta depois de mais de um ano
## vence 7 pontos a menos do que o esperado, e depois de um ano e meio, 14 a menos.
##
## Nada aqui fica no save, fora as recusas da semana (`site.recusas`): a data sai da última luta e de um sorteio próprio, sempre
## igual. Não usa o gerador do mundo.

## Semanas até a próxima luta, no meio do caminho. A fila do card e o calendário somam o resto.
const BASE := {"V": 19.0, "D": 17.5, "KO": 19.0, "E": 19.0}
const CAMPEAO := 30.0
## O cinturão não espera mais do que isto: com sessenta semanas parado, a liga tira.
const CAMPEAO_MAX := 46.0
const ESPALHA := 0.46
## Daqui para cima é pausa, não descanso.
const PAUSA_MIN := 42
## Semanas parado em que o ritmo começa a faltar, e em que falta todo.
const FERRUGEM := Vector2(36.0, 82.0)
## O que a falta de ritmo inteira tira na noite da luta: o tempo do golpe, o passo, a reação e o fôlego. Medido em 900 lutas de
## dupla equilibrada, o parado vence 40% (tools/ritmo_real.json, "parado").
const SEM_RITMO := {"maos": -9.0, "movimentacao": -10.0, "defesa": -11.0, "def_queda": -9.0, "queda": -6.0, "velocidade": -7.0, "cardio": -11.0, "qi": -9.0}
## O que entrar em cima da hora tira: o camp que não houve. No UFC o substituto vence de 33 a 37 em cada 100.
const EM_CIMA := {"cardio": -9.0, "qi": -6.0, "defesa": -5.0, "def_queda": -5.0, "movimentacao": -4.0, "velocidade": -3.0}
## O que os anos tiram na noite da luta, do primeiro ao último destes dois. No UFC, com três anos ou mais entre os dois, o mais
## novo vence 58% quando o outro tem 32, 63% quando tem 36 e 65% dos 38 em diante. O nível da ficha ainda é o que ele foi, e sem
## isto o veterano vencia quase metade.
const IDADE := Vector2(32.0, 36.5)
const COM_IDADE := {"velocidade": -12.0, "movimentacao": -12.0, "defesa": -12.0, "cardio": -10.0, "def_queda": -8.0, "maos": -6.0, "queda": -6.0, "forca": -3.0}
## O mesmo peso nas cotações, em pontos de Elo.
const IDADE_ELO := 73.0
## Chance de um atleta sair da luta marcada, por semana, fora as lesões de treino (Health.training_injury).
const SAIDA := 0.016
## Por que sai, com o peso de cada motivo na auditoria de 2022 (docs/COMPORTAMENTO_REAL.md).
const SAIDA_MOTIVOS := {"lesao": 80.0, "pessoal": 38.0, "visto": 12.0, "doenca": 21.0, "peso": 7.0}
## Quanto tempo antes de um card em casa o atleta prefere esperar por ele.
const ESPERA_CASA := 11
const MOTIVOS := {
	"corpo": ["quer dar descanso ao corpo", "vai cuidar do corpo sem pressa", "pediu um tempo para recuperar o corpo"],
	"contrato": ["espera acertar o contrato", "quer primeiro o contrato que pediu", "não assina luta até fechar o contrato"],
	"equipe": ["está mudando a equipe e o camp", "vai refazer o camp do zero", "quer treinar sem data marcada"],
	"chao": ["vai competir no grappling antes de voltar", "passa a temporada no tatame, sem golpe na cabeça"],
	"peso": ["quer parar de cortar tanto peso antes de voltar", "está refazendo o corpo para a categoria"],
	"nome": ["espera um nome grande", "espera a luta que quer"],
}

## Só acelera a conta, e vale para um mundo por uma semana: a semana seguinte começa do zero (`vira`), para um save aberto
## agora e a mesma carreira sem parar responderem igual.
## id → [última luta, semana em que quer voltar, pausa?]
static var _cache := {}
static var _xp := {}
static var _mundo := 0


## Esquece as contas. Career.advance_week chama antes de tudo, e a troca de mundo também.
static func vira(w: GameWorld) -> void:
	_cache.clear()
	_xp.clear()
	_mundo = w.get_instance_id()


static func _rng(w: GameWorld, f: Fighter, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, f.last_fight_week, salt])
	return r


static func _last(f: Fighter) -> Dictionary:
	return f.history.back() if not f.history.is_empty() else {}


static func _conta(w: GameWorld, f: Fighter) -> Array:
	if _mundo != w.get_instance_id():
		vira(w)
	var c: Variant = _cache.get(f.id)
	if c != null and int(c[0]) == f.last_fight_week:
		return c
	var h := _last(f)
	var res := String(h.get("res", "V" if f.streak > 0 else ("D" if f.streak < 0 else "E")))
	var kod := res == "D" and String(h.get("method", "")) in ["KO", "TKO"]
	var r := _rng(w, f, "volta")
	var champ := w.rank_of(f) == 0 or w.is_interim(f)
	var own := Conduta.espera(f)
	var wait := float(CAMPEAO if champ else float(BASE["KO" if kod else (res if BASE.has(res) else "E")])) * own * exp(r.randfn() * (0.3 if champ else ESPALHA))
	# A parada longa de verdade: conflito de contrato, corpo cansado, camp novo.
	var stop := r.randf() < (0.045 + (0.02 if res == "D" else 0.0) + (0.015 if kod else 0.0)) * own
	if champ:
		wait = minf(wait, CAMPEAO_MAX)
	elif stop:
		wait = maxf(wait, 24.0) + r.randf_range(20.0, 52.0)
	elif res == "V" and String(h.get("method", "")) in ["KO", "TKO", "FIN"] and int(h.get("round", 3)) == 1 and r.randf() < 0.3 / own:
		wait = r.randf_range(5.0, 10.0) # Ganhou sem um arranhão e pede luta já na saída do octógono.
	c = [f.last_fight_week, f.last_fight_week + maxi(5, roundi(wait)), wait >= PAUSA_MIN and not champ]
	_cache[f.id] = c
	return c


## A semana em que ele quer lutar de novo. Quem nunca lutou está pronto.
static func volta(w: GameWorld, f: Fighter) -> int:
	if f == null or f.last_fight_week <= -900:
		return w.week
	# Quem assina no Contender Series já sai de lá com a noite da estreia combinada.
	if _estreia(f) >= 0:
		return _estreia(f)
	return int(_conta(w, f)[1])


static func _estreia(f: Fighter) -> int:
	return int(f.promo.get("deb", -1)) if f.last_fight_week <= int(f.promo.get("s", -1)) else -1


## Quantas semanas falta para a data que ele quer, olhando a noite `wk`. Negativo: já passou da hora.
static func falta(w: GameWorld, f: Fighter, wk: int) -> int:
	return maxi(volta(w, f), Matchmaker.free_from(w, f)) - wk


## Parou por uma temporada? Devolve o motivo (chave de MOTIVOS) ou "".
static func pausa(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or f.last_fight_week <= -900 or f.bout_id >= 0 or not bool(_conta(w, f)[2]) or volta(w, f) <= w.week + 4:
		return ""
	if not f.injury.is_empty() or f.suspension > 8:
		return "" # O departamento médico e a comissão já contam essa história.
	var r := _rng(w, f, "motivo")
	var rk := w.rank_of(f)
	var big := (rk >= 0 and rk <= 15) or f.popularity >= 55.0
	var keys: Array = ["corpo", "contrato", "equipe", "chao", "peso", "nome"]
	var ws: Array = [3.0 + (1.5 if w.age_of(f) >= 33 else 0.0), 2.0 if big else 0.6, 2.2 if f.streak < 0 else 0.8,
		1.6 if Archetype.of(f) in ["finalizador", "controle", "pressao_chao"] else 0.3, 1.2 if WeightPlan.cut_for(f, f.division) >= 0.11 else 0.0,
		1.6 if big and f.streak > 0 else 0.0]
	return String(keys[maxi(0, RngUtil.weighted_index(r, ws))])


static func motivo(w: GameWorld, f: Fighter, k: String) -> String:
	var lines: Array = MOTIVOS.get(k, MOTIVOS["corpo"])
	return I18n.t(String(lines[absi(hash([f.id, f.last_fight_week, k])) % lines.size()]))


const MESES := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]


## "em março", "em março de 2029" quando cai em outro ano.
static func quando(w: GameWorld, wk: int) -> String:
	var d := GameWorld.date_of(wk, 5)
	var m := I18n.t(String(MESES[int(d.month) - 1]))
	return I18n.t("em %s") % m if int(d.year) == w.year() else I18n.t("em %s de %d") % [m, int(d.year)]


## Uma linha para a ficha e para quem casa as lutas, ou "" quando não há o que dizer.
static func frase(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or f.bout_id >= 0 or not f.is_pro() or f.last_fight_week <= -900:
		return ""
	var at := maxi(volta(w, f), Matchmaker.free_from(w, f))
	var k := pausa(w, f)
	if k != "":
		return I18n.t("Só volta %s: %s.") % [quando(w, at), motivo(w, f, k)]
	if at > w.week + 5:
		return I18n.t("Quer voltar %s.") % quando(w, at)
	return I18n.t("Pronto para marcar.") if not f.is_female() else I18n.t("Pronta para marcar.")


## Lutas na liga principal, as de verdade e as do jogo. Serve para não jogar estreante contra veterano nem estreante contra
## estreante toda semana.
static func experiencia(w: GameWorld, f: Fighter) -> int:
	if _mundo != w.get_instance_id():
		vira(w)
	var c: Variant = _xp.get(f.id)
	if c != null and (c as Vector2i).x == f.history.size():
		return (c as Vector2i).y
	var n := 0
	for h: Dictionary in f.history:
		n += int(int(h.get("tier", 0)) == 2)
	var rep: Variant = f.vida.get("rep")
	if rep is Dictionary and (rep as Dictionary).get("k") is Dictionary:
		n += int((rep["k"] as Dictionary).get("n", 0))
	elif RealWorld.is_real_fighter(f) and RealBouts.ufc_passage(w, f):
		n += 2
	_xp[f.id] = Vector2i(f.history.size(), n)
	return n


# --- Lutar em casa ----------------------------------------------------------------------------

## País → semanas das próximas noites da liga principal lá, fora dos Estados Unidos. O calendário do ano já se conhece.
static func casas(w: GameWorld) -> Dictionary:
	var out := {}
	if not Calendar.ufc_calendar(w):
		return out
	for wk in range(w.week + 2, w.week + 10 + ESPERA_CASA):
		var n := Calendar.noite(w, wk)
		if not n.is_empty() and String(n.nation) != "USA":
			if not out.has(n.nation):
				out[n.nation] = []
			out[n.nation].append(wk)
	return out


## Quanto esta noite chama o atleta, em semanas de fila: quem é do país passa na frente; quem tem card em casa logo depois
## prefere esperar por ele. No UFC, seis em cada dez lutadores de um card no Brasil são brasileiros.
static func chamado(f: Fighter, ev: FightEvent, homes: Dictionary) -> float:
	if _estreia(f) == ev.week:
		return 30.0
	if f.nation == ev.nation and ev.nation != "USA":
		return 34.0
	for wk: int in homes.get(f.nation, []):
		if wk > ev.week and wk - ev.week <= ESPERA_CASA:
			return -9.0
	return 0.0


# --- Aceitar ou não ---------------------------------------------------------------------------

## Por que `f` não quer `o` ("" aceita). Quem tem lugar a perder escolhe mais; quem vem de derrotas pega o que aparece; rival
## ninguém recusa. Sempre a mesma resposta até um dos dois lutar de novo.
static func recusa(w: GameWorld, f: Fighter, o: Fighter) -> String:
	if Rivalry.heat(w, f, o) >= 20.0:
		return ""
	var rf := w.rank_of(f)
	var ro := w.rank_of(o)
	var gap := (ro if ro >= 0 else 60) - (rf if rf >= 0 else 60)
	var p := 0.03
	var why := "sem_graca"
	if rf >= 1 and rf <= 15 and gap > 0:
		p += 0.035 * clampf(float(gap - 3), 0.0, 9.0)
		if o.streak >= 4 and gap >= 3:
			p += 0.14
			why = "perigoso"
	p -= Persona.accept_mod(f, gap, 1.25, false) * 0.7
	if Persona.has(f, "cauteloso"):
		p += 0.06
	if f.streak <= -2 or (rf < 0 or rf > 15) and ro >= 1 and ro <= 15:
		p *= 0.25
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, o.id, f.last_fight_week, o.last_fight_week, "aceita"])
	return why if r.randf() < clampf(p, 0.0, 0.5) else ""


## Anota a recusa. A que envolve gente do ranking vira assunto: o recusado cobra, e a história fica para quando os dois se
## encontrarem.
static func anota_recusa(w: GameWorld, f: Fighter, o: Fighter, why: String) -> void:
	var log: Array = w.site.get("recusas", [])
	for it: Dictionary in log:
		if int(it.f) == f.id and int(it.o) == o.id and w.week - int(it.w) < 20:
			return
	log.append({"w": w.week, "f": f.id, "o": o.id, "y": why})
	w.site["recusas"] = log.filter(func(it: Dictionary) -> bool: return w.week - int(it.w) < 30).slice(-40)
	var rf := w.rank_of(f)
	if rf < 1 or rf > 12 or w.week - int(w.event_counters.get("_recusa", -99)) < 3 or not (o.streak >= 2 or o.popularity >= 50.0):
		return
	w.event_counters["_recusa"] = w.week
	var i := absi(hash([f.id, o.id, w.week])) % 3
	var top := 5 if rf <= 8 else 10
	var lines: Array
	if why == "perigoso":
		lines = [I18n.t("A liga ofereceu %s a %s. A equipe respondeu que é risco demais por uma posição de menos."),
			I18n.t("%s está na lista que ninguém quer abrir: %s recusou a luta."),
			I18n.t("O nome de %s voltou da mesa de %s sem assinatura.")]
	else:
		lines = [I18n.t("A liga ofereceu %s, e %s disse não: só aceita alguém do top ") + "%d." % top,
			I18n.t("Nada de %s por enquanto. %s quer um nome acima no ranking."),
			I18n.t("A liga sugeriu %s. %s pediu outro nome.")]
	w.add_news("rivalidade", String(lines[i]) % [o.display_name(), f.display_name()], [f.id, o.id], w.is_user_fighter(f) or w.is_user_fighter(o))
	Rivalry.add(w, o, f, 9.0, I18n.t("a luta recusada"))
	if Persona.voice(o) != "reserva":
		var said: Array = [I18n.t("Mandaram o contrato. Ele não assinou. Eu continuo aqui.") if not f.is_female() else I18n.t("Mandaram o contrato. Ela não assinou. Eu continuo aqui."),
			I18n.t("Meu telefone está ligado. O dele, não.") if not f.is_female() else I18n.t("Meu telefone está ligado. O dela, não."),
			I18n.t("Ranking se defende lutando.")]
		Social.post(w, o, "provoca", String(said[i]), f, 1.4)


# --- Na noite e no noticiário -----------------------------------------------------------------

## 0 com ritmo de luta, 1 sem nenhum.
static func ferrugem(f: Fighter, wk: int) -> float:
	if f == null or f.last_fight_week <= -900:
		return 0.0
	return smoothstep(FERRUGEM.x, FERRUGEM.y, float(wk - f.last_fight_week))


## 0 até os 32, 1 dos 37 em diante: quanto da conta da idade ele já paga.
static func anos(age: int) -> float:
	return clampf((age - IDADE.x) / (IDADE.y - IDADE.x), 0.0, 1.0)


## O que o tempo parado, a falta de camp, a idade e os nocautes sofridos tiram de cada lado, no formato de Press.fight_mods.
static func mods(w: GameWorld, b: Bout) -> Array:
	var out: Array = [{}, {}]
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		if f == null:
			continue
		var age := w.age_of(f)
		_tira(out[i], SEM_RITMO, ferrugem(f, b.week))
		_tira(out[i], EM_CIMA, 1.0 if b.short_notice == f.id else 0.0)
		_tira(out[i], COM_IDADE, anos(age))
		_tira(out[i], {"queixo": -1.0}, Health.road(f, age))
	return out


static func _tira(m: Dictionary, table: Dictionary, k: float) -> void:
	if absf(k) > 0.02:
		for key: String in table:
			m[key] = snappedf(float(m.get(key, 0.0)) + float(table[key]) * k, 0.01)


# --- Sair da luta -----------------------------------------------------------------------------

## Lutas marcadas caem: lesão no camp, doença, visto, problema em casa, a balança. Quase três em cada dez lutas anunciadas pelo
## UFC mudam antes da noite. A liga procura um substituto (Promotions.replace) e, se não acha, tira a luta. Fica de fora quem é da
## equipe do jogador e quem luta contra ela; no papel de presidente as baixas são imprevistos da noite (FightWeek).
static func saidas(w: GameWorld) -> void:
	if w.is_president() and not ContenderSeries.manda(w):
		return
	var series := Promotions.expanded(w)
	for wk in range(w.week, w.week + 9):
		for ev: FightEvent in Calendar.events_in_week(w, wk):
			# Nas noites da liga, as baixas de quem preside são os imprevistos da semana da luta (FightWeek).
			if ev.done or ev.closed or not (ev.kind == "dwcs" and series or ev.tier == 2 and not w.is_president()):
				continue
			for bid: int in ev.bouts.duplicate():
				var b := w.bout(bid)
				if b == null or b.status != "marcada" or b.short_notice >= 0:
					continue
				var fa := w.fighter(b.a)
				var fb := w.fighter(b.b)
				if fa == null or fb == null or w.is_user_fighter(fa) or w.is_user_fighter(fb) or Reality.busy(fa) or Reality.busy(fb):
					continue
				for f: Fighter in [fa, fb]:
					if _sai(w, ev, b, f):
						break


static func _sai(w: GameWorld, ev: FightEvent, b: Bout, f: Fighter) -> bool:
	if not f.injury.is_empty():
		return false # A lesão que já existe decide sozinha se ele chega à noite (Career._check_injuries).
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, f.id, w.week, "sai da luta"])
	var cut := WeightPlan.cut_for(f, b.division)
	var p := SAIDA * clampf(1.0 + 0.03 * float(w.age_of(f) - 30), 0.75, 1.5) * (0.5 if b.title else (0.2 if ev.kind == "dwcs" else 1.0)) # Ninguém larga fácil a noite que decide a vida.
	if r.randf() >= p:
		return false
	var left := ev.week - w.week
	var ws: Array = []
	for k: String in SAIDA_MOTIVOS:
		var v := float(SAIDA_MOTIVOS[k])
		if k == "visto" and (f.nation == ev.nation or left < 1):
			v = 0.0
		elif k == "peso":
			v *= 6.0 if left == 0 and cut >= 0.10 else 0.0
		elif k == "doenca" and left > 2:
			v *= 0.3
		ws.append(v)
	match String(SAIDA_MOTIVOS.keys()[maxi(0, RngUtil.weighted_index(r, ws))]):
		"lesao":
			var pool: Array = ["costela", "mao", "ombro", "joelho_leve", "tornozelo", "corte"] if left <= 3 else ["ombro", "joelho", "mao", "hernia", "costela"]
			Health.injure(w, f, String(pool[r.randi_range(0, pool.size() - 1)]), "no camp")
			return f.bout_id != b.id
		"visto":
			f.rest_until = maxi(f.rest_until, ev.week + r.randi_range(1, 5))
			Career.cancel_bout(w, b, I18n.t("%s saiu por problema de visto") % f.display_name(), f.id)
		"doenca":
			f.rest_until = maxi(f.rest_until, w.week + r.randi_range(3, 6))
			Career.cancel_bout(w, b, I18n.t("%s saiu por doença") % f.display_name(), f.id)
		"peso":
			f.rest_until = maxi(f.rest_until, w.week + r.randi_range(4, 8))
			Career.cancel_bout(w, b, I18n.t("%s parou o corte de peso por ordem médica") % f.display_name(), f.id)
		_:
			f.rest_until = maxi(f.rest_until, w.week + r.randi_range(5, 14))
			Career.cancel_bout(w, b, I18n.t("%s saiu por motivo pessoal") % f.display_name(), f.id)
	return true


static func _conhecido(w: GameWorld, f: Fighter) -> bool:
	var rk := w.rank_of(f)
	return (rk >= 0 and rk <= 15) or f.popularity >= 50.0 or w.is_followed(f)


## Três semanas depois da luta o atleta conta que vai parar; duas semanas antes da volta, a história é a volta.
static func week(w: GameWorld) -> void:
	Health.old_wear(w)
	saidas(w)
	var said := 0
	for ev: FightEvent in Calendar.events_in_week(w, w.week - 3):
		if ev.tier != 2 or not ev.done:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "feita":
				continue
			for fid: int in [b.a, b.b]:
				var f := w.fighter(fid)
				if f == null or said >= 2 or w.is_user_fighter(f) or not _conhecido(w, f) or not Promotions.on_roster(w, f):
					continue
				var k := pausa(w, f)
				if k == "":
					continue
				said += 1
				w.add_news("baixa", I18n.t("%s avisa que só volta a lutar %s: %s.") % [f.display_name(), quando(w, volta(w, f)), motivo(w, f, k)], [f.id])
	for ev: FightEvent in Calendar.events_in_week(w, w.week + 2):
		if ev.tier != 2:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			for fid: int in [b.a, b.b]:
				var f := w.fighter(fid)
				var o := w.fighter(b.other(fid))
				if f == null or o == null or f.last_fight_week <= -900 or not _conhecido(w, f):
					continue
				var months := int((ev.week - f.last_fight_week) / 4.345)
				if months >= 12:
					w.add_news("anuncio", I18n.t("Depois de %d meses, %s volta contra %s %s.") % [months, f.display_name(), o.display_name(), Pauta.at(ev.name)], [f.id, o.id], w.is_user_fighter(f))
