class_name Atlas
extends RefCounted
## Onde cada cidade do jogo fica no mundo. Coordenadas em data/world/atlas.json; a projeção é a de Miller, a dos mapas de
## parede: as formas continuam reconhecíveis do equador à Escandinávia. A unidade é a largura do mundo: x vai de 0 a 1.

const FILE := "res://data/world/atlas.json"
## As latitudes que o mapa mostra.
const TOPO := 78.0
const FUNDO := -58.0

## De que país é cada pedaço de terra: o valor do pixel é a posição na lista (tools/mundi/bake_paises.py).
const PAISES := "res://assets/ui/mundo/paises.png"
const LISTA := "res://data/world/paises_mapa.json"

static var _doc := {}
static var _index: Image
static var _lands: Array = []


static func doc() -> Dictionary:
	if _doc.is_empty():
		_doc = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _doc


## Longitude e latitude. Cidade que não está na lista vale pela principal do país.
static func graus(city: String, nation: String) -> Vector2:
	var d := doc()
	var here: Dictionary = (d.cidades as Dictionary).get(nation, {})
	var p: Variant = here.get(_grafia(here, city))
	if p == null:
		p = (d.paises as Dictionary).get(nation)
	return Vector2(p[0], p[1]) if p != null else Vector2(-38.0, 20.0)


## O nome como se lê em português ("Praha" é Praga).
static func nome(city: String) -> String:
	return I18n.t(String(Pauta.CITY.get(city, city)))


static func conhece(city: String, nation: String) -> bool:
	var here: Dictionary = (doc().cidades as Dictionary).get(nation, {})
	return here.has(_grafia(here, city))


## A cidade como está no atlas: sem o estado ("Las Vegas, NV") e no nome de lá ("Joanesburgo" é Johannesburg).
static func _grafia(here: Dictionary, city: String) -> String:
	if here.has(city):
		return city
	var plain := city.get_slice(",", 0)
	if here.has(plain):
		return plain
	for k: String in here:
		if String(Pauta.CITY.get(k, "")) == plain:
			return k
	return city


static func _miller(lat: float) -> float:
	return 1.25 * log(tan(PI * 0.25 + 0.4 * deg_to_rad(lat))) / TAU


## A altura do mapa para uma largura de 1.
static func altura() -> float:
	return _miller(TOPO) - _miller(FUNDO)


static func projeta(g: Vector2) -> Vector2:
	return Vector2((g.x + 180.0) / 360.0, _miller(TOPO) - _miller(clampf(g.y, FUNDO, TOPO)))


## O caminho de volta: de um ponto do mapa para longitude e latitude.
static func desprojeta(p: Vector2) -> Vector2:
	var y := (_miller(TOPO) - p.y) * TAU
	return Vector2(fposmod(p.x, 1.0) * 360.0 - 180.0, rad_to_deg(2.5 * atan(exp(0.8 * y)) - 0.625 * PI))


static func lugar(city: String, nation: String) -> Vector2:
	return projeta(graus(city, nation))


## Distância pelo caminho do avião, em km.
static func km(a: Vector2, b: Vector2) -> float:
	var la := deg_to_rad(a.y)
	var lb := deg_to_rad(b.y)
	var h := pow(sin((lb - la) * 0.5), 2.0) + cos(la) * cos(lb) * pow(sin(deg_to_rad(b.x - a.x) * 0.5), 2.0)
	return 12742.0 * asin(sqrt(clampf(h, 0.0, 1.0)))


## Os pontos do caminho do avião entre dois lugares (graus), já projetados e sem salto na linha de data.
static func rota(a: Vector2, b: Vector2, n := 28) -> PackedVector2Array:
	var p := _vetor(a)
	var q := _vetor(b)
	var ang := p.angle_to(q)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var v := p if ang < 0.001 else (p * sin((1.0 - t) * ang) + q * sin(t * ang)) / sin(ang)
		var at := projeta(Vector2(rad_to_deg(atan2(v.y, v.x)), rad_to_deg(asin(clampf(v.z, -1.0, 1.0)))))
		if not out.is_empty():
			at.x += roundf(out[-1].x - at.x)
		out.append(at)
	return out


static func _vetor(g: Vector2) -> Vector3:
	var lon := deg_to_rad(g.x)
	var lat := deg_to_rad(g.y)
	return Vector3(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))


static func paises() -> Array:
	if _lands.is_empty():
		_lands = JSON.parse_string(FileAccess.get_file_as_string(LISTA))
	return _lands


## O país num ponto do mapa (já projetado). "" no mar.
static func pais_em(at: Vector2) -> String:
	if _index == null:
		_index = (load(PAISES) as Texture2D).get_image()
	var g := desprojeta(at)
	var x := posmod(floori((g.x + 180.0) / 360.0 * _index.get_width()), _index.get_width())
	var y := floori((TOPO - g.y) / (TOPO - FUNDO) * _index.get_height())
	if y < 0 or y >= _index.get_height():
		return ""
	var k := roundi(_index.get_pixel(x, y).r * 255.0)
	return String(paises()[k]) if k < paises().size() else ""
