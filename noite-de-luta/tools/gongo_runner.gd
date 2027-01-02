extends "res://tools/luta_rapida_runner.gd"
## Do menu ao sino e da Revanche ao sino: toques e espera, com a luta em 3D.
## bash tools/ci_run.sh gongo res://tools/design_shots.gd -- --runner=gongo_runner
## Os tempos dependem da máquina; o que reprova é o número de toques e a revanche que não cai no sino.


func _run() -> void:
	AppSettings.world_real = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Screen.PREFS))
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(4)
	var t := Time.get_ticks_msec()
	UIManager.push("quick_fight")
	var s := UIManager.current() as Screen
	await _wait_ready(s)
	print("[gongo] menu até a seleção: %d ms" % (Time.get_ticks_msec() - t))
	s._view = "octagon3d"
	s._control = "-1"
	s._portal = 0
	s._confirm(0)
	s._confirm(1)
	t = Time.get_ticks_msec()
	s._start()
	var fight := UIManager.current() as FightScreen
	print("[gongo] montar a luta: %d ms" % (Time.get_ticks_msec() - t))
	await _bell(fight, t, "LUTAR até o sino")
	for i in 2:
		await _finish(fight)
		t = Time.get_ticks_msec()
		await _tap("Revanche")
		var next := UIManager.current() as FightScreen
		_check(next != fight and next != null, "A revanche abre outra luta")
		if next == fight or next == null:
			break
		_check(not next._stage.intro and not next._stage.walkout, "A revanche começa no sino")
		await _bell(next, t, "Revanche até o sino")
		fight = next
		if fight.params.series.x + fight.params.series.y >= 1:
			break
	print("Do menu ao gongo · %d falhas" % fails)
	get_tree().quit(int(fails > 0))


func _bell(fight: FightScreen, since: int, what: String) -> void:
	var longest := 0
	var last := Time.get_ticks_msec()
	while fight._clock <= 0.0 and Time.get_ticks_msec() - since < 60000:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		longest = maxi(longest, now - last)
		last = now
	_check(fight._clock > 0.0, what)
	print("[gongo] %s: %d ms · maior quadro %d ms" % [what, last - since, longest])
