extends Node
## Mede a bacia no mundo e os giros locais a cada passo, inclusive na largada.
## --ev=100m,volei_f --max=12 --sd=1 [--trace] [--full] [--lod] [--strict] [--restarts]
## --restarts mantém a bola ao alto e as reposições completas mesmo com o robô.
## Um pico é uma indicação para revisão. Uma troca de área, por exemplo,
## também entra na contagem e precisa ser confrontada com a câmera.
const BONES := [0, 2, 4, 6, 7, 10, 11, 13, 14, 16, 17]
const DT := 1.0 / 60.0
var trace := false
var strict := false
var failed := false

func _ready() -> void:
	var opt := {}
	for arg in OS.get_cmdline_user_args():
		opt[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1)
	trace = opt.has("trace")
	strict = opt.has("strict")
	Sport.draw_anim = true
	Reposicao.force = opt.has("restarts")
	Cast.stub = not opt.has("full")
	Athlete.lod = opt.has("lod")
	for id in str(opt.get("ev", "100m")).split(",", false):
		await _sample(id, int(opt.get("sd", 1)), float(opt.get("max", 12)))
	get_tree().quit(int(failed))


func _sample(id: String, sd: int, duration: float) -> void:
	seed(sd)
	var ev := Roster.event(id)
	if ev.is_empty() or duration <= DT:
		push_error("Prova ou duração inválida: " + id)
		failed = true
		return
	var hud := Hud.new()
	var sport: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(sport)
	add_child(hud)
	hud.sport = sport
	hud.set_process(false)
	# Preparar a quadra e começar a partida com o mesmo tipo de saída.
	Ctl.clear()
	Ctl.bot_on = true
	sport.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(sport.specs()))
	sport.build()
	var prev := {}
	var stats := {"id":id, "sd":sd, "samples":0, "meters":0.0, "jumps":0, "on_cut":0, "live_peak":0.0, "half":0, "rot":0, "snap":0, "deg":0.0, "opening":0, "bad":0}
	var frames := 0
	var lines := 0
	for frame in roundi(duration * 60.0):
		Ctl.poll()
		sport.step(DT)
		frames += 1
		var s: Sport = sport.cur if sport is Pentathlon else sport
		if s == null:
			continue
		for i in s.ath.size():
			if not is_instance_valid(s.ath[i]) or not s.ath[i].is_visible_in_tree():
				continue
			var a: Athlete = s.ath[i]
			var uid := a.get_instance_id()
			var pelvis := a.bone_xf(0)
			var joints: Array[Quaternion] = []
			var valid := pelvis.is_finite()
			for b in BONES:
				var q := a.sk.get_bone_pose_rotation(b)
				valid = valid and q.is_finite()
				joints.append(q)
			if not valid:
				stats.bad += 1
				prev.erase(uid)
				continue
			var old: Array = prev.get(uid, [])
			var state := str(s.get("st")) if "st" in s else str(s.get("mode")) if "mode" in s else s.phase
			prev[uid] = [frame, pelvis, joints, a.global_position, state, s.phase, s.cam.cuts]
			if old.is_empty() or old[0] != frame - 1:
				continue
			stats.samples += 1
			var distance := pelvis.origin.distance_to((old[1] as Transform3D).origin)
			var turn := rad_to_deg(pelvis.basis.get_rotation_quaternion().angle_to((old[1] as Transform3D).basis.get_rotation_quaternion()))
			var angle := 0.0
			var bone := 0
			for k in joints.size():
				var diff := rad_to_deg(joints[k].angle_to(old[2][k]))
				if diff > angle:
					angle = diff
					bone = BONES[k]
			stats.meters = maxf(distance, stats.meters)
			stats.deg = maxf(angle, stats.deg)
			stats.jumps += int(distance > 1.0)
			var cut := s.cam.cuts != int(old[6])
			stats.on_cut += int(cut and distance > 1.0)
			if not cut:
				stats.live_peak = maxf(distance, stats.live_peak)
			stats.half += int(distance > 0.5)
			stats.rot += int(turn > 60.0)
			stats.snap += int(angle > 60.0)
			if distance > 0.5 or turn > 60.0 or angle > 60.0:
				stats.opening += int(old[5] == "intro")
				if trace and lines < 50:
					lines += 1
					print("PICO %s t=%.3f i=%d %s>%s %s/%d base=%.3f bacia=%.3f giro=%.1f %s=%.1f corte=%d" % [id, s.t, i, old[4], state, a.clip, a.mode, a.global_position.distance_to(old[3]), distance, turn, Athlete.Bn.NAMES[bone], angle, int(cut)])
		if sport._done_sent:
			break
	stats.frames = frames
	if stats.bad > 0 or stats.samples == 0 or (strict and stats.jumps > stats.on_cut):
		failed = true
	print("MOV ", JSON.stringify(stats))
	sport.queue_free()
	hud.queue_free()
	await get_tree().process_frame
