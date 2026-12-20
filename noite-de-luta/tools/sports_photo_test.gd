extends SceneTree
## Offline, sem persistir imagens. godot --headless --script res://tools/sports_photo_test.gd
const G := preload("res://scripts/generation/real_photo_gallery.gd")
var errors := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)

func _initialize() -> void:
	var key := "rafa-coral"
	var ksw := '<title>Rafa Coral | KSW MMA</title><img class="fighter-photo-lg " src="/storage/2026-09/123-ab.png.800.webp" alt="Rafa Coral">'
	var glory := '<h1>Rafa Coral</h1><img class="front" src="https://glory.pinkyellow.network/assets/fighters/rafa-coral/passport_image.jpg" alt="Rafa Coral" width="560">'
	for provider in ["ksw","glory"]:
		var html: String = ksw if provider == "ksw" else glory
		var link := G.page(provider,key)
		_check(G.allowed(link,false), provider)
		_check(G.sports(provider,html,key,link).size() == 1,"Retrato " + provider)
		_check(G.sports(provider,html.replace('alt="Rafa','alt="Bia'),key,link).is_empty(),"Adversário")
		_check(G.sports(provider,html,key,link+"b").is_empty(),"Outra ficha")
	_check(G.sports("glory",glory.replace("passport_image","flag"),key,G.page("glory",key)).is_empty(),"Bandeira")
	_check(not G.allowed("https://www.kswmma.com.invalid/storage/2026-09/123-ab.webp",true),"Host")
	key = "alikhan-vakhaev"
	var aca := '<h1>Alikhan Vakhaev</h1><meta property="og:image" content="https://www.aca-mma.com/en/Upload/Pictures/Fighters/2c1b9406deec951d2d6a05bef4f4b192_M46Zi_495x495.png">'
	_check(G.sports("aca",aca,key,G.page("aca",key)).size() == 1,"Ficha por ID")
	_check(G.page("aca","rafa-coral").is_empty(),"Sem ID")
	var img := Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_check(not RealPhotoFetcher.useful(img),"Em branco")
	img.fill_rect(Rect2i(0,0,100,200),Color.BLACK)
	_check(RealPhotoFetcher.useful(img),"Contraste")
	img.resize(48,48)
	_check(not RealPhotoFetcher.useful(img),"Miniatura")
	print("Fotos esportivas, %d IDs e %d fichas, %d falhas" % [RealPhotos._espn_ids.size(),RealPhotos._aca_pages.size(),errors])
	quit(errors)
