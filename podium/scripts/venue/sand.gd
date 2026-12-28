class_name Sand
extends Node3D
## Areia em 3D: malha com relevo e um mapa de marcas que muda durante o jogo (pegadas, mergulhos, quique da bola).

const Bn = preload("res://scripts/athlete/bones.gd")
var area: Rect2
var res := 0.035
var nx := 0
var nz := 0
var h := PackedFloat32Array()
var compact := PackedByteArray()
var wetness := 0.0
var density_tex: ImageTexture
var tex: ImageTexture
var _rim_cell := PackedInt32Array()
var _rim_weight := PackedFloat32Array()
var _limbs := {}
var mat: ShaderMaterial
const Spray := preload("res://scripts/venue/sand_spray.gd")
var grains: Spray
var _dirty := false
var _wait := 0.0
var _feet := {}
var _bodies := {}
var _hooves := {}
var _residue := {}
var terrain: Callable
var _loose: Dictionary[int, float] = {}
var _settling := false


## big: tamanho do pano em volta (0 = só a caixa). wear: quantas pegadas antigas.
static func make(parent: Node3D, r: Rect2, y := 0.0, big := 0.0, wear := 260, o: Dictionary = {}, plane := true) -> Sand:
	var s := Sand.new()
	s.area = r
	s.res = float(o.get("res", 0.035))
	parent.add_child(s)
	s.position.y = y
	s.nx = int(r.size.x / s.res)
	s.nz = int(r.size.y / s.res)
	s.h.resize(s.nx * s.nz)
	s.compact.resize(s.h.size())
	# A camada inferior da caixa já é úmida antes de a prova começar.
	var rain: float = (parent as Sport).rain if parent is Sport else 0.0
	s.wetness = clampf(maxf(0.72 * rain,float(o.get("umido",0.35 if big <= 0.0 else 0.0))),0.0,1.0)
	var rg := RandomNumberGenerator.new()
	rg.seed = 12
	for i in wear:
		var p := r.position + Vector2(rg.randf(), rg.randf()) * r.size
		var a := rg.randf() * TAU
		s.foot(Vector3(p.x, 0, p.y), a, rg.randf_range(0.35, 0.8))
	# caixa de salto (sem pano em volta): nivelada, rastelada e molhada; praia: montinhos, marolas e passada de rodo
	var d := {"rastelo": 1.0, "montes": 0.12, "umido": 0.35, "marolas": 0.0} if big <= 0.0 else {"rastelo": 0.3, "montes": 0.45, "umido": 0.0, "marolas": 1.0}
	d["dir_r"] = Vector2(1, 0) if r.size.x >= r.size.y else Vector2(0, 1)
	d.merge(o, true)
	d["umido"] = s.wetness
	o = d
	s.mat = s._material(o)
	if plane:
		s._plane(r, 0.04 if big <= 0.0 else (0.06 if Stage.quality >= 2 else 0.08), s.mat)
	if big > 0.0:
		var o2 := o.duplicate()
		o2["rastelo"] = 0.0
		var m2 := s._material(o2)
		var c := r.get_center()
		var hb := big * 0.5
		# quatro panos em volta da caixa deformável
		for q: Array in [[-hb, -hb, hb, r.position.y - c.y], [-hb, r.end.y - c.y, hb, hb], [-hb, r.position.y - c.y, r.position.x - c.x, r.end.y - c.y], [r.end.x - c.x, r.position.y - c.y, hb, r.end.y - c.y]]:
			s._plane(Rect2(c.x + float(q[0]), c.y + float(q[1]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1])), 0.16, m2)
	s._settling = true
	s.grains = Spray.new()
	s.add_child(s.grains)
	s._upload()
	return s


func _material(o: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/areia3d.gdshader")
	if tex == null:
		tex = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, h.to_byte_array()))
		density_tex = ImageTexture.create_from_image(Image.create_from_data(nx,nz,false,Image.FORMAT_R8,compact))
	m.set_shader_parameter("marcas", tex)
	m.set_shader_parameter("densidade",density_tex)
	if Sport.draw_anim and Gfx.at(Gfx.ALTA) and DisplayServer.get_name() != "headless":
		# A praia compartilha a amostra mineral com o fundo do surfe.
		m.set_shader_parameter("mineral",AguaTexturas.de("res://agua/dados/sand_03_diff_2k.jpg.bin"))
		m.set_shader_parameter("mineral_on",true)
	m.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	m.set_shader_parameter("relevo", Build.relief("areia"))
	for k: String in o:
		if k != "res":
			m.set_shader_parameter(k, o[k])
	return m


func _plane(r: Rect2, step: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = r.size
	pm.subdivide_width = clampi(int(r.size.x / step), 1, 420)
	pm.subdivide_depth = clampi(int(r.size.y / step), 1, 420)
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(r.get_center().x, 0, r.get_center().y)
	mi.custom_aabb = AABB(Vector3(-r.size.x * 0.5, -0.3, -r.size.y * 0.5), Vector3(r.size.x, 0.6, r.size.y))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Afunda uma elipse (meia largura a, meio comprimento b) virada para yaw; a areia deslocada vira borda.
func dent(p: Vector3, yaw: float, a: float, b: float, deep: float, rim := 0.35, push := 0.0) -> void:
	var q := to_local(p) if is_inside_tree() else p
	var cx := (q.x - area.position.x) / area.size.x * nx
	var cz := (q.z - area.position.y) / area.size.y * nz
	if a <= 0.0 or b <= 0.0 or deep <= 0.0:
		return
	var dx_m := area.size.x / nx
	var dz_m := area.size.y / nz
	var R := maxf(a,b) * 1.65 / minf(dx_m,dz_m)
	var ca := cos(yaw)
	var sa := sin(yaw)
	var excavated := 0.0
	var sum_weight := 0.0
	var cohesive := 1.0 - 0.16 * wetness
	_rim_cell.clear()
	_rim_weight.clear()
	for j in range(maxi(0,int(cz-R)),mini(nz,int(cz+R)+2)):
		for i in range(maxi(0,int(cx-R)),mini(nx,int(cx+R)+2)):
			var dx := (i + 0.5 - cx) * dx_m
			var dz := (j + 0.5 - cz) * dz_m
			var u2 := Vector2((dx*ca-dz*sa)/a,(dx*sa+dz*ca)/b).length_squared()
			if u2 >= 2.7225:
				continue
			var k := j * nx + i
			var v := h[k]
			if u2 < 1.0:
				# A camada compactada cede menos a cada apoio. A mesma
				# pressão sobre o fundo já assentado deixa de cavar.
				var pressure := 1.0 - 0.92*u2
				var density := float(compact[k])/255.0
				var rest := maxf(-0.135,-deep*cohesive*pressure*(1.0+0.20*density))
				var delta := maxf(0.0,v-rest)*(1.0-0.48*density)
				if delta > 0.00004:
					h[k] -= delta
					compact[k] = mini(255,compact[k]+roundi(255.0*(1.0-density)*minf(0.74,delta*15.0)))
					excavated += delta
			elif rim > 0.0 and v < 0.05:
				var weight := sin(PI*(sqrt(u2)-1.0)/0.65) * smoothstep(-0.048,0.0,v)
				# Um apoio parado forma uma borda simétrica. Ao frear,
				# o pé transporta o material solto para a frente do sulco.
				if push > 0.0:
					var along := (dx * sa + dz * ca) / (b * sqrt(u2))
					weight *= 1.0 + push * along
				if weight > 0.0001:
					_rim_cell.append(k)
					_rim_weight.append(weight)
					sum_weight += weight
	if excavated <= 0.0:
		return
	_dirty = true
	# A parte não compactada forma a crista. Só retorna o material
	# efetivamente retirado do sulco, inclusive ao cruzar uma pegada.
	if sum_weight <= 0.0:
		return
	var rise := excavated * minf(0.94,rim*(2.18+0.45*wetness)) / sum_weight
	for i in _rim_cell.size():
		var k := _rim_cell[i]
		var lift := minf(0.05-h[k],rise*_rim_weight[i])
		h[k] += lift
		compact[k] = roundi(compact[k]*exp(-lift*42.0))
		if _settling and lift > 0.001 and _loose.size() < 600:
			_loose[k] = 0.32


func foot(p: Vector3, yaw: float, k := 1.0, side := -1) -> void:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	dent(p - f * 0.07, yaw, 0.052, 0.075, 0.034 * k)
	if side < 0 or res > 0.045:
		dent(p + f * 0.06, yaw, 0.062, 0.095, 0.040 * k)
	else:
		var edge := f.cross(Vector3.UP) * (-1.0 if side == 0 else 1.0)
		dent(p+edge*0.025,yaw,0.029,0.073,0.019*k,0.19)
		dent(p+f*0.055,yaw,0.061,0.072,0.039*k)
		dent(p+f*0.127-edge*0.028,yaw,0.025,0.033,0.030*k,0.20)
		dent(p+f*0.116+edge*0.017,yaw,0.037,0.025,0.021*k,0.19)


## Coordenadas locais, iguais às do mapa de deslocamento.
func _index(p: Vector3) -> int:
	var uv := (Vector2(p.x, p.z) - area.position) / area.size
	if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
		return -1
	return int(uv.y * nz) * nx + int(uv.x * nx)


func level(p: Vector3) -> float:
	return float(terrain.call(p.x, p.z)) if terrain.is_valid() else 0.0


func surface(p: Vector3) -> float:
	var base := level(p)
	if _index(p) < 0:
		return base
	# O mesmo filtro bilinear usado na textura, com centro em meio texel.
	var uv := (Vector2(p.x,p.z)-area.position)/area.size
	var x := clampf(uv.x*nx-0.5,0.0,nx-1)
	var z := clampf(uv.y*nz-0.5,0.0,nz-1)
	var i := int(x)+nx*int(z)
	var j := i+int(int(x)<nx-1)
	var next := nx if int(z)<nz-1 else 0
	var displacement := lerpf(lerpf(h[i],h[j],x-int(x)),lerpf(h[i+next],h[j+next],x-int(x)),z-int(z))
	# A mesma faixa de transição de mapa() em areia3d. Evita um salto de
	# altura sob o grão que atravessa a emenda com o entorno da caixa.
	var fade := smoothstep(0.0,0.02,minf(uv.x,1.0 - uv.x)) * smoothstep(0.0,0.02,minf(uv.y,1.0 - uv.y))
	return base + displacement * fade


## Só o material recém-deslocado desliza. Acima do ângulo de repouso,
## parte da crista cai na célula mais baixa, conservando o volume.
func _settle(dt: float) -> void:
	var amount := 0.46 * (1.0 - exp(-dt * (14.0-6.0*wetness)))
	for k: int in _loose.keys():
		_loose[k] -= dt
		if _loose[k] <= 0.0 or k < nx or k >= h.size() - nx or k % nx in [0, nx - 1]:
			_loose.erase(k)
			continue
		var dest := k - 1 if h[k - 1] < h[k + 1] else k + 1
		if h[k - nx] < h[dest]:
			dest = k - nx
		if h[k + nx] < h[dest]:
			dest = k + nx
		var pitch := area.size.x / nx if absi(dest-k) == 1 else area.size.y / nz
		var excess := h[k] - h[dest] - pitch * (0.64+0.24*wetness)
		if excess > 0.0005:
			var moved := minf(excess * amount, maxf(0.0, h[k]))
			h[k] -= moved
			h[dest] += moved
			compact[dest] = roundi(compact[dest] * exp(-moved * 42.0))
			_dirty = true
		else:
			_loose.erase(k)


## Um impacto por apoio, com recuo na direção contrária ao galope.
func hoof(index: int, p: Vector3, forward: Vector3, speed: float) -> void:
	var q := to_local(p)
	var gap := q.y - surface(q)
	if gap > 0.075 or _index(q) < 0:
		_hooves.erase(index)
		return
	if gap > 0.036 or _hooves.has(index):
		return
	_hooves[index] = true
	var effort := clampf(speed / 8.0, 0.0, 1.0)
	var dir := Vector3(forward.x, 0, forward.z).normalized()
	dent(p, atan2(dir.x, dir.z), 0.093, 0.104, 0.029 + 0.037 * effort, 0.42)
	if speed > 0.6:
		grains.emit(q, -dir, 0.12 + 0.65 * effort)


## O taco retira uma fatia de areia. A bola abre uma marca mais estreita.
func bunker_hit(p: Vector3, velocity: Vector3, club: bool) -> void:
	if not Sport.draw_anim or _index(to_local(p)) < 0:
		return
	var dir := Vector3(velocity.x, 0, velocity.z).normalized()
	var strength := clampf(velocity.length() / 28.0, 0.28, 1.0)
	if club:
		_slide(p - dir * 0.075, dir * 0.26, 0.076, 0.036)
	else:
		_slide(p, dir * 0.036, 0.045, 0.027 * strength)
	grains.emit(to_local(p), dir, strength * (1.2 if club else 0.32))
	_upload()


func deposit(p: Vector3, dh: float) -> void:
	var i := _index(p)
	if i >= 0:
		h[i] = minf(0.05, h[i] + dh)
		_dirty = true


## A passagem pelo mesmo sulco empurra o monte à frente. Não forma anéis
## empilhados dentro da pegada quando a sola derrapa.
func _slide(p: Vector3, shift: Vector3, width: float, depth: float) -> void:
	shift.y = 0.0
	var yaw := atan2(shift.x, shift.z)
	var n := clampi(ceili(shift.length() / width), 1, 9)
	var push := smoothstep(0.0, width * 1.8, shift.length()) * (0.91 - 0.21 * wetness)
	for i in n + 1:
		dent(p + shift * (float(i) / n), yaw, width, width * 1.3, depth, 0.14 if i < n else 0.57, push)


## A ficha da prova e o editor usam a mesma estimativa de massa.
## A dissipação cresce com a energia, sem deslocar a marca oficial.
func _load_factor(a: Athlete) -> float:
	if a.spec.is_empty():
		return 1.0
	var kg := Person.Physique.weight_kg(a.spec,a.info.get("sexo")=="f")
	return clampf(sqrt(kg/72.0),0.78,1.32)


func _dirty_kit(a: Athlete, amount: float, limit := 1.0) -> void:
	if a.sand < limit:
		a.set_sand(lerpf(a.sand, limit, clampf(amount, 0.0, 1.0)))


## A parte solta se desprende com o movimento. Parte dos grãos fica
## retida nas fibras e na pele úmida, inclusive depois de sair da caixa.
func _shake_off(a: Athlete, side: int, p: Vector3, velocity: Vector3, dt: float) -> void:
	if a.sand < 0.01 or velocity.length_squared() < 1.0:
		return
	var water := clampf(maxf(a.suor, float(a.body.get("cloth_water", 0.0))), 0.0, 1.0)
	water = maxf(water,wetness*0.55)
	var stuck := minf(a.sand, maxf(float(_residue.get(a, 0.0)), a.sand * (0.16 + water * 0.61)))
	_residue[a] = stuck
	var shed := (a.sand - stuck) * (1.0 - exp(-minf(velocity.length() - 1.0, 8.0) * 0.061 * dt * (1.0 - 0.78 * water)))
	if shed < 0.000015:
		return
	var before := a.sand
	a.set_sand(before - shed)
	# A quantidade acumulada determina quando há grãos visíveis. Não
	# sorteia uma probabilidade por quadro nem repete o impacto no chão.
	if floori(before * 42.0) > floori(a.sand * 42.0) and p.y > 0.065 and _index(p) >= 0:
		grains.shed(p, velocity, side)


## O ponto é a marca oficial mais próxima da tábua. Os dois sulcos
## começam nela e se alongam conforme a velocidade horizontal da queda.
func landing(a: Athlete, p: Vector3, velocity: Vector3) -> void:
	if not Sport.draw_anim or _index(to_local(p)) < 0:
		return
	var dir := Vector3(velocity.x, 0, velocity.z).normalized()
	var energy := clampf(-velocity.y * _load_factor(a) * 0.18, 0.45, 1.2)
	var shift := dir * clampf(velocity.length() * 0.042, 0.16, 0.48)
	for side: float in [-1.0, 1.0]:
		var heel := p + dir * 0.108 + dir.cross(Vector3.UP) * side * 0.12
		_slide(heel, shift, 0.083, 0.093 * energy)
		grains.emit(to_local(heel + shift * 0.45), dir + dir.cross(Vector3.UP) * side * 0.55, 1.35 * energy)
	_dirty_kit(a, 0.32 + energy * 0.37)
	_upload()


func ball_hit(p: Vector3, velocity: Vector3) -> void:
	if not Sport.draw_anim or _index(to_local(p)) < 0:
		return
	var shift := Vector3(velocity.x, 0.0, velocity.z) * 0.012
	var power := clampf(-velocity.y * 0.06, 0.18, 1.05)
	_slide(p, shift.limit_length(0.23), 0.097, power * 0.045)
	grains.emit(to_local(p), shift, power)
	_upload()


func _step_foot(a: Athlete, s: int, t: Transform3D, dt: float, st: Array) -> void:
	var f := Vector3(t.basis.z.x, 0.0, t.basis.z.z).normalized()
	var p := t.origin + f * 0.052
	var prev: Vector3 = st[s]
	var old: Vector3 = st[s + 2]
	var dist := p.distance_to(prev)
	var continuous := dist < minf(1.0, 24.0 * dt + 0.04)
	var local := to_local(p)
	var bed := surface(local)
	if old.is_finite():
		# Manter o apoio enquanto a própria sola comprime a camada.
		bed = maxf(bed, level(local))
	if _index(local) < 0 or local.y - bed >= (0.15 if old.is_finite() else 0.128):
		if continuous and (not terrain.is_valid() or _index(local) >= 0):
			_shake_off(a, s, local, (p - prev) / dt, dt)
		st[s + 2] = Vector3.INF
	elif not old.is_finite() or not continuous:
		var v := (p - prev) / dt if continuous else Vector3.ZERO
		var effort := clampf((maxf(0, -v.y) + 0.35 * v.length()) * 0.145, 0.0, 1.0)
		foot(p, atan2(f.x, f.z), (0.53 + 0.76 * effort) * _load_factor(a), s)
		if effort > 0.26:
			grains.emit(local, -f, effort * 0.62)
		_dirty_kit(a, (0.066 + effort * 0.062)*(1.0+wetness*0.35), 0.32)
		st[s + 2] = p
	elif p.distance_squared_to(old) > 0.0064:
		var shift := Vector3(p.x - old.x, 0, p.z - old.z)
		if shift.length() > 0.078:
			_slide(old, shift, 0.061, 0.027)
			if dist / dt > 3.0:
				grains.emit(local, shift, 0.25)
			st[s + 2] = p
	st[s] = p


## As mãos chegam antes da bacia num mergulho. Cada apoio pode abrir
## seu próprio sulco mesmo quando o quadril ainda está no ar.
func _limb_contact(a: Athlete, dt: float) -> void:
	if not _limbs.has(a):
		_limbs[a] = [Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
	var last: Array = _limbs[a]
	for i in 4:
		var hand := i < 2
		var p := a.palm(i) if hand else a.bone_pos(Bn.CANELA_E if i==2 else Bn.CANELA_D)
		var previous: Vector3 = last[i]
		last[i] = p
		var q := to_local(p)
		var gap := q.y-surface(q)
		var threshold := 0.058 if hand else 0.089
		if gap > threshold or _index(q) < 0 or not previous.is_finite():
			continue
		var drag := p-previous
		if drag.length() > minf(0.69,dt*24.0+0.04):
			continue
		var fall := maxf(0.0,-drag.y/dt)
		drag.y = 0
		var width := 0.052 if hand else 0.072
		if gap+previous.y-p.y > threshold:
			var drive := clampf(fall*_load_factor(a)/6.5,0.0,1.0)
			dent(p,atan2(drag.x,drag.z),width,width*1.5,0.016+0.031*drive)
			if drive > 0.21:
				grains.emit(q,drag,drive*0.49)
			_dirty_kit(a,0.035+drive*0.11)
		elif drag.length() > 0.5*width:
			_slide(previous,drag,width,0.024)
		else:
			last[i] = Vector3(previous.x,p.y,previous.z)


func _body(a: Athlete) -> void:
	var hp := a.bone_pos(Bn.RAIZ)
	var old: Vector3 = _bodies.get(a, Vector3.INF)
	var local := to_local(hp)
	if _index(local) < 0 or local.y - surface(local) > 0.39:
		_bodies.erase(a)
		return
	var chest := a.bone_pos(Bn.PEITO)
	var dir := Vector3(chest.x - hp.x, 0.0, chest.z - hp.z)
	if not old.is_finite() or hp.distance_to(old) > 0.85:
		dent(hp, atan2(dir.x, dir.z), 0.185, 0.24, 0.063 * _load_factor(a), 0.45)
		grains.emit(to_local(hp), dir, 0.93)
		_dirty_kit(a, 0.54)
	elif hp.distance_to(old) > 0.13:
		_slide(old, hp - old, 0.175, 0.048)
		grains.emit(to_local(hp), hp - old, 0.38)
	else:
		return
	var thorax := to_local(chest)
	if thorax.y - surface(thorax) < 0.32:
		_slide(hp, dir, 0.16, 0.042)
	_bodies[a] = hp


func track(list: Array, dt: float) -> void:
	if not Sport.draw_anim or dt <= 0.0:
		return
	for a: Athlete in list:
		if not is_instance_valid(a) or not a.visible:
			continue
		if not _feet.has(a):
			_feet[a] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
		_step_foot(a, 0, a.bone_xf(Bn.PE_E), dt, _feet[a])
		_step_foot(a, 1, a.bone_xf(Bn.PE_D), dt, _feet[a])
		_limb_contact(a,dt)
		_body(a)
	if not _loose.is_empty():
		_settle(dt)
	grains.advance(dt, self)
	_wait -= dt
	if _dirty and _wait <= 0.0:
		_wait = 0.06
		_upload()


## O fiscal nivela a caixa entre as tentativas. A marca anterior não
## pode passar por uma segunda marca do salto atual.
func rake() -> void:
	if not Sport.draw_anim:
		return
	h.fill(0.0)
	compact.fill(0)
	_limbs.clear()
	grains.count = 0
	grains.multimesh.visible_instance_count = 0
	_feet.clear()
	_bodies.clear()
	_hooves.clear()
	_loose.clear()
	_upload()


func _upload() -> void:
	_dirty = false
	if tex != null and Sport.draw_anim:
		tex.update(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, h.to_byte_array()))
		density_tex.update(Image.create_from_data(nx,nz,false,Image.FORMAT_R8,compact))
