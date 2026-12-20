extends RefCounted
## A ficha tem um peso para a simulação. Na publicação inicial do UFC, um
## mesmo atleta pode ocupar posições em dois pesos sem ter dois contratos.


static var _groups := {}


static func active(w: GameWorld) -> bool:
	return RealWorld.is_real(w) and Promotions.expanded(w) and int(w.event_counters.get(Rankings.UFC_OPENING_WEEK, -1)) == w.week


## Como w.rankings[div], sem o campeão. As linhas do segundo peso só entram
## na apresentação. Nunca use esta lista para escolher adversários.
static func ids(w: GameWorld, div: String) -> Array:
	var local: Array = w.rankings.get(div, [])
	if not active(w):
		return local
	if _groups.is_empty():
		_groups = DataDB._load(RealWorld.UFC_RANKINGS).categorias
	var groups := _groups
	if not groups.has(div):
		return local
	var names := {}
	for weight: String in groups:
		for fid in (w.rankings.get(weight, []) as Array).slice(0, Rankings.RANKED):
			var f := w.fighter(int(fid))
			if f != null and not f.retired and Promotions.on_roster(w, f):
				names[f.display_name().strip_edges()] = f.id
	var order := local.duplicate()
	var published: Array = groups[div]
	for slot in range(1, published.size()):
		var key := String(published[slot].ficha)
		if MirrorWorld.is_mirror(w):
			key = MirrorWorld.athlete(key)
		var id := int(names.get(key, -1))
		if id >= 0 and not order.has(id):
			order.insert(mini(slot - 1, order.size()), id)
	return order
