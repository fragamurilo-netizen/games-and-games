extends SceneTree
## Prancha do impacto: cada linha é um golpe, da carga à volta, com quem bate e quem apanha de corpo inteiro.
## Imprime também o giro da bacia e do peito de quem bate e quanto cabeça, peito e bacia de quem apanha andam.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 420x380 --script res://tools/impacto_sheet.gd -- --out=/tmp/impacto.png [--golpes=jab:head,direto:head] [--semente=5] [--forca=0.8] [--giro=20]
## Com `--filme=/tmp/pasta` grava cada golpe quadro a quadro (30 por segundo), para montar o antes e depois.
## Uma terceira parte no golpe é a defesa: `chute_baixo:leg:check`, `jab:head:parry`.
## Sem tela (`--headless`) só mede.

const DT := 1.0 / 60.0
const PHASES_TD := [-0.30, -0.12, 0.0, 0.15, 0.35, 0.60, 1.0]
const PHASES := [-0.20, -0.08, 0.0, 0.06, 0.13, 0.25, 0.50]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _yaw(b: Basis, dir: float) -> float:
	return rad_to_deg(atan2(-b.x.z, b.x.x * dir))


func _read(view: FightView3D, i: int) -> Array:
	var s: Skeleton3D = view._figs[i].body.skel
	return [s.get_bone_pose_position(Body3D.B_HEAD), s.get_bone_pose_position(Body3D.B_CHEST), s.get_bone_pose_position(Body3D.B_PELVIS),
		s.get_bone_pose(Body3D.B_CHEST).basis.orthonormalized(), s.get_bone_pose(Body3D.B_PELVIS).basis.orthonormalized(), s.get_bone_pose(Body3D.B_HEAD).basis.orthonormalized()]


## Enquadra os dois de corpo inteiro e desenha o quadro.
func _aim(view: FightView3D, turn: float) -> void:
	var mid: Vector3 = (_read(view, 0)[2] + _read(view, 1)[2]) * 0.5
	view._cam.fov = 27.0
	view._cam.look_at_from_position(mid + Vector3(sin(turn) * 17.0, 0.6, cos(turn) * 17.0), mid + Vector3(0, -0.15, 0))
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	var out := _arg("out", "")
	var draw := out != "" and DisplayServer.get_name() != "headless"
	var reel := _arg("filme", "")
	if reel != "":
		DirAccess.make_dir_recursive_absolute(reel)
		draw = false
	var shot := 0
	var size := DisplayServer.window_get_size() if draw or reel != "" else Vector2i(420, 380)
	var list := _arg("golpes", "jab:head,direto:head,gancho:head,uppercut:head,gancho:body,chute_corpo:body,chute_alto:head,chute_baixo:leg").split(",")
	var force := float(_arg("forca", "0.8"))
	var turn := deg_to_rad(float(_arg("giro", "18")))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "5"))
	var a := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	view._hud.visible = false
	var grid := Image.create(size.x * PHASES.size(), size.y * list.size(), false, Image.FORMAT_RGB8) if draw else null
	RenderingServer.render_loop_enabled = false
	for n in 90:
		st._process(DT)
		view._process(DT)
	for row in list.size():
		var key := list[row].get_slice(":", 0)
		var zone := list[row].get_slice(":", 1)
		var guard := list[row].get_slice(":", 2) if list[row].count(":") > 1 else ""
		var entry := key == "queda"
		if entry:
			st.add_beat({"r": 1, "t": 10.0 + row * 3, "type": "queda", "side": 0, "td": zone, "ok": guard == "", "how": guard, "pos": "solto" if guard != "" else "chao", "dist": 1, "cage": guard == "grade", "g": "" if guard != "" else "guarda", "top": -1 if guard != "" else 0})
		else:
			st.add_beat({"r": 1, "t": 10.0 + row * 3, "type": "golpe", "side": 0, "k": key, "pos": "solto", "dist": 1, "cage": false, "g": "", "top": -1,
			"z": zone, "hit": guard == "", "def": guard, "quality": 0.85, "dmg": 0.5 * force, "impulse": force, "cadence": 100})
		var calm := _read(view, 1)
		var since := -INF
		var col := 0
		var pelvis := Vector2(INF, -INF)
		var chest := Vector2(INF, -INF)
		var split := 0.0
		var peak := Vector3.ZERO
		var nod := 0.0
		var dir := float((st.rigs[0] as Rig2D).dir)
		var u := float(view._figs[0].get("unit", 1.0))
		for tick in 150:
			st._process(DT)
			view._process(DT)
			var cue := st.motion_cue()
			if entry:
				if String(st._act.get("type", "")) == "queda":
					since = (float(st._act.p) - 0.30) * float(st._act.dur) / st.time_scale
			elif cue.get("type", "") == "golpe" and String(cue.k) == key and float(cue.p) < float(cue.at):
				since = (float(cue.p) - float(cue.at)) * float(cue.get("seconds", 0.42)) / st.time_scale
			elif since > -INF:
				since = maxf(0.0, since + DT) if since >= 0.0 else 0.0
			if reel != "" and tick % 2 == 0:
				await _aim(view, turn)
				root.get_texture().get_image().save_png("%s/%04d.png" % [reel, shot])
				RenderingServer.render_loop_enabled = false
				shot += 1
				if since > 0.9:
					break
			if since == -INF:
				calm = _read(view, 1)
				continue
			var me := _read(view, 0)
			var foe := _read(view, 1)
			var p := _yaw(me[4], dir)
			var c := _yaw(me[3], dir)
			pelvis = Vector2(minf(pelvis.x, p), maxf(pelvis.y, p))
			chest = Vector2(minf(chest.x, c), maxf(chest.y, c))
			split = maxf(split, absf(wrapf(c - p, -180, 180)))
			if since >= 0.0 and since < 0.5:
				for part in 3:
					peak[part] = maxf(peak[part], (foe[part] as Vector3).distance_to(calm[part]))
				nod = maxf(nod, rad_to_deg((calm[5] as Basis).get_rotation_quaternion().angle_to((foe[5] as Basis).get_rotation_quaternion())))
			if col < PHASES.size() and since >= (PHASES_TD if entry else PHASES)[col]:
				if draw:
					await _aim(view, turn)
					var img := root.get_texture().get_image()
					img.convert(Image.FORMAT_RGB8)
					grid.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(col * size.x, row * size.y))
					RenderingServer.render_loop_enabled = false
				col += 1
			if col == PHASES.size() and reel == "":
				break
		print("%-14s bacia %4.0f..%4.0f  peito %4.0f..%4.0f  separação %3.0f | apanha: cabeça %.2f (%3.0f°) peito %.2f bacia %.2f" % [
			list[row], pelvis.x, pelvis.y, chest.x, chest.y, split, peak.x / u, nod, peak.y / u, peak.z / u])
		for n in 70:
			st._process(DT)
			view._process(DT)
	if draw:
		grid.save_png(out)
	quit()
