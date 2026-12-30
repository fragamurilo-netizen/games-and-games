extends SceneTree
## godot --headless --script res://tools/platform_quality_test.gd
## Tempos sintéticos. Este ensaio testa o controle de resolução, sem medir FPS.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Profile := AppSettings.GraphicsProfile
var failed := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("Falha · ", label)
		failed += 1


func _preferences() -> void:
	var path := "user://teste_graficos_%d.cfg" % OS.get_process_id()
	var old := ConfigFile.new()
	old.set_value("jogo", "qualidade_lutas", Quality.HIGH)
	old.set_value("jogo", "last_slot", 3)
	check(old.save(path) == OK, "configuração anterior")
	AppSettings._read(path)
	check(AppSettings.mobile_profile == Profile.AUTO and AppSettings.pc_profile == Profile.AUTO, "migração")
	check(Quality.current() == Quality.HIGH, "escolha manual anterior")
	AppSettings.pc_profile = Profile.SPEED
	AppSettings.mobile_profile = Profile.DETAIL
	AppSettings.save_settings(path)
	AppSettings.pc_profile = Profile.AUTO
	AppSettings.mobile_profile = Profile.AUTO
	AppSettings.fight_quality = Quality.AUTO
	AppSettings._read(path)
	check(AppSettings.frame_limit(true) == 30 and AppSettings.frame_limit(false) == 120, "preferências independentes")
	check(AppSettings.fight_quality == Quality.HIGH and AppSettings.last_slot == 3, "demais preferências")
	var pc: Node = load("res://scripts/ui/pc_controls.gd").new()
	pc.frame_index = 3
	pc.apply_frame_limit()
	check(Engine.max_fps == 120, "perfil sobre limite Livre")
	pc._focused = false
	pc.apply_frame_limit()
	check(Engine.max_fps == 20, "segundo plano")
	pc._focused = true
	pc.apply_frame_limit()
	check(Engine.max_fps == 120, "retomar")
	AppSettings.pc_profile = Profile.AUTO
	pc.apply_frame_limit()
	check(Engine.max_fps == 0 and pc.frame_index == 3, "restaurar Livre")
	check(AppSettings.frame_limit(true) == 30, "alterar o PC preserva o celular")
	for handheld: bool in [true,false]:
		AppSettings.pc_profile = Profile.MAXIMUM
		AppSettings.mobile_profile = Profile.MAXIMUM
		AppSettings.save_settings(path)
		AppSettings.pc_profile = Profile.AUTO
		AppSettings.mobile_profile = Profile.AUTO
		AppSettings._read(path)
		var profile := AppSettings.graphics_profile(handheld)
		check(profile == Profile.MAXIMUM and AppSettings.frame_limit(handheld) == 60, "perfil máximo persistente")
		var q := Quality.new(Quality.AUTO,handheld,profile)
		check(q.maximum and q.level == Quality.ULTRA and not q.adaptive,"Ultra sem queda automática de qualidade")
		for tick in 180:
			q.sample(.12)
		check(q.resolution(Vector2(1920,1080),Vector2.ONE) == Vector2i(3840,2160),"Full HD com duas amostras por eixo")
		var native := q.resolution(Vector2(3840,2160),Vector2.ONE)
		print("Máximo · celular=",handheld," · tela 3840 × 2160 · palco ",native)
		check(native == (Vector2i(3840,2160) if handheld else Vector2i(5120,2880)), "teto de área em tela 16:9")
		check(q.resolution(Vector2(1080,1920),Vector2.ONE) == Vector2i(2160,3840),"retrato")
		check(q.resolution(Vector2(2560,1080),Vector2.ONE).x <= (4096 if handheld else 6144),"tela ultralarga")
	pc.free()
	old.set_value("jogo", "perfil_celular", 9)
	old.set_value("jogo", "perfil_pc", "inválido")
	old.save(path)
	AppSettings._read(path)
	check(AppSettings.frame_limit(true) == 60 and AppSettings.frame_limit(false, 30) == 30, "perfil inválido")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _profiles() -> void:
	check(Quality.sample_target(120, 144.0) == 120, "PC de alta frequência")
	check(Quality.sample_target(120, 60.0) == 60, "monitor de 60 Hz")
	check(Quality.sample_target(120, -1.0) == 120, "monitor desconhecido")
	check(Quality.sample_target(0, 144.0) == 144, "Livre")
	for handheld: bool in [true, false]:
		for profile: int in [Profile.DETAIL, Profile.SPEED]:
			AppSettings.pc_profile = profile as AppSettings.GraphicsProfile
			AppSettings.mobile_profile = profile as AppSettings.GraphicsProfile
			var detail := profile == Profile.DETAIL
			var q := Quality.new(Quality.HIGH, handheld, profile)
			var expected := (Quality.BALANCED if detail else Quality.PERFORMANCE) if handheld else (Quality.ULTRA if detail else Quality.HIGH)
			var target := AppSettings.frame_limit(handheld)
			check(target == ((30 if detail else 60) if handheld else (60 if detail else 120)), "meta")
			check(q.adaptive and q.level == expected, "perfil adaptativo")
			if handheld == OS.has_feature("mobile"):
				check(Quality.current() == expected, "detalhes 2D e 3D em acordo")
			var screen := Vector2(3840, 2160)
			var initial := q.resolution(screen, Vector2.ONE)
			q.sample(4.0, target)
			q.sample(0.12, target)
			check(q.factor == 1.0, "pausa e quadro isolado")
			for i in target * 2:
				q.sample(2.0 / target, target)
			check(q.resolution(screen, Vector2.ONE).x < initial.x, "reduzir sob carga")
			var low := q.factor
			for i in target * 4:
				q.sample(1.0 / target, target)
			check(q.factor == low, "evitar oscilação")
			for i in target * 10:
				q.sample(1.0 / target, target)
			check(q.resolution(screen, Vector2.ONE) == initial, "recuperar a resolução")


func _run() -> void:
	_preferences()
	_profiles()
	print("Perfis de plataforma · %d verificações · %d falhas" % [checks, failed])
	quit(int(failed > 0))
