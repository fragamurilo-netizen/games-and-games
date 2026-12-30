extends SceneTree
## Todas as sedes precisam montar com o mesmo perfil nos dois enquadramentos.
const Design := preload("res://scripts/ui/fight2d/venue_design.gd")
var failed := false
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failed = true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var aliases := ["UFC APEX", "VANTA Forum", "Meta APEX"]
	for location: String in aliases:
		var site := Design.new({"venue":location})
		_check(site.kind == Design.STUDIO and site.low_roof(), location)
	for city: String in Promotions.UFC_VENUES:
		var name := String(Promotions.UFC_VENUES[city])
		_check(Design.new({"city":city}).key == Design.new({"venue":name}).key, city)
		_check(Design.new({"venue":name}).key != "Arena", name)
	_check(Design.new({"city":"Las Vegas","ppv":true}).kind == Design.TOWERS, "Noite numerada em Las Vegas")
	_check(Design.new({"city":"Bangcoc","league":"one"}).key == "Lumpinee", "Lumpinee")
	_check(Design.new({"city":"Cidade nova"},0).key == "Ginásio", "Ginásio regional")
	_check(Design.new({"scale":"estadio"}).kind == Design.STADIUM, "Estádio")
	for key: String in Design.PLANS:
		var hall := Design.new({"venue":key})
		var container := Node3D.new()
		var planned := hall.build(container,0)
		var node := container.get_node("Arquibancada") as MultiMeshInstance3D
		var batch := node.multimesh
		_check(batch.instance_count > 30 and batch.instance_count < 1800, key + " lotes")
		var safe := planned.size() == batch.instance_count
		for i in batch.instance_count:
			var pose := planned[i] if DisplayServer.get_name() == "headless" else batch.get_instance_transform(i)
			if not pose.is_finite() or Vector2(pose.origin.x,pose.origin.z).length() < 17.0:
				safe = false
		_check(safe, key + " área livre")
		_check(hall.rows(4) >= 2 and hall.rows(8) <= 8, key + " arquibancada")
		container.free()
	print("Cenografia • ", Design.PLANS.size(), " perfis, ", checks, " verificações")
	quit(1 if failed else 0)
