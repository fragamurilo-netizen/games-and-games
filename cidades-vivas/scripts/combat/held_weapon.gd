class_name HeldWeapon
extends Node3D
## A arma na mão de quem a usa (jogador, policial, soldado de facção). Arma de fogo fica com a
## empunhadura na mão direita e o cano para onde a pessoa mira (assim a bala sai de onde o cano
## aponta); baixada, aponta para o chão à frente. Arma branca e objeto ficam presos ao osso da
## mão e acompanham o golpe.

const Bn = preload("res://scripts/actors/body/bones.gd")

var def: Dictionary = {}
var sk: Skeleton3D
var mi: MeshInstance3D
var firearm := false
var long_gun := false
var barrel := 0.15
var flash: OmniLight3D
var _flash_t := 0.0
var _flash_mesh: MeshInstance3D


static func equip(body: Node3D, weapon_def: Dictionary) -> HeldWeapon:
	var sk0: Skeleton3D = body.get_node_or_null("esqueleto") if body else null
	if sk0 == null:
		return null
	# tira toda arma que estiver na mão (troca rápida deixava a anterior presa, com nome trocado)
	for old in sk0.get_children():
		if old is HeldWeapon:
			sk0.remove_child(old)
			old.queue_free()
	if weapon_def.is_empty():
		return null
	var h := HeldWeapon.new()
	h.name = "arma_na_mao"
	h.def = weapon_def
	h.sk = sk0
	h.firearm = weapon_def.get("classe", "") in ["fogo", "choque"]
	h.long_gun = h.firearm and not String(weapon_def.get("empunhadura", "")) in ["pistola", "revolver"]
	var mdl: Dictionary = weapon_def.get("modelo", {})
	if h.long_gun:
		h.barrel = 0.09 + float(mdl.get("cano", 0.45))
	else:
		h.barrel = float(mdl.get("cano", 0.1)) + 0.03
	h.mi = MeshInstance3D.new()
	h.mi.mesh = WeaponMesh.build(weapon_def)
	h.add_child(h.mi)
	h.flash = OmniLight3D.new()
	h.flash.light_color = Color(1.0, 0.72, 0.38)
	h.flash.omni_range = 6.0
	h.flash.light_energy = 0.0
	h.flash.position = Vector3(0, 0.05, h.barrel + 0.05)
	h.add_child(h.flash)
	h._flash_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _star_tex()
	q.material = m
	h._flash_mesh.mesh = q
	h._flash_mesh.position = h.flash.position
	h._flash_mesh.visible = false
	h.add_child(h._flash_mesh)
	sk0.add_child(h)
	return h


static var _star: ImageTexture


static func _star_tex() -> ImageTexture:
	if _star:
		return _star
	var n := 64
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5, y - n * 0.5) / (n * 0.5)
			var ang := atan2(d.y, d.x)
			var rays := 0.55 + 0.45 * absf(cos(ang * 3.0))
			var a := clampf(1.0 - d.length() / rays, 0.0, 1.0)
			a = a * a
			im.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * a, 0.5 + 0.5 * a, a))
	_star = ImageTexture.create_from_image(im)
	return _star


func _hand() -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(Bn.MAO_D)


## Põe a arma no lugar. `aim_dir` = para onde o cano aponta quando está mirando.
func place(aim_dir: Vector3, aiming: bool, forward: Vector3) -> void:
	var hand := _hand()
	if firearm:
		var d := aim_dir.normalized() if aiming and aim_dir.length() > 0.01 else (forward.normalized() * 0.7 + Vector3.DOWN * 0.7).normalized()
		if not aiming and long_gun:
			# atravessada no peito, cano para a esquerda e para baixo
			var left := Vector3.UP.cross(forward).normalized()
			d = (forward * 0.5 + left * 0.55 + Vector3.DOWN * 0.45).normalized()
		var up := Vector3.UP
		if absf(d.dot(up)) > 0.95:
			up = forward
		var x := up.cross(d).normalized()
		var y := d.cross(x).normalized()
		# a mão segura a empunhadura (um pouco abaixo e atrás do eixo do cano)
		global_transform = Transform3D(Basis(x, y, d), hand.origin + hand.basis.y.normalized() * -0.04)
	else:
		# cabo na mão, comprimento saindo pelo lado do polegar (para a frente com o braço solto)
		var hb := hand.basis.orthonormalized()
		var b := hb * Basis(Vector3.RIGHT, PI * 0.5)
		global_transform = Transform3D(b, hand.origin + hb.y * -0.06)


func muzzle() -> Vector3:
	return global_transform * Vector3(0, 0.05, barrel)


func ejection_side() -> Vector3:
	return global_transform.basis.x.normalized() * -1.0


func flash_now() -> void:
	_flash_t = 0.05
	flash.light_energy = 6.0
	_flash_mesh.visible = true
	_flash_mesh.rotation.z = randf() * TAU
	var s := 0.8 + randf() * 0.7
	_flash_mesh.scale = Vector3(s, s, s) * (1.6 if long_gun else 1.0)


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			flash.light_energy = 0.0
			_flash_mesh.visible = false
