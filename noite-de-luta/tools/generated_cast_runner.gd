extends Node
## godot --script res://tools/design_shots.gd -- --runner=generated_cast_runner --out=DIR
## A mesma ficha percorre os quatro caminhos visuais sem ajustes manuais.
## Use --div=F57 para uma categoria ou --headless para conferir só os dados.
const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const Model := preload("res://scripts/ui/components/fit_preview_3d.gd")
const WIDTH := 1560
const HEIGHT := 440
const WHITE := Color("F5F6F7")
const SILVER := Color("B4BDCB")
var out_dir := "user://safra"
var checks := 0
var fails := 0
var faces := {}
var roster := []


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(message)


static func _title(parent: Node, what: String, pos: Vector2, px: int, color: Color, wide := 376) -> void:
	var t := Label.new()
	t.text = what
	t.position = pos
	var font := BrandLogo.font(800 if px > 25 else 600, 79)
	t.add_theme_font_override(&"font", font)
	while px > 15 and font.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > wide:
		px -= 1
	t.add_theme_color_override(&"font_color",color)
	t.add_theme_font_size_override(&"font_size",px)
	parent.add_child(t)


func _confirm(w: GameWorld, f: Fighter) -> void:
	var rng := w.rng.state
	var old := f.look.duplicate(true)
	var original := Portraits.spec_of(w, f, "realista")
	var drawing := Portraits.spec_of(w, f, "2d")
	var rig := Rig2D.from_fighter(w, f, 1.0)
	var restored := Fighter.from_dict(f.to_dict())
	var after := Portraits.spec_of(w, restored, "realista")
	var name := f.display_name()
	var id := Portraits.key_v(original, 2, Portraits.VERSION)
	if not f.is_female():
		var who := int(original.look.get("semente",f.face_seed))
		var source := Portraits.Studio.stored_parts(f.look, false)
		if source.x < 0:
			source = Portraits.Studio._parts(who, rig.face)
		var beard: int = Portraits.Studio.GROOM[source.x]
		_check(Portraits.Studio._beard_cost(rig.beard_kind, beard)<12.0,"Barba consistente · "+name)
	_check(f.vida.get("rep",{}).get("treino",false),"Repertório individual · "+name)
	_check(not faces.has(id), "Rosto repetido · "+name)
	faces[id] = true
	_check(original.get("procedural",false) and not drawing.get("procedural",false), "Estilos · "+name)
	_check(not original.has("photo") and not drawing.has("photo"), "Preparação sem foto · "+name)
	_check(original.age == w.age_of(f) and drawing.age == original.age, "Idade · "+name)
	_check(rig.fem == f.is_female() and rig.southpaw == f.southpaw, "Sexo e base · "+name)
	_check(rig.shorts == original.gear and rig.trim == drawing.trim, "Uniforme · "+name)
	# A envergadura é aplicada ao esqueleto antes de projetar os membros.
	var bones := AthleteAnatomy.measure(rig.face, f.height_cm, f.reach_cm)
	_check(is_equal_approx(rig.upper_arm, bones.upper_arm) and is_equal_approx(rig.forearm, bones.forearm)
		and rig.reach_k == 1.0, "Alcance · "+name)
	_check(id == Portraits.key_v(after,2,Portraits.VERSION), "Reconstrução · "+name)
	_check(Pose.parameters(f,original) == Pose.parameters(restored,after), "Porte após leitura · "+name)
	_check(w.rng.state == rng and f.look == old,"Apresentação preserva o jogo · "+name)


func _row(parent: Node, w: GameWorld, f: Fighter, i: int) -> Pose:
	var panel := ColorRect.new()
	panel.size = Vector2(WIDTH, HEIGHT)
	panel.position.y = i * HEIGHT
	panel.color = Color("14181E") if i != 1 else Color("0e1116")
	parent.add_child(panel)
	var category := String(DataDB.division(f.division).name)
	_title(panel,"%s    /    %s    /    %d ANOS" % [category.to_upper(),f.nation,w.age_of(f)],Vector2(38,42),21,Color("DFB979"))
	_title(panel,f.display_name().to_upper(),Vector2(38,85),45,WHITE)
	_title(panel,"%s     •     %s" % [f.record_text(), Styles.short(f.base).to_upper()],Vector2(38,146),28,WHITE)
	_title(panel,FighterGenerator.formation(f),Vector2(38,193),23,SILVER)
	_title(panel,"ALTURA                 ALCANCE              BASE",Vector2(38,289),17,SILVER)
	_title(panel,"%d cm" % f.height_cm,Vector2(38,313),27,WHITE)
	_title(panel,"%d cm" % f.reach_cm,Vector2(158,313),27,WHITE)
	_title(panel,f.stance_name(),Vector2(283,313),27,WHITE,125)
	var bust := Pose.new()
	bust.setup(w, f, Pose.HALF)
	bust.position = Vector2(397,16)
	bust.size = Vector2(332,408)
	panel.add_child(bust)
	var body := BodyView.new()
	body.set_fighter(w, f)
	body.ref_cm = f.height_cm + 3
	body.position = Vector2(740,13)
	body.size = Vector2(177,414)
	panel.add_child(body)
	var profile := FighterStage.profile(w,f)
	profile.entry = false
	profile.position = Vector2(920,12)
	profile.size = Vector2(235,414)
	panel.add_child(profile)
	var model := Model.new()
	model.size = Vector2.ONE * 412
	model.position = Vector2(1140,14)
	panel.add_child(model)
	model.setup(w,f,{},412,0.39,false)
	return bust


func _ready() -> void:
	AppSettings.no_rigs = false
	AppSettings.reduce_motion = true
	AppSettings.portrait_style = "realista"
	var filter := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--div="):
			filter = arg.trim_prefix("--div=")
	var w := GameWorld.new()
	w.event_counters = {"_ufc_full":1,"_real":1}
	w.week = 52
	w.seed = 1478
	w.rng.seed = w.seed
	for div: Dictionary in DataDB.divisions():
		var group: Array[Fighter] = []
		for level: float in [53.0,68.0,82.0]:
			var f := FighterGenerator.make(w,div.id,level)
			w.fighters[f.id] = f
			_confirm(w,f)
			group.append(f)
			roster.append([f.division,f.display_name(),w.age_of(f),f.height_cm,f.reach_cm,f.record_text(),f.base])
		if (filter != "" and div.id != filter) or DisplayServer.get_name() == "headless":
			continue
		var seed_before := w.rng.state
		var vp := SubViewport.new()
		vp.size = Vector2i(WIDTH, HEIGHT*3)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var portraits: Array[Pose] = []
		for i in group.size():
			portraits.append(_row(vp,w,group[i],i))
		var limit := Time.get_ticks_msec()+60000
		while Portraits.pending() and Time.get_ticks_msec()<limit:
			await get_tree().process_frame
		for i in 5:
			await RenderingServer.frame_post_draw
		for p: Pose in portraits:
			_check(p.texture != null,"Imagem carregada · "+String(div.id))
		_check(seed_before == w.rng.state, "Vistas preservam a semente · "+String(div.id))
		var file := out_dir.path_join("safra-"+String(div.id)+".png")
		_check(vp.get_texture().get_image().save_png(file) == OK, file)
		vp.queue_free()
		await get_tree().process_frame
	_check(roster.size()==36, "Doze categorias de MMA")
	print("Atletas gerados • ",roster.size()," fichas, ",faces.size()," rostos, ",checks," verificações e ",fails," falhas")
	get_tree().quit(1 if fails else 0)
