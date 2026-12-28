extends Node
## Fotos em sequência de uma prova jogada pelo robô, baratas o bastante para rever animação sem placa de vídeo: some com
## torcida, arquibancada e prédios, e simplifica a malha distante. Junta tudo numa grade.
## bash tools/run.sh --foto cena_rapida --ev=tenis_m --t=9,9.2,9.4 --out=/tmp/x.jpg
##   --t=9,9.5 instantes de prova, ou --de=9 --n=12 --dt=0.08 · --cols=4 · --w=480 · --q=1 · --sd=1
##   --quem=2, --quem=primeiro ou --quem=bola (quem está com a bola) escolhe o atleta fotografado
##   --cam=jogo (a do jogo), perto (acompanha o atleta do jogador), rival ou solta · --ang=90 --dist=4 --alt=1.0 (perto)
##   --alvo=x,y,z fixa o centro da imagem no mundo para comparar deslocamentos com --fixo
##   --pasta=/tmp/v grava os quadros soltos (para vídeo) em vez da grade
##   --nota=toque conta os instantes a partir de um marco da prova (Sport.note) que comece assim; --vez=2 espera o segundo
##   --par=conversa --quem=par (toca, ombro, ajuda) espera um gesto a dois; use com --anim
##   --opt=piso_tenis:2 troca uma opção do jogo na foto (número)
##   --mexe=/tmp/m.gd roda um experimento antes de cada foto · --fino usa a malha inteira
##   --st=rali --vez=2 conta os instantes da entrada nessa fase (variável `st` ou `mode` da prova) · --cheio deixa o cenário
## O primeiro quadro leva mais de um minuto para montar os materiais. Com --fica=/tmp/pedido o programa continua aberto:
## escreva os argumentos nesse arquivo e ele relê os scripts mudados e responde em segundos ("fim" fecha).
var a := {"ev": "tenis_m", "out": "/tmp/cena.jpg", "sd": "1", "cols": "4", "w": "480", "q": "1", "cam": "jogo", "ang": "90", "dist": "4", "alt": "1.0", "dt": "0.1", "n": "8", "quem": "0"}


var _lido := Time.get_unix_time_from_system()


func _ready() -> void:
	var base := a.duplicate()
	_le(OS.get_cmdline_user_args())
	var arq := str(a.get("fica", ""))
	await _foto()
	while arq != "":
		await get_tree().create_timer(0.2, true, false, true).timeout
		if not FileAccess.file_exists(arq):
			continue
		var txt := FileAccess.get_file_as_string(arq).strip_edges()
		DirAccess.remove_absolute(arq)
		if txt == "fim":
			break
		_rele("res://scripts")
		_rele("res://assets/shaders")
		_lido = Time.get_unix_time_from_system()
		a = base.duplicate()
		_le(txt.split(" ", false))
		await _foto()
	OS.kill(OS.get_process_id())       # sair da placa de vídeo por software às vezes trava


func _le(lista: PackedStringArray) -> void:
	for x in lista:
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
		elif x.begins_with("--"):
			a[x.trim_prefix("--")] = "1"


## Relê o que mudou no disco desde a última foto.
func _rele(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_rele(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		var p := dir + "/" + f
		if f.get_extension() in ["gd", "gdshader"] and FileAccess.get_modified_time(p) >= int(_lido) - 1:
			var r := load(p)
			if r is GDScript:
				(r as GDScript).source_code = FileAccess.get_file_as_string(p)
				var e := (r as GDScript).reload(true)
				print("relido ", f, "" if e == OK else " COM ERRO %d" % e)
			elif r is Shader:
				(r as Shader).code = FileAccess.get_file_as_string(p)
				print("relido ", f)


func _foto() -> void:
	var t0 := Time.get_ticks_msec()
	Sport.draw_anim = true             # a foto anterior pode ter parado com a animação desligada, e o cenário nasce por ela
	Gfx.apply(int(a["q"]))
	Borrao.nivel = 0
	if not a.has("fino"):
		get_viewport().mesh_lod_threshold = 5.0
	for o in str(a.get("opt", "")).split(",", false):          # --opt=piso_tenis:2 muda uma opção do jogo só nesta foto
		Save.d["opcoes"][o.get_slice(":", 0)] = int(o.get_slice(":", 1))
	Save.dry = true
	var ev: Dictionary = Roster.event(str(a["ev"]))
	for k: String in ["local", "quadra"]:                       # --local=5 e --quadra=2: o lugar e a quadra de antes da partida
		if a.has(k):
			Save.d["opcoes"][k] = {Lugares.familia(ev): int(a[k])}
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, str(a.get("pais", "BRA")), int(a["sd"])), hud, int(a["sd"]) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if int(a["q"]) >= 2:
		s.add_child(Gfx.broadcast_grade())
	if not a.has("cheio") and str(ev["script"]) != "winter":     # na neve, a encosta é o próprio chão
		_limpa(s)
	Ctl.clear()
	Ctl.bot_on = true
	var ts: Array[float] = []
	for x in str(a.get("t", "")).split(",", false):
		ts.append(float(x))
	if ts.is_empty():
		for i in int(a["n"]):
			ts.append(float(a.get("de", 8.0)) + i * float(a["dt"]))
	var zero := 0.0 if not a.has("st") and not a.has("nota") and not a.has("par") else -1.0
	var vez := int(a.get("vez", 1))
	var ant := ""
	var cam := Camera3D.new()
	add_child(cam)
	var fotos: Array[Image] = []
	var tt := 0.0
	if a.has("golpe"):
		await _golpe(s, cam, fotos)
	while fotos.size() < ts.size() and tt < 400.0 and not a.has("golpe"):
		Sport.draw_anim = zero >= 0.0 and tt > zero + ts[fotos.size()] - 1.6 or a.has("anim")
		Ctl.poll()
		s.step(1.0 / 60.0)
		hud._process(1.0 / 60.0)
		tt += 1.0 / 60.0
		var f := str(s.get("st")) if "st" in s else str(s.get("mode"))
		if zero < 0.0 and a.has("nota") and s.ultima.begins_with(str(a["nota"])):
			s.ultima = ""
			vez -= 1
			if vez == 0:
				zero = tt
		elif zero < 0.0 and a.has("par"):
			var novo := _par(s)
			if not novo.is_empty() and float(novo["t"]) < 0.02:
				vez -= 1
				if vez == 0:
					zero = tt
		elif zero < 0.0 and a.has("st") and f == str(a.get("st")) and ant != f:
			vez -= 1
			if vez == 0:
				zero = tt
		ant = f
		if zero < 0.0 or tt < zero + ts[fotos.size()]:
			continue
		if str(a["cam"]) != "jogo":
			_mira(cam, s)
		hud.visible = str(a["cam"]) == "jogo" and not a.has("semhud")
		if a.has("mexe"):
			# experimento sem tocar no jogo: um script com `static func mexe(s: Sport, n: int)` roda antes de cada foto
			var gd := GDScript.new()
			gd.source_code = FileAccess.get_file_as_string(str(a["mexe"]))
			gd.reload()
			gd.call("mexe", s, fotos.size())
		hud.queue_redraw()
		var foto: Image = await _tira()
		if a.has("pasta"):
			# quadros soltos, para virar vídeo: vão para o disco na hora
			DirAccess.make_dir_recursive_absolute(str(a["pasta"]))
			foto.save_jpg("%s/%04d.jpg" % [a["pasta"], fotos.size()], 0.92)
			foto = Image.new()
		fotos.append(foto)
		if a.has("diz"):
			print("%.2f s, %s, foto aos %d ms" % [tt, f, Time.get_ticks_msec()])
	if not a.has("pasta") and not fotos.is_empty():
		var cols := int(a["cols"])
		var z := fotos[0].get_size()
		var g := Image.create(z.x * mini(cols, fotos.size()), z.y * ((fotos.size() + cols - 1) / cols), false, Image.FORMAT_RGB8)
		for i in fotos.size():
			g.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, z), Vector2i(i % cols * z.x, i / cols * z.y))
		g.save_jpg(str(a["out"]), 0.9)
	cam.queue_free()
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
	print("%d fotos em %s, %d ms" % [fotos.size(), a["out"], Time.get_ticks_msec() - t0])


func _tira() -> Image:
	if a.has("pasta"):
		# um desenho por quadro, na hora: vídeo sai na metade do tempo
		RenderingServer.render_loop_enabled = false
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	else:
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await get_tree().process_frame
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	if a.has("cx"):
		# recorte no meio: --cx=0.8 deixa a foto com 80% da largura da altura
		var lw := int(im.get_height() * float(a["cx"]))
		im = im.get_region(Rect2i((im.get_width() - lw) / 2, 0, lw, im.get_height()))
	var w := int(a["w"])
	im.resize(w, int(float(w) * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
	return im


## Golpes de raquete parados, quadro a quadro, uma linha por golpe (vírgula separa; a prova dá a raquete):
## --ev=badminton_m --golpe=b_smash,b_baixa_d --cols=6 --t=-0.66,-0.42,0,0.15 [--bola=x,y,z a mais que o ideal] [--vem=3 chega correndo]
func _golpe(s: Sport, cam: Camera3D, fotos: Array[Image]) -> void:
	Sport.draw_anim = true
	s.hud.visible = false
	for i in 90:
		Ctl.poll()
		s.step(1.0 / 60.0)
	var at: Athlete = s.ath[int(a["quem"])]
	var ts := str(a["t"]).split_floats(",")
	var mais := str(a.get("bola", "0,0,0")).split_floats(",")
	var vem := float(a.get("vem", 0.0))
	var tipo := str(s.get("kind"))
	var ball: Node3D = s.get("ball")
	for n: String in str(a["golpe"]).split(","):
		var b := Tenista.new(at, 0, tipo)
		var lado := -1.0 if Golpe.contato(n).x < 0.0 else 1.0
		var tc := -1.6
		var fim := Vector3(0, 0, {"tenis": 11.0, "mesa": 2.0, "badminton": 3.4, "squash": -4.0}[tipo])
		var alvo := fim - (Golpe.contato(n, b.k()) + Vector3(mais[0], mais[1], mais[2])) * Vector3(1, -1, 1)
		var j := 0
		while j < ts.size():
			var x := 0.0
			var v := Vector3.ZERO
			if vem > 0.0:
				# chega de lado e freia nos últimos 0,35 s
				var falta := maxf(0.0, -tc)
				var fr := 0.35
				x = vem * (falta - fr * 0.5) if falta > fr else vem * falta * falta / (2.0 * fr)
				v = Vector3(-lado * vem * minf(1.0, falta / fr), 0, 0)
			var d := {"p": fim + Vector3(lado * x, 0, 0), "v": v, "base": PI, "estado": "bola", "falta": -tc, "ponto": alvo, "preciso": 0.0, "olho": ball.global_position, "vivo": true}
			if n == b.nome_saque():
				d["estado"] = "saque"
				d["tc"] = tc
				b.n = n
				b.bola = alvo
			elif tc < 0.0:
				b.arma(n)
			if tc >= 0.0:
				if not b.bateu and tc < 0.017:
					b.bate(alvo)
				d["estado"] = "espera"
			ball.position = alvo + Vector3(0, 0, -1) * tc * (14.0 if tc < 0.0 else 30.0) * (-1.0 if tc < 0.0 else 1.0)
			if tc < 0.0:
				ball.position = alvo + Vector3(0, 0, tc * 14.0)
			b.passo(d, 1.0 / 60.0)
			at.advance(1.0 / 60.0)
			at._owed = 0.0
			if tc >= ts[j] - 0.004:
				j += 1
				at.paused = true
				_mira(cam, s)
				var y := PI + deg_to_rad(float(a["ang"]))
				var hp := fim + Vector3(0, float(a["alt"]), -0.15)
				cam.look_at_from_position(hp + Vector3(sin(y), float(a.get("sobe", 0.12)), cos(y)) * float(a["dist"]), hp)
				fotos.append(await _tira())
				at.paused = false
			tc += 1.0 / 60.0


## --quem=2 é o atleta 2; --quem=primeiro procura quem cruzou a linha na frente (provas com `run`).
func _quem(s: Sport) -> int:
	if str(a["quem"]) == "primeiro" and "run" in s:
		var run: Array = s.get("run")
		for i in run.size():
			if int(run[i].get("place", 0)) == 1 or not run[i].has("place") and float(run[i].get("nota", 0.0)) >= 1.0:
				return int(run[i].get("i", i))
		return 0
	if str(a["quem"]) == "bola":
		for nome in ["own", "ctl", "last"]:
			var m: Variant = s.get(nome) if nome in s else null
			if m is Mover and s.ath.has(m.a):
				return s.ath.find(m.a)
		return 0
	var par := _par(s)
	if str(a["quem"]) == "par":
		if not par.is_empty():
			_ultimo_par = s.ath.find((par["a"] as Mover).a)
		return maxi(0, _ultimo_par)
	return int(a["quem"])


var _ultimo_par := 0


## Gesto a dois em andamento (Interacao): --par=conversa conta os instantes a partir dele e --quem=par mira em quem começou.
func _par(s: Sport) -> Dictionary:
	if "vida" in s and s.get("vida") != null:
		for p: Dictionary in (s.get("vida") as Vida).dupla.pares:
			if str(p["tipo"]) == str(a.get("par", "conversa")):
				return p
	return {}


func _mira(cam: Camera3D, s: Sport) -> void:
	var at: Athlete = s.ath[_quem(s)]
	var y := deg_to_rad(float(a["ang"]))
	if not a.has("fixo"):
		y += at.global_rotation.y
	var hp := at.global_position + Vector3(0, float(a["alt"]), 0)
	var target := str(a.get("alvo", "")).split_floats(",")
	if target.size() == 3:
		hp = Vector3(target[0], target[1], target[2])
	cam.fov = float(a.get("fov", 36))
	cam.look_at_from_position(hp + Vector3(sin(y), float(a.get("sobe", 0.12)), cos(y)) * float(a["dist"]), hp)
	cam.make_current()


## Só ficam o piso, os atletas e o que está perto do centro da prova.
func _limpa(s: Sport) -> void:
	for n: Node in s.find_children("*", "GeometryInstance3D", true, false):
		var v := n as GeometryInstance3D
		var dono: Node = v
		while dono != null and not dono is Athlete:
			dono = dono.get_parent()
		if dono != null or v is Label3D:
			continue
		var b := v.global_transform * v.get_aabb()
		if v is MultiMeshInstance3D or b.size.y > 7.0:
			v.visible = false
