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


static func from_data(d: Dictionary) -> Employee:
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
	e.estado["bexiga"] = randf_range(5, 35)
	e.estado["fome"] = randf_range(10, 30)
	e.estado["social"] = randf_range(20, 50)
	e.historia = str(d.get("historia", ""))
	e.capitulos = d.get("capitulos", [])
	e.segredos = d.get("segredos", [])
	for k: String in (d.get("relacoes", {}) as Dictionary):
		var r: Dictionary = d["relacoes"][k]
		e.relacoes[k] = {"amizade": float(r.get("amizade", 0)), "atracao": float(r.get("atracao", 0))}
	e.atracao_chefe = clampf(float(d.get("atracao_chefe", 0.15 + e.tracos["romantismo"] * 0.35 * randf())), 0.0, 1.0)
	e.aparencia = d.get("aparencia", {}).duplicate()
	e.aparencia["sexo"] = e.sexo
	e.aparencia["idade"] = e.idade
	e.gerado = bool(d.get("gerado", false))
	return e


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
	return status == "demitido" or status == "demissionario"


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
