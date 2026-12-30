extends SceneTree
## Capturas da evolução das marcas no mesmo atleta gerado, com iluminação,
## enquadramento e pose fixos. Requer uma janela e saída fora do projeto.
## godot --audio-driver Dummy --resolution 480x600 --script res://tools/damage_sheet.gd -- --out=/tmp/dano
## Opções adicionais --corpo --intervalo --fem --seed=182 --pais=BRA --qualidade=2 (0 a 3).
## Em CI use xvfb-run -a com um display de ao menos 480 × 600.

const SIZE := Vector2i(480,600)
const LABELS := ["inicio","esforco","impacto","acumulo","reduzido","desligado","replay","intervalo"]
const TITLE := ["Início","Após esforço","Supercílio","Dano acumulado","Lesões reduzidas","Lesões desligadas"]
const FONT := preload("res://assets/fonts/BarlowSemiCondensed-Bold.ttf")
var folder := OS.get_user_data_dir().path_join("dano")
var stage: FightStage2D
var view: FightView3D
var rig: Rig2D
var portrait: Control
var captures := [[],[]]
var failure := 0
var report := {}
var full := false
var interval := false


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var random_seed := 182
	var country := "BRA"
	var division := "M77"
	var quality := 2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.substr(6)
		elif arg.begins_with("--seed="):
			random_seed = int(arg.substr(7))
		elif arg.begins_with("--pais="):
			country = arg.substr(7).to_upper()
		elif arg == "--fem":
			division = "F57"
		elif arg == "--corpo":
			full = true
		elif arg == "--intervalo":
			interval = true
		elif arg.begins_with("--qualidade="):
			quality = clampi(int(arg.substr(12)),0,3)
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("Use um renderizador com janela e um diretório gravável.")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	AppSettings.injuries = 0
	AppSettings.fight_quality = quality
	AppSettings.cinema = true
	var w := GameWorld.new()
	w.rng.seed = random_seed
	var a := FighterGenerator.make(w,division,72.0,28,false,country)
	var b := FighterGenerator.make(w,division,72.0,29,false,"USA")
	a.look.merge({"bd":0,"hs":1,"tt":0,"marks":0},true)
	report = {"semente":random_seed,"pais":country,"divisao":division,"qualidade":quality,"corpo":full}
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	rig = stage.rigs[0]
	rig.pose = stage._relaxed(rig)
	if full:
		# Braços à frente para manter visíveis as costelas.
		rig.pose.merge({"na_s":57.0,"na_e":94.0,"fa_s":38.0,"fa_e":90.0,
			"nl_h":27.0,"nl_k":21.0,"fl_h":-14.0,"fl_k":13.0},true)
	rig.px = 0.0
	rig.plant = false
	rig.reset_feet()
	view = FightView3D.new()
	view.size = SIZE
	view.setup(stage)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(view)
	view._venue.visible = false
	view._figs[1].root.visible = false
	view._ref_fig.root.visible = false
	view._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	portrait = Control.new()
	portrait.size = SIZE
	root.add_child(portrait)
	portrait.draw.connect(_draw)
	await process_frame
	var rec := {}
	var sim_state := w.rng.state
	for i in LABELS.size():
		if i == 7 and (full or not interval):
			break
		match i:
			0:
				rig.face_marks = Vector4.ZERO
			1:
				# Sete segundos de esforço alto. O estado úmido fica
				# congelado para isolar só as marcas nas demais fotos.
				for j in 420:
					rig.perspire(1.0/60,0.84,false)
				rig.winded = 0.52
			2:
				_impact(false)
			3:
				_impact(true)
				rec = stage._frame(0.0)
			4,5:
				AppSettings.injuries = i-3
			6:
				AppSettings.injuries = 0
				rig.face_marks = Vector4.ZERO
				rig.sheen = 0.0
				rig.tracks.fill(Vector2.ZERO)
				rig.traces.fill(Vector2.ZERO)
				stage._restore_damage(rec)
				_check(stage._frame(0.0).damage == rec.damage,"Estado de replay incompleto")
			7:
				# Após estancar o fluxo, observar o hematoma sem interferência
				# dos filetes. A abertura do olho e o corte devem persistir.
				rig.bleed = 0.
				rig.advance_tracks(20., true)
				rig.wear.age_face(20., rig.face_marks)
				_check(rig.cut > 0. and rig.wear.mature.x > 0., "Intervalo sem lesão")
		await _capture(i)
	_check(w.rng.state == sim_state,"As capturas alteraram o sorteio da carreira")
	view._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for mode in 2:
		var line := Image.create(SIZE.x*5,SIZE.y,false,Image.FORMAT_RGB8)
		for k in 5:
			line.blit_rect(captures[mode][[0,1,2,3,5][k]],Rect2i(Vector2i.ZERO,SIZE),Vector2i(k*SIZE.x,0))
		_check(line.save_png(folder.path_join("%dd.png"%(mode+2))) == OK,"Gravação de tira")
		_measure(mode)
	await _sheet()
	var log_file := FileAccess.open(folder.path_join("metricas.json"),FileAccess.WRITE)
	_check(log_file != null,"Gravação de dados")
	if log_file != null:
		log_file.store_string(JSON.stringify(report,"\t")+"\n")
	print("Resultado em ",folder," · falhas ",failure)
	quit(failure)


func _impact(multiple: bool) -> void:
	if full:
		stage._damage_state({"type":"golpe","side":1,"z":"body","hit":true,"t":8.0,
			"body":[0.86 if multiple else 0.46,0.0],"legs":[1.16 if multiple else 0.0,0.0],
			"calf":[0.55 if multiple else 0.0,0.0]})
		return
	var marks := [0.81,0.56,0.33,0.28] if multiple else [0.32,0.0,0.0,0.0]
	var sites := [0.53,0.0,0.14,0.0] if multiple else [0.13,0.0,0.0,0.0]
	var flow := [0.41,0.0,0.12,0.0] if multiple else [0.13,0.0,0.0,0.0]
	var zero := [0.0,0.0,0.0,0.0]
	stage._damage_state({"type":"golpe","side":1,"z":"head","hit":true,"t":8.0,
		"marks":[FightDamage.pack_marks(marks),0],"swell":[1.14 if multiple else 0.36,0.0],
		"head":[1.88 if multiple else 0.5,0.0],"source":[0,0],
		"sites":[sites,zero],"flows":[flow,zero],"cut":[sites[0]+sites[2],0.0],
		"bleed":[flow[0]+flow[2],0.0],"body":[0.73 if multiple else 0.0,0.0]})
	rig.tracks[0] = Vector2(-0.21,-0.89) if multiple else Vector2(-0.03,-0.18)
	if multiple:
		rig.traces[0] = Vector2(-0.32,-0.71)
		rig.tracks[2] = Vector2(-0.17,-0.59)


func _draw() -> void:
	portrait.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#151A26"))
	var j := rig.joints(0,0,1)
	var scale := (70.0 if full else 326.0)/float(j.U)
	var origin := (Vector2(225,94) if full else Vector2(225,242))-(j.head as Vector2)*scale
	rig.draw(portrait,origin.x,origin.y,scale)


func _capture(step: int) -> void:
	view._pose_fighter(view._figs[0])
	view._effects.frame(stage._fx,stage.stains)
	var j: Dictionary = view._figs[0].joints
	if step==0:
		var fixed: Vector3 = FightView3D._v(j.head,0.0) - Vector3.UP*(2.97 if full else 0.19)*j.U
		view._cam.fov = 29.0 if full else 13.0
		var camera := Vector3(10.3,0.42,13.0) if full else Vector3(6.2,0.35,5.3)
		view._cam.look_at_from_position(fixed+camera*j.U,fixed)
	portrait.queue_redraw()
	for frame in 3:
		await process_frame
	for mode in 2:
		var img := root.get_texture().get_image() if mode==0 else view._vp.get_texture().get_image()
		if img.get_size() != SIZE:
			img.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		captures[mode].append(img)
		if img.save_png(folder.path_join("%dd-%02d-%s.png"%[mode+2,step+1,LABELS[step]])) != OK:
			failure = 1
	print("Captura ",LABELS[step])


func _check(ok: bool, what: String) -> void:
	if not ok:
		failure = 1
		printerr(what)


## Uma variação de 10 níveis em qualquer canal RGB evita contabilizar
## como efeito a diferença de arredondamento entre drivers de vídeo.
func _delta(a: Image, b: Image) -> Dictionary:
	var u := a.get_data()
	var v := b.get_data()
	var count := 0
	var face := 0
	var torso := 0
	var thigh := 0
	var calf := 0
	var intensity := 0
	var red := 0
	if u != v:
		for i in range(0,u.size(),3):
			var r := absi(u[i]-v[i])
			var g := absi(u[i+1]-v[i+1])
			var blue := absi(u[i+2]-v[i+2])
			if maxi(r,maxi(g,blue)) < 10:
				continue
			count += 1
			intensity += r+g+blue
			var y := i/(SIZE.x*3)
			if full:
				# Escala normalizada pela altura do rig, cerca de 70 px
				# por unidade de pose. A linha de joelho é y ≈ 407.
				if y>=145 and y<297:
					torso += 1
				elif y>=318 and y<407:
					thigh += 1
				elif y>=407 and y<552:
					calf += 1
			elif y>=120 and y<422:
				face += 1
				if v[i]>80 and v[i+1]<65 and v[i+2]<65 and v[i]>2*maxi(v[i+1],v[i+2]):
					red += 1
	if full:
		return {"pixels":count,"torax":torso,"coxa":thigh,"panturrilha":calf,"intensidade":intensity}
	return {"pixels":count,"rosto":face,"intensidade":intensity,"vermelho":red}


func _measure(mode: int) -> void:
	var images: Array = captures[mode]
	var tag := "%dD" % (mode+2)
	var stats := {}
	for i in range(1,7):
		var reference := 0 if i == 1 else (3 if i == 6 else 1)
		stats[LABELS[i]] = _delta(images[reference],images[i])
	if not full and interval:
		stats.intervalo = _delta(images[3],images[7])
		_check(stats.intervalo.rosto > 100, tag + " sem mudança após estancar o sangue")
	report[tag] = stats
	print(tag," · ",stats)
	var region := "torax" if full else "rosto"
	_check(stats.esforco[region] > 150,tag+" sem resposta ao esforço")
	_check(stats.impacto[region] > 100 and stats.impacto[region] > stats.impacto.pixels*0.9,tag+" sem impacto localizado")
	_check(stats.acumulo.pixels > stats.impacto.pixels and stats.acumulo.intensidade > stats.impacto.intensidade,tag+" sem progressão")
	_check(stats.reduzido.pixels > 0 and stats.reduzido.intensidade < stats.acumulo.intensidade,tag+" sem redução")
	if full:
		_check(stats.acumulo.coxa > 30 and stats.acumulo.panturrilha > 30,tag+" sem dano na perna de apoio")
	else:
		_check(stats.acumulo.vermelho > 50 and stats.reduzido.vermelho < stats.acumulo.vermelho*0.15,tag+" verifique o fluxo visível")
	_check(stats.desligado.pixels < 50,tag+" lesões visíveis mesmo desligadas")
	_check(stats.replay.pixels < 50,tag+" diferença no replay")


## Legendas fora dos quadros para não ocultar nenhuma área de leitura.
func _sheet() -> void:
	var steps := [0,1,2,3,4,5]
	if not full and interval:
		steps.insert(4,7)
	var columns := steps.size()
	var entire := SubViewport.new()
	entire.disable_3d = true
	entire.size = Vector2i(columns*(SIZE.x+8)+8,2*(SIZE.y+82)+8)
	entire.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(entire)
	var plate := Control.new()
	plate.size = entire.size
	entire.add_child(plate)
	var textures := []
	for mode in 2:
		for step: int in steps:
			textures.append(ImageTexture.create_from_image(captures[mode][step]))
	plate.draw.connect(func() -> void:
		plate.draw_rect(Rect2(Vector2.ZERO,plate.size),Color("#0F1217"))
		for mode in 2:
			for k in columns:
				var step: int = steps[k]
				var anchor := Vector2(8+(SIZE.x+8)*k,(SIZE.y+82)*mode)
				plate.draw_string(FONT,anchor+Vector2(18,51),"%dD" % (mode+2),0,-1,30,Color("#52D5C3"))
				var title: String = "Intervalo" if step == 7 else TITLE[step]
				if full and step == 2:
					title = "Costelas"
				plate.draw_string(FONT,anchor+Vector2(88,53),title,0,-1,37,Color("#F9F9F8"))
				plate.draw_texture(textures[mode*columns+k],anchor+Vector2(0,82)))
	for i in 3:
		await process_frame
	var img := entire.get_texture().get_image()
	_check(img.save_png(folder.path_join("evolucao.png"))==OK,"Gravação de comparativo")
