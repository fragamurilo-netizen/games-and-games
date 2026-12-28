class_name Replay
extends RefCounted
## Grava os últimos segundos da prova e mostra de novo, em qualquer velocidade e de qualquer ângulo.
##
## Não sabe nada de esporte: guarda, a cada quadro, o lugar de tudo o que se move debaixo da prova (atletas, bolas,
## barcos, varas), a pose de cada esqueleto, para onde a câmera olhava, as partículas e os sons. Para mostrar, põe a cena
## como estava (seek) e, no fim, devolve tudo ao presente (restore). A prova não anda enquanto isso, então o replay
## não muda resultado nenhum.

const SECS := 9.0                  # quanto o gravador guarda
const HAND_BYTES := 22

static var _dedos := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
static var rec: Replay             # gravador da prova em curso, para os ganchos fx() e som()
static var playing := false        # um replay está na tela: os ganchos não gravam

var root: Node3D
var rate := 1.0 / 60.0
var frames: Array = []             # [{t, at, eye, z, x, v, m, p, faces, hands}]
var events: Array = []             # [[t, "fx"|"som", ...]]
var clock := 0.0
var cost_us := 0.0                 # tempo médio de uma gravação (para medir)
var _acc := 0.0
var _cand: Array = []              # nós que podem se mover
var _last: Array = []              # último lugar visto de cada um
var _is_dyn: PackedByteArray = []
var _mesh: Array = []              # última malha vista (vara, corda do arco: a prova troca a malha a cada quadro)
var _dyn: Array = []               # os que já se moveram; a posição na lista vale para todos os quadros
var _dyn0: Array = []              # onde estavam antes do primeiro movimento
var _mdyn: Array = []
var _mdyn0: Array = []
var _watch_mesh: PackedByteArray = []
var _sks: Array = []
var _nets: Array = []
var _active_net := {}
var _surface_source := false
var _dirty := true
var _turn := 0
var _live := {}
var _bola: Node3D                  # bola da prova, para o caminho desenhado no replay
var _bola_de := false
var _i := 0
var _ev := 0
var _shown := -INF


func _init(p_root: Node3D) -> void:
	root = p_root
	_surface_source = root.has_method("replay_surface") and root.has_method("display_surface")
	if root is Sport and str((root as Sport).ev.get("script", "")) in Rastro.USA:
		_bola_de = true
	rec = self


## Apaga tudo (os corpos em cena mudaram).
func clear() -> void:
	frames.clear()
	events.clear()
	_cand.clear()
	_last.clear()
	_mesh.clear()
	_is_dyn.clear()
	_dyn.clear()
	_dyn0.clear()
	_mdyn.clear()
	_mdyn0.clear()
	_watch_mesh.clear()
	_sks.clear()
	_nets.clear()
	_active_net.clear()
	_dirty = true


## Um nó novo entrou na prova: refaz a lista no próximo quadro, sem perder o que já foi gravado.
func dirty() -> void:
	_dirty = true


func _scan() -> void:
	_dirty = false
	var known := {}
	for n: Variant in _cand:
		if is_instance_valid(n):
			known[(n as Node).get_instance_id()] = true
	var st: Array = root.get_children()
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Camera3D or n is Light3D or n is MultiMeshInstance3D or n is GPUParticles3D or n is AudioStreamPlayer3D or n.has_meta("sem_replay"):
			continue
		st.append_array(n.get_children())
		if not n is Node3D or n is BoneAttachment3D or known.has(n.get_instance_id()):
			continue
		var d := n as Node3D
		_cand.append(d)
		_last.append(d.transform)
		_is_dyn.append(0)
		_watch_mesh.append(int(d is MeshInstance3D))
		_mesh.append((d as MeshInstance3D).mesh if d is MeshInstance3D else null)
		if d is Skeleton3D:
			_sks.append(d)
		if d is NetCloth and not _surface_source:
			_nets.append(d)


func record(dt: float, cam: TvCam) -> void:
	clock += dt
	_acc += dt
	if _acc < rate * 0.98:
		return
	_acc = minf(_acc - rate, rate)
	var us := Time.get_ticks_usec()
	if _dirty:
		_scan()
		if _bola_de:
			var b: Variant = root.get("ball")
			_bola = b as Node3D if b is Node3D else null
	# quem começou a se mover entra na lista dos gravados. Filhos diretos da prova (atletas, bolas) são vistos a cada
	# quadro; o resto, um pedaço por vez
	_turn = (_turn + 1) % 6
	for i in _cand.size():
		var n: Variant = _cand[i]
		if not is_instance_valid(n) or (i % 6 != _turn and (n as Node).get_parent() != root):
			continue
		if _is_dyn[i] == 0:
			var x: Transform3D = (n as Node3D).transform
			if x != _last[i]:
				_is_dyn[i] = 1
				_dyn.append(n)
				_dyn0.append(_last[i])
		# Uma vara ainda guardada tem malha nula. Esse também é um estado do replay.
		if _watch_mesh[i] and (n as MeshInstance3D).mesh != _mesh[i]:
			_watch_mesh[i] = 0
			_mdyn0.append(_mesh[i])
			_mesh[i] = null
			_mdyn.append(n)
	var f := _grab()
	f["t"] = clock
	f["at"] = cam.at
	if root is TeamSport or root is Volley:
		f["ball"] = root.bp
	elif _bola != null and is_instance_valid(_bola):
		f["ball"] = _bola.global_position
	f["eye"] = cam.pos
	f["z"] = cam.zoom
	# O pedido da prova pode ser diferente da imagem que o jogador viu na TV.
	f["live"] = cam.global_transform
	f["lens"] = cam.fov
	f["cut"] = cam.cuts
	frames.append(f)
	while not frames.is_empty() and float(frames[0]["t"]) < clock - SECS:
		frames.pop_front()
	while not events.is_empty() and float(events[0][0]) < clock - SECS:
		events.pop_front()
	cost_us = lerpf(cost_us, float(Time.get_ticks_usec() - us), 0.05)


func _grab(with_faces := true) -> Dictionary:
	var x: Array = []
	var v := PackedByteArray()
	for n: Variant in _dyn:
		if is_instance_valid(n):
			x.append((n as Node3D).transform)
			v.append(1 if (n as Node3D).visible else 0)
		else:
			x.append(null)
			v.append(0)
	var m: Array = []
	for n: Variant in _mdyn:
		m.append((n as MeshInstance3D).mesh if is_instance_valid(n) else null)
	var p: Array = []
	# Um bloco por quadro, sem alocar um vetor por atleta. Os canais
	# ocupam 16 bytes por esqueleto, cerca de 8,5 KiB em nove segundos.
	var faces := PackedByteArray()
	if with_faces:
		faces.resize(_sks.size() * FaceRig.TOTAL)
	# Muitos atletas usam 22 bytes por par de mãos. No único quadro
	# salvo para restaurar a cena, preserva todas as rotações sem perda.
	var many := with_faces and _sks.size() > 10
	var hands := PackedByteArray()
	# Água, areia e suor. A mesma captura sem perda restaura a prova.
	var surface := PackedVector3Array()
	surface.resize(_sks.size())
	if many:
		hands.resize(_sks.size() * HAND_BYTES)
	for s: Variant in _sks:
		if not is_instance_valid(s) or not (s as Node3D).is_visible_in_tree():
			p.append(null)
			continue
		var sk := s as Skeleton3D
		var q: Array = [sk.get_bone_pose_position(0)]
		var body := sk.get_parent() is Athlete
		if body:
			var a := sk.get_parent() as Athlete
			surface[p.size()] = Vector3(float(a.body.get("cloth_water",0.0)),a.sand,a._suor_was)
		if body and with_faces:
			(sk.get_parent() as Athlete).face.capture(faces, p.size() * FaceRig.TOTAL)
		var compact := many and body and sk.get_bone_count() == Athlete.Bn.TOTAL
		if compact:
			_capture_hands(sk.get_parent() as Athlete, hands, p.size() * HAND_BYTES)
		for b in (Athlete.Bn.DEDOS_E if compact else sk.get_bone_count()):
			q.append(sk.get_bone_pose_rotation(b))
		if not body:
			for b in sk.get_bone_count():
				q.append(sk.get_bone_pose_position(b))
		p.append(q)
	var frame := {"x": x, "v": v, "m": m, "p": p, "faces": faces, "hands": hands, "surface": surface}
	if _surface_source:
		frame["ropes"] = root.call("replay_surface")
	# Só uma rede em movimento precisa de coordenadas por quadro.
	for i in _nets.size():
		var net := _nets[i] as NetCloth
		if is_instance_valid(net) and net.awake>0.0:
			frame[i] = net.P.duplicate()
	return frame


## Os onze controles por mão reconstroem as falanges com a anatomia
## do próprio atleta. A abertura é o único canal com sinal.
static func _capture_hands(a: Athlete, dst: PackedByteArray, offset: int) -> void:
	for s in 2:
		var j := offset + s * 11
		dst[j] = clampi(roundi(a._grip[s] * 255.0), 0, 255)
		dst[j + 1] = clampi(roundi(a._spread[s] * 127.0) + 127, 0, 254)
		dst[j + 2] = clampi(roundi(a._fist[s] * 255.0), 0, 255)
		dst[j + 3] = clampi(roundi(a._point[s] * 255.0), 0, 255)
		dst[j + 4] = maxi(0, Maos.NOMES.find(a.maos.forma[s]))
		dst[j + 5] = clampi(roundi(a.maos.peso[s] * 255.0), 0, 255)
		for f in 5:
			dst[j + 6 + f] = clampi(roundi(a.maos.vivo[s * 5 + f] * 2.0) + 127, 0, 254)


## A câmera lenta interpola também a abertura e o fechamento. Não
## escreve nos controles da partida, que continuam no instante ao vivo.
static func _display_hands(a: Athlete, first: PackedByteArray, next: PackedByteArray, offset: int, u: float) -> void:
	for s in 2:
		var j := offset + s * 11
		var grip := lerpf(first[j], next[j], u) / 255.0
		var spread := (lerpf(first[j + 1], next[j + 1], u) - 127.0) / 127.0
		var fist := lerpf(first[j + 2], next[j + 2], u) / 255.0
		var point := lerpf(first[j + 3], next[j + 3], u) / 255.0
		# na troca de formato, um dos dois quadros já está com peso perto de zero
		var de := first if first[j + 5] >= next[j + 5] else next
		var forma: String = Maos.NOMES[mini(de[j + 4], Maos.NOMES.size() - 1)]
		var fw := (lerpf(first[j + 5], next[j + 5], u) if first[j + 4] == next[j + 4] else float(de[j + 5]) * absf(1.0 - 2.0 * u)) / 255.0
		for f in 5:
			_dedos[s * 5 + f] = (lerpf(first[j + 6 + f], next[j + 6 + f], u) - 127.0) * 0.5
		Athlete.HandPose.apply(a.sk, a.body["L"]["phalanges"], s, grip, spread, fist, point, forma, fw, _dedos)


# ------------------------------------------------------------------ ganchos

## Partícula solta (Fx.at): volta a soltar no replay.
static func fx(p: GPUParticles3D, pos: Vector3, dir: Vector3) -> void:
	if rec != null and not playing:
		rec.events.append([rec.clock, "fx", p, pos, dir])


## Som de lance (Som.play): volta mais grave na câmera lenta.
static func som(n: String, vol: float, pitch: float, pos: Vector3) -> void:
	if rec != null and not playing:
		rec.events.append([rec.clock, "som", n, vol, pitch, pos])


# ------------------------------------------------------------------ recortes

## Guarda um trecho para mostrar depois, mesmo que o gravador já tenha passado dele.
func cut(t0: float, t1: float) -> Dictionary:
	var f: Array = []
	for d: Dictionary in frames:
		if float(d["t"]) >= t0 - rate and float(d["t"]) <= t1 + rate:
			f.append(d)
	var e: Array = events.filter(func(q: Array) -> bool: return float(q[0]) >= t0 and float(q[0]) <= t1)
	return {"f": f, "e": e, "sk": _sks.duplicate()}


## O recorte ainda serve? Se os atletas que aparecem nele já saíram da cena, não.
static func usable(c: Dictionary) -> bool:
	if (c["f"] as Array).size() < 12:
		return false
	var last: Dictionary = c["f"][-1]
	for i in (last["p"] as Array).size():
		if last["p"][i] != null and not is_instance_valid(c["sk"][i]):
			return false
	return true


# ------------------------------------------------------------------ mostrar

func begin(c: Dictionary) -> void:
	if not playing:
		_live = _grab(false)  # FaceRig preserva os canais ao vivo sem quantização
	playing = true
	_i = 0
	_ev = 0
	seek(c, float(c["f"][0]["t"]), 1.0, false)


## Põe a cena no instante t do recorte. speed: velocidade em que está passando (partículas e sons acompanham).
func seek(c: Dictionary, t: float, speed: float, sound := true) -> void:
	var f: Array = c["f"]
	if t < _shown:
		# Reposiciona a fila sem disparar eventos de trás para a frente.
		_ev = 0
		sound = false
	_shown = t
	if _i >= f.size() or float(f[_i]["t"]) > t:
		_i = 0
	while _i < f.size() - 1 and float(f[_i + 1]["t"]) <= t:
		_i += 1
	var a: Dictionary = f[_i]
	var b: Dictionary = f[mini(_i + 1, f.size() - 1)]
	# A troca de plano tem de trocar corpo, esqueleto, adereços e rede juntos.
	if a.get("cut") != b.get("cut"):
		b = a
	var span := float(b["t"]) - float(a["t"])
	_put(a, b, clampf((t - float(a["t"])) / span, 0, 1) if span > 0.0001 else 0.0)
	var ev: Array = c["e"]
	while _ev < ev.size() and float(ev[_ev][0]) <= t:
		var e: Array = ev[_ev]
		_ev += 1
		if not sound:
			continue
		if e[1] == "fx" and is_instance_valid(e[2]):
			var p: GPUParticles3D = e[2]
			p.global_position = e[3]
			p.speed_scale = maxf(speed, 0.05)
			(p.process_material as ParticleProcessMaterial).direction = e[4]
			p.restart()
		elif e[1] == "som":
			Sfx.replay(e[2], float(e[3]), float(e[4]) * lerpf(0.55, 1.0, clampf(speed, 0, 1)), e[5])


func rewind() -> void:
	_shown = -INF
	_i = 0
	_ev = 0


static func _blend_nodes(a: PackedVector3Array, b: PackedVector3Array, u: float) -> PackedVector3Array:
	if a.size()!=b.size() or u<=0.0:
		return a
	if u>=1.0:
		return b
	var result := PackedVector3Array()
	result.resize(a.size())
	for k in a.size():
		result[k] = a[k].lerp(b[k],u)
	return result


func _put(a: Dictionary, b: Dictionary, u: float) -> void:
	if _surface_source and a.has("ropes"):
		root.call("display_surface",_blend_nodes(a.ropes,b.get("ropes",a.ropes),u))
	for i in _nets.size():
		var net := _nets[i] as NetCloth
		if not is_instance_valid(net):
			continue
		if not a.has(i) and not b.has(i) and not _active_net.has(i) and net.awake<=0.0:
			continue
		# Troca só os vértices visíveis. Ao retomar, a simulação conserva
		# as posições e a velocidade que tinha no início da repetição.
		var live := net.P
		net.P = _blend_nodes(a.get(i,net.H),b.get(i,net.H),u)
		net._draw_mesh()
		net.P = live
		if a.has(i) or b.has(i):
			_active_net[i] = true
		else:
			_active_net.erase(i)
	var ax: Array = a["x"]
	var bx: Array = b["x"]
	for i in _dyn.size():
		var n: Variant = _dyn[i]
		if not is_instance_valid(n):
			continue
		if i >= ax.size() or ax[i] == null:
			(n as Node3D).transform = _dyn0[i]
			continue
		var x: Transform3D = ax[i]
		if i < bx.size() and bx[i] != null:
			var y: Transform3D = bx[i]
			# A 30 Hz uma bola rápida pode andar mais de dois metros.
			# Separar o alcance de equipamentos do de um corpo em movimento.
			var seconds := maxf(rate, float(b.get("t", clock)) - float(a.get("t", clock)))
			var reach := maxf(2.0, seconds * (28.0 if n is Athlete else 115.0))
			if x.origin.distance_squared_to(y.origin) <= reach * reach and a["v"][i] == b["v"][i]:
				x = _mix(x, y, u)
		(n as Node3D).transform = x
		(n as Node3D).visible = a["v"][i] == 1
	var am: Array = a["m"]
	for i in _mdyn.size():
		if is_instance_valid(_mdyn[i]):
			(_mdyn[i] as MeshInstance3D).mesh = am[i] if i < am.size() else _mdyn0[i]
	var ap: Array = a["p"]
	var bp: Array = b["p"]
	var af: PackedByteArray = a["faces"]
	var bf: PackedByteArray = b["faces"]
	var ah: PackedByteArray = a["hands"]
	var bh: PackedByteArray = b["hands"]
	var sa: PackedVector3Array = a.get("surface",PackedVector3Array())
	var sb: PackedVector3Array = b.get("surface",PackedVector3Array())
	# O relógio da prova para enquanto o replay é exibido. Usar a idade
	# do quadro permite retroceder a água sem gravar canais adicionais.
	var rewind := clock - lerpf(float(a.get("t", clock)), float(b.get("t", clock)), u)
	for i in mini(ap.size(), _sks.size()):
		if ap[i] == null or not is_instance_valid(_sks[i]):
			continue
		var sk := _sks[i] as Skeleton3D
		var p: Array = ap[i]
		var q: Array = bp[i] if i < bp.size() and bp[i] != null and (bp[i] as Array).size() == p.size() else p
		var n := sk.get_bone_count()
		var body := sk.get_parent() is Athlete
		for k in (p.size() - 1 if body else n):
			sk.set_bone_pose_rotation(k, (p[k + 1] as Quaternion).slerp(q[k + 1], u))
		if body:
			if i < sa.size():
				var appearance := sa[i] if is_same(p,q) or i >= sb.size() else sa[i].lerp(sb[i],u)
				_surface(sk.get_parent() as Athlete,appearance)
			sk.set_bone_pose_position(0, (p[0] as Vector3).lerp(q[0], u))
			if p.size() == Athlete.Bn.DEDOS_E + 1 and (i + 1) * HAND_BYTES <= ah.size():
				_display_hands(sk.get_parent() as Athlete, ah, ah if is_same(p, q) else bh, i * HAND_BYTES, u)
			var next := af if is_same(p, q) else bf
			(sk.get_parent() as Athlete).face.display_frame(af, next, i * FaceRig.TOTAL, u, rewind)
		else:
			for k in n:
				sk.set_bone_pose_position(k, (p[1 + n + k] as Vector3).lerp(q[1 + n + k], u))


static func _surface(athlete: Athlete, sample: Vector3) -> void:
	if not is_equal_approx(float(athlete.body.get("cloth_water",0.0)),sample.x):
		athlete.set_wetness(sample.x)
	athlete.set_sand(sample.y)
	if is_equal_approx(athlete._suor_was,sample.z):
		return
	# O medidor de esforço ao vivo não avança ao arrastar a régua.
	athlete._suor_was = sample.z
	for key: String in ["skin","fur","fios","shoe"]:
		var mat: ShaderMaterial = athlete.body.get(key)
		if mat != null:
			mat.set_shader_parameter("suor",sample.z)
	for mat: ShaderMaterial in athlete.body.get("kits",[]):
		mat.set_shader_parameter("suor",sample.z)


## Entre dois lugares, sem perder a escala (interpolate_with estraga bases com escala zero).
static func _mix(x: Transform3D, y: Transform3D, u: float) -> Transform3D:
	if absf(x.basis.determinant()) < 1e-6 or absf(y.basis.determinant()) < 1e-6:
		return x
	return x.interpolate_with(y, u)


## Volta a cena ao presente.
func restore() -> void:
	if playing:
		_put(_live, _live, 0.0)
		_live = {}
	playing = false
	for e: Array in events:
		if e[1] == "fx" and is_instance_valid(e[2]):
			(e[2] as GPUParticles3D).speed_scale = 1.0


## Para onde a câmera olhava no instante t.
static func look_at(c: Dictionary, t: float) -> Array:
	var f: Array = c["f"]
	var lo := 0
	var hi := f.size() - 1
	while lo < hi - 1:
		var m := (lo + hi) / 2
		if float(f[m]["t"]) <= t:
			lo = m
		else:
			hi = m
	if t >= float(f[hi]["t"]):
		lo = hi
	var a: Dictionary = f[lo]
	var b: Dictionary = f[hi]
	var u := fraction(a,b,t) if a.get("cut") == b.get("cut") else 0.0
	return [(a.at as Vector3).lerp(b.at,u),(a.eye as Vector3).lerp(b.eye,u),lerpf(a.z,b.z,u),lo]


static func fraction(a: Dictionary, b: Dictionary, t: float) -> float:
	return clampf((t-float(a.t))/maxf(0.0001,float(b.t)-float(a.t)),0.0,1.0)


## Aponta a lente no mesmo instante fracionário usado por _put. Uma
## reposição não gera um movimento inventado de uma área até a outra.
static func ball_at(c: Dictionary, index: int, t: float) -> Vector3:
	var frames: Array = c.f
	var a: Dictionary = frames[index]
	var b: Dictionary = frames[mini(index+1,frames.size()-1)]
	var start: Vector3 = a.ball
	if not b.has("ball") or start.distance_to(b.ball) > maxf(2.0,115.0*(float(b.t)-float(a.t))):
		return start
	return start.lerp(b.ball,fraction(a,b,t))


## No replay, V recupera o ângulo que foi ao ar. Não interpolar por dentro
## de um corte entre câmeras, nem mudar a visão escolhida para a partida.
static func original(c: Dictionary, t: float, camera: TvCam) -> void:
	var frames: Array = c["f"]
	var i: int = look_at(c, t)[3]
	var a: Dictionary = frames[i]
	var b: Dictionary = frames[mini(i + 1, frames.size()-1)]
	var u := fraction(a,b,t)
	if a.get("cut") != b.get("cut"):
		u = floorf(u)
	camera.global_transform = (a["live"] as Transform3D).interpolate_with(b["live"], u)
	camera.fov = lerpf(a["lens"], b["lens"], u)
	camera.attributes.dof_blur_far_enabled = false


## Quadril de um esqueleto no instante t, no mundo (sem mexer na cena). Vazio se não estava em cena.
func hip(c: Dictionary, sk: Skeleton3D, t: float, index := -1) -> Variant:
	var i := _sks.find(sk)
	if i < 0:
		return null
	var k: int = index if index >= 0 else look_at(c,t)[3]
	var f: Dictionary = c["f"][k]
	if i >= (f["p"] as Array).size() or f["p"][i] == null:
		return null
	# o atleta é o pai do esqueleto; os pais dele acima ficam onde estão agora
	var a := sk.get_parent() as Node3D
	var j := _dyn.find(a)
	var x := a.transform
	if j >= 0:
		x = _dyn0[j]
		if j < (f["x"] as Array).size() and f["x"][j] != null:
			x = f["x"][j]
	var up := (a.get_parent() as Node3D).global_transform if a.get_parent() is Node3D else Transform3D.IDENTITY
	var root_pos: Vector3 = f.p[i][0]
	if k+1 < c.f.size():
		var b: Dictionary = c.f[k+1]
		var u := fraction(f,b,t)
		if j >= 0 and j < f.x.size() and f.x[j] != null and j < b.x.size() and b.x[j] != null:
			var y: Transform3D = b.x[j]
			if x.origin.distance_to(y.origin) <= maxf(2.0,28.0*maxf(rate,float(b.t)-float(f.t))) and f.v[j] == b.v[j]:
				x = _mix(x,y,u)
		if i < b.p.size() and b.p[i] != null and b.p[i].size() == f.p[i].size():
			root_pos = root_pos.lerp(b.p[i][0],u)
	return up * x * sk.transform * root_pos
