class_name Memoria
extends RefCounted
## O que o mundo guarda do jogador: as cidades onde a casa lutou, as academias que ela venceu, quem saiu dela e as ligas com quem
## tratou. Nada disto é número na tela: aparece na torcida, em quem pede a luta, em quanto a liga escuta e no mapa. Fica em
## `w.site.mem`, com tamanho limitado, e o tempo apaga devagar.
##
## c: cidade|PAÍS -> {n, v, d, a (-100 a 100, o que a cidade sente), y [motivo, atleta, rival], last, ult [[semana, atleta, rival, resultado, método, round], ...]}
## g: academia -> {v, d, m (mágoa), r (respeito), f (quem dela caiu por último), k (quem a venceu), last}
## x: ex-atleta -> {w, c (por que saiu)}
## o: liga -> {t (-50 a 50, o quanto confia)}

const CIDADES := 70
const ACADEMIAS := 60
const ULTIMAS := 6
## Mágoa a partir da qual a academia rival quer a luta, e a que basta para mandar recado.
const MAGOA := 10.0
const RECADO := 14.0
## Um ex-atleta deixa de ter conta a acertar depois de dois anos.
const EX := 104
const VAZIO := {"c": {}, "g": {}, "x": {}, "o": {}}


static func livro(w: GameWorld) -> Dictionary:
	if not w.site.has("mem"):
		w.site["mem"] = {"c": {}, "g": {}, "x": {}, "o": {}, "rec": -99}
	return w.site["mem"]


## Só para ler: as lutas da semana correm em várias threads, e ler não pode criar nada no mundo.
static func _ler(w: GameWorld) -> Dictionary:
	return w.site.get("mem", VAZIO)


static func cidades(w: GameWorld) -> Dictionary:
	return _ler(w).c


static func cidade(w: GameWorld, city: String, nation: String) -> Dictionary:
	return (_ler(w).c as Dictionary).get("%s|%s" % [city, nation], {})


static func academia(w: GameWorld, tid: int) -> Dictionary:
	return (_ler(w).g as Dictionary).get(str(tid), {}) if tid >= 0 else {}


# --- O que fica guardado --------------------------------------------------------------------------

## Depois de cada luta (Career.resolve, com o histórico já escrito).
static func depois(w: GameWorld, b: Bout, winner_id: int, method: String) -> void:
	if w.is_president():
		return
	var ev := w.event(b.event_id)
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		if not w.is_user_fighter(f):
			continue
		var o := w.fighter(b.b if i == 0 else b.a)
		var res := "SR" if method == "SR" else ("E" if winner_id < 0 else ("V" if winner_id == f.id else "D"))
		_na_cidade(w, ev, b, f, o, res, method)
		_na_academia(w, b, f, o, res, method)
		(livro(w).x as Dictionary).erase(str(o.id))
		if ev != null:
			confia(w, ev, 1.0 + (1.0 if method != "DEC" and res == "V" else 0.0) + (4.0 if b.short_notice == f.id else 0.0) - (7.0 if (b.weigh.get("missed", []) as Array).has(f.id) else 0.0))
		return


static func _na_cidade(w: GameWorld, ev: FightEvent, b: Bout, f: Fighter, o: Fighter, res: String, method: String) -> void:
	if ev == null or ev.city == "":
		return
	var c := _abre(w, ev.city, ev.nation)
	c.n = int(c.n) + 1
	c.v = int(c.v) + int(res == "V")
	c.d = int(c.d) + int(res == "D")
	c.last = w.week
	(c.ult as Array).push_front([w.week, f.id, o.id, res, method, int(b.result.get("round", b.rounds))])
	c.ult = (c.ult as Array).slice(0, ULTIMAS)
	var daqui := f.nation == ev.nation
	var heroi := o.nation == ev.nation and not daqui
	if (b.weigh.get("missed", []) as Array).has(f.id):
		_sente(c, -8.0, "peso", f, o)
	if res == "V":
		var v := 6.0 if daqui else 3.0
		v += 5.0 if method != "DEC" else 0.0
		v += 8.0 if b.title or b.interim else 0.0
		if heroi:
			_sente(c, v - 15.0 - (3.0 if method != "DEC" else 0.0) - minf(8.0, o.popularity * 0.1), "heroi", f, o)
		else:
			_sente(c, v, "cinturao" if b.title else ("show" if method != "DEC" else "venceu"), f, o)
	elif res == "D" and heroi:
		_sente(c, 3.0, "", f, o)


static func _abre(w: GameWorld, city: String, nation: String) -> Dictionary:
	var all: Dictionary = livro(w).c
	var k := "%s|%s" % [city, nation]
	if not all.has(k):
		all[k] = {"n": 0, "v": 0, "d": 0, "a": 0.0, "last": w.week, "ult": []}
	return all[k]


static func _sente(c: Dictionary, by: float, why: String, f: Fighter, o: Fighter) -> void:
	c.a = clampf(float(c.a) + by, -100.0, 100.0)
	if why != "" and absf(by) >= 3.0:
		c["y"] = [why, f.id, o.id if o != null else -1]


static func _na_academia(w: GameWorld, b: Bout, f: Fighter, o: Fighter, res: String, method: String) -> void:
	var t := w.team(o.team_id)
	if t == null or t.is_user or t.kind != "academia":
		return
	var g := _casa(w, t.id)
	g.last = w.week
	if res == "V":
		g.v = int(g.v) + 1
		g.m = minf(60.0, float(g.m) + 6.0 + (4.0 if method != "DEC" else 0.0) + (9.0 if b.title else 0.0))
		g["f"] = o.id
		g["k"] = f.id
	elif res == "D":
		g.d = int(g.d) + 1
		g.m = maxf(0.0, float(g.m) - 5.0)
	g.r = minf(40.0, float(g.r) + 2.0)


static func _casa(w: GameWorld, tid: int) -> Dictionary:
	var all: Dictionary = livro(w).g
	if not all.has(str(tid)):
		all[str(tid)] = {"v": 0, "d": 0, "m": 0.0, "r": 0.0, "last": w.week}
	return all[str(tid)]


## Assinou com a casa (Signing.offer): a academia que acabou de perder o atleta não esquece.
static func assinou(w: GameWorld, f: Fighter) -> void:
	(livro(w).x as Dictionary).erase(str(f.id))
	if f.past_teams.is_empty():
		return
	var st: Dictionary = f.past_teams.back()
	var t := w.team(int(st.get("t", -1)))
	if t == null or t.is_user or w.week - int(st.get("e", -999)) > 52:
		return
	var g := _casa(w, t.id)
	g.m = minf(60.0, float(g.m) + 12.0)
	g["l"] = f.id
	g.last = w.week


## Saiu da casa (Alumni.left, antes de trocar de equipe).
static func saiu(w: GameWorld, f: Fighter, why: String) -> void:
	if w.is_user_fighter(f) and why != "aposentou" and w.role != "atleta":
		livro(w).x[str(f.id)] = {"w": w.week, "c": why}


## Alguém da casa deixou a luta: a cidade e a liga lembram.
static func desistiu(w: GameWorld, b: Bout, out_id: int) -> void:
	var f := w.fighter(out_id)
	var ev := w.event(b.event_id)
	if w.is_president() or ev == null or not w.is_user_fighter(f):
		return
	if ev.city != "" and (b.main_event or b.title or f.nation == ev.nation):
		_sente(_abre(w, ev.city, ev.nation), -6.0, "fora", f, null)
	confia(w, ev, -8.0)


static func recusou(w: GameWorld, offer: Dictionary) -> void:
	var ev := w.event(int(offer.get("event", -1)))
	if ev != null and not w.is_president():
		confia(w, ev, -3.0 if ev.week - w.week <= 4 else -1.5)


## A noite do presidente: o que a cidade viu. Chamada quando a noite fecha.
static func noite(w: GameWorld, ev: FightEvent) -> void:
	if not w.is_president() or ev == null or ev.city == "" or ev.tier != 2:
		return
	var c := _abre(w, ev.city, ev.nation)
	c.n = int(c.n) + 1
	c.last = w.week
	var ends := 0
	var all := 0
	var joy := 0.0
	var head: Bout = null
	for b: Bout in Card.bouts(w, ev):
		if b.status != "feita":
			continue
		all += 1
		ends += int(String(b.result.get("method", "DEC")) in ["KO", "TKO", "FIN"])
		head = b
		var won := w.fighter(int(b.result.get("winner_id", -1)))
		if won != null and won.nation == ev.nation:
			joy += 2.0
	if head == null:
		return
	# Metade das lutas acaba antes do fim numa noite comum do UFC.
	var a := (float(ends) / all - 0.5) * 30.0 + minf(8.0, joy) + (6.0 if head.title else 0.0)
	var star := w.fighter(int(head.result.get("winner_id", -1)))
	if star != null:
		_sente(c, a, "noite" if a > 0.0 else "morna", star, w.fighter(head.other(star.id)))
		(c.ult as Array).push_front([w.week, star.id, head.other(star.id), "V", String(head.result.get("method", "DEC")), int(head.result.get("round", head.rounds))])
		c.ult = (c.ult as Array).slice(0, ULTIMAS)


static func liga(w: GameWorld, ev: FightEvent) -> String:
	if ev == null:
		return ""
	if ev.tier == 2 or ev.kind == "dwcs":
		return "ufc"
	var code := RealOrgs.host_code(ev)
	return code if code != "" else "t%d" % ev.tier


static func confia(w: GameWorld, ev: FightEvent, by: float) -> void:
	var all: Dictionary = livro(w).o
	var k := liga(w, ev)
	var o: Dictionary = all.get(k, {"t": 0.0})
	o.t = clampf(float(o.t) + by, -50.0, 50.0)
	all[k] = o


# --- O que isso muda ------------------------------------------------------------------------------

## Como a arena recebe o atleta: -1 (vaia) a 1 (a casa vem abaixo). Serve à luta, à entrada e ao mapa.
static func torcida(w: GameWorld, ev: FightEvent, f: Fighter, o: Fighter) -> float:
	if ev == null or f == null:
		return 0.0
	var t := _terra(f, ev)
	if o != null:
		t -= _terra(o, ev) * 0.55
		t += clampf((f.popularity - o.popularity) / 200.0, -0.15, 0.15)
	t += f.image / 400.0
	if w.is_user_fighter(f):
		t += float(cidade(w, ev.city, ev.nation).get("a", 0.0)) / 110.0
	elif o != null and w.is_user_fighter(o):
		t -= float(cidade(w, ev.city, ev.nation).get("a", 0.0)) / 260.0
	return clampf(t, -1.0, 1.0)


static func _terra(f: Fighter, ev: FightEvent) -> float:
	if ev.city != "" and f.city == ev.city:
		return 0.8
	return 0.5 if f.nation == ev.nation else 0.0


## O que o público e as contas a acertar põem na noite dos dois. Só nas lutas da casa: o resto do mundo já foi medido contra o UFC.
static func mods(w: GameWorld, b: Bout) -> Array:
	var out: Array = [{}, {}]
	if w.is_president():
		return out
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if not w.is_user_fighter(fa) and not w.is_user_fighter(fb):
		return out
	var ev := w.event(b.event_id)
	for i in 2:
		var f := fa if i == 0 else fb
		var o := fb if i == 0 else fa
		var m := {}
		var t := torcida(w, ev, f, o)
		if t >= 0.25:
			m = {"coracao": snappedf(3.0 * t, 0.1), "cardio": snappedf(1.5 * t, 0.1)}
		elif t <= -0.25:
			if Persona.has(f, "falastrao") or Persona.has(f, "showman") or Persona.has(f, "encrenqueiro"):
				m = {"coracao": snappedf(-2.0 * t, 0.1)}
			elif not Persona.has(f, "frio"):
				m = {"qi": snappedf(3.0 * t, 0.1), "cardio": snappedf(1.0 * t, 0.1)}
		if w.is_user_fighter(o):
			var k := conta(w, f)
			if k > 0.0:
				m["coracao"] = float(m.get("coracao", 0.0)) + snappedf(3.0 * k, 0.1)
				m["potencia"] = float(m.get("potencia", 0.0)) + snappedf(1.2 * k, 0.1)
				if Persona.hothead(f):
					m["qi"] = float(m.get("qi", 0.0)) - snappedf(2.5 * k, 0.1)
		out[i] = m
	return out


## Quanto este adversário tem a acertar com a casa (0 a 1): saiu dela, ou a academia dele vem perdendo para ela.
static func conta(w: GameWorld, o: Fighter) -> float:
	if o == null:
		return 0.0
	var x: Dictionary = (_ler(w).x as Dictionary).get(str(o.id), {})
	if not x.is_empty() and w.week - int(x.w) <= EX:
		return 1.0
	return clampf((float(academia(w, o.team_id).get("m", 0.0)) - 4.0) / 30.0, 0.0, 1.0)


## Na escolha do adversário (Matchmaker._cands): quem tem conta a acertar pede a luta.
static func quer(w: GameWorld, o: Fighter) -> float:
	return 5.0 * conta(w, o)


## Na mesa com a liga (Negotiation.leverage): [motivo, peso], ou [].
static func mesa(w: GameWorld, ev: FightEvent) -> Array:
	var t := float(((_ler(w).o as Dictionary).get(liga(w, ev), {}) as Dictionary).get("t", 0.0))
	if absf(t) < 8.0:
		return []
	return [I18n.t("A liga sabe que a sua equipe aparece para lutar") if t > 0.0 else I18n.t("A liga lembra das lutas que a sua equipe deixou na mão"), snappedf(t / 330.0, 0.01)]


## Na procura por ingresso do presidente (Venue.crowd_factors): [motivo, fração], ou [].
static func procura(w: GameWorld, city: String, nation: String) -> Array:
	if not w.is_president():
		return []
	var a := float(cidade(w, city, nation).get("a", 0.0))
	if absf(a) < 6.0:
		return []
	return [I18n.t("A última noite aqui ainda é assunto") if a > 0.0 else I18n.t("Quem foi da última vez saiu frustrado"), clampf(a / 300.0, -0.08, 0.08)]


# --- Semana a semana ------------------------------------------------------------------------------

static func semana(w: GameWorld) -> void:
	if not w.site.has("mem"):
		return
	var mem := livro(w)
	for c: Dictionary in (mem.c as Dictionary).values():
		c.a = float(c.a) * 0.988
	_poda(mem.c, CIDADES)
	for k: String in (mem.g as Dictionary).keys():
		var g: Dictionary = mem.g[k]
		g.m = float(g.m) * 0.99
		g.r = float(g.r) * 0.995
	_poda(mem.g, ACADEMIAS)
	for k: String in (mem.x as Dictionary).keys():
		if w.week - int(mem.x[k].w) > EX or w.fighter(int(k)) == null:
			mem.x.erase(k)
	for o: Dictionary in (mem.o as Dictionary).values():
		o.t = float(o.t) * 0.992
	if not w.is_president():
		_recado(w, mem)


static func _poda(d: Dictionary, most: int) -> void:
	while d.size() > most:
		var old: Variant = null
		for k: Variant in d:
			if old == null or int(d[k].last) < int(d[old].last):
				old = k
		d.erase(old)


## De vez em quando quem tem conta a acertar aparece e diz o nome de quem quer.
static func _recado(w: GameWorld, mem: Dictionary) -> void:
	if w.week - int(mem.get("rec", -99)) < 6:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, "recado"])
	if r.randf() > 0.3:
		return
	var best := {}
	for f: Fighter in w.user_fighters():
		if f.retired or not f.is_pro():
			continue
		for o: Fighter in w.in_division(f.division):
			if o.bout_id >= 0 or w.is_user_fighter(o) or not o.injury.is_empty():
				continue
			var ex: bool = (mem.x as Dictionary).has(str(o.id))
			var m := float(academia(w, o.team_id).get("m", 0.0))
			if not ex and m < RECADO:
				continue
			var far := absf(o.level() - f.level())
			if far > 9.0 or not Matchmaker.can_face(w, o, f):
				continue
			var v := (22.0 if ex else m * 0.5) - far + r.randf() * 6.0
			if best.is_empty() or v > float(best.v):
				best = {"v": v, "f": f, "o": o, "ex": ex}
	if best.is_empty():
		return
	mem["rec"] = w.week
	var f: Fighter = best.f
	var o: Fighter = best.o
	var t := w.team(o.team_id)
	var g := academia(w, o.team_id)
	var said := ""
	var why := ""
	if best.ex:
		said = Pauta.g(o, I18n.t("%s saiu da sua equipe e agora pede a luta contra %s.")) % [o.display_name(), f.display_name()]
		why = I18n.t("os dois já dividiram o mesmo tatame")
	else:
		var down := w.fighter(int(g.get("f", -1)))
		if down != null and down.id != o.id:
			said = I18n.t("%s, da %s, quer a luta contra %s. %s perdeu para a sua equipe e a academia não esqueceu.") % [o.display_name(), t.name, f.display_name(), down.display_name()]
		else:
			said = I18n.t("%s, da %s, quer a luta contra %s. A academia ainda tem uma conta a acertar com a sua equipe.") % [o.display_name(), t.name, f.display_name()]
		why = I18n.t("a %s quer o troco") % t.name
	Rivalry.add(w, o, f, 14.0 + float(best.v) * 0.3, why)
	w.add_news("rivalidade", said, [o.id, f.id], true)


# --- O que se lê ----------------------------------------------------------------------------------

## O que a cidade sente pela casa, numa frase curta. "" quando ainda não há história.
static func frase_cidade(w: GameWorld, key: String) -> String:
	var c: Dictionary = (_ler(w).c as Dictionary).get(key, {})
	var a := float(c.get("a", 0.0))
	if c.is_empty() or absf(a) < 7.0:
		return ""
	var y: Array = c.get("y", ["", -1, -1])
	var f := w.fighter(int(y[1]))
	var o := w.fighter(int(y[2]))
	if w.is_president():
		return I18n.t("A cidade ainda fala da sua última noite.") if a > 0.0 else I18n.t("O público saiu frustrado da última noite.")
	if a >= 45.0:
		return I18n.t("Aqui a sua equipe luta em casa.")
	if a > 0.0:
		if f != null and String(y[0]) in ["show", "cinturao", "venceu"]:
			return I18n.t("O público não esqueceu a vitória de %s.") % f.short_name()
		return I18n.t("O público gosta da sua equipe.")
	if f != null and o != null and String(y[0]) == "heroi":
		return I18n.t("%s venceu %s aqui. A sua equipe vai ouvir vaia.") % [f.short_name(), o.short_name()]
	if f != null and String(y[0]) == "peso":
		return I18n.t("O público não perdoou a balança de %s.") % f.short_name()
	if f != null and String(y[0]) == "fora":
		return I18n.t("A cidade comprou ingresso para ver %s e ficou sem a luta.") % f.short_name()
	return I18n.t("Aqui a sua equipe entra vaiada.")


static func frase_academia(w: GameWorld, tid: int) -> String:
	var g := academia(w, tid)
	if g.is_empty():
		return ""
	var m := float(g.m)
	var left := w.fighter(int(g.get("l", -1)))
	if m >= MAGOA:
		if int(g.v) >= 2:
			return I18n.t("Perdeu %d vezes para a sua equipe e quer o troco") % int(g.v)
		if left != null and w.is_user_fighter(left):
			return I18n.t("Não engoliu a saída de %s") % left.short_name()
		return I18n.t("Quer o troco da sua equipe")
	if int(g.v) + int(g.d) > 0:
		return I18n.t("%d a %d contra a sua equipe") % [int(g.d), int(g.v)]
	return ""


## Por que esta luta não é só mais uma, para quem está com a proposta na mão. "" quando não há nada.
static func laco(w: GameWorld, f: Fighter, o: Fighter, ev: FightEvent) -> String:
	if w.is_president() or f == null or o == null:
		return ""
	var x: Dictionary = (_ler(w).x as Dictionary).get(str(o.id), {})
	if not x.is_empty() and w.week - int(x.w) <= EX:
		return Pauta.g(o, I18n.t("%s treinava com você até %s. Vai querer provar que você errou.") if String(x.c) == "dispensado" else I18n.t("%s treinava com você até %s e saiu por conta própria.")) % [o.short_name(), GameWorld.week_short(int(x.w))]
	var g := academia(w, o.team_id)
	var t := w.team(o.team_id)
	if t != null and float(g.get("m", 0.0)) >= MAGOA:
		var down := w.fighter(int(g.get("f", -1)))
		var won := w.fighter(int(g.get("k", -1)))
		if down != null and won != null and down.id != o.id:
			return I18n.t("%s venceu %s. A %s pediu esta luta.") % [won.short_name(), down.short_name(), t.name]
		return I18n.t("A %s tem uma conta a acertar com a sua equipe.") % t.name
	if ev != null:
		var loud := torcida(w, ev, f, o)
		if loud <= -0.45:
			return Pauta.g(f, I18n.t("%s vai entrar vaiad{o|a} em %s.")) % [f.short_name(), Atlas.nome(ev.city)]
		if loud >= 0.6:
			return I18n.t("%s é de casa: a arena vai estar do seu lado.") % f.short_name()
	return ""
