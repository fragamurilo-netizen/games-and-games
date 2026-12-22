extends Node3D
## Mesmo desenho de país da entrada lateral. A bandeira é desenhada uma
## vez por canto e dobrada no espaço a partir da mão que leva o mastro.
const FABRIC := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D fabric : source_color, filter_linear;
uniform vec2 breeze;
void vertex() {
	float span = 1.0 - UV.x;
	float phase = 6.2 * span - breeze.x;
	VERTEX.z += (0.087 + 0.175*breeze.y)*span*sin(phase + UV.y*0.92);
	VERTEX.y -= span*(0.47 - 0.28*breeze.y - 0.08*cos(phase));
}
void fragment() {
	ALBEDO = texture(fabric, UV).rgb * (0.87 + 0.13 * cos(6.2*(1.0-UV.x)-breeze.x+UV.y*0.92));
}
"""
var _fabric: ShaderMaterial


func setup(country: String, own: bool) -> void:
	var surface := SubViewport.new()
	surface.size = Vector2i(240,160)
	surface.gui_disable_input = true
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	var emblem := FlagView.new()
	emblem.code = country
	emblem.size = surface.size
	surface.add_child(emblem)
	var baton := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	var rise := 2.18 if own else 4.26
	tube.height = rise + 0.64
	tube.radial_segments = 8
	tube.top_radius = 0.041
	tube.bottom_radius = 0.045
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#B8BED0")
	metal.metallic = 0.55
	metal.roughness = 0.37
	baton.mesh = tube
	baton.position.y = rise - tube.height*0.5
	baton.material_override = metal
	baton.layers = 2
	add_child(baton)
	var field := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.85,1.90)
	mesh.subdivide_width = 14
	mesh.subdivide_depth = 3
	var program := Shader.new()
	program.code = FABRIC
	_fabric = ShaderMaterial.new()
	_fabric.shader = program
	_fabric.set_shader_parameter("fabric",surface.get_texture())
	field.mesh = mesh
	field.material_override = _fabric
	field.position = Vector3(-1.43,rise-1.04,0)
	field.layers = 2
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)


func carry(anchor: Vector3, t: float) -> void:
	position = anchor
	var run := 0.0 if AppSettings.reduce_motion else 1.0 - smoothstep(Walkout.SLOW_AT, Walkout.STOP_AT, t)
	var phase := t * 4.6 if not AppSettings.reduce_motion else 0.0
	rotation = Vector3(0.0, 0.34, -0.045 - 0.03 * run * sin(phase))
	_fabric.set_shader_parameter("breeze",Vector2(phase,run))
