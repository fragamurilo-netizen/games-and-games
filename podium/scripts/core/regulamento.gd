class_name Regulamento
extends RefCounted
## Regulamentos por edição dos Jogos (data/regulamentos.json). Cada edição guarda só o que muda em relação à anterior a
## ela na lista, então a regra de 2008 vale até alguém dizer que mudou.
## `Regulamento.r("mesa", "pontos", 11)` lê uma regra; `Regulamento.formato(ev)` diz as fases da prova.

const ATUAL := "2028"
static var ano := ATUAL
static var _d := {}
static var _junto := {}            # edição -> regras já somadas


static func dados() -> Dictionary:
	if _d.is_empty():
		_d = DB.read("regulamentos")
	return _d


static func anos() -> Array:
	var l: Array = dados().get("edicoes", {}).keys()
	l.sort()
	return l


static func edicao() -> Dictionary:
	return dados().get("edicoes", {}).get(ano, {})


static func _regras() -> Dictionary:
	if _junto.has(ano):
		return _junto[ano]
	var out := {}
	for a: String in anos():
		if a > ano:
			break
		var rs: Dictionary = dados()["edicoes"][a].get("regras", {})
		for m: String in rs:
			if not out.has(m):
				out[m] = {}
			(out[m] as Dictionary).merge(rs[m], true)
	_junto[ano] = out
	return out


## Uma regra da modalidade (chaves de atributos.json) na edição escolhida.
static func r(mod: String, chave: String, padrao: Variant = null) -> Variant:
	return (_regras().get(mod, {}) as Dictionary).get(chave, padrao)


## A prova existe nesta edição?
static func tem(ev: Dictionary) -> bool:
	var fora: Array = edicao().get("fora", [])
	return not (Atributos.modalidade(ev) in fora or str(ev.get("id", "")) in fora)


## Fases, inscritos, cota por país, índice e desempates da prova. Vazio: só o formato rápido.
static func formato(ev: Dictionary) -> Dictionary:
	var fs: Dictionary = dados().get("formatos", {})
	var f: Dictionary = (fs.get(Atributos.modalidade(ev), {}) as Dictionary).duplicate()
	f.merge(fs.get(str(ev.get("id", "")), {}), true)
	var m: Variant = r(Atributos.modalidade(ev), "formato")
	if m is Dictionary:
		f.merge(m, true)
	return f
