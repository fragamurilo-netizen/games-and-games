extends SceneTree
## O mesmo atleta em vários graus de castigo, sob a luz da luta: corte, filete, sangue seco, roxo, inchaço,
## esfolado e o que desce para o tronco. Uma coluna por grau, uma linha por câmera. O estado é escrito à mão
## nos mesmos campos que a luta preenche; nada aqui passa pelo motor.
## Os graus de `FIGHTS` são golpes de verdade no rosto ponto por ponto (`fight_wounds.gd`): o corte abre onde bateram.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution 480x480 --script res://tools/sangue_sheet.gd -- --out=/tmp/sangue.png [--semente=101] [--qual=0] [--div=M77] [--qualidade=3] [--graus=leve,medio,pesado,lona,seco] [--cams=frente,lado,corpo] [--zoom=1] [--pisca=0] [--abaixo=0.12]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "IRL", "NGA", "JPN", "RUS", "MEX", "SWE", "FRA", "KOR"]
## sites, marcas, filete em pé, filete deitado, vazão, esfregado, inchaço, corpo (pescoço, peito, calção, respingo), suor
const STATES := {
	"limpo": [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, 0.0, Vector2.ZERO, 0.0, Vector4.ZERO, 0.35],
	"vermelho": [Vector4.ZERO, Vector4(.30, .34, .12, .10), Vector4.ZERO, Vector4.ZERO, 0.0, Vector2.ZERO, 0.08, Vector4.ZERO, 0.35],
	"olho": [Vector4.ZERO, Vector4(.95, .60, .20, .30), Vector4.ZERO, Vector4.ZERO, 0.0, Vector2.ZERO, 0.95, Vector4.ZERO, 0.45],
	"leve": [Vector4(.32, 0, 0, 0), Vector4(.34, .22, .10, 0), Vector4(.34, 0, 0, 0), Vector4.ZERO, 0.30, Vector2(.05, 0), 0.15, Vector4(0, 0, 0, .05), 0.35],
	"nariz": [Vector4(0, 0, .55, .30), Vector4(.12, .30, .60, .42), Vector4(0, 0, .72, .45), Vector4.ZERO, 0.50, Vector2(.02, .34), 0.08, Vector4(.42, .06, 0, .16), 0.45],
	"medio": [Vector4(.62, .30, .30, 0), Vector4(.66, .50, .32, .12), Vector4(.72, .36, .48, 0), Vector4.ZERO, 0.62, Vector2(.34, .18), 0.42, Vector4(.70, .30, .10, .28), 0.55],
	"pesado": [Vector4(.95, .62, .70, .50), Vector4(.95, .85, .70, .55), Vector4(.95, .72, .90, .70), Vector4.ZERO, 0.85, Vector2(.66, .60), 0.88, Vector4(1, .74, .5, .62), 0.70],
	"lona": [Vector4(.85, 0, .50, 0), Vector4(.80, .55, .50, .20), Vector4(.40, 0, .45, 0), Vector4(.82, 0, .60, 0), 0.60, Vector2(.42, .30), 0.60, Vector4(.60, .20, 0, .34), 0.60],
	"seco": [Vector4(.62, .30, .30, 0), Vector4(.66, .50, .32, .12), Vector4(.72, .36, .48, 0), Vector4.ZERO, 0.0, Vector2(.34, .18), 0.42, Vector4(.70, .30, .10, .28), 0.10],
}

## golpes [tipo, força, lado do atleta, lugar, profundidade do corte], segundos em pé, segundos deitado, e o minuto no banco
const FIGHTS := {
	"cotovelada": [[["cotovelada", .9, Vector2(.36, .35), .58]], 40., 0., false],
	"fresco": [[["cotovelada", .9, Vector2(-.30, .38), .40]], 5., 0., false],
	"testa": [[["cotovelada_descendente", .9, Vector2(.16, .68), .62], ["cruzado", .9, Vector2(-.52, -.18), 0.]], 90., 0., false],
	"quebrado": [[["direto", 1.5, Vector2(.01, .05), -1.], ["direto", .9, Vector2(.02, -.62), 0.]], 75., 0., false],
	"fechado": [[["gancho", 1.1, Vector2(-.36, -.08), 0.], ["gancho", 1.2, Vector2(-.40, -.10), 0.], ["cruzado", 1.1, Vector2(-.50, -.18), 0.], ["gancho", 1.1, Vector2(-.36, .30), 0.],
		["gancho", 1., Vector2(-.38, -.08), 0.], ["gancho", 1., Vector2(-.36, .2), 0.], ["jab", .8, Vector2(.36, -.1), 0.], ["jab", .8, Vector2(.5, -.19), 0.]], 260., 0., false],
	"guerra": [[["cotovelada", 1., Vector2(.38, .34), .70], ["gancho", 1., Vector2(-.50, -.17), .42], ["cotovelada_descendente", .9, Vector2(-.12, .70), .46], ["direto", 1.5, Vector2(-.01, .05), -1.],
		["gancho", 1.1, Vector2(-.36, -.08), 0.], ["cruzado", 1.1, Vector2(-.60, -.6), 0.], ["direto", 1., Vector2(.05, -.62), 0.], ["gancho", 1.1, Vector2(-.36, -.08), 0.]], 150., 0., false],
	"canto": [[["cotovelada", 1., Vector2(.38, .34), .70], ["gancho", 1., Vector2(-.50, -.17), .42], ["direto", 1.5, Vector2(-.01, .05), -1.], ["gancho", 1.1, Vector2(-.36, -.08), 0.]], 120., 0., true],
	"costas": [[["cotovelada", .9, Vector2(.36, .35), .62], ["martelo", 1.3, Vector2(.0, .05), -1.]], 4., 60., false],
}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _fought(rig: Rig2D, kind: String) -> void:
	var w := Rig2D.Wounds.new("mma", 7)
	rig.harm = w
	var on := 0.0
	for hit: Array in FIGHTS[kind][0]:
		var at: Vector2 = hit[2]
		var deep := float(hit[3])
		w.strike(hit[0], float(hit[1]), 1.0, -signf(at.x), false, 0.0, maxf(0.0, deep), -1, at)
		if deep < 0.0 and w.nose.y <= 0.0:
			w._break_nose(float(hit[1]), signf(at.x))
		if at.y == -.62:
			w.mouth = Vector2(.7, .8)
		for k in 2:
			w.step(1.0, .7)
	while on < float(FIGHTS[kind][1]):
		w.step(1.0, .7)
		on += 1.0
	on = 0.0
	while on < float(FIGHTS[kind][2]):
		w.step(1.0, .7, true)
		on += 1.0
	if FIGHTS[kind][3]:
		w.rest(50.0)
		w.treat(.8)
	var st := {"sites": [0., 0., 0., 0.], "flows": [0., 0., 0., 0.], "marks": [0., 0., 0., 0.], "peak": 0., "swell": 0., "edema": 0.}
	w.fill(st)
	rig.sites = st.sites
	rig.flows = st.flows
	rig.cut = st.cut
	rig.bleed = st.bleed
	rig.wound = FightDamage.SITES[int(st.get("source", 0))]
	rig.face_marks = Vector4(st.marks[0], st.marks[1], st.marks[2], st.marks[3])
	rig.bruise = rig.face_marks.x
	rig.swelling = st.swell
	rig.sheen = .55
	rig.wear.sides = w.old_sides()
	var lay := float(FIGHTS[kind][2]) > 0.0
	for i in 4:
		var run := 1.0 - exp(-4.0 * float(st.flows[i])) if float(st.sites[i]) > 0.0 else 0.0
		if lay:
			rig.wear.film_back[i] = run
		else:
			rig.wear.film_up[i] = run
	rig.wear.mature = rig.face_marks * .4
	rig.wear.blood = Vector4(.5, .2, 0., .2) * float(st.bleed)


func _hurt(rig: Rig2D, kind: String) -> void:
	if FIGHTS.has(kind):
		_fought(rig, kind)
		return
	var s: Array = STATES[kind]
	var sites: Vector4 = s[0]
	var up: Vector4 = s[2]
	var flow := float(s[4])
	rig.sites = [sites.x, sites.y, sites.z, sites.w]
	rig.flows = [flow * float(sites.x > 0), flow * .6 * float(sites.y > 0), flow * .7 * float(sites.z > 0), flow * .4 * float(sites.w > 0)]
	rig.cut = maxf(maxf(sites.x, sites.y), maxf(sites.z, sites.w))
	rig.bleed = flow
	rig.wound = FightDamage.SITES[0]
	rig.face_marks = s[1]
	rig.bruise = (s[1] as Vector4).x
	rig.swelling = float(s[6])
	rig.sheen = float(s[8])
	for i in 4:
		rig.tracks[i] = Vector2(0, -up[i] * 1.16)
		rig.traces[i] = rig.tracks[i]
		rig.wear.film_up[i] = up[i]
		rig.wear.film_back[i] = (s[3] as Vector4)[i]
		rig.wear.film_age[i] = 200.0 if flow <= 0.0 else 0.0
		rig.wear.sides[i] = 1.0
	rig.wear.rubbed = s[5]
	rig.wear.blood = s[7]
	rig.wear.mature = (s[1] as Vector4) * (.95 if kind in ["pesado", "seco"] else .55)
	var hits: float = {"limpo": 0., "vermelho": .3, "leve": .3, "nariz": .4, "medio": .6, "lona": .7}.get(kind, .9)
	for j in 5:
		if hits > 0.:
			rig.wear.mark([0, 0, 1, 0, 2][j], [1.05, 1.62, 1.3, .9, 2.5][j], [.30, .02, .3, .55, .3][j], hits * [1., .7, .9, .6, .7][j])
	for j in rig.wear.ages.size():
		rig.wear.ages[j] = 20.0 if hits < .5 else 90.0


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	var size := DisplayServer.window_get_size()
	var cams := _arg("cams", "frente,lado,corpo").split(",")
	var kinds := _arg("graus", "leve,medio,pesado,lona,seco").split(",")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "101"))
	var people: Array[Fighter] = []
	for i in 6:
		people.append(FighterGenerator.make(w, _arg("div", "M77"), 78.0, 0, false, LANDS[i % LANDS.size()]))
	var f := people[int(_arg("qual", "0"))]
	HumanPortrait.ensure(f, w)
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - since < 30000 and HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty():
		await process_frame
	var st := FightStage2D.new()
	st.setup(w, f, people[(int(_arg("qual", "0")) + 1) % 6])
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st._process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	view._hud.visible = false
	for g: Dictionary in view._figs + [view._ref_fig]:
		if g.has("root"):
			g.root.visible = false
	var sheet := Image.create(size.x * kinds.size(), size.y * cams.size(), false, Image.FORMAT_RGB8)
	for i in kinds.size():
		RenderingServer.render_loop_enabled = false
		var rig := Studio._studio_rig(w, f, 0)
		_hurt(rig, kinds[i])
		var holder := Node3D.new()
		view._vp.add_child(holder)
		var body := Human3D.make(rig, holder)
		Studio._stand(body, rig, HumanLocks.make(rig, holder))
		body.damage([], 0)
		var head_at := body.skel.get_bone_global_pose(Human3D.B_HEAD).basis.orthonormalized()
		body.hair_move(head_at.x, head_at.y, rig)
		body.mood(float(_arg("pisca", "0")), 0.06, 0.0, 0.15, 0.10, 0.0)
		holder.rotation.y = -PI * 0.5 + 0.35
		await process_frame
		var pose := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD)
		var b := pose.basis.orthonormalized()
		var eyes := pose.origin + b.y * 0.36
		RenderingServer.render_loop_enabled = true
		for row in cams.size():
			var ang: float = {"frente": 0.0, "lado": 0.95, "outro": -0.95, "corpo": 0.35, "longe": 0.5}[cams[row]]
			var way := b.x * cos(ang) + b.z * sin(ang)
			var cam := view._cam
			cam.fov = {"corpo": 21.0, "longe": 44.0}.get(cams[row], 9.0) / float(_arg("zoom", "1"))
			var drop: float = {"corpo": 1.05, "longe": 2.6}.get(cams[row], float(_arg("abaixo", "0.12")))
			cam.look_at_from_position(eyes + way * 9.6 - Vector3.UP * drop * .5, eyes - Vector3.UP * drop, Vector3.UP)
			if view._lens != null:
				view._lens.set_shader_parameter(&"focus_point", eyes)
			for k in 3:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, size.y * row))
		holder.queue_free()
	sheet.save_png(_arg("out", "/tmp/sangue.png"))
	print("ok")
	quit()
