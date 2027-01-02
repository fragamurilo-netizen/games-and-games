extends BaseScreen
## Mapa do mundo: a casa do jogador, as noites marcadas e o rastro do que ele já viveu em cada cidade. Tocar numa cidade
## imprime a folha dela: os cartazes de lá, quem já lutou ali e as academias.

var _map: WorldMap
var _sheet: VBoxContainer
var _last := ""
## O país aberto na folha, no lugar de uma cidade.
var _land := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mapa do mundo"
	max_content_width = 1700.0
	_land = String(p.get("land", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if w.is_president():
		screen_subtitle = I18n.t("Mais tinta, mais popular")
		UIManager.refresh_chrome()
	reset()
	hide_footer()
	var places := WorldPlaces.all(w)
	_map = WorldMap.new()
	_map.setup(w, places)
	var side := HubKit.wide()
	_map.torn = Vector4(0, 7, 0, 9) if side else Vector4(0, 7, 0, 0)
	_map.custom_minimum_size.y = maxf(300.0, UILayout.viewport.y - 130.0 if side else HubKit.free_height() * 0.60)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.picked.connect(_open)
	_map.land.connect(_country)
	var page := beside(_map, 1.5)
	page.add_theme_constant_override(&"separation", 0 if not side else UITokens.S3)
	_sheet = UIKit.vbox(0)
	page.add_child(_sheet)
	var start := _start(places)
	_map.ties = WorldMap.ties_of(w, places)
	_map.open_on(start)
	if _land != "" and w.is_president():
		_country(_land)
		# A vista só se acerta quando a coluna já tem largura.
		_map.chosen = null
		_map.open_at(Atlas.projeta(Atlas.graus("", _land)), 0.34)
	elif start != null:
		_open(start, false)


## Onde o mapa abre: o que pediram, a próxima noite da casa ou a própria casa.
func _start(places: Array[WorldPlaces.Place]) -> WorldPlaces.Place:
	var want := _last if _last != "" else String(params.get("place", ""))
	for p in places:
		if p.key() == want:
			return p
	return WorldPlaces.first(places)


func _open(p: WorldPlaces.Place, go := true) -> void:
	_last = p.key()
	_land = ""
	UIKit.clear(_sheet)
	_sheet.add_child(WorldCity.sheet(world(), p, HubKit.wide(), _country))
	if go:
		_map.fly(p.at, minf(_map.span, 0.30), 0.45)


func _country(nation: String) -> void:
	_land = Publico.pais(nation)
	UIKit.clear(_sheet)
	_sheet.add_child(WorldCountry.sheet(world(), _land, HubKit.wide(), _map.places))
