extends Node
## godot --headless --path . -- --tool=lojas_mapa   mostra onde caíram as concessionárias


func _ready() -> void:
	var d := WorldData.new()
	d.load_all()
	var plan := DealershipPlan.of(d)
	for l: Dictionary in plan.lots:
		print("%s  (%.0f, %.0f)  %s  %s  nota %.2f  chão %.1f rua %.1f" % [l["nome"], l["x"], l["z"], l["rua"], d.district_info(l["x"], l["z"]).get("nome", "?"), l["nota"], l["y"], l["y_rua"]])
	print("%d lojas em %d ms" % [plan.lots.size(), plan.ms])
	get_tree().quit(0 if plan.lots.size() == (CarCatalog.cfg()["lojas"] as Array).size() else 1)
