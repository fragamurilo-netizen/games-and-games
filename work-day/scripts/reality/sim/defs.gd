extends RefCounted
## Tabelas da simulação lidas de data/reality/ e índices rápidos. Uma instância por processo (get_db()).

const DIR := "res://data/reality/"
const EMO := ["felicidade", "tristeza", "ansiedade", "raiva", "medo", "vergonha", "culpa", "orgulho", "esperanca", "frustracao",
	"solidao", "saudade", "tedio", "entusiasmo", "desconfianca", "alivio", "estresse", "euforia", "exaustao"]
## Meia-vida de cada emoção em horas de jogo.
const EMO_HL := [7.0, 14.0, 9.0, 6.0, 8.0, 6.0, 26.0, 10.0, 20.0, 9.0, 12.0, 30.0, 3.0, 5.0, 30.0, 4.0, 18.0, 2.5, 20.0]
const REL := ["afinidade", "confianca", "respeito", "admiracao", "intimidade", "atracao", "lealdade", "ressentimento", "rivalidade",
	"ciume", "medo", "dependencia", "compatibilidade", "interesse", "conflitos", "credibilidade", "reciprocidade"]
const NEED := ["fome", "sede", "sono", "energia", "higiene", "conforto", "diversao", "social", "privacidade", "afeto", "reconhecimento", "exercicio", "calma"]
## Quanto cada necessidade cai por hora.
const NEED_RATE := [0.16, 0.2, 0.055, 0.05, 0.07, 0.06, 0.09, 0.1, 0.05, 0.05, 0.035, 0.035, 0.03]
const SKILLS := ["forca", "equilibrio", "coordenacao", "resistencia", "memoria", "concentracao", "raciocinio", "agilidade", "natacao", "cozinha"]
enum { AFIN, CONF, RESP, ADMI, INTI, ATRA, LEAL, RESS, RIVA, CIUM, MEDO, DEPE, COMP, INTE, CONFL, CRED, RECI }
const F_REL := 19
const F_NEED := 36
const F_CTX := 49
const CTX := ["festa", "manha", "noite", "bebado", "refeicao", "comprometido", "casal", "beijaram", "alvo_triste", "vitoria_dele", "perto_voto", "pode_votar", "mesma_alianca",
	"sem_alianca", "alvo_lider", "em_grupo", "casa_suja", "ress_dele", "tem_novidade", "sabe_perigo", "sabe_voto_contra", "tem_desafeto", "defende", "mesmo_alvo", "gosta_do_alvo", "sobrio"]

static var _db: RefCounted

var regras: Dictionary
var tracos: Dictionary
var trait_names: Array
var tix: Dictionary = {}
var eix: Dictionary = {}
var rix: Dictionary = {}
var nix: Dictionary = {}
var inter: Array = []          # definições compiladas
var inter_by: Dictionary = {}
var i_base := PackedFloat32Array()     # colunas soltas do catálogo, para a escolha ser rápida
var i_max := PackedFloat32Array()
var i_ix: Array = []
var i_w: Array = []
var i_cond: Array = []
var ativ: Array = []
var ativ_by: Dictionary = {}
var publico: Dictionary
var elenco: Dictionary
var provas: Array = []


static func db() -> RefCounted:
	if _db == null:
		_db = new()
		_db._load()
	return _db


static func read(f: String) -> Variant:
	var p := DIR + f
	if not FileAccess.file_exists(p):
		return null
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if v == null:
		push_error("JSON inválido: " + p)
	return v


func _load() -> void:
	regras = read("regras.json")
	tracos = read("tracos.json")
	publico = read("publico.json")
	elenco = read("elenco.json")
	provas = read("provas.json") if FileAccess.file_exists(DIR + "provas.json") else []
	trait_names = (tracos["nomes"] as Dictionary).keys()
	for i in trait_names.size():
		tix[trait_names[i]] = i
	for i in EMO.size():
		eix[EMO[i]] = i
	for i in REL.size():
		rix[REL[i]] = i
	for i in NEED.size():
		nix[NEED[i]] = i
	for d: Dictionary in read("interacoes.json"):
		_flat(d, "util")
		_flat(d, "rec")
		var cc: Array = []
		for c: Array in d["cond"]:
			cc.append([feat("k.ress_dele" if c[0] == "r.ressentimento_dele" else c[0]), c[1] == ">", float(c[2])])
		d["cond_c"] = cc
		for k: String in ["ok", "no"]:
			var e: Dictionary = d[k]
			d[k + "_c"] = {"ab": _pairs(e["ab"], rix), "ba": _pairs(e["ba"], rix), "ea": _pairs(e["ea"], eix), "eb": _pairs(e["eb"], eix)}
		d["ix"] = inter.size()
		inter.append(d)
		i_base.append(float(d["base"]))
		var mx := 0.0
		for w: float in d["util_w"]:
			mx += maxf(w, 0.0) * 0.62
		i_max.append(mx)
		i_ix.append(d["util_i"])
		i_w.append(d["util_w"])
		i_cond.append(d["cond_c"])
		inter_by[d["id"]] = d
	for a: Dictionary in read("atividades.json"):
		a["ix"] = ativ.size()
		a["need_c"] = _pairs(a["need"], nix)
		a["util_c"] = _pairs(a["util"], tix)
		ativ.append(a)
		ativ_by[a["id"]] = a


func _pairs(d: Dictionary, ix: Dictionary) -> Array:
	var out: Array = []
	for k: String in d:
		if ix.has(k):
			out.append([ix[k], float(d[k])])
		else:
			push_error("chave desconhecida: " + k)
	return out


## Vetor de características do momento: emoções, relação com o alvo, carências e contexto. Traço não muda: é somado uma vez por pessoa.
func feat(k: String) -> int:
	var n := k.substr(2)
	match k[0]:
		"e": return eix[n]
		"r": return F_REL + int(rix[n])
		"s": return F_NEED + int(nix[n])
		"k":
			var i := CTX.find(n)
			if i < 0:
				push_error("contexto desconhecido: " + n)
			return F_CTX + i
	push_error("característica desconhecida: " + k)
	return 0


func _flat(d: Dictionary, key: String) -> void:
	var tr: Array = []
	var ix := PackedInt32Array()
	var w := PackedFloat32Array()
	for k: String in d[key]:
		if k[0] == "t" or k[0] == "n":
			tr.append([tix[k.substr(2)], float(d[key][k]), k[0] == "t"])
		else:
			ix.append(feat(k))
			w.append(float(d[key][k]))
	d[key + "_t"] = tr
	d[key + "_i"] = ix
	d[key + "_w"] = w


func trait_part(p: RefCounted, key: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for d: Dictionary in inter:
		var x := 0.0
		for t: Array in d[key + "_t"]:
			x += ((p.tv[t[0]] - 0.35) if t[2] else (0.65 - p.tv[t[0]])) * t[1]
		out.append(x)
	return out
