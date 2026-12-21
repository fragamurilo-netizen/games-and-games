class_name RealRefino
extends RefCounted
## Ficha esportiva de partida de cada atleta real (3.67), pronta em `data/world/atletas_refino.json`
## (`tools/atletas_refino.py`): nível, os 18 atributos, arte de formação e segunda arte, os dois
## traços, o potencial, a base e o repertório de quem não tem números do UFC. Tudo sai da carreira
## inteira dele, luta a luta, com a mesma régua para o UFC e para as outras ligas.
##
## O que está escrito à mão no elenco (`atributos`, `tracos`, `estilo` de quem já foi caprichado,
## medidas, base) sempre prevalece. Num elenco importado só recebe a ficha quem continua igual ao do
## jogo na parte esportiva: o que a pessoa mudou é dela.

const PATH := "res://data/world/atletas_refino.json"
## Os campos do elenco que dizem como ele luta. Mudou um deles no arquivo importado, a ficha não entra.
const SPORT := ["ufcstats", "chave_ligas", "nascimento", "estilo", "estilo2", "perfil", "golpes", "tracos", "atributos"]

static var _data: Dictionary = {}
static var _shipped: Dictionary = {}


static func _doc() -> Dictionary:
	if _data.is_empty():
		var path := DataDB.WorldMod.path_for(PATH)
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_data = raw if raw is Dictionary and not (raw as Dictionary).is_empty() else {"_": {}}
	return _data


static func key_of(e: Dictionary) -> String:
	return String(e["ufcstats"]) if String(e.get("ufcstats", "")) != "" else RealWorld._league_key(e)


## A ficha da linha do elenco ({} para quem não tem ou foi mexido num elenco importado).
static func row(e: Dictionary) -> Dictionary:
	var r: Variant = _doc().get(key_of(e))
	if not r is Dictionary or not (r as Dictionary).has("a"):
		return {}
	if RealWorld.uses_import() and not _untouched(e):
		return {}
	return r


static func _untouched(e: Dictionary) -> bool:
	if _shipped.is_empty():
		for path: String in [RealWorld.BUNDLED, RealWorld.REGIONAL, RealWorld.PROSPECTS]:
			var cats: Dictionary = RealWorld._read(path).get("categorias", {})
			for div: String in cats:
				for it: Dictionary in cats[div]:
					_shipped[key_of(it)] = it
	var old: Dictionary = _shipped.get(key_of(e), {})
	if old.is_empty():
		return false
	for k: String in SPORT:
		if e.get(k) != old.get(k):
			return false
	return true


## A linha do elenco com o que faltava nela.
static func fill(e: Dictionary, r: Dictionary, gyms: Dictionary) -> Dictionary:
	var out := e.duplicate()
	out["estilo"] = String(r["e"])
	out["estilo2"] = String(r.get("e2", ""))
	if not (out.get("tracos") is Array and (out["tracos"] as Array).size() >= 2):
		out["tracos"] = r["t"]
	var born := String(r.get("nasc", "")).split("-")
	if not out.has("nascimento") and born.size() == 3:
		out["nascimento"] = int(born[0])
		out["mes"] = int(born[1])
	if not out.has("altura") and r.has("alt"):
		out["altura"] = int(r["alt"])
	if String(out.get("apelido", "")) == "" and r.has("ap"):
		out["apelido"] = String(r["ap"])
	if r.has("b") and not out.has("canhoto") and not out.has("alterna"):
		out["canhoto"] = int(r["b"]) == 1
		if int(r["b"]) == 2:
			out["alterna"] = true
	if not out.has("academia") and r.has("eq"):
		var gym := RealWorld._gym_named(gyms, String(r["eq"]))
		if gym != "":
			out["academia"] = gym
	if r.has("r"):
		out["_rep"] = (r["r"] as Dictionary).duplicate(true)
	return out


## Os 18 atributos, menos os que o elenco trava.
static func attributes(f: Fighter, e: Dictionary, r: Dictionary) -> void:
	var locked: Dictionary = e.get("atributos", {}) if e.get("atributos") is Dictionary else {}
	var values: Array = r["a"]
	for i in Fighter.ATTRS.size():
		var k: String = Fighter.ATTRS[i]
		if i < values.size() and not locked.has(k):
			f.attrs[k] = float(values[i])


## Solta o que só serve para montar o mundo.
static func release() -> void:
	_data = {}
	_shipped = {}
