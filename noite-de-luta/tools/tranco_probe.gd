extends SceneTree
## godot --headless --path . --script res://tools/tranco_probe.gd -- [--solto] [--serie=direto]
## Mede, na vista 3D, quanto o corpo de quem apanha responde a cada golpe limpo: quanto a cabeça gira e
## sai do lugar sobre o quadril, quanto o tronco dobra, quanto o atleta recua e quanto o joelho cede nos seis décimos seguintes
## ao contato. Golpe forte que não move ninguém parece soco no ar. A prova falha quando a resposta fica
## abaixo do piso de cada golpe (ou passa do teto, que é a cabeça virando do avesso). `--solto` só mostra;
## `--serie=golpe` imprime o tranco desse golpe quadro a quadro (x positivo é para a frente de quem apanha).

## [golpe, zona, dano, piso do giro da cabeça em graus, piso da viagem da cabeça em cm, piso do giro do tronco, piso do joelho em cm]
const BLOWS := [
	["jab", "head", 0.25, 8.0, 5.0, 0.0, 0.0],
	["direto", "head", 0.65, 22.0, 14.0, 8.0, 4.5],
	["gancho", "head", 0.75, 28.0, 10.0, 8.0, 4.0],
	["uppercut", "head", 0.65, 28.0, 16.0, 8.0, 5.0],
	["chute_alto", "head", 0.85, 40.0, 12.0, 10.0, 4.0],
	["direto_corpo", "body", 0.55, 0.0, 14.0, 10.0, 5.0],
	["chute_corpo", "body", 0.75, 0.0, 16.0, 10.0, 5.0],
	["chute_baixo", "leg", 0.55, 0.0, 6.0, 6.0, 0.0],
]
## Joelho de jab que afunda mais que isto é exagero: jab incomoda, não derruba.
const MAX_JAB_SINK := 5.0
## Teto: acima disto o pescoço dobra mais do que um pescoço dobra.
const MAX_HEAD := 90.0
const CM := 21.5

var _fail := 0


func _b(k: String, zone: String, dmg: float) -> Dictionary:
	return {"r": 1, "t": 12.3, "type": "golpe", "side": 0, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1,
		"k": k, "z": zone, "hit": true, "dmg": dmg}


func _initialize() -> void:
	var loose := "--solto" in OS.get_cmdline_user_args()
	var serie := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--serie="):
			serie = a.get_slice("=", 1)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 70.0, 0, false, "USA")
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1.0 / 60.0
	for k in 60:
		st._process(dt)
		view._process(dt)
	print("TRANCO de quem apanha, 0,6 s depois do contato")
	print("  %-13s %9s %9s %9s %9s %9s" % ["golpe", "cabeça °", "cabeça cm", "tronco °", "recuo cm", "joelho cm"])
	for blow: Array in BLOWS:
		var kind := String(blow[0])
		if not FightEngine.STRIKES.has(kind):
			print("  %-13s (golpe fora do repertório)" % kind)
			continue
		# Guarda parada antes de cada golpe, para o tranco anterior não entrar na conta.
		var wait := 0
		while wait < 100 or not st.idle():
			st._process(dt)
			view._process(dt)
			wait += 1
			if wait > 600:
				break
		st.add_beat(_b(kind, String(blow[1]), float(blow[2])))
		var before := {}
		var now := {}
		var landed := false
		var left := 0
		var peak := {"head": 0.0, "travel": 0.0, "chest": 0.0, "back": 0.0, "sink": 0.0}
		for n in 420:
			var was_hit := bool(st._act.get("hit", false)) and String(st._act.get("type", "")) == "golpe"
			if not landed and not was_hit:
				before = _read(view, st, 1)
			st._process(dt)
			view._process(dt)
			now = _read(view, st, 1)
			if not landed and String(st._act.get("type", "")) == "golpe" and bool(st._act.get("hit", false)):
				landed = true
				left = 36
			if landed and not before.is_empty() and not now.is_empty():
				if serie == kind:
					var d: Vector3 = ((now.rel as Vector3) - (before.rel as Vector3)) * CM
					print("    q%02d cabeça x %6.1f y %6.1f z %6.1f cm | giro %5.1f° | tronco %5.1f° | px %6.1f cm" % [36 - left, d.x * float((st.rigs[1] as Rig2D).dir), d.y, d.z,
						rad_to_deg((before.head as Basis).get_rotation_quaternion().angle_to((now.head as Basis).get_rotation_quaternion())),
						rad_to_deg((before.chest as Basis).get_rotation_quaternion().angle_to((now.chest as Basis).get_rotation_quaternion())), (float(now.px) - float(before.px)) * CM * float((st.rigs[1] as Rig2D).dir)])
				peak.head = maxf(peak.head, rad_to_deg((before.head as Basis).get_rotation_quaternion().angle_to((now.head as Basis).get_rotation_quaternion())))
				peak.chest = maxf(peak.chest, rad_to_deg((before.chest as Basis).get_rotation_quaternion().angle_to((now.chest as Basis).get_rotation_quaternion())))
				peak.travel = maxf(peak.travel, ((now.rel as Vector3) - (before.rel as Vector3)).length() * CM)
				peak.back = maxf(peak.back, absf(float(now.px) - float(before.px)) * CM)
				peak.sink = maxf(peak.sink, (float(before.hip_y) - float(now.hip_y)) * CM)
				left -= 1
				if left <= 0:
					break
		if not landed:
			print("  %-13s o golpe não chegou" % kind)
			_fail += 1
			continue
		var ok: bool = peak.head >= float(blow[3]) and peak.travel >= float(blow[4]) and peak.chest >= float(blow[5]) and peak.head <= MAX_HEAD
		ok = ok and peak.sink >= float(blow[6]) and (kind != "jab" or peak.sink <= MAX_JAB_SINK)
		print("  %-13s %9.1f %9.1f %9.1f %9.1f %9.1f  %s" % [kind, peak.head, peak.travel, peak.chest, peak.back, peak.sink, "ok" if ok else "FALHA (pisos %.0f° %.1f cm %.0f° joelho %.1f cm)" % [blow[3], blow[4], blow[5], blow[6]]])
		if not ok and not loose:
			_fail += 1
	print("tranco_probe: %s" % ("ok" if _fail == 0 else "%d falha(s)" % _fail))
	quit(1 if _fail > 0 else 0)


## Cabeça e peito no mundo, cabeça em relação ao quadril e lugar do atleta na lona.
func _read(view: FightView3D, st: FightStage2D, i: int) -> Dictionary:
	var fig: Dictionary = view._figs[i]
	if not fig.has("frame_head") or not fig.has("frame_hip"):
		return {}
	var body: Human3D = fig.body
	var at: Transform3D = (fig.root as Node3D).transform
	return {
		"head": at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_HEAD)),
		"chest": at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_CHEST)),
		"rel": at.basis * ((fig.frame_head as Vector3) - (fig.frame_hip as Vector3)),
		"px": float((st.rigs[i] as Rig2D).px),
		"hip_y": float((fig.frame_hip as Vector3).y),
	}
