extends RefCounted
## A planta vem da sede, nunca do nome dos lutadores ou da semente da luta.
## O tipo de construção define a leitura do fundo mesmo no nível Desempenho.
enum { BOWL, STUDIO, BRIDGE, TOWERS, DOME, HALL, TERRACE, STADIUM }
# Arquitetura, cor dos setores e luz da galeria, módulos ao redor, profundidade e altura.
const PLANS := {
	"Meta APEX": [STUDIO,"26303C","A4D9F5",16,0.30,0.45],
	"Madison Square Garden": [BRIDGE,"1E3456","FBB471",40,1.07,1.15],
	"T-Mobile Arena": [TOWERS,"453650","F39040",32,1.03,1.08],
	"Etihad Arena": [TERRACE,"594532","FFD077",36,0.89,0.92],
	"The O2": [DOME,"163860","8BCDFF",48,1.14,1.21],
	"Co-op Live": [HALL,"21383C","5ED4D1",24,1.14,1.14],
	"Accor Arena": [TERRACE,"38424A","83CEAF",28,0.93,1.06],
	"Ginásio do Ibirapuera": [DOME,"343A38","E5C675",24,0.73,0.75],
	"Farmasi Arena": [BOWL,"284157","5BDEE7",32,0.89,0.92],
	"Arena CDMX": [TERRACE,"472C38","F7686B",36,1.14,1.19],
	"Singapore Indoor Stadium": [DOME,"3A3047","CB8FF9",32,0.83,0.84],
	"Afterpay Arena": [BOWL,"214354","7EBEF7",40,1.09,0.99],
	"Scotiabank Arena": [TERRACE,"223653","84BBFF",40,1.04,1.18],
	"Centre Bell": [TERRACE,"442539","EC606C",44,1.08,1.23],
	"United Center": [TERRACE,"412D36","EF6761",36,1.14,1.24],
	"Kaseya Center": [BOWL,"393246","FFB15F",32,1.09,1.02],
	"Honda Center": [BOWL,"3F3530","EB945D",32,0.94,1.02],
	"American Airlines Center": [TERRACE,"26384D","75B1F6",36,1.05,1.11],
	"Prudential Center": [BOWL,"40313D","EA736E",32,0.95,1.03],
	"Ball Arena": [BOWL,"30374E","FDC67E",40,1.08,1.08],
	"TD Garden": [TERRACE,"253E35","EACA7C",36,0.94,1.13],
	"Toyota Center": [BOWL,"3F292E","F8847A",40,0.99,1.06],
	"IG Arena": [HALL,"2D3547","B7D8FF",28,0.94,1.07],
	"Kia Center": [TERRACE,"213F5C","81BDFA",32,1.02,1.09],
	"Rocket Arena": [BOWL,"432D35","EDC774",36,1.09,1.06],
	"Saitama Super Arena": [HALL,"243D4B","81D9FA",24,1.24,1.28],
	# A turnê de 2018 em diante: módulos, fundo e altura pela lotação e pela inclinação da arquibancada de cada casa.
	"Delta Center": [TERRACE,"2B3350","F3C64E",36,1.02,1.20],
	"Xfinity Mobile Arena": [BOWL,"3A2C3C","F08A4B",40,1.08,1.12],
	"Climate Pledge Arena": [DOME,"23383F","7FE0D4",32,1.03,0.98],
	"Bridgestone Arena": [BOWL,"2A3046","FFC857",36,1.06,1.08],
	"T-Mobile Center": [BOWL,"322F3B","F0A0C8",36,1.04,1.06],
	"Frost Bank Center": [BOWL,"33363C","C9D3DC",32,1.01,1.03],
	"State Farm Arena": [TERRACE,"3C2A30","F26B5E",32,1.01,1.05],
	"Moody Center": [BOWL,"40332C","F0954A",28,0.93,0.98],
	"Golden 1 Center": [TERRACE,"37304A","B79CF2",32,0.99,1.07],
	"Paycom Center": [BOWL,"253A55","6FB8F5",36,1.00,1.05],
	"KFC Yum! Center": [TERRACE,"432A31","F4716A",44,1.11,1.22],
	"Spectrum Center": [BOWL,"2B3550","4FD0D8",36,1.04,1.07],
	"VyStar Veterans Memorial Arena": [BOWL,"2A3E50","E9C46A",28,0.91,0.94],
	"Crypto.com Arena": [TERRACE,"352E44","C9A6F5",40,1.06,1.17],
	"Rogers Arena": [TERRACE,"23394A","6FD39B",40,1.03,1.14],
	"Canada Life Centre": [TERRACE,"28364F","A9C8F0",32,0.94,1.12],
	"RAC Arena": [HALL,"2F4246","7CE0C0",28,0.95,0.99],
	"Galaxy Arena": [HALL,"433A2E","FFD57E",28,0.96,1.00],
	"Crystal Hall": [HALL,"2C3A54","9FD8FF",28,1.12,1.04],
	"ABHA Arena": [BOWL,"47303C","F0C9A0",24,0.74,0.78],
	"Belgrade Arena": [DOME,"2E3F5C","FFB870",40,1.06,1.04],
	"Shanghai Indoor Stadium": [DOME,"48343A","FFB59A",36,0.90,0.88],
	"anb Arena": [HALL,"3A4236","D9E58A",28,0.84,0.88],
	"Lumpinee": [STUDIO,"3D2B39","FF8E67",20,0.53,0.61],
	"Tokyo Dome": [STADIUM,"344764","FFFFE2",48,1.62,1.26],
	"Ginásio": [HALL,"2C333D","D7CDA9",20,0.58,0.68],
	"Estádio": [STADIUM,"29384B","B8D9FF",48,1.59,1.27],
	"Arena": [BOWL,"242E43","84B2FF",32,1.0,1.0],
}
# edicao_loja: inicio
const ALIAS := {"VANTA Forum":"Meta APEX","UFC APEX":"Meta APEX","Qudos Bank Arena":"Afterpay Arena",
	"Lumpinee Boxing Stadium":"Lumpinee","Lumpinee Stadium":"Lumpinee","Rio Arena":"Farmasi Arena"}
# edicao_loja: fim
var key: String
var kind: int
var seats: Color
var light: Color
var bays: int
var depth: float
var rise: float


func _init(info := {}, production := 1, ev: FightEvent = null) -> void:
	var site := String(info.get("venue", ""))
	key = ALIAS.get(site, site)
	if not PLANS.has(key):
		var city := String(info.get("city", ev.city if ev != null else ""))
		var scale := String(info.get("scale", ev.venue if ev != null else ""))
		var ppv := bool(info.get("ppv", ev.ppv if ev != null else false))
		if scale == "estadio":
			key = "Tokyo Dome" if city in ["Tóquio", "Tokyo"] else "Estádio"
		elif city in ["Bangcoc","Bangkok"] and String(info.get("league", "")) in ["one","zen","kai"]:
			key = "Lumpinee"
		elif production == 0 or scale == "ginasio":
			key = "Ginásio"
		elif city == "Las Vegas" and ppv:
			key = "T-Mobile Arena"
		elif city == "Saitama":
			key = "Saitama Super Arena"
		else:
			key = Promotions.UFC_VENUES.get(city, "Arena")
		key = ALIAS.get(key, key)
	var plan: Array = PLANS.get(key, PLANS.Arena)
	kind = plan[0]
	seats = Color(plan[1])
	light = Color(plan[2])
	bays = plan[3]
	depth = plan[4]
	rise = plan[5]


func low_roof() -> bool:
	return kind == STUDIO or depth < 0.67


func rows(budget: int) -> int:
	return maxi(2, roundi(budget * minf(1.0, depth)))


## Painéis em paralaxe. A quina superior de cada setor acompanha o anel de arquibancada.
func paint(ci: CanvasItem, left: float, right: float, cx: float, y: float, unit: float) -> void:
	var span := unit * 4.8 * 32.0 / bays
	var first := floori((left - cx) / span) - 1
	var last := ceili((right - cx) / span)
	var metal := seats.darkened(0.67)
	var wall := seats.darkened(0.46)
	var glow := light.darkened(0.32)
	var tall := unit * (2.9 if low_roof() else 2.15)
	for i in range(first, last + 1):
		var x := cx + i * span
		var pitch := clampf((x - cx) * 0.018, -unit * 0.42, unit * 0.42)
		var box := Rect2(x, y - tall, span + 1.0, tall)
		if kind in [STUDIO, HALL]:
			ci.draw_rect(box, wall)
			ci.draw_rect(Rect2(x, y-tall, span * 0.045, tall), metal)
			for m in 6:
				ci.draw_rect(Rect2(x + span * (0.07 + 0.151 * m),y-tall * 0.91,span * 0.136,tall * 0.45), seats.darkened(0.22 if m % 3 == 0 else 0.49))
			ci.draw_rect(Rect2(x, y-tall*0.32, span, unit * 0.31), metal)
			ci.draw_rect(Rect2(x + span*0.09,y-tall*0.29,span*0.82,unit*0.064), glow)
			if kind == STUDIO:
				ci.draw_line(Vector2(x, y), Vector2(x+span*0.23, y-tall), metal, unit*0.085)
				ci.draw_line(Vector2(x + span*0.23, y), Vector2(x, y-tall), metal, unit*0.085)
		elif kind == BRIDGE:
			ci.draw_rect(Rect2(x,y-unit*0.95,span+1,unit*0.95), metal)
			for m in 5:
				ci.draw_rect(Rect2(x+m*span*0.2,y-unit*0.84,span*0.185,unit*0.42), seats.lightened(0.05))
			ci.draw_line(Vector2(x,y-unit*2.85), Vector2(x+pitch,y), metal,unit*0.085)
			ci.draw_rect(Rect2(x,y-unit*0.15,span+1,unit*0.055),glow)
		elif kind == TOWERS and posmod(i,4) in [1,2]:
			ci.draw_rect(Rect2(x+span*0.18,y-tall,span*0.64,tall+unit*0.32),metal)
			for k in 3:
				var floor_y := y - tall + k * tall / 3.0
				ci.draw_rect(Rect2(x+span*0.21,floor_y+unit*0.08,span*0.58,tall*0.18),seats)
				ci.draw_rect(Rect2(x+span*0.19,floor_y+unit*0.05,span*0.62,unit*0.05), glow)
		elif kind == DOME:
			ci.draw_line(Vector2(x,y), Vector2(x-pitch*2.8,y-tall), seats, unit*0.14)
			ci.draw_line(Vector2(x+span,y), Vector2(x-pitch*2.8,y-tall), metal, unit*0.10)
		else:
			ci.draw_rect(Rect2(x,y-unit*0.52,span+1,unit*0.52),metal)
			for k in 4:
				ci.draw_rect(Rect2(x+span*(0.035+0.24*k),y-unit*0.48,span*0.20,unit*0.27),seats.darkened(0.23 if posmod(i+k,3) else 0.54))
		ci.draw_rect(Rect2(x,y,span+1,unit*0.14),metal)
		ci.draw_rect(Rect2(x+unit*0.02,y+unit*0.04,span-unit*0.05,unit*0.043),glow if i%3 else seats)


## Geometria estática. Uma malha de instâncias para camarotes, galerias, vigas,
## colunas, torres e pontos de luz. O octógono continua na escala do motor.
func build(parent: Node3D, budget: int) -> Array[Transform3D]:
	var parts: Array[Transform3D] = []
	var colors: Array[Color] = []
	var r := 22.0 + depth * 12.8
	var unit := TAU * r / float(bays)
	var deck := 6.0 * rise
	var metal := seats.darkened(0.84)
	var wall := seats.darkened(0.70)
	var glow := light.darkened(0.22)
	for i in bays:
		var a := TAU * (float(i) + 0.5) / bays
		var frame := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a))*r)
		var element := func(x: float, y: float, z: float, width: float, height: float, thick: float, color: Color, slope := 0.0):
			var basis := Basis(Vector3.RIGHT, slope).scaled_local(Vector3(width,height,thick))
			parts.append(frame * Transform3D(basis, Vector3(x,y,z)))
			colors.append(color)
		var width := unit * 1.023
		var windows := 3 if budget == 0 else 6
		if kind == STUDIO or kind == HALL:
			element.call(0, deck+3.0, 0.6, width, 11.0, 0.6, wall)
			element.call(-unit*0.46,deck+3.3,0,0.55,10.2,0.6,metal)
			element.call(0,deck+4.2,0,unit,0.52,0.9,metal)
			for k in windows:
				var window := unit / windows
				var x := -unit*0.5 + (k+0.5)*window
				element.call(x,deck+2.7,0,window*0.85,1.79,0.2,seats.darkened(0.42 if k%3 else 0.55))
			element.call(0,deck+1.55,-0.08,unit*0.88,0.12,0.22,glow)
			element.call(0,deck+8.4,-3.0,0.26,0.43,7.6,metal)
		else:
			var levels := 2 if kind in [TERRACE, STADIUM] else 1
			for floor_index in levels:
				var y := deck + floor_index*3.55
				element.call(0,y,0,width,1.04,1.2,metal)
				element.call(0,y+0.93,0.48,width,1.32,0.46,wall)
				element.call(0,y,-0.65,unit*0.967,0.18,0.14,glow if i%4!=0 else light.darkened(0.56))
				for j in windows:
					var dx := (j+0.5-windows*0.5)*unit/windows
					element.call(dx,y+1.02,0.14,unit*0.85/windows,0.78,0.25,seats.darkened(0.12 if posmod(j+3*i,7)==1 else 0.55))
		if kind == BRIDGE:
			element.call(0,deck+2.4,-5.7,width*0.85,0.72,3.7,metal)
			element.call(0,deck+2.34,-7.58,width*0.85,0.12,0.12,glow)
			element.call(0,deck+3.21,-7.56,width*0.85,0.13,0.12,seats.lightened(0.18))
			element.call(-unit*0.394,deck+5.65,-6.05,0.18,7.55,0.18,wall)
			element.call(0,deck+8.6,-6.4,0.27,0.25,13.8,wall,0.35)
		elif kind == TOWERS and (i == bays/2-3 or i == bays/2+2):
			element.call(0,deck+0.83,-3.45,4.22,9.1,2.24,metal)
			for n in 4:
				var y := deck - 2.6 + n*2.28
				element.call(0,y,-4.64,4.27,0.24,0.41,glow)
				element.call(0,y+0.87,-4.61,3.85,1.35,0.18,seats.lightened(n*0.03))
		elif kind == DOME:
			element.call(0,deck+5.3,-5,0.42,0.41,15.7,wall,0.54)
			element.call(0,deck+5.18,-5,0.18,0.1,15.7,light.darkened(0.54),0.54)
		elif kind == STADIUM:
			element.call(0,deck+6,3.44,width*1.1,0.55,6.2,wall,-0.52)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = parts.size()
	for i in parts.size():
		mesh.set_instance_transform(i,parts[i])
		mesh.set_instance_color(i,colors[i])
	var arch := MultiMeshInstance3D.new()
	arch.name = "Arquibancada"
	arch.multimesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	arch.material_override = mat
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(arch)
	return parts


## Perfis baratos para o público. A gola, os ombros, a mandíbula e a linha do
## cabelo ficam na mesma malha em todas as fileiras. A cor varia por assento.
func spectator(head: bool, detailed: bool) -> ArrayMesh:
	var rings := [[-1.34,0.40,0.31,0.46],[0.10,0.50,0.31,0.73],[0.46,0.61,0.32,0.94],
		[0.56,0.48,0.30,1.0],[0.68,0.19,0.17,0.98],[0.77,0.15,0.14,0.76]]
	if head:
		rings = [[-0.31,0.12,0.20,0.43],[-0.13,0.25,0.26,0.80],[0.15,0.27,0.29,1.0],
			[0.19,0.28,0.31,0.23],[0.31,0.24,0.26,0.29],[0.40,0.02,0.03,0.36]]
	var sides := 8 if detailed else 5
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings.size():
		var item: Array = rings[j]
		for i in sides:
			var a := TAU*i/sides
			# A plateia olha para o centro da área de luta (eixo local -Z).
			var k := float(item[3]) * (0.78 - 0.19 * cos(a))
			builder.set_uv(Vector2(0.0, 1.0 if head and detailed else 0.0))
			builder.set_color(Color(k, k, k))
			var face := -0.06 if head and j < 3 else 0.0
			builder.add_vertex(Vector3(sin(a)*item[1], item[0], cos(a)*item[2]+face))
			if j > 0:
				var index := (j - 1)*sides+i
				var next := (j - 1)*sides+(i+1)%sides
				for v: int in [index,next,index+sides,next,next+sides,index+sides]:
					builder.add_index(v)
	if head and detailed:
		_arms(builder, rings.size() * sides)
	return builder.commit()


## Duas mangas, antebraços e punhos. O shader move anéis pelo comprimento
## do membro sem precisar atualizar transformações de centenas de pessoas.
static func _arms(builder: SurfaceTool, first: int) -> void:
	const SIDES := 4
	for side in 2:
		for j in 5:
			var radius: float = [0.138, 0.122, 0.102, 0.084, 0.118][j]
			var tint: float = [0.24, 0.27, 0.64, 0.85, 1.0][j]
			for i in SIDES:
				var a := TAU * i / SIDES
				var p := Vector3(cos(a), 0.0, sin(a))
				builder.set_uv(Vector2(0.5 + 0.5 * side, j * 0.25))
				builder.set_color(Color(tint, tint, tint))
				builder.add_vertex(p * radius)
				if j > 0:
					var base := first + (side * 5 + j - 1) * SIDES
					var k := base + i
					var next := base + (i+1)%SIDES
					for v: int in [k,next,k+SIDES,next,next+SIDES,k+SIDES]:
						builder.add_index(v)
		var cap := first + (side * 5 + 4) * SIDES
		for i: int in [0,1,2,0,2,3]:
			builder.add_index(cap + i)

	# Tela na mão direita. Apenas parte da plateia fotografa a luta.
	var phone := first + 10 * SIDES
	builder.set_uv(Vector2(1.5, 1.0))
	for corner in [Vector3(-0.082,0.02,-0.09),Vector3(0.082,0.02,-0.09),
			Vector3(0.082,0.27,-0.09),Vector3(-0.082,0.27,-0.09)]:
		builder.add_vertex(corner)
	for i: int in [0,1,2,0,2,3]:
		builder.add_index(phone + i)
