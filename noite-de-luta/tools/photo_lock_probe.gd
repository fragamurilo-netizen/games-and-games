extends SceneTree
## 3.45: três threads pedem fotos a RealPhotos.image_at ao mesmo tempo (como as threads do
## Portraits) enquanto a principal limpa os caches (foto nova chegando). Sem a trava isso corrompia
## os Dictionary/Array estáticos. Passa se terminar sem erro e cada foto vier no tamanho certo.
## godot --headless --path . --script res://tools/photo_lock_probe.gd

var _paths: Array[String] = []
var _bad := 0
var _done := 0
var _mx := Mutex.new()


func _initialize() -> void:
	var dir := "user://photo_lock_probe"
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 10:
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		img.fill(Color(randf(), randf(), randf(), 1.0))
		var p := ProjectSettings.globalize_path("%s/f%d.png" % [dir, i])
		img.save_png(p)
		# Recorte manual: a foto não passa pelo detector (o teste é da trava, não do recorte).
		var f := FileAccess.open(p + ".crop", FileAccess.WRITE)
		f.store_string("{\"manual\":true}")
		f.close()
		_paths.append(p)
	var threads: Array[Thread] = []
	for t in 3:
		var th := Thread.new()
		th.start(_work.bind(t))
		threads.append(th)
	var clears := 0
	while true:
		_mx.lock()
		var d := _done
		_mx.unlock()
		if d >= 3:
			break
		RealPhotos.trim_images()
		clears += 1
		OS.delay_msec(1)
	for th in threads:
		th.wait_to_finish()
	for p in _paths:
		for ext in ["", ".crop"]:
			DirAccess.remove_absolute(p + ext)
	print("photo_lock_probe: %d limpezas, %d fotos erradas" % [clears, _bad])
	print("FALHA" if _bad > 0 else "photo_lock_probe: tudo certo")
	quit(1 if _bad > 0 else 0)


func _work(seed_v: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for i in 400:
		var px: int = [144, 256, 512][r.randi() % 3]
		var img := RealPhotos.image_at(_paths[r.randi() % _paths.size()], px)
		if img == null or img.get_width() != px:
			_mx.lock()
			_bad += 1
			_mx.unlock()
	_mx.lock()
	_done += 1
	_mx.unlock()
