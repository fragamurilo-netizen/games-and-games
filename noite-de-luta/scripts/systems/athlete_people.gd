extends RefCounted
## Quem cerca o atleta: pais, irmãos, companheira ou companheiro, filhos, o amigo de infância, o técnico, o
## fisioterapeuta, o empresário e os colegas de tatame. Cada um tem nome, rosto, trabalho e um vínculo que sobe com
## presença e cai com ausência. Nada aqui existe para atletas reais além da equipe: não se inventa a família de ninguém.
const Day := preload("res://scripts/systems/gym_day.gd")
## Semanas sem contato até o vínculo começar a cair, e quanto cai por semana.
const FADE := {"mae": [4, 0.5], "pai": [4, 0.5], "irmao": [5, 0.5], "par": [2, 1.2], "filho": [2, 1.0], "amigo": [6, 0.5], "tecnico": [5, 0.4],
	"empresario": [8, 0.4], "fisio": [10, 0.3], "colega": [8, 0.3], "casa": [4, 0.5]}
const FAMILY := ["par", "filho", "mae", "pai", "irmao", "casa"]
const ROLES := {"mae": ["Pai", "Mãe"], "pai": ["Pai", "Mãe"], "irmao": ["Irmão", "Irmã"], "par": ["Companheiro", "Companheira"], "filho": ["Filho", "Filha"],
	"amigo": ["Amigo de infância", "Amiga de infância"], "tecnico": ["Treinador", "Treinadora"], "empresario": ["Empresário", "Empresária"],
	"fisio": ["Fisioterapeuta", "Fisioterapeuta"], "colega": ["Colega de treino", "Colega de treino"], "rival": ["Rival", "Rival"], "casa": ["Família", "Família"]}
const JOBS := ["enfermagem num hospital público", "aula em escola municipal", "costura em casa", "cozinha de restaurante", "caixa de supermercado", "ônibus da linha da madrugada",
	"obra", "oficina mecânica", "portaria de prédio", "barraca na feira", "entregas de moto", "salão de beleza", "padaria", "segurança de loja"]
const LOG := 12


## Pessoa de verdade, com o próprio nome: não se inventa a família dela. No mundo de nomes fictícios todo mundo é personagem.
static func real(w: GameWorld, f: Fighter) -> bool:
	return RealWorld.is_real_fighter(f) and not MirrorWorld.is_mirror(w)


static func all(w: GameWorld) -> Array:
	return w.athlete.get("gente", [])


static func one(w: GameWorld, k: String) -> Dictionary:
	for p: Dictionary in all(w):
		if String(p.k) == k and not bool(p.get("gone", false)):
			return p
	return {}


static func by_id(w: GameWorld, id: int) -> Dictionary:
	for p: Dictionary in all(w):
		if int(p.id) == id:
			return p
	return {}


## Vínculo com alguém, de 0 a 100. Quem não existe conta como neutro.
static func bond(w: GameWorld, k: String) -> float:
	return float(one(w, k).get("bond", 50.0))


static func role_name(p: Dictionary) -> String:
	if p.has("papel"):
		var spec: Array = preload("res://scripts/systems/athlete_story.gd").CAST.get(String(p.papel), ["Contato", "Contato"])
		return String(spec[1 if int(p.get("fem", 0)) == 1 else 0])
	if p.has("tipo"):
		return preload("res://scripts/systems/athlete_manager.gd").role_label(p)
	return String((ROLES.get(String(p.k), ["Contato", "Contato"]) as Array)[1 if int(p.get("fem", 0)) == 1 else 0])


static func age(w: GameWorld, p: Dictionary) -> int:
	return int(p.get("age", 30)) + w.year() - int(p.get("y", w.year()))


static func first(p: Dictionary) -> String:
	return String(p.get("first", String(p.get("name", "")).get_slice(" ", 0)))


## Família que dá para visitar.
static func kin(w: GameWorld) -> Array:
	var out: Array = []
	for k: String in FAMILY:
		for p: Dictionary in all(w):
			if String(p.k) == k and not bool(p.get("gone", false)):
				out.append(p)
	return out


static func kin_bond(w: GameWorld) -> float:
	var rows := kin(w)
	if rows.is_empty():
		return 50.0
	var sum := 0.0
	for p: Dictionary in rows:
		sum += float(p.bond)
	return sum / rows.size()


## Mexe no vínculo e guarda o motivo, para a conversa lembrar depois.
static func feel(w: GameWorld, p: Dictionary, delta: float, why := "") -> void:
	if p.is_empty():
		return
	# Quanto mais perto, menos um gesto acrescenta: confiança de verdade leva tempo.
	var gain := delta * clampf(1.35 - float(p.bond) / 100.0, 0.18, 1.0) if delta > 0.0 else delta
	p["bond"] = clampf(float(p.bond) + gain, 0.0, 100.0)
	p["seen"] = w.week
	if why != "":
		var log: Array = p.get("log", [])
		log.append([w.week, why, snappedf(delta, 0.1)])
		if log.size() > LOG:
			log = log.slice(log.size() - LOG)
		p["log"] = log


## Esta pessoa já foi procurada nesta semana?
static func met(w: GameWorld, p: Dictionary) -> bool:
	return int(p.get("spoke", -1)) == w.week


static func mark(w: GameWorld, p: Dictionary) -> void:
	p["spoke"] = w.week
	p["seen"] = w.week


# --- Nascimento do elenco ---------------------------------------------------------------------

static func ensure(w: GameWorld, f: Fighter) -> void:
	if f == null:
		return
	if not w.athlete.has("gente"):
		w.athlete["gente"] = []
		w.athlete["gente_n"] = 0
		if real(w, f):
			_add(w, {"k": "casa", "name": I18n.t("Família"), "first": I18n.t("Família"), "plain": true, "fem": 0, "bond": 60.0})
		else:
			_family(w, f)
	_team(w, f)


static func _add(w: GameWorld, p: Dictionary) -> Dictionary:
	var n := int(w.athlete.get("gente_n", 0)) + 1
	w.athlete["gente_n"] = n
	p["id"] = n
	p["y"] = w.year()
	p["since"] = w.week
	p["seen"] = w.week
	if not p.has("bond"):
		p["bond"] = 55.0
	if not p.has("log"):
		p["log"] = []
	(w.athlete.gente as Array).append(p)
	return p


## Nome completo com o sobrenome da casa (ou um próprio, para quem veio de fora).
static func _named(r: RandomNumberGenerator, f: Fighter, fem: bool, last := "", born := 0) -> Dictionary:
	var cult := Bio.culture(f)
	if cult == "":
		cult = String(NameGenerator.pick_origin(r, f.nation, fem)["c"])
	var nm := NameGenerator.generate(r, cult, {}, fem, null, f.nation, {"eth": f.eth, "city": f.city, "born": f.birth_year if born <= 0 else born})
	var family := NameGenerator.kin(last, cult, fem) if last != "" else String(nm.last)
	return {"first": String(nm.first), "last": family, "name": (family + " " + String(nm.first)) if bool(nm.get("family_first", false)) else (String(nm.first) + " " + family)}


static func _person(w: GameWorld, r: RandomNumberGenerator, f: Fighter, k: String, fem: bool, age_now: int, last := "", bond_now := 55.0) -> Dictionary:
	var p := _named(r, f, fem, last, w.year() - age_now)
	p.merge({"k": k, "fem": 1 if fem else 0, "age": age_now, "eth": f.eth, "face": r.randi() & 0x7fffffff, "nation": f.nation, "bond": bond_now})
	return _add(w, p)


static func _family(w: GameWorld, f: Fighter) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, "gente"])
	var mine := w.age_of(f)
	var last := f.last
	var mother := _person(w, r, f, "mae", true, mine + r.randi_range(19, 33), last, r.randf_range(62, 84))
	mother["job"] = JOBS[r.randi() % JOBS.size()]
	if r.randf() < 0.72:
		var father := _person(w, r, f, "pai", false, mine + r.randi_range(21, 38), last, r.randf_range(42, 78))
		father["job"] = JOBS[r.randi() % JOBS.size()]
	# Irmão que já luta é o do mundo; senão, às vezes existe um que não luta.
	var sibs := Vida.siblings(w, f)
	if not sibs.is_empty():
		var s: Fighter = sibs[0]
		var p := _add(w, {"k": "irmao", "first": s.first, "last": s.last, "name": s.display_name(), "fem": 1 if s.is_female() else 0, "age": w.age_of(s), "eth": s.eth, "face": s.face_seed, "fid": s.id, "nation": s.nation, "bond": r.randf_range(60, 82)})
		p["job"] = "luta"
	elif r.randf() < 0.66:
		var gap := r.randi_range(2, 8) * (-1 if r.randf() < 0.62 else 1)
		var bro := _person(w, r, f, "irmao", r.randf() < 0.45, maxi(9, mine + gap), last, r.randf_range(52, 80))
		bro["job"] = "escola" if age(w, bro) < 18 else JOBS[r.randi() % JOBS.size()]
	var wed := f.vida.has("wed")
	if wed or r.randf() < (0.34 if mine < 22 else 0.5):
		var partner := _person(w, r, f, "par", not f.is_female() if r.randf() < 0.95 else f.is_female(), maxi(18, mine + r.randi_range(-4, 4)), "", r.randf_range(58, 86))
		partner["job"] = JOBS[r.randi() % JOBS.size()]
		if wed:
			partner["wed"] = int(f.vida.wed)
	for i in mini(3, int(f.vida.get("kids", 0))):
		_person(w, r, f, "filho", r.randf() < 0.5, clampi(mine - r.randi_range(21, 27) - i * 2, 0, 16), last, r.randf_range(66, 90))
	var pal := _person(w, r, f, "amigo", f.is_female() if r.randf() < 0.82 else not f.is_female(), mine + r.randi_range(-1, 1), "", r.randf_range(56, 80))
	pal["job"] = JOBS[r.randi() % JOBS.size()]


## Equipe: o técnico da casa e o fisioterapeuta. Mudou de academia, muda a pessoa, e a antiga fica na lembrança.
static func _team(w: GameWorld, f: Fighter) -> void:
	var c := Day.coach(w)
	var now := one(w, "tecnico")
	if now.is_empty() or String(now.name) != String(c.name):
		if not now.is_empty():
			now["gone"] = true
		_add(w, {"k": "tecnico", "name": c.name, "first": String(c.name).get_slice(" ", 0), "fem": int(c.get("fem", 0)), "age": int(c.age), "eth": int(c.eth), "face": int(c.face), "nation": c.get("nation", f.nation), "bond": 50.0, "gym": int(c.gym)})
	if one(w, "fisio").is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.seed, f.id, "fisio"])
		var s := StaffMarket.make(w, "fisio", 50.0, r, 0)
		_add(w, {"k": "fisio", "name": s.name, "first": String(s.name).get_slice(" ", 0), "fem": int(s.fem), "age": int(s.age), "eth": int(s.eth), "face": int(s.face), "nation": s.nation, "bond": 50.0})


## Alguém novo na vida: namoro, filho, empresário contratado.
static func arrive(w: GameWorld, f: Fighter, k: String, data := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, k, w.week])
	if data.has("name"):
		var p: Dictionary = data.duplicate()
		p["k"] = k
		return _add(w, p)
	match k:
		"par":
			return _person(w, r, f, "par", not f.is_female(), maxi(18, w.age_of(f) + r.randi_range(-4, 4)), "", 52.0)
		"filho":
			return _person(w, r, f, "filho", r.randf() < 0.5, 0, f.last, 80.0)
	return {}


static func leave(w: GameWorld, p: Dictionary, why := "") -> void:
	p["gone"] = true
	p["left"] = w.week
	if why != "":
		feel(w, p, 0.0, why)


# --- A semana ---------------------------------------------------------------------------------

## O tempo passa para todo mundo: ausência pesa, e a casa em paz (ou em crise) aparece na moral.
static func week(w: GameWorld, f: Fighter) -> void:
	ensure(w, f)
	# O mundo casou o atleta ou deu um filho a ele: a pessoa passa a existir.
	if not real(w, f):
		var partner := one(w, "par")
		if f.vida.has("wed"):
			if partner.is_empty():
				partner = arrive(w, f, "par")
				partner["bond"] = 74.0
			if not partner.has("wed"):
				partner["wed"] = int(f.vida.wed)
				feel(w, partner, 8.0, I18n.t("Casamento"))
		var kids := all(w).filter(func(p: Dictionary) -> bool: return String(p.k) == "filho" and not bool(p.get("gone", false))).size()
		if int(f.vida.get("kids", 0)) > kids and kids < 4:
			arrive(w, f, "filho")
	for p: Dictionary in all(w):
		if bool(p.get("gone", false)):
			continue
		var rule: Array = FADE.get(String(p.k), [6, 0.4])
		var away := w.week - int(p.get("seen", w.week))
		if away > int(rule[0]):
			p["bond"] = maxf(12.0, float(p.bond) - float(rule[1]))
	if w.week % 4 == 0:
		var home := kin_bond(w)
		if home >= 72.0 and f.morale < 78.0:
			Morale.bump(w, f, 1.5, "Casa em paz")
		elif home <= 34.0:
			Morale.bump(w, f, -2.5, "Distância da família")
