class_name HouseholdPlan
extends RefCounted
## Quem mora numa unidade, decidido ANTES da planta (cap. 45.5: "camas = moradores"). O gerador de
## interiores usa a família para escolher cômodos, camas e objetos de vida; a simulação (SimWorld)
## cria as pessoas exatamente com essas idades e papéis. Tudo sai da semente: a mesma casa tem
## sempre a mesma família.

const FAITHS := ["catolica", "evangelica", "matriz_africana", "espirita", "nenhuma"]
const TEAMS := ["aurora_fc", "paulania_ec", "ferroviario_paulano", "serrano_ec", "rio_negro_barqueiros", "planalto_capital"]
const HOBBIES := ["musica", "pesca", "costura", "leitura", "futebol", "jardinagem", "games", "cozinha"]
const TRADES := ["obra", "saude", "escritorio", "comercio", "ensino", "seguranca", "transporte", "servico_domestico", "estudante", "aposentado"]

## members: [{papel, sexo, idade, dorme (chave do grupo de cama), oficio}]
## O resto descreve a casa: fe, time, pet, vicios, hobbies, gosto, bagunca, divida, mudanca.
var members: Array = []
var surname_seed := 0
var faith := "nenhuma"
var team := ""
var pet := ""
var vices: Array = []
var hobbies: Array = []
var taste := "simples"
var messy := false
var debt := false
var moving := false
var renovating := false
var kind := ""            # casal_filhos, casal, idosos, sozinho, amigos, mae_solo, tres_geracoes, estudantes


static func make(seed: int, cls: String, max_beds: int, region := "litoral", allow_kids := true) -> HouseholdPlan:
	var h := HouseholdPlan.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	h.surname_seed = seed
	var poor := cls in ["D", "E"]
	var r := rng.randf()
	# composição: pela classe e pelo espaço (casa pequena não tem família de seis)
	var roll_kids := 0.0 if not allow_kids else (0.55 if poor else 0.45)
	if max_beds <= 1:
		r = 0.7 + r * 0.3   # kitnet: sozinho, casal sem filho ou casal com bebê
	if r < roll_kids * 0.25 and max_beds >= 3 and allow_kids:
		h.kind = "tres_geracoes"
	elif r < roll_kids:
		h.kind = "casal_filhos" if rng.randf() > (0.32 if poor else 0.18) else "mae_solo"
	elif r < roll_kids + 0.12:
		h.kind = "idosos"
	elif r < roll_kids + 0.3:
		h.kind = "casal"
	elif r < roll_kids + 0.36 and max_beds >= 2:
		h.kind = "amigos" if rng.randf() < 0.6 else "estudantes"
	else:
		h.kind = "sozinho"
	match h.kind:
		"casal_filhos", "tres_geracoes", "mae_solo":
			var age_a := rng.randi_range(24, 52)
			if h.kind == "mae_solo":
				h._add("mae", "f", age_a)
			else:
				var sa := "m" if rng.randf() < 0.5 else "f"
				h._add("conjuge_a", sa, age_a)
				var sb := ("f" if sa == "m" else "m") if rng.randf() < 0.9 else sa
				h._add("conjuge_b", sb, clampi(age_a + rng.randi_range(-6, 6), 20, 70))
			var nk := rng.randi_range(1, 2 if not poor else 4)
			nk = mini(nk, maxi(1, max_beds * 2 - 2))
			var last_age := -10
			for k in nk:
				var kage := clampi(age_a - rng.randi_range(19, 36), 0, 17)
				if kage == last_age:
					kage = clampi(kage + rng.randi_range(1, 3), 0, 17)
				last_age = kage
				h._add("filho" if rng.randf() < 0.5 else "filha", "m" if rng.randf() < 0.5 else "f", kage)
			if h.kind == "tres_geracoes":
				h._add("avo", "f" if rng.randf() < 0.72 else "m", rng.randi_range(66, 88))
		"idosos":
			h._add("conjuge_a", "m", rng.randi_range(64, 86))
			h._add("conjuge_b", "f", rng.randi_range(60, 84))
			if rng.randf() < 0.3:
				h.members.pop_front()   # viúva ou viúvo
		"casal":
			var a := rng.randi_range(21, 60)
			var sa := "m" if rng.randf() < 0.5 else "f"
			h._add("conjuge_a", sa, a)
			h._add("conjuge_b", ("f" if sa == "m" else "m") if rng.randf() < 0.88 else sa, clampi(a + rng.randi_range(-7, 7), 19, 70))
			if allow_kids and max_beds >= 1 and rng.randf() < 0.18:
				h._add("filho" if rng.randf() < 0.5 else "filha", "m" if rng.randf() < 0.5 else "f", 0)
		"amigos", "estudantes":
			var n := clampi(rng.randi_range(2, 3), 2, maxi(2, max_beds))
			var base := rng.randi_range(18, 24) if h.kind == "estudantes" else rng.randi_range(22, 36)
			for k in n:
				h._add("morador", "m" if rng.randf() < 0.5 else "f", base + rng.randi_range(-2, 4))
		_:
			h._add("morador", "m" if rng.randf() < 0.52 else "f", rng.randi_range(19, 82))
	# o jeito da casa
	var fr := rng.randf()
	h.faith = "catolica" if fr < 0.46 else ("evangelica" if fr < 0.76 else ("matriz_africana" if fr < 0.82 else ("espirita" if fr < 0.86 else "nenhuma")))
	if region == "norte" and rng.randf() < 0.3:
		h.faith = "evangelica"
	if rng.randf() < 0.55:
		h.team = TEAMS[_team_index(region, rng)]
	var pr := rng.randf()
	h.pet = "cachorro" if pr < 0.38 else ("gato" if pr < 0.56 else "")
	if rng.randf() < 0.22:
		h.vices.append("cigarro")
	if rng.randf() < (0.2 if poor else 0.12):
		h.vices.append("bebida")
	if rng.randf() < 0.1:
		h.vices.append("jogo")
	for k in rng.randi_range(0, 2):
		var hb: String = HOBBIES[rng.randi() % HOBBIES.size()]
		if not hb in h.hobbies:
			h.hobbies.append(hb)
	var tastes := ["simples", "religioso", "colecionador", "minimalista", "exagerado", "rustico", "moderno", "antigo"]
	h.taste = tastes[rng.randi() % tastes.size()]
	if h.kind == "idosos":
		h.taste = "antigo" if rng.randf() < 0.6 else "religioso"
	h.messy = rng.randf() < (0.35 if h.kind in ["estudantes", "amigos", "sozinho"] else 0.18)
	h.debt = rng.randf() < (0.4 if poor else 0.15)
	h.moving = rng.randf() < 0.03
	# ofício de cada adulto (rastro na casa: caixa de ferramentas, livros, uniforme)
	for m: Dictionary in h.members:
		var age: int = m["idade"]
		if age < 6:
			m["oficio"] = ""
		elif age < 18:
			m["oficio"] = "estudante"
		elif age >= 66:
			m["oficio"] = "aposentado"
		elif h.kind == "estudantes":
			m["oficio"] = "estudante"
		else:
			var trades: Array = ["obra", "comercio", "servico_domestico", "transporte", "seguranca"] if poor else ["escritorio", "saude", "ensino", "comercio", "transporte"]
			m["oficio"] = trades[rng.randi() % trades.size()]
	return h


static func _team_index(region: String, rng: RandomNumberGenerator) -> int:
	match region:
		"norte":
			return 4 if rng.randf() < 0.7 else 0
		"serra":
			return 3 if rng.randf() < 0.7 else 1
		"capital":
			return 5 if rng.randf() < 0.65 else 1
		"paulania":
			return 1 if rng.randf() < 0.55 else 2
	return 0 if rng.randf() < 0.75 else rng.randi() % TEAMS.size()


func _add(role: String, sex: String, age: int) -> void:
	members.append({"papel": role, "sexo": sex, "idade": age})


func adults() -> Array:
	return members.filter(func(m: Dictionary) -> bool: return int(m["idade"]) >= 18)


func has_child() -> bool:
	return members.any(func(m: Dictionary) -> bool: return int(m["idade"]) < 13)


func has_baby() -> bool:
	return members.any(func(m: Dictionary) -> bool: return int(m["idade"]) < 2)


func has_teen() -> bool:
	return members.any(func(m: Dictionary) -> bool: return int(m["idade"]) >= 13 and int(m["idade"]) < 18)


func has_elder() -> bool:
	return members.any(func(m: Dictionary) -> bool: return int(m["idade"]) >= 66)


func has_student() -> bool:
	return members.any(func(m: Dictionary) -> bool: return String(m.get("oficio", "")) == "estudante")


func sleep_groups() -> Array:
	## Quem dorme junto: [{tipo_quarto, membros: [índices], cama: "casal|solteiro|beliche|berco"}].
	## Casal na cama de casal; bebê no berço (no quarto dos pais se faltar quarto); irmãos do mesmo
	## sexo ou pequenos dividem quarto (beliche); adolescente prefere quarto próprio; avó tem o seu.
	var out: Array = []
	var couple: Array = []
	var kids: Array = []
	var others: Array = []
	for i in members.size():
		var m: Dictionary = members[i]
		match String(m["papel"]):
			"conjuge_a", "conjuge_b":
				couple.append(i)
			"filho", "filha":
				kids.append(i)
			_:
				others.append(i)
	if couple.size() == 2:
		out.append({"tipo": "quarto_casal", "membros": couple, "cama": "casal"})
	elif couple.size() == 1:
		out.append({"tipo": "quarto_casal" if int(members[couple[0]]["idade"]) >= 60 else "quarto", "membros": couple, "cama": "casal" if int(members[couple[0]]["idade"]) >= 30 else "solteiro"})
	var babies := kids.filter(func(i: int) -> bool: return int(members[i]["idade"]) < 2)
	var rest := kids.filter(func(i: int) -> bool: return int(members[i]["idade"]) >= 2)
	for b: int in babies:
		out.append({"tipo": "quarto_crianca", "membros": [b], "cama": "berco", "pode_com_pais": true})
	rest.sort_custom(func(a: int, b: int) -> bool: return int(members[a]["idade"]) < int(members[b]["idade"]))
	var used := {}
	for i: int in rest:
		if used.has(i):
			continue
		var mi: Dictionary = members[i]
		var partner := -1
		if int(mi["idade"]) < 13:
			for j: int in rest:
				if j != i and not used.has(j) and int(members[j]["idade"]) < 13 and (members[j]["sexo"] == mi["sexo"] or int(members[j]["idade"]) < 9 and int(mi["idade"]) < 9):
					partner = j
					break
		used[i] = true
		if partner >= 0:
			used[partner] = true
			out.append({"tipo": "quarto_crianca", "membros": [i, partner], "cama": "beliche"})
		else:
			out.append({"tipo": "quarto_crianca" if int(mi["idade"]) < 13 else "quarto", "membros": [i], "cama": "solteiro"})
	for i: int in others:
		var m: Dictionary = members[i]
		if String(m["papel"]) == "mae":
			out.push_front({"tipo": "quarto_casal", "membros": [i], "cama": "casal"})
		elif String(m["papel"]) == "avo":
			out.append({"tipo": "quarto_idoso", "membros": [i], "cama": "solteiro"})
		else:
			out.append({"tipo": "quarto_casal" if members.size() == 1 and int(m["idade"]) >= 28 else "quarto", "membros": [i], "cama": "casal" if members.size() == 1 and int(m["idade"]) >= 28 else "solteiro"})
	return out


func to_dict() -> Dictionary:
	return {"tipo": kind, "membros": members.duplicate(true), "fe": faith, "time": team, "bicho": pet, "vicios": vices.duplicate(),
		"hobbies": hobbies.duplicate(), "gosto": taste, "bagunca": messy, "divida": debt, "mudanca": moving}


func conditions(cls: String, era: String, climate: String, region: String) -> Dictionary:
	## Fatos que as regras de arranjo ("se") consultam.
	var elder := has_elder()
	var remedy := elder or members.any(func(m: Dictionary) -> bool: return int(m["idade"]) >= 50)
	var trades: Array = []
	for m: Dictionary in members:
		trades.append(m.get("oficio", ""))
	return {"crianca": has_child(), "bebe": has_baby(), "idoso": elder, "adolescente": has_teen(), "fe": faith, "time": team != "",
		"pet": pet, "vicio": vices, "classe": cls, "epoca": era, "clima": climate, "regiao": region, "sozinho": members.size() == 1,
		"bagunca": messy, "divida": debt, "mudanca": moving, "em_obra": renovating, "remedio": remedy, "hobby": hobbies,
		"estudante": has_student(), "escolar": has_child() and members.any(func(m: Dictionary) -> bool: return int(m["idade"]) >= 6 and int(m["idade"]) < 13),
		"oficio": trades, "traco": []}
