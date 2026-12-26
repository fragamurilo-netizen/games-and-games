extends Node
## bash tools/run.sh sand_rope_test
## Contato, impulso e retorno ao repouso, inclusive em câmera lenta.
const Fight := preload("res://scripts/sports/fight.gd")
const RingRopes := preload("res://scripts/venue/ring_ropes.gd")
const VolleyNet := preload("res://scripts/venue/volley_net.gd")
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", label)


func _ready() -> void:
	Sport.draw_anim = true
	_sand()
	_replay()
	for hz: int in [30, 60, 120]:
		_ring(hz)
		_net(hz)
	print("Areia, rede e cordas · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(int(bad > 0))


func _sand() -> void:
	var w := Node3D.new()
	add_child(w)
	var bed := Sand.make(w, Rect2(-1.5, -1, 3, 2), 0.04, 0.0, 0, {"res": 0.022})
	var a := Athlete.new()
	w.add_child(a)
	a.set_process(false)
	var p := Vector3(-0.75,0.1,0.1)
	var st := [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
	var pose := Transform3D(Basis.IDENTITY, p)
	bed._step_foot(a, 0, pose, 1./60., st)
	check(bed.grains.count == 0, "apoio em repouso não levanta poeira")
	check(bed.surface(p) < 0.0 and a.sand > 0.0 and a.sand < 0.1, "pegada e areia no pé")
	var before := bed.h.duplicate()
	for i in 30:
		bed._step_foot(a, 0, pose, 1./60., st)
	check(before == bed.h, "sola parada não afunda para sempre")
	pose.origin.z += 0.12
	bed._step_foot(a, 0, pose, 1./60., st)
	check(bed.grains.count > 0 and before != bed.h, "derrapagem")
	var n := bed.grains.count
	pose.origin.x += 1.4
	bed._step_foot(a, 0, pose, 1./60., st)
	check(n == bed.grains.count, "troca de posição não gera explosão")
	bed.landing(a, Vector3(5,0,0), Vector3(9,-6,0))
	check(a.sand < 0.2, "fora da caixa")
	bed.landing(a, Vector3.ZERO, Vector3(9,-5,0))
	check(a.sand > 0.58 and a.sand <= 1.0, "areia no corpo após queda")
	check(bed.surface(Vector3(0.18,0,-0.12)) < -0.06 and bed.surface(Vector3(0.27,0,0.12)) < -0.06, "dois sulcos no sentido do salto")
	check(bed.surface(Vector3(-0.24,0,-0.12)) == 0.0, "a marca não recua")
	check(Array(bed.h).max() > 0.018 and bed.grains.count > n + 50, "areia deslocada")
	bed.ball_hit(Vector3(0,0,-0.6),Vector3(7,-15,0))
	check(bed.surface(Vector3(0,0,-0.6)) < -0.025, "quique cavou a superfície")
	for i in 100:
		bed.track([], 1./60.)
	check(bed.grains.count == 0, "grãos voltaram ao solo")
	check(Array(bed.h).max() < 0.051 and Array(bed.h).min() > -0.136, "altura limitada")
	bed.rake()
	check(Array(bed.h).max() == 0.0 and Array(bed.h).min() == 0.0, "nivelamento entre tentativas")
	p.y = 0.3
	bed.hoof(2, p, Vector3.BACK, 8.0)
	check(bed.grains.count == 0, "casco no ar")
	p.y = 0.04
	bed.hoof(2, p, Vector3.BACK, 8.0)
	n = bed.grains.count
	check(n > 0 and bed.surface(p) < -0.05, "casco no chão")
	bed.hoof(2, p, Vector3.BACK, 8.0)
	check(bed.grains.count == n, "um impulso por apoio")
	var total := _volume(bed.h)
	before = bed.h.duplicate()
	for i in 15:
		bed._settle(1.0 / 60.0)
	check(bed.h != before and absf(total - _volume(bed.h)) < 0.00001, "a crista desce sem perder volume")
	bed.rake()
	var dry := 0.0
	for water in [0.0, 1.0]:
		bed._residue.clear()
		a.suor = water
		a.set_sand(0.76)
		for i in 120:
			bed._shake_off(a, 0, Vector3(0, 0.29, 0), Vector3(3,2,4), 1.0/60.0)
		check(a.sand > 0.12 and a.sand < 0.76, "a passada solta parte dos grãos")
		if water == 0.0:
			dry = a.sand
			check(bed.grains.count > 0 and bed.grains._p[0].y > 0.2, "grãos partem do pé")
		else:
			check(a.sand > dry + 0.10, "suor retém mais areia")
		var retained := a.sand
		bed._shake_off(a, 0, Vector3.ZERO, Vector3.ZERO, 1.0)
		check(a.sand == retained, "parado não perde areia")
	bed.rake()
	bed.terrain = func(x: float, z: float) -> float: return 2.0 + x * 0.1 + z * 0.13
	bed.bunker_hit(Vector3.ZERO, Vector3(12, 9, 0), true)
	check(bed.surface(Vector3.ZERO) < 1.99 and bed.grains._p[0].y > 2.0, "tacada acompanha a altura do bunker")
	for i in 120:
		bed.track([], 1./60.)
	check(bed.grains.count == 0, "assentamento na encosta")
	w.free()


func _volume(heights: PackedFloat32Array) -> float:
	var sum := 0.0
	for y in heights:
		sum += y
	return sum


func _ring(hz: int) -> void:
	var ropes := RingRopes.new()
	add_child(ropes)
	ropes.setup([Vector3(-3.15,0,3.15), Vector3(3.15,0,3.15), Vector3(3.15,0,-3.15), Vector3(-3.15,0,-3.15)], [Color.RED,Color.WHITE,Color.BLUE,Color.WHITE])
	var dt := 1.0 / hz
	var rest := ropes.point(0,3,12)
	var pin := ropes.point(0,3,0)
	ropes.press(Vector3(0,2.2,2.0),0.32,Vector3.BACK*4.0)
	ropes.advance(dt, false)
	check(rest == ropes.point(0,3,12), "longe da corda")
	ropes.press(Vector3(0,2.2,2.85),0.32,Vector3.BACK*4.0)
	var peak := 0.0
	var neighbor := 0.0
	var rebound := 0.0
	for i in hz * 2:
		ropes.advance(dt, false)
		peak = maxf(peak, ropes.point(0,3,12).z - rest.z)
		neighbor = maxf(neighbor, ropes.point(0,2,8).z - rest.z)
		rebound = minf(rebound, ropes.point(0,3,12).z - rest.z)
	check(peak > 0.065 and peak < 0.095, "impulso no cabo superior")
	check(rebound < -0.003 and neighbor > 0.003, "retorno elástico e acoplamento pela presilha")
	check(pin == ropes.point(0,3,0) and rest == ropes.point(0,3,12), "tensor e repouso")
	for i in hz / 2:
		ropes.press(Vector3(0,2.2,2.85),0.32)
		ropes.advance(dt, false)
	check(ropes.point(0,3,12).z > rest.z + 0.09, "peso do ombro mantém o cabo tenso")
	print("Ringue %d Hz · pico %.3f m · presilha %.3f m" % [hz,peak,neighbor])
	ropes.free()


func _net(hz: int) -> void:
	var net := VolleyNet.new()
	net.setup(4.4,2.43)
	add_child(net)
	var dt := 1.0 / hz
	var v := Vector3(0,-3,-21)
	var center := net.NU / 2
	net.strike(Vector3(0,2.58,0),v)
	check(net.awake == 0.0, "passagem limpa")
	net.strike(Vector3(0,2.47,0),v)
	var top := 0.0
	var propagated := 0.0
	for i in hz * 2:
		net.advance(Vector3.ZERO, Vector3.ZERO, dt, false, false)
		top = maxf(top, -net.P[center].z)
		propagated = maxf(propagated, -net.P[center + 3].z)
		if i == 2:
			check(net.P[0] == net.H[0] and net.P[-1] == net.H[-1], "pontos de fixação")
	check(top > 0.035 and top < 0.32, "a fita cede ao toque")
	check(propagated > 0.005, "a onda alcança o fio vizinho")
	check(net.P == net.H and net.Q == net.H, "a rede volta ao repouso")
	net.strike(Vector3(0,1.9,0),-v)
	net.advance(Vector3.ZERO, Vector3.ZERO, dt, false, false)
	check(net.P[center + net.NU * 3].z > 0.0, "o pano acompanha o lado do ataque")
	print("Vôlei %d Hz · fita %.3f m · propagação %.3f m" % [hz,top,propagated])
	net.free()


func _replay() -> void:
	var box := Fight.new()
	add_child(box)
	var volley := Volley.new()
	add_child(volley)
	check(box.replay_surface().is_empty() and volley.replay_surface().is_empty(), "sem superfície")
	box.ropes = RingRopes.new()
	box.add_child(box.ropes)
	box.ropes.setup([Vector3(-3.15,0,3.15), Vector3(3.15,0,3.15), Vector3(3.15,0,-3.15), Vector3(-3.15,0,-3.15)], [Color.RED,Color.WHITE,Color.BLUE,Color.WHITE])
	volley.net = VolleyNet.new()
	volley.net.setup(4.4, 2.43)
	volley.add_child(volley.net)
	var cam := TvCam.new()
	add_child(cam)
	var fight_replay := Replay.new(box)
	var net_replay := Replay.new(volley)
	var rings := box.replay_surface()
	var tape := volley.replay_surface()
	for f in 9:
		fight_replay.record(1./60., cam)
		net_replay.record(1./60., cam)
	box.ropes.press(Vector3(0,2.2,2.85), 0.32, Vector3.BACK * 4.0)
	volley.net.strike(Vector3(0,2.47,0), Vector3(0,-3,-21))
	for i in 4:
		box.ropes.advance(1./60.)
		volley.net.advance(Vector3.ZERO,Vector3.ZERO,1./60.,false)
		fight_replay.record(1./60., cam)
		net_replay.record(1./60., cam)
	var bent := box.replay_surface()
	var wave := volley.replay_surface()
	var vel := box.ropes._vel.duplicate()
	var prev := volley.net.Q.duplicate()
	check(bent.size() == 256 and rings != bent, "quadro compacto das cordas")
	check(tape != wave and wave.size() == volley.net.P.size(), "quadro da rede")
	for rec: Replay in [fight_replay, net_replay]:
		var clip := rec.cut(0.0, 1.0)
		check(Replay.usable(clip), "replay tem quadros válidos")
		check(clip.f[0].ropes != clip.f[-1].ropes, "gravação sem alias")
		rec.begin(clip)
		rec.seek(clip, 0.185, 0.5, false)
		rec.rewind()
		rec.seek(clip, 0.035, 0.0, false)
		rec.restore()
		check(box.replay_surface() == bent and box.ropes._vel == vel, "replay preservou o impulso no ringue")
		check(volley.replay_surface() == wave and volley.net.Q == prev, "replay preservou a onda na rede")
	Replay.rec = null
	cam.free()
	box.tkd = true
	check(box.replay_surface().is_empty(), "tatame sem cabos")
	box.free()
	volley.free()
