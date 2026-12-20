extends Node
## godot --headless --path . -- --tool=frota_fauna_test
## Confere as versões equipadas, a reutilização de moldes e as articulações de cada espécie.

var _failed := 0
var _animals := 0
var _equipment := 0


func _check(ok: bool, info: String) -> void:
	if not ok:
		_failed += 1
		printerr(info)


func _fauna() -> void:
	for id: String in DB.animals.especies:
		var species: Dictionary = DB.animals.especies[id]
		_check(species.has("por_km2") or species.has("lugares"), id + " sem habitat")
		var variants: Array = species.get("variantes", [])
		for variant in maxi(1, variants.size()):
			var a := Animal.new()
			a.setup(null, id, variant, Vector3.ZERO, 71)
			var b := AnimalBuilder.instantiate(id, variant)
			_check(a.body.get_node("corpo").mesh == b.get_node("corpo").mesh, id + " duplicou a malha")
			var legs: Array = a.body.get_meta("pernas")
			_check(legs.size() == (2 if species.corpo == "ave" else 4), id + " articulações")
			a.speed = float(species.andar)
			a._animate(0.1)
			for part: MeshInstance3D in a.body.find_children("*", "MeshInstance3D", true, false):
				var bounds := part.get_aabb()
				_check(bounds.has_volume() and bounds.is_finite(), id + " malha inválida")
			if species.corpo == "ave":
				a.state = Animal.FLY
				a._animate(0.1)
				_check(is_equal_approx(a.body.get_node("asa_e").scale.x, 1.0), id + " asa aberta")
				a.state = Animal.IDLE
				a._animate(0.1)
				_check(a.body.get_node("asa_e").rotation.y > 1.0 and a.body.get_node("asa_d").rotation.y < -1.0, id + " asa recolhida")
			a.free()
			b.free()
			_animals += 1


func _vehicles() -> void:
	for def: Dictionary in DB.vehicles.values():
		if not def.has("carroceria_base"):
			continue
		var id := String(def.id)
		var base: Dictionary = DB.vehicles[def.carroceria_base]
		for dimension in ["comp", "alt", "larg", "entre_eixos", "roda", "assentos"]:
			_check(def[dimension] == base[dimension], id + " não corresponde ao molde em " + dimension)
		_check(def.transito > 0, id + " fora do trânsito")
		var a := VehicleCache.build(def, Color.RED)
		var b := VehicleCache.build(base, Color.BLUE)
		var c := VehicleCache.build(def, Color.WHITE)
		_check(a.body.mesh == b.body.mesh, id + " duplicou a carroceria")
		var item := a.root.get_node("equipamento") as MeshInstance3D
		_check(item.mesh == c.root.get_node("equipamento").mesh, id + " duplicou a carga")
		_check(item.mesh.get_surface_count() == 1, id + " carga em várias superfícies")
		var bounds := item.get_aabb()
		_check(bounds.has_volume() and bounds.is_finite(), id + " dimensões")
		_check(bounds.end.x < def.larg * 0.5 and bounds.position.x > -def.larg * 0.5, id + " largura da carga")
		_check(bounds.end.z < def.comp * 0.5 and bounds.position.z > -def.comp * 0.5, id + " comprimento da carga " + str(bounds))
		for parts in [a, b, c]:
			parts.root.free()
		_equipment += 1


func _ready() -> void:
	_fauna()
	_vehicles()
	_check(_animals > 0 and _equipment > 0, "Catálogo vazio")
	print("Frota e fauna · %d espécies · %d variações · %d veículos · %d conjuntos de acessórios · %d falhas" % [
		DB.animals.especies.size(), _animals, DB.vehicles.size(), _equipment, _failed])
	get_tree().quit(1 if _failed else 0)
