extends Node
## Desempenho de cada prova numa linha: tempo de montagem por etapa, memória, custo de desenho e tempo por quadro.
##   bash tools/run.sh desempenho --ids=fut_m,basq_m                 sem tela: montagem, memória e CPU (jogo + animação)
##   RES=640x360 TMO=600 bash tools/run.sh --foto desempenho --ids=fut_m   com desenho: texturas, malhas, chamadas e triângulos
##   bash tools/run.sh desempenho --seguidas --ids=fut_m,surfe_m,solo      várias no mesmo processo: a memória volta ao patamar?
##   --nivel=0..4 qualidade; --s=6 segundos simulados na medida de CPU; --q=3 quadros medidos; --partes separa a CPU por parte
## RSS é o que o sistema entrega ao processo (sem tela não inclui a placa de vídeo; com lavapipe, inclui). "Viva" é o que
## o jogo de fato segura (só existe no Godot de desenvolvimento): é nela que se vê vazamento.

const PADRAO := "fut_m,basq_m,100m,50livre,surfe_m,golfe,solo,hip_saltos"
var a := {}
var hud: Hud
var foto := false
var ini: Marca
var fim: Marca
var _antes := 0.0


## Marca o começo e o fim do trabalho dos nós em cada quadro.
class Marca extends Node:
	var t := 0
	func _init(p: int) -> void:
		process_priority = p
	func _process(_dt: float) -> void:
		t = Time.get_ticks_usec()


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1) if "=" in s else "1"
	foto = DisplayServer.get_name() != "headless"
	Save.dry = true
	Save.apply()
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))
	ini = Marca.new(-1000000)
	fim = Marca.new(1000000)
	add_child(ini)
	add_child(fim)
	hud = Hud.new()
	hud.set_process(false)
	add_child(hud)
	var t0 := Time.get_ticks_msec()
	print("processo vazio: RSS %.0f MB, viva %.0f MB" % [rss(), viva()])
	AthleteBody.warm_up()
	Clips.load_all()
	print("corpos e movimentos prontos em %d ms: RSS %.0f MB, viva %.0f MB; qualidade %s" % [Time.get_ticks_msec() - t0, rss(), viva(), Gfx.NAMES[Gfx.level]])
	if a.has("seguidas"):
		print("%-11s %8s %8s %8s | %8s %8s %8s   depois de fechar" % ["prova", "RSS", "viva", "vídeo", "RSS", "viva", "vídeo"])
	elif foto:
		print("vídeo em MB; pipelines que compilaram na hora de desenhar (nos três primeiros quadros + durante a prova)")
		print("%-11s %7s %7s %7s | %7s %7s %7s | %7s %7s %7s | %7s %7s %8s" % ["prova", "roteiro", "elenco", "cena", "textura", "malhas", "total", "objetos", "chamada", "Mtriâng", "3 qdr s", "CPU ms", "pipel."])
	else:
		print("%-11s %7s %7s %7s | %6s %6s %6s | %7s %7s %7s %7s | %4s %5s" % ["prova", "roteiro", "elenco", "cena", "RSS", "pico", "viva", "quadro", "p95", "pior", "s/anim", "atl", "nós"])
	for id in str(a.get("ids", PADRAO)).split(","):
		await _prova(id)
	if foto:
		OS.kill(OS.get_process_id())     # sair da placa de vídeo por software às vezes trava
	get_tree().quit()


func _prova(id: String) -> void:
	var ev := Roster.event(id)
	if ev.is_empty():
		print("SEM PROVA ", id)
		return
	zera_pico()
	Cast.trim()
	Sport.draw_anim = true
	var s := await Mount.event(ev, Roster.make(ev, "BRA", 5), hud, 1, 77)
	add_child(s)
	hud.sport = s
	var e: Dictionary = Mount.tempos
	var cab := "%-11s %7.0f %7.0f %7.0f" % [id, e.get("roteiro", 0.0), e.get("elenco", 0.0), e.get("cena", 0.0)]
	if a.has("seguidas"):
		for i in (4 if foto else 60):
			s.step(1.0 / 60.0)
			await get_tree().process_frame
		var l := "%-11s %8.0f %8.0f %8.0f |" % [id, rss(), viva(), video()]
		await _fecha(s)
		print(l + " %8.0f %8.0f %8.0f   %d nós, %d recursos, %d soltos" % [rss(), viva(), video(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		return
	Ctl.clear()
	Ctl.bot_on = true
	if foto:
		var t0 := Time.get_ticks_msec()
		# os três primeiros quadros montam tudo: luzes no segundo, foto do reflexo no terceiro
		for i in 3:
			s.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		var um := Time.get_ticks_msec() - t0
		var travam := _info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
		# sem desenhar, a prova anda até a disputa; depois alguns quadros valendo
		RenderingServer.render_loop_enabled = false
		for i in 240:
			Ctl.poll()
			s.step(1.0 / 60.0)
		RenderingServer.render_loop_enabled = true
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for i in int(a.get("q", 2)):
			Ctl.poll()
			s.step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
		var tarde := _info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) - travam
		print(cab + " | %7.0f %7.0f %7.0f | %7.0f %7.0f %7.2f | %7.1f %7.1f %4.0f+%-3.0f" % [_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
			_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, video(), _info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, um / 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), travam - _antes, tarde])
		_antes = travam + tarde
	else:
		var r := rss()
		var p := pico()
		var v := viva()
		var q := await _cpu(s, true)
		var sem := await _cpu(s, false)
		print(cab + " | %6.0f %6.0f %6.0f | %7.2f %7.2f %7.2f %7.2f | %4d %5d" % [r, p, v, q[0], q[1], q[2], sem[0], s.ath.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if a.has("partes"):
			_partes(s)
	await _fecha(s)


func _fecha(s: Sport) -> void:
	Ctl.bot_on = false
	hud.sport = null
	hud.clear_msgs()
	s.queue_free()
	Sfx.stop_loops()
	Cast.trim()
	for i in 4:
		await get_tree().process_frame


## Tempo de um quadro do jogo na linha principal, em ms: [média, p95, pior]. Conta a prova e todos os nós com _process.
func _cpu(s: Sport, anima: bool) -> Array:
	Sport.draw_anim = anima
	while s.phase == "intro":
		Ctl.poll()
		s.step(1.0 / 60.0)
	for i in 60:
		Ctl.poll()
		s.step(1.0 / 60.0)
	var L := PackedFloat32Array()
	for i in int(float(a.get("s", 6)) * 60.0):
		await get_tree().process_frame
		if not is_instance_valid(s) or s.phase == "fim":
			break
		var t0 := Time.get_ticks_usec()
		Ctl.poll()
		s.step(1.0 / 60.0)
		var passo := Time.get_ticks_usec() - t0
		await fim.get_tree().process_frame
		L.append((passo + maxi(0, fim.t - ini.t)) / 1000.0)
	Sport.draw_anim = true
	if L.is_empty():
		return [0.0, 0.0, 0.0]
	var soma := 0.0
	for x in L:
		soma += x
	L.sort()
	return [soma / L.size(), L[int(L.size() * 0.95)], L[-1]]


## Onde vai a CPU da animação: refaz a pose de todos muitas vezes, com e sem cada parte.
func _partes(s: Sport) -> void:
	var mede := func(nome: String) -> void:
		var t0 := Time.get_ticks_usec()
		for k in 120:
			for x in s.ath:
				if is_instance_valid(x) and x.visible:
					x.advance(1.0 / 60.0)
		print("    %-22s %6.2f ms por quadro" % [nome, (Time.get_ticks_usec() - t0) / 120000.0])
	mede.call("todos, quadro a quadro")
	Athlete.ombros = false
	mede.call("sem ombros")
	Athlete.ombros = true
	Athlete.desvia = false
	mede.call("sem desvio do tronco")
	Athlete.desvia = true
	Acabamento.ligado = false
	mede.call("sem acabamento")
	Acabamento.ligado = true


# ------------------------------------------------------------------ memória

static func _status(k: String) -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return OS.get_static_memory_usage() / 1048576.0
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with(k):
			return float(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1024.0
		if l == "":
			break
	return 0.0


static func _info(k: RenderingServer.RenderingInfo) -> float:
	return RenderingServer.get_rendering_info(k)


static func rss() -> float:
	return _status("VmRSS")


static func pico() -> float:
	return _status("VmHWM")


static func viva() -> float:
	return OS.get_static_memory_usage() / 1048576.0


static func video() -> float:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0


## O pico volta ao valor de agora (só no Linux).
static func zera_pico() -> void:
	var f := FileAccess.open("/proc/self/clear_refs", FileAccess.WRITE)
	if f != null:
		f.store_string("5")
