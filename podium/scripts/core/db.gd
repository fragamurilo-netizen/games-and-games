extends Node
## Dados do jogo (data/*.json) carregados uma vez.

var countries: Array = []
var names := {}
var sports: Array = []
var collections := {}
var uniform_styles := {}
var sport_by_id := {}
var rm := {}                       # recorde mundial de catálogo por prova; o que cai no jogo fica em Recordes
var potencias := {}                # prova ou esporte: países em ordem de tradição
var quadro := {}                   # medalhas reais somadas de cada país: {verao: [o, p, b], inverno: [...]}
var ordem: Array = []              # países em ordem alfabética, para as telas de escolha
var _por_codigo := {}
var _lugar := {}                   # chave de potencias: {país: lugar}


func _enter_tree() -> void:
	names = read("nomes")
	countries = read("paises").get("paises", [])
	sports = read("esportes").get("esportes", [])
	collections = read("colecoes")
	# Índice por esporte. Os trios de moldes são montados só ao vestir.
	for filename: String in ["estilos_provas","estilos_quadras","estilos_campos"]:
		var design := read(filename)
		for i in design.get("esportes",[]).size():
			uniform_styles[design.esportes[i]] = [i,design.delegacoes]
	for e: Dictionary in sports:
		sport_by_id[str(e.id)] = str(e.esporte)
		if e.has("rm"):
			rm[str(e["id"])] = float(e["rm"])
	potencias = read("potencias")
	quadro = read("quadro")
	for c: Dictionary in countries:
		_por_codigo[str(c["cod"])] = c
	ordem = countries.duplicate()
	ordem.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _chave(a["nome"]) < _chave(b["nome"]))


static func read(n: String) -> Dictionary:
	var path := "res://data/%s.json" % n
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## Nome sem acento, para Áustria não cair depois de Zimbábue.
static func _chave(s: String) -> String:
	var out := s.to_lower()
	for k: Array in [["á", "a"], ["â", "a"], ["ã", "a"], ["é", "e"], ["ê", "e"], ["í", "i"], ["ó", "o"], ["ô", "o"], ["õ", "o"], ["ú", "u"], ["ç", "c"]]:
		out = out.replace(k[0], k[1])
	return out


func country(cod: String) -> Dictionary:
	return _por_codigo.get(cod, countries[0])


## Tradição do país na prova, de 0 (nenhuma) a 1 (a maior potência). A lista mais específica vale: prova, depois esporte.
func tradicao(e: Dictionary, cod: String) -> float:
	var id := str(e.get("id", ""))
	for k: String in [id, id.trim_suffix("_m").trim_suffix("_f"), str(e.get("forte", ""))]:
		if potencias.has(k):
			if not _lugar.has(k):
				var m := {}
				for i in (potencias[k] as Array).size():
					m[potencias[k][i]] = i
				_lugar[k] = m
			var l: int = _lugar[k].get(cod, -1)
			return 0.0 if l < 0 else 1.0 - l / float((potencias[k] as Array).size() + 2)
	return 0.0


## Provas em que o país briga por medalha, da mais forte para a menos: [[tradição, prova], ...].
func provas_fortes(cod: String, minimo := 0.55) -> Array:
	var out := []
	for e: Dictionary in sports:
		var v := tradicao(e, cod)
		if v >= minimo:
			out.append([v, e])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out
