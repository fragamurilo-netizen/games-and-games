extends Node
## Use uma pasta XDG_DATA_HOME temporária e vazia para as edições de teste.
## godot --script res://tools/design_shots.gd -- --runner=editor_unificado_runner --out=/tmp/editor
const Index := preload("res://scripts/systems/world_editor_index.gd")
var out_dir := "user://editor"
var failures := 0


func check(value: bool, label: String) -> void:
	print("ok   " if value else "FALHA   ",label)
	if not value:
		failures += 1


func shot(label: String) -> void:
	for i in 5:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		for i in 100:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label+".png"))


func _ready() -> void:
	if FileAccess.file_exists(Index.OVERLAY) or FileAccess.file_exists(Index.MIRROR_FILE):
		push_error("Use uma pasta de teste vazia.")
		get_tree().quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 7:
		await get_tree().process_frame
	await UIManager.screens_ready()
	if main.desktop != null:
		get_tree().root.size = Vector2i(1280,720)
	var athlete_id := ""
	for mirror in [true,false]:
		AppSettings.world_real = not mirror
		check(not WorldEditorBase.ready(),"Sem reutilizar o outro mundo")
		var expected := "Alan Peres" if mirror else "Alex Pereira"
		var prefix := "Ficticio" if mirror else "Real"
		var start := Time.get_ticks_msec()
		var base := WorldEditorBase.build_now()
		print("geração ",Time.get_ticks_msec()-start)
		var rows := Index.catalog(base)
		var ids := []
		var linked := {}
		var all_match := true
		var no_photo := true
		for row: Dictionary in rows.values():
			if row.name == expected:
				ids.append(row.id)
			var f := Index.career_fighter(base,row)
			if f == null or linked.has(f.id) or Index.row_for(base,f) != row.id:
				all_match = false
				continue
			linked[f.id] = true
			if mirror and (RealPhotos.eligible(f,base) or row.name in ["Alex Pereira","Ilia Topuria"]):
				no_photo = false
		print(expected," ",ids)
		check(ids.size() == 1,"Uma ficha no elenco para " + expected)
		check(all_match and linked.size() == base.fighters.size(),"IDs únicos nos %d atletas" % linked.size())
		check(no_photo,"Sem foto ou identidade cruzada")
		if ids.is_empty():
			break
		var id := String(ids[0])
		if mirror:
			athlete_id = id
		else:
			check(Index.code_for(athlete_id) == id,"Identidade esportiva estável")
		var f := Index.career_fighter(base,rows[id])
		check(f.nickname != "Teste independente","Apelido do outro mundo ausente")
		UIManager.goto("world_editor")
		await shot(prefix+"-Editor")
		var screen = UIManager.current()
		screen._query = "peres alan" if mirror else "pereira alex"
		screen._update()
		check(screen._first_id == id,"Busca por nome invertido")
		await shot(prefix+"-Busca")
		screen._open_hit()
		await shot(prefix+"-Perfil")
		screen = UIManager.current()
		screen._open_editor(base,f,rows[id],"hub")
		await shot(prefix+"-Atleta")
		var editor = UIManager.current()
		editor._edit.draft.nickname = "Teste independente" if mirror else "Teste local"
		editor._save()
		await shot(prefix+"-Salvo")
		check(Index.row_for(base,f) == id and Index.edits_of(id).get("nickname","") == f.nickname,"Gravação ligada ao ID")
		UIManager.goto("world_editor",{"org":"ufc"})
		await shot(prefix+"-Elenco")
		var gym := base.team(f.team_id)
		if gym != null:
			UIManager.goto("academias",{"editor":true,"gym":gym.name})
			await shot(prefix+"-Academia")
			UIManager.current().call("_athlete",base,f)
			await get_tree().process_frame
			check(UIManager.current().params.get("person") == id,"Academia abre o mesmo atleta")
		UIManager.goto("menu")
		await get_tree().process_frame
	check(Index.read_personal(Index.MIRROR_FILE).rows.size() == 1 and Index.read_personal().rows.size() == 1,"Arquivos independentes")
	MirrorWorld.pending = true
	var career := WorldGenerator.generate(2273,true)
	var chosen := Index.career_fighter(career,{"id":athlete_id})
	check(chosen != null and chosen.nickname == "Teste independente" and chosen.display_name() == "Alan Peres","Outra semente recebe a edição fictícia depois do espelhamento")
	for path in [Index.OVERLAY,Index.MIRROR_FILE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Editor • falhas ",failures)
	get_tree().quit(int(failures > 0))
