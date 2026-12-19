extends Control
## Transmissão 3D original. Entrada somente leitura: ficha + lances do relógio oficial.
## Não tem motor, nós 2D, reprodução de lutas gravadas nem semente aleatória.
const Figure := preload("res://scripts/ui/octagon_live/octagon_fighter.gd")
var vp := SubViewport.new()
var arena := Node3D.new()
var cam := Camera3D.new()
var figures: Array = []
var cue := {}
var state := {}
var action := {}
var action_t := -1e6
var winner := -2
var stamp := 0.0
var current_round := 0
var applied := 0
var last_focus := Vector3(0,0.86,0)
var lit := false
var _mats := {}

func _ink(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.91
		m.metallic_specular = 0.13
		_mats[c] = m
	return _mats[c]

func _prop(g: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = g
	m.material_override = _ink(color)
	arena.add_child(m)
	m.position = at
	return m

func _disc(r: float, h: float, sides: int, shade: Color, where: Vector3) -> MeshInstance3D:
	var q := CylinderMesh.new()
	q.top_radius = r
	q.bottom_radius = r
	q.height = h
	q.radial_segments = sides
	q.rings = 0
	return _prop(q,shade,where)

func _bar(a: Vector3,b: Vector3,r: float,c: Color) -> void:
	var e := b-a
	var n := _disc(r,e.length(),8,c,(a+b)*0.5)
	n.quaternion = Quaternion(Vector3.UP,e.normalized())

func _wire_fence() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var dark := Color("#303e50")
	for j in 8:
		var a := Vector3(cos(TAU*j/8+PI/8),0,sin(TAU*j/8+PI/8))*4.85
		var b := Vector3(cos(TAU*(j+1)/8+PI/8),0,sin(TAU*(j+1)/8+PI/8))*4.85
		_disc(0.063,1.76,10,Color("#232735"),a+Vector3.UP*0.86)
		_disc(0.092,0.98,10,Color("#364b68") if j%2 else Color("#8b3e4c"),a+Vector3.UP*0.92)
		_bar(a,b,0.038,dark)
		_bar(a+Vector3.UP*1.71,b+Vector3.UP*1.71,0.042,dark)
		var edge := b-a
		var length := edge.length()
		var d := edge.normalized()
		for slope in [-1.0,1.0]:
			for k in range(-10,33):
				var x := k*0.20
				var u := maxf(0.0, -x/slope) if slope>0 else maxf(0.0,(length-x)/slope)
				var v := minf(1.69,(length-x)/slope) if slope>0 else minf(1.69,-x/slope)
				if v>u:
					st.add_vertex(a+d*(x+u*slope)+Vector3.UP*(0.01+u))
					st.add_vertex(a+d*(x+v*slope)+Vector3.UP*(0.01+v))
	_prop(st.commit(),dark,Vector3.ZERO)

func _arena() -> void:
	var backdrop := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#111827")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e5e7f2")
	env.ambient_light_energy = 0.31
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	backdrop.environment = env
	arena.add_child(backdrop)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-62,-27,-12)
	key.light_energy = 0.46
	key.shadow_enabled = true
	arena.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-19,144,0)
	rim.light_color = Color("#c2dafa")
	rim.light_energy = 0.17
	arena.add_child(rim)
	var center := Vector3.ZERO
	# A malha cilíndrica do Godot inicia no eixo Z; adapte os vértices aos postes.
	var mat := _disc(4.94,0.18,8,Color("#646e75"),center+Vector3.DOWN*0.10)
	mat.rotation.y = PI/8
	var plinth := _disc(5.05,0.42,8,Color("#26303d"),center+Vector3.DOWN*0.38)
	plinth.rotation.y = PI/8
	for rr: float in [1.09,1.17,3.82]:
		for j in 8:
			var p := Vector3(cos(j*TAU/8+PI/8),0.005,sin(j*TAU/8+PI/8))*rr
			var q := Vector3(cos((j+1)*TAU/8+PI/8),0.005,sin((j+1)*TAU/8+PI/8))*rr
			_bar(p,q,0.009,Color("#78818a") if rr < 2 else Color("#8a9198"))
	_wire_fence()
	# Silhuetas de assentos em um draw call, sem modelos animados na arquibancada.
	var seats := MultiMesh.new()
	seats.transform_format = MultiMesh.TRANSFORM_3D
	seats.use_colors = true
	var seat := CapsuleMesh.new()
	seat.radius = 0.21
	seat.height = 0.60
	seat.radial_segments = 8
	seat.rings = 2
	seats.mesh = seat
	seats.instance_count = 4*78
	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	var head := SphereMesh.new()
	head.radius = 0.113
	head.height = 0.25
	head.radial_segments = 6
	head.rings = 3
	heads.mesh = head
	heads.instance_count = seats.instance_count
	var heads_node := MultiMeshInstance3D.new()
	heads_node.multimesh = heads
	var clouds := MultiMeshInstance3D.new()
	clouds.multimesh = seats
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	clouds.material_override = sm
	heads_node.material_override = sm
	for row in 4:
		for j in 78:
			var a := TAU*(j+row*0.5)/78
			var point := Vector3(cos(a)*(8.4+row*0.8),0.1+row*0.53,sin(a)*(8.4+row*0.8))
			seats.set_instance_transform(row*78+j,Transform3D(Basis(Vector3.UP,-a),point))
			seats.set_instance_color(row*78+j,[Color("#19202b"),Color("#2b2934"),Color("#3f4758"),Color("#242a35")][(j*37+row)%4])
			heads.set_instance_transform(row*78+j,Transform3D(Basis.IDENTITY,point+Vector3.UP*(0.35+0.02*sin(j*2.3))))
			heads.set_instance_color(row*78+j,Color("#5a4a46").darkened(0.10*((j+row)%5)))
	arena.add_child(clouds)
	arena.add_child(heads_node)
	# Marcação de lona própria. Letras aplicadas ao piso, sem simular o HUD.
	for end in [-1.0,1.0]:
		var mark := Label3D.new()
		mark.text = "CAGE PULSE"
		mark.font = BrandLogo.font(800,69)
		mark.font_size = 96
		mark.pixel_size = 0.0031
		mark.outline_size = 0
		mark.modulate = Color("#434b52")
		mark.shaded = true
		arena.add_child(mark)
		mark.position = Vector3(0,0.011,end*1.68)
		mark.rotation.x = -PI/2
		if end < 0:
			mark.rotate_y(PI)

func setup(w: GameWorld, red: Fighter, blue: Fighter) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_resize_target)
	visibility_changed.connect(_resize_target)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	var frame := TextureRect.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = vp.get_texture()
	add_child(frame)
	_resize_target.call_deferred()
	vp.add_child(arena)
	_arena()
	for f in [red,blue]:
		var n := Figure.new()
		arena.add_child(n)
		n.build(w,f,Color("#c7494a") if figures.is_empty() else Color("#397bc7"))
		figures.append(n)
	figures[0].position.x = -0.67
	figures[1].position.x = 0.67
	figures[0].rotation.y = -PI/2
	figures[1].rotation.y = PI/2
	arena.add_child(cam)
	cam.fov = 40
	cam.near = 0.1
	cam.current = true
	cam.position = Vector3(0.50,2.04,3.26)
	lit = true

# A UI de 600 unidades físicas de design costuma ocupar apenas 390 pixels na tela.
# Na rotação/reencaixe, dimensionar o alvo pelos pixels reais evita superamostragem;
# resolução máxima de 960 por lado para tablets, sem baixar a nitidez do HUD.
func _resize_target() -> void:
	if not is_inside_tree() or minf(size.x,size.y) < 2 or not is_visible_in_tree():
		return
	var ratio := float(get_window().size.x) / maxf(1.0,get_viewport_rect().size.x)
	var px := size * ratio
	px *= minf(1.0,960.0/maxf(px.x,px.y))
	vp.size = Vector2i(maxi(2,roundi(px.x)),maxi(2,roundi(px.y)))


func reset_round(r: int) -> void:
	current_round = r
	stamp = 0.0
	state = {}
	action = {}
	cue = {}
	action_t = -1e6
	winner = -2

func prepare(b: Dictionary) -> void:
	cue = b

func confirm(b: Dictionary) -> void:
	if int(b.r) != current_round:
		reset_round(int(b.r))
	state = b
	applied += 1
	if String(b.type) in ["golpe","gnp","queda","mat_return","kd","fin","finta","balanca","levanta"]:
		action = b
		action_t = float(b.t)
	if cue == b:
		cue = {}

func finish(won: int) -> void:
	winner = won
	cue = {}

func sync(r: int, t: float) -> void:
	if current_round != r:
		reset_round(r)
	stamp = t

func _process(delta: float) -> void:
	if not lit or not is_inside_tree():
		return
	var ease := 1.0-exp(-minf(delta,0.1)*11.0)
	var c := state
	var visual := {"pos":c.get("pos","solto"),"top":c.get("top",-1),"type":c.get("type",""),"side":c.get("side",-2),"k":c.get("k",""),"hit":false,"ci":0}
	var time_since := stamp-action_t
	var pulse := 0.0
	var recoil := 0.0
	if not action.is_empty() and time_since >= 0 and time_since < 0.72:
		for k in ["type","side","k","ci","hit"]:
			if action.has(k):
				visual[k] = action[k]
		pulse = exp(-4.6*time_since)
		recoil = sin(clampf(time_since/0.58,0,1)*PI)
	elif not cue.is_empty() and float(cue.t)>stamp and float(cue.get("cue",cue.t))<=stamp:
		for k in ["type","side","k","ci"]:
			if cue.has(k):
				visual[k] = cue[k]
		visual["hit"] = false
		pulse = 0.7*smoothstep(float(cue.get("cue",cue.t))-0.01,float(cue.t),stamp)
	for k in ["pos","top"]:
		if c.has(k):
			visual[k] = c[k]
	var ground := 1.0 if c.get("pos","solto") == "chao" else 0.0
	var grip: bool = c.get("pos","solto") == "clinch"
	var dist := 0.43 if grip else 0.60 + 0.105*clampf(float(c.get("dist",1)),0,3)
	if ground>0:
		dist = 0.27
	var ctr := Vector3(clampf(float(c.get("space",0)),-1,1)*2.55,0,clampf(float(c.get("lane",0)),-1,1)*1.36)
	var theta := 0.13+clampf(float(c.get("lane",0)),-1,1)*0.32
	var axis := Vector3(cos(theta),0,sin(theta))
	for i in 2:
		var f = figures[i]
		var p := ctr+axis*dist*(1.0 if i else -1.0)
		f.position = f.position.lerp(p,ease)
		f.rotation.y = (-PI/2 if i==0 else PI/2)-theta
		f.pose(stamp,visual,i,pulse,recoil,ground,ease,winner==i)
	var focus: Vector3 = (figures[0].position+figures[1].position)*0.5
	focus.y = lerpf(0.83,0.56,ground)
	var smooth := 1.0-exp(-minf(delta,0.1)*4.2)
	last_focus = last_focus.lerp(focus,smooth)
	# Lente estabilizada, dentro da grade; enquadra o espaço real da dupla.
	var w := maxf(1,vp.size.x)
	var aspect := w/maxf(1,vp.size.y)
	var range_scale := maxf(1.0,1.30/maxf(0.4,aspect))
	var offset := Vector3(0.92,1.09+0.42*ground,(2.84+dist*0.36)*range_scale)
	var lens := last_focus+offset
	cam.position = cam.position.lerp(lens,smooth)
	cam.look_at(last_focus)

