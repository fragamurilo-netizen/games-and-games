extends RefCounted
## O camp vivido pelo atleta. A semana é um quadro de segunda a sábado, com duas sessões por dia. Cada sessão tem minutos
## e esforço (carga = minutos × esforço, como nas comissões de verdade) e empurra quatro coisas: gás, força, tempo de
## luta e leitura do rival. A carga constrói a forma devagar e cansa depressa: quem treina pesado até a véspera chega
## pesado, quem descansa cedo demais chega enferrujado. O pico tem de cair na noite da luta.
##
## Os números vêm de camps medidos (Kirk 2021: minutos e esforço por tipo de sessão, sparring no auge três ou quatro
## semanas antes, queda de dois terços da carga só na semana da luta) e de cortes de peso medidos (perto de 7% acima do
## limite a 72 horas da balança).
##
## Estado em `w.athlete.rt`: ctl (forma de fundo, 42 dias), atl (cansaço, 7 dias), gas, pow, sharp, read, kg, diet, hit
## (força do sparring), partner, bout, week, plan (6 × 2 sessões), play {sessão: nota}, log, war (semanas de sparring
## forte), sore (sessões perdidas).
const Day := preload("res://scripts/systems/gym_day.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const DAYS := ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"]
## n: nome no quadro; m: minutos; r: esforço (0 a 10); fx: o que empurra; gym: aparelhos da academia que valem por ela.
const SESSIONS := {
	"spar": {"n": "Sparring", "m": 75, "r": 8.0, "fx": {"sharp": 12.0, "gas": 4.0, "read": 2.0}, "gym": ["sparring"]},
	"tec": {"n": "Trocação", "m": 70, "r": 5.0, "fx": {"sharp": 2.6, "gas": 2.0}, "gym": ["saco", "manopla", "pera", "teto", "chutes"]},
	"queda": {"n": "Quedas", "m": 70, "r": 7.0, "fx": {"sharp": 2.6, "gas": 4.0, "pow": 2.0}, "gym": ["queda", "sprawl"]},
	"chao": {"n": "Chão", "m": 75, "r": 6.0, "fx": {"sharp": 2.0, "gas": 3.0}, "gym": ["chao"]},
	"rival": {"n": "Imitar o rival", "m": 60, "r": 5.0, "fx": {"read": 9.0, "sharp": 3.0}, "gym": ["manopla"]},
	"video": {"n": "Vídeo", "m": 45, "r": 1.0, "fx": {"read": 8.0}, "gym": ["video"]},
	"tiro": {"n": "Tiros", "m": 40, "r": 9.0, "fx": {"gas": 9.0}, "gym": ["corrida", "corda"]},
	"corre": {"n": "Corrida", "m": 50, "r": 4.0, "fx": {"gas": 5.0}, "gym": ["corrida", "corda"]},
	"forca": {"n": "Força", "m": 55, "r": 7.0, "fx": {"pow": 10.0}, "gym": ["forca"]},
	"solto": {"n": "Solto", "m": 40, "r": 2.0, "fx": {}, "gym": ["corda", "pera"]},
	"fisio": {"n": "Fisio", "m": 40, "r": 0.0, "fx": {}, "gym": [], "cost": 90.0},
	"off": {"n": "Descanso", "m": 0, "r": 0.0, "fx": {}, "gym": []},
}
const ORDER := ["spar", "tec", "queda", "chao", "rival", "video", "tiro", "corre", "forca", "solto", "fisio", "off"]
## Quanto cada coisa se perde por semana sem ninguém cuidar dela.
const FADE := {"gas": 0.07, "pow": 0.06, "sharp": 0.16, "read": 0.05}
const GAUGES := [["gas", "Gás"], ["pow", "Força"], ["sharp", "Tempo de luta"], ["read", "Leitura do rival"]]
## Força do sparring: [nome, quanto afia, carga, risco].
const HITS := [["Leve", 0.72, 0.75, 0.5], ["Vivo", 1.0, 1.0, 1.0], ["Guerra", 1.28, 1.3, 2.6]]
## Dieta: [nome, % do peso por semana, recuperação].
const DIETS := [["Solta", 0.10, 1.0], ["Na régua", -0.65, 1.0], ["Fechada", -1.15, 0.86]]
## Acima disto do limite, na segunda-feira da luta, a água não dá conta sem castigo.
const ENTRY := 0.055

## O quadro que o técnico escreve em cada fase.
const PLAN := {
	"base": [["tec", "forca"], ["queda", "corre"], ["chao", "tiro"], ["tec", "forca"], ["spar", "solto"], ["tiro", "off"]],
	"auge": [["rival", "forca"], ["spar", "video"], ["queda", "solto"], ["spar", "tiro"], ["rival", "chao"], ["spar", "off"]],
	"afia": [["rival", "forca"], ["spar", "video"], ["tec", "solto"], ["tiro", "fisio"], ["spar", "video"], ["corre", "off"]],
	"solta": [["tec", "video"], ["spar", "solto"], ["rival", "off"], ["tec", "solto"], ["tiro", "off"], ["solto", "off"]],
	"luta": [["tec", "solto"], ["solto", "off"], ["tec", "off"], ["solto", "off"], ["off", "off"], ["off", "off"]],
	"fora": [["tec", "forca"], ["queda", "corre"], ["chao", "off"], ["tec", "forca"], ["spar", "off"], ["corre", "off"]],
	"volta": [["solto", "off"], ["corre", "off"], ["tec", "fisio"], ["off", "off"], ["tec", "solto"], ["off", "off"]],
}
const PHASES := {"base": "Base", "auge": "Auge", "afia": "Afiar", "solta": "Soltar", "luta": "Semana da luta", "fora": "Evoluir", "volta": "Voltar inteiro"}


static func on(w: GameWorld, f: Fighter) -> bool:
	return w != null and w.role == "atleta" and f != null and w.is_user_fighter(f)


## A luta para a qual ele treina: a marcada ou, no circuito amador, o campeonato em que se inscreveu.
static func bout(w: GameWorld, f: Fighter) -> Bout:
	var b := Camp.bout_of(w, f)
	return b if b != null else Am.date(w, f)


## O adversário desta luta. No campeonato amador ninguém sabe antes do sorteio (só no interclubes).
static func rival(w: GameWorld, f: Fighter, b: Bout) -> Fighter:
	if b == null:
		return null
	return w.fighter(b.other(f.id)) if b.id >= 0 else Am.who(w, f, b.other(f.id))


static func state(w: GameWorld, f: Fighter) -> Dictionary:
	var s: Dictionary = w.athlete.get("rt", {})
	if s.is_empty():
		var base := lerpf(3.0, 4.6, clampf(f.condition / 100.0, 0.0, 1.0))
		s = {"ctl": base, "atl": base * 0.8, "gas": 38.0, "pow": 36.0, "sharp": 34.0, "read": 0.0, "kg": snappedf(WeightPlan.walk_kg(f), 0.1),
			"diet": -1, "hit": 1, "partner": -1, "bout": -1, "week": -1, "plan": [], "play": {}, "log": [], "war": 0, "sore": 0}
		w.athlete["rt"] = s
	var b := bout(w, f)
	var id := b.id if b != null else -1
	var foe := b.other(f.id) if b != null else -1
	if int(s.bout) == id and id >= 0 and int(s.get("foe", foe)) != foe:
		# Saiu um, entrou outro: o que ele estudou não serve mais.
		s["read"] = _known(w, f, foe) + float(s.read) * 0.15
		w.athlete["trocou"] = true
	elif int(s.bout) >= 0 and id < 0:
		var gone := w.bout(int(s.bout))
		if gone != null and gone.status == "cancelada" and not f.retired and w.week - int(s.get("since", w.week)) >= 3:
			w.athlete["caiu"] = true
	s["foe"] = foe
	if int(s.bout) != id:
		s["bout"] = id
		s["since"] = w.week
		s["log"] = []
		s["read"] = 0.0 if b == null else _known(w, f, b.other(f.id))
		s["diet"] = -1
		s["war"] = 0
		if b == null:
			s["partner"] = -1
	return s


## Quem já lutou com ele sai na frente na leitura.
static func _known(_w: GameWorld, f: Fighter, opp: int) -> float:
	return 24.0 if f.history.any(func(h: Dictionary) -> bool: return int(h.get("opp", -1)) == opp) else 0.0


# --- O quadro da semana ------------------------------------------------------------------------

static func phase(w: GameWorld, f: Fighter) -> String:
	return _phase_at(w, f, w.week)


static func _phase_at(w: GameWorld, f: Fighter, week: int) -> String:
	var b := bout(w, f)
	if b == null or b.week - week > Camp.WEEKS:
		var last := maxi(f.last_fight_week, int(Am.state(w).get("last", -999)))
		return "volta" if not f.injury.is_empty() or week - last in [1, 2] and last >= 0 else "fora"
	var left := b.week - week
	if left <= 0:
		return "luta"
	if left == 1:
		return "solta"
	if left == 2:
		return "afia"
	return "auge" if left <= 5 else "base"


## O que o técnico escreveria nesta semana: a fase, o que o rival faz de melhor e o que falta no atleta.
static func proposal(w: GameWorld, f: Fighter, week: int) -> Array:
	var ph := _phase_at(w, f, week)
	var out: Array = (PLAN[ph] as Array).duplicate(true)
	var b := bout(w, f)
	if b != null and ph in ["base", "auge", "afia"]:
		var opp := rival(w, f, b)
		if opp == null:
			# Campeonato: a chave só sai no dia. O que seria estudo de um vira treino para qualquer um.
			_swap(out, "rival", "queda")
			_swap(out, "rival", "chao")
			_swap(out, "video", "solto")
			_swap(out, "video", "solto")
		else:
			match Camp.counter_attr(opp):
				"def_queda":
					_swap(out, "chao", "queda")
					_swap(out, "corre", "queda")
				"def_finalizacao":
					_swap(out, "queda", "chao")
	elif ph == "fora":
		match String(f.training.get("focus", "equilibrado")):
			"wrestling":
				_swap(out, "tec", "queda")
			"jiujitsu":
				_swap(out, "tec", "chao")
			"fisico":
				_swap(out, "tec", "tiro")
			"striking":
				_swap(out, "chao", "tec")
	if Camp.contact_ok(f) and int(state(w, f).get("nospar", -1)) > week:
		_swap(out, "spar", "tec")
		_swap(out, "spar", "rival" if b != null else "tec")
		_swap(out, "spar", "corre")
	if not Camp.contact_ok(f):
		for d: Array in out:
			for i in 2:
				if String(d[i]) in ["spar", "queda", "chao"]:
					d[i] = "corre" if f.suspension > 0 else "solto"
	return out


static func _swap(plan: Array, from: String, to: String) -> void:
	for d: Array in plan:
		for i in 2:
			if String(d[i]) == from:
				d[i] = to
				return


## O quadro valendo agora. Semana nova, quadro novo do técnico.
static func plan(w: GameWorld, f: Fighter) -> Array:
	var s := state(w, f)
	if int(s.week) != w.week or (s.plan as Array).size() != 6:
		s["week"] = w.week
		s["plan"] = proposal(w, f, w.week)
		s["play"] = {}
		s["mine"] = false
	return s.plan


## Passa o quadro para o treino comum da semana (Development lê a intensidade; Camp, o estudo e o polimento).
static func sync(w: GameWorld, f: Fighter) -> void:
	if not on(w, f) or f.retired:
		return
	f.training["intensity"] = intensity(w, f)
	if not Camp.ensure(w, f).is_empty():
		f.camp["taper"] = false
		f.camp.erase("prev_int")
		f.camp["focus"] = "plano" if float(state(w, f).read) >= 35.0 else "forte"


## Por que esta sessão não cabe neste dia ("" = cabe).
static func block(w: GameWorld, f: Fighter, kind: String, day: int) -> String:
	var b := bout(w, f)
	var left := b.week - w.week if b != null else 99
	match kind:
		"spar":
			if not Camp.contact_ok(f):
				return I18n.t("Sem contato até a liberação médica.")
			if no_contact(w, f):
				return I18n.t("Sem sparring por ordem médica.")
			if left <= 0 or left == 1 and day >= 3:
				return I18n.t("Perto demais da luta.")
		"queda", "chao":
			if not Camp.contact_ok(f):
				return I18n.t("Sem contato até a liberação médica.")
			if left <= 0:
				return I18n.t("Perto demais da luta.")
		"rival", "video":
			if b == null:
				return I18n.t("Ainda não tem rival.")
			if rival(w, f, b) == null:
				return I18n.t("A chave só sai no dia.")
		"fisio":
			if w.user_team().balance < 90.0:
				return I18n.t("Sem dinheiro no fundo.")
	return ""


## Quantos sparrings tem no quadro desta semana.
static func spars(w: GameWorld, f: Fighter) -> int:
	var n := 0
	for d: Array in plan(w, f):
		n += d.count("spar")
	return n


static func no_contact(w: GameWorld, f: Fighter) -> bool:
	return not Camp.contact_ok(f) or int(w.athlete.get("rt", {}).get("nospar", -1)) > w.week


## Empurrão vindo de fora do quadro (histórias, imprevistos): soma direto no estado.
static func nudge(w: GameWorld, f: Fighter, fx: Dictionary) -> void:
	var s := state(w, f)
	for k: String in fx:
		match k:
			"sore":
				s["sore"] = clampi(int(s.sore) + int(fx[k]), 0, 12)
			"hit":
				s["hit"] = clampi(int(fx[k]), 0, 2)
				s["war"] = mini(int(s.war), 2)
			"kg":
				s["kg"] = maxf(limit(w, f) * 1.012, float(s.kg) + float(fx[k]))
			"atl":
				s["atl"] = maxf(0.5, float(s.atl) + float(fx[k]))
			_:
				s[k] = clampf(float(s.get(k, 0.0)) + float(fx[k]), 0.0, 100.0)


static func set_session(w: GameWorld, f: Fighter, day: int, slot: int, kind: String) -> void:
	var p := plan(w, f)
	if day < 0 or day >= p.size() or not SESSIONS.has(kind) or block(w, f, kind, day) != "":
		return
	p[day][slot] = kind
	state(w, f)["mine"] = true
	sync(w, f)


static func reset_plan(w: GameWorld, f: Fighter) -> void:
	var s := state(w, f)
	s["plan"] = proposal(w, f, w.week)
	s["mine"] = false
	s["diet"] = -1
	sync(w, f)


# --- Carga, forma e cansaço --------------------------------------------------------------------

static func load_of(s: Dictionary, kind: String) -> float:
	var e: Dictionary = SESSIONS[kind]
	return float(e.m) * float(e.r) / 100.0 * (float(HITS[int(s.hit)][2]) if kind == "spar" else 1.0)


static func week_load(s: Dictionary, rows: Array) -> float:
	var sum := 0.0
	for d: Array in rows:
		for k: String in d:
			sum += load_of(s, k)
	return sum


## A carga que este corpo aguenta por dia no auge. Gás e idade mandam.
static func capacity(w: GameWorld, f: Fighter) -> float:
	return lerpf(4.5, 6.0, clampf((f.a("cardio") - 35.0) / 55.0, 0.0, 1.0)) - 0.07 * maxf(0.0, w.age_of(f) - 32.0)


## Anda uma semana de um estado para o outro. `real` traz as sessões jogadas; sem isso, é previsão.
static func _walk(s: Dictionary, rows: Array, ctx: Dictionary, days := 7) -> void:
	var play: Dictionary = s.get("play", {}) if bool(ctx.get("real", false)) else {}
	var roof := float(ctx.get("cap", 5.5)) * 1.35
	var diet: Array = DIETS[int(ctx.diet)]
	var tired := clampf(float(s.atl) / maxf(1.0, float(s.ctl)), 0.4, 2.5)
	# Corpo no limite não aprende: a sessão vira sobrevivência.
	var learn := lerpf(1.0, 0.55, smoothstep(1.25, 1.75, tired)) * float(ctx.get("k", 1.0))
	for g: Array in GAUGES:
		s[g[0]] = float(s[g[0]]) * (1.0 - float(FADE[g[0]]))
	for i in days:
		var load_ := 0.0
		var rest := 0
		for k: String in (rows[i] if i < rows.size() else ["off", "off"]):
			load_ += load_of(s, k)
			rest += 1 if k in ["off", "solto", "fisio"] else 0
			var q := 1.0
			if play.has(k):
				# Quem fez a sessão na mão dá o tom das outras do mesmo tipo na semana.
				q = lerpf(0.72, 1.8, float(play[k]))
			elif bool(ctx.get("real", false)):
				q = 0.95
			var fx: Dictionary = SESSIONS[k].fx
			for key: String in fx:
				var plus := float(fx[key]) * q * learn
				if k == "spar":
					if key == "sharp":
						plus *= float(HITS[int(s.hit)][1]) * float(ctx.get("level", 1.0))
					elif key == "read":
						plus += 5.0 * float(ctx.get("fit", 0.0)) * q
				elif k == "rival" and key == "read":
					plus *= lerpf(0.8, 1.25, float(ctx.get("fit", 0.0)))
				var top := float(ctx.get("read_top", 100.0)) if key == "read" else 100.0
				s[key] = clampf(float(s[key]) + plus * maxf(0.0, 1.0 - float(s[key]) / top), 0.0, 100.0)
		var heal := 1.0 / 7.0 * (1.22 if rest >= 2 else 1.0) * float(diet[2])
		if (rows[i] as Array).has("fisio") if i < rows.size() else false:
			heal *= 1.25
		# Acima do que o corpo constrói, a carga só cansa.
		var useful := load_ if load_ <= roof else maxf(roof * 0.5, roof - (load_ - roof) * 0.6)
		s["ctl"] = float(s.ctl) + (useful - float(s.ctl)) / 42.0
		s["atl"] = float(s.atl) + (load_ - float(s.atl)) * heal
	if ctx.has("limit"):
		var burn := 0.0
		for d: Array in rows:
			for k: String in d:
				burn += 0.05 if k in ["corre", "tiro"] else 0.0
		var kg := float(s.kg) * (1.0 + (float(diet[1]) - burn) / 100.0)
		s["kg"] = clampf(kg, float(ctx.limit) * 1.012, float(ctx.walk) * 1.03)


## 0 a 1: quanto do melhor dele estaria de pé se a luta fosse agora.
static func form(w: GameWorld, f: Fighter, s: Dictionary) -> float:
	var fit := clampf(float(s.ctl) / capacity(w, f), 0.0, 1.05)
	var r := (float(s.ctl) - float(s.atl)) / maxf(1.0, float(s.ctl))
	var fresh := smoothstep(-0.35, 0.30, r) * lerpf(1.0, 0.82, smoothstep(0.55, 0.95, r))
	return clampf(fit * lerpf(0.58, 1.0, fresh), 0.0, 1.0)


## Cansaço em relação ao que ele já está acostumado: 1,0 é treino normal.
static func strain(s: Dictionary) -> float:
	return float(s.atl) / maxf(1.0, float(s.ctl))


static func _ctx(w: GameWorld, f: Fighter, real: bool) -> Dictionary:
	var s := state(w, f)
	var c := {"real": real, "diet": diet(w, f), "walk": WeightPlan.walk_kg(f)}
	var b := bout(w, f)
	c["limit"] = limit(w, f)
	c["cap"] = capacity(w, f)
	var q := Camp.coach_quality(w, f, w.user_team()) if b != null and not f.camp.is_empty() else Day.coach_quality(w)
	q = maxf(q, Day.coach_quality(w))
	c["k"] = (0.82 + q / 280.0) * Day.bond_k(w) * Persona.train_k(f)
	c["read_top"] = clampf(58.0 + q * 0.45, 60.0, 100.0)
	var p := w.fighter(int(s.partner))
	if p != null and b != null:
		c["fit"] = likeness(p, rival(w, f, b))
		c["level"] = lerpf(0.86, 1.14, clampf((p.level() - f.level() + 10.0) / 20.0, 0.0, 1.0))
	return c


## A semana fechou. Roda antes de a data virar.
static func close_week(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w, f)
	var rows := plan(w, f)
	var b := bout(w, f)
	var was := form(w, f, s)
	var kg := float(s.kg)
	rows = _without(rows, lost(w, f))
	s["sore"] = 0
	if bool(s.get("hired", false)) and not f.camp.is_empty() and not bool(f.camp.get("spar", false)):
		# O fundo não pagou a semana: quem veio de fora foi embora.
		s["partner"] = -1
		s["hired"] = false
	var cost := 0.0
	var wars := 0
	for d: Array in rows:
		cost += 90.0 * d.count("fisio")
		wars += d.count("spar") if int(s.hit) == 2 else 0
	if cost > 0.0 and w.user_team().balance >= cost:
		w.user_team().add_money(w.week, "Fisioterapia", -cost)
	_walk(s, rows, _ctx(w, f, true))
	if b == null:
		# Sem luta, a leitura some e o peso volta para o de sempre.
		s["read"] = 0.0
		s["kg"] = snappedf(lerpf(float(s.kg), WeightPlan.walk_kg(f), 0.35), 0.1)
	s["kg"] = snappedf(float(s.kg), 0.1)
	s["war"] = clampi(int(s.war) + wars - (1 if wars == 0 else 0), 0, 9)
	# O cansaço do quadro é o mesmo que o resto do jogo enxerga.
	var aim := clampf(100.0 - 62.0 * maxf(0.0, strain(s) - 0.82), 42.0, 100.0)
	if f.injury.is_empty():
		f.condition = clampf(lerpf(f.condition, aim, 0.65), 0.0, 100.0)
	var row := {"w": w.week, "load": snappedf(week_load(s, rows), 0.1), "form": snappedf(form(w, f, s), 0.001), "kg": s.kg,
		"d": snappedf(form(w, f, s) - was, 0.001), "dkg": snappedf(float(s.kg) - kg, 0.1)}
	var lg: Array = s.log
	lg.append(row)
	s["log"] = lg.slice(maxi(0, lg.size() - 12))
	return row


## As sessões que o corpo não vai deixar fazer nesta semana (gripe, costela, sono): [[dia, turno], ...].
static func lost(w: GameWorld, f: Fighter) -> Array:
	var s := state(w, f)
	var left := int(s.get("sore", 0))
	var out: Array = []
	var rows := plan(w, f)
	for d in rows.size():
		for i in 2:
			if left > 0 and load_of(s, String(rows[d][i])) > 2.5:
				out.append([d, i])
				left -= 1
	return out


static func _without(rows: Array, gone: Array) -> Array:
	if gone.is_empty():
		return rows
	var out := rows.duplicate(true)
	for g: Array in gone:
		out[g[0]][g[1]] = "off"
	return out


## Uma sessão feita com o jogador na mão vale pela do quadro (e rende mais quando é boa).
static func played(w: GameWorld, f: Fighter, station: String, score: float) -> String:
	if not on(w, f):
		return ""
	var rows := plan(w, f)
	var play: Dictionary = state(w, f).play
	for k: String in ORDER:
		if station in (SESSIONS[k].gym as Array) and rows.any(func(d: Array) -> bool: return d.has(k)) and not play.has(k):
			play[k] = snappedf(score, 0.01)
			return k
	return ""


## Intensidade para o treino comum da semana (Development), tirada da carga do quadro.
static func intensity(w: GameWorld, f: Fighter) -> int:
	var l := week_load(state(w, f), plan(w, f))
	return 0 if l < 24.0 else (1 if l < 38.0 else 2)


## Multiplicador do risco de lesão no treino: carga que sobe de repente e sparring de guerra machucam.
static func risk_k(w: GameWorld, f: Fighter) -> float:
	var s := state(w, f)
	var rows := plan(w, f)
	var ahead := week_load(s, rows) / 7.0 / maxf(1.0, float(s.ctl))
	var spars := 0
	for d: Array in rows:
		spars += d.count("spar")
	var hit := 1.0 + 0.12 * spars * float(HITS[int(s.hit)][3])
	return lerpf(0.7, 3.2, smoothstep(0.9, 1.9, ahead)) * hit


# --- Para onde isto vai ------------------------------------------------------------------------

## A forma semana a semana até a luta com o quadro de hoje e o do técnico daqui para a frente:
## [{"w", "form", "kg", "s"}], a última linha é a noite. `now` experimenta outro quadro nesta semana.
static func forecast(w: GameWorld, f: Fighter, now: Array = []) -> Array:
	var b := bout(w, f)
	if b == null:
		return []
	var s := state(w, f).duplicate(true)
	var ctx := _ctx(w, f, false)
	var out: Array = []
	for wk in range(w.week, b.week + 1):
		var rows := _without(plan(w, f) if now.is_empty() else now, lost(w, f)) if wk == w.week else proposal(w, f, wk)
		# O que já foi feito na academia esta semana conta com a nota que teve.
		ctx["real"] = wk == w.week
		if wk == b.week:
			# Da segunda à sexta: a luta é no sábado.
			_walk(s, rows, ctx, 5)
		else:
			ctx["diet"] = diet_for(float(s.kg), float(ctx.limit), b.week - wk, room(w, f)) if int(state(w, f).diet) < 0 else int(state(w, f).diet)
			_walk(s, rows, ctx)
		out.append({"w": wk, "form": form(w, f, s), "kg": float(s.kg), "s": s.duplicate()})
	return out


## Como ele fecha esta semana com este quadro.
static func after(w: GameWorld, f: Fighter, now: Array = []) -> Dictionary:
	var s := state(w, f).duplicate(true)
	_walk(s, _without(plan(w, f) if now.is_empty() else now, lost(w, f)), _ctx(w, f, true))
	s["form"] = form(w, f, s)
	return s


## Uma palavra para o jeito que ele chega na noite.
static func arrival(w: GameWorld, f: Fighter, s: Dictionary) -> String:
	var top := form(w, f, s)
	if strain(s) >= 1.08:
		return I18n.t("Pesado")
	if top >= 0.80:
		return I18n.t("Voando")
	if top >= 0.68:
		return I18n.t("No ponto")
	if float(s.sharp) < 30.0 or strain(s) < 0.3:
		return I18n.t("Enferrujado")
	return I18n.t("Inteiro") if top >= 0.55 else I18n.t("Sem ritmo")


## Como ele chega na noite. Na semana da luta já é quase certeza.
static func night(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w, f).duplicate(true)
	var b := bout(w, f)
	if b != null:
		var ctx := _ctx(w, f, false)
		for wk in range(w.week, b.week + 1):
			ctx["real"] = wk == w.week
			_walk(s, _without(plan(w, f), lost(w, f)) if wk == w.week else proposal(w, f, wk), ctx, 5 if wk == b.week else 7)
	s["form"] = form(w, f, s)
	return s


## O que o camp dá (ou cobra) na luta. Na mesma régua de `Camp.mods`, com o pior e o melhor mais afastados.
static func mods(w: GameWorld, f: Fighter, opp: Fighter, _b: Bout) -> Dictionary:
	return mods_of(w, f, opp, night(w, f))


static func mods_of(w: GameWorld, f: Fighter, opp: Fighter, s: Dictionary) -> Dictionary:
	var top := float(s.form)
	var gas := float(s.gas) / 100.0
	var power := float(s.pow) / 100.0
	var sharp := float(s.sharp) / 100.0
	var read := float(s.read) / 100.0
	var m := {"cardio": 4.6 * gas * top - 1.6 * (1.0 - smoothstep(0.25, 0.6, top)),
		"velocidade": 1.8 * top * sharp, "potencia": 1.8 * power * top, "forca": 1.8 * power * top,
		"defesa": 2.8 * sharp * top - 1.5 * (1.0 - smoothstep(0.12, 0.34, sharp)), "movimentacao": 1.6 * sharp * top,
		"qi": 3.6 * read}
	var ca := Camp.counter_attr(opp)
	m[ca] = float(m.get(ca, 0.0)) + 3.8 * read
	var worn := strain(s)
	if worn > 1.05:
		m["cardio"] = float(m.cardio) - 7.0 * (worn - 1.05)
		m["queixo"] = -4.0 * (worn - 1.05)
	if int(s.war) >= 3:
		m["queixo"] = float(m.get("queixo", 0.0)) - 0.5 * (int(s.war) - 2)
	# O que cada campo de fora ensina, pelo tempo que ele passou lá.
	var at: Dictionary = f.camp.get("at", {})
	for pl: String in at:
		if Camp.PLACES.has(pl) and pl != "casa":
			var share := clampf(float(at[pl]) / float(Camp.WEEKS - Camp.TAPER_WEEKS), 0.0, 1.0)
			for a: String in Camp.PLACES[pl]["bonus"]:
				m[a] = float(m.get(a, 0.0)) + float(Camp.PLACES[pl]["bonus"][a]) * share * top
	# Gente da casa dele na arquibancada.
	var crowd: int = preload("res://scripts/systems/athlete_story.gd").stands(w, Camp.bout_of(w, f)).size() if Camp.bout_of(w, f) != null else 0
	if crowd > 0:
		m["coracao"] = float(m.get("coracao", 0.0)) + minf(3.5, 1.4 + 0.7 * crowd)
	for a: String in m.keys():
		m[a] = snappedf(float(m[a]), 0.1)
		if absf(float(m[a])) < 0.05:
			m.erase(a)
	return m


# --- Peso --------------------------------------------------------------------------------------

static func limit(w: GameWorld, f: Fighter) -> float:
	var b := Camp.bout_of(w, f)
	return WeightPlan.scale_limit(b, Promotions.rules_for_bout(w, b)) if b != null else WeightPlan.limit_of(f.division)


## Quanto ainda pode passar do limite na segunda-feira da luta. No amador a balança é na manhã da luta: quase nada.
static func room(w: GameWorld, f: Fighter) -> float:
	return ENTRY if Camp.bout_of(w, f) != null or Am.date(w, f) == null else Am.EASY + 0.01


const HABITS := ["relaxado", "controlado", "rigido"]


## A dieta valendo: a que ele escolheu ou a mais leve que ainda chega. Longe do camp é o hábito dele.
static func diet(w: GameWorld, f: Fighter) -> int:
	var s := state(w, f)
	var b := bout(w, f)
	if b == null or b.week - w.week > Camp.WEEKS:
		return maxi(0, HABITS.find(f.diet))
	if int(s.diet) >= 0:
		return int(s.diet)
	return diet_for(float(s.kg), limit(w, f), b.week - w.week, room(w, f))


static func set_diet(w: GameWorld, f: Fighter, i: int) -> void:
	var b := bout(w, f)
	if b == null or b.week - w.week > Camp.WEEKS:
		WeightPlan.set_diet(w, f, HABITS[clampi(i, 0, 2)])
	else:
		state(w, f)["diet"] = clampi(i, 0, 2)


static func diet_for(kg: float, top: float, weeks: int, over := ENTRY) -> int:
	if weeks <= 0:
		return 1
	var need := (kg - top * (1.0 + over)) / maxf(kg, 1.0) / weeks * 100.0
	return 2 if need > 0.85 else (1 if need > 0.02 else 0)


## Quanto ele deveria pesar no fim desta semana para chegar na segunda-feira da luta sem susto.
static func target(w: GameWorld, f: Fighter, week: int) -> float:
	var b := bout(w, f)
	if b == null:
		return WeightPlan.walk_kg(f)
	var top := limit(w, f) * (1.0 + room(w, f))
	var from := WeightPlan.walk_kg(f)
	var t := clampf(1.0 - float(b.week - week) / float(Camp.WEEKS), 0.0, 1.0)
	return maxf(top, lerpf(from, top, t)) if from > top else from


## Quanto ainda precisa sair na segunda-feira da luta, em fração do limite.
static func need(w: GameWorld, f: Fighter) -> float:
	var s := state(w, f)
	var top := limit(w, f)
	var b := bout(w, f)
	var kg := float(s.kg)
	if b != null and b.week > w.week:
		kg = float((forecast(w, f).back() as Dictionary).kg)
	return maxf(0.0, (kg - top) / top)


## O mesmo número na régua que o resto do jogo usa para o corte (acima de 12% é perigoso).
static func danger(w: GameWorld, f: Fighter) -> float:
	return need(w, f) + 0.03


## A balança dele: o corte jogado na semana da luta ou, sem ele, o que o corpo aguentaria sozinho.
static func scale(w: GameWorld, f: Fighter, b: Bout, top: float, rule: String) -> Dictionary:
	var done: Dictionary = f.camp.get("balanca", {})
	if not done.is_empty() and int(done.get("bout", -1)) == b.id:
		return done
	var s := state(w, f)
	var v := maxf(0.0, (float(s.kg) - top) / top)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, f.id, "corte"])
	var hard := 1.6 if rule == "mesmo_dia" else (1.35 if rule == "hidratacao" else 1.0)
	var miss := clampf((v * hard - 0.058) * 8.0 * Persona.weight_k(f), 0.004, 0.8)
	var kg := top - r.randf_range(0.0, 0.3)
	if v <= 0.0:
		kg = minf(float(s.kg), top)
	elif r.randf() < miss:
		kg = top + top * v * r.randf_range(0.12, 0.5)
	return {"bout": b.id, "kg": snappedf(kg, 0.1), "harsh": harsh_of(v * hard), "auto": true}


## O preço do corte na luta (em `Career.weigh_in`: fôlego -90 por ponto, queixo -40 por ponto).
static func harsh_of(v: float) -> float:
	return maxf(0.0, v - 0.04) * 0.9


# --- Parceiro ----------------------------------------------------------------------------------

## 0 a 1: quanto um luta parecido com o outro (base, altura, lado e o que faz de melhor).
static func likeness(p: Fighter, opp: Fighter) -> float:
	if p == null or opp == null:
		return 0.0
	var v := 0.0
	if Camp.strong_attrs(p) == Camp.strong_attrs(opp):
		v += 0.42
	elif Camp.strong_attrs(p)[0] == Camp.strong_attrs(opp)[0]:
		v += 0.25
	if p.base == opp.base:
		v += 0.22
	v += 0.16 if p.southpaw == opp.southpaw else 0.0
	v += 0.20 * clampf(1.0 - absf(p.height_cm - opp.height_cm) / 14.0, 0.0, 1.0)
	return clampf(v, 0.0, 1.0)


static func likeness_word(v: float) -> String:
	return I18n.t("É a cara do rival") if v >= 0.75 else (I18n.t("Luta parecido") if v >= 0.5 else (I18n.t("Lembra um pouco") if v >= 0.28 else I18n.t("Luta diferente")))


## Quem pode treinar com ele: a turma da casa e dois que aceitam vir de fora (pagos por semana). [{"f", "fit", "cost"}]
static func partners(w: GameWorld, f: Fighter) -> Array:
	var b := bout(w, f)
	var opp := rival(w, f, b)
	var out: Array = []
	for m: Fighter in Day.mates(w, f, 12):
		if Camp.contact_ok(m):
			out.append({"f": m, "fit": likeness(m, opp), "cost": 0.0})
	out.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a.fit) > float(c.fit))
	out = out.slice(0, 4)
	if opp != null:
		var home := Day.home(w)
		var far: Array = []
		for o: Fighter in w.in_division(f.division):
			if o.id in [f.id, opp.id] or o.retired or o.bout_id >= 0 or not Camp.contact_ok(o) or o.level() > f.level() + 7 or o.level() < f.level() - 16 or home != null and o.team_id == home.id or o.team_id == opp.team_id:
				continue
			far.append({"f": o, "fit": likeness(o, opp), "cost": snappedf(maxf(60.0, Camp._show(w, f) * 0.012) * (1.0 + maxf(0.0, o.level() - f.level() + 6.0) * 0.06), 10.0)})
		far.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a.fit) - float(a.cost) * 0.00001 > float(c.fit) - float(c.cost) * 0.00001)
		out.append_array(far.slice(0, 2))
	return out


static func set_partner(w: GameWorld, f: Fighter, id: int, outside: bool) -> void:
	var s := state(w, f)
	s["fee"] = 0.0
	if outside:
		for r: Dictionary in partners(w, f):
			if (r.f as Fighter).id == id:
				s["fee"] = float(r.cost)
	s["partner"] = id
	if not f.camp.is_empty():
		# Quem vem de fora é pago pelo mesmo caminho do sparring contratado.
		f.camp["spar"] = outside
	s["hired"] = outside


## O técnico escolhe alguém da casa quando ninguém foi escolhido.
static func partner(w: GameWorld, f: Fighter) -> Fighter:
	var s := state(w, f)
	var p := w.fighter(int(s.partner))
	if p != null and not p.retired and Camp.contact_ok(p) and p.id != f.id:
		return p
	var rows := partners(w, f).filter(func(r: Dictionary) -> bool: return float(r.cost) <= 0.0)
	if rows.is_empty():
		s["partner"] = -1
		return null
	s["partner"] = (rows[0].f as Fighter).id
	s["hired"] = false
	return rows[0].f


# --- O que o técnico vê ------------------------------------------------------------------------

static func body_word(s: Dictionary) -> String:
	var v := strain(s)
	if v >= 1.55:
		return I18n.t("No limite")
	if v >= 1.22:
		return I18n.t("Pesado")
	if v >= 0.85:
		return I18n.t("No ponto de treino")
	return I18n.t("Solto")


## Uma frase sobre o que mais precisa de atenção hoje.
static func eye(w: GameWorld, f: Fighter) -> String:
	var s := state(w, f)
	var b := bout(w, f)
	var left := b.week - w.week if b != null else 99
	var rows := plan(w, f)
	var spars := 0
	for d: Array in rows:
		spars += d.count("spar")
	var load_now := week_load(s, rows) / 7.0
	if not f.injury.is_empty():
		return I18n.t("Primeiro o corpo. O resto espera.")
	if left == 0:
		if not b.weigh.is_empty():
			return I18n.t("Passou pela balança. Agora come, bebe e dorme.") if not (b.weigh.get("missed", []) as Array).has(f.id) else I18n.t("O peso ficou para trás. Ganha a luta e a gente conversa.")
		if need(w, f) > room(w, f) * 1.25:
			return I18n.t("Tem água demais para sair até a balança. Ninguém solta a sua mão agora.")
		return I18n.t("O trabalho está feito. Agora é guardar a mão e bater o peso.")
	if strain(s) >= 1.5 and load_now > float(s.ctl) * 0.95:
		return I18n.t("Você está se arrastando. Ou tira sessão do quadro, ou o corpo tira por você.")
	if load_now > float(s.ctl) * 1.6:
		return I18n.t("É carga demais de uma vez. Assim alguém sai daqui de muleta.")
	if b == null:
		return I18n.t("Sem luta marcada. Hora de aprender coisa nova.") if float(s.ctl) > 3.0 else I18n.t("Parado faz tempo. Volta devagar, mas volta.")
	if left >= 1 and left <= Camp.WEEKS and float(s.kg) > target(w, f, w.week) * 1.015:
		return I18n.t("A balança está atrasada. Se deixar para a última semana, ela cobra com juros.")
	if left == 1 and load_now > float(s.ctl) * 0.95:
		return I18n.t("Agora é soltar. Ninguém ganha luta na última semana, só perde.")
	if left >= 2 and left <= 5 and spars <= 1:
		return I18n.t("Pouco sparring. Saco não devolve soco.")
	if left <= 4 and float(s.read) < 34.0:
		return I18n.t("Você ainda não sabe como ele luta. Vídeo e gente imitando, já.")
	if int(s.war) >= 4:
		return I18n.t("Guarda a cabeça para a luta. Chega de guerra no treino.")
	if left <= Camp.WEEKS and left >= 3 and load_now < float(s.ctl) * 0.7:
		return I18n.t("Está leve demais para esta altura do camp.")
	var end: Array = forecast(w, f)
	if not end.is_empty() and float(end.back().form) >= 0.82:
		return I18n.t("Do jeito que vai, você chega voando na noite.")
	return I18n.t("Está no caminho. Faz o que está no quadro e dorme cedo.")
