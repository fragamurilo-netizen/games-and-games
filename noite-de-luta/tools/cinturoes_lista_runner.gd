extends Node
## Lista as ligas com ficha, placa e cores do cinturão nas duas edições. Serve para escolher o desenho de cada uma
## (scripts/ui/belts/belt_designs.gd): --runner=cinturoes_lista_runner

var out_dir := "user://cinturoes"


func _ready() -> void:
	for mirror: bool in [false, true]:
		RealWorld.activate(true, mirror)
		print("== ", "LOJA" if mirror else "PESSOAL")
		for nm: String in RealOrgs.doc().orgs:
			var shown := MirrorBrands.name_of(nm) if mirror else nm
			var ident := Promotions.ident_of_name(null, shown + " 1")
			var lk := OrgLook.of(ident)
			var b: Dictionary = lk.belt
			var tex := OrgLook.mark(lk, 256, true)
			print("%s|%s|key=%s|id=%s|liga=%s|%s|%s|%s|%s|%s|%s" % [nm, shown, lk.key, (lk.get("real", {}) as Dictionary).get("id", "-"), OrgMarks.league(ident), b.plate, b.strap.to_html(false), b.metal.to_html(false), b.gem.to_html(false), lk.accent.to_html(false), ("%.2f" % OrgMarks.aspect(tex)) if tex else "-"])
	get_tree().quit()
