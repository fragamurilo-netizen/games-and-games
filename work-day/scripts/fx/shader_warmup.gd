class_name ShaderWarmup
extends RefCounted
## Compila os shaders próprios do jogo antes de montar a primeira cena 3D.
##
## Por que existe: no Godot 4.7 a linha principal espera a compilação de um shader segurando uma
## trava que as tarefas de pipeline também pedem. Quando o computador já tem o cache de uma versão
## anterior e aparece um shader novo no meio da cena, todas as linhas de trabalho ficam presas nessas
## tarefas e o jogo congela. O gatilho é a pele: a primeira pessoa com luz atravessando a pele liga o
## segundo grupo de variantes do motor, e tudo recompila de uma vez. Aqui esse grupo é ligado já na
## abertura, numa janelinha de 8 pixels, e cada shader compila sozinho, sem malha na fila. De quebra,
## some a engasgada da primeira vez que cada material aparece na tela.

const DIR := "res://assets/shaders"
const STAMP := "user://shaders.versao"
const CACHE := "user://shader_cache"

static var done := false
static var _keep: Array[Material] = []


## Deve rodar antes de qualquer malha 3D entrar na árvore. Pode ser chamado de novo sem custo.
static func prepare(host: Node) -> void:
	if done:
		return
	done = true
	if DisplayServer.get_name() == "headless":
		return
	var shaders: Array[Shader] = []
	var sum := str(Engine.get_version_info().get("string", ""))
	for file: String in ResourceLoader.list_directory(DIR):
		if not file.ends_with(".gdshader"):
			continue
		var s := load(DIR.path_join(file)) as Shader
		if s != null and s.get_mode() == Shader.MODE_SPATIAL:
			shaders.append(s)
			sum += s.code.sha256_text()
	_refresh_cache(sum.sha256_text())
	var window := _skin_window()
	host.add_child(window)
	for i in 3:
		await host.get_tree().process_frame
	window.queue_free()
	for s in shaders:
		var m := ShaderMaterial.new()
		m.shader = s
		_keep.append(m)
		# O material é validado no quadro seguinte, ainda sem nenhuma malha usando ele.
		await host.get_tree().process_frame


static func _skin_window() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(8, 8)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var skin := StandardMaterial3D.new()
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = 0.3
	var quad := QuadMesh.new()
	quad.material = skin
	var body := MeshInstance3D.new()
	body.mesh = quad
	body.position.z = -1.0
	vp.add_child(body)
	var cam := Camera3D.new()
	cam.current = true
	vp.add_child(cam)
	return vp


## Quando os shaders mudam (jogo atualizado), o cache antigo sai para tudo compilar em ordem.
## As pastas ficam: o motor já abriu cada uma e volta a gravar nelas.
static func _refresh_cache(stamp: String) -> void:
	var old := FileAccess.get_file_as_string(STAMP) if FileAccess.file_exists(STAMP) else ""
	if old == stamp:
		return
	_clear(CACHE)
	var f := FileAccess.open(STAMP, FileAccess.WRITE)
	if f != null:
		f.store_string(stamp)


static func _clear(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.ends_with(".cache"):
			dir.remove(file)
	for sub: String in dir.get_directories():
		_clear(path.path_join(sub))
