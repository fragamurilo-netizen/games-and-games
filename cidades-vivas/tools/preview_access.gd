extends Node
## Quadros de cada jeito de entrar, roubar e sair, numa folha só por cena, para conferir a animação.
## xvfb-run godot --path . --rendering-driver vulkan --resolution 480x360 -- --tool=preview_access
##   --out=/tmp/acesso --cenas=normal,vidro,gazua,puxar,render,sair,moto,moto_gazua,moto_puxar,moto_sair

const FRAMES := 12
const COLS := 4

## O bastante da tripulação para a cena: quem foi posto para fora fica no chão ou de pé.
class Crew:
	extends Node
	var crew: Node
	var world: Node3D
	var driver: NpcBody

	func throw_out(_v: Vehicle, _from: Vector3, forced: bool) -> void:
		driver.set_meta("solto", true)
		driver.anim.set_pose("caido" if forced else "correr", 0.35)


var _out := "/tmp/acesso"
var _scenes := PackedStringArray(["normal", "vidro", "gazua", "puxar", "render", "sair", "moto", "moto_gazua", "moto_puxar", "moto_sair"])
var _car := "sedan"
var _moto := "moto"
var _back := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		if a.begins_with("--cenas="):
			_scenes = a.substr(8).split(",")
		if a.begins_with("--carro="):
			_car = a.substr(8)
		if a.begins_with("--moto="):
			_moto = a.substr(7)
		if a == "--frente":
			_back = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 9.0
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = Mats.surface("asfalto")
	world.add_child(ground)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	cam.fov = 34
	for s in _scenes:
		await _scene(world, cam, s)
	OS.kill(OS.get_process_id())   # sair pelo motor trava no vulkan por software


func _scene(world: Node3D, cam: Camera3D, cena: String) -> void:
	var on_moto := cena.begins_with("moto")
	var what := cena.trim_prefix("moto_") if on_moto and cena != "moto" else ("normal" if on_moto else cena)
	var id := _moto if on_moto else ("compacto_antigo" if what == "gazua" and _car == "sedan" else _car)
	var v := Vehicle.new()
	v.setup(DB.vehicles[id], Color("#2f5f86"), {})
	world.add_child(v)
	v.set_physics_process(false)
	v.locked = what in ["vidro", "gazua"]
	var stub := Crew.new()
	stub.crew = stub
	stub.world = world
	world.add_child(stub)
	var pl := Player.new()
	pl.setup(stub, {"idade": 31, "sexo": "m", "altura": 1.78, "cabelo": "curto", "blusa": "camisa", "cor_blusa": "#8b3a32", "calca": "calca_jeans"})
	world.add_child(pl)
	pl.set_physics_process(false)
	pl.set_process(false)
	var npc: NpcBody
	if what in ["puxar", "render"]:
		v.set_mode(Vehicle.AI)
		var sim := SimWorld.new()
		sim.nav = Nav.new()
		var p := Person.new()
		p.looks = {"sexo": "f", "idade": 38, "altura": 1.68, "cabelo": "longo", "blusa": "camiseta", "cor_blusa": "#d8c9a0", "calca": "calca_jeans"}
		p.state = Person.RIDE
		p.ride = {"v": v, "seat": 0}
		npc = NpcBody.new()
		world.add_child(npc)
		npc.setup(p, sim)
		npc.set_process(false)
		stub.driver = npc
	if what == "render":
		pl.give_weapon("pistola", false)
		pl._set_weapon("pst_tapajos_t9")
	var from := v.exit_point() + Vector3(0.5, 0, -0.9)
	if what == "sair":
		from = v.exit_point()
	from.y = 0.0
	pl.rotation.y = 0.4
	var armed := what == "render"
	var seq: CarAccess = MotoAccess.new(v, from, 0.4, what != "sair", armed) if on_moto else CarAccess.new(v, from, 0.4, what != "sair", false, 0, armed)
	pl.anim._blend = 1.0
	var total := seq._approach + seq._shut + seq._start_len if seq.entering else (1.2 if on_moto else 1.72)
	var sheet := Image.create(480 * COLS, 360 * int(ceil(float(FRAMES) / COLS)), false, Image.FORMAT_RGB8)
	var front := 1.0 if _back or what == "normal" else -1.0
	cam.position = Vector3(3.9, 2.0, 2.4 * front) if not on_moto else Vector3(2.9, 1.6, 2.3 * front)
	cam.look_at(Vector3(0.35, 0.85, 0.1) if not on_moto else Vector3(0.0, 0.85, 0.0))
	var t := 0.0
	var shot := 0
	while shot < FRAMES:
		seq.step(pl, 1.0 / 60.0)
		pl.anim.update(1.0 / 60.0)
		if npc:
			if npc.has_meta("solto"):
				npc.anim.update(1.0 / 60.0)
			else:
				npc._ride_tick(1.0 / 60.0)
		t += 1.0 / 60.0
		if t >= total * (shot + 0.5) / FRAMES:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(480, 360)
			sheet.blit_rect(img, Rect2i(0, 0, 480, 360), Vector2i((shot % COLS) * 480, (shot / COLS) * 360))
			shot += 1
	sheet.save_jpg("%s/%s.jpg" % [_out, cena], 0.9)
	print("cena ", cena)
	for n: Node in [v, pl, stub, npc]:
		if n:
			n.queue_free()
	await get_tree().process_frame
