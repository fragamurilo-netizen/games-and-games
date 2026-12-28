extends Node
## Banco: carrega o conteúdo de data/ uma vez. Nada aqui muda durante a partida; o estado vivo fica no Mundo.

var gente := {}
var generos := {}
var mercado := {}
var eventos := []
var roteiros := {}
var regiao_do_pais := {}


func _ready() -> void:
	carregar()


func carregar() -> void:
	if not gente.is_empty():
		return
	for p in _json("res://data/gente.json"):
		gente[p.id] = p
	generos = _json("res://data/generos.json")
	mercado = _json("res://data/mercado.json")
	eventos = _json("res://data/eventos.json")
	roteiros = _json("res://data/roteiros.json")
	for r in mercado.regioes:
		for p in mercado.regioes[r].paises:
			regiao_do_pais[p] = r


func genero(g: String) -> String:
	return generos[g].nome


func _json(caminho: String) -> Variant:
	var v = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	assert(v != null, "JSON inválido: " + caminho)
	return v
