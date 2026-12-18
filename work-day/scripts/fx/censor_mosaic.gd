class_name CensorMosaic
extends Node3D
## Mosaico de censura reutilizável. Ponha como filho de quem precisa ser coberto (um corpo, o par
## num canto da copa, a cadeira do chefe com a janela fechada) e ajuste size e offset:
##   var m := CensorMosaic.cover(corpo, Vector2(0.9, 1.1), Vector3(0, 1.1, 0))
## Só aparece com a opção "Censura com mosaico" ligada (GameOptions.censura()). force_visible ignora a
## opção, para fotos e testes. Some com fade() quando a cena acaba.

const SHADER := preload("res://assets/shaders/mosaic.gdshader")

@export var size := Vector2(0.8, 1.0):
	set(v):
		size = v
		if _quad:
			_quad.scale = Vector3(size.x, size.y, 1.0)
@export var cell_px := 14.0
var force_visible := false
var _quad: MeshInstance3D
var _mat: ShaderMaterial


static func cover(target: Node3D, sz: Vector2, offset := Vector3.ZERO) -> CensorMosaic:
	var m := CensorMosaic.new()
	m.size = sz
	m.position = offset
	target.add_child(m)
	return m


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.scale = Vector3(size.x, size.y, 1.0)
	# desenhado depois dos transparentes comuns, por cima de tudo que cobre
	_mat.render_priority = Material.RENDER_PRIORITY_MAX
	add_child(_quad)
	_refresh()


func _process(_dt: float) -> void:
	# o bloco acompanha a resolução: em 4K os quadrados não ficam miúdos demais
	var vp := get_viewport()
	if vp and _mat:
		_mat.set_shader_parameter("cell_px", cell_px * maxf(1.0, vp.get_visible_rect().size.y / 900.0))


func _notification(what: int) -> void:
	if what == GameOptions.NOTIFICATION_OPTIONS_CHANGED:
		_refresh()


func _refresh() -> void:
	if _quad:
		_quad.visible = force_visible or GameOptions.censura()


## Some aos poucos e se apaga.
func fade(seconds := 0.4) -> void:
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _mat.set_shader_parameter("alpha", a), 1.0, 0.0, seconds)
	tw.tween_callback(queue_free)
