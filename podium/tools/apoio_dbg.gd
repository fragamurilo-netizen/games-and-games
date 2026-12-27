extends Node
## Mede os pés de quem está parado, andando ou correndo: distância entre eles, altura do calcanhar e da ponta, e quanto escorregam.
## bash tools/run.sh apoio_dbg --ev=futsal_m,volei_m --max=30 [--sd=1] [--lista]
const DT := 1.0 / 60.0

func _ready() -> void:
	var opt := {}
	for arg in OS.get_cmdline_user_args():
		opt[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1)
	Sport.draw_anim = true
	Cast.stub = true
	for id in str(opt.get("ev", "volei_m")).split(",", false):
		_mede(id, int(opt.get("sd", 1)), float(opt.get("max", 30)), opt.has("lista"))
	get_tree().quit()


func _mede(id: String, sd: int, dur: float, lista: bool) -> void:
	seed(sd)
	var ev := Roster.event(id)
	var hud := Hud.new()
	var s: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", sd), hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var ant := {}
	var soma := {}
	for f in roundi(dur * 60.0):
		Ctl.poll()
		s.step(DT)
		for i in s.ath.size():
			var a: Athlete = s.ath[i]
			if not is_instance_valid(a) or not a.is_visible_in_tree():
				continue
			var l := a.bone_pos(Athlete.Bn.PE_E)
			var r := a.bone_pos(Athlete.Bn.PE_D)
			var c := a.bone_pos(0)
			var q: Array = ant.get(a, [l, r, c])
			ant[a] = [l, r, c]
			var vel := Vector2(c.x - q[2].x, c.z - q[2].z).length() / DT
			var chao := a.global_position.y
			if c.y - chao < 0.55 or a.global_position.y > 0.05:
				continue
			var ritmo := "parado" if vel < 0.6 else ("anda" if vel < 2.0 else "corre")
			var chave := "%s %s/%s" % [ritmo, a.mode, a.clip if a.mode == 0 else ""]
			if ritmo != "parado" and minf(l.y, r.y) - chao > 0.10:
				continue
			if not soma.has(chave):
				soma[chave] = {"n": 0, "sep": 0.0, "junto": 0, "calc": 0.0, "alto": 0, "desl": 0.0, "xis": 0}
			var g: Dictionary = soma[chave]
			var lado := a.global_basis.x.normalized()
			var sep := (l - r).dot(lado) / a.hip_h
			g.n += 1
			g.sep += sep
			g.junto += int((l - r).length() / a.hip_h < 0.17)
			g.xis += int(sep < 0.04)
			var calc := minf(l.y, r.y) - chao
			g.calc += calc
			g.alto += int(calc > 0.115)
			var apoio := 0 if l.y < r.y else 1
			var d: Vector3 = ([l, r][apoio] as Vector3) - (q[apoio] as Vector3)
			g.desl += Vector2(d.x, d.z).length() / DT
	print("== ", id)
	var ks := soma.keys()
	ks.sort()
	for k: String in ks:
		var g: Dictionary = soma[k]
		var n := float(g.n)
		print("%-26s n%6d  lado %.2f  juntos %4.1f%%  cruzados %4.1f%%  tornozelo %.3f  suspenso %4.1f%%  escorrega %.3f m/s" % [k, g.n, g.sep / n, 100.0 * g.junto / n, 100.0 * g.xis / n, g.calc / n, 100.0 * g.alto / n, g.desl / n])
	s.free()
	hud.free()
