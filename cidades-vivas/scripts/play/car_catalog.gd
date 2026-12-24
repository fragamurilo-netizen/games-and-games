class_name CarCatalog
extends RefCounted
## Catálogo dos veículos à venda (data/traffic/concessionarias.json + data/vehicles*): marca, modelo,
## ano, preço, ficha técnica, cores e as fotos de estúdio. Celular e concessionária leem daqui.

const FILE := "res://data/traffic/concessionarias.json"
const PHOTOS := "res://assets/catalogo/"
const Aurora := preload("res://scripts/ui/aurora.gd")
const VIEWS := ["frente", "tras", "interior"]

static var _cfg: Dictionary = {}
static var _ids: Array = []


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _cfg


## Tudo o que se vende, do mais barato ao mais caro. Veículo de serviço público não entra.
static func ids() -> Array:
	if _ids.is_empty():
		for id: String in DB.vehicles:
			var d: Dictionary = DB.vehicles[id]
			if d.get("classe") in ["carro", "moto", "caminhao"] and String(d.get("servico", "")) == "" and int(d.get("valor", 0)) > 0:
				_ids.append(id)
		_ids.sort_custom(func(a: String, b: String) -> bool: return price(a) < price(b) if price(a) != price(b) else a < b)
	return _ids


static func entry(id: String) -> Dictionary:
	return (cfg()["modelos"] as Dictionary).get(id, {})


static func brand(id: String) -> String:
	return String(entry(id).get("marca", ""))


static func title(id: String) -> String:
	return String(entry(id).get("nome", DB.vehicles[id]["nome"]))


static func full_name(id: String) -> String:
	return (brand(id) + " " + title(id)).strip_edges()


static func year(id: String) -> int:
	return int(entry(id).get("ano", 0))


static func is_used(id: String) -> bool:
	return year(id) > 0 and year(id) < int(cfg()["ano_novo"])


static func segment(id: String) -> String:
	return String(entry(id).get("segmento", "passeio"))


## Loja que vende o modelo: usado vai para os seminovos, o resto pela linha de cada loja.
static func store_of(id: String) -> String:
	var seg := segment(id)
	var fallback := ""
	for s: Dictionary in cfg()["lojas"]:
		if not seg in s["segmentos"]:
			continue
		if (s["id"] == "seminovos") == is_used(id):
			return s["id"]
		if fallback == "":
			fallback = s["id"]
	return fallback if fallback != "" else String(cfg()["lojas"][0]["id"])


static func store(id: String) -> Dictionary:
	for s: Dictionary in cfg()["lojas"]:
		if s["id"] == id:
			return s
	return {}


## Loja aberta agora? Fecha aos domingos.
static func open_now() -> bool:
	var day := Clock.weekday()
	if day == 0:
		return false
	var hours: Array = cfg()["sabado" if day == 6 else "horario"]
	return Clock.hour_f() >= float(hours[0]) and Clock.hour_f() < float(hours[1])


static func price(id: String) -> int:
	return int(DB.vehicles[id].get("valor", 0))


static func colors(id: String) -> Array:
	var out: Array = (DB.vehicles[id].get("cores", ["#d8d8d6"]) as Array).map(func(c: String) -> Color: return Color(c))
	return out


static func photo(id: String, view := "frente") -> Texture2D:
	var path := PHOTOS + id + "_" + view + ".webp"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Ficha técnica em linhas [rótulo, valor], da mesma mecânica que o carro usa na rua.
static func specs(id: String) -> Array:
	var d: Dictionary = DB.vehicles[id]
	var pt := Powertrain.new()
	pt.setup(d, float(d.get("massa", 1200)))
	var gearbox := "%s, %d marchas" % [{"manual": "Manual", "automatico": "Automático"}.get(pt.gearbox, "Direto"), pt.gears]
	return [
		["Motor", "Elétrico" if pt.kind == "eletrico" else "%d cilindro%s%s" % [pt.cylinders, "" if pt.cylinders == 1 else "s", " a diesel" if pt.kind == "diesel" else ""]],
		["Potência", "%d cv" % roundi(pt.cv)],
		["Câmbio", "Uma marcha" if pt.gears == 1 else gearbox],
		["Tração", pt.drive.capitalize()],
		["Velocidade máxima", "%d km/h" % roundi(float(d.get("vel_max", 40.0)) * 3.6)],
		["Lugares", str(int(d.get("assentos", 2)))],
		["Peso", "%s kg" % Aurora.amount(int(d.get("massa", 1200)))],
	]
