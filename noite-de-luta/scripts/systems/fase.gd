class_name Fase
extends RefCounted
## As fases da carreira. Ninguém sobe nem desce em linha reta: o garoto troca de academia e dá um
## salto, o campeão se acomoda, o invicto não digere a primeira derrota, o veterano renasce com
## outro treinador e o queixo que já levou quatro nocautes não volta mais. Cada fase tem causa,
## começo e fim, mexe no treino e na noite da luta, e vira assunto do Combate.
##
## f.vida["fase"] = {"k": fase, "s": semana em que começou, "e": semana em que acaba, "c": causa, "o": id do
##                   adversário ou da equipe da causa}
## f.vida["arco"] = [[semana, fase, causa, nível, id]] (as últimas ARC_KEEP viradas)
## f.vida["sens"] = {"s": semana, "st": "alta|ok|caiu", "e": semana do desfecho, "o": quem decidiu}
##
## Sorteio próprio (semente do mundo, luta ou semana, atleta): nada aqui toca no `w.rng`. As contas
## seguem o que se mede no UFC: o auge aos 30, três anos e meio entre o auge e a última luta, e o
## nocauteado de carteirinha que cai de novo no dobro das vezes (docs/FASES_CARREIRA.md).

const ARC_KEEP := 14
## tom, semanas de duração, treino, envelhecimento e o que muda na noite da luta.
const KINDS := {
	"salto": {"tone": 1, "wk": [22, 40], "train": 2.0, "age": 0.8, "mods": {"qi": 1.5}},
	"voando": {"tone": 1, "wk": [14, 30], "train": 1.1, "age": 0.9, "mods": {"coracao": 2.5, "qi": 2.0, "velocidade": 1.5}},
	"renasceu": {"tone": 1, "wk": [36, 70], "train": 1.4, "age": 0.3, "mods": {"cardio": 4.0, "velocidade": 2.5, "queixo": 2.0, "qi": 2.0}},
	"ma_fase": {"tone": -1, "wk": [20, 44], "train": 0.85, "age": 1.0, "mods": {"qi": -2.5, "coracao": -2.0, "defesa": -1.5, "velocidade": -1.0}},
	"acomodou": {"tone": -1, "wk": [26, 48], "train": 0.5, "age": 1.15, "mods": {"cardio": -5.0, "velocidade": -2.0, "qi": -1.0}},
	"estagnou": {"tone": -1, "wk": [30, 60], "train": 0.4, "age": 1.0, "mods": {"qi": -1.5}},
	"desgaste": {"tone": -1, "wk": [60, 110], "train": 0.8, "age": 1.6, "mods": {"queixo": -4.0, "velocidade": -1.5}},
	"cabeca": {"tone": -1, "wk": [10, 24], "train": 0.7, "age": 1.0, "mods": {"qi": -3.0, "coracao": -2.0, "cardio": -2.0}},
}
const NAMES := {"salto": "Em evolução", "voando": "Voando", "renasceu": "Renascimento", "ma_fase": "Má fase",
	"acomodou": "Acomodado", "estagnou": "Estagnado", "desgaste": "Desgaste", "cabeca": "Cabeça longe"}
const NAMES_F := {"acomodou": "Acomodada", "estagnou": "Estagnada"}
## A sensação tem até um ano e meio para confirmar.
const SENS_WEEKS := 78
const SENS_MAX := 7


static func _rng(w: GameWorld, f: Fighter, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "fase", f.id, salt])
	return r


# --- Leitura ----------------------------------------------------------------------------------

static func of(f: Fighter) -> Dictionary:
	return f.vida.get("fase", {})


static func kind(f: Fighter) -> String:
	return String((f.vida["fase"] as Dictionary).get("k", "")) if f.vida.has("fase") else ""


static func tone(f: Fighter) -> int:
	return int((KINDS.get(kind(f), {}) as Dictionary).get("tone", 0))


static func label(f: Fighter) -> String:
	var k := kind(f)
	return name_of(f, k) if k != "" else ""


static func name_of(f: Fighter, k: String) -> String:
	return I18n.t(String(NAMES_F.get(k, NAMES[k]) if f.is_female() else NAMES[k]))


static func train_k(f: Fighter) -> float:
	return float((KINDS.get(kind(f), {}) as Dictionary).get("train", 1.0)) if f.vida.has("fase") else 1.0


static func age_k(f: Fighter) -> float:
	return float((KINDS.get(kind(f), {}) as Dictionary).get("age", 1.0)) if f.vida.has("fase") else 1.0


static func fight_mods(f: Fighter) -> Dictionary:
	return fight_mods_of(kind(f)) if f.vida.has("fase") else {}


static func fight_mods_of(k: String) -> Dictionary:
	return (KINDS.get(k, {}) as Dictionary).get("mods", {})


## A causa em uma frase, do jeito que a equipe contaria.
static func why(w: GameWorld, f: Fighter) -> String:
	var p := of(f)
	return cause_text(w, f, String(p.get("k", "")), String(p.get("c", "")), int(p.get("o", -1))) if not p.is_empty() else ""


static func cause_text(w: GameWorld, f: Fighter, k: String, c: String, oid: int) -> String:
	var o := w.fighter(oid)
	var rival := o.short_name() if o != null else I18n.t("o último rival")
	var t := w.team(oid)
	var gym := t.name if t != null else I18n.t("a nova equipe")
	match "%s:%s" % [k, c]:
		"salto:academia":
			return I18n.t("A mudança para a %s abriu o jogo.") % gym
		"salto:derrota":
			return I18n.t("A derrota para %s mudou o jeito de treinar.") % rival
		"salto:tarde":
			return I18n.t("Amadureceu depois dos 30 e o jogo encaixou agora.")
		"salto:camp":
			return I18n.t("O camp fora de casa abriu o jogo.")
		"salto:jovem":
			return I18n.t("O que treinava há anos começou a sair na luta.")
		"voando:serie":
			return I18n.t("Tudo entra: a confiança das últimas vitórias está no jogo.")
		"voando:cinturao":
			return I18n.t("Lutar com o cinturão na cintura fez bem.") if int(w.champions.get(f.division, -1)) == f.id else I18n.t("A conquista deu confiança.")
		"renasceu:academia":
			return I18n.t("Achou outra vida na %s.") % gym
		"renasceu:zebra":
			return I18n.t("A vitória sobre %s devolveu a confiança.") % rival
		"ma_fase:queda":
			return I18n.t("Ainda não digeriu a derrota para %s.") % rival
		"ma_fase:serie":
			return I18n.t("As derrotas seguidas pesam antes de o árbitro começar a luta.")
		"acomodou:cinturao":
			return I18n.t("Muita festa e pouca academia desde o cinturão.")
		"acomodou:dinheiro":
			return I18n.t("A vida boa chegou e o treino das seis da manhã sumiu.")
		"estagnou:igual":
			return I18n.t("Os rivais já conhecem o jogo e nada novo apareceu.")
		"desgaste:nocautes":
			return I18n.t("Os nocautes sofridos cobraram a conta: o queixo não é mais o mesmo.")
		"desgaste:idade":
			return I18n.t("O corpo não recupera mais como antes.")
		"cabeca:familia":
			return I18n.t("A cabeça está em casa, não na academia.")
		"cabeca:contrato":
			return I18n.t("Pediu para sair, ficou, e o treino virou expediente.")
		"cabeca:justica":
			return I18n.t("O processo na justiça toma o lugar do treino.")
	return ""


static func arc(f: Fighter) -> Array:
	return f.vida.get("arco", [])


static func months(w: GameWorld, f: Fighter) -> int:
	return maxi(0, roundi(float(w.week - int(of(f).get("s", w.week))) / 4.35))


# --- Começo e fim -----------------------------------------------------------------------------

static func start(w: GameWorld, f: Fighter, k: String, cause: String, oid: int = -1, r: RandomNumberGenerator = null) -> void:
	if r == null:
		r = _rng(w, f, "inicio" + k)
	var wk: Array = KINDS[k]["wk"]
	f.vida["fase"] = {"k": k, "s": w.week, "e": w.week + r.randi_range(int(wk[0]), int(wk[1])), "c": cause, "o": oid}
	var log_a: Array = f.vida.get("arco", [])
	log_a.append([w.week, k, cause, f.level(), oid])
	f.vida["arco"] = log_a.slice(maxi(0, log_a.size() - ARC_KEEP))
	match k:
		"salto":
			# O teto que ninguém via: quem desperta tarde sobe mais.
			f.potential = minf(97.0, f.potential + (r.randf_range(2.5, 6.0) if cause == "tarde" else r.randf_range(0.8, 3.2)))
		"estagnou":
			f.potential = maxf(float(f.level()), f.potential - r.randf_range(1.0, 3.5))
		"desgaste":
			var drops := {"queixo": r.randi_range(3, 7), "velocidade": r.randi_range(1, 3), "movimentacao": r.randi_range(1, 2)} if cause == "nocautes" \
				else {"velocidade": r.randi_range(1, 3), "cardio": r.randi_range(1, 3)}
			for a: String in drops:
				var before := f.a(a)
				f.attrs[a] = maxf(minf(15.0, before), before - float(drops[a]))
				Evolution.note(w, f, a, f.a(a) - before, "sequela" if cause == "nocautes" else "idade")
	if w.is_user_fighter(f):
		w.add_news("equipe", "%s: %s. %s" % [f.display_name(), label(f).to_lower(), why(w, f)], [f.id], true)
	elif w.is_followed(f):
		w.add_news("carreira", "%s: %s. %s" % [f.display_name(), label(f).to_lower(), why(w, f)], [f.id], true)


static func finish(w: GameWorld, f: Fighter, by_win: bool = false) -> void:
	var old := kind(f)
	f.vida.erase("fase")
	if old == "ma_fase" and by_win and w.is_user_fighter(f):
		w.add_news("equipe", I18n.t("%s vence e deixa a má fase para trás.") % f.display_name(), [f.id])


# --- Depois da luta ---------------------------------------------------------------------------

## Vitórias em série antes da última luta (o que estava em jogo quando perdeu).
static func run_before(f: Fighter) -> int:
	var n := 0
	for i in range(f.history.size() - 2, -1, -1):
		var res := String((f.history[i] as Dictionary).get("res", ""))
		if res == "V":
			n += 1
		elif res != "SR":
			return n
	return n + maxi(0, f.pre_streak)


static func ko_losses(f: Fighter) -> int:
	return int(f.record.get("ko_l", 0))


static func after_fight(w: GameWorld, f: Fighter, o: Fighter, b: Bout, res_code: String, method: String, champ_before: int, rank_me: int, rank_opp: int) -> void:
	if not f.is_pro() or f.retired or res_code == "SR":
		return
	var r := _rng(w, f, b.id)
	var p := Persona.profile(f)
	var age := w.age_of(f)
	var now := kind(f)
	var ko := method in ["KO", "TKO"]
	if res_code == "V":
		_sens_win(w, f, o, b, rank_opp)
		var upset := (rank_opp >= 0 and rank_opp <= 15 and (rank_me < 0 or rank_opp < rank_me - 2)) or o.rating > f.rating + 60.0
		if now in ["ma_fase", "cabeca", "estagnou"]:
			if r.randf() < (0.85 if now != "estagnou" else (0.6 if upset or f.streak >= 3 else 0.2)):
				finish(w, f, true)
				now = ""
		if now == "acomodou" and r.randf() < 0.25:
			finish(w, f, true)
			now = ""
		if now != "":
			return
		if b.title and champ_before != f.id:
			# O cinturão muda a vida: uns se acomodam, outros crescem.
			var lazy := 0.36 - float(p.discipline) * 0.34 + (0.12 if Persona.has(f, "festeiro") else 0.0) + (0.05 if Persona.has(f, "showman") else 0.0)
			if r.randf() < clampf(lazy, 0.03, 0.4):
				start(w, f, "acomodou", "cinturao", o.id, r)
			elif r.randf() < 0.3:
				start(w, f, "voando", "cinturao", o.id, r)
			return
		if age >= 33 and upset and run_before(f) == 0 and r.randf() < 0.4:
			start(w, f, "renasceu", "zebra", o.id, r)
		elif f.streak >= 3 and r.randf() < (0.22 if method != "DEC" else 0.12) * lerpf(0.7, 1.3, float(p.boldness)):
			start(w, f, "voando", "serie", o.id, r)
		return
	if res_code != "D":
		return
	_sens_loss(w, f, o, b)
	var run := run_before(f)
	if ko and f.record.has("ko_l"):
		# O queixo tem conta: a partir do terceiro nocaute, e mais ainda depois dos 32.
		var n := ko_losses(f)
		var chance := 0.05 * maxf(0.0, n - 2.0) + 0.022 * maxf(0.0, age - 31.0) + (0.10 if Health.recent_kos(w, f) >= 2 else 0.0)
		if n >= 2 and age >= 28 and now != "desgaste" and r.randf() < minf(0.45, chance):
			start(w, f, "desgaste", "nocautes", o.id, r)
			return
	if now in ["voando", "salto", "renasceu"]:
		if r.randf() < (0.8 if now == "voando" else 0.35):
			finish(w, f)
			now = ""
	if now != "" and now != "acomodou":
		return
	# A primeira derrota depois de uma boa série separa quem cresce de quem desmonta.
	if run >= 4 or (b.title and champ_before == f.id):
		var grow := 0.16 + float(p.coachability) * 0.3 - (0.12 if age >= 31 else 0.0)
		var crumble := 0.30 - float(p.composure) * 0.34 + (0.10 if ko else 0.0) + (0.08 if run >= 8 else 0.0)
		var x := r.randf()
		if x < maxf(0.04, crumble):
			start(w, f, "ma_fase", "queda", o.id, r)
		elif x > 1.0 - maxf(0.05, grow) and age <= 32:
			start(w, f, "salto", "derrota", o.id, r)
		elif now == "acomodou":
			# Perder acorda.
			finish(w, f)
	elif now == "acomodou":
		finish(w, f)
	elif f.streak <= -2 and r.randf() < 0.32 - float(p.composure) * 0.28:
		start(w, f, "ma_fase", "serie", o.id, r)
	elif age >= 35 and f.fights() >= 25 and r.randf() < 0.05 + 0.015 * (age - 35):
		start(w, f, "desgaste", "idade", o.id, r)


# --- Troca de academia, vida e o mês ----------------------------------------------------------

## Mudar de casa pode destravar um atleta (e quase nunca é milagre).
static func new_gym(w: GameWorld, f: Fighter, t: Team) -> void:
	if f == null or t == null or not f.is_pro() or f.retired:
		return
	var r := _rng(w, f, "academia")
	var age := w.age_of(f)
	var now := kind(f)
	var good := 0.18 + Morale.gym_quality(w, t) / 100.0 * 0.22
	if now in ["ma_fase", "estagnou", "acomodou"]:
		good += 0.18
	if now in ["salto", "voando", "renasceu", "desgaste"] or r.randf() >= good:
		if now == "estagnou" and r.randf() < 0.4:
			finish(w, f)
		return
	if age >= 33:
		start(w, f, "renasceu", "academia", t.id, r)
	else:
		start(w, f, "salto", "academia", t.id, r)


## O que acontece fora do octógono tira o foco (chamado por Vida.record).
static func life(w: GameWorld, f: Fighter, event: String) -> void:
	if not event in ["luto", "policia"] or not f.is_pro() or f.retired or kind(f) in ["desgaste", "cabeca"]:
		return
	var r := _rng(w, f, "vida")
	if r.randf() < 0.55 - float(Persona.profile(f).composure) * 0.35:
		start(w, f, "cabeca", "justica" if event == "policia" else "familia", -1, r)


static func month(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if f.vida.has("fase"):
			if w.week >= int((f.vida["fase"] as Dictionary).get("e", 0)):
				finish(w, f)
			continue
		if w.week - f.last_fight_week > 78:
			continue
		var r := _rng(w, f, "mes")
		var x := r.randf()
		# Quase ninguém muda de fase num mês qualquer: a conta cara fica para quem passou do sorteio.
		if x >= 0.03:
			continue
		var age := f.age(y, m)
		var p := Persona.profile(f)
		var left := f.potential - float(f.level())
		if age <= 27 and left >= 6.0:
			# O talento raro dispara mais: é dele que sai a troca de guarda no topo.
			if x < (0.005 + 0.006 * float(p.coachability)) * (1.0 + smoothstep(80.0, 90.0, f.potential)):
				start(w, f, "salto", "jovem", -1, r)
			elif x > 0.03 - (0.008 - 0.006 * float(p.discipline)) and f.streak < 3:
				start(w, f, "estagnou", "igual", -1, r)
		elif age <= 33:
			if age >= 29 and x < 0.0022 + 0.002 * float(p.discipline) and f.fights() >= 10:
				start(w, f, "salto", "tarde", -1, r)
			elif f.popularity >= 45.0 and x > 0.03 - (0.016 - 0.014 * float(p.discipline)) and f.earn.has("c") and Fortuna.rich(f):
				start(w, f, "acomodou", "dinheiro", -1, r)
			elif x > 0.0265 and f.streak <= 0:
				start(w, f, "estagnou", "igual", -1, r)
		elif age >= 36 and x < 0.004 + 0.002 * (age - 36):
			start(w, f, "desgaste", "idade", -1, r)
	_sens_month(w)


# --- A sensação -------------------------------------------------------------------------------

static func sensation(f: Fighter) -> bool:
	return String((f.vida.get("sens", {}) as Dictionary).get("st", "")) == "alta"


static func sensations(w: GameWorld) -> Array:
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if not f.retired and f.vida.has("sens") and sensation(f):
			out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
	return out


## Finalizações e nocautes nas últimas `n` vitórias em série.
static func finishes(f: Fighter, n: int = 5) -> int:
	var c := 0
	var seen := 0
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		if String(h.get("res", "")) != "V" or seen >= n:
			break
		seen += 1
		c += int(String(h.get("method", "")) in ["KO", "TKO", "FIN"])
	return c


## O quanto o circuito fala dele: novo, em série e acabando com as lutas.
static func buzz(w: GameWorld, f: Fighter, age: int) -> float:
	if age > 28 or f.streak < 4 or w.week - f.last_fight_week > 20 or f.vida.has("sens"):
		return -1.0
	var fin := finishes(f)
	if fin < 2 and f.streak < 7:
		return -1.0
	var tier := int((f.history.back() as Dictionary).get("tier", 0)) if not f.history.is_empty() else 0
	return float(mini(f.streak, 10)) * 1.4 + fin * 2.2 + tier * 3.0 + (28 - age) * 0.7 + f.popularity * 0.06 + f.level() * 0.12 \
		+ (4.0 if int(f.record.get("l", 0)) == 0 else 0.0) + (3.0 if Persona.has(f, "showman") or Persona.has(f, "falastrao") else 0.0)


static func _sens_month(w: GameWorld) -> void:
	var y := w.year()
	var m := w.month()
	var live := 0
	var divs := {}
	var best: Fighter = null
	var top := 0.0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if f.vida.has("sens"):
			var s: Dictionary = f.vida["sens"]
			if String(s.st) == "alta":
				if w.week - int(s.s) > SENS_WEEKS:
					s["st"] = "passou"
					s["e"] = w.week
				else:
					live += 1
					divs[f.division] = true
			continue
		if f.level() < 62 and not Promotions.on_roster(w, f):
			continue
		var sc := buzz(w, f, f.age(y, m))
		if sc > top and not divs.has(f.division):
			top = sc
			best = f
	if best == null or live >= SENS_MAX or top < 27.0:
		return
	best.vida["sens"] = {"s": w.week, "st": "alta"}
	Fame.add(w, best, 7.0)
	w.site["sens_new"] = [best.id, w.week]
	if w.is_user_fighter(best):
		Morale.bump(w, best, 4.0, "Virou a sensação da categoria")
		w.add_news("equipe", I18n.t("%s é a nova sensação da categoria: a imprensa ligou para a academia o dia inteiro.") % best.display_name(), [best.id], true)


static func _sens_win(w: GameWorld, f: Fighter, o: Fighter, b: Bout, rank_opp: int) -> void:
	if not sensation(f):
		return
	Fame.add(w, f, 2.5)
	if (b.title and b.title_for < 0) or b.interim or (rank_opp >= 0 and rank_opp <= 8):
		var s: Dictionary = f.vida["sens"]
		s["st"] = "ok"
		s["e"] = w.week
		s["o"] = o.id
		s["b"] = b.id
		Fame.add(w, f, 4.0)


static func _sens_loss(w: GameWorld, f: Fighter, o: Fighter, b: Bout) -> void:
	if not sensation(f):
		return
	var s: Dictionary = f.vida["sens"]
	s["st"] = "caiu"
	s["e"] = w.week
	s["o"] = o.id
	s["b"] = b.id
	# O tombo do nome do momento é grande, e quem derrubou herda parte do barulho.
	f.popularity = maxf(1.0, f.popularity * 0.88)
	Fame.add(w, o, 5.0)
	Morale.bump(w, f, -4.0, "O tombo depois de tanto barulho")


## Quantas posições a organização olha para cima ao casar quem está subindo: a sensação e o jovem em
## série não lutam com o vizinho de ranking, lutam com quem está na frente. É assim que se sobe em três
## lutas, e é assim que se cai cedo.
static func reach(f: Fighter, rank: int, age: int) -> float:
	if rank < 2 or f.streak < 2 or age > 31:
		return 0.0
	var rush := 1.0 if f.vida.has("sens") and sensation(f) else clampf(0.18 * (f.streak - 1), 0.0, 0.8) * (1.0 if age <= 28 else 0.6)
	return clampf(rank * 0.38, 1.0, 15.0) * rush


## O que sai da distância entre os dois quando um deles está sendo puxado para cima.
static func pull(w: GameWorld, fa: Fighter, fb: Fighter, ra: int, rb: int) -> float:
	if ra < 0 or rb < 0:
		return 0.0
	var gap := float(ra - rb)
	var want := reach(fa, ra, w.age_of(fa)) - reach(fb, rb, w.age_of(fb))
	return absf(gap) - absf(gap - want) if want != 0.0 else 0.0
