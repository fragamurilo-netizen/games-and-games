class_name NightDesign
extends RefCounted


static func fields() -> Array:
	return []


static func presets() -> Array:
	return []


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)
