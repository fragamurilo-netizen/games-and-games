extends SceneTree
## Como o corpo apagado cai na vista 3D, ao lado do que se mede em vídeo de nocaute de verdade.
## Referência: Huang e outros, "Knockouts are Accompanied by an Immediate Loss of Muscle Tone" (2023, 153 nocautes, 124 de MMA):
## em 88% o tônus das duas pernas some de uma vez e o corpo desce em queda livre (bacia na lona perto de 0,45 s, cabeça
## perto de 0,64 s, todos no chão em até 1 s), sem passo; 19% ainda levam a mão à lona e nenhum faz careta. Golpe no corpo
## leva de 2 a 3 s e a pessoa escolhe como descer. Hosseini e Lifshitz (2009) e a revisão PMC11421656: dois em cada três
## ficam com um braço estendido no ar, de 2 a 16 s (resposta de esgrima).
## godot --headless --path . --script res://tools/nocaute_queda_probe.gd [-- --estilos=costas,cara] [--sementes=3]
## Com janela e --filme=/tmp/pasta grava uma folha por queda: xvfb-run -a godot --fixed-fps 60 ... -- --filme=/tmp/ko --cada=4 --n=16

const Loose := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const BLOW := {"costas": "direto", "cara": "gancho", "desaba": "uppercut", "apaga": "chute_alto", "corpo": "gancho_figado", "perna": "chute_baixo"}
const DT := 1.0 / 60.0
var bad := 0
var film := ""
var every := 6
var count := 16
var cam_yaw := 0.0


var slack: Array = [] ## quedas de cabeça fora da faixa comum
var heads := 0


## Nos 153 nocautes do estudo (docs/COMBATE_REALISTA.md), 87,6% caíram em queda livre. A faixa comum vale para pelo menos
## essa parte das quedas; o resto pode demorar mais, mas nenhuma passa dos limites de `_judge`.
const COMMON := 0.876


func _ok(cond: bool, text: String) -> void:
	if not cond:
		print("FALHA ", text)
		bad += 1


func _initialize() -> void:
	var styles := PackedStringArray(["costas", "cara", "desaba", "apaga"])
	var seeds := 3
	var first := 0
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--estilos="):
			styles = a.get_slice("=", 1).split(",")
		elif a.begins_with("--sementes="):
			seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--primeira="):
			first = int(a.get_slice("=", 1))
		elif a.begins_with("--filme="):
			film = a.get_slice("=", 1)
		elif a.begins_with("--cada="):
			every = int(a.get_slice("=", 1))
		elif a.begins_with("--n="):
			count = int(a.get_slice("=", 1))
		elif a.begins_with("--yaw="):
			cam_yaw = deg_to_rad(float(a.get_slice("=", 1)))
	for f in 3:
		await process_frame
	var all: Array = []
	for style in styles:
		for k in seeds:
			var got: Dictionary = await _case(style, first + k)
			all.append(got)
			print("%-7s s%d | cai 0,1 s %.2f bacia %.2f | joelho %.2f bacia %.2f cabeça %.2f ombro %.2f | vbacia %.1f vcabeça %.1f | passo %.2f pé andou %.2f | perna no ar %.2f | braço no ar %.2f s | deitado %s tronco %.0f° | joelhos %.0f/%.0f° | afasta %.2f | parou %.2f | perna do rival a %.2f | giro %.0f° volta %.2f meio %.2f" % [
				style, first + k, got.sink, got.low, got.knee, got.hip, got.head, got.sh, got.v_hip, got.v_head, got.pace, got.step, got.kick, got.fence, got.face, got.trunk, got.kn0, got.kn1, got.spread, got.still, got.inside, got.swing, got.rise, got.sit])
			_judge(style, first + k, got)
	for line: String in slack:
		print("fora da faixa: ", line)
	if heads >= 8:
		_ok(slack.size() <= heads * (1.0 - COMMON) + 0.5, "%d de %d quedas de cabeça fora da faixa comum (o vídeo dá até %.0f%%)" % [slack.size(), heads, 100.0 * (1.0 - COMMON)])
	print("Queda do nocaute | %d casos | falhas %d" % [all.size(), bad])
	quit(1 if bad else 0)


## Folgas em volta do vídeo de verdade: o jogo inteiro roda em tempo real e cada corpo tem altura e pancada próprias.
func _judge(style: String, n: int, g: Dictionary) -> void:
	var who := "%s s%d: " % [style, n]
	if style == "corpo":
		_ok(g.knee > 0.6 and g.knee < 1.6, who + "o golpe no corpo derruba em joelho às %.2f s (0,6 a 1,6)" % g.knee)
		_ok(g.v_hip < 12.0, who + "desce em queda livre (%.1f U/s), e quem leva no corpo desce segurando" % g.v_hip)
		return
	if style == "perna":
		_ok(g.hip > 0.25 and g.hip < 1.0, who + "a perna que cede põe a bacia na lona às %.2f s (0,25 a 1,0)" % g.hip)
		return
	# O soco levanta o queixo de quem estava encolhido (até meia cabeça), mas a bacia não sobe: a perna já não empurra.
	_ok(g.low > -0.15 and g.sink > -0.5, who + "o corpo sobe 0,1 s depois do golpe (bacia %.2f U, cabeça %.2f U)" % [-g.low, -g.sink])
	_ok(g.head > 0.3 and g.head < 2.2, who + "a cabeça chega à lona às %.2f s (0,3 a 2,2)" % g.head)
	_ok(g.step < 8.0, who + "a perna foi jogada a %.2f U durante a queda (até 8)" % g.step)
	_ok(g.kick < 3.2, who + "a perna subiu sozinha a %.2f U com ele já deitado (até 3,2)" % g.kick)
	_ok(g.still < 2.8 or g.fence > 0.5, who + "o corpo ainda se mexe aos %.2f s" % g.still)
	_ok(g.swing < 55.0, who + "o tronco deu a volta de %.0f° em torno da bacia enquanto caía (até 55)" % g.swing)
	_ok(g.rise < 0.6, who + "o tronco que já caía subiu %.2f U de volta (até 0,6)" % g.rise)
	heads += 1
	var why := []
	if g.head > 1.2:
		why.append("cabeça na lona às %.2f s" % g.head)
	if g.pace > 3.4:
		why.append("passo de %.2f U antes do baque" % g.pace)
	if g.step > 5.0:
		why.append("perna jogada a %.2f U" % g.step)
	if g.kick > 2.4:
		why.append("perna a %.2f U depois de deitado" % g.kick)
	if not why.is_empty():
		slack.append(who + ", ".join(why))


func _case(style: String, n: int) -> Dictionary:
	var w := GameWorld.new()
	w.rng.seed = 60 + n
	var div: String = ["M77", "M93", "M61", "M120", "F57"][n % 5]
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	fa.base = "boxe"
	fb.base = ["muay_thai", "wrestling", "karate", "jiu_jitsu"][n % 4]
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.intro = false
	st.size = Vector2(root.size)
	st._act_n = n * 3
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(root.size)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	RenderingServer.render_loop_enabled = false
	for f in 50 + 7 * n:
		st._process(DT)
		view._process(DT)
	var z := "body" if style == "corpo" else ("legs" if style == "perna" else "head")
	var base := {"r": 1, "t": 12.3, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
	st.add_beat({"type": "golpe", "side": 0, "k": BLOW[style], "z": z, "hit": true, "dmg": 2.0, "dist": 2, "rock": [0.0, 0.8], "shock": 1.1 + 0.3 * (n % 3)}.merged(base))
	st.add_beat({"type": "fim", "side": 0, "m": "KO", "ko": style, "shock": 1.1 + 0.3 * (n % 3)}.merged(base))
	var out := {"sink": 0.0, "pace": 0.0, "kick": 0.0, "low": 0.0, "knee": -1.0, "hip": -1.0, "head": -1.0, "sh": -1.0, "v_hip": 0.0, "v_head": 0.0, "step": 0.0, "fence": 0.0, "face": "-", "trunk": 0.0, "kn0": 0.0, "kn1": 0.0, "spread": 0.0, "still": -1.0, "inside": 9.0, "swing": 0.0, "rise": 0.0, "bottom": 9.0, "half": -1.0, "sit": 0.0, "aim": Vector2.ZERO}
	var i := 1
	var u := 1.0
	var t := -1.0
	var was := PackedVector3Array()
	var start := PackedVector3Array()
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var shots: Array[Image] = []
	var tick := 0
	var guard := 0
	var horizon := 3.2
	while t < horizon and guard < 900:
		guard += 1
		st._process(DT)
		view._process(DT)
		var spots: Array = view._figs[i].get("spots", [])
		var p: PackedVector3Array = spots[0] if spots.size() > 0 else PackedVector3Array()
		if st._ended:
			if t < 0.0:
				t = st._end_t
				start = was if not was.is_empty() else p
				u = float(view._figs[i].rig.height_k)
			else:
				t = st._end_t
			if p.size() == Loose.COUNT and not was.is_empty():
				# O rival que encosta na perna dele a empurra na tela: parar se mede no corpo solto.
				_measure(out, p, was, start, t, u, view._loose[i])
				var other: Array = view._figs[1 - i].get("spots", [])
				if other.size() > 0 and t < 1.6:
					var q: PackedVector3Array = other[0]
					for s in 2:
						for part: Array in [[Loose.HP + s, Loose.KN + s], [Loose.KN + s, Loose.AN + s]]:
							var near := Geometry3D.get_closest_points_between_segments(p[Loose.HIP], p[Loose.HEAD], q[part[0]], q[part[1]])
							out.inside = minf(out.inside, near[0].distance_to(near[1]) / u)
				if "--gap" in OS.get_cmdline_user_args() and guard % 6 == 0:
					print("   %.2f dist %.2f alvo_w %.2f" % [t, absf(st.rigs[0].px - st.rigs[1].px), st.rigs[0].px])
		if p.size() == Loose.COUNT:
			was = p.duplicate()
		if film != "" and (st._ended or String(st._act.get("type", "")) == "golpe" and float(st._act.get("p", 0.0)) > 0.25):
			if tick % every == 0 and shots.size() < count:
				_aim(view)
				RenderingServer.render_loop_enabled = true
				await process_frame
				await process_frame
				RenderingServer.render_loop_enabled = false
				shots.append(root.get_texture().get_image())
			tick += 1
	if film != "":
		# A última foto é como ele ficou.
		_aim(view)
		RenderingServer.render_loop_enabled = true
		await process_frame
		await process_frame
		RenderingServer.render_loop_enabled = false
		shots[shots.size() - 1] = root.get_texture().get_image()
	if was.size() == Loose.COUNT:
		var chest := Loose.chest_of(was)
		out.face = "costas" if chest.x.y > 0.35 else ("bruços" if chest.x.y < -0.35 else "de lado")
		out.trunk = rad_to_deg(asin(clampf(chest.y.y, -1.0, 1.0)))
		for s in 2:
			var th := (was[Loose.KN + s] - was[Loose.HP + s]).normalized()
			var sh := (was[Loose.AN + s] - was[Loose.KN + s]).normalized()
			out["kn%d" % s] = rad_to_deg(th.angle_to(sh))
		out.spread = was[Loose.AN].distance_to(was[Loose.AN + 1]) / u
	if film != "" and not shots.is_empty():
		DirAccess.make_dir_recursive_absolute(film)
		_sheet(shots, "%s/%s_%d.jpg" % [film, style, n])
	view.queue_free()
	await process_frame
	RenderingServer.render_loop_enabled = true
	return out


func _measure(out: Dictionary, p: PackedVector3Array, was: PackedVector3Array, start: PackedVector3Array, t: float, u: float, body: Loose) -> void:
	if t <= 0.105:
		out.sink = (start[Loose.HEAD].y - p[Loose.HEAD].y) / u
		out.low = (start[Loose.HIP].y - p[Loose.HIP].y) / u
	var low := minf(p[Loose.KN].y, p[Loose.KN + 1].y)
	if out.knee < 0.0 and low < 0.34 * u:
		out.knee = t
	if out.knee < 0.0 and out.hip < 0.0 and out.head < 0.0:
		# Passo é o pé que anda com o corpo ainda no ar; depois do primeiro baque a perna só é arrastada.
		for s in 2:
			out.pace = maxf(out.pace, Vector2(p[Loose.AN + s].x - start[Loose.AN + s].x, p[Loose.AN + s].z - start[Loose.AN + s].z).length() / u)
	if out.hip < 0.0:
		out.v_hip = maxf(out.v_hip, (was[Loose.HIP].y - p[Loose.HIP].y) / DT / u)
		for s in 2:
			out.step = maxf(out.step, Vector2(p[Loose.AN + s].x - start[Loose.AN + s].x, p[Loose.AN + s].z - start[Loose.AN + s].z).length() / u)
		if p[Loose.HIP].y < 0.62 * u:
			out.hip = t
	if out.sh < 0.0 and minf(p[Loose.SH].y, p[Loose.SH + 1].y) < 0.42 * u:
		out.sh = t
	if out.head < 0.0:
		out.v_head = maxf(out.v_head, (was[Loose.HEAD].y - p[Loose.HEAD].y) / DT / u)
		if p[Loose.HEAD].y < 0.85 * u: # na lona ou no próprio braço
			out.head = t
	if "--traco" in OS.get_cmdline_user_args() and t < 1.8 and int(t * 60.0) % 4 == 0:
		var hip := p[Loose.HIP]
		print("   %.2f bacia %.2f pescoço %.2f inclina (%.2f, %.2f) | joelhos %.2f %.2f tornozelos %.2f %.2f | parede %.1f joelhou %.2f chão %.2f" % [t, hip.y / u, p[Loose.NECK].y / u, (p[Loose.NECK].x - hip.x) / u, (p[Loose.NECK].z - hip.z) / u,
			p[Loose.KN].y / u, p[Loose.KN + 1].y / u, p[Loose.AN].y / u, p[Loose.AN + 1].y / u, Vector2(hip.x, hip.z).length() - body._wall, body._knelt, body._down])
	# Peso morto tomba para um lado só: o tronco que já ia caindo não sobe de novo nem dá a volta por cima da bacia.
	var lean := Vector2(p[Loose.NECK].x - p[Loose.HIP].x, p[Loose.NECK].z - p[Loose.HIP].z) / u
	var tall := (p[Loose.NECK].y - p[Loose.HIP].y) / u
	if t > 0.2:
		out.rise = maxf(out.rise, p[Loose.NECK].y / u - out.bottom)
		out.bottom = minf(out.bottom, p[Loose.NECK].y / u)
	if out.half < 0.0 and p[Loose.NECK].y < 2.9 * u:
		out.half = t
	if out.half >= 0.0 and out.bottom > 1.1:
		out.sit = t - out.half
	# A inclinação da guarda (até 0,2 s) ainda não é queda.
	if t > 0.2 and lean.length() > 0.9 and tall > 0.35:
		if out.aim != Vector2.ZERO:
			out.swing = maxf(out.swing, rad_to_deg(absf((out.aim as Vector2).angle_to(lean))))
		else:
			out.aim = lean
	# Braço de esgrima: a mão parada longe da lona com o corpo já deitado.
	if out.head >= 0.0:
		for s in 2:
			if p[Loose.WR + s].y > 1.0 * u:
				out.fence += DT
				break
	# Dos 2,9 s em diante o médico já pode estar virando o atleta.
	if body != null and t < 2.9 and body.age > 0.0:
		for k in Loose.COUNT:
			# A mão que relaxa da pose de esgrima e a canela que termina de tombar são o corpo apagado: conta o resto.
			if k >= Loose.EL and k < Loose.HP or k >= Loose.AN:
				continue
			if body.points[k].distance_to(body._was[k]) * 120.0 / u > 0.6:
				out.still = t


func _aim(view: FightView3D) -> void:
	var a: Vector3 = view._figs[0].frame_hip
	var b: Vector3 = view._figs[1].frame_hip
	var mid := (a + b * 2.0) / 3.0
	view._hud.visible = false
	view._cam.fov = 36.0
	view._cam.look_at_from_position(Vector3(mid.x, 0, 0) + Vector3(sin(cam_yaw) * 18.0, 5.4, cos(cam_yaw) * 18.0), Vector3(mid.x, 2.5, 0.0))


func _sheet(shots: Array[Image], path: String) -> void:
	var cols := 4
	var s := shots[0].get_size()
	var big := Image.create(cols * s.x, ceili(float(shots.size()) / cols) * s.y, false, Image.FORMAT_RGBA8)
	for k in shots.size():
		shots[k].convert(Image.FORMAT_RGBA8)
		big.blit_rect(shots[k], Rect2i(Vector2i.ZERO, s), Vector2i(k % cols, k / cols) * s)
	big.save_jpg(path, 0.85)
