extends Node
## Exercita os sistemas em uma partida única. O salvamento fica em memória.

var failures := 0
var checks := 0
var g


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.set_meta("opcoes_inicio", {"vida_livre": true, "perfil": {"nome": "Rita"}})
	add_child(g)
	if not g.built:
		await g.ready_to_play
	var phone: Phone = g.phone
	var player: Player = g.player
	var camera: CameraRig = g.camera
	var previous := player.body.get_instance_id()
	var identity := player.looks.duplicate(true)
	var zoom := camera.zoom
	phone.show_phone()
	phone._open("saude")
	_check(phone._choices.get_child_count() >= 2, "Atalhos da tela de saúde")
	phone._choices.get_child(0).pressed.emit()
	_check(phone.open_app == "academia" and phone._action.visible, "Localizar academia")
	phone._action.pressed.emit()
	_check(g.hud.waypoint.is_finite(), "Academia no GPS")
	phone._back()
	_check(phone.open_app == "saude", "Voltar para a saúde")
	phone._choices.get_child(1).pressed.emit()
	_check(not phone.visible and g.closet.visible and get_tree().paused, "Pausa no provador")
	if not g.closet.visible:
		get_tree().quit(1)
		return
	g.closet._switch("pijama")
	g.closet._wear()
	_check(not get_tree().paused and player.body.get_instance_id() != previous, "Aplicar conjunto na partida")
	_check(g.profile.aparencia == player.looks and g.profile.armario.atual == "pijama", "Atualizar ficha")
	_check(player.looks.get("rosto") == identity.get("rosto"), "Conservar rosto")
	camera.set_silhouette(true)
	var mesh: MeshInstance3D = player.body.get_node("esqueleto/malha")
	_check(camera.zoom == zoom and mesh.material_overlay != null, "Zoom e contorno depois da troca")
	var stats: Dictionary = g.daily.metabolism.body
	var strength := float(stats.forca)
	stats.forca = 0.2
	var old_capacity := player.carry_limit()
	stats.forca = 0.8
	_check(player.carry_limit() > old_capacity, "Força e carga")
	stats.forca = strength
	player.fighter.next_style()
	g.hud._process(0.01)
	_check(g.hud.lbl_weapon.text.contains(player.fighter.style_name().to_upper()), "Estilo de luta no HUD")
	var style: String = player.fighter.style
	g.crime._set_wanted(2)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	_check(saved.has("consequencias") and saved.has("cotidiano") and saved.has("patrimonio"), "Sistemas persistentes")
	_check(saved.has("role") and saved.has("emergencias") and saved.has("clima"), "Convites, ocorrências e clima")
	_check(saved.has("carreira") and saved.has("faculdade") and saved.has("familia") and saved.has("cuidados"), "Carreira, estudos, família e hábitos")
	g.open_closet()
	g.closet._switch("banho")
	g.closet._wear()
	player.fighter.next_style()
	g.crime._set_wanted(0)
	SaveGame.apply(g, saved)
	await get_tree().process_frame
	_check(player.fighter.style == style, "Recuperar estilo de luta")
	_check(Game.wanted == 2 and g.crime.wanted == 2, "Sincronizar procura e HUD")
	_check(g.profile.armario.atual == "pijama" and player.looks.blusa == saved.perfil.aparencia.blusa, "Recuperar roupa")
	phone.show_phone()
	for app in ["match", "role", "familia", "faculdade", "carreira", "cuidados", "telefone", "noticias"]:
		phone._open(app)
		await get_tree().process_frame
		_check(not phone._body.text.is_empty(), "Dados do celular em " + app)
		if app == "noticias":
			_check("°C" in phone._body.text, "Previsão regional")
		if app == "telefone":
			_check(phone._choices.get_child_count() == 3, "Serviços de emergência")
			phone._choices.get_child(1).pressed.emit()
			_check("192" in g.crime.phone_status(), "Ligação para o SAMU")
			var record: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
			SaveGame.apply(g, record)
			_check("192" in g.crime.phone_status(), "Protocolo guardado")
		_check(get_viewport().get_visible_rect().encloses(phone.get_node("Aurora").get_global_rect()), "Painel cortado em " + app)
		phone._back()
	phone.hide_phone()
	_check(not get_tree().paused, "Retomar a partida")
	print("Integração · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
