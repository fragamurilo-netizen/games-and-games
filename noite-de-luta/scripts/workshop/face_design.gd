class_name FaceDesign
extends RefCounted


static func fields() -> Array:
	return []


static func presets() -> Array:
	return []


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func put_on(_f: Fighter, _raw: Variant) -> void:
	pass


static func taken_from(_f: Fighter, _w: GameWorld) -> Dictionary:
	return {}


static func touched(_f: Fighter) -> bool:
	return false
