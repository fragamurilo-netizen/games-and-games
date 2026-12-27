extends Node3D
## Efeitos locais da ação atual. O programa da TV é desenhado na própria
## malha, sem vídeo, rede ou viewport. O relógio para junto com a ação.
var objects: OfficeObjects
var tv: MeshInstance3D
var _screen := ShaderMaterial.new()
var _glow: OmniLight3D
var _groups := {}
var _active := ""
var _time := 0.0
var _fridge := 0.0
var _pan: MeshInstance3D
var _pot: MeshInstance3D
var _fire: MeshInstance3D
var _drum: MeshInstance3D
var _steam: MultiMeshInstance3D
var _spray: MultiMeshInstance3D
var _water: MeshInstance3D
var _parts: Array[Dictionary] = []

const SHOW := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float seconds = 0.0;
uniform bool football = false;

bool box(vec2 p, vec2 center, vec2 span){
	vec2 d = abs(p-center);
	return d.x < span.x && d.y < span.y;
}

vec3 game(vec2 uv,float time){
	vec2 p = (uv - 0.5) * vec2(1.78,1.0);
	float phase = mod(time, 3.2);
	vec3 green = mix(vec3(.019,.29,.10),vec3(.024,.365,.122),step(.5,fract(4.0*p.x)));
	vec2 q = abs(p);
	bool line = abs(length(p)-.146)<.006 || q.x<.004 || abs(q.x-.78)<.005 || abs(q.y-.418)<.006;
	if (q.x>.78 || q.y>.418) green = vec3(.009,.094,.089);
	if ((q.y<.222 && abs(q.x-.58)<.006) || (abs(q.y-.222)<.006 && q.x>.58&&q.x<.78)) line = true;
	if (box(q,vec2(.804,.0),vec2(.035,.108))) green = vec3(.42,.55,.45);
	if (line) green = vec3(.76,.91,.78);
	vec3 gold = vec3(1.0,.65,.025);
	vec3 red = vec3(1.0,.042,.033);
	// Avanço, passe diagonal e chute ao gol.
	vec2 ball = mix(vec2(-.31,.17),vec2(.28,-.119),smoothstep(.0,1.52,phase));
	ball += vec2(.50,.092)*smoothstep(1.52,2.10,phase);
	for(int i=0;i<10;i++){
		float n=float(i%5);
		float team=i<5?-1.0:1.0;
		vec2 pos=vec2(team*(.059+.105*n)+ball.x*.21, .224*sin(4.0*n+.4*team)+.065*cos(2.23*time+n));
		if(i%5==4) pos=vec2(team*.74,.129*sin(time*4.0));
		if(i==0) pos = vec2(-.353+.16*phase,.132+.04*cos(3.0*time));
		if(i==1) pos=vec2(.15+.06*phase,-.13+.04*cos(4.0*time));
		vec2 d=p-pos;
		if(length(d-vec2(.008,.027))<.03)green*=.56;
		if(box(d,vec2(.012*sin(16.*time+n),.028),vec2(.014,.013)))green=vec3(.036,.059,.131);
		if(box(d,vec2(0),vec2(.024,.021)))green=i<5?gold:red;
		if(length(d+vec2(0,.024))<.014)green=vec3(.23,.097,.035);
	}
	if(length(p-ball)<.025)green=vec3(.012);
	if(length(p-ball)<.018)green=vec3(1.56);
	// Placar e indicador de transmissão.
	if(box(p,vec2(-.56,-.405),vec2(.249,.064)))green=vec3(.009,.017,.04);
	if(box(p,vec2(-.733,-.405),vec2(.057,.041)))green=gold;
	if(box(p,vec2(-.391,-.405),vec2(.057,.041)))green=red;
	vec2 digit = abs(p-vec2(-.56,-.405));
	if(abs(digit.x-.057)<.021 && digit.y<.034){
		green=vec3(1.);
		if(phase>2.08 && p.x<-.56){
			if(abs(digit.x-.057)>.009)green=vec3(.009,.017,.04);
		}else if(abs(digit.x-.057)<.010 && digit.y<.022)green=vec3(.009,.017,.04);
	}
	if(length(p-vec2(.737,-.36))<.022)green=red;
	return green;
}

vec3 travel(vec2 uv,float t){
	vec2 p = uv*vec2(1.78,1.0);
	vec3 sky=mix(vec3(.048,.106,.337),vec3(.986,.327,.129),smoothstep(.0,.68,p.y));
	if(length(p-vec2(1.32,.43))<.177)sky=vec3(1.81,1.07,.392);
	float ridge = .50 + .067*sin(6.0*p.x+t*.195)+.062*sin(3.5*p.x+t*.11);
	if(p.y>ridge)sky=vec3(.24,.118,.26);
	float water=.615;
	if(p.y>water){
		sky=mix(vec3(.22,.236,.329),vec3(.021,.122,.177),p.y);
		if(abs(p.x-1.32+.035*sin(p.y*251.+t*3.))<.075+.22*(p.y-.615) && sin(102.*p.y+t*4.0)>.14)sky=vec3(.96,.48,.18);
	}
	for(int i=0;i<4;i++){
		float n=float(i);
		vec2 d=p-vec2(mod(t*.16+.29+n*.137,2.0),.18+.028*cos(n*4.8));
		if(abs(d.x)<.044 && abs(d.y+abs(d.x)*(.54+.28*sin(t*7.+n)))<.005)sky=vec3(.012,.056,.087);
	}
	// Viaduto e trem passando ao pôr do sol.
	if(p.y>.854 && fract(2.16*p.x)<.12)sky=vec3(.013,.026,.058);
	if(abs(p.y-.842)<.023)sky=vec3(.035,.027,.072);
	vec2 car=p-vec2(mod(.73*t+.47,3.38)-.143,.742);
	if(car.x<0.0 && car.x>-1.38 && abs(car.y)<.073){
		sky=vec3(.897,.089,.026);
		if(fract(car.x*8.0)>.17 && car.y<.02 && car.y>-.044)sky=vec3(1.33,.831,.334);
		if(abs(car.y-.046)<.01)sky=vec3(.99,.61,.31);
		if(fract(car.x/.46)<.032)sky=vec3(.016,.036,.075);
	}
	if(length(car-vec2(.0,.024))<.016)sky=vec3(1.93);
	return sky;
}

void fragment(){
	vec3 image=football?game(UV,seconds):travel(UV,seconds);
	ALBEDO = image * (1.04 + .02*sin(UV.y*487.0));
}
"""


func _node(parent: Node3D, batch: MeshBatch) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	parent.add_child(mi)
	mi.mesh = batch.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _particles(parent: Node3D, count: int, tint: Color) -> MultiMeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = mat
	var n := MultiMeshInstance3D.new()
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.mesh = sphere
	n.multimesh.instance_count = count
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


func build(home: HomeSim) -> void:
	for f: Dictionary in home.layout.furniture:
		if not f.recipe in ["tv_sala","fogao","maquina_lavar","bancada_pia","geladeira"]:
			continue
		var n := Node3D.new()
		n.transform = f.xf
		n.name = f.recipe
		n.hide()
		add_child(n)
		match f.recipe:
			"tv_sala":
				_show(n)
				_groups.ver_tv = n
				_groups.futebol = n
			"fogao":
				_kitchen(n)
				_groups.cozinhar = n
				_groups.ovo = n
			"bancada_pia":
				_sink(n)
				_groups.lavar_louca = n
			"maquina_lavar":
				_laundry(n)
				_groups.roupa = n
			"geladeira":
				var light := OmniLight3D.new()
				n.add_child(light)
				light.position = Vector3(0,1.19,0.21)
				light.light_color = Color("dbffff")
				light.light_energy = 0.28
				light.omni_range = 1.69
				for action: String in ["agua","cerveja","lanche"]:
					_groups[action] = n
	if objects:
		for part: Dictionary in objects.parts:
			if part.motion == "door" and home.layout.furniture[part.index].recipe == "geladeira":
				_parts.append(part)


func _show(n: Node3D) -> void:
	_screen.shader = Shader.new()
	_screen.shader.code = SHOW
	tv = MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(1.24,0.70)
	panel.material = _screen
	tv.mesh = panel
	tv.position = Vector3(0,1.05,0.038)
	tv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(tv)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0,1.06,0.32)
	_glow.omni_range = 2.3
	n.add_child(_glow)


func _kitchen(n: Node3D) -> void:
	var b := MeshBatch.new()
	var dark := Mats.surface("metal_preto")
	var enamel := Mats.painted(Color("ba3927"),0.36)
	var gloss := Mats.surface("inox")
	var base := Transform3D(Basis.IDENTITY,Vector3(-0.18,0.944,0.14))
	b.cyl(base,0.123,0.139,0.156,enamel,Color.WHITE,24)
	b.cyl(base.translated_local(Vector3.UP*0.155),0.14,0.14,0.012,gloss,Color.WHITE,24)
	b.cyl(base.translated_local(Vector3.UP*0.167),0.129,0.129,0.002,Mats.painted(Color("e26f22")),Color.WHITE,24)
	for side: float in [-1,1]:
		b.box(base.translated_local(Vector3(side*0.166,0.122,0)), Vector3(0.09,0.035,0.091),dark)
	for i in 7:
		var p := Vector3(cos(i*2.4),0,sin(i*2.4))*0.073 + Vector3.UP*0.17
		b.sphere(base.translated_local(p), Vector3(0.023,0.011,0.022), Mats.surface("tinta_verde_musgo" if i%2 else "pao"), Color.WHITE,4,7)
	_pot = _node(n,b)
	b = MeshBatch.new()
	b.cyl(base,0.124,0.157,0.048,dark,Color.WHITE,24)
	b.box(base.translated_local(Vector3(0.212,0.05,0)), Vector3(0.208,0.028,0.049),dark)
	b.sphere(base.translated_local(Vector3.UP*0.049),Vector3(0.098,0.014,0.109),Mats.surface("loucas"))
	b.sphere(base.translated_local(Vector3.UP*0.062),Vector3(0.039,0.024,0.039),Mats.painted(Color("ffb826")))
	_pan = _node(n,b)
	b = MeshBatch.new()
	var flame := Mats.emissive(Color("27b9ff"),2.3)
	for i in 17:
		var at := Vector3(cos(i*TAU/17),0,sin(i*TAU/17))*0.118
		b.cyl(base.translated_local(at-Vector3.UP*0.027),0.012,0.002,0.049,flame,Color.WHITE,6)
	_fire = _node(n,b)
	_steam = _particles(n,24,Color(0.98,0.96,0.94,0.083))
	var vapor := ShaderMaterial.new()
	vapor.shader = Shader.new()
	vapor.shader.code = """shader_type spatial;
render_mode unshaded;
void fragment() {
	float edge = max(dot(NORMAL,VIEW),0.);
	ALBEDO=vec3(.94,.91,.86);
	ALPHA=.22*edge*edge*edge;
}
"""
	_steam.material_override = vapor


func _sink(n: Node3D) -> void:
	var b := MeshBatch.new()
	var tap := Transform3D(Basis.IDENTITY,Vector3(-0.6,0.927,-0.01))
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.albedo_color = Color("328caeac")
	b.cyl(tap,0.009,0.012,0.184,water)
	b.cyl(tap.translated_local(Vector3.UP*0.037),0.109,0.123,0.006,water)
	b.cyl(tap.translated_local(Vector3(-0.003,0.044,0.01)),0.0015,0.002,0.137,Mats.emissive(Color("b9ebf7"),1.1))
	_water = _node(n,b)
	_spray = _particles(n,23,Color("549ebdd2"))


func _laundry(n: Node3D) -> void:
	var b := MeshBatch.new()
	var t := Transform3D(Basis(Vector3.RIGHT, PI/2),Vector3(0,0.55,0.319))
	b.cyl(t,0.191,0.19,0.02,Mats.surface("inox"),Color.WHITE,22)
	b.cyl(t.translated_local(Vector3.UP*0.019),0.156,0.156,0.003,Mats.surface("metal_grafite"),Color.WHITE,22)
	b.cyl(t.translated_local(Vector3.UP*0.063),0.153,0.153,0.006,Mats.glass(Color("69aebe"),0.46),Color.WHITE,22)
	b.box_at(Vector3(0.18,0.78,0.31), Vector3(0.088,0.023,0.013), Mats.emissive(Color("5ae0b6"),1.4))
	_node(n,b)
	b = MeshBatch.new()
	for i in 6:
		var a := i*TAU/6.0
		var p := Vector3(cos(a)*0.08,sin(a)*0.08,0)
		b.sphere(Transform3D(Basis(Vector3.BACK,a), p),Vector3(0.044,0.07,0.018),
			Mats.surface("tecido_azul_petroleo" if i%2 else "lencol_branco"),Color.WHITE,5,8)
	_drum = _node(n,b)
	_drum.position = Vector3(0,0.55,0.36)


func advance(dt: float, action: String, _home: HomeSim) -> void:
	if _groups.is_empty():
		return
	if action != _active:
		if _groups.has(_active):
			_groups[_active].hide()
		_active = action
		_time = 0.0
		if _groups.has(action):
			_groups[action].show()
	_time += dt
	var open := action in ["agua","cerveja","lanche"] and _time < 2.7
	var amount := move_toward(_fridge,1.0 if open else 0.0,dt*2.3)
	if _fridge != amount:
		_fridge = amount
		for part: Dictionary in _parts:
			var rest: Transform3D = part.rest
			part.node.transform = rest.rotated_local(Vector3.UP, part.angle*smoothstep(0,1,amount))
	match action:
		"ver_tv","futebol":
			_screen.set_shader_parameter("seconds",_time)
			_screen.set_shader_parameter("football",action == "futebol")
			_glow.light_color = Color("a2ebbc") if action == "futebol" else Color("ffb695")
			_glow.light_energy = 0.52+0.073*sin(_time*4.3)
		"cozinhar","ovo":
			_pot.visible = action == "cozinhar"
			_pan.visible = not _pot.visible
			_fire.position.y = sin(_time*38.0)*0.005
			for i in _steam.multimesh.instance_count:
				var f := fposmod(i*0.197+_time*0.84,1.0)
				var drift := 0.059+0.025*f
				var center := Vector3(-0.18+drift*cos(i*3.2+f*2.4),
					(1.114 if _pot.visible else 1.01)+0.44*f,0.14+drift*sin(i*1.7+f*1.9))
				var s := 0.003+0.121*sin(f*PI)*smoothstep(0.0,0.42,_time)
				_steam.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(s,1.65*s,s)),center))
		"lavar_louca":
			for i in _spray.multimesh.instance_count:
				var f := fposmod(i*0.114+_time*3.9,1.0)
				var center := Vector3(-0.6+0.139*f*cos(i*2.1),0.978+0.235*f*(1.0-f),-0.01+0.117*f*sin(i*2.1))
				var s := 0.012 + 0.006*cos(i)
				_spray.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),center))
		"roupa":
			_drum.rotation.z = _time*5.5-0.62*sin(4.0*_time)
