class_name Employee
extends RefCounted
## Um funcionário: ficha (vinda do JSON ou do gerador), estado emocional, necessidades, opinião
## sobre o chefe, relações com os colegas e o que está fazendo agora. Lógica pura, sem tela: o
## corpo 3D (Worker) só espelha `pos`, `yaw`, `pose` e `fala`.

const ESTADO := ["humor", "estresse", "energia", "motivacao", "satisfacao", "respeito", "medo", "simpatia"]
const NECESSIDADES := ["bexiga", "fome", "social"]

var id := ""
var nome := ""
var apelido := ""
var idade := 30
var sexo := "f"
var cargo := ""
var salario := 3000.0
var habilidade := 0.5
var mesa := ""
var tracos: Dictionary = {}
var estado: Dictionary = {}
var historia := ""
var capitulos: Array = []
var capitulos_vistos := 0
var segredos: Array = []
var segredos_conhecidos: Array = []      # ids que o chefe já sabe
var segredos_resolvidos: Array = []
var relacoes: Dictionary = {}            # id -> {amizade (-100..100), atracao (0..100)}
var atracao_chefe := 0.0                 # 0..1, interesse genuíno pelo chefe
var aparencia: Dictionary = {}
var gerado := false
var editado := false                     # mexido no criador de NPCs
var vida: Dictionary = {}                # estado_civil, filhos, pet, transporte, time, cafe, comida, musica, gostos, manias
var conhecidos: Array = []               # chaves de `vida` que o chefe já descobriu

# situação no escritório
var status := "casa"     # casa, presente, fora, saindo, demitido, demissionario
var pos := Vector3.ZERO
var yaw := 0.0
var pose := "em_pe"
var moving := false
var path := PackedVector3Array()
var path_i := 0
var act: Dictionary = {}
var act_left := 0.0
var phase := ""          # indo, fazendo
var slot: Dictionary = {}
var partner: Employee = null
var talking := false
var fala := ""
var fala_ate := -1.0
var last_act := ""
var chegada_h := 9.0
var saida_h := 18.0
var hora_extra := false
var acelera_ate := -1.0
var sai_cedo := false
var ocupado_chefe := false     # parado falando com o chefe

# história com o chefe
var historico: Dictionary = {}           # acao -> Array de minutos absolutos
var queixas := 0
var assedio := 0
var recusou := false
var caso := false
var encontros := 0
var processo := false
var memoria: Array = []                  # [{dia, texto}]
var produzido_hoje := 0.0
var trabalho_min_hoje := 0.0
var dias_casa := 0
var mente: Dictionary = {}               # IA (scripts/ai): memória de episódios, voz, tarefa, agenda, conversa


static func from_data(d: Dictionary, initial: RandomNumberGenerator = null) -> Employee:
	if initial == null:
		initial = RandomNumberGenerator.new()
		initial.randomize()
	var e := Employee.new()
	e.id = str(d.get("id", ""))
	e.nome = str(d.get("nome", e.id))
	e.apelido = str(d.get("apelido", e.nome.split(" ")[0]))
	e.idade = maxi(22, int(d.get("idade", 30)))     # Work Day só tem adultos
	e.sexo = str(d.get("sexo", "f"))
	e.cargo = str(d.get("cargo", ""))
	e.salario = float(d.get("salario", 3000))
	e.habilidade = float(d.get("habilidade", 0.5))
	e.mesa = str(d.get("mesa", ""))
	for t: String in DB.traits:
		e.tracos[t] = clampf(float((d.get("tracos", {}) as Dictionary).get(t, 0.5)), 0.0, 1.0)
	var base: Dictionary = DB.cfg("_estado_base", {})
	var defaults: Dictionary = ({"humor": 60, "estresse": 25, "energia": 85, "motivacao": 60, "satisfacao": 60, "respeito": 50, "medo": 20, "simpatia": 50} as Dictionary)
	for k: String in ESTADO:
		e.estado[k] = float((d.get("estado", {}) as Dictionary).get(k, base.get(k, defaults[k])))
	e.estado["bexiga"] = initial.randf_range(5, 35)
	e.estado["fome"] = initial.randf_range(10, 30)
	e.estado["social"] = initial.randf_range(20, 50)
	e.historia = str(d.get("historia", ""))
	e.capitulos = d.get("capitulos", [])
	e.segredos = d.get("segredos", [])
	for k: String in (d.get("relacoes", {}) as Dictionary):
		var r: Dictionary = d["relacoes"][k]
		e.relacoes[k] = {"amizade": float(r.get("amizade", 0)), "atracao": float(r.get("atracao", 0))}
	e.atracao_chefe = clampf(float(d.get("atracao_chefe", 0.15 + e.tracos["romantismo"] * 0.35 * initial.randf())), 0.0, 1.0)
	e.aparencia = d.get("aparencia", {}).duplicate()
	e.aparencia["sexo"] = e.sexo
	e.aparencia["idade"] = e.idade
	e.gerado = bool(d.get("gerado", false))
	e.editado = bool(d.get("editado", false))
	e.vida = (d.get("vida", {}) as Dictionary).duplicate(true)
	e.conhecidos = (d.get("conhecidos", []) as Array).duplicate()
	return e


func to_data() -> Dictionary:
	## Ficha de volta para JSON (criador de NPCs e partidas salvas).
	return {
		"id": id, "nome": nome, "apelido": apelido, "idade": idade, "sexo": sexo, "cargo": cargo,
		"salario": salario, "habilidade": habilidade, "mesa": mesa, "tracos": tracos.duplicate(),
		"historia": historia, "capitulos": capitulos.duplicate(true), "segredos": segredos.duplicate(true),
		"relacoes": relacoes.duplicate(true), "atracao_chefe": atracao_chefe, "aparencia": aparencia.duplicate(true),
		"gerado": gerado, "editado": editado, "vida": vida.duplicate(true),
	}


func apply_data(d: Dictionary) -> void:
	## Mudanças do criador de NPCs no meio da partida: ficha, aparência, jeito e vida. Estado,
	## relações e memória ficam como estão.
	nome = str(d.get("nome", nome))
	apelido = str(d.get("apelido", apelido))
	idade = maxi(22, int(d.get("idade", idade)))
	sexo = str(d.get("sexo", sexo))
	cargo = str(d.get("cargo", cargo))
	salario = float(d.get("salario", salario))
	habilidade = float(d.get("habilidade", habilidade))
	atracao_chefe = clampf(float(d.get("atracao_chefe", atracao_chefe)), 0.0, 1.0)
	for k: String in (d.get("tracos", {}) as Dictionary):
		tracos[k] = clampf(float(d["tracos"][k]), 0.0, 1.0)
	historia = str(d.get("historia", historia))
	capitulos = (d.get("capitulos", capitulos) as Array).duplicate(true)
	segredos = (d.get("segredos", segredos) as Array).duplicate(true)
	aparencia = (d.get("aparencia", aparencia) as Dictionary).duplicate(true)
	aparencia["sexo"] = sexo
	aparencia["idade"] = idade
	vida = (d.get("vida", vida) as Dictionary).duplicate(true)
	editado = true


func _detail(kind: String, id_: String) -> Dictionary:
	for d: Dictionary in (DB.details.get(kind, []) as Array):
		if str(d.get("id", "")) == id_:
			return d
	return {}


func manias() -> Array:
	var out: Array = []
	for m: String in vida.get("manias", []):
		var d := _detail("manias", m)
		if not d.is_empty():
			out.append(d)
	return out


func gostos() -> Array:
	var out: Array = []
	for g: String in vida.get("gostos", []):
		var d := _detail("gostos", g)
		if not d.is_empty():
			out.append(d)
	return out


func mania_bonus(act_id: String) -> float:
	var b := 0.0
	for m: Dictionary in manias():
		b += float((m.get("bonus", {}) as Dictionary).get(act_id, 0.0))
	return b


func fuma() -> bool:
	for m: Dictionary in manias():
		if m.get("fuma", false):
			return true
	return false


func mesa_estilo() -> String:
	for m: Dictionary in manias():
		if m.has("mesa"):
			return str(m["mesa"])
	return ""


func desk_items() -> Array:
	## Objetos pessoais na mesa, vindos do que a pessoa gosta e das manias.
	var out: Array = []
	for g: Dictionary in gostos():
		for it: String in g.get("itens", []):
			if not it in out:
				out.append(it)
	for m: Dictionary in manias():
		for it: String in m.get("itens", []):
			if not it in out:
				out.append(it)
	var pet: Dictionary = vida.get("pet", {})
	if not pet.is_empty() and not "foto_pet" in out:
		out.append("foto_pet")
	if int(vida.get("filhos", 0)) > 0:
		out.append("desenho_filho")
	for m: Dictionary in manias():
		match str(m.get("id", "")):
			"cafe_toda_hora": out.append("copinhos")
			"hidratado": out.append("garrafa_agua")
	return out


func desk_owner() -> Dictionary:
	## O que o escritório precisa para montar a mesa desta pessoa (DeskProps).
	var cores: Array = []
	var tm := str(vida.get("time", ""))
	for t: Dictionary in DB.details.get("times", []):
		if str(t.get("nome", "")) == tm:
			cores = t.get("cores", [])
	return {"itens": desk_items(), "estilo": mesa_estilo(), "time_cores": cores, "sexo": sexo, "nome": apelido}


func g(text: String) -> String:
	## "(a)" e "ele(a)" na forma certa para a pessoa.
	return OfficeSim.gtext(text, sexo == "f")


func relationship_status() -> String:
	# A ficha de origem continua intacta para o criador e para um eventual término.
	var peer: String = mente.get("peer_partner", "")
	if caso or (peer != "" and relacoes.get(peer, {}).get("stage") == "couple"):
		return "namorando"
	return str(vida.get("estado_civil", ""))


func life_facts(all := false) -> Array:
	## [chave, frase] do que se sabe da vida dela. Sem `all`, só o que o chefe já descobriu.
	var out: Array = []
	var ec := relationship_status()
	if ec != "":
		var txt := g(str((DB.details.get("estado_civil", {}) as Dictionary).get(ec, ec)))
		var nf := int(vida.get("filhos", 0))
		if nf > 0:
			txt += ", %d %s" % [nf, "filho" if nf == 1 else "filhos"]
		out.append(["estado_civil", _cap(txt)])
	var pet: Dictionary = vida.get("pet", {})
	if not pet.is_empty():
		out.append(["pet", "Tem %s %s %s" % [_art(str(pet.get("tipo", ""))), "chamada" if _fem_noun(str(pet.get("tipo", ""))) else "chamado", str(pet.get("nome", ""))]])
	var tr := _detail("transportes", str(vida.get("transporte", "")))
	if not tr.is_empty():
		out.append(["transporte", _cap(g(str(tr.get("texto", ""))))])
	if str(vida.get("time", "")) != "":
		var tm := str(vida["time"])
		out.append(["time", _cap(tm) if tm.begins_with("não") else "Torce pro " + tm])
	if str(vida.get("cafe", "")) != "":
		out.append(["cafe", "Café: " + str(vida["cafe"])])
	if str(vida.get("comida", "")) != "":
		out.append(["comida", "Comida favorita: " + str(vida["comida"])])
	if str(vida.get("musica", "")) != "":
		out.append(["musica", "Ouve " + str(vida["musica"])])
	for gd: Dictionary in gostos():
		out.append(["gosto_" + str(gd["id"]), _cap(g(str(gd.get("texto", ""))))])
	for m: Dictionary in manias():
		out.append(["mania_" + str(m["id"]), _cap(g(str(m.get("texto", ""))))])
	if all:
		return out
	return out.filter(func(f: Array) -> bool: return f[0] in conhecidos)


func _fem_noun(tipo: String) -> bool:
	return tipo in ["calopsita", "tartaruga", "gata", "cadela"]


func _art(tipo: String) -> String:
	return ("uma " if _fem_noun(tipo) else "um ") + tipo


func _cap(s: String) -> String:
	return s if s == "" else s[0].to_upper() + s.substr(1)


func t(k: String) -> float:
	return float(tracos.get(k, 0.5))


func v(k: String) -> float:
	return float(estado.get(k, 50.0)) / 100.0


func add(k: String, delta: float) -> void:
	estado[k] = clampf(float(estado.get(k, 50.0)) + delta, 0.0, 100.0)


func rel(other: String) -> Dictionary:
	if not relacoes.has(other):
		relacoes[other] = {"amizade": 0.0, "atracao": 0.0}
	return relacoes[other]


func add_rel(other: String, key: String, delta: float) -> void:
	var r := rel(other)
	var lo := -100.0 if key == "amizade" else 0.0
	r[key] = clampf(float(r[key]) + delta, lo, 100.0)


func present() -> bool:
	return status == "presente" or status == "saindo"


func gone() -> bool:
	return status in ["demitido", "demissionario", "morto"]


func lembrar(dia: int, texto: String) -> void:
	memoria.push_front({"dia": dia, "texto": texto})
	if memoria.size() > 14:
		memoria.pop_back()


func vezes(acao: String, agora: float, janela := 4320.0) -> int:
	var n := 0
	for m: float in historico.get(acao, []):
		if agora - m <= janela:
			n += 1
	return n


func ultima(acao: String) -> float:
	var arr: Array = historico.get(acao, [])
	return arr[-1] if not arr.is_empty() else -1e9


func registrar(acao: String, agora: float) -> void:
	if not historico.has(acao):
		historico[acao] = []
	historico[acao].append(agora)


func doing(act_id: String) -> bool:
	return str(act.get("id", "")) == act_id


func vars(ctx: Dictionary) -> Dictionary:
	## Variáveis para as fórmulas (Expression) de atividades, reações e eventos.
	var out := ctx.duplicate()
	for k: String in ESTADO:
		out[k] = v(k)
	for k: String in NECESSIDADES:
		out[k] = v(k)
	for k: String in tracos:
		out["t_" + k] = tracos[k]
	out["habilidade"] = habilidade
	out["atracao"] = atracao_chefe
	out["caso"] = 1.0 if caso else 0.0
	out["recusou"] = 1.0 if recusou else 0.0
	out["queixas"] = float(queixas)
	out["assedio"] = float(assedio)
	out["idade"] = float(idade)
	out["salario"] = salario
	out["segredo"] = 1.0 if has_known_open_secret() else 0.0
	out["segredos"] = float(segredos.size() - segredos_resolvidos.size())
	return out


func has_known_open_secret() -> bool:
	for s: String in segredos_conhecidos:
		if not s in segredos_resolvidos:
			return true
	return false


func feeling_word() -> String:
	## Como ele parece estar, numa palavra, para o painel.
	if v("estresse") > 0.75:
		return "no limite"
	if v("humor") < 0.25:
		return "arrasado(a)"
	if v("energia") < 0.25:
		return "exausto(a)"
	if v("humor") > 0.75 and v("motivacao") > 0.65:
		return "empolgado(a)"
	if v("satisfacao") < 0.3:
		return "insatisfeito(a)"
	if v("medo") > 0.65:
		return "com medo de você"
	if v("humor") > 0.6:
		return "de bom humor"
	return "normal"
