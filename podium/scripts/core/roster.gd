class_name Roster
extends RefCounted
const Committee := preload("res://scripts/core/committee.gd")
const Changes := preload("res://scripts/core/roster_changes.gd")
## Escolhe os países e atletas de cada prova.


static func event(id: String) -> Dictionary:
	for e: Dictionary in DB.sports:
		if e["id"] == id:
			return e
	return {}


## Lista de competidores: o do jogador primeiro. sd fixa os nomes (mesma edição dos jogos, mesmos atletas).
static func make(ev: Dictionary, mine: String, sd: int, custom := {}, rival := "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(ev["id"]) + str(sd))
	var n := int(ev.get("n", 8))
	var pool: Array = []
	for c: Dictionary in DB.countries:
		if c["cod"] == mine:
			continue
		var w := float(c["nivel"]) * 0.8 + 9.0 * DB.tradicao(ev, c["cod"]) + rng.randf() * 2.0
		pool.append([w * rng.randf_range(0.55, 1.0), c["cod"], 0])
	# nas chaves individuais um país de tradição leva mais de um atleta, até a cota da federação
	if ev.has("chave"):
		for k in range(1, Regulamento.cota(ev)):
			for c: Dictionary in DB.countries:
				var trad := DB.tradicao(ev, c["cod"])
				if trad > 0.55:
					pool.append([(float(c["nivel"]) * 0.8 + 9.0 * trad + rng.randf() * 2.0) * rng.randf_range(0.55, 1.0) * (1.0 - 0.22 * k), c["cod"], k])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = [entrant(ev, mine, sd)]
	out[0]["eu"] = true
	if not custom.is_empty():
		out[0].merge(custom, true)
	if rival != "" and rival != mine:
		# o adversário escolhido pelo jogador está sempre na disputa
		pool = pool.filter(func(q: Array) -> bool: return q[1] != rival or q[2] > 0)
		pool.push_front([99.0, rival, 0])
	for i in mini(n - 1, pool.size()):
		out.append(person(ev, pool[i][1], sd, pool[i][2]))
	if ev.get("time", false):
		for p: Dictionary in out:
			p["time"] = Person.country(p["pais"])["nome"]
	return out


static func entrant(ev: Dictionary, cod: String, sd: int) -> Dictionary:
	var plan: Dictionary = ev.get("plan",{})
	if plan.get("country","") != cod or int(plan.get("edition",-1)) != sd:
		return person(ev,cod,sd)
	var p := person(ev,cod,Committee.edition(sd,int(plan.choice)))
	p.mundo = sd
	Committee.train(p,int(plan.work))
	return p


## k: 0 é o titular do país; 1 e 2, as outras vagas nas provas que aceitam mais de um atleta por delegação.
static func person(ev: Dictionary, cod: String, sd: int, k := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d" % [ev["id"], cod, sd] + ("" if k == 0 else "|%d" % k))
	var sx := str(ev.get("sexo", "m"))
	if sx == "x":
		sx = "m" if rng.randf() < 0.5 else "f"
	var p := Person.create(cod, sx, str(ev.get("corpo", "leve")), rng, str(ev.get("forte", "")), str(ev.get("id", "")))
	if k > 0:
		p["forca"] = clampf(float(p["forca"]) - 0.025 * k, 0.3, 1.0)     # segundo e terceiro do país
		p["vaga"] = k
	if sd == Escalacao.MUNDO and k == 0:
		# seleção de sempre do jogo livre: a força segue a tradição do país, com pouco sorteio
		p["forca"] = clampf(lerpf(Person.nivel_medio(cod, str(ev.get("id", "")), str(ev.get("forte", ""))), float(p["forca"]), 0.25), 0.3, 1.0)
	p["mundo"] = sd                      # a edição a que ele pertence: é dela que sai o passado (Historico)
	Atributos.prepara(p, ev, sd)
	Changes.apply(p)
	return p


# Ordem de _side, sem a vaga ocupada pelo titular da seleção. Nos
# esportes sem posições fixas permanece o sorteio da modalidade.
const ROLES := {
	"futebol": ["goleiro", "lateral", "defensor", "defensor", "lateral", "meio", "meio", "meio", "atacante", "atacante"],
	"futsal": ["goleiro", "defensor", "meio", "meio"],
	"areia": ["goleiro", "defensor", "meio", "meio"],
	"handebol": ["goleiro", "ala", "meio", "meio", "ala", "pivo"],
	"polo": ["goleiro", "ala", "defensor", "defensor", "ala", "atacante"],
	"lacrosse": ["goleiro", "defensor", "defensor", "atacante", "atacante"],
	"basquete": ["armador", "ala", "ala", "pivo"],
	"3x3": ["ala", "pivo"],
	"volei": ["armador", "pivo", "ala", "libero", "ala"],
}


## Companheiros de equipe de p (mesmo país). sexos e funcoes (chaves de Atributos.FUNCOES): listas opcionais.
static func mates(p: Dictionary, n: int, tipo: String, sexos: Array = [], funcoes: Array = [], starters: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["semente"])
	var used := {}
	used[Person.full(p)] = true
	for starter: Dictionary in starters:
		used[Person.full(starter)] = true
	var ev := {"id": str(p.get("prova_id", ""))}
	var mod := str(p.get("mod", Atributos.modalidade(ev)))
	ev["mod"] = mod
	if funcoes.is_empty():
		var lineup := "3x3" if str(ev.id).begins_with("b3_") else ("futebol" if mod == "hoquei" else mod)
		funcoes = ROLES.get(lineup, [])
	var out: Array = []
	for i in n:
		var q := Person.create(p["pais"], sexos[i] if i < sexos.size() else p["sexo"], tipo, rng,
			str(p.get("modalidade", "")), str(p.get("prova_id", "")),
			Person.Physique.posto(mod, str(funcoes[i]) if i < funcoes.size() else "", str(sexos[i] if i < sexos.size() else p["sexo"]) == "f"))
		q["eu"] = p["eu"]
		q["mundo"] = int(p.get("mundo", 1))
		q["forca"] = p.get("forca_base", p["forca"])
		if i < funcoes.size():
			q["funcao"] = funcoes[i]
			Person.Physique.role_contours(q["spec"], mod, str(funcoes[i]))
		Atributos.prepara(q, ev, int(p["semente"]))
		q["forca"] = p["forca"]          # a força do time é uma só; quem difere são os atributos
		q["num"] = 2 + i * 3 + rng.randi() % 3
		Changes.apply(q)
		if p.has("workout"):
			Committee.train(q,p.workout)
		# Evita homônimos no mesmo elenco. Preserva os sorteios de corpo e atributos.
		if used.has(Person.full(q)):
			var names := RandomNumberGenerator.new()
			names.seed = hash("homonimo|%s|%d" % [p.semente,i])
			for attempt in 64:
				var pair := Person.pick_name(Person.country(p.pais),q.sexo,names)
				q.nome = pair[0]
				q.sobrenome = pair[1]
				if not used.has(Person.full(q)):
					break
		used[Person.full(q)] = true
		out.append(q)
	return out


## Resultado simulado de uma prova que o jogador não disputou: países em ordem.
static func simulate(ev: Dictionary, sd: int, mine := "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("sim%s%d" % [ev["id"], sd])
	var ps := make(ev, mine if mine != "" else "BRA", sd)
	if mine == "":
		ps[0]["eu"] = false
	var rows: Array = []
	for p: Dictionary in ps:
		rows.append({"p": p, "valor": float(p["forca"]) + rng.randfn(0.0, 0.09), "txt": ""})
	return Sport.rank(rows)
