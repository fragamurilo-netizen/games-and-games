extends RefCounted
## A vida que chega pelo celular: a família, o amigo, o técnico, o empresário e quem aparece. Cada história tem passos
## (athlete_story_book.gd); a resposta do jogador mexe no vínculo, no bolso, no corpo ou na fama, e quase sempre volta
## semanas depois. Promessa vira compromisso: quem diz que vai ao almoço precisa deixar a folga para a família.
##
## Estado em `w.athlete`: "fios" = histórias andando [{"n","id","s","p","wk","ask","at","go","luta","marca","treino","x"}];
## "fios_feitos" = {id: semana}. A conversa mora na linha da pessoa: "chat" = [{"w","n","t","m"?,"a"?,"o"?}], "new" = não lidas.
## Sorteio próprio: nada aqui usa `w.rng`.
const People := preload("res://scripts/systems/athlete_people.gd")
const Book := preload("res://scripts/systems/athlete_story_book.gd")
const CampBook := preload("res://scripts/systems/athlete_camp_book.gd")
const Novice := preload("res://scripts/systems/athlete_amateur_stories.gd")
const Small := preload("res://scripts/systems/athlete_small_book.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const Program := preload("res://scripts/systems/athlete_program.gd")
const Talk := preload("res://scripts/systems/athlete_talk.gd")
const Manager := preload("res://scripts/systems/athlete_manager.gd")
const Turns := preload("res://scripts/systems/athlete_turns.gd")
const TurnBook := preload("res://scripts/systems/athlete_turn_book.gd")
const CHAT := 60
const WAIT := 2
## Quem aparece por causa de uma história: [cargo masculino, cargo feminino, chance de ser mulher, nome fixo].
const CAST := {
	"paquera": ["Da fila da padaria", "Da fila da padaria", -1.0, ""],
	"olheiro": ["Olheiro", "Olheira", 0.25, ""],
	"contadora": ["Contador", "Contadora", 1.0, ""],
	"promotor": ["Casamenteiro", "Casamenteira", 0.3, ""],
	"marca": ["Marketing de uma marca", "Marketing de uma marca", 0.6, ""],
	"agente": ["Agente", "Agente", 0.35, ""],
	"jornalista": ["Jornalista", "Jornalista", 0.5, ""],
	"diretora": ["Diretor de documentário", "Diretora de documentário", 1.0, ""],
	"professora": ["Professor", "Professora", 1.0, ""],
	"fã": ["Torcedor", "Torcedora", 1.0, ""],
	"patrao": ["Chefe", "Chefe", 0.35, ""],
	"federacao": ["Secretaria da federação", "Secretaria da federação", 0.6, ""],
	"projeto": ["Coordenador do projeto", "Coordenadora do projeto", 0.65, ""],
	"selecao": ["Treinador da seleção", "Treinadora da seleção", 0.25, ""],
	"galpao": ["", "", 0.0, "Sem nome"],
	"desconhecido": ["", "", 0.0, "Número desconhecido"],
	"comissão atlética": ["", "", 0.0, "Comissão atlética"],
}
const HOME_COST := [0.0, 9000.0, 60000.0, 380000.0]


# --- Ferramentas -----------------------------------------------------------------------------

static func _roll(w: GameWorld, key: Variant) -> float:
	return float(absi(hash([w.seed, w.week, key])) % 100000) / 100000.0


static func threads(w: GameWorld) -> Array:
	if not w.athlete.has("fios"):
		w.athlete["fios"] = []
	return w.athlete.fios


static func finished(w: GameWorld) -> Dictionary:
	if not w.athlete.has("fios_feitos"):
		w.athlete["fios_feitos"] = {}
	return w.athlete.fios_feitos


## Dinheiro que a pessoa tem na mão: o bolso e, se precisar, o fundo de treino.
static func wallet(w: GameWorld, f: Fighter) -> float:
	return maxf(0.0, Fortuna.cash(f)) + maxf(0.0, w.user_team().balance)


static func spend(w: GameWorld, f: Fighter, label: String, value: float) -> void:
	var pocket := clampf(Fortuna.cash(f), 0.0, value)
	if pocket > 0.0:
		Fortuna.spend(f, pocket)
	if value - pocket > 0.5:
		w.user_team().add_money(w.week, label, pocket - value)


static func last_purse(w: GameWorld, f: Fighter) -> float:
	return float(w.athlete.get("bolsa", 0.0)) if not f.history.is_empty() else 0.0


## Uma frase da lista, sem repetir enquanto houver outra. Devolve o texto cru, que só é traduzido na tela.
static func one(w: GameWorld, key: String, rows: Array) -> String:
	var used: Dictionary = w.athlete.get("falas", {})
	var mem: Array = (used.get(key, []) as Array).duplicate()
	if mem.size() >= rows.size():
		mem = mem.slice(mem.size() - 1)
	var left := range(rows.size()).filter(func(i: int) -> bool: return not mem.has(i))
	if left.is_empty():
		left = [0]
	var n: int = left[absi(hash([w.seed, w.week, key, mem.size()])) % left.size()]
	mem.append(n)
	used[key] = mem
	w.athlete["falas"] = used
	return String(rows[n])


# --- A conversa ------------------------------------------------------------------------------

static func _args(w: GameWorld, f: Fighter, p: Dictionary, raw: String, more: Dictionary) -> Dictionary:
	var out := {}
	if not raw.contains("#"):
		return out
	if raw.contains("#camp") and not more.has("camp"):
		out["camp"] = Novice.cup_name(w, f, "")
	for key: String in more:
		if raw.contains("#" + key):
			out[key] = more[key]
	var b := Camp.bout_of(w, f)
	if raw.contains("#opp") and not out.has("opp"):
		var o := w.fighter(b.other(f.id)) if b != null else (w.fighter(int((f.history.back() as Dictionary).opp)) if not f.history.is_empty() else null)
		out["opp"] = o.short_name() if o != null else I18n.t("o adversário")
	if raw.contains("#tec"):
		out["tec"] = People.first(People.one(w, "tecnico"))
	if raw.contains("#emp"):
		out["emp"] = People.first(People.one(w, "empresario"))
	if raw.contains("#spa"):
		var sp := Rt.partner(w, f)
		out["spa"] = sp.short_name() if sp != null else I18n.t("o colega")
	if raw.contains("#par"):
		out["par"] = People.first(People.one(w, "par"))
	if raw.contains("#eu"):
		out["eu"] = f.first
	if raw.contains("#nome"):
		out["nome"] = People.first(p)
	if raw.contains("#ac"):
		out["ac"] = Day.gym_name(w)
	if raw.contains("#grande") and not out.has("grande"):
		var g := bigger_gym(w, f)
		out["grande"] = g.name if g != null else Day.gym_name(w)
	if raw.contains("#cid") and not out.has("cid"):
		var ev := w.event(b.event_id) if b != null else null
		out["cid"] = place_of(w, ev)
	return out


## O nome da noite, como sai no cartaz.
static func place_of(w: GameWorld, ev: FightEvent) -> String:
	return "" if ev == null else RealOrgs.title_of(w, ev, false).get_slice(" · ", 0)


## Uma linha da conversa pronta para a tela: traduzida, com o gênero de cada um e as marcas trocadas.
static func words(f: Fighter, p: Dictionary, row: Dictionary) -> String:
	var t := Pedidos.gender(f, I18n.t(String(row.t)))
	t = other(p, t)
	var a: Dictionary = row.get("a", {})
	for key: String in a:
		var v: Variant = a[key]
		t = t.replace("#" + key, Fmt.money(float(v)) if (v is float or v is int) else String(v))
	return t


## [o|a] concorda com quem escreve.
static func other(p: Dictionary, text: String) -> String:
	var out := text
	var i := out.find("[")
	while i >= 0:
		var j := out.find("]", i)
		if j < 0:
			break
		var parts := out.substr(i + 1, j - i - 1).split("|")
		if parts.size() == 2:
			out = out.substr(0, i) + parts[1 if int(p.get("fem", 0)) == 1 else 0] + out.substr(j + 1)
			i = out.find("[", i)
		else:
			i = out.find("[", i + 1)
	return out


static func say(w: GameWorld, f: Fighter, p: Dictionary, raw: String, mine := false, more := {}, extra := {}) -> void:
	if p.is_empty() or raw == "":
		return
	var n := int(w.athlete.get("msg_n", 0)) + 1
	w.athlete["msg_n"] = n
	var row := {"w": w.week, "n": n, "t": raw}
	if mine:
		row["m"] = 1
	var a := _args(w, f, p, raw, more)
	if not a.is_empty():
		row["a"] = a
	row.merge(extra)
	var chat: Array = p.get("chat", [])
	chat.append(row)
	if chat.size() > CHAT:
		chat = chat.slice(chat.size() - CHAT)
	p["chat"] = chat
	p["last"] = n
	if not mine:
		p["new"] = int(p.get("new", 0)) + 1


## Quem tem conversa, da mais recente para trás. Depois, quem ainda não falou (família primeiro).
static func inbox(w: GameWorld) -> Array:
	var out := People.all(w).filter(func(p: Dictionary) -> bool:
		if bool(p.get("gone", false)):
			return not (p.get("chat", []) as Array).is_empty() and w.week - int(p.get("left", p.get("seen", 0))) < 26
		return not (p.get("chat", []) as Array).is_empty() or String(p.k) in People.FAMILY or String(p.k) in ["amigo", "tecnico", "empresario"])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("last", -int(a.id))) > int(b.get("last", -int(b.id))))
	return out


static func unread(w: GameWorld) -> int:
	var n := 0
	for p: Dictionary in People.all(w):
		n += int(p.get("new", 0))
	return n


## Quantas pessoas esperam uma resposta.
static func waiting(w: GameWorld) -> int:
	return threads(w).filter(func(fio: Dictionary) -> bool: return int(fio.get("ask", -1)) >= 0).size()


static func read(p: Dictionary) -> void:
	p["new"] = 0


## A história que espera resposta desta pessoa.
static func open_ask(w: GameWorld, p: Dictionary) -> Dictionary:
	for fio: Dictionary in threads(w):
		if int(fio.get("ask", -1)) >= 0 and int(fio.get("quem", fio.p)) == int(p.id):
			return fio
	return {}


## Respostas possíveis: [{"t","off"}]. "off" traz o motivo quando o dinheiro não dá.
static func options(w: GameWorld, f: Fighter, p: Dictionary) -> Array:
	var fio := open_ask(w, p)
	if fio.is_empty():
		return []
	var out: Array = []
	var b := Camp.bout_of(w, f)
	var foe := w.fighter(b.other(f.id)) if b != null else null
	for o: Array in _step_of(fio).get("o", []):
		var fx: Dictionary = o[1]
		var t := String(fx.opf) if fx.has("opf") and foe != null and foe.is_female() else String(o[0])
		var cost := maxf(0.0, -_money(fio, fx.get("cash", 0.0))) + maxf(0.0, -float(fx.get("fund", 0.0)))
		out.append({"t": words(f, p, {"t": t, "a": _args(w, f, p, t, fio.get("x", {}))}), "raw": t, "off": I18n.t("Faltam %s") % Fmt.money(cost - wallet(w, f)) if cost > wallet(w, f) else "", "cost": cost})
	return out


static func answer(w: GameWorld, f: Fighter, p: Dictionary, i: int) -> void:
	var fio := open_ask(w, p)
	if fio.is_empty():
		return
	var rows := options(w, f, p)
	if i < 0 or i >= rows.size() or String(rows[i].off) != "":
		return
	var o: Array = (_step_of(fio).o as Array)[i]
	fio["ask"] = -1
	fio.erase("go")
	say(w, f, p, String(rows[i].raw), true, fio.get("x", {}))
	if not People.met(w, p):
		People.mark(w, p)
	_note(fio, i)
	_apply(w, f, p, fio, o[1])
	var back: Variant = o[2]
	if String(back) != "" and not fio.has("mudo"):
		say(w, f, p, String(back), false, fio.get("x", {}))
		p["new"] = 0
	_settle(w, fio)


static func _note(fio: Dictionary, i: int) -> void:
	var x: Dictionary = fio.get("x", {})
	x["r_" + String(fio.s)] = i
	fio["x"] = x


# --- Elenco de cada história -----------------------------------------------------------------

static func contact(w: GameWorld, f: Fighter, role: String) -> Dictionary:
	for p: Dictionary in People.all(w):
		if String(p.k) == "contato" and String(p.get("papel", "")) == role and not bool(p.get("gone", false)):
			return p
	var spec: Array = CAST.get(role, ["", "", 0.5, ""])
	if String(spec[3]) != "":
		return People._add(w, {"k": "contato", "papel": role, "name": I18n.t(String(spec[3])), "first": I18n.t(String(spec[3])), "plain": true, "fem": 0, "age": 40, "bond": 30.0})
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, role, w.week])
	var fem := not f.is_female() if float(spec[2]) < 0.0 else r.randf() < float(spec[2])
	var old := r.randi_range(-3, 4) + w.age_of(f) if role == "paquera" else r.randi_range(28, 56)
	var p := People._person(w, r, f, "contato", fem, maxi(18, old), "", 40.0)
	p["papel"] = role
	return p


static func _gone_coach(w: GameWorld) -> Dictionary:
	var rows := People.all(w).filter(func(p: Dictionary) -> bool: return String(p.k) == "tecnico" and bool(p.get("gone", false)))
	return rows.back() if not rows.is_empty() else {}


static func _rival_row(w: GameWorld, f: Fighter) -> Dictionary:
	var best: Fighter = null
	var most := 9.0
	for h: Dictionary in f.history.slice(maxi(0, f.history.size() - 5)):
		if w.week - int(h.week) > 70 or w.week - int(h.week) < 3:
			continue
		var o := w.fighter(int(h.opp))
		if o == null or o.retired or People.real(w, o):
			continue
		var v := Rivalry.heat(w, f, o) + (12.0 if String(h.res) == "V" else 4.0)
		if v > most:
			most = v
			best = o
	if best == null:
		return {}
	for p: Dictionary in People.all(w):
		if String(p.k) == "rival" and int(p.get("fid", -1)) == best.id:
			return p
	return People._add(w, {"k": "rival", "first": best.first, "last": best.last, "name": best.display_name(), "fem": 1 if best.is_female() else 0, "age": w.age_of(best), "eth": best.eth, "face": best.face_seed, "fid": best.id, "nation": best.nation, "bond": 30.0})


static func _mate(w: GameWorld, f: Fighter, kind: String) -> Dictionary:
	var pool: Array = Day.mates(w, f, 12).filter(func(m: Fighter) -> bool:
		if kind == "colega_cat":
			return m.division == f.division and m.is_pro() == f.is_pro()
		if kind == "colega_novo":
			return m.level() <= f.level() - 5 and w.age_of(m) <= 25
		return true)
	if pool.is_empty():
		return {}
	var m: Fighter = pool[absi(hash([w.seed, w.week, kind])) % pool.size()]
	return Talk.mate_row(w, m)


static func _person(w: GameWorld, f: Fighter, who: String) -> Dictionary:
	if who.begins_with("novo:"):
		return contact(w, f, who.substr(5))
	match who:
		"tecnico_velho":
			return _gone_coach(w)
		"colega", "colega_novo":
			return _mate(w, f, who)
		"rival":
			return _rival_row(w, f)
		"am_rival":
			return Novice.rival(w, f)
	return People.one(w, who)


## Academia maior que poderia chamar o atleta agora.
static func bigger_gym(w: GameWorld, f: Fighter) -> Team:
	var now := Day.home(w)
	var floor_rep := (now.reputation if now != null else 18.0) + 9.0
	var best: Team = null
	for t: Team in w.teams.values():
		if t.is_user or t.kind != "academia" or t.reputation < floor_rep or t.reputation > floor_rep + 32.0:
			continue
		var fit := t.reputation + (14.0 if t.nation == f.nation else 0.0)
		if best == null or fit > best.reputation + (14.0 if best.nation == f.nation else 0.0):
			best = t
	return best


# --- Quando pode acontecer -------------------------------------------------------------------

static func holds(w: GameWorld, f: Fighter, key: String) -> bool:
	var b := Camp.bout_of(w, f)
	var left := b.week - w.week if b != null else 99
	var last: Dictionary = f.history.back() if not f.history.is_empty() else {}
	var since := w.week - int(last.get("week", -99))
	match key:
		"livre":
			return b == null
		"luta":
			return b != null and left >= 2
		"perto":
			return b != null and left >= 1 and left <= 3
		"camp_longo":
			return b != null and left >= 5
		"sem_semana":
			return left > 1
		"cedo":
			return w.week - int(w.athlete.get("start", 0)) <= 60 and wallet(w, f) < 40000.0
		"inteiro":
			return f.injury.is_empty() and f.condition >= 72.0
		"cansado":
			return f.condition < 60.0 and f.injury.is_empty()
		"crise":
			return f.streak <= -2
		"seq":
			return f.streak >= 2
		"pro":
			return f.is_pro()
		"famoso":
			return f.popularity >= 30.0
		"bolsa":
			return since <= 4 and last_purse(w, f) >= 5000.0
		"grana":
			return Fortuna.cash(f) >= HOME_COST[mini(3, home_tier(w) + 1)] * 1.5
		"casa_sobe":
			return home_tier(w) < 3
		"solteiro":
			return People.one(w, "par").is_empty()
		"namora":
			return not People.one(w, "par").is_empty() and not f.vida.has("wed")
		"casado_ou_junto":
			return f.vida.has("wed") or home_tier(w) >= 1
		"sem_bebe":
			return int(f.vida.get("kids", 0)) < 3 and w.age_of(f) <= 41 and not f.is_female()
		"filho_escola":
			var kid := People.one(w, "filho")
			return not kid.is_empty() and People.age(w, kid) >= 5
		"tem_pai":
			return not People.one(w, "pai").is_empty()
		"irmao_novo":
			var s := People.one(w, "irmao")
			return not s.is_empty() and not s.has("fid") and People.age(w, s) >= 14 and People.age(w, s) <= 29
		"sumido":
			return _absent(w) >= 3
		"treinou":
			return _absent(w) <= 2
		"colega_cat":
			return not _mate(w, f, "colega_cat").is_empty()
		"tem_emp":
			return not People.one(w, "empresario").is_empty()
		"emp_torto":
			var e := People.one(w, "empresario")
			return not e.is_empty() and float(e.get("leal", 80.0)) < 55.0 and w.week - int(e.since) >= 16
		"redes_abertas":
			return b != null and SemanaLuta.aberto(w, b, f, "redes")
		"vaga_curta":
			return not Manager.short_slot(w, f).is_empty()
		"rival":
			return not _rival_row(w, f).is_empty()
		"spar_semana":
			return Rt.spars(w, f) >= 1 and Camp.contact_ok(f)
		"tem_spar":
			return Rt.partner(w, f) != null
		"rt_pesado":
			return b != null and left >= 2 and Rt.strain(Rt.state(w, f)) >= 1.22
		"rt_peso":
			return b != null and left <= Camp.WEEKS and float(Rt.state(w, f).kg) > Rt.target(w, f, w.week) * 1.012
		"rt_guerra":
			return int(Rt.state(w, f).war) >= 3
		"trocou":
			return b != null and bool(w.athlete.get("trocou", false))
		"caiu":
			return b == null and bool(w.athlete.get("caiu", false))
	if key in Novice.KEYS or key.begins_with("orig_"):
		return Novice.holds(w, f, key)
	if key.begins_with("tn_"):
		return bool(Turns.holds(w, f, key))
	var small: Variant = Small.holds(w, f, key)
	return true if small == null else bool(small)


static func _absent(w: GameWorld) -> int:
	# Quem treina só pelo menu nunca "some": o técnico cobra quem já foi ao salão e parou de ir.
	var log: Array = Day.state(w).get("log", [])
	return w.week - int((log.back() as Array)[0]) if not log.is_empty() else 0


static func home_tier(w: GameWorld) -> int:
	return clampi(int(w.athlete.get("casa", 0)), 0, 3)


static func _fits(w: GameWorld, f: Fighter, id: String, st: Dictionary) -> Dictionary:
	if bool(st.get("sai", false)):
		return {}
	if People.real(w, f) and not bool(st.get("real", false)):
		return {}
	if w.week - int(w.athlete.get("start", 0)) < int(st.get("min", 0)):
		return {}
	var done := finished(w)
	if done.has(id) and (int(st.get("cool", 0)) <= 0 or w.week - int(done[id]) < int(st.cool)):
		return {}
	for fio: Dictionary in threads(w):
		if String(fio.id) == id:
			return {}
	for key: String in st.get("when", []):
		if not holds(w, f, key):
			return {}
	if id == "ultima_hora" and not holds(w, f, "vaga_curta"):
		return {}
	var who := String(st.who)
	# Contato novo só nasce se a história for mesmo escolhida.
	if who.begins_with("novo:"):
		return {"novo": who}
	var p := _mate(w, f, "colega_cat") if id == "proposta_colega" else _person(w, f, who)
	if p.is_empty() and st.has("fora"):
		return {"novo": String(st.fora)} if String(st.fora).begins_with("novo:") else People.one(w, String(st.fora))
	if p.is_empty():
		return {}
	var band: Array = st.get("b", [0, 101])
	if float(p.get("bond", 50.0)) < float(band[0]) or float(p.get("bond", 50.0)) >= float(band[1]):
		return {}
	return p


# --- A semana --------------------------------------------------------------------------------

## Primeiras mensagens da carreira: o técnico marca o horário e a casa dá notícia.
static func hello(w: GameWorld, f: Fighter) -> void:
	for k: String in Book.HELLO:
		var p := People.one(w, k)
		if not p.is_empty():
			for line: String in Book.HELLO[k]:
				say(w, f, p, line)


## Roda no fim da virada, já na semana nova.
static func week(w: GameWorld, f: Fighter) -> void:
	if f == null or f.retired:
		return
	People.ensure(w, f)
	_after(w, f)
	for fio: Dictionary in threads(w).duplicate():
		_march(w, f, fio)
	if not _dates(w, f):
		_start(w, f)


## O calendário da casa: o aniversário dele, o de quem ele ama (alguém avisa na semana anterior; esqueceu, escuta),
## o Natal e a virada. Devolve true quando a data já ocupou a semana.
static func _dates(w: GameWorld, f: Fighter) -> bool:
	if Small.falls(w.week, Small.own_day(f)):
		var near := People.all(w).filter(func(p: Dictionary) -> bool:
			return not bool(p.get("gone", false)) and Small.MINE.has(String(p.k)) and float(p.bond) >= 30.0 and (String(p.k) != "filho" or People.age(w, p) >= 4))
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.bond) > float(b.bond))
		for p: Dictionary in near.slice(0, 4):
			say(w, f, p, one(w, "meu_dia_" + String(p.k), Small.MINE[String(p.k)]), false, {"anos": str(w.age_of(f))})
		if not near.is_empty():
			Morale.bump(w, f, 2.0 + minf(3.0, near.size() * 0.6), "Aniversário")
	if People.real(w, f):
		return _season(w, f)
	for p: Dictionary in People.all(w):
		var k := String(p.k)
		if bool(p.get("gone", false)) or not Small.HINTS.has(k) or p.has("fid"):
			continue
		var day := Small.born(p)
		if Small.falls(w.week + 1, day):
			_hint(w, f, p)
		elif Small.falls(w.week - 1, day) and int(p.since) < w.week - 1 and int(p.get("niver", -9)) < w.week - 1:
			p["niver"] = w.week - 1
			if _did(w) == "familia" and k in People.FAMILY:
				say(w, f, p, one(w, "niver_veio", Small.CAME))
				People.feel(w, p, 7.0, I18n.t("Lembrou do aniversário"))
			elif float(p.bond) > 34.0 and (k != "filho" or People.age(w, p) >= 4):
				launch(w, f, "dt_ausente_" + k, {"dt_ausente_" + k: p})
			else:
				People.feel(w, p, -3.0, I18n.t("Esqueceu o aniversário"))
	return _season(w, f)


static func _season(w: GameWorld, f: Fighter) -> bool:
	for id: String in ["dt_natal", "dt_natal_casa", "dt_virada"]:
		var p := _fits(w, f, id, Small.STORIES[id])
		if not p.is_empty():
			launch(w, f, id, {id: p})
			return true
	return false


## Alguém da casa lembra o atleta da data de outra pessoa.
static func _hint(w: GameWorld, f: Fighter, whose: Dictionary) -> void:
	if _roll(w, ["niver", int(whose.id)]) > 0.78:
		return
	for row: Array in Small.HINTS[String(whose.k)]:
		var p := People.one(w, String(row[0]))
		if p.is_empty() or int(p.id) == int(whose.id) or float(p.bond) < 32.0:
			continue
		for line: String in row.slice(1):
			say(w, f, p, line)
		return


static func _did(w: GameWorld) -> String:
	var diary: Array = w.athlete.get("diary", [])
	if diary.is_empty() or int((diary.back() as Dictionary).week) != w.week - 1:
		return ""
	return String((diary.back() as Dictionary).activity)


static func _march(w: GameWorld, f: Fighter, fio: Dictionary) -> void:
	if int(fio.get("ask", -1)) >= 0:
		if w.week - int(fio.ask) >= WAIT:
			_ignored(w, f, fio)
		return
	if fio.has("cup"):
		_cup_done(w, f, fio)
		return
	if fio.has("pro"):
		if not Am.on(w) and w.week > int(Am.state(w).get("pro", w.week)):
			var then := String(fio.pro)
			fio.erase("pro")
			_step(w, f, fio, then)
		return
	if fio.has("marca"):
		var m: Array = fio.marca
		if w.week >= int(m[2]):
			fio.erase("marca")
			_step(w, f, fio, String(m[0]) if _did(w) == "familia" else String(m[1]))
		return
	if fio.has("treino"):
		var t: Array = fio.treino
		if _absent(w) <= w.week - int(t[2]) and not (Day.state(w).get("log", []) as Array).is_empty() and int(((Day.state(w).log as Array).back() as Array)[0]) >= int(t[2]):
			fio.erase("treino")
			_step(w, f, fio, String(t[0]))
		elif w.week - int(t[2]) >= 2:
			fio.erase("treino")
			_step(w, f, fio, String(t[1]))
		return
	if fio.has("luta"):
		var l: Array = fio.luta
		var b := w.bout(int(l[0]))
		if b != null and b.status == "marcada":
			return
		fio.erase("luta")
		var h: Dictionary = {}
		for row: Dictionary in f.history.slice(maxi(0, f.history.size() - 3)):
			if int(row.get("bout", -1)) == int(l[0]):
				h = row
		if h.is_empty():
			_end(w, fio)
		else:
			_step(w, f, fio, String(l[1]) if String(h.res) == "V" else String(l[2]))
		return
	if fio.has("go") and w.week >= int(fio.get("at", 0)):
		var go := String(fio.go)
		fio.erase("go")
		if go.begins_with("!"):
			Health.injure(w, f, go.substr(1), "no treino")
			_end(w, fio)
		else:
			_step(w, f, fio, go)


## A história que esperava o campeonato: com medalha, sem medalha, ou ele desistiu da inscrição.
static func _cup_done(w: GameWorld, f: Fighter, fio: Dictionary) -> void:
	var c: Array = fio.cup
	for row: Dictionary in Am.state(w).get("log", []):
		if int(row.id) == int(c[0]) or (int(c[0]) < 0 and int(row.w) >= int(c[3]) and String(row.k) != "inter"):
			fio.erase("cup")
			_step(w, f, fio, String(c[1] if int(row.place) <= 3 else c[2]))
			return
	var e := Am.entry(w)
	if not Am.on(w) or (int(c[0]) >= 0 and (e.is_empty() or int(e.id) != int(c[0]))) or w.week - int(c[3]) > 40:
		_end(w, fio)


## Não respondeu: a pessoa entende o recado.
static func _ignored(w: GameWorld, f: Fighter, fio: Dictionary) -> void:
	var p := People.by_id(w, int(fio.get("quem", fio.p)))
	fio["ask"] = -1
	if not p.is_empty() and String(p.k) != "contato":
		say(w, f, p, one(w, "visto_" + String(p.k), Small.seen(p)))
		People.feel(w, p, -4.0, I18n.t("Ficou sem resposta"))
	_end(w, fio)


## Imprevisto de camp: sorteio próprio, para não disputar vaga com a vida fora do tatame.
static func _trouble(w: GameWorld, f: Fighter) -> bool:
	var b := Camp.bout_of(w, f)
	var pool := {}
	var cast := {}
	for id: String in CampBook.STORIES:
		var st: Dictionary = CampBook.STORIES[id]
		var p := _fits(w, f, id, st)
		if p.is_empty():
			continue
		if bool(st.get("forte", false)):
			launch(w, f, id, {id: p})
			w.athlete.erase("trocou")
			w.athlete.erase("caiu")
			return true
		cast[id] = p
		pool[id] = float(st.get("w", 1.0))
	w.athlete.erase("trocou")
	w.athlete.erase("caiu")
	if b == null or b.week - w.week > Camp.WEEKS or b.week <= w.week or pool.is_empty():
		return false
	var heavy := Rt.strain(Rt.state(w, f))
	if _roll(w, "imprevisto") > 0.15 + 0.22 * smoothstep(1.0, 1.6, heavy):
		return false
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, f.id, "imprevisto"])
	launch(w, f, String(RngUtil.weighted_key(r, pool)), cast)
	return true


static func _start(w: GameWorld, f: Fighter) -> void:
	if _trouble(w, f):
		return
	var waiting := threads(w).filter(func(fio: Dictionary) -> bool: return int(fio.get("ask", -1)) >= 0).size()
	var age := w.week - int(w.athlete.get("start", 0))
	if waiting >= 2 or (age > 3 and _roll(w, "fio") > (0.66 if waiting == 0 else 0.3)):
		return
	var pool := {}
	var cast := {}
	for shelf: Dictionary in [Book.STORIES, Novice.STORIES] if Am.on(w) else [Book.STORIES, TurnBook.STORIES]:
		for id: String in shelf:
			var st: Dictionary = shelf[id]
			var p := _fits(w, f, id, st)
			if p.is_empty():
				continue
			cast[id] = p
			pool[id] = float(st.get("w", 1.0)) * (1.35 if not finished(w).has(id) else 0.8)
	if pool.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, f.id, "fio"])
	launch(w, f, String(RngUtil.weighted_key(r, pool)), cast)


## Abre uma história agora. As ferramentas de teste também entram por aqui.
static func launch(w: GameWorld, f: Fighter, id: String, cast := {}) -> Dictionary:
	var st := tale(id)
	if st.is_empty():
		return {}
	var p: Dictionary = cast.get(id, {})
	if p.is_empty():
		p = _person(w, f, String(st.who))
	if p.has("novo"):
		p = contact(w, f, String(p.novo).substr(5))
	if p.is_empty() and st.has("fora"):
		p = _person(w, f, String(st.fora))
	if p.is_empty():
		return {}
	var n := int(w.athlete.get("fio_n", 0)) + 1
	w.athlete["fio_n"] = n
	var fio := {"n": n, "id": id, "s": "a", "p": int(p.id), "wk": w.week, "ask": -1}
	if Novice.STORIES.has(id):
		fio["x"] = {"camp": Novice.cup_name(w, f, id)}
	elif TurnBook.STORIES.has(id):
		fio["x"] = {"liga": Promotions.top_name()}
	elif id == "dt_ausente_filho":
		fio["x"] = {"anos": str(Small.turns(w, p))}
	threads(w).append(fio)
	_step(w, f, fio, "a")
	return fio


static func tale(id: String) -> Dictionary:
	for shelf: Dictionary in [Book.STORIES, CampBook.STORIES, Novice.STORIES, Small.STORIES, TurnBook.STORIES]:
		if shelf.has(id):
			return shelf[id]
	return {}


static func _step_of(fio: Dictionary) -> Dictionary:
	return (tale(String(fio.id)).get("s", {}) as Dictionary).get(String(fio.s), {})


static func _step(w: GameWorld, f: Fighter, fio: Dictionary, key: String) -> void:
	fio["s"] = key
	var st := _step_of(fio)
	if st.is_empty():
		_end(w, fio)
		return
	var p := People.by_id(w, int(fio.p))
	fio.erase("quem")
	if st.has("quem"):
		p = _person(w, f, String(st.quem))
		if p.is_empty():
			_end(w, fio)
			return
		fio["quem"] = int(p.id)
	if p.is_empty() or (bool(p.get("gone", false)) and String(st.get("quem", "")) != "tecnico_velho"):
		_end(w, fio)
		return
	if st.has("val"):
		var x: Dictionary = fio.get("x", {})
		x["val"] = _value(w, f, fio, st.val)
		fio["x"] = x
	for line: String in st.get("t", []):
		say(w, f, p, line, false, fio.get("x", {}))
	if st.has("fx"):
		_apply(w, f, p, fio, st.fx)
	if st.has("o"):
		fio["ask"] = w.week
		return
	_settle(w, fio)


## Sem mais nada marcado, a história acaba.
static func _settle(w: GameWorld, fio: Dictionary) -> void:
	if int(fio.get("ask", -1)) >= 0 or ["go", "marca", "luta", "treino", "cup", "pro"].any(func(k: String) -> bool: return fio.has(k)):
		return
	_end(w, fio)


static func _end(w: GameWorld, fio: Dictionary) -> void:
	threads(w).erase(fio)
	finished(w)[String(fio.id)] = w.week


# --- Efeitos ---------------------------------------------------------------------------------

static func _value(w: GameWorld, f: Fighter, fio: Dictionary, v: Variant) -> float:
	if v is int or v is float:
		return float(v)
	match String(v):
		"casa":
			return HOME_COST[mini(3, home_tier(w) + 1)]
		"imposto":
			return snappedf(maxf(600.0, last_purse(w, f) * 0.275), 50.0)
		"multa":
			return snappedf(float((fio.get("x", {}) as Dictionary).get("val", 900.0)) * 1.4, 50.0)
		"desvio":
			return snappedf(maxf(900.0, last_purse(w, f) * 0.16), 50.0)
		"viagem":
			return snappedf(Novice.trip(w, f, String(fio.id)), 5.0)
		"meia_viagem":
			return snappedf(Novice.trip(w, f, String(fio.id)) * 0.5, 5.0)
	return 0.0


static func _money(fio: Dictionary, v: Variant) -> float:
	if v is int or v is float:
		return float(v)
	var base := float((fio.get("x", {}) as Dictionary).get("val", 0.0))
	return {"imposto": -base, "multa": -base, "desvio": base, "desvio_meio": snappedf(base * 0.5, 10.0), "val": base}.get(String(v), 0.0)


static func _apply(w: GameWorld, f: Fighter, p: Dictionary, fio: Dictionary, fx: Dictionary) -> void:
	var label := String(p.get("name", ""))
	for key: String in fx:
		var v: Variant = fx[key]
		match key:
			"v":
				People.feel(w, p, float(v), _why(fio))
			"kin":
				for q: Dictionary in People.kin(w):
					if int(q.id) != int(p.id):
						People.feel(w, q, float(v))
			"pai", "par", "amigo":
				People.feel(w, People.one(w, key), float(v))
			"tec":
				People.feel(w, People.one(w, "tecnico"), float(v))
			"emp":
				People.feel(w, People.one(w, "empresario"), float(v))
			"emp_leal":
				var e := People.one(w, "empresario")
				if not e.is_empty():
					e["leal"] = minf(95.0, float(e.get("leal", 50.0)) + float(v))
			"moral":
				Morale.bump(w, f, float(v), "Vida fora do tatame")
			"cond":
				f.condition = clampf(f.condition + float(v), 0.0, 100.0 if f.injury.is_empty() else maxf(f.condition, 80.0))
			"cash":
				var c := _money(fio, v) if v is not String or String(v) != "van" else snappedf(Novice.trip(w, f, "am_van") * 0.5, 5.0)
				if c < 0.0:
					spend(w, f, label, -c)
				elif c > 0.0:
					w.user_team().add_money(w.week, label, c)
			"fund":
				w.user_team().add_money(w.week, label, float(v))
			"pop":
				Fame.add(w, f, float(v))
			"img":
				Repute.add(w, f, float(v), 0.0, "Vida")
			"resp":
				Repute.add(w, f, 0.0, float(v), "Vida")
			"camp":
				if Camp.bout_of(w, f) != null:
					Rt.nudge(w, f, {"sharp": float(v) * 0.5, "read": float(v) * 0.5} if float(v) > 0.0 else {"sore": ceili(-float(v) / 3.0), "sharp": float(v) * 0.4})
			"rt":
				Rt.nudge(w, f, v)
			"sem_spar":
				Rt.state(w, f)["nospar"] = w.week + int(v)
				Rt.reset_plan(w, f)
			"spar_novo":
				var out_id := int(Rt.state(w, f).partner)
				var rows := Rt.partners(w, f).filter(func(q: Dictionary) -> bool: return (q.f as Fighter).id != out_id and (float(q.cost) > 0.0) == (String(v) == "fora"))
				Rt.set_partner(w, f, (rows[0].f as Fighter).id if not rows.is_empty() else -1, String(v) == "fora" and not rows.is_empty())
				if not rows.is_empty() and String(v) == "fora":
					f.camp["spar"] = false
			"machuca_ja":
				Health.injure(w, f, String(v), I18n.t("no camp"))
			"trocou":
				_swapped(w, f, fio, String(v))
			"curta_ou":
				if Manager.short_notice(w, f):
					fio["go"] = "b"
				else:
					fio["go"] = String(v)
				fio["at"] = w.week + 1
			"em":
				fio["go"] = String((v as Array)[0])
				fio["at"] = w.week + int((v as Array)[1])
			"sorte":
				var s: Array = v
				fio["go"] = String(s[1]) if _roll(w, [fio.n, "sorte"]) < float(s[0]) else String(s[2])
				fio["at"] = w.week + int(s[3])
			"luta":
				var b := Camp.bout_of(w, f)
				if b != null:
					fio["luta"] = [b.id, (v as Array)[0], (v as Array)[1]]
			"marca":
				fio["marca"] = [(v as Array)[0], (v as Array)[1], w.week + 1]
				w.athlete["activity"] = "familia"
			"treino":
				fio["treino"] = [(v as Array)[0], (v as Array)[1], w.week]
			"cup":
				var e0 := Am.entry(w)
				fio["cup"] = [int(e0.id) if not e0.is_empty() else -1, String((v as Array)[0]), String((v as Array)[1]), w.week]
			"pro_vem":
				fio["pro"] = String(v)
			"arquibancada":
				Am.invite(w, int(p.id))
			"emprego":
				Am.set_job(w, String(v))
			"gancho":
				f.suspension = maxi(f.suspension, int(v))
			"mensalidade":
				w.athlete["isento"] = w.week + int(v)
			"contrata":
				Manager.promote(w, f, p, String((v as Array)[0]), float((v as Array)[1]))
			"agenda":
				w.athlete["activity"] = String(v)
			"torce":
				_invite(w, f, p)
			"machuca":
				if _roll(w, [fio.n, "corpo"]) < float((v as Array)[1]):
					fio["go"] = "!" + String((v as Array)[0])
					fio["at"] = w.week + 2
			"redes":
				var b2 := Camp.bout_of(w, f)
				if b2 != null:
					var got := SemanaLuta.aplica(w, b2, f, "redes", String(v), 0.6)
					if String(got.texto) != "":
						Program.note(w, I18n.t("Nas redes"), String(got.texto))
			"calor":
				var foe := w.fighter(int(p.get("fid", -1)))
				if foe != null:
					if float(v) > 0.0:
						Rivalry.add(w, f, foe, float(v), "Conversa de madrugada")
					else:
						var e2 := Rivalry.entry(w, f.id, foe.id)
						if not e2.is_empty():
							e2["heat"] = maxf(0.0, float(e2.get("heat", 0.0)) + float(v))
			"desafia":
				var loud := w.fighter(int(p.get("fid", -1)))
				if loud != null and not loud.retired:
					Social.callout(w, loud, f, I18n.t("%s, a gente ainda não acabou.") % f.short_name())
			"noticia":
				w.add_news("equipe", String(v) % f.display_name(), [f.id], true)
			"doping":
				Doping.positive(w, f, "suplemento", null)
			"curta":
				if Manager.short_notice(w, f):
					fio["go"] = "b"
					fio["at"] = w.week + 1
				else:
					fio["mudo"] = true
					say(w, f, p, "Acabaram de fechar com outro nome. Fica de olho no telefone.")
			"adeus":
				Turns.announce(w, f)
			"revanche":
				if int(p.get("fid", -1)) >= 0:
					Turns.want(w, int(p.fid))
			"abre":
				Turns.state(w)["abre"] = String(v)
			"rumo":
				w.athlete["rumo"] = String(v)
			"demite":
				Manager.fire(w, f, true)
			"merc":
				Manager.market_report(w, f, p)
			"academia":
				_change_gym(w, f)
			"chave":
				w.athlete["chave"] = true
			"casa":
				spend(w, f, I18n.t("Entrada da casa nova"), HOME_COST[mini(3, home_tier(w) + 1)])
				w.athlete["casa"] = mini(3, home_tier(w) + 1)
			"casa_com":
				_marry(w, f, p)
			"bebe":
				f.vida["kids"] = int(f.vida.get("kids", 0)) + 1
				People.arrive(w, f, "filho")
				Vida.record(w, f, "filho", "Mãe" if f.is_female() else "Pai", "A família cresceu no meio da carreira.", "good")
			"separa":
				People.leave(w, p, I18n.t("Separação"))
				f.vida.erase("wed")
			"vira":
				p["k"] = String(v)
				p.erase("papel")
			"fim":
				p["gone"] = true
				p["left"] = w.week


## O rival mudou: aceita, pede mais ou tira o nome.
static func _swapped(w: GameWorld, f: Fighter, fio: Dictionary, how: String) -> void:
	var b := Camp.bout_of(w, f)
	if b == null:
		return
	match how:
		"pede":
			fio["at"] = w.week + 1
			if _roll(w, [fio.n, "troca"]) < 0.35 + 0.3 * float(not People.one(w, "empresario").is_empty()):
				var deal := b.purse_of(f.id)
				deal["show"] = snappedf(float(deal["show"]) * 1.2, 50.0)
				deal["win"] = snappedf(float(deal["win"]) * 1.2, 50.0)
				fio["go"] = "mais"
			else:
				fio["go"] = "igual"
		"nao":
			Career.cancel_bout(w, b, I18n.t("%s não aceitou a troca de adversário") % f.display_name())


## O motivo que fica guardado na memória da pessoa.
static func _why(fio: Dictionary) -> String:
	var t: Array = _step_of(fio).get("t", [])
	return String(t[0]).left(60) if not t.is_empty() else ""


static func _invite(w: GameWorld, f: Fighter, p: Dictionary) -> void:
	var b := Camp.bout_of(w, f)
	if b == null:
		return
	var rows: Array = (w.athlete.get("torcida", {}) as Dictionary).get(str(b.id), [])
	if not rows.has(int(p.id)):
		rows.append(int(p.id))
	w.athlete["torcida"] = {str(b.id): rows}


## Quem da casa dele está na arquibancada nesta luta.
static func stands(w: GameWorld, b: Bout) -> Array:
	return ((w.athlete.get("torcida", {}) as Dictionary).get(str(b.id), []) as Array).map(func(id: int) -> Dictionary: return People.by_id(w, id)).filter(func(p: Dictionary) -> bool: return not p.is_empty() and not bool(p.get("gone", false)))


static func _marry(w: GameWorld, f: Fighter, p: Dictionary) -> void:
	f.vida["wed"] = w.week
	p["wed"] = w.week
	Vida.record(w, f, "casamento", "Casamento", "Casou com %s." % String(p.name), "good")


static func _change_gym(w: GameWorld, f: Fighter) -> void:
	var t := bigger_gym(w, f)
	if t == null:
		return
	w.athlete["home"] = t.id
	w.user_team().reputation = maxf(w.user_team().reputation, t.reputation * 0.9)
	w.athlete.erase("chave")
	People.ensure(w, f)
	w.add_news("equipe", "%s muda de academia e agora treina na %s." % [f.display_name(), t.name], [f.id], true)


# --- Depois da luta --------------------------------------------------------------------------

static func _after(w: GameWorld, f: Fighter) -> void:
	if f.history.is_empty():
		return
	var h: Dictionary = f.history.back()
	if int(h.week) != w.week - 1 or int(w.athlete.get("pos_luta", -1)) == int(h.get("bout", -2)):
		return
	w.athlete["pos_luta"] = int(h.get("bout", -2))
	var key := "V" if String(h.res) == "V" else ("K" if String(h.res) == "D" and String(h.method) in ["KO", "TKO"] else "D")
	# Quem já tem história esperando o resultado fala por ela.
	var busy := threads(w).filter(func(x: Dictionary) -> bool: return x.has("luta")).map(func(x: Dictionary) -> int: return int(x.p))
	var rows := People.all(w).filter(func(p: Dictionary) -> bool: return not bool(p.get("gone", false)) and Book.AFTER.has(String(p.k)) and not busy.has(int(p.id)) and float(p.bond) >= 24.0)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.bond) + _roll(w, a.id) * 30.0 > float(b.bond) + _roll(w, b.id) * 30.0)
	for p: Dictionary in rows.slice(0, 3):
		if String(p.k) == "filho" and People.age(w, p) < 4:
			continue
		say(w, f, p, one(w, "pos_" + String(p.k) + key, Book.AFTER[String(p.k)][key]), false, {}, {"pos": key})


## Depois do campeonato amador: quem esperava o resultado fala por primeiro; depois, quem mais gosta dele.
static func after_cup(w: GameWorld, f: Fighter, out: Dictionary) -> void:
	var busy: Array = []
	for fio: Dictionary in threads(w).duplicate():
		if fio.has("cup"):
			_cup_done(w, f, fio)
			if not fio.has("cup"):
				busy.append(int(fio.p))
	var key := Novice.mood(out)
	var rows := People.all(w).filter(func(p: Dictionary) -> bool:
		return not bool(p.get("gone", false)) and Novice.AFTER.has(String(p.k)) and not busy.has(int(p.id)) and float(p.bond) >= 24.0 and (String(p.k) != "filho" or People.age(w, p) >= 4))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.bond) + _roll(w, a.id) * 30.0 > float(b.bond) + _roll(w, b.id) * 30.0)
	if key == "K":
		# Nocaute: o técnico sempre fala.
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.k) == "tecnico" and String(b.k) != "tecnico")
	var n: int = 1 if String(out.k) == "inter" and key != "K" else {"O": 3, "M": 2, "N": 1, "K": 2}[key]
	for p: Dictionary in rows.slice(0, maxi(0, n - int(busy.size() > 1))):
		say(w, f, p, one(w, "camp_" + String(p.k) + key, Novice.AFTER[String(p.k)][key]), false, {}, {"pos": "V" if key in ["O", "M"] else "D"})


# --- Puxar assunto ---------------------------------------------------------------------------

## O que dá para mandar para alguém: [{"k","t","cost"}]. Uma vez por semana cada pessoa.
static func topics(w: GameWorld, f: Fighter, p: Dictionary) -> Array:
	var k := String(p.k)
	if bool(p.get("gone", false)) or not open_ask(w, p).is_empty():
		return []
	if k == "empresario":
		return Manager.topics(w, f, p)
	var out: Array = []
	var chat: Array = p.get("chat", [])
	if not chat.is_empty() and (chat.back() as Dictionary).has("pos"):
		out.append({"k": "valeu", "t": _mine(f, _thanks(chat.back()))})
	if not Small.SMALL.has(k):
		return out
	if Small.birthday(w, p) and int(p.get("niver", -9)) != w.week:
		out.append({"k": "niver", "t": I18n.t(Small.cheer(p, false))})
		out.append({"k": "presente", "t": I18n.t(Small.cheer(p, true)), "cost": float(Small.GIFT[k])})
	if int(p.get("oi", -9)) != w.week:
		out.append({"k": "oi", "t": words(f, p, {"t": Small.opener(w, f, p)})})
	var b := Rt.bout(w, f)
	if b != null and b.week - w.week <= 7 and int(p.get("convite", -1)) != b.id:
		out.append({"k": "convite", "t": I18n.t(Small.INVITE)})
	if k == "par" and w.week - int(p.get("janta", -9)) >= 2:
		out.append({"k": "janta", "t": I18n.t(_rota(w, p, Small.DINNER.t)), "cost": 90.0})
	if k == "amigo" and w.week - int(p.get("rua", -9)) >= 3:
		out.append({"k": "rua", "t": I18n.t(_rota(w, p, Small.OUT.t))})
	if k in ["mae", "pai", "irmao", "amigo"] and wallet(w, f) < 900.0 and w.week - int(p.get("ajuda", -99)) >= 26:
		out.append({"k": "ajuda", "t": _mine(f, String(Small.HELP.t))})
	return out


## A frase do atleta para esta pessoa nesta semana: a mesma no botão e na conversa.
static func _rota(w: GameWorld, p: Dictionary, rows: Array) -> String:
	return String(rows[absi(hash([w.week, int(p.id)])) % rows.size()])


static func _thanks(row: Dictionary) -> String:
	var rows: Array = Book.THANKS["V" if String(row.pos) == "V" else "D"]
	return String(rows[int(row.n) % rows.size()])


static func _mine(f: Fighter, text: String) -> String:
	return Pedidos.gender(f, I18n.t(text))


static func talk(w: GameWorld, f: Fighter, p: Dictionary, k: String) -> void:
	if String(p.k) == "empresario":
		Manager.talk(w, f, p, k)
		p["new"] = 0
		return
	var kind := String(p.k)
	match k:
		"valeu":
			say(w, f, p, _thanks((p.chat as Array).back()), true)
			People.feel(w, p, 2.0)
		"oi":
			p["oi"] = w.week
			say(w, f, p, Small.opener(w, f, p), true)
			People.feel(w, p, 2.5)
			if not _question(w, f, p):
				_small(w, f, p)
		"niver", "presente":
			var gift := k == "presente"
			p["niver"] = w.week
			say(w, f, p, Small.cheer(p, gift), true)
			if gift:
				spend(w, f, I18n.t("Presente"), float(Small.GIFT[kind]))
			say(w, f, p, one(w, "niver_%s%d" % [kind, int(gift)], Small.GLAD[kind][int(gift)]), false, {"anos": str(Small.turns(w, p))})
			People.feel(w, p, 9.0 if gift else 6.0, I18n.t("Lembrou do aniversário"))
			Morale.bump(w, f, 1.5, "Vida fora do tatame")
		"convite":
			var b := Rt.bout(w, f)
			if b == null:
				return
			p["convite"] = b.id
			say(w, f, p, Small.INVITE, true)
			var need := {"mae": 62.0, "filho": 30.0, "pai": 46.0, "par": 40.0}.get(kind, 44.0) as float
			# Campeonato fica mais perto de casa do que arena; o Nacional em diante pede passagem.
			var far := b.id < 0 and String(Am.entry(w).get("k", "")) in ["nac", "cont", "mun"]
			if b.id < 0:
				need += 14.0 if far else -12.0
			if float(p.bond) >= need:
				if b.id < 0:
					Am.invite(w, int(p.id))
				else:
					_invite(w, f, p)
				say(w, f, p, one(w, "vem_" + kind, Small.INVITE_YES[kind]))
				People.feel(w, p, 3.0, I18n.t("Convite para a luta"))
			else:
				var no: Array = Novice.INVITE_FAR if far else (Novice.INVITE_NO.get(kind, Small.INVITE_NO[kind]) if b.id < 0 else Small.INVITE_NO[kind])
				say(w, f, p, one(w, "longe" if far else "nao_vem_" + kind + ("_am" if b.id < 0 else ""), no))
				People.feel(w, p, 1.0)
		"janta":
			p["janta"] = w.week
			spend(w, f, I18n.t("Jantar"), 90.0)
			say(w, f, p, _rota(w, p, Small.DINNER.t), true)
			say(w, f, p, one(w, "janta", Small.DINNER.r))
			People.feel(w, p, 6.0, I18n.t("Jantar a dois"))
			Morale.bump(w, f, 1.5, "Vida fora do tatame")
		"rua":
			p["rua"] = w.week
			say(w, f, p, _rota(w, p, Small.OUT.t), true)
			say(w, f, p, one(w, "rua", Small.OUT.r))
			People.feel(w, p, 5.0, I18n.t("Sábado na rua"))
			Morale.bump(w, f, 3.0, "Vida fora do tatame")
			f.condition = maxf(0.0, f.condition - 3.0)
		"ajuda":
			p["ajuda"] = w.week
			say(w, f, p, String(Small.HELP.t), true)
			if float(p.bond) >= 55.0:
				say(w, f, p, one(w, "ajuda_s", Small.HELP.yes))
				w.user_team().add_money(w.week, String(p.name), 700.0)
				People.feel(w, p, -2.0, I18n.t("Emprestou dinheiro"))
			else:
				say(w, f, p, one(w, "ajuda_n", Small.HELP.no))
	People.mark(w, p)
	p["new"] = 0


## A resposta a um "oi": a da hora (venceu, corta peso, Natal) ou a de sempre.
static func _small(w: GameWorld, f: Fighter, p: Dictionary) -> void:
	var row := Small.reply(w, f, p)
	say(w, f, p, one(w, String(row[0]), row[1]))


## Às vezes quem recebe o "oi" devolve com uma pergunta, e a resposta vale.
static func _question(w: GameWorld, f: Fighter, p: Dictionary) -> bool:
	if Small.season(w.week) != "" or w.week - int(p.get("perg", -9)) < 3 or float(p.bond) <= 24.0 or _roll(w, ["perg", int(p.id)]) > 0.64:
		return false
	var pool: Array = []
	for id: String in Small.STORIES:
		if id.begins_with("pp_") and String((Small.STORIES[id] as Dictionary).who) == String(p.k) and int(_fits(w, f, id, Small.STORIES[id]).get("id", -1)) == int(p.id):
			pool.append(id)
	if pool.is_empty():
		return false
	p["perg"] = w.week
	var id: String = pool[absi(hash([w.seed, w.week, int(p.id), "perg"])) % pool.size()]
	launch(w, f, id, {id: p})
	return true


# --- Cara a cara -----------------------------------------------------------------------------

## A mesma conversa, em pé na frente da pessoa (caixa de fala dos lugares em 3D).
static func scene(w: GameWorld, f: Fighter, p: Dictionary) -> Dictionary:
	var lines: Array = []
	var chat: Array = p.get("chat", [])
	var n := int(p.get("new", 0))
	for row: Dictionary in chat.slice(maxi(0, chat.size() - n)) if n > 0 else []:
		if not row.has("m"):
			lines.append(words(f, p, row))
	p["new"] = 0
	var opts: Array = []
	# Cara a cara a pessoa também puxa assunto, se ninguém disse nada ainda nesta semana.
	if lines.is_empty() and int(p.get("oi", -9)) != w.week and Small.SMALL.has(String(p.k)) and open_ask(w, p).is_empty() and not Small.birthday(w, p) and _question(w, f, p):
		p["oi"] = w.week
		p["new"] = 0
		People.mark(w, p)
	var asks := options(w, f, p)
	if asks.is_empty():
		if lines.is_empty():
			var kind := String(p.k)
			if Small.SMALL.has(kind):
				var row := Small.reply(w, f, p)
				lines.append(words(f, p, {"t": one(w, String(row[0]), row[1])}))
				p["oi"] = w.week
				if not People.met(w, p):
					People.feel(w, p, 3.0)
					People.mark(w, p)
		for t: Dictionary in topics(w, f, p):
			if String(t.k) != "oi":
				opts.append({"k": "t:" + String(t.k), "t": t.t})
	else:
		if lines.is_empty():
			for line: String in _step_of(open_ask(w, p)).get("t", []):
				lines.append(words(f, p, {"t": line, "a": _args(w, f, p, line, open_ask(w, p).get("x", {}))}))
		for i in asks.size():
			opts.append({"k": "r:%d" % i, "t": String(asks[i].t) + (("   " + String(asks[i].off)) if String(asks[i].off) != "" else ""), "off": String(asks[i].off) != ""})
	if not opts.is_empty() and asks.is_empty():
		opts.append({"k": "", "t": I18n.t("Até logo")})
	return {"name": String(p.name), "role": People.role_name(p), "lines": lines, "options": opts}


static func scene_pick(w: GameWorld, f: Fighter, p: Dictionary, k: String) -> Dictionary:
	if k == "":
		return {}
	var before := (p.get("chat", []) as Array).size()
	if k.begins_with("r:"):
		answer(w, f, p, int(k.substr(2)))
	else:
		talk(w, f, p, k.substr(2))
	var lines: Array = []
	var chat: Array = p.get("chat", [])
	for row: Dictionary in chat.slice(mini(before, chat.size() - 1)):
		if not row.has("m"):
			lines.append(words(f, p, row))
	if lines.is_empty():
		return {}
	return {"name": String(p.name), "role": People.role_name(p), "lines": lines, "options": []}
