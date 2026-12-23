extends Node
## Retratos de perto de gente de vários países. Salva /tmp/rosto.jpg (ou --out=).
## --sd=N --ev=100m --paises=BRA,JPN,SWE,FRA,NGA,IND --cabelos=rabo,tranca --barbas=cheia:0.012,bigode:0.007 --giro=graus
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var sd := 1
	var hs := PackedStringArray()
	var bs := PackedStringArray()
	var cs := PackedStringArray(["BRA", "JPN", "SWE", "FRA", "NGA", "IND"])
	var evs := PackedStringArray(["100m", "volei_f"])
	var yaw := 0.0
	var exs := PackedStringArray()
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
		if s.begins_with("--out="):
			out = s.substr(6)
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
		sk.rotation_degrees.y = -18 + 36.0 * float(k) / maxf(float(n - 1), 1.0) + yaw
		x += gap
		k += 1
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.60, 3.4)
	cam.fov = 9.0 * float(n) / 4.0 * 1.22
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out, 0.92)
	OS.kill(OS.get_process_id())
