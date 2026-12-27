extends Node
## Retratos de perto de gente de vários países. Salva /tmp/rosto.jpg (ou --out=).
## --lente=graus (menor = mais perto) --suor=0..1 --esforco=0..1 --canais=boca:0.5;bico:1,... (FineHead, um grupo por pessoa)
## --sd=N --ev=100m --paises=BRA,JPN,SWE,FRA,NGR,IND --cabelos=rabo,tranca --barbas=cheia:0.012,bigode:0.007 --giro=graus
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var sd := 1
	var hs := PackedStringArray()
	var bs := PackedStringArray()
	var cs := PackedStringArray(["BRA", "JPN", "SWE", "FRA", "NGR", "IND"])
	var evs := PackedStringArray(["100m", "volei_f"])
	var yaw := 0.0
	var exs := PackedStringArray()
	var chs := PackedStringArray()
	var fov := 0.0
	var suor := 0.0
	var esforco := 0.0
	var out := "/tmp/rosto.jpg"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--sd="):
			sd = int(s.substr(5))
		if s.begins_with("--cabelos="):
			hs = s.substr(10).split(",")
		if s.begins_with("--barbas="):
			bs = s.substr(9).split(",")
		if s.begins_with("--paises="):
			cs = s.substr(9).split(",")
		if s.begins_with("--ev="):
			evs = s.substr(5).split(",")
		if s.begins_with("--expr="):
			exs = s.substr(7).split(",")
		if s.begins_with("--giro="):
			yaw = float(s.substr(7))
		if s.begins_with("--lente="):
			fov = float(s.substr(8))
		if s.begins_with("--suor="):
			suor = float(s.substr(7))
		if s.begins_with("--esforco="):
			esforco = float(s.substr(10))
		if s.begins_with("--canais="):
			chs = s.substr(9).split(",")
		if s.begins_with("--out="):
			out = s.substr(6)
	for code in cs:
		if Person.country(code)["cod"] != code:
			push_error("Delegação inválida em --paises=%s. Use os códigos de data/paises.json." % code)
			get_tree().quit(2)
			return
	var n := cs.size()
	var gap := 0.27
	var x := -gap * (n - 1) * 0.5
	var k := 0
	for c: String in cs:
		var ev := Roster.event(evs[k % evs.size()])
		var p: Dictionary = Roster.make(ev, c, sd + k)[0]
		var sp: Dictionary = (p.get("spec", p) as Dictionary).duplicate()
		if hs.size() > k and hs[k] != "-":
			sp["cabelo"] = hs[k]
		if bs.size() > k and bs[k] != "-":
			var q := bs[k].split(":")
			sp["barba"] = 0.9
			sp["barba_tipo"] = q[0]
			sp["barba_comp"] = float(q[1]) if q.size() > 1 else 0.008
		print("%s %s %s %d anos %.2f m cabelo=%s barba=%s %.4f" % [c, p["nome"], p["sobrenome"], sp["idade"], sp["altura"], sp["cabelo"], sp.get("barba_tipo", ""), sp.get("barba_comp", 0.0)])
		var b := AthleteBody.assemble(AthleteBody.build(sp), sp)
		var sk: Skeleton3D = b["skeleton"]
		w.add_child(sk)
		sk.position = Vector3(x, 1.7 - float(sp.get("altura", 1.75)), 0)
		if exs.size() > 0:
			var q2 := exs[k % exs.size()].split(":")
			AthleteBody.face(sk, {"sorriso": float(q2[0]), "boca": float(q2[1]) if q2.size() > 1 else 0.0, "testa": float(q2[2]) if q2.size() > 2 else 0.0, "olhos": float(q2[3]) if q2.size() > 3 else 0.0})
		if chs.size() > 0:
			var e := {}
			for one in chs[k % chs.size()].split(";", false):
				e[one.get_slice(":", 0)] = float(one.get_slice(":", 1))
			FineHead.express(sk, e)
		AthleteBody.dress(b, {"suor": suor, "esforco": esforco})
		sk.rotation_degrees.y = -18 + 36.0 * float(k) / maxf(float(n - 1), 1.0) + yaw
		x += gap
		k += 1
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.60, 3.4)
	cam.fov = 9.0 * float(n) / 4.0 * 1.22
	if fov > 0.0:
		cam.fov = fov
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out, 0.92)
	OS.kill(OS.get_process_id())
