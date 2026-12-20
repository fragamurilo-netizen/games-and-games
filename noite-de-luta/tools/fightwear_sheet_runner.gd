extends Node
## godot --script res://tools/design_shots.gd -- --runner=fightwear_sheet_runner --out=DIR
## Folhas estáticas da coleção do jogo. Só as peças de roupa são desenhadas.
const Wear := preload("res://scripts/generation/ufc_fightwear.gd")
const PAGES := [
	["Cores do octógono", "Masculino", [
		"alex-pereira", "sean-omalley", "ilia-topuria",
		"alexander-volkanovski", "paddy-pimblett", "khamzat-chimaev"]],
	["Cortes e estampas", "Masculino", [
		"charles-oliveira", "michel-pereira", "israel-adesanya",
		"jiri-prochazka", "mansur-abdul-malik", "tom-aspinall"]],
	["Tops e calções", "Feminino", [
		"valentina-shevchenko", "weili-zhang", "rose-namajunas",
		"mayra-bueno-silva", "alexa-grasso", "luana-santos"]],
	["Uniformes de campeão", "Cinturões", [
		"ciryl-gane", "islam-makhachev", "joshua-van",
		"mackenzie-dern", "natalia-silva", "kayla-harrison"]]
]
const PAGE_SIZE := Vector2i(1800,1472)
const CELL := Vector2(552,604)
var out_dir := "user://uniformes"


## O mesmo molde para todos deixa visível a diferença entre dois cortes.
## Esta subclasse usa apenas a costura, a malha e a luz de BodyView. A
## montagem de cabeça, anatomia, fotos e tatuagens nunca é chamada.
class Piece extends BodyView:
	var women := false
	var unit := 191.
	var start := 0.
	var bottom := 0.

	func fit(k: Dictionary, female: bool) -> void:
		women = female
		shorts = k.color
		trim = k.trim
		kit_cut = k.cut
		kit_stripe = k.stripe
		kit_band = k.band
		kit_fabric = k.fabric
		kit_pattern = k.pattern
		kit_thread = k.thread
		kit_width = k.width
		kit_title = k.title
		_skin = Color("475672")
		unit = 145. if women else 191.
		var top := 1.249 if women else 0.
		var seam := .576 if women else .622
		var length := seam+1.53*Wardrobe.block(kit_cut,women).y
		start = 252.-(length+top)*unit*.5
		bottom = start+unit*(length+top)

	func _draw() -> void:
		var x := size.x*.5
		var u := unit
		var waist := start
		if women:
			var upper := [[start-.05*u,.225*u],[start+.067*u,.434*u],
				[start+.275*u,.723*u],[start+.464*u,.779*u],
				[start+.765*u,.794*u],[start+1.1*u,.71*u]]
			# O avesso entre as duas alças só é visível na peça isolada.
			var interior := []
			for j in 5:
				var t := float(j)/4.
				var line := []
				for i in 19:
					var q := float(i)/9.-1.
					var y := start+u*(.081-.087*q*q+.305*t)
					var edge := (1.-smoothstep(.0,.28,t))*.117
					var c := shorts.darkened(.49+.31*t+.11*q*q).lightened(edge)
					line.append([Vector2(x+u*q*(.29+.061*t),y),c])
				interior.append(line)
			_grid(interior,Vector2(38.,16.))
			_top_fem(x,upper,start,start+.696*u,.251*u,u,.50)
			waist += 1.249*u
		var seam := waist+(.576 if women else .622)*u
		var widths := [[waist,(.623 if women else .698)*u],[waist+.15*u,(.661 if women else .72)*u],
			[waist+.425*u,.794*u],[seam,.824*u]]
		var legs := []
		for side in [-1.,1.]:
			var rows := [[],[],[]]
			for key: Vector4 in [Vector4(-.24,.392,.372,.355),Vector4(.04,.429,.407,.413),
					Vector4(.57,.465,.391,.378),Vector4(1.2,.495,.315,.32),Vector4(1.53,.515,.247,.25)]:
				var y := seam+key.x*u
				rows[0].append([y,x+side*key.y*u])
				rows[1].append([y,key.z*u])
				rows[2].append([y,key.w*u])
			legs.append(rows)
		if kit_cut == 5:
			_front_liner(x,seam,seam+1.53*u*Wardrobe.LINER_FRONT,legs,u)
		if women:
			_shorts_fem(x,widths,waist,seam,bottom,legs,u)
		else:
			_shorts(x,widths,waist,seam,bottom,legs,u)


class Page extends Control:
	const INK := Color("F3F5F8")
	const SUB := Color("B4BECD")
	const RED := Color("FF4052")
	var display := BrandLogo.saira(870,79,-1)
	var small := BrandLogo.font(680,91,1)
	var face := BrandLogo.font(800,86)
	var palette := GradientTexture2D.new()
	var shadow := GradientTexture2D.new()
	var items := []
	var number := 0

	func _init() -> void:
		for map: GradientTexture2D in [palette,shadow]:
			map.width = 512
			map.height = 384
			map.fill = GradientTexture2D.FILL_RADIAL
			map.fill_from = Vector2(.5,.5)
			map.fill_to = Vector2(.5,1.)
			var tones := Gradient.new()
			tones.offsets = PackedFloat32Array([.0,.47,1.])
			var tint := Color.WHITE if map == palette else Color.BLACK
			tones.colors = PackedColorArray([tint,Color(tint,.54),Color(tint,.0)])
			map.gradient = tones

	func _text(font: Font, at: Vector2, value: String, pixels: int, color: Color, limit: float, right := false) -> void:
		while pixels>14 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>limit:
			pixels -= 1
		draw_string(font,at,value,HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,limit,pixels,color)

	func put(kit: Dictionary, f: Fighter) -> void:
		var i := items.size()
		var pos := Vector2(48+(i%3)*576,164+floori(i/3.)*628)
		var cloth := Piece.new()
		cloth.size = CELL
		cloth.position = pos
		cloth.fit(kit,f.is_female())
		var flag := FlagView.new()
		flag.size = Vector2(39,26)
		flag.code = f.nation
		flag.position = pos+Vector2(26,24)
		add_child(flag)
		add_child(cloth)
		items.append([cloth,kit,f.first+" "+f.last,DataDB.division(f.division).name,pos])

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0A0D13"))
		var page: Array = PAGES[number]
		var accent := Color("EBC16B") if number==3 else RED
		draw_texture_rect(BrandLogo.EMBLEM,Rect2(42,29,90,90),false)
		_text(display,Vector2(153,98),"UNIFORMES DO UFC",76,INK,750.)
		_text(small,Vector2(920,64),String(page[1]).to_upper(),24,accent,629.,true)
		_text(face,Vector2(890,112),String(page[0]).to_upper(),43,INK,659.,true)
		draw_line(Vector2(1580,36),Vector2(1580,114),Color("394353"),2)
		_text(display,Vector2(1610,101),"%02d" % (number+1),72,INK,95.)
		_text(face,Vector2(1698,100),"/ %02d" % PAGES.size(),31,SUB,65.)
		draw_rect(Rect2(48,137,1704,3),Color("313644"))
		draw_rect(Rect2(48+number*1704./PAGES.size(),137,1704./PAGES.size(),3),accent)
		for i in items.size():
			var row: Array = items[i]
			var piece: Piece = row[0]
			var kit: Dictionary = row[1]
			var pt: Vector2 = row[4]
			draw_set_transform(pt)
			draw_rect(Rect2(Vector2.ZERO,CELL),Color("161C26"))
			var soft := Color("464E5D").lerp(kit.color,.18)
			if kit.color.get_luminance()<.22:
				soft = soft.lightened(.14)
			draw_texture_rect(palette,Rect2(0,0,CELL.x,492),false,soft)
			var number_text := "%02d" % (number*6+i+1)
			_text(display,Vector2(395,58),number_text,46,accent if kit.title else Color("8490A2"),131.,true)
			_text(small,Vector2(82,47),String(row[3]).to_upper(),23,SUB,305.)
			var sw := 2.02*piece.unit
			draw_texture_rect(shadow,Rect2(CELL.x*.5-sw*.5,piece.bottom-7.,sw,57.),false,Color(1,1,1,.54))
			draw_rect(Rect2(0,491,CELL.x,1),Color("384354"))
			_text(display,Vector2(25,545),String(row[2]).to_upper(),43,INK,501.)
			var description := "%s   /   %s" % [Wardrobe.CUTS[kit.cut],Wardrobe.PRINTS[kit.pattern]]
			_text(small,Vector2(26,580),description,25,SUB,382.)
			for j in 3:
				var at := Vector2(419+j*37,563)
				var marks := [kit.color,kit.trim,kit.thread]
				draw_rect(Rect2(at,Vector2(32,18)),marks[j])
				draw_rect(Rect2(at,Vector2(32,18)),Color(1,1,1,.26),false,1.)
		draw_set_transform(Vector2.ZERO)
		_text(small,Vector2(48,1445),"CAGE PULSE    /    MMA MANAGER",21,Color("828EA0"),700.)
		_text(small,Vector2(773,1445),"Paleta do jogo   /   Tecido   •   Acabamento   •   Estampa",21,Color("8996A9"),979.,true)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.real_ufc = true
	AppSettings.world_real = true
	var world := WorldEditorBase.build_now()
	var state := world.rng.state
	var roster := {}
	for who: Fighter in world.fighters.values():
		if who.vida.has("real") and not Wear.profile(world,who).is_empty():
			roster[RealPhotos.slug(who.first,who.last)] = who
	var errors := 0
	var seen := {}
	for i in PAGES.size():
		var viewport := SubViewport.new()
		# Superamostragem também no renderizador de compatibilidade.
		viewport.size = PAGE_SIZE*2
		viewport.size_2d_override = PAGE_SIZE
		viewport.size_2d_override_stretch = true
		viewport.disable_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(viewport)
		var sheet := Page.new()
		sheet.size = Vector2(PAGE_SIZE)
		sheet.number = i
		for key: String in PAGES[i][2]:
			var f: Fighter = roster.get(key)
			if f == null or seen.has(key):
				push_error("Uniforme ausente ou duplicado, "+key)
				errors += 1
				continue
			seen[key] = true
			var info := Wear.profile(world,f)
			var title := i==3
			var kit := Wardrobe.fight_kit(world,f,not title)
			var base := Color(String(info.get("titulo","151620"))) if title else Color(info.cor)
			var detail := Color("e2b558") if title else Color(info.detalhe)
			var dye := detail if title else Color(info.tinta)
			if kit.title!=title or kit.color!=base or kit.trim!=detail or kit.thread!=dye or kit.pattern!=info.estampa or kit.cut!=info.corte:
				push_error("Uniforme divergente, "+key)
				errors += 1
			sheet.put(kit,f)
			print("%-26s %s %s %s" % [key,kit.color.to_html(false),Wardrobe.CUTS[kit.cut],Wardrobe.PRINTS[kit.pattern]])
		viewport.add_child(sheet)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var photo := viewport.get_texture().get_image()
		var path := out_dir.path_join("uniformes-ufc-%02d.png" % (i+1))
		if photo != null:
			photo.resize(PAGE_SIZE.x,PAGE_SIZE.y,Image.INTERPOLATE_LANCZOS)
		if photo == null or photo.get_size()!=PAGE_SIZE or photo.save_png(path)!=OK:
			push_error("Falha ao gravar "+path)
			errors += 1
		viewport.queue_free()
		await get_tree().process_frame
	if world.rng.state != state:
		push_error("A galeria alterou a sequência da carreira.")
		errors += 1
	WorldEditorBase.release()
	print("Galeria UFC • %d conjuntos • %d folhas • %d erros" % [seen.size(),PAGES.size(),errors])
	get_tree().quit(int(errors>0))
