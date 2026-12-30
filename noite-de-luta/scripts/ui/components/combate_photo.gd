extends Control
## Foto de imprensa. Mantém a identidade da ficha e recorta a cena para a
## largura da matéria. Não salva capturas de tela no mundo da carreira.
enum { ARENA, GYM, CAGE, PRESS, TUNNEL, STUDIO }
const PLATE := preload("res://assets/ui/menu/bastidores.png")
const STAGE := preload("res://assets/ui/eventos/noites.png")
var _scene := ARENA
var _faces: Array[Portrait] = []


static func subjects(w: GameWorld, story: Dictionary) -> Array[Fighter]:
	var people: Array[Fighter] = []
	for fid: Variant in story.get("f", []):
		var f := w.fighter(int(fid))
		if f != null and not people.has(f):
			people.append(f)
	return people


static func scene_for(story: Dictionary) -> int:
	match String(story.get("k", "")):
		"entrevista","coletiva","queixa": return PRESS
		"previa","rivalidade","duelo","analise","raiox": return CAGE
		"promessa","equipe": return GYM
		"bastidor","vida","adeus","memoria","fase": return TUNNEL
		"perfil","invicto","sensacao": return STUDIO
	return ARENA


static func is_pair(story: Dictionary) -> bool:
	return String(story.get("k", "")) in ["resultado","noite","circuito","previa","rivalidade","memoria","analise","raiox","duelo","cinturao","anuncio","sensacao","queixa"]


func compose(w: GameWorld, people: Array, scene: int, height: int, detail := false) -> Control:
	_scene = scene
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = height
	clip_contents = true
	var px := 360 if detail else (128 if height < 124 else 280)
	var count := mini(2,people.size())
	for i in count:
		var f: Fighter = people[i]
		var spec := Portraits.spec_of(w,f)
		if not RealPhotos.real_identity(f,w) and not spec.has("photo") and not spec.has("scan"):
			spec["press_side"] = (1 if i == 0 else -1) if count > 1 else [0,1,-1,1,-1,0][scene]
			spec["press_mood"] = 2 if scene == PRESS else (1 if scene in [TUNNEL, CAGE] else 0)
		var face := Portrait.new()
		face.cutout = true
		face.flip = i == 1
		face.setup(spec,px)
		if scene in [ARENA,STUDIO] and height >= 124:
			FightKit.champion_belt(face,w,f)
			face.set_profile_belt()
		face.custom_minimum_size = Vector2.ZERO
		face.mouse_filter = MOUSE_FILTER_IGNORE
		_faces.append(face)
		add_child(face)
	resized.connect(_place)
	_place()
	return self


func _place() -> void:
	var pair := _faces.size() > 1
	for i in _faces.size():
		var framing := 1.12 if _faces[i].belt or pair else (1.21 if _scene in [PRESS,TUNNEL] else 1.11)
		var side := minf(size.y * framing, size.x * (0.78 if pair else 1.7))
		var center := size.x * 0.5
		if pair:
			center += minf(side * 0.43, size.x * 0.232) * (-1 if i == 0 else 1)
		_faces[i].position = Vector2(center-side*0.5, maxf(size.y - side,-0.024 * side)).round()
		_faces[i].size = Vector2(side,side).round()
	queue_redraw()


func _draw() -> void:
	if size.x <= 1 or size.y <= 1:
		return
	var rect := Rect2(Vector2.ZERO,size)
	if _scene == PRESS:
		draw_rect(rect,Color("#16191f"))
		var font := BrandLogo.font(900,71)
		var unit := clampf(size.y / 5.3, 22, 88)
		var px := int(unit * 0.42)
		for row in 6:
			for j in range(-1,ceili(size.x/(unit*2.55))+1):
				var at := Vector2((j*2.55+(row%2)*1.27)*unit, (row+0.70)*unit)
				var alt := (row+j)%2==0
				draw_string(font, at, "CAGEPULSE" if alt else "COMBATE", HORIZONTAL_ALIGNMENT_CENTER, unit*2.4, px, Color("#515861") if alt else Color("#723138"))
		return
	var tex := STAGE if _scene in [TUNNEL,STUDIO] else PLATE
	var idx := 2 if _scene==TUNNEL else (1 if _scene==STUDIO else _scene)
	var region := Vector2(tex.get_width()-6, tex.get_height()/3.0-6)
	var target := size * minf(region.x/size.x, region.y/size.y)
	var top := Vector2(3, idx*tex.get_height()/3.0+3) + (region-target)*0.5
	draw_texture_rect_region(tex,rect,Rect2(top,target),Color(0.76,0.78,0.82))
